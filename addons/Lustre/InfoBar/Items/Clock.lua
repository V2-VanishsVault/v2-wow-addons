-- An Info Bar item (docs/plan/info-bar.md): the time as text, or beside a sun or a moon. The way of the sun over the
-- day is a part of its own, Day and Night (DayArc/, ADR-0143).
--
-- The game has no event for a new minute, so one timer is aimed at the next. Sun and moon follow the game's own day.
local _, ns = ...
if not ns.me then
    return
end

local IB, Time = ns.InfoBar, ns.DayTime

local DEFAULTS = {
    style = "text",
    hours = "game",
    zone = "local",
    tipTimes = true,
    tipResets = true,
}

-- The game's own calendar button at the minimap, which opens the calendar without our code in it.
local function calendarButton()
    return type(GameTimeFrame) == "table"
end

local function toggle(key, label)
    return { type = "toggle", key = key, label = label, default = DEFAULTS[key] }
end

IB.Register({
    id = "clock",
    name = "Clock",
    label = "Time",
    icon = "clock",
    events = { "DIEL_CYCLE_CHANGED", "PLAYER_ENTERING_WORLD" },
    every = function(get)
        return Time.ToNextMinute(get("zone"))
    end,
    defaults = DEFAULTS,
    options = function()
        return {
            {
                type = "dropdown",
                key = "style",
                label = "Clock",
                values = { text = "Time", day = "Sun or moon with the time" },
                default = DEFAULTS.style,
                fallback = "text", -- for who had saved the line (ADR-0143)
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
            toggle("tipTimes", "Tooltip: your time and the realm's"),
            toggle("tipResets", "Tooltip: daily and weekly reset"),
        }
    end,
    cells = function(get)
        local text = Time.Words(get("hours"), Time.Now(get("zone")))
        if get("style") == "day" then
            -- label = false: the sun or moon is the point here, also for who wants words elsewhere.
            return { { icon = Time.Icon(), label = false, text = text } }
        end
        return { { text = text } }
    end,
    tip = function(tip, get)
        Time.Tip(tip, get)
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
