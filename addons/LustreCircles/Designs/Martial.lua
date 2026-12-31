-- Ten circles: fire and frost mage, destruction warlock, fury and protection warrior, combat and subtlety rogue,
-- protection and retribution paladin, discipline priest. Plain data, with the fields of Lustre's CircleDesigns.lua and
-- tree, the number of the talent tree in the game's window. The art is drawn by scripts/circles/.
--
-- Most things here are two layers that turn together: "<art>-body", the thing itself in a deep color, and "<art>", the
-- light on it in a pale one. Both are laid over what is behind them, so they show on snow as well as at night.
--
-- turn: something bright that shows at every size goes round in 100 seconds or less. Slower than that, a circle seems
-- to stand still, as Bulwark did at 1200. The spec holds every circle to it.
local _, ns = ...
local designs = ns.designs

local function hex(text)
    local n = tonumber(text, 16)
    return { math.floor(n / 65536) / 255, math.floor(n / 256) % 256 / 255, n % 256 / 255 }
end
-- Colors from the V2 palette, the first on top: the deep ones, and the light on them.
local function gradient(key, name, stops, line)
    local out = { key = key, name = name, stops = {}, line = {} }
    for i, one in ipairs(stops) do
        out.stops[i], out.line[i] = hex(one), hex(line[i])
    end
    return out
end
local function light(art)
    return { art, art .. "-mid", art .. "-small" }
end
-- A picture with no middle cut.
local function plain(art)
    return { art, art, art .. "-small" }
end
local function body(art)
    return plain(art .. "-body")
end
local function same(art)
    return { art, art, art }
end

-- Flames that lean one way round a coiled salamander.
designs[#designs + 1] = {
    id = "pyre",
    label = "Pyre",
    class = "MAGE",
    tree = 2,
    size = 4.4,
    turn = { flames = -85, beast = 130, embers = -48 },
    layers = {
        { same("halo"), nil, "glow", 0.42 },
        { same("flames-glow"), "flames", "glow", 0.6, small = 0.45, veil = true },
        { body("flames"), "flames", "glow", 0.72, small = 0.8, over = true, veil = true },
        { light("flames"), "flames", "line", 0.95, over = true },
        { same("embers"), "embers", "hot", 0.85, small = 0, veil = true },
        { body("beast"), "beast", "glow", 0.9, over = true },
        { light("beast"), "beast", "line", 1, over = true },
    },
    breathe = { 0.12, 4 },
    shimmer = { { 4, "hot", 0.5 }, { 7, "hot", 0.35 } },
    wedge = { "wedge", 1, -7 },
    veil = { "veil", 1, 31 },
    spark = { "ember", 0.13, 0.28, rise = 0.42 },
    places = {
        { "flames", 20, 1.95 },
        { "flames", 62, 1.8 },
        { "flames", 104, 2.0 },
        { "flames", 150, 1.85 },
        { "flames", 195, 1.95 },
        { "flames", 238, 1.8 },
        { "flames", 281, 2.0 },
        { "flames", 325, 1.85 },
        { "beast", 140, 1.2 },
        { "beast", 20, 1.2 },
        { "beast", 260, 1.22 },
    },
    gradient = gradient(
        "pyre",
        "Pyre",
        { "f6bb0c", "f86c0a", "e53102" }, -- amber-50, pumpkin-50, scarlet-45
        { "fff1a1", "ffc180", "ffa580" } -- gold-80, pumpkin-75, scarlet-75
    ),
}

-- A snow crystal of six broken arms, with ice splinters between them.
designs[#designs + 1] = {
    id = "glacier",
    label = "Glacier",
    class = "MAGE",
    tree = 3,
    size = 4.4,
    turn = { crystal = 90, splinters = -140, flakes = 70 },
    layers = {
        { same("halo"), nil, "glow", 0.4 },
        { same("crystal-glow"), "crystal", "glow", 0.6, small = 0.45 },
        { same("flakes"), "flakes", "line", 0.8, small = 0, over = true },
        { body("splinters"), "splinters", "glow", 0.6, over = true },
        { light("splinters"), "splinters", "line", 0.75, small = 0.6, over = true },
        { body("crystal"), "crystal", "glow", 0.85, over = true },
        { light("crystal"), "crystal", "line", 1, over = true },
    },
    breathe = { 0.08, 8 },
    shimmer = { { 7, "hot", 0.5 }, { 5, "hot", 0.4 } },
    wedge = { "wedge", 1, 12 },
    spark = { "spark", 0.14, 0.32, rise = -0.3 },
    places = {
        { "crystal", 0, 2.1 },
        { "crystal", 60, 2.1 },
        { "crystal", 120, 1.95 },
        { "crystal", 180, 2.1 },
        { "crystal", 240, 2.1 },
        { "crystal", 300, 1.95 },
        { "crystal", 0, 1.36 },
        { "crystal", 120, 1.36 },
        { "crystal", 240, 1.36 },
        { "splinters", 30, 1.85 },
        { "splinters", 150, 1.85 },
        { "splinters", 270, 1.85 },
    },
    gradient = gradient(
        "glacier",
        "Glacier",
        { "1e71f5", "0d97d8", "5f6f8f" }, -- azure-55, sky-45, slate-45
        { "d3e3fd", "d9f1fd", "d9f1fd" } -- azure-90, sky-90, sky-90
    ),
}

-- A disk of dark stone with glowing cracks, and three claws of fire.
designs[#designs + 1] = {
    id = "cinderfall",
    label = "Cinderfall",
    class = "WARLOCK",
    tree = 3,
    size = 4.4,
    turn = { disk = -200, claws = 70, ash = -90 },
    layers = {
        { same("halo"), nil, "warm", 0.3 },
        { body("disk"), "disk", "glow", 0.9, over = true },
        { plain("disk"), "disk", "line", 0.8, over = true },
        { same("cracks-glow"), "disk", "warm", 0.75, small = 0.5, veil = true },
        { light("cracks"), "disk", "hot", 1, veil = true },
        { same("ash"), "ash", "line", 0.7, small = 0, over = true },
        { body("claws"), "claws", "line", 0.95, over = true },
        { light("claws"), "claws", "hot", 1, over = true },
    },
    breathe = { 0.1, 5 },
    shimmer = { { 8, "hot", 0.5 }, { 5, "hot", 0.6 } },
    wedge = { "wedge", 1, -8 },
    veil = { "veil", 1, 37 },
    spark = { "ember", 0.13, 0.28, rise = 0.34 },
    places = {
        { "claws", 62, 1.12 },
        { "claws", 182, 1.12 },
        { "claws", 302, 1.12 },
        { "claws", 20, 1.85 },
        { "claws", 140, 1.85 },
        { "claws", 260, 1.85 },
        { "disk", 45, 1.45 },
        { "disk", 110, 1.6 },
        { "disk", 200, 1.5 },
        { "disk", 290, 1.45 },
    },
    gradient = gradient(
        "cinderfall",
        "Cinderfall",
        { "3c1083", "5e1400", "904003", "5e1400", "3c1083" }, -- purple-30, scarlet-20, pumpkin-30
        { "ff7d19", "ff8e33", "f8c93c", "ff8e33", "ff7d19" } -- pumpkin-55, pumpkin-60, amber-60
    ),
}

-- Two axes that chase each other over torn slashes. The first layer beats like a heart.
designs[#designs + 1] = {
    id = "bloodrage",
    label = "Bloodrage",
    class = "WARRIOR",
    tree = 2,
    size = 4.4,
    turn = { axes = 42, slashes = -95 },
    layers = {
        { same("pulse"), nil, "glow", 0.55, small = 0.35 },
        { same("slashes-glow"), "slashes", "glow", 0.45, small = 0.3 },
        { body("slashes"), "slashes", "glow", 0.8, small = 1, over = true },
        { light("slashes"), "slashes", "line", 0.7, small = 0.9, over = true },
        { same("axes-glow"), "axes", "glow", 0.55, small = 0.4 },
        { body("axes"), "axes", "glow", 0.95, over = true },
        { light("axes"), "axes", "line", 1, over = true },
    },
    breathe = { 0.3, 1.5 },
    shimmer = { { 7, "hot", 0.6 }, { 4, "hot", 0.35 } },
    wedge = { "wedge", 1, 6 },
    spark = { "spark", 0.18, 0.4 },
    places = {
        { "axes", 30, 2.05 },
        { "axes", 210, 2.05 },
        { "axes", 12, 1.95 },
        { "axes", 192, 1.95 },
        { "axes", 38, 1.9 },
        { "axes", 218, 1.9 },
        { "slashes", 100, 1.65 },
        { "slashes", 220, 1.65 },
        { "slashes", 340, 1.65 },
    },
    gradient = gradient(
        "bloodrage",
        "Bloodrage",
        { "b92733", "bd0000", "a92c41" }, -- crimson-40, strawberry-40, rose-35
        { "f9cace", "ff9494", "fbabb9" } -- crimson-85, strawberry-80, rose-75
    ),
}

-- A round shield seen from the front. The whole shield turns, and the ward and the shine go round over it.
designs[#designs + 1] = {
    id = "bulwark",
    label = "Bulwark",
    class = "WARRIOR",
    tree = 3,
    size = 4.4,
    turn = { shield = 64, ward = -44 },
    layers = {
        { same("halo"), nil, "warm", 0.45 },
        { same("shield-glow"), "shield", "glow", 0.35 },
        { body("shield"), "shield", "glow", 1, over = true },
        { light("shield"), "shield", "line", 1, over = true },
        { same("ward"), "ward", "hot", 0.6, small = 0.5 },
    },
    breathe = { 0.12, 7 },
    shimmer = { { 4, "hot", 0.45 }, { 5, "hot", 0.4 } },
    wedge = { "wedge", 1, 11 },
    spark = { "spark", 0.16, 0.34 },
    places = {
        { "shield", 0, 1.8 },
        { "shield", 45, 1.8 },
        { "shield", 90, 1.8 },
        { "shield", 135, 1.8 },
        { "shield", 180, 1.8 },
        { "shield", 225, 1.8 },
        { "shield", 270, 1.8 },
        { "shield", 315, 1.8 },
        { "shield", 24, 1.97 },
        { "shield", 148, 1.95 },
        { "shield", 262, 1.98 },
    },
    gradient = gradient(
        "bulwark",
        "Bulwark",
        { "4a566e", "2f419b", "947e00" }, -- slate-35, cobalt-40, gold-30
        { "e0e4eb", "cbd1ef", "fff1a1" } -- slate-90, cobalt-85, gold-80
    ),
}

-- Two curved swords that turn against each other, so they cross and part, over the edge of a coin.
designs[#designs + 1] = {
    id = "riposte",
    label = "Riposte",
    class = "ROGUE",
    tree = 2,
    size = 4.4,
    turn = { sabre = 56, parry = -56, coin = 180 },
    layers = {
        { same("halo"), nil, "glow", 0.35 },
        { body("coin"), "coin", "glow", 0.85, over = true },
        { plain("coin"), "coin", "line", 0.6, small = 0.45, over = true },
        { body("parry"), "parry", "glow", 0.95, over = true },
        { light("parry"), "parry", "hot", 1, over = true },
        { body("sabre"), "sabre", "glow", 0.95, over = true },
        { light("sabre"), "sabre", "hot", 1, over = true },
    },
    breathe = { 0.08, 5 },
    shimmer = { { 7, "hot", 0.6 }, { 5, "hot", 0.6 }, { 3, "hot", 0.3 } },
    wedge = { "wedge", 1, 6 },
    spark = { "spark", 0.18, 0.38 },
    places = {
        { "sabre", 42, 2.08 },
        { "sabre", 0, 1.65 },
        { "sabre", 324, 1.55 },
        { "sabre", 262, 1.74 },
        { "parry", 318, 2.08 },
        { "parry", 0, 1.65 },
        { "parry", 36, 1.55 },
        { "parry", 98, 1.74 },
        { "coin", 70, 1.37 },
        { "coin", 190, 1.37 },
        { "coin", 310, 1.37 },
    },
    gradient = gradient(
        "riposte",
        "Riposte",
        { "c29408", "a88006", "ca2b01" }, -- amber-40, amber-35, scarlet-40
        { "fef4d8", "e9e8cc", "ffd1b3" } -- amber-90, wheat-90, scarlet-85
    ),
}

-- A hood of smoke that is open at the bottom. The hood stands still; knives and footprints go round.
designs[#designs + 1] = {
    id = "nightfall",
    label = "Nightfall",
    class = "ROGUE",
    tree = 3,
    size = 4.4,
    turn = { knives = 85, prints = 170, smoke = -120 },
    layers = {
        { same("smoke"), "smoke", "glow", 0.6, over = true, veil = true },
        { same("prints"), "prints", "line", 0.8, small = 0, over = true },
        { same("hood-glow"), nil, "glow", 0.5, small = 0.35, veil = true },
        { body("hood"), nil, "glow", 0.92, over = true },
        { light("hood"), nil, "line", 0.85, over = true, veil = true },
        { same("knives-glow"), "knives", "bloom", 0.5, small = 0.35 },
        { body("knives"), "knives", "glow", 0.95, over = true },
        { light("knives"), "knives", "line", 1, over = true },
    },
    breathe = { 0.12, 8 },
    shimmer = { { 8, "hot", 0.6 }, { 5, "hot", 0.35 } },
    wedge = { "wedge", 1, 9 },
    veil = { "veil", 1, -41 },
    spark = { "spark", 0.15, 0.32 },
    places = {
        { "knives", 106, 1.7 },
        { "knives", 124.5, 1.88 },
        { "knives", 143, 2.0 },
        { "knives", 161.5, 2.08 },
        { "knives", 180, 2.1 },
        { "knives", 198.5, 2.08 },
        { "knives", 217, 2.0 },
        { "knives", 235.5, 1.88 },
        { "knives", 254, 1.7 },
    },
    gradient = gradient(
        "nightfall",
        "Nightfall",
        { "4a566e", "2b2b9e", "4720a9" }, -- slate-35, royal-40, violet-40
        { "e0e4eb", "cacaf1", "d4c7f4" } -- slate-90, royal-85, violet-85
    ),
}

-- Four shield plates that lie over each other, with light in the seams.
designs[#designs + 1] = {
    id = "aegis",
    label = "Aegis",
    class = "PALADIN",
    tree = 2,
    size = 4.4,
    turn = { plates = 90, rays = -70 },
    layers = {
        { same("halo"), "plates", "warm", 0.4 },
        { same("rays"), "rays", "line", 0.7, small = 0.4 },
        { same("plates-glow"), "plates", "glow", 0.4 },
        { body("plates"), "plates", "glow", 0.97, over = true },
        { light("plates"), "plates", "line", 1, over = true },
        { same("seams-glow"), "plates", "bloom", 0.8, small = 0.6 },
        { plain("seams"), "plates", "hot", 1 },
    },
    breathe = { 0.1, 6 },
    shimmer = { { 5, "hot", 0.5 }, { 7, "hot", 0.6 } },
    wedge = { "wedge", 1, 9 },
    spark = { "spark", 0.16, 0.36 },
    places = {
        { "plates", 0, 2.12 },
        { "plates", 90, 2.12 },
        { "plates", 180, 2.12 },
        { "plates", 270, 2.12 },
        { "plates", 50, 1.75 },
        { "plates", 140, 1.75 },
        { "plates", 230, 1.75 },
        { "plates", 320, 1.75 },
        { "plates", 0, 1.86 },
        { "plates", 90, 1.86 },
        { "plates", 180, 1.86 },
        { "plates", 270, 1.86 },
    },
    gradient = gradient(
        "aegis",
        "Aegis",
        { "a88006", "947e00", "4a566e" }, -- amber-35, gold-30, slate-35
        { "fef4d8", "fdedbe", "e0e4eb" } -- amber-90, amber-85, slate-90
    ),
}

-- Two war hammers crossed behind the rim, and a balance. Both stand still and upright; the rays go round and strike
-- outward one after the other, let out by a veil.
designs[#designs + 1] = {
    id = "verdict",
    label = "Verdict",
    class = "PALADIN",
    tree = 3,
    size = 4.4,
    turn = { rays = 80 },
    layers = {
        { same("halo"), nil, "glow", 0.4 },
        { same("rays"), "rays", "warm", 1, veil = { "strike", 1, 9 } },
        { same("hammers-glow"), nil, "glow", 0.4, small = 0.3 },
        { body("hammers"), nil, "glow", 0.97, over = true },
        { light("hammers"), nil, "line", 1, over = true },
        { body("balance"), nil, "glow", 0.97, over = true },
        { light("balance"), nil, "line", 1, over = true },
    },
    breathe = { 0.1, 5 },
    shimmer = { { 2, "hot", 0.7 }, { 5, "hot", 0.55 }, { 7, "hot", 0.45 } },
    wedge = { "wedge", 1, 9 },
    spark = { "spark", 0.18, 0.4 },
    places = {
        { "rays", 0, 2.1 },
        { "rays", 30, 2.1 },
        { "rays", 60, 2.1 },
        { "rays", 90, 2.1 },
        { "rays", 120, 2.1 },
        { "rays", 150, 2.1 },
        { "rays", 180, 2.1 },
        { "rays", 210, 2.1 },
        { "rays", 240, 2.1 },
        { "rays", 270, 2.1 },
        { "rays", 300, 2.1 },
        { "rays", 330, 2.1 },
    },
    gradient = gradient(
        "verdict",
        "Verdict",
        { "ae9400", "c29408", "a2222d" }, -- gold-35, amber-40, crimson-35
        { "fff9d7", "fdedbe", "f9cace" } -- gold-90, amber-85, crimson-85
    ),
}

-- A light ring and a dark one, linked like a chain, with a quill in each gap.
designs[#designs + 1] = {
    id = "concord",
    label = "Concord",
    class = "PRIEST",
    tree = 1,
    size = 4.4,
    turn = { rings = 80, orbit = -110 },
    layers = {
        { same("halo"), nil, "glow", 0.4 },
        { same("orbit"), "orbit", "line", 0.65, small = 0, over = true },
        { same("quills-glow"), "rings", "glow", 0.35, small = 0.25 },
        { body("quills"), "rings", "glow", 0.85, over = true },
        { light("quills"), "rings", "line", 0.95, over = true },
        { same("rings-glow"), "rings", "glow", 0.45, small = 0.35 },
        { body("rings"), "rings", "glow", 0.97, over = true },
        { light("rings"), "rings", "line", 1, over = true },
    },
    breathe = { 0.07, 8 },
    shimmer = { { 8, "hot", 0.5 }, { 5, "hot", 0.4 } },
    wedge = { "wedge", 1, 12 },
    spark = { "spark", 0.15, 0.34 },
    places = {
        { "rings", 0, 1.53 },
        { "rings", 180, 1.53 },
        { "rings", 90, 1.86 },
        { "rings", 270, 1.86 },
        { "rings", 45, 1.76 },
        { "rings", 135, 1.76 },
        { "rings", 225, 1.76 },
        { "rings", 315, 1.76 },
        { "orbit", 0, 2.09 },
        { "orbit", 120, 2.09 },
        { "orbit", 240, 2.09 },
    },
    gradient = gradient(
        "concord",
        "Concord",
        { "6f6f75", "0874a5", "4720a9" }, -- neutral-45, sky-35, violet-40
        { "eaeaeb", "d9f1fd", "e5ddf9" } -- neutral-90, sky-90, violet-90
    ),
}
