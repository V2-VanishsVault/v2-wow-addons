-- Riding set, against a small fake of worn gear, bags and equipment sets that moves pieces as the game does.
local Boot = dofile("tests/Sundry/boot.lua")

local SAYS = Boot.SAYS

local HANDS, FEET, TRINKET, MAIN, OFF = 10, 8, 13, 16, 17
local RING1, RING2 = 11, 12

local function link(id, level, suffix)
    return string.format("|cffffffff|Hitem:%d:0:0:0:0:0:%d:0:%d:0:0|h[Piece %d]|h|r", id, suffix or 0, level or 20, id)
end

local function number(text)
    return tonumber(string.match(text, "item:(%d+)"))
end

-- world: worn = slot -> link, bags = list of links, sets = id -> { name, items = slot -> number }.
local function start(opts)
    opts = opts or {}
    local world = {
        worn = opts.worn or { [HANDS] = link(1), [FEET] = link(2), [1] = link(3) },
        bags = opts.bags or { link(101), link(102) },
        sets = opts.sets or { [7] = { name = "Ride", items = { [HANDS] = 101, [FEET] = 102 } } },
        mounted = opts.mounted or false,
        used = {},
        asked = {},
        twoHands = {},
    }
    local function put(slot, at)
        world.worn[slot], world.bags[at] = world.bags[at], world.worn[slot]
        if world.bags[at] == nil then
            table.remove(world.bags, at)
        end
        if slot == MAIN and world.twoHands[number(world.worn[MAIN])] and world.worn[OFF] then
            table.insert(world.bags, world.worn[OFF])
            world.worn[OFF] = nil
        end
    end
    local function equip(match, slot)
        for at, piece in ipairs(world.bags) do
            if match(piece) then
                put(slot, at)
                return
            end
        end
    end
    function world.finish()
        local set = world.pending
        world.pending = nil
        for slot, id in pairs(world.sets[set].items) do
            if id > 1 and not (world.worn[slot] and number(world.worn[slot]) == id) then
                equip(function(piece)
                    return number(piece) == id
                end, slot)
            elseif id == 0 and world.worn[slot] then
                table.insert(world.bags, world.worn[slot])
                world.worn[slot] = nil
            end
        end
        world.session:fire("EQUIPMENT_SWAP_FINISHED", true, set)
    end
    local install = opts.install
    opts.saved = opts.saved or { riding = true }
    opts.char = opts.char or { ridingSet = 7 }
    opts.install = function(game)
        local env, session = game.session.env, game.session
        world.session = session
        local function free()
            assert(not session.world.combat, "gear in a fight")
        end
        env.IsMounted = function()
            return world.mounted
        end
        env.UnitOnTaxi = function()
            return world.taxi == true
        end
        env.UnitIsDeadOrGhost = function()
            return world.dead == true
        end
        env.IsInInstance = function()
            return world.inside == true, "none"
        end
        env.CursorHasItem = function()
            return world.cursor == true
        end
        env.UnitCastingInfo = function()
            return world.cast
        end
        env.UnitChannelInfo = function() end
        env.IsInventoryItemLocked = function(slot)
            return world.locked == slot
        end
        env.GetInventoryItemID = function(_, slot)
            return world.worn[slot] and number(world.worn[slot])
        end
        env.GetInventoryItemLink = function(_, slot)
            return not world.blind and world.worn[slot] or nil
        end
        env.C_Container = {
            GetContainerNumSlots = function(bag)
                return bag == 0 and 16 or 0
            end,
            GetContainerItemInfo = function(_, slot)
                local piece = world.bags[slot]
                return piece and { hyperlink = piece, isLocked = world.lockedPiece == number(piece) }
            end,
        }
        env.C_Item = {
            EquipItemByName = function(piece, slot)
                free()
                world.asked[#world.asked + 1] = slot
                if not world.stuck then
                    equip(function(other)
                        return other == piece
                    end, slot)
                end
            end,
        }
        env.C_EquipmentSet = {
            GetEquipmentSetIDs = function()
                local ids = {}
                for id in pairs(world.sets) do
                    ids[#ids + 1] = id
                end
                return ids
            end,
            GetEquipmentSetInfo = function(id)
                local set = world.sets[id]
                if set then
                    local all = true
                    for slot, piece in pairs(set.items) do
                        all = all and (piece < 2 or world.worn[slot] ~= nil and number(world.worn[slot]) == piece)
                    end
                    return set.name, 1, id, all
                end
            end,
            GetItemIDs = function(id)
                return world.sets[id].said or world.sets[id].items
            end,
            GetIgnoredSlots = function(id)
                return world.sets[id].ignored or {}
            end,
            EquipmentSetContainsLockedItems = function()
                return false
            end,
            UseEquipmentSet = function(id)
                free()
                world.used[#world.used + 1] = id
                world.pending = id
                if not world.slow then
                    world.finish()
                end
                return true
            end,
        }
        if install then
            install(game, world)
        end
    end
    local game = Boot.start(Harness, opts)
    function world.mount(on)
        world.mounted = on
        game.session:fire("PLAYER_MOUNT_DISPLAY_CHANGED")
        game.session:flush()
    end
    function world.note()
        return game.session.env.SundryCharDB.ridingNote
    end
    return game, world
end

local function wearing(world)
    local out = {}
    for slot, piece in pairs(world.worn) do
        out[slot] = number(piece)
    end
    return out
end

local OWN, RIDE = { [1] = 3, [HANDS] = 1, [FEET] = 2 }, { [1] = 3, [HANDS] = 101, [FEET] = 102 }

describe("riding", function()
    it("puts the set on, and your own gear back on foot", function()
        local game, world = start()
        world.mount(true)
        assert.are.same(RIDE, wearing(world))
        world.mount(false)
        assert.are.same(OWN, wearing(world))
        assert.is_nil(world.note())
        assert.are.same({}, game.timers())
        assert.equals(0, #game.session:chat())
        assert.equals(0, #game.session:errors())
    end)

    it("does nothing for a quick dismount, a flight, without a set, or when the set is on already", function()
        for _, case in ipairs({ "quick", "flight", "none", "gone", "worn" }) do
            local worn = case == "worn" and { [HANDS] = link(101), [FEET] = link(102) } or nil
            local char = case == "none" and {} or case == "gone" and { ridingSet = 9 } or nil
            local game, world = start({ worn = worn, char = char })
            world.taxi = case == "flight"
            if case == "quick" then
                world.mounted = true
                game.session:fire("PLAYER_MOUNT_DISPLAY_CHANGED")
                world.mounted = false
            end
            world.mount(case ~= "quick")
            assert.are.same({}, world.used, case)
            assert.is_nil(world.note(), case)
        end
    end)

    it("stays out of dungeons and battlegrounds, unless you want it there", function()
        local game, world = start()
        world.inside = true
        world.mount(true)
        assert.are.same({}, world.used)
        game.set("ridingNotInside", false)
        game.session:flush()
        assert.are.same({ 7 }, world.used)
    end)

    it("waits for the end of a fight, then does what fits", function()
        local game, world = start()
        world.mount(true)
        game.session:setCombat(true)
        world.mount(false)
        assert.are.same(RIDE, wearing(world))
        game.session:setCombat(false)
        game.session:flush()
        assert.are.same(OWN, wearing(world))
        -- Mounted and on foot again within one fight: nothing.
        game.session:setCombat(true)
        world.mount(true)
        world.mount(false)
        game.session:setCombat(false)
        game.session:flush()
        assert.are.same({ 7 }, world.used)
    end)

    it("waits while something is in the way", function()
        for _, what in ipairs({ "cast", "cursor", "locked", "blind", "dead" }) do
            local game, world = start()
            world[what] = what == "locked" and 5 or true
            world.mount(true)
            assert.are.same({}, world.used, what)
            world[what] = nil
            game.session:fire("PLAYER_ALIVE")
            game.session:flush()
            assert.are.same({ 7 }, world.used, what)
        end
    end)

    it("does not take your gear back before the game has put the set on", function()
        local _, world = start({
            install = function(game)
                -- The longest wait for the game's word never ends here.
                local timers = game.session.env.C_Timer
                local NewTimer = timers.NewTimer
                timers.NewTimer = function(seconds, fn)
                    return NewTimer(seconds, seconds == 3 and function() end or fn)
                end
            end,
        })
        world.slow = true
        world.mounted = true
        world.session:fire("PLAYER_MOUNT_DISPLAY_CHANGED")
        world.session:flush(1)
        assert.are.same({ 7 }, world.used)
        world.mounted = false
        world.session:fire("PLAYER_MOUNT_DISPLAY_CHANGED")
        world.session:flush()
        assert.is_not_nil(world.note())
        assert.are.same({}, world.asked)
        world.finish()
        world.session:flush()
        assert.are.same(OWN, wearing(world))
    end)
end)

describe("your own gear", function()
    it("comes back after a reload or a logout on the mount", function()
        local game, world = start()
        world.mount(true)
        local char = game.session.env.SundryCharDB
        for _, mounted in ipairs({ true, false }) do
            local _, later = start({
                char = { ridingSet = 7, ridingNote = { gear = char.ridingNote.gear, want = char.ridingNote.want } },
                worn = { [1] = link(3), [HANDS] = link(101), [FEET] = link(102) },
                bags = { link(1), link(2) },
                mounted = mounted,
            })
            assert.are.same(mounted and RIDE or OWN, wearing(later))
            assert.are.same({}, later.used)
            later.mount(false)
            assert.are.same(OWN, wearing(later))
        end
    end)

    it("leaves a slot alone that you changed while riding", function()
        local game, world = start()
        world.mount(true)
        world.worn[HANDS] = link(55) -- better gloves
        world.mount(false)
        assert.are.same({ [1] = 3, [HANDS] = 55, [FEET] = 2 }, wearing(world))
        assert.equals(0, #game.session:chat())
    end)

    it("is known again after a new level, and by its suffix", function()
        local _, world = start({ worn = { [HANDS] = link(1, 20, 5) }, bags = { link(101), link(102), link(1, 20, 6) } })
        world.mount(true)
        for i, piece in ipairs(world.bags) do
            world.bags[i] = string.gsub(piece, ":20:0:0|h", ":21:0:0|h")
        end
        world.mount(false)
        assert.equals(link(1, 21, 5), world.worn[HANDS])
    end)

    it("is named when a piece is gone, and the rest still comes back", function()
        local game, world = start()
        world.mount(true)
        for i, piece in ipairs(world.bags) do
            if number(piece) == 1 then
                table.remove(world.bags, i)
                break
            end
        end
        world.mount(false)
        assert.are.same({ [1] = 3, [HANDS] = 101, [FEET] = 2 }, wearing(world))
        assert.are.same(
            { SAYS .. "Could not put this back on: " .. link(1) .. ". Is it in your bags?" },
            game.session:chat()
        )
        assert.is_nil(world.note())
    end)

    it("is tried a few times, not for ever", function()
        local game, world = start()
        world.mount(true)
        world.stuck = true
        world.mount(false)
        assert.equals(10, #world.asked) -- two pieces, five times
        assert.is_nil(world.note())
        assert.equals(1, #game.session:chat())
        assert.are.same({}, game.timers())
    end)

    it("includes the other hand when the riding weapon needs both", function()
        local _, world = start({
            worn = { [MAIN] = link(20), [OFF] = link(21) },
            bags = { link(120) },
            sets = { [7] = { name = "Ride", items = { [MAIN] = 120, [OFF] = 1 } } },
        })
        world.twoHands[120] = true
        world.mount(true)
        assert.are.same({ [MAIN] = 120 }, wearing(world))
        world.mount(false)
        assert.are.same({ [MAIN] = 20, [OFF] = 21 }, wearing(world))
    end)

    it("leaves the other hand empty when you emptied it yourself", function()
        local _, world = start({
            worn = { [MAIN] = link(20), [OFF] = link(21), [HANDS] = link(1) },
            sets = { [7] = { name = "Ride", items = { [MAIN] = 20, [OFF] = 1, [HANDS] = 101 } } },
        })
        world.mount(true)
        table.insert(world.bags, world.worn[OFF])
        world.worn[OFF] = nil
        world.mount(false)
        assert.are.same({ [MAIN] = 20, [HANDS] = 1 }, wearing(world))
    end)

    it("gets a ring back that the set wears on the other finger", function()
        local _, world = start({
            worn = { [RING1] = link(31), [RING2] = link(32) },
            bags = { link(131) },
            sets = { [7] = { name = "Ride", items = { [RING1] = 131, [RING2] = 31 } } },
        })
        world.mount(true)
        world.worn, world.bags = { [RING1] = link(131), [RING2] = link(31) }, { link(32) }
        world.mount(false)
        assert.are.same({ [RING1] = 31, [RING2] = 32 }, wearing(world))
    end)

    it("is put back into a slot the set empties, and an empty slot keeps the riding piece", function()
        local _, world = start({ sets = { [7] = { name = "Ride", items = { [HANDS] = 0, [TRINKET] = 101 } } } })
        world.mount(true)
        assert.is_nil(world.worn[HANDS])
        world.mount(false)
        assert.are.same({ [1] = 3, [HANDS] = 1, [FEET] = 2, [TRINKET] = 101 }, wearing(world))
    end)

    it("is put back too when the game gives no number for an emptied slot", function()
        local set = { name = "Ride", items = { [HANDS] = 0, [FEET] = 102 }, said = { [FEET] = 102 } }
        set.ignored = { [1] = true }
        local _, world = start({ sets = { [7] = set } })
        world.mount(true)
        assert.are.same({ [1] = 3, [FEET] = 102 }, wearing(world))
        table.insert(world.bags, world.worn[1]) -- the set leaves this slot alone: you emptied it yourself
        world.worn[1] = nil
        world.mount(false)
        assert.are.same({ [HANDS] = 1, [FEET] = 2 }, wearing(world))
    end)

    it("waits for a slow change, though the wait for an earlier one ends meanwhile", function()
        local late = {}
        local _, world = start({
            install = function(game)
                local timers = game.session.env.C_Timer
                local NewTimer = timers.NewTimer
                timers.NewTimer = function(seconds, fn)
                    if seconds == 3 then
                        late[#late + 1] = fn
                        fn = function() end
                    end
                    return NewTimer(seconds, fn)
                end
            end,
        })
        world.mount(true)
        world.mount(false)
        world.slow = true
        world.mount(true)
        assert.equals(2, #late)
        late[1]()
        world.mount(false)
        assert.is_not_nil(world.note())
        world.finish()
        world.session:flush()
        assert.are.same(OWN, wearing(world))
    end)

    it("stays noted when you mount again before all of it is back", function()
        local _, world = start()
        world.mount(true)
        world.stuck = true
        world.mounted = false
        world.session:fire("PLAYER_MOUNT_DISPLAY_CHANGED")
        world.session:flush(1)
        world.stuck = false
        world.mount(true)
        assert.are.same(RIDE, wearing(world))
        world.mount(false)
        assert.are.same(OWN, wearing(world))
    end)
end)

describe("switching it off while you ride", function()
    it("gives your own gear back at once", function()
        local game, world = start()
        world.mount(true)
        game.set("riding", false)
        assert.are.same(OWN, wearing(world))
        assert.is_nil(world.note())
        assert.equals(0, game.listeners("PLAYER_MOUNT_DISPLAY_CHANGED"))
        assert.are.same({}, game.timers())
    end)

    it("names a piece that may need another try", function()
        local game, world = start()
        world.mount(true)
        world.lockedPiece = 1
        game.set("riding", false)
        assert.are.same({ [1] = 3, [HANDS] = 101, [FEET] = 2 }, wearing(world))
        assert.are.same(
            { SAYS .. "Look if this is back on: " .. link(1) .. ". If not, put it on yourself." },
            game.session:chat()
        )
    end)

    it("names a ring that was on the other finger, and the other hand after a weapon for two", function()
        local game, world = start({
            worn = { [RING1] = link(31), [RING2] = link(32), [MAIN] = link(20), [OFF] = link(21) },
            bags = { link(131), link(120) },
            sets = { [7] = { name = "Ride", items = { [RING1] = 131, [RING2] = 31, [MAIN] = 120, [OFF] = 1 } } },
        })
        world.twoHands[120] = true
        world.mount(true)
        world.worn = { [RING1] = link(131), [RING2] = link(31), [MAIN] = link(120) }
        world.bags = { link(32), link(20), link(21) }
        game.set("riding", false)
        assert.are.same({
            SAYS .. "Look if this is back on: " .. link(31) .. ", " .. link(21) .. ". If not, put it on yourself.",
        }, game.session:chat())
    end)

    it("keeps the note when something fails on the way", function()
        local game, world = start()
        world.mount(true)
        game.session.env.C_Item.EquipItemByName = function()
            error("no", 0)
        end
        game.set("riding", false)
        assert.are.same({ "no" }, game.session:errors())
        assert.is_not_nil(world.note())
    end)

    it("keeps the note when gear cannot change now, and uses it when it is on again", function()
        local game, world = start()
        world.mount(true)
        world.cursor = true
        game.set("riding", false)
        assert.is_not_nil(world.note())
        assert.equals(1, #game.session:chat())
        world.cursor, world.mounted = nil, false
        game.set("riding", true)
        game.session:flush()
        assert.are.same(OWN, wearing(world))
    end)
end)

describe("the card", function()
    local function rowOf(game)
        for _, item in ipairs(game.card("Riding set").items) do
            if item.type == "dropdown" then
                return item
            end
        end
    end

    it("lets you pick one of your sets, for this character", function()
        local game, world = start({ char = {} })
        local row = rowOf(game)
        local values, order = row.choices()
        assert.are.same({ none = "None", ["7"] = "Ride" }, values)
        assert.are.same({ "none", "7" }, order)
        assert.equals("none", row.get())
        world.mounted = true
        row.set("7")
        game.session:flush()
        assert.equals("7", row.get())
        assert.equals(7, game.session.env.SundryCharDB.ridingSet)
        assert.are.same({ 7 }, world.used) -- you were riding already
        row.set("none")
        assert.is_nil(game.session.env.SundryCharDB.ridingSet)
    end)

    it("says that you need a set first", function()
        local game = start({ sets = {} })
        assert.is_false(game.shows(rowOf(game)))
        assert.is_not_nil(string.find(game.words("Riding set"), "Make a set in the character window first", 1, true))
    end)

    it("warns when Daylight Armory saves gear by itself", function()
        for _, case in ipairs({ { nil, false }, { {}, false }, { { db = { autoSave = true } }, true } }) do
            local game = start({
                install = function(game)
                    game.session.env.DaylightArmory = case[1]
                end,
            })
            assert.equals(case[2], string.find(game.words("Riding set"), "Daylight Armory", 1, true) ~= nil)
        end
    end)

    it("has a switch only where the game has the calls", function()
        for _, call in ipairs({
            "C_EquipmentSet",
            "GetInventoryItemID",
            "GetInventoryItemLink",
            "IsInventoryItemLocked",
        }) do
            local game = start({
                install = function(game)
                    game.session.env[call] = nil
                end,
            })
            assert.is_nil(game.card("Riding set").switch, call)
            assert.equals(0, game.ownFrames(), call)
            assert.equals(0, #game.session:errors(), call)
        end
    end)
end)
