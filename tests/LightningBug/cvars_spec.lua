-- The CVars page: which settings differ, that private ones are never read and none is ever changed, the search, what
-- it says about one, and the reset line. The fake client raises when something sets a CVar.
local Client = dofile("tests/LightningBug/client_fake.lua")

local ADDON = "!LightningBug"

local function open(prepare)
    local session = Harness.new()
    session:boot({ ADDON })
    local ns, client = session.ns[ADDON], Client.install(session)
    if prepare then
        prepare(session, client, ns)
    end
    ns.Window.Open("cvars")
    session:flush(100)
    return session, ns, client, (ns.Window.Page("cvars"))
end

local function names(page)
    local out = {}
    for i, row in ipairs(page.table.shown) do
        out[i] = row.texts.name
    end
    return table.concat(out, " ")
end

local function click(session, page, name)
    for _, row in ipairs(page.table.rows) do
        if row.item and row.item.texts.name == name then
            return session:script(row, "OnClick", "LeftButton")
        end
    end
    error("no row " .. name)
end

describe("the CVars page", function()
    it("shows what differs from the default, then all", function()
        local _, ns, client, page = open()
        assert.are.equal("cameraDistance textLocale", names(page))
        assert.are.equal("2.6", page.table.shown[1].texts.value)
        assert.are.equal("1.9", page.table.shown[1].texts.default)
        page.allChip.button:Click()
        assert.are.equal("autoLoot cameraDistance textLocale", names(page))
        assert.matches("^3 settings of 3%. Read in %d+ ms, .* 3 left out", page.foot:GetText())
        assert.is_nil(client.leak)
        assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
    end)

    it("never reads a private setting, whatever the case of its name", function()
        local _, ns, client = open(function(_, client)
            for _, name in ipairs({ "PORTAL", "someGuid", "eMailX", "webTokenY", "BNetThing", "PassWordZ" }) do
                client.cvars[#client.cvars + 1] = { name, "secret thing", "", {}, "" }
            end
        end)
        assert.is_nil(client.leak)
        assert.is_nil(client.read.PORTAL)
        assert.is_true(ns.CVars.IsPrivate("lastLOGINname"))
        assert.is_false(ns.CVars.IsPrivate("cameraDistance"))
    end)

    it("finds any setting by its name or the game's words", function()
        local session, _, _, page = open()
        session:type(page.search, "loot")
        assert.are.equal("autoLoot", names(page))
        session:type(page.search, "CAMERA goes")
        assert.are.equal("cameraDistance", names(page))
        session:type(page.search, "%")
        assert.are.equal("", names(page))
        page.differChip.button:Click()
        session:type(page.search, "%a")
        assert.is_false(page.all)
    end)

    it("says all about the picked one, and gives the line that puts it back", function()
        local session, _, _, page = open()
        assert.matches("^Click a setting", page.box.edit:GetText())
        assert.is_false(page.copyButton:IsShown())
        click(session, page, "textLocale")
        local text = page.box.edit:GetText()
        assert.matches("The language", text)
        assert.matches("Locked", text)
        assert.matches("only the game may change it", text)
        assert.is_false(page.copyButton:IsShown())
        click(session, page, "cameraDistance")
        assert.is_true(page.copyButton:IsShown())
        page.copyButton:Click()
        assert.are.equal("/console cameraDistance 1.9", page.box.edit:GetText())
        assert.is_true(page.box.edit:HasFocus())
        assert.matches("to copy", page.hint:GetText())
        page.box.edit:ClearFocus()
        assert.matches("^cameraDistance\nNow: 2%.6\nDefault: 1%.9\nHow far", page.box.edit:GetText())
        assert.is_true(page.foot:IsShown())
    end)

    it("gives no reset line it is not sure of", function()
        local _, ns = open()
        local function line(reset, flag)
            local setting = { name = "a", reset = reset }
            if flag then
                setting[flag] = true
            end
            return ns.CVars.ResetLine(setting)
        end
        assert.are.equal("/console a 1", line("1"))
        assert.is_nil(line(nil))
        for _, flag in ipairs({ "locked", "secure", "readOnly" }) do
            assert.is_nil(line("1", flag))
        end
        assert.is_nil(ns.CVars.ResetLine({ name = "a b", reset = "1" }))
        assert.is_nil(ns.CVars.ResetLine({ name = "a;b", reset = "1" }))
        local _, _, _, page = open(function(_, client)
            client.cvars = { { "a", "1", "", {}, "" }, { "b", "1", "two words", {}, "" }, { "c", "1", "x|y", {}, "" } }
            client.cvars[4] = { "d", "1", "0;quit", {}, "" }
        end)
        for _, row in ipairs(page.table.shown) do
            assert.is_nil(row.setting.reset)
        end
        assert.are.equal(4, #page.table.shown)
    end)

    it("takes names out, cuts long values and hides secrets", function()
        local _, _, _, page = open(function(session, client)
            session.env.UnitName = function()
                return "Somebody"
            end
            client.cvars = {
                { "a", string.rep("x", 195) .. "Somebody" .. string.rep("y", 300), "", {}, "For Somebody" },
                { "b", Harness.secret("5"), "1", {}, "" },
                { "c", "REFUSED", "1", {}, "" },
            }
        end)
        page.allChip.button:Click()
        assert.are.equal("a b", names(page))
        local value = page.table.shown[1].texts.value
        assert.are.equal(string.rep("x", 195) .. "<me>y ... (cut)", value)
        assert.are.equal("hidden", page.table.shown[2].texts.value)
        assert.is_false(page.table.shown[2].setting.differs)
        assert.matches("No value for 1%.", page.foot:GetText())
        page.table.rows[1]:Click()
        assert.matches("For <me>", page.box.edit:GetText())
    end)

    it("reads in slices, anew at each opening, and not for each new error", function()
        local session, ns, client, page = open(function(_, client)
            for i = 1, 300 do
                client.cvars[#client.cvars + 1] = { "setting" .. i, "1", "0", {}, "" }
            end
            client.cost = 5
        end)
        assert.matches("at most 5 ms at once", page.foot:GetText())
        assert.is_true(page.readBy.worked >= 30)
        assert.are.equal(1, client.read.setting1)
        session.env.geterrorhandler()("Interface/AddOns/Foo/A.lua:1: new")
        session:flush(100)
        ns.Window.Refresh()
        session:flush(100)
        assert.are.equal(1, client.read.setting1)
        click(session, page, "cameraDistance")
        client.cvars[1][2] = "3"
        ns.Window.Hide()
        ns.Window.Open("cvars")
        session:flush(100)
        assert.are.equal(2, client.read.setting1)
        assert.matches("Now: 3\n", page.box.edit:GetText())
        page.again:Click()
        ns.Window.Hide()
        session:flush(100)
        assert.are.equal(2, client.read.setting1)
    end)

    it("reads nothing behind the Overview", function()
        local session, ns, client = open()
        ns.Window.ShowOverview(true)
        session.env.geterrorhandler()("Interface/AddOns/Foo/A.lua:1: new")
        session:flush(100)
        assert.are.equal(1, client.read.autoLoot)
        ns.Window.Open("cvars")
        session:flush(100)
        assert.are.equal(2, client.read.autoLoot)
    end)

    it("says so when reading breaks, without a loop, and the window goes on", function()
        local session, ns, _, page = open(function(session)
            session.env.ConsoleGetAllCommands = function()
                error("no console")
            end
        end)
        session:flush(100)
        assert.matches("The error is in the list", page.foot:GetText())
        assert.are.equal(1, ns.Capture.internalErrors)
        assert.are.equal(0, #session.world.timers)
        assert.is_false((select(3, ns.Window.Page("cvars"))))
    end)

    it("saves nothing, and hooks and watches nothing", function()
        local hooked = false
        local session = open(function(session)
            local real = session.env.hooksecurefunc
            session.env.hooksecurefunc = function(target, ...)
                hooked = hooked or target == session.env.C_CVar
                return real(target, ...)
            end
        end)
        assert.is_false(hooked)
        assert.is_nil(next(session.world.events.CVAR_UPDATE or {}))
        assert.is_nil(session:logout().LightningBugDB.cvars)
    end)
end)

describe("two values", function()
    it("are the same when only the writing differs", function()
        local _, ns = open()
        assert.is_true(ns.CVars.Same("1", "1.0"))
        assert.is_true(ns.CVars.Same("a", "a"))
        assert.is_false(ns.CVars.Same("a", "b"))
        assert.is_false(ns.CVars.Same("", "0"))
    end)
end)
