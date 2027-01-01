-- The Cast Bar page (CastBar/, ADR-0160): that nothing of ours is there while it is off, the bar at the bottom of the
-- frames in every shape and size of them, that Top gives DaylightUI's place back, what the bar says from its parts,
-- secret names, who interrupted, the icon, the number and the page. How it looks is judged in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")

local BOLT, HEAL, FORM = 116, 2050, 768

-- saved = the player's castBar settings. opts: at, enabled, target, flash, spell, y = DaylightUI's settings; no = the
-- name of an internal that is missing; off = Unit Frames is off; real = DaylightUI's own previews are there, for the
-- example of the page. school = the player's castSchool settings, class = the player's class.
local function boot(saved, opts)
    opts = opts or {}
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, laid = 0 }
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    local newFrame = env.CreateFrame
    env.CreateFrame = function(...) -- a frame knows the textures made on it
        local frame = newFrame(...)
        local make = frame.CreateTexture
        frame.madeTextures = {}
        function frame.CreateTexture(...)
            table.insert(frame.madeTextures, (make(...)))
            return frame.madeTextures[#frame.madeTextures]
        end
        return frame
    end
    env.CHANNELING, env.INTERRUPTED = "Channeling", "Interrupted"
    env.SPELL_INTERRUPTED_BY = "Interrupted by %s"
    if opts.class then
        env.UnitClass = function()
            return "x", opts.class, 1
        end
    end
    env.C_Spell = {
        GetSpellName = function(spell)
            return ({
                [BOLT] = "Frostbolt",
                [HEAL] = "Heal",
                [FORM] = "Cat Form",
                [133] = "Fireball",
                [348] = "Immolate",
                [5143] = "Arcane Missiles",
                [5176] = "Wrath",
                [403] = "Lightning Bolt",
            })[spell]
        end,
        GetSpellTexture = function(spell)
            return "icon" .. spell
        end,
        GetSpellDescription = function() end,
        RequestLoadSpellData = function() end,
        GetSpellSubtext = function(spell)
            return (it.subtext or { [BOLT] = "Rank 3", [HEAL] = "Rank 12", [FORM] = "Shapeshift" })[spell]
        end,
    }
    env.UnitGUID = function()
        return "me"
    end
    env.UnitNameFromGUID = function(guid)
        return Harness.isSecret(guid) and Harness.secret("Hidden") or "Magician", nil
    end
    env.GetNetStats = function()
        return 0, 0, 20, 48
    end
    local dui = Daylight.install(session, { saved = { Lustre = { castBar = saved, castSchool = opts.school } } })
    it.dui, it.fake = dui, dui.fake
    local db = {
        playerCastbar = {
            enabled = opts.enabled ~= false,
            at = opts.at or "middle",
            y = opts.y or 0,
            width = 285,
            height = 27,
            showIcon = opts.showIcon == true,
            spell = { show = opts.spell ~= false, pos = "left" },
        },
        target = { enabled = opts.target ~= false },
        casts = { flash = opts.flash ~= false, latency = false, channelTicks = false, instant = false },
    }
    it.db = db
    if not opts.off then
        dui.fake.addScope("UnitFrames", db)
        dui.fake.addRow("UnitFrames", { path = "playerCastbar.enabled", type = "toggle" })
        dui.fake.addRow("UnitFrames", {
            path = "playerCastbar.at",
            type = "dropdown",
            choices = { "below", "above", "middle", "free" },
        })
        dui.fake.addRow("UnitFrames", { path = "playerCastbar.spell.show", type = "toggle" })
        dui.fake.addRow("UnitFrames", { path = "playerCastbar.showIcon", type = "toggle" })
        dui.fake.addRow("UnitFrames", { path = "casts.flash", type = "toggle" })
        dui.fake.pages["UnitFrames.castbars"] = true
    end

    -- Unit Frames' own table, with the parts we use. A frame: { left, bottom, wide, tall, cut, flip }.
    local function frame(spec)
        local out = env.CreateFrame("Frame", nil, env.UIParent)
        out:SetSize(spec.wide or 187, spec.tall or 43)
        out:SetScale(spec.scale or 1)
        out.cut, out.flip, out.foot = spec.cut or 9, spec.flip, spec.foot
        out.lineSquare = spec.square
        function out.GetLeft()
            return spec.left
        end
        function out.GetRight()
            return spec.left and spec.left + out:GetWidth()
        end
        function out.GetBottom()
            return spec.bottom
        end
        return out
    end
    it.player = frame(opts.pf or { left = 100, bottom = 200 })
    it.other = frame(opts.tf or { left = 500, bottom = 200 })
    local bar = env.CreateFrame("Frame", nil, env.UIParent)
    it.bar = bar
    bar:SetScale(opts.pf and opts.pf.scale or 1)
    bar.kind, bar.unit, bar.fillT = "player", "player", 1
    bar.bar = env.CreateFrame("StatusBar", nil, bar)
    bar.overlay = env.CreateFrame("Frame", nil, bar)
    bar.icon = bar.overlay:CreateTexture()
    bar.icon:Hide()
    for _, name in ipairs({ "text", "time" }) do
        bar[name] = bar:CreateFontString()
        bar[name]:SetFont("font", 12, "")
        bar[name]:SetTextColor(1, 1, 1)
    end
    function bar.text.SetFormattedText(_, format, ...)
        it.args = { ... }
        local words = {}
        for i = 1, select("#", ...) do
            local part = select(i, ...)
            words[i] = Harness.isSecret(part) and Harness.reveal(part) or part
        end
        bar.text:SetText(string.format(format, unpack(words)))
    end

    local CB = {}
    function CB.EdgeInset(one, depth)
        local tall = one:GetHeight()
        local inset = one.cut / tall * (one.flip and tall - depth or depth)
        return math.max(0, inset), math.max(0, inset)
    end
    function CB.Middle(h, cfg, _, tall)
        local cut = 0.21 * tall
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", it.player, "TOPRIGHT", 6 - cut, cfg.y)
        if db.target.enabled then
            h:SetPoint("TOPRIGHT", it.other, "TOPLEFT", cut - 6, cfg.y)
        else
            h:SetWidth(cfg.width)
        end
        h:SetHeight(tall)
        h.fanRate = 0.21
        return cut
    end
    function CB.Refresh(h)
        h.holding = nil
        h.bar.duration = nil
        if it.name then
            h.text:SetText(it.name)
        end
        dui.fake.paint("castbar", h, { name = h.text }, { unit = h.unit })
    end
    function CB.Layout(h, cfg)
        it.laid = it.laid + 1
        h.middle = cfg.at == "middle" or nil
        h.icon:Hide()
        h.fillLead = 0
        if h.middle then
            CB.Middle(h, cfg, 1, cfg.height)
        elseif cfg.showIcon and cfg.at ~= "below" then
            h:SetHeight(cfg.height)
            h.lead = it.ring or 0
            local lead = h.lead + (it.lean or 0) -- past a portrait's ring and a leaning end
            h.icon:ClearAllPoints()
            h.icon:SetPoint("TOPLEFT", h, "TOPLEFT", 1 + lead, -1)
            h.icon:SetSize(cfg.height - 2, cfg.height - 2)
            h.icon:Show()
            h.fillLead = lead + cfg.height - 2
        end
        h.bar:ClearAllPoints()
        h.bar:SetPoint("TOPLEFT", h, "TOPLEFT", 1 + h.fillLead, -1)
        h.bar:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -1, 1)
        h.timeAt = { point = it.timeAt or it.timeLeft and "LEFT" or "RIGHT", x = 0, y = 0 }
        h.time:ClearAllPoints()
        h.time:SetPoint(h.timeAt.point, h.bar, h.timeAt.point, 0, 0)
        h.text:ClearAllPoints()
        if db.playerCastbar.spell.pos == "center" then
            h.text:SetPoint("LEFT", h.bar, "LEFT", 9 - h.fillLead, 0)
            h.text:SetPoint("RIGHT", h.bar, "RIGHT", -9, 0)
        elseif it.noTime then -- the time is off, or at the same end: the name hangs on the bar alone
            h.text:SetPoint("LEFT", h.bar, "LEFT", 8, 0)
            h.text:SetPoint("RIGHT", h.bar, "RIGHT", -8, 0)
        elseif it.timeLeft then
            h.text:SetPoint("LEFT", h.time, "RIGHT", 4, 0)
            h.text:SetPoint("RIGHT", h.bar, "RIGHT", -8, 0)
        else
            h.text:SetPoint("LEFT", h.bar, "LEFT", 8, 0)
            h.text:SetPoint("RIGHT", h.time, "LEFT", -4, 0)
        end
        CB.Refresh(h)
    end
    if opts.real then
        it.shown, it.samples = {}, {}
        function CB.At(_, cfg)
            return cfg.at
        end
        function CB.Create(kind, _, _, more)
            assert(more.preview == true and more.parent ~= env.UIParent)
            local made = env.CreateFrame("Frame", nil, more.parent)
            made.kind, made.unit, made.preview, made.fillT = kind, kind, true, 1
            made.bar = env.CreateFrame("StatusBar", nil, made)
            made.icon = made:CreateTexture()
            made.text, made.time = made:CreateFontString(), made:CreateFontString()
            made.text:SetFont("font", 12, "")
            made.time:SetFont("font", 12, "")
            made.time:SetTextColor(1, 1, 1)
            return made
        end
        local layout = CB.Layout
        function CB.Layout(h, cfg)
            if h.preview then
                h:SetScale(1)
                h:SetSize(cfg.width, cfg.height)
                h.cfg = cfg
            end
            layout(h, cfg)
        end
        function CB.ShowSample(h, cast)
            cast = db.casts.channelTicks and cast.channel or cast
            h.test, h.sampleCast = true, cast
            h.bar:SetValue(cast.value)
            h.text:SetText(cast.text)
            h:Show()
            it.shown[#it.shown + 1] = h
        end
        function CB.SetTime(h, words)
            h.time:SetText(words)
        end
        function CB.WriteTime(h, d)
            h.time:SetText(string.format("%.1f", d:GetRemainingDuration()))
        end
        function CB.Interrupted(h)
            h.holding = true
            h.bar:SetValue(1)
            h.text:SetText("Interrupted")
        end
        it.PageSample = {
            New = function(id, parent)
                local sample = { frame = env.CreateFrame("Frame", nil, parent), auras = {} }
                local f = env.CreateFrame("Button", nil, sample.frame)
                f.cut, f.slope, f.foot, f.ringReach, f.sampleAuras = 9, 0.21, 0, 20, sample.auras
                f.portrait = env.CreateFrame("Frame", nil, f)
                f.portrait:SetSize(50, 50)
                sample.f = f
                function sample.castDraw()
                    sample.near = sample.near or CB.Create(id, nil, nil, { parent = f, preview = true })
                    CB.Layout(
                        sample.near,
                        { at = db.playerCastbar.at, width = 187, height = 27, showIcon = db.playerCastbar.showIcon }
                    )
                    sample.castShown = sample.near
                end
                function sample.Refresh()
                    if it.breaks then
                        error("another DaylightUI")
                    end
                    assert(sample.auras == nil)
                    f:SetScale(1)
                    f:SetSize(id == "player" and db.wide or 187, 43)
                    sample.castShown = nil
                    if sample.castDraw and db.playerCastbar.at ~= "middle" and db.playerCastbar.at ~= "free" then
                        sample.castDraw()
                    end
                end
                it.samples[id] = sample
                return sample
            end,
        }
    end
    if opts.no then
        CB[opts.no] = nil
    end
    it.CB = CB
    local function refresh(module)
        if world.combat then
            it.late = module
        else
            CB.Layout(bar, module.db.playerCastbar)
        end
    end
    local module = dui:GetModule("UnitFrames")
    if module then
        module.db = db
        module.ns = {
            CastBar = CB,
            PageSample = it.PageSample,
            frames = { player = it.player, target = it.other },
            playerCastbar = bar,
            Refresh = refresh,
        }
    end
    if not opts.no and not opts.off then
        CB.Layout(bar, db.playerCastbar)
    end
    it.laid = 0
    it.ns = session:load("Lustre")
    dui.fake.login()
    session:flush()

    function it.set(key, value)
        it.ns.Set("castBar." .. key, value)
        session:flush()
    end
    function it.endFight()
        session:setCombat(false)
        if it.late then
            local late = it.late
            it.late = nil
            refresh(late)
        end
    end
    -- What DaylightUI does when a cast starts: it writes the name and paints. first = it hears the event before us.
    function it.cast(spell, target, guid, first)
        guid = guid or "cast-" .. spell
        session:fire("UNIT_SPELLCAST_SENT", "player", target, guid, spell)
        local name = env.C_Spell.GetSpellName(spell)
        world.casting = { name, name, 1, 0, 2000, false, guid, false, spell }
        it.name, bar.spellID, bar.duration = name, spell, {}
        local function theirs()
            CB.Refresh(bar)
        end
        if first then
            theirs()
        end
        session:fire("UNIT_SPELLCAST_START", "player", guid, spell)
        if not first then
            theirs()
        end
        return bar.text:GetText()
    end
    function it.interrupt(by, first)
        world.casting = nil
        local function theirs()
            bar.holding, bar.duration = true, nil
            bar.text:SetText("Interrupted")
            dui.fake.paint("castbar", bar, { name = bar.text }, { unit = "player", interrupted = true })
        end
        if first then
            theirs()
        end
        session:fire("UNIT_SPELLCAST_INTERRUPTED", "player", "cast-116", BOLT, by)
        if not first then
            theirs()
        end
        return bar.text:GetText()
    end
    function it.points()
        local out = {}
        for i = 1, bar:GetNumPoints() do
            local point, to, toPoint, x, y = bar:GetPoint(i)
            local name = to == it.player and "player" or to == it.other and "target" or "?"
            out[i] = string.format("%s %s %s %.2f %.2f", point, name, toPoint, x, y)
        end
        return out
    end
    function it.live(list)
        local count = 0
        for _, one in ipairs(list) do
            count = count + (one.dead and 0 or 1)
        end
        return count
    end
    function it.ours()
        local count = 0
        for _, hook in ipairs(dui.fake.hooks) do
            count = count + (hook.tbl == CB and not hook.dead and 1 or 0)
        end
        for _, painter in ipairs(dui.fake.painters) do
            count = count + (painter.kind == "castbar" and not painter.dead and 1 or 0)
        end
        return count
    end
    return it
end

-- Whether a frame hears one of the player's cast events.
local function hears(at, event)
    return next(at.world.events[event] or {}) ~= nil
end

local function near(want, got, room)
    assert(math.abs(want - got) <= (room or 0.01), string.format("expected %s, got %s", want, got))
end

local TOP = { "TOPLEFT player TOPRIGHT 0.33 0.00", "TOPRIGHT target TOPLEFT -0.33 0.00" }

describe("The cast bar, off", function()
    it("has no hook, no painter, no event and no layout of ours", function()
        local at = boot()
        assert.equals(0, at.ours())
        assert.equals(0, at.laid)
        assert.equals(false, hears(at, "UNIT_SPELLCAST_SENT"))
        assert.equals(false, hears(at, "SPELL_TEXT_UPDATE"))
        assert.equals("Frostbolt", at.cast(BOLT, "Wolf"))
        assert.same({}, at.seen)
    end)

    it("lets go of all of it again when each is switched off", function()
        local at = boot({ align = "bottom", rank = "full", target = true, kicker = true, icon = true, latency = true })
        assert.equals(3, at.ours())
        for key, value in pairs(at.ns.Default("castBar")) do
            at.set(key, value)
        end
        assert.equals(0, at.ours())
        for _, event in ipairs({ "SENT", "START", "CHANNEL_START", "SUCCEEDED", "INTERRUPTED", "CHANNEL_STOP" }) do
            assert.equals(false, hears(at, "UNIT_SPELLCAST_" .. event))
        end
        assert.same(TOP, at.points())
        assert.equals(false, at.bar.icon:IsShown())
        assert.same({}, at.seen)
    end)

    it("does nothing without Unit Frames, or without what we need of it", function()
        for _, opts in ipairs({ { off = true }, { no = "EdgeInset" }, { no = "Middle" } }) do
            local at = boot({ align = "bottom", icon = true }, opts)
            assert.equals(false, at.ns.CastBar.Works())
            assert.equals(0, at.ours())
            assert.same({}, at.seen)
        end
    end)
end)

describe("The cast bar at the bottom", function()
    it("stands on the lower edge of both frames, 6 from their ends", function()
        local at = boot({ align = "bottom" })
        -- The frame's end is 9 in at the bottom and 3.35 in at the bar's top, where the bar's own is 5.67 in.
        assert.same(
            { "BOTTOMLEFT player BOTTOMRIGHT -3.00 0.00", "BOTTOMRIGHT target BOTTOMLEFT 3.00 0.00" },
            at.points()
        )
        assert.same({}, at.seen)
    end)

    it("gives back exactly DaylightUI's place at Top", function()
        local at = boot()
        local before = at.points()
        assert.same(TOP, before)
        at.set("align", "bottom")
        assert.truthy(at.points()[1] ~= before[1])
        at.set("align", "top")
        assert.same(before, at.points())
        assert.equals(0, at.ours())
    end)

    it("keeps 6 with straight and with flipped ends", function()
        local straight = boot({ align = "bottom" }, {
            pf = { left = 100, bottom = 200, cut = 0 },
            tf = { left = 500, bottom = 200, cut = 0 },
        })
        assert.equals("BOTTOMLEFT player BOTTOMRIGHT 6.00 0.00", straight.points()[1])
        -- Flipped, the frame's lower corner is out: the bar's is beside it.
        local flipped = boot({ align = "bottom" }, {
            pf = { left = 100, bottom = 200, flip = true },
            tf = { left = 500, bottom = 200 },
        })
        assert.same({
            "BOTTOMLEFT player BOTTOMRIGHT 6.00 0.00",
            "BOTTOMRIGHT target BOTTOMLEFT 3.00 0.00",
        }, flipped.points())
    end)

    it("keeps DaylightUI's slider, and counts the power line under a frame", function()
        local at = boot({ align = "bottom" }, {
            y = 5,
            pf = { left = 100, bottom = 200, foot = 4, cut = 0 },
            tf = { left = 500, bottom = 200, foot = 4, cut = 0 },
        })
        assert.same(
            { "BOTTOMLEFT player BOTTOMRIGHT 6.00 1.00", "BOTTOMRIGHT target BOTTOMLEFT -6.00 1.00" },
            at.points()
        )
    end)

    it("keeps 6 beside a power line, which leans on, folds back or is straight", function()
        local function gap(more)
            local pf = { left = 100, bottom = 200, foot = 8 }
            for key, value in pairs(more) do
                pf[key] = value
            end
            return boot({ align = "bottom" }, { pf = pf }).points()[1]
        end
        assert.equals("BOTTOMLEFT player BOTTOMRIGHT -4.67 -8.00", gap({}))
        assert.equals("BOTTOMLEFT player BOTTOMRIGHT 4.33 -8.00", gap({ flip = true }))
        assert.equals("BOTTOMLEFT player BOTTOMRIGHT 6.00 -8.00", gap({ square = true }))
    end)

    it("keeps 6 from the upper corner of a frame that is lower than the bar", function()
        local at = boot({ align = "bottom" }, { pf = { left = 100, bottom = 200, tall = 20, cut = 15 } })
        -- There the bar's own end is 5.67 * 20 / 27 in, not all of its 5.67.
        assert.equals("BOTTOMLEFT player BOTTOMRIGHT 1.80 0.00", at.points()[1])
    end)

    it("goes by the player's frame when the two end at different heights", function()
        local at = boot({ align = "bottom" }, {
            pf = { left = 100, bottom = 200, cut = 0 },
            tf = { left = 500, bottom = 180, cut = 0 },
        })
        assert.same({ "BOTTOMLEFT player BOTTOMRIGHT 6.00 0.00" }, at.points())
        assert.equals(500 - 287 - 12, at.bar:GetWidth())
    end)

    it("works that width out again when a frame was moved, but never in a fight", function()
        local tf = { left = 500, bottom = 180, cut = 0 }
        local at = boot({ align = "bottom" }, { pf = { left = 100, bottom = 200, cut = 0 }, tf = tf })
        tf.left = 600
        at.fake.fire("FramePlaced", "unitframes.focus")
        assert.equals(201, at.bar:GetWidth())
        at.world.combat = true
        at.fake.fire("FramePlaced", "unitframes.target")
        assert.equals(201, at.bar:GetWidth())
        at.world.combat = false
        at.fake.fire("FramePlaced", "unitframes.target")
        assert.equals(301, at.bar:GetWidth())
        tf.left = 550
        at.fake.fire("UnlockChanged", false)
        assert.equals(251, at.bar:GetWidth())
    end)

    it("stays where DaylightUI put it when there is no room", function()
        local at = boot({ align = "bottom" }, {
            pf = { left = 100, bottom = 200, cut = 0 },
            tf = { left = 300, bottom = 180, cut = 0 },
        })
        assert.same(TOP, at.points())
    end)

    it("goes back to DaylightUI's place when a moved frame leaves no room", function()
        local tf = { left = 500, bottom = 180, cut = 0 }
        local at = boot({ align = "bottom" }, { pf = { left = 100, bottom = 200, cut = 0 }, tf = tf })
        assert.equals(1, #at.points())
        tf.left = 300
        at.fake.fire("FramePlaced", "unitframes.target")
        assert.same(TOP, at.points())
        tf.left = 500
        at.fake.fire("FramePlaced", "unitframes.target")
        assert.same({ "BOTTOMLEFT player BOTTOMRIGHT 6.00 0.00" }, at.points())
        assert.same({}, at.seen)
    end)

    it("follows another profile, which tells of no setting that changed", function()
        local at = boot()
        local saved = at.fake.saved.Lustre.castBar
        saved.align, saved.rank = "bottom", "full"
        at.fake.fire("StyleChanged")
        at.session:flush()
        assert.equals("BOTTOMLEFT player BOTTOMRIGHT -3.00 0.00", at.points()[1])
        assert.equals("Frostbolt (Rank 3)", at.cast(BOLT))
        saved.align, saved.rank = "top", "off"
        at.fake.fire("StyleChanged")
        at.session:flush()
        assert.same(TOP, at.points())
        assert.equals(0, at.ours())
    end)

    it("keeps DaylightUI's width without a target frame", function()
        local at = boot({ align = "bottom" }, { target = false })
        assert.same({ "BOTTOMLEFT player BOTTOMRIGHT -3.00 0.00" }, at.points())
        assert.equals(285, at.bar:GetWidth())
    end)

    it("measures frames of another scale in the bar's units", function()
        local at = boot({ align = "bottom" }, {
            pf = { left = 100, bottom = 200, scale = 1 },
            tf = { left = 250, bottom = 100, scale = 2 },
        })
        -- The target's is twice as large, so its end is 18 in at the bottom.
        assert.same(
            { "BOTTOMLEFT player BOTTOMRIGHT -3.00 0.00", "BOTTOMRIGHT target BOTTOMLEFT 12.00 0.00" },
            at.points()
        )
    end)

    it("leaves the bar alone at any other place", function()
        local at = boot({ align = "bottom" }, { at = "below" })
        assert.equals(0, #at.points())
        assert.same({}, at.seen)
    end)

    it("waits for the end of a fight", function()
        local at = boot()
        at.world.combat = true
        at.set("align", "bottom")
        assert.same(TOP, at.points())
        at.endFight()
        assert.equals("BOTTOMLEFT player BOTTOMRIGHT -3.00 0.00", at.points()[1])
    end)

    it("is back at DaylightUI's place after an error, which is reported once", function()
        local at = boot({ align = "bottom" })
        at.CB.EdgeInset = function()
            error("no inset")
        end
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.same(TOP, at.points())
        assert.equals(0, at.ours())
        assert.equals(1, #at.seen)
        assert.truthy(at.ns.castBarError)
    end)
end)

describe("What the cast bar says", function()
    it("shows the rank in full or short, and none where there is none", function()
        local at = boot({ rank = "full" })
        assert.equals("Frostbolt (Rank 3)", at.cast(BOLT, "Wolf"))
        assert.equals("Cat Form", at.cast(FORM))
        at.set("rank", "short")
        assert.equals("Heal R12", at.cast(HEAL, "Friend"))
        assert.same({}, at.seen)
    end)

    it("shows who it goes to, whoever hears the event first", function()
        local at = boot({ target = true })
        assert.equals("Heal > Friend", at.cast(HEAL, "Friend"))
        assert.equals("Heal > Other", at.cast(HEAL, "Other", "b", true))
        assert.equals("Heal", at.cast(HEAL, "", "c"))
        assert.equals("Frostbolt", at.cast(BOLT, nil, "d"))
        assert.same({}, at.seen)
    end)

    it("builds the text anew at each paint and never adds to it", function()
        local at = boot({ rank = "full", target = true })
        at.cast(BOLT, "Wolf")
        for _ = 1, 3 do
            at.fake.paint("castbar", at.bar, { name = at.bar.text }, { unit = "player" })
        end
        assert.equals("Frostbolt (Rank 3) > Wolf", at.bar.text:GetText())
    end)

    it("keeps the target of a cast when the next spell is sent during it", function()
        local at = boot({ target = true })
        at.cast(HEAL, "Friend")
        at.session:fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "next", BOLT)
        at.fake.paint("castbar", at.bar, {}, {})
        assert.equals("Heal > Friend", at.bar.text:GetText())
    end)

    it("finds the target of a channel without an id, and its name", function()
        local at = boot({ target = true, rank = "short" })
        at.session:fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "x", BOLT)
        at.world.channeling = { "Frostbolt", "Channeling", 1, 0, 2000, false, false, BOLT }
        at.session:fire("UNIT_SPELLCAST_CHANNEL_START", "player", nil, BOLT)
        at.fake.paint("castbar", at.bar, {}, {})
        assert.equals("Frostbolt R3 > Wolf", at.bar.text:GetText())
    end)

    it("writes an instant with its target", function()
        local at = boot({ target = true })
        at.bar.spellID, at.bar.instant = FORM, {}
        at.session:fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "i", FORM)
        at.session:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "i", FORM)
        assert.equals("Cat Form > Wolf", at.bar.text:GetText())
    end)

    it("keeps the target of an instant when another spell goes off that is not on the bar", function()
        local at = boot({ target = true })
        at.bar:Show()
        at.bar.spellID, at.bar.instant = FORM, {}
        at.session:fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "i", FORM)
        at.session:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "i", FORM)
        at.session:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "proc", BOLT) -- never sent by you
        assert.equals("Cat Form > Wolf", at.bar.text:GetText())
        at.session:fire("UNIT_SPELLCAST_SENT", "player", "Friend", "j", HEAL)
        at.session:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "j", HEAL)
        assert.equals("Cat Form > Wolf", at.bar.text:GetText())
        assert.same({}, at.seen)
    end)

    it("takes the spell's own name for a channel whose shown name is secret", function()
        local at = boot({ rank = "short" })
        at.world.channeling = { "Frostbolt", Harness.secret("Channeling"), 1, 0, 2000, false, false, BOLT }
        at.fake.paint("castbar", at.bar, {}, {})
        assert.equals("Frostbolt R3", at.bar.text:GetText())
    end)

    it("hands a secret name to the text and does nothing else with it", function()
        local at = boot({ target = true, rank = "full" })
        assert.equals("Frostbolt (Rank 3) > Wolf", at.cast(BOLT, Harness.secret("Wolf")))
        assert.equals(true, Harness.isSecret(at.args[3]))
        assert.same({}, at.seen)
    end)

    it("shows only the name of a spell whose id is secret", function()
        local at = boot({ target = true, rank = "full" })
        local id = Harness.secret(BOLT)
        at.world.casting = { "Frostbolt", "Frostbolt", 1, 0, 2000, false, "s", false, id }
        at.session:fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "s", id)
        at.session:fire("UNIT_SPELLCAST_START", "player", "s", id)
        at.fake.paint("castbar", at.bar, {}, {})
        assert.equals("Frostbolt", at.bar.text:GetText())
        assert.same({}, at.seen)
    end)

    it("writes the rank when the game tells it later", function()
        local at = boot({ rank = "full" })
        at.subtext = {}
        assert.equals("Frostbolt", at.cast(BOLT))
        at.subtext = nil
        at.session:fire("SPELL_TEXT_UPDATE", BOLT)
        assert.equals("Frostbolt (Rank 3)", at.bar.text:GetText())
    end)

    it("leaves crafts, samples and a hidden name to DaylightUI", function()
        local at = boot({ rank = "full", target = true })
        for _, field in ipairs({ "batch", "test" }) do
            at.bar[field] = {}
            assert.equals("Frostbolt", at.cast(BOLT, "Wolf"))
            at.bar[field] = nil
        end
        at.world.casting = { "Bandage", "Bandage", 1, 0, 2000, true, "x", false, BOLT }
        at.name = "Bandage 1/5"
        at.CB.Refresh(at.bar)
        assert.equals("Bandage 1/5", at.bar.text:GetText())
        at.db.playerCastbar.spell.show = false
        at.name = ""
        at.cast(BOLT, "Wolf")
        at.bar.text:SetText("")
        at.fake.paint("castbar", at.bar, {}, {})
        assert.equals("", at.bar.text:GetText())
    end)

    it("leaves the other cast bars alone", function()
        local at = boot({ rank = "full" })
        at.cast(BOLT)
        local other = at.env.CreateFrame("Frame")
        other.text = other:CreateFontString()
        other.text:SetFont("font", 12, "")
        other.text:SetText("Shadow Bolt")
        at.fake.paint("castbar", other, {}, { unit = "target" })
        assert.equals("Shadow Bolt", other.text:GetText())
    end)

    it("takes a part away at once when it is switched off during a cast", function()
        local at = boot({ rank = "full", target = true })
        at.cast(BOLT, "Wolf")
        at.set("rank", "off")
        assert.equals("Frostbolt > Wolf", at.bar.text:GetText())
        at.set("target", false)
        assert.equals("Frostbolt", at.bar.text:GetText())
    end)
end)

describe("Who interrupted you", function()
    it("is named, whoever hears the event first", function()
        local at = boot({ kicker = true })
        at.cast(BOLT)
        assert.equals("Interrupted by Magician", at.interrupt("mob"))
        assert.equals("Frostbolt", at.cast(BOLT))
        assert.equals("Interrupted by Magician", at.interrupt("mob", true))
    end)

    it("is nobody when you moved or stopped it, also after a real one", function()
        local at = boot({ kicker = true })
        at.cast(BOLT)
        at.interrupt("mob")
        for _, by in ipairs({ false, "me", "" }) do
            at.cast(BOLT)
            assert.equals("Interrupted", at.interrupt(by or nil))
        end
        assert.same({}, at.seen)
    end)

    it("may be a secret", function()
        local at = boot({ kicker = true })
        at.cast(BOLT)
        assert.equals("Interrupted by Hidden", at.interrupt(Harness.secret("mob")))
        assert.equals(true, Harness.isSecret(at.args[1]))
        assert.same({}, at.seen)
    end)

    it("stays while the bar fades and the next spell is sent", function()
        local at = boot({ kicker = true, target = true })
        at.cast(BOLT, "Wolf")
        at.interrupt("mob")
        at.bar.holding = nil -- the hold is over; DaylightUI fades the bar and leaves its words
        at.session:fire("UNIT_SPELLCAST_SENT", "player", "Wolf", "next", HEAL)
        at.session:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "next", HEAL)
        assert.equals("Interrupted by Magician", at.bar.text:GetText())
    end)

    it("is nobody when the game has no name for it", function()
        local at = boot({ kicker = true })
        at.env.UnitNameFromGUID = function()
            return ""
        end
        at.cast(BOLT)
        assert.equals("Interrupted", at.interrupt("mob"))
    end)

    it("is not told while that is off", function()
        local at = boot({ rank = "full" })
        at.cast(BOLT)
        assert.equals("Interrupted", at.interrupt("mob"))
    end)
end)

describe("The icon and the number on the cast bar", function()
    it("shows DaylightUI's own icon past the leaning end, and moves the name", function()
        local at = boot({ icon = true })
        assert.equals(true, at.bar.icon:IsShown())
        assert.equals(25, at.bar.icon:GetWidth())
        local point, to, _, x = at.bar.icon:GetPoint(1)
        assert.equals("TOPLEFT", point)
        assert.equals(at.bar, to)
        assert.equals("6.67", string.format("%.2f", x))
        assert.equals(8 + 25, (select(4, at.bar.text:GetPoint(1))))
        at.CB.Layout(at.bar, at.db.playerCastbar) -- laid out again, it moves once
        assert.equals(8 + 25, (select(4, at.bar.text:GetPoint(1))))
        at.set("icon", false)
        assert.equals(false, at.bar.icon:IsShown())
        assert.equals(8, (select(4, at.bar.text:GetPoint(1))))
    end)

    it("stands at the other end when the time is at the left", function()
        local at = boot({ icon = true })
        at.timeLeft = true
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.equals("TOPRIGHT", (at.bar.icon:GetPoint(1)))
        assert.equals(-8 - 25, (select(4, at.bar.text:GetPoint(2))))
    end)

    it("shows no icon of ours at another place, where DaylightUI has its own switch", function()
        assert.equals(false, boot({ icon = true }, { at = "above" }).bar.icon:IsShown())
    end)

    it("keeps the name off the number when the time is not beside it", function()
        local at = boot({ latency = true })
        at.noTime = true
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.equals(8, (select(4, at.bar.text:GetPoint(1))))
        assert.equals(-8 - 38, (select(4, at.bar.text:GetPoint(2))))
        at.timeLeft = true
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.equals(8 + 38, (select(4, at.bar.text:GetPoint(1))))
        assert.equals(-8, (select(4, at.bar.text:GetPoint(2))))
    end)

    it("counts the larger of the measured delay and the world latency, during a cast only", function()
        local at = boot({ latency = true })
        local number = at.fake.texts[#at.fake.texts].text
        assert.equals(false, number:IsShown())
        at.cast(BOLT)
        assert.equals(true, number:IsShown())
        assert.equals("48 ms", number:GetText())
        at.bar.lag = 0.1234
        at.cast(BOLT)
        assert.equals("123 ms", number:GetText())
        assert.equals(-4 - 38, (select(4, at.bar.text:GetPoint(2))))
        at.interrupt("mob")
        assert.equals(false, number:IsShown())
        at.cast(BOLT)
        at.set("latency", false)
        assert.equals(false, number:IsShown())
        assert.equals(-4, (select(4, at.bar.text:GetPoint(2))))
        assert.same({}, at.seen)
    end)
end)

describe("A larger spell icon on the cast bar", function()
    local function offset(region, i)
        return (select(4, region:GetPoint(i)))
    end
    -- Where the icon's border ends and where the fill starts, from the bar's left end.
    local function ends(at)
        local icon = at.bar.icon
        return offset(icon, 1) + icon:GetWidth() + 2, offset(at.bar.bar, 1)
    end

    it("stands out over and under the bar with a border above everything, and the fill starts past it", function()
        local at = boot({ icon = true, iconSize = 1.5 })
        local icon = at.bar.icon
        assert.equals(true, icon:IsShown())
        assert.equals(41 - 4, icon:GetWidth()) -- the bar's 27, 7 whole pixels on both sides, less the border
        local point, to, _, x, y = icon:GetPoint(1)
        assert.equals("TOPLEFT", point)
        assert.equals(at.bar, to)
        assert.equals(5, y)
        near(1 + 0.21 * 27 + 0.21 * 7 + 2, x) -- along the leaning end
        local badge = icon:GetParent()
        assert.equals(false, badge == at.bar.overlay)
        assert.equals(at.dui.API.Attach(at.bar), badge:GetParent())
        assert.equals(true, badge:IsShown())
        local border, fill = ends(at)
        near(border, fill)
        near(8 - 0.21 * 27, offset(at.bar.text, 1)) -- the leaning end is under the icon now
        at.CB.Layout(at.bar, at.db.playerCastbar)
        near(fill, offset(at.bar.bar, 1))
        near(8 - 0.21 * 27, offset(at.bar.text, 1))
        assert.same({}, at.seen)
    end)

    it("lies over every border Lustre can put on the bar", function()
        local at = boot({ icon = true, iconSize = 1.5 })
        local holder = at.dui.API.Attach(at.bar)
        -- FrameArt puts a look at 1 + its level, which goes up to 9.
        assert.truthy(at.bar.icon:GetParent():GetFrameLevel() > holder:GetFrameLevel() + 10)
    end)

    it("takes no more than half of a short, tall bar", function()
        local at = boot({ iconSize = 2 }, { at = "free", showIcon = true })
        at.bar:SetWidth(80)
        at.db.playerCastbar.height = 32
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.equals(40 - 4, at.bar.icon:GetWidth())
        near(4, at.ns.CastBar.Reach(at.bar))
        local border, fill = ends(at)
        near(border, fill)
    end)

    it("gives everything back at the normal size and when the icon is switched off", function()
        for _, step in ipairs({ { "iconSize", 1, 25 }, { "icon", false } }) do
            local at = boot({ icon = true, iconSize = 2 })
            local badge = at.bar.icon:GetParent()
            at.set(step[1], step[2])
            assert.equals(at.bar.overlay, at.bar.icon:GetParent())
            assert.equals(false, badge:IsShown())
            assert.equals(step[3] ~= nil, at.bar.icon:IsShown())
            assert.equals(1, offset(at.bar.bar, 1))
            assert.equals(8 + (step[3] or 0), offset(at.bar.text, 1))
            at.set("icon", false)
            at.set("iconSize", 1)
            at.session:flush()
            assert.equals(0, at.ours())
        end
    end)

    it("is no larger than twice, and a wrong value is the normal size", function()
        assert.equals(55 - 4, boot({ icon = true, iconSize = 9 }).bar.icon:GetWidth())
        for _, value in ipairs({ 0.2, "big" }) do
            local at = boot({ icon = true, iconSize = value })
            assert.equals(25, at.bar.icon:GetWidth())
            assert.equals(at.bar.overlay, at.bar.icon:GetParent())
        end
    end)

    it("stands at the other end when the time is at the left", function()
        local at = boot({ icon = true, iconSize = 1.5 })
        at.timeLeft = true
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.equals("TOPRIGHT", (at.bar.icon:GetPoint(1)))
        assert.equals(1, offset(at.bar.bar, 1))
        near(offset(at.bar.icon, 1) - 39, offset(at.bar.bar, 2))
        near(-8 + 0.21 * 27, offset(at.bar.text, 2))
    end)

    it("keeps a centered name and time at the middle of the whole bar", function()
        local at = boot({ icon = true, iconSize = 1.5 })
        at.db.playerCastbar.spell.pos, at.timeAt = "center", "CENTER"
        at.CB.Layout(at.bar, at.db.playerCastbar)
        local _, fill = ends(at)
        near(3, offset(at.bar.text, 1)) -- clear of the icon
        near(-(fill - 1 + 3), offset(at.bar.text, 2)) -- and as far from the other end
        near(-(fill - 1) / 2, offset(at.bar.time, 1))
        near(-(fill - 1) / 2, at.bar.timeAt.x)
    end)

    it("makes DaylightUI's own icon larger where DaylightUI shows it", function()
        for _, place in ipairs({ "above", "free" }) do
            local at = boot({ iconSize = 1.5 }, { at = place, showIcon = true })
            assert.equals(37, at.bar.icon:GetWidth())
            assert.equals(3, offset(at.bar.icon, 1))
            local border, fill = ends(at)
            near(border, fill)
            assert.equals(8, offset(at.bar.text, 1))
            at.db.playerCastbar.spell.pos, at.timeAt = "center", "CENTER"
            at.CB.Layout(at.bar, at.db.playerCastbar)
            near(3, offset(at.bar.text, 1))
            near(-(fill - 1 + 3), offset(at.bar.text, 2))
            near(-(fill - 1 - 25) / 2, offset(at.bar.time, 1)) -- DaylightUI allows for its own 25 itself
            at.set("iconSize", 1)
            assert.equals(25, at.bar.icon:GetWidth())
            assert.equals(at.bar.overlay, at.bar.icon:GetParent())
            assert.same({}, at.seen)
        end
    end)

    it("shows nothing where there is no icon", function()
        for _, opts in ipairs({
            { at = "below", showIcon = true },
            { at = "above" },
            { at = "middle", showIcon = true },
        }) do
            local at = boot({ iconSize = 2 }, opts)
            assert.equals(false, at.bar.icon:IsShown())
            assert.equals(at.bar.overlay, at.bar.icon:GetParent())
            assert.equals(1, offset(at.bar.bar, 1))
        end
    end)

    it("waits for the end of a fight, on and off", function()
        local at = boot({ icon = true })
        at.world.combat = true
        at.set("iconSize", 1.5)
        assert.equals(25, at.bar.icon:GetWidth())
        at.endFight()
        assert.equals(37, at.bar.icon:GetWidth())
        at.set("icon", false)
        at.set("icon", true)
        at.world.combat = true
        at.set("icon", false)
        at.set("iconSize", 1)
        assert.equals(37, at.bar.icon:GetWidth())
        assert.equals(false, at.bar.icon:GetParent() == at.bar.overlay)
        at.endFight()
        at.session:flush()
        assert.equals(at.bar.overlay, at.bar.icon:GetParent())
        assert.equals(false, at.bar.icon:IsShown())
        assert.equals(0, at.ours())
        assert.same({}, at.seen)
    end)

    it("goes back to DaylightUI after an error, which is reported once", function()
        local at = boot({ icon = true, iconSize = 1.5, latency = true })
        at.bar.time.GetFont = function()
            error("no font")
        end
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.equals(at.bar.overlay, at.bar.icon:GetParent())
        assert.equals(1, offset(at.bar.bar, 1))
        assert.equals(0, at.ours())
        assert.equals(1, #at.seen)
    end)
end)

describe("Shape and border of the spell icon", function()
    local function offset(region, i)
        return (select(4, region:GetPoint(i)))
    end
    -- The dark and the light line around the icon, and the dark one behind it.
    local function lines(at)
        return at.bar.icon:GetParent().madeTextures
    end
    local function masks(at)
        return at.bar.icon:GetNumMaskTextures()
    end
    local function untouched(at)
        assert.equals(at.bar.overlay, at.bar.icon:GetParent())
        assert.equals(0, masks(at))
        assert.equals(0, at.ours())
        assert.same({}, at.seen)
    end

    it("is DaylightUI's own, with nothing of ours, while square without a border at Normal", function()
        for _, border in ipairs({ "auto", "off", "odd" }) do
            untouched(boot({ iconBorder = border }, { at = "above", showIcon = true }))
        end
        untouched(boot({ iconShape = "odd" }, { at = "above", showIcon = true }))
    end)

    it("cuts the icon round at Normal, where and as large as it was", function()
        local plain, at = boot({ icon = true }), boot({ icon = true, iconShape = "round" })
        assert.truthy(offset(at.bar.icon, 1) < offset(plain.bar.icon, 1)) -- but nearer to the leaning end
        assert.equals(select(5, plain.bar.icon:GetPoint(1)), (select(5, at.bar.icon:GetPoint(1))))
        assert.equals(25, at.bar.icon:GetWidth())
        assert.equals(1, masks(at))
        near(25 * 64 / 62, at.bar.icon:GetMaskTexture(1):GetWidth()) -- the circle touches the icon's sides
        for _, line in ipairs(lines(at)) do
            assert.equals(false, line:IsShown())
        end
        near(offset(at.bar.icon, 1) + 25, offset(at.bar.bar, 1)) -- the fill starts past it
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.equals(1, masks(at))
        assert.same({}, at.seen)
    end)

    -- The end goes from the lower left corner to `cut` at the top. How far is the circle from that line?
    local function gap(at, cut, border)
        local tall, icon = at.bar:GetHeight(), at.bar.icon
        local r = icon:GetWidth() / 2 + border
        local x = offset(icon, 1) - border + r
        return (x * tall - cut * tall / 2) / math.sqrt(cut * cut + tall * tall) - r
    end

    it("sits against the border of a leaning end when it is round, at both ends and every size", function()
        for _, size in ipairs({ 1, 1.5, 2 }) do
            for _, border in ipairs({ "on", "off" }) do
                local saved = { icon = true, iconSize = size, iconShape = "round", iconBorder = border }
                local at = boot(saved)
                local wide = border == "on" and 2 or 0
                near(1, gap(at, 0.21 * 27, wide)) -- the bar's border is 1 wide
                near(offset(at.bar.icon, 1) + at.bar.icon:GetWidth() + wide, offset(at.bar.bar, 1))
                local x = offset(at.bar.icon, 1)
                at.timeLeft = true
                at.CB.Layout(at.bar, at.db.playerCastbar)
                near(-x, offset(at.bar.icon, 1))
                assert.same({}, at.seen)
            end
        end
    end)

    it("does so where DaylightUI shows the icon too, and the fill follows", function()
        for _, size in ipairs({ 1, 1.5 }) do
            local at = boot({ iconSize = size, iconShape = "round" }, { at = "free", showIcon = true })
            local wide = size > 1 and 2 or 0
            at.lean = 12
            at.CB.Layout(at.bar, at.db.playerCastbar)
            near(1, gap(at, 12, wide))
            near(offset(at.bar.icon, 1) + at.bar.icon:GetWidth() + wide, offset(at.bar.bar, 1))
            at.ring = 30 -- a portrait covers the end
            at.CB.Layout(at.bar, at.db.playerCastbar)
            near(1 + 30 + 12 + wide, offset(at.bar.icon, 1))
        end
    end)

    it("goes by the end it stands at, not by the deeper one of the two", function()
        local at = boot({ icon = true, iconShape = "round", iconBorder = "off" })
        local ends = { left = { shape = "upper", cut = 4 }, right = { shape = "upper", cut = 16 } }
        at.ns.Shapes.EndAt = function(_, side)
            return ends[side]
        end
        at.ns.CastShapes.CutOf = function()
            return 16
        end
        at.CB.Layout(at.bar, at.db.playerCastbar)
        near(1, gap(at, 4, 0))
        -- A flat end, and the other leans: right at the border.
        ends.left = nil
        at.ns.Shapes.Of = function()
            return { left = { drawing = "flat" }, right = { drawing = "upper" } }
        end
        at.CB.Layout(at.bar, at.db.playerCastbar)
        near(1, offset(at.bar.icon, 1))
        assert.same({}, at.seen)
    end)

    it("touches a curved or a pointed end, and crosses none", function()
        local at = boot({ icon = true, iconSize = 1.5, iconShape = "round", iconBorder = "off" })
        local Profiles = at.ns.ShapeProfiles
        local tall, cut = 27, 12
        for _, id in ipairs({ "round", "spear", "cut", "notch", "saber", "saberup", "lower" }) do
            at.ns.Shapes.EndAt = function()
                return { shape = id, cut = cut }
            end
            at.ns.CastShapes.CutOf = function()
                return cut
            end
            at.CB.Layout(at.bar, at.db.playerCastbar)
            local r = at.bar.icon:GetWidth() / 2
            local x, least = offset(at.bar.icon, 1) + r, math.huge
            for i = 0, 200 do
                local y = (i / 200 - 0.5) * tall
                least = math.min(least, math.sqrt((x - cut * Profiles.At(id, i / 200)) ^ 2 + y * y))
            end
            assert.truthy(least > r + 0.9 and least < r + 1.2, id .. " " .. (least - r))
        end
        assert.same({}, at.seen)
    end)

    it("keeps the fill and the words where DaylightUI has made room for its icon", function()
        for _, saved in ipairs({ { iconShape = "round" }, { iconBorder = "on" } }) do
            local at = boot(saved, { at = "free", showIcon = true })
            local border = saved.iconBorder and 2 or 0
            assert.equals(1 + border, offset(at.bar.icon, 1))
            assert.equals(25 - 2 * border, at.bar.icon:GetWidth())
            assert.equals(26, offset(at.bar.bar, 1))
            assert.equals(8, offset(at.bar.text, 1))
            assert.same({}, at.seen)
        end
    end)

    it("has a border that follows the shape, at every size", function()
        for _, size in ipairs({ 1, 1.5 }) do
            local at = boot({ icon = true, iconSize = size, iconShape = "round", iconBorder = "on" })
            local whole = size == 1 and 25 or 41
            assert.equals(whole - 4, at.bar.icon:GetWidth())
            local all = lines(at)
            assert.equals(3, #all)
            for i, line in ipairs(all) do
                assert.equals(true, line:IsShown())
                assert.equals(1, line:GetNumMaskTextures())
                near((whole - 2 * (i - 1)) * 64 / 62, line:GetMaskTexture(1):GetWidth())
            end
            at.set("iconShape", "square")
            assert.equals(whole - 4, at.bar.icon:GetWidth())
            assert.equals(0, masks(at))
            for _, line in ipairs(all) do
                assert.equals(0, line:GetNumMaskTextures())
            end
            at.set("iconShape", "round")
            assert.equals(1, masks(at))
            assert.equals(1, all[1]:GetNumMaskTextures())
        end
    end)

    it("leaves half of a tiny icon to the picture", function()
        local at = boot({ icon = true, iconShape = "round", iconBorder = "on" })
        at.bar.fillT, at.db.playerCastbar.height = 3, 8 -- a heavy border on the lowest bar
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.equals(1, at.bar.icon:GetWidth())
        assert.same({}, at.seen)
    end)

    it("leaves the border away from a larger icon, which fills its room", function()
        local at = boot({ icon = true, iconSize = 1.5, iconBorder = "off" })
        assert.equals(41, at.bar.icon:GetWidth())
        near(offset(at.bar.icon, 1) + 41, offset(at.bar.bar, 1))
        for _, line in ipairs(lines(at)) do
            assert.equals(false, line:IsShown())
        end
        at.set("iconBorder", "auto")
        assert.equals(37, at.bar.icon:GetWidth())
    end)

    it("stands at the other end when the time is at the left", function()
        local at = boot({ icon = true, iconShape = "round" })
        at.timeLeft = true
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.equals("TOPRIGHT", (at.bar.icon:GetPoint(1)))
        near(offset(at.bar.icon, 1) - 25, offset(at.bar.bar, 2))
        assert.equals(1, masks(at))
    end)

    it("gives the texture back without a mask, when switched off and after an error", function()
        local at = boot({ iconShape = "round", iconBorder = "on" }, { at = "above", showIcon = true })
        at.set("iconShape", "square")
        at.set("iconBorder", "auto")
        at.session:flush()
        untouched(at)
        assert.equals(25, at.bar.icon:GetWidth())

        at = boot({ icon = true, iconShape = "round", latency = true })
        at.bar.time.GetFont = function()
            error("no font")
        end
        at.CB.Layout(at.bar, at.db.playerCastbar)
        assert.equals(at.bar.overlay, at.bar.icon:GetParent())
        assert.equals(0, masks(at))
        assert.equals(1, #at.seen)
    end)

    it("waits for the end of a fight, on and off", function()
        local at = boot({ icon = true })
        at.world.combat = true
        at.set("iconShape", "round")
        assert.equals(0, masks(at))
        at.endFight()
        assert.equals(1, masks(at))
        at.world.combat = true
        at.set("iconShape", "square")
        assert.equals(1, masks(at))
        at.endFight()
        at.session:flush()
        assert.equals(0, masks(at))
        assert.equals(at.bar.overlay, at.bar.icon:GetParent())
        assert.same({}, at.seen)
    end)

    it("takes the cut off while the icon is still ours, and every cut is made on the frame it is on", function()
        local at = boot({ icon = true })
        local icon = at.bar.icon
        local was, home
        local function watch(name)
            local theirs = icon[name]
            icon[name] = function(self, mask)
                was, home = name, self:GetParent()
                if name == "AddMaskTexture" then
                    assert.equals(home, mask:GetParent())
                end
                return theirs(self, mask)
            end
        end
        watch("AddMaskTexture")
        watch("RemoveMaskTexture")
        at.set("iconShape", "round")
        assert.equals("AddMaskTexture", was)
        local badge = icon:GetParent()
        assert.equals(badge, home)
        at.set("iconShape", "square")
        assert.equals("RemoveMaskTexture", was)
        assert.equals(badge, home)
        assert.equals(at.bar.overlay, icon:GetParent())
        assert.same({}, at.seen)
    end)

    it("fits the cut to each new size", function()
        local at = boot({ icon = true, iconShape = "round" })
        for _, size in ipairs({ 2, 1.5, 1, 1.25 }) do
            at.set("iconSize", size)
            assert.equals(1, masks(at))
            near(at.bar.icon:GetWidth() * 64 / 62, at.bar.icon:GetMaskTexture(1):GetWidth())
            near(at.bar.icon:GetWidth() * 64 / 62, at.bar.icon:GetMaskTexture(1):GetHeight())
        end
        assert.same({}, at.seen)
    end)

    it("goes with DaylightUI's icon, and comes back with it", function()
        local at = boot({ iconShape = "round", iconBorder = "on" }, { at = "above", showIcon = true })
        local badge = at.bar.icon:GetParent()
        for _ = 1, 2 do
            at.db.playerCastbar.showIcon = false
            at.CB.Layout(at.bar, at.db.playerCastbar)
            at.session:flush()
            assert.equals(0, masks(at))
            assert.equals(at.bar.overlay, at.bar.icon:GetParent())
            assert.equals(false, badge:IsShown())
            assert.equals(1, offset(at.bar.bar, 1))
            at.db.playerCastbar.showIcon = true
            at.CB.Layout(at.bar, at.db.playerCastbar)
            assert.equals(1, masks(at))
            assert.equals(badge, at.bar.icon:GetParent())
            assert.equals(true, badge:IsShown())
        end
        assert.same({}, at.seen)
    end)

    it("stays as it is through casts and an interrupt, and may change during a cast", function()
        local at = boot({ icon = true, iconShape = "round", kicker = true })
        at.cast(BOLT)
        assert.equals(1, masks(at))
        at.interrupt("mob")
        assert.equals(1, masks(at))
        at.cast(HEAL)
        at.set("iconBorder", "on")
        assert.equals(21, at.bar.icon:GetWidth())
        at.set("iconShape", "square")
        assert.equals(0, masks(at))
        assert.equals(true, at.bar.icon:IsShown())
        assert.same({}, at.seen)
    end)

    it("follows another profile, which tells of no setting that changed", function()
        local at = boot({ icon = true })
        local get, other = at.ns.Get, { ["castBar.iconShape"] = "round", ["castBar.iconBorder"] = "on" }
        at.ns.Get = function(key)
            if other[key] ~= nil then
                return other[key]
            end
            return get(key)
        end
        at.fake.fire("StyleChanged")
        at.session:flush()
        assert.equals(1, masks(at))
        assert.equals(21, at.bar.icon:GetWidth())
        other = { ["castBar.icon"] = false }
        at.fake.fire("StyleChanged")
        at.session:flush()
        assert.equals(false, at.bar.icon:IsShown())
        untouched(at)
    end)

    it("leaves Look by school the room it needs: the decoration starts at the icon's end", function()
        for _, place in ipairs({ "middle", "free" }) do
            for _, size in ipairs({ 1, 1.5 }) do
                for _, mirrored in ipairs({ false, place == "middle" }) do
                    local at = boot(
                        { icon = true, iconSize = size, iconShape = "round", iconBorder = "on" },
                        { at = place, showIcon = true, class = "MAGE", school = { on = true } }
                    )
                    local art
                    local new = at.ns.CastArt.New
                    at.ns.CastArt.New = function(host)
                        art = new(host)
                        return art
                    end
                    at.timeLeft = mirrored
                    at.CB.Layout(at.bar, at.db.playerCastbar)
                    local bar, fill = at.bar, at.bar.bar
                    bar.GetLeft = function()
                        return 100
                    end
                    bar.GetRight = function()
                        return 385
                    end
                    bar.GetWidth = function()
                        return 285
                    end
                    fill.GetLeft = function()
                        return 100 + offset(fill, 1)
                    end
                    fill.GetRight = function()
                        return 385 + offset(fill, 2)
                    end
                    bar:Show()
                    local function two()
                        return 2
                    end
                    bar.spellID, bar.duration = 133, { GetRemainingDuration = two, GetTotalDuration = two }
                    at.fake.paint("castbar", bar, { name = bar.text }, { unit = "player", spellID = 133 })
                    at.session:flush()
                    local tick = art.frame:GetParent():GetScript("OnUpdate")
                    tick(art.frame:GetParent(), 0.1)
                    assert.truthy(art)
                    local past, short = offset(fill, 1), -offset(fill, 2)
                    near(mirrored and 0 or past, art.box.past)
                    near(mirrored and short or 0, art.box.short)
                    assert.truthy(at.bar.icon:GetParent():GetFrameLevel() > art.frame:GetFrameLevel() + 1)
                    assert.same({}, at.seen)
                end
            end
        end
    end)

    it("never reads the icon's texture, which may be secret", function()
        local at = boot({ icon = true })
        for _, name in ipairs({ "GetTexture", "GetTextureFileID", "GetAtlas" }) do
            at.bar.icon[name] = function()
                error("read")
            end
        end
        at.set("iconShape", "round")
        at.set("iconBorder", "on")
        at.set("iconShape", "square")
        assert.same({}, at.seen)
    end)
end)

describe("The Cast Bar page", function()
    local function open(saved, opts)
        local at = boot(saved, opts)
        return Pages.open(at.session, at.dui, "Lustre.castbar"), at
    end

    it("picks the place and the rank, with Undo", function()
        local page, at = open()
        assert.equals("Top, as DaylightUI has it", page.checked("Between the frames"))
        assert.equals("The bar starts where the frames start.", page.now())
        assert.equals(nil, page.why())
        page.click("Between the frames", "Bottom")
        assert.equals("The bar ends where the frames end.", page.now())
        at.session:flush()
        assert.equals("BOTTOMLEFT player BOTTOMRIGHT -3.00 0.00", at.points()[1])
        page.click("Undo the last change")
        assert.equals("top", at.ns.Get("castBar.align"))
        page.click("Spell rank", "Frostbolt R3")
        assert.equals("short", at.ns.Get("castBar.rank"))
        assert.same({}, at.seen)
    end)

    it("counts what is changed at its top, and puts a row back with its arrow", function()
        local page, at = open()
        page.click("Spell icon size", "150%") -- turns the icon on too
        assert.equals("2 settings on this page are changed", page.rows[1].item.label())
        local arrows = at.fake.iconButtons
        at.session:script(arrows[#arrows].button, "OnClick")
        assert.equals(1, at.ns.Get("castBar.iconSize"))
        assert.equals(true, at.ns.Get("castBar.icon"))
    end)

    it("shows each part in the example", function()
        local page, at = open()
        local function words()
            page.refresh()
            local out = {}
            for _, text in ipairs(page.stage.testTexts) do
                if text:IsShown() then
                    out[text:GetText() or ""] = true
                end
            end
            return out
        end
        assert.equals(true, words()["Frostbolt"])
        assert.equals(nil, words()["48 ms"])
        local tall = page.tall
        page.click("Spell rank", "Frostbolt (Rank 3)")
        for _, key in ipairs({ "target", "kicker", "latency", "icon" }) do -- rows of DaylightUI's: they only save
            at.ns.Set("castBar." .. key, true)
        end
        local now = words()
        assert.equals(true, now["Frostbolt (Rank 3) > Defias Pillager"])
        assert.equals(true, now["Interrupted by Defias Magician"])
        assert.equals(true, now["48 ms"])
        assert.truthy(string.find(page.files(page.stage), "FrostBolt", 1, true))
        assert.truthy(page.tall > tall)
        assert.same({}, at.seen)
    end)

    describe("with DaylightUI's own frames in the example", function()
        local function real(saved, opts)
            opts = opts or {}
            opts.real = true
            opts.tf = opts.tf or { left = 487, bottom = 200 }
            local page, at = open(saved, opts)
            page.refresh()
            assert.same({}, at.seen)
            return page, at, at.shown[#at.shown]
        end
        -- Where a side of a region is, in units of the stage: they all hang from the stage's upper left corner.
        local function place(region)
            local _, _, _, x, y = region:GetPoint(1)
            local scale = region:GetScale()
            return x * scale, (x + region:GetWidth()) * scale, -y * scale, (-y + region:GetHeight()) * scale
        end
        local function tick(at, seconds)
            for _ = 1, math.floor(seconds / 0.05 + 0.5) do
                at.holder():GetScript("OnUpdate")(at.holder(), 0.05)
            end
        end
        local function withHolder(at)
            function at.holder()
                return at.samples.player.frame:GetParent()
            end
        end

        it("shows both frames with the bar between them, at the top and at the bottom", function()
            local page, at, bar = real()
            local pf, tf = at.samples.player.f, at.samples.target.f
            local _, right, top = place(pf)
            local left = place(tf)
            local from, to, above = place(bar)
            near(top, above)
            assert.truthy(from >= right - 10 and to <= left + 10 and to - from > 150)
            near(6, from + 0.21 * 27 * bar:GetScale() - right, 0.4) -- its upper corner is a cut further in
            assert.equals(true, bar.cfg.slantUnder and bar.cfg.slantUnderLeft)
            near(0.21, bar.cfg.lean)
            assert.equals("The bar starts where the frames start.", page.now())
            page.click("Between the frames", "Bottom")
            page.refresh()
            local _, _, _, bottom = place(pf)
            local _, _, _, low = place(bar)
            near(bottom, low)
            assert.equals("The bar ends where the frames end.", page.now())
            assert.same({}, at.seen)
        end)

        it("fits narrow windows by the bar first, then by the size of all", function()
            local page, at, bar = real(nil, { tf = { left = 587, bottom = 200 } })
            assert.equals(1, bar:GetScale())
            local wide = bar:GetWidth()
            page.resize(700, 204)
            assert.equals(1, bar:GetScale())
            assert.truthy(bar:GetWidth() < wide)
            page.resize(420, 204)
            assert.truthy(bar:GetScale() < 1)
            near(bar:GetScale(), at.samples.player.f:GetScale())
            local _, right = place(at.samples.target.f)
            assert.truthy(right <= 400)
        end)

        it("follows the settings and the frames of the game while it is open", function()
            local _, at, bar = real()
            at.session:flush()
            at.db.wide = 240
            at.db.playerCastbar.height = 33
            local before = #at.shown
            at.dui.fake.fire("SettingChanged", "UnitFrames", "player.width")
            at.dui.fake.fire("SettingChanged", "UnitFrames", "playerCastbar.height")
            local asked = at.fake.refreshes
            at.session:flush()
            assert.equals(asked + 1, at.fake.refreshes)
            assert.equals(before, #at.shown) -- the page draws it, as DaylightUI does after that call
            assert.equals(false, bar == at.bar)
        end)

        it("shows the bar where it is set: on your frame or on its own", function()
            local page, at, bar = real(nil, { at = "below" })
            assert.equals(at.samples.player.near, bar)
            assert.equals("The bar hangs under your frame.", page.now())
            at.db.playerCastbar.at = "free"
            page.refresh()
            local own = at.shown[#at.shown]
            assert.equals(false, own == bar)
            assert.equals(285, own:GetWidth())
            local _, _, _, bottom = place(at.samples.player.f)
            local _, _, above = place(own)
            assert.truthy(above > bottom)
            at.db.playerCastbar.at = "above"
            page.refresh()
            assert.equals(false, own:IsShown())
            assert.equals("The bar is above your frame.", page.now())
            assert.same({}, at.seen)
        end)

        it("leaves the target out when it is off, and never touches a frame of the game", function()
            local _, at, bar = real(nil, { target = false })
            assert.equals(false, at.samples.target.frame:IsShown())
            assert.equals(285, bar:GetWidth())
            for _, frame in ipairs({ at.player, at.other, at.bar }) do
                assert.equals(1, frame:GetScale())
            end
            assert.same({ "TOPLEFT player TOPRIGHT 0.33 0.00" }, at.points())
        end)

        it("plays a cast, and starts it again", function()
            local _, at, bar = real({ rank = "short", target = true, latency = true, icon = true })
            withHolder(at)
            assert.equals("Frostbolt R3 > Defias Pillager", bar.text:GetText())
            assert.equals(true, bar.icon:IsShown())
            assert.equals("2.5", bar.time:GetText())
            tick(at, 1)
            near(0.4, bar.bar:GetValue())
            assert.equals("1.5", bar.time:GetText())
            tick(at, 1.6)
            near(1, bar.bar:GetValue())
            tick(at, 0.9)
            assert.truthy(bar.bar:GetValue() < 0.2)
            assert.same({}, at.seen)
        end)

        it("shows a larger icon as it is in the game, and leaves room for it", function()
            local page, at, bar = real({ icon = true })
            local tall = page.tall
            page.click("Spell icon size", "200%")
            page.refresh()
            assert.equals(51, bar.icon:GetWidth())
            assert.equals(false, bar.icon:GetParent() == bar)
            assert.truthy(page.tall > tall)
            local _, _, top = place(bar)
            assert.truthy(top - select(5, bar.icon:GetPoint(1)) * bar:GetScale() >= 2) -- inside the picture
            page.click("Spell icon size", "Normal")
            page.refresh()
            assert.equals(25, bar.icon:GetWidth())
            assert.equals(tall, page.tall)
            assert.same({}, at.seen)
        end)

        it("shows the shape and the border as they are in the game", function()
            local page, at, bar = real({ icon = true })
            page.click("Spell icon shape", "Circle")
            page.refresh()
            assert.equals(25, bar.icon:GetWidth())
            assert.equals(1, bar.icon:GetNumMaskTextures())
            page.click("Border around the spell icon")
            page.refresh()
            assert.equals(21, bar.icon:GetWidth())
            page.click("Undo the last change")
            page.click("Spell icon shape", "Square")
            page.refresh()
            assert.equals(0, bar.icon:GetNumMaskTextures())
            assert.equals(25, bar.icon:GetWidth())
            assert.same({}, at.seen)
        end)

        it("shows the larger icon of a bar above the frame and of one on its own", function()
            for _, where in ipairs({ "above", "free" }) do
                local page, at, bar = real(nil, { at = where, showIcon = true })
                local tall = page.tall
                page.click("Spell icon size", "150%")
                page.refresh()
                assert.equals(37, bar.icon:GetWidth())
                assert.truthy(page.tall > tall)
                assert.same({}, at.seen)
            end
        end)

        it("goes on from where the cast was when the page is drawn again", function()
            local page, at, bar = real()
            withHolder(at)
            tick(at, 1)
            page.refresh()
            near(0.4, bar.bar:GetValue())
        end)

        it("empties the bar for a channel, which has the ticks", function()
            local page, at, bar = real()
            withHolder(at)
            at.db.casts.channelTicks = true
            page.refresh()
            assert.equals("Arcane Missiles", bar.text:GetText())
            tick(at, 1)
            near(0.8, bar.bar:GetValue())
        end)

        it("interrupts the cast at once when that is switched on, and then every second one", function()
            local page, at, bar = real({ latency = true })
            withHolder(at)
            at.ns.Set("castBar.kicker", true)
            page.refresh()
            assert.truthy(string.find(page.now(), "Every second cast is interrupted", 1, true))
            tick(at, 1.6)
            assert.equals("Interrupted by Defias Magician", bar.text:GetText())
            assert.equals("", bar.time:GetText())
            tick(at, 2.1)
            assert.equals("Frostbolt", bar.text:GetText())
            assert.equals(nil, bar.holding)
            tick(at, 2)
            assert.equals("Frostbolt", bar.text:GetText())
        end)

        it("draws plain shapes when DaylightUI's own fail, and tells the error once", function()
            local page, at = open(nil, { real = true })
            at.breaks = true
            page.refresh()
            page.refresh()
            assert.equals(1, #at.seen)
            assert.truthy(string.find(at.seen[1], "another DaylightUI", 1, true))
            assert.equals("The bar starts where the frames start.", page.now())
            assert.truthy(page.tall > 40)
        end)

        it("stops an error in the cast, not the page", function()
            local page, at = real()
            withHolder(at)
            at.CB.WriteTime = function()
                error("no clock")
            end
            tick(at, 1)
            assert.equals(1, #at.seen)
            assert.equals("The bar starts where the frames start.", page.now())
        end)
    end)

    it("grays out the place and the icon elsewhere, and sets it with a click", function()
        local page, at = open(nil, { at = "below" })
        assert.truthy(string.find(page.why(), "not between the frames", 1, true))
        assert.equals(false, page.tile("Between the frames", "Bottom"):IsEnabled())
        assert.equals(true, page.tile("Spell rank", "Off"):IsEnabled())
        page.click("Your cast bar is not between the frames")
        assert.equals("middle", at.db.playerCastbar.at)
        assert.equals(nil, page.why())
        assert.equals(true, page.tile("Between the frames", "Bottom"):IsEnabled())
        assert.equals(nil, page.row("Your cast bar is not between the frames"))
    end)

    it("turns the icon on with a click on a size, wherever the bar is", function()
        local page, at = open()
        local OFF = "Your cast bar shows no spell icon now. Pick a size or a shape to turn it on."
        local function usable()
            return page.tile("Spell icon size", "150%"):IsEnabled()
        end
        assert.equals(nil, page.checked("Spell icon size"))
        assert.equals(true, usable())
        assert.truthy(page.row(OFF))
        local tall = page.stage:GetHeight()
        page.click("Spell icon size", "150%")
        assert.equals(1.5, at.ns.Get("castBar.iconSize"))
        assert.equals(true, at.ns.Get("castBar.icon"))
        assert.truthy(at.db.playerCastbar.showIcon ~= true) -- not needed there, so left alone
        assert.equals("150%", page.checked("Spell icon size"))
        assert.equals(nil, page.row(OFF))
        page.refresh()
        assert.truthy(page.stage:GetHeight() > tall) -- the plain drawing makes room too
        page.click("Undo the last change") -- one click, both back
        assert.equals(1, at.ns.Get("castBar.iconSize"))
        assert.equals(false, at.ns.Get("castBar.icon"))
        page.refresh()
        assert.equals(tall, page.stage:GetHeight())

        -- Above your frame the icon is DaylightUI's.
        at.db.playerCastbar.at = "above"
        page.refresh()
        assert.equals(nil, page.checked("Spell icon size"))
        page.click("Spell icon size", "200%")
        assert.equals(true, at.db.playerCastbar.showIcon)
        assert.equals("200%", page.checked("Spell icon size"))
        at.db.playerCastbar.at = "middle" -- it is there too when the bar moves
        page.refresh()
        assert.equals("200%", page.checked("Spell icon size"))

        at.db.playerCastbar.at = "below" -- no icon is possible there
        page.refresh()
        assert.equals(false, usable())
        assert.equals(nil, page.row(OFF))
        assert.same({}, at.seen)
    end)

    it("picks a shape and a border, and turns the icon on with them, in one Undo", function()
        local SHAPE, BORDER = "Spell icon shape", "Border around the spell icon"
        local page, at = open()
        local function saved()
            page.refresh()
            return at.ns.Get("castBar.iconShape"), at.ns.Get("castBar.iconBorder"), at.ns.Get("castBar.icon")
        end
        local function is(...)
            assert.same({ ... }, { saved() })
        end
        assert.equals(nil, page.checked(SHAPE))
        page.click(SHAPE, "Circle")
        is("round", "auto", true)
        assert.equals("Circle", page.checked(SHAPE))
        page.click("Undo the last change")
        is("square", "auto", false)
        page.click(SHAPE, "Square") -- the shape it has: the icon comes all the same
        is("square", "auto", true)
        page.click("Undo the last change")
        is("square", "auto", false)
        page.click(BORDER)
        is("square", "on", true)
        page.click(BORDER)
        is("square", "off", true)
        page.click("Undo the last change")
        is("square", "on", true)

        at.db.playerCastbar.at = "above" -- the icon there is DaylightUI's
        page.refresh()
        page.click(SHAPE, "Circle")
        assert.equals(true, at.db.playerCastbar.showIcon)
        page.click("Undo the last change")
        assert.truthy(at.db.playerCastbar.showIcon ~= true)
        page.click(BORDER) -- it was on, but there was no icon to see it on
        assert.equals(true, at.db.playerCastbar.showIcon)
        is("square", "on", true)

        at.db.playerCastbar.at = "below"
        page.refresh()
        assert.equals(false, page.tile(SHAPE, "Circle"):IsEnabled())
        page.click(BORDER)
        is("square", "on", true)
        assert.same({}, at.seen)
    end)

    it("has the border of a larger icon on until you touch it", function()
        local page, at = open({ icon = true, iconSize = 1.5 })
        page.click("Border around the spell icon")
        assert.equals("off", at.ns.Get("castBar.iconBorder"))
        at.ns.ResetCastBar()
        at.session:flush()
        assert.equals("auto", at.ns.Get("castBar.iconBorder"))
        assert.equals(0, at.ours())
    end)

    it("takes the border off without touching the switch of the icon between the frames", function()
        local page, at = open({ iconSize = 1.5 }, { at = "above", showIcon = true })
        page.click("Border around the spell icon")
        assert.equals("off", at.ns.Get("castBar.iconBorder"))
        assert.equals(false, at.ns.Get("castBar.icon"))
    end)

    it("starts the fill of the plain drawing past a round icon, as in the game", function()
        local page = open({ icon = true })
        local function room()
            page.refresh()
            for _, texture in ipairs(page.stage.testTextures) do -- the fill: the first as tall as the bar on its layer
                if texture:IsShown() and texture:GetDrawLayer() == "BORDER" and texture:GetHeight() == 27 then
                    return texture:GetWidth()
                end
            end
        end
        local plain = room()
        page.click("Spell icon shape", "Circle")
        near(plain - (0.21 * 27 + 1 + 25) * 0.6, room())
    end)

    it("cuts the icon of the plain drawing round, and back", function()
        local page, at = open({ icon = true })
        local function cuts()
            page.refresh()
            local count = 0
            for _, texture in ipairs(page.stage.testTextures) do
                count = count + (texture:IsShown() and texture:GetNumMaskTextures() or 0)
            end
            return count
        end
        assert.equals(0, cuts())
        page.click("Spell icon shape", "Circle")
        assert.equals(1, cuts())
        page.click("Border around the spell icon")
        assert.equals(3, cuts())
        page.click("Spell icon shape", "Square")
        assert.equals(0, cuts())
        assert.same({}, at.seen)
    end)

    it("grays out everything while DaylightUI's cast bar is off", function()
        local page, at = open(nil, { enabled = false, at = "below" })
        assert.equals(false, page.tile("Spell rank", "Off"):IsEnabled())
        assert.equals(nil, page.row("Your cast bar is not between the frames")) -- one thing at a time
        page.fix()
        assert.equals(true, at.db.playerCastbar.enabled)
        assert.truthy(page.row("Your cast bar is not between the frames"))
    end)

    it("says when the spell name or Show interrupts keeps something away", function()
        local page, at = open(nil, { spell = false, flash = false })
        assert.equals(false, page.tile("Spell rank", "Off"):IsEnabled())
        page.click("The spell name is off in DaylightUI")
        assert.equals(true, at.db.playerCastbar.spell.show)
        page.click("Show interrupts is off in DaylightUI")
        assert.equals(true, at.db.casts.flash)
    end)

    it("says so without Unit Frames, without our internals and after an error", function()
        assert.truthy(string.find(open(nil, { off = true }).why(), "Unit Frames is off", 1, true))
        assert.truthy(string.find(open(nil, { no = "Middle" }).why(), "not one we know", 1, true))
        local page, at = open()
        at.ns.castBarError = "x"
        assert.truthy(string.find(page.why(), "An error in Lustre", 1, true))
        assert.equals(nil, page.row("Latency zone"))
    end)

    describe("for Look by school", function()
        local BELOW = { "School", "Decoration of this school", "Color of this school", "Strength of all decorations" }

        it("shows its rows only while it is on, with the schools of the class first", function()
            local page, at = open(nil, { class = "WARLOCK" })
            for _, label in ipairs(BELOW) do
                assert.equals(nil, page.row(label))
            end
            page.click("Look by school")
            at.session:flush()
            assert.equals(true, at.ns.Get("castSchool.on"))
            assert.equals(1, at.ours())
            for _, label in ipairs(BELOW) do
                assert.is_true(page.row(label) ~= nil, label)
            end
            assert.same({ "Shadow", "Fire", "Frost", "Arcane", "Holy", "Nature", "Physical" }, page.tiles("School"))
            assert.equals("Shadow", page.checked("School"))
            assert.truthy(string.find(page.now(), "The spell is of the school Shadow.", 1, true))
            page.click("Undo the last change")
            at.session:flush()
            assert.equals(false, at.ns.Get("castSchool.on"))
            assert.equals(0, at.ours())
            assert.equals(nil, page.row("School"))
            assert.same({}, at.seen)
        end)

        it("changes the color and the decoration of the school in the example, with Undo", function()
            local page, at = open(nil, { class = "MAGE", school = { on = true } })
            page.click("School", "Frost")
            assert.equals("Lustre's own", page.checked("Color of this school"))
            page.click("V2 colors", at.ns.Palette.families[1].label)
            local word = at.ns.Get("castSchool.frost.color")
            assert.truthy(string.find(word, "^color:"))
            assert.equals("school", at.ns.Get("castSchool.fire.color"))
            page.click("Undo the last change")
            assert.equals("school", at.ns.Get("castSchool.frost.color"))
            page.click("Invert gradient")
            assert.equals("school:invert", at.ns.Get("castSchool.frost.color"))
            page.click("Decoration of this school")
            assert.equals(false, at.ns.Get("castSchool.frost.art"))
            assert.equals(true, at.ns.Get("castSchool.fire.art"))
            page.click("Strength of all decorations", "55%")
            assert.equals(0.55, at.ns.Get("castSchool.amount"))
            assert.equals("55%", page.checked("Strength of all decorations"))
            page.click("Undo the last change")
            assert.equals(1, at.ns.Get("castSchool.amount"))
            at.ns.ResetCastBar()
            assert.equals(false, at.ns.Get("castSchool.on"))
            assert.equals("school", at.ns.Get("castSchool.frost.color"))
            assert.equals(true, at.ns.Get("castSchool.frost.art"))
            assert.same({}, at.seen)
        end)

        it("has Fel fire for warlocks, on the Fire school", function()
            local page, at = open(nil, { class = "WARLOCK", school = { on = true } })
            assert.equals(nil, page.row("Fel fire"))
            page.click("School", "Fire")
            page.click("Fel fire")
            assert.equals(true, at.ns.Get("castSchool.fel"))
            page = open(nil, { class = "MAGE", school = { on = true } })
            assert.equals("Fire", page.checked("School"))
            assert.equals(nil, page.row("Fel fire"))
        end)

        it("says what stops it", function()
            local page = open(nil, { enabled = false, school = { on = true } })
            assert.is_true(page.row("School") ~= nil)
            local page2, at = open(nil, { school = { on = true } })
            at.ns.castSchoolError = "x"
            page2.refresh()
            assert.equals(nil, page2.row("School"))
            page = open(nil, { off = true, school = { on = true } })
            assert.equals(nil, page.row("School"))
        end)

        it("keeps its words apart at every width", function()
            local page, at = open(nil, { class = "WARLOCK", school = { on = true } })
            page.click("School", "Fire")
            for _, width in ipairs({ 500, 640, 798, 1400 }) do
                page.resize(width, 204)
            end
            assert.same({}, at.seen)
        end)

        describe("in the example with DaylightUI's own frames", function()
            local function real(school, opts)
                opts = opts or {}
                opts.real, opts.school, opts.tf = true, school or { on = true }, { left = 487, bottom = 200 }
                opts.class = opts.class or "MAGE"
                local at = boot(opts.saved, opts)
                local arts = {}
                local new = at.ns.CastArt.New
                at.ns.CastArt.New = function(host)
                    arts[#arts + 1] = new(host)
                    return arts[#arts]
                end
                at.art = function()
                    for _, art in ipairs(arts) do
                        if art.now and art.frame:IsVisible() then
                            return art.now.id, art.now.share
                        end
                    end
                end
                at.tick = function(seconds)
                    local holder = at.samples.player.frame:GetParent()
                    for _ = 1, math.floor(seconds / 0.05 + 0.5) do
                        holder:GetScript("OnUpdate")(holder, 0.05)
                    end
                end
                return Pages.open(at.session, at.dui, "Lustre.castbar"),
                    at,
                    function()
                        return at.shown[#at.shown]
                    end
            end

            it("plays a cast of a school at the click on it, from the start", function()
                local page, at, bar = real()
                page.click("School", "Frost")
                assert.equals("Frostbolt", bar().text:GetText())
                assert.equals("icon116", bar().icon:GetTexture())
                assert.equals("frost", at.art())
                at.tick(1)
                near(0.4, bar().bar:GetValue())
                near(0.4, select(2, at.art()))
                page.refresh()
                near(0.4, bar().bar:GetValue())
                page.click("School", "Frost")
                near(0, bar().bar:GetValue())
                page.click("School", "Arcane")
                assert.equals("Arcane Missiles", bar().text:GetText())
                at.tick(1)
                near(0.8, bar().bar:GetValue()) -- a channel runs out
                near(0.8, select(2, at.art()))
                assert.same({}, at.seen)
            end)

            it("shows both looks of nature, one after the other", function()
                local page, at, bar = real()
                page.click("School", "Nature")
                assert.equals("Wrath", bar().text:GetText())
                assert.equals("nature", at.art())
                at.tick(3.4)
                assert.equals("Lightning Bolt", bar().text:GetText())
                assert.equals("lightning", at.art())
            end)

            it("takes the decoration away at an interrupt, with its switch, and with the whole look", function()
                local page, at, bar = real(nil, { saved = { kicker = true } })
                page.click("School", "Fire")
                assert.equals("fire", at.art())
                at.tick(1.6)
                assert.equals("Interrupted by Defias Magician", bar().text:GetText())
                assert.equals(nil, at.art())
                at.tick(2.1)
                assert.equals("fire", at.art())
                page.click("Decoration of this school")
                assert.equals(nil, at.art())
                page.click("Decoration of this school")
                assert.equals("fire", at.art())
                local tall = page.tall
                page.click("Look by school")
                assert.equals(nil, at.art())
                assert.equals("Frostbolt", bar().text:GetText())
                assert.truthy(page.tall <= tall)
                assert.same({}, at.seen)
            end)

            it("works wherever the bar is", function()
                for _, where in ipairs({ "below", "above", "free", "middle" }) do
                    local page, at = real(nil, { at = where })
                    page.click("School", "Fire")
                    assert.equals("fire", at.art())
                    assert.same({}, at.seen)
                end
            end)
        end)
    end)

    it("opens DaylightUI's own switches", function()
        local page, at = open()
        page.click("Channel ticks")
        assert.equals("UnitFrames.castbars", at.fake.opened.page)
        assert.equals("casts.channelTicks", at.fake.opened.setting)
    end)

    it("resets to DaylightUI's own", function()
        local page, at = open({ align = "bottom", rank = "full", latency = true })
        at.ns.ResetCastBar()
        at.session:flush()
        page.refresh()
        assert.equals("top", at.ns.Get("castBar.align"))
        assert.equals(0, at.ours())
        assert.same(TOP, at.points())
    end)
end)
