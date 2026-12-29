-- Azeroth Pilot Reloaded: the tabs on the window with its current step, and its panels in DaylightUI's look. Written
-- from its source at version 7.10.0 and never tried in the game. It promises none of these names, so each is checked.
--
-- What to know before a change:
--   CurrentStepScreenPanel stays 30 high, and its place and width are saved: we never hide, move or size it. What
--   looks like the window is a frame behind it, contentBackdrop, whose height is free and never saved.
--   Over the window stands its header. The two arrows and the progress bar hang from that into the window's top 30.
--   Item and target buttons are secure children of the step's rows, so the frame that holds the rows is locked in a
--   fight. They are kept for later steps, so it can stay locked on a step without one.
--   The optional quests and the list with the order of quests are windows of their own that hang under this one, if
--   the player has them so ("snapped"). Each time it lays itself out it puts its heights and these windows right.
--   Folding calls its own work first and sets "collapsed" last.
--   APR.settings.profile holds the player's saved settings, and is there only after it has started: only read here.
local _, ns = ...

if not ns.me then
    return
end

local guide = ns.Guides.Add({ id = "apr", label = "Azeroth Pilot Reloaded", folders = { "APR" }, tested = false })

local API, me, Paint = ns.API, ns.me, ns.Paint
local has, isFrame, isNumber = ns.Has, ns.IsFrame, ns.IsNumber

local UNKNOWN = "This version of Azeroth Pilot Reloaded is not the one we know. Update it or this AddOn."
local WAIT = 30 -- seconds to look for its window after login

-- Its settings once it has started, else nil.
local function profileOf(apr)
    local settings = type(apr) == "table" and apr.settings
    local profile = type(settings) == "table" and settings.profile
    return type(profile) == "table" and profile or nil
end

--------------------------------------------------------------------------------------------------------------------
-- The tabs
--------------------------------------------------------------------------------------------------------------------

local tabs = { wait = WAIT }
guide.tabs = tabs

local busy = false -- it is we who show, hide or size something
local tookFillers = false -- the optional quests are away because of us
local tookOrder = false -- the order list too
local lastUnder, lastBottom -- what the row or a companion under the window was last put by

-- Runs one of our own changes, so that our hooks know it. An error ends that too.
local function own(fn, ...)
    local was = busy
    busy = true
    local ok, message = ns.Try(fn, ...)
    busy = was
    if not ok then
        error(message, 0)
    end
end

--- The window: what the contract asks for, and its pieces for this file. nil and a line for the page when a name is
--- missing; only nil until Azeroth Pilot Reloaded has started.
function tabs.Find()
    local apr = _G.APR
    local profile = profileOf(apr)
    if not profile then
        return nil
    end
    local root, holder, header = _G.CurrentStepScreenPanel, _G.CurrentStepFrame_StepHolder, _G.CurrentStepFrameHeader
    local optional, order = _G.FillersScreenPanel, _G.QuestOrderListPanel
    local step, fillers = apr.currentStep, apr.fillersFrame
    if
        not (isFrame(root) and isFrame(holder) and isFrame(header) and isFrame(optional) and isFrame(order))
        or not isFrame(header.MinimizeButton)
        or not has(step, "UpdatePanelHeight")
        or not isFrame(step.contentBackdrop)
        or type(step.layout) ~= "table"
        or not isNumber(step.layout.topOffset)
        or not has(fillers, "Hide", "Show", "RefreshFillersFrame")
        or not has(apr, "RefreshSnappedFrames")
    then
        return nil, UNKNOWN
    end
    local parts = { holder, step.contentBackdrop } -- not the window itself, which its secure children lock
    if profile.fillersFrameSnapToCurrentStep then
        parts[#parts + 1] = optional
    end
    if profile.questOrderListSnapToCurrentStep then
        parts[#parts + 1] = order
    end
    return {
        frame = root,
        parts = parts,
        apr = apr,
        profile = profile,
        holder = holder,
        header = header,
        ground = step.contentBackdrop,
        step = step,
        top = step.layout.topOffset,
        fillers = fillers,
        optional = optional,
        order = order,
    }
end

-- Down to the end of the screen, but no more than half of it.
function tabs.Area(window)
    local root = window.frame
    local most = UIParent:GetHeight() * UIParent:GetEffectiveScale() / root:GetEffectiveScale() / 2
    local edge = root:GetTop()
    if isNumber(edge) then
        most = math.min(most, edge - window.top)
    end
    return window.top, most
end

function tabs.Folded(window)
    return window.frame.collapsed == true
end

-- In a fight it hides the optional quests by their opacity, so that counts too.
local function seen(frame)
    return isFrame(frame) and frame:IsShown() and frame:GetAlpha() > 0
end

-- The lowest of the windows that hang under this one. From the top: its ground, a timer, the optional quests, and the
-- order list.
local function lowest(window)
    local profile = window.profile
    if profile.questOrderListSnapToCurrentStep and seen(window.order) then
        return window.order
    elseif profile.fillersFrameSnapToCurrentStep and seen(window.optional) then
        return window.optional
    elseif profile.afkSnapToCurrentStep and seen(_G.AfkFrameScreen) then
        return _G.AfkFrameScreen
    end
    return window.ground
end

function tabs.Edges(window)
    return { over = window.header:IsShown() and window.header or window.frame, under = lowest(window) }
end

-- Its item button and one target button stand in a row beside the step. More targets are rare, and would only reach
-- DaylightUI's buttons. The same on each step, since DaylightUI's cannot move in a fight.
function tabs.ItemRoom(window, tab, side)
    local onRight = window.profile.currentStepQuestButtonPositionRight == true
    if tab ~= "guide" or side ~= (onRight and "right" or "left") then
        return 0
    end
    local size, gap = window.step.layout.actionButtonSize, window.step.layout.actionButtonGap
    return 2 * ((isNumber(size) and size or 25) + (isNumber(gap) and gap or 5)) + 2
end

-- Its own switch for the optional quests: hidden so they stay hidden, whatever it draws. It is not saved. In a fight
-- it takes away only what can be seen, so this needs no question to the game.
local function hideFillers(window)
    local snapped = window.profile.fillersFrameSnapToCurrentStep
    if snapped and not window.fillers.hiddenByCurrentStep then
        tookFillers = true
        own(window.fillers.Hide, window.fillers)
    elseif not snapped and tookFillers then -- the player gave them a place of their own meanwhile
        tookFillers = false
        own(window.fillers.Show, window.fillers)
    end
end

local function hideOrder(window)
    local order = window.order
    if window.profile.questOrderListSnapToCurrentStep and order:IsShown() and ns.MayMove(order) then
        tookOrder = true
        own(order.Hide, order)
    end
end

-- The window's ground stays: it is the ground of the quest list now.
function tabs.HideGuide(window)
    if window.holder:IsShown() and ns.MayMove(window.holder) then
        own(window.holder.Hide, window.holder)
    end
    hideFillers(window)
    hideOrder(window)
end

function tabs.ShowGuide(window)
    local fillers, order = tookFillers, tookOrder
    tookFillers, tookOrder, lastUnder = false, false, nil
    if tabs.Folded(window) then
        return -- unfolded, it shows all of its parts again
    end
    if ns.MayMove(window.holder) then
        own(window.holder.Show, window.holder)
    end
    if fillers then
        own(window.fillers.Show, window.fillers)
    end
    if order and ns.MayMove(window.order) then
        own(window.order.Show, window.order)
    end
    own(window.step.UpdatePanelHeight, window.step)
    own(window.apr.RefreshSnappedFrames, window.apr)
    if InCombatLockdown() and ns.MayMove(window.ground) then -- both calls wait for the end of a fight
        local height = window.step.FrameHeight
        window.ground:SetHeight(math.max(window.top, isNumber(height) and height or 0))
    end
end

function tabs.Fit(window, want)
    local ground, height = window.ground, window.top + want
    if tabs.Folded(window) or math.abs(ground:GetHeight() - height) < 0.5 or not ns.MayMove(ground) then
        return
    end
    own(ground.SetHeight, ground, height)
    if not InCombatLockdown() then
        own(window.apr.RefreshSnappedFrames, window.apr) -- a timer under the window goes under the list
    end
end

function tabs.Hook(window)
    local root, guard = window.frame, guide.GuardTabs

    local soon = ns.NextFrame(guard(function()
        guide.Moved()
    end))

    -- With Guide up its windows come, go and grow under this one. The row or a companion may stand there.
    local lookUnder = ns.NextFrame(guard(function()
        local now = guide.IsHost() and tabs.Find()
        if not now then
            return
        end
        local under = lowest(now)
        local bottom = under:GetBottom()
        if under ~= lastUnder or bottom ~= lastBottom then
            lastUnder, lastBottom = under, bottom
            guide.Moved()
        end
    end))

    -- hook-reason: it gives its ground the height of the step at each drawing, and no message says so
    hooksecurefunc(
        window.step,
        "UpdatePanelHeight",
        guard(function(_, folding)
            if busy or folding == true then -- while it folds, "collapsed" is not set yet
                return
            elseif guide.Tab() == "quests" then
                guide.Moved()
            else
                lookUnder()
            end
        end)
    )
    -- hook-reason: it draws, shows and unsnaps the optional quests here
    hooksecurefunc(
        window.fillers,
        "RefreshFillersFrame",
        guard(function(fillers)
            if busy then
                return
            elseif guide.Tab() ~= "quests" then
                lookUnder()
                return
            end
            local now = tabs.Find()
            local snapped = now and now.profile.fillersFrameSnapToCurrentStep
            if now and (snapped and not fillers.hiddenByCurrentStep or not snapped and tookFillers) then
                guide.Moved()
            end
        end)
    )
    -- hook-reason: the order list shows itself when it has been drawn, some time after the step
    hooksecurefunc(
        window.order,
        "Show",
        guard(function()
            if busy then
                return
            elseif guide.Tab() == "quests" then
                guide.Moved()
            else
                lookUnder()
            end
        end)
    )
    -- hook-reason: an order list that is turned off meanwhile must not come back with the Guide tab
    hooksecurefunc(
        window.order,
        "Hide",
        guard(function()
            if not busy then
                tookOrder = false
                lookUnder()
            end
        end)
    )
    -- hook-reason: it shows its steps again when it unfolds or is put back to its first place
    hooksecurefunc(
        window.holder,
        "Show",
        guard(function()
            if busy then
                return
            elseif guide.Tab() == "quests" then
                guide.Moved()
            elseif not guide.Tab() then
                guide.Changed()
            end
        end)
    )
    window.header.MinimizeButton:HookScript(
        "OnClick",
        guard(function()
            guide.Changed()
        end)
    )
    for _, method in ipairs({ "SetPoint", "SetScale" }) do
        -- hook-reason: its options move and scale the window, and no message says so
        hooksecurefunc(root, method, soon)
    end
    root:HookScript(
        "OnSizeChanged", -- the player pulls it wider
        guard(function()
            guide.Moved()
        end)
    )
    if has(root, "StartMoving", "StopMovingOrSizing") then
        local dragging = false
        -- hook-reason: the list follows the window while the player drags it, and only then
        hooksecurefunc(
            root,
            "StartMoving",
            guard(function()
                if guide.Tab() then
                    dragging = true
                    guide.Drag(true)
                end
            end)
        )
        -- hook-reason: the end of that drag
        hooksecurefunc(
            root,
            "StopMovingOrSizing",
            guard(function()
                if dragging then
                    dragging = false
                    guide.Drag(false)
                end
            end)
        )
    end
end

--------------------------------------------------------------------------------------------------------------------
-- The look. Not through its own list of skins: one of those changes all of its windows, and never goes away again.
--------------------------------------------------------------------------------------------------------------------

local look = {}
guide.look = look
look.desc = "The panels of Azeroth Pilot Reloaded use your DaylightUI font, border and background. "
    .. "Its text sizes, text colors and buttons stay. Its own background color and opacity do nothing while this is on."

-- Its panels by their global names, and their headers. The window's own ground has no name, so it is looked up.
local PANELS = {
    FillersScreenPanel = "FillersFrameHeader",
    QuestOrderListPanel = "QuestOrderListFrame_StepHolderHeader",
    AfkFrameScreen = false,
    PartyScreenPanel = "PartyFrameHeader",
    HeirloomPanel = "HeirloomFrameHeader",
    BuffFrameScreen = "BuffFrameHeader",
}
-- What it calls the texts on them.
local SCOPES = {
    currentStep = true,
    fillers = true,
    questOrderList = true,
    afk = true,
    party = true,
    heirloom = true,
    buff = true,
}

local lookOn = false -- the switch
local dressed = false -- our look is on its panels
local problem -- a line for the page
local lookHooked = false
local stopAwait, listener
local arts = {} -- the art of a header -> the opacity it had
local sized = {} -- panels that have our hook on their size

local function groundOf()
    local step = _G.APR.currentStep
    return type(step) == "table" and step.contentBackdrop or nil
end

local function isPanel(frame)
    return frame == groundOf() or isFrame(frame) and PANELS[frame:GetName() or ""] ~= nil
end

-- A folded panel is one pixel high, or gets a color that cannot be seen. There DaylightUI's shell goes too.
local function dressPanel(panel)
    local color = panel.aprPanelColor
    local clear = type(color) == "table" and color[4] == 0
    Paint.Shell(panel):SetShown(not clear and panel:GetHeight() > 2)
    if has(panel, "SetBackdropColor", "SetBackdropBorderColor") then
        panel:SetBackdropColor(0, 0, 0, 0)
        if panel.aprTrackerBackdrop then -- it wears the border of a quest tracker, which comes back with its color
            panel:SetBackdropBorderColor(0, 0, 0, 0)
        end
    end
    if not sized[panel] then
        sized[panel] = true
        panel:HookScript(
            "OnSizeChanged",
            guide.GuardLook(function()
                if dressed then
                    dressPanel(panel)
                end
            end)
        )
    end
end

local function eachPanel(fn)
    local ground = groundOf()
    if isFrame(ground) then
        fn(ground)
    end
    for name in pairs(PANELS) do
        if isFrame(_G[name]) then
            fn(_G[name])
        end
    end
end

local function dressHeader(name)
    local header = name and _G[name]
    local art = isFrame(header) and header.Background
    if has(art, "GetAlpha", "SetAlpha") then
        if arts[art] == nil then
            arts[art] = art:GetAlpha()
        end
        art:SetAlpha(0)
    end
end

-- It gives all of its texts their font again, which our hook changes while the look is on. Its rows get other heights
-- then, so not in a fight.
local function drawTexts()
    ns.AfterFight("texts:apr", function()
        if has(_G.APR, "RefreshTextAppearance") then
            _G.APR:RefreshTextAppearance()
        end
    end)
end

-- These stay until a reload, and do nothing while the look is off.
local function hookLook()
    if lookHooked then
        return
    end
    lookHooked = true
    -- hook-reason: it colors its panels again at each drawing and when they fold
    hooksecurefunc(
        _G.APR,
        "SetPanelColor",
        guide.GuardLook(function(_, frame)
            if dressed and isPanel(frame) then
                dressPanel(frame)
            end
        end)
    )
    -- hook-reason: it gives a text its font here, and then measures the row by it
    hooksecurefunc(
        _G.APR,
        "ApplyTextStyle",
        guide.GuardLook(function(_, text, scope, options)
            local font = dressed and SCOPES[scope] and Paint.Font()
            if not font or not has(text, "GetFont", "SetFont") then
                return
            end
            local _, size, flags = text:GetFont()
            if not isNumber(size) then
                return
            end
            text:SetFont(font, size, flags or "")
            if type(options) == "table" and type(options.onApplied) == "function" then
                options.onApplied(text)
            end
        end)
    )
end

local function dress()
    local apr = _G.APR
    if
        not has(apr, "SetPanelColor", "ApplyTextStyle", "RefreshTextAppearance", "GetThemeStyle")
        or not isFrame(groundOf())
    then
        problem = UNKNOWN
    elseif
        apr:GetThemeStyle("currentStep") == "modern"
        or has(apr, "GetSkinProviderName") and apr:GetSkinProviderName("currentStep") ~= nil
    then
        problem = "Azeroth Pilot Reloaded has another theme now, so its look is left alone. "
            .. "Pick the World of Warcraft theme in its options, then type /reload."
    else
        dressed = true
        hookLook()
        eachPanel(dressPanel)
        dressHeader("CurrentStepFrameHeader")
        for _, header in pairs(PANELS) do
            dressHeader(header)
        end
        drawTexts()
    end
    ns.RefreshPage()
end

-- Each panel on its own: one that fails must not keep the others from going back.
local function undress()
    if not dressed then
        return
    end
    dressed = false
    eachPanel(function(panel)
        ns.Try(function()
            local shell = Paint.ShellOf(panel)
            if shell then
                shell:Hide()
            end
            if panel.aprPanelColor then
                _G.APR:SetPanelColor(panel, panel.aprPanelColor)
            end
        end)
    end)
    for art, alpha in pairs(arts) do
        art:SetAlpha(alpha)
        arts[art] = nil
    end
    drawTexts()
end

local function stop()
    if stopAwait then
        stopAwait()
        stopAwait = nil
    end
    if listener then
        API.Off(listener)
        listener = nil
    end
    problem = nil
end

function look.Set(on)
    lookOn = on
    stop()
    if not on then
        undress()
        return
    end
    listener = me.On(
        "StyleChanged",
        guide.GuardLook(function()
            if dressed then
                drawTexts()
            end
        end)
    )
    if profileOf(_G.APR) then
        dress()
        return
    end
    stopAwait = ns.Await(
        function()
            return profileOf(_G.APR) ~= nil
        end,
        WAIT,
        guide.GuardLook(function(found)
            stopAwait = nil
            if found then
                dress()
            else
                problem = "Azeroth Pilot Reloaded has not started. Turn this switch off and on to try again."
                ns.RefreshPage()
            end
        end)
    )
end

function look.Status()
    if problem then
        return problem
    elseif lookOn and not dressed then
        return "Azeroth Pilot Reloaded gets the look when it has started."
    end
    local profile = guide.IsHost() and profileOf(_G.APR)
    if profile and profile.currentStepAttachFrameToQuestLog then
        return "Azeroth Pilot Reloaded is set to stand by the game's quest tracker, which DaylightUI replaces. "
            .. "If its window stands in a wrong place, turn that off in its options."
    end
    return nil
end
