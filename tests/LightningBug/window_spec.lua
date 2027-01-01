-- The plain window's own close button (two gold lines, no texture file) and the copy hint. The
-- window in DaylightUI's look is in window_look_spec.lua; the notice and its two-click button in the
-- plain window are in blocked_spec.lua.

local ADDON = "!LightningBug"
local PAD = 12
local GOLD = { 1, 0.83, 0.35, 1 }

--- Checks Lightning Bug's own X: two gold lines of thickness 2, a click that hides the window,
--- and "Close" in GameTooltip with the hover fill while the mouse is over it.
local function checkOwnClose(session, ns)
    local close = ns.Window.CloseButton()
    assert.is_not_nil(close)
    assert.are.equal(24, close:GetWidth())
    assert.are.equal(24, close:GetHeight())
    assert.are.same({ "CENTER", close:GetParent(), "TOPRIGHT", -21, -20 }, { close:GetPoint(1) })
    local ends = { { 7, -7, 17, -17 }, { 17, -7, 7, -17 } }
    assert.are.equal(2, #close.lines)
    for i, line in ipairs(close.lines) do
        assert.are.equal(2, line:GetThickness())
        assert.are.same(GOLD, line._color)
        local sp, sr, sx, sy = line:GetStartPoint()
        local ep, er, ex, ey = line:GetEndPoint()
        assert.are.same({ "TOPLEFT", close, ends[i][1], ends[i][2] }, { sp, sr, sx, sy })
        assert.are.same({ "TOPLEFT", close, ends[i][3], ends[i][4] }, { ep, er, ex, ey })
    end
    local tooltip = session.env.GameTooltip
    assert.is_false(close.hover:IsShown())
    assert.are.same({ 1, 0.83, 0.35, 0.15 }, close.hover._color)
    session:script(close, "OnEnter")
    assert.is_true(close.hover:IsShown())
    assert.is_true(tooltip:IsShown())
    assert.are.equal(close, tooltip._owner)
    assert.are.same({ "Close" }, tooltip._lines)
    session:script(close, "OnLeave")
    assert.is_false(close.hover:IsShown())
    assert.is_false(tooltip:IsShown())
    assert.is_true(ns.Window.IsShown())
    session:script(close, "OnClick", "LeftButton")
    assert.is_false(ns.Window.IsShown())
end

describe("the plain window's close button", function()
    it("stands above the tiles, with About beside it", function()
        local session = Harness.new()
        session:boot({ ADDON })
        local ns = session.ns[ADDON]
        ns.Window.Show()
        session:flush()
        local tiles = ns.Window.Tiles()
        local point, to, relativePoint, x, y = tiles.frame:GetPoint(1)
        local _, host = ns.Window.Page("bugs")
        assert.are.equal(host, to:GetParent())
        assert.are.same({ "TOPLEFT", "TOPLEFT", PAD, 0 }, { point, relativePoint, x, y })
        -- The pages' tabs stand between them: the X and About are 24 high, their centre 20 below the edge.
        local _, tabs = ns.Window.Current()
        assert.is_true(select(5, tabs.bugs.button:GetPoint(1)) < -20 - 12)
        assert.is_true(select(5, host:GetPoint(1)) <= select(5, tabs.bugs.button:GetPoint(1)) - 24)
    end)
    it("is Lightning Bug's own X in the plain window", function()
        local session = Harness.new()
        session:boot({ ADDON })
        local ns = session.ns[ADDON]
        ns.Window.Show()
        session:flush()
        checkOwnClose(session, ns)
        assert.are.equal(0, ns.Capture.internalErrors)
    end)
end)

describe("Lightning Bug's copy hint", function()
    --- Opens the window (plain) with one stored error selected, sets up the client with
    --- `prepare(session)`, presses Copy, and returns the session, the report box and the hint.
    local function copy(prepare)
        local session = Harness.new()
        session:boot({ ADDON })
        local ns = session.ns[ADDON]
        session.env.geterrorhandler()("Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value")
        session:flush()
        if prepare then
            prepare(session)
        end
        ns.Window.Show()
        session:flush()
        ns.Window.Copy()
        local edit, hint = ns.Window.ReportBox()
        assert.are.equal(0, ns.Capture.internalErrors)
        return session, edit, hint
    end

    it("asks for Command+C on a Mac client", function()
        local _, edit, hint = copy(function(session)
            session.world.mac = true
        end)
        assert.is_true(edit:HasFocus())
        assert.is_true(edit._highlighted)
        assert.are.same({}, edit._highlight) -- HighlightText() with no range: all of it
        assert.are.equal("Press Command+C to copy.", hint:GetText())
    end)

    it("asks for Ctrl+C on any other client", function()
        local _, edit, hint = copy()
        assert.is_true(edit:HasFocus())
        assert.are.equal("Press Ctrl+C to copy.", hint:GetText())
    end)

    it("asks for Ctrl+C when the client has no IsMacClient", function()
        local _, _, hint = copy(function(session)
            session.env.IsMacClient = nil
        end)
        assert.are.equal("Press Ctrl+C to copy.", hint:GetText())
    end)

    it("Escape in the report box closes the dialog, takes the hint away, and then closes the window", function()
        local session, edit, hint = copy(function(s)
            s.world.mac = true
        end)
        local ns = session.ns[ADDON]
        session:script(edit, "OnEscapePressed")
        assert.is_false(edit:HasFocus())
        assert.are.equal("", hint:GetText())
        assert.is_true(ns.Window.IsShown())
        session:script((ns.Window.ReportBox()), "OnEscapePressed")
        assert.is_false(ns.Window.IsShown())
    end)
end)
