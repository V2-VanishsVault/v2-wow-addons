-- The list of things the Info Bar can show (docs/plan/info-bar.md). An item's file calls IB.Register, and this file
-- gives it its events and its timer, reads it, and tells Bars.lua what changed. All of that only while the item stands
-- on a bar that is shown.
--
--   IB.Register({
--       id = "durability",          the name in the settings; keep it once shipped
--       name = "Durability",        on the page and in the tooltip of the drag
--       label = "Durability",       on the bar, when the player wants words; left out: no words
--       icon = "anvil",             a name in Icons.lua, a file, its number, or a function that gives one
--       events = { "A", { "UNIT_AURA", "player" } },   an event, or one with the units it is about
--       event = function(event, ...) end,   sees each event first; false = nothing to draw again
--       every = 1,                  seconds between two reads, or a function(get) that gives them or nil (asked after
--                                   each read). Only where the game has no event
--       start = function() end, stop = function() end,   when it goes on a shown bar and leaves it
--       defaults = { worst = true },  its settings, beside show ("icon" or "label"), iconStyle ("solid" or "color")
--                                   and iconColor ({ r, g, b }, or false for white)
--       options = function(get, set) end,   rows for the page
--       available = function() end, nil or true: it can be used now
--       cells = function(get) end,  what the bar shows: a list of cells, or nil for nothing now
--       tip = function(tip, get) end,   Tip.lua says what tip can do
--       still = true,               its tooltip is not filled again while it is up
--       click = function(button, frame) end,   "LeftButton" or "RightButton"
--       from = "Angler",            the AddOn that offers it; only Public.lua sets this
--       secure = function() end,    attributes for a secure button, { type1 = "item", item1 = "item:6948" }
--   })
--
-- A cell: { icon, label, text, secret, color, dim, bar = { value, max, color }, custom }, each optional.
--   icon, label    the first cell takes the item's own when it has none; false = none at all. Of the two, one shows.
--                  An icon that is a table may have solidColor = { r, g, b }: its color in the solid style, before the
--                  player's
--   text           a plain string or number; on an upright bar (IB.Upright(id)) it wraps
--   color          a word of API.Colors() or { r, g, b }, for text and secret. "BAD" puts a text on a red badge
--   secret         a value that may be secret: shown unread, on one line, at a fixed width
--   custom(parent, height, room)   draws the cell itself on parent and gives back its width and height. Called at each
--                  read, so keep what was made. room = how wide it may be on an upright bar, else nil
--
-- get(key) reads one of the item's settings. After an error in cells, start or an event the item is off until a
-- reload, so that one item cannot take the bar with it.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local items, order = {}, {}
local live = {} -- id -> { frame, ticker, every } while it is on a shown bar
local broken = {} -- id -> true after an error of its own
local dirty, asked = {}, false

local SHARED = { show = "icon", iconStyle = "color", iconColor = false }

--- Adds an item; the top of this file says what one is.
function IB.Register(item)
    assert(type(item.id) == "string" and string.match(item.id, "^[%w_]+$"), "an item needs an id of letters")
    assert(not items[item.id], "there is an item " .. item.id .. " already")
    assert(type(item.name) == "string" and type(item.cells) == "function", "an item needs a name and cells")
    item.get = function(key)
        return IB.ItemGet(item.id, key)
    end
    item.set = function(key, value)
        return IB.ItemSet(item.id, key, value)
    end
    items[item.id] = item
    order[#order + 1] = item.id
    IB.Apply()
    if IB.LateItem then -- Page.lua, once its cards are made
        IB.LateItem(item)
    end
    return item
end

--- What was registered under this id, or nil.
function IB.Item(id)
    return items[id]
end

--- One of an item's settings, or its default. A table is the saved one: copy it before changing it (IB.Copy).
function IB.ItemGet(id, key)
    local saved = IB.Get("items." .. id .. "." .. key)
    if saved ~= nil then
        return saved
    end
    local own = items[id] and items[id].defaults
    if own and own[key] ~= nil then
        return own[key]
    end
    return SHARED[key]
end

--- Saves one. The bar follows at once.
function IB.ItemSet(id, key, value)
    return IB.Set("items." .. id .. "." .. key, value)
end

--- True when an item can be used now: it is there, in one piece, and says so itself.
function IB.Available(id)
    local item = items[id]
    if not item or broken[id] then
        return false
    elseif not item.available then
        return true
    end
    local ok, answer = ns.Try(item.available)
    return ok and (answer == nil or answer == true)
end

--- True after an error of the item's own, for the page.
function IB.IsBroken(id)
    return broken[id] == true
end

--- Every item, in the order of the .toc: { id, name, from, icon, available, bar, section, index }; the last three are
--- nil for one that is on no bar, from is nil for one of ours. A new table.
function IB.Items()
    local where = {}
    for bar, sections in pairs(IB.AllPlaces()) do
        for section, list in pairs(sections) do
            for index, id in ipairs(list) do
                where[id] = { bar, section, index }
            end
        end
    end
    local out = {}
    for i, id in ipairs(order) do
        local at = where[id] or {}
        out[i] = {
            id = id,
            name = items[id].name,
            from = items[id].from,
            icon = items[id].icon,
            available = IB.Available(id),
            bar = at[1],
            section = at[2],
            index = at[3],
        }
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- Events and timers
-- ---------------------------------------------------------------------------------------------

local function breakItem(id)
    broken[id] = true
    IB.Apply() -- off the bar
end
IB.BreakItem = breakItem -- for View.lua, which calls an item's custom

local function setTimer(state, item, id)
    local every = item.every
    if type(every) == "function" then
        local ok, answer = ns.Try(every, item.get)
        every = ok and answer or nil
    end
    if every == state.every then
        return
    end
    state.every = every
    if state.ticker then
        state.ticker:Cancel()
        state.ticker = nil
    end
    if type(every) == "number" and every > 0 then
        state.ticker = C_Timer.NewTicker(math.max(0.1, every), function()
            IB.Refresh(id)
        end)
    end
end

local frames = {} -- id -> the frame that hears its events; a frame cannot be thrown away, so it is kept

local function listen(id, item)
    local frame = frames[id]
    if not frame then
        frame = CreateFrame("Frame")
        frames[id] = frame
        frame:SetScript("OnEvent", function(_, event, ...)
            if item.event then
                local ok, answer = ns.Try(item.event, event, ...)
                if not ok then
                    breakItem(id)
                    return
                elseif answer == false then
                    return
                end
            end
            IB.Refresh(id)
        end)
    end
    for _, event in ipairs(item.events or {}) do
        -- The game raises an error for an event it does not know. The others still count.
        if type(event) == "table" then
            ns.Try(frame.RegisterUnitEvent, frame, unpack(event))
        else
            ns.Try(frame.RegisterEvent, frame, event)
        end
    end
end

local function stop(id)
    local state = live[id]
    live[id], dirty[id] = nil, nil
    if state.ticker then
        state.ticker:Cancel()
    end
    if frames[id] then
        frames[id]:UnregisterAllEvents()
    end
    if items[id].stop then
        ns.Try(items[id].stop)
    end
end

--- For Bars.lua: which items stand on a shown bar now ({ [id] = true }). Starts and stops the others.
function IB.SetLive(want)
    local gone = {}
    for id in pairs(live) do
        if not want[id] then
            gone[#gone + 1] = id
        end
    end
    for _, id in ipairs(gone) do
        stop(id)
    end
    for id in pairs(want) do
        if not live[id] then
            live[id] = {}
            if items[id].start and not ns.Try(items[id].start) then
                breakItem(id)
            else
                listen(id, items[id])
            end
        end
    end
end

function IB.IsLive(id)
    return live[id] ~= nil
end

-- ---------------------------------------------------------------------------------------------
-- Reading
-- ---------------------------------------------------------------------------------------------

--- An item's icon now, as it was registered or as its function says.
function IB.IconOf(item)
    if type(item.icon) == "function" then
        local ok, icon = ns.Try(item.icon, item.get)
        return ok and icon or nil
    end
    return item.icon
end

--- What an item shows now: its cells, then the icon and the label for the first of them, for when it has none of its
--- own. An empty list when it has nothing to show, or after an error.
function IB.Read(id)
    local item = items[id]
    if not item or broken[id] then
        return {}
    end
    local ok, cells = ns.Try(item.cells, item.get)
    if not ok then
        breakItem(id)
        return {}
    end
    if live[id] then
        setTimer(live[id], item, id)
    end
    if type(cells) ~= "table" or not cells[1] then
        return {}
    end
    return cells, IB.IconOf(item), item.label
end

local function flush()
    asked = false
    local now = dirty
    dirty = {}
    for id in pairs(now) do
        if live[id] then
            IB.Draw(id)
        end
    end
    IB.Settle()
    for id in pairs(now) do
        IB.Tip.Again(id)
    end
end
-- An error here is ours, not an item's: it stops the bars (Bars.lua), once.
local safely

--- Reads an item again and draws what changed. Many calls in one frame are one read.
function IB.Refresh(id)
    if not live[id] then
        return
    end
    dirty[id] = true
    if not asked then
        asked = true
        safely = safely or IB.Guard(flush)
        C_Timer.After(0, safely)
    end
end

--- Reads every item that is on a shown bar again.
function IB.RefreshAll()
    for id in pairs(live) do
        IB.Refresh(id)
    end
end
