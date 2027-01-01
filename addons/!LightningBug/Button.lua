-- The glowing bug button (ADR-0014). Plain WoW frames only: it must work when the UI
-- AddOns are broken. It shows when there are errors since login or the last Clear all (or always, by
-- setting), glows and pulses while there are unread problems, fades in, opens
-- the window on a left click, and moves by dragging with the left button while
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
-- The pulse and the fade ask for DaylightUI's Motion switch, through Look.lua, only at the moment the light goes
-- on or the button appears, and once more after a loading screen (Button.CheckMotion). Never on each new error:
-- what DaylightUI reports itself ends up here, and that could loop. Without motion the light is steady.
--
-- The art and the buzz come from the owner's !BugVault prototype (Media/). PNG loads on Forever
-- (research 08).
--
-- The sound (Button.Alert, ADR-0146) is here too, but does not need the button: it plays once per
-- burst of problems seen for the first time this session, whether the button shows or not. The buzz
-- needs the global PlaySoundFile, which Forever's API docs do not list; without it, or when it says it
-- will not play, the game's warning sound plays. Button.lastSound keeps what the last try did.
local addonName, ns = ...

local Button = {}
ns.Button = Button

local MEDIA = "Interface\\AddOns\\" .. addonName .. "\\Media\\"
local SIZE = 36
-- The middle of the bug's lit abdomen in icon.png, from the picture's middle, as a part of its size
-- (scripts/firefly.ts; a unit test compares them).
local LIT_X, LIT_Y = 0.16, -0.19
local STEADY_LIGHT = 0.6 -- the glow's alpha when nothing may move; the pulse goes from 0.2 to 0.95
local SOUND_GAP = 3 -- seconds: a burst of problems plays one sound

local frame, glow, pulse, fade, badge, warn
local lit -- nil while dark, "pulse" or "steady"
local lastSound = -math.huge
local soundReady, soundDue = false, false

local function store()
    return ns.Store
end

-- Our own chat line, not Slash.lua's ns.Say: this file must work on its own.
local function say(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cffffd35aLightning Bug|r: " .. text)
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

--- Clear all, for the window, this menu and /lbug clear. Pinned problems stay, and then chat says so.
--- Returns how many stay.
function Button.ClearAll()
    local pinned = store().Clear()
    Button.Update(0)
    if ns.Window and ns.Window.Refresh then
        ns.Window.Refresh()
    end
    if pinned > 0 then
        say(
            string.format(
                "%d pinned %s. Unpin in the window to clear %s too.",
                pinned,
                pinned == 1 and "problem stays" or "problems stay",
                pinned == 1 and "it" or "them"
            )
        )
    end
    return pinned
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
    root:CreateButton("Clear all", Button.ClearAll)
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

-- ---------------------------------------------------------------------------------------------
-- The sound (ADR-0146). It does not depend on the button: a player who hides it hears errors too.
-- ---------------------------------------------------------------------------------------------

-- PlaySoundFile and PlaySound say whether they will play by what they return. A refusal raises
-- nothing: false, or no value at all.
local function plays(where, fn, ...)
    local ok, willPlay = ns.Capture.Try(where, fn, ...)
    return ok and willPlay ~= nil and willPlay ~= false
end

-- Plays the player's sound, or the game's own warning when the game will not play the buzz.
local function playSound()
    local sound = store().Get("sound")
    local result
    if sound == "buzz" and type(PlaySoundFile) == "function" then
        result = plays("the buzz", PlaySoundFile, MEDIA .. "buzz.ogg", "Master") and "buzz"
    end
    if not result and type(PlaySound) == "function" and SOUNDKIT then
        -- "SFX", as Blizzard's own code passes: with "Master" the game's sounds can stay silent on Forever.
        result = plays("the warning sound", PlaySound, SOUNDKIT.RAID_WARNING, "SFX")
            and (sound == "game" and "game" or "instead")
    end
    Button.lastSound = { result = result or "refused", at = time() }
end

--- Problems turned up for the first time this session: one sound for a burst of them. Behind a loading
--- screen nobody would hear it, so then it waits for Button.SoundReady.
function Button.Alert()
    if store().Get("sound") == "none" then
        return
    end
    if not soundReady then
        soundDue = true
        return
    end
    local now = GetTime()
    if now - lastSound >= SOUND_GAP then
        lastSound = now
        playSound()
    end
end

--- A loading screen comes (Init.lua): the sound waits until it is gone.
function Button.SoundWait()
    soundReady = false
end

--- The loading screen is gone (Init.lua).
function Button.SoundReady()
    soundReady = true
    if soundDue then
        soundDue = false
        Button.Alert()
    end
end

local SOUND_RESULTS = {
    buzz = "the game says the buzz played",
    game = "the game says its warning sound played",
    instead = "the game would not play the buzz, so its own warning sound played",
    refused = "the game would not play any sound",
}

-- Why nothing can be heard though the game says it plays, or nil.
local function muted()
    if type(GetCVarBool) ~= "function" then
        return nil
    end
    local ok, on = ns.Capture.Try("reading the game's sound setting", GetCVarBool, "Sound_EnableAllSound")
    if ok and on == false then
        return " The game's sound is turned off: see its options, under Audio."
    end
    return nil
end

--- One sentence for /lbug status: the setting, and what the last try did.
function Button.DescribeSound()
    local sound = store().Get("sound")
    if sound == "none" then
        return "sound: off. /lbug sound buzz turns it on."
    end
    local last = Button.lastSound
    local text = "no try yet this session."
    if last then
        text = string.format("last try at %s: %s.", date("%H:%M:%S", last.at), SOUND_RESULTS[last.result])
    end
    return "sound: " .. sound .. ", " .. text .. (muted() or "")
end

--- /lbug sound test: the player's sound now, whatever played just before.
function Button.TestSound()
    if store().Get("sound") ~= "none" then
        playSound()
    end
    return Button.DescribeSound()
end

-- False only when DaylightUI is there and its player turned motion off. Never raises.
local function mayMove()
    local Look = ns.Look
    return not (Look and Look.MotionOn) or Look.MotionOn() ~= false
end

local function light(on)
    if on == (lit ~= nil) then
        return
    end
    if lit == "pulse" then
        pulse:Stop()
    end
    lit = on and (mayMove() and "pulse" or "steady") or nil
    glow:SetAlpha(lit == "steady" and STEADY_LIGHT or 0)
    if lit == "pulse" then
        pulse:Play()
    end
end

--- Asks for the Motion switch again, if the light is on.
function Button.CheckMotion()
    if lit then
        light(false)
        light(true)
    end
end

--- Shows, hides and lights the button. `fresh` is the number of problems just caught for the first
--- time this session.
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
    light(unread > 0 and shown)
    if shown and not wasShown and (fresh or 0) > 0 and mayMove() then
        fade:Play()
    end
    -- The LibDataBroker object's text follows the same count (ADR-0100). Broker.Update never
    -- raises, and the button works without it.
    if ns.Broker then
        ns.Broker.Update()
    end
end

function Button.SetLocked(locked)
    store().Set("locked", locked and true or false)
    say(locked and "button locked." or "button unlocked: drag it to move it.")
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

--- How the light is: nil while dark, "pulse" or "steady", and its texture. For the specs.
function Button.Light()
    return lit, glow
end

--- The unread count the badge shows ("" for none), for the specs.
function Button.BadgeText()
    return badge and badge:GetText() or ""
end
