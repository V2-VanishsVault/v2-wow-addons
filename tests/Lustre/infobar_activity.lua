-- For the infobar_activity_*_spec.lua files: the Info Bar with the Activity item in a guild made up here.
-- dofile("tests/Lustre/infobar_activity.lua")(Harness).boot(opts); opts = { set = settings, state = more state, saved =
-- the saved table, off = true }. Answers what World.boot does, with:
--   state           what the game says: members, friends, accounts, locked, ... Change it, then call read()
--   A, S            InfoBar/Activity and its Sources
--   later(seconds)  lets time go by, with every timer due in it
--   read()          the guild and the friends are read again, as a minute later
--   lines()         the feed, one line each, without colors
--   hear(sender, text)   a message of another Lustre user in the guild
return function(Harness)
    local World = dofile("tests/Lustre/infobar_world.lua")(Harness)
    local T = { World = World }

    function T.member(name, level, more)
        local out = { name = name, level = level, classID = 8, presence = 1 }
        out.guid = not (more and more.guid) and "Player-1-" .. name or nil
        for key, value in pairs(more or {}) do
            out[key] = value
        end
        return out
    end

    function T.me()
        return { name = "Tester", level = 20, classID = 1, guid = "Player-1-00000001", presence = 1, isSelf = true }
    end

    function T.plain(text)
        return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end

    function T.boot(opts)
        opts = opts or {}
        local state = {
            club = 7,
            ready = true,
            members = { T.me(), T.member("Anna", 12), T.member("Bert", 30) },
            friends = {},
            accounts = {},
            news = {},
            did = {},
            sent = {},
            said = {},
            asked = 0,
            instance = { "Kalimdor", "none", 0, "", 0, 0, false, 1 },
            zones = { [36] = "The Deadmines" },
            items = {
                [100] = { "Blue Sword", 3 },
                [101] = { "Gray Rag", 0 },
                [102] = { "Purple Hat", 4 },
            },
        }
        for key, value in pairs(opts.state or {}) do
            state[key] = value
        end
        local function note(what)
            return function(...)
                state.did[#state.did + 1] = table.concat({ what, ... }, " ")
            end
        end
        local timers = {}
        local game = {
            LustreActivityDB = opts.saved,
            WOW_PROJECT_ID = 18,
            LOOT_ITEM_SELF = "You receive loot: %s.",
            LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d.",
            LOOT_ITEM_CREATED_SELF = "You create: %s.",
            ITEM_QUALITY_COLORS = { [0] = { r = 0.6, g = 0.6, b = 0.6 }, [3] = { r = 0, g = 0.4, b = 0.9 } },
            IsInGroup = function()
                return false
            end,
            IsInRaid = function()
                return false
            end,
            IsInGuild = function()
                return state.club ~= nil
            end,
            GetGuildInfo = function()
                return "The Guild"
            end,
            GetNumGuildMembers = function()
                return state.count or #state.members, 1
            end,
            GetNumGuildNews = function()
                return #state.news
            end,
            QueryGuildNews = note("QueryGuildNews"),
            GetInstanceInfo = function()
                return unpack(state.instance)
            end,
            GetRealZoneText = function(id)
                return state.zones[id] or ""
            end,
            GetAchievementInfo = function(id)
                return id, "Level 20"
            end,
            GetPlayerInfoByGUID = function()
                return "Mage", "MAGE"
            end,
            BNGetNumFriends = function()
                return #state.accounts, 0
            end,
            UnitCastingInfo = function()
                return state.casting
            end,
            UnitChannelInfo = function() end,
            C_GuildInfo = {
                GuildRoster = function()
                    state.asked = state.asked + 1
                end,
                GetGuildNewsInfo = function(i)
                    return state.news[i]
                end,
            },
            C_ChatInfo = {
                InChatMessagingLockdown = function()
                    return state.locked == true
                end,
                RegisterAddonMessagePrefix = function()
                    return 0
                end,
                SendAddonMessage = function(_, text, channel)
                    state.sent[#state.sent + 1] = channel .. " " .. text
                    return 0
                end,
                SendChatMessage = function(text, channel, _, target)
                    state.said[#state.said + 1] = channel .. (target and ":" .. target or "") .. " " .. text
                end,
            },
            C_Club = {
                GetGuildClubId = function()
                    return state.club
                end,
                AreMembersReady = function()
                    return state.ready
                end,
                FocusMembers = note("FocusMembers"),
                GetClubMembers = function()
                    if state.secretList then
                        return Harness.secret({})
                    end
                    local ids = {}
                    for i in ipairs(state.members) do
                        ids[i] = i
                    end
                    return ids
                end,
                GetMemberInfo = function(_, i)
                    state.walked = (state.walked or 0) + 1
                    return state.members[i]
                end,
            },
            C_FriendList = {
                IsLegacyFriendSystemEnabled = function()
                    return true
                end,
                GetNumFriends = function()
                    return #state.friends
                end,
                GetFriendInfoByIndex = function(i)
                    return state.friends[i]
                end,
            },
            C_BattleNet = {
                GetFriendAccountInfo = function(i)
                    return state.accounts[i]
                end,
            },
            C_PartyInfo = { InviteUnit = note("InviteUnit") },
            ChatFrameUtil = { SendTell = note("SendTell") },
            C_Item = {
                GetItemInfoInstant = function(id)
                    return state.items[id] and id
                end,
                GetItemQualityByID = function(id)
                    return state.items[id] and state.items[id][2]
                end,
                GetItemInfo = function(id)
                    local one = state.items[id]
                    if one then
                        return one[1], nil, one[2]
                    end
                end,
                RequestLoadItemDataByID = function() end,
            },
        }
        for key, value in pairs(opts.game or {}) do
            game[key] = value
        end
        game.C_Timer = {
            NewTimer = function(seconds, fn)
                local handle = { at = T.now + seconds, fn = fn }
                function handle.Cancel()
                    handle.cancelled = true
                end
                table.insert(timers, handle)
                return handle
            end,
        }
        T.now = 1000
        local it = World.boot("Activity", "activity", { off = opts.off, set = { activity = opts.set }, game = game })
        local ledger = assert(loadfile("addons/Lustre/InfoBar/Ledger.lua")) -- IB.ItemFacts is there
        setfenv(ledger, it.env)("Lustre", it.ns)
        it.env.time = function(fields) -- of a day, as the game's own
            return fields and os.time(fields) or it.world.clock
        end
        it.state, it.A, it.S, it.timers = state, it.IB.Activity, it.IB.Activity.Sources, timers
        function it.later(seconds)
            local stop = T.now + seconds
            while true do
                it.session:flush()
                local first, at
                for i, handle in ipairs(timers) do
                    if not handle.cancelled and handle.at <= stop and (not at or handle.at < at) then
                        first, at = i, handle.at
                    end
                end
                if not first then
                    break
                end
                local handle = table.remove(timers, first)
                it.world.clock = it.world.clock + math.max(0, handle.at - T.now)
                T.now = math.max(T.now, handle.at)
                it.world.now = T.now
                handle.fn(handle)
            end
            it.world.clock = it.world.clock + stop - T.now
            T.now, it.world.now = stop, stop
            it.session:flush()
        end
        function it.read()
            it.later(60)
            it.fire("GUILD_ROSTER_UPDATE", false)
            it.later(5)
        end
        function it.lines()
            local out = {}
            for i, e in ipairs(it.A.Feed()) do
                out[i] = T.plain(it.A.Line(e))
            end
            return out
        end
        function it.hear(sender, text)
            it.fire("CHAT_MSG_ADDON", "LustreShare", "1|activity|" .. text, "GUILD", sender)
        end
        it.later(5)
        return it
    end
    return T
end
