-- Brushed metal (Metal.lua, drawn through Borders.lua): every metal and finish, threat over it, portraits,
-- nameplates, and that nothing of it stays. How it looks is only to be seen in the game.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)
local RED, DIM = B.RED, B.DIM
local STEEL = "radial-polished-steel"

local function path(name)
    return "Interface\\AddOns\\Lustre\\Textures\\" .. name .. ".png"
end

-- How many textures show with this picture.
local function shown(made, name)
    local n = 0
    for _, texture in ipairs(made) do
        n = n + (texture:GetTexture() == path(name) and texture:IsShown() and texture:GetAlpha() ~= 0 and 1 or 0)
    end
    return n
end

local function optionOf(t, id)
    for _, style in ipairs(t.ns.Borders.STYLES) do
        for _, option in ipairs(style.options or {}) do
            if style.metal and option.id == id then
                return option
            end
        end
    end
end

describe("the Brushed metal border", function()
    it("lays the picked face and its brushing on the four edges, with the bevel over them", function()
        local t = B.boot("Lustre:metal", { lustre = {} })
        local s = t.shell()
        local made = B.record(t, s)
        local ring = t.layout(s)
        assert.equals(4, shown(made, "metal\\" .. STEEL))
        assert.equals(4, shown(made, "metal-brush"))
        assert.equals(4, shown(made, "bezel-strip"))
        local _, bevel = ring.TOP:GetDrawLayer()
        assert.equals(5, bevel)
        assert.equals(t.ns.Metal.Mean(STEEL), B.band(t, nil, true)) -- DaylightUI's band under it
        assert.equals(nil, t.ns.bordersError)
    end)

    it("has every metal in every finish, and each has its picture", function()
        local t = B.boot("Lustre:metal", { lustre = {} })
        local metal, gemstone, finish = optionOf(t, "metal"), optionOf(t, "gemstone"), optionOf(t, "finish")
        local s = t.shell()
        local made = B.record(t, s)
        local count = 0
        local both = metal.choices()
        for _, one in ipairs(gemstone.choices()) do
            both[#both + 1] = one
        end
        for _, one in ipairs(both) do
            metal.set(one.id)
            assert.equals(one.id, metal.get())
            for _, face in ipairs(finish.choices()) do
                finish.set(face.id)
                assert.equals(one.id, metal.get())
                assert.equals(face.id, finish.get())
                assert.truthy(t.ns.TextureManifest["metal/" .. face.id])
                t.layout(s)
                assert.equals(4, shown(made, "metal\\" .. face.id))
                count = count + 1
            end
        end
        assert.equals(69, count)
        assert.equals(nil, t.ns.bordersError)
    end)

    it("keeps the finish when the metal changes, and shows steel for a word it does not know", function()
        local t = B.boot("Lustre:metal", { lustre = { borderMetal = "circular-brushed-gold" } })
        optionOf(t, "metal").set("Copper")
        assert.equals("circular-brushed-copper", t.ns.Get("borderMetal"))
        t.ns.Set("borderMetal", "from-a-newer-version")
        assert.equals(STEEL, optionOf(t, "finish").get())
        assert.equals("Steel", optionOf(t, "metal").get())
        optionOf(t, "metal").set("no such metal")
        assert.equals(STEEL, t.ns.Get("borderMetal"))
    end)

    it("repaints once for another face, and takes no Border color", function()
        local t = B.boot("Lustre:metal", { lustre = {} })
        local before = t.dui.fake.styleRepaints
        t.ns.Set("borderMetal", "radial-polished-gold")
        assert.equals(before + 1, t.dui.fake.styleRepaints)
        t.ns.Set("borderColor", "color:azure:50")
        assert.equals(before + 1, t.dui.fake.styleRepaints)
        t.pick("Lustre:bezel")
        assert.equals(t.ns.Tints.Stops("color:azure:50")[1][1], B.band(t, nil, true)[1])
    end)

    it("clears the face for threat, so DaylightUI's red shows, and puts it back after", function()
        local t = B.boot("Lustre:metal", { lustre = {} })
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s)
        s.opts.borderColor, s.opts.bandColor = RED, DIM
        t.Style.PaintShellColors(s)
        assert.equals(0, shown(made, "metal\\" .. STEEL))
        assert.equals(0.8, (s.band.TOP:GetVertexColor()))
        assert.equals(0, (select(2, s.band.TOP:GetVertexColor())))
        s.opts.borderColor, s.opts.bandColor = nil, nil
        t.Style.PaintShellColors(s)
        assert.equals(4, shown(made, "metal\\" .. STEEL))
    end)

    it("lets the client answer a secret threat flag, again after the frame got another size", function()
        local t = B.boot("Lustre:metal", { lustre = {} })
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s)
        local flag = Harness.secret(true)
        t.Style.ShellColorsFromBoolean(s, flag, RED, DIM)
        local function check()
            local faces = 0
            for _, texture in ipairs(made) do
                if texture:GetTexture() == path("metal\\" .. STEEL) then
                    faces = faces + 1
                    assert.equals(flag, texture._alphaFromBoolean.value)
                    assert.equals(0, texture._alphaFromBoolean.ifTrue)
                    assert.equals(1, texture._alphaFromBoolean.ifFalse)
                end
            end
            assert.equals(4, faces)
            assert.equals(0.8, s.band.TOP._vertexFromBoolean.ifTrue[1])
        end
        check()
        for _, texture in ipairs(made) do
            texture._alphaFromBoolean = nil
        end
        s.layer.lustreOver:GetScript("OnSizeChanged")(s.layer.lustreOver, 300, 60)
        check()
        assert.equals(nil, t.ns.bordersError)
    end)

    it("gives an angled end's band the face too, and its own white back", function()
        local t = B.boot("Lustre:metal", { lustre = {} })
        local s, frame = t.shell()
        frame.slant = { side = "left", cut = 12 }
        t.layout(s)
        local lean = s.bandSlant.left
        assert.equals(path("metal\\" .. STEEL), lean:GetTexture())
        s.opts.borderColor, s.opts.bandColor = RED, DIM
        t.Style.PaintShellColors(s)
        assert.equals("Interface\\Buttons\\WHITE8X8", lean:GetTexture())
        s.opts.borderColor, s.opts.bandColor = nil, nil
        t.Style.PaintShellColors(s)
        assert.equals(path("metal\\" .. STEEL), lean:GetTexture())
        t.pick("daylight")
        assert.equals("Interface\\Buttons\\WHITE8X8", lean:GetTexture())
        assert.equals(nil, t.ns.bordersError)
    end)

    it("shows no hairs on a thin band and no metal on a one pixel band, and cuts thick corners round", function()
        local t = B.boot("Lustre:metal", { lustre = {} })
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s, { borderPx = 4 })
        assert.equals(4, shown(made, "metal\\" .. STEEL))
        assert.equals(0, shown(made, "metal-brush"))
        t.layout(s, { borderPx = 3 })
        assert.equals(0, made.shown())
        t.layout(s, { borderPx = 12, cornerPx = 14 })
        assert.equals(8, shown(made, "metal\\" .. STEEL))
        local masked = 0
        for _, texture in ipairs(made) do
            masked = masked + (texture:GetNumMaskTextures() == 2 and 1 or 0)
        end
        assert.equals(8, masked)
        t.layout(s, { w = 0, h = 0 }) -- a window made before it has a size
        assert.equals(nil, t.ns.bordersError)
    end)

    it("draws nameplates, and none of it over their threat color", function()
        local t, plate, Body = B.plateBoot("Lustre:metal", { lustre = {} })
        local made = B.record(t, plate.holder, plate.over)
        Body.Layout(plate)
        assert.equals(4, shown(made, "metal\\" .. STEEL))
        plate.borderColor, plate.bandColor = RED, DIM
        Body.Paint(plate)
        assert.equals(0, shown(made, "metal\\" .. STEEL))
        assert.equals(0.8, (plate.layers.band.mid:GetVertexColor()))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("turns a round portrait's ring into a collar, red by threat, gone with the portrait", function()
        local t, s, frame, Socket = B.socketBoot("Lustre:metal", { lustre = {} })
        t.layout(s)
        local made = B.record(t, frame.socket)
        local geo = { half = 30, wide = 0, off = 4 }
        Socket.Layout(frame, geo)
        assert.equals(1, shown(made, "metal\\" .. STEEL))
        s.join.color = RED
        t.Style.PaintJoin(s.join, s)
        assert.equals(0, shown(made, "metal\\" .. STEEL))
        s.join.color, s.join.flag = nil, Harness.secret(false)
        t.Style.PaintJoin(s.join, s)
        local face
        for _, texture in ipairs(made) do
            face = texture:GetTexture() == path("metal\\" .. STEEL) and texture or face
        end
        assert.equals(0, face._alphaFromBoolean.ifTrue)
        s.join.flag = nil
        Socket.Layout(frame, nil)
        assert.equals(0, made.shown())
        Socket.Layout(frame, { half = 30, wide = 0, off = 4, shapeArt = "square" })
        assert.equals(4, shown(made, "metal\\" .. STEEL))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("leaves nothing when it is switched off, changed, or after an error", function()
        for _, off in ipairs({
            function(t)
                t.pick("daylight")
            end,
            function(t)
                t.pick("Other:x")
            end,
            B.fail,
        }) do
            local t, s, frame, Socket = B.socketBoot("Lustre:metal", { lustre = {} })
            local made = B.record(t, s, frame.socket)
            t.layout(s, { borderPx = 12, cornerPx = 14 })
            Socket.Layout(frame, { half = 30, wide = 0, off = 4 })
            assert.truthy(made.shown() > 0)
            off(t, s)
            assert.equals(0, made.shown())
            assert.equals(0, t.dui.fake.lookHooks())
            assert.equals(0, #t.dui.fake.held)
            assert.equals(t.Style.BAND, B.band(t, nil, true))
        end
        local t = B.boot("Lustre:metal", { lustre = {} })
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s)
        t.pick("Lustre:bezel")
        t.Style.PaintShellColors(s) -- as every layout of DaylightUI's does first
        t.layout(s)
        assert.equals(0, shown(made, "metal\\" .. STEEL))
        assert.equals(0, shown(made, "metal-brush"))
    end)

    it("draws any face on the page's picture, whatever is picked", function()
        local t = B.boot(nil, { lustre = {} })
        local made = B.record(t)
        local picture = t.ns.Borders.Picture(t.env.UIParent, 100, 28)
        local styles = {}
        for _, style in ipairs(t.ns.Borders.STYLES) do
            styles[style.id] = style
        end
        picture.Set(styles.metal, nil, { face = "radial-polished-gold" })
        assert.equals(4, shown(made, "metal\\radial-polished-gold"))
        picture.Set(styles.metal)
        assert.equals(4, shown(made, "metal\\" .. STEEL))
        picture.Set(styles.bezel, { { 1, 0, 0 } })
        assert.equals(0, shown(made, "metal\\" .. STEEL))
        assert.equals(4, shown(made, "bezel-strip"))
        picture.Set(nil)
        assert.equals(0, shown(made, "bezel-strip"))
        assert.equals(0, t.dui.fake.lookHooks(true))
    end)

    it("keeps the metal on a nameplate whose outline alone has a color, as the focus has", function()
        local t, plate, Body = B.plateBoot("Lustre:metal", { lustre = {} })
        local made = B.record(t, plate.holder, plate.over)
        Body.Layout(plate)
        plate.borderColor = { 0.4, 0.8, 1 }
        Body.Paint(plate)
        assert.equals(4, shown(made, "metal\\" .. STEEL))
        plate.borderColor, plate.bandColor = RED, DIM
        Body.Paint(plate)
        assert.equals(0, shown(made, "metal\\" .. STEEL))
        assert.equals(nil, t.ns.bordersError)
    end)
end)
