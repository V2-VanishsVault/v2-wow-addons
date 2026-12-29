-- An arrow seen from the side (ADR-0126), drawn from the same gray pictures as the flat one. The body is a plate with
-- a thick edge that rises in four facets to a peak under the inset, and the inset is a stone standing on it.
--
-- Each facet is flat, so moving the corners of a texture (SetVertexOffset) shows it exactly: the game splits a
-- texture in two triangles, and only a flat piece has no crease between them. The edge is the same picture several
-- times, one step above the other. tools/lustre-arrows/tilt.ts draws the same with the same numbers, to look at.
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
local STONE, CROWN = 0.03, 0.035 -- the same two for the inset
local LEVELS, STONES = 5, 3 -- how many pictures make the edge of the body and of the inset
local EDGE_LIGHT = 0.44 -- how bright an edge is
local STEP = 0.002 -- radians: a smaller turn cannot be seen

-- Where each inset lies in its picture: left, right, top, bottom. From `bun tools/lustre-arrows/tilt.ts gems`; the
-- peak of the body is in its middle. The plain arrow has a peak and no inset.
local GEMS = {
    modern = {
        round = { 0.375, 0.625, 0.551, 0.820 },
        teardrop = { 0.375, 0.625, 0.441, 0.820 },
        diamond = { 0.402, 0.598, 0.570, 0.805 },
        trillion = { 0.391, 0.609, 0.570, 0.773 },
        star = { 0.391, 0.609, 0.570, 0.801 },
        heart = { 0.398, 0.602, 0.590, 0.805 },
    },
    gilded = {
        round = { 0.395, 0.605, 0.582, 0.793 },
        teardrop = { 0.434, 0.566, 0.582, 0.793 },
        diamond = { 0.414, 0.586, 0.582, 0.793 },
        trillion = { 0.402, 0.598, 0.582, 0.766 },
        star = { 0.402, 0.598, 0.582, 0.793 },
        heart = { 0.410, 0.590, 0.602, 0.793 },
    },
    flat = {
        round = { 0.398, 0.602, 0.586, 0.789 },
        teardrop = { 0.434, 0.566, 0.586, 0.789 },
        diamond = { 0.414, 0.586, 0.586, 0.789 },
        trillion = { 0.406, 0.594, 0.586, 0.762 },
        star = { 0.406, 0.594, 0.586, 0.789 },
        heart = { 0.414, 0.586, 0.602, 0.789 },
    },
}
Tilt.GEMS = GEMS
local ALL, PLAIN = { 0, 1, 0, 1 }, { 0.4, 0.6, 0.55, 0.75 }

-- The four facets: which half of the picture, sideways and lengthways.
local FACETS = { { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } }

--- A lying arrow on a frame, hidden until it is shown. It makes its textures at the first look.
---   SetLook(files, metal, gem, set, shape)   files = { outline, metal, gem }; the colors are { r, g, b }
---   SetSide(units)                           how large the picture would be from above
---   SetAngle(radians)                        a number that may be read, never a secret
---   SetShown(shown), SetLayer(layer)
function Tilt.New(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)
    frame:EnableMouse(false)
    frame:Hide()
    local lying = { frame = frame }
    -- A sheet: one picture as four facets. at = how far up its edge it is, 1 for the top; stone: it is the inset's.
    local sheets
    local box, peak = PLAIN, 0.65
    local colors = {}
    local side, layer, angle = 32, "ARTWORK", nil

    local function sheet(kind, at, sublevel, lit)
        local one = { kind = kind, at = at, sublevel = sublevel, lit = lit }
        for i = 1, #FACETS do
            local texture = frame:CreateTexture(nil, layer, nil, sublevel)
            -- It moves by parts of a pixel. Held to whole ones, the facets would come apart.
            texture:SetSnapToPixelGrid(false)
            texture:SetTexelSnappingBias(0)
            one[i] = texture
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
        for i = 0, STONES - 1 do
            sheet("gem", i / STONES, i - 1)
        end
        sheet("gem", 1, 2, 0.4)
    end

    -- How high a sheet is at one place of its picture. Within one facet this is a plane.
    local function height(one, u, v)
        local across, along = math.abs(u - 0.5), math.abs(v - peak)
        local body = EDGE + DOME - across * SIDE - along * LONG * 0.8
        if one.kind ~= "gem" then
            return one.at * body
        end
        local crown = one.at == 1 and CROWN * (1 - across / (box[2] - box[1]) - along / (box[4] - box[3])) or 0
        return body + one.at * STONE + crown
    end

    -- The box of a facet in its picture: left, right, top, bottom.
    local function boxOf(one, i)
        local whole, facet = one.kind == "gem" and box or ALL, FACETS[i]
        local left, right = whole[1], 0.5
        if facet[1] > 0 then
            left, right = 0.5, whole[2]
        end
        if facet[2] > 0 then
            return left, right, whole[3], peak
        end
        return left, right, peak, whole[4]
    end

    -- Everything that does not change while the arrow turns.
    local function layout()
        for _, one in ipairs(sheets) do
            for i, texture in ipairs(one) do
                local left, right, top, bottom = boxOf(one, i)
                texture:SetTexCoord(left, right, top, bottom)
                texture:ClearAllPoints()
                texture:SetPoint("TOPLEFT", frame, "CENTER", (left - 0.5) * side, (0.5 - top) * side)
                texture:SetSize((right - left) * side, (bottom - top) * side)
                local corners = one.corners or {}
                one.corners = corners
                corners[i] = {
                    { left, top, height(one, left, top) },
                    { left, bottom, height(one, left, bottom) },
                    { right, top, height(one, right, top) },
                    { right, bottom, height(one, right, bottom) },
                }
            end
        end
    end

    local function turn()
        local cos, sin = math.cos(angle), math.sin(angle)
        local squash, rise = GROW * SQUASH * side, GROW * RISE * side
        for _, one in ipairs(sheets) do
            local color = colors[one.kind]
            if one.kind ~= "gem" or color then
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
                        local across, along = FACETS[i][1] * SIDE, FACETS[i][2] * LONG
                        local toLeft = across * cos - along * sin
                        local toTop = across * sin + along * cos
                        local light = math.min(1, 0.88 + one.lit * (0.85 * toTop - 0.5 * toLeft))
                        texture:SetVertexColor(color[1] * light, color[2] * light, color[3] * light)
                    end
                end
            end
        end
    end

    function lying.SetLook(files, metal, gem, set, shape)
        if not sheets then
            make()
        end
        box = GEMS[set] and GEMS[set][shape] or PLAIN
        peak = (box[3] + box[4]) / 2
        colors.metal, colors.gem = metal, gem
        for _, one in ipairs(sheets) do
            local file, color = files[one.kind], colors[one.kind]
            for _, texture in ipairs(one) do
                texture:SetShown(file ~= nil)
                if file then
                    texture:SetTexture(file, "CLAMP", "CLAMP", "TRILINEAR")
                    if color and not one.lit then
                        texture:SetVertexColor(color[1] * EDGE_LIGHT, color[2] * EDGE_LIGHT, color[3] * EDGE_LIGHT)
                    end
                end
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
    end
    return lying
end
