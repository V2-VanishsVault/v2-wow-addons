-- Glass (Glass.lua, put in by Borders.lua): it hides DaylightUI's solid border and draws a clear one, so the specs
-- look at what is hidden, that all of it comes back, and that an alarm shows. How it looks is only to be seen in game.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)
local RED, DIM, SWEEP = B.RED, B.DIM, B.SWEEP
local BLUE = { borderColor = "color:azure:50" }

-- A shell with the parts of DaylightUI's border that Glass touches: s.own lists them.
local function shell(t, opt)
    local s, frame = t.shell(opt)
    s.border, s.fillet, s.shadow, s.own = {}, {}, {}, {}
    for _, key in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        s.border[key] = s:CreateTexture(nil, "BORDER")
        s.own[#s.own + 1] = s.border[key]
        s.own[#s.own + 1] = s.band[key]
        s.shadow[key] = s:CreateTexture(nil, "BACKGROUND")
    end
    s.fillet.TOPLEFT = s:CreateTexture(nil, "BORDER")
    s.own[#s.own + 1] = s.fillet.TOPLEFT
    return s, frame
end

-- As DaylightUI lays a shell out: what a style hid shows again, then the style gets a new list.
local function layout(t, s, more)
    for _, tex in ipairs(s.styleHid or {}) do
        tex:Show()
    end
    s.styleHid = {}
    return t.layout(s, more)
end

local function visible(list)
    local n = 0
    for _, tex in ipairs(list) do
        n = n + (tex:IsShown() and 1 or 0)
    end
    return n
end

local function style(t, id)
    for _, one in ipairs(t.ns.Borders.STYLES) do
        if one.id == id then
            return one
        end
    end
end

describe("the Glass border", function()
    it("puts DaylightUI's solid border away and draws a faint one in the picked color", function()
        local t = B.boot("Lustre:glass", { lustre = BLUE })
        local s = shell(t)
        local made = B.record(t, s)
        layout(t, s)
        assert.equals(0, visible(s.own))
        assert.equals(4, visible({ s.shadow.TOP, s.shadow.BOTTOM, s.shadow.LEFT, s.shadow.RIGHT }))
        assert.truthy(made.shown("glass-strip") > 0)
        local want = t.ns.Tints.Stops("color:azure:50")[1]
        local tinted = 0
        for _, tex in ipairs(made) do
            local r, g, b, a = tex:GetVertexColor()
            if r == want[1] and g == want[2] and b == want[3] and tex:IsShown() then
                tinted = tinted + 1
                assert.truthy(a < 0.5)
            end
        end
        assert.truthy(tinted > 0)
        assert.equals(nil, t.ns.bordersError)
        assert.equals(t.Style.BAND, B.band(t, nil, true)) -- the band is not ours here
    end)

    it("shows threat nearly solid in DaylightUI's color, and rests after it", function()
        local t = B.boot("Lustre:glass", { lustre = BLUE })
        local s = shell(t)
        local made = B.record(t, s)
        layout(t, s)
        local function reds()
            local n = 0
            for _, tex in ipairs(made) do
                local r, g = tex:GetVertexColor()
                n = n + (r == 1 and g == 0 and tex:IsShown() and tex:GetAlpha() == 1 and 1 or 0)
            end
            return n
        end
        assert.equals(0, reds())
        s.opts.borderColor, s.opts.bandColor = RED, DIM
        t.Style.PaintShellColors(s)
        assert.truthy(reds() >= 4)
        s.opts.borderColor, s.opts.bandColor = nil, nil
        t.Style.PaintShellColors(s)
        assert.equals(0, reds())
        assert.equals(nil, t.ns.bordersError)
    end)

    it("lets the client answer a secret threat flag, and again after a new size", function()
        local t = B.boot("Lustre:glass", { lustre = BLUE })
        local s = shell(t)
        local made = B.record(t, s)
        layout(t, s)
        local flag = Harness.secret(true)
        t.Style.ShellColorsFromBoolean(s, flag, RED, DIM)
        local function flagged()
            local n = 0
            for _, tex in ipairs(made) do
                if tex:IsShown() and tex._alphaFromBoolean and tex._alphaFromBoolean.value == flag then
                    assert.equals(1, tex._alphaFromBoolean.ifTrue)
                    assert.equals(0, tex._alphaFromBoolean.ifFalse)
                    n = n + 1
                end
            end
            return n
        end
        local before = flagged()
        assert.truthy(before >= 4)
        for _, tex in ipairs(made) do
            tex._alphaFromBoolean = nil
        end
        for _, child in ipairs(made.frames) do
            local resize = child:GetScript("OnSizeChanged")
            if resize then
                resize(child, 300, 60)
            end
        end
        assert.equals(before, flagged())
        assert.equals(nil, t.ns.bordersError)
    end)

    it("draws three to five colors, the first one left", function()
        for n = 3, 5 do
            local stops = {}
            for i = 1, n do
                stops[i] = { i / 10, 0, 1 }
            end
            local t = B.boot("Lustre:glass", { general = { accentStops = stops }, lustre = {} })
            local s = shell(t)
            local made = B.record(t, s)
            layout(t, s)
            local seen = {}
            for _, tex in ipairs(made) do
                if tex.swept and tex:IsShown() then
                    seen[string.format("%.2f %.2f", tex.swept[2], tex.swept[6])] = true
                end
            end
            for i = 1, n - 1 do
                assert.truthy(seen[string.format("%.2f %.2f", i / 10, (i + 1) / 10)], n .. " colors, step " .. i)
            end
            assert.equals(nil, t.ns.bordersError)
        end
    end)

    it("holds a border glow only when Soft or Neon is picked for it", function()
        local t = B.boot("Lustre:glass", { lustre = BLUE })
        local glow = style(t, "glass").options[1]
        local function pick(id)
            glow.set(id)
            t.session:flush() -- the light follows in the next frame
        end
        assert.equals("off", glow.get())
        assert.equals(0, #t.dui.fake.held)
        pick("neon")
        assert.equals("neon", glow.get())
        assert.equals(1, #t.dui.fake.held)
        pick("soft")
        assert.equals(1, #t.dui.fake.held)
        pick("off")
        assert.equals(0, #t.dui.fake.held)
        t.ns.Set("borderGlow", "from-a-newer-version")
        assert.equals("off", glow.get())
        assert.equals(0, #t.dui.fake.held)
        pick("soft")
        t.pick("Lustre:bezel")
        assert.equals(0, #t.dui.fake.held)
    end)

    it("gives everything back when switched off, changed, and after an error, on hidden frames too", function()
        for _, off in ipairs({
            function(t)
                t.pick("daylight")
            end,
            function(t)
                t.pick("Other:x")
            end,
            function(t, s)
                for _, tex in ipairs(s.styleHid) do -- as DaylightUI begins a layout
                    tex:Show()
                end
                s.styleHid = {}
                B.fail(t, s)
            end,
        }) do
            local t = B.boot("Lustre:glass", { lustre = { borderColor = "color:azure:50", borderGlow = "neon" } })
            local s = shell(t)
            local made = B.record(t, s)
            layout(t, s)
            assert.equals(0, visible(s.own))
            off(t, s)
            assert.equals(#s.own, visible(s.own))
            assert.equals(0, made.shown())
            for _, tex in pairs(s.shadow) do
                assert.equals(0, tex:GetNumMaskTextures())
            end
            assert.equals(0, t.dui.fake.lookHooks())
            assert.equals(0, #t.dui.fake.held)
        end
    end)

    it("changes to and from a style that shades the band, both ways", function()
        local t = B.boot("Lustre:glass", { lustre = BLUE })
        local s = shell(t)
        local made = B.record(t, s)
        layout(t, s)
        t.pick("Lustre:bezel")
        t.Style.PaintShellColors(s) -- as every layout of DaylightUI's does first
        layout(t, s)
        assert.equals(0, made.shown("glass-strip"))
        assert.equals(4, made.shown("bezel-strip"))
        assert.equals(#s.own, visible(s.own))
        t.pick("Lustre:glass")
        t.Style.PaintShellColors(s)
        layout(t, s)
        assert.equals(0, made.shown("bezel-strip"))
        assert.truthy(made.shown("glass-strip") > 0)
        assert.equals(0, visible(s.own))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("leaves a border alone that it cannot follow", function()
        local t = B.boot("Lustre:glass", { lustre = BLUE })
        local s, frame = shell(t)
        local made = B.record(t, s)
        for _, look in ipairs({ { heavy = false }, { border = { 0, 0, 0, 0 } } }) do
            layout(t, s, look)
            assert.equals(#s.own, visible(s.own))
        end
        frame.cut = 8
        layout(t, s)
        assert.equals(#s.own, visible(s.own))
        frame.cut, frame.slant = nil, { side = "left", cut = 10 }
        layout(t, s, { h = Harness.secret(40) }) -- the lean of an angled end needs the height
        assert.equals(#s.own, visible(s.own))
        assert.equals(0, made.shown())
        frame.slant = nil
        layout(t, s, { w = Harness.secret(100), h = Harness.secret(40) })
        assert.equals(0, visible(s.own))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("draws nameplates, red with threat, and makes nothing for a new one in a fight", function()
        local t, plate, Body = B.plateBoot("Lustre:glass", { lustre = BLUE })
        local own = {}
        for _, name in ipairs({ "outline", "line" }) do
            plate.layers[name] = { mid = plate.holder:CreateTexture(nil, "BORDER") }
        end
        plate.fillet = {}
        for _, layer in pairs(plate.layers) do
            for _, tex in pairs(layer) do
                own[#own + 1] = tex
            end
        end
        local made = B.record(t, plate.holder, plate.over)
        t.env.InCombatLockdown = function()
            return true
        end
        Body.Layout(plate)
        assert.equals(0, #made)
        assert.equals(#own, visible(own))
        t.env.InCombatLockdown = function()
            return false
        end
        Body.Layout(plate)
        assert.equals(0, visible(own))
        local rest, count = made.shown(), #made
        assert.truthy(rest > 0)
        plate.borderColor, plate.bandColor = RED, DIM
        Body.Paint(plate)
        assert.truthy(made.shown() > rest)
        assert.equals(count, #made)
        t.pick("daylight")
        assert.equals(0, made.shown())
        assert.equals(nil, t.ns.bordersError)
    end)

    it("draws a portrait's ring as glass, and gives DaylightUI's back", function()
        for _, geo in ipairs({ { half = 30, wide = 0, off = 4 }, { half = 30, wide = 0, off = 4, shapeArt = "square" } }) do
            local t, s, frame, Socket = B.socketBoot("Lustre:glass", { lustre = BLUE })
            local join = s.join
            join.outline, join.shadow = s:CreateTexture(nil, "BORDER"), s:CreateTexture(nil, "BACKGROUND")
            s.shadow, s.styleHid = {}, {}
            t.layout(s)
            local made = B.record(t, frame.socket, frame.portrait)
            Socket.Layout(frame, geo)
            assert.equals(false, join.outline:IsShown())
            assert.equals(false, join.band:IsShown())
            local rest = made.shown()
            assert.truthy(rest > 0)
            join.color = RED
            t.Style.PaintJoin(join, s)
            assert.truthy(made.shown() > rest)
            join.color, join.flag = nil, Harness.secret(true)
            join.boolColors = { on = t.env.CreateColor(1, 0, 0, 1), off = t.env.CreateColor(0, 0, 0, 1), a = 1 }
            t.Style.JoinBandFromBoolean(join, s, join.flag, RED)
            assert.equals(nil, t.ns.bordersError)
            t.pick("daylight")
            assert.equals(true, join.outline:IsShown())
            assert.equals(true, join.band:IsShown())
            assert.equals(0, join.shadow:GetNumMaskTextures())
            assert.equals(0, made.shown())
        end
    end)

    it("takes a portrait's ring along when an end of the Shapes page comes or goes after the portrait", function()
        for _, free in ipairs({ false, true }) do
            local t, s, frame, Socket = B.socketBoot("Lustre:glass", { lustre = BLUE })
            local join = free and frame.portrait.own or s.join
            join.outline, join.shadow = s:CreateTexture(nil, "BORDER"), s:CreateTexture(nil, "BACKGROUND")
            s.shadow = {}
            local drawing = "upper"
            function t.Style.GetSlant()
                return { side = "left", cut = 20 }
            end
            function t.ns.Shapes.EndAt(_, side)
                return side == "left" and { shape = drawing, cut = 20, top = 0, bottom = 20 } or nil
            end
            layout(t, s)
            local made = B.record(t, frame.socket, frame.portrait)
            local geo = { half = 30, wide = 0, off = 4, outerRight = true, free = free or nil }
            Socket.Layout(frame, geo)
            assert.truthy(made.shown() > 0)
            drawing = "round" -- as deep as before, so DaylightUI lays the portrait first
            join.outline:Show()
            Socket.Layout(frame, geo)
            layout(t, s)
            assert.equals(0, made.shown())
            assert.is_true(join.band:IsShown() and join.outline:IsShown())
            assert.equals(0, join.shadow:GetNumMaskTextures())
            drawing = "upper"
            Socket.Layout(frame, geo)
            assert.equals(0, made.shown())
            layout(t, s)
            assert.truthy(made.shown() > 0)
            assert.equals(false, join.band:IsShown())
            assert.equals(nil, t.ns.bordersError)
        end
    end)

    it("is not offered when an internal it needs is missing, and the other styles are", function()
        local t = B.boot("Lustre:bezel", {
            lustre = BLUE,
            before = function(dui)
                dui.Style.PlaceSoftRing = nil
            end,
        })
        assert.equals(nil, style(t, "glass"))
        assert.truthy(style(t, "metal"))
        assert.equals(nil, t.dui.fake.shellStyles["Lustre:glass"])
        assert.equals(nil, t.ns.bordersError)
    end)

    it("draws the page's picture with each glow, and nothing of it for another style", function()
        local t = B.boot(nil, { lustre = BLUE })
        local made = B.record(t)
        local picture = t.ns.Borders.Picture(t.env.UIParent, 100, 28)
        local glass = style(t, "glass")
        for n = 1, 3 do
            local stops = { SWEEP[1], n > 1 and SWEEP[2] or nil, n > 2 and SWEEP[3] or nil }
            picture.Set(glass, stops, { glow = "off" })
            assert.truthy(made.shown("glass-strip") > 0)
            assert.equals(0, made.shown("soft-radial"))
            picture.Set(glass, stops, { glow = "soft" })
            assert.equals(8, made.shown("soft-radial"))
            picture.Set(glass, stops, { glow = "neon" })
            assert.equals(8, made.shown("soft-radial"))
        end
        picture.Set(style(t, "bezel"), SWEEP)
        assert.equals(0, made.shown("glass-strip"))
        assert.equals(0, made.shown("soft-radial"))
        assert.equals(0, t.dui.fake.lookHooks(true))
        assert.equals(0, #t.dui.fake.held)
    end)
end)
