-- What other AddOns may use: the global LustreAPI, and through it the Info Bar (docs/plan/info-bar-sdk.md). API.md
-- beside this AddOn's .toc says it in full, for authors; tests/Lustre/infobar_api_v1.txt lists every promised name.
--
--   local bar, why = LustreAPI.InfoBar("Angler", 1, 0)     a handle, or nil and a word of WORDS
--   bar.Add("quests", { name = "Quests done", cells = function(get) return 3 end })
--   LustreAPI.Check("Angler")                              tells an author in chat what was offered and refused
--
-- An author's item becomes one for IB.Register here, with each of its functions wrapped. Nothing of it reaches View.lua
-- or Tip.lua unchecked, because an error there stops all bars. So:
--   * every value is asked with issecretvalue first, then checked, then copied
--   * every function of theirs runs in run(), which hands an error to the error catcher while their code is still on
--     the stack. An error in one item never touches another
--   * what we complain about begins with the path of their folder, so that an error catcher names their AddOn
--
-- A new major gets a builder of its own in MAJORS. The old one stays as it is until its end date.
local _, ns = ...
if not ns.me then
    return
end

local IB, API = ns.InfoBar, ns.API

local WORDS = { "addon", "version", "old", "gone", "off" } -- why there is no handle
local SOON = 0.1 -- seconds in which many updates of one item are one
local MOST = {
    name = 40, -- letters of an item's name
    text = 60, -- of a text or a label on the bar
    label = 48, -- of a row's label: more does not fit beside a control
    line = 200, -- of a text in the tooltip, and of a row's desc
    note = 24, -- of the AddOn's name beside an item in the page's list
    cells = 6,
    rows = 20,
    choices = 40,
    lines = 40, -- in a tooltip
    clicks = 4,
    refused = 30, -- complaints kept for Check
}

-- The promised names. infobar_public_spec.lua holds them against infobar_api_v1.txt, API.md and the types.
local function set(...)
    local out = {}
    for _, name in ipairs({ ... }) do
        out[name] = true
    end
    return out
end
local COLORS = set("TEXT", "VALUE", "LABEL", "TITLE", "GOOD", "WARN", "BAD", "OFF")
local CELL = set("text", "color", "dim", "icon", "label", "bar")
local BAR = set("value", "max", "color")
local LINE = set("icon", "left", "right", "color", "rightColor", "dim") -- of tip:Row
local CHOICE = set("id", "label")
local OURS = set("show", "iconStyle", "iconColor") -- the settings every item has; the player's alone
local COMMON = { "type", "label", "hidden" } -- of every row
local ROWS = { -- type -> what else a row of it has
    switch = { "key", "desc", "disabled" },
    slider = { "key", "desc", "disabled", "min", "max", "step" },
    color = { "key", "desc", "disabled" },
    choice = { "key", "desc", "disabled", "choices" },
    text = {},
}
for kind, names in pairs(ROWS) do
    local all = set(unpack(names))
    for _, name in ipairs(COMMON) do
        all[name] = true
    end
    ROWS[kind] = all
end

-- ---------------------------------------------------------------------------------------------
-- Checking values. A secret is never compared, cut or joined, so it is asked for first, everywhere.
-- ---------------------------------------------------------------------------------------------

local function is(value, kind)
    return not issecretvalue(value) and type(value) == kind
end

local function isMissing(value)
    return not issecretvalue(value) and value == nil
end

local function isNumber(value)
    return is(value, "number") and value == value and value > -math.huge and value < math.huge
end

-- A text or number as plain words without codes, or nil.
local function plain(value, most)
    if isNumber(value) then
        return tostring(value)
    elseif is(value, "string") then
        return IB.CleanText(string.gsub(value, "|n", " "), most)
    end
end

-- Something of an author's in a message of ours.
local function named(value)
    return issecretvalue(value) and "a secret value" or '"' .. IB.CleanText(tostring(value), MOST.name) .. '"'
end

-- { r, g, b } copied into a table, or nil.
local function copyColor(value, into)
    for i = 1, 3 do
        local part = value[i]
        if not isNumber(part) or part < 0 or part > 1 then
            return nil
        end
        into[i] = part
    end
    return into
end

-- A color word, or the copy of { r, g, b }. nil: neither.
local function colorOf(value, into)
    if is(value, "string") then
        return COLORS[value] and value or nil
    elseif is(value, "table") then
        return copyColor(value, into or {})
    end
end

local RIM = { 0.08, 0.92, 0.08, 0.92 } -- the game's square icons have a dark rim; a number loses it in Tip.lua
local art = {} -- file or atlas -> what Tip.lua draws, so that a read makes no table
local iconNames

-- An icon for Tip.lua: a name of API.md, a file, its number, or { atlas = "..." }. nil: none of them.
local function iconOf(value)
    if isNumber(value) then
        return value > 0 and value or nil
    elseif is(value, "table") then
        local atlas = value.atlas
        if not is(atlas, "string") or atlas == "" or string.find(atlas, "[|:%c]") then
            return nil
        end
        if not art[atlas] and C_Texture.GetAtlasInfo(atlas) then
            art[atlas] = { atlas = atlas }
        end
        return art[atlas]
    elseif not is(value, "string") or string.find(value, "[|:%c]") then
        return nil -- it would end the picture's code in a tooltip
    elseif string.find(value, "[\\/]") then
        if string.find(string.lower(value), "^interface[\\/]icons[\\/]") then
            art[value] = art[value] or { file = value, coords = RIM }
            return art[value]
        end
        return value
    end
    if not iconNames and IB.IconNames then
        iconNames = set(unpack(IB.IconNames()))
    end
    return iconNames and iconNames[value] and value or nil
end

-- ---------------------------------------------------------------------------------------------
-- Telling
-- ---------------------------------------------------------------------------------------------

-- Each AddOn that asked: folder -> { addon, name, asked = { major, minor, why }, entries = { key -> entry }, order =
-- { keys }, refused = { words }, handles = { major -> handle } }.
-- An entry is one item: { owner, key, id, name, item = the author's functions, defaults, rows = { key -> row } }.
local owners = {}

-- To the error catcher, and to Check. ns.Report says each thing once.
local function complain(owner, key, words)
    words = (key and "item " .. named(key) .. ": " or "") .. words
    for _, old in ipairs(owner.refused) do
        if old == words then
            return
        end
    end
    if #owner.refused < MOST.refused then
        owner.refused[#owner.refused + 1] = words
    end
    ns.Report(string.format("Interface/AddOns/%s/ Info Bar %s", owner.addon, words))
end

local function wrong(entry, ...)
    complain(entry.owner, entry.key, string.format(...))
end

-- Names fields we do not know: a typo, or something of a later version. The rest still works.
local function checkFields(entry, what, given, known)
    for field in pairs(given) do
        if not known[field] then
            wrong(entry, "%s has an unknown field %s", what, named(field))
        end
    end
end

-- Runs while the author's function is still on the stack, which a pcall would have thrown away.
local function caught(message)
    ns.Report(message)
end

-- Calls a function of an author's: whether it ran to its end, and its first answer.
local function run(fn, ...)
    local ok, answer = xpcall(fn, caught, ...)
    if ok then
        return true, answer
    end
    return false
end

local function refreshSoon()
    C_Timer.After(0, API.RefreshOptions)
end

local function breakItem(entry)
    if not IB.IsBroken(entry.id) then
        IB.BreakItem(entry.id)
        ns.Say(entry.name .. " stopped: an error in " .. entry.owner.name .. ".")
        refreshSoon() -- the page says so too
    end
end

-- ---------------------------------------------------------------------------------------------
-- Settings
-- ---------------------------------------------------------------------------------------------

-- Whether a value can stand for that default: of its kind, and what its row allows.
local function fits(entry, setting, value)
    local default, row = entry.defaults[setting], entry.rows[setting]
    if type(default) == "table" then
        return is(value, "table") and copyColor(value, {}) ~= nil
    elseif type(default) == "number" and not isNumber(value) or not is(value, type(default)) then
        return false
    elseif row and row.min then
        return value >= row.min and value <= row.max
    elseif row and row.choices then
        for _, choice in ipairs(row.choices) do
            if choice.id == value then
                return true
            end
        end
        return false
    end
    return true
end

local function known(entry, setting)
    if is(setting, "string") and entry.defaults[setting] ~= nil then
        return true
    end
    wrong(entry, "there is no setting %s in its defaults", named(setting))
    return false
end

-- What the player has, or the default when that is nothing this version knows.
local function getSetting(entry, setting)
    if not known(entry, setting) then
        return nil
    end
    local value = IB.ItemGet(entry.id, setting)
    if not fits(entry, setting, value) then
        value = entry.defaults[setting]
    end
    return IB.Copy(value)
end

local function setSetting(entry, setting, value)
    if not known(entry, setting) then
        return false
    elseif not fits(entry, setting, value) then
        wrong(entry, "a value that does not fit was given for the setting %s", named(setting))
        return false
    elseif type(value) == "table" then
        value = copyColor(value, {})
    end
    if not IB.ItemSet(entry.id, setting, value) then
        return false -- before login
    end
    refreshSoon()
    return true
end

-- ---------------------------------------------------------------------------------------------
-- Cells
-- ---------------------------------------------------------------------------------------------

-- One value of a cell or a tooltip that may be secret. Answers whether it will do, and what to show.
local function shown(value, most)
    if issecretvalue(value) or value == nil then
        return true, value
    end
    local words = plain(value, most)
    return words ~= nil, words
end

local function isAmount(value)
    return issecretvalue(value) or isNumber(value)
end

-- An icon or a label: nil = the item's own, false = none.
local function part(value, check, ...)
    if isMissing(value) then
        return true, nil
    elseif is(value, "boolean") and not value then
        return true, false
    end
    local out = check(value, ...)
    if out == "" then
        return true, false
    end
    return out ~= nil, out
end

-- Copies one cell into slot, which is kept for the item. Answers what was wrong, or nil.
local function copyCell(slot, data)
    local cell = slot.cell
    local ok, text = shown(data.text, MOST.text)
    cell.text = text
    if not ok then
        return "text is not a text or a number"
    end
    cell.color = nil
    if not isMissing(data.color) then
        cell.color = colorOf(data.color, slot.rgb)
        if not cell.color then
            return "color is not one of the color words or { r, g, b }"
        end
    end
    if not isMissing(data.dim) and not is(data.dim, "boolean") then
        return "dim is not true or false"
    end
    cell.dim = data.dim
    ok, cell.icon = part(data.icon, iconOf)
    if not ok then
        return "icon is not an icon"
    end
    ok, cell.label = part(data.label, plain, MOST.text)
    if not ok then
        return "label is not a text"
    end
    cell.bar = nil
    if not isMissing(data.bar) then
        local from, bar = data.bar, slot.bar
        if not is(from, "table") or not isAmount(from.value) or not isAmount(from.max) then
            return "bar is not { value, max }, both of them numbers"
        end
        bar.value, bar.max, bar.color = from.value, from.max, nil
        if not isMissing(from.color) then
            bar.color = colorOf(from.color, slot.barRgb)
            if not bar.color then
                return "the color of bar is not one of the color words or { r, g, b }"
            end
        end
        cell.bar = bar
    end
end

-- What an author's cells gave, as a list for View.lua. The tables are the item's own and used again each time.
local function readCells(entry, given)
    if isMissing(given) then
        return nil
    elseif issecretvalue(given) or type(given) ~= "table" then
        entry.one[1].text = given
        given = entry.one
    elseif #given == 0 then
        if next(given) ~= nil then
            wrong(entry, "cells gave one cell and not a list of them: { { text = 1 } }")
        end
        return nil
    end
    local out, count = entry.out, 0
    if #given > MOST.cells then
        wrong(entry, "cells gave more than %d cells", MOST.cells)
    end
    for i = 1, math.min(#given, MOST.cells) do
        local data, why = given[i], "is not a table"
        entry.slots[i] = entry.slots[i] or { cell = {}, bar = {}, rgb = {}, barRgb = {} }
        if is(data, "table") then
            checkFields(entry, "a cell", data, CELL)
            if is(data.bar, "table") then
                checkFields(entry, "the bar of a cell", data.bar, BAR)
            end
            why = copyCell(entry.slots[i], data)
        end
        if why then
            wrong(entry, "a cell was left out: %s", why)
        else
            count = count + 1
            out[count] = entry.slots[i].cell
        end
    end
    entry.one[1].text = nil
    for i = count + 1, #out do
        out[i] = nil
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- The tooltip. What the author writes is kept first and drawn when their function came to its end, so an error in the
-- middle leaves no half a tooltip, and a tip that is used later writes on nobody else's.
-- ---------------------------------------------------------------------------------------------

local TIP = {} -- name -> function(entry, page, ...): checks the arguments and puts a line on the page

local function put(page, name, ...)
    if page.count >= MOST.lines then
        page.over = true
        return
    end
    page.count = page.count + 1
    page[page.count] = { name, ... }
end

-- Whether an optional color will do; the copy of it.
local function inkOf(value)
    if isMissing(value) then
        return true, nil
    end
    local color = colorOf(value)
    return color ~= nil, color
end

function TIP.Title(entry, page, name, value)
    local words = plain(name, MOST.line)
    local ok, right = shown(value, MOST.line)
    if not words or not ok then
        wrong(entry, "tip:Title needs a name, and a text or a number as its value")
    end
    put(page, "Title", words or entry.name, right) -- a secret may not even be asked whether it is there
end

function TIP.Head(entry, page, text)
    local words = plain(text, MOST.line)
    if words then
        put(page, "Head", words)
    else
        wrong(entry, "tip:Head needs a text")
    end
end

local function rowOf(given)
    if not is(given, "table") then
        return nil, "a row is not a table"
    end
    local ok, left = shown(given.left, MOST.line)
    local row = { left = left }
    if not ok then
        return nil, "left is not a text or a number"
    end
    ok, row.right = shown(given.right, MOST.line)
    if not ok then
        return nil, "right is not a text or a number"
    end
    ok, row.color = inkOf(given.color)
    if ok then
        ok, row.rightColor = inkOf(given.rightColor)
    end
    if not ok then
        return nil, "a color is not one of the color words or { r, g, b }"
    elseif not isMissing(given.dim) and not is(given.dim, "boolean") then
        return nil, "dim is not true or false"
    end
    row.dim = given.dim
    ok, row.icon = part(given.icon, iconOf)
    if not ok then
        return nil, "icon is not an icon"
    end
    return row
end

function TIP.Row(entry, page, given)
    local row, why = rowOf(given)
    if row then
        checkFields(entry, "a row of the tooltip", given, LINE)
        put(page, "Row", row)
    else
        wrong(entry, "tip:Row: %s", why)
    end
end

function TIP.Bar(entry, page, value, max, text, color)
    local ok, words = shown(text, MOST.text)
    local fine, ink = inkOf(color)
    if isAmount(value) and isAmount(max) and ok and fine then
        put(page, "Bar", value, max, words, ink)
    else
        wrong(entry, "tip:Bar needs two numbers, and may have a text and a color")
    end
end

function TIP.Text(entry, page, text, color)
    local ok, words = shown(text, MOST.line)
    local fine, ink = inkOf(color)
    if ok and fine and not isMissing(words) then
        put(page, "Text", words, ink)
    else
        wrong(entry, "tip:Text needs a text, and may have a color")
    end
end

function TIP.More(entry, page, count)
    if not isNumber(count) then
        wrong(entry, "tip:More needs a number")
    elseif count >= 1 then
        put(page, "More", math.floor(count))
    end
end

function TIP.List(entry, page, rows, max)
    if not is(rows, "table") or not (isMissing(max) or isNumber(max) and max >= 1) then
        wrong(entry, "tip:List needs a list of rows, and may have how many of them to show")
        return
    end
    max = math.floor(max or 12)
    for i = 1, math.min(max, #rows) do
        TIP.Row(entry, page, rows[i])
    end
    TIP.More(entry, page, #rows - max)
end

function TIP.Rule(_, page)
    put(page, "Rule")
end

function TIP.Click(entry, page, words)
    words = plain(words, MOST.line)
    if words and #page.clicks < MOST.clicks then
        page.clicks[#page.clicks + 1] = words
    else
        wrong(entry, "tip:Click needs a text, and there are at most %d of them", MOST.clicks)
    end
end

-- The stand-in an author writes on, one for each item. entry.paper is the page while one is being filled, else nil.
local function newTip(entry)
    local tip = {}
    for name, fn in pairs(TIP) do
        tip[name] = function(self, ...)
            if issecretvalue(self) or self ~= tip then
                wrong(entry, "write tip:%s(...), with a colon", name)
            elseif not entry.paper then
                wrong(entry, "tip:%s was called when no tooltip was being filled", name)
            else
                fn(entry, entry.paper, ...)
            end
        end
    end
    return tip
end

local function fillTip(entry, real)
    local page = { count = 0, clicks = {} }
    if entry.item.tooltip and not entry.noTip then
        entry.tip = entry.tip or newTip(entry)
        entry.paper = page
        local ok = run(entry.item.tooltip, entry.tip, entry.get)
        entry.paper = nil
        if not ok then
            entry.noTip = true -- until a reload
            page = { count = 0, clicks = {} }
        end
    end
    -- A heading or a line across with nothing below it would stand over our own last line.
    while page.count > 0 and (page[page.count][1] == "Head" or page[page.count][1] == "Rule") do
        page.count = page.count - 1
    end
    if not page[1] or page[1][1] ~= "Title" then
        real:Title(entry.name)
    end
    for i = 1, page.count do
        local line = page[i]
        real[line[1]](real, line[2], line[3], line[4], line[5])
    end
    if page.over then
        real:Text("and more", "OFF")
    end
    real:Source(entry.owner.name)
    for _, words in ipairs(page.clicks) do
        real:Click(words)
    end
end

-- ---------------------------------------------------------------------------------------------
-- Reading again
-- ---------------------------------------------------------------------------------------------

local function isOff()
    return IB.Get("others") == false
end

local function again(entry)
    entry.waits = nil
    if isOff() or IB.IsBroken(entry.id) then
        return
    end
    if entry.item.available then
        local now = IB.Available(entry.id)
        if now ~= entry.there or IB.IsLive(entry.id) and not now then
            entry.there = now
            IB.Apply()
            API.RefreshOptions()
        end
    end
    IB.Refresh(entry.id) -- does nothing while it is on no bar that shows
end

-- Many calls in a moment are one read. Nothing waits for an item that nobody sees.
local function update(entry)
    if entry.waits or isOff() or not (entry.item.available or IB.IsLive(entry.id)) then
        return
    end
    entry.waits = true
    C_Timer.After(SOON, function()
        ns.Try(again, entry)
    end)
end

-- ---------------------------------------------------------------------------------------------
-- Checking an item
-- ---------------------------------------------------------------------------------------------

local function checkDefaults(entry, given)
    local out = {}
    for setting, value in pairs(given) do
        local kind = is(value, "table") and "table" or not issecretvalue(value) and type(value)
        local copy = value
        if kind == "table" then
            copy = copyColor(value, {})
        end
        if not is(setting, "string") or not string.find(setting, "^%a[%w_]*$") then
            wrong(
                entry,
                "the setting %s needs a name of letters, digits and _ that begins with a letter",
                named(setting)
            )
        elseif OURS[setting] then
            wrong(entry, "the setting %s is the player's, for every item", named(setting))
        elseif copy == nil or not (kind == "table" or kind == "boolean" or kind == "string" or isNumber(value)) then
            wrong(entry, "the default of %s is not a switch, a number, a text or { r, g, b }", named(setting))
        else
            out[setting] = copy
        end
    end
    return out
end

-- The player sees only events the game has and an AddOn may hear.
local function checkEvents(entry, given)
    local out = {}
    for i = 1, #given do
        local one = given[i]
        local list = is(one, "table") and one or { one }
        local event, copy = list[1], nil
        if not is(event, "string") or not C_EventUtils.IsEventValid(event) then
            wrong(entry, "the game has no event %s", named(event))
        elseif string.find(event, "^COMBAT_LOG_") then
            wrong(entry, "%s is closed to AddOns", event)
        elseif C_EventUtils.IsCallbackEvent and C_EventUtils.IsCallbackEvent(event) then
            wrong(entry, "%s is not one a frame can hear", event)
        elseif #list == 1 then
            copy = event
        else
            copy = { event }
            for k = 2, #list do
                if not is(list[k], "string") or list[k] == "" then
                    wrong(entry, "%s was given a unit that is no text", event)
                    copy = nil
                    break
                end
                copy[k] = list[k]
            end
        end
        out[#out + 1] = copy
    end
    return out
end

local function checkChoices(given)
    local out, seen = {}, {}
    if not is(given, "table") then
        return nil
    end
    for i = 1, math.min(#given, MOST.choices) do
        local one = given[i]
        local id = is(one, "table") and one.id
        local label = is(one, "table") and plain(one.label, MOST.text) or nil
        if not (is(id, "string") or isNumber(id)) or not label or seen[id] then
            return nil
        end
        seen[id] = true
        out[i] = { id = id, label = label }
    end
    return out[1] and out or nil
end

-- What a row of an author's is asked: hidden or disabled. After an error the answer is yes, as on all our pages.
local function asks(entry, fn)
    return fn
        and function()
            local ok, answer = run(fn, entry.get)
            return not ok or issecretvalue(answer) or not not answer
        end
end

-- Our list of choices takes no "disabled", so a choice that cannot be changed offers only what it is.
local function choiceRow(entry, row, disabled)
    local function current()
        local now = getSetting(entry, row.key)
        for _, choice in ipairs(row.choices) do
            if choice.id == now then
                return choice
            end
        end
    end
    return ns.PageKit.MenuRow({
        label = row.label,
        search = "info bar item",
        choices = function()
            return disabled and disabled() and { current() } or row.choices
        end,
        current = current,
        choose = function(id)
            if not (disabled and disabled()) then
                ns.PageKit.Record(function()
                    setSetting(entry, row.key, id)
                end)
            end
        end,
        changed = function()
            return not (disabled and disabled()) and getSetting(entry, row.key) ~= entry.defaults[row.key]
        end,
        reset = function()
            setSetting(entry, row.key, entry.defaults[row.key])
        end,
        key = "item " .. entry.id .. " " .. row.key,
        nothing = "",
    })
end

local KINDS = { switch = "toggle", slider = "slider", color = "color" } -- our words -> DaylightUI's
local VALUES = { switch = "boolean", slider = "number", color = "table" } -- what a row's default has to be

-- One row, checked: it, or nil and what is wrong with it.
local function checkRow(entry, given)
    local kind = is(given, "table") and is(given.type, "string") and given.type or nil
    if not kind or not ROWS[kind] then
        return nil, "its type is not switch, slider, color, choice or text"
    end
    checkFields(entry, "a row of options", given, ROWS[kind])
    local row = { type = kind, label = plain(given.label, kind == "text" and MOST.line or MOST.label) }
    if not row.label or row.label == "" then
        return nil, "it has no label"
    end
    for _, name in ipairs({ "hidden", "disabled" }) do
        if is(given[name], "function") then
            row[name] = given[name]
        elseif not isMissing(given[name]) then
            return nil, name .. " is not a function"
        end
    end
    if kind == "text" then
        return row
    end
    row.key, row.desc = given.key, plain(given.desc, MOST.line)
    if not is(row.key, "string") or entry.defaults[row.key] == nil then
        return nil, "its key is not in defaults"
    elseif entry.rows[row.key] then
        return nil, "there is a row for its key already"
    end
    local default = entry.defaults[row.key]
    if VALUES[kind] and type(default) ~= VALUES[kind] then
        return nil, "the default of its key is of another kind"
    elseif kind == "slider" then
        row.min, row.max, row.step = given.min, given.max, given.step
        if isMissing(row.step) then
            row.step = 1
        end
        if not (isNumber(row.min) and isNumber(row.max) and isNumber(row.step)) then
            return nil, "min, max and step are not numbers"
        elseif row.min >= row.max or row.step <= 0 or default < row.min or default > row.max then
            return nil, "its default is not between min and max"
        end
    elseif kind == "choice" then
        row.choices = checkChoices(given.choices)
        entry.rows[row.key] = row
        if not row.choices or not fits(entry, row.key, default) then
            entry.rows[row.key] = nil
            return nil, "choices is not a list of { id, label } with the default in it"
        end
    end
    entry.rows[row.key] = row
    return row
end

-- The author's rows as Page.lua takes them: DaylightUI's, with short keys.
local function checkOptions(entry, given)
    local out = {}
    if #given > MOST.rows then
        wrong(entry, "options has more than %d rows", MOST.rows)
    end
    for i = 1, math.min(#given, MOST.rows) do
        local row, why = checkRow(entry, given[i])
        if not row then
            wrong(entry, "row %d of options was left out: %s", i, why)
        else
            local hidden, disabled = asks(entry, row.hidden), asks(entry, row.disabled)
            if row.type == "choice" then
                local menu = choiceRow(entry, row, disabled)
                menu.hidden = hidden
                out[#out + 1] = menu
                if row.desc then -- API.md promises it below the row
                    out[#out + 1] = { type = "text", label = row.desc, hidden = hidden }
                end
            else
                out[#out + 1] = {
                    type = KINDS[row.type] or "text",
                    key = row.key,
                    label = row.label,
                    desc = row.desc,
                    min = row.min,
                    max = row.max,
                    step = row.step,
                    hidden = hidden,
                    disabled = disabled,
                }
            end
        end
    end
    return out
end

local function ofKind(kind, words)
    return function(entry, value, field)
        if is(value, kind) then
            return value
        end
        wrong(entry, "%s is not %s", field, words)
    end
end
local FUNCTION, LIST = ofKind("function", "a function"), ofKind("table", "a list")

-- field -> function(entry, value, field): what we keep of it, or nil after a complaint. options comes after defaults.
local ITEM = {
    name = function(_, value)
        return value -- asked before all others
    end,
    cells = FUNCTION,
    label = function(entry, value)
        local ok, label = part(value, plain, MOST.text)
        if not ok then
            wrong(entry, "label is not a text or false")
        end
        return label
    end,
    icon = function(entry, value)
        if is(value, "function") then
            return value
        end
        local icon = iconOf(value)
        if not icon then
            wrong(entry, "icon is not a name of API.md, a file, its number or { atlas }")
        end
        return icon
    end,
    events = LIST,
    event = FUNCTION,
    every = function(entry, value)
        if not isNumber(value) then
            wrong(entry, "every is not a number of seconds")
            return nil
        elseif value < 1 then
            wrong(entry, "every is less than 1, so it is 1")
        end
        return math.max(1, value)
    end,
    start = FUNCTION,
    stop = FUNCTION,
    available = FUNCTION,
    defaults = LIST,
    options = LIST,
    tooltip = FUNCTION,
    click = FUNCTION,
}

-- "My_Mod" is "My_5fMod": never ambiguous, without a dot, and never with two _ in a row.
local function savedId(addon, key)
    local folder = string.gsub(addon, "[^A-Za-z0-9]", function(byte)
        return string.format("_%02x", string.byte(byte))
    end)
    return "x__" .. folder .. "__" .. key
end

local function register(entry)
    local item, id = entry.item, entry.id
    local icon = item.icon
    if type(icon) == "function" then
        icon = function()
            local ok, answer = run(item.icon, entry.get)
            if not ok then
                breakItem(entry)
                return nil
            elseif isMissing(answer) or is(answer, "boolean") and not answer then
                return nil
            end
            local good = iconOf(answer)
            if not good then
                wrong(entry, "icon gave something that is not an icon")
            end
            return good
        end
    end
    IB.Register({
        id = id,
        from = entry.owner.name,
        name = entry.name,
        label = item.label == nil and entry.name or item.label,
        icon = icon,
        events = item.events,
        event = function(event, ...)
            if IB.IsBroken(id) then
                return false
            end
            if item.event then
                local ok, answer = run(item.event, event, ...)
                if not ok then
                    breakItem(entry)
                    return false
                elseif is(answer, "boolean") and not answer then
                    return false
                end
            end
            update(entry)
            return false -- it is read a little later, with whatever else comes by then
        end,
        every = item.every,
        start = item.start and function()
            if not run(item.start) then
                breakItem(entry)
            end
        end,
        stop = item.stop and function()
            run(item.stop)
        end,
        available = function()
            if isOff() then
                return false
            elseif not item.available then
                return true
            end
            local ok, answer = run(item.available)
            if ok and issecretvalue(answer) then
                wrong(entry, "available gave a secret value")
                ok = false
            end
            local there = ok and answer ~= false
            if not there then
                entry.there = false -- so that the next update sees that it is back
            end
            return there
        end,
        defaults = entry.defaults,
        options = item.options and function()
            return item.options
        end,
        cells = function()
            local ok, given = run(item.cells, entry.get)
            if not ok then
                breakItem(entry)
                return nil
            end
            return readCells(entry, given)
        end,
        tip = function(real)
            fillTip(entry, real)
        end,
        click = item.click and function(button, frame)
            run(item.click, button, frame)
        end,
    })
end

local function add(owner, key, given)
    local function refuse(words)
        complain(owner, key, words)
        return false, words
    end
    if not is(key, "string") or not string.find(key, "^[%w_]+$") or #key > MOST.name then
        return refuse("bar.Add(key, item) needs a key of letters, digits and _. Write it with a dot, not a colon")
    elseif owner.entries[key] then
        return refuse("there is an item with this key already")
    elseif not is(given, "table") then
        return refuse("bar.Add(key, item) needs a table for the item")
    end
    local name = is(given.name, "string") and plain(given.name, MOST.name) or ""
    if name == "" then
        return refuse("it has no name")
    elseif not is(given.cells, "function") then
        return refuse("it has no function cells")
    end
    local entry = {
        owner = owner,
        key = key,
        id = savedId(owner.addon, key),
        name = name,
        item = {},
        defaults = {},
        rows = {},
        slots = {},
        out = {},
        one = { {} },
    }
    entry.get = function(setting)
        return getSetting(entry, setting)
    end
    checkFields(entry, "the item", given, ITEM)
    for field, check in pairs(ITEM) do
        if not isMissing(given[field]) then
            entry.item[field] = check(entry, given[field], field)
        end
    end
    entry.defaults = checkDefaults(entry, entry.item.defaults or {})
    entry.item.events = checkEvents(entry, entry.item.events or {})
    entry.item.options = entry.item.options and checkOptions(entry, entry.item.options)
    owner.entries[key] = entry
    owner.order[#owner.order + 1] = key
    register(entry)
    return true
end

-- ---------------------------------------------------------------------------------------------
-- The handle and the global
-- ---------------------------------------------------------------------------------------------

-- No call of ours raises an error into the file of an author: the rest of their AddOn has to load.
local function safely(fn)
    return function(...)
        local ok, answer, more = ns.Try(fn, ...)
        if ok then
            return answer, more
        end
        return false
    end
end

local function firstHandle(owner)
    local function with(fn, default)
        return safely(function(key, ...)
            local entry = is(key, "string") and owner.entries[key]
            if not entry then
                complain(
                    owner,
                    key,
                    "there is no item with this key. Write it with a dot, not a colon: bar.Get(key, ...)"
                )
                return default
            end
            return fn(entry, ...)
        end)
    end
    return {
        Add = safely(function(key, item)
            return add(owner, key, item)
        end),
        Update = with(function(entry)
            update(entry)
        end),
        Get = with(getSetting),
        Set = with(setSetting, false),
        IsShown = with(function(entry)
            return IB.IsLive(entry.id) and not IB.IsBroken(entry.id)
        end, false),
        IsUpright = with(function(entry)
            return IB.Upright(entry.id)
        end, false),
    }
end

-- major -> { minor, make(owner), ends = the day its support ends, once that is announced }.
local MAJORS = { { minor = 0, make = firstHandle } }

local function ownerOf(addon)
    local owner = owners[addon]
    if not owner then
        local ok, title = ns.Try(C_AddOns.GetAddOnMetadata, addon, "Title")
        local name = ok and plain(title, MOST.name) or ""
        owner = {
            addon = addon,
            name = name ~= "" and name or addon,
            entries = {},
            order = {},
            refused = {},
            handles = {},
        }
        owners[addon] = owner
    end
    return owner
end

local function open(addon, major, minor)
    if not is(addon, "string") or addon == "" or not C_AddOns.DoesAddOnExist(addon) then
        ns.Report("LustreAPI.InfoBar: there is no AddOn with the folder " .. named(addon))
        return nil, "addon"
    end
    local owner = ownerOf(addon)
    if isMissing(minor) then
        minor = 0
    end
    if not isNumber(major) or not isNumber(minor) then
        complain(owner, nil, "LustreAPI.InfoBar(addon, major, minor) needs two numbers")
        return nil, "version"
    end
    local why
    if major > #MAJORS or MAJORS[major] and minor > MAJORS[major].minor then
        why = "old"
    elseif not MAJORS[major] then
        why = "gone"
    elseif type(ns.Get) ~= "function" or type(IB.Get("bars")) ~= "table" then
        why = "off" -- DaylightUI gives a plugin it refuses no settings
    end
    owner.asked = { major = major, minor = minor, why = why }
    if why then
        return nil, why
    end
    owner.handles[major] = owner.handles[major] or MAJORS[major].make(owner)
    return owner.handles[major]
end

local WHY = {
    old = "This Lustre is older than that.",
    gone = "Lustre no longer has it.",
    off = "DaylightUI does not let Lustre run.",
}

local function stateOf(entry)
    local id = entry.id
    local where = IB.Where(id)
    if IB.IsBroken(id) then
        return "stopped by an error, until a reload"
    elseif isOff() then
        return "the player switched off items of other AddOns"
    elseif not IB.Available(id) then
        return "its available() says no"
    elseif IB.IsLive(id) then
        return "shown"
    end
    return where and "on a bar that is not shown" or "on no bar"
end

local function check(addon)
    local owner = is(addon, "string") and owners[addon]
    if not owner then
        ns.Say(named(addon) .. " has not asked for the Info Bar.")
        return
    end
    local asked = owner.asked
    if asked then
        local now = MAJORS[#MAJORS]
        ns.Say(
            string.format(
                "%s asked for Info Bar %s.%s. This Lustre has %d.%d.%s",
                owner.name,
                asked.major,
                asked.minor,
                #MAJORS,
                now.minor,
                asked.why and " " .. WHY[asked.why] or ""
            )
        )
        local ends = MAJORS[asked.major] and MAJORS[asked.major].ends
        if ends then
            ns.Say("Info Bar " .. asked.major .. " is supported until " .. ends .. ".")
        end
    end
    for _, key in ipairs(owner.order) do
        local entry = owner.entries[key]
        ns.Say(string.format("%s (%s): %s.", entry.name, key, stateOf(entry)))
    end
    for _, words in ipairs(owner.refused) do
        ns.Say("Refused: " .. words .. ".")
    end
end

LustreAPI = {
    versions = { InfoBar = { #MAJORS, MAJORS[#MAJORS].minor } }, -- to read; we never do
    InfoBar = function(addon, major, minor)
        local ok, handle, why = ns.Try(open, addon, major, minor)
        if ok then
            return handle, why
        end
        return nil, "off"
    end,
    Check = function(addon)
        ns.Try(check, addon)
    end,
}

-- ---------------------------------------------------------------------------------------------
-- For our own page and the specs
-- ---------------------------------------------------------------------------------------------

--- Which AddOns offer items: { { name, count } }, by name. A new table.
function IB.Offers()
    local out = {}
    for _, owner in pairs(owners) do
        if owner.order[1] then
            out[#out + 1] = { name = owner.name, count = #owner.order }
        end
    end
    table.sort(out, function(a, b)
        return a.name < b.name
    end)
    return out
end

--- An AddOn's name, short enough to stand beside an item.
function IB.ShortFrom(item)
    return IB.CleanText(item.from, MOST.note)
end

-- The promised names, for the contract spec alone.
IB.Public = {
    majors = MAJORS,
    words = WORDS,
    colors = COLORS,
    item = ITEM,
    cell = CELL,
    bar = BAR,
    line = LINE,
    rows = ROWS,
    choice = CHOICE,
    tip = TIP,
}
