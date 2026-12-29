-- Our questions to the player, one at a time, in a small window of ours in DaylightUI's look: first which plugin to use
-- when another one does the same work (Core/Rivals.lua, ADR-0124), then which guide (Core/Guides.lua, ADR-0123). Each
-- gives { title, text, answers = { { label, click } or { label, reload } }, later }, or nil. later is "Not now".
-- DaylightUI has a question box, but no call for plugins that opens it. The game's own StaticPopup is not used: what we
-- write into its shared tables can taint Blizzard's own popups.
-- It never shows in a fight, behind a loading screen or while another window asks something, and comes after it.
-- Without a question there is no frame. Escape is "Not now", heard by our own frame: UISpecialFrames is Blizzard's
-- table too. The game lets nobody change which keys a frame passes on in a fight, but the window is gone by then.
-- The game refuses C_UI.Reload from an AddOn, also in a click. So over an answer with reload lies a button of the
-- game's own secure kind, which types /reload in the player's click. It is protected, and so is what it is anchored to:
-- it lets go of our window before a fight locks both. It is unseen, so it is there only while the mouse is on that
-- answer. Else it could lie over a window that covers ours, and a click there would reload the game.
local _, ns = ...

if not ns.me then
    return
end

local Ask = {}
ns.Ask = Ask

local API = ns.API

local WIDTH, PAD, GAP, HIGH = 380, 18, 8, 28
local DOWN = -60 -- a little under the middle of the screen
local QUIET = 4 -- seconds after a login: DaylightUI asks its own questions in the first three

-- Windows of DaylightUI, of Daylight Autoloot and of Glowey's plugins that ask or show something at a login, and tell
-- nobody in another way. API.IsSetupShown tells of DaylightUI's setup guide.
local THEIR_WINDOWS = {
    "DaylightUIAsk",
    "DaylightUITour",
    "DaylightUITourAsk",
    "DaylightUIQuestieChoice",
    "DaylightAutolootConflictsFrame",
    "DaylightAutolootWhatsNewFrame",
    "DaylightAutolootSourceDialog",
    "GloweyClashWindow",
}

local window -- made for the first question
local question -- the one the window shows
local events -- listens while there is a question
local ticker -- looks once a second for the windows of others, while there is a question
local early = false -- just after a login
local loading = false -- behind a loading screen
local fighting = false -- PLAYER_REGEN_DISABLED comes just before the game's lockdown

--------------------------------------------------------------------------------------------------------------------
-- An answer that reloads the game
--------------------------------------------------------------------------------------------------------------------

local key -- the secure button
local reloads = false -- the last such answer went through

-- Runs in the click, before the reload.
local function beforeReload(answer)
    local ok, done = ns.Try(answer.reload)
    reloads = ok and done == true
end

-- Runs in the click, after it. The game reloads when the click is over. If it does not, the player has to.
local function afterReload()
    if reloads then
        C_Timer.After(1, function()
            ns.Say("Type /reload to finish.")
        end)
    end
    ns.Try(Ask.Follow)
    ns.RefreshPage()
end

local setKey

local function buildKey()
    key = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    key:Hide()
    key:SetFrameStrata("FULLSCREEN_DIALOG") -- one above the window's
    key:RegisterForClicks("LeftButtonUp")
    key:SetAttribute("type", "macro")
    key:SetAttribute("useOnKeyDown", false) -- else a setting of the player's may ignore the click
    key:SetScript("PreClick", function(self)
        beforeReload(self.button.answer)
        self:SetAttribute("macrotext", reloads and "/reload" or nil)
    end)
    key:SetScript("PostClick", afterReload)
    for _, script in ipairs({ "OnEnter", "OnLeave", "OnMouseDown", "OnMouseUp" }) do
        key:SetScript(script, function(self, ...) -- the button under it still looks alive
            local run = self.button:GetScript(script)
            if run then
                ns.Try(run, self.button, ...)
            end
            if script == "OnLeave" then
                setKey(nil)
            end
        end)
    end
end

-- Lays the key over this button, or takes it away.
function setKey(button)
    if not button and not (key and key:IsShown()) then
        return
    end
    ns.AfterFight("reload key", function()
        if not key then
            buildKey()
        end
        key:Hide()
        key:ClearAllPoints()
        if button then
            key.button = button
            key:SetAllPoints(button)
            key:Show()
        end
    end)
end

--------------------------------------------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------------------------------------------

-- The mouse comes to an answer: only now, so nothing covers it. The key then takes the mouse from the button, which
-- hears that as OnLeave.
local function onEnter(self)
    if self.answer.reload and not (key and key:IsShown()) then
        setKey(self)
    end
end

local function onLeave()
    if key and key:IsShown() and not key:IsMouseOver() then
        setKey(nil)
    end
end

local function answerRow(i)
    local button = window.buttons[i]
    if not button then
        button = API.Button(window, "", HIGH)
        button:SetScript("OnClick", function(self)
            if self.answer.reload then -- only if the key is not there
                beforeReload(self.answer)
                afterReload()
            else
                ns.Try(self.answer.click)
            end
        end)
        button:HookScript("OnEnter", function(self)
            ns.Try(onEnter, self)
        end)
        button:HookScript("OnLeave", function()
            ns.Try(onLeave)
        end)
        window.buttons[i] = button
    end
    return button
end

-- True while DaylightUI or one of its plugins shows a window of its own that the player should answer first.
local function othersAsk()
    if API.IsSetupShown() then
        return true
    end
    for _, name in ipairs(THEIR_WINDOWS) do
        local frame = _G[name]
        if ns.IsFrame(frame) and frame:IsVisible() and frame:GetAlpha() > 0.05 then
            return true
        end
    end
    -- Glowey's plugins tell each other here that one of their windows is up: its name -> true. We only read it.
    if type(DaylightGuides) == "table" then
        for _, up in pairs(DaylightGuides) do
            if up then
                return true
            end
        end
    end
    return false
end

local function onKey(self, pressed)
    if InCombatLockdown() then
        return
    end
    -- All keys but Escape go on to the game. So does Escape while a window of theirs is up, until ours makes way.
    local forUs = pressed == "ESCAPE" and not othersAsk()
    self:SetPropagateKeyboardInput(not forUs)
    if forUs then
        ns.Try(question.later)
    end
end

local function build()
    window = CreateFrame("Frame", nil, UIParent)
    window.buttons = {}
    window:Hide()
    window:SetFrameStrata("FULLSCREEN") -- DaylightUI's options are in DIALOG, and the page there opens this
    window:SetToplevel(true)
    window:SetWidth(WIDTH)
    window:SetPoint("CENTER", UIParent, "CENTER", 0, DOWN)
    window:SetClampedToScreen(true)
    window:EnableMouse(true)
    API.Skin(window, { window = true })
    window.title = API.Text(window, "title", "LEFT")
    window.title:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -PAD)
    window.text = API.Text(window, "body", "LEFT")
    window.text:SetWordWrap(true)
    window.text:SetWidth(WIDTH - 2 * PAD)
    window.text:SetPoint("TOPLEFT", window.title, "BOTTOMLEFT", 0, -GAP)
    window.later = API.Button(window, "Not now", HIGH)
    window.later:SetScript("OnClick", function()
        ns.Try(question.later)
    end)
    window:EnableKeyboard(false)
    window:SetScript("OnKeyDown", onKey)
end

local function heightOf(text, fallback)
    local height = text:GetStringHeight()
    return ns.IsNumber(height) and height > 0 and height or fallback
end

local function show()
    if not window then
        build()
    end
    window.title:SetText(question.title)
    window.text:SetText(question.text)
    local y = PAD + heightOf(window.title, 18) + GAP + heightOf(window.text, 52) + 2 * GAP
    local function put(button)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", window, "TOPLEFT", PAD, -y)
        button:SetPoint("TOPRIGHT", window, "TOPRIGHT", -PAD, -y)
        y = y + HIGH + GAP
    end
    setKey(nil) -- the mouse brings it back
    for i, answer in ipairs(question.answers) do
        local button = answerRow(i)
        button.answer = answer
        button.text:SetText(answer.label)
        button:Show()
        put(button)
    end
    for i = #question.answers + 1, #window.buttons do
        window.buttons[i]:Hide()
    end
    y = y + GAP
    put(window.later)
    window:SetHeight(y - GAP + PAD)
    window:Show()
    window:Raise()
    window:SetPropagateKeyboardInput(true)
    -- If the game did not take that, the frame would swallow every key.
    window:EnableKeyboard(window:GetPropagateKeyboardInput() == true)
end

local function hide()
    if window and window:IsShown() then
        setKey(nil)
        window:EnableKeyboard(false)
        window:Hide()
    end
end

--------------------------------------------------------------------------------------------------------------------
-- When it shows
--------------------------------------------------------------------------------------------------------------------

local function blocked()
    return early or loading or fighting or InCombatLockdown() or othersAsk()
end

-- Once a second. A window that shows is left as it is: the player may be clicking it.
local function look()
    if blocked() then
        hide()
    elseif question and not (window and window:IsShown()) then
        show()
    end
end

local function onEvent(_, event)
    if event == "LOADING_SCREEN_ENABLED" then
        loading = true
    elseif event == "LOADING_SCREEN_DISABLED" then
        loading = false
        if early then
            C_Timer.After(QUIET, function()
                early = false
                ns.Try(Ask.Follow)
            end)
        end
    else
        fighting = event == "PLAYER_REGEN_DISABLED"
    end
    Ask.Follow()
end

local function listen()
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", function(...)
            ns.Try(onEvent, ...)
        end)
        loading = not ns.enabled -- a login or a reload: the loading screen is still up
        early = loading
    end
    for _, event in ipairs({
        "LOADING_SCREEN_ENABLED",
        "LOADING_SCREEN_DISABLED",
        "PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED",
    }) do
        events:RegisterEvent(event)
    end
    ticker = ticker or C_Timer.NewTicker(1, function()
        ns.Try(look)
    end)
end

local function rest()
    if events then
        events:UnregisterAllEvents()
        early, loading, fighting = false, false, false
    end
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
end

--- Shows the question that is due, or takes the window away. Called whenever one of them may have changed.
function Ask.Follow()
    question = ns.Rivals.Question() or ns.Guides.Question()
    if not question then
        rest()
        hide()
        return
    end
    listen()
    if blocked() then
        hide()
    else
        show()
    end
end

--- The window while it shows, else nil. For the specs.
function Ask.Window()
    return window and window:IsShown() and window or nil
end
