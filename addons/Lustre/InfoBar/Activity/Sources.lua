-- What the game itself tells the Info Bar's Activity item: level-ups, joins and leaves, by comparing the guild's list
-- with the last whole one; level-ups of friends; the guild news and the achievement messages.
--
-- The list can lie by leaving out: it is hidden in dungeons, raids, boss fights and PvP matches, and half there while
-- it loads. So
--   - the first list ever read makes no entries, it is only kept;
--   - only a whole list counts for joins and leaves: we are in it, every member has a name, and it is as long as the
--     game's own count;
--   - who is missing must still be missing half a minute later, and half an hour later when many are missing at once;
--   - more than a few changes of one kind in one reading become one line.
--
--   S.Start(), S.Stop()
--   S.Event(event, ...)    the item hands every event on
--   S.State()              nil when all is up to date, else why not, in words
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar
local A = IB.Activity
local S = {}
A.Sources = S

local plain, number = A.Plain, A.Number

local READ_AGAIN = 20 -- seconds between two walks through the guild: one table for each member
local ASK_AGAIN = 300 -- how often we ask for a new list
local STILL_GONE, MANY_GONE = 30, 1800 -- how long someone must be missing to have left
local A_FEW = 5 -- more changes than this in one reading are one line
local LONG_AGO = 1800 -- a longer gap than this: it happened while we did not look
local TOP_LEVEL = 200
local DAY = 86400
local MOST_NEWS = 20 -- guild news of one reading: after days away there can be hundreds
local FRIENDS, FRIEND_DAYS = 400, 90

local state -- "hidden", "loading", "partial" or nil
local have, all -- members we got, and members there are
local gone = {} -- id -> GetTime() when a member was first missing
local club -- whose list that is
local inGuild = {} -- id -> true, of the last reading: a friend in the guild is told of once
local focused, lastRead
local timer, due, ticker
local readSoon

-- ---------------------------------------------------------------------------------------------
-- The guild
-- ---------------------------------------------------------------------------------------------

local function classToken(id)
    id = number(id, 1, 100)
    local info = id and C_CreatureInfo.GetClassInfo(id)
    return info and plain(info.classFile) or nil
end

-- The changes of one kind in one reading: { { who, c, v, away } }.
local function tell(book, kind, list, away)
    if #list > A_FEW then
        table.sort(list, function(a, b)
            return a.who < b.who
        end)
        local names, allAway = {}, true
        for i, one in ipairs(list) do
            if i <= 10 then
                names[i] = A.Name(one.who) .. (one.v and " " .. one.v or "")
            end
            allAway = allAway and one.away
        end
        away = away or allAway or nil
        A.Add(book, { k = "many", of = kind, n = #list, names = names, away = away })
        return
    end
    for _, one in ipairs(list) do
        A.Add(book, { k = kind, who = one.who, c = one.c, v = one.v, away = away or one.away })
    end
end

-- Every member by id, and whether that is all of them; nil when the game hides any of it.
local function walk(id)
    local ids = C_Club.GetClubMembers(id)
    if issecretvalue(ids) or type(ids) ~= "table" then
        return nil
    end
    local members, n, whole = {}, 0, true
    local me, found = A.MyId(), false
    for _, one in ipairs(ids) do
        local info = not issecretvalue(one) and C_Club.GetMemberInfo(id, one)
        -- The restriction can begin between two calls, and may hide the table or what is in it.
        if issecretvalue(info) or issecretvalue(one) then
            return nil
        elseif info then
            if issecretvalue(info.name) or issecretvalue(info.guid) or issecretvalue(info.level) then
                return nil
            end
            local name = A.Full(info.name)
            if name and type(info.guid) == "string" then
                members[info.guid] =
                    { n = name, l = number(info.level, 0, TOP_LEVEL) or 0, c = classToken(info.classID) }
                n = n + 1
                found = found or info.guid == me
            else
                whole = false
            end
        else
            whole = false
        end
    end
    local count
    if type(GetNumGuildMembers) == "function" then -- in no docs
        count = number((GetNumGuildMembers()), 1, 1e5)
    end
    return members, n, whole and found and not (count and n < count), count
end

-- Answers true while somebody is missing and we have to look again.
local function compare(book, members, n, whole)
    local now = time()
    local away = book.read ~= nil and now - book.read > LONG_AGO or nil
    local ups, joins, leaves = {}, {}, {}
    local known, missing = 0, {}
    for id, old in pairs(book.people) do
        local one = members[id]
        known = known + 1
        if not one then
            missing[#missing + 1] = id
        else
            gone[id] = nil
            if old.l > 0 and one.l > old.l then
                ups[#ups + 1] = { who = one.n, c = one.c, v = one.l }
            end
            old.n, old.c = one.n, one.c or old.c
            old.l = one.l > 0 and one.l or old.l
        end
    end
    if whole then
        for id, one in pairs(members) do
            if not book.people[id] then
                book.people[id] = one
                if book.read then
                    joins[#joins + 1] = { who = one.n, c = one.c }
                end
            end
        end
    end
    local again = false
    if whole and book.read then
        local wait = #missing > A_FEW and #missing > known / 4 and MANY_GONE or STILL_GONE
        for _, id in ipairs(missing) do
            gone[id] = gone[id] or GetTime()
            if GetTime() - gone[id] >= wait then
                local old = book.people[id]
                leaves[#leaves + 1] = { who = old.n, c = old.c }
                book.people[id], gone[id] = nil, nil
            else
                again = true
            end
        end
    end
    if whole then
        book.read = now
    end
    tell(book, "level", ups, away)
    tell(book, "join", joins, away)
    tell(book, "leave", leaves, away)
    have = n
    return again
end

local function readGuild()
    local id = IsInGuild() and plain(C_Club.GetGuildClubId()) or nil
    if not id then
        state = IsInGuild() and "loading" or nil
        if not IsInGuild() then
            club, inGuild, gone = nil, {}, {}
            A.Guild(nil)
        end
        return
    end
    if club ~= id then
        club, inGuild, gone, have, all = id, {}, {}, nil, nil
    end
    -- In no docs; Blizzard's tabard window asks it.
    local book = A.Guild(id, type(GetGuildInfo) == "function" and plain((GetGuildInfo("player"))) or nil)
    if plain(C_ChatInfo.InChatMessagingLockdown()) ~= false then
        state = "hidden"
        return
    elseif not C_Club.AreMembersReady(id) then
        state = "loading"
        if focused ~= id then
            focused = id
            C_Club.FocusMembers(id) -- the game loads them; CLUB_MEMBERS_UPDATED says when
        end
        return
    end
    lastRead, focused = GetTime(), nil -- another window may let go of them: then we ask again
    local members, n, whole, count = walk(id)
    if not members then
        state = "hidden"
        return
    end
    inGuild, all = {}, count
    for one in pairs(members) do
        inGuild[one] = true
    end
    state = not whole and "partial" or nil
    if compare(book, members, n, whole) then
        readSoon(STILL_GONE + 5)
    end
end

-- ---------------------------------------------------------------------------------------------
-- Friends
-- ---------------------------------------------------------------------------------------------

local function friend(book, ups, id, name, level, token)
    name, level = A.Full(name), number(level, 1, TOP_LEVEL)
    if type(plain(id)) ~= "string" or not name or not level then
        return
    end
    local old = book.people[id]
    if old and level > old.l and old.l > 0 and not inGuild[id] then
        -- Not seen for a while: it was reached at some time in between.
        ups[#ups + 1] = { who = name, c = token, v = level, away = old.t and time() - old.t > LONG_AGO or nil }
    end
    book.people[id] = { n = name, l = level, c = token or old and old.c, t = time() }
end

-- Whom we have not seen for long goes, then the oldest.
local function tidy(book)
    local list, oldest = {}, time() - FRIEND_DAYS * 86400
    for id, one in pairs(book.people) do
        list[#list + 1] = { id, one.t or 0 }
    end
    table.sort(list, function(a, b)
        return a[2] > b[2]
    end)
    for i, one in ipairs(list) do
        if i > FRIENDS or one[2] < oldest then
            book.people[one[1]] = nil
        end
    end
end

local function readFriends()
    if not IB.ItemGet("activity", "friends") then
        return
    end
    local book, ups = A.Friends(), {}
    if plain(C_FriendList.IsLegacyFriendSystemEnabled()) == true then
        for i = 1, number(C_FriendList.GetNumFriends(), 0, 1000) or 0 do
            local info = plain(C_FriendList.GetFriendInfoByIndex(i))
            local id = info and plain(info.connected) == true and plain(info.guid)
            if id then
                friend(book, ups, id, info.name, info.level, plain((select(2, GetPlayerInfoByGUID(id)))))
            end
        end
    end
    -- In no docs, but Blizzard's friends window asks it. Only the character is read, never the account's name.
    local accounts = type(BNGetNumFriends) == "function" and number((BNGetNumFriends()), 0, 1000) or 0
    for i = 1, accounts do
        local info = plain(C_BattleNet.GetFriendAccountInfo(i))
        local game = info and plain(info.gameAccountInfo)
        if
            game
            and plain(game.isOnline) == true
            and plain(game.clientProgram) == "WoW"
            and plain(game.wowProjectID) == WOW_PROJECT_ID
        then
            local name, realm = plain(game.characterName), plain(game.realmName)
            if type(name) == "string" and type(realm) == "string" and realm ~= "" then
                name = name .. "-" .. string.gsub(realm, "[%s%-]", "")
            end
            friend(book, ups, game.playerGuid, name, game.characterLevel, plain(game.classFilename))
        end
    end
    tell(book, "level", ups)
end

-- ---------------------------------------------------------------------------------------------
-- Guild news and achievements. Nobody knows yet whether Forever fills them.
-- ---------------------------------------------------------------------------------------------

-- Blizzard's numbers (GuildUtil.lua) for what it tells of a member.
local NEWS = { [1] = "achievement", [3] = "loot", [4] = "craft", [8] = "loot" }

local function theirClass(book, who)
    for _, one in pairs(book.people) do
        if one.n == who then
            return one.c
        end
    end
end

local function itemOf(text)
    text = plain(text)
    return type(text) == "string" and number(tonumber(string.match(text, "item:(%d+)")), 1, 1e7) or nil
end
S.ItemOf = itemOf

-- When a piece of news happened. The game tells only the day, from 0 on as its month; which years it counts is in no
-- docs, so it is the last such day. nil without a day.
local function newsTime(info)
    local month, day, now = number(info.month, 0, 11), number(info.day, 0, 30), time()
    if not month or not day then
        return nil
    end
    local year = tonumber(date("%Y", now))
    local at = time({ year = year, month = month + 1, day = day + 1, hour = 12 })
    if at > now + 2 * DAY then -- the realm may be a day ahead of the player's clock
        at = time({ year = year - 1, month = month + 1, day = day + 1, hour = 12 })
    end
    return A.DayOf(at) == A.DayOf(now) and now or math.min(at, now)
end

local function readNews()
    if not club or type(GetNumGuildNews) ~= "function" or state == "hidden" then
        return
    end
    local book, now, any = A.Guild(club), {}, false
    local first = book.newsRead == nil
    local away = not first and time() - book.newsRead > LONG_AGO or nil
    -- News from before the last reading is no news: the game had not sent its item yet. A day more, because the days
    -- are those of the realm.
    local since = not first and A.DayOf(book.newsRead - DAY)
    local new = {}
    for i = 1, math.min(200, number(GetNumGuildNews(), 0, 1e5) or 0) do
        local info = plain(C_GuildInfo.GetGuildNewsInfo(i))
        local kind = info and NEWS[plain(info.newsType)]
        local who = kind and A.Full(info.whoText)
        local id
        if kind == "achievement" then
            id = number(info.newsDataID, 1, 1e7)
        elseif kind then
            id = itemOf(info.whatText)
        end
        local at = who and id and newsTime(info)
        if at then
            any = true
            local key = string.format("%s:%s:%d:%s-%s", kind, who, id, info.month, info.day)
            now[key] = true
            if not first and not book.news[key] and A.DayOf(at) >= since and #new < MOST_NEWS then
                new[#new + 1] = { k = kind, who = who, v = id, at = at, away = away, news = true }
            end
        end
    end
    for i = #new, 1, -1 do -- the game has the newest first
        new[i].c = theirClass(book, new[i].who)
        A.Add(book, new[i], away)
    end
    if any then -- an empty list may be one that has not come yet
        book.news, book.newsRead = now, time()
    end
end

local function heardAchievement(text, sender, id)
    text = plain(text)
    local v = type(text) == "string" and number(tonumber(string.match(text, "|Hachievement:(%d+)")), 1, 1e7)
    local who = A.Full(sender)
    if not v or not who then
        return
    end
    id = plain(id)
    local guild, friends = club and A.Guild(club), A.Friends()
    for _, book in ipairs({ guild or friends, friends }) do
        for one, person in pairs(book.people) do
            if one == id or person.n == who then
                A.Add(book, { k = "achievement", who = person.n, c = person.c, v = v })
                return
            end
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- When it is read
-- ---------------------------------------------------------------------------------------------

local function read()
    readGuild()
    readFriends()
    IB.Refresh("activity") -- also when only the state changed
end

--- Reads after so many seconds, or a little later when the last time was just now. Many calls are one reading.
function readSoon(seconds)
    local at = GetTime() + seconds
    if lastRead then
        at = math.max(at, lastRead + READ_AGAIN)
    end
    if timer then
        if due <= at then
            return
        end
        timer:Cancel()
    end
    due = at
    timer = C_Timer.NewTimer(math.max(0.1, at - GetTime()), function()
        timer = nil
        A.Safely(read)
    end)
end

local function ask()
    if IsInGuild() then
        C_GuildInfo.GuildRoster()
        if type(QueryGuildNews) == "function" then
            QueryGuildNews()
        end
    end
    readSoon(3)
end

--- Calls fn. After an error the item goes off the bar until a reload, as with any item.
function A.Safely(fn, ...)
    if not ns.Try(fn, ...) then
        IB.BreakItem("activity")
    end
end

function S.Start()
    tidy(A.Friends())
    if IsInGuild() then
        A.Guild(plain(C_Club.GetGuildClubId())) -- what we had, until the list is there
    end
    ask()
    ticker = C_Timer.NewTicker(ASK_AGAIN, function()
        A.Safely(ask)
    end)
end

function S.Stop()
    if timer then
        timer:Cancel()
        timer = nil
    end
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
    gone, state, focused, lastRead = {}, nil, nil, nil
end

local FRIENDS_CHANGED = { FRIENDLIST_UPDATE = true, BN_FRIEND_INFO_CHANGED = true }

function S.Event(event, ...)
    if event == "GUILD_NEWS_UPDATE" then
        readNews()
    elseif event == "CHAT_MSG_GUILD_ACHIEVEMENT" or event == "CHAT_MSG_ACHIEVEMENT" then
        local text, sender = ...
        heardAchievement(text, sender, (select(12, ...)))
    elseif event == "PLAYER_GUILD_UPDATE" then
        local unit = plain((...))
        if unit == nil or unit == "player" then -- it comes for others near us too
            ask()
        end
    elseif event == "INITIAL_CLUBS_LOADED" then
        ask()
    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
        readSoon(2)
    elseif event == "GUILD_ROSTER_UPDATE" or FRIENDS_CHANGED[event] then
        readSoon(2)
    elseif string.find(event, "^CLUB_MEMBER") then
        local id = plain((...))
        if not club or id == nil or id == club then -- else another community
            readSoon(2)
        end
    end
end

local WHY = {
    hidden = "The game hides the guild list in dungeons, raids, boss fights and PvP matches. This is what was known "
        .. "before.",
    loading = "The game is still loading the guild list.",
}

function S.State()
    if state == "partial" then
        return all and have and string.format("The game has sent %d of %d guild members so far.", have, all)
            or "The game has sent only a part of the guild list so far."
    end
    return WHY[state]
end
