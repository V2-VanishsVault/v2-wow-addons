-- A small fake of Azeroth Pilot Reloaded 7.10.0 as far as a plugin touches it: the window with the current step, the
-- panels that hang under it, its colors and its texts. Our own code, written from how the real one behaves; nothing is
-- copied. Strict where the real one suffers: whoever else moves, sizes, shows or hides its window fails (the place and
-- the width are saved, and the window must stay 30 high), and so does whoever writes its saved settings.
--
--   Boot.start(Harness, { polestar = false, install = AzerothPilot.install(opts) })
--
-- opts: profile = saved settings; late = it has not started until game.apr.init(); fillers = false: no optional quests
-- now; secure = the step has an item button, which locks the rows and the window in a fight; theme = "modern";
-- provider = a skin of another AddOn; before = fn(game), to spoil something. game.apr has goal, sees, step, optional,
-- drawing, fold, foldOrder, resetPosition, orderDrawn, option, afk, move, resize, press, release, party: what the player and the game do.
local Quests = dofile("tests/stubs/quests.lua")

local AzerothPilot = {}

local FONT = "Fonts\\ARIALN.TTF"
local TOP = 30
local WIDER = 14 -- how much higher a row gets with another font

local DEFAULTS = {
    enableAddon = true,
    currentStepShow = true,
    currentStepScale = 1,
    currentStepAttachFrameToQuestLog = false,
    currentStepQuestButtonPositionRight = false,
    fillersFrameSnapToCurrentStep = true,
    afkSnapToCurrentStep = true,
    showQuestOrderList = false,
    questOrderListSnapToCurrentStep = true,
}

local OWN =
    { "Show", "Hide", "SetSize", "SetWidth", "SetHeight", "SetPoint", "ClearAllPoints", "SetParent", "SetScale" }

function AzerothPilot.install(opts)
    opts = opts or {}
    return function(game)
        local session = game.session
        local env, world = session.env, session.world
        local CreateFrame, UIParent = env.CreateFrame, env.UIParent
        world.loaded.APR = true

        local values, inside, place = {}, false, { x = -40, top = 900 }
        for key, value in pairs(DEFAULTS) do
            values[key] = value
        end
        values.color = { 0, 0, 0, 0.4 }
        for key, value in pairs(opts.profile or {}) do
            values[key] = value
        end
        local profile = setmetatable({}, {
            __index = values,
            __newindex = function(_, key)
                error("somebody writes the saved settings of Azeroth Pilot Reloaded: " .. tostring(key), 0)
            end,
        })

        local APR = { settings = {}, currentStep = {}, fillersFrame = {}, questOrderList = {} }
        local step, fillers, order = APR.currentStep, APR.fillersFrame, APR.questOrderList
        env.APR = APR
        local apr = { values = values, place = place, hasFillers = opts.fillers ~= false, texts = {}, measured = 0 }
        game.apr = apr

        local function own(fn)
            return function(...)
                local was = inside
                inside = true
                local result = fn(...)
                inside = was
                return result
            end
        end

        ------------------------------------------------------------------------------------------ the frames
        local function resized(frame)
            local original = frame.SetHeight
            function frame.SetHeight(self, height)
                local before = self:GetHeight()
                original(self, height)
                if before ~= height then
                    session:script(self, "OnSizeChanged", self:GetWidth(), height)
                end
            end
        end
        local function backdrop(frame)
            function frame.GetBackdropColor(self)
                return unpack(self._backdropColor or { 0, 0, 0, 0 })
            end
            function frame.GetBackdropBorderColor(self)
                return unpack(self._backdropBorderColor or { 1, 1, 1, 1 })
            end
        end
        local function panel(name, header, height)
            local frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
            frame:SetSize(250, height)
            frame:SetFrameLevel(5)
            resized(frame)
            backdrop(frame)
            frame:SetBackdrop({})
            if header then
                frame.header = CreateFrame("Frame", header, frame)
                frame.header.Background = frame.header:CreateTexture()
                frame.header.Background:SetAlpha(0.8)
                frame.header.MinimizeButton = CreateFrame("Button", nil, frame.header)
            end
            return frame
        end

        local root = panel("CurrentStepScreenPanel", nil, TOP)
        root:SetClampedToScreen(true)
        local header = CreateFrame("Frame", "CurrentStepFrameHeader", root)
        header:SetSize(250, 29)
        header.Background = header:CreateTexture()
        header.Background:SetAlpha(0.9)
        header.MinimizeButton = CreateFrame("Button", nil, header)
        function header.GetTop()
            return root:GetTop() + 28
        end
        local ground = CreateFrame("Frame", nil, root, "BackdropTemplate")
        ground:SetSize(250, TOP)
        ground:SetFrameLevel(root:GetFrameLevel() - 1)
        resized(ground)
        backdrop(ground)
        function ground.GetTop()
            return root:GetTop()
        end
        function ground.GetBottom(self)
            return root:GetTop() - self:GetHeight()
        end
        -- A line of the step, with a background of its own.
        local line = CreateFrame("Frame", nil, root, "BackdropTemplate")
        backdrop(line)
        root.aprContentBackdrop = ground
        local holder = CreateFrame("Frame", "CurrentStepFrame_StepHolder", root)
        holder:SetAllPoints(root)
        step.contentBackdrop = ground
        step.layout = { width = 250, topOffset = TOP, actionButtonSize = 25, actionButtonGap = 5 }
        step.FrameHeight = 0

        local optional = panel("FillersScreenPanel", "FillersFrameHeader", 80)
        local list = panel("QuestOrderListPanel", "QuestOrderListFrame_StepHolderHeader", 300)
        local timer = panel("AfkFrameScreen", nil, 40)
        local party = panel("PartyScreenPanel", "PartyFrameHeader", 60)
        local heirloom = panel("HeirloomPanel", "HeirloomFrameHeader", 75)
        local buff = panel("BuffFrameScreen", "BuffFrameHeader", 50)
        local arrow = panel("APRArrowFrame", nil, 50) -- one that is not a panel of text
        apr.frames = {
            root = root,
            ground = ground,
            holder = holder,
            header = header,
            optional = optional,
            order = list,
            timer = timer,
            party = party,
            heirloom = heirloom,
            buff = buff,
            arrow = arrow,
            line = line,
        }
        for _, frame in ipairs({ optional, list, timer }) do
            frame:Hide()
            function frame.GetBottom(self)
                return self.below and root:GetTop() - self.below - self:GetHeight() or 200
            end
        end
        party:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        heirloom:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        buff:SetPoint("CENTER", UIParent, "CENTER", 0, 0)

        ------------------------------------------------------------------------------------------ colors and texts
        function APR.GetThemeStyle()
            return opts.theme or "wow"
        end
        function APR.GetSkinProviderName()
            return opts.provider
        end
        function APR.SetPanelColor(self, frame, color)
            frame.aprPanelColor = color
            local content = rawget(frame, "aprContentBackdrop")
            if content then
                self:SetPanelColor(content, color)
                color = { 0, 0, 0, 0 }
                frame:SetBackdropBorderColor(0, 0, 0, 0)
            elseif frame.aprTrackerBackdrop then
                frame:SetBackdropBorderColor(1, 0.8, 0, 1)
            end
            frame:SetBackdropColor(unpack(color))
        end
        function APR.ApplyTextStyle(_, text, _, options)
            text:SetFont(FONT, values.textSize or 12, "")
            text:SetTextColor(1, 0.82, 0)
            if options and options.onApplied then
                options.onApplied(text)
            end
        end
        function APR.RefreshTextAppearance(self)
            assert(not world.combat, "the texts are laid out again in a fight")
            for _, entry in ipairs(apr.texts) do
                self:ApplyTextStyle(entry.text, entry.scope, entry.options)
            end
            step:ReOrderQuestSteps()
        end
        local function text(parent, scope, options)
            local fontString = parent:CreateFontString()
            apr.texts[#apr.texts + 1] = { text = fontString, scope = scope, options = options }
            APR:ApplyTextStyle(fontString, scope, options)
            return fontString
        end
        apr.row = text(holder, "currentStep", {
            onApplied = function(row)
                apr.extra = row:GetFont() ~= FONT and WIDER or 0
                apr.measured = apr.measured + 1
            end,
        })
        apr.optionalText = text(optional, "fillers")
        apr.partyText = text(party, "party")
        apr.arrowText = text(arrow, "arrow")

        ------------------------------------------------------------------------------------------ the layout
        local rows = opts.height or 120
        function step.UpdatePanelHeight(self, collapsed)
            if world.combat then
                self.layoutDirty = true
                return
            end
            local height = (collapsed or root.collapsed) and TOP or math.max(TOP, self.FrameHeight)
            if ground:GetHeight() ~= height then
                ground:SetHeight(height)
            end
        end
        function step.ReOrderQuestSteps(self)
            if world.combat then
                self.layoutDirty = true
                return
            end
            self.layoutDirty = false
            self.FrameHeight = rows + (apr.extra or 0)
            self:UpdatePanelHeight()
            APR:RefreshSnappedFrames()
        end
        function step.UpdateBackgroundColorAlpha(_, color)
            APR:SetPanelColor(root, color or values.color)
            APR:SetPanelColor(optional, color or values.color)
            APR:SetPanelColor(line, color or values.color)
        end
        function step.SetDefaultDisplay(self)
            root.collapsed = false
            holder:Show()
            header:Show()
            self:UpdateBackgroundColorAlpha()
        end

        local function hidden()
            return not (values.enableAddon and values.currentStepShow)
        end
        -- How far under the window's top a panel hangs: a number, counted at each layout, and it stays until the next.
        -- The hidden rows of the step count too.
        local function below(frame)
            if frame == list and values.fillersFrameSnapToCurrentStep and optional:IsShown() then
                return optional.below + optional:GetHeight()
            elseif frame ~= timer and values.afkSnapToCurrentStep and timer:IsShown() then
                return timer.below + timer:GetHeight()
            end
            return math.max(ground:GetHeight(), root.collapsed and 0 or step.FrameHeight)
        end
        -- While the step or the quest log is being drawn it only notes that it must, and does it at the end.
        function fillers.RefreshFillersFrame(self)
            if step.questUpdateDepth or step.contentUpdateActive then
                self.pendingRefresh = true
                return
            end
            local visible = not hidden() and not self.hiddenByCurrentStep and apr.hasFillers
            local snapped = values.fillersFrameSnapToCurrentStep
            if world.combat then
                self.pendingRefresh = true
                optional:SetAlpha(visible and 1 or 0)
                return
            end
            self.pendingRefresh = false
            optional:SetAlpha(1)
            optional:SetShown(visible)
            if visible then
                optional.below = snapped and below(optional) or nil
                APR:SetPanelColor(optional, values.color)
            end
            order:ApplySnapAnchor()
        end
        function fillers.Hide(self)
            self.hiddenByCurrentStep = true
            self:RefreshFillersFrame(true)
        end
        function fillers.Show(self)
            self.hiddenByCurrentStep = false
            self:RefreshFillersFrame(true)
        end
        function order.ApplySnapAnchor()
            if world.combat then
                return
            end
            list.below = values.questOrderListSnapToCurrentStep and not root.collapsed and below(list) or nil
            if list.below and list.collapsed then -- under the window it is never folded
                list.header.MinimizeButton:Click("LeftButton")
            end
        end
        -- Its button folds it only while it has a place of its own. Unfolded, it is drawn again, and then shows itself.
        list.header.MinimizeButton:SetScript("OnClick", function()
            list.collapsed = not list.collapsed
            APR:SetPanelColor(list, list.collapsed and { 0, 0, 0, 0 } or values.color)
            if not list.collapsed then
                env.C_Timer.After(
                    0,
                    own(function()
                        if values.showQuestOrderList and not root.collapsed then
                            list:Show()
                        end
                    end)
                )
            end
        end)
        function order.RefreshFrameAnchor(self)
            if
                hidden()
                or not values.showQuestOrderList
                or values.questOrderListSnapToCurrentStep and root.collapsed
            then
                list:Hide()
                return
            end
            APR:SetPanelColor(list, values.color)
            self:ApplySnapAnchor()
            list:Show()
        end
        function APR.RefreshSnappedFrames(self)
            if self.refreshing or world.combat then
                return
            end
            self.refreshing = true
            timer.below = values.afkSnapToCurrentStep and below(timer) or nil
            fillers:RefreshFillersFrame()
            order:ApplySnapAnchor()
            self.refreshing = false
        end

        -- It folds its own way: all of the work first, and the note that it is folded last.
        header.MinimizeButton:SetScript(
            "OnClick",
            own(function()
                if root.collapsed then
                    step:SetDefaultDisplay()
                    fillers:Show()
                    if values.showQuestOrderList then
                        order:RefreshFrameAnchor()
                    end
                    root.collapsed = false
                    step:UpdatePanelHeight()
                else
                    holder:Hide()
                    step:UpdatePanelHeight(true)
                    step:UpdateBackgroundColorAlpha({ 0, 0, 0, 0 })
                    fillers:Hide()
                    if values.showQuestOrderList and values.questOrderListSnapToCurrentStep then
                        list:Hide()
                    end
                    root.collapsed = true
                end
            end)
        )
        -- The group's panel folds to one pixel and keeps its color.
        party.header.MinimizeButton:SetScript("OnClick", function()
            party.collapsed = not party.collapsed
            party:SetHeight(party.collapsed and 1 or 60)
        end)

        ------------------------------------------------------------------------------------------ the start
        local anchor = own(function()
            root:ClearAllPoints()
            root:SetPoint("TOPRIGHT", UIParent, "BOTTOMRIGHT", place.x, place.top)
        end)
        anchor()
        for _, method in ipairs(OWN) do
            local original = root[method]
            root[method] = function(...)
                assert(inside, "Azeroth Pilot Reloaded alone may do this with its window: " .. method)
                return original(...)
            end
        end
        apr.init = own(function()
            APR.settings.profile = profile
            step:SetDefaultDisplay()
            for _, frame in ipairs({ timer, heirloom, buff }) do
                APR:SetPanelColor(frame, values.color)
            end
            step:ReOrderQuestSteps()
            order:RefreshFrameAnchor()
        end)
        if not opts.late then
            apr.init()
        end
        if opts.secure then
            Quests.protect(session, holder)
            Quests.protect(session, root)
        end
        if opts.before then
            opts.before(game)
        end
        local events = CreateFrame("Frame")
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:SetScript(
            "OnEvent",
            own(function()
                if step.layoutDirty then
                    step:ReOrderQuestSteps()
                end
                if fillers.pendingRefresh then
                    fillers:RefreshFillersFrame()
                end
            end)
        )

        ------------------------------------------------------------------------------------------ what happens
        --- A kill or loot counts for the step: its words change, in a fight too, and it lays itself out.
        apr.goal = own(function(words)
            apr.row:SetText(words)
            step:ReOrderQuestSteps()
        end)
        --- The player sees these words in the guide now.
        function apr.sees(words)
            return holder:IsVisible() and string.find(apr.row:GetText() or "", words, 1, true) ~= nil
        end
        --- Another step, with rows of this height.
        apr.step = own(function(height)
            rows = height
            step:ReOrderQuestSteps()
            session:flush()
        end)
        --- It draws its step ("content") or a change in the quest log ("quests"), and fn runs in the middle of it.
        apr.drawing = own(function(what, fn)
            step.contentUpdateActive = what == "content"
            step.questUpdateDepth = what == "quests" and 1 or nil
            fn()
            step.contentUpdateActive, step.questUpdateDepth = false, nil
            if step.layoutDirty then
                step:ReOrderQuestSteps()
            end
            if fillers.pendingRefresh then
                fillers:RefreshFillersFrame(true)
            end
            session:flush()
        end)
        --- The player folds or unfolds the order list.
        function apr.foldOrder()
            list.header.MinimizeButton:Click("LeftButton")
            session:flush()
        end
        --- There are optional quests now, or none.
        apr.optional = own(function(some)
            apr.hasFillers = some
            fillers:RefreshFillersFrame()
            session:flush()
        end)
        --- A click on its button to fold and unfold.
        function apr.fold()
            header.MinimizeButton:Click("LeftButton")
            session:flush()
        end
        --- Its options: put the window back. That unfolds it as well.
        apr.resetPosition = own(function()
            step:SetDefaultDisplay()
            anchor()
            session:flush()
        end)
        --- The order list has been drawn, which takes it some time, and shows itself.
        apr.orderDrawn = own(function()
            if not root.collapsed then
                list:Show()
            end
            session:flush()
        end)
        --- The player sets one of its options.
        apr.option = own(function(key, value)
            values[key] = value
            if string.find(key, "^fillers") then
                fillers:RefreshFillersFrame()
            else
                order:RefreshFrameAnchor()
            end
            session:flush()
        end)
        --- A timer for a flight starts or ends.
        apr.afk = own(function(on)
            timer:SetShown(on)
            APR:RefreshSnappedFrames()
            fillers:RefreshFillersFrame()
            session:flush()
        end)
        apr.move = own(function(x, top)
            place.x, place.top = x, top
            anchor()
            session:flush()
        end)
        --- The player pulls its corner: only the width changes.
        apr.resize = own(function(width)
            root:SetWidth(width)
            ground:SetWidth(width)
            session:script(root, "OnSizeChanged", width, TOP)
            root:StopMovingOrSizing()
            session:flush()
        end)
        --- The mouse goes down on its header, and up again. It saves its place then.
        apr.press = own(function()
            root:StartMoving()
        end)
        apr.release = own(function()
            root:StopMovingOrSizing()
            place.saved = root:GetTop()
            session:flush()
        end)
        --- The options close, or a new color is picked: it colors its panels again.
        apr.color = own(function(color)
            values.color = color
            step:UpdateBackgroundColorAlpha()
        end)
        --- The window is turned off or on in the options.
        apr.show = own(function(on)
            values.currentStepShow = on
            root:SetShown(on)
            fillers:RefreshFillersFrame()
            session:flush()
        end)
    end
end

return AzerothPilot
