-- The time of day, for Day and Night (docs/plan/day-arc.md) and the Info Bar's Clock:
--
--   Time.Now(zone)              hour and minute, "local" or "realm"
--   Time.Words(hours, h, m)     as text; hours = "game" (as the game's own clock), "12" or "24"
--   Time.ToNextMinute(zone)     seconds
--   Time.Phase(h, m, rise, set) where in the day that is: 0 midnight, 0.25 sunrise, 0.5 noon, 0.75 sunset
--   Time.Tip(tip, get)          the lines of a clock's tooltip, for the Info Bar's builder (InfoBar/Tip.lua)
local _, ns = ...
if not ns.me then
    return
end

local Time = {}
ns.DayTime = Time

local DAY = 24 * 60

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
    tip:Row({ icon = icon, left = icon == "sun" and "It is day in the game" or "It is night in the game" })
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
