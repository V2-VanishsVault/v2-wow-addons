-- The register of helpers, and what starts and stops them. A helper is one file with one switch. It calls ns.Helper
-- once and puts its functions on the table it gets back:
--
--   local helper = ns.Helper("trades", {       the id is also the key of the switch, which is always off at first
--       name = "Trade log",                    the card's title
--       page = "players",                      one of Helpers.PAGES
--       line = "Keeps your last trades.",      what it does, in a sentence or two
--       search = "log history",                optional: more words that find the switch in the options' search
--       defaults = { tradesChat = false },     its other settings. A key belongs to one helper only
--       rows = { ... },                        DaylightUI's option rows, after the switch. Page.lua dims them while the
--   })                                         helper is off, and hides them when it cannot run
--   function helper.Start() end                the switch went on, or the player logged in with it on
--   function helper.Stop() end                 optional: undo what Start did, beyond what is let go by itself
--   function helper.Changed(path) end          optional: one of its other settings changed while it runs
--   function helper.Reset() end                optional: "Reset page" puts back a setting that a custom row of it holds
--   function helper.Missing() end              optional: true, or words for the card, when the game lacks a call
--
-- Until it has a Start a helper is not built: no card, no settings. What the helper may call, all of it let go by
-- itself when it stops, and doing nothing while it is off:
--
--   helper.On(event, fn)              fn(...) gets what the game sends with the event, without its name
--   helper.After(seconds, fn, name)   later, once. With a name: nothing new while one of that name still waits
--   helper.AfterFight(name, fn)       now, or when the fight ends. A newer fn takes the older one's place
--   helper.IsRunning()
--   helper.Guard(fn)                  for functions others call, such as a button's: works while the helper is off too
--
-- The first error in any of these stops this helper until a reload. The others go on.
local _, ns = ...

if not ns.me then
    return
end

local Helpers = {}
ns.Helpers = Helpers

-- A page shows once a helper on it is built.
Helpers.PAGES = {
    { id = "bags", label = "Bags and gear", desc = "Macros that keep up with your bags, and a set to ride in." },
    { id = "quiet", label = "Peace and quiet", desc = "Less of what you do not want." },
    {
        id = "players",
        label = "Other players",
        desc = "Invites by whisper, a list of your trades, and thanks for a buff.",
    },
    { id = "moments", label = "Moments", desc = "A picture of each new level." },
}

local pages = {}
for _, page in ipairs(Helpers.PAGES) do
    pages[page.id] = true
end

local all = {} -- in the .toc's order
local owners = {} -- a setting's key -> its helper

-- What a helper holds while it runs. Empty while it is off.
local function nothing()
    return { on = false, listeners = {}, timers = {}, waits = {} }
end

-- The helper stops. First nothing of it runs any more, then it puts back what it changed.
local function halt(helper, hold)
    if not hold.on then
        return
    end
    hold.on = false
    if hold.frame then
        hold.frame:UnregisterAllEvents()
    end
    for _, timer in pairs(hold.timers) do
        timer:Cancel()
    end
    hold.listeners, hold.timers, hold.waits, hold.hearsEnd = {}, {}, {}, nil
    if helper.Stop then
        ns.Try(helper.Stop)
    end
end

local function giveTools(helper)
    local hold = nothing()
    local guard = ns.Guard(helper.id, function()
        halt(helper, hold)
    end)
    helper.Guard = guard

    function helper.IsRunning()
        return hold.on
    end

    function helper.On(event, fn)
        if not hold.on then
            return
        end
        if not hold.frame then
            hold.frame = CreateFrame("Frame")
            hold.frame:SetScript("OnEvent", function(_, name, ...)
                local list = hold.listeners[name]
                for i = 1, list and #list or 0 do
                    if hold.listeners[name] == list then -- else one of them stopped the helper
                        list[i](...)
                    end
                end
            end)
        end
        local list = hold.listeners[event]
        if not list then
            hold.frame:RegisterEvent(event)
            list = {}
            hold.listeners[event] = list
        end
        list[#list + 1] = guard(fn)
    end

    function helper.After(seconds, fn, name)
        local key, run = name or {}, guard(fn)
        if not hold.on or hold.timers[key] then
            return
        end
        hold.timers[key] = C_Timer.NewTimer(seconds, function()
            hold.timers[key] = nil
            run()
        end)
    end

    function helper.AfterFight(name, fn)
        if not hold.on then
            return
        elseif not InCombatLockdown() then
            hold.waits[name] = nil
            guard(fn)()
            return
        end
        hold.waits[name] = guard(fn)
        if not hold.hearsEnd then
            hold.hearsEnd = true
            helper.On("PLAYER_REGEN_ENABLED", function()
                local now = hold.waits
                hold.waits = {}
                for _, run in pairs(now) do
                    run()
                end
            end)
        end
    end

    function helper.Follow()
        local want = ns.Get(helper.id) == true and not ns.broken[helper.id] and not Helpers.MissingWords(helper)
        if want and not hold.on then
            hold.on = true
            guard(helper.Start)()
        elseif not want then
            halt(helper, hold)
        end
    end
end

--- Adds a helper and gives its table back. See the top of this file.
function ns.Helper(id, helper)
    assert(type(id) == "string" and string.find(id, "^%a+$"), "a helper's id is letters only")
    assert(ns.IsText(helper.name) and ns.IsText(helper.line), id .. ": a name and a line, please")
    assert(pages[helper.page], id .. ": no such page")
    helper.defaults = helper.defaults or {}
    helper.rows = helper.rows or {}
    assert(helper.defaults[id] == nil, id .. ": the switch is always off at first")
    local keys = { id }
    for key in pairs(helper.defaults) do
        keys[#keys + 1] = key
    end
    for _, key in ipairs(keys) do
        assert(not owners[key], id .. ": the key " .. key .. " is taken")
    end
    for _, key in ipairs(keys) do
        owners[key] = helper
    end
    helper.id = id
    giveTools(helper)
    all[#all + 1] = helper
    return helper
end

--- The helpers that are built, in the .toc's order.
function Helpers.Built()
    local built = {}
    for _, helper in ipairs(all) do
        if helper.Start then
            built[#built + 1] = helper
        end
    end
    return built
end

--- Why the helper cannot run in this game at all, for its card, or nil.
function Helpers.MissingWords(helper)
    if not helper.Missing then
        return nil
    end
    local ok, missing = ns.Try(helper.Missing)
    if ok and not missing then
        return nil
    end
    return ok and ns.IsText(missing) and missing or "The game does not offer this."
end

--- Starts each helper whose switch is on.
function Helpers.StartAll()
    for _, helper in ipairs(Helpers.Built()) do
        helper.Follow()
    end
end

--- A setting of ours changed. DaylightUI calls this outside a fight only, so a switch flipped in one counts after it.
function Helpers.Changed(path)
    local key = string.match(path, "^[^.]+")
    local helper = owners[key]
    if not helper or not helper.Start then
        return
    elseif key == helper.id then
        helper.Follow()
    elseif helper.Changed and helper.IsRunning() then
        helper.Guard(helper.Changed)(path)
    end
end

--- A line on the page that is there only while words() has something to say. For a helper's rows too.
function ns.TextRow(words)
    return {
        type = "text",
        label = function()
            return words() or ""
        end,
        hidden = function()
            return words() == nil
        end,
    }
end
