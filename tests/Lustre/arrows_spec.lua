-- The arrows (ADR-0113): how one is drawn (ArrowArt.lua), the list with its switches and looks (Arrows.lua), and
-- the player's own arrow on both maps (MapArrows.lua).
local Daylight = dofile("tests/stubs/daylightui.lua")
local WorldMap = dofile("tests/stubs/worldmap.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "Page%.lua$" } }

local function boot(opts)
    opts = opts or {}
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    local map = not opts.noMap and WorldMap.install(session) or {}
    if opts.noMap then
        session.env.GetPlayerFacing = function()
            return map.facing
        end
    end
    session:setCVar("rotateMinimap", "0")
    if opts.before then
        opts.before(session)
    end
    local frames = {}
    local create = session.env.CreateFrame
    session.env.CreateFrame = function(...)
        local frame = create(...)
        frames[#frames + 1] = frame
        local make = frame.CreateTexture
        function frame.CreateTexture(...)
            frame.testLayers = frame.testLayers or {}
            table.insert(frame.testLayers, (make(...)))
            return frame.testLayers[#frame.testLayers]
        end
        return frame
    end
    local ns = session:load("Lustre")
    frames = {}
    if not opts.noLogin then
        dui.fake.login()
    end
    return ns, session, dui, map, function()
        return frames
    end
end

-- The textures of an arrow, in order: outline, metal, gem.
local function layersOf(frame)
    return frame.testLayers or {}
end

local function file(texture)
    return string.match(texture:GetTexture(), "([^\\]+)%.png$")
end

local function near(want, got)
    assert.truthy(math.abs(want - got) < 0.001, tostring(want) .. " ~= " .. tostring(got))
end

-- Runs OnUpdate on every frame that has one and can be seen, as the game does. Returns how many ran.
local function frame(session, frames, elapsed)
    local ran = 0
    for _, one in ipairs(frames) do
        if one:IsVisible() and one:GetScript("OnUpdate") then
            session:script(one, "OnUpdate", elapsed or 0.1)
            ran = ran + 1
        end
    end
    return ran
end

describe("ArrowArt.lua", function()
    local LOOK = { set = "gilded", shape = "star", metal = "metal:gold", gem = "gem:ruby", size = 2 }

    it("draws an arrow from three pictures, colored and sized by its look", function()
        local ns, session = boot()
        local arrow = ns.ArrowArt.Attach(session.env.UIParent)
        arrow.SetLook(LOOK)
        arrow.SetHeight(25)
        local layers = layersOf(arrow.frame)
        assert.equals(3, #layers)
        assert.equals("drawn-outline", file(layers[1]))
        assert.equals("gilded-star-metal", file(layers[2]))
        assert.equals("gilded-star-gem", file(layers[3]))
        local r, g, b = layers[2]:GetVertexColor()
        near(255 / 255, r)
        near(223 / 255, g)
        near(145 / 255, b)
        near(220 / 255, (layers[3]:GetVertexColor()))
        near(25 * 2 * 256 / 200, arrow.frame:GetWidth()) -- an arrow fills 200 of its picture's 256 pixels
    end)

    it("has no gem on the plain arrow, and falls back to a look it knows", function()
        local ns, session = boot()
        local arrow = ns.ArrowArt.Attach(session.env.UIParent)
        arrow.SetLook({ set = "modern", shape = "arrow", metal = "metal:iron", gem = "gem:ruby" })
        local layers = layersOf(arrow.frame)
        assert.equals("modern-arrow-outline", file(layers[1]))
        assert.equals(false, layers[3]:IsShown())
        arrow.SetLook({ set = "gone", shape = "gone", metal = "gone", gem = 5 })
        assert.equals("modern-round-metal", file(layers[2]))
        assert.equals(true, layers[3]:IsShown())
        near(235 / 255, (layers[2]:GetVertexColor()))
    end)

    it("takes V2 colors, the accent and a gradient's middle, and names a look", function()
        local ns = boot()
        local Art = ns.ArrowArt
        local want = ns.Tints.Stops("color:azure:50")[1]
        near(want[1], (Art.Color("color:azure:50", "metal")))
        local gradient = ns.GradientData.gradients[1]
        local r = Art.Color("gradient:" .. gradient.key, "gem")
        near((ns.Tints.At(gradient.stops, 0.5)), r)
        assert.equals("Gilded Star, Gold with Ruby", Art.Label(LOOK))
        assert.equals(
            "Flat Plain, Azure 50",
            Art.Label({ set = "flat", shape = "arrow", metal = "color:azure:50", gem = "gem:ruby" })
        )
        assert.equals(8, #Art.METALS)
        assert.equals(14, #Art.GEMS)
    end)

    it("shows only with an angle, turns all layers, and sets the same angle once", function()
        local ns, session = boot()
        local arrow = ns.ArrowArt.Attach(session.env.UIParent)
        arrow.SetLook(LOOK)
        assert.equals(false, arrow.frame:IsShown())
        arrow.SetAngle(1.5)
        assert.equals(true, arrow.frame:IsShown())
        local layers = layersOf(arrow.frame)
        for _, layer in ipairs(layers) do
            assert.equals(1.5, layer:GetRotation())
        end
        local calls = 0
        layers[1].SetRotation = function()
            calls = calls + 1
        end
        arrow.SetAngle(1.5)
        assert.equals(0, calls)
        arrow.SetAngle(nil)
        assert.equals(false, arrow.frame:IsShown())
        arrow.SetShown(false)
        arrow.SetAngle(1)
        assert.equals(false, arrow.frame:IsShown())
        arrow.SetShown(true)
        assert.equals(true, arrow.frame:IsShown())
    end)

    it("passes a secret angle on without reading it", function()
        local ns, session = boot()
        local arrow = ns.ArrowArt.Attach(session.env.UIParent)
        arrow.SetLook(LOOK)
        local secret = Harness.secret(2)
        arrow.SetAngle(1)
        arrow.SetAngle(secret)
        arrow.SetAngle(secret)
        assert.equals(true, arrow.frame:IsShown())
        assert.equals(true, rawequal(secret, layersOf(arrow.frame)[2]._rotation))
        arrow.SetAngle(1) -- not taken for the angle before the secret one
        assert.equals(1, layersOf(arrow.frame)[2]._rotation)
    end)

    describe("seen from the side", function()
        local BODY = 4 * 12 -- the outline six times, the metal's edge five times and its lit top
        local TILTED =
            { set = "gilded", shape = "star", metal = "metal:gold", gem = "gem:ruby", size = 1, view = "tilted" }

        -- The frame it lies in, found by its textures: made last, more than three.
        local function lying(ns, session, look)
            local made
            local create = session.env.CreateFrame
            session.env.CreateFrame = function(...)
                local side = create(...)
                made = side
                return side
            end
            local arrow = ns.ArrowArt.Attach(session.env.UIParent)
            arrow.SetHeight(200)
            arrow.SetLook(look)
            session.env.CreateFrame = create
            return arrow, made
        end

        -- The pieces of the body and those of the inlay: the body's facets were made first, four for each sheet.
        local function parts(side)
            local body, inlay = {}, {}
            for i, texture in ipairs(layersOf(side)) do
                table.insert(i <= BODY and body or inlay, texture)
            end
            return body, inlay
        end

        -- Where a corner of a texture ends up, from the middle of the arrow.
        local function corner(texture, index)
            local _, _, _, x, y = texture:GetPoint(1)
            local offset = texture._vertexOffset[index]
            local right, low = index >= 3, index % 2 == 0
            return x + (right and texture:GetWidth() or 0) + offset[1],
                y - (low and texture:GetHeight() or 0) + offset[2]
        end

        it("shows instead of the flat one, which makes nothing for it until then", function()
            local ns, session = boot()
            local arrow, side = lying(ns, session, TILTED)
            local flat = layersOf(arrow.frame)
            assert.equals(3, #flat)
            assert.equals(false, side:IsShown())
            arrow.SetAngle(1)
            assert.equals(true, side:IsVisible())
            for _, layer in ipairs(flat) do
                assert.equals(false, layer:IsShown())
            end
            local above = { set = "gilded", shape = "star", metal = "metal:gold", gem = "gem:ruby", view = "above" }
            arrow.SetLook(above)
            assert.equals(false, side:IsShown())
            assert.equals(true, flat[3]:IsShown())
            assert.equals(1, flat[1]:GetRotation())
            assert.equals(3, #layersOf((ns.ArrowArt.Attach(session.env.UIParent)).frame))
        end)

        it("joins its facets without a gap at every angle, each one flat", function()
            local ns, session = boot()
            local arrow, side = lying(ns, session, TILTED)
            for step = 0, 24 do
                arrow.SetAngle(step * math.pi / 12)
                local all = parts(side)
                assert.equals(BODY, #all)
                for first = 1, #all, 4 do
                    local tipLeft, tipRight, footLeft, footRight = unpack(all, first, first + 3)
                    local x, y = corner(tipLeft, 4) -- the peak, where all four meet
                    for _, other in ipairs({ { tipRight, 2 }, { footLeft, 3 }, { footRight, 1 } }) do
                        local ox, oy = corner(other[1], other[2])
                        near(x, ox)
                        near(y, oy)
                    end
                    for _, facet in ipairs({ tipLeft, tipRight, footLeft, footRight }) do
                        local ulx, uly = corner(facet, 1)
                        local llx, lly = corner(facet, 2)
                        local urx, ury = corner(facet, 3)
                        local lrx, lry = corner(facet, 4)
                        near(ulx + lrx, llx + urx) -- opposite corners: a parallelogram has no crease
                        near(uly + lry, lly + ury)
                    end
                end
            end
        end)

        it("sets the stone into the body: level, in one place, under the peak", function()
            local ns, session = boot()
            local arrow, side = lying(ns, session, TILTED)
            for step = 0, 24 do
                local angle = step * math.pi / 12
                arrow.SetAngle(angle)
                local body, inlay = parts(side)
                local peakX, peakY = corner(body[BODY - 3], 4) -- of the lit metal, where its four facets meet
                local seats, stones = 0, 0
                for _, texture in ipairs(inlay) do
                    local ulx, uly = corner(texture, 1)
                    local llx, lly = corner(texture, 2)
                    local urx, ury = corner(texture, 3)
                    local lrx, lry = corner(texture, 4)
                    near(ulx + lrx, llx + urx)
                    near(uly + lry, lly + ury)
                    local name = file(texture)
                    local middleX, middleY = (ulx + lrx) / 2, (uly + lry) / 2
                    if string.find(name, "^seat") then
                        seats = seats + 1
                        near(peakX, middleX)
                        assert.truthy(middleY <= peakY + 0.01) -- never over the arrow
                        near(uly, ury) -- it is round, so it keeps its light where it is
                    elseif string.find(name, "^cut") then
                        stones = stones + 1
                        assert.truthy(math.abs(middleX - peakX) < 2 and math.abs(middleY - peakY) < 10)
                        -- It turns with the arrow, and is seen from the side as the arrow is.
                        local long = math.sqrt((urx - ulx) ^ 2 + ((ury - uly) / 0.6) ^ 2)
                        near(texture:GetWidth(), long)
                        near(math.sin(angle), (ury - uly) / 0.6 / long)
                    end
                end
                assert.equals(4, seats)
                assert.equals(2, stones)
            end
        end)

        it("never lights a facet brighter than its color, and keeps the light where it is", function()
            local ns, session = boot()
            local arrow, side = lying(ns, session, TILTED)
            local gold = { ns.ArrowArt.Color("metal:gold", "metal") }
            local seen = {}
            for step = 0, 11 do
                arrow.SetAngle(step * math.pi / 6)
                for _, texture in ipairs(layersOf(side)) do
                    if string.find(file(texture), "metal") then
                        local r = texture:GetVertexColor()
                        assert.truthy(r <= gold[1] + 0.0001 and r > 0)
                        seen[string.format("%.3f", r)] = true
                    end
                end
            end
            local count = 0
            for _ in pairs(seen) do
                count = count + 1
            end
            assert.truthy(count > 6)
        end)

        it("is seen from above while the angle is secret, and has no inset on the plain arrow", function()
            local ns, session = boot()
            local plain = { set = "flat", shape = "arrow", metal = "metal:gold", gem = "gem:ruby", view = "tilted" }
            local arrow, side = lying(ns, session, plain)
            local secret = Harness.secret(2)
            arrow.SetAngle(secret)
            assert.equals(false, side:IsShown())
            assert.equals(true, rawequal(secret, layersOf(arrow.frame)[1]._rotation))
            arrow.SetAngle(2)
            assert.equals(true, side:IsShown())
            assert.equals(false, layersOf(arrow.frame)[1]:IsShown())
            for _, texture in ipairs(layersOf(side)) do
                if texture:IsShown() then
                    assert.falsy(string.find(file(texture), "gem"))
                end
            end
        end)

        it("has a stone for every shape with a gem", function()
            local ns = boot()
            for _, shape in ipairs(ns.ArrowArt.SHAPES) do
                assert.equals(ns.ArrowArt.HasGem(shape.id), ns.ArrowTilt.STONES[shape.id] ~= nil)
            end
        end)

        it("is for the arrows that show the way alone", function()
            local ns = boot()
            assert.equals("tilted", ns.Arrows.Look("all").view)
            assert.equals("tilted", ns.Arrows.Look("polestar").view)
            assert.equals("above", ns.Arrows.Look("minimap").view)
            assert.equals("above", ns.Arrows.Look("map").view)
        end)
    end)

    it("uses a released arrow again, as good as new", function()
        local ns, session = boot()
        local arrow = ns.ArrowArt.Attach(session.env.UIParent)
        arrow.SetLook(LOOK)
        arrow.SetAngle(1)
        arrow.frame:SetScale(3)
        arrow.SetShown(false)
        local was = arrow.frame
        arrow.Release()
        assert.equals(false, was:IsShown())
        local again = ns.ArrowArt.Attach(session.env.Minimap, { layer = "OVERLAY", level = 4 })
        assert.equals(was, again.frame)
        assert.equals(session.env.Minimap, was:GetParent())
        assert.equals(1, was:GetScale())
        assert.equals(session.env.Minimap:GetFrameLevel() + 4, was:GetFrameLevel())
        again.SetAngle(1)
        assert.equals(true, was:IsShown())
    end)
end)

describe("Arrows.lua", function()
    -- A target that writes down what it is told.
    local function target(ns, more)
        local log = {}
        local one = {
            id = "map2",
            label = "Test",
            on = function(look)
                log[#log + 1] = "on " .. look.shape
            end,
            repaint = function(look)
                log[#log + 1] = "repaint " .. look.shape
            end,
            off = function()
                log[#log + 1] = "off"
            end,
        }
        for key, value in pairs(more or {}) do
            one[key] = value
        end
        local handle = ns.Arrows.Register(one)
        return function()
            local out = table.concat(log, ", ")
            log = {}
            return out
        end,
            handle
    end

    it("tells a target when it goes on, looks different and goes off, and nothing while it is off", function()
        local ns, _, dui = boot()
        local log = target(ns)
        ns.Set("arrows.all.shape", "star")
        dui.fake.fire("StyleChanged")
        assert.equals("", log())
        ns.Set("arrows.map2.on", true)
        assert.equals("on star", log())
        assert.equals(true, ns.Arrows.IsLive("map2"))
        ns.Set("arrows.all.shape", "heart")
        assert.equals("repaint heart", log())
        ns.Set("arrows.map2.on", false)
        assert.equals("off", log())
        assert.equals(false, ns.Arrows.IsLive("map2"))
    end)

    it("follows another profile, which tells of no setting that changed", function()
        local ns, _, dui = boot({ saved = { Lustre = { arrows = { map2 = { on = false } } } } })
        local log = target(ns)
        dui.fake.saved.Lustre.arrows.map2.on = true
        dui.fake.fire("StyleChanged")
        assert.equals("on round", log())
        dui.fake.saved.Lustre.arrows.map2.on = false
        dui.fake.fire("StyleChanged")
        assert.equals("off", log())
    end)

    it("starts a saved one at login, not before", function()
        local ns, _, dui = boot({ noLogin = true, saved = { Lustre = { arrows = { map2 = { on = true } } } } })
        local log = target(ns)
        assert.equals("", log())
        dui.fake.login()
        assert.equals("on round", log())
    end)

    it("gives an arrow the look of all, or its own", function()
        local ns = boot()
        ns.Set("arrows.minimap.shape", "heart")
        assert.equals("round", ns.Arrows.Look("minimap").shape)
        ns.Set("arrows.minimap.own", true)
        assert.equals("heart", ns.Arrows.Look("minimap").shape)
        assert.equals("round", ns.Arrows.Look("map").shape)
        ns.Set("arrows.all.size", 99)
        assert.equals(ns.Arrows.MAX_SIZE, ns.Arrows.Look("map").size)
        assert.equals(false, ns.Arrows.HasOwn("all"))
    end)

    it("leaves a target alone while it is not available, and says why", function()
        local ns = boot()
        local there = false
        local log, handle = target(ns, {
            available = function()
                return there, "Not loaded."
            end,
        })
        ns.Set("arrows.map2.on", true)
        assert.equals("", log())
        local ok, why = ns.Arrows.Available("map2")
        assert.equals(false, ok)
        assert.equals("Not loaded.", why)
        there = true
        handle.Refresh()
        assert.equals("on round", log())
        there = false
        handle.Refresh()
        assert.equals("off", log())
    end)

    it("takes an error in available() for a no", function()
        local ns = boot()
        target(ns, {
            available = function()
                error("no")
            end,
        })
        local ok, why = ns.Arrows.Available("map2")
        assert.equals(false, ok)
        assert.equals("string", type(why))
    end)

    it("puts a target back after its first error and never runs it again, the others go on", function()
        local ns, _, _, _, frames = boot()
        local log, handle = target(ns, {
            repaint = function()
                error("broken by the spec")
            end,
        })
        ns.Set("arrows.map2.on", true)
        ns.Set("arrows.minimap.on", true)
        log()
        ns.Set("arrows.all.shape", "star")
        assert.equals("off", log())
        assert.truthy(string.find(ns.arrowMap2Error, "broken by the spec", 1, true))
        assert.equals(false, (ns.Arrows.Available("map2")))
        local ran = false
        handle.Guard(function()
            ran = true
        end)()
        assert.equals(false, ran)
        ns.Set("arrows.map2.on", false)
        ns.Set("arrows.map2.on", true)
        assert.equals("", log())
        assert.equals(true, ns.Arrows.IsLive("minimap"))
        assert.equals(nil, ns.arrowMinimapError)
        assert.truthy(#frames() > 0)
    end)

    it("refuses two targets with one id", function()
        local ns = boot()
        assert.equals(false, (pcall(ns.Arrows.Register, { id = "minimap", label = "Again" })))
        assert.equals(false, (pcall(ns.Arrows.Register, { id = "all", label = "All" })))
    end)
end)

describe("MapArrows.lua", function()
    it("does nothing at all while both arrows are off", function()
        local ns, session, dui, map, frames = boot()
        map.frame:Show()
        dui.fake.fire("StyleChanged")
        assert.equals(0, #frames())
        assert.equals(0, map.pin.sets)
        assert.equals(0, map.asked)
        assert.equals(nil, map.frame:GetScript("OnShow"))
        assert.equals(false, ns.Arrows.IsLive("minimap"))
        assert.equals(0, frame(session, frames()))
    end)

    describe("on the minimap", function()
        local function arrowOf(session, frames)
            for _, one in ipairs(frames) do
                if one:GetParent() == session.env.Minimap and #layersOf(one) == 3 then
                    return one
                end
            end
        end

        it("lies over the map and turns with the player", function()
            local ns, session, _, map, frames = boot()
            ns.Set("arrows.minimap.on", true)
            local arrow = arrowOf(session, frames())
            assert.equals(true, arrow:IsVisible())
            assert.truthy(arrow:GetFrameLevel() > session.env.Minimap:GetFrameLevel())
            map.facing = 2
            assert.equals(1, frame(session, frames()))
            assert.equals(2, layersOf(arrow)[1]:GetRotation())
            session:setCVar("rotateMinimap", "1") -- the map turns instead
            frame(session, frames())
            assert.equals(0, layersOf(arrow)[1]:GetRotation())
        end)

        it("hides where the game does not say which way the player looks, and takes a secret one", function()
            local ns, session, _, map, frames = boot()
            ns.Set("arrows.minimap.on", true)
            local arrow = arrowOf(session, frames())
            map.facing = nil
            frame(session, frames())
            assert.equals(false, arrow:IsShown())
            map.facing = Harness.secret(1)
            frame(session, frames())
            assert.equals(true, arrow:IsShown())
            assert.equals(nil, ns.arrowMinimapError)
        end)

        it("is gone without a trace when switched off, and comes back in the same frames", function()
            local ns, session, _, _, frames = boot()
            ns.Set("arrows.minimap.on", true)
            local arrow, made = arrowOf(session, frames()), #frames()
            ns.Set("arrows.minimap.on", false)
            assert.equals(false, arrow:IsShown())
            assert.equals(0, frame(session, frames()))
            ns.Set("arrows.minimap.on", true)
            assert.equals(made, #frames())
            assert.equals(true, arrow:IsVisible())
        end)
    end)

    describe("on the world map", function()
        local function open(opts)
            local ns, session, dui, map, frames = boot(opts)
            ns.Set("arrows.map.on", true)
            local arrow
            for _, one in ipairs(frames()) do
                if one:GetParent() == map.canvas and #layersOf(one) == 3 then
                    arrow = one
                end
            end
            map.frame:Show()
            return ns, session, map, frames, arrow, dui
        end

        it("draws ours where the player is and clears the game's, at one size at every zoom", function()
            local _, session, map, frames, arrow = open()
            assert.equals(true, arrow:IsVisible())
            assert.equals(1, layersOf(arrow)[1]:GetRotation())
            assert.truthy(string.find(map.pin.picture, "arrows\\clear.png", 1, true))
            assert.truthy(arrow:GetFrameLevel() > map.pin:GetFrameLevel())
            local point, to, corner, x, y = arrow:GetPoint(1)
            assert.equals("CENTER", point)
            assert.equals(map.canvas, to)
            assert.equals("TOPLEFT", corner)
            near(250, x)
            near(-300, y)
            map.zoom = 2
            frame(session, frames())
            near(0.5, arrow:GetScale())
            _, _, _, x, y = arrow:GetPoint(1)
            near(500, x) -- in the arrow's own units, half as large
            near(-600, y)
        end)

        it("does nothing while the map is closed", function()
            local _, session, map, frames = open()
            map.frame:Hide()
            local asked = map.asked
            assert.equals(0, frame(session, frames()))
            assert.equals(asked, map.asked)
        end)

        it("asks for the position 20 times a second, and at once on another map", function()
            local _, session, map, frames = open()
            local asked = map.asked
            for _ = 1, 4 do
                frame(session, frames(), 0.01)
            end
            assert.equals(asked, map.asked)
            frame(session, frames(), 0.02)
            assert.equals(asked + 1, map.asked)
            map.id = 2
            frame(session, frames(), 0.001)
            assert.equals(asked + 2, map.asked)
        end)

        it("gives the game's arrow back where the game does not tell, and takes over again after it", function()
            local ns, session, map, frames, arrow = open()
            for _, case in ipairs({ "nowhere", "corner", "secret", "facing" }) do
                map.x, map.y, map.facing = 0.25, 0.5, 1
                if case == "nowhere" then
                    map.x = nil
                elseif case == "corner" then
                    map.x, map.y = 0, 0
                elseif case == "secret" then
                    map.x = Harness.secret(0.25)
                else
                    map.facing = nil
                end
                frame(session, frames())
                assert.equals(false, arrow:IsShown(), case)
                assert.equals("UI-WorldMapArrow", map.pin.picture, case)
                map.x, map.y, map.facing = 0.25, 0.5, 1
                frame(session, frames())
                assert.equals(true, arrow:IsShown(), case)
            end
            assert.equals(nil, ns.arrowMapError)
        end)

        it("stays off a map that shows no icons, where the game hides its own arrow", function()
            local ns, session, map, frames, arrow = open()
            map.id, map.hidesIcons = 2, true
            frame(session, frames())
            assert.equals(false, arrow:IsShown())
            assert.equals("UI-WorldMapArrow", map.pin.picture)
            for _, answer in ipairs({ "none", "secret", "no call" }) do
                map.hidesIcons = answer == "secret" and Harness.secret(true) or nil
                if answer == "no call" then
                    session.env.C_Map.GetMapDisplayInfo = nil
                end
                frame(session, frames())
                assert.equals(true, arrow:IsShown(), answer)
            end
            assert.equals(nil, ns.arrowMapError)
        end)

        it("sets the picture only when it changes, and again each time the map opens", function()
            local _, session, map, frames = open()
            for _ = 1, 5 do
                frame(session, frames())
            end
            assert.equals(1, map.pin.sets)
            map.frame:Hide()
            map.pin.picture = "UI-WorldMapArrow"
            map.frame:Show()
            assert.truthy(string.find(map.pin.picture, "clear", 1, true))
        end)

        it("puts the game's name back when switched off, and says what to do if that is not enough", function()
            local ns, session, map, frames, arrow = open()
            local target
            for _, one in ipairs(ns.Arrows.TARGETS) do
                target = one.id == "map" and one or target
            end
            assert.equals(nil, target.note())
            ns.Set("arrows.map.on", false)
            assert.equals("UI-WorldMapArrow", map.pin.picture)
            assert.equals(false, arrow:IsShown())
            assert.equals(0, frame(session, frames()))
            assert.truthy(string.find(target.note(), "/reload", 1, true))
        end)

        it("does the same after an error", function()
            local ns, session, map, frames, arrow = open()
            map.breaks = true
            frame(session, frames())
            assert.truthy(string.find(ns.arrowMapError, "broken by the spec", 1, true))
            assert.equals("UI-WorldMapArrow", map.pin.picture)
            assert.equals(false, arrow:IsShown())
            assert.equals(0, frame(session, frames()))
        end)

        it("gives the game's arrow back when the first thing after opening the map again fails", function()
            local ns, _, map = open()
            map.frame:Hide()
            map.breaks = true
            map.frame:Show()
            assert.truthy(ns.arrowMapError)
            assert.equals("UI-WorldMapArrow", map.pin.picture)
        end)

        it("leaves the game's arrow alone until the map opens, and works without its pin", function()
            local ns, _, _, map = boot()
            ns.Set("arrows.map.on", true)
            assert.equals(0, map.pin.sets)
            map.noPin = true
            map.frame:Show()
            assert.equals(0, map.pin.sets)
            assert.equals(nil, ns.arrowMapError)
        end)

        it("is not offered without a map it knows", function()
            local ns = boot({ noMap = true })
            ns.Set("arrows.map.on", true)
            assert.equals(false, ns.Arrows.IsLive("map"))
            local ok, why = ns.Arrows.Available("map")
            assert.equals(false, ok)
            assert.truthy(string.find(why, "world map", 1, true))
        end)
    end)
end)
