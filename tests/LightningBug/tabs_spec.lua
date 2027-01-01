-- The four tabs of a problem, and the context Lightning Bug keeps with it.
local ADDON = "!LightningBug"

local function open(prepare, message, loading)
    local session = Harness.new()
    if loading then
        session:load(ADDON) -- before PLAYER_LOGIN
    else
        session:boot({ ADDON })
    end
    local ns = session.ns[ADDON]
    session.world.metadata.Foo = { Version = "1.2.0" }
    session.env.GetRealZoneText = function()
        return "Darkshore"
    end
    session.env.IsInInstance = function()
        return false, "none"
    end
    if prepare then
        prepare(session, ns)
    end
    session.env.geterrorhandler()(message or "Interface/AddOns/Foo/A.lua:1: one")
    session:flush()
    ns.Window.Show()
    return session, ns, ns.Window.Page("bugs")
end

local function has(text, part)
    assert.is_true(string.find(text, part, 1, true) ~= nil, "no '" .. part .. "' in: " .. text)
end

local function hasNot(text, part)
    assert.is_nil(string.find(text, part, 1, true), part)
end

local function plain(page)
    return (string.gsub(string.gsub(page.box.edit:GetText(), "|cff%x%x%x%x%x%x", ""), "|r", ""))
end

local STACK = "Interface/AddOns/Foo/A.lua:1: in function 'go'\nInterface/AddOns/Bar/B.lua:2: in function 'run'\n"
    .. "Interface/AddOns/Blizzard_UI/C.lua:3: in function 'click'\n[C]: in function 'pcall'"

describe("the Stack tab", function()
    local function withStack()
        local session, ns, page = open()
        local problem = ns.Store.Problems()[1]
        problem.stack = STACK
        ns.Window.Refresh()
        return session, ns, page, problem
    end

    it("is the first, with the message and the stack: the AddOn bright, others plain, the game's dim", function()
        local _, _, page = withStack()
        assert.are.equal("stack", page.tab)
        assert.are.equal("Interface/AddOns/Foo/A.lua:1: one\n\n" .. STACK, plain(page))
        local text = page.box.edit:GetText()
        has(text, "\nInterface/AddOns/Bar/B.lua:2: in function 'run'\n")
        has(text, "|cff9e9e9eInterface/AddOns/Blizzard_UI/C.lua:3: in function 'click'|r")
        has(text, "|cff9e9e9e[C]: in function 'pcall'|r")
        has(text, "|cff5cc7ffInterface/AddOns/Foo/A.lua|r")
    end)

    it("shows only the key lines with the switch", function()
        local _, _, page = withStack()
        page.keyChip.button:Click()
        assert.is_true(page.keyChip.on)
        assert.are.equal(
            "Interface/AddOns/Foo/A.lua:1: one\n\nInterface/AddOns/Foo/A.lua:1: in function 'go'",
            plain(page)
        )
        page.keyChip.button:Click()
        has(plain(page), "Bar")
    end)

    it("says when the game gave none", function()
        local _, ns, page, problem = withStack()
        problem.stack = nil
        ns.Window.Refresh()
        has(plain(page), "The game gave no stack for this one.")
        assert.is_false(page.keyChip.button:IsShown())
    end)
end)

describe("the Locals tab", function()
    it("says why there are none, and keeps them from now on with the button", function()
        local session, ns, page = open()
        page.tabs.locals.button:Click()
        has(plain(page), "does not keep local variables now")
        assert.is_true(page.keepLocals:IsShown())
        page.keepLocals:Click()
        assert.is_true(ns.Store.Get("locals"))
        assert.is_false(page.keepLocals:IsShown())
        has(plain(page), "from now on")
        ns.Window.Hide()
        ns.Window.Show()
        page.tabs.locals.button:Click()
        assert.is_not_nil(session)
    end)

    it("says when the game gave none, and shows them in color when it did", function()
        local _, ns, page = open(function(_, ns)
            ns.Store.Set("locals", true)
        end)
        local problem = ns.Store.Problems()[1]
        problem.locals = nil
        ns.Window.Refresh()
        page.tabs.locals.button:Click()
        assert.are.equal("The game gave none for this one.", plain(page))
        problem.locals = 'count = 5\nname = "a|b"'
        page.tabs.locals.button:Click()
        assert.are.equal('count = 5\nname = "a||b"', plain(page))
        has(page.box.edit:GetText(), "|cff8ce099count|r")
    end)
end)

describe("the Context tab", function()
    it("says the versions, the zone, a fight, how long after login, and who else is in the stack", function()
        local session, ns, page = open(function(session)
            session:fire("PLAYER_LOGIN")
            session.env.IsInInstance = function()
                return true, "party"
            end
            session:setCombat(true)
            local now = session.env.GetTime()
            session.env.GetTime = function()
                return now + 250
            end
        end)
        local problem = ns.Store.Problems()[1]
        problem.stack = STACK
        page.tabs.context.button:Click()
        local text = plain(page)
        for _, part in ipairs({
            "Foo: seen with 1.2.0.",
            "Zone: Darkshore (a dungeon)",
            "In a fight: yes",
            "When: 4 minutes after login",
            "Game: 1.60.1",
            "Other AddOns in the stack: Bar",
        }) do
            has(text, part)
        end
        hasNot(text, "Blizzard_UI")
        assert.are.equal(0, #session.world.restrictedCalls)
    end)

    it("says that the game was loading, and keeps the latest moment only", function()
        local session, ns, page = open(nil, nil, true)
        page.tabs.context.button:Click()
        has(plain(page), "When: while the game was loading")
        ns.Store.Problems()[1].stack = nil
        ns.Window.Refresh()
        has(plain(page), "No other AddOn is in the stack.")
        session:setCombat(true)
        session.env.geterrorhandler()("Interface/AddOns/Foo/A.lua:1: one")
        session:flush()
        has(plain(page), "In a fight: yes")
        assert.is_true(ns.Store.Problems()[1].context.fight)
    end)

    it("says so for a problem from an older Lightning Bug", function()
        local _, ns, page = open()
        ns.Store.Problems()[1].context = nil
        page.tabs.context.button:Click()
        has(plain(page), "Not known: it was caught by an older Lightning Bug.")
    end)

    it("tells an old problem from one that came with an update", function()
        local session, ns, page = open()
        local old = ns.Store.Problems()[1]
        old.first = old.first - 1000
        local saved = session:logout()
        local second = Harness.new({ saved = saved })
        second:boot({ ADDON })
        second.world.metadata.Foo = { Version = "1.3.0" }
        ns = second.ns[ADDON]
        for _, message in ipairs({ "Interface/AddOns/Foo/A.lua:1: one", "Interface/AddOns/Foo/B.lua:2: two" }) do
            second.env.geterrorhandler()(message)
            second:flush()
        end
        local two, one = ns.Store.Problems()[1], ns.Store.Problems()[2]
        local text = ns.Context.Describe(one)
        has(text, "Foo: first seen with 1.2.0, last with 1.3.0.")
        has(text, "First seen with 1.2.0. You have 1.3.0 now.")
        hasNot(text, "New since")
        has(ns.Context.Describe(two), "New since 1.3.0.")
        assert.is_not_nil(page)
    end)

    it("takes secrets and failures of the game's answers", function()
        local _, ns, page = open(function(session)
            session.env.GetRealZoneText = function()
                return Harness.secret("zone")
            end
            session.env.IsInInstance = nil
        end)
        page.tabs.context.button:Click()
        has(plain(page), "Zone: not known")
        assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
        local _, broken = open(function(session)
            session.env.GetRealZoneText = function()
                error("no zone", 0)
            end
        end)
        assert.are.equal(1, broken.Capture.internalErrors)
        local found = false
        for _, problem in ipairs(broken.Store.Problems()) do
            found = found or problem.addon == "Foo" and problem.context == nil
        end
        assert.is_true(found) -- the error itself is kept
    end)

    it("is read once for many errors", function()
        local session, ns = open()
        local count, real = 0, ns.Context.Now
        ns.Context.Now = function()
            count = count + 1
            return real()
        end
        for i = 1, 50 do
            session.env.geterrorhandler()("Interface/AddOns/Foo" .. i .. "/A.lua:1: one")
        end
        session:flush()
        assert.is_true(count >= 1 and count <= 5)
    end)
end)

describe("the Report tab", function()
    it("shows the report as it will be copied, with what the player was doing", function()
        local session, ns, page = open(nil, nil, true)
        page.tabs.report.button:Click()
        assert.is_true(page.doing:IsShown())
        session:type(page.doing, "I opened *my* bags\nas Testchar")
        session:flush()
        has(plain(page), "**What I was doing**\n\nI opened \\*my\\* bags as")
        has(plain(page), "|| Zone || Darkshore (the open world) ||")
        page.formatChips.discord.button:Click()
        has(page.box.edit:GetText(), "**What I was doing:** I opened \\*my\\* bags")
        has(page.box.edit:GetText(), "In Darkshore (the open world), not in a fight, while the game was loading.")
        page.formatChips.plain.button:Click()
        has(page.box.edit:GetText(), "What I was doing:\nI opened *my* bags")
        assert.is_true(page.box.edit:HasFocus())
        assert.is_nil(string.find(table.concat({ tostring(ns.Store.Data().said) }), "bags", 1, true))
    end)

    it("takes the player's names out of that, and forgets it with another problem", function()
        local session, ns, page = open()
        session.env.geterrorhandler()("Interface/AddOns/Foo/B.lua:2: two")
        session:flush()
        ns.Report.Names = function()
            return { "Somebody" }
        end
        page.tabs.report.button:Click()
        session:type(page.doing, "I am Somebody")
        hasNot(plain(page), "Somebody")
        session:script(ns.Window.Rows()[2], "OnClick", "LeftButton")
        assert.are.equal("", page.doing:GetText())
        has(plain(page), "Write here what you did")
    end)

    it("fits Discord with the longest words a player can write", function()
        local _, ns = open()
        local text = ns.Formats.Make("discord", ns.Store.Problems()[1], { said = string.rep("*", 300) })
        assert.is_true(#text <= ns.Formats.DISCORD_MAX)
    end)
end)
