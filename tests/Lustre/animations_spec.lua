-- Lustre's animations (Animations/*.lua): what they register, and what each does with a
-- handle like the one DaylightUI's API.md describes. How they look can only be judged in game.
local Daylight = dofile("tests/stubs/daylightui.lua")

local FILES = { "BarMotions", "WindowMotions", "Glows" }
local PREFIX = "Interface\\AddOns\\Lustre\\Textures\\"
local LO, HI = { 0.2, 0.4, 0.8 }, { 0.6, 0.9, 1 }

local ALLOWED = {}
for name in
    string.gmatch(
        "fx-bloom-sheet streak flow-noise-wide ridged-noise smoke spark-field "
            .. "forked-arc light-net rime ice-veins stripes-wide soft-radial sheen-band glow-core wave-edge "
            .. "twinkle flow-noise halo starburst",
        "%S+"
    )
do
    ALLOWED[name] = true
end

-- Only our three files are loaded, so this spec needs nothing from the plugin's other files.
local function load(withoutDaylight)
    local session = Harness.new()
    local env = session.env
    local fake, me
    if not withoutDaylight then
        local dui = Daylight.install(session)
        fake, me = dui.fake, dui.API.For("Lustre")
    end
    local ns = {
        me = me,
        Texture = function(name)
            return PREFIX .. name .. ".tga"
        end,
    }
    for _, file in ipairs(FILES) do
        local chunk = assert(loadfile("addons/Lustre/Animations/" .. file .. ".lua"))
        setfenv(chunk, env)
        chunk("Lustre", ns)
    end
    return env, fake, ns
end

-- A bar motion's handle: layers, tips, loops and flashes, each recorded.
local function handle(env, left)
    local bar = env.CreateFrame("StatusBar", nil, env.UIParent)
    local m =
        { kind = "health", width = 200, height = 20, left = left, layers = {}, loops = {}, flashes = {}, tips = {} }
    function m:Layer(file, blend)
        local layer = bar:CreateTexture(nil, "ARTWORK")
        layer.file = file
        layer.blend = blend
        self.layers[#self.layers + 1] = layer
        return layer
    end
    function m:Tip(span, file, blend)
        assert(type(span) == "number" and span > 0)
        local layer = self:Layer(file, blend)
        self.tips[layer] = span
        return layer
    end
    function m:Loop()
        local group = bar:CreateAnimationGroup()
        group:SetLooping("REPEAT")
        -- The stub's animations drop their target and order; this spec needs both.
        local create = group.CreateAnimation
        group.CreateAnimation = function(g, kind)
            local anim = create(g, kind)
            anim.SetTarget = function(a, target)
                a.target = target
            end
            anim.SetOrder = function(a, order)
                a.order = order
            end
            return anim
        end
        self.loops[#self.loops + 1] = group
        return group
    end
    function m:Flash(layer, peak)
        self.flashes[#self.flashes + 1] = { layer = layer, peak = peak }
    end
    return m
end

local function sorted(tbl)
    local keys = {}
    for key in pairs(tbl) do
        keys[#keys + 1] = key
    end
    table.sort(keys)
    return keys
end

local function each(tbl, fn)
    for _, key in ipairs(sorted(tbl)) do
        fn(key, tbl[key])
    end
end

local function anims(m, fn)
    for _, group in ipairs(m.loops) do
        for _, anim in ipairs(group._animations) do
            fn(anim, group)
        end
    end
end

-- Runs fn(m, spec, key, strength) after build, layout and paint, for both directions and strengths.
local function worn(fn)
    local env, fake = load()
    each(fake.barMotions, function(key, spec)
        for _, left in ipairs({ true, false }) do
            for _, strength in ipairs({ 0, 1 }) do
                local m = handle(env, left)
                spec.build(m)
                spec.layout(m)
                spec.paint(m, LO, HI, strength)
                fn(m, spec, key, strength)
            end
        end
    end)
end

describe("Lustre's animations", function()
    it("register under their keys, with labels and functions", function()
        local _, fake = load()
        assert.same({
            "Lustre:arcane",
            "Lustre:caustics",
            "Lustre:ember",
            "Lustre:frost",
            "Lustre:sheen",
            "Lustre:starlight",
            "Lustre:storm",
            "Lustre:synthwave",
        }, sorted(fake.barMotions))
        assert.same({
            "Lustre:drift",
            "Lustre:rise",
            "Lustre:settle",
            "Lustre:slide",
        }, sorted(fake.windowMotions))
        assert.same({
            "Lustre:ants",
            "Lustre:aurora",
            "Lustre:border",
            "Lustre:cinders",
            "Lustre:firefly",
            "Lustre:heartbeat",
            "Lustre:lock",
            "Lustre:neon",
            "Lustre:orbit",
            "Lustre:satellites",
        }, sorted(fake.glowStyles))
        assert.same({}, fake.chat)
        each(fake.barMotions, function(key, spec)
            for _, name in ipairs({ "build", "layout", "paint", "react" }) do
                assert.equal("function", type(spec[name]), key .. " " .. name)
            end
        end)
    end)

    it("do nothing without DaylightUI", function()
        assert.has_no_error(function()
            load(true)
        end)
    end)
end)

describe("Lustre's bar animations", function()
    -- The Color page asks: those can cover a bar's gradient, and are saved under this name.
    it("say which of them run over Flow", function()
        local _, fake, ns = load()
        each(fake.barMotions, function(key, spec)
            local name = string.find(key, ":", 1, true) and key or "Lustre:" .. key
            assert.equal(spec.flow or false, ns.flowMotions[name] or false, key)
        end)
        assert.equal(true, ns.flowMotions["Lustre:caustics"])
    end)

    it("stay within DaylightUI's layers and use our textures", function()
        worn(function(m, spec, key)
            assert.truthy(#m.layers <= (spec.flow and 3 or 6), key .. " has " .. #m.layers .. " layers")
            assert.truthy(#m.loops > 0, key .. " stands still")
            for _, layer in ipairs(m.layers) do
                assert.equal("ADD", layer.blend, key)
                if layer.file then
                    local name = string.match(layer.file, "([%w%-]+)%.tga$")
                    assert.equal(PREFIX .. name .. ".tga", layer.file)
                    assert.truthy(ALLOWED[name], key .. " uses " .. name)
                end
            end
        end)
    end)

    it("move only with Alpha and FlipBook, and never flip a tip", function()
        worn(function(m, _, key)
            anims(m, function(anim)
                assert.truthy(anim._kind == "Alpha" or anim._kind == "FlipBook", key .. " " .. anim._kind)
                assert.truthy(anim._duration > 0, key)
                if anim._kind == "FlipBook" then
                    assert.is_nil(m.tips[anim.target], key .. " has a flipbook on a tip")
                    assert.same({ 4, 8, 24 }, { anim._rows, anim._columns, anim._frames })
                end
            end)
        end)
    end)

    it("fade without a jump between steps, all layers of a step together", function()
        worn(function(m, _, key, strength)
            for _, group in ipairs(m.loops) do
                local steps, flips = {}, false
                for _, anim in ipairs(group._animations) do
                    flips = flips or anim._kind == "FlipBook"
                    if anim._kind == "Alpha" then
                        steps[anim.target] = steps[anim.target] or {}
                        steps[anim.target][anim.order] = anim
                    end
                end
                for _, list in pairs(steps) do
                    for i, anim in ipairs(list) do
                        assert.truthy(anim._from >= 0 and anim._from <= strength, key)
                        assert.truthy(anim._to >= 0 and anim._to <= strength, key)
                        for _, other in pairs(steps) do
                            assert.equal(other[i]._duration, anim._duration, key)
                        end
                        -- The bloom starts over with its sheet, whose first frame is nearly empty.
                        if not flips then
                            assert.near(list[i > 1 and i - 1 or #list]._to, anim._from, 1e-9, key)
                        end
                    end
                end
            end
        end)
    end)

    it("leave no two loops fading one layer", function()
        worn(function(m, _, key)
            local owner = {}
            anims(m, function(anim, group)
                assert.truthy(owner[anim.target] == nil or owner[anim.target] == group, key)
                owner[anim.target] = group
            end)
        end)
    end)

    it("show nothing at strength 0 and something at strength 1", function()
        worn(function(m, spec, key, strength)
            local moving, brightest = {}, 0
            anims(m, function(anim)
                moving[anim.target] = true
                if anim._kind == "Alpha" then
                    brightest = math.max(brightest, anim._from, anim._to)
                end
            end)
            for _, layer in ipairs(m.layers) do
                if not moving[layer] then
                    brightest = math.max(brightest, layer:GetAlpha())
                end
            end
            spec.react(m, false, 1)
            assert.equal(strength > 0, brightest > 0, key)
            assert.equal(strength > 0, m.flashes[1].peak > 0, key)
        end)
    end)

    it("light a dark, still layer on a hit, brighter on a heal", function()
        worn(function(m, spec, key, strength)
            spec.react(m, false, 1)
            spec.react(m, true, 1)
            local hurt, heal = m.flashes[1], m.flashes[2]
            assert.equal(hurt.layer, heal.layer)
            assert.equal(0, hurt.layer:GetAlpha(), key)
            anims(m, function(anim)
                assert.not_equal(hurt.layer, anim.target, key .. " fades its hit layer")
            end)
            if strength == 1 then
                assert.truthy(heal.peak > hurt.peak and heal.peak <= 1, key)
            end
            -- A repaint in the middle of a flash leaves it burning.
            hurt.layer:SetAlpha(0.4)
            spec.paint(m, LO, HI, strength)
            assert.equal(0.4, hurt.layer:GetAlpha(), key)
        end)
    end)

    it("mirror their pictures for a bar whose end is on the left, never the tips", function()
        local env, fake = load()
        each(fake.barMotions, function(key, spec)
            local right, left = handle(env, false), handle(env, true)
            for _, m in ipairs({ right, left }) do
                spec.build(m)
                spec.layout(m)
            end
            for i, layer in ipairs(right.layers) do
                local a, b = layer._texCoord, left.layers[i]._texCoord
                if right.tips[layer] then
                    assert.is_nil(a, key)
                    assert.is_nil(b, key)
                elseif a then
                    assert.same({ a[2], a[1], a[3], a[4] }, b, key)
                end
            end
        end)
    end)

    it("show a part inside the picture's height on any bar", function()
        local env, fake = load()
        each(fake.barMotions, function(key, spec)
            for _, size in ipairs({ { 400, 6 }, { 200, 20 }, { 60, 40 }, { 20, 60 }, { 0, 0 } }) do
                local m = handle(env, false)
                m.width, m.height = size[1], size[2]
                spec.build(m)
                spec.layout(m)
                for _, layer in ipairs(m.layers) do
                    local c = layer._texCoord
                    if c then
                        assert.truthy(math.min(c[3], c[4]) >= 0 and math.max(c[3], c[4]) <= 1 + 1e-9, key)
                    end
                end
            end
        end)
    end)
end)

describe("Lustre's window motions", function()
    local function at(fn, t)
        local alpha, x, y
        fn({
            Alpha = function(_, a)
                alpha = a
            end,
            Offset = function(_, dx, dy)
                x, y = dx, dy
            end,
        }, t)
        return alpha, x, y
    end

    it("open onto their own spot and close from it", function()
        local _, fake = load()
        each(fake.windowMotions, function(key, spec)
            local alpha, x, y = at(spec.open, 1)
            assert.same({ 1, 0, 0 }, { alpha, x, y }, key)
            assert.equal(0, (at(spec.open, 0)), key)
            alpha, x, y = at(spec.close, 0)
            assert.same({ 1, 0, 0 }, { alpha, x, y }, key)
            assert.equal(0, (at(spec.close, 1)), key)
        end)
    end)

    it("stay near, and fade one way only", function()
        local _, fake = load()
        each(fake.windowMotions, function(key, spec)
            local opening, closing = 0, 1
            for i = 0, 100 do
                for _, way in ipairs({ "open", "close" }) do
                    local alpha, x, y = at(spec[way], i / 100)
                    assert.truthy(alpha >= 0 and alpha <= 1, key)
                    assert.truthy(math.abs(x) <= 40 and math.abs(y) <= 40, key)
                    if way == "open" then
                        assert.truthy(alpha >= opening, key)
                        opening = alpha
                    else
                        assert.truthy(alpha <= closing, key)
                        closing = alpha
                    end
                end
            end
        end)
    end)
end)

describe("Lustre's glow styles", function()
    -- Counts helper calls and checks each; makes nothing itself, so it can also be used to weigh draw.
    local calls = 0
    local function share(value)
        if not (value >= 0 and value <= 1) then
            error("outside 0 to 1: " .. tostring(value))
        end
    end
    -- One of the accent's two ends, or a color on the way between them.
    local function ours(color)
        local t = (color[1] - LO[1]) / (HI[1] - LO[1])
        assert(t >= -1e-9 and t <= 1 + 1e-9)
        for i = 2, 3 do
            assert(math.abs(LO[i] + (HI[i] - LO[i]) * t - color[i]) < 1e-9)
        end
    end
    -- What the styles go round: a wide button, a nameplate and a cooldown icon, each with the light
    -- size DaylightUI uses there.
    -- The last is a nameplate with round corners: strips end where the curve begins, that far in.
    local PLACES = { { 160, 28, 14 }, { 120, 12, 10.8 }, { 40, 40, 28 }, { 150, 16, 10.8, 8 } }
    local g = { width = 40, height = 24 }
    function g:Light(at, size, color, alpha)
        calls = calls + 1
        share(at)
        share(alpha)
        assert(size > 0)
        ours(color)
    end
    function g:Trail(at, length, alpha, tail, head)
        calls = calls + 1
        share(at)
        share(length)
        share(alpha)
        ours(tail)
        ours(head)
    end
    function g:Edge(side, from, to, a0, a1, c0, c1)
        calls = calls + 1
        assert(side >= 1 and side <= 4 and from < to)
        share(from)
        share(to)
        share(a0)
        share(a1)
        ours(c0)
        ours(c1)
    end

    it("keep every place and alpha within 0 to 1 all the way round", function()
        local _, fake = load()
        each(fake.glowStyles, function(key, spec)
            assert.truthy(spec.lap >= 0.5 and spec.lap <= 20, key)
            for _, place in ipairs(PLACES) do
                g.width, g.height = place[1], place[2]
                for i = 0, 1000 do
                    calls = 0
                    spec.draw(g, i / 1000, LO, HI, place[3])
                    assert.truthy(calls > 0, key)
                end
            end
        end)
        g.width, g.height = 40, 24
    end)

    -- A handle that adds up the light falling on each of BINS places round the edge, so that two
    -- moments can be compared by what they show and not by which piece shows it.
    local BINS = 64
    local function meter(width, height, curve)
        local around = 2 * (width + height)
        local starts, lengths = { 0, width, width + height, 2 * width + height }, { width, height, width, height }
        local m = { width = width, height = height, pieces = 0, light = {}, color = {} }
        -- Light of strength(share of the way from a to b) between two distances round the edge.
        local function pour(a, b, strength, tone)
            local bin = around / BINS
            for k = math.floor(a / bin), math.ceil(b / bin) - 1 do
                local from, to = math.max(a, k * bin), math.min(b, (k + 1) * bin)
                if to > from then
                    local share01 = ((from + to) / 2 - a) / (b - a)
                    local lit = strength(share01) * (to - from) / bin
                    local at = k % BINS + 1
                    m.light[at] = m.light[at] + lit
                    m.color[at] = m.color[at] + lit * tone(share01)
                end
            end
        end
        local function between(a, b)
            return function(t)
                return a + (b - a) * t
            end
        end
        function m:Light(at, size, color, alpha)
            self.pieces = self.pieces + 1
            pour(at * around - size / 2, at * around + size / 2, function(t)
                return alpha * (1 - math.abs(2 * t - 1))
            end, between(color[1], color[1]))
        end
        function m:Trail(at, length, alpha, tail, head)
            -- DaylightUI cuts a tail at the corners: five strips at the most.
            self.pieces = self.pieces + 5
            pour((at - length) * around, at * around, between(0, alpha), between(tail[1], head[1]))
        end
        function m:Edge(side, from, to, a0, a1, c0, c1)
            self.pieces = self.pieces + 1
            if curve then
                local first, last = curve / lengths[side], 1 - curve / lengths[side]
                local p0, p1 = math.max(from, first), math.min(to, last)
                -- DaylightUI draws no strip shorter than half a unit.
                if (p1 - p0) * lengths[side] < 0.5 then
                    return
                end
                local function cut(a, b, p)
                    return a + (b - a) * (p - from) / (to - from)
                end
                a0, a1 = cut(a0, a1, p0), cut(a0, a1, p1)
                c0, c1 = { cut(c0[1], c1[1], p0) }, { cut(c0[1], c1[1], p1) }
                from, to = p0, p1
            end
            pour(
                starts[side] + from * lengths[side],
                starts[side] + to * lengths[side],
                between(a0, a1),
                between(c0[1], c1[1])
            )
        end
        function m:Clear()
            self.pieces = 0
            for i = 1, BINS do
                self.light[i], self.color[i] = 0, 0
            end
        end
        return m
    end

    -- Runs fn(key, spec, frames) with one turn of a style on each size: frames[i] has the light and
    -- color of every place, and the number of pieces. frames[STEPS + 1] is the first moment again.
    local STEPS = 2000
    local function turn(spec, place)
        local frames = {}
        for i = 0, STEPS - 1 do
            local m = meter(place[1], place[2], place[4])
            m:Clear()
            spec.draw(m, i / STEPS, LO, HI, place[3])
            frames[i + 1] = m
        end
        frames[STEPS + 1] = frames[1]
        return frames
    end
    local function turns(fn)
        local _, fake = load()
        each(fake.glowStyles, function(key, spec)
            for _, place in ipairs(PLACES) do
                fn(key .. " on " .. place[1] .. " x " .. place[2], spec, turn(spec, place), key, place)
            end
        end)
    end

    -- The biggest change at one place between two moments that follow each other.
    local function jump(frames)
        local most = 0
        for i = 1, STEPS do
            for bin = 1, BINS do
                most = math.max(
                    most,
                    math.abs(frames[i].light[bin] - frames[i + 1].light[bin]),
                    math.abs(frames[i].color[bin] - frames[i + 1].color[bin])
                )
            end
        end
        return most
    end

    it("move without a jump, also where a turn starts over", function()
        turns(function(name, _, frames)
            assert.truthy(jump(frames) < 0.15, name .. " jumps by " .. jump(frames))
        end)
        -- The check itself sees a style that doesn't come round.
        assert.truthy(jump(turn({
            draw = function(g2, at, lo)
                g2:Light(0.5 * at, 12, lo, 1)
            end,
        }, PLACES[1])) > 0.15)
    end)

    it("flash no place more than three times a second", function()
        turns(function(name, spec, frames)
            for bin = 1, BINS do
                -- A flash is a rise of a tenth or more after a fall of a tenth or more.
                local flashes, low, high, rising = 0, math.huge, -math.huge, false
                for i = 1, 2 * STEPS do
                    local light = frames[(i - 1) % STEPS + 1].light[bin]
                    low, high = math.min(low, light), math.max(high, light)
                    if not rising and light - low >= 0.1 then
                        flashes, rising, high = flashes + 1, true, light
                    elseif rising and high - light >= 0.1 then
                        rising, low = false, light
                    end
                end
                assert.truthy(flashes / (2 * spec.lap) < 3, name .. " flashes " .. flashes / (2 * spec.lap))
            end
        end)
    end)

    it("use few pieces, as each that moves is placed again on every frame", function()
        turns(function(name, _, frames)
            local most = 0
            for i = 1, STEPS do
                most = math.max(most, frames[i].pieces)
            end
            -- DaylightUI skips a piece that hasn't changed, so a style that stands still may use more.
            assert.truthy(most <= (jump(frames) == 0 and 32 or 24), name .. " has " .. most .. " pieces")
        end)
    end)

    -- Where a place's color lies between the accent's two ends: 0 is lo, 1 is hi.
    local function tone(m, bin)
        return (m.color[bin] / m.light[bin] - LO[1]) / (HI[1] - LO[1])
    end

    it("light up well, in both ends of the accent", function()
        turns(function(name, _, frames, key)
            local least, most, peak = 1, 0, 0
            for i = 1, STEPS do
                for bin = 1, BINS do
                    local light = frames[i].light[bin]
                    peak = math.max(peak, light)
                    if light > 0.2 then
                        local t = tone(frames[i], bin)
                        least, most = math.min(least, t), math.max(most, t)
                    end
                end
            end
            assert.truthy(peak >= 0.6, name .. " peaks at " .. peak)
            assert.truthy(least <= 0.3, name .. " never shows the first color: " .. least)
            -- Heartbeat's whole edge is the first color; the last one lies over it at the corners.
            assert.truthy(
                most >= (key == "Lustre:heartbeat" and 0.35 or 0.7),
                name .. " never shows the last color: " .. most
            )
        end)
    end)

    -- What one style draws at one moment, piece by piece.
    local function pieces(key, at, place)
        local _, fake = load()
        local lights, edges = {}, {}
        fake.glowStyles["Lustre:" .. key].draw({
            width = place[1],
            height = place[2],
            Light = function(_, where, size, color, alpha)
                lights[#lights + 1] =
                    { at = where, size = size, tone = (color[1] - LO[1]) / (HI[1] - LO[1]), alpha = alpha }
            end,
            Edge = function(_, side, from, to, a0, a1)
                edges[#edges + 1] = { side = side, from = from, to = to, alpha = math.min(a0, a1) }
            end,
            Trail = function() end,
        }, at, LO, HI, place[3])
        return lights, edges
    end

    it("Corner lock grips every corner, brighter than when it lets go", function()
        for _, place in ipairs(PLACES) do
            local _, held = pieces("lock", 0.5, place)
            local _, open = pieces("lock", 0, place)
            assert.equal(8, #held)
            for i, edge in ipairs(held) do
                local length = edge.side % 2 == 1 and place[1] or place[2]
                -- In the corner: at one end of its side, and away from it before the brackets close.
                assert.near(0, math.min(edge.from, 1 - edge.to), 1e-9)
                assert.truthy(math.min(open[i].from, 1 - open[i].to) > 0)
                assert.truthy(edge.alpha > open[i].alpha and edge.alpha > 0.6)
                -- Where the corners are round, the arms on the long sides still show past the curve.
                if place[4] and edge.side % 2 == 1 then
                    assert.truthy((edge.to - edge.from) * length - place[4] >= 4)
                end
            end
        end
    end)

    it("Satellites are three lights in three colors, a third of the way apart", function()
        local bright = {}
        for _, light in ipairs((pieces("satellites", 0, PLACES[1]))) do
            if light.alpha == 1 then
                bright[#bright + 1] = light
            end
        end
        assert.equal(3, #bright)
        for i, light in ipairs(bright) do
            assert.near((i - 1) / 3, light.at, 1e-9)
            assert.near((i - 1) / 2, light.tone, 1e-9)
        end
    end)

    it("Firefly is one bright light with fainter copies behind it", function()
        for i = 0, 99 do
            local lights = pieces("firefly", i / 100, PLACES[1])
            local spark = lights[#lights]
            assert.truthy(#lights >= 5 and spark.alpha >= 0.39, "at " .. i)
            assert.near(1, spark.tone, 1e-9)
            local before = 0
            for n = 2, #lights - 1 do
                assert.truthy(lights[n].alpha < spark.alpha and lights[n].size < spark.size, "at " .. i)
                assert.truthy(lights[n].size > before, "at " .. i)
                before = lights[n].size
            end
        end
    end)

    it("Border glow and Marching ants run from one color to the other and back round the edge", function()
        turns(function(name, _, frames, key)
            if key ~= "Lustre:border" and key ~= "Lustre:ants" then
                return
            end
            for bin = 1, BINS do
                if frames[1].light[bin] > 0.2 then
                    local expected = 1 - math.abs(2 * (bin - 0.5) / BINS - 1)
                    assert.near(expected, tone(frames[1], bin), 0.15, name .. " at " .. bin)
                end
            end
        end)
    end)

    it("draw on an edge with no size yet", function()
        local _, fake = load()
        g.width, g.height = 0, 0
        each(fake.glowStyles, function(_, spec)
            spec.draw(g, 0.16, LO, HI, 12)
        end)
        g.width, g.height = 40, 24
    end)

    -- LuaJIT's own compiler takes memory now and then, so the leanest of a few rounds counts: a table
    -- or a function made by draw would show in every round.
    local function garbage(draw)
        local least = math.huge
        g.width, g.height = 160, 28
        for _ = 1, 8 do
            collectgarbage("collect")
            collectgarbage("stop")
            local before = collectgarbage("count")
            for i = 0, 999 do
                draw(g, i / 1000, LO, HI, 12)
            end
            least = math.min(least, collectgarbage("count") - before)
            collectgarbage("restart")
        end
        g.width, g.height = 40, 24
        return least
    end

    it("make no garbage while drawing", function()
        local _, fake = load()
        each(fake.glowStyles, function(key, spec)
            assert.truthy(garbage(spec.draw) < 1, key)
        end)
        -- The check itself sees a draw that makes a table a frame.
        local kept
        assert.truthy(garbage(function(_, at)
            kept = { at }
        end) > 10)
        assert.is_not_nil(kept)
    end)
end)
