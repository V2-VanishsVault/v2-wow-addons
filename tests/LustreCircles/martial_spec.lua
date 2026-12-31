-- The circles of Designs/Martial.lua, held against what Lustre's Circles.lua can draw, and against their own story:
-- what stands still, what falls, what crosses.
local KINDS = { glow = true, line = true, orbit = true, bloom = true, warm = true, hot = true }
local TREES = {
    pyre = { "MAGE", 2 },
    glacier = { "MAGE", 3 },
    cinderfall = { "WARLOCK", 3 },
    bloodrage = { "WARRIOR", 2 },
    bulwark = { "WARRIOR", 3 },
    riposte = { "ROGUE", 2 },
    nightfall = { "ROGUE", 3 },
    aegis = { "PALADIN", 2 },
    verdict = { "PALADIN", 3 },
    concord = { "PRIEST", 1 },
}

local function load(before)
    local pack = { designs = before or {} }
    assert(loadfile("addons/LustreCircles/Designs/Martial.lua"))("LustreCircles", pack)
    return pack.designs
end

local function byId()
    local out = {}
    for _, design in ipairs(load()) do
        out[design.id] = design
    end
    return out
end

describe("LustreCircles: the martial circles", function()
    it("appends ten circles, each for its tree, and keeps what is there", function()
        local designs = load({ { id = "other" } })
        assert.equals("other", designs[1].id)
        assert.equals(11, #designs)
        for i = 2, #designs do
            local want = assert(TREES[designs[i].id], designs[i].id)
            assert.equals(want[1] .. want[2], designs[i].class .. designs[i].tree)
        end
    end)

    it("stays within eight layers and three masks, with kinds of color that Lustre knows", function()
        for _, design in ipairs(load()) do
            assert.is_true(#design.layers <= 8, design.id)
            for _, layer in ipairs(design.layers) do
                assert.equals(3, #layer[1], design.id)
                assert.is_true(layer[2] == nil or design.turn[layer[2]] ~= nil, design.id)
                assert.is_true(KINDS[layer[3]] == true, design.id)
                assert.is_true(layer[4] > 0 and layer[4] <= 1, design.id)
                -- The art and one veil: with the shimmer's wedge that makes three.
                local veil = layer.veil == true and design.veil or layer.veil
                assert.is_true(not layer.veil or type(veil) == "table" and veil[2] >= 1, design.id)
            end
            for _, bright in ipairs(design.shimmer) do
                assert.is_true(design.layers[bright[1]] ~= nil and KINDS[bright[2]] == true, design.id)
            end
            for _, alpha in ipairs({ design.layers[1][4], design.layers[1].small or design.layers[1][4] }) do
                assert.is_true(alpha - design.breathe[1] >= 0 and alpha + design.breathe[1] <= 1, design.id)
            end
        end
    end)

    it("lights its sparks on things that turn, at more places than the most sparks", function()
        for _, design in ipairs(load()) do
            assert.is_true(#design.places > 8, design.id)
            for _, place in ipairs(design.places) do
                assert.is_true(design.turn[place[1]] ~= nil, design.id)
                assert.is_true(place[3] > 1 and place[3] < design.size / 2, design.id)
            end
        end
    end)

    it("takes every color from the V2 palette, with a light for each deep one", function()
        local ns, known = {}, {}
        assert(loadfile("addons/Lustre/Data/Palette.lua"))("Lustre", ns)
        for _, steps in pairs(ns.Palette.hex) do
            for _, hex in ipairs(steps) do
                known[hex] = true
            end
        end
        for _, design in ipairs(load()) do
            local gradient = design.gradient
            assert.equals(design.id, gradient.key)
            assert.equals(#gradient.stops, #gradient.line, design.id)
            for _, list in ipairs({ gradient.stops, gradient.line }) do
                for _, c in ipairs(list) do
                    local text = string.format("%02x%02x%02x", c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5)
                    assert.is_true(known[text] == true, design.id .. " " .. text)
                end
            end
        end
    end)

    it("moves each circle as its story says", function()
        local all = byId()
        assert.is_true(all.pyre.spark.rise > 0) -- embers rise
        assert.is_true(all.glacier.spark.rise < 0) -- flakes fall
        for _, layer in ipairs(all.bulwark.layers) do -- the whole shield, in every layer but the light behind it
            assert.is_true(layer[1][1] == "halo" or math.abs(all.bulwark.turn[layer[2]]) <= 75)
        end
        assert.equals(0, all.riposte.turn.sabre + all.riposte.turn.parry) -- they cross and part
        for id, art in pairs({ nightfall = "hood", verdict = "balance" }) do
            local found = false
            for _, layer in ipairs(all[id].layers) do
                if layer[1][1] == art then
                    found = true
                    assert.is_nil(layer[2]) -- upright
                end
            end
            assert.is_true(found, id)
        end
    end)
end)
