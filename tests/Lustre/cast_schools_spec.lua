-- Which school a cast is of (addons/Lustre/CastBar/Schools.lua, ADR-0182): by the names the game gives for the IDs of
-- the table, in every rank and language, also when they come late; by the spell's English text when it is not there; and
-- nothing for crafts, items, mounts and secret IDs. The IDs themselves were checked against the client's tables.
local Daylight = dofile("tests/stubs/daylightui.lua")

local FIREBALL, FIREBALL_2, BOLT, BOLT_2, HEAL, STARFIRE, SLAM, HEARTH = 133, 143, 403, 529, 2050, 2912, 1464, 8690
local NEW, ITEM, RACIAL = 900001, 900002, 900003
local GENERAL_END = 20 -- the general part of the spell book ends here

-- saved = the player's castSchool settings. opts: locale; names = more or other names, false for none yet; texts;
-- slots = spell -> its slot in the spell book.
local function boot(saved, opts)
    opts = opts or {}
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env = session.env
    local it = { session = session, seen = {}, loads = {}, named = 0, read = 0 }
    it.names = { [FIREBALL_2] = "Spell 133", [BOLT_2] = "Spell 403" } -- a rank has the name of the first
    it.texts, it.slots = opts.texts or {}, opts.slots or {}
    for id, name in pairs(opts.names or {}) do
        it.names[id] = name
    end
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    if opts.locale then
        env.GetLocale = function()
            return opts.locale
        end
    end
    env.C_Spell = {
        GetSpellName = function(id)
            it.named = it.named + 1
            local name = it.names[id]
            if name == nil then
                return "Spell " .. id
            end
            return name or nil
        end,
        GetSpellDescription = function(id)
            it.read = it.read + 1
            return it.texts[id]
        end,
        RequestLoadSpellData = function(id)
            it.loads[#it.loads + 1] = id
            if it.atOnce then
                it.atOnce(id)
            end
        end,
    }
    env.Enum = env.Enum or {}
    env.Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
    env.C_SpellBook = {
        FindSpellBookSlotForSpell = function(id)
            if it.slots[id] then
                return it.slots[id], it.pet and 1 or 0
            end
        end,
        GetSpellBookSkillLineInfo = function(line)
            assert(line == 1)
            return { itemIndexOffset = 0, numSpellBookItems = GENERAL_END }
        end,
    }
    it.atOnce = opts.atOnce and opts.atOnce(it)
    local dui = Daylight.install(session, { saved = { Lustre = { castSchool = saved } } })
    it.ns = session:load("Lustre")
    it.schools = it.ns.CastSchools
    dui.fake.login()
    session:flush()
    -- "school look"
    function it.of(id)
        local school, look = it.schools.Of(id)
        return tostring(school) .. " " .. tostring(look)
    end
    function it.arrive(id, name)
        it.names[id] = name
        session:fire("SPELL_DATA_LOAD_RESULT", id, name ~= false)
    end
    return it
end

describe("the schools", function()
    it("are in the order of the page, each with a label and its colors", function()
        local t = boot()
        local ids = {}
        for i, school in ipairs(t.schools.LIST) do
            ids[i] = school.id
            assert.equals("string", type(school.label))
            assert.truthy(#school.stops >= 2 and #school.stops <= 5)
            for _, color in ipairs(school.stops) do
                assert.equals(3, #color)
                for _, part in ipairs(color) do
                    assert.truthy(part >= 0 and part <= 1)
                end
            end
        end
        assert.equals("fire frost arcane shadow holy nature physical", table.concat(ids, " "))
    end)
end)

describe("a spell of the table", function()
    it("has its school in every rank", function()
        local t = boot({ on = true })
        assert.equals("fire fire", t.of(FIREBALL))
        assert.equals("fire fire", t.of(FIREBALL_2))
        assert.equals("holy holy", t.of(HEAL))
        assert.equals("arcane arcane", t.of(STARFIRE))
        assert.equals("physical physical", t.of(SLAM))
        assert.equals(0, #t.seen)
    end)

    it("is found in a rank whose own name comes late, in any language", function()
        for _, locale in ipairs({ "deDE", "enUS" }) do
            local t = boot({ on = true }, { locale = locale, names = { [FIREBALL_2] = false } })
            assert.equals("nil nil", t.of(FIREBALL_2))
            assert.equals("nil nil", t.of(FIREBALL_2))
            assert.same({ FIREBALL_2 }, t.loads)
            t.names[FIREBALL_2] = "Spell 133"
            assert.equals("fire fire", t.of(FIREBALL_2))
        end
    end)

    it("of lightning is nature with a look of its own", function()
        local t = boot({ on = true })
        assert.equals("nature lightning", t.of(BOLT))
        assert.equals("nature lightning", t.of(BOLT_2))
        assert.equals("nature nature", t.of(5176))
    end)

    it("is found by its name in another language", function()
        local t = boot(
            { on = true },
            { locale = "deDE", names = { [FIREBALL] = "Feuerball", [FIREBALL_2] = "Feuerball" } }
        )
        assert.equals("fire fire", t.of(FIREBALL_2))
        assert.equals(0, t.read)
    end)

    it("keeps its school by its ID when another has the same name", function()
        local t = boot({ on = true }, { names = { [HEAL] = "Same", [FIREBALL] = "Same", [FIREBALL_2] = "Same" } })
        assert.equals("holy holy", t.of(HEAL))
        assert.equals("fire fire", t.of(FIREBALL_2))
    end)
end)

describe("the names", function()
    it("are asked for at login only while the looks are on, and else by the first cast", function()
        local t = boot()
        assert.equals(0, t.named)
        assert.equals("fire fire", t.of(FIREBALL_2))
        assert.truthy(t.named > 100)
        assert.truthy(boot({ on = true }).named > 100)
    end)

    it("are asked for once, and a cast is looked up once", function()
        local t = boot({ on = true }, { texts = { [NEW] = "Nothing." } })
        t.of(FIREBALL_2)
        t.of(NEW)
        local named, read = t.named, t.read
        for _ = 1, 5 do
            t.of(FIREBALL_2)
            t.of(NEW)
        end
        assert.equals(named, t.named)
        assert.equals(read, t.read)
    end)

    it("may come late", function()
        local t = boot({ on = true }, { locale = "deDE", names = { [FIREBALL] = false, [FIREBALL_2] = "Feuerball" } })
        assert.equals(FIREBALL, t.loads[1])
        assert.equals(1, #t.loads)
        assert.equals("fire fire", t.of(FIREBALL))
        assert.equals("nil nil", t.of(FIREBALL_2))
        t.session:fire("SPELL_DATA_LOAD_RESULT", 77, true) -- not ours
        assert.equals("nil nil", t.of(FIREBALL_2))
        t.arrive(FIREBALL, "Feuerball")
        assert.equals("fire fire", t.of(FIREBALL_2))
        assert.equals(0, #t.seen)
    end)

    it("may come while they are asked for", function()
        local t = boot({ on = true }, {
            names = { [FIREBALL] = false, [HEAL] = false },
            atOnce = function(it)
                return function(id)
                    it.names[id] = "Spell " .. id
                    it.session:fire("SPELL_DATA_LOAD_RESULT", id, true)
                end
            end,
        })
        assert.equals(2, #t.loads)
        assert.equals("fire fire", t.of(FIREBALL_2))
        assert.equals(0, #t.seen)
    end)

    it("of a spell this game does not have are given up", function()
        local t = boot({ on = true }, { locale = "deDE", names = { [FIREBALL] = false } })
        t.arrive(FIREBALL, false)
        assert.equals("nil nil", t.of(FIREBALL_2))
        t.arrive(FIREBALL, "Spell 133") -- nobody listens any more
        assert.equals("nil nil", t.of(FIREBALL_2))
        assert.equals(1, #t.loads)
        assert.equals(0, #t.seen)
    end)
end)

describe("a spell that is not in the table", function()
    local function one(text, opts)
        opts = opts or {}
        opts.texts, opts.slots = { [NEW] = text }, opts.slots or { [NEW] = GENERAL_END + 1 }
        return boot({ on = true }, opts)
    end

    it("has the school its English text names first, as a word", function()
        assert.equals("frost frost", one("Deals 20 Frost damage, then 10 Fire damage.").of(NEW))
        assert.equals("shadow shadow", one("A Firestorm of Shadow.").of(NEW))
        assert.equals("nil nil", one("Sets fire to a Firewood.").of(NEW))
        assert.equals("nature nature", one("Causes Nature damage.").of(NEW))
        assert.equals("nature lightning", one("Hurls lightning for 20 Nature damage.").of(NEW))
    end)

    it("has none in another language", function()
        local t = one("Fire", { locale = "frFR" })
        assert.equals("nil nil", t.of(NEW))
        assert.equals(0, t.read)
    end)

    it("is read again when its text comes late", function()
        local t = one(nil)
        t.texts[NEW] = ""
        assert.equals("nil nil", t.of(NEW))
        assert.equals("nil nil", t.of(NEW))
        assert.equals(1, #t.loads)
        t.texts[NEW] = "Causes Holy damage."
        assert.equals("holy holy", t.of(NEW))
    end)

    it("has none when it is a craft, an item, a racial or a pet's", function()
        local text = "Adds Fire damage."
        assert.equals("nil nil", one(text, { slots = {} }).of(NEW))
        assert.equals("nil nil", one(text, { slots = { [NEW] = GENERAL_END } }).of(NEW))
        local t = one(text)
        t.pet = true
        assert.equals("nil nil", t.of(NEW))
    end)
end)

describe("no school", function()
    it("is the answer for hearthstone, mounts, opening and poisons, whatever their text says", function()
        local t = boot({ on = true }, { names = { [ITEM] = "Spell 8681" } })
        for _, id in ipairs({ HEARTH, 1804, 8681, ITEM, 5784, 13819 }) do
            t.texts[id], t.slots[id] = "Nature", GENERAL_END + 5
            assert.equals("nil nil", t.of(id))
        end
    end)

    it("is the answer for nil, a secret and what is no number", function()
        local t = boot({ on = true })
        assert.equals("nil nil", t.of(nil))
        assert.equals("nil nil", t.of("133"))
        assert.equals("nil nil", t.of(Harness.secret(FIREBALL)))
        assert.equals(0, #t.seen)
    end)

    it("is the answer when the name or the text is secret", function()
        local secret = Harness.secret("Spell 133")
        local t = boot({ on = true }, { names = { [NEW] = secret }, slots = { [NEW] = 30, [RACIAL] = 31 } })
        t.texts[NEW], t.texts[RACIAL] = secret, secret
        assert.equals("nil nil", t.of(NEW))
        assert.equals("nil nil", t.of(RACIAL))
        assert.equals(0, #t.seen)
    end)
end)
