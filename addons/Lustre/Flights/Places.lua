-- The places a flight goes over (docs/plan/flights.md, "The 58 pictures"). Data, and the questions asked about it.
--
--   Places.LIST            { id, nodes, land, maps, night, art, row }
--   Places.Of(node)        the place of one of the game's flight points. Never nil: an unknown id has a landscape
--   Places.Find(id)        a place by our own id, "stormwind", or nil
--   Places.Land(place)     the file of its landscape. Places.LAND has the three
--   Places.Art(place)      the file of its picture, or nil when it has none yet
--   Places.Dark(place)     the dark of what shows, { r, g, b }: the color of the shades behind the words
--   Places.Rows(place, half)   the texture coordinates of the rows that show, top and bottom. half = half of them
--   Places.Holds(place, map)   whether that map, or one it lies in, is the place's: true, false, or nil = not known
--
-- nodes = the game's ids of its flight points, as DaylightUI has them. land = the landscape that stands in: "forest",
-- "mountains" or "desert". night = always dark there, so the light of the hour leaves it alone. row = how many of the
-- file's 512 rows its best part lies lower than the middle. maps = the game's maps; they are from memory, until the
-- probe has asked for them (fly-map). None = a place that is new in Forever.
--
-- art is set only for what ships. Today that is four drafts of the mockup (ADR-0199): they show a style of painting,
-- not the places. The true pictures come in a pack of their own.
local _, ns = ...
if not ns.me then
    return
end

local Places = {}
ns.FlightPlaces = Places

local F, M, D = "forest", "mountains", "desert"

Places.LAND = { forest = "flight/land-forest", mountains = "flight/land-mountains", desert = "flight/land-desert" }
-- The mean of the darkest third of each file, as tools/flight-art/build.ts says it. Its test compares them.
Places.DARK = {
    ["flight/land-forest"] = { 0.065, 0.087, 0.075 },
    ["flight/land-mountains"] = { 0.059, 0.081, 0.107 },
    ["flight/land-desert"] = { 0.075, 0.076, 0.094 },
    ["flight/everlook"] = { 0.072, 0.08, 0.087 },
    ["flight/ratchet"] = { 0.078, 0.082, 0.065 },
    ["flight/talrendis"] = { 0.125, 0.066, 0.032 },
    ["flight/theramore"] = { 0.059, 0.085, 0.093 },
}

Places.LIST = {
    -- Eastern Kingdoms
    { id = "stormwind", nodes = { 2 }, land = F, maps = { 1453 } },
    { id = "sentinel-hill", nodes = { 4 }, land = D, maps = { 1436 } },
    { id = "lakeshire", nodes = { 5 }, land = M, maps = { 1433 } },
    { id = "ironforge", nodes = { 6 }, land = M, maps = { 1455 } },
    { id = "menethil", nodes = { 7 }, land = F, maps = { 1437 } },
    { id = "thelsamar", nodes = { 8 }, land = M, maps = { 1432 } },
    { id = "sepulcher", nodes = { 10 }, land = F, maps = { 1421 } },
    { id = "undercity", nodes = { 11 }, land = F, maps = { 1458 }, night = true },
    { id = "darkshire", nodes = { 12 }, land = F, maps = { 1431 }, night = true },
    { id = "tarren-mill", nodes = { 13 }, land = F, maps = { 1424 } },
    { id = "southshore", nodes = { 14, 3207 }, land = F, maps = { 1424 } },
    { id = "refuge-pointe", nodes = { 16 }, land = M, maps = { 1417 } },
    { id = "hammerfall", nodes = { 17 }, land = M, maps = { 1417 } },
    { id = "booty-bay", nodes = { 18, 19 }, land = F, maps = { 1434 } },
    { id = "gromgol", nodes = { 20 }, land = F, maps = { 1434 } },
    { id = "kargath", nodes = { 21 }, land = D, maps = { 1418 } },
    { id = "aerie-peak", nodes = { 43 }, land = M, maps = { 1425 } },
    { id = "revantusk", nodes = { 76 }, land = F, maps = { 1425 } },
    { id = "nethergarde", nodes = { 45 }, land = D, maps = { 1419 } },
    { id = "stonard", nodes = { 56 }, land = F, maps = { 1435 } },
    { id = "chillwind", nodes = { 66 }, land = F, maps = { 1422 } },
    { id = "lights-hope", nodes = { 67, 68, 84, 85, 86, 87 }, land = F, maps = { 1423 } },
    { id = "flame-crest", nodes = { 70 }, land = D, maps = { 1428 } },
    { id = "morgans-vigil", nodes = { 71 }, land = D, maps = { 1428 } },
    { id = "thorium-point", nodes = { 74, 75, 3206 }, land = D, maps = { 1427 } },
    { id = "rogmar", nodes = { 3203 }, land = F },
    { id = "farholde", nodes = { 3276 }, land = F },
    -- Kalimdor
    { id = "thunder-bluff", nodes = { 22 }, land = M, maps = { 1456 } },
    { id = "orgrimmar", nodes = { 23 }, land = D, maps = { 1454 } },
    { id = "crossroads", nodes = { 25 }, land = D, maps = { 1413 } },
    { id = "taurajo", nodes = { 77 }, land = D, maps = { 1413 } },
    { id = "ratchet", nodes = { 80, 3208 }, land = D, maps = { 1413 }, art = "flight/ratchet" },
    { id = "auberdine", nodes = { 26 }, land = F, maps = { 1439 } },
    { id = "rutheran", nodes = { 27 }, land = F, maps = { 1438 } },
    { id = "astranaar", nodes = { 28 }, land = F, maps = { 1440 } },
    { id = "zoramgar", nodes = { 58 }, land = F, maps = { 1440 } },
    { id = "splintertree", nodes = { 61 }, land = F, maps = { 1440 } },
    { id = "sun-rock", nodes = { 29 }, land = M, maps = { 1442 } },
    { id = "stonetalon-peak", nodes = { 33 }, land = M, maps = { 1442 } },
    { id = "freewind", nodes = { 30 }, land = D, maps = { 1441 } },
    { id = "thalanaar", nodes = { 31 }, land = F, maps = { 1444 } },
    { id = "feathermoon", nodes = { 41 }, land = F, maps = { 1444 } },
    { id = "mojache", nodes = { 42 }, land = F, maps = { 1444 } },
    { id = "theramore", nodes = { 32 }, land = F, maps = { 1445 }, art = "flight/theramore" },
    { id = "brackenwall", nodes = { 55 }, land = F, maps = { 1445 } },
    { id = "nijels-point", nodes = { 37 }, land = M, maps = { 1443 } },
    { id = "shadowprey", nodes = { 38 }, land = D, maps = { 1443 } },
    { id = "gadgetzan", nodes = { 39, 40 }, land = D, maps = { 1446 } },
    { id = "valormok", nodes = { 44 }, land = F, maps = { 1447 } },
    { id = "talrendis", nodes = { 64 }, land = F, maps = { 1447 }, art = "flight/talrendis" },
    { id = "bloodvenom", nodes = { 48 }, land = F, maps = { 1448 } },
    { id = "talonbranch", nodes = { 65 }, land = F, maps = { 1448 } },
    { id = "moonglade", nodes = { 49, 62, 63, 69 }, land = F, maps = { 1450 } },
    { id = "everlook", nodes = { 52, 53 }, land = M, maps = { 1452 }, art = "flight/everlook" },
    { id = "cenarion-hold", nodes = { 72, 73 }, land = D, maps = { 1451 } },
    { id = "marshals-refuge", nodes = { 79 }, land = F, maps = { 1449 } },
    { id = "summit", nodes = { 559 }, land = M },
    { id = "foothills", nodes = { 3242 }, land = M },
}
-- Points that get no picture: an old ferry, and one in Alterac Valley.
Places.PLAIN = {
    { id = "ferry", nodes = { 46 }, land = F },
    { id = "alterac", nodes = { 60 }, land = M },
}
local UNKNOWN = { id = "unknown", nodes = {}, land = F }

local byNode, byId = {}, {}
for _, list in ipairs({ Places.LIST, Places.PLAIN }) do
    for _, place in ipairs(list) do
        byId[place.id] = place
        for _, node in ipairs(place.nodes) do
            byNode[node] = place
        end
    end
end

function Places.Of(node)
    return node and byNode[node] or UNKNOWN
end

function Places.Find(id)
    return byId[id]
end

function Places.Land(place)
    return Places.LAND[place.land]
end

function Places.Art(place)
    return place.art
end

function Places.Dark(place)
    return Places.DARK[place.art or Places.LAND[place.land]] or Places.DARK[Places.LAND.forest]
end

function Places.Rows(place, half)
    local middle = 0.5 + (place.row or 0) / 512
    middle = math.max(half, math.min(1 - half, middle))
    return middle - half, middle + half
end

local function has(maps, map)
    for _, one in ipairs(maps) do
        if one == map then
            return true
        end
    end
    return false
end

function Places.Holds(place, map)
    if not place.maps or type(map) ~= "number" then
        return nil
    end
    for _ = 1, 4 do -- a house or a cave has a map of its own, inside that of its zone
        if has(place.maps, map) then
            return true
        end
        local info = C_Map.GetMapInfo(map)
        map = info and info.parentMapID
        if type(map) ~= "number" or map == 0 then
            break
        end
    end
    return false
end
