-- Lightning Bug's minimap button (MinimapButton.lua, ADR-0102): the broker object (ADR-0100)
-- registered with the real embedded LibDBIcon-1.0 (Libs/LibDBIcon-1.0, through the .toc's lib.xml)
-- against the stubs. The stubs' Minimap is 198 by 198; LibDBIcon places a ROUND
-- minimap's buttons at radius width / 2 + 5.

local ADDON = "!LightningBug"
local NAME = "Lightning Bug"
local RADIUS = 198 / 2 + 5

local function boot(opts, before)
    local session = Harness.new(opts)
    if before then
        before(session)
    end
    session:boot({ ADDON })
    return session, session.ns[ADDON]
end

local function slash(session, text)
    session.env.SlashCmdList.LIGHTNINGBUG(text)
end

local function raise(session)
    session.env.geterrorhandler()("Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value")
    session:flush()
end

local function near(expected, actual, what)
    assert.is_true(math.abs(expected - actual) < 1e-6, string.format("%s: expected %s, got %s", what, expected, actual))
end

local function expectAngle(button, degrees)
    local point, _, relativePoint, x, y = button:GetPoint(1)
    assert.are.equal("CENTER", point)
    assert.are.equal("CENTER", relativePoint)
    near(math.cos(math.rad(degrees)) * RADIUS, x, "x")
    near(math.sin(math.rad(degrees)) * RADIUS, y, "y")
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

local function rightClickBug(session, ns)
    session:script(ns.Button.Frame(), "OnClick", "RightButton")
    return session.world.menus[#session.world.menus]
end

local function entry(menu, text)
    for _, e in ipairs(menu.entries) do
        if e.text == text then
            return e
        end
    end
    return nil
end

local function drag(session, button, x, y)
    session:script(button, "OnDragStart", "LeftButton")
    session.world.cursor = { x, y }
    if button:GetScript("OnUpdate") then
        session:script(button, "OnUpdate", 0.016)
    end
    session:script(button, "OnDragStop")
end

describe("Lightning Bug's minimap button", function()
    it("is registered with LibDBIcon at PLAYER_LOGIN, not before, with the broker object", function()
        local session = Harness.new()
        local ns = session:load(ADDON)
        local lib = session.env.LibStub("LibDBIcon-1.0", true)
        assert.is_not_nil(lib)
        assert.is_false(lib:IsRegistered(NAME))
        assert.is_nil(ns.MinimapButton.Button())
        session:fire("PLAYER_LOGIN")
        session:fire("PLAYER_ENTERING_WORLD", true, false)
        session:flush()
        assert.is_true(lib:IsRegistered(NAME))
        local button = ns.MinimapButton.Button()
        assert.are.equal(lib:GetMinimapButton(NAME), button)
        assert.are.equal("LibDBIcon10_" .. NAME, button:GetName())
        assert.are.equal(session.env.Minimap, button:GetParent())
        assert.are.equal(ns.Broker.object, button.dataObject)
        assert.are.equal(session.env.LightningBugDB.minimap, button.db)
        assert.are.equal("Interface\\AddOns\\!LightningBug\\Media\\icon.png", button.icon:GetTexture())
        assert.are.equal(0, ns.Capture.internalErrors)
        assert.is_nil(ns.MinimapButton.error)
    end)

    it("is shown at 270 degrees by default, written to LightningBugDB.minimap at login", function()
        local _, ns = boot()
        local button = ns.MinimapButton.Button()
        assert.same({ minimapPos = 270 }, ns.Store.Data().minimap)
        assert.are.equal(270, ns.MinimapButton.Angle())
        assert.is_true(button:IsShown())
        expectAngle(button, 270)
        assert.are.equal("minimap button: shown at 270 degrees.", ns.MinimapButton.Describe())
    end)

    it("opens the window on a left click and the bug's menu at the minimap button on a right click", function()
        local session, ns = boot()
        raise(session)
        local button = ns.MinimapButton.Button()
        session:script(button, "OnClick", "LeftButton")
        assert.is_true(ns.Window.IsShown())
        session:script(button, "OnClick", "LeftButton")
        assert.is_false(ns.Window.IsShown())
        session:script(button, "OnClick", "RightButton")
        local menu = session.world.menus[#session.world.menus]
        assert.is_not_nil(menu)
        assert.are.equal(button, menu.owner)
        assert.is_not_nil(entry(menu, "Show minimap button"))
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("shows the broker tooltip in LibDBIcon's tooltip", function()
        local session, ns = boot()
        raise(session)
        local button = ns.MinimapButton.Button()
        local tip = session.env.LibStub("LibDBIcon-1.0").tooltip
        session:script(button, "OnEnter")
        assert.are.equal(button, tip._owner)
        assert.are.equal(NAME, tip._lines[1])
        assert.are.equal("1 error since login or the last Clear all", tip._lines[2])
        assert.are.equal("Left-click: open errors. Right-click: options.", tip._lines[#tip._lines])
        session:script(button, "OnLeave")
        assert.is_false(tip:IsShown())
    end)

    it("follows a drag and saves the position", function()
        local session, ns = boot()
        local button = ns.MinimapButton.Button()
        local cx, cy = 1791, 951
        drag(session, button, cx, cy + 50)
        near(90, ns.MinimapButton.Angle(), "angle")
        near(90, ns.Store.Data().minimap.minimapPos, "saved")
        expectAngle(button, 90)
    end)
end)

describe("/lbug minimap", function()
    it("hide and show save hide and apply it, with a chat line saying how to bring it back", function()
        local session, ns = boot()
        local button = ns.MinimapButton.Button()
        slash(session, "minimap hide")
        assert.is_false(button:IsShown())
        assert.same({ minimapPos = 270, hide = true }, ns.Store.Data().minimap)
        assert.are.equal(1, chatMatching(session, "minimap button hidden. /lbug minimap show brings it back."))
        assert.are.equal("minimap button: hidden.", ns.MinimapButton.Describe())
        slash(session, "MINIMAP SHOW")
        assert.is_true(button:IsShown())
        assert.same({ minimapPos = 270 }, ns.Store.Data().minimap)
        assert.are.equal(1, chatMatching(session, "minimap button shown."))
    end)

    it("lock and unlock save lock and take the drag away and back", function()
        local session, ns = boot()
        local button = ns.MinimapButton.Button()
        slash(session, "minimap lock")
        assert.is_true(ns.MinimapButton.IsLocked())
        assert.same({ minimapPos = 270, lock = true }, ns.Store.Data().minimap)
        assert.is_nil(button:GetScript("OnDragStart"))
        assert.are.equal("minimap button: shown at 270 degrees, locked.", ns.MinimapButton.Describe())
        slash(session, "minimap unlock")
        assert.is_false(ns.MinimapButton.IsLocked())
        assert.same({ minimapPos = 270 }, ns.Store.Data().minimap)
        assert.is_not_nil(button:GetScript("OnDragStart"))
    end)

    it("reset puts it back at 270 degrees and keeps hide and lock", function()
        local session, ns = boot()
        local button = ns.MinimapButton.Button()
        drag(session, button, 1791, 951 + 50)
        slash(session, "minimap lock")
        slash(session, "minimap reset")
        expectAngle(button, 270)
        assert.same({ minimapPos = 270, lock = true }, ns.Store.Data().minimap)
        assert.are.equal(1, chatMatching(session, "minimap button moved back to 270 degrees."))
    end)

    it("without an argument says the state and the usage, and /lbug help lists it", function()
        local session = boot()
        slash(session, "minimap")
        assert.are.equal(1, chatMatching(session, "minimap button: shown at 270 degrees."))
        assert.are.equal(1, chatMatching(session, "/lbug minimap show | hide | lock | unlock | reset"))
        slash(session, "help")
        assert.are.equal(1, chatMatching(session, "/lbug minimap show|hide|lock|unlock|reset"))
    end)

    it("keeps the position, hide and lock across a reload", function()
        local session, ns = boot()
        drag(session, ns.MinimapButton.Button(), 1791, 951 + 50)
        slash(session, "minimap lock")
        slash(session, "minimap hide")
        local saved = session:logout()
        near(90, saved.LightningBugDB.minimap.minimapPos, "saved position")
        assert.is_true(saved.LightningBugDB.minimap.hide)
        assert.is_true(saved.LightningBugDB.minimap.lock)
        local _, ns2 = boot({ saved = saved })
        local button = ns2.MinimapButton.Button()
        assert.is_false(button:IsShown())
        assert.is_nil(button:GetScript("OnDragStart"))
        expectAngle(button, 90)
    end)
end)

describe("the bug's menu checkbox for the minimap button", function()
    it("is ticked while shown and hides and shows the button, saved", function()
        local session, ns = boot()
        local button = ns.MinimapButton.Button()
        local box = entry(rightClickBug(session, ns), "Show minimap button")
        assert.are.equal("checkbox", box.kind)
        assert.is_true(box.isSelected())
        box.setSelected()
        assert.is_false(button:IsShown())
        assert.is_true(session.env.LightningBugDB.minimap.hide)
        assert.are.equal(1, chatMatching(session, "/lbug minimap show brings it back"))
        box = entry(rightClickBug(session, ns), "Show minimap button")
        assert.is_false(box.isSelected())
        box.setSelected()
        assert.is_true(button:IsShown())
        assert.is_nil(session.env.LightningBugDB.minimap.hide)
        assert.are.equal(0, ns.Capture.internalErrors)
    end)
end)

describe("with both the bug button and the minimap button hidden", function()
    local HINT = "/lbug button errors or /lbug minimap show brings one back"

    it("says how to get either back when the second one is hidden, in help and in status", function()
        local session, ns = boot()
        slash(session, "minimap hide")
        assert.are.equal(0, chatMatching(session, HINT))
        entry(rightClickBug(session, ns), "Hide button").callback()
        assert.are.equal(1, chatMatching(session, HINT))
        slash(session, "help")
        assert.are.equal(2, chatMatching(session, HINT))
        slash(session, "status")
        assert.are.equal(3, chatMatching(session, HINT))
        -- /lbug still opens the errors.
        slash(session, "")
        assert.is_true(ns.Window.IsShown())
        slash(session, "minimap show")
        slash(session, "help")
        assert.are.equal(3, chatMatching(session, HINT))
    end)

    it("says it when the bug button is hidden second, through /lbug button never", function()
        local session = boot()
        slash(session, "minimap hide")
        slash(session, "button never")
        assert.are.equal(1, chatMatching(session, HINT))
    end)

    it("says how to get the bug back when there is no minimap button at all", function()
        local session = boot({ skipFiles = { "LibDBIcon" } })
        slash(session, "button never")
        assert.are.equal(
            1,
            chatMatching(session, "there is no minimap button. /lbug button errors brings the bug back")
        )
    end)
end)

describe("a broken LibDBIcon", function()
    it("missing: no button, no checkbox, settings still save, capture and login carry on", function()
        local session, ns = boot({ skipFiles = { "LibDBIcon" } })
        assert.is_nil(session.env.LibStub("LibDBIcon-1.0", true))
        assert.is_nil(ns.MinimapButton.Button())
        assert.are.equal("LibDBIcon-1.0 is not loaded", ns.MinimapButton.error)
        assert.is_nil(entry(rightClickBug(session, ns), "Show minimap button"))
        slash(session, "minimap hide")
        slash(session, "minimap lock")
        slash(session, "minimap reset")
        assert.same({ minimapPos = 270, hide = true, lock = true }, ns.Store.Data().minimap)
        slash(session, "minimap")
        assert.are.equal(1, chatMatching(session, "minimap button: not available (LibDBIcon-1.0 is not loaded)."))
        assert.are.equal(1, chatMatching(session, "loaded. /lbug shows errors."))
        raise(session)
        assert.are.equal(1, ns.Store.ErrorsSinceClear())
        assert.is_true(ns.Button.Frame():IsShown())
        assert.are.equal("1 error", ns.Broker.object.text)
    end)

    it("raising in Register: no button, the failure recorded, capture, login and the bug carry on", function()
        local session, ns = boot(nil, function(s)
            s.world.beforeFile = function(path, env)
                if string.find(path, "MinimapButton.lua", 1, true) then
                    env.LibStub("LibDBIcon-1.0").Register = function()
                        error("broken register", 0)
                    end
                end
            end
        end)
        assert.is_nil(ns.MinimapButton.Button())
        assert.are.equal("broken register", ns.MinimapButton.error)
        assert.is_true(ns.Capture.internalErrors >= 1)
        assert.are.equal(1, chatMatching(session, "loaded. /lbug shows errors."))
        assert.is_nil(entry(rightClickBug(session, ns), "Show minimap button"))
        assert.are.equal("Lightning Bug (the minimap button): broken register", ns.Store.Problems()[1].message)
        raise(session)
        assert.are.equal(2, ns.Store.ErrorsSinceClear())
        assert.is_true(ns.Button.Frame():IsShown())
        slash(session, "status")
        assert.are.equal(1, chatMatching(session, "minimap button: not available (broken register)."))
    end)

    it("raising after login: the settings save and the menu keeps working", function()
        local session, ns = boot()
        local lib = session.env.LibStub("LibDBIcon-1.0")
        lib.Hide = function()
            error("broken hide", 0)
        end
        local box = entry(rightClickBug(session, ns), "Show minimap button")
        box.setSelected()
        assert.is_true(ns.Store.Data().minimap.hide)
        assert.are.equal("broken hide", ns.MinimapButton.error)
        slash(session, "status")
        assert.are.equal(1, chatMatching(session, "minimap button: a call into LibDBIcon failed (broken hide)."))
        assert.is_nil(ns.Button.menuError)
        assert.is_not_nil(entry(rightClickBug(session, ns), "Open errors"))
        raise(session)
        assert.are.equal(2, ns.Store.ErrorsSinceClear()) -- the raised one, and "broken hide" itself
    end)

    it("without a broker object: no button, the reason recorded, and capture carries on", function()
        local session, ns = boot({
            beforeFile = function(path, env)
                if string.find(path, "Broker.lua", 1, true) then
                    env.LibStub("LibDataBroker-1.1").NewDataObject = function()
                        error("broken broker", 0)
                    end
                end
            end,
        })
        assert.is_not_nil(session.env.LibStub("LibDBIcon-1.0", true))
        assert.is_nil(ns.Broker.object)
        assert.is_nil(ns.MinimapButton.Button())
        assert.are.equal("no broker object to show", ns.MinimapButton.error)
        raise(session)
        assert.are.equal(2, ns.Store.ErrorsSinceClear()) -- the raised one, and "broken broker" itself
    end)
end)

describe("the load order of LibDBIcon", function()
    it("lists Libs\\LibDBIcon-1.0\\lib.xml after Capture.lua and after LibDataBroker", function()
        local toc = assert(io.open("addons/" .. ADDON .. "/" .. ADDON .. ".toc", "r"))
        local files, at = {}, {}
        for line in toc:lines() do
            local file = string.match(line, "^%s*(.-)%s*$")
            if file ~= "" and not string.match(file, "^#") then
                files[#files + 1] = file
                at[file] = #files
            end
        end
        toc:close()
        local dbicon = at["Libs\\LibDBIcon-1.0\\lib.xml"]
        assert.is_not_nil(dbicon)
        assert.is_true(dbicon > at["Capture.lua"])
        assert.is_true(dbicon > at["Libs\\LibDataBroker-1.1\\LibDataBroker-1.1.lua"])
        assert.is_true(at["MinimapButton.lua"] > at["Broker.lua"])
        for i, file in ipairs(files) do
            if string.match(file, "^Libs\\") then
                assert.is_true(i > at["Capture.lua"], file .. " is listed before Capture.lua")
            end
        end
    end)

    it("ships LibDBIcon unmodified: its files have the SHA-256 its NOTICE.md states", function()
        local Sha256 = dofile("tests/lib/sha256.lua")
        assert.are.equal("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", Sha256("abc"))
        local function read(file)
            local f = assert(io.open("addons/" .. ADDON .. "/Libs/LibDBIcon-1.0/" .. file, "rb"))
            local text = f:read("*a")
            f:close()
            return text
        end
        local notice = read("NOTICE.md")
        for file, digest in pairs({
            ["LibDBIcon-1.0.lua"] = "cafa823dfb9f216eb476af4bcd2fad4c25c718f39b7565fa1c924dbebac41f91",
            ["lib.xml"] = "f9f8ad1829bee7f9aabb610e3a2e6e930119e4b7ea5e4acdff9524567a440356",
        }) do
            assert.are.equal(digest, Sha256(read(file)), file)
            assert.is_not_nil(string.find(notice, digest, 1, true), "NOTICE.md does not state " .. file)
        end
    end)
end)
