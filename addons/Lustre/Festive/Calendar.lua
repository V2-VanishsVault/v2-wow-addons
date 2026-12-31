-- Which holiday it is (docs/plan/lustre.md, "Festive decorations"): from the game's calendar, else from our own dates.
--
--   ns.FestiveCalendar.Now()               the realm's time in minutes (see below); nil when the game does not say
--   ns.FestiveCalendar.Read(from, to)      the holidays in the calendar from so many months on, to so many: a list of
--                                          { id, title, first, last }, sorted by date. Or nil and the reason in words
--   ns.FestiveCalendar.Match(event, all)   which of our holidays an event is, and by what: "number", "title" or
--                                          "dates". nil when it is none
--   ns.FestiveCalendar.Pick(events, now)   the holiday of this minute, where it comes from ("calendar" or "own"),
--                                          and when that may next change
--   ns.FestiveCalendar.Own(id, year)       our own first and last minute of a holiday
--   ns.FestiveCalendar.Day(minutes)        that day in words
--   ns.FestiveCalendar.Lines()             all holidays of the calendar in words, for the chat
--
-- A time is one number here: the minutes since 1 January 1970 on the realm's own clock.
--
-- Nobody has written down which numbers (event ids) Forever gives its holidays, and the titles come in the player's
-- language. So an event is one of ours when its number is the one the holiday has in other versions of the game and its
-- dates are near ours, or when its title is the English one, or when its dates alone fit exactly one holiday. What the
-- calendar does not know at all, our own dates decide. /dui festive writes the calendar's numbers to the chat.
--
-- In a dungeon, a raid or a fight with a boss the calendar's answers can be secret values: a secret one is not read.
local _, ns = ...
if not ns.me then
    return
end

local Calendar = {}
ns.FestiveCalendar = Calendar

local DAY = 1440
local NEAR = 5 * DAY -- how far from our own first day a holiday of the calendar may start
local NEAR_NUMBER = 16 * DAY -- the same when its number fits too: the Lunar Festival has begun two weeks early
local floor, abs = math.floor, math.abs

-- number: the event ids of other versions of the game, not confirmed on Forever. title: a part of the English title.
local KNOWN = {
    winterveil = { numbers = { 141 }, title = "winter veil" },
    lunar = { numbers = { 327 }, title = "lunar festival" },
    love = { numbers = { 335, 423 }, title = "love is in the air" },
    noblegarden = { numbers = { 181 }, title = "noblegarden" },
    midsummer = { numbers = { 341 }, title = "midsummer" },
    brewfest = { numbers = { 372 }, title = "brewfest" },
    harvest = { numbers = { 321 }, title = "harvest festival" },
    hallowsend = { numbers = { 324 }, title = "hallow's end" },
}
local ORDER = { "winterveil", "lunar", "love", "noblegarden", "midsummer", "brewfest", "harvest", "hallowsend" }

-- ---------------------------------------------------------------------------------------------
-- Days as numbers
-- ---------------------------------------------------------------------------------------------

-- The days from 1 January 1970 to a date. The year is counted from March, so that a leap day is its last.
local function days(year, month, day)
    if month <= 2 then
        year, month = year - 1, month + 12
    end
    return 365 * year
        + floor(year / 4)
        - floor(year / 100)
        + floor(year / 400)
        + floor((153 * (month - 3) + 2) / 5)
        + day
        - 719469
end

local function year(minutes)
    local day = floor(minutes / DAY)
    local guess = 1970 + floor(day / 365.2425)
    if days(guess + 1, 1, 1) <= day then
        guess = guess + 1
    elseif days(guess, 1, 1) > day then
        guess = guess - 1
    end
    return guess
end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

function Calendar.Day(minutes)
    local y, day = year(minutes), floor(minutes / DAY)
    local month = 12
    while days(y, month, 1) > day do
        month = month - 1
    end
    return (day - days(y, month, 1) + 1) .. " " .. MONTHS[month] .. " " .. y
end

-- ---------------------------------------------------------------------------------------------
-- Our own dates
-- ---------------------------------------------------------------------------------------------

-- Easter Sunday, by the common rule for the Gregorian calendar.
local function easter(y)
    local a, b, c = y % 19, floor(y / 100), y % 100
    local h = (19 * a + b - floor(b / 4) - floor((b - floor((b + 8) / 25) + 1) / 3) + 15) % 30
    local l = (32 + 2 * (b % 4) + 2 * floor(c / 4) - h - c % 4) % 7
    local m = floor((a + 11 * h + 22 * l) / 451)
    local n = h + l - 7 * m + 114
    return days(y, floor(n / 31), n % 31 + 1)
end

-- Two that follow the moon: the Chinese New Year and the Mid-Autumn Festival, as month * 100 + day.
local NEW_YEAR = { 217, 206, 126, 213, 203, 123, 211, 131, 219, 208, 128 } -- from 2026
local MID_AUTUMN = { 925, 915, 1003, 922, 912, 1001, 919, 908, 927, 916, 1004 } -- from 2026

local function moon(list, y, fallback)
    local at = list[y - 2025] or fallback
    return days(y, floor(at / 100), at % 100)
end

-- First day, and how many days it lasts.
local OWN = {
    winterveil = function(y)
        return days(y, 12, 16), 18
    end,
    lunar = function(y)
        return moon(NEW_YEAR, y, 205) - 1, 15
    end,
    love = function(y)
        return days(y, 2, 5), 15
    end,
    noblegarden = function(y)
        return easter(y), 8
    end,
    midsummer = function(y)
        return days(y, 6, 21), 15
    end,
    brewfest = function(y)
        return days(y, 9, 20), 17
    end,
    harvest = function(y)
        return moon(MID_AUTUMN, y, 922) - 3, 8
    end,
    hallowsend = function(y)
        return days(y, 10, 18), 15
    end,
}

function Calendar.Own(id, y)
    local first, long = OWN[id](y)
    return first * DAY, (first + long) * DAY - 1
end

-- ---------------------------------------------------------------------------------------------
-- What the game says
-- ---------------------------------------------------------------------------------------------

local function plain(value, kind)
    return not issecretvalue(value) and type(value) == kind and value or nil
end

-- A CalendarTime as our number.
local function minutes(time)
    if not plain(time, "table") then
        return nil
    end
    local y, m, d = plain(time.year, "number"), plain(time.month, "number"), plain(time.monthDay, "number")
    if not y or not m or not d or y < 2000 or y > 2200 or m < 1 or m > 12 or d < 1 or d > 31 then
        return nil
    end
    return days(y, m, d) * DAY + (plain(time.hour, "number") or 0) * 60 + (plain(time.minute, "number") or 0)
end

function Calendar.Now()
    return minutes(C_DateAndTime.GetCurrentCalendarTime())
end

-- Whether the calendar may be read here. Else the reason.
function Calendar.Closed()
    local inside = IsInInstance()
    if issecretvalue(inside) or inside then
        return "the calendar is not read in a dungeon, a raid or a battleground"
    end
end

-- The number of the shown month and the month of now: the calendar counts its months from the one it shows.
local function shown()
    local info = plain(C_Calendar.GetMonthInfo(0), "table")
    local y, m = info and plain(info.year, "number"), info and plain(info.month, "number")
    if y and m and y > 2000 then
        return y * 12 + m
    end
end

local function thisMonth()
    local time = plain(C_DateAndTime.GetCurrentCalendarTime(), "table")
    local y, m = time and plain(time.year, "number"), time and plain(time.month, "number")
    if y and m then
        return y * 12 + m, m, y
    end
end

local function byDate(a, b)
    if a.first ~= b.first then
        return a.first < b.first
    end
    return a.title < b.title
end

function Calendar.Read(from, to)
    local closed = Calendar.Closed()
    if closed then
        return nil, closed
    end
    local now, m, y = thisMonth()
    if not now then
        return nil, "the game does not tell the date"
    end
    if not shown() then
        C_Calendar.SetAbsMonth(m, y) -- it shows no month before it was used for the first time
    end
    local base = shown()
    if not base then
        return nil, "the calendar has not answered yet"
    end
    local out, seen = {}, {}
    for month = now + from, now + to do
        local offset = month - base
        local info = plain(C_Calendar.GetMonthInfo(offset), "table")
        for day = 1, info and plain(info.numDays, "number") or 0 do
            local many = C_Calendar.GetNumDayEvents(offset, day)
            if issecretvalue(many) then
                return nil, "the calendar's answers are secret here"
            end
            for i = 1, many or 0 do
                local event = C_Calendar.GetDayEvent(offset, day, i)
                if issecretvalue(event) or event and issecretvalue(event.calendarType) then
                    return nil, "the calendar's answers are secret here"
                end
                if event and event.calendarType == "HOLIDAY" then
                    local id, title = plain(event.eventID, "number"), plain(event.title, "string") or "?"
                    local today = days(floor((month - 1) / 12), (month - 1) % 12 + 1, day) * DAY
                    local first, last = minutes(event.startTime), minutes(event.endTime)
                    -- Its own dates, when they make sense. Else each day it is listed on counts.
                    if not first or not last or last <= first or today + DAY <= first or today > last then
                        first, last = today, today + DAY - 1
                    end
                    local key = (id or "") .. title
                    local old = seen[key]
                    if old and first <= old.last + 1 then
                        old.last = math.max(old.last, last)
                    else
                        seen[key] = { id = id, title = title, first = first, last = last }
                        out[#out + 1] = seen[key]
                    end
                end
            end
        end
    end
    table.sort(out, byDate)
    return out
end

-- ---------------------------------------------------------------------------------------------
-- Which one it is
-- ---------------------------------------------------------------------------------------------

-- Whether an event lies where our own dates have a holiday. alike: it must also last about as long.
local function near(id, event, alike)
    local y = year(event.first)
    for at = y - 1, y + 1 do
        local first, last = Calendar.Own(id, at)
        if abs(first - event.first) <= (alike and NEAR or NEAR_NUMBER) then
            local part = (event.last - event.first) / (last - first)
            return not alike or part > 0.6 and part < 1.7
        end
    end
    return false
end

local function byName(event)
    local title = string.lower(event.title)
    for _, id in ipairs(ORDER) do
        local known = KNOWN[id]
        for _, number in ipairs(known.numbers) do
            if number == event.id and near(id, event) then
                return id, "number"
            end
        end
        if string.find(title, known.title, 1, true) then
            return id, "title"
        end
    end
end

function Calendar.Match(event, all)
    local id, how = byName(event)
    if id then
        return id, how
    end
    local found
    for _, one in ipairs(ORDER) do
        if near(one, event, true) then
            if found then
                return nil -- two holidays of ours start then
            end
            found = one
        end
    end
    -- Not when another event is that holiday for certain, and not when a second one fits as well.
    for _, other in ipairs(found and all or {}) do
        if other ~= event and (byName(other) == found or not byName(other) and near(found, other, true)) then
            return nil
        end
    end
    return found, found and "dates"
end

function Calendar.Pick(events, now)
    local best, began, from, change
    local function look(id, first, last, source)
        if now >= first and now <= last then
            -- Two at once: the one that began last.
            if not began or first > began then
                best, began, from = id, first, source
            end
            change = math.min(change or last + 1, last + 1)
        elseif first > now then
            change = math.min(change or first, first)
        end
    end
    local known = {}
    for _, event in ipairs(events or {}) do
        local id = Calendar.Match(event, events)
        if id then
            known[id] = true
            look(id, event.first, event.last, "calendar")
        end
    end
    local y = year(now)
    for _, id in ipairs(ORDER) do
        if not known[id] then
            for at = y - 1, y + 1 do
                local first, last = Calendar.Own(id, at)
                look(id, first, last, "own")
            end
        end
    end
    return best, from, change
end

function Calendar.Lines()
    local events, why = Calendar.Read(-1, 11)
    if not events then
        return { "No list: " .. why .. "." }
    elseif #events == 0 then
        return { "The calendar lists no holiday yet. Open it once, close it, and try again." }
    end
    local out = {}
    for _, event in ipairs(events) do
        local id, how = Calendar.Match(event, events)
        out[#out + 1] = (event.id or "no number")
            .. ": "
            .. event.title
            .. ", "
            .. Calendar.Day(event.first)
            .. " to "
            .. Calendar.Day(event.last)
            .. (id and " = " .. ns.FestiveArt.LABEL[id] .. " (by its " .. how .. ")" or "")
    end
    return out
end
