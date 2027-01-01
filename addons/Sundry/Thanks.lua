-- Thanks for a buff (docs/plan/helpers-addon.md): a small card shows who gave you a buff. You can answer in three ways,
-- each with a switch of its own: an emote on a click on the card, a whisper by itself, and your own buff back.
--
--   Thanks.lua       who it was, the limits, the whisper and the emote
--   ThanksCard.lua   the card
--   ThanksBack.lua   the buff back: the one secure button
--   ThanksEditor.lua the window in which the player changes the messages
--   ThanksPage.lua   the rows on the options page
--
-- Only the game can show whether it names a stranger, lets an AddOn whisper without a click, and casts on a stranger
-- from our button. So each way asks for an answer after it acted. When the game refuses, only that way stands aside
-- (Thanks.PutAside), and the page says so. Turning its switch on again tries anew.
-- Names and ids of players go into no error and no report. SundryCharDB.thanks keeps for ten minutes who was thanked,
-- by id, so that a reload does not thank twice:  { people = { [guid] = time() }, sent = { time(), ... } }
local _, ns = ...

if not ns.me then
    return
end

local REST = 600 -- seconds in which nobody is thanked twice
local MOST, MINUTE = 3, 60 -- messages, emotes among them, in so many seconds
local LASTS = 60 -- a buff lasts at least so long: no heal over time, and no aura of somebody who walks by
local RENEWED = 30 -- seconds that a buff you had must gain to count as given again
local SETTLE = 3 -- seconds after a loading screen in which buffs only come back
local ANSWER = 4 -- seconds the game has to say that a whisper went out
local MISSES = 2 -- so many times without any answer, and that way stands aside
local BYTES = 255 -- the most the game takes in one message
local MOST_BUFFS = 60

local OURS = table.concat({
    "Thank you for the {buff}!",
    "Thanks, {name}!",
    "Much appreciated, {name}.",
    "The {buff} helps a lot. Thanks!",
    "Thank you, and safe travels!",
    "Thanks, {name}! The boars around here will regret this.",
    "Thank you! I shall now make poor choices with more confidence.",
    "{buff}! Suddenly I feel overdressed for this quest. Thanks!",
    "Thanks for the {buff}! That crab looked tougher than me.",
    "Much better. I was running on stale bread and hope. Thanks!",
    "Thank you, {name}! May your bags never be full.",
    "Thank you! I'll tell the murlocs you said hello.",
    "My armor is still shabby, but I feel magnificent. Thanks, {name}!",
    "Thanks for the {buff}! I promise to waste it on something silly.",
    "Thanks for the {buff}! And I didn't even sneeze.",
    "Thanks, {name}! I'd share my lunch, but it is mostly spider.",
    "I feel stronger already. Or that was the cheese. Thanks, {name}!",
    "Thank you! If I fall off a cliff now, I'll do it with style.",
    "Thanks for the {buff}! The wolves have filed a complaint.",
    "Thanks! My plan was to run away. Now I have a second plan.",
    "Thank you, {name}! I owe you one. I'll write it down and lose the note.",
    "Thanks! I was exactly one {buff} short of impressive.",
    "Thanks, {name}! You work better than my lucky rabbit's foot.",
    "Thanks for the {buff}! I'll try to look like I deserve it.",
    "Thank you! May your flights be short and your loot be shiny.",
    "Your mother raised you well, {name}. Thanks for the {buff}!",
    "Thanks, {name}! I'll name my next fish after you.",
    "{buff}! My boots feel braver already. Thank you!",
    "Thank you, {name}! Somewhere a kobold just got nervous.",
    "Thanks for the {buff}! I had been counting on good looks alone.",
}, "\n")

local helper = ns.Helper("thanks", {
    name = "Thanks for a buff",
    page = "players",
    search = "thank you manners emote whisper buff back card stranger message",
    line = "A small card shows who gave you a buff. Choose below how you thank them: each way works by itself.",
    defaults = {
        thanksEmote = false,
        thanksEmoteKind = "THANK",
        thanksWhisper = false,
        thanksMessages = OURS, -- one on each line. Not a table: DaylightUI would fill what you removed with ours again
        thanksBuff = false,
        thanksWho = "everyone", -- or "strangers"
        thanksSize = 0.65, -- of the card. 1 is the size it was first made in
    },
})

local Thanks = { helper = helper }
ns.Thanks = Thanks

-- The game's emotes that fit, with the words on the card before and after the click.
Thanks.EMOTES = {
    { "THANK", "Thank", "Click to thank them", "You thanked them." },
    { "BOW", "Bow", "Click to bow to them", "You bowed to them." },
    { "CHEER", "Cheer", "Click to cheer at them", "You cheered at them." },
    { "CURTSEY", "Curtsey", "Click to curtsey to them", "You curtseyed to them." },
    { "HUG", "Hug", "Click to hug them", "You hugged them." },
    { "PRAISE", "Praise", "Click to praise them", "You praised them." },
    { "SALUTE", "Salute", "Click to salute them", "You saluted them." },
    { "SMILE", "Smile", "Click to smile at them", "You smiled at them." },
    { "WAVE", "Wave", "Click to wave at them", "You waved at them." },
}

function Thanks.Emotion()
    local picked = ns.Get("thanksEmoteKind")
    for _, emote in ipairs(Thanks.EMOTES) do
        if emote[1] == picked then
            return emote
        end
    end
    return Thanks.EMOTES[1]
end

-- An answer of the game's we may read, and it is yes.
local function yes(answer)
    return not issecretvalue(answer) and answer ~= nil and answer ~= false
end
Thanks.Yes = yes

--- Hears events of the player's own unit only: helper.On hears them for everybody. Opened and closed by whoever asks.
function Thanks.Ear(fn)
    local frame
    local ear, run = {}, helper.Guard(fn)
    function ear.Open(...)
        if not frame then
            frame = CreateFrame("Frame")
            frame:SetScript("OnEvent", function(_, ...)
                run(...)
            end)
        end
        for i = 1, select("#", ...) do
            frame:RegisterUnitEvent(select(i, ...), "player")
        end
    end
    function ear.Close()
        if frame then
            frame:UnregisterAllEvents()
        end
    end
    return ear
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The three ways, and when one stands aside
-- ---------------------------------------------------------------------------------------------------------------------

local WAYS = { emote = "thanksEmote", whisper = "thanksWhisper", buff = "thanksBuff" }
local aside = {} -- way -> why
local misses = {} -- way -> how often in a row the game gave no answer

local function offers(way)
    local chat = type(C_ChatInfo) == "table" and C_ChatInfo or {}
    if way == "emote" then
        return type(chat.PerformEmote) == "function"
    elseif way == "whisper" then
        return type(chat.SendChatMessage) == "function"
    end
    return type(C_UnitAuras.GetAuraDataBySpellName) == "function"
end

--- Why this way cannot be used, or nil.
function Thanks.Why(way)
    return not offers(way) and "The game does not offer this." or aside[way]
end

--- Whether the player wants this way, and the game lets us.
function Thanks.Has(way)
    return ns.Get(WAYS[way]) == true and Thanks.Why(way) == nil
end

function Thanks.PutAside(way, why)
    if not aside[way] then
        aside[way] = why .. " So Sundry has stopped doing it. To try again, turn this switch off and on."
        ns.RefreshPage()
    end
end

--- The game answered (true), or it gave no answer. Too many in a row, and the way stands aside.
function Thanks.Answered(way, answered, why)
    misses[way] = answered and 0 or (misses[way] or 0) + 1
    if misses[way] >= MISSES then
        Thanks.PutAside(way, why)
    end
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The limits
-- ---------------------------------------------------------------------------------------------------------------------

local function notes()
    local kept, now = ns.GetOwn("thanks"), time()
    if type(kept) ~= "table" or type(kept.people) ~= "table" or type(kept.sent) ~= "table" then
        kept = { people = {}, sent = {} }
        ns.SetOwn("thanks", kept)
    end
    -- One from the future is from before the clock was set: it goes too.
    local function old(at, seconds)
        return type(at) ~= "number" or at > now or now - at > seconds
    end
    for guid, at in pairs(kept.people) do
        if old(at, REST) then
            kept.people[guid] = nil
        end
    end
    for i = #kept.sent, 1, -1 do
        if old(kept.sent[i], MINUTE) then
            table.remove(kept.sent, i)
        end
    end
    return kept, now
end

-- True, and counted, when one more message may go out.
local function mayWrite()
    local kept, now = notes()
    if #kept.sent >= MOST then
        return false
    end
    kept.sent[#kept.sent + 1] = now
    return true
end

--- No card and no thanks here: a fight, an instance, a battleground, a raid, or where the game closed the chat.
function Thanks.Quiet()
    return InCombatLockdown()
        or yes((IsInInstance()))
        or yes(IsInRaid())
        or type(C_ChatInfo.InChatMessagingLockdown) == "function" and yes(C_ChatInfo.InChatMessagingLockdown())
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The whisper and the emote
-- ---------------------------------------------------------------------------------------------------------------------

--- The player's messages, in their order.
function Thanks.Messages()
    local list, saved = {}, ns.Get("thanksMessages")
    for line in string.gmatch(ns.IsText(saved) and saved or "", "[^\n]+") do
        line = strtrim(line)
        if line ~= "" then
            list[#list + 1] = line
        end
    end
    return list
end

--- What may stand in a message. The game refuses one with a bar of its own codes.
function Thanks.Clean(text)
    return strtrim((string.gsub(text, "[%c|]", "")))
end

local last, shown -- the message that went out last, and the last one that was only shown: none comes twice in a row

local function pick(before)
    local all, others = Thanks.Messages(), {}
    for _, line in ipairs(all) do
        if line ~= before then
            others[#others + 1] = line
        end
    end
    local from = #others > 0 and others or all -- a list of one has nothing else to offer
    return from[math.random(math.max(1, #from))]
end

local function written(line, person)
    local words = { name = person.name, buff = person.buff or "buff" }
    local text = Thanks.Clean((string.gsub(line, "{(%a+)}", words))) -- a word we do not know stays as it is
    while #text > BYTES do -- whole letters only
        text = string.gsub(text, "[%z\1-\127\192-\255][\128-\191]*$", "")
    end
    return text
end

--- One of the messages as a whisper would read, with your own name, or nil. It goes to nobody.
function Thanks.Preview()
    shown = pick(shown)
    return shown and written(shown, { name = UnitName("player"), buff = Thanks.Back.Example().name })
end

local sent = {} -- whispers the game has not answered yet: { person, text }

local NO_WHISPER = "The game did not let the whisper out without a click of yours."

local function whisper(person)
    if not Thanks.Has("whisper") or Thanks.Quiet() or yes(UnitIsAFK("player")) then
        return
    end
    local line = pick(last)
    if not line then
        return
    elseif not mayWrite() then
        Thanks.Card.Say(person, "No whisper: three a minute is the limit.")
        return
    end
    last = line
    local mine = { person = person, text = written(line, person) }
    sent[#sent + 1] = mine
    local ok = ns.Try(C_ChatInfo.SendChatMessage, mine.text, "WHISPER", nil, person.to)
    if not ok then
        Thanks.PutAside("whisper", "The game gave an error for the whisper.")
    end
    helper.After(ANSWER, function()
        for i, one in ipairs(sent) do
            if one == mine then
                table.remove(sent, i)
                Thanks.Card.Say(person, "The whisper did not go out.")
                Thanks.Answered("whisper", false, NO_WHISPER)
                return
            end
        end
    end)
end

-- The game says that a whisper of yours went out. Where it hides which one, it is taken for the oldest of ours.
local function onSent(text, ...)
    local guid = select(11, ...)
    for i, one in ipairs(sent) do
        if
            issecretvalue(text)
            or ns.IsText(text) and text == one.text
            or ns.IsText(guid) and guid == one.person.guid
        then
            table.remove(sent, i)
            Thanks.Answered("whisper", true)
            Thanks.Card.Say(one.person, "Whispered: " .. one.text, true)
            return
        end
    end
end

-- The game's own word for an action it keeps from AddOns. It names ours, and the call.
local function onBlocked(addon, call)
    if not (ns.IsText(addon) and addon == ns.ADDON and ns.IsText(call)) then
        return
    elseif string.find(call, "SendChatMessage", 1, true) then
        Thanks.PutAside("whisper", NO_WHISPER)
    elseif string.find(call, "Emote", 1, true) then
        Thanks.PutAside("emote", "The game does not let an AddOn do emotes.")
    else
        Thanks.Back.Blocked()
    end
end

--- The click on the card.
function Thanks.Emote(person)
    if not Thanks.Has("emote") or person.thanked or Thanks.Quiet() then
        return
    elseif not mayWrite() then
        Thanks.Card.Say(person, "Three a minute is the limit.")
        return
    end
    local emote = Thanks.Emotion()
    local ok, done = ns.Try(C_ChatInfo.PerformEmote, emote[1], person.name)
    done = ok and (issecretvalue(done) or yes(done)) and not aside.emote
    person.thanked = done
    Thanks.Answered("emote", done, "The game refused the emote.")
    Thanks.Card.Say(person, done and emote[4] or "The game refused the emote.", done)
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Who gave you a buff
-- ---------------------------------------------------------------------------------------------------------------------

local had -- your buffs at the last look: auraInstanceID -> when it ends. nil: the next look only learns them
local onlyLearn = false -- the game sent a whole new list, in which each buff may have a new id
local settled = 0 -- until then buffs only come back after a loading screen
local unnamed = 0 -- buffs from players the game did not name

--- How many buffs came from somebody the game did not name, since the login.
function Thanks.Unnamed()
    return unnamed
end

--- Whether the game hides buffs now.
function Thanks.Hidden()
    return InCombatLockdown()
        or type(C_Secrets) == "table"
            and type(C_Secrets.ShouldAurasBeSecret) == "function"
            and C_Secrets.ShouldAurasBeSecret()
end

-- Your buffs as a list, or nil where the game hides them.
local function read()
    if Thanks.Hidden() then
        return nil
    end
    local list = {}
    for i = 1, MOST_BUFFS do
        local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
        if issecretvalue(aura) then
            return nil
        elseif type(aura) ~= "table" then
            break
        elseif not ns.IsNumber(aura.auraInstanceID) then
            return nil
        end
        list[i] = aura
    end
    return list
end

--- Somebody else by the unit the game gives: { guid, unit, name, to, class, grouped }, or nil. All of it is noted at
--- once, because the game uses the units of nameplates again for others.
local function personOf(unit)
    if not yes(UnitIsPlayer(unit)) or yes(UnitIsUnit(unit, "player")) then
        return nil
    end
    local guid, name, realm = UnitGUID(unit), UnitName(unit)
    local _, class = UnitClass(unit)
    if not (ns.IsText(guid) and ns.IsText(name)) or name == UNKNOWNOBJECT then
        return nil
    end
    return {
        guid = guid,
        unit = unit,
        name = name,
        to = ns.IsText(realm) and name .. "-" .. realm or name,
        class = ns.IsText(class) and class or nil,
        grouped = yes(UnitInParty(unit)) or yes(UnitInRaid(unit)),
    }
end

--- The unit by which the game knows this person now, or nil.
function Thanks.UnitOf(person)
    local function is(unit)
        local guid = UnitGUID(unit)
        return ns.IsText(guid) and guid == person.guid
    end
    if is(person.unit) then
        return person.unit
    end
    local unit = UnitTokenFromGUID(person.guid)
    return ns.IsText(unit) and is(unit) and unit or nil
end

local function hear(aura)
    local lasts, unit = aura.duration, aura.sourceUnit
    if not ns.IsNumber(lasts) or lasts < LASTS or Thanks.Quiet() then
        return
    elseif not ns.IsText(unit) then
        if yes(aura.isFromPlayerOrPlayerPet) then
            unnamed = unnamed + 1
            ns.RefreshPage()
        end
        return
    end
    local person = personOf(unit)
    if not person or (person.grouped and ns.Get("thanksWho") == "strangers") then
        return
    end
    local kept, now = notes()
    if kept.people[person.guid] then
        return
    end
    kept.people[person.guid] = now
    person.buff = ns.IsText(aura.name) and aura.name or nil
    person.icon = ns.IsNumber(aura.icon) and aura.icon or nil
    Thanks.Card.Show(person)
    if Thanks.Has("whisper") then
        helper.After(1 + 2 * math.random(), function() -- a person would not answer at once either
            whisper(person)
        end)
    end
end

local function look(tell)
    local ok, list = ns.Try(read)
    local before = had
    had = nil
    if not ok or not list then
        return
    end
    had = {}
    for _, aura in ipairs(list) do
        had[aura.auraInstanceID] = ns.IsNumber(aura.expirationTime) and aura.expirationTime or 0
    end
    if not tell or not before then
        return
    end
    for _, aura in ipairs(list) do
        local was, ends = before[aura.auraInstanceID], had[aura.auraInstanceID]
        if not was or ends > was + RENEWED then
            hear(aura)
        end
    end
end

local buffs = Thanks.Ear(function(_, _, info)
    if InCombatLockdown() then
        return -- the look after the fight learns what came in it
    end
    local full = issecretvalue(info) or type(info) ~= "table" or issecretvalue(info.isFullUpdate) or info.isFullUpdate
    onlyLearn = onlyLearn or (full and true or false)
    helper.After(0, function()
        local tell = not onlyLearn and GetTime() >= settled
        onlyLearn = false
        look(tell)
    end, "look")
end)

-- ---------------------------------------------------------------------------------------------------------------------
-- On and off
-- ---------------------------------------------------------------------------------------------------------------------

function helper.Missing()
    if C_AddOns.IsAddOnLoaded("Manners") then
        return "The AddOn Manners is on and does this already. To use this one, turn Manners off and type /reload."
    end
    return type(C_ChatInfo) ~= "table"
        or type(C_UnitAuras) ~= "table"
        or type(C_UnitAuras.GetAuraDataByIndex) ~= "function"
end

function helper.Start()
    had, onlyLearn, settled = nil, false, GetTime() + SETTLE
    Thanks.Card.Start()
    buffs.Open("UNIT_AURA")
    helper.On("PLAYER_ENTERING_WORLD", function()
        settled = GetTime() + SETTLE
        Thanks.Card.Drop()
        look(false)
    end)
    -- Still before the game locks what is protected: the button can go.
    helper.On("PLAYER_REGEN_DISABLED", function()
        Thanks.Back.Hide()
        Thanks.Card.Drop()
    end)
    helper.On("PLAYER_REGEN_ENABLED", function()
        look(false)
        Thanks.Card.Preview()
    end)
    helper.On("CHAT_MSG_WHISPER_INFORM", onSent)
    helper.On("ADDON_ACTION_BLOCKED", onBlocked)
    helper.On("ADDON_ACTION_FORBIDDEN", onBlocked)
    helper.On("UI_ERROR_MESSAGE", function()
        Thanks.Back.Refused()
    end)
    look(false)
end

function helper.Stop()
    buffs.Close()
    had, sent, aside, misses = nil, {}, {}, {}
    Thanks.Back.Stop()
    Thanks.Card.Stop()
    Thanks.Editor.Hide()
end

function helper.Changed(path)
    for way, key in pairs(WAYS) do
        if path == key then
            aside[way], misses[way] = nil, 0
            ns.RefreshPage()
        end
    end
    Thanks.Card.Fill()
    Thanks.Editor.Draw()
end
