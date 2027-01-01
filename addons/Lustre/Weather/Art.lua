-- What each weather puts on a frame (docs/plan/lustre.md, "Weather on the frames"): snow, rain and sand, on the spots
-- of FrameArt/FrameArt.lua. Weather/Weather.lua decides which, how much and when.
--
--   ns.WeatherArt.KINDS                  the ids, as in the settings: "snow", "rain", "sand"
--   ns.WeatherArt.Dress(spot, kind)      puts all its pieces on a spot, still invisible
--   ns.WeatherArt.Show(spot, level)      how much of it lies there, 0 to 1
--   ns.WeatherArt.Move(spot, on, drips)  starts or stops what falls. drips: only the drops of melting snow
--
-- The files are drawn by scripts/frame-art-textures.ts; the numbers of their cells here are its LAYOUT. Pieces have
-- their own colors. All that falls are the game's animations; Show makes no table, string or function.
local _, ns = ...
if not ns.me then
    return
end

local Art = {}
ns.WeatherArt = Art
Art.KINDS = { "snow", "rain", "sand" }

local min, max, floor, ceil = math.min, math.max, math.floor, math.ceil
local CAP_W, CAP_H, CAP_BELOW = 128, 64, 20 / 64 -- a cap's cell, and how much of it lies below the edge
local ARC_R, ARC_MIDDLE = 92 / 256, 124 / 128 -- a round cap's radius and middle in its cell of 2 to 1
local RING_R = 100 / 256 -- the radius of a ring in its picture
local TALLEST = 32 -- the highest heap of a cell, above the edge

local function file(name)
    return ns.Texture("weather/" .. name, "png")
end

-- A cell of an atlas, half a texel in from its sides. mirror: left and right change places; flip: top and bottom.
local function cell(texture, col, row, cols, rows, w, h, mirror, flip)
    local u, v = 0.5 / w, 0.5 / h
    local l, r = col / cols + u, (col + 1) / cols - u
    local t, b = row / rows + v, (row + 1) / rows - v
    if mirror then
        l, r = r, l
    end
    if flip then
        t, b = b, t
    end
    texture:SetTexCoord(l, r, t, b)
end

local function clamp(v, low, high)
    return max(low, min(high, v))
end

-- One of n variants for piece i, never the one before it.
local function pick(spot, i, n, last)
    local at = floor(spot:Chance(i) * n)
    if at == last then
        at = (at + 1 + floor(spot:Chance(i + 500) * (n - 1))) % n
        if at == last then
            at = (at + 1) % n
        end
    end
    return at
end

-- ---------------------------------------------------------------------------------------------
-- What lies on an edge
-- ---------------------------------------------------------------------------------------------

-- How high a heap may get: a share of the frame, so that what is written on it stays readable.
local function heap(spot)
    if spot.r or spot.arch then
        return clamp((spot.r or spot.h) * 0.34, 4, 15)
    end
    return min(clamp(spot.h * 0.3, 4, 14), spot.snug and 7 or 14, spot.room or 14)
end

local function lay(spot, name, list)
    local by = heap(spot) / TALLEST
    local count, last = 0, nil
    for _, run in ipairs(spot:Runs("top")) do
        local from, to = run[1] - 3, run[2] + 3
        local long = to - from
        if long >= 12 then
            local n = max(1, floor(long / (CAP_W * by) + 0.5))
            local each = long / n
            for i = 1, n do
                count = count + 1
                local texture, new = spot:Take(name, "ARTWORK", 3)
                if new then
                    texture:SetTexture(file(name))
                end
                local side = i == 1 and 1 or i == n and 2 or 0
                local at
                if n == 1 then
                    at = 12 + pick(spot, count, 4) -- a mound of its own
                elseif side ~= 0 then
                    at = 8 + pick(spot, count, 4)
                else
                    at = pick(spot, count, 8, last)
                end
                last = at
                local mirror = side == 2 or side == 0 and spot:Chance(count + 40) > 0.5
                cell(texture, at % 4, floor(at / 4), 4, 4, 512, 256, mirror)
                texture.x, texture.wide, texture.tall = from + (i - 0.5) * each, each + 0.6, CAP_H * by
                list[#list + 1] = texture
            end
        end
    end
end

-- A cap grows upwards from the edge. Its lip comes sooner than its height.
local function growCap(spot, texture, level)
    local up = 0.12 + 0.88 * level
    local h = texture.tall * up
    spot:Place(texture, "TOPLEFT", texture.x, h * (0.5 - CAP_BELOW), texture.wide, h)
    texture:SetAlpha(min(1, level * 5))
    texture:SetShown(level > 0.01)
end

-- Whether that side of a box is slanted: nothing straight fits there.
local function slanted(spot, side)
    return spot.angled == side or spot.angled == "both"
end

-- Where a picture of a circle's upper half goes: the circle's radius, the point its middle is at, and how much lower
-- than wide it is. An arch is half a circle, or half of a flat one.
local function bow(spot)
    if spot.r then
        return spot.r, "CENTER", 1
    end
    return spot.w / 2, "BOTTOM", 2 * spot.h / spot.w
end

-- Four pictures of a round cap, each within the next: the next fades in over the one before.
local function layArc(spot, name, list)
    local r, on, flat = bow(spot)
    local wide = r / ARC_R
    for stage = 1, 4 do
        local texture, new = spot:Take(name, "ARTWORK", stage - 1)
        if new then
            texture:SetTexture(file(name))
        end
        cell(texture, (stage - 1) % 2, floor((stage - 1) / 2), 2, 2, 512, 256, false)
        spot:Place(texture, on, 0, (ARC_MIDDLE - 0.5) * wide / 2 * flat, wide, wide / 2 * flat)
        texture.stage = stage
        list[#list + 1] = texture
    end
end

local function growArc(texture, level)
    local at = level * 4 - texture.stage + 1
    -- Squared: a weather may rest between two pictures, and then the next one must not stand there as a pale ghost.
    texture:SetAlpha(clamp(at, 0, 1) ^ 2)
    -- One that is wholly covered need not be drawn.
    texture:SetShown(at > 0.01 and at < 2.2)
end

-- ---------------------------------------------------------------------------------------------
-- What lies along the rim: frost, dust, water. In a file of 256 x 256: corners of 64 above, strips of 32 below.
-- ---------------------------------------------------------------------------------------------

local function corner(spot, name, list, size, on, mirror, flip, i, share)
    local texture, new = spot:Take(name .. " corner", "ARTWORK", 1)
    if new then
        texture:SetTexture(file(name))
    end
    local at = floor(spot:Chance(i + 60) * 8)
    cell(texture, at % 4, floor(at / 4), 4, 4, 256, 256, mirror, flip)
    spot:Place(texture, on, mirror and -size / 2 or size / 2, flip and size / 2 or -size / 2, size, size)
    texture.share = share
    list[#list + 1] = texture
end

-- A strip along one side. rows: how many strips the file has in its height; row counts from its top.
local function strip(spot, name, list, side, row, rows, deep, share, from, to)
    local texture, new = spot:Take(name .. " strip", "ARTWORK", 0)
    if new then
        texture:SetTexture(file(name), "REPEAT", "CLAMP")
    end
    local along = side == "TOP" or side == "BOTTOM"
    local long = to - from
    local u = spot:Chance(#list + 70)
    local v = u + long / (256 * deep / 32)
    local t, b = (row + 0.02) / rows, (row + 0.98) / rows
    local middle = (from + to) / 2
    if along then
        if side == "BOTTOM" and rows == 8 then -- the water's strip for below is drawn as such, for its light
            t, b = b, t
        end
        texture:SetTexCoord(u, v, t, b)
        spot:Place(texture, side .. "LEFT", middle, side == "TOP" and -deep / 2 or deep / 2, long, deep)
    else
        -- The file's upper edge lies on the frame's side: upper left, lower left, upper right, lower right.
        if side == "LEFT" then
            texture:SetTexCoord(u, t, v, t, u, b, v, b)
        else
            texture:SetTexCoord(u, b, v, b, u, t, v, t)
        end
        spot:Place(texture, "TOP" .. side, side == "LEFT" and deep / 2 or -deep / 2, -middle, deep, long)
    end
    texture.share = share
    list[#list + 1] = texture
end

local function ring(spot, name, list, share)
    local texture, new = spot:Take(name, "ARTWORK", -1)
    if new then
        texture:SetTexture(file(name))
    end
    local r, on, flat = bow(spot)
    local size = r / RING_R
    if spot.arch then
        texture:SetTexCoord(0, 1, 0, 0.5)
        spot:Place(texture, on, 0, size / 4 * flat, size, size / 2 * flat)
    else
        texture:SetTexCoord(0, 1, 0, 1)
        spot:Place(texture, on, 0, 0, size, size)
    end
    texture.share = share
    list[#list + 1] = texture
end

-- How deep the rim may reach into a box.
local function depth(spot, share, low, high)
    return clamp(min(spot.h, spot.w) * share, low, high)
end

local function rim(spot, name, list, deep, share, bottom)
    for _, run in ipairs(spot.arch and {} or spot:Runs("top")) do
        strip(spot, name, list, "TOP", 4 + floor(spot:Chance(1) * 4), 8, deep, share, run[1], run[2])
    end
    for _, run in ipairs(spot:Runs("bottom")) do
        strip(spot, name, list, "BOTTOM", 4 + floor(spot:Chance(2) * 4), 8, deep, bottom or share, run[1], run[2])
    end
end

-- ---------------------------------------------------------------------------------------------
-- Icicles
-- ---------------------------------------------------------------------------------------------

local function icicle(spot, list, i, on, x, y, tall)
    local texture, new = spot:Take("icicles", "ARTWORK", 2)
    if new then
        texture:SetTexture(file("icicles"))
    end
    local group = not spot.snug and spot:Chance(i + 100) > 0.45
    local mirror = spot:Chance(i + 120) > 0.5
    local wide
    if group then
        cell(texture, floor(spot:Chance(i + 140) * 8), 0, 8, 2, 512, 256, mirror)
        wide = tall * 1.05
    else
        cell(texture, floor(spot:Chance(i + 140) * 16), 1, 16, 2, 512, 256, mirror)
        wide = tall * 0.48
    end
    texture.on, texture.x, texture.y, texture.wide, texture.tall = on, x, y, wide, tall
    texture.after = 0.25 + 0.35 * spot:Chance(i + 160) -- snow lies before ice hangs
    list[#list + 1] = texture
end

local function hang(spot, list)
    if spot.r then
        local most = clamp(spot.r * 0.55, 9, 24)
        for i = 1, 5 do
            local turn = math.pi + (i - 3) * 0.3 + (spot:Chance(i + 80) - 0.5) * 0.16
            local x, y = spot:Rim(turn)
            icicle(spot, list, i, "CENTER", x, y + 1.5, most * (0.5 + 0.5 * spot:Chance(i + 90)))
        end
        return
    end
    local most = spot.snug and clamp(spot.h * 0.26, 7, 11) or clamp(spot.h * 0.5, 11, 26)
    most = min(most, spot.room or most)
    local step = most * (spot.snug and 1 or 1.2)
    local i = 0
    for _, run in ipairs(spot:Runs("bottom")) do
        local x = run[1] + step * 0.5
        while x < run[2] - step * 0.3 do
            i = i + 1
            if spot:Chance(i + 180) > 0.12 then -- some room between them
                local at = clamp(x + (spot:Chance(i + 80) - 0.5) * step * 0.6, run[1] + 4, run[2] - 4)
                icicle(spot, list, i, "BOTTOMLEFT", at, 1.5, most * (0.45 + 0.55 * spot:Chance(i + 90)))
            end
            x = x + step
        end
    end
end

local function growIcicle(spot, texture, level)
    local at = clamp((level - texture.after) / (1 - texture.after), 0, 1)
    if at > 0.02 then
        local h = texture.tall * (0.25 + 0.75 * at)
        spot:Place(texture, texture.on, texture.x, texture.y - h / 2, texture.wide * (0.6 + 0.4 * at), h)
        texture:SetAlpha(min(1, at * 4))
    end
    texture:SetShown(at > 0.02)
end

-- ---------------------------------------------------------------------------------------------
-- What falls
-- ---------------------------------------------------------------------------------------------

-- A piece with an animation that goes on and on. build(group, add) is called once for each texture of that pool, set
-- gives this one its numbers: the animations are made once and only changed later.
local function mover(spot, pool, layer, name, build)
    local texture, new = spot:Take(pool, layer, 5)
    if new then
        texture:SetTexture(file(name))
        local group = texture:CreateAnimationGroup()
        group:SetLooping("REPEAT")
        texture.group, texture.anims = group, {}
        build(function(kind)
            local anim = group:CreateAnimation(kind)
            texture.anims[#texture.anims + 1] = anim
            return anim
        end)
    end
    texture:SetAlpha(0)
    spot.movers[#spot.movers + 1] = texture
    return texture
end

local function when(anim, delay, time)
    anim:SetStartDelay(delay)
    anim:SetDuration(time)
end

-- Comes, moves, goes. alpha: at its strongest; dx, dy: its way.
local function passing(add)
    add("Alpha"):SetFromAlpha(0)
    add("Alpha"):SetToAlpha(0)
    add("Translation")
end
local function pass(texture, wait, time, alpha, dx, dy)
    local come, go, way = unpack(texture.anims)
    when(come, wait, time * 0.18)
    come:SetToAlpha(alpha)
    when(go, wait + time * 0.72, time * 0.28)
    go:SetFromAlpha(alpha)
    when(way, wait, time)
    way:SetOffset(dx, dy)
end

-- How many fall over a spot: few, or its words are hard to read.
local function count(spot, each, most)
    if spot.snug then
        return spot:Chance(300) > 0.5 and 1 or 0
    end
    return clamp(floor((spot.r and spot.r * 2 or spot.w) / each + 0.5), 1, most)
end

local function across(spot)
    return spot.r and spot.r * 1.7 or spot.w
end

local function flakes(spot)
    local over = heap(spot) + 10
    local n = count(spot, 44, 9)
    for i = 1, n do
        local texture = mover(spot, "flakes", "OVERLAY", "flakes", passing)
        local star = spot:Chance(i + 200) > 0.85
        cell(texture, star and 3 or floor(spot:Chance(i + 210) * 3), 0, 4, 1, 128, 32)
        local size = star and 8 or 3.5 + 3.5 * spot:Chance(i + 220)
        local x = ((i - 0.5 + 0.7 * (spot:Chance(i + 230) - 0.5)) / n - 0.5) * across(spot)
        spot:Place(texture, "TOP", x, over, size, size)
        local way = min(spot.h + 2 * over, 110)
        local time = way / (11 + 9 * spot:Chance(i + 240))
        pass(texture, 5 * spot:Chance(i + 250), time, 0.95, (spot:Chance(i + 260) - 0.35) * 26, -way)
    end
end

-- Drops that hang from a lower edge, grow, and fall.
local function dripping(add)
    add("Alpha"):SetFromAlpha(0)
    add("Alpha"):SetToAlpha(0)
    add("Translation"):SetSmoothing("IN")
    local grow = add("Scale")
    grow:SetScaleFrom(0.3, 0.15)
    grow:SetScaleTo(1, 1)
    grow:SetOrigin("TOP", 0, 0)
end
local function drops(spot, pool, each, most)
    local runs = not spot.r and spot:Runs("bottom")
    local long = 0
    for _, run in ipairs(runs or {}) do
        long = long + run[2] - run[1]
    end
    if not spot.r and long <= 0 then
        return -- a bar lies right below all of it
    end
    local n = spot.r and 3 or clamp(ceil(long / each), 1, spot.snug and 2 or most)
    for i = 1, n do
        local texture = mover(spot, pool, "OVERLAY", "drops", dripping)
        cell(texture, 2 + floor(spot:Chance(i + 310) * 2), 0, 4, 1, 128, 64)
        local tall = spot.snug and 10 or 13 + 6 * spot:Chance(i + 320)
        if spot.r then
            local x, y = spot:Rim(math.pi + (i - 2) * 0.5 + (spot:Chance(i + 330) - 0.5) * 0.35)
            spot:Place(texture, "CENTER", x, y - tall / 2 + 1, tall / 2, tall)
        else
            local at = (i - 0.5 + 0.8 * (spot:Chance(i + 330) - 0.5)) / n * long
            for _, run in ipairs(runs) do
                if at <= run[2] - run[1] then
                    at = run[1] + at
                    break
                end
                at = at - (run[2] - run[1])
            end
            spot:Place(texture, "BOTTOMLEFT", clamp(at, 3, spot.w - 3), 1 - tall / 2, tall / 2, tall)
        end
        local come, go, way, grow = unpack(texture.anims)
        local wait, hangs = 2.5 * spot:Chance(i + 340), 1.6 + 2.4 * spot:Chance(i + 350)
        when(come, wait, 0.3)
        come:SetToAlpha(0.95)
        when(grow, wait, hangs)
        when(way, wait + hangs, 0.4)
        way:SetOffset(0, spot.snug and -14 or -30)
        when(go, wait + hangs + 0.22, 0.18)
        go:SetFromAlpha(0.95)
    end
end

local function streaks(spot)
    for i = 1, count(spot, 34, 10) do
        local texture = mover(spot, "streaks", "OVERLAY", "streak", passing)
        local tall = 18 + 12 * spot:Chance(i + 400)
        local x = (spot:Chance(i + 410) - 0.5) * across(spot)
        local way = spot.h + 18
        spot:Place(texture, "TOP", x, tall / 2 + 6, 4.5, tall)
        pass(texture, 1.4 * spot:Chance(i + 420), max(0.16, way / 420), 0.9, -way * 0.06, -way)
    end
end

local function splashing(add)
    add("Alpha"):SetToAlpha(0)
    local grow = add("Scale")
    grow:SetScaleFrom(0.4, 0.2)
    grow:SetScaleTo(1.1, 1)
    grow:SetOrigin("BOTTOM", 0, 0)
end
local function splashes(spot)
    local runs = spot.r and {} or spot:Runs("top")
    local i = 0
    for _, run in ipairs(runs) do
        local long = run[2] - run[1]
        for k = 1, spot.snug and 1 or clamp(floor(long / 46), 1, 7) do
            i = i + 1
            local texture = mover(spot, "splashes", "OVERLAY", "splash", splashing)
            cell(texture, i % 2, 0, 2, 1, 128, 64)
            local size = spot.snug and 9 or 11 + 5 * spot:Chance(i + 430)
            local n = spot.snug and 1 or clamp(floor(long / 46), 1, 7)
            local x = run[1] + long * (k - 0.5 + 0.8 * (spot:Chance(i + 440) - 0.5)) / n
            spot:Place(texture, "TOPLEFT", x, size / 2 - 1 + spot:Over(x), size, size)
            local go, grow = unpack(texture.anims)
            local wait = 0.15 + 1.5 * spot:Chance(i + 450)
            when(go, wait, 0.3)
            go:SetFromAlpha(0.9)
            when(grow, wait, 0.26)
        end
    end
end

-- A drop that runs down the face, slowly.
local function trickles(spot)
    if spot.snug or spot.h < 34 then
        return
    end
    for i = 1, count(spot, 80, 4) do
        local texture = mover(spot, "trickles", "OVERLAY", "trickle", passing)
        local x = (spot:Chance(i + 460) - 0.5) * across(spot) * (spot.arch and 0.7 or 0.9)
        local from = spot:Over(x + spot.w / 2)
        spot:Place(texture, "TOP", x, from - 10, 5.5, 22)
        local way = max(6, spot.h + from - 20)
        pass(texture, 4 * spot:Chance(i + 470), 1.6 + way / 22, 0.95, 0, -way)
    end
end

local function grains(spot)
    local n = count(spot, 40, 10)
    for i = 1, n do
        local texture = mover(spot, "grains", "OVERLAY", "grain", passing)
        cell(texture, 0, 0, 1, 1, 64, 16, false, spot:Chance(i + 480) > 0.5)
        local wide = 18 + 16 * spot:Chance(i + 490)
        local way = min(across(spot), 150) * (0.5 + 0.4 * spot:Chance(i + 500))
        local x = (spot:Chance(i + 510) - 0.5) * across(spot) - way / 2
        spot:Place(texture, "CENTER", x, (spot:Chance(i + 520) - 0.45) * spot.h, wide, wide / 4)
        pass(texture, 1.6 * spot:Chance(i + 530), way / 130, 1, way, -6 * spot:Chance(i + 540))
    end
end

-- Sand that trickles off the lower edge now and then.
local function streams(spot)
    if spot.snug or spot.r then
        return
    end
    local runs = spot:Runs("bottom")
    for i, run in ipairs(runs) do
        local texture = mover(spot, "streams", "OVERLAY", "stream", passing)
        local tall = clamp(spot.h * 0.5, 14, 30)
        local x = run[1] + (run[2] - run[1]) * (0.2 + 0.6 * spot:Chance(i + 550))
        spot:Place(texture, "BOTTOMLEFT", x, -tall / 2 + 2, tall / 2, tall)
        pass(texture, 3 * spot:Chance(i + 560), 2.6, 0.9, 0, -5)
    end
end

-- ---------------------------------------------------------------------------------------------
-- The weathers
-- ---------------------------------------------------------------------------------------------

local DRESS = {}

function DRESS.snow(spot)
    if spot.r or spot.arch then
        layArc(spot, "snow-arc", spot.arcs)
        ring(spot, "frost-ring", spot.rims, 0.85)
        if spot.arch then
            rim(spot, "frost", spot.rims, depth(spot, 0.2, 5, 13), 0.75)
        end
    else
        lay(spot, "snow-cap", spot.caps)
        local deep = depth(spot, 0.3, 5, 13)
        rim(spot, "frost", spot.rims, deep, 0.75)
        local size = depth(spot, 0.45, 8, 28)
        if not slanted(spot, "left") then
            strip(spot, "frost", spot.rims, "LEFT", 4, 8, deep, 0.7, 0, spot.h)
            corner(spot, "frost", spot.rims, size, "BOTTOMLEFT", false, true, 1, 0.85)
        end
        if not slanted(spot, "right") then
            strip(spot, "frost", spot.rims, "RIGHT", 6, 8, deep, 0.7, 0, spot.h)
            corner(spot, "frost", spot.rims, size, "BOTTOMRIGHT", true, true, 2, 0.85)
        end
    end
    hang(spot, spot.icicles)
    flakes(spot)
    -- What melts drips: these run instead of the flakes.
    local first = #spot.movers
    drops(spot, "drips", 40, 6)
    for i = first + 1, #spot.movers do
        spot.movers[i].drip = true
    end
end

function DRESS.rain(spot)
    if spot.r then
        ring(spot, "wet-ring", spot.rims, 0.95)
    else
        local deep = depth(spot, spot.arch and 0.25 or 0.45, 8, 20)
        if spot.arch then
            ring(spot, "wet-ring", spot.rims, 0.95)
        end
        for _, run in ipairs(spot.arch and {} or spot:Runs("top")) do
            strip(spot, "wet", spot.rims, "TOP", 0, 2, deep, 0.95, run[1], run[2])
        end
        for _, run in ipairs(spot:Runs("bottom")) do
            strip(spot, "wet", spot.rims, "BOTTOM", 1, 2, deep, 0.85, run[1], run[2])
        end
    end
    streaks(spot)
    trickles(spot)
    splashes(spot)
    drops(spot, "drops", 24, 14)
end

function DRESS.sand(spot)
    if spot.r or spot.arch then
        layArc(spot, "sand-arc", spot.arcs)
        ring(spot, "dust-ring", spot.rims, 0.9)
        if spot.arch then
            rim(spot, "dust", spot.rims, depth(spot, 0.2, 5, 12), 0.55, 0.85)
        end
    else
        lay(spot, "sand-cap", spot.caps)
        local deep = depth(spot, 0.28, 5, 12)
        rim(spot, "dust", spot.rims, deep, 0.55, 0.85)
        local size = depth(spot, 0.42, 8, 24)
        if not slanted(spot, "left") then
            corner(spot, "dust", spot.rims, size, "BOTTOMLEFT", false, true, 1, 0.95)
        end
        if not slanted(spot, "right") then
            corner(spot, "dust", spot.rims, size, "BOTTOMRIGHT", true, true, 2, 0.95)
        end
    end
    grains(spot)
    streams(spot)
end

function Art.Dress(spot, kind)
    spot.caps, spot.arcs, spot.rims, spot.icicles, spot.movers = {}, {}, {}, {}, {}
    spot.level, spot.moves = nil, nil
    if DRESS[kind] then
        DRESS[kind](spot)
    end
end

function Art.Show(spot, level)
    if spot.level == level then
        return
    end
    spot.level = level
    for i = 1, #spot.caps do
        growCap(spot, spot.caps[i], level)
    end
    for i = 1, #spot.arcs do
        growArc(spot.arcs[i], level)
    end
    for i = 1, #spot.rims do
        local texture = spot.rims[i]
        texture:SetAlpha(texture.share * min(1, level * 1.5))
        texture:SetShown(level > 0.01)
    end
    for i = 1, #spot.icicles do
        growIcicle(spot, spot.icicles[i], level)
    end
end

function Art.Move(spot, on, drips)
    local moves = on and (drips and "drips" or "falls") or "none"
    if spot.moves == moves or not spot.movers then
        return
    end
    spot.moves = moves
    for i = 1, #spot.movers do
        local texture = spot.movers[i]
        if on and (texture.drip == true) == (drips == true) then
            texture:SetAlpha(0)
            texture:Show()
            texture.group:Play()
        else
            texture.group:Stop()
            texture:Hide()
        end
    end
end
