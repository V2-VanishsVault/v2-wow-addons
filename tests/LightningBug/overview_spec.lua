-- The Overview in Lightning Bug's window (ADR-0128): the button at the top swaps the errors for it and back, in
-- DaylightUI's look and in the plain one.
local Daylight = dofile("tests/LightningBug/daylight_fake.lua")
local ADDON = "!LightningBug"

local function open(with)
    local session = Harness.new()
    session:boot({ ADDON })
    session.env.geterrorhandler()("Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value")
    session:flush()
    local dui = with and Daylight.install(session) or nil
    local ns = session.ns[ADDON]
    ns.Window.Show()
    session:flush()
    return session, ns, dui
end

describe("Lightning Bug's Overview", function()
    for _, with in ipairs({ true, false }) do
        it("takes the place of the errors and gives it back, look: " .. (with and "daylight" or "plain"), function()
            local session, ns = open(with)
            assert.are.equal(with and "daylight" or "plain", (ns.Window.Look()))
            local overview, button, main = ns.Window.OverviewParts()
            assert.is_false(overview:IsShown())
            assert.is_true(main:IsShown())
            local label = button.text or button
            assert.are.equal("About", label:GetText())
            session:script(button, "OnClick", "LeftButton")
            assert.is_true(overview:IsShown())
            assert.is_false(ns.Window.Rows()[1]:IsVisible())
            assert.is_true(ns.Window.CloseButton():IsVisible())
            session:script(button, "OnClick", "LeftButton")
            assert.is_false(overview:IsShown())
            assert.is_true(ns.Window.Rows()[1]:IsVisible())
            assert.are.equal(0, ns.Capture.internalErrors)
        end)
    end

    it("opens with /lbug about, and the window opens on the errors the next time", function()
        local session, ns = open(true)
        ns.Window.Hide()
        session.env.SlashCmdList.LIGHTNINGBUG("about")
        local overview, _, main = ns.Window.OverviewParts()
        assert.is_true(ns.Window.IsShown() and overview:IsShown())
        ns.Window.Hide()
        ns.Window.Show()
        assert.is_false(overview:IsShown())
        assert.is_true(main:IsShown())
    end)

    it("leaves an error unread until the errors show", function()
        local session, ns = open(false)
        ns.Window.Hide()
        session.env.geterrorhandler()("Interface/AddOns/Bar/Core.lua:3: boom")
        session:flush()
        assert.are.equal(1, ns.Store.UnreadCount())
        session.env.SlashCmdList.LIGHTNINGBUG("about")
        assert.are.equal(1, ns.Store.UnreadCount())
        local _, button = ns.Window.OverviewParts()
        session:script(button, "OnClick", "LeftButton")
        assert.are.equal(0, ns.Store.UnreadCount())
    end)

    it("shrinks when its texts are too tall for the window", function()
        local session = Harness.new()
        session:boot({ ADDON })
        local ns = session.ns[ADDON]
        local high = 263
        ns.Overview.Make = function()
            return function()
                return high
            end
        end
        ns.Window.Show(true)
        local overview = ns.Window.OverviewParts()
        assert.are.equal(1, overview:GetScale())
        high = 1200
        ns.Window.ShowOverview(true)
        assert.is_true(overview:GetScale() < 0.6)
    end)

    it("is laid out again when the window gets another width", function()
        local session = Harness.new()
        session:boot({ ADDON })
        local ns, widths = session.ns[ADDON], {}
        ns.Overview.Make = function()
            return function(width)
                widths[#widths + 1] = width
                return 263
            end
        end
        ns.Window.Show(true)
        local first = widths[#widths]
        session.env.LightningBugDB.window = { w = 790 } -- what the corner saves when the player lets go
        ns.Window.Layout()
        assert.is_true(widths[#widths] < first)
    end)

    it("still takes a new error while it shows", function()
        local session, ns = open(false)
        ns.Window.ShowOverview(true)
        session.env.geterrorhandler()("Interface/AddOns/Bar/Core.lua:3: boom")
        session:flush()
        ns.Window.ShowOverview(false)
        assert.are.equal("- Bar (1, 1 new)", ns.Window.Rows()[1].heading:GetText())
    end)

    it("lets the window work without the Overview's file", function()
        local session = Harness.new({ skipFiles = { "/Overview%.lua$" } })
        session:boot({ ADDON })
        local ns = session.ns[ADDON]
        ns.Window.Show()
        session.env.SlashCmdList.LIGHTNINGBUG("about")
        assert.is_true(ns.Window.IsShown())
    end)
end)
