-- The Info Bar's icons (ADR-0139): a name to what a texture needs. scripts/info-bar-shapes.ts draws ours.
--   solid   one color: our white drawing, which the caller colors
--   color   the game's own picture, shown from the game's files and never copied. Where we know of none, or the game
--           has it no more, our painted one, and else our drawing in one fitting color
-- Names: those of ICONS below and of ALIASES. Case, spaces, "-" and "_" do not matter: "First Aid" finds firstaid.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local RIMMED = { 0.08, 0.92, 0.08, 0.92 } -- the game's square icons have a dark rim, cut off here
local HEARTHSTONE = 6948
local NO_ICON = 134400 -- the question mark: the game does not know it either

-- atlas, file, item, spell: the game's picture (of the item or spell with that number). painted: we drew one in
-- color. tint: for our one-color drawing in its place.
-- drawn: the name of the drawing, when it is another's.
local ICONS = {
    coin = { atlas = "coin-gold", tint = { 1, 0.82, 0.3 } },
    gold = { drawn = "coin", atlas = "coin-gold", tint = { 1, 0.82, 0.3 } },
    silver = { drawn = "coin", atlas = "coin-silver", tint = { 0.8, 0.83, 0.88 } },
    copper = { drawn = "coin", atlas = "coin-copper", tint = { 0.87, 0.52, 0.32 } },
    anvil = { atlas = "SpellIcon-256x256-Repair", painted = true },
    hammer = { item = 5956, coords = RIMMED, painted = true }, -- Blacksmith Hammer

    alchemy = { atlas = "worldquest-icon-alchemy", tint = { 0.55, 0.85, 0.5 } },
    blacksmithing = { atlas = "worldquest-icon-blacksmithing", tint = { 0.7, 0.76, 0.85 } },
    cooking = { atlas = "worldquest-icon-cooking", tint = { 0.95, 0.65, 0.35 } },
    enchanting = { atlas = "worldquest-icon-enchanting", tint = { 0.75, 0.55, 1 } },
    engineering = { atlas = "worldquest-icon-engineering", tint = { 0.9, 0.75, 0.4 } },
    firstaid = { atlas = "worldquest-icon-firstaid", tint = { 0.95, 0.4, 0.4 } },
    fishing = { atlas = "worldquest-icon-fishing", tint = { 0.45, 0.75, 1 } },
    herbalism = { atlas = "worldquest-icon-herbalism", tint = { 0.5, 0.85, 0.35 } },
    leatherworking = { atlas = "worldquest-icon-leatherworking", tint = { 0.8, 0.58, 0.38 } },
    mining = { atlas = "worldquest-icon-mining", tint = { 0.75, 0.72, 0.68 } },
    skinning = { atlas = "worldquest-icon-skinning", tint = { 0.88, 0.7, 0.5 } },
    tailoring = { atlas = "worldquest-icon-tailoring", tint = { 0.85, 0.6, 0.85 } },

    sword = { item = 25, coords = RIMMED, painted = true }, -- Worn Shortsword
    sword2h = { item = 1194, coords = RIMMED, painted = true }, -- Bastard Sword
    axe = { item = 37, coords = RIMMED, painted = true }, -- Worn Axe
    mace = { item = 36, coords = RIMMED, painted = true }, -- Worn Mace
    dagger = { item = 2092, coords = RIMMED, painted = true }, -- Worn Dagger
    staff = { item = 35, coords = RIMMED, painted = true }, -- Bent Staff
    bow = { item = 2504, coords = RIMMED, painted = true }, -- Worn Shortbow
    gun = { item = 2508, coords = RIMMED, painted = true }, -- Old Blunderbuss
    crossbow = { item = 15807, coords = RIMMED, painted = true }, -- Light Crossbow
    wand = { item = 5069, coords = RIMMED, painted = true }, -- Fire Wand
    polearm = { item = 15810, coords = RIMMED, painted = true }, -- Short Spear
    fist = { item = 15903, coords = RIMMED, painted = true }, -- Right-Handed Claw
    thrown = { item = 2947, coords = RIMMED, painted = true }, -- Small Throwing Knife
    defense = { item = 2362, coords = RIMMED, painted = true }, -- Worn Wooden Shield

    gauge = { painted = true },
    signal = { painted = true },
    chip = { painted = true },

    strength = { spell = 8075, coords = RIMMED, painted = true }, -- Strength of Earth Totem
    agility = { spell = 8835, coords = RIMMED, painted = true }, -- Grace of Air Totem
    stamina = { spell = 1243, coords = RIMMED, painted = true }, -- Power Word: Fortitude
    intellect = { spell = 1459, coords = RIMMED, painted = true }, -- Arcane Intellect
    spirit = { spell = 14752, coords = RIMMED, painted = true }, -- Divine Spirit
    armor = { spell = 465, coords = RIMMED, painted = true }, -- Devotion Aura
    heart = { painted = true },
    xp = { file = "Interface\\Icons\\XP_Icon", coords = RIMMED },

    friends = { atlas = "friends-icon-addFriend", tint = { 0.45, 0.75, 1 } },
    activity = { tint = { 1, 0.82, 0.35 } }, -- the game has no bell we know of
    guild = { atlas = "UI-HUD-MicroMenu-GuildCommunities-Up", tint = { 0.9, 0.4, 0.4 } },
    die = { file = "Interface\\Buttons\\UI-GroupLoot-Dice-Up" },
    pin = { atlas = "waypoint-mappin-minimap-untracked", tint = { 1, 0.45, 0.35 } },
    bag = { file = "Interface\\Icons\\ui-hud-actionbar-bag" },
    boot = { item = 43, coords = RIMMED, painted = true }, -- Squire's Boots
    hearthstone = { item = HEARTHSTONE, coords = RIMMED, painted = true },
    envelope = { atlas = "ui-hud-minimap-mail-icon", tint = { 1, 0.86, 0.55 } },
    clock = { file = "Interface\\Icons\\INV_Misc_PocketWatch_01", coords = RIMMED },
    sun = { painted = true },
    moon = { painted = true },
    firefly = { painted = true },
    spec = { atlas = "UI-HUD-MicroMenu-SpecTalents-Up", tint = { 0.75, 0.6, 1 } },
}

local ALIASES = {
    currency = "coin",
    money = "coin",
    durability = "anvil",
    professions = "hammer",
    skills = "sword",
    twohandsword = "sword2h",
    greatsword = "sword2h",
    unarmed = "fist",
    shield = "defense",
    performance = "gauge",
    fps = "gauge",
    ping = "signal",
    latency = "signal",
    memory = "chip",
    health = "heart",
    experience = "xp",
    loot = "die",
    dice = "die",
    location = "pin",
    bags = "bag",
    speed = "boot",
    mail = "envelope",
    time = "clock",
    lightningbug = "firefly",
}

local SMALL, LARGE = 32, 64 -- the two sizes of each drawing, in pixels
local USUAL = 16 -- about what an icon on a bar is

local function entryOf(name)
    if type(name) ~= "string" then
        return nil
    end
    name = string.gsub(string.lower(name), "[%s_-]", "")
    name = ALIASES[name] or name
    return ICONS[name], name
end

-- How many pixels of the screen that many units are.
local function pixels(size)
    local _, height = GetPhysicalScreenSize()
    return size * UIParent:GetEffectiveScale() * (height or 768) / 768
end

local function ours(name, painted, size)
    local side = pixels(size or USUAL) > SMALL and LARGE or SMALL
    return ns.Texture(string.format("infobar/%s%s-%d", name, painted and "-color" or "", side))
end

-- Atlases the game has. A missing one is asked for again: it costs little and is not expected.
local there = {}
local function hasAtlas(atlas)
    if not there[atlas] then
        there[atlas] = C_Texture.GetAtlasInfo(atlas) ~= nil
    end
    return there[atlas]
end

-- The game's own picture, or nil.
local function games(entry)
    if entry.atlas then
        return hasAtlas(entry.atlas) and { atlas = entry.atlas } or nil
    elseif entry.file then
        return { file = entry.file, coords = entry.coords }
    end
    local icon
    if entry.item then
        icon = C_Item.GetItemIconByID(entry.item)
    elseif entry.spell and C_Spell and C_Spell.GetSpellTexture then
        icon = C_Spell.GetSpellTexture(entry.spell)
    end
    return icon and icon ~= NO_ICON and { file = icon, coords = entry.coords } or nil
end

--- What to draw for an icon, a new table: { file or atlas, coords = { left, right, top, bottom } or nil, color = { r,
--- g, b } or nil }; nil for a name we do not know. style = "solid", to be colored by the caller, or "color". size = how
--- large it will be, in units; left out, as on a bar. solidColor = { r, g, b } in "solid": the caller uses it before
--- the color the player picked. Gold, silver and copper share one drawing, so only their color tells them apart.
function IB.Icon(name, style, size)
    local entry, found = entryOf(name)
    if not entry then
        return nil
    end
    local drawing = entry.drawn or found
    if style ~= "color" then
        return { file = ours(drawing, false, size), solidColor = entry.drawn and entry.tint or nil }
    end
    local art = games(entry)
    if art then
        return art
    elseif entry.painted then
        return { file = ours(drawing, true, size) }
    end
    return { file = ours(drawing, false, size), color = entry.tint }
end

--- Every name IB.Icon knows, sorted, without the aliases.
function IB.IconNames()
    local out = {}
    for name in pairs(ICONS) do
        out[#out + 1] = name
    end
    table.sort(out)
    return out
end
