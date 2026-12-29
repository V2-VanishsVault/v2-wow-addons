-- A small fake of Zygor Guides 1.6 for the specs, as far as a look and two tabs touch it. Our own code, after what its
-- files do (research 34). It is strict where the real one or the game is: its window comes late, its messages do not
-- catch errors, a hook on what loads a guide stops it from starting, others must not hide, fade, size or move its
-- window, its bars and its big button, and nobody may write its settings.
--
--   local Zygor = dofile("tests/stubs/zygor.lua")
--   install = function(game) game.zygor = Zygor.install(game, opts) end
--   game.zygor.start()       -- Zygor's own start, after login: makes the window and loads the last guide
--
-- opts: away = installed, but it does not run yet: fake.arrive(); without = { names that are missing, such as
-- "Frame.ApplySkin" }; protected = the window is a protected frame, its children are not; silent = picking a style
-- sends no message; resizeup = the window is upside down; bar = "snapped" or "loose": its action bar, on the window's
-- top edge or elsewhere; noGuide = no guide is picked yet; scale = the window's.
-- fake: z (its own table), started, frame, master, controls, flash, bar, style (the player's), saved, draws, drawn = the
-- colors of the last draw, stepFont = the font the steps were drawn with, handlers, ending = what lies over the steps at
-- the end of a guide.
local protect = dofile("tests/stubs/quests.lua").protect
local Zygor = { FOLDER = "ZygorGuidesViewerForever" }

local OWN_FONT, OWN_BOLD = "Zygor\\OpenSans.ttf", "Zygor\\OpenSansB.ttf"
Zygor.OWN_FONT, Zygor.OWN_BOLD = OWN_FONT, OWN_BOLD
Zygor.BARS = 52 -- how high the title and the guide tabs are together

-- What it can lay over its steps at the end of a guide, and how high the steps' place is then.
local ENDINGS = { "GuideRatingViewer", "NoRatingFrame", "CancelledRatingFrame", "ZygorPopupOn" }
local HEIGHTS = { { "NoRatingFrame", 125 }, { "CancelledRatingFrame", 115 }, { "GuideRatingViewer", 244 } }

local COLORS = {
    "WindowBackdropColor",
    "WindowBackdropBorderColor",
    "WindowBottomBackdropColor",
    "StepBackdropColor",
    "SystemBarBackdropColor",
    "TabsBackdropActive",
    "TabsBackdropInactive",
    "TabsTextColor",
    "TabsBorderColor",
    "ProgressBarBackdropColor",
    "ProgressBarTextureColor",
    "Accent",
    "ScrollBarColor",
}

--- One of Zygor's styles. shade tells them apart.
function Zygor.style(id, shade)
    local style = { id = id, ProgressBarTextureFile = "Zygor\\bar", StepFontSizeMod = 1 }
    for _, key in ipairs(COLORS) do
        style[key] = { shade, shade, shade, 1 }
    end
    return style
end

function Zygor.install(game, opts)
    opts = opts or {}
    local env, world = game.session.env, game.session.world
    local fake = { started = false, draws = 0, drawn = {}, handlers = {} }
    local z = { initialized = false, Font = OWN_FONT, FontBold = OWN_BOLD, Tabs = { Pool = {} } }
    fake.z = z
    fake.style = Zygor.style("starlight", 0.2)
    z.CurrentSkinStyle = fake.style

    -- Its saved settings. Only Zygor writes them.
    local saved = { skinstyle = "starlight", fullheight = 400, resizeup = opts.resizeup == true, progress = true }
    fake.saved = saved
    z.db = {
        profile = setmetatable({}, {
            __index = saved,
            __newindex = function(_, key)
                error("somebody writes Zygor's setting " .. tostring(key), 0)
            end,
        }),
    }
    -- Some methods of its frames are for Zygor alone.
    local busy = false
    local function own(fn, ...)
        local before = busy
        busy = true
        fn(...)
        busy = before
    end
    local function keep(frame, what, methods)
        for _, method in ipairs(methods) do
            local original = frame[method]
            frame[method] = function(...)
                assert(busy, "somebody else calls " .. method .. " on Zygor's " .. what)
                return original(...)
            end
        end
    end
    local function show(frame, on)
        own(frame.SetShown, frame, on)
    end

    function z:AddMessageHandler(message, fn)
        assert(self == z and type(message) == "string" and type(fn) == "function")
        fake.handlers[message] = fake.handlers[message] or {}
        table.insert(fake.handlers[message], fn)
    end
    function z:SendMessage(message, ...)
        assert(self == z)
        for _, fn in ipairs(fake.handlers[message] or {}) do
            fn(z, message, ...)
        end
    end

    local frame, master, controls, flash
    local rating, popup = {}, nil
    z.BugReport = { GuideRating = rating }
    local function setHeight(height)
        if not (opts.protected and world.combat) then -- the game does not let it then
            own(frame.SetHeight, frame, height)
        end
    end
    function z:UpdateFrame(full)
        assert(self == z and full == true)
        if not frame:IsVisible() then
            return
        end
        show(controls.Toolbar, true)
        show(controls.Scroll, true)
        fake.stepFont = self.Font
        fake.words = type(self.CurrentStep) == "table" and self.CurrentStep.words or nil
        local height = fake.height or self.Font == OWN_FONT and 240 or 210 -- another font, other heights
        if type(self.CurrentStep) == "table" and self.CurrentStep.score then
            height = frame:GetHeight() -- it keeps it when none of them shows
            for _, entry in ipairs(HEIGHTS) do
                local over = rating[entry[1]]
                if over and over:IsVisible() then
                    height = Zygor.BARS + entry[2]
                    break
                end
            end
        end
        setHeight(math.max(height, controls.DefaultStateButton:IsShown() and 60 or 0))
        frame:ShowSpecialState()
    end
    -- The end of a guide: frames over the steps, each made when it is first needed. Only Zygor shows and hides them, and
    -- it asks which one shows for the height of the window.
    local function ending(name, buttons)
        local over = rating[name]
        if not over then
            over = env.CreateFrame("Frame", nil, frame.Border)
            local children = {}
            for i = 1, buttons do
                children[i] = env.CreateFrame("Button", nil, over)
                children[i]:EnableMouse(true)
            end
            if name == "GuideRatingViewer" then -- its box to type in is a child of a child
                local scroll = env.CreateFrame("ScrollFrame", nil, over)
                local box = env.CreateFrame("EditBox", nil, scroll)
                box:EnableMouse(true)
                function scroll.GetChildren()
                    return box
                end
                children[#children + 1], over.box = scroll, box
            end
            over.buttons = children
            function over.GetChildren()
                return unpack(children)
            end
            keep(over, name, { "Show", "Hide", "SetShown", "SetParent" })
            show(over, false)
            rating[name] = over
        end
        return over
    end
    local function hideEndings()
        for _, name in ipairs(ENDINGS) do
            if rating[name] then
                show(rating[name], false)
            end
        end
    end
    -- What Zygor asks: "rate" with the three faces, "popup" = the same in a window of its own when this one is too low,
    -- "cancelled" = later or the next guide, "next" = a click for the guide menu.
    local function ask(what)
        hideEndings()
        if what == "next" then
            show(ending("NoRatingFrame", 1), true)
        elseif what == "cancelled" then
            show(ending("CancelledRatingFrame", 2), true)
        else
            local viewer = ending("GuideRatingViewer", 3)
            popup = popup or env.CreateFrame("Frame", nil, env.UIParent)
            own(viewer.SetParent, viewer, what == "popup" and popup or frame.Border)
            show(viewer, true)
            if what == "popup" then
                show(ending("ZygorPopupOn", 0), true)
            else
                env.C_Timer.After(0, function() -- once more a moment later
                    if type(z.CurrentStep) == "table" and z.CurrentStep.score then
                        show(viewer, true)
                    end
                end)
            end
        end
    end
    fake.ending = {}
    --- The frame, by Zygor's name for it, or nil before it is made.
    function fake.ending.frame(name)
        return rating[name]
    end
    local function anyEnding(test)
        for _, name in ipairs(ENDINGS) do
            local over = rating[name]
            if over and over:IsVisible() and test(over) then
                return true
            end
        end
        return false
    end
    --- True while the player sees one of them, on the window or in the popup.
    function fake.ending.seen()
        return anyEnding(function(over)
            return over:GetAlpha() > 0
        end)
    end
    --- True while a click can land on one of them: opacity does not matter to the game.
    function fake.ending.takesClicks()
        return anyEnding(function(over)
            for _, button in ipairs(over.buttons) do
                if button:IsMouseEnabled() then
                    return true
                end
            end
            return over.box ~= nil and over.box:IsMouseEnabled() or over:IsMouseEnabled()
        end)
    end

    -- Zygor starts in a coroutine and yields in these. A hook puts a C function between, and it cannot any more.
    function z:FocusStep(step)
        self.CurrentStep = step
        if step.score then
            ask(step.ask)
        else
            hideEndings()
        end
        self:SendMessage("ZGV_STEP_CHANGED", 1)
    end
    function z:SetGuide(title, step)
        self.CurrentGuide, self.CurrentGuideName, self.CurrentStep = { title = title }, title, nil
        self:SendMessage("ZGV_GUIDE_LOADED", title)
        self:FocusStep(step or {})
        self:UpdateFrame(true)
    end
    local alone = { SetGuide = z.SetGuide, FocusStep = z.FocusStep, UpdateFrame = z.UpdateFrame }

    --- Zygor's own next step. step = its table: { words = what it says, score = true for the end of
    --- a guide, ask = what it asks then: "rate" (also without it), "popup", "cancelled" or "next" }.
    function fake.step(step)
        frame.specialstate = "normal"
        z:FocusStep(step or {})
        z:UpdateFrame(true)
    end
    --- It draws itself again for the same step.
    function fake.redraw()
        z:UpdateFrame(true)
    end
    --- A kill or loot counts for the step. sees(words): the player sees them in the guide now.
    function fake.goal(words)
        z.CurrentStep.words = words
        z:UpdateFrame(true)
    end
    function fake.sees(words)
        return controls.StepContainer:IsVisible() and string.find(fake.words or "", words, 1, true) ~= nil
    end
    --- Another guide, by the player or by Zygor itself.
    function fake.guide(title, step)
        z:SetGuide(title, step)
    end
    --- "select" = the guide is closed, "loading".
    function fake.state(state)
        z.CurrentGuide, z.CurrentStep = nil, nil
        frame.specialstate = state
        frame:ShowSpecialState()
    end
    --- A step is done, and the window blinks a moment later.
    function fake.blink()
        flash:SetAlpha(1)
        flash:Show()
        flash:SetAlpha(0) -- Zygor never hides it again
    end
    function fake.place(x, y)
        master:ClearAllPoints()
        master:SetPoint("TOPLEFT", env.UIParent, "BOTTOMLEFT", x, y)
    end
    --- The player drags the window. while_ = what runs before the button is let go.
    function fake.drag(x, y, while_)
        master:StartMoving()
        master._points = { { "TOPLEFT", env.UIParent, "BOTTOMLEFT", x, y } } -- by the game, no method is called
        while_()
        master:StopMovingOrSizing()
        show(controls.Toolbar, true)
        z:UpdateFrame(true)
    end
    --- The player sizes the window.
    function fake.size(width, while_)
        frame:StartSizing("BOTTOMRIGHT")
        own(frame.SetWidth, frame, width)
        while_()
        z:UpdateFrame(true)
        frame:ApplySkin()
        frame:StopMovingOrSizing()
    end
    --- The option that turns the window upside down.
    function fake.flip(up)
        saved.resizeup = up
        fake.place(master:GetLeft(), master:GetTop())
        z:UpdateFrame(true)
        frame:ApplySkin()
    end

    local function make()
        master = env.CreateFrame("Frame", "ZygorGuidesViewerFrameMaster", env.UIParent)
        master:SetSize(40, 40)
        master:SetPoint("TOPLEFT", env.UIParent, "BOTTOMLEFT", 200, 640)
        frame = env.CreateFrame("Frame", "ZygorGuidesViewerFrame", master)
        fake.frame, fake.master = frame, master
        frame:SetSize(320, 240)
        frame:SetScale(opts.scale or 1)
        frame:SetPoint("TOPLEFT", master, "TOPLEFT")
        frame.StartSizing = function() end
        -- The game's answers, in the window's own units.
        function frame.GetTop()
            return master:GetTop() / frame:GetScale()
        end
        function frame.GetLeft()
            return master:GetLeft() / frame:GetScale()
        end
        function frame.GetBottom()
            return frame:GetTop() - frame:GetHeight()
        end
        function frame.GetRight()
            return frame:GetLeft() + frame:GetWidth()
        end
        local border = env.CreateFrame("Frame", nil, frame, "BackdropTemplate")
        frame.Border = border
        local bars = env.CreateFrame("Frame", nil, border)
        function bars.GetBottom()
            return frame:GetTop() - Zygor.BARS
        end
        controls = {
            TabContainer = bars,
            Toolbar = env.CreateFrame("Frame", nil, border),
            Scroll = env.CreateFrame("Frame", nil, border),
            DefaultStateButton = env.CreateFrame("Button", nil, border),
            ProgressBar = env.CreateFrame("Button", nil, frame),
        }
        controls.StepContainer = env.CreateFrame("Frame", nil, controls.Scroll)
        controls.StepNum = env.CreateFrame("Button", nil, controls.Toolbar)
        local number = controls.StepNum:CreateFontString(nil, "OVERLAY")
        controls.StepNum.Step = number
        number:SetFont(OWN_FONT, 9, "OUTLINE")
        controls.DefaultStateButton:EnableMouse(true)
        flash = env.CreateFrame("Frame", nil, frame)
        flash:SetAlpha(0)
        flash:Hide()
        frame.Controls, frame.ThinFlash = controls, flash
        fake.controls, fake.flash = controls, flash
        z.ProgressBar = controls.ProgressBar
        frame.specialstate = "loading"

        keep(frame, "window", {
            "SetSize",
            "SetHeight",
            "SetWidth",
            "SetPoint",
            "ClearAllPoints",
            "SetParent",
            "Show",
            "Hide",
            "SetShown",
            "SetAlpha",
            "SetScale",
        })
        keep(border, "border", { "Show", "Hide", "SetShown", "SetAlpha", "EnableMouse" })
        keep(bars, "bars", { "Show", "Hide", "SetShown", "SetAlpha", "EnableMouse" })
        keep(controls.DefaultStateButton, "big button", { "Show", "Hide", "SetShown" })

        function frame:ShowSpecialState()
            assert(self == frame)
            local state = self.specialstate
            local special = state == "loading" or state == "select"
            show(bars, not special)
            show(controls.Toolbar, not special)
            show(controls.Scroll, not special)
            show(controls.DefaultStateButton, special)
            -- Without a step this is an error, as it is in Zygor.
            local steps = not special and (not z.CurrentGuide or not z.CurrentStep.score)
            show(controls.ProgressBar, steps)
            if state == "select" then
                hideEndings()
            elseif not special then
                controls.StepContainer:SetShown(steps)
            end
        end
        function frame:ApplySkin()
            assert(self == frame and z.initialized, "Zygor has not started")
            assert(not (opts.protected and world.combat), "action blocked: Zygor draws a protected window in a fight")
            fake.draws = fake.draws + 1
            assert(fake.draws < 100, "Zygor's window is drawn without end")
            for _, key in ipairs(COLORS) do
                local color = z.CurrentSkinStyle[key]
                if color ~= nil then -- a style may leave one out
                    for i = 1, 4 do
                        assert(type(color[i]) == "number" and color[i] >= 0 and color[i] <= 1, key .. " is no color")
                    end
                end
                fake.drawn[key] = color
            end
            fake.drawn.bar = z.CurrentSkinStyle.ProgressBarTextureFile
            fake.drawn.id = z.CurrentSkinStyle.id
            number:SetFont(OWN_FONT, 9, "OUTLINE") -- its file's own copy, each time
            show(controls.ProgressBar, saved.progress)
            show(controls.Toolbar, true)
            if fake.failDraw then
                error("Zygor cannot draw", 0)
            end
            z:UpdateFrame(true)
        end
        if opts.protected then
            frame._protected = true -- a secure bar hangs on it: its children stay free
        end
        z.Frame, z.MasterFrame = frame, master
    end

    local function makeBar()
        local bar = env.CreateFrame("Frame", nil, env.UIParent)
        bar:SetSize(120, 40)
        z.ActionBar = { Frame = bar }
        fake.bar = bar
        bar.snapped = opts.bar == "snapped"
        function z.ActionBar.SavePosition()
            bar:ClearAllPoints()
            if bar.snapped then
                bar:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", master:GetLeft(), master:GetTop() + 5)
            else
                bar:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 900, 900)
            end
        end
        function z.ActionBar.ToggleFrame()
            bar:SetShown(not bar:IsShown())
        end
        z.ActionBar:SavePosition()
        protect(game.session, bar)
    end

    --- One more guide tab, with the copy of the font that its file took at load. Its guide is not loaded yet.
    function fake.addTab()
        local tab = { Text = frame:CreateFontString(nil, "OVERLAY") }
        tab.Text:SetFont(OWN_FONT, 11, "")
        table.insert(z.Tabs.Pool, tab)
        return tab.Text
    end

    --- The player picks another style in Zygor's options. The message comes before the drawing.
    function fake.pick(style)
        fake.style = style
        z.CurrentSkinStyle = style
        saved.skinstyle = style.id
        if not opts.silent then
            z:SendMessage("SKIN_UPDATED")
        end
        frame:ApplySkin()
    end

    --- The first part of its start: the window is there, and Zygor still works at its guides.
    function fake.make()
        make()
        z:UpdateFrame(true)
    end
    function fake.start()
        for name, fn in pairs(alone) do
            assert(z[name] == fn, "attempt to yield across metamethod/C-call boundary: " .. name)
        end
        if not frame then
            fake.make()
        end
        if opts.bar then
            makeBar()
        end
        fake.addTab()
        if opts.noGuide then
            frame.specialstate = "select"
            z:UpdateFrame(true)
        else
            frame.specialstate = "normal"
            z:SetGuide("Elwynn", { words = "Go to Goldshire" })
        end
        for _, path in ipairs(opts.without or {}) do
            local at, names = z, {}
            for name in string.gmatch(path, "%w+") do
                names[#names + 1] = name
            end
            for i = 1, #names - 1 do
                at = at[names[i]]
            end
            at[names[#names]] = false -- our stub of the game refuses a frame's unknown names
        end
        z.initialized = true
        fake.started = true
    end
    --- What loads a guide or a step is as Zygor made it.
    function fake.unhooked()
        for name, fn in pairs(alone) do
            if z[name] ~= fn then
                return false
            end
        end
        return true
    end
    --- Zygor shows, hides or fades its window: fn = "Show", "Hide" or "SetAlpha".
    function fake.window(method, ...)
        own(frame[method], frame, ...)
    end

    function fake.arrive()
        env.ZygorGuidesViewer, env.ZGV = z, z
        game.loads(Zygor.FOLDER)
    end
    if opts.away then
        world.installed[Zygor.FOLDER] = { Title = "Zygor Guides" }
    else
        env.ZygorGuidesViewer, env.ZGV = z, z
        world.loaded[Zygor.FOLDER] = true
    end
    return fake
end

return Zygor
