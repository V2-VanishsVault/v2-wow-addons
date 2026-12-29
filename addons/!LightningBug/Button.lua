-- The glowing bug button (ADR-0014). Plain WoW frames only: it must work when the UI
-- AddOns are broken. It shows when there are errors since login or the last Clear all (or always, by
-- setting), glows and pulses while there are unread problems, fades in and buzzes once per burst
-- of new ones, opens the window on a left click, and moves by dragging with the left button while
-- unlocked. A right-click opens a context menu (ADR-0097): Lock position, Show minimap button (while
-- the minimap button exists, ADR-0102), Open errors, Clear all and Hide button, built with
-- Blizzard's MenuUtil.CreateContextMenu, only called. Without MenuUtil (or when it fails) a
-- right-click locks and unlocks instead and says why in chat once. Its place is saved
-- in LightningBugDB.button; `locked` defaults to false. The button is our own plain frame, not
-- protected, so moving it and opening the menu work in combat.
--
-- While another AddOn blocks the error handler (Capture.mode "blocked", ADR-0022) it shows even
-- with no errors, unless the player set it to "never", with a red "!" and a tooltip that explains.
--
-- The art and the buzz come from the owner's !BugVault prototype (Media/). PNG loads on Forever
-- (research 08). The buzz needs the global PlaySoundFile, which Forever's API docs do not list;
-- without it the button plays the game's warning sound (an in-game check).
local addonName, ns = ...

local Button = {}
ns.Button = Button

local MEDIA = "Interface\\AddOns\\" .. addonName .. "\\Media\\"
local SIZE = 36
-- The middle of the bug's lit abdomen in icon.png, from the picture's middle, as a part of its size
-- (scripts/firefly.ts; a unit test compares them).
local LIT_X, LIT_Y = 0.16, -0.19
local SOUND_GAP = 3 -- seconds: a burst of new problems plays one sound

local frame, glow, pulse, fade, badge, warn
local lastSound = -math.huge

local function store()
    return ns.Store
end

-- Our own chat line, not Slash.lua's ns.Say: this file must work on its own.
local function say(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd35aLightning Bug|r " .. text)
end

local function savePosition()
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    store().Data().button = { point = point, relativePoint = relativePoint, x = x, y = y }
end

local function restorePosition()
    frame:ClearAllPoints()
    local saved = store().Data().button
    if saved and type(saved.point) == "string" then
        frame:SetPoint(
            saved.point,
            UIParent,
            saved.relativePoint or saved.point,
            tonumber(saved.x) or 0,
            tonumber(saved.y) or 0
        )
    else
        frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -220, -12)
    end
end

-- A drag ends with the same mouse-up that could also count as a click; this swallows that click so
-- moving the button never opens the window. Cleared on the next frame.
local justDragged = false
local moving = false -- true from an OnDragStart that started moving until its OnDragStop
local fallbackSaid = false

local function clearAll()
    store().Clear()
    if ns.Window and ns.Window.Refresh then
        ns.Window.Refresh()
    end
    Button.Update(0)
end

local function hideButton()
    store().Set("button", "never")
    Button.Update(0)
    say("button hidden. /lbug button errors brings it back.")
    -- With the minimap button off too (ADR-0102), say how to get either back. Never raises.
    local hint = ns.MinimapButton and ns.MinimapButton.BothHiddenHint()
    if hint then
        say(hint)
    end
end

-- The minimap button's checkbox (ADR-0102). MinimapButton's functions never raise, so a broken
-- LibDBIcon cannot break this menu.
local function minimapShown()
    return not ns.MinimapButton.IsHidden()
end

local function toggleMinimap()
    local shown = not minimapShown()
    ns.MinimapButton.SetShown(shown)
    say(shown and "minimap button shown." or "minimap button hidden. /lbug minimap show brings it back.")
    local hint = ns.MinimapButton.BothHiddenHint()
    if hint then
        say(hint)
    end
end

local function openErrors()
    if ns.Window then
        ns.Window.Show()
    end
end

local function isLocked()
    return store().Get("locked") == true
end

local function toggleLocked()
    Button.SetLocked(not isLocked())
end

--- Builds the context menu's entries on a MenuUtil root description.
local function buildMenu(_, root)
    root:CreateTitle("Lightning Bug")
    root:CreateCheckbox("Lock position", isLocked, toggleLocked)
    -- Only while the minimap button exists (LibDBIcon loaded and the registration worked).
    if ns.MinimapButton and ns.MinimapButton.IsAvailable() then
        root:CreateCheckbox("Show minimap button", minimapShown, toggleMinimap)
    end
    root:CreateDivider()
    root:CreateButton("Open errors", openErrors)
    root:CreateButton("Clear all", clearAll)
    root:CreateButton("Hide button", hideButton)
end

--- Whether the game's context menu (Blizzard_Menu's MenuUtil) is there to use. False for the rest
--- of the session once it has failed (Button.menuError), so the tooltip and right-clicks agree.
function Button.HasMenu()
    return Button.menuError == nil and type(MenuUtil) == "table" and type(MenuUtil.CreateContextMenu) == "function"
end

-- Closes a menu that may have opened half-built before the error. Only called, never written onto.
local function closeMenus()
    ns.Capture.Try("closing the button's menu", function()
        Menu.GetManager():CloseMenus()
    end)
end

--- The right-click: the context menu, or locking and unlocking when the menu is missing or failed
--- before. The right-click on which the menu fails changes nothing: it closes what may have opened
--- and says why once, and later right-clicks lock and unlock. `owner` is the region the menu opens
--- at: the button by default, a broker display's frame for the LibDataBroker object (ADR-0100).
function Button.OpenMenu(owner)
    GameTooltip:Hide()
    if Button.HasMenu() then
        local ok, err = ns.Capture.Try("the button's menu", MenuUtil.CreateContextMenu, owner or frame, buildMenu)
        if ok then
            return true
        end
        Button.menuError = ns.Capture.Readable(err) or "an error with no message"
        closeMenus()
        if not fallbackSaid then
            fallbackSaid = true
            say(
                "the game's menu failed, so a right-click now locks and unlocks the button "
                    .. "(or type /lbug lock or /lbug unlock)."
            )
        end
        return false
    end
    if not fallbackSaid then
        fallbackSaid = true
        say("the game's menu is not available, so a right-click locks and unlocks the button.")
    end
    toggleLocked()
    return false
end

local function showTooltip(self)
    local Store, Capture = store(), ns.Capture
    local stats = Store.Stats()
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Lightning Bug")
    GameTooltip:AddLine(string.format("%d errors this session, %d new kinds", stats.errors, stats.newProblems))
    if Store.UnreadCount() > 0 then
        GameTooltip:AddLine(string.format("%d unread", Store.UnreadCount()))
    end
    if Capture.mode == "blocked" then
        local problem, advice = ns.Replace.Explain()
        GameTooltip:AddLine(problem, 1, 0.38, 0.38, true)
        GameTooltip:AddLine(advice, 1, 1, 1, true)
    else
        -- "displaced" and "chained" (ADR-0038): white, wrapped, no warning colour.
        local text = ns.Replace.Slot()
        if text then
            GameTooltip:AddLine(text, 1, 1, 1, true)
        end
    end
    if Capture.maybePaused then
        GameTooltip:AddLine("The game may have paused error reporting until you reload")
    end
    if Button.HasMenu() then
        GameTooltip:AddLine("Left-click: open errors. Right-click: options.")
    else
        GameTooltip:AddLine("Left-click: open errors. Right-click: " .. (Store.Get("locked") and "unlock." or "lock."))
    end
    if not Store.Get("locked") then
        GameTooltip:AddLine("Drag to move")
    end
    GameTooltip:Show()
end

local function create()
    frame = CreateFrame("Button", nil, UIParent)
    frame:SetSize(SIZE, SIZE)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    frame:RegisterForDrag("LeftButton")

    -- Over the bug, so its abdomen gets brighter too.
    glow = frame:CreateTexture(nil, "ARTWORK", nil, 1)
    glow:SetTexture(MEDIA .. "glow.png")
    glow:SetPoint("CENTER", frame, "CENTER", SIZE * LIT_X, SIZE * LIT_Y)
    glow:SetSize(SIZE * 1.9, SIZE * 1.9)
    glow:SetBlendMode("ADD")
    glow:SetVertexColor(1, 0.86, 0.3, 1)
    glow:SetAlpha(0)

    local icon = frame:CreateTexture(nil, "ARTWORK")
    if icon:SetTexture(MEDIA .. "icon.png") == false then
        icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end
    icon:SetAllPoints()

    badge = frame:CreateFontString(nil, "OVERLAY")
    badge:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
    badge:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -2)

    -- The warning mark for blocked mode.
    warn = frame:CreateFontString(nil, "OVERLAY")
    warn:SetFont(STANDARD_TEXT_FONT, 18, "OUTLINE")
    warn:SetTextColor(1, 0.25, 0.2, 1)
    warn:SetPoint("TOPLEFT", frame, "TOPLEFT", -2, 4)
    warn:SetText("!")
    warn:Hide()

    -- The glow breathes while there are unread problems.
    pulse = glow:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local breathe = pulse:CreateAnimation("Alpha")
    breathe:SetFromAlpha(0.2)
    breathe:SetToAlpha(0.95)
    breathe:SetDuration(0.9)
    breathe:SetSmoothing("IN_OUT")

    fade = frame:CreateAnimationGroup()
    local fadeIn = fade:CreateAnimation("Alpha")
    fadeIn:SetFromAlpha(0)
    fadeIn:SetToAlpha(1)
    fadeIn:SetDuration(0.3)

    frame:SetScript("OnClick", function(_, mouseButton)
        if mouseButton == "RightButton" then
            Button.OpenMenu()
        elseif justDragged then
            justDragged = false
        elseif ns.Window then
            ns.Window.Toggle()
        end
    end)
    frame:SetScript("OnDragStart", function(self)
        if not store().Get("locked") then
            moving = true
            self:StartMoving()
        end
    end)
    -- Only a drag that moved the button saves its place and swallows the click: while locked, a
    -- wiggle the client counts as a drag is still a click and writes nothing.
    frame:SetScript("OnDragStop", function(self)
        if not moving then
            return
        end
        moving = false
        self:StopMovingOrSizing()
        savePosition()
        justDragged = true
        C_Timer.After(0, function()
            justDragged = false
        end)
    end)
    frame:SetScript("OnEnter", showTooltip)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    restorePosition()
    frame:Hide()
end

local function playSound()
    local now = GetTime()
    if now - lastSound < SOUND_GAP then
        return
    end
    lastSound = now
    local sound = store().Get("sound")
    if sound == "buzz" and type(PlaySoundFile) == "function" then
        if ns.Capture.Try("the buzz", PlaySoundFile, MEDIA .. "buzz.ogg", "Master") then
            return
        end
    end
    if sound ~= "none" and SOUNDKIT then
        ns.Capture.Try("the warning sound", PlaySound, SOUNDKIT.RAID_WARNING, "Master")
    end
end

--- Shows, hides and lights the button. `fresh` is the number of new problems just caught.
function Button.Update(fresh)
    if not frame then
        create()
    end
    local Store = store()
    local mode = Store.Get("button")
    local blocked = ns.Capture.mode == "blocked"
    local shown = mode == "always" or (mode == "errors" and (Store.ErrorsSinceClear() > 0 or blocked))
    local wasShown = frame:IsShown()
    frame:SetShown(shown)
    warn:SetShown(blocked)
    local unread = Store.UnreadCount()
    badge:SetText(unread > 0 and tostring(unread) or "")
    if unread > 0 and shown then
        if not pulse:IsPlaying() then
            pulse:Play()
        end
    elseif pulse:IsPlaying() then
        pulse:Stop()
    end
    if shown and (fresh or 0) > 0 then
        if not wasShown then
            fade:Play()
        end
        playSound()
    end
    -- The LibDataBroker object's text follows the same count (ADR-0100). Broker.Update never
    -- raises, and the button works without it.
    if ns.Broker then
        ns.Broker.Update()
    end
end

function Button.SetLocked(locked)
    store().Set("locked", locked and true or false)
    DEFAULT_CHAT_FRAME:AddMessage(
        "|cffffd35aLightning Bug|r " .. (locked and "button locked." or "button unlocked: drag it to move it.")
    )
end

--- Puts the button back in its first place.
function Button.ResetPosition()
    store().Data().button = nil
    if frame then
        restorePosition()
    end
end

function Button.Frame()
    return frame
end

--- Whether the blocked-mode warning mark shows, for the specs.
function Button.IsWarningShown()
    return warn ~= nil and warn:IsShown()
end

--- The unread count the badge shows ("" for none), for the specs.
function Button.BadgeText()
    return badge and badge:GetText() or ""
end
