-- RestedXP Guides: how to find its guide window, and how the tabs work on it. Nobody has promised us any of these names
-- (RestedXP 4.11.48), so each is checked. DaylightUI has a skin for RestedXP itself: we add no look.
-- It has two windows. V1 is the default: RXPFrame, with the step list in BottomFrame and the current steps in
-- CurrentStepFrame, outside of it. V2 is another window, made by RXP.v2; the switch between them asks for a reload.
--
-- Three things to know before changing this file:
--   * RestedXP saves the place and the size of its windows at each logout. We never change them.
--   * RXPFrame is never hidden, with V2 neither: RestedXP stops to accept and turn in quests while it is.
--   * Its timer bars have UIParent as their parent, so they lie over all of ours. The list makes room for them.
local _, ns = ...

if not ns.me then
    return
end

local guide = ns.Guides.Add({ id = "restedxp", label = "RestedXP", folders = { "RXPGuides" }, tested = false })

local API = ns.API
local has, isFrame, isNumber = ns.Has, ns.IsFrame, ns.IsNumber

local OTHER = "This version of RestedXP is not supported. Update RestedXP or this AddOn."
local RELOAD = "RestedXP now uses its other window. Type /reload to use tabs here."

local NUMBER_TAB = 5 -- V1: how far the "Step 12" label sticks out over the current steps
local LEAST = 76 -- the list and its padding need this much height

--- RestedXP's own table, and whether its V2 window is chosen. nil and a line for the page when a name is missing; only
--- nil: it has not read its settings yet.
local function find()
    local rxp = _G.RXP
    if type(rxp) ~= "table" or type(rxp.settings) ~= "table" or type(rxp.v2) ~= "table" then
        return nil, OTHER
    end
    local asks = rxp.v2.IsEnabled or rxp.v2.IsGuideWindowEnabled -- the name before 4.11.38
    if type(asks) ~= "function" or not has(rxp, "SortTimers") or not isFrame(rxp.RXPFrame) then
        return nil, OTHER
    elseif type(rxp.settings.profile) ~= "table" then
        return nil
    end
    return rxp, asks(rxp.v2) and true or false
end

--------------------------------------------------------------------------------------------------------------------
-- The look
--------------------------------------------------------------------------------------------------------------------

guide.look = {
    Status = function()
        local where = "under Game window skins, Other addons"
        if not API.IsModuleEnabled("Skins") then
            return "DaylightUI has its own look for RestedXP. Turn on DaylightUI's Game window skins to use it."
        elseif API.GetSetting("Skins", "addonSkins.rxp") == false then
            return "DaylightUI has its own look for RestedXP, and it is off. Its switch is in DaylightUI's options, "
                .. where
                .. "."
        end
        return "DaylightUI itself gives most of RestedXP its look. The switch is in its options, " .. where .. "."
    end,
}

--------------------------------------------------------------------------------------------------------------------
-- The two windows
--------------------------------------------------------------------------------------------------------------------

local tabs = { wait = 60 }
guide.tabs = tabs

local mode -- true: V2. RestedXP builds one of its windows at login, so the first answer counts until a reload

-- What both have in common. body = the step list, steps = the current steps outside the window. More for this file:
-- header, and stepsBelow() = the current steps stand under the window. Only V2 has list = the step list's own table,
-- and close = its close button.
local function describe(rxp, frame, header, body, steps)
    return {
        frame = frame,
        parts = { body, steps },
        strata = "LOW", -- its windows are in the back, behind the screen's other parts
        level = 100,
        panel = true,
        rxp = rxp,
        header = header,
        steps = steps,
        numberTab = 0,
    }
end

local function firstWindow(rxp)
    local frame = rxp.RXPFrame
    local header, body, steps = frame.GuideName, frame.BottomFrame, frame.CurrentStepFrame
    if not (isFrame(header) and isFrame(body) and isFrame(steps)) then
        return nil, OTHER
    end
    local window = describe(rxp, frame, header, body, steps)
    window.numberTab = NUMBER_TAB
    function window.stepsBelow()
        return steps.anchor == "BOTTOM" -- they change sides by themselves at the edge of the screen
    end
    return window
end

local function secondWindow(rxp)
    local v2 = rxp.v2
    local state, player = v2.state, rxp.player
    if
        not has(v2, "SetActiveStepsFrameAnchor")
        or type(state) ~= "table"
        or type(state.player) ~= "table"
        or type(player) ~= "table"
        or player.name == nil
    then
        return nil, OTHER
    end
    local widget, mine = state.guideWindow, state.player[player.name]
    local steps = type(mine) == "table" and mine.activeStepFrame
    if not widget or not steps then
        return nil -- not made yet
    end
    local list = type(widget) == "table" and widget.guideSteps
    if
        type(list) ~= "table"
        or type(steps) ~= "table"
        or not (isFrame(widget.frame) and isFrame(widget.upperFrame) and isFrame(list.frame) and isFrame(steps.frame))
    then
        return nil, OTHER
    end
    local window = describe(rxp, widget.frame, widget.upperFrame, list.frame, steps.frame)
    window.list = list
    window.close = isFrame(widget.closebutton) and widget.closebutton or nil
    function window.stepsBelow()
        return rxp.settings.profile.anchorOrientation == "bottom"
    end
    return window
end

function tabs.Find()
    local rxp, second = find()
    if not rxp then
        return nil, second
    end
    if mode == nil then
        mode = second
    elseif mode ~= second then
        return nil, RELOAD
    end
    if second then
        return secondWindow(rxp)
    end
    return firstWindow(rxp)
end

function tabs.Conflict(window)
    if window.frame:GetParent() ~= UIParent then
        return "Another AddOn has moved RestedXP's window into a frame of its own. Turn that off to use tabs here."
    end
    return nil
end

--------------------------------------------------------------------------------------------------------------------
-- Room and edges, in the window's units
--------------------------------------------------------------------------------------------------------------------

-- How far a frame's edge ("GetTop" or "GetBottom") is under the window's top edge. nil while the game cannot tell.
local function depth(window, part, edge)
    local frame = window.frame
    local top, at = frame:GetTop(), part[edge](part)
    if not (isNumber(top) and isNumber(at)) then
        return nil
    end
    return top - at * part:GetEffectiveScale() / frame:GetEffectiveScale()
end

-- From where to where RestedXP's timer bars reach. nil without any.
local function timers(window)
    local holder = window.rxp.RXPFrame.BarContainer
    local first, last
    for _, bar in pairs(type(holder) == "table" and type(holder.bars) == "table" and holder.bars or {}) do
        if isFrame(bar) and bar:IsVisible() then
            local top, bottom = depth(window, bar, "GetTop"), depth(window, bar, "GetBottom")
            if top and bottom then
                first = math.min(first or top, top)
                last = math.max(last or bottom, bottom)
            end
        end
    end
    return first, last
end

function tabs.Area(window)
    local frame = window.frame
    local top = depth(window, window.header, "GetBottom") or window.header:GetHeight()
    local half = UIParent:GetHeight() * UIParent:GetEffectiveScale() / frame:GetEffectiveScale() / 2
    local first, last = timers(window)
    if first and last > top then
        if first - top >= LEAST then
            return top, first - top -- between the header and the timers
        end
        top = last
    end
    return top, math.max(half, frame:GetHeight() - top)
end

-- The row stands on the side without the current steps, clear of all that sticks out of the window there.
function tabs.Edges(window)
    local frame, steps = window.frame, window.steps
    local height = frame:GetHeight()
    local over, under = depth(window, window.header, "GetTop") or 0, height
    if steps:IsVisible() then
        over = math.min(over, (depth(window, steps, "GetTop") or 0) - window.numberTab)
        under = math.max(under, depth(window, steps, "GetBottom") or 0)
    end
    if window.close and window.close:IsVisible() then -- it sticks out over the corner of V2
        over = math.min(over, depth(window, window.close, "GetTop") or 0)
    end
    local first, last = timers(window)
    if first then
        over, under = math.min(over, first), math.max(under, last)
    end
    return {
        over = frame,
        overGap = math.max(0, -over),
        under = frame,
        underGap = under - height,
        prefer = window.stepsBelow() and "over" or "under",
    }
end

--------------------------------------------------------------------------------------------------------------------
-- Hiding and showing
--------------------------------------------------------------------------------------------------------------------

local wanted = {} -- part -> whether RestedXP would show it now. Empty while the guide shows
local ours = false -- this Show or Hide is ours, not RestedXP's

local function put(part, method)
    ours = true
    ns.Try(part[method], part)
    ours = false
end

function tabs.HideGuide(window)
    for _, part in ipairs(window.parts) do
        if wanted[part] == nil then
            wanted[part] = part:IsShown()
        end
        if part:IsShown() and ns.MayMove(part) then
            put(part, "Hide")
        end
    end
end

-- V2 fits its scroll bar right after it has shown the list. With Quests up the list is hidden again by then, so the
-- bar goes away, and without it the mouse wheel does nothing. The list may be back at its top too. So once more, as
-- RestedXP does when it opens the list: the bar, then the current step. Both only scroll. Its UpdateGuideWindow would
-- do it too, but that can write its settings and fold the list.
local function wakeList(list)
    for _, method in ipairs({ "UpdateScrollbar", "ScrollToActive" }) do
        if has(list, method) then
            ns.Try(list[method], list)
        end
    end
end

function tabs.ShowGuide(window)
    for _, part in ipairs(window.parts) do
        local show = wanted[part]
        wanted[part] = nil
        if show then
            put(part, "Show")
            if window.list and part == window.list.frame then
                wakeList(window.list)
            end
        end
    end
end

--------------------------------------------------------------------------------------------------------------------
-- Following RestedXP
--------------------------------------------------------------------------------------------------------------------

-- RestedXP shows or hides a part we have hidden: that is what we show later. What it shows is hidden again.
local function hookPart(part)
    local function said(shown)
        if ours or wanted[part] == nil then
            return
        end
        wanted[part] = shown
        if shown and guide.Tab() == "quests" then
            guide.Moved()
        end
    end
    -- hook-reason: only the call itself tells what RestedXP wants of a part that we have hidden
    hooksecurefunc(
        part,
        "Show",
        guide.GuardTabs(function()
            said(true)
        end)
    )
    -- hook-reason: as above
    hooksecurefunc(
        part,
        "Hide",
        guide.GuardTabs(function()
            said(false)
        end)
    )
    -- hook-reason: as above
    hooksecurefunc(
        part,
        "SetShown",
        guide.GuardTabs(function(_, shown)
            said(shown and true or false)
        end)
    )
end

-- RestedXP confirms a new home and a resurrection at the spirit healer for the player, from an OnUpdate script of the
-- step. Hidden frames get no OnUpdate, so such a step needs the Guide tab.
local function stepWaits(window)
    local active = window.rxp.RXPFrame.activeSteps
    for _, step in ipairs(type(active) == "table" and active or {}) do
        for _, element in ipairs(type(step.elements) == "table" and step.elements or {}) do
            if isFrame(element.frame) and element.frame:GetScript("OnUpdate") then
                return true
            end
        end
    end
    return false
end

local function watchSteps(window)
    local look = ns.NextFrame(guide.GuardTabs(function()
        if guide.Tab() == "quests" and stepWaits(window) then
            guide.Open(true)
        end
    end))
    local events = CreateFrame("Frame")
    events:SetScript(
        "OnEvent",
        guide.GuardTabs(function()
            if guide.Tab() == "quests" then
                look() -- in the next frame: RestedXP may hear the same event after us
            end
        end)
    )
    events:RegisterEvent("CONFIRM_BINDER")
    events:RegisterEvent("CONFIRM_XP_LOSS")
    events:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
end

function tabs.Hook(window)
    local frame, guard = window.frame, guide.GuardTabs
    local moved = guard(function()
        if guide.Tab() then
            guide.Moved()
        end
    end)
    for _, part in ipairs(window.parts) do
        hookPart(part)
    end
    frame:HookScript("OnSizeChanged", moved)
    window.steps:HookScript("OnSizeChanged", moved)

    -- hook-reason: the end of each layout of its timers, and in V1 of the current steps too
    hooksecurefunc(window.rxp, "SortTimers", moved)
    if mode then
        -- hook-reason: the current steps went to another side of the V2 window
        hooksecurefunc(window.rxp.v2, "SetActiveStepsFrameAnchor", moved)
    end

    local soon = ns.NextFrame(moved)
    for _, name in ipairs({ "SetPoint", "SetScale" }) do
        -- hook-reason: no message says that RestedXP has moved or scaled its window, as another profile of it does
        hooksecurefunc(
            frame,
            name,
            guard(function()
                if guide.Tab() then
                    soon()
                end
            end)
        )
    end

    -- hook-reason: the list follows the window while the player drags it, and only then
    hooksecurefunc(
        frame,
        "StartMoving",
        guard(function()
            guide.Drag(true)
        end)
    )
    -- RestedXP keeps the new height at the end only if its step list shows then. One thing stays different: V2 has
    -- looked if the list shows before this call, so a window made too low does not turn the list off.
    -- hook-reason: the Guide tab opens for it
    hooksecurefunc(
        frame,
        "StartSizing",
        guard(function()
            guide.Open()
            guide.Drag(true)
        end)
    )
    -- hook-reason: the end of both
    hooksecurefunc(
        frame,
        "StopMovingOrSizing",
        guard(function()
            guide.Drag(false)
        end)
    )
    watchSteps(window)
end
