-- An Info Bar item (docs/plan/info-bar.md): how far each member of the group is to the next level.
--
-- The game tells an AddOn only our own XP. So a member's comes from, in this order: the game, should it know; the
-- member's own Lustre, over ns.Share; another AddOn that tells it to the party (InfoBar/PolestarXP.lua). Without any
-- of them the tooltip says so.
--
-- What we send, only while the item is on a shown bar and its switch is on:
--   "xp"      "<level>;<XP>;<XP this level needs>", and 0;0 at the highest level. More fields may follow later
--   "xpask"   nothing: "tell me yours". Sent once after joining. Everyone answers once, each at another moment, and
--             in a raid only those of the same raid group, for only they are shown
-- The first time the game takes our XP, one line in chat says so, once per account.
local _, ns = ...
if not ns.me then
    return
end

local IB, API, Share = ns.InfoBar, ns.API, ns.Share

local ID = "partyxp"
local OWN, OTHERS = { 0.62, 0.42, 0.86 }, { 0.34, 0.6, 0.96 } -- the bars
local GAP, RAID_GAP = 5, 30 -- seconds between two messages of ours: always, and for new XP in a raid
local AGAIN = 30 -- seconds until the next try when the game takes no messages
local OLD = 600 -- seconds after which a number is dimmed
local MOST = 80 -- senders we remember
local TOP_LEVEL = 999 -- more is not a level
local SHARE = "Share your XP with your group" -- the switch, on the page and in chat

local function plain(value)
    if not issecretvalue(value) then
        return value
    end
end

local function number(value)
    value = plain(value)
    return type(value) == "number" and value == value and value >= 0 and value < 1e9 and value or nil
end

-- 12345 -> "12,345"
local function big(value)
    local text = tostring(math.floor(value + 0.5))
    local count
    repeat
        text, count = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
    until count == 0
    return text
end

local function isTop(level)
    local top = number(GetMaxPlayerLevel())
    return level ~= nil and top ~= nil and top > 0 and level >= top
end

local function ownTop()
    local rules = GameRulesUtil
    if type(rules) == "table" and type(rules.IsPlayerAtEffectiveMaxLevel) == "function" then
        if plain(rules.IsPlayerAtEffectiveMaxLevel()) == true then
            return true
        end
    end
    return isTop(number(UnitLevel("player")))
end

-- ---------------------------------------------------------------------------------------------
-- What others told
-- ---------------------------------------------------------------------------------------------

-- Whole name -> { level, xp, max, top, at }, from Lustre and from the other AddOn.
local lustre, other = {}, {}

local function forget()
    lustre, other = {}, {}
end

local function keep(list, sender, entry)
    local name = Share.SenderName(sender)
    if not name then
        return
    end
    if not list[name] then
        local count, oldest = 0, nil
        for one, its in pairs(list) do
            count = count + 1
            if not oldest or its.at < list[oldest].at then
                oldest = one
            end
        end
        if count >= MOST then
            list[oldest] = nil -- people come and go in a long raid: who is here now counts
        end
    end
    entry.at = GetTime()
    list[name] = entry
    IB.Refresh(ID)
end

local function hearXP(sender, payload, where)
    if where ~= "PARTY" then
        return
    end
    local level, xp, max, rest = string.match(payload, "^(%d+);(%d+);(%d+)(.*)$")
    if not level or #level > 3 or #xp > 9 or #max > 9 or rest ~= "" and string.sub(rest, 1, 1) ~= ";" then
        return
    end
    level, xp, max = tonumber(level), tonumber(xp), tonumber(max)
    if level >= 1 and level <= TOP_LEVEL and xp <= max then
        keep(lustre, sender, { level = level, xp = xp, max = max, top = max == 0 })
    end
end

local function hearOther(sender, level, percent)
    if not Share.IsMe(sender) then
        keep(other, sender, { level = level, xp = percent, max = 100, share = true })
    end
end

-- ---------------------------------------------------------------------------------------------
-- What we tell
-- ---------------------------------------------------------------------------------------------

local on = false -- between start and stop
local ask, answer = false, false -- a question or an answer of ours is due
local lastText, lastSent
local timer, due
local plan
local guard = ns.Guard("partyXPError", function()
    IB.BreakItem(ID)
end)

local function halt()
    if timer then
        timer:Cancel()
        timer = nil
    end
    ask, answer = false, false
    Share.Drop("xp")
    Share.Drop("xpask")
end

local function sharing()
    return on and IB.ItemGet(ID, "share") == true
end

-- Our own message, or nil while the game hides something of it.
local function ownText()
    local level = number(UnitLevel("player"))
    if not level or level < 1 then
        return nil
    elseif ownTop() then
        return string.format("%d;0;0", level)
    end
    local xp, max = number(UnitXP("player")), number(UnitXPMax("player"))
    if xp and max and max > 0 and xp <= max then
        return string.format("%d;%d;%d", level, xp, max)
    end
end

-- It is kept with the ledger, which all characters share and "Reset page" leaves alone.
local function sayOnce()
    local told = IB.Ledger.Shelf().told
    if not told[ID] then
        told[ID] = true
        ns.Say(
            "Party XP shares your level and XP with your group. You can turn this off in Lustre's settings: "
                .. 'page "Info Bar", item "Party XP", "'
                .. SHARE
                .. '".'
        )
    end
end

local tell = guard(function()
    timer = nil
    if not sharing() or not IsInGroup() then
        ask, answer = false, false
        return
    end
    local text = ownText()
    if not text or text == lastText and not (ask or answer) then
        return
    end
    local gap = (ask or answer or not IsInRaid()) and GAP or RAID_GAP
    local early = lastSent and lastSent + gap - GetTime() or 0
    if early > 0 then
        plan(early)
        return
    end
    local sent = Share.Send("xp", text, "PARTY", "latest", sharing, sayOnce)
    if not sent or ask and not Share.Send("xpask", "", "PARTY", "latest", sharing) then
        plan(AGAIN) -- the game takes none now, as in a boss fight
        return
    end
    lastText, lastSent = text, GetTime()
    ask, answer = false, false
end)

-- Sends in so many seconds, or sooner when that was planned before.
function plan(seconds)
    if not sharing() or not IsInGroup() then
        return
    end
    local at = GetTime() + seconds
    if timer then
        if due <= at then
            return
        end
        timer:Cancel()
    end
    due = at
    timer = C_Timer.NewTimer(seconds, tell)
end

-- After joining: tells ours and asks for theirs. The group may not be complete yet, so not at once.
local function hello()
    ask = true
    plan(1 + math.random() * 2)
end

local function hearAsk(sender, _, where)
    if where ~= "PARTY" or not sharing() then
        return
    end
    if IsInRaid() then
        local name, near = Share.SenderName(sender), false
        for i = 1, number(GetNumSubgroupMembers()) or 0 do
            near = near or Share.UnitName("party" .. i) == name
        end
        if not near then
            return
        end
    end
    answer = true
    plan(1 + math.random() * 4) -- not all in one moment
end

ns.OnSetting("infoBar.items." .. ID .. ".share", function(value)
    if value == false then
        halt()
    elseif on then
        lastText = nil
        hello()
    end
end)

-- ---------------------------------------------------------------------------------------------
-- The tooltip
-- ---------------------------------------------------------------------------------------------

local function classColor(unit)
    local token = plain((UnitClassBase(unit)))
    if type(token) == "string" then
        local r, g, b = API.ClassColor(token)
        return r and { r, g, b } or nil
    end
end

-- A member's XP as the game knows it, or nil. It answers 0 for others, or maybe ours: neither is theirs.
local function fromGame(unit)
    local xp, max = number(UnitXP(unit)), number(UnitXPMax(unit))
    if not (xp and max) or xp == 0 or xp > max then
        return nil
    elseif xp == number(UnitXP("player")) and max == number(UnitXPMax("player")) then
        return nil
    end
    return { xp = xp, max = max }
end

local function isOld(entry, level)
    return GetTime() - entry.at > OLD or level ~= nil and level ~= entry.level
end

-- What we know of a member: { xp, max, top, share, level }, whom it is from, and whether it is old.
local function find(unit, level)
    local entry = fromGame(unit)
    if entry then
        return entry, nil, false
    end
    local name = Share.UnitName(unit)
    local first, second = name and lustre[name], name and other[name]
    if first and (not second or not isOld(first, level) or isOld(second, level)) then
        return first, "Lustre", isOld(first, level)
    elseif second then
        return second, IB.PolestarXP.name, isOld(second, level)
    end
end

local function percent(get, xp, max)
    local done = math.floor(xp / max * 100)
    if get("amount") == "left" then
        return (100 - done) .. "% left"
    end
    return done .. "% done"
end

local function row(tip, unit, level, right, dim)
    local name = Share.UnitName(unit)
    if not name then
        name = UnitName(unit) -- hidden: shown alone
    elseif level then
        name = string.format("%s  %d", name, level)
    end
    tip:Row({ left = name, right = right, color = classColor(unit), dim = dim })
end

local function ownRow(tip, get)
    local level = number(UnitLevel("player"))
    if ownTop() then
        row(tip, "player", level, "max level")
        return
    end
    local xp, max = UnitXP("player"), UnitXPMax("player")
    if issecretvalue(xp) or issecretvalue(max) then
        row(tip, "player", level)
        tip:Bar(xp, max, nil, OWN)
    elseif number(xp) and number(max) and max > 0 then
        row(tip, "player", level, percent(get, xp, max))
        tip:Bar(xp, max, big(xp) .. " / " .. big(max), OWN)
    else
        row(tip, "player", level)
    end
end

-- Answers what the lines below have to explain: "none" or "old".
local function memberRow(tip, get, unit)
    local level = number(UnitLevel(unit))
    level = level and level > 0 and level or nil
    local away = plain(UnitIsConnected(unit)) == false
    local entry, from, old = find(unit, level)
    level = level or entry and entry.level
    if isTop(level) or entry and entry.top and not old then
        row(tip, unit, level, "max level", away)
        return nil
    elseif not entry or entry.top then
        row(tip, unit, level, away and "offline" or "XP not shared", true)
        return not away and "none" or nil
    end
    row(tip, unit, level, percent(get, entry.xp, entry.max) .. (away and ", offline" or ""), old or away)
    local words = not entry.share and big(entry.xp) .. " / " .. big(entry.max) or nil
    if from then
        words = (words and words .. ", " or "") .. "from " .. from
    end
    tip:Bar(entry.xp, entry.max, words, (old or away) and "OFF" or OTHERS)
    return old and "old" or nil
end

local function tooltip(tip, get)
    tip:Title("Party XP")
    ownRow(tip, get)
    if not IsInGroup() then
        tip:Text("You are in no group.")
        return
    end
    local near = number(GetNumSubgroupMembers()) or 0
    local found = {}
    for i = 1, near do
        found[memberRow(tip, get, "party" .. i) or ""] = true
    end
    if IsInRaid() then
        -- In a raid the party is our own raid group.
        tip:More((number(GetNumGroupMembers()) or 0) - near - 1)
        tip:Text("Only your own raid group is listed.", "OFF")
    end
    tip:Head(nil)
    if found.none then
        tip:Text("Seen are those who use Lustre too and have this item on.", "OFF")
    end
    if found.old then
        tip:Text("Gray: from a while ago, or from before a new level.", "OFF")
    end
    if not get("share") then
        tip:Text("You do not share your own XP.", "OFF")
    elseif on and not Share.CanSend("PARTY") then
        tip:Text("The game lets AddOns send nothing here, so numbers may be old.", "WARN")
    end
end

-- ---------------------------------------------------------------------------------------------
-- The item
-- ---------------------------------------------------------------------------------------------

local stops = {}
local grouped = false

IB.Register({
    id = ID,
    name = "Party XP",
    label = "Party XP",
    icon = "xp",
    events = {
        "PLAYER_XP_UPDATE",
        "PLAYER_LEVEL_UP",
        "GROUP_ROSTER_UPDATE",
        "GROUP_JOINED",
        { "UNIT_LEVEL", "party1", "party2", "party3", "party4" },
        { "UNIT_CONNECTION", "party1", "party2", "party3", "party4" },
        "PLAYER_ENTERING_WORLD",
        "ADDON_RESTRICTION_STATE_CHANGED",
    },
    event = function(event)
        local now = IsInGroup() == true
        if not now then
            if grouped then
                forget()
                halt()
                lastText = nil
            end
        elseif not grouped or event == "GROUP_JOINED" then
            hello()
        elseif event ~= "GROUP_ROSTER_UPDATE" and not string.find(event, "^UNIT_") then
            plan(1) -- only a change goes out
        end
        grouped = now
    end,
    start = function()
        on, lastText = true, nil
        stops[1] = Share.On("xp", hearXP)
        stops[2] = Share.On("xpask", hearAsk)
        stops[3] = IB.PolestarXP.On(hearOther)
        grouped = IsInGroup() == true
        if grouped then
            hello()
        end
    end,
    stop = function()
        on = false
        halt()
        for i, off in pairs(stops) do
            stops[i] = nil
            off()
        end
        forget()
    end,
    defaults = { words = true, amount = "done", share = true },
    options = function()
        return {
            {
                type = "toggle",
                key = "words",
                label = "Words beside the icon",
                desc = '"Party XP" after the icon.',
                disabled = function(get)
                    return get("show") == "label"
                end,
            },
            {
                type = "dropdown",
                key = "amount",
                label = "Percent",
                values = { done = "Of the level done", left = "Left to the next level" },
                order = { "done", "left" },
            },
            {
                type = "toggle",
                key = "share",
                label = SHARE,
                desc = "Sends your level, your XP and the XP this level needs to your party or raid, in a hidden "
                    .. "message that Lustre reads there. After you join, it also asks the others for theirs. Only "
                    .. "while this item is on a bar that is shown. Off: nothing is sent, and you still see what "
                    .. "others share.",
            },
        }
    end,
    available = function()
        return type(UnitXP) == "function" and type(UnitXPMax) == "function"
    end,
    cells = function(get)
        local cell = { label = false, dim = not IsInGroup() }
        if get("show") == "label" then
            cell.icon, cell.text = false, "Party XP"
        elseif get("words") then
            cell.text = "Party XP"
        end
        return { cell }
    end,
    tip = tooltip,
})
