-- The designs of the summoning circles (Circles.lua draws them) and their gradients of two colors. Plain data: no
-- DaylightUI and no game call here. A new design is one entry plus its pictures in Textures/circles/, named
-- <id>-<art>.png; its id and class are saved in the player's settings, so keep them once shipped.
--
-- id, label, class (the game's word: "MAGE"), gradient = { key, name, stops, line }: the design's own colors, the
-- first on top, two to five of them. line = the color of the lines at each stop; without it they are worked out.
-- A class's first design is the one its players get when they have not picked: its place in the list matters.
-- tree: the talent tree it stands for, 1 to 3 in the order of TalentTree.lua (a mage's 1 is Arcane, 2 Fire, 3 Frost).
--   "Follow my talents" picks by it. A design without one is an extra.
-- folder: only on a design of a pack (Packs.lua sets it): where its pictures are, instead of Textures/circles/.
-- size = the canvas's width in portrait radii. turn = seconds a turn by name, minus for counter-clockwise.
-- layers, bottom first, at most eight:
--   { art, turn or nil, color, alpha, small = alpha when small, over = drawn over instead of added, veil }
--   art = three or four pictures: for a large, middle and small portrait, and for a tiny one. A design with three
--     shows its small one there. color = one of KINDS in Circles.lua.
--   veil = { art, width over the canvas, seconds a turn }, a smoke mask that turns against the art so that its
--     lines come and go like smoke; or true for the design's own veil. A width below 1 would cut the circle off.
--     A veil that takes as long as one of the turns keeps step with it (blades that cast a shadow need that).
-- The first layer breathes: breathe = { alpha up and down, seconds }.
-- shimmer: { layer, color, alpha }, a bright copy seen through the wedge. wedge: { art, width, seconds a turn }.
-- spark: { art, least and most half-width (Circles.lua makes them larger), rise = how far it lifts, in radii }.
-- places, where sparks light up: { turn, degrees clockwise from the top, distance in radii }.
local _, ns = ...

local function hex(text)
    local n = tonumber(text, 16)
    return { math.floor(n / 65536) / 255, math.floor(n / 256) % 256 / 255, n % 256 / 255 }
end
local function pair(key, name, lineTop, lineBottom, top, bottom)
    return { key = key, name = name, line = { hex(lineTop), hex(lineBottom) }, stops = { hex(top), hex(bottom) } }
end

--- Gradients made for the circles, with their line colors chosen by hand. Saved as "circle:<key>".
ns.CircleGradients = {
    pair("ice", "Ice blue", "e6f7ff", "a0d9ff", "2f9dff", "1c6cf0"),
    pair("magenta", "Magenta to cyan", "ff7ad6", "5ae8ff", "e0219c", "1f7dff"),
    pair("emerald", "Emerald to gold", "55ffb4", "ffdf72", "0fb878", "d98a16"),
    pair("violet", "Violet to pink", "a996ff", "ffb0ec", "6a2cf0", "d02ab0"),
    pair("ember", "Gold to ember", "ffeaa0", "ff8f55", "f0a010", "e8350c"),
    pair("lime", "Lime to azure", "d6ff6a", "5fb8ff", "62c818", "1f5cff"),
}
local ICE = ns.CircleGradients[1]
-- Both warlock circles: V2's purple 65 and 55, forest 45 and 60.
local PURPLE = {
    key = "purple-forest",
    name = "Purple to forest",
    stops = {
        { 0.5961, 0.3922, 0.9255 },
        { 0.4706, 0.2039, 0.902 },
        { 0.1451, 0.749, 0.3647 },
        { 0.3412, 0.8745, 0.5333 },
    },
}

ns.CircleDesigns = {
    {
        id = "astral",
        label = "Astral",
        class = "MAGE",
        tree = 1,
        gradient = ICE,
        size = 4.5,
        turn = { star = -80, script = 48, orbit = 120 },
        layers = {
            { { "glow", "glow-mid", "glow-small", "glow-small" }, "star", "glow", 0.52 },
            { { "orbit", "orbit-mid", "orbit-small", "orbit-tiny" }, "orbit", "orbit", 0.75 },
            { { "star", "star-mid", "star-small", "star-tiny" }, "star", "line", 0.8 },
            { { "script", "script-mid", "script-small", "script-tiny" }, "script", "line", 0.85, small = 0.72 },
        },
        breathe = { 0.1, 6 },
        shimmer = { { 3, "hot", 0.4 }, { 4, "hot", 0.55 } },
        wedge = { "wedge", 1.5, 9 },
        spark = { "spark", 0.17, 0.36 },
        places = {
            { "star", 0, 1.875 },
            { "star", 120, 1.875 },
            { "star", 240, 1.875 },
            { "star", 80, 2.05 },
            { "star", 200, 2.05 },
            { "star", 320, 2.05 },
            { "script", 25, 1.53 },
            { "script", 97, 1.53 },
            { "script", 170, 1.53 },
            { "script", 243, 1.53 },
            { "script", 315, 1.53 },
            { "orbit", 50, 1.8 },
            { "orbit", 290, 1.8 },
        },
    },
    {
        id = "summoner",
        label = "Summoner",
        class = "MAGE",
        gradient = ICE,
        size = 4.5,
        turn = { star = 60, script = -45, orbit = 90 },
        layers = {
            { { "glow", "glow", "glow", "glow" }, nil, "glow", 0.17 },
            { { "star-bloom", "star-bloom", "star-bloom", "star-bloom" }, "star", "bloom", 0.5, small = 0.4 },
            {
                { "script-bloom", "script-bloom", "script-bloom", "script-bloom" },
                "script",
                "bloom",
                0.45,
                small = 0.36,
            },
            { { "orbit", "orbit-mid", "orbit-mid", "orbit-mid" }, "orbit", "line", 0.62, small = 0 },
            { { "script", "script-mid", "script-small", "script-tiny" }, "script", "line", 0.92, small = 0.7 },
            { { "star", "star-mid", "star-small", "star-tiny" }, "star", "line", 0.8, small = 0.95 },
        },
        breathe = { 0.05, 6.3 },
        shimmer = { { 6, "hot", 0.28 }, { 2, "warm", 0.25 }, { 5, "hot", 0.5 }, { 3, "warm", 0.25 } },
        wedge = { "wedge", 1, 8 },
        spark = { "spark", 0.15, 0.32 },
        places = {
            { "star", 0, 1.79 },
            { "star", 120, 1.79 },
            { "star", 240, 1.79 },
            { "star", 47, 1.98 },
            { "star", 167, 1.98 },
            { "star", 287, 1.98 },
            { "star", 23.5, 1.825 },
            { "star", 143.5, 1.825 },
            { "star", 263.5, 1.825 },
            { "script", 15, 1.42 },
            { "script", 105, 1.42 },
            { "script", 195, 1.42 },
            { "script", 285, 1.42 },
        },
    },
    {
        id = "moonscript",
        label = "Moonscript",
        class = "MAGE",
        gradient = ICE,
        size = 4.4,
        turn = { script = 60, tri = -90, moons = 150 },
        layers = {
            { { "halo", "halo", "halo", "halo" }, nil, "glow", 0.26 },
            { { "moons-glow", "moons-glow-small", "moons-glow-small", "moons-glow-small" }, "moons", "glow", 0.5 },
            {
                { "triangles-glow", "triangles-glow-small", "triangles-glow-small", "triangles-glow-small" },
                "tri",
                "glow",
                0.8,
            },
            { { "script-glow", "script-glow-small", "script-glow-small", "script-glow-small" }, "script", "glow", 0.6 },
            { { "moons", "moons-small", "moons-small", "moons-tiny" }, "moons", "line", 0.6, over = true },
            {
                { "triangles", "triangles-small", "triangles-small", "triangles-tiny" },
                "tri",
                "line",
                0.95,
                over = true,
            },
            { { "script", "script-small", "script-small", "script-tiny" }, "script", "line", 0.95, over = true },
        },
        breathe = { 0.06, 6 },
        shimmer = { { 4, "hot", 0.6 }, { 6, "hot", 0.5 } },
        wedge = { "wedge", 1, 11 },
        spark = { "spark", 0.22, 0.4 },
        places = {
            { "tri", 0, 1.88 },
            { "tri", 120, 1.88 },
            { "tri", 240, 1.88 },
            { "tri", 60, 1.95 },
            { "tri", 180, 1.95 },
            { "tri", 300, 1.95 },
            { "moons", 60, 1.71 },
            { "moons", 180, 1.71 },
            { "moons", 300, 1.71 },
            { "script", 30, 1.5 },
            { "script", 120, 1.5 },
            { "script", 210, 1.5 },
            { "script", 300, 1.5 },
        },
    },
    -- A pentagram, two circles and dark writing, drawn by curling smoke alone.
    {
        id = "warlock-smoke",
        label = "Fumes",
        class = "WARLOCK",
        tree = 1,
        size = 4.8,
        turn = { star = 80, script = -105, haze = -160 },
        layers = {
            { { "glow", "glow", "glow-small" }, "star", "glow", 0.8, over = true },
            { { "haze", "haze", "haze" }, "haze", "bloom", 0.75, small = 0.35, over = true, veil = true },
            { { "fumes", "fumes-mid", "fumes-small" }, "star", "line", 1, small = 0.7, over = true, veil = true },
            { { "ring", "ring-mid", "ring-small" }, "script", "orbit", 0.78, small = 0.8, over = true },
            { { "ring", "ring-mid", "ring-small" }, "script", "orbit", 0.55, small = 0.4, veil = true },
            { { "star", "star-mid", "star-small" }, "star", "line", 0.82, small = 0.9, over = true },
            { { "star", "star-mid", "star-small" }, "star", "hot", 0.6, small = 0.5, veil = true },
        },
        breathe = { 0.12, 7 },
        shimmer = { { 6, "hot", 0.4 }, { 3, "warm", 0.5 }, { 4, "hot", 0.45 } },
        wedge = { "wedge", 1, 12 },
        veil = { "veil", 1.15, -46 },
        spark = { "ember", 0.13, 0.27, rise = 0.36 },
        places = {
            { "star", 0, 2.09 },
            { "star", 71, 2.03 },
            { "star", 144.5, 2.06 },
            { "star", 216, 2.05 },
            { "star", 287.5, 2.05 },
            { "star", 37, 1.17 },
            { "star", 105, 1.18 },
            { "star", 178.5, 1.19 },
            { "star", 251.5, 1.18 },
            { "star", 323.5, 1.18 },
            { "script", 13, 1.79 },
            { "script", 118, 1.81 },
            { "script", 189.5, 1.77 },
            { "script", 230.5, 1.73 },
            { "script", 298, 1.67 },
        },
        gradient = PURPLE,
    },
    -- A woven pentagram of thorny lines in a double circle, with smoke pouring from them.
    {
        id = "warlock-hex",
        label = "Hex",
        class = "WARLOCK",
        tree = 2,
        size = 4.8,
        turn = { star = 75, script = -110 },
        layers = {
            { { "glow", "glow", "glow-small" }, "star", "glow", 0.72, over = true },
            { { "smoke", "smoke", "smoke-small" }, "star", "warm", 0.75, small = 0.6, over = true, veil = true },
            { { "ring", "ring-mid", "ring-small" }, "script", "line", 0.9, small = 0.85, over = true },
            { { "wisps", "wisps", "wisps-small" }, "star", "line", 1, small = 0.8, over = true, veil = true },
            { { "star", "star-mid", "star-small" }, "star", "line", 1, over = true },
            { { "star", "star-mid", "star-small" }, "star", "hot", 0.55, veil = true },
        },
        breathe = { 0.1, 6.5 },
        shimmer = { { 5, "hot", 0.4 }, { 4, "warm", 0.5 }, { 3, "hot", 0.45 } },
        wedge = { "wedge", 1, 10 },
        veil = { "veil", 1.15, -52 },
        spark = { "ember", 0.13, 0.26, rise = 0.3 },
        places = {
            { "star", 358.5, 2.02 },
            { "star", 73.5, 2.03 },
            { "star", 142.5, 2.02 },
            { "star", 214.5, 2.03 },
            { "star", 286.5, 2.02 },
            { "star", 36, 1.18 },
            { "star", 106.5, 1.18 },
            { "star", 180, 1.17 },
            { "star", 251.5, 1.18 },
            { "star", 319, 1.21 },
            { "script", 10.5, 1.81 },
            { "script", 44.5, 1.76 },
            { "script", 188, 1.81 },
            { "script", 296, 1.81 },
            { "script", 330, 1.74 },
        },
        gradient = PURPLE,
    },
    -- A sunburst behind a woven knot of seven points, with a vow written round it.
    {
        id = "oathbound",
        label = "Oathbound",
        class = "PALADIN",
        tree = 1,
        size = 4.6,
        turn = { sun = 140, knot = -75, script = 54 },
        layers = {
            { { "halo", "halo", "halo" }, nil, "glow", 0.2 },
            { { "sun-glow", "sun-glow", "sun-glow" }, "sun", "glow", 0.5 },
            { { "knot-glow", "knot-glow", "knot-glow" }, "knot", "bloom", 0.62, small = 0.5 },
            { { "script-glow", "script-glow", "script-glow" }, "script", "glow", 0.34, small = 0.26 },
            { { "sun", "sun-mid", "sun-small" }, "sun", "orbit", 0.8, small = 0.9, over = true },
            { { "script", "script-mid", "script-small" }, "script", "orbit", 0.62, small = 0.7, over = true },
            { { "knot", "knot-mid", "knot-small" }, "knot", "line", 1, over = true },
        },
        breathe = { 0.07, 6.5 },
        shimmer = { { 7, "hot", 0.6 }, { 6, "hot", 0.3 }, { 5, "warm", 0.3 } },
        wedge = { "wedge", 1, 9 },
        spark = { "spark", 0.17, 0.36 },
        places = {
            { "knot", 0, 1.96 },
            { "knot", 51.43, 1.96 },
            { "knot", 102.86, 1.96 },
            { "knot", 154.29, 1.96 },
            { "knot", 205.71, 1.96 },
            { "knot", 257.14, 1.96 },
            { "knot", 308.57, 1.96 },
            { "sun", 0, 2.24 },
            { "sun", 51.43, 2.24 },
            { "sun", 102.86, 2.24 },
            { "sun", 154.29, 2.24 },
            { "sun", 205.71, 2.24 },
            { "sun", 257.14, 2.24 },
            { "sun", 308.57, 2.24 },
            { "script", 0, 1.46 },
            { "script", 102.86, 1.46 },
            { "script", 205.71, 1.46 },
            { "script", 308.57, 1.46 },
        },
        gradient = {
            key = "vow",
            name = "Vow of gold",
            stops = {
                { 0.843, 0.627, 0.161 },
                { 0.984, 0.875, 0.541 },
                { 0.843, 0.627, 0.161 },
                { 0.843, 0.627, 0.161 },
                { 0.769, 0.337, 0.027 },
            },
        },
    },
    -- Wings that open round a rose of light, a prayer, and an eclipse that crosses them.
    {
        id = "vesper",
        label = "Vesper",
        class = "PRIEST",
        tree = 2,
        size = 5,
        turn = { wings = 150, rose = -96, script = 70, eclipse = -210 },
        layers = {
            { { "halo", "halo", "halo" }, nil, "glow", 0.12, veil = true },
            { { "rose-glow", "rose-glow", "rose-glow" }, "rose", "glow", 0.22 },
            { { "wings-glow", "wings-glow", "wings-glow" }, "wings", "glow", 1, veil = true },
            { { "rose", "rose-mid", "rose-small" }, "rose", "line", 0.55, small = 0.7, over = true },
            { { "wings", "wings-mid", "wings-small" }, "wings", "line", 0.35, over = true },
            { { "wings", "wings-mid", "wings-small" }, "wings", "line", 1, over = true, veil = true },
            { { "eclipse", "eclipse-mid", "eclipse-small" }, "eclipse", "line", 0.8, over = true },
            { { "script", "script-mid", "script-mid" }, "script", "line", 0.95, small = 0, over = true },
        },
        breathe = { 0.08, 8 },
        shimmer = { { 6, "hot", 0.65 }, { 4, "hot", 0.35 }, { 8, "hot", 0.4 } },
        wedge = { "wedge", 1, 13 },
        veil = { "veil", 1.3, -34 },
        spark = { "spark", 0.16, 0.38 },
        places = {
            { "wings", 0, 1.88 },
            { "wings", 120, 1.88 },
            { "wings", 240, 1.88 },
            { "wings", 60, 1.9 },
            { "wings", 180, 1.9 },
            { "wings", 300, 1.9 },
            { "wings", 33, 2.25 },
            { "wings", 87, 2.25 },
            { "wings", 153, 2.25 },
            { "wings", 207, 2.25 },
            { "wings", 273, 2.25 },
            { "wings", 327, 2.25 },
            { "rose", 0, 1.5 },
            { "rose", 90, 1.5 },
            { "rose", 210, 1.5 },
            { "rose", 300, 1.5 },
            { "eclipse", 180, 2.04 },
            { "eclipse", 0, 1.93 },
        },
        gradient = {
            key = "vesper",
            name = "Vesper light",
            stops = {
                { 0.973, 0.788, 0.235 },
                { 0.969, 0.447, 0.533 },
                { 0.827, 0.416, 0.898 },
                { 0.533, 0.298, 0.914 },
                { 0.42, 0.251, 0.855 },
            },
        },
    },
    -- Four swords over a forged braid, with cracks of heat.
    -- The veil also holds the blades' shadow, so it turns as they do.
    {
        id = "warrior",
        label = "Battle-forged",
        class = "WARRIOR",
        tree = 1,
        size = 4.4,
        turn = { blades = 80, braid = 150, slash = -46, cracks = -320 },
        layers = {
            { { "halo", "halo", "halo" }, nil, "glow", 0.2 },
            { { "cracks", "cracks", "cracks" }, "cracks", "warm", 0.8, small = 0.4, veil = true },
            { { "braid-glow", "braid-glow", "braid-glow" }, "braid", "glow", 0.65, small = 0.45, veil = true },
            { { "slash-glow", "slash-glow", "slash-glow" }, "slash", "glow", 0.6, small = 0.4, veil = true },
            { { "swords-glow", "swords-glow", "swords-glow" }, "blades", "glow", 0.9, small = 0.85 },
            { { "slash", "slash-mid", "slash-small" }, "slash", "line", 0.75, small = 0.6, veil = true },
            { { "braid", "braid-mid", "braid-small" }, "braid", "line", 1, small = 0.75, over = true, veil = true },
            { { "swords", "swords-mid", "swords-small" }, "blades", "line", 1, over = true },
        },
        breathe = { 0.1, 5 },
        shimmer = { { 7, "hot", 0.4 }, { 6, "hot", 0.3 }, { 8, "hot", 0.5 } },
        wedge = { "wedge", 1, 7 },
        veil = { "veil", 1, 80 },
        spark = { "spark", 0.2, 0.42 },
        places = {
            { "blades", 57.265, 2.164 },
            { "blades", 147.265, 2.164 },
            { "blades", 237.265, 2.164 },
            { "blades", 327.265, 2.164 },
            { "blades", 45, 1.655 },
            { "blades", 135, 1.655 },
            { "blades", 225, 1.655 },
            { "blades", 315, 1.655 },
            { "blades", 309.886, 1.825 },
            { "blades", 39.886, 1.825 },
            { "blades", 129.886, 1.825 },
            { "blades", 219.886, 1.825 },
            { "slash", 20, 1.8 },
            { "slash", 140, 1.8 },
            { "slash", 260, 1.8 },
            { "braid", 0, 1.81 },
            { "braid", 90, 1.81 },
            { "braid", 180, 1.81 },
            { "braid", 270, 1.81 },
        },
        gradient = {
            key = "forge",
            name = "Forge",
            stops = { -- V2: strawberry-50, scarlet-50, pumpkin-55, gold-55
                { 0.949, 0, 0 },
                { 1, 0.216, 0 },
                { 1, 0.49, 0.098 },
                { 1, 0.867, 0.098 },
            },
        },
    },
    -- Three pairs of crossed daggers over an iris of thin blades, in smoke.
    -- The veil also holds the blades' shadow, so it turns as they do.
    {
        id = "rogue",
        label = "Venom and Shadow",
        class = "ROGUE",
        tree = 1,
        size = 4.4,
        turn = { iris = -56, knives = 95, venom = -170, cipher = 140 },
        layers = {
            { { "smoke", "smoke", "smoke" }, "venom", "glow", 0.75, small = 0.5, over = true, veil = true },
            { { "iris-glow", "iris-glow", "iris-glow" }, "iris", "glow", 0.55, small = 0.3, veil = true },
            { { "venom-glow", "venom-glow", "venom-glow" }, "venom", "glow", 0.6, small = 0.4, veil = true },
            { { "daggers-glow", "daggers-glow", "daggers-glow-small" }, "knives", "glow", 0.75, small = 1 },
            { { "iris", "iris-mid", "iris-small" }, "iris", "line", 1, small = 0.4, over = true, veil = true },
            { { "cipher", "cipher-mid", "cipher-mid" }, "cipher", "line", 1, small = 0, over = true, veil = true },
            { { "venom", "venom-mid", "venom-small" }, "venom", "line", 1, small = 0.85, over = true, veil = true },
            { { "daggers", "daggers-mid", "daggers-small" }, "knives", "line", 1, over = true },
        },
        breathe = { 0.12, 7 },
        shimmer = { { 8, "hot", 0.55 }, { 5, "hot", 0.5 }, { 6, "hot", 0.6 } },
        wedge = { "wedge", 1, -10 },
        veil = { "veil", 1, 95 },
        spark = { "spark", 0.18, 0.36 },
        places = {
            { "knives", 8.343, 2.082 },
            { "knives", 128.343, 2.082 },
            { "knives", 248.343, 2.082 },
            { "venom", 85.691, 2.032 },
            { "venom", 152.696, 1.989 },
            { "venom", 240.454, 2.059 },
            { "venom", 314.953, 1.955 },
            { "iris", 104, 1.5 },
            { "iris", 206.857, 1.5 },
            { "iris", 309.714, 1.5 },
            { "iris", 52.571, 1.5 },
        },
        gradient = {
            key = "venom",
            name = "Venom",
            stops = { -- V2: slate-45, teal-40, meadow-50, lime-55
                { 0.373, 0.435, 0.561 },
                { 0.106, 0.639, 0.686 },
                { 0.18, 0.82, 0.608 },
                { 0.573, 0.824, 0.188 },
            },
        },
    },
    -- A knot of three vines, and antlers that cradle the moon.
    {
        id = "wildgrove",
        label = "Wildgrove",
        class = "DRUID",
        tree = 3,
        size = 4.5,
        turn = { knot = 75, antler = -110, seeds = -160 },
        layers = {
            { { "glow", "glow", "glow" }, nil, "glow", 0.2, veil = true },
            { { "antler-bloom", "antler-bloom", "antler-bloom" }, "antler", "bloom", 0.6, small = 0.4 },
            { { "knot-bloom", "knot-bloom", "knot-bloom" }, "knot", "bloom", 0.55, small = 0.35 },
            { { "seeds", "seeds-mid", "seeds-mid" }, "seeds", "orbit", 0.6, small = 0, veil = true },
            { { "antler", "antler-mid", "antler-small" }, "antler", "line", 0.9, small = 0.95, over = true },
            { { "knot", "knot-mid", "knot-small" }, "knot", "line", 0.92, small = 0.8, over = true },
            { { "antler", "antler-mid", "antler-small" }, "antler", "hot", 0.25, small = 0.3 },
        },
        breathe = { 0.05, 7 },
        shimmer = { { 6, "hot", 0.45 }, { 5, "hot", 0.4 }, { 3, "warm", 0.3 } },
        wedge = { "wedge", 1, 10 },
        veil = { "veil", 1, -34 },
        spark = { "spark", 0.15, 0.32 },
        places = {
            { "antler", 8.2, 2.131 },
            { "antler", 329.7, 2.144 },
            { "antler", 60, 1.99 },
            { "antler", 128.2, 2.135 },
            { "antler", 89.6, 2.134 },
            { "antler", 180, 1.99 },
            { "antler", 248.3, 2.135 },
            { "antler", 209.5, 2.152 },
            { "antler", 300, 1.99 },
            { "knot", 0, 1.653 },
            { "knot", 98.9, 1.594 },
            { "knot", 196.3, 1.636 },
            { "knot", 294.2, 1.616 },
        },
        gradient = {
            key = "wildgrove",
            name = "Wildgrove",
            stops = {
                { 0.573, 0.824, 0.188 },
                { 0.157, 0.839, 0.408 },
                { 0.969, 0.761, 0.129 },
            },
        },
    },
    -- Three drawn bows, with a wolf and a falcon of light.
    {
        id = "wildhunt",
        label = "Wild Hunt",
        class = "HUNTER",
        tree = 1,
        size = 4.5,
        turn = { beasts = 90, bows = -120, arrows = 55, sky = 240 },
        layers = {
            { { "glow", "glow", "glow" }, "sky", "glow", 0.4, veil = true },
            { { "bows-bloom", "bows-bloom", "bows-bloom" }, "bows", "bloom", 0.8, small = 0.55 },
            { { "beasts-bloom", "beasts-bloom", "beasts-bloom" }, "beasts", "bloom", 0.55, small = 0.25 },
            { { "arrows", "arrows-mid", "arrows-small" }, "arrows", "orbit", 0.6, small = 0.45, over = true },
            { { "beasts", "beasts-mid", "beasts-small" }, "beasts", "line", 0.88, small = 0.5, over = true },
            { { "bows", "bows-mid", "bows-small" }, "bows", "line", 0.95, over = true },
            { { "bows", "bows-mid", "bows-small" }, "bows", "hot", 0.28, small = 0.3 },
        },
        breathe = { 0.07, 7 },
        shimmer = { { 6, "hot", 0.4 }, { 5, "hot", 0.25 }, { 3, "warm", 0.1 } },
        wedge = { "wedge", 1, 9 },
        veil = { "veil", 1, -40 },
        spark = { "spark", 0.15, 0.34 },
        places = {
            { "beasts", 14.3, 2.156 },
            { "beasts", 88, 1.98 },
            { "beasts", 119.5, 2.109 },
            { "beasts", 221, 1.6 },
            { "bows", 0, 2.161 },
            { "bows", 46.3, 1.85 },
            { "arrows", 23.8, 2.016 },
            { "bows", 120.1, 2.162 },
            { "bows", 166.3, 1.85 },
            { "arrows", 143.9, 2.013 },
            { "bows", 239.9, 2.162 },
            { "bows", 286.3, 1.85 },
            { "arrows", 264, 2.011 },
        },
        gradient = {
            key = "wildhunt",
            name = "Wild Hunt",
            stops = {
                { 0.573, 0.824, 0.188 },
                { 0.18, 0.82, 0.608 },
                { 0.118, 0.443, 0.961 },
            },
        },
    },
    -- Lightning over waves and wind.
    {
        id = "stormcall",
        label = "Stormcall",
        class = "SHAMAN",
        tree = 1,
        size = 4.5,
        turn = { bolts = -70, water = 60, air = 130 },
        layers = {
            { { "glow", "glow", "glow" }, nil, "glow", 0.26, veil = true },
            { { "water-bloom", "water-bloom", "water-bloom" }, "water", "bloom", 0.55, small = 0.4 },
            { { "bolts-bloom", "bolts-bloom", "bolts-bloom" }, "bolts", "bloom", 0.65, small = 0.5 },
            { { "air", "air-mid", "air-small" }, "air", "line", 0.55, small = 0.5, over = true },
            { { "water", "water-mid", "water-small" }, "water", "line", 0.95, small = 0.95, over = true },
            { { "forks", "forks-mid", "forks-mid" }, "bolts", "line", 0.9, small = 0, veil = true },
            { { "bolts", "bolts-mid", "bolts-small" }, "bolts", "hot", 0.95, small = 0.95 },
        },
        breathe = { 0.07, 5 },
        shimmer = { { 7, "hot", 0.5 }, { 5, "hot", 0.5 }, { 3, "warm", 0.4 } },
        wedge = { "wedge", 1, 7 },
        veil = { "veil", 1, 17 },
        spark = { "spark", 0.16, 0.36 },
        places = {
            { "bolts", 0, 2.08 },
            { "bolts", 66, 1.24 },
            { "bolts", 10.8, 1.922 },
            { "bolts", 120, 2.08 },
            { "bolts", 186, 1.24 },
            { "bolts", 132.1, 2.001 },
            { "bolts", 240, 2.08 },
            { "bolts", 306, 1.24 },
            { "bolts", 251.9, 2.012 },
            { "water", 62.2, 1.98 },
            { "water", 129.9, 1.845 },
            { "water", 203.7, 1.943 },
            { "water", 266.9, 1.82 },
            { "water", 339.7, 1.943 },
        },
        gradient = {
            key = "elements",
            name = "Five Elements",
            stops = {
                { 0.118, 0.443, 0.961 },
                { 0.106, 1, 0.914 },
                { 0.157, 0.839, 0.408 },
                { 0.969, 0.761, 0.129 },
                { 1, 0.302, 0.098 },
            },
        },
    },
}

-- The narrow version of a design: the same drawings with their radii pressed together (scripts/circles/narrow.ts, which
-- has the same two numbers). In portrait radii: nothing inside HOLE moves, and what lies outside it keeps SQUEEZE of
-- its distance from it. So the hole stays as wide, and the outer edge comes closer.
local HOLE, SQUEEZE = 1.1, 0.56
local function pressed(r)
    return r <= HOLE and r or HOLE + (r - HOLE) * SQUEEZE
end

--- The narrow version of a design: a design of its own, with the same colors, turns and strengths. Its art is in
--- pictures of its own, <id>-narrow-<art>.png, one for all but small portraits and one for those. The soft wedge, the
--- veil and the spark are the full version's, narrow.full.
function ns.NarrowCircle(design)
    local narrow = {}
    for key, value in pairs(design) do
        narrow[key] = value
    end
    narrow.id, narrow.size = design.id .. "-narrow", 2 * pressed(design.size / 2)
    narrow.full = design
    narrow.layers, narrow.places = {}, {}
    for i, layer in ipairs(design.layers) do
        local own = {}
        for key, value in pairs(layer) do
            own[key] = value
        end
        local large, small = layer[1][1], layer[1][3]
        small = string.find(small, "%-small$") and small or large
        own[1] = { large, large, small, small }
        narrow.layers[i] = own
    end
    for i, place in ipairs(design.places) do
        narrow.places[i] = { place[1], place[2], pressed(place[3]) }
    end
    return narrow
end
