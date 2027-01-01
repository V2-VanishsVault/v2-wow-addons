-- The Info Bar's settings (docs/plan/info-bar.md, ADR-0137): the four bars, their sections, and which item stands
-- where. Reads, changes and repairs them. No frames, and nothing here runs by itself.
--
--   IB.Items(), IB.Where(id), IB.Places(bar, section)   what there is and where it stands
--   IB.Choices()                                        the bars and sections that can take an item now
--   IB.Add(id, bar, section, index), IB.Move(...), IB.Remove(id)
--
-- An item stands in one place at a time. An index is the item's place in the list once it is there; none = at the end.
-- DaylightUI hands out its saved tables themselves, so a list is copied, changed, and saved in one piece.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar or {}
ns.InfoBar = IB

--- The ids of the bars and of a bar's sections. They are saved: keep them.
IB.BARS = { "b1", "b2", "b3", "b4" }
IB.SECTIONS = { "s1", "s2", "s3", "s4", "s5" }
IB.EDGES = { "bottom", "top", "left", "right" }
IB.WIDTHS = { "fit", "fixed", "full" }
IB.TEXT_EFFECTS = { "auto", "none", "shadow", "outline", "both" }

--- The least a bar that stands upright is wide: an icon over a few letters.
IB.LEAST_UPRIGHT = 40

local ROOT = "infoBar."
local LEAST_HEIGHT, MOST_HEIGHT = 14, 120
local LEAST_LENGTH, MOST_LENGTH = 60, 8000
local FLAT = { "Left", "Left Center", "Center", "Right Center", "Right" }
local UPRIGHT = { "Top", "Upper Center", "Center", "Lower Center", "Bottom" }
local EDGE_WORDS = { bottom = "bottom", top = "top", left = "left side", right = "right side" }

-- The first layout. An item that does not exist is left out of the drawing, so the order is all that matters here.
local FIRST = {
    s1 = { "currency", "durability", "bags" },
    s3 = { "clock" },
    s5 = { "location", "performance" },
}

local function indexOf(list, value)
    for i, one in ipairs(list) do
        if one == value then
            return i
        end
    end
end

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for k, v in pairs(value) do
        out[k] = copy(v)
    end
    return out
end
IB.Copy = copy

--- One setting under infoBar: IB.Get("locked"), IB.Get("bars.b1.edge"). A table is the saved one: never change it.
function IB.Get(key)
    return ns.Get(ROOT .. key)
end

--- Saves one. False before login.
function IB.Set(key, value)
    return ns.Set(ROOT .. key, value)
end

function IB.IsOn()
    return IB.Get("on") == true
end

-- ---------------------------------------------------------------------------------------------
-- Bars
-- ---------------------------------------------------------------------------------------------

local function between(value, least, most, default)
    if type(value) ~= "number" or value ~= value then
        value = default
    end
    return math.max(least, math.min(most, value))
end

--- A bar as it should be drawn, every value checked: { id, on, edge, upright, width, length, height, look, textEffect,
--- sections = { s1 = true, ... } }. A new table. textEffect "auto" stays that only on DaylightUI's own look, where the
--- text follows DaylightUI.
function IB.Bar(bar)
    local saved = IB.Get("bars." .. bar)
    saved = type(saved) == "table" and saved or {}
    local first = ns.Default(ROOT .. "bars." .. bar)
    local edge = indexOf(IB.EDGES, saved.edge) and saved.edge or first.edge
    local upright = edge == "left" or edge == "right"
    local out = {
        id = bar,
        on = saved.on == true,
        edge = edge,
        upright = upright,
        width = indexOf(IB.WIDTHS, saved.width) and saved.width or first.width,
        length = between(saved.length, LEAST_LENGTH, MOST_LENGTH, first.length),
        height = between(saved.height, upright and IB.LEAST_UPRIGHT or LEAST_HEIGHT, MOST_HEIGHT, first.height),
        look = type(saved.look) == "string" and saved.look or first.look,
        sections = {},
    }
    out.textEffect = indexOf(IB.TEXT_EFFECTS, saved.textEffect) and saved.textEffect or first.textEffect
    if out.textEffect == "auto" and out.look ~= "daylight" then
        out.textEffect = "both" -- to be read on any picture
    end
    for _, section in ipairs(IB.SECTIONS) do
        out.sections[section] = type(saved.sections) ~= "table" or saved.sections[section] ~= false
    end
    return out
end

--- "Bar 1 (bottom)".
function IB.BarName(bar)
    return string.format("Bar %d (%s)", indexOf(IB.BARS, bar) or 0, EDGE_WORDS[IB.Bar(bar).edge])
end

--- What a section is called on this bar: "Left", or "Top" when the bar stands upright.
function IB.SectionName(bar, section)
    return (IB.Bar(bar).upright and UPRIGHT or FLAT)[indexOf(IB.SECTIONS, section) or 0] or ""
end

-- ---------------------------------------------------------------------------------------------
-- Places
-- ---------------------------------------------------------------------------------------------

-- The entries of a saved list in order, also over holes a damaged file left.
local function entries(list)
    local keys, out = {}, {}
    if type(list) == "table" then
        for key in pairs(list) do
            if type(key) == "number" then
                keys[#keys + 1] = key
            end
        end
    end
    table.sort(keys)
    for i, key in ipairs(keys) do
        out[i] = list[key]
    end
    return out, #keys
end

-- Every list as it should be: only ids, each once, the first place wins. An id nobody registered stays: its item may
-- come back with a later version. The second answer says which lists the saved ones differ from.
local function clean()
    local saved = IB.Get("places")
    local seen, out, wrong = {}, {}, {}
    for _, bar in ipairs(IB.BARS) do
        out[bar] = {}
        for _, section in ipairs(IB.SECTIONS) do
            local was = type(saved) == "table" and type(saved[bar]) == "table" and saved[bar][section] or nil
            local list = {}
            local old, count = entries(was)
            for _, id in ipairs(old) do
                if type(id) == "string" and id ~= "" and not seen[id] then
                    seen[id] = true
                    list[#list + 1] = id
                end
            end
            out[bar][section] = list
            if #list ~= count or was ~= nil and type(was) ~= "table" then
                wrong[#wrong + 1] = { bar, section }
            end
        end
    end
    return out, wrong
end

local function save(bar, section, list)
    return IB.Set("places." .. bar .. "." .. section, list)
end

--- The ids in a section, in order. A new table.
function IB.Places(bar, section)
    local all = clean()
    return all[bar] and all[bar][section] or {}
end

--- Every place at once: places.b1.s1 = { ids }. A new table; for who asks about many.
function IB.AllPlaces()
    return (clean())
end

--- Where an item stands: bar, section, index. nil when it is on no bar.
function IB.Where(id)
    for bar, sections in pairs(clean()) do
        for section, list in pairs(sections) do
            local index = indexOf(list, id)
            if index then
                return bar, section, index
            end
        end
    end
end

--- Whether an item stands on an upright bar now. Its texts have little width there.
function IB.Upright(id)
    local bar = IB.Where(id)
    return bar ~= nil and IB.Bar(bar).upright
end

--- The bars and sections that can take an item now: { { id, name, sections = { { id, name } } } }. Only bars that are
--- on, and their sections that are on.
function IB.Choices()
    local out = {}
    for _, id in ipairs(IB.BARS) do
        local bar = IB.Bar(id)
        if bar.on then
            local row = { id = id, name = IB.BarName(id), sections = {} }
            for _, section in ipairs(IB.SECTIONS) do
                if bar.sections[section] then
                    row.sections[#row.sections + 1] = { id = section, name = IB.SectionName(id, section) }
                end
            end
            if row.sections[1] then
                out[#out + 1] = row
            end
        end
    end
    return out
end

-- Puts an item into a list; at(list) says where, the item itself already taken out.
local function put(id, bar, section, at)
    if type(id) ~= "string" or not string.match(id, "^[%w_]+$") then
        return false, "item"
    elseif not indexOf(IB.BARS, bar) then
        return false, "bar"
    elseif not indexOf(IB.SECTIONS, section) then
        return false, "section"
    end
    local all = clean()
    local fromBar, fromSection = IB.Where(id)
    local list = all[bar][section]
    local was = table.concat(list, " ")
    local old = indexOf(list, id)
    if old then
        table.remove(list, old)
    end
    local index = math.floor(at(list) or #list + 1)
    table.insert(list, math.max(1, math.min(#list + 1, index)), id)
    if table.concat(list, " ") == was then
        return true
    end
    -- The new place first: when something stops us between the two, the item is there twice, which is repaired.
    if not save(bar, section, list) then
        return false, "login"
    end
    if fromBar and not (fromBar == bar and fromSection == section) then
        local left = all[fromBar][fromSection]
        table.remove(left, indexOf(left, id))
        save(fromBar, fromSection, left)
    end
    return true
end

--- Moves an item that is on a bar, or adds it. Answers true, or false and what was wrong: "item", "bar", "section",
--- "login" (too early).
function IB.Move(id, bar, section, index)
    return put(id, bar, section, function()
        return index
    end)
end

--- Adds an item; one that stands elsewhere moves. Bar and section may be left out while there is only one to choose
--- from (IB.Choices), else the answer is false and "bar" or "section": ask the player.
function IB.Add(id, bar, section, index)
    local choices = IB.Choices()
    if bar == nil then
        if #choices ~= 1 then
            return false, "bar"
        end
        bar = choices[1].id
    end
    if section == nil then
        for _, choice in ipairs(choices) do
            if choice.id == bar and #choice.sections == 1 then
                section = choice.sections[1].id
            end
        end
    end
    return IB.Move(id, bar, section, index)
end

--- Moves an item to stand before another one of that section, or at its end (before = nil).
function IB.MoveBefore(id, bar, section, before)
    if before == id then
        return true -- where it is
    end
    return put(id, bar, section, function(list)
        return before and indexOf(list, before)
    end)
end

--- Takes an item off its bar. False when it was on none.
function IB.Remove(id)
    local bar, section, index = IB.Where(id)
    if not bar then
        return false
    end
    local list = IB.Places(bar, section)
    table.remove(list, index)
    return save(bar, section, list)
end

--- Saves the lists without what does not belong in them. For login.
function IB.Repair()
    local all, wrong = clean()
    for _, place in ipairs(wrong) do
        save(place[1], place[2], all[place[1]][place[2]])
    end
end

--- The first layout, once: only when the bar was never on and nothing has been placed.
function IB.Seed()
    if IB.Get("seeded") == true or not IB.Set("seeded", true) then
        return
    end
    for _, sections in pairs(clean()) do
        for _, list in pairs(sections) do
            if list[1] then
                return
            end
        end
    end
    for section, list in pairs(FIRST) do
        save("b1", section, copy(list))
    end
end

--- Everything as it was before the player touched it, for the page's "Reset page". The bar is off then.
function IB.Reset()
    return ns.Set("infoBar", copy(ns.Default("infoBar")))
end
