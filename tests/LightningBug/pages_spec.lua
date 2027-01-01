-- The window's pages: each opens in both looks, /lbug opens the one it names, and a page that breaks leaves the
-- rest of the window alone and its error in the list. For the Bugs page a bare text list takes its place.
local Daylight = dofile("tests/LightningBug/daylight_fake.lua")
local Client = dofile("tests/LightningBug/client_fake.lua")

local ADDON = "!LightningBug"

local function open(styled, prepare)
    local session = Harness.new()
    session:boot({ ADDON })
    local ns = session.ns[ADDON]
    Client.install(session)
    session.env.geterrorhandler()("Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value")
    session:flush()
    local dui = styled and Daylight.install(session) or nil
    if prepare then
        prepare(ns, dui, session)
    end
    ns.Window.Show()
    session:flush()
    return session, ns, dui
end

local function slash(session, text)
    session.env.SlashCmdList.LIGHTNINGBUG(text)
end

local function messages(ns)
    local out = {}
    for _, problem in ipairs(ns.Store.Problems("all")) do
        out[#out + 1] = tostring(problem.message)
    end
    return table.concat(out, "\n")
end

local function breaks(text)
    return function()
        error(text, 0)
    end
end

for _, styled in ipairs({ false, true }) do
    describe("the pages " .. (styled and "in DaylightUI's look" or "in the plain window"), function()
        it("open with their tabs, one at a time, and are made when first opened", function()
            local session, ns = open(styled)
            local current, tabs = ns.Window.Current()
            assert.are.equal("bugs", current)
            assert.is_nil(ns.Window.Page("blocks"))
            assert.is_nil(ns.Window.Page("settings"))
            for _, key in ipairs({ "blocks", "globals", "cvars", "performance", "settings", "bugs" }) do
                tabs[key].button:Click()
                assert.are.equal(key, (ns.Window.Current()))
                for other, tab in pairs(tabs) do
                    assert.are.equal(other == key, tab.on)
                    local _, host, broken = ns.Window.Page(other)
                    if host then
                        assert.are.equal(other == key, host:IsShown())
                        assert.is_false(broken)
                    end
                end
            end
            session:flush()
            assert.are.equal(styled and "daylight" or "plain", (ns.Window.Look()))
            assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
        end)

        it("are what /lbug names, and /lbug alone always opens on Bugs", function()
            local session, ns = open(styled)
            for _, key in ipairs({ "settings", "performance", "cvars", "globals", "blocks", "bugs" }) do
                slash(session, key)
                assert.are.equal(key, (ns.Window.Current()))
                assert.is_true(ns.Window.IsShown())
            end
            slash(session, "settings")
            slash(session, "")
            assert.is_false(ns.Window.IsShown())
            slash(session, "")
            assert.are.equal("bugs", (ns.Window.Current()))
        end)

        it("that break leave the window, the other pages and their error in the list", function()
            local session, ns = open(styled, function(ns)
                ns.PageBlocks.Make = breaks("blocks broke")
            end)
            ns.Window.Open("blocks")
            local view, host, broken = ns.Window.Page("blocks")
            assert.is_true(broken)
            assert.is_true(host:IsShown())
            assert.matches("This page broke%. The others still work%.", view.text:GetText())
            session:flush()
            assert.matches("the blocks page%): blocks broke", messages(ns))
            ns.Window.Refresh()
            ns.Window.Open("settings")
            assert.is_false((select(3, ns.Window.Page("settings"))))
            ns.Window.Open("bugs")
            assert.is_true(#ns.Window.Rows() > 0)
            assert.are.equal(0, #session.world.timers)
        end)

        it("that break later do the same, without a loop", function()
            local session, ns = open(styled)
            ns.Window.Open("settings")
            ns.PageSettings.Get = breaks("settings broke")
            session.world.timerErrors = true
            session.env.geterrorhandler()("Interface/AddOns/Foo/B.lua:1: another")
            session:flush(20)
            assert.is_true((select(3, ns.Window.Page("settings"))))
            assert.are.equal(0, #session.world.timers)
            assert.matches("the settings page%): settings broke", messages(ns))
            ns.Window.Hide()
            ns.Window.Show()
            assert.is_true(ns.Window.IsShown())
        end)

        it("give way to a bare list when Bugs itself breaks", function()
            local session, ns = open(styled, function(ns)
                ns.List.Build = breaks("list broke")
            end)
            local view, host, broken = ns.Window.Page("bugs")
            assert.is_true(broken)
            assert.is_true(host:IsVisible())
            assert.matches("attempt to index a nil value", view.edit:GetText())
            session.env.geterrorhandler()("Interface/AddOns/Foo/B.lua:1: still caught")
            session:flush()
            assert.matches("still caught", view.edit:GetText())
            assert.matches("list broke", view.edit:GetText())
            ns.Window.Copy()
            ns.Window.Report()
            ns.Window.Filter("error")
            assert.is_nil(ns.Window.Rows())
            ns.Window.Open("settings")
            assert.is_false((select(3, ns.Window.Page("settings"))))
            ns.Window.Hide()
            ns.Window.Show()
            assert.is_true(ns.Window.IsShown())
            assert.are.equal(0, #session.world.timers)
        end)
    end)
end

describe("a page that fails in DaylightUI's look", function()
    it("is made once more in the plain one, inside the same window", function()
        local session, ns, dui = open(true)
        dui.fail("Switch", 3)
        ns.Window.Open("settings")
        local view, _, broken = ns.Window.Page("settings")
        assert.is_false(broken)
        assert.is_false(view.kit.styled)
        assert.are.equal("daylight", (ns.Window.Look()))
        assert.are.equal("API.Switch", ns.Look.errorCall)
        view.rows[1].switch.button:Click()
        assert.is_false(ns.Store.Get("group"))
        session:flush()
        assert.are.equal(1, ns.Capture.internalErrors)
        ns.Window.Open("blocks")
        assert.is_true((ns.Window.Page("blocks")).kit.styled)
    end)

    it("and one that cannot be made at all in Bugs still opens the window", function()
        local _, ns = open(false, function(ns)
            ns.PageBugs.Make = breaks("no page")
        end)
        assert.is_true(ns.Window.IsShown())
        local view, _, broken = ns.Window.Page("bugs")
        assert.is_true(broken)
        assert.matches("attempt to index a nil value", view.edit:GetText())
    end)
end)

describe("a refresh", function()
    it("calls nothing of DaylightUI on any page", function()
        local session, ns, dui = open(true)
        for _, key in ipairs({ "bugs", "blocks", "globals", "cvars", "performance", "settings" }) do
            ns.Window.Open(key)
            session:flush()
            local before = dui.total()
            session.env.geterrorhandler()("Interface/AddOns/Foo/" .. key .. ".lua:1: new")
            session:fire("ADDON_ACTION_BLOCKED", "Foo", "Jump" .. key)
            session:flush()
            ns.Window.Refresh()
            assert.are.equal(before, dui.total(), key)
        end
    end)

    it("repaints an open page when the style changes, and another when it opens", function()
        local _, ns, dui = open(true)
        ns.Window.Open("settings")
        ns.Window.Open("blocks")
        dui.colors.TEXT = { 0.1, 0.2, 0.3 }
        dui.colors.VALUE = { 0.3, 0.2, 0.1 }
        dui.fire("StyleChanged")
        assert.are.same({ 0.1, 0.2, 0.3, 1 }, (ns.Window.Page("blocks")).about._textColor)
        ns.Window.Open("settings")
        assert.are.same({ 0.3, 0.2, 0.1, 1 }, (ns.Window.Page("settings")).rows[1].title._textColor)
    end)
end)

describe("Escape", function()
    it("empties the search first, and closes the window from every other text box", function()
        for _, styled in ipairs({ false, true }) do
            local session, ns = open(styled)
            local page = ns.Window.Page("bugs")
            assert.is_nil(session.world.focus) -- opening takes no focus: the player may be running
            page.search:SetFocus()
            session:type(page.search, "foo")
            session:flush()
            session:script(page.search, "OnEscapePressed")
            assert.are.equal("", page.search:GetText())
            assert.is_true(ns.Window.IsShown())
            session:script(page.search, "OnEscapePressed")
            assert.is_false(ns.Window.IsShown())
            ns.Window.Show()
            page.tabs.report.button:Click()
            page.doing:SetFocus()
            session:type(page.doing, "jumping")
            session:script(page.doing, "OnEscapePressed")
            assert.is_false(ns.Window.IsShown())
            assert.are.equal(0, ns.Capture.internalErrors)
        end
    end)
end)
