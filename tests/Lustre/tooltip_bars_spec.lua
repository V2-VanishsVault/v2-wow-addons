-- The bars of Lustre's tooltips that look like the unit frames (Tooltips/Bars.lua): whose frame a unit gets its look
-- from, what DaylightUI's painters are asked for, secret values, and that DaylightUI's own bar always comes back. The
-- painters are fakes that write down what they were given; how it looks is judged in the game.
local Card = dofile("tests/stubs/tooltipcard.lua")
local Daylight = dofile("tests/stubs/daylightui.lua")

-- opts: frames = the unit frames' settings, colors = the shared ones, units = false: that module is off,
-- before(it).
local function boot(saved, opts)
    opts = opts or {}
    saved = saved or { on = true }
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, made = {}, log = {} }
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    world.classBase, world.classifications = {}, {}
    it.players, it.health, it.power, it.token = { player = true }, { 60, 100 }, { 30, 50 }, "MANA"
    env.UnitIsPlayer = function(unit)
        return it.players[unit] == true
    end
    env.UnitReaction = function()
        return 2
    end
    env.UnitHealth = function()
        return it.health[1]
    end
    env.UnitHealthMax = function()
        return it.health[2]
    end
    env.UnitPower = function()
        return it.power[1]
    end
    env.UnitPowerMax = function()
        return it.power[2]
    end
    env.UnitPowerType = function()
        return 0, it.token
    end
    local dui = Daylight.install(session, { saved = { Lustre = { tooltips = saved } } })
    it.dui, it.fake = dui, dui.fake
    dui.API.ClassColor = function()
        return 0.1, 0.2, 0.3
    end
    local Style = dui.Style
    Style.BORDER = { 0, 0, 0 }
    Style.Bar = function(parent, _, slot)
        local bar = env.CreateFrame("StatusBar", nil, parent)
        bar.slot = slot
        it.made[#it.made + 1] = bar
        return bar
    end
    Style.BarBack = function(bar)
        return bar:CreateTexture(nil, "BACKGROUND")
    end
    Style.PowerColor = function()
        return 0, 0, 1
    end
    it.Panel = Card.install(env, dui)

    local UF = {
        MEDIA = {
            player = { bars = { health = "uf.player.health", power = "uf.player.power" } },
            target = { bars = { health = "uf.target.health", power = "uf.target.power" } },
        },
        colors = opts.colors or { health = "class" },
    }
    it.UF = UF
    local function note(...)
        it.log[#it.log + 1] = table.concat({ ... }, " ")
    end
    function UF.HealthMode(f)
        return f.healthMode and f.healthMode ~= "global" and f.healthMode or UF.colors.health
    end
    function UF.HealthStops(f)
        return f.healthStops
    end
    function UF.SetBarColor() end
    function UF.UnitColor(unit)
        return unit == "player" and 1 or 0.5, 0, 0
    end
    function UF.ReactionColor(reaction)
        return reaction / 10, 0, 0
    end
    function UF.UnitState()
        return it.state
    end
    function UF.StateColor()
        return 0.4, 0.4, 0.4
    end
    function UF.PaintHealth(f, r, _, _, percent)
        note("health", UF.HealthMode(f), f.unitToken or "nobody", r, percent or "-")
    end
    function UF.PaintPower(_, token, unit, f)
        note("power", f.powerMode or "global", token, unit or "nobody")
    end
    function UF.ApplyGradient(f)
        if UF.HealthMode(f) == "gradient" then
            note("by health")
        end
    end
    dui.Gradients = dui.Gradients or {}
    dui.Gradients.KeyFor = function(unit)
        return "KEY-" .. unit
    end
    dui.Gradients.Paint = function(_, key, _, mirror)
        note("gradient", key, tostring(mirror))
    end
    dui.Gradients.PaintStops = function(_, stops, _, mirror)
        note("stops", stops.name, tostring(mirror))
    end
    dui.fake.addScope("UnitFrames", opts.frames or { player = {}, target = {} })
    dui.fake.modules.UnitFrames.enabled = opts.units ~= false
    dui.fake.modules.UnitFrames.ns = { UF = UF }
    if opts.before then
        opts.before(it)
    end
    it.ns = session:load("Lustre")
    dui.fake.login()
    session:flush(1)

    it.tip = Card.tip(env)
    -- A player's card has both bars, a creature's only its health.
    function it.build(unit, more)
        it.log = {}
        return Card.build(dui, it.Panel, it.tip, { kind = "unit", unit = unit }, function(p)
            p.kind = it.players[unit] and "unit" or "mob"
            it.Panel.Header(p, { title = "Aria" })
            it.Panel.Bar(p, { unit = unit, health = true, h = 7 })
            if it.players[unit] then
                it.Panel.Bar(p, { unit = unit, power = true, h = 4 })
            end
            if more then
                more(p)
            end
        end)
    end
    function it.slots()
        local out = {}
        for _, bar in ipairs(it.made) do
            if bar:IsShown() then
                out[#out + 1] = bar.slot
            end
        end
        return table.concat(out, " ")
    end
    return it
end

describe("the bars of Lustre's tooltips", function()
    it("look like the Player frame for you and your friends, like the Target frame for everyone else", function()
        local it = boot()
        it.build("player")
        assert.equals("uf.player.health uf.player.power", it.slots())
        it.players.mouseover = true
        it.world.friends = { mouseover = true }
        it.build("mouseover")
        assert.equals("uf.player.health uf.player.power", it.slots())
        it.world.friends = {}
        it.build("mouseover")
        assert.equals("uf.target.health uf.target.power", it.slots())
        it.players.mouseover = nil
        it.build("mouseover")
        assert.equals("uf.target.health", it.slots())
        assert.equals(4, #it.made) -- and no more, however many cards come
        assert.equals(0, #it.seen)
    end)

    it("lie over DaylightUI's, which are clear only as long", function()
        local it = boot()
        local card = it.build("player")
        local theirs = card.items[2].bar
        assert.equals(0, theirs:GetAlpha())
        assert.equals(theirs:GetFrameLevel() + 1, it.made[1]:GetFrameLevel())
        Card.build(it.dui, it.Panel, it.tip, { kind = "item", link = "item:1" }, function(p)
            p.kind = "item"
            it.Panel.Bar(p, { value = 2, max = 8 })
        end)
        assert.equals(theirs, card.items[1].bar)
        assert.equals(1, theirs:GetAlpha())
        assert.equals("", it.slots())
        it.build("player")
        it.ns.Set("tooltips.on", false)
        assert.equals(1, theirs:GetAlpha())
        assert.equals("", it.slots())
    end)

    it("leave the bar of a quest on a creature's card alone", function()
        local it = boot()
        local card = it.build("mouseover", function(p)
            it.Panel.Bar(p, { value = 2, max = 8, h = 4 })
        end)
        assert.equals(0, card.items[2].bar:GetAlpha())
        assert.equals(1, card.items[3].bar:GetAlpha())
        assert.equals(4, card.items[3].h)
        assert.equals("uf.target.health", it.slots())
    end)

    it("pass on secret values, and follow them", function()
        local it = boot()
        it.health = { Harness.secret(60), Harness.secret(100) }
        it.power = { Harness.secret(30), Harness.secret(50) }
        local card = it.build("player")
        assert.equals(it.health[1], it.made[1]:GetValue())
        it.health[1] = Harness.secret(20)
        it.Panel.UpdateBars(card)
        assert.equals(it.health[1], it.made[1]:GetValue())
        assert.equals(0, #it.seen)
    end)

    it("have your own colors also when you are under the mouse", function()
        for _, mode in ipairs({ "daylight", "accent" }) do
            local it = boot(nil, { frames = { player = { colorHealth = mode }, target = {} } })
            it.players.mouseover = true
            it.world.same = { mouseover = "player" }
            it.env.UnitIsUnit = function(a, b)
                return a == b or a == "mouseover" and b == "player"
            end
            it.build("mouseover")
            assert.equals("health " .. mode .. " player 1 -", it.log[1])
            assert.equals("power global MANA player", it.log[2])
            -- Those two are only for yourself, so a friend has the shared color.
            it.env.UnitIsUnit = function()
                return false
            end
            it.world.friends = { mouseover = true }
            it.build("mouseover")
            assert.equals("health class mouseover 0.5 -", it.log[1])
        end
    end)

    it("run a target's gradient the other way, in the color of who is on the card", function()
        local frames = { player = {}, target = { colorHealth = "classGradient" } }
        local it = boot(nil, { frames = frames })
        it.build("mouseover")
        assert.same({ "gradient KEY-mouseover true" }, it.log)
        frames.target.colorHealth, frames.target.colorHealthGradient = "customGradient", { name = "mine" }
        it.build("mouseover")
        assert.same({ "stops mine true" }, it.log)
        it.UF.colors.mirrorGradient = false
        it.build("mouseover")
        assert.same({ "health customGradient mouseover 0.5 -" }, it.log)
        it.players.mouseover, it.UF.colors.mirrorGradient = true, nil
        it.build("mouseover")
        assert.equals("power global MANA target", it.log[2])
    end)

    it("show a dead one in that color, without a gradient", function()
        local it = boot(nil, { frames = { player = {}, target = { colorHealth = "classGradient" } } })
        it.state = "dead"
        it.build("mouseover")
        assert.same({ "health classGradient mouseover 0.4 -" }, it.log)
    end)

    it("change color with the health only in that mode", function()
        local frames = { player = { colorHealth = "gradient" }, target = {} }
        local it = boot(nil, { frames = frames })
        local card = it.build("player")
        it.log = {}
        it.Panel.UpdateBars(card)
        assert.same({ "by health" }, it.log)
        frames.player.colorHealth = "custom"
        card = it.build("player")
        it.log = {}
        it.Panel.UpdateBars(card)
        assert.same({}, it.log)
    end)

    it("leave DaylightUI's power bar when the game does not say which power", function()
        local it = boot()
        it.token = Harness.secret("MANA")
        local card = it.build("player")
        assert.equals("uf.player.health", it.slots())
        assert.equals(1, card.items[3].bar:GetAlpha())
        assert.equals(0, #it.seen)
    end)

    it("are as high as picked, and DaylightUI's spec stays its own", function()
        local it = boot({ on = true, barSize = 2 })
        local mine = { unit = "player", health = true, h = 7 }
        local card = Card.build(it.dui, it.Panel, it.tip, { kind = "unit", unit = "player" }, function(p)
            p.kind = "unit"
            it.Panel.Bar(p, mine)
        end)
        assert.equals(14, card.items[1].h)
        assert.equals(7, mine.h)
        assert.equals(14, it.made[1]:GetHeight())
    end)

    it("are DaylightUI's without its unit frames, and when switched off", function()
        for _, one in ipairs({ { { on = true }, { units = false } }, { { on = true, bars = false }, {} } }) do
            local it = boot(one[1], one[2])
            local card = it.build("player")
            assert.equals(0, #it.made)
            assert.equals(1, card.items[2].bar:GetAlpha())
            assert.equals(7, card.items[2].h)
            assert.equals(one[2].units == false and "off" or nil, it.ns.Tooltips.BarsMissing())
        end
        local it = boot(nil, {
            before = function(it)
                it.UF.PaintPower = nil
            end,
        })
        it.build("player")
        assert.equals("unknown", it.ns.Tooltips.BarsMissing())
        assert.equals("", it.slots())
    end)

    it("show on the page for someone made up", function()
        local it = boot()
        local function page(kind, who)
            local card = it.Panel.For(it.env.CreateFrame("Frame", nil, it.env.UIParent))
            it.log = {}
            it.ns.Tooltips.Own(card, who)
            it.Panel.Begin(card, kind)
            it.Panel.Bar(card, { value = 86, max = 100, h = 7 })
            if kind == "unit" then
                it.Panel.Bar(card, { value = 64, max = 100, h = 4 })
            end
            it.Panel.Finish(card)
            it.ns.Tooltips.Example(card)
            return card
        end
        local you = { kind = "unit", unit = "player", player = true, self = true, friend = true }
        you.look, you.class = "player", "MAGE"
        local card = page("unit", you)
        assert.equals("uf.player.health uf.player.power", it.slots())
        assert.equals(11, card.items[1].h)
        assert.equals(6, it.ns.Tooltips.Words(card, "Bar", { value = 1, h = 4 }).h) -- for a look that cannot run
        assert.equals("health class player 0.1 86", it.log[1])
        page("mob", { kind = "unit", player = false, self = false, friend = false, look = "target", rank = "elite" })
        assert.equals("health class nobody 0.2 86", it.log[1])
        assert.equals(0, #it.seen)
    end)

    it("give DaylightUI's back after an error", function()
        local it = boot(nil, {
            before = function(it)
                it.UF.PaintPower = function()
                    error("no power")
                end
            end,
        })
        local card = it.build("player")
        assert.equals(1, #it.seen)
        assert.equals(1, card.items[2].bar:GetAlpha())
        assert.equals(1, card.items[3].bar:GetAlpha())
        assert.equals("", it.slots())
        it.build("player")
        assert.equals(1, #it.seen)
    end)
end)
