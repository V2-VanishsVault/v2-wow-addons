-- A metal's surface over a border in a color of its own, and Jeweled's gems in theirs (ADR-0118).
local B = dofile("tests/stubs/borders.lua")(Harness, assert)
local FACE = "metal\\radial-polished-aluminum"
local LIFT = 0.18

local function boot(style, more, opts)
    local lustre = { borderColor = "color:azure:50", borderFinish = "polished" }
    for key, value in pairs(more or {}) do
        lustre[key] = value
    end
    opts = opts or {}
    opts.lustre = lustre
    return B.boot(style, opts)
end

local function isFace(texture)
    return string.find(tostring(texture:GetTexture()), "aluminum", 1, true) ~= nil
end

-- The face's textures that are laid, and the frame they are on.
local function faces(made)
    local out = {}
    for _, texture in ipairs(made) do
        if texture:IsShown() and isFace(texture) then
            out[#out + 1] = texture
        end
    end
    return out, out[1] and out[1]:GetParent()
end

local function near(want, got)
    assert.truthy(math.abs(want - got) < 0.002, want .. " is not " .. got)
end

local function lifted(value)
    return value + (1 - value) * LIFT
end

describe("the finish of a border with a color", function()
    it("lays a bright face in the border's own color on every such style, and none for None", function()
        for _, style in ipairs({ "bezel", "neon", "double", "jewel" }) do
            local t = boot("Lustre:" .. style)
            local s = t.shell()
            local made = B.record(t, s)
            t.layout(s)
            local laid, gate = faces(made)
            assert.equals(4, #laid)
            assert.truthy(laid[1]:GetTexture():find(FACE, 1, true))
            assert.equals(1, gate:GetAlpha())
            assert.equals(s:GetFrameLevel(), gate:GetFrameLevel())
            local want = t.ns.Tints.Stops("color:azure:50")[1]
            local r, g, b = laid[1]:GetVertexColor()
            near(lifted(want[1]), r)
            near(lifted(want[2]), g)
            near(lifted(want[3]), b)
            t.ns.Set("borderFinish", "none")
            t.layout(s)
            assert.equals(0, #faces(made))
            assert.equals(nil, t.ns.bordersError)
        end
    end)

    it("has a face for each finish, and none for a word it does not know", function()
        local t = boot("Lustre:bezel")
        local s = t.shell()
        local made = B.record(t, s)
        for id, file in pairs({
            brushed = "circular%-brushed",
            polished = "radial%-polished",
            ["high-polish"] = "radial%-high%-polish",
        }) do
            t.ns.Set("borderFinish", id)
            t.layout(s)
            assert.truthy(faces(made)[1]:GetTexture():find(file))
            assert.truthy(t.ns.TextureManifest["metal/" .. t.ns.Metal.FinishFace(id)])
        end
        t.ns.Set("borderFinish", "from-a-newer-version")
        t.layout(s)
        assert.equals(0, #faces(made))
    end)

    it("makes nothing while there is no finish", function()
        local t = boot("Lustre:bezel", { borderFinish = "none" })
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s)
        assert.equals(8, #made) -- the shading's own pieces
        assert.equals(false, t.ns.Metal.IsOn(s.layer.lustreRing))
    end)

    it("runs all colors of a gradient through the long edges, without a gap", function()
        local t = boot("Lustre:bezel", { borderColor = "accent" }, {
            general = { accentStops = B.SWEEP },
            before = B.painter,
        })
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s)
        local laid = faces(made)
        assert.equals(6, #laid) -- two pieces for the top, two for the bottom, two sides
        local rows = {}
        for _, texture in ipairs(laid) do
            local _, _, _, x, y = texture:GetPoint(1)
            local _, _, _, x2 = texture:GetPoint(2)
            if x2 and x2 - x > 10 then
                rows[y] = rows[y] or {}
                table.insert(rows[y], { x, x2 })
            end
        end
        local count = 0
        for _, row in pairs(rows) do
            table.sort(row, function(a, b)
                return a[1] < b[1]
            end)
            assert.equals(2, #row)
            assert.equals(row[1][2], row[2][1])
            assert.equals(50, row[1][2]) -- the middle of 100
            count = count + 1
        end
        assert.equals(2, count)
        assert.equals(nil, t.ns.bordersError)
    end)

    it("lays a gradient in one piece while the frame has no width we can read", function()
        local t = boot("Lustre:bezel", { borderColor = "accent" }, {
            general = { accentStops = B.SWEEP },
            before = B.painter,
        })
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s, { w = 0 })
        assert.equals(4, #faces(made))
    end)

    it("steps back for aggro, so the band is red under the brushing", function()
        local t = boot("Lustre:bezel")
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s)
        local _, gate = faces(made)
        s.opts.borderColor, s.opts.bandColor = B.RED, B.DIM
        t.Style.PaintShellColors(s)
        assert.equals(0, gate:GetAlpha())
        local r, g, b = s.band.TOP:GetVertexColor()
        assert.truthy(r >= 0.8 and g == 0 and b == 0)
        s.opts.borderColor, s.opts.bandColor = nil, nil
        t.Style.PaintShellColors(s)
        assert.equals(1, gate:GetAlpha())
    end)

    it("steps back by a secret flag, for one color and for a gradient", function()
        for _, stops in ipairs({ false, B.SWEEP }) do
            local t = boot("Lustre:bezel", stops and { borderColor = "accent" } or nil, {
                general = { accentStops = stops or nil },
                before = B.painter,
            })
            local s = t.shell()
            local made = B.record(t, s)
            t.layout(s)
            local _, gate = faces(made)
            local calls = {}
            gate.SetAlphaFromBoolean = function(_, flag, on, off)
                calls[#calls + 1] = { flag, on, off }
            end
            local flag = Harness.secret(true)
            t.Style.ShellColorsFromBoolean(s, flag, B.RED, B.DIM)
            assert.equals(1, #calls)
            assert.equals(0, calls[1][2]) -- gone when it is aggro
            assert.equals(1, calls[1][3])
            assert.equals(nil, t.ns.bordersError)
        end
    end)

    it("keeps its color in the band under it, at the corners and at an angled end", function()
        local t = boot("Lustre:bezel")
        local s, frame = t.shell()
        frame.slant = { side = "left", cut = 10 }
        t.layout(s)
        assert.truthy(s.bandSlant.left:GetTexture():find("aluminum", 1, true))
        local want = t.ns.Tints.Stops("color:azure:50")[1]
        near(lifted(want[1]), (s.bandSlant.left:GetVertexColor()))
        t.ns.Set("borderFinish", "none")
        t.Style.PaintShellColors(s)
        assert.equals(nil, tostring(s.bandSlant.left:GetTexture()):find("aluminum", 1, true))
    end)

    it("cuts a thick border's corners from the face too", function()
        local t = boot("Lustre:bezel")
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s, { borderPx = 14, cornerPx = 12, h = 60 })
        assert.equals(8, #faces(made))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("goes back to the plain color on a frame that gets too small for a face", function()
        local t = boot("Lustre:bezel")
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s)
        t.layout(s, { w = 10, h = 40 })
        assert.equals(0, #faces(made))
        assert.equals(false, t.ns.Metal.IsOn(s.layer.lustreRing))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("goes away with the style, and comes back", function()
        local t = boot("Lustre:bezel")
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s)
        t.pick("daylight")
        assert.equals(0, #faces(made))
        t.pick("Lustre:double")
        t.layout(s)
        assert.equals(4, #faces(made))
        t.pick("Lustre:metal")
        t.layout(s)
        assert.equals(0, #faces(made))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("is on nameplates, and steps back for aggro there", function()
        local t, plate, Body = B.plateBoot("Lustre:bezel", {
            lustre = { borderColor = "color:azure:50", borderFinish = "brushed" },
        })
        local made = B.record(t, plate.holder, plate.over)
        Body.Layout(plate)
        local laid, gate = faces(made)
        assert.equals(4, #laid)
        assert.equals(1, gate:GetAlpha())
        plate.borderColor, plate.bandColor = B.RED, B.DIM
        Body.Paint(plate)
        assert.equals(0, gate:GetAlpha())
        plate.borderColor, plate.bandColor = nil, nil
        Body.Paint(plate)
        assert.equals(1, gate:GetAlpha())
        assert.equals(nil, t.ns.bordersError)
    end)

    it("makes no face on a nameplate in a fight, and draws it after", function()
        local t, plate, Body = B.plateBoot("Lustre:bezel", { lustre = { borderColor = "color:azure:50" } })
        local made = B.record(t, plate.holder, plate.over)
        Body.Layout(plate)
        t.ns.Set("borderFinish", "brushed")
        for _, texture in ipairs(made) do
            texture:Hide()
        end
        local before = #made
        t.session:setCombat(true)
        Body.Layout(plate)
        assert.equals(before, #made)
        t.session:setCombat(false)
        Body.Layout(plate)
        assert.equals(4, #faces(made))
    end)

    it("turns round a portrait as a collar in the same colors", function()
        for _, art in ipairs({ false, "square" }) do
            for _, stops in ipairs({ false, B.SWEEP }) do
                local t, s, frame, Socket = B.socketBoot("Lustre:bezel", {
                    lustre = { borderColor = stops and "accent" or "color:azure:50", borderFinish = "polished" },
                    general = { accentStops = stops or nil },
                    before = B.painter,
                })
                t.layout(s)
                s.join.band:SetSize(40, 40)
                s.join.band:SetTexture("ring")
                local made = B.record(t, frame.socket)
                Socket.Layout(frame, { half = 20, shapeArt = art or nil })
                local laid, gate = faces(made)
                assert.truthy(#laid > 0)
                assert.equals(1, gate:GetAlpha())
                s.join.color = B.RED
                t.Style.PaintJoin(s.join, s)
                assert.equals(0, gate:GetAlpha())
                s.join.color = nil
                t.Style.PaintJoin(s.join, s)
                assert.equals(1, gate:GetAlpha())
                local flag, asked = Harness.secret(true), 0
                gate.SetAlphaFromBoolean = function(_, _, on, off)
                    asked = asked + 1
                    assert.equals("0 1", on .. " " .. off)
                end
                t.Style.JoinBandFromBoolean(s.join, s, flag, B.RED)
                assert.equals(1, asked)
                Socket.Layout(frame, nil)
                assert.equals(0, #faces(made))
                assert.equals(nil, t.ns.bordersError)
            end
        end
    end)

    it("always offers None", function()
        local t = B.boot("Lustre:bezel", { lustre = { borderFinish = "brushed" } })
        assert.equals(nil, t.ns.Metal.FinishFace("none"))
        assert.equals("none", t.ns.Metal.ColorFinishes()[1].id)
    end)
end)

describe("the gems of Jeweled", function()
    local function color(texture)
        local r, g, b = texture:GetVertexColor()
        return r .. " " .. g .. " " .. b
    end

    local function gems(t, s)
        local made = B.record(t, s)
        t.layout(s, { w = 200, h = 80 })
        local out = {}
        for _, texture in ipairs(made) do
            if texture:GetTexture() == t.ns.Texture("gem") then
                out[#out + 1] = texture
            end
        end
        return out
    end

    it("are a step lighter than the border until they get a color, which is then the exact one", function()
        local t = boot("Lustre:jewel", { borderFinish = "none" })
        local s = t.shell()
        local all = gems(t, s)
        assert.equals(4, #all)
        local azure, teal = t.ns.Tints.Stops("color:azure:50")[1], t.ns.Tints.Stops("color:teal:50")[1]
        near(azure[1] + (1 - azure[1]) * 0.45, (all[1]:GetVertexColor()))
        t.ns.Set("borderGems", "color:teal:50")
        t.layout(s, { w = 200, h = 80 })
        for _, gem in ipairs(all) do
            assert.equals(table.concat(teal, " "), color(gem))
        end
        assert.equals(azure[1], select(2, t.Style.RestColors(s))[1]) -- the border keeps its own
    end)

    it("take a gradient from left to right, and the accent as it changes", function()
        local t = boot("Lustre:jewel", { borderFinish = "none", borderGems = "accent" }, {
            general = { accentStops = B.SWEEP },
        })
        local all = gems(t, t.shell())
        assert.equals("1 0 0", color(all[1])) -- left, right, top, bottom
        assert.equals(1, select(3, all[2]:GetVertexColor()))
        assert.equals(1, select(2, all[3]:GetVertexColor()))
    end)

    it("still turn red with aggro, by a secret flag too", function()
        local t = boot("Lustre:jewel", { borderFinish = "none", borderGems = "color:teal:50" })
        local s = t.shell()
        local all = gems(t, s)
        s.opts.borderColor, s.opts.bandColor = B.RED, B.DIM
        t.Style.PaintShellColors(s)
        local r, g = all[1]:GetVertexColor()
        assert.truthy(r == 1 and g < 0.5)
        s.opts.borderColor, s.opts.bandColor = nil, nil
        t.Style.PaintShellColors(s)
        local on, off
        all[1].SetVertexColorFromBoolean = function(_, _, one, other)
            on, off = one, other
        end
        t.Style.ShellColorsFromBoolean(s, Harness.secret(false), B.RED, B.DIM)
        assert.equals(1, on.r)
        near(t.ns.Tints.Stops("color:teal:50")[1][1], off.r)
    end)
end)
