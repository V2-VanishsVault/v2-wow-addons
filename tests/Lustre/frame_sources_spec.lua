-- The frames that weather and festive decorations find by themselves (FrameArt/Sources.lua): whatever wears DaylightUI's
-- border, and Day and Night and Polestar's window by name. That each is dressed once, as the right kind, by a frame of
-- ours only; that nothing is dressed that lies in a dressed one; and that nothing runs while both are off.
local Daylight = dofile("tests/stubs/daylightui.lua")

local ADDON = "Interface/AddOns/%s/file.lua:12"

local function boot(on, day)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$" } })
    local env = session.env
    local it = { session = session, env = env, seen = {} }
    env.GetGameTime = function()
        return 12, 0
    end
    env.C_DateAndTime = env.C_DateAndTime or {}
    env.C_DateAndTime.IsDayTime = function()
        return true
    end
    env.GetServerTime = function()
        return 1782043200
    end
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    local dui = Daylight.install(session, {
        saved = { Lustre = { festive = { mode = on ~= false and "winterveil" or "never", amount = 1 }, dayArc = day } },
    })
    it.dui, it.fake = dui, dui.fake
    it.ns = session:load("Lustre")
    dui.fake.login()
    -- A frame is found in one moment, offered in the next and dressed after that.
    function it.settle()
        for _ = 1, 3 do
            session:flush()
        end
    end
    it.settle()

    -- A frame with DaylightUI's border. from = the AddOn that made it.
    function it.frame(from, w, h, parent, opts, name)
        local frame = env.CreateFrame("Frame", name, parent or env.UIParent)
        frame.source = from and ADDON:format(from)
        frame:SetSize(w, h)
        frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
        if opts ~= false then
            it.fake.addShell(frame, opts)
        end
        it.settle()
        return frame
    end
    function it.on(key, frame) -- one of DaylightUI's movers
        it.fake.movers[key] = { frame = frame, key = key }
        it.fake.fire("FramePlaced", key)
        it.settle()
    end
    function it.made(kind, frame)
        it.fake.frames[kind] = it.fake.frames[kind] or {}
        table.insert(it.fake.frames[kind], { frame = frame })
        it.fake.fire("FrameMade", kind, frame, "player")
        it.settle()
    end
    -- The spots there are: { [frame] = spot }, and how many.
    function it.spots()
        local out, n = {}, 0
        it.ns.Festive.art:Each(function(spot)
            assert.equals(nil, out[spot.frame])
            out[spot.frame], n = spot, n + 1
        end)
        return out, n
    end
    return it
end

describe("FrameArt's sources", function()
    it("find the meters, timers, the quest box and the buffs by DaylightUI's movers", function()
        local at = boot()
        local want = {
            ["infopanel.meter"] = "meter",
            ["infopanel.meter.2"] = "meter",
            ["infopanel.threat"] = "meter",
            ["quests.tracker"] = "quest",
            ["buffs.buff"] = "buff",
            ["qol.flight"] = "hud",
            ["chat.side"] = "chat",
        }
        local frames = {}
        for key in pairs(want) do
            -- What has the border may lie in what is moved.
            local holder = at.frame("DaylightUI", 200, 120, nil, false)
            at.on(key, holder)
            frames[key] = at.frame("DaylightUI", 200, 120, holder)
        end
        local spots = at.spots()
        for key, id in pairs(want) do
            assert.truthy(spots[frames[key]], key)
            assert.equals(id, spots[frames[key]].id)
            assert.equals(frames[key].shell, spots[frames[key]].root:GetParent())
        end
        -- An action bar's ground has its buttons, and a shell of DaylightUI's on no mover is a menu or the like.
        local bar = at.frame("DaylightUI_ActionBars", 200, 60)
        at.on("actionbars.main", bar)
        local menu = at.frame("DaylightUI", 200, 60)
        spots = at.spots()
        assert.equals(nil, spots[bar])
        assert.equals(nil, spots[menu])
        assert.same({}, at.seen)
    end)

    it("find the windows and buttons of any other plugin, also ones that are made later", function()
        local at = boot()
        local ring = at.frame("SomeTable", 300, 300, nil, false)
        local face = at.frame("SomeTable", 120, 120, ring, { window = true })
        local button = at.frame("SomeTable", 36, 36, ring, { noBackground = true })
        local inner = at.frame("SomeTable", 60, 20, face)
        local bare = at.frame("SomeTable", 200, 100, ring, { noBorder = true })
        local tiny = at.frame("SomeTable", 16, 16, ring)
        local spots, n = at.spots()
        assert.equals(2, n)
        assert.equals("plugin", spots[face].id)
        assert.falsy(spots[face].snug)
        assert.equals(true, spots[button].snug)
        assert.equals(nil, spots[inner] or spots[bare] or spots[tiny])
        -- Its switch.
        at.ns.Set("festive.kinds.plugin", false)
        at.settle()
        assert.equals(0, select(2, at.spots()))
        assert.same({}, at.seen)
    end)

    it("follow a border that DaylightUI takes away or gives later", function()
        local at = boot()
        local holder = at.frame("DaylightUI", 200, 120, nil, false)
        at.on("infopanel.threat", holder)
        local win = at.frame("DaylightUI", 200, 120, holder, { noBorder = true })
        assert.equals(0, select(2, at.spots()))
        win.shell.opts = {}
        at.dui.Style.LayoutShell(win.shell)
        at.settle()
        assert.equals(1, select(2, at.spots()))
        win.shell.opts = { noBorder = true }
        at.dui.Style.LayoutShell(win.shell)
        at.settle()
        assert.equals(0, select(2, at.spots()))
    end)

    it("dress nothing twice: not what lies in a frame DaylightUI tells of, nor a frame it tells of later", function()
        local at = boot()
        local unit = at.frame("DaylightUI", 200, 60, nil, false)
        at.made("unit", unit)
        at.on("unitframes.player", unit)
        local power = at.frame("DaylightUI", 200, 30, unit)
        local window = at.frame("Other", 300, 200)
        local spots, n = at.spots()
        assert.equals(2, n)
        assert.equals(nil, spots[power])
        assert.equals("plugin", spots[window].id)
        at.made("window", window)
        spots, n = at.spots()
        assert.equals(2, n)
        assert.equals("window", spots[window].id)
        assert.same({}, at.seen)
    end)

    it("keep small what a frame round it would cut off, and leave the slanted ends free", function()
        local at = boot()
        local clip = at.frame("DaylightUI", 212, 132, nil, false)
        clip:SetClipsChildren(true)
        at.on("infopanel.threat", clip)
        local win = at.env.CreateFrame("Frame", nil, clip)
        win:SetSize(200, 120)
        win:SetPoint("BOTTOMLEFT", at.env.UIParent, "BOTTOMLEFT", 106, 106)
        at.fake.addShell(win, {})
        win.slant = { side = "both", cut = 20, under = "left" }
        at.settle()
        local spot = at.spots()[win]
        assert.equals(6, spot.room)
        assert.same({ { 20, 200 } }, spot:Runs("top"))
        assert.same({ { 0, 180 } }, spot:Runs("bottom"))
        assert.falsy(spot.pools.swags)
        assert.same({}, at.seen)
    end)

    it("take from each edge what an end of the Shapes page cuts away, on a unit frame too", function()
        local at = boot()
        function at.ns.Shapes.EndAt(_, side) -- Rounded at the left, Swallowtail at the right
            local cut = side == "left" and 20 or 0
            return { shape = side == "left" and "round" or "notch", cut = 20, top = cut, bottom = cut }
        end
        local unit = at.frame("DaylightUI", 200, 60, nil, false)
        unit.slant = { side = "both", cut = 20 }
        at.made("unit", unit)
        local spot = at.spots()[unit]
        assert.equals("both", spot.angled)
        assert.same({ { 20, 200 } }, spot:Runs("top"))
        assert.same({ { 20, 200 } }, spot:Runs("bottom"))
        assert.same({}, at.seen)
    end)

    it("dress Polestar's window once, with Guide Tandem's border on it or without, and never a bare one", function()
        local at = boot()
        local minimal, clear = false, false
        at.env.Polestar = {
            UI = {
                GuideFrame = {
                    Minimal = function()
                        return minimal
                    end,
                    Transparent = function()
                        return clear
                    end,
                },
            },
        }
        local guide = at.frame("Polestar", 260, 200, nil, false, "PolestarGuideFrame")
        at.env.PolestarGuideFrame = guide
        at.session:fire("PLAYER_ENTERING_WORLD")
        at.settle()
        local spots, n = at.spots()
        assert.equals(1, n)
        assert.equals("guide", spots[guide].id)
        local function look()
            at.ns.FrameArt.Again(guide)
            at.settle()
            return select(2, at.spots())
        end
        minimal = true
        assert.equals(0, look())
        minimal, clear = false, true
        assert.equals(0, look())
        -- Guide Tandem's border gives it a ground, and its panel for the quests adds nothing.
        at.frame("GuideTandem", 260, 200, guide, { window = true })
        at.frame("GuideTandem", 260, 120, guide, { window = true })
        spots, n = at.spots()
        assert.equals(1, n)
        assert.truthy(spots[guide])
        assert.same({}, at.seen)
    end)

    it("dress only the larger of Guide Tandem's two on another guide's window", function()
        local at = boot()
        local guide = at.frame("OtherGuide", 260, 200, nil, false)
        local shell = at.frame("GuideTandem", 260, 200, guide, { window = true })
        local panel = at.frame("GuideTandem", 260, 120, guide, { window = true })
        local spots, n = at.spots()
        assert.equals(1, n)
        assert.equals("guide", spots[shell].id)
        shell:Hide()
        at.ns.FrameArt.Again(panel)
        at.settle()
        assert.truthy(at.spots()[panel])
    end)

    it("dress Day and Night in its shape, and not without its sky", function()
        local at = boot(true, { on = true, shape = "arch", sky = true })
        local frame = at.fake.movers["plugin.Lustre.dayarc"].frame
        local function look(shape, sky)
            at.ns.Set("dayArc.shape", shape)
            at.ns.Set("dayArc.sky", sky ~= false)
            at.settle()
            return at.spots()[frame]
        end
        local spot = look("arch")
        assert.equals("dayarc", spot.id)
        assert.equals(true, spot.arch)
        assert.truthy(#spot.pools.wreath > 0)
        assert.truthy(math.abs(spot:Over(spot.w / 2)) < 0.01)
        assert.truthy(math.abs(spot:Over(0) + spot.h) < 0.01)
        -- What lies on it follows the outline that Day and Night's own border has.
        for _, point in ipairs((at.ns.DayRim.Arch(spot.w, spot.h, 8, 1))) do
            if point[1] > 0.05 * spot.w and point[1] < 0.95 * spot.w and point[4] > 0 then
                assert.truthy(math.abs(point[2] - spot.h - spot:Over(point[1])) < 0.01)
            end
        end
        spot = look("low")
        assert.truthy(spot.arch and math.abs(spot.w / spot.h - 4) < 0.1)
        spot = look("ring")
        assert.truthy(spot.r and not spot.arch)
        spot = look("line")
        assert.falsy(spot.r or spot.arch)
        assert.equals(nil, look("arch", false))
        assert.same({}, at.seen)
    end)

    it("bring Polestar's snow and garland back when its window gets its ground back", function()
        local at = boot()
        local minimal, GF = true, {}
        function GF.Minimal()
            return minimal
        end
        function GF.ApplyStyle() end
        at.env.Polestar = { UI = { GuideFrame = GF } }
        at.env.PolestarGuideFrame = at.frame("Polestar", 260, 200, nil, false, "PolestarGuideFrame")
        at.session:fire("PLAYER_ENTERING_WORLD")
        at.settle()
        assert.equals(0, select(2, at.spots()))
        minimal = false
        GF.ApplyStyle() -- its size stays: nothing else tells of it
        at.settle()
        assert.equals(1, select(2, at.spots()))
        minimal = true
        GF.ApplyStyle()
        at.settle()
        assert.equals(0, select(2, at.spots()))
        -- DaylightUI refuses a hook on another AddOn's table with a line in the chat, each time it is asked.
        at.session:fire("PLAYER_ENTERING_WORLD")
        at.settle()
        assert.same({}, at.dui.fake.chat)
        assert.same({}, at.seen)
    end)

    it("leave alone a frame that takes no scripts, and go on with the others", function()
        local at = boot()
        local aura = at.frame("Other", 200, 100, nil, false)
        local shell = at.env.CreateFrame("Frame", nil, aura)
        shell.opts, shell.alwaysLayout = {}, true
        aura.shell = shell
        at.dui.Style.LayoutShell(shell)
        local window = at.frame("Other", 300, 200)
        local spots, n = at.spots()
        assert.equals(1, n)
        assert.truthy(spots[window])
        assert.same({}, at.seen)
    end)

    it("take the art off what DaylightUI tells of later as a kind that gets none", function()
        local at = boot()
        local frame = at.frame("Other", 200, 100)
        assert.equals(1, select(2, at.spots()))
        at.made("aura", frame)
        assert.equals(0, select(2, at.spots()))
    end)

    it("still dress a frame whose border came and went many times", function()
        local at = boot()
        local parent = at.frame("Other", 400, 300, nil, false)
        local frame = at.frame("Other", 200, 100, parent)
        for _ = 1, 30 do
            frame.shell.opts = { noBorder = true }
            at.session:fire("PLAYER_ENTERING_WORLD")
            at.settle()
            assert.equals(0, select(2, at.spots()))
            frame.shell.opts = {}
            at.session:fire("PLAYER_ENTERING_WORLD")
            at.settle()
            assert.equals(1, select(2, at.spots()))
        end
    end)

    it("hear and hook nothing while weather and decorations are off", function()
        local at = boot(false)
        local before = at.fake.lookHooks()
        assert.equals(nil, next(at.session.world.events.ADDON_LOADED or {}))
        at.ns.Set("festive.mode", "winterveil")
        at.settle()
        assert.equals(before + 1, at.fake.lookHooks())
        at.ns.Set("festive.mode", "never")
        at.settle()
        assert.equals(before, at.fake.lookHooks())
        assert.equals(nil, next(at.session.world.events.ADDON_LOADED or {}))
    end)
end)

describe("An Info Bar right below a frame", function()
    local function low(at, frame)
        local spot = at.spots()[frame]
        return spot:Runs("bottom"), spot.pools.swags and spot.pools.swags.used or 0
    end
    -- bars: what the Info Bar says is on the screen. tell() = something about it changed.
    local function withBars()
        local at, bars, heard = boot(), {}, {}
        at.ns.InfoBar = {
            Shown = function()
                return bars
            end,
            OnChange = function(fn)
                heard[fn] = true
                return function()
                    heard[fn] = nil
                end
            end,
        }
        at.ns.Set("festive.mode", "never")
        at.ns.Set("festive.mode", "winterveil") -- it listens from now on
        at.settle()
        function at.tell()
            for fn in pairs(heard) do
                fn()
            end
            at.settle()
        end
        function at.bar(x, y, w, h)
            local frame = at.env.CreateFrame("Frame", nil, at.env.UIParent)
            frame:SetSize(w, h)
            frame:SetPoint("BOTTOMLEFT", at.env.UIParent, "BOTTOMLEFT", x, y)
            bars[#bars + 1] = { id = "b1", frame = frame }
            at.tell()
            return frame
        end
        at.bars = bars
        return at
    end
    local function xp(at)
        local frame = at.frame("DaylightUI", 400, 30, nil, false) -- at 100, 100
        at.made("xpbar", frame)
        return frame
    end

    it("keeps its art to itself: nothing hangs onto it, also when it wants none", function()
        local at = withBars()
        at.ns.Set("festive.kinds.infobar", false)
        local frame = xp(at)
        local runs, swags = low(at, frame)
        assert.same({ { 0, 400 } }, runs)
        assert.equals(1, swags)
        local bar = at.bar(0, 70, 900, 28)
        runs, swags = low(at, frame)
        assert.same({}, runs)
        assert.equals(0, swags)
        assert.same({ { 0, 400 } }, at.spots()[frame]:Runs("top")) -- its garland stays
        assert.equals(nil, at.spots()[bar])
        -- The bar leaves: the lights hang there again.
        at.bars[1] = nil
        at.tell()
        runs, swags = low(at, frame)
        assert.same({ { 0, 400 } }, runs)
        assert.equals(1, swags)
        assert.equals("", table.concat(at.seen, "\n"))
    end)

    it("leaves free only what is over it, and only when it is near", function()
        local at = withBars()
        local frame = xp(at)
        at.bar(300, 70, 900, 28)
        assert.same({ { 0, 200 } }, (low(at, frame)))
        at.bars[1] = nil
        at.bar(0, 20, 900, 28) -- its top is 52 below
        assert.same({ { 0, 400 } }, (low(at, frame)))
        at.bars[1] = nil
        at.bar(0, 140, 900, 28) -- above
        assert.same({ { 0, 400 } }, (low(at, frame)))
    end)

    it("is seen again after DaylightUI moved the frame", function()
        local at = withBars()
        local frame = xp(at)
        at.bar(0, 20, 900, 28)
        frame:ClearAllPoints()
        frame:SetPoint("BOTTOMLEFT", at.env.UIParent, "BOTTOMLEFT", 100, 50)
        at.on("infopanel.xp", frame)
        assert.same({}, (low(at, frame)))
    end)

    it("never asks for the place of a nameplate, which the game refuses, and the others keep their art", function()
        local at = withBars()
        local frame = xp(at)
        at.bar(0, 70, 900, 28)
        local plate = at.env.CreateFrame("Frame", nil, at.env.UIParent)
        local health = at.env.CreateFrame("StatusBar", nil, plate)
        plate:SetSize(140, 20)
        health:SetSize(140, 20)
        plate._restricted, health._restricted = true, true
        at.ns.Set("festive.kinds.plate", true)
        at.fake.frames.nameplate = { { frame = plate, parts = { health = health } } }
        at.fake.fire("FrameMade", "nameplate", plate, "nameplate1")
        at.settle()
        at.tell()
        assert.equals("", table.concat(at.seen, "\n"))
        assert.equals("table", type(at.spots()[plate]))
        assert.same({ { 0, 140 } }, (low(at, plate)))
        assert.same({}, (low(at, frame)))
    end)

    it("asks nothing of another AddOn's frame on a nameplate", function()
        local at = withBars()
        at.bar(0, 70, 900, 28)
        local frame = at.env.CreateFrame("Frame", nil, at.env.UIParent)
        frame:SetSize(140, 40)
        frame.source, frame._restricted = ADDON:format("SomePlates"), true
        at.fake.addShell(frame)
        at.settle()
        at.tell()
        assert.equals("", table.concat(at.seen, "\n"))
        assert.equals("table", type(at.spots()[frame]))
    end)

    it("loses no art when the game refuses a place without a warning, and reports it once", function()
        local at = withBars()
        local frame = xp(at)
        at.bar(0, 70, 900, 28)
        local cast = at.env.CreateFrame("StatusBar", nil, at.env.UIParent)
        cast:SetSize(140, 20)
        cast.GetRect = function()
            error("Can't measure restricted regions", 0)
        end
        at.made("castbar", cast)
        at.tell()
        at.tell()
        assert.same({ "Can't measure restricted regions" }, at.seen)
        assert.equals(nil, at.ns.festiveError)
        assert.equals("table", type(at.spots()[cast]))
        assert.same({}, (low(at, frame)))
    end)
end)
