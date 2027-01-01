-- 3D portraits that step out of the frame: the figure is drawn larger, its head rises over the ring or border and over
-- what lies there, and the rest stays inside. Only DaylightUI's 3D portraits: a 2D face has a background of its own.
--
-- A model cannot be masked, only cut off by a frame that clips what is in it, so the figure is drawn twice with the
-- same size, camera and place. The lower one is cut to the box DaylightUI's model stands in, and lies over the
-- portrait's dark disc and under ring, image and studs. The upper one starts at the middle of the portrait and lies
-- over them. Both always play the first "stand" animation from the same moment, so that no line between them is seen.
--
-- DaylightUI's own model stays where it is, shown and with its size, but empty and at alpha 0: DaylightUI goes on
-- deciding when there is a model at all, and ours hide with it. We follow two of its functions, SetModel (somebody new)
-- and FollowModels (a model ignores the alpha of its parents, so DaylightUI sets it), and LayoutPortrait for the size.
-- It fills its model at each refresh, and we empty it again; on release it gets its figure back.
--
-- A hidden model seems to refuse a unit (SetUnit answers false), so ours are asked only while they are seen.
-- Nothing here is protected: the portrait is a plain frame, and no protected frame hangs on it.
-- Off: no hook, no painter, and DaylightUI's model is seen again. An error does the same (ns.popError).
local _, ns = ...
if not ns.me then
    return
end

local API, me = ns.API, ns.me
local Pop = { ready = type(me.Paint) == "function" and type(me.Hook) == "function" }
ns.PortraitPop = Pop

--- The steps, saved in our setting "portraitPop" by id. times: the figure's size.
Pop.SIZES = {
    { id = "off", label = "Off", times = 1 },
    { id = "25", label = "25% larger", times = 1.25 },
    { id = "50", label = "50% larger", times = 1.5 },
    { id = "75", label = "75% larger", times = 1.75 },
}
--- The frames, saved in portraitPopOn.<id>.
Pop.FRAMES = { "player", "target", "focus", "others" }

-- Shares of the height of DaylightUI's model, which shows a head and shoulders. The larger the figure, the higher it
-- stands, so that its chin stays near the middle of the portrait, where the upper model begins.
local LIFT, LIFT_LESS = 0.3, 0.125
-- The model's own frame is larger than the figure needs, with the camera as much farther away: room for hair and hats.
local ROOM = 1.35
local REACH = 0.95 -- how far the upper model goes to each side, as a share of the ring's outer half
local SQUARE = 0.886 -- the outer half of a square portrait, as a share of its radius (DaylightUI's UF.SQUARE)
local CLOSER, TURN = 0.92, 0.45 -- DaylightUI's camera and its turn toward the bar, when they cannot be read
-- DaylightUI shades the picture's edge. The shade goes on over the upper model and fades out this far up (a share of
-- the radius); the bezel's copy is a little smaller, or it would lie on the ring.
local FADE, BEZEL = 0.3, 0.96
local DISC = 0.86 -- the dark disc in the page's picture, as a share of the ring: its edge is under the band
local STAND, FIRST = 0, 0 -- the animation and its variation
local RESTART = 0.5 -- seconds: an animation that ends sooner than this is not started again
local CLAMP = "CLAMPTOBLACKADDITIVE"
local DARK, CLEAR = CreateColor(0, 0, 0, 1), CreateColor(0, 0, 0, 0)

local current -- { times, player, target, focus, others } while it is on
-- DaylightUI's own functions, taken before our hooks: calls of ours do not come back to us.
local setModel, follow
local states = setmetatable({}, { __mode = "k" }) -- unit frame -> its state
local byModel = setmetatable({}, { __mode = "k" }) -- DaylightUI's model -> the same
local hooks, handles = {}, {}

local function unitFrames()
    return ns.Internal("UnitFrames", "UF")
end

local function number(value, other)
    return type(value) == "number" and value or other
end

-- ---------------------------------------------------------------------------------------------
-- The two models
-- ---------------------------------------------------------------------------------------------

local stop
local guard = ns.Guard("popError", function()
    Pop.ready = false
    stop()
end)

-- Both from the first picture of the same animation.
local function together(layer)
    layer.since = GetTime()
    layer.lower.model:SetAnimation(STAND, FIRST)
    layer.upper.model:SetAnimation(STAND, FIRST)
end

-- As DaylightUI aims its portraits. room: how much farther away than DaylightUI's the camera is.
local function aim(model, left, room)
    local UF = unitFrames() or {}
    model:SetPortraitZoom(1)
    model:SetCamDistanceScale(number(UF.MODEL_CLOSER, CLOSER) * room)
    model:SetFacing(left and -number(UF.MODEL_TURN, TURN) or 0)
end

local function camera(layer)
    for _, part in ipairs(layer.parts) do
        aim(part.model, layer.left, ROOM)
    end
end

local function fade(layer)
    follow(layer.lower.as)
    follow(layer.upper.as)
end

-- A model is often not loaded yet when it gets its unit, and loading can undo the camera.
local function loaded(model)
    model.done = true
    camera(model.layer)
    together(model.layer)
    fade(model.layer)
end

local function ended(model)
    local layer = model.layer
    if GetTime() - layer.since >= RESTART then
        together(layer)
    end
end

-- part.model is also what DaylightUI's FollowModels looks for, and part.as is what it takes for a unit frame.
local function newPart(root)
    local part = CreateFrame("Frame", nil, root)
    part:EnableMouse(false)
    part:SetClipsChildren(true)
    part.model = CreateFrame("PlayerModel", nil, part)
    part.model:EnableMouse(false)
    part.as = { portrait = part }
    return part
end

local function newLayer(parent)
    local root = CreateFrame("Frame", nil, parent)
    root:SetAllPoints(parent)
    root:EnableMouse(false)
    root:Hide()
    local layer = { root = root, lower = newPart(root), upper = newPart(root), since = 0, left = false }
    -- Where DaylightUI's model stands. A plain frame: nothing of ours hangs from a model that is laid out anew.
    layer.box = CreateFrame("Frame", nil, root)
    layer.box:EnableMouse(false)
    layer.parts = { layer.lower, layer.upper }
    for _, part in ipairs(layer.parts) do
        part.model.layer = layer
        part.model:SetScript("OnModelLoaded", guard(loaded))
    end
    layer.upper.model:SetScript("OnAnimFinished", guard(ended))
    return layer
end

-- level: the portrait's, which holds DaylightUI's dark disc. Its model is 1 above it, our images 2, the ring and its
-- studs 3, the badges 6. A frame that cuts is flattened, and it seems that the game then draws the model in it at the
-- level of that frame. At the disc's own level the lower half was not seen, so the frame has to be above it as well.
local function setLevels(layer, level)
    layer.root:SetFrameLevel(level)
    layer.lower:SetFrameLevel(level + 1)
    layer.lower.model:SetFrameLevel(level + 1)
    layer.upper:SetFrameLevel(level + 4)
    layer.upper.model:SetFrameLevel(level + 4)
    if layer.shade then
        layer.shade:SetFrameLevel(level + 5)
    end
end

-- Puts both models in place. middle: the portrait; wide, height: of DaylightUI's model; x, y: from the portrait's
-- middle to the model's. reach: how far the upper one goes to each side.
local function lay(layer, middle, wide, height, x, y, times, reach)
    local out, box = times > 1, layer.box
    box:SetSize(wide, height)
    box:ClearAllPoints()
    box:SetPoint("CENTER", middle, "CENTER", x, y)
    local lift = out and (LIFT * times - LIFT_LESS) * height or 0
    local side = height * times * ROOM
    for _, part in ipairs(layer.parts) do
        part.model:SetSize(side, side)
        part.model:ClearAllPoints()
        part.model:SetPoint("CENTER", box, "CENTER", 0, lift)
        part:ClearAllPoints()
    end
    layer.lower:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
    if out then
        layer.lower:SetPoint("TOPRIGHT", box, "RIGHT", 0, 1) -- 1 more, so that no gap shows between the two
    else
        layer.lower:SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, 0)
    end
    layer.upper:SetPoint("BOTTOMLEFT", middle, "CENTER", -reach, 0)
    layer.upper:SetPoint("TOPRIGHT", middle, "CENTER", reach, lift + side / 2)
    layer.fresh = layer.fresh or out and not layer.upper:IsShown() -- its animation rested while it was hidden
    layer.upper:SetShown(out)
end

-- Whether a sample's figure can stay: it was asked for in this same moment, or it is there.
local function stays(layer, unit)
    if layer.fresh or layer.unit ~= unit then
        return false
    end
    local upper = layer.upper
    return layer.asked == GetTime() or layer.lower.model.done and (upper.model.done or not upper:IsShown())
end

-- Gives the shown models their unit. False when the game has none to give, as for DaylightUI's own.
-- sample: on a page, which draws its frames several times for one click. A figure that is there is not loaded again.
local function load(layer, unit, sample)
    if sample and stays(layer, unit) then
        camera(layer)
        return true
    end
    local fresh = layer.fresh
    layer.unit = nil
    for _, part in ipairs(layer.parts) do
        if part:IsShown() then
            local model = part.model
            local was = model.wearer -- who DaylightUI last gave it, by GUID; nil when that is secret
            model.done = false
            if not setModel(model, unit) then
                return false
            end
            fresh = fresh or model.wearer == nil or model.wearer ~= was
        end
    end
    layer.unit, layer.asked, layer.fresh = unit, GetTime(), false
    camera(layer)
    -- Not at a mere refresh of the same unit: some frames ask twice a second. One that is secret loads anew each time.
    if fresh then
        together(layer)
    end
    return true
end

-- ---------------------------------------------------------------------------------------------
-- The shade over the upper model
-- ---------------------------------------------------------------------------------------------

-- One of DaylightUI's shades again, from its own file: the strip from the middle upward, fading out.
local function copyShade(layer, name, from, middle, radius, share, cut)
    local tex = layer[name]
    local file = from and from:IsShown() and from:GetTexture()
    local wide, high = 0, 0
    if file then
        wide, high = from:GetSize()
    end
    if high <= 0 then
        if tex then
            tex:Hide()
        end
        return
    end
    if not tex then
        tex = layer.shade:CreateTexture(nil, "ARTWORK")
        layer[name] = tex
        if cut then
            tex.cut = layer.shade:CreateMaskTexture()
            tex:AddMaskTexture(tex.cut)
        end
    end
    wide, high = wide * share, high * share
    local tall = FADE * radius
    tex:SetTexture(file)
    tex:SetTexCoord(0, 1, 0.5 - tall / high, 0.5)
    tex:ClearAllPoints()
    tex:SetPoint("BOTTOM", middle, "CENTER", 0, 0)
    tex:SetSize(wide, tall)
    tex:SetGradient("VERTICAL", DARK, CLEAR)
    if cut then
        tex.cut:SetTexture(cut:GetTexture(), CLAMP, CLAMP)
        tex.cut:ClearAllPoints()
        tex.cut:SetPoint("CENTER", middle, "CENTER", 0, 0)
        tex.cut:SetSize(cut:GetSize())
    end
    tex:Show()
end

local function shade(st)
    local layer, p = st.layer, st.portrait
    if not layer.shade then
        layer.shade = CreateFrame("Frame", nil, layer.upper)
        layer.shade:SetAllPoints(layer.upper)
        layer.shade:EnableMouse(false)
        layer.shade:SetFrameLevel(p:GetFrameLevel() + 5)
    end
    local radius = p:GetHeight() / 2
    copyShade(layer, "bezel", p.rim, p, radius, BEZEL)
    if p.vignette and p.vignetteMask and type(layer.shade.CreateMaskTexture) == "function" then
        copyShade(layer, "edge", p.vignette, p, radius, 1, p.vignetteMask)
    end
end

-- ---------------------------------------------------------------------------------------------
-- On DaylightUI's portraits
-- ---------------------------------------------------------------------------------------------

local function whose(frame)
    local unit = type(frame.spec) == "table" and frame.spec.unit
    if unit == "player" or unit == "target" or unit == "focus" then
        return unit
    end
    return "others"
end

local function isLeft(frame)
    return type(frame.spec) == "table" and frame.spec.slant == "left"
end

local function unitOf(frame)
    return frame.test and "player" or frame.unitToken
end

-- A secret answer counts as yes: then the game alone knows, and it answers for itself when it is asked for the figure.
local function isSeen(model)
    local seen = model:IsVisible()
    return issecretvalue(seen) or seen
end

-- DaylightUI's model gets the figure back that we took out of it.
local function refill(st)
    st.empty = false
    local unit = unitOf(st.frame)
    if setModel(st.model, type(unit) == "string" and unit or st.unit) then
        aim(st.model, isLeft(st.frame), 1)
        return
    end
    local UF = unitFrames()
    if UF and type(UF.UpdatePortrait) == "function" then
        UF.UpdatePortrait(st.frame) -- out of sight by now: DaylightUI shows a face instead
    end
end

-- DaylightUI's model again. While it is not seen it cannot be filled: that waits until it is (seen).
local function release(st)
    if st.up then
        st.up = false
        st.layer.root:Hide()
        st.layer.unit = nil
        st.model:SetAlpha(1)
        follow(st.frame)
        if st.empty and isSeen(st.model) then
            refill(st)
        end
    end
end

-- False when there is nothing to step out of, or its size is not to be read.
local function place(st)
    local p, model = st.portrait, st.model
    if p.bare then
        return false -- "No background": there is no frame round it
    end
    local wide, high = model:GetSize()
    local tall = p:GetHeight()
    local _, _, _, x, y = model:GetPoint(1) -- from the portrait's middle; to the side on an angled one
    if issecretvalue(wide) or issecretvalue(high) or issecretvalue(tall) or issecretvalue(x) or issecretvalue(y) then
        return false
    elseif high <= 0 or tall <= 0 then
        return false
    end
    local half, more = tall / 2, 0
    if p.shapeArt then
        half = half * SQUARE
        more = (number(p.maskW, 0) - number(p.maskH, 0)) / 2 -- of a wide or tall box
    end
    local reach = math.max(wide / 2, REACH * half + more)
    lay(st.layer, p, wide, high, number(x, 0), number(y, 0), current.times, reach)
    setLevels(st.layer, p:GetFrameLevel())
    return true
end

local function settle(st)
    fade(st.layer)
    st.model:SetAlpha(0) -- last: DaylightUI has just given it the alpha of its frame
end

local dress

local dressLate = guard(function(st)
    dress(st, st.unit)
end)

-- DaylightUI's model came into sight: what had to wait for that.
local function seen(st)
    st.layer.root:SetShown(st.up)
    if st.late or st.up and st.frame.test and not st.layer.unit then
        -- A model loses its figure when it is hidden. A real frame is painted again by DaylightUI as it comes into
        -- sight, a sample only when its page is drawn again.
        dressLate(st)
    elseif st.empty and not st.up then
        ns.Try(refill, st) -- not guarded: it has to work after an error of ours, too
    end
end

local function layerFor(st)
    local layer = newLayer(st.portrait)
    layer.left = isLeft(st.frame)
    -- At once, also when it has to wait for its place: DaylightUI notes how far each frame in a portrait lies above it
    -- the first time it looks, and sets that again whenever it moves the portrait (its UF.NoteLevels).
    setLevels(layer, st.portrait:GetFrameLevel())
    layer.follow = guard(function()
        fade(layer)
    end)
    -- Ours hide and show with DaylightUI's model. A child of it hears that without a script on a frame not ours.
    local watch = CreateFrame("Frame", nil, st.model)
    watch:SetScript("OnHide", function()
        layer.root:Hide()
        layer.unit = nil -- a page that opens again shows what you wear then
    end)
    watch:SetScript("OnShow", function()
        seen(st)
    end)
    return layer
end

-- The figure of a unit, or DaylightUI's model where ours is not wanted or not possible.
function dress(st, unit)
    st.unit, st.late = unit, false
    if not (current[st.who] and st.model:IsShown()) then
        return release(st)
    end
    st.layer = st.layer or layerFor(st)
    if not isSeen(st.model) then
        st.late = true
        return release(st)
    end
    local layer, sample = st.layer, st.frame.test and true or false
    st.up = true
    if not place(st) then
        return release(st)
    end
    layer.root:Show() -- first: a model takes a unit only while it is seen
    if not load(layer, unit, sample) then
        return release(st)
    end
    if layer.sample ~= sample then
        -- DaylightUI tells of each fade of its frames, but not of its pages', and a page is often drawn before it has
        -- faded in. The script runs only while the sample is seen.
        layer.sample = sample
        layer.root:SetScript("OnUpdate", sample and layer.follow or nil)
    end
    shade(st)
    st.empty = true
    st.model:ClearModel() -- no third figure behind ours
    settle(st)
end

-- After DaylightUI gave one of its models a unit. When it found none it hides the model next, and ours go with it.
local function modelSet(model, unit)
    local st = byModel[model]
    if st then
        st.empty = false -- DaylightUI has just filled it
        dress(st, unit)
        st.fresh = st.up -- DaylightUI shows or hides its bezel after this
    end
end

-- After DaylightUI set the alpha of a frame's models: once for each unit, and on each frame of a fade.
local function faded(frame)
    local st = states[frame]
    if st and st.up and st.model:IsShown() then
        if st.fresh then
            st.fresh = false
            shade(st)
        end
        settle(st)
    end
end

local function laidOut(frame)
    local st = states[frame]
    if st and st.up then
        if place(st) then
            shade(st)
        else
            release(st)
        end
    end
end

-- Every frame there is, and each new one. What it shows from then on comes through the hooks.
local function painted(frame, parts)
    local p, st = parts.portrait, states[frame]
    if not st then
        if type(p) ~= "table" or type(p.model) ~= "table" then
            return
        end
        st = { frame = frame, portrait = p, model = p.model, who = whose(frame), up = false }
        states[frame], byModel[p.model] = st, st
    elseif st.known then
        return
    end
    st.known = true
    local unit = unitOf(frame)
    if type(unit) == "string" and st.model:IsShown() then
        dress(st, unit)
    end
end

function stop()
    current = nil
    local oldHooks, oldHandles = hooks, handles
    hooks, handles = {}, {}
    for _, hook in ipairs(oldHooks) do
        me.Unhook(hook)
    end
    for _, handle in ipairs(oldHandles) do
        API.Off(handle)
    end
    for _, st in pairs(states) do -- frames cannot be deleted: they wait for the next time
        st.known, st.late = false, false
        ns.Try(release, st) -- one that fails keeps none of the others
    end
end

--- The step picked now: one of SIZES.
function Pop.Size()
    local id = ns.Get("portraitPop")
    for _, size in ipairs(Pop.SIZES) do
        if size.id == id then
            return size
        end
    end
    return Pop.SIZES[1]
end

local function hook(UF, name, fn)
    local handle = me.Hook(UF, name, guard(fn))
    if type(handle) == "table" then
        hooks[#hooks + 1] = handle
    end
end

local refresh = guard(function()
    local UF = Pop.ready and unitFrames()
    local size = Pop.Size()
    local wanted, any = { times = size.times }, false
    for _, id in ipairs(Pop.FRAMES) do
        wanted[id] = ns.Get("portraitPopOn." .. id) == true
        any = any or wanted[id]
    end
    if not UF or size.times == 1 or not any then
        if current then
            stop()
        end
        return
    end
    for _, name in ipairs({ "SetModel", "FollowModels", "LayoutPortrait" }) do
        if type(UF[name]) ~= "function" then
            Pop.ready = false -- another DaylightUI than we know
            return
        end
    end
    if current then
        current = wanted
        for _, st in pairs(states) do
            if st.unit then
                dress(st, st.unit)
            end
        end
        return
    end
    current = wanted
    setModel, follow = UF.SetModel, UF.FollowModels
    hook(UF, "SetModel", modelSet)
    hook(UF, "FollowModels", faded)
    hook(UF, "LayoutPortrait", laidOut)
    for _, kind in ipairs({ "unit", "party" }) do
        handles[#handles + 1] = me.Paint(kind, guard(painted))
    end
end)

-- ---------------------------------------------------------------------------------------------
-- The page's picture
-- ---------------------------------------------------------------------------------------------

--- The player's figure alone, for a picture. Its middle is that of the portrait it steps out of.
---   figure.Set(step, side, reach)   step: one of SIZES; side: how large the model's own box is, as DaylightUI's;
---                                   reach: how far the upper half goes to each side
---   figure.Hide()                   no figure. It is not drawn again before the next Set
---   figure.told = fn(there)         called after each try: false when the game has no figure to give
--- Its two models take the levels from 1 to 4 above its own, as on a portrait: what goes round it is at 3.
function Pop.Figure(parent)
    local figure = CreateFrame("Frame", nil, parent)
    figure:SetSize(1, 1)
    local layer, last
    local hide = figure.Hide

    local draw = guard(function()
        if not last or not figure:IsVisible() then
            return -- drawn when it is seen
        end
        local UF = unitFrames()
        local there = false
        if UF and type(UF.SetModel) == "function" and type(UF.FollowModels) == "function" then
            setModel, follow = setModel or UF.SetModel, follow or UF.FollowModels
            layer = layer or newLayer(figure)
            lay(layer, figure, last.side, last.side, 0, 0, last.step.times, last.reach)
            setLevels(layer, figure:GetFrameLevel())
            layer.root:Show()
            there = load(layer, "player", true)
            if there then
                fade(layer)
            else
                layer.root:Hide()
            end
        end
        if figure.told then
            figure.told(there)
        end
    end)
    -- The page fades in after it is drawn, and a model ignores the alpha of what it is on. Runs only while it is seen.
    figure:SetScript(
        "OnUpdate",
        guard(function()
            if layer and layer.root:IsShown() then
                fade(layer)
            end
        end)
    )
    figure:SetScript("OnShow", draw)
    figure:SetScript("OnHide", function()
        if layer then
            layer.unit = nil -- a hidden model loses its figure, and it shows what you wear when it is seen again
        end
    end)
    function figure.Set(step, side, reach)
        last = { step = step, side = side, reach = reach }
        if figure:IsShown() then
            draw()
        else
            figure:Show() -- its OnShow draws
        end
    end
    function figure.Hide()
        last = nil
        hide(figure)
    end
    return figure
end

--- The player's figure in a ring, as it steps out. picture.Set(size, style, stops): one of SIZES, and a ring as
--- PortraitRings.lua draws it. The ring stands low in the picture, to leave room for the head.
---
--- It is built as on a portrait, with a dark disc where DaylightUI's is: what goes wrong there should show here.
function Pop.Picture(parent, size)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(size, size)
    local across = size * 0.6 -- the ring
    local middle = CreateFrame("Frame", nil, frame)
    middle:SetSize(across, across)
    middle:SetPoint("BOTTOM", frame, "BOTTOM", 0, 2)
    local ring = ns.PortraitRings.ready and ns.PortraitRings.Picture(middle, across) or nil
    if ring then
        ring:SetPoint("CENTER", middle, "CENTER", 0, 0)
    end
    local disc = middle:CreateTexture(nil, "BACKGROUND")
    disc:SetTexture(ns.Texture("metal-disc"))
    disc:SetVertexColor(0.02, 0.02, 0.02, 1)
    disc:SetSize(across * DISC, across * DISC)
    disc:SetPoint("CENTER", middle, "CENTER", 0, 0)
    local figure = Pop.Figure(middle)
    figure:SetPoint("CENTER", middle, "CENTER", 0, 0)
    frame.figure = figure
    function frame.Set(step, style, stops)
        local level = frame:GetFrameLevel()
        middle:SetFrameLevel(level)
        figure:SetFrameLevel(level)
        if ring then
            ring:SetFrameLevel(level + 3)
            ring.Set(style, stops)
        end
        figure.Set(step, across / math.sqrt(2) * 0.94, REACH * across / 2)
    end
    return frame
end

me.On("Login", refresh)
ns.OnSetting("portraitPop", refresh)
for _, id in ipairs(Pop.FRAMES) do
    ns.OnSetting("portraitPopOn." .. id, refresh)
end
