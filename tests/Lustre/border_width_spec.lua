-- How wide a border is drawn (ADR-0147, BorderWidth.lua): by the size of its box and the player's "Border width", never
-- without a style of ours, with what lay at the old edge moved to the new one; and the borders of action buttons
-- (ActionBorders.lua). What it looks like is only to be seen in game.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)

local function boot(style, lustre, more)
    local saved = { borderColor = "color:azure:50" }
    for key, value in pairs(lustre or {}) do
        saved[key] = value
    end
    return B.boot(style, {
        lustre = saved,
        before = function(dui, session)
            B.glow(dui)
            B.layouts(dui)
            if more then
                more(dui, session)
            end
        end,
    })
end

local function shell(t, w, h, opts)
    local s, frame = t.shell(opts)
    frame:SetSize(w, h)
    t.Style.LayoutShell(s)
    return s, frame
end

local function px(t, frame)
    return t.Style.BorderPx(frame)
end

describe("the width of a border", function()
    it("goes by the size of the box, from one pixel to DaylightUI's own", function()
        local Px = boot("Lustre:bezel").ns.BorderWidth.Px
        local want = { [8] = 1, [16] = 1, [20] = 2, [24] = 2, [36] = 3, [44] = 4, [64] = 6, [100] = 8, [400] = 8 }
        for side, wide in pairs(want) do
            assert.equals(wide, Px(8, side, side, 100))
        end
        assert.equals(4, Px(8, 200, 20, 100)) -- a bar
        assert.equals(8, Px(8, 300, 60, 100))
        assert.equals(2, Px(2, 300, 60, 100)) -- never more than DaylightUI would draw
        assert.equals(12, Px(8, 300, 60, 150)) -- but for the player
        assert.equals(9, Px(8, 36, 36, 900)) -- and never most of the box
        assert.equals(1, Px(8, 36, 36, 1))
        assert.equals(8, Px(8, nil, nil, 100)) -- a size nobody knows
        assert.equals(3, Px(8, 8, 8, 100, 3))
    end)

    it("is DaylightUI's own without a style of ours, and again when ours goes", function()
        local t = boot("daylight")
        local s, frame = shell(t, 24, 24)
        local opts = s.opts
        assert.equals(8, px(t, frame))
        t.pick("Lustre:bezel")
        t.Style.LayoutShell(s)
        assert.equals(2, px(t, frame))
        t.pick("daylight")
        assert.equals(8, px(t, frame))
        assert.equals(opts, s.opts)
        assert.equals(nil, t.ns.bordersError)
    end)

    it("keeps its maker's options, and a width of the maker's own as the most", function()
        local t = boot("Lustre:bezel")
        local s, frame = shell(t, 200, 100, {
            borderPx = function(general)
                return general - 3
            end,
            window = true,
        })
        assert.equals(5, px(t, frame))
        assert.equals(true, s.opts.window)
        s.opts.quiet = true
        t.ns.BorderWidth.Give(s)
        assert.equals(true, s.opts.quiet) -- what was written while ours lay in front is kept
        s.opts = { borderPx = 6 } -- its maker gives it others
        t.Style.LayoutShell(s)
        assert.equals(6, px(t, frame))
    end)

    it("takes the player's width for its place, times that for all", function()
        local t = boot("Lustre:bezel")
        local _, small = shell(t, 40, 40)
        local _, large = shell(t, 300, 200)
        local function set(key, value)
            t.ns.Set(key, value)
            for _, frame in ipairs({ small, large }) do -- (DaylightUI lays them out again)
                t.Style.LayoutShell(frame.shell)
            end
        end
        set("borderFor.small.width", 1.5)
        assert.equals(6, px(t, small))
        assert.equals(8, px(t, large))
        set("borderWidth", 0.5)
        assert.equals(75, t.ns.Borders.WidthOf("small"))
        assert.equals(3, px(t, small))
        assert.equals(4, px(t, large))
        set("borderFor.small.width", 1)
        set("borderWidth", 1)
        assert.equals(4, px(t, small))
    end)

    it("moves what lay at the old edge to the new one, and back", function()
        local t = boot("Lustre:bezel")
        local s, frame = t.shell()
        frame:SetSize(24, 24)
        local icon, other = frame:CreateTexture(nil, "ARTWORK"), frame:CreateTexture(nil, "ARTWORK")
        for texture, inset in pairs({ [icon] = 8, [other] = 5 }) do
            texture:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset)
            texture:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, inset)
        end
        rawset(frame, "GetRegions", function()
            return icon, other
        end)
        local function inset(texture)
            local _, _, _, x = texture:GetPoint(1)
            return x
        end
        t.Style.LayoutShell(s)
        t.session:flush()
        assert.equals(2, inset(icon))
        assert.equals(5, inset(other)) -- its maker's own idea
        frame:SetSize(44, 44)
        t.Style.LayoutShell(s)
        t.session:flush()
        assert.equals(4, inset(icon))
        t.pick("daylight")
        assert.equals(8, inset(icon))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("keeps its rule while DaylightUI writes into a shell's options, and gives all of that back", function()
        local t = boot("Lustre:bezel")
        local s, frame = shell(t, 24, 24)
        local changes = s.opts.lustreChanges
        s.opts.borderPx = nil -- UnitFrames.lua's ApplyShell and WriteShell do this at every setting
        t.Style.LayoutShell(s)
        assert.equals(2, px(t, frame))
        s.opts.borderPx, s.opts.borderAlpha = 1, 0.5
        assert.equals(1, px(t, frame)) -- the player's own thickness for that frame is thinner still
        assert.truthy(s.opts.lustreChanges > changes) -- how DaylightUI sees that a layout is needed
        t.pick("daylight")
        assert.equals(1, s.opts.borderPx)
        assert.equals(0.5, s.opts.borderAlpha)
        assert.equals(nil, s.opts.lustreChanges)
    end)

    it("is DaylightUI's own in options somebody kept from when a style was on", function()
        local t = boot("Lustre:bezel")
        local s, frame = shell(t, 24, 24)
        local ours = s.opts
        t.pick("daylight")
        s.opts = ours
        assert.equals(8, px(t, frame))
    end)

    -- A frame with one texture on it, laid at the insets given: left, top, right, bottom.
    local function holding(t, l, top, r, b)
        local s, frame = t.shell()
        frame:SetSize(24, 24)
        local icon = frame:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", frame, "TOPLEFT", l, -top)
        icon:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -r, b)
        rawset(frame, "GetRegions", function()
            return icon
        end)
        t.Style.LayoutShell(s)
        t.session:flush()
        return s, frame, icon
    end

    it("leaves a bar as it is whose maker measured more than an even edge by the old number", function()
        local t = boot("Lustre:bezel")
        local _, frame, icon = holding(t, 30, 8, 8, 8) -- (a cast bar with an icon at its left)
        assert.equals(8, px(t, frame))
        assert.equals(30, (select(4, icon:GetPoint(1))))
        local slant = t.Style.GetSlant
        t.Style.GetSlant = function()
            return { side = "right" }
        end
        _, frame = holding(t, 8, 8, 8, 8)
        t.Style.GetSlant = slant
        assert.equals(8, px(t, frame))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("moves contents that had asked for the width when the box had another size", function()
        local t = boot("Lustre:bezel")
        local s, frame, icon = holding(t, 2, 2, 2, 2)
        frame:SetSize(44, 44)
        t.Style.LayoutShell(s)
        t.session:flush()
        assert.equals(4, (select(4, icon:GetPoint(1))))
    end)

    it("moves the picture on a secure button, but not in a fight", function()
        local t = boot("Lustre:bezel")
        local s, frame = t.shell()
        frame:SetSize(24, 24)
        local icon = frame:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -8)
        icon:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 8)
        rawset(icon, "IsProtected", function()
            return true
        end)
        rawset(frame, "GetRegions", function()
            return icon
        end)
        t.dui.fake.world.combat = true
        t.env.InCombatLockdown = function()
            return t.dui.fake.world.combat
        end
        t.Style.LayoutShell(s)
        t.session:flush()
        assert.equals(8, (select(4, icon:GetPoint(1))))
        t.dui.fake.world.combat = false
        t.session:fire("PLAYER_REGEN_ENABLED")
        assert.equals(2, (select(4, icon:GetPoint(1))))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("waits for the end of a fight when the game keeps the anchors of contents secret", function()
        for _, part in ipairs({ "GetNumPoints", "GetPoint" }) do
            local t = boot("Lustre:bezel")
            local s, frame = t.shell()
            frame:SetSize(24, 24)
            local icon = frame:CreateTexture(nil, "ARTWORK")
            icon:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -8)
            icon:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 8)
            rawset(frame, "GetRegions", function()
                return icon
            end)
            local hidden, real = true, icon[part]
            local secret = setmetatable({}, { -- as the client's: whoever does more than pass it on gets an error
                __lt = function()
                    error("attempt to compare a secret number value")
                end,
            })
            local known = t.env.issecretvalue
            t.env.issecretvalue = function(value)
                return rawequal(value, secret) or known(value)
            end
            local read = 0
            rawset(icon, part, function(...)
                if hidden then
                    read = read + 1
                    return secret, secret, secret, secret, secret
                end
                return real(...)
            end)
            t.dui.fake.world.combat = true
            t.Style.LayoutShell(s)
            t.session:flush()
            assert.is_true(read > 0)
            hidden = false
            assert.equals(8, (select(4, icon:GetPoint(1)))) -- not moved, and not forgotten
            t.dui.fake.world.combat = false
            t.session:fire("PLAYER_REGEN_ENABLED")
            assert.equals(2, (select(4, icon:GetPoint(1))))
            assert.equals(nil, t.ns.bordersError)
        end
    end)

    it("has nameplates laid out again when their style goes on or off with a width of its own", function()
        local count = 0
        local t = B.plateBoot("Lustre:bezel", {
            lustre = { borderColor = "color:azure:50", borderFor = { plate = { width = 0.5 } } },
        })
        t.dui.fake.modules.Nameplates.ns.Manager = {
            Refresh = function()
                count = count + 1
            end,
        }
        t.pick("daylight")
        assert.equals(1, count)
        t.pick("Lustre:bezel")
        assert.equals(2, count)
        t.pick("Lustre:double") -- as wide as before
        assert.equals(2, count)
    end)

    it("gives a border too thin for a band the color itself", function()
        local t = boot("Lustre:bezel")
        local s = shell(t, 20, 20)
        assert.equals(true, t.ns.BorderWidth.Thin(s))
        assert.equals(t.ns.BorderLooks.ALL.rest, (t.Style.RestColors(s)))
        local large = shell(t, 300, 200)
        assert.equals(t.Style.BORDER, (t.Style.RestColors(large)))
    end)
end)

-- DaylightUI's action bars as far as ActionBorders.lua needs them: Apply lays a button out from the look LookFor finds,
-- and a shape gets its two colored pieces.
local function bars(dui, session)
    local parts = {}
    local L = { border = 3, borderStyle = "class", shape = "circle", iconInset = 0 }
    local Skin = { version = 1, look = L, parts = parts }
    dui.fake.addScope("ActionBars", {})
    dui.fake.modules.ActionBars.ns = { Skin = Skin }
    function Skin.GetParts(frame)
        return parts[frame]
    end
    function Skin.LookFor()
        return L
    end
    function Skin.ShapeOf(look)
        return look.shape
    end
    function Skin.PaintShape(st, border)
        st.painted = border or select(2, dui.Style.RestColorsOf(nil, true))
    end
    function Skin.Shape(st, _, _, shape, _, _, look)
        st.shape, st.L = shape, look
        Skin.PaintShape(st)
    end
    function Skin.Apply(button)
        local st = parts[button]
        local look = Skin.LookFor(button)
        st.used = look
        Skin.Shape(st, st.host, st.back, look.shape, nil, nil, look)
    end
    function Skin.new(w)
        local button = session.env.CreateFrame("Button", nil, session.env.UIParent)
        button:SetSize(w, w)
        local host = session.env.CreateFrame("Frame", nil, button)
        host:SetSize(w, w)
        local back = session.env.CreateFrame("Frame", nil, host)
        parts[button] = { host = host, back = back }
        parts[button].shapeOuter = back:CreateTexture(nil, "BORDER")
        parts[button].shapeBand = back:CreateTexture(nil, "BORDER")
        return button, parts[button]
    end
    dui.MEDIA = dui.MEDIA or "Interface\\AddOns\\DaylightUI\\Media\\"
    dui.testSkin = Skin
end

describe("the borders of action buttons", function()
    local function shown(t, st)
        local n = 0
        for _, ring in ipairs(t.ns.ActionBorders.rings[st] or {}) do
            n = n + (ring.tex:IsShown() and 1 or 0)
        end
        return n
    end

    it("are a place only with DaylightUI's action bars, and nothing until a style is picked", function()
        assert.falsy(boot("Lustre:bezel").ns.ActionBorders.Known())
        local t = boot("Lustre:bezel", nil, bars)
        assert.truthy(t.ns.ActionBorders.Known())
        local Skin = t.dui.testSkin
        local button, st = Skin.new(40)
        Skin.Apply(button)
        assert.equals(Skin.look, st.used)
        assert.equals(0, shown(t, st))
    end)

    it("stay DaylightUI's own in width while no style is picked for them, whatever all borders have", function()
        local t = boot("Lustre:bezel", { borderWidth = 1.5 }, bars)
        local s, frame = t.shell({ borderPx = 3 })
        frame:SetSize(24, 24)
        t.dui.testSkin.parts[frame] = { back = s }
        local opts = s.opts
        t.Style.LayoutShell(s)
        assert.equals(opts, s.opts)
        assert.equals(3, px(t, frame))
    end)

    it("give a button a border by its size, in a style, for every shape", function()
        for _, style in ipairs({ "bezel", "neon", "double", "jewel", "glass", "metal" }) do
            local t = boot("daylight", { borderFor = { action = { style = style, color = "color:teal:50" } } }, bars)
            local Skin = t.dui.testSkin
            for _, shape in ipairs({ "circle", "diamond", "hexagon", "octagon", "shield" }) do
                Skin.look.shape = shape
                local small, a = Skin.new(24)
                local large, b = Skin.new(60)
                Skin.Apply(small)
                Skin.Apply(large)
                assert.equals(3, a.used.border)
                assert.equals(5, b.used.border)
                assert.equals("daylight", b.used.borderStyle)
                assert.equals(0, b.used.iconInset) -- the rest of the look is the player's
                assert.truthy(shown(t, b) > 0, style .. " " .. shape)
                local file = t.ns.ActionBorders.rings[b][1].tex:GetTexture()
                assert.truthy(file:find("shape-" .. shape, 1, true), file)
            end
            assert.equals(nil, t.ns.bordersError)
        end
    end)

    it("step back while the border says something", function()
        local t = boot("daylight", { borderFor = { action = { style = "bezel" } } }, bars)
        local Skin = t.dui.testSkin
        local button, st = Skin.new(40)
        Skin.Apply(button)
        local ring = t.ns.ActionBorders.rings[st][1].tex
        local rest = ring.swept[9]
        Skin.PaintShape(st, { 1, 1, 0 })
        assert.truthy(ring.swept[9] < rest)
        assert.same({ 1, 1, 0 }, st.painted)
        Skin.PaintShape(st)
        assert.equals(rest, ring.swept[9])
    end)

    it("are DaylightUI's own again when the style goes", function()
        local t = boot("daylight", { borderFor = { action = { style = "bezel" } } }, bars)
        local Skin = t.dui.testSkin
        local button, st = Skin.new(40)
        Skin.Apply(button)
        assert.truthy(shown(t, st) > 0)
        t.ns.Set("borderFor.action.style", "same")
        assert.equals(0, shown(t, st))
        Skin.Apply(button)
        assert.equals(Skin.look, st.used)
        assert.equals(nil, t.ns.bordersError)
    end)

    it("leave the button itself alone: no attribute, script or point of it changes", function()
        local t = boot("daylight", { borderFor = { action = { style = "bezel" } } }, bars)
        local Skin = t.dui.testSkin
        local button = Skin.new(40)
        for _, name in ipairs({ "SetAttribute", "SetScript", "HookScript", "SetPoint", "SetSize", "CreateTexture" }) do
            rawset(button, name, function()
                error("touched by " .. name)
            end)
        end
        Skin.Apply(button)
        assert.equals(nil, t.ns.bordersError)
    end)
end)

describe("the border of Day and Night", function()
    it("is that of frames, in a window too, until it has one of its own", function()
        local t = boot("daylight", { borderFor = { frame = { style = "bezel" }, window = { style = "neon" } } })
        local window = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        window.window = true
        local s, frame = t.shell(nil, window)
        frame:SetSize(100, 50)
        frame.lustreDayArc = true
        t.Style.LayoutShell(s)
        assert.equals("Lustre:bezel", s.style)
        assert.equals(t.ns.BorderLooks.of.frame, t.ns.BorderLooks.At("dayarc"))
        t.ns.Set("borderFor.dayarc.style", "double")
        t.Style.LayoutShell(s)
        assert.equals("Lustre:double", s.style)
        t.ns.Set("borderFor.dayarc.style", "daylight")
        t.Style.LayoutShell(s)
        assert.equals("daylight", s.style or "daylight")
        assert.equals(nil, t.ns.bordersError)
    end)
end)
