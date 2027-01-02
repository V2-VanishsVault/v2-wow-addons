-- The route of a flight, its places and the strip of pictures (Flights/Places.lua, Route.lua, Strip.lua).
local Daylight = dofile("tests/stubs/daylightui.lua")
local Postcards = dofile("tests/stubs/postcards.lua")

-- pack: with Lustre Postcards beside Lustre, not loaded yet.
local function boot(pack)
    local session =
        Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/Arc", "/DayArc/Page" } })
    local env = session.env
    session.world.now = 100
    env.C_Map = {
        GetMapInfo = function(id)
            return { parentMapID = id == 9001 and 1452 or id == 1452 and 1414 or 0 }
        end,
    }
    Daylight.install(session, { saved = { Lustre = {} } })
    if pack then
        Postcards.install(session)
    end
    local ns = session:load("Lustre")
    return { session = session, env = env, world = session.world, ns = ns, R = ns.FlightRoute, P = ns.FlightPlaces }
end

-- As DaylightUI saves a flight over these points.
local function saved(ids, stops, more)
    local s = { key = ids[1] .. ">" .. ids[#ids], from = "Here, There", name = "Goal, Zone", stops = stops, names = {} }
    for i = 1, #ids - 2 do
        s.names[i] = "Stop " .. i .. ", Zone"
    end
    for key, value in pairs(more or {}) do
        s[key] = value
    end
    return s
end
local function hops(ids)
    local list = {}
    for i = 1, #ids - 1 do
        list[i] = { ids[i], ids[i + 1], "Hop " .. (i + 1) .. ", Zone" }
    end
    return list
end
local EIGHT = { 559, 3242, 52, 64, 80, 32, 39, 72 }
local EIGHT_STOPS = { 0.06, 0.20, 0.38, 0.52, 0.63, 0.79 }

describe("the places", function()
    it("has an entry for each of the 73 points, and no point twice", function()
        local P = boot().P
        local seen, count = {}, 0
        for _, list in ipairs({ P.LIST, P.PLAIN }) do
            for _, place in ipairs(list) do
                assert.truthy(P.LAND[place.land], place.id)
                for _, node in ipairs(place.nodes) do
                    assert.is_nil(seen[node], node)
                    seen[node], count = true, count + 1
                    assert.equals(place, P.Of(node))
                end
            end
        end
        assert.equals(58, #P.LIST)
        assert.truthy(count >= 73)
        assert.equals("unknown", P.Of(4711).id)
        assert.equals("unknown", P.Of(nil).id)
    end)

    it("names files that are there, each with its dark", function()
        local P = boot(true).P
        local files = {}
        for _, name in pairs(P.LAND) do
            files[name] = "addons/Lustre/Textures/" .. name .. ".blp"
        end
        for _, place in ipairs(P.LIST) do
            assert.is_nil(P.Art(place), place.id)
            assert.equals(P.DARK[P.Land(place)], P.Dark(place))
        end
        P.Ask()
        for _, place in ipairs(P.LIST) do
            local art = assert(P.Art(place), place.id)
            files[place.id] = string.gsub(string.gsub(art, "^Interface\\AddOns\\", "addons/"), "\\", "/")
            assert.equals(P.DARK[place.id], P.Dark(place))
        end
        for _, place in ipairs({ P.Find("ferry"), P.Of(4711) }) do -- these keep their landscape
            assert.is_nil(P.Art(place))
            assert.equals(P.DARK[P.Land(place)], P.Dark(place))
        end
        for name, path in pairs(files) do
            local file = io.open(path, "rb")
            assert.truthy(file, path)
            file:close()
            assert.equals(3, #P.DARK[name])
        end
        for name in pairs(P.DARK) do
            assert.truthy(files[name], name)
        end
    end)

    it("asks for the pack only when it is there, and not in a fight", function()
        local it = boot()
        it.P.Ask()
        assert.equals("missing", it.ns.Packs.State("postcards"))
        it = boot(true)
        assert.equals("ready", it.ns.Packs.State("postcards")) -- it does not load by itself
        it.session:setCombat(true)
        it.P.Ask()
        assert.is_nil(it.P.Art(it.P.Find("stormwind")))
        it.session:setCombat(false)
        assert.equals("loaded", it.ns.Packs.State("postcards"))
        assert.truthy(it.P.Art(it.P.Find("stormwind")))
    end)

    it("cuts a picture around its row, and never beyond its edge", function()
        local P = boot().P
        for row, want in pairs({ [0] = { 0.2, 0.8 }, [51.2] = { 0.3, 0.9 }, [250] = { 0.4, 1 }, [-250] = { 0, 0.6 } }) do
            local top, foot = P.Rows({ row = row }, 0.3)
            assert.near(want[1], top, 0.001)
            assert.near(want[2], foot, 0.001)
        end
        local top = P.Rows({ row = -250, land = "forest" }, 0.3, true) -- the landscape, whatever its picture has
        assert.near(0.2 + 45 / 512, top, 0.001)
    end)

    it("knows whether a map is the place's, and says when it cannot tell", function()
        local P = boot().P
        assert.equals(true, P.Holds(P.Find("everlook"), 1452))
        assert.equals(true, P.Holds(P.Find("everlook"), 9001)) -- a cave in it
        assert.equals(false, P.Holds(P.Find("everlook"), 1440))
        assert.is_nil(P.Holds(P.Find("summit"), 1452))
        assert.is_nil(P.Holds(P.Find("everlook"), nil))
    end)
end)

describe("the route", function()
    it("takes the points from the legs of the point picked", function()
        local R = boot().R
        R.Pick(hops({ 6, 8, 2 }))
        local ahead = R.Ahead()
        assert.equals(3, #ahead.points)
        assert.falsy(ahead.timed)
        local route = R.Make(saved({ 6, 8, 2 }, { 0.55 }))
        assert.same({ 0, 0.55, 1 }, route.shares)
        assert.truthy(route.timed)
        assert.equals("thelsamar", route.points[2].place.id)
        assert.equals("Here", route.points[1].name)
        assert.equals("Stop 1", route.points[2].name)
        assert.equals("Goal", route.points[3].name)
        assert.equals(3, route.goal)
    end)

    it("finds the points again after a /reload, but only those of this flight", function()
        local first = boot()
        first.R.Pick(hops({ 6, 8, 2 }))
        first.R.Make(saved({ 6, 8, 2 }, { 0.55 }))
        local kept = first.env.LustreFlightDB
        assert.equals("6>2", kept.key)
        local again = boot()
        again.env.LustreFlightDB = kept
        assert.equals(8, again.R.Make(saved({ 6, 8, 2 }, { 0.55 })).points[2].id)
        local other = again.R.Make(saved({ 6, 7, 4 }, { 0.4 }))
        assert.is_nil(other.points[2].id)
        assert.equals("unknown", other.points[2].place.id)
        assert.equals(6, other.points[1].id)
        assert.equals(4, other.points[3].id)
        again.R.Forget()
        assert.is_nil(again.env.LustreFlightDB)
    end)

    it("does not use a list of another length", function()
        local R = boot().R
        R.Pick(hops({ 6, 8, 2 }))
        assert.is_nil(R.Make(saved({ 6, 8, 2 }, { 0.3, 0.6 })).points[2].id)
    end)

    it("spreads the points evenly when the times of the legs are not known", function()
        local R = boot().R
        R.Pick(hops({ 6, 8, 2 }))
        local s = saved({ 6, 8, 2 })
        s.names = nil
        local route = R.Make(s)
        assert.same({ 0, 0.5, 1 }, route.shares)
        assert.falsy(route.timed)
        assert.equals("Hop 2", route.points[2].name)
        assert.equals("zone", R.Say(route, 0, 100))
    end)

    it("knows a druid's flight from its key", function()
        local route = boot().R.Make(saved({ 62, 27 }, {}))
        assert.equals("moonglade", route.points[1].place.id)
        assert.equals("rutheran", route.points[2].place.id)
    end)

    it("ends at the stop of an early landing, and not for early alone", function()
        local R = boot().R
        R.Pick(hops({ 6, 8, 2 }))
        local route = R.Make(saved({ 6, 8, 2 }, { 0.55 }, { early = true, landAt = 0.55, name = "Stop 1, Zone" }))
        assert.equals(2, route.goal)
        assert.truthy(route.early)
        route = R.Make(saved({ 6, 8, 2 }, { 0.55 }, { early = true }))
        assert.equals(3, route.goal)
        assert.truthy(route.early)
    end)

    it("refuses stops that are not in order, or not numbers it may read", function()
        local R = boot().R
        for _, stops in ipairs({ { 0.6, 0.4 }, { 0 }, { 1.2 }, { "x" }, { Harness.secret(0.5) } }) do
            local route, why = R.Make(saved({ 6, 8, 7, 2 }, stops))
            assert.is_nil(route)
            assert.equals("string", type(why))
        end
        assert.is_nil(R.Make(nil))
    end)
end)

local function flight(R, ids, stops)
    R.Pick(hops(ids))
    return R.Make(saved(ids, stops))
end

describe("the way of the strip", function()
    it("stands on each picture when the creature is over its point, and never runs back", function()
        local R = boot().R
        for _, route in ipairs({
            flight(R, { 2, 4 }, {}),
            flight(R, { 6, 8, 2 }, { 0.55 }),
            flight(R, EIGHT, EIGHT_STOPS),
            flight(R, { 2, 4, 6 }, { 16 / 690 }), -- the shortest leg, then the longest
            flight(R, { 2, 4, 6, 8 }, { 1 / 3, 2 / 3 }),
        }) do
            for i, share in ipairs(route.shares) do
                assert.near(i, R.Along(route, share), 0.01)
            end
            local before = 0
            for k = 0, 2000 do
                local at = R.Along(route, k / 2000)
                assert.truthy(at >= before)
                before = at
            end
        end
    end)

    it("says the place left, then the points, then zones, also on short legs", function()
        local R = boot().R
        for _, case in ipairs({ { 16, 3.2, 3.2 }, { 40, 8, 8 }, { 176, 15, 8 } }) do
            local leg = case[1]
            local route = flight(R, { 6, 8, 2 }, { 0.5 })
            local total = 2 * leg
            local function at(seconds)
                return (R.Say(route, seconds / total, total))
            end
            assert.equals("from", at(0))
            assert.equals("from", at(case[2] - 0.1))
            assert.equals("zone", at(case[2] + 0.1))
            assert.equals("zone", at(leg - case[3] - 0.1))
            assert.equals("point", at(leg - case[3] + 0.1))
            assert.equals("point", at(leg + case[3] - 0.1))
            assert.equals("zone", at(leg + case[3] + 0.1))
            assert.equals("zone", at(total))
            assert.equals(2, select(2, R.Say(route, 0.5, total)))
        end
    end)

    it("is calm only far from a point and from the landing", function()
        local R = boot().R
        local route = flight(R, { 2, 4 }, {})
        assert.equals(0, R.Calm(route, 9 / 100, 100))
        assert.equals(1, R.Calm(route, 0.5, 100))
        assert.equals(0, R.Calm(route, 86 / 100, 100))
        for k = 0, 100 do
            assert.equals(0, R.Calm(route, k / 100, 19.9))
        end
        assert.equals(0, R.Calm(route, 0.5, nil))
    end)
end)

describe("the strip", function()
    local function strip(route, name)
        local it = boot()
        local S = it.ns.FlightWindow.SIZES[name or "standard"]
        local made = it.ns.FlightStrip.New(it.env.CreateFrame("Frame"))
        made.Lay(S)
        made.Set(route(it.R), false)
        return made, S, it
    end
    -- What is in the window at a spot: number to its middle, from the window's own.
    local function seen(made, S, spot)
        local out = {}
        for _, slot in ipairs(made.slots) do
            if slot.number then
                local x = (slot.number - spot) * S.step
                if math.abs(x) < (S.w + S.pw) / 2 then
                    assert.truthy(slot.land:IsShown() or slot.art:IsShown())
                    out[slot.number] = x
                end
            end
        end
        return out
    end

    for _, name in ipairs({ "standard", "large", "small" }) do
        it("always fills the " .. name .. " window, with three textures at most", function()
            local made, S, it = strip(function(R)
                return flight(R, EIGHT, EIGHT_STOPS)
            end, name)
            assert.equals(3, #made.slots)
            for k = 0, 700 do
                local spot = 1 + k / 100
                made.At(spot)
                local _, _, _, x = made.band:GetPoint(1)
                assert.near((1 - spot) * S.step, x, 0.001)
                local from, to = math.huge, -math.huge
                for _, middle in pairs(seen(made, S, spot)) do
                    from, to = math.min(from, middle - S.pw / 2), math.max(to, middle + S.pw / 2)
                end
                assert.truthy(from <= -S.w / 2 + 0.001, spot)
                assert.truthy(to >= S.w / 2 - 0.001, spot)
            end
            -- and when it is set back: a flight that DaylightUI counts anew
            made.At(1)
            assert.equals(0, seen(made, S, 1)[1])
            assert.truthy(it.ns)
        end)
    end

    it("lays the picture further on above the one before, and softens all but the first", function()
        local made, S = strip(function(R)
            return flight(R, EIGHT, EIGHT_STOPS)
        end)
        for _, spot in ipairs({ 1, 2.5, 4.4, 7, 8, 3 }) do
            made.At(spot)
            local level = {}
            for _, slot in ipairs(made.slots) do
                level[slot.number] = select(2, slot.land:GetDrawLayer())
                assert.equals(slot.number > 1, slot.soft == true)
            end
            for number in pairs(seen(made, S, spot)) do
                if level[number + 1] then
                    assert.truthy(level[number + 1] > level[number] + 1)
                end
            end
        end
    end)

    it("shows the landscape until the picture is loaded", function()
        local it = boot(true)
        it.P.Ask()
        local made = it.ns.FlightStrip.New(it.env.CreateFrame("Frame"))
        made.Lay(it.ns.FlightWindow.SIZES.standard)
        for _, slot in ipairs(made.slots) do
            slot.art._loading = true
        end
        made.Set(it.R.Sample("long"), false)
        local slot = made.slots[1]
        assert.truthy(slot.land:IsShown())
        assert.equals(0, slot.art:GetAlpha())
        slot.art._loading = nil
        made.Tick(10)
        assert.truthy(made.Coming())
        made.Tick(10.15)
        assert.near(0.5, slot.art:GetAlpha(), 0.01)
        assert.near(0.5, select(4, slot.art:GetVertexColor()), 0.01) -- its color has a strength too
        assert.truthy(slot.land:IsShown())
        made.Light(0.5, 0.5, 0.5, 1)
        assert.near(0.5, slot.art:GetAlpha(), 0.01) -- a tint does not make it whole
        made.Tick(11)
        assert.equals(1, slot.art:GetAlpha())
        assert.equals(1, (select(4, slot.art:GetVertexColor())))
        assert.falsy(slot.land:IsShown())
        assert.falsy(made.Coming())
    end)

    it("takes the pictures of a pack that comes while it shows, each with its own rows", function()
        local it = boot(true)
        local made = it.ns.FlightStrip.New(it.env.CreateFrame("Frame"))
        local S = it.ns.FlightWindow.SIZES.standard
        made.Lay(S)
        made.Set(flight(it.R, { 43, 32 }, {}), false) -- Aerie Peak, Theramore: both have a row
        local slot = made.slots[1]
        made.Tick(1)
        assert.falsy(slot.art:IsShown())
        assert.truthy(slot.land:IsShown())
        -- The landscape has rows of its own, below its sky.
        assert.near(0.5 + 90 / 512, (slot.land._texCoord[3] + slot.land._texCoord[4]) / 2, 0.001)
        it.P.Ask()
        made.Tick(2)
        assert.matches("LustrePostcards\\Textures\\aerie%-peak%.blp$", slot.art:GetTexture())
        local top, foot = it.P.Rows(it.P.Find("aerie-peak"), S.h / S.pw)
        assert.near(top, slot.art._texCoord[3], 0.001)
        assert.near(foot, slot.art._texCoord[4], 0.001)
        assert.truthy(made.Coming())
        made.Tick(3)
        assert.falsy(slot.land:IsShown())
    end)

    it("mirrors the second of two equal landscapes", function()
        local made = strip(function(R)
            return flight(R, { 6, 8, 13, 14 }, { 0.3, 0.6 })
        end)
        assert.equals(0, made.slots[1].land._texCoord[1])
        assert.equals(1, made.slots[2].land._texCoord[1])
        assert.equals(0, made.slots[3].land._texCoord[1])
    end)

    it("takes the darker of calm and hour, and leaves places that are always dark alone", function()
        local made = strip(function(R)
            return flight(R, { 2, 12 }, {})
        end)
        made.Light(0.9, 0.7, 0.5, 0.75)
        local red, green, blue = made.slots[1].land:GetVertexColor()
        assert.same({ 0.75, 0.7, 0.5 }, { red, green, blue })
        red, green, blue = made.slots[2].land:GetVertexColor()
        assert.same({ 0.75, 0.75, 0.75 }, { red, green, blue })
    end)

    it("has the light of the hour", function()
        local S = boot().ns.FlightStrip
        assert.same({ 1, 1, 1 }, { S.LightAt(0.5) })
        assert.same({ 0.45, 0.52, 0.74 }, { S.LightAt(0) })
        assert.same({ 0.98, 0.77, 0.75 }, { S.LightAt(0.25) })
        assert.same({ 0.96, 0.65, 0.52 }, { S.LightAt(0.75) })
        assert.same({ 0.45, 0.52, 0.74 }, { S.LightAt(1) })
    end)
end)

describe("who flies", function()
    it("is guessed from the faction and the point left", function()
        local F = boot().ns.Flyer
        assert.equals("gryphon", F.Guess("Alliance", 2))
        assert.equals("hippogryph", F.Guess("Alliance", 27))
        assert.equals("windrider", F.Guess("Horde", 23))
        assert.equals("bat", F.Guess("Horde", 11))
        assert.equals("gryphon", F.Guess(nil, nil))
        assert.truthy(F.StandsIn("bat"))
        assert.falsy(F.StandsIn("gryphon"))
    end)

    it("beats its wings twice and then glides", function()
        local F = boot().ns.Flyer
        assert.equals(1, (F.Beat(0)))
        assert.equals(9, (F.Beat(1.99)))
        assert.same({ 10, 0 }, { F.Beat(2.5) })
        assert.equals(1, (F.Beat(7.01)))
        local _, lift = F.Beat(0.5)
        assert.near(1, lift, 0.001)
    end)
end)
