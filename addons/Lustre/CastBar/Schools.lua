-- Which school a cast of yours is of (docs/plan/cast-schools.md, ADR-0182). The game has no call for it, so this is a
-- table of the players' spells with a cast time or a channel, by the ID of one rank. The game gives their names, and
-- a name stands for every rank, in every language.
--
--   ns.CastSchools.Of(spellID)  the school, and its look: the same word, but "lightning" for a lightning spell of
--                               nature. nil: no school, not known, or a secret ID. Cheap enough for every paint
--   ns.CastSchools.LIST         the schools in the order of the page: { id, label, stops }, stops from light to dark
--   ns.CastSchools.Learn()      asks for the names. Done by itself at login while castSchool.on is true, and else by
--                               the first Of
--
-- Where the IDs are from: schools from DaylightAurora's list (MIT, (c) 2026 Crystilac; a copy is in
-- tools/spell-sources/), made from the client's tables of build 1.60.1.70938. Cast times and channels from the spell
-- books of Talents Forever, https://talentsforever.com (CC BY 4.0), build 1.60.1.70755. What those lack: classicdb.ch.
local _, ns = ...
if not ns.me then
    return
end

local me = ns.me
local Schools = {}
ns.CastSchools = Schools

-- A spell's own text names its school in English. In other languages the words change their endings.
local READABLE = { enUS = true, enGB = true }
local GENERAL = 1 -- the spell book's first part: racials, professions, mounts

-- The labels are also the words that the game's English texts use.
Schools.LIST = {
    { id = "fire", label = "Fire", stops = { { 1, 0.86, 0.3 }, { 1, 0.5, 0.1 }, { 0.8, 0.12, 0.05 } } },
    { id = "frost", label = "Frost", stops = { { 0.93, 0.98, 1 }, { 0.5, 0.82, 1 }, { 0.1, 0.33, 0.78 } } },
    { id = "arcane", label = "Arcane", stops = { { 1, 0.62, 0.9 }, { 0.68, 0.35, 0.95 }, { 0.31, 0.16, 0.7 } } },
    { id = "shadow", label = "Shadow", stops = { { 0.78, 0.64, 0.95 }, { 0.44, 0.2, 0.66 }, { 0.13, 0.06, 0.2 } } },
    { id = "holy", label = "Holy", stops = { { 1, 0.98, 0.88 }, { 1, 0.83, 0.35 }, { 0.86, 0.53, 0.1 } } },
    { id = "nature", label = "Nature", stops = { { 0.77, 0.93, 0.33 }, { 0.27, 0.73, 0.27 }, { 0.05, 0.45, 0.43 } } },
    { id = "physical", label = "Physical", stops = { { 0.82, 0.85, 0.89 }, { 0.4, 0.44, 0.5 } } },
}

-- One ID for each name. When two spells have one name in some language, the upper one counts.
local SPELLS = {
    {
        look = "fire",
        -- Mage. Frostfire Bolt is fire and frost, and shows the first.
        133, -- Fireball
        2120, -- Flamestrike
        401502, -- Frostfire Bolt
        11366, -- Pyroblast
        2948, -- Scorch
        -- Warlock
        6366, -- Create Firestone
        1949, -- Hellfire
        348, -- Immolate
        412758, -- Incinerate
        5740, -- Rain of Fire
        5676, -- Searing Pain
        6353, -- Soul Fire
        -- Shaman: many totems in one cast, and the client counts all three as fire
        66842, -- Call of the Elements
        66843, -- Call of the Ancestors
        66844, -- Call of the Spirits
    },
    {
        look = "frost",
        116, -- Frostbolt
        10, -- Blizzard
    },
    {
        look = "arcane",
        -- Mage
        400574, -- Arcane Blast
        5143, -- Arcane Missiles
        1326079, -- Arcane Wrath
        587, -- Conjure Food
        759, -- Conjure Mana Agate
        3552, -- Conjure Mana Jade
        10053, -- Conjure Mana Citrine
        10054, -- Conjure Mana Ruby
        5504, -- Conjure Water
        12051, -- Evocation
        118, -- Polymorph
        28270, -- Polymorph: Cow
        11419, -- Portal: Darnassus
        11416, -- Portal: Ironforge
        11417, -- Portal: Orgrimmar
        10059, -- Portal: Stormwind
        11420, -- Portal: Thunder Bluff
        11418, -- Portal: Undercity
        1297659, -- Teleport: Dalaran
        3565, -- Teleport: Darnassus
        3562, -- Teleport: Ironforge
        3567, -- Teleport: Orgrimmar
        3561, -- Teleport: Stormwind
        3566, -- Teleport: Thunder Bluff
        3563, -- Teleport: Undercity
        -- Druid
        2912, -- Starfire
        18960, -- Teleport: Moonglade
        -- Hunter
        6197, -- Eagle Eye
        1510, -- Volley
        -- Priest
        10797, -- Starshards
    },
    {
        look = "shadow",
        -- Warlock
        710, -- Banish
        172, -- Corruption
        6201, -- Create Healthstone
        693, -- Create Soulstone
        2362, -- Create Spellstone
        689, -- Drain Life
        5138, -- Drain Mana
        1120, -- Drain Soul
        126, -- Eye of Kilrogg
        5782, -- Fear
        755, -- Health Funnel
        5484, -- Howl of Terror
        1122, -- Inferno
        18540, -- Ritual of Doom
        698, -- Ritual of Summoning
        686, -- Shadow Bolt
        1098, -- Subjugate Demon
        691, -- Summon Felhunter
        688, -- Summon Imp
        713, -- Summon Incubus
        712, -- Summon Succubus
        697, -- Summon Voidwalker
        1316697, -- Wrack
        -- Priest
        8129, -- Mana Burn
        8092, -- Mind Blast
        605, -- Mind Control
        15407, -- Mind Flay
        2096, -- Mind Vision
    },
    {
        look = "holy",
        -- Priest
        1277455, -- Confounding Flash
        2061, -- Flash Heal
        2060, -- Greater Heal
        2054, -- Heal
        14914, -- Holy Fire
        2050, -- Lesser Heal
        402174, -- Penance
        596, -- Prayer of Healing
        2006, -- Resurrection
        9484, -- Shackle Undead
        585, -- Smite
        -- Paladin
        19750, -- Flash of Light
        24275, -- Hammer of Wrath
        635, -- Holy Light
        2812, -- Holy Wrath
        1310911, -- Light's Vigil
        7328, -- Redemption
        2878, -- Turn Undead
    },
    {
        look = "lightning",
        -- Shaman
        421, -- Chain Lightning
        403, -- Lightning Bolt
    },
    {
        look = "nature",
        -- Shaman
        2008, -- Ancestral Spirit
        556, -- Astral Recall
        1064, -- Chain Heal
        6196, -- Far Sight
        2645, -- Ghost Wolf
        331, -- Healing Wave
        8004, -- Lesser Healing Wave
        -- Druid
        339, -- Entangling Roots
        5185, -- Healing Touch
        2637, -- Hibernate
        16914, -- Hurricane
        20484, -- Rebirth
        8936, -- Regrowth
        437138, -- Revive: physical in the client's table. Ours, as Rebirth
        2908, -- Soothe Animal
        740, -- Tranquility
        408120, -- Wild Growth
        5176, -- Wrath
        -- Hunter
        1002, -- Eyes of the Beast
        136, -- Mend Pet
        982, -- Revive Pet
        1513, -- Scare Beast
        1515, -- Tame Beast
    },
    {
        look = "physical",
        -- Warrior
        1464, -- Slam
        -- Hunter
        19434, -- Aimed Shot
        2641, -- Dismiss Pet
        1310687, -- Sniper Shot
        -- Warrior, hunter and rogue
        2480, -- Shoot Bow
        7919, -- Shoot Crossbow
        7918, -- Shoot Gun
        2764, -- Throw
    },
    {
        look = false, -- no school, though a text may name one
        8690, -- Hearthstone
        -- Rogue: opening, and poisons on a weapon, which are a craft
        1804, -- Pick Lock
        1842, -- Disarm Trap
        6510, -- Blinding Powder
        3420, -- Crippling Poison
        2835, -- Deadly Poison
        8681, -- Instant Poison
        5763, -- Mind-numbing Poison
        13220, -- Wound Poison
        -- Mounts
        23214, -- Summon Charger
        23161, -- Summon Dreadsteed
        5784, -- Summon Felsteed
        1296534, -- Summon Forsaken Charger
        13819, -- Summon Warhorse
    },
}

local learned = false
local byID, byName = {}, {} -- spell -> its look, or false for none
local memory = {} -- spellID -> what Of found, or false for nothing
local waiting, missing = {}, 0 -- spellID -> its look, while the game loads the spell
local asked = {} -- spellID -> true: its name or text is on its way
local ear
local reads = READABLE[GetLocale()] == true

-- A text the game gives, or nil while it has none. Nothing may be asked of a secret one.
local function plain(text)
    if type(text) == "string" and not issecretvalue(text) and text ~= "" then
        return text
    end
end

local function keep(name, look)
    if byName[name] == nil then
        byName[name] = look
    end
end

-- The game has loaded a spell, or it has no such spell.
local function arrived(spellID, success)
    if issecretvalue(spellID) or waiting[spellID] == nil then
        return
    end
    local look = waiting[spellID]
    waiting[spellID] = nil
    missing = missing - 1
    if missing == 0 then
        ear:UnregisterAllEvents()
    end
    local name = success and plain(C_Spell.GetSpellName(spellID))
    if name then
        keep(name, look)
        wipe(memory) -- a rank of it may have been asked for too early
    end
end

-- The answer may come while we ask, so everything is ready before.
local function request(spellID, look)
    if not ear then
        ear = CreateFrame("Frame")
        ear:SetScript("OnEvent", function(_, _, ...)
            ns.Try(arrived, ...)
        end)
    end
    if missing == 0 then
        ear:RegisterEvent("SPELL_DATA_LOAD_RESULT")
    end
    waiting[spellID] = look
    missing = missing + 1
    C_Spell.RequestLoadSpellData(spellID)
end

function Schools.Learn()
    if learned then
        return
    end
    learned = true
    for _, group in ipairs(SPELLS) do
        for _, spellID in ipairs(group) do
            byID[spellID] = group.look
            local name = plain(C_Spell.GetSpellName(spellID))
            if name then
                keep(name, group.look)
            else
                request(spellID, group.look)
            end
        end
    end
end

-- Whether it is a spell of the player's class. Crafts and what items do are not in the spell book, and racials,
-- professions and mounts are in its general part. Their texts can name a school too.
local function isOfClass(spellID)
    local slot, bank = C_SpellBook.FindSpellBookSlotForSpell(spellID, true)
    if type(slot) ~= "number" or issecretvalue(slot) or bank ~= Enum.SpellBookSpellBank.Player then
        return false
    end
    local general = C_SpellBook.GetSpellBookSkillLineInfo(GENERAL)
    return not general or slot > general.itemIndexOffset + general.numSpellBookItems
end

-- The school a text names first, as a word of its own.
local function named(text)
    local found, first
    for _, school in ipairs(Schools.LIST) do
        local at = string.find(text, "%f[%a]" .. school.label .. "%f[%A]")
        if at and (not first or at < first) then
            found, first = school.id, at
        end
    end
    if found == "nature" and string.find(string.lower(text), "lightning", 1, true) then
        return "lightning"
    end
    return found or false
end

-- Asks the game for a spell's name and text, once.
local function load(spellID)
    if not asked[spellID] then
        asked[spellID] = true
        C_Spell.RequestLoadSpellData(spellID)
    end
end

-- The look of a spell that is not in the table. nil while the game has yet to load its text.
local function read(spellID)
    if not reads then
        return false
    end
    local text = plain(C_Spell.GetSpellDescription(spellID))
    if text then
        return isOfClass(spellID) and named(text)
    end
    load(spellID)
end

local function find(spellID)
    if byID[spellID] ~= nil then
        return byID[spellID]
    end
    local name = plain(C_Spell.GetSpellName(spellID))
    if name and byName[name] ~= nil then
        return byName[name]
    elseif not name then -- not loaded yet: nothing is remembered, and the next paint asks again
        load(spellID)
        return nil
    end
    return read(spellID)
end

function Schools.Of(spellID)
    if issecretvalue(spellID) or type(spellID) ~= "number" then
        return nil
    end
    local look = memory[spellID]
    if look == nil then
        Schools.Learn()
        look = find(spellID)
        memory[spellID] = look
    end
    if not look then
        return nil
    end
    return look == "lightning" and "nature" or look, look
end

me.On("Login", function()
    if ns.Get("castSchool.on") == true then
        Schools.Learn()
    end
end)
