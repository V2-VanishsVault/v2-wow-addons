-- Look by school (CastBar/SchoolLook.lua, ADR-0182): nothing of ours while it is off, colors and decoration of each
-- cast, what stays DaylightUI's, that a repaint of a cast never starts its decoration again, the shape of the bar, and
-- a frame of the game that makes no garbage. The rows of the page are in castbar_spec.lua; how it looks is judged in
-- the game.
local Daylight = dofile("tests/stubs/daylightui.lua")

local FIREBALL, BOLT, FROST, MISSILES, SHADOW, CRAFT = 133, 403, 116, 5143, 686, 900001
local RED = { 1, 0, 0 }

-- saved = the player's castSchool settings. opts: class, cfg (DaylightUI's playerCastbar), off = Unit Frames is off,
-- picked = a color DaylightUI has for one spell, { spell, color }.
local function boot(saved, opts)
    opts = opts or {}
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env = session.env
    local it = { session = session, seen = {}, fills = {}, arts = {}, resets = 0, now = 0 }
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    env.UnitClass = function()
        return "x", opts.class or "MAGE", 8
    end
    env.C_Spell = {
        GetSpellName = function(id)
            return "Spell " .. id
        end,
        GetSpellDescription = function()
            return ""
        end,
        GetSpellTexture = function(id)
            return id
        end,
        RequestLoadSpellData = function() end,
    }
    local dui = Daylight.install(session, { saved = { Lustre = { castSchool = saved } } })
    it.dui, it.fake = dui, dui.fake
    dui.Gradients = dui.Gradients or {}
    function dui.Gradients.PaintStops(bar, cfg)
        it.fills[#it.fills + 1] = cfg
        bar.paint = cfg
    end

    -- What ties a texture to a bar's fill (DaylightUI's Style.lua, as in tests/stubs/bars.lua).
    dui.Style = dui.Style or {}
    function dui.Style.FollowFill(_, texture)
        texture.follows = (texture.follows or 0) + 1
    end
    function dui.Style.SameMasks(texture, fill)
        texture.masksOf = fill
    end

    local bar = env.CreateFrame("Frame", nil, env.UIParent)
    bar:SetSize(285, 27)
    bar.kind, bar.unit, bar.fillT, bar.fanRate = "player", "player", 1, 0.21
    bar.bar = env.CreateFrame("StatusBar", nil, bar)
    local fill = bar.bar:CreateTexture()
    function bar.bar.GetStatusBarTexture()
        return fill
    end
    it.bar = bar
    local db = { playerCastbar = opts.cfg or { at = "middle" }, casts = {} }
    it.db = db
    local CB = {
        SpellColor = function(h)
            return opts.picked and opts.picked[1] == h.spellID and opts.picked[2] or nil
        end,
        EdgeInset = function(_, depth)
            return 0.2 * depth, 0
        end,
        At = function(_, cfg)
            return cfg.at
        end,
    }
    for _, name in ipairs({ "Middle", "Layout", "Refresh" }) do
        CB[name] = function() end
    end
    -- DaylightUI's own paint comes before every painter.
    function it.repaint(one)
        one = one or bar
        one.bar.paint = one.holding and RED or "theirs"
        dui.fake.paint("castbar", one, {}, { unit = one.unit, spellID = one.spellID, interrupted = one.holding })
    end
    dui.fake.frames.castbar = {
        {
            frame = bar,
            parts = {},
            repaint = function(one)
                it.resets = it.resets + 1
                one.bar.paint = "theirs"
            end,
        },
    }
    if not opts.off then
        dui.fake.addScope("UnitFrames", db)
    end
    local module = dui:GetModule("UnitFrames")
    if module then
        module.db = db
        module.ns = { CastBar = CB, UF = { SLANT = 0.21 }, frames = {}, playerCastbar = bar, Refresh = function() end }
    end

    it.ns = session:load("Lustre")
    local new = it.ns.CastArt.New
    it.ns.CastArt.New = function(host)
        local art = new(host)
        local log = { host = host, art = art, shows = {}, lays = {}, steps = 0, rests = 0, hides = 0 }
        it.arts[#it.arts + 1] = log
        local show, lay, step, rest = art.Show, art.Lay, art.Step, art.Rest
        function art.Show(...)
            log.shows[#log.shows + 1] = { select(2, ...) }
            return show(...)
        end
        function art.Lay(...)
            log.lays[#log.lays + 1] = { select(2, ...) }
            return lay(...)
        end
        function art.Step(self, elapsed, share)
            log.steps, log.share = log.steps + 1, share
            return step(self, elapsed, share)
        end
        function art.Rest(self, share)
            log.rests, log.restShare = log.rests + 1, share
            return rest(self, share)
        end
        return art
    end
    dui.fake.login()
    session:flush()

    local clock = {}
    function clock.GetRemainingDuration()
        return it.left
    end
    function clock.GetTotalDuration()
        return it.total
    end
    -- A cast or a channel starts, as DaylightUI has it on the bar when it paints.
    function it.cast(spell, more)
        more = more or {}
        it.left, it.total = more.left or 2, more.total or 2
        bar.spellID, bar.duration, bar.channel = spell, clock, more.channel == true
        bar.castGuid = more.guid
        if not more.guid and not more.channel then
            it.now = it.now + 1
            bar.castGuid = "cast-" .. it.now
        end
        bar.holding, bar.instant, bar.batch, bar.notInterruptible = nil, nil, more.batch, more.fixed
        bar:Show()
        it.repaint()
    end
    function it.tick(elapsed)
        it.left = math.max(0, (it.left or 0) - elapsed)
        for _, log in ipairs(it.arts) do
            if log.host:IsVisible() and log.host:GetScript("OnUpdate") then
                log.host:GetScript("OnUpdate")(log.host, elapsed)
            end
        end
    end
    function it.art()
        return it.arts[1]
    end
    function it.seenArt()
        local log = it.arts[1]
        return log ~= nil and log.art.frame:IsVisible() and log.art.now ~= nil and log.art.now.id or nil
    end
    function it.set(key, value)
        it.ns.Set("castSchool." .. key, value)
        session:flush()
    end
    function it.painters()
        local count = 0
        for _, painter in ipairs(dui.fake.painters) do
            count = count + (painter.kind == "castbar" and not painter.dead and 1 or 0)
        end
        return count
    end
    return it
end

local function near(want, got)
    assert(math.abs(want - got) < 0.001, string.format("expected %s, got %s", want, got))
end

describe("Look by school, off", function()
    it("has no painter and no frame of ours, and asks for no names", function()
        local at = boot()
        at.cast(FIREBALL)
        assert.equals(0, at.painters())
        assert.equals(0, #at.arts)
        assert.equals("theirs", at.bar.bar.paint)
    end)

    it("gives the bar back when it is switched off during a cast", function()
        local at = boot({ on = true })
        at.cast(FIREBALL)
        assert.equals("fire", at.seenArt())
        at.set("on", false)
        assert.equals(0, at.painters())
        assert.equals(1, at.resets)
        assert.equals("theirs", at.bar.bar.paint)
        assert.equals(nil, at.seenArt())
        assert.equals(false, at.art().host:IsShown())
        at.cast(FIREBALL)
        assert.equals(nil, at.seenArt())
    end)

    it("does nothing without Unit Frames", function()
        local at = boot({ on = true }, { off = true })
        assert.equals(0, at.painters())
        assert.same({}, at.seen)
    end)
end)

describe("Look by school", function()
    it("paints the fill from dark to light and puts the school's decoration on the bar", function()
        local at = boot({ on = true })
        for _, one in ipairs({ { FIREBALL, "fire" }, { FROST, "frost" }, { SHADOW, "shadow" }, { BOLT, "lightning" } }) do
            at.cast(one[1])
            assert.equals(one[2], at.seenArt())
            local paint = at.bar.bar.paint
            assert.equals(2, paint.count)
            assert.is_true(paint.c1[1] + paint.c1[2] + paint.c1[3] < paint.c2[1] + paint.c2[2] + paint.c2[3])
        end
        assert.equals(1, #at.arts)
        assert.same({}, at.seen)
    end)

    it("starts during a cast when it is switched on then", function()
        local at = boot()
        at.cast(FIREBALL)
        at.set("on", true)
        assert.equals("fire", at.seenArt())
    end)

    it("does not claim the fill, which is for all cast bars", function()
        local at = boot({ on = true })
        for _, painter in ipairs(at.fake.painters) do
            assert.same({}, painter.owns)
        end
    end)

    it("leaves other bars, previews, samples, crafts and spells without a school to DaylightUI", function()
        local at = boot({ on = true })
        local other = at.session.env.CreateFrame("Frame", nil, at.session.env.UIParent)
        other.bar, other.unit, other.spellID = at.session.env.CreateFrame("StatusBar", nil, other), "target", FIREBALL
        at.repaint(other)
        assert.equals("theirs", other.bar.paint)
        at.cast(CRAFT)
        assert.equals("theirs", at.bar.bar.paint)
        at.cast(FIREBALL, { batch = {} })
        assert.equals("theirs", at.bar.bar.paint)
        at.cast(FIREBALL, { fixed = true })
        assert.equals("theirs", at.bar.bar.paint)
        at.cast(FIREBALL, { fixed = Harness.secret(true) })
        assert.equals("theirs", at.bar.bar.paint)
        at.cast(Harness.secret(FIREBALL))
        assert.equals("theirs", at.bar.bar.paint)
        at.bar.test = true
        at.cast(FIREBALL)
        assert.equals("theirs", at.bar.bar.paint)
        assert.equals(0, #at.arts)
        assert.same({}, at.seen)
    end)

    it("leaves an interrupted cast its own color, without decoration", function()
        local at = boot({ on = true })
        at.cast(FIREBALL)
        at.bar.holding, at.bar.duration = true, nil
        at.repaint()
        assert.equals(RED, at.bar.bar.paint)
        assert.equals(nil, at.seenArt())
        at.cast(FROST)
        assert.equals("frost", at.seenArt())
    end)

    it("goes on with the decoration at every other paint of the same cast", function()
        local at = boot({ on = true })
        at.cast(FIREBALL)
        at.tick(1)
        at.repaint() -- another key was pressed
        at.left = 1.6 -- a hit: the cast is set back
        at.repaint()
        assert.equals(1, #at.art().shows)
        at.cast(FIREBALL) -- the next one
        assert.equals(2, #at.art().shows)
    end)

    it("knows the next channel of a spell, whose casts have no id, by its time", function()
        local at = boot({ on = true })
        at.cast(MISSILES, { channel = true, left = 5, total = 5 })
        near(1, at.art().share)
        at.tick(2)
        near(0.6, at.art().share)
        at.repaint()
        assert.equals(1, #at.art().shows)
        at.cast(MISSILES, { channel = true, left = 5, total = 5 })
        assert.equals(2, #at.art().shows)
        at.bar.duration = nil
        at.tick(0.01)
        at.cast(MISSILES, { channel = true, left = 5, total = 5 })
        assert.equals(3, #at.art().shows)
    end)

    it("keeps the last picture while the bar fades out, and ends with the bar", function()
        local at = boot({ on = true })
        at.cast(FIREBALL)
        at.tick(1.9)
        at.bar.duration = nil
        at.tick(0.1)
        at.repaint() -- a setting was changed meanwhile
        near(0.95, at.art().share)
        assert.equals("fire", at.seenArt())
        assert.equals(1, #at.art().shows)
        at.bar:Hide()
        assert.equals(nil, at.art().art.now)
        assert.equals(false, at.art().host:IsShown())
    end)

    it("gives an instant the colors only", function()
        local at = boot({ on = true })
        at.cast(FIREBALL)
        at.bar.spellID, at.bar.duration, at.bar.instant = FROST, nil, { spell = FROST }
        at.repaint()
        assert.equals("table", type(at.bar.bar.paint))
        assert.equals(nil, at.seenArt())
    end)

    it("leaves no decoration on an instant of the spell that was just cast", function()
        local at = boot({ on = true })
        at.cast(FIREBALL)
        at.tick(2)
        at.bar.duration = nil
        at.tick(0.01) -- the bar fades out
        at.bar.instant = { spell = FIREBALL }
        at.repaint()
        assert.equals("table", type(at.bar.bar.paint))
        assert.equals(nil, at.seenArt())
    end)

    it("stands still with Motion effects off", function()
        local at = boot({ on = true })
        at.fake.motion = false
        at.cast(FIREBALL)
        at.tick(0.1)
        assert.equals(0, at.art().steps)
        assert.is_true(at.art().rests > 0)
        assert.is_true(at.art().restShare > 0 and at.art().restShare < 1) -- its pattern keeps up with the fill
        assert.equals("fire", at.seenArt())
    end)

    it("makes no garbage in a frame of the game", function()
        local at = boot({ on = true })
        at.cast(FIREBALL, { left = 1000, total = 1000 })
        local host = at.art().host
        local tick = host:GetScript("OnUpdate")
        local art = at.art().art
        function art.Step() end -- its own garbage is measured in cast_art_spec.lua; the stub's is not ours
        function art.Lay() end
        at.bar.GetWidth = function()
            return 285
        end
        at.bar.GetHeight = function()
            return 27
        end
        jit.off() -- its own work also takes memory, and so does leaving what it has made
        jit.flush()
        for _ = 1, 200 do
            tick(host, 0.01)
        end
        -- The least of three: LuaJIT itself takes a little memory once, at a moment of its own. What a frame makes
        -- would be in all three.
        local made = math.huge
        for _ = 1, 3 do
            collectgarbage()
            collectgarbage("stop")
            local before = collectgarbage("count")
            for _ = 1, 2000 do
                tick(host, 0.01)
            end
            made = math.min(made, collectgarbage("count") - before)
            collectgarbage("restart")
        end
        jit.on()
        assert.is_true(made < 1, "made " .. made .. " KB")
    end)

    it("stops after an error, tells it once and gives the bar back", function()
        local at = boot({ on = true })
        at.cast(FIREBALL)
        at.bar.duration = {
            GetRemainingDuration = function()
                error("another DaylightUI")
            end,
        }
        at.tick(0.1)
        at.tick(0.1)
        assert.equals(1, #at.seen)
        assert.is_true(at.ns.castSchoolError ~= nil)
        assert.equals(0, at.painters())
        assert.equals("theirs", at.bar.bar.paint)
        assert.equals(nil, at.seenArt())
    end)
end)

describe("The colors of a school", function()
    it("are the player's own when one was picked, in both directions", function()
        local at = boot({ on = true })
        local word = "gradient:" .. at.ns.GradientData.gradients[1].key
        local stops = at.ns.GradientData.gradients[1].stops
        at.set("fire.color", word)
        at.cast(FIREBALL)
        assert.same(stops[1], at.bar.bar.paint.c1)
        assert.equals(#stops, at.bar.bar.paint.count)
        at.set("fire.color", word .. ":invert")
        assert.same(stops[#stops], at.bar.bar.paint.c1)
        assert.equals(2, #at.art().shows) -- new colors begin anew, during the cast
        at.set("fire.color", "school:invert")
        local paint = at.bar.bar.paint
        assert.is_true(paint.c1[2] > paint.c2[2])
        at.set("fire.color", "nonsense")
        assert.is_true(at.bar.bar.paint.c1[2] < at.bar.bar.paint.c2[2])
    end)

    it("give way to the color DaylightUI has for that spell, which the decoration takes", function()
        local at = boot({ on = true }, { picked = { FIREBALL, { 0.2, 0.4, 0.8 } } })
        at.cast(FIREBALL)
        assert.equals("theirs", at.bar.bar.paint)
        assert.same({ 0.2, 0.4, 0.8 }, at.art().shows[1][2][2])
        at.cast(FROST)
        assert.equals("table", type(at.bar.bar.paint))
    end)

    it("leave the fill to another plugin that claims it", function()
        local at = boot({ on = true })
        at.dui.APIReport.Owned = function(kind, part)
            return kind == "castbar" and part == "fill"
        end
        at.cast(FIREBALL)
        assert.equals("theirs", at.bar.bar.paint)
        assert.equals("fire", at.seenArt())
    end)

    it("are green for a warlock's fire spells with Fel fire, and for no one else's", function()
        local at = boot({ on = true, fel = true }, { class = "WARLOCK" })
        at.cast(FIREBALL)
        local paint = at.bar.bar.paint
        assert.is_true(paint.c2[2] > paint.c2[1] and paint.c2[2] > paint.c2[3])
        at.set("fire.color", "accent")
        assert.is_true(at.bar.bar.paint ~= paint)
        at = boot({ on = true, fel = true })
        at.cast(FIREBALL)
        assert.is_true(at.bar.bar.paint.c2[1] > at.bar.bar.paint.c2[2])
    end)

    it("stay without the decoration when that is off, and the strength reaches it", function()
        local at = boot({ on = true, amount = 0.55 })
        at.cast(FIREBALL)
        assert.equals(0.55, at.art().shows[1][3])
        at.set("fire.art", false)
        assert.equals(nil, at.seenArt())
        assert.equals("table", type(at.bar.bar.paint))
        at.cast(FROST)
        assert.equals("frost", at.seenArt())
    end)
end)

describe("The shape of the decoration", function()
    local function laid(opts, change)
        local at = boot({ on = true }, opts)
        if change then
            change(at.bar, at)
        end
        at.cast(FIREBALL)
        assert.same({}, at.seen)
        local lays = at.art().lays
        return lays[#lays], at
    end

    it("leans with the bar between the frames, and follows a layout during a cast", function()
        local lay, at = laid()
        assert.same({ 285, 27, 0.21, 0.21 }, lay)
        at.bar:SetSize(200, 20)
        at.tick(0.1)
        local lays = at.art().lays
        assert.same({ 200, 20, 0.21, 0.21 }, lays[#lays])
        assert.equals(1, #at.art().shows)
        at.bar.fanRate = 0
        at.repaint()
        assert.same({ 200, 20, 0, 0 }, lays[#lays])
        assert.equals(1, #at.art().shows)
    end)

    it("is straight inside another bar", function()
        assert.same({ 285, 27, 0, 0 }, (laid(nil, function(bar)
            bar.into = {}
        end)))
    end)

    it("goes on with the ends of the frame it hangs under", function()
        local lay = laid(nil, function(bar, at)
            local frame = at.session.env.CreateFrame("Frame", nil, at.session.env.UIParent)
            frame:SetSize(285, 40)
            frame.cut, frame.ends = 8, "left"
            bar.column = { f = frame, fH = 40, lift = 0, slant = true }
        end)
        assert.same({ 277, 27, -0.2, 0 }, lay)
        lay = laid(nil, function(bar)
            bar.column = { f = bar, fH = 40, lift = 0, slant = true, own = { k = 0.3, ends = "both", under = "right" } }
        end)
        assert.same({ 285, 27, -0.3, 0.3 }, lay)
        lay = laid(nil, function(bar)
            bar.column = { f = bar, fH = 40, lift = 0, slant = false }
        end)
        assert.same({ 285, 27, 0, 0 }, lay)
    end)

    it("has the ends of a bar on its own, and those of the frame it is as wide as", function()
        local function alone(bar)
            bar.fanRate = nil
        end
        assert.same({ 285, 27, 0, 0 }, (laid({ cfg = { at = "free" } }, alone)))
        assert.same({ 285, 27, 0.3, -0.3 }, (laid({
            cfg = {
                at = "free",
                slant = true,
                slantLeft = true,
                slantUnderLeft = true,
                ownAngle = true,
                lean = 0.3,
            },
        }, alone)))
        assert.same({ 285, 27, 0, -0.21 }, (laid({ cfg = { at = "free", slant = true } }, alone)))
        assert.same({ 285, 27, 0, 0.2 }, (laid({ cfg = { at = "above", fitFrame = true } }, function(bar, at)
            bar.fanRate = nil
            bar.near = at.session.env.CreateFrame("Frame", nil, at.session.env.UIParent)
            bar.near:SetSize(285, 40)
            bar.near.cut, bar.near.ends, bar.near.under = 8, "right", "right"
        end)))
    end)

    it("moves with the fill: past a spell icon, and from the other end", function()
        local function places(left, right, back)
            return function(bar)
                bar.fanRate = 0
                bar.GetLeft, bar.GetRight =
                    function()
                        return 100
                    end, function()
                        return 385
                    end
                bar.bar.GetLeft, bar.bar.GetRight =
                    function()
                        return 100 + left
                    end, function()
                        return 385 - right
                    end
                bar.bar:SetReverseFill(back)
            end
        end
        local _, at = laid(nil, places(55, 1, false))
        local edge = at.art().art.now.edges[1]
        assert.equals(55, edge.start)
        assert.equals(284, edge.start + edge.run)
        -- A layout during the cast is followed, and the decoration does not begin again.
        places(1, 55, true)(at.bar)
        at.tick(0.1)
        assert.equals(230, edge.start)
        assert.equals(1, edge.start + edge.run)
        assert.equals(1, #at.art().shows)
        local lays = #at.art().lays
        at.tick(0.1)
        assert.equals(lays, #at.art().lays)
        -- The bar's border alone is no icon: what winds round the bar begins at its end, and the fill after the border.
        _, at = laid(nil, places(2, 2, false))
        assert.equals(0, at.art().art.now.from)
        assert.equals(2, at.art().art.now.edges[1].start)
    end)

    it("lies over Lustre's borders and under a larger spell icon", function()
        local _, at = laid()
        local art = at.art().art
        local holder = at.art().host:GetParent()
        assert.equals(holder:GetFrameLevel() + 10, art.frame:GetFrameLevel())
    end)

    it("crosses the bar over its fill and under its words, and goes behind under the borders", function()
        local _, at = laid()
        local art = at.art().art
        -- DaylightUI: latency zone +1, ticks +2 in a higher layer, words +3.
        assert.equals(at.bar.bar:GetFrameLevel() + 2, art.front:GetFrameLevel())
        assert.equals(at.art().host:GetParent():GetFrameLevel(), art.back:GetFrameLevel())
        at.bar.bar:SetFrameLevel(40) -- DaylightUI raised the bar
        at.cast(FROST)
        assert.equals(42, art.front:GetFrameLevel())
    end)

    it("has its pattern follow the fill, and takes it away with the decoration", function()
        local _, at = laid()
        local inner = at.art().art.inner
        assert.equals(at.bar.bar, inner:GetParent())
        assert.equals(at.bar.bar:GetStatusBarTexture(), inner.masksOf)
        assert.is_true(inner:IsShown())
        at.cast(FROST)
        assert.equals(1, inner.follows)
        assert.equals(inner, at.art().art.inner)
        at.cast(CRAFT)
        assert.is_false(inner:IsShown())
        at.cast(FIREBALL)
        assert.is_true(inner:IsShown())
        at.set("on", false)
        assert.is_false(inner:IsShown())
    end)
end)

describe("The schools of a class", function()
    it("come first, and its example spells are of that school", function()
        local want = {
            MAGE = "fire frost arcane",
            WARLOCK = "shadow fire",
            PRIEST = "holy shadow",
            PALADIN = "holy",
            SHAMAN = "nature fire",
            DRUID = "nature arcane",
            HUNTER = "physical nature arcane",
            WARRIOR = "physical",
            ROGUE = "physical",
        }
        for class, ids in pairs(want) do
            local at = boot(nil, { class = class })
            local list, own = at.ns.SchoolLook.Schools()
            assert.equals(7, #list)
            local first = {}
            for i = 1, own do
                first[i] = list[i].id
            end
            assert.equals(ids, table.concat(first, " "))
            assert.equals(list[1].id, (at.ns.SchoolLook.Playing()))
            for _, school in ipairs(list) do
                for turn = 0, 1 do
                    local spell = at.ns.SchoolLook.Spell(school.id, turn)
                    assert.equals(school.id, (at.ns.CastSchools.Of(spell.icon)))
                    assert.equals("Spell " .. spell.icon, spell.text)
                end
            end
            assert.same({}, at.seen)
        end
    end)
end)
