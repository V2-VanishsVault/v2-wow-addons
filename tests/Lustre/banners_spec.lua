-- DaylightUI's banners in our styles and its scenes (Banners/): that nothing of ours is there until something is picked,
-- that ours takes the place of theirs and always gives it back, what happens with secret texts, missing pieces, errors
-- and fights, and the page. How it looks is judged on the sheet of scripts/banner-textures.ts and in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")

local PART = { level = "LevelUp", zone = "ZoneTitle", rep = "RepBanner" }
local NAME = { level = "DaylightUILevelUp", zone = "DaylightUIZoneTitle", rep = "DaylightUIRepBanner" }
local STYLES = { "scroll", "runes", "ribbon", "standard", "wings", "crystals" }

-- DaylightUI's Quality of Life with its three banners and its scenes, as far as we follow them.
local function qualityOfLife(it)
    local env, qol = it.env, {}
    local function banner(id, keys)
        local holder = env.CreateFrame("Frame", NAME[id] .. "Holder", env.UIParent)
        local f = env.CreateFrame("Frame", NAME[id], holder)
        for _, key in ipairs(keys) do
            f[key] = f:CreateFontString()
            f[key]:SetFont("Fonts\\Theirs.ttf", 20, "OUTLINE")
        end
        f:Hide()
        env[NAME[id]], env[NAME[id] .. "Holder"] = f, holder
        it[id], it[id .. "Holder"] = f, holder
        return f
    end
    local level = banner("level", { "label", "new", "gains", "talents" })
    local zone = banner("zone", { "name", "sub", "pvp" })
    local rep = banner("rep", { "standing", "faction" })
    rep.bar = env.CreateFrame("StatusBar", nil, rep)
    rep.bar:SetMinMaxValues(0, 1)
    rep.bar:SetValue(0)

    qol.LevelUp = { HOLD = 6.6 }
    function qol.LevelUp.Play(number, gains)
        if type(number) ~= "number" or Harness.isSecret(number) then
            return
        end
        level.gains:SetText(gains or "+18 Health")
        level.talents:SetText("")
        level:Show()
    end
    function qol.LevelUp.Preview()
        qol.LevelUp.Play(20)
    end
    qol.ZoneTitle = { HOLD = 2.5, SUB_HOLD = 1.5 }
    function qol.ZoneTitle.Play(name, sub, pvp)
        zone.name:SetText("|cffffffff" .. name .. "|r")
        zone.sub:SetText(sub or "")
        zone.pvp:SetText(pvp or "")
        zone:Show()
    end
    function qol.ZoneTitle.Sub(sub)
        if not zone:IsShown() then
            zone.name:SetText("")
            zone:Show()
        end
        zone.sub:SetText(sub)
    end
    function qol.ZoneTitle.Stop() end
    function qol.ZoneTitle.Preview()
        qol.ZoneTitle.Play("Duskwood", "Darkshire", "Contested")
    end
    qol.RepBanner = { HOLD = 2.5 }
    function qol.RepBanner.StandingName()
        return "Honored"
    end
    function qol.RepBanner.Stop() end
    function qol.RepBanner.Preview()
        rep.standing:SetText(qol.RepBanner.StandingName(6))
        rep.faction:SetText("Timbermaw Hold")
        rep:Show()
    end

    -- The scenes: frames made when first needed.
    local function scene(name)
        if not env[name] then
            env[name] = env.CreateFrame("Frame", name, env.UIParent)
            env[name]:SetSize(1600, 900)
            env[name]:SetFrameStrata("BACKGROUND")
            env[name]:SetFrameLevel(0)
            local f = env[name]
            if name == "DaylightUICampfire" then
                f.mark = env.CreateFrame("Frame", nil, f)
                f.words = {}
                for i = 1, 3 do
                    f.words[i] = { fs = f:CreateFontString() }
                end
                for _, key in ipairs({ "count", "bagTime", "bagLabel" }) do
                    f[key] = f:CreateFontString()
                end
            else
                f.tide, f.bobber = f:CreateTexture(), f:CreateTexture()
                f.tide:SetWidth(1600 * 1.1)
                f.countBox = env.CreateFrame("Frame", nil, f)
            end
            if it.odd then
                it.odd(f, name)
            end
        end
        env[name]:Show()
    end
    local Scene, Campfire = { state = "idle" }, { state = "idle" }
    function Scene.Cast()
        Scene.state = "line"
        scene("DaylightUIFishScene")
    end
    function Scene.Craft()
        Scene.state = "line"
        scene("DaylightUIFishScene")
    end
    function Scene.Wake(snap)
        Scene.state = "idle"
        if snap and env.DaylightUIFishScene then
            env.DaylightUIFishScene:Hide()
        end
    end
    function Scene.LineIn()
        Scene.state = "waiting"
    end
    function Scene.Caught() end
    function Scene.Preview()
        Scene.Cast()
    end
    function Scene.PreviewCraft(name)
        Scene.Craft(name)
    end
    function Campfire.Preview()
        Campfire.state = "sitting"
        scene("DaylightUICampfire")
        it.dui.fake.fire("CampfireShown", true)
    end
    function Campfire.Rested() end
    function Campfire.BagStart()
        scene("DaylightUICampfire")
    end
    function Campfire.Wake()
        Campfire.state = "idle"
    end
    qol.Fishing, qol.Campfire = { Scene = Scene }, Campfire
    return qol
end

-- saved = settings of ours; change(qol, it) = another DaylightUI than we know. Answers { session, world, env, fake, ns,
-- qol, seen } and its frames: level, levelHolder and so on.
local function boot(saved, change)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, frames = {} }
    world.now = 100
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    local dui = Daylight.install(session, { saved = { Lustre = saved } })
    it.dui, it.fake = dui, dui.fake
    it.qol = qualityOfLife(it)
    dui.fake.addScope("QoL", { levelUp = true, zoneTitle = true, repBanner = true })
    if not dui:GetModule("QoL") then
        dui.fake.modules.QoL = { name = "QoL", options = { pages = {} } }
    end
    dui:GetModule("QoL").ns = it.qol
    if change then
        change(it.qol, it)
    end
    local create = env.CreateFrame
    env.CreateFrame = function(...)
        local frame = create(...)
        it.frames[#it.frames + 1] = frame
        return frame
    end
    it.ns = session:load("Lustre")
    dui.fake.login()
    session:flush()

    -- Our banner on the screen, or nil.
    function it.ours()
        for _, frame in ipairs(it.frames) do
            if frame:GetParent() == env.UIParent and frame:GetFrameStrata() == "HIGH" and frame:IsShown() then
                return frame
            end
        end
    end
    local function count(tables)
        local n = 0
        for _, handle in ipairs(dui.fake.hooks) do
            for _, tbl in ipairs(tables) do
                n = n + (not handle.dead and handle.tbl == tbl and 1 or 0)
            end
        end
        return n
    end
    function it.hooks()
        return count({ it.qol.LevelUp, it.qol.ZoneTitle, it.qol.RepBanner })
    end
    function it.sceneHooks()
        return count({ it.qol.Fishing.Scene, it.qol.Campfire })
    end
    return it
end

local function styled(id, style, more)
    local set = { style = style or "scroll" }
    for key, value in pairs(more or {}) do
        set[key] = value
    end
    return { banners = { [id] = set } }
end

-- Each banner as DaylightUI plays it.
local PLAY = {
    level = function(it)
        it.qol.LevelUp.Play(42)
    end,
    zone = function(it)
        it.qol.ZoneTitle.Play("Duskwood", "Darkshire", "Contested")
    end,
    rep = function(it)
        it.qol.RepBanner.Preview()
        local timers = it.world.timers -- the one frame ours comes later
        it.world.timers = {}
        for _, fn in ipairs(timers) do
            fn()
        end
    end,
}

-- The texts a frame of ours shows. The stubs keep a list of all.
local function lines(it, id)
    local out = {}
    for key, text in pairs(it.shown[id].lines) do
        if text.GetText and text:IsShown() then
            out[key] = text:GetText()
        end
    end
    return out
end

-- Remembers the banners the styles make.
local function follow(it)
    it.shown = {}
    local new = it.ns.BannerStyles.New
    it.ns.BannerStyles.New = function(parent, kind, style)
        local o = new(parent, kind, style)
        it.shown[kind] = o
        return o
    end
    return it
end

describe("the banners", function()
    it("are DaylightUI's own until a style is picked: no hook, no frame of ours", function()
        local it = boot()
        assert.equals(0, it.hooks())
        for id, play in pairs(PLAY) do
            play(it)
            assert.equals(1, it[id .. "Holder"]:GetAlpha())
        end
        assert.is_nil(it.ours())
        assert.equals(0, #it.seen)
    end)

    for id, play in pairs(PLAY) do
        for _, style in ipairs(STYLES) do
            it("plays " .. style .. " over DaylightUI's " .. id .. " and gives the place back", function()
                local it = follow(boot(styled(id, style, { size = 1.2 })))
                it[id .. "Holder"]:SetScale(1.5)
                play(it)
                local ours = it.ours()
                assert.truthy(ours)
                assert.equals(0, it[id .. "Holder"]:GetAlpha())
                assert.near(1.8, ours:GetScale(), 0.001)
                assert.equals(it[id .. "Holder"], select(2, ours:GetPoint(1)))
                assert.falsy(ours:IsMouseEnabled())
                it[id]:Hide() -- DaylightUI is done with it
                assert.equals(1, it[id .. "Holder"]:GetAlpha())
                it.shown[id].out:Finish()
                assert.is_nil(it.ours())
                assert.equals(0, #it.seen)
            end)
        end
    end

    it("says what DaylightUI's says", function()
        local it = follow(boot(styled("zone")))
        PLAY.zone(it)
        assert.same({ name = "Duskwood", sub = "Darkshire", pvp = "Contested" }, lines(it, "zone"))
        it.qol.ZoneTitle.Sub("Raven Hill")
        assert.equals("Raven Hill", lines(it, "zone").sub)
        it.zone:Hide()
        it.qol.ZoneTitle.Sub("Tranquil Gardens")
        assert.same({ name = "Tranquil Gardens" }, { name = lines(it, "zone").name })
        assert.equals(0, #it.seen)

        it = follow(boot(styled("level")))
        PLAY.level(it)
        assert.equals("42", lines(it, "level").number)
        assert.equals("+18 Health", lines(it, "level").gains)
        assert.is_nil(lines(it, "level").talents)
    end)

    it("follows the bar of a reputation, which may be secret", function()
        local it = follow(boot(styled("rep")))
        PLAY.rep(it)
        local bar = it.shown.rep.lines.bar
        for _, fn in ipairs(it.rep.bar._hooks.OnValueChanged) do
            fn(it.rep.bar, 0.5)
            assert.equals(0.5, bar:GetValue())
            fn(it.rep.bar, Harness.secret(0.7))
        end
        assert.truthy(Harness.isSecret(bar:GetValue()))
        assert.equals(0, #it.seen)
    end)

    it("hands secret texts to the setters and does not look at them", function()
        for _, style in ipairs(STYLES) do
            local it = follow(boot(styled("zone", style)))
            it.zone.sub.GetText = function()
                return Harness.secret("Darkshire")
            end
            it.zone.pvp.GetTextColor = function()
                return Harness.secret(1), Harness.secret(0), Harness.secret(0)
            end
            PLAY.zone(it)
            assert.same({}, it.seen)
            assert.truthy(it.ours())
            assert.equals(0, #it.seen)
        end
    end)

    it("leaves a secret level to DaylightUI", function()
        local it = boot(styled("level"))
        it.level:Show()
        it.qol.LevelUp.Play(Harness.secret(42))
        assert.is_nil(it.ours())
        assert.equals(1, it.levelHolder:GetAlpha())
        assert.equals(0, #it.seen)
    end)

    it("keeps DaylightUI's when a piece or a function of it is missing", function()
        local it = boot(styled("level"), function(_, self)
            self.level.talents = { SetText = function() end } -- no text any more
        end)
        PLAY.level(it)
        assert.is_nil(it.ours())
        assert.equals(1, it.levelHolder:GetAlpha())
        assert.truthy(it.ns.Banners.Missing("level"))

        it = boot(styled("rep"), function(qol)
            qol.RepBanner.StandingName = nil
        end)
        assert.falsy(it.ns.Banners.Works("rep"))
        assert.equals(0, it.hooks())
        assert.equals(0, #it.seen)
    end)

    it("puts DaylightUI's back after an error, and tells the error handler", function()
        local it = boot(styled("zone"))
        it.ns.BannerKit.Enter = function()
            error("boom")
        end
        PLAY.zone(it)
        assert.equals(1, #it.seen)
        assert.equals(1, it.zoneHolder:GetAlpha())
        assert.equals(0, it.hooks())
        PLAY.zone(it)
        assert.equals(1, it.zoneHolder:GetAlpha())
        assert.is_nil(it.ours())
    end)

    it("does not wait for ever for DaylightUI to end one", function()
        local it = boot(styled("zone"))
        PLAY.zone(it)
        assert.equals(0, it.zoneHolder:GetAlpha())
        it.session:flush()
        assert.equals(1, it.zoneHolder:GetAlpha())
        assert.is_nil(it.ours())
    end)

    it("goes at once when it is switched off while it shows", function()
        local it = boot(styled("zone"))
        PLAY.zone(it)
        it.ns.Set("banners.zone.style", "daylight")
        assert.equals(1, it.zoneHolder:GetAlpha())
        assert.is_nil(it.ours())
        assert.equals(0, it.hooks())
        it.ns.Set("banners.zone.style", "ribbon")
        it.zone:Hide()
        PLAY.zone(it)
        assert.truthy(it.ours())
    end)

    it("does nothing for the unlock mode's sample, or when only the interface is hidden", function()
        local it = boot(styled("zone"))
        it.zone:Show() -- not through Play
        assert.is_nil(it.ours())
        PLAY.zone(it)
        it.env.UIParent:Hide()
        it.env.UIParent:Show()
        assert.equals(0, it.zoneHolder:GetAlpha()) -- theirs still plays
        it.zone:Hide()
        assert.equals(1, it.zoneHolder:GetAlpha())
    end)

    it("are there again, at rest, when the interface was hidden while they played", function()
        for id, play in pairs(PLAY) do
            local it = follow(boot(styled(id, "runes")))
            play(it)
            local o = it.shown[id]
            it.env.UIParent:Hide()
            assert.falsy(o.into.group:IsPlaying())
            it.env.UIParent:Show()
            assert.equals(0, it[id .. "Holder"]:GetAlpha()) -- theirs still plays, out of sight
            assert.equals(o.frame, it.ours()) -- so ours has to be there
            for piece, rest in pairs(o.rest) do
                assert.equals(rest, piece:GetAlpha())
            end
            for _, set in ipairs(o.loops) do
                assert.truthy(set.group:IsPlaying())
            end
            it[id]:Hide()
            o.out:Finish()
            assert.is_nil(it.ours())
            assert.equals(0, #it.seen)
        end
    end)

    it("stand still from the start when they begin while the interface is hidden", function()
        local it = follow(boot(styled("zone")))
        it.env.UIParent:Hide()
        PLAY.zone(it)
        it.env.UIParent:Show()
        assert.truthy(it.ours())
        assert.equals(1, it.shown.zone.words:GetAlpha())
        -- Done while the interface is hidden: nothing of it is left.
        it.env.UIParent:Hide()
        it.zone:Hide()
        it.env.UIParent:Show()
        assert.is_nil(it.ours())
        assert.equals(1, it.zoneHolder:GetAlpha())
    end)

    it("hurry when they show only shortly, however slow the player has them", function()
        for _, style in ipairs(STYLES) do
            local it = follow(boot(styled("zone", style, { speed = 0.5 })))
            it.qol.ZoneTitle.Sub("Tranquil Gardens") -- 0.2 + 1.5 + 0.3 seconds
            local o = it.shown.zone
            assert.truthy(o.comes + o.goes <= 1.6001, style)
            it = follow(boot(styled("level", style, { speed = 0.5 })))
            PLAY.level(it)
            assert.equals(0.5, it.shown.level.speed) -- there is time enough
        end
    end)

    it("do not come up when a level takes the place in the one frame a reputation waits", function()
        local it = boot(styled("rep"))
        it.qol.RepBanner.Preview()
        it.qol.RepBanner.Stop() -- theirs is fading now
        local timers = it.world.timers
        it.world.timers = {}
        for _, fn in ipairs(timers) do
            fn()
        end
        assert.is_nil(it.ours())
        assert.equals(1, it.repHolder:GetAlpha())
        it.rep:Hide()
        PLAY.rep(it) -- and the next one does
        assert.truthy(it.ours())
        assert.equals(0, #it.seen)
    end)

    it("follow each other in DaylightUI's order: one at a time, and all is given back", function()
        local it = follow(boot({
            banners = { level = { style = "crystals" }, zone = { style = "ribbon" }, rep = { style = "wings" } },
        }))
        -- As DaylightUI does: a level sends the zone away, and when it ends a waiting reputation plays, then another
        -- from within the end of the first.
        local waiting = 2
        local function nextRep()
            if waiting > 0 then
                waiting = waiting - 1
                it.qol.RepBanner.Preview()
            end
        end
        it.level:SetScript("OnHide", nextRep)
        it.rep:SetScript("OnHide", nextRep)
        PLAY.zone(it)
        -- The scripts above were set before ours hook on to them.
        it.qol.ZoneTitle.Stop()
        PLAY.level(it)
        assert.truthy(it.shown.zone.leaving)
        it.zone:Hide()
        it.shown.zone.out:Finish()
        assert.equals(1, it.zoneHolder:GetAlpha())
        assert.equals(it.shown.level.frame, it.ours())

        local function oneFrame()
            local timers = it.world.timers
            it.world.timers = {}
            for _, fn in ipairs(timers) do
                fn()
            end
        end
        it.level:Hide()
        assert.equals(1, it.levelHolder:GetAlpha())
        it.shown.level.out:Finish()
        it.world.timers = { it.world.timers[#it.world.timers] }
        oneFrame()
        assert.equals(it.shown.rep.frame, it.ours())
        it.rep:Hide() -- the second one shows from within this
        assert.truthy(it.rep:IsShown())
        assert.equals(0, it.repHolder:GetAlpha()) -- theirs does not peek out
        it.world.timers = { it.world.timers[#it.world.timers] }
        oneFrame()
        assert.equals(it.shown.rep.frame, it.ours())
        assert.falsy(it.shown.rep.leaving)
        it.rep:Hide()
        it.shown.rep.out:Finish()
        assert.is_nil(it.ours())
        assert.equals(1, it.repHolder:GetAlpha())
        assert.equals(0, #it.seen)
    end)

    it("keep a standing readable on a ribbon in the player's color", function()
        local it = follow(boot(styled("rep", "ribbon")))
        it.rep.standing:SetTextColor(0.35, 0.8, 0.45)
        PLAY.rep(it)
        local r, g, b = it.shown.rep.lines.standing:GetTextColor()
        assert.truthy(0.299 * r + 0.587 * g + 0.114 * b > 0.75)
        assert.truthy(g > r and g > b) -- still green
    end)

    it("stands still with motion effects off", function()
        local it = follow(boot(styled("zone")))
        it.dui.API.MotionOn = function()
            return false
        end
        it.ns.API.MotionOn = it.dui.API.MotionOn
        PLAY.zone(it)
        assert.truthy(it.ours())
        assert.falsy(it.shown.zone.into.group:IsPlaying())
        it.zone:Hide()
        assert.is_nil(it.ours())
    end)

    it("plays in a fight as well: nothing of it is protected", function()
        local it = boot(styled("zone"))
        it.world.combat = true
        PLAY.zone(it)
        assert.truthy(it.ours())
        assert.falsy(it.ours():IsProtected())
        assert.equals(0, #it.seen)
    end)

    it("have an animation that brings in each piece that rests on the screen", function()
        local it = boot()
        for id in pairs(PART) do
            for _, style in ipairs(STYLES) do
                local o = it.ns.BannerStyles.New(it.env.UIParent, id, style)
                for piece, rest in pairs(o.rest) do
                    -- A light that only runs over waits beside the piece that masks it.
                    local waits = rest == 0
                        or piece ~= o.words and string.find(piece:GetTexture() or "", "sheen", 1, true)
                    local comes, goes = waits, waits
                    for _, one in ipairs(o.into.list) do
                        comes = comes or one.anim._target == it.ns.BannerKit.Veil(o, piece) and one.anim._to == rest
                    end
                    for _, one in ipairs(o.away.list) do
                        goes = goes or one.anim._target == it.ns.BannerKit.Veil(o, piece) and one.anim._to == 0
                    end
                    assert.truthy(comes, id .. " " .. style .. ": a piece never appears")
                    assert.truthy(goes, id .. " " .. style .. ": a piece never goes")
                end
            end
        end
    end)
end)

-- In the game, making a texture stronger or fainter takes its gradient away: SetAlpha on it, or an Alpha animation that
-- plays on it. The owner saw a gray ribbon and gray engravings. Here the stubs do the same to our banners.
local function likeTheGame(o)
    for piece in pairs(o.rest) do
        if piece ~= o.words then
            local set = piece.SetAlpha
            piece.SetAlpha = function(self, alpha)
                set(self, alpha)
                self._gradient = nil
            end
        end
    end
    for _, group in ipairs({ o.into, o.away }) do
        local play = group.group.Play
        group.group.Play = function(self, ...)
            for _, one in ipairs(group.list) do
                if one.anim._from ~= nil or one.anim._to ~= nil then
                    one.anim._target._gradient = nil
                end
            end
            return play(self, ...)
        end
    end
    return o
end

local AZURE, PAIR = "color:azure:60", "gradient:"
-- The colors on all pieces, as words to compare; and how many pieces have a gradient.
local function colors(o)
    local list, many = {}, 0
    for piece in pairs(o.rest) do
        if piece ~= o.words then
            local g = piece._gradient
            if g then
                many = many + 1
                for i = 2, 3 do
                    list[#list + 1] = string.format("%.3f %.3f %.3f", g[i][1], g[i][2], g[i][3])
                end
            end
        end
    end
    table.sort(list)
    return table.concat(list, ", "), many
end

describe("the colors of the banners", function()
    local GRADIENTS = { ribbon = 2, standard = 1, crystals = 2 }

    for id, play in pairs(PLAY) do
        for _, style in ipairs(STYLES) do
            it("stay on " .. style .. " of the " .. id .. " each time it plays, and change with the setting", function()
                local it = follow(boot(styled(id, style, { color = AZURE })))
                local pair = PAIR .. it.ns.GradientData.gradients[1].key
                local new = it.ns.BannerStyles.New
                it.ns.BannerStyles.New = function(...)
                    return likeTheGame(new(...))
                end
                local seen = {}
                for turn, color in ipairs({ AZURE, AZURE, pair, pair, AZURE }) do
                    it.ns.Set("banners." .. id .. ".color", color)
                    play(it)
                    local o = it.shown[id]
                    local now, many = colors(o)
                    assert.equals(GRADIENTS[style] or 0, many, "turn " .. turn)
                    seen[turn] = now
                    o.into.group:Finish()
                    assert.equals(now, (colors(o)))
                    it.ns.BannerKit.Leave(o, true)
                    assert.equals(now, (colors(o)))
                    it[id]:Hide()
                    it.ns.BannerKit.Hide(o)
                end
                assert.equals(seen[1], seen[2])
                assert.equals(seen[3], seen[4])
                assert.equals(seen[1], seen[5])
                if GRADIENTS[style] then
                    assert.falsy(seen[1] == seen[3])
                end
                assert.same({}, it.seen)
            end)
        end
    end

    it("never make a light flare up that waits for its moment", function()
        for _, style in ipairs(STYLES) do
            local it = follow(boot(styled("level", style)))
            PLAY.level(it)
            local o = it.shown.level
            it.ns.BannerKit.Enter(o, false)
            it.ns.BannerStyles.Look(o, { color = AZURE, opacity = 1, speed = 1 })
            for piece, rest in pairs(o.rest) do
                if piece._vertex and not o.veil[piece] then
                    assert.equals(rest, piece._vertex[4], style)
                end
            end
        end
    end)

    it("have the words above every piece", function()
        for _, style in ipairs(STYLES) do
            local it = follow(boot(styled("rep", style)))
            PLAY.rep(it)
            local o = it.shown.rep
            for piece in pairs(o.rest) do
                if piece ~= o.words then
                    assert.truthy(piece:GetParent():GetFrameLevel() < o.words:GetFrameLevel(), style)
                end
            end
        end
    end)
end)

-- A frame the game brings to the front, as large as a window and with the mouse, unless told otherwise.
local function openWindow(it, level, w, h, mouse)
    local window = it.env.CreateFrame("Frame", nil, it.env.UIParent)
    window:SetFrameStrata("MEDIUM")
    window:SetToplevel(true)
    window:SetFrameLevel(level)
    window:SetSize(w or 400, h or 500)
    window:EnableMouse(mouse ~= false)
    return window
end

describe("the scenes", function()
    -- With DaylightUI's own art.
    local function scenes(set)
        set = set or {}
        set.look = set.look or "daylight"
        return { scenes = set }
    end

    it("are DaylightUI's own until something is set", function()
        local it = boot(scenes())
        assert.equals(0, it.sceneHooks())
        it.qol.Fishing.Scene.Cast()
        assert.equals("BACKGROUND", it.env.DaylightUIFishScene:GetFrameStrata())
    end)

    it("lie at the height and strength picked, and go back", function()
        local it = boot(scenes({ height = "bars", strength = 0.5 }))
        it.qol.Fishing.Scene.Cast()
        local frame = it.env.DaylightUIFishScene
        assert.equals("MEDIUM", frame:GetFrameStrata())
        assert.equals(120, frame:GetFrameLevel())
        assert.equals(0.5, frame:GetAlpha())
        it.ns.Set("scenes.height", "windows")
        assert.equals(400, frame:GetFrameLevel())
        it.ns.Set("scenes.height", "back")
        assert.equals("BACKGROUND", frame:GetFrameStrata())
        it.ns.Set("scenes.strength", 1)
        assert.equals(0, frame:GetFrameLevel())
        assert.equals(1, frame:GetAlpha())
        assert.equals(0, it.sceneHooks())
        assert.equals(0, #it.seen)
    end)

    it("stay below a window that is open, and pass over frames that keep things secret", function()
        local it = boot(scenes({ height = "windows" }))
        local window = openWindow(it, 120)
        local odd = it.env.CreateFrame("Frame", nil, it.env.UIParent)
        odd.IsShown = function()
            return Harness.secret(true)
        end
        local closed = it.env.CreateFrame("Frame", nil, it.env.UIParent)
        closed._forbidden = true
        it.env.UIParent.GetChildren = function()
            return closed, odd, window
        end
        it.qol.Fishing.Scene.Craft("forge")
        assert.equals(118, it.env.DaylightUIFishScene:GetFrameLevel()) -- a moving layer lies one above it
        assert.equals(0, #it.seen)
    end)

    it("leave a frame alone that is protected, and never touch the shade at death", function()
        local it = boot(scenes({ height = "windows" }), function(_, it)
            local frame = it.env.CreateFrame("Frame", nil, it.env.UIParent)
            frame:SetFrameStrata("BACKGROUND")
            frame._protected = true
            it.env.DaylightUIFishScene = frame
            it.env.DaylightUILastLight = it.env.CreateFrame("Frame", nil, it.env.UIParent)
            it.env.DaylightUILastLight:SetFrameStrata("BACKGROUND")
        end)
        it.qol.Fishing.Scene.Cast()
        it.qol.Campfire.Preview()
        assert.equals("BACKGROUND", it.env.DaylightUIFishScene:GetFrameStrata())
        assert.equals("BACKGROUND", it.env.DaylightUILastLight:GetFrameStrata())
        assert.equals("MEDIUM", it.env.DaylightUICampfire:GetFrameStrata())
    end)

    -- The layers of ours on a frame of theirs that show.
    local function layers(it, name)
        local out = {}
        for _, frame in ipairs(it.frames) do
            if
                frame:GetParent() == it.env[name]
                and frame:IsShown()
                and frame ~= it.env[name].countBox
                and frame ~= it.env[name].mark
            then
                out[#out + 1] = frame
            end
        end
        return out
    end

    it("have layers of ours, each only in its own scene, that go with it", function()
        local it = boot(scenes({ extras = { sparks = true, embers = true, mist = true } }))
        it.qol.Fishing.Scene.Craft("brew")
        assert.equals(0, #layers(it, "DaylightUIFishScene"))
        it.qol.Fishing.Scene.Craft("forge")
        local layer = layers(it, "DaylightUIFishScene")[1]
        assert.truthy(layer)
        assert.falsy(layer:IsMouseEnabled())
        it.qol.Campfire.Preview()
        assert.equals(1, #layers(it, "DaylightUICampfire"))
        it.qol.Fishing.Scene.Wake(true) -- a fight
        assert.equals(0, #layers(it, "DaylightUIFishScene"))
        it.qol.Fishing.Scene.Craft("forge")
        assert.equals(1, #layers(it, "DaylightUIFishScene"))
        it.ns.Set("scenes.extras.sparks", false)
        assert.equals(0, #layers(it, "DaylightUIFishScene"))
        assert.equals(0, #it.seen)
    end)

    it("show every layer, and none with motion effects off", function()
        local extras = {}
        for _, extra in ipairs(boot().ns.Scenes.EXTRAS) do
            extras[extra.id] = true
        end
        local want = { water = 2, forge = 1, brew = 1, workshop = 1, sewing = 1 }
        for id, count in pairs(want) do
            local it = boot(scenes({ extras = extras }))
            assert.truthy(it.ns.Scenes.Preview(id))
            assert.equals(count, #layers(it, "DaylightUIFishScene"), id)
            assert.equals(0, #it.seen)
        end
        local it = boot(scenes({ extras = extras }))
        it.ns.API.MotionOn = function()
            return false
        end
        it.ns.Scenes.Preview("forge")
        assert.equals(0, #layers(it, "DaylightUIFishScene"))
    end)

    it("are as they were after an error", function()
        local it = boot(scenes({ height = "bars", strength = 0.4, extras = { sparks = true } }))
        it.qol.Fishing.Scene.Cast()
        it.ns.API.MotionOn = function()
            error("boom")
        end
        it.qol.Fishing.Scene.Craft("forge")
        local frame = it.env.DaylightUIFishScene
        assert.equals(1, #it.seen)
        assert.equals("BACKGROUND", frame:GetFrameStrata())
        assert.equals(1, frame:GetAlpha())
        assert.equals(0, it.sceneHooks())
    end)

    it("keep away from a DaylightUI without them", function()
        local it = boot(scenes({ height = "bars" }), function(qol)
            qol.Fishing.Scene = nil
        end)
        assert.falsy(it.ns.Scenes.Works())
        assert.falsy(it.ns.Scenes.Preview("forge"))
        assert.equals(0, #it.seen)
    end)
end)

describe("the photoreal scenes", function()
    local FISH, FIRE = "DaylightUIFishScene", "DaylightUICampfire"
    local function photo(set, change)
        return boot(set and { scenes = set }, change)
    end
    -- The frame that carries ours, when it shows.
    local function root(it, name)
        for _, frame in ipairs(it.frames) do
            if frame:GetParent() == it.env[name] and frame:IsShown() and frame:GetScript("OnUpdate") then
                return frame
            end
        end
    end
    local function run(it, name, seconds)
        for _ = 1, seconds * 20 do
            local frame = root(it, name)
            if frame then
                frame:GetScript("OnUpdate")(frame, 0.05)
            end
        end
    end
    local START = {
        water = function(it)
            it.qol.Fishing.Scene.Cast()
            return FISH
        end,
        campfire = function(it)
            it.qol.Campfire.Preview()
            return FIRE
        end,
    }
    for _, id in ipairs({ "forge", "brew", "workshop", "sewing" }) do
        START[id] = function(it)
            it.qol.Fishing.Scene.Craft(id, 1, 0, 1)
            return FISH
        end
    end

    for id, start in pairs(START) do
        it("play " .. id .. " over DaylightUI's, and give it back", function()
            local it = photo()
            local name = start(it)
            local frame, ours = it.env[name], root(it, name)
            assert.truthy(ours)
            assert.truthy(frame:IsShown()) -- never hidden, only not to be seen
            assert.equals(0, frame:GetAlpha())
            assert.equals(0, ours:GetAlpha())
            run(it, name, 3)
            assert.equals(1, ours:GetAlpha())
            local caught = it.qol.Fishing.Scene.Caught
            if name == FIRE then
                caught = it.qol.Campfire.Rested
            end
            caught()
            run(it, name, 3)
            if name == FIRE then
                it.qol.Campfire.Wake()
            else
                it.qol.Fishing.Scene.LineIn()
                run(it, name, 1)
                it.qol.Fishing.Scene.Wake()
            end
            run(it, name, 0.5)
            assert.truthy(ours:GetAlpha() > 0 and ours:GetAlpha() < 1)
            assert.equals(0, frame:GetAlpha())
            run(it, name, 1)
            assert.falsy(ours:IsShown())
            assert.equals(1, frame:GetAlpha())
            assert.equals("BACKGROUND", frame:GetFrameStrata())
            assert.equals(0, frame:GetFrameLevel())
            assert.equals(0, #it.seen)
        end)
    end

    it("keep DaylightUI's counts and words to be seen, and hide its bobber, as the lake has our float", function()
        local it = photo()
        local scene = it.qol.Fishing.Scene
        scene.Cast()
        local f = it.env[FISH]
        assert.falsy(f.bobber._ignoreParentAlpha)
        assert.truthy(f.countBox._ignoreParentAlpha)
        scene.Craft("forge", 1, 0, 1) -- there the bobber is DaylightUI's flat anvil
        assert.falsy(f.bobber._ignoreParentAlpha)
        assert.truthy(f.countBox._ignoreParentAlpha)
        scene.Wake(true)
        assert.falsy(f.countBox._ignoreParentAlpha)
        it.qol.Campfire.Preview()
        local fire = it.env[FIRE]
        for _, one in ipairs({ fire.mark, fire.count, fire.bagTime, fire.bagLabel, fire.words[2].fs }) do
            assert.truthy(one._ignoreParentAlpha)
        end
        it.qol.Campfire.Wake()
        run(it, FIRE, 2)
        assert.falsy(fire.words[2].fs._ignoreParentAlpha)
        assert.falsy(fire.mark._ignoreParentAlpha)
    end)

    it("keep DaylightUI's level between the lake and its front wave", function()
        local it = photo()
        it.qol.Fishing.Scene.Cast()
        local level, below, above = it.env[FISH]:GetFrameLevel(), 0, 0
        for _, frame in ipairs(it.frames) do
            local up = frame:GetParent()
            while up and up ~= it.env.UIParent do
                if up == root(it, FISH) then
                    assert.truthy(frame:GetFrameLevel() ~= level)
                    below = below + (frame:GetFrameLevel() < level and 1 or 0)
                    above = above + (frame:GetFrameLevel() > level and 1 or 0)
                end
                up = up:GetParent()
            end
        end
        assert.truthy(below > 3 and above > 2)
    end)

    it("move the water about 30 times a second, however fast the game draws", function()
        local it = photo()
        local pieces, moves, most, create = 0, 0, 0, it.env.CreateFrame
        it.env.CreateFrame = function(...)
            local frame = create(...)
            local texture = frame.CreateTexture
            frame.CreateTexture = function(...)
                local piece = texture(...)
                piece.SetTexCoord = function()
                    pieces = pieces + (piece.counted and 0 or 1)
                    piece.counted, moves = true, moves + 1
                end
                return piece
            end
            return frame
        end
        START.water(it)
        run(it, FISH, 1)
        moves = 0
        local ours = root(it, FISH)
        for _ = 1, 120 do
            local before = moves
            ours:GetScript("OnUpdate")(ours, 1 / 120)
            most = math.max(most, moves - before)
        end
        assert.truthy(pieces > 50)
        assert.truthy(moves >= pieces * 28 and moves <= pieces * 32)
        assert.truthy(most < pieces) -- the layers take turns
    end)

    it("leave DaylightUI's alone when a part of it is missing or another kind", function()
        for _, key in ipairs({ "tide", "bobber", "countBox", "words", "mark", "count" }) do
            for _, value in ipairs({ false, 7 }) do
                local it = photo(nil, function(_, it)
                    it.odd = function(frame)
                        if frame[key] then
                            frame[key] = value or nil
                        end
                    end
                end)
                local fire = key == "words" or key == "mark" or key == "count"
                local name = START[fire and "campfire" or "forge"](it)
                assert.is_nil(root(it, name))
                assert.equals(1, it.env[name]:GetAlpha())
                assert.equals(0, #it.seen)
            end
        end
    end)

    it("read a width that is secret as full", function()
        local it = photo(nil, function(_, it)
            it.odd = function(frame)
                if frame.tide then
                    frame.tide.GetWidth = function()
                        return Harness.secret(800)
                    end
                end
            end
        end)
        START.forge(it)
        run(it, FISH, 1)
        assert.truthy(root(it, FISH))
        assert.equals(0, #it.seen)
    end)

    it("put DaylightUI's back after an error, told once", function()
        local it = photo({ strength = 0.5 })
        START.brew(it)
        run(it, FISH, 1)
        local frame, ours = it.env[FISH], root(it, FISH)
        frame.tide.GetWidth = function()
            error("boom")
        end
        ours:GetScript("OnUpdate")(ours, 0.05)
        assert.falsy(ours:IsShown())
        assert.equals(1, frame:GetAlpha())
        assert.equals("BACKGROUND", frame:GetFrameStrata())
        assert.falsy(frame.countBox._ignoreParentAlpha)
        assert.equals(1, #it.seen)
        assert.equals(0, it.sceneHooks())
    end)

    it("go at once when a fight begins", function()
        local it = photo()
        START.water(it)
        run(it, FISH, 2)
        it.qol.Fishing.Scene.Wake(true)
        assert.is_nil(root(it, FISH))
        assert.equals(1, it.env[FISH]:GetAlpha())
    end)

    it("go with DaylightUI's frame, also when that ends in the middle of our fading", function()
        local it = photo()
        START.water(it)
        run(it, FISH, 2)
        it.qol.Fishing.Scene.Wake()
        run(it, FISH, 0.3)
        it.env[FISH]:Hide()
        assert.equals(1, it.env[FISH]:GetAlpha())
        assert.falsy(it.env[FISH].bobber._ignoreParentAlpha)
    end)

    it("come back after the interface was hidden", function()
        local it = photo()
        START.sewing(it)
        run(it, FISH, 2)
        local frame, ours, levels = it.env[FISH], root(it, FISH), {}
        for _, one in ipairs(it.frames) do
            if one:GetParent() == ours or one:GetParent() and one:GetParent():GetParent() == ours then
                levels[one] = one:GetFrameLevel()
            end
        end
        assert.truthy(next(levels))
        it.env.UIParent:Hide()
        assert.equals(1, frame:GetAlpha())
        for one in pairs(levels) do
            one:SetFrameLevel(0) -- the game moves them down with DaylightUI's frame
        end
        it.env.UIParent:Show()
        assert.equals(0, frame:GetAlpha())
        assert.truthy(root(it, FISH))
        for one, level in pairs(levels) do
            assert.equals(level, one:GetFrameLevel())
        end
    end)

    it("stand still, and are there at once, with motion effects off", function()
        local it = photo()
        it.ns.API.MotionOn = function()
            return false
        end
        START.forge(it)
        local ours = root(it, FISH)
        assert.equals(1, ours:GetAlpha())
        run(it, FISH, 1)
        it.qol.Fishing.Scene.Caught()
        it.qol.Fishing.Scene.Wake()
        assert.is_nil(root(it, FISH))
        assert.equals(1, it.env[FISH]:GetAlpha())
        assert.equals(0, #it.seen)
    end)

    it("change with the look, the strength and the height while they show", function()
        local it = photo({ extras = { sparks = true } })
        START.forge(it)
        run(it, FISH, 2)
        local frame, ours = it.env[FISH], root(it, FISH)
        it.ns.Set("scenes.strength", 0.4)
        run(it, FISH, 0.1)
        assert.equals(0.4, ours:GetAlpha())
        assert.equals(0, frame:GetAlpha())
        it.ns.Set("scenes.height", "bars")
        assert.equals("MEDIUM", frame:GetFrameStrata())
        it.ns.Set("scenes.look", "daylight")
        assert.falsy(ours:IsShown())
        assert.equals(0.4, frame:GetAlpha())
        it.ns.Set("scenes.look", "photo")
        assert.equals(0, frame:GetAlpha())
        assert.truthy(root(it, FISH))
        assert.equals(0, #it.seen)
    end)

    -- All of ours on DaylightUI's frame, lowest and highest level, itself included.
    local function span(it, name)
        local low, high = it.env[name]:GetFrameLevel(), it.env[name]:GetFrameLevel()
        for _, one in ipairs(it.frames) do
            local up = one:GetParent()
            while up and up ~= it.env[name] do
                up = up:GetParent()
            end
            if up and one ~= it.env[name].countBox and one ~= it.env[name].mark then
                low, high = math.min(low, one:GetFrameLevel()), math.max(high, one:GetFrameLevel())
            end
        end
        return low, high
    end
    local function children(it, ...)
        local list = { ... }
        it.env.UIParent.GetChildren = function()
            return unpack(list)
        end
        return list
    end
    local function tick(it)
        for _, ticker in ipairs(it.world.tickers or {}) do
            if not ticker.cancelled then
                ticker.fn(ticker)
            end
        end
    end
    local function ticking(it)
        local n = 0
        for _, ticker in ipairs(it.world.tickers or {}) do
            n = n + (ticker.cancelled and 0 or 1)
        end
        return n
    end

    it("stay below a window that is open, and never low on the minimap's strata", function()
        for id, start in pairs(START) do
            for _, height in ipairs({ "bars", "windows" }) do
                for _, level in ipairs(height == "bars" and { 1, 200 } or { 2, 17, 18 }) do
                    local it = photo({ height = height })
                    children(it, openWindow(it, level))
                    local name = start(it)
                    local low, high = span(it, name)
                    local strata = it.env[name]:GetFrameStrata()
                    if level < 18 then
                        assert.equals("LOW", strata, id)
                        assert.truthy(low > 8000 and high < 10000, id)
                    else
                        assert.equals("MEDIUM", strata, id)
                        assert.truthy(low > 0 and high < level, id)
                    end
                    assert.equals(0, #it.seen)
                end
            end
        end
    end)

    it("are not pushed down by frames that are no windows", function()
        local it = photo({ height = "windows" })
        local faded, closed = openWindow(it, 1), openWindow(it, 1)
        faded:SetAlpha(0)
        closed:Hide()
        local holder = openWindow(it, 1, 1600, 900, false) -- as the game's holder of the bags
        children(it, holder, faded, closed, openWindow(it, 1, 40, 40), openWindow(it, 1, 300, 200, false))
        START.water(it)
        local low = span(it, FISH)
        assert.equals("MEDIUM", it.env[FISH]:GetFrameStrata())
        assert.truthy(low > 400)
        -- A bag in that holder is a window.
        local bag = openWindow(it, 200)
        bag:SetParent(holder)
        holder.GetChildren = function()
            return bag
        end
        it.qol.Fishing.Scene.Cast()
        local _, high = span(it, FISH)
        assert.truthy(high < 200)
        assert.equals(0, #it.seen)
    end)

    it("make room for a window that opens meanwhile, and look only while they show", function()
        local it = photo({ height = "windows", extras = { sparks = true } })
        local list = children(it)
        START.forge(it)
        assert.equals(1, ticking(it))
        local frame = it.env[FISH]
        local before = frame:GetFrameLevel()
        tick(it)
        assert.equals(before, frame:GetFrameLevel())
        local window = openWindow(it, 100)
        list[1] = window
        tick(it)
        local _, top = span(it, FISH)
        assert.equals("MEDIUM", frame:GetFrameStrata())
        assert.truthy(top < 100)
        window:SetFrameLevel(5)
        tick(it)
        local low = span(it, FISH)
        assert.equals("LOW", frame:GetFrameStrata())
        assert.truthy(low > 8000)
        window:Hide()
        tick(it)
        assert.equals("MEDIUM", frame:GetFrameStrata())
        assert.equals(before, frame:GetFrameLevel())
        assert.equals(0, frame:GetAlpha())
        frame:Hide()
        tick(it)
        assert.equals(0, ticking(it))
        assert.equals(0, #it.seen)
    end)

    it("give all back and look no more when the look at the windows fails", function()
        local it = photo({ height = "windows" })
        START.water(it)
        local frame = it.env[FISH]
        assert.equals(0, frame:GetAlpha())
        local function broken()
            error("odd frame")
        end
        it.env.UIParent.GetChildren = broken
        it.env.UIParent.GetNumChildren = function()
            return 99
        end
        tick(it)
        assert.equals(1, #it.seen)
        assert.truthy(it.ns.scenesError)
        assert.equals(0, ticking(it))
        assert.equals("BACKGROUND", frame:GetFrameStrata())
        assert.equals(0, frame:GetFrameLevel())
        assert.equals(1, frame:GetAlpha())
    end)

    it("leave no look at the windows behind when an act fails", function()
        local it = photo({ height = "windows" })
        START.water(it)
        it.env[FISH].tide.GetWidth = function()
            error("odd tide")
        end
        local ours = root(it, FISH)
        ours._scripts.OnUpdate(ours, 0.1)
        assert.truthy(it.ns.scenesError)
        assert.equals(0, ticking(it))
        assert.equals(1, it.env[FISH]:GetAlpha())
    end)

    it("keep a moving layer among ours when the interface comes back", function()
        local it = photo({ height = "windows", extras = { sparks = true } })
        START.forge(it)
        local ours, layer = root(it, FISH), nil
        for _, one in ipairs(it.frames) do
            if one:GetParent() == ours and one.near then
                layer = one
            end
        end
        assert.truthy(layer)
        layer:SetFrameLevel(1)
        it.env.UIParent:Hide()
        it.env.UIParent:Show()
        assert.equals(it.env[FISH]:GetFrameLevel() + 1, layer:GetFrameLevel())
    end)

    it("look at no windows behind everything", function()
        local it = photo({ height = "back" })
        START.water(it)
        assert.equals(0, ticking(it))
        it.ns.Set("scenes.height", "bars")
        assert.equals(1, ticking(it))
        it.ns.Set("scenes.height", "back")
        tick(it)
        assert.equals(0, ticking(it))
        assert.equals("BACKGROUND", it.env[FISH]:GetFrameStrata())
    end)

    it("do not come for the sleeping bag's count alone", function()
        local it = photo()
        it.qol.Campfire.BagStart()
        assert.is_nil(root(it, FIRE))
        assert.equals(1, it.env[FIRE]:GetAlpha())
    end)

    it("change nothing that is protected in a fight", function()
        local it = photo()
        it.world.combat = true
        START.campfire(it)
        run(it, FIRE, 2)
        assert.truthy(root(it, FIRE))
        assert.equals(0, #it.seen)
    end)

    -- The lake, with the pictures on it: float, mirror, shadow, trout (its pieces), columns and crowns of water.
    local function lake(still)
        local it = photo()
        local made, create = {}, it.env.CreateFrame
        it.env.CreateFrame = function(...)
            local frame = create(...)
            local texture = frame.CreateTexture
            frame.CreateTexture = function(...)
                made[#made + 1] = texture(...)
                return made[#made]
            end
            return frame
        end
        it.still = still
        it.ns.API.MotionOn = function()
            return not it.still
        end
        it.scene = it.qol.Fishing.Scene
        it.scene.Cast()
        local function pictures(name)
            local out = {}
            for _, one in ipairs(made) do
                if string.find(tostring(one:GetTexture()), "photo[/\\]" .. name) then
                    out[#out + 1] = one
                end
            end
            return out
        end
        it.float, it.mirror = unpack(pictures("bobber"))
        it.trout = pictures("fish")
        it.shadow = table.remove(it.trout, 1)
        it.water = pictures("splash%-")
        assert.equals(16, #it.trout)
        assert.equals(4, #it.water)
        function it.high()
            return (select(5, it.float:GetPoint(1)))
        end
        function it.splashes()
            local n = 0
            for _, one in ipairs(it.water) do
                n = n + (one:IsShown() and 1 or 0)
            end
            return n
        end
        function it.leaps()
            return it.trout[1]:GetParent():IsShown()
        end
        return it
    end
    local REST = 900 * 0.0867 -- the middle of the float at rest, on a screen 900 high

    it("let the float fall into the lake once that is there, and throw up water where it lands", function()
        local it = lake()
        run(it, FISH, 0.7)
        assert.equals(0, it.float:GetAlpha())
        run(it, FISH, 0.35)
        assert.truthy(it.float:GetAlpha() > 0.5)
        assert.truthy(it.high() > REST + 100)
        assert.equals(0, it.splashes())
        run(it, FISH, 0.25)
        assert.equals(1, it.splashes())
        run(it, FISH, 1.7)
        assert.equals(0, it.splashes())
        assert.equals(1, it.float:GetAlpha())
        assert.truthy(math.abs(it.high() - REST) < 15)
        assert.truthy(it.mirror:GetAlpha() > 0.2)
        assert.truthy(it.shadow:GetAlpha() > 0.1)
        assert.falsy(it.leaps())
        -- The next cast throws it in again, at once.
        it.scene.Cast()
        run(it, FISH, 0.15)
        assert.truthy(it.high() > REST + 100)
        assert.equals(0, #it.seen)
    end)

    it("pull the float under on a catch, until the next cast", function()
        local it = lake()
        run(it, FISH, 5)
        it.scene.LineIn()
        it.scene.Caught()
        assert.equals(1, it.splashes())
        run(it, FISH, 0.5)
        assert.equals(0, it.float:GetAlpha())
        assert.equals(0, it.mirror:GetAlpha())
        run(it, FISH, 2)
        assert.equals(0, it.float:GetAlpha())
        it.scene.Cast()
        run(it, FISH, 2)
        assert.equals(1, it.float:GetAlpha())
        assert.equals(0, #it.seen)
    end)

    it("have a trout that leaps after a catch, over the float's place, and is gone afterwards", function()
        local it, sides, n = lake(), {}, 0
        run(it, FISH, 5)
        while n < 2 do -- until it has leaped to the left and to the right
            it.scene.Caught()
            assert.falsy(it.leaps())
            run(it, FISH, 0.85)
            assert.truthy(it.leaps())
            assert.equals(1, it.trout[1]:GetParent():GetAlpha())
            -- To the left the picture is mirrored, and its pieces still stand side by side from left to right.
            local u = it.trout[1]._texCoord[1]
            n = n + (sides[u] and 0 or 1)
            sides[u] = true
            local last
            for i = 1, 8 do
                local x = select(4, it.trout[i]:GetPoint(1)) + it.trout[i]._vertexOffset[2][1]
                assert.truthy(not last or x > last)
                last = x
            end
            run(it, FISH, 0.8)
            assert.falsy(it.leaps())
            run(it, FISH, 1)
            assert.equals(0, it.splashes())
        end
        assert.truthy(sides[0] and sides[1])
        assert.equals(0, #it.seen)
    end)

    it("let a trout leap to its end when the next cast or catch comes meanwhile", function()
        local it = lake()
        run(it, FISH, 5)
        it.scene.Caught()
        run(it, FISH, 0.8)
        it.scene.Cast()
        run(it, FISH, 0.1)
        assert.truthy(it.leaps())
        it.scene.Caught() -- the float still falls: it is in the water, and goes under
        run(it, FISH, 0.05)
        assert.truthy(it.high() < REST + 15)
        assert.equals(2, it.splashes()) -- the trout's and the catch's, none for a landing
        run(it, FISH, 0.3)
        assert.equals(0, it.float:GetAlpha())
        run(it, FISH, 0.25)
        assert.falsy(it.leaps())
        run(it, FISH, 1)
        assert.falsy(it.leaps())
        assert.equals(0, it.splashes())
        assert.equals(0, #it.seen)
    end)

    it("begin anew when the last one ended in the middle of a leap", function()
        local it = lake()
        run(it, FISH, 5)
        it.scene.Caught()
        run(it, FISH, 0.5)
        assert.truthy(it.leaps() and it.splashes() > 0)
        it.scene.Wake(true) -- a fight
        it.scene.Cast()
        assert.falsy(it.leaps())
        assert.equals(0, it.splashes())
        assert.equals(0, it.shadow:GetAlpha())
        run(it, FISH, 0.5)
        assert.falsy(it.leaps())
        assert.equals(0, #it.seen)
    end)

    it("show the float at rest with motion effects off, also when they are switched off in a leap", function()
        local it = lake(true)
        assert.equals(1, it.float:GetAlpha())
        assert.truthy(math.abs(it.high() - REST) < 15)
        local high = it.high()
        run(it, FISH, 2)
        it.scene.Caught()
        run(it, FISH, 1)
        assert.equals(high, it.high())
        assert.equals(1, it.float:GetAlpha())
        assert.equals(0, it.splashes())
        assert.falsy(it.leaps())
        it.still = false
        run(it, FISH, 1)
        it.scene.Caught()
        run(it, FISH, 0.6)
        assert.truthy(it.leaps())
        it.still = true
        run(it, FISH, 0.1)
        assert.falsy(it.leaps())
        assert.equals(0, it.splashes())
        assert.equals(0, it.float:GetAlpha()) -- caught: it is under
        it.scene.Cast()
        assert.equals(1, it.float:GetAlpha())
        it.still = false
        it.scene.Cast()
        run(it, FISH, 0.1)
        it.still = true -- while it falls
        run(it, FISH, 0.1)
        assert.truthy(math.abs(it.high() - REST) < 15)
        assert.equals(1, it.float:GetAlpha())
        assert.equals(0, #it.seen)
    end)

    it("have the float's reflection lean to the side the float leans to", function()
        local it = lake()
        local same, seen = 0, 0
        for _ = 1, 60 do
            run(it, FISH, 0.1)
            local offsets = it.mirror._vertexOffset -- its tip is below: the corners 2 and 4
            local lean, answer = it.float._vertexOffset[1][1], (offsets[2][1] + offsets[4][1]) / 2
            if math.abs(lean) > 4 then
                seen = seen + 1
                same = same + (lean * answer > 0 and 1 or 0)
            end
        end
        assert.truthy(seen > 5)
        assert.equals(seen, same)
    end)

    it("make no frame and no color anew while they run", function()
        for id, start in pairs(START) do
            local it = photo()
            local ours = root(it, start(it))
            local step = ours:GetScript("OnUpdate")
            for _ = 1, 200 do
                step(ours, 0.05)
            end
            local create, made = it.env.CreateColor, 0
            it.env.CreateColor = function(...)
                made = made + 1
                return create(...)
            end
            local frames = #it.frames
            step(ours, 0.05)
            assert.equals(0, made, id)
            assert.equals(frames, #it.frames, id)
        end
    end)
end)

describe("the Banners and Scenes page", function()
    -- made: the banners the page makes, whose textures lose a gradient as in the game.
    local function open(saved, change, made)
        local it = boot(saved, change)
        if made then
            local new = it.ns.BannerStyles.New
            it.ns.BannerStyles.New = function(...)
                made[#made + 1] = likeTheGame(new(...))
                return made[#made]
            end
        end
        return it, Pages.open(it.session, it.dui, "Lustre.banners")
    end
    local function has(list, label)
        for _, one in ipairs(list) do
            if one == label then
                return true
            end
        end
        return false
    end

    it("offers the styles of the banner it is about, and more once one is picked", function()
        local it, page = open()
        assert.equals("Level up", page.title())
        assert.equals(7, #page.tiles("Style: level up"))
        assert.equals("DaylightUI's own", page.checked("Style: level up"))
        assert.falsy(has(page.shown(), "Speed"))
        page.click("Style: level up", "Rune circle")
        assert.equals("runes", it.ns.Get("banners.level.style"))
        assert.truthy(has(page.shown(), "Speed"))
        assert.truthy(string.find(page.files(page.stage), "banners", 1, true))
        page.click("Level up on the screen")
        assert.truthy(it.ours())
        assert.equals(0, #it.seen)
    end)

    it("shows every style of every banner without an error, and rests while it is closed", function()
        for id in pairs(PART) do
            for _, style in ipairs(STYLES) do
                local saved = styled(id, style)
                saved.banners.place = id
                local it, page = open(saved)
                page.close()
                page.reopen()
                assert.is_nil(it.ours())
                assert.equals(0, #it.seen)
            end
        end
    end)

    it("shows a style whole that is wider than its words: the example clips", function()
        for id in pairs(PART) do
            local saved = styled(id, "wings")
            saved.banners.place = id
            local made, whole = {}, 0
            local it, page = open(saved, nil, made)
            page.reopen()
            for _, o in ipairs(made) do
                if o.style.id == "wings" and o.kind == id then
                    assert.truthy(o.wide > it.ns.BannerStyles.SIZES[id][1])
                    assert.truthy(o.wide * o.frame:GetScale() <= o.frame:GetParent():GetWidth() + 0.01)
                    whole = whole + 1
                end
            end
            assert.truthy(whole >= 2, "the example and its tile")
        end
    end)

    it("keeps the color of the example and of the tiles when it changes and plays again", function()
        for id in pairs(PART) do
            for _, style in ipairs({ "ribbon", "crystals", "standard" }) do
                local saved = styled(id, style, { color = AZURE })
                saved.banners.place = id
                local made = {}
                local it, page = open(saved, nil, made)
                local pair = PAIR .. it.ns.GradientData.gradients[1].key
                local seen = {}
                for turn, color in ipairs({ AZURE, pair, pair, AZURE }) do
                    it.ns.Set("banners." .. id .. ".color", color)
                    for again = 1, 3 do
                        page.close()
                        page.reopen()
                        local now, many = {}, 0
                        for i, o in ipairs(made) do
                            it.ns.BannerKit.Enter(o, true)
                            local words, count = colors(o)
                            now[i], many = words, many + count
                        end
                        now = table.concat(now, " | ")
                        assert.truthy(many >= 6, style .. " turn " .. turn .. " again " .. again)
                        assert.equals(seen[color] or now, now)
                        seen[color] = now
                    end
                end
                assert.falsy(seen[AZURE] == seen[pair])
                assert.equals(0, #it.seen)
            end
        end
    end)

    it("has the scenes, without an example", function()
        local it, page = open({ banners = { place = "scenes" } })
        assert.equals(0, page.tall)
        local shown = page.shown()
        for _, label in ipairs({
            "Look",
            "Strength",
            "Mist over the water",
            "Embers from the campfire",
            "Forge on the screen",
        }) do
            assert.truthy(has(shown, label), label)
        end
        assert.falsy(has(shown, "Style: level up"))
        page.click("Forge on the screen")
        assert.truthy(it.env.DaylightUIFishScene:IsShown())
    end)

    it("has DaylightUI's rows for plain settings, units on the numbers, and the kit's for what it is about", function()
        local it, page = open({ banners = { place = "scenes" } })
        local shown = it.fake.openPage("Lustre.banners")
        for _, row in ipairs(page.rows) do
            assert.is_true(row.item.key ~= "banners.place")
            if row.item.type == "slider" then
                local speedOrSize = row.label == "Speed" or row.label == "Size"
                assert.equals(speedOrSize and "x" or "%", row.item.unit, row.item.key)
            end
        end
        for label, want in pairs({ Look = { "scenes.look", "daylight" }, Height = { "scenes.height", "bars" } }) do
            local item = page.row(label).item
            assert.equals("dropdown " .. want[1], item.type .. " " .. item.key)
            local before = it.ns.Get(want[1])
            it.dui.Options.Set(shown, item, want[2])
            assert.equals(want[2], it.ns.Get(want[1]))
            assert.truthy(it.dui.Options.Undo.Back())
            assert.equals(before, it.ns.Get(want[1]))
        end
        assert.equals(0, #it.seen)
    end)

    it("counts a changed style, and the arrow over the tiles puts it back", function()
        local it, page = open()
        assert.is_true(page.rows[1].item.hidden())
        local arrows = #it.fake.iconButtons
        page.click("Style: level up", "Rune circle")
        assert.equals("1 setting on this page is changed", page.rows[1].item.label())
        assert.equals(arrows + 1, #it.fake.iconButtons)
        it.session:script(it.fake.iconButtons[arrows + 1].button, "OnClick")
        assert.equals("daylight", it.ns.Get("banners.level.style"))
        page.refresh()
        assert.equals("DaylightUI's own", page.checked("Style: level up"))
        assert.is_true(page.rows[1].item.hidden())
    end)

    it("puts a banner's color back with the arrow over its tiles, and counts it", function()
        local it, page = open()
        page.click("Style: level up", "Rune circle")
        local before, arrows = it.ns.Get("banners.level.color"), #it.fake.iconButtons
        page.click("Color", "Class color")
        assert.equals("class", it.ns.Get("banners.level.color"))
        assert.equals("2 settings on this page are changed", page.rows[1].item.label())
        assert.equals(arrows + 1, #it.fake.iconButtons)
        it.session:script(it.fake.iconButtons[arrows + 1].button, "OnClick")
        assert.equals(before, it.ns.Get("banners.level.color"))
    end)

    it("names the plugin that shows a banner in place of DaylightUI", function()
        local it, page = open({ banners = { place = "zone" } })
        it.ns.API.GetSetting = function()
            return false
        end
        it.ns.API.SettingInfo = function()
            return { heldBy = "Presence" }
        end
        assert.truthy(string.find(page.why(), "Presence shows this banner", 1, true))
        it.ns.API.SettingInfo = function()
            return {}
        end
        assert.truthy(string.find(page.why(), "switched off", 1, true))
    end)

    it("puts all back with Reset page", function()
        local it = open({
            banners = { place = "rep", rep = { style = "wings", size = 1.4 } },
            scenes = { height = "bars", extras = { mist = true } },
        })
        it.ns.ResetBanners()
        assert.equals("daylight", it.ns.Get("banners.rep.style"))
        assert.equals(1, it.ns.Get("banners.rep.size"))
        assert.equals("back", it.ns.Get("scenes.height"))
        assert.equals("photo", it.ns.Get("scenes.look"))
        assert.equals(false, it.ns.Get("scenes.extras.mist"))
        assert.equals(0, it.hooks())
    end)
end)
