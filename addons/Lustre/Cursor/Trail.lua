-- The trail the pointer leaves (docs/plan/cursor.md, ADR-0155).
--
--   local o = Trail.New(root)         o.frame is where all of it hangs
--   Trail.Set(o, set)                 set = { look, length, width, stay, density, color, opacity }
--   Trail.Step(o, seconds, x, y)      every frame; x and y from the lower left corner of root. True while it shows
--   Trail.Break(o)                    the next step does not join what was before
--   Trail.Clear(o)                    gone at once
--
-- The way is kept as marks, at even distances on a curve through the places the pointer was seen at. So a fast hand
-- leaves no gaps and no corners. A mark is gone after `stay` seconds, or once the pointer is `length` away from it.
-- There are SLOTS marks at most, each with its own textures: a strip from the mark before to this one, or a piece.
--
-- A new look is one entry in LOOKS. Its id is saved in the player's settings: keep it once shipped.
local _, ns = ...
if not ns.me then
    return
end

local Kit = ns.CursorKit
local Trail = {}
ns.CursorTrail = Trail

local sin, cos, acos, pi = math.sin, math.cos, math.acos, math.pi
local max, min, floor, sqrt, atan2 = math.max, math.min, math.floor, math.sqrt, math.atan2
local SLOTS = 48
Trail.SLOTS = SLOTS

local DUST = { body = "star", light = "glow", lightBy = 1.3, lightAlpha = 0.7, lift = 0.5 }
local SPARK = { body = "streak", light = "streak", lightAlpha = 0.5, lift = 0.4 }
local SMOKE = { body = "puff" }
local WAVE = { body = "wave", light = "wave", lightAlpha = 0.5 }
local HEAD = { body = "dot", under = "shade", underBy = 1.5, light = "glow", lightBy = 2.4, lift = 0.6 }

-- A strip look: under, body, light = { file, how wide beside the setting, alpha }; under is black. taper: how wide the
-- end is beside the start. Without a head the strip gets narrow at the pointer. flow: how many times a second the
-- colors run through. head: size of a piece at the pointer.
-- A piece look: gap = units between two marks at density 1; draw(o, piece, i, age, life), life from 0 to 1.
Trail.LOOKS = {
    {
        id = "light",
        label = "Light",
        strip = {
            under = { "beam", 2.4, 0.6 },
            body = { "beam", 1.7, 1 },
            light = { "beam", 0.8, 0.9 },
            taper = 0.35,
        },
    },
    {
        id = "ribbon",
        label = "Ribbon",
        strip = { body = { "ribbon", 1.6, 1 }, light = { "ribbon", 1.6, 0.25 }, taper = 0.8 },
    },
    {
        id = "comet",
        label = "Comet",
        strip = {
            under = { "beam", 2.4, 0.6 },
            body = { "beam", 1.7, 1 },
            light = { "beam", 0.9, 1 },
            taper = 0,
            head = 1.9,
        },
    },
    {
        id = "colors",
        label = "Running colors",
        strip = { body = { "ribbon", 1.6, 1 }, light = { "ribbon", 1.6, 0.35 }, taper = 0.5, flow = 0.45 },
    },
    {
        id = "sparks",
        label = "Falling sparks",
        gap = 13,
        art = SPARK,
        draw = function(o, p, i, age, life)
            local out = 26 * (2 * Kit.Chance(i, 1) - 1)
            local up = 34 * Kit.Chance(i, 2)
            Kit.At(p, o.px[p.slot] + out * age, o.py[p.slot] + up * age - 85 * age * age)
            Kit.Turn(p, atan2(up - 170 * age, out)) -- it points where it flies
            Kit.Size(p, o.width * (1.5 + 0.9 * Kit.Chance(i, 3)) * (1 - 0.45 * life))
            Kit.Alpha(p, min(1, (1 - life) * 2))
        end,
    },
    {
        id = "dust",
        label = "Stardust",
        gap = 15,
        art = DUST,
        draw = function(o, p, i, age, life)
            local angle, far = 2 * pi * Kit.Chance(i, 1), o.width * 1.1 * Kit.Chance(i, 2) * (0.4 + life)
            Kit.At(p, o.px[p.slot] + cos(angle) * far, o.py[p.slot] + sin(angle) * far)
            -- It glitters in its size, and slowly: a trail of blinking stars would flicker.
            Kit.Size(p, o.width * (0.9 + 1.1 * Kit.Chance(i, 3)) * (0.85 + 0.25 * sin(age * 6 + i)) * (1 - 0.5 * life))
            Kit.Turn(p, i + age * (Kit.Chance(i, 4) - 0.5) * 3)
            Kit.Alpha(p, min(1, (1 - life) * 1.8))
        end,
    },
    {
        id = "smoke",
        label = "Smoke",
        gap = 11,
        pale = 0.55, -- in the full color it looks like mud
        art = SMOKE,
        draw = function(o, p, i, age, life)
            Kit.At(p, o.px[p.slot] + 10 * age * (2 * Kit.Chance(i, 1) - 1), o.py[p.slot] + 26 * age)
            Kit.Size(p, o.width * (2 + 0.9 * Kit.Chance(i, 2)) * (0.8 + 1.1 * life))
            Kit.Turn(p, i * 2.4 + age * (Kit.Chance(i, 3) - 0.5) * 1.6)
            Kit.Alpha(p, 0.7 * min(1, (1 - life) * 1.25))
        end,
    },
    {
        id = "ripples",
        label = "Ripples",
        gap = 40,
        art = WAVE,
        draw = function(o, p, _, _, life)
            Kit.At(p, o.px[p.slot], o.py[p.slot])
            Kit.Size(p, o.width * (1.2 + 4 * life))
            Kit.Alpha(p, 0.9 * (1 - life))
        end,
    },
}

--- The look with that id, else the first.
function Trail.Find(id)
    for _, look in ipairs(Trail.LOOKS) do
        if look.id == id then
            return look
        end
    end
    return Trail.LOOKS[1]
end

function Trail.New(root)
    local frame = CreateFrame("Frame", nil, root)
    frame:SetAllPoints(root)
    frame:EnableMouse(false)
    local o = { root = root, frame = frame, strips = {}, pieces = {}, first = 1, last = 0, t = 0, far = 0, opacity = 1 }
    -- Marks go round: mark i is at slot (i - 1) % SLOTS + 1. Place, birth, how far along the way, and the direction
    -- across it.
    o.px, o.py, o.born, o.at, o.nx, o.ny = {}, {}, {}, {}, {}, {}
    o.pinch = {} -- how much of its width a strip has there: less in a tight turn, as it would fold over itself
    return o
end

-- ---------------------------------------------------------------------------------------------
-- Strips
-- ---------------------------------------------------------------------------------------------

local LAYERS = { "under", "body", "light" }
local LEVEL = { under = "BACKGROUND", body = "ARTWORK", light = "OVERLAY" }

-- The strip that ends at a mark. The one at SLOTS + 1 goes from the last mark to the pointer.
local function dressStrip(o, slot)
    local strip = o.strips[slot] or {}
    o.strips[slot] = strip
    for _, name in ipairs(LAYERS) do
        local art = o.look.strip[name]
        local texture = strip[name]
        if art and not texture then
            texture = Kit.Texture(o.frame, LEVEL[name], 0, name == "light" and "ADD" or "BLEND")
            texture:SetSize(1, 1)
            strip[name] = texture
        end
        if texture then
            texture:SetTexture(art and Kit.File(art[1]) or nil)
            texture:Hide()
        end
    end
    strip.shown = false
end

local function showStrip(o, strip, on)
    if strip.shown == on then
        return
    end
    strip.shown = on
    local art = o.look.strip
    for i = 1, 3 do
        local texture = strip[LAYERS[i]]
        if texture then
            texture:SetShown(on and art[LAYERS[i]] ~= nil)
        end
    end
end

-- From a to b: places, the direction across at both, and half the width at both. The texture is one unit large at the
-- middle, and its corners are moved out to where they belong, so two strips share their corners and leave no gap.
local function layStrip(o, strip, ax, ay, anx, any, aw, bx, by, bnx, bny, bw)
    local mx, my = (ax + bx) / 2, (ay + by) / 2
    local dx, dy = bx - mx, by - my
    local art = o.look.strip
    for i = 1, 3 do
        local part = art[LAYERS[i]]
        if part then
            local texture, wide = strip[LAYERS[i]], part[2]
            local a, b = aw * wide, bw * wide
            texture:SetPoint("CENTER", o.frame, "BOTTOMLEFT", mx, my)
            -- upper left, lower left, upper right, lower right; each counts from the unit's own corner
            texture:SetVertexOffset(1, -dx + anx * a + 0.5, -dy + any * a - 0.5)
            texture:SetVertexOffset(2, -dx - anx * a + 0.5, -dy - any * a + 0.5)
            texture:SetVertexOffset(3, dx + bnx * b - 0.5, dy + bny * b - 0.5)
            texture:SetVertexOffset(4, dx - bnx * b - 0.5, dy - bny * b + 0.5)
        end
    end
end

local function colorStrip(o, strip, spot, alpha)
    local art = o.look.strip
    if art.flow then
        spot = (spot * 1.5 - o.t * art.flow) % 2
        spot = spot > 1 and 2 - spot or spot -- there and back, so the ends meet
    end
    local r, g, b = Kit.Color(o.ramp, spot)
    if art.under then
        strip.under:SetVertexColor(0, 0, 0, alpha * art.under[3])
    end
    strip.body:SetVertexColor(r, g, b, alpha * art.body[3])
    if art.light then
        strip.light:SetVertexColor(r + (1 - r) * 0.45, g + (1 - g) * 0.45, b + (1 - b) * 0.45, alpha * art.light[3])
    end
end

-- ---------------------------------------------------------------------------------------------
-- The marks
-- ---------------------------------------------------------------------------------------------

function Trail.Set(o, set)
    local look = Trail.Find(set.look)
    local stops = Kit.Stops(set.color)
    if look.strip and look.strip.flow and #stops == 1 then
        stops = Kit.Shades(stops[1]) -- one color has nothing to run through
    end
    o.ramp = Kit.Fill(o.ramp, stops)
    o.length, o.width, o.stay = set.length, set.width, max(0.05, set.stay)
    o.gap = max(o.length / (SLOTS - 2), look.gap and look.gap / max(0.1, set.density) or 5)
    o.opacity = set.opacity or 1
    o.frame:SetAlpha(o.opacity)
    if o.look ~= look then
        Trail.Clear(o)
        o.look = look
        for i = 1, SLOTS + 1 do
            if look.strip then
                dressStrip(o, i)
            elseif i <= SLOTS then
                local p = o.pieces[i] or Kit.New(o.frame, "BOTTOMLEFT")
                o.pieces[i], p.slot = p, i
                Kit.Dress(p, look.art)
            end
        end
        if look.strip and look.strip.head then
            o.head = o.head or Kit.New(o.frame, "BOTTOMLEFT")
            Kit.Dress(o.head, HEAD)
        end
    end
end

function Trail.Break(o)
    o.x = nil
end

function Trail.Clear(o)
    o.x = nil
    if o.last < o.first then
        return -- nothing shows
    end
    o.first, o.last = 1, 0
    for _, strip in pairs(o.strips) do
        if o.look and o.look.strip then
            showStrip(o, strip, false)
        end
    end
    for _, p in ipairs(o.pieces) do
        Kit.Show(p, false)
    end
    if o.head then
        Kit.Show(o.head, false)
    end
end

local function hideSlot(o, slot)
    if o.look.strip then
        showStrip(o, o.strips[slot], false)
    else
        Kit.Show(o.pieces[slot], false)
    end
end

-- The width a strip can have where its way turns by that much from one mark to the next. The marks before and after get
-- narrower step by step.
local function pinch(o, turn)
    local fits = max(0.3, min(1, 1.4 * o.gap / (max(0.01, turn) * o.width)))
    for back = 1, 3 do
        local i = o.last - back
        if i >= o.first then
            local slot = (i - 1) % SLOTS + 1
            o.pinch[slot] = min(o.pinch[slot], fits + 0.2 * back)
        end
    end
    return min(fits, o.lpinch + 0.2)
end

-- A mark at a place. dx, dy = which way the pointer goes there. joined: a strip leads to it from the mark before.
local function mark(o, x, y, dx, dy, born, at, joined)
    o.last = o.last + 1
    if o.last - o.first >= SLOTS then
        hideSlot(o, (o.first - 1) % SLOTS + 1)
        o.first = o.first + 1
    end
    local slot = (o.last - 1) % SLOTS + 1
    local nx, ny = -dy, dx
    o.lpinch = joined and pinch(o, acos(max(-1, min(1, dx * o.ldx + dy * o.ldy)))) or 1
    o.pinch[slot], o.ldx, o.ldy = o.lpinch, dx, dy
    -- Where the pointer turns back, the way across keeps its side: else the strip would twist there.
    if joined and nx * o.lnx + ny * o.lny < 0 then
        nx, ny = -nx, -ny
    end
    o.lnx, o.lny = nx, ny
    o.px[slot], o.py[slot], o.nx[slot], o.ny[slot] = x, y, nx, ny
    o.born[slot], o.at[slot] = born, at
    if o.look.strip then
        o.strips[slot].joined = joined
    else
        local r, g, b = Kit.Color(o.ramp, o.look.art == WAVE and at / 400 % 1 or Kit.Chance(o.last, 5))
        local pale = o.look.pale or 0
        Kit.Tint(o.pieces[slot], r + (1 - r) * pale, g + (1 - g) * pale, b + (1 - b) * pale)
        Kit.Turn(o.pieces[slot], 0)
    end
end

-- The pointer went from where it was to x, y. The curve leaves the old place the way it came in there, and arrives
-- straight.
local function go(o, dt, x, y)
    local ax, ay = o.x, o.y
    local lx, ly = x - ax, y - ay
    local long = sqrt(lx * lx + ly * ly)
    local ux, uy = lx / long, ly / long
    local sx, sy = o.dx or ux, o.dy or uy
    if sx * ux + sy * uy < -0.5 or dt > 0.1 then -- it turned sharply, or the game stood still
        sx, sy = ux, uy
    end
    sx, sy = sx * long, sy * long
    local first = 0
    if o.last < o.first or o.apart then -- nothing is left of it, or Break
        mark(o, ax, ay, ux, uy, o.t - dt, o.far, false)
        o.since, o.apart = 0, false
    end
    local count = floor((o.since + long) / o.gap)
    if count > SLOTS then
        first = count - SLOTS
    end
    for k = first + 1, count do
        local way = k * o.gap - o.since
        local s = max(0, min(1, way / long))
        local s2, s3 = s * s, s * s * s
        local h1, h2, h3 = s3 - 2 * s2 + s, 3 * s2 - 2 * s3, s3 - s2
        local px = ax + h1 * sx + h2 * lx + h3 * lx
        local py = ay + h1 * sy + h2 * ly + h3 * ly
        local d1, d2, d3 = 3 * s2 - 4 * s + 1, 6 * s - 6 * s2, 3 * s2 - 2 * s
        local tx = d1 * sx + (d2 + d3) * lx
        local ty = d1 * sy + (d2 + d3) * ly
        local tall = sqrt(tx * tx + ty * ty)
        if tall < 0.001 then
            tx, ty, tall = ux, uy, 1
        end
        mark(o, px, py, tx / tall, ty / tall, o.t - dt * (1 - s), o.far + way, true)
    end
    o.since = o.since + long - count * o.gap
    o.far = o.far + long
    o.dx, o.dy, o.moved = ux, uy, o.t
end

-- How much of a mark is left, 1 to 0.
local function left(o, slot)
    return min(1 - (o.t - o.born[slot]) / o.stay, 1 - (o.far - o.at[slot]) / o.length)
end

-- How wide a strip is that far behind the pointer, beside its full width. It gets narrow slowly: the
-- game stretches a picture over two triangles, and in a steep wedge that shows.
local function nose(o, back)
    if o.look.strip.head then
        return 1
    end
    return min(1, 0.35 + 0.3 * back / o.width)
end

local function drawStrips(o)
    local art, taper = o.look.strip, o.look.strip.taper
    local half = o.width / 2
    -- The pointer itself counts as a mark made when it last moved.
    local head = o.last >= o.first and max(0, 1 - (o.t - (o.moved or o.t)) / o.stay) or 0
    for i = o.first, o.last do
        local slot = (i - 1) % SLOTS + 1
        local strip = o.strips[slot]
        if strip.joined and i > o.first then
            local before = (i - 2) % SLOTS + 1
            local a, b = max(0, left(o, before)), max(0, left(o, slot))
            local aw = half * o.pinch[before] * (taper + (1 - taper) * a) * nose(o, o.far - o.at[before])
            local bw = half * o.pinch[slot] * (taper + (1 - taper) * b) * nose(o, o.far - o.at[slot])
            layStrip(
                o,
                strip,
                o.px[before],
                o.py[before],
                o.nx[before],
                o.ny[before],
                aw,
                o.px[slot],
                o.py[slot],
                o.nx[slot],
                o.ny[slot],
                bw
            )
            colorStrip(o, strip, (o.far - o.at[slot]) / o.length, min(1, (a + b) * 0.9))
            showStrip(o, strip, true)
        else
            showStrip(o, strip, false)
        end
    end
    local tip = o.strips[SLOTS + 1]
    local slot = (o.last - 1) % SLOTS + 1
    if head > 0 and o.x and not o.apart then
        local nx, ny = -o.dy, o.dx
        if nx * o.nx[slot] + ny * o.ny[slot] < 0 then
            nx, ny = -nx, -ny
        end
        local a = max(0, left(o, slot))
        local aw = half * o.pinch[slot] * (taper + (1 - taper) * a) * nose(o, o.far - o.at[slot])
        local bw = half * min(1, o.pinch[slot] + 0.2) * (taper + (1 - taper) * head) * nose(o, 0)
        layStrip(o, tip, o.px[slot], o.py[slot], o.nx[slot], o.ny[slot], aw, o.x, o.y, nx, ny, bw)
        colorStrip(o, tip, 0, min(1, (a + head) * 0.9))
    end
    showStrip(o, tip, head > 0 and o.x ~= nil and not o.apart)
    if art.head then
        local on = head > 0 and o.x ~= nil
        if on then
            Kit.At(o.head, o.x, o.y)
            Kit.Size(o.head, o.width * art.head)
            Kit.Tint(o.head, Kit.Color(o.ramp, 0))
            Kit.Alpha(o.head, min(1, head * 1.6))
        end
        Kit.Show(o.head, on)
    end
end

function Trail.Step(o, dt, x, y)
    o.t = o.t + dt
    if not o.x then
        o.x, o.y, o.dx, o.dy, o.apart = x, y, nil, nil, true
    elseif (x - o.x) ^ 2 + (y - o.y) ^ 2 > 0.25 then
        go(o, dt, x, y)
        o.x, o.y = x, y
    end
    while o.first <= o.last and left(o, (o.first - 1) % SLOTS + 1) <= 0 do
        hideSlot(o, (o.first - 1) % SLOTS + 1)
        o.first = o.first + 1
    end
    if o.first > o.last then
        if o.look.strip then
            showStrip(o, o.strips[SLOTS + 1], false)
        end
        if o.head then
            Kit.Show(o.head, false)
        end
        return false
    end
    if o.look.strip then
        drawStrips(o)
        return true
    end
    for i = o.first, o.last do
        local p = o.pieces[(i - 1) % SLOTS + 1]
        local life = 1 - left(o, p.slot)
        if life < 1 then
            o.look.draw(o, p, i, max(0, o.t - o.born[p.slot]), max(0, life))
        end
        Kit.Show(p, life < 1)
    end
    return true
end
