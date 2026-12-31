-- The weather on the frames (docs/plan/lustre.md, "Weather on the frames"): which weather it is, how much of it lies,
-- and when it melts or dries. Weather/Art.lua draws it, on the spots of FrameArt/FrameArt.lua.
--
--   ns.Weather.Read()          what the game says: kind (nil when nothing falls), how strong (0 to 1), and the raw
--                              type and intensity
--   ns.Weather.Raw()           the raw values in words, for the page and the chat
--   ns.Weather.Normal(value)   an intensity of any scale as 0 to 1
--   ns.Weather.Preview(kind)   shows that weather for a while on all frames that are picked; nil ends it
--   ns.Weather.Previews()      the kind it previews now
--   ns.Weather.Get(key), ns.Weather.art, ns.Weather.SOURCES, ns.Weather.COMBAT    for the page
--
-- Which numbers GetCurrentWeather gives for the intensity is not documented, so none is trusted: a value that cannot be
-- read counts as middling, and a type without one still shows a little.
--
-- Off means off: no event, no timer, no frame. While it is on, a timer runs only as long as something still grows or
-- melts; what falls are the game's own animations.
local _, ns = ...
if not ns.me then
    return
end

local API, me, Art = ns.API, ns.me, ns.WeatherArt
local Weather = {}
ns.Weather = Weather

local GROW, FADE, MELT = 75, 20, 6 -- seconds from nothing to all: to settle, to go outdoors, to go indoors
local PREVIEW, QUICK = 20, 5 -- how long a preview stays, and how fast it settles
local CALM = 0.6 -- how strong it is in a fight, with "less"
local SLOW, FAST = 0.5, 0.05 -- seconds between two steps
local STEPS = 150 -- as many from nothing to all are smooth enough: a slow change needs no fast timer

Weather.SOURCES = {
    { id = "real", label = "The weather outside" },
    { id = "snow", label = "Always snow" },
    { id = "rain", label = "Always rain" },
    { id = "sand", label = "Always sand" },
}
Weather.COMBAT = {
    { id = "less", label = "Fainter, nothing falls" },
    { id = "same", label = "As always" },
    { id = "none", label = "Hidden" },
}
local KINDS = {}
for _, kind in ipairs(Art.KINDS) do
    KINDS[kind] = true
end

function Weather.Get(key)
    return ns.Get("weather." .. key)
end
local get = Weather.Get

-- ---------------------------------------------------------------------------------------------
-- What the game says
-- ---------------------------------------------------------------------------------------------

local function number(value)
    if issecretvalue(value) or type(value) ~= "number" or value ~= value then
        return nil
    end
    return value
end

function Weather.Normal(value)
    value = number(value)
    if not value then
        return 0.6
    elseif value <= 0 then
        return 0.35 -- it falls, so there is some
    elseif value <= 1 then
        return value
    elseif value <= 10 then
        return value / 10
    end
    return math.min(1, value / 100)
end

local function ask()
    if type(C_Weather) ~= "table" or type(C_Weather.GetCurrentWeather) ~= "function" then
        return nil
    end
    local now = C_Weather.GetCurrentWeather()
    if issecretvalue(now) or type(now) ~= "table" then
        return nil
    end
    return now.type, now.intensity
end

function Weather.Read()
    local kind, intensity = ask()
    local names = Enum.WeatherType or {}
    local plain = number(kind)
    local found
    if plain and plain == names.Snow then
        found = "snow"
    elseif plain and plain == names.Rain then
        found = "rain"
    elseif plain and plain == names.Sandstorm then
        found = "sand"
    end
    return found, Weather.Normal(intensity), kind, intensity
end

local function word(value)
    if issecretvalue(value) then
        return "secret"
    end
    return tostring(value)
end

local function indoors()
    local inside = IsIndoors()
    return not issecretvalue(inside) and inside == true
end

function Weather.Raw()
    local kind, intensity = ask()
    local name = "unknown"
    if number(kind) then
        for key, value in pairs(Enum.WeatherType or {}) do
            if value == kind then
                name = key
            end
        end
    end
    return "type "
        .. word(kind)
        .. " ("
        .. name
        .. "), intensity "
        .. word(intensity)
        .. (indoors() and ", indoors" or ", outdoors")
end

-- ---------------------------------------------------------------------------------------------
-- How much lies now
-- ---------------------------------------------------------------------------------------------

local running, fighting = false, false
local shown, level = nil, 0 -- the weather on the frames, and how much of it, 0 to 1
local preview, ends = nil, nil
local ticker, pace
local art

-- What it should become: the weather, how much, and the seconds from nothing to all.
local function goal()
    if preview then
        return preview, 1, QUICK, MELT / 3
    end
    if not running or fighting and get("combat") == "none" then
        return nil, 0, GROW, MELT / 3
    end
    local source = get("source")
    local kind, strong
    if KINDS[source] then
        kind, strong = source, 1
    else
        kind, strong = Weather.Read()
    end
    local inside = indoors()
    if inside and get("indoors") then
        return nil, 0, GROW, MELT
    end
    return kind, kind and 0.45 + 0.55 * strong or 0, GROW, FADE
end

local function clamp(v, low, high)
    return math.max(low, math.min(high, v))
end

local function falls()
    return get("falling") and API.MotionOn() and not (fighting and get("combat") ~= "same" and not preview)
end

-- Brings one spot to where the weather is. melts: it goes away now, so snow drips.
local moves, melts = false, false
local lies = 0 -- level, times how much the player wants
local function paint(spot)
    if ns.FrameArt.Seen(spot) then
        Art.Show(spot, lies)
        if level <= 0.02 then
            Art.Move(spot, false)
        elseif melts then
            Art.Move(spot, moves and shown == "snow", true)
        else
            Art.Move(spot, moves, false)
        end
    end
end

local function strength(spot)
    local calm = fighting and not preview and get("combat") == "less"
    spot.root:SetAlpha(get("strength") * (calm and CALM or 1))
end

local function each()
    lies = level * get("amount")
    art:Each(paint)
end

local function stopTimer()
    if ticker then
        ticker:Cancel()
        ticker, pace = nil, nil
    end
end

local step, letGo
local function run(every)
    if pace ~= every then
        stopTimer()
        pace = every
        ticker = C_Timer.NewTicker(every, step)
    end
end

local function change(kind)
    shown = kind
    art:Dress()
end

-- Where to, and at which pace. Starts or ends the timer.
local function aim()
    local kind, much, up, down = goal()
    if shown ~= kind and level <= 0 and kind then
        change(kind)
    end
    local to = shown == kind and much or 0
    if not API.MotionOn() then -- nothing moves, and nothing creeps either
        if kind and shown ~= kind then
            change(kind)
            to = much
        end
        level = to
    end
    moves, melts = falls(), to < level and to == 0
    if to == level then
        if preview then
            run(SLOW) -- it still has to end
        else
            stopTimer()
        end
    else
        run(clamp((to < level and down or up) / STEPS, FAST, SLOW))
    end
    return to, up, down
end

local function refresh()
    if art then
        aim()
        each()
        if not running and not preview and level <= 0 then
            letGo() -- a preview has melted, or the player wants nothing to move and it went at once
        end
    end
end

local function forward()
    if preview and GetTime() >= ends then
        Weather.Preview(nil)
        API.RefreshOptions()
        return
    end
    local to, up, down = aim()
    if level < to then
        level = math.min(to, level + (pace or SLOW) / up)
    elseif level > to then
        level = math.max(to, level - (pace or SLOW) / down)
    end
    each()
    if level == to then
        refresh() -- done, or time for the next weather
    end
end

-- ---------------------------------------------------------------------------------------------
-- On and off
-- ---------------------------------------------------------------------------------------------

-- Lets go of all frames. Nothing of ours is left but hidden textures.
function letGo()
    stopTimer()
    preview, level, lies, shown = nil, 0, 0, nil
    if art then
        art:Each(function(spot)
            Art.Move(spot, false)
        end)
        art:Stop()
    end
end

local events
local guard = ns.Guard("weatherError", function()
    running = false
    if events then
        events:UnregisterAllEvents()
    end
    letGo()
end)
step = guard(forward)
refresh = guard(refresh)

-- The frames, looked for only once there is something to hang on them.
local function open()
    if not art then
        art = ns.FrameArt.New({
            level = 1,
            guard = guard,
            wants = function(id)
                return get("kinds." .. id) == true
            end,
            dress = function(spot)
                Art.Dress(spot, shown)
                strength(spot)
            end,
            wake = function(spot)
                spot.moves = nil -- the game ended its animations when it hid
                paint(spot)
            end,
            rest = function(spot)
                Art.Move(spot, false)
            end,
        })
        Weather.art = art
    end
    art:Start()
end

local NEWS = {
    "WEATHER_CHANGED",
    "MINIMAP_UPDATE_ZOOM", -- comes when you go under a roof or out again
    "ZONE_CHANGED",
    "ZONE_CHANGED_INDOORS",
    "ZONE_CHANGED_NEW_AREA",
    "PLAYER_ENTERING_WORLD",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
}

local heard = guard(function(_, event)
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        fighting = event == "PLAYER_REGEN_DISABLED"
        art:Each(strength)
    end
    refresh()
end)

local apply = guard(function()
    local on = get("on") == true
    if on == running then
        return
    end
    running = on
    if on then
        events = events or CreateFrame("Frame")
        events:SetScript("OnEvent", heard)
        for _, event in ipairs(NEWS) do
            events:RegisterEvent(event)
        end
        fighting = InCombatLockdown()
        open()
        refresh()
    else
        events:UnregisterAllEvents()
        events:SetScript("OnEvent", nil)
        if not preview then
            letGo()
        end
    end
end)

local begin = guard(function(kind)
    if kind then
        preview, ends = kind, GetTime() + PREVIEW
        fighting = InCombatLockdown()
        open()
        if shown ~= kind then
            level, shown = 0, nil -- at once: the player waits for it
        end
    else
        preview = nil
    end
    if art then
        art:Each(strength) -- in a fight a preview is not fainter
    end
    refresh()
end)

function Weather.Preview(kind)
    begin(KINDS[kind] and kind or nil)
end

function Weather.Previews()
    return preview
end

for _, key in ipairs({ "source", "indoors", "combat", "amount", "falling" }) do
    ns.OnSetting("weather." .. key, function()
        refresh()
    end)
end
ns.OnSetting("weather.on", apply)
ns.OnSetting(
    "weather.strength",
    guard(function()
        if art then
            art:Each(strength)
        end
    end)
)
ns.OnSetting(
    "weather.combat",
    guard(function()
        if art then
            art:Each(strength)
        end
    end)
)
for _, group in ipairs(ns.FrameArt.KINDS) do
    ns.OnSetting(
        "weather.kinds." .. group.id,
        guard(function()
            if art then
                art:Sort()
            end
        end)
    )
end
me.On("SettingChanged", function(scope, path)
    if scope == "general" and path == "motion" then
        refresh()
    end
end)
me.On("Login", apply)

-- /dui weather writes the raw values to the chat, so that a player can report them.
if type(me.RegisterCommand) == "function" then
    me.RegisterCommand("weather", function()
        ns.Say("Weather: " .. Weather.Raw() .. ".")
    end, "/dui weather - what the game says about the weather (Lustre)")
end
