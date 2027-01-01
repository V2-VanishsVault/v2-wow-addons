-- The example of the Presets page (addons/Lustre/Presets/Picture.lua): the player's own frame with a look. Where each
-- piece lies and which textures it has. Whether that looks like the real frame, scripts/presets-example-sheet.ts and
-- the game show.
local P = dofile("tests/stubs/presets.lua")
local EMBER, STORM = "lsm:Lustre Ember", "lsm:Lustre Storm"

describe("The example of the Presets page", function()
    -- player: more settings of the player's frame.
    local function boot(player, lustre, no3d)
        local models = {}
        local t = P.boot(Harness, {
            lustre = lustre,
            before = function(dui, session)
                local UF = { RING_COLOR = { 0.4, 0.6, 0.8 }, FollowModels = function() end }
                function UF.SetModel(model, unit)
                    return not no3d and model:IsVisible() and model:SetUnit(unit)
                end
                local units = dui.fake.modules.UnitFrames
                units.ns = { UF = UF }
                units.db.player.portrait = "3d"
                for key, value in pairs(player or {}) do
                    units.db.player[key] = value
                end
                local create = session.env.CreateFrame
                session.env.CreateFrame = function(kind, ...)
                    local frame = create(kind, ...)
                    if kind == "PlayerModel" then
                        models[#models + 1] = frame
                    end
                    return frame
                end
            end,
        })
        t.models, t.calls, t.borders, t.rings = models, {}, {}, {}
        local function spy(home, name, into, pick)
            local real = home[name]
            home[name] = function(...)
                into[#into + 1] = pick(...)
                return real(...)
            end
        end
        spy(t.ns.Tints, "Blend", t.calls, function(_, stops, left, top, width, height, o)
            o = o or {}
            return { stops = stops, left = left, top = top, width = width, height = height, o = o, alpha = o.alpha }
        end)
        for name, into in pairs({ Picture = t.borders, RingPicture = t.rings }) do
            local make = t.ns.Borders[name]
            t.ns.Borders[name] = function(parent, width, height)
                local one = make(parent, width, height)
                local set = one.Set
                one.Set = function(style, stops, a, b)
                    into[#into + 1] = {
                        frame = one,
                        style = style,
                        width = width,
                        height = height,
                        half = b and a or nil,
                        px = (b or a).px,
                        ends = (b or a).ends,
                    }
                    return set(style, stops, a, b)
                end
                return one
            end
        end
        -- Draws it, and keeps only what was drawn then.
        function t.draw(look)
            for _, list in ipairs({ t.calls, t.borders, t.rings }) do
                for i = #list, 1, -1 do
                    list[i] = nil
                end
            end
            t.picture = t.picture or t.ns.PresetPicture.New(t.env.UIParent)
            t.picture.Set(look)
            for _, field in ipairs({ "bordersError", "ringsError", "circlesError", "popError", "finishError" }) do
                assert.equals(nil, t.ns[field])
            end
        end
        function t.look(set, own)
            return { id = "x", name = "X", line = "", own = own ~= false, set = set or {} }
        end
        -- The fills of health, power and the cast, and the lights on them.
        function t.bars()
            local fills, lights = {}, {}
            for _, call in ipairs(t.calls) do
                if string.find(tostring(call.o.texture), "light%-") then
                    lights[#lights + 1] = call
                elseif call.o.reach then
                    fills[#fills + 1] = call
                end
            end
            return fills, lights
        end
        return t
    end
    local function named(list, want)
        for _, one in ipairs(list) do
            if one.id == want then
                return one
            end
        end
    end

    it("gives each bar its own texture, before the one of all bars", function()
        local t = boot()
        t.draw(t.look({
            ["general:barTexture"] = "lsm:Lustre Wood",
            ["UnitFrames:player.media.health"] = EMBER,
            ["UnitFrames:player.media.power"] = STORM,
            ["UnitFrames:playerCastbar.media.bar"] = "general",
        }))
        local fills = t.bars()
        assert.equals(3, #fills)
        assert.truthy(string.find(fills[1].o.texture, "ember", 1, true))
        assert.truthy(string.find(fills[2].o.texture, "storm", 1, true))
        assert.truthy(string.find(fills[3].o.texture, "wood", 1, true))
    end)

    it("shows the textures of now where a look was saved without them, and never with a ready look", function()
        local t = boot()
        t.dui.fake.playerSets("UnitFrames", "player.media.health", STORM)
        t.draw(t.look({ ["general:barTexture"] = EMBER }))
        assert.truthy(string.find(t.bars()[1].o.texture, "storm", 1, true))
        t.draw(t.look({ ["general:barTexture"] = EMBER }, false))
        assert.truthy(string.find(t.bars()[1].o.texture, "ember", 1, true))
        t.ns.Set("presets.parts.texture", false)
        t.draw(t.look({ ["general:barTexture"] = EMBER }, false))
        assert.truthy(string.find(t.bars()[1].o.texture, "storm", 1, true))
    end)

    it("gives the tile of a look the texture of its health bar", function()
        local t = boot()
        local button = t.env.CreateFrame("Button", nil, t.env.UIParent)
        local item = { button = button, canvas = t.ns.Tints.Canvas(button, "ARTWORK") }
        local set = { ["general:barTexture"] = STORM, ["UnitFrames:player.media.health"] = EMBER }
        t.ns.PresetPicture.Tile(item, { look = t.look(set) }, 180)
        assert.truthy(string.find(t.bars()[1].o.texture, "ember", 1, true))
    end)

    it("lights each bar with the 3D look of its kind, as strong as the look has it", function()
        local t = boot()
        t.draw(t.look({
            finish = "tube",
            finishStrength = 0.4,
            ["finishFor.power"] = "glass",
            ["finishFor.cast"] = "none",
        }))
        local _, lights = t.bars()
        assert.equals(2, #lights)
        assert.truthy(string.find(lights[1].o.texture, "light-tube", 1, true))
        assert.truthy(string.find(lights[2].o.texture, "light-glass", 1, true))
        assert.equals(0.4, lights[1].alpha)
        t.draw(t.look({ finish = "tube", ["UnitFrames:player.media.health"] = EMBER .. " (Velvet)" }))
        _, lights = t.bars()
        assert.truthy(string.find(lights[1].o.texture, "light-velvet", 1, true))
    end)

    it("has the border round the two bars, which touch it and each other, and one round the cast bar", function()
        local t = boot({ slant = false })
        t.draw(t.look({ ["general:shellStyle"] = "Lustre:bezel" }))
        assert.equals(2, #t.borders)
        local frame, cast = t.borders[1], t.borders[2]
        assert.equals("bezel", frame.style.id)
        local fills = t.bars()
        local T, health, power = frame.px, fills[1], fills[2]
        assert.near(T, health.left, 0.01)
        assert.near(T, health.top, 0.01)
        assert.near(frame.width - 2 * T, health.width, 1)
        assert.near(health.top + health.height + 1, power.top, 0.01)
        assert.near(frame.height - T, power.top + power.height, 0.01)
        assert.truthy(cast.frame:GetParent() ~= frame.frame:GetParent())
        assert.near(cast.px, fills[3].top, 0.01)
        assert.truthy(fills[3].width < cast.width - 2 * cast.px)
    end)

    it("takes the border unit frames have of their own, with its width", function()
        local t = boot()
        t.draw(t.look({ ["general:shellStyle"] = "Lustre:bezel" }))
        local px = t.borders[1].px
        t.draw(t.look({
            ["general:shellStyle"] = "Lustre:bezel",
            ["borderFor.frame.style"] = "metal",
            ["borderFor.frame.width"] = 0.5,
        }))
        assert.equals("metal", t.borders[1].style.id)
        assert.equals("metal", t.rings[1].style.id)
        assert.truthy(t.borders[1].px < px)
        t.draw(t.look({ ["general:shellStyle"] = "Lustre:bezel", ["borderFor.frame.style"] = "daylight" }))
        assert.is_nil(t.borders[1].style)
    end)

    it("sets the portrait into the border, over the left end, as high as on the real frame", function()
        local t = boot()
        t.draw(t.look({ ["general:shellStyle"] = "Lustre:bezel" }))
        local ring, frame = t.rings[1], t.borders[1]
        assert.equals("bezel", ring.style.id)
        assert.equals(frame.px, ring.px)
        assert.truthy(2 * ring.half > frame.height * 1.4)
        -- Over the bars and their border.
        assert.truthy(ring.frame:GetFrameLevel() > frame.frame:GetFrameLevel() + 5)
        t = boot({ portraitLook = "classic" })
        t.draw(t.look())
        assert.equals(0, #t.rings)
        t = boot({ portrait = "none" })
        t.draw(t.look())
        assert.equals(0, #t.rings)
    end)

    it("shows ring, circle and image together when the player stacks them, else the one picked last", function()
        local function parts(t)
            local out = {}
            for _, one in ipairs({
                { "ring", t.ns.PortraitRings },
                { "circle", t.ns.Circles },
                { "image", t.ns.Ornaments },
            }) do
                local make = one[2].Picture
                one[2].Picture = function(...)
                    local made = make(...)
                    out[one[1]] = made
                    return made
                end
            end
            return out
        end
        local set = { ring = "rope", circle = "astral", ownArt = "drake", portraitLast = "ring" }
        local t = boot(nil, { stackLooks = true })
        assert(named(t.ns.Circles.STYLES, "astral"))
        local made = parts(t)
        t.draw(t.look(set))
        assert.truthy(made.ring:IsVisible() and made.circle:IsVisible() and made.image:IsVisible())
        -- The circle behind the frame and round the whole ring, the others over the portrait.
        assert.truthy(made.circle:GetFrameLevel() < t.borders[1].frame:GetFrameLevel())
        assert.truthy(made.circle:GetWidth() > 4 * t.rings[1].half)
        assert.truthy(made.ring:GetFrameLevel() > t.rings[1].frame:GetFrameLevel())
        -- As wide as the real one: by DaylightUI's portrait, which is the whole ring with its border.
        assert.near(t.rings[1].half * 4.5, made.circle:GetWidth(), 0.01)
        t = boot()
        made = parts(t)
        t.draw(t.look(set))
        assert.truthy(made.ring:IsVisible())
        assert.is_nil(made.circle)
        set.portraitLast = "circle"
        t.draw(t.look(set))
        assert.equals(false, made.ring:IsVisible())
        assert.truthy(made.circle:IsVisible())
        -- A look that says itself whether they stack goes before the player's setting.
        set.stackLooks = true
        t.draw(t.look(set))
        assert.truthy(made.ring:IsVisible() and made.circle:IsVisible())
        t.ns.Set("stackLooks", true)
        set.stackLooks = false
        t.draw(t.look(set))
        assert.equals(false, made.ring:IsVisible())
    end)

    it("asks for the circles of a pack that is there but not loaded", function()
        local t = boot()
        local asked = 0
        t.ns.AskForPack = function(kind)
            asked = asked + (kind == "circles" and 1 or 0)
        end
        t.draw(t.look({ circle = "astral", portraitLast = "circle" }))
        assert.equals(0, asked)
        t.draw(t.look({ circle = "a-circle-of-the-pack", portraitLast = "circle" }))
        assert.equals(1, asked)
    end)

    it("shows the circle of the player's talents while the circles follow them, as the real frame does", function()
        local t = boot(nil, { ["circles.followTalents"] = true })
        t.ns.Set("circles.followTalents", true)
        local tree = 1
        t.ns.TalentTree.Available = function()
            return true
        end
        t.ns.TalentTree.Own = function()
            return tree
        end
        local style, word
        local make = t.ns.Circles.Picture
        t.ns.Circles.Picture = function(...)
            local one = make(...)
            local set = one.Set
            one.Set = function(design, colors, ...)
                style, word = design and design.id, colors
                return set(design, colors, ...)
            end
            return one
        end
        local look = t.look({ circle = "vesper", portraitLast = "circle" })
        t.draw(look)
        assert.equals("astral", style)
        assert.equals("circle:violet", word)
        look.set.circleGradient = "class"
        t.draw(look)
        assert.equals("class", word)
        tree = nil -- none leads
        t.draw(look)
        assert.equals("vesper", style)
        tree = 1
        t.ns.Set("circles.followTalents", false)
        t.draw(look)
        assert.equals("vesper", style)
        -- One of a pack that is not there: the class's first stands in on the frame.
        look.set.circle = "bulwark"
        t.draw(look)
        assert.equals(t.ns.Circles.StylesFor("MAGE")[1].id, style)
    end)

    it("lets the 3D figure step out over ring and border when the look says so", function()
        local t = boot()
        t.draw(t.look({ portraitPop = "50" }))
        local lower, upper = t.models[1], t.models[2]
        assert.equals("player", lower._unit)
        assert.truthy(upper:IsVisible())
        local ring = t.rings[1].frame
        assert.truthy(upper:GetParent():GetFrameLevel() > ring:GetFrameLevel() + 3)
        -- The lower half over the frame of the dark disc, or the disc hides it, and under a ring or an image.
        local disc
        t.env.SetPortraitTexture = function(tex)
            disc = tex:GetParent() -- the flat face lies on the same frame as the disc
        end
        local units = t.dui.fake.modules.UnitFrames.db.player
        units.portrait = "2d"
        t.draw(t.look())
        units.portrait = "3d"
        t.draw(t.look({ portraitPop = "50" }))
        assert.truthy(lower:GetParent():GetFrameLevel() > disc:GetFrameLevel())
        t.draw(t.look({ portraitPop = "off" }))
        assert.truthy(lower:IsVisible())
        assert.equals(false, upper:IsVisible())
        t.ns.Set("portraitPopOn.player", false)
        t.draw(t.look({ portraitPop = "50" }))
        assert.equals(false, upper:IsVisible())
    end)

    it("shows the flat face when the game has no figure, and for a flat portrait", function()
        local faces = 0
        for _, t in ipairs({ boot(nil, nil, true), boot({ portrait = "2d" }) }) do
            t.env.SetPortraitTexture = function(tex)
                faces = faces + (tex:IsVisible() and 0 or 1)
                tex:SetTexture("portrait")
            end
            t.draw(t.look({ portraitPop = "50" }))
            for _, model in ipairs(t.models) do
                assert.equals(false, model:IsVisible())
            end
        end
        assert.equals(2, faces)
    end)

    it("has the ends of the player's frame", function()
        local t = boot({ slant = true })
        t.draw(t.look())
        assert.near(0.21, t.borders[1].ends.right, 0.001)
        assert.equals(0, t.borders[1].ends.left)
        assert.truthy(t.bars()[1].o.lean > 0)
        t = boot({ slant = true, slantUnder = true })
        t.draw(t.look())
        assert.near(-0.21, t.borders[1].ends.right, 0.001)
        assert.truthy(t.bars()[1].o.lean < 0)
        t = boot(nil, { shapes = { player = { right = "spear" } } })
        t.draw(t.look({ ["general:shellStyle"] = "Lustre:metal" }))
        assert.equals("spear", t.borders[1].ends.right.shape)
    end)

    it("stays in its box on a large frame, and keeps its size from look to look", function()
        local t = boot({ width = 400, height = 90 })
        local W, H = t.ns.PresetPicture.WIDE, t.ns.PresetPicture.HIGH
        t.draw(t.look())
        local wide, high = t.borders[1].width, t.borders[1].height
        assert.truthy(wide < W and high < H)
        assert.truthy(2 * t.rings[1].half < H)
        t.draw(t.look({ circle = "astral", portraitLast = "circle" }))
        assert.equals(high, t.borders[1].height)
    end)

    it("makes no new frames once it has shown each look, also with other border widths", function()
        local t = boot({ height = 30 })
        local made, create = 0, t.env.CreateFrame
        t.env.CreateFrame = function(...)
            made = made + 1
            return create(...)
        end
        local bezel = { ["general:shellStyle"] = "Lustre:bezel" }
        local looks = { t.look(bezel), t.look({ ["general:shellStyle"] = "Lustre:bezel", borderWidth = 0.5 }) }
        looks[3] = t.look({ ["general:shellStyle"] = "Lustre:bezel", borderWidth = 2 })
        for _, look in ipairs(t.ns.PresetLooks) do
            looks[#looks + 1] = look
        end
        local sizes = {}
        local function round()
            for _, look in ipairs(looks) do
                t.draw(look)
                sizes[t.borders[1].width .. "x" .. t.borders[1].height] = true
            end
        end
        round()
        local first = next(sizes)
        assert.is_nil(next(sizes, first))
        made = 0
        round()
        assert.equals(0, made)
        -- Another height and back, as the player's slider does it.
        t.dui.fake.modules.UnitFrames.db.player.height = 24
        round()
        t.dui.fake.modules.UnitFrames.db.player.height = 30
        made = 0
        round()
        assert.equals(0, made)
    end)

    it("shows circle, line and bars on the accent in that of the look, not in the one of now", function()
        local mine, now = { { 0.1, 0.2, 0.3 }, { 0.4, 0.5, 0.6 } }, { { 0.9, 0.6, 0.3 }, { 0.3, 0.6, 0.9 } }
        local t = boot({ portraitRing = "accent" }, { stackLooks = true })
        t.dui.fake.general.accentStops = now
        local circle
        local make = t.ns.Circles.Picture
        t.ns.Circles.Picture = function(...)
            local one = make(...)
            local set = one.Set
            one.Set = function(style, word, ...)
                circle = t.ns.Circles.Gradient(word, style).stops
                return set(style, word, ...)
            end
            return one
        end
        local own = t.ns.PortraitRings.OwnColors
        local line
        t.ns.PortraitRings.OwnColors = function(...)
            line = own(...)
            return line
        end
        local look = t.look({
            ["place:accent"] = { mode = "customGradient", stops = mine },
            circle = "astral",
            circleGradient = "accent",
            ["place:UnitFrames:player.colorHealth"] = { mode = "accent" },
        })
        t.draw(look)
        assert.truthy(t.ns.Tints.Same(mine, circle))
        assert.truthy(t.ns.Tints.Same(t.ns.Tints.Reversed(mine), line))
        assert.truthy(t.ns.Tints.Same(mine, t.bars()[1].stops))
        look.set.circleGradient = "accent:invert"
        t.draw(look)
        assert.truthy(t.ns.Tints.Same(t.ns.Tints.Reversed(mine), circle))
        -- With the part Colors off the accent stays that of now.
        t.ns.Set("presets.parts.colors", false)
        t.draw(look)
        assert.truthy(t.ns.Tints.Same(now, t.ns.PresetPicture.Accent(look)))
    end)

    it("draws DaylightUI's own border as it is after the look is used", function()
        local t = boot()
        local general = t.dui.fake.general
        general.accentStops = { { 1, 0, 0 }, { 0, 0, 1 } }
        general.gradientBorder = true
        local asked
        local style = t.ns.DUI.Style
        local real = style.RestColorsOf
        style.RestColorsOf = function(look, ...)
            asked = look
            return real(look, ...)
        end
        local plain = t.look({ ["general:borderColor"] = "class" })
        local after = t.ns.Presets.General(plain, { { 0.5, 0.5, 0.5 } })
        assert.equals(false, after.gradientBorder)
        t.draw(plain)
        assert.equals("class", asked.borderColor)
        for _, call in ipairs(t.calls) do
            assert.falsy(t.ns.Tints.Same(general.accentStops, call.stops))
        end
        t.ns.Set("presets.parts.borders", false)
        assert.equals(true, t.ns.Presets.General(plain, general.accentStops).gradientBorder)
    end)

    it("gives a look with a border of ours the thickness that using it sets", function()
        local t = boot()
        local look = t.look({ ["general:shellStyle"] = "Lustre:bezel" })
        t.draw(look)
        local px, half = t.borders[1].px, t.rings[1].half
        t.dui.fake.playerSets("general", "borderPx", 2)
        t.draw(look)
        assert.equals(px, t.borders[1].px)
        assert.near(half, t.rings[1].half, 0.01)
        t.ns.Set("presets.parts.borders", false)
        t.dui.fake.playerSets("general", "shellStyle", "Lustre:bezel")
        t.draw(look)
        assert.truthy(t.rings[1].half < half)
    end)

    it("leaves out a power bar that is off or stands on its own", function()
        for _, player in ipairs({ { showPower = false }, { powerAt = "free" } }) do
            local t = boot(player)
            t.draw(t.look({ ["general:shellStyle"] = "Lustre:bezel" }))
            local fills = t.bars()
            assert.equals(2, #fills) -- health and the cast
            assert.near(t.borders[1].height - 2 * t.borders[1].px, fills[1].height, 0.01)
        end
    end)

    it("shows DaylightUI's own bar textures from its files", function()
        local t = boot()
        t.ns.DUI.Media = t.ns.DUI.Media or {}
        t.ns.DUI.Media.Fetch = function(kind, key)
            return kind == "statusbar" and key == "silk" and "theirs-silk" or nil
        end
        t.ns.DUI.Style.BAR = { fill = "theirs-plain" }
        t.draw(t.look({ ["general:barTexture"] = "daylight", ["UnitFrames:player.media.health"] = "silk" }))
        local fills = t.bars()
        assert.equals("theirs-silk", fills[1].o.texture)
        assert.equals("theirs-plain", fills[2].o.texture)
    end)

    it("gives a ring of ours the width of the player's, and draws DaylightUI's line for a hairline", function()
        for width, want in pairs({ thin = "thin", thick = "thick", normal = "normal", hairline = false }) do
            local t = boot({ portraitRingWidth = width })
            local seen = false
            local make = t.ns.PortraitRings.Picture
            t.ns.PortraitRings.Picture = function(...)
                local one = make(...)
                local set = one.Set
                one.Set = function(style, stops, o)
                    seen = o.width
                    return set(style, stops, o)
                end
                return one
            end
            t.draw(t.look({ ring = "rope", portraitLast = "ring" }))
            assert.equals(want, seen)
        end
    end)

    it("lets everything rest while the page is hidden, and runs nothing of its own on each frame", function()
        local t = boot()
        local page = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        t.picture = t.ns.PresetPicture.New(page)
        t.draw(t.look({ portraitPop = "50", circle = "astral", portraitLast = "circle" }))
        local running = 0
        for _, ring in pairs(t.ns.Circles.rings) do
            running = running + (ring.running and 1 or 0)
        end
        assert.equals(1, running)
        page:Hide()
        for _, ring in pairs(t.ns.Circles.rings) do
            assert.equals(false, ring.running)
        end
        assert.equals(false, t.models[1]:IsVisible())
        -- The only script on each frame is the figure's.
        local function count(frame)
            local n = frame:GetScript("OnUpdate") and 1 or 0
            for _, child in ipairs(frame._children or {}) do
                n = n + count(child)
            end
            return n
        end
        assert.equals(1, count(t.picture))
    end)
end)
