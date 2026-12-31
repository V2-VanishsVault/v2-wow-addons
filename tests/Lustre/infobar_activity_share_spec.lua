-- What guild members tell each other over Lustre's channel (InfoBar/Activity/Sharing.lua), sent and heard, with the
-- real Share.lua.
local T = dofile("tests/Lustre/infobar_activity.lua")(Harness)

local ON = { share = true }
local SWORD = "|cff0070dd|Hitem:100::::::|h[Blue Sword]|h|r"

local function inside(it, on)
    it.state.instance = on and { "x", "party", 1, "", 5, 0, false, 36 } or { "y", "none", 0, "", 0, 0, false, 1 }
    it.state.locked = on
end

describe("what the Activity item sends", function()
    it("is nothing until the player shares", function()
        local it = T.boot()
        it.fire("CHAT_MSG_LOOT", "You receive loot: " .. SWORD .. ".")
        it.fire("QUEST_TURNED_IN", 5, 1, 1)
        it.fire("BOSS_KILL", 9, "Ragnaros")
        it.later(2000)
        assert.same({}, it.state.sent)
        assert.equals(0, it.A.Sharing.Waiting())
    end)

    it("is rare loot, joined, and only our own", function()
        local it = T.boot({ set = ON })
        it.fire("CHAT_MSG_LOOT", "You receive loot: " .. SWORD .. ".")
        it.fire("CHAT_MSG_LOOT", "You receive loot: " .. SWORD .. "x2.")
        it.fire("CHAT_MSG_LOOT", "Anna receives loot: " .. SWORD .. ".")
        it.fire("CHAT_MSG_LOOT", "You receive item: " .. SWORD .. ".")
        it.fire("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:101::|h[Gray Rag]|h|r.")
        it.fire("CHAT_MSG_LOOT", Harness.secret("You receive loot: x"))
        assert.same({}, it.state.sent)
        it.later(90)
        assert.same({ "GUILD 1|activity|loot;1;100;3" }, it.state.sent)
        assert.equals(0, #it.seen)
    end)

    it("is a crafted item once, though two events tell of it", function()
        local it = T.boot({ set = ON })
        it.fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 102, quantity = 1 })
        it.fire("CHAT_MSG_LOOT", "You create: |cffa335ee|Hitem:102::|h[Purple Hat]|h|r.")
        it.fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 100, quantity = 1, isEnchant = true })
        it.later(90)
        assert.same({ "GUILD 1|activity|craft;1;102;1" }, it.state.sent)
    end)

    it("counts each crafted item, also two of one kind in a moment", function()
        local it = T.boot({ set = ON })
        local line = "You create: |cffa335ee|Hitem:102::|h[Purple Hat]|h|r."
        it.fire("CHAT_MSG_LOOT", line) -- here the chat comes first
        it.fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 102, quantity = 1 })
        it.later(1)
        it.fire("CHAT_MSG_LOOT", line)
        it.fire("TRADE_SKILL_ITEM_CRAFTED_RESULT", { itemID = 102, quantity = 1 })
        it.later(90)
        assert.equals(1, #it.state.sent)
        assert.truthy(it.state.sent[1]:find("|craft;%d+;102;2$"))
    end)

    it("is nothing that was done while its switch was off", function()
        local it = T.boot({ set = { share = true, shareLoot = false } })
        inside(it, true)
        it.fire("CHAT_MSG_LOOT", "You receive loot: " .. SWORD .. ".")
        assert.equals(0, it.A.Sharing.Waiting())
        it.IB.ItemSet("activity", "shareLoot", true)
        inside(it, false)
        it.fire("PLAYER_ENTERING_WORLD", false, false)
        it.later(200)
        assert.same({}, it.state.sent)
    end)

    it("is forgotten when sharing goes off, also while the item is on no bar", function()
        local it = T.boot({ set = ON })
        inside(it, true)
        it.fire("CHAT_MSG_LOOT", "You receive loot: " .. SWORD .. ".")
        it.fire("BOSS_KILL", 1, "Rhahk'Zor")
        it.IB.Remove("activity")
        it.later(1)
        it.IB.ItemSet("activity", "share", false)
        it.IB.ItemSet("activity", "share", true)
        inside(it, false)
        it.IB.Add("activity", "b1", "s1")
        it.later(200)
        assert.is_true(it.IB.IsLive("activity"))
        assert.same({}, it.state.sent)
    end)

    it("stops when the item leaves the bar, with what already waits for its turn", function()
        local it = T.boot({ set = ON })
        for i = 1, 6 do
            it.fire("BOSS_KILL", i, "Boss " .. i)
        end
        assert.equals(3, #it.state.sent)
        it.IB.Remove("activity")
        it.later(60)
        assert.equals(3, #it.state.sent)
    end)

    it("does not go to another guild than the one it was done in", function()
        local it = T.boot({ set = ON })
        inside(it, true)
        it.fire("CHAT_MSG_LOOT", "You receive loot: " .. SWORD .. ".")
        it.state.club = 8
        inside(it, false)
        it.fire("PLAYER_ENTERING_WORLD", false, false)
        it.later(200)
        assert.same({}, it.state.sent)
        assert.equals(0, it.A.Sharing.Waiting())
    end)

    it("does not blame the game for what only waits a minute", function()
        local it = T.boot({ set = ON })
        it.fire("QUEST_TURNED_IN", 5, 1, 1)
        assert.equals(1, it.A.Sharing.Waiting())
        assert.falsy(it.tip("activity"):find("is shared when", 1, true))
    end)

    it("is only the number of quests, every ten minutes at most", function()
        local it = T.boot({ set = ON })
        for _ = 1, 4 do
            it.fire("QUEST_TURNED_IN", 5, 1, 1)
            it.later(30)
        end
        assert.same({}, it.state.sent)
        it.later(700)
        assert.equals(1, #it.state.sent)
        assert.truthy(it.state.sent[1]:find("^GUILD 1|activity|quests;%d+;4$"))
        it.fire("QUEST_TURNED_IN", 5, 1, 1)
        it.later(700)
        assert.truthy(it.state.sent[2]:find(";5$"))
    end)

    it("is one line for a dungeon, after it, also over a reload", function()
        local it = T.boot({ set = ON })
        inside(it, true)
        it.fire("PLAYER_ENTERING_WORLD", false, false)
        it.fire("BOSS_KILL", 1, "Rhahk'Zor")
        it.fire("BOSS_KILL", 1, "Rhahk'Zor")
        it.fire("BOSS_KILL", 2, "Edwin; |cffVanCleef")
        it.fire("CHAT_MSG_LOOT", "You receive loot: " .. SWORD .. ".")
        it.later(200)
        assert.same({}, it.state.sent)
        assert.equals(1, it.A.Sharing.Waiting())
        assert.truthy(it.tip("activity"):find("is shared when", 1, true))
        it.world.clock = it.world.clock + 300
        local saved = it.session:logout().LustreActivityDB
        local again = T.boot({ set = ON, saved = saved })
        again.later(100)
        table.sort(again.state.sent)
        assert.equals(2, #again.state.sent)
        assert.truthy(again.state.sent[1]:find("|boss;%d+;36;2;0;Edwin cffVanCleef$"))
        assert.truthy(again.state.sent[2]:find("|loot;%d+;100;1$"))
        again.later(1000)
        assert.equals(2, #again.state.sent)
        assert.equals(0, #it.seen + #again.seen)
    end)

    it("calls a dungeon cleared when the game or its journal says so", function()
        for _, how in ipairs({ "event", "journal" }) do
            local it = T.boot({
                set = { share = true, shareBosses = false },
                game = how == "journal" and {
                    C_EncounterJournal = {
                        GetInstanceForGameMap = function()
                            return 63
                        end,
                    },
                    EJ_GetEncounterInfoByIndex = function(i)
                        if i <= 2 then
                            return "Boss", "", i, 0, "", 63, i
                        end
                    end,
                } or nil,
            })
            inside(it, true)
            it.fire("BOSS_KILL", 1, "One")
            if how == "event" then
                it.fire("LFG_COMPLETION_REWARD")
            else
                it.fire("BOSS_KILL", 2, "Two")
            end
            inside(it, false)
            it.fire("PLAYER_ENTERING_WORLD", false, false)
            it.later(5)
            assert.same({ "GUILD 1|activity|boss;0;36;0;1;" }, it.state.sent)
        end
    end)

    it("obeys each switch, also for what already waits", function()
        local it = T.boot({ set = ON })
        it.fire("CHAT_MSG_LOOT", "You receive loot: " .. SWORD .. ".")
        it.fire("QUEST_TURNED_IN", 5, 1, 1)
        it.IB.ItemSet("activity", "shareLoot", false)
        it.later(100)
        assert.same({}, it.state.sent)
        it.IB.ItemSet("activity", "share", false)
        it.later(2000)
        assert.same({}, it.state.sent)
        assert.equals(0, it.A.Sharing.Waiting())
    end)
end)

describe("what the Activity item hears", function()
    it("is put in our own words", function()
        local it = T.boot()
        it.world.clock = os.time({ year = 2026, month = 1, day = 1, hour = 12 }) -- noon, whatever the time zone
        it.hear("Anna-TestRealm", "loot;3;100;1")
        it.hear("Bert-TestRealm", "craft;2;102;2")
        it.hear("Anna-TestRealm", "quests;1;5")
        it.hear("Bert-TestRealm", "boss;0;36;2;0;VanCleef")
        assert.same({
            "Bert defeated 2 bosses in The Deadmines",
            "Anna finished 5 quests",
            "Bert made [Purple Hat] x2",
            "Anna found [Blue Sword]",
        }, it.lines())
        assert.equals("MAGE", it.A.Feed()[1].c)
        it.hear("Anna-TestRealm", "quests;0;7")
        it.hear("Bert-TestRealm", "boss;0;36;3;1;VanCleef")
        assert.equals(4, #it.lines())
        assert.equals("Anna finished 7 quests", it.lines()[2])
        assert.equals("Bert cleared The Deadmines", it.lines()[1])
        it.hear("Anna-TestRealm", "boss;0;0;1;0;Azuregos")
        assert.equals("Anna defeated Azuregos", it.lines()[1])
    end)

    it("is dropped when any field is wrong", function()
        local it = T.boot()
        for _, text in ipairs({
            "",
            ";",
            "loot",
            "loot;0;100",
            "loot;0;100;1;9",
            "loot;-1;100;1",
            "loot;9999;100;1",
            "loot;0;999;1",
            "loot;0;101;1",
            "loot;0;1e2;1",
            "loot;0;100;0",
            "loot;0;100;201",
            "loot;0;100.5;1",
            "loot;0;99999999999999999999;1",
            "nonsense;0;1;1",
            "quests;0;0",
            "quests;0;9999",
            "boss;0;999;1;0;Nowhere",
            "boss;0;36;0;0;Nothing",
            "boss;0;36;1;2;Two",
            "boss;0;36;1;0",
            ";;;;;;;;;;;;;;",
        }) do
            it.hear("Anna-TestRealm", text)
        end
        it.hear("Anna-TestRealm", "loot;0;100;1|cffff0000")
        it.fire("CHAT_MSG_ADDON", "LustreShare", "1|activity|quests;0;3", "PARTY", "Anna-TestRealm")
        it.fire("CHAT_MSG_ADDON", "LustreShare", "1|activity|quests;0;3", "WHISPER", "Anna-TestRealm")
        it.hear("Tester-TestRealm", "quests;0;3")
        assert.same({}, it.lines())
        assert.equals(0, #it.seen)
    end)

    it("is not more than 20 messages of one sender in ten minutes", function()
        local it = T.boot()
        for i = 1, 60 do
            it.hear("Anna-TestRealm", "boss;0;0;1;0;Boss " .. i)
        end
        it.hear("Bert-TestRealm", "quests;0;1")
        assert.equals(21, #it.lines())
        it.later(700)
        it.hear("Anna-TestRealm", "quests;0;1")
        assert.equals(22, #it.lines())
    end)

    it("is nothing from muted people, or with its switch off", function()
        local it = T.boot()
        it.A.Mute("Anna-TestRealm")
        it.hear("Anna-TestRealm", "quests;0;3")
        it.A.Unmute("Anna-TestRealm")
        assert.same({}, it.lines())
        it.IB.ItemSet("activity", "hear", false)
        it.hear("Anna-TestRealm", "quests;0;3")
        assert.same({}, it.lines())
    end)
end)
