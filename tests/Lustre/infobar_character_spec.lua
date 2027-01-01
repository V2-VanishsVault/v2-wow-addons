-- The character's items of the Info Bar: Recipes.lua, and Items/Professions, Skills, Stats and Speed. The game's
-- functions are fakes written here from its API docs; the helper's from the header of its API.lua.
local Info = dofile("tests/Lustre/infobar.lua")(Harness)

local FILES = { "Recipes", "Ledger", "Items/Professions", "Items/Skills", "Items/Stats", "Items/Spec", "Items/Speed" }

-- The files under test, loaded after the Info Bar and before login. game.saved = what LustreLedgerDB has from before;
-- game.clock = the seconds of time() at GetTime() 0; place = where the first bar is.
local function boot(places, game, items, place)
    return Info.boot({
        infoBar = Info.saved(places, { items = items, bars = place and { b1 = { on = true, place = place } } }),
        art = true,
        before = function(_, it)
            local env = it.env
            env.C_Texture = {
                GetAtlasInfo = function()
                    return {}
                end,
            }
            env.C_Item = {
                GetItemCount = function(id)
                    return (game.bags or {})[id] or 0
                end,
                GetItemNameByID = function(id)
                    return "Item " .. id
                end,
                GetItemIconByID = function()
                    return 135
                end,
                GetItemInfoInstant = function(id)
                    local kind = game.weapons[id]
                    return id, "", "", "", 1, kind and 2 or 4, kind or 0
                end,
                GetItemStats = function(link)
                    return game.gear and game.gear[link]
                end,
            }
            env.C_Spell = {
                GetSpellName = function(id)
                    return "Spell " .. id
                end,
                GetSpellTexture = function()
                    return 136
                end,
            }
            env.C_Map = {
                GetBestMapForUnit = function()
                    return 1411
                end,
            }
            env.C_AddOns.LoadAddOn = function()
                return false, "MISSING"
            end
            env.UnitGUID = function()
                return "Player-1-A"
            end
            env.GetRealmName = function()
                return "Test Realm"
            end
            env.GetMoney = function()
                return 500
            end
            env.time = function()
                return (game.clock or 100000) + (game.time or 0)
            end
            for name, value in pairs(game.env or {}) do
                env[name] = value
            end
            for _, file in ipairs(FILES) do
                local chunk = assert(loadfile("addons/Lustre/InfoBar/" .. file .. ".lua"))
                setfenv(chunk, env)
                chunk("Lustre", it.ns)
            end
            env.LustreLedgerDB = game.saved
            it.session:fire("ADDON_LOADED", "Lustre")
        end,
    })
end

local function on(id)
    return { b1 = { s1 = { id } } }
end

local function read(it, id)
    return (it.IB.Read(id))
end

local function hover(it, id)
    it.session:script(Info.frame(it, id), "OnEnter")
    return it.env.GameTooltip:text()
end

local function has(text, part)
    assert.is_true(text:find(part, 1, true) ~= nil, "no '" .. part .. "' in:\n" .. text)
end

local function hasNot(text, part)
    assert.is_true(text:find(part, 1, true) == nil, "'" .. part .. "' in:\n" .. text)
end

-- ---------------------------------------------------------------------------------------------

-- Tailoring 60 of 75 and Mining 70 of 150, then Cooking 1 of 75.
local function professions(more)
    local list = {
        { "Tailoring", 1, 60, 75, 0, 0, 197, 0 },
        { "Mining", 2, 70, 150, 0, 0, 186, 0 },
        { "Cooking", 3, 1, 75, 0, 0, 185, 0 },
    }
    local game = {
        list = list,
        env = {
            GetProfessions = function()
                return 1, 2, nil, 3
            end,
            GetProfessionInfo = function(i)
                return unpack(list[i])
            end,
        },
    }
    for name, value in pairs(more or {}) do
        game.env[name] = value
    end
    return game
end

local function glowey(calls)
    local api = {
        major = 1,
        Recipes = function()
            return {
                [10] = { 197, { 1, 40, 55, 70 }, { 900, 2 }, { 901, 1 } }, -- green at 60
                [11] = { 197, { 50, 70, 80, 90 }, { 900, 2, 902, 1 }, { 903, 1 } }, -- orange
                [12] = { 197, { 1, 10, 20, 30 }, { 900, 1 }, { 904, 1 } }, -- gray
                [13] = { 197, { 45, 55, 75, 95 }, { 900, 5 }, false }, -- yellow
                [14] = { 197, { 55, 70, 80, 90 }, { 900, 5 }, false }, -- not known
                [15] = { 197, { 65, 70, 80, 90 }, { 900, 5 }, false }, -- not known, too hard
                [20] = { 171, { 1, 100, 110, 120 }, {}, false },
            }
        end,
        Known = function()
            return { [10] = true, [11] = true, [12] = true, [13] = true, [20] = true }
        end,
        LearnAt = function(spell)
            return spell == 14 and 55 or 65
        end,
        TrainerCost = function()
            return 100
        end,
    }
    for name, value in pairs(calls or {}) do
        api[name] = value
    end
    return { API = api }
end

local GATHER = {
    format = 1,
    tables = {
        GatherNodes = {
            [1] = { 1, "a", 186, "Copper Vein" },
            [2] = { 1, "a", 186, "Copper Vein" },
            [3] = { 65, "b", 186, "Tin Vein" },
            [4] = { 125, "c", 186, "Iron Deposit" },
            [5] = { 75, "d", 186, "Silver Vein" },
            [6] = { 15, "e", 182, "Earthroot" },
        },
        GatherLoot = { a = { 2770, 100, 1 }, b = { 2771, 100, 1 }, c = { 2772, 100, 1 }, d = { 2775, 100, 1 } },
        GatherZones = { [1411] = { nodes = { [2] = {} }, mobs = { [30] = {}, [31] = {} }, fish = { 25, "x" } } },
        GatherMobs = { [30] = { 5, 6, 185, "c", 393, "s" }, [31] = { 8, 9, 393, "s" } },
    },
}

describe("the Professions item", function()
    it("shows the main professions, and others only when picked", function()
        local it = boot(on("professions"), professions())
        local cells = read(it, "professions")
        assert.equals(2, #cells)
        assert.equals("60", cells[1].text)
        assert.equals("tailoring", cells[1].icon)
        assert.same({ value = 70, max = 150 }, cells[2].bar)
        it.IB.ItemSet("professions", "line185", true)
        it.IB.ItemSet("professions", "line197", false)
        cells = read(it, "professions")
        assert.equals("Mining", cells[1].label)
        assert.equals("Cooking", cells[2].label)
    end)

    it("has a switch for one that is learned later, hidden until then", function()
        local game = professions()
        local it = boot(on("professions"), game)
        local item, rows = it.IB.Item("professions"), {}
        for _, row in ipairs(item.options(item.get, item.set)) do
            rows[row.key] = row
        end
        assert.is_false(rows.line197.hidden(item.get))
        assert.is_true(rows.line197.default)
        assert.equals("Fishing", rows.line356.label)
        assert.is_true(rows.line356.hidden(item.get))
        assert.is_false(rows.line356.default)
        game.list[3] = { "Fishing", 4, 1, 75, 0, 0, 356, 0 }
        assert.is_false(rows.line356.hidden(item.get))
    end)

    it("follows a point as it comes in, and warns at the limit", function()
        local game = professions()
        local it = boot(on("professions"), game)
        game.list[1][3] = 75
        it.session:fire("SKILL_LINES_CHANGED")
        it.session:flush()
        local cell = read(it, "professions")[1]
        assert.equals("75", cell.text)
        assert.equals("WARN", cell.color)
        has(hover(it, "professions"), "until a trainer raises it")
    end)

    it("names Glowey's Recipes when it is not there, and can be told not to", function()
        local it = boot(on("professions"), professions())
        local text = hover(it, "professions")
        has(text, "Glowey's Recipes shows more here")
        has(text, "Open its window once")
        hasNot(text, "From Glowey")
        it.IB.Set("hints", false)
        it.session:flush()
        hasNot(hover(it, "professions"), "Glowey")
    end)

    it("remembers what the game's window showed", function()
        local recipes = {
            [1] = { name = "Bolt", learned = true, relativeDifficulty = 2, numSkillUps = 1 },
            [2] = { name = "Robe", learned = true, relativeDifficulty = 0, numSkillUps = 3 },
            [3] = { name = "Belt", learned = true, relativeDifficulty = 3, numSkillUps = 1 },
            [4] = { name = "Hat", learned = false, relativeDifficulty = 0, numSkillUps = 1 },
        }
        local open, linked = true, true
        local game = professions({
            C_TradeSkillUI = {
                GetBaseProfessionInfo = function()
                    return { professionID = 197, skillLevel = 60 }
                end,
                GetFilteredRecipeIDs = function()
                    return { 1, 2, 3, 4 }
                end,
                GetRecipeInfo = function(id)
                    return open and recipes[id] or nil
                end,
                GetRecipeSchematic = function(id)
                    return {
                        reagentSlotSchematics = {
                            { required = true, quantityRequired = id, reagents = { { itemID = 900 } } },
                            { required = false, quantityRequired = 9, reagents = { { itemID = 1 } } },
                        },
                    }
                end,
                IsTradeSkillLinked = function()
                    return linked
                end,
            },
        })
        game.bags = { [900] = 5 }
        local it = boot(on("professions"), game)
        it.session:fire("TRADE_SKILL_LIST_UPDATE")
        assert.equals(nil, it.IB.Recipes.For(197, 60).recipes) -- another player's window
        linked = false
        it.session:fire("TRADE_SKILL_LIST_UPDATE")
        open = false
        local told = it.IB.Recipes.For(197, 60)
        assert.equals(2, #told.recipes)
        assert.equals("Robe", told.recipes[1].name)
        assert.equals(2, told.recipes[1].count)
        assert.is_false(told.old)
        assert.is_true(it.IB.Recipes.For(197, 61).old)
        local text = hover(it, "professions")
        has(text, "Robe (3 points) | 2 from your bags")
        hasNot(text, "Belt")
        hasNot(text, "Hat")
        assert.equals(0, #it.seen)
    end)

    it("sorts Glowey's recipes orange, yellow, green, and leaves gray and other ones out", function()
        local game = professions({ DaylightRecipes = glowey() })
        game.bags = { [900] = 4, [902] = 1 }
        local it = boot(on("professions"), game)
        local told = it.IB.Recipes.For(197, 60)
        local names = {}
        for i, one in ipairs(told.recipes) do
            names[i] = one.name .. " " .. one.step .. " " .. one.count
        end
        assert.same({ "Spell 11 1 1", "Spell 13 2 0", "Spell 10 3 2" }, names)
        assert.equals(1, told.untaught)
        local text = hover(it, "professions")
        has(text, "Spell 11 | 1 from your bags")
        has(text, "Spell 13 | gray at 95")
        has(text, "Trainers have a recipe")
        has(text, "From Glowey's Recipes.")
        hasNot(text, "shows more here")
    end)

    it("takes another major version of Glowey's Recipes for none", function()
        local it = boot(on("professions"), professions({ DaylightRecipes = glowey({ major = 2 }) }))
        has(hover(it, "professions"), "Glowey's Recipes shows more here")
        assert.equals(0, #it.seen)
    end)

    it("reports an error of the helper and still shows the skill", function()
        local it = boot(
            on("professions"),
            professions({
                DaylightRecipes = glowey({
                    Known = function()
                        error("theirs")
                    end,
                }),
            })
        )
        has(hover(it, "professions"), "Tailoring")
        assert.equals(1, #it.seen)
    end)

    it("loads the gathering data on the first hover, out of a fight, once", function()
        local loads, fight = {}, false
        local it = boot(on("professions"), professions({ DaylightRecipes = glowey() }))
        it.env.InCombatLockdown = function()
            return fight
        end
        it.env.C_AddOns.LoadAddOn = function(name)
            loads[#loads + 1] = name
            it.env.DaylightRecipesGatherData = GATHER
            return true
        end
        assert.equals(0, #loads)
        fight = true
        has(hover(it, "professions"), "after the fight")
        has(hover(it, "professions"), "Click: open a profession (after combat)")
        has(hover(it, "professions"), "Right-click: open the overview (after combat)")
        assert.equals(0, #loads)
        fight = false
        local text = hover(it, "professions")
        hover(it, "professions")
        assert.same({ "DaylightRecipes_GatherData" }, loads)
        has(text, "Item 2771 | green at 115, gray at 165")
        has(text, "Item 2770 (in this zone) | gray at 101")
        has(text, "Next: Item 2775 | at 75")
        hasNot(text, "Item 2772")
    end)

    it("knows when a herb or ore turns", function()
        local game = professions({ DaylightRecipes = glowey(), DaylightRecipesGatherData = GATHER })
        local it = boot(on("professions"), game)
        local function step(rank)
            for _, one in ipairs(it.IB.Recipes.For(186, rank).gather) do
                if one.need == 65 then
                    return one.step
                end
            end
        end
        assert.equals(1, step(89))
        assert.equals(2, step(90))
        assert.equals(3, step(115))
        assert.equals(nil, step(165))
        assert.equals(nil, step(64))
        local skins = it.IB.Recipes.For(393, 150)
        assert.same({}, skins.zone) -- creatures of level 5 to 9 give nothing any more
        assert.same({ 5, 9 }, it.IB.Recipes.For(393, 60).zone)
        assert.same({ step = 1, low = 26, high = 30 }, skins.levels[1])
        assert.same({ step = 2, low = 21, high = 25 }, skins.levels[2])
        assert.equals(25, it.IB.Recipes.For(356, 1).water)
        game.list[1] = { "Skinning", 1, 150, 225, 0, 0, 393, 0 }
        has(hover(it, "professions"), "Creatures of level 26 to 30")
        has(hover(it, "professions"), "In this zone | none for your skill")
    end)

    it("reads no data of a format it does not know", function()
        local it = boot(
            on("professions"),
            professions({
                DaylightRecipes = glowey(),
                DaylightRecipesGatherData = { format = 2, tables = GATHER.tables },
            })
        )
        it.env.C_AddOns.LoadAddOn = function() end
        assert.equals(nil, it.IB.Recipes.For(186, 70).gather)
    end)

    it("shows a hidden skill alone", function()
        local game = professions()
        game.list[1][3] = Harness.secret(60)
        local it = boot(on("professions"), game)
        local cell = read(it, "professions")[1]
        assert.equals(game.list[1][3], cell.secret)
        hover(it, "professions")
        assert.equals(0, #it.seen)
    end)

    it("opens the one that is picked, and nothing in a fight", function()
        local opened = {}
        local it = boot(
            on("professions"),
            professions({
                OpenProfessionUIToSkillLine = function(line)
                    opened[#opened + 1] = line
                end,
            })
        )
        local frame = Info.frame(it, "professions")
        it.session:script(frame, "OnClick", "LeftButton")
        assert.same({ 197, 186, 185 }, it.fake.menu.keys)
        it.fake.menu.pick(186)
        assert.same({ 186 }, opened)
        it.env.InCombatLockdown = function()
            return true
        end
        it.fake.menu.pick(197)
        it.fake.menu = nil
        it.session:script(frame, "OnClick", "LeftButton")
        assert.equals(nil, it.fake.menu)
        assert.same({ 186 }, opened)
    end)
end)

-- ---------------------------------------------------------------------------------------------

local function skills(class, form)
    local game = { weapons = { [501] = 10, [502] = 15 }, worn = { [16] = 501, [17] = 777 } }
    game.lines = {
        [136] = { name = "Staves", rank = 40, maxRank = 60, modifier = 0 },
        [173] = { name = "Daggers", rank = 60, maxRank = 60, modifier = 0 },
        [162] = { name = "Unarmed", rank = 5, maxRank = 60, modifier = 0 },
        [43] = { name = "Swords", rank = 0, maxRank = 0, modifier = 0 },
        [95] = { name = "Defense", rank = 58, maxRank = 60, modifier = 0 },
        [3014] = { name = "Feral Combat", rank = 60, maxRank = 60, modifier = 0 },
    }
    game.env = {
        C_SkillInfo = {
            GetSkillLineInfoByID = function(id)
                return game.lines[id]
            end,
        },
        GetInventoryItemID = function(_, slot)
            return game.worn[slot]
        end,
        UnitDefenseSkill = function()
            return 58, 7
        end,
        UnitClass = function()
            return class or "Mage", class or "MAGE"
        end,
        GetShapeshiftForm = function()
            return form or 0
        end,
    }
    return game
end

describe("the Skills item", function()
    it("shows the skill of what is held, and follows it", function()
        local game = skills()
        local it = boot(on("skills"), game)
        local cells = read(it, "skills")
        assert.equals(1, #cells) -- a shield or a lantern in the off hand has none
        assert.equals("Staves", cells[1].label)
        assert.same({ value = 40, max = 60 }, cells[1].bar)
        game.worn[16] = nil
        assert.equals("Unarmed", read(it, "skills")[1].label)
        game.worn[16] = 502
        assert.equals("Daggers", read(it, "skills")[1].label)
    end)

    it("adds the picked ones once, without those the character lacks", function()
        local it = boot(on("skills"), skills(), {
            skills = { skill136 = true, skill95 = true, skill43 = true },
        })
        local cells = read(it, "skills")
        assert.equals(2, #cells)
        assert.equals("Defense", cells[2].label)
    end)

    it("has a switch for one that is learned later, hidden until then", function()
        local game = skills()
        local it = boot(on("skills"), game)
        local item, rows = it.IB.Item("skills"), {}
        for _, row in ipairs(item.options(item.get, item.set)) do
            rows[row.key] = row
        end
        assert.is_false(rows.skill136.hidden(item.get))
        assert.equals("Swords", rows.skill43.label)
        assert.is_true(rows.skill43.hidden(item.get))
        assert.is_true(rows.skill229.hidden(item.get))
        game.lines[43] = { name = "Swords", rank = 1, maxRank = 60, modifier = 0 }
        assert.is_false(rows.skill43.hidden(item.get))
    end)

    it("takes the form of a druid for the weapon", function()
        local it = boot(on("skills"), skills("DRUID", 3))
        assert.equals("Feral Combat", read(it, "skills")[1].label)
    end)

    it("tells the others and Defense in the tooltip", function()
        local it = boot(on("skills"), skills())
        it.session:setCombat(true)
        has(hover(it, "skills"), "Click: open your skills (after combat)")
        it.session:setCombat(false)
        local text = hover(it, "skills")
        assert.is_true(text:find("Staves", 1, true) < text:find("Daggers", 1, true))
        has(text, "Defense | 58 / 60 (+7)")
        has(text, "Below the limit")
        hasNot(text, "Swords")
        assert.equals(0, #it.seen)
    end)
end)

-- ---------------------------------------------------------------------------------------------

local function character()
    local game = { xp = 400, max = 1000, rested = 0, stamina = { 50, 62, 12, 0 }, quests = {}, level = 10 }
    game.gear = { ring = { ITEM_MOD_STAMINA_SHORT = 5 }, cloak = { ITEM_MOD_STAMINA_SHORT = 7 } }
    game.env = {
        UnitStat = function(_, index)
            if index == 3 then
                return unpack(game.stamina)
            end
            return 20, 20, 0, 0
        end,
        UnitArmor = function()
            return 100, 340, 340, 0
        end,
        UnitAttackPower = function()
            return 50, 30, -5
        end,
        UnitHealthMax = function()
            return 1234
        end,
        UnitXP = function()
            return game.xp
        end,
        UnitXPMax = function()
            return game.max
        end,
        GetXPExhaustion = function()
            return game.rested > 0 and game.rested or nil
        end,
        UnitLevel = function()
            return game.level
        end,
        UnitClass = function()
            return "Mage", "MAGE"
        end,
        C_Traits = { GetGroupCurrencyInfo = function() end },
        C_SpecializationInfo = {
            GetActiveSpecGroup = function()
                return 1
            end,
            GetCombatConfigIDForSpecGroup = function() end, -- no talents yet
        },
        GameRulesUtil = {
            IsPlayerAtEffectiveMaxLevel = function()
                return game.level == 60
            end,
        },
        GetInventoryItemLink = function(_, slot)
            return ({ [11] = "ring", [15] = "cloak" })[slot]
        end,
        GetCritChance = function()
            return game.crit
        end,
        C_QuestLog = {
            GetNumQuestLogEntries = function()
                return #game.quests, #game.quests
            end,
            GetInfo = function(i)
                return game.quests[i]
            end,
            ReadyForTurnIn = function(id)
                return id < 100
            end,
        },
        GetQuestLogRewardXP = function(id)
            return id * 10
        end,
        GetTime = function()
            return game.time or 0
        end,
    }
    return game
end

describe("the character in the tooltip of the Spec item", function()
    it("lists the level, every stat and the XP, and none of them on the bar", function()
        local game = character()
        game.crit, game.rested = 12.34, 300
        local it = boot(on("spec"), game)
        assert.equals(1, #read(it, "spec"))
        assert.equals("Mage", read(it, "spec")[1].text)
        local text = hover(it, "spec")
        has(text, "Character Stats")
        has(text, "Level | 10")
        has(text, "Stamina | 62 (+12)")
        for _, name in ipairs({ "Strength", "Agility", "Intellect", "Spirit" }) do
            has(text, name .. " | 20")
        end
        has(text, "Armor | 340 (+240)")
        has(text, "Health | 1,234")
        has(text, "Attack power | 75 (+25)")
        has(text, "Critical hit | 12.3%")
        has(text, "Rested | 300")
        has(text, "To the next level | 600")
        assert.is_true(text:find("Talents", 1, true) < text:find("Character Stats", 1, true))
        assert.is_true(text:find("Stamina", 1, true) < text:find("Experience", 1, true))
        assert.same({}, it.seen)
    end)

    it("leaves the XP out at the highest level", function()
        local game = character()
        game.level = 60
        local text = hover(boot(on("spec"), game), "spec")
        hasNot(text, "Experience")
        has(text, "Level | 60")
    end)

    it("shows the last value when the game hides a stat, also one nobody looked at before", function()
        local game = character()
        local it = boot(on("spec"), game)
        game.stamina = { Harness.secret(50), Harness.secret(62), Harness.secret(12), Harness.secret(0) }
        local text = hover(it, "spec")
        has(text, "Stamina | 62\n")
        has(text, "The game hides it now")
        assert.equals(0, #it.seen)
    end)

    it("shows a hidden stat alone when it never could read it, and no buttons it cannot place", function()
        local game = character()
        game.stamina = { Harness.secret(50), Harness.secret(62), Harness.secret(12), Harness.secret(0) }
        game.crit = Harness.secret(5.123)
        local it = boot(on("spec"), game)
        it.session:script(Info.frame(it, "spec"), "OnEnter") -- its text cannot be read here either
        local found
        for _, line in ipairs(it.env.GameTooltip._lines) do
            found = found or rawequal(line.right, game.stamina[2])
            assert.is_false(rawequal(line.right, game.crit)) -- a share it cannot format
        end
        assert.is_true(found)
        assert.equals(0, #it.seen)
    end)

    it("tells what each stat does, its gear and its change while Shift is down", function()
        local game = character()
        local it = boot(on("spec"), game)
        game.stamina = { 53, 65, 15, 0 }
        has(hover(it, "spec"), "Hold Shift")
        it.world.shift = true
        it.session:fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)
        it.session:flush()
        local text = it.env.GameTooltip:text()
        has(text, "Stamina | 65 (+15)")
        has(text, "More health.")
        has(text, "38 of your own, +15 from gear and effects.")
        has(text, "Item cloak +7, Item ring +5")
        has(text, "+3 this session")
        hasNot(text, "Experience")
        hasNot(text, "Talents")
        it.world.shift = false
        it.session:fire("MODIFIER_STATE_CHANGED", "LSHIFT", 0)
        it.session:flush()
        has(it.env.GameTooltip:text(), "Experience")
    end)

    it("counts XP over a new level, and works out the time left", function()
        local game = character()
        local it = boot(on("spec"), game)
        game.xp, game.time = 900, 600
        it.session:fire("PLAYER_XP_UPDATE", "player")
        game.xp, game.max, game.time = 100, 1700, 1800
        it.session:fire("PLAYER_XP_UPDATE", "player")
        local text = hover(it, "spec")
        has(text, "Earned this session | 700")
        has(text, "In an hour | 1,400")
        has(text, "Next level in about | 1 h 9 min")
    end)

    it("counts a new level that begins with more XP than the old one had", function()
        local game = character()
        game.xp, game.max = 10, 400
        local it = boot(on("spec"), game)
        game.xp, game.max, game.level = 50, 900, 11
        it.session:fire("PLAYER_XP_UPDATE", "player")
        has(hover(it, "spec"), "Earned this session | 440")
    end)

    it("counts the same when the level itself is told late", function()
        local game = character()
        game.xp, game.max = 10, 400
        local it = boot(on("spec"), game)
        game.xp, game.max = 50, 900
        it.session:fire("PLAYER_XP_UPDATE", "player")
        game.xp, game.level = 60, 11
        it.session:fire("PLAYER_XP_UPDATE", "player")
        has(hover(it, "spec"), "Earned this session | 450")
    end)

    it("counts a new level once, in whatever order the game tells it", function()
        local game = character()
        game.xp, game.max = 300, 400
        local it = boot(on("spec"), game)
        it.session:fire("PLAYER_LEVEL_UP", 11) -- nothing has changed yet
        game.xp = 50
        it.session:fire("PLAYER_XP_UPDATE", "player")
        game.max = 900
        it.session:fire("PLAYER_XP_UPDATE", "player")
        game.level = 11
        it.session:fire("PLAYER_LEVEL_UP", 11)
        game.xp = 60
        it.session:fire("PLAYER_XP_UPDATE", "player")
        has(hover(it, "spec"), "Earned this session | 160")
    end)

    -- Two hours of play: 100 XP and 3 Stamina more, then a reload or logout. Answers the next start's game.
    local function later(seconds)
        local game = character()
        local it = boot(on("spec"), game)
        it.session:fire("PLAYER_ENTERING_WORLD", true, false)
        it.session:flush()
        game.xp, game.time, game.stamina = 500, 3600, { 53, 65, 15, 0 }
        it.session:fire("PLAYER_XP_UPDATE", "player")
        game.time = 7200
        local again = character()
        again.saved = it.session:logout().LustreLedgerDB
        again.clock, again.xp, again.stamina = 107200 + seconds, game.xp, game.stamina
        return again
    end

    it("goes on with the session after a reload", function()
        local game = later(20)
        local it = boot(on("spec"), game)
        it.session:fire("PLAYER_ENTERING_WORLD", false, true)
        it.session:flush()
        local text = hover(it, "spec")
        has(text, "Earned this session | 100")
        has(text, "In an hour | 50")
        it.world.shift = true
        has(hover(it, "spec"), "+3 this session")
        it.world.shift = false
        -- And once more.
        game.saved = it.session:logout().LustreLedgerDB
        it = boot(on("spec"), game)
        has(hover(it, "spec"), "Earned this session | 100")
        assert.same({}, it.seen)
    end)

    it("starts a new session at a login, and after a longer gap", function()
        local it = boot(on("spec"), later(20))
        it.session:fire("PLAYER_ENTERING_WORLD", true, false)
        it.session:flush()
        local text = hover(it, "spec")
        hasNot(text, "this session")
        it = boot(on("spec"), later(400))
        it.session:fire("PLAYER_ENTERING_WORLD", false, true)
        it.session:flush()
        hasNot(hover(it, "spec"), "this session")
    end)

    it("starts a new session from damaged data", function()
        for _, bad in ipairs({
            "x",
            { characters = 5 },
            { characters = { ["Player-1-A"] = 5 } },
            { characters = { ["Player-1-A"] = { name = "Tester", progress = "x" } } },
            { characters = { ["Player-1-A"] = { name = "Tester", progress = { last = 100000, earned = "x" } } } },
            {
                characters = {
                    ["Player-1-A"] = {
                        name = "Tester",
                        progress = { last = 100000, earned = 0, played = 0, xp = 5, first = { stamina = "x" } },
                    },
                },
            },
        }) do
            local game = character()
            game.saved = bad
            local it = boot(on("spec"), game)
            hasNot(hover(it, "spec"), "this session")
            assert.equals(type(bad) == "string" and 1 or 0, #it.seen) -- the ledger tells of the broken table
        end
    end)

    it("counts nothing while it is on no bar", function()
        local game = character()
        local it = boot(on("spec"), game)
        it.IB.Remove("spec")
        it.session:flush()
        game.xp, game.time = 900, 600
        it.session:fire("PLAYER_XP_UPDATE", "player")
        it.IB.Add("spec", "b1", "s1")
        it.session:flush()
        hasNot(hover(it, "spec"), "Earned")
    end)

    it("adds up finished quests", function()
        local game = character()
        game.quests = {
            { isHeader = true, questID = 0 },
            { questID = 20 },
            { questID = 40 },
            { questID = 500 },
        }
        local it = boot(on("spec"), game)
        local text = hover(it, "spec")
        has(text, "2 finished quests | 600")
        has(text, "enough for the next level")
    end)
end)

-- ---------------------------------------------------------------------------------------------

local function mover()
    local game = { speed = 0, run = 7, swim = 4.7 }
    game.env = {
        GetUnitSpeed = function()
            return game.speed, game.run, 0, game.swim
        end,
        IsMounted = function()
            return game.mounted == true
        end,
        IsSwimming = function()
            return false
        end,
        UnitOnTaxi = function()
            return false
        end,
    }
    return game
end

local function tickers(it)
    local n = 0
    for _, ticker in ipairs(it.world.tickers or {}) do
        n = n + (ticker.cancelled and 0 or 1)
    end
    return n
end

describe("the Speed item", function()
    it("reads with a timer only while you move", function()
        local game = mover()
        local it = boot(on("speed"), game)
        assert.equals("0%", read(it, "speed")[1].text)
        local before = tickers(it)
        game.speed = 7
        it.session:fire("PLAYER_STARTED_MOVING")
        it.session:flush()
        assert.equals("100%", read(it, "speed")[1].text)
        assert.equals(before + 1, tickers(it))
        game.speed = 0
        it.session:fire("PLAYER_STOPPED_MOVING")
        it.session:flush()
        assert.equals(before, tickers(it))
    end)

    it("can show how fast you could go, without a timer", function()
        local game = mover()
        game.run = 11.2
        local it = boot(on("speed"), game, { speed = { possible = true } })
        local before = tickers(it)
        it.session:fire("PLAYER_STARTED_MOVING")
        it.session:flush()
        assert.equals("160%", read(it, "speed")[1].text)
        assert.equals(before, tickers(it))
    end)

    it("shows a hidden speed as a bar", function()
        local game = mover()
        game.speed, game.run, game.swim = Harness.secret(7), Harness.secret(7), Harness.secret(4)
        local it = boot(on("speed"), game)
        assert.equals(game.speed, read(it, "speed")[1].bar.value)
        has(hover(it, "speed"), "hides the number")
        assert.equals(0, #it.seen)
    end)

    it("remembers how fast you ride", function()
        local game = mover()
        game.run, game.mounted = 11.2, true
        local it = boot(on("speed"), game)
        read(it, "speed")
        game.run, game.mounted = 7, false
        local text = hover(it, "speed")
        has(text, "Running | 100%")
        has(text, "Mounted | 160%")
    end)
end)

describe("the settings of the character's items", function()
    it("are rows DaylightUI takes, each with the default the item starts from", function()
        local game = professions()
        for _, other in ipairs({ skills(), character(), mover() }) do
            for name, value in pairs(other.env) do
                game.env[name] = value
            end
            game.worn, game.weapons = game.worn or other.worn, game.weapons or other.weapons
        end
        local it = boot(on("professions"), game)
        for _, id in ipairs({ "professions", "skills", "spec", "speed" }) do
            local rows = it.IB.Item(id).options(it.IB.Item(id).get, it.IB.Item(id).set)
            assert.is_true(#rows > 0)
            it.ns.CheckRows(id, rows)
            for _, row in ipairs(rows) do
                local now = row.default ~= nil and it.IB.ItemGet(id, row.key) or nil
                assert.is_true(now == nil or now == row.default, id .. "." .. tostring(row.key))
            end
        end
        assert.same({}, it.seen)
    end)
end)
