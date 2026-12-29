-- The shine that runs over a border (ADR-0132): who gets one, what it is made of, when it runs, and that it goes.
-- That it follows the border and stays off the contents is only to be seen in game.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)

local function boot(shine, more, style)
    local saved = { borderColor = "color:azure:50", borderShine = shine, borderFor = more }
    return B.boot(style or "Lustre:bezel", {
        lustre = saved,
        before = function(dui)
            B.glow(dui)
            B.layouts(dui)
        end,
    })
end

-- A shell laid out at 200 x 80 (tests/stubs/borders.lua), and the frames the shine made: edges, corners.
local function laid(t, opt, parent)
    local s = t.shell(opt, parent)
    local made = {}
    local create = t.env.CreateFrame
    t.env.CreateFrame = function(...)
        local frame = create(...)
        local group = frame.CreateAnimationGroup
        frame.CreateAnimationGroup = function(...)
            made[#made + 1] = { frame = frame, group = group(...) }
            return made[#made].group
        end
        return frame
    end
    t.Style.LayoutShell(s)
    t.env.CreateFrame = create
    return s, made
end

describe("the shine of a border", function()
    it("makes nothing while it is off", function()
        local _, made = laid(boot("off"))
        assert.equals(0, #made)
    end)

    it("runs once as the frame opens, and again each time", function()
        local s, made = laid(boot("open"))
        assert.equals(2, #made)
        for _, sheet in ipairs(made) do
            assert.equals("NONE", sheet.group._looping)
            assert.truthy(sheet.group:IsPlaying())
        end
        s:GetParent():Hide()
        assert.falsy(made[1].group:IsPlaying())
        local plays = made[2].group._plays
        s:GetParent():Show()
        assert.equals(plays + 1, made[2].group._plays)
    end)

    it("moves a mask from off the left side to off the right one, and waits between two runs", function()
        local _, made = laid(boot("often"))
        for _, sheet in ipairs(made) do
            local move = sheet.group:GetAnimations()
            assert.equals("Translation", move._kind)
            assert.equals("MaskTexture", move._target._type)
            assert.equals("REPEAT", sheet.group._looping)
            assert.equals(8, move._endDelay)
            local _, _, _, x = move._target:GetPoint(1)
            local side = move._target:GetWidth()
            -- At its start and end the light is off the frame, also in the row where the slanted band is nearest.
            assert.truthy(x + 40 + 0.16 * side <= 0.001)
            assert.truthy(x + move._offset[1] - 40 - 0.16 * side >= 200 - 0.001)
            -- The mask is tall enough: the band reaches the top and the bottom edge whole.
            assert.truthy(side / 2 >= 40 + 0.16 * side - 0.001)
        end
    end)

    it("keeps its place in the run when the same border is laid out again", function()
        local t = boot("calm")
        local s, made = laid(t)
        local plays = made[1].group._plays
        t.Style.LayoutShell(s)
        assert.equals(plays, made[1].group._plays)
    end)

    it("waits out a pause when the size changes after the first run, and starts over during it", function()
        local t = boot("often")
        local now = 100
        t.env.GetTime = function()
            return now
        end
        local s, made = laid(t)
        local over, move = s.layer.lustreOver, made[1].group:GetAnimations()
        local grow = over:GetScript("OnSizeChanged")
        grow(over, 220, 80)
        assert.equals(0, move._delay)
        assert.equals(8, move._endDelay)
        now = 105
        grow(over, 240, 80)
        assert.equals(8, move._delay)
        assert.equals(0, move._endDelay)
        assert.truthy(made[1].group:IsPlaying())
        s:GetParent():Hide()
        s:GetParent():Show()
        assert.equals(0, move._delay)
        assert.equals(8, move._endDelay)
    end)

    it("does not run once more when a frame that has shone grows", function()
        local t = boot("open")
        local now = 100
        t.env.GetTime = function()
            return now
        end
        local s, made = laid(t)
        local plays = made[1].group._plays
        now = 105
        s.layer.lustreOver:GetScript("OnSizeChanged")(s.layer.lustreOver, 240, 80)
        assert.equals(plays, made[1].group._plays)
    end)

    it("leaves out the side under a portrait", function()
        local t = boot("often")
        local s = t.shell()
        local made = B.record(t, s)
        local flat = { angled = false, top = 0, bottom = 0 }
        local g = { T = 8, R = 6, one = 1, W = 200, H = 80, l = flat, r = flat }
        t.ns.Shine.Draw(s, s.layer, g, "often", { 1, 1, 1 })
        assert.equals(4, made.shown("shine-strip"))
        g.cover = { right = true, cy = 40, r = 30, off = 0, wide = 0 }
        t.ns.Shine.Draw(s, s.layer, g, "often", { 1, 1, 1 })
        assert.equals(3, made.shown("shine-strip"))
    end)

    it("is not laid with the last style's measures once Glass is on", function()
        local t = boot("often")
        local s = laid(t)
        local over = s.layer.lustreOver
        t.pick("Lustre:glass")
        local calls = 0
        t.ns.Shine.Lay = function()
            calls = calls + 1
        end
        over:GetScript("OnSizeChanged")(over, 240, 80)
        assert.equals(0, calls)
    end)

    it("goes with the choice, with the border, and comes back", function()
        local t = boot("calm")
        local s, made = laid(t)
        t.ns.Set("borderShine", "off")
        t.Style.LayoutShell(s)
        assert.falsy(made[1].frame:IsShown())
        assert.falsy(made[2].group:IsPlaying())
        t.ns.Set("borderShine", "open")
        t.Style.LayoutShell(s)
        assert.truthy(made[1].frame:IsShown())
        t.pick("daylight")
        t.Style.LayoutShell(s)
        assert.falsy(made[1].frame:IsShown())
        assert.falsy(made[2].frame:IsShown())
        assert.equals(nil, t.ns.bordersError)
    end)

    it("is not for tooltips, small frames, quiet buttons and aura buttons", function()
        local t = boot("often")
        local tip = t.env.CreateFrame("GameTooltip", nil, t.env.UIParent)
        local _, onTip = laid(t, nil, tip)
        assert.equals(0, #onTip)
        local _, quiet = laid(t, { quiet = true })
        assert.equals(0, #quiet)
        local _, aura = laid(t, nil, t.env.CreateFrame("AuraButton", nil, t.env.UIParent))
        assert.equals(0, #aura)
        for _, size in ipairs({ { 60, 40 }, { 200, 12 }, {} }) do
            local s = t.shell()
            local made = B.record(t, s)
            t.layout(s, { w = size[1] or false, h = size[2] or false })
            made.stop()
            assert.equals(0, made.shown("shine-strip"))
        end
        local s = t.shell()
        local made = B.record(t, s)
        t.layout(s, { w = 200, h = 80 })
        made.stop()
        assert.equals(4, made.shown("shine-strip"))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("stands still while motion is off in DaylightUI, and follows the switch", function()
        local t = boot("often")
        local _, made = laid(t)
        t.dui.fake.motion = false
        t.dui.fake.addRow("general", { path = "motion", type = "toggle" })
        t.dui.fake.playerSets("general", "motion", false)
        assert.falsy(made[1].group:IsPlaying())
        t.dui.fake.motion = true
        t.dui.fake.playerSets("general", "motion", true)
        assert.truthy(made[2].group:IsPlaying())
    end)

    it("is a place's own", function()
        local t = boot("off", { window = { style = "bezel", color = "accent", shine = "open" } })
        local marked = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        marked.window = true
        local _, window = laid(t, nil, marked)
        local _, frame = laid(t)
        assert.equals(2, #window)
        assert.equals(0, #frame)
    end)

    it("takes an unknown choice for off", function()
        assert.equals("off", boot("later").ns.Shine.Known("later"))
        local _, made = laid(boot("later"))
        assert.equals(0, #made)
    end)
end)
