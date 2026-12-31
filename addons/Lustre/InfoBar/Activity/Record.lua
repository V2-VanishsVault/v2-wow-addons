-- The Info Bar's Activity item (docs/plan/PLAN.md): what guild members and friends did. This file keeps it, in
-- LustreActivityDB, and puts it in words. Sources.lua and Sharing.lua bring it in, Window.lua and Card.lua show it.
--
--   A.Add(book, entry, quiet)   writes one down; true when it is new. entry = { k = kind, who, c, v, n, t, at, ... }:
--                          the fields are at KINDS below. quiet: no chat line and no card
--   A.Guild(id, name), A.Friends()   the book of a guild, and that of this character's friends
--   A.Feed()               what the player may see, the newest first. The same table until something changes
--   A.New()                how many of them came since the last A.Look()
--   A.Words(entry), A.Line(entry), A.Age(seconds)
--   A.Mute(who), A.Unmute(who), A.Muted()
--   A.OnChange(fn), A.OnNew(fn)   something changed; fn(entry) for each new one
--
-- A guild has a book of its own, by the game's number for it, so that two characters in two guilds do not mix. A name
-- is kept whole ("Anna-Realm", A.Full), because it stands for the person. Battle.net names never come in here: they may
-- be codes that only the game can read.
local _, ns = ...
if not ns.me then
    return
end

local IB, API = ns.InfoBar, ns.API
local A = {}
IB.Activity = A

local VERSION = 1
local DAY = 86400
local KEEP_DAYS, MOST = 30, 300 -- of one book
local BOOKS = 8 -- guilds, those last read
local PEOPLE = 1000 -- members or friends of one book
local SAME_RUN = 3 * 3600 -- bosses of one dungeon within this time are one visit
local LONGEST_NAME = 80 -- bytes

-- Each entry: k = its kind, who = the person, c = their class ("MAGE"), at = when, s = its number, away = true when it
-- happened while nobody looked. Beside that, v, n and t are:
A.KINDS = {
    level = "Level-ups", -- v = the level
    join = "Joined the guild",
    leave = "Left the guild",
    many = "Many at once", -- of = "level", "join" or "leave", n = how many, names = some of them; no who
    achievement = "Achievements", -- v = its id
    loot = "Rare loot", -- v = the item's id, n = how many
    craft = "Crafted items", -- the same
    quests = "Quests", -- n = how many that day
    boss = "Bosses and dungeons", -- v = the dungeon's map id or 0, n = bosses, t = the last one's name, done = cleared
}

local OF = { level = true, join = true, leave = true }

-- ---------------------------------------------------------------------------------------------
-- Checking values. The game may hide them, a file on disk may be damaged, and other players may send anything.
-- ---------------------------------------------------------------------------------------------

function A.Plain(value)
    if not issecretvalue(value) then
        return value
    end
end

--- A whole number from least to most, or nil.
function A.Number(value, least, most)
    value = A.Plain(value)
    if type(value) == "number" and value >= least and value <= most and value == math.floor(value) then
        return value
    end
end

--- Text that can stand anywhere: no codes, one line, at most so many bytes, whole letters. nil when nothing is left.
--- typed = the player's own words, which keep all but the codes.
function A.Clean(text, most, typed)
    text = A.Plain(text)
    if type(text) ~= "string" then
        return nil
    end
    text = string.gsub(string.gsub(text, typed and "[|%c]" or "[|;<>%c]", ""), "^%s+", "")
    local out, size = {}, 0
    for letter in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
        size = size + #letter
        if size > most then
            break
        end
        out[#out + 1] = letter
    end
    text = string.gsub(table.concat(out), "%s+$", "")
    return text ~= "" and text or nil
end

local function ownRealm()
    local realm = A.Plain(GetNormalizedRealmName()) or A.Plain(GetRealmName())
    return type(realm) == "string" and string.gsub(realm, "[%s%-]", "") or ""
end

-- Between a name and a surname. A name with a surname is one of its kind on all realms.
local function surnames()
    local consts = type(Constants) == "table" and Constants.CharacterNameSeparatorConsts
    return consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " "
end

--- A name as the game or a message gives it, made whole: "Anna-Realm", or "Anna Miller". nil for a code or a hidden
--- one.
function A.Full(name)
    name = A.Plain(name)
    if type(name) ~= "string" or name == "" or #name > LONGEST_NAME or string.find(name, "[|;%c]") then
        return nil
    end
    local first, realm = string.match(name, "^([^%-]+)%-(.+)$")
    first = first or name
    if string.find(first, surnames(), 1, true) then
        return first
    end
    return first .. "-" .. (realm and string.gsub(realm, "%s", "") or ownRealm())
end

--- The name without our own realm: to show, and to whisper to.
function A.Name(who)
    local first, realm = string.match(who, "^([^%-]+)%-(.+)$")
    return first and realm == ownRealm() and first or who
end

local mine -- our own whole name
function A.Me()
    mine = mine or (ns.Share and A.Full(ns.Share.UnitName("player"))) or A.Full((UnitName("player")))
    return mine
end

local function class(token)
    return type(token) == "string" and string.match(token, "^%u+$") and token or nil
end

-- ---------------------------------------------------------------------------------------------
-- The saved table. Everything is read once, and only what makes sense is taken over.
-- ---------------------------------------------------------------------------------------------

local FAR = 2 ^ 40 -- more than any time or number of ours

local function each(value)
    return pairs(type(value) == "table" and value or {})
end

local function entry(saved)
    if type(saved) ~= "table" or type(saved.k) ~= "string" or not A.KINDS[saved.k] then
        return nil
    end
    local out = {
        k = saved.k,
        s = A.Number(saved.s, 1, FAR),
        at = A.Number(saved.at, 0, FAR),
        who = A.Full(saved.who),
        c = class(saved.c),
        v = A.Number(saved.v, 0, 1e7),
        n = A.Number(saved.n, 0, 1e6),
        t = A.Clean(saved.t, 60),
        away = saved.away == true or nil,
        done = saved.done == true or nil,
        news = saved.news == true or nil, -- from the guild news
    }
    if not out.s or not out.at then
        return nil
    elseif out.k == "many" then
        out.of, out.names = OF[saved.of] and saved.of, {}
        for _, name in ipairs(type(saved.names) == "table" and saved.names or {}) do
            out.names[#out.names + 1] = A.Clean(name, LONGEST_NAME)
        end
        return out.of and out.n and out or nil
    elseif not out.who then
        return nil
    elseif out.k == "quests" or out.k == "boss" then
        return out.n and out or nil
    elseif out.k ~= "join" and out.k ~= "leave" and not out.v then
        return nil
    end
    return out
end

local function newer(a, b)
    if a.at ~= b.at then
        return a.at > b.at
    end
    return a.s > b.s
end

-- Drops what is too old or too much. The list is sorted then, the newest first.
local function trim(entries)
    table.sort(entries, newer)
    local oldest = time() - KEEP_DAYS * DAY
    for i = #entries, 1, -1 do
        if i > MOST or entries[i].at < oldest then
            table.remove(entries, i)
        else
            break
        end
    end
end

local function person(saved)
    if type(saved) ~= "table" then
        return nil
    end
    local name, level = A.Full(saved.n), A.Number(saved.l, 0, 1000)
    return name and level and { n = name, l = level, c = class(saved.c), t = A.Number(saved.t, 0, FAR) } or nil
end

local function book(saved)
    saved = type(saved) == "table" and saved or {}
    local out = {
        name = A.Clean(saved.name, LONGEST_NAME),
        read = A.Number(saved.read, 0, FAR), -- when all of them were last read; nil: never
        seen = A.Number(saved.seen, 0, FAR) or 0,
        entries = {},
        people = {}, -- by their id in the game: { n = name, l = level, c = class, t = when, for friends }
        news = {}, -- the guild news we know
        newsRead = A.Number(saved.newsRead, 0, FAR),
    }
    for _, one in each(saved.entries) do
        out.entries[#out.entries + 1] = entry(one)
    end
    trim(out.entries)
    local n = 0
    for id, one in each(saved.people) do
        if type(id) == "string" and n < PEOPLE then
            out.people[id] = person(one)
            n = n + 1
        end
    end
    n = 0
    for key, on in each(saved.news) do
        if type(key) == "string" and on == true and n < 200 then
            out.news[key] = true
            n = n + 1
        end
    end
    return out
end

local function repaired(saved)
    if saved ~= nil and type(saved) ~= "table" then
        ns.Report("Lustre: the saved activity of guild and friends was damaged and starts again.")
        saved = nil
    end
    saved = saved or {}
    local out = {
        version = VERSION,
        seq = A.Number(saved.seq, 0, FAR) or 0,
        guilds = {},
        friends = {},
        muted = {},
        mine = type(saved.mine) == "table" and saved.mine or {}, -- Sharing.lua reads and checks it
    }
    for _, kind in ipairs({ "guilds", "friends" }) do
        for id, one in each(saved[kind]) do
            if type(id) == "string" and type(one) == "table" then
                out[kind][id] = book(one)
                for _, e in ipairs(out[kind][id].entries) do
                    out.seq = math.max(out.seq, e.s) -- a number is never given twice
                end
            end
        end
    end
    for who, at in each(saved.muted) do
        who = A.Full(who)
        if who then
            out.muted[who] = A.Number(at, 0, FAR) or 0
        end
    end
    local spot = saved.window
    if type(spot) == "table" and A.Number(spot.x, -20000, 20000) and A.Number(spot.y, -20000, 20000) then
        out.window = { x = spot.x, y = spot.y }
    end
    return out
end

local checked
function A.Shelf()
    if checked == nil or LustreActivityDB ~= checked then
        checked = repaired(LustreActivityDB)
        LustreActivityDB = checked
    end
    return checked
end

--- The game's id of this character.
function A.MyId()
    local id = A.Plain(UnitGUID("player"))
    return type(id) == "string" and id or A.Me() or "?"
end

local guild -- the id of the guild we are in, or nil
local feed -- what A.Feed gave last, until something changes

--- The book of a guild, which is the one shown from now on. Without an id: we are in none.
function A.Guild(id, name)
    id = id and tostring(id)
    if id ~= guild then
        guild, feed = id, nil
    end
    if not id then
        return nil
    end
    local all = A.Shelf().guilds
    if not all[id] then
        all[id] = book()
        local ids = {}
        for one, its in pairs(all) do
            if one ~= id then
                ids[#ids + 1] = { one, its.read or 0 }
            end
        end
        table.sort(ids, function(a, b)
            return a[2] > b[2]
        end)
        for i = BOOKS, #ids do
            all[ids[i][1]] = nil
        end
    end
    all[id].name = A.Clean(name, LONGEST_NAME) or all[id].name
    return all[id]
end

function A.Friends()
    local all, id = A.Shelf().friends, A.MyId()
    all[id] = all[id] or book()
    return all[id]
end

local function books()
    local out = { A.Friends() }
    out[2] = guild and A.Shelf().guilds[guild] or nil
    return out
end

-- ---------------------------------------------------------------------------------------------
-- Writing and reading
-- ---------------------------------------------------------------------------------------------

local onChange, onNew = {}, {}

function A.OnChange(fn)
    onChange[#onChange + 1] = fn
end

function A.OnNew(fn)
    onNew[#onNew + 1] = fn
end

function A.Changed()
    feed = nil
    for _, fn in ipairs(onChange) do
        fn()
    end
end

--- "2026-12-30" of a time.
function A.DayOf(at)
    return date("%Y-%m-%d", at)
end

-- Whether an old entry already tells this, or is to tell it too: "known" or "more".
local function meets(old, new)
    if old.k ~= new.k or old.who ~= new.who or old.k == "many" then
        return nil
    elseif new.k == "level" or new.k == "achievement" then
        return old.v == new.v and "known" or nil
    elseif new.k == "join" or new.k == "leave" then
        return math.abs(old.at - new.at) < DAY / 24 and "known" or nil
    elseif new.k == "quests" then
        return A.DayOf(old.at) == A.DayOf(new.at) and "more" or nil
    elseif new.k == "boss" then
        return old.v == new.v and old.v ~= 0 and math.abs(old.at - new.at) < SAME_RUN and "more" or nil
    end
    return old.v == new.v and A.DayOf(old.at) == A.DayOf(new.at) and "more" or nil
end

local function merge(old, new)
    if new.k == "loot" or new.k == "craft" then
        if new.news or old.news then -- the guild news and the player's Lustre tell of the same piece
            old.news = nil
            return false
        end
        old.n = math.min(1e6, (old.n or 1) + (new.n or 1))
    else -- these come with the whole number each time
        if (new.n or 0) <= (old.n or 0) and (old.done or not new.done) then
            return false
        end
        old.n = math.max(old.n or 0, new.n or 0)
        old.t, old.done = new.t or old.t, old.done or new.done
    end
    old.at = math.max(old.at, new.at)
    return true
end

function A.Add(to, new, quiet)
    if new.who and (new.who == A.Me() or A.Shelf().muted[new.who]) then
        return false
    end
    local shelf = A.Shelf()
    new.at = new.at or time()
    if new.k ~= "many" then
        for _, one in ipairs(books()) do -- a friend may be in the guild too
            for _, old in ipairs(one.entries) do
                local how = meets(old, new)
                if how == "known" or how == "more" and not merge(old, new) then
                    return false
                elseif how == "more" then
                    shelf.seq = shelf.seq + 1
                    old.s = shelf.seq
                    trim(one.entries)
                    A.Changed()
                    return false
                end
            end
        end
    end
    shelf.seq = shelf.seq + 1
    new.s, new.friend = shelf.seq, to == A.Friends() or nil
    to.entries[#to.entries + 1] = new
    trim(to.entries)
    A.Changed()
    if not quiet then
        for _, fn in ipairs(onNew) do
            fn(new)
        end
    end
    return true
end

function A.Feed()
    if feed then
        return feed
    end
    feed = {}
    local muted = A.Shelf().muted
    for _, one in ipairs(books()) do
        for _, e in ipairs(one.entries) do
            if not (e.who and muted[e.who]) then
                feed[#feed + 1] = e
            end
        end
    end
    table.sort(feed, newer)
    return feed
end

--- The number of the last entry the player has looked at, for each entry's "is it new".
function A.IsNew(e)
    for _, one in ipairs(books()) do
        for _, own in ipairs(one.entries) do
            if own == e then
                return e.s > one.seen
            end
        end
    end
    return false
end

function A.New()
    local n, muted = 0, A.Shelf().muted
    for _, one in ipairs(books()) do
        for _, e in ipairs(one.entries) do
            if e.s > one.seen and not (e.who and muted[e.who]) then
                n = n + 1
            end
        end
    end
    return n
end

--- The player has seen them all.
function A.Look()
    if A.New() == 0 then
        return
    end
    for _, one in ipairs(books()) do
        one.seen = A.Shelf().seq
    end
    A.Changed()
end

function A.Mute(who)
    A.Shelf().muted[who] = time()
    A.Changed()
end

function A.Unmute(who)
    A.Shelf().muted[who] = nil
    A.Changed()
end

--- Their names, by the alphabet.
function A.Muted()
    local out = {}
    for who in pairs(A.Shelf().muted) do
        out[#out + 1] = who
    end
    table.sort(out)
    return out
end

--- The people in the feed, whose entry is the newest first: { who, c, n }.
function A.People()
    local out, by = {}, {}
    for _, e in ipairs(A.Feed()) do
        if e.who then
            if not by[e.who] then
                by[e.who] = { who = e.who, n = 0 }
                out[#out + 1] = by[e.who]
            end
            by[e.who].n = by[e.who].n + 1
            by[e.who].c = by[e.who].c or e.c
        end
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- In words
-- ---------------------------------------------------------------------------------------------

function A.Age(seconds)
    if seconds < 60 then
        return "now"
    elseif seconds < 3600 then
        return string.format("%d min", math.floor(seconds / 60))
    elseif seconds < DAY then
        return string.format("%d h", math.floor(seconds / 3600))
    end
    local days = math.floor(seconds / DAY)
    return days == 1 and "1 day" or days .. " days"
end

local function hex(r, g, b)
    return string.format("|cff%02x%02x%02x", r * 255 + 0.5, g * 255 + 0.5, b * 255 + 0.5)
end

--- A name in the color of its class.
function A.Colored(who, token)
    local r, g, b
    if token then
        r, g, b = API.ClassColor(token)
    end
    local name = A.Name(who)
    return r and hex(r, g, b) .. name .. "|r" or name
end

-- An item by its number alone: the name and the color are the game's own, whoever sent the number.
local function item(id, n)
    local facts = IB.ItemFacts(id, "activity")
    if not facts then
        return "an item"
    end
    local colors = type(ITEM_QUALITY_COLORS) == "table" and ITEM_QUALITY_COLORS[facts.quality]
    local name = "[" .. facts.name .. "]"
    if colors then
        name = hex(colors.r, colors.g, colors.b) .. name .. "|r"
    end
    return name .. (n and n > 1 and " x" .. n or "")
end

local function achievement(id)
    if type(GetAchievementInfo) == "function" then
        local _, name = GetAchievementInfo(id)
        name = A.Clean(name, 100)
        if name then
            return "earned " .. name
        end
    end
    return "earned an achievement"
end

--- A dungeon's name in the player's language, or nil.
function A.Place(map)
    if map and map > 0 and type(GetRealZoneText) == "function" then
        return A.Clean(GetRealZoneText(map), 60)
    end
end

local function boss(e)
    local place = A.Place(e.v)
    if e.done then
        return "cleared " .. (place or "a dungeon")
    elseif e.n > 1 then
        return string.format("defeated %d bosses in %s", e.n, place or "a dungeon")
    end
    return "defeated " .. (e.t or "a boss") .. (place and " in " .. place or "")
end

local MANY = {
    level = "%d people gained levels",
    join = "%d people joined the guild",
    leave = "%d people left the guild",
}

local WORDS = {
    level = function(e)
        return "reached level " .. e.v
    end,
    join = function()
        return "joined the guild"
    end,
    leave = function()
        return "left the guild"
    end,
    many = function(e)
        return string.format(MANY[e.of], e.n)
    end,
    achievement = function(e)
        return achievement(e.v)
    end,
    loot = function(e)
        return "found " .. item(e.v, e.n)
    end,
    craft = function(e)
        return "made " .. item(e.v, e.n)
    end,
    quests = function(e)
        return e.n == 1 and "finished a quest" or "finished " .. e.n .. " quests"
    end,
    boss = boss,
}

--- What happened, without the name.
function A.Words(e)
    return WORDS[e.k](e)
end

--- The whole line.
function A.Line(e)
    return (e.who and A.Colored(e.who, e.c) .. " " or "") .. A.Words(e)
end
