-- What each holiday puts on a frame (docs/plan/lustre.md, "Festive decorations"), on the spots of
-- FrameArt/FrameArt.lua. Festive/Festive.lua decides which holiday and when.
--
--   ns.FestiveArt.HOLIDAYS                   { id, label }: the ids are saved in the player's settings, so keep them
--   ns.FestiveArt.LABEL[id]                  the holiday's name
--   ns.FestiveArt.Dress(spot, id, amount)    puts all its pieces on a spot. amount: 0 to 1, how many
--   ns.FestiveArt.Move(spot, lights, moves)  lights: they twinkle and flames flicker. moves: pieces sway, petals fall
--
-- Every holiday is made alike: a garland along the upper edge (bent round a portrait), swags below the lower edge, a
-- cluster in a corner, pieces that hang from the swags, and soft lights over what glows. The files are drawn by
-- scripts/festive-textures.ts, which also writes Layout.lua: where things are in them. Pieces have their own colors.
-- All that moves are the game's animations; nothing here runs each frame.
local _, ns = ...
if not ns.me then
    return
end

local L = ns.FestiveLayout
local Art = { LABEL = {} }
ns.FestiveArt = Art

Art.HOLIDAYS = {
    { id = "winterveil", label = "Winter Veil", falls = false },
    { id = "lunar", label = "Lunar Festival", falls = true },
    { id = "love", label = "Love is in the Air", falls = true },
    { id = "noblegarden", label = "Noblegarden", falls = true, sits = true },
    { id = "midsummer", label = "Midsummer", falls = true },
    { id = "brewfest", label = "Brewfest", falls = true },
    { id = "harvest", label = "Harvest", falls = true },
    { id = "hallowsend", label = "Hallow's End", falls = true },
}
local LOOK = {}
for _, holiday in ipairs(Art.HOLIDAYS) do
    LOOK[holiday.id] = holiday
    Art.LABEL[holiday.id] = holiday.label
end

local min, max, floor, ceil, pi = math.min, math.max, math.floor, math.ceil, math.pi
local TILE = 256 -- a strip repeats after so many pixels
local MOST, FEW = 20, 3 -- lights on one edge: a long bar twinkles here and there, forty raid frames only a little
local STILL = 0.62 -- how strong a light is that does not twinkle

-- The cells of <id>-bits: its corner in the file of 256 x 128 and its side.
local CELL = {
    cluster = { 0, 0, 128 },
    knot = { 128, 0, 64 },
    hang1 = { 192, 0, 64 },
    hang2 = { 128, 64, 64 },
    fall = { 192, 64, 64 },
}

local function clamp(v, low, high)
    return max(low, min(high, v))
end

local function file(name)
    return ns.Texture("festive/" .. name, "png")
end

local function take(spot, pool, layer, sub, name, wrap)
    local texture, new = spot:Take(pool, layer, sub)
    texture:SetTexture(file(name), wrap, wrap and "CLAMP")
    texture:Show()
    return texture, new
end

local function bit(spot, pool, sub, look, cell, mirror)
    local texture, new = take(spot, pool, cell == "fall" and "OVERLAY" or "ARTWORK", sub, look.id .. "-bits")
    local at = CELL[cell]
    local l, r = (at[1] + 0.5) / 256, (at[1] + at[3] - 0.5) / 256
    if mirror then
        l, r = r, l
    end
    texture:SetTexCoord(l, r, (at[2] + 0.5) / 128, (at[2] + at[3] - 0.5) / 128)
    return texture, new
end

-- ---------------------------------------------------------------------------------------------
-- What moves. An animation is made once for each texture of a pool and only gets new numbers after that.
-- ---------------------------------------------------------------------------------------------

local function animated(texture, new, looping, ...)
    if new then
        local group = texture:CreateAnimationGroup()
        group:SetLooping(looping)
        texture.group, texture.anims = group, {}
        for i = 1, select("#", ...) do
            texture.anims[i] = group:CreateAnimation((select(i, ...)))
        end
    end
    return unpack(texture.anims)
end

-- A soft light, added to what is below it. wide: how far it reaches. still: its strength without twinkling.
local function halo(spot, on, x, y, wide, light, i, flame)
    local texture, new = take(spot, "lights", "OVERLAY", 1, "glow")
    if new then
        texture:SetBlendMode("ADD")
    end
    texture:SetVertexColor(light[4], light[5], light[6])
    spot:Place(texture, on, x, y, wide, wide)
    local fade = animated(texture, new, "BOUNCE", "Alpha")
    -- A lamp swells slowly, each at its own pace; a flame flickers, but never goes dark.
    fade:SetFromAlpha(flame and 0.55 or 0.16)
    fade:SetToAlpha(flame and 0.85 or 0.95)
    fade:SetDuration((flame and 0.22 or 0.7) + (flame and 0.2 or 1.3) * spot:Chance(i + 11))
    fade:SetSmoothing("IN_OUT")
    texture.still = STILL
    spot.lights[#spot.lights + 1] = texture
end

-- Two pictures of a flame that take turns. foot: where it burns.
local function flame(spot, on, x, foot, tall, i)
    local size = tall * 64 / 52
    for k = 1, 2 do
        local texture, new = take(spot, "flames " .. k, "ARTWORK", 5 + k - 1, "flame")
        texture:SetTexCoord((k - 1) / 2 + 0.5 / 128, k / 2 - 0.5 / 128, 0.5 / 64, 63.5 / 64)
        spot:Place(texture, on, x, foot + (58 / 64 - 0.5) * size, size, size)
        local fade = animated(texture, new, "BOUNCE", "Alpha")
        fade:SetFromAlpha(k == 1 and 1 or 0)
        fade:SetToAlpha(k == 1 and 0.15 or 1)
        fade:SetDuration(0.16 + 0.12 * spot:Chance(i + 21))
        fade:SetSmoothing("IN_OUT")
        texture.still = k == 1 and 1 or 0
        spot.lights[#spot.lights + 1] = texture
    end
end

-- The lights of a cell that lies with its middle at x, y. by: units for a pixel.
local function lamps(spot, look, cell, on, x, y, by, mirror, i)
    local half = CELL[cell][3] / 2
    for k, light in ipairs(L.lights[look.id][cell] or {}) do
        local lx = x + (light[1] - half) * by * (mirror and -1 or 1)
        local ly = y - (light[2] - half) * by
        halo(spot, on, lx, ly, light[3] * by, light, i + k * 7, cell ~= "hang1")
        if light[7] then
            flame(spot, on, lx, ly - light[7] * by / 2, light[7] * by, i + k)
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- Along the edges
-- ---------------------------------------------------------------------------------------------

-- The lights of a strip from u pixels on, n pixels long. put(x, y) turns a place in it into one on the frame.
local function row(spot, look, part, u, n, by, put)
    local list = L.lights[look.id][part]
    if not list then
        return
    end
    local share = (spot.snug and FEW or MOST) / (#list * n / TILE)
    for tile = floor(u / TILE), floor((u + n) / TILE) do
        for k, light in ipairs(list) do
            local x = tile * TILE + light[1] - u
            local i = (tile % 8) * 31 + k * 3
            if x > 1 and x < n - 1 and spot:Chance(i) < share then
                local on, px, py = put(x, light[2])
                halo(spot, on, px, py, light[3] * by, light, i)
            end
        end
    end
end

-- A garland on the upper edge, straight.
local function garland(spot, look, by)
    for i, run in ipairs(spot:Runs("top")) do
        local long = run[2] - run[1]
        if long > 6 then
            local texture = take(spot, "garland", "ARTWORK", 1, look.id .. "-strip", "REPEAT")
            local u = floor(spot:Chance(i + 30) * 4) * 64
            texture:SetTexCoord(u / TILE, (u + long / by) / TILE, 0.5 / 128, 63.5 / 128)
            spot:Place(texture, "TOPLEFT", (run[1] + run[2]) / 2, (L.topEdge - 32) * by, long, 64 * by)
            row(spot, look, "top", u, long / by, by, function(x, y)
                return "TOPLEFT", run[1] + x * by, (L.topEdge - y) * by
            end)
        end
    end
end

-- The same strip bent round a circle, in short pieces. Its two ends meet at `from`, where the cluster lies over them.
local function wreath(spot, look, by, from)
    local r = spot.r
    local n = clamp(ceil(2 * pi * r / 9), 20, 48)
    local long = 2 * pi * r / by
    local out, inner = r + L.topEdge * by, r - (64 - L.topEdge) * by
    local wide, deep = 2 * pi * r / n, out - inner
    for i = 1, n do
        local texture = take(spot, "wreath", "ARTWORK", 1, look.id .. "-strip", "REPEAT")
        texture:SetTexCoord((i - 1) / n * long / TILE, i / n * long / TILE, 0.5 / 128, 63.5 / 128)
        local a, b = from + (i - 1) / n * 2 * pi, from + i / n * 2 * pi
        local x, y = spot:Rim((a + b) / 2)
        x, y = x * (out + inner) / 2 / r, y * (out + inner) / 2 / r
        spot:Place(texture, "CENTER", x, y, wide, deep)
        -- Each corner from where the plain rectangle has it to where the circle wants it.
        local sa, ca, sb, cb = math.sin(a), math.cos(a), math.sin(b), math.cos(b)
        texture:SetVertexOffset(1, out * sa - x + wide / 2, out * ca - y - deep / 2)
        texture:SetVertexOffset(2, inner * sa - x + wide / 2, inner * ca - y + deep / 2)
        texture:SetVertexOffset(3, out * sb - x - wide / 2, out * cb - y - deep / 2)
        texture:SetVertexOffset(4, inner * sb - x - wide / 2, inner * cb - y + deep / 2)
    end
    row(spot, look, "top", 0, long, by, function(x, y)
        local turn, far = from + x / long * 2 * pi, r + (L.topEdge - y) * by
        return "CENTER", far * math.sin(turn), far * math.cos(turn)
    end)
end

local function swing(anim, degrees, wait, time)
    anim:SetOrigin("TOP", 0, 0)
    anim:SetDegrees(degrees)
    anim:SetStartDelay(wait)
    anim:SetDuration(time)
    anim:SetSmoothing("IN_OUT")
end

-- A piece that hangs with its cord at x, y and sways a little.
local function dangle(spot, look, on, x, y, size, i)
    local count = look.falls and 2 or 3 -- where nothing falls, that cell holds a third one
    local which = floor(spot:Chance(i + 50) * count) + 1
    local cell = which == 3 and "fall" or "hang" .. which
    local at = CELL[cell]
    local texture, new = take(spot, "hanging", "ARTWORK", 3, look.id .. "-bits")
    texture:SetTexCoord((at[1] + 0.5) / 256, (at[1] + 63.5) / 256, (at[2] + 0.5) / 128, (at[2] + 63.5) / 128)
    local by = size / 64
    spot:Place(texture, on, x, y + L.hang[2] * by - size / 2, size, size)
    -- To one side, far to the other, and back to the middle.
    local far = (3 + 3 * spot:Chance(i + 60)) * (spot:Chance(i + 70) > 0.5 and 1 or -1)
    local time = 1.1 + 0.7 * spot:Chance(i + 80)
    local out, over, back = animated(texture, new, "REPEAT", "Rotation", "Rotation", "Rotation")
    swing(out, far, 0, time)
    swing(over, -2 * far, time, 2 * time)
    swing(back, far, 3 * time, time)
    spot.movers[#spot.movers + 1] = texture
    if cell == "hang1" then
        lamps(spot, look, "hang1", on, x, y + L.hang[2] * by - size / 2, by, false, i)
    end
end

-- Swags below the lower edge: always whole ones, so that both ends are held.
local function swags(spot, look, amount)
    local want = clamp(0.24 + spot.h * 0.003, 0.3, 0.42)
    local count = 0
    for i, run in ipairs(spot:Runs("bottom")) do
        local long = run[2] - run[1]
        local n = floor(long / (64 * want) + 0.5)
        if n >= 1 and long > 24 then
            local by = long / n / 64
            local tall = 64 * min(by, want * 1.1)
            local u = floor(spot:Chance(i + 40) * 4) * 64
            local texture = take(spot, "swags", "ARTWORK", 0, look.id .. "-strip", "REPEAT")
            texture:SetTexCoord(u / TILE, (u + n * 64) / TILE, 64.5 / 128, 127.5 / 128)
            local down = tall / 64
            spot:Place(texture, "BOTTOMLEFT", (run[1] + run[2]) / 2, (L.lowEdge - 32) * down, long, tall)
            row(spot, look, "low", u, n * 64, down, function(x, y)
                return "BOTTOMLEFT", run[1] + x * by, (L.lowEdge - y) * down
            end)
            -- Something hangs where two swags meet, here and there.
            local size = clamp(spot.h * 0.46, 15, 25)
            local free = 0
            for k = 1, n - 1 do
                free = free + 1
                if free >= 2 and spot:Chance(k + i * 20 + 90) < amount * 0.75 then
                    free = 0
                    count = count + 1
                    dangle(spot, look, "BOTTOMLEFT", run[1] + k * 64 * by, -1, size, count * 5 + i)
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- Corners, and what falls
-- ---------------------------------------------------------------------------------------------

-- cell: "cluster" or "knot". x, y: where the frame's corner is, from a point of the root.
local function corner(spot, look, cell, on, x, y, by, mirror, i, at)
    at = at or L[cell]
    local side = CELL[cell][3]
    local texture = bit(spot, cell, 4, look, cell, mirror)
    local mx, my = x + (side / 2 - at[1]) * by * (mirror and -1 or 1), y - (side / 2 - at[2]) * by
    spot:Place(texture, on, mx, my, side * by, side * by)
    lamps(spot, look, cell, on, mx, my, by, mirror, i)
end

local function corners(spot, look, amount)
    local runs = spot:Runs("top")
    local first, last = runs[1], runs[#runs]
    -- A corner is free when nothing stands so close to it, a name tab for one, that the piece would lie on that.
    local room = min(spot.w - 2, spot.snug and 16 or 32)
    local left = first and first[1] <= 1 and first[2] - first[1] >= room
    local right = last and last[2] >= spot.w - 1 and last[2] - last[1] >= room
    local by = clamp(spot.h * 0.0066, 0.19, 0.36)
    if spot.snug then
        -- One small piece, and not on each: many of these stand side by side.
        if spot:Chance(3) < 0.25 + 0.6 * amount and (left or right) then
            local mirror = right and (not left or spot:Chance(4) > 0.5)
            by = clamp(min(spot.h, spot.w) * 0.0075, 0.2, 0.32)
            corner(spot, look, "knot", mirror and "TOPRIGHT" or "TOPLEFT", mirror and -2 or 2, 0, by, mirror, 200)
        end
        return
    end
    local big = left and right and (spot:Chance(5) > 0.5 and "right" or "left") or left and "left" or "right"
    local both = spot.w > 260 and amount >= 0.6
    if left then
        corner(spot, look, (both or big == "left") and "cluster" or "knot", "TOPLEFT", -8 * by, 6 * by, by, false, 210)
    end
    if right and (spot.w > 60 or not left) then
        corner(spot, look, (both or big == "right") and "cluster" or "knot", "TOPRIGHT", 8 * by, 6 * by, by, true, 220)
    end
end

-- Petals or leaves that come down now and then.
local function falling(spot, look, amount)
    local across = spot.r and spot.r * 1.6 or spot.w
    local n = floor(clamp(across / 70, 1, 5) * amount + 0.5)
    for i = 1, n do
        local texture, new = bit(spot, "falling", 3, look, "fall", spot:Chance(i + 100) > 0.5)
        local size = 8 + 4 * spot:Chance(i + 110)
        local x = ((i - 0.5 + 0.8 * (spot:Chance(i + 120) - 0.5)) / n - 0.5) * across
        spot:Place(texture, "TOP", x, 3, size, size)
        local come, go, way, turn = animated(texture, new, "REPEAT", "Alpha", "Alpha", "Translation", "Rotation")
        local far = min(spot.h + 24, 120)
        local wait, time = 9 * spot:Chance(i + 130), far / (13 + 6 * spot:Chance(i + 140))
        come:SetFromAlpha(0)
        come:SetToAlpha(1)
        come:SetStartDelay(wait)
        come:SetDuration(0.5)
        go:SetFromAlpha(1)
        go:SetToAlpha(0)
        go:SetStartDelay(wait + time - 0.9)
        go:SetDuration(0.9)
        way:SetOffset((spot:Chance(i + 150) - 0.5) * 40, -far)
        way:SetStartDelay(wait)
        way:SetDuration(time)
        turn:SetDegrees((spot:Chance(i + 160) - 0.5) * 500)
        turn:SetStartDelay(wait)
        turn:SetDuration(time)
        texture.falls = true
        spot.movers[#spot.movers + 1] = texture
    end
end

-- ---------------------------------------------------------------------------------------------
-- All of it
-- ---------------------------------------------------------------------------------------------

local MIDDLE = { 56, 66 } -- the middle of a cluster, which lies on a round frame's rim

function Art.Dress(spot, id, amount)
    spot.lights, spot.movers = {}, {}
    spot.shines, spot.moves = nil, nil
    local look = LOOK[id]
    if not look then
        return
    end
    if spot.r then
        -- Below, on the left; what stands, stands at the very bottom.
        local turn = pi * (look.sits and 1.08 or 1.2)
        wreath(spot, look, clamp(0.1 + spot.r * 0.0042, 0.18, 0.36), turn)
        local x, y = spot:Rim(turn)
        corner(spot, look, "cluster", "CENTER", x, y, clamp(spot.r * 0.0075, 0.17, 0.42), false, 230, MIDDLE)
    else
        garland(spot, look, spot.snug and 0.2 or clamp(0.14 + spot.h * 0.003, 0.2, 0.32))
        if not spot.snug and amount >= 0.4 then
            swags(spot, look, amount)
        end
        corners(spot, look, amount)
    end
    if look.falls and not spot.snug then
        falling(spot, look, amount)
    end
end

function Art.Move(spot, lights, moves)
    lights, moves = lights and true or false, moves and true or false
    if spot.lights and spot.shines ~= lights then
        spot.shines = lights
        for i = 1, #spot.lights do
            local texture = spot.lights[i]
            if lights then
                texture.group:Play()
            else
                texture.group:Stop()
                texture:SetAlpha(texture.still)
            end
        end
    end
    if spot.movers and spot.moves ~= moves then
        spot.moves = moves
        for i = 1, #spot.movers do
            local texture = spot.movers[i]
            if moves then
                if texture.falls then
                    texture:SetAlpha(0) -- until its turn comes
                end
                texture:Show()
                texture.group:Play()
            else
                texture.group:Stop()
                texture:SetShown(not texture.falls)
            end
        end
    end
end
