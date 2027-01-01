-- DaylightUI's flight timer as our window (Flights/Flights.lua, Window.lua): that nothing of ours is there until a look
-- is picked, that ours takes the place of theirs and always gives it back, what it says, and what happens at landing,
-- with other numbers, missing pieces, secret texts and errors. How it looks is judged on a sheet and in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")

local FRAME = 0.02

-- DaylightUI's Flight.lua as far as we follow it: a holder with its box, and the calls in their order.
local function theirFlight(it)
    local env, world = it.env, it.world
    local Flight = { SAMPLE = { total = 102, elapsed = 41, stops = { 0.55 } }, TEST_PART = "flight" }
    local flight
    local function build()
        if it.holder then
            return
        end
        local holder = env.CreateFrame("Frame", "DaylightUIFlightTimer", env.UIParent)
        env.DaylightUIFlightTimer = holder
        holder:Hide()
        local f = env.CreateFrame("Frame", nil, holder)
        holder.f, f.stops = f, {}
        for _, key in ipairs({ "label", "name", "from", "time" }) do
            f[key] = f:CreateFontString()
            f[key]:SetFont("Fonts\\Theirs.ttf", 12, "")
            f[key]:SetTextColor(1, 1, 1)
        end
        f.label:SetText("Flying to")
        f.bar = env.CreateFrame("StatusBar", nil, f)
        f.bar:SetMinMaxValues(0, 1)
        f.bar:SetValue(0)
        f.leave = env.CreateFrame("Button", nil, f)
        f.leave:EnableMouse(true)
        it.holder, it.f = holder, f
    end
    it.build = build
    local function show(o, elapsed, can)
        local f = it.f
        f.name:SetText(o.name)
        f.from:SetText(o.from)
        local p = o.total and math.min(1, elapsed / o.total) or 0
        f.time:SetText(o.total and string.format("%d left", (o.landAt or 1) * o.total - elapsed) or elapsed .. " s")
        f.time.tone = o.total and "pop" or "VALUE"
        f.bar:SetValue(p)
        for i in ipairs(o.stops or {}) do
            if not f.stops[i] then
                local dot = f:CreateTexture()
                dot.hit = env.CreateFrame("Frame", nil, f)
                dot.hit:EnableMouse(true)
                f.stops[i] = dot
            end
        end
        f.leave.want = can
        it.holder:Show()
    end
    function Flight.Update()
        if not it.dui:GetModule("QoL").db.flightTimer then
            if it.holder then
                it.holder:Hide()
            end
            return
        end
        build()
        if flight then
            show(flight, world.now - flight.start, not flight.early)
        elseif it.dui.testMode or it.fake.unlocked then
            show({ name = "Stormwind", from = "Ironforge", total = 102, stops = { 0.55 } }, 41, true)
        else
            it.holder:Hide()
        end
    end
    function Flight.OnTake() end
    function Flight.Hops()
        return it.hops
    end
    function Flight.Welcoming()
        return it.welcoming == true
    end
    function Flight.Welcome()
        it.welcoming = true
    end
    function Flight.LandEarly()
        it.asked = (it.asked or 0) + 1
    end
    function Flight.LeaveTip()
        return "Get off at Thelsamar", false
    end
    local function remember()
        it.char.flight = {
            key = flight.key,
            name = flight.name,
            from = flight.from,
            stops = flight.stops,
            names = flight.names,
            early = flight.early,
            landAt = flight.landAt,
            wall = env.time() - (world.now - flight.start),
        }
    end
    -- What the game and DaylightUI do together.
    function it.takeOff(o)
        Flight.OnTake(1)
        flight = o
        flight.start = world.now
        it.taxi = true
        remember()
        Flight.Update()
    end
    function it.early(at, name)
        flight.early, flight.landAt, flight.name = true, at, name
        remember()
        Flight.Update()
    end
    function it.count(total)
        flight.total = total
    end
    function it.land()
        local early = flight.early
        flight, it.char.flight, it.taxi = nil, nil, false
        Flight.Update()
        if not early then
            Flight.Welcome("there")
        end
    end
    function it.tick()
        if flight then
            show(flight, world.now - flight.start, not flight.early)
        end
    end
    return Flight
end

local function boot(saved, change)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, frames = {}, char = {}, zone = "Dun Morogh" }
    world.now = 1000
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    env.time = function()
        return 5000 + math.floor(world.now)
    end
    env.GetGameTime = function()
        return 12, 0
    end
    env.C_DateAndTime = env.C_DateAndTime or {}
    env.C_DateAndTime.IsDayTime = function()
        return true
    end
    env.UnitOnTaxi = function()
        return it.taxi == true
    end
    env.UnitFactionGroup = function()
        return it.faction or "Alliance"
    end
    env.GetZoneText = function()
        it.zoneAsked = (it.zoneAsked or 0) + 1
        return it.zone
    end
    env.C_Map = env.C_Map or {}
    env.C_Map.GetBestMapForUnit = function()
        return it.map
    end
    env.C_Map.GetMapInfo = function()
        return { parentMapID = 0 }
    end
    local dui = Daylight.install(session, { saved = { Lustre = saved } })
    it.dui, it.fake = dui, dui.fake
    local parts = {}
    dui.On = function(event, fn) -- DaylightUI's own, for what it does not tell plugins
        if event == "TestPartChanged" then
            parts[#parts + 1] = fn
        end
    end
    function it.testPart(...)
        for _, fn in ipairs(parts) do
            fn(...)
        end
    end
    dui.DB = {
        Character = function()
            return it.char
        end,
    }
    dui.fake.addScope("QoL", { flightTimer = true })
    it.flight = theirFlight(it)
    dui:GetModule("QoL").ns = { Flight = it.flight }
    if change then
        change(it)
    end
    local create = env.CreateFrame
    env.CreateFrame = function(...)
        local frame = create(...)
        it.frames[#it.frames + 1] = frame
        return frame
    end
    it.ns = session:load("Lustre")
    dui.fake.login()
    session:flush()

    function it.hooks()
        local n = 0
        for _, handle in ipairs(dui.fake.hooks) do
            n = n + (not handle.dead and handle.tbl == it.flight and 1 or 0)
        end
        return n
    end
    function it.ours()
        return it.ns.Flights.Window()
    end
    function it.run(seconds)
        for _ = 1, math.floor(seconds / FRAME + 0.5) do
            world.now = world.now + FRAME
            it.tick()
            local w = it.ours()
            if w and w.frame:IsVisible() then
                session:script(w.frame, "OnUpdate", FRAME)
            end
        end
    end
    function it.shown()
        return select(2, it.ours().State())
    end
    -- That DaylightUI's timer is whole again.
    function it.whole()
        assert.equals(1, it.holder:GetAlpha())
        for _, dot in ipairs(it.f.stops) do
            assert.equals(true, dot.hit._mouseMotion)
            assert.equals(false, dot.hit._mouseClicks)
        end
        assert.truthy(it.f.leave:IsMouseEnabled())
    end
    return it
end

local function looks(look, more)
    local set = { look = look or "standard" }
    for key, value in pairs(more or {}) do
        set[key] = value
    end
    return { flights = set }
end

-- Ironforge, Thelsamar, Stormwind: 102 seconds, the stop at 0.55.
local function byStop(more)
    local o = {
        key = "6>2",
        name = "Stormwind, Elwynn",
        from = "Ironforge, Dun Morogh",
        stops = { 0.55 },
        names = { "Thelsamar, Loch Modan" },
        total = 102,
    }
    for key, value in pairs(more or {}) do
        o[key] = value
    end
    return o
end
local HOPS = { { 6, 8, "Thelsamar, Loch Modan" }, { 8, 2, "Stormwind, Elwynn" } }

describe("the flight window", function()
    it("is not there while the look is DaylightUI's own", function()
        local it = boot()
        it.takeOff(byStop()) -- with it DaylightUI has made its own frames
        it.land()
        local before = #it.frames
        it.hops = HOPS
        it.takeOff(byStop())
        it.session:flush()
        assert.equals(0, it.hooks())
        assert.equals(before, #it.frames)
        assert.is_nil(it.ours())
        assert.equals(1, it.holder:GetAlpha())
        assert.truthy(it.f.leave:IsMouseEnabled())
        assert.is_nil(it.env.LustreFlightDB)
        assert.equals("off", (it.ns.Flights.Status()))
        it.land()
        assert.same({}, it.seen)
    end)

    for _, look in ipairs({ "standard", "large", "small" }) do
        it("takes the place of DaylightUI's timer in the look " .. look, function()
            local it = boot(looks(look, { size = 1.2 }))
            it.hops = HOPS
            it.build()
            it.holder:SetScale(1.5)
            it.takeOff(byStop())
            local w = it.ours()
            local size = it.ns.FlightWindow.SIZES[look]
            assert.truthy(w.frame:IsShown())
            assert.equals(size.w, w.frame:GetWidth())
            assert.equals(size.h, w.frame:GetHeight())
            assert.near(1.8, w.frame:GetScale(), 0.001)
            assert.same({ "TOP", it.holder, "TOP", 0, 10 }, { w.frame:GetPoint(1) })
            assert.equals(0, it.holder:GetAlpha())
            assert.truthy(it.holder:IsShown())
            assert.falsy(it.f.stops[1].hit:IsMouseEnabled())
            assert.falsy(it.f.leave:IsMouseEnabled())
            it.run(1)
            assert.near(1, w.frame:GetAlpha(), 0.001)
            assert.equals("Stormwind", w.name:GetText())
            assert.equals("6>2", it.env.LustreFlightDB.key)
            it.land()
            it.session:flush()
            it.run(1.2)
            it.session:flush()
            assert.is_nil(it.ours())
            assert.falsy(w.frame:IsShown())
            it.whole()
            assert.is_nil(it.env.LustreFlightDB)
            assert.same({}, it.seen)
        end)
    end

    it("follows the bar: line, creature and picture", function()
        local it = boot(looks())
        it.hops = HOPS
        it.takeOff(byStop())
        it.run(0.55 * 102)
        local w = it.ours()
        assert.near(0.55, it.shown(), 0.001)
        assert.near(276 * 0.55, w.fill:GetWidth(), 0.2)
        local _, _, _, x = w.strip.band:GetPoint(1)
        assert.near(-410, x, 1)
        _, _, _, x = w.flyer.body:GetPoint(1)
        assert.near(32 + 276 * 0.55 - 24, x, 0.2)
        assert.near(9, w.dots[2].side, 0.05) -- the dot has swollen
        assert.truthy(w.dots[1].lit)
        assert.falsy(w.dots[3].lit)
        it.run(20)
        assert.near(6, w.dots[2].side, 0.001)
        assert.truthy(w.dots[2].lit)
        assert.near(0.75, (w.strip.slots[2].art:GetVertexColor()), 0.3)
        assert.same({}, it.seen)
    end)

    it("says the place left, the zone, the points", function()
        local it = boot(looks())
        it.hops = HOPS
        it.takeOff(byStop())
        local w = it.ours()
        it.run(1)
        assert.equals("Leaving Ironforge", w.small:GetText())
        it.run(20)
        assert.equals("Now passing over Dun Morogh", w.small:GetText())
        it.zone = "Loch Modan"
        it.run(2)
        assert.equals("Now passing over Loch Modan", w.small:GetText())
        assert.near(1, w.small:GetAlpha(), 0.001)
        it.run(56 - 23)
        assert.equals("Now passing over Thelsamar", w.small:GetText())
        it.run(20)
        for _, zone in ipairs({ Harness.secret("Elwynn"), "" }) do
            it.zone = zone
            it.run(1.5)
            assert.equals("", w.small:GetText())
        end
        it.zone = nil
        it.run(1.5)
        assert.equals("", w.small:GetText())
        assert.truthy(it.zoneAsked < 90)
        assert.same({}, it.seen)
    end)

    it("asks for the switches of DaylightUI's timer", function()
        local it = boot(looks("standard", { over = true }))
        local db = it.dui:GetModule("QoL").db
        db.flightLine, db.flightLabel, db.flightTime, db.flightFrom = false, false, false, false
        it.takeOff(byStop())
        local w = it.ours()
        it.run(1)
        assert.falsy(w.fill:IsShown())
        assert.equals(0, #w.dots)
        assert.equals("", w.label:GetText())
        assert.equals("", w.time:GetText())
        assert.equals("Now passing over Dun Morogh", w.small:GetText())
        local _, _, _, x = w.flyer.body:GetPoint(1)
        it.run(10)
        local _, _, _, later = w.flyer.body:GetPoint(1)
        assert.truthy(later > x)
        db.flightLine, db.flightStops = true, false
        it.flight.Update()
        assert.truthy(w.fill:IsShown())
        assert.truthy(w.dots[1].on)
        assert.falsy(w.dots[2] and w.dots[2].on)
        assert.truthy(w.dots[3].on)
        assert.same({}, it.seen)
    end)

    it("names a stop under the pointer and lets clicks through", function()
        local it = boot(looks())
        it.takeOff(byStop())
        local w = it.ours()
        local hit = w.dots[2].hit
        assert.equals(true, hit._mouseMotion)
        assert.equals(false, hit._mouseClicks)
        it.session:script(hit, "OnEnter")
        assert.equals("Thelsamar", it.env.GameTooltip._lines[1])
        assert.falsy(w.dots[3].hit:IsShown())
        assert.falsy(w.frame:IsMouseEnabled())
    end)
end)

describe("a flight that is counted anew", function()
    it("glides to a near place in half a second", function()
        local it = boot(looks())
        it.takeOff(byStop())
        it.run(30)
        local before = it.shown()
        it.count(120)
        it.run(FRAME)
        assert.near(before, it.shown(), 0.01)
        it.run(0.6)
        assert.near(30.62 / 120, it.shown(), 0.001)
        assert.same({}, it.seen)
    end)

    it("fades out and in when it is far, and lays no picture in between", function()
        local it = boot(looks())
        it.takeOff(byStop())
        it.run(20)
        it.count(25)
        local w = it.ours()
        it.run(0.2)
        assert.truthy(it.shown() < 0.25)
        assert.truthy(w.strip.band:GetAlpha() < 0.3)
        it.run(0.4)
        assert.near(20.6 / 25, it.shown(), 0.005)
        assert.equals(1, w.strip.band:GetAlpha())
        assert.same({}, it.seen)
    end)

    it("knows the seconds from the time gone by, also after a /reload in the air", function()
        local first = boot(looks())
        first.hops = HOPS
        first.takeOff(byStop())
        local points = first.env.LustreFlightDB
        local it = boot(looks())
        it.env.LustreFlightDB = points
        it.takeOff(byStop())
        it.run(5)
        assert.equals("Leaving Ironforge", it.ours().small:GetText())
        it.run(20)
        assert.equals("thelsamar", it.ns.Flights.Last().points[2].place.id)
        assert.equals("Now passing over Dun Morogh", it.ours().small:GetText())
    end)
end)

describe("a flight nobody knows the time of", function()
    it("counts up on a thin line, over the last point in this zone", function()
        local it = boot(looks())
        it.hops = HOPS
        it.takeOff(byStop({ total = false }))
        it.run(2)
        local w = it.ours()
        assert.truthy(string.find(w.time:GetText(), " in the air", 1, true))
        assert.falsy(w.fill:IsShown())
        assert.equals(0, #w.dots)
        local _, _, _, x = w.flyer.body:GetPoint(1)
        assert.near(170 - 24, x, 0.01)
        _, _, _, x = w.strip.band:GetPoint(1)
        assert.equals(0, -x)
        it.map = 1432
        it.run(3)
        _, _, _, x = w.strip.band:GetPoint(1)
        assert.equals(-410, x)
        it.count(102)
        it.run(1)
        assert.truthy(w.fill:IsShown())
        assert.truthy(w.dots[3].on)
        assert.same({}, it.seen)
    end)

    it("takes a bar that stands at 0 for the same", function()
        local it = boot(looks())
        it.takeOff(byStop())
        it.tick = function()
            it.f.bar:SetValue(0)
        end
        it.run(4)
        assert.truthy(it.ours().fill:IsShown())
        it.run(2)
        assert.falsy(it.ours().fill:IsShown())
    end)
end)

describe("the landing", function()
    it("runs on to the destination, then the window goes", function()
        local it = boot(looks())
        it.takeOff(byStop())
        it.run(95)
        it.land()
        assert.equals("fly", (it.ours().State())) -- it waits one frame for the welcome
        it.session:flush()
        assert.equals("land", (it.ours().State()))
        it.run(0.32)
        assert.near(1, it.shown(), 0.001)
        assert.truthy(it.ours().frame:IsShown())
        it.run(0.4)
        assert.is_nil(it.ours())
        assert.same({}, it.seen)
    end)

    it("fades to the destination when it was far", function()
        local it = boot(looks())
        it.takeOff(byStop())
        it.run(20)
        it.land()
        it.session:flush()
        it.run(0.3)
        local _, _, _, x = it.ours().strip.band:GetPoint(1)
        assert.near(-820, x, 0.01)
    end)

    it("ends at the stop of an early landing, and only fades", function()
        local it = boot(looks())
        it.hops = HOPS
        it.takeOff(byStop())
        it.run(20)
        local w = it.ours()
        assert.truthy(w.leave:IsShown())
        it.early(0.55, "Thelsamar, Loch Modan")
        it.run(60)
        assert.falsy(w.leave:IsShown())
        assert.equals("Thelsamar", w.name:GetText())
        assert.near(0.55, it.shown(), 0.001)
        local greeted
        it.ns.Flights.Greet = function()
            greeted = true
        end
        it.land()
        it.welcoming = true -- one of a preview, say: this landing has none
        it.session:flush()
        it.run(0.4)
        assert.is_nil(it.ours())
        assert.is_nil(greeted)
        assert.same({}, it.seen)
    end)

    it("leaves the window to a postcard that wants it", function()
        local it = boot(looks())
        it.hops = HOPS
        it.takeOff(byStop())
        it.run(100)
        local route, window
        it.ns.Flights.Greet = function(one, w)
            route, window = one, w
            return true
        end
        it.land()
        it.session:flush()
        it.run(2)
        assert.equals(it.ours(), window)
        assert.equals("stormwind", route.points[route.goal].place.id)
        assert.equals("Stormwind", route.points[route.goal].name)
        assert.equals(route, it.ns.Flights.Last())
        assert.same({ 340, 124, 490, 245 }, { window.Box() })
        it.map = 1453
        assert.equals(true, it.ns.Flights.Arrived(route))
        it.map = 1455
        assert.equals(false, it.ns.Flights.Arrived(route))
        window.Close()
        it.run(0.5)
        it.ns.Flights.Done()
        assert.is_nil(it.ours())
        assert.is_nil(it.ns.Flights.Last())
    end)

    it("goes at once when nobody can see it", function()
        local it = boot(looks())
        it.takeOff(byStop())
        it.run(5)
        it.env.UIParent:Hide()
        it.land()
        it.session:flush()
        assert.is_nil(it.ours())
        it.whole()
    end)
end)

describe("giving the timer back", function()
    it("happens when the look is DaylightUI's again, in the air", function()
        local it = boot(looks())
        it.takeOff(byStop())
        it.run(5)
        it.ns.Set("flights.look", "daylight")
        it.whole()
        assert.is_nil(it.ours())
        assert.equals(0, it.hooks())
        assert.is_nil(it.env.LustreFlightDB)
        it.ns.Set("flights.look", "small")
        assert.equals(300, it.ours().frame:GetWidth())
        assert.equals(0, it.holder:GetAlpha())
        it.ns.Set("flights.look", "large")
        assert.equals(420, it.ours().frame:GetWidth())
        it.run(1)
        assert.same({}, it.seen)
    end)

    it("happens when DaylightUI's timer is switched off in the air", function()
        local it = boot(looks())
        it.takeOff(byStop())
        it.run(5)
        it.dui:GetModule("QoL").db.flightTimer = false
        it.flight.Update()
        it.session:flush()
        it.run(1)
        it.session:flush()
        assert.is_nil(it.ours())
        it.whole()
        assert.equals("timer", (it.ns.Flights.Status()))
    end)

    for name, breaks in pairs({
        ["a frame"] = function(it)
            it.f.bar.GetValue = function()
                error("no bar")
            end
        end,
        ["the words"] = function(it)
            it.f.time.GetTextColor = function()
                error("no color")
            end
        end,
        ["the zone"] = function(it)
            it.env.GetZoneText = function()
                error("no zone")
            end
        end,
    }) do
        it("happens after an error in " .. name .. ", which is told once", function()
            local it = boot(looks())
            it.takeOff(byStop())
            it.run(3)
            breaks(it)
            it.run(3)
            assert.equals(1, #it.seen)
            assert.is_nil(it.ours())
            it.whole()
            assert.equals(0, it.hooks())
            assert.equals("error", (it.ns.Flights.Status()))
        end)
    end

    it("happens when the timer is not as we know it", function()
        for _, odd in ipairs({
            function(it)
                it.build()
                it.f.bar:SetMinMaxValues(0, 100)
            end,
            function(it)
                it.stops = { 0.7, 0.3 }
            end,
        }) do
            local it = boot(looks())
            odd(it)
            it.takeOff(byStop({ stops = it.stops }))
            assert.is_nil(it.ours())
            assert.equals(1, it.holder:GetAlpha())
            assert.truthy(it.f.leave:IsMouseEnabled())
            assert.equals("odd", (it.ns.Flights.Status()))
            it.land()
            it.session:flush()
            assert.same({}, it.seen)
        end
    end)

    for _, name in ipairs({ "Update", "OnTake", "Hops", "Welcoming", "LandEarly", "LeaveTip" }) do
        it("never took it when DaylightUI has no " .. name, function()
            local it = boot(looks(), function(one)
                one.flight[name] = nil
            end)
            assert.equals(0, it.hooks())
            assert.equals("missing", (it.ns.Flights.Status()))
            assert.same({}, it.seen)
        end)
    end

    it("never took it when a text of the timer is gone", function()
        local it = boot(looks())
        it.build()
        it.f.from = { SetText = function() end }
        it.takeOff(byStop())
        assert.is_nil(it.ours())
        assert.equals(1, it.holder:GetAlpha())
        assert.equals("odd", (it.ns.Flights.Status()))
    end)
end)

describe("around the flight", function()
    it("shows the sample in test mode and while frames are unlocked", function()
        local it = boot(looks())
        it.dui.testMode = true
        it.flight.Update()
        it.fake.fire("TestModeChanged", true)
        it.run(1)
        assert.near(41 / 102, it.shown(), 0.001)
        assert.equals("thelsamar", it.ns.Flights.Last().points[2].place.id)
        assert.falsy(it.ns.Flights.Silent())
        it.dui.testMode = false
        it.flight.Update()
        it.fake.fire("TestModeChanged", false)
        it.run(1)
        it.session:flush()
        assert.is_nil(it.ours())
        it.whole()
        assert.same({}, it.seen)
    end)

    it("follows DaylightUI's test box and unlock mode", function()
        local it = boot(looks("standard", { size = 1.2 }))
        it.dui.TestPartShown = function()
            return it.ticked
        end
        it.dui.testMode = true
        it.ticked = true
        it.flight.Update()
        it.testPart("flight", true)
        assert.truthy(it.ours())
        it.holder:SetScale(1.5)
        it.fake.fire("FramePlaced", "qol.flight")
        assert.near(1.8, it.ours().frame:GetScale(), 0.001)
        it.ticked = false
        it.testPart("flight", false)
        it.run(1)
        it.session:flush()
        assert.is_nil(it.ours())
        it.dui.testMode = false
        it.fake.unlocked = true
        it.flight.Update()
        it.fake.fire("UnlockChanged", true)
        assert.truthy(it.ours())
        it.fake.unlocked = false
        it.holder:Hide() -- by the Update DaylightUI keeps, which no hook sees
        it.fake.fire("UnlockChanged", false)
        it.run(1)
        it.session:flush()
        assert.is_nil(it.ours())
        assert.equals(1, it.holder:GetAlpha())
        assert.same({}, it.seen)
    end)

    it("keeps a long name out of the time, also beside the button", function()
        for _, look in ipairs({ "standard", "large", "small" }) do
            local it = boot(looks(look))
            it.takeOff(byStop({ name = string.rep("Long ", 14) }))
            it.tick = function()
                it.f.time:SetText("Almost there")
            end
            it.run(1)
            local w = it.ours()
            local size = it.ns.FlightWindow.SIZES[look]
            local _, _, _, inset = w.time:GetPoint(1)
            local time = math.min(size.w / 2, w.time:GetUnboundedStringWidth())
            assert.truthy(w.leave:IsShown())
            assert.truthy(size.pad + w.name:GetWidth() + 8 <= size.w + inset - time, look)
        end
    end)

    it("lands early with its own button, until the game refuses", function()
        local it = boot(looks())
        it.takeOff(byStop())
        it.run(1)
        local w = it.ours()
        local button = w.leave
        assert.equals(18, button:GetWidth())
        local _, _, _, x = w.time:GetPoint(1)
        assert.equals(-35, x)
        it.session:script(button, "OnClick", "LeftButton")
        assert.equals(1, it.asked)
        it.session:fire("ADDON_ACTION_FORBIDDEN", "Lustre", "TaxiRequestEarlyLanding()")
        it.run(0.3)
        assert.falsy(button:IsShown())
        assert.truthy(w.hint:IsShown())
        _, _, _, x = w.time:GetPoint(1)
        assert.equals(-13, x)
        it.session:flush()
        assert.is_nil(next(it.world.events.ADDON_ACTION_FORBIDDEN or {}))
    end)

    it("steps back while a banner plays, and says when it names the zones", function()
        local it = boot(looks("standard", { opacity = 0.8 }))
        it.takeOff(byStop())
        it.run(1)
        assert.truthy(it.ns.Flights.Silent())
        it.ns.Flights.Dim(true)
        it.run(1)
        assert.near(0.16, it.ours().frame:GetAlpha(), 0.001)
        it.ns.Flights.Dim(false)
        it.run(1)
        assert.near(0.8, it.ours().frame:GetAlpha(), 0.001)
        it.ns.Set("flights.over", false)
        assert.falsy(it.ns.Flights.Silent())
    end)

    it("plays an example without touching DaylightUI", function()
        local it = boot()
        local example = it.ns.Flights.Example(it.env.CreateFrame("Frame"))
        example.Play("long", 20)
        for _ = 1, 500 do
            it.world.now = it.world.now + 0.1
            it.session:script(example.frame, "OnUpdate", 0.1)
        end
        assert.equals("Theramore", example.window.name:GetText())
        example.Stop()
        assert.falsy(example.frame:IsShown())
        assert.equals(0, it.hooks())
        assert.is_nil(it.ours())
        assert.same({}, it.seen)
    end)

    it("lays each picture soft over the one before it, and lifts the creature with its wings", function()
        local it = boot(looks())
        it.hops = HOPS
        it.takeOff(byStop())
        it.run(1)
        local w = it.ours()
        for _, slot in ipairs(w.strip.slots) do
            assert.equals(slot.number == 1 and 0 or 1, slot.land:GetNumMaskTextures())
            assert.equals(slot.number == 1 and 0 or 1, slot.art:GetNumMaskTextures())
        end
        local low, high = math.huge, -math.huge
        for _ = 1, 50 do
            it.run(FRAME)
            local _, _, _, _, y = w.flyer.body:GetPoint(1)
            low, high = math.min(low, y), math.max(high, y)
        end
        assert.near(2, high - low, 0.1)
    end)

    it("makes nothing anew from frame to frame", function()
        local it = boot(looks())
        it.takeOff(byStop())
        it.run(30)
        local w = it.ours()
        local step = w.frame:GetScript("OnUpdate")
        collectgarbage("collect")
        collectgarbage("stop")
        local before = collectgarbage("count")
        for _ = 1, 4 do -- less than the tenth of a second that reads the words
            step(w.frame, 0.001)
        end
        local made = collectgarbage("count") - before
        collectgarbage("restart")
        assert.truthy(made < 8, made)
    end)
end)
