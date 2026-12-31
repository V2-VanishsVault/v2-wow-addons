-- The character's talents, for everything of ours that asks: the Info Bar's Spec item (InfoBar/Items/Spec.lua) and
-- the circles' "Follow my talents" (Circles.lua). It only reads, and only when asked.
--
-- Forever has no specializations to ask for. A character has one or two talent sets, and each is a trait config with
-- the class's three trees as groups. The points of a tree are read as the game's own talent window reads them for the
-- number above each tree (Blizzard_PlayerSpells/Camelot/ClassTalents).
--
-- Which tree is which: the game gives a tree a place in a list and a name in the player's language, and no document
-- says that the list is in the same order for every class. So the place alone counts for nothing here. A tree is known
-- by its English name, or by a talent in it: spell numbers are the same in every language. A tree with neither stays
-- unknown, and nothing follows it.
local _, ns = ...
if not ns.me then
    return
end

local TalentTree = {}
ns.TalentTree = TalentTree

local function plain(value)
    if not issecretvalue(value) then
        return value
    end
end

local function number(value)
    value = plain(value)
    return type(value) == "number" and value or nil
end

local function text(value)
    value = plain(value)
    return type(value) == "string" and value ~= "" and value or nil
end

local function list(value)
    value = plain(value)
    return type(value) == "table" and value or {}
end

--- False in a client without the calls. Then nothing else here may be called.
function TalentTree.Available()
    return type(C_Traits) == "table"
        and type(C_Traits.GetGroupCurrencyInfo) == "function"
        and type(C_SpecializationInfo) == "table"
        and type(C_SpecializationInfo.GetCombatConfigIDForSpecGroup) == "function"
end

--- The talent set in use: 1, or 2 with dual specialization.
function TalentTree.Active()
    return number(C_SpecializationInfo.GetActiveSpecGroup()) or 1
end

-- Adds a config's trees to set.trees, in the order of the talent window. False when a number cannot be read.
local function addTrees(set, config, treeID)
    local ids, spent = {}, {}
    local groups = list(C_Traits.GetGroupDisplayInfoByTreeID(treeID))
    for _, group in ipairs(groups) do
        ids[#ids + 1] = number(group.groupID)
    end
    if not ids[1] then
        return true
    end
    for _, info in ipairs(list(C_Traits.GetGroupCurrencyInfo(config, ids))) do
        local id = number(info.traitNodeGroupID)
        local currency = list(info.currencyInfos)[1]
        if id and currency then
            spent[id] = number(currency.spent)
            if not spent[id] then
                return false
            end
        end
    end
    for _, group in ipairs(groups) do
        local id = number(group.groupID)
        local points = id and spent[id] or 0 -- nothing said: the game's window writes 0 too
        set.trees[#set.trees + 1] = {
            name = text(group.displayName) or "?",
            icon = number(group.icon),
            points = points,
            group = id,
            tree = treeID,
        }
        set.spent = set.spent + points
    end
    return true
end

--- A talent set: { trees = { { name, icon, points, group, tree } }, spent, left, config, top = the tree with the most
--- points, nil without points and with two at the top }. nil for a set that was never used, or that the game does not
--- tell about now.
function TalentTree.Read(index)
    local config = number(C_SpecializationInfo.GetCombatConfigIDForSpecGroup(index))
    local info = config and plain(C_Traits.GetConfigInfo(config))
    if type(info) ~= "table" then
        return nil
    end
    local set = { trees = {}, spent = 0, left = 0, config = config }
    for _, treeID in ipairs(list(info.treeIDs)) do
        if not addTrees(set, config, treeID) then
            return nil
        end
        -- The first currency is the talent points, as in the game's window.
        local all = C_Traits.GetTreeCurrencyInfo and C_Traits.GetTreeCurrencyInfo(config, treeID, false)
        local currency = list(all)[1]
        set.left = set.left + (currency and number(currency.quantity) or 0)
    end
    if not set.trees[1] then
        return nil
    end
    local most = 0
    for _, tree in ipairs(set.trees) do
        if tree.points > most then
            most, set.top = tree.points, tree
        elseif tree.points == most then
            set.top = nil
        end
    end
    return set
end

-- ---------------------------------------------------------------------------------------------
-- Which tree it is
-- ---------------------------------------------------------------------------------------------

-- Each class's trees as we number them, 1 to 3 (a design's `tree`): the name, and two talents that are in no other
-- tree. Two, so that a talent the game moves or removes does not cost us the tree.
local TREES = {
    WARRIOR = { { "Arms", 12294, 12292 }, { "Fury", 23881, 12328 }, { "Protection", 23922, 12809 } },
    PALADIN = { { "Holy", 20237, 20205 }, { "Protection", 20127, 20925 }, { "Retribution", 20101, 20066 } },
    HUNTER = { { "Beast Mastery", 19574, 19577 }, { "Marksmanship", 19426, 19503 }, { "Survival", 19184, 19168 } },
    ROGUE = { { "Assassination", 14138, 14186 }, { "Combat", 13877, 13750 }, { "Subtlety", 14185, 16511 } },
    PRIEST = { { "Discipline", 10060, 14523 }, { "Holy", 14889, 20711 }, { "Shadow", 15473, 15487 } },
    SHAMAN = { { "Elemental", 16166, 16089 }, { "Enhancement", 16255, 16268 }, { "Restoration", 16179, 16188 } },
    MAGE = { { "Arcane", 12042, 12043 }, { "Fire", 11129, 11113 }, { "Frost", 11426, 12472 } },
    WARLOCK = { { "Affliction", 18265, 18174 }, { "Demonology", 19028, 18697 }, { "Destruction", 17788, 18073 } },
    DRUID = { { "Balance", 24858, 16814 }, { "Feral", 17007, 16934 }, { "Restoration", 17116, 17063 } },
}
local ALSO = { ["Feral Combat"] = "Feral" }

--- The English name of a class's tree, 1 to 3; nil when there is none.
function TalentTree.Name(class, place)
    local tree = TREES[class] and TREES[class][place]
    return tree and tree[1]
end

-- The spell numbers of the talents in a tree, as a set.
local function spellsOf(config, tree)
    local out = {}
    for _, id in ipairs(list(C_Traits.GetTreeNodes(tree.tree))) do
        local node = list(C_Traits.GetNodeInfo(config, id))
        local inside = false
        for _, group in ipairs(list(node.groupIDs)) do
            inside = inside or plain(group) == tree.group
        end
        for _, entry in ipairs(inside and list(node.entryIDs) or {}) do
            local definition = number(list(C_Traits.GetEntryInfo(config, entry)).definitionID)
            local spell = definition and number(list(C_Traits.GetDefinitionInfo(definition)).spellID)
            if spell then
                out[spell] = true
            end
        end
    end
    return out
end

-- By talents: the one place whose talents are in the tree. nil for none, and for more than one.
local function placeBySpells(class, config, tree)
    if not (tree.group and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then
        return nil
    elseif not (C_Traits.GetEntryInfo and C_Traits.GetDefinitionInfo) then
        return nil
    end
    local spells, found = spellsOf(config, tree), nil
    for place, known in ipairs(TREES[class]) do
        if spells[known[2]] or spells[known[3]] then
            if found then
                return nil
            end
            found = place
        end
    end
    return found
end

local places = {} -- by group: what its talents said, once they said something

local function placeOf(class, config, tree)
    local name = ALSO[tree.name] or tree.name
    for place, known in ipairs(TREES[class]) do
        if known[1] == name then
            return place
        end
    end
    local place = tree.group and places[tree.group] or placeBySpells(class, config, tree)
    if tree.group then
        places[tree.group] = place
    end
    return place
end

--- The tree of the player's own character with the most points in the set in use: its place, 1 to 3, as in a design's
--- `tree`. nil, and why: "none" when no tree leads or the game does not say, "unknown" when we cannot tell which tree
--- it is.
function TalentTree.Own(class)
    local set = TREES[class] and TalentTree.Available() and TalentTree.Read(TalentTree.Active())
    if not (set and set.top) then
        return nil, "none"
    end
    local place = placeOf(class, set.config, set.top)
    if not place then
        return nil, "unknown"
    end
    return place
end
