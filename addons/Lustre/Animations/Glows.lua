-- Our glow styles for DaylightUI (me.AddGlowStyle, API 1.9). `draw` runs every frame for every glow
-- on screen, so it makes no tables and no functions. `at` goes from 0 to 1 and starts over, so all
-- that moves repeats a whole number of times a turn; places are kept within 0 to 1. Sides and
-- places run clockwise from the top-left corner.
local _, ns = ...
if not ns.me then
    return
end

local TAU = 2 * math.pi

-- Two lights chasing each other, each in the other's color.
ns.me.AddGlowStyle("orbit", {
    label = "Orbit",
    lap = 3,
    draw = function(g, at, lo, hi, size)
        local across = (at + 0.5) % 1
        g:Trail(at, 0.24, 0.85, lo, hi)
        g:Light(at, size, hi, 1)
        g:Trail(across, 0.24, 0.85, hi, lo)
        g:Light(across, size, lo, 1)
    end,
})

-- A tube that is always lit, with a bright charge running through it.
ns.me.AddGlowStyle("neon", {
    label = "Neon trace",
    lap = 2.4,
    draw = function(g, at, lo, hi, size)
        local hum = 0.42 + 0.06 * math.sin(3 * TAU * at)
        -- The colors swap at each corner, so they meet all the way round.
        g:Edge(1, 0, 1, hum, hum, lo, hi)
        g:Edge(2, 0, 1, hum, hum, hi, lo)
        g:Edge(3, 0, 1, hum, hum, lo, hi)
        g:Edge(4, 0, 1, hum, hum, hi, lo)
        g:Trail(at, 0.14, 1, lo, hi)
        g:Light(at, size * 0.7, hi, 0.9)
    end,
})

-- One smooth bump, 1 at `middle` and 0 from `reach` away.
local function bump(at, middle, reach)
    local d = (at - middle) / reach
    if d <= -1 or d >= 1 then
        return 0
    end
    local k = 1 - d * d
    return k * k
end

-- Two beats close together, then a rest, the whole edge at once.
ns.me.AddGlowStyle("heartbeat", {
    label = "Heartbeat",
    lap = 1.6,
    draw = function(g, at, lo, hi, size)
        local beat = bump(at, 0.16, 0.13) + 0.65 * bump(at, 0.42, 0.15)
        local edge = 0.18 + 0.72 * beat
        for side = 1, 4 do
            g:Edge(side, 0, 1, edge, edge, lo, lo)
        end
        if beat > 0 then
            -- The corners as shares of the way round: the top edge, then half way, then the bottom.
            local around = 2 * (g.width + g.height)
            local top = around > 0 and g.width / around or 0.25
            local swell = size * (0.7 + 0.5 * beat)
            g:Light(0, swell, hi, 0.8 * beat)
            g:Light(top, swell, hi, 0.8 * beat)
            g:Light(0.5, swell, hi, 0.8 * beat)
            g:Light(0.5 + top, swell, hi, 0.8 * beat)
        end
    end,
})

-- How bright the aurora is at a corner: a slow wave going one way round and a quicker one going
-- the other. Between 0.05 and 0.85, so it never goes out.
local function curtain(at, corner)
    return 0.45 + 0.25 * math.sin(TAU * (at + corner / 4)) + 0.15 * math.sin(TAU * (2 * at - corner / 4))
end

-- Curtains of both colors swelling along the edge, two wide faint lights passing each other.
ns.me.AddGlowStyle("aurora", {
    label = "Aurora",
    lap = 7,
    draw = function(g, at, lo, hi, size)
        local a, b, c, d = curtain(at, 0), curtain(at, 1), curtain(at, 2), curtain(at, 3)
        g:Edge(1, 0, 1, a, b, lo, hi)
        g:Edge(2, 0, 1, b, c, hi, lo)
        g:Edge(3, 0, 1, c, d, lo, hi)
        g:Edge(4, 0, 1, d, a, hi, lo)
        g:Light(at, size * 1.8, hi, 0.35)
        g:Light((1.5 - at) % 1, size * 1.8, lo, 0.35)
    end,
})

-- From here on: earlier glows of ours, laid out again with
-- DaylightUI's three helpers. The ones that need a picture away from the edge can't be.

-- The accent's color at a place on the edge: `lo` at the top-left corner, `hi` at the bottom-right
-- one, the colors between on the way there and back. Written into `out`, which the helpers read at
-- once, so one table can be used again and again.
local function shade(out, lo, hi, place)
    local t = 1 - math.abs(2 * place - 1)
    for i = 1, 3 do
        out[i] = lo[i] + (hi[i] - lo[i]) * t
    end
    return out
end

local shadeA, shadeB = { 0, 0, 0 }, { 0, 0, 0 }

-- How far round the end of the top edge is. A quarter until the frame has a size.
local function topShare(g)
    local around = 2 * (g.width + g.height)
    return around > 0 and g.width / around or 0.25
end

-- Dashes running round, all the same length on the long and the short sides. Every dash is a texture
-- that moves on every frame, so a big frame gets longer dashes instead of more of them. A turn moves
-- them on by one dash and its gap, which looks the same as where they started.
local DASH_STEP, MOST_DASHES = 10, 20
ns.me.AddGlowStyle("ants", {
    label = "Marching ants",
    lap = 0.8,
    draw = function(g, at, lo, hi)
        local width, height = g.width, g.height
        if width <= 0 or height <= 0 then
            return
        end
        local around = 2 * (width + height)
        local count = math.max(4, math.min(MOST_DASHES, math.floor(around / DASH_STEP + 0.5)))
        local step = around / count
        local dash, shift = 0.6 * step, at * step
        local start = 0
        -- An Edge can't turn a corner, so each side draws its own part of a dash that does.
        for side = 1, 4 do
            local length = side % 2 == 1 and width or height
            local first = math.floor((start - shift - dash) / step) + 1
            local last = math.ceil((start + length - shift) / step) - 1
            for k = first, last do
                local from = math.max(0, (k * step + shift - start) / length)
                local to = math.min(1, (k * step + shift + dash - start) / length)
                if to > from then
                    shade(shadeA, lo, hi, (start + from * length) / around)
                    shade(shadeB, lo, hi, (start + to * length) / around)
                    g:Edge(side, from, to, 0.95, 0.95, shadeA, shadeB)
                end
            end
            start = start + length
        end
    end,
})

-- How tight the corner brackets hold: they snap shut, stay, and let go a little. They never let go
-- all the way, as a style can't know when it was lit, and a glow that goes out says "over".
local function grip(at)
    if at < 0.12 then
        local left = 1 - at / 0.12
        return 1 - left * left * left
    elseif at < 0.8 then
        return 1
    end
    local t = (at - 0.8) / 0.2
    return 1 - t * t * (3 - 2 * t)
end

-- How long a bracket's arm is on a side. DaylightUI cuts a strip off where a rounded corner's curve
-- begins, which can be half the height of a nameplate away, and a style isn't told of it. So a long
-- side gets a longer arm, up to the frame's short side, and part of it always lies past the curve.
local function armLength(length, short)
    return math.max(0.4 * short, math.min(0.2 * length, short))
end

-- Brackets that slide into the corners, lock and breathe.
ns.me.AddGlowStyle("lock", {
    label = "Corner lock",
    lap = 3.2,
    draw = function(g, at, lo, hi, size)
        local width, height = g.width, g.height
        if width <= 0 or height <= 0 then
            return
        end
        local hold = grip(at)
        local breath = 0.5 - 0.5 * math.cos(3 * TAU * at)
        local alpha = (0.35 + 0.65 * hold) * (1 - 0.35 * breath)
        local short = math.min(width, height)
        local top = topShare(g)
        for side = 1, 4 do
            local length = side % 2 == 1 and width or height
            local arm = armLength(length, short)
            -- Two arms on one side never slide so far that they meet in its middle.
            local away = math.min(0.5 * arm, 0.5 * length - arm) * (1 - hold)
            local near, far = away / length, math.min(0.5, (away + arm) / length)
            -- Side n starts at corner n and ends at the next one.
            local corner = (side > 2 and 0.5 or 0) + (side % 2 == 0 and top or 0)
            local following = side == 4 and 1 or (side > 1 and 0.5 or 0) + (side % 2 == 1 and top or 0)
            shade(shadeA, lo, hi, corner)
            shade(shadeB, lo, hi, following)
            g:Edge(side, near, far, alpha, alpha, shadeA, shadeA)
            g:Edge(side, 1 - far, 1 - near, alpha, alpha, shadeB, shadeB)
            g:Light(corner, size, shadeA, 0.7 * hold * alpha)
        end
    end,
})

-- Three lights a third of the way apart, without tails, each with a small moon in another color that
-- swings from behind it to ahead of it.
ns.me.AddGlowStyle("satellites", {
    label = "Satellites",
    lap = 5,
    draw = function(g, at, lo, hi, size)
        local around = 2 * (g.width + g.height)
        local reach = around > 0 and math.min(0.1, 0.9 * size / around) or 0.05
        for i = 0, 2 do
            local place = (at + i / 3) % 1
            -- lo, the color half way, and hi; the moon takes the opposite end.
            local color = shade(shadeA, lo, hi, i / 4)
            local moon = i == 2 and lo or hi
            g:Light(place, size * 1.7, color, 0.35)
            g:Light(place, size * 0.9, color, 1)
            g:Light((place + reach * math.sin(TAU * (4 * at + i / 3))) % 1, size * 0.45, moon, 0.9)
        end
    end,
})

-- An uneven flicker between 0 and 1. At a lap of 4.2 seconds its quicker wave is 1.2 a second, far
-- from a strobe.
local function flicker(at, seed)
    return 0.5 + 0.3 * math.sin(3 * TAU * at + seed) + 0.2 * math.sin(5 * TAU * at + 1.7 * seed)
end

-- Embers along the bottom edge, their heat reaching up both sides and sparks climbing them.
ns.me.AddGlowStyle("cinders", {
    label = "Cinders",
    lap = 4.2,
    draw = function(g, at, lo, hi, size)
        local top = topShare(g)
        local side = 0.5 - top
        local right, left = 0.35 + 0.4 * flicker(at, 0), 0.35 + 0.4 * flicker(at, 4.4)
        local middle = 0.5 + 0.4 * flicker(at, 2.1)
        g:Edge(3, 0, 0.5, right, middle, lo, hi)
        g:Edge(3, 0.5, 1, middle, left, hi, lo)
        g:Edge(2, 0.2, 1, 0, right, hi, lo)
        g:Edge(4, 0, 0.8, left, 0, lo, hi)
        -- The bottom edge starts half way round and is as long as the top's share.
        for i = 0, 4 do
            local swell = math.sin(math.pi * ((2 * at + 0.4 * i) % 1))
            local color = i % 2 == 0 and hi or lo
            g:Light(0.5 + top * (0.1 + 0.2 * i), size * (0.7 + 0.5 * swell), color, 0.85 * swell * swell)
        end
        for i = 0, 3 do
            local t = (2 * at + 0.27 * i) % 1
            local place = i % 2 == 0 and 0.5 - side * t or 0.5 + top + side * t
            g:Light(place % 1, size * (0.7 - 0.35 * t), hi, math.min(1, 6 * t) * (1 - t))
        end
    end,
})

-- Where the firefly is: once round a turn, but it darts ahead, hesitates and doubles back.
local function wander(at)
    return (at + 0.13 * math.sin(2 * TAU * at) + 0.05 * math.sin(5 * TAU * at)) % 1
end

-- One light wandering round the edge, brighter and dimmer as it goes, smaller copies behind it.
local COPIES = 6
ns.me.AddGlowStyle("firefly", {
    label = "Firefly",
    lap = 9,
    draw = function(g, at, lo, hi, size)
        g:Light(wander(at), size * 2.4, lo, 0.4 * (0.7 + 0.3 * math.sin(4 * TAU * at)))
        for i = COPIES, 0, -1 do
            -- Each copy is where the light was a moment ago, and as bright as it was then.
            local when = at - 0.006 * i
            local near = 1 - i / (COPIES + 1)
            local spark = 0.7 + 0.3 * math.sin(4 * TAU * when)
            -- Resting, they lie on top of each other: faint copies keep that from turning white.
            local alpha = i == 0 and spark or 0.45 * spark * near
            g:Light(wander(when), size * (0.4 + 0.7 * near), shade(shadeA, lo, hi, 0.5 * near * near), alpha)
        end
    end,
})

-- A soft border that stands still. The same every frame, so DaylightUI has nothing to redraw.
ns.me.AddGlowStyle("border", {
    label = "Border glow",
    lap = 3,
    draw = function(g, _, lo, hi, size)
        local top = topShare(g)
        shade(shadeA, lo, hi, top)
        shade(shadeB, lo, hi, 0.5 + top)
        g:Edge(1, 0, 1, 0.6, 0.6, lo, shadeA)
        g:Edge(2, 0, 1, 0.6, 0.6, shadeA, hi)
        g:Edge(3, 0, 1, 0.6, 0.6, hi, shadeB)
        g:Edge(4, 0, 1, 0.6, 0.6, shadeB, lo)
        -- Wide faint lights close enough together to read as one haze round the edge.
        local around = 2 * (g.width + g.height)
        local count = math.max(8, math.min(28, math.ceil(2 * around / size)))
        local wide = math.max(0.9 * size, 1.8 * around / count)
        for i = 0, count - 1 do
            local place = i / count
            g:Light(place, wide, shade(shadeA, lo, hi, place), 0.3)
        end
    end,
})
