-- The items Party XP, Activity and Spec beside each other, with every file of Lustre loaded as the .toc orders them: they
-- come up without an error, and Party XP and Activity share the one channel of Share.lua.
local Daylight = dofile("tests/stubs/daylightui.lua")

local ITEMS = { "partyxp", "activity", "spec" }

local function boot(activity)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$" } })
    local env, sent, waits, seen = session.env, {}, {}, {}
    local dui = Daylight.install(session, {
        saved = {
            Lustre = {
                infoBar = {
                    on = true,
                    seeded = true,
                    places = { b1 = { s1 = ITEMS } },
                    items = { activity = activity },
                },
            },
        },
    })
    dui.fake.addInfoPanel()
    env.geterrorhandler = function()
        return function(message)
            seen[#seen + 1] = message
        end
    end
    env.UnitName = function(unit)
        return unit == "player" and "Tester" or "Ana", unit ~= "player" and "Jones" or nil
    end
    env.UnitLevel = function()
        return 10
    end
    env.UnitXP = function()
        return 250
    end
    env.UnitXPMax = function()
        return 1000
    end
    env.GetNumSubgroupMembers = function()
        return 1
    end
    env.GetNumGroupMembers = function()
        return 2
    end
    env.IsInGroup = function(category)
        return category == nil
    end
    env.IsInRaid = function()
        return false
    end
    env.IsInGuild = function()
        return true
    end
    env.GetMaxPlayerLevel = function()
        return 60
    end
    env.C_Texture = { GetAtlasInfo = function() end }
    env.C_Traits = { GetGroupCurrencyInfo = function() end }
    env.C_SpecializationInfo = {
        GetActiveSpecGroup = function()
            return 1
        end,
        GetCombatConfigIDForSpecGroup = function() end, -- no talents yet
    }
    env.C_FriendList = {
        IsLegacyFriendSystemEnabled = function()
            return false
        end,
    }
    env.C_GuildInfo = { GuildRoster = function() end }
    env.C_Club = {
        GetGuildClubId = function()
            return "7"
        end,
        AreMembersReady = function()
            return false -- the list has not come yet
        end,
        FocusMembers = function() end,
        GetClubMembers = function()
            return {}
        end,
    }
    env.C_ChatInfo = {
        RegisterAddonMessagePrefix = function()
            return 0
        end,
        InChatMessagingLockdown = function()
            return false
        end,
        SendAddonMessage = function(prefix, text, channel)
            sent[#sent + 1] = prefix .. " " .. channel .. " " .. text
            return 0
        end,
    }
    env.C_Timer = env.C_Timer or {}
    env.C_Timer.NewTimer = function(seconds, fn)
        local handle = { at = session.world.now + seconds, fn = fn }
        function handle.Cancel()
            handle.cancelled = true
        end
        waits[#waits + 1] = handle
        return handle
    end
    local ns = session:load("Lustre")
    dui.fake.login()
    session:flush()
    --- Lets time pass, a second at a time.
    local function later(seconds)
        for _ = 1, seconds do
            session.world.now = session.world.now + 1
            session.world.clock = (session.world.clock or 0) + 1
            local now = waits
            waits = {}
            for _, handle in ipairs(now) do
                if not handle.cancelled and handle.at <= session.world.now then
                    handle.fn(handle)
                elseif not handle.cancelled then
                    waits[#waits + 1] = handle
                end
            end
            session:flush()
        end
    end
    return { ns = ns, session = session, seen = seen, sent = sent, later = later }
end

describe("Party XP, Activity and Spec beside each other", function()
    it("are all on the bar, and nothing raises an error", function()
        local it = boot()
        local shown = {}
        for _, bar in ipairs(it.ns.InfoBar.Shown()) do
            for _, id in ipairs(ITEMS) do
                shown[id] = shown[id] or bar.view.FrameOf(id) ~= nil
            end
        end
        assert.equals("", table.concat(it.seen, "\n"))
        for _, id in ipairs(ITEMS) do
            assert.equals(true, shown[id] == true, id)
        end
    end)

    it("tell the group the XP, and the guild nothing before the player turns that on", function()
        local it = boot()
        it.later(5)
        it.session:fire("QUEST_TURNED_IN", 1, 0, 0)
        it.later(700)
        assert.equals("", table.concat(it.seen, "\n"))
        assert.truthy(#it.sent > 0)
        for _, line in ipairs(it.sent) do
            assert.truthy(line:find("^LustreShare PARTY 1|xp"), line)
        end
    end)

    it("send over one channel, each to its own place", function()
        local it = boot({ share = true })
        it.later(5)
        it.session:fire("QUEST_TURNED_IN", 1, 0, 0)
        it.later(700)
        local all = table.concat(it.sent, "\n")
        assert.equals("", table.concat(it.seen, "\n"))
        assert.truthy(all:find("LustreShare PARTY 1|xp|10;250;1000", 1, true), all)
        assert.truthy(all:find("LustreShare GUILD 1|activity|quests;", 1, true), all)
    end)
end)
