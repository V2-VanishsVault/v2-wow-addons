-- A small fake of RestedXP Guides 4.11.48 for the specs: both of its guide windows as far as a plugin touches them, its
-- timers, and what it saves. Our own code, written from how the real one behaves; nothing is copied from it. It is
-- strict where RestedXP suffers: a call from outside that moves, sizes, shows or hides one of its windows is an error,
-- and fake.logout() saves their places and sizes as the real one does.
--
--   local RestedXP = dofile("tests/stubs/restedxp.lua")
--   local rxp = RestedXP.install(session, { v2 = true, profile = { anchorOrientation = "bottom" } })
--
-- opts: v2 = its V2 window is chosen; profile = other settings; late = its V2 window is not made until
-- fake.openV2(); noProfile = its settings are not read until fake.readSettings().
-- fake.frame = the window that shows, fake.body and fake.steps = what the tabs hide, fake.refresh() = its main loop
-- after a change of a step, fake.setSteps(height) = the current steps get another height, fake.timer(label) and
-- fake.stopTimer(label), fake.press(what, resize) and fake.release() = the mouse on "header" or "corner",
-- fake.goal(text) = a kill or loot counts for a current step, fake.sees(words) = the player sees them in the guide,
-- fake.list = the V2 step list with its scroll bar and scroll, fake.wheel(delta) = the mouse wheel on it (it scrolls
-- only while the bar shows), fake.close = the V2 close button, fake.move(x, top),
-- fake.logout() -> the saved places and sizes, fake.asRXP(fn) = fn runs as code of RestedXP.
local RestedXP = {}

local WINDOW = {
    "SetPoint",
    "ClearAllPoints",
    "SetSize",
    "SetWidth",
    "SetHeight",
    "SetScale",
    "SetParent",
    "Show",
    "Hide",
    "SetShown",
    "StartMoving",
    "StartSizing",
    "StopMovingOrSizing",
}

local BAR = 16 -- the height of a timer bar

function RestedXP.install(session, opts)
    opts = opts or {}
    local env, world = session.env, session.world
    local CreateFrame, UIParent = env.CreateFrame, env.UIParent
    local fake = { saved = {}, hides = 0 }
    local profile = {
        enableV2Interface = opts.v2 == true,
        anchorOrientation = "top",
        frameHeight = 125,
        v2GuideWindowExpandedHeight = 270,
        windowScale = 1,
        showEnabled = true,
        hideGuideWindow = false,
        lockFrames = false,
    }
    for key, value in pairs(opts.profile or {}) do
        profile[key] = value
    end
    local rxp = {
        settings = { profile = not opts.noProfile and profile or nil },
        player = { name = "Vault" },
        v2 = { state = { player = {} } },
        isHidden = false,
        currentGuide = { steps = {} },
        fake = fake,
    }
    env.RXP = rxp
    world.loaded.RXPGuides = true

    ----------------------------------------------------------------------------------------------------------------
    -- Who may touch the windows
    ----------------------------------------------------------------------------------------------------------------

    local inside = 0
    local function own(fn)
        return function(...)
            inside = inside + 1
            local result = fn(...)
            inside = inside - 1
            return result
        end
    end
    function fake.asRXP(fn)
        return own(fn)()
    end
    local function guard(frame, name)
        frame.StartSizing = function(self)
            self._sizing = true
        end
        for _, method in ipairs(WINDOW) do
            local original = frame[method]
            frame[method] = function(...)
                assert(inside > 0, "RestedXP saves " .. name .. ": nobody else may call " .. method)
                return original(...)
            end
        end
    end
    local function setHeight(frame, height)
        if frame:GetHeight() ~= height then
            frame:SetHeight(height)
            session:script(frame, "OnSizeChanged", frame:GetWidth(), height)
        end
    end
    -- A frame that hangs on others: top() and bottom() give its edges.
    local function hang(frame, top, bottom)
        frame.GetTop = function()
            return top()
        end
        frame.GetBottom = function()
            return bottom()
        end
        frame.GetHeight = function()
            return top() - bottom()
        end
        return frame
    end

    ----------------------------------------------------------------------------------------------------------------
    -- V1
    ----------------------------------------------------------------------------------------------------------------

    local legacy = CreateFrame("Frame", "RXPFrame", UIParent)
    rxp.RXPFrame = legacy
    legacy:SetSize(235, profile.frameHeight or 125)
    legacy:SetPoint("LEFT", UIParent, "LEFT", 0, 35)
    legacy:SetFrameStrata("BACKGROUND")
    legacy:SetScale(profile.windowScale)
    legacy:SetScript("OnShow", function()
        rxp.isHidden = profile.hideGuideWindow
    end)
    legacy:SetScript("OnHide", function()
        rxp.isHidden = true -- it accepts and turns in no quests now
        fake.hides = fake.hides + 1
    end)
    local function from(frame, side, offset)
        return function()
            return frame[side](frame) + offset
        end
    end
    local body = hang(CreateFrame("Frame", nil, legacy), from(legacy, "GetTop", -3), from(legacy, "GetBottom", 14))
    local name = hang(CreateFrame("Frame", nil, legacy), from(legacy, "GetTop", 23), from(legacy, "GetTop", -12))
    local footer = hang(CreateFrame("Frame", nil, legacy), from(legacy, "GetBottom", 20), from(legacy, "GetBottom", 0))
    footer.icon = CreateFrame("Button", nil, footer)
    local steps = CreateFrame("Frame", nil, legacy)
    steps:SetHeight(50)
    steps.anchor = "TOP"
    steps.GetBottom = function(self)
        return self.anchor == "TOP" and name:GetTop() + 2 or legacy:GetBottom() - self:GetHeight()
    end
    steps.GetTop = function(self)
        return self:GetBottom() + self:GetHeight()
    end
    legacy.BottomFrame, legacy.GuideName, legacy.Footer, legacy.CurrentStepFrame = body, name, footer, steps
    legacy.activeSteps = { { elements = { {} } } }
    legacy.BarContainer = CreateFrame("Frame", nil, legacy)
    legacy.BarContainer.bars = {}
    guard(legacy, "RXPFrame")

    local function second()
        return rxp.settings.profile and rxp.settings.profile.enableV2Interface
    end
    function rxp.v2.IsEnabled()
        return second()
    end

    body.UpdateFrame = own(function()
        if second() then
            return
        end
        if body:GetHeight() < 30 then
            body:Hide()
            if legacy:GetHeight() < 28 then
                setHeight(legacy, 28)
            end
        elseif rxp.currentGuide.hidewindow then
            if legacy:GetHeight() > 50 then
                profile.frameHeight = legacy:GetHeight()
            end
            setHeight(legacy, 28)
            body:Hide()
        elseif not body:IsShown() then
            if profile.frameHeight then
                setHeight(legacy, math.max(profile.frameHeight, 50))
            end
            body:Show()
        end
    end)
    steps.UpdateText = own(function()
        if second() then
            steps:Hide()
        else
            steps:Show()
        end
    end)
    legacy.SetStepFrameAnchor = own(function()
        if second() then
            rxp.v2:SetActiveStepsFrameAnchor()
            return
        end
        local top = profile.anchorOrientation == "top"
        steps.anchor = top and "TOP" or "BOTTOM"
        if top and steps:GetTop() * legacy:GetScale() > UIParent:GetHeight() then
            steps.anchor = "BOTTOM"
        elseif not top and steps:GetBottom() < 0 then
            steps.anchor = "TOP"
        end
        rxp:SortTimers()
    end)

    ----------------------------------------------------------------------------------------------------------------
    -- V2
    ----------------------------------------------------------------------------------------------------------------

    local v2 = rxp.v2
    local widget, active -- its window and its current steps

    function fake.openV2()
        own(function()
            local frame = CreateFrame("Frame", nil, UIParent)
            frame:SetFrameStrata("BACKGROUND")
            frame:SetFrameLevel(100)
            frame:SetSize(265, 52)
            frame:SetPoint("LEFT", UIParent, "LEFT", 0, 35)
            frame:SetScale(profile.windowScale)
            local upper = CreateFrame("Frame", nil, frame)
            hang(upper, from(frame, "GetTop", 0), from(frame, "GetTop", -36))
            local pane = CreateFrame("Frame", nil, frame)
            local foot = CreateFrame("Frame", nil, pane)
            hang(foot, from(frame, "GetBottom", 16), from(frame, "GetBottom", 0))
            local list = CreateFrame("Frame", nil, pane)
            hang(list, from(frame, "GetTop", -38), from(frame, "GetBottom", 16))
            list:Hide()
            local close = hang(CreateFrame("Button", nil, upper), from(frame, "GetTop", 8), from(frame, "GetTop", -16))
            guard(frame, "the V2 window")
            widget = {
                frame = frame,
                upperFrame = upper,
                guideStepsFrame = pane,
                footer = foot,
                closebutton = close,
                guideSteps = {
                    frame = list,
                    rowsHeight = 400,
                    activeOffset = 90,
                    scroll = 0,
                    bar = CreateFrame("Slider", nil, list),
                    Range = function(self)
                        return self.rowsHeight - self.frame:GetHeight()
                    end,
                    -- A hidden list goes to its top and has no bar.
                    UpdateScrollbar = function(self)
                        local fits = self:Range() <= 0
                        if not self.frame:IsShown() or fits then
                            self.scroll = 0
                            self.bar:Hide()
                        else
                            self.bar:Show()
                        end
                    end,
                    ScrollToActive = function(self)
                        if self.activeOffset then
                            self.scroll = math.max(0, math.min(self.activeOffset, self:Range()))
                        end
                    end,
                },
            }
            fake.list, fake.close = widget.guideSteps, close
            v2.state.guideWindow = widget
            env.RXPV2GuideWindow = widget
            legacy:HookScript("OnShow", function()
                if second() and not profile.hideGuideWindow then
                    fake.asRXP(function()
                        frame:Show()
                    end)
                end
            end)
            legacy:HookScript("OnHide", function()
                if second() then
                    fake.asRXP(function()
                        frame:Hide()
                    end)
                end
            end)
            local boxes = CreateFrame("Frame", nil, legacy) -- so they go with RXPFrame
            boxes:SetFrameStrata("LOW")
            boxes:SetFrameLevel(100)
            boxes:SetHeight(60)
            boxes.GetBottom = function(self)
                return self.below and frame:GetBottom() - 5 - self:GetHeight() or frame:GetTop() + 3
            end
            boxes.GetTop = function(self)
                return self:GetBottom() + self:GetHeight()
            end
            active = { frame = boxes }
            v2.state.player[rxp.player.name] = { activeStepFrame = active }
            for _, part in ipairs({ body, name, footer, steps }) do
                part:Hide()
            end
            v2:UpdateGuideWindow()
            v2:SetActiveStepsFrameAnchor()
            fake.frame, fake.body, fake.steps, fake.header = frame, list, boxes, upper
        end)()
    end

    v2.UpdateGuideWindow = own(function()
        if not second() then
            return
        end
        local list, frame = widget.guideSteps.frame, widget.frame
        local was = list:IsShown()
        local show = rxp.settings:IsStepListShown() and widget.guideSteps.rowsHeight > 0
        setHeight(frame, show and profile.v2GuideWindowExpandedHeight or 52)
        list:SetShown(show)
        if was ~= show then
            rxp:SortTimers()
        end
        widget.guideSteps:UpdateScrollbar()
        if show and not was then
            widget.guideSteps:ScrollToActive()
        end
        frame:SetShown(not profile.hideGuideWindow and profile.showEnabled)
    end)
    v2.SetActiveStepsFrameAnchor = own(function()
        if active then
            active.frame.below = profile.anchorOrientation == "bottom"
        end
    end)

    ----------------------------------------------------------------------------------------------------------------
    -- Settings, timers, the mouse
    ----------------------------------------------------------------------------------------------------------------

    function rxp.settings.IsStepListShown()
        return profile.frameHeight == nil or profile.frameHeight >= 35
    end
    rxp.settings.SetStepListShown = own(function(_, value)
        setHeight(legacy, value and 125 or 10)
        profile.frameHeight = value and 125 or 10
        if second() then
            v2:UpdateGuideWindow()
        end
        fake.refresh()
    end)
    rxp.settings.ToggleActive = own(function()
        profile.showEnabled = not profile.showEnabled
        if active then
            active.frame:SetShown(profile.showEnabled)
        end
        if not profile.hideGuideWindow then
            legacy:SetShown(profile.showEnabled)
        end
        if second() then
            widget.frame:SetShown(profile.showEnabled and not profile.hideGuideWindow)
        end
    end)
    rxp.settings.SetHidden = own(function(_, value)
        profile.hideGuideWindow = value
        legacy:SetShown(not value)
        if second() then
            widget.frame:SetShown(not value)
        end
    end)

    -- Its bars lie on the footer and grow down. In V1 more than one of them stand on the header when the current steps
    -- are below. Their parent is UIParent, so they have another scale than the window.
    rxp.SortTimers = own(function()
        local bars = {}
        for _, bar in pairs(legacy.BarContainer.bars) do
            if bar:IsShown() then
                bars[#bars + 1] = bar
            end
        end
        table.sort(bars, function(a, b)
            return a.label < b.label
        end)
        local up = not second() and steps.anchor == "BOTTOM" and #bars > 1
        for i, bar in ipairs(bars) do
            bar.GetTop = function()
                local scale = profile.windowScale
                if up then
                    return name:GetTop() * scale + i * BAR
                end
                local foot = second() and widget.footer or footer
                return foot:GetTop() * scale - (i - 1) * BAR
            end
            bar.GetBottom = function(self)
                return self:GetTop() - BAR
            end
        end
    end)
    function fake.timer(label)
        local bar = CreateFrame("Frame", nil, UIParent)
        bar.label = label
        legacy.BarContainer.bars[label] = bar
        rxp:SortTimers()
        return bar
    end
    function fake.stopTimer(label)
        legacy.BarContainer.bars[label]:Hide()
        legacy.BarContainer.bars[label] = nil
        rxp:SortTimers()
    end

    fake.refresh = own(function()
        if second() then
            legacy.SetStepFrameAnchor()
            v2:UpdateGuideWindow()
        else
            steps.UpdateText()
            body.UpdateFrame()
            legacy.SetStepFrameAnchor()
        end
    end)
    -- Its main loop does this in a fight too.
    fake.goal = own(function(text)
        fake.steps.words = text
        if not fake.frame:IsProtected() then
            fake.refresh()
        end
        if not fake.steps:IsProtected() then
            fake.steps:Show()
        end
    end)
    function fake.sees(text)
        return fake.steps:IsVisible() and string.find(rawget(fake.steps, "words") or "", text, 1, true) ~= nil
    end
    function fake.wheel(delta)
        local list = fake.list
        if list.bar:IsShown() then
            list.scroll = math.max(0, math.min(list.scroll + delta, list:Range()))
        end
    end
    fake.setSteps = own(function(height)
        setHeight(fake.steps, height)
    end)
    fake.move = own(function(x, top)
        fake.frame:ClearAllPoints()
        fake.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, top)
    end)

    local resizing = false
    fake.press = own(function(what)
        if profile.lockFrames then
            return
        end
        if what == "corner" then
            resizing = true
            fake.frame:StartSizing("BOTTOMRIGHT")
        else
            fake.frame:StartMoving()
        end
    end)
    -- height = what the player has made of the window.
    fake.release = own(function(height)
        fake.frame:StopMovingOrSizing()
        if resizing and height then
            setHeight(fake.frame, height)
            if not second() then
                profile.frameHeight = height
            elseif widget.guideSteps.frame:IsShown() or not rxp.settings:IsStepListShown() then
                profile.v2GuideWindowExpandedHeight = height
            end
        end
        resizing = false
        fake.refresh()
    end)

    function fake.logout()
        for key, frame in pairs({ RXPFrame = legacy, RXPV2GuideWindow = widget and widget.frame }) do
            fake.saved[key] = { frame:GetWidth(), frame:GetHeight(), frame:GetPoint(1) }
        end
        local out = { windows = fake.saved, profile = {} }
        for key, value in pairs(profile) do
            out.profile[key] = value
        end
        return out
    end
    function fake.readSettings()
        rxp.settings.profile = profile
    end

    fake.frame, fake.body, fake.steps, fake.header = legacy, body, steps, name
    if opts.v2 and not opts.late then
        fake.openV2()
    end
    return rxp
end

return RestedXP
