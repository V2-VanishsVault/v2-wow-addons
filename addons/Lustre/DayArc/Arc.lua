-- Day and Night on the screen (docs/plan/day-arc.md, ADR-0143): its frame, DaylightUI's mover and fade for it, the
-- timer, the tooltip, and the ring round the minimap. Scene.lua draws it, Time.lua knows the time.
--
--   ns.DayArc.Get(key)     a setting under dayArc
--   ns.DayArc.Phase()      where in the day the game is now (Time.Sky)
--   ns.DayArc.Words()      the time as text, or nil when the player wants none
--   ns.DayArc.Look()       what Scene.Set takes
--   ns.DayArc.Around()     whether the ring belongs round the minimap
--   ns.DayArc.ForgetSpot() for "Reset page": back to where it stands by default
--
-- Off means nothing runs: no frame shown, no event, no timer. The game has no event for a new minute, so one timer is
-- aimed at the next. The frame is not protected, so it may change in a fight. It takes the mouse's motion only, never
-- its clicks: those turn the camera, as everywhere in the world.
local _, ns = ...
if not ns.me then
    return
end

local API, me, Time, Scene, Tip = ns.API, ns.me, ns.DayTime, ns.DayScene, ns.InfoBar.Tip
local Arc = {}
ns.DayArc = Arc

local KEY = "dayarc"
local PLACE = { "TOP", UIParent, "TOP", 0, -40 }

local frame, body, hover, scene, mover
local running, loggedIn, queued = false, false, false
local atMap = false -- it lies round the minimap now
-- DaylightUI has put the frame on its spot. In a fight it waits with that, and a save before would keep the wrong one.
local placed = false
local width = 0
local timer, driver
local hooks = {}

function Arc.Get(key)
    return ns.Get("dayArc." .. key)
end
local get = Arc.Get

function Arc.Phase()
    return (Time.Sky())
end

function Arc.Words()
    if get("text") then
        return Time.Words(get("hours"), Time.Now(get("zone")))
    end
end

function Arc.Look()
    return { shape = get("shape"), sky = get("sky"), land = get("land") }
end

function Arc.Around()
    return get("around") == true and Scene.Find(Scene.SHAPES, get("shape")).id == "ring"
end

-- What the clock's tooltip asks for (Time.Tip).
local function ask(key)
    if key == "hours" then
        return get("hours")
    end
    return true
end
local TIP = { id = KEY, tip = Time.Tip }

-- ---------------------------------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------------------------------

-- The sun or the moon at the time, and the words.
local function draw()
    local x, y, size = scene.At(Arc.Phase())
    scene.Say(Arc.Words(), get("textSize"), atMap)
    hover:ClearAllPoints()
    -- A ring is hollow, and what lies in it wants the mouse itself: only the sun or moon has the tooltip there.
    if get("shape") == "ring" then
        hover:SetSize(size, size)
        hover:SetPoint("CENTER", body, "BOTTOMLEFT", x, y)
    else
        hover:SetAllPoints(body)
    end
    Tip.Again(KEY)
end

local tick -- below: it needs the guard

local function aim()
    if timer then
        timer:Cancel()
    end
    timer = C_Timer.NewTicker(Time.ToNextMinute(get("zone")), tick)
end

-- How wide the ring has to be so that the minimap fits into its hole, in our frame's own units. nil while there is no
-- minimap to see.
local function mapWidth()
    if type(Minimap) ~= "table" or Minimap:IsForbidden() or not Minimap:IsVisible() then
        return nil
    end
    local wide = Minimap:GetWidth() * Minimap:GetEffectiveScale() / frame:GetEffectiveScale()
    return wide > 0 and wide / Scene.HOLE or nil
end

-- ---------------------------------------------------------------------------------------------
-- Making and placing it
-- ---------------------------------------------------------------------------------------------

local function forget()
    if mover then
        placed = false
        me.ResetMover(KEY)
        if get("newSpot") then
            ns.Set("dayArc.newSpot", false)
        end
    end
end

--- DaylightUI knows the frame only once it was on in this session, so until then the wish is saved.
function Arc.ForgetSpot()
    if mover then
        forget() -- no wish is saved: taken back at once, it would cost the player the step in DaylightUI's Undo
    else
        ns.Set("dayArc.newSpot", true)
    end
    Arc.Apply() -- round the minimap it stays there
end

local function make()
    frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("LOW") -- under every window
    frame:SetSize(1, 1)
    frame:SetPoint(PLACE[1], PLACE[2], PLACE[3], PLACE[4], PLACE[5])
    -- DaylightUI fades and scales the outer frame, so what is drawn lies on one inside it.
    body = CreateFrame("Frame", nil, frame)
    body:SetAllPoints(frame)
    scene = Scene.New(body)
    hover = CreateFrame("Frame", nil, body)
    hover:SetScript("OnEnter", function(self)
        Tip.Show(self, TIP, ask)
    end)
    hover:SetScript("OnLeave", function(self)
        Tip.Hide(self)
    end)
end

-- Not in make: DaylightUI saves the size it finds, so the frame needs its own first.
local function register()
    if mover ~= nil then
        return
    end
    placed = false
    local settings = { page = "Lustre.daynight", setting = "dayArc.on" } -- where the handle's settings button goes
    mover = me.RegisterMover(frame, KEY, "Day and Night", PLACE, settings) == true
    if not mover then
        ns.Report("Lustre: DaylightUI did not take the mover of Day and Night")
    end
    local list = { frame }
    me.RegisterFade({
        key = KEY,
        frames = function()
            return running and list or {}
        end,
        scope = "Lustre",
        path = "dayArc.fade",
        page = "Lustre.daynight", -- it shows in full while that page is open; not in DaylightUI's API.md
    })
    if get("newSpot") then
        forget()
    end
end

-- Round the minimap DaylightUI's mover rests: it would put the frame elsewhere, and there is nothing to move.
local function holdAtMap(on)
    if atMap == on then
        return
    end
    atMap = on
    if mover then
        placed = false
        me.SuspendMover(KEY, on)
    end
    -- The ring is wider than the map, and near the screen's edge the game would push it off the map's middle.
    frame:SetClampedToScreen(not on)
    if not on and not mover then
        frame:ClearAllPoints()
        frame:SetPoint(PLACE[1], PLACE[2], PLACE[3], PLACE[4], PLACE[5])
    end
end

local function lay()
    local around = Arc.Around()
    local shape = Scene.Find(Scene.SHAPES, get("shape")).id
    local wide = around and mapWidth() or get("widths." .. shape)
    local w, h = scene.Set(Arc.Look(), wide)
    local other = frame:GetWidth() ~= w or frame:GetHeight() ~= h
    width = w
    frame:SetSize(w, h)
    register()
    holdAtMap(around)
    if around then
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", Minimap, "CENTER", 0, 0)
        body:SetShown(mapWidth() ~= nil) -- gone with the map
    else
        if other and mover and placed then
            me.SaveMover(KEY) -- the corner the player pinned stays
        end
        body:Show()
    end
    hover:SetMouseMotionEnabled(get("tip") == true)
    hover:SetMouseClickEnabled(false)
end

-- ---------------------------------------------------------------------------------------------
-- On, off, and again
-- ---------------------------------------------------------------------------------------------

local function stop()
    running = false
    if timer then
        timer:Cancel()
        timer = nil
    end
    for i, handle in pairs(hooks) do
        API.Off(handle)
        hooks[i] = nil
    end
    if driver then
        driver:UnregisterAllEvents()
    end
    if frame then
        Tip.Hide(hover)
        frame:Hide()
        if mover then
            me.SuspendMover(KEY, true) -- no handle for what is not there
        end
    end
end

local guard = ns.Guard("dayArcError", stop)

tick = guard(function()
    if running then
        draw()
        aim()
    end
end)

-- The map changed: only the ring round it cares.
local follow = guard(function()
    if running and atMap then
        Arc.Apply()
    end
end)

local watched = false
local function watchMap()
    if not watched and type(Minimap) == "table" and not Minimap:IsForbidden() then
        watched = true
        for _, script in ipairs({ "OnSizeChanged", "OnShow", "OnHide" }) do
            Minimap:HookScript(script, follow)
        end
        -- The size in the game's Edit Mode scales the frame round the map: none of those scripts tells it.
        EventRegistry:RegisterCallback("Minimap.OnScaleUpdated", follow, Arc)
    end
end

local EVENTS = { "PLAYER_ENTERING_WORLD", "DIEL_CYCLE_CHANGED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }

local function start()
    running = true
    if not frame then
        make()
    end
    if not driver then
        driver = CreateFrame("Frame")
        driver:SetScript("OnEvent", function()
            Arc.Apply()
        end)
    end
    for _, event in ipairs(EVENTS) do
        driver:RegisterEvent(event)
    end
    hooks[1] = me.On("StyleChanged", function()
        Arc.Apply()
    end)
    -- Our own frame is on its spot, or the player scaled the minimap in unlock mode.
    hooks[2] = me.On(
        "FramePlaced",
        guard(function(name)
            if name == "plugin.Lustre." .. KEY then
                placed = true
            end
            local wide = atMap and mapWidth()
            if wide and math.abs(wide - width) > 0.5 then
                Arc.Apply()
            end
        end)
    )
    frame:SetAlpha(1)
    frame:Show()
end

local run = guard(function()
    queued = false
    if get("on") ~= true then
        if running then
            stop()
        end
        return
    end
    local fresh = not running
    if fresh then
        start()
    end
    if Arc.Around() then
        watchMap()
    end
    lay()
    if fresh and mover and not atMap then
        placed = false
        me.SuspendMover(KEY, false) -- after stop; places it
    end
    draw()
    aim()
end)

--- Draws it again, in the next frame. Many calls are one.
function Arc.Apply()
    if loggedIn and not queued and not ns.dayArcError and (running or get("on") == true) then
        queued = true
        C_Timer.After(0, run)
    end
end

me.On("SettingChanged", function(scope, path)
    if scope == "Lustre" and (path == "dayArc" or string.sub(path, 1, 7) == "dayArc.") and path ~= "dayArc.newSpot" then
        Arc.Apply()
    elseif scope == "Lustre" and string.sub(path, 1, 6) == "border" then
        Arc.Apply() -- the ring's borders are ours to draw again
    end
end)

me.On("Login", function()
    loggedIn = true
    if get("on") == true then
        run()
    end
end)
