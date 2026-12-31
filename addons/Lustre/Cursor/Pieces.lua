-- What everything round the pointer is drawn with (docs/plan/cursor.md, ADR-0155). A piece is one picture in up to
-- three layers: a shadow under all pieces, the picture in its color (BLEND), and light over all (ADD). The shadow, or
-- the dark edge the files of scripts/cursor-textures.ts have of their own, keeps it in sight on snow; the light does
-- in the dark.
--
-- On an orbit a piece also has a depth: Kit.Depth puts all its layers behind or before those of the others.
--
-- Everything here but New, Dress and Fill runs every frame: it makes no table, function or string.
local _, ns = ...
if not ns.me then
    return
end

local Tints = ns.Tints
local Kit = {}
ns.CursorKit = Kit

-- Draw layers for the depths, far to near: three levels for each, one for each layer of a piece.
local BANDS = 10
local BAND_LAYER, BAND_LEVEL = {}, {}
for band = 0, BANDS - 1 do
    BAND_LAYER[band] = band < BANDS / 2 and "BACKGROUND" or "ARTWORK"
    BAND_LEVEL[band] = -8 + 3 * (band % (BANDS / 2))
end

local STEPS = 32 -- how many shades a ramp has
local CLASS = "class"
local floor, max, min = math.floor, math.max, math.min

function Kit.File(name)
    return ns.Texture("cursor/" .. name, "png")
end

--- One texture of ours that moves by less than a pixel, so it is never pulled onto the pixel grid.
function Kit.Texture(frame, layer, level, blend)
    local texture = frame:CreateTexture(nil, layer, nil, level)
    texture:SetBlendMode(blend or "BLEND")
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    texture:Hide()
    return texture
end

-- ---------------------------------------------------------------------------------------------
-- Pieces
-- ---------------------------------------------------------------------------------------------

--- A piece on a frame. Its places count from that point of the frame.
function Kit.New(frame, point)
    return { frame = frame, point = point or "CENTER" }
end

-- Undoes Kit.Depth and Kit.Slant: a piece may be of another look next.
local function plain(p)
    if p.band then
        p.band = nil
        if p.under then
            p.under:SetDrawLayer("BACKGROUND", 0)
        end
        p.body:SetDrawLayer("ARTWORK", 0)
        if p.light then
            p.light:SetDrawLayer("OVERLAY", 0)
        end
    end
    if p.slants then
        p.slants = nil
        for corner = 1, 4 do
            p.body:SetVertexOffset(corner, 0, 0)
            if p.light then
                p.light:SetVertexOffset(corner, 0, 0)
            end
        end
    end
end

--- What a piece is made of: { body, under, light = names of files, underBy, lightBy = their size beside the body's (1),
--- twin = true when its light is slanted with it, lightAlpha (1), lift = how much whiter the light is than the color
--- (0.35) }.
function Kit.Dress(p, art)
    if art.under and not p.under then
        p.under = Kit.Texture(p.frame, "BACKGROUND", 0)
    end
    p.body = p.body or Kit.Texture(p.frame, "ARTWORK", 0)
    if art.light and not p.light then
        p.light = Kit.Texture(p.frame, "OVERLAY", 0, "ADD")
    end
    plain(p)
    p.twin = art.twin -- its light has the same shape, so it slants with it
    p.hasUnder, p.hasLight = art.under ~= nil, art.light ~= nil
    p.underBy, p.lightBy = art.underBy or 1, art.lightBy or 1
    p.lightAlpha, p.lift = art.lightAlpha or 1, art.lift or 0.35
    p.body:SetTexture(Kit.File(art.body))
    p.body:SetTexCoord(0, 1, 0, 1)
    if p.under then
        p.under:SetTexture(art.under and Kit.File(art.under) or nil)
        p.under:SetVertexColor(1, 1, 1)
    end
    if p.light then
        p.light:SetTexture(art.light and Kit.File(art.light) or nil)
        p.light:SetTexCoord(0, 1, 0, 1)
    end
    Kit.Turn(p, 0)
    p.shown = nil
    Kit.Show(p, false)
end

--- The part of the file that shows, on the body and on a light made of the same file.
function Kit.Cut(p, left, right, top, bottom)
    p.body:SetTexCoord(left, right, top, bottom)
    if p.hasLight then
        p.light:SetTexCoord(left, right, top, bottom)
    end
end

function Kit.Show(p, on)
    if p.shown == on or not p.body then
        return
    end
    p.shown = on
    p.body:SetShown(on)
    if p.under then
        p.under:SetShown(on and p.hasUnder)
    end
    if p.light then
        p.light:SetShown(on and p.hasLight)
    end
end

function Kit.At(p, x, y)
    p.body:SetPoint("CENTER", p.frame, p.point, x, y)
    if p.hasUnder then
        p.under:SetPoint("CENTER", p.frame, p.point, x, y)
    end
    if p.hasLight then
        p.light:SetPoint("CENTER", p.frame, p.point, x, y)
    end
end

function Kit.Size(p, size)
    p.body:SetSize(size, size)
    if p.hasUnder then
        p.under:SetSize(size * p.underBy, size * p.underBy)
    end
    if p.hasLight then
        p.light:SetSize(size * p.lightBy, size * p.lightBy)
    end
end

--- Before Alpha: the game sets the alpha back to 1 with each color.
function Kit.Tint(p, r, g, b)
    p.body:SetVertexColor(r, g, b)
    if p.hasLight then
        local lift = p.lift
        p.light:SetVertexColor(r + (1 - r) * lift, g + (1 - g) * lift, b + (1 - b) * lift)
    end
end

function Kit.Alpha(p, alpha)
    p.body:SetAlpha(alpha)
    if p.hasUnder then
        p.under:SetAlpha(alpha)
    end
    if p.hasLight then
        p.light:SetAlpha(alpha * p.lightAlpha)
    end
end

--- To the left, in radians.
function Kit.Turn(p, angle)
    p.body:SetRotation(angle)
    if p.light then
        p.light:SetRotation(angle)
    end
end

--- How near a piece is, 0 (behind all others) to 1 (before them).
function Kit.Depth(p, near)
    local band = floor(max(0, min(0.999, near)) * BANDS)
    if p.band == band then
        return
    end
    p.band = band
    local layer, level = BAND_LAYER[band], BAND_LEVEL[band]
    if p.under then
        p.under:SetDrawLayer(layer, level)
    end
    p.body:SetDrawLayer(layer, level + 1)
    if p.light then
        p.light:SetDrawLayer(layer, level + 2)
    end
end

-- The texture is one unit large at the middle, and each corner is moved out from the unit's own.
local function slant(texture, p, x, y, ax, ay, bx, by)
    texture:SetPoint("CENTER", p.frame, p.point, x, y)
    texture:SetVertexOffset(1, bx - ax + 0.5, by - ay - 0.5)
    texture:SetVertexOffset(2, -ax - bx + 0.5, -ay - by + 0.5)
    texture:SetVertexOffset(3, ax + bx - 0.5, ay + by - 0.5)
    texture:SetVertexOffset(4, ax - bx - 0.5, ay - by + 0.5)
end

--- Instead of At, Size and Turn: a picture that is turned away in space. a = from its middle to its right side, b = to
--- its top, as the eye sees them. A light of another shape only comes along: Kit.Light says how large it is.
function Kit.Slant(p, x, y, ax, ay, bx, by)
    if not p.slants then
        p.slants = true
        p.body:SetSize(1, 1)
        if p.twin then
            p.light:SetSize(1, 1)
        end
    end
    slant(p.body, p, x, y, ax, ay, bx, by)
    if p.twin then
        slant(p.light, p, x, y, ax, ay, bx, by)
    elseif p.hasLight then
        p.light:SetPoint("CENTER", p.frame, p.point, x, y)
    end
end

--- The light of a piece by itself.
function Kit.Light(p, size, alpha)
    p.light:SetSize(size, size)
    p.light:SetAlpha(alpha)
end

-- ---------------------------------------------------------------------------------------------
-- Colors
-- ---------------------------------------------------------------------------------------------

--- The colors of a saved word: those of Tints.lua, or "class".
function Kit.Stops(code)
    local word, inverted = Tints.Split(code)
    if word ~= CLASS then
        return Tints.StopsOrAccent(code)
    end
    local stops = Tints.ClassPair() or Tints.Accent()
    return inverted and Tints.Reversed(stops) or stops
end

--- A list of colors as numbers that a frame can read. Give it the ramp of last time to fill that again.
function Kit.Fill(ramp, stops)
    ramp = ramp or { r = {}, g = {}, b = {} }
    for i = 0, STEPS do
        ramp.r[i], ramp.g[i], ramp.b[i] = Tints.At(stops, i / STEPS)
    end
    return ramp
end

--- The color at a spot, 0 to 1.
function Kit.Color(ramp, spot)
    local i = math.floor(math.max(0, math.min(1, spot)) * STEPS + 0.5)
    return ramp.r[i], ramp.g[i], ramp.b[i]
end

--- A number from 0 to 1 that looks like chance, always the same for the same n and seed.
function Kit.Chance(n, seed)
    local v = math.sin(n * 12.9898 + seed * 78.233) * 43758.5453
    return v - math.floor(v)
end

--- Three shades of one color, dark to light, for what needs more than one.
function Kit.Shades(color)
    local r, g, b = color[1], color[2], color[3]
    return {
        { r * 0.45, g * 0.45, b * 0.45 },
        { r, g, b },
        { r + (1 - r) * 0.65, g + (1 - g) * 0.65, b + (1 - b) * 0.65 },
    }
end
