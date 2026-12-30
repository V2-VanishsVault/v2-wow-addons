-- The animations around the pointer (docs/plan/cursor.md, ADR-0155). None of them has a ring.
--
--   local o = Around.New(root)        o.frame is where all of it hangs
--   Around.Set(o, set)                set = { look, distance, size, speed, reverse, count, color, moves }
--   Around.Step(o, seconds, x, y)     every frame; x and y from the lower left corner of root
--   Around.Fade(o, 0 to 1)            how much of it shows, times its opacity
--
-- A new look is one entry in LOOKS. Its id is saved in the player's settings: keep it once shipped.
--   count   { least, most, at first }, when it is made of a number of pieces; plain = true: "size" means nothing to it
--   total   how many pieces it needs, from the count
--   make    once for each piece, after a change; step every frame, with t in seconds times the speed. No tables there.
--   still   the moment that shows while DaylightUI's Motion switch is off, and on the tiles
-- Speed goes up to 2, so no look gets brighter and darker more than 2.5 times a second (WCAG 2.3.1 allows 3).
local _, ns = ...
if not ns.me then
    return
end

local Kit = ns.CursorKit
local Around = {}
ns.CursorAround = Around

local sin, cos, pi, max, min = math.sin, math.cos, math.pi, math.max, math.min
local exp = math.exp
local FULL = 2 * pi
local TAIL = 13 -- pieces of a spark: its head and its tail
local GHOSTS = 6 -- pieces of an orb on a crossing orbit

Around.FASTEST = 2
-- The tilted path in orbit.png, as in SHAPES in scripts/cursor-textures.ts, and the crest of wave.png.
Around.ORBIT = { long = 0.44, short = 0.16, lean = 0.62 }
Around.WAVE = 0.42

local BEAD = { body = "orb", light = "glow", lightBy = 2.1, lightAlpha = 0.75 }
local POINT = { body = "dot", under = "shade", underBy = 1.5, light = "glow", lightBy = 1.7 }
local STAR = { body = "star", light = "glow", lightBy = 1.5, lightAlpha = 0.8, lift = 0.5 }
local RUNE = { body = "runes", light = "runes", lightAlpha = 0.45 }
local WAVE = { body = "wave", light = "wave", lightAlpha = 0.6 }
local EMBER =
    { body = "ember", under = "shade", underBy = 1.3, light = "glow", lightBy = 1.4, lightAlpha = 0.9, lift = 0.6 }
local MARK = { body = "mark", light = "mark", lightAlpha = 0.4 }
local TRACK = { body = "orbit" }

local function spread(o, p, i, n)
    Kit.Tint(p, Kit.Color(o.ramp, n > 1 and (i - 1) / (n - 1) or 0))
end

-- Where on a tilted path an angle is. side = 1 or -1: which way the path leans.
local function onOrbit(o, angle, side)
    local shape = Around.ORBIT
    local wide = 2.5 * o.r
    local u, v = shape.long * wide * cos(angle), shape.short * wide * sin(angle)
    local c, s = cos(shape.lean), sin(shape.lean)
    return (u * c - v * s) * side, u * s + v * c
end

Around.LOOKS = {
    {
        id = "spark",
        label = "Circling spark",
        count = { 1, 4, 1 },
        still = 0.32,
        total = function(count)
            return count * TAIL
        end,
        make = function(o, p, i)
            local back = (i - 1) % TAIL / TAIL
            Kit.Dress(p, POINT)
            Kit.Size(p, o.s * 1.5 * (back == 0 and 1.15 or 0.85 * (1 - 0.72 * back)))
            Kit.Tint(p, Kit.Color(o.ramp, back))
            Kit.Alpha(p, (1 - back) ^ 1.25)
        end,
        step = function(o, t)
            -- The tail keeps its shape at any distance: a step is a share of a piece, not of the circle.
            -- Its pieces lie closer where they are small.
            local gap = min(0.28, 0.4 * o.s / o.r)
            for i = 1, o.used do
                local arm, back = math.floor((i - 1) / TAIL), (i - 1) % TAIL
                local angle = o.way * (t * FULL / 1.7 + arm * FULL / o.n - back * (1 - 0.018 * back) * gap)
                Kit.At(o.pieces[i], cos(angle) * o.r, sin(angle) * o.r)
            end
        end,
    },
    {
        id = "orbs",
        label = "Orbs",
        count = { 1, 6, 3 },
        still = 0.35,
        make = function(o, p, i)
            Kit.Dress(p, BEAD)
            Kit.Size(p, o.s * 1.25)
            spread(o, p, i, o.n)
            Kit.Alpha(p, 1)
        end,
        step = function(o, t)
            for i = 1, o.used do
                local angle = o.way * t * FULL / 2.6 + (i - 1) * FULL / o.n
                local r = o.r * (1 + 0.1 * sin(t * 2.4 + i * 2))
                Kit.At(o.pieces[i], cos(angle) * r, sin(angle) * r)
            end
        end,
    },
    {
        id = "atom",
        label = "Crossing orbits",
        still = 0.42,
        total = function()
            return 2 + 2 * GHOSTS
        end,
        make = function(o, p, i)
            if i <= 2 then
                Kit.Dress(p, TRACK)
                Kit.Size(p, 2.5 * o.r)
                if i == 2 then
                    Kit.Cut(p, 1, 0, 0, 1)
                end
                Kit.Tint(p, Kit.Color(o.ramp, i - 1))
                Kit.Alpha(p, 0.4)
                Kit.At(p, 0, 0)
                return
            end
            local back = (i - 3) % GHOSTS
            Kit.Dress(p, back == 0 and BEAD or POINT)
            Kit.Tint(p, Kit.Color(o.ramp, i < 3 + GHOSTS and 0 or 1))
        end,
        step = function(o, t)
            for i = 3, o.used do
                local p = o.pieces[i]
                local second, back = i >= 3 + GHOSTS, (i - 3) % GHOSTS
                local angle = o.way * (t * FULL / 1.9 - back * 0.13) + (second and pi * 0.9 or 0)
                local x, y = onOrbit(o, angle, second and -1 or 1)
                -- The lower half of a path is in front: larger and brighter.
                local near = 0.5 - 0.5 * sin(angle)
                local size = o.s * (0.85 + 0.45 * near)
                Kit.Size(p, back == 0 and size * 1.15 or size * (1 - back / GHOSTS))
                Kit.Alpha(p, (back == 0 and 1 or 0.75 * (1 - back / GHOSTS)) * (0.55 + 0.45 * near))
                Kit.At(p, x, y)
            end
        end,
    },
    {
        id = "runes",
        label = "Runes",
        count = { 3, 8, 5 },
        still = 0.5,
        make = function(o, p, i)
            local cell = (i - 1) % 8
            local column, row = cell % 4, math.floor(cell / 4)
            Kit.Dress(p, RUNE)
            Kit.Cut(p, column / 4, (column + 1) / 4, row / 2, (row + 1) / 2)
            Kit.Size(p, o.s * 1.7)
            spread(o, p, i, o.n)
        end,
        step = function(o, t)
            for i = 1, o.used do
                local p = o.pieces[i]
                local angle = pi / 2 + o.way * t * FULL / 6 - (i - 1) * FULL / o.n
                Kit.At(p, cos(angle) * o.r, sin(angle) * o.r)
                Kit.Alpha(p, 0.8 + 0.2 * cos(t * 2.2 - (i - 1) * FULL / o.n))
            end
        end,
    },
    {
        id = "stars",
        label = "Turning stars",
        count = { 2, 8, 4 },
        still = 0.2,
        make = function(o, p, i)
            Kit.Dress(p, STAR)
            spread(o, p, i, o.n)
            Kit.Alpha(p, 1)
        end,
        step = function(o, t)
            for i = 1, o.used do
                local p = o.pieces[i]
                local angle = o.way * t * FULL / 4.5 + (i - 1) * FULL / o.n
                Kit.At(p, cos(angle) * o.r, sin(angle) * o.r)
                Kit.Size(p, o.s * (1.55 + 0.35 * sin(t * 3 + i * 1.7)))
                Kit.Turn(p, -o.way * t * 1.6)
            end
        end,
    },
    {
        id = "pulse",
        label = "Spreading rings",
        count = { 1, 3, 2 },
        plain = true,
        still = 1.1,
        make = function(o, p, i)
            Kit.Dress(p, WAVE)
            spread(o, p, i, o.n)
            Kit.At(p, 0, 0)
        end,
        step = function(o, t)
            for i = 1, o.used do
                local p = o.pieces[i]
                local at = (t / 2.4 + (i - 1) / o.n) % 1
                local far = o.way > 0 and at or 1 - at
                Kit.Size(p, o.r * (0.35 + 1.15 * far) / Around.WAVE)
                Kit.Alpha(p, min(1, at * 5) * min(1, (1 - at) * 1.7))
            end
        end,
    },
    {
        id = "embers",
        label = "Embers",
        count = { 6, 24, 14 },
        still = 2,
        make = function(o, p, i)
            Kit.Dress(p, EMBER)
            Kit.Tint(p, Kit.Color(o.ramp, Kit.Chance(i, 3)))
        end,
        step = function(o, t)
            for i = 1, o.used do
                local p = o.pieces[i]
                local rate = 0.75 + 0.5 * Kit.Chance(i, 1)
                local at = (t * rate / 2.2 + Kit.Chance(i, 2)) % 1
                local up = o.way > 0 and at or 1 - at
                local side = (2 * Kit.Chance(i, 4) - 1) * (1 - 0.45 * up) + 0.14 * sin(t * 2 + i * 2.3)
                Kit.At(p, side * o.r, (1.9 * up - 0.6) * o.r)
                Kit.Size(p, o.s * (0.85 + 0.6 * Kit.Chance(i, 5)) * (1.15 - 0.65 * at))
                Kit.Alpha(p, min(1, at * 7) * min(1, (1 - at) * 2.2))
            end
        end,
    },
    {
        id = "swirl",
        label = "Arcane swirl",
        plain = true,
        still = 0,
        total = function()
            return 2
        end,
        make = function(o, p, i)
            local file = o.way > 0 and "swirl" or "swirl-back"
            Kit.Dress(p, { body = file, light = file, lightAlpha = 0.5 })
            Kit.Size(p, o.r * (i == 1 and 2.5 or 1.5))
            Kit.Tint(p, Kit.Color(o.ramp, i - 1))
            Kit.Alpha(p, 1)
            Kit.At(p, 0, 0)
        end,
        step = function(o, t)
            Kit.Turn(o.pieces[1], o.way * t * FULL / 3.2)
            Kit.Turn(o.pieces[2], o.way * (t * FULL / 2.2 + 1))
        end,
    },
    {
        id = "sonar",
        label = "Sonar",
        count = { 0, 6, 3 },
        still = 0.42,
        total = function(count)
            return count + 1
        end,
        make = function(o, p, i)
            if i == 1 then
                local file = o.way > 0 and "sweep" or "sweep-back"
                Kit.Dress(p, { body = file, light = file, lightAlpha = 0.5 })
                Kit.Size(p, 2.4 * o.r)
                Kit.Tint(p, Kit.Color(o.ramp, 0))
                Kit.Alpha(p, 1)
                Kit.At(p, 0, 0)
                return
            end
            Kit.Dress(p, POINT)
            Kit.Tint(p, Kit.Color(o.ramp, 1))
        end,
        step = function(o, t)
            local front = t * FULL / 2.6
            Kit.Turn(o.pieces[1], o.way * front)
            for i = 2, o.used do
                local p = o.pieces[i]
                local at = (i - 2) * FULL / max(1, o.n) + 1.7 * Kit.Chance(i, 6)
                local r = o.r * (0.55 + 0.45 * Kit.Chance(i, 7))
                local seen = exp(-0.75 * ((front - at) % FULL)) -- lit as the front passes, then dim again
                Kit.At(p, cos(at) * r, o.way * sin(at) * r)
                Kit.Size(p, o.s * (0.8 + 0.5 * seen))
                Kit.Alpha(p, 0.12 + 0.88 * seen)
            end
        end,
    },
    {
        id = "marks",
        label = "Pointing marks",
        count = { 2, 6, 4 },
        still = 0.9,
        make = function(o, p, i)
            Kit.Dress(p, MARK)
            Kit.Size(p, o.s * 1.7)
            spread(o, p, i, o.n)
            Kit.Alpha(p, 1)
        end,
        step = function(o, t)
            local r = o.r * (1 + 0.24 * sin(t * FULL / 1.3))
            for i = 1, o.used do
                local angle = pi / 4 + o.way * t * FULL / 9 + (i - 1) * FULL / o.n
                Kit.At(o.pieces[i], cos(angle) * r, sin(angle) * r)
                Kit.Turn(o.pieces[i], angle)
            end
        end,
    },
}

--- The look with that id, else the first.
function Around.Find(id)
    for _, look in ipairs(Around.LOOKS) do
        if look.id == id then
            return look
        end
    end
    return Around.LOOKS[1]
end

function Around.New(root)
    local frame = CreateFrame("Frame", nil, root)
    frame:SetSize(1, 1)
    frame:EnableMouse(false)
    frame:Hide()
    return { root = root, frame = frame, pieces = {}, used = 0, t = 0, opacity = 1, level = 0 }
end

function Around.Set(o, set)
    local look = Around.Find(set.look)
    o.ramp = Kit.Fill(o.ramp, Kit.Stops(set.color))
    o.r, o.s = set.distance, set.size
    o.way = set.reverse and -1 or 1
    o.speed = min(Around.FASTEST, set.speed)
    o.moves = set.moves ~= false
    o.opacity = set.opacity or 1
    o.n = look.count and max(look.count[1], min(look.count[2], set.count or look.count[3])) or 0
    o.used = look.total and look.total(o.n) or o.n
    if o.look ~= look then
        o.look, o.t = look, look.still
    end
    for i = 1, o.used do
        local p = o.pieces[i] or Kit.New(o.frame)
        o.pieces[i] = p
        look.make(o, p, i)
        Kit.Show(p, true)
    end
    for i = o.used + 1, #o.pieces do
        Kit.Show(o.pieces[i], false)
    end
    look.step(o, o.moves and o.t or look.still)
    Around.Fade(o, o.level)
end

function Around.Fade(o, level)
    o.level = level
    o.frame:SetAlpha(level * o.opacity)
    o.frame:SetShown(level > 0)
end

function Around.Step(o, dt, x, y)
    if o.x ~= x or o.y ~= y then
        o.x, o.y = x, y
        o.frame:SetPoint("CENTER", o.root, "BOTTOMLEFT", x, y)
    end
    if o.moves then
        o.t = o.t + dt * o.speed
        o.look.step(o, o.t)
    end
end
