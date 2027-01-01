-- Combat Text (addons/Lustre/CombatText/): the icons, the animations of critical hits, the painter on DaylightUI's
-- lines, and the lines of our own. Off means off; a line used again carries nothing over; secrets break nothing. The
-- page and the guess of a spell have specs of their own. How it looks is judged in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")

-- saved = settings under combatText. Answers { session, env, world, fake, ns, seen } and
--   line(opts)            a line as DaylightUI makes one: { frame, text, tick }
--   show(line, kind, more) DaylightUI shows it: { crit, warning }; school(line, mask) = the second call
--   frame(line)           the next frame of the game for that line
local function boot(saved, general)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, scripts = 0 }
    world.now = 100
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    env.GetInventoryItemTexture = function(_, slot)
        return it.slots and it.slots[slot]
    end
    env.BreakUpLargeNumbers = function(amount)
        return Harness.isSecret(amount) and amount or "full " .. amount
    end
    env.AbbreviateNumbers = function(amount)
        return Harness.isSecret(amount) and amount or "short " .. amount
    end
    general = general or {}
    general.accent, general.gradients = "daylight", { palette = "daylight", colors = {} }
    local dui = Daylight.install(session, { saved = { Lustre = { combatText = saved } }, general = general })
    it.dui, it.fake = dui, dui.fake
    it.ns = session:load("Lustre")
    dui.fake.login()
    session:flush()

    function it.painters()
        local n = 0
        for _, painter in ipairs(it.fake.painters) do
            n = n + (painter.kind == "combattext" and not painter.dead and 1 or 0)
        end
        return n
    end
    function it.line(justify, parent)
        local frame = env.CreateFrame("Frame", nil, parent or env.UIParent)
        frame:SetFrameLevel(5)
        local text = frame:CreateFontString(nil, "OVERLAY")
        text:SetFont("x.ttf", 20, "")
        text:SetText(Harness.secret(412)) -- measuring it is an error in the stubs
        text:SetJustifyH(justify or "RIGHT")
        local tick = frame:CreateTexture(nil, "ARTWORK")
        tick:Hide()
        return { frame = frame, text = text, tick = tick, parts = { text = text, tick = tick }, info = {} }
    end
    -- As DaylightUI does: one table for each line, filled again.
    local function paint(line, school)
        line.info.school = school
        it.fake.paint("combattext", line.frame, line.parts, line.info)
    end
    function it.show(line, kind, more)
        more = more or {}
        line.info.kind, line.info.crit, line.info.warning = kind, more.crit == true, more.warning
        line.frame:Show()
        paint(line)
    end
    it.school = paint
    function it.frame(line)
        for _, kid in ipairs(it.kids(line.frame)) do
            if kid:GetScript("OnUpdate") then
                session:script(kid, "OnUpdate", 0.02)
            end
        end
    end
    function it.set(key, value)
        it.ns.Set("combatText." .. key, value)
        session:flush()
    end

    -- Every frame, texture and animation made after the start, by parent.
    it.byParent, it.textures = {}, {}
    local create = env.CreateFrame
    env.CreateFrame = function(kind, name, parent, ...)
        local frame = create(kind, name, parent, ...)
        if parent then
            it.byParent[parent] = it.byParent[parent] or {}
            table.insert(it.byParent[parent], frame)
        end
        it.textures[frame] = {}
        local make = frame.CreateTexture
        frame.CreateTexture = function(...)
            local texture = make(...)
            table.insert(it.textures[frame], texture)
            return texture
        end
        return frame
    end
    function it.kids(frame)
        return it.byParent[frame] or {}
    end
    -- The files that show under a frame, without the numbers themselves.
    function it.files(frame, out)
        out = out or {}
        for _, kid in ipairs(it.kids(frame)) do
            if kid:IsShown() then
                for _, texture in ipairs(it.textures[kid]) do
                    if texture:IsShown() and texture:GetTexture() then
                        out[#out + 1] = tostring(texture:GetTexture())
                    end
                end
                it.files(kid, out)
            end
        end
        return out
    end
    function it.icon(line)
        for _, file in ipairs(it.files(line.frame)) do
            local name = string.match(file, "^Interface\\Icons\\(.+)$")
            if name then
                return name
            end
        end
    end
    function it.effect(line)
        for _, file in ipairs(it.files(line.frame)) do
            if not string.find(file, "Icons", 1, true) and not string.find(file, "shade", 1, true) then
                return string.match(file, "([^\\]+)%.png$")
            end
        end
    end
    return it
end

describe("the icons of combat text", function()
    it("know a school by its lowest bit of magic, and nothing of a secret one", function()
        local Icons = boot().ns.CombatIcons
        assert.equals(4, Icons.Bit(4 + 16))
        assert.equals(16, Icons.Bit(1 + 16))
        assert.equals(1, Icons.Bit(1))
        for _, none in ipairs({ 0, "4", Harness.secret(4) }) do
            assert.equals(nil, Icons.Bit(none))
            assert.equals(nil, Icons.School(none))
        end
        assert.equals(nil, Icons.Bit(nil))
        local seen = {}
        for _, bit in ipairs({ 1, 2, 4, 8, 16, 32, 64 }) do
            local file, color = Icons.School(bit), Icons.Color(bit)
            assert.falsy(seen[file])
            seen[file] = true
            assert.equals(3, #color)
        end
    end)

    it("show the weapon in hand, the ranged one while it shoots, and a sword for bare hands", function()
        local t = boot()
        local Icons = t.ns.CombatIcons
        assert.equals(Icons.SWORD, Icons.Weapon(false))
        t.slots = { [16] = 11 }
        assert.equals(11, Icons.Weapon(true))
        t.slots[18] = 12
        assert.equals(12, Icons.Weapon(true))
        assert.equals(11, Icons.Weapon(false))
    end)
end)

describe("the animations of critical hits", function()
    it("have all their pictures, at most ten, and are over in 0.7 seconds", function()
        local Effects = boot().ns.CombatEffects
        for id, pieces in pairs(Effects.PIECES) do
            assert.truthy(#pieces <= Effects.MOST, id)
            assert.equals("cursor/shade", pieces[1].file) -- so that it is seen on snow
            for _, piece in ipairs(pieces) do
                local file = io.open("addons/Lustre/Textures/" .. piece.file .. ".png", "rb")
                assert.truthy(file, piece.file)
                file:close()
                assert.truthy((piece.delay or 0) + piece.time <= Effects.LONGEST + 0.001, id)
                assert.truthy((piece.from or 1) > 0 and (piece.to or 1) > 0)
            end
        end
    end)

    it("play behind the number, and are gone after the last picture", function()
        local t = boot()
        local line = t.line()
        local Effects = t.ns.CombatEffects
        for _, style in ipairs(Effects.STYLES) do
            local count = Effects.Play(line.frame, line.text, 20, style.id, 4)
            assert.equals(style.id == "none", count == 0)
            if count > 0 then
                local holder = t.kids(line.frame)[1]
                assert.truthy(holder:GetFrameLevel() < line.frame:GetFrameLevel())
                assert.truthy(holder:IsShown())
            end
        end
        local count = Effects.Play(line.frame, line.text, 20, "burst")
        local holder = t.kids(line.frame)[1]
        assert.equals(1, #t.kids(line.frame)) -- the same frame each time
        local ended = 0
        for _, texture in ipairs(t.textures[holder]) do
            if texture:IsShown() then
                ended = ended + 1
            end
        end
        assert.equals(count, ended)
        Effects.Stop(line.frame)
        assert.falsy(holder:IsShown())
        assert.equals(0, #t.seen)
    end)

    it("by school: each its own, heals the burst, and a hit without a school the slash", function()
        local t = boot()
        local line, seen = t.line(), {}
        local function first(school)
            t.ns.CombatEffects.Play(line.frame, line.text, 20, "school", school)
            return table.concat(t.files(line.frame), " ")
        end
        for _, bit in ipairs({ 1, 2, 4, 8, 16, 32, 64 }) do
            local files = first(bit)
            assert.falsy(seen[files])
            seen[files] = true
        end
        assert.equals(first(2), first("heal"))
        assert.equals(first(1), first(nil))
    end)

    it("do not play while DaylightUI may not move anything", function()
        local t = boot()
        t.fake.motion = false
        local line = t.line()
        assert.equals(0, t.ns.CombatEffects.Play(line.frame, line.text, 20, "burst", 4))
        assert.equals(0, #t.kids(line.frame))
    end)
end)

describe("combat text on you", function()
    it("is not there while it is off, and leaves nothing behind once it is turned off", function()
        local t = boot()
        assert.equals(0, t.painters())
        t.set("you.on", true)
        assert.equals(1, t.painters())
        local line = t.line()
        t.show(line, "hit", { crit = true })
        assert.equals("INV_Sword_04", t.icon(line))
        t.set("you.on", false)
        assert.equals(0, t.painters())
        assert.equals(0, #t.files(line.frame))
        for _, kid in ipairs(t.kids(line.frame)) do
            assert.equals(nil, kid:GetScript("OnUpdate"))
        end
        assert.equals(0, #t.seen)
    end)

    it("follows another profile, which comes without a word of its settings", function()
        local t = boot()
        t.fake.saved.Lustre.combatText.you = { on = true, icons = true, iconSize = 1, crit = "none" }
        t.fake.fire("StyleChanged")
        assert.equals(1, t.painters())
        local line = t.line()
        t.show(line, "hit")
        assert.equals("INV_Sword_04", t.icon(line))
        t.fake.saved.Lustre.combatText.you = { on = false }
        t.fake.fire("StyleChanged")
        assert.equals(0, t.painters())
        assert.equals(nil, t.icon(line))
    end)

    it("claims no part of a line", function()
        local t = boot({ you = { on = true } })
        for _, painter in ipairs(t.fake.painters) do
            assert.equals(nil, next(painter.owns))
        end
    end)

    it("has an icon for each kind that has a meaning", function()
        local t = boot({ you = { on = true } })
        local line = t.line()
        for kind, icon in pairs({
            hit = "INV_Sword_04",
            avoid = "INV_Shield_06",
            reduce = "INV_Shield_06",
            heal = "Spell_Holy_FlashHeal",
            hot = "Spell_Holy_FlashHeal",
            shield = "Spell_Holy_PowerWordShield",
            power = "Spell_Nature_Lightning",
            powerTick = "Spell_Nature_Lightning",
        }) do
            t.show(line, kind)
            assert.equals(icon, t.icon(line), kind)
        end
        for _, kind in ipairs({ "buff", "debuff", "proc", "rep", "honor", "combat", "other" }) do
            t.show(line, kind)
            assert.equals(nil, t.icon(line), kind)
        end
    end)

    it("takes the school from the second call, and plays the animation once, with it", function()
        local t = boot({ you = { on = true } })
        local line = t.line()
        t.show(line, "spell", { crit = true })
        assert.equals(nil, t.icon(line))
        assert.equals(nil, t.effect(line))
        t.school(line, 32)
        assert.equals("Spell_Shadow_ShadowBolt", t.icon(line))
        t.frame(line)
        assert.equals("glow", t.effect(line))
        assert.truthy(string.find(table.concat(t.files(line.frame), " "), "swirl", 1, true))
        local plays = 0
        local play = t.ns.CombatEffects.Play
        t.ns.CombatEffects.Play = function(...)
            plays = plays + 1
            return play(...)
        end
        t.school(line, 32)
        t.frame(line)
        assert.equals(0, plays)
    end)

    it("takes a spell without a school for a weapon's, unless DaylightUI tells no schools", function()
        local t = boot({ you = { on = true } })
        local line = t.line()
        t.show(line, "spell")
        t.frame(line)
        assert.equals("INV_Sword_04", t.icon(line))

        t = boot({ you = { on = true } }, { sct = { schoolColors = false } })
        line = t.line()
        t.show(line, "spell")
        t.frame(line)
        assert.equals(nil, t.icon(line))
    end)

    it("carries nothing over to a line used again", function()
        local t = boot({ you = { on = true } })
        local line = t.line()
        t.show(line, "hit", { crit = true })
        t.frame(line)
        assert.truthy(t.effect(line))
        t.show(line, "other")
        t.frame(line)
        assert.equals(0, #t.files(line.frame))
        t.show(line, "hit", { crit = true })
        t.show(line, "hit") -- before the animation began
        t.frame(line)
        assert.equals(nil, t.effect(line))
    end)

    it("plays nothing for a spell that lit up, though DaylightUI calls it critical", function()
        local t = boot({ you = { on = true } })
        local line = t.line()
        t.show(line, "proc", { crit = true })
        t.frame(line)
        assert.equals(nil, t.effect(line))
    end)

    it("leaves warnings, hidden lines and lines without a word about them alone", function()
        local t = boot({ you = { on = true } })
        local line = t.line()
        t.show(line, "low", { warning = "health" })
        t.fake.paint("combattext", line.frame, line.parts, nil)
        line.info.kind, line.info.warning = "hit", nil
        line.frame:Hide()
        t.school(line, nil)
        assert.equals(0, #t.kids(line.frame))
    end)

    it("does not paint the lines DaylightUI hands over as the painter starts", function()
        local t = boot()
        local line = t.line()
        line.info.kind = "hit"
        local paint = t.dui.API.For("Lustre").Paint
        t.dui.API.For("Lustre").Paint = function(kind, fn, extra)
            fn(line.frame, line.parts, line.info)
            return paint(kind, fn, extra)
        end
        t.set("you.on", true)
        assert.equals(0, #t.kids(line.frame))
        t.show(line, "hit")
        assert.equals("INV_Sword_04", t.icon(line))
    end)

    it("puts the icon at the free side of the text, as large as the setting says", function()
        local t = boot({ you = { on = true, iconSize = 1.5 } })
        local function picture(line)
            t.show(line, "hit")
            local texture = t.textures[t.kids(line.frame)[1]][2]
            local point, to, other, x = texture:GetPoint(1)
            assert.equals(line.text, to)
            assert.equals(30, texture:GetWidth())
            return point .. " " .. other .. " " .. x
        end
        assert.equals("RIGHT LEFT -5", picture(t.line("RIGHT")))
        assert.equals("LEFT RIGHT 5", picture(t.line("LEFT")))
        local line = t.line("CENTER")
        line.tick:Show()
        assert.equals("RIGHT LEFT -14", picture(line))
    end)

    it("can have the animation without icons, and icons without the animation", function()
        local t = boot({ you = { on = true, icons = false } })
        local line = t.line()
        t.show(line, "hit", { crit = true })
        t.frame(line)
        assert.equals(nil, t.icon(line))
        assert.truthy(t.effect(line))
        t.set("you.icons", true)
        t.set("you.crit", "none")
        t.show(line, "hit", { crit = true })
        t.frame(line)
        assert.equals("INV_Sword_04", t.icon(line))
        assert.equals(nil, t.effect(line))
    end)

    it("paints only the lines of the example while it is off", function()
        local t = boot()
        local sample = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        t.ns.CombatPainter.Preview(sample)
        t.session:flush()
        assert.equals(1, t.painters())
        local there, here = t.line(), t.line("RIGHT", t.env.CreateFrame("Frame", nil, sample))
        t.show(there, "hit")
        t.show(here, "hit")
        assert.equals(nil, t.icon(there))
        assert.equals("INV_Sword_04", t.icon(here))
        t.set("you.on", true)
        t.show(there, "hit")
        t.set("you.on", false)
        assert.equals(nil, t.icon(there)) -- and not on the line when it is used again
        t.ns.CombatPainter.Preview(nil)
        t.session:flush()
        assert.equals(0, t.painters())
    end)

    it("stops after an error, says so once, and leaves the lines as DaylightUI draws them", function()
        local t = boot({ you = { on = true } })
        local good, bad = t.line(), t.line()
        t.show(good, "hit")
        bad.text.GetFont = function()
            error("a broken text", 0)
        end
        t.show(bad, "hit")
        t.show(bad, "hit")
        assert.equals(1, #t.seen)
        assert.truthy(t.ns.combatTextError)
        assert.equals(0, t.painters())
        assert.equals(nil, t.icon(good))
    end)
end)

describe("lines of our own", function()
    local function stream(t, more)
        local root = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        local Lines = t.ns.CombatLines
        local look = Lines.Look({})
        for key, value in pairs(more or {}) do
            look[key] = value
        end
        local stage = Lines.New(root)
        local function run(seconds, dt)
            dt = dt or 0.02
            for _ = 1, math.floor(seconds / dt + 0.5) do
                if stage.driver:GetScript("OnUpdate") then
                    t.session:script(stage.driver, "OnUpdate", dt)
                end
            end
        end
        return Lines, stage, look, run
    end
    local function at(line)
        local _, _, _, x, y = line.frame:GetPoint(1)
        return x, y
    end

    it("are never more than ten, and nothing runs once the last is gone", function()
        local t = boot()
        local Lines, stage, look, run = stream(t)
        assert.equals(nil, stage.driver:GetScript("OnUpdate"))
        for i = 1, 25 do
            local line = Lines.Add(stage, look, i % 3 == 0, i % 4 == 0, 4)
            line.text:SetText(Harness.secret(i))
            Lines.Icon(line, 5)
            assert.truthy(#stage.live <= 10)
        end
        assert.truthy(stage.driver:GetScript("OnUpdate"))
        run(look.life * 1.2 + 0.1)
        assert.equals(0, #stage.live)
        assert.equals(nil, stage.driver:GetScript("OnUpdate"))
        assert.equals(11 > #stage.spare, true) -- used again, not made again
        for _, line in ipairs(stage.spare) do
            assert.falsy(line.frame:IsShown())
        end
        assert.equals(0, #t.seen)
    end)

    it("start at their place in every motion, and never jump", function()
        local t = boot()
        for _, motion in ipairs(t.ns.CombatLines.MOTIONS) do
            for _, side in ipairs({ -1, 1 }) do
                local x, y = motion.at(0, side)
                assert.truthy(math.abs(x) < 0.001 and math.abs(y) < 0.001, motion.id)
                for i = 1, 100 do
                    local nx, ny, grown = motion.at(i / 100, side)
                    assert.truthy(math.abs(nx - x) < 0.04 and math.abs(ny - y) < 0.04, motion.id)
                    assert.truthy(grown > 0.5 and grown < 1.5)
                    x, y = nx, ny
                end
            end
        end
    end)

    it("make room for a new one in the same lane", function()
        local t = boot()
        local Lines, stage, look, run = stream(t, { motion = "still" })
        local first = Lines.Add(stage, look, false, false, 1)
        for _ = 1, 3 do
            Lines.Add(stage, look, false, false, 1)
        end
        local _, before = at(first)
        run(0.6)
        local _, after = at(first)
        assert.equals(0, before)
        assert.truthy(after > look.size * 0.9)
        local _, second = at(stage.live[2]) -- alone in its lane
        assert.equals(0, second)
    end)

    it("land a critical hit from a larger size, and keep it longer", function()
        local t = boot()
        local Lines, stage, look, run = stream(t)
        local line = Lines.Add(stage, look, true, false, 4)
        assert.truthy(line.text._textScale > 1.5)
        assert.equals(look.size * 1.5, (select(2, line.text:GetFont())))
        run(0.3)
        assert.equals(1, line.text._textScale)
        run(look.life - 0.3 + 0.05)
        assert.equals(1, #stage.live)
        run(look.life * 0.2)
        assert.equals(0, #stage.live)
        assert.equals(look.size * 0.8, (select(2, Lines.Add(stage, look, false, true, 4).text:GetFont())))
    end)

    it("stand in one stack without motion, with no animation", function()
        local t = boot()
        t.fake.motion = false
        local Lines, stage, look, run = stream(t)
        for _ = 1, 3 do
            Lines.Add(stage, look, true, false, 4)
        end
        local places = {}
        for i, line in ipairs(stage.live) do
            local x, y = at(line)
            places[i] = y
            assert.equals(0, x)
            assert.equals(1, line.frame:GetAlpha())
        end
        assert.truthy(places[1] > places[2] and places[2] > places[3] and places[3] == 0)
        run(0.5)
        assert.equals(places[1], (select(2, at(stage.live[1]))))
        assert.equals(nil, t.effect(stage.live[1]))
    end)

    it("have DaylightUI's letters and its way with numbers, a secret one too", function()
        local t = boot(nil, { sct = { numbers = "short", outline = "THICKOUTLINE", shadow = false } })
        local Lines, stage, look = stream(t)
        local line = Lines.Add(stage, look, false, false, 1)
        assert.equals("THICKOUTLINE", (select(3, line.text:GetFont())))
        assert.equals(0, (line.text:GetShadowOffset()))
        Lines.Number(line.text, 1200)
        assert.equals("short 1200", line.text:GetText())
        Lines.Number(line.text, Harness.secret(1200))
        assert.truthy(Harness.isSecret(line.text:GetText()))
        t.fake.general.sct.numbers = "full"
        Lines.Number(line.text, 1200)
        assert.equals("full 1200", line.text:GetText())
    end)

    it("are all gone after an error", function()
        local t = boot()
        local Lines, stage, look, run = stream(t)
        Lines.Add(stage, look, false, false, 1).at = function()
            error("a broken motion", 0)
        end
        run(0.1)
        assert.equals(1, #t.seen)
        assert.equals(0, #stage.live)
        assert.equals(nil, stage.driver:GetScript("OnUpdate"))
    end)
end)
