-- The character's stats and XP, for the tooltip of the Info Bar's Spec item (docs/plan/info-bar.md). Until 2026-12-30
-- they were an item of their own, "stats": Settings.lua turns it into "spec", and its old settings are not read.
--
--   Character.Start(), Character.Stop()   when the item goes on a shown bar and leaves it
--   Character.EVENTS, Character.Event(event, ...)   what to listen to; nothing of it shows on the bar itself
--   Character.Tip(tip, more)              its part of the tooltip. more = what each stat does and where it comes from,
--                                         in place of the XP: both would be too long for the screen
--
-- In a fight the game may hide stats from AddOns: such a value is shown alone, or the last one we could read stands
-- still, dimmed. "This session" goes on after a reload, as in the gold ledger, which keeps the character's record.
local addonName, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar
local Character = {}
IB.Character = Character

local NORMAL, RESTED = { 0.62, 0.42, 0.86 }, { 0.34, 0.6, 0.96 } -- the XP bar
local LEAST_TIME = 60 -- seconds of play before we speak of XP an hour
local SLOTS = 18
local AWAY = 300 -- a longer gap than a reload takes starts a new session, as in Ledger.lua
local PIECES = 2 -- how many worn pieces are named for a stat

local function isPlain(value)
    return not issecretvalue(value) and type(value) == "number"
end

-- 12345 -> "12,345"
local function big(number)
    local text = tostring(math.floor(number + 0.5))
    local count
    repeat
        text, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
    until count == 0
    return text
end

local function duration(seconds)
    local minutes = math.max(1, math.floor(seconds / 60 + 0.5))
    if minutes < 60 then
        return minutes .. " min"
    end
    return string.format("%d h %d min", math.floor(minutes / 60), minutes % 60)
end

-- ---------------------------------------------------------------------------------------------
-- The stats
-- ---------------------------------------------------------------------------------------------

-- read() returns the value, and for the tooltip what comes without gear and what is added. Any of them may be secret.
local function attribute(index)
    return function()
        local base, now, up, down = UnitStat("player", index)
        if isPlain(base) and isPlain(up) and isPlain(down) then
            return now, base - up - down, up + down
        end
        return now
    end
end

local function share(name)
    return function()
        local fn = _G[name]
        if type(fn) == "function" then
            return (fn())
        end
    end
end

-- gear = the key of the game's table of an item's stats.
local STATS = {
    { key = "strength", name = "Strength", icon = "strength", read = attribute(1), gear = "ITEM_MOD_STRENGTH_SHORT" },
    { key = "agility", name = "Agility", icon = "agility", read = attribute(2), gear = "ITEM_MOD_AGILITY_SHORT" },
    { key = "stamina", name = "Stamina", icon = "stamina", read = attribute(3), gear = "ITEM_MOD_STAMINA_SHORT" },
    {
        key = "intellect",
        name = "Intellect",
        icon = "intellect",
        read = attribute(4),
        gear = "ITEM_MOD_INTELLECT_SHORT",
    },
    { key = "spirit", name = "Spirit", icon = "spirit", read = attribute(5), gear = "ITEM_MOD_SPIRIT_SHORT" },
    {
        key = "armor",
        name = "Armor",
        icon = "armor",
        gear = "RESISTANCE0_NAME",
        read = function()
            local base, now = UnitArmor("player")
            if isPlain(base) and isPlain(now) then
                return now, base, now - base
            end
            return now
        end,
    },
    {
        key = "health",
        name = "Health",
        icon = "heart",
        read = function()
            return (UnitHealthMax("player"))
        end,
    },
    {
        key = "attack",
        name = "Attack power",
        icon = "sword",
        read = function()
            local base, up, down = UnitAttackPower("player")
            if isPlain(base) and isPlain(up) and isPlain(down) then
                return base + up + down, base, up + down
            end
            return base -- hidden: a sum is not possible, so not shown at all (see valueOf)
        end,
        sum = true,
    },
    { key = "crit", name = "Critical hit", icon = "dagger", percent = true, read = share("GetCritChance") },
    { key = "dodge", name = "Dodge", icon = "defense", percent = true, read = share("GetDodgeChance") },
}
local DOES = {
    strength = "Harder hits in melee, and more blocked with a shield.",
    agility = "More critical hits, dodge and armor.",
    stamina = "More health.",
    intellect = "More mana, and more critical hits with spells.",
    spirit = "Health and mana come back faster.",
    armor = "Less damage from weapons.",
    health = "What you can take before you fall.",
    attack = "Harder hits with your weapons.",
    crit = "The chance that a weapon hits for much more.",
    dodge = "The chance to avoid a blow from the front.",
}

local last = {} -- key -> the last value we could read
-- What this session brought. first = key -> the first value of a stat; last = the last look. xp and max are
-- those of the last look, while the item is on a bar. From start on it is in the character's saved record.
local session = { earned = 0, played = 0, first = {} }

local function words(stat, value)
    return stat.percent and string.format("%.1f%%", value) or big(value)
end

local function remember(stat, value)
    last[stat.key] = value
    session.first[stat.key] = session.first[stat.key] or value
end

-- Reads them all while nobody looks: for the fight that hides them, and for what the session changed.
local function note()
    for _, stat in ipairs(STATS) do
        local value = stat.read()
        if isPlain(value) then
            remember(stat, value)
        end
    end
end

-- { value, base, bonus } when it can be read; { secret } or { old = value } when the game hides it; nil without one.
local function valueOf(stat)
    local value, base, bonus = stat.read()
    if issecretvalue(value) then
        if last[stat.key] then
            return { old = last[stat.key] }
        elseif stat.sum or stat.percent then
            return nil -- half a sum would be wrong, and a share would show ten digits
        end
        return { secret = value }
    elseif type(value) ~= "number" then
        return nil
    end
    remember(stat, value)
    if not (isPlain(base) and isPlain(bonus)) then
        base, bonus = nil, nil
    end
    return { value = value, base = base, bonus = bonus }
end

-- ---------------------------------------------------------------------------------------------
-- XP
-- ---------------------------------------------------------------------------------------------

local since -- GetTime() from which play is not in session.played yet, while the item is on a bar

local function topLevel()
    local rules = GameRulesUtil
    if type(rules) == "table" and type(rules.IsPlayerAtEffectiveMaxLevel) == "function" then
        return rules.IsPlayerAtEffectiveMaxLevel() == true
    end
    return false
end

local function readXP()
    local xp, max = UnitXP("player"), UnitXPMax("player")
    if issecretvalue(xp) or issecretvalue(max) then
        return { secret = true, xp = xp, max = max }
    elseif type(xp) ~= "number" or type(max) ~= "number" or max <= 0 then
        return nil
    end
    local rested = GetXPExhaustion()
    return { xp = xp, max = max, rested = isPlain(rested) and rested or 0 }
end

-- Counts what came in since the last look. A new level begins with less XP than before or, after a large reward early
-- on, with more, but always with a higher maximum. UnitLevel is not asked: it may change earlier or later.
local function track()
    local now = readXP()
    if not now or now.secret then
        return
    end
    if session.xp then
        local less, higher = now.xp < session.xp, now.max > session.max
        local gained = now.xp - session.xp
        if less or higher and not session.maxLate then
            gained = gained + session.max
        end
        session.earned = session.earned + gained
        -- The XP told of the new level before the maximum did: the maximum must not count it again.
        session.maxLate = less and not higher or session.maxLate and not higher or nil
    end
    session.xp, session.max = now.xp, now.max
end

local function played()
    return session.played + (since and GetTime() - since or 0)
end

-- The ledger takes over only what it knows when it first reads the saved table. So ours is looked up in the table as
-- the game loaded it.
local loaded
local waiter = CreateFrame("Frame")
waiter:RegisterEvent("ADDON_LOADED")
waiter:SetScript("OnEvent", function(self, _, name)
    if name == addonName then
        self:UnregisterAllEvents()
        loaded = LustreLedgerDB
    end
end)

local function part(from, key)
    local value = type(from) == "table" and from[key]
    return type(value) == "table" and value or nil
end

local function number(value)
    -- The last two: not a number, and endless.
    return type(value) == "number" and value == value and value >= 0 and value < 1e15 and value or nil
end

-- The session from before a reload, or nil. A file on disk can be damaged: only what makes sense is taken over.
local function savedSession(id)
    local saved = part(part(part(loaded, "characters"), id), "progress")
    loaded = nil
    local at, earned, spent =
        number(saved and saved.last), number(saved and saved.earned), number(saved and saved.played)
    if not (at and earned and spent) then
        return nil
    end
    local out = { last = at, earned = earned, played = spent, first = {} }
    for _, stat in ipairs(STATS) do
        out.first[stat.key] = number((part(saved, "first") or {})[stat.key])
    end
    local xp, max = number(saved.xp), number(saved.max)
    if xp and max then
        out.xp, out.max = xp, max
    end
    return out
end

local function newSession()
    session = { earned = 0, played = 0, first = {}, last = time() }
    IB.Ledger.Mine().progress = session
    since = GetTime()
end

function Character.Start()
    local mine, id = IB.Ledger.Mine()
    local old = mine.progress or savedSession(id)
    if old and time() - old.last <= AWAY then
        session, mine.progress = old, old
        since = GetTime()
    else
        newSession()
    end
    track()
    note()
end

-- Writes down the time played so far. The game saves the record at a reload.
local function pause()
    session.played, session.last = played(), time()
    since = nil
end

local function xpOff()
    return type(IsXPUserDisabled) == "function" and IsXPUserDisabled() == true
end

-- How many finished quests wait to be handed in, and their XP. The game knows no XP for some: those count without it.
local function waiting()
    local count, sum = 0, 0
    if type(GetQuestLogRewardXP) ~= "function" then
        return 0, 0
    end
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local quest = C_QuestLog.GetInfo(i)
        if quest and not quest.isHeader and not quest.isHidden and C_QuestLog.ReadyForTurnIn(quest.questID) then
            count = count + 1
            local xp = GetQuestLogRewardXP(quest.questID)
            sum = sum + (isPlain(xp) and xp or 0)
        end
    end
    return count, sum
end

local function xpPart(tip)
    local now = readXP()
    if topLevel() or not now then
        return
    end
    tip:Head("Experience")
    if now.secret then
        tip:Bar(now.xp, now.max, nil, NORMAL)
        return
    end
    tip:Bar(now.xp, now.max, string.format("%s / %s", big(now.xp), big(now.max)), now.rested > 0 and RESTED or NORMAL)
    if xpOff() then
        tip:Text("You have turned XP off. A new level needs it on.", "WARN")
    end
    tip:Row({ left = "To the next level", right = big(now.max - now.xp) })
    if now.rested > 0 then
        tip:Row({ left = "Rested", right = big(now.rested), color = RESTED })
    end
    local count, sum = waiting()
    if count > 0 then
        local enough = sum >= now.max - now.xp
        tip:Row({
            left = count == 1 and "1 finished quest" or count .. " finished quests",
            right = sum > 0 and big(sum) or nil,
            rightColor = enough and "GOOD" or nil,
        })
        if enough then
            tip:Text("Hand them in: that is enough for the next level.", "GOOD")
        end
    end
    if session.earned > 0 then
        tip:Row({ left = "Earned this session", right = big(session.earned) })
        local time = played()
        if time >= LEAST_TIME then
            local hour = session.earned / time * 3600
            tip:Row({ left = "In an hour", right = big(hour) })
            tip:Row({ left = "Next level in about", right = duration((now.max - now.xp) / hour * 3600) })
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- The tooltip
-- ---------------------------------------------------------------------------------------------

-- The worn pieces that give a stat, the most first: "Sturdy Cloak +7, Ring +5 and 2 more", or nil.
local function gearWords(stat)
    if not stat.gear or type(GetInventoryItemLink) ~= "function" then
        return nil
    end
    local rows = {}
    for slot = 1, SLOTS do
        local link = GetInventoryItemLink("player", slot)
        local gives = not issecretvalue(link) and link and C_Item.GetItemStats(link)
        local amount = not issecretvalue(gives) and type(gives) == "table" and gives[stat.gear]
        if isPlain(amount) and amount ~= 0 then
            rows[#rows + 1] = { name = C_Item.GetItemNameByID(link) or link, amount = amount, slot = slot }
        end
    end
    if not rows[1] then
        return nil
    end
    table.sort(rows, function(a, b)
        if a.amount ~= b.amount then
            return a.amount > b.amount
        end
        return a.slot < b.slot
    end)
    local out = {}
    for i = 1, math.min(PIECES, #rows) do
        out[i] = string.format("%s %+d", rows[i].name, rows[i].amount)
    end
    local rest = #rows - #out
    return table.concat(out, ", ") .. (rest > 0 and string.format(" and %d more", rest) or "")
end

-- One stat: its value, and in brackets what gear and effects add. Answers what was read, or nil without one.
local function statRow(tip, stat)
    local got = valueOf(stat)
    if not got then
        return nil
    end
    local row = { icon = stat.icon, left = stat.name }
    if got.value then
        row.right = words(stat, got.value)
        if got.bonus and got.bonus ~= 0 then
            row.right = string.format("%s (%+d)", row.right, got.bonus)
        end
    elseif got.old then
        row.right, row.dim = words(stat, got.old), true
    else
        row.right = got.secret
    end
    tip:Row(row)
    return got
end

-- What a stat does and where it comes from.
local function explain(tip, stat, got)
    tip:Text(DOES[stat.key], "OFF")
    if got.bonus and got.bonus ~= 0 then
        tip:Text(string.format("%s of your own, %+d from gear and effects.", big(got.base), got.bonus))
    end
    local gear = gearWords(stat)
    if gear then
        tip:Text(gear)
    end
    local change = got.value and got.value - session.first[stat.key] or 0
    if math.abs(change) >= (stat.percent and 0.1 or 1) then
        local form = stat.percent and "%+.1f%% this session" or "%+d this session"
        tip:Text(string.format(form, change), change > 0 and "GOOD" or "BAD")
    end
end

function Character.Tip(tip, more)
    if not Character.Available() then
        return
    end
    tip:Rule()
    tip:Head("Character Stats")
    tip:Row({ icon = "xp", left = "Level", right = UnitLevel("player") })
    local old = false
    for _, stat in ipairs(STATS) do
        local got = statRow(tip, stat)
        old = old or got ~= nil and got.old ~= nil
        if got and more then
            explain(tip, stat, got)
        end
    end
    if old then
        tip:Text("Dim: from before the fight. The game hides it now.", "OFF")
    end
    if not more then
        tip:Text("Hold Shift: what each stat does, and your gear for it.", "OFF")
        xpPart(tip)
    end
end

-- ---------------------------------------------------------------------------------------------
-- For the item
-- ---------------------------------------------------------------------------------------------

Character.EVENTS = {
    "PLAYER_XP_UPDATE",
    "PLAYER_LEVEL_UP",
    "UPDATE_EXHAUSTION",
    "PLAYER_UPDATE_RESTING",
    "ENABLE_XP_GAIN",
    "DISABLE_XP_GAIN",
    "PLAYER_LOGOUT",
    "PLAYER_EQUIPMENT_CHANGED",
    "COMBAT_RATING_UPDATE",
    "ADDON_RESTRICTION_STATE_CHANGED",
    { "UNIT_STATS", "player" },
    { "UNIT_RESISTANCES", "player" },
    { "UNIT_ATTACK_POWER", "player" },
    { "UNIT_MAXHEALTH", "player" },
}

function Character.Available()
    return type(UnitStat) == "function" and type(UnitXP) == "function"
end

--- PLAYER_ENTERING_WORLD comes here too; the item listens to it anyway.
function Character.Event(event, isLogin)
    if event == "PLAYER_LOGOUT" then
        IB.Ledger.Mine() -- the gold, which other characters see
        pause()
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        if isLogin == true then
            newSession()
        end
        track()
    elseif event == "PLAYER_XP_UPDATE" then
        track()
    end
    note()
end

-- What comes in while the item is on no bar is not counted, nor is that time.
function Character.Stop()
    pause()
    session.xp, session.max, session.maxLate = nil, nil, nil
end
