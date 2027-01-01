-- An Info Bar item (docs/plan/info-bar.md): the time as text, beside a sun or a moon, or as a line from midnight over
-- noon to midnight with a spark at the time.
--
-- The game has no event for a new minute, so one timer is aimed at the next. Sun and moon follow the game's own day.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local DEFAULTS = {
    style = "text",
    hours = "game",
    zone = "local",
    length = 160,
    lineText = true,
    tipTimes = true,
    tipResets = true,
}

local DAY = 24 * 60
local GLOW = 1.6 -- the spark's glow, by the height of the line

local function plain(value)
    if not issecretvalue(value) then
        return value
    end
end

-- Hour and minute here, or on the realm.
local function timeOf(zone)
    if zone == "realm" then
        local hour, minute = GetGameTime()
        return hour, minute
    end
    return tonumber(date("%H")), tonumber(date("%M"))
end

-- Whether to count to 24. "game" is what the player set for the game's own clock.
local function to24(get)
    local hours = get("hours")
    return hours == "24" or hours == "game" and GetCVarBool("timeMgrUseMilitaryTime") == true
end

local function words(get, hour, minute)
    if to24(get) then
        return string.format("%02d:%02d", hour, minute)
    end
    return string.format("%d:%02d %s", (hour + 11) % 12 + 1, minute, hour < 12 and "AM" or "PM")
end

local function dayIcon()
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

-- ---------------------------------------------------------------------------------------------
-- The line
-- ---------------------------------------------------------------------------------------------

local lines = setmetatable({}, { __mode = "k" }) -- frame -> what we drew on it

local function newLine(parent)
    local line = {}
    line.edge = parent:CreateTexture(nil, "BACKGROUND")
    line.edge:SetColorTexture(0, 0, 0, 0.6)
    line.edge:SetAllPoints(parent)
    line.sky = parent:CreateTexture(nil, "BORDER")
    line.sky:SetTexture(IB.SKY)
    line.sky:SetPoint("TOPLEFT", parent, "TOPLEFT", 1, -1)
    line.sky:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -1, 1)
    line.glow = parent:CreateTexture(nil, "ARTWORK")
    line.glow:SetTexture(ns.Texture("glow-core"))
    line.glow:SetBlendMode("ADD")
    line.glow:SetVertexColor(1, 0.93, 0.7)
    line.spark = parent:CreateTexture(nil, "OVERLAY")
    line.spark:SetColorTexture(1, 1, 1, 1)
    return line
end

-- Draws it, and answers how large it is. room = the width of a bar that stands upright, else nil.
local function drawLine(parent, height, room, length, share)
    local line = lines[parent]
    if not line then
        line = newLine(parent)
        lines[parent] = line
    end
    local wide = room or length
    local tall = math.max(6, math.floor(height * 0.5))
    local x = 1 + share * (wide - 2)
    line.glow:SetSize(tall * GLOW, tall * GLOW)
    line.glow:ClearAllPoints()
    line.glow:SetPoint("CENTER", parent, "LEFT", x, 0)
    line.spark:SetSize(2, tall)
    line.spark:ClearAllPoints()
    line.spark:SetPoint("CENTER", parent, "LEFT", x, 0)
    return wide, tall
end

-- ---------------------------------------------------------------------------------------------
-- The item
-- ---------------------------------------------------------------------------------------------

-- The game's own calendar button at the minimap, which opens the calendar without our code in it.
local function calendarButton()
    return type(GameTimeFrame) == "table"
end

local function toggle(key, label, desc, hidden)
    return { type = "toggle", key = key, label = label, desc = desc, default = DEFAULTS[key], hidden = hidden }
end

IB.Register({
    id = "clock",
    name = "Clock",
    label = "Time",
    icon = "clock",
    events = { "DIEL_CYCLE_CHANGED", "PLAYER_ENTERING_WORLD" },
    -- Until the next minute. After a tick that came early this is a second or so, so it finds the minute by itself.
    every = function(get)
        local second = get("zone") == "realm" and GetServerTime() % 60 or tonumber(date("%S"))
        return math.max(1, 60 - second)
    end,
    defaults = DEFAULTS,
    options = function(get)
        local function noLine()
            return get("style") ~= "line"
        end
        return {
            {
                type = "dropdown",
                key = "style",
                label = "Clock",
                values = { text = "Time", day = "Sun or moon with the time", line = "A line through the day" },
                default = DEFAULTS.style,
            },
            {
                type = "dropdown",
                key = "hours",
                label = "Hours",
                values = { game = "As the game's clock", ["12"] = "12 hours", ["24"] = "24 hours" },
                default = DEFAULTS.hours,
            },
            {
                type = "dropdown",
                key = "zone",
                label = "Which time",
                values = { ["local"] = "Yours", realm = "The realm's" },
                default = DEFAULTS.zone,
            },
            toggle("lineText", "Time beside the line", nil, noLine),
            {
                type = "slider",
                key = "length",
                label = "Length of the line",
                min = 60,
                max = 400,
                step = 10,
                unit = "px",
                default = DEFAULTS.length,
                hidden = noLine,
            },
            toggle("tipTimes", "Tooltip: your time and the realm's"),
            toggle("tipResets", "Tooltip: daily and weekly reset"),
        }
    end,
    cells = function(get)
        local hour, minute = timeOf(get("zone"))
        local text, style = words(get, hour, minute), get("style")
        if style == "day" then
            -- label = false: the sun or moon is the point here, also for who wants words elsewhere.
            return { { icon = dayIcon(), label = false, text = text } }
        elseif style == "line" then
            local length, share = get("length"), (hour * 60 + minute) / DAY
            local cells = {
                {
                    custom = function(parent, height, room)
                        return drawLine(parent, height, room, length, share)
                    end,
                },
            }
            if get("lineText") then
                cells[2] = { text = text }
            end
            return cells
        end
        return { { text = text } }
    end,
    tip = function(tip, get)
        local day = string.gsub(date("%A, %B %d"), " 0", " ")
        tip:Title(day)
        if get("tipTimes") then
            tip:Row({ icon = "clock", left = "Your time", right = words(get, timeOf("local")) })
            tip:Row({ icon = "clock", left = "Realm time", right = words(get, timeOf("realm")) })
        end
        local icon = dayIcon()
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
        if calendarButton() and not InCombatLockdown() then
            tip:Click("Click: open the calendar")
        end
        tip:Click("Right-click: alarm and stopwatch")
    end,
    secure = function()
        return calendarButton() and { type1 = "macro", macrotext1 = "/click GameTimeFrame" } or nil
    end,
    click = function(button)
        if button == "RightButton" then
            ToggleTimeManager()
        end
    end,
})
