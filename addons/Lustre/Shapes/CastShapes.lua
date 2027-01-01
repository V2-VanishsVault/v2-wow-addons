-- The ends of Shapes.lua on your cast bar, the target's and the focus' (docs/plan/unit-shapes.md, step 6), while the
-- bar has a border of its own. One inside its frame is cut by the frame's shape already.
--
--   ns.CastShapes.Works()                 whether this DaylightUI has what the cast bars need
--   ns.CastShapes.Ends(kind)              both ends of that cast bar, as from ns.Shapes.Want, or nil for DaylightUI's
--   ns.CastShapes.Pick(side)              what the page has for it: an end, "same" or "daylight", and its depth
--   ns.CastShapes.Middle(bar, tall)       puts a bar that stands between the frames beside their boxes, when it or one
--                                         of them has a shape
--   ns.CastShapes.CutOf(bar)              how far such a bar's deeper end reaches in; nil where DaylightUI placed it
--   ns.CastShapes.Boxed(you, them, tall)  the same for a bar between two frames of an example, not laid out yet
--   ns.CastShapes.Want, Hook, Unhook      for Shapes.lua
--
-- CastBar/CastBar.lua owns the change to CB.Middle and asks Middle first: one owner, one order.
local _, ns = ...
if not ns.Shapes then
    return
end

local API, me, DUI, Profiles, Shapes = ns.API, ns.me, ns.DUI, ns.ShapeProfiles, ns.Shapes
local CastShapes = {}
ns.CastShapes = CastShapes

local UNITS = "UnitFrames"
local KINDS = { "player", "target", "focus" }
local ENDS = { "left", "right" }
local BETWEEN = 6 -- units from a frame to the bar, as DaylightUI's CB.AT_GAP

local now = {} -- kind -> the ends its bar gets at the next layout
local hooks = {}
local cuts = setmetatable({}, { __mode = "k" }) -- bar -> see CutOf

local function castBar()
    local CB = type(DUI.Style.Slant) == "function" and ns.Internal(UNITS, "CastBar") or nil
    for _, name in ipairs({ "Layout", "Middle", "EdgeInset" }) do
        if not CB or type(CB[name]) ~= "function" then
            return
        end
    end
    return CB
end

--- Whether this DaylightUI has what the cast bars need. Without it they keep its ends, and the frames may have ours.
function CastShapes.Works()
    return castBar() ~= nil
end

-- ---------------------------------------------------------------------------------------------
-- Which ends
-- ---------------------------------------------------------------------------------------------

function CastShapes.Pick(side)
    return Shapes.Pick("cast", side)
end

local function daylight(kind, side)
    local key = kind .. "Castbar"
    local right = side == "right"
    return Shapes.Plain(
        Shapes.Theirs(key .. (right and ".slant" or ".slantLeft")) == true,
        Shapes.Theirs(key .. (right and ".slantUnder" or ".slantUnderLeft")) == true,
        Shapes.Slope(key)
    )
end

function CastShapes.Ends(kind)
    local place = "cast." .. kind
    if not castBar() or Shapes.Kept(place) or Shapes.Other(place) then
        return nil
    end
    local frame = Shapes.Want(kind)
    local out, any = {}, false
    for _, side in ipairs(ENDS) do
        local id, depth = CastShapes.Pick(side)
        if id == "same" and frame then
            out[side], any = frame[side], true
        elseif id == "same" or id == "daylight" then
            out[side] = daylight(kind, side)
        else
            out[side], any = Shapes.End(id, side, depth), true
        end
    end
    return any and out or nil
end

local function fields(ends)
    local lean = Shapes.Deep(ends)
    return {
        slant = ends.right.drawing ~= "flat",
        slantLeft = ends.left.drawing ~= "flat",
        slantUnder = false,
        slantUnderLeft = false,
        -- With an angle of its own a bar under its frame is a box of its own, not the end of the frame's line.
        ownAngle = true,
        lean = lean > 0 and lean or nil,
    }
end

--- What Shapes.lua is to hold for the cast bars: place -> { [setting] = value }.
function CastShapes.Want()
    now = {}
    local out = {}
    for _, kind in ipairs(KINDS) do
        local ends = CastShapes.Ends(kind)
        if ends then
            now[kind] = ends
            local values = {}
            for name, value in pairs(fields(ends)) do
                values[kind .. "Castbar." .. name] = value
            end
            out["cast." .. kind] = values
        end
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- Between the frames
-- ---------------------------------------------------------------------------------------------

local function framesNow()
    local frames = ns.Internal(UNITS, "frames") or {}
    local you, them = frames.player, frames.target
    if type(them) ~= "table" or API.GetSetting(UNITS, "target.enabled") == false then
        them = nil
    end
    return type(you) == "table" and you or nil, them
end

local function wears(frame)
    return frame ~= nil and Shapes.Of(frame) ~= nil
end

--- DaylightUI leans this bar along the frames, which fits no shape. Beside one it stands BETWEEN from each frame's box,
--- straight or with its own ends. DaylightUI has placed it just before: only what differs is done again.
CastShapes.Middle = Shapes.Guard(function(bar, tall)
    cuts[bar] = nil
    local you, them = framesNow()
    if not you or not (wears(bar) or wears(you) or wears(them)) then
        return
    end
    local ends = Shapes.Of(bar)
    local cut = ends and Shapes.Deep(ends) * tall or 0
    local y = tonumber(API.GetSetting(UNITS, "playerCastbar.y")) or 0
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", you, "TOPRIGHT", BETWEEN, y)
    if them then
        bar:SetPoint("TOPRIGHT", them, "TOPLEFT", -BETWEEN, y)
    end
    local side
    if ends then
        local left, right = ends.left.drawing ~= "flat", ends.right.drawing ~= "flat"
        side = left and right and "both" or left and "left" or right and "right" or nil
    end
    DUI.Style.Slant(bar, side, cut)
    DUI.Style.AngleFill(bar.bar, nil, 0)
    bar.fanRate = 0 -- the swing timers under it go straight down
    cuts[bar] = cut
end)

function CastShapes.CutOf(bar)
    return cuts[bar]
end

function CastShapes.Boxed(you, them, tall)
    local ends = now.player
    if #hooks == 0 or not (ends or wears(you) or wears(them)) then
        return nil
    end
    return ends and Shapes.Deep(ends) * tall or 0
end

-- ---------------------------------------------------------------------------------------------
-- DaylightUI's cast bars
-- ---------------------------------------------------------------------------------------------

function CastShapes.Hook()
    local CB = castBar()
    if not CB then
        return
    end
    local guard = Shapes.Guard
    local function keep(handle)
        hooks[#hooks + 1] = handle or error("Lustre: DaylightUI did not take a hook for the cast bars' shapes")
    end

    -- The settings are held too, for what else reads them, such as the swing timers. But DaylightUI hands some bars,
    -- and its previews, settings of their own.
    local given
    local know = guard(function(bar, cfg)
        local ends = not bar.into and now[bar.kind] or nil
        Shapes.Wear(bar, ends)
        if ends then
            given = {}
            for name, value in pairs(cfg) do
                given[name] = value
            end
            for name, value in pairs(fields(ends)) do
                given[name] = value
            end
        end
    end)
    keep(me.Wrap(CB, "Layout", function(original, bar, cfg, ...)
        given = nil
        know(bar, cfg)
        return original(bar, given or cfg, ...)
    end))

    -- Where a bar under or above its frame starts: where the shape is at that height.
    local left, right
    local measure = guard(function(frame, depth)
        if Shapes.Of(frame) then
            local function at(side)
                local one = Shapes.EndAt(frame, side)
                return one and Profiles.Across(one.shape, frame:GetHeight(), one.cut, 0, depth) or 0
            end
            left, right = at("left"), at("right")
        end
    end)
    keep(me.Wrap(CB, "EdgeInset", function(original, frame, depth, ...)
        left, right = nil, nil
        measure(frame, depth)
        if left then
            return left, right
        end
        return original(frame, depth, ...)
    end))
end

function CastShapes.Unhook()
    for i = #hooks, 1, -1 do
        ns.Try(me.Unhook, table.remove(hooks, i))
    end
    now = {}
    for bar in pairs(cuts) do
        cuts[bar] = nil
    end
end

--- True while the cast bar between the frames may need Middle.
function CastShapes.On()
    return #hooks > 0
end
