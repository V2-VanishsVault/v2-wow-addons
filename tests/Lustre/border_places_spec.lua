-- Windows, frames and nameplates with a border of their own (ADR-0118): which shell is whose, every mix with
-- DaylightUI's own border, the light of each, and that nothing is hooked without need.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)

-- places = { window = style, ... }; more = further settings of ours.
local function lustre(places, more)
    local saved = { borderColor = "color:azure:50", borderFor = {} }
    for place, style in pairs(places or {}) do
        saved.borderFor[place] = { style = style, color = "color:teal:50" }
    end
    for key, value in pairs(more or {}) do
        saved[key] = value
    end
    return saved
end

local function daylight(dui)
    B.glow(dui)
    B.layouts(dui)
end

local function boot(style, places, more)
    return B.boot(style, { lustre = lustre(places, more), before = daylight })
end

local function set(t, place, name, value)
    t.ns.Set("borderFor." .. place .. "." .. name, value)
    t.session:flush() -- the light follows in the next frame
end

-- A shell of each place, laid out.
local function shells(t)
    local marked = t.env.CreateFrame("Frame", nil, t.env.UIParent)
    marked.window = true
    local out = { window = t.shell(nil, marked), frame = t.shell() }
    out.plate = t.shell({ look = { "Nameplates", "frameStyle" } })
    for _, s in pairs(out) do
        t.Style.LayoutShell(s)
    end
    return out
end

local function styleOn(s)
    return s.layer:IsShown() and s.style or "daylight"
end

local function red(texture)
    return (texture:GetVertexColor())
end

-- How many live hooks of ours DaylightUI's look has, and how many of the three that count here.
local function wrapped(t)
    local count = 0
    for _, hook in ipairs(t.dui.fake.hooks) do
        local name = hook.name
        if not hook.dead and (name == "LayoutShell" or name == "PickedShellStyle" or name == "RestColorsOf") then
            count = count + 1
        end
    end
    return count, t.dui.fake.lookHooks()
end

describe("borders by place", function()
    it("tells windows, frames and nameplates apart", function()
        local t = boot("daylight", { window = "bezel", frame = "double", plate = "neon" })
        local all = shells(t)
        assert.equals("Lustre:bezel", styleOn(all.window))
        assert.equals("Lustre:double", styleOn(all.frame))
        assert.equals("Lustre:neon", styleOn(all.plate))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("counts DaylightUI's options, setup guide and boxes as windows, and what lies in a window", function()
        local t = boot("daylight", { window = "bezel" })
        for _, name in ipairs({
            "DaylightUIOptions",
            "DaylightUIInstaller",
            "DaylightUIProfileBox",
            "DaylightUIBuffsEdgeEditor",
            "DaylightUIChatCopy",
            "DaylightUILinkBox",
            "DaylightUIMeterReport",
        }) do
            local frame = t.env.CreateFrame("Frame", nil, t.env.UIParent)
            t.env[name] = frame
            local card = t.shell(nil, t.env.CreateFrame("Frame", nil, frame))
            t.Style.LayoutShell(card)
            assert.equals("Lustre:bezel", styleOn(card))
        end
        local menu = t.shell(nil, t.env.UIParent)
        t.Style.LayoutShell(menu)
        assert.equals("daylight", styleOn(menu))
    end)

    it("has DaylightUI's own border in one place while another has ours", function()
        local t = boot("Lustre:bezel", { window = "daylight" })
        local all = shells(t)
        assert.equals("daylight", styleOn(all.window))
        assert.equals("Lustre:bezel", styleOn(all.frame))
        assert.equals("Lustre:bezel", styleOn(all.plate))
        assert.equals(t.Style.BAND, select(2, t.Style.RestColors(all.window)))
        local azure = t.ns.Tints.Stops("color:azure:50")[1]
        assert.same(azure, select(2, t.Style.RestColors(all.frame)))
        assert.equals(azure[1], red(all.frame.band.TOP))
        assert.equals(t.Style.BAND[1], red(all.window.band.TOP))
    end)

    it("has ours in one place while all others have DaylightUI's", function()
        local t = boot("daylight", { frame = "bezel" })
        local all = shells(t)
        assert.equals("daylight", styleOn(all.window))
        assert.equals("Lustre:bezel", styleOn(all.frame))
        assert.equals("daylight", styleOn(all.plate))
        assert.equals(t.Style.BAND, select(2, t.Style.RestColors(all.plate)))
        assert.same(t.ns.Tints.Stops("color:teal:50")[1], select(2, t.Style.RestColors(all.frame)))
    end)

    it("leaves another plugin's border where a place follows it", function()
        local t = B.boot("Other:x", {
            lustre = lustre({ window = "bezel" }),
            before = function(dui)
                daylight(dui)
                dui.fake.shellStyles["Other:x"] = { layout = function() end }
            end,
        })
        local all = shells(t)
        assert.equals("Lustre:bezel", styleOn(all.window))
        assert.equals("Other:x", styleOn(all.frame))
    end)

    it("leaves a theme card the style it names", function()
        local t = boot("daylight", { frame = "bezel" })
        local card = t.shell({ shellStyle = "Lustre:double" })
        t.Style.LayoutShell(card)
        assert.equals("Lustre:double", styleOn(card))
    end)

    it("gives each place its own finish, gems and metal", function()
        local t = boot("Lustre:jewel", { window = "jewel", frame = "metal" }, { borderGems = "color:crimson:50" })
        set(t, "window", "finish", "brushed")
        set(t, "frame", "metal", "circular-brushed-gold")
        local made = B.record(t)
        local all = shells(t)
        made.stop()
        assert.truthy(made.shown("metal/circular-brushed-aluminum") >= 0)
        assert.equals(t.ns.Metal.Mean("circular-brushed-gold"), select(2, t.Style.RestColors(all.frame)))
        assert.equals(true, t.ns.Metal.IsOn(all.window.layer.lustreRing))
        assert.equals(false, t.ns.Metal.IsOn(all.plate.layer.lustreRing))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("hooks nothing while nothing of ours is picked anywhere", function()
        local t = boot("daylight")
        assert.equals(0, wrapped(t))
        assert.equals(0, #t.dui.fake.held)
        set(t, "window", "style", "daylight") -- still none
        set(t, "window", "color", "color:pink:50")
        assert.equals(0, wrapped(t))
        t.pick("Other:x")
        assert.equals(0, wrapped(t))
        assert.equals(0, t.dui.fake.lookHooks(true)) -- nor ever
    end)

    it("puts in the hooks that tell the places apart only while one differs", function()
        local t = boot("Lustre:bezel")
        assert.equals(2, wrapped(t)) -- the resting color, and the layout, which the width goes with
        set(t, "plate", "style", "neon")
        assert.equals(3, wrapped(t))
        set(t, "plate", "style", "same")
        assert.equals(2, wrapped(t))
        set(t, "plate", "style", "neon")
        t.pick("daylight")
        assert.equals(3, wrapped(t))
        set(t, "plate", "style", "same")
        assert.equals(0, t.dui.fake.lookHooks())
    end)

    it("has DaylightUI paint again when a place gets or gives up a border, as nobody else tells it", function()
        local t = boot("daylight")
        local all = shells(t)
        local before = t.dui.fake.styleRepaints
        set(t, "window", "style", "bezel")
        assert.equals(before + 1, t.dui.fake.styleRepaints)
        t.Style.LayoutShell(all.window)
        assert.equals("Lustre:bezel", styleOn(all.window))
        local ring = all.window.layer.lustreRing
        assert.truthy(ring.TOP:IsShown())
        set(t, "window", "color", "color:pink:50")
        assert.equals(before + 2, t.dui.fake.styleRepaints)
        set(t, "window", "style", "same")
        assert.equals(before + 3, t.dui.fake.styleRepaints)
        assert.falsy(ring.TOP:IsShown())
        t.Style.LayoutShell(all.window)
        assert.equals("daylight", styleOn(all.window))
        assert.equals(t.Style.BAND[1], red(all.window.band.TOP))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("takes ours off a window that turns to Daylight Default while frames keep it", function()
        local t = boot("Lustre:bezel")
        local all = shells(t)
        set(t, "window", "style", "daylight")
        t.Style.LayoutShell(all.window)
        t.Style.LayoutShell(all.frame)
        assert.falsy(all.window.layer.lustreRing.TOP:IsShown())
        assert.truthy(all.frame.layer.lustreRing.TOP:IsShown())
        assert.equals(t.Style.BAND[1], red(all.window.band.TOP))
    end)

    it("asks again whose a shell is at each layout", function()
        local t = boot("daylight", { window = "bezel" })
        local s, frame = t.shell()
        t.Style.LayoutShell(s)
        assert.equals("daylight", styleOn(s))
        frame.window = true -- DaylightUI marks a window
        t.Style.LayoutShell(s)
        assert.equals("Lustre:bezel", styleOn(s))
    end)

    it("follows all borders for a style it does not know", function()
        local t = boot("Lustre:bezel", { window = "from-a-newer-version" })
        local all = shells(t)
        assert.equals("Lustre:bezel", styleOn(all.window))
        assert.same(t.ns.Tints.Stops("color:azure:50")[1], select(2, t.Style.RestColors(all.window)))
        assert.equals("same", t.ns.Borders.PlaceStyle("window"))
    end)

    it("shows old saved settings as before, and fills in the new ones", function()
        local t = B.boot("Lustre:bezel", { lustre = { borderColor = "color:azure:50" }, before = daylight })
        local all = shells(t)
        for place, s in pairs(all) do
            assert.equals("Lustre:bezel", styleOn(s))
            assert.equals("same", t.ns.Borders.PlaceStyle(place))
        end
        assert.equals("none", t.ns.Get("borderFinish"))
        assert.equals("border", t.ns.Get("borderGems"))
    end)

    it("passes DaylightUI's own error on, and still knows whose turn it is", function()
        local t = B.boot("daylight", {
            lustre = lustre({ window = "bezel" }),
            before = function(dui)
                daylight(dui)
                local layout = dui.Style.LayoutShell
                dui.Style.LayoutShell = function(s)
                    if s.broken then
                        error("DaylightUI's own")
                    end
                    return layout(s)
                end
            end,
        })
        local all = shells(t)
        all.window.broken = true
        local ran, why = pcall(t.Style.LayoutShell, all.window)
        assert.equals(false, ran)
        assert.truthy(tostring(why):find("DaylightUI's own", 1, true))
        assert.equals(nil, (t.Style.PickedShellStyle())) -- nobody is being laid out
        t.Style.LayoutShell(all.frame)
        assert.equals("daylight", styleOn(all.frame))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("gives everything back after too many errors, in every place", function()
        local t = boot("daylight", { window = "bezel", frame = "neon" })
        local before = t.dui.fake.styleRepaints
        for _ = 1, 5 do
            local s = t.shell()
            t.dui.Pixel.Px = function()
                error("changed")
            end
            t.Style.LayoutShell(s)
        end
        assert.truthy(t.ns.bordersError)
        assert.equals(0, t.dui.fake.lookHooks())
        assert.equals(false, t.ns.Borders.ready)
        assert.truthy(t.dui.fake.styleRepaints > before)
    end)
end)

describe("the light of each place", function()
    local function glowOf(t, s)
        return t.dui.ShellGlow.Of(s)
    end

    it("holds DaylightUI's one setting while all places have the same", function()
        local t = boot("Lustre:neon")
        assert.equals(1, #t.dui.fake.held)
        set(t, "window", "style", "neon")
        set(t, "window", "color", "color:azure:50")
        assert.equals("soft", t.dui.fake.held[#t.dui.fake.held].values.glow)
    end)

    it("lights only the place whose style brings a light", function()
        local t = boot("daylight", { plate = "neon" })
        local all = shells(t)
        assert.equals(nil, glowOf(t, all.window))
        assert.equals(nil, glowOf(t, all.frame))
        assert.equals("soft", glowOf(t, all.plate).style)
        assert.same(t.ns.Tints.Stops("color:teal:50")[1], glowOf(t, all.plate).custom)
        assert.equals(nil, t.dui.fake.general.glow) -- nothing is held
        all.plate.opts.glowFrom = { glowPart = "off" }
        assert.equals(nil, glowOf(t, all.plate)) -- the player's own choice for one frame stays
        set(t, "plate", "style", "bezel")
        all.plate.opts.glowFrom = nil
        assert.equals(nil, glowOf(t, all.plate))
    end)

    it("leaves the player's own glow to a place without a light of ours, and lights two in their own colors", function()
        local t = B.boot("Lustre:neon", {
            lustre = lustre({ window = "bezel", frame = "neon" }),
            general = { glow = "neon", glowPx = 20 },
            before = daylight,
        })
        local all = shells(t)
        assert.equals("neon", glowOf(t, all.window).style)
        assert.equals(20, glowOf(t, all.window).px)
        assert.same(t.ns.Tints.Stops("color:teal:50")[1], glowOf(t, all.frame).custom)
        assert.same(t.ns.Tints.Stops("color:azure:50")[1], glowOf(t, all.plate).custom)
        assert.equals("soft", t.dui.ShellGlow.OfPart(nil).style) -- a portrait's own: a frame's
        assert.equals(false, t.ns.Borders.LightIsOff("frame"))
        t.pick("daylight")
        set(t, "frame", "style", "same")
        assert.equals(20, glowOf(t, all.plate).px)
    end)
end)

describe("the light of shells on aura buttons, which no repaint of DaylightUI reaches", function()
    -- A shell made before the lights differed, that notes the glow it is laid out with.
    local function aura(t)
        local s = t.shell(nil, t.env.CreateFrame("AuraButton", nil, t.env.UIParent))
        local layout = t.Style.LayoutShell
        t.Style.LayoutShell = function(shell, ...)
            shell.laidOut = (shell.laidOut or 0) + 1
            shell.lit = t.dui.ShellGlow.Of(shell)
            return layout(shell, ...)
        end
        t.Style.LayoutShell(s)
        t.Style.Untrack(s)
        s.laidOut = 0
        return s
    end

    it("comes, changes its color and goes with the light of frames", function()
        local t = boot("daylight")
        local s, plain = aura(t), t.shell()
        assert.equals(nil, s.lit)
        set(t, "frame", "color", "color:teal:50")
        set(t, "frame", "style", "neon")
        assert.same(t.ns.Tints.Stops("color:teal:50")[1], s.lit.custom)
        assert.equals(1, s.laidOut)
        assert.equals(nil, plain.laidOut) -- DaylightUI repaints that one itself
        set(t, "frame", "color", "color:pink:50")
        assert.same(t.ns.Tints.Stops("color:pink:50")[1], s.lit.custom)
        set(t, "frame", "style", "same")
        assert.equals(nil, s.lit)
        assert.equals(nil, t.ns.bordersError)
    end)

    it("is left to DaylightUI while all places have the same light, or none", function()
        local t = boot("daylight", { window = "double" })
        local s = aura(t)
        set(t, "window", "color", "color:pink:50")
        set(t, "window", "style", "same")
        assert.equals(0, s.laidOut)
        t.pick("Lustre:neon") -- one light: DaylightUI hears of its own setting
        assert.equals(0, s.laidOut)
    end)

    it("waits while the client locks aura buttons, and an error on one keeps no other from it", function()
        local t = boot("daylight")
        local bad, s = aura(t), aura(t)
        local layout = t.Style.LayoutShell
        t.Style.LayoutShell = function(shell, ...)
            if shell == bad then
                error("locked")
            end
            return layout(shell, ...)
        end
        s.laidOut = 0
        t.session:setCombat(true)
        set(t, "frame", "style", "neon")
        assert.equals(0, s.laidOut)
        local seen = {}
        t.env.geterrorhandler = function()
            return function(err)
                seen[#seen + 1] = tostring(err)
            end
        end
        t.session:setCombat(false)
        t.session:flush()
        assert.truthy(s.lit)
        assert.equals(1, #seen)
        assert.truthy(seen[1]:find("locked", 1, true))
        assert.equals(nil, t.ns.bordersError)
    end)
end)

describe("nameplates with a border of their own", function()
    local function plateBoot(style, places, more)
        return B.plateBoot(style, { lustre = lustre(places, more), before = daylight })
    end

    it("draws ours on nameplates alone", function()
        local t, plate, Body = plateBoot("daylight", { plate = "bezel" })
        local made = B.record(t, plate.holder, plate.over)
        Body.Layout(plate)
        assert.equals(4, made.shown("bezel-strip"))
        local _, band = t.Style.RestColorsOf(nil, true)
        assert.equals(t.Style.BAND, band) -- an action button asks without a name: a frame
        assert.equals(nil, t.ns.bordersError)
    end)

    it("leaves nameplates to DaylightUI while windows and frames have ours", function()
        local t, plate, Body = plateBoot("Lustre:bezel", { plate = "daylight" })
        local made = B.record(t, plate.holder, plate.over)
        Body.Layout(plate)
        assert.equals(0, made.shown("bezel-strip"))
        assert.same(t.ns.Tints.Stops("color:azure:50")[1], (select(2, t.Style.RestColorsOf(nil, true))))
    end)

    it("knows a nameplate is asking for its resting color while DaylightUI paints it", function()
        local seen
        local t, plate, Body = B.plateBoot("Lustre:bezel", {
            lustre = lustre({ plate = "daylight" }),
            before = daylight,
        })
        t.pick("daylight")
        set(t, "plate", "style", "same") -- all hooks out: DaylightUI's own Paint is there to change
        Body.Paint = function()
            seen = select(2, t.Style.RestColorsOf(nil, true))
        end
        set(t, "plate", "style", "daylight")
        t.pick("Lustre:bezel")
        Body.Paint(plate)
        assert.equals(t.Style.BAND, seen)
        set(t, "plate", "style", "double")
        Body.Paint(plate)
        assert.same(t.ns.Tints.Stops("color:teal:50")[1], seen)
    end)

    it("lays its nameplates out again when they give the style up", function()
        local t, plate, Body = plateBoot("Lustre:bezel", {})
        Body.Layout(plate)
        local made = 0
        plate.geo.l.top, plate.geo.r.top = 0, 0
        t.dui.fake.modules.Nameplates.ns.Body = Body
        local layout = Body.Layout
        Body.Layout = function(...)
            made = made + 1
            return layout(...)
        end
        set(t, "plate", "style", "daylight")
        assert.equals(1, made)
        assert.equals(nil, t.ns.bordersError)
    end)

    it("has Glass on nameplates alone", function()
        local t, plate, Body = plateBoot("daylight", { plate = "glass" })
        plate.shadow, plate.fillet, plate.layers.outline, plate.layers.line = {}, {}, {}, {}
        Body.Layout(plate)
        assert.equals(nil, t.ns.bordersError)
        assert.truthy(t.ns.Glass.plates[plate].on)
        local s = t.shell()
        s.styleHid, s.shadow = {}, {}
        t.Style.LayoutShell(s)
        assert.equals(nil, t.ns.Glass.panes[s])
        set(t, "plate", "style", "same")
        assert.falsy(t.ns.Glass.plates[plate].on)
    end)
end)
