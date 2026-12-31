-- An arrow seen from the side (ADR-0126), drawn from the same gray pictures as the flat one. The body is a plate with
-- a thick edge that rises in four facets to a peak. Where an arrow has a gem, a round metal setting lies level in the
-- body there, over the peak, and the stone is let into the setting: its rim stands over the stone, so on the side of
-- the light a shadow falls on the stone, and on the other side the edge of the cut catches the light.
--
-- Each facet is flat, so moving the corners of a texture (SetVertexOffset) shows it exactly: the game splits a
-- texture in two triangles, and only a flat piece has no crease between them. The edge is the same picture several
-- times, one step above the other. The setting and all in it lie on one level, so each is one texture.
--
-- tools/lustre-arrows/tilt.ts runs this file and draws what it lays out, to look at.
local _, ns = ...
if not ns.me then
    return
end

local Tilt = {}
ns.ArrowTilt = Tilt

-- Heights and lengths are parts of the picture's side.
local SQUASH, RISE = 0.6, 0.8 -- how much we see of the depth, and of the height
local GROW = 1.05 -- lying down it looks smaller
local MIDDLE = 0.09 -- the height that stays in the middle of the frame
local EDGE, DOME = 0.045, 0.17 -- the plate's edge, and how much higher its peak is
local SIDE, LONG = 0.3, 0.17 -- how steep the facets fall to the sides, and to the tip and the foot
local LEVELS = 5 -- how many pictures make the edge of the body
local EDGE_LIGHT = 0.44 -- how bright an edge is
local STEP = 0.002 -- radians: a smaller turn cannot be seen

local GEM_AT, PLAIN_AT = 0.6875, 0.65 -- how far down the picture the peak is: in the middle of the gem, or without one
local SEAT = 0.158 -- the setting's radius: inside the round base in the drawings, and over the gem drawn there
local LEVEL = 0.179 -- how high it lies: under the body's peak, over the body at its own rim
local COLLAR, COLLARS = 0.016, 3 -- how much of its side shows, and in how many pictures
local FIT = 0.92 -- how much of its picture a setting or a stone fills, as in tools/lustre-arrows/seat.ts
local CUT = 0.0065 -- how deep the stone lies: how far the shadow and the light at its rim reach

-- The stone in each shape: its radius as a part of the setting's, and how much room there is for light in it.
local STONES = {
    round = { 0.69, 1 },
    teardrop = { 0.67, 0.62 },
    diamond = { 0.68, 0.72 },
    trillion = { 0.6, 0.62 },
    star = { 0.7, 0.42 },
    heart = { 0.66, 0.8 },
}
Tilt.STONES = STONES
-- The one-colored gem of the Flat arrows is the plain shape: where it lies in its picture, and its radius there.
local SHAPE_AT, SHAPE_R = 0.6875, 26 / 256

-- The four facets: which half of the picture, sideways and lengthways.
local FACETS = { { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } }

-- What lies in the setting, lowest first.
--   file         which of the pictures given to SetLook
--   still        it is round and does not turn, so its light stays where it is on the screen
--   wide         its radius, as a part of the setting's, or with stone = true of the stone's
--   inner        its radius, as a part of the room for light in the stone
--   x, y         how far it is moved on the screen: in CUTs, or with inner in that room
--   down         how far down the setting's side it lies, 1 for the foot
local INLAY = {
    -- The soft shade the setting throws on the body.
    { file = "spot", sublevel = -1, still = true, wide = 1.3, x = 2.2, y = -2.2, tint = "black", alpha = 0.7 },
    { file = "seat", sublevel = 1, still = true, wide = 1, tint = "metal", light = 1 },
    -- The stone's color on the metal round it.
    { file = "spot", sublevel = 2, still = true, wide = 1.12, tint = "gem", alpha = 0.28, add = true },
    -- The cut: its lit edge, then its dark wall.
    { file = "shape", sublevel = 3, stone = true, wide = 1.1, x = 0.75, y = -0.75, tint = "metal", light = 1 },
    { file = "shape", sublevel = 4, stone = true, wide = 1.1, x = -0.2, y = 0.2, tint = "metal", light = 0.13 },
    -- The stone in the shadow of the rim, and the part of it in the light.
    { file = "stone", sublevel = 5, stone = true, wide = 1, tint = "gem", light = 0.34 },
    { file = "stone", sublevel = 6, stone = true, wide = 0.92, x = 0.55, y = -0.55, tint = "gem", light = 1 },
    -- Light comes in at the upper left, where it glints, and gathers at the far side.
    {
        file = "spot",
        sublevel = 7,
        still = true,
        inner = 0.72,
        x = 0.26,
        y = -0.3,
        tint = "gem",
        alpha = 0.6,
        add = true,
    },
    {
        file = "spot",
        sublevel = 7,
        still = true,
        inner = 0.3,
        x = -0.3,
        y = 0.34,
        tint = "white",
        alpha = 0.9,
        add = true,
    },
}
for i = 0, COLLARS - 1 do
    INLAY[#INLAY + 1] =
        { file = "seat", sublevel = 0, still = true, wide = 1, tint = "metal", light = 0.3, down = 1 - i / COLLARS }
end
local TINTS = { black = { 0, 0, 0 }, white = { 1, 1, 1 } }

--- A lying arrow on a frame, hidden until it is shown. It makes its textures at the first look.
---   SetLook(files, metal, gem, shape)   files = { outline, metal, seat, shape, stone, spot }; the last four and gem
---                                       only with a gem. The colors are { r, g, b }
---   SetSide(units)                      how large the picture would be from above
---   SetAngle(radians)                   a number that may be read, never a secret
---   SetShown(shown), SetLayer(layer)
function Tilt.New(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)
    frame:EnableMouse(false)
    frame:Hide()
    local lying = { frame = frame }
    -- A sheet: one picture as four facets. at = how far up the edge it is, 1 for the top.
    local sheets
    local inlay -- the pieces of INLAY, made with the first gem
    local stone = STONES.round
    local peak = PLAIN_AT
    local colors = {}
    local side, layer, angle, hasGem = 32, "ARTWORK", nil, false

    local function newTexture(sublevel)
        local texture = frame:CreateTexture(nil, layer, nil, sublevel)
        -- It moves by parts of a pixel. Held to whole ones, the facets would come apart.
        texture:SetSnapToPixelGrid(false)
        texture:SetTexelSnappingBias(0)
        return texture
    end

    local function sheet(kind, at, sublevel, lit)
        local one = { kind = kind, at = at, sublevel = sublevel, lit = lit }
        for i = 1, #FACETS do
            one[i] = newTexture(sublevel)
        end
        sheets[#sheets + 1] = one
    end

    local function make()
        sheets = {}
        for i = 0, LEVELS do
            sheet("outline", i / LEVELS, -8) -- all black, so their order does not matter
        end
        for i = 0, LEVELS - 1 do
            sheet("metal", i / LEVELS, i - 7)
        end
        sheet("metal", 1, -2, 1)
    end

    local function makeInlay()
        inlay = {}
        for i, piece in ipairs(INLAY) do
            local texture = newTexture(piece.sublevel)
            texture:SetBlendMode(piece.add and "ADD" or "BLEND")
            inlay[i] = { piece = piece, texture = texture }
        end
    end

    -- How high a sheet is at one place of its picture. Within one facet this is a plane.
    local function height(one, u, v)
        return one.at * (EDGE + DOME - math.abs(u - 0.5) * SIDE - math.abs(v - peak) * LONG * 0.8)
    end

    -- The box of a facet in its picture: left, right, top, bottom.
    local function boxOf(i)
        local facet = FACETS[i]
        local left, right = 0, 0.5
        if facet[1] > 0 then
            left, right = 0.5, 1
        end
        if facet[2] > 0 then
            return left, right, 0, peak
        end
        return left, right, peak, 1
    end

    -- Everything that does not change while the arrow turns.
    local function layout()
        for _, one in ipairs(sheets) do
            one.corners = one.corners or {}
            for i, texture in ipairs(one) do
                local left, right, top, bottom = boxOf(i)
                texture:SetTexCoord(left, right, top, bottom)
                texture:ClearAllPoints()
                texture:SetPoint("TOPLEFT", frame, "CENTER", (left - 0.5) * side, (0.5 - top) * side)
                texture:SetSize((right - left) * side, (bottom - top) * side)
                one.corners[i] = {
                    { left, top, height(one, left, top) },
                    { left, bottom, height(one, left, bottom) },
                    { right, top, height(one, right, top) },
                    { right, bottom, height(one, right, bottom) },
                }
            end
        end
        if not hasGem then
            return
        end
        local radius = SEAT * stone[1]
        for _, one in ipairs(inlay) do
            local piece, texture = one.piece, one.texture
            local wide, unit = SEAT * (piece.wide or 1), CUT
            if piece.stone then
                wide = radius * piece.wide
            elseif piece.inner then
                unit = radius * stone[2]
                wide = unit * piece.inner
            end
            local half = wide * GROW * side / FIT
            -- What does not turn is only seen from the side; the rest is bent by its corners.
            local tall = piece.still and half * SQUASH or half
            one.half, one.high = half, (LEVEL - (piece.down or 0) * COLLAR - MIDDLE) * GROW * RISE * side
            one.x, one.y = (piece.x or 0) * unit * GROW * side, (piece.y or 0) * unit * GROW * side
            if piece.inner then
                one.y = one.y * SQUASH
            end
            texture:ClearAllPoints()
            texture:SetPoint("TOPLEFT", frame, "CENTER", -half, tall)
            texture:SetSize(2 * half, 2 * tall)
            if piece.file == "shape" then
                local reach = SHAPE_R / FIT
                texture:SetTexCoord(0.5 - reach, 0.5 + reach, SHAPE_AT - reach, SHAPE_AT + reach)
            end
        end
    end

    local function turnInlay(cos, sin)
        local far = (0.5 - peak) * GROW * side
        local middleX, middleY = -far * sin, far * cos * SQUASH
        for i = 1, #inlay do
            local one = inlay[i]
            local texture, half = one.texture, one.half
            local x, y = middleX + one.x, middleY + one.high + one.y
            if one.piece.still then
                for corner = 1, 4 do
                    texture:SetVertexOffset(corner, x, y)
                end
            else
                for corner = 1, 4 do
                    local right = corner > 2 and half or -half
                    local up = corner % 2 == 1 and half or -half
                    texture:SetVertexOffset(
                        corner,
                        x + right * cos - up * sin - right,
                        y + (right * sin + up * cos) * SQUASH - up
                    )
                end
            end
        end
    end

    local function turn()
        local cos, sin = math.cos(angle), math.sin(angle)
        local squash, rise = GROW * SQUASH * side, GROW * RISE * side
        for _, one in ipairs(sheets) do
            for i = 1, #FACETS do
                local texture, corners = one[i], one.corners[i]
                for corner = 1, 4 do
                    local c = corners[corner]
                    local x, y = c[1] - 0.5, 0.5 - c[2]
                    texture:SetVertexOffset(
                        corner,
                        (x * cos - y * sin) * GROW * side - x * side,
                        (x * sin + y * cos) * squash + (c[3] - MIDDLE) * rise - y * side
                    )
                end
                if one.lit then
                    -- The light comes from the upper left of the screen and stays there while the arrow turns.
                    -- Never over 1: the game cannot make a picture brighter than it is.
                    local color = colors.metal
                    local across, along = FACETS[i][1] * SIDE, FACETS[i][2] * LONG
                    local toLeft = across * cos - along * sin
                    local toTop = across * sin + along * cos
                    local light = math.min(1, 0.88 + one.lit * (0.85 * toTop - 0.5 * toLeft))
                    texture:SetVertexColor(color[1] * light, color[2] * light, color[3] * light)
                end
            end
        end
        if hasGem then
            turnInlay(cos, sin)
        end
    end

    local function paint(texture, file)
        texture:SetTexture(file, "CLAMP", "CLAMP", "TRILINEAR")
    end

    function lying.SetLook(files, metal, gem, shape)
        if not sheets then
            make()
        end
        hasGem = gem ~= nil
        peak = hasGem and GEM_AT or PLAIN_AT
        stone = STONES[shape] or STONES.round
        colors.metal, colors.gem = metal, gem
        for _, one in ipairs(sheets) do
            for _, texture in ipairs(one) do
                paint(texture, files[one.kind])
                if one.kind == "metal" and not one.lit then
                    texture:SetVertexColor(metal[1] * EDGE_LIGHT, metal[2] * EDGE_LIGHT, metal[3] * EDGE_LIGHT)
                end
            end
        end
        if hasGem and not inlay then
            makeInlay()
        end
        for _, one in ipairs(inlay or {}) do
            local piece, texture = one.piece, one.texture
            texture:SetShown(hasGem)
            if hasGem then
                local color, light = TINTS[piece.tint] or colors[piece.tint], piece.light or 1
                paint(texture, files[piece.file])
                texture:SetVertexColor(color[1] * light, color[2] * light, color[3] * light, piece.alpha or 1)
            end
        end
        layout()
        if angle then
            turn()
        end
    end

    function lying.SetSide(units)
        if units == side then
            return
        end
        side = units
        if sheets then
            layout()
            if angle then
                turn()
            end
        end
    end

    function lying.SetAngle(radians)
        if angle and math.abs(radians - angle) < STEP then
            return
        end
        angle = radians
        turn()
    end

    function lying.SetShown(shown)
        frame:SetShown(shown)
    end

    function lying.SetLayer(name)
        layer = name
        for _, one in ipairs(sheets or {}) do
            for _, texture in ipairs(one) do
                texture:SetDrawLayer(name, one.sublevel)
            end
        end
        for _, one in ipairs(inlay or {}) do
            one.texture:SetDrawLayer(name, one.piece.sublevel)
        end
    end
    return lying
end
