-- The Cursor page's three parts (Cursor/): that nothing runs while they are off, when each shows, what the trail keeps
-- of a fast hand, the ring's cooldowns, DaylightUI's own ring, and the page. How it looks is judged on the sheet of
-- scripts/cursor-textures.ts and in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")

-- saved = settings under cursor; theirs = DaylightUI's own ring is on. Answers { session, world, env, fake, ns, seen }
-- and:
--   root()        the frame all of it hangs on, or nil before there is one
--   frame(n, dt)  runs n frames of the game: the scripts, and the timers when none runs
--   move(x, y)    puts the pointer there, in units
--   set(key, value), events() = how many events ours listens to, polls() = how many timers run
local function boot(saved, theirs, before)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, made = {}, cooldowns = {} }
    world.now = 100
    local create = env.CreateFrame
    env.CreateFrame = function(kind, ...)
        local frame = create(kind == "Cooldown" and "Frame" or kind, ...) -- the stubs have no cooldown
        it.made[#it.made + 1] = frame
        if kind == "Cooldown" then
            it.cooldowns[#it.cooldowns + 1] = frame
            for _, name in ipairs({
                "SetDrawSwipe",
                "SetDrawEdge",
                "SetDrawBling",
                "SetHideCountdownNumbers",
                "SetSwipeTexture",
                "SetSwipeColor",
            }) do
                frame[name] = function() end
            end
            function frame.SetReverse(self, on)
                self.reverse = on
            end
            function frame.SetCooldown(self, start, seconds)
                self.runs = { start, seconds }
            end
            function frame.SetCooldownFromDurationObject(self, left)
                self.runs = left
            end
            function frame.Clear(self)
                self.runs = nil
            end
        end
        return frame
    end
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    env.C_Spell = env.C_Spell or {}
    env.C_Spell.GetSpellCooldown = function()
        return { isActive = it.active == true }
    end
    env.C_Spell.GetSpellCooldownDuration = function(spell)
        return { spell = spell }
    end
    env.UnitCastingInfo = function()
        return unpack(it.casting or {}, 1, 5)
    end
    env.UnitChannelInfo = function()
        return unpack(it.channel or {}, 1, 5)
    end
    env.UnitCastingDuration = function()
        return { cast = true }
    end
    local dui = Daylight.install(session, { saved = { Lustre = { cursor = saved } } })
    it.dui, it.fake = dui, dui.fake
    dui.fake.addScope("QoL", { cursorRing = theirs == true })
    dui.fake.addRow("QoL", { type = "toggle", path = "cursorRing", label = "Cursor ring", default = false })
    if before then
        before(it)
    end
    it.ns = session:load("Lustre")
    dui.fake.login()
    session:flush()

    function it.root()
        for _, frame in ipairs(it.made) do
            if frame:GetFrameStrata() == "TOOLTIP" and frame:GetParent() == env.UIParent then
                return frame
            end
        end
    end
    function it.running()
        local root = it.root()
        return root ~= nil and root:GetScript("OnUpdate") ~= nil and root:IsShown()
    end
    function it.polls()
        local n = 0
        for _, ticker in ipairs(world.tickers or {}) do
            n = n + (ticker.cancelled and 0 or 1)
        end
        return n
    end
    function it.frame(n, dt)
        for _ = 1, n or 1 do
            world.now = world.now + (dt or 0.02)
            if it.running() then
                session:script(it.root(), "OnUpdate", dt or 0.02)
            else
                for _, ticker in ipairs(world.tickers or {}) do
                    if not ticker.cancelled then
                        ticker.fn(ticker)
                    end
                end
            end
        end
    end
    function it.move(x, y)
        local scale = env.UIParent:GetEffectiveScale()
        world.cursor = { x * scale, y * scale }
    end
    function it.set(key, value)
        it.ns.Set("cursor." .. key, value)
        session:flush()
    end
    function it.events()
        local n = 0
        for _, event in ipairs({ "PLAYER_STARTED_LOOKING", "SPELL_UPDATE_COOLDOWN", "UNIT_SPELLCAST_START" }) do
            for frame in pairs(world.events[event] or {}) do
                n = n + (frame ~= nil and 1 or 0)
            end
        end
        return n
    end
    -- The part's frame on the root that shows, by the order they were made in.
    function it.shown()
        local n = 0
        for _, frame in ipairs(it.made) do
            if frame:GetParent() == it.root() and frame:IsVisible() and frame:GetAlpha() > 0 then
                n = n + 1
            end
        end
        return n
    end
    return it
end

local function on(part, more)
    local set = { on = true }
    for key, value in pairs(more or {}) do
        set[key] = value
    end
    return { [part] = set }
end

describe("the cursor: off", function()
    it("has no frame, no script, no event and no timer", function()
        local t = boot({})
        assert.equals(nil, t.root())
        assert.equals(0, t.events())
        assert.equals(0, t.polls())
        assert.equals(0, #t.cooldowns)
        assert.equals(0, #t.fake.held)
        assert.equals(0, #t.seen)
    end)

    it("leaves nothing running once it is turned off again", function()
        for _, part in ipairs({ "around", "trail", "ring" }) do
            local t = boot(on(part))
            assert.truthy(t.root())
            t.frame(3)
            t.set(part .. ".on", false)
            assert.falsy(t.running())
            assert.falsy(t.root():IsShown())
            assert.equals(0, t.events())
            assert.equals(0, t.polls())
            assert.equals(0, #t.fake.held)
        end
    end)

    it("stops, says so once, and gives DaylightUI's ring back after an error", function()
        local t = boot(on("ring"), true)
        t.env.GetCursorPosition = function()
            error("a broken pointer", 0)
        end
        t.frame(3)
        assert.equals(1, #t.seen)
        assert.falsy(t.running())
        assert.equals(true, t.dui.API.GetSetting("QoL", "cursorRing"))
        assert.truthy(t.ns.cursorError)
    end)
end)

describe("the cursor: when it shows", function()
    it("takes no mouse, and every look of every part draws without an error", function()
        local t = boot(on("around"))
        for _, look in ipairs(t.ns.CursorAround.LOOKS) do
            t.set("around.look", look.id)
            for i = 1, 40 do
                t.move(300 + i * 9, 300)
                t.frame()
            end
        end
        t.set("trail.on", true)
        for _, look in ipairs(t.ns.CursorTrail.LOOKS) do
            t.set("trail.look", look.id)
            for i = 1, 60 do
                t.move(300 + 200 * math.sin(i / 3), 300 + 100 * math.sin(i / 2))
                t.frame()
            end
        end
        assert.equals(0, #t.seen)
        assert.truthy(#t.ns.CursorAround.LOOKS >= 8)
        assert.truthy(#t.ns.CursorTrail.LOOKS >= 6)
        assert.falsy(t.root():IsMouseEnabled())
    end)

    it("follows the pointer at any scale of the interface", function()
        local t = boot(on("around"), false, function(it)
            it.env.UIParent:SetScale(0.64)
        end)
        t.move(400, 250)
        t.frame(2)
        local frame
        for _, one in ipairs(t.made) do
            frame = one:GetParent() == t.root() and one or frame
        end
        local point = frame._points[#frame._points]
        assert.truthy(math.abs(point[4] - 400) < 0.01 and math.abs(point[5] - 250) < 0.01)
    end)

    it("only while the mouse moves: a timer waits for it, and draws nothing meanwhile", function()
        local t = boot(on("around", { when = "move", stay = 1 }))
        t.move(100, 100)
        t.frame(5)
        assert.falsy(t.running())
        assert.equals(1, t.polls())
        t.move(140, 100)
        t.frame(3)
        assert.truthy(t.running())
        assert.equals(0, t.polls())
        assert.equals(1, t.shown())
        t.frame(80) -- 1.6 seconds without a move
        assert.falsy(t.running())
        assert.equals(1, t.polls())
    end)

    it("when it is shaken, but not when it goes one way or back once", function()
        local t = boot(on("around", { when = "shake" }))
        for i = 0, 20 do
            t.move(100 + i * 40, 100)
            t.frame()
        end
        for i = 20, 0, -1 do
            t.move(100 + i * 40, 100)
            t.frame()
        end
        t.frame(2)
        assert.falsy(t.running())
        for i = 1, 12 do
            t.move(i % 2 == 0 and 100 or 260, 100)
            t.frame(4)
        end
        assert.truthy(t.running())
        assert.equals(1, t.shown())
    end)

    it("when it moves after a rest", function()
        local t = boot(on("around", { when = "rest" }))
        t.move(100, 100)
        t.frame(10)
        t.move(130, 100)
        t.frame(2)
        t.frame(400) -- the first move after the login counted; now it is gone
        assert.falsy(t.running())
        t.move(150, 100)
        t.frame(2)
        assert.truthy(t.running())
    end)

    it("in combat, and then no timer runs outside one", function()
        local t = boot(on("around", { when = "combat" }))
        t.frame(3)
        assert.falsy(t.running())
        assert.equals(0, t.polls())
        t.session:fire("PLAYER_REGEN_DISABLED")
        t.frame(3)
        assert.equals(1, t.shown())
        t.session:fire("PLAYER_REGEN_ENABLED")
        t.frame(60)
        assert.falsy(t.running())
    end)

    it("is gone while the mouse turns the camera, not for a click, and comes back", function()
        local t = boot(on("around"))
        t.frame(10)
        t.session:fire("PLAYER_STARTED_TURNING")
        t.frame(2)
        assert.equals(1, t.shown())
        t.frame(20)
        assert.equals(0, t.shown())
        t.session:fire("PLAYER_STOPPED_TURNING")
        t.frame(3)
        assert.equals(1, t.shown())
        -- The end was missed: the pointer moves, so nothing turns.
        t.session:fire("PLAYER_STARTED_LOOKING")
        t.frame(20)
        assert.equals(0, t.shown())
        t.move(500, 500)
        t.frame(3)
        assert.equals(1, t.shown())
    end)

    it("stays gone until both mouse buttons are let go", function()
        local t = boot(on("around"))
        t.frame(10)
        t.session:fire("PLAYER_STARTED_TURNING")
        t.session:fire("PLAYER_STARTED_LOOKING")
        t.frame(20)
        assert.equals(0, t.shown())
        t.session:fire("PLAYER_STOPPED_LOOKING")
        t.frame(5)
        assert.equals(0, t.shown())
        t.session:fire("PLAYER_STOPPED_TURNING")
        t.frame(5)
        assert.equals(1, t.shown())
    end)

    -- Which trail the root has, and whether one of its strips lies between these two places.
    local function crosses(t, from, to)
        for _, one in ipairs(t.trails) do
            for i = one.first, one.last do
                local x = one.px[(i - 1) % t.ns.CursorTrail.SLOTS + 1]
                if x > from and x < to then
                    return true
                end
            end
        end
        return false
    end
    local function withTrail()
        local t = boot({})
        t.trails = {}
        local new = t.ns.CursorTrail.New
        t.ns.CursorTrail.New = function(...)
            local o = new(...)
            t.trails[#t.trails + 1] = o
            return o
        end
        t.move(100, 100)
        t.set("trail.on", true)
        for i = 1, 5 do
            t.move(100 + 10 * i, 100)
            t.frame()
        end
        assert.equals(1, #t.trails)
        return t
    end

    it("draws no line across the screen after the interface was hidden", function()
        local t = withTrail()
        t.world.now = t.world.now + 5 -- no frame runs meanwhile
        t.move(900, 100)
        t.frame(3)
        assert.falsy(crosses(t, 160, 890))
    end)

    it("leaves no gap in the trail at a click", function()
        local t = withTrail()
        t.session:fire("PLAYER_STARTED_LOOKING")
        t.frame(2)
        t.session:fire("PLAYER_STOPPED_LOOKING")
        t.move(250, 100)
        t.frame()
        assert.truthy(crosses(t, 170, 230))
    end)

    it("is gone in a film", function()
        local t = boot(on("around"))
        t.frame(10)
        t.session:fire("CINEMATIC_START")
        t.frame(2)
        assert.equals(0, t.shown())
        t.session:fire("CINEMATIC_STOP")
        t.frame(2)
        assert.equals(1, t.shown())
    end)

    it("stands still, without a trail, while DaylightUI's Motion switch is off", function()
        local t = boot({ around = { on = true }, trail = { on = true } }, false, function(it)
            it.fake.motion = false
        end)
        assert.equals(false, t.ns.Cursor.Look("around").moves)
        for i = 1, 20 do
            t.move(100 + 20 * i, 100)
            t.frame()
        end
        assert.equals(1, t.shown()) -- the trail has no frame at all
        assert.truthy(t.running()) -- it still follows the pointer
    end)
end)

-- A trail by itself, on a frame of its own.
local function trail(set)
    local t = boot({})
    local Trail = t.ns.CursorTrail
    local root = t.env.CreateFrame("Frame", nil, t.env.UIParent)
    root:SetAllPoints(t.env.UIParent)
    local o = Trail.New(root)
    local all = { look = "light", length = 300, width = 10, stay = 1, density = 1, color = "accent", opacity = 0.5 }
    for key, value in pairs(set or {}) do
        all[key] = value
    end
    Trail.Set(o, all)
    return Trail, o, t
end

describe("the trail", function()
    it("fills the way of a fast hand at even distances, on a curve", function()
        local Trail, o = trail()
        Trail.Step(o, 0.02, 100, 100)
        Trail.Step(o, 0.02, 200, 100)
        Trail.Step(o, 0.02, 260, 180)
        local last, count = nil, 0
        for i = o.first, o.last do
            local slot = (i - 1) % Trail.SLOTS + 1
            if last then
                local gap = math.sqrt((o.px[slot] - o.px[last]) ^ 2 + (o.py[slot] - o.py[last]) ^ 2)
                assert.truthy(gap > 1 and gap < 2.2 * o.gap)
                assert.truthy(o.born[slot] >= o.born[last])
            end
            last, count = slot, count + 1
        end
        assert.truthy(count >= 25)
    end)

    it("never keeps more marks than there are textures for, however far the pointer jumps", function()
        for _, look in ipairs({ "ribbon", "sparks" }) do
            local Trail, o, t = trail({ look = look, density = 3 })
            Trail.Step(o, 0.02, 0, 0)
            for i = 1, 30 do
                Trail.Step(o, 0.02, i % 2 * 5000, i * 30)
                assert.truthy(o.last - o.first < Trail.SLOTS)
            end
            assert.equals(0, #t.seen)
        end
    end)

    it("joins its strips: one ends where the next begins", function()
        local Trail, o = trail({ look = "ribbon" })
        for i = 0, 8 do
            Trail.Step(o, 0.02, 100 + 30 * i, 100 + 20 * math.sin(i))
        end
        local function corner(strip, i, x, y) -- of a texture one unit large
            local p, off = strip.body._points[#strip.body._points], strip.body._vertexOffset[i]
            return p[4] + x + (off[1] or off.x), p[5] + y + (off[2] or off.y)
        end
        local joined = 0
        for i = o.first + 2, o.last do
            local a, b = o.strips[(i - 2) % Trail.SLOTS + 1], o.strips[(i - 1) % Trail.SLOTS + 1]
            local ax, ay = corner(a, 3, 0.5, 0.5)
            local bx, by = corner(b, 1, -0.5, 0.5)
            assert.truthy(math.abs(ax - bx) < 0.001 and math.abs(ay - by) < 0.001)
            joined = joined + 1
        end
        assert.truthy(joined > 10)
    end)

    it("has room for every piece the density slider asks for, at the length it comes with", function()
        local t = boot({})
        for _, look in ipairs(t.ns.CursorTrail.LOOKS) do
            if look.gap then
                -- 2 is the end of the slider
                assert.truthy(look.gap / 2 >= t.ns.Default("cursor.trail.length") / t.ns.CursorTrail.SLOTS)
            end
        end
    end)

    it("is gone after its time, and as bright as the opacity says", function()
        local Trail, o = trail({ stay = 0.5 })
        assert.equals(0.5, o.frame:GetAlpha())
        Trail.Step(o, 0.02, 100, 100)
        assert.equals(true, Trail.Step(o, 0.02, 180, 100))
        local shows
        for _ = 1, 40 do
            shows = Trail.Step(o, 0.02, 180, 100)
        end
        assert.equals(false, shows)
        for _, strip in ipairs(o.strips) do
            assert.falsy(strip.body:IsShown())
        end
    end)

    it("does not join over a break", function()
        local Trail, o = trail()
        Trail.Step(o, 0.02, 100, 100)
        Trail.Step(o, 0.02, 150, 100)
        Trail.Break(o)
        Trail.Step(o, 0.02, 900, 700)
        Trail.Step(o, 0.02, 950, 700)
        for i = o.first, o.last do
            local x = o.px[(i - 1) % Trail.SLOTS + 1]
            assert.truthy(x <= 150 or x >= 900)
        end
    end)

    it("makes no table and no function while it runs", function()
        local ids = { "light", "ribbon", "comet", "colors", "sparks", "dust", "smoke", "ripples" }
        assert.equals(#select(1, trail()).LOOKS, #ids)
        for _, look in ipairs(ids) do
            local Trail, o = trail({ look = look })
            for name in pairs({
                SetRotation = 1,
                SetPoint = 1,
                SetVertexOffset = 1,
                SetVertexColor = 1,
                SetAlpha = 1,
                SetSize = 1,
                SetShown = 1,
            }) do
                for _, strip in ipairs(#o.strips > 0 and o.strips or o.pieces) do
                    for _, layer in ipairs({ "under", "body", "light" }) do
                        if strip[layer] then
                            strip[layer][name] = function() end -- the stub's own keep what they are given
                        end
                    end
                end
                for _, layer in ipairs({ "under", "body", "light" }) do
                    if o.head then
                        o.head[layer][name] = function() end
                    end
                end
            end
            local function round()
                for i = 1, 400 do
                    Trail.Step(o, 0.02, 500 + 300 * math.sin(i / 7), 400 + 200 * math.cos(i / 5))
                end
            end
            round()
            jit.off() -- its compiled code would count
            jit.flush()
            collectgarbage()
            collectgarbage("stop")
            local was = collectgarbage("count")
            round()
            local grew = collectgarbage("count") - was
            collectgarbage("restart")
            jit.on()
            assert.truthy(grew < 5) -- KB in 400 frames
        end
    end)
end)

describe("the looks around the pointer", function()
    it("make no table and no function while they run", function()
        local t = boot({})
        local Around = t.ns.CursorAround
        for _, look in ipairs(Around.LOOKS) do
            local o = Around.New(t.env.UIParent)
            Around.Set(o, { look = look.id, distance = 30, size = 12, speed = 2, count = 4, color = "accent" })
            local quiet = { "SetPoint", "SetAlpha", "SetSize", "SetRotation", "SetVertexColor", "SetTexCoord" }
            quiet[#quiet + 1], quiet[#quiet + 2] = "SetVertexOffset", "SetDrawLayer"
            for _, name in ipairs(quiet) do -- the stub's own keep what they are given
                o.frame[name] = function() end
                for _, p in ipairs(o.pieces) do
                    for _, layer in ipairs({ "under", "body", "light" }) do
                        if p[layer] then
                            p[layer][name] = function() end
                        end
                    end
                end
            end
            jit.off()
            jit.flush()
            collectgarbage()
            collectgarbage("stop")
            local was = collectgarbage("count")
            for i = 1, 300 do
                Around.Step(o, 0.02, i, i)
            end
            local grew = collectgarbage("count") - was
            collectgarbage("restart")
            jit.on()
            assert.truthy(grew < 5)
        end
    end)
end)

-- What circles the pointer in space: how it goes there, piece by piece.
describe("the looks in space", function()
    local SPACE = { orbs = 8, atom = 6, runes = 1, stars = 1 } -- how many pieces make one that goes round
    local function made(id, set)
        local t = boot({})
        local Around = t.ns.CursorAround
        local o = Around.New(t.env.UIParent)
        local all = { look = id, distance = 100, size = 10, speed = 1, count = 4, color = "accent" }
        for key, value in pairs(set or {}) do
            all[key] = value
        end
        Around.Set(o, all)
        return Around, o, t
    end
    -- Where a piece is, how high it is drawn, and in which order it lies.
    local function seen(p)
        local at = p.body._points[#p.body._points]
        local offset, high = p.body._vertexOffset, p.body:GetHeight()
        if p.slants then
            high = offset[1][2] - offset[2][2] + 1
        end
        local layer, level = p.body:GetDrawLayer()
        return at[4], at[5], high, (layer == "ARTWORK" and 100 or 0) + level, p.body:GetAlpha()
    end

    it("are these four, and no path is drawn", function()
        local t = boot({})
        for _, look in ipairs(t.ns.CursorAround.LOOKS) do
            assert.equals(SPACE[look.id] ~= nil, look.space == true)
        end
        local _, o = made("atom")
        assert.equals(12, o.used) -- two orbs with their tails
        for i = 1, o.used do
            assert.falsy(string.find(tostring(o.pieces[i].body:GetTexture()), "orbit", 1, true))
        end
    end)

    it("are larger, brighter and on top in front, and smaller, dimmer and below behind", function()
        for id in pairs(SPACE) do
            local Around, o = made(id)
            local near, far
            for _ = 1, 600 do
                Around.Step(o, 0.02, 500, 500)
                local x, y, high, order, alpha = seen(o.pieces[1])
                local now = { high = high, order = order, alpha = alpha }
                assert.truthy(x * x + y * y < 125 * 125) -- the page's example counts on it
                near = (not near or order > near.order) and now or near
                far = (not far or order < far.order) and now or far
            end
            assert.truthy(near.order > far.order + 100)
            assert.truthy(near.alpha > 1.7 * far.alpha)
            if id ~= "stars" then -- those nod as well
                assert.truthy(near.high > 1.5 * far.high)
            end
        end
    end)

    it("move smoothly, and none stays at one distance as on a flat ring", function()
        for id in pairs(SPACE) do
            local Around, o = made(id)
            local px, py
            local least, most = math.huge, 0
            for _ = 1, 600 do
                Around.Step(o, 0.02, 500, 500)
                local x, y = seen(o.pieces[1])
                if px then
                    assert.truthy(math.abs(x - px) + math.abs(y - py) < 16)
                end
                px, py = x, y
                local r = math.sqrt(x * x + y * y)
                least, most = math.min(least, r), math.max(most, r)
            end
            assert.truthy(most > 1.4 * least)
        end
    end)

    it("never lie on top of one another", function()
        for id, each in pairs(SPACE) do
            local Around, o = made(id)
            local least = math.huge
            for _ = 1, 1500 do
                Around.Step(o, 0.02, 500, 500)
                for i = 1, o.used, each do
                    for j = i + each, o.used, each do
                        local ax, ay = seen(o.pieces[i])
                        local bx, by = seen(o.pieces[j])
                        least = math.min(least, math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2))
                    end
                end
            end
            assert.truthy(least > 20) -- of 100, the distance from the pointer
        end
    end)

    it("go round the middle of the pointer's picture, the others round its tip", function()
        local Around, o = made("orbs")
        Around.Step(o, 0, 300, 200)
        local at = o.frame._points[#o.frame._points]
        assert.equals(300 + Around.MIDDLE.x, at[4])
        assert.equals(200 + Around.MIDDLE.y, at[5])
        Around.Set(o, { look = "spark", distance = 30, size = 10, speed = 1, color = "accent" })
        Around.Step(o, 0, 300, 200)
        at = o.frame._points[#o.frame._points]
        assert.equals(300, at[4])
    end)

    it("leave no slant and no depth behind for the next look", function()
        for id in pairs(SPACE) do
            local Around, o = made(id)
            Around.Step(o, 0.02, 300, 200)
            Around.Set(o, { look = "spark", distance = 30, size = 10, speed = 1, color = "accent" })
            for i = 1, o.used do
                local p = o.pieces[i]
                for corner = 1, 4 do
                    local offset = p.body._vertexOffset and p.body._vertexOffset[corner] or { 0, 0 }
                    assert.truthy(offset[1] == 0 and offset[2] == 0)
                end
                assert.equals("ARTWORK", (p.body:GetDrawLayer()))
                assert.equals("OVERLAY", (p.light:GetDrawLayer()))
            end
        end
    end)

    it("stand still, front and back both to be seen, while Motion effects is off", function()
        for id, each in pairs(SPACE) do
            local Around, o = made(id, { moves = false })
            local x, y = seen(o.pieces[1])
            Around.Step(o, 0.5, 300, 200)
            local x2, y2 = seen(o.pieces[1])
            assert.truthy(x == x2 and y == y2)
            local low, high = math.huge, -math.huge
            for i = 1, o.used, each do
                local _, _, _, order = seen(o.pieces[i])
                low, high = math.min(low, order), math.max(high, order)
            end
            assert.truthy(high - low > 90)
        end
    end)
end)

describe("the size of what is round the pointer", function()
    it("comes smaller than it did, can be smaller still, and one the player picked is kept", function()
        local t = boot({})
        assert.truthy(t.ns.Default("cursor.around.distance") < 34 and t.ns.Default("cursor.around.size") < 14)
        t = boot(on("around", { distance = 40, size = 20 }))
        local set = t.ns.Cursor.Look("around")
        assert.equals(40, set.distance)
        assert.equals(20, set.size)
        for _, look in ipairs(t.ns.CursorAround.LOOKS) do
            t.ns.Set("cursor.around.look", look.id)
            t.set("around.distance", 6)
            t.set("around.size", 3)
            t.frame(20)
        end
        assert.equals(0, #t.seen)
    end)
end)

describe("the ring", function()
    it("shows the global cooldown and a cast on two rings, fed as plain times where they are known", function()
        local t = boot(on("ring"))
        assert.equals(2, #t.cooldowns)
        t.active = true
        t.session:fire("SPELL_UPDATE_COOLDOWN")
        assert.equals(29515, t.cooldowns[1].runs.spell)
        t.casting = { "Frostbolt", "Frostbolt", 1, 99000, 102000 }
        t.session:fire("UNIT_SPELLCAST_START", "player")
        assert.equals(99, t.cooldowns[2].runs[1])
        assert.equals(3, t.cooldowns[2].runs[2])
        assert.equals(true, t.cooldowns[2].reverse)
        t.frame(3)
        t.casting, t.channel = nil, { "Blizzard", "Blizzard", 1, 100000, 108000 }
        t.session:fire("UNIT_SPELLCAST_CHANNEL_START", "player")
        assert.equals(8, t.cooldowns[2].runs[2])
        assert.equals(false, t.cooldowns[2].reverse)
        t.channel = nil
        t.session:fire("UNIT_SPELLCAST_CHANNEL_STOP", "player")
        assert.equals(nil, t.cooldowns[2].runs)
        assert.equals(0, #t.seen)
    end)

    it("hands a secret cast on to the game's own swipe, without a look into it", function()
        local t = boot(on("ring"))
        local secret = Harness.secret
        t.casting = { secret("x"), secret("x"), secret(1), secret(99000), secret(102000) }
        t.session:fire("UNIT_SPELLCAST_START", "player")
        assert.equals(true, t.cooldowns[2].runs.cast)
        t.frame(5)
        assert.equals(0, #t.seen)
    end)

    it("listens to neither when they are off", function()
        local t = boot(on("ring", { gcd = false, cast = false }))
        assert.equals(1, t.events())
    end)
end)

describe("DaylightUI's own cursor ring", function()
    local function theirs(t)
        return t.dui.API.GetSetting("QoL", "cursorRing")
    end

    it("rests while ours is on, is never saved off, and comes back", function()
        local t = boot({}, true)
        t.set("ring.on", true)
        assert.equals(false, theirs(t))
        assert.equals(1, #t.fake.held)
        assert.falsy(t.ns.Cursor.RingWaits())
        t.set("ring.on", false)
        assert.equals(true, theirs(t))
        assert.equals(0, #t.fake.held)
    end)

    it("is left alone by the other two parts", function()
        local t = boot({ around = { on = true }, trail = { on = true } }, true)
        assert.equals(true, theirs(t))
        assert.equals(0, #t.fake.held)
    end)

    it("wins when the player turns it back on: ours waits, until that is turned off or ours on again", function()
        local t = boot(on("ring"), true)
        t.fake.playerSets("QoL", "cursorRing", true)
        t.session:flush()
        assert.truthy(t.ns.Cursor.RingWaits())
        assert.equals(true, theirs(t))
        assert.falsy(t.running())
        t.fake.playerSets("QoL", "cursorRing", false)
        t.session:flush()
        assert.falsy(t.ns.Cursor.RingWaits())
        assert.truthy(t.running())
        t.fake.playerSets("QoL", "cursorRing", true)
        t.session:flush()
        t.set("ring.on", false)
        t.set("ring.on", true)
        assert.falsy(t.ns.Cursor.RingWaits())
        assert.equals(false, theirs(t))
    end)

    it("goes on showing in a fight, as DaylightUI hears of it after one: ours waits until then", function()
        local t = boot({}, true)
        t.world.combat = true
        t.set("ring.on", true)
        assert.equals(false, theirs(t))
        assert.truthy(t.ns.Cursor.RingWaits())
        assert.truthy(t.ns.Cursor.AfterFight())
        assert.falsy(t.running())
        t.world.combat = false
        t.session:fire("PLAYER_REGEN_ENABLED")
        t.session:flush()
        assert.falsy(t.ns.Cursor.RingWaits())
        assert.truthy(t.running())
        -- The player turns theirs off in a fight.
        t.fake.playerSets("QoL", "cursorRing", true)
        t.session:flush()
        t.world.combat = true
        t.fake.playerSets("QoL", "cursorRing", false)
        t.session:flush()
        assert.falsy(t.running())
        t.world.combat = false
        t.session:fire("PLAYER_REGEN_ENABLED")
        t.session:flush()
        assert.truthy(t.running())
    end)

    it("does not keep ours waiting when it cannot show: Quality of Life is off", function()
        local t = boot({ theirsKept = true, ring = { on = true } }, true, function(it)
            it.fake.modules.QoL.enabled = false
        end)
        assert.falsy(t.ns.Cursor.RingWaits())
        assert.truthy(t.running())
    end)

    it("is held off once another plugin lets it go", function()
        local t = boot({}, false, function(it)
            it.fake.otherHolds["QoL.cursorRing"] = true
        end)
        t.set("ring.on", true)
        assert.truthy(t.running())
        t.fake.otherHolds["QoL.cursorRing"] = nil
        t.fake.modules.QoL.db.cursorRing = true
        t.fake.fire("SettingChanged", "QoL", "cursorRing", true, "hold")
        t.session:flush()
        assert.equals(false, theirs(t))
        assert.falsy(t.ns.Cursor.RingWaits())
        assert.truthy(t.running())
    end)

    it("never shows beside ours, even when another plugin holds it on", function()
        local t = boot({}, true, function(it)
            it.fake.otherHolds["QoL.cursorRing"] = true
        end)
        t.set("ring.on", true)
        assert.truthy(t.ns.Cursor.RingWaits())
        assert.falsy(t.running())
    end)
end)

describe("the Cursor page", function()
    local function open(saved, ring)
        local t = boot(saved or {}, ring)
        t.page = Pages.open(t.session, t.dui, "Lustre.cursor")
        t.page.refresh()
        function t.has(label)
            for _, one in ipairs(t.page.shown()) do
                if one == label then
                    return true
                end
            end
            return false
        end
        function t.click(label, tile)
            t.page.click(label, tile)
            t.session:flush()
            t.page.refresh()
        end
        return t
    end

    it("has a switch for each part, and shows the settings of the one it is about", function()
        local t = open()
        for _, label in ipairs({ "Around the cursor", "Trail", "Ring", "Settings for", "Opacity" }) do
            assert.truthy(t.has(label))
        end
        assert.falsy(t.has("Opacity of the trail"))
        t.click("Trail")
        assert.equals(true, t.ns.Get("cursor.trail.on"))
        assert.equals("trail", t.ns.Get("cursor.place"))
        assert.truthy(t.has("Opacity of the trail"))
        assert.falsy(t.has("Distance from the cursor"))
        t.click("Undo the last change")
        assert.equals(false, t.ns.Get("cursor.trail.on"))
        assert.equals("around", t.ns.Get("cursor.place"))
        assert.equals(0, #t.seen)
    end)

    it("has DaylightUI's rows for plain settings, units on the numbers, and none for what the page is about", function()
        local t = open()
        local shown, units = t.fake.openPage("Lustre.cursor"), {}
        for _, row in ipairs(t.page.rows) do
            local item = row.item
            if item.type == "slider" then
                units[string.gsub(item.key, "^cursor%.", "")] = item.unit
            elseif item.type == "dropdown" then
                assert.equals(t.ns.Default(item.key), item.default)
            end
            assert.is_true(item.key ~= "cursor.place")
        end
        for name, unit in pairs({
            ["around.distance"] = "px",
            ["around.size"] = "px",
            ["around.speed"] = "x",
            ["around.stay"] = "s",
            ["trail.length"] = "px",
            ["trail.width"] = "px",
            ["trail.stay"] = "s",
            ["trail.density"] = "x",
            ["ring.size"] = "px",
            ["ring.glow"] = "%",
        }) do
            assert.equals(unit, units[name], name)
        end
        local when = t.page.row("When it shows").item
        assert.equals("dropdown", when.type)
        t.dui.Options.Set(shown, when, "combat")
        assert.equals("combat", t.ns.Get("cursor.around.when"))
        assert.truthy(t.dui.Options.Undo.Back())
        assert.equals("always", t.ns.Get("cursor.around.when"))
    end)

    it("takes a switch back with its page as one step, and with its arrow, and counts only settings", function()
        local t = open()
        t.fake.openPage("Lustre.cursor")
        local first, arrows = t.page.rows[1].item, #t.fake.iconButtons
        assert.is_true(first.hidden())
        t.click("Trail")
        assert.equals("1 setting on this page is changed", first.label()) -- not what the page is about
        assert.truthy(t.dui.Options.Undo.Back())
        assert.equals(false, t.ns.Get("cursor.trail.on"))
        assert.equals("around", t.ns.Get("cursor.place"))
        t.click("Trail")
        t.click("Look of the trail", t.page.tiles("Look of the trail")[3])
        assert.equals("2 settings on this page are changed", first.label())
        assert.equals(arrows + 2, #t.fake.iconButtons)
        for i = arrows + 1, arrows + 2 do
            t.session:script(t.fake.iconButtons[i].button, "OnClick")
        end
        assert.equals(false, t.ns.Get("cursor.trail.on"))
        assert.equals("light", t.ns.Get("cursor.trail.look"))
        assert.equals(0, #t.seen)
    end)

    it("puts a color back with the arrow over its tiles, and counts it", function()
        local t = open()
        t.fake.openPage("Lustre.cursor")
        local first, label = t.page.rows[1].item, nil
        t.click("Trail")
        for _, name in ipairs(t.page.shown()) do
            if type(name) == "string" and name:find("^Color") then
                label = label or name
            end
        end
        local before, arrows = t.ns.Get("cursor.trail.color"), #t.fake.iconButtons
        t.click(label, "Class color")
        assert.equals("class", t.ns.Get("cursor.trail.color"))
        assert.equals("2 settings on this page are changed", first.label())
        assert.equals(arrows + 1, #t.fake.iconButtons)
        t.session:script(t.fake.iconButtons[arrows + 1].button, "OnClick")
        assert.equals(before, t.ns.Get("cursor.trail.color"))
    end)

    it("says under the mouse that our ring waits for DaylightUI's", function()
        local t = open({ ring = { on = true } }, true)
        local row = t.page.row("Ring")
        local said
        t.session.env.GameTooltip.AddLine = function(_, words)
            said = words
        end
        t.session:script(row.host, "OnEnter")
        assert.falsy(said:find("waits", 1, true))
        t.fake.playerSets("QoL", "cursorRing", true)
        t.session:flush()
        t.session:script(row.host, "OnEnter")
        assert.truthy(said:find("It waits while DaylightUI's own ring is on.", 1, true))
    end)

    it("picks a look by its tile, and has a number only for looks made of pieces", function()
        local t = open()
        assert.equals("Circling spark", t.page.checked("Look"))
        assert.equals(#t.ns.CursorAround.LOOKS, #t.page.tiles("Look"))
        assert.truthy(t.has("How many"))
        t.click("Look", "Arcane swirl")
        assert.equals("swirl", t.ns.Get("cursor.around.look"))
        assert.falsy(t.has("How many"))
        assert.falsy(t.has("Size of the pieces"))
    end)

    it("draws the example for every look, also while the part is off, and without the game's own events", function()
        local t = open()
        for _, part in ipairs({ "around", "trail", "ring" }) do
            t.set("place", part)
            t.page.refresh()
            assert.truthy(t.page.tall >= 150)
            assert.truthy(t.page.why():find("is switched off", 1, true))
            for _, frame in ipairs(t.made) do
                if frame:GetScript("OnUpdate") and frame:IsVisible() then
                    for _ = 1, 50 do
                        t.world.now = t.world.now + 0.05
                        t.session:script(frame, "OnUpdate", 0.05)
                    end
                end
            end
        end
        assert.equals(0, #t.seen)
        assert.equals(nil, t.root())
    end)

    it("says that DaylightUI's ring is on as well, and turns it off by a click alone", function()
        local t = open(on("around"), true)
        assert.truthy(t.has("DaylightUI's cursor ring"))
        t.click("DaylightUI's cursor ring")
        assert.equals(false, t.dui.API.GetSetting("QoL", "cursorRing"))
        assert.falsy(t.has("DaylightUI's cursor ring"))
        t.click("Undo the last change")
        assert.equals(true, t.dui.API.GetSetting("QoL", "cursorRing"))
    end)

    it("offers ours again while it waits", function()
        local t = open({ place = "ring", ring = { on = true } }, true)
        t.fake.playerSets("QoL", "cursorRing", true)
        t.session:flush()
        t.page.refresh()
        assert.truthy(t.page.why():find("this one waits", 1, true))
        t.page.fix()
        t.session:flush()
        t.page.refresh()
        assert.falsy(t.ns.Cursor.RingWaits())
    end)

    it("says that DaylightUI's ring is on also while nothing of ours is, and not once our ring is", function()
        local t = open({}, true)
        assert.truthy(t.has("DaylightUI's cursor ring"))
        t.click("Ring")
        assert.falsy(t.has("DaylightUI's cursor ring"))
    end)

    it("explains a shake and a rest, and hides the size of pieces a sonar without points has not", function()
        local t = open()
        local shake = "Move the mouse quickly back and forth, three or four times."
        assert.falsy(t.has(shake))
        t.set("around.when", "shake")
        t.page.refresh()
        assert.truthy(t.has(shake))
        t.set("around.look", "sonar")
        t.page.refresh()
        assert.truthy(t.has("Size of the pieces"))
        t.set("around.counts.sonar", 0)
        t.page.refresh()
        assert.falsy(t.has("Size of the pieces"))
    end)

    it("draws the example smaller, and says so, when it reaches too far", function()
        local t = open()
        local function smallest()
            local least = 1
            for _, frame in ipairs(t.made) do
                least = math.min(least, frame:GetScale())
            end
            return least
        end
        assert.equals(1, smallest())
        t.set("around.distance", 120)
        t.set("around.size", 40)
        t.page.refresh()
        assert.truthy((120 * 1.25 + 40) * smallest() <= 75)
        t.set("around.distance", 34)
        t.set("around.size", 14)
        t.set("place", "ring")
        t.set("ring.size", 160)
        t.set("ring.thickness", 5)
        t.page.refresh()
        assert.truthy(smallest() < 1)
        assert.equals(0, #t.seen)
    end)

    it("takes the class color, and a gradient", function()
        local t = open()
        t.click("Color around the cursor", "Class color")
        assert.equals("class", t.ns.Get("cursor.around.color"))
        assert.equals(0, #t.seen)
    end)

    it("puts everything back with Reset page", function()
        local t = open({ around = { on = true, look = "runes", counts = { runes = 8 } }, ring = { size = 90 } })
        t.ns.ResetCursor()
        t.session:flush()
        assert.equals("spark", t.ns.Get("cursor.around.look"))
        assert.equals(5, t.ns.Get("cursor.around.counts.runes"))
        assert.equals(48, t.ns.Get("cursor.ring.size"))
        assert.falsy(t.running())
    end)
end)
