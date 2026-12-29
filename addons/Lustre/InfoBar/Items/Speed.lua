-- The Info Bar's Speed item (docs/plan/info-bar.md): how fast you move, 100% = running on foot. No event tells every
-- change, so a timer reads it, but only while you move. In a fight the game may hide the number: then a bar shows it.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local RUN = 7 -- yards a second on foot; Blizzard's own page counts with it too
local MOST = 14 -- where the bar for a hidden speed is full
local MOVING, CARRIED = 0.2, 0.5 -- seconds between two reads

local moving, carried = false, false -- by foot or mount, on a flight path
local current = 0 -- the last speed we could read
local onFoot, onMount -- the fastest seen of each this session, in percent

local function percent(speed)
    return math.floor(speed / RUN * 100 + 0.5)
end

local function isPlain(value)
    return not issecretvalue(value) and type(value) == "number"
end

-- What the player asked for: the speed now, or how fast you would run or swim.
local function read(get)
    local now, run, _, swim = GetUnitSpeed("player")
    if isPlain(now) then
        current = now
    end
    if isPlain(run) and run > 0 then
        if IsMounted() then
            onMount = percent(run)
        else
            onFoot = percent(run)
        end
    end
    if get("possible") == true then
        return IsSwimming() and swim or run
    end
    return now
end

local function cells(get)
    local speed = read(get)
    if issecretvalue(speed) then
        return { { bar = { value = speed, max = MOST } } }
    elseif type(speed) ~= "number" then
        return {}
    end
    return { { text = percent(speed) .. "%" } }
end

local function tooltip(tip)
    local now, run, _, swim = GetUnitSpeed("player")
    if issecretvalue(now) then
        tip:Title("Speed")
        tip:Bar(now, MOST)
        tip:Text("The game hides the number during this fight.", "OFF")
    else
        tip:Title("Speed", type(now) == "number" and percent(now) .. "%" or nil)
    end
    local mounted = IsMounted()
    local foot, ride = onFoot, onMount
    if isPlain(run) and run > 0 then
        foot, ride = mounted and foot or percent(run), mounted and percent(run) or ride
    end
    local function row(words, value, dim)
        if value then
            tip:Row({ left = words, right = value .. "%", dim = dim })
        end
    end
    row("Running", foot, mounted)
    row("Mounted", ride, not mounted)
    if isPlain(swim) and swim > 0 then
        row("Swimming", percent(swim), not IsSwimming())
    end
    tip:Text("100% is running on foot without a bonus.", "OFF")
end

IB.Register({
    id = "speed",
    name = "Speed",
    label = "Speed",
    icon = "speed",
    events = {
        "PLAYER_STARTED_MOVING",
        "PLAYER_STOPPED_MOVING",
        "PLAYER_CONTROL_LOST",
        "PLAYER_CONTROL_GAINED",
        "PLAYER_MOUNT_DISPLAY_CHANGED",
        "SPEED_UPDATE",
        "PLAYER_ENTERING_WORLD",
        "ADDON_RESTRICTION_STATE_CHANGED",
    },
    event = function(event)
        if event == "PLAYER_STARTED_MOVING" then
            moving = true
        elseif event == "PLAYER_STOPPED_MOVING" then
            moving, current = false, 0
        elseif event == "PLAYER_CONTROL_LOST" then
            carried = true
        elseif event == "PLAYER_CONTROL_GAINED" then
            carried = false
        end
    end,
    start = function()
        -- It may be put on a bar while you run or fly.
        carried = UnitOnTaxi("player") == true
        moving, current = false, 0
    end,
    every = function(get)
        if get("possible") == true then
            return nil
        elseif moving or current > 0 then
            return MOVING
        end
        return carried and CARRIED or nil
    end,
    defaults = { possible = false },
    options = function()
        return {
            {
                type = "toggle",
                key = "possible",
                label = "How fast you could go",
                desc = "Shows your running or riding speed, also while you stand still.",
                default = false,
            },
        }
    end,
    available = function()
        return type(GetUnitSpeed) == "function"
    end,
    cells = cells,
    tip = tooltip,
})
