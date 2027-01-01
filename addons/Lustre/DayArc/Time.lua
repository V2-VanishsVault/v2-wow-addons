-- The time of day, for Day and Night (docs/plan/day-arc.md) and the Info Bar's Clock:
--
--   Time.Now(zone)              hour and minute, "local" or "realm"
--   Time.Words(hours, h, m)     as text; hours = "game" (as the game's own clock), "12" or "24"
--   Time.ToNextMinute(zone)     seconds
--   Time.Phase(h, m, rise, set) where in the day that is: 0 midnight, 0.25 sunrise, 0.5 noon, 0.75 sunset
--   Time.Sky()                  the same for the sky of the game now, and its hours of sunrise and sunset
--   Time.Tip(tip, get)          the lines of a clock's tooltip, for the Info Bar's builder (InfoBar/Tip.lua)
--
-- The sky of the game goes by the realm's clock, and only the game knows when its day begins and ends: it says "day" or
-- "night" (C_DateAndTime.IsDayTime), never an hour. So Time.Sky starts with the hours players report and puts them
-- right as soon as the game says otherwise. What it learned is saved for all characters (ADR-0175).
local _, ns = ...
if not ns.me then
    return
end

local Time = {}
ns.DayTime = Time

local DAY = 24 * 60
local RISE, SET = 5.5 * 60, 21 * 60 -- in minutes, until the game has said otherwise
-- When the day may begin and end. Outside of these the sky does not go by this clock.
local EARLY, LATE, FIRST, LAST = 3 * 60, 10 * 60, 15 * 60, 23.5 * 60
local PATIENCE = 15 -- so many minutes the sun or the moon waits at the horizon for the game

local function plain(value)
    if not issecretvalue(value) then
        return value
    end
end

--- Hour and minute here, or on the realm.
function Time.Now(zone)
    if zone == "realm" then
        local hour, minute = GetGameTime()
        return hour, minute
    end
    return tonumber(date("%H")), tonumber(date("%M"))
end

--- After a tick that came early this is a second or so, so a timer aimed with it finds the minute by itself.
function Time.ToNextMinute(zone)
    local second = zone == "realm" and GetServerTime() % 60 or tonumber(date("%S"))
    return math.max(1, 60 - second)
end

function Time.Words(hours, hour, minute)
    if hours == "24" or hours == "game" and GetCVarBool("timeMgrUseMilitaryTime") == true then
        return string.format("%02d:%02d", hour, minute)
    end
    return string.format("%d:%02d %s", (hour + 11) % 12 + 1, minute, hour < 12 and "AM" or "PM")
end

--- rise and set in hours, rise before noon and set after it. Each quarter of the day runs evenly.
function Time.Phase(hour, minute, rise, set)
    local h = hour + minute / 60
    if h < rise then
        return h / rise * 0.25
    elseif h < 12 then
        return 0.25 + (h - rise) / (12 - rise) * 0.25
    elseif h < set then
        return 0.5 + (h - 12) / (set - 12) * 0.25
    end
    return 0.75 + (h - set) / (24 - set) * 0.25
end

local function within(value, low, high)
    return type(value) == "number" and value >= low and value <= high and value or nil
end

-- The ends that wait for the game, by key: { from = where it was, to = where it is now }.
local waiting = {}

-- One end of the day is not where we thought: later than now, or now at the latest. It moves to now, each minute
-- while it waits. Far off, what we knew was wrong (another realm, an odd answer), and the hour players report is the
-- better guess, if it can be true: else the sun would lie on the horizon for hours.
local function learn(shelf, key, was, now, later, reported, low, high)
    local edge = later and now + 1 or now
    if not within(edge, low, high) then
        return was
    end
    local wait = waiting[key]
    local from = later and wait and wait.to == was and wait.from or was
    local possible = later and reported > edge or not later and reported < edge
    if possible and math.abs(edge - from) > PATIENCE then
        edge = reported
    end
    waiting[key] = later and { from = from, to = edge } or nil
    shelf[key] = edge
    return edge
end

--- Where in the day the sky of the game is, then sunrise and sunset in minutes after midnight, or nil.
function Time.Sky()
    local shelf = ns.InfoBar.Ledger.Shelf()
    local hour, minute = Time.Now("realm")
    local now, day = hour * 60 + minute, C_DateAndTime.IsDayTime() == true
    local rise, set = within(shelf.sunrise, EARLY, LATE) or RISE, within(shelf.sunset, FIRST, LAST) or SET
    if day ~= (now >= rise and now < set) then
        if now < DAY / 2 then
            rise = learn(shelf, "sunrise", rise, now, not day, RISE, EARLY, LATE)
        else
            set = learn(shelf, "sunset", set, now, day, SET, FIRST, LAST)
        end
    end
    local phase = Time.Phase(hour, minute, rise / 60, set / 60)
    if day ~= (now >= rise and now < set) then
        -- Another clock than we know: then at least the sun or the moon is right, and no hours are named.
        return (phase + 0.5) % 1
    end
    -- Hours are fractions: at the very minute of sunrise the phase can come out a hair too small, which is the moon.
    if now >= set then
        phase = math.max(0.75, phase)
    elseif now >= rise then
        phase = math.max(0.25, phase)
    end
    return phase, rise, set
end

--- "sun" or "moon", by the game's own day.
function Time.Icon()
    return C_DateAndTime.IsDayTime() and "sun" or "moon"
end

-- "2 d 5 h", "5 h 12 min", "12 min".
local function span(seconds)
    local left = math.max(1, math.ceil(seconds / 60))
    local days, hours = math.floor(left / DAY), math.floor(left % DAY / 60)
    if days > 0 then
        return string.format("%d d %d h", days, hours)
    elseif hours > 0 then
        return string.format("%d h %d min", hours, left % 60)
    end
    return string.format("%d min", left)
end

--- get("hours"), get("tipTimes") and get("tipResets") say what to show.
function Time.Tip(tip, get)
    local day = string.gsub(date("%A, %B %d"), " 0", " ")
    tip:Title(day)
    if get("tipTimes") then
        tip:Row({ icon = "clock", left = "Your time", right = Time.Words(get("hours"), Time.Now("local")) })
        tip:Row({ icon = "clock", left = "Realm time", right = Time.Words(get("hours"), Time.Now("realm")) })
    end
    local icon = Time.Icon()
    local _, rise, set = Time.Sky()
    local ends = rise and (icon == "sun" and set or rise)
    local hour, minute = Time.Now("realm")
    if ends == hour * 60 + minute + 1 then
        ends = nil -- it waits for the game, and that can take longer than this minute
    end
    tip:Row({
        icon = icon,
        left = icon == "sun" and "It is day in the game" or "It is night in the game",
        right = ends and "until about " .. Time.Words(get("hours"), math.floor(ends / 60), ends % 60),
    })
    if get("tipResets") then
        tip:Head("Resets")
        for _, reset in ipairs({
            { "Daily", C_DateAndTime.GetSecondsUntilDailyReset() },
            { "Weekly", C_DateAndTime.GetSecondsUntilWeeklyReset() },
        }) do
            local seconds = plain(reset[2])
            if type(seconds) == "number" and seconds > 0 then
                tip:Row({ left = reset[1], right = "in " .. span(seconds) })
            end
        end
    end
    local invites = plain(C_Calendar.GetNumPendingInvites())
    if type(invites) == "number" and invites > 0 then
        tip:Text(string.format("Calendar invites waiting: %d", invites), "WARN")
    end
end
