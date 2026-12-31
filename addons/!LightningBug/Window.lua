-- The error window (ADR-0096, ADR-0105). It is built the first time it opens, never at load.
--
-- Two looks. When DaylightUI is loaded and its API is new enough (1.18), the window wears
-- DaylightUI's look through its public API only (DaylightUI.API, its API.md): the shell, text,
-- buttons, close X, scroll pills, colors and accent. Otherwise, or when any DaylightUI call fails
-- while the window is built, it is plain WoW frames on its own dark background with a gold edge,
-- so it still opens when DaylightUI is the thing that broke. Window.styleError keeps the first
-- reason, and /lbug status says it (Window.StyleProblem).
--
-- DaylightUI is looked up when the window first opens and is not named in the .toc: OptionalDeps
-- would load it before Lightning Bug, and the errors of its own load would be missed. No plugin
-- name is needed (no API.For), so DaylightUI's Plugins page does not list Lightning Bug.
--
-- No loops: DaylightUI reports some of its own errors to the error handler, which is Lightning
-- Bug, and each new error refreshes this window. So a refresh that only shows errors never calls
-- DaylightUI. It is called while the window is built (once a session), when the style changes,
-- when the blocked notice comes or goes, and when the player hovers or scrolls.
--
-- Across the top: a row of tiles with the counts of the list (Tiles.lua). A click on Errors, Blocked or
-- Warnings shows only that kind, a second click shows all again. The filter only changes the list: Copy
-- takes the selected problem, "Clear all" clears all. A line under the list says how many the filter hides,
-- and how many of them are new. It is off again each time the window opens. When there is more to say (records
-- lost, another AddOn's error handler, a pause), a line under the tiles says it, and the window grows for it.
-- When Tiles.lua is missing or fails, that line and the details say in words what the tiles did.
--
-- Left: the problems, newest first (this session, or all). Right: the selected problem in plain
-- words (what it means), its facts as tiles, then the full report in a read-only
-- EditBox. "Copy" puts a copy of the selected problem in that box, in the format picked last (GitHub,
-- Discord or plain text: Formats.lua, ADR-0146), selects all of it, focuses the box and asks for
-- Command+C on a Mac client (IsMacClient) and Ctrl+C elsewhere. The row above the buttons picks a
-- format, which copies in it at once; "With locals" there puts the local variables in, for this
-- problem only. The report comes back when the copy keys were pressed or the box loses the focus.
-- AddOn code never calls CopyToClipboard: whether Forever lets tainted code use it is open
-- (research 27).
--
-- "Report" (ADR-0055), left of Copy, shows only when the selected problem is blamed on one of our
-- AddOns (Report.CanReport). It puts a prefilled GitHub bug-form link (Report.lua) in the
-- same read-only box, highlighted for the copy key; selecting a problem, "Full / short" or Copy
-- brings the report back. AddOn code cannot open a browser, so the player pastes the link.
--
-- While another AddOn blocks the error handler (Capture.mode "blocked", ADR-0022), a notice at the
-- top says so, and the window grows to make room. When the blocker is BugGrabber installed as its
-- own AddOn, the notice has a "Turn off BugGrabber and reload" button that takes two clicks: the
-- first asks to confirm, and the question goes away by itself after a few seconds.
--
-- "About" at the top swaps all of that for what Lightning Bug does (Overview.lua, ADR-0128), and
-- back. The window always opens on the errors.
--
-- Escape closes the window (ADR-0096), without UISpecialFrames (writing into Blizzard's table
-- taints). In the report box, Escape (OnEscapePressed) closes it: the box
-- has the keys while it has focus. Elsewhere the window takes keyboard input on its own frame and
-- lets every key but Escape go on to the game (SetPropagateKeyboardInput(true)); for Escape it
-- turns propagation off for that one press, closes, and turns it back on a frame later.
-- SetPropagateKeyboardInput does nothing during combat and AddOn restrictions (HasRestrictions),
-- so the keyboard is off then (turned off at PLAYER_REGEN_DISABLED and when a restriction starts,
-- before lockdown) and comes back a frame after both end; in combat, Escape in the report box, the
-- close button and /lbug still close it. Escape the game needs (a cast, a spell waiting for a
-- target, a popup, the game menu or settings) goes to the game.
local addonName, ns = ...

local Window = {}
ns.Window = Window

local WIDTH = 780
local LIST_WIDTH = 270
local ROWS, ROW_HEIGHT = 15, 24
local TEXT_GAP = 8 -- between the details' two texts, and below them
local REPORT_TOP = 104 -- the report box starts here, or lower when the texts above it need more
local REPORT_MIN = 100 -- the box never gets shorter than this
local PAD = 12
local CHIP_HEIGHT, CHIP_PAD, CHIP_GAP = 20, 10, 6 -- the row that picks a copy's format
local CHIPS_BOTTOM = PAD + 24 + 8 -- above the buttons
local REPORT_BOTTOM = CHIPS_BOTTOM + CHIP_HEIGHT + 8 -- the report box ends above that row
local COPIED_SECONDS = 0.3 -- after the copy keys, until the report comes back: the game copies first
local PLAIN_TOP = -PAD - 28 -- the tiles start here, below the title
local TILE_HEIGHT = 46 -- one row of tiles; with more rows, or taller ones, the window grows
local TILE_GAP = 8 -- below the tiles, and below the note
local ROOM = 414 -- for the list, the details and the buttons
local NOTICE_HEIGHT = 72 -- the notice and the gap below it
local FIX_LABEL = "Turn off BugGrabber and reload"
local FIX_WIDTH = 220
local CONFIRM_LABEL = "Click again to confirm"
local CONFIRM_SECONDS = 4
local BACKGROUND = { 0.06, 0.06, 0.07, 0.96 }
local GOLD = { 1, 0.83, 0.35 }

-- DaylightUI's look.
local API_MAJOR, API_MINOR = 1, 18 -- 1.18 added Light, PaintAccent, CardColors, Scroll and Rule
local HEADER_HEIGHT = 40
local STYLED_TOP = -(HEADER_HEIGHT + 8) -- below the header
local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8" -- a plain fill the accent can tint
local BUG_TEXTURE = "Interface\\AddOns\\" .. addonName .. "\\Media\\icon.png"
local BUG_SIZE, PLAIN_BUG_SIZE, BUG_GAP = 30, 22, 6 -- beside the title
local PICKED_ALPHA = 0.18
-- The Overview's texts: { API.Text's size, API.Colors()'s key, the plain size, the plain color }.
local OVERVIEW_TEXTS = {
    headline = { "title", "TITLE", 16, GOLD },
    line = { "body", "LABEL", 12, { 0.75, 0.73, 0.68 } },
    title = { "head", "VALUE", 13, { 1, 0.95, 0.85 } },
    text = { "body", "TEXT", 12, { 0.9, 0.88, 0.82 } },
    needs = { "small", "LABEL", 11, { 0.75, 0.73, 0.68 } },
}
local NOTICE_ALPHA = 0.18
local SCROLL_GAP = 4 -- the scroll pill sits in the 12 units beside a list
local WHEEL_ROWS, WHEEL_UNITS = 3, 40 -- one wheel notch in the list, and in the report
local TEXT_CONTRAST = 4.5 -- WCAG AA, for the report's text on its own background
local WHITE, BLACK = { 1, 1, 1 }, { 0, 0, 0 }
-- Font sizes by our three size names: the plain look's units, and API.Text's names.
local SIZES = { sm = 11, base = 12, lg = 13, xl = 18 }
local STYLED_SIZES = { sm = "small", base = "body", lg = "head", xl = "title" }
-- The plain window's tiles. In DaylightUI's look paint() makes these from its colors.
local PLAIN_TILES = {
    value = { 1, 0.95, 0.85 },
    quiet = { 0.5, 0.48, 0.44 },
    good = { 0.55, 0.85, 0.5 },
    warn = GOLD,
    bad = { 1, 0.45, 0.4 },
    edge = GOLD,
    fill = { 1, 1, 1, 0.04 },
    button = { 1, 1, 1, 0.09 },
}

local main -- holds all but the title, the close button and the Overview: hidden while that shows
local overview, overviewButton, drawOverview
local frame, closeButton, rows, meaning, info, scroll, edit, hint
local copyButton, reportButton, detailButton
local body -- the list and the details hang from it, below the notice when it shows
local notice, noticeText, fixButton
local confirming, confirmTimer
local tiles, facts -- the strips of Tiles.lua; nil when they could not be made, or failed
local note, hiddenLine -- under the tiles, and under the list
local filter = "session"
local onlyKind -- the only kind of problem the list shows (a key of Tiles.KINDS), or nil for all
local full = false
local offset = 0
local shown = {} -- the problems the list shows
local selected
local reportText = ""
local showingLink = false -- the box holds the Report link, not the report
local copyText -- what the box holds to be copied, while it does
local withLocals = false -- the player wants the locals in the copies of `selected`
local chipRow, formatChips, localsChip -- picks the copy's format
local codeColors = ns.Highlight.DARK -- the colors in the report; paint() fits them to the style
local tilesTop, listTop, baseHeight -- set by buildFrame(), for one row of tiles and no note
local layout
-- DaylightUI's look; nil when plain: { API, texts, accents, chips, stale, extra, colors, window } and the
-- parts the specs read (bug, title, version, listBar, reportBar, reportBack, noticeBack).
local look
local tooOld -- why a loaded DaylightUI was not used at all, in words
local keys -- the event frame that turns Escape off for combat and restrictions

local Store, Text, Capture

local function font(region, size, r, g, b)
    region:SetFont(STANDARD_TEXT_FONT, size or 12, "")
    region:SetTextColor(r or 0.9, g or 0.88, b or 0.82, 1)
end

local function texture(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(r, g, b, a)
    return t
end

-- ---------------------------------------------------------------------------------------------
-- Calls into DaylightUI
-- ---------------------------------------------------------------------------------------------

-- DaylightUI.API when it is there and new enough, else nil and, when DaylightUI is loaded, why not.
local function daylight()
    local ok, API, why = Capture.Try("reading DaylightUI's API", function()
        local DUI = _G.DaylightUI
        if type(DUI) ~= "table" then
            return nil
        end
        local api = DUI.API
        if type(api) ~= "table" then
            return nil, "it did not finish loading"
        end
        if api.major ~= API_MAJOR or type(api.minor) ~= "number" or api.minor < API_MINOR then
            return nil,
                string.format(
                    "its API is %s.%s and Lightning Bug needs %d.%d or a later %d.x",
                    tostring(api.major),
                    tostring(api.minor),
                    API_MAJOR,
                    API_MINOR,
                    API_MAJOR
                )
        end
        return api
    end)
    if not ok then
        return nil, "its API could not be read"
    end
    return API, why
end

-- Raises a failure that names the DaylightUI call. Every caller runs inside a pcall.
local function refuse(name, why)
    error({ call = "API." .. name, why = why }, 0)
end

-- Calls DaylightUI.API[name] and returns its first result; raises when it is missing or raises.
local function call(name, ...)
    local fn = look.API[name]
    if type(fn) ~= "function" then
        refuse(name, "it is missing")
    end
    local ok, result = pcall(fn, ...)
    if not ok then
        refuse(name, Capture.Readable(result) or "it raised an error")
    end
    return result
end

-- call() for one that must give back a table (a frame, a font string, a set of colors, a handle).
local function need(name, ...)
    local result = call(name, ...)
    if type(result) ~= "table" then
        refuse(name, "it returned nothing")
    end
    return result
end

-- Records a failure of DaylightUI's look as a problem, and keeps the first reason, so /lbug status
-- can say it. Each reason is recorded once (Capture.Fault), so it cannot loop with this window.
local function noteFailure(err)
    local name, why = "look", nil
    if not Capture.IsSecret(err) and type(err) == "table" and err.call then
        name, why = err.call, err.why
        err = name .. " failed: " .. why
    end
    Capture.Fault("DaylightUI's look", err)
    if not Window.styleError then
        Window.styleCall, Window.styleError = name, why or Capture.Readable(err) or "an error with no message"
    end
end

-- call() for after the window is built: a failure is noted and never raised. Returns whether it
-- worked; false in the plain look.
local function try(name, ...)
    if not look then
        return false
    end
    local ok, err = pcall(call, name, ...)
    if not ok then
        noteFailure(err)
    end
    return ok
end

-- ---------------------------------------------------------------------------------------------
-- Colors
-- ---------------------------------------------------------------------------------------------

-- One color of a set DaylightUI returned, as our own { r, g, b }.
local function pick(name, set, key)
    local c = set[key]
    if type(c) ~= "table" or type(c[1]) ~= "number" or type(c[2]) ~= "number" or type(c[3]) ~= "number" then
        refuse(name, "it has no " .. key .. " color")
    end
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

-- `color` when it reads on `back`, else white or black, whichever reads better: one of the two
-- always passes, so the report stays readable whatever colors a theme picks.
local function readableOn(color, back)
    if contrast(color, back) >= TEXT_CONTRAST then
        return color
    end
    return contrast(WHITE, back) >= contrast(BLACK, back) and WHITE or BLACK
end

-- The report's font: DaylightUI's, or the client's own when that file does not load (an EditBox
-- without a font raises errors).
local function setReportFont()
    local file = call("Font")
    if type(file) ~= "string" then
        refuse("Font", "it returned no font")
    end
    local ok, loaded = Capture.Try("the report's font", edit.SetFont, edit, file, SIZES.base, "")
    if not ok or loaded == false then
        edit:SetFont(STANDARD_TEXT_FONT, SIZES.base, "")
    end
end

-- Puts `reportText` in the box: in colors to read, plain while the box has the focus. A copy is
-- made only then, so no color code can get into it. The Report link and a copy are always plain.
local function showReport()
    if copyText then
        edit:SetText(copyText)
        return
    end
    local text = reportText
    if text ~= "" and not showingLink and not edit:HasFocus() then
        local ok, colored = Capture.Try("the report's colors", ns.Highlight.Report, text, codeColors)
        text = ok and colored or text
    end
    edit:SetText(text)
end

-- Paints everything we color ourselves in the player's style now. DaylightUI repaints its own
-- shell, fonts, buttons and scroll pills. Reads every color before it changes anything.
local function paint()
    local ink, cards = need("Colors"), need("CardColors")
    local colors = {}
    for _, key in ipairs({ "TITLE", "VALUE", "TEXT", "LABEL", "WARN", "BAD", "GOOD", "OFF" }) do
        colors[key] = pick("Colors", ink, key)
    end
    local card, window = pick("CardColors", cards, "card"), pick("CardColors", cards, "window")
    look.colors, look.window = colors, window
    for _, entry in ipairs(look.texts) do
        local c = colors[entry.key]
        entry.region:SetTextColor(c[1], c[2], c[3], 1)
    end
    for _, strip in ipairs({ tiles or false, facts or false }) do
        if strip then
            strip.Paint({
                value = colors.VALUE,
                quiet = colors.OFF,
                good = colors.GOOD,
                warn = colors.WARN,
                bad = colors.BAD,
                edge = colors.LABEL,
                fill = { card[1], card[2], card[3], 1 },
                button = { card[1], card[2], card[3], 1 },
            })
        end
    end
    local bad = colors.BAD
    look.noticeBack:SetVertexColor(bad[1], bad[2], bad[3], NOTICE_ALPHA)
    -- Solid, though the window may be see-through: the report must not depend on what is behind it.
    look.reportBack:SetVertexColor(card[1], card[2], card[3], 1)
    local text = readableOn(colors.TEXT, card)
    edit:SetTextColor(text[1], text[2], text[3], 1)
    local set = contrast(WHITE, card) >= contrast(BLACK, card) and ns.Highlight.DARK or ns.Highlight.LIGHT
    codeColors = {}
    for kind, color in pairs(set) do
        codeColors[kind] = readableOn(color, card)
    end
    setReportFont()
    showReport()
    for _, entry in ipairs(look.accents) do
        call("PaintAccent", entry.region, entry.alpha)
    end
    for _, chip in ipairs(look.chips) do
        chip.FitWidth() -- the font or the text scale may have changed
    end
end

-- Runs one call into Tiles.lua. When it fails the tiles go for good, the filter with them, and the texts take
-- over: the failure is a new problem, so the window is drawn again. Returns the call's result, or nil.
local function tiled(fn, ...)
    local ok, result = Capture.Try("the window's tiles", fn, ...)
    if ok then
        return result
    end
    for _, strip in ipairs({ tiles or false, facts or false }) do
        if strip then
            Capture.Try("the window's tiles", strip.frame.Hide, strip.frame)
        end
    end
    tiles, facts, onlyKind = nil, nil, nil
    return nil
end

-- Moves the report box below the text and the facts above it. DaylightUI's "Text scale" can make them
-- much taller, and the box is solid, so it would hide their last lines.
local function placeReport()
    local high = facts and facts.frame:IsShown() and tiled(facts.Layout, WIDTH - LIST_WIDTH - 3 * PAD)
    local texts = meaning:GetStringHeight() + TEXT_GAP + (high or info:GetStringHeight()) + TEXT_GAP
    local lowest = ROOM - REPORT_BOTTOM - REPORT_MIN
    local top = math.max(REPORT_TOP, math.min(math.ceil(texts), lowest))
    scroll:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + LIST_WIDTH + PAD, -top)
end

-- Paints again after a style change. After a failure the window keeps the colors it had, and the
-- next open tries once more.
local function repaint()
    local ok, err = pcall(paint)
    look.stale = not ok
    if not ok then
        noteFailure(err)
    end
end

-- Lays the Overview out. With very large texts it shrinks, so that its last line stays inside the window.
local function fitOverview()
    local high = drawOverview(WIDTH - 4 * PAD)
    overview:SetScale(math.min(1, (baseHeight - PAD) / (high - tilesTop)))
end

local function onStyleChanged()
    if not look then
        return -- the look failed after this was registered
    end
    if frame:IsShown() then
        repaint()
        layout() -- the tiles may need more room, or less
        if overview and overview:IsShown() then
            fitOverview()
        end
        placeReport() -- DaylightUI changes its texts' size before it says so
    else
        look.stale = true -- painted on the next open
    end
end

-- ---------------------------------------------------------------------------------------------
-- The two shells
-- ---------------------------------------------------------------------------------------------

-- A plain white fill to tint. paint() gives it its color.
local function whiteFill(parent, layer)
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(WHITE_TEXTURE)
    return t
end

-- A fill in the player's accent (their gradient when they picked one), painted by paint().
local function accentFill(parent, layer, alpha)
    local t = whiteFill(parent, layer)
    look.accents[#look.accents + 1] = { region = t, alpha = alpha }
    return t
end

-- API.Text in one of API.Colors()'s colors, painted by paint().
local function styledText(parent, size, key)
    local text = need("Text", parent, size)
    look.texts[#look.texts + 1] = { region = text, key = key }
    return text
end

-- The bug from the AddOn's icon, `size` high, for the left of a title.
local function titleBug(size)
    local bug = frame:CreateTexture(nil, "ARTWORK")
    bug:SetTexture(BUG_TEXTURE)
    bug:SetSize(size, size)
    return bug
end

-- DaylightUI's window shell and our header on it: the bug, the title, the small version and a rule.
local function styledShell()
    need("Skin", frame, { window = true })
    local bug = titleBug(BUG_SIZE)
    bug:SetPoint("LEFT", frame, "TOPLEFT", PAD, -(HEADER_HEIGHT / 2) - 1)
    local title = styledText(frame, "title", "TITLE")
    title:SetPoint("LEFT", bug, "RIGHT", BUG_GAP, 0)
    title:SetText("Lightning Bug")
    local version = styledText(frame, "small", "LABEL")
    version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
    version:SetText("v" .. tostring(ns.VERSION))
    local rule = need("Rule", frame)
    rule:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -HEADER_HEIGHT)
    rule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -HEADER_HEIGHT)
    look.bug, look.title, look.version = bug, title, version
end

-- The plain window: our own dark background with a gold edge, the bug and a gold title.
local function plainShell()
    texture(frame, "BACKGROUND", BACKGROUND[1], BACKGROUND[2], BACKGROUND[3], BACKGROUND[4]):SetAllPoints()
    local edges = {
        { "TOPLEFT", "TOPRIGHT", nil, 1 },
        { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 1 },
        { "TOPLEFT", "BOTTOMLEFT", 1, nil },
        { "TOPRIGHT", "BOTTOMRIGHT", 1, nil },
    }
    for _, e in ipairs(edges) do
        local t = texture(frame, "BORDER", GOLD[1], GOLD[2], GOLD[3], 0.35)
        t:SetPoint(e[1])
        t:SetPoint(e[2])
        if e[3] then
            t:SetWidth(e[3])
        else
            t:SetHeight(e[4])
        end
    end
    local title = frame:CreateFontString(nil, "OVERLAY")
    font(title, 15, GOLD[1], GOLD[2], GOLD[3])
    title:SetPoint("TOPLEFT", PAD + PLAIN_BUG_SIZE + BUG_GAP, -PAD)
    title:SetText("Lightning Bug")
    titleBug(PLAIN_BUG_SIZE):SetPoint("RIGHT", title, "LEFT", -BUG_GAP, 0)
end

-- A font string: DaylightUI's text in its `key` color, else a plain one in the `plain` color.
local function newText(parent, size, key, plain)
    if look then
        return styledText(parent, STYLED_SIZES[size], key)
    end
    local fs = parent:CreateFontString(nil, "OVERLAY")
    font(fs, SIZES[size], plain[1], plain[2], plain[3])
    return fs
end

-- ---------------------------------------------------------------------------------------------
-- Buttons
-- ---------------------------------------------------------------------------------------------

-- DaylightUI's button, or a plain one. kind: "main" for the window's main action, "danger" for the
-- ones that delete or turn things off (red words in DaylightUI's look).
local function makeButton(parent, label, onClick, kind, width)
    local button
    if look then
        button = need("Button", parent, label, 24)
        if type(button.text) ~= "table" then
            refuse("Button", "it has no text") -- setLabel and the red words need it
        end
        if kind == "main" then
            call("MainButton", button, true)
        elseif kind == "danger" then
            look.texts[#look.texts + 1] = { region = button.text, key = "BAD" }
        end
    else
        button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        button:SetText(label)
    end
    button:SetSize(width or 96, 24)
    button:SetScript("OnClick", function()
        onClick()
    end)
    return button
end

--- The plain window's close button: a gold X drawn with two lines, a hover fill and a tooltip. No
--- Blizzard template and no texture file, so nothing can fail to load.
local function makeOwnCloseButton(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(24, 24)
    local lines = {}
    local ends = { { 7, -7, 17, -17 }, { 17, -7, 7, -17 } }
    for i, e in ipairs(ends) do
        local line = button:CreateLine(nil, "ARTWORK")
        line:SetThickness(2)
        line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1) -- the title's gold
        line:SetStartPoint("TOPLEFT", button, e[1], e[2])
        line:SetEndPoint("TOPLEFT", button, e[3], e[4])
        lines[i] = line
    end
    local hover = texture(button, "BACKGROUND", GOLD[1], GOLD[2], GOLD[3], 0.15) -- the selected row's color
    hover:SetAllPoints()
    hover:Hide()
    -- Kept on our own frame for the specs.
    button.lines, button.hover = lines, hover
    button:SetScript("OnEnter", function(self)
        hover:Show()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Close")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        hover:Hide()
        GameTooltip:Hide()
    end)
    button:SetScript("OnClick", function()
        Window.Hide()
    end)
    return button
end

-- A small choice that fills when picked: DaylightUI's chip, or a plain one. Returns it with Set(on).
local function makeChip(parent, label, onClick)
    local chip
    if look then
        chip = need("Chip", parent, label)
        if type(chip.SetOn) ~= "function" or type(chip.FitWidth) ~= "function" then
            refuse("Chip", "it has no SetOn or FitWidth")
        end
        chip.FitWidth()
        look.chips[#look.chips + 1] = chip
    else
        chip = CreateFrame("Button", nil, parent)
        chip.text = newText(chip, "sm", "TEXT", { 0.9, 0.88, 0.82 })
        chip.text:SetPoint("CENTER")
        chip.text:SetText(label)
        chip:SetSize(chip.text:GetStringWidth() + 2 * CHIP_PAD, CHIP_HEIGHT)
        texture(chip, "BACKGROUND", 1, 1, 1, 0.06):SetAllPoints()
        chip.picked = texture(chip, "BORDER", GOLD[1], GOLD[2], GOLD[3], 0.3)
        chip.picked:SetAllPoints()
    end
    chip:SetScript("OnClick", function()
        onClick()
    end)
    local entry = { button = chip, on = nil }
    -- Only a change reaches DaylightUI, so a refresh that changes nothing never calls it.
    function entry.Set(on)
        if entry.on == on then
            return
        end
        entry.on = on
        if chip.picked then
            chip.picked:SetShown(on)
            return
        end
        local ok, err = pcall(chip.SetOn, on)
        if not ok then
            noteFailure({ call = "API.Chip", why = Capture.Readable(err) or "it raised an error" })
        end
    end
    return entry
end

local function setLabel(button, label)
    if look then
        button.text:SetText(label) -- a font string: DaylightUI's button has no SetText of its own
    else
        button:SetText(label)
    end
end

-- ---------------------------------------------------------------------------------------------
-- Scrolling
-- ---------------------------------------------------------------------------------------------

-- A wheel notch: DaylightUI's scroll pill glides there; without one, or when it fails, `direct`
-- scrolls at once.
local function wheel(bar, delta, direct)
    if bar then
        local ok, err = pcall(function()
            bar.Wheel(delta)
        end)
        if ok then
            return
        end
        noteFailure({ call = "API.Scroll", why = Capture.Readable(err) or "it raised an error" })
    end
    direct()
end

-- ---------------------------------------------------------------------------------------------
-- Escape
-- ---------------------------------------------------------------------------------------------

local function isSecret(value)
    return issecretvalue ~= nil and issecretvalue(value) == true
end

-- True in combat lockdown or while any AddOn restriction but Chat is on: SetPropagateKeyboardInput
-- does nothing then.
local function restricted()
    if InCombatLockdown() then
        return true
    end
    local active = C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive
    local kinds = Enum and Enum.AddOnRestrictionType
    if type(active) ~= "function" or type(kinds) ~= "table" then
        return false
    end
    for name, kind in pairs(kinds) do
        if name ~= "Chat" and active(kind) == true then
            return true
        end
    end
    return false
end

local function keyboardOff()
    if frame and frame:IsKeyboardEnabled() then
        frame:EnableKeyboard(false)
    end
end

-- The keyboard is on only while the window shows, nothing restricts it, and propagation has just
-- read back true.
local function updateKeys()
    if not frame then
        return
    end
    if not frame:IsShown() or restricted() then
        keyboardOff()
        return
    end
    frame:SetPropagateKeyboardInput(true)
    if frame:GetPropagateKeyboardInput() == true then
        frame:EnableKeyboard(true)
    else
        keyboardOff() -- the client refused; a later event tries again
    end
end

local function busy()
    for _, get in ipairs({ UnitCastingInfo, UnitChannelInfo }) do
        if type(get) == "function" then
            local name = get("player")
            if isSecret(name) or name ~= nil then
                return true
            end
        end
    end
    if type(SpellIsTargeting) == "function" then
        local on = SpellIsTargeting()
        if isSecret(on) or on == true then
            return true
        end
    end
    return false
end

local function popupShown()
    if type(StaticPopup_ForEachShownDialog) ~= "function" then
        return false
    end
    local any = false
    StaticPopup_ForEachShownDialog(function(dialog)
        local hide = dialog.hideOnEscape
        if isSecret(hide) or hide then
            any = true
        end
    end)
    return any
end

local function gameFrameShown()
    for _, name in ipairs({ "GameMenuFrame", "SettingsPanel" }) do
        local blizzard = _G[name]
        if type(blizzard) == "table" then
            local shownNow = blizzard:IsShown()
            if isSecret(shownNow) or shownNow == true then
                return true
            end
        end
    end
    return false
end

--- True when the game should get this Escape: a cast or channel, a spell waiting for a target, a
--- popup, the game menu or the settings. A check that raises an error counts as true and is recorded.
function Window.GameWantsEscape()
    for _, check in ipairs({ busy, popupShown, gameFrameShown }) do
        local ok, yes = ns.Capture.Try("closing on Escape", check)
        if not ok or yes then
            return true
        end
    end
    return false
end

local function onEscape(self)
    if restricted() then
        keyboardOff()
        return
    end
    if Window.GameWantsEscape() then
        return
    end
    self:SetPropagateKeyboardInput(false)
    if self:GetPropagateKeyboardInput() then
        keyboardOff() -- the client refused: the game gets the key and the window stays
        return
    end
    Window.Hide()
    C_Timer.After(0, function()
        if frame and not restricted() then
            frame:SetPropagateKeyboardInput(true)
        end
    end)
end

local function onKeyDown(self, key)
    if key ~= "ESCAPE" then
        return
    end
    if not Capture.Try("closing on Escape", onEscape, self) and not restricted() then
        self:SetPropagateKeyboardInput(true)
    end
end

local function onKeyEvent(_, event, kind, state)
    if event == "PLAYER_REGEN_DISABLED" then
        keyboardOff() -- lockdown starts after this event
    elseif event == "PLAYER_REGEN_ENABLED" then
        C_Timer.After(0, updateKeys)
    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
        local kinds, states = Enum and Enum.AddOnRestrictionType, Enum and Enum.AddOnRestrictionState
        if kinds and kind == kinds.Chat then
            return
        end
        if states and state == states.Inactive then
            -- Never inside this event: the restriction check reads false while it is dispatched.
            C_Timer.After(0, updateKeys)
        else
            keyboardOff()
        end
    end
end

local function attachKeys()
    frame:SetScript("OnKeyDown", function(self, key)
        onKeyDown(self, key)
    end)
    frame:HookScript("OnShow", updateKeys)
    frame:HookScript("OnHide", keyboardOff)
    keys = CreateFrame("Frame")
    keys:SetScript("OnEvent", onKeyEvent)
    keys:RegisterEvent("PLAYER_REGEN_DISABLED")
    keys:RegisterEvent("PLAYER_REGEN_ENABLED")
    if C_RestrictedActions then
        -- A question: the client raises an error for an event it does not have.
        pcall(keys.RegisterEvent, keys, "ADDON_RESTRICTION_STATE_CHANGED")
    end
end

-- ---------------------------------------------------------------------------------------------
-- The list and the details
-- ---------------------------------------------------------------------------------------------

local function reportInfo(problem)
    local version = problem.addon and ns.Report.Version(problem.addon)
    return {
        game = ns.Client.Summary() .. ", Lightning Bug " .. ns.VERSION,
        version = version ~= "unknown" and version or nil,
        -- Every name to replace with <me>: this character and realm, and the account's other
        -- characters (Report.Names).
        names = ns.Report.Names(),
    }
end

-- The row that picks the copy's format, as the settings and the selected problem have it. "With
-- locals" shows only when there are some and the format takes them.
local function drawChips()
    local format = ns.Formats.Key(Store.Get("format"))
    for key, chip in pairs(formatChips) do
        chip.Set(key == format)
    end
    localsChip.Set(withLocals)
    localsChip.button:SetShown(selected ~= nil and selected.locals ~= nil and format ~= "discord")
    chipRow:SetShown(selected ~= nil)
end

-- Ends a copy: the box shows the report again, in color once it has lost the focus.
local function endCopy()
    copyText = nil
    if edit:HasFocus() then
        edit:ClearFocus() -- OnEditFocusLost shows the report
    else
        showReport()
    end
end

-- What the tiles have no room for, or "". Without the tiles, their counts too.
local function noteText()
    local stats = Store.Stats()
    local parts = {}
    if not tiles then
        parts[1] = string.format("Session %d: %d errors, %d new kinds", stats.id, stats.errors, stats.newProblems)
        if Capture.mode == "blocked" then
            parts[2] = "|cffff6060not catching Lua errors|r"
        end
    end
    if stats.dropped > 0 then
        parts[#parts + 1] = string.format("%d not kept (too many new kinds this session)", stats.dropped)
    end
    if Capture.dropped > 0 then
        parts[#parts + 1] = string.format("%d lost in a flood", Capture.dropped)
    end
    -- "displaced" and "chained" (ADR-0038): plain text, no warning colour. The notice says it when blocked.
    local _, short = ns.Replace.Slot()
    if short then
        parts[#parts + 1] = short
    end
    if Capture.maybePaused then
        parts[#parts + 1] = "|cffff6060the game may have paused error reporting: /reload|r"
    end
    return table.concat(parts, "  ·  ")
end

-- The line under the list, while a filter hides problems: `hidden` is the list of them.
local function drawHidden(hidden)
    local new = 0
    for _, problem in ipairs(hidden) do
        if Store.IsUnread(problem) then
            new = new + 1
        end
    end
    local text = ""
    if #hidden > 0 then
        -- The new ones before the rest: the largest texts are cut at the end.
        text = string.format("%d hidden%s by the filter", #hidden, new > 0 and " (" .. new .. " new)" or "")
    end
    hiddenLine:SetText(text)
end

-- The details of an empty list: why it is empty, and the way out of a filter.
local function drawEmpty()
    local when = filter == "session" and " this session." or "."
    if not onlyKind then
        meaning:SetText("No problems" .. when)
        info:SetText("")
        return
    end
    meaning:SetText("No " .. ns.Tiles.NOUNS[onlyKind] .. when)
    local lines = { ns.Tiles.Unrecorded(onlyKind) }
    lines[#lines + 1] = "Click the lit tile again to show every kind."
    info:SetText(table.concat(lines, "\n"))
end

-- The facts of a problem as text, for when its tiles are gone.
local function factsText(problem)
    local place, line = Text.Place(problem.message, problem.stack)
    local who = problem.addon and (problem.addon .. (problem.sure and "" or " (likely)")) or "unknown"
    return Text.Display(
        string.format(
            "AddOn: %s\nWhere: %s\nSeen %d times (%d this session). First %s, last %s.%s",
            who,
            place and (place .. ", line " .. tostring(line)) or "unknown",
            problem.count or 1,
            problem.session == Store.Session() and problem.sessionCount or 0,
            Text.Date(problem.first),
            Text.Date(problem.last),
            problem.source == "blizzard" and ("\n" .. Text.FROM_BLIZZARD) or ""
        )
    )
end

local function drawFacts(problem)
    if facts then
        tiled(function()
            facts.Set(ns.Tiles.Facts(problem))
            facts.frame:Show()
        end)
    end
    info:SetText(facts and "" or factsText(problem))
end

--- "Full / short" sits left of Report when Report shows, else left of Copy; the copy hint stops
--- short of it, wrapping if it must.
local function placeDetail()
    if not detailButton then
        return
    end
    detailButton:ClearAllPoints()
    if reportButton:IsShown() then
        detailButton:SetPoint("RIGHT", reportButton, "LEFT", -8, 0)
    else
        detailButton:SetPoint("RIGHT", copyButton, "LEFT", -8, 0)
    end
    hint:ClearAllPoints()
    hint:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD + LIST_WIDTH + PAD, PAD + 6)
    hint:SetPoint("RIGHT", detailButton, "LEFT", -8, 0)
end

local function selectProblem(problem)
    if problem ~= selected then
        withLocals = false
        hint:SetText("") -- it was about the other problem's copy
        if copyText then
            endCopy()
        end
    end
    selected = problem
    showingLink = false
    drawChips()
    if reportButton then
        reportButton:SetShown(ns.Report.CanReport(problem))
        placeDetail()
    end
    if not problem then
        if facts then
            facts.frame:Hide()
        end
        drawEmpty()
        placeReport()
        reportText = ""
        showReport()
        return
    end
    meaning:SetText(Text.Display(Text.Meaning(problem.message) or "No plain-words explanation for this one yet."))
    drawFacts(problem)
    placeReport()
    reportText = Text.Display(Text.Report(problem, full, reportInfo(problem)))
    if copyText then
        return -- a new error redrew the window: what the player is about to copy stays, and stays selected
    end
    showReport()
    edit:SetCursorPosition(0)
    scroll:SetVerticalScroll(0)
end

local function drawList()
    for i = 1, ROWS do
        local row = rows[i]
        local problem = shown[offset + i]
        row.problem = problem
        if problem then
            local mark = Store.IsUnread(problem) and "|cffffd35a•|r " or "  "
            local who = problem.addon or "?"
            row.label:SetText(
                mark .. Text.Display(string.format("%dx %s: %s", problem.count or 1, who, Text.Words(problem.message)))
            )
            row.selectedBg:SetShown(problem == selected)
            row:Show()
        else
            row:Hide()
        end
    end
end

local function setOffset(value)
    value = math.max(0, math.min(value, math.max(0, #shown - ROWS)))
    if value ~= offset then
        offset = value
        drawList()
    end
end

-- The window in parts (Lua 5.1 allows a function 60 upvalues). Each part raises when a DaylightUI
-- call fails; see build().

local function buildFrame()
    frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    tilesTop = look and STYLED_TOP or PLAIN_TOP
    listTop = tilesTop - TILE_HEIGHT - TILE_GAP
    baseHeight = ROOM - listTop
    frame:SetSize(WIDTH, baseHeight)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)

    main = CreateFrame("Frame", nil, frame)
    main:SetAllPoints()

    if look then
        styledShell()
        closeButton = need("Close", frame, function()
            Window.Hide()
        end)
        closeButton:SetPoint("CENTER", frame, "TOPRIGHT", -21, -(HEADER_HEIGHT / 2) - 1)
    else
        plainShell()
        closeButton = makeOwnCloseButton(frame)
        closeButton:SetPoint("CENTER", frame, "TOPRIGHT", -21, -20) -- its centre on the title line
    end
end

local function buildNotice()
    -- The notice for blocked mode (ADR-0022). layout() shows it, places it and moves the body down.
    notice = CreateFrame("Frame", nil, main)
    notice:SetHeight(NOTICE_HEIGHT - 8)
    if look then
        look.noticeBack = whiteFill(notice, "BACKGROUND")
        look.noticeBack:SetAllPoints()
    else
        texture(notice, "BACKGROUND", 0.55, 0.1, 0.08, 0.35):SetAllPoints()
    end
    noticeText = newText(notice, "base", "TEXT", { 1, 0.85, 0.8 })
    noticeText:SetJustifyH("LEFT")
    noticeText:SetJustifyV("TOP")
    fixButton = makeButton(notice, FIX_LABEL, Window.Fix, "danger", FIX_WIDTH)
    fixButton:SetPoint("RIGHT", notice, "RIGHT", -8, 0)
    notice:Hide()
end

-- The faint light under the mouse for a row or a tile. Returns it and light(on).
local function makeHover(owner)
    local hover = texture(owner, "BORDER", 1, 1, 1, 0.06)
    hover:SetAllPoints()
    hover:Hide()
    if look then
        call("Light", hover, false, true)
    end
    return hover,
        function(on)
            if not try("Light", hover, on) then
                hover:SetShown(on)
            end
        end
end

-- The tiles, and the note under them. DaylightUI's failures go on to build(), which then makes the plain
-- window. Any other failure leaves the window without tiles.
local function buildTiles()
    note = newText(main, "sm", "LABEL", { 0.6, 0.58, 0.52 })
    note:SetWidth(WIDTH - 2 * PAD - 4)
    note:SetJustifyH("LEFT")
    if not ns.Tiles then
        return
    end
    local kit = {
        text = function(parent, size, key)
            return newText(parent, size, key, key == "LABEL" and { 0.75, 0.73, 0.68 } or PLAIN_TILES.value)
        end,
        accent = function(tile, layer, alpha)
            if look then
                return accentFill(tile, layer, alpha)
            end
            return texture(tile, layer, GOLD[1], GOLD[2], GOLD[3], alpha)
        end,
        hover = makeHover,
    }
    local top, below
    local ok, err = pcall(function()
        top = ns.Tiles.Make(main, kit, ns.Tiles.TOP, Window.Filter)
        below = ns.Tiles.Make(main, kit, ns.Tiles.PROBLEM)
        if not look then -- else paint() does it
            top.Paint(PLAIN_TILES)
            below.Paint(PLAIN_TILES)
        end
    end)
    if ok then
        tiles, facts = top, below
        tiles.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, tilesTop)
        facts.frame:SetPoint("TOPLEFT", meaning, "BOTTOMLEFT", 0, -TEXT_GAP)
        return
    end
    if look and not Capture.IsSecret(err) and type(err) == "table" and err.call then
        error(err, 0)
    end
    Capture.Fault("the window's tiles", err)
    if top then
        top.frame:Hide()
    end
end

local function buildList()
    -- The list and the details hang from body.
    body = CreateFrame("Frame", nil, main)
    body:SetSize(1, 1)
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, listTop)

    -- The list.
    rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, main)
        row:SetSize(LIST_WIDTH, ROW_HEIGHT)
        row:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, -(i - 1) * ROW_HEIGHT)
        if look then
            row.selectedBg = accentFill(row, "BACKGROUND", PICKED_ALPHA)
            local light
            row.hover, light = makeHover(row)
            row:SetScript("OnEnter", function()
                light(true)
            end)
            row:SetScript("OnLeave", function()
                light(false)
            end)
        else
            row.selectedBg = texture(row, "BACKGROUND", GOLD[1], GOLD[2], GOLD[3], 0.15)
        end
        row.selectedBg:SetAllPoints()
        row.label = newText(row, "base", "TEXT", { 0.9, 0.88, 0.82 })
        row.label:SetPoint("LEFT", 4, 0)
        row.label:SetPoint("RIGHT", -4, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            selectProblem(self.problem)
            drawList()
        end)
        rows[i] = row
    end
    hiddenLine = newText(main, "sm", "WARN", GOLD)
    hiddenLine:SetPoint("TOPLEFT", body, "TOPLEFT", PAD + 4, -ROWS * ROW_HEIGHT - 2)
    hiddenLine:SetWidth(LIST_WIDTH - 4)
    hiddenLine:SetJustifyH("LEFT")
    hiddenLine:SetWordWrap(false)
    if look then
        -- The list reuses its rows instead of scrolling a frame, so the pill counts in rows.
        local area = CreateFrame("Frame", nil, main)
        area:SetPoint("TOPLEFT", body, "TOPLEFT", PAD, 0)
        area:SetSize(LIST_WIDTH, ROWS * ROW_HEIGHT)
        look.listBar = need("Scroll", area, {
            x = SCROLL_GAP,
            step = WHEEL_ROWS,
            wheel = false,
            read = function()
                return offset, math.max(0, #shown - ROWS), ROWS
            end,
            write = function(value)
                setOffset(math.floor(value + 0.5))
            end,
        })
    end
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        if not main:IsShown() then
            return -- the Overview stands before the list
        end
        wheel(look and look.listBar, delta, function()
            setOffset(offset - delta * WHEEL_ROWS)
        end)
    end)
end

local function buildDetails()
    local left = PAD + LIST_WIDTH + PAD
    meaning = newText(main, "lg", "VALUE", { 1, 0.95, 0.85 })
    meaning:SetPoint("TOPLEFT", body, "TOPLEFT", left, 0)
    meaning:SetWidth(WIDTH - left - PAD)
    meaning:SetJustifyH("LEFT")

    info = newText(main, "base", "LABEL", { 0.75, 0.73, 0.68 })
    info:SetPoint("TOPLEFT", meaning, "BOTTOMLEFT", 0, -TEXT_GAP)
    info:SetWidth(WIDTH - left - PAD)
    info:SetJustifyH("LEFT")

    -- The report box.
    scroll = CreateFrame("ScrollFrame", nil, main)
    scroll:SetPoint("TOPLEFT", body, "TOPLEFT", left, -REPORT_TOP) -- placeReport() moves it down
    scroll:SetPoint("BOTTOMRIGHT", -PAD, REPORT_BOTTOM)
    if look then
        look.reportBack = whiteFill(scroll, "BACKGROUND")
        look.reportBack:SetAllPoints()
    else
        texture(scroll, "BACKGROUND", 0, 0, 0, 0.35):SetAllPoints()
    end
    edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFont(STANDARD_TEXT_FONT, 11, "")
    edit:SetTextColor(0.88, 0.86, 0.8, 1)
    edit:SetWidth(WIDTH - left - PAD - 8)
    edit:SetTextInsets(6, 6, 6, 6)
    -- The box has the keys while it has focus, so Escape there closes the window itself.
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        Window.Hide()
    end)
    edit:SetScript("OnEditFocusGained", showReport)
    edit:SetScript("OnEditFocusLost", function()
        hint:SetText("") -- a click elsewhere ends the copy; the hint would be stale
        copyText = nil
        showReport()
    end)
    edit:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            self:SetText(copyText or reportText) -- read-only
            if copyText then
                self:HighlightText() -- the stray key took the selection away
            end
        end
    end)
    edit:SetScript("OnKeyDown", function(_, key)
        if key == "C" and copyText and Window.CopyKeyDown() then
            local copied = copyText
            C_Timer.After(COPIED_SECONDS, function()
                if copyText == copied then
                    endCopy()
                    hint:SetText(Window.PasteHint())
                end
            end)
        end
    end)
    scroll:SetScrollChild(edit)
    if look then
        look.reportBar = need("Scroll", scroll, { x = SCROLL_GAP, step = WHEEL_UNITS, wheel = false })
    end
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        wheel(look and look.reportBar, delta, function()
            local value = self:GetVerticalScroll() - delta * WHEEL_UNITS
            self:SetVerticalScroll(math.max(0, math.min(value, self:GetVerticalScrollRange())))
        end)
    end)

    hint = newText(main, "sm", "WARN", GOLD)
    hint:SetPoint("BOTTOMLEFT", left, PAD + 6)
    hint:SetJustifyH("LEFT")
end

local function buildChips()
    chipRow = CreateFrame("Frame", nil, main)
    chipRow:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD + LIST_WIDTH + PAD, CHIPS_BOTTOM)
    chipRow:SetPoint("RIGHT", frame, "RIGHT", -PAD, 0)
    chipRow:SetHeight(CHIP_HEIGHT)
    local label = newText(chipRow, "sm", "LABEL", { 0.75, 0.73, 0.68 })
    label:SetPoint("LEFT")
    label:SetText("Copy as")
    local last = label
    local function place(chip)
        chip.button:SetPoint("LEFT", last, "RIGHT", CHIP_GAP, 0)
        last = chip.button
        return chip
    end
    formatChips = {}
    for _, format in ipairs(ns.Formats.LIST) do
        formatChips[format.key] = place(makeChip(chipRow, format.label, function()
            Window.CopyAs(format.key)
        end))
    end
    localsChip = place(makeChip(chipRow, "With locals", function()
        withLocals = not withLocals
        Window.Copy()
    end))
end

local function buildButtons()
    copyButton = makeButton(main, "Copy", Window.Copy, "main")
    copyButton:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    reportButton = makeButton(main, "Report", Window.Report)
    reportButton:SetPoint("RIGHT", copyButton, "LEFT", -8, 0)
    reportButton:Hide()
    detailButton = makeButton(main, "Full / short", function()
        full = not full
        if copyText then
            endCopy()
        end
        selectProblem(selected)
    end)
    placeDetail()
    local which = makeButton(main, "Session / all", function()
        filter = filter == "session" and "all" or "session"
        offset = 0
        Window.Refresh()
    end)
    which:SetPoint("BOTTOMLEFT", PAD, PAD)
    local clear = makeButton(main, "Clear all", function()
        Store.Clear()
        Window.Refresh()
        ns.Button.Update(0)
    end, "danger")
    clear:SetPoint("LEFT", which, "RIGHT", 8, 0)
end

-- The player has the list before them. While a filter hides some of it, all stay unread: the line under the
-- list counts the new ones among them.
local function markRead()
    if not onlyKind then
        Store.MarkRead()
    end
    ns.Button.Update(0)
end

-- What Lightning Bug does, with our mascot, in the place of the errors.
local function buildOverview()
    overview = CreateFrame("Frame", nil, frame)
    overview:SetPoint("TOPLEFT", frame, "TOPLEFT", 2 * PAD, tilesTop)
    overview:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2 * PAD, PAD)
    overview:Hide()
    drawOverview = ns.Overview.Make(overview, function(parent, kind)
        local size, key, points, plain = unpack(OVERVIEW_TEXTS[kind])
        if look then
            return styledText(parent, size, key)
        end
        local text = parent:CreateFontString(nil, "OVERLAY")
        font(text, points, plain[1], plain[2], plain[3])
        return text
    end)
    overviewButton = makeButton(frame, "About", function()
        Window.ShowOverview(not overview:IsShown())
        if main:IsShown() then
            Window.Refresh() -- its texts are measured again, now that they show
            markRead()
        end
    end)
    overviewButton:SetPoint("RIGHT", closeButton, "LEFT", -8, 0)
end

-- Builds the whole window. With `API` it is in DaylightUI's look and raises when a call fails;
-- create() then hides what was built and builds the plain one.
local function build(API)
    tiles, facts, onlyKind = nil, nil, nil
    look = API and { API = API, texts = {}, accents = {}, chips = {}, extra = 0 } or nil
    buildFrame()
    buildNotice()
    buildList()
    buildDetails()
    buildTiles()
    buildChips()
    buildButtons()
    if ns.Overview then
        buildOverview()
    end
    if look then
        paint()
        need("On", "StyleChanged", onStyleChanged, "Lightning Bug")
    end
end

-- Builds the window once a session, whatever happens: a failed DaylightUI look is not tried again.
local function create()
    Store, Text, Capture = ns.Store, ns.Text, ns.Capture
    local API
    API, tooOld = daylight()
    if API then
        local ok, err = pcall(build, API)
        if not ok then
            noteFailure(err)
            look = nil
            if frame then
                -- Half built: hidden, and no longer referenced.
                Capture.Try("hiding a half-built window", frame.Hide, frame)
                frame = nil
            end
        end
    end
    if not frame then
        build(nil)
    end
    attachKeys()
end

local function resetConfirm()
    confirming = false
    if confirmTimer then
        confirmTimer:Cancel()
        confirmTimer = nil
    end
    if fixButton then
        setLabel(fixButton, FIX_LABEL)
    end
end

--- Places the tiles, the note and the notice (when another AddOn blocks the error handler), and makes room
--- for what stands above the list.
function layout()
    local problem, advice = ns.Replace.Explain()
    local blocked = problem ~= nil
    local above = tiles and tiled(tiles.Layout, WIDTH - 2 * PAD) or 0
    local words = noteText()
    note:SetText(words)
    if words ~= "" then
        local top = above > 0 and above + TILE_GAP or 0
        note:ClearAllPoints()
        note:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + 4, tilesTop - top)
        above = top + math.ceil(note:GetStringHeight())
    end
    above = math.max(TILE_HEIGHT, above) - TILE_HEIGHT
    notice:ClearAllPoints()
    notice:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, listTop - above)
    notice:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, listTop - above)
    local extra = above + (blocked and NOTICE_HEIGHT or 0)
    frame:SetHeight(baseHeight + extra)
    if look and look.extra ~= extra then
        look.extra = extra
        try("Skin", frame, { window = true }) -- DaylightUI asks for this after a resize
    end
    body:ClearAllPoints()
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, listTop - extra)
    notice:SetShown(blocked)
    local canFix = blocked and ns.Replace.CanFix()
    fixButton:SetShown(canFix)
    if not canFix then
        resetConfirm()
    end
    if blocked then
        noticeText:ClearAllPoints()
        noticeText:SetPoint("TOPLEFT", notice, "TOPLEFT", 8, -6)
        noticeText:SetPoint("BOTTOMRIGHT", notice, "BOTTOMRIGHT", canFix and -(FIX_WIDTH + 16) or -8, 6)
        noticeText:SetText(problem .. " " .. advice)
    end
end

--- The notice's button. The first click asks to confirm; a second click within a few seconds
--- turns BugGrabber off for every character and reloads (Replace.Run).
function Window.Fix()
    if not ns.Replace.CanFix() then
        resetConfirm()
        return
    end
    if not confirming then
        confirming = true
        setLabel(fixButton, CONFIRM_LABEL)
        confirmTimer = C_Timer.NewTimer(CONFIRM_SECONDS, resetConfirm)
        return
    end
    resetConfirm()
    local ok, why = ns.Replace.Run()
    if not ok and ns.Say then
        ns.Say(why)
    end
end

--- Redraws the window from the store, if it is open.
function Window.Refresh()
    if not frame or not frame:IsShown() then
        return
    end
    local problems = Store.Problems(filter)
    if tiles then
        tiled(function()
            tiles.Set(ns.Tiles.Summary(problems, filter, onlyKind))
        end)
    end
    layout()
    shown = onlyKind and ns.Tiles.Only(problems, onlyKind) or problems
    local hidden = {}
    if onlyKind then
        for _, problem in ipairs(problems) do
            if ns.Tiles.Kind(problem) ~= onlyKind then
                hidden[#hidden + 1] = problem
            end
        end
    end
    drawHidden(hidden)
    offset = math.min(offset, math.max(0, #shown - ROWS))
    local keep
    for _, problem in ipairs(shown) do
        if problem == selected then
            keep = problem
        end
    end
    -- A new error must not take away the Report link the player is about to copy.
    if not (keep and showingLink and edit:HasFocus()) then
        selectProblem(keep or shown[1])
    end
    drawList()
end

--- Shows only one kind of problem (a key of Tiles.KINDS); the same kind again shows all.
function Window.Filter(which)
    if not tiles then
        return
    end
    onlyKind = onlyKind ~= which and which or nil
    offset = 0
    Window.Refresh()
end

--- Swaps the errors for the Overview (on), or back.
function Window.ShowOverview(on)
    if not frame or not overview then
        return
    end
    if on then
        edit:ClearFocus()
        fitOverview()
    end
    overview:SetShown(on)
    main:SetShown(not on)
    setLabel(overviewButton, on and "Errors" or "About")
end

--- onOverview: show what Lightning Bug does instead of the errors, which then stay unread.
function Window.Show(onOverview)
    if not frame then
        create()
    end
    local _, changed = Capture.Check()
    if changed and ns.Announce then
        ns.Announce()
    end
    Window.ShowOverview(onOverview == true)
    if not frame:IsShown() then
        onlyKind = nil -- a filter from before must not hide what is new
    end
    frame:Show()
    if look and look.stale then
        repaint()
    end
    hint:SetText("")
    Window.Refresh()
    if main:IsShown() then
        markRead()
    end
end

function Window.Hide()
    if frame then
        if copyText then
            endCopy()
        end
        frame:Hide()
        resetConfirm()
    end
end

function Window.Toggle()
    if frame and frame:IsShown() then
        Window.Hide()
    else
        Window.Show()
    end
end

--- The copy hint for this client: Command+C on a Mac, Ctrl+C elsewhere (and when IsMacClient is
--- missing).
function Window.CopyHint()
    local isMac = type(IsMacClient) == "function" and IsMacClient()
    return isMac and "Press Command+C to copy." or "Press Ctrl+C to copy."
end

--- What to do after the copy keys: the report is back in the box, so the hint says what comes next.
function Window.PasteHint()
    local isMac = type(IsMacClient) == "function" and IsMacClient()
    return isMac and "Now paste it with Command+V." or "Now paste it with Ctrl+V."
end

--- Whether the key of a copy is held: Ctrl, or Command on a Mac.
function Window.CopyKeyDown()
    for _, held in ipairs({ IsControlKeyDown or false, IsMetaKeyDown or false }) do
        if type(held) == "function" and held() then
            return true
        end
    end
    return false
end

--- Puts a copy of the selected problem in the box, in the format picked last, selects all of it and
--- focuses the box for the client's copy key.
function Window.Copy()
    if not frame or not selected then
        return
    end
    if showingLink then
        selectProblem(selected) -- its texts again, over the link's
    end
    local opts = reportInfo(selected)
    opts.full, opts.locals = full, withLocals
    copyText = Text.Display(ns.Formats.Make(Store.Get("format"), selected, opts))
    drawChips()
    showReport()
    edit:SetCursorPosition(0)
    scroll:SetVerticalScroll(0)
    edit:SetFocus()
    edit:HighlightText()
    hint:SetText(Window.CopyHint())
end

--- Picks the format of a copy (a key of Formats.LIST), remembers it, and copies in it.
function Window.CopyAs(format)
    Store.Set("format", ns.Formats.Key(format))
    Window.Copy()
end

--- Puts the selected problem's Report link (ADR-0055) in the copy box, highlighted for the copy
--- key. Only for problems blamed on one of our AddOns.
function Window.Report()
    if not frame or not selected or not ns.Report.CanReport(selected) then
        return
    end
    local url = ns.Report.Url(selected, ns.Report.Names())
    if not url then
        return
    end
    copyText = nil
    reportText = url
    showingLink = true
    edit:SetText(url)
    edit:SetCursorPosition(0)
    scroll:SetVerticalScroll(0)
    meaning:SetText(ns.Report.HEADING)
    if facts then
        facts.frame:Hide()
    end
    info:SetText(ns.Report.ClientHint())
    placeReport()
    edit:SetFocus()
    edit:HighlightText()
    hint:SetText(Window.CopyHint())
end

function Window.IsShown()
    return frame ~= nil and frame:IsShown()
end

--- "daylight" when the window has DaylightUI's look, "plain" otherwise; nil until it first opens.
--- The second value is the look's parts (see `look` above) for the specs.
function Window.Look()
    if not frame then
        return nil
    end
    return look and "daylight" or "plain", look
end

--- The /lbug status line about DaylightUI's look, or nil when there is nothing to say.
function Window.StyleProblem()
    if Window.styleError then
        local what = string.format("DaylightUI's %s failed: %s", Window.styleCall, Window.styleError)
        if look then
            return "the window works, but one of its DaylightUI calls did not. " .. what
        end
        return "the window uses its plain look because " .. what
    end
    if tooOld then
        return "the window uses its plain look because DaylightUI can't be used: " .. tooOld .. "."
    end
    return nil
end

--- The window frame, for the specs. Nil until the window first opens.
function Window.Frame()
    return frame
end

--- The notice, its text and its fix button, for the specs. Nil until the window first opens.
function Window.Notice()
    return notice, noticeText, fixButton
end

--- The note under the tiles and the line under the list, for the specs. Nil until the window first opens.
function Window.Note()
    return note, hiddenLine
end

--- The two strips of tiles, for the specs. Nil until the window first opens, and when they failed.
function Window.Tiles()
    return tiles, facts
end

--- The text above the report box and the one that stands in for its tiles, for the specs.
function Window.Details()
    return meaning, info
end

--- The list's rows, for the specs. Nil until the window first opens.
function Window.Rows()
    return rows
end

--- The Overview, its button and the frame with everything it stands in for, for the specs.
function Window.OverviewParts()
    return overview, overviewButton, main
end

--- The report EditBox and the copy hint under it, for the specs. Nil until the window first opens.
function Window.ReportBox()
    return edit, hint
end

--- The chips that pick a copy's format by key, the "With locals" one and their row, for the specs. Each
--- has `button` and `on`. Nil until the window first opens.
function Window.Chips()
    return formatChips, localsChip, chipRow
end

--- The Report button, for the specs. Nil until the window first opens.
function Window.ReportButton()
    return reportButton
end

--- The close button at the top right, for the specs. Nil until the window first opens.
function Window.CloseButton()
    return closeButton
end
