-- Data/Gradients.lua and Gradients.lua: the single gradients are data for our own page and never go in
-- DaylightUI's Accent color menu; the palettes go through an internal list that may be missing or
-- broken; loading writes none of the player's settings. The page is in gradient_page_spec.lua.
local Daylight = dofile("tests/stubs/daylightui.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$" } }

local function boot(opts, before)
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    if before then
        before(dui)
    end
    return session:load("Lustre"), dui
end

local function isColor(c)
    if #c ~= 3 then
        return false
    end
    for i = 1, 3 do
        if type(c[i]) ~= "number" or c[i] < 0 or c[i] > 1 then
            return false
        end
    end
    return true
end

describe("Data/Palette.lua", function()
    it("holds 19 hex steps for every family", function()
        local palette = boot().Palette
        assert.equals(19, #palette.steps)
        assert.equals("05", palette.steps[1])
        assert.equals("95", palette.steps[19])
        assert.truthy(#palette.families > 20)
        for _, family in ipairs(palette.families) do
            local row = palette.hex[family.name]
            assert.equals(19, #row)
            for _, hex in ipairs(row) do
                assert.truthy(string.find(hex, "^%x%x%x%x%x%x$"), hex)
            end
        end
        assert.equals("ffffff", palette.white)
        assert.equals("000000", palette.black)
    end)
end)

describe("Gradients.lua", function()
    it("has 30 gradients of three to five colors, and adds none to the Accent color menu", function()
        local ns, dui = boot()
        assert.equals(30, #ns.GradientData.gradients)
        for _, gradient in ipairs(ns.GradientData.gradients) do
            assert.truthy(#gradient.stops >= 3 and #gradient.stops <= 5, gradient.key)
            for _, stop in ipairs(gradient.stops) do
                assert.truthy(isColor(stop), gradient.key)
            end
        end
        assert.equals(0, #dui.fake.byMethod("AddAccent"))
        assert.equals(0, #dui.fake.chat)
    end)

    it("registers every palette at file load, with a dark and a light color per key", function()
        local ns, dui = boot()
        assert.equals(false, dui.fake.loggedIn)
        assert.equals(#ns.GradientData.palettes, #dui.fake.paletteOrder)
        assert.equals("V2 Colors", dui.fake.palettes["lustre-v2"].label)
        for id, palette in pairs(dui.fake.palettes) do
            assert.truthy(string.find(id, "^lustre%-"), id)
            for _, key in ipairs({ "HOSTILE", "MANA", "PALADIN", "THREAT_ON", "CAST_LOCKED", "REP_8" }) do
                assert.truthy(isColor(palette.set[key].lo), id .. " " .. key)
                assert.truthy(isColor(palette.set[key].hi), id .. " " .. key)
            end
        end
        assert.equals(nil, ns.gradientsError)
    end)

    it("never touches the player's own gradient settings", function()
        local _, dui = boot({ general = { gradients = { palette = "lustre-v2", colors = { MANA = "mine" } } } })
        dui.fake.login()
        assert.equals("lustre-v2", dui.fake.general.gradients.palette)
        assert.equals("mine", dui.fake.general.gradients.colors.MANA)
        assert.equals(0, #dui.fake.writes)
    end)

    it("keeps a reason when the palette list is missing", function()
        local ns = boot({ noGradients = true })
        assert.truthy(string.find(ns.gradientsError, "RegisterPalette", 1, true))
    end)

    it("keeps a reason and raises nothing when registering a palette fails", function()
        local tries = 0
        local ns = boot(nil, function(fake)
            fake.Gradients.RegisterPalette = function()
                tries = tries + 1
                error("changed", 0)
            end
        end)
        assert.equals(1, tries)
        assert.equals("changed", ns.gradientsError)
    end)
end)
