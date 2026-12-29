-- ADR-0117 inside Lightning Bug: a failure of its own is never swallowed and never loops. It becomes
-- a problem in its own list (Capture.Fault, Capture.Try); when the list or the button is what broke,
-- chat says it. Failures that are answers (an AddOn the client does not know) stay quiet.
local ADDON = "!LightningBug"
local MESSAGE = "Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value"

local function boot(before)
    local session = Harness.new()
    if before then
        before(session)
    end
    session:boot({ ADDON })
    return session, session.ns[ADDON]
end

local function raise(session, message)
    session.env.geterrorhandler()(message or MESSAGE)
    session:flush()
end

--- The stored problems whose message has `text` in it.
local function found(ns, text)
    local out = {}
    for _, problem in ipairs(ns.Store.Problems()) do
        if string.find(problem.message or "", text, 1, true) then
            out[#out + 1] = problem
        end
    end
    return out
end

local function chatWith(session, text)
    local count = 0
    for _, line in ipairs(session:chat()) do
        if string.find(line, text, 1, true) then
            count = count + 1
        end
    end
    return count
end

local function breaks(text)
    return function()
        error(text, 0)
    end
end

describe("Capture.Fault and Capture.Try", function()
    it("answers as pcall does, and records a failure once however often it repeats", function()
        local session, ns = boot()
        local Capture = ns.Capture
        assert.are.same(
            { true, 1, nil, 3 },
            { Capture.Try("x", function(...)
                return ...
            end, 1, nil, 3) }
        )
        for _ = 1, 4 do
            local ok, err = Capture.Try("a part", breaks("it broke"))
            assert.is_false(ok)
            assert.are.equal("it broke", err)
            session:flush()
        end
        assert.are.equal(4, Capture.internalErrors)
        assert.are.equal(1, #ns.Store.Problems())
        local problem = ns.Store.Problems()[1]
        assert.are.equal("Lightning Bug (a part): it broke", problem.message)
        assert.are.equal(1, problem.count)
        assert.are.equal(ADDON, problem.addon)
        assert.is_true(ns.Button.Frame():IsShown())
    end)

    it("blames the AddOn the message names, never one that is only on the stack", function()
        local session, ns = boot()
        session.world.stack = '[string "@Interface/AddOns/Innocent/A.lua"]:1: in function <A.lua:1>\n'
        ns.Capture.Fault("a part", "Interface/AddOns/DaylightUI/Style.lua:3: broke")
        ns.Capture.Fault("a part", "Interface/AddOns/!LightningBug/Button.lua:3: broke")
        ns.Capture.Fault("a part", "Interface/AddOns/Blizzard_Menu/Menu.lua:3: broke")
        session:flush()
        assert.are.equal("DaylightUI", found(ns, "Style.lua")[1].addon)
        assert.are.equal(ADDON, found(ns, "Button.lua")[1].addon)
        assert.are.equal(ADDON, found(ns, "Menu.lua")[1].addon)
    end)

    it("takes a secret, a table and nil without raising", function()
        local session, ns = boot()
        ns.Capture.Fault("a part", Harness.secret("hush"))
        session:flush()
        assert.is_true(ns.Store.Problems()[1].hidden)
        ns.Capture.Fault("another part", {})
        ns.Capture.Fault("a third part", nil)
        session:flush()
        assert.are.equal(1, #found(ns, "another part"))
        assert.are.equal(1, #found(ns, "a third part"))
        for _, problem in ipairs(ns.Store.Problems()) do
            assert.is_nil(string.find(problem.message or "", "hush", 1, true))
        end
    end)

    it("keeps a bounded number of different failures, and /lbug status says the last", function()
        local session, ns = boot()
        for i = 1, ns.Capture.FAULTS_MAX + 20 do
            ns.Capture.Fault("part " .. i, "broke")
        end
        session:flush()
        assert.are.equal(ns.Capture.FAULTS_MAX, ns.Store.Stats().errors)
        session.env.SlashCmdList.LIGHTNINGBUG("status")
        local last = "part " .. (ns.Capture.FAULTS_MAX + 20)
        assert.are.equal(1, chatWith(session, "the last internal failure: Lightning Bug (" .. last .. "): broke"))
    end)
end)

describe("a failure inside the error handler", function()
    it("keeps the error without its stack, and the failure", function()
        local session, ns = boot()
        session.env.debugstack = function(level)
            if level then
                error("debugstack broke", 0)
            end
            return ""
        end
        raise(session)
        raise(session)
        local kept = found(ns, "attempt to index")
        assert.are.equal(1, #kept)
        assert.are.equal(2, kept[1].count)
        assert.are.equal(1, #found(ns, "Lightning Bug (the error handler): debugstack broke"))
        assert.are.equal(0, #session.world.timers)
    end)

    it("does not count an error twice when it failed after the error was kept", function()
        local session, ns = boot()
        session.env.GetTime = breaks("no clock")
        raise(session)
        assert.are.equal(1, found(ns, "attempt to index")[1].count)
        assert.are.equal(1, #found(ns, "Lightning Bug (the error handler): no clock"))
    end)

    it("tries to schedule again after a timer that could not start", function()
        local session, ns = boot()
        local after = session.env.C_Timer.After
        session.env.C_Timer.After = breaks("no timer")
        session.env.geterrorhandler()(MESSAGE)
        session.env.C_Timer.After = after
        raise(session, "Interface/AddOns/Foo/B.lua:1: later")
        assert.are.equal(1, #found(ns, "attempt to index"))
        assert.are.equal(1, #found(ns, "later"))
    end)
end)

describe("a failure in the drain", function()
    it("says in chat what the broken list could not keep, and stops", function()
        local session, ns = boot()
        ns.Store.Add = breaks("the list broke")
        raise(session)
        assert.are.equal(1, chatWith(session, "could not keep this error: " .. MESSAGE))
        assert.are.equal(1, chatWith(session, "Lightning Bug (saving an error): the list broke"))
        assert.are.equal(0, #session.world.timers)
        for _ = 1, 20 do
            raise(session)
        end
        assert.are.equal(ns.Capture.FAULT_LINES_MAX, chatWith(session, "could not keep this error"))
    end)

    it("records an error about one record and keeps the next ones", function()
        local session, ns = boot()
        local add = ns.Store.Add
        ns.Store.Add = function(record)
            if string.find(record.message, "Foo/Core", 1, true) then
                error("bad record", 0)
            end
            return add(record)
        end
        raise(session)
        raise(session, "Interface/AddOns/Foo/B.lua:1: fine")
        assert.are.equal(1, #found(ns, "bad record"))
        assert.are.equal(1, #found(ns, "fine"))
    end)

    it("records a button that breaks, says it in chat once, and does not loop", function()
        local session, ns = boot()
        local n = 0
        ns.Button.Update = breaks("the button broke")
        raise(session)
        raise(session)
        assert.are.equal(1, #found(ns, "Lightning Bug (showing new errors): the button broke"))
        assert.are.equal(1, chatWith(session, "could not show a new error"))
        assert.are.equal(0, #session.world.timers)
        -- A text that changes each time ends too.
        ns.Button.Update = function()
            n = n + 1
            error("the button broke, try " .. n, 0)
        end
        raise(session)
        session:flush(500)
        assert.are.equal(0, #session.world.timers)
        assert.is_true(n <= ns.Capture.FAULTS_MAX + 1)
    end)

    it("survives chat being broken as well", function()
        local session, ns = boot()
        ns.Store.Add = breaks("the list broke")
        session.env.DEFAULT_CHAT_FRAME.AddMessage = breaks("chat broke")
        raise(session)
        assert.is_true(ns.Capture.internalErrors >= 2)
        assert.are.equal("Lightning Bug (saving an error): the list broke", ns.Capture.lastFault)
    end)
end)

describe("failures that used to be silent", function()
    it("records a sound, closing the menu, a name and the text escaper that raise", function()
        local session, ns = boot(function(s)
            s.env.GetRealmName = breaks("no realm")
        end)
        -- Past the pause after the sound that the failed name just made.
        local now = session.env.GetTime() + 10
        session.env.GetTime = function()
            return now
        end
        session.env.PlaySoundFile = breaks("no buzz")
        session.env.PlaySound = breaks("no sound")
        raise(session)
        session.env.MenuUtil.CreateContextMenu = breaks("no menu")
        session.env.Menu.GetManager = breaks("no manager")
        ns.Button.OpenMenu()
        session.env.C_StringUtil.EscapeDecimalNonPrintables = breaks("no escaping")
        ns.Text.Display("x")
        session:flush()
        for _, text in ipairs({ "no realm", "no buzz", "no sound", "no menu", "no manager", "no escaping" }) do
            assert.are.equal(1, #found(ns, text), text)
        end
    end)

    it("records why the window ignored Escape, and why DaylightUI's API could not be read", function()
        local session, ns = boot()
        session.env.DaylightUI = setmetatable({}, { __index = breaks("no API") })
        ns.Window.Show()
        session:flush()
        assert.are.equal("plain", (ns.Window.Look()))
        assert.are.equal(1, #found(ns, "Lightning Bug (reading DaylightUI's API): no API"))
        session.env.GameMenuFrame = { IsShown = breaks("no answer") }
        assert.is_true(ns.Window.GameWantsEscape())
        session:flush()
        assert.are.equal(1, #found(ns, "Lightning Bug (closing on Escape): no answer"))
    end)

    it("records it, in blocked mode too, when turning BugGrabber off fails part way", function()
        local session = Harness.new()
        session:takeHandlerSlot("!BugGrabber", { global = "BugGrabber" })
        session:boot({ ADDON })
        local ns = session.ns[ADDON]
        session.env.C_AddOns.SaveAddOns = breaks("not saved")
        session.env.C_UI.Reload = breaks("not reloaded")
        assert.is_true((ns.Replace.Run()))
        session:flush()
        assert.are.equal(1, #found(ns, "Lightning Bug (saving the AddOn list): not saved"))
        assert.are.equal(1, #found(ns, "Lightning Bug (reloading the UI): not reloaded"))
        assert.are.equal(0, chatWith(session, "saved the AddOn list."))
        session.env.C_AddOns.DisableAddOn = breaks("refused")
        ns.Replace.pending = nil
        assert.is_false((ns.Replace.Run()))
        session:flush()
        assert.are.equal(1, #found(ns, "Lightning Bug (turning off an AddOn): refused"))
    end)

    it("installs as blocked, with the reason, when seterrorhandler raises", function()
        local _, ns = boot(function(s)
            s.env.seterrorhandler = breaks("not allowed")
        end)
        assert.are.equal("blocked", ns.Capture.mode)
        assert.are.equal(1, #found(ns, "Lightning Bug (installing the error handler): not allowed"))
    end)
end)

describe("a question whose answer is an error", function()
    it("stays quiet", function()
        local session, ns = boot()
        session.env.C_AddOns.GetAddOnMetadata = breaks("unknown AddOn")
        session.env.C_AddOns.GetAddOnTitle = breaks("unknown AddOn")
        assert.are.equal("unknown", ns.Report.Version("Gone"))
        assert.are.equal("Gone", ns.Replace.Names({ "Gone" }))
        session.env.issecretvalue = breaks("refused")
        assert.is_true(ns.Capture.IsSecret("x"))
        session:flush()
        assert.are.equal(0, ns.Capture.internalErrors)
        assert.are.equal(0, #ns.Store.Problems())
    end)
end)
