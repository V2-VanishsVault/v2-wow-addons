-- Lightning Bug: the bug button's right-click menu, lock and move (ADR-0097). The right-click opens
-- Blizzard's context menu (stubbed: world.menus records its entries); the left button drags only
-- while unlocked; a plain left click still opens the window; without MenuUtil, or after it failed
-- once, a right-click locks and unlocks, with one chat line.

local ADDON = "!LightningBug"

local function boot(opts)
    local session = Harness.new(opts)
    session:boot({ ADDON })
    local ns = session.ns[ADDON]
    session.env.geterrorhandler()("Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value")
    session:flush()
    return session, ns
end

local function rightClick(session, ns)
    session:script(ns.Button.Frame(), "OnClick", "RightButton")
    local menus = session.world.menus
    return menus[#menus]
end

local function entry(menu, text)
    for _, e in ipairs(menu.entries) do
        if e.text == text then
            return e
        end
    end
end

local function chatMatching(session, pattern)
    local found = {}
    for _, line in ipairs(session:chat()) do
        if line:find(pattern, 1, true) then
            found[#found + 1] = line
        end
    end
    return found
end

local function tooltipLines(session, ns)
    session:script(ns.Button.Frame(), "OnEnter")
    return table.concat(session.env.GameTooltip._lines, "\n")
end

describe("the button's right-click menu", function()
    it("opens a context menu on the button with the title, lock, minimap, open, clear and hide entries", function()
        local session, ns = boot()
        local menu = rightClick(session, ns)
        assert.is_not_nil(menu)
        assert.are.equal(ns.Button.Frame(), menu.owner)
        local kinds, texts = {}, {}
        for _, e in ipairs(menu.entries) do
            kinds[#kinds + 1] = e.kind
            texts[#texts + 1] = e.text or "-"
        end
        assert.are.same({ "title", "checkbox", "checkbox", "divider", "button", "button", "button" }, kinds)
        assert.are.same(
            { "Lightning Bug", "Lock position", "Show minimap button", "-", "Open errors", "Clear all", "Hide button" },
            texts
        )
        -- The right-click no longer toggles the lock by itself.
        assert.is_false(ns.Store.Get("locked"))
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("locks and unlocks through the checkbox, and saves it", function()
        local session, ns = boot()
        local lock = entry(rightClick(session, ns), "Lock position")
        assert.is_false(lock.isSelected())
        lock.setSelected()
        assert.is_true(ns.Store.Get("locked"))
        assert.is_true(session.env.LightningBugDB.settings.locked)
        assert.are.equal(1, #chatMatching(session, "button locked."))
        lock = entry(rightClick(session, ns), "Lock position")
        assert.is_true(lock.isSelected())
        lock.setSelected()
        assert.is_false(ns.Store.Get("locked"))
    end)

    it("opens the window and clears all problems, and the open window shows none", function()
        local session, ns = boot()
        local menu = rightClick(session, ns)
        entry(menu, "Open errors").callback()
        assert.is_true(ns.Window.IsShown())
        local edit = ns.Window.ReportBox()
        assert.is_true(edit:GetText() ~= "")
        entry(menu, "Clear all").callback()
        assert.are.equal(0, #ns.Store.Problems("all"))
        assert.is_false(ns.Button.Frame():IsShown())
        -- The open window was redrawn: no problem is selected, so the report box is empty.
        assert.are.equal("", edit:GetText())
    end)

    it("reads a saved lock: the checkbox is ticked and the button does not move", function()
        local session, ns = boot({
            saved = { LightningBugDB = { schema = 1, session = 1, settings = { locked = true } } },
        })
        assert.is_true(ns.Store.Get("locked"))
        assert.is_true(entry(rightClick(session, ns), "Lock position").isSelected())
        local button = ns.Button.Frame()
        session:script(button, "OnDragStart")
        assert.is_true(button._moving ~= true)
    end)

    it("hides the button and says how to bring it back", function()
        local session, ns = boot()
        entry(rightClick(session, ns), "Hide button").callback()
        assert.are.equal("never", ns.Store.Get("button"))
        assert.is_false(ns.Button.Frame():IsShown())
        assert.are.equal(1, #chatMatching(session, "/lbug button errors brings it back"))
        session.env.SlashCmdList.LIGHTNINGBUG("button errors")
        ns.Button.Update(0)
        assert.is_true(ns.Button.Frame():IsShown())
    end)

    it("falls back to locking and unlocking, with one chat line, when MenuUtil is missing", function()
        local session, ns = boot()
        session.env.MenuUtil = nil
        session:script(ns.Button.Frame(), "OnClick", "RightButton")
        assert.is_true(ns.Store.Get("locked"))
        session:script(ns.Button.Frame(), "OnClick", "RightButton")
        assert.is_false(ns.Store.Get("locked"))
        assert.are.equal(1, #chatMatching(session, "the game's menu is not available"))
        assert.are.equal(0, #session.world.menus)
        assert.matches("Right%-click: lock%.", tooltipLines(session, ns))
    end)

    it("changes nothing on the right-click where the menu raises an error, then falls back", function()
        local session, ns = boot()
        session.env.MenuUtil.CreateContextMenu = function()
            error("menu broke")
        end
        session:script(ns.Button.Frame(), "OnClick", "RightButton")
        -- That click neither locks nor leaves a half-built menu open.
        assert.is_false(ns.Store.Get("locked"))
        assert.matches("menu broke", ns.Button.menuError)
        assert.are.equal(1, session.world.menusClosed)
        assert.are.equal(1, #chatMatching(session, "the game's menu failed"))
        -- From then on the button says and does the fallback.
        assert.is_false(ns.Button.HasMenu())
        assert.matches("Right%-click: lock%.", tooltipLines(session, ns))
        session:script(ns.Button.Frame(), "OnClick", "RightButton")
        assert.is_true(ns.Store.Get("locked"))
        session:script(ns.Button.Frame(), "OnClick", "RightButton")
        assert.is_false(ns.Store.Get("locked"))
        assert.are.equal(0, #chatMatching(session, "the game's menu is not available"))
        -- The error itself is in the list (ADR-0117).
        session:flush()
        assert.are.equal(1, ns.Capture.internalErrors)
        assert.matches("the button's menu.*menu broke", ns.Store.Problems()[1].message)
    end)
end)

describe("moving the button", function()
    it("is unlocked by default and drags with the left button only", function()
        local _, ns = boot()
        assert.is_false(ns.Store.Get("locked"))
        assert.are.same({ "LeftButton" }, ns.Button.Frame()._drag)
    end)

    it("moves and saves its place while unlocked, without opening the window", function()
        local session, ns = boot()
        local button = ns.Button.Frame()
        session:script(button, "OnDragStart")
        assert.is_true(button._moving)
        button:ClearAllPoints()
        button:SetPoint("CENTER", session.env.UIParent, "CENTER", 40, -20)
        session:script(button, "OnDragStop")
        assert.is_false(button._moving)
        local saved = session.env.LightningBugDB.button
        assert.are.equal("CENTER", saved.point)
        assert.are.equal(40, saved.x)
        -- The mouse-up that ends the drag is not a click.
        session:script(button, "OnClick", "LeftButton")
        assert.is_false(ns.Window.IsShown())
        -- The next click is.
        session:flush()
        session:script(button, "OnClick", "LeftButton")
        assert.is_true(ns.Window.IsShown())
    end)

    it("does not move while locked, and a click still opens the window", function()
        local session, ns = boot()
        ns.Button.SetLocked(true)
        local button = ns.Button.Frame()
        session:script(button, "OnDragStart")
        assert.is_true(button._moving ~= true)
        session:script(button, "OnClick", "LeftButton")
        assert.is_true(ns.Window.IsShown())
    end)

    it("saves nothing and swallows no click after a drag while locked", function()
        local session, ns = boot()
        ns.Button.SetLocked(true)
        local button = ns.Button.Frame()
        session:script(button, "OnDragStart")
        session:script(button, "OnDragStop")
        assert.is_nil(session.env.LightningBugDB.button)
        session:script(button, "OnClick", "LeftButton")
        assert.is_true(ns.Window.IsShown())
    end)

    it("says right-click opens options, and drag to move only while unlocked", function()
        local session, ns = boot()
        local text = tooltipLines(session, ns)
        assert.matches("Left%-click: open errors%. Right%-click: options%.", text)
        assert.matches("Drag to move", text)
        ns.Button.SetLocked(true)
        assert.is_nil(tooltipLines(session, ns):find("Drag to move", 1, true))
    end)
end)
