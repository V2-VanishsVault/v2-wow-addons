-- Full presets (addons/Lustre/Presets/Layout.lua and Presets.lua): the layout is saved, used and taken back whole, or
-- nothing of it is. What the player arranged is never lost.
local L = dofile("tests/stubs/layouts.lua")

local function words(notes)
    local out = {}
    for i, note in ipairs(notes or {}) do
        out[i] = note.words .. (note.why and " (" .. note.why .. ")" or "")
    end
    return table.concat(out, ", ")
end

-- Lines that are in one of two texts only.
local function differ(a, b)
    local out, lines = {}, {}
    for line in string.gmatch(b, "[^\n]+") do
        lines[line] = true
    end
    for line in string.gmatch(a, "[^\n]+") do
        if not lines[line] then
            out[#out + 1] = line
        end
    end
    return table.concat(out, "\n")
end

local function same(a, b)
    assert.equals("", differ(a, b))
    assert.equals("", differ(b, a))
end

-- A screen with much of its own: the Info Bar with two bars, frames moved, sized and pinned.
local function arranged(opts)
    local t = L.boot(Harness, opts)
    t.ours("infoBar.on", true)
    t.ours("infoBar.bars.b2.on", true)
    t.ours("infoBar.places.b2.s3", { "clock" })
    t.ours("infoBar.places.b1.s3", {})
    t.move("unitframes.player", -210, -120)
    t.move("unitframes.raid", -400, 50, "TOPLEFT", -440, 70)
    t.general.frameAnchors = { ["unitframes.raid"] = "TOPLEFT" }
    t.general.frameScales = { ["unitframes.player"] = 1.2 }
    t.move("chat", 300, -200)
    t.set("UnitFrames", "raid.width", 90)
    return t
end

-- Another arrangement, other in everything.
local function changeAll(t)
    t.ours("infoBar.places.b2.s3", {})
    t.ours("infoBar.places.b1.s1", { "clock", "bags" })
    t.ours("infoBar.bars.b2.on", false)
    t.ns.InfoBar.SetPlace("b1", "top")
    t.session:flush(20)
    t.ours("dayArc.on", true)
    t.ours("arrows.all.size", 1.5)
    t.move("unitframes.player", 10, 20)
    t.move("unitframes.raid", 0, 0)
    t.general.frameAnchors["unitframes.raid"] = nil
    t.general.frameScales["unitframes.player"] = nil
    t.positions["chat"] = nil
    t.move("unitframes.swing", 5, 5)
    t.set("UnitFrames", "raid.width", 120)
    t.set("UnitFrames", "raid.height", 60)
    t.set("general", "scale", 1.2)
end

describe("A Full preset", function()
    it("brings the layout back, and Undo brings back what was there", function()
        local t = arranged()
        local first = t.state()
        local look = t.full("Mine")
        assert.truthy(look.layout)
        changeAll(t)
        local second = t.state()
        assert.equals(true, t.use(look.id, true))
        assert.equals("", words(t.ns.Presets.result.notes))
        same(first, t.state())
        local state = t.ns.Presets.State()
        assert.equals(look.id, state.look.id)
        assert.equals(false, state.changed)
        assert.equals("Mine", t.ns.Presets.CanUndo())
        t.undo()
        same(second, t.state())
        assert.equals("", words(t.ns.Presets.result.stays) .. words(t.ns.Presets.result.notes))
        assert.is_nil(t.ns.Presets.CanUndo())
        assert.equals("", t.errors())
    end)

    it("goes back after a reload too", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        local second = t.state()
        t.use(look.id, true)
        t = t.again()
        t.undo()
        same(second, t.state())
        assert.equals("", t.errors())
    end)

    it("does not touch the layout when only its look is used", function()
        local t = arranged()
        t.ours("ring", "gem")
        local look = t.full("Mine")
        changeAll(t)
        t.ours("ring", "none")
        local second = t.state()
        t.use(look.id)
        same(second, t.state())
        assert.equals("gem", t.ns.Get("ring"))
        assert.equals(false, t.ns.Presets.State().changed)
        t.use("forge")
        same(second, t.state())
        assert.equals(false, t.ns.Presets.LayoutWhy(look) ~= nil)
        assert.equals("none", t.ns.Presets.LayoutWhy(t.ns.Presets.Find("forge")))
    end)

    it("leaves positions alone for a preset from before", function()
        local t = arranged({ db = { v = 1, next = 2, list = { { n = 1, name = "Old", set = { ring = "gem" } } } } })
        local before = t.state()
        t.use("own:1", true)
        same(before, t.state())
        assert.equals("gem", t.ns.Get("ring"))
    end)

    it("turns on a bar that this session never showed, where it stood", function()
        local t = arranged()
        t.move("plugin.Lustre.infobar2", 33, 44)
        t.ns.InfoBar.SetPlace("b2", "free")
        t.session:flush(20)
        t.move("plugin.Lustre.infobar2", 33, 44)
        t.ours("dayArc.on", true)
        t.move("plugin.Lustre.dayarc", 70, 80)
        local first = t.state()
        t.full("Mine")
        t.ours("infoBar.on", false)
        t.ours("dayArc.on", false)
        t.ours("infoBar.bars.b2.place", "top") -- a wish to forget the spot
        t = t.again()
        t.ours("infoBar.bars.b2.place", "left")
        local second = t.state()
        assert.is_nil(t.dui.fake.movers["plugin.Lustre.infobar2"])
        t.use("own:1", true)
        same(first, t.state())
        local x = t.dui.fake.movers["plugin.Lustre.infobar2"].frame:GetCenter()
        assert.equals(33, math.floor(x - t.env.UIParent:GetWidth() / 2 + 0.5))
        t.undo()
        -- A saved spot and the wish to forget it are the same as no spot.
        for bar, key in pairs(t.ns.LayoutRules.MINE) do
            assert.is_false(t.ns.Get(key) == true, bar)
        end
        assert.is_nil(t.positions["plugin.Lustre.infobar2"])
        local function plain(state)
            return (state:gsub("[^\n]*wish=[^\n]*", ""):gsub("{chat=[^\n]*", ""))
        end
        same(plain(second), plain(t.state()))
        assert.equals("", t.errors())
    end)

    it("places the achievement banner also while it is off and was not shown yet", function()
        local KEY = "plugin.Lustre.achievement"
        local t = arranged()
        t.ours("banners.achievement.on", true)
        t.move(KEY, 120, -90)
        local look = t.full("Mine")
        assert.equals(120, look.layout.spots[KEY].x)
        t.ours("banners.achievement.on", false)
        t = t.again()
        t.positions[KEY] = nil
        local second = t.state()
        assert.is_nil(t.dui.fake.movers[KEY])
        assert.truthy(string.find(t.ns.Layout.Words("spots", KEY), "Achievement banner", 1, true))
        t.use("own:1", true)
        assert.equals("", words(t.ns.Presets.result.notes))
        assert.equals(120, t.positions[KEY][1])
        assert.equals(-90, t.positions[KEY][2])
        assert.equals(false, t.ns.Presets.State().changed)
        assert.is_nil(t.dui.fake.movers[KEY]) -- it stays off
        t.undo()
        same(second, t.state())
        -- One that is off is saved with its spot too.
        t.positions[KEY] = { 5, 6 }
        assert.equals(5, t.full("Other").layout.spots[KEY].x)
        assert.equals("", t.errors())
    end)

    it("waits for the end of a fight that starts in the middle", function()
        local t = arranged()
        local first = t.state()
        local look = t.full("Mine")
        changeAll(t)
        local second = t.state()
        local hold = t.ns.InfoBar.Hold
        t.ns.InfoBar.Hold = function(on)
            hold(on)
            if on then
                t.session:setCombat(true) -- with the first write
            end
        end
        t.start(look.id, true)
        t.session:flush(400)
        t.ns.InfoBar.Hold = hold
        assert.equals("fight", t.ns.Presets.State().waits)
        assert.equals(10, t.positions["unitframes.player"][1])
        assert.equals(false, t.start("forge"))
        assert.is_nil((t.ns.Presets.Save()))
        t.session:setCombat(false)
        t.session:flush(400)
        assert.is_nil(t.ns.Presets.State().waits)
        same(first, t.state())
        t.undo()
        same(second, t.state())
        assert.equals("", t.errors())
    end)

    it("goes back whole after a reload in the middle of it", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        local second = t.state()
        local hold = t.ns.InfoBar.Hold
        t.ns.InfoBar.Hold = function(on)
            hold(on)
            t.session:setCombat(on)
        end
        t.start(look.id, true)
        t.session:flush(400)
        t = t.again()
        assert.equals(true, t.ns.Presets.Halfway())
        t.undo()
        assert.equals(false, t.ns.Presets.Halfway())
        same(second, t.state())
        assert.equals("", t.errors())
    end)

    it("keeps the way back of a layout that was stopped when another preset is used after it", function()
        for _, full in ipairs({ true, false }) do
            local t = arranged()
            local look = t.full("Mine")
            changeAll(t)
            local second = t.state()
            local hold, apply = t.ns.InfoBar.Hold, t.dui.Movers.Apply
            t.ns.InfoBar.Hold = function(on)
                hold(on)
                t.session:setCombat(on)
            end
            t.start(look.id, true)
            t.session:flush(400)
            t.ns.InfoBar.Hold, t.dui.Movers.Apply = hold, apply
            t = t.again()
            t.use(full and look.id or "forge", full)
            assert.equals(not full, t.ns.Presets.Halfway())
            t.undo()
            same(second, t.state())
            assert.equals(false, t.ns.Presets.Halfway())
        end
    end)

    it("starts neither in a fight nor while frames are unlocked", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        t.dui.fake.unlocked = true
        assert.equals("unlock", t.ns.Presets.LayoutWhy(look))
        local before = t.state()
        assert.equals(false, t.start(look.id, true))
        t.dui.fake.unlocked = false
        t.session:setCombat(true)
        assert.equals(false, t.start(look.id, true))
        t.session:setCombat(false)
        t.session:flush(50)
        same(before, t.state())
    end)

    it("leaves locked frames and names them, and never touches those of others", function()
        local t = arranged()
        t.move("plugin.Other.thing", 1, 2)
        local look = t.full("Mine")
        assert.is_nil(look.layout.spots["plugin.Other.thing"])
        assert.is_nil(look.layout.spots["game.loot"])
        changeAll(t)
        t.general.frameLocks = { ["unitframes.player"] = true }
        t.use(look.id, true)
        assert.equals("Player (locked in DaylightUI)", words(t.ns.Presets.result.notes))
        assert.equals(10, t.positions["unitframes.player"][1])
        assert.equals(300, t.positions.chat[1])
        assert.equals(false, t.ns.Presets.State().changed)
        t.undo()
        assert.equals("", words(t.ns.Presets.result.notes))
        assert.equals(10, t.positions["unitframes.player"][1])
        assert.is_nil(t.positions.chat)
    end)

    it("writes a switch that DaylightUI shows the other way round", function()
        for _, attached in ipairs({ true, false }) do
            local t = arranged()
            t.set("UnitFrames", "swing.attach", attached)
            t.set("UnitFrames", "swing.width", 250)
            local look = t.full("Mine")
            t.set("UnitFrames", "swing.attach", not attached)
            t.set("UnitFrames", "swing.width", 300)
            t.use(look.id, true)
            assert.equals(attached, t.get("UnitFrames", "swing.attach"))
            assert.equals(attached and 300 or 250, t.get("UnitFrames", "swing.width"))
            assert.equals(false, t.ns.Presets.State().changed)
            t.undo()
            assert.equals(not attached, t.get("UnitFrames", "swing.attach"))
            assert.equals(300, t.get("UnitFrames", "swing.width"))
        end
    end)

    it("writes sizes that are gray until a switch is off, both ways", function()
        local t = arranged()
        local look = t.full("Mine")
        t.set("Chat", "width", 500)
        t.set("Chat", "matchInfo", true)
        t.set("UnitFrames", "swing.attach", false)
        t.set("UnitFrames", "swing.inCast", true)
        local second = t.state()
        t.use(look.id, true)
        assert.equals(400, t.get("Chat", "width"))
        assert.equals(false, t.get("Chat", "matchInfo"))
        assert.equals(true, t.get("UnitFrames", "swing.attach"))
        assert.equals(false, t.get("UnitFrames", "swing.inCast"))
        assert.equals("", words(t.ns.Presets.result.notes))
        t.undo()
        same(second, t.state())
        assert.equals("", words(t.ns.Presets.result.notes))
    end)

    it("puts all back when something fails in the middle, and says so", function()
        local t = arranged()
        t.ours("ring", "gem")
        local look = t.full("Mine")
        changeAll(t)
        t.use("forge")
        local before, earlier = t.state(), L.text(t.ns.Get("presets.before"))
        local looks = t.values()
        local apply = t.dui.Movers.Apply
        t.dui.Movers.Apply = function(key)
            if key == "unitframes.player" then
                error("broken by an update")
            end
            apply(key)
        end
        t.use(look.id, true)
        same(before, t.state())
        for key, value in pairs(t.values()) do
            assert.equals(looks[key], value)
        end
        assert.truthy(t.ns.Presets.result.refused)
        assert.equals(true, t.ns.Presets.result.back)
        assert.equals(earlier, L.text(t.ns.Get("presets.before")))
        assert.equals("forge", t.ns.Get("presets.used"))
        assert.truthy(t.errors():find("broken by an update", 1, true))
        assert.equals(false, t.ns.Layout.CanMove())
        -- Sizes and the rest still work.
        t.use(look.id, true)
        assert.equals(90, t.get("UnitFrames", "raid.width"))
        assert.truthy(words(t.ns.Presets.result.notes):find("Positions", 1, true))
        assert.equals(10, t.positions["unitframes.player"][1])
    end)

    it("keeps the earlier way back when DaylightUI refuses the look", function()
        local t = arranged()
        local look = t.full("Mine")
        t.use("forge")
        local before, state = L.text(t.ns.Get("presets.before")), t.state()
        t.dui.fake.refuse["general.barTexture"] = "refused"
        t.use(look.id, true)
        assert.truthy(t.ns.Presets.result.refused)
        assert.equals(before, L.text(t.ns.Get("presets.before")))
        same(state, t.state())
    end)

    it("keeps the earlier way back when nothing has to change", function()
        local t = arranged()
        t.use("forge")
        local look = t.full("Mine")
        local before = L.text(t.ns.Get("presets.before"))
        t.use(look.id, true)
        assert.equals(before, L.text(t.ns.Get("presets.before")))
    end)

    it("writes nothing into another profile", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        local hold = t.ns.InfoBar.Hold
        t.ns.InfoBar.Hold = function(on)
            hold(on)
            if on then
                t.switchProfile()
            end
        end
        t.start(look.id, true)
        local pending = L.text(t.ns.Get("presets.before"))
        t.session:flush(400)
        assert.equals("{}", L.text(t.saved.profile.positions))
        assert.equals(true, t.ns.Presets.result.stopped)
        assert.equals(pending, L.text(t.ns.Get("presets.before")))
        assert.equals(true, t.ns.Get("presets.before").layout.pending)
        assert.equals("", t.errors())
        assert.falsy(t.ns.Presets.State().busy)
    end)

    it("writes a spot once more when DaylightUI saved another one after it", function()
        local t = arranged()
        local look = t.full("Mine")
        t.move("chat", 1, 1)
        local apply, moved = t.dui.Movers.Apply, false
        t.dui.Movers.Apply = function(key)
            apply(key)
            if key == "chat" and not moved then
                moved = true
                t.env.C_Timer.After(0, function()
                    t.positions.chat[1] = 77
                end)
            end
        end
        t.use(look.id, true)
        assert.equals(true, moved)
        assert.equals(300, t.positions.chat[1])
    end)

    it("leaves what the player changed since, and names it", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        t.use(look.id, true)
        t.move("chat", 111, 112)
        t.set("UnitFrames", "raid.width", 77)
        t.ours("infoBar.places.b1.s5", { "clock", "durability" })
        t.ours("infoBar.places.b2.s3", {})
        assert.equals(true, t.ns.Presets.State().changed)
        t.undo()
        assert.equals(111, t.positions.chat[1])
        assert.equals(77, t.get("UnitFrames", "raid.width"))
        assert.equals(10, t.positions["unitframes.player"][1])
        assert.equals(60, t.get("UnitFrames", "raid.height"))
        -- The items are one thing: none of them is lost.
        assert.equals("{1=clock 2=durability}", L.text(t.ns.Get("infoBar.places.b1.s5")))
        local stays = words(t.ns.Presets.result.stays)
        for _, one in ipairs({ "Chat", "Info Bar", "Sizes of Unit Frames" }) do
            assert.truthy(stays:find(one, 1, true), one)
        end
        assert.is_nil(t.ns.Presets.CanUndo())
    end)

    it("names a part of DaylightUI that is off, and keeps its way back", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        t.use(look.id, true)
        t.dui.fake.modules.UnitFrames.enabled = false
        t.undo()
        assert.truthy(words(t.ns.Presets.result.notes):find("that part of DaylightUI is off", 1, true))
        assert.equals("Mine", t.ns.Presets.CanUndo())
        t.dui.fake.modules.UnitFrames.enabled = true
        t.undo()
        assert.equals(120, t.get("UnitFrames", "raid.width"))
        assert.is_nil(t.ns.Presets.CanUndo())
        t.dui.fake.modules.UnitFrames.enabled = false
        t.use(look.id, true)
        assert.truthy(words(t.ns.Presets.result.notes):find("of Unit Frames (that part of DaylightUI is off)", 1, true))
    end)

    it("does without positions where DaylightUI's own code is another", function()
        local t = arranged()
        local whole = t.full("Whole")
        changeAll(t)
        t.dui.Movers.DefaultSpot = nil
        assert.equals(false, t.ns.Layout.CanMove())
        local look = t.full("Sizes")
        assert.is_nil(next(look.layout.spots))
        local spots = t.spots()
        t.use(whole.id, true)
        assert.equals(spots, t.spots())
        assert.equals("top", t.ns.Get("infoBar.bars.b1.place")) -- where a bar stands is a position
        assert.equals(90, t.get("UnitFrames", "raid.width"))
        assert.equals(
            "Positions (this version of DaylightUI does not let Lustre move frames)",
            words(t.ns.Presets.result.notes)
        )
        assert.equals("", t.errors())
    end)

    it("offers only the look on another screen", function()
        local t = arranged()
        local look = t.full("Mine")
        t.env.UIParent:SetSize(t.env.UIParent:GetWidth(), t.env.UIParent:GetHeight() * 1.2)
        assert.equals("screen", t.ns.Presets.LayoutWhy(look))
        local before = t.state()
        assert.equals(false, t.start(look.id, true))
        same(before, t.state())
    end)

    it("is still there when the limits of a text would not take it", function()
        local t = arranged()
        local Plain = t.ns.PresetText.Plain
        t.ns.PresetText.Plain = function()
            return false
        end
        local look, why = t.ns.Presets.Save({ name = "Big", full = true })
        assert.is_nil(look)
        assert.equals("big", why)
        t.ns.PresetText.Plain = Plain
        assert.equals(0, #t.ns.Presets.Own())
    end)

    it("changes its kind when it is saved over", function()
        local t = arranged()
        local look = t.ns.Presets.Save({ name = "One" })
        assert.is_nil(look.layout)
        look = t.ns.Presets.Save({ id = look.id, full = true })
        assert.truthy(look.layout)
        assert.truthy(t.ns.Presets.Save(look.id).layout)
        look = t.ns.Presets.Save({ id = look.id, full = false })
        assert.is_nil(look.layout)
        assert.equals("One", look.name)
    end)

    it("comes back with its layout after it was deleted, also after a reload", function()
        local t = arranged()
        t.full("One")
        local two = t.full("Two")
        t.full("Three")
        t.ns.Presets.Delete(two.id)
        t = t.again()
        assert.equals(2, #t.ns.Presets.Own())
        local done, name = t.ns.Presets.BringBack()
        assert.equals(true, done)
        assert.equals("Two", name)
        assert.equals("Two", t.ns.Presets.Own()[2].name)
        assert.truthy(t.ns.Presets.Own()[2].layout)
        assert.is_nil(t.ns.Presets.Removed())
    end)

    it("writes no size into another profile either", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        t.env.GetTimePreciseSec = function() -- one write a frame
            t.clock = (t.clock or 0) + 1
            return t.clock
        end
        local hold = t.ns.InfoBar.Hold
        t.ns.InfoBar.Hold = function(on)
            hold(on)
            if on then
                t.env.C_Timer.After(0, t.switchProfile)
            end
        end
        t.start(look.id, true)
        t.session:flush(400)
        assert.equals(true, t.ns.Presets.result.stopped)
        assert.equals(120, t.get("UnitFrames", "raid.width"))
        assert.equals("{}", L.text(t.saved.profile.positions))
        assert.falsy(t.ns.Presets.State().busy)
    end)

    it("leaves a locked Info Bar at its place and its spot", function()
        local t = arranged()
        local look = t.full("Mine") -- bar 1 at the bottom
        t.ns.InfoBar.SetPlace("b1", "top")
        t.session:flush(20)
        t.move("plugin.Lustre.infobar1", 12, 340)
        t.general.frameLocks = { ["plugin.Lustre.infobar1"] = true }
        t.use(look.id, true)
        assert.equals("top", t.ns.Get("infoBar.bars.b1.place"))
        assert.truthy(words(t.ns.Presets.result.notes):find("(locked in DaylightUI)", 1, true))
        assert.equals(false, t.ns.Presets.State().changed)
        t.undo()
        assert.equals("top", t.ns.Get("infoBar.bars.b1.place"))
        assert.equals("", t.errors())
    end)

    it("knows where a bar of an old profile stands", function()
        local t = arranged()
        t.ns.Set("infoBar.bars.b1.edge", "top")
        local look = t.full("Old")
        assert.equals("top", look.layout.ours["infoBar.bars.b1.place"])
    end)

    it("brings a frame back that DaylightUI saved by another corner since", function()
        local t = arranged()
        local look = t.full("Mine")
        t.move("unitframes.raid", 0, 0)
        t.use(look.id, true)
        t.move("unitframes.raid", -400, 50, "BOTTOMLEFT", -440, 30)
        t.undo()
        assert.equals("", words(t.ns.Presets.result.stays))
        assert.equals(0, t.positions["unitframes.raid"][1])
    end)

    it("does not bring back an old arrangement over what the player made after a stop", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        local hold = t.ns.InfoBar.Hold
        t.ns.InfoBar.Hold = function(on)
            hold(on)
            t.session:setCombat(on)
        end
        t.start(look.id, true)
        t.session:flush(400)
        t = t.again()
        t.move("chat", 123, 45)
        t.set("UnitFrames", "raid.width", 66)
        t.use(look.id, true)
        assert.equals(300, t.positions.chat[1])
        t.undo()
        assert.equals(123, t.positions.chat[1])
        assert.equals(66, t.get("UnitFrames", "raid.width"))
        assert.equals(10, t.positions["unitframes.player"][1])
    end)

    it("finishes an Undo that a reload stopped in the middle, and still leaves what the player changed", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        local second = t.state()
        t.use(look.id, true)
        t.move("unitframes.swing", 50, 60)
        local hold = t.ns.InfoBar.Hold
        t.ns.InfoBar.Hold = function(on)
            hold(on)
            t.session:setCombat(on)
        end
        t.ns.Presets.Undo()
        t.session:flush(400)
        assert.equals("fight", t.ns.Presets.State().waits)
        t = t.again()
        assert.equals(true, t.ns.Presets.Halfway())
        t.undo()
        assert.equals(50, t.positions["unitframes.swing"][1])
        t.move("unitframes.swing", 5, 5)
        same(second, t.state())
        assert.equals(false, t.ns.Presets.Halfway())
        assert.is_nil(t.ns.Presets.CanUndo())
    end)

    it("does not say for ever that it was not finished when one frame cannot go back", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        local hold = t.ns.InfoBar.Hold
        t.ns.InfoBar.Hold = function(on)
            hold(on)
            t.session:setCombat(on)
        end
        t.start(look.id, true)
        t.session:flush(400)
        t = t.again()
        t.general.frameLocks = { ["unitframes.player"] = true }
        t.positions["unitframes.player"] = { -210, -120 }
        t.undo()
        assert.equals("Player (locked in DaylightUI)", words(t.ns.Presets.result.notes))
        assert.equals(false, t.ns.Presets.Halfway())
        t.general.frameLocks = {}
        t.undo()
        assert.equals(10, t.positions["unitframes.player"][1])
        assert.is_nil(t.ns.Presets.CanUndo())
    end)

    it("can be used again after an error of ours at the end of it", function()
        local t = arranged()
        local look = t.full("Mine")
        changeAll(t)
        local second = t.state()
        local read, count = t.ns.Layout.Read, 0
        t.ns.Layout.Read = function(like)
            count = count + 1
            if count == 2 then
                error("a fault of ours")
            end
            return read(like)
        end
        t.use(look.id, true)
        assert.falsy(t.ns.Presets.State().busy)
        assert.equals(true, t.ns.Presets.Halfway())
        t.undo()
        same(second, t.state())
        assert.truthy(t.errors():find("a fault of ours", 1, true))
    end)

    it("saves no Full preset when the spots cannot be read", function()
        local t = arranged()
        t.dui.Movers.Keys = function()
            error("broken")
        end
        local look, why = t.ns.Presets.Save({ name = "Half", full = true })
        assert.is_nil(look)
        assert.equals("spots", why)
        assert.equals(0, #t.ns.Presets.Own())
    end)

    it("comes back under another name when its own is taken", function()
        local t = arranged()
        local one = t.full("One")
        t.ns.Presets.Delete(one.id)
        t.full("One")
        local _, name = t.ns.Presets.BringBack()
        assert.equals("One 2", name)
        assert.equals(2, #t.ns.Presets.Own())
    end)

    it("keeps the way back of a layout that was stopped after its last write", function()
        local t = arranged()
        t.ours("ring", "gem")
        local look = t.full("Mine")
        changeAll(t)
        local second = t.state()
        t.use(look.id, true)
        local before = t.ns.InfoBar.Copy(t.ns.Get("presets.before"))
        before.layout.pending = true
        t.ns.Set("presets.before", before)
        t = t.again()
        t.ours("ring", "none")
        t.use(look.id, true) -- only the look has something to change
        assert.equals(false, t.ns.Presets.Halfway())
        t.undo()
        same(second, t.state())
    end)

    it("writes a size again that changed with another one", function()
        local t = arranged()
        local look = t.full("Mine")
        t.set("UnitFrames", "raid.width", 120)
        local set = t.ns.me.SetSetting
        t.ns.me.SetSetting = function(scope, path, value)
            local ok, why = set(scope, path, value)
            if path == "raid.width" then
                t.dui.fake.playerSets("UnitFrames", "raid.height", 99)
            end
            return ok, why
        end
        t.use(look.id, true)
        assert.equals(90, t.get("UnitFrames", "raid.width"))
        assert.equals(40, t.get("UnitFrames", "raid.height"))
    end)
end)
