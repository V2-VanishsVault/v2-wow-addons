-- The circles of Designs/Wild.lua, held against what Lustre's Circles.lua can draw: at most eight layers, three masks
-- on a texture (the art, the wedge and a veil), known kinds of color, and sparks on things that turn.
local LAYERS = 8
local KINDS = { glow = true, line = true, orbit = true, bloom = true, warm = true, hot = true }
local TREES = {
    umbra = { "PRIEST", 3 },
    moonwheel = { "DRUID", 1 },
    fangandclaw = { "DRUID", 2 },
    deadeye = { "HUNTER", 2 },
    snare = { "HUNTER", 3 },
    windfury = { "SHAMAN", 2 },
    tidecaller = { "SHAMAN", 3 },
}

local function load()
    local pack = { designs = {} }
    assert(loadfile("addons/LustreCircles/Designs/Wild.lua"))("LustreCircles", pack)
    return pack.designs
end

local function each(fn)
    for _, design in ipairs(load()) do
        fn(design)
    end
end

describe("LustreCircles: the wild circles", function()
    it("appends seven circles, each for its tree", function()
        local seen = 0
        each(function(design)
            local want = TREES[design.id]
            assert.is_true(want ~= nil, tostring(design.id))
            assert.are.equal(want[1], design.class)
            assert.are.equal(want[2], design.tree)
            seen = seen + 1
        end)
        assert.are.equal(7, seen)
    end)

    it("keeps what another file of the pack has put there", function()
        local pack = { designs = { { id = "other" } } }
        assert(loadfile("addons/LustreCircles/Designs/Wild.lua"))("LustreCircles", pack)
        assert.are.equal("other", pack.designs[1].id)
        assert.are.equal(8, #pack.designs)
    end)

    it("stays within the layers and masks a circle may have", function()
        each(function(design)
            assert.is_true(#design.layers <= LAYERS, design.id)
            for _, layer in ipairs(design.layers) do
                assert.is_true(#layer[1] == 3 or #layer[1] == 4, design.id)
                assert.is_true(layer[2] == nil or design.turn[layer[2]] ~= nil, design.id)
                assert.is_true(KINDS[layer[3]] == true, design.id)
                assert.is_true(layer[4] > 0 and layer[4] <= 1, design.id)
                local veil = layer.veil == true and design.veil or layer.veil
                assert.is_true(not layer.veil or type(veil) == "table" and veil[2] >= 1, design.id)
            end
            for _, bright in ipairs(design.shimmer) do
                assert.is_true(design.layers[bright[1]] ~= nil and KINDS[bright[2]] == true, design.id)
            end
        end)
    end)

    it("breathes without going past full or below nothing", function()
        each(function(design)
            local alpha = design.layers[1][4]
            assert.is_true(alpha - design.breathe[1] >= 0 and alpha + design.breathe[1] <= 1, design.id)
        end)
    end)

    it("lights its sparks on things that turn, more places than the most sparks", function()
        each(function(design)
            assert.is_true(#design.places > 8, design.id)
            for _, place in ipairs(design.places) do
                assert.is_true(design.turn[place[1]] ~= nil, design.id)
                assert.is_true(place[3] > 1 and place[3] < design.size / 2, design.id)
            end
        end)
    end)

    it("has a line color for each color, all of them steps of the V2 palette", function()
        local ns, known = {}, {}
        assert(loadfile("addons/Lustre/Data/Palette.lua"))("Lustre", ns)
        for _, steps in pairs(ns.Palette.hex) do
            for _, hex in ipairs(steps) do
                known[hex] = true
            end
        end
        local function hexOf(c)
            return string.format("%02x%02x%02x", c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5)
        end
        each(function(design)
            local gradient = design.gradient
            assert.are.equal(#gradient.stops, #gradient.line)
            assert.is_true(#gradient.stops >= 2 and #gradient.stops <= 5, design.id)
            for i, stop in ipairs(gradient.stops) do
                assert.is_true(known[hexOf(stop)] == true, design.id .. " " .. hexOf(stop))
                assert.is_true(known[hexOf(gradient.line[i])] == true, design.id .. " " .. hexOf(gradient.line[i]))
            end
        end)
    end)
end)
