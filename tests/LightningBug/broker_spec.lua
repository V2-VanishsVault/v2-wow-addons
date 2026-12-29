-- Lightning Bug: the LibDataBroker-1.1 object (ADR-0100). LibStub, CallbackHandler-1.0 and
-- LibDataBroker-1.1 are the real embedded copies in Libs/, loaded after Capture.lua. A display
-- AddOn is simulated by calling the object's OnClick and OnTooltipShow with a frame of its own,
-- and by registering LibDataBroker callbacks.

local ADDON = "!LightningBug"
local NAME = "Lightning Bug"

local function boot(opts, before)
    local session = Harness.new(opts)
    if before then
        before(session)
    end
    session:boot({ ADDON })
    return session, session.ns[ADDON]
end

local function raise(session, text)
    session.env.geterrorhandler()(text or "Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value")
    session:flush()
end

local function object(session)
    return session.env.LibStub("LibDataBroker-1.1"):GetDataObjectByName(NAME)
end

local function newTooltip()
    local tooltip = { lines = {} }
    function tooltip:AddLine(text)
        table.insert(self.lines, text)
    end
    return tooltip
end

local function chatMatching(session, pattern)
    local found = 0
    for _, line in ipairs(session:chat()) do
        if line:find(pattern, 1, true) then
            found = found + 1
        end
    end
    return found
end

describe("the Lightning Bug broker object", function()
    it("exists after login as a data source with the label, the bug icon and a count of 0", function()
        local session, ns = boot()
        local o = object(session)
        assert.is_not_nil(o)
        assert.are.equal(ns.Broker.object, o)
        assert.are.equal("data source", o.type)
        assert.are.equal(NAME, o.label)
        assert.are.equal("Interface\\AddOns\\!LightningBug\\Media\\icon.png", o.icon)
        assert.are.equal("0", o.text)
        assert.are.equal("function", type(o.OnClick))
        assert.are.equal("function", type(o.OnTooltipShow))
        assert.are.equal(0, ns.Capture.internalErrors)
        assert.is_nil(ns.Broker.error)
    end)

    it("is created when the file loads, so a display that looks only once finds it", function()
        local session = Harness.new()
        session:load(ADDON)
        assert.is_not_nil(object(session))
    end)

    it("counts new errors, repeats included, and tells displays through LibDataBroker", function()
        local session = boot()
        local seen = {}
        local LDB = session.env.LibStub("LibDataBroker-1.1")
        local display = {}
        LDB.RegisterCallback(display, "LibDataBroker_AttributeChanged_" .. NAME .. "_text", function(_, _, _, value)
            seen[#seen + 1] = value
        end)
        raise(session)
        assert.are.equal("1 error", object(session).text)
        raise(session)
        assert.are.equal("2 errors", object(session).text)
        raise(session, "Interface/AddOns/Bar/Bar.lua:3: bad argument")
        assert.are.equal("3 errors", object(session).text)
        assert.are.same({ "1 error", "2 errors", "3 errors" }, seen)
    end)

    it("goes back to 0 after Clear all (window, /lbug clear and the menu) and counts again", function()
        local session, ns = boot()
        raise(session)
        -- The window's Clear all runs Store.Clear, then Button.Update(0) (as clear_spec does).
        ns.Window.Show()
        ns.Store.Clear()
        ns.Button.Update(0)
        assert.are.equal("0", object(session).text)
        raise(session)
        assert.are.equal("1 error", object(session).text)
        session.env.SlashCmdList.LIGHTNINGBUG("clear")
        assert.are.equal("0", object(session).text)
        raise(session)
        object(session).OnClick({}, "RightButton")
        local menu = session.world.menus[#session.world.menus]
        for _, e in ipairs(menu.entries) do
            if e.text == "Clear all" then
                e.callback()
            end
        end
        assert.are.equal("0", object(session).text)
    end)

    it("opens and closes the error window on a left click", function()
        local session, ns = boot()
        raise(session)
        local displayFrame = {}
        object(session).OnClick(displayFrame, "LeftButton")
        assert.is_true(ns.Window.IsShown())
        object(session).OnClick(displayFrame, "LeftButton")
        assert.is_false(ns.Window.IsShown())
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("opens the button's context menu at the display's frame on a right click", function()
        local session, ns = boot()
        local displayFrame = {}
        object(session).OnClick(displayFrame, "RightButton")
        local menu = session.world.menus[#session.world.menus]
        assert.is_not_nil(menu)
        assert.are.equal(displayFrame, menu.owner)
        local texts = {}
        for _, e in ipairs(menu.entries) do
            texts[#texts + 1] = e.text or "-"
        end
        assert.are.same(
            { "Lightning Bug", "Lock position", "Show minimap button", "-", "Open errors", "Clear all", "Hide button" },
            texts
        )
        assert.is_false(ns.Store.Get("locked"))
    end)

    it("locks and unlocks on a right click when the game's menu is missing, as the button does", function()
        local session, ns = boot(nil, function(s)
            s.env.MenuUtil = nil
        end)
        object(session).OnClick({}, "RightButton")
        assert.is_true(ns.Store.Get("locked"))
        assert.are.equal(1, chatMatching(session, "menu is not available"))
    end)

    it("fills the display's tooltip with the title, the count and the clicks", function()
        local session = boot()
        raise(session)
        raise(session)
        local tooltip = newTooltip()
        object(session).OnTooltipShow(tooltip)
        assert.are.equal(NAME, tooltip.lines[1])
        assert.are.equal("2 errors since login or the last Clear all", tooltip.lines[2])
        assert.are.equal("Left-click: open errors. Right-click: options.", tooltip.lines[#tooltip.lines])
        tooltip = newTooltip()
        session.env.SlashCmdList.LIGHTNINGBUG("clear")
        object(session).OnTooltipShow(tooltip)
        assert.are.equal("No errors since login or the last Clear all", tooltip.lines[2])
    end)
end)

describe("a broken broker", function()
    it("never stops capture or login when LibDataBroker raises errors", function()
        -- A newer LibStub from another AddOn whose LibDataBroker raises on every call.
        local session, ns = boot(nil, function(s)
            local broken = {
                NewDataObject = function()
                    error("broken LibDataBroker", 0)
                end,
            }
            s.env.LibStub = setmetatable({ minor = 99, libs = {}, minors = {} }, {
                __call = function(_, major)
                    if major == "LibDataBroker-1.1" then
                        return broken
                    end
                end,
            })
            s.env.LibStub.NewLibrary = function()
                return nil
            end
            s.env.LibStub.GetLibrary = function(_, major)
                if major == "CallbackHandler-1.0" or major == "LibDataBroker-1.1" then
                    return broken
                end
            end
        end)
        assert.is_nil(ns.Broker.object)
        assert.are.equal("broken LibDataBroker", ns.Broker.error)
        assert.is_true(ns.Capture.internalErrors >= 1)
        assert.are.equal(1, chatMatching(session, "loaded. /lbug shows errors."))
        assert.are.equal("Lightning Bug (the broker display): broken LibDataBroker", ns.Store.Problems()[1].message)
        raise(session)
        assert.are.equal(2, ns.Store.ErrorsSinceClear())
        assert.is_true(ns.Button.Frame():IsShown())
    end)

    it("still catches errors when LibDataBroker is missing", function()
        -- LibDBIcon needs LibDataBroker and would raise while loading; the harness does not catch a
        -- file's load error as the game's handler would, so it is left out too.
        local session, ns = boot({ skipFiles = { "LibDataBroker", "LibDBIcon" } })
        assert.is_nil(ns.Broker.object)
        assert.are.equal("LibDataBroker-1.1 is not loaded", ns.Broker.error)
        session.env.SlashCmdList.LIGHTNINGBUG("status")
        assert.are.equal(1, chatMatching(session, "no broker display object: LibDataBroker-1.1 is not loaded."))
        raise(session)
        assert.are.equal(1, ns.Store.ErrorsSinceClear())
        assert.is_true(ns.Button.Frame():IsShown())
        assert.are.equal(1, chatMatching(session, "loaded. /lbug shows errors."))
    end)

    it("stops following the count when a display's callback keeps raising errors", function()
        local session, ns = boot()
        local LDB = session.env.LibStub("LibDataBroker-1.1")
        local calls = 0
        LDB.RegisterCallback({}, "LibDataBroker_AttributeChanged_" .. NAME, function()
            calls = calls + 1
            error("display broke", 0)
        end)
        raise(session)
        -- Each failing update raises one more error, which the next drain counts; the loop stops.
        for _ = 1, 10 do
            session:flush()
        end
        assert.are.equal(ns.Broker.MAX_FAILURES, calls)
        assert.is_true(ns.Broker.stopped)
        local errors = ns.Store.ErrorsSinceClear()
        session:flush()
        assert.are.equal(errors, ns.Store.ErrorsSinceClear())
        -- Capture and the button carry on.
        raise(session)
        assert.are.equal(errors + 1, ns.Store.ErrorsSinceClear())
        assert.is_true(ns.Button.Frame():IsShown())
        -- The tooltip and /lbug status say the text stopped.
        local tooltip = newTooltip()
        object(session).OnTooltipShow(tooltip)
        local said = false
        for _, line in ipairs(tooltip.lines) do
            said = said or line == ns.Broker.STOPPED
        end
        assert.is_true(said)
        session.env.SlashCmdList.LIGHTNINGBUG("status")
        assert.are.equal(1, chatMatching(session, "broker display text stopped updating"))
    end)

    it("counts only failed updates in a row, so separate one-off display errors never stop it", function()
        local session, ns = boot()
        local LDB = session.env.LibStub("LibDataBroker-1.1")
        local broken = false
        LDB.RegisterCallback({}, "LibDataBroker_AttributeChanged_" .. NAME, function()
            if broken then
                broken = false
                error("display broke once", 0)
            end
        end)
        for _ = 1, ns.Broker.MAX_FAILURES * 2 do
            broken = true
            raise(session)
            -- The display's error is counted on this drain, and this update succeeds.
            session:flush()
        end
        assert.is_true(not ns.Broker.stopped)
        assert.are.equal(ns.Broker.Text(ns.Store.ErrorsSinceClear()), object(session).text)
        local tooltip = newTooltip()
        object(session).OnTooltipShow(tooltip)
        for _, line in ipairs(tooltip.lines) do
            assert.are_not.equal(ns.Broker.STOPPED, line)
        end
        session.env.SlashCmdList.LIGHTNINGBUG("status")
        assert.are.equal(0, chatMatching(session, "broker display"))
    end)
end)

-- ADR-0020 and ADR-0100: the error handler is installed before any library code runs, so an error
-- raised while a library loads reaches Lightning Bug and not the handler that held the slot before.
describe("the load order of the embedded libraries", function()
    it("lists Version.lua and Capture.lua first and every Libs\\ file after Capture.lua", function()
        local toc = assert(io.open("addons/" .. ADDON .. "/" .. ADDON .. ".toc", "r"))
        local files = {}
        for line in toc:lines() do
            local file = string.match(line, "^%s*(.-)%s*$")
            if file ~= "" and not string.match(file, "^#") then
                files[#files + 1] = file
            end
        end
        toc:close()
        assert.are.equal("Version.lua", files[1])
        assert.are.equal("Capture.lua", files[2])
        local libs = 0
        for i, file in ipairs(files) do
            if string.match(file, "^Libs\\") then
                libs = libs + 1
                assert.is_true(i > 2, file .. " is listed before Capture.lua")
            end
        end
        assert.are.equal(4, libs)
    end)

    it("has Lightning Bug's handler in place when LibStub.lua starts, so an error there is caught", function()
        local original, during
        local message = "Interface/AddOns/!LightningBug/Libs/LibStub/LibStub.lua:1: broke while loading"
        local session, ns = boot({
            beforeFile = function(path, env)
                if string.find(path, "LibStub.lua", 1, true) then
                    during = env.geterrorhandler()
                    -- An error raised while the first library file loads.
                    during(message)
                end
            end,
        }, function(s)
            original = s.env.geterrorhandler()
        end)
        assert.is_not_nil(during)
        assert.are_not.equal(original, during)
        session:flush()
        assert.are.equal(1, ns.Store.ErrorsSinceClear())
        local found = false
        for _, problem in ipairs(ns.Store.Data().problems) do
            found = found or string.find(problem.message or "", "broke while loading", 1, true) ~= nil
        end
        assert.is_true(found)
    end)
end)
