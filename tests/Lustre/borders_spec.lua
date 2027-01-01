-- Borders.lua: the shell styles, the band's color, threat over it, nameplates, portraits, Neon's glow, and
-- that DaylightUI's own border comes back completely. Brushed metal and Glass have specs of their own.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)
local boot, band, fail, record = B.boot, B.band, B.fail, B.record
local plateBoot, socketBoot = B.plateBoot, B.socketBoot
local RED, DIM, SWEEP = B.RED, B.DIM, B.SWEEP

local function liveHooks(dui)
    return dui.fake.lookHooks()
end

describe("border styles", function()
    it(
        "registers its styles, which hide nothing by DaylightUI's own list, and changes nothing else by default",
        function()
            local t = boot()
            local order = {}
            for _, call in ipairs(t.dui.fake.byMethod("AddShellStyle")) do
                order[#order + 1] = call.spec.label
                assert.equals(0, #call.spec.hide)
            end
            assert.equals("Bezel,Neon tube,Double line,Jeweled,Glass,Brushed metal", table.concat(order, ","))
            assert.equals(0, t.dui.fake.lookHooks(true))
            assert.equals(0, #t.dui.fake.held)
            assert.equals(0, t.dui.fake.styleRepaints)
            assert.equals(t.Style.BAND, band(t, nil, true))
            assert.equals("daylight", t.ns.Borders.Picked())
        end
    )

    it("colors DaylightUI's own dark band, and only that", function()
        local t = boot("Lustre:bezel")
        local azure = t.ns.Tints.Stops("color:azure:50")[1]
        assert.equals(azure[1], band(t, nil, true)[1])
        assert.equals(t.Style.BORDER, (t.Style.RestColorsOf(nil, true)))
        assert.equals(t.Style.BAND, band(t, nil, false)) -- a thin border has no band
        assert.equals(t.Style.BAND, band(t, { accentPair = {} }, true)) -- a sample of another theme
        assert.equals(band(t, nil, true), band(t, nil, true)) -- one table: DaylightUI caches by it
    end)

    it("takes everything back when the style is switched off", function()
        local t = boot("Lustre:jewel")
        local s = t.shell()
        local ring = t.layout(s)
        assert.equals(true, ring.TOP:IsShown())
        assert.truthy(liveHooks(t.dui) > 0)
        t.pick("daylight")
        assert.equals(0, liveHooks(t.dui))
        assert.equals(false, ring.TOP:IsShown())
        assert.equals(false, ring.TOPLEFT:IsShown())
        assert.equals(t.Style.BAND, band(t, nil, true))
        t.pick("Other:x")
        assert.equals(0, liveHooks(t.dui))
        assert.equals(nil, t.ns.Borders.Picked())
        t.pick("Lustre:double")
        assert.equals("double", t.ns.Borders.Picked())
        assert.truthy(t.layout(s).TOP:GetTexture():find("double-strip.png", 1, true))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("runs a gradient along the long edges, and gives each side its end", function()
        local t = boot("Lustre:bezel", { general = { accentStops = SWEEP }, lustre = { borderColor = "accent" } })
        local s = t.shell()
        t.layout(s)
        t.Style.PaintShellColors(s)
        assert.truthy(s.band.TOP.swept)
        assert.equals(1, (s.band.LEFT:GetVertexColor()))
        assert.equals(1, (select(3, s.band.RIGHT:GetVertexColor())))
        assert.equals(1, (s.bandSlant.left:GetVertexColor()))
    end)

    it("keeps DaylightUI's threat color bright under the shading, and rests again after it", function()
        local t = boot("Lustre:bezel", { general = { accentStops = SWEEP }, lustre = { borderColor = "accent" } })
        local s = t.shell()
        local ring = t.layout(s)
        s.opts.borderColor, s.opts.bandColor = RED, DIM
        t.Style.PaintShellColors(s)
        assert.equals(0.8, (s.band.TOP:GetVertexColor()))
        assert.equals(0.3, ring.TOP:GetAlpha())
        s.opts.borderColor, s.opts.bandColor = nil, nil
        t.Style.PaintShellColors(s)
        assert.equals(1, ring.TOP:GetAlpha())
        -- A hovered button or an item's quality is no alarm.
        s.opts.borderColor, s.opts.bandColor = { 0.4, 0.8, 1 }, { 0.28, 0.56, 0.7 }
        t.Style.PaintShellColors(s)
        assert.equals(1, ring.TOP:GetAlpha())
    end)

    it("hands a secret threat flag to the client, on every style, and never tests it", function()
        for _, key in ipairs({ "bezel", "neon", "double", "jewel" }) do
            local t = boot("Lustre:" .. key, { general = { accentStops = SWEEP }, lustre = { borderColor = "accent" } })
            local s = t.shell()
            local create = s.CreateTexture
            local red = {}
            s.CreateTexture = function(...)
                local texture = create(...)
                red[#red + 1] = texture
                return texture
            end
            local ring = t.layout(s)
            local before = #red
            t.Style.ShellColorsFromBoolean(s, Harness.secret(false), RED, DIM)
            assert.equals(nil, t.ns.bordersError)
            assert.equals(0.8, s.flagged.band[1])
            assert.equals(0.3, ring.TOP._alphaFromBoolean.ifTrue)
            assert.equals(1, s.band.RIGHT._vertexFromBoolean.ifFalse[3]) -- rests in its own end's color
            assert.equals(before + 2, #red) -- red edges over the two long ones
            assert.equals(1, red[#red]._alphaFromBoolean.ifTrue)
            t.Style.PaintShellColors(s)
            assert.equals(false, red[#red]:IsShown())
        end
    end)

    it("draws no shading where there is no band, or a cut corner", function()
        local t = boot("Lustre:bezel")
        local s = t.shell()
        assert.equals(nil, t.layout(s, { heavy = false }))
        local ring = t.layout(s)
        t.layout(s, { heavy = false })
        assert.equals(false, ring.TOP:IsShown())
        t.layout(s)
        t.layout(s, { borderPx = 3 })
        assert.equals(false, ring.TOP:IsShown()) -- one pixel of band: flat color
        t.layout(s)
        assert.equals(true, ring.TOP:IsShown())
        s:GetParent().cut = 12
        t.layout(s)
        assert.equals(false, ring.TOP:IsShown())
    end)

    it("sets a gem at each end of a bar, four on a window, and none on a button", function()
        for size, want in pairs({ ["100x24"] = 2, ["400x300"] = 4, ["36x36"] = 0 }) do
            local w, h = string.match(size, "(%d+)x(%d+)")
            local t = boot("Lustre:jewel")
            local s, gems = t.shell(), {}
            local create = t.env.CreateFrame
            t.env.CreateFrame = function(...)
                local frame = create(...)
                local texture = frame.CreateTexture
                frame.CreateTexture = function(...)
                    gems[#gems + 1] = texture(...)
                    return gems[#gems]
                end
                return frame
            end
            t.layout(s, { w = tonumber(w), h = tonumber(h) })
            local shown = 0
            for _, texture in ipairs(gems) do
                if texture:GetTexture() == t.ns.Texture("gem") and texture:IsShown() then
                    shown = shown + 1
                end
            end
            assert.equals(want, shown)
        end
    end)

    it("holds the border glow for Neon in the picked color, and gives it back", function()
        local t = boot("Lustre:neon")
        assert.equals(1, #t.dui.fake.held)
        assert.equals("custom", t.dui.fake.held[1].values.glowColor)
        t.dui.fake.fire("StyleChanged")
        assert.equals(1, #t.dui.fake.held)
        t.ns.Set("borderColor", "accent")
        t.session:flush() -- the light follows in the next frame
        assert.equals("border", t.dui.fake.held[1].values.glowColor) -- DaylightUI's: it turns red with threat
        t.ns.Set("borderColor", "gradient:" .. t.ns.GradientData.gradients[1].key)
        t.session:flush()
        assert.equals("custom2", t.dui.fake.held[1].values.glowColor)
        assert.equals(1, #t.dui.fake.held)
        t.pick("Lustre:bezel")
        assert.equals(0, #t.dui.fake.held)
        for _, other in ipairs({ "daylight", "Other:x" }) do
            t.pick("Lustre:neon")
            assert.equals(1, #t.dui.fake.held)
            t.pick(other)
            assert.equals(0, #t.dui.fake.held)
        end
        t.pick("Lustre:neon")
        fail(t)
        assert.equals(0, #t.dui.fake.held)
    end)

    it("hides gems, red edges and nameplate shading when switched off, and after an error", function()
        for _, off in ipairs({
            function(t)
                t.pick("daylight")
            end,
            fail,
        }) do
            local t, plate, Body = plateBoot("Lustre:jewel", {
                general = { accentStops = SWEEP },
                lustre = { borderColor = "accent" },
            })
            local s = t.shell()
            local made = record(t, s, plate.holder, plate.over)
            t.layout(s)
            t.Style.ShellColorsFromBoolean(s, true, RED, DIM) -- the red edges show
            Body.Layout(plate)
            assert.equals(4, made.shown("gem"))
            assert.equals(8, made.shown("bezel-strip"))
            assert.equals(8, made.shown("bezel-corner"))
            assert.equals(22, made.shown())
            off(t, s)
            assert.equals(0, made.shown())
        end
    end)

    it("turns gems red with threat, and back", function()
        local t = boot("Lustre:jewel")
        local s = t.shell()
        local made = record(t, s)
        t.layout(s)
        local gem
        for _, texture in ipairs(made) do
            gem = texture:GetTexture() == t.ns.Texture("gem") and texture or gem
        end
        local rest = { gem:GetVertexColor() }
        s.opts.borderColor, s.opts.bandColor = RED, DIM
        t.Style.PaintShellColors(s)
        assert.equals(1, (gem:GetVertexColor()))
        assert.equals(0.45, (select(2, gem:GetVertexColor())))
        s.opts.borderColor, s.opts.bandColor = nil, nil
        t.Style.PaintShellColors(s)
        assert.equals(rest[1], (gem:GetVertexColor()))
        assert.equals(rest[2], (select(2, gem:GetVertexColor())))
    end)

    it("keeps gems in the middle of their sides, and counts them again when DaylightUI resizes a window", function()
        local t = boot("Lustre:jewel")
        local s = t.shell()
        local made = record(t, s)
        t.layout(s, { w = 0, h = 0 }) -- a window made before it has a size
        assert.equals(0, made.shown("gem"))
        local over = s.layer.lustreOver
        local function resize(w, h)
            over:GetScript("OnSizeChanged")(over, w, h)
        end
        resize(400, 300)
        assert.equals(4, made.shown("gem"))
        local sides = {}
        for _, texture in ipairs(made) do
            if texture:GetTexture() == t.ns.Texture("gem") then
                assert.equals(1, texture:GetNumPoints())
                local point, to, side = texture:GetPoint(1)
                assert.equals("CENTER", point)
                assert.equals(s, to)
                sides[#sides + 1] = side
            end
        end
        table.sort(sides)
        assert.equals("BOTTOM,LEFT,RIGHT,TOP", table.concat(sides, ","))
        resize(400, 40)
        assert.equals(2, made.shown("gem"))
        resize(Harness.secret(400), Harness.secret(300))
        assert.equals(2, made.shown("gem"))
        resize(30, 30)
        assert.equals(0, made.shown("gem"))
        resize(400, 300)
        t.pick("daylight")
        resize(500, 300)
        assert.equals(0, made.shown("gem"))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("does not take DaylightUI's Elite outline for threat", function()
        local t = boot("Lustre:bezel")
        local s, frame = t.shell()
        local ring = t.layout(s)
        local gold, dim = { 1, 0.8, 0.3 }, { 0.45, 0.36, 0.135 }
        frame.eliteEdge = gold
        s.band.TOP:SetVertexColor(dim[1], dim[2], dim[3], 1)
        s.opts.borderColor, s.opts.bandColor = gold, dim
        t.Style.PaintShellColors(s)
        assert.equals(1, ring.TOP:GetAlpha())
        assert.equals(0.45, (s.band.TOP:GetVertexColor())) -- as DaylightUI painted it
        s.opts.borderColor, s.opts.bandColor = RED, DIM -- the elite attacks
        t.Style.PaintShellColors(s)
        assert.equals(0.3, ring.TOP:GetAlpha())
        assert.equals(0.8, (s.band.TOP:GetVertexColor()))
    end)

    it("repaints once when the color changes, and not when nothing did", function()
        local t = boot("Lustre:bezel", { lustre = { borderColor = "accent" } })
        local before = t.dui.fake.styleRepaints
        t.dui.fake.fire("StyleChanged")
        assert.equals(before, t.dui.fake.styleRepaints)
        t.dui.fake.general.accentStops = SWEEP
        t.dui.fake.fire("StyleChanged")
        t.dui.fake.fire("StyleChanged")
        assert.equals(before + 1, t.dui.fake.styleRepaints)
    end)

    it("shades nameplates, which draw their border themselves, but makes nothing in a fight", function()
        local Body = { Layout = function() end, Paint = function() end }
        local fight = true
        local t = boot("Lustre:jewel", {
            general = { accentStops = SWEEP },
            lustre = { borderColor = "accent" },
            before = function(dui, session)
                dui.fake.addScope("Nameplates", {})
                dui.fake.modules.Nameplates.ns = { Body = Body }
                session.env.InCombatLockdown = function()
                    return fight
                end
            end,
        })
        local plate = { opts = {}, bandCap = {}, layers = { band = {} } }
        plate.holder = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        plate.over = t.env.CreateFrame("Frame", nil, plate.holder)
        plate.geo = {
            heavy = true,
            T = 4,
            R = 4,
            one = 1,
            W = 200,
            H = 12,
            l = { angled = false, top = 0, bottom = 0 },
            r = { angled = true, top = 0, bottom = 7 },
        }
        for _, key in ipairs({ "mid", "left", "right" }) do
            plate.layers.band[key] = plate.holder:CreateTexture(nil, "BORDER")
        end
        local made = 0
        local create = plate.holder.CreateTexture
        plate.holder.CreateTexture = function(...)
            made = made + 1
            return create(...)
        end
        Body.Layout(plate)
        assert.equals(0, made)
        fight = false
        Body.Layout(plate)
        assert.equals(4, made)
        assert.truthy(plate.layers.band.mid.swept)
        assert.equals(1, (select(3, plate.layers.band.right:GetVertexColor())))
        plate.borderColor, plate.bandColor = RED, DIM
        Body.Paint(plate)
        assert.equals(0.8, (plate.layers.band.mid:GetVertexColor()))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("shades a nameplate's edges and corners in the style's own pictures", function()
        local t, plate, Body = plateBoot("Lustre:double")
        local made = record(t, plate.holder, plate.over)
        Body.Layout(plate)
        assert.equals(4, made.shown("double-strip"))
        assert.equals(4, made.shown("double-corner"))
        plate.opts.noBorder = true
        Body.Layout(plate)
        assert.equals(0, made.shown())
        assert.equals(nil, t.ns.bordersError)
    end)

    it("gives nameplates its gradient while Gradient window borders is on without a gradient accent", function()
        local t, plate, Body = plateBoot("Lustre:bezel", {})
        t.ns.Set("borderColor", "gradient:" .. t.ns.GradientData.gradients[1].key)
        t.Style.LookOf = function()
            return { borderAlpha = 1, gradientBorder = true }
        end
        Body.Layout(plate)
        assert.truthy(plate.layers.band.mid.swept)
        plate.layers.band.mid.swept = nil
        t.dui.fake.general.accentStops = SWEEP -- now the sweep is DaylightUI's
        Body.Paint(plate)
        assert.equals(nil, plate.layers.band.mid.swept)
    end)

    it("takes the portrait's shading away when the portrait goes, moves or takes the classic look", function()
        local t, s, frame, Socket = socketBoot("Lustre:jewel")
        local onFrame, onPortrait = record(t, frame.socket), record(t, frame.portrait)
        local gems = record(t, s)
        t.layout(s)
        assert.equals(2, gems.shown("gem"))
        local inFrame, free = { half = 30, wide = 0 }, { half = 30, wide = 0, free = true }
        Socket.Layout(frame, inFrame)
        assert.equals(2, onFrame.shown("bezel-ring"))
        assert.equals(1, gems.shown("gem")) -- none under the portrait
        t.layout(s)
        assert.equals(1, gems.shown("gem"))
        Socket.Layout(frame, nil) -- None, or the classic look
        t.Style.PaintJoin(s.join, s) -- DaylightUI paints the join it has put away
        assert.equals(0, onFrame.shown("bezel-ring"))
        assert.equals(2, gems.shown("gem"))
        Socket.Layout(frame, inFrame)
        assert.equals(2, onFrame.shown("bezel-ring"))
        Socket.Layout(frame, free)
        t.Style.PaintJoin(s.join, s)
        assert.equals(0, onFrame.shown("bezel-ring"))
        assert.equals(2, onPortrait.shown("bezel-ring"))
        Socket.Layout(frame, nil)
        assert.equals(0, onPortrait.shown("bezel-ring"))
        -- The portrait goes away while another border is on, when nobody tells us.
        Socket.Layout(frame, inFrame)
        assert.equals(2, onFrame.shown("bezel-ring"))
        t.pick("daylight")
        Socket.Layout(frame, nil)
        t.pick("Lustre:jewel")
        t.Style.PaintJoin(s.join, s)
        assert.equals(0, onFrame.shown("bezel-ring"))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("fades a portrait's shading under threat, and colors its ring in its own end's color at rest", function()
        local t, s, frame, Socket = socketBoot("Lustre:bezel", {
            general = { accentStops = SWEEP },
            lustre = { borderColor = "accent" },
        })
        t.layout(s)
        local made = record(t, frame.socket)
        Socket.Layout(frame, { half = 30, wide = 0 })
        local j = s.join
        j.color = RED
        t.Style.PaintJoin(j, s)
        assert.equals(0.3, made[1]:GetAlpha())
        j.color = nil
        j.band:SetVertexColor(0, 0, 0, 1)
        t.Style.PaintJoin(j, s)
        assert.equals(1, made[1]:GetAlpha())
        assert.equals(1, (select(3, j.band:GetVertexColor())))
    end)

    it("runs the shading on round a portrait set into its frame, in its own end's color", function()
        local Socket = { Layout = function() end }
        function Socket.Join(frame)
            return frame.join
        end
        local t = boot("Lustre:bezel", {
            general = { accentStops = SWEEP },
            lustre = { borderColor = "accent" },
            before = function(dui)
                dui.fake.addScope("UnitFrames", {})
                dui.fake.modules.UnitFrames.ns = { Socket = Socket }
            end,
        })
        local s, frame = t.shell({ coveredEnd = "right" })
        t.layout(s)
        frame.socket = t.env.CreateFrame("Frame", nil, frame)
        local made, create = {}, frame.socket.CreateTexture
        frame.socket.CreateTexture = function(...)
            made[#made + 1] = create(...)
            return made[#made]
        end
        frame.join = { side = "right", band = s:CreateTexture(nil, "BORDER") }
        Socket.Layout(frame, { half = 30, wide = 0 })
        assert.equals(2, #made)
        assert.equals(t.ns.Texture("bezel-ring"), made[1]:GetTexture())
        assert.equals(1, (select(3, frame.join.band:GetVertexColor())))
        t.pick("daylight")
        assert.equals(0, made[1]:GetAlpha())
        assert.equals(nil, t.ns.bordersError)
    end)

    it("offers nothing and changes nothing when one of DaylightUI's internals is missing", function()
        for _, name in ipairs({ "RestColorsOf", "PaintShellColors", "BAND" }) do
            local t = boot("Lustre:bezel", {
                before = function(dui)
                    dui.Style[name] = nil
                end,
            })
            assert.equals(false, t.ns.Borders.ready)
            assert.equals(0, #t.dui.fake.byMethod("AddShellStyle"))
            assert.equals(0, t.dui.fake.lookHooks(true))
        end
        assert.equals(false, boot(nil, { noStyle = true }).ns.Borders.ready)
    end)

    it("uses the ratios its textures are drawn for", function()
        local function numbers(path, name)
            local file = assert(io.open(path, "rb"))
            local text = file:read("*a")
            file:close()
            return (string.gsub(assert(string.match(text, name .. "[^=]*= [%[{]([^%]}]+)[%]}]"), name), "[%s]", ""))
        end
        local lua, ts = "addons/Lustre/Borders.lua", "scripts/border-textures.ts"
        assert.equals(numbers(ts, "const RATIOS"), numbers(lua, "local RATIOS"))
        -- The drawing's last ring cell is the thin one, RING_SMALL in the code.
        assert.equals(numbers(ts, "const RING_RATIOS"), numbers(lua, "local RING_RATIOS") .. ",11")
    end)

    it("leaves a border glow setting alone once the player changed it, until the style is picked again", function()
        local t = boot("Lustre:neon")
        assert.truthy(t.dui.fake.held[1].values.glow)
        t.dui.fake.playerSets("general", "glow", "off")
        assert.equals("off", t.dui.fake.general.glow)
        assert.equals(true, t.ns.Borders.LightIsOff())
        t.ns.Set("borderColor", "accent")
        t.dui.fake.fire("StyleChanged")
        assert.equals(1, #t.dui.fake.held)
        assert.equals(nil, t.dui.fake.held[1].values.glow)
        assert.equals("border", t.dui.fake.held[1].values.glowColor) -- the rest is still ours
        -- After a reload too.
        local again = boot("Lustre:neon", { lustre = { borderGlowKept = t.ns.Get("borderGlowKept") } })
        assert.equals(nil, again.dui.fake.held[1].values.glow)
        assert.truthy(again.dui.fake.held[1].values.glowColor)
        t.pick("Lustre:bezel")
        assert.equals(false, t.ns.Borders.LightIsOff())
        t.pick("Lustre:neon")
        assert.truthy(t.dui.fake.held[1].values.glow)
        assert.equals("", t.ns.Get("borderGlowKept"))
    end)

    it("keeps the gradient on a shell whose outline alone has a color, as a tooltip in its item's quality", function()
        local t = boot("Lustre:bezel", { general = { accentStops = SWEEP }, lustre = { borderColor = "accent" } })
        local s = t.shell({ borderColor = { 0.6, 0.2, 0.9 } })
        t.layout(s)
        t.Style.PaintShellColors(s)
        assert.truthy(s.band.TOP.swept)
        s.opts.bandColor, s.band.TOP.swept = DIM, nil
        t.layout(s)
        t.Style.PaintShellColors(s)
        assert.equals(nil, s.band.TOP.swept)
    end)
end)
