-- Combat Text: which spell a hit came from (addons/Lustre/CombatText/Guess.lua). The game tells the cast and the school
-- of the hit, never both together: one spell that fits is the answer, more than one is the school.
local Daylight = dofile("tests/stubs/daylightui.lua")

local FROSTBOLT, FROSTBOLT_2, NOVA, CORRUPTION, BOLT, STRIKE, HEAL, LATE = 1, 2, 3, 4, 5, 6, 7, 8
local SPELLS = {
    [FROSTBOLT] = { icon = 101, text = "Causes 20 Frost damage and slows the target." },
    [FROSTBOLT_2] = { icon = 101, text = "Causes 40 Frost damage and slows the target." },
    [NOVA] = { icon = 103, text = "Blasts enemies for Frost damage." },
    [CORRUPTION] = { icon = 104, text = "Causes 40 Shadow damage over 12 sec." },
    [BOLT] = { icon = 105, text = "Sends a shadowy bolt for Shadow damage." },
    [STRIKE] = { icon = 106, text = "A strong attack that adds 11 damage." },
    [HEAL] = { icon = 107, text = "Heals with Holy light.", helps = true },
    [LATE] = { icon = 108, text = "" },
}
local WORDS = { [2] = "Holy", [4] = "Fire", [8] = "Nature", [16] = "Frost", [32] = "Shadow", [64] = "Arcane" }
local WEAPON = 900

local function boot(locale)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { world = world, asked = 0, loads = {} }
    world.now = 100
    if locale then
        env.GetLocale = function()
            return locale
        end
    end
    it.spells = {}
    for id, spell in pairs(SPELLS) do
        it.spells[id] = { icon = spell.icon, text = spell.text, helps = spell.helps }
    end
    env.C_Spell = {
        IsSpellHarmful = function(id)
            return not it.spells[id].helps
        end,
        GetSpellTexture = function(id)
            return it.spells[id].icon
        end,
        GetSpellDescription = function(id)
            it.asked = it.asked + 1
            return it.spells[id].text
        end,
        GetSchoolString = function(bit)
            return WORDS[bit]
        end,
        RequestLoadSpellData = function(id)
            it.loads[#it.loads + 1] = id
        end,
    }
    env.UnitExists = function(unit)
        return unit == "pet" and it.pet == true
    end
    env.GetInventoryItemTexture = function(_, slot)
        return slot == 16 and WEAPON or slot == 18 and it.bow or nil
    end
    Daylight.install(session)
    it.ns = session:load("Lustre")
    it.guess = it.ns.CombatGuess
    function it.cast(id)
        return it.guess.Cast(id)
    end
    function it.wait(seconds)
        world.now = world.now + seconds
    end
    -- "what icon"
    function it.hit(mask, others)
        local icon, what = it.guess.Hit(mask, others)
        return tostring(what) .. " " .. tostring(icon)
    end
    function it.school(bit)
        return "school " .. it.ns.CombatIcons.School(bit)
    end
    return it
end

describe("a hit by magic", function()
    it("is the one spell of its school that was cast", function()
        local t = boot()
        assert.equals(t.school(16), t.hit(16))
        assert.truthy(t.cast(FROSTBOLT))
        t.cast(CORRUPTION)
        t.wait(1.4)
        assert.equals("spell 101", t.hit(16))
        assert.equals("spell 104", t.hit(32))
        assert.equals(t.school(4), t.hit(4))
    end)

    it("is the school when two spells fit", function()
        local t = boot()
        t.cast(CORRUPTION)
        t.wait(3)
        t.cast(BOLT)
        t.wait(1)
        assert.equals(t.school(32), t.hit(32))
    end)

    it("is the one cast at this very moment, when two fit", function()
        local t = boot()
        t.cast(FROSTBOLT)
        t.wait(1)
        t.cast(NOVA)
        assert.equals("spell 103", t.hit(16))
        t.wait(0.02)
        assert.equals(t.school(16), t.hit(16))
    end)

    it("finds a cast that came after its hit in the same frame", function()
        local t = boot()
        assert.equals(t.school(16), t.hit(16))
        t.cast(NOVA)
        assert.equals("spell 103", t.hit(16))
    end)

    it("counts two ranks with one icon as one spell", function()
        local t = boot()
        t.cast(FROSTBOLT)
        t.wait(2)
        t.cast(FROSTBOLT_2)
        t.wait(1)
        assert.equals("spell 101", t.hit(16))
    end)

    it("forgets a cast after 30 seconds", function()
        local t = boot()
        t.cast(CORRUPTION)
        t.wait(30)
        assert.equals("spell 104", t.hit(32))
        t.wait(1)
        assert.equals(t.school(32), t.hit(32))
    end)

    it("keeps the last twelve casts, in tables it uses again", function()
        local t = boot()
        t.cast(CORRUPTION)
        for _ = 1, 11 do
            t.cast(FROSTBOLT)
        end
        assert.equals("spell 104", t.hit(32))
        t.cast(FROSTBOLT)
        assert.equals(t.school(32), t.hit(32))
        t.guess.Forget()
        assert.equals(t.school(16), t.hit(16))
    end)

    it("is never a helpful spell, nor one the game keeps secret", function()
        local t = boot()
        assert.falsy(t.cast(HEAL))
        assert.falsy(t.cast(Harness.secret(FROSTBOLT)))
        t.spells[NOVA].icon = Harness.secret(103)
        assert.falsy(t.cast(NOVA))
        assert.equals(t.school(2), t.hit(2))
        assert.equals(t.school(16), t.hit(16))
    end)

    it("is the school while a spell's text is not loaded, and is asked for again", function()
        local t = boot()
        t.cast(FROSTBOLT)
        t.cast(LATE)
        assert.equals(1, #t.loads)
        assert.equals(t.school(16), t.hit(16)) -- it may have been the new one
        t.spells[LATE].text = "Burns for Fire damage."
        assert.equals("spell 101", t.hit(16))
        assert.equals("spell 108", t.hit(4))
        local asked = t.asked
        t.cast(LATE)
        t.hit(4)
        assert.equals(asked, t.asked) -- a text that is known is not read again
    end)

    it("is the school in a language whose texts are not tried, and when it may be someone else's", function()
        local t = boot("deDE")
        t.cast(FROSTBOLT)
        assert.equals(t.school(16), t.hit(16))
        assert.equals(0, t.asked)
        t = boot()
        t.cast(FROSTBOLT)
        assert.equals(t.school(16), t.hit(16, true))
    end)

    it("has no answer without a school it can read", function()
        local t = boot()
        for _, mask in ipairs({ 0, Harness.secret(16) }) do
            assert.equals("nil nil", t.hit(mask))
        end
        assert.equals("nil nil", t.hit(nil))
    end)
end)

describe("a hit by a weapon", function()
    it("is the ability used at that moment, else the weapon", function()
        local t = boot()
        t.cast(STRIKE)
        assert.equals("spell 106", t.hit(1))
        t.wait(0.5)
        assert.equals("weapon " .. WEAPON, t.hit(1))
        t.cast(FROSTBOLT) -- not what a weapon does
        assert.equals("weapon " .. WEAPON, t.hit(1))
    end)

    it("is a plain sword with a pet out, or when it may be someone else's", function()
        local t = boot()
        local sword = "school " .. t.ns.CombatIcons.SWORD
        t.pet = true
        assert.equals(sword, t.hit(1))
        t.cast(STRIKE)
        assert.equals("spell 106", t.hit(1))
        assert.equals(sword, t.hit(1, true))
    end)

    it("is the ranged weapon while it shoots, if there is one", function()
        local t = boot()
        t.guess.Shoot(true)
        assert.equals("weapon " .. WEAPON, t.hit(1))
        t.bow = 901
        assert.equals("weapon 901", t.hit(1))
        t.guess.Shoot(false)
        assert.equals("weapon " .. WEAPON, t.hit(1))
    end)
end)
