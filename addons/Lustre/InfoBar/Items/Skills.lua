-- The Info Bar's Skills item (docs/plan/info-bar.md): weapon skills and Defense against the limit of the level. Skills
-- are read by ID, so a closed heading in the game's own list does not matter.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local DEFENSE, UNARMED, FERAL = 95, 162, 3014
-- In the order of the tooltip and the page.
local SKILLS = { 43, 55, 44, 172, 54, 160, 173, 136, 229, 45, 226, 46, 176, 228, 162, 3014, 95 }
local ICONS = {
    [43] = "sword",
    [44] = "axe",
    [45] = "bow",
    [46] = "gun",
    [54] = "mace",
    [55] = "sword2h",
    [95] = "defense",
    [136] = "staff",
    [160] = "mace",
    [162] = "fist",
    [172] = "axe",
    [173] = "dagger",
    [176] = "thrown",
    [226] = "crossbow",
    [228] = "wand",
    [229] = "polearm",
    [3014] = "fist",
}
-- For the page, which has a switch for each before it is learned.
local NAMES = {
    [43] = "Swords",
    [44] = "Axes",
    [45] = "Bows",
    [46] = "Guns",
    [54] = "Maces",
    [55] = "Two-Handed Swords",
    [95] = "Defense",
    [136] = "Staves",
    [160] = "Two-Handed Maces",
    [162] = "Unarmed",
    [172] = "Two-Handed Axes",
    [173] = "Daggers",
    [176] = "Thrown",
    [226] = "Crossbows",
    [228] = "Wands",
    [229] = "Polearms",
    [3014] = "Feral Combat",
}
-- A weapon's kind (Enum.ItemWeaponSubclass) to its skill.
local WEAPON = 2 -- Enum.ItemClass.Weapon
local OF_KIND = {
    [0] = 44,
    [1] = 172,
    [2] = 45,
    [3] = 46,
    [4] = 54,
    [5] = 160,
    [6] = 229,
    [7] = 43,
    [8] = 55,
    [10] = 136,
    [13] = 162,
    [15] = 173,
    [16] = 176,
    [18] = 226,
    [19] = 228,
}
local HANDS = { 16, 17, 18 } -- main hand, off hand, ranged
local FAR = 10 -- so many points below the limit are worth a word

-- { id, name, icon, rank, max, bonus, secret }, or nil for a skill the character does not have.
local function read(id)
    local info = C_SkillInfo.GetSkillLineInfoByID(id)
    if issecretvalue(info) or type(info) ~= "table" then
        return nil
    end
    local rank, max = info.rank, info.maxRank
    local secret = issecretvalue(rank) or issecretvalue(max) or issecretvalue(info.name)
    if not secret and not (type(rank) == "number" and rank > 0 and type(max) == "number" and max > 0) then
        return nil
    end
    local bonus = info.modifier
    if id == DEFENSE and type(UnitDefenseSkill) == "function" then
        bonus = select(2, UnitDefenseSkill("player")) -- Blizzard's own list takes it from here too
    end
    if issecretvalue(bonus) or type(bonus) ~= "number" then
        bonus = 0
    end
    return { id = id, name = info.name, icon = ICONS[id], rank = rank, max = max, bonus = bonus, secret = secret }
end

local function inForm()
    local _, class = UnitClass("player")
    if class ~= "DRUID" or type(GetShapeshiftForm) ~= "function" then
        return false
    end
    local form = GetShapeshiftForm()
    return not issecretvalue(form) and type(form) == "number" and form ~= 0
end

-- The skills in use now: { ids in order }, { [id] = true }.
local function held()
    if inForm() then
        return { FERAL }, { [FERAL] = true }
    end
    local out, is = {}, {}
    for _, slot in ipairs(HANDS) do
        local item, id = GetInventoryItemID("player", slot), nil
        if issecretvalue(item) then
            id = nil
        elseif item then
            local _, _, _, _, _, class, kind = C_Item.GetItemInfoInstant(item)
            id = class == WEAPON and OF_KIND[kind] or nil
        elseif slot == HANDS[1] then
            id = UNARMED
        end
        if id and not is[id] then
            out[#out + 1], is[id] = id, true
        end
    end
    return out, is
end

local function atLimit(skill)
    return not skill.secret and skill.rank >= skill.max
end

local function cells(get)
    local out = {}
    local function add(id)
        local skill = read(id)
        if not skill then
            return
        end
        local cell = { icon = skill.icon, label = skill.name }
        if get("numbers") ~= false or get("bars") == false then
            if skill.secret then
                cell.secret = skill.rank
            else
                cell.text = tostring(skill.rank)
            end
        end
        if get("bars") ~= false then
            cell.bar = { value = skill.rank, max = skill.max, color = atLimit(skill) and "GOOD" or nil }
        end
        out[#out + 1] = cell
    end
    local now, is = held()
    if get("held") ~= false then
        for _, id in ipairs(now) do
            add(id)
        end
    end
    for _, id in ipairs(SKILLS) do
        if get("skill" .. id) == true and not (is[id] and get("held") ~= false) then
            add(id)
        end
    end
    if not out[1] then
        out[1] = { text = "None", dim = true }
    end
    return out
end

local function line(tip, skill)
    if skill.secret then
        tip:Row({ icon = skill.icon, left = skill.name, right = skill.rank })
        tip:Bar(skill.rank, skill.max)
        return
    end
    local right = string.format("%d / %d", skill.rank, skill.max)
    if skill.bonus ~= 0 then
        right = string.format("%s (%+d)", right, skill.bonus)
    end
    tip:Row({ icon = skill.icon, left = skill.name, right = right, rightColor = atLimit(skill) and "GOOD" or nil })
    tip:Bar(skill.rank, skill.max, nil, atLimit(skill) and "GOOD" or nil)
end

local function tooltip(tip, get)
    local now, is = held()
    tip:Title("Skills")
    tip:Head("In use now")
    local behind = false
    for _, id in ipairs(now) do
        local skill = read(id)
        if skill then
            line(tip, skill)
            behind = behind or not skill.secret and skill.max - skill.rank >= FAR
        end
    end
    if behind then
        tip:Text("Below the limit you miss more often. Fight with it to raise it.", "WARN")
    end
    if get("others") ~= false then
        tip:Head("Other weapons")
        for _, id in ipairs(SKILLS) do
            local skill = not is[id] and id ~= DEFENSE and read(id)
            if skill then
                line(tip, skill)
            end
        end
    end
    local defense = read(DEFENSE)
    if defense then
        tip:Head("When you are hit")
        line(tip, defense)
    end
    tip:Head(nil)
    if not InCombatLockdown() then
        tip:Click("Click: open your skills")
    end
end

-- The page asks for the rows once, at login. So each skill has one, hidden until the character learns it.
local function options()
    local rows = {
        {
            type = "toggle",
            key = "held",
            label = "Weapons in use",
            desc = "The skills of what you hold now. It follows when you change weapons.",
            default = true,
        },
    }
    for _, id in ipairs(SKILLS) do
        rows[#rows + 1] = {
            type = "toggle",
            key = "skill" .. id,
            label = NAMES[id],
            desc = "Always on the bar.",
            default = false,
            hidden = function()
                return read(id) == nil
            end,
        }
    end
    rows[#rows + 1] = {
        type = "toggle",
        key = "numbers",
        label = "Skill as a number",
        desc = "Your skill beside each icon.",
        default = true,
    }
    rows[#rows + 1] = {
        type = "toggle",
        key = "bars",
        label = "Progress bar",
        desc = "How far each skill is from the limit of your level.",
        default = true,
    }
    rows[#rows + 1] = {
        type = "toggle",
        key = "others",
        label = "Other weapons in the tooltip",
        desc = "Lists the skills of weapons you do not hold now.",
        default = true,
    }
    return rows
end

IB.Register({
    id = "skills",
    name = "Skills",
    label = "Skills",
    icon = "skills",
    events = {
        "SKILL_LINES_CHANGED",
        "PLAYER_EQUIPMENT_CHANGED",
        "UPDATE_SHAPESHIFT_FORM",
        "PLAYER_LEVEL_UP",
        "PLAYER_ENTERING_WORLD",
    },
    defaults = { held = true, numbers = true, bars = true, others = true },
    options = options,
    available = function()
        return type(C_SkillInfo) == "table"
            and type(C_SkillInfo.GetSkillLineInfoByID) == "function"
            and type(GetInventoryItemID) == "function"
    end,
    cells = cells,
    tip = tooltip,
    click = function(button)
        if button == "LeftButton" and not InCombatLockdown() and type(ToggleCharacter) == "function" then
            ToggleCharacter("SkillsFrame")
        end
    end,
})
