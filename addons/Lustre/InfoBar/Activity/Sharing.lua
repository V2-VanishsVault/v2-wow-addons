-- The Info Bar's Activity item: what members of the guild tell each other through Lustre (Share.lua), because the game
-- does not. Off until the player turns "share" on, and then one switch for each kind.
--
-- One message, kind "activity", to the guild alone. Its fields:
--   loot;<minutes ago>;<item id>;<how many>
--   craft;<minutes ago>;<item id>;<how many>
--   quests;<minutes ago>;<finished that day>
--   boss;<minutes ago>;<dungeon's map id, or 0>;<bosses beaten>;<1 = cleared>;<name of the last boss, may be empty>
--
-- The game takes no messages in dungeons and raids, so what happened there is kept, saved too, and goes out after.
--
--   Sharing.Start(), Sharing.Stop(), Sharing.Event(event, ...)
--   Sharing.Waiting()      how many of our own wait to be sent
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar
local A = IB.Activity
local Sharing = {}
A.Sharing = Sharing

local plain, number = A.Plain, A.Number

local KIND, WHERE = "activity", "GUILD"
local RARE = 3 -- Enum.ItemQuality.Rare: anything below is not told of
local SOON = 60 -- seconds loot and crafted items wait, so that many of one become one message
local QUESTS = 600 -- and finished quests
local MOST, TOO_OLD = 20, 86400 -- what waits: how many, and seconds until it is not worth telling
local RUN = 3 * 3600 -- a dungeon entered again within this time is the same visit
local A_DAY = 1440 -- minutes: older news is not taken
local LIMIT, SPAN = 20, 600 -- messages of one sender in so many seconds

local SWITCH = { loot = "shareLoot", craft = "shareCraft", quests = "shareQuests" }

local function get(key)
    return IB.ItemGet("activity", key)
end

-- ---------------------------------------------------------------------------------------------
-- What waits, saved for each character: out = { { what, at, ready, v, n, t, done, g = the guild it is for } },
-- quests = { day, n },
-- run = { map, at, n, t, done, told, beaten = { [encounter] = true } }
-- ---------------------------------------------------------------------------------------------

local function waiting(saved)
    if type(saved) ~= "table" or not (SWITCH[saved.what] or saved.what == "boss") then
        return nil
    end
    local out = {
        what = saved.what,
        at = number(saved.at, 0, 2 ^ 40),
        ready = 0,
        v = number(saved.v, 0, 1e7) or 0,
        n = number(saved.n, 0, 200) or 1,
        t = A.Clean(saved.t, 60),
        done = saved.done == true or nil,
        g = type(saved.g) == "string" and saved.g or nil,
    }
    return out.at and out or nil
end

local checked, whose
local function mine()
    local all, id = A.Shelf().mine, A.MyId()
    if checked and checked == all[id] and whose == id then
        return checked
    end
    local saved = type(all[id]) == "table" and all[id] or {}
    local out = { out = {}, quests = { day = "", n = 0 } }
    for _, one in ipairs(type(saved.out) == "table" and saved.out or {}) do
        if #out.out < MOST then
            out.out[#out.out + 1] = waiting(one)
        end
    end
    if type(saved.quests) == "table" and type(saved.quests.day) == "string" then
        out.quests = { day = saved.quests.day, n = number(saved.quests.n, 0, 200) or 0 }
    end
    local run = saved.run
    if type(run) == "table" and number(run.map, 1, 1e5) and number(run.at, 0, 2 ^ 40) then
        out.run = {
            map = run.map,
            at = run.at,
            n = 0,
            t = A.Clean(run.t, 60),
            done = run.done == true or nil,
            told = run.told == true or nil,
            beaten = {},
        }
        for boss in pairs(type(run.beaten) == "table" and run.beaten or {}) do
            if number(boss, 1, 1e6) then
                out.run.beaten[boss] = true
                out.run.n = out.run.n + 1
            end
        end
    end
    all[id], checked, whose = out, out, id
    return out
end

function Sharing.Waiting()
    return #mine().out
end

-- ---------------------------------------------------------------------------------------------
-- Telling
-- ---------------------------------------------------------------------------------------------

local running, timer, flush = false, nil, nil

-- What a waiting one would say now, or nil when its switch is off.
local function words(one)
    local ago = math.max(0, math.min(A_DAY, math.floor((time() - one.at) / 60)))
    if one.what ~= "boss" then
        if not get(SWITCH[one.what]) then
            return nil
        elseif one.what == "quests" then
            return string.format("quests;%d;%d", ago, one.n)
        end
        return string.format("%s;%d;%d;%d", one.what, ago, one.v, one.n)
    end
    local done = one.done and get("shareDungeons")
    if not done and not (get("shareBosses") and one.n > 0) then
        return nil
    end
    -- Without the switch for bosses, a cleared dungeon goes out alone.
    local bosses = get("shareBosses")
    return string.format(
        "boss;%d;%d;%d;%d;%s",
        ago,
        one.v,
        bosses and one.n or 0,
        done and 1 or 0,
        bosses and one.t or ""
    )
end

-- The guild we are in, as text, or nil while the game does not tell.
local function ourGuild()
    local id = plain(C_Club.GetGuildClubId())
    return id and tostring(id) or nil
end

local function wake(seconds)
    if timer then
        timer:Cancel()
    end
    timer = C_Timer.NewTimer(math.max(1, seconds), function()
        timer = nil
        A.Safely(flush)
    end)
end

function flush()
    if not running or not get("share") then
        return
    end
    local out, now, nextOne = mine().out, time(), nil
    local here = ourGuild()
    local i = 1
    while out[i] do
        local one = out[i]
        if now - one.at > TOO_OLD or here and one.g and one.g ~= here then
            table.remove(out, i) -- too old, or done for a guild we have left
        elseif one.ready > now then
            nextOne = math.min(nextOne or one.ready, one.ready)
            i = i + 1
        else
            local text = words(one)
            local function may()
                return running and get("share") == true and words(one) ~= nil
            end
            if not text then
                table.remove(out, i)
            elseif ns.Share.Send(KIND, text, WHERE, nil, may) then
                table.remove(out, i)
            else -- in a dungeon, or too many wait there already: an event or this timer tries again
                wake(SOON)
                return
            end
        end
    end
    if nextOne then
        wake(nextOne - now)
    end
end

-- Puts one in the line, or into one that says the same.
local function put(what, seconds, new)
    if not running or not get("share") or not IsInGuild() then
        return
    end
    new.what, new.at, new.ready, new.g = what, time(), time() + seconds, ourGuild()
    if not words(new) then
        return -- its switch is off: it is not kept for later either
    end
    local out = mine().out
    for _, one in ipairs(out) do
        if one.what == what and what ~= "boss" and one.v == new.v and A.DayOf(one.at) == A.DayOf(new.at) then
            one.n = what == "quests" and new.n or math.min(200, one.n + new.n)
            one.at = new.at
            wake(math.max(1, one.ready - time()))
            return
        elseif what == "boss" and one.what == "boss" and new.v ~= 0 and one.v == new.v then
            one.n, one.t, one.done, one.at, one.ready, one.g = new.n, new.t, new.done, new.at, new.ready, new.g
            flush()
            return
        end
    end
    if #out >= MOST then
        table.remove(out, 1)
    end
    out[#out + 1] = new
    flush()
end

-- ---------------------------------------------------------------------------------------------
-- What we did
-- ---------------------------------------------------------------------------------------------

-- The start of a chat line of the game, up to the item, as a pattern: "You receive loot: ".
local function pattern(name)
    local text = _G[name]
    if type(text) ~= "string" then
        return nil
    end
    local before, after = string.match(text, "^(.-)%%%d*%$?s(.*)$")
    if not before then
        return nil
    end
    local function escaped(part)
        return (string.gsub(part, "%p", "%%%0"))
    end
    if string.find(before, "%S") then
        return "^" .. escaped(before) .. "|"
    end
    after = string.gsub(after, "%%%d*%$?[ds].*$", "") -- the item comes first in some languages
    return string.find(after, "%S") and "|r" .. escaped(after) or nil
end

local function isLine(text, ...)
    for i = 1, select("#", ...) do
        local want = pattern((select(i, ...)))
        if want and string.find(text, want) then
            return true
        end
    end
    return false
end

-- Its quality may come a moment after the item.
local function found(what, id, n, again)
    local quality = plain(C_Item.GetItemQualityByID(id))
    if type(quality) == "number" then
        if quality >= RARE then
            put(what, SOON, { v = id, n = number(n, 1, 200) or 1 })
        end
    elseif not again then
        C_Item.RequestLoadItemDataByID(id)
        C_Timer.After(2, function()
            A.Safely(found, what, id, n, true)
        end)
    end
end

-- An item we made may come twice, by the event for it and in the chat. The chat counts only until that event has come
-- once; the first one may still follow its own line.
local hasEvent, chatCraft = false, nil -- chatCraft = { id, at }

local function crafted(id, n, inChat)
    if inChat then
        if hasEvent then
            return
        end
        chatCraft = { id, GetTime() }
    else
        local told = not hasEvent and chatCraft and chatCraft[1] == id and GetTime() - chatCraft[2] < 3
        hasEvent = true
        if told then
            return
        end
    end
    found("craft", id, n)
end

local function looted(text)
    text = plain(text)
    local id = A.Sources.ItemOf(text)
    if not id then
        return
    end
    local n = tonumber(string.match(text, "|h|r%D-x(%d+)")) or 1
    if isLine(text, "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE") then
        found("loot", id, n)
    elseif isLine(text, "LOOT_ITEM_CREATED_SELF", "LOOT_ITEM_CREATED_SELF_MULTIPLE") then
        crafted(id, n, true)
    end
end

local function quest()
    local own, today = mine(), A.DayOf(time())
    if own.quests.day ~= today then
        own.quests = { day = today, n = 0 }
    end
    own.quests.n = math.min(200, own.quests.n + 1)
    put("quests", QUESTS, { v = 0, n = own.quests.n })
end

-- The map id of the dungeon or raid we are in, or nil.
local function dungeon()
    local _, kind, _, _, _, _, _, id = GetInstanceInfo()
    if plain(kind) == "party" or plain(kind) == "raid" then
        return number(id, 1, 1e5)
    end
end

-- Whether every boss is beaten that the game's own dungeon journal lists. Forever may have no journal for it: then only
-- the game's word that a dungeon is finished counts.
local function allBeaten(run)
    local journal = C_EncounterJournal and C_EncounterJournal.GetInstanceForGameMap
    if type(journal) ~= "function" or type(EJ_GetEncounterInfoByIndex) ~= "function" then
        return false
    end
    local instance = number(journal(run.map), 1, 1e6)
    if not instance then
        return false
    end
    for i = 1, 40 do
        local name, _, _, _, _, _, boss = EJ_GetEncounterInfoByIndex(i, instance)
        if not plain(name) then
            return i > 1
        elseif not number(boss, 1, 1e6) or not run.beaten[boss] then
            return false
        end
    end
    return false
end

local function runOf(map)
    local own = mine()
    if not own.run or own.run.map ~= map or time() - own.run.at > RUN then
        own.run = { map = map, at = time(), n = 0, beaten = {} }
    end
    return own.run
end

local function beaten(boss, name)
    boss = number(boss, 1, 1e6)
    if not boss then
        return
    end
    local map = dungeon()
    if not map then
        put("boss", 0, { v = 0, n = 1, t = A.Clean(name, 60) }) -- one out in the world
        return
    end
    local run = runOf(map)
    if not run.beaten[boss] then
        run.beaten[boss] = true
        run.n, run.at, run.told = run.n + 1, time(), nil
        run.t = A.Clean(name, 60)
        run.done = run.done or allBeaten(run) or nil
    end
end

local function finished()
    local map = dungeon()
    if map then
        local run = runOf(map)
        run.done, run.told = true, run.done and run.told
    end
end

-- One line for the whole visit, once we are out.
local function left()
    local run = mine().run
    if run and not run.told and dungeon() ~= run.map then
        run.told = true
        if run.n > 0 or run.done then
            put("boss", 0, { v = run.map, n = run.n, t = run.t, done = run.done })
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- Hearing others. Nothing here is believed: every field is checked, and what is shown is made from numbers. The name of
-- a boss is the one text of theirs, without codes and short.
-- ---------------------------------------------------------------------------------------------

local heard = {} -- sender -> { since, n }

local function tooMany(who)
    local now, one = GetTime(), heard[who]
    if not one or now - one[1] > SPAN then
        for other, its in pairs(heard) do
            if now - its[1] > SPAN then
                heard[other] = nil
            end
        end
        one = { now, 0 }
        heard[who] = one
    end
    one[2] = one[2] + 1
    return one[2] > LIMIT
end

local function whole(text, least, most)
    return string.match(text or "", "^%d%d?%d?%d?%d?%d?%d?$") and number(tonumber(text), least, most) or nil
end

local READ = {
    quests = function(f)
        local n = whole(f[3], 1, 200)
        return #f == 3 and n and { k = "quests", n = n }
    end,
    boss = function(f)
        local map, n, done = whole(f[3], 0, 99999), whole(f[4], 0, 200), whole(f[5], 0, 1)
        if #f ~= 6 or not (map and n and done) or n == 0 and done == 0 then
            return nil
        elseif map ~= 0 and not A.Place(map) then
            return nil -- no place of this game
        end
        return { k = "boss", v = map, n = n, done = done == 1 or nil, t = A.Clean(f[6], 60) }
    end,
}

local function piece(f)
    local id, n = whole(f[3], 1, 9999999), whole(f[4], 1, 200)
    if #f ~= 4 or not id or not n or not C_Item.GetItemInfoInstant(id) then
        return nil -- the game has no such item
    end
    local quality = plain(C_Item.GetItemQualityByID(id))
    if type(quality) == "number" and quality < RARE then
        return nil
    end
    return { k = f[1], v = id, n = n }
end
READ.loot, READ.craft = piece, piece

local function hear(sender, payload, where)
    local who = A.Full(sender)
    if where ~= WHERE or not running or not get("hear") or not who or type(payload) ~= "string" then
        return
    elseif not IsInGuild() or tooMany(who) then
        return
    end
    local f = {}
    for field in string.gmatch(payload .. ";", "([^;]*);") do
        f[#f + 1] = field
        if #f > 8 then
            return
        end
    end
    local ago = whole(f[2], 0, A_DAY)
    local new = ago and READ[f[1]] and READ[f[1]](f)
    local id = plain(C_Club.GetGuildClubId())
    if not new or not id then
        return
    end
    local book = A.Guild(id)
    for _, one in pairs(book.people) do
        if one.n == who then
            new.c = one.c
        end
    end
    new.who, new.at = who, time() - ago * 60
    A.Add(book, new)
end

-- ---------------------------------------------------------------------------------------------
-- On and off
-- ---------------------------------------------------------------------------------------------

local deaf -- stops listening

function Sharing.Start()
    running = true
    if ns.Share then
        deaf = ns.Share.On(KIND, hear)
    end
    left()
    flush()
end

function Sharing.Stop()
    running = false
    if deaf then
        deaf()
        deaf = nil
    end
    if timer then
        timer:Cancel()
        timer = nil
    end
end

-- A switch went off: what waits must not go out any more, not even when it is on again. Also while the item is on no
-- bar. What Share.lua holds already asks the switch itself.
local function switched()
    local own = mine()
    if not get("share") then
        own.out, own.run = {}, nil
        return
    end
    for i = #own.out, 1, -1 do
        if not words(own.out[i]) then
            table.remove(own.out, i)
        end
    end
    flush()
end
for _, key in ipairs({ "share", "shareLoot", "shareCraft", "shareQuests", "shareBosses", "shareDungeons" }) do
    ns.OnSetting("infoBar.items.activity." .. key, switched)
end

local HANDLERS = {
    CHAT_MSG_LOOT = looted,
    TRADE_SKILL_ITEM_CRAFTED_RESULT = function(data)
        data = plain(data)
        if type(data) == "table" and plain(data.isEnchant) ~= true then
            local id = number(data.itemID, 1, 1e7)
            if id then
                crafted(id, number(data.quantity, 1, 200))
            end
        end
    end,
    QUEST_TURNED_IN = quest,
    BOSS_KILL = beaten,
    LFG_COMPLETION_REWARD = finished,
    SCENARIO_COMPLETED = finished,
    PLAYER_ENTERING_WORLD = function()
        left()
        flush()
    end,
    ADDON_RESTRICTION_STATE_CHANGED = function()
        wake(2) -- the game may still say no inside this event
    end,
}

--- True when the event was for sharing alone.
function Sharing.Event(event, ...)
    local fn = HANDLERS[event]
    if fn and running and ns.Share and get("share") then
        fn(...)
    end
    return fn ~= nil and event ~= "PLAYER_ENTERING_WORLD" and event ~= "ADDON_RESTRICTION_STATE_CHANGED"
end
