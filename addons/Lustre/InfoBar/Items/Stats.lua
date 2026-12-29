-- The Info Bar's Stats item (docs/plan/info-bar.md): the character stats the player picks, and an XP bar. In a fight
-- the game may hide stats from AddOns: such a value is shown alone, or the last one we could read stands still, dimmed.
-- "This session" goes on after a reload, as in the gold ledger, which keeps the character's record.
local addonName, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local NORMAL, RESTED = { 0.62, 0.42, 0.86 }, { 0.34, 0.6, 0.96 } -- the XP bar
local LEAST_TIME = 60 -- seconds of play before we speak of XP an hour
local SLOTS = 18
local AWAY = 300 -- a longer gap than a reload takes starts a new session, as in Ledger.lua
local PIECES = 3 -- how many worn pieces are named for a stat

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
-- Which stat a class starts with on the bar, beside Stamina.
local OF_CLASS = { WARRIOR = "strength", PALADIN = "strength", ROGUE = "agility", HUNTER = "agility" }

local last = {} -- key -> the last value we could read
-- What this session brought. first = key -> the first value of a stat; last = the last look. xp and max are
-- those of the last look, while the item is on a bar. From start on it is in the character's saved record.
local session = { earned = 0, played = 0, first = {} }

-- short = for an upright bar, which has little width.
local function words(stat, value, short)
    if short and stat.percent then
        return string.format("%.0f%%", value)
    elseif short and value >= 10000 then
        return string.format("%.1fk", value / 1000)
    elseif stat.percent then
        return string.format("%.1f%%", value)
    end
    return big(value)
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
    last[stat.key] = value
    session.first[stat.key] = session.first[stat.key] or value
    if not (isPlain(base) and isPlain(bonus)) then
        base, bonus = nil, nil
    end
    return { value = value, base = base, bonus = bonus }
end

local function mainStat()
    local _, class = UnitClass("player")
    return OF_CLASS[class] or "intellect"
end

local function usual(key)
    return key == "stamina" or key == mainStat()
end

local function picked(get, key)
    local choice = get(key)
    if choice == nil then
        return usual(key)
    end
    return choice == true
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

local function begin()
    local mine, id = IB.Ledger.Mine()
    local old = mine.progress or savedSession(id)
    if old and time() - old.last <= AWAY then
        session, mine.progress = old, old
        since = GetTime()
    else
        newSession()
    end
    track()
end

-- Writes down the time played so far. The game saves the record at a reload.
local function pause()
    session.played, session.last = played(), time()
    since = nil
end

local function xpOff()
    return type(IsXPUserDisabled) == "function" and IsXPUserDisabled() == true
end

local function xpCell(get)
    if topLevel() then
        return nil
    end
    local now = readXP()
    if not now then
        return nil
    elseif now.secret then
        return { icon = "xp", label = "XP", bar = { value = now.xp, max = now.max, color = NORMAL } }
    end
    return {
        icon = "xp",
        label = "XP",
        text = get("xpText") ~= false and math.floor(now.xp / now.max * 100) .. "%" or nil,
        dim = xpOff(),
        bar = {
            value = now.xp,
            max = now.max,
            color = xpOff() and "OFF" or now.rested > 0 and RESTED or NORMAL,
        },
    }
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
    tip:Text("Blue bar: you are rested, and what you kill gives more XP. Purple: you are not.", "OFF")
end

-- ---------------------------------------------------------------------------------------------
-- The item
-- ---------------------------------------------------------------------------------------------

local function cells(get)
    local out, short = {}, IB.Upright("stats")
    for _, stat in ipairs(STATS) do
        local got = picked(get, stat.key) and valueOf(stat)
        if got then
            local cell = { icon = stat.icon, label = stat.name }
            if got.value then
                cell.text = words(stat, got.value, short)
            elseif got.old then
                cell.text, cell.dim = words(stat, got.old, short), true
            else
                cell.secret = got.secret
            end
            out[#out + 1] = cell
        end
    end
    if get("xp") ~= false then
        out[#out + 1] = xpCell(get)
    end
    if not out[1] then
        local level = UnitLevel("player")
        out[1] = { icon = "xp", label = "Level", secret = level }
        if isPlain(level) then
            out[1].text, out[1].secret = tostring(level), nil
        end
    end
    return out
end

-- The worn pieces that give a stat, the most first.
local function gearRows(stat)
    local rows = {}
    if not stat.gear or type(GetInventoryItemLink) ~= "function" then
        return rows
    end
    for slot = 1, SLOTS do
        local link = GetInventoryItemLink("player", slot)
        local gives = not issecretvalue(link) and link and C_Item.GetItemStats(link)
        local amount = not issecretvalue(gives) and type(gives) == "table" and gives[stat.gear]
        if isPlain(amount) and amount ~= 0 then
            rows[#rows + 1] = {
                icon = C_Item.GetItemIconByID(link),
                left = C_Item.GetItemNameByID(link) or link,
                right = string.format("%+d", amount),
                amount = amount,
                slot = slot,
            }
        end
    end
    table.sort(rows, function(a, b)
        if a.amount ~= b.amount then
            return a.amount > b.amount
        end
        return a.slot < b.slot
    end)
    return rows
end

local function statPart(tip, get, stat)
    local got = valueOf(stat)
    if not got then
        return
    end
    tip:Head(stat.name)
    local row = { icon = stat.icon, left = stat.name }
    if got.value then
        row.right = words(stat, got.value)
    elseif got.old then
        row.right, row.dim = words(stat, got.old), true
    else
        row.right = got.secret
    end
    tip:Row(row)
    if got.old then
        tip:Text("From before the fight: the game hides it now.", "OFF")
    end
    tip:Text(DOES[stat.key])
    if got.bonus and got.bonus ~= 0 then
        tip:Row({
            left = "Base " .. big(got.base) .. ", from gear and effects",
            right = string.format("%+d", got.bonus),
            rightColor = got.bonus > 0 and "GOOD" or "BAD",
        })
    end
    local change = got.value and got.value - session.first[stat.key] or 0
    if math.abs(change) >= (stat.percent and 0.1 or 1) then
        tip:Row({
            left = "Change this session",
            right = string.format(stat.percent and "%+.1f%%" or "%+d", change),
            rightColor = change > 0 and "GOOD" or "BAD",
        })
    end
    if get("gear") ~= false then
        tip:List(gearRows(stat), PIECES)
    end
end

local function tooltip(tip, get)
    local level = UnitLevel("player")
    if isPlain(level) then
        level = "Level " .. level
    end
    tip:Title("Character", level)
    if get("xp") ~= false then
        xpPart(tip)
    end
    for _, stat in ipairs(STATS) do
        if picked(get, stat.key) then
            statPart(tip, get, stat)
        end
    end
    tip:Head(nil)
    if not InCombatLockdown() then
        tip:Click("Click: open your character")
    end
end

local function options()
    local rows = {
        {
            type = "toggle",
            key = "xp",
            label = "XP bar",
            desc = "How far you are to the next level. It goes away at the highest level.",
            default = true,
        },
        {
            type = "toggle",
            key = "xpText",
            label = "XP in percent",
            desc = "The number beside the XP bar.",
            default = true,
            disabled = function(read)
                return read("xp") == false
            end,
        },
    }
    for _, stat in ipairs(STATS) do
        rows[#rows + 1] = {
            type = "toggle",
            key = stat.key,
            label = stat.name,
            desc = DOES[stat.key],
            default = usual(stat.key),
        }
    end
    rows[#rows + 1] = {
        type = "toggle",
        key = "gear",
        label = "Gear in the tooltip",
        desc = "Names the worn pieces that give each stat.",
        default = true,
    }
    return rows
end

IB.Register({
    id = "stats",
    name = "Stats and XP",
    icon = "xp",
    events = {
        "PLAYER_XP_UPDATE",
        "PLAYER_LEVEL_UP",
        "UPDATE_EXHAUSTION",
        "PLAYER_UPDATE_RESTING",
        "ENABLE_XP_GAIN",
        "DISABLE_XP_GAIN",
        "PLAYER_ENTERING_WORLD",
        "PLAYER_LOGOUT",
        "PLAYER_EQUIPMENT_CHANGED",
        "COMBAT_RATING_UPDATE",
        "PLAYER_TALENT_UPDATE",
        "ADDON_RESTRICTION_STATE_CHANGED",
        { "UNIT_STATS", "player" },
        { "UNIT_RESISTANCES", "player" },
        { "UNIT_ATTACK_POWER", "player" },
        { "UNIT_MAXHEALTH", "player" },
    },
    event = function(event, isLogin)
        if event == "PLAYER_LOGOUT" then
            IB.Ledger.Mine() -- the gold, which other characters see
            pause()
            return false
        elseif event == "PLAYER_ENTERING_WORLD" then
            if isLogin == true then
                newSession()
            end
            track()
        elseif event == "PLAYER_XP_UPDATE" then
            track()
        end
    end,
    start = begin,
    -- What comes in while the item is on no bar is not counted, nor is that time.
    stop = function()
        pause()
        session.xp, session.max, session.maxLate = nil, nil, nil
    end,
    defaults = { xp = true, xpText = true, gear = true },
    options = options,
    available = function()
        return type(UnitStat) == "function" and type(UnitXP) == "function"
    end,
    cells = cells,
    tip = tooltip,
    click = function(button)
        if button == "LeftButton" and not InCombatLockdown() and type(ToggleCharacter) == "function" then
            ToggleCharacter("PaperDollFrame")
        end
    end,
})
