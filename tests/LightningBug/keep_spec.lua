-- Pin and Ignore: what stays, what makes no noise, and what the saved file may do to us.
local ADDON = "!LightningBug"

local function boot(opts)
    local session = Harness.new(opts)
    session:boot({ ADDON })
    local ns = session.ns[ADDON]
    local function raise(message)
        session.env.geterrorhandler()(message)
        session:flush()
    end
    return session, ns, raise
end

local function entry(menu, text)
    for _, item in ipairs(menu.entries) do
        if item.text == text then
            return item
        end
    end
end

local A, B = "Interface/AddOns/Foo/A.lua:1: one", "Interface/AddOns/Foo/B.lua:2: two"

describe("a pinned problem", function()
    it("stays through Clear all and a full list, and stands first", function()
        local session, ns, raise = boot()
        raise(A)
        raise(B)
        ns.Window.Show()
        local page = ns.Window.Page("bugs")
        session:script(ns.Window.Rows()[3], "OnClick", "LeftButton")
        assert.are.equal("Pin", page.pinButton:GetText())
        page.pinButton:Click()
        assert.are.equal("Unpin", page.pinButton:GetText())
        assert.are.equal("- Pinned (1)", ns.Window.Rows()[1].heading:GetText())
        session:script(page.clearButton, "OnEnter")
        assert.matches("1 pinned one stays", table.concat(session.env.GameTooltip._lines, "\n"))
        page.clearButton:Click()
        assert.are.equal(2, #ns.Store.Problems("all"))
        assert.are.equal("Click again to forget every saved problem. 1 pinned one stays.", page.hint:GetText())
        session.world.now = session.world.now + 1
        page.clearButton:Click()
        assert.are.equal("", page.hint:GetText())
        assert.are.equal(1, #ns.Store.Problems("all"))
        assert.matches("1 pinned problem stays", table.concat(session:chat(), "\n"))
        assert.are.equal(0, ns.Store.ErrorsSinceClear())
        raise(A) -- the same again counts on
        assert.are.equal(1, #ns.Store.Problems("all"))
        assert.are.equal(2, ns.Store.Problems("all")[1].count)

        local saved = session:logout()
        for i = 1, 260 do
            table.insert(saved.LightningBugDB.problems, {
                signature = "s" .. i,
                message = "old " .. i,
                count = 1,
                first = i,
                last = i,
                session = 1,
                id = 1000 + i,
            })
        end
        local _, again, raiseAgain = boot({ saved = saved })
        raiseAgain("Interface/AddOns/Foo/New.lua:9: nine")
        local problems = again.Store.Problems("all")
        assert.is_true(#problems <= 261)
        local pinned = problems[#problems]
        assert.is_true(pinned.pinned)
        again.Window.Show() -- it is from an earlier session, and still first
        assert.are.equal(pinned, again.Window.Rows()[2].problem)
    end)

    it("has room for 50", function()
        local _, ns, raise = boot()
        for i = 1, 51 do
            raise("Interface/AddOns/Foo" .. i .. "/A.lua:1: one")
        end
        local problems = ns.Store.Problems()
        for i = 1, 50 do
            assert.is_true(ns.Store.Pin(problems[i], true))
        end
        assert.is_false(ns.Store.Pin(problems[51], true))
        assert.is_true(ns.Store.Pin(problems[1], true)) -- already
        ns.Store.Pin(problems[1], false)
        assert.is_true(ns.Store.Pin(problems[51], true))
    end)
end)

describe("an ignored problem", function()
    it("is caught and counted, and quiet", function()
        local session, ns, raise = boot()
        ns.Store.Set("chat", true)
        raise(A)
        ns.Window.Show()
        local page = ns.Window.Page("bugs")
        page.ignoreButton:Click()
        local menu = session.world.menus[#session.world.menus]
        entry(menu, "This problem").callback()
        assert.matches("Show ignored", page.hint:GetText())
        ns.Window.Hide()
        assert.are.equal(0, ns.Store.UnreadCount())
        assert.are.equal("0", ns.Broker.object.text)
        assert.is_false(ns.Button.Frame():IsShown())

        local chat, alerts = #session:chat(), 0
        ns.Button.Alert = function()
            alerts = alerts + 1
        end
        raise(A)
        assert.are.equal(chat, #session:chat())
        assert.are.equal(0, alerts)
        assert.are.equal(0, ns.Store.UnreadCount())
        assert.are.equal("0", ns.Broker.object.text)
        assert.is_false(ns.Button.Frame():IsShown())
        assert.are.equal(2, ns.Store.Problems()[1].count)
        raise(B) -- another one is as loud as ever
        assert.are.equal(1, alerts)
        assert.are.equal("1 error", ns.Broker.object.text)
        assert.is_true(ns.Button.Frame():IsShown())

        ns.Window.Show()
        assert.are.equal(2, #page.lines)
        assert.are.equal("1 ignored", page.hiddenLine:GetText())
        assert.are.equal(0, ns.Store.UnreadCount()) -- an ignored one keeps nothing unread
        page.ignoredChip.button:Click()
        assert.are.equal(3, #page.lines)
        session:script(ns.Window.Rows()[3], "OnClick", "LeftButton")
        assert.matches("ignored, 2x", ns.Window.Rows()[3].label:GetText())
        assert.are.equal("Stop ignoring", page.ignoreButton:GetText())
        page.ignoreButton:Click()
        assert.are.equal("Ignore", page.ignoreButton:GetText())
        assert.are.equal("3 errors", ns.Broker.object.text)
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("can be everything from one AddOn, but never Lightning Bug", function()
        local _, ns, raise = boot()
        raise(A)
        local problem = ns.Store.Problems()[1]
        assert.is_true(ns.Store.Ignore(problem, "addon"))
        raise(B)
        assert.is_true(ns.Store.IsIgnored(ns.Store.Problems()[1]))
        assert.are.equal(0, ns.Store.ErrorsSinceClear())
        ns.Store.StopIgnoring(problem)
        assert.are.equal(2, ns.Store.ErrorsSinceClear())
        ns.Capture.Fault("a spec", "our own")
        ns.Capture.Drain()
        local own = ns.Store.Problems()[1]
        assert.are.equal(ADDON, own.addon)
        assert.is_false(ns.Store.Ignore(own, "addon"))
        assert.is_true(ns.Store.Ignore(own, "problem"))
    end)

    it("until an update comes back when the AddOn's version has changed", function()
        local function start(version, saved)
            local session = Harness.new({ saved = saved })
            session:boot({ ADDON })
            session.world.metadata.Foo = { Version = version }
            local ns = session.ns[ADDON]
            session.env.geterrorhandler()(A)
            session:flush()
            return session, ns, ns.Store.Problems()[1]
        end
        local session, ns, problem = start("1.2.0")
        assert.is_true(ns.Store.Ignore(problem, "version"))
        session, ns, problem = start("1.2.0", session:logout())
        assert.is_true(ns.Store.IsIgnored(problem))
        session, ns, problem = start("1.3.0", session:logout())
        assert.is_false(ns.Store.IsIgnored(problem))
        assert.are.equal(1, ns.Store.ErrorsSinceClear())
        assert.are.equal(0, #ns.Store.Data().ignored.problems)
        assert.are.equal("1.2.0", problem.firstVersion)
        assert.are.equal("1.3.0", problem.lastVersion)
        assert.is_not_nil(session)
    end)

    it("cannot be one alone whose message the game kept secret", function()
        local session, ns = boot()
        session.env.geterrorhandler()(Harness.secret("hidden"))
        session:flush()
        local problem = ns.Store.Problems()[1]
        assert.is_false(ns.Store.IgnoreWays(problem).problem)
        assert.is_false(ns.Store.Ignore(problem, "problem"))
        assert.is_false(ns.Store.IsIgnored(problem))
    end)

    it("is forgotten, oldest first, above the limits", function()
        local _, ns = boot()
        for i = 1, ns.Store.MAX_IGNORED + 5 do
            ns.Store.Ignore({ signature = "s" .. i, addon = "Foo" }, "problem")
        end
        for i = 1, ns.Store.MAX_IGNORED_ADDONS + 5 do
            ns.Store.Ignore({ signature = "a" .. i, addon = "Addon" .. i }, "addon")
        end
        local ignored = ns.Store.Data().ignored
        assert.are.equal(ns.Store.MAX_IGNORED, #ignored.problems)
        assert.are.equal("s6", ignored.problems[1].signature)
        assert.are.equal(ns.Store.MAX_IGNORED_ADDONS, #ignored.addons)
        assert.is_false(ns.Store.IsIgnored({ signature = "s1", addon = "Foo" }))
    end)

    it("works without the game's menu", function()
        local session, ns, raise = boot()
        raise(A)
        ns.Window.Show()
        session.env.MenuUtil = nil
        ns.Window.Page("bugs").ignoreButton:Click()
        assert.is_true(ns.Store.IsIgnored(ns.Store.Problems()[1]))
    end)
end)

describe("a broken saved file", function()
    it("loads, whatever the new tables hold, and so does one from before them", function()
        for _, broken in ipairs({
            { ignored = "all", window = 5 },
            { ignored = { problems = "x", addons = { 1, false, "Foo" } } },
            { ignored = { problems = { "x", {}, { signature = 5 }, { signature = "s" } }, addons = {} } },
            {},
        }) do
            local session, _, raise = boot()
            raise(A)
            local saved = session:logout()
            saved.LightningBugDB.ignored, saved.LightningBugDB.window = broken.ignored, broken.window
            local problem = saved.LightningBugDB.problems[1]
            problem.pinned, problem.context, problem.firstVersion, problem.lastVersion = "yes", "here", nil, nil
            local _, ns, again = boot({ saved = saved })
            again(B)
            ns.Window.Show()
            ns.Window.Page("bugs").whichButton:Click()
            for _, tab in pairs(ns.Window.Page("bugs").tabs) do
                tab.button:Click()
            end
            assert.are.equal(2, #ns.Store.Problems("all"))
            assert.is_nil(ns.Store.Problems("all")[2].pinned)
            assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
        end
    end)
end)
