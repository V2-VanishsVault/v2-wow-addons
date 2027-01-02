-- The places a flight goes over (docs/plan/flights.md, "The 58 pictures"). Data, and the questions asked about it.
--
--   Places.LIST            { id, nodes, land, maps, night, row, art }
--   Places.Of(node)        the place of one of the game's flight points. Never nil: an unknown id has a landscape
--   Places.Find(id)        a place by our own id, "stormwind", or nil
--   Places.Land(place)     the file of its landscape. Places.LAND has the three
--   Places.Ask()           loads the pack with the pictures, Lustre Postcards, if it is there and ready; never in a
--                          fight. Called when a flight or a landing is to be drawn, and by the options page
--   Places.Art(place)      the whole path of its picture, or nil while the pack is not loaded or has none
--   Places.Dark(place)     the dark of what shows, { r, g, b }: the color of the shades behind the words
--   Places.Rows(place, half, bare)   the texture coordinates of the picture's rows that show, top and bottom. half =
--                          half of them. bare = those of its landscape instead
--   Places.Holds(place, map)   whether that map, or one it lies in, is the place's: true, false, or nil = not known
--
-- nodes = the game's ids of its flight points, as DaylightUI has them. land = the landscape that stands in: "forest",
-- "mountains" or "desert". night = always dark there, so the light of the hour leaves it alone. row = how many of the
-- file's 512 rows the best part of its picture lies lower than the middle, chosen by eye (bun
-- scripts/flight-window-sheet.ts places). maps = the game's maps; they are from memory, until the probe has asked for
-- them (fly-map). None = a place that is new in Forever. art = set here once the pack is loaded.
--
-- The pictures are AI-made from our own descriptions of the places (ADR-0223): details can differ from the game. Every
-- place of LIST has one.
local _, ns = ...
if not ns.me then
    return
end

local Places = {}
ns.FlightPlaces = Places

local F, M, D = "forest", "mountains", "desert"

Places.LAND = { forest = "flight/land-forest", mountains = "flight/land-mountains", desert = "flight/land-desert" }
-- As row below, for the landscapes: their upper half is only sky.
Places.LOW = { forest = 45, mountains = 90, desert = 90 }
-- The mean of the darkest third of each file, as tools/flight-art/build.ts says it: the landscapes by their file, the
-- pictures of the pack by their place. Its test compares them.
Places.DARK = {
    ["flight/land-forest"] = { 0.065, 0.087, 0.075 },
    ["flight/land-mountains"] = { 0.059, 0.081, 0.107 },
    ["flight/land-desert"] = { 0.075, 0.076, 0.094 },
    ["aerie-peak"] = { 0.085, 0.081, 0.057 },
    astranaar = { 0.069, 0.083, 0.081 },
    auberdine = { 0.068, 0.085, 0.076 },
    bloodvenom = { 0.093, 0.078, 0.051 },
    ["booty-bay"] = { 0.065, 0.085, 0.083 },
    brackenwall = { 0.09, 0.079, 0.054 },
    ["cenarion-hold"] = { 0.093, 0.075, 0.061 },
    chillwind = { 0.091, 0.08, 0.047 },
    crossroads = { 0.096, 0.077, 0.047 },
    darkshire = { 0.068, 0.083, 0.082 },
    everlook = { 0.078, 0.079, 0.078 },
    farholde = { 0.071, 0.083, 0.076 },
    feathermoon = { 0.06, 0.091, 0.069 },
    ["flame-crest"] = { 0.087, 0.076, 0.07 },
    foothills = { 0.079, 0.081, 0.067 },
    freewind = { 0.109, 0.069, 0.051 },
    gadgetzan = { 0.095, 0.076, 0.056 },
    gromgol = { 0.083, 0.082, 0.056 },
    hammerfall = { 0.085, 0.081, 0.056 },
    ironforge = { 0.078, 0.079, 0.079 },
    kargath = { 0.113, 0.068, 0.048 },
    lakeshire = { 0.082, 0.079, 0.069 },
    ["lights-hope"] = { 0.107, 0.071, 0.05 },
    ["marshals-refuge"] = { 0.082, 0.083, 0.054 },
    menethil = { 0.073, 0.083, 0.074 },
    mojache = { 0.074, 0.088, 0.054 },
    moonglade = { 0.068, 0.087, 0.067 },
    ["morgans-vigil"] = { 0.087, 0.075, 0.073 },
    nethergarde = { 0.111, 0.068, 0.053 },
    ["nijels-point"] = { 0.079, 0.081, 0.068 },
    orgrimmar = { 0.112, 0.068, 0.05 },
    ratchet = { 0.097, 0.074, 0.059 },
    ["refuge-pointe"] = { 0.083, 0.081, 0.058 },
    revantusk = { 0.069, 0.084, 0.077 },
    rogmar = { 0.088, 0.081, 0.051 },
    rutheran = { 0.084, 0.071, 0.093 },
    ["sentinel-hill"] = { 0.094, 0.077, 0.052 },
    sepulcher = { 0.066, 0.085, 0.077 },
    shadowprey = { 0.07, 0.084, 0.076 },
    southshore = { 0.076, 0.082, 0.07 },
    splintertree = { 0.077, 0.074, 0.099 },
    stonard = { 0.09, 0.08, 0.048 },
    ["stonetalon-peak"] = { 0.08, 0.085, 0.054 },
    stormwind = { 0.076, 0.082, 0.069 },
    summit = { 0.078, 0.084, 0.059 },
    ["sun-rock"] = { 0.104, 0.073, 0.048 },
    talonbranch = { 0.088, 0.081, 0.05 },
    talrendis = { 0.103, 0.071, 0.056 },
    ["tarren-mill"] = { 0.083, 0.083, 0.052 },
    taurajo = { 0.099, 0.075, 0.048 },
    thalanaar = { 0.097, 0.075, 0.054 },
    thelsamar = { 0.077, 0.084, 0.061 },
    theramore = { 0.061, 0.084, 0.091 },
    ["thorium-point"] = { 0.097, 0.074, 0.059 },
    ["thunder-bluff"] = { 0.083, 0.082, 0.054 },
    undercity = { 0.071, 0.08, 0.088 },
    valormok = { 0.109, 0.069, 0.053 },
    zoramgar = { 0.079, 0.082, 0.066 },
}

Places.LIST = {
    -- Eastern Kingdoms
    { id = "stormwind", nodes = { 2 }, land = F, maps = { 1453 }, row = -25 },
    { id = "sentinel-hill", nodes = { 4 }, land = D, maps = { 1436 }, row = -15 },
    { id = "lakeshire", nodes = { 5 }, land = M, maps = { 1433 } },
    { id = "ironforge", nodes = { 6 }, land = M, maps = { 1455 }, row = -12 },
    { id = "menethil", nodes = { 7 }, land = F, maps = { 1437 }, row = 25 },
    { id = "thelsamar", nodes = { 8 }, land = M, maps = { 1432 }, row = 5 },
    { id = "sepulcher", nodes = { 10 }, land = F, maps = { 1421 }, row = 55 },
    { id = "undercity", nodes = { 11 }, land = F, maps = { 1458 }, night = true, row = 15 },
    { id = "darkshire", nodes = { 12 }, land = F, maps = { 1431 }, night = true, row = 25 },
    { id = "tarren-mill", nodes = { 13 }, land = F, maps = { 1424 }, row = 25 },
    { id = "southshore", nodes = { 14, 3207 }, land = F, maps = { 1424 }, row = -10 },
    { id = "refuge-pointe", nodes = { 16 }, land = M, maps = { 1417 }, row = 45 },
    { id = "hammerfall", nodes = { 17 }, land = M, maps = { 1417 }, row = 45 },
    { id = "booty-bay", nodes = { 18, 19 }, land = F, maps = { 1434 }, row = 45 },
    { id = "gromgol", nodes = { 20 }, land = F, maps = { 1434 }, row = 35 },
    { id = "kargath", nodes = { 21 }, land = D, maps = { 1418 }, row = 45 },
    { id = "aerie-peak", nodes = { 43 }, land = M, maps = { 1425 }, row = -95 },
    { id = "revantusk", nodes = { 76 }, land = F, maps = { 1425 }, row = 35 },
    { id = "nethergarde", nodes = { 45 }, land = D, maps = { 1419 }, row = 20 },
    { id = "stonard", nodes = { 56 }, land = F, maps = { 1435 }, row = 15 },
    { id = "chillwind", nodes = { 66 }, land = F, maps = { 1422 }, row = 40 },
    { id = "lights-hope", nodes = { 67, 68, 84, 85, 86, 87 }, land = F, maps = { 1423 }, row = 35 },
    { id = "flame-crest", nodes = { 70 }, land = D, maps = { 1428 }, row = 35 },
    { id = "morgans-vigil", nodes = { 71 }, land = D, maps = { 1428 }, row = 15 },
    { id = "thorium-point", nodes = { 74, 75, 3206 }, land = D, maps = { 1427 }, row = 5 },
    { id = "rogmar", nodes = { 3203 }, land = F, row = 45 },
    { id = "farholde", nodes = { 3276 }, land = F, row = 15 },
    -- Kalimdor
    { id = "thunder-bluff", nodes = { 22 }, land = M, maps = { 1456 }, row = -5 },
    { id = "orgrimmar", nodes = { 23 }, land = D, maps = { 1454 } },
    { id = "crossroads", nodes = { 25 }, land = D, maps = { 1413 }, row = -15 },
    { id = "taurajo", nodes = { 77 }, land = D, maps = { 1413 }, row = 45 },
    { id = "ratchet", nodes = { 80, 3208 }, land = D, maps = { 1413 }, row = 65 },
    { id = "auberdine", nodes = { 26 }, land = F, maps = { 1439 }, row = 60 },
    { id = "rutheran", nodes = { 27 }, land = F, maps = { 1438 }, row = 30 },
    { id = "astranaar", nodes = { 28 }, land = F, maps = { 1440 }, row = 55 },
    { id = "zoramgar", nodes = { 58 }, land = F, maps = { 1440 }, row = 20 },
    { id = "splintertree", nodes = { 61 }, land = F, maps = { 1440 }, row = 35 },
    { id = "sun-rock", nodes = { 29 }, land = M, maps = { 1442 }, row = 15 },
    { id = "stonetalon-peak", nodes = { 33 }, land = M, maps = { 1442 }, row = 45 },
    { id = "freewind", nodes = { 30 }, land = D, maps = { 1441 }, row = -15 },
    { id = "thalanaar", nodes = { 31 }, land = F, maps = { 1444 }, row = 20 },
    { id = "feathermoon", nodes = { 41 }, land = F, maps = { 1444 }, row = 20 },
    { id = "mojache", nodes = { 42 }, land = F, maps = { 1444 }, row = 55 },
    { id = "theramore", nodes = { 32 }, land = F, maps = { 1445 }, row = 45 },
    { id = "brackenwall", nodes = { 55 }, land = F, maps = { 1445 }, row = 45 },
    { id = "nijels-point", nodes = { 37 }, land = M, maps = { 1443 }, row = 15 },
    { id = "shadowprey", nodes = { 38 }, land = D, maps = { 1443 }, row = 15 },
    { id = "gadgetzan", nodes = { 39, 40 }, land = D, maps = { 1446 }, row = 45 },
    { id = "valormok", nodes = { 44 }, land = F, maps = { 1447 }, row = 30 },
    { id = "talrendis", nodes = { 64 }, land = F, maps = { 1447 }, row = 30 },
    { id = "bloodvenom", nodes = { 48 }, land = F, maps = { 1448 }, row = 20 },
    { id = "talonbranch", nodes = { 65 }, land = F, maps = { 1448 }, row = 45 },
    { id = "moonglade", nodes = { 49, 62, 63, 69 }, land = F, maps = { 1450 }, row = 40 },
    { id = "everlook", nodes = { 52, 53 }, land = M, maps = { 1452 }, row = 5 },
    { id = "cenarion-hold", nodes = { 72, 73 }, land = D, maps = { 1451 } },
    { id = "marshals-refuge", nodes = { 79 }, land = F, maps = { 1449 }, row = 20 },
    { id = "summit", nodes = { 559 }, land = M, row = 25 },
    { id = "foothills", nodes = { 3242 }, land = M, row = 5 },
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

function Places.Ask()
    if ns.Packs.State("postcards") == "ready" then
        ns.Packs.Load("postcards")
    end
end
ns.Packs.OnLoaded("postcards", function(designs)
    for _, design in ipairs(designs) do
        byId[design.id].art = design.folder .. design.id .. ".blp"
    end
end)

function Places.Art(place)
    return place.art
end

function Places.Dark(place)
    local land = Places.DARK[Places.LAND[place.land]]
    return place.art and Places.DARK[place.id] or land
end

function Places.Rows(place, half, bare)
    local middle = 0.5 + (bare and Places.LOW[place.land] or not bare and place.row or 0) / 512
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
