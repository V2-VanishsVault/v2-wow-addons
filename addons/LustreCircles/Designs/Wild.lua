-- Seven circles of the pack: Umbra, Moonwheel, Fang and Claw, Deadeye, Snare, Windfury and Tidecaller. Plain data, no
-- game call. The fields are those of Lustre's CircleDesigns.lua, plus tree: the talent tree in the game's order, 1 to
-- 3. scripts/circles/pack-b.ts draws the art. An id is saved in the player's settings: never change one.
--
-- "body" art is the shape under the lines, drawn over the world in the gradient's own deep color, so steel, shells and
-- moons stand out on snow too. The lines on it are light.
local _, ns = ...
local designs = ns.designs

local function hex(text)
    local n = tonumber(text, 16)
    return { math.floor(n / 65536) / 255, math.floor(n / 256) % 256 / 255, n % 256 / 255 }
end
-- Pairs of colors from top to bottom: the body, and the line on it. All are steps of V2 families.
local function gradient(key, name, ...)
    local out = { key = key, name = name, stops = {}, line = {} }
    for i, pair in ipairs({ ... }) do
        out.stops[i], out.line[i] = hex(pair[1]), hex(pair[2])
    end
    return out
end
-- The cuts of a layer: large, middle, small. Without a middle cut the large one serves.
local function cuts(art, middle)
    return { art, middle and art .. "-mid" or art, art .. "-small" }
end
local function one(art)
    return { art, art, art }
end

-- A black sun: the light stands outside the rim, tendrils curl into the dark and withdraw.
designs[#designs + 1] = {
    id = "umbra",
    label = "Umbra",
    class = "PRIEST",
    tree = 3,
    size = 4.5,
    turn = { corona = 190, counter = -130, tendrils = -96, rims = 240 },
    layers = {
        { one("halo"), nil, "warm", 0.62 },
        { one("body"), "rims", "glow", 0.9, over = true },
        { cuts("corona", true), "corona", "line", 0.85, over = true },
        { cuts("corona", true), "counter", "warm", 0.5, small = 0.3, veil = true },
        { cuts("tendrils", true), "tendrils", "line", 0.3, small = 0.5, over = true },
        { cuts("tendrils", true), "tendrils", "line", 0.95, over = true, veil = true },
        { cuts("rims", true), "rims", "hot", 1, over = true },
    },
    breathe = { 0.12, 7 },
    shimmer = { { 3, "hot", 0.5 }, { 6, "hot", 0.4 }, { 7, "hot", 0.4 } },
    wedge = { "wedge", 1, 12 },
    veil = { "veil", 1.15, -38 },
    spark = { "spark", 0.14, 0.3 },
    places = {
        { "rims", 38, 1.75 },
        { "corona", 20, 1.95 },
        { "corona", 75, 1.9 },
        { "corona", 130, 1.95 },
        { "corona", 190, 1.9 },
        { "corona", 245, 1.95 },
        { "corona", 310, 1.9 },
        { "tendrils", 50, 1.3 },
        { "tendrils", 140, 1.3 },
        { "tendrils", 230, 1.3 },
        { "tendrils", 320, 1.3 },
    },
    gradient = gradient(
        "umbra",
        "Umbra",
        { "210f4f", "b19aec" }, -- violet 20 and 75
        { "260a54", "a87cef" }, -- purple 20 and 70
        { "05010c", "884ce9" } -- purple 05 and 60
    ),
}

-- The phases of the moon over the rays of the sun.
designs[#designs + 1] = {
    id = "moonwheel",
    label = "Moonwheel",
    class = "DRUID",
    tree = 1,
    size = 4.5,
    turn = { moons = 120, sun = -170, stars = -280 },
    layers = {
        { one("halo"), nil, "warm", 0.3 },
        { cuts("sun", true), "sun", "orbit", 0.8, small = 0.7, over = true },
        { one("stars"), "stars", "line", 0.85, small = 0, over = true },
        { one("moons-bloom"), "moons", "bloom", 0.6, small = 0.4 },
        { one("body"), "moons", "glow", 1, over = true },
        { cuts("moons", true), "moons", "line", 1, over = true },
    },
    breathe = { 0.08, 8 },
    shimmer = { { 6, "hot", 0.35 }, { 2, "hot", 0.45 }, { 3, "hot", 0.8 } },
    wedge = { "wedge", 1, 11 },
    spark = { "spark", 0.15, 0.32 },
    places = {
        { "stars", 21, 1.62 },
        { "stars", 62, 2.02 },
        { "stars", 108, 1.8 },
        { "stars", 140, 1.62 },
        { "stars", 197, 1.86 },
        { "stars", 226, 1.78 },
        { "stars", 306, 1.52 },
        { "stars", 335, 2.08 },
        { "sun", 11.25, 2.17 },
        { "sun", 101.25, 2.17 },
        { "sun", 191.25, 2.17 },
        { "sun", 281.25, 2.17 },
    },
    gradient = gradient(
        "moonwheel",
        "Moonwheel",
        { "202074", "cacaf1" }, -- royal 30 and 85
        { "065072", "c0e8fb" }, -- sky 25 and 85
        { "4a566e", "e0e4eb" } -- slate 35 and 90
    ),
}

local CLAWS = { "claws", "claws-mid", "claws-small", "claws-tiny" }
-- Three strikes of a paw, four gashes each, and a cat's eye stay where they are; the teeth go round inside.
designs[#designs + 1] = {
    id = "fangandclaw",
    label = "Fang and Claw",
    class = "DRUID",
    tree = 2,
    size = 4.5,
    turn = { teeth = 85, embers = -150 },
    layers = {
        { one("halo"), nil, "warm", 0.5 },
        { one("body"), nil, "glow", 0.85, small = 0.9, over = true },
        { one("claws-bloom"), nil, "bloom", 0.55, small = 0.35 },
        { cuts("teeth", true), "teeth", "line", 0.92, over = true },
        { CLAWS, nil, "line", 1, over = true },
        { CLAWS, nil, "hot", 0.5, small = 0.25, veil = true },
    },
    breathe = { 0.2, 5 },
    shimmer = { { 5, "hot", 0.7 }, { 4, "hot", 0.35 } },
    wedge = { "wedge", 1, 5 },
    veil = { "veil", 1.15, -21 },
    spark = { "spark", 0.13, 0.28 },
    places = {
        { "embers", 15, 1.7 },
        { "embers", 60, 1.9 },
        { "embers", 105, 1.6 },
        { "embers", 150, 1.95 },
        { "embers", 195, 1.7 },
        { "embers", 240, 1.9 },
        { "embers", 285, 1.6 },
        { "embers", 330, 1.95 },
        { "teeth", 0, 1.07 },
        { "teeth", 90, 1.07 },
        { "teeth", 180, 1.07 },
        { "teeth", 270, 1.07 },
    },
    gradient = gradient(
        "fangandclaw",
        "Fang and Claw",
        { "904003", "ffb066" }, -- pumpkin 30 and 70
        { "664c13", "ecd299" }, -- chestnut 25 and 75
        { "39470c", "adb987" } -- olive 30 and 75
    ),
}

-- A target, a lens of blades, and an arrow through both.
designs[#designs + 1] = {
    id = "deadeye",
    label = "Deadeye",
    class = "HUNTER",
    tree = 2,
    size = 4.5,
    turn = { arrow = 150, scale = -200, lens = 64, close = -90 },
    layers = {
        { one("halo"), nil, "warm", 0.34 },
        { cuts("lens"), "lens", "orbit", 0.75, over = true },
        { cuts("lens"), "close", "line", 0.55, small = 0, veil = true },
        { cuts("scale", true), "scale", "orbit", 1, over = true },
        { one("arrow-bloom"), "arrow", "bloom", 0.6, small = 0.4 },
        { one("body"), "arrow", "glow", 0.95, over = true },
        { cuts("arrow", true), "arrow", "hot", 1, over = true },
    },
    breathe = { 0.08, 6 },
    shimmer = { { 7, "hot", 0.5 }, { 4, "hot", 0.6 }, { 2, "hot", 0.35 } },
    wedge = { "wedge", 1, 8 },
    veil = { "veil", 1.15, -27 },
    spark = { "spark", 0.15, 0.36 },
    places = {
        { "arrow", 42, 2.17 },
        { "arrow", 48, 1.71 },
        { "arrow", 36, 1.71 },
        { "scale", 0, 2.0 },
        { "scale", 90, 2.0 },
        { "scale", 180, 2.0 },
        { "scale", 270, 2.0 },
        { "scale", 45, 1.6 },
        { "scale", 135, 1.6 },
        { "scale", 225, 1.6 },
        { "scale", 315, 1.6 },
        { "lens", 0, 1.4 },
        { "lens", 120, 1.4 },
        { "lens", 240, 1.4 },
    },
    gradient = gradient(
        "deadeye",
        "Deadeye",
        { "065072", "a6dffa" }, -- sky 25 and 80
        { "063887", "9fc2fb" }, -- azure 30 and 80
        { "48484c", "eaeaeb" } -- neutral 30 and 90
    ),
}

-- A steel trap as the rim, a tied rope and thorns inside. The narrow wedge is the glint along the teeth.
designs[#designs + 1] = {
    id = "snare",
    label = "Snare",
    class = "HUNTER",
    tree = 3,
    size = 4.5,
    turn = { trap = 180, rope = -110 },
    layers = {
        { one("halo"), nil, "warm", 0.26 },
        { cuts("rope", true), "rope", "orbit", 0.85, small = 0.7, over = true },
        { one("trap-bloom"), "trap", "bloom", 0.4, small = 0.25 },
        { one("body"), "trap", "glow", 0.95, over = true },
        { cuts("trap", true), "trap", "line", 1, over = true },
    },
    breathe = { 0.06, 7 },
    shimmer = { { 5, "hot", 1 }, { 3, "hot", 0.8 }, { 2, "hot", 0.3 } },
    wedge = { "wedge", 1, 5.5 },
    spark = { "spark", 0.14, 0.32 },
    places = {
        { "trap", 0, 1.45 },
        { "trap", 38, 1.45 },
        { "trap", 322, 1.45 },
        { "trap", 142, 1.45 },
        { "trap", 180, 1.45 },
        { "trap", 218, 1.45 },
        { "trap", 90, 1.86 },
        { "trap", 270, 1.86 },
        { "trap", 45, 1.88 },
        { "trap", 135, 1.88 },
        { "trap", 225, 1.88 },
        { "trap", 315, 1.88 },
    },
    gradient = gradient(
        "snare",
        "Snare",
        { "39470c", "cdd5b7" }, -- olive 30 and 85
        { "4f3b0f", "ecd299" }, -- chestnut 20 and 75
        { "755903", "fad871" } -- amber 25 and 70
    ),
}

-- Two maces that follow each other through the wind. Lightning winds round them and strikes in bursts of three.
designs[#designs + 1] = {
    id = "windfury",
    label = "Windfury",
    class = "SHAMAN",
    tree = 2,
    size = 4.5,
    turn = { maces = 75, wind = 52, bursts = -34 },
    layers = {
        { one("halo"), nil, "warm", 0.3 },
        { cuts("wind", true), "wind", "orbit", 0.8, small = 0.45, over = true },
        { one("bursts"), "bursts", "hot", 0.95, small = 0.5, veil = { "veil", 1.15, -7 } },
        { one("maces-bloom"), "maces", "bloom", 0.45, small = 0.3 },
        { one("body"), "maces", "glow", 1, over = true },
        { cuts("maces", true), "maces", "line", 1, over = true },
        { one("bolts-bloom"), "maces", "warm", 0.5, small = 0.35 },
        { cuts("bolts"), "maces", "hot", 1, over = true },
    },
    breathe = { 0.08, 4 },
    shimmer = { { 6, "hot", 0.3 }, { 2, "hot", 0.5 }, { 7, "hot", 0.5 } },
    wedge = { "wedge", 1, 6 },
    veil = { "veil", 1.15, -7 },
    spark = { "spark", 0.15, 0.36 },
    places = {
        { "maces", 46.5, 2.15 },
        { "maces", 226.5, 2.15 },
        { "maces", 29.8, 2.05 },
        { "maces", 209.8, 2.05 },
        { "maces", 316, 2.0 },
        { "maces", 136, 2.0 },
        { "wind", 20, 1.72 },
        { "wind", 140, 1.72 },
        { "wind", 260, 1.72 },
        { "bursts", 60, 2.08 },
        { "bursts", 180, 2.08 },
        { "bursts", 300, 2.08 },
    },
    gradient = gradient(
        "windfury",
        "Windfury",
        { "283886", "b7bfe9" }, -- cobalt 35 and 80
        { "0f6269", "96e8ef" }, -- teal 25 and 75
        { "8e6c05", "fbdf8a" } -- amber 30 and 75
    ),
}

-- Standing water with waves that travel both ways, shells on its rim, and drops that rise.
designs[#designs + 1] = {
    id = "tidecaller",
    label = "Tidecaller",
    class = "SHAMAN",
    tree = 3,
    size = 4.5,
    turn = { waves = 66, back = -105, net = 140, shells = -190, drops = 90 },
    layers = {
        { one("halo"), nil, "warm", 0.26 },
        { one("water-body"), "net", "glow", 0.6, over = true },
        { cuts("net"), "net", "orbit", 0.7, small = 0.35, veil = true },
        { cuts("waves", true), "back", "bloom", 0.7, small = 0, veil = true },
        { cuts("waves", true), "waves", "line", 0.95, over = true },
        { one("drops"), "drops", "hot", 0.9, small = 0, over = true },
        { one("body"), "shells", "glow", 1, over = true },
        { cuts("shells", true), "shells", "line", 1, over = true },
    },
    breathe = { 0.08, 8 },
    shimmer = { { 5, "hot", 0.6 }, { 8, "hot", 0.4 }, { 3, "hot", 0.6 } },
    wedge = { "wedge", 1, 9 },
    veil = { "veil", 1.15, 31 },
    spark = { "drop", 0.12, 0.22, rise = 0.4 },
    places = {
        { "waves", 20, 1.7 },
        { "waves", 53, 1.6 },
        { "waves", 85, 1.7 },
        { "waves", 118, 1.6 },
        { "waves", 151, 1.7 },
        { "waves", 184, 1.6 },
        { "waves", 216, 1.7 },
        { "waves", 249, 1.6 },
        { "waves", 282, 1.7 },
        { "waves", 315, 1.6 },
        { "waves", 347, 1.7 },
    },
    gradient = gradient(
        "tidecaller",
        "Tidecaller",
        { "005e55", "a0fff6" }, -- turquoise 20 and 80
        { "0b4c52", "96e8ef" }, -- teal 20 and 75
        { "156349", "b2eeda" } -- meadow 25 and 80
    ),
}
