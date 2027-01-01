-- The Info Bar's settings (docs/plan/info-bar.md, ADR-0137): the four bars, their sections, and which item stands
-- where. Reads, changes and repairs them. No frames, and nothing here runs by itself.
--
--   IB.Items(), IB.Where(id), IB.Places(bar, section)   what there is and where it stands
--   IB.Choices()                                        the bars and sections that can take an item now
--   IB.Add(id, bar, section, index), IB.Move(...), IB.Remove(id)
--   IB.SetPlace(bar, place), IB.SetUpright(bar, on), IB.SetName(bar, text)
--
-- Where a bar is and which way it runs are two settings (ADR-0149): place is one of IB.SPOTS, way is "auto" (upright at
-- the left and right, else flat), "flat" or "upright". Up to 2026-12-30 one setting, edge, said both: IB.Migrate.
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
IB.SPOTS = { "top", "bottom", "left", "right", "free" } -- where a bar is; "free" = where the player puts it
IB.WIDTHS = { "fit", "fixed", "full" }
IB.TEXT_EFFECTS = { "auto", "none", "shadow", "outline", "both" }

--- The least a bar that stands upright is wide: an icon over a few letters.
IB.LEAST_UPRIGHT = 40

local ROOT = "infoBar."
local LEAST_HEIGHT, MOST_HEIGHT = 14, 120
local LEAST_LENGTH, MOST_LENGTH = 60, 8000
IB.LEAST_LENGTH = LEAST_LENGTH
local THICK, THICK_UPRIGHT = 24, 64 -- what a bar gets when it is turned, as a new one has
IB.THICK, IB.THICK_UPRIGHT = THICK, THICK_UPRIGHT
IB.NAME_LETTERS = 24
local FLAT = { "Left", "Left Center", "Center", "Right Center", "Right" }
local UPRIGHT = { "Top", "Upper Center", "Center", "Lower Center", "Bottom" }

-- The first layout. An item that does not exist is left out of the drawing, so the order is all that matters here.
local FIRST = {
    s1 = { "currency", "durability", "bags" },
    s3 = { "clock" },
    s5 = { "location", "performance" },
}

-- Items that are part of another one now: old id -> new id. On 2026-12-30 "Stats and XP" went into Spec.
local MERGED = { stats = "spec" }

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

--- One setting under infoBar: IB.Get("locked"), IB.Get("bars.b1.place"). A table is the saved one: never change it.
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

-- An old edge that was not moved yet, from an imported profile, says where the bar is.
local function placeOf(saved, first)
    if saved.edge ~= "free" and indexOf(IB.SPOTS, saved.edge) then
        return saved.edge
    end
    return indexOf(IB.SPOTS, saved.place) and saved.place or first.place
end

local function stands(place)
    return place == "left" or place == "right"
end

--- A bar as it should be drawn, every value checked: { id, on, place, upright, along, width, widthKey, length, height,
--- look, textEffect, sections = { s1 = true, ... } }. along = it runs along its edge; false on a free one, and on one
--- that was turned against its edge. widthKey = the setting its width comes from: those two have one of their own,
--- because "the whole edge" means nothing there. A new table. textEffect "auto" stays that only on DaylightUI's own
--- look, where the text follows DaylightUI.
function IB.Bar(bar)
    local saved = IB.Get("bars." .. bar)
    saved = type(saved) == "table" and saved or {}
    local first = ns.Default(ROOT .. "bars." .. bar)
    local place = placeOf(saved, first)
    local upright = stands(place)
    if saved.way == "flat" or saved.way == "upright" then
        upright = saved.way == "upright"
    end
    local along = place ~= "free" and upright == stands(place)
    local widthKey = along and "width" or "freeWidth"
    local out = {
        id = bar,
        on = saved.on == true,
        place = place,
        upright = upright,
        along = along,
        width = indexOf(IB.WIDTHS, saved[widthKey]) and saved[widthKey] or first[widthKey],
        widthKey = widthKey,
        length = between(saved.length, LEAST_LENGTH, MOST_LENGTH, first.length),
        height = between(saved.height, upright and IB.LEAST_UPRIGHT or LEAST_HEIGHT, MOST_HEIGHT, first.height),
        look = type(saved.look) == "string" and saved.look or first.look,
        freeX = between(saved.freeX, -MOST_LENGTH, MOST_LENGTH, 0),
        freeY = between(saved.freeY, -MOST_LENGTH, MOST_LENGTH, 0),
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

-- Saves where a bar is. An old edge goes, or it would win over the new place.
local function savePlace(bar, place)
    local key = "bars." .. bar .. "."
    if IB.Get(key .. "edge") ~= nil then
        IB.Set(key .. "edge", nil)
    end
    IB.Set(key .. "place", place)
end

--- Puts a bar elsewhere. It turns as the new place has it, unless the player turned it by hand. pulled = the player
--- dragged it off its edge in unlock mode: then it stays as it is, where it is.
function IB.SetPlace(bar, place, pulled)
    local key, now = "bars." .. bar .. ".", IB.Bar(bar)
    if not indexOf(IB.SPOTS, place) or place == now.place then
        return
    end
    local usual = stands(place)
    if pulled then
        IB.Set(key .. "way", now.upright == usual and "auto" or now.upright and "upright" or "flat")
        if place == "free" then
            IB.Set(key .. "freeWidth", now.width)
        end
        IB.stays = true -- Bars.lua hears the change at once, and must not throw the spot away
        savePlace(bar, place)
        IB.stays = nil
        return
    end
    local way = IB.Get(key .. "way")
    if way == (usual and "upright" or "flat") then
        IB.Set(key .. "way", "auto") -- no longer something of its own
    end
    savePlace(bar, place)
    local turned = IB.Bar(bar).upright
    if turned ~= now.upright then -- a bar as thick as before would be far too wide, or too thin
        IB.Set(key .. "height", turned and THICK_UPRIGHT or THICK)
    end
end

--- Turns a bar: upright, or flat.
function IB.SetUpright(bar, on)
    local key, now = "bars." .. bar .. ".", IB.Bar(bar)
    if on ~= now.upright then
        IB.Set(key .. "way", on == stands(now.place) and "auto" or on and "upright" or "flat")
        IB.Set(key .. "height", on and THICK_UPRIGHT or THICK)
    end
end

--- Moves the old setting edge to place. The bars stay where they are.
function IB.Migrate()
    for _, bar in ipairs(IB.BARS) do
        if IB.Get("bars." .. bar .. ".edge") ~= nil then
            local place = IB.Bar(bar).place
            IB.stays = true
            savePlace(bar, place)
            IB.stays = nil
        end
    end
end

--- A text that can stand in any other: no color, picture or link codes, on one line, at most that many letters (not
--- bytes). May be empty.
function IB.CleanText(text, most)
    if type(text) ~= "string" then
        return ""
    elseif #text <= most and not string.find(text, "[|%c\128-\255]") and not string.find(text, "^ ") then
        if not string.find(text, "  ", 1, true) and not string.find(text, " $") then
            return text -- the usual one, read many times
        end
    end
    text = string.gsub(text, "||", "|") -- a box gives a typed | twice
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|cn[^:|]*:", "")
    text = string.gsub(text, "|T[^|]*|t", "")
    text = string.gsub(text, "|A[^|]*|a", "")
    text = string.gsub(text, "|H[^|]*|h", "")
    text = string.gsub(text, "|[hr]", "")
    text = string.gsub(text, "|", "") -- whatever is left is no code any more
    text = string.gsub(text, "[%c%s]+", " ")
    text = string.gsub(text, "^ ", "")
    local letters = {}
    -- Whole letters only: half of one is not drawn.
    for letter in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
        if #letters == most then
            break
        end
        letters[#letters + 1] = letter
    end
    return (string.gsub(table.concat(letters), " $", ""))
end

--- What the player typed, as a name: at most IB.NAME_LETTERS letters. May be empty.
function IB.CleanName(text)
    return IB.CleanText(text, IB.NAME_LETTERS)
end

local function plainName(bar)
    return "Bar " .. (indexOf(IB.BARS, bar) or 0)
end

--- The player's name for a bar, or "Bar 1".
function IB.BarName(bar)
    local name = IB.CleanName(IB.Get("bars." .. bar .. ".name")) -- also a name of an imported profile
    return name ~= "" and name or plainName(bar)
end

--- Names a bar. Nothing, or its number, gives "Bar 1" again. Answers the name it has then.
function IB.SetName(bar, text)
    local name = IB.CleanName(text)
    if name == plainName(bar) then
        name = ""
    end
    if IB.Get("bars." .. bar .. ".name") ~= name then
        IB.Set("bars." .. bar .. ".name", name)
    end
    return IB.BarName(bar)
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

-- Where an id stands in all lists: { bar, section, list, index }.
local function spotOf(all, id)
    for bar, sections in pairs(all) do
        for section, list in pairs(sections) do
            local index = indexOf(list, id)
            if index then
                return { bar = bar, section = section, list = list, index = index }
            end
        end
    end
end

local function isSeen(spot)
    local bar = IB.Bar(spot.bar)
    return bar.on and bar.sections[spot.section]
end

-- Every list as it should be: only ids, each once, the first place wins. An id nobody registered stays: its item may
-- come back with a later version. One that is part of another item now becomes that item where it stands, or goes when
-- that one has a place already: of the two places, the one the player sees counts. The second answer says which lists
-- the saved ones differ from.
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
    for old, new in pairs(MERGED) do
        local at, now = seen[old] and spotOf(out, old), seen[new] and spotOf(out, new)
        if at then
            if now and (isSeen(now) or not isSeen(at)) then
                table.remove(at.list, at.index)
            else
                at.list[at.index] = new
                if now then
                    table.remove(now.list, now.index) -- another list: two spots in one are seen alike
                    wrong[#wrong + 1] = { now.bar, now.section }
                end
            end
            wrong[#wrong + 1] = { at.bar, at.section }
        end
    end
    return out, wrong
end

local function save(bar, section, list)
    return IB.Set("places." .. bar .. "." .. section, list)
end

-- The same, and saves what was wrong. Before each change of one list: a merged item left in another would come back.
local function mend()
    local all, wrong = clean()
    for _, place in ipairs(wrong) do
        save(place[1], place[2], all[place[1]][place[2]])
    end
    return all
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
    local all = mend()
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
    mend()
    local list = IB.Places(bar, section)
    table.remove(list, index)
    return save(bar, section, list)
end

--- Saves the lists without what does not belong in them, and old settings as they are now. For login.
function IB.Repair()
    IB.Migrate()
    mend()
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

--- Everything as it was before the player touched it, for the page's "Reset page". The bar is off then. The first
--- layout is in it, which the open page would make in the next frame: as a second change it would cost the player the
--- step in DaylightUI's Undo.
function IB.Reset()
    local fresh = copy(ns.Default("infoBar"))
    fresh.seeded = true
    for section, list in pairs(FIRST) do
        fresh.places.b1[section] = copy(list)
    end
    if IB.ForgetSpots then -- InfoBar/Bars.lua
        IB.ForgetSpots(fresh)
    end
    return ns.Set("infoBar", fresh)
end
