-- Draws Day and Night (docs/plan/day-arc.md, ADR-0143) on a frame: the sky for the hour, a landscape in front, and the
-- sun or the moon on its way. The arc on the screen and the example on the page are both made of this.
--
--   local scene = ns.DayScene.New(frame)
--   scene.Set(look, width)   look = { shape, sky, land, scale }; answers width and height, which the frame should
--                            have. scale: how large the picture is beside the one on the screen, 1 without
--   scene.At(phase)          0 midnight, 0.25 sunrise, 0.5 noon, 0.75 sunset (Time.Phase); answers where the sun or
--                            the moon stands, x and y from the frame's lower left corner, and how large it is
--   scene.Say(words, size, outside)   the time as text, or nil for none: on the ground of the arch, in the middle of
--                            the ring, under the line; outside = under the frame at any shape
--
-- The arch and the low arc show one moment: four skies that fade into each other, the sun rising on the left and
-- setting on the right behind the landscape, then the moon on the same way. The ring and the line show the whole day
-- at once, and the sun or the moon stands at the time. scripts/day-arc-sheet.ts draws the same outside the game, with
-- the numbers below.
--
-- Its border is not ours to choose (ADR-0150): the arch, the low arc and the line stand in DaylightUI's own rectangular
-- border, a shell like that of any frame, so they wear what the player has for frames, or what the Borders page has for
-- Day and Night (BorderLooks.lua knows the frame by lustreDayArc). A shell is no circle, so the ring gets two thin
-- round borders in the same colors, as wide and lit from above like it. With the sky off there is no border either.
local _, ns = ...
if not ns.me then
    return
end

local Scene = {}
ns.DayScene = Scene

local CLAMP, CLEAR = "CLAMP", "CLAMPTOBLACKADDITIVE"

--- All in parts of the width. high = the height, with the border; rx, ry = how far the way of the sun reaches, and base
--- = where it starts over the lower edge; orb = the size of sun and moon; drop = how far the scene is moved down. round
--- = the radius of the way round the ring; from = where the way along the line begins.
Scene.SHAPES = {
    { id = "arch", label = "Arch", high = 1 / 2, rx = 0.38, ry = 0.285, base = 0.12, orb = 0.12, drop = 0 },
    { id = "low", label = "Low arc", high = 1 / 4, rx = 0.37, ry = 0.105, base = 0.075, orb = 0.07, drop = 0.075 },
    { id = "ring", label = "Ring", high = 1, round = 0.43, orb = 0.115 },
    { id = "line", label = "Line", high = 1 / 12, from = 0.03, orb = 0.075 },
}
--- The inner edge of the ring, as a part of its width across.
Scene.HOLE = 0.74

Scene.LANDS = {
    { id = "forest", label = "Forest" },
    { id = "mountains", label = "Mountains" },
    { id = "desert", label = "Desert" },
    { id = "none", label = "Sky only" },
}

--- The radius of the disc and of the hole, as a part of their files' width (scripts/day-arc-textures.ts).
Scene.DISC = 254 / 512

--- The entry of one of those lists with that id, else the first.
function Scene.Find(list, id)
    for _, one in ipairs(list) do
        if one.id == id then
            return one
        end
    end
    return list[1]
end

-- From when on which sky shows, and the light on the landscape then. Between two entries they fade.
local NIGHT, DAY = { 0.2, 0.26, 0.46 }, { 1, 1, 1 }
local HOURS = {
    { 0, "night", NIGHT },
    { 0.19, "night", NIGHT },
    { 0.25, "dawn", { 0.82, 0.64, 0.66 } },
    { 0.33, "day", DAY },
    { 0.67, "day", DAY },
    { 0.75, "dusk", { 0.72, 0.46, 0.42 } },
    { 0.81, "night", NIGHT },
    { 1, "night", NIGHT },
}
-- From the lowest to the top one.
local SKIES = { "night", "dawn", "day", "dusk" }
local RANK = { night = 1, dawn = 2, day = 3, dusk = 4 }

local MOONLIGHT = { 0.55, 0.68, 1 }

local function mix(a, b, t)
    return a + (b - a) * t
end

local function picture(name, ext)
    return ns.Texture("scenes/" .. name, ext)
end

-- The sun is orange at the horizon and nearly white high up. up = its height, 0 to 1.
local function sunlight(up)
    local t = math.max(0, math.min(1, up / 0.45))
    t = t * t * (3 - 2 * t)
    return 1, mix(0.6, 0.97, t), mix(0.3, 0.84, t)
end

--- Where the sun or the moon stands, as parts of the width from the lower left corner.
local function spot(shape, phase)
    if shape.round then
        local angle = phase * 2 * math.pi
        return 0.5 - shape.round * math.sin(angle), 0.5 - shape.round * math.cos(angle)
    elseif shape.from then
        return shape.from + (1 - 2 * shape.from) * phase, shape.high / 2
    end
    local angle = math.pi * ((phase + 0.25) % 0.5) * 2
    return 0.5 - shape.rx * math.cos(angle), shape.base + shape.ry * math.sin(angle)
end

-- ---------------------------------------------------------------------------------------------
-- The borders
-- ---------------------------------------------------------------------------------------------

local THIN = 0.2 -- a border takes at most this much of the height, so the line keeps its sky
local HEAVY = 3 -- pixels: DaylightUI draws no band under it
local BLACK, WHITE = { 0, 0, 0 }, { 1, 1, 1 }

-- How wide the rectangular border is where our own rule for borders is not at work, in pixels.
local function thin(general, tall, scale)
    if type(general) ~= "number" or general < HEAVY then
        return general
    end
    return math.max(HEAVY, math.min(general, math.floor(math.min(general * scale, tall * THIN) + 0.5)))
end

local function newCircle(frame, sub)
    local part = { tex = frame:CreateTexture(nil, "ARTWORK", nil, sub), hole = frame:CreateMaskTexture() }
    part.tex:SetTexture(ns.Texture("dayarc/disc"), CLEAR, CLEAR)
    part.hole:SetTexture(ns.Texture("dayarc/hole"), "CLAMPTOWHITE", "CLAMPTOWHITE")
    part.hole:SetPoint("CENTER", frame, "CENTER", 0, 0)
    part.tex:SetPoint("CENTER", frame, "CENTER", 0, 0)
    part.tex:AddMaskTexture(part.hole)
    return part
end

-- One circle of a border, from one radius to another: a run from color a on the left to b on the right, or color a
-- fading from one alpha at the top to another at the bottom.
local function setCircle(part, from, to, a, b, top, bottom)
    local size, hole = to / Scene.DISC, from / Scene.DISC
    part.tex:SetSize(size, size)
    part.hole:SetSize(hole, hole)
    if top ~= bottom then
        ns.DUI.Style.Gradient(part.tex, "VERTICAL", a[1], a[2], a[3], bottom, a[1], a[2], a[3], top)
    else
        ns.DUI.Style.Gradient(part.tex, "HORIZONTAL", a[1], a[2], a[3], top, b[1], b[2], b[3], top)
    end
    part.tex:Show()
end

-- The ring's two borders, at its outer and its inner edge. circles: what newCircle made, kept for the next time.
local function setRing(frame, circles, wide)
    local heavy, general, lines, bands, percent, glass = ns.Borders.Round("dayarc")
    local one = ns.DUI.Pixel.Px(frame, 1)
    local sky = (1 - Scene.HOLE) / 2 * wide
    local t = general
    if heavy then
        t = ns.BorderWidth.Px(general, wide / one, sky / one, percent, HEAVY)
    end
    for i, radius in ipairs({ (0.5 - 0.01) * wide, Scene.HOLE / 2 * wide }) do
        local list = circles[i] or {}
        circles[i] = list
        for k = #list + 1, 4 do
            list[k] = newCircle(frame, k)
        end
        -- Half over the sky and half over its edge, which it covers.
        local from, to = radius - t / 2 * one, radius + t / 2 * one
        setCircle(list[1], from, to, lines[1], lines[#lines], glass and 0.4 or 1, glass and 0.4 or 1)
        for k = 2, 4 do
            list[k].tex:SetShown(heavy)
        end
        if heavy then
            local inner, outer = from + one, to - one
            local clear = glass and 0.38 or 1
            setCircle(list[2], inner, outer, bands[1], bands[#bands], clear, clear)
            setCircle(list[3], inner, outer, WHITE, WHITE, 0.5, 0)
            setCircle(list[4], inner, outer, BLACK, BLACK, 0, 0.5)
        end
    end
end

function Scene.New(frame)
    local scene = {}
    -- DaylightUI's border lies under the frame it belongs to, and rounds the corners of what lies over it.
    local box = CreateFrame("Frame", nil, frame)
    box:SetAllPoints(frame)
    box.lustreDayArc = true
    local view = CreateFrame("Frame", nil, frame)
    view:SetAllPoints(frame)
    view:SetFrameLevel(box:GetFrameLevel() + 2)
    local circles = {}

    local skies = {}
    local mask = view:CreateMaskTexture()
    for i, name in ipairs(SKIES) do
        local sky = view:CreateTexture(nil, "BACKGROUND", nil, i)
        sky:SetTexture(picture("sky-" .. name, "blp"), CLAMP, CLAMP)
        sky:AddMaskTexture(mask)
        skies[name] = sky
    end
    -- The ring's and the line's own sky.
    local band = view:CreateTexture(nil, "BACKGROUND")
    band:SetAllPoints(frame)
    band:AddMaskTexture(mask)
    local land = view:CreateTexture(nil, "ARTWORK", nil, 0)
    land:AddMaskTexture(mask)
    -- Behind the landscape in the arch, in front of the border on the ring and the line.
    local glow = view:CreateTexture(nil, "BORDER", nil, 0)
    glow:SetTexture(ns.Texture("glow-core"))
    glow:SetBlendMode("ADD")
    local orb = view:CreateTexture(nil, "BORDER", nil, 1)

    local shape, width, cut, now
    local held = false -- whether sun and moon are cut by the shape
    local tallNow, scale = 1, 1

    local function setCut(on)
        if held ~= on then
            held = on
            local change = on and glow.AddMaskTexture or glow.RemoveMaskTexture
            change(glow, mask)
            change(orb, mask)
        end
    end

    local options = {
        borderPx = function(general)
            return thin(general, tallNow / ns.DUI.Pixel.Px(box, 1), scale)
        end,
    }
    -- The border for the shape, and what lies in it cut to its inner edge.
    local function setBorder(framed, round, wide)
        box:SetShown(framed)
        local inset = 0
        if framed then
            ns.API.Skin(box, options)
            inset = ns.DUI.Pixel.Px(box, ns.DUI.Style.BorderPx(box))
        end
        mask:ClearAllPoints()
        mask:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
        mask:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
        if round then
            setRing(view, circles, wide)
        else
            for _, list in pairs(circles) do
                for _, part in ipairs(list) do
                    part.tex:Hide()
                end
            end
        end
    end

    function scene.Set(look, wide)
        shape, width, now = Scene.Find(Scene.SHAPES, look.shape), wide, nil
        local arc = shape.rx ~= nil
        local tall = wide * shape.high
        tallNow, scale = tall, look.scale or 1
        if cut ~= shape.id then
            cut = shape.id
            mask:SetTexture(
                shape.round and ns.Texture("dayarc/ring-mask") or "Interface\\Buttons\\WHITE8X8",
                CLEAR,
                CLEAR
            )
            if not arc then
                band:SetTexture(picture(cut, "blp"), CLAMP, CLAMP)
            end
            glow:SetDrawLayer(arc and "BORDER" or "OVERLAY", 0)
            orb:SetDrawLayer(arc and "BORDER" or "OVERLAY", 1)
        end
        local sky = look.sky == true
        -- Its frame has the size first: DaylightUI lays a border out for the size it finds.
        frame:SetSize(wide, tall)
        setBorder(sky and not shape.round, sky and shape.round ~= nil, wide)
        band:SetShown(sky and not arc)
        scene.fades = arc and sky
        setCut(scene.fades) -- without a sky there is no edge to be cut at
        for _, one in pairs(skies) do
            one:SetShown(scene.fades)
        end
        local ground = Scene.Find(Scene.LANDS, look.land).id
        scene.ground = scene.fades and ground ~= "none"
        land:SetShown(scene.ground)
        if arc then
            for _, one in pairs(skies) do
                one:SetSize(wide, wide / 2)
                one:ClearAllPoints()
                one:SetPoint("BOTTOM", frame, "BOTTOM", 0, -shape.drop * wide)
            end
            if scene.ground then
                land:SetTexture(picture("land-" .. ground, "png"), CLAMP, CLAMP)
            end
            land:SetSize(wide, wide / 4)
            land:ClearAllPoints()
            land:SetPoint("BOTTOM", frame, "BOTTOM", 0, -shape.drop * wide)
        end
        return wide, tall
    end

    function scene.At(phase)
        local first, last = HOURS[1], HOURS[2]
        for i = 2, #HOURS do
            first, last = HOURS[i - 1], HOURS[i]
            if phase < last[1] then
                break
            end
        end
        local t = math.max(0, math.min(1, (phase - first[1]) / (last[1] - first[1])))
        if scene.fades then
            -- Of two that fade, the lower one stays whole and the upper one fades over it: else the world would shine
            -- through both.
            local from, to = RANK[first[2]], RANK[last[2]]
            for i, name in ipairs(SKIES) do
                local alpha = 0
                if i == math.min(from, to) then
                    alpha = 1
                elseif i == from then
                    alpha = 1 - t
                elseif i == to then
                    alpha = t
                end
                skies[name]:SetAlpha(alpha)
            end
        end
        if scene.ground then
            local a, b = first[3], last[3]
            land:SetVertexColor(mix(a[1], b[1], t), mix(a[2], b[2], t), mix(a[3], b[3], t))
        end

        local day = phase >= 0.25 and phase < 0.75
        if now ~= day then
            now = day
            orb:SetTexture(day and ns.Texture("dayarc/sun") or picture("moon", "png"), CLAMP, CLAMP)
        end
        local x, y = spot(shape, phase)
        local size = shape.orb * width
        local r, g, b = 1, 1, 1
        if day then
            r, g, b = sunlight(math.sin((phase - 0.25) * 2 * math.pi))
            glow:SetVertexColor(r, g, b, 1)
        else
            glow:SetVertexColor(MOONLIGHT[1], MOONLIGHT[2], MOONLIGHT[3], 0.6)
        end
        orb:SetVertexColor(r, g, b)
        -- The picture of the sun has its halo round it, a third of the whole.
        local own, wide = day and size * 1.5 or size, day and size * 4 or size * 2.6
        orb:SetSize(own, own)
        glow:SetSize(wide, wide)
        orb:SetPoint("CENTER", frame, "BOTTOMLEFT", x * width, y * width)
        glow:SetPoint("CENTER", frame, "BOTTOMLEFT", x * width, y * width)
        return x * width, y * width, size
    end

    local text
    function scene.Say(words, size, outside)
        if not words then
            if text then
                text:Hide()
            end
            return
        end
        if not text then
            text = ns.API.Text(view, "body", "CENTER")
            text:SetWordWrap(false)
        end
        -- Every time: DaylightUI writes its own font again when the player picks another.
        local file = text:GetFont()
        if file then
            text:SetFont(file, size, "OUTLINE")
        end
        text:SetText(words)
        text:ClearAllPoints()
        if outside or shape.from then
            text:SetPoint("TOP", frame, "BOTTOM", 0, -4)
        elseif shape.round then
            text:SetPoint("CENTER", frame, "CENTER", 0, 0)
        else
            text:SetPoint("BOTTOM", frame, "BOTTOM", 0, math.max(4, width * 0.03) + (scene.fades and 4 or 0))
        end
        text:Show()
    end
    return scene
end
