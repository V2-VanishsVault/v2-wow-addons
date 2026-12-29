-- Ornaments.lua: DaylightUI's dragon in our colors or our image in its place, by rank, and DaylightUI's look
-- back again. The fake unit frames module here paints a dragon as DaylightUI does: a color at every change of
-- threat, through a function plugins can hook.
local Daylight = dofile("tests/stubs/daylightui.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$" } }

local function boot(saved, opts)
    opts = opts or {}
    opts.saved = { Lustre = saved or {} }
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    local env = session.env
    dui.fake.addScope("UnitFrames", {})
    dui.fake.addScope("Nameplates", {})
    local UF = { ELITE_RING_COLORS = { gold = { 1, 0.8, 0.3 }, silver = { 0.8, 0.8, 0.9 } } }
    function UF.PaintElite(frame)
        local color = frame.portrait.eliteColor
        if type(color) == "table" then
            frame.portrait.elite:SetVertexColor(color[1], color[2], color[3], 1)
        elseif color == "own" then
            frame.portrait.elite:SetVertexColor(0.5, 0.5, 0.5, 1)
        end
    end
    local Plate = {}
    function Plate.PaintDragon(plate)
        plate.dragon:SetVertexColor(1, 0.8, 0.3, 1)
    end
    if not opts.noInternals then
        dui.fake.modules.UnitFrames.ns = { UF = UF }
        dui.fake.modules.Nameplates.ns = { Plate = Plate }
    end
    local t = { UF = UF, Plate = Plate }
    -- A unit frame with a dragon: metal = "gold", "silver", "own" or nil for none.
    function t.frame(unit, metal, shapeArt)
        local frame = env.CreateFrame("Frame", nil, env.UIParent)
        frame.unitToken, frame.portraitEdge = unit, unit == "player" and "LEFT" or "RIGHT"
        local portrait = env.CreateFrame("Frame", nil, frame)
        frame.portrait = portrait
        portrait.shapeArt = shapeArt
        portrait.elite = portrait:CreateTexture(nil, "ARTWORK")
        portrait.elite:SetSize(120, 120)
        function t.set(which, kind)
            which.portrait.eliteColor = UF.ELITE_RING_COLORS[kind] or kind
            which.portrait.elite:SetShown(kind ~= nil)
            UF.PaintElite(which)
        end
        t.set(frame, metal)
        dui.fake.frames.unit = dui.fake.frames.unit or {}
        table.insert(dui.fake.frames.unit, {
            frame = frame,
            parts = { portrait = portrait, dragon = portrait.elite },
            repaint = function(which)
                UF.PaintElite(which)
            end,
        })
        return frame, portrait.elite
    end
    function t.load()
        t.made = {}
        local create = env.CreateFrame
        env.CreateFrame = function(kind, name, parent, ...)
            local frame = create(kind, name, parent, ...)
            t.made[parent or 0] = frame
            return frame
        end
        t.ns = session:load("Lustre")
        dui.fake.login()
        return t.ns
    end
    -- Our layer on a frame's portrait.
    function t.layer(frame)
        return t.made[frame.portrait]
    end
    return t, dui, session
end

local function red(texture)
    return (texture:GetVertexColor())
end

describe("portrait images", function()
    it("does nothing at all by default", function()
        local t, dui = boot()
        local frame, dragon = t.frame("target", "gold")
        t.load()
        assert.equals(0, #dui.fake.painters)
        assert.equals(0, dui.fake.lookHooks(true))
        assert.equals(nil, t.layer(frame))
        assert.equals(1, dragon:GetAlpha())
    end)

    it("tints the dragon by rank, and leaves the other rank alone", function()
        local t, dui = boot({ eliteColor = "color:azure:50" })
        local frame, gold = t.frame("target", "gold")
        local _, silver = t.frame("focus", "silver")
        local ns = t.load()
        local azure = ns.Tints.Stops("color:azure:50")[1][1]
        assert.equals(azure, red(gold))
        assert.equals(0.8, red(silver))
        assert.equals(false, dui.APIReport.Owned("unit", "dragon"))
        -- DaylightUI paints it again when threat changes: ours goes back over it.
        t.UF.PaintElite(frame)
        assert.equals(azure, red(gold))
        -- The next target is a rare.
        t.set(frame, "silver")
        assert.equals(0.8, red(gold))
        ns.Set("eliteColor", "daylight")
        t.set(frame, "gold")
        assert.equals(1, red(gold))
        assert.equals(nil, ns.ornamentsError)
    end)

    it("puts our image in the dragon's place, and takes it away again", function()
        local t = boot({ rareArt = "serpent" })
        local frame, dragon = t.frame("target", "silver")
        local ns = t.load()
        local layer = t.layer(frame)
        assert.equals(true, layer:IsShown())
        assert.equals(true, dragon:IsShown()) -- DaylightUI's eyes hang on it
        assert.equals(0, dragon:GetAlpha())
        assert.equals(ns.Texture("ornament-serpent-round"), layer.base:GetTexture())
        assert.equals(ns.Texture("ornament-serpent-round-shine"), layer.shine:GetTexture())
        assert.equals(0, layer.base._texCoord[1])
        assert.equals(0.8, red(layer.base)) -- DaylightUI's silver, as no color is picked
        assert.equals(120, layer:GetWidth())
        -- An ordinary target, then an elite.
        t.set(frame, nil)
        assert.equals(false, layer:IsShown())
        assert.equals(1, dragon:GetAlpha())
        t.set(frame, "gold")
        assert.equals(false, layer:IsShown())
        assert.equals(1, dragon:GetAlpha())
        t.set(frame, "silver")
        assert.equals(true, layer:IsShown())
        ns.Set("rareArt", "dragon")
        assert.equals(false, layer:IsShown())
        assert.equals(1, dragon:GetAlpha())
        t.UF.PaintElite(frame)
        assert.equals(false, layer:IsShown())
    end)

    it("shows a realistic image untinted, and lets the picked color wait for the drawn one", function()
        local t = boot({ eliteArt = "phoenix", eliteColor = "gradient:synthwave-neon-circuit", eliteLook = "drawn" })
        local frame, dragon = t.frame("target", "gold")
        local ns = t.load()
        local layer = t.layer(frame)
        assert.equals(ns.Texture("ornament-phoenix-round"), layer.base:GetTexture())
        assert.equals(true, layer.shine:IsShown())
        assert.equals(true, ns.Ornaments.CanColor("elite"))
        ns.Set("eliteLook", "realistic")
        assert.equals(ns.Texture("ornament-phoenix-round-real"), layer.base:GetTexture())
        assert.equals(false, layer.shine:IsShown())
        assert.equals(false, ns.Ornaments.CanColor("elite"))
        for k = 1, 3 do
            assert.equals(1, layer.base._vertex[k])
            assert.equals(1, layer.base._gradient[2][k])
            assert.equals(1, layer.base._gradient[3][k])
        end
        assert.equals(0, dragon:GetAlpha())
        ns.Set("eliteColor", "color:azure:50") -- nothing to see
        assert.equals(1, red(layer.base))
        ns.Set("eliteLook", "drawn")
        assert.equals(true, layer.shine:IsShown())
        assert.equals(ns.Tints.Stops("color:azure:50")[1][1], red(layer.base))
        -- The look alone changes nothing on DaylightUI's own dragon, which does take the color.
        ns.Set("eliteLook", "realistic")
        ns.Set("eliteArt", "dragon")
        assert.equals(true, ns.Ornaments.CanColor("elite"))
        assert.equals(false, layer:IsShown())
        assert.equals(ns.Tints.Stops("color:azure:50")[1][1], red(dragon))
        assert.equals(nil, ns.ornamentsError)
    end)

    it("shows threat on a realistic image as on a drawn one, a secret flag too", function()
        local t, dui = boot({ eliteArt = "drake", eliteLook = "realistic" })
        local frame = t.frame("target", "gold", "square")
        local ns = t.load()
        local layer = t.layer(frame)
        assert.equals(ns.Texture("ornament-drake-square-real"), layer.base:GetTexture())
        dui.fake.fire("FrameThreat", "unit", frame, "target", "aggro")
        assert.equals(true, layer.eye:IsShown())
        dui.fake.fire("FrameThreat", "unit", frame, "target", nil)
        assert.equals(false, layer.eye:IsShown())
        frame.threatFlag = Harness.secret(true)
        t.UF.PaintElite(frame)
        assert.equals(true, layer.eye:IsShown())
        assert.equals(1, Harness.reveal(layer.eye._alpha))
        assert.equals(nil, ns.ornamentsError)
    end)

    it("does nothing at all with only a look saved, and leaves nameplates alone for a realistic image", function()
        local t, dui = boot({ eliteLook = "realistic", ownLook = "realistic" })
        t.frame("target", "gold")
        local ns = t.load()
        assert.equals(0, #dui.fake.painters)
        assert.equals(0, dui.fake.lookHooks(true))
        ns.Set("eliteColor", "color:azure:50")
        ns.Set("eliteArt", "drake")
        for _, painter in ipairs(dui.fake.painters) do
            assert.truthy(painter.dead or painter.kind ~= "nameplate")
        end
    end)

    it("draws both looks of every image on the page's picture", function()
        local t, _, session = boot()
        local ns = t.load()
        local picture = ns.Ornaments.Picture(session.env.UIParent, 56)
        local base
        local paint = ns.Tints.Paint
        ns.Tints.Paint = function(texture, colors)
            base = texture
            return paint(texture, colors)
        end
        for _, style in ipairs(ns.Ornaments.STYLES) do
            assert.equals("drawn, realistic, metal", table.concat(style.looks, ", "))
            picture.Set(style, { { 0.2, 0.3, 0.4 } }, "metal", nil, "radial-polished-gold")
            assert.equals(ns.Texture("ornament-" .. style.id .. "-round"), base:GetTexture())
            assert.equals(ns.Metal.Mean("radial-polished-gold")[1], red(base))
            picture.Set(style, { { 0.2, 0.3, 0.4 } }, "drawn")
            assert.equals(ns.Texture("ornament-" .. style.id .. "-round"), base:GetTexture())
            assert.equals(0.2, red(base))
            picture.Set(style, { { 0.2, 0.3, 0.4 } }, "realistic")
            assert.equals(ns.Texture("ornament-" .. style.id .. "-round-real"), base:GetTexture())
            assert.equals(1, red(base))
        end
    end)

    it("lays a metal's light over the drawn image, cut by the image, and takes it off again", function()
        local GOLD = "radial-polished-gold"
        local t = boot({ ownArt = "drake", ownLook = "metal", ownMetal = GOLD, ownColor = "color:azure:50" })
        local frame = t.frame("player", "own")
        local ns = t.load()
        local layer = t.layer(frame)
        assert.equals(ns.Metal.Mean(GOLD)[1], red(layer.base)) -- the picked color waits
        assert.equals(false, ns.Ornaments.CanColor("own"))
        assert.equals(ns.PortraitRings.FaceFile(GOLD), layer.light:GetTexture())
        assert.equals(true, layer.light:IsShown())
        assert.equals(layer.cut, layer.light:GetMaskTexture(1))
        assert.equals(layer.base:GetTexture(), layer.cut:GetTexture())
        assert.equals(layer.base._texCoord[1], layer.cut._texCoord[1]) -- turned as the image is
        local _, low = layer.base:GetDrawLayer()
        local _, light = layer.light:GetDrawLayer()
        local _, shine = layer.shine:GetDrawLayer()
        assert.equals(true, low < light and light < shine)
        ns.Set("ownMetal", "divine-ruby")
        assert.equals(ns.PortraitRings.FaceFile("divine-ruby"), layer.light:GetTexture())
        for _, look in ipairs({ "drawn", "realistic", "a look of later" }) do
            ns.Set("ownLook", "metal")
            assert.equals(true, layer.light:IsShown())
            ns.Set("ownLook", look)
            assert.equals(false, layer.light:IsShown())
        end
        assert.equals("drawn", ns.Ornaments.LookOf("own"))
        assert.equals(nil, ns.ornamentsError)
    end)

    it("keeps the image in the metal's color when a mask is missing or does not load", function()
        for _, broken in ipairs({ "none", "bad" }) do
            local t, _, session = boot({ eliteArt = "drake", eliteLook = "metal", eliteMetal = "divine-ruby" })
            local create = session.env.CreateFrame
            session.env.CreateFrame = function(...)
                local made = create(...)
                local mask = made.CreateMaskTexture
                made.CreateMaskTexture = broken == "bad"
                    and function(...)
                        local out = mask(...)
                        out.SetTexture = function()
                            return false
                        end
                        return out
                    end
                return made
            end
            local frame = t.frame("target", "gold")
            local ns = t.load()
            local layer = t.layer(frame)
            assert.equals(ns.Metal.Mean("divine-ruby")[1], red(layer.base))
            assert.equals(false, layer.light ~= nil and layer.light:IsShown())
            assert.equals(nil, ns.ornamentsError)
        end
    end)

    it("rests your own image and its color while another look has its turn, but not the elite's", function()
        local t, dui = boot({
            ownArt = "drake",
            ownColor = "color:azure:50",
            eliteArt = "phoenix",
            ring = "rope",
            portraitLast = "ring",
        })
        local mine, elite = t.frame("player", "own"), t.frame("target", "gold")
        local ns = t.load()
        assert.equals(false, ns.Ornaments.Covers(mine) == true)
        assert.equals(true, ns.Ornaments.Covers(elite))
        dui.fake.playerSets("Lustre", "portraitLast", "own")
        assert.equals(true, ns.Ornaments.Covers(mine))
        dui.fake.playerSets("Lustre", "portraitLast", "circle")
        assert.equals(false, ns.Ornaments.Covers(mine) == true)
        dui.fake.playerSets("Lustre", "stackLooks", true)
        assert.equals(true, ns.Ornaments.Covers(mine))
    end)

    it("uses the angled picture, larger, and burns its own eye there, by a secret flag too", function()
        local t, dui = boot({ eliteArt = "drake", eliteColor = "gradient:none-such" })
        local frame = t.frame("target", "gold", "angled-l")
        local ns = t.load()
        local layer = t.layer(frame)
        assert.equals(ns.Texture("ornament-drake-angled"), layer.base:GetTexture())
        assert.equals(160, layer:GetWidth())
        assert.equals(false, layer.eye:IsShown())
        dui.fake.fire("FrameThreat", "unit", frame, "target", "aggro")
        assert.equals(true, layer.eye:IsShown())
        dui.fake.fire("FrameThreat", "unit", frame, "target", nil)
        assert.equals(false, layer.eye:IsShown())
        frame.threatFlag = Harness.secret(true)
        t.UF.PaintElite(frame)
        assert.equals(true, layer.eye:IsShown())
        assert.equals(1, Harness.reveal(layer.eye._alpha))
        assert.equals(nil, ns.ornamentsError)
    end)

    it("shows our image on the player's own portrait with DaylightUI's dragon off or on", function()
        local t = boot({ ownArt = "phoenix", ownColor = "accent" })
        local frame, dragon = t.frame("player", nil)
        local target = t.frame("target", nil)
        local ns = t.load()
        local layer = t.layer(frame)
        assert.equals(true, layer:IsShown())
        assert.equals(1, layer.base._texCoord[1]) -- mirrored for a portrait at the left end
        assert.equals(nil, t.layer(target))
        t.set(frame, "own")
        assert.equals(true, layer:IsShown())
        assert.equals(0, dragon:GetAlpha())
        ns.Set("ownArt", "dragon")
        assert.equals(false, layer:IsShown())
        assert.equals(0.9, red(dragon)) -- the color alone stays on DaylightUI's dragon
    end)

    it("follows DaylightUI's color for the player's own dragon", function()
        local lo, hi = { 0.7, 0.4, 0 }, { 1, 0.9, 0.4 }
        -- The first color is on top, where DaylightUI has the second of its pair.
        for pick, want in pairs({ gold = 1, silver = 0.8, accent = 0.9, class = 1, none = 1 }) do
            local t, dui = boot({ ownArt = "phoenix" })
            dui.fake.modules.UnitFrames.db.player = { portraitDragonColor = pick ~= "none" and pick or nil }
            dui.Gradients.PaintRGB = function()
                return lo, hi
            end
            local frame = t.frame("player", "own")
            local ns = t.load()
            local base = t.layer(frame).base
            local stops = ns.Ornaments.PageStops("own")
            assert.equals(want, stops[1][1])
            -- The page's picture and the portrait are painted alike.
            local picture = ns.Ornaments.Picture(frame, 56)
            local painted
            local paint = ns.Tints.Paint
            ns.Tints.Paint = function(texture, colors)
                painted = colors
                return paint(texture, colors)
            end
            picture.Set(ns.Ornaments.STYLES[2], stops)
            local onPage = painted
            t.UF.PaintElite(frame)
            assert.equals(true, ns.Tints.Same(onPage, painted))
            if #stops == 1 then
                assert.equals(want, red(base))
            else
                assert.equals(2, #stops)
                -- As DaylightUI's SetGradient("VERTICAL", lo, hi): the first at the bottom.
                for i = 1, 3 do
                    assert.equals(lo[i], base._gradient[2][i])
                    assert.equals(hi[i], base._gradient[3][i])
                end
            end
        end
    end)

    it("takes the plain class color when DaylightUI's class gradient cannot be read", function()
        local t, dui = boot({ ownArt = "phoenix" })
        dui.Gradients.PaintRGB = function()
            error("changed")
        end
        local frame = t.frame("player", nil)
        local ns = t.load()
        assert.equals(0.8, red(t.layer(frame).base))
        assert.equals(0.8, ns.Ornaments.PageStops("own")[1][1])
        assert.equals(nil, ns.ornamentsError)
    end)

    it("leaves the player's party button alone", function()
        local t, dui = boot({ ownArt = "phoenix" })
        local mine = t.frame("player", nil)
        local button = t.frame("player", nil)
        table.remove(dui.fake.frames.unit) -- DaylightUI paints it as the kind "party"
        local ns = t.load()
        t.UF.PaintElite(button)
        assert.equals(nil, t.layer(button))
        t.UF.PaintElite(mine)
        assert.equals(true, t.layer(mine):IsShown())
        assert.equals(nil, ns.ornamentsError)
    end)

    it("forgets a threat that ended while no image was picked, and keeps one that lasts", function()
        local t, dui = boot({ ownArt = "drake" })
        local frame = t.frame("player", nil)
        local ns = t.load()
        local eye = t.layer(frame).eye
        dui.fake.threat("unit", frame, "aggro")
        assert.equals(true, eye:IsShown())
        ns.Set("ownArt", "phoenix")
        assert.equals(true, eye:IsShown()) -- still in the fight
        ns.Set("ownArt", "dragon")
        dui.fake.threat("unit", frame, nil)
        ns.Set("ownArt", "drake")
        assert.equals(true, t.layer(frame):IsShown())
        assert.equals(false, eye:IsShown())
    end)

    it("makes no frame in a fight: the dragon stays until the next paint after it", function()
        local t, _, session = boot({ eliteArt = "crystal", eliteColor = "color:azure:50" })
        session.env.InCombatLockdown = function()
            return true
        end
        local frame, dragon = t.frame("target", "gold")
        local ns = t.load()
        assert.equals(nil, t.layer(frame))
        assert.equals(1, dragon:GetAlpha())
        assert.equals(ns.Tints.Stops("color:azure:50")[1][1], red(dragon))
        session.env.InCombatLockdown = function()
            return false
        end
        t.UF.PaintElite(frame)
        assert.equals(true, t.layer(frame):IsShown())
        assert.equals(0, dragon:GetAlpha())
    end)

    it("tints the dragon on nameplates, and never tests a secret classification", function()
        local t, dui, session = boot({ eliteColor = "color:azure:50" })
        local env = session.env
        local plate = env.CreateFrame("Frame", nil, env.UIParent)
        plate.unit = "nameplate1"
        plate.dragon = plate:CreateTexture(nil, "ARTWORK")
        dui.fake.frames.nameplate = { { frame = plate, parts = { dragon = plate.dragon } } }
        session.world.classifications = { nameplate1 = "elite" }
        local ns = t.load()
        local azure = ns.Tints.Stops("color:azure:50")[1][1]
        assert.equals(azure, red(plate.dragon))
        t.Plate.PaintDragon(plate, "worldboss")
        assert.equals(azure, red(plate.dragon))
        t.Plate.PaintDragon(plate, "rare")
        assert.equals(1, red(plate.dragon))
        session.world.classifications.nameplate1 = Harness.secret("elite")
        dui.fake.paint("nameplate", plate, { dragon = plate.dragon }, "nameplate1")
        assert.equals(1, red(plate.dragon))
        assert.equals(nil, ns.ornamentsError)
    end)

    it("works from the classification when DaylightUI's internals are gone", function()
        local t, _, session = boot({ eliteArt = "drake" }, { noInternals = true, noStyle = true })
        session.world.classifications = { target = "worldboss" }
        local frame = t.frame("target", "gold")
        local ns = t.load()
        assert.equals(true, t.layer(frame):IsShown())
        assert.equals(nil, ns.ornamentsError)
    end)

    it("stays away from a dragon another plugin holds", function()
        local t, dui = boot({ eliteArt = "drake" })
        local frame = t.frame("target", "gold")
        dui.API.For("Other").Paint("unit", function() end, { owns = { "dragon" } })
        local ns = t.load()
        assert.equals(nil, t.layer(frame))
        assert.equals(true, ns.Ornaments.Taken())
    end)

    it("lets go of a dragon another plugin claims later, and takes it up again afterwards", function()
        local t, dui, session = boot({ eliteArt = "drake", rareColor = "color:azure:50" })
        local env = session.env
        local frame, dragon = t.frame("target", "gold")
        local other, silver = t.frame("focus", "silver")
        local plate = env.CreateFrame("Frame", nil, env.UIParent)
        plate.unit, plate.dragon = "nameplate1", plate:CreateTexture(nil, "ARTWORK")
        local ns = t.load()
        local azure = ns.Tints.Stops("color:azure:50")[1][1]
        assert.equals(0, dragon:GetAlpha())
        assert.equals(azure, red(silver))
        local them = dui.API.For("Other")
        local claim = them.Paint("unit", function(_, parts)
            parts.dragon:SetVertexColor(0.1, 0.1, 0.1, 1)
        end, { owns = { "dragon" } })
        t.UF.PaintElite(frame)
        assert.equals(false, t.layer(frame):IsShown())
        assert.equals(1, dragon:GetAlpha())
        t.UF.PaintElite(other)
        assert.equals(0.8, red(silver)) -- not ours
        local plates = them.Paint("nameplate", function() end, { owns = { "dragon" } })
        t.Plate.PaintDragon(plate, "rare")
        assert.equals(1, red(plate.dragon))
        dui.API.Off(plates)
        t.Plate.PaintDragon(plate, "rare")
        assert.equals(azure, red(plate.dragon))
        dui.API.Off(claim)
        assert.equals(true, t.layer(frame):IsShown())
        assert.equals(0, dragon:GetAlpha())
        assert.equals(azure, red(silver))
        assert.equals(nil, ns.ornamentsError)
    end)

    it("puts DaylightUI's dragon back after an error, without raising it", function()
        local t = boot({ eliteArt = "drake" })
        local frame, dragon = t.frame("target", "gold")
        local ns = t.load()
        assert.equals(0, dragon:GetAlpha())
        dragon.GetSize = function()
            error("changed")
        end
        t.UF.PaintElite(frame)
        assert.truthy(string.find(ns.ornamentsError, "changed", 1, true))
        assert.equals(1, dragon:GetAlpha())
        assert.equals(false, t.layer(frame):IsShown())
        assert.equals(false, ns.Ornaments.ready)
    end)

    it("has an accent of two colors the way round DaylightUI's own dragon has it", function()
        local lo, hi = { 0, 0, 1 }, { 0, 1, 0 }
        local t, dui = boot({ ownArt = "phoenix" }, { general = { accentStops = { lo, hi } } })
        dui.fake.modules.UnitFrames.db.player = { portraitDragonColor = "accent" }
        local frame = t.frame("player", "own")
        t.load()
        local sweep = t.layer(frame).base._gradient
        for i = 1, 3 do
            assert.equals(lo[i], sweep[2][i])
            assert.equals(hi[i], sweep[3][i])
        end
    end)
end)
