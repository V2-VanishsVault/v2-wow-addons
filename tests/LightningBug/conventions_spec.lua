-- ADR-0196 for Lightning Bug: what it shares with DaylightUI's own pages and windows, with and without DaylightUI.
-- The second click, the reset arrows and "Reset settings", motion (the button's light, the window's fade), the
-- right-click on the head, and the name in chat.
local Daylight = dofile("tests/LightningBug/daylight_fake.lua")

local ADDON = "!LightningBug"
local ERROR = "Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value"

--- motion: nil for a DaylightUI without the calls, else its Motion switch. styled false: no DaylightUI.
local function boot(styled, motion)
    local session = Harness.new()
    session:boot({ ADDON })
    local dui = styled and Daylight.install(session, { motion = motion }) or nil
    return session, session.ns[ADDON], dui
end

local function raise(session, message)
    session.env.geterrorhandler()(message or ERROR)
    session:flush()
end

local function wait(session, seconds)
    session.world.now = session.world.now + seconds
end

local function words(button)
    return button.text and button.text:GetText() or button:GetText()
end

local function settings(ns)
    ns.Window.Open("settings")
    local p, rows = (ns.Window.Page("settings")), {}
    for _, row in ipairs(p.rows) do
        rows[row.entry.key] = row
    end
    return p, rows
end

for _, styled in ipairs({ false, true }) do
    local look = styled and " in DaylightUI's look" or " in the plain look"

    describe("Clear all" .. look, function()
        local session, ns, dui, page
        before_each(function()
            session, ns, dui = boot(styled)
            if dui then
                dui.scale = 1.5 -- where "Click again" is wider than the button's least width
            end
            raise(session)
            ns.Window.Show()
            page = ns.Window.Page("bugs")
        end)

        it("asks for a second click, in amber, and does not move", function()
            local width = page.clearButton:GetWidth()
            page.clearButton:Click()
            assert.matches("Click again", words(page.clearButton))
            assert.are.equal(width, page.clearButton:GetWidth())
            if styled then
                ns.Window.Refresh()
                assert.are.equal(width, page.clearButton:GetWidth())
                assert.is_true(width >= page.clearButton.text:GetStringWidth() + 20)
            end
            assert.are.equal("Click again to forget every saved problem. ", page.hint:GetText())
            if styled then
                local c = page.clearButton.text._textColor
                assert.are.same(dui.colors.WARN, { c[1], c[2], c[3] })
            else
                assert.matches("^|cffffa033", words(page.clearButton))
            end
            assert.are.equal(1, #ns.Store.Problems("all"))
            wait(session, 0.1)
            page.clearButton:Click() -- a double click
            assert.are.equal(1, #ns.Store.Problems("all"))
            wait(session, 0.3)
            page.clearButton:Click()
            assert.are.equal(0, #ns.Store.Problems("all"))
            assert.are.equal("Clear all", words(page.clearButton))
        end)

        it("waits 3 seconds, and forgets the first click when the window closes", function()
            local seconds
            local real = session.env.C_Timer.NewTimer
            session.env.C_Timer.NewTimer = function(after, fn)
                seconds = after
                return real(after, fn)
            end
            page.clearButton:Click()
            assert.are.equal(3, seconds)
            session:flush()
            assert.are.equal("Clear all", words(page.clearButton))
            assert.are.equal("", page.hint:GetText())
            if styled then
                local c = page.clearButton.text._textColor
                assert.are.same(dui.colors.BAD, { c[1], c[2], c[3] })
            end
            page.clearButton:Click()
            ns.Window.Hide()
            ns.Window.Show()
            assert.are.equal("Clear all", words(page.clearButton))
            wait(session, 1)
            page.clearButton:Click()
            assert.are.equal(1, #ns.Store.Problems("all"))
        end)

        it("says in the tooltip that is open what the next click does", function()
            session:script(page.clearButton, "OnEnter")
            page.clearButton:Click()
            assert.are.equal("Click again to clear", session.env.GameTooltip._lines[1])
        end)
    end)

    describe("the Settings page" .. look, function()
        it("has an arrow on each changed setting only, and the arrow puts it back", function()
            local session, ns = boot(styled)
            local p, rows = settings(ns)
            for key, row in pairs(rows) do
                assert.is_false(row.reset.button:IsShown(), key)
            end
            assert.are.equal("Every setting is as it was at first.", p.changed:GetText())
            assert.is_false(p.resetButton:IsShown())

            rows.group.switch.button:Click()
            rows.sound.chips[3].button:Click()
            rows.minimap.switch.button:Click()
            for key, row in pairs(rows) do
                local changed = key == "group" or key == "sound" or key == "minimap"
                assert.are.equal(changed, row.reset.button:IsShown(), key)
            end
            assert.are.equal("3 settings on this page are changed", p.changed:GetText())

            for _, key in ipairs({ "group", "sound", "minimap" }) do
                rows[key].reset.button:Click()
                assert.is_false(rows[key].reset.button:IsShown(), key)
            end
            assert.is_true(ns.Store.Get("group"))
            assert.is_true(rows.group.switch.on)
            assert.are.equal("buzz", ns.Store.Get("sound"))
            assert.is_false(ns.MinimapButton.IsHidden())
            assert.are.same({}, ns.Store.Data().settings)
            session:flush()
            assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
        end)

        it("does with the arrow what the switch does", function()
            local session, ns = boot(styled)
            raise(session)
            local _, rows = settings(ns)
            rows.button.chips[3].button:Click()
            assert.is_false(ns.Button.Frame():IsShown())
            rows.button.reset.button:Click()
            assert.is_true(ns.Button.Frame():IsShown())
            rows.locked.switch.button:Click()
            rows.locked.reset.button:Click()
            assert.matches("button unlocked", session:chat()[#session:chat()])
        end)

        it("says on the arrow what comes back", function()
            local session, ns = boot(styled)
            local _, rows = settings(ns)
            rows.button.chips[1].button:Click()
            local arrow = rows.button.reset.button
            if styled then
                assert.are.equal("ui-reset.png", arrow.file)
                assert.are.same({ "Reset", "Back to: When there are errors" }, { arrow.tip() })
                arrow:Click()
                assert.is_nil((arrow.tip())) -- DaylightUI asks a moment later
            else
                assert.is_true(#arrow.lines > 8)
                session:script(arrow, "OnEnter")
                assert.are.same({ "Reset", "Back to: When there are errors" }, session.env.GameTooltip._lines)
            end
        end)

        it("resets all with two clicks, and keeps errors, pins and the window's place", function()
            local session, ns = boot(styled)
            raise(session)
            ns.Store.Pin(ns.Store.Problems("all")[1], true)
            ns.Store.Data().window = { x = 100, y = 50 }
            local p, rows = settings(ns)
            for _, key in ipairs({ "group", "locals", "chat", "locked", "minimap" }) do
                rows[key].switch.button:Click()
            end
            p.resetButton:Click()
            assert.matches("Click again", words(p.resetButton))
            p.resetButton:Click()
            assert.is_false(ns.Store.Get("group"))
            wait(session, 1)
            p.resetButton:Click()
            assert.are.same({}, ns.Store.Data().settings)
            assert.is_false(ns.MinimapButton.IsHidden())
            assert.is_false(p.resetButton:IsShown())
            assert.are.equal("Every setting is as it was at first.", p.changed:GetText())
            assert.is_true(ns.Store.Problems("all")[1].pinned)
            assert.are.same({ x = 100, y = 50 }, ns.Store.Data().window)
        end)

        it("resets the others when one fails, and records it", function()
            local session, ns = boot(styled)
            local p, rows = settings(ns)
            rows.locked.switch.button:Click()
            rows.chat.switch.button:Click()
            ns.Button.SetLocked = function()
                error("lock broke", 0)
            end
            p.resetButton:Click()
            wait(session, 1)
            p.resetButton:Click()
            assert.is_false(ns.Store.Get("chat"))
            assert.matches("lock broke", ns.Capture.lastFault)
        end)

        it("has a light on each row, and a click beside a switch is a click on it", function()
            local session, ns = boot(styled)
            local _, rows = settings(ns)
            local row, over = rows.group, false
            row.back.IsMouseOver = function()
                return over
            end
            -- In the game a control is one level above its parent, and so above this.
            assert.are.equal(row.back:GetParent():GetFrameLevel(), row.back._level)
            over = true
            session:script(row.back, "OnEnter")
            assert.is_true(row.light:IsShown())
            session:script(row.back, "OnLeave") -- onto the switch, which lies on it
            assert.is_true(row.light:IsShown())
            row.back:Click()
            assert.is_false(ns.Store.Get("group"))
            assert.is_false(row.switch.on)
            over = false
            session:script(row.switch.button, "OnLeave")
            assert.is_false(row.light:IsShown())
            session:script(rows.sound.chips[1].button, "OnEnter")
            assert.is_true(rows.sound.light:IsShown())
            rows.sound.back:Click() -- nothing to switch
            assert.are.equal("buzz", ns.Store.Get("sound"))
            session:script(rows.sound.back, "OnHide")
            assert.is_false(rows.sound.light:IsShown())
            assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
        end)

        it("keeps the arrow inside the page and beside the name", function()
            local _, ns = boot(styled)
            local _, rows = settings(ns)
            for key, row in pairs(rows) do
                local _, _, _, x = row.reset.button:GetPoint(1)
                local name = math.min(row.title:GetStringWidth(), row.title:GetWidth())
                assert.is_true(x >= 52 + name, key)
                assert.is_true(x + 20 <= 980 - 24 - 4, key)
            end
        end)
    end)

    describe("the window's head" .. look, function()
        it("puts the window back with a right-click, keeps the size, and says so", function()
            local session, ns = boot(styled)
            ns.Store.Data().window = { x = 100, y = 50, w = 1200, h = 800 }
            ns.Window.Show()
            local frame, head = ns.Window.Frame(), ns.Window.Head()
            assert.are.equal(100, frame:GetLeft())
            session:script(head, "OnEnter")
            assert.matches("Right%-click: back to the middle", table.concat(session.env.GameTooltip._lines, "\n"))
            session:script(head, "OnMouseUp", "LeftButton")
            assert.are.equal(100, frame:GetLeft())
            session:script(head, "OnMouseUp", "RightButton")
            assert.are.equal((1920 - 1200) / 2, frame:GetLeft())
            assert.are.same({ w = 1200, h = 800 }, ns.Store.Data().window)
        end)

        it("drags the window, and a right-click meanwhile does nothing", function()
            local session, ns = boot(styled)
            ns.Store.Data().window = { x = 7, y = 9 }
            ns.Window.Show()
            local frame, head = ns.Window.Frame(), ns.Window.Head()
            session:script(head, "OnDragStart")
            assert.is_true(frame._moving)
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", session.env.UIParent, "TOPLEFT", 100, -50)
            session:script(head, "OnMouseUp", "RightButton")
            assert.is_true(frame._moving)
            assert.are.same({ x = 7, y = 9 }, ns.Store.Data().window)
            session:script(head, "OnDragStop")
            assert.are.same({ x = 100, y = 50 }, ns.Store.Data().window)
            session:script(head, "OnMouseUp", "RightButton")
            assert.is_nil(ns.Store.Data().window)
        end)
    end)
end

describe("the bug button's light", function()
    it("pulses without DaylightUI, and while its motion is on", function()
        for _, motion in ipairs({ "none", true }) do
            local session, ns = boot(motion == true, motion == true or nil)
            raise(session)
            assert.are.equal("pulse", (ns.Button.Light()))
            ns.Window.Show()
            assert.is_nil((ns.Button.Light()))
            assert.are.equal(0, (select(2, ns.Button.Light())):GetAlpha())
        end
    end)

    it("is steady while motion is off, and goes out when all is read", function()
        local session, ns = boot(true, false)
        raise(session)
        local how, glow = ns.Button.Light()
        assert.are.equal("steady", how)
        assert.are.equal(0.6, glow:GetAlpha())
        ns.Window.Show()
        assert.is_nil((ns.Button.Light()))
        assert.are.equal(0, glow:GetAlpha())
    end)

    it("asks once when it goes on, never on each new error", function()
        local session, _, dui = boot(true, true)
        raise(session)
        local asked = dui.calls.MotionOn
        raise(session, "Interface/AddOns/Foo/B.lua:1: another")
        raise(session, "Interface/AddOns/Foo/C.lua:1: and another")
        assert.are.equal(asked, dui.calls.MotionOn)
    end)

    it("asks again after the loading screen, for errors from before DaylightUI was there", function()
        local session, ns = boot(false)
        raise(session)
        assert.are.equal("pulse", (ns.Button.Light()))
        Daylight.install(session, { motion = false })
        session:fire("PLAYER_ENTERING_WORLD")
        session:flush()
        assert.are.equal("steady", (ns.Button.Light()))
    end)

    it("pulses as before when the call fails, and records that once", function()
        local session, ns, dui = boot(true, true)
        dui.fail("MotionOn")
        raise(session)
        assert.are.equal("pulse", (ns.Button.Light()))
        assert.is_true(ns.Button.Frame():IsShown())
        assert.are.equal(1, ns.Capture.internalErrors)
        ns.Window.Show()
        ns.Window.Hide()
        session:flush()
        assert.are.equal(1, dui.calls.MotionOn)
    end)
end)

describe("the window's fade", function()
    it("starts visible and with everything drawn, and ends at full light whatever DaylightUI does", function()
        local session, ns, dui = boot(true, true)
        raise(session)
        ns.Window.Show()
        local frame = ns.Window.Frame()
        assert.are.equal(1, #dui.fades)
        assert.are.equal(frame, dui.fades[1].region)
        assert.are.equal(1, dui.fades[1].alpha)
        assert.are.equal("NORMAL", dui.fades[1].speed)
        assert.is_true(dui.fades[1].from >= 0.3)
        assert.is_true(ns.Window.IsShown())
        assert.matches("attempt to index a", (ns.Window.ReportBox()):GetText())
        session:flush() -- the fake never moved the alpha
        assert.are.equal(1, frame:GetAlpha())
        ns.Window.Open("settings") -- open already: no fade
        assert.are.equal(1, #dui.fades)
    end)

    it("does not happen with motion off, without DaylightUI, or when the call fails", function()
        for _, case in ipairs({ "off", "none", "fails", "missing" }) do
            local session, ns, dui = boot(case ~= "none", case ~= "off")
            if case == "fails" then
                dui.fail("Fade")
            elseif case == "missing" then
                dui.API.Fade = nil
            end
            ns.Window.Show()
            local frame = ns.Window.Frame()
            assert.are.equal(1, frame:GetAlpha(), case)
            assert.is_true(frame:IsShown(), case)
            ns.Window.Hide()
            assert.is_false(frame:IsShown(), case)
            assert.are.equal(1, frame:GetAlpha(), case)
            session:flush()
        end
    end)

    it("counts as closed while it fades out, and then hides at full light", function()
        local session, ns, dui = boot(true, true)
        raise(session)
        ns.Window.Show()
        session:flush()
        local frame = ns.Window.Frame()
        ns.Window.Hide()
        assert.are.equal(0, dui.fades[2].alpha)
        assert.is_false(ns.Window.IsShown())
        assert.is_false(frame:IsKeyboardEnabled())
        assert.is_true(frame:IsShown())
        frame:SetAlpha(0.1)
        session:flush()
        assert.is_false(frame:IsShown())
        assert.are.equal(1, frame:GetAlpha())
        -- An error that comes in meanwhile stays unread.
        ns.Window.Show()
        session:flush()
        ns.Window.Hide()
        raise(session, "Interface/AddOns/Foo/B.lua:1: another")
        assert.are.equal(1, ns.Store.UnreadCount())
    end)

    it("is taken back when the player opens the window again in the middle of it", function()
        local session, ns, dui = boot(true, true)
        raise(session)
        ns.Window.Show()
        session:flush()
        local frame = ns.Window.Frame()
        ns.Window.Hide()
        ns.Window.Toggle()
        assert.is_true(ns.Window.IsShown())
        assert.is_true(frame:IsKeyboardEnabled())
        session:flush()
        assert.is_true(frame:IsShown())
        assert.are.equal(1, frame:GetAlpha())

        -- Even when that fade can't start and the old one goes on.
        ns.Window.Hide()
        dui.fail("Fade")
        ns.Window.Show()
        frame:SetAlpha(0)
        session:flush()
        assert.is_true(frame:IsShown())
        assert.are.equal(1, frame:GetAlpha())
    end)
end)

describe("a chat line", function()
    it("starts with the name in its color and a colon, whichever file says it", function()
        local session, ns = boot(false)
        ns.Say("hello")
        ns.Button.SetLocked(true)
        session.env.SlashCmdList.LIGHTNINGBUG("status")
        ns.Store.Add = function() -- Capture.lua's own line, when the list is what broke
            error("list broke", 0)
        end
        raise(session)
        assert.matches("list broke", session:chat()[#session:chat()])
        assert.is_true(#session:chat() > 3)
        for _, line in ipairs(session:chat()) do
            assert.matches("^|cffffd35aLightning Bug|r: %S", line)
        end
    end)
end)
