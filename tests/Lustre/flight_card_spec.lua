-- The postcard on landing (Flights/Arrival.lua, Card.lua) and that only one thing greets: that nothing of ours is there
-- until a style is picked, when the card comes and when not, where it opens from, the short one from the second landing
-- of the day, what the zone banner does before and after it, and that DaylightUI's places are always given back.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Postcards = dofile("tests/stubs/postcards.lua")

local FRAME = 0.02

-- Where a frame is on the screen, in the units of UIParent, by its points and scales: the stubs know it only for one
-- that hangs on UIParent with no scale.
local PART = { LEFT = 0, RIGHT = 1, TOP = 1, BOTTOM = 0 }
local function parts(point)
    local x, y = 0.5, 0.5
    for word, at in pairs(PART) do
        if string.find(point, word, 1, true) then
            if word == "LEFT" or word == "RIGHT" then
                x = at
            else
                y = at
            end
        end
    end
    return x, y
end
local function rect(frame)
    if frame._name == "UIParent" then
        return 0, 0, 1920, 1080
    end
    local scale = frame:GetEffectiveScale()
    local w, h = frame:GetWidth() * scale, frame:GetHeight() * scale
    local point, to, relative, x, y = frame:GetPoint(1)
    if not point then
        return nil
    end
    local l, b, wide, high = rect(to or frame:GetParent())
    local px, py = parts(point)
    local rx, ry = parts(relative or point)
    return l + wide * rx + x * scale - w * px, b + high * ry + y * scale - h * py, w, h
end
local function measured(frame)
    function frame:GetCenter()
        local l, b, w, h = rect(self)
        local scale = self:GetEffectiveScale()
        return (l + w / 2) / scale, (b + h / 2) / scale
    end
    function frame:GetTop()
        local _, b, _, h = rect(self)
        return (b + h) / self:GetEffectiveScale()
    end
    return frame
end

-- DaylightUI's Quality of Life: the flight, its welcome, and the banners that share the top of the screen with it.
local function qualityOfLife(it)
    local env, world, qol = it.env, it.world, {}
    local function named(name, parent, keys)
        local f = env.CreateFrame("Frame", name, parent)
        env[name] = f
        f:SetSize(380, 80)
        for _, key in ipairs(keys or {}) do
            f[key] = f:CreateFontString()
            f[key]:SetFont("Fonts\\Theirs.ttf", 20, "")
        end
        return f
    end
    it.timer = named("DaylightUIFlightTimer", env.UIParent)
    it.timer:SetPoint("TOP", env.UIParent, "TOP", 0, -86)
    it.timer:Hide()
    local box = named("TheirBox", it.timer, { "label", "name", "from", "time" })
    it.timer.f, box.stops = box, {}
    box.bar = env.CreateFrame("StatusBar", nil, box)
    box.bar:SetMinMaxValues(0, 1)
    box.bar:SetValue(0)
    it.zoneHolder = named("DaylightUIZoneTitleHolder", env.UIParent)
    it.zoneTitle = named("DaylightUIZoneTitle", it.zoneHolder, { "name", "sub", "pvp" })
    it.zoneTitle:Hide()
    it.holder = named("DaylightUIFlightWelcomeHolder", env.UIParent)
    it.holder:SetPoint("TOP", env.UIParent, "TOP", 0, -210)
    it.welcome = named("DaylightUIFlightWelcome", it.holder, { "label", "name" })
    it.welcome:Hide()

    local flight, held, ends
    local Flight, Zone = { WELCOME_HOLD = 2.6 }, { HOLD = 2.5, SUB_HOLD = 1.5 }
    qol.Flight, qol.ZoneTitle = Flight, Zone
    qol.LevelUp = {
        Showing = function()
            return it.levelUp == true
        end,
    }
    it.played = {}
    function Zone.PvP()
        return "Alliance Territory", { 0.55, 0.85, 0.55 }, false
    end
    function Zone.Play(zone, sub)
        it.played[#it.played + 1] = zone
        it.zoneTitle.name:SetText(zone)
        it.zoneTitle.sub:SetText(sub or "")
        it.zoneTitle.pvp:SetText("")
        it.zoneTitle:Show()
    end
    function Zone.Sub(sub)
        it.zoneTitle.name:SetText("")
        it.zoneTitle.sub:SetText(sub)
        it.zoneTitle:Show()
    end
    function Zone.Showing()
        return it.zoneTitle:IsShown() and not it.sample
    end
    function Zone.Stop()
        it.zoneTitle:Hide()
    end
    it.welcome:SetScript("OnHide", function()
        local one = held
        held = nil
        if one then
            one()
        end
    end)
    function Flight.Update()
        if not flight then
            it.timer:Hide()
            return
        end
        box.label:SetText("Flying to")
        box.name:SetText(flight.name)
        box.from:SetText(flight.from)
        box.time:SetText("1:00")
        box.bar:SetValue(math.min(1, (world.now - flight.start) / flight.total))
        it.timer:Show()
    end
    function Flight.OnTake() end
    function Flight.Hops()
        return it.hops
    end
    function Flight.LandEarly() end
    function Flight.LeaveTip() end
    function Flight.Welcoming()
        return it.welcome:IsShown()
    end
    function Flight.Welcome(name)
        if it.noWelcome or it.levelUp or name == "" then
            return
        end
        Zone.Stop()
        it.welcome.name:SetText(string.match(name, "^([^,]+)"))
        it.welcome:Show()
        ends = world.now + 3.4
    end
    function Flight.StopWelcome()
        ends = world.now + 0.12
    end
    function Flight.PreviewWelcome()
        Flight.Welcome("Stormwind")
    end

    function it.takeOff(o)
        o = o or {}
        Flight.OnTake(1)
        flight = {
            key = o.key or "6>32",
            name = o.name or "Theramore, Dustwallow Marsh",
            from = "Ironforge, Dun Morogh",
            stops = { 0.5 },
            names = { "Ratchet, The Barrens" },
            total = 100,
            start = world.now,
        }
        it.taxi = true
        it.char.flight = { wall = env.time() }
        for key, value in pairs(flight) do
            it.char.flight[key] = value
        end
        Flight.Update()
    end
    function it.early()
        it.char.flight.early = true
        flight.early = true
        Flight.Update()
    end
    -- After a /reload in the air, or a login, which counts as an early landing.
    function it.resume(login)
        flight = it.char.flight
        flight.start, flight.early = world.now - 10, login or nil
        flight.wall = env.time() - 10
        Flight.Update()
    end
    function it.land()
        local was = flight
        flight, it.char.flight, it.taxi = nil, nil, false
        Flight.Update()
        if not was.early then
            Flight.Welcome(was.name)
        end
    end
    -- A zone change as DaylightUI handles it: it waits for the welcome.
    function it.enter(fn)
        if Flight.Welcoming() then
            held = fn
        else
            fn()
        end
    end
    function it.tick()
        Flight.Update()
        if ends and world.now >= ends then
            ends = nil
            it.welcome:Hide()
        end
    end
    return qol
end

-- Lustre Postcards is installed, unless more.pack is false.
local function boot(arrival, more, change)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, frames = {}, char = {} }
    it.zone, it.sub, it.day = "Dustwallow Marsh", "Theramore Isle", "2027-01-01"
    it.hops = { { 6, 80, "Ratchet, The Barrens" }, { 80, 32, "Theramore, Dustwallow Marsh" } }
    world.now = 1000
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    env.date = function()
        return it.day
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
        return "Alliance"
    end
    env.GetZoneText = function()
        return it.zone
    end
    env.GetSubZoneText = function()
        return it.sub
    end
    env.C_Map = env.C_Map or {}
    env.C_Map.GetBestMapForUnit = function()
        return it.map
    end
    env.C_Map.GetMapInfo = function()
        return { parentMapID = 0 }
    end
    local saved = { banners = { arrival = arrival }, flights = { look = "standard" } }
    for key, value in pairs(more or {}) do
        if key == "pack" then
            it.bare = not value
        elseif key == "zoneStyle" then
            saved.banners.zone = { style = value }
        else
            saved.flights[key] = value
        end
    end
    local dui = Daylight.install(session, { saved = { Lustre = saved } })
    it.dui, it.fake = dui, dui.fake
    if not it.bare then
        Postcards.install(session)
    end
    dui.DB = {
        Character = function()
            return it.char
        end,
    }
    dui.fake.addScope("QoL", { flightTimer = true, flightWelcome = true, zoneTitle = true })
    it.qol = qualityOfLife(it)
    dui:GetModule("QoL").ns = it.qol
    if change then
        change(it)
    end
    -- Timers that come due as the time goes on, in the order of the game.
    local timers = {}
    env.C_Timer.After = function(seconds, fn)
        timers[#timers + 1] = { at = world.now + seconds, fn = fn }
    end
    local function due()
        local now = timers
        timers = {}
        for _, one in ipairs(now) do
            if one.at <= world.now + 1e-6 then
                local ok, message = xpcall(one.fn, debug.traceback)
                if not ok then
                    env.geterrorhandler()(message)
                end
            else
                timers[#timers + 1] = one
            end
        end
    end
    local create = env.CreateFrame
    env.CreateFrame = function(...)
        local frame = measured(create(...))
        it.frames[#it.frames + 1] = frame
        return frame
    end
    it.ns = session:load("Lustre")
    dui.fake.login()
    due()

    -- Our card: the one Arrival made.
    local New = it.ns.FlightCard.New
    it.ns.FlightCard.New = function(...)
        it.card = New(...)
        local Play = it.card.Play
        it.card.Play = function(o)
            it.last, it.cards = o, (it.cards or 0) + 1
            return Play(o)
        end
        return it.card
    end
    function it.hooks(on)
        local n = 0
        for _, handle in ipairs(dui.fake.hooks) do
            n = n + (not handle.dead and handle.tbl == on and 1 or 0)
        end
        return n
    end
    function it.run(seconds)
        for _ = 1, math.floor(seconds / FRAME + 0.5) do
            world.now = world.now + FRAME
            due()
            it.tick()
            local w = it.ns.Flights.Window()
            if w and w.frame:IsVisible() then
                session:script(w.frame, "OnUpdate", FRAME)
            end
            if it.card and it.card.frame:IsVisible() then
                session:script(it.card.frame, "OnUpdate", FRAME)
            end
        end
    end
    function it.fly(o)
        it.takeOff(o)
        it.run(99.5)
        it.land()
    end
    return it
end

local function clean(it)
    assert.equals(1, it.holder:GetAlpha())
    assert.equals(1, it.zoneHolder:GetAlpha())
    assert.is_nil(it.ns.Banners.Quieted("zone"))
    assert.same({}, it.seen)
end

describe("the postcard", function()
    it("is not there while the style is DaylightUI's own", function()
        local it = boot({ style = "daylight" }, { look = "daylight" })
        local before = #it.frames
        it.takeOff()
        it.run(1)
        it.land()
        it.run(1)
        assert.equals(0, it.hooks(it.qol.Flight))
        assert.equals(before, #it.frames)
        assert.equals(1, it.holder:GetAlpha())
        assert.is_nil(it.env.LustreFlightDB)
        assert.equals("off", (it.ns.Arrival.Status()))
        it.run(5)
        clean(it)
    end)

    for _, style in ipairs({ "postcard", "runes" }) do
        it("opens from the window: " .. style, function()
            local it = boot({ style = style })
            it.fly()
            assert.equals(0, it.holder:GetAlpha()) -- in the same call: theirs is never seen
            it.run(0.02)
            assert.equals("wait", it.card.Showing())
            it.run(0.14)
            assert.equals("come", it.card.Showing())
            local w = it.ns.Flights.Window()
            assert.falsy(w.strip.view:IsShown()) -- the card draws the picture now
            assert.truthy(w.flyer.body:IsVisible())
            -- Still nearly the window's box, and the picture not stretched.
            assert.near(340, it.card.view:GetWidth(), 15)
            assert.near(490, it.card.art:GetWidth(), 15)
            assert.near(2, it.card.art:GetWidth() / it.card.art:GetHeight(), 0.001)
            it.run(0.6)
            assert.is_nil(it.ns.Flights.Window())
            assert.equals(1, it.timer:GetAlpha())
            it.run(0.4)
            local form = style == "postcard" and { 360, 180, 360 } or { 220, 220, 440 }
            assert.near(form[1], it.card.view:GetWidth(), 0.01)
            assert.near(form[2], it.card.view:GetHeight(), 0.01)
            assert.near(form[3], it.card.art:GetWidth(), 0.01)
            assert.equals("rest", it.card.Showing())
            assert.equals("Theramore", it.card.name:GetText())
            assert.equals(1, it.card.words:GetAlpha())
            assert.matches("theramore", it.card.art:GetTexture())
            assert.matches("^Dustwallow Marsh  ·  |cff%x+Alliance Territory|r$", it.card.below:GetText())
            assert.equals(style == "runes", it.card.spin:IsPlaying())
            it.run(1.6)
            assert.truthy(it.card.Showing())
            it.run(0.75)
            assert.is_nil(it.card.Showing())
            assert.falsy(it.card.frame:IsShown())
            it.run(3)
            assert.equals(1, it.cards)
            assert.is_nil(it.ns.Flights.Last())
            clean(it)
        end)
    end

    it("opens where the window is, whatever the player moved and scaled", function()
        local it = boot({ style = "postcard", size = 1.2 })
        it.timer:ClearAllPoints()
        it.timer:SetPoint("TOP", it.env.UIParent, "TOP", 200, -400)
        it.holder:SetScale(1.5)
        it.takeOff()
        it.run(99.5)
        local w = it.ns.Flights.Window()
        local x, y = w.frame:GetCenter()
        local wide = w.frame:GetWidth() * w.frame:GetEffectiveScale()
        it.land()
        it.run(0.13)
        assert.equals("come", it.card.Showing())
        local part = it.card.frame:GetEffectiveScale()
        assert.near(1.8, part / it.env.UIParent:GetEffectiveScale(), 0.001)
        local cx, cy = it.card.view:GetCenter()
        assert.near(x, cx * part, 12)
        assert.near(y, cy * part, 12)
        assert.near(wide, it.card.view:GetWidth() * part, 12)
        it.run(6)
        clean(it)
    end)

    it("grows from small without the flight window, and knows the place all the same", function()
        local it = boot({ style = "postcard" }, { look = "daylight" })
        it.fly()
        it.run(0.05)
        assert.equals("come", it.card.Showing())
        assert.near(0.9, it.card.body:GetScale(), 0.03)
        it.run(1)
        assert.equals(1, it.card.body:GetScale())
        assert.matches("theramore", it.card.art:GetTexture())
        it.run(6)
        assert.is_nil(it.env.LustreFlightDB.key)
        clean(it)
    end)

    it("says the subzone when it is another name than the point's, and nothing twice", function()
        for _, case in ipairs({
            { "Dustwallow Marsh", "Sentry Point", "^Sentry Point  ·" },
            { "Dustwallow Marsh", "Theramore Isle", "^Dustwallow Marsh  ·" },
            { "Theramore", "", "^|cff" },
        }) do
            local it = boot({ style = "postcard" })
            it.zone, it.sub = case[1], case[2]
            it.fly()
            it.run(1)
            assert.matches(case[3], it.card.below:GetText())
        end
    end)

    it("takes secret and missing names", function()
        local it = boot({ style = "postcard" })
        it.zone, it.sub = Harness.secret("zone"), nil
        it.fly()
        it.run(1.5)
        assert.matches("^|cff%x+Alliance Territory|r$", it.card.below:GetText())
        it.run(6)
        clean(it)
    end)

    it("is large on the first landing at a place each day, then short", function()
        local it = boot({ style = "postcard" })
        local function form()
            it.fly()
            it.run(7)
            clean(it)
            return it.last.form
        end
        assert.equals("postcard", form())
        assert.equals("short", form())
        it.hops = { { 6, 2, "Stormwind, Elwynn" } }
        it.takeOff({ key = "6>2", name = "Stormwind, Elwynn" })
        it.hops = nil
        it.run(99)
        it.land()
        it.run(7)
        assert.equals("postcard", it.last.form)
        it.hops = { { 6, 80, "Ratchet, The Barrens" }, { 80, 32, "Theramore, Dustwallow Marsh" } }
        assert.equals("short", form())
        it.day = "2027-01-02"
        assert.equals("postcard", form())
        it.ns.Set("banners.arrival.full", "always")
        assert.equals("postcard", form())
        it.ns.Set("banners.arrival.full", "never")
        it.day = "2027-01-03"
        assert.equals("short", form())
        assert.same({ theramore = true }, it.env.LustreFlightDB.landed.at)
    end)

    it("is the window itself when it is short, and gone after 1.8 seconds", function()
        local it = boot({ style = "runes", full = "never" }, { look = "large" })
        it.fly()
        it.run(0.6)
        assert.equals("short", it.last.form)
        assert.equals(420, it.card.view:GetWidth())
        assert.equals(160, it.card.view:GetHeight())
        assert.equals(600, it.card.art:GetWidth())
        assert.equals("Theramore", it.card.name:GetText())
        assert.falsy(it.card.below:IsShown())
        it.run(1.3)
        assert.is_nil(it.card.Showing())
        assert.equals(0, it.holder:GetAlpha()) -- theirs goes on unseen
        it.run(3)
        clean(it)
    end)

    it("comes with /dui landing too, on the ground, and does not count that", function()
        for _, look in ipairs({ "daylight", "standard" }) do
            local it = boot({ style = "runes" }, { look = look })
            assert.equals(true, it.ns.Arrival.Preview())
            it.run(1)
            assert.equals("runes", it.last.form)
            assert.equals("Stormwind", it.card.name:GetText())
            assert.equals("stormwind", it.last.place.id)
            it.run(5)
            assert.is_nil(it.env.LustreFlightDB)
            clean(it)
        end
    end)

    it("takes /dui landing in the air for what it is", function()
        local it = boot({ style = "postcard" })
        it.takeOff()
        it.run(5)
        assert.equals(false, it.ns.Arrival.Preview())
        it.qol.Flight.PreviewWelcome()
        it.run(1)
        assert.equals("stormwind", it.last.place.id)
        assert.is_nil(it.env.LustreFlightDB.landed)
        it.run(5)
        assert.equals(true, it.ns.Banners.Quieted("zone")) -- still on the way
        assert.equals(1, it.holder:GetAlpha())
    end)

    it("does not come when DaylightUI does not welcome, or for another place", function()
        for name, prepare in pairs({
            switched = function(it)
                it.noWelcome = true
            end,
            level = function(it)
                it.levelUp = true
            end,
            elsewhere = function(it)
                it.map = 9999
            end,
            odd = function(it)
                it.char.flight.stops = { 0.7, 0.2 }
            end,
        }) do
            local it = boot({ style = "postcard" }, { look = "daylight" })
            it.takeOff()
            it.run(1)
            prepare(it)
            it.run(1)
            it.qol.Flight.Update()
            it.land()
            it.run(1)
            assert.is_nil(it.card, name)
            it.levelUp = false
            it.run(6)
            clean(it)
        end
    end)

    it("leaves at once for a level-up and for a fight", function()
        for _, why in ipairs({ "level", "fight", "early" }) do
            local it = boot({ style = "postcard" })
            it.fly()
            it.run(why == "early" and 0.04 or 1.2)
            if why == "fight" then
                it.session:fire("PLAYER_REGEN_DISABLED")
            else
                it.qol.Flight.StopWelcome()
            end
            it.run(0.22)
            assert.is_nil(it.card.Showing(), why)
            it.run(1)
            assert.is_nil(it.ns.Flights.Window(), why)
            it.run(5)
            clean(it)
        end
    end)

    it("is there at once and goes at once when nothing may move", function()
        local it = boot({ style = "postcard" }, nil, function(it)
            it.fake.motion = false
        end)
        it.fly()
        it.run(0.06)
        assert.equals("rest", it.card.Showing())
        assert.equals(360, it.card.view:GetWidth())
        assert.equals(1, it.card.words:GetAlpha())
        it.run(3.5)
        assert.is_nil(it.card.Showing())
        it.run(2)
        clean(it)
    end)

    it("stays readable at the slowest speed and is over in time", function()
        for _, speed in ipairs({ 0.5, 2 }) do
            for _, full in ipairs({ "always", "never" }) do
                local it = boot({ style = "postcard", speed = speed, full = full })
                it.fly()
                local rest = 0
                for _ = 1, 170 do
                    it.run(FRAME)
                    rest = rest + (it.card.words:GetAlpha() == 1 and it.card.Showing() == "rest" and FRAME or 0)
                end
                assert.is_true(rest >= 0.1, speed .. full .. rest)
                it.run(0.06)
                assert.is_nil(it.card.Showing())
            end
        end
    end)

    it("gives all back after an error in it, and says so once", function()
        for _, where in ipairs({ "Play", "step" }) do
            local it = boot({ style = "postcard" })
            it.takeOff()
            it.run(99)
            local Cell = it.ns.Flyer.Cell
            it.ns.Flyer.Cell = function(texture, n)
                if n == it.ns.Flyer.STAMP and where == "Play" then
                    error("broken stamp")
                end
                return Cell(texture, n)
            end
            if where == "step" then
                it.env.GetSubZoneText = nil
            end
            it.land()
            it.run(3)
            assert.equals(1, it.holder:GetAlpha(), where)
            assert.equals(1, #it.seen, where)
            assert.equals("error", (it.ns.Arrival.Status()))
            assert.equals(0, it.hooks(it.qol.ZoneTitle))
            it.run(3)
            assert.is_nil(it.ns.Flights.Window())
            assert.equals(1, it.timer:GetAlpha())
            assert.is_nil(it.ns.Banners.Quieted("zone"))
        end
    end)

    it("goes when the player switches it off in the middle", function()
        local it = boot({ style = "postcard" })
        it.fly()
        it.run(1)
        it.ns.Set("banners.arrival.style", "daylight")
        assert.is_nil(it.card.Showing())
        clean(it)
        assert.is_nil(it.ns.Flights.Greet)
        it.run(5)
        clean(it)
    end)

    it("hooks nothing when a piece of DaylightUI is missing", function()
        for _, name in ipairs({ "Update", "OnTake", "Hops", "Welcome", "Welcoming", "StopWelcome" }) do
            local it = boot({ style = "postcard" }, { look = "daylight" }, function(it)
                it.qol.Flight[name] = nil
            end)
            assert.equals(0, it.hooks(it.qol.Flight), name)
            assert.equals("missing", (it.ns.Arrival.Status()), name)
        end
        local it = boot({ style = "postcard" })
        it.welcome.name = nil
        it.qol.Flight.Welcome = it.qol.Flight.Welcome
        it.takeOff()
        it.run(1)
        it.welcome:Show()
        it.fake.hooks[#it.fake.hooks].fn()
        assert.equals(1, it.holder:GetAlpha())
    end)
end)

describe("only one greeting", function()
    for _, style in ipairs({ "daylight", "scroll" }) do
        it("keeps the zone banner unseen in the air while the small line is on: " .. style, function()
            local it = boot({ style = "postcard" }, { zoneStyle = style })
            it.takeOff()
            it.run(20)
            assert.equals(true, it.ns.Flights.Silent())
            it.qol.ZoneTitle.Play("The Barrens", "Ratchet")
            assert.equals(0, it.zoneHolder:GetAlpha())
            it.run(1)
            assert.near(1, it.ns.Flights.Window().frame:GetAlpha(), 0.01)
            it.zoneTitle:Hide()
            assert.equals(1, it.zoneHolder:GetAlpha())
            it.qol.ZoneTitle.Sub("The Crossroads")
            assert.equals(0, it.zoneHolder:GetAlpha())
            it.zoneTitle:Hide()
            it.run(79)
            it.land()
            it.run(7)
            clean(it)
        end)

        it("plays it without the small line, and the window steps back: " .. style, function()
            local it = boot({ style = "postcard" }, { zoneStyle = style, over = false })
            it.takeOff()
            it.run(20)
            it.qol.ZoneTitle.Play("The Barrens", "Ratchet")
            assert.equals(style == "daylight" and 1 or 0, it.zoneHolder:GetAlpha())
            it.run(1)
            assert.near(0.2, it.ns.Flights.Window().frame:GetAlpha(), 0.01)
            it.zoneTitle:Hide()
            it.run(1)
            assert.near(1, it.ns.Flights.Window().frame:GetAlpha(), 0.01)
            it.levelUp = true
            it.run(1)
            assert.near(0.2, it.ns.Flights.Window().frame:GetAlpha(), 0.01)
        end)

        it("keeps quiet about what stood on the card, and only about that: " .. style, function()
            for _, case in ipairs({
                { "Dustwallow Marsh", nil, true },
                { "The Barrens", nil, false },
                { nil, "Theramore Isle", true },
                { nil, "The Docks", false },
            }) do
                local it = boot({ style = "postcard" }, { zoneStyle = style })
                it.fly()
                it.run(1)
                it.enter(function()
                    if case[1] then
                        it.qol.ZoneTitle.Play(case[1], "")
                    else
                        it.qol.ZoneTitle.Sub(case[2])
                    end
                end)
                it.run(2.46)
                assert.truthy(it.zoneTitle:IsShown())
                assert.equals((case[3] or style ~= "daylight") and 0 or 1, it.zoneHolder:GetAlpha())
                it.zoneTitle:Hide()
                clean(it)
                -- The next one is as always.
                it.qol.ZoneTitle.Play("Dustwallow Marsh", "")
                assert.equals(style == "daylight" and 1 or 0, it.zoneHolder:GetAlpha())
            end
        end)
    end

    it("lets go of the zone banner a second after the card, if none waited", function()
        local it = boot({ style = "postcard" })
        it.fly()
        it.run(3.5)
        assert.truthy(it.ns.Banners.Quieted("zone"))
        it.run(1.1)
        clean(it)
        assert.equals(0, it.hooks(it.qol.ZoneTitle))
    end)

    it("says the zone once after an early landing in a zone it kept quiet about", function()
        for _, case in ipairs({ { "The Barrens", 2 }, { "Dustwallow Marsh", 1 } }) do
            local it = boot({ style = "postcard" })
            it.takeOff()
            it.run(20)
            it.qol.ZoneTitle.Play("The Barrens", "")
            it.run(1)
            it.zoneTitle:Hide()
            it.early()
            assert.is_nil(it.ns.Banners.Quieted("zone"))
            it.run(5)
            it.zone = case[1]
            it.land()
            it.run(0.1)
            assert.equals(case[2], #it.played)
            assert.is_nil(it.card)
            assert.equals(1, it.zoneHolder:GetAlpha())
            it.run(3)
            assert.equals(case[2], #it.played)
            clean(it)
        end
    end)

    it("waits for DaylightUI to take up a flight that was under way, and asks whether it was a login", function()
        for _, login in ipairs({ false, true }) do
            local it = boot({ style = "postcard" }, nil, function(it)
                it.char.flight = {
                    key = "6>32",
                    name = "Theramore",
                    from = "Ironforge",
                    stops = { 0.5 },
                    names = { "Ratchet" },
                    wall = 5990,
                    total = 100,
                }
                it.taxi = true
                it.timer.f.bar:SetValue(1) -- as DaylightUI makes it
            end)
            -- It may be an old one that DaylightUI drops without a word.
            assert.is_nil(it.ns.Flights.Window())
            assert.equals(1, it.timer:GetAlpha())
            it.resume(login)
            local _, shown = it.ns.Flights.Window().State()
            assert.near(0.1, shown, 0.001)
            assert.equals(not login, it.ns.Flights.Silent())
            assert.equals(not login or nil, it.ns.Banners.Quieted("zone"))
            it.run(88)
            it.land()
            it.run(7)
            assert.equals(login and 0 or 1, it.cards or 0)
            clean(it)
        end
    end)

    it("leaves the landing to a new level, and does not play the zone over it", function()
        local it = boot({ style = "postcard" })
        it.takeOff()
        it.run(99)
        it.qol.ZoneTitle.Play("Dustwallow Marsh", "")
        it.zoneTitle:Hide()
        it.levelUp = true
        it.land()
        it.run(1)
        assert.equals(1, #it.played)
        assert.is_nil(it.card)
        it.levelUp = false
        it.run(5)
        clean(it)
    end)

    it("does not wait for ever for the window, and listens for a fight only while it is up", function()
        local it = boot({ style = "postcard" })
        it.takeOff()
        it.run(99.5)
        it.ns.Flights.Window().Ready = function()
            return false
        end
        it.land()
        it.run(0.6)
        assert.equals("wait", it.card.Showing())
        it.run(0.2)
        assert.equals("come", it.card.Showing())
        assert.truthy(next(it.world.events.PLAYER_REGEN_DISABLED or {}))
        it.run(4)
        assert.is_nil(next(it.world.events.PLAYER_REGEN_DISABLED or {}))
        clean(it)
    end)

    it("shows a landscape without the pack, first as the window had it, and never asks the game for it", function()
        local it = boot({ style = "postcard" }, { pack = false })
        it.fly()
        local function up()
            return (select(5, it.card.land:GetPoint(1)))
        end
        local box = it.ns.FlightWindow.SIZES.standard
        it.run(0.16)
        assert.near(45 / 512 * box.pw / 2, up(), 2)
        it.run(1.2)
        assert.equals("rest", it.card.Showing())
        assert.near(0, up(), 0.01)
        assert.falsy(it.card.art:IsShown())
        assert.truthy(it.card.land:IsShown())
        assert.matches("land%-forest", it.card.land:GetTexture())
        for _, call in ipairs(it.world.addonCalls) do
            assert.truthy(call[1] ~= "LoadAddOn", call[2])
        end
        it.run(6)
        clean(it)
    end)

    it("loads the pack when a flight begins, and not before", function()
        local it = boot({ style = "postcard" }, { look = "daylight" })
        assert.equals("ready", it.ns.Packs.State("postcards"))
        it.takeOff()
        it.run(0.1)
        assert.equals("loaded", it.ns.Packs.State("postcards"))
        clean(it)
    end)

    it("leaves the pack alone while both looks are DaylightUI's own", function()
        local it = boot(nil, { look = "daylight" })
        it.takeOff()
        it.run(5)
        it.land()
        it.run(6)
        assert.equals("ready", it.ns.Packs.State("postcards"))
    end)

    it("shows the landscape while the picture is not loaded, and lets the creature fly out", function()
        local it = boot({ style = "postcard" })
        it.fly()
        it.run(0.2)
        it.card.art.IsObjectLoaded = function()
            return false
        end
        it.run(0.02)
        assert.falsy(it.card.art:IsShown())
        assert.truthy(it.card.land:IsShown())
        local body = it.ns.Flights.Window().flyer.body
        local _, _, _, x = body:GetPoint(1)
        it.card.Hide() -- as for a fight
        it.run(0.06)
        local _, _, _, later = body:GetPoint(1)
        assert.truthy(later > x + 5)
    end)

    it("does not step back for the samples of the unlock mode", function()
        local it = boot({ style = "postcard" }, { over = false })
        it.takeOff()
        it.run(5)
        it.sample = true
        it.zoneTitle:Show()
        it.run(1)
        assert.near(1, it.ns.Flights.Window().frame:GetAlpha(), 0.01)
    end)

    it("does not show a card whose time went by while the interface was hidden", function()
        for _, at in ipairs({ 0.02, 0.5, 1.5 }) do
            local it = boot({ style = "postcard" })
            it.fly()
            it.run(at)
            it.env.UIParent:Hide()
            it.run(3.45 - at)
            it.env.UIParent:Show()
            it.run(0.02)
            assert.is_nil(it.card.Showing(), at)
            it.run(3)
            assert.is_nil(it.ns.Flights.Window(), at)
            assert.equals(1, it.timer:GetAlpha())
            clean(it)
        end
    end)

    it("can be previewed after DaylightUI's timer was switched off in the air", function()
        local it = boot({ style = "postcard" })
        local db = it.dui:GetModule("QoL").db
        it.takeOff()
        it.run(5)
        local left = it.char.flight
        db.flightTimer = false
        it.land()
        it.char.flight = left -- DaylightUI forgets the flight, but leaves it saved
        it.run(0.1)
        db.flightTimer = true
        assert.equals(true, it.ns.Arrival.Preview())
    end)

    it("gives the zone banner back when the look changes in the air, and after an error", function()
        for _, why in ipairs({ "look", "over", "error" }) do
            local it = boot({ style = "postcard" })
            it.takeOff()
            it.run(5)
            assert.equals(true, it.ns.Banners.Quieted("zone"))
            if why == "look" then
                it.ns.Set("flights.look", "daylight")
            elseif why == "over" then
                it.ns.Set("flights.over", false)
            else
                it.ns.FlightRoute.Make = function()
                    error("broken route")
                end
                it.qol.Flight.Update()
            end
            assert.is_nil(it.ns.Banners.Quieted("zone"), why)
            assert.equals(1, it.zoneHolder:GetAlpha())
        end
    end)
end)
