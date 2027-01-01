-- Ends of their own for DaylightUI's unit frames (docs/plan/unit-shapes.md, ADR-0193). DaylightUI cuts an end with
-- masks that all pieces there share. We ask it for ends through its settings (me.Override), and give its masks another
-- picture just after it laid them. CastShapes.lua does the same for the cast bars, Page.lua has the settings, and
-- Profiles.lua says what the ends look like.
--
--   ns.Shapes.Works()               whether this DaylightUI has what we need
--   ns.Shapes.EndAt(frame, side)    the end a frame has at "left" or "right" now: nil where DaylightUI's own is, or
--                                   { shape, cut, top, bottom }. shape = a drawing of Profiles.lua, cut = how far it
--                                   reaches in, top and bottom = how far in it is at the frame's upper and lower edge
--   ns.Shapes.Of(frame)             both of its ends, { left, right } as from Want, or nil
--   ns.Shapes.Apply()               puts all as the settings say, in the next frame
--
-- For CastShapes.lua and the page:
--
--   ns.Shapes.FRAMES                the frames with shapes, and which end of each is the inner one
--   ns.Shapes.Pick(place, side)     the end picked there and its depth (0 = its own): "daylight" for DaylightUI's
--   ns.Shapes.Want(place)           both ends as they are to be, each { drawing, share }, or nil for DaylightUI's own
--   ns.Shapes.Kept(place), Other(place)   the player, or another plugin, has this frame's ends
--   ns.Shapes.Covered(place, side)  true when an end is picked there and the portrait keeps it straight
--
-- Off means off: with no end picked there is no hook and no hold. DaylightUI sets picture, place and size of its masks
-- anew at every layout, so without our hooks one layout brings its own ends back.
local _, ns = ...
if not ns.me or not ns.ShapeProfiles then
    return
end

local API, me, DUI, Profiles = ns.API, ns.me, ns.DUI, ns.ShapeProfiles
local Style = DUI.Style
local Shapes = {}
ns.Shapes = Shapes

local UNITS = "UnitFrames"
local ENDS = { "left", "right" }
local OTHER = { left = "right", right = "left" }
local TOP = { left = "TOPLEFT", right = "TOPRIGHT" }
local BOTTOM = { left = "BOTTOMLEFT", right = "BOTTOMRIGHT" }
local STRIP = { left = "LEFT", right = "RIGHT" } -- the shadow's piece along a side
local SLANT = 0.21 -- DaylightUI's angle when it names none
local ABOVE = 4 -- how many parents up a bar's frame is, at most

-- Which end the bars fill to: the other one is at the portrait. The target and its target face the other way.
Shapes.FRAMES = {
    player = "right",
    target = "left",
    focus = "right",
    targettarget = "left",
    pet = "right",
    party = "right",
}
Shapes.ORDER = { "player", "target", "focus", "targettarget", "pet", "party" }

local function weak()
    return setmetatable({}, { __mode = "k" })
end

local now = {} -- place -> its ends; what the next layout gives the frames of that place
local worn = weak() -- frame -> the ends it was laid out with
local hooks = {}
local held -- our hold of DaylightUI's settings
local heldValue, heldWas, heldFor = {}, {}, {} -- by setting: what we hold, { the player's own }, and for which place
local others = {} -- places whose settings another plugin has
local loggedIn, queued, stopped = false, false, false

local function plain(value)
    return type(value) == "number" and not issecretvalue(value) and value or nil
end

-- ---------------------------------------------------------------------------------------------
-- What the settings say
-- ---------------------------------------------------------------------------------------------

local function get(key)
    return ns.Get("shapes." .. key)
end

--- A setting of DaylightUI's as the player has it, also while we hold it.
function Shapes.Theirs(path)
    local was = heldWas[path]
    if was then
        return was[1]
    end
    return API.GetSetting(UNITS, path)
end
local theirs = Shapes.Theirs

function Shapes.Pick(place, side)
    local from, mirror = place, false
    local id = get(place .. "." .. side)
    if id == "same" and Shapes.FRAMES[place] then
        from, mirror = "all", Shapes.FRAMES[place] == "left" and get("all.mirror") == true
        side = mirror and OTHER[side] or side
        id = get("all." .. side)
    end
    if id == "same" then
        return id, 0
    elseif not Profiles.Get(id) then
        return "daylight", 0 -- also an end that a later Lustre had
    end
    return mirror and Profiles.Mirror(id) or id, plain(get(from .. "." .. side .. "Depth")) or 0
end

--- A picked end: which drawing it is at that side, and how far it reaches in, as a share of the height.
function Shapes.End(id, side, depth)
    return { drawing = Profiles.Inward(id, side), share = Profiles.Cut(id, 1, depth) }
end

--- An end as DaylightUI draws it: straight, or a line with its upper or its lower corner out.
function Shapes.Plain(on, flipped, slope)
    slope = plain(slope) or 0
    if not on or slope <= 0 then
        return { drawing = "flat", share = 0 }
    end
    return { drawing = flipped and "lower" or "upper", share = slope }
end

--- The angle the player gave a frame or a cast bar: its own, or the one of all frames.
function Shapes.Slope(key)
    local own = theirs(key .. ".ownAngle") == true and plain(theirs(key .. ".lean")) or 0
    return own > 0 and own or plain(theirs("look.slant")) or SLANT
end

local function daylight(place, side)
    if side == Shapes.FRAMES[place] then
        return Shapes.Plain(
            theirs(place .. ".slant") ~= false,
            theirs(place .. ".slantUnder") == true,
            Shapes.Slope(place)
        )
    end
    return Shapes.Plain(
        theirs(place .. ".slantOuter") == true,
        theirs(place .. ".slantUnderOuter") == true,
        Shapes.Slope(place)
    )
end

--- The places the player took back, in one of our settings so that a reload keeps it: names with a space around each.
function Shapes.Kept(place)
    local names = get("kept")
    return type(names) == "string" and string.find(names, " " .. place .. " ", 1, true) ~= nil
end

--- What "kept" is without that place; "all" = without any.
function Shapes.NotKept(place)
    local names = get("kept")
    if type(names) ~= "string" or place == "all" then
        return ""
    end
    return (string.gsub(names, " " .. place .. " ", ""))
end

function Shapes.Other(place)
    return others[place] == true
end

function Shapes.Want(place)
    if Shapes.Kept(place) or others[place] then
        return nil
    end
    local out, any = {}, false
    for _, side in ipairs(ENDS) do
        local id, depth = Shapes.Pick(place, side)
        out[side] = id ~= "daylight" and Shapes.End(id, side, depth) or daylight(place, side)
        any = any or id ~= "daylight"
    end
    return any and out or nil
end

--- The deeper one of two ends.
function Shapes.Deep(ends)
    return math.max(ends.left.share, ends.right.share)
end

-- ---------------------------------------------------------------------------------------------
-- DaylightUI's parts
-- ---------------------------------------------------------------------------------------------

local function inside()
    local module = DUI:GetModule(UNITS)
    local own = module and module.ns
    local UF = ns.Internal(UNITS, "UF")
    if not UF or type(own.Refresh) ~= "function" or not API.IsModuleEnabled(UNITS) then
        return
    end
    for _, name in ipairs({ "Layout", "FrameKey", "ClipOverheal" }) do
        if type(UF[name]) ~= "function" then
            return
        end
    end
    return UF, own, module
end

function Shapes.Works()
    for _, name in ipairs({
        "GetSlant",
        "LayoutSlant",
        "LayoutShell",
        "GetShell",
        "PlaceSoftRing",
        "AngleFill",
        "Clip",
        "BorderPx",
    }) do
        if type(Style) ~= "table" or type(Style[name]) ~= "function" then
            return false
        end
    end
    for _, name in ipairs({ "Hook", "Wrap", "Unhook", "Override" }) do
        if type(me[name]) ~= "function" then
            return false
        end
    end
    local pixel = DUI.Pixel
    return type(pixel) == "table" and type(pixel.Px) == "function" and inside() ~= nil
end

-- DaylightUI lays all unit frames and cast bars out again, after a fight. "party" is the setting that reaches them all,
-- but the raid. later = only note it: the next thing that redraws does it too.
local function layOut(later)
    local _, own, module = inside()
    if own and module.db then
        own.Refresh(module, "party.slant", later)
    end
end

-- ---------------------------------------------------------------------------------------------
-- The masks
-- ---------------------------------------------------------------------------------------------

function Shapes.Of(frame)
    return worn[frame]
end

--- From now on that frame has these ends, or DaylightUI's (nil). It shows at its next layout.
function Shapes.Wear(frame, ends)
    worn[frame] = ends or nil
end

-- The frame's slant and height while its ends are ours to draw. Not for one that goes on the line of another frame
-- (ref), and not for a height that is secret: there DaylightUI's slant stays.
local function slantOf(frame)
    local sl = Style.GetSlant(frame)
    if type(sl) ~= "table" or not sl.side or sl.ref then
        return nil
    end
    local height = plain(frame:GetHeight())
    if height and height > 0 then
        return sl, height
    end
end

local function cuts(sl, side)
    return sl.side == side or sl.side == "both"
end

function Shapes.EndAt(frame, side)
    local one = worn[frame] and worn[frame][side]
    if not one or one.drawing == "flat" then
        return nil
    end
    local sl, height = slantOf(frame)
    if not sl or not cuts(sl, side) then
        return nil
    end
    local cut = one.share * height
    return {
        shape = one.drawing,
        cut = cut,
        top = cut * Profiles.At(one.drawing, 0),
        bottom = cut * Profiles.At(one.drawing, 1),
    }
end

-- The mask that gets our picture, for what DaylightUI cuts with clip[kind][side]. This is the one place that says how
-- a picture comes onto an end: here it is DaylightUI's own mask, which several pieces share. Should the client keep a
-- mask's first picture (probe 1 in docs/plan/unit-shapes.md), make a mask of ours here, one for each of DaylightUI's,
-- take its mask off clip.tex, put ours on, and write it into clip[kind][side]. DaylightUI then takes ours off by
-- itself at its next layout, as it does with a mask that is no longer the right one.
local function maskOf(clip, kind, side)
    return clip[kind] and clip[kind][side]
end

local function lay(mask, frame, side, one, stop, height, d, pixel)
    local cut = one.share * height
    local x, top, bottom, width = Profiles.Mask(one.drawing, stop, height, cut, d)
    local way = side == "right" and -1 or 1
    local picture = Profiles.Picture(one.drawing, stop, side, width / pixel)
    mask:SetTexture(ns.Texture("shapes/" .. picture, "png"), "CLAMP", "CLAMP")
    mask:ClearAllPoints()
    mask:SetPoint(TOP[side], frame, TOP[side], way * x, -top)
    mask:SetPoint(BOTTOM[side], frame, BOTTOM[side], way * x, bottom)
    mask:SetWidth(width)
end

local done = {} -- the masks of this pass: pieces share them
local function dress(frame)
    local ends = worn[frame]
    if not ends then
        return
    end
    local sl, height = slantOf(frame)
    if not sl or type(sl.clips) ~= "table" then
        return
    end
    local pixel = DUI.Pixel.Px(frame, 1)
    local border = DUI.Pixel.Px(frame, Style.BorderPx(frame))
    -- How far inside the edge each of DaylightUI's lines lies.
    local depth = { outer = 0, band = pixel, line = border - pixel, inner = border }
    for mask in pairs(done) do
        done[mask] = nil
    end
    for _, clip in ipairs(sl.clips) do
        local until_ = clip.until_
        if type(until_) == "function" then
            until_ = until_()
        end
        for _, side in ipairs(ENDS) do
            local one = ends[side]
            if one.drawing ~= "flat" and cuts(sl, side) then
                local keep, stop = maskOf(clip, "masked", side), maskOf(clip, "stopped", side)
                if keep and not done[keep] then
                    done[keep] = true
                    lay(keep, frame, side, one, false, height, depth[clip.inset] or 0, pixel)
                end
                if stop and not done[stop] then
                    done[stop] = true
                    -- A pixel deeper than the line it is named for, as DaylightUI has it.
                    lay(stop, frame, side, one, true, height, (depth[until_] or 0) + pixel, pixel)
                end
            end
        end
    end

    -- The lit line along the top has no mask: it begins where the shape is at that height.
    local shell = Style.GetShell(frame)
    if shell and shell.lit and shell.litShown then
        for _, side in ipairs(ENDS) do
            local one = ends[side]
            if one.drawing ~= "flat" and cuts(sl, side) then
                local cut = one.share * height
                local x = math.max(
                    Profiles.Across(one.drawing, height, cut, pixel, pixel),
                    Profiles.Across(one.drawing, height, cut, pixel, 2 * pixel)
                )
                shell.lit:SetPoint(TOP[side], shell, TOP[side], side == "right" and -x or x, -pixel)
            end
        end
    end
end

-- The shadow, and each ring of the border glow, just after DaylightUI placed its pieces. At an end of ours one corner
-- piece takes the picture of the whole end. DaylightUI sets all of this anew each time, so nothing has to be put back.
-- The colors are its own.
local function shade(shell, set, reach, geo)
    local frame = shell:GetParent()
    local ends = worn[frame]
    if not ends or type(geo) ~= "table" or geo.joined or not plain(reach) or reach <= 0 then
        return
    end
    local sl, height = slantOf(frame)
    if not sl then
        return
    end
    local out, from = nil, {}
    for _, side in ipairs(ENDS) do
        local one = ends[side]
        if one.drawing ~= "flat" and cuts(sl, side) then
            local cut = one.share * height
            local name, x, top, bottom, width = Profiles.Shadow(one.drawing, height, cut, reach)
            local way = side == "right" and -1 or 1
            local piece = set[TOP[side]]
            piece:SetTexture(ns.Texture("shapes/" .. name, "png"), "CLAMP", "CLAMP")
            if side == "right" then
                piece:SetTexCoord(0, 1, 0, 1)
            else
                piece:SetTexCoord(1, 0, 0, 1)
            end
            piece:ClearAllPoints()
            piece:SetPoint(TOP[side], shell, TOP[side], way * x, -top)
            piece:SetPoint(BOTTOM[side], shell, BOTTOM[side], way * x, bottom)
            piece:SetWidth(width)
            piece:Show()
            set[STRIP[side]]:Hide()
            set[BOTTOM[side]]:Hide()
            out, from[side] = -top, cut -- the reach is the same for both: it goes by the height
        end
    end
    if not out then
        return
    end
    -- The picture's reach is the nearest of a few, so the pieces beside it take that one, or there would be a step.
    local edge = math.max(plain(geo.T) or 0, plain(geo.R) or 0)
    for _, side in ipairs(ENDS) do
        if not from[side] then
            from[side] = edge
            local way = side == "right" and 1 or -1
            set[TOP[side]]:SetSize(edge + out, edge + out)
            set[BOTTOM[side]]:SetSize(edge + out, edge + out)
            set[STRIP[side]]:SetPoint(BOTTOM[side], shell, BOTTOM[side], way * out, geo.seamB and 0 or edge)
        end
    end
    set.TOP:ClearAllPoints()
    set.TOP:SetPoint("BOTTOMLEFT", shell, "TOPLEFT", from.left, 0)
    set.TOP:SetPoint("TOPRIGHT", shell, "TOPRIGHT", -from.right, out)
    set.BOTTOM:ClearAllPoints()
    set.BOTTOM:SetPoint("TOPLEFT", shell, "BOTTOMLEFT", from.left, 0)
    set.BOTTOM:SetPoint("BOTTOMRIGHT", shell, "BOTTOMRIGHT", -from.right, -out)
end

-- Neon's thin core line, just after DaylightUI placed it: it has no mask, so above and below it ends where the shape is
-- at that height. At an end of ours DaylightUI draws none along the side.
local function trimCore(shell)
    local frame = shell:GetParent()
    local ends, core = worn[frame], shell.glow and shell.glow.core
    if not ends or type(core) ~= "table" or not core.TOP or not core.TOP:IsShown() then
        return
    end
    local sl, height = slantOf(frame)
    local _, _, _, _, y = core.TOP:GetPoint(1)
    local d = plain(y) and -y -- how far inside the edge DaylightUI has the line
    if not sl or not d then
        return
    end
    for _, side in ipairs(ENDS) do
        local one = ends[side]
        if one.drawing ~= "flat" and cuts(sl, side) then
            local cut, way = one.share * height, side == "right" and -1 or 1
            local top = Profiles.Across(one.drawing, height, cut, d, d)
            local bottom = Profiles.Across(one.drawing, height, cut, d, height - d)
            core.TOP:SetPoint(TOP[side], shell, TOP[side], way * top, -d)
            core.BOTTOM:SetPoint(BOTTOM[side], shell, BOTTOM[side], way * bottom, d)
        end
    end
end

-- Whether a bar lies in a frame with ends of ours. A box with a slant of its own in between is another thing.
local function shaped(bar)
    local frame = bar
    for _ = 1, ABOVE do
        frame = frame:GetParent()
        if not frame then
            return false
        elseif worn[frame] then
            return true
        elseif Style.GetSlant(frame) then
            return false
        end
    end
    return false
end

-- ---------------------------------------------------------------------------------------------
-- Switching on and off
-- ---------------------------------------------------------------------------------------------

local function release()
    local handle = held
    held, heldValue, heldWas, heldFor = nil, {}, {}, {}
    if handle then
        API.Off(handle)
    end
end

local function unhook()
    for i = #hooks, 1, -1 do
        ns.Try(me.Unhook, table.remove(hooks, i))
    end
    if ns.CastShapes then
        ns.Try(ns.CastShapes.Unhook)
    end
end

-- After an error. It may have come from within DaylightUI's layout, so the settings go back in the next frame.
local function stop()
    stopped = true
    unhook()
    now, worn = {}, weak()
    C_Timer.After(0, function()
        ns.Try(release)
        ns.Try(layOut)
        if ns.CastBar then
            ns.Try(ns.CastBar.Apply) -- it lets go of the place between the frames
        end
        API.RefreshOptions()
    end)
end
local guard = ns.Guard("shapesError", stop)
Shapes.Guard = guard

local function keepHook(handle)
    hooks[#hooks + 1] = handle or error("Lustre: DaylightUI did not take a hook for the shapes")
end
Shapes.KeepHook = keepHook

-- How many masks a texture can take besides those that cut it at the frame's ends. The client allows three and raises
-- an error at a fourth. The tip of a heal has one of its own, and still wears that of its leaning edge when a shape has
-- just been picked: DaylightUI takes it off after it asked for the cut.
local MOST_MASKS = 3
local function room(frame, texture)
    local taken = texture:GetNumMaskTextures()
    local sl = Style.GetSlant(frame)
    for _, one in ipairs(type(sl) == "table" and sl.clips or {}) do
        if one.tex == texture then
            for _, side in ipairs(ENDS) do
                taken = taken - (one.masked and one.masked[side] and 1 or 0)
                taken = taken - (one.stopped and one.stopped[side] and 1 or 0)
            end
        end
    end
    return MOST_MASKS - taken
end

local function hook()
    local UF = inside()
    local know = guard(function(f)
        Shapes.Wear(f, type(f.spec) == "table" and now[UF.FrameKey(f.spec)])
    end)
    keepHook(me.Wrap(UF, "Layout", function(original, f, ...)
        know(f)
        return original(f, ...)
    end))
    keepHook(me.Hook(Style, "LayoutSlant", guard(dress)))
    keepHook(me.Hook(Style, "PlaceSoftRing", guard(shade)))
    if type(DUI.ShellGlow) == "table" and type(DUI.ShellGlow.Layout) == "function" then
        keepHook(me.Hook(DUI.ShellGlow, "Layout", guard(trimCore)))
    end

    local is
    local ask = guard(function(bar)
        is = shaped(bar)
    end)
    -- The moving edge of a bar stays upright: an edge at a slant would not meet a shape.
    keepHook(me.Wrap(Style, "AngleFill", function(original, bar, side, ...)
        is = false
        if side then
            ask(bar)
        end
        if is then
            return original(bar, nil, 0)
        end
        return original(bar, side, ...)
    end))
    -- A heal that runs past the frame's end would fill the corners that are cut away.
    local clip = guard(function(f, texture, growLeft)
        local free = room(f, texture)
        if free < 1 then
            return
        end
        -- With room for one only, the end that the heal runs toward.
        Style.Clip(f, texture, "inner", nil, free < 2 and (growLeft and "left" or "right") or nil)
        Style.LayoutSlant(f)
    end)
    keepHook(me.Wrap(UF, "ClipOverheal", function(original, f, texture, growLeft, ...)
        if worn[f] and not ns.shapesError then
            clip(f, texture, growLeft)
            return
        end
        return original(f, texture, growLeft, ...)
    end))
    if ns.CastShapes then
        ns.CastShapes.Hook()
    end
end

-- What to hold for one frame, into values.
local function addHolds(values, place, ends)
    local inner = Shapes.FRAMES[place]
    local lean = Shapes.Deep(ends)
    values[place .. ".slant"] = ends[inner].drawing ~= "flat"
    values[place .. ".slantOuter"] = ends[OTHER[inner]].drawing ~= "flat"
    values[place .. ".slantUnder"] = false
    values[place .. ".slantUnderOuter"] = false
    if lean > 0 then
        values[place .. ".ownAngle"] = true
        values[place .. ".lean"] = lean
    end
    values[place .. ".tab.slant"] = "off"
end

-- Everything that is to be held, by setting, and for which place.
local function wanted()
    local values, owner = {}, {}
    local function take(place, mine)
        for path, value in pairs(mine) do
            if theirs(path) ~= nil then -- a setting this DaylightUI does not have, as a name tab for that frame
                values[path], owner[path] = value, place
            end
        end
    end
    now = {}
    for _, place in ipairs(Shapes.ORDER) do
        local ends = Shapes.Want(place)
        if ends then
            local mine = {}
            now[place] = ends
            addHolds(mine, place, ends)
            take(place, mine)
        end
    end
    for place, mine in pairs(ns.CastShapes and ns.CastShapes.Want(now) or {}) do
        take(place, mine)
    end
    return values, owner
end

local function same(a, b)
    for key, value in pairs(a) do
        if b[key] ~= value then
            return false
        end
    end
    for key in pairs(b) do
        if a[key] == nil then
            return false
        end
    end
    return true
end

-- Runs fn so that DaylightUI draws its frames once for all it changes.
local function together(fn)
    if type(DUI.Batch) ~= "function" then
        return fn()
    end
    local ok, why = true, nil
    DUI.Batch(function()
        ok, why = ns.Try(fn) -- DaylightUI would keep the error to itself
    end)
    if not ok then
        error(why, 0)
    end
end

-- Takes the holds. Answers whether another plugin has one of those settings, whose frame then stays DaylightUI's.
local function hold(values, owner)
    for path in pairs(values) do
        heldWas[path] = { (API.GetSetting(UNITS, path)) }
    end
    if next(values) then
        held = me.Override(UNITS, values) or nil
    end
    heldValue, heldFor = values, owner
    local taken = false
    for path, value in pairs(values) do
        if API.GetSetting(UNITS, path) ~= value then
            others[owner[path]], taken = true, true
        end
    end
    return taken
end

local function settle()
    local values, owner = wanted()
    if same(values, heldValue) then
        return false
    end
    together(function()
        release()
        -- A frame that another plugin has gives its settings back, and the rest is held again.
        for _ = 1, #Shapes.ORDER + 4 do
            if not hold(values, owner) then
                break
            end
            release()
            values, owner = wanted()
        end
    end)
    return true
end

local run = guard(function()
    queued = false
    local works = Shapes.Works()
    local values = {}
    if works then
        values = wanted()
    end
    local active = next(values) ~= nil
    if not active and #hooks == 0 and not held then
        return
    end
    if active and #hooks == 0 then
        hook()
    end
    layOut(true) -- noted now, so that the one drawing after the holds reaches every frame
    if not settle() then
        layOut()
    end
    if not active then -- after that drawing, in which our hooks let go of every frame
        unhook()
        worn = weak()
    end
    if ns.CastBar then
        ns.CastBar.Apply()
    end
    API.RefreshOptions()
end)

-- Whether any end is picked. A word we do not know counts: what it means is for later.
local function picked()
    for _, place in ipairs({ "all", "cast", unpack(Shapes.ORDER) }) do
        for _, side in ipairs(ENDS) do
            local id = get(place .. "." .. side)
            if id ~= "daylight" and id ~= "same" then
                return true
            end
        end
    end
    return false
end

--- Many calls are one. Nothing at all happens while no end is picked and none was.
function Shapes.Apply()
    if loggedIn and not queued and not stopped and (held or #hooks > 0 or picked()) then
        queued = true
        C_Timer.After(0, run)
    end
end

function Shapes.Covered(place, side)
    local id = Shapes.Pick(place, side)
    local frame = now[place] and (ns.Internal(UNITS, "frames") or {})[place]
    if id == "daylight" or id == "flat" or side == Shapes.FRAMES[place] or type(frame) ~= "table" then
        return false
    end
    local sl = Style.GetSlant(frame)
    return worn[frame] ~= nil and not (type(sl) == "table" and sl.side and cuts(sl, side))
end

-- A hold is only taken, or let go, in the next frame: inside a change DaylightUI names whoever makes it, and may not
-- have dropped our hold yet.
me.On("SettingChanged", function(scope, path, _, source)
    if type(path) ~= "string" then
        return
    elseif scope == "Lustre" then
        if string.sub(path, 1, 7) == "shapes." and path ~= "shapes.place" then
            Shapes.Apply()
        end
    elseif scope == UNITS and source ~= "hold" and held then
        local place = heldFor[path]
        if place then
            -- The player's own now. It stays theirs until they pick a shape for it again.
            heldValue[path], heldWas[path], heldFor[path] = nil, nil, nil
            if not Shapes.Kept(place) then
                local names = get("kept")
                ns.Set("shapes.kept", (type(names) == "string" and names or "") .. " " .. place .. " ")
            end
            Shapes.Apply()
        elseif path == "look.slant" then -- an end "As in DaylightUI" may go by it
            Shapes.Apply()
        end
    end
end)

-- A frame picked anew may be another plugin's no more.
function Shapes.TryAgain()
    others = {}
end

me.On("StyleChanged", Shapes.Apply)
me.On("Login", function()
    loggedIn = true
    Shapes.Apply()
end)
