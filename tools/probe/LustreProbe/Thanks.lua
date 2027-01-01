-- Thanks for a buff: who cast it, what may an AddOn send by itself, and can a button buff them back? Three of these four
-- do something that others can notice, so nothing happens before its own button was pressed, and a press does one thing.
-- Of other players only yes, no, secret or a kind is written: no name, no id, no realm, no words, and no buff either.
local _, ns = ...

local Call, Get, Line, IsSecret = ns.Call, ns.Get, ns.Line, ns.IsSecret

local PLAN = 'helpers-addon, "Thanks for a buff"'

local stopStep = {
    label = "Stop",
    fn = function(p)
        ns.Stop(p)
    end,
}

-- ---------------------------------------------------------------------------------------------------------------------
-- Who cast it?

local MOST_BUFFS = 20 -- two or three lines each, so that the answer is not cut short
local NEAR = 1.5 -- seconds between a cast and its buff

local KINDS = {}
for _, kind in ipairs({
    "player",
    "pet",
    "vehicle",
    "target",
    "focus",
    "mouseover",
    "party",
    "partypet",
    "raid",
    "raidpet",
    "nameplate",
    "softfriend",
    "softenemy",
    "softinteract",
    "npc",
    "boss",
    "arena",
}) do
    KINDS[kind] = kind
end

-- "nameplate" for "nameplate3". Only words of the list above, as we write it down.
local function kindOf(unit)
    if IsSecret(unit) then
        return "secret"
    elseif type(unit) ~= "string" then
        return "none"
    end
    return KINDS[string.match(string.lower(unit), "^(%a+)%d*$") or ""] or "another kind"
end

-- What the game answers, as one word. nth: which of its answers.
local function ask(nth, path, ...)
    local out = { Call(path, ...) }
    local value = out[nth + 1]
    if not out[1] then
        return "refused"
    elseif IsSecret(value) then
        return "secret"
    elseif value == nil or value == false or value == "" or value == ns.Find("UNKNOWNOBJECT") then
        return "no"
    end
    return "yes"
end

-- Whether both are one and the same. The game compares only some pairs, and gives nothing at all for the others.
local function sameUnit(a, b)
    local ok, value = Call("UnitIsUnit", a, b)
    if ok and not IsSecret(value) and value == nil then
        return "cannot tell"
    end
    return ask(1, "UnitIsUnit", a, b)
end

-- "no" only when each answer was no: for a question asked of several units.
local function either(a, b)
    for _, word in ipairs({ "yes", "secret", "refused", "cannot tell" }) do
        if a == word or b == word then
            return word
        end
    end
    return "no"
end

local function onNameplate(unit)
    if kindOf(unit) == "nameplate" then
        return "yes"
    end
    local found = "no"
    for i = 1, 40 do
        local plate = "nameplate" .. i
        if Get("UnitExists", plate) == true then
            found = either(found, sameUnit(unit, plate))
        end
    end
    return found
end

local function isMine(unit)
    if IsSecret(unit) or type(unit) ~= "string" then
        return false
    end
    return unit == "player" or unit == "pet" or Get("UnitIsUnit", unit, "player") == true
end

-- The ids of the helpful auras on you, each with its aura. nil and why when they cannot be read.
local function helpful()
    local out = {}
    for i = 1, 60 do
        local ok, aura = Call("C_UnitAuras.GetAuraDataByIndex", "player", i, "HELPFUL")
        if not ok then
            return nil, "refused"
        elseif IsSecret(aura) then
            return nil, "secret"
        elseif type(aura) ~= "table" then
            break
        end
        local id = aura.auraInstanceID
        if IsSecret(id) then
            return nil, "secret"
        elseif type(id) == "number" then
            out[id] = aura
        end
    end
    return out
end

-- The game may name a stranger only while these are on.
local function friendlyPlates()
    local value = Get("C_CVar.GetCVar", "nameplateShowFriendlyPlayers")
    return value == nil and "cannot tell" or ns.Same(value, "1") and "yes" or "no"
end

-- Who stood around when the game names nobody. It tells which case was tested.
local function around()
    local plates = 0
    for i = 1, 40 do
        local unit = "nameplate" .. i
        if Get("UnitExists", unit) == true and Get("UnitIsPlayer", unit) == true and not isMine(unit) then
            plates = plates + 1
        end
    end
    local target = Get("UnitExists", "target") == true and not isMine("target") and ask(1, "UnitIsPlayer", "target")
    return string.format(
        "friendly nameplates on: %s, you were in a group: %s, a player was your target: %s, players with a nameplate: %d",
        friendlyPlates(),
        ask(1, "IsInGroup"),
        target or "no",
        plates
    )
end

-- The last player who gave you a buff: { guid, unit }, for the button that buffs them back. Only in memory, never saved
-- and never written down.
local giver

local function remember(unit)
    local guid = Get("UnitGUID", unit)
    if type(guid) == "string" and Get("UnitIsPlayer", unit) == true then
        giver = { guid = guid, unit = unit }
    end
end

-- The casts we heard close to a buff. spell: the buff's, or nil when it cannot be read.
local function castsNear(p, n, spell, when)
    local count, secret, same, kinds, seen = 0, 0, false, {}, {}
    local mine = false
    for _, cast in ipairs(p.casts) do
        if math.abs(cast.at - when) <= NEAR then
            local match = spell ~= nil and cast.spell == spell
            if cast.own then
                mine = mine or match
            else
                count = count + 1
                secret = secret + (cast.spell and 0 or 1)
                same = same or match
                if not seen[cast.kind] then
                    seen[cast.kind] = true
                    kinds[#kinds + 1] = cast.kind
                end
            end
        end
    end
    if count == 0 then
        Line(p, "%d, its cast: no event told of a cast by others", n)
    else
        Line(
            p,
            "%d, its cast: UNIT_SPELLCAST_SUCCEEDED came %d times from others (%s), spell secret in %d, same spell: %s",
            n,
            count,
            table.concat(kinds, ", "),
            secret,
            same and "yes" or (spell == nil or secret > 0) and "cannot tell" or "no"
        )
    end
    if mine then
        Line(p, "%d: you cast the same spell in that moment, so it may be your own", n)
    end
end

local function tellOf(p, aura)
    local source, spell, when = aura.sourceUnit, aura.spellId, GetTime()
    if isMine(source) then
        p.own = p.own + 1
        return
    end
    p.others = p.others + 1
    local n = p.others
    local byPlayer = aura.isFromPlayerOrPlayerPet
    byPlayer = IsSecret(byPlayer) and "secret" or byPlayer == true and "yes" or "no"
    local named = IsSecret(source) and "secret" or type(source) == "string" and "yes" or "no"
    if named == "secret" then
        Line(p, "%d: its caster is secret, so it may also be you", n)
    end
    if named == "no" then
        Line(p, "%d: caster told: no; from a player: %s; %s", n, byPlayer, around())
    else
        Line(
            p,
            "%d: caster told: %s (%s); from a player: %s; name: %s, class: %s; in your group: %s, your target: %s, "
                .. "on a nameplate: %s",
            n,
            named,
            kindOf(source),
            byPlayer,
            ask(1, "UnitName", source),
            ask(2, "UnitClass", source),
            either(ask(1, "UnitInParty", source), ask(1, "UnitInRaid", source)),
            kindOf(source) == "target" and "yes" or sameUnit(source, "target"),
            onNameplate(source)
        )
        if named == "yes" then
            remember(source)
        end
    end
    if IsSecret(spell) or type(spell) ~= "number" then
        spell = nil
    end
    -- The event of the cast may come after the buff.
    ns.After(p, NEAR, function()
        castsNear(p, n, spell, when)
        if n == MOST_BUFFS then
            Line(p, "That is enough.")
            ns.Stop(p)
        end
    end)
end

ns.Probe({
    id = "thanks-caster",
    group = "thanks",
    title = "Does the game say who buffed you?",
    plan = PLAN .. ", probe 1",
    text = "Out of a fight. Press Start, and let others give you buffs you do not have yet: someone in your group, a "
        .. "stranger who is your target, a stranger with a nameplate, and a stranger with neither. For the third, turn "
        .. "on friendly nameplates in the game's options first. Your own buffs do not count. Wait two seconds after the "
        .. "last one, then press Stop. No name and no buff is written down. It listens for ten minutes, and sends "
        .. "nothing.",
    steps = {
        {
            label = "Start",
            combat = "out",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                local had, why = helpful()
                if not had then
                    Line(p, "Your buffs cannot be read: %s", why)
                    return
                end
                p.casts, p.own, p.others, p.full, p.toldWhy = {}, 0, 0, 0, nil
                local lost = false -- the last look failed, so the next one cannot tell what is new
                ns.Run(p)
                Line(p, "Listening. Let others buff you now. Friendly nameplates on: %s", friendlyPlates())
                ns.On(p, "UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spell)
                    local told = not IsSecret(spell) and type(spell) == "number"
                    table.insert(p.casts, {
                        at = GetTime(),
                        kind = kindOf(unit),
                        own = isMine(unit),
                        spell = told and spell or nil, -- a secret one is never kept
                    })
                    if #p.casts > 60 then
                        table.remove(p.casts, 1)
                    end
                end)
                local function look(tell)
                    local now, whyNot = helpful()
                    if not now then
                        lost = true
                        if not p.toldWhy then
                            p.toldWhy = true
                            Line(p, "For a while your buffs could not be read: %s. What came then is left out.", whyNot)
                        end
                        return
                    end
                    tell = tell and not lost
                    lost = false
                    local before = had
                    had = {}
                    for id in pairs(now) do
                        had[id] = true
                    end
                    for id, aura in pairs(now) do
                        if tell and not before[id] and p.others < MOST_BUFFS then
                            tellOf(p, aura)
                        end
                    end
                end
                ns.On(p, "UNIT_AURA", function(_, info)
                    if InCombatLockdown() then
                        return
                    end
                    local full = ns.IsTable(info) and info.isFullUpdate
                    if not IsSecret(full) and full == true then
                        -- All ids may be new after it, so nothing can be told from them.
                        p.full = p.full + 1
                        look(false)
                        return
                    end
                    look(true)
                end, "player")
                -- What came in a fight is not asked about.
                ns.On(p, "PLAYER_REGEN_ENABLED", function()
                    look(false)
                end)
            end,
        },
        stopStep,
    },
    stop = function(p)
        if p.casts then
            Line(p, "Buffs from others: %d. Your own, left out: %d.", p.others, p.own)
            if p.full > 0 then
                Line(p, "The game sent a whole new list of buffs %d times. What came with one is left out.", p.full)
            end
            p.casts = nil
        end
    end,
})

-- ---------------------------------------------------------------------------------------------------------------------
-- Sending

local WAIT = 5 -- seconds from the press to the timer's own try: far enough that no click of yours counts for it
local LISTEN = 4 -- seconds in which the answer of the game has to come

-- Why this is no place for a try, or nil. An instance has other rules, and hides what we have to hear.
local function wrongPlace()
    if InCombatLockdown() then
        return "you are in a fight"
    elseif Get("IsInInstance") == true then
        return "you are in a dungeon, raid or battleground. Do it in the open world"
    end
end

-- Why nothing may go out now, or nil.
local function notNow()
    local place = wrongPlace()
    if place then
        return place
    elseif Get("C_ChatInfo.InChatMessagingLockdown") == true then
        return "the game has closed the chat to AddOns here"
    elseif
        Get("C_SocialRestrictions.IsChatDisabled") == true
        or Get("C_SocialRestrictions.IsMuted") == true
        or Get("C_SocialRestrictions.IsSilenced") == true
    then
        return "chat is turned off in your settings or for your account, so a test would tell nothing"
    end
end

-- Sends one thing and writes what came of it. o.events: what the game tells when it went out, the first one decides;
-- o.fire sends; o.words: what it sends, so that other words of yours do not count; o.to: a name that must not be
-- written down; o.look(text) reads the words of the first event.
local function try(p, way, o)
    local mine = Get("UnitGUID", "player")
    local sent, found, blocked, told = false, {}, false, false
    for i, one in ipairs(o.events) do
        ns.On(p, one[1], function(text, ...)
            local id = select(11, ...)
            if not sent or found[i] == "yes" then
                return
            elseif IsSecret(id) then
                found[i] = "secret"
            elseif mine == nil or type(id) ~= "string" or id == "" then
                found[i] = found[i] or "from nobody knows whom"
            elseif id == mine and o.words and IsSecret(text) then
                found[i] = "secret"
            elseif id == mine and o.words and text ~= o.words then
                found[i] = "other words"
            elseif id == mine then
                found[i] = "yes"
                if i == 1 and o.look then
                    o.look(text)
                end
            end
        end)
    end
    for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
        ns.On(p, event, function(who, call)
            if sent and not IsSecret(who) and who == ns.NAME then
                blocked = true
                Line(p, "%s: %s, call %s", way, event, ns.Show(call))
            end
        end)
    end
    -- What the game itself says in the chat. Its words may hold a name, so only the kind is written.
    ns.On(p, "CHAT_MSG_RESTRICTED", function()
        if sent then
            told = true
            Line(p, "%s: the game says that this account may not (CHAT_MSG_RESTRICTED)", way)
        end
    end)
    ns.On(p, "CHAT_MSG_SYSTEM", function(text)
        local words = ns.Find("ERR_CHAT_PLAYER_NOT_FOUND_S")
        if not sent or not o.to or IsSecret(text) or type(text) ~= "string" or type(words) ~= "string" then
            return
        end
        if string.lower(text) == string.lower(string.format(words, o.to)) then
            told = true
            Line(p, "%s: the game says that it knows no player of that name", way)
        end
    end)
    sent = true
    local ok, value = o.fire()
    if not ok and o.to and not IsSecret(value) and type(value) == "string" then
        if string.find(string.lower(value), string.lower(o.to), 1, true) then
            value = "an error that names a player"
        end
    end
    local gave = ""
    if ok and (IsSecret(value) or type(value) == "boolean") then
        gave = ", it gave " .. ns.Show(value)
    end
    Line(p, "%s: %s: %s%s", way, o.call, ok and "called" or ns.Show(value), gave)
    ns.After(p, LISTEN, function()
        for i, one in ipairs(o.events) do
            Line(p, "%s: %s (%s): %s", way, one[2], one[1], found[i] or "no")
        end
        local answer = "refused silently. Nothing was heard, and no word of a block"
        if found[1] == "yes" then
            answer = "IT WENT OUT"
        elseif blocked then
            answer = "BLOCKED"
        elseif not ok then
            answer = "the call gave an error"
        elseif told then
            answer = "refused, and the game said why"
        elseif found[1] == "other words" then
            answer = "you were heard, but with other words than the test. Try again, and write nothing meanwhile"
        elseif found[1] == "secret" then
            answer = "something was heard, but who sent it, or its words, is secret"
        elseif found[1] then
            answer = "something was heard, but not from whom"
        end
        Line(p, "%s: %s.", way, answer)
        ns.Stop(p)
    end)
end

-- A press of a button. make(p) gives what to send, or nil when it has said why not.
local function start(p, byTimer, make)
    if p.running then
        Line(p, "One try is still running. Wait some seconds.")
        return
    end
    local answer = ns.Answer(p)
    if answer and #answer.lines > 50 then
        ns.Begin(p) -- both ways stay in one answer, so it is emptied only when it is full
    end
    local why = notNow()
    if why then
        Line(p, "Nothing was sent: %s.", why)
        return
    end
    local o = make(p)
    if not o then
        return
    end
    ns.Run(p, 60)
    if not byTimer then
        try(p, "From your click", o)
        return
    end
    Line(p, "It goes out by itself in %d seconds. Hands off the keys and the mouse.", WAIT)
    ns.After(p, WAIT, function()
        local late = notNow()
        if late then
            Line(p, "Nothing was sent: %s.", late)
            ns.Stop(p)
            return
        end
        try(p, "By itself", o)
    end)
end

local function sendStep(label, byTimer, make)
    return {
        label = label,
        combat = "out",
        fn = function(p)
            start(p, byTimer, make)
        end,
    }
end

ns.Probe({
    id = "thanks-whisper",
    group = "thanks",
    title = "May an AddOn whisper without a click?",
    plan = PLAN .. ", probe 2",
    text = "In the open world, out of a fight. The button sends one whisper to your own character, and to nobody else. It "
        .. "goes out by itself 5 seconds after the press. Until then, keep your hands off the keys and the mouse. The "
        .. "answer is there 4 seconds later. If a message about a blocked action comes, press Ignore in it, not Disable.",
    steps = {
        sendStep("Whisper to myself, 5 seconds from now", true, function(p)
            local name = Get("UnitName", "player")
            if type(name) ~= "string" or name == "" then
                Line(p, "Nothing was sent: your own name cannot be read.")
                return
            end
            local words = "Lustre Probe: a test whisper"
            return {
                call = "SendChatMessage, WHISPER",
                words = words,
                to = name,
                fire = function()
                    return Call("C_ChatInfo.SendChatMessage", words, "WHISPER", nil, name)
                end,
                events = {
                    { "CHAT_MSG_WHISPER_INFORM", "the game says it was sent" },
                    { "CHAT_MSG_WHISPER", "it came back to you" },
                },
            }
        end),
        stopStep,
    },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- Buffing them back

-- The first rank of the buff each class has for others. Any rank gives the name, and the game casts the best one by it.
-- Names and classes checked on 2026-12-31 at nether.wowhead.com/classic/tooltip/spell/<id>. Other classes have none
-- that lasts and is for everybody.
local BUFFS = { MAGE = 1459, PRIEST = 1243, DRUID = 1126, PALADIN = 19740 }

local SOON = 1 -- seconds after the press in which its cast has to begin
local RESULT = 3 -- seconds from the press to the answer
local LEVELS = 10 -- in Classic a rank may be learned at most this many levels above the one who gets it

local function number(value)
    return not IsSecret(value) and type(value) == "number" and value or nil
end

-- "Rank 3", or "Rang 3", as 3.
local function rankOf(id)
    local words = id and Get("C_Spell.GetSpellSubtext", id)
    return type(words) == "string" and tonumber(string.match(words, "%d+")) or nil
end

local function rankWords(id)
    local rank = rankOf(id)
    return rank and "rank " .. rank or "a rank that is not told"
end

-- The id of the best rank in your spell book. A spell you will learn later stands there too, as another type.
local function bestInBook(name)
    local bank = ns.Find("Enum.SpellBookSpellBank.Player") or 0
    local learned = ns.Find("Enum.SpellBookItemType.Spell") or 1
    local best
    for i = 1, math.min(number(Get("C_SpellBook.GetNumSpellBookSkillLines")) or 0, 30) do
        local part = Get("C_SpellBook.GetSpellBookSkillLineInfo", i)
        local first = ns.IsTable(part) and number(part.itemIndexOffset)
        local count = first and number(part.numSpellBookItems) or 0
        for slot = (first or 0) + 1, (first or 0) + math.min(count, 500) do
            local item = Get("C_SpellBook.GetSpellBookItemInfo", slot, bank)
            if ns.IsTable(item) and number(item.itemType) == learned and ns.Same(item.name, name) then
                local id = number(item.spellID) or number(item.actionID)
                local low = Get("C_SpellBook.IsSpellBookItemLowRank", slot, bank) == true
                if id and not low and (not best or (rankOf(id) or 0) > (rankOf(best) or 0)) then
                    best = id
                end
            end
        end
    end
    return best
end

-- Your class's buff: { name, id } with the id of your best rank. nil when it has said why not.
local function myBuff(p)
    local ok, _, class = Call("UnitClass", "player")
    if not ok or IsSecret(class) or type(class) ~= "string" then
        Line(p, "Nothing was tried: your class cannot be read.")
        return
    end
    local first = BUFFS[class]
    if not first then
        Line(p, "Nothing was tried: your class has no such buff for others. Mage, priest, druid and paladin have one.")
        return
    end
    local name = Get("C_Spell.GetSpellName", first)
    if type(name) ~= "string" or name == "" then
        Line(p, "Nothing was tried: the game does not name the buff of your class.")
        return
    end
    local id, guessed = bestInBook(name), nil
    if not id and Get("C_SpellBook.IsSpellKnown", first) == true then
        id, guessed = number(Get("C_Spell.GetSpellIDForSpellIdentifier", name)) or first, true -- may not be the best
    end
    if not id then
        Line(p, "Nothing was tried: you have not learned %s yet.", ns.Show(name))
        return
    end
    return { name = name, id = id, guessed = guessed }
end

-- The unit by which the game knows that person now, or nil. The units of nameplates are used again for others.
local function unitOf(person)
    if Get("UnitGUID", person.unit) == person.guid then
        return person.unit
    end
    local unit = Get("UnitTokenFromGUID", person.guid)
    if type(unit) == "string" and Get("UnitGUID", unit) == person.guid then
        return unit
    end
end

-- Who gets the buff: the last one who buffed you, else your target. nil when it has said why nobody.
local function pick(p)
    if giver then
        local unit = unitOf(giver)
        if unit and Get("UnitCanAssist", "player", unit) == true then
            return giver, unit, "the last one who buffed you"
        end
        Line(p, "The last one who buffed you is out of sight, or cannot be buffed. So your target is asked.")
    end
    local guid = Get("UnitGUID", "target")
    if
        type(guid) ~= "string"
        or Get("UnitExists", "target") ~= true
        or isMine("target")
        or Get("UnitCanAssist", "player", "target") ~= true
    then
        Line(
            p,
            "Nothing was tried: nobody who buffed you is known, and your target is no friendly player, or it is you."
        )
        return
    end
    return { guid = guid, unit = "target" }, "target", "your target"
end

-- Your target, only to be compared: its id, "none", or nil when it cannot be told.
local function targetNow()
    local there = Get("UnitExists", "target")
    if there == false then
        return "none"
    end
    local guid = there == true and Get("UnitGUID", "target")
    return type(guid) == "string" and guid or nil
end

-- Your buff on that person, as { there, id, ends }. "not seen": the game gives nothing for a hidden one either.
local function buffOn(person, buff)
    local unit = unitOf(person)
    if not unit then
        return { there = "cannot tell" }
    end
    local ok, aura = Call("C_UnitAuras.GetAuraDataBySpellName", unit, buff.name, "HELPFUL|PLAYER")
    if not ok then
        return { there = "refused" }
    elseif IsSecret(aura) then
        return { there = "secret" }
    elseif type(aura) ~= "table" then
        return { there = "not seen" }
    end
    return { there = "yes", id = number(aura.spellId), ends = number(aura.expirationTime) }
end

-- Whether the buff came, or began anew, between the two looks. One from an earlier try must not count for this one.
local function begunAnew(before, now)
    if now.there ~= "yes" then
        return now.there == "not seen" and "no" or "cannot tell"
    elseif before.there == "not seen" then
        return "yes"
    elseif before.ends and now.ends then
        return now.ends > before.ends + 0.5 and "yes" or "no"
    end
    return "cannot tell"
end

-- A message of the game by the names it has in the game's files. Its words may hold a name, so they are never written.
local function messageName(kind, text)
    local kindName = number(kind) and Get("GetGameMessageInfo", kind)
    if type(kindName) ~= "string" or not string.find(kindName, "^[%u%d_]+$") then
        kindName = "of an unknown kind"
    end
    if IsSecret(text) then
        return kindName .. ", its words are secret"
    end
    local found
    for key, value in pairs(_G) do
        if type(key) == "string" and not IsSecret(value) and type(value) == "string" and value == text then
            if string.find(key, "^SPELL_FAILED_[%u%d_]+$") or string.find(key, "^ERR_[%u%d_]+$") then
                found = (not found or key < found) and key or found
            end
        end
    end
    return kindName .. ", " .. (found and "its words: " .. found or "its words are none we know, so they are left out")
end

local backButton -- the secure one
local buffBack

-- In the press, before the game acts: only now the button learns what to do. So nothing can be cast earlier, and a name
-- is in it for this moment only.
local function beforePress(self)
    local t = buffBack.try
    if not t or t.pressed or InCombatLockdown() then
        return
    end
    t.pressed = true
    local unit = unitOf(t.person)
    if not unit then
        t.gone = true
        return
    end
    t.target = targetNow()
    t.wasTarget = sameUnit(unit, "target")
    t.before, t.at = buffOn(t.person, t.buff), GetTime()
    if t.way == "By unit" then
        self:SetAttribute("type", "spell")
        self:SetAttribute("spell", t.buff.name)
        self:SetAttribute("unit", unit)
        return
    end
    local ok, name, realm = Call("UnitName", unit)
    if not ok or IsSecret(name) or type(name) ~= "string" or name == "" or string.find(name, "[%c;%[%]/]") then
        t.noName = true
        return
    end
    if not IsSecret(realm) and type(realm) == "string" and realm ~= "" then
        name = name .. "-" .. realm
    end
    local cast = "/cast [@target,help,nodead] " .. t.buff.name
    if t.wasTarget ~= "yes" then
        -- When they cannot be targeted, nobody else may get the buff. So a friendly target is let go first, and one that
        -- is not friendly stays what it is.
        local first, back = "", "/targetlasttarget [help]"
        if t.target == "none" then
            back = "/cleartarget"
        elseif Get("UnitCanAssist", "player", "target") ~= false then
            first, back = "/cleartarget\n", "/targetlasttarget"
            t.letGo = true
        end
        cast = first .. "/targetexact " .. name .. "\n" .. cast .. "\n" .. back
    end
    self:SetAttribute("macrotext", cast)
    self:SetAttribute("type", "macro")
end

-- What came of it, some seconds after the press.
local function tellResult(p, t)
    local way, buff = t.way, t.buff
    Line(p, "%s: the cast began: %s, and was done: %s", way, t.sent or "no", t.done or "no")
    if t.sent then
        Line(p, "%s: it was for the right one: %s", way, t.right)
    end
    local now = buffOn(t.person, buff)
    local new = begunAnew(t.before, now)
    Line(
        p,
        "%s: your buff is on them now: %s%s. It was there before: %s. New or begun anew: %s",
        way,
        now.there,
        now.id and ", " .. rankWords(now.id) or "",
        t.before.there,
        new
    )
    local onId = new == "yes" and now.id or nil -- the rank of an older one tells nothing
    local lowered = "cannot tell"
    if t.done and not buff.guessed and (onId or t.id) then
        lowered = ((onId or buff.id) ~= buff.id or (t.id or buff.id) ~= buff.id) and "yes" or "no"
    end
    Line(p, "%s: cast as %s, your best is %s. Rank lowered: %s", way, rankWords(t.id), rankWords(buff.id), lowered)
    Line(p, "%s: they are too low for your best rank, by Classic's rule: %s", way, t.tooLow)

    local answer = "nothing was heard: no cast, no message, no word of a block"
    if t.done == "yes" and t.right == "no, on yourself" then
        answer = "it was cast, but on yourself"
    elseif t.done == "yes" and t.right == "no" then
        answer = "it was cast, but on somebody else"
    elseif t.done == "yes" and t.right ~= "yes" and new ~= "yes" then
        answer = "it was cast, but on whom cannot be told"
    elseif t.done == "yes" then
        answer = "IT WAS CAST"
    elseif t.blocked then
        answer = "BLOCKED"
    elseif t.failed then
        answer = t.messages > 0 and "refused, and the game said why" or "refused, and the game did not say why"
    elseif t.done or t.sent == "secret" then
        answer = "something was cast, but which spell is secret"
    elseif t.sent then
        answer = "the cast began, and no end of it was heard"
    elseif t.stray then
        answer = "a cast of this buff ended, but none began after the press. So it may be an earlier one"
    elseif Get("SpellIsTargeting") == true then
        answer = "the game waits for you to click somebody. Press Escape"
    elseif t.messages > 0 then
        answer = "no cast was heard, but the game gave a message. It may be about something else"
    end
    Line(p, "%s: %s.", way, answer)
end

local function afterPress()
    local p = buffBack
    local t = p.try
    if not t or not t.pressed or t.after then
        return
    end
    t.after = true
    local justAfter = targetNow()
    ns.HideSecure(backButton) -- one press, one cast; and the name is gone
    if t.gone or t.noName then
        Line(
            p,
            "%s: nothing was cast: %s.",
            t.way,
            t.gone and "they are out of sight now" or "the game does not give their name"
        )
        ns.Stop(p)
        return
    end
    Line(
        p,
        "%s: pressed. They were your target before: %s%s",
        t.way,
        t.wasTarget,
        t.letGo and ". Your own target was let go first, as it may be a friendly one" or ""
    )
    ns.After(p, 1, function()
        local function same(now)
            return t.target and now and (t.target == now and "yes" or "no") or "cannot tell"
        end
        local later = same(targetNow())
        if later == "cannot tell" and t.changes == 0 then
            later = "yes" -- the id of a creature may be secret, but nothing has changed
        end
        Line(
            p,
            "%s: your target is the same afterwards: %s (you had one: %s, it changed %d times meanwhile). "
                .. "Right after the press: %s",
            t.way,
            later,
            t.target == "none" and "no" or t.target and "yes" or "cannot tell",
            t.changes,
            same(justAfter)
        )
    end)
    ns.After(p, RESULT, function()
        tellResult(p, t)
        ns.Stop(p)
    end)
end

local function listen(p, t)
    -- Whether a cast is ours: "yes", "secret", or nil for another spell.
    local function ours(spell)
        if not t.pressed then
            return nil
        elseif IsSecret(spell) then
            return "secret"
        end
        return number(spell) and ns.Same(Get("C_Spell.GetSpellName", spell), t.buff.name) and "yes" or nil
    end
    -- Only the first cast that begins right after the press is the button's. Later ones are your own.
    ns.On(p, "UNIT_SPELLCAST_SENT", function(_, to, _, spell)
        local word = ours(spell)
        if not word or t.sent or t.failed or GetTime() - t.at > SOON then
            return
        end
        t.sent, t.right = word, "not told"
        local unit = unitOf(t.person)
        local name = unit and Get("UnitName", unit)
        if IsSecret(to) then
            t.right = "secret"
        elseif type(to) == "string" and to ~= "" and type(name) == "string" and name ~= "" then
            if to == name or string.sub(to, 1, #name + 1) == name .. "-" then
                t.right = "yes"
            else
                t.right = to == Get("UnitName", "player") and "no, on yourself" or "no"
            end
        end
    end, "player")
    ns.On(p, "UNIT_SPELLCAST_SUCCEEDED", function(_, _, spell)
        local word = ours(spell)
        if not word or t.done then
            return
        elseif not t.sent then
            t.stray = t.stray or word == "yes" -- a cast from before the press may end after it
            return
        end
        t.done, t.id = word, number(spell)
    end, "player")
    for _, event in ipairs({ "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET", "UNIT_SPELLCAST_INTERRUPTED" }) do
        ns.On(p, event, function(_, _, spell)
            if ours(spell) then
                t.failed = true
            end
        end, "player")
    end
    ns.On(p, "UI_ERROR_MESSAGE", function(kind, text)
        if t.pressed and t.messages < 3 then
            t.messages = t.messages + 1
            Line(p, "%s: the game's message: %s", t.way, messageName(kind, text))
        end
    end)
    ns.On(p, "PLAYER_TARGET_CHANGED", function()
        if t.pressed then
            t.changes = t.changes + 1
        end
    end)
    for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
        ns.On(p, event, function(who, call)
            if t.pressed and not IsSecret(who) and who == ns.NAME then
                t.blocked = true
                Line(p, "%s: %s, call %s", t.way, event, ns.Show(call))
            end
        end)
    end
    ns.On(p, "PLAYER_REGEN_DISABLED", function()
        Line(p, "%s: a fight began, so the button is gone. Do it again out of a fight.", t.way)
        ns.Stop(p)
    end)
end

local function showStep(label, way, text)
    return {
        label = label,
        combat = "out",
        fn = function(p)
            if p.try and p.try.pressed then
                Line(p, "One try is still running. Wait some seconds.")
                return
            end
            ns.Stop(p) -- the other button, if it is there
            local answer = ns.Answer(p)
            if answer and #answer.lines > 45 then
                ns.Begin(p) -- both ways stay in one answer, so it is emptied only when it is full
            end
            local why = wrongPlace()
            if why then
                Line(p, "Nothing was tried: %s.", why)
                return
            end
            local buff = myBuff(p)
            if not buff then
                return
            end
            local person, unit, who = pick(p)
            if not person then
                return
            end
            Call("C_Spell.RequestLoadSpellData", buff.id) -- the words of its rank may not be loaded yet
            local theirs, learned = number(Get("UnitLevel", unit)), number(Get("C_Spell.GetSpellLevelLearned", buff.id))
            local tooLow = "cannot tell"
            if theirs and theirs > 0 and learned then
                tooLow = learned > theirs + LEVELS and "yes" or "no"
            end
            local t = { way = way, buff = buff, person = person, tooLow = tooLow, messages = 0, changes = 0 }
            p.try = t
            ns.Run(p, 120)
            listen(p, t)
            Line(
                p,
                "%s: %s, for %s (%s), a player: %s, in your group: %s. The button is at the top of the screen.",
                way,
                ns.Show(buff.name),
                who,
                kindOf(unit),
                ask(1, "UnitIsPlayer", unit),
                either(ask(1, "UnitInParty", unit), ask(1, "UnitInRaid", unit))
            )
            local isNew = backButton == nil
            backButton = ns.SecureButton(backButton, text)
            if isNew then
                backButton:SetScript("PreClick", ns.Guard(p, beforePress))
                backButton:SetScript("PostClick", ns.Guard(p, afterPress))
            end
        end,
    }
end

buffBack = ns.Probe({
    id = "thanks-buffback",
    group = "thanks",
    title = "Can a button buff them back?",
    plan = PLAN .. ", probe 3",
    text = "For a mage, priest, druid or paladin, outdoors and out of a fight. It is for the last one the first line of "
        .. "this tab has found, else for your friendly target. Target another player first, if you can: we look whether "
        .. "that stays. Press Show button 1. A button comes to the top of the screen: click it once. It casts your class's "
        .. "buff on them. Wait 3 seconds, then do the same with button 2, which targets them by name for a moment. If a "
        .. "message about a blocked action comes, press Ignore in it, not Disable.",
    steps = {
        showStep("Show button 1: by unit", "By unit", "Buff them back (by unit)"),
        showStep("Show button 2: by name", "By name", "Buff them back (by name)"),
        {
            label = "Put the button away",
            fn = function(p)
                ns.Stop(p)
            end,
        },
        {
            label = "Use my target instead",
            fn = function(p)
                if p.try and p.try.pressed then
                    Line(p, "One try is still running. Wait some seconds.")
                    return
                end
                ns.Stop(p)
                giver = nil
                Line(p, "Who buffed you is forgotten. Show a button again: it is for your target.")
            end,
        },
    },
    stop = function(p)
        p.try = nil
        ns.HideSecure(backButton)
    end,
})

local function thank(p)
    if Get("UnitExists", "target") ~= true or Get("UnitIsUnit", "target", "player") == true then
        Line(p, "Nothing was sent: target somebody else first.")
        return
    end
    local name = Get("UnitName", "target")
    if type(name) ~= "string" or name == "" then
        Line(p, "Nothing was sent: the name of your target cannot be read.")
        return
    end
    return {
        call = 'PerformEmote, "THANK" and a name',
        to = name,
        fire = function()
            Line(p, "The one it names is your target: %s", Get("UnitName", "target") == name and "yes" or "no")
            return Call("C_ChatInfo.PerformEmote", "THANK", name)
        end,
        events = { { "CHAT_MSG_TEXT_EMOTE", "your emote was seen" } },
        look = function(text)
            local named = "secret"
            if not IsSecret(text) then
                named = type(text) == "string" and string.find(text, name, 1, true) and "yes" or "no"
            end
            Line(p, "Its words name the one you thank: %s", named)
        end,
    }
end

ns.Probe({
    id = "thanks-emote",
    group = "thanks",
    title = "May an AddOn thank somebody with an emote?",
    plan = PLAN .. ", probe 4",
    text = "Outdoors, out of a fight. Target a friend or a friendly character of the game who stands next to you. Each of "
        .. "the two buttons does /thank for them once, and people nearby see it. Press the first, and wait for its answer "
        .. "(4 seconds). Then press the second, and keep your hands off the keys and the mouse: it goes by itself 5 "
        .. "seconds later. If a message about a blocked action comes, press Ignore in it, not Disable.",
    steps = {
        sendStep("Thank my target now, from this click", false, thank),
        sendStep("Thank my target, 5 seconds from now", true, thank),
        stopStep,
    },
})
