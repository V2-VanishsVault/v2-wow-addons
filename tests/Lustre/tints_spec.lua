-- Tints.lua: the saved color words, the strip and the color menu.
local Daylight = dofile("tests/stubs/daylightui.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$" } }

local function boot(opts)
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    return session:load("Lustre"), dui, session
end

local BLUE, RED, GREEN = { 0, 0, 1 }, { 1, 0, 0 }, { 0, 1, 0 }

describe("Tints", function()
    it("reads a palette shade, a gradient and the accent", function()
        local ns = boot({ general = { accentStops = { BLUE, RED, GREEN } } })
        local azure = ns.Tints.Stops("color:azure:50")
        assert.equals(1, #azure)
        assert.equals(
            ns.Palette.hex.azure[10],
            string.format("%02x%02x%02x", azure[1][1] * 255 + 0.5, azure[1][2] * 255 + 0.5, azure[1][3] * 255 + 0.5)
        )
        local gradient = ns.GradientData.gradients[1]
        assert.equals(gradient.stops, ns.Tints.Stops("gradient:" .. gradient.key))
        assert.equals(3, #ns.Tints.Stops("accent"))
    end)

    it("falls back to the one accent color when DaylightUI's internals are gone or raise an error", function()
        assert.equals(1, #boot({ noStyle = true }).Tints.Stops("accent"))
        local ns, dui = boot()
        dui.Style.AccentPair = function()
            error("changed")
        end
        assert.equals(0.9, ns.Tints.Accent()[1][1])
    end)

    it("knows no other word, and shows the accent for it", function()
        local ns = boot()
        for _, word in ipairs({ "daylight", "color:nope:50", "color:azure:51", "gradient:nope", "", "x" }) do
            assert.equals(nil, ns.Tints.Stops(word))
        end
        assert.equals(nil, ns.Tints.Stops(nil))
        assert.equals(nil, ns.Tints.Stops({}))
        assert.equals(0.9, ns.Tints.StopsOrAccent("gradient:nope")[1][1])
        assert.equals("Accent color", ns.Tints.Label("gradient:nope"))
        assert.equals("Azure 50", ns.Tints.Label("color:azure:50"))
        assert.equals("DaylightUI's color", ns.Tints.Label("daylight"))
    end)

    it("finds a color along a list", function()
        local ns = boot()
        local r, _, b = ns.Tints.At({ BLUE, RED }, 0.25)
        assert.equals(0.25, r)
        assert.equals(0.75, b)
        assert.equals(1, (select(2, ns.Tints.At({ BLUE, RED, GREEN }, 1))))
    end)

    it("draws a strip as one texture per pair of colors, and hides what a shorter one leaves over", function()
        local ns, _, session = boot()
        local strip = ns.Tints.Strip(session.env.UIParent, 90, 14)
        local made = {}
        local create = strip.CreateTexture
        strip.CreateTexture = function(...)
            made[#made + 1] = create(...)
            return made[#made]
        end
        local function shown()
            local out = {}
            for _, texture in ipairs(made) do
                if texture:IsShown() then
                    out[#out + 1] = texture
                end
            end
            return out
        end
        strip.Set(ns.Tints.Pieces({ BLUE, RED, GREEN }))
        assert.equals(2, #shown())
        assert.equals(45, (shown()[1]:GetSize()))
        assert.equals(1, shown()[2]._gradient[2][1]) -- red to green
        assert.equals(1, shown()[2]._gradient[3][2])
        strip.Set(ns.Tints.Pieces({ GREEN }))
        assert.equals(1, #shown())
        assert.equals(90, (shown()[1]:GetSize()))
        assert.equals(2, #made)
    end)

    it("offers the shades the color picker's panel offers", function()
        local ns = boot()
        local file = assert(io.open("addons/Lustre/Swatches.lua", "rb"))
        local list = string.match(file:read("*a"), "SHOWN_STEPS = {([^}]+)}")
        file:close()
        assert.equals('"' .. table.concat(ns.Tints.STEPS, '", "') .. '"', (string.gsub(list, "^%s*(.-)%s*$", "%1")))
    end)

    it("runs any word the other way round, and says so", function()
        local ns = boot({ general = { accentStops = { BLUE, RED, GREEN } } })
        local Tints = ns.Tints
        assert.equals(GREEN[2], Tints.Stops("accent:invert")[1][2])
        local gradient = ns.GradientData.gradients[1]
        local word = "gradient:" .. gradient.key
        local turned = Tints.Turn(word, true)
        assert.equals(word .. ":invert", turned)
        assert.equals(turned, Tints.Turn(turned, true))
        assert.equals(word, Tints.Turn(turned, false))
        local stops = Tints.Stops(turned)
        assert.equals(#gradient.stops, #stops)
        assert.equals(gradient.stops[1], stops[#stops])
        assert.equals(gradient.name .. ", inverted", Tints.Label(turned))
        assert.equals(nil, Tints.Stops("gradient:gone:invert"))
        assert.equals(nil, (Tints.Split(nil)))
    end)

    it("paints a gray picture with the first color on top", function()
        local ns, _, session = boot()
        local texture = session.env.CreateFrame("Frame"):CreateTexture()
        ns.Tints.Paint(texture, { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } })
        assert.equals("VERTICAL", texture._gradient[1])
        assert.equals(1, texture._gradient[3][1]) -- the game's order is bottom, then top
        assert.equals(1, texture._gradient[2][3])
        ns.Tints.Paint(texture, { { 0.5, 0, 0 } })
        assert.equals(0.5, (texture:GetVertexColor()))
    end)

    it("knows red, orange and pink, which are easy to take for threat, in a gradient too", function()
        local ns = boot()
        for family, want in pairs({
            crimson = true,
            scarlet = true,
            pumpkin = true,
            pink = true,
            rose = true,
            gold = false,
            azure = false,
            teal = false,
            violet = false,
            gray = false,
        }) do
            assert.equals(want, ns.Tints.LooksLikeThreat(ns.Tints.Stops("color:" .. family .. ":50")))
        end
        assert.equals(true, ns.Tints.LooksLikeThreat({ BLUE, GREEN, RED }))
        assert.equals(false, ns.Tints.LooksLikeThreat({ BLUE, GREEN }))
    end)
end)
