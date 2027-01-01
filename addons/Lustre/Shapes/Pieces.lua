-- Lays border art along a frame's end of ours (docs/plan/unit-shapes.md, "Lustre's own borders"). Borders.lua,
-- Metal.lua, Glass.lua and, through the first, Shine.lua use it. No mask is needed: an end is a row of pieces, each
-- with its four corners moved onto the outer and the inner line of the border (ShapeProfiles.Run), so pieces share
-- their edges and leave no gap.
--
--   ns.EndPieces.Read(e, frame, side)   e: an end as Borders.lua has it ({ angled, top, bottom, cut }). Where the frame
--                                       has an end of ours it takes that line: top, bottom, and ours = true. An end
--                                       that is no single straight line also gets shape (a drawing of Profiles.lua) and
--                                       own (its cut); cut stays DaylightUI's, which its strips go by. Returns e
--   ns.EndPieces.Place(texture, rel, side, H, o, i)   puts a texture's corners on two lines (below)
--   ns.EndPieces.Lay(list, side, rel, e, H, d0, d1, make, each)   the band between d0 and d1 inside that end. side:
--                                       "LEFT" or "RIGHT". The pieces are list[side .. 1] and on; make() makes a
--                                       missing one. each(texture, outer, inner) dresses one: its parts of both lines,
--                                       as from Run. Shows them, and hides what an earlier layout had more
--   ns.EndPieces.Hide(list, side)       hides them all
--   ns.EndPieces.Shade(texture, outer, side, fine)   gives it the part of a style's corner picture that has the light
--                                       of that direction: so the shading turns with the end, as round a corner
local _, ns = ...
if not ns.me or not ns.ShapeProfiles then
    return
end

local Profiles = ns.ShapeProfiles
local Pieces = {}
ns.EndPieces = Pieces

-- The cell of scripts/border-textures.ts that is sampled: the fourth, whose curve is 1.5 times the band. A smaller one
-- has no room for a direction at the inner line, a larger one fewer texels across the band.
local CELL, CURVE = 4, 1.5

function Pieces.Read(e, frame, side)
    local one = e.angled and ns.Shapes and ns.Shapes.EndAt(frame, side)
    if one then
        e.ours, e.top, e.bottom = true, one.top, one.bottom
        if one.shape ~= "upper" and one.shape ~= "lower" then
            e.shape, e.own = one.shape, one.cut
        end
    end
    return e
end

--- Puts a texture's four corners on two lines. o, i: { x, y, x, y }, upper end and lower end of its outer and its inner
--- side, in from that side of rel and down from its top.
--- All pieces of an end have the same rectangle: the game moves those onto whole pixels, and pieces with one each would
--- part by up to half a pixel.
function Pieces.Place(texture, rel, side, H, o, i)
    local left = side == "LEFT"
    local wide = H -- any width above 0 does: the corners are moved from there
    texture:ClearAllPoints()
    texture:SetPoint("TOP" .. side, rel, "TOP" .. side, 0, 0)
    texture:SetPoint("BOTTOM" .. side, rel, "BOTTOM" .. side, 0, 0)
    texture:SetWidth(wide)
    local a, b = left and o or i, left and i or o -- the pieces' left and right edge
    local way, off = left and 1 or -1, left and 0 or wide
    texture:SetVertexOffset(1, way * a[1] + off, -a[2])
    texture:SetVertexOffset(2, way * a[3] + off, H - a[4])
    off = left and -wide or 0
    texture:SetVertexOffset(3, way * b[1] + off, -b[2])
    texture:SetVertexOffset(4, way * b[3] + off, H - b[4])
end

local function hideFrom(list, side, i)
    while list[side .. i] do
        list[side .. i]:Hide()
        i = i + 1
    end
end

function Pieces.Hide(list, side)
    hideFrom(list, side, 1)
end

function Pieces.Lay(list, side, rel, e, H, d0, d1, make, each)
    local outer, inner = Profiles.Run(e.shape, H, e.own, d0), Profiles.Run(e.shape, H, e.own, d1)
    for i, o in ipairs(outer) do
        local key = side .. i
        local texture = list[key]
        if not texture then
            texture = make()
            list[key] = texture
        end
        Pieces.Place(texture, rel, side, H, o, inner[i])
        each(texture, o, inner[i])
        texture:Show()
    end
    hideFrom(list, side, #outer + 1)
end

function Pieces.Shade(texture, o, side, fine)
    local below = o[6] + o[8] < 0
    -- out, up: where the border faces; depth: 0 at its outer line, 1 at its inner one.
    local function spot(out, up, depth)
        local h = CURVE - depth
        local u, v = 1 - h * out / CURVE, 1 - h * math.abs(up) / CURVE
        v = below and 1 - v or v
        return ((CELL - 1) * 16 + 0.5 + 15 * u) / 128, ((below and 16 or 0) + (fine and 32 or 0) + 0.5 + 15 * v) / 64
    end
    local near, far = side == "LEFT" and 0 or 1, side == "LEFT" and 1 or 0 -- depth at the piece's left and right edge
    local u1, v1 = spot(o[5], o[6], near)
    local u2, v2 = spot(o[7], o[8], near)
    local u3, v3 = spot(o[5], o[6], far)
    local u4, v4 = spot(o[7], o[8], far)
    texture:SetTexCoord(u1, v1, u2, v2, u3, v3, u4, v4)
end
