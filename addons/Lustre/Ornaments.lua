-- Images round a portrait (ADR-0107): DaylightUI's own dragon in V2 colors, or one of our images in its
-- place, for elites, for rares and for the player's own portrait.
--
-- We never claim the dragon: DaylightUI goes on showing, hiding and painting it, and after each of its paints
-- we put our color on it, or make it clear (alpha 0, still shown, so DaylightUI's threat eyes stay lit) with our
-- image on a frame of our own. So a rank without a choice is never touched, and switching off is only: hide
-- ours, alpha back to 1, let DaylightUI paint again. An error does the same (ns.ornamentsError).
--
-- Every image has three looks. The drawn one takes a color. The realistic one has its own colors: nothing tints
-- it. Metal (ADR-0119) is the drawn one in a metal's or a gemstone's color, with its light laid over it, cut out by
-- the image's own picture. A color picked for a rank waits until the drawn look is back. Threat shows the same on all.
--
-- The image on the player's own portrait rests while another look has its turn (PortraitLooks.lua).
local _, ns = ...
if not ns.me then
    return
end

local API, me, DUI, Tints, Metal, Looks = ns.API, ns.me, ns.DUI, ns.Tints, ns.Metal, ns.PortraitLooks
local Ornaments = { ready = type(me.Paint) == "function" }
ns.Ornaments = Ornaments

--- The images, in the page's order. id is saved in our settings and is part of the texture names:
--- ornament-<id>-<round|square|angled>, and the same with -shine, or with -real for the realistic look.
--- looks = the ids of the LOOKS it comes in.
Ornaments.STYLES = {
    { id = "drake", label = "Drake", looks = { "drawn", "realistic" } },
    { id = "phoenix", label = "Phoenix", looks = { "drawn", "realistic" } },
    { id = "serpent", label = "Serpent", looks = { "drawn", "realistic" } },
    { id = "briar", label = "Thorned rose", looks = { "drawn", "realistic" } },
    { id = "crystal", label = "Crystal crown", looks = { "drawn", "realistic" } },
}
--- The looks. The id is saved, by rank, in eliteLook, rareLook and ownLook; anything else counts as "drawn".
Ornaments.LOOKS = {
    { id = "drawn", label = "Drawn", colorable = true },
    { id = "realistic", label = "Realistic", colorable = false },
}
if Metal and Metal.ready then
    Ornaments.LOOKS[3] = { id = "metal", label = "Metal or gemstone", colorable = false }
    for _, style in ipairs(Ornaments.STYLES) do
        style.looks[3] = "metal"
    end
end
local BY_ID = {}
for _, style in ipairs(Ornaments.STYLES) do
    BY_ID[style.id] = style
end

local RANKS = { "elite", "rare", "own" } -- the start of the settings' names: eliteArt, eliteColor
-- The ring fills 0.75 of DaylightUI's dragon picture, and ours is drawn to the same measure. The eye spot is
-- where DaylightUI lights the dragon's eye, as shares of the picture's width and height (x for a ring at the
-- right end of a frame).
local RING_SHARE = 0.75
Ornaments.RING_SHARE = RING_SHARE
local EYE = { x = -0.0996, y = 0.285, size = 0.13 }
local GOLD, SILVER = { 1, 0.867, 0.098 }, { 0.8, 0.84, 0.9 } -- V2 colors, when DaylightUI's cannot be read

-- rank -> { style = one of ours or nil, real = realistic, face = a metal's face or nil, stops = colors or nil }; no
-- entry = untouched
local choices = {}
local running = false
local layers = setmetatable({}, { __mode = "k" }) -- unit frame -> our layer
local cleared = setmetatable({}, { __mode = "k" }) -- the dragons we made clear
local levels = setmetatable({}, { __mode = "k" }) -- unit frame -> the threat it shows
local ours = setmetatable({}, { __mode = "k" }) -- the frames of the kind "unit": party frames have a dragon too

-- DaylightUI's unit frame functions, an internal. nil when they are not there.
local function unitFrames()
    return ns.Internal("UnitFrames", "UF")
end

-- True while another plugin holds the dragon. Asked at every paint: a claim can begin and end at any time, and
-- DaylightUI paints every frame again when it does.
local function heldByOther(kind)
    local report = DUI.APIReport
    return type(report) == "table" and type(report.Owned) == "function" and report.Owned(kind, "dragon") == true
end

-- The unit a frame shows. DaylightUI tells its painters, but not on their first run.
local function unitOf(frame, unit)
    unit = unit or frame.unitToken or frame.unit
    return type(unit) == "string" and unit or nil
end

-- The rank of a classification. It may be secret: then nobody can tell.
local function rankOf(kind)
    if type(kind) == "nil" or issecretvalue(kind) then
        return nil
    end
    if kind == "rare" or kind == "rareelite" then
        return "rare"
    elseif kind == "elite" or kind == "worldboss" then
        return "elite"
    end
end

-- The rank whose dragon a frame shows, from the color DaylightUI chose for it (portrait.eliteColor).
local function shownRank(portrait, unit)
    local color = portrait.eliteColor
    if color == "own" then
        return "own"
    end
    local UF = unitFrames()
    local metals = UF and UF.ELITE_RING_COLORS
    if type(metals) == "table" and type(color) == "table" then
        if color == metals.silver then
            return "rare"
        elseif color == metals.gold then
            return "elite"
        end
    end
    return unit and rankOf(UnitClassification(unit)) or nil
end

-- DaylightUI's gold or silver.
local function metal(name)
    local UF = unitFrames()
    local color = UF and type(UF.ELITE_RING_COLORS) == "table" and UF.ELITE_RING_COLORS[name]
    return type(color) == "table" and color or name == "gold" and GOLD or SILVER
end

-- The color DaylightUI gives a rank's dragon. The page and the game both ask here, so they agree. The player's
-- own is gold, silver, the accent or the class colors, as set in DaylightUI ("class" is its default). Like all our
-- lists the first color is on top; DaylightUI paints its pairs the other way, their first at the bottom.
local function daylightStops(rank, accent)
    if rank ~= "own" then
        return { metal(rank == "elite" and "gold" or "silver") }
    end
    local pick = API.GetSetting("UnitFrames", "player.portraitDragonColor")
    if pick == "gold" or pick == "silver" then
        return { metal(pick) }
    elseif pick == "accent" then
        return Tints.Reversed(accent or Tints.Accent())
    end
    local class = Tints.ClassPair()
    return class and Tints.Reversed(class) or { metal("silver") }
end

-- ---------------------------------------------------------------------------------------------
-- Our own layer on a portrait
-- ---------------------------------------------------------------------------------------------

local function layerFor(frame, portrait)
    local layer = layers[frame]
    if not layer then
        if InCombatLockdown() then
            return nil -- made in the first paint after the fight; until then DaylightUI's dragon stays
        end
        -- A child of the portrait: it hides, fades and scales with it. Behind the ring, over the model.
        layer = CreateFrame("Frame", nil, portrait)
        layer:SetFrameLevel(portrait:GetFrameLevel() + 2)
        layer:SetPoint("CENTER", portrait, "CENTER", 0, 0)
        layer:EnableMouse(false)
        layer:Hide()
        layer.base = layer:CreateTexture(nil, "ARTWORK", nil, 0)
        layer.base:SetAllPoints(layer)
        layer.shine = layer:CreateTexture(nil, "ARTWORK", nil, 2)
        layer.shine:SetAllPoints(layer)
        layer.eye = layer:CreateTexture(nil, "ARTWORK", nil, 3)
        layer.eye:SetTexture(ns.Texture("soft-radial"))
        layer.eye:SetVertexColor(1, 0.12, 0.06, 1)
        layer.eye:Hide()
        layers[frame] = layer
    end
    return layer
end

-- The red light on the eye spot. DaylightUI lights a shown round dragon itself; square and angled portraits,
-- and an image without a dragon under it, have none of its lights, so ours burns there.
local function light(frame)
    local layer = layers[frame]
    if not layer then
        return
    end
    local eye = layer.eye
    if layer.ownEye and levels[frame] then
        eye:SetAlpha(1)
        eye:Show()
    elseif layer.ownEye and layer.swapped and type(frame.threatFlag) ~= "nil" then
        -- A boss's threat can be secret: handed to the client's setter, never tested (DaylightUI's own field).
        eye:Show()
        eye:SetAlphaFromBoolean(frame.threatFlag, 1, 0)
    else
        eye:Hide()
    end
end

local WHITE = { { 1, 1, 1 }, { 1, 1, 1 } } -- two, so that it also ends a gradient the drawn look left

local METAL_ALPHA = 0.35 -- the metal's light over the image: more would hide its lines
local CLAMP = "CLAMPTOBLACKADDITIVE"

-- The metal's light over an image, between its picture and its shine; made when a metal is first picked. on = the
-- frame of the two, l and r = the sides of the picture as it is drawn there.
local function paintLight(on, file, face, l, r)
    local tex = on.light
    if not face then
        if tex then
            tex:Hide()
        end
        return
    end
    if not on.CreateMaskTexture then
        return -- the image alone, in the metal's color
    end
    if not tex then
        tex = on:CreateTexture(nil, "ARTWORK", nil, 1)
        tex:SetAllPoints(on)
        on.light, on.cut = tex, on:CreateMaskTexture()
        on.cut:SetAllPoints(on)
        tex:AddMaskTexture(on.cut)
    end
    local cut = on.cut:SetTexture(file, CLAMP, CLAMP) ~= false
    on.cut:SetTexCoord(l, r, 0, 1)
    tex:SetTexture(ns.PortraitRings.FaceFile(face), "CLAMP", "CLAMP")
    tex:SetAlpha(METAL_ALPHA)
    tex:SetShown(cut) -- without its mask it would be a square; the image keeps the metal's color
end

-- Puts one image on the textures of a frame: on.base, on.shine and the light. stops is only for the drawn look.
local function paintImage(on, style, shape, real, face, stops, l, r)
    local name = "ornament-" .. style.id .. "-" .. shape
    local file = ns.Texture(real and name .. "-real" or name)
    on.base:SetTexCoord(l, r, 0, 1)
    on.shine:SetTexCoord(l, r, 0, 1)
    on.base:SetTexture(file)
    if not real then
        on.shine:SetTexture(ns.Texture(name .. "-shine"))
    end
    on.shine:SetShown(not real)
    Tints.Paint(on.base, real and WHITE or face and { Metal.Mean(face) } or stops)
    paintLight(on, file, face, l, r)
end

local function draw(frame, portrait, dragon, choice, rank, swapped)
    local layer = layerFor(frame, portrait)
    if not layer then
        return false
    end
    local art = portrait.shapeArt -- nil, "square", "angled-l" or "angled-r" (DaylightUI's own field)
    local shape = type(art) ~= "string" and "round" or art == "square" and "square" or "angled"
    local w, h = dragon:GetSize()
    if shape ~= "round" then
        w, h = w / RING_SHARE, h / RING_SHARE -- its square pictures are cut closer to the ring
    end
    local right = frame.portraitEdge == "RIGHT" -- DaylightUI's own field
    local l, r = right and 0 or 1, right and 1 or 0
    layer:SetSize(w, h)
    local stops = not (choice.real or choice.face) and (choice.stops or daylightStops(rank)) or nil
    paintImage(layer, choice.style, shape, choice.real, choice.face, stops, l, r)
    layer.eye:SetSize(EYE.size * h, EYE.size * h)
    layer.eye:ClearAllPoints()
    layer.eye:SetPoint("CENTER", layer, "CENTER", (right and 1 or -1) * EYE.x * w, EYE.y * h)
    layer.swapped = swapped
    layer.ownEye = not swapped or shape ~= "round"
    layer:Show()
    light(frame)
    return true
end

local function setClear(dragon, on)
    if on then
        cleared[dragon] = true
        dragon:SetAlpha(0)
    elseif cleared[dragon] then
        cleared[dragon] = nil
        dragon:SetAlpha(1)
    end
end

-- ---------------------------------------------------------------------------------------------
-- After DaylightUI's paint
-- ---------------------------------------------------------------------------------------------

local function dress(frame, portrait, dragon, unit)
    if heldByOther("unit") then
        if layers[frame] then
            layers[frame]:Hide()
        end
        return setClear(dragon, false)
    end
    local shown = dragon:IsShown()
    local rank = shown and shownRank(portrait, unit) or not shown and unit == "player" and "own" or nil
    local choice = rank and choices[rank]
    local drawn = choice and choice.style and draw(frame, portrait, dragon, choice, rank, shown)
    if layers[frame] and not drawn then
        layers[frame]:Hide()
    end
    if shown and choice and choice.stops and not drawn then
        Tints.Paint(dragon, choice.stops)
    end
    setClear(dragon, shown and drawn or false) -- last: a color sets the alpha to 1
end

local function paintFrame(frame, parts, unit)
    ours[frame] = true
    if parts.portrait and parts.dragon then
        dress(frame, parts.portrait, parts.dragon, unitOf(frame, unit))
        local swaps = choices.elite and choices.elite.style or choices.rare and choices.rare.style
        if swaps and not heldByOther("unit") then
            layerFor(frame, parts.portrait) -- ready before a fight
        end
    end
end

-- DaylightUI paints the dragon again at every change of threat, which no painter hears of. It does so on party
-- frames as well, one of which can show the player.
local function afterElite(frame)
    local portrait = ours[frame] and frame.portrait
    if portrait and portrait.elite then
        dress(frame, portrait, portrait.elite, unitOf(frame))
    end
end

-- Nameplates take the color only: their dragon is one small picture without room for ours.
local function tintPlate(dragon, rank)
    local choice = rank and choices[rank]
    if dragon and choice and choice.stops and dragon:IsShown() and not heldByOther("nameplate") then
        Tints.Paint(dragon, choice.stops)
    end
end

local handles, hooks = {}, {}
local function stop()
    running = false
    local oldHandles, oldHooks = handles, hooks
    handles, hooks, choices = {}, {}, {}
    for _, hook in ipairs(oldHooks) do
        me.Unhook(hook)
    end
    for _, layer in pairs(layers) do
        layer:Hide()
    end
    for dragon in pairs(cleared) do
        cleared[dragon] = nil
        dragon:SetAlpha(1)
    end
    for frame in pairs(levels) do
        levels[frame] = nil -- the next listener is told every threat that lasts
    end
    for _, handle in ipairs(oldHandles) do
        API.Off(handle) -- the end of a painter has DaylightUI paint every frame again
    end
end

local guard = ns.Guard("ornamentsError", function()
    Ornaments.ready = false
    stop()
end)

--- True while our image is on a frame's portrait (Circles.lua steps back then).
function Ornaments.Covers(frame)
    return layers[frame] ~= nil and layers[frame]:IsShown()
end

--- The look saved for a rank, by its id in LOOKS.
function Ornaments.LookOf(rank)
    local id = ns.Get(rank .. "Look")
    for _, look in ipairs(Ornaments.LOOKS) do
        if look.id == id then
            return id
        end
    end
    return "drawn"
end

--- The metal's face saved for a rank, for its look "metal".
function Ornaments.FaceOf(rank)
    return Metal.Known(ns.Get(rank .. "Metal"))
end

--- Whether a rank's color choice does anything now: only while its image is a drawn one, or DaylightUI's.
function Ornaments.CanColor(rank)
    return BY_ID[ns.Get(rank .. "Art")] == nil or Ornaments.LookOf(rank) == "drawn"
end

--- True while another plugin paints the dragon: then ours stays away.
function Ornaments.Taken()
    return heldByOther("unit")
end

local function hook(tbl, name, fn)
    if tbl and type(tbl[name]) == "function" and type(me.Hook) == "function" then
        local handle = me.Hook(tbl, name, guard(fn))
        if type(handle) == "table" then
            hooks[#hooks + 1] = handle
        end
    end
end

local function read()
    local out, any = {}, false
    for _, rank in ipairs(RANKS) do
        local style = BY_ID[ns.Get(rank .. "Art")]
        local look = style and Ornaments.LookOf(rank) or "drawn"
        local stops = look == "drawn" and Tints.Stops(ns.Get(rank .. "Color")) or nil
        if rank == "own" and style and not Looks.Shows("own") then
            style, stops = nil, nil -- it rests, its color too
        end
        if style or stops then
            local copy
            if stops then
                copy = {}
                for i, c in ipairs(stops) do
                    copy[i] = { c[1], c[2], c[3] }
                end
            end
            local face = style and look == "metal" and Ornaments.FaceOf(rank) or nil
            out[rank] = { style = style, real = style ~= nil and look == "realistic", face = face, stops = copy }
            any = true
        end
    end
    return out, any
end

local function same(a, b)
    for _, rank in ipairs(RANKS) do
        local x, y = a[rank], b[rank]
        if (x and x.style) ~= (y and y.style) or (x and x.real) ~= (y and y.real) then
            return false
        elseif (x and x.face) ~= (y and y.face) then
            return false
        elseif not Tints.Same(x and x.stops, y and y.stops) then
            return false
        end
    end
    return true
end

local refresh = guard(function()
    if not Ornaments.ready then
        return
    end
    local wanted, any = read()
    if any == running and same(wanted, choices) then
        return
    end
    stop()
    if not any then
        return
    end
    running, choices = true, wanted
    handles[#handles + 1] = me.On(
        "FrameThreat",
        guard(function(kind, frame, _, level)
            if kind == "unit" then
                levels[frame] = level
                light(frame)
            end
        end)
    )
    hook(unitFrames(), "PaintElite", afterElite)
    handles[#handles + 1] = me.Paint("unit", guard(paintFrame))
    if wanted.elite and wanted.elite.stops or wanted.rare and wanted.rare.stops then
        hook(ns.Internal("Nameplates", "Plate"), "PaintDragon", function(plate, kind)
            tintPlate(plate.dragon, rankOf(kind))
        end)
        handles[#handles + 1] = me.Paint(
            "nameplate",
            guard(function(plate, parts, unit)
                unit = unitOf(plate, unit)
                tintPlate(parts.dragon, unit and rankOf(UnitClassification(unit)) or nil)
            end)
        )
    end
end)

-- ---------------------------------------------------------------------------------------------
-- The page's pictures
-- ---------------------------------------------------------------------------------------------

--- A picture for the page. picture.Set(style, stops, look, mirrored, face): one of STYLES, or nil for DaylightUI's
--- own dragon, shown from its own file, never copied. look = "realistic" leaves stops out, "metal" takes the face
--- instead; anything else is the drawn look. mirrored: as it is drawn on a portrait at the left end of its frame
--- (Ornaments.Mirrored). It can be given another size with SetSize.
function Ornaments.Picture(parent, size)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(size, size)
    local base = frame:CreateTexture(nil, "ARTWORK", nil, 0)
    base:SetAllPoints(frame)
    local shine = frame:CreateTexture(nil, "ARTWORK", nil, 2)
    shine:SetAllPoints(frame)
    frame.base, frame.shine = base, shine
    function frame.Set(style, stops, look, mirrored, face)
        local l, r = mirrored and 1 or 0, mirrored and 0 or 1
        if style then
            base:Show()
            paintImage(frame, style, "round", look == "realistic", look == "metal" and face or nil, stops, l, r)
            return
        end
        base:SetTexCoord(l, r, 0, 1)
        paintLight(frame)
        local UF = unitFrames()
        local file = UF and type(UF.DRAGON_FILE) == "string" and UF.DRAGON_FILE or nil
        shine:Hide()
        base:SetShown(file ~= nil)
        if file then
            base:SetTexture(file)
            Tints.Paint(base, stops)
        end
    end
    return frame
end

--- The colors DaylightUI gives a rank's dragon.
Ornaments.DaylightStops = daylightStops

--- Whether a rank's image is drawn the other way round. DaylightUI has the portrait of the player's frame at its left
--- end and the target's, where elites and rares show, at its right end. No setting changes that.
function Ornaments.Mirrored(rank)
    return rank == "own"
end

--- The colors the page shows for a rank: the picked ones, or DaylightUI's.
function Ornaments.PageStops(rank)
    return Tints.Stops(ns.Get(rank .. "Color")) or daylightStops(rank)
end

Looks.Add("own", function()
    return BY_ID[ns.Get("ownArt")] ~= nil
end)
me.On("Login", refresh)
me.On("StyleChanged", refresh)
Looks.OnChange(refresh)
for _, rank in ipairs(RANKS) do
    ns.OnSetting(rank .. "Art", refresh)
    ns.OnSetting(rank .. "Metal", refresh)
    ns.OnSetting(rank .. "Look", refresh)
    ns.OnSetting(rank .. "Color", refresh)
end
