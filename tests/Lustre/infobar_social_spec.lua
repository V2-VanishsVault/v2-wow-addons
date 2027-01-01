-- The Info Bar's Friends and Guild items (InfoBar/Items/Social.lua).
local World = dofile("tests/Lustre/infobar_world.lua")(Harness)

local ONLINE, OFFLINE, AWAY = 1, 3, 4

local function boot(id, opts)
    opts = opts or {}
    local state = {
        legacy = true,
        characters = {
            { name = "Anna", connected = true, level = 12, area = "Westfall", guid = "g1", afk = true, dnd = false },
            { name = "Bert", connected = false, level = 0, guid = "g2" },
        },
        accounts = {},
        asked = 0, -- requests for the guild's list
        walked = 0, -- members read one by one
        focused = {},
        guild = "The Guild",
        club = 7,
        ready = true,
        members = {
            { name = "Me", presence = ONLINE, level = 20, zone = "Westfall", classID = 1, isSelf = true },
            { name = "Cara", presence = AWAY, level = 30, zone = "Darkshire", classID = 1 },
            { name = "Dora", presence = OFFLINE, level = 40 },
        },
        did = {},
    }
    for key, value in pairs(opts.state or {}) do
        state[key] = value
    end
    local function note(what)
        return function(...)
            state.did[#state.did + 1] = table.concat({ what, ... }, " ")
        end
    end
    local function onlineOf(list, key)
        local n = 0
        for _, one in ipairs(list) do
            n = n + ((one[key] or one.gameAccountInfo and one.gameAccountInfo.isOnline) and 1 or 0)
        end
        return n
    end
    local it = World.boot("Social", id, {
        off = opts.off,
        set = opts.set and { [id] = opts.set },
        game = {
            WOW_PROJECT_ID = 18,
            C_FriendList = {
                IsLegacyFriendSystemEnabled = function()
                    return state.legacy
                end,
                ShowFriends = note("ShowFriends"),
                GetNumFriends = function()
                    return #state.characters
                end,
                GetNumOnlineFriends = function()
                    return onlineOf(state.characters, "connected")
                end,
                GetFriendInfoByIndex = function(i)
                    return state.characters[i]
                end,
            },
            C_BattleNet = {
                GetFriendAccountInfo = function(i)
                    return state.accounts[i]
                end,
                InviteFriend = note("InviteFriend"),
            },
            BNGetNumFriends = function()
                return #state.accounts, onlineOf(state.accounts, "none")
            end,
            BNConnected = function()
                return state.connected ~= false
            end,
            GetPlayerInfoByGUID = function()
                return "Krieger", "WARRIOR"
            end,
            C_PartyInfo = { InviteUnit = note("InviteUnit") },
            ChatFrameUtil = { SendTell = note("SendTell"), SendBNetTell = note("SendBNetTell") },
            ToggleFriendsFrame = note("ToggleFriendsFrame"),
            ToggleGuildFrame = note("ToggleGuildFrame"),
            IsInGuild = function()
                return state.guild ~= nil
            end,
            GetGuildInfo = function()
                return state.guild, "Rank", 1
            end,
            GetNumGuildMembers = opts.counted and function()
                return state.counted[1], state.counted[2]
            end or nil,
            C_GuildInfo = {
                GuildRoster = function()
                    state.asked = state.asked + 1
                end,
                GetMOTD = function()
                    return state.motd
                end,
            },
            C_ChatInfo = {
                InChatMessagingLockdown = function()
                    return state.locked == true
                end,
            },
            C_CreatureInfo = {
                GetClassInfo = function()
                    return { classFile = "WARRIOR" }
                end,
            },
            C_Club = {
                GetGuildClubId = function()
                    return state.club
                end,
                AreMembersReady = function()
                    return state.ready
                end,
                FocusMembers = function(club)
                    state.focused[#state.focused + 1] = club
                end,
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
                    state.walked = state.walked + 1
                    if state.secretMembers then
                        return Harness.secret({})
                    end
                    return state.members[i]
                end,
            },
            GuildMicroButton = opts.buttons and {} or nil,
            QuickJoinToastButton = opts.buttons and {} or nil,
        },
    })
    return state, it
end

local function account(name, game)
    game.isOnline = game.isOnline ~= false
    return { accountName = name, battleTag = name .. "#1", gameAccountInfo = game }
end

local function has(text, words)
    assert.truthy(text:find(words, 1, true), words .. " is not in\n" .. text)
end

describe("the Friends item", function()
    it("counts both lists, or only character friends", function()
        local state, it = boot("friends", {
            state = { accounts = { account("Zed", { clientProgram = "App" }), account("Yan", { isOnline = false }) } },
        })
        assert.equals("ShowFriends", state.did[1])
        assert.equals("2", it.show("friends"))
        it.IB.ItemSet("friends", "bnet", false)
        assert.equals("1", it.show("friends"))
        state.characters = {}
        assert.equals("(0)", it.show("friends"))
        state.legacy = nil
        assert.equals("(-)", it.show("friends"))
        has(it.tip("friends"), "has not sent your friends")
        assert.equals(0, #it.seen)
    end)

    it("tells who plays here, with level and zone, and who plays something else", function()
        local state, it = boot("friends", {
            state = {
                accounts = {
                    account("|Kq1|k", {
                        clientProgram = "WoW",
                        wowProjectID = 18,
                        characterName = "Emil",
                        characterLevel = 25,
                        classFilename = "WARRIOR",
                        areaName = "Duskwood",
                        gameAccountID = 99,
                    }),
                    account("Finn", {
                        clientProgram = "WoW",
                        wowProjectID = 1,
                        characterName = "Other",
                        richPresence = "Dalaran",
                    }),
                },
            },
        })
        local text = it.tip("friends")
        has(text, "Friends | 3 of 4 online")
        has(text, "Anna  12 (away) | Westfall")
        has(text, "Emil  25, |Kq1|k | Duskwood")
        has(text, "In other games")
        has(text, "Finn | Dalaran")
        assert.falsy(text:find("Bert", 1, true))
        it.IB.ItemSet("friends", "tipElsewhere", false)
        assert.falsy(it.tip("friends"):find("Finn", 1, true))
        state.connected = false
        has(it.tip("friends"), "Battle.net is not connected")
    end)

    it("whispers and invites from a menu, each friend in their own way", function()
        local state, it = boot("friends", {
            state = {
                accounts = {
                    account(
                        "Emil#",
                        { clientProgram = "WoW", wowProjectID = 18, characterName = "E", gameAccountID = 99 }
                    ),
                    account("Finn", { clientProgram = "App" }),
                },
            },
        })
        state.did = {}
        it.tip("friends")
        it.click("friends", "RightButton")
        assert.is_false(it.env.GameTooltip:IsShown())
        local menu = it.fake.menu
        assert.same({ ["1"] = "Anna", ["2"] = "Emil#", ["3"] = "Finn" }, menu.values)
        menu.pick("1")
        it.fake.menu.pick("invite")
        menu.pick("2")
        it.fake.menu.pick("invite")
        menu.pick("2")
        it.fake.menu.pick("whisper")
        menu.pick("3") -- in another game: there is nothing to invite to
        assert.same({ "InviteUnit Anna", "InviteFriend 99", "SendBNetTell Emil#", "SendBNetTell Finn" }, state.did)
        assert.equals(0, #it.seen)
    end)

    it("opens the window through the game's button, itself only without one and never in a fight", function()
        local state, it = boot("friends")
        state.did = {}
        it.click("friends", "LeftButton")
        it.session:setCombat(true)
        it.click("friends", "LeftButton")
        assert.same({ "ToggleFriendsFrame" }, state.did)
        assert.truthy(it.tip("friends"):find("Click: open your friends (after combat)", 1, true))
        local _, other = boot("friends", { buttons = true })
        assert.equals("/click QuickJoinToastButton", other.item("friends").secure().macrotext1)
    end)
end)

describe("the Guild item", function()
    it("counts who is online, away too, and lists them by level", function()
        local _, it = boot("guild", { state = { motd = "Raid at eight" } })
        assert.equals("2", it.show("guild"))
        local text = it.tip("guild")
        has(text, "The Guild | 2 online")
        has(text, "Raid at eight")
        has(text, "Cara  30 (away) | Darkshire")
        assert.truthy(text:find("Cara", 1, true) < text:find("Me  20", 1, true))
        assert.falsy(text:find("Dora", 1, true))
        assert.equals(0, #it.seen)
    end)

    it("takes the game's own count where it gives one, and walks through nobody for the bar", function()
        local state, it = boot("guild", { counted = true, state = { counted = { 3, 2 } } })
        assert.equals("2", it.show("guild"))
        it.fire("CLUB_MEMBER_PRESENCE_UPDATED", 7, 3, ONLINE)
        assert.equals(0, state.walked)
        assert.equals(nil, it.timer())
        has(it.tip("guild"), "2 of 3 online")
        assert.equals(3, state.walked)
    end)

    it("walks through the list at most every 5 seconds, and comes back for what it missed", function()
        local state, it = boot("guild")
        assert.equals(3, state.walked)
        state.members[3].presence = ONLINE
        it.fire("CLUB_MEMBER_PRESENCE_UPDATED", 7, 3, ONLINE)
        assert.equals(3, state.walked)
        local seconds, handle = it.timer()
        assert.equals(5, seconds)
        it.world.now = it.world.now + 5
        handle.fn()
        it.session:flush()
        assert.equals("3", it.show("guild"))
        assert.equals(6, state.walked)
        assert.equals(nil, it.timer())
        it.fire("CLUB_MEMBERS_UPDATED", 8) -- another community
        assert.equals(nil, it.timer())
    end)

    it("keeps the last list, dimmed, where the game hides it", function()
        local state, it = boot("guild", { state = { motd = "Hello" } })
        it.tip("guild")
        state.locked, state.motd = true, nil
        it.fire("ADDON_RESTRICTION_STATE_CHANGED", 5, 2)
        assert.equals("(2)", it.show("guild"))
        local text = it.tip("guild")
        has(text, "The game hides the list here")
        has(text, "Cara")
        has(text, "Hello")
        assert.equals(3, state.walked)
        state.locked = false
        assert.equals("2", it.show("guild"))
        assert.equals(0, #it.seen)
    end)

    it("reads nothing out of a secret list or member", function()
        for _, kind in ipairs({ "secretList", "secretMembers" }) do
            local _, it = boot("guild", { state = { [kind] = true } })
            assert.equals("(-)", it.show("guild"))
            has(it.tip("guild"), "The game hides the list")
            assert.equals(0, #it.seen)
        end
    end)

    it("has the game load the list once, and waits for it", function()
        local state, it = boot("guild", { state = { ready = false } })
        it.tip("guild")
        has(it.tip("guild"), "still loading")
        assert.same({ 7 }, state.focused)
        state.ready = true
        it.fire("CLUB_MEMBERS_UPDATED", 7)
        assert.equals("2", it.show("guild"))
    end)

    it("asks for the list at most every 15 seconds, and only when the game takes it", function()
        local state, it = boot("guild")
        assert.equals(1, state.asked)
        it.fire("GUILD_ROSTER_UPDATE", true)
        assert.equals(1, state.asked)
        it.world.now = it.world.now + 15
        it.fire("GUILD_ROSTER_UPDATE", false)
        assert.equals(1, state.asked)
        it.fire("GUILD_ROSTER_UPDATE", true)
        assert.equals(2, state.asked)
        state = boot("guild", { off = true })
        assert.equals(0, state.asked)
        assert.equals(0, state.walked)
    end)

    it("says so without a guild, or hides, and forgets the old one", function()
        local state, it = boot("guild")
        state.guild = nil
        it.fire("PLAYER_GUILD_UPDATE", "player")
        assert.equals("(No guild)", it.show("guild"))
        has(it.tip("guild"), "in no guild")
        it.click("guild", "RightButton")
        assert.equals(nil, it.fake.menu)
        it.IB.ItemSet("guild", "alone", false)
        assert.equals("", it.show("guild"))
    end)

    it("offers everyone but you in its menu", function()
        local state, it = boot("guild")
        state.did = {}
        it.click("guild", "RightButton")
        assert.same({ ["1"] = "Cara" }, it.fake.menu.values)
        it.fake.menu.pick("1")
        it.fake.menu.pick("whisper")
        assert.same({ "SendTell Cara" }, state.did)
    end)
end)
