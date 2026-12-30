-- The Cursor page on the screen (docs/plan/cursor.md, ADR-0155): where the pointer is, when each of the three parts
-- shows, and DaylightUI's own cursor ring. Around.lua, Trail.lua and Ring.lua draw.
--
--   ns.Cursor.Get(key)         a setting under cursor
--   ns.Cursor.Look(part)       what the Set of a part takes: "around", "trail" or "ring"
--   ns.Cursor.TheirsOn()       whether DaylightUI's own ring is on, as the player has it now
--   ns.Cursor.RingWaits()      true while our ring is on but steps aside for DaylightUI's
--   ns.Cursor.AfterFight()     true while it does so only because DaylightUI puts its own away after the fight
--
-- Off means nothing runs: no script, no event, no timer. Something is drawn in every frame only while something shows.
-- Else, when a part waits for the mouse, a timer asks where the pointer is: the game has no event for that.
-- Nothing here is protected, takes the mouse, or touches the pointer itself.
local _, ns = ...
if not ns.me then
    return
end

local API, me = ns.API, ns.me
local Around, Trail, Ring = ns.CursorAround, ns.CursorTrail, ns.CursorRing
local Cursor = {}
ns.Cursor = Cursor

local QOL, THEIRS = "QoL", "cursorRing" -- DaylightUI's ring
local POLL = 1 / 30 -- seconds
local IN, OUT = 0.15, 0.4 -- seconds to come and to go
local REST = 3 -- seconds the mouse lies still before its next move counts as "after a rest"
-- A shake: this many turns back within this time of each other, each after a stroke of this length at least.
local TURNS, PAUSE, STROKE = 3, 0.4, 40
local LAPSE = 0.5 -- seconds without a frame after which the pointer may be anywhere: the interface was hidden
local HOLD = 0.12 -- seconds a mouse button turns the camera before the pointer counts as gone: a click is shorter

Cursor.PARTS = { "around", "trail", "ring" }
Cursor.WHENS = {
    { id = "always", label = "Always" },
    { id = "combat", label = "In combat" },
    { id = "move", label = "While the mouse moves" },
    { id = "shake", label = "When you shake the mouse" },
    { id = "rest", label = "When it moves after a rest" },
}
local WAITS = { move = true, shake = true, rest = true } -- for the mouse

local root, driver
local parts = {} -- part -> what Around, Trail or Ring made
local use, when = {}, {} -- part -> whether it is on, and its setting "when"
local running, loggedIn, queued = false, false, false
local awake, ticker = false, nil
local hooks = {}
local scale, offX, offY = 1, 0, 0
local fight, film = false, false
local turning, turningX, turningY = nil, 0, 0 -- since when a mouse button turns the camera
local left, right = false, false -- which of the two buttons do: the camera turns until both are let go
local lastFrame = 0
local px, py, movedAt, showUntil = nil, nil, 0, 0
local stay = 0 -- the setting, kept here: asking for one makes a string
local across, along = { dir = 0, far = 0, turns = 0, at = 0 }, { dir = 0, far = 0, turns = 0, at = 0 }

function Cursor.Get(key)
    return ns.Get("cursor." .. key)
end
local get = Cursor.Get

--- What a part is drawn with, from the settings.
function Cursor.Look(part)
    local set = {}
    for name in pairs(ns.Default("cursor." .. part)) do
        set[name] = get(part .. "." .. name)
    end
    set.moves = API.MotionOn()
    if part == "around" then
        set.count = get("around.counts." .. Around.Find(set.look).id) -- nil for a look without a number
    end
    return set
end

-- ---------------------------------------------------------------------------------------------
-- DaylightUI's own ring
-- ---------------------------------------------------------------------------------------------

local hold
local holding = false -- true while we take or give back our hold

function Cursor.TheirsOn()
    return API.IsModuleEnabled(QOL) and API.GetSetting(QOL, THEIRS) == true
end

-- DaylightUI's modules hear of a change after the fight. So its ring, turned off or held off in one, goes on showing
-- until then, and ours waits that long. (One event, once, and only when that happens.)
local late, lateFrame = false, nil

local function waitForPeace()
    if late or not InCombatLockdown() then
        return
    end
    late = true
    lateFrame = lateFrame or CreateFrame("Frame")
    lateFrame:SetScript("OnEvent", function(self)
        self:UnregisterAllEvents()
        late = false
        Cursor.Apply()
    end)
    lateFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- While ours is on, DaylightUI's is held off. That is never saved, and ends with ours.
local function holdTheirs(on)
    if hold and not on then
        local handle = hold
        hold = nil -- first: letting go changes the setting, which must not look like the player's doing
        holding = true
        API.Off(handle)
        holding = false
    elseif on and not hold and API.IsModuleEnabled(QOL) then
        local shows = Cursor.TheirsOn()
        holding = true
        hold = me.Override(QOL, THEIRS, false) -- nil when another plugin holds it
        holding = false
        if hold and shows then
            waitForPeace()
        end
    end
end

function Cursor.RingWaits()
    if get("ring.on") ~= true or ns.cursorError then
        return false
    end
    return late or not hold and Cursor.TheirsOn() -- not theirsKept: Quality of Life may be off
end

function Cursor.AfterFight()
    return late and Cursor.RingWaits() and get("theirsKept") ~= true
end

-- ---------------------------------------------------------------------------------------------
-- The mouse
-- ---------------------------------------------------------------------------------------------

local function pointer()
    local x, y = GetCursorPosition()
    return x / scale - offX, y / scale - offY
end

-- Whether this place of one axis makes enough turns back for a shake.
local function shook(axis, v, now)
    local d = v - axis.far
    if axis.dir ~= 0 and d * axis.dir > 0 then
        axis.far = v
    elseif math.abs(d) > STROKE then
        axis.turns = now - axis.at > PAUSE and 1 or axis.turns + 1
        axis.dir, axis.far, axis.at = d > 0 and 1 or -1, v, now
        return axis.turns > TURNS -- the first stroke is no turn
    end
    return false
end

-- Looks at where the pointer is. True when it moved.
local function watch(x, y, now)
    local moved = px ~= nil and (math.abs(x - px) > 0.5 or math.abs(y - py) > 0.5)
    if px == nil then
        px, py = x, y
        across.far, along.far = x, y
    end
    if turning and now - turning < HOLD then
        turningX, turningY = x, y
    elseif turning and math.abs(x - turningX) + math.abs(y - turningY) > 8 then
        -- The pointer stands still while the camera turns, so it does not: we missed the end.
        turning, left, right = nil, false, false
    end
    if not moved then
        return false
    end
    px, py = x, y
    local kind = when.around
    if kind == "move" then
        showUntil = now + stay
    elseif kind == "rest" and now - movedAt > REST then
        showUntil = now + stay
    elseif kind == "shake" then
        local a, b = shook(across, x, now), shook(along, y, now)
        if a or b then
            showUntil = now + stay
        end
    end
    movedAt = now
    return true
end

local function hidden(now)
    return film or turning ~= nil and now - turning >= HOLD
end

local function wants(part, now)
    if not use[part] or hidden(now) then
        return false
    end
    local kind = when[part]
    if kind == "combat" then
        return fight
    end
    return not WAITS[kind] or now < showUntil
end

-- ---------------------------------------------------------------------------------------------
-- Every frame
-- ---------------------------------------------------------------------------------------------

local wake, sleep -- below: they need the guard

-- A part comes and goes softly, but is gone at once when the pointer is.
local function fade(o, module, on, dt, gone)
    local level = o.level
    if gone then
        level = 0
    elseif on then
        level = math.min(1, level + dt / IN)
    else
        level = math.max(0, level - dt / OUT)
    end
    if level ~= o.level then
        module.Fade(o, level)
    end
    return level > 0
end

local function frame(dt)
    local now = GetTime()
    local x, y = pointer()
    if use.trail and now - lastFrame > LAPSE then
        Trail.Clear(parts.trail) -- else a line would shoot across the screen
    end
    lastFrame = now
    watch(x, y, now)
    local gone, busy = hidden(now), false
    if use.around and fade(parts.around, Around, wants("around", now), dt, gone) then
        Around.Step(parts.around, dt, x, y)
        busy = true
    end
    if use.ring and fade(parts.ring, Ring, wants("ring", now), dt, gone) then
        Ring.Step(parts.ring, dt, x, y)
        busy = true
    end
    if use.trail then
        if wants("trail", now) then
            busy = Trail.Step(parts.trail, dt, x, y) or busy
        else
            Trail.Clear(parts.trail)
        end
    end
    -- A button that was just pressed: soon the pointer may be gone.
    if not busy and not (turning and not gone) then
        sleep()
    end
end

-- Whether something may begin to show, or to hide, without an event that says so.
local function listens(now)
    return turning ~= nil or use.around and WAITS[when.around] or use.trail and wants("trail", now)
end

local function look()
    local now = GetTime()
    local x, y = pointer()
    local was = turning
    local moved = watch(x, y, now)
    if moved and wants("trail", now) or wants("around", now) or wants("ring", now) or was ~= turning then
        wake()
    elseif not listens(now) then
        sleep()
    end
end

-- ---------------------------------------------------------------------------------------------
-- On, off, and again
-- ---------------------------------------------------------------------------------------------

local function stopTicker()
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
end

local function stop()
    running, awake = false, false
    stopTicker()
    if driver then
        driver:UnregisterAllEvents()
    end
    for i, handle in pairs(hooks) do
        API.Off(handle)
        hooks[i] = nil
    end
    if root then
        root:SetScript("OnUpdate", nil)
        root:Hide()
    end
    if parts.trail then
        Trail.Clear(parts.trail)
    end
    turning, left, right, px = nil, false, false, nil
    holdTheirs(false)
end

local guard = ns.Guard("cursorError", stop)

local onUpdate = guard(function(_, elapsed)
    frame(elapsed)
end)
local onTick = guard(look)

function wake()
    if running and not awake then
        awake, lastFrame = true, GetTime()
        stopTicker()
        root:SetScript("OnUpdate", onUpdate)
        root:Show()
    end
end

function sleep()
    if awake then
        awake = false
        root:SetScript("OnUpdate", nil)
        root:Hide()
    end
    local needed = running and listens(GetTime())
    if needed and not ticker then
        ticker = C_Timer.NewTicker(POLL, onTick)
    elseif not needed then
        stopTicker()
    end
end

local CASTS = {
    "UNIT_SPELLCAST_START",
    "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_DELAYED",
    "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_CHANNEL_STOP",
}

local onEvent = guard(function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        fight = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        fight = false
    elseif event == "PLAYER_STARTED_LOOKING" or event == "PLAYER_STARTED_TURNING" then
        left = left or event == "PLAYER_STARTED_LOOKING"
        right = right or event == "PLAYER_STARTED_TURNING"
        turning = turning or GetTime()
        turningX, turningY = pointer()
    elseif event == "PLAYER_STOPPED_LOOKING" or event == "PLAYER_STOPPED_TURNING" then
        left = left and event ~= "PLAYER_STOPPED_LOOKING"
        right = right and event ~= "PLAYER_STOPPED_TURNING"
        if left or right then
            return -- the other button still turns it
        end
        if parts.trail and turning and GetTime() - turning >= HOLD then
            Trail.Break(parts.trail) -- not for a click: the pointer goes on, and so does its trail
        end
        turning = nil
    elseif event == "CINEMATIC_START" then
        film = true
    elseif event == "CINEMATIC_STOP" then
        film = false
    elseif event == "SPELL_UPDATE_COOLDOWN" then
        Ring.ReadGcd(parts.ring)
        return
    elseif string.sub(event, 1, 4) == "UNIT" then
        Ring.ReadCast(parts.ring)
        return
    else -- a loading screen, another scale or size of the screen
        turning, left, right, film = nil, false, false, false
        Cursor.Apply()
    end
    wake()
end)

local function register()
    driver:UnregisterAllEvents()
    for _, event in ipairs({
        "PLAYER_ENTERING_WORLD",
        "UI_SCALE_CHANGED",
        "DISPLAY_SIZE_CHANGED",
        "CINEMATIC_START",
        "CINEMATIC_STOP",
        "PLAYER_STARTED_LOOKING",
        "PLAYER_STOPPED_LOOKING",
        "PLAYER_STARTED_TURNING",
        "PLAYER_STOPPED_TURNING",
    }) do
        driver:RegisterEvent(event)
    end
    for _, part in ipairs(Cursor.PARTS) do
        if use[part] and when[part] == "combat" then
            driver:RegisterEvent("PLAYER_REGEN_DISABLED")
            driver:RegisterEvent("PLAYER_REGEN_ENABLED")
        end
    end
    if use.ring and get("ring.gcd") then
        driver:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    end
    if use.ring and get("ring.cast") then
        for _, event in ipairs(CASTS) do
            driver:RegisterUnitEvent(event, "player")
        end
    end
end

local function make()
    root = CreateFrame("Frame", nil, UIParent) -- so it goes with the interface: films, screenshots
    root:SetAllPoints(UIParent)
    root:SetFrameStrata("TOOLTIP") -- above every window, as the pointer is
    root:EnableMouse(false)
    driver = CreateFrame("Frame")
    driver:SetScript("OnEvent", onEvent)
end

local MODULES = { around = Around, trail = Trail, ring = Ring }

local function lay(part)
    if use[part] then
        parts[part] = parts[part] or MODULES[part].New(root)
        MODULES[part].Set(parts[part], Cursor.Look(part))
    elseif parts[part] and part == "trail" then
        Trail.Clear(parts.trail)
    elseif parts[part] then
        MODULES[part].Fade(parts[part], 0)
    end
end

local run = guard(function()
    queued = false
    -- First, so that DaylightUI's ring is off before we ask about it.
    holdTheirs(get("ring.on") == true and get("theirsKept") ~= true)
    use.around = get("around.on") == true
    use.trail = get("trail.on") == true and API.MotionOn() -- a trail is nothing but motion
    use.ring = get("ring.on") == true and not Cursor.RingWaits()
    if not (use.around or use.trail or use.ring) then
        if running then
            stop()
        end
        return
    end
    stay = get("around.stay")
    for _, part in ipairs(Cursor.PARTS) do
        when[part] = get(part .. ".when")
    end
    if not root then
        make()
    end
    if not running then
        running = true
        hooks[1] = me.On("StyleChanged", function()
            Cursor.Apply()
        end)
    end
    scale = root:GetEffectiveScale()
    offX, offY = root:GetLeft() or 0, root:GetBottom() or 0
    fight = InCombatLockdown()
    register()
    for _, part in ipairs(Cursor.PARTS) do
        lay(part)
    end
    if use.ring then
        Ring.ReadGcd(parts.ring)
        Ring.ReadCast(parts.ring)
    end
    wake()
end)

--- Puts everything as the settings say, in the next frame. Many calls are one.
function Cursor.Apply()
    if loggedIn and not queued and not ns.cursorError then
        queued = true
        C_Timer.After(0, run)
    end
end

me.On("SettingChanged", function(scope, path, value, source)
    if scope == QOL and path == THEIRS then
        if not holding and value ~= true and (get("around.on") or get("trail.on") or get("ring.on")) then
            waitForPeace()
        end
        -- The player's own choice for DaylightUI's ring wins over ours, and ends our hold. Nothing may be held or let
        -- go in here: DaylightUI is still at it.
        if source ~= "hold" and get("ring.on") == true then
            hold = nil
            ns.Set("cursor.theirsKept", value == true)
            Cursor.Apply()
        elseif source == "hold" and not holding then
            Cursor.Apply() -- another plugin took its hold or let it go
        end
    elseif scope == "general" and path == "motion" then
        Cursor.Apply()
    elseif scope == "Lustre" and (path == "cursor" or string.sub(path, 1, 7) == "cursor.") then
        if path == "cursor.ring.on" and value == true and get("theirsKept") == true then
            ns.Set("cursor.theirsKept", false) -- turned on again: ours stands in for DaylightUI's again
        end
        if path ~= "cursor.place" then
            Cursor.Apply()
        end
    end
end)

me.On("Login", function()
    loggedIn = true
    if get("around.on") or get("trail.on") or get("ring.on") then
        run()
    end
end)
