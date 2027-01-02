-- /lightningbug and /lbug. "/lbug replace" turns BugGrabber off when it blocks Lightning Bug
-- (ADR-0022): typing it is already deliberate, so it runs at once, unlike the window's button. It does not
-- reload, because the game refuses that from an AddOn: chat asks for /reload.
-- "/lbug minimap" sets the minimap button (ADR-0102); "/lbug lock", "unlock" and "reset" are the
-- bug button's.
local addonName, ns = ...

local function say(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd35aLightning Bug|r: " .. text)
end
ns.Say = say

-- The line that says how to get the bug button or the minimap button back, when both are off
-- (ADR-0102).
local function bothHiddenHint()
    local hint = ns.MinimapButton and ns.MinimapButton.BothHiddenHint()
    if hint then
        say(hint)
    end
end

local ON = { on = true, yes = true, ["true"] = true, ["1"] = true }
local OFF = { off = true, no = true, ["false"] = true, ["0"] = true }

-- Settings players may change from chat: name -> what it does.
local TOGGLES = {
    locals = "keep each error's local variables",
    chain = "pass errors on to the game's own error handler",
    blocked = "record blocked and forbidden actions",
    warnings = "record the game's Lua warnings",
    chat = "print a chat line for each new problem",
    group = "group the list by AddOn",
    loadmessage = "print a chat line with the version when Lightning Bug loads",
}

local handlers = {}

function handlers.show()
    ns.Window.Toggle()
end

function handlers.about()
    ns.Window.Show(true)
end

function handlers.bugs()
    ns.Window.Open("bugs")
end

function handlers.blocks()
    ns.Window.Open("blocks")
end

function handlers.globals()
    ns.Window.Open("globals")
end

function handlers.cvars()
    ns.Window.Open("cvars")
end

function handlers.performance()
    ns.Window.Open("performance")
end

function handlers.perf(arg)
    if arg == "off" or arg == "window" or arg == "always" then
        ns.Profile.SetMode(arg)
        ns.Window.Refresh()
    end
    say("record performance: " .. ns.Store.Get("perf") .. ". /lbug perf off | window | always")
end

function handlers.settings()
    ns.Window.Open("settings")
end

function handlers.lock()
    ns.Button.SetLocked(true)
end

function handlers.unlock()
    ns.Button.SetLocked(false)
end

function handlers.reset()
    ns.Button.ResetPosition()
    say("button moved back to its first place.")
end

function handlers.clear()
    if ns.Button.ClearAll() == 0 then
        say("all problems cleared.")
    end
end

function handlers.status()
    local Capture, Store = ns.Capture, ns.Store
    local stats = Store.Stats()
    local mode = Capture.Check()
    if mode == "blocked" then
        -- One line: the advice may start with "Lightning Bug", which reads badly right after the
        -- chat prefix.
        local problem, advice = ns.Replace.Explain()
        say(string.format("%s, blocked: %s %s", ns.VERSION, problem, advice))
        if Capture.reloadBlocked then
            say("the game blocked Lightning Bug's reload, so the switch waits for you to type /reload.")
        end
    elseif mode == "chained" then
        say(string.format("%s, catching errors. %s", ns.VERSION, (ns.Replace.Slot())))
    elseif mode == "displaced" then
        say(string.format("%s. %s", ns.VERSION, (ns.Replace.Slot())))
    else
        say(string.format("%s, catching errors itself.", ns.VERSION))
    end
    local change = Capture.firstChange
    if change and mode ~= "native" and mode ~= "blocked" then
        -- Clues for finding who took the slot when no AddOn's name explains it.
        local at
        if change.at == "login" then
            at = "at login, after every AddOn had loaded"
        elseif change.at == "later" then
            at = "after login"
        else
            at = "when " .. change.at .. " loaded"
        end
        say(
            string.format(
                "the error handler was first seen changed %s; the new one is %s.",
                at,
                change.restored and "the handler that held the slot before Lightning Bug loaded"
                    or "not the one that held it before"
            )
        )
    end
    say(ns.Button.DescribeSound())
    local brokerProblem = ns.Broker and ns.Broker.Problem()
    if brokerProblem then
        say(brokerProblem)
    end
    if ns.MinimapButton and ns.MinimapButton.error then
        if ns.MinimapButton.IsAvailable() then
            say("minimap button: a call into LibDBIcon failed (" .. ns.MinimapButton.error .. ").")
        else
            say(ns.MinimapButton.Describe())
        end
    end
    bothHiddenHint()
    local styleProblem = ns.Window.StyleProblem()
    if styleProblem then
        say(ns.Text.Display(styleProblem))
    end
    say(
        string.format(
            "session %d: %d errors, %d new kinds, %d not kept; %d problems stored.",
            stats.id,
            stats.errors,
            stats.newProblems,
            stats.dropped,
            #Store.Data().problems
        )
    )
    if Capture.backfilled > 0 then
        say(string.format("%d read from the game's own error list at load.", Capture.backfilled))
    end
    if Capture.backfillSkipped > 0 then
        say(
            string.format(
                "%d more in the game's own error list were left out (Lightning Bug copies at most %d).",
                Capture.backfillSkipped,
                Capture.BACKFILL_MAX
            )
        )
    end
    if Capture.backfillUnreadable then
        say("the game's own error list was there at load but could not be read.")
    end
    if Capture.dropped > 0 or Capture.internalErrors > 0 then
        say(string.format("%d records lost in a flood, %d internal failures.", Capture.dropped, Capture.internalErrors))
        if Capture.lastFault then
            say("the last internal failure: " .. ns.Text.Display(Capture.lastFault))
        end
    end
    if Capture.maybePaused then
        say("the game may have paused error reporting after a burst of errors: /reload to resume.")
    end
end

-- /lbug test (ADR-0038): raises one harmless, clearly labelled Lua error on the next frame,
-- through the game's normal error path, and says one second later whether it reached Lightning
-- Bug. Every handler in the chain sees it, including other AddOns that log errors and the game's
-- own error window, so it only ever runs when the player types it, and the player is told so first.
local testing = false

local function raiseTest()
    error(ns.Capture.TEST_MESSAGE)
end

local function reportTest()
    testing = false
    local Capture = ns.Capture
    local arrived = Capture.StopWatchingForTest()
    local mode = Capture.Check()
    if arrived and mode == "chained" then
        say("the test error arrived. " .. (ns.Replace.Slot()))
    elseif arrived then
        say("the test error arrived: Lightning Bug catches errors itself.")
    elseif Capture.maybePaused then
        say("the test error did not arrive. The game may have paused error reporting: /reload, then try again.")
    elseif mode == "displaced" then
        say(
            "the test error did not arrive. The AddOn that took over the error handler may not pass errors on. "
                .. "Turn AddOns off one at a time to find it."
        )
    else
        say("the test error did not arrive. /lbug status says more.")
    end
end

function handlers.test()
    local Capture = ns.Capture
    if Capture.Check() == "blocked" then
        local problem = ns.Replace.Explain()
        say("a test can't reach Lightning Bug while it is blocked. " .. problem)
        return
    end
    if testing then
        say("a test is already running.")
        return
    end
    testing = true
    Capture.WatchForTest()
    say(
        "raising one harmless test error. The game's error window and other AddOns that log errors "
            .. "will see it too. The result follows in a second."
    )
    C_Timer.After(0, raiseTest)
    C_Timer.After(1, reportTest)
end

function handlers.replace()
    local Replace = ns.Replace
    if not Replace.CanFix() then
        say(Replace.WhyNot())
        return
    end
    local ok, why = Replace.Run()
    if not ok then
        say(why)
    end
end

-- /lbug tour (welcome does the same), news and overlaps: the window that our AddOns share (ADR-0198).
for _, what in ipairs({ "tour", "welcome", "news", "overlaps" }) do
    handlers[what] = function()
        local lib = LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
        if not (lib and lib.Open(addonName, what)) then
            say("that window is not there. /lbug about says what Lightning Bug does.")
        end
    end
end

function handlers.button(arg)
    if arg == "always" or arg == "errors" or arg == "never" then
        ns.Store.Set("button", arg)
        ns.Button.Update(0)
        say("button: " .. arg .. ".")
        bothHiddenHint()
    else
        say("/lbug button always | errors | never")
    end
end

-- /lbug minimap (ADR-0102): the minimap button's settings, saved even when LibDBIcon is missing.
local MINIMAP_USAGE = "/lbug minimap show | hide | lock | unlock | reset"

function handlers.minimap(arg)
    local MinimapButton = ns.MinimapButton
    if arg == "show" or arg == "hide" then
        MinimapButton.SetShown(arg == "show")
        if arg == "show" then
            say("minimap button shown.")
        else
            say("minimap button hidden. /lbug minimap show brings it back.")
        end
        bothHiddenHint()
    elseif arg == "lock" or arg == "unlock" then
        MinimapButton.SetLocked(arg == "lock")
        say(arg == "lock" and "minimap button locked." or "minimap button unlocked: drag it around the map.")
    elseif arg == "reset" then
        MinimapButton.Reset()
        say(string.format("minimap button moved back to %d degrees.", MinimapButton.DEFAULT_POSITION))
    else
        say(MinimapButton.Describe())
        say(MINIMAP_USAGE)
    end
end

function handlers.sound(arg)
    if arg == "test" then
        say(ns.Button.TestSound())
    elseif arg == "buzz" or arg == "game" or arg == "none" then
        ns.Store.Set("sound", arg)
        say("sound: " .. arg .. ".")
    else
        say("/lbug sound buzz | game | none | test")
    end
end

function handlers.help()
    say("/lbug: open or close the window. /lbug status, lock, unlock, reset, clear.")
    say(
        "/lbug test: raise one harmless test error, to check that errors reach Lightning Bug. "
            .. "Other AddOns that log errors, and the game's error window, see it too."
    )
    say("/lbug bugs, blocks, globals, cvars, performance or settings: open that page.")
    say("/lbug about: what Lightning Bug does.")
    say("/lbug perf off|window|always: when to record what AddOns cost. Window: while the page is open.")
    say("/lbug replace: when BugGrabber blocks Lightning Bug, turn it and BugSack off for every character.")
    say("/lbug tour, news or overlaps: a short tour, what is new, and other AddOns that do the same.")
    say("/lbug button always|errors|never, /lbug sound buzz|game|none, /lbug sound test: hear it now.")
    say("/lbug minimap show|hide|lock|unlock|reset: the minimap button.")
    local names = {}
    for name in pairs(TOGGLES) do
        names[#names + 1] = name
    end
    table.sort(names)
    say("/lbug <setting> on|off, for: " .. table.concat(names, ", ") .. ".")
    bothHiddenHint()
end

SLASH_LIGHTNINGBUG1 = "/lightningbug"
SLASH_LIGHTNINGBUG2 = "/lbug"
SlashCmdList.LIGHTNINGBUG = function(input)
    local command, arg = string.match(input or "", "^%s*(%S*)%s*(.-)%s*$")
    command, arg = string.lower(command or ""), string.lower(arg or "")
    if command == "" then
        return handlers.show()
    end
    if TOGGLES[command] then
        if ON[arg] or OFF[arg] then
            ns.Store.Set(command, ON[arg] == true)
            ns.Window.Refresh() -- an empty list says when a kind is not recorded
        end
        say(string.format("%s (%s): %s.", command, TOGGLES[command], ns.Store.Get(command) and "on" or "off"))
        return
    end
    local handler = handlers[command] or handlers.help
    handler(arg)
end
