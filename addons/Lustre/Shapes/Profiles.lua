-- The ends a unit frame or a cast bar can have (docs/plan/unit-shapes.md): what each looks like, and where the line
-- of its border lies. Only numbers: nothing here calls the game. Shapes.lua lays them on the frames.
--
-- The left and the right end are picked on their own (ADR-0193), so there are two kinds of id:
--
--   * An end is what the player picks: "rise" is Angled /, on whichever side.
--   * A drawing is what that end looks like from its tip inward. "/" has its upper corner out at the right of a frame,
--     but its lower one at the left: the drawings "upper" and "lower". "\" is the other way round. All other ends look
--     the same from both sides, and their drawing has the end's own id.
--
--   ns.ShapeProfiles.LIST                            the ends in the order of the page: id, name, depth, and least
--                                                    and most where its border is even only between those depths
--   ns.ShapeProfiles.Get(end)                        one of them, or nil
--   ns.ShapeProfiles.Cut(end, height, depth)         how far it reaches in. depth: nil or 0 for the end's own
--   ns.ShapeProfiles.Range(end)                      the least and the most depth the page offers for it
--   ns.ShapeProfiles.Mirror(end)                     the end that looks the same from the other side: "/" for "\"
--   ns.ShapeProfiles.Inward(end, side)               its drawing at "left" or "right"
--
-- All below take a drawing, so ask Inward first: "rise" and "fall" are none, and raise an error.
--
--   ns.ShapeProfiles.At(id, t)                       how far in the outline lies at a height t, 0 (top) to 1 (bottom),
--                                                    as a share of the cut
--   ns.ShapeProfiles.Line(id, height, cut, d)        the line that lies d inside the outline: how far its box begins
--                                                    in from the end, from the top and from the bottom, and its own cut
--   ns.ShapeProfiles.Across(id, height, cut, d, y)   how far in that line lies, y below the top of the frame
--   ns.ShapeProfiles.Run(id, height, cut, d)         that line in straight parts, from the top border (y = d) to the
--                                                    lower one: { x, y, x, y, then where the border faces at its upper
--                                                    and at its lower point, each out and up }. As many for every d, so
--                                                    that the nth part of two lines bound one piece of border
--   ns.ShapeProfiles.Mask(id, stop, height, cut, d)  the box of the mask for that line: in from the end, from the top
--                                                    and from the bottom, and its width. Below 0: outside the frame
--   ns.ShapeProfiles.Picture(id, stop, side, pixels) the name of its picture; pixels: how wide it is on the screen
--   ns.ShapeProfiles.Shadow(id, height, cut, reach)  the name of a shadow's picture, and its box as from Mask
--
-- "flat", the straight end, needs no mask: its cut is 0, and Mask, Picture and Shadow answer nil.
--
-- All lengths are in one unit, the frame's own. A mask that keeps hides what lies past the line, toward the end of the
-- frame; one that stops hides what lies short of it. The pictures are drawn by scripts/shape-textures.ts, which has the
-- same shapes and numbers; shape-textures.test.ts compares the two.
local _, ns = ...
if not ns.me then
    return
end

local Profiles = {}
ns.ShapeProfiles = Profiles

local sqrt, min, max, abs = math.sqrt, math.min, math.max, math.abs

Profiles.LEAST, Profiles.MOST = 0.15, 0.6 -- the depths the page offers
local END = 1 / 4 -- the share of a mask's picture the shape lies in; the rest is solid
-- A clear rim on the other side of the shape. The game draws a picture's last column on and on past its side, so an end
-- that touches that side would let all through there, and the dark outline of the border would be painted over.
local RIM = 1 / 32
local SIZES = { 32, 64, 128, 256 }
-- The reach of a drawn shadow, as a share of the frame's height. The nearest one is used.
local REACHES = { 0.06, 0.09, 0.135, 0.2, 0.3, 0.45 }
local CORNER = 1 / 3 -- Cut corners: how high a corner is
local SLIGHT = 0.02 -- the least cut of a line, as a share of the height: a border wider than the end is deep is square

local ANGLE = 0.5 -- the depth of both angled ends, as they share their drawings

Profiles.LIST = {
    { id = "flat", name = "Straight", depth = 0 },
    { id = "rise", name = "Angled /", depth = ANGLE, left = "lower", right = "upper", mirror = "fall" },
    { id = "fall", name = "Angled \\", depth = ANGLE, left = "upper", right = "lower", mirror = "rise" },
    { id = "spear", name = "Spearhead", depth = 0.4 },
    { id = "round", name = "Rounded", depth = 0.5, least = 0.25 },
    { id = "cut", name = "Cut corners", depth = 0.3, most = 0.4 },
    { id = "notch", name = "Swallowtail", depth = 0.3, most = 0.45 },
    { id = "saber", name = "Saber", depth = 0.55, least = 0.45 },
    { id = "saberup", name = "Saber, turned over", depth = 0.55, least = 0.45 },
}

local AT = {
    flat = function()
        return 0
    end,
    upper = function(t)
        return t
    end,
    lower = function(t)
        return 1 - t
    end,
    spear = function(t)
        return abs(2 * t - 1)
    end,
    round = function(t)
        return 1 - sqrt(max(0, 1 - (2 * t - 1) ^ 2))
    end,
    cut = function(t)
        return max(0, 1 - min(t, 1 - t) / CORNER)
    end,
    notch = function(t)
        return 1 - abs(2 * t - 1)
    end,
    saber = function(t)
        return 1 - sqrt(max(0, 1 - t * t))
    end,
    saberup = function(t)
        return 1 - sqrt(max(0, 1 - (1 - t) ^ 2))
    end,
}

local byId = {}
local drawnAt = {} -- the depth each drawing has in its shadow's picture
for _, shape in ipairs(Profiles.LIST) do
    byId[shape.id] = shape
    drawnAt[shape.right or shape.id], drawnAt[shape.left or shape.id] = shape.depth, shape.depth
end

function Profiles.Get(id)
    return byId[id]
end

function Profiles.Inward(id, side)
    return byId[id][side] or id
end

function Profiles.Range(id)
    return byId[id].least or Profiles.LEAST, byId[id].most or Profiles.MOST
end

function Profiles.Mirror(id)
    return byId[id].mirror or id
end

function Profiles.Cut(id, height, depth)
    if id == "flat" then
        return 0
    end
    if not depth or depth <= 0 then
        depth = byId[id].depth
    end
    local least, most = Profiles.Range(id)
    return height * max(least, min(most, depth))
end

function Profiles.At(id, t)
    return AT[id](max(0, min(1, t)))
end

-- Without this an angled end would get the line of a saber, and the name of a picture that does not exist.
local function drawing(id)
    return AT[id] or error("Shapes: no drawing " .. tostring(id) .. ", ask Inward first", 3)
end

function Profiles.Line(id, height, cut, d)
    drawing(id)
    if d <= 0 then
        return 0, 0, 0, cut
    end
    if id == "flat" then
        return d, 0, 0, 0
    end
    if id == "upper" or id == "lower" then
        -- One straight line from corner to corner, moved in.
        return d * sqrt(height ^ 2 + cut ^ 2) / height, 0, 0, cut
    end
    if id == "spear" or id == "notch" then
        -- Two straight lines: the same picture, moved in.
        return d * sqrt((height / 2) ^ 2 + cut ^ 2) / (height / 2), 0, 0, cut
    end
    local least = height * SLIGHT
    local edge = min(d, height / 2 - least) -- a border thicker than half the frame leaves no inside
    if id == "cut" then
        local h = height * CORNER
        return d, edge, edge, max(least, cut * (1 + d * sqrt(1 / cut ^ 2 + 1 / h ^ 2) - d / h) - d)
    end
    -- A saber's straight side needs no moving: there the border's own strip lies over it.
    return d, id == "saber" and 0 or edge, id == "saberup" and 0 or edge, max(least, cut - d)
end

function Profiles.Across(id, height, cut, d, y)
    local x, top, bottom, own = Profiles.Line(id, height, cut, d)
    return x + own * Profiles.At(id, (y - top) / (height - top - bottom))
end

-- Where the parts of a line meet, as shares of its height: the corners of a straight drawing. A curve is cut into parts
-- that turn by the same angle each: a part and the real curve are at most a fifth of a pixel apart at a height of 50.
local BREAKS = { spear = { 0.5 }, notch = { 0.5 }, cut = { CORNER, 1 - CORNER } }
local TURNS = { round = 12, saber = 8, saberup = 8 }
-- t -> the angle turned since the upper end, and back.
local ANGLE_AT = {
    round = function(t)
        return math.acos(1 - 2 * t)
    end,
    saber = math.asin,
    saberup = function(t)
        return -math.asin(1 - t)
    end,
}
local AT_ANGLE = {
    round = function(a)
        return (1 - math.cos(a)) / 2
    end,
    saber = math.sin,
    saberup = function(a)
        return 1 + math.sin(a)
    end,
}
-- Where a curve faces at t, out and up, for a box of w by h.
local FACES = {
    round = function(t, w, h)
        return sqrt(max(0, 1 - (2 * t - 1) ^ 2)) / w, (1 - 2 * t) * 2 / h
    end,
    saber = function(t, w, h)
        return sqrt(max(0, 1 - t * t)) / w, -t / h
    end,
    saberup = function(t, w, h)
        return sqrt(max(0, 1 - (1 - t) ^ 2)) / w, (1 - t) / h
    end,
}

function Profiles.Run(id, height, cut, d)
    local x, top, bottom, own = Profiles.Line(id, height, cut, d)
    local h = height - top - bottom
    local from, to = max(0, (d - top) / h), min(1, 1 - (d - bottom) / h)
    local spots = { from }
    local turns = TURNS[id]
    if turns then
        local a, b = ANGLE_AT[id](from), ANGLE_AT[id](to)
        for i = 1, turns - 1 do
            spots[i + 1] = AT_ANGLE[id](a + (b - a) * i / turns)
        end
    end
    for _, t in ipairs(BREAKS[id] or {}) do
        spots[#spots + 1] = max(from, min(to, t))
    end
    spots[#spots + 1] = to
    local out = {}
    for i = 1, #spots - 1 do
        local t, u = spots[i], spots[i + 1]
        local x0, y0, x1, y1 = x + own * AT[id](t), top + h * t, x + own * AT[id](u), top + h * u
        local part = { x0, y0, x1, y1 }
        for j = 1, 2 do
            local side, up = y1 - y0, x0 - x1
            if turns then
                side, up = FACES[id](j == 1 and t or u, own, h)
            end
            local length = max(sqrt(side * side + up * up), 1e-9)
            part[3 + 2 * j], part[4 + 2 * j] = side / length, up / length
        end
        out[i] = part
    end
    return out
end

function Profiles.Mask(id, stop, height, cut, d)
    if id == "flat" then
        return nil
    end
    local x, top, bottom, own = Profiles.Line(id, height, cut, d)
    local width = own / END
    if stop then
        return x + own + (RIM - 1) * width, top, bottom, width
    end
    return x - RIM * width, top, bottom, width
end

-- The picture nearest in size, so that the edge stays about one pixel soft.
local function nearest(list, v)
    for i = 1, #list - 1 do
        if v < sqrt(list[i] * list[i + 1]) then
            return list[i], i
        end
    end
    return list[#list], #list
end

function Profiles.Picture(id, stop, side, pixels)
    drawing(id)
    if id == "flat" then
        return nil
    end
    local size = nearest(SIZES, pixels)
    return string.format("%s-%s-%s-%d", id, stop and "stop" or "keep", side == "left" and "l" or "r", size)
end

function Profiles.Shadow(id, height, cut, reach)
    drawing(id)
    if id == "flat" then
        return nil
    end
    local share, i = nearest(REACHES, reach / height)
    -- Drawn at the shape's own depth, so at another one it is wider or narrower there.
    local out = share * cut / drawnAt[id]
    return string.format("%s-shadow-%d", id, i), -out, -share * height, -share * height, cut + out
end
