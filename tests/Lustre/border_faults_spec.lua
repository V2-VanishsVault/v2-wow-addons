-- What went wrong, or could, while borders were tested in game: sizes that divide by zero, the client's aura buttons,
-- which are closed in a fight, and what one error costs. The stubs refuse what the client refuses.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)
local RED, DIM, SWEEP = B.RED, B.DIM, B.SWEEP
local ALL = { "bezel", "neon", "double", "jewel", "glass", "metal" }
local OWN = 6 -- the band's pieces of DaylightUI's on a shell of t.shell
local FIVE = { accentStops = SWEEP }
local ACCENT = { borderColor = "accent" }

-- As DaylightUI lays a shell out: Glass puts what it hides in styleHid.
local function layout(t, s, look)
    s.styleHid, s.shadow = {}, s.shadow or {}
    return t.layout(s, look)
end

local function fine(t)
    assert.equals(nil, t.ns.bordersError)
    assert.equals(0, #t.session.world.errors)
end

-- How many errors reached the game's error handler from now on.
local function listen(t)
    local heard = {}
    local function handler(message)
        heard[#heard + 1] = tostring(message)
    end
    t.env.geterrorhandler = function()
        return handler
    end
    return heard
end

describe("a border on a frame of any size", function()
    it("lays every style out at every width and height, angled or not, with no division by zero", function()
        for _, key in ipairs(ALL) do
            local t = B.boot("Lustre:" .. key, { general = FIVE, lustre = ACCENT })
            local heard = listen(t)
            for _, slant in ipairs({ false, { side = "both", cut = 12 }, { side = "left", cut = 12, under = "left" } }) do
                local s, frame = t.shell()
                frame.slant = slant or nil
                for _, w in ipairs({ 0, 0.001, 1, 12, 16, 17, 24, 200 }) do
                    for _, h in ipairs({ 0, 0.001, 1, 16, 40 }) do
                        layout(t, s, { w = w, h = h })
                        t.Style.PaintShellColors(s)
                        local over = s.layer._children[1]
                        if over then
                            over:GetScript("OnSizeChanged")(over, h, w)
                        end
                    end
                end
            end
            assert.equals(nil, heard[1])
            assert.equals(nil, t.ns.bordersError)
        end
    end)

    it("draws Glass in many colors on a frame just as wide as its two ends", function()
        local t = B.boot("Lustre:glass", { general = FIVE, lustre = ACCENT })
        local heard = listen(t)
        local s = t.shell()
        local made = B.record(t, s)
        layout(t, s, { w = 16 })
        assert.equals(nil, heard[1])
        assert.truthy(made.shown("glass-strip") > 0)
        assert.equals(1, (t.ns.Tints.At(SWEEP, 0 / 0)))
    end)

    it("keeps the metal's image within reason, and off a frame smaller than its borders", function()
        local t = B.boot("Lustre:metal", { lustre = {} })
        for _, w in ipairs({ 0.001, 1, 16, 40 }) do
            local s, frame = t.shell()
            frame.slant = { side = "both", cut = 12 }
            local made = B.record(t, s)
            layout(t, s, { w = w, h = 40 })
            for _, tex in ipairs(made) do
                for _, v in ipairs(tex:IsShown() and tex._texCoord or {}) do
                    assert.truthy(math.abs(v) < 100)
                end
            end
        end
        fine(t)
    end)

    it("draws no shading on a portrait too small for a hole in its ring", function()
        for _, key in ipairs({ "bezel", "metal", "glass" }) do
            local t, s, frame, Socket = B.socketBoot("Lustre:" .. key)
            local heard = listen(t)
            layout(t, s)
            for _, half in ipairs({ 0, 1, 3 }) do
                Socket.Layout(frame, { half = half, wide = 0, off = 0 })
            end
            assert.equals(nil, heard[1])
        end
    end)

    it("lays Glass round a portrait on a frame whose height is secret", function()
        local t, s, frame, Socket = B.socketBoot("Lustre:glass")
        local heard = listen(t)
        layout(t, s)
        frame.GetHeight = function()
            return Harness.secret(40)
        end
        Socket.Layout(frame, { half = 30, wide = 0, off = 0 })
        assert.equals(nil, heard[1])
        fine(t)
    end)
end)

describe("a border on one of the client's aura buttons", function()
    it("asks it for no script, which it refuses", function()
        for _, key in ipairs(ALL) do
            local t = B.boot("Lustre:" .. key)
            local heard = listen(t)
            local s = B.auraShell(t)
            assert.equals(nil, heard[1])
            assert.equals(nil, t.ns.bordersError)
            assert.equals(1, #s.layer._children) -- ours is there all the same
        end
    end)

    it("is not touched in a fight when the style goes, and cleared after it", function()
        for _, key in ipairs(ALL) do
            for _, off in ipairs({ "daylight", "Other:x" }) do
                local t = B.boot("Lustre:" .. key, { general = FIVE, lustre = ACCENT })
                local heard = listen(t)
                local other = t.shell()
                local frames = B.record(t, other)
                layout(t, other)
                local shown = frames.shown()
                assert.truthy(shown > 0)
                frames.stop()
                local aura = B.record(t)
                local s = B.auraShell(t)
                assert.truthy(aura.shown() > OWN)
                t.session:setCombat(true)
                t.pick(off)
                assert.equals(nil, heard[1])
                assert.equals(true, t.ns.Borders.ready)
                assert.equals(0, frames.shown()) -- the others go at once
                assert.equals(0, t.dui.fake.lookHooks())
                local before = s.laidOut
                t.session:setCombat(false)
                assert.equals(OWN, aura.shown())
                assert.equals(before + 1, s.laidOut) -- DaylightUI draws its own there again
                assert.equals(nil, heard[1])
            end
        end
    end)

    it("has the new style after the fight when one is picked again during it", function()
        local t = B.boot("Lustre:bezel")
        local heard = listen(t)
        local aura = B.record(t)
        B.auraShell(t)
        t.session:setCombat(true)
        t.pick("daylight")
        t.pick("Lustre:double")
        t.session:setCombat(false)
        assert.equals(4, aura.shown("double-strip"))
        assert.equals(0, aura.shown("bezel-strip"))
        assert.equals(nil, heard[1])
    end)

    it("keeps the pieces of its glow until the fight is over, when the color changes", function()
        local t = B.boot("Lustre:neon", { before = B.painter, general = FIVE, lustre = ACCENT })
        local heard = listen(t)
        local s = B.auraShell(t)
        local set = {}
        for _, key in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            set[key] = s:CreateTexture(nil, "BACKGROUND")
        end
        t.dui.ShellGlow.PaintRing(set, SWEEP[1], SWEEP[3], 0.7, "ADD")
        local piece = t.Style.EdgePieces(set.TOP)[1]
        t.session:setCombat(true)
        t.ns.Set("borderColor", "color:azure:50")
        assert.equals(nil, heard[1])
        assert.equals(true, t.ns.Borders.ready)
        t.session:setCombat(false)
        t.session:flush()
        assert.equals(false, piece:IsShown())
        assert.equals(nil, heard[1])
    end)
end)

describe("an error in a border", function()
    it("costs that frame alone, is reported once, and leaves nothing of ours on it", function()
        for _, key in ipairs(ALL) do
            local t = B.boot("Lustre:" .. key, { general = FIVE, lustre = ACCENT })
            local heard = listen(t)
            local good, bad = t.shell(), t.shell()
            local onGood = B.record(t, good)
            layout(t, good)
            onGood.stop()
            local want = onGood.shown()
            local onBad = B.record(t, bad)
            layout(t, bad)
            assert.truthy(onBad.shown() > 0)
            local px = t.dui.Pixel.Px
            t.dui.Pixel.Px = function(frame, n)
                assert(frame ~= bad, "changed")
                return px(frame, n)
            end
            local hooks = t.dui.fake.lookHooks()
            for _ = 1, 12 do
                layout(t, bad)
                t.Style.PaintShellColors(bad)
                t.Style.ShellColorsFromBoolean(bad, Harness.secret(true), RED, DIM)
            end
            assert.equals(1, #heard)
            assert.truthy(string.find(heard[1], "changed", 1, true))
            assert.equals(0, onBad.shown())
            assert.equals(DIM, bad.flagged.band) -- DaylightUI's own colors for threat
            assert.equals(t.Style.BAND, (select(2, t.Style.RestColors(bad)))) -- and for the band at rest
            assert.equals(key == "glass", (select(2, t.Style.RestColors(good))) == t.Style.BAND)
            assert.equals(nil, t.ns.bordersError)
            assert.equals(true, t.ns.Borders.ready)
            assert.equals(hooks, t.dui.fake.lookHooks())
            layout(t, good)
            assert.equals(want, onGood.shown())
            -- Another style gets its chance.
            t.dui.Pixel.Px = px
            t.pick(key == "double" and "Lustre:bezel" or "Lustre:double")
            layout(t, bad)
            assert.equals(1, #heard)
            assert.truthy(onBad.shown() > 0)
            assert.truthy(select(2, t.Style.RestColors(bad)) ~= t.Style.BAND)
        end
    end)

    it("leaves one nameplate to DaylightUI, which lays it out again", function()
        for _, key in ipairs({ "bezel", "glass", "metal" }) do
            local laid = 0
            local t, plate, Body = B.plateBoot("Lustre:" .. key, {
                before = function(dui)
                    local GetModule = dui.GetModule
                    function dui:GetModule(name)
                        local module = GetModule(self, name)
                        if name == "Nameplates" and module and not module.counted then
                            module.counted = true
                            module.ns.Body.Layout = function()
                                laid = laid + 1
                            end
                        end
                        return module
                    end
                end,
            })
            local heard = listen(t)
            local made = B.record(t, plate.holder, plate.over)
            Body.Layout(plate)
            assert.truthy(made.shown() > 0)
            local before = laid
            plate.geo.T = "wide" -- no number any more
            Body.Layout(plate)
            Body.Layout(plate)
            assert.equals(before + 3, laid) -- the two, and one of ours to put its border back
            assert.equals(0, made.shown())
            assert.equals(1, #heard)
            assert.equals(true, t.ns.Borders.ready)
        end
    end)

    it("gives a nameplate its own band color back, also when our first piece fails", function()
        for _, first in ipairs({ true, false }) do
            local painted, broken = {}, false
            local t, plate, Body
            t, plate, Body = B.plateBoot("Lustre:bezel", {
                before = function(dui)
                    local GetModule = dui.GetModule
                    function dui:GetModule(name)
                        local module = GetModule(self, name)
                        if name == "Nameplates" and module and not module.painting then
                            module.painting = true
                            local own = module.ns.Body
                            function own.Paint(b)
                                assert(not broken, "DaylightUI's own")
                                painted[b] = select(2, dui.Style.RestColorsOf(nil, true))
                            end
                            function own.Layout(b)
                                own.Paint(b)
                            end
                        end
                        return module
                    end
                end,
            })
            local heard = listen(t)
            local other = { opts = {}, layers = plate.layers, bandCap = {} }
            if not first then
                Body.Layout(plate)
                assert.truthy(painted[plate] ~= t.Style.BAND)
            end
            plate.geo.T = "wide"
            if first then
                plate.over.CreateTexture = function()
                    error("closed")
                end
            end
            Body.Layout(plate)
            assert.equals(1, #heard)
            assert.equals(t.Style.BAND, painted[plate])
            Body.Paint(plate)
            assert.equals(t.Style.BAND, painted[plate])
            Body.Paint(other)
            assert.truthy(painted[other] ~= t.Style.BAND)
            -- An error of DaylightUI's in it is raised as without us, and nothing stays switched.
            broken = true
            assert.equals(false, (pcall(Body.Paint, plate)))
            broken = false
            Body.Paint(other)
            assert.truthy(painted[other] ~= t.Style.BAND)
        end
    end)

    it("switches all of it off when it comes again and again, and gives DaylightUI's border back", function()
        local t = B.boot("Lustre:bezel")
        local s = t.shell()
        local ring = t.layout(s)
        local before = t.dui.fake.styleRepaints
        local heard = listen(t)
        B.fail(t)
        assert.equals(1, #heard)
        assert.equals(false, t.ns.Borders.ready)
        assert.equals(false, ring.TOP:IsShown())
        assert.equals(0, t.dui.fake.lookHooks())
        assert.equals(t.Style.BAND, B.band(t, nil, true))
        assert.equals(before + 1, t.dui.fake.styleRepaints)
        t.layout(s)
        assert.equals(false, ring.TOP:IsShown())
    end)

    it("switches all of it off when our hooks do not go in", function()
        local t = B.boot("Lustre:bezel", {
            before = function(dui)
                local For = dui.API.For
                function dui.API.For(name)
                    local me = For(name)
                    local Hook = me.Hook
                    function me.Hook(tbl, key, ...)
                        return key ~= "PaintJoin" and Hook(tbl, key, ...)
                    end
                    return me
                end
            end,
        })
        assert.truthy(string.find(t.ns.bordersError, "refused a hook", 1, true))
        assert.equals(false, t.ns.Borders.ready)
        assert.equals(0, t.dui.fake.lookHooks())
    end)

    it("takes the style off every other frame when one refuses", function()
        local t = B.boot("Lustre:bezel")
        local rings = {}
        for i = 1, 3 do
            rings[i] = t.layout((t.shell()))
        end
        rings[2].TOP.Hide = function()
            error("closed")
        end
        local heard = listen(t)
        t.pick("daylight")
        assert.equals(1, #heard)
        assert.equals(false, rings[1].TOP:IsShown())
        assert.equals(false, rings[3].TOP:IsShown())
        assert.equals(true, t.ns.Borders.ready)
        assert.equals(0, t.dui.fake.lookHooks())
    end)

    it("is not ours when DaylightUI's own part raises it, and that part runs once", function()
        local runs = 0
        local t = B.boot("Lustre:bezel", {
            before = function(dui)
                dui.Style.ShellColorsFromBoolean = function()
                    runs = runs + 1
                    error("DaylightUI's own")
                end
            end,
        })
        local s = t.shell()
        t.layout(s)
        assert.equals(false, (pcall(t.Style.ShellColorsFromBoolean, s, Harness.secret(true), RED, DIM)))
        assert.equals(1, runs)
        assert.equals(nil, t.ns.bordersError)
        assert.equals(true, t.layout(s).TOP:IsShown()) -- our border on this frame goes on
    end)
end)
