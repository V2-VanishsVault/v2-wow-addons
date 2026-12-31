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
--   space   true when it circles in space: it goes round the middle of the drawn pointer, not round its tip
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
local exp, sqrt, abs, floor = math.exp, math.sqrt, math.abs, math.floor
local FULL = 2 * pi
local TAIL = 13 -- pieces of a spark: its head and its tail
local GHOSTS = 6 -- pieces of an orb on a crossing orbit: the orb and its tail
local BEADS = 8 -- the same for each of the orbs

Around.FASTEST = 2
-- From the tip of the pointer to the middle of its picture, about: what circles in space goes round that.
Around.MIDDLE = { x = 5, y = -6 }
-- The crest of wave.png, as in SHAPES in scripts/cursor-textures.ts.
Around.WAVE = 0.42

local BEAD = { body = "orb", light = "gleam", lightBy = 2.1, lightAlpha = 0.95, lift = 0.55 }
local POINT = { body = "dot", under = "shade", underBy = 1.5, light = "glow", lightBy = 1.7 }
local RUNE = { body = "runes", light = "runes-light", twin = true, lightAlpha = 0.9 }
local WAVE = { body = "wave", light = "wave", lightAlpha = 0.6 }
local TAILS = { body = "dot", light = "glow", lightBy = 1.5, lightAlpha = 0.35 }
local EMBER =
    { body = "ember", under = "shade", underBy = 1.3, light = "glow", lightBy = 1.4, lightAlpha = 0.9, lift = 0.6 }
local MARK = { body = "mark", light = "mark", lightAlpha = 0.4 }
local FACET = { body = "facet", light = "glint", lift = 0.7 }

local function spread(o, p, i, n)
    Kit.Tint(p, Kit.Color(o.ramp, n > 1 and (i - 1) / (n - 1) or 0))
end

-- Where a piece on a circle in space is seen, for a circle one unit wide from its middle. tilt: how far the circle is
-- opened to the eye, 0 (seen from its edge) to 1 (from above). lean: how far it is turned on the screen.
-- Answers x, y, how near it is (0 to 1), and how much larger it looks for being nearer. The lower half is in front.
local EYE = 0.3 -- how strong the perspective is
local function inSpace(angle, tilt, lean)
    local u, v = cos(angle), sin(angle)
    local grows = 1 / (1 + EYE * v * sqrt(1 - tilt * tilt))
    local x, y = u * grows, v * tilt * grows
    local c, s = cos(lean), sin(lean)
    return x * c - y * s, x * s + y * c, 0.5 - 0.5 * v, grows
end

-- An orb and its tail on their circle: back = how many pieces behind the orb, of so many.
local function onTail(o, p, back, pieces, size, angle, tilt, lean, wide)
    local x, y, near, grows = inSpace(angle, tilt, lean)
    local rest = 1 - back / pieces
    if back == 0 then
        o.orbNear = near
    end
    Kit.Depth(p, min(near, o.orbNear - 0.1 * min(1, back))) -- never over its own orb
    Kit.At(p, x * wide, y * wide)
    Kit.Size(p, size * grows * (back == 0 and 1 or 0.86 * rest))
    Kit.Alpha(p, (back == 0 and 1 or 0.75 * rest) * (0.45 + 0.55 * near))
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
                local arm, back = floor((i - 1) / TAIL), (i - 1) % TAIL
                local angle = o.way * (t * FULL / 1.7 + arm * FULL / o.n - back * (1 - 0.018 * back) * gap)
                Kit.At(o.pieces[i], cos(angle) * o.r, sin(angle) * o.r)
            end
        end,
    },
    {
        id = "orbs",
        label = "Orbs",
        count = { 1, 6, 3 },
        space = true,
        still = 0.62,
        total = function(count)
            return count * BEADS
        end,
        make = function(o, p, i)
            Kit.Dress(p, (i - 1) % BEADS == 0 and BEAD or TAILS)
            spread(o, p, 1 + floor((i - 1) / BEADS), o.n)
        end,
        -- One after the other on one circle, which itself turns over slowly, as a spinning coin does.
        step = function(o, t)
            local lean = o.way * (0.45 + t * FULL / 16)
            local tilt = 0.46 + 0.14 * sin(t * 0.9)
            local gap = min(0.26, 0.4 * o.s / o.r)
            for i = 1, o.used do
                local orb, back = floor((i - 1) / BEADS), (i - 1) % BEADS
                local angle = o.way * (t * FULL / 2.6 - back * (1 - 0.06 * back) * gap) + orb * FULL / o.n
                onTail(o, o.pieces[i], back, BEADS, o.s * 1.3, angle, tilt, lean, o.r)
            end
        end,
    },
    {
        id = "atom",
        label = "Crossing orbits",
        space = true,
        still = 1.62,
        total = function()
            return 2 * GHOSTS
        end,
        make = function(o, p, i)
            Kit.Dress(p, (i - 1) % GHOSTS == 0 and BEAD or POINT)
            Kit.Tint(p, Kit.Color(o.ramp, i <= GHOSTS and 0 or 1))
        end,
        step = function(o, t)
            for i = 1, o.used do
                local second, back = i > GHOSTS, (i - 1) % GHOSTS
                local angle = o.way * (t * FULL / 1.9 - back * (1 - 0.05 * back) * 0.16)
                if second then -- the same circle in a mirror, a quarter turn apart: so the two never meet
                    angle = pi / 2 - angle
                end
                local lean = second and -0.62 or 0.62
                onTail(o, o.pieces[i], back, GHOSTS, o.s * 1.2, angle, 0.36, lean, 1.1 * o.r)
            end
        end,
    },
    {
        id = "runes",
        label = "Runes",
        count = { 3, 8, 5 },
        space = true,
        still = 0.5,
        make = function(o, p, i)
            local cell = (i - 1) % 8
            local column, row = cell % 4, floor(cell / 4)
            Kit.Dress(p, RUNE)
            Kit.Cut(p, column / 4, (column + 1) / 4, row / 2, (row + 1) / 2)
            spread(o, p, i, o.n)
        end,
        -- They stand upright round the pointer, as stones in a circle, seen a little from above. Each turns away as it
        -- goes round the side, but never so far that it cannot be read.
        step = function(o, t)
            local tilt = 0.42
            local stands = sqrt(1 - tilt * tilt)
            local lean = 0.2 * sin(t * 0.8)
            local c, s = cos(lean), sin(lean)
            for i = 1, o.used do
                local p = o.pieces[i]
                local angle = o.way * t * FULL / 7 - (i - 1) * FULL / o.n - pi / 2
                local x, y, near, grows = inSpace(angle, tilt, lean)
                local half = o.s * 0.92 * grows
                local turned = 1.2 * cos(angle)
                local ax, ay = half * cos(turned), half * sin(turned) * tilt
                local up = half * stands
                local bob = 0.09 * sin(t * 1.7 + i * 2.1)
                Kit.Depth(p, near)
                Kit.Slant(
                    p,
                    (x - s * bob) * o.r,
                    (y + c * bob) * o.r,
                    ax * c - ay * s,
                    ax * s + ay * c,
                    -up * s,
                    up * c
                )
                Kit.Alpha(p, 0.35 + 0.65 * near)
            end
        end,
    },
    {
        id = "stars",
        label = "Turning stars",
        count = { 2, 8, 4 },
        space = true,
        still = 2.25,
        make = function(o, p, i)
            Kit.Dress(p, FACET)
            spread(o, p, i, o.n)
        end,
        -- Each on a circle of its own, all as fast, so they stay spread out. They tumble, and glint when they
        -- face the eye: 0.7 times a second.
        step = function(o, t)
            for i = 1, o.used do
                local p = o.pieces[i]
                local tilt = 0.48 + 0.28 * Kit.Chance(i, 11)
                local lean = (i % 2 - 0.5) * 0.4 * FULL / o.n + o.way * t * 0.15
                local angle = o.way * t * FULL / 3.8 + (i - 1) * FULL / o.n
                local far = o.r * (1.04 - 0.24 * Kit.Chance(i, 13))
                local x, y, near, grows = inSpace(angle, tilt, lean)
                local half = o.s * 0.95 * grows
                local spin, nod = t * 2.2 + i * 1.3, 0.55 * sin(t * 1.3 + i * 2)
                local ax, ay = half * cos(spin), half * sin(spin) * sin(nod)
                if ax < 0 then -- its back looks the same
                    ax, ay = -ax, -ay
                end
                local faces = abs(cos(spin)) * cos(nod)
                local glint = faces * faces * faces
                glint = glint * glint
                Kit.Depth(p, near)
                Kit.Slant(p, x * far, y * far, max(ax, half * 0.2), ay, 0, half * cos(nod))
                Kit.Alpha(p, 0.45 + 0.55 * near)
                Kit.Light(p, half * (2.2 + 2 * glint), (0.35 + 0.65 * near) * (0.3 + 0.7 * glint))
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
    o.middleX, o.middleY = look.space and Around.MIDDLE.x or 0, look.space and Around.MIDDLE.y or 0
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
    x, y = x + o.middleX, y + o.middleY
    if o.x ~= x or o.y ~= y then
        o.x, o.y = x, y
        o.frame:SetPoint("CENTER", o.root, "BOTTOMLEFT", x, y)
    end
    if o.moves then
        o.t = o.t + dt * o.speed
        o.look.step(o, o.t)
    end
end
