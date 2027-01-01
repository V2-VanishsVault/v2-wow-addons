-- The decorations of the cast bar by school (docs/plan/cast-schools.md, ADR-0182, ADR-0195): quiet and photoreal.
-- Flames, smoke, a vine and a thread of light wind round the bar like a ribbon round a stick, runes go round it, ice
-- sits at its corners, an arc or a glint crosses it now and then. Which spell gets which is not decided here.
--
--   ns.CastArt.SCHOOLS                 the ids: "fire", "frost", "arcane", "shadow", "holy", "nature", "lightning",
--                                      "physical"
--   local art = ns.CastArt.New(host)   host = a frame that lies just over the bar: same place, same size
--   art:Levels(rim, front, back)       the frame levels of its three depths: over the bar's border (the art takes this
--                                      one and the next), between the fill and the words, and below the border
--   art:Inside(texture)                a texture of the bar that follows its fill, for the faint pattern within.
--                                      nil takes it back
--   art:Lay(wide, tall, slopeLeft, slopeRight)
--                                      the bar's size in units of host. slope = how far that end's upper corner is in,
--                                      in heights of the bar (0 to 0.3; below 0 its lower corner is in)
--   art:Way(left, right, back, first, last)
--                                      where the bar's fill runs, when not over all of it from the left: how much a
--                                      spell icon takes at each end, back = it runs from right to left. first, last =
--                                      how far the fill itself stays from each end, when that is more: the border's
--                                      line. Before Lay, which puts it to use
--   art:Show(school, stops, amount)    begins anew with that school, or hides all for a school without art. stops = the
--                                      colors as Tints.Stops gives them, in any order; amount = strength, 0 to 1
--   art:Step(elapsed, share)           one frame of the game. share = how far the cast is, 0 to 1; a channel
--                                      counts down
--   art:Rest(share)                    instead of Step while motion is off: all of it, full-grown and still. Only the
--                                      pattern within the fill goes by share, for the game pulls it along with the fill
--   art:Hide()                         at once. To fade it, fade host
--   art.frame                          the frame over the border; no frame of ours takes the mouse
--
-- How it goes round the bar: what is drawn is cut by frames that clip. The part that crosses the front lies under the
-- words, the part on the border's line lies high, and both are the same piece at the same place, so no seam shows. What
-- is behind the bar is not drawn, and what stands out behind it lies below the border. So nothing depends on how
-- see-through the bar's ground is.
--
-- The budget of ADR-0195 is measured by scripts/cast-art.test.ts, with these pieces and their pictures: a change here
-- that reaches too far or covers too much fails there. Step makes no table, function or string once the pieces are
-- made. Nothing here asks the game anything. The files are cut by tools/cast-bar-art/build.ts, which has the same
-- numbers of rows.
local _, ns = ...
if not ns.me then
    return
end

local CastArt = { SCHOOLS = { "fire", "frost", "arcane", "shadow", "holy", "nature", "lightning", "physical" } }
ns.CastArt = CastArt

local min, max, floor, ceil, abs = math.min, math.max, math.floor, math.ceil, math.abs
local sin, cos, sqrt, pi = math.sin, math.cos, math.sqrt, math.pi

local BAR = 27 -- units: the height of the bar all sizes here are meant for
local LEAST, MOST = 0.45, 1.3 -- how much smaller and larger the pieces get with the bar
local FADE = 0.22 -- seconds until a decoration is there
local LONGEST = 0.1 -- seconds: a longer frame of the game counts as this
local REST = 90 -- steps that Rest runs through to get a full picture
local LINE = 0.1 -- heights of the bar: as much of each edge as the border's line may take
local PAST = 80 -- units: the clipping frames are this much larger than the bar
local PARTS = 12 -- pieces of one turn of a strand, when it has no number of its own; half of them cross the front
local ROWS = { fire = 64, smoke = 32, vine = 1, thread = 2, arc = 2, inside = 8 } -- pictures below one another
local LICK = { rows = 4, frames = 16 } -- lick.png: single tongues of flame, and the pictures of each

local function clamp(v, low, high)
    return v < low and low or v > high and high or v
end

local function smooth(v)
    v = clamp(v, 0, 1)
    return v * v * (3 - 2 * v)
end

-- ---------------------------------------------------------------------------------------------
-- Pieces
-- ---------------------------------------------------------------------------------------------

-- The depths of the bar. Each is a frame that clips, with a canvas in it that has the bar's own places.
local FRONT, TOP, FOOT, BACK_TOP, BACK_FOOT = 1, 2, 3, 4, 5

-- What every school has: its edges, its colors and its own row of chances, so that it needs no math.random and looks
-- the same each time.
local Set = {}
Set.__index = Set

function Set:Chance()
    self.seed = self.seed * 16807 % 2147483647
    return self.seed / 2147483647
end

-- Textures of one file, taken anew in every frame of the game. loose = sparks and the like, which may fly further.
function Set:Pool(name, level, add, loose)
    local pool = { file = name, level = level, add = add, loose = loose, used = {}, seen = {} }
    for zone = FRONT, BACK_FOOT do
        pool[zone], pool.used[zone], pool.seen[zone] = {}, 0, 0
    end
    self.pools[#self.pools + 1] = pool
    return pool
end

local function take(set, pool, zone)
    local i = pool.used[zone] + 1
    pool.used[zone] = i
    local t = pool[zone][i]
    if not t then
        local name = pool.file
        t = set.zones[zone]:CreateTexture(nil, "ARTWORK", nil, pool.level)
        t:SetTexture(
            ns.Texture(string.find(name, "/", 1, true) and name or "castbar/" .. name, "png"),
            "REPEAT",
            "CLAMP"
        )
        t:SetBlendMode(pool.add and "ADD" or "BLEND")
        t:SetSnapToPixelGrid(false)
        t:SetTexelSnappingBias(0)
        t.loose = pool.loose
        pool[zone][i] = t
    end
    if i > pool.seen[zone] then
        t:Show()
        pool.seen[zone] = i
    end
    return t
end

local function sweep(set)
    for p = 1, #set.pools do
        local pool = set.pools[p]
        for zone = FRONT, BACK_FOOT do
            for i = pool.used[zone] + 1, pool.seen[zone] do
                pool[zone][i]:Hide()
            end
            pool.seen[zone], pool.used[zone] = pool.used[zone], 0
        end
    end
end

-- The color and the strength at the left and the right side of the next piece. The game reads them at once.
local leftColor, rightColor = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1)
local function ink(c, color, shade, alpha)
    c.r, c.g, c.b, c.a = min(1, color[1] * shade), min(1, color[2] * shade), min(1, color[3] * shade), alpha
end

-- A piece with four corners (upper left, lower left, upper right, lower right) and a part of its picture. Neighbors in
-- a strand have two corners in common, so they meet.
local function lay(set, pool, zone, ax, ay, bx, by, cx, cy, dx, dy, l, r, top, foot)
    local t = take(set, pool, zone)
    local x, y = (ax + bx + cx + dx) / 4, (ay + by + cy + dy) / 4
    local w, h = max(0.5, (cx + dx - ax - bx) / 2), max(0.5, (ay + cy - by - dy) / 2)
    t:SetPoint("CENTER", set.zones[zone], "BOTTOMLEFT", x, y)
    t:SetSize(w, h)
    w, h = w / 2, h / 2
    t:SetVertexOffset(1, ax - x + w, ay - y - h)
    t:SetVertexOffset(2, bx - x + w, by - y + h)
    t:SetVertexOffset(3, cx - x - w, cy - y - h)
    t:SetVertexOffset(4, dx - x - w, dy - y + h)
    t:SetTexCoord(l, r, top, foot)
    t:SetGradient("HORIZONTAL", leftColor, rightColor)
end

-- The same in each depth that it touches. behind = it lies on the far side of the bar.
local function put(set, pool, behind, ax, ay, bx, by, cx, cy, dx, dy, ...)
    if leftColor.a < 0.004 and rightColor.a < 0.004 then
        return
    end
    local low, high = min(ay, by, cy, dy), max(ay, by, cy, dy)
    if behind then
        if high > set.tall then
            lay(set, pool, BACK_TOP, ax, ay, bx, by, cx, cy, dx, dy, ...)
        end
        if low < 0 then
            lay(set, pool, BACK_FOOT, ax, ay, bx, by, cx, cy, dx, dy, ...)
        end
        return
    end
    local line = LINE * set.tall
    if low < set.tall - line and high > line then
        lay(set, pool, FRONT, ax, ay, bx, by, cx, cy, dx, dy, ...)
    end
    if high > set.tall - line then
        lay(set, pool, TOP, ax, ay, bx, by, cx, cy, dx, dy, ...)
    end
    if low < line then
        lay(set, pool, FOOT, ax, ay, bx, by, cx, cy, dx, dy, ...)
    end
end

-- A piece of w x h in one color, turned round its middle against the clock.
local function spot(set, pool, x, y, w, h, angle, color, shade, alpha, l, r, top, foot, behind)
    ink(leftColor, color, shade, alpha)
    ink(rightColor, color, shade, alpha)
    w, h = w / 2, h / 2
    local c, s = cos(angle), sin(angle)
    local wx, wy, hx, hy = w * c, w * s, -h * s, h * c
    put(
        set,
        pool,
        behind,
        x - wx + hx,
        y - wy + hy,
        x - wx - hx,
        y - wy - hy,
        x + wx + hx,
        y + wy + hy,
        x + wx - hx,
        y + wy - hy,
        l or 0,
        r or 1,
        top or 0,
        foot or 1
    )
end

-- ---------------------------------------------------------------------------------------------
-- Strands
-- ---------------------------------------------------------------------------------------------

-- A strand that winds round the bar. o: long = how many units its picture is long, up and down = how far its picture
-- reaches from its middle, lit = how dark it gets behind, thin = how thin, sway = how far it moves up and down by
-- itself. layers = { pool, role, strength, row, grow, drop }: grow = how much larger than the strand, drop = how far
-- below it, for a dark rim or a shadow, which only the part in front has.
local function newStrand(rows, o, layers)
    o.rows, o.layers, o.parts = rows, layers, o.parts or PARTS
    o.at = {}
    for i = 0, o.parts - 1 do
        o.at[i] = {}
    end
    return o
end

-- Its way: pitch = units along the bar for one turn, over and under = how far its middle stands out over the edges.
-- There it goes from before the bar to behind it: it must be clear of the border by then, or one would see it cut off.
function Set:Bend(strand, pitch, over, under)
    local k, tall = self.k, self.tall
    strand.top, strand.foot = tall / 2 + over * k, tall / 2 + (under or over) * k
    local parts = strand.parts
    strand.step, strand.pitch = pitch / parts, pitch
    local run = pitch / (2 * pi)
    local way = 0
    for i = 0, parts - 1 do
        local p = strand.at[i]
        local angle = i / parts * 2 * pi
        local near, c = sin(angle), cos(angle) -- near: 1 = nearest to the eye, -1 = behind
        local far = c > 0 and strand.top or strand.foot
        local fall = -(strand.top + strand.foot) / 2 * near
        local long = sqrt(run * run + fall * fall)
        p.y, p.way, p.near = tall / 2 + far * c, way, near
        p.nx, p.ny = -fall / long, run / long -- what points up from the strand
        p.size = (1 - strand.thin * (1 - near) / 2) * k
        p.shade = 1 - strand.lit * (1 - near) / 2
        way = way + long * 2 * pi / parts
    end
    strand.way = way -- once round
end

-- How far a strand that sways is from its place.
function Set:Sway(strand, x)
    return strand.sway and not self.still and strand.sway * self.k * sin(self.t * 0.9 + x / (17 * self.k)) or 0
end

local function windowed(x, from, to, soft, softEnd)
    return smooth((x - from) / soft) * smooth((to - x) / softEnd)
end

-- Draws what of it lies between two places on the bar. x0 = where a turn starts, flow = how far its picture has moved
-- along it, in units. wave(set, strand, way, x) says how strong it is there. tip = it gets thinner instead of fainter
-- over this much at the end where it grows.
function Set:Wind(strand, x0, flow, from, to, soft, softEnd, strength, wave, number, tip)
    local step, dir, k, parts = strand.step, self.dir, self.k, strand.parts
    local long, rows = strand.long * k, strand.rows
    if to <= from or strength <= 0 then
        return
    end
    -- Early in a cast there is little of it, which is to be seen all the same.
    if not tip then
        soft, softEnd = min(soft, (to - from) * 0.18), min(softEnd, (to - from) * 0.18)
    end
    -- Always from left to right. A turn goes the way of the cast.
    local first, last = floor((from - x0) / step), ceil((to - x0) / step)
    local ax, ay, anx, any, aSize, aStrong, aShade, aWay, aNear
    for i = first, last do
        local n = dir > 0 and i or -i
        local p = strand.at[n % parts]
        local x = x0 + i * step
        local way = floor(n / parts) * strand.way + p.way
        local size = p.size
        local strong = strength * windowed(x, from, to, soft, softEnd)
        if tip then
            strong = strength * clamp((dir > 0 and to - x or x - from) / 2, 0, 1)
            size = size * (0.35 + 0.65 * clamp((dir > 0 and to - x or x - from) / tip, 0, 1))
        end
        if wave then
            strong = strong * wave(self, strand, way, x)
        end
        local y = p.y + self:Sway(strand, x)
        local nx, ny = p.nx * dir, p.ny
        if i > first then
            -- The piece between two points belongs to the front when its middle does.
            local behind = (dir > 0 and n - 1 or n) % parts >= parts / 2
            for j = 1, #strand.layers do
                local layer = strand.layers[j]
                local grow, drop = layer.grow, (layer.drop or 0) * k
                if not (behind and (grow or layer.drop)) then
                    local color = self.colors[layer.role]
                    local a, b = aStrong * layer.strength, strong * layer.strength
                    if grow or layer.drop then
                        a, b = a * max(0, aNear), b * max(0, p.near) -- gone where the strand goes behind the bar
                    end
                    ink(leftColor, color, aShade, a)
                    ink(rightColor, color, p.shade, b)
                    local row, trim = layer.row or number or 0, strand.trim or 0
                    local up, down = strand.up * (grow or 1), strand.down * (grow or 1)
                    put(
                        self,
                        layer.pool,
                        behind,
                        ax + anx * up * aSize,
                        ay + any * up * aSize - drop,
                        ax - anx * down * aSize,
                        ay - any * down * aSize - drop,
                        x + nx * up * size,
                        y + ny * up * size - drop,
                        x - nx * down * size,
                        y - ny * down * size - drop,
                        (aWay + flow) / long,
                        (way + flow) / long,
                        (row + 0.01 + trim) / rows,
                        (row + 0.99 - trim) / rows
                    )
                end
            end
        end
        ax, ay, anx, any, aSize, aStrong, aShade, aWay, aNear = x, y, nx, ny, size, strong, p.shade, way, p.near
    end
end

-- ---------------------------------------------------------------------------------------------
-- Small things that fly
-- ---------------------------------------------------------------------------------------------

-- born(set, p) sets where one begins (x, y), how fast it goes (vx, vy), its size, life and strength a. Each lives as
-- long as it likes, waits a while and is then born again.
function Set:Swarm(count, pool, role, born)
    local list = { born = born, pool = pool, role = role }
    for i = 1, count do
        list[i] = { i = i }
    end
    self.swarms[#self.swarms + 1] = list
    return list
end

local function quiet(set)
    for _, list in ipairs(set.swarms) do
        for _, p in ipairs(list) do
            p.age, p.life, p.waits = 0, 0.1 + 0.9 * set:Chance(), true
        end
    end
end

function Set:Fly(list, dt)
    local color = self.colors[list.role]
    for i = 1, #list do
        local p = list[i]
        p.age = p.age + dt
        if p.age >= p.life then
            p.age = 0
            if p.waits then
                p.waits = false
                p.sway, p.fall, p.spin, p.l, p.r = 0, 0, 0, 0, 1
                list.born(self, p)
            else
                p.waits, p.life = true, (list.rest or 0.6) * (0.3 + self:Chance())
            end
        end
        if not p.waits then
            local part = p.age / p.life
            p.vy = p.vy - p.fall * dt
            p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
            local a = p.a * min(1, part * 5) * (1 - part * part)
            local x = p.x + p.sway * sin(p.age * 3 + i)
            spot(self, list.pool, x, p.y, p.size, p.size, p.spin * p.age, color, 1, a, p.l, p.r)
        end
    end
end

-- Where the cast is: at the end of the bar's fill. edge.dir = 1 when it runs to the right, else -1. The fill's end is
-- upright and runs from one end of the bar to the other, also when those are slanted: there an edge is shorter.
local function at(edge, share)
    return edge.start + edge.run * share
end

-- The same, but on that edge.
local function on(edge, share)
    return clamp(at(edge, share), edge.from, edge.to)
end

-- Somewhere behind the end of the fill, near it more often than far, and always over the fill.
local function trail(set, edge, far)
    local x = at(edge, set.share) - edge.dir * min(far * set.k, abs(edge.run) * set.share) * set:Chance() ^ 1.5
    return clamp(x, edge.from, edge.to)
end

-- The part of the bar behind the end of the fill where strands may be: not past the slanted ends.
local function reach(set, back, ahead)
    local head = at(set.edges[1], set.share)
    local from, to = head - back, head + ahead
    if set.dir < 0 then
        from, to = head - ahead, head + back
    end
    return max(from, set.from), min(to, set.to), head
end

-- The end of the fill, lit: a fine line, and a little light behind it. It ties the decoration to the cast.
local function lead(set, strength)
    local edge, k, tall = set.edges[1], set.k, set.tall
    local x = at(edge, set.share)
    if set.share < 0.01 or set.share > 0.995 then
        return
    end
    -- At a slanted end only as much of it as the bar is tall there.
    local low, high = 1.2, tall - 1.2 -- between the border's lines
    local top, foot = set.edges[1], set.edges[2]
    for side = 1, 2 do
        local up, down = side == 1 and top.from or -top.to, side == 1 and foot.from or -foot.to
        local here = side == 1 and x or -x
        if here < max(up, down) and up ~= down then
            local part = clamp((here - down) / (up - down), 0, 1) * tall
            if up > down then
                high = min(high, part)
            else
                low = max(low, part)
            end
        end
    end
    if high - low < 2 then
        return
    end
    local pool, back = set.edgeLight, -edge.dir
    local role = set.colors.light
    for i = 1, 2 do
        -- The middle of a round glow, pulled up: soft to both sides, and as strong above as below.
        local wide, past = (i == 1 and 7 or 1.5) * k, (i == 1 and 0 or 0.5) * k
        local a = strength * (i == 1 and 0.34 or 0.7)
        local x0, x1 = x + back * wide, x - back * past
        local l, r = 0, i == 1 and 0.5 or 1
        if x0 > x1 then
            x0, x1, l, r = x1, x0, r, l
        end
        ink(leftColor, role, 1, a)
        ink(rightColor, role, 1, a)
        lay(set, pool, FRONT, x0, high, x0, low, x1, high, x1, low, l, r, 0.47, 0.53) -- never on a border
    end
end

-- id -> { make, lay, step, inside, drift, lead }: functions of a set; how strong the pattern in the fill is, how fast
-- it moves, in units a second, and how bright the end of the fill is
local SCHOOL = {}

-- ---------------------------------------------------------------------------------------------
-- Fire: a strand of flame that goes round, burns through and closes again
-- ---------------------------------------------------------------------------------------------

local function flicker(set, strand, way)
    local t = set.t
    local v = 0.72 + 0.5 * sin(way / 23 + t * 1.3 + strand.turn) + 0.3 * sin(way / 9.1 - t * 2.3 + strand.turn * 2)
    return 0.3 + 0.7 * smooth(v)
end

-- Single tongues on the two edges near the end of the fill. Each rises, bends back, breaks off and is gone, and the
-- next one comes at another place.
local function licks(set, dt)
    local k = set.k
    for i = 1, 2 do
        local one, edge = set.licks[i], set.edges[i]
        one.age = one.age + dt
        if one.age >= one.life + one.rest or not one.x then
            one.age = one.x and 0 or (i - 1) * 0.3
            one.life, one.rest = 0.62 + 0.3 * set:Chance(), 0.06 + 0.25 * set:Chance()
            one.x = trail(set, edge, 62)
            one.row, one.size = floor(set:Chance() * LICK.rows), 0.85 + 0.2 * set:Chance()
            one.flip = set:Chance() < 0.3
        end
        local part = one.age / one.life
        if set.still then
            part = i == 1 and 0.6 or 0.45
        end
        if part < 1 and set.share > 0.03 and min(abs(one.x - edge.from), abs(one.x - edge.to)) > 3 * k then
            local picture = floor(part * LICK.frames)
            local w, h = 9.6 * one.size * k, (i == 1 and 9.4 or 8.4) * one.size * k
            local a = min(1, part * 7) * min(1, (1 - part) * 5)
            local l, r = (picture + 0.02) / LICK.frames, (picture + 0.98) / LICK.frames
            -- In the film they bend to the left: back, when the cast goes to the right.
            if (edge.dir < 0) ~= one.flip then
                l, r = r, l
            end
            local top, foot = (one.row + 0.02) / LICK.rows / 2, (one.row + 0.98) / LICK.rows / 2
            local y = edge.y + edge.way * (h / 2 - 2 * k) -- its foot lies on the border
            for layer = 1, 2 do
                local from, to = top + (layer - 1) / 2, foot + (layer - 1) / 2
                if edge.way < 0 then
                    from, to = to, from
                end
                local color = layer == 1 and set.colors.flame or set.colors.hot
                spot(
                    set,
                    layer == 1 and set.lick or set.lickCore,
                    one.x,
                    y,
                    w,
                    h,
                    0,
                    color,
                    1,
                    layer == 1 and a or 0.8 * a,
                    l,
                    r,
                    from,
                    to
                )
            end
        end
    end
end

SCHOOL.fire = {
    inside = 0.13,
    drift = 9,
    lead = 1,
    make = function(set)
        local rim, body, core = set:Pool("fire", 0), set:Pool("fire", 1), set:Pool("fire-core", 2, true)
        local flame = { pool = body, role = "flame", strength = 1 }
        local hot = { pool = core, role = "hot", strength = 0.95 }
        local dark = { pool = rim, role = "deep", strength = 0.5, grow = 1.3, drop = 0.5 }
        set.flames = {}
        for i = 1, 2 do
            set.flames[i] = newStrand(
                ROWS.fire,
                { long = 196, up = i == 1 and 7.7 or 6.7, down = i == 1 and 4.3 or 3.7, lit = 0.3, thin = 0.5 },
                i == 1 and { dark, flame, hot } or { flame, hot }
            )
            set.flames[i].turn = i * 2.1
        end
        set.lick, set.lickCore = set:Pool("lick", 1), set:Pool("lick", 2, true)
        set.licks = { {}, {} }
        set.sparks = set:Swarm(4, set:Pool("cursor/glow", 3, false, true), "light", function(one, p)
            local edge = one.edges[p.i % 4 == 0 and 2 or 1]
            local k = one.k
            p.x, p.y = trail(one, edge, 46), edge.y + edge.way * 2 * k
            p.vx, p.vy = edge.dir * (one:Chance() - 0.6) * 16 * k, edge.way * (6.5 + 6.5 * one:Chance()) * k
            p.sway, p.size = 1.6 * k, (1.7 + 1.1 * one:Chance()) * k
            p.life, p.a = 0.5 + 0.4 * one:Chance(), 1
        end)
    end,
    lay = function(set)
        set:Bend(set.flames[1], 116 * set.k, 1.7, 3.4)
        set:Bend(set.flames[2], 92 * set.k, 1.5, 2.9)
        for _, one in ipairs(set.licks) do
            one.age, one.life, one.rest, one.x = 0, 0, 0, nil
        end
    end,
    step = function(set, t, dt)
        local k = set.k
        local picture = floor(t * 24)
        local from, to = reach(set, 150 * k, 7 * k)
        local x0 = set.edges[1].start + set.dir * (15 * t - 12) * k
        set:Wind(set.flames[1], x0, -t * 9 * k, from, to, 30 * k, 12 * k, 1, flicker, picture % ROWS.fire)
        from, to = reach(set, 66 * k, 2 * k)
        x0 = set.edges[1].start + set.dir * (21 * t + 47) * k
        set:Wind(set.flames[2], x0, 77 * k, from, to, 26 * k, 10 * k, 0.75, flicker, (picture + 29) % ROWS.fire)
        licks(set, dt)
        set:Fly(set.sparks, dt)
    end,
}

-- ---------------------------------------------------------------------------------------------
-- Shadow: one slow wisp of smoke
-- ---------------------------------------------------------------------------------------------

local function creep(set, strand, way)
    return 0.55 + 0.45 * smooth(0.6 + 0.6 * sin(way / 31 - set.t * 0.7 + strand.turn))
end

SCHOOL.shadow = {
    inside = 0.1,
    drift = -5,
    lead = 0.7,
    make = function(set)
        local bed, body = set:Pool("smoke", 1), set:Pool("smoke", 2)
        set.wisp = newStrand(ROWS.smoke, { long = 118, up = 5.2, down = 4.6, lit = 0.5, thin = 0.5, turn = 2.6 }, {
            { pool = bed, role = "dark", strength = 0.6, grow = 1.12, drop = 1 },
            { pool = body, role = "silk", strength = 1 },
        })
    end,
    lay = function(set)
        set:Bend(set.wisp, 124 * set.k, 2.9, 2.9)
    end,
    step = function(set, t)
        local k = set.k
        local from, to = reach(set, 200 * k, 9 * k)
        local x0 = set.edges[1].start + set.dir * (12 * t - 16) * k
        set:Wind(set.wisp, x0, t * 5 * k, from, to, 36 * k, 16 * k, 1, creep, floor(t * 12) % ROWS.smoke)
    end,
}

-- ---------------------------------------------------------------------------------------------
-- Frost: ice at the corners, rime that creeps over the front from there
-- ---------------------------------------------------------------------------------------------

-- From the corner inwards: how far, how large, which picture, when it grows and how it leans outwards.
local CRYSTALS = {
    { far = 5.6, size = 9, cell = 0, from = -0.5, lean = 0.1 },
    { far = 14, size = 6.6, cell = 2, from = 0.15, lean = -0.1 },
}
local ICICLES = {
    { far = 4, size = 9.8, cell = 5, from = -0.4, lean = 0 },
    { far = 10.5, size = 7.5, cell = 7, from = 0.15, lean = 0 },
}

SCHOOL.frost = {
    inside = 0.12,
    drift = 0,
    lead = 0.8,
    make = function(set)
        set.ice, set.rime = set:Pool("ice", 1), set:Pool("rime", 0)
        set.glint = set:Pool("glint", 3)
        set.flakes = set:Swarm(4, set:Pool("weather/flakes", 2, false, true), "ice", function(one, p)
            local edge = one.edges[2]
            local k = one.k
            local far = (8 + 34 * one:Chance()) * k
            p.x = p.i % 2 == 0 and edge.from + far or edge.to - far
            p.y, p.vx, p.vy = -1.5 * k, (one:Chance() - 0.5) * 4 * k, -(2.5 + 2 * one:Chance()) * k
            p.sway, p.size, p.spin = 1.4 * k, (2 + 1.2 * one:Chance()) * k, 0.8
            p.life, p.a, p.l = 1.4 + one:Chance(), 0.9, floor(one:Chance() * 3) / 4
            p.r = p.l + 0.25
        end)
    end,
    lay = function() end,
    step = function(set, t, dt, share)
        local k, color = set.k, set.colors.ice
        for i = 1, 2 do
            local edge = set.edges[i]
            for side = -1, 1, 2 do
                local corner = side < 0 and edge.from or edge.to
                for n, one in ipairs(i == 1 and CRYSTALS or ICICLES) do
                    -- No corner is like the next: the far side has other pictures, a little smaller.
                    local cell = (one.cell + (side > 0 and 1 or 0)) % 4 + (i == 1 and 0 or 4)
                    local grown = smooth((share - one.from) / 0.55)
                    local size = one.size * (side > 0 and 0.92 or 1) * (0.35 + 0.65 * grown) * k
                    local l, r = cell / 8 + 0.002, (cell + 1) / 8 - 0.002
                    if (n + i) % 2 == 0 then
                        l, r = r, l
                    end
                    -- The foot of a crystal and the root of an icicle lie over the bar's line.
                    local y = i == 1 and edge.y - 0.15 * size + size / 2 or edge.y + 0.2 * size - size / 2
                    local x, lean, a = corner - side * one.far * k, -side * one.lean, min(1, grown * 4)
                    -- Its body has the deeper blue, the light on it is nearly white.
                    spot(set, set.ice, x, y, size, size, lean, set.colors.cold, 1, a, l, r, 0.004, 0.496)
                    spot(set, set.ice, x, y, size, size, lean, color, 1, a, l, r, 0.504, 0.996)
                end
            end
        end
        -- It creeps in a little while the cast goes on. Its outer side follows a slanted end, and where the time
        -- stands hardly any is left of it.
        local wide, most = (13 + 11 * smooth(share)) * k, 0.6 * smooth(0.35 + share)
        local top, foot, tall = set.edges[1], set.edges[2], set.tall
        color = set.colors.silk
        ink(leftColor, color, 1, most)
        ink(rightColor, color, 1, most * 0.3)
        local a, b = max(top.from, set.past), max(foot.from, set.past)
        put(set, set.rime, false, a, tall, b, 0, a + wide, tall, b + wide, 0, 0.01, 0.99, 0, 1)
        color = set.colors.rime -- on the dark part of the bar white would be gray
        ink(leftColor, color, 1, most * 0.3)
        ink(rightColor, color, 1, most)
        a, b = min(top.to, set.wide - set.short), min(foot.to, set.wide - set.short)
        put(set, set.rime, false, a - wide, tall, b - wide, 0, a, tall, b, 0, 0.99, 0.01, 1, 0)
        -- Now and then light runs along the facet of a large crystal.
        local now = set.still and 0.25 or (t + 1.6) % 2.3
        if now < 0.5 then
            local side = floor((t + 1.6) / 2.3) % 2 == 0 and -1 or 1
            local corner = (side < 0 and top.from or top.to) - side * (5.4 + 2 * now) * k
            local one = corner + side * 0.6 * k
            spot(
                set,
                set.glint,
                one,
                tall + (2.6 + 5 * now) * k,
                5 * k,
                1.9 * k,
                1.15,
                set.colors.hot,
                1,
                sin(now * 2 * pi)
            )
        end
        set:Fly(set.flakes, dt)
    end,
}

-- ---------------------------------------------------------------------------------------------
-- Arcane: runes on a ring that no one sees
-- ---------------------------------------------------------------------------------------------

local RUNES = 7
local ORDER = { 4, 2, 6, 5, 1, 7, 3 } -- which letter each of them is

SCHOOL.arcane = {
    inside = 0.13,
    drift = 7,
    lead = 1,
    make = function(set)
        set.glow, set.ink = set:Pool("runes", 1), set:Pool("runes", 2)
        set.dust = set:Swarm(3, set:Pool("cursor/glow", 3, false, true), "light", function(one, p)
            local edge = one.edges[p.i % 2 + 1]
            local from, to = reach(one, 130 * one.k, 20 * one.k)
            local k = one.k
            p.x, p.y = from + (to - from) * one:Chance(), edge.y + edge.way * (2 + 5 * one:Chance()) * k
            p.vx, p.vy, p.sway = edge.way * edge.dir * 6 * k, edge.way * 2 * k, 1.2 * k
            p.size, p.life, p.a = (1.3 + one:Chance()) * k, 0.8 + 0.7 * one:Chance(), 0.9
        end)
    end,
    lay = function() end,
    -- Along the top they go with the cast, over the front at its end, back along the bottom, and up behind the bar.
    step = function(set, t, dt)
        local k, tall = set.k, set.tall
        local from, to = reach(set, 190 * k, 0)
        -- The front of the ring lies over the fill, a little behind its end.
        local wide = max(22 * k, (to - from) / 2 - 7 * k)
        local middle = set.dir > 0 and to - wide - 8 * k or from + wide + 8 * k
        local far = tall / 2 + 3.7 * k
        for i = 1, RUNES do
            -- Not evenly apart, so that it is no row.
            local turn = (i + 0.2 * sin(i * 5)) / RUNES - t * 0.2
            local angle = turn * 2 * pi
            local c, s = cos(angle), sin(angle)
            local flat = (s < 0 and -1 or 1) * abs(s) ^ 0.55
            local x, y = middle + set.dir * wide * c, tall / 2 + far * flat
            -- Each is out or to be read: it goes out before it gets behind the bar, and now and then by itself. Few
            -- stand in a short fill.
            local lit = smooth(1.7 + 1.9 * sin(t * (0.8 + 0.13 * i) + i * 2.4))
                * smooth((to - from) / (16 * k) - i * 0.55 + 0.4)
                * (c < 0 and smooth((abs(s) - 0.9) / 0.07) or 1)
                * smooth((x - set.from) / (5 * k))
                * smooth((set.to - x) / (5 * k))
            if lit > 0.01 then
                -- The nearest, over the front, is the largest and the brightest.
                local near = max(0, c) * smooth((1 - abs(flat)) * 3)
                local size = (8.6 + 2.4 * near) * k
                local cell = ORDER[i]
                local l, r = cell / 8 + 0.002, (cell + 1) / 8 - 0.002
                local shade, lean = 0.8 + 0.2 * near, 0.1 * sin(t * 1.1 + i)
                local a = lit * (0.85 + 0.15 * near)
                spot(set, set.glow, x, y, size, size, lean, set.colors.mid, shade, a * 0.9, l, r, 0.502, 0.998)
                spot(set, set.ink, x, y, size, size, lean, set.colors.hot, shade, a, l, r, 0.002, 0.498)
            end
        end
        set:Fly(set.dust, dt)
    end,
}

-- ---------------------------------------------------------------------------------------------
-- Holy: a thread of light, and motes that rise
-- ---------------------------------------------------------------------------------------------

local function gleam(set, _, way)
    return 0.3 + 0.7 * smooth(0.5 + 0.6 * sin(way / 27 - set.t * 1.9))
end

SCHOOL.holy = {
    inside = 0.1,
    drift = 6,
    lead = 0.8,
    make = function(set)
        local body, core = set:Pool("thread", 1), set:Pool("thread", 2, true)
        set.thread = newStrand(ROWS.thread, { long = 200, up = 6.8, down = 6.8, lit = 0.6, thin = 0.65, parts = 18 }, {
            { pool = body, role = "mid", strength = 1, row = 0 },
            { pool = core, role = "hot", strength = 1, row = 1 },
        })
        set.motes = set:Swarm(4, set:Pool("cursor/glow", 3, false, true), "light", function(one, p)
            local edge = one.edges[1]
            local k = one.k
            p.x, p.y = trail(one, edge, 80), edge.y + k
            p.vx, p.vy = (one:Chance() - 0.5) * 2 * k, (4.5 + 2.5 * one:Chance()) * k
            p.sway, p.size = k, (2.2 + 0.7 * one:Chance()) * k
            p.life, p.a = 1.1 + 0.3 * one:Chance(), 1
        end)
    end,
    lay = function(set)
        set:Bend(set.thread, 138 * set.k, 2)
    end,
    step = function(set, t, dt)
        local k = set.k
        local from, to = reach(set, 200 * k, 8 * k)
        local x0 = set.edges[1].start + set.dir * 20 * k * t
        set:Wind(set.thread, x0, -t * 14 * k, from, to, 40 * k, 20 * k, 1, gleam)
        set:Fly(set.motes, dt)
    end,
}

-- ---------------------------------------------------------------------------------------------
-- Nature: a tendril that winds on as the fill grows, and leaves that unfold behind its tip
-- ---------------------------------------------------------------------------------------------

-- Where a leaf stands on a turn (0 = on top, 0.5 = at the foot, between them over the front), its size, its picture and
-- which way it leans.
local LEAVES = {
    { turn = 0.045, size = 7, cell = 0, lean = 0.6 },
    { turn = 0.3, size = 7.4, cell = 3, lean = -0.9 },
    { turn = 0.47, size = 7, cell = 6, lean = 2.5 },
    { turn = 0.93, size = 6.4, cell = 1, lean = -0.75 },
}

SCHOOL.nature = {
    inside = 0.1,
    drift = 0,
    lead = 0.7,
    make = function(set)
        local stem = set:Pool("vine", 1)
        set.vine = newStrand(
            ROWS.vine,
            { long = 215, up = 12.5, down = 12.5, lit = 0.45, thin = 0.35, sway = 0.5 },
            { { pool = stem, role = "leaf", strength = 1 } }
        )
        set.leaves = set:Pool("leaves", 2)
        set.pollen = set:Swarm(3, set:Pool("cursor/glow", 3, false, true), "light", function(one, p)
            local edge = one.edges[p.i % 2 + 1]
            local k = one.k
            p.x, p.y = at(edge, one.share * one:Chance()), edge.y + edge.way * (2 + 3 * one:Chance()) * k
            p.vx, p.vy = edge.dir * 3 * k, (one:Chance() - 0.3) * 3 * k
            p.sway, p.size = 2 * k, (1.2 + 0.9 * one:Chance()) * k
            p.life, p.a = 1.2 + one:Chance(), 0.85
        end)
    end,
    lay = function(set)
        set:Bend(set.vine, 98 * set.k, 2.2)
    end,
    step = function(set, t, dt, share)
        local k, vine, dir = set.k, set.vine, set.dir
        local edge = set.edges[1]
        local start = dir > 0 and max(edge.start, set.from) or min(edge.start, set.to)
        local tip = at(edge, share) + dir * 5 * k
        local from, to = max(set.from, min(start, tip)), min(set.to, max(start, tip))
        local x0 = start - dir * 0.28 * vine.pitch -- so that it does not cross the start of the spell's name
        set:Wind(vine, x0, 62 * k, from, to, 1, 1, 1, nil, nil, 26 * k)
        -- Leaves. Those at the foot and on top point away from the bar, those on the front along the stem.
        local turns = ceil(set.wide / vine.pitch) + 1
        for turn = 0, turns do
            for n = 1, #LEAVES do
                local one = LEAVES[n]
                local x = x0 + dir * (turn + one.turn) * vine.pitch
                local grown = clamp((tip - x) * dir / (24 * k), 0, 1)
                if grown > 0 and (x - start) * dir > 3 * k and x > set.from + 3 * k and x < set.to - 3 * k then
                    -- It springs open a little too far, and back.
                    local size = one.size * k * smooth(grown) * (1 + 0.5 * grown * (1 - grown))
                    local lean = one.lean + (1 - grown) * 0.8 + 0.07 * sin(t * (1.2 + 0.2 * n) + x * 0.05)
                    lean = -lean * dir
                    local c = cos(one.turn * 2 * pi)
                    local y = set.tall / 2 + (c > 0 and vine.top or vine.foot) * c + set:Sway(vine, x)
                    local cell = (one.cell + turn * 3) % 8
                    local l, r = cell / 8 + 0.004, (cell + 1) / 8 - 0.004
                    local behind = one.turn > 0.5
                    -- It turns round the foot of its stalk.
                    spot(
                        set,
                        set.leaves,
                        x - sin(lean) * size * 0.46,
                        y + cos(lean) * size * 0.46,
                        size,
                        size,
                        lean,
                        set.colors.leaf,
                        behind and 0.75 or 1,
                        1,
                        l,
                        r,
                        0,
                        1,
                        behind
                    )
                end
            end
        end
        set:Fly(set.pollen, dt)
    end,
}

-- ---------------------------------------------------------------------------------------------
-- Lightning: one thin arc now and then
-- ---------------------------------------------------------------------------------------------

SCHOOL.lightning = {
    inside = 0.1,
    drift = 16,
    lead = 0.9,
    make = function(set)
        local body, core = set:Pool("arc", 1), set:Pool("arc", 2, true)
        set.arc = newStrand(ROWS.arc, { long = 185, up = 8.4, down = 8.4, lit = 0.3, thin = 0.3, trim = 0.08 }, {
            { pool = body, role = "mid", strength = 1, row = 0 },
            { pool = core, role = "hot", strength = 1, row = 1 },
        })
        set.touch = set:Pool("cursor/glow", 4, false, true)
        set.sparks = set:Swarm(2, set:Pool("cursor/glow", 3, false, true), "light", function(one, p)
            local edge = one.edges[p.i]
            local k = one.k
            p.x, p.y = on(edge, one.share), edge.y
            p.vx, p.vy = (one:Chance() - 0.5) * 30 * k, edge.way * (14 + 12 * one:Chance()) * k
            p.size, p.life, p.a = (1.2 + 0.8 * one:Chance()) * k, 0.3, 1
        end)
        set.sparks.rest = 0.8
    end,
    lay = function(set)
        set.lasts, set.pause = 0, 0.12
    end,
    -- Each strike has its own way: most jump over the front, some only run along an edge, half round it.
    strike = function(set)
        local k = set.k
        set.long = 0.2 + 0.14 * set:Chance()
        set.lasts, set.pause = set.long, 0.28 + 0.32 * set:Chance()
        set:Bend(set.arc, (84 + 46 * set:Chance()) * k, 1.6)
        local pitch = set.arc.pitch
        local low, high = -0.1, 0.56
        if set:Chance() < 0.3 then
            low, high = -0.2, 0.2
        end
        local from, to = reach(set, 120 * k, 12 * k)
        local wide = (high - low) * pitch
        local free = max(0, to - from - wide)
        local x = set.dir > 0 and to - wide - free * set:Chance() or from + free * set:Chance()
        set.first, set.last = max(set.from, x), min(set.to, x + wide)
        set.x0 = set.dir > 0 and x - low * pitch or x + high * pitch
        set.flow = set:Chance() * 185 * k
        -- Where it first touches an edge: the upper one on its way to the front, for most of them.
        set.hit = set.x0 + set.dir * pitch * 0.07
        set.hit = (set.hit > set.first and set.hit < set.last) and set.hit or nil
    end,
    step = function(set, t, dt, share)
        set.lasts = set.lasts - dt
        if set.lasts <= 0 then
            set.pause = set.pause - dt
            if set.pause <= 0 or set.still then
                SCHOOL.lightning.strike(set)
            end
        end
        if set.lasts > 0 and share > 0.02 then
            local part = set.lasts / set.long
            -- Bright at once, once more when half is gone, then it dies.
            local a = smooth(part * 2.2) * (part > 0.42 and part < 0.56 and 0.35 or 1) * (0.85 + 0.15 * sin(t * 90))
            local jump = part < 0.5 and 31 * set.k or 0
            set:Wind(set.arc, set.x0, set.flow + jump, set.first, set.last, 9 * set.k, 9 * set.k, a)
            if set.hit then
                local size = (3 + 2 * part) * set.k
                spot(set, set.touch, set.hit, set.tall + 0.6 * set.k, size, size, 0, set.colors.hot, 1, a)
            end
            set.flash = part > 0.6 and 1.6 or 0 -- the web within lights up with it
        else
            set.flash = 0
        end
        set:Fly(set.sparks, dt)
    end,
}

-- ---------------------------------------------------------------------------------------------
-- Physical: a glint on steel, and a scratch of sparks
-- ---------------------------------------------------------------------------------------------

local EVERY = 2.4 -- seconds from one glint to the next
local SPARKS = 5 -- in one spray

SCHOOL.physical = {
    inside = 0.09,
    drift = 0,
    lead = 1,
    make = function(set)
        set.glint, set.shine = set:Pool("glint", 1), set:Pool("glint", 2, true)
        set.trace, set.fire = set:Pool("sparks", 3, false, true), set:Pool("sparks", 4, true, true)
        set.root = set:Pool("cursor/glow", 5, false, true)
        set.spray = {}
        for i = 1, SPARKS do
            set.spray[i] = {}
        end
    end,
    lay = function(set)
        set.age, set.waits, set.side = 9, 0, 2
    end,
    -- A spray from where the fill ends on an edge: backwards and out, as from a grindstone.
    strike = function(set)
        set.age, set.waits, set.side = 0, 0.05 + 0.25 * set:Chance(), set.side == 2 and 1 or 2
        -- Early in a cast there is little bar behind it, and they are not to fly off its end.
        local room = min(1, (abs(set.edges[1].run) * set.share / set.k + 4) / 42)
        for i = 1, SPARKS do
            local p = set.spray[i]
            -- Back along the bar, and out: those that fly far stay low.
            p.back, p.out = (6 + 21 * i + 16 * set:Chance()) * room, 42 - 6 * i + 6 * set:Chance()
            p.long = 5 + 5 * set:Chance()
            p.life, p.late = 0.34 + 0.16 * set:Chance(), 0.08 * set:Chance()
        end
    end,
    step = function(set, t, dt, share)
        local k, tall = set.k, set.tall
        local edge = set.edges[1]
        local head = at(edge, share)
        -- Along the top, then slanting over the front, then along the bottom, and only where the fill is.
        local low, high = max(set.from, min(edge.start, head)) + 9 * k, min(set.to, max(edge.start, head)) - 9 * k
        local now = set.still and 0.9 or (t + 0.1) % EVERY
        if high - low > 6 * k then
            for i = 1, 3 do
                local run = (now - (i - 1) * 0.55) / (i == 2 and 0.6 or 0.68)
                if run > 0 and run < 1 then
                    local a = sin(run * pi) ^ 0.7
                    local x = low + (high - low) * smooth(run)
                    if i == 2 then
                        -- Two streaks side by side, as light falls on a blade. Not where the time stands.
                        x = min(x, set.to - 32 * k)
                        for n = 0, 1 do
                            local w, h, b = tall * 1.15, (n == 0 and 5 or 2.6) * k, a * (n == 0 and 0.85 or 0.4)
                            spot(set, set.glint, x - n * 5 * k, tall / 2, w, h, 1.1, set.colors.hot, 1, b)
                        end
                    else
                        local y, w = i == 1 and tall or 0, min(30 * k, high - low)
                        x = i == 1 and x or low + high - x
                        spot(set, set.glint, x, y, w, 4.6 * k, 0, set.colors.light, 1, a)
                        spot(set, set.shine, x, y, w, 2.8 * k, 0, set.colors.hot, 1, a)
                    end
                end
            end
        end
        set.age = set.age + dt
        if share > 0.02 and (set.age > 0.5 + set.waits or set.still) then
            SCHOOL.physical.strike(set)
        end
        edge = set.edges[set.side]
        local x0, y0 = on(edge, share), edge.y
        if share < 0.02 then
            return
        end
        local age = set.still and 0.15 or set.age
        if age < 0.2 then
            local size, a = (4.4 - 9 * age) * k, 1 - age / 0.2
            spot(set, set.root, x0, y0, size, size, 0, set.colors.hot, 1, a)
        end
        for i = 1, SPARKS do
            local p = set.spray[i]
            local part = (age - (p.late or 0)) / (p.life or 1)
            if p.back and part > 0 and part < 1 then
                local time = part * p.life
                -- They slow down in the air and fall.
                local out = edge.way > 0 and p.out or -0.5 * p.out
                local far = time * (1 - 0.35 * part) * k
                local x, y = x0 - edge.dir * p.back * far, y0 + out * far - 34 * time * time * k
                local vx, vy = -edge.dir * p.back, out - 68 * time
                local long = min(p.long * k, far * (p.back + abs(out)) * 0.8 + 1.2 * k)
                local way = sqrt(vx * vx + vy * vy)
                vx, vy = vx / way * long / 2, vy / way * long / 2
                -- Always from its left end to its right one, so that no piece stands on its head.
                local angle, l, r = math.atan2(vy, vx), 0.01, 0.99
                if vx < 0 then
                    angle, l, r = math.atan2(-vy, -vx), r, l
                end
                local a, row = min(1, (1 - part) * 2.2), i % 4
                local top, foot = (row + 0.02) / 4, (row + 0.98) / 4
                spot(set, set.trace, x - vx, y - vy, long, 3.4 * k, angle, set.colors.ember, 1, a, l, r, top, foot)
                spot(set, set.fire, x - vx, y - vy, long, 2.3 * k, angle, set.colors.spark, 1, a, l, r, top, foot)
            end
        end
    end,
}

-- ---------------------------------------------------------------------------------------------
-- The art of one bar
-- ---------------------------------------------------------------------------------------------

local Art = {}
Art.__index = Art

local function light(r, g, b)
    return 0.3 * r + 0.59 * g + 0.11 * b
end

-- Towards white for to = 1, towards black for to = 0.
local function towards(color, r, g, b, to, part)
    color[1], color[2], color[3] = r + (to - r) * part, g + (to - g) * part, b + (to - b) * part
end

local WARM, EMBER = { 1, 0.85, 0.6 }, { 0.68, 0.42, 0.16 }

-- The colors of a set from any list: also from one color alone, and from colors that are all alike.
local function paint(set, stops)
    local first, last = stops[1], stops[1]
    for _, stop in ipairs(stops) do
        local l = light(stop[1], stop[2], stop[3])
        if l > light(first[1], first[2], first[3]) then
            first = stop
        elseif l < light(last[1], last[2], last[3]) then
            last = stop
        end
    end
    local colors = set.colors
    local high, low = light(first[1], first[2], first[3]), light(last[1], last[2], last[3])
    towards(colors.light, first[1], first[2], first[3], 1, clamp(1.15 - high, 0.3, 0.72))
    local r, g, b = ns.Tints.At(stops, 0.5)
    if #stops == 2 then
        r, g, b = (first[1] + last[1]) / 2, (first[2] + last[2]) / 2, (first[3] + last[3]) / 2
    end
    towards(colors.mid, r, g, b, 1, clamp(0.34 - light(r, g, b), 0, 0.3)) -- never too dark to be seen
    towards(colors.deep, last[1], last[2], last[3], 0, high - low < 0.2 and 0.45 or 0)
    towards(colors.dark, colors.deep[1], colors.deep[2], colors.deep[3], 0, 0.6)
    local mid, lit = colors.mid, colors.light
    towards(colors.hot, lit[1], lit[2], lit[3], 1, 0.45)
    towards(colors.ice, lit[1], lit[2], lit[3], 1, 0.15)
    -- Between two of them: flames, smoke and leaves are paler than the fill they cross.
    for i = 1, 3 do
        colors.flame[i] = mid[i] * 0.35 + lit[i] * 0.65
        colors.silk[i] = mid[i] * 0.4 + lit[i] * 0.6
        colors.rime[i] = mid[i] * 0.8 + lit[i] * 0.2
        colors.leaf[i] = mid[i] * 0.55 + lit[i] * 0.45
        colors.cold[i] = mid[i] * 0.6 + colors.deep[i] * 0.4
        -- Sparks are warm on whatever steel.
        colors.spark[i] = colors.hot[i] * 0.4 + WARM[i] * 0.6
        colors.ember[i] = mid[i] * 0.3 + WARM[i] * EMBER[i]
    end
end

local ROLES =
    { "light", "mid", "deep", "dark", "hot", "ice", "cold", "rime", "flame", "silk", "leaf", "spark", "ember" }

local function newSet(art, id)
    local set = setmetatable({
        id = id,
        zones = art.zones,
        pools = {},
        swarms = {},
        edges = { { way = 1 }, { way = -1 } },
        colors = {},
        seed = 20261231,
        share = 0,
        t = 0,
    }, Set)
    for _, role in ipairs(ROLES) do
        set.colors[role] = {}
    end
    SCHOOL[id].make(set)
    set.edgeLight = set:Pool("cursor/glow", -1)
    return set
end

-- The frames that clip, for the bar's size.
local function fitZones(art)
    local b = art.box
    if art.cutWide == b.wide and art.cutTall == b.tall then
        return
    end
    art.cutWide, art.cutTall = b.wide, b.tall
    local line = LINE * b.tall
    local function cut(zone, from, to, past)
        local clip = art.clips[zone]
        clip:ClearAllPoints()
        clip:SetPoint("BOTTOMLEFT", art.host, "BOTTOMLEFT", -past, from)
        clip:SetPoint("TOPRIGHT", art.host, "BOTTOMLEFT", b.wide + past, to)
    end
    cut(FRONT, line, b.tall - line, 0)
    cut(TOP, b.tall - line, b.tall + PAST, PAST)
    cut(FOOT, -PAST, line, PAST)
    cut(BACK_TOP, b.tall, b.tall + PAST, PAST)
    cut(BACK_FOOT, -PAST, 0, PAST)
end

-- Lays a school out for the bar's size, when that or the strength is another than the last time.
local function fit(art, set)
    local b = art.box
    fitZones(art)
    if
        set.wide == b.wide
        and set.tall == b.tall
        and set.left == b.left
        and set.right == b.right
        and set.past == b.past
        and set.short == b.short
        and set.first0 == b.first
        and set.last0 == b.last
        and set.back == b.back
        and set.amount == art.amount
    then
        return
    end
    set.wide, set.tall, set.left, set.right, set.amount = b.wide, b.tall, b.left, b.right, art.amount
    set.past, set.short, set.back = b.past, b.short, b.back
    set.first0, set.last0 = b.first, b.last
    -- Weaker is also a little smaller.
    set.k = clamp(b.tall / BAR, LEAST, MOST) * (0.75 + 0.25 * art.amount)
    set.dir = b.back and -1 or 1
    for _, edge in ipairs(set.edges) do
        local up = edge.way > 0
        edge.y = up and b.tall or 0
        edge.from = max(0, up and b.left or -b.left) * b.tall
        edge.to = b.wide - max(0, up and b.right or -b.right) * b.tall
        local first, last = max(b.first, b.past), b.wide - max(b.last, b.short)
        edge.dir = set.dir
        edge.start = b.back and last or first
        edge.run = edge.dir * max(0, last - first)
    end
    -- What goes round the bar stays where the bar is as wide above as below, and off a spell icon.
    set.from = max(set.edges[1].from, set.edges[2].from, b.past)
    set.to = min(set.edges[1].to, set.edges[2].to, b.wide - b.short)
    SCHOOL[set.id].lay(set)
end

-- The pattern within the fill: a part of its picture as wide as the fill is, so that it stays where it is while the
-- fill grows.
local function fill(art, set, share)
    local t = art.inner
    if not t then
        return
    end
    local school, edge = SCHOOL[set.id], set.edges[1]
    local long = 220 * set.k
    local drift = (set.still and 0 or set.t) * school.drift * set.k
    local a, b = edge.start, at(edge, share)
    if b < a then
        a, b = b, a
    end
    local row = set.row
    t:SetTexCoord((a - drift) / long, (b - drift) / long, (row + 0.01) / ROWS.inside, (row + 0.99) / ROWS.inside)
    local flash = set.flash or 0
    t:SetAlpha(school.inside * (1 + flash) * art.amount * min(1, art.age / FADE))
end

local function begin(set)
    set.t, set.share, set.seed = 0, 0, 20261231
    SCHOOL[set.id].lay(set)
    quiet(set)
end

local function step(art, set, dt, share)
    set.t, set.share = set.t + dt, share
    SCHOOL[set.id].step(set, set.t, dt, share)
    lead(set, SCHOOL[set.id].lead)
    sweep(set)
    fill(art, set, share)
end

local function fade(art, alpha)
    art.frame:SetAlpha(alpha)
    art.front:SetAlpha(alpha)
    art.back:SetAlpha(alpha)
end

function Art:Levels(rim, front, back)
    self.frame:SetFrameLevel(rim)
    self.front:SetFrameLevel(front)
    self.back:SetFrameLevel(back)
    for zone = FRONT, BACK_FOOT do
        local level = zone == FRONT and front or zone <= FOOT and rim + 1 or back
        self.clips[zone]:SetFrameLevel(level)
        self.zones[zone]:SetFrameLevel(level)
    end
end

function Art:Inside(texture)
    if self.inner and self.inner ~= texture then
        self.inner:Hide()
    end
    self.inner = texture
    if texture then
        texture:SetTexture(ns.Texture("castbar/inside", "blp"), "REPEAT", "CLAMP")
        texture:SetBlendMode("ADD")
        texture:SetShown(self.now ~= nil)
    end
end

function Art:Way(left, right, back, first, last)
    local b = self.box
    b.past, b.short, b.back = max(0, left), max(0, right), back == true
    b.first, b.last = max(0, first or 0), max(0, last or 0)
end

function Art:Lay(wide, tall, slopeLeft, slopeRight)
    local b = self.box
    b.wide, b.tall, b.left, b.right = max(20, wide), max(4, tall), slopeLeft or 0, slopeRight or 0
    if self.now then
        fit(self, self.now)
        step(self, self.now, 0, self.now.share)
    end
end

function Art:Show(school, stops, amount)
    self:Hide()
    amount = clamp(amount or 1, 0, 1)
    if not SCHOOL[school] or not self.box.wide or amount == 0 or not stops or not stops[1] then
        return
    end
    self.stops, self.amount = stops, amount
    local set = self.sets[school] or newSet(self, school)
    self.sets[school] = set
    for row, id in ipairs(CastArt.SCHOOLS) do
        if id == school then
            set.row = row - 1
        end
    end
    fit(self, set)
    paint(set, stops)
    set.still = false
    begin(set)
    self.now, self.age, self.still = set, 0, false
    if self.inner then
        local color = set.colors.light
        self.inner:SetVertexColor(color[1], color[2], color[3])
        self.inner:Show()
    end
    step(self, set, 0, 0)
    fade(self, 0)
    self.frame:Show()
    self.front:Show()
    self.back:Show()
end

function Art:Step(elapsed, share)
    local set = self.now
    if not set then
        return
    end
    elapsed = clamp(elapsed, 0, LONGEST)
    if self.still then
        self.still, set.still = false, false
        begin(set)
    end
    self.age = self.age + elapsed
    step(self, set, elapsed, clamp(share or 1, 0, 1))
    fade(self, min(1, self.age / FADE) * (0.45 + 0.55 * self.amount))
end

function Art:Rest(share)
    local set = self.now
    if not set then
        return
    elseif self.still then
        fill(self, set, clamp(share or 1, 0, 1))
        return
    end
    self.still, self.age = true, FADE
    set.still = false
    begin(set)
    for i = 1, REST do
        set.still = i == REST -- what comes only now and then is there in a picture that stands still
        step(self, set, 1 / 30, i / REST)
    end
    fill(self, set, clamp(share or 1, 0, 1))
    fade(self, 0.45 + 0.55 * self.amount)
end

function Art:Hide()
    local set = self.now
    if set then
        sweep(set) -- nothing was taken since the last frame, so all of it goes
        self.now = nil
    end
    if self.inner then
        self.inner:Hide()
    end
    self.frame:Hide()
    self.front:Hide()
    self.back:Hide()
end

function CastArt.New(host)
    local art = setmetatable({
        host = host,
        sets = {},
        clips = {},
        zones = {},
        box = { past = 0, short = 0, back = false, first = 0, last = 0 },
        amount = 1,
    }, Art)
    for _, name in ipairs({ "back", "front", "frame" }) do
        local frame = CreateFrame("Frame", nil, host)
        frame:SetAllPoints(host)
        frame:EnableMouse(false)
        frame:Hide()
        art[name] = frame
    end
    for zone = FRONT, BACK_FOOT do
        local clip = CreateFrame("Frame", nil, zone == FRONT and art.front or zone <= FOOT and art.frame or art.back)
        clip:SetClipsChildren(true)
        clip:EnableMouse(false)
        local canvas = CreateFrame("Frame", nil, clip)
        canvas:SetAllPoints(host)
        canvas:EnableMouse(false)
        art.clips[zone], art.zones[zone] = clip, canvas
    end
    return art
end
