-- Starts a game with our fake of DaylightUI, for the specs of this AddOn.
local Daylight = dofile("tests/stubs/daylightui.lua")

local Boot = { ADDON = "Sundry", TITLE = "Sundry", COLOR = "f6bb0c" }
Boot.SAYS = "|cff" .. Boot.COLOR .. "Sundry|r: " -- how each of our lines in chat starts

--- opts: saved = our settings in DaylightUI's profile; char = this character's saved table; daylight = options of the
--- fake; install = fn(game), before our files load: the game's calls a helper needs go into game.session.env here;
--- adapter = fn(ns, game), as one more helper's file, just before Page.lua; combat = true: the login is in a fight;
--- login = false: stop before it.
--- Returns { session, ns, dui, module, login, set, card, row, shows, words, events, timers }.
function Boot.start(Harness, opts)
    opts = opts or {}
    local session = Harness.new()
    local game = { session = session }
    local daylight = { saved = { [Boot.ADDON] = opts.saved } }
    for key, value in pairs(opts.daylight or {}) do
        daylight[key] = value
    end
    game.dui = Daylight.install(session, daylight)
    session.env.SundryCharDB = opts.char
    -- The harness keeps no list of what waits: count the timers that are still to come.
    local NewTimer = session.env.C_Timer.NewTimer
    local waiting = {}
    session.env.C_Timer.NewTimer = function(seconds, fn)
        local timer
        timer = NewTimer(seconds, function(...)
            waiting[timer] = nil
            fn(...)
        end)
        waiting[timer] = seconds
        return timer
    end
    if opts.install then
        opts.install(game)
    end
    session.world.beforeFile = function(path)
        if opts.adapter and string.find(path, "/Page.lua", 1, true) then
            opts.adapter(session.ns[Boot.ADDON], game)
        end
    end
    game.framesBefore = #session.world.frames
    game.ns = session:load(Boot.ADDON)
    game.module = game.dui.fake.modules[Boot.ADDON]

    function game.login()
        session.world.combat = opts.combat == true
        game.dui.fake.login()
        session:fire("PLAYER_LOGIN")
        session:fire("PLAYER_ENTERING_WORLD", true, false)
        session:flush()
        return game
    end
    --- How many frames we have made.
    function game.ownFrames()
        return #session.world.frames - game.framesBefore
    end
    --- The player changes one of our settings.
    function game.set(key, value)
        game.dui.fake.playerSets(Boot.ADDON, key, value)
    end
    --- How many of our frames listen to this event.
    function game.listeners(event)
        local count = 0
        for i = game.framesBefore + 1, #session.world.frames do
            if (session.world.events[event] or {})[session.world.frames[i]] then
                count = count + 1
            end
        end
        return count
    end
    --- The seconds of each timer that still waits and was not cancelled.
    function game.timers()
        local out = {}
        for timer, seconds in pairs(waiting) do
            if not timer:IsCancelled() then
                out[#out + 1] = seconds
            end
        end
        return out
    end
    --- The card with this title, and its page, or nil.
    function game.card(name)
        for _, page in ipairs(game.module.options.pages) do
            for _, group in ipairs(page.groups) do
                if group.label == name then
                    return group, page
                end
            end
        end
    end
    --- The row of one setting, by its key.
    function game.row(key)
        for _, page in ipairs(game.module.options.pages) do
            for _, group in ipairs(page.groups) do
                for _, item in ipairs(group.items) do
                    if item.key == key then
                        return item
                    end
                end
            end
        end
    end
    function game.shows(row)
        local hidden = row.hidden
        if type(hidden) == "function" then
            hidden = hidden(game.ns.Get)
        end
        return not hidden
    end
    --- All lines that show on a card, as one text.
    function game.words(name)
        local out = {}
        for _, item in ipairs(game.card(name).items) do
            if item.type == "text" and game.shows(item) then
                out[#out + 1] = type(item.label) == "function" and item.label() or item.label
            end
        end
        return table.concat(out, "\n")
    end
    if opts.login ~= false then
        game.login()
    end
    return game
end

return Boot
