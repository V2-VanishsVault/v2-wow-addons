-- The Globals page: who wrote which name, the three groups, that no value of another AddOn is ever touched, and
-- the work in slices, out of a fight only.
local Client = dofile("tests/LightningBug/client_fake.lua")

local ADDON = "!LightningBug"

local function boot(opts)
    local session = Harness.new(opts)
    session:boot({ ADDON })
    return session, session.ns[ADDON], Client.install(session)
end

local function open(prepare)
    local session, ns, client = boot()
    if prepare then
        prepare(session, client, ns)
    end
    ns.Window.Open("globals")
    session:flush(100)
    return session, ns, client, (ns.Window.Page("globals"))
end

local function texts(t, ...)
    local out = {}
    for i, row in ipairs(t.shown) do
        local cells = {}
        for c, key in ipairs({ ... }) do
            cells[c] = row.texts[key]
        end
        out[i] = table.concat(cells, ",")
    end
    return out
end

describe("the Globals page", function()
    it("lists the AddOns, the odd names first, and hides the expected ones until asked", function()
        local _, ns, _, page = open()
        assert.are.same({ "Foo,2,5", "Bar,0,1" }, texts(page.addons, "addon", "odd", "all"))
        assert.are.same(
            { "Frame,function,a common word", "i,number,very short", "BigHelper,table," },
            texts(page.names, "name", "kind", "why")
        )
        assert.are.equal("Foo: 2 look like a forgotten local, 1 other, 2 expected.", page.summary:GetText())
        assert.is_not_nil(page.names.shown[1].mark)
        assert.is_nil(page.names.shown[3].mark)
        page.expectedChip.button:Click()
        assert.are.same(
            { "FooFrame,frame,named after the AddOn", "SLASH_FOO1,text,slash command" },
            { unpack(texts(page.names, "name", "kind", "why"), 4) }
        )
        assert.matches("^%d+ names looked at in %d+ ms, at most %d+ ms at once%.$", page.foot:GetText())
        assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
    end)

    it("shows another AddOn with a click, and keeps it when it looks again", function()
        local session, _, client, page = open()
        session:script(page.addons.rows[2], "OnClick", "LeftButton")
        assert.matches("^Bar: 0 look like", page.summary:GetText())
        assert.are.equal(0, #page.names.shown)
        assert.is_false(page.copyButton:IsShown())
        client.add("x", 1, "Bar")
        page.again:Click()
        session:flush(100)
        assert.matches("^Bar: 1 looks like", page.summary:GetText())
        assert.are.same({ "x" }, texts(page.names, "name"))
    end)

    it("copies the names shown, without the player's own", function()
        local session, _, client, page = open(function(session, client)
            session.env.UnitName = function()
                return "Somebody"
            end
            client.add("HelloSomebody", 1, "Foo")
        end)
        assert.is_not_nil(client)
        page.copyButton:Click()
        local text = page.box.edit:GetText()
        assert.is_true(page.box.edit:HasFocus())
        assert.matches("^Global names of Foo", text)
        assert.is_true(string.find(text, "|| Frame || function || a common word ||", 1, true) ~= nil)
        assert.is_nil(string.find(text, "Somebody", 1, true))
        assert.is_nil(string.find(text, "SLASH", 1, true))
        session:script(page.addons.rows[2], "OnClick", "LeftButton")
        assert.is_true(page.names.frame:IsShown())
        assert.is_false(page.box.scroll:IsShown())
    end)

    it("copies at most 500 names and says how many more there are", function()
        local _, _, _, page = open(function(_, client)
            for i = 1, 600 do
                client.add("BigHelper" .. i, i, "Foo")
            end
        end)
        assert.are.equal(603, #page.names.shown)
        page.copyButton:Click()
        local text = page.box.edit:GetText()
        assert.matches("And 103 more%.$", text)
        assert.are.equal(500, select(2, string.gsub(text, "\n|| [^\n]+", "")) - 2)
    end)

    it("does not begin behind the Overview", function()
        local session, ns = boot()
        ns.Window.Open("globals")
        ns.Window.ShowOverview(true)
        session.env.geterrorhandler()("Interface/AddOns/Foo/A.lua:1: new")
        session:flush(100)
        assert.is_nil(ns.Window.Page("globals").result)
        ns.Window.Open("globals")
        session:flush(100)
        assert.is_not_nil(ns.Window.Page("globals").result)
    end)

    it("names no AddOn when the game gives no folder or a mark of its own", function()
        local _, _, _, page = open(function(_, client)
            client.add("typed", 1, "")
            client.add("marked", 1, "*** TaintForced ***")
        end)
        assert.are.same({ "Foo,5", "Bar,1", "No AddOn is named,2" }, texts(page.addons, "addon", "all"))
    end)

    it("wraps nothing and runs nothing of another AddOn", function()
        local _, ns, _, page = open(function(_, client)
            local function never()
                error("foreign code ran")
            end
            client.add(
                "TrapTable",
                setmetatable({}, { __index = never, __tostring = never, __len = never, __eq = never, __call = never }),
                "Foo"
            )
        end)
        assert.are.equal("table", page.names.shown[4].texts.kind)
        assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
    end)

    it("says hidden for a secret, and table for one the game locks", function()
        local session, ns, client = boot({ secretTypes = true })
        client.add("SecretThing", Harness.secret("x"), "Foo")
        assert.are.equal("hidden", ns.Globals.Kind("SecretThing"))
        local real = rawget
        session.env.rawget = function(t, key)
            if key == 0 then
                error("locked")
            end
            return real(t, key)
        end
        assert.are.equal("table", ns.Globals.Kind("BigHelper"))
    end)

    it("works in slices, and a name added meanwhile does no harm", function()
        local session, ns, client = boot()
        client.cost = 5
        for i = 1, 1000 do
            client.add("BarThing" .. i, i, "Bar")
        end
        ns.Window.Open("globals")
        local page = ns.Window.Page("globals")
        assert.matches("^Looking", page.foot:GetText())
        for round = 1, 3 do
            session:flush(1)
            client.add("AddedLater" .. round, round, "Foo")
        end
        assert.are.equal(0, #page.addons.shown)
        session:flush(1000)
        assert.are.equal(2, #page.addons.shown)
        assert.is_true(page.result.asked > 1000)
        assert.matches("at most 5 ms at once", page.foot:GetText())
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("does not look in a fight, and stops when one begins", function()
        local session, _, _, page = open(function(session)
            session:setCombat(true)
        end)
        assert.matches("^Not in a fight", page.foot:GetText())
        session:setCombat(false)
        page.again:Click()
        session:setCombat(true)
        session:flush(100)
        assert.matches("^Not in a fight", page.foot:GetText())
        assert.are.equal(0, #page.addons.shown)
        session:setCombat(false)
        page.again:Click()
        session:flush(100)
        assert.are.equal(2, #page.addons.shown)
    end)

    it("stops when the window closes, looks once by itself, and not for each new error", function()
        local session, ns, client = boot()
        ns.Window.Open("globals")
        ns.Window.Hide()
        session:flush(100)
        local page = ns.Window.Page("globals")
        assert.is_nil(page.result)
        ns.Window.Open("globals")
        session:flush(100)
        local first = page.result
        assert.is_not_nil(first)
        client.add("another", 1, "Foo")
        ns.Window.Refresh()
        ns.Window.Hide()
        ns.Window.Open("globals")
        session:flush(100)
        assert.are.equal(first, page.result)
    end)

    it("says so when the client cannot tell, and never loops when looking breaks", function()
        local _, blind, _, page = open(function(session)
            session.env.issecurevariable = nil
        end)
        assert.matches("does not say", page.foot:GetText())
        assert.are.equal(0, blind.Capture.internalErrors)

        local session, ns, _, broken = open(function(_, _, lbug)
            lbug.Globals.Kind = function()
                error("judge broke")
            end
        end)
        session:flush(100)
        assert.matches("The error is in the list", broken.foot:GetText())
        assert.are.equal(0, #session.world.timers)
        assert.are.equal(1, ns.Capture.internalErrors)
        assert.is_false((select(3, ns.Window.Page("globals"))))
    end)

    it("counts names the game will not answer for", function()
        local _, _, _, page = open(function(session)
            local real = session.env.issecurevariable
            session.env.issecurevariable = function(name)
                if name == "i" then
                    error("no")
                end
                return real(name)
            end
        end)
        assert.matches("The game gave no answer for 1%.", page.foot:GetText())
    end)

    it("saves nothing", function()
        local session = open()
        assert.is_nil(session:logout().LightningBugDB.globals)
    end)
end)

describe("a global's group", function()
    local _, ns = boot()
    local function judge(name, kind, own)
        local group, why = ns.Globals.Judge(name, kind, own)
        return group .. " " .. why
    end

    it("knows what belongs there", function()
        local own = { starts = { "myaddon" }, saved = { db = true } }
        assert.are.equal("3 key binding", judge("BINDING_HEADER_X", "text", own))
        assert.are.equal("3 saved variable", judge("db", "table", own))
        assert.are.equal("3 named after the AddOn", judge("My_AddOnThing", "table", own))
        assert.are.equal("3 a frame", judge("abc", "frame", own))
        assert.are.equal("1 very short", judge("abc", "table", own))
        assert.are.equal("1 a common word", judge("INDEX", "number", nil))
        assert.are.equal("2 ", judge("SomethingElse", "table", nil))
    end)
end)
