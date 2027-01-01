-- The Flights page (Flights/Page.lua): its rows, its example that flies, lands and starts again, the line that says
-- what is in the way, Polestar's timer, the preview and Reset page.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Postcards = dofile("tests/stubs/postcards.lua")
local Pages = dofile("tests/stubs/pages.lua")

local CALLS = { "Update", "OnTake", "Hops", "Welcoming", "LandEarly", "LeaveTip", "Welcome", "StopWelcome" }

-- pack = nil: Lustre Postcards is not installed; else how it differs, {} = as it ships.
local function boot(saved, change, pack)
    local session = Harness.new()
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, previews = 0 }
    world.now = 1000
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    env.C_DateAndTime = env.C_DateAndTime or {}
    env.C_DateAndTime.IsDayTime = function()
        return true
    end
    env.UnitFactionGroup = function()
        return "Alliance"
    end
    env.UnitOnTaxi = function()
        return false
    end
    env.GetZoneText = function()
        return "Elwynn Forest"
    end
    env.GetGameTime = function()
        return 12, 0
    end
    local dui = Daylight.install(session, { saved = { Lustre = saved or {} } })
    it.dui = dui
    if pack then
        Postcards.install(session, pack)
    end
    dui.fake.addScope("QoL", { flightTimer = true, flightWelcome = true, zoneTitle = true })
    local Flight = {}
    for _, name in ipairs(CALLS) do
        Flight[name] = function() end
    end
    function Flight.PreviewWelcome()
        it.previews = it.previews + 1
    end
    it.Flight = Flight
    dui:GetModule("QoL").ns = { Flight = Flight, ZoneTitle = {}, LevelUp = {}, RepBanner = {} }
    local function named(name, parent)
        local f = env.CreateFrame("Frame", name, parent or env.UIParent)
        env[name] = f
        for _, key in ipairs({ "label", "name", "from", "time" }) do
            f[key] = f:CreateFontString()
            f[key]:SetFont("Fonts\\Theirs.ttf", 20, "")
        end
        return f
    end
    local timer = named("DaylightUIFlightTimer")
    timer.f = named("TheirBox", timer)
    timer.f.stops, timer.f.bar = {}, env.CreateFrame("StatusBar", nil, timer.f)
    named("DaylightUIFlightWelcome", named("DaylightUIFlightWelcomeHolder"))
    if change then
        change(it)
    end
    local ns = session:load("Lustre")
    it.ns = ns
    dui.fake.login()
    session:flush()
    local newWindow, newCard, play = ns.FlightWindow.New, ns.FlightCard.New, ns.Arrival.Play
    ns.FlightWindow.New = function(...)
        it.window = newWindow(...)
        return it.window
    end
    ns.FlightCard.New = function(...)
        it.card = newCard(...)
        return it.card
    end
    ns.Arrival.Play = function(card, o, ...)
        it.landings, it.form = (it.landings or 0) + 1, o.form
        return play(card, o, ...)
    end
    local frames, create = {}, env.CreateFrame -- of the page
    env.CreateFrame = function(...)
        frames[#frames + 1] = create(...)
        return frames[#frames]
    end
    it.page = Pages.open(session, dui, "Lustre.flights")
    function it.run(seconds)
        for _ = 1, math.floor(seconds / 0.05 + 0.5) do
            world.now = world.now + 0.05
            for _, f in ipairs(it.running()) do
                session:script(f, "OnUpdate", 0.05)
            end
        end
    end
    function it.running()
        local out = {}
        for _, f in ipairs(frames) do
            if f:IsVisible() and f:GetScript("OnUpdate") then
                out[#out + 1] = f
            end
        end
        return out
    end
    return it
end

local function has(list, label)
    for _, one in ipairs(list) do
        if one == label then
            return true
        end
    end
    return false
end

describe("the Flights page", function()
    it("offers a look for the flight and one for the landing, and more once one is picked", function()
        local it = boot()
        assert.truthy(has(it.page.shown(), "Flight window"))
        assert.truthy(has(it.page.shown(), "Welcome on landing"))
        assert.falsy(has(it.page.shown(), "Clouds"))
        assert.falsy(has(it.page.shown(), "The large card"))
        assert.is_nil(it.page.why())
        it.run(1)
        assert.falsy(it.window.frame:IsShown())
        it.ns.Set("flights.look", "standard")
        assert.truthy(has(it.page.shown(), "Clouds"))
        it.ns.Set("banners.arrival.style", "runes")
        assert.truthy(has(it.page.shown(), "The large card"))
        assert.same({}, it.seen)
    end)

    it("flies in 20 seconds, lands in the card, and starts again", function()
        for _, style in ipairs({ "postcard", "runes" }) do
            local it = boot({ flights = { look = "large" }, banners = { arrival = { style = style } } })
            it.run(19)
            assert.equals("fly", it.window.State())
            assert.is_nil(it.landings)
            it.run(2.5)
            assert.equals(1, it.landings)
            assert.equals(style, it.form)
            assert.equals("Theramore", it.card.name:GetText())
            assert.truthy(it.card.frame:IsVisible())
            assert.equals("off", it.window.State())
            it.run(4)
            assert.is_nil(it.card.Showing())
            assert.equals("fly", it.window.State())
            it.run(20)
            assert.equals(2, it.landings)
            assert.same({}, it.seen)
        end
    end)

    it("lands soon after a change of the card, also without the window", function()
        local it = boot({ flights = { look = "small" }, banners = { arrival = { style = "postcard" } } })
        it.run(2)
        it.ns.Set("banners.arrival.full", "never")
        it.page.refresh()
        it.run(3.6)
        assert.equals("short", it.form)
        it.ns.Set("flights.look", "daylight")
        it.ns.Set("banners.arrival.full", "always")
        it.page.refresh()
        it.run(1)
        assert.equals("postcard", it.form)
        assert.falsy(it.window.frame:IsShown())
        assert.same({}, it.seen)
    end)

    it("flies on without a card", function()
        local it = boot({ flights = { look = "standard" } })
        it.run(45)
        assert.is_nil(it.landings)
        assert.equals("fly", it.window.State())
        assert.same({}, it.seen)
    end)

    it("says truthfully that the pictures are not out, and flies over landscapes until then", function()
        local ROW = "Pictures of the places"
        local it = boot()
        assert.falsy(has(it.page.shown(), ROW)) -- no look of ours: nothing to have pictures for
        it = boot({ flights = { look = "standard" }, banners = { arrival = { style = "postcard" } } })
        assert.truthy(has(it.page.shown(), ROW))
        local said = {}
        for i, text in ipairs(it.page.row(ROW).texts) do
            said[i] = text:GetText() or ""
        end
        assert.matches("Lustre Postcards will be an AddOn of its own%. It is not out yet", table.concat(said, "|"))
        it.run(22)
        assert.equals("Theramore", it.card.name:GetText())
        assert.truthy(it.card.land:IsShown())
        assert.falsy(it.card.art:IsShown())
        assert.same({}, it.seen)
    end)

    it("loads the pack for its example, and the row goes", function()
        local ROW = "Pictures of the places"
        local it = boot({ flights = { look = "standard" } }, nil, {})
        it.session:flush()
        assert.equals("loaded", it.ns.Packs.State("postcards"))
        assert.falsy(has(it.page.shown(), ROW))
        it.run(1)
        assert.matches("everlook%.blp$", it.window.strip.slots[1].art:GetTexture())
        it = boot(nil, nil, {})
        it.session:flush()
        assert.equals("ready", it.ns.Packs.State("postcards")) -- with both looks DaylightUI's own it stays away
        it = boot({ flights = { look = "standard" } }, nil, { ["X-Lustre-Pack-Api"] = "2" })
        it.session:flush()
        assert.truthy(has(it.page.shown(), ROW))
        assert.equals("newer", it.ns.Packs.State("postcards"))
        assert.same({}, it.seen)
    end)

    it("rests while the page is away", function()
        local it = boot({ flights = { look = "standard" }, banners = { arrival = { style = "runes" } } })
        it.run(1)
        it.page.stage:Hide()
        assert.equals(0, #it.running())
    end)

    it("stops after an error in the example, and says so", function()
        local it = boot({ flights = { look = "standard" }, banners = { arrival = { style = "runes" } } })
        it.ns.FlightStrip.Hour = function()
            error("broken hour")
        end
        it.run(25)
        assert.equals(1, #it.seen)
        assert.falsy(it.window.frame:IsShown())
        assert.falsy(it.card.frame:IsShown())
        it.page.refresh()
        assert.matches("An error in Lustre", it.page.why())
    end)

    it("says what is in the way, the first that fits, and turns it on", function()
        local both = { flights = { look = "standard" }, banners = { arrival = { style = "runes" } } }
        local it = boot(both)
        for _, key in ipairs({ "flightTimer", "flightWelcome" }) do
            it.dui.fake.addRow("QoL", { type = "toggle", path = key, label = key, default = true })
        end
        assert.is_nil(it.page.why())
        it.dui.fake.modules.QoL.db.flightTimer = false
        it.dui.fake.modules.QoL.db.flightWelcome = false
        it.page.refresh()
        assert.matches("flight timer is switched off", it.page.why())
        it.page.fix()
        assert.equals(true, it.dui.API.GetSetting("QoL", "flightTimer"))
        assert.matches("welcome on landing is switched off", it.page.why())
        it.page.fix()
        assert.equals(true, it.dui.API.GetSetting("QoL", "flightWelcome"))
        assert.is_nil(it.page.why())

        it = boot(both, function(other)
            other.Flight.Hops = nil
        end)
        assert.matches("not one we know", it.page.why())
        assert.same({}, it.seen)
    end)

    it("switches Polestar's timer off and on again only by its own buttons", function()
        local timer, set = true, 0
        local it = boot({ flights = { look = "standard" } }, function(it)
            it.env.Polestar = {
                Get = function(key)
                    if key == "maps.flightTimer" then
                        return timer
                    end
                end,
                Set = function(key, value)
                    assert.equals("maps.flightTimer", key)
                    timer, set = value, set + 1
                end,
            }
        end)
        assert.equals(0, set)
        assert.falsy(has(it.page.shown(), "Polestar's flight timer"))
        assert.matches("Polestar shows a flight timer too", it.page.why())
        it.page.fix()
        assert.equals(false, timer)
        assert.is_nil(it.page.why())
        it.ns.ResetFlights()
        assert.equals(1, set)
        it.page.click("Polestar's flight timer")
        assert.equals(true, timer)
        assert.falsy(has(it.page.shown(), "Polestar's flight timer"))
        assert.same({}, it.seen)
    end)

    it("plays a landing on the screen, not in a fight", function()
        local it = boot()
        it.page.click("A landing on the screen")
        assert.equals(1, it.previews)
        it.world.combat = true
        it.page.click("A landing on the screen")
        assert.equals(1, it.previews)
    end)

    it("resets its settings and those of the postcard, and no others", function()
        local it = boot({
            flights = { look = "large", size = 1.3, color = "class" },
            banners = { arrival = { style = "runes", full = "never", color = "class" }, zone = { style = "scroll" } },
        })
        it.ns.ResetFlights()
        for key, value in pairs(it.ns.Default("flights")) do
            assert.equals(value, it.ns.Get("flights." .. key))
        end
        for key, value in pairs(it.ns.Default("banners.arrival")) do
            assert.equals(value, it.ns.Get("banners.arrival." .. key))
        end
        assert.equals("scroll", it.ns.Get("banners.zone.style"))
    end)
end)
