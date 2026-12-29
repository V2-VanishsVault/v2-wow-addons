-- A small fake of Guidelime 6.027's window: our own code, written from how the real one behaves; nothing is copied.
-- Strict where it matters: whoever else moves, sizes, shows or hides its window fails (it saves its place, and the
-- secure buttons on it lock it in a fight), and so does whoever writes its saved settings.
--
--   Boot.start(Harness, { polestar = false, install = Guidelime.install(opts) })
--
-- opts: saved = this character's settings; ongoing = false: no ongoing step now; noGuide = no guide is loaded;
-- closed = the window was closed at the last logout; locked = "window": that is protected; "all": its parts are too;
-- before = fn(game), to spoil something; questie = "late": Questie is not ready, so there is only a line that says to
-- wait until game.lime.questieReady(). game.lime has open, toggle, redraw, search, hover, resize, reset, alpha,
-- scrollBar, buttons, pick, dragSteps: what the player and the game do. game.lime.stepsUnder = what the steps hang on: "title",
-- "pinned", "search" or "window".
local Quests = dofile("tests/stubs/quests.lua")

local Guidelime = {}

local FONT = "Fonts\\ARIALN.TTF"

local DEFAULTS = {
    mainFrameX = 0,
    mainFrameY = 0,
    mainFrameRelative = "RIGHT",
    mainFrameWidth = 350,
    mainFrameHeight = 400,
    mainFrameAlpha = 0.5,
    mainFrameFontSize = 14,
    mainFrameShowScrollBar = true,
    mainFrameShowing = true,
    showTitle = true,
    pinOngoingSteps = "ABOVE",
    showTargetButtons = "LEFT",
    showUseItemButtons = "LEFT",
    currentGuide = "", -- a new character; the specs start with a guide unless they say so
}

local OWN = { "Show", "Hide", "SetSize", "SetWidth", "SetHeight", "SetPoint", "ClearAllPoints", "SetParent" }

function Guidelime.install(opts)
    opts = opts or {}
    return function(game)
        local session = game.session
        local env, world = session.env, session.world
        world.loaded.Guidelime = true

        local values, inside = {}, false
        for key, value in pairs(DEFAULTS) do
            values[key] = value
        end
        values.currentGuide = "Elwynn Forest"
        for key, value in pairs(opts.saved or {}) do
            values[key] = value
        end
        local saved = setmetatable({}, {
            __index = values,
            __newindex = function(_, key)
                error("somebody writes Guidelime's saved settings: " .. tostring(key), 0)
            end,
        })
        env.GuidelimeDataChar = saved

        local lime = { values = values, ongoing = opts.ongoing ~= false, guide = not opts.noGuide }
        game.lime = lime
        local main, ongoing

        -- What Guidelime itself does with its window.
        local function own(fn)
            return function(...)
                local was = inside
                inside = true
                local result = fn(...)
                inside = was
                return result
            end
        end
        local function guardWindow(frame, name)
            for _, method in ipairs(OWN) do
                local original = frame[method]
                frame[method] = function(...)
                    assert(inside, "Guidelime alone may do this with " .. name .. ": " .. method)
                    return original(...)
                end
            end
        end
        local function resized(frame, method)
            local original = frame[method]
            frame[method] = function(self, ...)
                local w, h = self:GetSize()
                original(self, ...)
                if w ~= self:GetWidth() or h ~= self:GetHeight() then
                    session:script(self, "OnSizeChanged", self:GetWidth(), self:GetHeight())
                end
            end
        end

        local function text(parent)
            local box = env.CreateFrame("EditBox", nil, parent, "BackdropTemplate")
            box._textColor = { 1, 0.82, 0, 1 }
            function box.GetFont(self)
                return unpack(self._font or { "Fonts\\FRIZQT__.TTF", 12, "" })
            end
            function box.GetTextColor(self)
                return unpack(self._textColor, 1, 4)
            end
            return box
        end

        local function makeWindow()
            local frame = env.CreateFrame("Frame", nil, env.UIParent, "BackdropTemplate")
            function frame.GetBackdropColor(self)
                return unpack(self._backdropColor)
            end
            function frame.GetBackdropBorderColor(self)
                return unpack(self._backdropBorderColor)
            end
            frame:SetBackdrop({})
            frame:SetBackdropColor(0, 0, 0, values.mainFrameAlpha)
            frame:SetBackdropBorderColor(1, 1, 1, values.mainFrameAlpha > 0 and 1 or 0)
            frame:SetFrameLevel(998)
            frame.sizeGrabber = env.CreateFrame("Button", nil, frame)
            frame.sizeGrabber:SetFrameLevel(999)
            frame.lockBtn = env.CreateFrame("Button", nil, frame)
            frame.lockBtn:SetFrameLevel(9999)
            resized(frame, "SetWidth")
            resized(frame, "SetHeight")
            return frame
        end

        -- Where the steps go: under what shows over them. Always the last thing of a drawing.
        local function layout()
            local scroll, pinned = main.scrollFrame, main.pinnedStepsFrame
            scroll:ClearAllPoints()
            if values.pinOngoingSteps == "PINNED" and pinned:IsShown() then
                lime.stepsUnder = "pinned"
            elseif main.searchBox:IsShown() then
                lime.stepsUnder = "search"
            elseif values.showTitle and main.titleLine:IsShown() then
                lime.stepsUnder = "title"
            else
                lime.stepsUnder = "window"
            end
            scroll:SetPoint("TOPLEFT", main, "TOPLEFT", 4, -5)
            scroll:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", -5, 5)
        end

        local function newText(parent)
            local box = text(parent)
            box:SetFont(FONT, values.mainFrameFontSize, "")
            return box
        end

        --- Guidelime draws all of its window again. fresh = it makes the steps anew.
        lime.redraw = own(function(fresh)
            if not (main and values.mainFrameShowing) or lime.waiting then
                return
            end
            if main.waitMessage then
                main.waitMessage:Hide()
            end
            main.message = { newText(main.scrollChild) }
            if fresh or not main.steps then
                main.steps = {}
            end
            if not lime.guide then
                return -- no layout then
            end
            if values.showTitle then
                main.titleBox:SetFont(FONT, values.mainFrameFontSize, "")
                main.titleBox:Show()
                main.titleLine:Show()
            else
                main.titleBox:Hide()
                main.titleLine:Hide()
            end
            for _, i in ipairs({ 3, 4, 9 }) do -- the numbers of the steps that show: with gaps
                if not main.steps[i] then
                    local step = env.CreateFrame("CheckButton", nil, main.scrollChild)
                    step.textBox = newText(step)
                    step.textBox:SetBackdrop({})
                    step.textBox:SetBackdropColor(0.1, 0.35, 0.75, 1)
                    main.steps[i] = step
                end
            end
            local place = values.pinOngoingSteps
            if not lime.ongoing or place == "DISABLED" then
                main.pinnedStepsFrame:Hide()
                ongoing:Hide()
            elseif place == "PINNED" then
                main.pinnedStepsFrame:Show()
                ongoing:Hide()
            else
                ongoing:ClearAllPoints()
                if place == "ABOVE" then
                    ongoing:SetPoint("BOTTOMLEFT", main, "TOPLEFT")
                elseif place == "BELOW" then
                    ongoing:SetPoint("TOPLEFT", main, "BOTTOMLEFT")
                else
                    ongoing:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
                end
                ongoing:SetWidth(values.mainFrameWidth)
                ongoing:Show()
                ongoing:SetHeight(60)
                main.pinnedStepsFrame:Hide()
            end
            layout()
        end)

        --- A kill or loot counts for a step: its words change, in a fight too, and Guidelime draws itself again.
        function lime.goal(words)
            main.steps[3].textBox:SetText(words)
            lime.redraw()
        end
        --- The player sees these words in the guide now.
        function lime.sees(words)
            local box = main.steps[3].textBox
            return main.scrollFrame:IsVisible() and string.find(box:GetText() or "", words, 1, true) ~= nil
        end

        local function searchButton(show)
            if show or main.searchBox:IsShown() then
                main.searchBtn:Show()
            else
                main.searchBtn:Hide()
            end
        end

        local function makeParts()
            main.titleBox = text(main)
            main.titleBox:Hide()
            main.titleLine = main:CreateLine()
            main.titleLine:SetColorTexture(0.4, 0.4, 0.4)
            main.titleLine:Hide()
            main.pinnedStepsFrame = env.CreateFrame("Frame", nil, main)
            main.pinnedStepsFrame:Hide()
            main.searchBtn = env.CreateFrame("Button", nil, main)
            main.searchBtn:Hide()
            main.searchBox = env.CreateFrame("EditBox", nil, main)
            main.searchBox:Hide()
            main.searchBox:SetScript("OnEscapePressed", function(box)
                box:SetText("")
                box:ClearFocus()
                box:Hide()
                layout()
                searchButton(lime.mouseOver)
            end)
            local scroll = env.CreateFrame("ScrollFrame", nil, main)
            main.scrollFrame = scroll
            scroll:SetHeight(390)
            scroll.ScrollBar = env.CreateFrame("Slider", nil, scroll)
            scroll.ScrollBar.ScrollUpButton = env.CreateFrame("Button", nil, scroll.ScrollBar)
            scroll.ScrollBar.ScrollDownButton = env.CreateFrame("Button", nil, scroll.ScrollBar)
            for _, piece in ipairs({
                scroll.ScrollBar,
                scroll.ScrollBar.ScrollUpButton,
                scroll.ScrollBar.ScrollDownButton,
            }) do
                piece:EnableMouse(true)
            end
            scroll.ScrollBar:SetAlpha(values.mainFrameShowScrollBar and 1 or 0)
            main.scrollChild = env.CreateFrame("Frame", nil, main)
            main.scrollChild:SetSize(main:GetSize())
            scroll:SetScrollChild(main.scrollChild)
        end

        --- Guidelime opens its window, and makes it the first time.
        lime.open = own(function()
            values.mainFrameShowing = true
            if not main then
                main = makeWindow()
                env.GuidelimeWindow = main
                main:SetWidth(values.mainFrameWidth)
                main:SetHeight(values.mainFrameHeight)
                main:SetPoint(
                    values.mainFrameRelative,
                    env.UIParent,
                    values.mainFrameRelative,
                    values.mainFrameX,
                    values.mainFrameY
                )
                makeParts()
                ongoing = makeWindow()
                env.GuidelimeOngoingWindow = ongoing
                ongoing:SetHeight(1)
                -- The common fake knows no place of a frame that hangs on another.
                function ongoing.GetTop(self)
                    local _, to = self:GetPoint(1)
                    return to == main and values.pinOngoingSteps == "ABOVE" and main:GetTop() + self:GetHeight() or nil
                end
                ongoing:Hide()
                guardWindow(main, "its window")
                lime.waiting = opts.questie == "late"
                if lime.waiting then
                    main.waitMessage = newText(main.scrollChild)
                end
                lime.redraw()
                if opts.locked then
                    Quests.protect(session, main)
                end
                if opts.locked == "all" then
                    for _, part in ipairs({ main.scrollFrame, main.titleBox, main.pinnedStepsFrame, ongoing }) do
                        Quests.protect(session, part)
                    end
                end
                if opts.before then
                    opts.before(game)
                end
            end
            main:Show()
            local place = values.pinOngoingSteps
            if lime.ongoing and lime.guide and not lime.waiting and place ~= "DISABLED" and place ~= "PINNED" then
                ongoing:Show()
            else
                ongoing:Hide()
            end
        end)
        local close = own(function()
            values.mainFrameShowing = false
            main:Hide()
            ongoing:Hide()
        end)

        env.Guidelime = {
            toggleMainFrame = function()
                if values.mainFrameShowing then
                    close()
                else
                    lime.open()
                end
            end,
        }
        --- The key, the minimap button.
        function lime.toggle()
            env.Guidelime.toggleMainFrame()
            session:flush()
        end
        --- The mouse comes over the window, or leaves it.
        function lime.hover(over)
            lime.mouseOver = over
            searchButton(over)
        end
        --- The player opens the search.
        function lime.search()
            searchButton(true)
            main.searchBox:Show()
            layout()
        end
        lime.resize = own(function(width, height)
            main:SetWidth(width)
            main:SetHeight(height)
            main:StopMovingOrSizing()
            values.mainFrameWidth, values.mainFrameHeight = width, height
            lime.redraw(true)
            session:flush()
        end)
        --- The options put the window at another place.
        lime.reset = own(function(x, y)
            main:ClearAllPoints()
            main:SetPoint("RIGHT", env.UIParent, "RIGHT", x, y)
        end)
        --- A guide is loaded: the setting first, then the drawing. The window opens for it.
        function lime.pick(name)
            values.currentGuide = name
            lime.guide = true
            if values.mainFrameShowing then
                lime.redraw(true)
            else
                lime.open()
                lime.redraw(true)
            end
        end
        --- Questie is ready, four seconds later: Guidelime draws for the first time.
        function lime.questieReady()
            lime.waiting = false
            lime.redraw()
        end
        --- The player pulls the ongoing steps away. The setting comes after the start, and nothing is drawn.
        function lime.dragSteps()
            ongoing:StartMoving()
            values.pinOngoingSteps = "MOVABLE"
        end
        --- The options for the sides of its target and item buttons: "LEFT", "RIGHT" or false.
        function lime.buttons(target, item)
            values.showTargetButtons, values.showUseItemButtons = target, item
            lime.redraw()
        end
        --- The slider for the opacity.
        function lime.alpha(alpha)
            values.mainFrameAlpha = alpha
            for _, frame in ipairs({ main, ongoing }) do
                frame:SetBackdropColor(0, 0, 0, alpha)
                frame:SetBackdropBorderColor(1, 1, 1, alpha > 0 and 1 or 0)
            end
        end
        --- The option for the scroll bar.
        function lime.scrollBar(on)
            values.mainFrameShowScrollBar = on
            main.scrollFrame.ScrollBar:SetAlpha(on and 1 or 0)
        end
        -- About two seconds after login, if it was open.
        local waiter = env.CreateFrame("Frame")
        waiter:RegisterEvent("PLAYER_LOGIN")
        waiter:SetScript("OnEvent", function()
            if values.mainFrameShowing and not opts.closed then
                env.C_Timer.After(2, lime.open)
            end
        end)
        if opts.closed then
            values.mainFrameShowing = false
        end
    end
end

return Guidelime
