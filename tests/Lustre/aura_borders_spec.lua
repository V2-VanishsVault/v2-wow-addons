-- The borders of buffs and debuffs (AuraBorders.lua): whom they follow, what is claimed, that a debuff keeps its dispel
-- color, and that no button is touched in a fight. How it looks is only to be seen in game.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)

local function boot(style, places, extra)
    local saved = { borderColor = "color:azure:50", borderFor = {} }
    for place, id in pairs(places or {}) do
        saved.borderFor[place] = { style = id, color = "color:teal:50" }
    end
    local t = B.boot(style, {
        lustre = saved,
        before = function(dui)
            dui.MEDIA = "Daylight\\"
            dui.Style.Gradient = function(tex, way, r, g, b, a, r2, g2, b2, a2)
                local new = dui.fake.env.CreateColor
                tex:SetGradient(way, new(r, g, b, a), new(r2, g2, b2, a2))
            end
            dui.fake.addScope("Buffs", { settings = { debuff = { spacing = 3 } } })
            dui.fake.addScope("UnitFrames", {})
            if extra then
                extra(dui)
            end
        end,
    })
    t.repaints = 0
    return t
end

local function painter(t)
    for _, one in ipairs(t.dui.fake.painters) do
        if one.kind == "aura" and not one.dead then
            return one
        end
    end
end

-- An icon as DaylightUI hands it over, painted once.
local function icon(t, info, opts)
    opts = opts or {}
    local btn = t.env.CreateFrame("AuraButton", nil, t.env.UIParent)
    local parts = { icon = btn:CreateTexture(nil, "ARTWORK") }
    if info.bar then
        btn.edgeShape = { w = 30, h = 30, T = opts.T or 2, F = opts.F or 0 }
        parts.edge, parts.edgeR, parts.caps = btn:CreateTexture(), btn:CreateTexture(), {}
        for _, key in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
            parts.caps[key] = btn:CreateTexture()
        end
    elseif info.helpful then
        local shell = t.env.CreateFrame("Frame", nil, btn)
        shell.opts, shell.radius = { borderPx = opts.T or 2, borderAlpha = opts.alpha }, 0
        shell.border, shell.fillet = {}, {}
        for _, key in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT", "TOPLEFT" }) do
            shell.border[key] = shell:CreateTexture()
        end
        shell.fillet.TOPLEFT = shell:CreateTexture()
        parts.border = shell
    else -- (its shell has no outline of its own, only the measures)
        parts.edge, parts.border = btn:CreateTexture(), t.env.CreateFrame("Frame", nil, btn)
        parts.border.opts = { borderPx = opts.T or 2, borderAlpha = opts.alpha, noBorder = true }
        parts.border.radius = opts.radius or 0
    end
    if parts.edge then
        parts.edge:SetVertexColor(1, 0, 0, 1)
    end
    local entry = {
        frame = btn,
        parts = parts,
        repaint = function()
            t.repaints = t.repaints + 1
        end,
    }
    t.dui.fake.frames.aura = t.dui.fake.frames.aura or {}
    table.insert(t.dui.fake.frames.aura, entry)
    t.dui.fake.paint("aura", btn, parts, info)
    return btn, parts
end

local BAR, BARDEBUFF = { bar = "buffs", helpful = true }, { bar = "debuffs", helpful = false }
local UNIT, UNITDEBUFF = { frame = "buff", helpful = true }, { frame = "debuff", helpful = false }

local function shownPlates(t, btn)
    local n = 0
    for _, plate in pairs(t.ns.AuraBorders.known[btn].plates) do
        n = n + (plate.left:IsShown() and 1 or 0)
    end
    return n
end

local function colorOf(tex)
    local g = tex._gradient
    if g then
        return g[2][1], g[2][2], g[2][3], g[2][4]
    end
    local c = tex._vertex -- (not by a method: the game locks the icon in a fight)
    return c[1], c[2], c[3], c[4]
end

local function wears(t, tex, word)
    local want = t.ns.Tints.Stops(word)[1]
    local r, g, b = colorOf(tex)
    for i, value in ipairs({ r, g, b }) do
        assert.truthy(math.abs(value - want[i]) < 0.001, word)
    end
end

describe("the borders of buffs", function()
    it("do nothing while DaylightUI's own border is picked", function()
        local t = boot("daylight")
        assert.equals(nil, painter(t))
        local btn = icon(t, BAR)
        assert.equals(nil, t.ns.AuraBorders.known[btn])
    end)

    it("do nothing where DaylightUI has no buffs and no unit frames", function()
        local t = boot("Lustre:bezel", nil, function(dui)
            dui.fake.modules.Buffs, dui.fake.modules.UnitFrames = nil, nil
        end)
        assert.equals(false, t.ns.AuraBorders.Known())
        assert.equals(nil, painter(t))
    end)

    it("follow small icons, those frames, and those all borders", function()
        local t = boot("Lustre:bezel")
        local _, parts = icon(t, BAR)
        assert.equals("same", t.ns.Borders.PlaceStyle("buff"))
        assert.equals("all", t.ns.Borders.Follows("buff"))
        wears(t, parts.edge, "color:azure:50")
        t.ns.Set("borderFor.frame.color", "color:teal:50")
        t.ns.Set("borderFor.frame.style", "neon")
        assert.equals("frame", t.ns.Borders.Follows("buff"))
        wears(t, parts.edge, "color:teal:50")
        t.ns.Set("borderFor.small.color", "color:azure:50")
        t.ns.Set("borderFor.small.style", "double")
        assert.equals("small", t.ns.Borders.Follows("buff"))
        wears(t, parts.edge, "color:azure:50")
        t.ns.Set("borderFor.small.style", "daylight")
        assert.equals(nil, painter(t))
        assert.equals(nil, t.ns.auraBordersError)
    end)

    it("have a style of their own while all others have DaylightUI's, and lay no other border out", function()
        local t = boot("daylight")
        local before = t.dui.fake.styleRepaints
        t.ns.Set("borderFor.buff.color", "color:teal:50")
        t.ns.Set("borderFor.buff.style", "bezel")
        local _, parts = icon(t, BAR)
        wears(t, parts.edge, "color:teal:50")
        assert.equals(before, t.dui.fake.styleRepaints)
        assert.equals(0, t.dui.fake.lookHooks())
        t.ns.Set("borderFor.buff.color", "color:azure:50")
        wears(t, parts.edge, "color:azure:50")
    end)

    it("claim the edge and the border, once, and give them back", function()
        local t = boot("Lustre:bezel")
        local one = painter(t)
        assert.equals(true, one.owns.edge and one.owns.border)
        local btn = icon(t, BAR, { T = 3 })
        assert.equals(1, shownPlates(t, btn))
        t.ns.Set("borderColor", "color:teal:50")
        assert.equals(one, painter(t)) -- a color is no new claim
        t.repaints = 0
        t.ns.Set("borderFor.buff.style", "daylight")
        assert.equals(nil, painter(t))
        assert.equals(1, t.repaints)
        assert.equals(0, shownPlates(t, btn))
        assert.falsy(t.ns.AuraBorders.known[btn].light:IsShown())
    end)

    it("draw every style at every width DaylightUI has", function()
        local t = boot("daylight")
        for _, style in ipairs(t.ns.Borders.STYLES) do
            t.ns.Set("borderFor.buff.style", style.id)
            for width = 1, 8 do
                for _, info in ipairs({ BAR, BARDEBUFF, UNIT, UNITDEBUFF }) do
                    icon(t, info, { T = width, F = width })
                end
            end
        end
        assert.equals(nil, t.ns.auraBordersError)
    end)

    it("have a clear edge with Glass, and a metal's own color with Brushed metal", function()
        local t = boot("daylight")
        t.ns.Set("borderFor.buff.style", "glass")
        local _, parts = icon(t, UNIT)
        local _, _, _, a = colorOf(parts.border.border.TOP)
        assert.truthy(a < 0.5)
        t.ns.Set("borderFor.buff.style", "metal")
        local r, g, b
        r, g, b, a = colorOf(parts.border.border.TOP)
        local mean = t.ns.Metal.Mean(t.ns.Metal.Known("radial-polished-steel"))
        assert.truthy(math.abs(r - mean[1]) + math.abs(g - mean[2]) + math.abs(b - mean[3]) < 0.001)
        assert.equals(1, a)
    end)

    it("leave icons without a border as they are", function()
        local t = boot("Lustre:bezel")
        local btn, parts = icon(t, UNIT, { alpha = 0 })
        assert.equals(0, shownPlates(t, btn))
        assert.equals(nil, parts.border.opts.onPaint)
        assert.equals(nil, parts.border.border.TOP._gradient)
    end)

    it("stay when DaylightUI paints the shell again by itself", function()
        local t = boot("Lustre:bezel")
        local _, parts = icon(t, UNIT)
        t.ns.Set("borderColor", "color:teal:50")
        parts.border.border.LEFT:SetVertexColor(1, 1, 1, 1)
        parts.border.opts.onPaint(parts.border)
        wears(t, parts.border.border.LEFT, "color:teal:50") -- the color of now, not of the first paint
        t.ns.Set("borderFor.buff.style", "daylight")
        parts.border.border.LEFT:SetVertexColor(1, 1, 1, 1)
        parts.border.opts.onPaint(parts.border)
        assert.equals(1, (parts.border.border.LEFT:GetVertexColor()))
    end)
end)

-- The thickness is the player's setting in DaylightUI. Ours has to fit it, as the icon begins right behind it.
describe("the thickness of a border on buffs", function()
    -- style -> how many lines of ours lie on DaylightUI's at 1, 2 and 4 pixels
    local LINES = {
        bezel = { 0, 0, 2 },
        jewel = { 0, 0, 2 },
        metal = { 0, 0, 2 },
        neon = { 0, 1, 2 },
        double = { 0, 1, 2 },
        glass = { 0, 0, 0 },
    }

    it("is that of DaylightUI at 1, 2 and 4 pixels, in every style", function()
        local t = boot("daylight")
        t.ns.Set("borderFor.buff.color", "color:teal:50")
        for _, style in ipairs(t.ns.Borders.STYLES) do
            t.ns.Set("borderFor.buff.style", style.id)
            for i, width in ipairs({ 1, 2, 4 }) do
                for _, info in ipairs({ BAR, UNIT }) do
                    local what = style.id .. " " .. width
                    local btn, parts = icon(t, info, { T = width })
                    local mine = t.ns.AuraBorders.known[btn]
                    assert(shownPlates(t, btn) == LINES[style.id][i], what)
                    local one = t.dui.Pixel.Px(btn, 1)
                    for _, plate in pairs(mine.plates) do -- each begins inside the line, never outside the button
                        local _, _, _, x, y = plate.left:GetPoint(1)
                        assert(x >= one and x < width * one and y == -x, what)
                    end
                    for _, name in ipairs({ "light", "dark" }) do
                        local strip = mine[name]
                        if strip and strip:IsShown() then
                            local from, to = select(5, strip:GetPoint(1)), select(5, strip:GetPoint(2))
                            from, to = math.abs(from), math.abs(to)
                            assert(from >= 0 and to == from + one and to <= width * one, what .. " " .. name)
                        end
                    end
                    -- So thin a line is all color; a thick one of a shaded style has a dark outline.
                    local edge = parts.edge or parts.border.border.TOP
                    local r, g, b = colorOf(edge)
                    local dark = width == 4 and LINES[style.id][3] == 2 and mine.first[2] == "black"
                    assert((r + g + b < 0.01) == dark, what)
                end
            end
        end
        assert.equals(nil, t.ns.auraBordersError)
    end)

    it("leaves the border round a debuff as it is: at most 2 pixels, under the dispel line", function()
        local t = boot("Lustre:bezel")
        for _, info in ipairs({ BARDEBUFF, UNITDEBUFF }) do
            for _, width in ipairs({ 1, 2, 4 }) do
                local btn, parts = icon(t, info, { T = width })
                local one = t.dui.Pixel.Px(btn, 1)
                local plate = t.ns.AuraBorders.known[btn].plates[1]
                local out = -select(4, plate.left:GetPoint(1))
                assert(out >= one and out <= 2 * one, width)
                assert.equals(nil, parts.edge._gradient)
                assert.equals("1 0 0", table.concat({ parts.edge:GetVertexColor() }, " ", 1, 3))
            end
        end
    end)

    it("has its light between the corners' curves, whatever their size", function()
        local t = boot("Lustre:bezel")
        local function side(round)
            local btn = icon(t, BAR, { T = 2, F = round })
            return select(4, t.ns.AuraBorders.known[btn].light:GetPoint(1))
        end
        assert.truthy(side(0) < 1) -- square corners: nearly all of the edge
        assert.truthy(side(4) > side(0) and side(4) < 6) -- (the corners' radius is 6)
    end)

    it("changes with the setting, and no line of the thicker border stays", function()
        local t = boot("Lustre:bezel")
        local btn, parts = icon(t, BAR, { T = 4 })
        assert.equals(2, shownPlates(t, btn))
        btn.edgeShape.T = 1
        t.dui.fake.paint("aura", btn, parts, BAR)
        assert.equals(0, shownPlates(t, btn))
        btn.edgeShape.T = 0
        t.dui.fake.paint("aura", btn, parts, BAR)
        assert.equals(0, shownPlates(t, btn))
        assert.falsy(t.ns.AuraBorders.known[btn].light:IsShown())
    end)
end)

describe("the borders of debuffs", function()
    it("never change the dispel color, and go round it", function()
        local t = boot("Lustre:bezel")
        for _, info in ipairs({ BARDEBUFF, UNITDEBUFF }) do
            local btn, parts = icon(t, info)
            local r, g, b = parts.edge:GetVertexColor()
            assert.equals("1 0 0", r .. " " .. g .. " " .. b)
            assert.equals(nil, parts.edge._gradient)
            local plate = t.ns.AuraBorders.known[btn].plates[1]
            local point, _, _, x, y = plate.left:GetPoint(1)
            assert.equals("TOPLEFT", point)
            assert.truthy(x < 0 and y > 0)
            assert.truthy(select(2, plate.left:GetDrawLayer()) < -1) -- under DaylightUI's line
        end
    end)

    it("never reach the next icon", function()
        local t = boot("Lustre:bezel")
        for _, gap in ipairs({ 0, 1, 2, 3, 20 }) do
            t.dui.fake.modules.Buffs.db.settings.debuff.spacing = gap
            local btn = icon(t, BARDEBUFF)
            local plate = t.ns.AuraBorders.known[btn].plates[1]
            local far = plate and plate.left:IsShown() and -select(4, plate.left:GetPoint(1)) or 0
            assert.truthy(2 * far <= gap and far <= 2, gap)
        end
    end)
end)

describe("the borders of debuffs on unit frames", function()
    local function far(t, btn)
        local plate = t.ns.AuraBorders.known[btn].plates[1]
        return plate and plate.left:IsShown() and -select(4, plate.left:GetPoint(1)) or 0
    end

    it("keep square corners, as the dispel line has them", function()
        local t = boot("Lustre:bezel")
        local btn = icon(t, UNITDEBUFF, { radius = 6 })
        assert.truthy(far(t, btn) > 0)
        assert.equals(nil, next(t.ns.AuraBorders.known[btn].plates[1].masks))
        local bar = icon(t, BARDEBUFF, { F = 4 })
        assert.truthy(t.ns.AuraBorders.known[bar].plates[1].masks.TOPLEFT)
    end)

    it("are not there where the player has no border on the icons", function()
        local t = boot("Lustre:bezel")
        assert.equals(0, far(t, (icon(t, UNITDEBUFF, { alpha = 0 }))))
    end)

    it("fit the least room the player gave the rows that show, also when it changes", function()
        local t = boot("Lustre:bezel", nil, function(dui)
            dui.fake.modules.UnitFrames.db = {
                targetAuras = { debuffs = true, debuffSpacing = 6 },
                focusAuras = { debuffs = false, debuffSpacing = 0 },
                raid = { auras = { debuffs = { show = true, spacing = 1 } } },
            }
        end)
        local one = t.dui.Pixel.Px(t.env.UIParent, 1)
        local btn = icon(t, UNITDEBUFF)
        assert.equals(2 * one, far(t, btn)) -- the focus has none
        local tile = icon(t, { frame = "gdebuff", helpful = false, tile = true })
        assert.truthy(2 * far(t, tile) <= 1)
        t.dui.fake.playerSets("UnitFrames", "targetAuras.debuffSpacing", 0)
        t.session:flush()
        assert.equals(0, far(t, btn))
        t.dui.fake.playerSets("UnitFrames", "targetAuras.debuffSpacing", 6)
        t.session:flush()
        assert.equals(2 * one, far(t, btn))
    end)
end)

describe("in a fight", function()
    it("no icon is touched, and all is done after it", function()
        local t = boot("Lustre:bezel")
        local btn, parts = icon(t, BAR)
        t.session:setCombat(true)
        t.ns.Set("borderFor.buff.color", "color:teal:50")
        t.ns.Set("borderFor.buff.style", "double")
        assert.equals(nil, t.ns.auraBordersError)
        wears(t, parts.edge, "color:azure:50")
        t.session:setCombat(false)
        wears(t, parts.edge, "color:teal:50")
        assert.equals(1, shownPlates(t, btn))
        t.session:setCombat(true)
        t.ns.Set("borderFor.buff.style", "daylight")
        t.session:setCombat(false)
        assert.equals(0, shownPlates(t, btn))
        assert.equals(nil, t.ns.auraBordersError)
    end)
end)

describe("an error", function()
    it("gives the icons back and is reported", function()
        local t = boot("Lustre:bezel")
        t.dui.Pixel.Px = function()
            error("changed")
        end
        icon(t, BAR)
        assert.truthy(string.find(t.ns.auraBordersError, "changed", 1, true))
        assert.equals(nil, painter(t))
        assert.equals(nil, t.ns.bordersError)
        t.ns.Set("borderFor.buff.style", "neon")
        assert.equals(nil, painter(t))
    end)
end)
