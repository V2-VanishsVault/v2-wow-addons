-- The festive decorations (docs/plan/lustre.md, "Festive decorations"): which holiday hangs on the frames, and when.
-- Festive/Calendar.lua finds the holiday of today, Festive/Art.lua draws it, on the spots of FrameArt/FrameArt.lua.
--
--   ns.Festive.Now()           the holiday on the frames now, or nil
--   ns.Festive.Today()         the holiday of today and where that comes from: "calendar" or "own". Only while the
--                              setting is "real"
--   ns.Festive.Preview(id)     shows a holiday for a while on all frames that are picked; nil ends it
--   ns.Festive.Previews()      the holiday it previews now
--   ns.Festive.Tell()          writes the calendar's holidays to the chat
--   ns.Festive.Get(key), ns.Festive.art, ns.Festive.MODES    for the page
--
-- Off means off: no event, no timer, no frame. With "real" it listens for the calendar until that has answered, and one
-- timer waits for the next midnight or the next start or end of a holiday.
local _, ns = ...
if not ns.me then
    return
end

local API, me, Art, Calendar = ns.API, ns.me, ns.FestiveArt, ns.FestiveCalendar
local Festive = {}
ns.Festive = Festive

local PREVIEW = 20 -- seconds
local AGAIN = 30 -- seconds until it asks again, while the game does not tell the date
local TRIES = 5 -- answers without any holiday, before it stops listening for the day

Festive.MODES = {
    { id = "never", label = "Never" },
    { id = "real", label = "During each holiday" },
}
for _, holiday in ipairs(Art.HOLIDAYS) do
    Festive.MODES[#Festive.MODES + 1] = { id = holiday.id, label = "Always " .. holiday.label }
end

function Festive.Get(key)
    return ns.Get("festive." .. key)
end
local get = Festive.Get

local running = false -- the setting is "real"
local today, source -- the holiday of today
local read, readOn -- what the calendar said, and the day it said it
local preview, previewTimer, dayTimer
local shown -- what hangs on the frames
local art

-- ---------------------------------------------------------------------------------------------
-- On the frames
-- ---------------------------------------------------------------------------------------------

local function paint(spot)
    if ns.FrameArt.Seen(spot) then
        local motion = API.MotionOn()
        Art.Move(spot, motion and get("twinkle"), motion and get("moves"))
    end
end

local function strength(spot)
    spot.root:SetAlpha(get("strength"))
end

local function rest(spot)
    Art.Move(spot, false, false)
end

local function clear()
    shown = nil
    if art then
        art:Each(rest)
        art:Stop()
    end
end

local guard

-- Puts up what should hang there now. again: also when it is the same holiday.
local function show(again)
    local mode = get("mode")
    local want = preview or running and today or Art.LABEL[mode] and mode or nil
    if want == shown and not again then
        return
    elseif not want then
        clear()
        return
    end
    local before = shown
    shown = want
    if not art then
        art = ns.FrameArt.New({
            level = 2, -- in front of the weather: snow lies behind the garland
            guard = guard,
            wants = function(id)
                return get("kinds." .. id) == true
            end,
            dress = function(spot)
                Art.Dress(spot, shown, get("amount"))
                strength(spot)
            end,
            wake = function(spot)
                spot.shines, spot.moves = nil, nil -- the game ended its animations when it hid
                paint(spot)
            end,
            rest = rest,
        })
        Festive.art = art
    end
    if before then
        art:Dress()
    else
        art:Start()
    end
end

-- ---------------------------------------------------------------------------------------------
-- The day
-- ---------------------------------------------------------------------------------------------

local events
local look -- below
local tries = 0

local function stopTimer(timer)
    if timer then
        timer:Cancel()
    end
end

-- Asks the calendar once a day, outdoors, and decides which holiday it is.
function look(answer)
    if not running then
        return
    end
    local now = Calendar.Now()
    if not now then
        stopTimer(dayTimer)
        dayTimer = C_Timer.NewTimer(AGAIN, function()
            look()
        end)
        return
    end
    local day = math.floor(now / 1440)
    if readOn ~= day and not Calendar.Closed() then
        if not answer then
            tries = 0
            events:RegisterEvent("CALENDAR_UPDATE_EVENT_LIST")
            C_Calendar.OpenCalendar()
        end
        local found = Calendar.Read(-1, 1)
        if found and #found > 0 then
            read, readOn = found, day
        elseif answer and found then -- an answer that is secret, or not there yet, says nothing about the day
            tries = tries + 1
            if tries >= TRIES then
                readOn = day
            end
        end
        if readOn == day then
            events:UnregisterEvent("CALENDAR_UPDATE_EVENT_LIST")
        end
    end
    local change
    local was, from = today, source
    today, source, change = Calendar.Pick(read, now)
    show()
    stopTimer(dayTimer)
    local wait = math.min((day + 1) * 1440, change or math.huge) - now
    dayTimer = C_Timer.NewTimer(math.max(1, wait) * 60 + 5, function()
        look()
    end)
    if was ~= today or from ~= source then
        API.RefreshOptions()
    end
end

local function letGo()
    running, today, source = false, nil, nil
    stopTimer(dayTimer)
    dayTimer = nil
    if events then
        events:UnregisterAllEvents()
        events:SetScript("OnEvent", nil)
    end
end

guard = ns.Guard("festiveError", function()
    letGo()
    stopTimer(previewTimer)
    preview, previewTimer = nil, nil
    clear()
end)
look = guard(look)

local heard = guard(function(_, event)
    look(event == "CALENDAR_UPDATE_EVENT_LIST")
end)

local apply = guard(function()
    local on = get("mode") == "real"
    if on and not running then
        running = true
        read, readOn = nil, nil
        events = events or CreateFrame("Frame")
        events:SetScript("OnEvent", heard)
        events:RegisterEvent("PLAYER_ENTERING_WORLD") -- out of a dungeon: now the calendar can be read
        look()
    elseif not on and running then
        letGo()
    end
    show()
end)

-- ---------------------------------------------------------------------------------------------
-- For the page
-- ---------------------------------------------------------------------------------------------

local begin = guard(function(id)
    stopTimer(previewTimer)
    preview, previewTimer = id, nil
    if id then
        previewTimer = C_Timer.NewTimer(PREVIEW, function()
            Festive.Preview(nil)
            API.RefreshOptions()
        end)
    end
    show()
end)

function Festive.Preview(id)
    begin(Art.LABEL[id] and id or nil)
end

function Festive.Previews()
    return preview
end

function Festive.Now()
    return shown
end

function Festive.Today()
    return today, source
end

local tell = guard(function()
    if not Calendar.Closed() then
        C_Calendar.OpenCalendar() -- asks the server; the answer may only be there the next time
    end
    ns.Say("The holidays in the game's calendar, with their numbers:")
    for _, line in ipairs(Calendar.Lines()) do
        ns.Say(line)
    end
end)
Festive.Tell = tell

ns.OnSetting("festive.mode", apply)
ns.OnSetting(
    "festive.amount",
    guard(function()
        if shown then
            show(true)
        end
    end)
)
ns.OnSetting(
    "festive.strength",
    guard(function()
        if shown then
            art:Each(strength)
        end
    end)
)
local repaint = guard(function()
    if shown then
        art:Each(paint)
    end
end)
ns.OnSetting("festive.twinkle", repaint)
ns.OnSetting("festive.moves", repaint)
for _, group in ipairs(ns.FrameArt.KINDS) do
    ns.OnSetting(
        "festive.kinds." .. group.id,
        guard(function()
            if shown then
                art:Sort()
            end
        end)
    )
end
me.On("SettingChanged", function(scope, path)
    if scope == "general" and path == "motion" then
        repaint()
    end
end)
me.On("Login", apply)

-- /dui festive lists the calendar's holidays, so that a player can report their numbers.
if type(me.RegisterCommand) == "function" then
    me.RegisterCommand(
        "festive",
        tell,
        "/dui festive - the holidays in the game's calendar, with their numbers (Lustre)"
    )
end
