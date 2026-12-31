-- The one channel over which Lustre talks to Lustre: hidden AddOn messages to the group or the guild, never chat.
-- It has no page and no switch: whoever calls Send has asked its own switch first.
--
--   ns.Share.Send(kind, payload, where, latest, may, gone)   true when it is sent or waits for its turn; else false
--                       and why.
--                       kind = letters and digits, 16 at most. payload = 200 bytes at most, no "|" and no line
--                       breaks; join its fields with ";". where = "PARTY" (party, raid or instance group) or "GUILD".
--                       latest = "latest": it takes the place of a waiting one of the same kind and where
--                       may = a function, asked again right before it goes out: false drops it. Give one that asks
--                       the switch, because DaylightUI tells of a changed switch only after a fight
--                       gone = a function, called once the game has taken the message; never for one that is dropped
--   ns.Share.On(kind, fn)   fn(sender, payload, where) for each message of others, never for our own. sender is a
--                       name as the game gives it. Answers a function that stops listening. After an error fn hears
--                       nothing more until a reload; the other listeners do
--   ns.Share.CanSend(where)   true, or false and why
--   ns.Share.Drop(kind)       forgets what still waits, for a feature that is switched off
--   ns.Share.UnitName(unit), ns.Share.SenderName(sender)   the same name for the same person, or nil
--   ns.Share.IsMe(sender)
--
-- On the wire: "1|<kind>|<payload>". A new version of a payload gets a new kind, so that older ones drop it. What
-- comes in was written by a stranger: only its form is checked here, so fn must check every field.
--
-- The game lets ten messages a prefix through and then one a second, and drops the rest. We stay below that.
local _, ns = ...
if not ns.me then
    return
end

local PREFIX = "LustreShare" -- the game takes 16 bytes at most
local VERSION = "1"
local LONGEST, LONGEST_KIND = 200, 16
local BURST, GAP = 3, 1 -- so many at once, then one in so many seconds
local HOLD = 5 -- seconds until the next try while the game takes none
local OLD = 60 -- seconds after which a waiting message is worth nothing
local MOST = 20 -- waiting messages

local Share = {}
ns.Share = Share

-- Where a message came from, in the words of Send. Not in here: whispers, which a stranger could send.
local WHERE = { PARTY = "PARTY", RAID = "PARTY", INSTANCE_CHAT = "PARTY", GUILD = "GUILD" }

local function plain(value)
    if not issecretvalue(value) then
        return value
    end
end

-- ---------------------------------------------------------------------------------------------
-- Names
-- ---------------------------------------------------------------------------------------------

local function joined(name, surname)
    name, surname = plain(name), plain(surname)
    if type(name) ~= "string" or name == "" then
        return nil
    elseif type(surname) ~= "string" or surname == "" then
        return name
    end
    local consts = type(Constants) == "table" and Constants.CharacterNameSeparatorConsts
    return name .. (consts and consts.CHARACTERNAME_SURNAME_SEPARATOR or " ") .. surname
end

--- A character's whole name. On Forever UnitName gives the surname second, not the realm; the player's own may come in
--- one piece.
function Share.UnitName(unit)
    return joined(UnitName(unit))
end

--- The same for a sender, without the realm: UnitName never tells it.
function Share.SenderName(sender)
    sender = plain(sender)
    if type(sender) == "string" then
        return string.match(sender, "^([^%-]+)")
    end
end

--- Whether a sender is the player; the game gives our own messages back. Another realm's namesake is not us.
function Share.IsMe(sender)
    if Share.SenderName(sender) ~= Share.UnitName("player") then
        return false
    end
    local realm = string.match(sender, "%-(.+)$")
    return realm == nil or realm == plain(GetNormalizedRealmName())
end

-- ---------------------------------------------------------------------------------------------
-- Hearing
-- ---------------------------------------------------------------------------------------------

local listeners, count = {}, 0 -- kind -> { [handle] = guarded fn }
local ear, registered

local function hear(_, _, prefix, text, channel, sender)
    if issecretvalue(prefix) or prefix ~= PREFIX then
        return
    end
    text, channel, sender = plain(text), plain(channel), plain(sender)
    if type(text) ~= "string" or type(sender) ~= "string" or type(channel) ~= "string" then
        return
    end
    local version, kind, payload = string.match(text, "^(%d+)|(%w+)|([^|%c]*)$")
    local where = WHERE[channel]
    if version ~= VERSION or not where or not listeners[kind] or #payload > LONGEST then
        return
    elseif sender == "" or string.find(sender, "[|%c]") or Share.IsMe(sender) then
        return
    end
    local now = {}
    for _, fn in pairs(listeners[kind]) do
        now[#now + 1] = fn -- one of them may stop listening
    end
    for _, fn in ipairs(now) do
        fn(sender, payload, where)
    end
end

local function open()
    if not (type(C_ChatInfo) == "table" and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function") then
        return
    end
    if not registered then
        registered = true
        local ok, result = ns.Try(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
        local results = Enum and Enum.RegisterAddonMessagePrefixResult or {}
        if ok and (result == results.InvalidPrefix or result == results.MaxPrefixes) and result ~= nil then
            ns.Report("Lustre cannot hear other Lustre users: the game refused the prefix (" .. tostring(result) .. ")")
        end
    end
    if not ear then
        ear = CreateFrame("Frame")
        ear:SetScript("OnEvent", function(...)
            ns.Try(hear, ...)
        end)
    end
    ear:RegisterEvent("CHAT_MSG_ADDON")
end

function Share.On(kind, fn)
    assert(type(kind) == "string" and string.match(kind, "^%w+$") and #kind <= LONGEST_KIND, "a kind is a short word")
    assert(type(fn) == "function", "a listener is a function")
    local handle = {}
    local function off()
        if listeners[kind] and listeners[kind][handle] then
            listeners[kind][handle] = nil
            if next(listeners[kind]) == nil then
                listeners[kind] = nil
            end
            count = count - 1
            if count == 0 and ear then
                ear:UnregisterAllEvents()
            end
        end
    end
    listeners[kind] = listeners[kind] or {}
    listeners[kind][handle] = ns.Guard("shareError_" .. kind, off)(fn)
    count = count + 1
    if count == 1 then
        open()
    end
    return off
end

-- ---------------------------------------------------------------------------------------------
-- Sending
-- ---------------------------------------------------------------------------------------------

local function groupChannel()
    if type(LE_PARTY_CATEGORY_INSTANCE) == "number" and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    elseif IsInRaid() then
        return "RAID"
    elseif IsInGroup() then
        return "PARTY"
    end
end

-- The channel for a message now; or nil, why, and whether it is worth waiting.
local function channelFor(where)
    if not (type(C_ChatInfo) == "table" and type(C_ChatInfo.SendAddonMessage) == "function") then
        return nil, "the game has no AddOn messages"
    elseif where ~= "PARTY" and where ~= "GUILD" then
        return nil, "no such place"
    end
    local channel
    if where == "PARTY" then
        channel = groupChannel()
    else
        channel = IsInGuild() and "GUILD" or nil
    end
    if not channel then
        return nil, where == "PARTY" and "you are in no group" or "you are in no guild"
    end
    local asks = C_ChatInfo.InChatMessagingLockdown
    -- Anything but a clear "no" counts as a restriction.
    if type(asks) == "function" and plain(asks()) ~= false then
        return nil, "the game takes no messages now", true
    end
    return channel
end

function Share.CanSend(where)
    local channel, why = channelFor(where)
    if channel then
        return true
    end
    return false, why
end

local queue = {} -- { kind, where, text, latest, may, gone, at }, the oldest first
local tokens, filled = BURST, nil -- how many may go at once, and when that was counted
local timer

local function refill()
    local now = GetTime()
    if filled then
        tokens = math.min(BURST, tokens + math.max(0, now - filled) / GAP)
    end
    filled = now
end

local function wait(seconds)
    if not timer then
        timer = C_Timer.NewTimer(seconds, function()
            timer = nil
            Share.Flush()
        end)
    end
end

-- "done", or "later" when the game wants a pause; and whether the game took it.
local function post(channel, message)
    local ok, result = ns.Try(C_ChatInfo.SendAddonMessage, PREFIX, message.text, channel)
    local results = Enum and Enum.SendAddonMessageResult
    if ok and results and result ~= nil then
        if
            result == results.AddonMessageThrottle
            or result == results.ChannelThrottle
            or result == results.AddOnMessageLockdown
        then
            return "later"
        end
    end
    -- Sent, or refused for good: the group or the guild is gone.
    return "done", ok and result == (results and results.Success or 0)
end

-- After an error in its question it does not go out.
local function allowed(message)
    if not message.may then
        return true
    end
    local ok, answer = ns.Try(message.may)
    return ok and answer == true
end

--- Sends what waits, as far as we may; the timer calls it again for the rest.
function Share.Flush()
    refill()
    local held = {} -- where -> true: that one waits, the other does not
    local i = 1
    while queue[i] do
        local message = queue[i]
        if GetTime() - message.at > OLD or not allowed(message) then
            table.remove(queue, i)
        elseif held[message.where] then
            i = i + 1
        else
            local channel, _, later = channelFor(message.where)
            if not channel and not later then
                table.remove(queue, i)
            elseif not channel then
                held[message.where] = true
                i = i + 1
            elseif tokens < 0.99 then -- a timer may come a moment early
                wait(GAP)
                return
            else
                tokens = math.max(0, tokens - 1)
                local state, taken = post(channel, message)
                if state == "later" then
                    held[message.where] = true
                    i = i + 1
                else
                    table.remove(queue, i)
                    if taken and message.gone then
                        ns.Try(message.gone)
                    end
                end
            end
        end
    end
    if queue[1] then
        wait(HOLD)
    end
end

local function check(kind, payload)
    if issecretvalue(kind) or issecretvalue(payload) then
        return "a hidden value cannot be sent"
    elseif type(kind) ~= "string" or not string.match(kind, "^%w+$") or #kind > LONGEST_KIND then
        return "a kind is a short word"
    elseif type(payload) ~= "string" then
        return "a message is text"
    elseif #payload > LONGEST then
        return "the message is too long"
    elseif string.find(payload, "[|%c]") then
        return "the message has signs that cannot be sent"
    end
end

function Share.Send(kind, payload, where, latest, may, gone)
    local wrong = check(kind, payload)
    if wrong then
        return false, wrong
    end
    local channel, why = channelFor(where)
    if not channel then
        return false, why
    end
    local text = string.format("%s|%s|%s", VERSION, kind, payload)
    if latest then
        for _, message in ipairs(queue) do
            if message.latest and message.kind == kind and message.where == where then
                message.text, message.may, message.gone, message.at = text, may, gone, GetTime()
                return true
            end
        end
    end
    if #queue >= MOST then
        return false, "too many messages wait"
    end
    latest = latest and true or nil
    queue[#queue + 1] =
        { kind = kind, where = where, text = text, latest = latest, may = may, gone = gone, at = GetTime() }
    if not timer then
        Share.Flush()
    end
    return true
end

function Share.Drop(kind)
    for i = #queue, 1, -1 do
        if queue[i].kind == kind then
            table.remove(queue, i)
        end
    end
    if not queue[1] and timer then
        timer:Cancel()
        timer = nil
    end
end
