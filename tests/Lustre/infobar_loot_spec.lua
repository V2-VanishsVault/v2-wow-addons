-- The Info Bar's Party loot item (InfoBar/Items/Loot.lua).
local World = dofile("tests/Lustre/infobar_world.lua")(Harness)

local function boot(opts)
    opts = opts or {}
    local state = { group = true, leader = true, method = 3, threshold = 2, set = {}, accept = true }
    for key, value in pairs(opts) do
        state[key] = value
    end
    local it = World.boot("Loot", "loot", {
        game = {
            ITEM_QUALITY_COLORS = { [2] = { r = 0, g = 1, b = 0 } },
            IsInGroup = function()
                return state.group
            end,
            UnitIsGroupLeader = function()
                return state.leader
            end,
            UnitName = function(unit)
                return state.name or "Name of " .. unit
            end,
            C_PartyInfo = {
                GetLootMethod = function()
                    return state.method, state.party, state.raid
                end,
                GetAvailableLootMethods = function()
                    return { 0, 2, 3 }
                end,
                SetLootMethod = function(...)
                    state.set[#state.set + 1] = { ... }
                    if state.accept then
                        return true
                    end
                end,
            },
            GetLootThreshold = not opts.bare and function()
                return state.threshold
            end or nil,
            SetLootThreshold = not opts.bare and function(quality)
                state.threshold = quality
            end or nil,
            GetOptOutOfLoot = function()
                return state.out == true
            end,
        },
    })
    return state, it
end

describe("the Party loot item", function()
    it("shows the rule, and without a group nothing or that there is none", function()
        local state, it = boot()
        assert.equals("Group loot", it.show("loot"))
        state.group = false
        assert.equals("(No group)", it.show("loot"))
        assert.truthy(it.tip("loot"):find("once you are in one", 1, true))
        it.IB.ItemSet("loot", "alone", false)
        assert.equals("", it.show("loot"))
        assert.equals(0, #it.seen)
    end)

    it("tells the master looter, the quality and that you pass, and the leader what a click does", function()
        local state, it = boot({ method = 2, party = 0, out = true })
        local text = it.tip("loot")
        assert.truthy(text:find("Master looter | Name of player", 1, true), text)
        assert.truthy(text:find("Good items start at | Uncommon", 1, true), text)
        assert.truthy(text:find("You pass on all loot", 1, true), text)
        assert.truthy(text:find("Click: change the rule", 1, true), text)
        state.party, state.raid, state.leader = nil, 7, false
        text = it.tip("loot")
        assert.truthy(text:find("Name of raid7", 1, true), text)
        assert.falsy(text:find("Click", 1, true), text)
        it.click("loot", "LeftButton")
        assert.equals(nil, it.fake.menu)
    end)

    it("changes the rule and the quality for the leader, and says when the game refuses", function()
        local state, it = boot()
        it.click("loot", "LeftButton")
        assert.same({ "0", "2", "3" }, it.fake.menu.keys)
        assert.equals("3", it.fake.menu.current)
        it.fake.menu.pick("0")
        assert.same({ 0 }, state.set[1])
        it.fake.menu.pick("2")
        assert.same({ 2, "Name of player" }, state.set[2])
        assert.equals(0, #it.session:chat())
        state.accept = false
        it.fake.menu.pick("0")
        assert.equals(1, #it.session:chat())
        it.click("loot", "RightButton")
        it.fake.menu.pick("4")
        assert.equals(4, state.threshold)
        assert.equals(0, #it.seen)
    end)

    it("works without the calls no document names, and shows a secret name alone", function()
        local _, it = boot({ bare = true, method = 2, party = 1, name = Harness.secret("Bob") })
        it.session:script(World.Info.frame(it, "loot"), "OnEnter")
        local row = it.env.GameTooltip._lines[3]
        assert.equals("Master looter", row.left)
        assert.is_true(it.env.issecretvalue(row.right))
        for _, line in ipairs(it.env.GameTooltip._lines) do
            assert.falsy(line.left == "Good items start at")
        end
        it.click("loot", "RightButton")
        assert.equals(nil, it.fake.menu)
        assert.equals(0, #it.seen)
    end)
end)
