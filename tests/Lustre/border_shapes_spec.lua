-- Lustre's borders on the ends of the Shapes page (Shapes/Pieces.lua): every piece lies inside the line of the end, the
-- pieces meet, and an end that goes back leaves none. How it looks: bun scripts/shape-border-sheet.ts, and the game.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)
local BENT = { "spear", "round", "cut", "notch", "saber", "saberup" }
local W, H, T = 200, 60, 8

-- A shell on a frame whose two ends are t.ends, as { left, right } (drawings; nil: straight).
local function boot(style, saved)
    saved = saved or {}
    saved.borderColor = saved.borderColor or "color:azure:50"
    local t = B.boot("Lustre:" .. style, {
        lustre = saved,
        before = function(dui)
            B.glow(dui)
        end,
    })
    local P = t.ns.ShapeProfiles
    t.ends = {}
    function t.Style.GetSlant()
        local l, r = t.ends.left, t.ends.right
        return (l or r) and { side = l and r and "both" or l and "left" or "right", cut = 30 } or nil
    end
    function t.ns.Shapes.EndAt(_, side)
        local id = t.ends[side]
        return id and { shape = id, cut = 20, top = 20 * P.At(id, 0), bottom = 20 * P.At(id, 1) } or nil
    end
    local s, frame = t.shell()
    s:SetSize(W, H)
    s.styleHid, s.shadow = {}, {}
    return t, s, frame
end

local function lay(t, s)
    t.layout(s, { borderPx = T, w = W, h = H })
    assert.equals(nil, t.ns.bordersError)
end

-- The pieces of one end that show, in order: each with its four corners, x from that end and y from the top.
local function pieces(list, side)
    local out, i = {}, 1
    while list[side .. i] do
        local tex = list[side .. i]
        if tex:IsShown() then
            local corners = {}
            for corner = 1, 4 do
                local x, y = tex:GetVertexOffset(corner)
                local right, low = corner > 2, corner % 2 == 0
                x = x + (right and tex:GetWidth() or 0)
                corners[corner] = { side == "LEFT" and x or tex:GetWidth() - x, (low and H or 0) - y }
            end
            out[#out + 1] = { tex = tex, outer = side == "LEFT" and 0 or 2, c = corners }
        end
        i = i + 1
    end
    return out
end

describe("borders on the ends of the Shapes page", function()
    for _, style in ipairs({ "bezel", "neon", "double", "jewel", "metal" }) do
        it("go along the whole end, between the same two lines, without a gap: " .. style, function()
            local t, s = boot(style)
            local P = t.ns.ShapeProfiles
            for _, id in ipairs(BENT) do
                t.ends = { left = id, right = id }
                lay(t, s)
                local ring = s.layer.lustreRing
                for _, side in ipairs({ "LEFT", "RIGHT" }) do
                    assert.falsy(ring[side]:IsShown())
                    local row, y = pieces(ring, side), 1
                    assert.truthy(#row >= 2)
                    for _, one in ipairs(row) do
                        for part, d in pairs({ [one.outer] = 1, [2 - one.outer] = T - 1 }) do
                            for corner = 1, 2 do
                                local at = one.c[part + corner]
                                assert.truthy(math.abs(at[1] - P.Across(id, H, 20, d, at[2])) < 1e-6)
                            end
                        end
                        assert.truthy(math.abs(one.c[one.outer + 1][2] - y) < 1e-6)
                        y = one.c[one.outer + 2][2]
                        assert.truthy(tostring(one.tex:GetTexture()):find("-corner", 1, true))
                        assert.truthy(one.tex:GetWidth() > 0)
                    end
                    assert.truthy(math.abs(y - (H - 1)) < 1e-6)
                end
            end
        end)
    end

    it("leave nothing behind when the end changes or goes straight again", function()
        local t, s = boot("bezel")
        t.ends = { left = "round", right = "round" }
        lay(t, s)
        local ring = s.layer.lustreRing
        assert.equals(12, #pieces(ring, "LEFT"))
        t.ends = { left = "spear", right = "upper" }
        lay(t, s)
        assert.equals(2, #pieces(ring, "LEFT"))
        assert.equals(0, #pieces(ring, "RIGHT"))
        assert.truthy(ring.RIGHT:IsShown()) -- a straight line is one piece
        t.ends = {}
        lay(t, s)
        assert.equals(0, #pieces(ring, "LEFT"))
        assert.truthy(ring.LEFT:IsShown() and ring.TOPLEFT:IsShown())
    end)

    it("have no pieces where the border is as high as the frame, and go with the style", function()
        local t, s = boot("bezel")
        t.ends = { left = "round", right = "round" }
        lay(t, s)
        local ring = s.layer.lustreRing
        t.layout(s, { borderPx = T, w = W, h = 2 * T })
        assert.equals(0, #pieces(ring, "LEFT"))
        lay(t, s)
        assert.equals(12, #pieces(ring, "LEFT"))
        t.pick("daylight")
        assert.equals(nil, t.ns.bordersError)
    end)

    it("lay the metal along the end, under the shading, and take it off again", function()
        for _, tint in ipairs({ false, true }) do
            local t, s = boot("metal", { borderMetal = tint and "tint" or "radial-polished-silver" })
            local made = B.record(t, s, s.layer)
            t.ends = { left = "spear", right = "spear" }
            lay(t, s)
            local face = 0
            for _, tex in ipairs(made) do
                local file = tostring(tex:GetTexture())
                if tex:IsShown() and file:find("metal", 1, true) and not file:find("brush", 1, true) then
                    face = face + 1
                end
            end
            assert.truthy(face >= 4 + 2) -- two pieces at each end, top and bottom
            t.pick("Lustre:bezel")
            lay(t, s)
            assert.equals(0, made.shown("metal-brush"))
        end
    end)

    it("fade with a threat only the client can read, as the other edges do", function()
        for _, style in ipairs({ "bezel", "metal" }) do
            local t, s = boot(style)
            t.ends = { left = "round", right = "spear" }
            lay(t, s)
            local flag, asked = Harness.secret(true), 0
            local ring = s.layer.lustreRing
            for _, side in ipairs({ "LEFT", "RIGHT" }) do
                for _, one in ipairs(pieces(ring, side)) do
                    t.env.hooksecurefunc(one.tex, "SetAlphaFromBoolean", function(_, by)
                        asked = asked + (rawequal(by, flag) and 1 or 0)
                    end)
                end
            end
            t.Style.ShellColorsFromBoolean(s, flag, B.RED, B.DIM)
            assert.equals(nil, t.ns.bordersError)
            assert.equals(12 + 2, asked)
        end
    end)

    it("give Glass the angled ends, and DaylightUI's border at the others", function()
        local t, s = boot("glass")
        local made = B.record(t, s, s.layer)
        t.ends = { left = "upper", right = "lower" }
        lay(t, s)
        assert.truthy(made.shown("glass-strip") > 0)
        t.ends = { left = "upper", right = "spear" }
        lay(t, s)
        assert.equals(0, made.shown("glass-strip"))
        t.ends = { left = "upper", right = "lower" }
        lay(t, s)
        assert.truthy(made.shown("glass-strip") > 0)
    end)

    it("run the shine over the pieces too, each behind its moving mask", function()
        local t, s = boot("bezel", { borderShine = "often" })
        local made = B.record(t, s, s.layer)
        t.ends = { left = "round", right = "round" }
        lay(t, s)
        local seen = 0
        for _, tex in ipairs(made) do
            if tex:IsShown() and tostring(tex:GetTexture()):find("shine-corner", 1, true) then
                seen = seen + 1
                assert.equals("ADD", tex:GetBlendMode())
                assert.equals(1, tex:GetNumMaskTextures())
            end
        end
        assert.equals(24, seen)
    end)
end)
