-- The weather, the festive decorations, a realistic bar texture with a 3D look and a circle of the pack at the same time,
-- with the real files of Lustre and Lustre Circles: they come up beside each other without an error, and once each is off
-- again nothing of theirs is left: no event, listener, hook, timer, animation or visible frame.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Portraits = dofile("tests/stubs/portraits.lua")
local installBars = dofile("tests/stubs/bars.lua")
local installMedia = dofile("tests/stubs/media.lua")
local PACK = "addons/LustreCircles/"
local WALNUT = "lsm:Lustre Walnut (Tube)"

-- The pack's files, as its .toc lists them.
local function packFiles(env)
    local ns = {}
    for line in io.lines(PACK .. "LustreCircles.toc") do
        line = string.gsub(line, "%s+$", "")
        if string.find(line, "^[^#].*%.lua$") then
            local chunk = assert(loadfile(PACK .. string.gsub(line, "\\", "/")))
            setfenv(chunk, env)
            chunk("LustreCircles", ns)
        end
    end
    return ns
end

local function boot()
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$" } })
    local env, world = session.env, session.world
    local t = { session = session, env = env, world = world, seen = {}, listening = {} }
    env.geterrorhandler = function()
        return function(message)
            t.seen[#t.seen + 1] = tostring(message)
        end
    end
    env.UnitGUID = function()
        return "Player-1-000A"
    end
    env.Enum.WeatherType = { Clear = 0, Rain = 1, Snow = 2, Sandstorm = 3, Miscellaneous = 4 }
    env.C_Weather = {
        GetCurrentWeather = function()
            return { type = 2, intensity = 0.8 }
        end,
    }
    env.IsIndoors = function()
        return false
    end
    env.C_DateAndTime = {
        GetCurrentCalendarTime = function() -- in Winter Veil by Lustre's own dates
            return { year = 2026, month = 12, monthDay = 24, hour = 12, minute = 0, weekday = 5 }
        end,
    }
    env.IsInInstance = function()
        return false, "none"
    end
    env.C_Calendar = {
        OpenCalendar = function() end,
        SetAbsMonth = function() end,
        GetMonthInfo = function()
            return { year = 2026, month = 12, numDays = 31 }
        end,
        GetNumDayEvents = function()
            return 0
        end,
        GetDayEvent = function() end,
    }
    local dui = Daylight.install(session, {})
    t.dui, t.places = dui, Portraits.install(session, dui)
    t.bars = installBars(session, dui)
    t.media = installMedia(session, dui, t.bars)
    -- Who listens to DaylightUI's events.
    local API = dui.API
    local on, off = API.On, API.Off
    API.On = function(event, ...)
        local handle = on(event, ...)
        t.listening[handle] = event
        return handle
    end
    API.Off = function(handle)
        t.listening[handle] = nil
        return off(handle)
    end
    local toc = {}
    for line in io.lines(PACK .. "LustreCircles.toc") do
        local key, value = string.match(line, "^## ([^:]+): (.-)%s*$")
        if key then
            toc[key] = value
        end
    end
    toc.onLoad = function()
        return packFiles(env)
    end
    world.installed.LustreCircles = toc
    local metadata = env.C_AddOns.GetAddOnMetadata
    env.C_AddOns.GetAddOnMetadata = function(name, field) -- the real one answers before the AddOn is loaded too
        return name == "LustreCircles" and toc[field] or metadata(name, field)
    end
    t.ns = session:load("Lustre")
    dui.fake.login()
    session:flush()

    t.player = t.places.frame("unit", "player")
    t.player:SetSize(220, 60)
    t.player:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
    t.cast = env.CreateFrame("Frame", nil, env.UIParent)
    t.cast:SetSize(200, 24)
    t.cast:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 300)
    t.health = t.bars.new("uf.player.health")

    function t.styled()
        dui.fake.fire("FrameStyled", "unit", t.player, "player")
        dui.fake.fire("FrameStyled", "castbar", t.cast, "player")
        session:flush()
    end
    function t.set(key, value)
        dui.fake.playerSets("Lustre", key, value)
        session:flush()
    end
    function t.pass(seconds) -- the tickers' time and the one-time timers' together
        for _ = 1, seconds * 20 do
            world.now = world.now + 0.05
            t.places.advance(0.05)
            for _, ticker in ipairs(world.tickers or {}) do
                if not ticker.cancelled then
                    ticker.fn(ticker)
                end
            end
        end
        session:flush()
    end
    t.styled()
    return t
end

-- Everything that is running or to be seen, as sorted lines.
local function alive(t)
    local out = {}
    local function add(what, count)
        if count > 0 then
            out[#out + 1] = what .. " " .. count
        end
    end
    for event, frames in pairs(t.world.events) do
        local count = 0
        for _ in pairs(frames) do
            count = count + 1
        end
        add("event " .. event, count)
    end
    local heard = {}
    for _, event in pairs(t.listening) do
        heard[event] = (heard[event] or 0) + 1
    end
    for event, count in pairs(heard) do
        add("listener " .. event, count)
    end
    local function count(list, live)
        local n = 0
        for _, one in ipairs(list) do
            n = n + (live(one) and 1 or 0)
        end
        return n
    end
    local function notDead(one)
        return not one.dead
    end
    add("hook", count(t.dui.fake.hooks, notDead))
    add("painter", count(t.places.painters, notDead))
    add(
        "ticker",
        count(t.world.tickers or {}, function(one)
            return not one.cancelled
        end)
    )
    add(
        "timer",
        count(t.places.clocks, function(one)
            return one.fn ~= nil
        end)
    )
    add(
        "animation",
        count(t.places.groups, function(one)
            return one._playing
        end)
    )
    -- A frame without a place is nothing on the screen: one that only hears events, or DaylightUI's empty holder.
    add(
        "visible frame",
        count(t.world.frames, function(one)
            return one:IsVisible() and one:GetNumPoints() > 0
        end)
    )
    add("light on the bar", t.bars.light(t.health) and 1 or 0)
    table.sort(out)
    return table.concat(out, "\n")
end

local function seen(lines) -- how many frames are to be seen
    return tonumber(string.match(lines, "visible frame (%d+)"))
end

local function spots(feature)
    local count = 0
    if feature.art then
        feature.art:Each(function()
            count = count + 1
        end)
    end
    return count
end

local ON = {
    { "weather.on", true, false },
    { "festive.mode", "real", "never" },
    { "circles.Mage.design", "glacier", "none" },
}

local function texture(t, value)
    t.media.sets("general", "barTexture", value)
    t.session:flush()
end

local function all(t, on, order)
    for i = 1, #ON do
        local one = ON[order == "back" and #ON + 1 - i or i]
        t.set(one[1], on and one[2] or one[3])
    end
    texture(t, on and WALNUT or "daylight")
    t.styled()
end

describe("Weather, festive decorations, a new bar texture and the pack together", function()
    it("are not there until the player picks them", function()
        local t = boot()
        assert.equals(0, spots(t.ns.Weather))
        assert.equals(0, spots(t.ns.Festive))
        assert.equals("ready", t.ns.Packs.State("circles"))
        assert.is_nil(t.world.loaded.LustreCircles)
        assert.is_nil(t.bars.light(t.health))
        assert.same({}, t.seen)
    end)

    it("all show at once, without an error", function()
        local t = boot()
        all(t, true)
        t.pass(10)
        assert.is_true(spots(t.ns.Weather) >= 3) -- the frame, its portrait and the cast bar
        assert.equals(spots(t.ns.Weather), spots(t.ns.Festive))
        assert.equals("winterveil", t.ns.Festive.Now())
        assert.equals("loaded", t.ns.Packs.State("circles"))
        local ring = t.ns.Circles.rings[t.player]
        assert.equals("glacier", ring.set.design.id)
        assert.is_true(ring.root:IsVisible())
        assert.equals(t.ns.Finishes.File("tube"), t.bars.light(t.health):GetTexture())
        assert.truthy(string.find(t.dui.Style.SharedBar(), "bars[\\/]walnut"))
        assert.truthy(string.find(alive(t), "event WEATHER_CHANGED 1", 1, true))
        assert.same({}, t.seen)
    end)

    it("leave nothing behind once they are off, in either order, also the second time", function()
        local t = boot()
        local before = alive(t)
        for _, order in ipairs({ "there", "back", "there" }) do
            all(t, true, order)
            t.pass(10)
            local now = alive(t)
            for _, what in ipairs({ "animation", "event WEATHER_CHANGED", "listener FrameMade", "timer", "painter" }) do
                assert.truthy(string.find("\n" .. now, "\n" .. what .. " ", 1, true), what)
            end
            assert.is_true(seen(now) > seen(before))
            all(t, false, order)
            assert.equals(before, alive(t))
            t.pass(120)
            assert.equals(before, alive(t))
            assert.equals(0, spots(t.ns.Weather))
            assert.equals(0, spots(t.ns.Festive))
        end
        assert.same({}, t.seen)
    end)

    it("go one by one without touching the others", function()
        local t = boot()
        all(t, true)
        t.pass(10)
        local both = spots(t.ns.Festive)
        t.set("weather.on", false)
        assert.equals(0, spots(t.ns.Weather))
        assert.equals(both, spots(t.ns.Festive))
        t.set("festive.mode", "never")
        assert.equals(0, spots(t.ns.Festive))
        assert.is_true(t.ns.Circles.rings[t.player].root:IsVisible())
        t.set("circles.Mage.design", "none")
        assert.is_false(t.ns.Circles.rings[t.player].root:IsVisible())
        assert.truthy(t.bars.light(t.health))
        texture(t, "daylight")
        assert.is_nil(t.bars.light(t.health))
        assert.same({}, t.seen)
    end)

    it("leave nothing behind when they are switched off in a fight", function()
        local t = boot()
        local before = alive(t)
        all(t, true)
        t.pass(10)
        t.session:setCombat(true)
        all(t, false)
        t.session:setCombat(false)
        t.session:flush()
        t.styled()
        assert.equals(before, alive(t))
        assert.same({}, t.seen)
    end)
end)
