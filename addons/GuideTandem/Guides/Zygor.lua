-- Zygor Guides in DaylightUI's look, with the Guide and Quests tabs on its window. All names here were read in the
-- files of Zygor Guides 1.6 for WoW: Forever (research 34). Nobody has tried it in the game with this AddOn yet, and
-- each name is checked before use: without one of them that part leaves Zygor alone.
-- The look is a style table of ours that inherits from the player's own. Zygor reads it while it draws, and never
-- saves it. We write no setting of Zygor's.
-- Zygor starts in a coroutine and gives way in the middle of its own functions. A hook in the way stops that with an
-- error, so nothing is hooked before it says that it has started, and never what loads a guide or a step.
local _, ns = ...

if not ns.me then
    return
end

local guide = ns.Guides.Add({
    id = "zygor",
    label = "Zygor Guides",
    folders = { "ZygorGuidesViewerForever" },
    tested = false,
})

local Look = {}
guide.look = Look
Look.desc = "Zygor's guide window uses your DaylightUI colors, font, border and background. "
    .. "Your own Zygor style stays picked and comes back when this is off."

local API, me, Paint = ns.API, ns.me, ns.Paint

local WAIT = 300 -- seconds; Zygor makes its window some time after login
local GRACE = 10 -- seconds a name may be missing before the look gives up
local UNKNOWN = "This version of Zygor Guides is not the one we know, so it is left alone. Update this AddOn."

local on = false -- the switch
local aside = false -- on, but this Zygor is not one we can dress
local dressed = false -- something of ours is on Zygor's window
local drawing = false -- we make Zygor draw itself, so its messages are our own doing
local problem -- a line for the page
local stopLooking, styleHandle
local listening -- the Zygor table that has our message handlers

local ours, base = {}, nil -- our style table, and the player's own that it inherits from
local border -- the frame with our shell
local fontsBefore = {} -- "Font", "FontBold" -> { was, ours }
local textsBefore = setmetatable({}, { __mode = "k" }) -- a text of Zygor's -> { was, ours }
local skinned = {} -- windows that have our lasting hook for the look

--------------------------------------------------------------------------------------------------------------------
-- Finding Zygor
--------------------------------------------------------------------------------------------------------------------

local function knownStyle(style)
    return type(style) == "table"
        and Paint.Plain(style.WindowBackdropColor) ~= nil
        and Paint.Plain(style.WindowBackdropBorderColor) ~= nil
end

--- Zygor's own table once it has started. nil and a line without the table; only nil while it starts.
local function started()
    local zygor = _G.ZygorGuidesViewer or _G.ZGV
    if type(zygor) ~= "table" then
        return nil, UNKNOWN
    elseif zygor.initialized ~= true or zygor.Frame == nil then
        return nil
    end
    return zygor
end

--- The same, once all is there that the look needs.
local function find()
    local zygor, why = started()
    if not zygor then
        return nil, why
    end
    local frame = zygor.Frame
    if
        ns.Has(zygor, "SendMessage", "AddMessageHandler")
        and ns.IsFrame(frame)
        and ns.Has(frame, "ApplySkin")
        and ns.IsFrame(frame.Border)
        and type(frame.Controls) == "table"
        and knownStyle(zygor.CurrentSkinStyle)
    then
        return zygor
    end
    return nil, UNKNOWN
end

--------------------------------------------------------------------------------------------------------------------
-- The style table
--------------------------------------------------------------------------------------------------------------------

-- Not the bar of the progress: Zygor colors it by what it counts.
local function colors()
    local card, text = API.CardColors(), API.Colors()
    local ground = Paint.Over({ 0, 0, 0 }, card.window) or { 0.06, 0.06, 0.06, 1 }
    local accent = Paint.Plain({ API.Accent() })
    local function clear()
        return { 0, 0, 0, 0 } -- DaylightUI's shell shows through
    end
    return {
        WindowBackdropColor = clear(),
        WindowBackdropBorderColor = clear(),
        WindowBottomBackdropColor = clear(),
        WindowBottomBackdropBorderColor = clear(),
        SystemBarBackdropColor = clear(),
        SystemBarBackdropBorderColor = clear(),
        StepBackdropColor = Paint.Over(ground, card.card),
        TabsBackdropActive = Paint.Over(ground, card.control),
        TabsBackdropInactive = Paint.Over(ground, card.sidebar),
        TabsBorderColor = Paint.Over(ground, card.cardEdge),
        TabsTextColor = Paint.Plain(text.VALUE),
        TabsTextColorOver = accent,
        ProgressBarBackdropColor = Paint.Over(ground, card.track),
        ScrollBarColor = Paint.Plain(text.LABEL),
        Accent = accent,
    }
end

local function empty(tbl)
    for key in pairs(tbl) do
        tbl[key] = nil
    end
end

-- Fills our table for this style of the player's. A key that is not there, or is not what we know, is left out.
local function fill(style)
    empty(ours)
    for key, color in pairs(colors()) do
        if Paint.Plain(style[key]) then
            ours[key] = color
        end
    end
    setmetatable(ours, { __index = style })
end

--------------------------------------------------------------------------------------------------------------------
-- The font. Steps read Zygor's font each time they are drawn; the step number and the guide tabs have a copy.
-- Zygor gives its step number the copy again at each ApplySkin, also when the window is sized.
--------------------------------------------------------------------------------------------------------------------

local function setFonts(zygor, path)
    for _, key in ipairs({ "Font", "FontBold" }) do
        local now, before = zygor[key], fontsBefore[key]
        if type(now) == "string" and now ~= path then
            fontsBefore[key] = { was = before and before.ours == now and before.was or now, ours = path }
            zygor[key] = path
        end
    end
end

local function face(text, path)
    if not ns.Has(text, "GetFont", "SetFont") then
        return
    end
    local now, size, flags = text:GetFont()
    if type(now) ~= "string" or not ns.IsNumber(size) then
        return
    end
    local before = textsBefore[text]
    local was = before and before.ours == now and before.was or now
    if was ~= now and before.path == path then
        return
    end
    text:SetFont(path, size, flags or "")
    textsBefore[text] = { was = was, ours = (text:GetFont()), path = path } -- the game may spell the path its own way
end

local function faces(zygor)
    local path = Paint.Font()
    if not path then
        return
    end
    local number = zygor.Frame.Controls.StepNum
    face(type(number) == "table" and number.Step, path)
    local pool = type(zygor.Tabs) == "table" and zygor.Tabs.Pool
    for _, tab in pairs(type(pool) == "table" and pool or {}) do
        face(type(tab) == "table" and tab.Text, path)
    end
end

local function fontsBack(zygor)
    for key, before in pairs(fontsBefore) do
        if zygor[key] == before.ours then
            zygor[key] = before.was
        end
    end
    empty(fontsBefore)
    for text, before in pairs(textsBefore) do
        local now, size, flags = text:GetFont()
        if now == before.ours then
            text:SetFont(before.was, size, flags or "")
        end
    end
    empty(textsBefore)
end

--------------------------------------------------------------------------------------------------------------------
-- On and off
--------------------------------------------------------------------------------------------------------------------

local function dress(zygor)
    drawing, dressed = true, true
    fill(base)
    zygor.CurrentSkinStyle = ours
    local path = Paint.Font()
    if path then
        setFonts(zygor, path)
    end
    if border and border ~= zygor.Frame.Border then
        Paint.ShellOf(border):Hide()
    end
    local shell = Paint.Shell(zygor.Frame.Border)
    border = zygor.Frame.Border
    shell:Show()
    zygor.Frame:ApplySkin() -- draws the steps too
    faces(zygor)
    zygor:SendMessage("SKIN_UPDATED")
    drawing = false
end

-- Each step on its own: one that fails, or did, must not keep the others from going back.
local function undress(zygor)
    drawing, dressed = true, false
    if zygor.CurrentSkinStyle == ours then
        zygor.CurrentSkinStyle = base
    end
    empty(ours) -- whoever still inherits from it gets the player's own style through it
    ns.Try(fontsBack, zygor)
    local shell = border and Paint.ShellOf(border)
    if shell then
        shell:Hide()
    end
    border = nil
    ns.Try(function()
        zygor.Frame:ApplySkin()
    end)
    ns.Try(function()
        zygor:SendMessage("SKIN_UPDATED")
    end)
    drawing = false
end

local function apply(zygor)
    if find() ~= zygor then
        problem, aside = UNKNOWN, true
        if dressed then
            undress(zygor)
        end
        ns.RefreshPage()
        return
    end
    if zygor.CurrentSkinStyle ~= ours then
        base = zygor.CurrentSkinStyle
    end
    dress(zygor)
end

-- Puts Zygor's window in the state the switch asks for, after the fight if there is one.
local function follow()
    if not listening then
        return
    elseif InCombatLockdown() then
        ns.AfterFight("zygor", function()
            if on then
                guide.GuardLook(follow)()
            else
                follow() -- also after an error of ours, when GuardLook runs nothing any more
            end
        end)
        return
    end
    if on and not aside then
        apply(listening)
    elseif dressed then
        undress(listening)
    end
end

-- Does all of the look anew in the next frame.
local again = ns.NextFrame(guide.GuardLook(function()
    if on then
        follow()
    end
end))

local newFaces = ns.NextFrame(guide.GuardLook(function()
    if on and dressed then
        faces(listening)
    end
end))

-- Each message handler is set once and asks first if we are on: Zygor walks its list while it calls them, and taking
-- one away in that moment would skip the next AddOn's. Zygor may be in the middle of its own work, and tells of a new
-- style before it draws it, so the answer comes a frame later.
local heard = guide.GuardLook(function()
    if not on or aside or drawing then
        return
    elseif listening.CurrentSkinStyle ~= ours then -- the player has picked another style
        again()
    else -- maybe a new guide tab, with Zygor's own font
        newFaces()
    end
end)

local function begin(zygor)
    if listening ~= zygor then
        listening = zygor
        for _, message in ipairs({ "SKIN_UPDATED", "ZGV_GUIDE_LOADED", "ZGV_FRAME_VISIBILITY" }) do
            zygor:AddMessageHandler(message, heard)
        end
    end
    local frame = zygor.Frame
    if not skinned[frame] then
        skinned[frame] = true
        -- hook-reason: Zygor gives the step number its own font again here, and no message says so
        hooksecurefunc(
            frame,
            "ApplySkin",
            guide.GuardLook(function()
                if on and dressed and not drawing then
                    faces(zygor)
                end
            end)
        )
    end
    styleHandle = me.On("StyleChanged", again)
    follow()
end

local function stop()
    if stopLooking then
        stopLooking()
        stopLooking = nil
    end
    if styleHandle then
        API.Off(styleHandle)
        styleHandle = nil
    end
end

--- Puts the look on or takes it off. The window may not be there yet, and a fight makes both wait.
function Look.Set(want)
    on, aside, problem = want, false, nil
    stop()
    if not want then
        follow()
        return
    end
    local zygor = find()
    if zygor then
        begin(zygor)
        return
    end
    local strange = 0
    stopLooking = ns.Await(
        function()
            local found, why = find()
            strange = why and strange + 1 or 0
            return found or strange >= GRACE
        end,
        WAIT,
        guide.GuardLook(function()
            stopLooking = nil
            local found, why = find()
            if found then
                begin(found)
            else
                aside = true
                problem = why or "Zygor's window has not come up. Open it, then turn this switch off and on."
            end
            ns.RefreshPage()
        end)
    )
end

--- A line for the page: what the look waits for, or what is wrong with it.
function Look.Status()
    if on and stopLooking then
        return "Waiting for Zygor's window."
    elseif not problem and listening and InCombatLockdown() and (on ~= dressed) then
        return "Zygor's look changes when the fight ends."
    end
    return problem
end

--------------------------------------------------------------------------------------------------------------------
-- The tabs
--------------------------------------------------------------------------------------------------------------------

-- Zygor's window: a bar with its title, a bar with its guide tabs, then the toolbar with the step number, the steps and
-- the bar of the progress. The two bars on top stay on both of our tabs, the rest makes room for the quest list.
-- Zygor takes the height that its steps need, and in a fight too: DaylightUI's panel hangs out under it.

local tabs = { wait = WAIT }
guide.tabs = tabs

local TOP = 53 -- the two bars on top, if Zygor cannot tell
local MOST = 600 -- the most height for the list. The screen ends sooner
local UPWARD = "Zygor's window is flipped upside down, and the tabs have no place on it then. "
    .. 'Turn off "Flip viewer upside-down" in Zygor\'s options to use them.'

local hooked = {} -- windows that have our lasting hooks
local told -- the Zygor table that has our message handlers for the tabs
local unseen = {} -- what we hold out of sight without hiding it -> { alpha = its own, mouse = the frames that took it }
local stopStarting

local function growsUp(zygor)
    local profile = type(zygor.db) == "table" and zygor.db.profile
    return type(profile) == "table" and profile.resizeup and true or false
end

-- The started Zygor when all is there that the tabs need, upside down or not. Else nil, and a line for a strange one.
local function whole()
    local zygor, why = started()
    if not zygor then
        return nil, why
    end
    local frame, master = zygor.Frame, zygor.MasterFrame
    local controls = type(frame) == "table" and frame.Controls
    if
        ns.Has(zygor, "AddMessageHandler")
        and ns.IsFrame(frame)
        and ns.Has(frame, "ShowSpecialState", "StartSizing", "StopMovingOrSizing")
        and ns.IsFrame(master)
        and ns.Has(master, "StartMoving", "StopMovingOrSizing")
        and ns.IsFrame(frame.ThinFlash)
        and type(controls) == "table"
        and ns.IsFrame(controls.TabContainer)
        and ns.IsFrame(controls.Toolbar)
        and ns.IsFrame(controls.Scroll)
        and ns.IsFrame(controls.ProgressBar)
        and ns.IsFrame(controls.DefaultStateButton)
    then
        return zygor
    end
    return nil, UNKNOWN
end

-- What Zygor lays over its steps at the end of a guide: the faces to rate it with, and big buttons for the next one. It
-- makes them late, one by one, and may lend one to a popup of its own: then it is not on the window.
local ENDINGS = { "GuideRatingViewer", "NoRatingFrame", "CancelledRatingFrame", "ZygorPopupOn" }

local function endings(zygor)
    local report = type(zygor.BugReport) == "table" and zygor.BugReport.GuideRating
    local found = {}
    for _, name in ipairs(type(report) == "table" and ENDINGS or {}) do
        local frame = report[name]
        if ns.IsFrame(frame) and frame:GetParent() == zygor.Frame.Border then
            found[#found + 1] = frame
        end
    end
    return found
end

function tabs.Find()
    local zygor, why = whole()
    if not zygor then
        return nil, why
    elseif growsUp(zygor) then
        return nil, UPWARD -- its bars are at the foot then, and the panel hangs from the top
    end
    local frame, controls = zygor.Frame, zygor.Frame.Controls
    local hide = { controls.Toolbar, controls.Scroll, controls.ProgressBar, frame.ThinFlash }
    -- Zygor asks which of these show to tell how high the window must be, so they are never hidden: the big button of a
    -- window without a guide, and the endings.
    local fade = endings(zygor)
    fade[#fade + 1] = controls.DefaultStateButton
    local parts = {}
    for _, list in ipairs({ hide, fade }) do
        for _, part in ipairs(list) do
            parts[#parts + 1] = part
        end
    end
    return {
        frame = frame,
        parts = parts,
        hide = hide,
        fade = fade,
        panel = true,
        zygor = zygor,
        bars = controls.TabContainer,
    }
end

function tabs.Area(window)
    local top, bottom = window.frame:GetTop(), window.bars:GetBottom()
    if ns.IsNumber(top) and ns.IsNumber(bottom) and top > bottom then
        return top - bottom, MOST
    end
    return TOP, MOST
end

-- Zygor's action bar can stand on the window's top edge. It is a secure frame: we only read where it is.
function tabs.Edges(window)
    local frame = window.frame
    local gap = 0
    local bar = type(window.zygor.ActionBar) == "table" and window.zygor.ActionBar.Frame
    if ns.IsFrame(bar) and bar.snapped and bar:IsShown() then
        local top, own = bar:GetTop(), frame:GetTop()
        if ns.IsNumber(top) and ns.IsNumber(own) then
            gap = math.max(0, top * bar:GetEffectiveScale() / frame:GetEffectiveScale() - own)
        end
    end
    return { over = frame, overGap = gap, under = frame }
end

-- Takes the mouse from a frame and all in it, and notes those that had it. A box to type in lets go of the keys.
local function quiet(frame, had)
    if frame:IsMouseEnabled() then
        had[#had + 1] = frame
        frame:EnableMouse(false)
    end
    if frame:IsObjectType("EditBox") and frame:HasFocus() then
        frame:ClearFocus()
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        if ns.IsFrame(child) then
            quiet(child, had)
        end
    end
end

local function back(frame)
    local was = unseen[frame]
    if ns.MayMove(frame) then
        unseen[frame] = nil
        frame:SetAlpha(was.alpha)
        for _, one in ipairs(was.mouse) do
            one:EnableMouse(true)
        end
    end
end

function tabs.HideGuide(window)
    for _, part in ipairs(window.hide) do
        if part:IsShown() and ns.MayMove(part) then
            part:Hide()
        end
    end
    local still = {}
    for _, part in ipairs(window.fade) do
        still[part] = true
        if not unseen[part] and ns.MayMove(part) then
            unseen[part] = { alpha = part:GetAlpha(), mouse = {} }
            quiet(part, unseen[part].mouse)
            part:SetAlpha(0)
        end
    end
    for part in pairs(unseen) do
        if not still[part] then
            back(part) -- it is in Zygor's popup now
        end
    end
end

function tabs.ShowGuide(window)
    local frame, zygor = window.frame, window.zygor
    for part in pairs(unseen) do
        back(part)
    end
    -- Zygor shows what belongs to its state now. With a guide and no step yet it cannot, and draws itself right after.
    local special = frame.specialstate == "loading" or frame.specialstate == "select"
    if special or not zygor.CurrentGuide or type(zygor.CurrentStep) == "table" then
        frame:ShowSpecialState()
    end
end

-- Follows Zygor's guides and steps.
local function listen(zygor)
    if told == zygor then
        return
    end
    told = zygor
    local guard = guide.GuardTabs
    local title, step = zygor.CurrentGuideName, zygor.CurrentStep
    local openSoon = ns.NextFrame(guard(function()
        guide.Open(true) -- Zygor goes on to the next guide by itself too, and does not say which it was
    end))
    zygor:AddMessageHandler(
        "ZGV_GUIDE_LOADED",
        guard(function(_, _, name)
            if name ~= title then -- the same guide is loaded again now and then
                title = name
                openSoon()
            end
        end)
    )
    zygor:AddMessageHandler(
        "ZGV_STEP_CHANGED",
        guard(function()
            if zygor.CurrentStep ~= step then -- it is sent for other changes too
                step = zygor.CurrentStep
                guide.News()
            end
        end)
    )
end

-- These stay until a reload, and do nothing while the list is not on the window.
local function hook(zygor)
    listen(zygor)
    local frame, master, guard = zygor.Frame, zygor.MasterFrame, guide.GuardTabs
    if hooked[frame] then
        return
    end
    hooked[frame] = true

    local flash = frame.ThinFlash
    local up, at, rated = growsUp(zygor), nil, nil
    -- hook-reason: the last thing of each drawing, in a fight too: it has shown its parts, and may have another height
    hooksecurefunc(
        frame,
        "ShowSpecialState",
        guard(function()
            if growsUp(zygor) ~= up then
                up = not up
                guide.Changed()
            end
            local step = zygor.CurrentStep
            if type(step) == "table" and step.score and step ~= rated then
                rated = step
                guide.Open(true) -- the guide is done, and Zygor asks how it was
            end
            if not guide.Tab() then
                return
            end
            local now = table.concat({
                tostring(frame:GetWidth()),
                tostring(frame:GetHeight()),
                tostring(frame:GetEffectiveScale()),
                tostring(frame:GetTop()),
            }, " ")
            if now ~= at then
                at = now
                guide.Moved()
            end
            if guide.Tab() == "quests" then -- also after Moved: it hides nothing again
                local window = tabs.Find()
                if window then
                    tabs.HideGuide(window)
                end
            end
        end)
    )

    local function moved()
        if guide.Tab() then
            guide.Moved()
        end
    end
    -- hook-reason: Zygor's options and its reset put the window elsewhere, and no message says so
    hooksecurefunc(master, "SetPoint", guard(moved))

    local pulling = false
    local begins = guard(function()
        if guide.Tab() then
            pulling = true
            guide.Drag(true)
        end
    end)
    local ends = guard(function()
        if pulling then
            pulling = false
            guide.Drag(false)
        end
    end)
    hooksecurefunc(master, "StartMoving", begins) -- hook-reason: the list follows the window only while it is dragged
    hooksecurefunc(master, "StopMovingOrSizing", ends) -- hook-reason: the end of that
    hooksecurefunc(frame, "StartSizing", begins) -- hook-reason: the same while the player sizes it
    hooksecurefunc(frame, "StopMovingOrSizing", ends) -- hook-reason: the end of that

    flash:HookScript(
        "OnShow",
        guard(function()
            if guide.Tab() == "quests" and ns.MayMove(flash) then
                flash:Hide() -- it blinks when a step is done, a moment after the drawing
            end
        end)
    )

    local bar = zygor.ActionBar
    if ns.Has(bar, "SavePosition", "ToggleFrame") then
        local movedSoon = ns.NextFrame(guard(moved))
        hooksecurefunc(bar, "SavePosition", movedSoon) -- hook-reason: our row stands on this bar, and it has moved
        hooksecurefunc(bar, "ToggleFrame", movedSoon) -- hook-reason: the bar comes or goes
    end
end

function tabs.Hook(window)
    hook(window.zygor)
end

-- The core looks for a window it can use, and hears nothing of one it cannot. So once Zygor has started we make it look
-- again, for the line on the page. And while the window is upside down the hooks must be there all the same, or nothing
-- would tell us when the player turns it round.
function tabs.Start()
    if stopStarting then
        stopStarting()
    end
    stopStarting = ns.Await(
        function()
            local zygor, why = whole()
            return zygor ~= nil or why ~= nil or not guide.IsHost()
        end,
        WAIT,
        guide.GuardTabs(function()
            stopStarting = nil
            local zygor = whole()
            if zygor and guide.IsHost() then
                hook(zygor)
            end
            guide.Changed()
        end)
    )
end
