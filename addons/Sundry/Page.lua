-- Our settings and their pages in DaylightUI's options. The last file: all helpers are registered by now. Everything
-- here is made from what they registered (Core/Helpers.lua), so a new helper needs no change in this file.
-- In a fight a change is saved at once and acts when the fight ends: DaylightUI itself calls OnSettingChanged only
-- then. Its message SettingChanged comes at once, so the card can say that the switch waits.
local ADDON, ns = ...

if not ns.me then
    return
end

local Helpers = ns.Helpers

local defaults = {}

-- A row's own hidden or disabled: true, false, nothing, or a function.
local function ask(value, get)
    if type(value) == "function" then
        return value(get) == true
    end
    return value == true
end

local function status(helper)
    if ns.broken[helper.id] then
        return ns.ErrorWords('"' .. helper.name .. '"')
    elseif InCombatLockdown() and ns.Get(helper.id) and not helper.IsRunning() then
        return "You are in a fight. This starts when it ends."
    end
    return nil
end

-- The switch goes onto the card's title, and the card is closed while it is off.
local function card(helper)
    local id, missing = helper.id, Helpers.MissingWords(helper)
    defaults[id] = false
    for key, value in pairs(helper.defaults) do
        defaults[key] = value
    end
    if missing then -- no switch: there is nothing to turn on
        return {
            label = helper.name,
            items = { { type = "text", label = helper.line }, { type = "text", label = missing } },
        }
    end
    local items = {
        { type = "toggle", key = id, label = helper.name, desc = helper.line, search = helper.search },
        { type = "text", label = helper.line },
        ns.TextRow(function()
            return status(helper)
        end),
    }
    for _, row in ipairs(helper.rows) do
        local hidden, disabled = row.hidden, row.disabled
        row.hidden = function(get)
            return ns.broken[id] ~= nil or ask(hidden, get)
        end
        if row.type ~= "text" then
            -- Search shows a row without its card, so each says for itself that the helper is off.
            row.disabled = function(get)
                return get(id) ~= true or ask(disabled, get)
            end
        end
        items[#items + 1] = row
    end
    return { label = helper.name, switch = id, items = items }
end

-- The line at the top of a page: how many of its settings are changed, and hidden while none is (ADR-0196). Hidden rows
-- and those in a card that is closed are left out: the player would look for them in vain. A row of our own says with
-- changed() whether it is.
local function changedRow(groups)
    local function count()
        local n = 0
        for _, group in ipairs(groups) do
            for _, item in ipairs(group.items) do
                local closed = group.switch and item.key ~= group.switch and ns.Get(group.switch) ~= true
                if item.type ~= "text" and item.key and not closed and not (item.hidden and item.hidden(ns.Get)) then
                    local changed
                    if item.type == "custom" then
                        changed = item.changed ~= nil and item.changed()
                    else
                        changed = ns.API.IsDefault(ADDON, item.key) == false
                    end
                    n = n + (changed and 1 or 0)
                end
            end
        end
        return n
    end
    return ns.TextRow(function()
        local ok, n = ns.Try(count)
        if not ok or n == 0 then
            return nil
        end
        return n == 1 and "1 setting on this page is changed" or n .. " settings on this page are changed"
    end)
end

-- "Reset page": DaylightUI puts back its own kinds of rows, and we what our custom rows hold.
local function resetOf(helpers)
    return function()
        for _, helper in ipairs(helpers) do
            if helper.Reset then
                ns.Try(helper.Reset)
            end
        end
    end
end

local pages = {}
for _, page in ipairs(Helpers.PAGES) do
    local groups, here = {}, {}
    for _, helper in ipairs(Helpers.Built()) do
        if helper.page == page.id then
            groups[#groups + 1] = card(helper)
            here[#here + 1] = helper
        end
    end
    if #groups > 0 then
        table.insert(groups, 1, { label = "", items = { changedRow(groups) } })
        pages[#pages + 1] =
            { id = page.id, label = page.label, desc = page.desc, groups = groups, resetAll = resetOf(here) }
    end
end
-- In the sidebar: the Overview first, then the others by their names (ADR-0213).
table.sort(pages, function(a, b)
    return string.lower(a.label) < string.lower(b.label)
end)
if ns.Overview then -- only words and a picture: without it all else works
    table.insert(pages, 1, ns.Overview.Page(ns.API))
end

ns.DUI:RegisterModule(ADDON, {
    plugin = ADDON,
    label = ns.TITLE,
    defaults = defaults,
    options = { pages = pages },
    OnEnable = function()
        ns.me.On("SettingChanged", function(scope)
            if scope == ADDON then
                ns.RefreshPage()
            end
        end)
        Helpers.StartAll()
    end,
    OnSettingChanged = function(_, path)
        Helpers.Changed(path)
        ns.RefreshPage()
    end,
})

-- /dui sundry opens our first page, and with welcome, news or overlaps after it that window (Welcome/Kit.lua).
ns.me.RegisterCommand("sundry", function(rest)
    local function open()
        ns.Try(ns.API.OpenOptions, ADDON .. "." .. pages[1].id)
    end
    if ns.WelcomeCommand then
        ns.WelcomeCommand(rest, open)
    else
        open()
    end
end, "/dui sundry - open " .. ns.TITLE .. "'s options, or with welcome, news or overlaps that window")
