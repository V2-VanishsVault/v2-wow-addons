-- Macros that keep up, against a small fake of the game's macros, bags and items.
local Boot = dofile("tests/Sundry/boot.lua")

local SAYS = Boot.SAYS

local ACCOUNT = 120
local NAMES =
    { [433] = "Food", [430] = "Drink", [439] = "Healing Potion", [437] = "Restore Mana", [19705] = "Well Fed" }

-- number -> name, group, spell, level needed, item level, a line of its text
local ITEMS = {
    [117] = { "Tough Jerky", 5, "Food", 1, 5 },
    [3770] = { "Mutton Chop", 5, "Food", 15, 25 },
    [8932] = { "Alterac Swiss", 5, "Food", 45, 55 },
    [5349] = { "Conjured Muffin", 5, "Food", 1, 5, "Conjured Item" },
    [3220] = { "Blood Sausage", 5, "Food", 5, 15, "You will become well fed." },
    [159] = { "Spring Water", 5, "Drink", 1, 5 },
    [118] = { "Minor Healing Potion", 1, "Healing Potion", 1, 5 },
    [858] = { "Lesser Healing Potion", 1, "Healing Potion", 3, 13 },
    [929] = { "Healing Potion", 1, "Healing Potion", 12, 22 },
    [1710] = { "Greater Healing Potion", 1, "Healing Potion", 21, 31 },
    [2455] = { "Minor Mana Potion", 1, "Restore Mana", 5, 15 },
    [5631] = { "Rage Potion", 1, "Rage", 4, 14 },
    [1251] = { "Linen Bandage", 7, "First Aid", 0, 5 },
    [3530] = { "Wool Bandage", 7, "First Aid", 0, 15 },
}

-- world: bags = { { id, count }, ... }, macros = { { name, body }, ... } of this character, log = what was written.
local function start(opts)
    opts = opts or {}
    local world = {
        bags = opts.bags or {},
        macros = opts.macros or {},
        level = opts.level or 20,
        log = {},
        unloaded = opts.unloaded or {},
        cannot = {},
        scans = 0,
        loads = {},
    }
    local install = opts.install
    opts.saved = opts.saved or { macros = true }
    opts.install = function(game)
        local env = game.session.env
        env.ITEM_CONJURED = "Conjured Item"
        env.strtrim = env.strtrim
            or function(text)
                return (string.gsub(text, "^%s*(.-)%s*$", "%1"))
            end
        env.UnitLevel = function()
            return world.level
        end
        env.GetNumMacros = function()
            return 3, #world.macros
        end
        env.GetMacroInfo = function(place)
            local macro = world.macros[place - ACCOUNT]
            if macro then
                return macro[1], 134400, macro[2]
            end
        end
        env.EditMacro = function(place, name, icon, body)
            assert(not game.session.world.combat, "EditMacro in a fight")
            assert(name == nil and icon == nil)
            world.log[#world.log + 1] = world.macros[place - ACCOUNT][1]
            if not world.deaf then
                world.macros[place - ACCOUNT][2] = body
            end
            game.session:fire("UPDATE_MACROS")
            return place
        end
        env.CreateMacro = function(name, icon, body, mine)
            assert(not game.session.world.combat, "CreateMacro in a fight")
            assert(icon == 134400 and mine == true)
            table.insert(world.macros, 1, { name, body }) -- the others move
            return ACCOUNT + 1
        end
        env.PickupMacro = function(place)
            world.picked = world.macros[place - ACCOUNT][1]
        end
        env.C_PlayerInfo = {
            CanUseItem = function(id)
                return not world.cannot[id]
            end,
        }
        env.C_Spell = {
            GetSpellName = function(id)
                return NAMES[id]
            end,
            IsSpellDataCached = function()
                return not world.noText
            end,
            RequestLoadSpellData = function(id)
                world.loads[#world.loads + 1] = "spell " .. id
            end,
        }
        env.C_Container = {
            GetContainerNumSlots = function(bag)
                world.scans = world.scans + (bag == 0 and 1 or 0)
                return bag == 0 and 16 or 0
            end,
            GetContainerItemID = function(_, slot)
                return world.bags[slot] and world.bags[slot][1]
            end,
        }
        env.C_Item = {
            GetItemInfoInstant = function(id)
                local item = ITEMS[id]
                if item then
                    return id, "", "", "", 0, 0, item[2]
                end
                return id, "", "", "", 0, 2, 7 -- a weapon
            end,
            GetItemInfo = function(id)
                local item = ITEMS[id]
                if not world.unloaded[id] then
                    return item[1], "", 1, item[5], item[4]
                end
            end,
            GetItemSpell = function(id)
                return ITEMS[id] and ITEMS[id][3], 1
            end,
            GetItemCount = function(id)
                local count = 0
                for _, stack in pairs(world.bags) do
                    count = count + (stack[1] == id and stack[2] or 0)
                end
                return count
            end,
            RequestLoadItemDataByID = function(id)
                world.loads[#world.loads + 1] = id
            end,
        }
        env.C_TooltipInfo = {
            GetItemByID = function(id)
                if world.noText then
                    return { lines = { { leftText = ITEMS[id][1] } } }
                end
                return { lines = { { leftText = ITEMS[id][1] }, { leftText = ITEMS[id][6] } } }
            end,
        }
        if install then
            install(game, world)
        end
    end
    local game = Boot.start(Harness, opts)
    return game, world
end

local function bag(game, world, bags)
    world.bags = bags
    game.session:fire("BAG_UPDATE_DELAYED")
    game.session:flush()
end

local function button(game, label)
    for _, item in ipairs(game.card("Macros that keep up").items) do
        if item.type == "button" and item.label == label then
            return item
        end
    end
end

local function bodyOf(world, name)
    for _, macro in ipairs(world.macros) do
        if macro[1] == name then
            return macro[2]
        end
    end
end

local FOOD = "#showtooltip item:117\n/use item:117"

describe("making a macro", function()
    it("happens only by a click, for the best you can use", function()
        local game, world = start({ bags = { { 117, 5 }, { 3770, 12 }, { 8932, 3 } } })
        assert.equals(0, #world.macros)
        assert.equals(0, world.scans) -- without a macro the bags are not even read
        local make, pick = button(game, "Make the food macro"), button(game, "Pick up the food macro")
        assert.is_true(game.shows(make))
        assert.is_false(game.shows(pick))
        make.func()
        assert.are.same({ { "Sundry Food", "#showtooltip item:3770\n/use item:3770" } }, world.macros)
        assert.is_false(game.shows(make))
        assert.is_true(game.shows(pick))
        assert.is_not_nil(string.find(game.words("Macros that keep up"), "Food: Mutton Chop (12)", 1, true))
        pick.func()
        assert.equals("Sundry Food", world.picked)
        make.func() -- a second click makes no second one
        assert.equals(1, #world.macros)
    end)

    it("puts a bandage on yourself and lists three potions, best first", function()
        local game, world =
            start({ level = 60, bags = { { 118, 1 }, { 1710, 1 }, { 858, 1 }, { 929, 1 }, { 1251, 2 }, { 5631, 9 } } })
        button(game, "Make the healing potion macro").func()
        button(game, "Make the bandage macro").func()
        assert.equals(
            "#showtooltip item:1710\n/use item:1710\n/use item:929\n/use item:858",
            bodyOf(world, "Sundry Heal")
        )
        assert.equals("#showtooltip item:1251\n/use [@player] item:1251", bodyOf(world, "Sundry Bandage"))
    end)

    it("says why it cannot", function()
        local cases = {
            {
                "nothing",
                "There is no food in your bags that you can use. Carry some, then make the macro.",
                { bags = { { 159, 1 } } },
            },
            {
                "full",
                "This character has no room for another macro. Delete one first.",
                { bags = { { 117, 1 } }, full = true },
            },
            { "fight", "Not in a fight. Try again after it.", { bags = { { 117, 1 } } } },
            { "window", "Close the macro window first.", { bags = { { 117, 1 } } } },
        }
        for _, case in ipairs(cases) do
            if case[3].full then
                case[3].macros = {}
                for i = 1, 30 do
                    case[3].macros[i] = { "Mine " .. i, "/dance" }
                end
            end
            local game, world = start(case[3])
            local before = #world.macros
            if case[1] == "fight" then
                game.session:setCombat(true)
            elseif case[1] == "window" then
                game.session.env.MacroFrame = {
                    IsShown = function()
                        return true
                    end,
                }
            end
            button(game, "Make the food macro").func()
            assert.equals(before, #world.macros, case[1])
            assert.are.same({ SAYS .. "" .. case[2] }, game.session:chat(), case[1])
        end
    end)
end)

describe("keeping up", function()
    it("changes the macro when the bags or your level change, once for many changes", function()
        local game, world = start({ bags = { { 117, 5 } }, macros = { { "A", "/dance" }, { "Sundry Food", FOOD } } })
        assert.are.same({}, world.log) -- it is right already
        world.bags = { { 117, 5 }, { 3770, 1 } }
        game.session:fire("BAG_UPDATE_DELAYED")
        game.session:fire("BAG_UPDATE_DELAYED")
        assert.are.same({ 0.5 }, game.timers())
        game.session:flush()
        assert.are.same({ "Sundry Food" }, world.log)
        assert.equals("#showtooltip item:3770\n/use item:3770", bodyOf(world, "Sundry Food"))
        bag(game, world, { { 117, 5 }, { 8932, 1 } })
        assert.equals(FOOD, bodyOf(world, "Sundry Food"))
        world.level = 45
        game.session:fire("PLAYER_LEVEL_UP", 45)
        game.session:flush()
        assert.equals("#showtooltip item:8932\n/use item:8932", bodyOf(world, "Sundry Food"))
    end)

    it("waits for the end of a fight", function()
        local game, world = start({ bags = { { 117, 5 } }, macros = { { "Sundry Food", FOOD } } })
        game.session:setCombat(true)
        bag(game, world, { { 3770, 5 } })
        assert.are.same({}, world.log)
        game.session:setCombat(false)
        assert.are.same({ "Sundry Food" }, world.log)
    end)

    it("waits until the macro window is closed", function()
        local game, world = start({ bags = { { 117, 5 } }, macros = { { "Sundry Food", FOOD } } })
        local open = true
        game.session.env.MacroFrame = {
            IsShown = function()
                return open
            end,
        }
        bag(game, world, { { 3770, 5 } })
        assert.are.same({}, world.log)
        assert.is_not_nil(string.find(game.words("Macros that keep up"), "macro window is open", 1, true))
        assert.are.same({ 2 }, game.timers())
        open = false
        game.session:flush()
        assert.are.same({ "Sundry Food" }, world.log)
        assert.are.same({}, game.timers())
        assert.is_nil(string.find(game.words("Macros that keep up"), "macro window is open", 1, true))
    end)

    it("leaves the macro as it was when nothing is left, and when it is switched off", function()
        local game, world = start({ bags = { { 117, 5 } }, macros = { { "Sundry Food", FOOD } } })
        bag(game, world, {})
        assert.is_not_nil(string.find(game.words("Macros that keep up"), "Food: Nothing in your bags.", 1, true))
        game.set("macros", false)
        bag(game, world, { { 3770, 5 } })
        assert.are.same({}, world.log)
        assert.equals(FOOD, bodyOf(world, "Sundry Food"))
        assert.equals(0, game.listeners("BAG_UPDATE_DELAYED"))
    end)

    it("does not try the same text again when the game did not take it", function()
        local game, world = start({ bags = { { 117, 5 } }, macros = { { "Sundry Food", FOOD } } })
        world.deaf = true
        bag(game, world, { { 3770, 5 } })
        bag(game, world, { { 3770, 4 } })
        assert.are.same({ "Sundry Food" }, world.log)
        assert.is_not_nil(string.find(game.words("Macros that keep up"), "did not let this macro change", 1, true))
    end)
end)

describe("a macro that is not ours", function()
    it("is never written, whatever the player did to it", function()
        for _, body in ipairs({
            "",
            "/dance",
            FOOD .. "\n/say Yum",
            "/stand\n" .. FOOD,
            "#showtooltip\n/use item:117",
            "#showtooltip item:117\n/use item:159",
            "#showtooltip item:117\n/use [mod] item:117",
            "#showtooltip item:117\n/use item:117\n/use item:3770", -- food has one line only
        }) do
            local game, world = start({ bags = { { 3770, 5 } }, macros = { { "Sundry Food", body } } })
            bag(game, world, { { 3770, 4 } })
            button(game, "Make the food macro").func()
            button(game, "Pick up the food macro").func()
            assert.are.same({}, world.log, body)
            assert.are.same({ { "Sundry Food", body } }, world.macros, body)
            assert.is_nil(world.picked)
            assert.is_not_nil(string.find(game.words("Macros that keep up"), "You changed this macro", 1, true), body)
            assert.is_false(game.shows(button(game, "Make the food macro")))
        end
    end)
end)

describe("the best", function()
    local function food(opts)
        opts.macros = { { "Sundry Food", "#showtooltip item:1\n/use item:1" } }
        local game, world = start(opts)
        return string.match(bodyOf(world, "Sundry Food"), "%d+"), game, world
    end

    it("is conjured first, unless you do not want that", function()
        local bags = { { 3770, 5 }, { 5349, 5 } }
        local best, game, world = food({ bags = bags })
        assert.equals("5349", best)
        game.set("macrosConjured", false)
        game.session:flush()
        assert.equals("#showtooltip item:3770\n/use item:3770", bodyOf(world, "Sundry Food"))
    end)

    it("is never food that gives a buff, drink, or what you may not use", function()
        assert.equals("117", (food({ bags = { { 3220, 5 }, { 159, 5 }, { 99, 1 }, { 117, 5 } } })))
        assert.equals("117", (food({
            bags = { { 117, 5 }, { 3770, 5 } },
            install = function(_, world)
                world.cannot[3770] = true
            end,
        })))
    end)

    it("waits for an item the game has not loaded, and asks for it once", function()
        local best, game, world = food({ bags = { { 117, 5 }, { 3770, 5 } }, unloaded = { [3770] = true } })
        assert.equals("117", best)
        bag(game, world, world.bags)
        assert.are.same({ 3770 }, world.loads)
        world.unloaded = {}
        game.session:fire("ITEM_DATA_LOAD_RESULT", 3770, true)
        game.session:flush()
        assert.equals("#showtooltip item:3770\n/use item:3770", bodyOf(world, "Sundry Food"))
    end)

    it("is not guessed before the game has the text that tells of a buff", function()
        local best, game, world = food({
            bags = { { 3220, 5 }, { 117, 5 } },
            install = function(_, world)
                world.noText = true
            end,
        })
        assert.equals("1", best) -- the macro as it was
        bag(game, world, world.bags)
        assert.are.same({ "spell 1" }, world.loads)
        world.noText = nil
        game.session:fire("SPELL_DATA_LOAD_RESULT", 1, true)
        game.session:flush()
        assert.equals(FOOD, bodyOf(world, "Sundry Food"))
    end)

    it("waits for the sample potion when only that one tells what a healing potion is", function()
        local ready = false
        local game, world = start({
            bags = { { 929, 2 } },
            macros = { { "Sundry Heal", "#showtooltip item:1\n/use item:1" } },
            install = function(game)
                local env = game.session.env
                local GetItemSpell, GetSpellName = env.C_Item.GetItemSpell, env.C_Spell.GetSpellName
                env.C_Spell.GetSpellName = function(id)
                    return id == 439 and "Another Name" or GetSpellName(id)
                end
                env.C_Item.GetItemSpell = function(id)
                    if id ~= 118 or ready then
                        return GetItemSpell(id)
                    end
                end
            end,
        })
        assert.are.same({ 118 }, world.loads)
        ready = true
        game.session:fire("ITEM_DATA_LOAD_RESULT", 118, true)
        game.session:flush()
        assert.equals("#showtooltip item:929\n/use item:929", bodyOf(world, "Sundry Heal"))
    end)

    it("leaves secrets alone", function()
        local best, game = food({
            bags = { { 117, 5 }, { 3770, 5 } },
            install = function(game)
                local GetItemInfo = game.session.env.C_Item.GetItemInfo
                game.session.env.C_Item.GetItemInfo = function(id)
                    if id == 3770 then
                        return Harness.secret("Mutton Chop"), "", 1, 25, 15
                    end
                    return GetItemInfo(id)
                end
            end,
        })
        assert.equals("117", best)
        assert.equals(0, #game.session:errors())
    end)
end)

describe("the card", function()
    it("has a switch only where the game has all five calls", function()
        for _, call in ipairs({ "CreateMacro", "EditMacro", "GetMacroInfo", "GetNumMacros", "PickupMacro" }) do
            local game = start({
                install = function(game)
                    game.session.env[call] = nil
                end,
            })
            assert.is_nil(game.card("Macros that keep up").switch, call)
            assert.equals(0, game.ownFrames(), call)
            assert.equals(0, #game.session:errors(), call)
        end
    end)

    it("does nothing on a click while it is off", function()
        local game, world = start({ saved = {}, bags = { { 117, 5 } } })
        button(game, "Make the food macro").func()
        assert.equals(0, #world.macros)
        assert.equals(0, game.ownFrames())
        assert.is_true(button(game, "Make the food macro").disabled(game.ns.Get))
    end)
end)
