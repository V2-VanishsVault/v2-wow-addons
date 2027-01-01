-- The look "Photoreal" of DaylightUI's scenes: a lake, a forge, an alchemist's table, a workbench, a tailor's table and
-- a campfire made from photographs of our own, along the bottom of the screen. Scenes.lua says when: DaylightUI decides
-- it, as for its own art.
--
--   Art.Begin(frame, scene, ...)  ours comes up on DaylightUI's frame; false when a part of theirs is not as we know
--                             it, and then theirs simply shows
--   Art.Work(frame, on)       the hammer, the needle and so on: only while something is being made
--   Art.Strike(frame)         a fish, a finished item, a rested player: a splash, sparks, a flare
--   Art.End(frame, snap)      ours fades, and theirs is given back
--   Art.Drop(frame)           the same at once
--   Art.On(frame)             whether ours is on it
--   Art.Carry(frame, layer)   a layer hung on that keeps its level among ours
--   Art.Holder(frame)         the frame for more layers: it has our strength and our fade, and how far up the thing in
--                             the middle of the scene is above the water of DaylightUI's
--
-- DaylightUI's frame is made invisible (alpha 0), never hidden, and what must stay to be seen of it does not follow
-- that alpha: the count, the words at the campfire. Its own pieces go on as always. All of ours hangs on a
-- child of its frame, so it goes when that goes.
--
-- How it moves: a mesh is one picture cut into a net of small textures. Each frame its corners take their part of the
-- picture from a slightly other place, by a few slow and quick waves whose times never meet again. So a photograph of
-- water rolls and one of fire licks upward, and nothing is seen to repeat. What runs each frame makes no table,
-- function or string. A mesh moves about 30 times a second, the meshes of a scene by turns: more is not seen, and it is
-- the part that costs. All else moves each frame.
local _, ns = ...
if not ns.me then
    return
end

local API = ns.API
local Art = {}
ns.SceneArt = Art

local sin, cos, abs, exp, floor = math.sin, math.cos, math.abs, math.exp, math.floor
local max, min, random, pi = math.max, math.min, math.random, math.pi
local IN, OUT = 1.6, 1.1 -- seconds; DaylightUI hides its frame 1.2 after the end
local LEVEL = 12 -- DaylightUI's frame lies this high meanwhile, so that ours has room below its pieces
local TIDE = 1.1 -- DaylightUI's tide at its widest, as a part of the screen
local WIDE = 3061 -- the photographs' width in pixels, for the places below

-- What stands along the bottom. top, bottom: its rows of the photograph (tools/scene-art/build.ts has the same); high:
-- its height as a part of the screen's; light: the color of its light.
local BENCHES = {
    forge = { top = 265, bottom = 1312, high = 0.345, light = { 1, 0.5, 0.18 } },
    brew = { top = 347, bottom = 1252, high = 0.31, light = { 0.55, 1, 0.45 } },
    workshop = { top = 551, bottom = 1188, high = 0.225, light = { 1, 0.74, 0.38 } },
    sewing = { top = 480, bottom = 1312, high = 0.285, light = { 1, 0.78, 0.45 } },
    campfire = { top = 551, bottom = 1312, high = 0.235, light = { 1, 0.52, 0.16 } },
}
Art.BENCHES = BENCHES
-- What glows in the forge and the campfire: its box in the photograph.
Art.GLOWS = { coals = { 460, 890, 2700, 1100 }, embers = { 980, 560, 2060, 1040 } }
local GLOWS = Art.GLOWS

local function photo(name, ext)
    return ns.Texture("photo/" .. name, ext or "png")
end
local RIPPLE, BUBBLE, SOFT =
    ns.Texture("banners/ripple", "png"), ns.Texture("banners/bubble", "png"), ns.Texture("soft-radial")

-- ---------------------------------------------------------------------------------------------
-- Pieces
-- ---------------------------------------------------------------------------------------------

-- depth: how high it lies among ours. near: before DaylightUI's own pieces, as all that hangs on such a one.
local sheets
local function sheet(parent, depth, near)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)
    frame:EnableMouse(false)
    frame.depth, frame.near = depth, near or parent.near
    sheets[#sheets + 1] = frame
    return frame
end

local function plain(parent, name, layer, level, add)
    local texture = parent:CreateTexture(nil, layer or "ARTWORK", nil, level or 0)
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    texture:SetBlendMode(add and "ADD" or "BLEND")
    if name then
        texture:SetTexture(name)
    end
    return texture
end

-- Around a point from the lower left corner of the screen.
local function put(texture, parent, x, y, w, h)
    texture:ClearAllPoints()
    texture:SetPoint("CENTER", parent, "BOTTOMLEFT", x, y)
    if w then
        texture:SetSize(w, h)
    end
end

-- Turns a texture round its middle, by its corners: so nothing of a long one is ever cut off.
local function turned(texture, w, h, angle)
    local c, s = cos(angle) - 1, sin(angle)
    local x, y = w / 2, h / 2
    texture:SetVertexOffset(1, -x * c - y * s, y * c - x * s)
    texture:SetVertexOffset(2, -x * c + y * s, -y * c - x * s)
    texture:SetVertexOffset(3, x * c - y * s, y * c + x * s)
    texture:SetVertexOffset(4, x * c + y * s, -y * c + x * s)
end

-- A soft light; its strength is its alpha. behind: a glow in the air behind the things. That one is mixed in, not
-- added: so it shines at night, and over bright snow it is a warm tint and never a white hole.
local function light(parent, color, x, y, w, h, behind)
    local texture = plain(parent, SOFT, behind and "BACKGROUND" or "OVERLAY", 1, not behind)
    texture:SetVertexColor(color[1], color[2], color[3])
    put(texture, parent, x, y, w, h)
    texture:SetAlpha(0)
    return texture
end

-- One picture as a net of cols x rows textures. x, y, w, h: where; the corners are kept row by row from the bottom.
-- u, v: the part of the picture at each corner, dx and dy: how far a corner is moved.
local function mesh(parent, depth, name, cols, rows, x, y, w, h, add, wrap)
    local frame = sheet(parent, depth)
    local m = { frame = frame, cols = cols, rows = rows, u = {}, v = {}, dx = {}, dy = {}, quads = {} }
    m.turn = #sheets % 3 / 3 -- so that not all move in the same frame
    local wide, high = w / cols, h / rows
    for r = 1, rows do
        for c = 1, cols do
            local texture = plain(frame, nil, "ARTWORK", 0, add)
            texture:SetTexture(name, wrap or "CLAMP", "CLAMP")
            put(texture, frame, x + (c - 0.5) * wide, y + (r - 0.5) * high, wide, high)
            m.quads[#m.quads + 1] = texture
        end
    end
    for i = 1, (cols + 1) * (rows + 1) do
        m.u[i], m.v[i], m.dx[i], m.dy[i] = 0, 0, 0, 0
    end
    return m
end

local function flush(m)
    local u, v, dx, dy, across = m.u, m.v, m.dx, m.dy, m.cols + 1
    local n = 0
    for r = 1, m.rows do
        for c = 1, m.cols do
            n = n + 1
            local low = (r - 1) * across + c -- lower left; the others from it
            local up = low + across
            local q = m.quads[n]
            q:SetTexCoord(u[up], v[up], u[low], v[low], u[up + 1], v[up + 1], u[low + 1], v[low + 1])
            q:SetVertexOffset(1, dx[up], dy[up])
            q:SetVertexOffset(2, dx[low], dy[low])
            q:SetVertexOffset(3, dx[up + 1], dy[up + 1])
            q:SetVertexOffset(4, dx[low + 1], dy[low + 1])
        end
    end
end

-- Whether a mesh is to move now. Each has its own beat, so they stay apart also after a slow spell of the game.
local BEATS = 30
local function due30(m, t)
    local beat = floor(t * BEATS + m.turn)
    if beat == m.beat then
        return false
    end
    m.beat = beat
    return true
end

-- Fades the upper rows of a net out. Its strength lies in the colors of its corners, so never set the alpha of one of
-- its textures: only that of its frame.
local function crest(m, soft, r, g, b)
    local n = 0
    for row = 1, m.rows do
        local low = min(1, (m.rows - row + 1) / soft)
        local up = min(1, (m.rows - row) / soft)
        low, up = low * low * (3 - 2 * low), up * up * (3 - 2 * up)
        local from, to = CreateColor(r, g, b, low), CreateColor(r, g, b, up)
        for _ = 1, m.cols do
            n = n + 1
            m.quads[n]:SetGradient("VERTICAL", from, to)
        end
    end
end

-- Fire that climbs: a picture of flames that rises a little and fades, then begins again at the bottom, turned round or
-- not. Three of them take turns, so there is always one at its brightest.
local TONGUES = 3
local function fire(parent, name, x, y, w, h, seed, rate, cols, rows)
    local set = { rate = rate or 0.62, seed = seed }
    for i = 1, TONGUES do
        local m = mesh(parent, parent.depth + 1, name, cols or 5, rows or 7, x - w / 2, y, w, h)
        m.w, m.h, m.round, m.flip = w, h, nil, false
        set[i] = m
    end
    return set
end
local function burn(set, t, strength, tall)
    if strength < 0.02 then
        strength = 0
    end
    for i = 1, TONGUES do
        local m = set[i]
        local at = t * set.rate + (i - 1) / TONGUES + set.seed
        local round = floor(at)
        local p = at - round
        if round ~= m.round then
            m.round, m.flip = round, sin(round * 12.9 + i * 78.2) > 0
        end
        m.frame:SetAlpha(strength * min(1, 1.25 * sin(pi * p)) * (0.92 + 0.08 * sin(t * 17 + i)))
        if strength > 0 and due30(m, t) then
            local n, seed = 0, set.seed * 7 + i * 2.1
            for r = 0, m.rows do
                local k = r / m.rows
                local lean = 0.05 * k * sin(t * 1.3 + seed) + 0.085 * k * sin(t * 4.1 - k * 7 + seed)
                for c = 0, m.cols do
                    n = n + 1
                    local s = c / m.cols
                    m.u[n] = (m.flip and 1 - s or s) + 0.035 * k * sin(t * 9.3 - k * 15 + s * 5 + seed)
                    m.v[n] = 1 - k + 0.03 * k * sin(t * 7.1 + s * 9 + seed)
                    m.dx[n] = lean * m.w * (0.6 + 0.4 * sin(s * 4 + seed))
                    m.dy[n] = m.h * k * (tall - 1 + 0.2 * (p - 0.5) + 0.05 * sin(t * 6 + s * 8 + seed))
                end
            end
            flush(m)
        end
    end
end

-- A candle's flame: one small texture whose tip sways, its light on what is near, and its glow in the air behind.
local function candle(act, x, y, size, color)
    local parent, c = act.front, { size = size, seed = x * 0.37 }
    c.air = light(act.rear, color, x, y + size * 0.5, size * 6.5, size * 6.5, true)
    c.halo = light(parent, color, x, y + size * 0.4, size * 2.8, size * 2.8)
    c.tex = plain(parent, photo("candle"), "OVERLAY", 2)
    c.tex:SetVertexColor(1, 0.86, 0.55)
    put(c.tex, parent, x, y + size * 0.52, size * 0.72, size * 1.2)
    return c
end
local function sway(c, t, strength)
    local s = c.seed
    local draft = 0.5 * sin(t * 1.7 + s) + 0.3 * sin(t * 4.3 + s * 2) + 0.2 * sin(t * 11 + s)
    local tall = c.size * (0.05 * sin(t * 7.3 + s) + 0.04 * sin(t * 13.1 + s * 3))
    c.tex:SetVertexOffset(1, draft * c.size * 0.12, tall)
    c.tex:SetVertexOffset(3, draft * c.size * 0.12, tall)
    c.tex:SetAlpha(strength)
    local shine = strength * (1 + 0.17 * draft + 0.1 * sin(t * 9 + s))
    c.air:SetAlpha(0.19 * shine)
    c.halo:SetAlpha(0.13 * shine)
end

-- Small things that fly. Each has its own place, speed and life; the oldest is used again when all are out.
local function swarm(parent, count, name, layer, add)
    local s = { n = count, at = 0, debt = 0, parent = parent }
    for i = 1, count do
        local texture = plain(parent, name, layer or "OVERLAY", 3, add)
        texture:Hide()
        s[i] = { tex = texture, age = 1, life = 0, x = 0, y = 0, vx = 0, vy = 0, w = 1, h = 1, a = 1, seed = i * 1.7 }
    end
    return s
end
local function throw(s, x, y, vx, vy, life, w, h, a)
    s.at = s.at % s.n + 1
    local p = s[s.at]
    p.x, p.y, p.vx, p.vy, p.age, p.life, p.w, p.h, p.a = x, y, vx, vy, 0, life, w, h or w, a or 1
    p.tex:SetSize(p.w, p.h)
    p.tex:SetAlpha(0)
    p.tex:Show()
    return p
end
-- pull: down each second; swirl: how far it wanders; grow: its size at the end; along: it points where it flies; spin:
-- it turns; rise: the part of its life in which it comes.
local function fly(s, dt, pull, swirl, grow, along, spin, rise)
    for i = 1, s.n do
        local p = s[i]
        if p.age < p.life then
            p.age = p.age + dt
            local k = p.age / p.life
            if k >= 1 then
                p.tex:Hide()
            else
                p.vy = p.vy - pull * dt
                p.x = p.x + (p.vx + swirl * sin(p.age * 2.3 + p.seed)) * dt
                p.y = p.y + p.vy * dt
                p.tex:SetPoint("CENTER", s.parent, "BOTTOMLEFT", p.x, p.y)
                local size = 1 + (grow - 1) * k
                p.tex:SetSize(p.w * size, p.h * size)
                if along then
                    turned(p.tex, p.w * size, p.h * size, math.atan2(p.vy, p.vx))
                elseif spin ~= 0 then
                    turned(p.tex, p.w * size, p.h * size, p.seed + p.age * spin * (i % 2 == 0 and 1 or -1))
                end
                p.tex:SetAlpha(p.a * min(1, k / rise) * (1 - k) ^ 0.7)
            end
        end
    end
end
-- How many come in this frame, at so many each second.
local function due(s, dt, rate)
    s.debt = min(3, s.debt + dt * rate)
    local n = floor(s.debt)
    s.debt = s.debt - n
    return n
end
local function around(middle, far)
    return middle + (random() - 0.5) * 2 * far
end

-- ---------------------------------------------------------------------------------------------
-- A thing that stands along the bottom
-- ---------------------------------------------------------------------------------------------

-- The photograph twice: dim, and in its own light. Only as much of the second shows as has been made, from the middle
-- out. act.At(x, y) turns a place in the photograph into one on the screen.
local function bench(act, name, w, h, dim)
    local b = BENCHES[name]
    local tall = b.bottom - b.top
    local high = b.high * h
    local wide = high * WIDE / tall
    local scale = high / tall
    act.scale, act.wide, act.high, act.mid, act.left = scale, wide, high, w / 2, (w - wide) / 2
    function act.At(x, y)
        return act.left + x * scale, (b.bottom - y) * scale
    end
    act.rear = sheet(act.frame, 1)
    act.main = sheet(act.frame, 3)
    act.front = sheet(act.frame, 6)
    act.top = sheet(act.frame, 8)
    -- The shade it throws round its foot: flat, warm, and gone before the ends of the thing itself.
    local shade = plain(act.rear, SOFT, "BACKGROUND", 0)
    shade:SetVertexColor(0.07, 0.04, 0.02)
    shade:SetAlpha(0.3)
    put(shade, act.rear, w / 2, high * 0.02, wide * 1.02, high * 0.6)
    act.warm = light(act.rear, b.light, w / 2, high * 0.34, wide * 1.25, high * 1.7, true)
    local function cut(parent)
        local mask = parent:CreateMaskTexture()
        mask:SetTexture(photo(name .. "-cut"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetPoint("CENTER", parent, "BOTTOMLEFT", w / 2, high / 2)
        mask:SetSize(wide, high)
        return mask
    end
    local function strip(parent, level, add)
        local texture = plain(parent, photo(name, "blp"), "ARTWORK", level, add)
        put(texture, parent, w / 2, high / 2, wide, high)
        return texture
    end
    local shape = cut(act.main)
    local base = strip(act.main, 0)
    base:SetVertexColor(dim, dim * 0.96, dim * 0.95)
    base:AddMaskTexture(shape)
    act.lit = sheet(act.frame, 4)
    act.bright = strip(act.lit, 0)
    act.bright:AddMaskTexture(cut(act.lit))
    -- A mask with a soft rim that grows with the work.
    act.reach = act.lit:CreateMaskTexture()
    act.reach:SetTexture(photo("reach"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    act.cut = cut
    act.reach:SetPoint("CENTER", act.lit, "BOTTOMLEFT", w / 2, high * 0.45)
    act.bright:AddMaskTexture(act.reach)
    return act
end
-- share: how much has been made. A little is lit from the start, and at the end the light reaches past both ends.
local function show(act, share, glow)
    act.reach:SetSize(act.wide * (0.45 + 2.6 * share), act.high * 3)
    act.lit:SetAlpha(glow)
end

-- What glows in a photograph, to add over the same spot.
local function embers(act, name, parent)
    local box = GLOWS[name]
    local x0, y0 = act.At(box[1], box[4])
    local x1, y1 = act.At(box[3], box[2])
    local texture = plain(parent, photo(name, "blp"), "OVERLAY", 0, true)
    put(texture, parent, (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0)
    return texture, x0, y0, x1 - x0, y1 - y0
end

-- ---------------------------------------------------------------------------------------------
-- The scenes: build(act, w, h) once, step(act, t, dt, share, busy) each frame. hit: seconds since the last Strike.
-- begin(act, moving, fresh) at each Begin, fresh when it did not show before; still(act) when motion is switched off.
-- ---------------------------------------------------------------------------------------------

local ACTS = {}

-- A roll of the lake at a place: slow, and three waves whose times do not fit each other.
local function roll(x, t)
    return 0.5 * sin(x * 5.1 + t * 0.71) + 0.3 * sin(x * 11.7 - t * 1.13) + 0.2 * sin(x * 23.3 + t * 1.87)
end

-- u0, scroll: where the picture begins and how fast it goes; round: how often it fits; v0, v1: its rows
local function lay(act, m, t, u0, scroll, round, v0, v1, warp, lift)
    local n, w, h = 0, act.w, act.h
    local since = act.hit
    if not due30(m, t) then
        return
    end
    for r = 0, m.rows do
        local k = r / m.rows
        local near = 1 - 0.7 * k -- what is far moves less
        for c = 0, m.cols do
            n = n + 1
            local s = c / m.cols
            local x = s * 6.3 * round
            m.u[n] = u0
                + s * round
                + t * scroll
                + warp * near * (sin(x * 1.7 + t * 0.83 + k * 5) + 0.6 * sin(x * 3.1 - t * 1.31 + k * 9))
            m.v[n] = v1
                + (v0 - v1) * k
                + warp * 1.6 * near * (sin(x * 2.3 - t * 1.07 + k * 4) + 0.5 * sin(x * 3.7 + t * 1.9 - k * 7))
            local rise = lift * k * roll(s + u0, t)
            if since < 2 then -- the splash runs out to both sides
                local away = (abs(s - 0.5) * w - since * 0.42 * w) / (0.075 * w)
                rise = rise + 0.022 * k * exp(-away * away) * (1 - since / 2)
            end
            m.dy[n] = rise * h
        end
    end
    -- Past the picture's edges there is nothing to roll in.
    for i = 1, #m.v do
        m.v[i] = max(0.004, min(0.996, m.v[i]))
    end
    flush(m)
end

-- The lake's float, its trout and the water they throw up. All sizes are parts of the screen's height.
local WATER = 0.079 -- where the float meets the water
local FLOAT, MARK = 0.108, 0.071 -- its height, and how far above that its picture's middle is, as a part of it
local FALL = 0.42 -- seconds in the air after a cast
local WAITS, LEAP, TROUT = 0.26, 1.15, 0.21 -- seconds until the trout leaps, and in the air; its length

local function burst(act, tall, x, size)
    local list = tall and act.columns or act.crowns
    list.at = list.at % #list + 1
    local one = list[list.at]
    one.age, one.x, one.size, one.life = 0, x, size, tall and 0.85 or 0.6
    one.tex:Show()
end
-- Up fast, then it falls back into itself and thins out.
local function splashes(list, h, dt)
    for i = 1, #list do
        local one = list[i]
        if one.age < one.life then
            one.age = one.age + dt
            local k = one.age / one.life
            if k >= 1 then
                one.tex:Hide()
            else
                local up = 1 - (1 - min(1, k / 0.3)) ^ 3
                local high = one.size * up * (1 - 0.55 * max(0, k - 0.3) ^ 1.3)
                local wide = one.size * list.wide * (0.6 + 0.55 * k ^ 0.6)
                one.tex:SetPoint(
                    "BOTTOM",
                    one.parent,
                    "BOTTOMLEFT",
                    one.x,
                    h * (WATER - 0.012) - one.size * 0.3 * k * k
                )
                one.tex:SetSize(wide, high)
                one.tex:SetAlpha(min(1, (1 - k) * 1.7))
            end
        end
    end
end
local function spray(act, x, n, strength)
    local h = act.h
    for _ = 1, n do
        local size = h * (0.002 + 0.0055 * random() ^ 2)
        local up = h * (0.16 + 0.3 * random()) * strength
        throw(
            act.drops,
            around(x, h * 0.012),
            h * 0.092,
            around(0, h * 0.17) * strength,
            up,
            0.5 + up / h * 1.7,
            size * 2,
            size,
            0.9
        )
    end
end

-- The trout as a net: bent like a bow, its tail beating. x, y: its middle; side: 1 to the right, -1 to the left. To the
-- left the picture is mirrored, not the net, so no piece of it is ever turned inside out.
local function pose(m, x, y, side, angle, bend, t)
    local c, s, n = cos(angle), sin(angle), 0
    for r = 0, m.rows do
        for i = 0, m.cols do
            n = n + 1
            local spot = i / m.cols
            local k = side > 0 and spot or 1 - spot -- 0 the tail, 1 the head
            local along = (k - 0.5) * m.long
            local across = (r / m.rows - 0.5) * m.long / 2
                + m.long * (bend * (0.25 - (k - 0.5) ^ 2 * 2) + 0.07 * (1 - k) ^ 2 * sin(t * 27 + k * 3))
            m.u[n] = k
            m.dx[n] = x + side * (along * c - across * s) - spot * m.long
            m.dy[n] = y + along * s + across * c - r / m.rows * m.long / 2
        end
    end
    flush(m)
end

local function trout(act, dt)
    local m, w, h = act.trout, act.w, act.h
    if not act.leap then
        return
    end
    act.leap = act.leap + dt
    local p = (act.leap - WAITS) / LEAP
    if p < 0 then
        return
    elseif p >= 1 then
        act.leap = nil
        m.frame:Hide()
        return
    end
    local side, high = act.side, act.high
    local x = w / 2 + side * h * (-0.11 + 0.36 * p)
    local y = h * (0.03 + high * 4 * p * (1 - p))
    if not act.out then
        act.out = true
        m.frame:Show()
        burst(act, true, w / 2 - side * h * 0.08, h * 0.25)
        spray(act, w / 2 - side * h * 0.08, 16, 0.9)
    elseif p > 0.86 and not act.back then
        act.back = true
        burst(act, false, x + side * h * 0.02, h * 0.11)
        burst(act, true, x + side * h * 0.02, h * 0.15)
        spray(act, x, 14, 0.7)
        for i = 1, 2 do
            throw(act.rings, x, h * WATER, 0, 0, 1.5 + i * 0.6, h * 0.05 * i, h * 0.011 * i, 0.9)
        end
    end
    -- It points where it flies, a little less steep than that.
    local angle = 0.85 * math.atan2(high * 4 * (1 - 2 * p), 0.36)
    pose(m, x, y, side, angle, 0.16 * sin(act.leap * 6.5), act.leap)
    m.frame:SetAlpha(max(0, min(1, (y / h - 0.045) / 0.045)))
    if y > h * 0.13 then
        for _ = 1, due(act.drops, dt, 26) do
            local size = h * (0.0018 + 0.003 * random())
            throw(act.drops, around(x, h * 0.07), y - h * 0.02, side * h * 0.1, 0, 0.5, size * 2, size, 0.8)
        end
    end
end

local function float(act, t, dt, busy)
    local w, h = act.w, act.h
    local tall, x = h * FLOAT, w / 2
    local wide = tall / 2
    act.cast, act.tug = act.cast + dt, act.tug + dt
    local water = h * (WATER + 0.008 * roll(0.7, t) + 0.0016 * sin(t * 2.2))
    local y, a
    local tilt = 0.08 * sin(t * 1.4) + 0.05 * sin(t * 2.7)
    local since = act.cast - FALL
    if since < 0 then
        local k = max(0, act.cast / FALL)
        y, a, tilt = h * 0.3 * (1 - k * k), min(1, k * 4), 0.7 * (1 - k)
    else
        if not act.landed then
            act.landed = true
            burst(act, false, x, h * 0.07)
            spray(act, x, 9, 0.5)
            throw(act.rings, x, h * WATER, 0, 0, 2.2, h * 0.05, h * 0.011, 1)
        end
        y, a = -0.036 * h * exp(-3 * since) * sin(9 * since), 1 -- under, up again, and at rest
    end
    if busy and not act.sunk and t >= act.nibble then
        act.nibble, act.tug = t + 3.5 + 5 * random(), 0
        throw(act.rings, x, h * WATER, 0, 0, 1.8, h * 0.035, h * 0.008, 0.8)
    end
    if act.tug < 1.6 then
        local pull = exp(-2.6 * act.tug)
        y = y - 0.017 * h * pull * abs(sin(act.tug * 8))
        tilt = tilt + 0.24 * pull * sin(act.tug * 10)
    end
    if act.sunk then
        act.sunk = act.sunk + dt
        local k = min(1, act.sunk / 0.3)
        y, a, tilt = y - 0.11 * h * k * k, a * (1 - k ^ 3), tilt + 0.5 * k
    end
    put(act.float, act.held, x + tilt * 0.1 * tall, water + y + MARK * tall)
    turned(act.float, wide, tall, -tilt)
    act.float:SetAlpha(a)
    -- What of it is above the water is seen in it once more, upside down and never still.
    local back = (0.5 + MARK) * tall * 0.66
    put(act.mirror, act.splash, x + 0.002 * h * sin(t * 3.1), water - max(0, y) * 0.3 - back / 2 - 0.006 * h)
    local sway1, sway2 = 0.006 * h * sin(t * 2.6), 0.006 * h * sin(t * 2.1 + 2)
    act.mirror:SetVertexOffset(2, sway1 + tilt * back, 0)
    act.mirror:SetVertexOffset(4, sway2 + tilt * back, 0)
    act.mirror:SetAlpha(0.3 * a * max(0, 1 - max(0, y) / (0.1 * h)))
end

-- A dark shape goes to and fro below the float.
local function lurk(act, t, dt, share)
    local w, h = act.w, act.h
    local at = t * 0.33
    local way = cos(at)
    local near = min(1, share * 1.6)
    local long = h * 0.17 * max(0.45, abs(way))
    put(act.shadow, act.splash, w / 2 + w * 0.13 * near * sin(at), h * (0.045 + 0.006 * sin(t * 0.9)), long, h * 0.046)
    if way > 0 then
        act.shadow:SetTexCoord(0, 1, 0, 1)
    else
        act.shadow:SetTexCoord(1, 0, 0, 1)
    end
    local seen = act.sunk and 0 or 0.3 * max(0, min(1, (share - 0.06) / 0.2)) * (0.75 + 0.25 * sin(t * 0.7))
    act.seen = act.seen + (seen - act.seen) * (act.moved and min(1, dt * 3.7) or 1)
    act.shadow:SetAlpha(act.seen)
end

local function gone(list)
    for i = 1, #list do
        list[i].age = list[i].life
        list[i].tex:Hide()
    end
end
-- Nothing is in the air any more, and the float is at rest, or under if it was caught.
local function calm(act)
    gone(act.columns)
    gone(act.crowns)
    gone(act.drops)
    gone(act.rings)
    act.leap = nil
    act.trout.frame:Hide()
    act.cast, act.landed, act.tug = 99, true, 99
    act.sunk = act.sunk and 1
end

ACTS.water = {
    build = function(act, w, h)
        act.w, act.h = w, h
        act.far = sheet(act.frame, 2)
        act.near = sheet(act.frame, 0, true)
        local shore = h * 0.2
        local function layer(parent, depth, name, cols, rows, y, high, add)
            local m = mesh(parent, depth, photo(name, "blp"), cols, rows, -0.03 * w, y, 1.06 * w, high, add, "REPEAT")
            m.high = high
            return m
        end
        act.deep = layer(act.far, 3, "water", 12, 4, 0, shore)
        crest(act.deep, 2, 0.94, 1, 1)
        act.swell = layer(act.far, 4, "water", 12, 3, 0, shore * 0.93)
        crest(act.swell, 2, 1, 1, 1)
        act.shine = layer(act.far, 5, "glints", 8, 3, 0, shore * 0.98, true)
        crest(act.shine, 1.4, 0.9, 0.97, 1)
        act.wave = layer(act.near, 1, "water", 12, 2, -0.02 * h, h * 0.125)
        crest(act.wave, 1.1, 0.86, 0.95, 1)
        act.sparkle = layer(act.near, 2, "glints", 8, 2, -0.02 * h, h * 0.118, true)
        crest(act.sparkle, 1.4, 0.8, 0.92, 1)
        -- As the time runs out the lake closes in on the bobber, as a pool: there is water only where two shapes with
        -- ragged shores meet. Each breathes in its own time, so the shore is never at rest.
        act.shores = { {}, {} }
        local function banks(frame, quads, from)
            for i = from, 2 do
                local mask = frame:CreateMaskTexture()
                mask:SetTexture(photo(i == 1 and "pool-a" or "pool-b"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                for _, quad in ipairs(quads) do
                    quad:AddMaskTexture(mask)
                end
                act.shores[i][#act.shores[i] + 1] = mask
            end
        end
        for _, m in ipairs({ act.deep, act.swell, act.shine, act.wave, act.sparkle }) do
            banks(m.frame, m.quads, 1)
        end
        act.over = sheet(act.far, 6)
        act.splash = sheet(act.near, 3)
        act.foam = plain(act.splash, photo("foam"), "ARTWORK", 0)
        banks(act.splash, { act.foam }, 2)
        act.rings = swarm(act.over, 9, RIPPLE, "OVERLAY", true)
        act.held = sheet(act.far, 7)
        act.float = plain(act.held, photo("bobber"), "ARTWORK", 0)
        act.float:SetSize(h * FLOAT / 2, h * FLOAT)
        act.shadow = plain(act.splash, photo("fish"), "BACKGROUND", 0)
        act.shadow:SetVertexColor(0.01, 0.05, 0.07)
        act.shadow:SetAlpha(0)
        act.mirror = plain(act.splash, photo("bobber"), "BACKGROUND", 1)
        act.mirror:SetTexCoord(0, 1, 0.5 + MARK, 0)
        act.mirror:SetVertexColor(0.75, 0.85, 0.9)
        act.mirror:SetSize(h * FLOAT / 2, (0.5 + MARK) * h * FLOAT * 0.66)
        act.trout = mesh(act.far, 8, photo("fish"), 8, 2, 0, 0, h * TROUT, h * TROUT / 2)
        act.trout.long = h * TROUT
        act.trout.frame:Hide()
        for i = 1, #act.trout.v do -- the corners, row by row from the bottom
            act.trout.v[i] = 1 - floor((i - 1) / 9) / 2
        end
        local function water(name, wide)
            local list = { at = 0, wide = wide }
            for i = 1, 2 do
                local texture = plain(act.splash, photo(name), "ARTWORK", 1)
                texture:Hide()
                list[i] = { tex = texture, parent = act.splash, age = 1, life = 0 }
            end
            return list
        end
        act.columns, act.crowns = water("splash-a", 0.95), water("splash-b", 2)
        act.cast, act.tug, act.nibble, act.seen, act.side = 99, 99, 4, 0, 1
        act.landed = true
        act.drops = swarm(act.splash, 60, SOFT, "OVERLAY")
        for i = 1, act.drops.n do
            act.drops[i].tex:SetVertexColor(0.86, 0.95, 1)
        end
        act.mist = swarm(act.over, 6, photo("steam"), "OVERLAY")
        act.next = 0.5
    end,
    -- Every cast throws the float in again. What leaps still leaps.
    begin = function(act, moving, fresh)
        act.sunk = nil
        if fresh or not moving then
            calm(act) -- the last scene may have ended in the middle of a leap
            act.seen = 0
        end
        if moving then
            -- The first time the lake has to be there before the float falls into it.
            act.cast, act.landed = fresh and -0.8 or 0, false
        end
        act.nibble = act.clock + 3 + 3 * random()
        act.next = act.clock + 3
    end,
    still = calm,
    step = function(act, t, dt, share, busy)
        local w, h = act.w, act.h
        float(act, t, dt, busy)
        trout(act, dt)
        lurk(act, t, dt, share)
        splashes(act.columns, h, dt)
        splashes(act.crowns, h, dt)
        lay(act, act.deep, t, 0, 0.0040, 1.15, 0.03, 0.72, 0.006, 0.006)
        lay(act, act.swell, t, 0.37, -0.0061, 0.93, 0.05, 0.80, 0.008, 0.007)
        act.swell.frame:SetAlpha(0.5 + 0.12 * sin(t * 0.31))
        lay(act, act.shine, t, 0.61, 0.0088, 1.0, 0.06, 0.84, 0.011, 0.007)
        act.shine.frame:SetAlpha(0.3 + 0.08 * sin(t * 0.9) + 0.05 * sin(t * 2.3))
        lay(act, act.wave, t, 0.2, 0.0135, 0.7, 0.42, 0.99, 0.009, 0.011)
        act.wave.frame:SetAlpha(0.93)
        lay(act, act.sparkle, t, 0.7, -0.0102, 0.78, 0.4, 0.95, 0.013, 0.011)
        act.sparkle.frame:SetAlpha(0.24 + 0.07 * sin(t * 1.4 + 2))
        local wide, high = w * (0.27 + 2.4 * share), h * (0.175 + 0.5 * share ^ 1.4)
        for i = 1, 2 do
            local s = i * 2.4
            local x = w / 2 + 0.014 * wide * sin(t * 0.53 + s)
            local y = h * (0.09 + 0.0022 * sin(t * 0.9 + s))
            local mw = wide * (1 + 0.022 * sin(t * 0.71 + s) + 0.012 * sin(t * 1.57 + s))
            local mh = high * (1 + 0.035 * sin(t * 0.83 + s * 2))
            for n = 1, #act.shores[i] do
                put(act.shores[i][n], act.frame, x, y, mw, mh)
            end
            if i == 1 then
                put(act.foam, act.frame, x, y, mw, mh)
            end
        end
        act.foam:SetAlpha(max(0, min(1, (0.5 - share) / 0.25)) * (0.8 + 0.14 * sin(t * 1.1)))
        if busy and t >= act.next then
            act.next = t + 2.4 + 1.4 * random()
            throw(act.rings, w / 2, h * 0.097, 0, 0, 2.8, h * 0.05, h * 0.011, 0.75)
        end
        for _ = 1, due(act.mist, dt, 0.35) do
            throw(
                act.mist,
                around(w / 2, w * 0.45 * min(1, 0.2 + share)),
                h * 0.17,
                around(0, h * 0.012),
                h * 0.004,
                9,
                h * 0.5,
                h * 0.11,
                0.2
            )
        end
        fly(act.mist, dt, 0, 0, 1.35, false, 0, 0.4)
        fly(act.rings, dt, 0, 0, 5.5, false, 0, 0.1)
        fly(act.drops, dt, h * 0.75, 0, 0.7, true, 0, 0.05)
    end,
    strike = function(act)
        local w, h = act.w, act.h
        act.sunk = 0
        act.cast, act.landed = max(act.cast, FALL), true -- caught while it still fell: it is in the water now
        if not act.leap then -- one that is on its way leaps to its end
            act.leap, act.out, act.back = 0, false, false
            act.side = random() < 0.5 and -1 or 1
            act.high = 0.19 + 0.07 * random()
        end
        burst(act, false, w / 2, h * 0.1)
        spray(act, w / 2, 20, 0.8)
        for i = 1, 3 do
            throw(act.rings, w / 2, h * 0.095, 0, 0, 1.4 + i * 0.7, h * 0.07 * i, h * 0.015 * i, 0.65)
        end
    end,
}

local BLOW = 1.15 -- seconds between the hammer's blows
local LANDS = 0.76 -- it lands at this part of it
ACTS.forge = {
    build = function(act, w, h)
        bench(act, "forge", w, h, 0.5)
        act.coals = embers(act, "coals", act.lit)
        act.coals:AddMaskTexture(act.reach)
        -- A second, brighter one that shows where the draft is.
        act.hot = embers(act, "coals", act.lit)
        act.draft = act.lit:CreateMaskTexture()
        act.draft:SetTexture(SOFT, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        act.draft:SetPoint("CENTER", act.lit, "BOTTOMLEFT", w / 2, act.high * 0.3)
        act.draft:SetSize(act.wide * 0.35, act.high)
        act.hot:AddMaskTexture(act.draft)
        act.fires = {}
        for i, x in ipairs({ 1120, 1905, 1480, 760, 2330 }) do
            local fx, fy = act.At(x, 1085)
            local size = act.scale * (i < 4 and 560 or 460)
            act.fires[i] =
                fire(act.lit, photo("flame-b"), fx, fy, size, size * (0.26 + 0.07 * (i % 2)), i * 0.37, 0.8, 4, 2)
        end
        act.barX, act.barY = act.At(1385, 306)
        local long = act.scale * 300
        act.bar = plain(act.front, photo("iron"), "ARTWORK", 0)
        put(act.bar, act.front, act.barX, act.barY, long, long * 0.16)
        act.heat = plain(act.front, photo("iron"), "ARTWORK", 1, true)
        put(act.heat, act.front, act.barX, act.barY, long, long * 0.16)
        act.air = light(act.rear, { 1, 0.6, 0.24 }, act.barX, act.barY, long * 3.4, long * 2.8, true)
        act.flash = light(act.front, { 1, 0.6, 0.24 }, act.barX, act.barY, long * 1.7, long * 1.1)
        act.size = act.scale * 640
        act.hammer = plain(act.front, photo("hammer"), "ARTWORK", 3)
        act.hammer:SetSize(act.size, act.size / 2)
        act.sparks = swarm(act.front, 46, SOFT, "OVERLAY", true)
        act.motes = swarm(act.front, 20, SOFT, "OVERLAY", true)
        for _, one in ipairs({ act.sparks, act.motes }) do
            for i = 1, one.n do
                one[i].tex:SetVertexColor(1, 0.72 - 0.22 * (i % 3) / 2, 0.3 - 0.16 * (i % 3) / 2)
            end
        end
        act.blow, act.landed, act.since = 0.4, false, 9
    end,
    spray = function(act, count, force)
        local h = act.high
        for _ = 1, count do
            local a = pi * (0.06 + 0.88 * random())
            local v = h * (0.6 + 1.3 * random()) * force
            local long = h * (0.03 + 0.035 * random())
            throw(
                act.sparks,
                act.barX,
                act.barY,
                cos(a) * v,
                sin(a) * v * 0.8,
                0.45 + 0.6 * random(),
                long,
                long * 0.17
            )
        end
    end,
    step = function(act, t, dt, share, busy)
        local flick = 0.5 * sin(t * 2.1) + 0.3 * sin(t * 5.3) + 0.2 * sin(t * 11.9)
        show(act, share, 1)
        act.bright:SetVertexColor(1.0, 0.95 + 0.03 * flick, 0.88 + 0.03 * flick)
        act.warm:SetAlpha(0.2 + 0.16 * share + 0.03 * flick)
        act.coals:SetAlpha(0.72 + 0.16 * flick)
        act.draft:SetPoint("CENTER", act.lit, "BOTTOMLEFT", act.mid + act.wide * 0.3 * sin(t * 0.47), act.high * 0.3)
        act.hot:SetAlpha(0.35 + 0.35 * share + 0.2 * sin(t * 1.9))
        for i = 1, #act.fires do
            -- The middle burns from the start, the ends as the work goes on.
            local on = max(0, min(1, i <= 3 and 0.5 + share or share * 2.4 - 1))
            burn(act.fires[i], t + i * 3.3, on * (busy and 0.8 or 0.55), 1 + 0.12 * flick)
        end
        -- The hammer turns round the end of its handle: up slowly, down fast.
        local lift = 0.12
        act.since = act.since + dt
        if busy and dt > 0 then
            act.blow = act.blow + dt / BLOW
            if act.blow >= 1 then
                act.blow, act.landed = act.blow - 1, false
            end
            local p, high = act.blow, LANDS * 0.78
            if p < high then
                lift = 0.95 * (0.5 - 0.5 * cos(pi * p / high))
            elseif p < LANDS then
                lift = 0.95 * (1 - ((p - high) / (LANDS - high)) ^ 2)
            else
                lift = 0.1 * sin(pi * (p - LANDS) / (1 - LANDS))
                if not act.landed then
                    act.landed, act.since = true, 0
                    ACTS.forge.spray(act, 13, 1)
                end
            end
        end
        local reach = act.size * 0.42
        local x, y = act.barX + 2 * reach * 0.96, act.barY + act.size * 0.115
        put(act.hammer, act.front, x - reach * cos(lift), y + reach * sin(lift))
        turned(act.hammer, act.size, act.size / 2, -lift)
        local blaze = max(0, 1 - act.since / 0.34) ^ 2
        act.air:SetAlpha(0.13 + 0.02 * flick + 0.4 * blaze)
        act.flash:SetAlpha(0.12 + 0.02 * flick + 0.4 * blaze)
        act.heat:SetAlpha(0.25 + 0.1 * flick + 0.6 * blaze)
        fly(act.sparks, dt, act.high * 2.3, 0, 0.5, true, 0, 0.02)
        for _ = 1, due(act.motes, dt, busy and 5 or 2) do
            local mx = around(act.mid, act.wide * 0.32 * (0.3 + 0.7 * share))
            local size = act.high * (0.006 + 0.008 * random())
            throw(
                act.motes,
                mx,
                act.high * 0.3,
                around(0, act.high * 0.05),
                act.high * (0.2 + 0.25 * random()),
                2.4,
                size
            )
        end
        fly(act.motes, dt, -act.high * 0.06, act.high * 0.12, 0.4, false, 0, 0.1)
    end,
    strike = function(act)
        act.since = 0
        ACTS.forge.spray(act, 33, 1.35)
    end,
}

ACTS.brew = {
    build = function(act, w, h)
        bench(act, "brew", w, h, 0.46)
        act.flaskX, act.flaskY = act.At(1530, 830)
        act.round = act.scale * 165
        act.glow = light(act.rear, { 0.36, 0.95, 0.3 }, act.flaskX, act.flaskY, act.round * 5.4, act.round * 5, true)
        act.core = light(
            act.front,
            { 0.6, 1, 0.4 },
            act.flaskX,
            act.flaskY - act.round * 0.2,
            act.round * 1.9,
            act.round * 1.5
        )
        act.neckX, act.neckY = act.At(1530, 400)
        act.candles = {}
        for i, at in ipairs({ { 318, 815 }, { 2739, 812 }, { 1797, 930 } }) do
            local x, y = act.At(at[1], at[2])
            act.candles[i] = candle(act, x, y, act.scale * 122, { 1, 0.7, 0.34 })
        end
        act.bubbles = swarm(act.front, 26, BUBBLE, "OVERLAY")
        for i = 1, act.bubbles.n do
            act.bubbles[i].tex:SetVertexColor(0.85, 1, 0.75)
        end
        act.steam = swarm(act.front, 9, photo("steam"), "OVERLAY")
        for i = 1, act.steam.n do
            act.steam[i].tex:SetVertexColor(0.8, 1, 0.78)
        end
    end,
    step = function(act, t, dt, share, busy)
        local r = act.round
        show(act, share, 1)
        local pulse = 0.5 + 0.3 * sin(t * 1.3) + 0.2 * sin(t * 3.1)
        local done = max(0, 1 - act.hit / 1.4) ^ 2
        act.warm:SetAlpha(0.1 + 0.12 * share + 0.03 * pulse)
        act.glow:SetAlpha(0.09 + 0.08 * share + 0.05 * pulse + 0.35 * done)
        act.core:SetAlpha(0.22 + 0.2 * pulse + 0.4 * done)
        for i = 1, 3 do
            sway(act.candles[i], t, 1)
        end
        for _ = 1, due(act.bubbles, dt, busy and 9 + 8 * share or 3) do
            -- Up through the liquid: from the bottom of the glass to its surface, and no farther.
            local side = around(0, 0.72)
            local from = -(1 - side * side) ^ 0.5 * 0.82
            local up = r * (0.55 + 0.5 * random())
            local size = r * (0.05 + 0.12 * random() ^ 2)
            throw(
                act.bubbles,
                act.flaskX + side * r * 0.9,
                act.flaskY + from * r,
                0,
                up,
                (0.62 - from) * r / up,
                size,
                size,
                0.8
            )
        end
        fly(act.bubbles, dt, 0, r * 0.12, 1.3, false, 0, 0.15)
        for _ = 1, due(act.steam, dt, busy and 1.5 or 0.7) do
            local size = r * (0.9 + 0.5 * random())
            throw(
                act.steam,
                around(act.neckX, r * 0.06),
                act.neckY + r * 0.3,
                around(0, r * 0.1),
                r * 0.62,
                3.6,
                size,
                size,
                0.5
            )
        end
        fly(act.steam, dt, 0, r * 0.22, 2.5, false, 0.22, 0.25)
    end,
    strike = function(act)
        local r = act.round
        for _ = 1, 5 do
            local size = r * (1 + 0.8 * random())
            throw(
                act.steam,
                around(act.neckX, r * 0.1),
                act.neckY + r * 0.3,
                around(0, r * 0.7),
                r * (0.9 + 0.7 * random()),
                2.6,
                size,
                size,
                0.8
            )
        end
    end,
}

local STAND, AXLE = 1.95, 0.1245 -- the height of a stand, in radii of a wheel; how far from its top the axle lies
local TOOTH = pi / 20 -- half a tooth: the wheel has 20
ACTS.workshop = {
    build = function(act, w, h)
        bench(act, "workshop", w, h, 0.52)
        -- Three equal wheels whose teeth meet. Each turns on a stand of iron that comes up from behind the bench.
        act.wheels = {}
        local r = act.scale * 330
        act.r = r
        local x, y = act.At(1528, 800)
        local step = r * 2 * 0.915
        local _, foot = act.At(0, 930)
        for i, at in ipairs({ { 0, 0.36 }, { -0.9, -0.08 }, { 0.9, -0.08 } }) do
            local wheel = plain(act.rear, photo("gear"), "ARTWORK", i == 1 and 2 or 1)
            put(wheel, act.rear, x + at[1] * step, y + r * 0.36 + at[2] * step, r * 2, r * 2)
            local shade = i == 1 and 0.95 or 0.72
            wheel:SetVertexColor(shade, shade * 0.97, shade * 0.93)
            act.wheels[i] = wheel
            local stand = plain(act.rear, photo("stand"), "ARTWORK", i == 1 and 4 or 3)
            -- Only down to just behind the edge of the bench: while all fades in, nothing shines through the wood.
            local top = y + r * 0.36 + at[2] * step + STAND * AXLE * r
            local tall = top - foot
            put(stand, act.rear, x + at[1] * step, top - tall / 2, STAND * 0.477 * r, tall)
            stand:SetTexCoord(0, 1, 0, tall / (STAND * r))
            stand:SetVertexColor(shade, shade * 0.97, shade * 0.93)
        end
        act.turned, act.rush = 0, 0
        local lx, ly = act.At(2588, 800)
        act.lamp = light(act.rear, { 1, 0.7, 0.32 }, lx, ly, act.high * 1.5, act.high * 1.5, true)
        act.near = light(act.front, { 1, 0.7, 0.32 }, lx, ly, act.high * 0.8, act.high * 0.7)
        act.core = light(act.front, { 1, 0.86, 0.55 }, lx, ly, act.high * 0.3, act.high * 0.34)
        act.pipeX, act.pipeY = act.At(2215, 735)
        act.steam = swarm(act.front, 14, photo("steam"), "OVERLAY")
        act.sparks = swarm(act.front, 24, SOFT, "OVERLAY", true)
        for i = 1, act.sparks.n do
            act.sparks[i].tex:SetVertexColor(1, 0.86, 0.55)
        end
        act.meetX, act.meetY = x + 0.45 * step, y + r * 0.36 + 0.14 * step -- where two wheels meet
        act.puff = 0.6
    end,
    step = function(act, t, dt, share, busy)
        show(act, share, 1)
        local flick = 0.6 * sin(t * 3.3) + 0.4 * sin(t * 7.9)
        act.warm:SetAlpha(0.12 + 0.12 * share)
        act.lamp:SetAlpha(0.24 + 0.035 * flick)
        act.near:SetAlpha(0.1 + 0.02 * flick)
        act.core:SetAlpha(0.5 + 0.08 * flick)
        act.rush = max(0, act.rush - dt / 0.9)
        -- Small steps of a machine: each turn holds back a little at every tooth.
        local speed = (busy and 0.62 or 0.18) * (1 + 0.35 * sin(t * 6.2)) * (1 + 4 * act.rush * act.rush)
        act.turned = act.turned + dt * speed
        -- Wheels that meet turn against each other. The half tooth is for the angle at which they stand.
        turned(act.wheels[1], act.r * 2, act.r * 2, act.turned)
        turned(act.wheels[2], act.r * 2, act.r * 2, -act.turned + TOOTH * 0.9)
        turned(act.wheels[3], act.r * 2, act.r * 2, -act.turned - TOOTH * 0.9)
        act.puff = act.puff - dt
        if act.puff <= 0 and dt > 0 then
            act.puff = (busy and 1.1 or 2.4) + 0.8 * random()
            for _ = 1, 3 do
                local size = act.high * (0.16 + 0.1 * random())
                throw(
                    act.steam,
                    act.pipeX,
                    act.pipeY,
                    around(0, act.high * 0.07),
                    act.high * (0.34 + 0.2 * random()),
                    2.3,
                    size,
                    size,
                    0.6
                )
            end
        end
        fly(act.steam, dt, act.high * 0.07, act.high * 0.05, 3, false, 0.35, 0.12)
        fly(act.sparks, dt, act.high * 2.4, 0, 0.5, true, 0, 0.03)
    end,
    strike = function(act)
        act.rush, act.puff = 1, 0
        for _ = 1, 22 do
            local v = act.high * (0.5 + 1.1 * random())
            local a = pi * (0.1 + 0.8 * random())
            local long = act.high * (0.04 + 0.04 * random())
            throw(act.sparks, act.meetX, act.meetY, cos(a) * v, sin(a) * v, 0.5 + 0.4 * random(), long, long * 0.18)
        end
    end,
}

ACTS.sewing = {
    build = function(act, w, h)
        bench(act, "sewing", w, h, 0.5)
        act.candles = {}
        for i, at in ipairs({ { 376, 622 }, { 2684, 618 } }) do
            local x, y = act.At(at[1], at[2])
            act.candles[i] = candle(act, x, y, act.scale * 135, { 1, 0.72, 0.36 })
        end
        act.tall = act.scale * 420
        act.needle = plain(act.front, photo("needle"), "ARTWORK", 3)
        act.needle:SetSize(act.tall * 500 / 900, act.tall)
        act.gleam = light(act.front, { 1, 0.86, 0.5 }, act.mid, act.high * 0.55, act.wide * 0.09, act.high * 0.5)
        act.dust = swarm(act.front, 34, SOFT, "OVERLAY", true)
        for i = 1, act.dust.n do
            act.dust[i].tex:SetVertexColor(1, 0.86, 0.56)
        end
        act.at = 0.12
    end,
    step = function(act, t, dt, share, busy)
        show(act, share, 1)
        act.warm:SetAlpha(0.12 + 0.12 * share + 0.02 * sin(t * 2.3))
        sway(act.candles[1], t, 1)
        sway(act.candles[2], t, 1)
        -- The light of the candles runs over the gold thread on the spool.
        act.gleam:SetAlpha(0.14 + 0.1 * sin(t * 1.7) + 0.06 * sin(t * 4.1) + 0.4 * max(0, 1 - act.hit / 1.2))
        -- The needle goes in and out along the cloth, farther to the side as the work goes on.
        act.at = act.at + (0.1 + 0.2 * share - act.at) * min(1, dt * 2)
        local stitch = busy and t * 5.2 or 0
        local dip = max(-0.35, sin(stitch))
        local x = act.mid + act.wide * act.at + act.wide * 0.006 * sin(stitch * 0.5)
        put(act.needle, act.front, x, act.high * 0.2 + act.tall * (0.5 + 0.13 * dip))
        turned(act.needle, act.tall * 500 / 900, act.tall, 0.07 * cos(stitch))
        for _ = 1, due(act.dust, dt, busy and 6 or 3) do
            local size = act.high * (0.006 + 0.009 * random())
            local dx = around(act.mid, act.wide * 0.4)
            throw(
                act.dust,
                dx,
                act.high * (0.35 + 0.4 * random()),
                around(0, act.high * 0.03),
                act.high * 0.045,
                4.5,
                size,
                size,
                0.75
            )
        end
        fly(act.dust, dt, 0, act.high * 0.06, 0.8, false, 0, 0.3)
    end,
    strike = function(act)
        for _ = 1, 24 do
            local size = act.high * (0.01 + 0.012 * random())
            throw(
                act.dust,
                around(act.mid, act.wide * 0.05),
                act.high * around(0.6, 0.2),
                around(0, act.high * 0.3),
                act.high * (0.1 + 0.2 * random()),
                1.8,
                size
            )
        end
    end,
}

ACTS.campfire = {
    build = function(act, w, h)
        bench(act, "campfire", w, h, 0.62)
        act.glow = embers(act, "embers", act.lit)
        act.glow:AddMaskTexture(act.reach)
        local x, y = act.At(1520, 1010)
        local s = act.scale
        act.x, act.y = x, y
        act.back = fire(act.rear, photo("flame-b"), x, y + s * 90, s * 900, s * 560, 0.21, 0.55, 4, 5)
        act.tongue = fire(act.front, photo("flame-a"), x - s * 20, y - s * 10, s * 620, s * 760, 0.55, 0.66, 4, 6)
        act.low = fire(act.front, photo("flame-b"), x + s * 10, y - s * 40, s * 700, s * 330, 0.83, 0.9, 4, 3)
        act.halo = light(act.rear, { 1, 0.5, 0.16 }, x, y + s * 260, s * 2300, s * 1500, true)
        act.floor = light(act.lit, { 1, 0.46, 0.14 }, x, y - s * 100, s * 2900, s * 560)
        act.floor:AddMaskTexture(act.cut(act.lit)) -- only on the ground
        act.sparks = swarm(act.top, 44, SOFT, "OVERLAY", true)
        for i = 1, act.sparks.n do
            act.sparks[i].tex:SetVertexColor(1, 0.66 - 0.1 * (i % 3), 0.24 - 0.06 * (i % 3))
        end
        act.smoke = swarm(act.rear, 7, photo("steam"), "OVERLAY")
        for i = 1, act.smoke.n do
            act.smoke[i].tex:SetVertexColor(0.42, 0.38, 0.36)
        end
    end,
    step = function(act, t, dt)
        local flick = 0.42 * sin(t * 2.3) + 0.3 * sin(t * 5.9 + 1) + 0.18 * sin(t * 12.7) + 0.1 * sin(t * 21.1)
        local flare = max(0, 1 - act.hit / 2.6) ^ 1.5
        show(act, 1, 1)
        act.bright:SetVertexColor(1, 0.93 + 0.05 * flick, 0.86 + 0.06 * flick)
        act.warm:SetAlpha(0.17 + 0.03 * flick + 0.15 * flare)
        act.halo:SetAlpha(0.15 + 0.035 * flick + 0.2 * flare)
        act.floor:SetAlpha(0.2 + 0.07 * flick + 0.2 * flare)
        act.glow:SetAlpha(0.6 + 0.25 * flick + 0.2 * flare)
        local tall = 1 + 0.06 * flick + 0.45 * flare
        burn(act.back, t, 0.8, tall)
        burn(act.tongue, t + 1.7, 0.92, tall)
        burn(act.low, t + 4.1, 0.75, 1 + 0.08 * flick + 0.25 * flare)
        local s = act.scale
        for _ = 1, due(act.sparks, dt, 9 + 14 * flare) do
            local size = s * (9 + 13 * random())
            throw(
                act.sparks,
                around(act.x, s * 230),
                act.y + s * (120 + 260 * random()),
                around(0, s * 60),
                s * (190 + 260 * random()),
                2.2 + 1.8 * random(),
                size
            )
        end
        fly(act.sparks, dt, -s * 30, s * 130, 0.35, false, 0, 0.08)
        for _ = 1, due(act.smoke, dt, 0.8) do
            local size = s * (420 + 260 * random())
            throw(act.smoke, around(act.x, s * 90), act.y + s * 560, around(0, s * 50), s * 170, 6, size, size, 0.3)
        end
        fly(act.smoke, dt, 0, s * 60, 2.1, false, 0.12, 0.3)
    end,
    strike = function(act)
        local s = act.scale
        for _ = 1, 34 do
            throw(
                act.sparks,
                around(act.x, s * 200),
                act.y + s * 260,
                around(0, s * 260),
                s * (380 + 520 * random()),
                1.6 + 1.6 * random(),
                s * (12 + 14 * random())
            )
        end
    end,
}

-- ---------------------------------------------------------------------------------------------
-- On DaylightUI's frames
-- ---------------------------------------------------------------------------------------------

local stages = {} -- DaylightUI's frame -> what is ours on it
-- What stays to be seen of theirs.
local KEEP = { "countBox", "mark", "count", "bagTime", "bagLabel" }

local function plainNumber(v)
    return type(v) == "number" and not issecretvalue(v)
end

-- Whether every part of theirs that we count on is there, and of the kind we know.
local function known(frame, scene)
    local function has(key, method)
        local one = frame[key]
        return type(one) == "table" and type(one[method]) == "function" and type(one.SetIgnoreParentAlpha) == "function"
    end
    if type(frame.SetIgnoreParentAlpha) ~= "function" then
        return false
    end
    if scene == "campfire" then
        if type(frame.words) ~= "table" then
            return false
        end
        for _, word in ipairs(frame.words) do
            if
                type(word) ~= "table"
                or type(word.fs) ~= "table"
                or type(word.fs.SetIgnoreParentAlpha) ~= "function"
            then
                return false
            end
        end
        return has("mark", "SetAlpha") and has("count", "SetText")
    end
    return has("tide", "GetWidth") and has("bobber", "SetTexture") and has("countBox", "SetAlpha")
end

-- Theirs is invisible but for what must stay, or as it was.
local function veil(stage, on)
    if stage.veiled == on then
        return
    end
    stage.veiled = on
    local frame = stage.frame
    for _, key in ipairs(KEEP) do
        if type(frame[key]) == "table" and frame[key].SetIgnoreParentAlpha then
            frame[key]:SetIgnoreParentAlpha(on)
        end
    end
    if type(frame.words) == "table" then
        for _, word in ipairs(frame.words) do
            word.fs:SetIgnoreParentAlpha(on)
        end
    end
    stage.changed(frame) -- Scenes.lua sets its strength and level
end

local function drop(stage)
    if not stage.on then
        return
    end
    stage.on, stage.leaving = false, false
    stage.root:Hide()
    if stage.act then
        stage.act.frame:Hide()
    end
    veil(stage, false)
end

-- How much is made, or how much time is left: DaylightUI shows it as the width of its tide.
local function share(stage)
    local tide = stage.scene ~= "campfire" and stage.frame.tide
    if not tide then
        return 1
    end
    local wide = tide:GetWidth()
    return plainNumber(wide) and max(0, min(1, wide / (stage.w * TIDE))) or 1
end

local function step(stage, dt)
    local act, moving = stage.act, API.MotionOn()
    if not moving then
        dt = 0
        stage.fade = stage.leaving and 0 or 1
        if act.moved and ACTS[stage.scene].still then
            ACTS[stage.scene].still(act) -- switched off meanwhile: nothing is to hang in the air
        end
    elseif stage.leaving then
        stage.fade = stage.fade - dt / OUT
    else
        stage.fade = min(1, stage.fade + dt / IN)
    end
    act.moved = moving
    if stage.fade <= 0 and stage.leaving then
        return drop(stage)
    end
    local k = max(0, stage.fade)
    stage.root:SetAlpha(stage.strength * k * k * (3 - 2 * k))
    act.clock, act.hit = act.clock + dt, act.hit + dt
    -- What is made goes on evenly, also when DaylightUI reckons anew after an item.
    local now = share(stage)
    act.share = (moving and act.share) and act.share + (now - act.share) * min(1, dt * 4) or now
    ACTS[stage.scene].step(act, act.clock, dt, act.share, stage.busy)
end

local function levels(stage)
    local level = stage.frame:GetFrameLevel()
    stage.root:SetFrameLevel(max(0, level - 11))
    for _, one in ipairs(stage.act.sheets) do
        one:SetFrameLevel(one.near and level + 1 + one.depth or max(0, level - 10 + one.depth))
    end
end

local function newAct(stage, scene)
    sheets = {}
    local act = { frame = sheet(stage.root, 0), clock = 0, hit = 99, sheets = sheets }
    ACTS[scene].build(act, stage.w, stage.h)
    return act
end

local function newStage(frame, guard, changed)
    local stage = { frame = frame, acts = {}, strength = 1, changed = changed }
    local root = CreateFrame("Frame", nil, frame)
    root:SetAllPoints(frame)
    root:EnableMouse(false)
    root:SetIgnoreParentAlpha(true)
    root:Hide()
    stage.root = root
    root:SetScript(
        "OnUpdate",
        guard(function(_, dt)
            step(stage, min(dt, 0.1)) -- after a loading screen nothing jumps
        end)
    )
    root:SetScript(
        "OnShow",
        guard(function()
            if stage.on then
                veil(stage, true)
                levels(stage) -- theirs lay at the bottom meanwhile, and the game moves ours with it
            end
        end)
    )
    -- DaylightUI's frame went, or the whole interface was hidden: theirs is as it was until ours shows again.
    root:SetScript(
        "OnHide",
        guard(function()
            if stage.leaving then
                drop(stage)
            else
                veil(stage, false)
            end
        end)
    )
    return stage
end

-- guard: Scenes.lua's own; changed(frame): it lays its height and strength on the frame again.
function Art.Begin(frame, scene, strength, guard, changed)
    local w, h = frame:GetSize()
    if not ACTS[scene] or not plainNumber(w) or not plainNumber(h) or w <= 0 or h <= 0 or not known(frame, scene) then
        Art.Drop(frame)
        return false
    end
    local stage = stages[frame]
    if not stage then
        stage = newStage(frame, guard, changed)
        stages[frame] = stage
    end
    if stage.w ~= w or stage.h ~= h then
        drop(stage) -- the screen has another size: all is laid out anew
        stage.w, stage.h, stage.acts, stage.act = w, h, {}, nil
    end
    local fresh = not stage.on or stage.scene ~= scene
    if fresh and stage.act then
        stage.act.frame:Hide()
    end
    local act = stage.acts[scene]
    if not act then
        act = newAct(stage, scene)
        stage.acts[scene] = act
    end
    if fresh then
        act.share, act.hit = nil, 99
        stage.fade = stage.on and stage.fade or 0
        stage.veiled = nil -- another scene keeps other parts of theirs
    end
    stage.act, stage.scene, stage.strength = act, scene, strength
    if ACTS[scene].begin then
        ACTS[scene].begin(act, API.MotionOn(), fresh)
    end
    stage.on, stage.leaving, stage.busy = true, false, true
    act.frame:Show()
    stage.root:Show()
    veil(stage, true)
    levels(stage)
    step(stage, 0)
    return true
end

function Art.Work(frame, on)
    if stages[frame] then
        stages[frame].busy = on
    end
end

function Art.Strike(frame)
    local stage = stages[frame]
    if stage and stage.on and not stage.leaving and API.MotionOn() then
        stage.act.hit = 0
        ACTS[stage.scene].strike(stage.act)
    end
end

function Art.End(frame, snap)
    local stage = stages[frame]
    if stage and stage.on then
        stage.busy, stage.leaving = false, true
        if snap or not API.MotionOn() or not stage.root:IsVisible() then
            drop(stage)
        end
    end
end

function Art.Drop(frame)
    if stages[frame] then
        drop(stages[frame])
    end
end

function Art.On(frame)
    return stages[frame] ~= nil and stages[frame].on == true
end
function Art.Veiled(frame)
    return stages[frame] ~= nil and stages[frame].veiled == true
end
Art.LEVEL = LEVEL
Art.OVER = 5 -- and this many levels of ours lie above it

-- A layer of Scenes.lua's on our art keeps its place among ours: just before DaylightUI's pieces.
function Art.Carry(frame, layer)
    local stage = stages[frame]
    if not stage or not stage.on then
        return
    end
    local list = stage.act.sheets
    for i = 1, #list do
        if list[i] == layer then
            return
        end
    end
    layer.depth, layer.near = 0, true
    list[#list + 1] = layer
end

-- After a change of the strength, the height or the level.
function Art.Settle(frame, strength)
    local stage = stages[frame]
    if stage and stage.on then
        stage.strength = strength
        levels(stage)
    end
end

local UP = { forge = 0.92, brew = 0.92, workshop = 0.5, sewing = 0.6, campfire = 0.55 }
function Art.Holder(frame)
    local stage = stages[frame]
    if stage and stage.on then
        local b = BENCHES[stage.scene]
        return stage.root, b and max(0, b.high * UP[stage.scene] - 0.095) * stage.h or 0
    end
end
