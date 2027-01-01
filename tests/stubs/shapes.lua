-- DaylightUI's Unit Frames as far as Lustre's shapes meet them: frames whose ends are cut by masks that several pieces
-- share, a shadow in eight pieces, a cast bar, and a layout of all of them after each change of a setting. Written from
-- what its code does, in our own words; how any of it looks is only to be seen in the game.
-- Use: local boot = dofile("tests/stubs/shapes.lua")(Harness)
--   local t = boot(saved, opts): saved = the player's shapes settings. opts: no = the name of an internal that is
--     missing, prepare(t) = runs before Lustre loads, db = changes to DaylightUI's settings, { ["player.lean"] = 0.4 }
--   t.frames[place], t.bar = the player's cast bar, t.set(key, value) saves one of our settings and lets a frame pass,
--   t.held() = what we hold, t.errors, t.laid = how often everything was laid out
local Daylight = dofile("tests/stubs/daylightui.lua")

local SPECS = {
    player = { unit = "player", slant = "right" },
    target = { unit = "target", slant = "left" },
    focus = { unit = "focus", slant = "right" },
    targettarget = { unit = "targettarget", slant = "left" },
    pet = { unit = "pet", slant = "right" },
    party = { group = "party", slant = "right" },
    raid = { group = "raid", slant = "right" },
}
local RING = { "TOP", "BOTTOM", "LEFT", "RIGHT", "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local ENDS = { "left", "right" }

return function(Harness)
    return function(saved, opts)
        opts = opts or {}
        local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
        local dui = Daylight.install(session, { saved = { Lustre = { shapes = saved } } })
        local env, Style = session.env, dui.Style
        local t = { session = session, env = env, dui = dui, Style = Style, errors = {}, laid = 0, frames = {} }
        env.geterrorhandler = function()
            return function(message)
                t.errors[#t.errors + 1] = message
            end
        end
        dui.fake.holdsWrite = true

        local slants = {}
        function Style.GetSlant(frame)
            return slants[frame]
        end
        function Style.LayoutSlant(frame)
            local sl = slants[frame]
            for _, clip in ipairs(sl.clips) do
                -- A texture clipped by Style.Clip wears its masks, an end that no longer cuts it first taken off.
                local had = clip.masked or {}
                for _, side in ipairs(clip.tex and ENDS or {}) do
                    if had[side] and not ((sl.side == side or sl.side == "both") and (clip.only or side) == side) then
                        clip.tex:RemoveMaskTexture(had[side])
                        had[side] = nil
                    end
                end
                clip.masked, clip.stopped = {}, {}
                for _, side in ipairs(ENDS) do
                    if (sl.side == side or sl.side == "both") and (clip.only or side) == side then
                        local function shared(kind, line)
                            local name = kind .. line .. side
                            sl.masks[name] = sl.masks[name] or frame:CreateMaskTexture()
                            local mask = sl.masks[name]
                            mask:SetTexture("dui-" .. kind, "CLAMP", "CLAMP")
                            mask:ClearAllPoints()
                            return mask
                        end
                        clip.masked[side] = shared("keep", clip.inset)
                        if clip.tex and not had[side] then
                            clip.tex:AddMaskTexture(clip.masked[side])
                        end
                        local until_ = clip.until_
                        until_ = type(until_) == "function" and until_() or until_
                        clip.stopped[side] = until_ and shared("stop", until_) or nil
                    end
                end
            end
        end
        function Style.LayoutShell(shell)
            local frame = shell:GetParent()
            local sl = slants[frame]
            if not sl then
                return
            end
            shell.lit:ClearAllPoints()
            shell.lit:SetPoint("TOPLEFT", shell, "TOPLEFT", 3, -1)
            shell.lit:SetPoint("TOPRIGHT", shell, "TOPRIGHT", -3, -1)
            Style.PlaceSoftRing(shell, shell.shadow, 8, { T = 4, R = 0, H = frame:GetHeight() }, {})
            Style.LayoutSlant(frame)
        end
        function Style.PlaceSoftRing(_, set)
            for _, key in ipairs(RING) do
                set[key]:SetTexture("dui-shadow")
                set[key]:ClearAllPoints()
                set[key]:Show()
            end
        end
        function Style.Slant(frame, side, cut, ref)
            local sl = slants[frame] or { clips = frame.clips, masks = {} }
            slants[frame] = sl
            sl.side, sl.cut, sl.ref = cut > 0 and side or nil, cut, ref
            Style.LayoutShell(frame.shell)
        end
        function Style.AngleFill(bar, side, cut)
            bar.edge = side and { side, cut } or nil
        end
        function Style.Clip(frame, texture, inset, _, only)
            texture.clip = { inset, only }
            for _, clip in ipairs(slants[frame].clips) do
                if clip.tex == texture then
                    clip.inset, clip.only = inset, only
                    return
                end
            end
            table.insert(slants[frame].clips, { tex = texture, inset = inset, only = only })
        end

        local function newFrame(spec, parent)
            local f = env.CreateFrame("Button", nil, parent or env.UIParent)
            f:SetSize(180, 50)
            f.spec = spec
            f.health = env.CreateFrame("StatusBar", nil, f)
            f.shell = env.CreateFrame("Frame", nil, f)
            f.shell.lit, f.shell.litShown, f.shell.shadow = f.shell:CreateTexture(), true, {}
            for _, key in ipairs(RING) do
                f.shell.shadow[key] = f.shell:CreateTexture()
            end
            f.clips = {
                { inset = "outer" },
                { inset = "inner" },
                { inset = "inner" }, -- shares the mask of the one before
                {
                    inset = "outer",
                    until_ = function()
                        return "band"
                    end,
                },
            }
            return f
        end
        t.newFrame = newFrame
        for place, spec in pairs(SPECS) do
            t.frames[place] = newFrame(spec)
        end
        t.bar = newFrame(nil)
        t.bar:SetHeight(20)
        t.bar.kind, t.bar.bar = "player", t.bar.health

        local function sideOf(left, right)
            return left and right and "both" or left and "left" or right and "right" or nil
        end
        local UF, CB = {}, {}
        function UF.FrameKey(spec)
            return spec.group or spec.unit
        end
        function UF.Layout(f, cfg)
            local inner, outer = cfg.slant ~= false, cfg.slantOuter == true and not f.portraitOn
            local right = f.spec.slant == "right"
            f.ends = sideOf(right and outer or not right and inner, right and inner or not right and outer)
            f.cut = (cfg.ownAngle and cfg.lean or 0.21) * f:GetHeight()
            Style.Slant(f, f.ends, f.cut)
            Style.AngleFill(f.health, f.spec.slant, f.cut)
        end
        function UF.ClipOverheal(_, texture)
            texture.clip = "dui"
        end
        function CB.EdgeInset()
            return 7, 7
        end
        function CB.Middle(h, cfg, _, tall)
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", t.frames.player, "TOPRIGHT", 2, cfg.y or 0)
            h:SetPoint("TOPRIGHT", t.frames.target, "TOPLEFT", -2, cfg.y or 0)
            h.fanRate = 0.21
            Style.Slant(h, "both", 0.21 * tall)
            return 0.21 * tall
        end
        function CB.Layout(h, cfg)
            t.barCfg = cfg
            h.middle = cfg.at == "middle" or nil
            if h.middle then
                t.barCut = CB.Middle(h, cfg, 4, h:GetHeight())
            elseif not h.into then
                local lean = cfg.ownAngle and cfg.lean or 0.21
                t.barInsets = { CB.EdgeInset(t.frames.player, 50) }
                Style.Slant(h, sideOf(cfg.slantLeft, cfg.slant), lean * h:GetHeight())
            end
        end

        local db = { look = { slant = 0.21 } }
        for place in pairs(SPECS) do
            db[place] = {
                enabled = true,
                slant = true,
                slantOuter = false,
                slantUnder = false,
                slantUnderOuter = false,
                ownAngle = false,
                lean = 0.21,
                tab = place ~= "targettarget" and { slant = "frame" } or nil,
            }
        end
        for _, kind in ipairs({ "player", "target", "focus" }) do
            db[kind .. "Castbar"] = {
                at = kind == "player" and "below" or "power",
                slant = true,
                slantLeft = false,
                slantUnder = false,
                slantUnderLeft = false,
                ownAngle = false,
                lean = 0.21,
                y = 0,
            }
        end
        for path, value in pairs(opts.db or {}) do
            local first, second = string.match(path, "^([^.]+)%.(.+)$")
            db[first][second] = value
        end
        dui.fake.addScope("UnitFrames", db)
        local module = dui.fake.modules.UnitFrames
        t.db = db
        local own = { UF = UF, CastBar = CB, frames = t.frames, playerCastbar = t.bar }
        function own.Refresh(_, _, later)
            if later then
                return
            end
            dui.AfterCombat(function()
                t.laid = t.laid + 1
                for place, f in pairs(t.frames) do
                    UF.Layout(f, db[place])
                end
                CB.Layout(t.bar, db.playerCastbar)
            end, "refresh")
        end
        function module.OnSettingChanged()
            own.Refresh(module)
        end
        module.ns, t.UF, t.CB, t.own = own, UF, CB, own
        if opts.no then
            Style[opts.no], UF[opts.no], CB[opts.no] = nil, nil, nil
        end
        if opts.prepare then
            opts.prepare(t)
        end
        own.Refresh(module)

        t.ns = session:load("Lustre")
        dui.fake.login()
        session:flush()

        function t.set(key, value)
            t.ns.Set("shapes." .. key, value)
            session:flush()
        end
        -- What is held now: { [path] = value }.
        function t.held()
            local out = {}
            for _, handle in ipairs(dui.fake.held) do
                for path, value in pairs(handle.scope == "UnitFrames" and handle.values or {}) do
                    out[path] = value
                end
            end
            return out
        end
        function t.hooks()
            local n = 0
            for _, one in ipairs(dui.fake.hooks) do
                local ours = one.tbl == Style or one.tbl == UF or one.tbl == CB
                n = n + (ours and not one.dead and 1 or 0)
            end
            return n
        end
        -- The file of the mask a clip has at a side, without its folder.
        function t.picture(frame, i, side, kind)
            local mask = frame.clips[i][kind or "masked"][side]
            return mask and string.match(mask:GetTexture(), "([^\\]+)$")
        end
        return t
    end
end
