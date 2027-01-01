-- Art on the frames (FrameArt/) and the weather on them (Weather/): that nothing of ours is there while it is off, which
-- frames get art and which never, that it follows a size, a shape and a portrait, that secret sizes and values of the
-- game break nothing, how it grows, melts and changes, a fight, the previews and the page. How it looks is judged on the
-- sheet of scripts/frame-art-textures.ts and in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")

local TYPE = { Clear = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 }

-- saved = the weather settings of the player. Answers { session, env, fake, ns, seen } and helpers.
local function boot(saved)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, now = { type = 0, intensity = 0 } }
    world.now = 100
    env.Enum.WeatherType = TYPE
    env.C_Weather = {
        GetCurrentWeather = function()
            return it.now
        end,
    }
    env.IsIndoors = function()
        return it.inside == true
    end
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    local dui = Daylight.install(session, { saved = { Lustre = { weather = saved } } })
    it.dui, it.fake = dui, dui.fake
    it.ns = session:load("Lustre")
    dui.fake.login()
    session:flush()

    -- A frame DaylightUI makes.
    function it.make(kind, w, h, parts)
        local frame = env.CreateFrame("Frame", nil, env.UIParent)
        frame:SetSize(w, h)
        frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
        dui.fake.frames[kind] = dui.fake.frames[kind] or {}
        table.insert(dui.fake.frames[kind], { frame = frame, parts = parts })
        dui.fake.fire("FrameMade", kind, frame, "player")
        session:flush()
        return frame
    end
    function it.weather(kind, intensity)
        it.now = { type = kind, intensity = intensity }
        session:fire("WEATHER_CHANGED")
    end
    -- Lets the timer run that long.
    function it.wait(seconds)
        local gone = 0
        while gone < seconds do
            local live
            for _, ticker in ipairs(world.tickers or {}) do
                live = not ticker.cancelled and ticker or live
            end
            if not live then
                return
            end
            gone = gone + 0.05
            world.now = world.now + 0.05
            live.fn(live)
        end
    end
    function it.amount()
        return it.ns.Default("weather.amount")
    end
    function it.ticks()
        local count = 0
        for _, ticker in ipairs(world.tickers or {}) do
            count = count + (ticker.cancelled and 0 or 1)
        end
        return count
    end
    function it.spots()
        local out = {}
        if it.ns.Weather.art then
            it.ns.Weather.art:Each(function(spot)
                out[#out + 1] = spot
            end)
        end
        table.sort(out, function(a, b)
            return a.seed < b.seed
        end)
        return out
    end
    return it
end

local function pieces(spot, pool)
    local out = {}
    for _, texture in ipairs(spot.pools[pool] or {}) do
        if texture:IsShown() then
            out[#out + 1] = texture
        end
    end
    return out
end

local function art(ns, wants)
    local log = { dressed = 0, rested = 0 }
    local it = ns.FrameArt.New({
        wants = wants or function()
            return true
        end,
        dress = function(spot)
            log.dressed = log.dressed + 1
            local texture = spot:Take("one")
            texture:Show()
        end,
        rest = function()
            log.rested = log.rested + 1
        end,
    })
    return it, log
end

describe("FrameArt", function()
    it("never dresses the game's own windows or its locked aura buttons", function()
        local at = boot()
        local one, log = art(at.ns)
        one:Start()
        at.make("gamewindow", 300, 200)
        at.make("aura", 30, 30)
        assert.equals(0, log.dressed)
        at.make("unit", 200, 50)
        assert.equals(1, log.dressed)
        assert.same({}, at.seen)
    end)

    it("dresses a frame once, again when its size changes, and not when only its colors did", function()
        local at = boot()
        local one, log = art(at.ns)
        one:Start()
        local frame = at.make("unit", 200, 50)
        at.fake.fire("FrameStyled", "unit", frame, "player")
        at.session:flush()
        assert.equals(1, log.dressed)
        frame:SetSize(240, 50)
        at.fake.fire("FrameStyled", "unit", frame, "player")
        at.session:flush()
        assert.equals(2, log.dressed)
        one:Each(function(spot)
            assert.equals(240, spot.w)
            assert.equals(1, #spot.pools.one) -- the texture is used again
        end)
    end)

    it("takes everything off with Stop, hears nothing after it, and comes back with Start", function()
        local at = boot()
        local one, log = art(at.ns)
        one:Start()
        at.make("unit", 200, 50)
        local spot
        one:Each(function(s)
            spot = s
        end)
        one:Stop()
        assert.equals(false, spot.root:IsShown())
        assert.equals(false, spot.pools.one[1]:IsShown())
        assert.equals(1, log.rested)
        at.make("unit", 100, 50)
        assert.equals(1, log.dressed)
        one:Start()
        at.session:flush()
        assert.equals(true, spot.root:IsShown())
        assert.equals(2, log.dressed)
    end)

    it("leaves a frame alone whose size is secret, and dresses it once it is not", function()
        local at = boot()
        local one, log = art(at.ns)
        one:Start()
        local frame = at.make("tooltip", Harness.secret(200), Harness.secret(80))
        assert.equals(0, log.dressed)
        assert.same({}, at.seen)
        frame:SetSize(200, 80)
        at.fake.fire("FrameStyled", "tooltip", frame)
        at.session:flush()
        assert.equals(1, log.dressed)
    end)

    it("makes a second outline for a portrait, in its shape, and keeps the box's edge free under it", function()
        local at = boot()
        local one = art(at.ns)
        one:Start()
        local frame = at.env.CreateFrame("Frame", nil, at.env.UIParent)
        local portrait = at.env.CreateFrame("Frame", nil, frame)
        portrait:SetSize(60, 60)
        local file = "band"
        frame.ringFile = "x\\portrait-" .. file .. ".png"
        frame:SetSize(200, 50)
        local spots = {}
        local function look()
            at.fake.fire("FrameStyled", "unit", frame, "player")
            at.session:flush()
            one:Each(function(spot)
                spots[spot.key] = spot
            end)
        end
        at.fake.frames.unit = { { frame = frame, parts = { portrait = portrait } } }
        look()
        assert.equals(30, spots.portrait.r)
        assert.equals(nil, spots.box.r)
        frame.ringFile = "x\\portrait-angled-l-band.png"
        look()
        assert.equals(nil, spots.portrait.r)
        assert.equals("left", spots.portrait.angled)
        assert.truthy(spots.portrait:Runs("bottom")[1][1] > 0)
        portrait:Hide()
        look()
        assert.equals(false, spots.portrait.root:IsShown())
        spots.box.holes = { top = { -10, 40 }, bottom = { 60, 90 } }
        assert.same({ { 40, 200 } }, spots.box:Runs("top"))
        assert.same({ { 0, 60 }, { 90, 200 } }, spots.box:Runs("bottom"))
    end)

    -- A unit frame with a portrait and, where asked, the line of a flat ring. ring = { w, h }.
    local function faced(at, one, file, ring)
        local env = at.env
        local frame = env.CreateFrame("Frame", nil, env.UIParent)
        frame:SetSize(200, 50)
        frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
        local portrait = env.CreateFrame("Frame", nil, frame)
        portrait:SetSize(60, 60)
        -- As if it hung on the frame: the stubs only know places on UIParent.
        portrait:SetPoint("CENTER", env.UIParent, "BOTTOMLEFT", 100, 125)
        frame.ringFile = file
        local line
        if ring then
            line = portrait:CreateTexture(nil, "BACKGROUND")
            line:SetSize(ring[1], ring[2])
            line:SetPoint("CENTER", env.UIParent, "BOTTOMLEFT", 100, 125)
        end
        at.fake.frames.unit = { { frame = frame, parts = { portrait = portrait, ring = line } } }
        local function look()
            at.fake.fire("FrameStyled", "unit", frame, "player")
            at.session:flush()
            local spots = {}
            one:Each(function(spot)
                spots[spot.key] = spot
            end)
            return spots
        end
        return look, frame, portrait
    end

    it("gives a portrait with a flat line or none the shape of that line, not a circle", function()
        for _, case in ipairs({
            { "WHITE8x8", { 53, 53 }, w = 53 },
            { "WHITE8x8", { 74, 53 }, w = 74 }, -- a wide box
            { "portrait-square-hole.png", { 53, 53 }, w = 53 },
            { "portrait-angled-l-hole.png", { 53, 53 }, w = 53, angled = "left" },
            { "portrait-angled-r-hole.png", { 53, 53 }, w = 53, angled = "right" },
            { "socket-disc.png", { 60, 60 }, r = 30 },
        }) do
            local at = boot()
            local one = art(at.ns)
            one:Start()
            local spots = faced(at, one, "x\\" .. case[1], case[2])()
            assert.equals(case.r, spots.portrait.r)
            assert.equals(case.angled, spots.portrait.angled)
            if case.w then
                assert.equals(case.w, spots.portrait.w)
                assert.equals(53, spots.portrait.h)
                assert.same({ { case.w / 2, 200 } }, spots.box:Runs("top"))
            end
            assert.same({}, at.seen)
        end
    end)

    it("hangs nothing round a portrait without a background, and keeps the box free under it", function()
        local at = boot()
        local one = art(at.ns)
        one:Start()
        local look, _, portrait = faced(at, one, "x\\portrait-band.png")
        portrait.bare = true
        local spots = look()
        assert.equals(nil, spots.portrait)
        assert.truthy(spots.box:Runs("top")[1][1] > 10)
        portrait.bare = nil
        assert.equals(30, look().portrait.r)
    end)

    it("does not dress a frame again on each frame of its portrait's pop", function()
        local at = boot()
        local one, log = art(at.ns)
        one:Start()
        local look, _, portrait = faced(at, one, "x\\portrait-band.png")
        local free = look().box:Runs("top")
        local dressed = log.dressed
        -- The stubs' places know no scale: the middle is given as the game would have it.
        for _, scale in ipairs({ 0.6, 0.9, 1.1 }) do
            portrait:SetScale(scale)
            portrait.GetRect = function()
                return 100 / scale - 30, 125 / scale - 30, 60, 60
            end
            assert.truthy(math.abs(free[1][1] - look().box:Runs("top")[1][1]) < 0.001)
        end
        assert.equals(dressed, log.dressed)
    end)

    it("keeps the edge free where a name tab stands on it", function()
        local at = boot()
        local one = art(at.ns)
        one:Start()
        local env = at.env
        local frame = env.CreateFrame("Frame", nil, env.UIParent)
        frame:SetSize(200, 50)
        frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
        frame.tab = env.CreateFrame("Frame", nil, frame)
        frame.tab:SetSize(80, 16)
        frame.tab:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 120, 149)
        at.fake.frames.unit = { { frame = frame, parts = {} } }
        local function runs()
            at.fake.fire("FrameStyled", "unit", frame, "player")
            at.session:flush()
            local out
            one:Each(function(spot)
                out = spot:Runs("top")
            end)
            return out
        end
        assert.same({ { 0, 16 }, { 104, 200 } }, runs())
        frame.tab:SetWidth(300)
        assert.same({ { 0, 16 } }, runs())
        frame.tab:Hide()
        assert.same({ { 0, 200 } }, runs())
        frame.tab:Show()
        frame.tab:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 120, 190) -- lifted far above
        frame.tab.GetRect = function()
            return 120, 190, 80, 16
        end
        assert.same({ { 0, 200 } }, runs())
        assert.same({}, at.seen)
    end)

    it("fades with an action button's own panel, and knows a button that is no box", function()
        local at = boot()
        local one = art(at.ns)
        one:Start()
        local button = at.env.CreateFrame("Frame", nil, at.env.UIParent)
        button:SetSize(40, 40)
        local panel = at.env.CreateFrame("Frame", nil, button)
        local edge = panel:CreateTexture(nil, "BORDER")
        at.fake.frames.actionbutton = { { frame = button, parts = { border = { TL = edge } } } }
        local function look()
            at.fake.fire("FrameStyled", "actionbutton", button)
            at.session:flush()
            local found
            one:Each(function(spot)
                found = spot
            end)
            return found
        end
        assert.equals(panel, look().root:GetParent()) -- DaylightUI hides an empty button by this panel's alpha
        assert.equals(nil, look().r)
        edge:SetTexture("x\\shape-circle.png")
        assert.equals(20, look().r)
        edge:SetTexture("x\\shape-diamond.png")
        assert.equals(nil, look())
        assert.same({}, at.seen)
    end)

    it("hangs on the minimap's panel itself, and hears of a ring that is made later", function()
        local at = boot()
        local one = art(at.ns)
        one:Start()
        local env = at.env
        at.fake.addScope("InfoPanel")
        local host = env.CreateFrame("Frame", nil, env.UIParent)
        local panel = env.CreateFrame("Frame", nil, host)
        panel:SetSize(180, 180)
        local parts = { body = panel }
        at.make("infopanel", 180, 180, parts)
        local spots = {}
        local function look()
            spots = {}
            one:Each(function(spot)
                spots[spot.key] = spot
            end)
        end
        look()
        assert.equals(panel, spots.box.root:GetParent())
        panel:Hide() -- a round map without its box: DaylightUI hides only the panel
        assert.equals(false, spots.box.root:IsVisible())
        local ring = env.CreateFrame("Frame", nil, env.UIParent)
        parts.ring = ring:CreateTexture(nil, "ARTWORK")
        parts.ring:SetSize(170, 170)
        at.fake.playerSets("InfoPanel", "map.shape", "round")
        at.session:flush()
        look()
        assert.equals(85, spots.ring.r)
        one:Stop()
        at.fake.playerSets("InfoPanel", "map.shape", "square")
        assert.equals(false, spots.ring.root:IsShown())
        assert.same({}, at.seen)
    end)

    it("lets two features hang on one frame, each on a frame of its own", function()
        local at = boot()
        local one, two = art(at.ns), art(at.ns)
        one:Start()
        two:Start()
        at.make("unit", 200, 50)
        local roots = {}
        for _, each in ipairs({ one, two }) do
            each:Each(function(spot)
                roots[#roots + 1] = spot.root
            end)
        end
        assert.equals(2, #roots)
        assert.truthy(roots[1] ~= roots[2])
        one:Stop()
        assert.equals(true, roots[2]:IsShown())
    end)

    it("has a setting for each kind of frame", function()
        local at = boot()
        local count = 0
        for _, group in ipairs(at.ns.FrameArt.KINDS) do
            assert.equals(group.on, at.ns.Default("weather.kinds." .. group.id))
            count = count + 1
        end
        for _ in pairs(at.ns.Default("weather.kinds")) do
            count = count - 1
        end
        assert.equals(0, count)
    end)
end)

describe("Weather", function()
    it("is off at first: no event, no timer, nothing on a frame", function()
        local at = boot()
        at.make("unit", 200, 50)
        at.weather(TYPE.Snow, 1)
        assert.equals(nil, at.ns.Weather.art)
        assert.equals(0, at.ticks())
        assert.equals(nil, next(at.world.events.WEATHER_CHANGED or {}))
    end)

    it("reads the game's weather whatever the intensity is", function()
        local at = boot()
        local Weather, secret = at.ns.Weather, Harness.secret
        assert.equals(0.5, Weather.Normal(0.5))
        assert.equals(0.5, Weather.Normal(5))
        assert.equals(0.5, Weather.Normal(50))
        assert.equals(1, Weather.Normal(4000))
        assert.equals(0.35, Weather.Normal(0))
        assert.equals(0.6, Weather.Normal(nil))
        assert.equals(0.6, Weather.Normal(secret(3)))
        assert.equals(0.6, Weather.Normal(0 / 0))
        for name, kind in pairs({ Rain = "rain", Snow = "snow", Sandstorm = "sand" }) do
            at.now = { type = TYPE[name], intensity = 1 }
            assert.equals(kind, (Weather.Read()))
        end
        for _, now in ipairs({ { type = 0 }, { type = 4 }, { type = secret(2) }, {}, secret({}) }) do
            at.now = now
            assert.equals(nil, (Weather.Read()))
            assert.equals("string", type(Weather.Raw()))
        end
        at.env.C_Weather = nil
        assert.equals(nil, (Weather.Read()))
        at.now, at.inside = nil, true
        assert.truthy(Weather.Raw():find("indoors", 1, true))
        assert.same({}, at.seen)
    end)

    it("settles slowly, then the timer ends; the falling is the game's animation", function()
        local at = boot({ on = true })
        at.make("unit", 200, 50)
        assert.equals(0, at.ticks())
        at.weather(TYPE.Snow, 1)
        assert.equals(1, at.ticks())
        at.wait(2)
        local spot = at.spots()[1]
        local cap = pieces(spot, "snow-cap")[1]
        local early = cap:GetHeight()
        at.wait(200)
        assert.truthy(cap:GetHeight() > early)
        assert.equals(0, at.ticks())
        assert.equals(at.amount(), spot.level)
        assert.truthy(#pieces(spot, "icicles") > 0)
        assert.truthy(#pieces(spot, "flakes") > 0)
        assert.equals(true, pieces(spot, "flakes")[1].group._playing)
        assert.same({}, at.seen)
    end)

    it("drips only from an edge that is free", function()
        local at = boot({ on = true })
        at.make("unit", 200, 50)
        at.weather(TYPE.Snow, 1)
        at.wait(200)
        local spot = at.spots()[1]
        local function melt(runs)
            spot.Runs = function()
                return runs
            end
            at.ns.WeatherArt.Dress(spot, "snow")
            local count = 0
            for _, texture in ipairs(spot.movers) do
                count = count + (texture.drip and 1 or 0)
            end
            return count
        end
        assert.truthy(melt({ { 0, 200 } }) > 0)
        assert.equals(0, melt({}))
        assert.same({}, at.seen)
    end)

    it("melts indoors and settles again outside, unless the player wants it there too", function()
        local at = boot({ on = true })
        at.make("unit", 200, 50)
        at.weather(TYPE.Snow, 1)
        at.wait(200)
        local spot = at.spots()[1]
        at.inside = true
        at.session:fire("ZONE_CHANGED_INDOORS")
        at.wait(1)
        assert.equals("drips", spot.moves)
        at.wait(10)
        assert.equals(0, spot.level)
        assert.equals(0, #pieces(spot, "snow-cap"))
        assert.equals(0, at.ticks())
        at.ns.Set("weather.indoors", false)
        at.wait(200)
        assert.equals(at.amount(), spot.level)
    end)

    it("lets one weather go before the next comes", function()
        local at = boot({ on = true })
        at.make("unit", 200, 50)
        at.weather(TYPE.Snow, 1)
        at.wait(200)
        at.weather(TYPE.Rain, 1)
        at.wait(1)
        local spot = at.spots()[1]
        assert.truthy(#pieces(spot, "snow-cap") > 0)
        at.wait(300)
        assert.equals(0, #pieces(spot, "snow-cap"))
        assert.truthy(#pieces(spot, "wet strip") > 0)
        assert.truthy(#pieces(spot, "drops") > 0)
    end)

    it("is calm in a fight, or hidden, or as always", function()
        local at = boot({ on = true, source = "rain" })
        at.make("unit", 200, 50)
        at.wait(200)
        local spot = at.spots()[1]
        at.session:setCombat(true)
        assert.equals("none", spot.moves)
        assert.equals(0.6, spot.root:GetAlpha())
        at.session:setCombat(false)
        assert.equals("falls", spot.moves)
        assert.equals(1, spot.root:GetAlpha())
        at.ns.Set("weather.combat", "same")
        at.session:setCombat(true)
        assert.equals("falls", spot.moves)
        at.session:setCombat(false)
        at.session:flush()
        at.ns.Set("weather.combat", "none")
        at.session:setCombat(true)
        at.wait(20)
        assert.equals(0, spot.level)
        assert.same({}, at.seen)
    end)

    it("stands still, all at once, when motion is off in DaylightUI", function()
        local at = boot({ on = true, source = "sand" })
        at.fake.motion = false
        at.fake.playerSets("general", "motion", false)
        at.make("unit", 200, 50)
        local spot = at.spots()[1]
        assert.equals(at.amount(), spot.level)
        assert.equals("none", spot.moves)
        assert.equals(0, at.ticks())
    end)

    it("starts its animations again when a frame comes back into sight", function()
        local at = boot({ on = true, source = "snow" })
        local frame = at.make("unit", 200, 50)
        at.wait(200)
        local flake = pieces(at.spots()[1], "flakes")[1]
        local plays = flake.group._plays
        frame:Hide()
        assert.equals(false, flake.group._playing)
        frame:Show()
        at.session:flush()
        assert.equals(true, flake.group._playing)
        assert.truthy(flake.group._plays > plays)
    end)

    it("follows the switch of each kind", function()
        local at = boot({ on = true, source = "snow" })
        at.make("unit", 200, 50)
        at.make("actionbutton", 40, 40)
        assert.equals(2, #at.spots())
        at.ns.Set("weather.kinds.action", false)
        at.session:flush()
        assert.equals(1, #at.spots())
        at.ns.Set("weather.kinds.action", true)
        at.session:flush()
        assert.equals(2, #at.spots())
    end)

    it("goes away whole when it is switched off", function()
        local at = boot({ on = true, source = "snow" })
        at.make("unit", 200, 50)
        at.wait(200)
        local spot = at.spots()[1]
        at.ns.Set("weather.on", false)
        assert.equals(0, #at.spots())
        assert.equals(false, spot.root:IsShown())
        assert.equals(0, at.ticks())
        assert.equals(nil, next(at.world.events.WEATHER_CHANGED or {}))
        at.ns.Set("weather.on", true)
        at.wait(200)
        assert.equals(1, #at.spots())
    end)

    it("previews each weather while it is off, and then leaves nothing", function()
        local at = boot()
        at.ns.Weather.Preview("sand")
        at.make("unit", 200, 50)
        at.wait(8)
        local spot = at.spots()[1]
        assert.equals(at.amount(), spot.level)
        assert.truthy(#pieces(spot, "sand-cap") > 0)
        at.ns.Weather.Preview("rain")
        at.wait(8)
        assert.truthy(#pieces(spot, "wet strip") > 0)
        at.wait(60)
        assert.equals(nil, at.ns.Weather.Previews())
        assert.equals(0, #at.spots())
        assert.equals(0, at.ticks())
        assert.same({}, at.seen)
    end)

    it("is at full strength from the start of a preview in a fight, and fainter again after it", function()
        local at = boot({ on = true, source = "snow", combat = "less" })
        at.make("unit", 200, 50)
        at.wait(100)
        at.session:fire("PLAYER_REGEN_DISABLED")
        at.env.InCombatLockdown = function()
            return true
        end
        local root = at.spots()[1].root
        local calm = root:GetAlpha()
        at.ns.Weather.Preview("snow")
        assert.truthy(root:GetAlpha() > calm)
        at.ns.Weather.Preview(nil)
        assert.equals(calm, root:GetAlpha())
        assert.same({}, at.seen)
    end)

    it("lets go when the player turns motion off while an ended preview still melts", function()
        local at = boot()
        at.ns.Weather.Preview("snow")
        at.make("unit", 200, 50)
        at.wait(8)
        at.ns.Weather.Preview(nil)
        at.wait(0.5)
        assert.equals(1, #at.spots())
        at.fake.motion = false
        at.fake.playerSets("general", "motion", false)
        assert.equals(0, #at.spots())
        assert.equals(0, at.ticks())
        at.make("unit", 210, 50)
        assert.equals(0, #at.spots())
        assert.same({}, at.seen)
    end)

    it("lets go of everything after an error, and tells the game's error handler once", function()
        local at = boot({ on = true, source = "snow" })
        at.make("unit", 200, 50)
        at.ns.WeatherArt.Dress = function()
            error("a broken heap")
        end
        at.make("unit", 210, 50)
        at.make("unit", 220, 50)
        assert.equals(1, #at.seen, table.concat(at.seen, " || "))
        assert.truthy(at.seen[1]:find("a broken heap", 1, true))
        assert.equals(0, #at.spots())
        assert.equals(0, at.ticks())
    end)

    it("lays snow on the curve of an arch, frost on its foot, and icicles under that", function()
        local at = boot({ on = true, source = "snow", amount = 1 })
        local frame = at.make("unit", 260, 65)
        local layer = at.ns.Weather.art
        layer:Leave(frame)
        local spot = layer:Adopt(frame, "dayarc", { arch = true })[1]
        at.ns.WeatherArt.Show(spot, 1)
        assert.equals(0, #spot.caps) -- no straight heap in the air
        assert.equals(4, #spot.arcs)
        local _, _, on = spot.arcs[1]:GetPoint(1)
        assert.equals("BOTTOM", on)
        -- The picture of half a circle, pressed as flat as the arch is.
        assert.truthy(math.abs(spot.arcs[1]:GetWidth() / spot.arcs[1]:GetHeight() - 4) < 0.01)
        assert.truthy(#pieces(spot, "icicles") > 3)
        for _, icicle in ipairs(pieces(spot, "icicles")) do
            assert.equals("BOTTOMLEFT", icicle.on)
        end
        -- A light snow rests between two pictures: the next one is no pale ghost over the heap.
        at.ns.WeatherArt.Show(spot, 0.3)
        assert.equals(1, spot.arcs[1]:GetAlpha())
        assert.truthy(spot.arcs[2]:GetAlpha() < 0.05)
    end)

    it("never uses the same heap twice in a row", function()
        local at = boot({ on = true, source = "snow" })
        at.make("infopanel", 10, 10)
        at.make("window", 1200, 60)
        at.wait(200)
        local caps = pieces(at.spots()[1], "snow-cap")
        assert.truthy(#caps > 8)
        for i = 2, #caps do
            local a, b = caps[i - 1]._texCoord, caps[i]._texCoord
            assert.truthy(a and b)
            assert.truthy(math.min(a[1], a[2]) ~= math.min(b[1], b[2]) or a[3] ~= b[3])
        end
    end)

    it("writes the raw values to the chat with /dui weather", function()
        local at = boot()
        at.now = { type = TYPE.Rain, intensity = 0.37 }
        at.fake.commands.weather()
        local chat = at.session:chat()
        assert.truthy(chat[#chat]:find("type 1 (Rain), intensity 0.37, outdoors", 1, true))
    end)
end)

describe("the Weather page", function()
    it("shows the picked weather, saves, previews and undoes", function()
        local at = boot()
        local page = Pages.open(at.session, at.dui, "Lustre.weather")
        page.refresh()
        assert.equals("Snow", page.title())
        at.ns.Set("weather.source", "rain")
        page.refresh()
        assert.equals("Rain", page.title())
        assert.truthy(page.files(page.stage))
        local function row(label)
            for _, one in ipairs(page.rows) do
                if one.label == label then
                    return one.item
                end
            end
        end
        row("Preview sand").func()
        page.refresh()
        assert.equals("Sand", page.title())
        assert.equals("sand", at.ns.Weather.Previews())
        row("Preview sand").func()
        assert.equals(nil, at.ns.Weather.Previews())
        at.ns.Set("weather.kinds.chat", false)
        at.ns.ResetWeather()
        assert.equals(true, at.ns.Get("weather.kinds.chat"))
        assert.equals("real", at.ns.Get("weather.source"))
        assert.same({}, at.seen)
    end)

    it("has DaylightUI's own rows for every setting, and its Undo takes each back", function()
        local at = boot()
        local page = Pages.open(at.session, at.dui, "Lustre.weather")
        local shown = at.fake.openPage("Lustre.weather")
        local items = {}
        for _, row in ipairs(page.rows) do
            assert.is_true(row.item.type ~= "custom")
            items[row.item.key or ""] = row.item
        end
        for key, type in pairs({ ["weather.source"] = "dropdown", ["weather.combat"] = "dropdown" }) do
            assert.equals(type, items[key].type)
            assert.equals(at.ns.Default(key), items[key].default)
            assert.truthy(items[key].desc ~= "")
        end
        assert.same({ "real", "snow", "rain", "sand" }, items["weather.source"].order)
        at.dui.Options.Set(shown, items["weather.source"], "sand")
        assert.equals("sand", at.ns.Get("weather.source"))
        assert.truthy(at.dui.Options.Undo.Back())
        assert.equals("real", at.ns.Get("weather.source"))
        assert.same({}, at.seen)
    end)

    it("leaves the preview's picture when a weather is picked, the same one too", function()
        local at = boot({ source = "rain" })
        local page = Pages.open(at.session, at.dui, "Lustre.weather")
        local shown = at.fake.openPage("Lustre.weather")
        local source
        for _, row in ipairs(page.rows) do
            source = row.item.key == "weather.source" and row.item or source
        end
        page.click("Preview sand")
        assert.equals("Sand", page.title())
        at.dui.Options.Set(shown, source, "rain")
        assert.equals("Rain", page.title())
    end)
end)
