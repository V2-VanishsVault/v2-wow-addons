-- TalentTree.lua: the points of the talent trees, and which tree is which.
local Daylight = dofile("tests/stubs/daylightui.lua")

-- state.names, .points = the trees; .spells = { [tree] = { spell numbers } }; .asked counts the calls for one talent.
local function boot(state)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    Daylight.install(session)
    local env = session.env
    state.asked = 0
    env.C_SpecializationInfo = {
        GetActiveSpecGroup = function()
            return state.active or 1
        end,
        GetCombatConfigIDForSpecGroup = function(group)
            return state.points and 100 + group or nil
        end,
    }
    env.C_Traits = {
        GetConfigInfo = function()
            return { treeIDs = { 9 } }
        end,
        GetGroupDisplayInfoByTreeID = function()
            local out = {}
            for i, name in ipairs(state.names) do
                out[i] = { groupID = 30 + i, displayName = name, icon = i }
            end
            return out
        end,
        GetGroupCurrencyInfo = function(_, ids)
            local out = {}
            for i, id in ipairs(ids) do
                out[i] = { traitNodeGroupID = id, currencyInfos = { { spent = state.points[i] } } }
            end
            return out
        end,
        GetTreeCurrencyInfo = function()
            return { { quantity = 3 } }
        end,
        -- A node, its entry and its definition: tree * 100 + n.
        GetTreeNodes = function()
            local out = {}
            for tree, spells in ipairs(state.spells or {}) do
                for n in ipairs(spells) do
                    out[#out + 1] = tree * 100 + n
                end
            end
            return out
        end,
        GetNodeInfo = function(_, node)
            state.asked = state.asked + 1
            return { groupIDs = { 5, 30 + math.floor(node / 100) }, entryIDs = { node } }
        end,
        GetEntryInfo = function(_, entry)
            return { definitionID = entry }
        end,
        GetDefinitionInfo = function(definition)
            return { spellID = state.spells[math.floor(definition / 100)][definition % 100] }
        end,
    }
    local ns = session:load("Lustre")
    return ns.TalentTree, state, env
end

describe("the talent trees", function()
    it("finds the tree with the most points by its name, wherever it stands", function()
        local T, state = boot({ names = { "Arcane", "Fire", "Frost" }, points = { 3, 11, 5 } })
        assert.equals(2, T.Own("MAGE"))
        state.names = { "Fire", "Frost", "Arcane" }
        assert.equals(3, T.Own("MAGE"))
        state.names, state.points = { "Balance", "Feral Combat", "Restoration" }, { 0, 1, 0 }
        assert.equals(2, T.Own("DRUID"))
        assert.equals(0, state.asked)
    end)

    it("says none in a tie, without points and without talents", function()
        local T, state = boot({ names = { "Arcane", "Fire", "Frost" }, points = { 0, 11, 11 } })
        local place, why = T.Own("MAGE")
        assert.is_nil(place)
        assert.equals("none", why)
        state.points = { 0, 0, 0 }
        assert.is_nil((T.Own("MAGE")))
        state.points = nil
        assert.is_nil((T.Own("MAGE")))
        assert.is_nil((T.Own("NOBODY")))
    end)

    it("knows a tree in another language by a talent in it, and asks for its talents once", function()
        local T, state = boot({
            names = { "Arkan", "Feuer", "Eis" },
            points = { 0, 9, 1 },
            spells = { { 1, 12042 }, { 2, 3, 11129 }, { 4, 12472 } },
        })
        assert.equals(2, T.Own("MAGE"))
        local asked = state.asked
        assert.equals(2, T.Own("MAGE"))
        assert.equals(asked, state.asked)
        state.points = { 0, 0, 7 }
        assert.equals(3, T.Own("MAGE"))
    end)

    it("says unknown rather than guess: no talent it knows, or those of two trees", function()
        local T, state = boot({ names = { "Arkan", "Feuer", "Eis" }, points = { 0, 9, 1 }, spells = { {}, { 7 }, {} } })
        local place, why = T.Own("MAGE")
        assert.is_nil(place)
        assert.equals("unknown", why)
        state.spells = { {}, { 11129, 12472 }, {} }
        place, why = T.Own("MAGE")
        assert.is_nil(place)
        assert.equals("unknown", why)
    end)

    it("reads no secret, and works without the calls for single talents", function()
        local secret = Harness.secret
        local T, state, env = boot({ names = { "Arkan", "Feuer", "Eis" }, points = { 0, secret(9), 1 }, spells = {} })
        assert.is_nil((T.Own("MAGE")))
        state.points = { 0, 9, 1 }
        state.names = { secret("Arcane"), secret("Fire"), secret("Frost") }
        assert.is_nil((T.Own("MAGE")))
        env.C_Traits.GetTreeNodes = nil
        assert.is_nil((T.Own("MAGE")))
        env.C_Traits = nil
        assert.is_false(T.Available())
        assert.is_nil((T.Own("MAGE")))
    end)

    it("knows every talent for one tree only", function()
        local T, state = boot({ names = { "a", "b", "c" }, points = { 0, 0, 1 }, spells = {} })
        local source = io.open("addons/Lustre/TalentTree.lua"):read("*a")
        local seen, count = {}, 0
        for spell in string.gmatch(source, ", (%d%d%d%d%d)") do
            assert.is_nil(seen[spell], spell)
            seen[spell], count = true, count + 1
        end
        assert.equals(54, count)
        assert.truthy(T.Name("MAGE", 2) and state)
    end)
end)
