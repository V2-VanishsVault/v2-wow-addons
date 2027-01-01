-- What the borders are, and whose (ADR-0118): the styles, what is picked for all borders and for windows, frames and
-- nameplates, and which of them a shell of DaylightUI's belongs to. No hook and no drawing here: Borders.lua does
-- both, with what it reads from this file.
local _, ns = ...
if not ns.me then
    return
end

local API, DUI, Metal, Glass, Shine = ns.API, ns.DUI, ns.Metal, ns.Glass, ns.Shine
local Style = DUI.Style
local Borders = { ready = false }
ns.Borders = Borders
local Looks = {}
ns.BorderLooks = Looks

local PREFIX = "Lustre:"

-- What can have a border of its own. Every shell is one of the first three: in a window, on a nameplate, or any other
-- frame. The parts are carved out of windows and frames (ADR-0127): a shell can be several at once, and the first in
-- this order that has a border of its own decides. While a part has none, its shells are what they were without it.
-- "action" are the buttons of DaylightUI's action bars (ADR-0147, ActionBorders.lua), "dayarc" is Day and Night
-- (ADR-0150). "buff" is in none of these lists: the icons of buffs and debuffs, which AuraBorders.lua draws alone.
local BASES = { "window", "frame", "plate" }
local PARTS = { "dayarc", "action", "small", "addon", "minimap" }
local PLACES = { "window", "frame", "plate", "dayarc", "action", "small", "addon", "minimap" }
local LARGEST = 56 -- the longest side of a small icon or button, in the frame's own units
local SQUARE = 1.5 -- and how much longer than its other side: a bar is no icon

-- Where a border's settings are: the one all follow, and for each place its own.
local ALL_KEYS = {
    color = "borderColor",
    gems = "borderGems",
    metal = "borderMetal",
    finish = "borderFinish",
    glow = "borderGlow",
    shine = "borderShine",
    width = "borderWidth",
}

--- The setting that holds one part of a border. place: "all" or one of PLACES. name: "color", "gems",
--- "metal", "finish", "glow", "shine", "width", and for one place "style" too (for all that is DaylightUI's own
--- setting).
function Borders.SettingKey(place, name)
    if place == nil or place == "all" then
        return ALL_KEYS[name]
    end
    return "borderFor." .. place .. "." .. name
end

local function valueOf(place, name)
    return ns.Get(Borders.SettingKey(place, name))
end

local GLOWS = { off = true, soft = true, neon = true }
local function glassGlow(place)
    local glow = valueOf(place, "glow")
    return GLOWS[glow] and glow or "off"
end

local function metalFace(place)
    return Metal.Known(valueOf(place, "metal"))
end

-- The metals or the gemstones: two rows of tiles over one setting, so one is picked over both.
local function metalOption(id, label, kind)
    return {
        id = id,
        name = "metal",
        label = label,
        choices = function()
            local out = {}
            for _, one in ipairs(Metal.Metals()) do
                if one.kind == kind then
                    out[#out + 1] = one
                end
            end
            return out
        end,
        get = function(place)
            return Metal.MetalOf(metalFace(place))
        end,
        set = function(new, place) -- the finish stays
            local face = metalFace(place)
            ns.Set(Borders.SettingKey(place, "metal"), Metal.InMetal(face, new) or face)
        end,
    }
end

-- A metal's surface over a border in a color of its own. One table: the styles share the setting, and the page's row.
local FINISH = {
    id = "surface",
    name = "finish",
    label = "Finish",
    skip = { buff = true }, -- (all look the same on so thin a line)
    choices = Metal.ready and Metal.ColorFinishes or nil,
    get = function(place)
        local id = valueOf(place, "finish")
        return Metal.FinishFace(id) and id or "none"
    end,
    set = function(id, place)
        ns.Set(Borders.SettingKey(place, "finish"), id)
    end,
}
local FINISHES = Metal.ready and { FINISH } or nil

-- The light that runs over the border, for every style. skip: the places whose frames are all too small for it.
local SHINE = {
    id = "shine",
    name = "shine",
    label = "Shine",
    skip = { plate = true, small = true, action = true, buff = true },
    choices = Shine.Choices,
    get = function(place)
        return Shine.Known(valueOf(place, "shine"))
    end,
    set = function(id, place)
        ns.Set(Borders.SettingKey(place, "shine"), id)
    end,
}

--- The styles, in the page's order. id is saved in DaylightUI's setting; art is the start of the texture names.
--- color: it takes the Border color. finish: and a metal's surface. options: what else can be picked for it, each
--- { id, name, label, choices(place) -> { { id, label } }, get(place) -> id, set(id, place) }, where name is the
--- setting's (Borders.SettingKey) and no place means all; the borders follow.
Borders.STYLES = {
    {
        id = "bezel",
        art = "bezel",
        label = "Bezel",
        desc = "A colored band inside the black outline, lit from the top.",
        color = true,
        finish = true,
        options = FINISHES,
    },
    {
        id = "neon",
        art = "neon",
        label = "Neon tube",
        desc = "A lit tube. Holds the border glow on in its color.",
        color = true,
        glow = true,
        finish = true,
        options = FINISHES,
    },
    {
        id = "double",
        art = "double",
        label = "Double line",
        desc = "Two colored lines with a black groove between them.",
        color = true,
        finish = true,
        options = FINISHES,
    },
    {
        id = "jewel",
        art = "bezel",
        label = "Jeweled",
        desc = "Bezel, with a cut gem set at each end.",
        color = true,
        gems = true,
        finish = true,
        options = FINISHES,
    },
    {
        id = "glass",
        art = "glass",
        label = "Glass",
        desc = "A clear edge in a hint of your color. The world shows through.",
        color = true,
        glass = true,
        options = {
            {
                id = "glow",
                name = "glow",
                label = "Glow",
                skip = { buff = true },
                choices = function()
                    return {
                        { id = "off", label = "Off" },
                        { id = "soft", label = "Soft" },
                        { id = "neon", label = "Neon" },
                    }
                end,
                get = glassGlow,
                set = function(id, place)
                    ns.Set(Borders.SettingKey(place, "glow"), id)
                end,
            },
        },
    },
    {
        id = "metal",
        art = "bezel",
        label = "Brushed metal",
        desc = "A turned and polished metal face, lit round the middle of the frame.",
        color = false,
        metal = true,
        options = {
            metalOption("metal", "Metal", "metal"),
            metalOption("gemstone", "Gemstone", "gem"),
            {
                id = "finish",
                name = "metal",
                label = "Finish",
                choices = function(place)
                    return Metal.Finishes(metalFace(place))
                end,
                get = metalFace,
                set = function(id, place)
                    ns.Set(Borders.SettingKey(place, "metal"), id)
                end,
            },
        },
    },
}
-- Without DaylightUI's internals that Glass needs, or without the metals' data, only that style is not offered.
for i = #Borders.STYLES, 1, -1 do
    local style = Borders.STYLES[i]
    if style.glass and not Glass.Known() or style.metal and not Metal.ready then
        table.remove(Borders.STYLES, i)
    end
end
local BY_KEY = {}
for _, style in ipairs(Borders.STYLES) do
    local options = {}
    for i, option in ipairs(style.options or {}) do
        options[i] = option
    end
    options[#options + 1] = SHINE
    style.options = options
    BY_KEY[PREFIX .. style.id] = style
end

-- A look: what a border is, for all of them or for one place.
--   style   one of STYLES, or nil for DaylightUI's own border (or another plugin's)
--   read    the color picked, left to right; word: how it is saved
--   rest    the band's flat color, one table while the color stands: DaylightUI caches by table
--   stops   a gradient's colors, left to right, or nil
--   gems    the gems' own colors, or nil: a step lighter than the band
--   metal   the face of Brushed metal; finish: the face a style with a color wears in that color, or nil
--   glow    Glass's; shine: the light that runs over it, one of Shine.Choices()
local ALL = { place = "all", rest = { 0, 0, 0 } }
local own = {}
local looks = {} -- place -> its look: ALL itself while it follows, so there is nothing to tell apart
for _, place in ipairs(PLACES) do
    own[place], looks[place] = { place = place, rest = { 0, 0, 0 } }, ALL
end
Looks.apart = false -- one of them has a border of its own
-- The places that count now: the bases, and each part with a border of its own.
local used = { "window", "frame", "plate" }
local usedParts = {}
local smallApart = false -- small icons are one of them
-- How wide the borders of a place are, in percent of what BorderWidth.lua finds right for the size of the box. Each
-- place has its own, whomever it follows otherwise, and all of them go with that for all borders.
local widths = {}
local widthsApart = false -- the places do not all have the same

-- Whom DaylightUI is at work for, while one of our wraps has it run (see during):
--   laying  the shell it lays out       asking  the shell whose resting colors it looks up
--   lit     the shell whose glow it looks up      plate  the nameplate it draws
local busy = {}
local function finish(what, was, ok, ...)
    busy[what] = was
    if not ok then
        error((...), 0) -- DaylightUI's own: its caller hears of it as without us
    end
    return ...
end
local function during(what, who, fn, ...)
    local was = busy[what]
    busy[what] = who
    return finish(what, was, ns.Try(fn, ...))
end

-- What telling the places apart needs of DaylightUI. Without it all borders are the same, as before.
local placesKnown = type(Style) == "table"
    and type(Style.WindowSlotOf) == "function"
    and type(Style.SHELL_STYLES) == "table"
    and type(DUI.NotifyStyleChanged) == "function"
    and (
        DUI.ShellGlow == nil
        or type(DUI.ShellGlow.Of) == "function"
            and type(DUI.ShellGlow.OfLook) == "function"
            and type(DUI.DB) == "table"
            and type(DUI.DB.General) == "function"
    )

--- What the page can be about, as { { id, label } }: all borders first, then each place with a border of its own.
function Borders.Places()
    local out = { { id = "all", label = "All borders" } }
    if placesKnown then
        out[2] = { id = "window", label = "Windows" }
        out[3] = { id = "frame", label = "Frames" }
        out[4] = { id = "plate", label = "Nameplates" }
        out[5] = { id = "small", label = "Small icons", part = true }
        if ns.AuraBorders and ns.AuraBorders.Known() then
            out[#out + 1] = { id = "buff", label = "Buffs and debuffs", part = true }
        end
        if type(UIParent.GetSourceLocation) == "function" then
            out[#out + 1] = { id = "addon", label = "Other addons", part = true }
        end
        if type(Minimap) == "table" then
            out[#out + 1] = { id = "minimap", label = "Minimap", part = true }
        end
        if ns.ActionBorders and ns.ActionBorders.Known() then
            out[#out + 1] = { id = "action", label = "Action buttons", part = true }
        end
        if ns.DayScene then
            out[#out + 1] = { id = "dayarc", label = "Day and Night", part = true }
        end
    end
    return out
end

--- What is picked for one place: a style's id, "daylight", or "same" while it follows all borders. A style that is
--- not offered (an older or newer Lustre saved it) follows them too. "all": what is picked for all, as Borders.Picked.
function Borders.PlaceStyle(place)
    if place == "all" then
        return Borders.Picked()
    end
    local id = placesKnown and valueOf(place, "style")
    return (id == "daylight" or type(id) == "string" and BY_KEY[PREFIX .. id]) and id or "same"
end

-- The base most of a part belongs to.
local PARENT =
    { addon = "window", small = "frame", minimap = "frame", action = "frame", dayarc = "frame", buff = "small" }

--- Whose border a place shows while it has none of its own: "all", or for a part the base most of it belongs to.
function Borders.Follows(place)
    local base = PARENT[place]
    while base and Borders.PlaceStyle(base) == "same" do
        base = PARENT[base] -- (buffs follow small icons, and those frames)
    end
    return base or "all"
end

--- The width a place's borders have, in percent of the automatic one: its own, times that for all borders.
function Borders.WidthOf(place)
    local function times(where)
        local value = valueOf(where, "width")
        return type(value) == "number" and value > 0 and value or 1
    end
    return math.floor(times("all") * (place == "all" and 1 or times(place)) * 100 + 0.5)
end

-- DaylightUI's windows that it does not mark as such, by their global names. Not DaylightUICdmEditor: that is the whole
-- screen, and what lies on it shows how the real frames will look.
local WINDOWS = {
    "DaylightUIOptions",
    "DaylightUIInstaller",
    "DaylightUIProfileBox",
    "DaylightUIMoverEditor",
    "DaylightUIBuffsEdgeEditor",
    "DaylightUIChatCopy",
    "DaylightUILinkBox",
    "DaylightUIMeterReport",
}
local function inWindow(frame)
    if Style.WindowSlotOf(frame) then
        return true
    end
    for _ = 1, 30 do
        if not frame then
            return false
        end
        for _, name in ipairs(WINDOWS) do
            if frame == _G[name] then
                return true
            end
        end
        frame = frame:GetParent()
    end
    return false
end

-- The AddOn that made a frame, from the file the client names for it ("Interface/AddOns/<folder>/file.lua:12"). Nil for
-- one that does not say. A frame's maker never changes, so it is asked once.
local makers = setmetatable({}, { __mode = "k" }) -- frame -> folder, or false
local function makerOf(frame)
    local maker = makers[frame]
    if maker == nil then
        local where
        if type(frame.GetSourceLocation) == "function" and not frame:IsForbidden() then
            where = frame:GetSourceLocation()
        end
        if issecretvalue(where) then
            return nil -- (it may say later)
        end
        maker = type(where) == "string" and string.match(where, "[Aa][Dd][Dd][Oo][Nn][Ss][/\\]([^/\\]+)[/\\]") or false
        makers[frame] = maker
    end
    return maker or nil
end

local function isForeign(folder)
    return folder ~= "DaylightUI"
        and folder ~= "Lustre"
        and string.sub(folder, 1, 11) ~= "DaylightUI_" -- its modules
        and string.sub(folder, 1, 9) ~= "Blizzard_"
end

-- Whether a shell's frame is such a part: true, false, or nil when it cannot be told now.
local IS = {}

-- (A cell of the raid frames can be as small as an icon. DaylightUI keeps the unit on it, and the unit frame's own
-- description also while nobody has taken it.)
function IS.small(frame)
    local w, h = frame:GetWidth(), frame:GetHeight()
    if issecretvalue(w) or issecretvalue(h) or type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then
        return nil
    end
    local long, short = math.max(w, h), math.min(w, h)
    return long <= LARGEST
        and long <= short * SQUARE
        and frame.unitToken == nil
        and type(rawget(frame, "spec")) ~= "table"
end

-- A button of DaylightUI's action bars, the stance and pet bars' and a controller's too.
function IS.action(frame)
    return ns.ActionBorders ~= nil and ns.ActionBorders.Has(frame)
end

-- Day and Night's own frame (DayArc/Arc.lua).
function IS.dayarc(frame)
    return rawget(frame, "lustreDayArc") == true
end

-- Made by another AddOn, or lying on something it made: DaylightUI's own button in a plugin's window.
function IS.addon(frame)
    for _ = 1, 30 do
        if not frame then
            return false
        end
        local maker = makerOf(frame)
        if maker and isForeign(maker) then
            return true
        end
        frame = frame:GetParent()
    end
    return false
end

-- The box the minimap lies in, whatever else that holds, one on the map, or one beside the map in that box:
-- DaylightUI's drawer of AddOn buttons lies there.
function IS.minimap(frame)
    local map = Minimap
    if not map or frame == UIParent then
        return false
    end
    local up = map
    for _ = 1, 30 do
        up = up and up:GetParent()
        if up == frame then
            return true
        end
    end
    local area = map:GetParent()
    if area == UIParent or area == _G.MinimapCluster then
        area = map -- not in a box of DaylightUI's
    end
    up = frame
    for _ = 1, 30 do
        if not up then
            return false
        elseif up == map or up == area then
            return true
        end
        up = up:GetParent()
    end
    return false
end

-- Asked when a shell is laid out, and kept until its next layout: an aura button answers nothing in a fight.
local placeBy = setmetatable({}, { __mode = "k" }) -- shell -> its base
Looks.placeBy = placeBy
Looks.aura = setmetatable({}, { __mode = "k" }) -- shell -> true: it is on one of the client's aura buttons
local facts = setmetatable({}, { __mode = "k" }) -- shell -> { small = true or false, ... }, only what was asked

local function isPart(s, part)
    local known = facts[s]
    if not known then
        known = {}
        facts[s] = known
    end
    if known[part] == nil then
        if Looks.aura[s] and DUI.Restricted() then
            return known.last == true and part == "small"
        end
        local ran, is = ns.Try(IS[part], s:GetParent())
        if ran and is == nil then
            return known.last == true and part == "small" -- a size nobody may read now: as it was
        end
        known[part] = ran and is or false
    end
    return known[part]
end

local function baseOf(s)
    local base = placeBy[s]
    if not base then
        local look = s.opts.look
        base = type(look) == "table" and look[1] == "Nameplates" and "plate"
            or IS.dayarc(s:GetParent()) and "frame" -- also its examples, which lie in a window
            or inWindow(s:GetParent()) and "window"
            or "frame"
        placeBy[s] = base
    end
    return base
end

local function placeOf(s)
    local base = baseOf(s)
    if base ~= "plate" then
        for _, part in ipairs(usedParts) do
            if isPart(s, part) then
                return part
            end
        end
    end
    return base
end

--- How wide a shell's border is to be, in percent of the automatic width.
function Looks.Percent(s)
    local base = baseOf(s)
    if base ~= "plate" and widthsApart then
        for _, part in ipairs(PARTS) do
            if isPart(s, part) then
                return widths[part]
            end
        end
    end
    return widths[base]
end

--- Before a shell's layout: what it is may have changed since. On an aura button only the size can.
function Looks.Forget(s, isAura)
    local known = facts[s]
    if not isAura then
        placeBy[s] = nil
    end
    if known then
        known.last = known.small or known.small == nil and known.last
        known.small = nil
        if not isAura then
            known.addon, known.minimap, known.action, known.dayarc = nil, nil, nil, nil
        end
    end
end

-- A border's width goes by the size of its frame, and small icons can have a border of their own. So a frame whose size
-- makes another one of its border is laid out again at once: DaylightUI itself lays a shell out only when it has to. A
-- frame of ours on the shell hears of it. None on an aura button, which takes no script, nor on a button of the game's
-- that DaylightUI wants left quiet.
local watchers = setmetatable({}, { __mode = "k" }) -- shell -> the frame
local laidSmall = setmetatable({}, { __mode = "k" }) -- shell -> it was laid out as a small icon
local function resized(s)
    local is = IS.small(s:GetParent())
    if smallApart and is ~= nil and is ~= (laidSmall[s] == true) or ns.BorderWidth.Changed(s) then
        Style.LayoutShell(s)
    end
end
--- After a shell's layout: what it was laid out as. (What a paint asked since does not count: the band stands.)
function Looks.Laid(s)
    laidSmall[s] = smallApart and placeOf(s) == "small" or nil
end
function Looks.Watch(s)
    local watcher = watchers[s]
    if watcher and watcher.on or Looks.aura[s] or s.opts.quiet or placeOf(s) == "plate" then
        return
    elseif not (smallApart or ns.BorderWidth.Follows(s)) then
        return
    end
    if not watcher then
        watcher = CreateFrame("Frame", nil, s)
        watcher:SetAllPoints(s)
        watchers[s] = watcher
    end
    watcher.on = true
    watcher:SetScript("OnSizeChanged", function()
        ns.Try(resized, s)
    end)
end
function Looks.Unwatch()
    for _, watcher in pairs(watchers) do
        if watcher.on then
            watcher.on = nil
            watcher:SetScript("OnSizeChanged", nil)
        end
    end
end

-- DaylightUI makes the minimap's box before it puts the map in it, and need not lay it out after. So it is asked for
-- again a little later.
local soughtMinimap = false
local function seekMinimap()
    local function seek()
        if not Borders.ready then
            return
        end
        local up = Minimap
        for _ = 1, 30 do
            up = up and up:GetParent()
            local s = up and up ~= UIParent and Style.GetShell(up)
            if s and not (facts[s] and facts[s].minimap) then
                ns.Try(Style.LayoutShell, s)
            end
        end
        local beside = {}
        for s, known in pairs(facts) do
            if known.minimap == false and not Looks.aura[s] then
                local ran, is = ns.Try(IS.minimap, s:GetParent())
                if ran and is then
                    beside[#beside + 1] = s
                end
            end
        end
        for _, s in ipairs(beside) do
            ns.Try(Style.LayoutShell, s)
        end
    end
    C_Timer.After(0, seek)
    C_Timer.After(5, seek)
end

local function lookOf(s)
    return Looks.apart and looks[placeOf(s)] or ALL
end

--- The look a place shows now, its own or that of whom it follows.
function Looks.At(place)
    local look = looks[place] or ALL
    return look == ALL and PARENT[place] and looks[PARENT[place]] or look
end

-- The style picked in DaylightUI's setting, if it is one of ours.
local function chosen()
    local was = busy.laying
    busy.laying = nil
    local key = Style.PickedShellStyle()
    busy.laying = was
    return key and BY_KEY[key] or nil
end

-- For the styles that color and shade DaylightUI's band: Glass has none.
local function banded(style)
    return style and not style.glass and style or nil
end

-- The style a shell shows: the setup guide's theme cards name their own (opts.shellStyle), whatever is picked.
local function fullStyleOf(s)
    local card = s.opts.shellStyle
    if card then
        return BY_KEY[card]
    end
    return lookOf(s).style
end

local function styleOf(s)
    return banded(fullStyleOf(s))
end

Glass.Use(function(s)
    local style = fullStyleOf(s)
    return style and style.glass and lookOf(s).read or nil
end, function()
    local style = looks.plate.style
    return style and style.glass and looks.plate.read or nil
end)

-- The metal face a style wears in a look, and the colors it takes: none for a metal, which has its own.
local function faceFor(style, look)
    if style.metal then
        return look.metal
    elseif style.finish and look.finish then
        return look.finish, look.read
    end
end

-- Whether a ring laid out for this style shows such a face. (A frame too small for one has none.)
local function facedOn(ring, style, look)
    return style ~= nil and (style.metal or Metal.IsOn(ring) and faceFor(style, look) ~= nil) or false
end

local function copied(stops)
    local out = {} -- DaylightUI may reuse its tables
    for i, c in ipairs(stops) do
        out[i] = { c[1], c[2], c[3] }
    end
    return out
end

-- Reads one look again. True when what it shows has changed (its light aside: see holdGlow).
local function readLook(look, style)
    local changed = look.style ~= style
    look.style = style
    look.word = valueOf(look.place, "color")
    look.glow = glassGlow(look.place)
    local shine = Shine.Known(valueOf(look.place, "shine"))
    changed = changed or look.shine ~= shine and style ~= nil
    look.shine = shine
    local stops = ns.Tints.StopsOrAccent(look.word)
    if not ns.Tints.Same(stops, look.read) then
        look.read = copied(stops)
        look.flat = { ns.Tints.At(look.read, 0.5) }
    end
    local rest = look.flat
    if Metal.ready then
        look.metal = metalFace(look.place)
        local face = Metal.FinishFace(valueOf(look.place, "finish"))
        changed = changed or look.finish ~= face and style ~= nil and style.finish == true
        look.finish = face
        rest = style and style.metal and Metal.Mean(look.metal) or rest -- one table for each face
    end
    changed = changed or look.rest ~= rest
    look.rest = rest
    look.stops = not (style and style.metal) and #look.read > 1 and look.read or nil
    local word = valueOf(look.place, "gems")
    local gems = word ~= "border" and ns.Tints.StopsOrAccent(word) or nil
    if gems == nil or look.gems == nil then
        changed = changed or gems ~= look.gems and style ~= nil and style.gems == true
        look.gems = gems and copied(gems)
    elseif not ns.Tints.Same(gems, look.gems) then
        changed = changed or style ~= nil and style.gems == true
        look.gems = copied(gems)
    end
    return changed
end

local function readLooks()
    local changed, any = readLook(ALL, chosen()), false
    for i = #used, #BASES + 1, -1 do
        used[i] = nil
    end
    for i = #usedParts, 1, -1 do
        usedParts[i] = nil
    end
    smallApart = false
    for _, part in ipairs(PARTS) do
        if Borders.PlaceStyle(part) ~= "same" then
            used[#used + 1] = part
            usedParts[#usedParts + 1] = part
            smallApart = smallApart or part == "small"
        end
    end
    local widened = false
    widthsApart = false
    for _, place in ipairs(PLACES) do
        local percent = Borders.WidthOf(place)
        widened = widened or widths[place] ~= percent
        widths[place] = percent
        widthsApart = widthsApart or percent ~= widths[PLACES[1]]
    end
    changed = changed or widened
    if not smallApart then
        Looks.Unwatch() -- the next layout has those back that the width needs
    end
    local wants = usedParts[#usedParts] == "minimap" or widths.minimap ~= widths.frame
    if wants and not soughtMinimap then
        seekMinimap()
    end
    soughtMinimap = wants
    for _, place in ipairs(PLACES) do
        local id, look = Borders.PlaceStyle(place), ALL
        if id ~= "same" then
            look, any = own[place], true
            changed = readLook(look, BY_KEY[PREFIX .. id]) or changed
        end
        changed = changed or looks[place] ~= look
        looks[place] = look
    end
    Looks.apart = any
    return changed
end

--- What is picked for all borders in DaylightUI's setting: the id of a style of ours, "daylight", or nil for another
--- plugin's.
function Borders.Picked()
    local key = API.GetSetting("general", "shellStyle")
    if type(key) ~= "string" or key == "daylight" then
        return "daylight"
    end
    return BY_KEY[key] and BY_KEY[key].id
end

--- What DaylightUI's setting "shellStyle" holds for a style's id, or for "daylight".
function Borders.Key(id)
    return id == "daylight" and id or PREFIX .. id
end

Looks.PLACES, Looks.PARTS, Looks.used = PLACES, PARTS, used
Looks.ALL, Looks.of, Looks.busy = ALL, looks, busy
Looks.during, Looks.chosen, Looks.placeOf, Looks.lookOf = during, chosen, placeOf, lookOf
Looks.banded, Looks.styleOf, Looks.faceFor, Looks.facedOn = banded, styleOf, faceFor, facedOn
Looks.fullStyleOf = fullStyleOf
Looks.own, Looks.glow, Looks.Read, Looks.ReadOne = own, glassGlow, readLooks, readLook
