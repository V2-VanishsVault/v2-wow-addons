-- The route of one flight: its points in order, and where each lies along the way (docs/plan/flights.md). DaylightUI
-- works out the way and its times. It keeps the shares of the stops and their names, but not which points they are. So
-- that is noted when the player picks a point, and saved for this character until landing, in case of a /reload.
--
--   Route.Pick(hops)            the legs DaylightUI found for the point picked ({ from, to, name } each), or nil
--   Route.Ahead()               the flight just picked as a route without times, or nil
--   Route.Make(saved)           a route from DaylightUI's saved flight, or nil and what is odd about it
--   Route.Sample(key)           one made up: "theirs" is DaylightUI's sample, "long" flies over the four drafts
--   Route.Forget()              takes away what was saved, but for the landings of today
--   Route.First(id)             true on the first landing at a place today, for this character. It counts as one
--   Route.Short(name)           "Everlook, Winterspring" -> "Everlook"
--
-- A route: { key, points = { { id, place, name } }, shares = { 0, ..., 1 }, timed, goal, early }. timed = the shares
-- are real; else the points are only spread evenly. goal = the number of the point where the flight ends, which an
-- early landing changes. total = its seconds where it is known beforehand, as in a sample.
--
--   Route.Along(route, p)       where the middle of the window is: 1 on the first picture, 2 on the second
--   Route.Near(route, i, total, most)    for how many seconds on each side a point counts as close
--   Route.Say(route, p, total)  what the small line is about: "from", "point" and its number, or "zone"
--   Route.Calm(route, p, total) 0 near a point and before the landing, 1 on the long way between
--   Route.At(route, map)        the number of the route's last point in the zone of that map, or nil
--
-- The last five run in the air and make no table and no text.
local _, ns = ...
if not ns.me then
    return
end

local Places = ns.FlightPlaces
local Route = {}
ns.FlightRoute = Route

local REST = 0.95 -- how much the strip rests at a point and hurries between two. At 1 it would stand still there
local CLOSE, LEAVING = 8, 15 -- seconds
local CALM, CALM_FULL = 10, 12 -- seconds after a point
local LAST, LAST_CLEAR = 15, 17 -- seconds before the landing
local PART = 5 -- on a short leg its fifth part stands for those seconds

local picked -- { ids, names }

local function plain(value, kind)
    return not issecretvalue(value) and type(value) == kind and value or nil
end

function Route.Short(name)
    name = plain(name, "string")
    return name and (string.match(name, "^([^,]+)") or name) or nil
end

function Route.Pick(hops)
    picked = nil
    if type(hops) ~= "table" or type(hops[1]) ~= "table" or type(hops[1][1]) ~= "number" then
        return
    end
    local ids, names = { hops[1][1] }, { false }
    for i, hop in ipairs(hops) do
        if type(hop[2]) ~= "number" then
            return
        end
        ids[i + 1], names[i + 1] = hop[2], Route.Short(hop[3]) or false
    end
    picked = { ids = ids, names = names }
end

function Route.Forget()
    picked = nil
    local db = type(LustreFlightDB) == "table" and LustreFlightDB
    LustreFlightDB = db and type(db.landed) == "table" and { landed = db.landed } or nil
end

function Route.First(id)
    if type(LustreFlightDB) ~= "table" then
        LustreFlightDB = {}
    end
    local today, landed = date("%Y-%m-%d"), LustreFlightDB.landed
    if type(landed) ~= "table" or landed.day ~= today then
        landed = { day = today, at = {} } -- the day before is of no use any more
        LustreFlightDB.landed = landed
    end
    local first = not landed.at[id]
    landed.at[id] = true
    return first
end

-- The list with this key: the one just picked, else the one from before a /reload.
local function listFor(key)
    for _, list in ipairs({ picked or false, type(LustreFlightDB) == "table" and LustreFlightDB or false }) do
        local ids = list and list.ids
        if type(ids) == "table" and #ids > 1 and ids[1] .. ">" .. ids[#ids] == key then
            return list
        end
    end
end

local function even(count)
    local shares = {}
    for i = 1, count do
        shares[i] = (i - 1) / (count - 1)
    end
    return shares
end

--- The flight just picked, before anyone knows its times, or nil. So its pictures can load.
function Route.Ahead()
    if not picked then
        return nil
    end
    local count = #picked.ids
    local route = { key = "ahead", points = {}, timed = false, shares = even(count), goal = count, early = false }
    for i, id in ipairs(picked.ids) do
        route.points[i] = { id = id, place = Places.Of(id), name = picked.names[i] or nil }
    end
    return route
end

-- The shares of the points from those of the stops, or nil when they are not as we know them.
local function sharesOf(stops)
    local shares = { 0 }
    for i, at in ipairs(stops) do
        if not plain(at, "number") or at <= shares[i] or at >= 1 then
            return nil
        end
        shares[i + 1] = at
    end
    shares[#shares + 1] = 1
    return shares
end

-- The number of the point with that share.
local function pointAt(shares, at)
    for i, share in ipairs(shares) do
        if math.abs(share - at) < 0.001 then
            return i
        end
    end
end

function Route.Make(saved)
    local key = type(saved) == "table" and plain(saved.key, "string")
    if type(saved) ~= "table" then
        return nil, "no saved flight"
    end
    local stops = type(saved.stops) == "table" and saved.stops or nil
    local theirs = type(saved.names) == "table" and saved.names or {}
    local shares = stops and sharesOf(stops)
    if stops and not shares then
        return nil, "the stops are not in order"
    end
    local list = key and listFor(key)
    if list and shares and #list.ids ~= #shares then
        list = nil -- another way than the one we noted
    end
    local count = shares and #shares or list and #list.ids or #theirs + 2
    local from, to = string.match(key or "", "^(%d+)>(%d+)$")
    local route = { key = key, points = {}, timed = shares ~= nil, shares = shares or even(count), goal = count }
    for i = 1, count do
        local id = list and list.ids[i] or i == 1 and tonumber(from) or i == count and tonumber(to) or nil
        local name = Route.Short(theirs[i - 1]) or list and list.names and plain(list.names[i], "string") or nil
        route.points[i] = { id = id, place = Places.Of(id), name = name }
    end
    route.points[1].name = Route.Short(saved.from) or route.points[1].name
    route.early = saved.early == true
    local landAt = plain(saved.landAt, "number")
    route.goal = landAt and shares and pointAt(shares, landAt) or count
    if route.goal == count then
        route.points[count].name = Route.Short(saved.name) or route.points[count].name
    end
    if list then
        local landed = type(LustreFlightDB) == "table" and LustreFlightDB.landed or nil
        LustreFlightDB = { key = key, ids = list.ids, names = list.names, landed = landed }
    end
    return route
end

local SAMPLES = {
    -- DaylightUI shows Ironforge, Thelsamar and Stormwind in its test mode and while its frames are unlocked.
    theirs = {
        ids = { 6, 8, 2 },
        shares = { 0, 0.55, 1 },
        names = { "Ironforge", "Thelsamar", "Stormwind" },
        total = 102,
    },
    long = {
        ids = { 52, 64, 80, 32 },
        shares = { 0, 176 / 416, 311 / 416, 1 },
        names = { "Everlook", "Talrendis Point", "Ratchet", "Theramore" },
        total = 416,
    },
}

function Route.Sample(key)
    local sample = SAMPLES[key]
    local route = { key = "sample:" .. key, points = {}, timed = true, shares = {}, goal = #sample.ids, early = false }
    route.total = sample.total
    for i, id in ipairs(sample.ids) do
        route.points[i] = { id = id, place = Places.Of(id), name = sample.names[i] }
        route.shares[i] = sample.shares[i]
    end
    return route
end

-- ---------------------------------------------------------------------------------------------
-- In the air
-- ---------------------------------------------------------------------------------------------

local function smooth(low, high, x)
    local t = math.max(0, math.min(1, (x - low) / (high - low)))
    return t * t * (3 - 2 * t)
end
Route.Smooth = smooth

function Route.Along(route, p)
    local shares = route.shares
    if p <= 0 then
        return 1
    end
    for i = 1, #shares - 1 do
        if p <= shares[i + 1] then
            local u = (p - shares[i]) / (shares[i + 1] - shares[i])
            return i + u - REST * math.sin(2 * math.pi * u) / (2 * math.pi)
        end
    end
    return #shares
end

function Route.Near(route, i, total, most)
    local shares = route.shares
    local leg = math.huge
    if i > 1 then
        leg = shares[i] - shares[i - 1]
    end
    if i < #shares then
        leg = math.min(leg, shares[i + 1] - shares[i])
    end
    return math.min(most, leg * total / PART)
end

function Route.Say(route, p, total)
    if not route.timed or not total then
        return "zone"
    elseif p * total < Route.Near(route, 1, total, LEAVING) then
        return "from", 1
    end
    for i = 2, route.goal - 1 do
        if math.abs(route.shares[i] - p) * total <= Route.Near(route, i, total, CLOSE) then
            return "point", i
        end
    end
    return "zone"
end

function Route.Calm(route, p, total)
    if not total then
        return 0
    end
    local far = math.huge
    for i = 1, route.goal do
        far = math.min(far, math.abs(route.shares[i] - p) * total)
    end
    return smooth(CALM, CALM_FULL, far) * smooth(LAST, LAST_CLEAR, (route.shares[route.goal] - p) * total)
end

function Route.At(route, map)
    for i = #route.points, 1, -1 do
        if Places.Holds(route.points[i].place, map) then
            return i
        end
    end
end
