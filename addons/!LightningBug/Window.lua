-- The error window (ADR-0096, ADR-0105): its frame, its pages, its size and place, and Escape. It is built the
-- first time it opens, never at load.
--
-- Two looks (Look.lua). When DaylightUI is loaded and its API is new enough, the window wears DaylightUI's look
-- through its public API only. Otherwise, or when any DaylightUI call fails while the window is built, it is
-- plain WoW frames on its own dark background with a gold edge, so it still opens when DaylightUI is the thing
-- that broke. Look.error keeps the first reason, and /lbug status says it (Window.StyleProblem).
--
-- DaylightUI is looked up when the window first opens and is not named in the .toc: OptionalDeps would load it
-- before Lightning Bug, and the errors of its own load would be missed. No plugin name is needed (no API.For),
-- so DaylightUI's Plugins page does not list Lightning Bug.
--
-- Pages: a row of tabs under the title, one file each. Bugs is made with the window, the others when they first
-- open. A page that breaks says so and leaves the rest of the window alone; for Bugs a bare text box with the
-- newest problems takes its place (Window.Plain), made of the client's own widgets only. A page that fails in
-- DaylightUI's look is made once more in the plain one. "About" swaps all pages for what Lightning Bug does
-- (Overview.lua, ADR-0128).
--
-- Size: the player drags the corner. OnSizeChanged only leaves a mark, and the next frame lays the page out
-- once. The height is never less than the page says it needs (Layout's answer). Size and place are saved for the
-- account in LightningBugDB.window, in units of UIParent; a right-click on the corner forgets both, one on the
-- head (the strip with the title) only the place.
--
-- Fading (ADR-0196): only in DaylightUI's look and while its Motion switch is on, with its public API.Fade. An
-- error must never wait for it or hide behind it. So the window is complete before the fade starts, starts at
-- FADE_FROM and not at nothing, and a timer of our own sets it to full light whatever the fade did. While it fades
-- out (`closing`) the window counts as closed everywhere.
--
-- Escape closes the copy dialog, else the window (ADR-0096), without UISpecialFrames (writing into Blizzard's table
-- taints). A text box has the keys while it has focus, so Escape there closes the window itself (Look.lua); in the
-- search box it first empties the box. Elsewhere the window takes keyboard input on its own frame and lets every
-- key but Escape go on to the game (SetPropagateKeyboardInput(true)); for Escape it turns propagation off for that one
-- press, closes, and turns it back on a frame later. SetPropagateKeyboardInput does nothing during combat and
-- AddOn restrictions (HasRestrictions), so the keyboard is off then (turned off at PLAYER_REGEN_DISABLED and
-- when a restriction starts, before lockdown) and comes back a frame after both end; in combat, Escape in a text
-- box, the close button and /lbug still close it. Escape the game needs (a cast, a spell waiting for a target,
-- a popup, the game menu or settings) goes to the game.
local addonName, ns = ...

local Window = {}
ns.Window = Window

local Capture, Look = ns.Capture, ns.Look

local PAD = 12
local LEAST_WIDTH, LEAST_HEIGHT = 780, 600
local FIRST_WIDTH, FIRST_HEIGHT = 980, 660
local MARGIN = 20 -- what a screen keeps free around a window that must be scaled down
local GRIP = 12
local FADE_FROM = 0.3
local FADE_IN, FADE_OUT = 0.2, 0.12 -- seconds: DaylightUI's speeds NORMAL and FAST
local BACKGROUND = { 0.06, 0.06, 0.07, 0.96 }
local GOLD = Look.GOLD
local HEADER_HEIGHT = 40
local STYLED_TOP, PLAIN_TOP = HEADER_HEIGHT + 6, PAD + 26 -- the tabs of the pages start here
local BUG_SIZE, PLAIN_BUG_SIZE, BUG_GAP = 30, 22, 6 -- beside the title
local PLAIN_PROBLEMS = 20
-- The Overview's texts: a size and a color of the kit.
local OVERVIEW_TEXTS = {
    headline = { "xl", "TITLE" },
    line = { "base", "LABEL" },
    title = { "base", "VALUE" },
    needs = { "sm", "LABEL" },
}
-- The buttons on the Overview: { what, label }.
local WELCOME = { { "news", "What's new" }, { "overlaps", "Overlaps" } }
local BROKEN = "This page broke. The others still work. The error is in the list."

-- The pages, in the order of their tabs: { key, title, the module that makes it }.
local PAGES = { { "bugs", "Bugs", "PageBugs" }, { "blocks", "Blocks", "PageBlocks" } }
PAGES[3] = { "globals", "Globals", "PageGlobals" }
PAGES[4] = { "cvars", "CVars", "PageCVars" }
PAGES[5] = { "performance", "Performance", "PagePerformance" }
PAGES[6] = { "settings", "Settings", "PageSettings" }

local frame, kit -- the window and the look of its own parts
local main -- holds the tabs and the pages: hidden while the Overview shows
local closeButton, grip, head
local waiter -- our own frame for the one OnUpdate: on `frame` it would take away what DaylightUI hooks there
local overview, overviewButton, drawOverview, fitOverview
local tabs = {} -- by page key
local pages = {} -- by page key: { host, view, kit } or { host, broken = true }
local current = "bugs"
local tooOld -- why a loaded DaylightUI was not used at all, in words
local API -- DaylightUI's, while the window wears its look
local keys -- the event frame that turns Escape off for combat and restrictions
local sizing, moving, laying = false, false, false
local closing = false -- the window fades out
local faded = false -- DaylightUI has faded this window before, so a fade of its may still run
local fades = 0 -- counts openings and closings, so that an old timer does nothing
local skinned -- "width x height" at the last API.Skin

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

-- Whether the player has the window before them.
local function isOpen()
    return frame ~= nil and frame:IsShown() and not closing
end

-- The keyboard is on only while the window shows, nothing restricts it, and propagation has just
-- read back true.
local function updateKeys()
    if not frame then
        return
    end
    if not isOpen() or restricted() then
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
    Window.Escape()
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
-- Pages
-- ---------------------------------------------------------------------------------------------

-- The bare list for a broken Bugs page: the client's own widgets, and each problem in its own pcall.
local function plainList(host)
    local scroll = CreateFrame("ScrollFrame", nil, host)
    scroll:SetPoint("TOPLEFT", PAD, 0)
    scroll:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFont(STANDARD_TEXT_FONT, 12, "")
    edit:SetTextColor(0.9, 0.88, 0.82, 1)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        Window.Hide()
    end)
    scroll:SetScrollChild(edit)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local value = self:GetVerticalScroll() - delta * 40
        self:SetVerticalScroll(math.max(0, math.min(value, self:GetVerticalScrollRange())))
    end)
    local view = { edit = edit }
    function view.Refresh()
        if edit:HasFocus() then
            return
        end
        local lines = { "The Bugs page broke. These are the newest problems, as plain text.", "" }
        for i, problem in ipairs(ns.Store.Problems("all")) do
            if i > PLAIN_PROBLEMS then
                break
            end
            local ok, text = Capture.Try("the plain list", ns.Text.Report, problem, false)
            lines[#lines + 1] = ok and ns.Text.Display(text) or "(This one can't be shown.)"
            lines[#lines + 1] = ""
        end
        edit:SetText(table.concat(lines, "\n"))
    end
    function view.Layout(width)
        edit:SetWidth(width - 2 * PAD)
        return 0
    end
    return view
end

-- Takes a page out of use. Its frames stay hidden, and nothing calls into them again.
local function breakPage(key)
    local page = pages[key]
    if page.host then
        page.host:Hide()
    end
    local host = CreateFrame("Frame", nil, main)
    host:SetFrameLevel(main:GetFrameLevel() + 1)
    local view
    if key == "bugs" then
        view = plainList(host)
    else
        local text = host:CreateFontString(nil, "OVERLAY")
        text:SetFont(STANDARD_TEXT_FONT, 13, "")
        text:SetTextColor(GOLD[1], GOLD[2], GOLD[3], 1)
        text:SetPoint("TOPLEFT", PAD, -PAD)
        text:SetText(BROKEN)
        view = { text = text }
    end
    pages[key] = { host = host, view = view, kit = Look.Kit(nil), broken = true }
    host:SetShown(key == current)
end

-- Calls one function of the page's view, if it has it. A failure breaks the page, not the window, and is a
-- problem in the list. Returns the function's result.
local function ask(key, name, ...)
    local page = pages[key]
    local fn = page and page.view and page.view[name]
    if not fn then
        return nil
    end
    local ok, result = Capture.Try("the " .. key .. " page", fn, ...)
    if ok then
        return result
    end
    breakPage(key)
    page = pages[key]
    if name == "Refresh" and page.view.Refresh then
        page.view.Refresh()
    end
    return nil
end

-- Makes a page on its own host frame. Raises when it fails.
local function makePage(entry, look)
    local host = CreateFrame("Frame", nil, main)
    host:Hide()
    local page = { host = host, kit = look }
    pages[entry[1]] = page
    page.view = ns[entry[3]].Make(look, host)
    page.view.frame:SetAllPoints()
    look.Paint()
    return page
end

-- A page the player opens later: in the window's look, else plain, else the words that say it broke.
local function openPage(entry)
    local key = entry[1]
    for _, look in ipairs({ Look.Kit(API), API and Look.Kit(nil) or nil }) do
        local ok, err = pcall(makePage, entry, look)
        if ok then
            return
        end
        if look.styled and Look.IsRefusal(err) then
            Look.NoteFailure(err)
        else
            Capture.Fault("the " .. key .. " page", err)
        end
        pages[key].host:Hide()
    end
    breakPage(key)
end

-- ---------------------------------------------------------------------------------------------
-- Size and place
-- ---------------------------------------------------------------------------------------------

local function screen()
    return Look.Measure(UIParent, "GetWidth", 1024), Look.Measure(UIParent, "GetHeight", 768)
end

-- What was saved, or nil. Any number in it may be broken or from another screen.
local function saved()
    local data = ns.Store.Data()
    return type(data.window) == "table" and data.window or nil
end

local function number(value, least, most)
    if type(value) ~= "number" or value ~= value then
        return nil
    end
    return math.max(least, math.min(most, value))
end

local function wantedSize()
    local place = saved() or {}
    local wide, high = screen()
    return number(place.w, LEAST_WIDTH, math.max(LEAST_WIDTH, wide)) or math.min(
        FIRST_WIDTH,
        math.max(LEAST_WIDTH, wide)
    ),
        number(place.h, LEAST_HEIGHT, math.max(LEAST_HEIGHT, high)) or math.min(
            FIRST_HEIGHT,
            math.max(LEAST_HEIGHT, high)
        )
end

-- Puts the top left corner where the player left it, or the window in the middle; always on the screen.
local function setPlace(width, height, scale)
    local place = saved() or {}
    local wide, high = screen()
    local right, low = math.max(0, wide - width * scale), math.max(0, high - height * scale)
    local x = number(place.x, 0, right) or right / 2
    local y = number(place.y, 0, low) or low / 2
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x / scale, -y / scale)
end

-- Saves where the window is, and its size when the player has changed it.
local function savePlace(withSize)
    local scale = frame:GetScale()
    local left, top = frame:GetLeft(), frame:GetTop()
    local width, height = frame:GetSize()
    for _, value in ipairs({ left or false, top or false, width, height }) do
        if Capture.IsSecret(value) or type(value) ~= "number" then
            return
        end
    end
    local _, high = screen()
    local data = ns.Store.Data()
    data.window = saved() or {}
    data.window.x = math.floor(left * scale + 0.5)
    data.window.y = math.floor(high - top * scale + 0.5)
    if withSize then
        data.window.w, data.window.h = math.floor(width + 0.5), math.floor(height + 0.5)
    end
end

-- The row of tabs. Returns where the page begins.
local function layoutTabs(width)
    local items = {}
    for i, entry in ipairs(PAGES) do
        local button = tabs[entry[1]].button
        items[i] = { button, button:GetWidth() }
    end
    local top = kit.styled and STYLED_TOP or PLAIN_TOP
    local rows = Look.Flow(items, width - 2 * PAD, 6, function(button, x, row)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD + x, -top - row * (Look.TAB_HEIGHT + 2))
    end)
    return top + rows * (Look.TAB_HEIGHT + 2) + 6
end

-- Gives the picked page its room, and the window the height the page asks for. While the player drags the
-- corner the size is theirs, and only the limits follow.
local function layout()
    local width, height
    if sizing then
        width, height = frame:GetSize()
    else
        width, height = wantedSize()
    end
    local top = layoutTabs(width)
    local host = pages[current].host
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -top)
    host:SetSize(width, height - top)
    local least = math.max(LEAST_HEIGHT, math.ceil(top + (ask(current, "Layout", width, height - top) or 0)))
    if pages[current].host ~= host then
        return layout() -- the page broke just now, and another stands there
    end
    if height < least then
        height = least
        host:SetSize(width, height - top)
        ask(current, "Layout", width, height - top)
    end
    local wide, high = screen()
    frame:SetResizeBounds(LEAST_WIDTH, least, math.max(LEAST_WIDTH, wide), math.max(least, high))
    if sizing then
        return
    end
    -- A screen with no room even for the least size: all of it smaller.
    local scale = 1
    if high < least + MARGIN or wide < LEAST_WIDTH + MARGIN then
        scale = math.min(high / (least + MARGIN), wide / (LEAST_WIDTH + MARGIN), 1)
    end
    height = math.min(height, math.max(least, high))
    frame:SetScale(scale)
    frame:SetSize(width, height)
    if not moving then -- an error may come in while the player drags the window
        setPlace(width, height, scale)
    end
    local size = width .. "x" .. height
    if skinned ~= size then
        skinned = size
        kit.Try("Skin", frame, { window = true }) -- DaylightUI asks for this after a resize
    end
end

--- Lays the window out now. Pages call it when something on them changed its height.
function Window.Layout()
    if laying or not frame or not pages[current] then
        return
    end
    laying = true
    local ok = Capture.Try("the window's layout", layout)
    laying = false
    if overview and overview:IsShown() then
        Capture.Try("the Overview's layout", fitOverview)
    end
    return ok
end

-- The size changes many times a frame while the player drags: one layout in the next frame.
local function onSizeChanged()
    if laying then
        return
    end
    waiter:SetScript("OnUpdate", function(self)
        self:SetScript("OnUpdate", nil)
        Window.Layout()
    end)
end

local function stopSizing()
    if sizing then
        sizing = false
        frame:StopMovingOrSizing()
        savePlace(true)
        Window.Layout()
    end
end

local function stopMoving()
    moving = false
    frame:StopMovingOrSizing()
    savePlace()
end

local function resetPlace()
    ns.Store.Data().window = nil
    Window.Layout()
end

-- The place only: the size stays.
local function resetSpot()
    local place = saved()
    if moving or sizing or not place then
        return
    end
    place.x, place.y = nil, nil
    if next(place) == nil then
        ns.Store.Data().window = nil
    end
    Window.Layout()
end

local function startMoving()
    moving = true
    frame:StartMoving()
end

-- The strip with the title, up to the buttons at its right: drag to move, right-click to put the window back.
local function buildHead(before)
    head = CreateFrame("Frame", nil, frame)
    head:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    head:SetPoint("BOTTOMRIGHT", before, "BOTTOMLEFT", -4, 0)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", startMoving)
    head:SetScript("OnDragStop", stopMoving)
    head:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            resetSpot()
        end
    end)
    kit.Tip(head, function()
        return { "Drag to move the window", "Right-click: back to the middle of the screen." }
    end)
end

-- Our own corner to drag, never DaylightUI's: that one saves into its own settings.
local function buildGrip()
    grip = CreateFrame("Button", nil, frame)
    grip:SetSize(GRIP, GRIP)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    grip:SetFrameLevel(frame:GetFrameLevel() + 20)
    for i = 1, 3 do
        local line = grip:CreateLine(nil, "ARTWORK")
        line:SetThickness(1)
        line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.6)
        line:SetStartPoint("BOTTOMRIGHT", grip, -1, i * 3)
        line:SetEndPoint("BOTTOMRIGHT", grip, -i * 3, 1)
    end
    grip:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            sizing = true
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" and not sizing then
            resetPlace()
        else
            stopSizing()
        end
    end)
    kit.Tip(grip, function()
        return { "Drag to change the size", "Right-click: the first size and place." }
    end)
end

-- ---------------------------------------------------------------------------------------------
-- The shell
-- ---------------------------------------------------------------------------------------------

-- The bug from the AddOn's icon, `size` high, for the left of a title.
local function titleBug(size)
    local bug = frame:CreateTexture(nil, "ARTWORK")
    bug:SetTexture(Look.BUG_TEXTURE)
    bug:SetSize(size, size)
    return bug
end

-- DaylightUI's window shell and our header on it: the bug, the title, the small version and a rule.
local function styledShell()
    kit.need("Skin", frame, { window = true })
    local bug = titleBug(BUG_SIZE)
    bug:SetPoint("LEFT", frame, "TOPLEFT", PAD, -(HEADER_HEIGHT / 2) - 1)
    local title = kit.Text(frame, "xl", "TITLE")
    title:SetPoint("LEFT", bug, "RIGHT", BUG_GAP, 0)
    title:SetText("Lightning Bug")
    local version = kit.Text(frame, "sm", "LABEL")
    version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
    version:SetText("v" .. tostring(ns.VERSION))
    local rule = kit.Rule(frame)
    rule:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -HEADER_HEIGHT)
    rule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -HEADER_HEIGHT)
    kit.bug, kit.title, kit.version = bug, title, version
end

local function fill(layer, c, alpha)
    local t = frame:CreateTexture(nil, layer)
    t:SetColorTexture(c[1], c[2], c[3], alpha)
    return t
end

-- The plain window: our own dark background with a gold edge, the bug and a gold title.
local function plainShell()
    fill("BACKGROUND", BACKGROUND, BACKGROUND[4]):SetAllPoints()
    for _, e in ipairs({
        { "TOPLEFT", "TOPRIGHT", "SetHeight" },
        { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight" },
        { "TOPLEFT", "BOTTOMLEFT", "SetWidth" },
        { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth" },
    }) do
        local t = fill("BORDER", GOLD, 0.35)
        t:SetPoint(e[1])
        t:SetPoint(e[2])
        t[e[3]](t, 1)
    end
    local title = frame:CreateFontString(nil, "OVERLAY")
    title:SetFont(STANDARD_TEXT_FONT, 15, "")
    title:SetTextColor(GOLD[1], GOLD[2], GOLD[3], 1)
    title:SetPoint("TOPLEFT", PAD + PLAIN_BUG_SIZE + BUG_GAP, -PAD)
    title:SetText("Lightning Bug")
    titleBug(PLAIN_BUG_SIZE):SetPoint("RIGHT", title, "LEFT", -BUG_GAP, 0)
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
    local hover = button:CreateTexture(nil, "BACKGROUND")
    hover:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.15) -- the selected row's color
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

local function buildFrame()
    frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetSize(wantedSize())
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", startMoving)
    frame:SetScript("OnDragStop", stopMoving)
    frame:SetScript("OnSizeChanged", onSizeChanged)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        if main:IsShown() then -- else the Overview stands before the pages
            ask(current, "Wheel", delta)
        end
    end)

    main = CreateFrame("Frame", nil, frame)
    main:SetAllPoints()
    waiter = CreateFrame("Frame", nil, frame)
    if kit.styled then
        styledShell()
        closeButton = kit.need("Close", frame, function()
            Window.Hide()
        end)
        closeButton:SetPoint("CENTER", frame, "TOPRIGHT", -21, -(HEADER_HEIGHT / 2) - 1)
    else
        plainShell()
        closeButton = makeOwnCloseButton(frame)
        closeButton:SetPoint("CENTER", frame, "TOPRIGHT", -21, -20) -- its centre on the title line
    end
    tabs = {}
    for _, entry in ipairs(PAGES) do
        tabs[entry[1]] = kit.Tab(main, entry[2], function()
            Window.Open(entry[1])
        end)
    end
    buildGrip()
end

-- The player has the page before them.
local function markSeen()
    ask("bugs", "Seen")
    ns.Button.Update(0)
end

-- What Lightning Bug does, with our mascot, in the place of the pages.
local function buildOverview()
    overview = CreateFrame("Frame", nil, frame)
    overview:SetPoint("TOPLEFT", frame, "TOPLEFT", 2 * PAD, -(kit.styled and STYLED_TOP or PLAIN_TOP) - 2)
    overview:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2 * PAD, PAD)
    overview:Hide()
    -- The window that our AddOns share (ADR-0198). It loads after this file.
    local lib = LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
    lib = lib and lib.offers[addonName] and lib or nil
    local look = {
        Open = function(feature)
            Window.Open(feature.page)
        end,
    }
    function look.Text(parent, kind)
        return kit.Text(parent, unpack(OVERVIEW_TEXTS[kind]))
    end
    function look.Button(parent, words)
        local button = lib
            and kit.Button(parent, words, function()
                lib.Open(addonName, "tour")
            end, "main")
        if button then
            kit.SetLabel(button, words)
        end
        return button
    end
    drawOverview = ns.Overview.Make(overview, look, 3)
    overviewButton = kit.Button(frame, "About", function()
        Window.ShowOverview(not overview:IsShown())
        if main:IsShown() then
            Window.Refresh() -- its texts are measured again, now that they show
            if current == "bugs" then
                markSeen()
            end
        end
    end)
    overviewButton:SetPoint("RIGHT", closeButton, "LEFT", -8, 0)
    local last
    for _, entry in ipairs(lib and WELCOME or {}) do
        local button = kit.Button(overview, entry[2], function()
            lib.Open(addonName, entry[1])
        end)
        kit.SetLabel(button, entry[2])
        if last then
            button:SetPoint("LEFT", last, "RIGHT", 8, 0)
        else
            button:SetPoint("BOTTOMLEFT", overview, "BOTTOMLEFT", 0, 0)
        end
        last = button
    end
    overview.room = last and Look.BUTTON_HEIGHT + PAD or 0
end

-- Lays the Overview out. With very large texts it shrinks, so that its last line stays inside the window.
function fitOverview()
    local width, height = frame:GetSize()
    height = height - overview.room
    local high = drawOverview(width - 4 * PAD)
    overview:SetScale(math.min(1, (height - PAD) / (high + (kit.styled and STYLED_TOP or PLAIN_TOP) + 2)))
end

local function onStyleChanged()
    if not frame or not kit.styled then
        return -- the look failed after this was registered
    end
    local shown = isOpen()
    kit.stale = true
    for _, page in pairs(pages) do
        page.kit.stale = true
    end
    if shown then -- else painted on the next open
        Window.Repaint()
        Window.Layout() -- the texts may need more room, or less
    end
end

--- Paints what a style change left to do. Pages that are not open wait until they are.
function Window.Repaint()
    for _, look in ipairs({ kit, pages[current].kit }) do
        if look.stale then
            look.Repaint()
        end
    end
end

-- Builds the window with its Bugs page. With `api` it is in DaylightUI's look and raises when a call fails;
-- create() then hides what was built and builds the plain one.
local function build(api)
    API, kit, pages, current, skinned = api, Look.Kit(api), {}, "bugs", nil
    overview, overviewButton = nil, nil
    closing = false
    buildFrame()
    local width, height = frame:GetSize()
    skinned = width .. "x" .. height
    if api then
        makePage(PAGES[1], Look.Kit(api))
    else
        openPage(PAGES[1])
    end
    if ns.Overview then
        buildOverview()
    end
    buildHead(overviewButton or closeButton)
    kit.Paint()
    if api then
        kit.need("On", "StyleChanged", onStyleChanged, "Lightning Bug")
    end
end

-- Builds the window once a session, whatever happens: a failed DaylightUI look is not tried again.
local function create()
    local api
    api, tooOld = Look.Daylight()
    if api then
        local ok, err = pcall(build, api)
        if not ok then
            Look.NoteFailure(err)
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
    frame:HookScript("OnHide", stopSizing)
    frame:HookScript("OnHide", function()
        if moving then
            stopMoving()
        end
    end)
end

local function showPage(key)
    current = key
    for _, entry in ipairs(PAGES) do
        local this = entry[1] == key
        if this and not pages[key] then
            openPage(entry)
        end
        tabs[entry[1]].Set(this)
        if pages[entry[1]] then
            pages[entry[1]].host:SetShown(this)
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- Fading
-- ---------------------------------------------------------------------------------------------

-- Starts DaylightUI's fade to an alpha. False when nothing may move, or the call failed (which is recorded).
local function startFade(alpha, speed)
    local started = kit.styled and Look.MotionOn() == true and kit.Try("Fade", frame, alpha, speed)
    faded = faded or started
    return started
end

-- The window is open and drawn: lets it light up.
local function fadeIn()
    frame:SetAlpha(FADE_FROM)
    if not startFade(1, "NORMAL") then
        frame:SetAlpha(1)
        if not faded then
            return
        end
    end
    local mine = fades
    C_Timer.After(FADE_IN + 0.1, function()
        if mine == fades then
            frame:SetAlpha(1)
        end
    end)
end

local function fadeOut()
    closing = true
    if not startFade(0, "FAST") then
        closing = false
        frame:Hide()
        frame:SetAlpha(1)
        return
    end
    keyboardOff()
    local mine = fades
    C_Timer.After(FADE_OUT, function()
        if mine == fades then
            frame:Hide()
            closing = false
            kit.Try("Fade", frame, 1, 0) -- hidden now, so it only ends a fade that still runs
            frame:SetAlpha(1)
        end
    end)
end

-- ---------------------------------------------------------------------------------------------
-- What the rest of Lightning Bug calls
-- ---------------------------------------------------------------------------------------------

--- Redraws the open page from the store, if the window shows.
function Window.Refresh()
    if not isOpen() then
        return
    end
    ask(current, "Refresh")
    Window.Layout()
end

--- Swaps the pages for the Overview (on), or back.
function Window.ShowOverview(on)
    if not frame or not overview then
        return
    end
    if on then
        ask(current, "Closed")
        fitOverview()
    end
    overview:SetShown(on)
    main:SetShown(not on)
    kit.SetLabel(overviewButton, on and "Errors" or "About")
end

local function open(key, onOverview)
    if not frame then
        create()
    end
    local _, changed = Capture.Check()
    if changed and ns.Announce then
        ns.Announce()
    end
    local opens = not isOpen()
    if opens then
        ask("bugs", "Opened") -- what was hidden before must not hide what is new
    elseif key ~= current then
        ask(current, "Closed")
    end
    showPage(key)
    if opens then
        fades = fades + 1
        frame:SetAlpha(1)
    end
    frame:Show()
    if closing then -- it was still fading out, so OnShow does not run
        closing = false
        updateKeys()
    end
    Window.Repaint()
    Window.Layout()
    Window.ShowOverview(onOverview == true)
    Window.Refresh()
    if main:IsShown() and key == "bugs" then
        markSeen()
    end
    if opens then
        fadeIn()
    end
end

--- Opens the window on the Bugs page. onOverview: show what Lightning Bug does instead, and the errors stay
--- unread.
function Window.Show(onOverview)
    open("bugs", onOverview)
end

--- Opens the window on a page: "bugs", "blocks", "globals", "cvars", "performance" or "settings".
function Window.Open(key)
    open(key)
end

--- Opens one problem on the Bugs page.
function Window.OpenProblem(problem)
    open("bugs")
    ask("bugs", "Open", problem)
end

function Window.Hide()
    if isOpen() then
        ask(current, "Closed")
        fades = fades + 1
        fadeOut()
    end
end

--- What Escape does: a page may have something of its own to close first (the copy dialog).
function Window.Escape()
    if isOpen() and main:IsShown() and ask(current, "Escape") == true then
        Window.Layout()
        return
    end
    Window.Hide()
end

function Window.Toggle()
    if isOpen() then
        Window.Hide()
    else
        Window.Show()
    end
end

--- Shows only one kind of problem (a key of Tiles.KINDS); the same kind again shows all.
function Window.Filter(kind)
    ask("bugs", "Filter", kind)
end

--- The notice's button: two clicks turn BugGrabber off.
function Window.Fix()
    ask("bugs", "Fix")
end

--- Opens the copy dialog for the selected problem: its text in the format picked last, all of it selected for the
--- client's copy key.
function Window.Copy()
    ask("bugs", "Copy")
end

--- Picks the format of a copy (a key of Formats.LIST), remembers it, and selects the text on the Report tab.
function Window.CopyAs(format)
    ask("bugs", "CopyAs", format)
end

--- Opens the copy dialog on the best place for a report about the selected problem.
function Window.Report()
    ask("bugs", "Report")
end

function Window.IsShown()
    return isOpen()
end

--- The /lbug status line about DaylightUI's look, or nil when there is nothing to say.
function Window.StyleProblem()
    if Look.error then
        local what = string.format("DaylightUI's %s failed: %s", Look.errorCall, Look.error)
        if API and frame then
            return "the window works, but one of its DaylightUI calls did not. " .. what
        end
        return "the window uses its plain look because " .. what
    end
    if tooOld then
        return "the window uses its plain look because DaylightUI can't be used: " .. tooOld .. "."
    end
    return nil
end

-- ---------------------------------------------------------------------------------------------
-- For the specs. Nil until the window first opens.
-- ---------------------------------------------------------------------------------------------

--- "daylight" when the window has DaylightUI's look, "plain" otherwise, and the kit of the window's own parts.
function Window.Look()
    if not frame then
        return nil
    end
    return kit.styled and "daylight" or "plain", kit
end

function Window.Frame()
    return frame
end

--- A page's view, its host frame and whether it broke. Without a key, the page that shows.
function Window.Page(key)
    local page = pages[key or current]
    if page then
        return page.view, page.host, page.broken == true
    end
end

--- The key of the page that shows, and the tabs by key.
function Window.Current()
    return current, tabs
end

function Window.Grip()
    return grip
end

--- The strip with the title.
function Window.Head()
    return head
end

function Window.CloseButton()
    return closeButton
end

--- The Overview, its button and the frame with everything it stands in for.
function Window.OverviewParts()
    return overview, overviewButton, main
end

local function bugs()
    return pages.bugs and pages.bugs.view or {}
end

--- The notice, its text and its fix button.
function Window.Notice()
    local p = bugs()
    return p.notice, p.noticeText, p.fix
end

--- The note under the tiles and the line under the list.
function Window.Note()
    return bugs().note, bugs().hiddenLine
end

--- The two strips of tiles; nil when they failed.
function Window.Tiles()
    return bugs().tiles, bugs().facts
end

--- The text above the tabs and the one that stands in for its tiles.
function Window.Details()
    return bugs().meaning, bugs().info
end

function Window.Rows()
    return bugs().rows
end

--- The EditBox of the copy dialog while it is open, else that of the tabs, and the hint under it.
function Window.ReportBox()
    local p = bugs()
    if p.dialog and p.dialog.IsOpen() then
        return p.dialog.box.edit, p.dialog.hint
    end
    return p.box and p.box.edit, p.hint
end

--- The chips that pick a copy's format by key, the "With locals" one and their row. Each has `button` and `on`.
function Window.Chips()
    return bugs().formatChips, bugs().localsChip, bugs().toolRow
end

function Window.ReportButton()
    return bugs().reportButton
end
