-- Two Info Bar items (docs/plan/info-bar.md): friends and guild members who are online.
--
-- Friends come from two lists, the character friends and Battle.net. Battle.net names may be codes the game turns into
-- a name only when it draws them, so they are shown and handed on, never sorted by or saved.
--
-- The game hides the guild's list from AddOns in dungeons, raids, boss fights and PvP matches: every value is secret
-- there, also who is online. So the last list that could be read stays, dimmed, and the tooltip says so.
local _, ns = ...
if not ns.me then
    return
end

local IB, API = ns.InfoBar, ns.API

local ASK_AGAIN = 15 -- seconds between two requests for the guild's list
local READ_AGAIN = 5 -- seconds between two walks through it: one table for each member
local LONGEST = 20 -- rows of a list in a tooltip

local function plain(value)
    if not issecretvalue(value) then
        return value
    end
end

local function number(value)
    value = plain(value)
    return type(value) == "number" and value or nil
end

local function text(value)
    value = plain(value)
    return type(value) == "string" and value ~= "" and value or nil
end

local function classColor(token)
    if not token then
        return nil
    end
    local r, g, b = API.ClassColor(token)
    return r and { r, g, b } or nil
end

local function away(isAway, isBusy)
    return plain(isBusy) and " (busy)" or plain(isAway) and " (away)" or ""
end

local function withLevel(name, level)
    level = number(level)
    return level and level > 0 and string.format("%s  %d", name, level) or name
end

-- "Click" on a name: whom, then what. Each person has label, whisper() and maybe invite().
local function peopleMenu(frame, people)
    local keys, words = {}, {}
    for i, person in ipairs(people) do
        local key = tostring(i)
        keys[i], words[key] = key, person.label
    end
    if not keys[1] then
        return
    end
    IB.Tip.Hide(frame) -- it would lie over the menu
    API.Menu(frame, keys, words, nil, function(key)
        local person = people[tonumber(key)]
        if not person.invite then
            person.whisper()
            return
        end
        API.Menu(
            frame,
            { "whisper", "invite" },
            { whisper = "Whisper", invite = "Invite to group" },
            nil,
            function(what)
                person[what]()
            end,
            160
        )
    end, 200)
end

-- A window opened by a click on the game's own button has none of our code in it.
local function press(name)
    return type(_G[name]) == "table" and { type1 = "macro", macrotext1 = "/click " .. name } or nil
end

-- ---------------------------------------------------------------------------------------------
-- Friends
-- ---------------------------------------------------------------------------------------------

-- Whether the character friends' list is there. The game answers nothing until it has loaded.
local function hasList()
    return C_FriendList.IsLegacyFriendSystemEnabled() == true
end

-- Online and all, over both lists; nil while neither is ready.
local function countFriends(get)
    local online, all, known = 0, 0, false
    if hasList() then
        local on, of = number(C_FriendList.GetNumOnlineFriends()), number(C_FriendList.GetNumFriends())
        if on and of then
            online, all, known = online + on, all + of, true
        end
    end
    -- In no docs, but Blizzard's friends window asks it.
    if get("bnet") and type(BNGetNumFriends) == "function" then
        local of, on = BNGetNumFriends()
        of, on = number(of), number(on)
        if on and of then
            online, all, known = online + on, all + of, true
        end
    end
    if known then
        return online, all
    end
end

-- By level, the highest first, then by name. No Battle.net name goes in here.
local function sortPeople(people)
    table.sort(people, function(a, b)
        if a.level ~= b.level then
            return a.level > b.level
        elseif a.sort ~= b.sort then
            return a.sort < b.sort
        end
        return a.index < b.index
    end)
    return people
end

local function invites(name)
    return function()
        C_PartyInfo.InviteUnit(name)
    end
end

local function characterFriends()
    local out = {}
    for i = 1, hasList() and number(C_FriendList.GetNumFriends()) or 0 do
        local info = C_FriendList.GetFriendInfoByIndex(i)
        local name = info and info.connected and text(info.name)
        if name then
            local guid, token = plain(info.guid), nil
            if guid then
                token = select(2, GetPlayerInfoByGUID(guid))
            end
            out[#out + 1] = {
                index = i,
                sort = name,
                level = number(info.level) or 0,
                label = name,
                left = withLevel(name, info.level) .. away(info.afk, info.dnd),
                right = text(info.area),
                color = classColor(plain(token)),
                whisper = function()
                    ChatFrameUtil.SendTell(name)
                end,
                invite = invites(name),
            }
        end
    end
    return sortPeople(out)
end

-- Battle.net friends: those in this game, and the others.
local function accountFriends()
    local here, elsewhere = {}, {}
    local all = type(BNGetNumFriends) == "function" and number((BNGetNumFriends())) or 0
    for i = 1, all do
        local info = C_BattleNet.GetFriendAccountInfo(i)
        local game = info and info.gameAccountInfo
        local account = info and text(info.accountName)
        if account and game and game.isOnline then
            local person = {
                index = i,
                sort = text(game.characterName) or text(info.battleTag) or "",
                level = 0,
                label = account,
                whisper = function()
                    ChatFrameUtil.SendBNetTell(account)
                end,
            }
            local state = away(info.isAFK or game.isGameAFK, info.isDND or game.isGameBusy)
            local name = text(game.characterName)
            if game.clientProgram == "WoW" and game.wowProjectID == WOW_PROJECT_ID and name then
                person.level = number(game.characterLevel) or 0
                person.left = withLevel(name, game.characterLevel) .. ", " .. account .. state
                person.right = text(game.areaName) or text(game.richPresence)
                person.color = classColor(text(game.classFilename))
                local id = number(game.gameAccountID)
                if id then
                    person.invite = function()
                        C_BattleNet.InviteFriend(id)
                    end
                end
                here[#here + 1] = person
            else
                person.left = account .. state
                person.right = text(game.richPresence)
                elsewhere[#elsewhere + 1] = person
            end
        end
    end
    return sortPeople(here), sortPeople(elsewhere)
end

local function toggle(key, label, desc)
    return { type = "toggle", key = key, label = label, desc = desc, default = true }
end

IB.Register({
    id = "friends",
    name = "Friends",
    label = "Friends",
    icon = "friends",
    events = {
        "FRIENDLIST_UPDATE",
        "LEGACY_FRIEND_SYSTEM_STATUS_UPDATED",
        "BN_FRIEND_INFO_CHANGED",
        "BN_FRIEND_ACCOUNT_ONLINE",
        "BN_FRIEND_ACCOUNT_OFFLINE",
        "BN_FRIEND_LIST_SIZE_CHANGED",
        "BN_CONNECTED",
        "BN_DISCONNECTED",
        "PLAYER_ENTERING_WORLD",
    },
    start = function()
        if hasList() then
            C_FriendList.ShowFriends() -- asks the server; FRIENDLIST_UPDATE brings the answer
        end
    end,
    defaults = { bnet = true, tipElsewhere = true },
    options = function()
        return {
            toggle("bnet", "Battle.net friends", "Counts and lists them too, not only character friends."),
            toggle("tipElsewhere", "Tooltip: friends in other games"),
        }
    end,
    cells = function(get)
        local online = countFriends(get)
        return { { text = online and tostring(online) or "-", dim = not online or online == 0 } }
    end,
    tip = function(tip, get)
        local online, all = countFriends(get)
        tip:Title("Friends", online and string.format("%d of %d online", online, all) or nil)
        local characters = characterFriends()
        if characters[1] then
            tip:Head("Character friends")
            tip:List(characters, LONGEST)
        end
        if get("bnet") then
            local here, elsewhere = accountFriends()
            if here[1] then
                tip:Head("Battle.net friends in this game")
                tip:List(here, LONGEST)
            end
            if elsewhere[1] and get("tipElsewhere") then
                tip:Head("In other games")
                tip:List(elsewhere, LONGEST)
            end
            if type(BNConnected) == "function" and BNConnected() == false then
                tip:Text("Battle.net is not connected.", "WARN")
            end
        end
        if not online then
            tip:Text("The game has not sent your friends yet.", "OFF")
        elseif online == 0 then
            tip:Text("Nobody is online.")
        end
        if not InCombatLockdown() then
            tip:Click("Click: open your friends")
        end
        if online and online > 0 then
            tip:Click("Right-click: whisper or invite")
        end
    end,
    secure = function()
        return press("QuickJoinToastButton")
    end,
    click = function(button, frame)
        if button == "RightButton" then
            local people = characterFriends()
            if IB.ItemGet("friends", "bnet") then
                local here, elsewhere = accountFriends()
                for _, list in ipairs({ here, elsewhere }) do
                    for _, person in ipairs(list) do
                        people[#people + 1] = person
                    end
                end
            end
            peopleMenu(frame, people)
        elseif not press("QuickJoinToastButton") and not InCombatLockdown() then
            ToggleFriendsFrame()
        end
    end,
})

-- ---------------------------------------------------------------------------------------------
-- Guild
-- ---------------------------------------------------------------------------------------------

local HERE, AWAY, BUSY = 1, 4, 5 -- Enum.ClubMemberPresence: Online, Away, Busy
local ONLINE = { [HERE] = true, [AWAY] = true, [BUSY] = true }

-- What was read last: club = whose it is, members = those online, time = when, stale = something changed since,
-- hidden = the game would not say it again.
local roster = { stale = true }
local message -- the guild's message of the day, the last one we could read
local lastAsked, focused = nil, nil
local walks = false -- true while the count on the bar comes from our own walk through the list

local function forgetGuild()
    roster, message, focused = { stale = true }, nil, nil
end

local function askForRoster()
    local now = GetTime()
    if not lastAsked or now - lastAsked >= ASK_AGAIN then
        lastAsked = now
        C_GuildInfo.GuildRoster()
    end
end

local function member(info, id, index)
    local name = text(info.name)
    if not name then
        return nil
    end
    local class = number(info.classID)
    class = class and C_CreatureInfo.GetClassInfo(class)
    local code = string.sub(name, 1, 2) == "|K" -- a name only the game can read
    local person = {
        id = id,
        index = index,
        sort = code and "" or name,
        level = number(info.level) or 0,
        label = name,
        left = withLevel(name, info.level) .. away(info.presence == AWAY, info.presence == BUSY),
        right = text(info.zone),
        color = classColor(class and class.classFile),
    }
    if not info.isSelf then
        person.whisper = function()
            ChatFrameUtil.SendTell(name)
        end
        person.invite = invites(name)
    end
    return person
end

-- Walks through the guild's list. Leaves what we had where the game hides it or has not loaded it.
local function readRoster()
    local club = plain(C_Club.GetGuildClubId())
    if not club then
        return
    elseif roster.club ~= club then
        forgetGuild()
        roster.club = club
    end
    roster.hidden = plain(C_ChatInfo.InChatMessagingLockdown()) ~= false
    if roster.hidden then
        return
    end
    local now = GetTime()
    if not roster.stale or roster.time and now - roster.time < READ_AGAIN then
        return
    end
    if not C_Club.AreMembersReady(club) then
        if focused ~= club then
            focused = club
            C_Club.FocusMembers(club) -- the game loads them; CLUB_MEMBERS_UPDATED says when
        end
        return
    end
    local ids = C_Club.GetClubMembers(club)
    if issecretvalue(ids) or type(ids) ~= "table" then
        roster.hidden = true
        return
    end
    local members = {}
    for i, id in ipairs(ids) do
        local info = C_Club.GetMemberInfo(club, id)
        -- The restriction can begin between two calls, and may hide the table or what is in it.
        if issecretvalue(info) or info and issecretvalue(info.presence) then
            roster.hidden = true
            return
        end
        if info and ONLINE[info.presence] then
            members[#members + 1] = member(info, id, i)
        end
    end
    roster.members, roster.time, roster.stale = sortPeople(members), now, false
end

-- Members online and all, and whether that is an old count. GetNumGuildMembers is in no docs; without its answer the
-- list is counted.
local function countGuild()
    local all, online
    if type(GetNumGuildMembers) == "function" then
        all, online = GetNumGuildMembers()
        all, online = number(all), number(online)
    end
    walks = not (all and all > 0 and online)
    if not walks then
        return online, all, false
    end
    readRoster()
    if roster.members then
        return #roster.members, all and all > 0 and all or nil, roster.hidden
    end
end

local function readMessage()
    -- It answers nothing while the game restricts AddOns.
    message = text(C_GuildInfo.GetMOTD()) or message
    return message
end

IB.Register({
    id = "guild",
    name = "Guild",
    label = "Guild",
    icon = "guild",
    events = {
        "PLAYER_GUILD_UPDATE",
        "GUILD_ROSTER_UPDATE",
        "INITIAL_CLUBS_LOADED",
        "CLUB_MEMBERS_UPDATED",
        "CLUB_MEMBER_ADDED",
        "CLUB_MEMBER_REMOVED",
        "CLUB_MEMBER_UPDATED",
        "CLUB_MEMBER_PRESENCE_UPDATED",
        "PLAYER_ENTERING_WORLD",
        "ADDON_RESTRICTION_STATE_CHANGED",
    },
    event = function(event, first)
        if not IsInGuild() then
            forgetGuild()
        elseif event == "GUILD_ROSTER_UPDATE" then
            roster.stale = true
            if plain(first) == true then
                askForRoster()
            end
        elseif string.find(event, "^CLUB_") then
            local club = plain(first)
            if roster.club and club ~= nil and club ~= roster.club then
                return false -- another community
            end
            roster.stale = true
        elseif event == "PLAYER_GUILD_UPDATE" or event == "INITIAL_CLUBS_LOADED" then
            roster.stale = true
            askForRoster()
        end
    end,
    -- A walk through the list may come too soon after the last one: then this brings the next.
    every = function()
        return walks and roster.stale and roster.time and not roster.hidden and READ_AGAIN or nil
    end,
    start = function()
        roster.stale = true
        if IsInGuild() then
            askForRoster()
        end
    end,
    defaults = { alone = true, tipMessage = true, tipMembers = true },
    options = function()
        return {
            toggle("alone", "Show without a guild"),
            toggle("tipMessage", "Tooltip: message of the day"),
            toggle("tipMembers", "Tooltip: who is online"),
        }
    end,
    cells = function(get)
        if not IsInGuild() then
            return get("alone") and { { text = "No guild", dim = true } } or nil
        end
        local online, _, old = countGuild()
        return { { text = online and tostring(online) or "-", dim = not online or old } }
    end,
    tip = function(tip, get)
        if not IsInGuild() then
            tip:Title("Guild")
            tip:Text("You are in no guild.")
            return
        end
        readRoster()
        local online, all = countGuild()
        local value = online and (all and string.format("%d of %d online", online, all) or online .. " online") or nil
        -- In no docs; Blizzard's tabard window asks it.
        tip:Title(type(GetGuildInfo) == "function" and text((GetGuildInfo("player"))) or "Guild", value)
        local words = get("tipMessage") and readMessage()
        if words then
            tip:Head("Message of the day")
            tip:Text(words, "TEXT")
        end
        if get("tipMembers") then
            tip:Head("Online")
            if roster.members then
                tip:List(roster.members, LONGEST)
            end
            if roster.hidden then
                tip:Text(
                    roster.members and "The game hides the list here. This is the last one before that."
                        or "The game hides the list in dungeons, raids and PvP matches.",
                    "WARN"
                )
            elseif not roster.members then
                tip:Text("The game is still loading the list.", "OFF")
            end
        end
        if not InCombatLockdown() then
            tip:Click("Click: open your guild")
        end
        if roster.members and roster.members[1] then
            tip:Click("Right-click: whisper or invite")
        end
    end,
    secure = function()
        return IsInGuild() and press("GuildMicroButton") or nil
    end,
    click = function(button, frame)
        if button == "RightButton" then
            local others = {}
            for _, person in ipairs(roster.members or {}) do
                if person.whisper then
                    others[#others + 1] = person
                end
            end
            peopleMenu(frame, others)
        elseif not press("GuildMicroButton") and not InCombatLockdown() then
            ToggleGuildFrame()
        end
    end,
})
