-- Whole looks (addons/Lustre/Presets/): every id in them, what using one writes, Undo, and the player's own looks.
local P = dofile("tests/stubs/presets.lua")

local function differ(a, b)
    local out = {}
    for key, value in pairs(a) do
        if b[key] ~= value then
            out[#out + 1] = key .. "=" .. tostring(value) .. "/" .. tostring(b[key])
        end
    end
    for key, value in pairs(b) do
        if a[key] == nil then
            out[#out + 1] = key .. "=nil/" .. tostring(value)
        end
    end
    table.sort(out)
    return table.concat(out, "\n")
end

local function words(notes)
    local out = {}
    for i, note in ipairs(notes or {}) do
        out[i] = note.words .. (note.why and " (" .. note.why .. ")" or "")
    end
    return table.concat(out, ", ")
end

local function gradientOf(ns, key)
    for _, gradient in ipairs(ns.GradientData.gradients) do
        if gradient.key == key then
            return gradient
        end
    end
end

local function holds(it, id, key)
    return it.ns.Places.Holds(it.ns.Places.Find(id), { gradient = gradientOf(it.ns, key) })
end

describe("The looks of Lustre", function()
    it("name only settings and ids that exist", function()
        local t = P.boot(Harness)
        local Rules, seen = t.ns.PresetRules, {}
        assert.equals(11, #t.ns.PresetLooks)
        for _, look in ipairs(t.ns.PresetLooks) do
            assert.is_nil(seen[look.id])
            seen[look.id] = true
            assert.truthy(#look.name <= t.ns.Presets.NAME_LETTERS and #look.line > 10)
            for key, value in pairs(look.set) do
                local rule = assert(Rules.Find(key), look.id .. " has " .. key)
                assert(Rules.Check(rule, value) ~= nil, look.id .. ": " .. key .. " = " .. tostring(value))
                if rule.scope then
                    local _, row = t.ns.Places.Writable(rule.scope, rule.path)
                    local found = false
                    for _, choice in ipairs(row.choices) do
                        found = found or choice.key == value
                    end
                    assert(found, look.id .. ": " .. key .. " = " .. value .. " is in no menu")
                end
            end
            -- A ring and a circle cannot both show, so each look says which.
            local ring, circle = look.set.ring ~= nil, look.set.circle ~= nil
            assert.falsy(ring and circle)
            assert.equals(ring and "ring" or circle and "circle" or nil, look.set.portraitLast)
        end
        assert.equals("", table.concat(t.session.world.errors, "\n"))
    end)

    it("have a default for every setting, and every setting a part", function()
        local t = P.boot(Harness)
        local parts = {}
        for _, part in ipairs(t.ns.PresetRules.PARTS) do
            parts[part.id] = 0
            assert.equals("boolean", type(t.ns.Default("presets.parts." .. part.id)))
        end
        for _, rule in ipairs(t.ns.PresetRules.LIST) do
            parts[rule.part] = parts[rule.part] + 1
            local at = t.ns.PresetRules.Setting(rule)
            if at and at.key then
                assert(at.absent ~= nil, rule.key .. " has no default")
                assert(t.ns.PresetRules.Check(rule, at.absent) ~= nil, rule.key .. ": its default is no value")
            end
            local place = t.ns.PresetRules.Place(rule)
            if not place or t.get(place.scope, place.mode) ~= nil then -- (the double has two of DaylightUI's frames)
                assert(t.ns.PresetRules.Holds(rule, nil), rule.key .. " is not the default at the start")
            end
        end
        for part, count in pairs(parts) do
            assert(count > 0, part .. " is empty")
        end
    end)
end)

describe("Using a look", function()
    it("writes every part that is on, and leaves health alone", function()
        local t = P.boot(Harness)
        assert.equals(true, t.use("forge"))
        for _, id in ipairs({ "accent", "UnitFrames:casts.fill", "InfoPanel:xp.color" }) do
            assert(holds(t, id, "pop-molten-core"), id)
        end
        assert.equals("classGradient", t.get("UnitFrames", "colors.health"))
        assert.equals("Lustre:metal", t.get("general", "shellStyle"))
        assert.equals("lsm:Lustre Ember", t.get("general", "barTexture"))
        assert.equals("Lustre:settle", t.get("general", "windowMotion"))
        assert.equals("Lustre:cinders", t.get("general", "buttonGlow"))
        assert.equals("ingot", t.ns.Get("finish"))
        assert.equals("radial-polished-copper", t.ns.Get("borderMetal"))
        assert.equals("drake", t.ns.Get("eliteArt"))
        assert.equals(true, t.ns.Get("cursor.around.on"))
        assert.equals("metal:copper", t.ns.Get("arrows.all.metal"))
        assert.equals("metal", t.ns.Get("infoBar.bars.b3.look"))
        assert.equals(false, t.ns.Get("infoBar.on"))
        assert.equals("wings", t.ns.Get("banners.rep.style"))
        local state = t.ns.Presets.State()
        assert.equals("forge", state.look.id)
        assert.equals(false, state.changed)
        assert.equals(0, #t.ns.Presets.result.notes)
        assert.equals("", table.concat(t.session.world.errors, "\n"))
    end)

    it("writes the border style last", function()
        local t = P.boot(Harness)
        t.use("forge")
        local writes = t.dui.fake.writes
        assert.equals("shellStyle", writes[#writes].path)
    end)

    it("gives the same result whatever was there before", function()
        local straight, over = P.boot(Harness), P.boot(Harness)
        straight.use("library")
        for _, look in ipairs(over.ns.PresetLooks) do
            over.use(look.id)
        end
        over.use("library")
        -- The third and later colors of a gradient may be left from another look; values() reads only those in use.
        assert.equals("", differ(straight.values(), over.values()))
    end)

    it("colors health bars once the player asks for it, and touches nothing of a part that is off", function()
        local t = P.boot(Harness)
        t.ns.Set("presets.readyBars", true)
        for _, part in ipairs({ "colors", "casts", "texture", "borders", "portraits", "cursor", "power" }) do
            t.ns.Set("presets.parts." .. part, false)
        end
        local before = t.values()
        t.use("forge")
        assert(holds(t, "UnitFrames:colors.health", "pop-molten-core"))
        local after = t.values()
        for _, rule in ipairs(t.ns.PresetRules.LIST) do
            local at = t.ns.PresetRules.Setting(rule)
            if at and not t.ns.Presets.PartIsOn(rule.part) then
                local key = at.key or rule.key
                assert.equals(before[key], after[key])
            end
        end
        assert.equals("classGradient", t.get("general", "accent"))
        assert.equals(false, t.ns.Presets.State().changed)
    end)

    it("leaves out and names what DaylightUI does not take now", function()
        local t = P.boot(Harness, { general = { motion = false } })
        t.dui.fake.modules.InfoPanel.enabled = false
        t.use("grove")
        local off = "animations are off in DaylightUI"
        assert.equals(
            "Experience bar (that part of DaylightUI is off), Window motion ("
                .. off
                .. "), Button glow ("
                .. off
                .. ")",
            words(t.ns.Presets.result.notes)
        )
        assert.equals("Lustre:bezel", t.get("general", "shellStyle"))
        assert.equals("glide", t.get("general", "windowMotion"))
        assert.equals(false, t.ns.Presets.State().changed)
    end)

    it("leaves out a part of ours that stopped after an error", function()
        local t = P.boot(Harness)
        t.ns.cursorError = "x"
        t.use("forge")
        assert.equals("Cursor (it stopped after an error in Lustre)", words(t.ns.Presets.result.notes))
        assert.equals(false, t.ns.Get("cursor.around.on"))
    end)

    it("turns on what a border needs to be seen, and the accent over borders off", function()
        local t = P.boot(Harness, {
            general = { heavyBorder = false, borderPx = 1, gradientBorder = true },
        })
        local before = t.values()
        t.use("oath")
        assert.equals(true, t.get("general", "heavyBorder"))
        assert.equals(8, t.get("general", "borderPx"))
        assert.equals(false, t.get("general", "gradientBorder"))
        t.undo()
        assert.equals("", differ(before, t.values()))
    end)

    it("does not stop at a switch that is gray once the accent is one color", function()
        local t = P.boot(Harness, { general = { accent = "class", gradientBorder = true } })
        t.ns.Set("presets.parts.colors", false)
        t.use("oath")
        assert.is_nil(t.ns.Presets.result.refused)
        assert.equals("Lustre:metal", t.get("general", "shellStyle"))
    end)

    it("puts everything back when DaylightUI refuses a write in the middle", function()
        local t = P.boot(Harness)
        local before = t.values()
        t.dui.fake.refuse["UnitFrames.casts.customGradient.c2"] = "refused"
        t.use("tide")
        assert.equals("DaylightUI refused the change", t.ns.Presets.result.refused)
        assert.equals(true, t.ns.Presets.result.back)
        assert.equals("", differ(before, t.values()))
        assert.is_nil(t.ns.Presets.CanUndo())
        assert.equals("", t.ns.Get("presets.used"))
        assert.is_nil(next(t.ns.Get("gradientBefore")))
    end)

    it("does nothing in a fight, and nothing while it works", function()
        local t = P.boot(Harness)
        t.session:setCombat(true)
        local writes = #t.dui.fake.writes
        assert.equals(false, t.use("forge"))
        assert.equals(writes, #t.dui.fake.writes)
        t.session:setCombat(false)
        t.env.GetTimePreciseSec = (function()
            local now = 0
            return function()
                now = now + 1 -- every write uses up its frame
                return now
            end
        end)()
        local Presets = t.ns.Presets
        assert.equals(true, Presets.Use(Presets.Find("forge")))
        assert.equals(true, Presets.State().busy)
        assert.equals(false, Presets.Use(Presets.Find("neon")))
        assert.equals(false, Presets.Undo())
        t.session:flush(500)
        assert.equals("forge", Presets.State().look.id)
    end)

    it("gives each class the first circle of its own", function()
        for _, class in ipairs({
            "WARRIOR",
            "PALADIN",
            "HUNTER",
            "ROGUE",
            "PRIEST",
            "SHAMAN",
            "MAGE",
            "WARLOCK",
            "DRUID",
        }) do
            local t = P.boot(Harness, { class = class })
            t.use("arcana")
            local Circles = t.ns.Circles
            local first = Circles.StylesFor(class)[1]
            assert.equals(first.id, Circles.Picked(class))
            assert.equals("circle", t.ns.Get("portraitLast"))
            assert.equals("none", t.ns.Get("ring"))
            assert.equals(false, t.ns.Presets.State().changed)
        end
    end)

    it("says so once the player changes something", function()
        local t = P.boot(Harness)
        t.use("forge")
        t.ns.Set("ring", "twin")
        assert.equals(true, t.ns.Presets.State().changed)
    end)
end)

describe("Undo of a look", function()
    local MINE = {
        general = { accent = "customGradient", barTexture = "lsm:Lustre Tide", shellStyle = "Lustre:jewel" },
        lustre = { ring = "rope", finish = "satin", borderGems = "accent", cursor = { trail = { on = true } } },
    }

    it("gives back every value, for every look", function()
        local t = P.boot(Harness, MINE)
        t.ns.Set("presets.readyBars", true)
        local before = t.values()
        for _, look in ipairs(t.ns.PresetLooks) do
            t.use(look.id)
            assert.equals(look.name, t.ns.Presets.CanUndo())
            assert.equals(true, t.undo())
            assert.equals("", differ(before, t.values()))
            assert.is_nil(t.ns.Presets.CanUndo())
            assert.equals("", t.ns.Get("presets.used"))
            assert.equals(false, t.undo())
        end
        assert.equals("", table.concat(t.session.world.errors, "\n"))
    end)

    it("works after a reload", function()
        local t = P.boot(Harness, MINE)
        local before = t.values()
        t.use("neon")
        t = t.reload()
        assert.equals("Neon Nights", t.ns.Presets.CanUndo())
        t.undo()
        assert.equals("", differ(before, t.values()))
    end)

    it("leaves what the player changed since, and a gradient goes back whole or not at all", function()
        local t = P.boot(Harness, MINE)
        local before = t.values()
        t.use("frost")
        t.ns.Set("cursor.around.look", "runes")
        t.dui.fake.playerSets("general", "accentGradient.c2", { 0, 0, 0 })
        local accent = { t.get("general", "accentGradient.c1")[1], t.get("general", "accentGradient.count") }
        t.undo()
        assert.equals("Accent color, Cursor", words(t.ns.Presets.result.stays))
        assert.equals("runes", t.ns.Get("cursor.around.look"))
        assert.equals(false, t.ns.Get("cursor.around.on"))
        assert.equals(accent[1], t.get("general", "accentGradient.c1")[1])
        assert.equals(accent[2], t.get("general", "accentGradient.count"))
        assert.equals(before["general:shellStyle"], t.get("general", "shellStyle"))
        assert.equals("rope", t.ns.Get("ring"))
    end)

    it("goes back one look, not further", function()
        local t = P.boot(Harness, MINE)
        t.use("forge")
        local first = t.values()
        t.use("neon")
        t.undo()
        assert.equals("", differ(first, t.values()))
        assert.equals("forge", t.ns.Presets.State().look.id)
        assert.equals(false, t.ns.Presets.State().changed)
        assert.is_nil(t.ns.Presets.CanUndo())
    end)

    it("keeps for another try what cannot go back now", function()
        local t = P.boot(Harness, MINE)
        local before = t.values()
        t.use("forge")
        t.dui.fake.playerSets("general", "motion", false)
        t.dui.fake.modules.UnitFrames.enabled = false
        t.undo()
        assert.equals("Lustre:settle", t.get("general", "windowMotion"))
        assert.truthy(words(t.ns.Presets.result.notes):find("Window motion (animations are off", 1, true))
        assert.truthy(words(t.ns.Presets.result.notes):find("Cast bars (that part of DaylightUI is off", 1, true))
        assert.equals("rope", t.ns.Get("ring"))
        t.dui.fake.playerSets("general", "motion", true)
        t.dui.fake.modules.UnitFrames.enabled = true
        t.ns.Places.Forget()
        assert.equals("Molten Forge", t.ns.Presets.CanUndo())
        t.undo()
        assert.equals("", differ(before, t.values()))
        assert.is_nil(t.ns.Presets.CanUndo())
    end)

    it("keeps a texture with a 3D look in its name as the two it is", function()
        local t = P.boot(Harness, { general = { barTexture = "lsm:Lustre Fire (Tube)" } })
        t.use("forge")
        t.undo()
        assert.is_nil(t.ns.Presets.result.refused)
        assert.equals("lsm:Lustre Fire", t.get("general", "barTexture"))
        assert.equals("tube", t.ns.Get("finish"))
    end)

    it("leaves a 3D look the player picked since, also when the old texture had one in its name", function()
        local t = P.boot(Harness, { general = { barTexture = "lsm:Lustre Fire (Tube)" } })
        t.use("forge")
        t.ns.Set("finish", "satin")
        t.undo()
        assert.equals("3D look", words(t.ns.Presets.result.stays))
        assert.equals("lsm:Lustre Fire", t.get("general", "barTexture"))
        assert.equals("satin", t.ns.Get("finish"))
    end)

    it("gives back the color of the class round the cursor and on banners", function()
        local t = P.boot(Harness)
        t.ns.Set("cursor.around.color", "class")
        t.ns.Set("banners.level.color", "class")
        t.use("forge")
        assert.equals("accent", t.ns.Get("cursor.around.color"))
        t.undo()
        assert.equals("class", t.ns.Get("cursor.around.color"))
        assert.equals("class", t.ns.Get("banners.level.color"))
    end)

    it("leaves the Color page's None as it was before Lustre", function()
        local t = P.boot(Harness)
        local Places = t.ns.Places
        t.use("forge")
        t.use("neon")
        Places.Pick(Places.Find("accent"), nil)
        t.session:flush(200)
        assert.equals("classGradient", t.get("general", "accent"))
        assert.equals(0.1, t.get("general", "accentGradient.c1")[1])
        assert.equals(false, Places.CanUndo() and t.ns.Presets.State().changed == false)
    end)

    it("does not write what a damaged or foreign way back asks for", function()
        local t = P.boot(Harness, {
            lustre = {
                presets = {
                    used = 5,
                    left = { 1, {} },
                    before = {
                        name = "|cffff0000Bad|r",
                        steps = {
                            { key = "infoBar.on", old = true, new = false },
                            { scope = "general", path = "motion", old = false, new = true },
                            { scope = "UnitFrames", path = "colors.health", old = "class", new = "classGradient" },
                            { place = "accent", scope = "general", path = "motion", old = false, new = true },
                            { place = "nowhere", scope = "general", path = "accent", old = "class" },
                            { key = "ring", old = "no such ring", new = "none" },
                            { key = "finish", old = {}, new = "none" },
                            "x",
                        },
                        places = "x",
                        ours = { ["general:accent"] = { before = { 1 } } },
                    },
                },
            },
        })
        assert.equals("Bad", t.ns.Presets.CanUndo())
        t.undo()
        assert.equals(0, #t.dui.fake.writes)
        assert.equals(false, t.ns.Get("infoBar.on"))
        assert.equals("none", t.ns.Get("ring"))
        assert.equals("", table.concat(t.session.world.errors, "\n"))
    end)

    it("works for another character with the same profile", function()
        local t = P.boot(Harness)
        t.use("arcana")
        t = t.reload({ class = "ROGUE" })
        t.undo()
        assert.equals("none", t.ns.Get("circles.Mage.design"))
    end)
end)

describe("The player's own looks", function()
    it("keep every part, and work on another character and another class", function()
        local t = P.boot(Harness)
        t.ns.Set("presets.readyBars", true)
        t.use("arcana")
        t.ns.Set("borderWidth", 1.5)
        t.dui.fake.playerSets("UnitFrames", "casts.fill", "customGradient")
        t.dui.fake.playerSets("UnitFrames", "casts.customGradient.c1", { 0.25, 0.5, 0.75 })
        local look = t.ns.Presets.Save()
        assert.equals("My look 1", look.name)
        assert.equals("class", look.set.circle)
        assert.equals(0.25, look.set["place:UnitFrames:casts.fill"].stops[1][1])
        assert.equals("rare-earth-celestial-amethyst", look.set["place:UnitFrames:colors.health"].gradient)
        local before = t.values()
        t = P.boot(Harness, { class = "PRIEST", db = P.copy(t.env.LustrePresetsDB) })
        t.use(look.id)
        local now = t.values()
        assert.equals(t.ns.Circles.StylesFor("PRIEST")[1].id, now["circles.Priest.design"])
        now["circles.Priest.design"], now["circles.Priest.gradient"] = nil, nil
        before["circles.Mage.design"], before["circles.Mage.gradient"] = nil, nil
        assert.equals("", differ(before, now))
        assert.equals(false, t.ns.Presets.State().changed)
    end)

    it("save a texture with a 3D look in its name as the two it is", function()
        local t = P.boot(Harness, { general = { barTexture = "lsm:Lustre Fire (Tube)" } })
        local set = t.ns.Presets.Save().set
        assert.equals("lsm:Lustre Fire", set["general:barTexture"])
        assert.equals("tube", set.finish)
    end)

    it("can be renamed, saved over and deleted, and there are thirty at most", function()
        local t = P.boot(Harness)
        local Presets = t.ns.Presets
        local first = Presets.Save()
        Presets.Rename(first.id, "|cffff0000Sturm\195\188berg|r  ")
        assert.equals("Sturm\195\188berg", Presets.Find(first.id).name)
        Presets.Rename(first.id, "|cffff0000|r")
        assert.equals("Sturm\195\188berg", Presets.Find(first.id).name)
        for key in pairs(Presets.Find(first.id).set) do -- all is as DaylightUI has it, but the bars are saved always
            assert(t.ns.PresetRules.Find(key).always, key)
        end
        t.ns.Set("ring", "gem")
        Presets.Save(first.id)
        assert.equals("gem", Presets.Find(first.id).set.ring)
        for _ = 2, 30 do
            assert.truthy(Presets.Save())
        end
        assert.equals(true, Presets.IsFull())
        assert.is_nil(Presets.Save())
        assert.is_nil(Presets.Add("More", {}))
        Presets.Delete("own:30")
        assert.equals(29, #Presets.Own())
        assert.equals("own:31", Presets.Save().id) -- a number is never used again
        assert.equals("My look 29", Presets.Find("own:31").name)
    end)

    it("may have a name of thirty letters in any script, as a text too", function()
        local t = P.boot(Harness)
        local Presets = t.ns.Presets
        for _, letter in ipairs({ "\234\176\128", "\240\159\148\165" }) do -- three and four bytes
            local id, name = Presets.Save().id, string.rep(letter, Presets.NAME_LETTERS)
            Presets.Rename(id, name)
            local look = assert(Presets.Find(id), "the look is gone")
            assert.equals(name, look.name)
            local back = assert(t.ns.PresetText.Unpack(t.ns.PresetText.Pack(look)))
            assert.equals(name, back.name)
        end
    end)

    it("bring every color of health, power and cast bars back, in all of DaylightUI's ways to color them", function()
        local A, B, C, D = { 0.1, 0.9, 0.2 }, { 0.8, 0.1, 0.7 }, { 0.2, 0.3, 0.4 }, { 0.6, 0.5, 0.1 }
        local ways = {
            { -- one color each
                { "UnitFrames", "colors.health", "custom" },
                { "UnitFrames", "colors.healthColor", A },
                { "UnitFrames", "colors.power", "custom" },
                { "UnitFrames", "colors.powerColor", B },
                { "UnitFrames", "casts.fill", "plain" },
                { "UnitFrames", "casts.cast", A },
                { "UnitFrames", "casts.channel", B },
                { "UnitFrames", "targetCasts.cast", C },
                { "UnitFrames", "targetCasts.channel", D },
                { "Nameplates", "healthColor", "custom" },
                { "Nameplates", "healthCustom", C },
                { "Nameplates", "friendly.healthColor", "custom" },
                { "Nameplates", "friendly.healthCustom", D },
                { "Nameplates", "powerColor", "custom" },
                { "Nameplates", "powerCustom", A },
                { "Nameplates", "castColor", B },
            },
            { -- the class, the power type
                { "UnitFrames", "colors.health", "class" },
                { "UnitFrames", "colors.power", "gradient" },
                { "UnitFrames", "casts.classColor", true },
                { "Nameplates", "castFill", "pair" },
            },
            { -- gradients of the player's own, another for the target's cast bar, and frames of their own
                { "UnitFrames", "colors.health", "customGradient" },
                { "UnitFrames", "colors.healthGradient.count", 3 },
                { "UnitFrames", "colors.healthGradient.c1", A },
                { "UnitFrames", "colors.healthGradient.c3", B },
                { "UnitFrames", "colors.power", "customGradient" },
                { "UnitFrames", "colors.powerGradient.c2", C },
                { "UnitFrames", "casts.fill", "customGradient" },
                { "UnitFrames", "casts.customGradient.c1", D },
                { "UnitFrames", "targetCasts.customGradient.c2", A },
                { "UnitFrames", "player.colorHealth", "accent" },
                { "UnitFrames", "target.colorPower", "custom" },
                { "UnitFrames", "target.colorPowerCustom", D },
                { "Nameplates", "castFill", "customGradient" },
                { "Nameplates", "castGradient.c1", B },
            },
            {}, -- all as DaylightUI has it
        }
        for i, way in ipairs(ways) do
            local t = P.boot(Harness)
            for _, one in ipairs(way) do
                t.dui.fake.playerSets(one[1], one[2], one[3])
            end
            local mine = t.values()
            local id = t.ns.Presets.Save().id
            for j, other in ipairs(ways) do
                if i ~= j then
                    local u = P.boot(Harness, { db = P.copy(t.env.LustrePresetsDB) })
                    for _, one in ipairs(other) do
                        u.dui.fake.playerSets(one[1], one[2], one[3])
                    end
                    local theirs = u.values()
                    u.use(id)
                    -- Colors that the bars do not use now may be left: only what the look names has to be right.
                    assert.equals(false, u.ns.Presets.State().changed)
                    for _, one in ipairs(way) do
                        local key = one[1] .. ":" .. one[2]
                        assert(u.values()[key] == mine[key], i .. " over " .. j .. ": " .. key)
                    end
                    for _, mode in ipairs({
                        "UnitFrames:colors.health",
                        "UnitFrames:colors.power",
                        "UnitFrames:casts.fill",
                        "UnitFrames:player.colorHealth",
                        "UnitFrames:target.colorPower",
                        "Nameplates:healthColor",
                        "Nameplates:castFill",
                    }) do
                        assert(u.values()[mode] == mine[mode], i .. " over " .. j .. ": " .. mode)
                    end
                    u = u.reload()
                    u.undo()
                    assert.equals("", differ(theirs, u.values()))
                    assert.equals("", table.concat(u.session.world.errors, "\n"))
                end
            end
        end
    end)

    it("go through a text with the colors of their bars, and a text cannot bring in other settings", function()
        local t = P.boot(Harness)
        t.dui.fake.playerSets("UnitFrames", "casts.fill", "plain")
        t.dui.fake.playerSets("UnitFrames", "casts.cast", { 0.1, 0.9, 0.2 })
        local look = t.ns.Presets.Save()
        local back, left = t.ns.PresetText.Unpack(t.ns.PresetText.Pack(look))
        assert.equals(0, left)
        assert.equals(0.9, back.set["place:UnitFrames:casts.fill"].more["casts.cast"][2])
        local Rules = t.ns.PresetRules
        local casts = Rules.Find("place:UnitFrames:casts.fill")
        local value =
            Rules.Check(casts, { mode = "plain", more = { ["player.enabled"] = false, ["casts.cast"] = { 1, 0, 0 } } })
        assert.is_nil(value.more["player.enabled"])
        assert.equals(1, value.more["casts.cast"][1])
        for _, bad in ipairs({
            { mode = "plain", more = 5 },
            { mode = "plain", more = { ["casts.cast"] = { 2, 0, 0 } } },
            { mode = "plain", more = { ["casts.classColor"] = "yes" } },
            { mode = "customGradient", stops = { { 0, 0, 0 }, { 1, 1, 1 } }, stops2 = { { 0, 0, 0 } } },
        }) do
            assert.is_nil(Rules.Check(casts, bad))
        end
    end)

    it("from before the bars were saved leave health and power alone, until they are saved over", function()
        local db = {
            v = 1,
            next = 3,
            list = {
                { n = 1, name = "Old", set = { ring = "gem" } },
                { n = 2, name = "Colored", set = { ["place:UnitFrames:colors.health"] = { mode = "class" } } },
            },
        }
        local t = P.boot(Harness, { db = db })
        t.dui.fake.playerSets("UnitFrames", "colors.health", "custom")
        t.dui.fake.playerSets("UnitFrames", "colors.power", "gradient")
        t.dui.fake.playerSets("UnitFrames", "player.colorHealth", "accent")
        t.use("own:1")
        assert.equals("gem", t.ns.Get("ring"))
        assert.equals("custom", t.get("UnitFrames", "colors.health"))
        assert.equals("gradient", t.get("UnitFrames", "colors.power"))
        assert.equals("accent", t.get("UnitFrames", "player.colorHealth"))
        assert.equals(false, t.ns.Presets.State().changed)
        t.dui.fake.playerSets("UnitFrames", "colors.health", "class")
        assert.equals(false, t.ns.Presets.State().changed)
        t.ns.Presets.Save("own:1")
        assert.equals(false, t.ns.Presets.State().changed)
        t.dui.fake.playerSets("UnitFrames", "colors.health", "custom")
        assert.equals(true, t.ns.Presets.State().changed)
        t.use("own:2") -- what an old look does hold is used
        assert.equals("class", t.get("UnitFrames", "colors.health"))
        assert.equals("gradient", t.get("UnitFrames", "colors.power"))
    end)

    it("do not touch health or power while that switch is off", function()
        local t = P.boot(Harness)
        t.dui.fake.playerSets("UnitFrames", "colors.health", "class")
        t.dui.fake.playerSets("UnitFrames", "colors.power", "gradient")
        local id = t.ns.Presets.Save().id
        t.dui.fake.playerSets("UnitFrames", "colors.health", "custom")
        t.dui.fake.playerSets("UnitFrames", "colors.power", "custom")
        t.ns.Set("presets.parts.health", false)
        t.ns.Set("presets.parts.power", false)
        t.ns.Set("presets.readyBars", true)
        for _, one in ipairs({ id, "forge" }) do
            t.use(one)
            assert.equals("custom", t.get("UnitFrames", "colors.health"))
            assert.equals("custom", t.get("UnitFrames", "colors.power"))
            assert.equals(false, t.ns.Presets.State().changed)
        end
    end)

    it("all go with a reset, and come back with their numbers, also after a reload", function()
        local t = P.boot(Harness)
        local Presets = t.ns.Presets
        t.ns.Set("ring", "gem")
        Presets.Save()
        Presets.Save()
        Presets.RemoveOwn()
        assert.equals(0, #Presets.Own())
        assert.equals(2, Presets.Removed())
        assert.equals("own:3", Presets.Save().id)
        t = t.reload()
        Presets = t.ns.Presets
        assert.equals(2, Presets.Removed())
        assert.equals(true, Presets.BringBack())
        assert.equals("own:1", Presets.Own()[1].id)
        assert.equals("gem", Presets.Own()[1].set.ring)
        assert.equals("own:3", Presets.Own()[3].id)
        assert.is_nil(Presets.Removed())
        assert.equals(false, Presets.BringBack())
        -- A look used after the reset is taken back first.
        Presets.RemoveOwn()
        t.use("forge")
        assert.is_nil(Presets.Removed())
        t.undo()
        assert.equals(3, Presets.Removed())
        -- Nothing but an Undo brings them back: not a reset of all of Lustre, or another profile.
        t.ns.Set("presets.removed", 0)
        assert.equals(0, #Presets.Own())
        assert.equals("", table.concat(t.session.world.errors, "\n"))
    end)

    it("survive damaged saved data, which stays saved", function()
        for _, db in ipairs({ "x", { v = 1, list = 5, next = "a" }, { next = 0 / 0 } }) do
            local t = P.boot(Harness, { db = db })
            assert.equals(0, #t.ns.Presets.Own())
            assert.equals("own:1", t.ns.Presets.Save().id)
        end
        local deep = { { { { { { {} } } } } } }
        local t = P.boot(Harness, {
            db = {
                v = 1,
                next = 1,
                list = {
                    { n = 1, name = "Good", set = { ring = "gem", nothing = 1 } },
                    { n = 1, name = "The same number", set = {} },
                    { n = 1.5, name = "Half", set = {} },
                    { n = 3, name = "No set" },
                    { n = 4, name = "Deep", set = { ring = deep } },
                    "x",
                    { n = 7, name = {}, set = { ring = "gone", finish = "tube" } },
                },
            },
        })
        local own = t.ns.Presets.Own()
        assert.equals(2, #own)
        assert.equals("Good", own[1].name)
        assert.equals("My look 7", own[2].name)
        assert.equals(7, #t.env.LustrePresetsDB.list)
        t.ns.Set("ring", "rope")
        t.use("own:7")
        assert.equals("rope", t.ns.Get("ring")) -- what it wanted is not there any more
        assert.equals("Ring (this Lustre does not know it)", words(t.ns.Presets.result.notes))
        assert.equals("own:8", t.ns.Presets.Save().id)
    end)
end)
