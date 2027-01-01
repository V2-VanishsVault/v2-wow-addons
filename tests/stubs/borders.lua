-- What the specs of Lustre's borders share: Lustre loaded with a border style picked, and stand-ins for a shell, a
-- nameplate and a unit frame with the fields DaylightUI gives them. How the pieces look is only to be seen in game.
-- Use: local B = dofile("tests/stubs/borders.lua")(Harness, assert)
local Daylight = dofile("tests/stubs/daylightui.lua")

return function(Harness, assert)
    local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$" } }

    local RED, DIM = { 1, 0, 0 }, { 0.45, 0, 0 }
    local SWEEP = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }

    local glow -- below

    local function boot(style, opts)
        opts = opts or {}
        opts.general = opts.general or {}
        opts.general.shellStyle = style or "daylight"
        opts.saved = { Lustre = opts.lustre or { borderColor = "color:azure:50" } }
        local session = Harness.new(CORE)
        local dui = Daylight.install(session, opts)
        local frames, create = {}, session.env.CreateFrame -- the game's list of all frames
        session.env.CreateFrame = function(...)
            frames[#frames + 1] = create(...)
            return frames[#frames]
        end
        function session.env.EnumerateFrames(after)
            for i, frame in ipairs(after and frames or {}) do
                if frame == after then
                    return frames[i + 1]
                end
            end
            return not after and frames[1] or nil
        end
        dui.fake.addRow("general", {
            path = "shellStyle",
            type = "dropdown",
            choices = {
                "daylight",
                "Lustre:bezel",
                "Lustre:neon",
                "Lustre:double",
                "Lustre:jewel",
                "Lustre:glass",
                "Lustre:metal",
                "Other:x",
            },
        })
        if opts.before then
            opts.before(dui, session)
        end
        local ns = session:load("Lustre")
        dui.fake.login()
        local t = { session = session, ns = ns, dui = dui, env = session.env, Style = dui.Style }
        -- Picks a style as the player would, in either place. Then the next frame comes, in which Neon's light follows.
        function t.pick(key)
            dui.fake.playerSets("general", "shellStyle", key)
            session:flush()
        end
        -- A shell with a band, and DaylightUI's layout of the picked style on it.
        -- parent: what its frame lies on.
        function t.shell(opt, parent)
            local frame = t.env.CreateFrame("Frame", nil, parent or t.env.UIParent)
            local s = t.env.CreateFrame("Frame", nil, frame)
            frame.shell = s
            s.opts, s.band, s.bandCap, s.bandSlant = opt or {}, {}, {}, {}
            for _, key in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT", "TOPLEFT" }) do
                s.band[key] = s:CreateTexture(nil, "BORDER")
            end
            s.bandSlant.left = s:CreateTexture(nil, "BORDER")
            s.layer = t.env.CreateFrame("Frame", nil, s)
            return s, frame
        end
        function t.layout(s, more)
            local look = { borderPx = 8, cornerPx = 6, heavy = true, border = { 0, 0, 0, 1 }, w = 100, h = 40 }
            look.frame = s:GetParent()
            for key, value in pairs(more or {}) do
                look[key] = value
            end
            dui.fake.shellStyles[dui.fake.general.shellStyle].layout(s.layer, look)
            return s.layer.lustreRing
        end
        return t
    end

    -- A shell on one of the client's aura buttons, as DaylightUI's Cooldown Manager makes them, laid out by its
    -- Style.LayoutShell alone. session:setCombat(true) locks it.
    local function auraShell(t)
        local s = t.shell(nil, t.env.CreateFrame("AuraButton", nil, t.env.UIParent))
        s.styleHid, s.shadow = {}, {}
        function t.Style.LayoutShell(shell)
            shell.laidOut = (shell.laidOut or 0) + 1
            for _, tex in ipairs(shell.styleHid or {}) do
                tex:Show()
            end
            shell.styleHid = {}
            t.Style.PaintShellColors(shell)
            if t.Style.PickedShellStyle() then
                t.layout(shell)
            end
        end
        t.Style.LayoutShell(s)
        return s
    end

    local function band(t, look, heavy)
        return (select(2, t.Style.RestColorsOf(look, heavy)))
    end

    -- Errors inside our code on one frame after the other, as a changed DaylightUI would give, until our borders give
    -- up. The first is on s.
    local function fail(t, s)
        t.dui.Pixel.Px = function()
            error("changed")
        end
        t.layout(s or (t.shell()))
        assert.equals(nil, t.ns.bordersError) -- one frame is not the end of all
        for _ = 1, 4 do
            -- DaylightUI's own pieces are not what a spec counts.
            local watched = t.env.CreateFrame
            t.env.CreateFrame = t.unwatched or watched
            local other = t.shell()
            other.styleHid, other.shadow = {}, {}
            t.env.CreateFrame = watched
            t.layout(other)
        end
        assert.truthy(string.find(t.ns.bordersError, "changed", 1, true))
    end

    -- Every texture made on a frame from now on, and on the frames made after it.
    local function record(t, ...)
        local made = { frames = {} }
        local function watch(frame)
            local create = frame.CreateTexture
            frame.CreateTexture = function(...)
                made[#made + 1] = create(...)
                return made[#made]
            end
            return frame
        end
        local create = t.env.CreateFrame
        t.env.CreateFrame = function(...)
            made.frames[#made.frames + 1] = watch(create(...))
            return made.frames[#made.frames]
        end
        for _, frame in ipairs({ ... }) do
            watch(frame)
        end
        -- Frames made from now on are not watched.
        function made.stop()
            t.env.CreateFrame = create
        end
        t.unwatched = t.unwatched or create
        -- How many of them show; name: only those with this texture of ours.
        function made.shown(name)
            local n = 0
            for _, texture in ipairs(made) do
                local match = not name or texture:GetTexture() == t.ns.Texture(name)
                n = n + (match and texture:IsShown() and texture:GetAlpha() ~= 0 and 1 or 0)
            end
            return n
        end
        return made
    end

    -- A nameplate with the fields DaylightUI's nameplates have, and the module that draws it.
    local function plateBoot(style, opts)
        local Body = { Layout = function() end, Paint = function() end }
        opts = opts or {}
        local also = opts.before or function() end
        opts.before = function(dui)
            also(dui)
            dui.fake.addScope("Nameplates", {})
            dui.fake.modules.Nameplates.ns = { Body = Body }
        end
        local t = boot(style, opts)
        local flat = { angled = false, top = 0, bottom = 0 }
        local plate = { opts = {}, bandCap = {}, layers = { band = {} } }
        plate.holder = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        plate.over = t.env.CreateFrame("Frame", nil, plate.holder)
        plate.geo = { heavy = true, T = 8, R = 6, one = 1, W = 200, H = 30, l = flat, r = flat }
        for _, key in ipairs({ "mid", "left", "right" }) do
            plate.layers.band[key] = plate.holder:CreateTexture(nil, "BORDER")
        end
        return t, plate, Body
    end

    -- A unit frame whose portrait DaylightUI sets into the frame, on its own, or not at all.
    local function socketBoot(style, opts)
        local Socket = {}
        function Socket.Join(frame)
            if not frame.socketOn then
                return nil
            end
            return frame.portraitFree and frame.portrait.own or frame.shell.join
        end
        function Socket.Layout(frame, geo)
            frame.socketOn = geo ~= nil
            frame.portraitFree = geo and geo.free or nil
            frame.shell.join.band:SetShown(geo ~= nil and not geo.free)
            frame.portrait.own.band:SetShown(geo ~= nil and geo.free == true)
        end
        opts = opts or {}
        local also = opts.before or function() end
        opts.before = function(dui)
            also(dui)
            dui.fake.addScope("UnitFrames", {})
            dui.fake.modules.UnitFrames.ns = { Socket = Socket }
        end
        local t = boot(style, opts)
        local s, frame = t.shell()
        frame.socket = t.env.CreateFrame("Frame", nil, frame)
        frame.portrait = t.env.CreateFrame("Frame", nil, frame)
        s.join = { side = "right", band = s:CreateTexture(nil, "BORDER") }
        frame.portrait.own = { side = "right", band = frame.portrait:CreateTexture(nil, "BACKGROUND") }
        return t, s, frame, Socket
    end

    -- How DaylightUI finds the glow of a shell: by its own part when it has one (opts.glowFrom), and all that follow
    -- General end in OfLook with General's settings. For opts.before.
    function glow(dui)
        local fake, Glow = dui.fake, {}
        dui.DB = {
            General = function()
                return fake.general
            end,
        }
        dui.ShellGlow = Glow
        function Glow.OfLook(look)
            if look.glow ~= "soft" and look.glow ~= "neon" then
                return nil
            end
            return { style = look.glow, px = look.glowPx, color = look.glowColor, custom = look.glowCustom }
        end
        function Glow.OfPart(part)
            if part and part.glowPart == "off" then
                return nil
            end
            return Glow.OfLook(dui.DB.General())
        end
        function Glow.Of(s)
            if s.opts.glowOff then
                return nil
            end
            if s.opts.glowFrom then
                return Glow.OfPart(s.opts.glowFrom)
            end
            return Glow.OfLook(dui.DB.General())
        end
        -- The shells on aura buttons, which no repaint reaches: DaylightUI notes what their glow is, on the shell.
        function dui.Style.Untrack(s)
            s.untracked, s.glowSeen = true, { Glow.Of(s) ~= nil }
        end
        function Glow.Lit() end
        function Glow.OfJoin(_, s)
            return Glow.Of(s)
        end
        function Glow.Colors() end
        function Glow.PaintRing() end
    end

    -- DaylightUI's own layout of a shell: it paints first, then asks once for the picked style, which a shell's own
    -- (opts.shellStyle) goes before. s.layer shows while there is one. For opts.before; needs shells from t.shell.
    local function layouts(dui)
        local Style, fake = dui.Style, dui.fake
        function Style.LayoutShell(s)
            Style.PaintShellColors(s)
            local key, st = Style.PickedShellStyle()
            if s.opts.shellStyle then
                key = s.opts.shellStyle
                st = fake.shellStyles[key]
            end
            s.layer:SetShown(st ~= nil)
            s.style = key
            if st then
                local look = { borderPx = 8, cornerPx = 6, heavy = true, border = { 0, 0, 0, 1 }, w = 200, h = 80 }
                look.frame = s:GetParent()
                look.borderPx = Style.BorderPx(look.frame)
                look.heavy = look.borderPx >= 3
                st.layout(s.layer, look)
            end
        end
        function Style.PaintShellColors(s)
            local c = select(2, Style.RestColors(s))
            for _, list in ipairs({ s.band, s.bandCap, s.bandSlant }) do
                for _, tex in pairs(list) do
                    tex:SetVertexColor(c[1], c[2], c[3], 1)
                end
            end
        end
    end

    -- DaylightUI's own painting, as far as five colors need it: an edge split into four pieces, a portrait's ring in one
    -- color, and a nameplate's halo. For opts.before.
    local function painter(dui)
        local Style, split = dui.Style, {}
        function Style.EdgePieces(texture)
            return split[texture]
        end
        function Style.JoinEdge(texture)
            for _, piece in ipairs(split[texture] or {}) do
                piece:Hide()
            end
            return split[texture] ~= nil
        end
        function Style.PaintEdge(texture, stops, a)
            local pieces = split[texture] or {}
            split[texture] = pieces
            for i = 1, 4 do
                pieces[i] = pieces[i] or texture:GetParent():CreateTexture(nil, "BORDER")
                pieces[i]:SetShown(texture:IsShown())
            end
            pieces.stops = stops
            texture:SetVertexColor(1, 1, 1, a * 0)
            return pieces
        end
        function Style.ShowEdge(texture, shown)
            texture:SetShown(shown)
            for _, piece in ipairs(split[texture] or {}) do
                piece:SetShown(shown)
            end
        end
        function Style.StopsBetween() end
        function Style.PaintJoin(j, s)
            local c = j.color or select(2, Style.RestColors(s))
            j.band:SetVertexColor(c[1], c[2], c[3], 1)
        end
        function Style.JoinBandFromBoolean(j, _, flag, c)
            local env = dui.fake.env
            j.color, j.flag = nil, flag
            j.boolColors = { a = 1, on = env.CreateColor(c[1], c[2], c[3], 1), off = env.CreateColor(0, 0, 0, 1) }
            j.band:SetVertexColorFromBoolean(flag, j.boolColors.on, j.boolColors.off)
        end
        glow(dui)
        dui.ShellGlow = {
            Of = dui.ShellGlow.Of,
            OfLook = dui.ShellGlow.OfLook,
            OfPart = dui.ShellGlow.OfPart,
            Lit = function() end,
            OfJoin = function() end,
            Colors = function() end,
            PaintRing = function(set, _, _, a, _, stops)
                for _, key in ipairs({ "TOP", "BOTTOM" }) do
                    Style.JoinEdge(set[key])
                    if stops then
                        Style.PaintEdge(set[key], stops, a)
                    end
                end
            end,
        }
    end

    return {
        painter = painter,
        glow = glow,
        layouts = layouts,
        RED = RED,
        DIM = DIM,
        SWEEP = SWEEP,
        boot = boot,
        auraShell = auraShell,
        band = band,
        fail = fail,
        record = record,
        plateBoot = plateBoot,
        socketBoot = socketBoot,
    }
end
