-- The cast bar's decorations (CastBar/SchoolArt.lua): what each school puts where, that a cast makes no garbage, that a
-- strand has no gap where it goes from one depth to the next, and that they stand still when asked to. How far they
-- reach and how much they cover is measured with their pictures in scripts/cast-art.test.ts; how they look is judged
-- on the sheets of scripts/cast-art-sheet.ts and in the game.
local STOPS = { { 1, 0.85, 0.3 }, { 1, 0.54, 0.12 }, { 0.83, 0.19, 0.06 } }

-- Plain objects that keep what they are told and make nothing while they do, so that garbage is the file's own.
local Object = {}
Object.__index = Object
local calls = 0
for _, name in ipairs({ "EnableMouse", "SetSnapToPixelGrid", "SetTexelSnappingBias", "SetAllPoints", "ClearAllPoints" }) do
    Object[name] = function() end
end
local function finite(...)
    calls = calls + 1
    for i = 1, select("#", ...) do
        local v = (select(i, ...))
        assert(type(v) == "number" and v == v and math.abs(v) < 1e5, "not a usable number")
    end
end
function Object:SetPoint(from, _, on, x, y)
    assert(on == "BOTTOMLEFT")
    finite(x, y)
    if from == "CENTER" then
        self.x, self.y = x, y
    elseif from == "BOTTOMLEFT" then
        self.left, self.foot = x, y
    else
        self.right, self.top = x, y
    end
end
function Object:SetSize(w, h)
    finite(w, h)
    assert(w > 0 and h > 0, "no size")
    self.w, self.h = w, h
end
function Object:SetAlpha(a)
    finite(a)
    self.alpha = a
end
function Object:SetTexCoord(l, r, t, b)
    finite(l, r, t, b)
    self.l, self.r, self.t, self.b = l, r, t, b
end
function Object:SetVertexOffset(i, x, y)
    assert(i >= 1 and i <= 4)
    finite(x, y)
    self.off[2 * i - 1], self.off[2 * i] = x, y
end
function Object:SetClipsChildren(on)
    self.clips = on
end
function Object:SetFrameLevel(level)
    finite(level)
    self.level = level
end
function Object:SetGradient(way, from, to)
    assert(way == "HORIZONTAL")
    finite(from.r, from.g, from.b, from.a, to.r, to.g, to.b, to.a)
    self.a1, self.a2 = from.a, to.a
end
function Object:SetShown(on)
    self.shown = on
end
function Object:SetVertexColor(r, g, b)
    finite(r, g, b)
    self.red, self.green, self.blue = r, g, b
end
function Object:Show()
    self.shown = true
end
function Object:Hide()
    self.shown = false
end
function Object:SetTexture(file, wrap)
    self.file, self.wrap = file, wrap
end
function Object:SetBlendMode(mode)
    self.blend = mode
end
local function boot()
    local it = { textures = {}, frames = {} }
    local function new(list, parent)
        local object = setmetatable({ shown = true, alpha = 1, off = {}, parent = parent }, Object)
        list[#list + 1] = object
        return object
    end
    function Object.CreateTexture(parent, _, layer, _, level)
        assert(layer == "ARTWORK" and level >= -8 and level <= 7)
        return new(it.textures, parent)
    end
    local ns = { me = {}, Tints = {} }
    function ns.Texture(name, ext)
        return "Textures/" .. name .. "." .. ext
    end
    function ns.Tints.At(stops, spot)
        return unpack(stops[math.floor(spot * (#stops - 1)) + 1])
    end
    local chunk = assert(loadfile("addons/Lustre/CastBar/SchoolArt.lua"))
    setfenv(
        chunk,
        setmetatable({
            CreateFrame = function(_, _, parent)
                return new(it.frames, parent)
            end,
            CreateColor = function(r, g, b, a)
                return { r = r, g = g, b = b, a = a }
            end,
        }, { __index = _G })
    )
    chunk("Lustre", ns)
    it.CastArt = ns.CastArt
    it.art = ns.CastArt.New(new(it.frames))
    it.inner = new({})
    it.art:Inside(it.inner)
    return it
end

local function cast(art, seconds)
    local frames = math.floor(seconds * 60)
    for i = 1, frames do
        art:Step(1 / 60, i / frames)
    end
end

-- Every piece that shows, with fn(texture).
local function each(it, fn)
    for _, t in ipairs(it.textures) do
        if t.shown and t.w then
            fn(t, t.parent.parent) -- (its canvas is in the frame that clips it)
        end
    end
end

-- The place of a piece's corner: upper left, lower left, upper right, lower right.
local function corner(t, i)
    return t.x + (i <= 2 and -0.5 or 0.5) * t.w + t.off[2 * i - 1],
        t.y + (i % 2 == 1 and 0.5 or -0.5) * t.h + t.off[2 * i]
end

describe("The cast bar's decorations", function()
    it("draw every school in every size, with files that are there", function()
        for _, box in ipairs({ { 285, 27, 0, 0 }, { 200, 12, 0.3, 0 }, { 400, 40, 0.3, 0.3 }, { 120, 6, -0.2, 0.3 } }) do
            local world = boot()
            assert.equal(#world.CastArt.SCHOOLS, 8)
            for _, school in ipairs(world.CastArt.SCHOOLS) do
                local from = #world.textures
                world.art:Lay(unpack(box))
                world.art:Show(school, STOPS, 1)
                cast(world.art, 2.5)
                assert.truthy(#world.textures > from + 2)
                assert.equal(world.art.frame.shown, true)
                assert.equal(world.art.front.shown, true)
                assert.equal(world.art.back.shown, true)
            end
            world.textures[#world.textures + 1] = world.inner
            for _, t in ipairs(world.textures) do
                local file = io.open("addons/Lustre/" .. t.file, "rb")
                assert.truthy(file)
                file:close()
            end
        end
    end)

    it("are cut at the bar: the front within it, what is behind only outside it", function()
        local world = boot()
        world.art:Lay(285, 27, 0, 0)
        world.art:Show("fire", STOPS, 1)
        local clips = world.art.clips
        for _, clip in ipairs(clips) do
            assert.equal(clip.clips, true)
        end
        -- The front and the two parts over the border's line lie edge to edge.
        assert.equal(clips[1].left, 0)
        assert.equal(clips[1].right, 285)
        assert.equal(clips[1].top, clips[2].foot)
        assert.equal(clips[1].foot, clips[3].top)
        assert.truthy(clips[1].foot > 1 and clips[1].foot < 4)
        assert.equal(clips[4].foot, 27)
        assert.equal(clips[5].top, 0)
        world.art:Levels(30, 7, 20)
        assert.equal(world.art.frame.level, 30)
        assert.equal(clips[2].level, 31)
        assert.equal(clips[1].level, 7)
        assert.equal(clips[5].level, 20)
    end)

    it("wind strands round the bar whose pieces meet, also where the depth changes", function()
        local world = boot()
        world.art:Lay(285, 27, 0, 0)
        local clips = world.art.clips
        for school, file in pairs({ fire = "fire", shadow = "smoke", holy = "thread", nature = "vine" }) do
            world.art:Show(school, STOPS, 1)
            cast(world.art, 2)
            -- Left side of each piece -> there is one that ends there.
            local ends, pieces, fronts, backs = {}, 0, 0, 0
            local function key(t, a, b)
                local x1, y1 = corner(t, a)
                local x2, y2 = corner(t, b)
                return string.format("%.2f %.2f %.2f %.2f", x1, y1, x2, y2)
            end
            local lefts = {}
            each(world, function(t, clip)
                if t.file:find("/" .. file .. "%.png") then
                    pieces = pieces + 1
                    fronts = fronts + (clip == clips[1] and 1 or 0)
                    backs = backs + ((clip == clips[4] or clip == clips[5]) and 1 or 0)
                    ends[key(t, 3, 4)] = true
                    lefts[#lefts + 1] = key(t, 1, 2)
                end
            end)
            local free = 0
            for _, left in ipairs(lefts) do
                free = free + (ends[left] and 0 or 1)
            end
            assert.truthy(pieces > 8 and fronts > 3 and backs > 1)
            -- Only where a strand begins or comes out from behind the bar, never all over it.
            assert.truthy(free < pieces / 3)
        end
    end)

    it("keep to slanted ends: the upper edge is shorter where the upper corner is in", function()
        local world = boot()
        world.art:Lay(300, 30, 0.3, 0.1)
        world.art:Show("physical", STOPS, 1)
        local edges = world.art.now.edges
        assert.equal(edges[1].from, 9)
        assert.equal(edges[1].to, 297)
        assert.equal(edges[2].from, 0)
        assert.equal(edges[2].to, 300)
        -- What goes round the bar stays where it is there above and below.
        assert.equal(world.art.now.from, 9)
        assert.equal(world.art.now.to, 297)
        world.art:Lay(300, 30, -0.2, 0)
        assert.equal(edges[1].from, 0)
        assert.equal(edges[2].from, 6)
    end)

    it("light the end of the fill, upright where it is, and as tall as a slanted bar is there", function()
        local world = boot()
        world.art:Way(0, 0, false, 2, 2)
        world.art:Lay(304, 30, 0, 0.3)
        world.art:Show("frost", STOPS, 1)
        local function line(share)
            world.art:Step(0.05, share)
            local x, high = nil, nil
            each(world, function(t)
                if t.file:find("cursor/glow", 1, true) and not t.loose and t.w < 3 then
                    x, high = t.x, math.max(high or 0, t.h)
                end
            end)
            return x, high
        end
        local x, high = line(0.5)
        assert.truthy(math.abs(x - 152) < 1) -- 2 + 300 / 2
        assert.truthy(high > 26 and high < 30)
        x, high = line(0.985) -- the upper corner is 9 in, so only the lower part of the bar is left here
        assert.truthy(math.abs(x - 297.5) < 1)
        assert.truthy(high < 24)
        assert.equal(line(1), nil)
    end)

    it("make nothing while a cast runs", function()
        local world = boot()
        world.art:Way(40, 0, true)
        world.art:Lay(285, 27, 0, 0.2)
        jit.off()
        jit.flush() -- traces of other specs take memory of their own
        for _, school in ipairs(world.CastArt.SCHOOLS) do
            world.art:Show(school, STOPS, 1)
            cast(world.art, 2.5)
            cast(world.art, 30)
            cast(world.art, 2.5) -- what Lua grows once, and the most pieces it ever needs
            local made = #world.textures
            local least = math.huge
            -- LuaJIT takes some memory of its own after other specs, whichever school comes first, and then no more.
            -- What a frame makes would be in every run.
            for _ = 1, 20 do
                world.art:Show(school, STOPS, 1)
                collectgarbage("collect")
                collectgarbage("stop")
                local before = collectgarbage("count")
                cast(world.art, 2.5)
                least = math.min(least, collectgarbage("count") - before)
                collectgarbage("restart")
                if least < 0.5 then
                    break
                end
            end
            assert(least < 0.5, school .. " made " .. least .. " KB")
            assert.equal(#world.textures, made)
        end
        jit.on()
    end)

    it("use the same pieces again for the next cast, and few of them", function()
        local world = boot()
        world.art:Lay(285, 27, 0, 0)
        for _, school in ipairs(world.CastArt.SCHOOLS) do
            world.art:Show(school, STOPS, 1)
            cast(world.art, 2.5)
            local seen = 0
            each(world, function()
                seen = seen + 1
            end)
            assert.truthy(seen < 115)
        end
        local made = #world.textures
        for _, school in ipairs(world.CastArt.SCHOOLS) do
            world.art:Show(school, STOPS, 1)
            cast(world.art, 2.5)
        end
        assert.equal(#world.textures, made)
        world.art:Hide()
        each(world, function()
            error("a piece is left")
        end)
    end)

    it("grow with the cast: ice at the corners, the vine and its leaves behind the end of the fill", function()
        local world = boot()
        world.art:Lay(285, 27, 0, 0)
        local function widest(file)
            local most, count, right = 0, 0, 0
            each(world, function(t)
                if t.file:find(file, 1, true) then
                    most, count = math.max(most, t.w), count + 1
                    right = math.max(right, (corner(t, 3)))
                end
            end)
            return most, count, right
        end
        world.art:Show("frost", STOPS, 1)
        world.art:Step(0.05, 0.1)
        local small = widest("rime")
        world.art:Step(0.05, 1)
        assert.truthy(widest("rime") > small * 1.5)
        world.art:Show("nature", STOPS, 1)
        world.art:Step(0.05, 0.4)
        local _, few, right = widest("leaves")
        assert.truthy(right < 285 * 0.4 + 12)
        _, _, right = widest("vine")
        assert.truthy(right < 285 * 0.4 + 12)
        world.art:Step(0.05, 1)
        local _, many = widest("leaves")
        assert.truthy(many > few)
    end)

    it("follow a fill that begins past an icon or runs from right to left", function()
        for _, case in ipairs({ { 60, 0, false }, { 0, 0, true }, { 0, 60, true } }) do
            local world = boot()
            local low, high = case[1], 285 - case[2]
            world.art:Way(unpack(case))
            world.art:Lay(285, 27, 0, 0)
            for _, school in ipairs({ "fire", "shadow", "nature", "holy", "lightning" }) do
                world.art:Show(school, STOPS, 1)
                for i = 1, 60 do
                    world.art:Step(1 / 60, i / 120)
                end
                local edge = world.art.now.edges[1]
                assert.equal(edge.start, case[3] and high or low)
                assert.equal(edge.start + edge.run, case[3] and low or high)
                -- Strands stay off the icon and behind the end of the fill.
                local head = edge.start + edge.run / 2
                each(world, function(t)
                    if not t.loose and math.max(t.a1, t.a2) > 0.05 then
                        assert.truthy(t.x > low - 9 and t.x < high + 9)
                        assert.truthy((t.x - head) * edge.dir < 24)
                    end
                end)
            end
        end
    end)

    it("keep the pattern in the fill where it is while the fill grows", function()
        for _, back in ipairs({ false, true }) do
            local world = boot()
            world.art:Way(0, 0, back)
            world.art:Lay(285, 27, 0, 0)
            world.art:Show("frost", STOPS, 1)
            world.art:Step(0.05, 0.25)
            local l, r = world.inner.l, world.inner.r
            world.art:Step(0.05, 0.75)
            if back then
                assert.equal(world.inner.r, r)
            else
                assert.equal(world.inner.l, l)
            end
            assert.truthy(math.abs((world.inner.r - world.inner.l) / (r - l) - 3) < 0.001)
            assert.truthy(world.inner.alpha < 0.5)
            world.art:Hide()
            assert.equal(world.inner.shown, false)
        end
    end)

    it("stand still and full-grown while motion is off, and go on when it is back", function()
        local world = boot()
        world.art:Lay(285, 27, 0, 0)
        for _, school in ipairs(world.CastArt.SCHOOLS) do
            world.art:Show(school, STOPS, 1)
            world.art:Rest(0.5)
            assert.equal(world.art.now.share, 1)
            assert.equal(world.art.frame.alpha, 1)
            -- The game pulls the pattern along with the fill, so its part of the picture has to follow. No piece does.
            local wide, before = world.inner.r - world.inner.l, calls
            world.art:Rest(0.25)
            assert.equal(calls, before + 2)
            assert.truthy(math.abs(wide / (world.inner.r - world.inner.l) - 2) < 0.001)
            world.art:Step(0.016, 0.3)
            assert.truthy(calls > before)
            assert.equal(world.art.now.share, 0.3)
        end
    end)

    it("show nothing for a spell without art, no colors, no strength or no size", function()
        local world = boot()
        world.art:Show("fire", STOPS, 1)
        assert.equal(world.art.frame.shown, false)
        world.art:Lay(285, 27)
        for _, case in ipairs({ { "crafts", STOPS, 1 }, { "fire", {}, 1 }, { "fire", nil, 1 }, { "fire", STOPS, 0 } }) do
            world.art:Show("holy", STOPS, 1)
            assert.equal(world.art.frame.shown, true)
            world.art:Show(case[1], case[2], case[3])
            assert.equal(world.art.frame.shown, false)
            world.art:Step(0.016, 0.5)
            world.art:Rest()
        end
        world.art:Show("holy", STOPS)
        world.art:Hide()
        assert.equal(world.art.frame.shown, false)
    end)

    it("take light, middle and dark from any colors, also from one", function()
        local world = boot()
        world.art:Lay(285, 27, 0, 0)
        local function sum(color)
            return color[1] + color[2] + color[3]
        end
        for _, stops in ipairs({ STOPS, { STOPS[3], STOPS[2], STOPS[1] }, { { 0.2, 0.4, 0.9 } }, { { 0, 0, 0 } } }) do
            world.art:Show("fire", stops, 1)
            local c = world.art.now.colors
            assert.truthy(sum(c.light) > sum(c.mid))
            assert.truthy(sum(c.mid) > sum(c.deep))
            assert.truthy(sum(c.deep) >= sum(c.dark))
        end
    end)

    it("get smaller and fainter with less strength, and come softly", function()
        local world = boot()
        world.art:Lay(285, 27, 0, 0)
        world.art:Show("shadow", STOPS, 1)
        local set = world.art.now
        local k = set.k
        assert.equal(world.art.frame.alpha, 0)
        world.art:Step(0.05, 0.1)
        assert.truthy(world.art.frame.alpha > 0 and world.art.frame.alpha < 0.5)
        world.art:Show("shadow", STOPS, 0.25)
        cast(world.art, 1)
        assert.truthy(set.k < k and world.art.frame.alpha < 0.7)
    end)
end)
