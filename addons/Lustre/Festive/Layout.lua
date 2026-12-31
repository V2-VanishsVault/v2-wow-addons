-- Written by scripts/festive-textures.ts: do not edit. Where things are in the pictures of Textures/festive/, in
-- pixels from the upper left of a strip or cell. A light: x, y, how wide it glows, red, green, blue, and how tall its
-- flame is, if one burns there. A bulb: x, y, the radius of its glass, its column in lamps.png, and 1 for a drop.
local _, ns = ...
if not ns.me then
    return
end

ns.FestiveLayout = {
    topEdge = 26,
    lowEdge = 5,
    swags = 4,
    sag = 15,
    cluster = { 46, 74 },
    knot = { 28, 32 },
    hang = { 32, 3 },
    lamp = 9,
    lights = {
        winterveil = {},
        hallowsend = {
            cluster = {
                { 16, 33, 34, 1, 0.694, 0.29, 19 },
                { 91, 43, 30, 1, 0.694, 0.29, 17 },
                { 55, 64, 64, 1, 0.541, 0.118 },
            },
            knot = {
                { 28, 27, 38, 1, 0.541, 0.118 },
            },
        },
        lunar = {
            low = {
                { 32, 32, 34, 1, 0.478, 0.227 },
                { 96, 32, 34, 1, 0.478, 0.227 },
                { 160, 32, 34, 1, 0.478, 0.227 },
                { 224, 32, 34, 1, 0.478, 0.227 },
            },
            cluster = {
                { 40, 93, 56, 1, 0.478, 0.227 },
            },
            hang1 = {
                { 32, 26, 50, 1, 0.478, 0.227 },
            },
        },
        love = {},
        noblegarden = {},
        midsummer = {
            low = {
                { 32, 31, 36, 1, 0.627, 0.227 },
                { 96, 31, 36, 1, 0.627, 0.227 },
                { 160, 31, 36, 1, 0.627, 0.227 },
                { 224, 31, 36, 1, 0.627, 0.227 },
            },
            cluster = {
                { 43.5, 14, 66, 1, 0.604, 0.208, 36 },
            },
            hang1 = {
                { 32, 28, 34, 1, 0.541, 0.165 },
            },
        },
        brewfest = {},
        harvest = {},
    },
    bulbs = {
        winterveil = {
            top = {
                { 10, 19, 4.6, 1, 0 },
                { 41, 33, 4.6, 0, 0 },
                { 77, 19, 4.6, 3, 0 },
                { 93, 33, 4.6, 2, 0 },
                { 125, 19, 4.6, 1, 0 },
                { 165, 33, 4.6, 0, 0 },
                { 206, 19, 4.6, 3, 0 },
                { 219, 33, 4.6, 2, 0 },
                { 248, 19, 4.6, 1, 0 },
            },
            low = {
                { 16.64, 28.544, 5, 0, 1 },
                { 47.36, 28.544, 5, 1, 1 },
                { 80.64, 28.544, 5, 2, 1 },
                { 111.36, 28.544, 5, 3, 1 },
                { 144.64, 28.544, 5, 0, 1 },
                { 175.36, 28.544, 5, 1, 1 },
                { 208.64, 28.544, 5, 2, 1 },
                { 239.36, 28.544, 5, 3, 1 },
            },
        },
    },
}
