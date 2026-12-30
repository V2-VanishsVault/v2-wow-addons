-- What still gives a skill point (ADR-0138, ADR-0140). This is the only file that names Glowey's Recipes. It is read
-- while the game runs, through its public API and the tables it exports; nothing of it is in Lustre.
--
--   IB.Recipes.Learn()          TRADE_SKILL_LIST_UPDATE: remembers what the open window shows. True when that changed
--   IB.Recipes.For(line, rank)  a new table:
--     recipes   { { name, icon, step, count, points, gray, wait } }, best first; nil = nothing is known yet.
--               step = 1 orange, 2 yellow, 3 green. count = how many the bags allow, nil when we cannot tell.
--               gray = the skill from which it gives nothing. wait = the time until it can be made again, as text
--     gather    the same for herbs and ores: { { name, icon, step, need, green, gray, here } }; nil = not told
--     nextOne   the next herb or ore, { name, icon, need }, or nil
--     levels    for skinning: { { step, low, high } }; zone = { low, high } of those here, empty without any
--     water     for fishing: the skill this zone asks for
--     untaught  how many recipes trainers have for this skill that the character does not know
--     old       the recipes' colors are from a lower skill: the window has to be opened again
--     later     what can be gathered is not there yet, because of a fight
--     source, hint   the helper that answered, or the one to recommend
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar
local Recipes = {}
IB.Recipes = Recipes

local GATHER_ADDON = "DaylightRecipes_GatherData"
local HERBS, ORES, SKINS, FISH = 182, 186, 393, 356
local GATHERS = { [HERBS] = true, [ORES] = true, [SKINS] = true, [FISH] = true }
-- How far above the skill it needs a herb, ore or skin turns yellow, green and gray (research 35).
local YELLOW, GREEN, GRAY = 25, 50, 100
local HIGHEST_CREATURE = 63

local function isNumber(value)
    return not issecretvalue(value) and type(value) == "number"
end

local function isTable(value)
    return not issecretvalue(value) and type(value) == "table"
end

local function itemName(item)
    local name = C_Item.GetItemNameByID(item)
    return not issecretvalue(name) and name or nil
end

-- How many crafts the bags allow. materials = { { item, count } }.
local function countOf(materials)
    local least
    for _, one in ipairs(materials) do
        local have = C_Item.GetItemCount(one[1])
        if not isNumber(have) or not isNumber(one[2]) or one[2] <= 0 then
            return nil
        end
        local crafts = math.floor(have / one[2])
        least = least and math.min(least, crafts) or crafts
    end
    return least
end

-- Orange before yellow before green; in each what can be made now, then what gives points longest.
local function sortRecipes(list)
    table.sort(list, function(a, b)
        if a.step ~= b.step then
            return a.step < b.step
        end
        local canA, canB = (a.count or 0) > 0 and not a.wait, (b.count or 0) > 0 and not b.wait
        if canA ~= canB then
            return canA
        elseif (a.gray or 0) ~= (b.gray or 0) then
            return (a.gray or 0) > (b.gray or 0)
        end
        return a.name < b.name
    end)
    return list
end

-- ---------------------------------------------------------------------------------------------
-- What the game shows once a profession's window was open
-- ---------------------------------------------------------------------------------------------

local seen = {} -- skill line -> { rank, recipes = { [spell] = { name, icon, step, points, materials } } }

local function call(name, ...)
    local fn = C_TradeSkillUI and C_TradeSkillUI[name]
    if type(fn) == "function" then
        local ok, answer = ns.Try(fn, ...)
        return ok and answer or nil
    end
end

local function materialsOf(spell)
    local plan = call("GetRecipeSchematic", spell, false)
    if not isTable(plan) or not isTable(plan.reagentSlotSchematics) then
        return nil
    end
    local out = {}
    for _, slot in ipairs(plan.reagentSlotSchematics) do
        local first = slot.required and isTable(slot.reagents) and slot.reagents[1]
        if first and first.itemID then
            out[#out + 1] = { first.itemID, slot.quantityRequired }
        end
    end
    return out[1] and out or nil
end

-- The game counts from 0 (orange) to 3 (gray).
local function stepOf(info)
    return isNumber(info.relativeDifficulty) and info.relativeDifficulty + 1 or nil
end

-- True while the window shows a profession that is not this character's own.
local function foreign()
    return call("IsTradeSkillLinked") or call("IsTradeSkillGuild") or call("IsTradeSkillGuildMember")
end

function Recipes.Learn()
    -- With a helper there is nothing to remember: it knows more.
    if IB.Helper("professions") or foreign() or call("IsNPCCrafting") then
        return false
    end
    local base, ids = call("GetBaseProfessionInfo"), call("GetFilteredRecipeIDs")
    local line = isTable(base) and base.professionID
    if not isNumber(line) or not isTable(ids) or not ids[1] then
        return false
    end
    -- On Forever the window may give 0 for the skill: then we do not know how old the colors are.
    local rank = isNumber(base.skillLevel) and base.skillLevel > 0 and base.skillLevel or nil
    local mine = seen[line] or { recipes = {} }
    local changed = mine.rank ~= rank
    for _, spell in ipairs(ids) do
        local info = call("GetRecipeInfo", spell)
        if isTable(info) and info.learned and stepOf(info) and type(info.name) == "string" then
            local one = mine.recipes[spell]
            if not one then
                one = { materials = materialsOf(spell) }
                mine.recipes[spell] = one
                changed = true
            end
            changed = changed or one.step ~= stepOf(info)
            one.name, one.icon, one.step, one.points = info.name, info.icon, stepOf(info), info.numSkillUps
        end
    end
    if next(mine.recipes) then
        mine.rank = rank
        seen[line] = mine
    end
    return changed
end

local function fromGame(line, rank)
    local mine = seen[line]
    if not mine then
        return nil
    end
    local out, old = {}, false
    for spell, one in pairs(mine.recipes) do
        local info = call("GetRecipeInfo", spell)
        local now = isTable(info) and stepOf(info)
        old = old or not now and mine.rank ~= nil and mine.rank ~= rank
        local step = now or one.step
        if step <= 3 then
            out[#out + 1] = {
                name = one.name,
                icon = one.icon,
                step = step,
                points = isNumber(one.points) and one.points or 1,
                count = one.materials and countOf(one.materials),
            }
        end
    end
    return sortRecipes(out), old
end

-- ---------------------------------------------------------------------------------------------
-- Glowey's Recipes
-- ---------------------------------------------------------------------------------------------

local function api()
    local addon = _G.DaylightRecipes
    local calls = type(addon) == "table" and addon.API
    if type(calls) == "table" and calls.major == 1 then
        return calls
    end
end

local byLine, indexed -- skill line -> { spells }, made once from the table in indexed

local function spellsOf(all, line)
    if indexed ~= all then
        byLine, indexed = {}, all
        for spell, row in pairs(all) do
            local at = type(row) == "table" and row[1]
            if at then
                byLine[at] = byLine[at] or {}
                table.insert(byLine[at], spell)
            end
        end
    end
    return byLine[line] or {}
end

local function pairsOf(flat)
    local out = {}
    for i = 1, #flat - 1, 2 do
        out[#out + 1] = { flat[i], flat[i + 1] }
    end
    return out
end

-- steps = the skill at which it is orange, yellow, green and gray.
local function stepAt(steps, rank)
    if type(steps) ~= "table" or type(steps[2]) ~= "number" or type(steps[3]) ~= "number" then
        return nil
    elseif type(steps[4]) ~= "number" then
        return nil
    end
    return rank < steps[2] and 1 or rank < steps[3] and 2 or rank < steps[4] and 3 or 4
end

-- A call that not every version has.
local function maybe(calls, name, ...)
    if type(calls[name]) == "function" then
        return calls[name](...)
    end
end

local function knownRecipe(calls, spell, row, rank)
    local step = stepAt(row[2], rank)
    if not step or step > 3 or maybe(calls, "Ignored", spell) then
        return nil
    end
    local name = C_Spell.GetSpellName(spell)
    if issecretvalue(name) or not name then
        return nil
    end
    local item = maybe(calls, "Output", spell)
    local left, words = maybe(calls, "ReadyIn", spell)
    return {
        name = name,
        icon = item and C_Item.GetItemIconByID(item) or C_Spell.GetSpellTexture(spell),
        step = step,
        points = 1,
        count = type(row[3]) == "table" and countOf(pairsOf(row[3])) or nil,
        gray = row[2][4],
        wait = type(left) == "number" and left > 0 and type(words) == "string" and words or nil,
    }
end

local function canBeTaught(calls, spell, rank)
    local at = maybe(calls, "LearnAt", spell)
    if type(at) ~= "number" or at > rank or type(maybe(calls, "TrainerCost", spell)) ~= "number" then
        return false
    end
    local side = maybe(calls, "VariantFaction", spell)
    return not side or side == maybe(calls, "Faction")
end

local function askRecipes(line, rank)
    local calls = api()
    local all, known = calls.Recipes(), calls.Known()
    if type(all) ~= "table" or type(known) ~= "table" then
        return nil
    end
    local out, untaught = {}, 0
    local spells = spellsOf(all, line)
    if not spells[1] then
        return nil
    end
    for _, spell in ipairs(spells) do
        if known[spell] then
            out[#out + 1] = knownRecipe(calls, spell, all[spell], rank)
        elseif canBeTaught(calls, spell, rank) then
            untaught = untaught + 1
        end
    end
    return sortRecipes(out), untaught
end

-- The tables of its gathering data. It is an AddOn of its own that loads when asked: on the first hover that needs it,
-- never in a fight, and once.
local asked = false
local function gatherTables()
    local function read()
        local data = _G.DaylightRecipesGatherData
        if type(data) == "table" and data.format == 1 and type(data.tables) == "table" then
            return data.tables
        end
    end
    local tables = read()
    if not tables and not asked then
        if InCombatLockdown() then
            return nil, true
        end
        asked = true
        ns.Try(C_AddOns.LoadAddOn, GATHER_ADDON)
        tables = read()
    end
    return tables
end

local function zoneOf(tables)
    local map = C_Map.GetBestMapForUnit("player")
    if isNumber(map) and type(tables.GatherZones) == "table" then
        local zone = tables.GatherZones[map]
        return type(zone) == "table" and zone or nil
    end
end

local function gatherStep(need, rank)
    return stepAt({ need, need + YELLOW, need + GREEN, need + GRAY }, rank)
end

-- Many objects are the same herb or ore: one row for each thing they give at the same skill.
local function askNodes(tables, line, rank, answer)
    if type(tables.GatherNodes) ~= "table" or type(tables.GatherLoot) ~= "table" then
        return nil
    end
    local zone = zoneOf(tables)
    local here = zone and type(zone.nodes) == "table" and zone.nodes or {}
    local rows, list = {}, {}
    for entry, node in pairs(tables.GatherNodes) do
        if type(node) == "table" and node[3] == line and type(node[1]) == "number" then
            local loot = tables.GatherLoot[node[2]]
            local item = type(loot) == "table" and loot[1]
            local key = tostring(item or node[4]) .. ":" .. node[1]
            local row = rows[key]
            if not row then
                row = { need = node[1], item = item, spare = node[4] }
                rows[key] = row
                list[#list + 1] = row
            end
            row.here = row.here or here[entry] ~= nil
            -- The game answers nothing until it has loaded the item: the shortest English name stands in.
            if type(node[4]) == "string" and #node[4] < #tostring(row.spare) then
                row.spare = node[4]
            end
        end
    end
    local out, nextOne = {}, nil
    for _, row in ipairs(list) do
        row.name = row.item and itemName(row.item) or tostring(row.spare)
        row.icon = row.item and C_Item.GetItemIconByID(row.item) or nil
        if row.need > rank then
            local sooner = not nextOne or row.need < nextOne.need
            if sooner or row.need == nextOne.need and row.name < nextOne.name then
                nextOne = row
            end
        else
            row.step = gatherStep(row.need, rank)
            row.green, row.gray = row.need + GREEN, row.need + GRAY
            if row.step <= 3 then
                out[#out + 1] = row
            end
        end
    end
    table.sort(out, function(a, b)
        if a.step ~= b.step then
            return a.step < b.step
        elseif a.here ~= b.here then
            return a.here
        elseif a.need ~= b.need then
            return a.need > b.need
        end
        return a.name < b.name
    end)
    answer.gather, answer.nextOne = out, nextOne
    return answer
end

-- The skill a creature of this level needs: 1 up to level 10, then 10 a level up to 20, then 5 times its level.
local function skinNeed(level)
    return level <= 10 and 1 or level <= 20 and (level - 10) * 10 or level * 5
end

-- 4 also for a creature that is still too hard.
local function skinStep(level, rank)
    local need = skinNeed(level)
    return need <= rank and gatherStep(need, rank) or 4
end

local function askSkins(tables, rank, answer)
    local levels = {}
    for level = HIGHEST_CREATURE, 1, -1 do
        local step = skinStep(level, rank)
        if step <= 3 then
            local last = levels[#levels]
            if last and last.step == step then
                last.low = level
            else
                levels[#levels + 1] = { step = step, low = level, high = level }
            end
        end
    end
    answer.levels = levels
    local zone, mobs = zoneOf(tables), tables.GatherMobs
    if zone and type(zone.mobs) == "table" and type(mobs) == "table" then
        local low, high
        for entry in pairs(zone.mobs) do
            local mob = mobs[entry]
            for i = 3, type(mob) == "table" and #mob or 0, 2 do
                if mob[i] == SKINS and type(mob[1]) == "number" and type(mob[2]) == "number" then
                    for level = mob[1], mob[2] do
                        if skinStep(level, rank) <= 3 then
                            low, high = math.min(low or level, level), math.max(high or level, level)
                        end
                    end
                end
            end
        end
        answer.zone = { low, high }
    end
    return answer
end

local function askGather(line, rank)
    local tables, later = gatherTables()
    if not tables then
        return later and { later = true } or nil
    elseif line == SKINS then
        return askSkins(tables, rank, {})
    elseif line == FISH then
        local zone = zoneOf(tables)
        local fish = zone and zone.fish
        local need = type(fish) == "table" and fish[1]
        return type(need) == "number" and { water = math.max(1, need) } or nil
    end
    return askNodes(tables, line, rank, {})
end

IB.AddHelper("professions", {
    id = "glowey",
    name = "Glowey's Recipes",
    ready = function()
        local calls = api()
        return calls ~= nil and type(calls.Known) == "function" and type(calls.Recipes) == "function"
    end,
    -- what = "recipes" or "gather"
    ask = function(what, line, rank)
        return (what == "gather" and askGather or askRecipes)(line, rank)
    end,
})

-- ---------------------------------------------------------------------------------------------

--- What still gives a point in a profession; the top of this file says what comes back. line = its skill line, rank =
--- the skill now, a plain number.
function Recipes.For(line, rank)
    local helper, best = IB.Helper("professions")
    local out = {}
    if helper then
        local gather = GATHERS[line] and IB.Ask("professions", "gather", line, rank)
        for key, value in pairs(gather or {}) do
            out[key] = value
        end
        out.recipes, out.untaught = IB.Ask("professions", "recipes", line, rank)
        if out.recipes or gather and not gather.later then
            out.source = helper.name
        end
    else
        out.recipes, out.old = fromGame(line, rank)
        out.hint = best
    end
    return out
end
