-- DaylightUI's scenes (docs/plan/lustre.md, "Banners and scenes", ADR-0142): the pictures along the bottom while you
-- fish, craft or sit at a campfire. How high they lie, how strong they are, and layers of our own that move in them.
--
--   ns.Scenes.LOOKS, ns.Scenes.HEIGHTS, ns.Scenes.EXTRAS, ns.Scenes.PLAYS    for the page
--   ns.Scenes.Get(key)       a setting under scenes
--   ns.Scenes.Preview(id)    plays DaylightUI's own preview of one; false when there is none
--   ns.Scenes.Works()        whether this DaylightUI has all we need
--
-- Its two frames are plain ones over the whole screen that take no mouse, so an AddOn may move them to another strata
-- (a layer of the screen) at any time. We check that each time. The shade at death (Last light) is a frame of its own;
-- it is never named here, because raised it would darken everything.
--
-- The look: "photo" puts our own photoreal art (SceneArt.lua) in the place of theirs, "daylight" leaves theirs. With
-- DaylightUI's look, and the height, the strength and all layers as they come, there is no hook and no frame of ours.
local _, ns = ...
if not ns.me then
    return
end

local API, me, Kit, Art = ns.API, ns.me, ns.BannerKit, ns.SceneArt
local Scenes = {}
ns.Scenes = Scenes

local QOL = "QoL"
local FISH, FIRE = "DaylightUIFishScene", "DaylightUICampfire"
local NAMES = { FISH, FIRE }
local FADE = 0.6 -- seconds a layer of ours comes and goes in
local LOOK = 0.25 -- seconds between two looks at the windows, while a raised scene shows
local TOP = 9000 -- above everything on a strata, with room for ours: the game's levels end at 10000
local SMALL = 60 -- what is not as wide and high as this is no window
local LINE = 0.095 -- how high the water stands in DaylightUI's scene, as a part of the screen

-- Bars and unit frames lie on the strata MEDIUM or lower, DaylightUI's info panel with the minimap, the chat and the
-- meter on LOW, and most windows on MEDIUM. level: ours lies above all of that strata up to there (the game's pet bar
-- is at 70). A window comes to the front when it opens or is clicked; spot() keeps ours below the lowest that is open.
Scenes.HEIGHTS = {
    { id = "back", label = "Behind everything" },
    { id = "bars", label = "Above the bars", level = 120 },
    { id = "windows", label = "Above all but windows", level = 400 },
}
Scenes.LOOKS = {
    { id = "photo", label = "Photoreal" },
    { id = "daylight", label = "DaylightUI's own" },
}
Scenes.PLAYS = {
    { id = "water", label = "Fishing", key = "fishScene" },
    { id = "forge", label = "Forge", key = "forgeScene" },
    { id = "brew", label = "Brewing", key = "brewScene" },
    { id = "workshop", label = "Workshop", key = "workshopScene" },
    { id = "sewing", label = "Sewing", key = "sewingScene" },
    { id = "campfire", label = "Campfire", key = "campfire" },
}

function Scenes.Get(key)
    return ns.Get("scenes." .. key)
end
local get = Scenes.Get

-- ---------------------------------------------------------------------------------------------
-- Layers of our own
-- ---------------------------------------------------------------------------------------------

local chance = ns.CursorKit.Chance

-- One piece that comes, moves and goes, again and again. p = { file, w, h, x, y (from the bottom middle), color, alpha,
-- add, dx, dy, time, wait, from, to (its size as it comes and as it goes) }
local function drift(layer, p)
    local texture = layer.frame:CreateTexture(nil, "OVERLAY")
    texture:SetTexture(Kit.File(p.file))
    texture:SetBlendMode(p.add and "ADD" or "BLEND")
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    texture:SetSize(p.w, p.h)
    texture:SetPoint("CENTER", layer.frame, "BOTTOM", p.x, p.y)
    texture:SetVertexColor(p.color[1], p.color[2], p.color[3])
    texture:SetAlpha(0)
    local group = texture:CreateAnimationGroup()
    group:SetLooping("REPEAT")
    local function add(kind, delay, time, smoothing)
        local anim = group:CreateAnimation(kind)
        anim:SetStartDelay(p.wait + delay)
        anim:SetDuration(time)
        anim:SetSmoothing(smoothing)
        return anim
    end
    local come = add("Alpha", 0, p.time * 0.25, "OUT")
    come:SetFromAlpha(0)
    come:SetToAlpha(p.alpha)
    local go = add("Alpha", p.time * 0.45, p.time * 0.55, "IN")
    go:SetFromAlpha(p.alpha)
    go:SetToAlpha(0)
    if p.dx ~= 0 or p.dy ~= 0 then
        add("Translation", 0, p.time, "OUT"):SetOffset(p.dx, p.dy)
    end
    if p.from then
        local grow = add("Scale", 0, p.time, "OUT")
        grow:SetScaleFrom(p.from, p.from)
        grow:SetScaleTo(p.to, p.to)
        grow:SetOrigin("CENTER", 0, 0)
    end
    layer.groups[#layer.groups + 1] = group
end

local WARM, HOT = { 1, 0.62, 0.22 }, { 1, 0.86, 0.5 }

local function sparks(count, wide, high, slow)
    return function(layer, _, h)
        for i = 1, count do
            local size = 5 + 8 * chance(i, 1)
            drift(layer, {
                file = "mote",
                w = size,
                h = size,
                x = (chance(i, 2) - 0.5) * wide,
                y = LINE * h + 20 * chance(i, 3),
                color = i % 3 == 0 and HOT or WARM,
                alpha = 0.95,
                add = true,
                dx = (chance(i, 4) - 0.5) * wide * 1.6,
                dy = high * (0.45 + 0.55 * chance(i, 5)) * h,
                time = slow * (0.7 + 0.6 * chance(i, 6)),
                wait = 2 * chance(i, 7),
                from = 1.2,
                to = 0.3,
            })
        end
    end
end

-- Soft clouds. up: they rise from the middle, as steam; else they drift along the water.
local function clouds(count, up)
    return function(layer, w, h)
        for i = 1, count do
            local wide = (up and 150 or 420) * (0.8 + 0.5 * chance(i, 1))
            local side = i % 2 == 0 and 1 or -1
            drift(layer, {
                file = "mist",
                w = wide,
                h = wide * (up and 0.5 or 0.26),
                x = up and (chance(i, 2) - 0.5) * 110 or (((i - 0.5) / count) - 0.5) * w,
                y = LINE * h + (up and 40 or 6 + 22 * chance(i, 3)),
                color = up and { 0.9, 0.9, 0.88 } or { 0.82, 0.93, 0.97 },
                alpha = up and 0.4 or 0.55,
                dx = up and side * 26 or side * (70 + 60 * chance(i, 4)),
                dy = up and 0.13 * h or 6,
                time = (up and 4.5 or 9) * (0.8 + 0.4 * chance(i, 5)),
                wait = (up and 2 or 3) * chance(i, 6),
                from = up and 0.5 or 0.9,
                to = up and 1.5 or 1.15,
            })
        end
    end
end

local function ripples(layer, w, h)
    for i = 1, 9 do
        local wide = 90 + 110 * chance(i, 1)
        drift(layer, {
            file = "ripple",
            w = wide,
            h = wide * 0.2,
            x = (((i - 0.5) / 9) - 0.5) * w * 0.94,
            y = LINE * h * (0.3 + 0.5 * chance(i, 2)),
            color = { 0.8, 0.95, 1 },
            alpha = 0.6,
            dx = 0,
            dy = 0,
            time = 2.6 + chance(i, 3),
            wait = 3.4 * chance(i, 4),
            from = 0.15,
            to = 1.3,
        })
    end
end

local function bubbles(layer, w, h)
    for i = 1, 16 do
        local size = 7 + 17 * chance(i, 1) ^ 2
        drift(layer, {
            file = "bubble",
            w = size,
            h = size,
            x = (chance(i, 2) - 0.5) * w * 0.5,
            y = LINE * h * (0.2 + 0.7 * chance(i, 3)),
            color = { 0.78, 1, 0.62 },
            alpha = 0.8,
            dx = (chance(i, 4) - 0.5) * 60,
            dy = h * (0.08 + 0.12 * chance(i, 5)),
            time = 2.8 + 2 * chance(i, 6),
            wait = 3 * chance(i, 7),
            from = 0.5,
            to = 1.15,
        })
    end
end

local THREADS = { { 0.95, 0.45, 0.6 }, { 0.98, 0.82, 0.45 }, { 0.55, 0.75, 0.98 }, { 0.8, 0.62, 0.95 } }
local function threads(layer, w, h)
    for i = 1, 8 do
        local side = i % 2 == 0 and 1 or -1
        local long = 190 + 130 * chance(i, 1)
        drift(layer, {
            file = "thread",
            w = long,
            h = long / 4,
            x = side * w * (0.08 + 0.3 * chance(i, 2)),
            y = LINE * h * (0.5 + 1.6 * chance(i, 3)),
            color = THREADS[i % #THREADS + 1],
            alpha = 0.9,
            dx = -side * (60 + 70 * chance(i, 4)),
            dy = 14 * (chance(i, 5) - 0.3),
            time = 5 + 3 * chance(i, 6),
            wait = 3 * chance(i, 7),
        })
    end
end

--- scene = when it shows: an id of PLAYS. Each is off until the player turns it on.
Scenes.EXTRAS = {
    { id = "mist", scene = "water", label = "Mist over the water", build = clouds(8) },
    { id = "ripples", scene = "water", label = "Rings on the water", build = ripples },
    { id = "sparks", scene = "forge", label = "Sparks from the forge", build = sparks(22, 90, 0.26, 1.7) },
    { id = "bubbles", scene = "brew", label = "Bubbles from the brew", build = bubbles },
    { id = "steam", scene = "workshop", label = "Steam from the workshop", build = clouds(7, true) },
    { id = "threads", scene = "sewing", label = "Drifting threads", build = threads },
    { id = "embers", scene = "campfire", label = "Embers from the campfire", build = sparks(26, 170, 0.36, 3.6) },
}

-- ---------------------------------------------------------------------------------------------
-- On DaylightUI's frames
-- ---------------------------------------------------------------------------------------------

local hooks, shownHandle = {}, nil
local layers = {} -- extra id -> { frame, groups, come, go, w, h }
local touched = {} -- a frame of DaylightUI's -> true: its height or strength is ours
local now = {} -- frame name -> the scene that runs on it
local loggedIn = false
local live = false -- while we follow DaylightUI; when not, place() only gives back

-- One of its two frames, when it is there and a plain one.
local function frameOf(name)
    local frame = _G[name]
    if type(frame) ~= "table" or type(frame.GetParent) ~= "function" or frame:IsForbidden() then
        return nil
    end
    return not frame:IsProtected() and frame:GetParent() == UIParent and frame or nil
end

local function untouch(frame)
    if touched[frame] then
        touched[frame] = nil
        frame:SetFrameStrata("BACKGROUND")
        frame:SetFrameLevel(0)
        frame:SetAlpha(1)
    end
end

local function rest(layer)
    if layer.on then
        layer.on, layer.leaving = false, false
        layer.come:Stop()
        layer.go:Stop()
        for _, group in ipairs(layer.groups) do
            group:Stop()
        end
        layer.frame:Hide()
    end
end

local watch -- the ticker that looks at the windows, while a raised scene shows
local function unwatch()
    if watch then
        watch:Cancel()
        watch = nil
    end
end

local function stop()
    live = false -- first: what stopped us can be place() itself, and Art.Drop calls it
    unwatch()
    local list, handle = hooks, shownHandle
    hooks, shownHandle = {}, nil
    for _, one in ipairs(list) do
        me.Unhook(one)
    end
    if handle then
        API.Off(handle)
    end
    for _, layer in pairs(layers) do
        rest(layer)
    end
    for _, name in ipairs(NAMES) do
        if type(_G[name]) == "table" then
            Art.Drop(_G[name])
        end
    end
    for frame in pairs(touched) do
        untouch(frame)
    end
end
local guard = ns.Guard("scenesError", stop)

-- The frames that may be a window: those the game brings to the front. Many of them never are one: the game's holder of
-- the bags lies over the whole screen all the time, at a low level, and so do holders of other AddOns. So a holder that
-- takes no mouse is passed over for its children. Gathered anew only when UIParent has more children than before.
local fronts, children = {}, nil

local function gather(depth, ...)
    if issecretvalue((...)) then
        return -- a holder that keeps its children to itself
    end
    for _, frame in ipairs({ ... }) do
        if not frame:IsForbidden() then
            local front = frame:IsToplevel()
            if not issecretvalue(front) and front then
                fronts[#fronts + 1] = frame
                if depth == 1 and not frame:IsMouseEnabled() then
                    gather(2, frame:GetChildren())
                end
            end
        end
    end
end

local function gatherAgain(count)
    children = count
    wipe(fronts)
    gather(1, UIParent:GetChildren())
end

-- The level of an open window on the strata MEDIUM, else nil. A frame of the game can keep any of these to itself.
local function windowLevel(frame)
    local seen, strata, level = frame:IsVisible(), frame:GetFrameStrata(), frame:GetFrameLevel()
    if issecretvalue(seen) or issecretvalue(strata) or issecretvalue(level) then
        return nil
    elseif not seen or strata ~= "MEDIUM" or not frame:IsMouseEnabled() then
        return nil
    end
    local alpha, w, h = frame:GetAlpha(), frame:GetSize()
    if not issecretvalue(alpha) and alpha < 0.05 then
        return nil
    elseif not issecretvalue(w) and not issecretvalue(h) and (w < SMALL or h < SMALL) then
        return nil
    end
    return level
end

-- Where DaylightUI's frame goes for a height: below every open window. If the lowest leaves no room for all of
-- ours, on top of the strata LOW. Never low on LOW: the minimap and the chat are there, and lay over ours.
local function spot(height, veiled)
    local under, over = 0, 1 -- levels needed below and above it: of a layer of ours, or of our art
    if veiled then
        under, over = Art.LEVEL, Art.OVER
    end
    local level = height + under
    for _, frame in ipairs(fronts) do
        local window = windowLevel(frame)
        if window then
            level = math.min(level, window - over - 1)
        end
    end
    if level < under then
        return "LOW", TOP
    end
    return "MEDIUM", level
end

local function most()
    for _, one in ipairs(Scenes.HEIGHTS) do
        if one.id == get("height") then
            return one.level
        end
    end
end

-- A window can open while a scene shows, or come to the front.
local lookAtWindows = guard(function()
    local raised, showing = most(), false
    local count = UIParent:GetNumChildren()
    if raised and not issecretvalue(count) and not issecretvalue(children) and count ~= children then
        gatherAgain(count)
    end
    for _, name in ipairs(NAMES) do
        local frame = frameOf(name)
        if raised and frame and touched[frame] and frame:IsShown() then
            showing = true
            local strata, level = spot(raised, Art.Veiled(frame))
            if frame:IsVisible() and (strata ~= frame:GetFrameStrata() or level ~= frame:GetFrameLevel()) then
                frame:SetFrameStrata(strata)
                frame:SetFrameLevel(level)
                Art.Settle(frame, get("strength"))
            end
        end
    end
    if not showing then
        unwatch()
    end
end)

local function place(frame)
    if not live then
        return untouch(frame)
    end
    local raised, strength, veiled = most(), get("strength"), Art.Veiled(frame)
    if not raised and strength == 1 and not veiled then
        return untouch(frame)
    end
    touched[frame] = true
    local strata, level = "BACKGROUND", veiled and Art.LEVEL or 0
    if raised then
        gatherAgain(UIParent:GetNumChildren())
        strata, level = spot(raised, veiled)
        watch = watch or C_Timer.NewTicker(LOOK, lookAtWindows)
    end
    frame:SetFrameStrata(strata)
    frame:SetFrameLevel(level)
    frame:SetAlpha(veiled and 0 or strength)
end

-- Our art on one of its frames, or theirs again.
local function look(frame, scene)
    if scene and get("look") == "photo" and frame:IsShown() then
        Art.Begin(frame, scene, get("strength"), guard, place)
    else
        Art.Drop(frame)
    end
end

local function newLayer(extra, parent, w, h)
    local frame = CreateFrame("Frame", nil, parent) -- so it has the parent's height, strength and end
    frame:SetAllPoints(parent)
    frame:EnableMouse(false)
    frame:Hide()
    local layer = { frame = frame, groups = {}, w = w, h = h }
    local function fade(from, to)
        local group = frame:CreateAnimationGroup()
        group:SetToFinalAlpha(true)
        local anim = group:CreateAnimation("Alpha")
        anim:SetFromAlpha(from)
        anim:SetToAlpha(to)
        anim:SetDuration(FADE)
        return group
    end
    layer.come, layer.go = fade(0, 1), fade(1, 0)
    layer.go:SetScript(
        "OnFinished",
        guard(function()
            rest(layer)
        end)
    )
    -- Its pieces run while it is on the screen. DaylightUI's frame may go before ours has faded, and the whole
    -- interface can be hidden for a while: then they start again as it comes back.
    frame:SetScript(
        "OnShow",
        guard(function()
            for _, group in ipairs(layer.on and layer.groups or {}) do
                group:Play()
            end
        end)
    )
    frame:SetScript(
        "OnHide",
        guard(function()
            if layer.leaving then
                rest(layer)
            end
        end)
    )
    extra.build(layer, w, h)
    return layer
end

-- Whether a layer belongs on the screen now.
local function wanted(extra)
    local name = extra.scene == "campfire" and FIRE or FISH
    return now[name] == extra.scene and get("extras." .. extra.id) == true and API.MotionOn(), name
end

local function dress(leaving)
    for _, extra in ipairs(Scenes.EXTRAS) do
        local on, name = wanted(extra)
        local layer, parent = layers[extra.id], frameOf(name)
        if on and parent and parent:IsShown() then
            local w, h = parent:GetSize()
            if type(w) ~= "number" or issecretvalue(w) or issecretvalue(h) or w <= 0 then
                return
            elseif not layer or layer.w ~= w or layer.h ~= h then
                if layer then
                    rest(layer) -- the screen has another size: made anew, once
                end
                layer = newLayer(extra, parent, w, h)
                layers[extra.id] = layer
            end
            layer.go:Stop()
            layer.leaving = false
            -- With our art it hangs on that, a little higher: sparks come from the anvil, not from the ground.
            local holder, up = Art.Holder(parent)
            layer.frame:SetParent(holder or parent)
            layer.frame:ClearAllPoints()
            layer.frame:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, up or 0)
            layer.frame:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, up or 0)
            layer.frame:SetFrameLevel(parent:GetFrameLevel() + 1)
            Art.Carry(parent, layer.frame)
            layer.frame:SetAlpha(1)
            if not layer.on then
                layer.on = true
                layer.frame:Show()
                layer.come:Play()
            end
        elseif layer and layer.on and not layer.leaving then
            if leaving and parent and parent:IsShown() and API.MotionOn() then
                layer.leaving = true
                layer.go:Play()
            else
                rest(layer)
            end
        end
    end
end

local function begins(name, scene)
    now[name] = scene
    local frame = frameOf(name)
    if frame then
        place(frame)
        look(frame, scene)
    end
    dress(true)
end

local function ends(name)
    return function(snap)
        now[name] = nil
        dress(true)
        local frame = frameOf(name)
        if frame then
            Art.End(frame, snap == true)
        end
    end
end

-- Something was caught, made or rested: ours answers with a splash, sparks or a flare.
local function strikes(name)
    return function()
        local frame = frameOf(name)
        if frame then
            Art.Strike(frame)
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- On and off
-- ---------------------------------------------------------------------------------------------

local function sceneTable()
    local fishing = ns.Internal(QOL, "Fishing")
    return fishing and type(fishing.Scene) == "table" and fishing.Scene or nil
end

function Scenes.Works()
    local scene, fire = sceneTable(), ns.Internal(QOL, "Campfire")
    if not scene or not fire or type(me.Hook) ~= "function" or type(me.Unhook) ~= "function" then
        return false
    end
    for _, name in ipairs({ "Cast", "Craft", "Wake" }) do
        if type(scene[name]) ~= "function" then
            return false
        end
    end
    return type(fire.Wake) == "function"
end

local function inUse()
    if get("look") == "photo" or get("height") ~= "back" or get("strength") ~= 1 then
        return true
    end
    for _, extra in ipairs(Scenes.EXTRAS) do
        if get("extras." .. extra.id) == true then
            return true
        end
    end
    return false
end

local function follow()
    live = true
    local scene, fire = sceneTable(), ns.Internal(QOL, "Campfire")
    local function hook(tbl, name, fn)
        hooks[#hooks + 1] = me.Hook(tbl, name, guard(fn))
    end
    hook(scene, "Cast", function()
        begins(FISH, "water")
    end)
    hook(scene, "Craft", function(name)
        begins(FISH, type(name) == "string" and name or nil)
    end)
    hook(scene, "Wake", ends(FISH))
    hook(fire, "Wake", ends(FIRE))
    -- These only make ours livelier, so without them it still works.
    if type(scene.Caught) == "function" then
        hook(scene, "Caught", strikes(FISH))
    end
    if type(fire.Rested) == "function" then
        hook(fire, "Rested", strikes(FIRE))
    end
    if type(scene.LineIn) == "function" then
        hook(scene, "LineIn", function()
            local frame = frameOf(FISH)
            if frame then
                Art.Work(frame, false)
            end
        end)
    end
    if type(fire.BagStart) == "function" then -- the sleeping bag's count is on the campfire's frame
        hook(fire, "BagStart", function()
            local frame = frameOf(FIRE)
            if frame then
                place(frame)
            end
        end)
    end
    shownHandle = API.On(
        "CampfireShown",
        guard(function()
            begins(FIRE, "campfire")
        end)
    )
end

Scenes.Apply = guard(function()
    if not loggedIn then
        return
    end
    local on = inUse() and Scenes.Works()
    if on and #hooks == 0 then
        follow()
        -- One may be running already.
        local scene, fire = sceneTable(), ns.Internal(QOL, "Campfire")
        now[FIRE] = fire.state ~= nil and fire.state ~= "idle" and "campfire" or nil
        if scene.state == "idle" then
            now[FISH] = nil
        end
    elseif not on and #hooks > 0 then
        stop()
        return
    end
    if on then
        for _, name in ipairs(NAMES) do
            local frame = frameOf(name)
            if frame then
                place(frame)
                if Art.On(frame) and get("look") == "photo" then
                    Art.Settle(frame, get("strength"))
                else
                    look(frame, now[name])
                end
            end
        end
        dress(false)
    end
end)

function Scenes.Preview(id)
    local scene, fire = sceneTable(), ns.Internal(QOL, "Campfire")
    local fn, name
    if id == "campfire" then
        fn = fire and fire.Preview
    elseif id == "water" then
        fn = scene and scene.Preview
    else
        fn, name = scene and scene.PreviewCraft, id
    end
    if type(fn) ~= "function" then
        return false
    end
    return (ns.Try(fn, name))
end

for _, key in ipairs({ "look", "height", "strength" }) do
    ns.OnSetting("scenes." .. key, Scenes.Apply)
end
for _, extra in ipairs(Scenes.EXTRAS) do
    ns.OnSetting("scenes.extras." .. extra.id, Scenes.Apply)
end
me.On("Login", function()
    loggedIn = true
    Scenes.Apply()
end)
