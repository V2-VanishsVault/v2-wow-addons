-- Guidelime: its window in DaylightUI's look, and the tabs on it. Written from its source at version 6.027 and never
-- tried in the game. Guidelime promises none of these names, so each one is checked each time.
--
-- What to know before a change:
--   The window comes about two seconds after login, or when the player opens it, and nothing tells of it.
--   Its target and item buttons are secure children of it, so the window itself is probably locked in a fight. We
--   never show, hide, move or size it. Its other children and the window with the ongoing steps should stay free.
--   It draws itself again often, and shows its parts again then. While it does, it asks which of its parts show, to
--   decide where the next one goes. So a part of LATE below must not go before the drawing is done. The sign for
--   that is the last thing it does: it hangs the foot of its scroll frame on the window.
--   GuidelimeDataChar is the player's saved settings: only read here.
local _, ns = ...

if not ns.me then
    return
end

local guide = ns.Guides.Add({ id = "guidelime", label = "Guidelime", folders = { "Guidelime" }, tested = false })

local API, me, Paint = ns.API, ns.me, ns.Paint
local has, isFrame = ns.Has, ns.IsFrame

local UNKNOWN = "Guidelime's window is not the one we know. Update Guidelime or this AddOn."
local WAIT = 30 -- seconds to look for the window after login

local HEADER = 18 -- stays free over the list: Guidelime's lock is in that corner, and the window is dragged there
local FOOT = 5 -- its content ends so far over the window's bottom edge
local LEAST = 76 -- a place for the list that is lower than this is none
-- Its target and item buttons stand beside the window: 32 wide and 4 away, or behind its scroll bar on the right.
-- These are how far they and the bar reach, with 2 of air.
local BUTTONS, BEHIND_BAR, BAR = 38, 56, 18
local RAISE = 10 -- our row stands over the steps, should the screen push it onto the window

local lookOn = false

--- The window: what the contract asks for, and its pieces for this file. nil and a line for the page when a name is
--- missing; only nil while Guidelime has not made it.
local function find()
    local frame, ongoing, saved = _G.GuidelimeWindow, _G.GuidelimeOngoingWindow, _G.GuidelimeDataChar
    if frame == nil then
        return nil
    elseif not (isFrame(frame) and isFrame(ongoing) and type(saved) == "table") then
        return nil, UNKNOWN
    end
    local parts = {
        frame.scrollFrame or false,
        frame.titleBox or false,
        frame.pinnedStepsFrame or false,
        frame.searchBtn or false,
        frame.searchBox or false,
        ongoing,
    }
    for _, part in ipairs(parts) do
        if not isFrame(part) then
            return nil, UNKNOWN
        end
    end
    if not has(frame.titleLine, "SetAlpha", "SetColorTexture") then
        return nil, UNKNOWN
    end
    return {
        frame = frame,
        parts = parts, -- not the window itself, which is locked in a fight
        level = frame:GetFrameLevel() + RAISE,
        ongoing = ongoing,
        saved = saved,
        scroll = frame.scrollFrame,
        title = frame.titleBox,
        line = frame.titleLine,
        pinned = frame.pinnedStepsFrame,
        searchBox = frame.searchBox,
    }
end

--------------------------------------------------------------------------------------------------------------------
-- A window that comes late
--------------------------------------------------------------------------------------------------------------------

local watcher
local dress -- below

local lookCame = guide.GuardLook(function()
    if lookOn then
        dress()
    end
end)

local function came()
    local wanted = lookOn or guide.IsHost()
    if watcher and (_G.GuidelimeWindow ~= nil or not wanted) then
        watcher:UnregisterAllEvents()
    end
    if _G.GuidelimeWindow ~= nil then
        lookCame()
        guide.Changed()
    end
end

-- The player may open the window long after login, by a key, by the minimap button, or from a list or a page whose
-- functions we cannot reach. An event that comes now and then finds those.
local function watch()
    if _G.GuidelimeWindow ~= nil then
        return
    end
    if not watcher then
        watcher = CreateFrame("Frame")
        watcher:SetScript("OnEvent", function()
            ns.Try(came)
        end)
        if has(_G.Guidelime, "toggleMainFrame") then
            -- hook-reason: Guidelime makes its window here when the player opens it; the hook is on its table
            hooksecurefunc(_G.Guidelime, "toggleMainFrame", function()
                ns.Try(came)
            end)
        end
    end
    watcher:RegisterEvent("QUEST_LOG_UPDATE")
end

--------------------------------------------------------------------------------------------------------------------
-- The tabs
--------------------------------------------------------------------------------------------------------------------

local tabs = { wait = WAIT, Start = watch, Find = find }
guide.tabs = tabs

local hidden = {} -- part -> true: hidden by us, and Guidelime wants it to show
local busy = false -- we are showing or hiding a part

local function put(part, show)
    busy = true
    if show then
        part:Show()
    else
        part:Hide()
    end
    busy = false
end

-- The steps window stands elsewhere on the screen when the player has put it there. Then it is no part of this one.
local function apart(window)
    return window.saved.pinOngoingSteps == "MOVABLE"
end

local function hidePart(window, part)
    if part:IsShown() and ns.MayMove(part) and not (part == window.ongoing and apart(window)) then
        hidden[part] = true
        put(part, false)
    end
end

function tabs.Area(window)
    return HEADER, window.frame:GetHeight() - HEADER - FOOT
end

-- The player may make the window as low as a line of text.
function tabs.Folded(window)
    local _, room = tabs.Area(window)
    return room < LEAST
end

-- The ongoing steps stand on the window's top edge, under its bottom edge, in it, or elsewhere. They come, go and
-- grow all the time, so the row stays on the other side of the window if the screen has room there.
function tabs.Edges(window)
    local steps = window.ongoing:IsShown() and window.ongoing or window.frame
    local place = window.saved.pinOngoingSteps
    if place == "ABOVE" then
        return { over = steps, under = window.frame, prefer = "under" }
    elseif place == "BELOW" then
        return { over = window.frame, under = steps }
    end
    return { over = window.frame, under = window.frame }
end

-- DaylightUI's quest item buttons stand in the same column, under Guidelime's. The same answer on both tabs, since
-- Guidelime's buttons stay on both, and whether there are any now or not, so that nothing hops.
function tabs.ItemRoom(window, _, side)
    local saved = window.saved
    local here = side == "right" and "RIGHT" or "LEFT"
    local bar = side == "right" and saved.mainFrameShowScrollBar
    if saved.showTargetButtons == here or saved.showUseItemButtons == here then
        return bar and BEHIND_BAR or BUTTONS
    end
    return bar and BAR or 0
end

function tabs.HideGuide(window)
    local box = window.searchBox
    if box:IsShown() and ns.MayMove(box) then
        -- An open search moves the steps. Shown again by us it would lie over them, so Guidelime closes it.
        local close = box:GetScript("OnEscapePressed")
        if close then
            busy = true
            close(box)
            busy = false
        end
    end
    for _, part in ipairs(window.parts) do
        hidePart(window, part)
    end
    window.line:SetAlpha(0) -- not hidden: Guidelime asks it where the steps go
end

function tabs.ShowGuide(window)
    window.line:SetAlpha(1)
    for _, part in ipairs(window.parts) do
        if hidden[part] and ns.MayMove(part) then
            hidden[part] = nil
            put(part, true)
        end
    end
end

function tabs.Hook(window)
    local frame, ongoing, guard = window.frame, window.ongoing, guide.GuardTabs
    local LATE = { [window.title] = true, [window.pinned] = true, [window.searchBox] = true }

    -- If the drawing ends without the sign we know.
    local later = ns.NextFrame(guard(function()
        if guide.Tab() == "quests" then
            guide.Moved()
        end
    end))

    -- The side of the ongoing steps, and whether they show: the row hangs on both. The sides of its buttons:
    -- DaylightUI's stand behind them. Not in the middle of a drawing with Quests up: Moved() would hide the parts too
    -- soon.
    local before
    local saved = window.saved
    local function followSteps()
        local now = tostring(saved.pinOngoingSteps) .. tostring(ongoing:IsShown())
        for _, side in ipairs({ "left", "right" }) do
            now = now .. " " .. tabs.ItemRoom(window, nil, side)
        end
        if now ~= before then
            before = now
            guide.Moved()
        end
    end

    for _, part in ipairs(window.parts) do
        -- hook-reason: Guidelime shows its parts again whenever it draws itself; with Quests up they go again
        hooksecurefunc(
            part,
            "Show",
            guard(function()
                local tab = guide.Tab()
                if busy or not tab then
                    return
                elseif tab == "quests" and LATE[part] then
                    later()
                elseif tab == "quests" then
                    hidePart(window, part)
                end
                if part == ongoing and tab == "guide" then
                    followSteps()
                end
            end)
        )
        -- hook-reason: a part that Guidelime itself hides meanwhile must not come back with the Guide tab
        hooksecurefunc(
            part,
            "Hide",
            guard(function()
                if busy then
                    return
                end
                hidden[part] = nil
                if part == ongoing and guide.Tab() == "guide" then
                    followSteps()
                end
            end)
        )
    end

    local current = saved.currentGuide
    -- hook-reason: no message says that Guidelime has drawn itself; this is the last thing it does then
    hooksecurefunc(
        window.scroll,
        "SetPoint",
        guard(function(_, point)
            if busy or point ~= "BOTTOMRIGHT" then
                return
            end
            if saved.currentGuide ~= current then
                -- The player has picked a guide. The first one for a new character is Guidelime's own doing.
                local byItself = current == nil or current == ""
                current = saved.currentGuide
                guide.Open(byItself)
            end
            local tab = guide.Tab() -- in a fight still Quests
            if tab == "quests" then
                guide.Moved()
            elseif tab then
                followSteps()
            end
        end)
    )

    local followSoon = ns.NextFrame(guard(function()
        if guide.Tab() then
            followSteps()
        end
    end))
    local function followIfOn()
        if guide.Tab() then
            followSoon()
        end
    end
    if has(ongoing, "StartMoving") then
        -- hook-reason: the player pulls the steps off the window; Guidelime notes that after it, without a drawing
        hooksecurefunc(ongoing, "StartMoving", guard(followIfOn))
    end
    if isFrame(window.scroll.ScrollBar) then
        -- hook-reason: Guidelime's option for the scroll bar moves its buttons and does not draw
        hooksecurefunc(window.scroll.ScrollBar, "SetAlpha", guard(followIfOn))
    end

    local dragging = false
    if has(frame, "StartMoving", "StopMovingOrSizing") then
        -- hook-reason: the list follows the window while the player drags it, and only then
        hooksecurefunc(
            frame,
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
            frame,
            "StopMovingOrSizing",
            guard(function()
                if dragging then
                    dragging = false
                    guide.Drag(false)
                end
            end)
        )
    end
    -- hook-reason: Guidelime's options put the window back to its first place, and no message says so
    hooksecurefunc(
        frame,
        "SetPoint",
        guard(function()
            if guide.Tab() then
                guide.Moved()
            end
        end)
    )
    frame:HookScript(
        "OnSizeChanged",
        guard(function()
            if not guide.IsHost() then
                return
            end
            local placed = guide.Tab() ~= nil
            if tabs.Folded(window) == placed then -- it has become too low, or high enough again
                guide.Changed()
            elseif placed then
                guide.Moved()
            end
        end)
    )
end

--------------------------------------------------------------------------------------------------------------------
-- The look
--------------------------------------------------------------------------------------------------------------------

local look = {}
guide.look = look
look.desc = "Guidelime's window uses your DaylightUI colors, font, border and background. "
    .. "The colors Guidelime gives to words in the steps stay, and so do its text size and its background opacity. "
    .. "Off gives you back Guidelime's own look."

local dressed -- the window that has the look now
local problem -- a line for the page
local listener, stopAwait
local own = false -- it is we who change a color
local lookHooked = {} -- windows that have our lasting hooks for the look
local grounds = {} -- a window of Guidelime's -> its own colors: { fill, edge }
local texts = setmetatable({}, { __mode = "k" }) -- a text -> its own font and color, and the font we gave it
local bars = {} -- its scroll frame -> { holder, bar } of ours, and what its own scroll bar was like

local LINE = { 0.4, 0.4, 0.4 } -- the color Guidelime gives the line under its title

local function recolor(frame, fill, edge)
    own = true
    frame:SetBackdropColor(unpack(fill, 1, 4))
    frame:SetBackdropBorderColor(unpack(edge, 1, 4))
    own = false
end

local CLEAR = { 0, 0, 0, 0 }

-- The opacity the player has set in Guidelime's options, on DaylightUI's shell. At 0 Guidelime has no border either.
local function fade(frame)
    local shell, alpha = Paint.ShellOf(frame), grounds[frame].fill[4]
    alpha = ns.IsNumber(alpha) and math.min(1, math.max(0, alpha)) or 1
    API.Skin(shell, { window = true, bgAlpha = alpha })
    shell:SetShown(alpha > 0)
end

-- Guidelime's own ground out of sight, and DaylightUI's shell behind what is in the window.
local function dressGround(frame)
    grounds[frame] = grounds[frame]
        or { fill = { frame:GetBackdropColor() }, edge = { frame:GetBackdropBorderColor() } }
    recolor(frame, CLEAR, CLEAR)
    local shell = Paint.Shell(frame)
    shell:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1)) -- the title's line is drawn on the window itself
    fade(frame)
end

local function undressGround(frame)
    local shell, was = Paint.ShellOf(frame), grounds[frame]
    if shell then
        shell:Hide()
    end
    if was then
        grounds[frame] = nil
        recolor(frame, was.fill, was.edge)
    end
end

-- One of Guidelime's texts. It gives its title a font at each drawing, and a step only when it makes it.
local function dressText(box, color)
    if not has(box, "GetFont", "SetFont", "GetTextColor", "SetTextColor") then
        return
    end
    local path, size, flags = box:GetFont()
    local was = texts[box]
    if not was then
        was = { color = { box:GetTextColor() } }
        texts[box] = was
    end
    local fresh = path ~= was.path or size ~= was.size -- Guidelime has set its own again
    if fresh then
        was.font = { path, size, flags }
    end
    local face = Paint.Font()
    if face and path and (fresh or face ~= was.face) then
        box:SetFont(face, was.font[2], was.font[3] or "")
        was.path, was.size = box:GetFont()
        was.face = face
    end
    if color then
        box:SetTextColor(color[1], color[2], color[3])
    end
end

-- all = also those that have our font: after a change of DaylightUI's font or colors.
local function dressTexts(window, all)
    local colors = API.Colors()
    local title, plain = Paint.Plain(colors.TITLE), Paint.Plain(colors.TEXT)
    dressText(window.title, title)
    local steps, messages = window.frame.steps, window.frame.message
    for _, step in pairs(type(steps) == "table" and steps or {}) do -- by the step's number, with gaps
        local box = type(step) == "table" and step.textBox
        if box and (all or not texts[box]) then
            dressText(box, plain)
        end
    end
    for _, box in pairs(type(messages) == "table" and messages or {}) do
        if all or not texts[box] then
            dressText(box, plain)
        end
    end
    local wait = window.frame.waitMessage -- while Questie is not ready
    if wait and (all or not texts[wait]) then
        dressText(wait, plain)
    end
end

local function undressTexts()
    for box, was in pairs(texts) do
        if was.path and was.font[1] then
            box:SetFont(was.font[1], was.font[2], was.font[3] or "")
        end
        if ns.IsNumber(was.color[1]) then
            box:SetTextColor(unpack(was.color, 1, 4))
        end
        texts[box] = nil
    end
end

-- Guidelime's scroll bar lies outside the window's right edge, and so does ours. The player can turn it off in
-- Guidelime's options, which makes it see-through. The mouse wheel stays Guidelime's.
local function dressBar(window)
    local scroll = window.scroll
    local theirs = scroll.ScrollBar
    if not (isFrame(theirs) and has(scroll, "GetVerticalScroll", "GetVerticalScrollRange")) then
        return
    end
    local bar = bars[scroll]
    if not bar then
        local holder = CreateFrame("Frame", nil, scroll)
        holder:SetAllPoints(scroll)
        bar = { holder = holder, theirs = theirs }
        bars[scroll] = bar
        bar.bar = API.Scroll(scroll, {
            parent = holder,
            x = 8,
            wheel = false,
            read = function() -- not by the height of what is in it: Guidelime gives that the window's
                return scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange(), scroll:GetHeight()
            end,
        })
    end
    if not bar.on then
        bar.on = true
        bar.alpha = theirs:GetAlpha()
        bar.mouse = {}
        for _, piece in ipairs({ theirs, theirs.ScrollUpButton or false, theirs.ScrollDownButton or false }) do
            if isFrame(piece) then
                bar.mouse[piece] = piece:IsMouseEnabled()
                piece:EnableMouse(false)
            end
        end
    end
    own = true
    theirs:SetAlpha(0)
    own = false
    bar.holder:SetShown(bar.alpha > 0)
end

local function undressBar(window)
    local bar = bars[window.scroll]
    if not (bar and bar.on) then
        return
    end
    bar.on = false
    bar.holder:Hide()
    for piece, mouse in pairs(bar.mouse) do
        piece:EnableMouse(mouse)
    end
    own = true
    bar.theirs:SetAlpha(bar.alpha)
    own = false
end

local function paintAll(window)
    dressGround(window.frame)
    dressGround(window.ongoing)
    window.line:SetColorTexture(unpack(Paint.Plain(API.CardColors().line) or LINE))
    dressTexts(window, true)
    dressBar(window)
end

-- These stay until a reload, and do nothing while the look is off.
local function hookLook(window)
    if lookHooked[window.frame] then
        return
    end
    lookHooked[window.frame] = true
    local guard = guide.GuardLook
    for _, frame in ipairs({ window.frame, window.ongoing }) do
        for method, field in pairs({ SetBackdropColor = "fill", SetBackdropBorderColor = "edge" }) do
            -- hook-reason: the slider for the opacity in Guidelime's options colors its ground again
            hooksecurefunc(
                frame,
                method,
                guard(function(_, r, g, b, a)
                    local was = grounds[frame]
                    if not own and dressed and was then
                        was[field] = { r, g, b, a }
                        recolor(frame, CLEAR, CLEAR)
                        if field == "fill" then
                            fade(frame)
                        end
                    end
                end)
            )
        end
    end
    -- hook-reason: no message says that Guidelime has drawn itself, with new texts in its own font
    hooksecurefunc(
        window.scroll,
        "SetPoint",
        guard(function(_, point)
            if dressed and point == "BOTTOMRIGHT" then
                dressTexts(window)
            end
        end)
    )
    local theirs = window.scroll.ScrollBar
    if isFrame(theirs) then
        -- hook-reason: Guidelime's option for the scroll bar shows and hides it by its alpha
        hooksecurefunc(
            theirs,
            "SetAlpha",
            guard(function(_, alpha)
                local bar = bars[window.scroll]
                if not own and dressed and bar and bar.on then
                    bar.alpha = alpha
                    dressBar(window)
                end
            end)
        )
    end
end

function dress()
    local window, why = find()
    if window then
        for _, frame in ipairs({ window.frame, window.ongoing }) do
            local names = { "GetBackdropColor", "SetBackdropColor", "GetBackdropBorderColor", "SetBackdropBorderColor" }
            if not has(frame, unpack(names)) then
                window, why = nil, UNKNOWN
                break
            end
        end
    end
    problem = why
    if window then
        dressed = window
        hookLook(window)
        paintAll(window)
    end
    ns.RefreshPage()
end

local function undress()
    local window = dressed
    dressed, own = nil, false
    if not window then
        return
    end
    local steps = {
        function()
            undressGround(window.frame)
        end,
        function()
            undressGround(window.ongoing)
        end,
        function()
            window.line:SetColorTexture(unpack(LINE))
        end,
        undressTexts,
        function()
            undressBar(window)
        end,
    }
    for _, step in ipairs(steps) do -- one that fails must not keep the others from running
        ns.Try(step)
    end
end

function look.Set(on)
    lookOn = on
    if stopAwait then
        stopAwait()
        stopAwait = nil
    end
    if listener then
        API.Off(listener)
        listener = nil
    end
    problem = nil
    if not on then
        undress()
        return
    end
    listener = me.On(
        "StyleChanged",
        guide.GuardLook(function()
            if dressed then
                paintAll(dressed)
            end
        end)
    )
    dress()
    if _G.GuidelimeWindow == nil then
        watch()
        stopAwait = ns.Await(function()
            return _G.GuidelimeWindow ~= nil
        end, WAIT, lookCame)
    end
end

function look.Status()
    if problem then
        return problem
    elseif lookOn and not dressed then
        return "Guidelime's window gets the look when it opens."
    elseif guide.IsHost() and not guide.Tab() then
        local window = find()
        if window and window.frame:IsShown() and tabs.Folded(window) then
            return "Guidelime's window is too low for the quest tracker. Make it higher to get the tabs."
        end
    end
    return nil
end
