-- The quest list as a tab of a guide's window. Which guide, and what its window is like, comes from its adapter in
-- Guides/ (the contract is in CLAUDE.md). This file knows no guide AddOn.
-- The guide's window stays whole. For the Quests tab the adapter hides what is in it, and we lay DaylightUI's quest
-- list over that place. The list keeps its own parent: DaylightUI looks after that. It is placed by screen
-- coordinates, never anchored to the window: a frame that a protected frame hangs on cannot move in a fight.
--
-- In a fight (ADR-0122):
--   What the player does through us is locked, and nothing opens a tab by itself. A click on a tab is ignored. What the
--   guide or a new quest asks for is kept in "asked" and happens once, after the fight.
--   Upkeep goes on: the guide and the list draw themselves, and we keep the hidden ones hidden, the list on its place,
--   and the dots and the number on the tabs right. A protected frame is left as it is and put right after the fight.
-- Two steps, for that reason:
--   held    we have borrowed the list from DaylightUI (its mover, its fade, a few settings). Taken and given back
--           only outside a fight.
--   placed  the list is on the window. When the window goes away in a fight the list goes home at once, unless the
--           game says that one of the frames is protected.
-- The quest item buttons are protected. DaylightUI places them: they stay beside the window on both tabs. Where the
-- guide has buttons of its own on that side, we only make DaylightUI's distance wider, and put it back.
local ADDON, ns = ...

if not ns.me then
    return
end

local Dock = {}
ns.Dock = Dock

local API, DUI, me = ns.API, ns.DUI, ns.me
local Guides, List, Tabs = ns.Guides, ns.List, ns.Tabs

local MOVER, FADE = "quests.tracker", "Quests.tracker" -- DaylightUI's names for the list

local PAD_LEFT, PAD_RIGHT, PAD_TOP, PAD_BOTTOM = 10, 14, 8, 8 -- the list's thumb stands right of it
local LEAST = 60 -- the list never gets less height than this
local SETTLE = 1 -- seconds after a fight in which DaylightUI still draws what the fight brought

local on = false -- the switch, and a guide to be on
local host -- the guide that has the tabs, or had them last: the list may still be on its window
local window, list -- what the adapter and List.lua found, while we use it
-- How the list was, and what we hold: { list, override, points, strata, level, clamped, hover, width, height, far }.
-- far = how much wider we have made the distance of the item buttons, in the screen's units.
local held
local placed = false
local shown -- the tab that is on the window: "guide", "quests" or nil
local wanted = "guide" -- the tab to show. Never changes in a fight
local locked = false -- in a fight
local asked -- the tab to open after the fight: { tab, byItself }
local settled = 0 -- until this time no news opens Quests: a tab asked for in the fight has just opened
local dots = {} -- tab -> true: something new on it since it was last open
local usable = false -- there is a window of the guide's that we may use
local overhang = 0 -- how far our panel hangs out under the window, in the window's units
local problem -- a line for the page
local stopWaiting -- ends the look-out for a window that comes late
local missing = false -- that look-out ended without a window
local moving = false -- the window is being dragged
local hooked = {} -- windows that have our lasting hooks
local hooks = {} -- hooks on DaylightUI's functions, which can be taken off
local known = {} -- quest id -> its progress as one string
local rows -- the quests DaylightUI drew last, when it tells us
local followers = {} -- what Dock.OnMoved was given
local watch -- while a companion has its place, what tells us of the quest list: { hooks, listeners, frame }
local events, listener

local stop -- below: gives everything back

-- An error in the tabs stops them for the guide that has them.
local guard = ns.Guard(function()
    return host and host.tabsPart
end, function()
    stop()
end)

--------------------------------------------------------------------------------------------------------------------
-- Small helpers
--------------------------------------------------------------------------------------------------------------------

-- All that must move when the list comes onto the window or leaves it.
local function maySwitch()
    for _, part in ipairs(window.parts) do
        if not ns.MayMove(part) then
            return false
        end
    end
    return ns.MayMove(list.holder) and ns.MayMove(list.view) and (list.controls == nil or ns.MayMove(list.controls))
end

-- Shows or hides a frame when that changes something and the game lets us.
local function setShown(frame, show)
    if frame and frame:IsShown() ~= show and ns.MayMove(frame) then
        frame:SetShown(show)
    end
end

local function tellFollowers()
    for _, fn in ipairs(followers) do
        ns.Try(fn)
    end
end

local function pointsOf(frame)
    local points = {}
    for i = 1, frame:GetNumPoints() do
        points[i] = { frame:GetPoint(i) }
    end
    return points
end

local function putPoints(frame, points)
    if #points == 0 then
        return
    end
    frame:ClearAllPoints()
    for _, point in ipairs(points) do
        frame:SetPoint(unpack(point, 1, 5))
    end
end

-- How many of the list's units one of the window's is.
local function ratio()
    local theirs, ours = window.frame:GetEffectiveScale(), list.holder:GetEffectiveScale()
    if ns.IsNumber(theirs) and ns.IsNumber(ours) and theirs > 0 and ours > 0 then
        return theirs / ours
    end
    return 1
end

-- Names in chat once a session what stands in the way. The page always says it. quiet = never in chat: the player
-- chose it.
local said = {}
local function block(words, quiet)
    if problem == words then
        return
    end
    problem = words
    if words and not quiet and not said[words] then
        said[words] = true
        ns.Say(words)
    end
    ns.RefreshPage()
end

--------------------------------------------------------------------------------------------------------------------
-- Sizes. The window's units, unless a name says otherwise.
--------------------------------------------------------------------------------------------------------------------

-- How far under the window's top edge the place for the list starts, and how high that place may get.
local function area()
    local top, most = host.tabs.Area(window)
    if window.panel then
        -- The panel may hang out of the window, but not out of the screen, and the row may stand under it.
        local edge = window.frame:GetTop()
        if ns.IsNumber(edge) then
            most = math.min(most, edge - top - Tabs.ROOM)
        end
    end
    return top, most
end

-- The most height the list can have.
local function room()
    local _, most = area()
    return math.max(LEAST, most - PAD_TOP - PAD_BOTTOM)
end

-- The list's height on the window.
local function listHeight()
    local height = list.tracker.contentHeight
    if not ns.IsNumber(height) then
        height = list.view:GetHeight()
    end
    return math.min(room(), height / ratio())
end

-- The room left and right of the list. DaylightUI puts the item buttons beside the list, so on their side the
-- window's edge must not reach further than their gap.
local function sides()
    local scale = window.frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local gap = list.gap / scale
    if API.GetSetting("Quests", "itemSide") == "right" then
        return PAD_LEFT, math.min(PAD_RIGHT, gap)
    end
    return math.min(PAD_LEFT, gap), PAD_RIGHT
end

-- The list's own settings for this window, in its units: { width, height }.
local function fit()
    local k = ratio()
    local padLeft, padRight = sides()
    local width = window.frame:GetWidth() - padLeft - padRight
    return math.floor(width * k + 0.5), math.floor(room() * k + 0.5)
end

-- How far under the window's top edge the list starts.
local function listTop()
    return (area()) + PAD_TOP
end

--------------------------------------------------------------------------------------------------------------------
-- Borrowing the list and giving it back, outside a fight
--------------------------------------------------------------------------------------------------------------------

local function borrowSettings()
    local width, height = fit()
    held.width, held.height = width, height
    held.override = me.Override("Quests", {
        matchMap = false,
        width = width,
        maxHeight = height,
        box = false,
        growUp = false,
    })
end

local function take()
    local holder = list.holder
    held = {
        list = list,
        far = 0,
        points = pointsOf(holder),
        strata = holder:GetFrameStrata(),
        level = holder:GetFrameLevel(),
        clamped = holder:IsClampedToScreen(),
    }
    DUI.Movers.Suspend(MOVER, true)
    if ns.Has(DUI.Fade, "Hold") then
        DUI.Fade.Hold(FADE, true)
    end
    if list.items then
        list.items:SetAlpha(1) -- they can be clicked, so they are never unseen
    end
    borrowSettings()
    if ns.Has(list.tracker, "Hovered") then
        -- The buttons All and This zone come up when the mouse is where the list is, seen or not.
        held.hover = me.Wrap(list.tracker, "Hovered", function(original, ...)
            if shown == "guide" then
                return
            end
            return original(...)
        end)
    end
end

-- The list back in its own place, as it was. May run in a fight when the list is not protected.
local function goHome()
    local was = held.list
    local steps = {
        function()
            was.view:Show()
        end,
        function()
            was.holder:SetFrameStrata(held.strata)
            was.holder:SetFrameLevel(held.level)
        end,
        function()
            was.holder:SetClampedToScreen(held.clamped)
            putPoints(was.holder, held.points)
        end,
        function()
            -- Not the opacity it had: at a login that is 0, before DaylightUI fades the list in. While we hold the
            -- fade nobody would paint it again. After the hold DaylightUI gives it the right one.
            if not was.tracker.going then
                was.holder:SetAlpha(1)
            end
        end,
    }
    for _, step in ipairs(steps) do -- one that fails must not keep the others from running
        ns.Try(step)
    end
end

-- Makes room for the guide's own buttons between the list and DaylightUI's item buttons, or takes it away. Those are
-- protected, so not in a fight: the end of a fight comes here again.
local function spread(far)
    local buttons = held.list.buttons
    if not buttons or far == held.far or InCombatLockdown() then
        return
    end
    held.far = far
    buttons.GAP = held.list.gap + far -- DaylightUI reads it each time it places them
    buttons.Follow()
end

local function spreadForGuide()
    if not (held and placed and host.tabs.ItemRoom) then
        return
    end
    local side = API.GetSetting("Quests", "itemSide") == "right" and "right" or "left"
    local far = host.tabs.ItemRoom(window, shown, side)
    far = ns.IsNumber(far) and math.max(0, far) or 0
    spread(far * window.frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
end

local function giveBack()
    ns.Try(spread, 0)
    local was = held
    local steps = {
        function()
            if was.hover then
                me.Unhook(was.hover)
            end
        end,
        function()
            if was.override then
                API.Off(was.override)
            end
        end,
        function()
            -- Paints the list and the item buttons. While DaylightUI fades the list away the hold is its own: it ends
            -- it when the list comes back.
            if ns.Has(DUI.Fade, "Hold") and not was.list.tracker.going then
                DUI.Fade.Hold(FADE, false)
            end
        end,
        function()
            DUI.Movers.Suspend(MOVER, false) -- DaylightUI puts the list where the player has it
        end,
    }
    held = nil
    for _, step in ipairs(steps) do
        ns.Try(step)
    end
end

local function needsRefit()
    local width, height = fit()
    return width ~= held.width or height ~= held.height
end

-- The settings again, for a window with another width or height. Later, and not in a fight: a drag changes them many
-- times. One redraw for both steps where DaylightUI can join them.
local refit = nil
local function refitSoon()
    if refit then
        refit:Cancel()
    end
    refit = C_Timer.NewTimer(
        0.2,
        guard(function()
            refit = nil
            if not held or not placed or InCombatLockdown() then
                return
            end
            if not needsRefit() then
                return
            end
            local function swap()
                if held.override then
                    API.Off(held.override)
                end
                borrowSettings()
            end
            if ns.Has(DUI, "Batch") then
                DUI.Batch(swap)
            else
                swap()
            end
            Dock.Update()
        end)
    )
end

local function refitIfNeeded()
    if needsRefit() then
        refitSoon()
    end
end

--------------------------------------------------------------------------------------------------------------------
-- Placing
--------------------------------------------------------------------------------------------------------------------

local function placeList()
    local frame, holder = window.frame, list.holder
    local right, top = frame:GetRight(), frame:GetTop()
    if not (ns.IsNumber(right) and ns.IsNumber(top)) or not ns.MayMove(holder) then
        return
    end
    local k = ratio()
    local _, padRight = sides()
    local x, y = (right - padRight) * k, (top - listTop()) * k
    -- The holder is higher than a short list. Kept on the screen, it would push the list up over the window's bars.
    holder:SetClampedToScreen(false)
    holder:ClearAllPoints()
    if API.GetSetting("Quests", "growUp") == true then -- the player set it just now: the list hangs from its foot
        holder:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", x, y - listHeight() * k)
    else
        holder:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x, y)
    end
    holder:SetFrameStrata(window.strata or frame:GetFrameStrata())
    holder:SetFrameLevel((window.level or frame:GetFrameLevel()) + Tabs.ABOVE)
    holder:SetAlpha(frame:GetAlpha())
end

-- Asks a window that takes the height of what is in it to do so. The others never change their size for us.
local function fitWindow()
    if host.tabs.Fit then
        host.tabs.Fit(window, PAD_TOP + listHeight() + PAD_BOTTOM, PAD_TOP + LEAST + PAD_BOTTOM)
    end
end

-- Our panel under the list, for a window that wants one. Covers the emptied part of the window at least. Gives the
-- panel when it hangs out of the window.
local function drawPanel()
    overhang = 0
    if not window.panel or shown ~= "quests" then
        Tabs.HidePanel()
        return nil
    end
    local top = area()
    local rest = window.frame:GetHeight() - top
    local height = PAD_TOP + listHeight() + PAD_BOTTOM
    local panel = Tabs.Panel(window, top, math.max(rest, height))
    overhang = math.max(0, height - rest)
    return height > rest and panel or nil
end

-- The frames the row may stand on, over and under the window.
local function edgesOf()
    local given = host.tabs.Edges and host.tabs.Edges(window) or {}
    local over, under = given.over, given.under
    if not over and not under then
        over, under = window.frame, window.frame
    end
    return {
        over = over,
        under = under,
        overGap = given.overGap or 0,
        underGap = given.underGap or 0,
        prefer = given.prefer,
    }
end

-- Whether the row stands under the window. The side the adapter prefers, or the other one when the screen ends too
-- soon there. With no room on either side it keeps its side, and the game holds it on the screen.
local function rowUnder(edges)
    if not (edges.over and edges.under) then
        return edges.over == nil
    end
    local down = edges.prefer == "under"
    local top, bottom, screen = edges.over:GetTop(), edges.under:GetBottom(), UIParent:GetHeight()
    if not (ns.IsNumber(top) and ns.IsNumber(bottom) and ns.IsNumber(screen)) then
        return down
    end
    local unit = UIParent:GetEffectiveScale()
    local scale = window.frame:GetEffectiveScale() / unit -- the row's
    local over = top * edges.over:GetEffectiveScale() / unit + (Tabs.ROOM + edges.overGap) * scale
    local under = bottom * edges.under:GetEffectiveScale() / unit - (Tabs.ROOM + edges.underGap) * scale
    local fitsOver, fitsUnder = over <= screen, under >= 0
    if down then
        return fitsUnder or not fitsOver
    end
    return fitsUnder and not fitsOver
end

-- The quests on the list. In a fight DaylightUI may paint new numbers and keep its own note of what shows as it was,
-- so what it last told us it drew comes first.
local function quests()
    local found = {}
    local drawn = rows or list.tracker.shown
    for _, entry in ipairs(type(drawn) == "table" and drawn or {}) do
        if type(entry) == "table" and entry.kind == "quest" then
            found[#found + 1] = entry
        end
    end
    return found
end

local function drawRow()
    local edges = edgesOf()
    local under = rowUnder(edges)
    local hanging = drawPanel()
    if hanging and under then
        edges.under, edges.underGap = hanging, 0
    end
    Tabs.Place(window, edges, under)
    local content = list.tracker.contentHeight
    Tabs.Draw(window, {
        tab = shown,
        locked = locked,
        count = #quests(),
        dots = dots,
        empty = shown == "quests" and ns.IsNumber(content) and content <= 1,
        top = listTop() + 12,
    })
end

local function showQuests()
    shown = "quests"
    dots.quests = nil
    host.tabs.HideGuide(window)
    if not on then
        return -- an error of the adapter's has stopped the tabs meanwhile
    end
    setShown(list.view, true)
    fitWindow()
    placeList()
end

local function showGuide()
    local back = shown == "quests"
    shown = "guide"
    dots.guide = nil
    setShown(list.view, false)
    setShown(list.controls, false)
    if back then
        host.tabs.ShowGuide(window)
        if not on then
            return
        end
    end
    placeList() -- unseen, but the item buttons stand beside it
end

-- The guide's window as its AddOn has it.
local function freeWindow()
    local back = shown == "quests"
    shown = nil
    ns.Try(Tabs.HidePanel)
    if back then
        ns.Try(host.tabs.ShowGuide, window)
    end
end

-- Takes the list off the window. A true answer: it is off.
local function unplace()
    if not placed then
        return true
    elseif not maySwitch() then
        return false
    end
    placed = false
    freeWindow()
    goHome()
    return true
end

--------------------------------------------------------------------------------------------------------------------
-- Following what happens
--------------------------------------------------------------------------------------------------------------------

local layingOut = false

-- The window was laid out, moved or sized.
local function afterLayout()
    if layingOut then
        return
    elseif not placed then
        tellFollowers()
        return
    end
    layingOut = true
    if shown == "quests" then
        host.tabs.HideGuide(window) -- what the guide has shown again
        if placed then
            fitWindow()
        end
    end
    if placed then
        placeList()
        drawRow()
        refitIfNeeded()
        spreadForGuide()
    end
    layingOut = false
    tellFollowers()
end
local layoutSafely = guard(afterLayout)

local updateSoon = ns.NextFrame(guard(function()
    Dock.Update()
end))

-- These stay until a reload, so they are set the first time the tabs are used, and do nothing while the list is
-- not on the window.
local function hookWindow()
    local frame, guide = window.frame, host
    if hooked[frame] then
        return
    end
    hooked[frame] = true
    if guide.tabs.Hook then
        guide.tabs.Hook(window)
    end
    local function follow()
        if host == guide then
            Dock.Update()
        end
    end
    -- hook-reason: a guide AddOn fades its window itself; the list on it fades along
    hooksecurefunc(
        frame,
        "SetAlpha",
        guard(function(_, alpha)
            if placed and window.frame == frame then
                list.holder:SetAlpha(alpha)
            end
        end)
    )
    frame:HookScript("OnShow", guard(follow))
    frame:HookScript("OnHide", guard(follow))
end

-- A quest's state and progress as one string, to see that something changed.
local function progressOf(quest)
    local parts = { tostring(quest.state) }
    for i, objective in ipairs(type(quest.objs) == "table" and quest.objs or {}) do
        local text = objective.text
        parts[i + 1] = (objective.done and "+" or "-") .. (issecretvalue(text) and "" or tostring(text))
    end
    return table.concat(parts, "\n")
end

-- True when a quest we knew has moved on. New ids count as nothing new: another zone brings those too.
local function readProgress()
    local moved = false
    for _, entry in ipairs(quests()) do
        local quest = entry.quest
        if type(quest) == "table" and quest.id ~= nil and not issecretvalue(quest.id) then
            local now = progressOf(quest)
            moved = moved or (known[quest.id] ~= nil and known[quest.id] ~= now)
            known[quest.id] = now
        end
    end
    return moved
end

-- What another AddOn has done to the guide's window, as a line for the page, or nil.
local function conflictOf(found)
    return host.tabs.Conflict and host.tabs.Conflict(found) or nil
end

-- Opens a tab, after the fight if there is one. Then only one thing happens: the last one asked for, but what the
-- player did goes before what a quest or a step did by itself.
local function open(tab, byItself)
    if not (locked or InCombatLockdown()) then
        Dock.Select(tab, byItself)
    elseif not (byItself and asked and not asked.byItself) then
        asked = { tab = tab, byItself = byItself }
    end
end

-- Something new, for a tab that is not open.
local function light(tab)
    if placed and shown ~= tab and not dots[tab] then
        dots[tab] = true
        drawRow()
    end
end

-- Something new in the quest log: "accepted" or "progress".
local function news(kind)
    if not placed then
        return
    elseif shown == "quests" then
        if kind == "progress" then
            light("guide") -- the guide counts the same kills and items
        end
        return
    end
    light("quests")
    if GetTime() < settled then
        return
    end
    local bring = ns.Get("bring")
    if bring == "progress" or (bring == "accepted" and kind == "accepted") then
        open("quests", true)
    end
end

local afterList = ns.NextFrame(guard(function()
    if not placed or conflictOf(window) then
        Dock.Update()
    else
        local moved = readProgress()
        afterLayout()
        if moved then
            news("progress")
        end
    end
end))

-- Hooks on DaylightUI's list. They come off with the switch.
local function hookList()
    local module = List.Module()
    if not module or hooks[1] then
        return
    end
    local tracker = module.Tracker
    hooks[1] = me.Hook(tracker, "Follow", updateSoon) -- turned on or off, or away in an instance
    hooks[2] = me.Hook(tracker, "SetHeight", afterList) -- after each redraw of the list
    if ns.Has(tracker, "ReportRows") then
        -- In a fight the list may keep its height until the end and paint only the new numbers. It tells of them here.
        hooks[3] = me.Hook(tracker, "ReportRows", function(drawn)
            rows = drawn
            afterList()
        end)
    end
end

--------------------------------------------------------------------------------------------------------------------
-- What should be, and making it so
--------------------------------------------------------------------------------------------------------------------

-- For a window that comes late and tells nobody: looks for it for as long as the adapter asks, once a start.
local function waitForWindow()
    if stopWaiting or not host.tabs.wait then
        return
    end
    local guide = host
    stopWaiting = ns.Await(
        function()
            return guide.tabs.Find() ~= nil
        end,
        guide.tabs.wait,
        guard(function(found)
            missing = not found
            Dock.Update()
            ns.RefreshPage()
        end)
    )
end

-- Looks at the guide's window and at the list. A true answer: the list belongs on the window now. A second one: not
-- on the window it is on, but on another.
local function ready()
    local found, why = host.tabs.Find()
    usable = false
    if not found then
        block(why)
        waitForWindow()
        return false
    end
    if stopWaiting then
        stopWaiting()
    end
    missing = false
    if placed and found.frame ~= window.frame then
        return false, true -- the guide has another window now: first off the old one
    end
    window = found
    local conflict = conflictOf(found)
    if conflict then
        block(conflict)
        return false
    end
    usable = true
    hookWindow()
    local current, quiet
    current, why, quiet = List.Find()
    if not current then
        block(why, quiet)
        return false
    end
    block(nil)
    if not placed and not held then
        list = current
    end
    -- A folded window has no room for a list, and a hidden one takes nothing with it.
    return window.frame:IsVisible() and not (host.tabs.Folded and host.tabs.Folded(window))
end

local function update()
    hookList()
    local belongs, other = ready()
    if not belongs then
        local off = unplace()
        if off and held and not InCombatLockdown() then
            giveBack()
        end
        if off then
            Tabs.Hide()
            if other then
                updateSoon()
            end
        end
        return
    end
    if not held then
        if InCombatLockdown() then
            return -- the window came in a fight: the tabs come after it
        end
        take()
        ns.RefreshPage()
        readProgress()
    end
    if not placed and not maySwitch() then
        return
    end
    placed = true
    if wanted == "quests" then
        showQuests()
    else
        showGuide()
    end
    if not on then
        return -- an error in one of the guide's own hooks has stopped the tabs meanwhile
    end
    if host.tabs.Placed then
        host.tabs.Placed(window)
    end
    drawRow()
    refitIfNeeded()
    spreadForGuide()
end

--- Makes the window and the list as they should be now. May be called at any time.
function Dock.Update()
    if on then
        update()
        tellFollowers()
    end
end

--- Opens a tab: "guide" or "quests". Not in a fight. byItself = not the player's doing, so it is not kept as their
--- last tab.
function Dock.Select(tab, byItself)
    wanted = tab
    if not byItself then
        ns.SetOwn("tab", tab)
    end
    if on then
        Dock.Update()
    end
end

--------------------------------------------------------------------------------------------------------------------
-- The switch
--------------------------------------------------------------------------------------------------------------------

function stop()
    on = false
    moving = false
    if stopWaiting then
        stopWaiting()
        stopWaiting = nil
    end
    missing, usable = false, false
    if window and unplace() then
        Tabs.Hide()
    end
    for _, hook in pairs(hooks) do
        ns.Try(me.Unhook, hook)
    end
    hooks = {}
    if listener then
        ns.Try(API.Off, listener)
        listener = nil
    end
    if held and not InCombatLockdown() and not placed then
        giveBack()
    end
    if events then
        events:UnregisterAllEvents()
        if held then
            events:RegisterEvent("PLAYER_REGEN_ENABLED") -- the rest goes back then
        end
    end
    known, dots, rows = {}, {}, nil
    problem, asked, settled = nil, nil, 0
    tellFollowers()
end

local function fightEnds()
    local next = asked
    asked = nil
    if next then
        -- The credit of the last kill is often drawn after the fight. It must not open Quests over this tab.
        settled = GetTime() + SETTLE
        Dock.Select(next.tab, next.byItself)
    else
        Dock.Update()
    end
end

-- The row says it, and the list is put right after the fight.
local function lock(fight)
    locked = fight
    if fight then
        settled = 0
        if placed then
            drawRow()
        end
    else
        fightEnds()
    end
end

local function onEvent(_, event)
    if not on then
        if event == "PLAYER_REGEN_ENABLED" then
            stop() -- what a fight kept us from giving back
        end
    elseif event == "QUEST_ACCEPTED" then
        guard(news)("accepted")
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        guard(lock)(event == "PLAYER_REGEN_DISABLED")
    else
        updateSoon()
    end
end

local function start()
    on, layingOut, locked = true, false, false
    window = nil -- of the guide that had the tabs before
    if host.tabs.Start then
        guard(host.tabs.Start)()
        if not on then
            return -- an error there has stopped the tabs
        end
    end
    wanted = ns.GetOwn("tab") == "quests" and "quests" or "guide"
    Tabs.OnClick(guard(function(tab)
        if not (locked or InCombatLockdown()) then
            Dock.Select(tab)
        end
    end))
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", function(...)
            ns.Try(onEvent, ...)
        end)
    end
    listener = me.On("SettingChanged", function(scope, _, _, source)
        if scope ~= ADDON and scope ~= "general" and source ~= "hold" then
            updateSoon() -- the quest tracker turned on or off
        end
    end)
    events:UnregisterAllEvents()
    events:RegisterEvent("PLAYER_ENTERING_WORLD") -- the window is there by now; an instance may hide it
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterEvent("QUEST_ACCEPTED")
    updateSoon()
end

-- The guide that should have the tabs, or nil: the one that is set up, if our switch is on.
local function wantedHost()
    local guide = Guides.Current()
    if guide and guide.tabs and ns.Get("dock") == true and not ns.Rivals.Words(guide) then
        return not ns.broken[guide.tabsPart] and guide or nil
    end
    return nil
end

local function follow()
    local guide = wantedHost()
    if on and guide ~= host or not on and held then
        ns.Try(stop)
    end
    if guide and not on then
        host = guide
        ns.Try(start)
    end
    ns.RefreshPage()
end

--- Follows our switch and the guide that is set up, after the fight if there is one.
function Dock.Follow()
    ns.AfterFight("tabs", follow)
end

--------------------------------------------------------------------------------------------------------------------
-- What an adapter calls (Core/Guides.lua). Each does nothing for a guide that does not have the tabs.
--------------------------------------------------------------------------------------------------------------------

function Dock.IsHost(guide)
    return on and host == guide
end

function Dock.TabOf(guide)
    return on and host == guide and placed and shown or nil
end

function Dock.Changed(guide)
    if Dock.IsHost(guide) then
        updateSoon()
    end
end

function Dock.Moved(guide)
    if Dock.IsHost(guide) then
        layoutSafely()
    end
end

local dragging = guard(function(row)
    if moving and placed then
        placeList()
        tellFollowers()
    else
        row:SetScript("OnUpdate", nil)
    end
end)

function Dock.Drag(guide, begins)
    if not Dock.IsHost(guide) then
        return
    elseif not begins then
        moving = false
        layoutSafely()
    elseif placed then
        moving = true
        Tabs.Row():SetScript("OnUpdate", dragging)
    end
end

function Dock.Open(guide, byItself)
    if Dock.IsHost(guide) and placed and (wanted == "quests" or asked) then
        guard(open)("guide", byItself)
    end
end

function Dock.News(guide)
    if Dock.IsHost(guide) then
        guard(light)("guide")
    end
end

--- An error has stopped this guide's tabs.
function Dock.Drop(guide)
    if host == guide then
        stop()
    end
end

--------------------------------------------------------------------------------------------------------------------
-- What a companion asks: where the window is, to stand beside it
--------------------------------------------------------------------------------------------------------------------

-- How far a frame reaches out of the window, over ("GetTop") or under it ("GetBottom"), in the window's units.
local function sticksOut(part, edge)
    local frame = window.frame
    local at, own = part[edge](part), frame[edge](frame)
    if part == frame or not (ns.IsNumber(at) and ns.IsNumber(own)) then
        return 0
    end
    local out = at * part:GetEffectiveScale() / frame:GetEffectiveScale() - own
    return math.max(0, edge == "GetTop" and out or -out)
end

-- { frame, edge, distance }, or nil.
local stand = guard(function()
    if not on or not usable or not window.frame:IsVisible() then
        return nil
    end
    local edges = edgesOf()
    if not (edges.over and edges.under) then
        return nil -- the adapter keeps the other side for the guide itself
    elseif rowUnder(edges) then
        return { window.frame, "TOP", sticksOut(edges.over, "GetTop") + edges.overGap }
    end
    local out = sticksOut(edges.under, "GetBottom") + edges.underGap
    return { window.frame, "BOTTOM", math.max(out, overhang) }
end)

--- Where an AddOn beside the guide may stand: the window's frame, its free edge ("TOP" or "BOTTOM", the one without
--- our row), and how far from that edge it must stay, in the window's units, to be clear of what the guide and we have
--- there. nil while there is no window with the tabs, or it has no free edge: then ask Dock.StandByList. Only reads,
--- so ask it in a fight too.
function Dock.Stand()
    local at = stand()
    if at then
        return at[1], at[2], at[3]
    end
    return nil
end

--- The same for DaylightUI's quest list in its own place, without a guide, with the tabs off or while the guide's
--- window is hidden: the frame to stand by, its free edge (the one the list grows to), and 0, or 0 and more under a
--- box. nil while the list is on the guide's window, away or turned off. Only reads.
function Dock.StandByList()
    if placed then
        return nil
    end
    local ok, found = ns.Try(List.Find)
    if not ok or not found then
        return nil
    end
    local box = found.tracker.box
    local frame = ns.IsFrame(box) and box:IsShown() and box or found.view
    return frame, API.GetSetting("Quests", "growUp") == true and "TOP" or "BOTTOM", 0
end

--- Calls fn() whenever the answer of Dock.Stand or Dock.StandByList may be another one: the window or the list came,
--- went, moved, was sized or dragged, or a tab changed. That is often, in a fight too, so fn compares before it moves
--- anything. fn has a guard of its own. It stays until a reload, but without a companion that has its place on only
--- the tabs tell it anything.
function Dock.OnMoved(fn)
    followers[#followers + 1] = fn
end

local tellSoon = ns.NextFrame(tellFollowers)

local sized = {} -- views of DaylightUI's that have our lasting hook

-- DaylightUI lets the list glide to a new height: SetHeight runs once, at the start, and the view then gets another
-- height each frame. This hook stays until a reload, and does nothing while no companion has its place on.
local function watchView(view)
    if ns.IsFrame(view) and not sized[view] then
        sized[view] = true
        view:HookScript("OnSizeChanged", function()
            if watch and not placed then
                tellSoon()
            end
        end)
    end
end

-- The quest module may start after us, and it may make its list later still, so each piece of news tries again. A new
-- list is news: DaylightUI tells that it has placed it.
local function watchList()
    local module = watch and List.Module()
    if not module then
        return
    end
    if not watch.hooks then
        watch.hooks = {
            me.Hook(module.Tracker, "Follow", tellSoon),
            me.Hook(module.Tracker, "SetHeight", tellSoon),
        }
    end
    watchView(module.Tracker.view)
end

--- While a companion has its place we listen to the quest list for it, also without tabs. want = one has.
function Dock.Watch(want)
    if want == (watch ~= nil) then
        return
    elseif not want then
        local was = watch
        watch = nil
        was.frame:UnregisterAllEvents()
        for _, hook in ipairs(was.hooks or {}) do
            ns.Try(me.Unhook, hook)
        end
        for _, listening in ipairs(was.listeners) do
            ns.Try(API.Off, listening)
        end
        return
    end
    local function heard()
        ns.Try(watchList)
        tellSoon()
    end
    watch = { frame = Dock.watcher or CreateFrame("Frame") }
    Dock.watcher = watch.frame -- frames cannot be thrown away
    watch.frame:SetScript("OnEvent", heard)
    for _, event in ipairs({
        "PLAYER_ENTERING_WORLD",
        "PLAYER_REGEN_ENABLED",
        "UI_SCALE_CHANGED",
        "DISPLAY_SIZE_CHANGED",
    }) do
        watch.frame:RegisterEvent(event)
    end
    watch.listeners = {
        me.On("FramePlaced", heard), -- DaylightUI has put one of its frames in its place
        me.On("SettingChanged", function(scope)
            if scope ~= ADDON then
                heard()
            end
        end),
    }
    ns.Try(watchList)
end

--- A line for the page while something is in the way, else nil.
function Dock.Status()
    local guide = Guides.Current()
    if guide and ns.broken[guide.tabsPart] and ns.Get("dock") then
        return ns.ErrorWords("the tabs")
    elseif InCombatLockdown() and wantedHost() ~= (on and host or nil) then
        return "You are in a fight. The tabs change when it ends."
    elseif not on then
        return held and "The quest tracker goes back to its place when the fight ends." or nil
    elseif problem then
        return problem
    elseif missing then
        return host.label .. "'s window has not come up yet. The tabs join it when it does."
    elseif usable and not held and InCombatLockdown() then
        return "Your quest list joins the window when the fight ends."
    elseif held and not held.override then
        return "Another AddOn holds the size of the quest tracker, so the list may not fit the window."
    end
    return nil
end

--- What we have on the window, for the specs: { on, held, placed, shown, locked, dots = { guide, quests } }.
function Dock.State()
    return { on = on, held = held ~= nil, placed = placed, shown = shown, locked = locked, dots = dots }
end
