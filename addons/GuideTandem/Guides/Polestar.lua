-- Polestar: how to find its guide window, and how the tabs work on it. Its look is in PolestarLook.lua.
-- Polestar has an official Skin API. All else here is internal to it (ADR-0121), so each name is checked each time.
local _, ns = ...

if not ns.me then
    return
end

local guide = ns.Guides.Add({ id = "polestar", label = "Polestar", folders = { "Polestar" }, tested = false })

local Polestar = { guide = guide }
ns.Polestar = Polestar -- for its two look files only

local has, isFrame = ns.Has, ns.IsFrame

--- Polestar's own table, when it can read and save its settings. nil and a line for the page otherwise.
function Polestar.Find()
    local polestar = _G.Polestar
    if type(polestar) ~= "table" then
        return nil, "Polestar is not running. Turn it on in the AddOn list."
    elseif not has(polestar, "Get", "Set", "On", "Off") then
        return nil, "This version of Polestar is not supported. Update Polestar."
    end
    return polestar
end

--- Polestar's Skin API, version 2 or later. nil and a line for the page otherwise.
function Polestar.Theme()
    local polestar, why = Polestar.Find()
    if not polestar then
        return nil, why
    end
    local theme = polestar.Theme
    if
        not has(theme, "RegisterSkin", "SkinId", "Refresh")
        or type(theme.API_VERSION) ~= "number"
        or theme.API_VERSION < 2
    then
        return nil, "This version of Polestar cannot take a skin from another AddOn. Update Polestar."
    end
    return theme, polestar
end

--------------------------------------------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------------------------------------------

local tabs = {}
guide.tabs = tabs

local hiding = false -- we have hidden the guide
local stepsAsked = false -- the player opened the list of all steps while Quests was up
local turning = false -- we open or close that list
local sized -- the window's height while Quests is up
local hooked = {} -- buttons that have our hook

--- The window: what the contract asks for, and polestar, GF, body, foot, strip and nav for this file.
function tabs.Find()
    local polestar, why = Polestar.Find()
    if not polestar then
        return nil, why
    end
    local GF = type(polestar.UI) == "table" and polestar.UI.GuideFrame
    if not has(GF, "Layout") then
        return nil, "This version of Polestar is not supported. Update Polestar."
    end
    local frame, parts = GF.frame, GF.parts
    if frame == nil then
        return nil -- Polestar makes it at login
    end
    if
        not isFrame(frame)
        or type(parts) ~= "table"
        or not (isFrame(parts.view) and isFrame(parts.foot) and isFrame(parts.strip) and isFrame(parts.nav))
    then
        return nil, "Polestar's guide window is not the one we know. Update Polestar or this AddOn."
    end
    return {
        frame = frame,
        parts = { frame, parts.view, parts.foot },
        polestar = polestar,
        GF = GF,
        body = parts.view,
        foot = parts.foot,
        strip = parts.strip,
        nav = parts.nav,
    }
end

function tabs.Conflict(window)
    if window.polestar.UIParent and window.frame:GetParent() ~= window.polestar.UIParent then
        return "Another AddOn has moved Polestar's window into a frame of its own. Turn that off to use tabs here."
    end
    return nil
end

local function option(window, path)
    return window.polestar.Get(path)
end

-- Super compact: Polestar's window without its bars and its ground.
function tabs.Folded(window)
    if has(window.GF, "Minimal") then
        return window.GF.Minimal() == true
    end
    return option(window, "ui.minimal") == true
end

-- The height of Polestar's two bars that show now, and its room for docked action buttons.
local function bars(window)
    local height = 0
    for _, bar in ipairs({ window.strip, window.nav }) do
        if bar:IsShown() then
            height = height + bar:GetHeight()
        end
    end
    local dockRoom = window.frame.psDock
    return height, ns.IsNumber(dockRoom) and dockRoom or 0
end

-- The tallest the window may be.
local function cap(window)
    local height
    if has(window.GF, "CapHeight") then
        height = window.GF.CapHeight()
    end
    if ns.IsNumber(height) then
        return height
    end
    local share = option(window, "ui.maxHeight")
    share = ns.IsNumber(share) and share or 0.5
    return UIParent:GetHeight() * UIParent:GetEffectiveScale() * share / window.frame:GetEffectiveScale()
end

function tabs.Area(window)
    local height, dockRoom = bars(window)
    return option(window, "ui.barsBottom") and 0 or height, cap(window) - height - dockRoom
end

function tabs.Fit(window, want, least)
    local frame = window.frame
    local height, dockRoom = bars(window)
    if option(window, "ui.heightMode") == "fixed" then
        want = cap(window)
    else
        want = math.min(cap(window), height + want + dockRoom)
        want = math.max(want, height + least + dockRoom)
    end
    if not ns.MayMove(frame) or (option(window, "ui.growUp") and InCombatLockdown()) then
        -- Growing upward its foot stays, so another height would move the list away from its item buttons.
        want = frame:GetHeight()
    end
    sized = want
    if math.abs(frame:GetHeight() - want) > 0.5 then
        frame:SetHeight(want)
    end
end

-- The row stands clear of Polestar's own tabs, which may stick out over and under the window. Under the window when it
-- grows upward.
function tabs.Edges(window)
    local frame, theme = window.frame, Polestar.Theme()
    local over, under
    if theme and has(theme, "GuideReach") then
        over, under = theme.GuideReach(frame)
    end
    return {
        over = frame,
        under = frame,
        overGap = ns.IsNumber(over) and over or 0,
        underGap = ns.IsNumber(under) and under or 0,
        prefer = option(window, "ui.growUp") == true and "under" or "over",
    }
end

-- Polestar's buttons over its rows go when the rows go.
local function refreshNames(window)
    local names = window.polestar.UI.NameTargets
    if has(names, "Refresh") then
        names.Refresh()
    end
end

function tabs.HideGuide(window)
    for _, part in ipairs({ window.body, window.foot }) do
        if part:IsShown() and ns.MayMove(part) then
            part:Hide()
        end
    end
    if not hiding then
        hiding = true
        refreshNames(window)
    end
end

function tabs.ShowGuide(window)
    hiding, sized = false, nil
    local steps = window.polestar.UI.StepList
    local again = stepsAsked and steps.On()
    stepsAsked, turning = false, true
    if again then
        steps.Toggle(false) -- it takes the window's height when it opens: the guide's, not the quest list's
    end
    window.body:Show()
    window.GF.Layout() -- the progress bar, the height and the rows' buttons
    if again then
        steps.Toggle(true)
    end
    turning = false
end

--------------------------------------------------------------------------------------------------------------------
-- Following Polestar
--------------------------------------------------------------------------------------------------------------------

-- A click on the guide that is already open changes nothing in Polestar, so its buttons are hooked too. Each of
-- Polestar's tab styles has buttons of its own, made when they are first needed.
local function hookButtons(buttons)
    for _, button in ipairs(buttons) do
        if button.psIndex and not hooked[button] then
            hooked[button] = true
            button:HookScript(
                "OnClick",
                guide.GuardTabs(function(_, mouse)
                    if mouse == "LeftButton" then
                        guide.Open()
                    end
                end)
            )
        end
    end
end

local function hookStrip(window)
    hookButtons({ window.strip:GetChildren() })
    local styles = has(window.GF, "TabStyleFrames") and window.GF.TabStyleFrames()
    for _, name in ipairs({ "edge", "side" }) do
        local style = type(styles) == "table" and styles[name]
        if type(style) == "table" and type(style.tabs) == "table" then
            hookButtons(style.tabs)
        end
    end
end
tabs.Placed = hookStrip

-- Polestar's list of all steps lies in the body, which Quests hides. So a click on the step number, on All steps or in
-- the menu brings Guide with that list, also when the list was open there before: the player could not see it. In a
-- fight Guide comes after it.
local function hookStepList(window)
    local steps = window.polestar.UI.StepList
    if not has(steps, "Toggle", "On") then
        return
    end
    -- hook-reason: no message says that the player opened the list of steps
    hooksecurefunc(
        steps,
        "Toggle",
        guide.GuardTabs(function(want)
            if turning or want == false or guide.Tab() ~= "quests" then
                return
            elseif want == nil and not steps.On() then
                steps.Toggle(true) -- it was open, unseen, and this click has closed it
                return -- our own call has run this hook again
            end
            stepsAsked = true
            guide.Open()
        end)
    )
end

function tabs.Hook(window)
    local frame, GF, guard = window.frame, window.GF, guide.GuardTabs
    -- hook-reason: no message says that Polestar laid its window out; the hook is on its table, not on a frame
    hooksecurefunc(
        GF,
        "Layout",
        guard(function()
            if not guide.IsHost() then
                return
            end
            local placed = guide.Tab() ~= nil
            if tabs.Folded(window) == placed then -- super compact came or went
                guide.Changed()
            elseif placed then
                guide.Moved()
                hookStrip(window)
            end
        end)
    )
    if has(GF, "RenderTabStyle") then
        -- hook-reason: a new guide's button is made here, without a layout
        hooksecurefunc(
            GF,
            "RenderTabStyle",
            guard(function()
                if guide.Tab() then
                    hookStrip(window)
                end
            end)
        )
    end
    hookStepList(window)
    -- Another step than the one the player saw last. New numbers on the same step come with the quest log.
    window.polestar.On(
        "STEP_CHANGED",
        guard(function()
            if guide.Tab() == "quests" then
                guide.News()
            end
        end)
    )
    local engine = window.polestar.Engine
    for _, name in ipairs({ "SelectTab", "OpenTab", "SetGuide", "StartNext" }) do
        if has(engine, name) then
            -- hook-reason: Polestar calls these only when the player picks a guide; its messages come at each step too
            hooksecurefunc(
                engine,
                name,
                guard(function(_, activate)
                    local behind = name == "OpenTab" and activate == false -- a new tab the player did not open
                    if not behind then
                        guide.Open()
                    end
                end)
            )
        end
    end
    if has(GF, "ApplyPosition") then
        -- hook-reason: no message says that the window has moved
        hooksecurefunc(GF, "ApplyPosition", guard(guide.Moved))
    end
    if has(GF, "DragStart", "DragStop") then
        -- hook-reason: the list follows the window while the player drags it, and only then
        hooksecurefunc(
            GF,
            "DragStart",
            guard(function()
                guide.Drag(true)
            end)
        )
        -- hook-reason: the end of that drag
        hooksecurefunc(
            GF,
            "DragStop",
            guard(function()
                guide.Drag(false)
            end)
        )
    end
    frame:HookScript(
        "OnSizeChanged",
        guard(function(self)
            -- Its folding rows set the height too, without a layout.
            if guide.Tab() == "quests" and sized and math.abs(self:GetHeight() - sized) > 0.5 and ns.MayMove(self) then
                self:SetHeight(sized)
            end
        end)
    )
end
