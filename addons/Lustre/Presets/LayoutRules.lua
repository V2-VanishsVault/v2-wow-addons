-- What the layout of a Full preset may hold (docs/plan/presets.md): the one list of it, as Rules.lua is for a look.
-- Saving, using, Undo and a text from somebody else all go through it, so a setting or a frame that is not allowed here
-- can never be written. No frames, and nothing here reads the game.
--
-- A layout: { v = 1, screen = { w, h }, ours = { key = value }, sizes = { ["Scope:path"] = value },
--   spots = { key = spot } }
--   ours    settings of Lustre. A value is there also when it is the default; a key that is missing is left alone.
--   sizes   DaylightUI's settings, as its options show them (a switch with "invert" is saved the other way round).
--   spots   where a frame of DaylightUI's unlock mode stands: { x, y, at, ax, ay, s, pin, d }. x, y = its center, from
--           that of the screen; at, ax, ay = the corner that holds it, when one does; s = its own size; pin = the
--           corner the player picked; d = true: it stands on its default spot, and the numbers are only what that was.
--
--   LayoutRules.Takes(scope, path)   whether a setting of DaylightUI belongs in a layout, and when it is written: 1 for
--                                    sizes, more for switches that others depend on. nil: it does not belong
--   LayoutRules.TakesSpot(key)       whether a frame may be in a layout
--   LayoutRules.Check(key, value)    one of our settings, cleaned, or nil
--   LayoutRules.Clean(layout)        a clean copy and how many entries were left out; nil when it is no layout
--   LayoutRules.Equal(a, b)          whether two values of a layout are the same
--   LayoutRules.SameSpot(a, b)       the same for two spots
local _, ns = ...
if not ns.me or not ns.InfoBar then
    return
end

local IB = ns.InfoBar
local LayoutRules = { VERSION = 1, OURS = {}, ORDER = {} }
ns.LayoutRules = LayoutRules

local FAR = 10000 -- no spot and no number of a layout is further out than this
local LETTERS = 80 -- in a key or a word
local ITEMS = 40 -- in one section of the Info Bar
LayoutRules.SCOPES = { "general", "ActionBars", "Buffs", "Chat", "InfoPanel", "QoL", "Quests", "UnitFrames" }

local function number(value, least, most)
    return type(value) == "number" and value == value and value >= least and value <= most
end

local function between(least, most)
    return function(value)
        return number(value, least, most) and value or nil
    end
end

local function flag(value)
    if type(value) == "boolean" then
        return value
    end
end

local function among(...)
    local words = {}
    for _, one in ipairs({ ... }) do
        words[one] = true
    end
    return function(value)
        return type(value) == "string" and words[value] and value or nil
    end
end

local function add(key, check)
    LayoutRules.OURS[key] = check
    table.insert(LayoutRules.ORDER, key)
end

-- ---------------------------------------------------------------------------------------------
-- Lustre's own settings, in the order they are written
-- ---------------------------------------------------------------------------------------------

-- The items of one section as one text, "clock bags": DaylightUI takes empty lists out of what it saves, and a section
-- that was empty has to be empty again. An id this Lustre does not know stays, as InfoBar/Settings.lua has it.
local function items(value)
    if type(value) ~= "string" or #value > ITEMS * LETTERS or string.find(value, "[^%w_ ]") then
        return nil
    end
    local out, seen = {}, {}
    for id in string.gmatch(value, "[%w_]+") do
        if #id <= LETTERS and not seen[id] and #out < ITEMS then
            seen[id] = true
            out[#out + 1] = id
        end
    end
    return table.concat(out, " ")
end

--- A saved list of items as that text, and back.
function LayoutRules.Joined(list)
    local out = {}
    for i, id in ipairs(type(list) == "table" and list or {}) do
        out[i] = tostring(id)
    end
    return table.concat(out, " ")
end
function LayoutRules.Listed(text)
    local out = {}
    for id in string.gmatch(text, "[%w_]+") do
        out[#out + 1] = id
    end
    return out
end
--- Whether one of our settings is such a list.
function LayoutRules.IsList(key)
    return LayoutRules.OURS[key] == items
end

for _, bar in ipairs(IB.BARS) do
    local at = "infoBar.bars." .. bar .. "."
    for _, section in ipairs(IB.SECTIONS) do
        add("infoBar.places." .. bar .. "." .. section, items)
        add(at .. "sections." .. section, flag)
    end
    add(at .. "way", among("auto", "flat", "upright"))
    add(at .. "width", among("fit", "fixed", "full"))
    add(at .. "freeWidth", among("fit", "fixed", "full"))
    add(at .. "length", between(60, 8000))
    add(at .. "height", between(14, 120))
    add(at .. "freeX", between(-8000, 8000))
    add(at .. "freeY", between(-8000, 8000))
    add(at .. "settled", flag) -- a note: without it a bar on an edge could become a free one
    add(at .. "place", among("top", "bottom", "left", "right", "free"))
    add(at .. "on", flag)
end
add("infoBar.seeded", flag) -- a note: without it a bar the player emptied would be filled again
add("infoBar.on", flag)
add("infoBar.dataBarKept", flag) -- a note, after the switch: turning it on changes this one

for _, shape in ipairs({ "arch", "low", "ring", "line" }) do
    add("dayArc.widths." .. shape, between(60, 1000))
end
add("dayArc.shape", among("arch", "low", "ring", "line"))
add("dayArc.textSize", between(6, 60))
add("dayArc.around", flag)
add("dayArc.on", flag)

for _, id in ipairs({ "all", "minimap", "map", "quest", "polestar", "restedxp", "zygor", "guidelime", "apr" }) do
    add("arrows." .. id .. ".size", between(0.2, 5))
    add("arrows." .. id .. ".layout", among("arrow", "ring", "pill"))
end
for _, id in ipairs({ "level", "zone", "rep", "achievement", "arrival" }) do
    add("banners." .. id .. ".size", between(0.2, 5))
end
add("flights.size", between(0.2, 5))
add("scenes.height", among("back", "bars", "windows"))
add("castBar.align", among("top", "bottom"))

function LayoutRules.Check(key, value)
    local check = LayoutRules.OURS[key]
    if check and not issecretvalue(value) then
        return check(value)
    end
end

-- ---------------------------------------------------------------------------------------------
-- DaylightUI's settings
-- ---------------------------------------------------------------------------------------------

-- { pattern for the whole path, when }. 1 = a size; a switch that makes others usable comes after them: it may gray
-- them out. Layout.lua goes over what was refused again, so the other way round is right too. The names are
-- from the options
-- files of DaylightUI 3.5.3. What has no row of its own is not in API.SettingRows, so it cannot be here: the ways the
-- party and raid frames grow, and "Same as Raid 10".
local ROWS = {
    general = { { "^scale$", 1 } },
    ActionBars = {
        { "^bars%.[%w_]+%.icons$", 1 },
        { "^bars%.[%w_]+%.rows$", 1 },
        { "^bars%.[%w_]+%.size$", 1 },
        { "^bars%.[%w_]+%.height$", 1 },
        { "^bars%.[%w_]+%.pad$", 1 },
        { "^bars%.[%w_]+%.vertical$", 2 },
        { "^microGap$", 1 },
        { "^microIconSize$", 1 },
        { "^totemTimersSize$", 1 },
        { "^totemTimersGap$", 1 },
    },
    Buffs = {
        { "^settings%.categoryGap$", 1 },
        { "^settings%.categoryRows$", 2 },
    },
    Chat = {
        { "^width$", 1 },
        { "^height$", 1 },
        { "^sideWidth$", 1 },
        { "^sideHeight$", 1 },
        { "^matchInfo$", 3 },
    },
    InfoPanel = {
        { "^xp%.width$", 1 },
        { "^xp%.height$", 1 },
        { "^xp%.matchBars$", 2 },
        { "^xp%.orientation$", 3 },
        { "^xp%.detached$", 4 },
        { "^rep%.width$", 1 },
        { "^rep%.height$", 1 },
        { "^rep%.orientation$", 2 },
        { "^map%.size$", 1 },
        { "^map%.meterSide$", 3 },
        { "^databar%.widthPct$", 1 },
        { "^databar%.height$", 1 },
        { "^meter%.width$", 1 },
        { "^meter%.height$", 1 },
        { "^meter%.detached$", 4 },
        { "^threat%.width$", 1 },
        { "^threat%.height$", 1 },
        { "^threat%.rows$", 1 },
        { "^threat%.belowRows$", 1 },
        { "^threat%.at$", 4 },
        { "^meters%.windows%.[%w_]+%.width$", 1 },
        { "^meters%.windows%.[%w_]+%.height$", 1 },
        { "^meters%.windows%.[%w_]+%.rows$", 1 },
    },
    QoL = {
        { "^flightWidth$", 1 },
        { "^lootFeedMax$", 1 },
        { "^lootFeedGrow$", 2 },
        { "^bgScale$", 1 },
        { "^bgSideWidth$", 1 },
        { "^bgSideHeight$", 1 },
        { "^bgChipWidth$", 1 },
        { "^bgChipHeight$", 1 },
    },
    Quests = {
        { "^width$", 1 },
        { "^maxHeight$", 1 },
        { "^growUp$", 2 },
        { "^matchMap$", 3 },
    },
    UnitFrames = {
        { "^%w+Castbar%.x$", 1 },
        { "^%w+Castbar%.y$", 1 },
        { "^%w+Castbar%.spot$", 2 },
        { "^%w+Castbar%.fitFrame$", 2 },
        { "^%w+Castbar%.at$", 3 },
        { "^combo%.x$", 1 },
        { "^combo%.y$", 1 },
        { "^combo%.size$", 1 },
        { "^combo%.gap$", 1 },
        { "^combo%.side$", 2 },
        { "^combo%.align$", 2 },
        { "^combo%.stretch$", 3 },
        { "^combo%.anchor$", 4 },
        { "^personal%.comboSize$", 1 },
        { "^personal%.comboHeight$", 1 },
        { "^personal%.comboStretch$", 2 },
        { "^part[%w_]+%.x$", 1 },
        { "^part[%w_]+%.y$", 1 },
        { "^part[%w_]+%.spot$", 2 },
        { "^swing%.bars%.%w+%.width$", 1 },
        { "^swing%.bars%.%w+%.height$", 1 },
        { "^swing%.bars%.%w+%.detach$", 3 },
        { "^swing%.attach$", 4 },
        { "^swing%.inCast$", 5 },
        { "^druid%.attach$", 4 },
        { "^raid%d*%.ownSpot$", 4 },
        { "^raid%d*%.pets%.perLine$", 1 },
        { "^raid%d*%.pets%.extraWidth$", 1 },
        { "^raid%d*%.pets%.extraHeight$", 1 },
        { "^raid%d*%.pets%.at$", 3 },
    },
}
for _, base in ipairs({ "^settings%.", "^settings%.debuff%." }) do
    for field, at in pairs({ iconSize = 1, spacing = 1, columns = 1, attachY = 1, growLeft = 2, attach = 3 }) do
        table.insert(ROWS.Buffs, { base .. field .. "$", at })
    end
end
local RESOURCE = { x = 1, y = 1, width = 1, height = 1, gap = 1, side = 2, align = 2, stretch = 3, anchor = 4 }
for field, at in pairs(RESOURCE) do
    table.insert(ROWS.UnitFrames, { "^resources%.[%w_]+%." .. field .. "$", at })
end
-- The same field on every unit frame, its first part being the frame.
for field, at in pairs({
    width = 1,
    height = 1,
    stripHeight = 1,
    powerHeight = 1,
    powerWidth = 1,
    ribbonGap = 1,
    spacing = 1,
    groupSpacing = 1,
    perLine = 1,
    threatTagWidth = 1,
    threatTagHeight = 1,
    growUp = 2,
    powerAt = 3,
    portraitAt = 3,
    threatTagAt = 3,
}) do
    table.insert(ROWS.UnitFrames, { "^[%w_]+%." .. field .. "$", at })
end

local KINDS = { slider = true, toggle = true, dropdown = true }
--- Whether a row's type can be in a layout: a number, a switch or a choice.
function LayoutRules.TakesType(kind)
    return KINDS[kind] == true
end

function LayoutRules.Takes(scope, path)
    if type(path) ~= "string" or #path > LETTERS then
        return nil
    end
    for _, one in ipairs(ROWS[scope] or {}) do
        if string.find(path, one[1]) then
            return one[2]
        end
    end
end

--- "Scope:path" in two.
function LayoutRules.Split(key)
    if type(key) == "string" then
        return string.match(key, "^(%w+):([%w_%.]+)$")
    end
end

local function size(key, value)
    local scope, path = LayoutRules.Split(key)
    if not scope or not LayoutRules.Takes(scope, path) then
        return nil
    elseif type(value) == "boolean" or number(value, -FAR, FAR) then
        return value
    end
    return type(value) == "string" and #value > 0 and #value <= LETTERS and not string.find(value, "%c") and value
        or nil
end

-- ---------------------------------------------------------------------------------------------
-- Spots
-- ---------------------------------------------------------------------------------------------

local CORNERS = {
    CENTER = true,
    TOP = true,
    BOTTOM = true,
    LEFT = true,
    RIGHT = true,
    TOPLEFT = true,
    TOPRIGHT = true,
    BOTTOMLEFT = true,
    BOTTOMRIGHT = true,
}

-- Our own frames, which DaylightUI only knows once they were shown: { key = the setting with a wish to forget its
-- spot }.
LayoutRules.MINE = { ["plugin.Lustre.dayarc"] = "dayArc.newSpot" }
for i, bar in ipairs(IB.BARS) do
    LayoutRules.MINE["plugin.Lustre.infobar" .. i] = "infoBar.bars." .. bar .. ".newSpot"
end

-- Others of ours that DaylightUI only knows once they were shown, and that have no such wish: { key = the name }.
LayoutRules.LATE = { ["plugin.Lustre.achievement"] = "Achievement banner" }

--- DaylightUI's frames and ours. What another plugin puts there is its own.
function LayoutRules.TakesSpot(key)
    return type(key) == "string"
        and #key <= LETTERS
        and string.find(key, "^[%w_%.]+$") ~= nil
        and (string.sub(key, 1, 7) ~= "plugin." or string.sub(key, 1, 14) == "plugin.Lustre.")
end

local function spot(key, value)
    if not LayoutRules.TakesSpot(key) or type(value) ~= "table" then
        return nil
    end
    local out = { s = 1 }
    if value.s ~= nil then
        if not number(value.s, 0.5, 2) then
            return nil
        end
        out.s = value.s
    end
    if value.pin ~= nil then
        if type(value.pin) ~= "string" or not CORNERS[value.pin] then
            return nil
        end
        out.pin = value.pin
    end
    local known = number(value.x, -FAR, FAR) and number(value.y, -FAR, FAR)
    if known then
        out.x, out.y = value.x, value.y
        if type(value.at) == "string" and CORNERS[value.at] then
            if number(value.ax, -FAR, FAR) and number(value.ay, -FAR, FAR) then
                out.at, out.ax, out.ay = value.at, value.ax, value.ay
            end
        end
        if value.at ~= nil and not out.at then
            return nil -- half a spot could stand anywhere
        end
    end
    if value.d == true then
        out.d = true
    elseif not known then
        return nil
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- A whole layout
-- ---------------------------------------------------------------------------------------------

function LayoutRules.Clean(layout)
    if type(layout) ~= "table" then
        return nil, 0
    end
    local out, count = { v = LayoutRules.VERSION, ours = {}, sizes = {}, spots = {} }, 0
    local function each(name, check)
        for key, value in pairs(type(layout[name]) == "table" and layout[name] or {}) do
            local clean
            if not issecretvalue(key) and not issecretvalue(value) then
                clean = check(key, value)
            end
            if clean == nil then
                count = count + 1
            else
                out[name][key] = clean
            end
        end
    end
    each("ours", LayoutRules.Check)
    each("sizes", size)
    each("spots", spot)
    -- An item stands in one place: the first one the Info Bar would find.
    local seen = {}
    for _, key in ipairs(LayoutRules.ORDER) do
        if out.ours[key] ~= nil and LayoutRules.IsList(key) then
            local once = {}
            for _, id in ipairs(LayoutRules.Listed(out.ours[key])) do
                if not seen[id] then
                    seen[id] = true
                    once[#once + 1] = id
                end
            end
            out.ours[key] = table.concat(once, " ")
        end
    end
    local screen = layout.screen
    if type(screen) == "table" and number(screen.w, 100, FAR) and number(screen.h, 100, FAR) then
        out.screen = { w = screen.w, h = screen.h }
    end
    if next(out.ours) == nil and next(out.sizes) == nil and next(out.spots) == nil then
        return nil, count
    end
    return out, count
end

function LayoutRules.Equal(a, b)
    if type(a) == "number" and type(b) == "number" then
        return math.abs(a - b) <= 0.002
    end
    return a == b
end

-- DaylightUI rounds a spot to whole pixels when it saves it.
local function close(a, b)
    return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= 1.01
end

function LayoutRules.SameSpot(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        return a == b
    elseif (a.d == true) ~= (b.d == true) or a.pin ~= b.pin or math.abs((a.s or 1) - (b.s or 1)) > 0.001 then
        return false
    elseif a.d then
        return true
    elseif a.at ~= nil and a.at == b.at then
        return close(a.ax, b.ax) and close(a.ay, b.ay) -- its center moves when its size does
    end
    -- DaylightUI saves a spot by another corner by itself, when a list grows another way. Its center stays.
    return close(a.x, b.x) and close(a.y, b.y)
end
