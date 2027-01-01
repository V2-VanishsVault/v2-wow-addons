-- Combat Text: which spell a hit came from (docs/plan/combat-text.md). The game names the spell you cast and the
-- school of a hit, but never the two together. So this works it out, and answers with the school when more than one
-- spell fits. It has no frame and no event: whoever listens to the game tells it.
--
--   Guess.Cast(spellID)       you cast a spell. True when it can have hit something. A hit may come before its cast in
--                             one frame, so ask again for the hits of this very moment
--   Guess.Shoot(on)           an auto-repeat shot runs, or ended
--   Guess.Hit(mask, others)   the icon for a hit of that school now: a picture and what it is: "spell", "school" or
--                             "weapon". others = it may be someone else's. nil when the school is not known
--   Guess.Forget()            all casts are gone
local _, ns = ...
if not ns.me then
    return
end

local Icons = ns.CombatIcons
local Guess = {}
ns.CombatGuess = Guess

local CASTS = 12 -- how many casts are kept
local RECENT = 30 -- seconds a cast can still hit: long enough for a spell over time
-- A spell's own text names its school, in the words of the game. In other languages the words change their endings.
local READABLE = { enUS = true, enGB = true }

local casts, last = {}, 0 -- filled round and round, so a cast makes no table
local schools = {} -- spellID -> its schools as a mask, 0 for none
local shooting = false
local reads = READABLE[GetLocale()] == true

-- The schools a spell's text names, or nil while that is not known. A text that is not loaded yet is empty.
local function schoolsOf(spellID)
    if schools[spellID] or not reads then
        return schools[spellID]
    end
    local text = C_Spell.GetSpellDescription(spellID)
    if type(text) == "nil" or issecretvalue(text) or text == "" then
        return nil
    end
    local mask = 0
    for _, bit in ipairs(Icons.SCHOOLS) do
        local word = C_Spell.GetSchoolString(bit)
        if type(word) == "string" and word ~= "" and string.find(text, word, 1, true) then
            mask = mask + bit
        end
    end
    schools[spellID] = mask
    return mask
end

function Guess.Cast(spellID)
    if issecretvalue(spellID) or type(spellID) ~= "number" or not C_Spell.IsSpellHarmful(spellID) then
        return false
    end
    local icon = C_Spell.GetSpellTexture(spellID)
    if type(icon) == "nil" or issecretvalue(icon) then
        return false
    end
    last = last % CASTS + 1
    local cast = casts[last] or {}
    casts[last] = cast
    cast.spellID, cast.icon, cast.at = spellID, icon, GetTime()
    if reads and not schoolsOf(spellID) then
        C_Spell.RequestLoadSpellData(spellID)
    end
    return true
end

function Guess.Shoot(on)
    shooting = on == true
end

function Guess.Forget()
    shooting = false
    for _, cast in ipairs(casts) do
        cast.at = nil
    end
end

local function share(a, b)
    for _, bit in ipairs(Icons.SCHOOLS) do
        if Icons.Has(a, bit) and Icons.Has(b, bit) then
            return true
        end
    end
    return false
end

-- One icon for all, or false for more than one.
local function also(found, icon)
    if found == nil or found == icon then
        return icon
    end
    return false
end

local function magic(mask)
    local now = GetTime()
    local recent, atOnce
    for _, cast in ipairs(casts) do
        if cast.at and now - cast.at <= RECENT then
            local has = schoolsOf(cast.spellID)
            if not has then
                recent = false -- it may be this one: nobody knows yet
                if cast.at == now then
                    atOnce = false
                end
            elseif share(has, mask) then
                recent = also(recent, cast.icon)
                if cast.at == now then
                    atOnce = also(atOnce, cast.icon)
                end
            end
        end
    end
    return recent or atOnce or nil
end

local function ability()
    local now = GetTime()
    local found
    for _, cast in ipairs(casts) do
        if cast.at == now then
            local has = schoolsOf(cast.spellID)
            if has == 0 then
                found = also(found, cast.icon)
            elseif not has then
                found = false
            end
        end
    end
    return found or nil
end

function Guess.Hit(mask, others)
    local bit = Icons.Bit(mask)
    if not bit then
        return nil
    elseif bit ~= 1 then
        local spell = not others and magic(mask)
        if spell then
            return spell, "spell"
        end
        return Icons.School(mask), "school"
    end
    local used = not others and ability()
    if used then
        return used, "spell"
    elseif others or UnitExists("pet") then
        return Icons.SWORD, "school"
    end
    return Icons.Weapon(shooting), "weapon"
end
