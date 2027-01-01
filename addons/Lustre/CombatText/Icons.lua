-- Combat Text (docs/plan/combat-text.md): what an icon stands for, and the icon beside a number. This file loads first
-- of its folder, so what all the others share is here too.
--
--   ns.CombatText.Get(key)        a setting under combatText
--   ns.CombatText.Guard(fn)       fn until the first error of any part; then every part stops
--   ns.CombatText.OnStop(fn)      what a part does then
--
--   Icons.Bit(mask)               the school of a hit: its lowest bit of magic, or 1 for a weapon. nil when not known
--   Icons.School(mask)            the picture of that school
--   Icons.Kind(kind)              the picture for a kind of DaylightUI's lines, or nil
--   Icons.Weapon(shooting)        the weapon in hand, or a plain sword
--   Icons.Color(mask)             the color of that school, or of "heal"
--   Icons.New(host, text)         an icon beside a text that moves with its frame
--     Icons.Set(o, file, size, right, gap), Icons.Hide(o)
--
-- The pictures are the game's own, by path. A number may be secret, and then so is every place that hangs from it: an
-- icon is tied to the text and never asked where it is.
local _, ns = ...
if not ns.me then
    return
end

local Combat = {}
ns.CombatText = Combat

function Combat.Get(key)
    return ns.Get("combatText." .. key)
end

local stops = {}
function Combat.OnStop(fn)
    stops[#stops + 1] = fn
end
Combat.Guard = ns.Guard("combatTextError", function()
    for _, fn in ipairs(stops) do
        ns.Try(fn) -- an error in one keeps none of the others from stopping
    end
end)

local Icons = {}
ns.CombatIcons = Icons

local PATH = "Interface\\Icons\\"
local SWORD = PATH .. "INV_Sword_04"
local SHIELD = PATH .. "INV_Shield_06"
local POWER = PATH .. "Spell_Nature_Lightning"
local HEAL = PATH .. "Spell_Holy_FlashHeal"
local WARD = PATH .. "Spell_Holy_PowerWordShield"
local WEAPON = 1
local MAIN_HAND, RANGED = 16, 18 -- inventory slots

-- The bits of a school, as UNIT_COMBAT and C_Spell.GetSchoolString count them. The lowest wins, as in DaylightUI.
Icons.SCHOOLS = { 2, 4, 8, 16, 32, 64 }
local SCHOOL = {
    [WEAPON] = SWORD,
    [2] = PATH .. "Spell_Holy_HolyBolt",
    [4] = PATH .. "Spell_Fire_FlameBolt",
    [8] = PATH .. "Spell_Nature_NatureTouchGrow",
    [16] = PATH .. "Spell_Frost_FrostBolt02",
    [32] = PATH .. "Spell_Shadow_ShadowBolt",
    [64] = PATH .. "Spell_Nature_StarFall",
}
-- DaylightUI's kinds of lines. "spell" has the picture of its school, which comes a moment later.
local KIND = {
    hit = SWORD,
    avoid = SHIELD,
    reduce = SHIELD,
    heal = HEAL,
    hot = HEAL,
    shield = WARD,
    power = POWER,
    powerTick = POWER,
}

local function shade(family, step)
    return ns.Tints.Stops("color:" .. family .. ":" .. step)[1]
end
local COLOR = {
    [WEAPON] = { 1, 0.95, 0.88 },
    [2] = shade("gold", "65"),
    [4] = shade("pumpkin", "55"),
    [8] = shade("forest", "60"),
    [16] = shade("sky", "65"),
    [32] = shade("purple", "65"),
    [64] = shade("fuchsia", "65"),
    heal = shade("meadow", "60"),
}

--- Whether a mask has this bit. Both are plain numbers.
function Icons.Has(mask, bit)
    return math.floor(mask / bit) % 2 == 1
end

function Icons.Bit(mask)
    if type(mask) == "nil" or issecretvalue(mask) or type(mask) ~= "number" then
        return nil
    end
    for _, bit in ipairs(Icons.SCHOOLS) do
        if Icons.Has(mask, bit) then
            return bit
        end
    end
    return Icons.Has(mask, WEAPON) and WEAPON or nil
end

function Icons.School(mask)
    return SCHOOL[Icons.Bit(mask)]
end
function Icons.Kind(kind)
    return KIND[kind]
end
function Icons.Color(mask)
    return COLOR[mask == "heal" and mask or Icons.Bit(mask) or WEAPON]
end

function Icons.Weapon(shooting)
    local file = shooting and GetInventoryItemTexture("player", RANGED)
    return file or GetInventoryItemTexture("player", MAIN_HAND) or SWORD
end
Icons.SWORD = SWORD

-- ---------------------------------------------------------------------------------------------
-- The icon beside a number
-- ---------------------------------------------------------------------------------------------

function Icons.New(host, text)
    local frame = CreateFrame("Frame", nil, host)
    frame:SetAllPoints(host)
    frame:EnableMouse(false)
    frame:Hide()
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetColorTexture(0, 0, 0, 0.85)
    local picture = frame:CreateTexture(nil, "ARTWORK")
    picture:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- without the rim the game's icons have
    back:SetPoint("TOPLEFT", picture, "TOPLEFT", -1, 1)
    back:SetPoint("BOTTOMRIGHT", picture, "BOTTOMRIGHT", 1, -1)
    return { frame = frame, picture = picture, text = text }
end

--- file = a picture or nil for none, size in units, right = behind the text and not before it, gap = the space between.
function Icons.Set(o, file, size, right, gap)
    if type(file) == "nil" then
        return Icons.Hide(o)
    end
    local picture = o.picture
    picture:SetTexture(file)
    picture:SetSize(size, size)
    picture:ClearAllPoints()
    if right then
        picture:SetPoint("LEFT", o.text, "RIGHT", gap, 0)
    else
        picture:SetPoint("RIGHT", o.text, "LEFT", -gap, 0)
    end
    o.frame:Show()
end

function Icons.Hide(o)
    o.frame:Hide()
end
