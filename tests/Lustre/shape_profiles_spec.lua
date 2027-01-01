-- The ends of the shapes for the unit frames (addons/Lustre/Shapes/Profiles.lua): numbers only, so no stub is needed.
-- That the pictures have the same outlines is in scripts/shape-textures.test.ts.
local ns = { me = true }
assert(loadfile("addons/Lustre/Shapes/Profiles.lua"))("Lustre", ns)
local P = ns.ShapeProfiles

-- Every drawing once, with the depth of its end. The straight end is no drawing.
local DRAWN, seen = {}, { flat = true }
for _, shape in ipairs(P.LIST) do
    for _, side in ipairs({ "left", "right" }) do
        local id = P.Inward(shape.id, side)
        if not seen[id] then
            seen[id] = true
            DRAWN[#DRAWN + 1] = { id = id, pick = shape.id }
        end
    end
end

-- How wide the border is at y, measured square to the outline: from a point of the inner line to the nearest of the
-- outer one. The outline goes on inward along the top and the bottom.
local function width(id, H, cut, T, y)
    local x = P.Across(id, H, cut, T, y)
    local least = math.min(y, H - y)
    for i = 0, 2000 do
        local v = H * i / 2000
        least = math.min(least, math.sqrt((x - P.Across(id, H, cut, 0, v)) ^ 2 + (y - v) ^ 2))
    end
    return least
end

describe("the ends of the unit frames", function()
    it("has nine ends, each with a name and a depth within the slider", function()
        local ids = {}
        for _, shape in ipairs(P.LIST) do
            assert.equals(shape, P.Get(shape.id))
            assert.is_true(#shape.name > 0)
            assert.is_true(shape.id == "flat" or (shape.depth >= P.LEAST and shape.depth <= P.MOST))
            ids[#ids + 1] = shape.id
        end
        assert.same({ "flat", "rise", "fall", "spear", "round", "cut", "notch", "saber", "saberup" }, ids)
        assert.is_nil(P.Get("daylight"))
    end)

    it("has eight drawings, each reaching from the very end to its full depth", function()
        assert.equals(8, #DRAWN)
        for _, shape in ipairs(DRAWN) do
            local low, high = 1, 0
            for i = 0, 300 do
                local at = P.At(shape.id, i / 300)
                low, high = math.min(low, at), math.max(high, at)
            end
            assert.is_true(low == 0 and math.abs(high - 1) < 1e-9, shape.id)
        end
    end)

    it("leans an angled end the same way on both sides of a frame", function()
        -- "/" at the right has its upper corner out (0 in), and at the left its lower one.
        local function corners(id, side)
            local drawing = P.Inward(id, side)
            return { P.At(drawing, 0), P.At(drawing, 1) }
        end
        assert.same({ 0, 1 }, corners("rise", "right"))
        assert.same({ 1, 0 }, corners("rise", "left"))
        assert.same({ 1, 0 }, corners("fall", "right"))
        assert.same({ 0, 1 }, corners("fall", "left"))
        for _, id in ipairs({ "flat", "spear", "round", "cut", "notch", "saber", "saberup" }) do
            assert.equals(id, P.Inward(id, "left"))
            assert.equals(id, P.Inward(id, "right"))
        end
    end)

    it("has a saber turned over that is the saber upside down", function()
        for i = 0, 50 do
            assert.is_true(math.abs(P.At("saberup", i / 50) - P.At("saber", 1 - i / 50)) < 1e-9)
            local a, b = P.Across("saberup", 50, 27, 4, i), P.Across("saber", 50, 27, 4, 50 - i)
            assert.is_true(math.abs(a - b) < 1e-9)
        end
    end)

    it("needs no mask and no picture for a straight end", function()
        assert.equals(0, P.Cut("flat", 50))
        assert.equals(0, P.Cut("flat", 50, 0.4))
        assert.equals(4, P.Across("flat", 50, 0, 4, 20))
        assert.is_nil((P.Mask("flat", false, 50, 0, 4)))
        assert.is_nil((P.Picture("flat", false, "left", 80)))
        assert.is_nil((P.Shadow("flat", 50, 0, 4)))
    end)

    it("takes the shape's own depth for none, and keeps to the slider", function()
        assert.equals(20, P.Cut("spear", 50))
        assert.equals(20, P.Cut("spear", 50, 0))
        assert.equals(10, P.Cut("spear", 50, 0.2))
        assert.equals(30, P.Cut("spear", 50, 2))
        assert.equals(7.5, P.Cut("spear", 50, 0.01))
    end)

    it("keeps the border as wide along the shape as elsewhere", function()
        for _, shape in ipairs(DRAWN) do
            for _, H in ipairs({ 31, 50, 80 }) do
                for _, T in ipairs({ 2, 4, 8 }) do
                    local cut = P.Cut(shape.pick, H)
                    for i = 0, 40 do
                        local y = T + (H - 2 * T) * i / 40
                        local wide = width(shape.id, H, cut, T, y)
                        local said = string.format("%s %d, border %d: %.2f at %.1f", shape.id, H, T, wide, y)
                        assert.is_true(wide >= 0.9 * T, said)
                        -- The inside of a notch is a corner, and is wider there.
                        assert.is_true(wide <= (shape.id == "notch" and 1.25 or 1.1) * T, said)
                    end
                end
            end
        end
    end)

    it("leaves an inside with a border thicker than the end is deep, or than the frame", function()
        for _, shape in ipairs(DRAWN) do
            for _, T in ipairs({ 8, 12, 40 }) do
                local _, top, bottom, cut = P.Line(shape.id, 20, P.Cut(shape.pick, 20, 0.15), T)
                assert.is_true(cut > 0 and top + bottom < 20, shape.id)
            end
        end
    end)

    it("lays a mask so that its quarter lies over the end, with the clear rim outside", function()
        -- 50 high, 20 deep: 80 wide, and the rim is 2.5.
        local near, top, bottom, width80 = P.Mask("spear", false, 50, 20, 0)
        assert.same({ -2.5, 0, 0, 80 }, { near, top, bottom, width80 })
        -- One that stops lies the other way: its rim is past the deepest point, the rest reaches out.
        near = P.Mask("spear", true, 50, 20, 0)
        assert.equals(20 + 2.5 - 80, near)
        near, top, bottom, width80 = P.Mask("round", false, 50, 25, 5)
        assert.same({ 2.5, 5, 5, 80 }, { near, top, bottom, width80 })
        near, top, bottom = P.Mask("saber", false, 50, 25, 5)
        assert.same({ 2.5, 0, 5 }, { near, top, bottom })
        near, top, bottom = P.Mask("saberup", false, 50, 25, 5)
        assert.same({ 2.5, 5, 0 }, { near, top, bottom })
    end)

    it("refuses an angled end that was not turned into its drawing", function()
        -- "rise" has no picture, and its line would be that of a saber.
        for _, id in ipairs({ "rise", "fall" }) do
            assert.is_false((pcall(P.Line, id, 50, 25, 4)))
            assert.is_false((pcall(P.Line, id, 50, 25, 0)))
            assert.is_false((pcall(P.Mask, id, false, 50, 25, 4)))
            assert.is_false((pcall(P.Picture, id, false, "left", 80)))
            assert.is_false((pcall(P.Shadow, id, 50, 25, 4)))
        end
    end)

    it("names the picture nearest in size", function()
        assert.equals("cut-keep-l-32", P.Picture("cut", false, "left", 3))
        assert.equals("cut-stop-r-64", P.Picture("cut", true, "right", 80))
        assert.equals("cut-stop-r-128", P.Picture("cut", true, "right", 100))
        assert.equals("cut-keep-r-256", P.Picture("cut", false, "right", 900))
        local name, near, top, bottom, wide = P.Shadow("round", 100, 50, 21)
        assert.equals("round-shadow-4", name)
        assert.same({ -20, -20, -20, 70 }, { near, top, bottom, wide })
        -- An angled end at half the depth it is drawn at: half as wide, and as high.
        name, near, top, bottom, wide = P.Shadow("lower", 100, 25, 20)
        assert.equals("lower-shadow-4", name)
        assert.same({ -10, -20, -20, 35 }, { near, top, bottom, wide })
    end)

    it("offers only depths at which the border stays even", function()
        for _, shape in ipairs(P.LIST) do
            if shape.id ~= "flat" then
                local least, most = P.Range(shape.id)
                assert.is_true(least <= shape.depth and shape.depth <= most, shape.id)
                assert.equal(100 * least, P.Cut(shape.id, 100, 0.01))
                assert.equal(100 * most, P.Cut(shape.id, 100, 1))
            end
        end
        assert.equal(45, P.Cut("saber", 100, 0.15))
        assert.equal(40, P.Cut("cut", 100, 0.6))
    end)

    it("cuts a line into as many parts at every depth, joined, along the line, and facing outward", function()
        for _, shape in ipairs(DRAWN) do
            for _, H in ipairs({ 20, 31, 60 }) do
                local cut, count = P.Cut(shape.pick, H), nil
                for _, d in ipairs({ 0, 1, 3, 4, 7 }) do
                    local parts, y, x = P.Run(shape.id, H, cut, d), d, nil
                    count = count or #parts
                    assert.equals(count, #parts)
                    for _, one in ipairs(parts) do
                        assert.is_true(math.abs(one[2] - y) < 1e-6 and (not x or math.abs(one[1] - x) < 1e-6), shape.id)
                        for i = 1, 3, 2 do
                            assert.is_true(math.abs(one[i] - P.Across(shape.id, H, cut, d, one[i + 1])) < 1e-6)
                        end
                        for i = 5, 7, 2 do
                            assert.is_true(math.abs(one[i] ^ 2 + one[i + 1] ^ 2 - 1) < 1e-6 and one[i] > -1e-9)
                        end
                        x, y = one[3], one[4]
                    end
                    assert.is_true(math.abs(y - (H - d)) < 1e-6, shape.id)
                end
            end
        end
    end)

    it("mirrors an end: what is at the left looks the same at the right", function()
        for _, shape in ipairs(P.LIST) do
            local other = P.Mirror(shape.id)
            assert.equal(shape.id, P.Mirror(other))
            assert.equal(P.Inward(shape.id, "left"), P.Inward(other, "right"))
        end
        assert.equal("fall", P.Mirror("rise"))
    end)
end)
