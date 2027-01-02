-- Lightning Bug's window look, Copy and Escape (ADR-0096, ADR-0105). With DaylightUI (API 1.18 or
-- later) the window wears DaylightUI's look through its public API; without it, with an older one, or
-- when any of its calls fails while the window is built, it is the plain window and still works.
-- After the window is built a failing call changes nothing the player needs. DaylightUI is the small
-- fake in daylight_fake.lua. Copy selects all of the selected problem's copy and focuses the box;
-- the hint never mentions Escape. Escape closes the window, from the report box and from the
-- window's own keyboard, and the keyboard is off in combat and under AddOn restrictions. Nothing in
-- Lightning Bug calls CopyToClipboard.
local Daylight = dofile("tests/LightningBug/daylight_fake.lua")

local ADDON = "!LightningBug"
local MESSAGE = "Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value"

--- Boots Lightning Bug, records one error, puts the fake DaylightUI in place (`with` true, or its
--- options), runs `prepare(session, dui)`, opens the window and returns the session, Lightning Bug's
--- ns and the fake.
local function open(with, prepare)
    local session = Harness.new()
    session:boot({ ADDON })
    session.env.geterrorhandler()(MESSAGE)
    session:flush()
    local dui = with and Daylight.install(session, type(with) == "table" and with or nil) or nil
    if prepare then
        prepare(session, dui)
    end
    local ns = session.ns[ADDON]
    ns.Window.Show()
    session:flush()
    return session, ns, dui
end

local function checkWorks(session, ns)
    assert.is_true(ns.Window.IsShown())
    local edit = ns.Window.ReportBox()
    local shown = string.gsub(string.gsub(edit:GetText(), "|cff%x%x%x%x%x%x", ""), "|r", "") -- without its colors
    assert.is_true(string.find(shown, "attempt to index a nil value", 1, true) ~= nil)
    ns.Window.Copy()
    assert.is_true((ns.Window.ReportBox()):HasFocus())
    session:script(ns.Window.CloseButton(), "OnClick", "LeftButton")
    assert.is_false(ns.Window.IsShown())
end

--- The /lbug status lines, joined.
local function statusText(session)
    local from = #session:chat()
    session.env.SlashCmdList.LIGHTNINGBUG("status")
    return table.concat(session:chat(), "\n", from + 1)
end

--- True for the hidden frame a failed look leaves behind, false when any of them still shows.
local function onlyOneWindow(session, ns)
    local windows = 0
    for _, f in ipairs(session.world.frames) do
        if f._toplevel and f:IsShown() then
            windows = windows + 1
            assert.are.equal(ns.Window.Frame(), f)
        end
    end
    return windows == 1
end

local function rgb(region, field)
    local c = region[field]
    return { c[1], c[2], c[3] }
end

local function luminance(c)
    local out = 0
    for i, weight in ipairs({ 0.2126, 0.7152, 0.0722 }) do
        local v = c[i]
        v = v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
        out = out + v * weight
    end
    return out
end

local function contrast(a, b)
    local la, lb = luminance(a), luminance(b)
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end

--- Opens the window in blocked mode, so the notice shows, with an optional fake DaylightUI.
local function openBlocked()
    local session = Harness.new()
    session:takeHandlerSlot("!BugGrabber", { global = "BugGrabber" })
    session:boot({ ADDON })
    local dui = Daylight.install(session)
    local ns = session.ns[ADDON]
    ns.Window.Show()
    session:flush()
    return session, ns, dui
end

describe("the window in DaylightUI's look", function()
    it("is made from its public API, without a plugin name", function()
        local session, ns, dui = open(true)
        local kind, parts = ns.Window.Look()
        assert.are.equal("daylight", kind, ns.Window.StyleProblem())
        assert.are.equal(1, #dui.skins)
        assert.are.equal(ns.Window.Frame(), dui.skins[1].frame)
        assert.are.same({ window = true }, dui.skins[1].opts)
        assert.are.equal("Lightning Bug", parts.title:GetText())
        assert.are.equal("title", dui.texts[1].size)
        assert.are.equal("v" .. ns.VERSION, parts.version:GetText())
        assert.are.equal("small", dui.texts[2].size)
        assert.are.equal("Interface\\AddOns\\!LightningBug\\Media\\icon.png", parts.bug:GetTexture())
        assert.are.equal(parts.bug, (select(2, parts.title:GetPoint(1)))) -- the bug stands before the title
        assert.is_nil(dui.calls.For)
        assert.is_nil(ns.Look.error)
        assert.is_nil(ns.Window.StyleProblem())
        assert.is_nil(string.find(statusText(session), "DaylightUI", 1, true))
        checkWorks(session, ns)
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("makes every button with API.Button, Copy the main one and the dangerous ones red", function()
        local session, ns, dui = open(true)
        -- Fix, Session / all, Clear all, Keep locals, Ignore, Pin, Report, Copy and About, and the three of the
        -- Overview: Start the tour (the main one there), What's new and Overlaps.
        assert.are.equal(12, dui.calls.Button)
        assert.are.equal(2, dui.calls.MainButton)
        assert.is_true(dui.buttons.Copy.main)
        assert.is_true(dui.buttons["Start the tour"].main)
        local point, _, _, x, y = dui.buttons.Copy:GetPoint(1)
        assert.are.equal("BOTTOMLEFT", point)
        assert.are.equal(980 - 12, x + dui.buttons.Copy:GetWidth()) -- it ends at the right edge
        assert.are.equal(12, y)
        for _, label in ipairs({ "Clear all", "Turn off BugGrabber" }) do
            assert.are.same(dui.colors.BAD, rgb(dui.buttons[label].text, "_textColor"), label)
        end
        assert.are.equal(ns.Window.ReportButton(), dui.buttons.Report)
        dui.buttons["Clear all"]:Click()
        session.world.now = session.world.now + 1
        dui.buttons["Clear all"]:Click()
        assert.are.equal(0, #ns.Store.Data().problems)
    end)

    it("lights the row under the mouse and marks the picked one in the accent", function()
        local session, ns, dui = open(true)
        local row = ns.Window.Rows()[2] -- below the heading
        assert.is_true(row.selectedBg:IsShown())
        assert.are.same({ 0.6, 0.3, 0.9, 0.18 }, row.selectedBg._vertex)
        assert.is_false(row.hover:IsShown())
        session:script(row, "OnEnter")
        assert.is_true(row.hover:IsShown())
        session:script(row, "OnLeave")
        assert.is_false(row.hover:IsShown())
        -- A hover still shows when API.Light fails.
        dui.fail("Light")
        session:script(row, "OnEnter")
        assert.is_true(row.hover:IsShown())
        assert.matches("Light", ns.Look.errorCall)
    end)

    it("scrolls the list three rows a notch, and the report, through its scroll pills", function()
        local session, ns, dui = open(true, function(s)
            for i = 1, 20 do
                s.env.geterrorhandler()("Interface/AddOns/Foo" .. i .. "/A.lua:1: boom")
            end
            s:flush()
        end)
        ns.Store.Set("group", false)
        ns.Window.Refresh()
        assert.are.equal(2, #dui.scrolls)
        local list = dui.scrolls[1].opts
        assert.are.same({ 0, 3, 18 }, { list.read() }) -- 21 problems, 18 rows
        local rows = ns.Window.Rows()
        local fourth = rows[4].problem
        session:script(ns.Window.Frame(), "OnMouseWheel", -1)
        assert.are.equal(fourth, rows[1].problem)
        session:script(ns.Window.Frame(), "OnMouseWheel", -1)
        assert.are.same({ 3, 3, 18 }, { list.read() })
        list.write(2.4) -- a glide passes values between rows
        assert.are.same({ 2, 3, 18 }, { list.read() })
        -- A pill that breaks leaves the wheel working.
        dui.scrolls[1].Wheel = nil
        session:script(ns.Window.Frame(), "OnMouseWheel", 1)
        assert.are.same({ 0, 3, 18 }, { list.read() })
        assert.are.equal("API.Scroll", ns.Look.errorCall)

        local edit = ns.Window.ReportBox()
        local scroll = edit:GetParent()
        scroll:SetHeight(100)
        edit:SetHeight(300)
        session:script(scroll, "OnMouseWheel", -1)
        assert.are.equal(40, scroll:GetVerticalScroll())
        dui.scrolls[2].Wheel = nil
        session:script(scroll, "OnMouseWheel", -1)
        assert.are.equal(80, scroll:GetVerticalScroll())
    end)

    it("shows the report in DaylightUI's font, or the client's when that does not load", function()
        local session, ns, dui = open(true)
        local edit = ns.Window.ReportBox()
        assert.are.same({ dui.font, 12, "" }, edit._font)
        local real = edit.SetFont
        for _, broken in ipairs({
            function()
                return false
            end,
            function()
                error("could not load", 0)
            end,
        }) do
            rawset(edit, "SetFont", function(self, file, ...)
                if file == dui.font then
                    return broken()
                end
                return real(self, file, ...)
            end)
            dui.fire("StyleChanged")
            assert.are.same({ session.env.STANDARD_TEXT_FONT, 12, "" }, edit._font)
        end
        assert.is_nil(ns.Look.error)
    end)

    it("moves the report box below the texts above it when a larger text scale needs the room", function()
        local _, ns, dui = open(true)
        local edit = ns.Window.ReportBox()
        local box, meaning = edit:GetParent(), ns.Window.Details()
        local _, facts = ns.Window.Tiles()
        local function top()
            local point, _, _, _, y = box:GetPoint(1)
            assert.are.equal("TOPLEFT", point)
            return -y
        end
        local function needed()
            local _, _, _, _, y = meaning:GetPoint(1)
            return meaning:GetStringHeight() + 8 + facts.height - y
        end
        local first = top()
        assert.is_true(first >= needed())
        dui.scale = 1.6
        dui.fire("StyleChanged")
        assert.is_true(top() > first)
        assert.is_true(top() >= needed())
        -- Reopened: the same place. The box keeps some height however tall the texts get.
        ns.Window.Hide()
        ns.Window.Show()
        assert.is_true(top() >= needed())
        dui.scale = 4
        dui.fire("StyleChanged")
        assert.is_true(box:GetHeight() >= 100)
        assert.is_true(ns.Window.Frame():GetHeight() > 660)
        dui.scale = 1
        dui.fire("StyleChanged")
        assert.are.equal(first, top())
        assert.are.equal(660, ns.Window.Frame():GetHeight())
        assert.is_nil(ns.Look.error)
    end)

    it("keeps the report readable whatever colors a theme picks", function()
        local _, ns, dui = open(true)
        local edit = ns.Window.ReportBox()
        local back = ns.Window.Page("bugs").box.back
        assert.are.same(dui.colors.TEXT, rgb(edit, "_textColor"))
        for _, theme in ipairs({
            { text = { 0.9, 0.9, 0.9 }, card = { 0.95, 0.95, 0.9 } },
            { text = { 0.1, 0.1, 0.1 }, card = { 0.05, 0.05, 0.1 } },
            { text = { 0.5, 0.5, 0.5 }, card = { 0.45, 0.45, 0.45 } },
        }) do
            dui.colors.TEXT = theme.text
            dui.cards.card = { theme.card[1], theme.card[2], theme.card[3], 0.1 }
            dui.fire("StyleChanged")
            assert.are.same({ theme.card[1], theme.card[2], theme.card[3], 1 }, back._vertex)
            assert.is_true(contrast(rgb(edit, "_textColor"), theme.card) >= 4.5)
        end
    end)

    it("has the notice and its two-click button", function()
        local session, ns, dui = openBlocked()
        local notice, text, fix = ns.Window.Notice()
        assert.is_true(notice:IsShown())
        assert.matches("BugGrabber", text:GetText())
        assert.are.equal(1, #dui.skins) -- the window has the room, so nothing changed its size
        ns.Window.Refresh()
        assert.are.equal(1, #dui.skins)
        assert.are.equal("Turn off BugGrabber", fix.text:GetText())
        session:script(fix, "OnClick", "LeftButton")
        assert.matches("again", fix.text:GetText())
        assert.are.equal(0, #session.world.addonCalls)
        session:flush() -- the question times out
        assert.are.equal("Turn off BugGrabber", fix.text:GetText())
        session:script(fix, "OnClick", "LeftButton")
        session.world.now = session.world.now + 1
        session:script(fix, "OnClick", "LeftButton")
        assert.is_nil(session.world.reloadRequested)
        assert.are.equal(2, #session.world.addonCalls)
        assert.are.equal(0, ns.Capture.internalErrors)
    end)
end)

describe("a style change", function()
    it("repaints an open window at once", function()
        local _, ns, dui = open(true)
        local _, parts = ns.Window.Look()
        assert.are.equal("Lightning Bug", dui.listeners[1].owner)
        dui.accent = { 0.1, 0.9, 0.2 }
        dui.colors.TITLE = { 0.2, 0.4, 0.6 }
        dui.font = "Fonts\\Other.ttf"
        dui.fire("StyleChanged")
        assert.are.same({ 0.1, 0.9, 0.2, 0.18 }, ns.Window.Rows()[1].selectedBg._vertex)
        assert.are.same({ 0.2, 0.4, 0.6 }, rgb(parts.title, "_textColor"))
        assert.are.equal("Fonts\\Other.ttf", ns.Window.ReportBox()._font[1])
    end)

    it("waits for the next open while the window is closed", function()
        local _, ns, dui = open(true)
        ns.Window.Hide()
        dui.accent = { 0.1, 0.9, 0.2 }
        local before = dui.total()
        dui.fire("StyleChanged")
        dui.fire("StyleChanged")
        assert.are.equal(before, dui.total())
        ns.Window.Show()
        assert.are.same({ 0.1, 0.9, 0.2, 0.18 }, ns.Window.Rows()[1].selectedBg._vertex)
        local after = dui.total()
        ns.Window.Hide()
        ns.Window.Show() -- nothing changed: nothing to paint
        assert.are.equal(after, dui.total())
    end)
end)

describe("the plain window", function()
    it("is what opens without DaylightUI", function()
        local session, ns = open()
        assert.are.equal("plain", (ns.Window.Look()))
        assert.is_nil(ns.Window.StyleProblem())
        checkWorks(session, ns)
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("is what opens with a DaylightUI that is too old, too new or half loaded, and status says why", function()
        for _, version in ipairs({ { major = 1, minor = 17 }, { major = 2, minor = 0 } }) do
            local session, ns, dui = open(version)
            assert.are.equal("plain", (ns.Window.Look()))
            assert.are.equal(0, dui.total())
            assert.is_nil(ns.Look.error)
            local text = statusText(session)
            assert.matches("plain look", text)
            assert.is_true(string.find(text, "its API is " .. version.major .. "." .. version.minor, 1, true) ~= nil)
            checkWorks(session, ns)
        end
        local session, ns = open(true, function(s)
            s.env.DaylightUI.API = nil
        end)
        assert.are.equal("plain", (ns.Window.Look()))
        assert.matches("did not finish loading", statusText(session))
    end)

    it("replaces a look that fails at any step, once, and status says which call", function()
        -- How often a good build makes each call: every one of those is a step that can fail.
        local _, _, good = open(true)
        local steps = 0
        for name, count in pairs(good.calls) do
            for after = 0, count - 1 do
                steps = steps + 1
                local session, ns, dui = open(true, function(_, d)
                    d.fail(name, after)
                end)
                local what = name .. " after " .. after
                assert.are.equal("plain", (ns.Window.Look()), what)
                assert.are.equal("API." .. name, ns.Look.errorCall, what)
                assert.are.equal("test failure in " .. name, ns.Look.error, what)
                assert.is_true(onlyOneWindow(session, ns), what)
                local expected = "the window uses its plain look because DaylightUI's API."
                    .. name
                    .. " failed: test failure in "
                    .. name
                assert.is_true(string.find(statusText(session), expected, 1, true) ~= nil, what)
                -- Never tried again, on a style change or the next open.
                local calls = dui.total()
                dui.fire("StyleChanged")
                ns.Window.Hide()
                ns.Window.Show()
                assert.are.equal(calls, dui.total(), what)
                checkWorks(session, ns)
                -- In the list too, once (ADR-0117).
                session:flush()
                assert.are.equal(1, ns.Capture.internalErrors, what)
                assert.are.equal(2, #ns.Store.Data().problems, what)
                assert.are.equal(
                    "Lightning Bug (DaylightUI's look): API." .. name .. " failed: test failure in " .. name,
                    ns.Store.Problems()[1].message,
                    what
                )
            end
        end
        assert.is_true(steps > 60, "only " .. steps .. " steps")
    end)

    it("replaces a look whose calls are missing or return nothing useful", function()
        local cases = {
            { "Rule", nil, "it is missing" },
            {
                "Text",
                function() end,
                "it returned nothing",
            },
            {
                "On",
                function() end,
                "it returned nothing",
            },
            {
                "Colors",
                function()
                    return { TITLE = { 1, 1, 1 } }
                end,
                "it has no VALUE color",
            },
            {
                "Button",
                function(parent)
                    return parent:CreateTexture()
                end,
                "it has no text",
            },
            {
                "Chip",
                function()
                    return {}
                end,
                "it has no SetOn or FitWidth",
            },
            {
                "Skin",
                function()
                    error(Harness.secret("x"), 0)
                end,
                "it raised an error",
            },
        }
        for _, case in ipairs(cases) do
            local session, ns = open(true, function(_, dui)
                dui.API[case[1]] = case[2]
            end)
            assert.are.equal("plain", (ns.Window.Look()), case[1])
            assert.are.equal("API." .. case[1], ns.Look.errorCall)
            assert.are.equal(case[3], ns.Look.error)
            checkWorks(session, ns)
        end
    end)
end)

describe("after the window is built", function()
    it("a DaylightUI that starts failing never stops Refresh, Copy, Escape or closing", function()
        local session, ns, dui = open(true)
        for name in pairs(dui.calls) do
            dui.fail(name)
        end
        dui.fire("StyleChanged")
        assert.are.equal("daylight", (ns.Window.Look()))
        assert.are.equal("API.Colors", ns.Look.errorCall)
        assert.matches("the window works, but", statusText(session))
        assert.is_true((pcall(ns.Window.Refresh)))
        ns.Window.Hide()
        ns.Window.Show()
        assert.are.equal(0, ns.Store.UnreadCount())
        assert.is_false(session:key(ns.Window.Frame(), "ESCAPE"))
        assert.is_false(ns.Window.IsShown())
        session:flush()
        ns.Window.Show()
        checkWorks(session, ns)
        -- The failed calls are in the list, each once however often they fail (ADR-0117).
        session:flush()
        local problems = #ns.Store.Data().problems
        assert.is_true(problems > 1)
        for _ = 1, 5 do
            dui.fire("StyleChanged")
            ns.Window.Hide()
            ns.Window.Show()
            session:flush()
        end
        assert.are.equal(problems, #ns.Store.Data().problems)
        assert.are.equal(0, #session.world.timers)
    end)

    it("showing new errors never calls DaylightUI, so its own errors cannot loop", function()
        local session, _, dui = open(true)
        session.world.timerErrors = true
        local handler = session.env.geterrorhandler()
        -- DaylightUI hands some of its errors to the error handler itself.
        for name, fn in pairs(dui.API) do
            if type(fn) == "function" then
                dui.API[name] = function(...)
                    handler("Interface/AddOns/DaylightUI/Style.lua:1: broken " .. name)
                    return fn(...)
                end
            end
        end
        local before = dui.total()
        session.env.geterrorhandler()("Interface/AddOns/Foo/B.lua:1: another")
        session:flush(50)
        assert.are.equal(before, dui.total())
        assert.are.equal(0, #session.world.timers)
        -- A style change reports a bounded number and then stops.
        dui.fire("StyleChanged")
        local calls = dui.total()
        session:flush(50)
        assert.are.equal(calls, dui.total())
        assert.are.equal(0, #session.world.timers)
    end)

    it("errors DaylightUI reports while the window is built do not build it again", function()
        local session, ns, dui = open(true, function(s, d)
            local text = d.API.Text
            d.API.Text = function(...)
                s.env.geterrorhandler()("Interface/AddOns/DaylightUI/Style.lua:1: broken Text")
                return text(...)
            end
        end)
        assert.are.equal("daylight", (ns.Window.Look()))
        assert.are.equal(1, #dui.skins)
        assert.are.equal(0, #session.world.timers)
        assert.are.equal(2, #ns.Store.Data().problems)
    end)
end)

describe("Copy", function()
    it("selects all of the report, focuses the box and asks for the copy key, without Escape", function()
        for _, with in ipairs({ false, true }) do
            local session, ns = open(with)
            local edit = ns.Window.ReportBox()
            local hint
            session:script(ns.Window.Frame(), "OnMouseWheel", 0) -- nothing else focuses the box
            assert.is_false(edit:HasFocus())
            ns.Window.Copy()
            edit, hint = ns.Window.ReportBox()
            assert.is_true(edit:HasFocus())
            assert.is_true(edit._highlighted)
            assert.are.same({}, edit._highlight) -- no range: all of the text
            assert.are.equal("Press Ctrl+C to copy.", hint:GetText())
            assert.is_nil(string.find(hint:GetText(), "Escape", 1, true))
        end
    end)

    it("takes the box back from the Report link", function()
        local session = Harness.new()
        session:boot({ ADDON })
        session.env.geterrorhandler()("Interface/AddOns/Lustre/Core/Plugin.lua:3: boom")
        session:flush()
        local ns = session.ns[ADDON]
        ns.Window.Show()
        session:flush()
        assert.is_true(ns.Window.ReportButton():IsShown())
        ns.Window.Report()
        local edit = ns.Window.ReportBox()
        assert.matches("^https://", edit:GetText())
        ns.Window.Copy()
        assert.matches("^## Lustre: `boom`\n", edit:GetText())
        assert.is_true(edit:HasFocus())
        assert.are.same({}, edit._highlight)
    end)

    it("says Command+C on a Mac client", function()
        local _, ns = open(nil, function(s)
            s.world.mac = true
        end)
        ns.Window.Copy()
        local _, hint = ns.Window.ReportBox()
        assert.are.equal("Press Command+C to copy.", hint:GetText())
    end)
end)

describe("Escape", function()
    it("closes the dialog and then the window from the report box", function()
        local session, ns = open()
        ns.Window.Copy()
        local edit = ns.Window.ReportBox()
        session:script(edit, "OnEscapePressed")
        assert.is_false(edit:HasFocus())
        assert.is_true(ns.Window.IsShown())
        session:key(ns.Window.Frame(), "ESCAPE")
        assert.is_false(ns.Window.IsShown())
    end)

    it("closes the window from its own keyboard and lets every other key reach the game", function()
        for _, with in ipairs({ false, true }) do
            local session, ns = open(with)
            local frame = ns.Window.Frame()
            assert.is_true(frame._keyboard)
            assert.is_true(frame._propagate)
            assert.is_true(session:key(frame, "W"))
            assert.is_true(ns.Window.IsShown())
            -- Escape is kept from the game for that press, and the window closes.
            assert.is_false(session:key(frame, "ESCAPE"))
            assert.is_false(ns.Window.IsShown())
            assert.is_false(frame._keyboard)
            session:flush()
            assert.is_true(frame._propagate)
            assert.are.equal(0, #session.world.restrictedCalls)
            assert.are.equal(0, ns.Capture.internalErrors)
        end
    end)

    it("lets the game have Escape while a spell waits for a target", function()
        local session, ns = open()
        local frame = ns.Window.Frame()
        session.world.targeting = true
        assert.is_true(session:key(frame, "ESCAPE"))
        assert.is_true(ns.Window.IsShown())
    end)

    it("is off in combat and comes back a frame after it ends", function()
        local session, ns = open()
        local frame = ns.Window.Frame()
        session:setCombat(true)
        assert.is_false(frame._keyboard)
        assert.is_true(session:key(frame, "ESCAPE")) -- the game gets it
        assert.is_true(ns.Window.IsShown())
        -- Opening it again in combat leaves the keyboard off; the report box still closes it.
        ns.Window.Hide()
        ns.Window.Show()
        assert.is_false(frame._keyboard)
        session:setCombat(false)
        session:flush()
        assert.is_true(frame._keyboard)
        assert.is_false(session:key(frame, "ESCAPE"))
        assert.is_false(ns.Window.IsShown())
        assert.are.equal(0, #session.world.restrictedCalls)
    end)

    it("is off under an AddOn restriction but not for Chat", function()
        local session, ns = open()
        local frame = ns.Window.Frame()
        local kinds = session.env.Enum.AddOnRestrictionType
        session:setRestriction(kinds.Chat, true)
        session:flush()
        assert.is_true(frame._keyboard)
        session:setRestriction(kinds.Encounter, true)
        assert.is_false(frame._keyboard)
        session:setRestriction(kinds.Encounter, false)
        session:flush()
        assert.is_true(frame._keyboard)
        assert.are.equal(0, #session.world.restrictedCalls)
    end)
end)

describe("the clipboard", function()
    it("is never called from Lightning Bug's code", function()
        local dir = "addons/!LightningBug/"
        local toc = assert(io.open(dir .. "!LightningBug.toc", "r"))
        local files = {}
        for line in toc:lines() do
            if string.match(line, "%.lua%s*$") and not string.match(line, "^#") then
                -- The .toc uses backslashes (Libs\LibStub\LibStub.lua); io.open wants slashes.
                files[#files + 1] = (string.gsub(string.match(line, "^%s*(.-)%s*$"), "\\", "/"))
            end
        end
        toc:close()
        assert.is_true(#files >= 10)
        for _, name in ipairs(files) do
            local file = assert(io.open(dir .. name, "r"))
            local n = 0
            for line in file:lines() do
                n = n + 1
                local code = string.gsub(line, "%-%-.*$", "") -- comments may name it
                assert.is_nil(string.find(code, "CopyToClipboard", 1, true), name .. ":" .. n)
            end
            file:close()
        end
    end)
end)
