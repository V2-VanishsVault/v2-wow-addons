-- Borders on a nameplate with angled ends: every piece of every style stays inside the line of both ends, as wide there
-- as elsewhere, and the picture on the Borders page has the ends the player's nameplates have.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")
local STYLES = { "bezel", "neon", "double", "jewel", "metal", "glass" }
local STOPS = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
local LEAN = 0.6

-- Where a region lies on root, as left, top, right, bottom; down is more. nil without points.
local function boxOf(region, root)
    if region == root then
        return 0, 0, root:GetWidth(), root:GetHeight()
    end
    local at = {}
    for _, p in ipairs(region._points or {}) do
        local l, t, r, b = boxOf(p[2] or region:GetParent(), root)
        if not l then
            return nil
        elseif p[1] == "ALL" then
            return l, t, r, b
        end
        local to = p[3] or p[1]
        local x = (to:find("LEFT") and l or to:find("RIGHT") and r or (l + r) / 2) + (p[4] or 0)
        local y = (to:find("TOP") and t or to:find("BOTTOM") and b or (t + b) / 2) - (p[5] or 0)
        at[p[1]:find("LEFT") and "l" or p[1]:find("RIGHT") and "r" or "x"] = x
        at[p[1]:find("TOP") and "t" or p[1]:find("BOTTOM") and "b" or "y"] = y
    end
    if next(at) == nil then
        return nil
    end
    local w, h = region:GetWidth(), region:GetHeight()
    local l = at.l or at.r and at.r - w or at.x - w / 2
    local t = at.t or at.b and at.b - h or at.y - h / 2
    return l, t, at.r or l + w, at.b or t + h
end

-- Its four corners in the game's order (upper left, lower left, upper right, lower right), each { x, y }.
local function cornersOf(texture, root)
    local l, t, r, b = boxOf(texture, root)
    if not l then
        return {}
    end
    local out = { { l, t }, { l, b }, { r, t }, { r, b } }
    for i, corner in ipairs(out) do
        local x, y = texture:GetVertexOffset(i)
        corner[1], corner[2] = corner[1] + x, corner[2] - y
    end
    return out
end

-- lean: above 0 the upper corner is out, below 0 the lower one.
local function endOf(lean, height)
    local cut = math.floor(math.abs(lean) * height + 0.5)
    return { angled = cut > 0, top = lean < 0 and cut or 0, bottom = lean > 0 and cut or 0 }
end

-- Every piece that shows, but round lights and gems: which of its corners are past the line of an end.
local LOOSE = { "gem", "soft%-radial", "glint" }
local function outside(made, root, left, right, slack)
    local W, H = root:GetWidth(), root:GetHeight()
    local seen, out = 0, {}
    for _, texture in ipairs(made) do
        local file, skip = tostring(texture:GetTexture()), false
        for _, name in ipairs(LOOSE) do
            skip = skip or file:find(name) ~= nil
        end
        if not skip and texture:IsShown() and texture:GetAlpha() ~= 0 then
            for i, c in ipairs(cornersOf(texture, root)) do
                seen = seen + 1
                local from = left.top + (left.bottom - left.top) * c[2] / H
                local to = W - right.top - (right.bottom - right.top) * c[2] / H
                if c[1] < from - slack or c[1] > to + slack then
                    out[#out + 1] = string.format("%s %d: %.1f, %.1f", file, i, c[1], c[2])
                end
            end
        end
    end
    return seen, table.concat(out, "; ")
end

-- Whether a piece stands along each angled end for most of its height: a straight side further in would be inside the
-- line too. (At a straight end round corners take most of it.)
local function along(made, root, left, right)
    local W, H = root:GetWidth(), root:GetHeight()
    local found = { not left.angled, not right.angled }
    for _, texture in ipairs(made) do
        local c = texture:IsShown() and texture:GetAlpha() ~= 0 and cornersOf(texture, root) or {}
        for i, e in ipairs(c[1] and { left, right } or {}) do
            local a, b, near = c[2 * i - 1], c[2 * i], true
            for _, p in ipairs({ a, b }) do
                local line = e.top + (e.bottom - e.top) * p[2] / H
                near = near and math.abs((i == 1 and p[1] or W - p[1]) - line) <= 2.5
            end
            found[i] = found[i] or near and b[2] - a[2] > H / 2
        end
    end
    return found[1], found[2]
end

local PAIRS = { { LEAN, LEAN }, { -LEAN, -LEAN }, { LEAN, -LEAN }, { 0, LEAN }, { LEAN, 0 } }

describe("borders on a nameplate with angled ends", function()
    for _, id in ipairs(STYLES) do
        it("follows both ends: " .. id, function()
            for _, size in ipairs({ { 170, 16, 4 }, { 170, 16, 7 }, { 200, 30, 8 } }) do
                for colors = 1, 3, 2 do
                    local t, plate, Body = B.plateBoot("Lustre:" .. id, {
                        general = { accentStops = colors == 3 and STOPS or nil },
                        lustre = { borderColor = colors == 3 and "accent" or "color:azure:50" },
                    })
                    plate.holder:SetSize(size[1], size[2])
                    local made = B.record(t, plate.holder, plate.over)
                    for _, pair in ipairs(PAIRS) do
                        local left, right = endOf(pair[1], size[2]), endOf(pair[2], size[2])
                        plate.geo = { heavy = true, T = size[3], R = 6, one = 1, W = size[1], H = size[2] }
                        plate.geo.l, plate.geo.r = left, right
                        Body.Layout(plate)
                        -- (Glass lies a clear pixel wider on both sides of an end, which smooths it.)
                        local seen, past = outside(made, plate.holder, left, right, id == "glass" and 1.5 or 0.01)
                        assert.truthy(seen > 0)
                        assert.equals("", past)
                        local onLeft, onRight = along(made, plate.holder, left, right)
                        assert.truthy(onLeft and onRight)
                    end
                    assert.equals(nil, t.ns.bordersError)
                end
            end
        end)
    end

    -- With Missing health or Border opacity lowered, DaylightUI gives the plate one of its shells, with a slant.
    it("follows both ends on a nameplate that is a shell", function()
        for _, id in ipairs({ "bezel", "neon", "double", "jewel", "metal" }) do
            local t = B.boot("Lustre:" .. id)
            local s, frame = t.shell({ look = { "Nameplates", "frameStyle" } })
            s:SetSize(170, 16)
            s.layer:SetAllPoints(s)
            local slant = { side = "both", cut = 10 }
            function t.Style.GetSlant(of)
                return of == frame and slant or nil
            end
            local made = B.record(t, s, s.layer)
            for under, leans in pairs({ none = { LEAN, LEAN }, both = { -LEAN, -LEAN }, left = { -LEAN, LEAN } }) do
                slant.under = under ~= "none" and under or nil
                t.layout(s, { borderPx = 4, w = 170, h = 16 })
                local left, right = endOf(leans[1], 16), endOf(leans[2], 16)
                local _, past = outside(made, s, left, right, 0.01)
                assert.equals("", past)
                local onLeft, onRight = along(made, s, left, right)
                assert.truthy(onLeft and onRight)
            end
            assert.equals(nil, t.ns.bordersError)
        end
    end)

    it("is as wide at an angled end as along the top", function()
        local t, plate, Body = B.plateBoot("Lustre:bezel")
        local W, H, T, cut = 170, 16, 4, 10
        plate.holder:SetSize(W, H)
        local made = B.record(t, plate.holder, plate.over)
        plate.geo = { heavy = true, T = T, R = 6, one = 1, W = W, H = H }
        plate.geo.l, plate.geo.r = endOf(LEAN, H), endOf(LEAN, H)
        Body.Layout(plate)
        local sides, slope = 0, math.sqrt(H * H + cut * cut) / H
        for _, texture in ipairs(made) do
            local c = texture:IsShown() and cornersOf(texture, plate.holder) or {}
            if c[1] and math.max(c[3][1], c[4][1]) < W / 2 then
                sides = sides + 1
                -- How far its outer and its inner line are from the end's own, square to it.
                for i, d in ipairs({ 1, 1, T - 1, T - 1 }) do
                    assert.truthy(math.abs((c[i][1] - cut * c[i][2] / H) / slope - d) < 0.01)
                end
            end
        end
        assert.equals(1, sides)
    end)
end)

describe("the picture of a border with angled ends", function()
    for _, id in ipairs({ "daylight", unpack(STYLES) }) do
        it("follows both ends, and goes back to straight ones: " .. id, function()
            local t = B.boot("daylight", { lustre = { borderColor = "color:azure:50" } })
            local made = B.record(t)
            local picture = t.ns.Borders.Picture(t.env.UIParent, 160, 22)
            local style
            for _, one in ipairs(t.ns.Borders.STYLES) do
                style = one.id == id and one or style
            end
            for _, pair in ipairs({ PAIRS[1], PAIRS[2], PAIRS[3], PAIRS[4], PAIRS[5], { 0, 0 } }) do
                picture.Set(style, STOPS, { px = 4, glow = "soft", ends = { left = pair[1], right = pair[2] } })
                local seen, past = outside(made, picture, endOf(pair[1], 22), endOf(pair[2], 22), 1.5)
                assert.truthy(seen > 0)
                assert.equals("", past)
                local onLeft, onRight = along(made, picture, endOf(pair[1], 22), endOf(pair[2], 22))
                assert.truthy(onLeft and onRight)
            end
            -- Without ends: the black in the middle and the boxes of color have all four corners in place.
            picture.Set(style, STOPS, { px = 4, glow = "soft" })
            for _, texture in ipairs(made) do
                if texture:IsShown() and not tostring(texture:GetTexture()):find("Lustre", 1, true) then
                    for corner = 1, 4 do
                        assert.equals(0, (texture:GetVertexOffset(corner)))
                    end
                end
            end
        end)
    end

    it("has the ends of the player's nameplates on the Borders page, and straight ones elsewhere", function()
        local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/GradientPage%.lua$" } })
        local dui = Daylight.install(session, {
            general = { shellStyle = "Lustre:bezel", borderPx = 8, borderColor = "shell", heavyBorder = true },
        })
        local plates = { slant = true, slantUnder = true, slantLeft = true, slantUnderLeft = false, slantAngle = 0.4 }
        dui.fake.addScope("Nameplates", plates)
        local ns = session:load("Lustre")
        dui.fake.login()
        local last, build = {}, ns.Borders.Picture
        function ns.Borders.Picture(parent, width, height)
            local picture = build(parent, width, height)
            local set = picture.Set
            function picture.Set(style, stops, options)
                last[width .. "x" .. height] = options and options.ends or false
                return set(style, stops, options)
            end
            return picture
        end
        local page = Pages.open(session, dui, "Lustre.borders")
        assert.equals(false, last["260x64"])
        ns.Set("borderPlace", "plate")
        page.refresh()
        for _, size in ipairs({ "160x22", "118x36" }) do -- the example and the tiles
            assert.equals(0.4, last[size].left)
            assert.equals(-0.4, last[size].right)
        end
        plates.slantLeft = false
        page.refresh()
        assert.equals(0, last["160x22"].left)
        ns.Set("borderPlace", "window")
        page.refresh()
        assert.equals(false, last["260x64"])
        assert.equals(false, last["118x36"])
    end)
end)
