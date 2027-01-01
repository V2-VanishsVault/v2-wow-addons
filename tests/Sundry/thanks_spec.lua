-- Thanks for a buff: the card, the whisper, the emote and the buff back.
local Boot = dofile("tests/Sundry/boot.lua")

local CARD = "Thanks for a buff"
local BUFF, OWN = "Arcane Intellect", "Power Word: Fortitude"

local function person(name, opts)
    local one = { name = name, guid = "Player-1-" .. name, class = "MAGE", player = true, has = {} }
    for key, value in pairs(opts or {}) do
        one[key] = value
    end
    return one
end

-- opts: saved, char, combat, install(env, game) = more fakes. Gives the game with: units (by token), buffs (yours),
-- sent (whispers), emotes, at (the clock), give(unit, name, more) = a buff from this unit, now.
local function start(opts)
    opts = opts or {}
    local saved = { thanks = true }
    for key, value in pairs(opts.saved or {}) do
        saved[key] = value
    end
    local game
    game = Boot.start(Harness, {
        saved = saved,
        char = opts.char,
        combat = opts.combat,
        install = function(made)
            game = made
            local env = made.session.env
            local secret = env.issecretvalue
            made.at, made.buffs, made.sent, made.emotes, made.known = opts.at or 1000, {}, {}, {}, { [1243] = true }
            made.units = { player = person("Tester", { class = "PRIEST" }) }
            made.place, made.nextId = {}, 0
            local function unit(token)
                assert(not secret(token), "secret argument")
                return made.units[token] or {}
            end
            env.GetTime = function()
                return made.at
            end
            -- A clock of our own: game.pass(seconds) runs what is due, in its order.
            local waiting = {}
            local function later(seconds, fn)
                local timer = { at = made.at + seconds, fn = fn }
                function timer:Cancel()
                    self.off = true
                end
                function timer:IsCancelled()
                    return self.off == true
                end
                table.insert(waiting, timer)
                return timer
            end
            env.C_Timer = { NewTimer = later, After = later }
            function made.pass(seconds)
                local till = made.at + seconds
                while true do
                    local first
                    for i, timer in ipairs(waiting) do
                        if timer.at <= till and (not first or timer.at < waiting[first].at) then
                            first = i
                        end
                    end
                    if not first then
                        break
                    end
                    local timer = table.remove(waiting, first)
                    made.at = math.max(made.at, timer.at)
                    if not timer.off then
                        timer.fn(timer)
                    end
                end
                made.at = till
            end
            function made.waits()
                local count = 0
                for _, timer in ipairs(waiting) do
                    count = count + (timer.off and 0 or 1)
                end
                return count
            end
            env.time = function()
                return made.at
            end
            env.UNKNOWNOBJECT = "Unknown"
            env.UnitIsPlayer = function(token)
                return unit(token).player == true
            end
            env.UnitIsUnit = function(a, b)
                return unit(a).guid == unit(b).guid
            end
            env.UnitGUID = function(token)
                return unit(token).guid
            end
            env.UnitName = function(token)
                return unit(token).name, unit(token).realm
            end
            env.UnitClass = function(token)
                return unit(token).class, unit(token).class, 1
            end
            env.UnitInParty = function(token)
                return unit(token).party == true
            end
            env.UnitInRaid = function() end
            env.UnitIsAFK = function()
                return made.place.afk == true
            end
            env.UnitIsDeadOrGhost = function(token)
                return unit(token).dead == true
            end
            env.UnitCanAssist = function(_, token)
                return unit(token).enemy ~= true
            end
            env.UnitTokenFromGUID = function(guid)
                for token, one in pairs(made.units) do
                    if one.guid == guid then
                        return token
                    end
                end
            end
            env.IsInInstance = function()
                return made.place.instance == true, "none"
            end
            env.IsInRaid = function()
                return made.place.raid == true
            end
            env.GetCVarBool = function()
                return made.place.plates == true
            end
            env.SetPortraitTexture = function(_, token)
                made.face = token
            end
            env.C_Secrets = {
                ShouldAurasBeSecret = function()
                    return made.place.secret == true
                end,
            }
            env.C_UnitAuras = {
                GetAuraDataByIndex = function(token, i, filter)
                    assert(token == "player" and filter == "HELPFUL")
                    return made.buffs[i]
                end,
                GetAuraDataBySpellName = function(token, name)
                    return unit(token).has[name]
                end,
            }
            local names =
                { [1459] = BUFF, [23028] = "Arcane Brilliance", [1243] = OWN, [21562] = "Prayer of Fortitude" }
            env.C_Spell = {
                GetSpellName = function(id)
                    return names[id]
                end,
                GetSpellTexture = function(id)
                    return id
                end,
            }
            env.C_SpellBook = {
                IsSpellKnown = function(id)
                    return made.known[id] == true
                end,
                FindSpellBookSlotForSpell = function() end,
            }
            env.C_ChatInfo = {
                InChatMessagingLockdown = function()
                    return made.place.closed == true
                end,
                SendChatMessage = function(text, kind, language, to)
                    assert(kind == "WHISPER" and language == nil)
                    table.insert(made.sent, { text = text, to = to })
                    if made.onSend then
                        made.onSend(text, to)
                    end
                end,
                PerformEmote = function(kind, to)
                    table.insert(made.emotes, kind .. " " .. to)
                    return made.place.noEmote ~= true
                end,
            }
            if opts.install then
                opts.install(env, made)
            end
        end,
    })
    game.pass(10) -- past the seconds after a loading screen
    game.Thanks, game.Card = game.ns.Thanks, game.ns.Thanks.Card
    function game.changed(info)
        game.session:fire("UNIT_AURA", "player", info or { isFullUpdate = false })
        game.pass(0)
    end
    function game.give(unit, name, more)
        game.nextId = game.nextId + 1
        local aura = {
            auraInstanceID = game.nextId,
            sourceUnit = unit,
            name = name or BUFF,
            icon = 135932,
            duration = 1800,
            expirationTime = game.at + 1800,
            isFromPlayerOrPlayerPet = true,
        }
        for key, value in pairs(more or {}) do
            aura[key] = value
        end
        table.insert(game.buffs, aura)
        game.changed()
        return aura
    end
    -- The card: our frame of that size. The button: our only frame of the secure kind.
    function game.find(test)
        for i = game.framesBefore + 1, #game.session.world.frames do
            local frame = game.session.world.frames[i]
            if test(frame) then
                return frame
            end
        end
    end
    function game.cardFrame()
        return game.find(function(frame)
            return frame.stars ~= nil
        end)
    end
    function game.button()
        return game.find(function(frame)
            return frame._template == "SecureActionButtonTemplate"
        end)
    end
    function game.showing()
        local card = game.cardFrame()
        return card and card:IsShown() and card.name:GetText() or nil
    end
    function game.says()
        return game.cardFrame().words:GetText()
    end
    return game
end

local function meet(game, name, opts)
    game.units.nameplate1 = person(name or "Ann", opts)
    return game.units.nameplate1
end

describe("off", function()
    it("means no frame, no event and no timer", function()
        local game = start({ saved = { thanks = false, thanksWhisper = true, thanksEmote = true, thanksBuff = true } })
        assert.equals(0, game.listeners("UNIT_AURA"))
        assert.is_nil(game.cardFrame())
        assert.equals(0, game.waits())
        meet(game)
        game.give("nameplate1")
        game.pass(5)
        assert.equals(0, #game.sent)
    end)

    it("is how each of the three ways starts, and the card shows all the same", function()
        local game = start()
        meet(game)
        game.give("nameplate1")
        game.pass(5)
        assert.equals("Ann", game.showing())
        assert.equals("Gave you this buff", game.says())
        game.session:script(game.cardFrame(), "OnClick", "LeftButton")
        assert.are.same({ 0, 0 }, { #game.sent, #game.emotes })
        assert.is_nil(game.button())
        assert.equals(0, #game.session:errors())
    end)

    it("takes the card, the whisper that waits and the events away", function()
        local game = start({ saved = { thanksWhisper = true } })
        meet(game)
        game.give("nameplate1")
        game.set("thanks", false)
        game.pass(0) -- the page draws itself again
        assert.is_nil(game.showing())
        assert.equals(0, game.waits())
        assert.equals(0, game.listeners("UNIT_AURA"))
        game.pass(5)
        assert.equals(0, #game.sent)
    end)
end)

describe("the line on the card", function()
    it("tells under the mouse what a click still does, after the whisper went out", function()
        local game = start({ saved = { thanksWhisper = true, thanksEmote = true, thanksMessages = "Thanks!" } })
        game.onSend = function(text)
            game.session:fire("CHAT_MSG_WHISPER_INFORM", text)
        end
        meet(game)
        game.give("nameplate1")
        game.pass(4)
        local card = game.cardFrame()
        assert.equals("Whispered: Thanks!", game.says())
        game.session:script(card, "OnEnter")
        assert.equals("Click to thank them", game.says())
        game.session:script(card, "OnClick", "LeftButton")
        assert.equals("You thanked them.", game.says())
        game.session:script(card, "OnEnter")
        assert.equals("You thanked them.", game.says())
        game.session:script(card, "OnLeave")
        assert.equals(0, #game.session:errors())
    end)
end)

describe("the handle in unlock mode", function()
    it("is there only while the helper is on", function()
        local game = start()
        local mover = game.dui.fake.movers["plugin.Sundry.thanks"]
        assert.is_false(mover.suspended == true)
        game.set("thanks", false)
        assert.is_true(mover.suspended)
        game.set("thanks", true)
        assert.is_false(mover.suspended)
    end)
end)

describe("the card", function()
    it("shows who it was and which buff, and goes by itself", function()
        local game = start()
        meet(game)
        game.give("nameplate1")
        local card = game.cardFrame()
        assert.equals(BUFF, card.buff:GetText())
        assert.equals("nameplate1", game.face)
        game.pass(7)
        assert.equals("Ann", game.showing())
        game.pass(2)
        assert.is_nil(game.showing())
    end)

    it("stays while the mouse is on it", function()
        local game = start()
        meet(game)
        game.give("nameplate1")
        game.cardFrame()._mouseOver = true
        game.pass(30)
        assert.equals("Ann", game.showing())
        game.cardFrame()._mouseOver = false
        game.pass(1)
        assert.is_nil(game.showing())
    end)

    it("says nothing about buffs you had, your own, short ones, and those after a loading screen", function()
        local game = start()
        meet(game)
        game.give("player", OWN)
        game.give("nameplate1", "Renew", { duration = 15 })
        game.give("nameplate1", "Aura", { duration = 0, expirationTime = 0 })
        assert.is_nil(game.showing())
        game.session:fire("PLAYER_ENTERING_WORLD", false, false)
        game.give("nameplate1")
        assert.is_nil(game.showing())
        game.pass(5)
        game.nextId = 90
        table.insert(
            game.buffs,
            { auraInstanceID = 91, sourceUnit = "nameplate1", duration = 1800, expirationTime = 9999 }
        )
        game.changed({ isFullUpdate = true })
        assert.is_nil(game.showing())
    end)

    it("comes for a buff that somebody renews", function()
        local game = start()
        meet(game)
        local aura = game.give("player")
        game.pass(600)
        aura.sourceUnit, aura.expirationTime = "nameplate1", game.at + 1800
        game.changed()
        assert.equals("Ann", game.showing())
    end)

    it(
        "is one for several buffs of one person, and none again for ten minutes, a reload between them or not",
        function()
            local game = start()
            meet(game)
            game.give("nameplate1")
            game.give("nameplate1", "Other")
            game.pass(9)
            assert.is_nil(game.showing())
            game.give("nameplate1", "Third")
            assert.is_nil(game.showing())
            local char = game.session.env.SundryCharDB
            local again = start({ char = char, at = game.at })
            meet(again)
            again.give("nameplate1")
            assert.is_nil(again.showing())
            again.pass(601)
            again.give("nameplate1")
            assert.equals("Ann", again.showing())
        end
    )

    it("lets the next one wait, and a right click brings them", function()
        local game = start()
        meet(game)
        game.units.target = person("Bob")
        game.give("nameplate1")
        game.give("target")
        assert.equals("Ann", game.showing())
        game.session:script(game.cardFrame(), "OnClick", "RightButton")
        assert.equals("Bob", game.showing())
    end)

    it("leaves out the group when the player wants strangers only", function()
        local game = start({ saved = { thanksWho = "strangers" } })
        meet(game, "Ann", { party = true })
        game.units.target = person("Bob")
        game.give("nameplate1")
        assert.is_nil(game.showing())
        game.give("target")
        assert.equals("Bob", game.showing())
    end)

    it("does not come in a raid, an instance, or where the chat is closed", function()
        for _, place in ipairs({ "raid", "instance", "closed", "secret" }) do
            local game = start({ saved = { thanksWhisper = true } })
            meet(game)
            game.place[place] = true
            game.give("nameplate1")
            game.pass(5)
            assert.is_nil(game.showing(), place)
            assert.equals(0, #game.sent, place)
        end
    end)

    it("goes as a fight begins, and what came in the fight is not told after it", function()
        local game = start({ saved = { thanksWhisper = true, thanksBuff = true } })
        meet(game)
        game.units.target = person("Bob")
        game.give("nameplate1")
        assert.is_true(game.button():IsShown())
        game.session:setCombat(true)
        assert.is_nil(game.showing())
        assert.is_false(game.button():IsShown())
        game.give("target")
        game.pass(5)
        game.session:setCombat(false)
        game.changed()
        assert.is_nil(game.showing())
        assert.equals(0, #game.sent)
        assert.equals(0, #game.session:errors())
    end)

    it("is not stopped by a fight at the login", function()
        local game = start({ combat = true, saved = { thanksBuff = true } })
        game.session:setCombat(false)
        meet(game)
        game.give("nameplate1")
        assert.equals("Ann", game.showing())
    end)

    it("shows an example while the frames are unlocked, and from the button, and sends nothing", function()
        local game = start({ saved = { thanksWhisper = true, thanksEmote = true, thanksBuff = true } })
        game.dui.fake.unlocked = true
        game.dui.fake.fire("UnlockChanged", true)
        assert.equals("Tester", game.showing())
        game.session:script(game.cardFrame(), "OnClick", "LeftButton")
        game.pass(60)
        assert.equals("Tester", game.showing())
        game.dui.fake.unlocked = false
        game.dui.fake.fire("UnlockChanged", false)
        assert.is_nil(game.showing())
        game.Card.Sample()
        assert.equals("Tester", game.showing())
        assert.is_nil(game.button())
        meet(game)
        game.give("nameplate1")
        assert.equals("Ann", game.showing())
        assert.equals(0, #game.emotes)
    end)

    it("says so when the example cannot come in a fight", function()
        local game = start({ combat = true })
        game.Card.Sample()
        assert.is_nil(game.showing())
        assert.truthy(string.find(table.concat(game.session:chat(), "\n"), "You are in a fight", 1, true))
    end)

    it("sparkles only where DaylightUI lets things move", function()
        for _, motion in ipairs({ true, false }) do
            local game = start()
            game.ns.API.MotionOn = function()
                return motion
            end
            local played = 0
            for _, star in ipairs(game.cardFrame().stars) do
                star.run.Play = function()
                    played = played + 1
                end
            end
            meet(game)
            game.give("nameplate1")
            assert.equals(motion and 6 or 0, played)
        end
    end)
end)

describe("somebody the game does not name", function()
    it("gets no card, and the page counts them", function()
        local game = start({ saved = { thanksWhisper = true } })
        game.give(nil)
        game.give(nil, "From a well", { isFromPlayerOrPlayerPet = false })
        game.pass(5)
        assert.is_nil(game.showing())
        assert.truthy(string.find(game.words(CARD), "who gave you 1 buff so far", 1, true))
        assert.truthy(string.find(game.words(CARD), "Friendly nameplates are off", 1, true))
        game.place.plates = true
        assert.truthy(string.find(game.words(CARD), "Friendly nameplates are on", 1, true))
    end)

    it("gets no card where the game hides the unit, the id, the name or the whole list, and nothing breaks", function()
        local secret = Harness.secret
        for name, break_ in pairs({
            unit = function(game)
                game.give(secret("nameplate1"))
            end,
            guid = function(game)
                game.units.nameplate1.guid = secret("guid")
                game.units.nameplate1.player = true
                game.give("nameplate1")
            end,
            name = function(game)
                game.units.nameplate1.name = secret("Ann")
                game.give("nameplate1")
            end,
            duration = function(game)
                game.give("nameplate1", BUFF, { duration = secret(1800), expirationTime = secret(9) })
            end,
            id = function(game)
                game.give("nameplate1", BUFF, { auraInstanceID = secret(9) })
            end,
            info = function(game)
                table.insert(game.buffs, secret({}))
                game.changed(secret({}))
            end,
        }) do
            local game = start({ saved = { thanksWhisper = true, thanksBuff = true } })
            meet(game)
            -- The game's own comparison takes a hidden id.
            game.session.env.UnitIsUnit = function(a, b)
                return a == b
            end
            break_(game)
            game.pass(5)
            assert.is_nil(game.showing(), name)
            assert.equals(0, #game.sent, name)
            assert.equals(0, #game.session:errors(), name)
        end
    end)
end)

describe("the whisper", function()
    local SAVED = { thanksWhisper = true, thanksMessages = "Hi {name}, {buff}!" }

    it("goes by itself after a moment, with the words filled in, to the full name", function()
        local game = start({ saved = SAVED })
        meet(game, "Ann", { realm = "Elsewhere" })
        game.give("nameplate1")
        game.pass(0.9)
        assert.equals(0, #game.sent)
        game.pass(2.2)
        assert.are.same({ { text = "Hi Ann, Arcane Intellect!", to = "Ann-Elsewhere" } }, game.sent)
        game.session:fire("CHAT_MSG_WHISPER_INFORM", game.sent[1].text, "Ann-Elsewhere")
        assert.equals("Whispered: Hi Ann, Arcane Intellect!", game.says())
    end)

    it("does not go while you are away, or when a fight has begun", function()
        local game = start({ saved = SAVED })
        meet(game)
        game.place.afk = true
        game.give("nameplate1")
        game.pass(5)
        assert.equals(0, #game.sent)
        game.place.afk = false
        meet(game, "Bob")
        game.give("nameplate1")
        game.session:setCombat(true)
        game.pass(5)
        game.session:setCombat(false)
        game.pass(5)
        assert.equals(0, #game.sent)
        meet(game, "Cid")
        game.give("nameplate1")
        game.pass(5)
        assert.equals(1, #game.sent)
    end)

    it("is never the same twice in a row, and an empty list sends nothing and says so", function()
        local game = start({ saved = { thanksWhisper = true, thanksMessages = "A\nB" } })
        local before
        for i = 1, 12 do
            meet(game, "P" .. i)
            game.give("nameplate1")
            game.pass(30)
            assert.equals(i, #game.sent)
            assert.is_true(game.sent[i].text ~= before)
            before = game.sent[i].text
            game.Thanks.Answered("whisper", true)
        end
        game.set("thanksMessages", "")
        meet(game, "Last")
        game.give("nameplate1")
        game.pass(5)
        assert.equals(12, #game.sent)
        assert.truthy(string.find(game.words(CARD), "The list is empty", 1, true))
    end)

    it("is at most three a minute, emotes among them", function()
        local game = start({ saved = { thanksWhisper = true, thanksEmote = true } })
        for i = 1, 4 do
            meet(game, "P" .. i)
            game.give("nameplate1")
            game.pass(3.5)
            game.Thanks.Answered("whisper", true)
        end
        assert.equals(3, #game.sent)
        game.Thanks.Emote({ guid = "x", name = "X" })
        assert.equals(0, #game.emotes)
        game.pass(61)
        game.Thanks.Emote({ guid = "x", name = "X" })
        assert.equals(1, #game.emotes)
    end)

    it("is cut to what the game takes, at a whole letter", function()
        local game =
            start({ saved = { thanksWhisper = true, thanksMessages = string.rep("\195\164", 119) .. " {buff}" } })
        meet(game)
        game.give("nameplate1", string.rep("\195\164", 20))
        game.pass(4)
        local text = game.sent[1].text
        assert.is_true(#text <= 255)
        assert.equals("\195\164", string.sub(text, -2))
    end)

    it("stands aside when the game blocks it, says so, and tries again after its switch", function()
        local game = start({ saved = SAVED })
        game.onSend = function()
            game.session:fire("ADDON_ACTION_BLOCKED", "Sundry", "SendChatMessage()")
        end
        meet(game)
        game.give("nameplate1")
        game.pass(8)
        assert.truthy(
            string.find(game.words(CARD), "without a click of yours. So Sundry has stopped doing it", 1, true)
        )
        meet(game, "Bob")
        game.give("nameplate1")
        game.pass(5)
        assert.equals("Bob", game.showing()) -- the card still comes
        assert.equals(1, #game.sent)
        game.set("thanksWhisper", false)
        game.set("thanksWhisper", true)
        meet(game, "Cid")
        game.pass(20)
        game.give("nameplate1")
        game.pass(5)
        assert.equals(2, #game.sent)
    end)

    it("stands aside after two without an answer", function()
        local game = start({ saved = SAVED })
        for i = 1, 3 do
            meet(game, "P" .. i)
            game.give("nameplate1")
            game.pass(30)
        end
        assert.equals(2, #game.sent)
        assert.equals(0, #game.session:errors())
    end)
end)

describe("the emote", function()
    it("is a click on the card, once, and the card says what was done", function()
        local game = start({ saved = { thanksEmote = true, thanksEmoteKind = "BOW" } })
        meet(game)
        game.give("nameplate1")
        assert.equals("Click to bow to them", game.says())
        game.session:script(game.cardFrame(), "OnClick", "LeftButton")
        game.session:script(game.cardFrame(), "OnClick", "LeftButton")
        assert.are.same({ "BOW Ann" }, game.emotes)
        assert.equals("You bowed to them.", game.says())
    end)

    it("says when the game refuses, and stands aside after two", function()
        local game = start({ saved = { thanksEmote = true } })
        game.place.noEmote = true
        meet(game)
        game.give("nameplate1")
        game.session:script(game.cardFrame(), "OnClick", "LeftButton")
        assert.equals("The game refused the emote.", game.says())
        game.session:script(game.cardFrame(), "OnClick", "LeftButton")
        assert.is_false(game.Thanks.Has("emote"))
        assert.truthy(string.find(game.words(CARD), "The game refused the emote. So Sundry has", 1, true))
    end)
end)

describe("the buff back", function()
    local SAVED = { thanksBuff = true }

    local function press(game)
        local button = game.button()
        game.session:script(button, "PreClick", "LeftButton")
        local did = {}
        for _, name in ipairs({ "type", "spell", "unit" }) do
            did[#did + 1] = button:GetAttribute(name) or "none"
        end
        game.session:script(button, "PostClick", "LeftButton")
        return table.concat(did, " ")
    end

    it("casts your class's buff on them in the click, and forgets them after it", function()
        local game = start({ saved = SAVED })
        meet(game)
        game.give("nameplate1")
        assert.equals("Click the icon to buff them back", game.says())
        assert.equals("spell " .. OWN .. " nameplate1", press(game))
        assert.is_nil(game.button():GetAttribute("unit"))
        game.session:fire("UNIT_SPELLCAST_SENT", "player", "Ann", "cast", 1243)
        game.session:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1243)
        assert.equals("You buffed them back.", game.says())
        assert.is_false(game.button():IsShown())
        assert.equals(0, game.listeners("UNIT_SPELLCAST_SENT"))
        assert.equals(0, #game.session:errors())
    end)

    it("is offered only when you know it, they lack it, and they can take it", function()
        for name, change in pairs({
            unknown = function(game)
                game.known = {}
            end,
            has = function(game)
                game.units.nameplate1.has[OWN] = {}
            end,
            group = function(game)
                game.units.nameplate1.has["Prayer of Fortitude"] = {}
            end,
            enemy = function(game)
                game.units.nameplate1.enemy = true
            end,
            dead = function(game)
                game.units.nameplate1.dead = true
            end,
            class = function(game)
                game.units.player.class = "WARRIOR"
            end,
        }) do
            local game = start({ saved = SAVED })
            meet(game)
            change(game)
            game.give("nameplate1")
            assert.equals("Ann", game.showing(), name)
            assert.is_nil(game.button(), name)
        end
    end)

    it("stays under the mouse while the card is drawn again, and goes with its person", function()
        local game = start({ saved = SAVED })
        meet(game)
        game.give("nameplate1")
        local button, hidden = game.button(), 0
        button:HookScript("OnHide", function()
            hidden = hidden + 1
        end)
        game.Card.Fill()
        assert.equals(0, hidden)
        assert.is_true(button:IsShown())
        game.units.nameplate1.has[OWN] = {}
        game.Card.Fill()
        assert.is_false(button:IsShown())
        assert.equals("Gave you this buff", game.says())
    end)

    it("does not cast on whoever has their nameplate now", function()
        local game = start({ saved = SAVED })
        meet(game)
        game.give("nameplate1")
        game.units.nameplate1 = person("Bob")
        assert.equals("none none none", press(game))
        assert.equals("They are out of sight.", game.says())
        game.units.nameplate7 = person("Ann")
        assert.equals("none none none", press(game)) -- the button went with them
    end)

    it("follows them to another nameplate", function()
        local game = start({ saved = SAVED })
        meet(game)
        game.give("nameplate1")
        game.units.nameplate7, game.units.nameplate1 = game.units.nameplate1, person("Bob")
        assert.equals("spell " .. OWN .. " nameplate7", press(game))
    end)

    it("tells a refusal from silence, and two silent ones stand aside", function()
        local game = start({ saved = SAVED })
        meet(game)
        game.give("nameplate1")
        press(game)
        game.session:fire("UI_ERROR_MESSAGE", 1, "Out of range.")
        game.pass(4)
        assert.equals("The game refused the buff.", game.says())
        assert.is_true(game.Thanks.Has("buff"))
        press(game)
        game.pass(3)
        meet(game, "Bob")
        game.pass(20)
        game.give("nameplate1")
        press(game)
        game.pass(3)
        assert.is_false(game.Thanks.Has("buff"))
        assert.is_false(game.button():IsShown())
        assert.truthy(string.find(game.words(CARD), "did not reach who buffed you", 1, true))
    end)

    it("stands aside, with one report, when the game keeps their buffs from us", function()
        local game = start({ saved = SAVED })
        game.session.env.C_UnitAuras.GetAuraDataBySpellName = function()
            error("no access")
        end
        meet(game)
        game.give("nameplate1")
        assert.equals("Ann", game.showing())
        assert.is_nil(game.button())
        game.Card.Fill()
        assert.equals(1, #game.session:errors())
        assert.truthy(string.find(game.words(CARD), "see which buffs they have. So Sundry has", 1, true))
    end)

    it("stands aside when the game cast it on somebody else", function()
        local game = start({ saved = SAVED })
        meet(game)
        game.give("nameplate1")
        press(game)
        game.session:fire("UNIT_SPELLCAST_SENT", "player", "Tester", "cast", 1243)
        game.session:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1243)
        assert.equals("It went to somebody else.", game.says())
        assert.is_false(game.Thanks.Has("buff"))
    end)
end)

-- Where a region of the card starts and ends, left to right, from the card's left edge.
local function across(card, region)
    local left, right
    for _, point in ipairs(region._points) do
        if string.find(point[1], "LEFT") then
            left = point[4]
        elseif string.find(point[1], "RIGHT") then
            right = card:GetWidth() + point[4]
        end
    end
    return left or right - region:GetWidth(), right or left + region:GetWidth()
end

describe("the size of the card", function()
    local ALL = { thanksBuff = true, thanksEmote = true }
    local LETTERS = { name = 15, buff = 13, words = 12 }

    it("is 65% at first, and the setting stays within 50% and 125%", function()
        local game = start()
        assert.are.same({ 209, 47 }, { game.cardFrame():GetSize() })
        game.set("thanksSize", 1)
        assert.are.same({ 322, 72 }, { game.cardFrame():GetSize() })
        game.set("thanksSize", 9)
        assert.are.same({ 403, 90 }, { game.cardFrame():GetSize() })
        game.set("thanksSize", 0)
        assert.are.same({ 161, 36 }, { game.cardFrame():GetSize() })
        local row = game.row("thanksSize")
        assert.are.same({ 0.5, 1.25, "%" }, { row.min, row.max, row.unit })
    end)

    it("keeps the words readable and on the card at every step", function()
        for percent = 50, 125, 5 do
            local game = start({ saved = { thanksSize = percent / 100, thanksBuff = true, thanksEmote = true } })
            meet(game)
            game.give("nameplate1")
            local card, shown = game.cardFrame(), 0
            local foot = 0
            for _, key in ipairs({ "name", "buff", "words" }) do
                local text = card[key]
                if text:IsShown() then
                    shown = shown + 1
                    local letters = LETTERS[key] * text._textScale
                    assert.is_true(letters >= 10.99, percent .. "% " .. key .. ": " .. letters)
                    local top = -text._points[1][5]
                    assert.is_true(top >= foot - 0.01, percent .. "% " .. key .. " lies on the line above")
                    foot = top + letters * 1.15
                    local _, right = across(card, text)
                    assert.is_true(right < across(card, card.back), percent .. "% " .. key .. " runs into the icon")
                end
            end
            assert.is_true(foot <= card:GetHeight() - 2, percent .. "%: below the card")
            assert.equals(percent >= 95 and 3 or 2, shown, percent .. "%")
        end
    end)

    it("keeps the button exactly on its picture, moved and scaled by DaylightUI, and while the size changes", function()
        local game = start({ saved = ALL })
        meet(game)
        game.give("nameplate1")
        for _, scale in ipairs({ 1, 0.8 }) do
            game.dui.fake.scale = scale
            game.dui.fake.moveFrame("plugin.Sundry.thanks", "CENTER", game.session.env.UIParent, "CENTER", -200, 90)
            for percent = 50, 125, 5 do
                game.set("thanksSize", percent / 100)
                local card, button = game.cardFrame(), game.button()
                local left, right = across(card, card.back)
                local x, y = card:GetCenter()
                local _, _, _, atX, atY = button:GetPoint(1)
                assert.equals(1, button:GetNumPoints())
                assert.equals(game.session.env.UIParent, button._parent)
                assert.are.same({ card.back:GetSize() }, { button:GetSize() })
                assert.is_true(math.abs(x - card:GetWidth() / 2 + (left + right) / 2 - atX) < 0.001, percent .. "%")
                assert.equals(y, atY)
                assert.equals(scale, button:GetScale())
                assert.is_true(button:IsShown())
            end
        end
        assert.equals(0, #game.session:errors())
    end)

    it("leaves the spot and the scale to DaylightUI", function()
        local game = start()
        local mover, card = game.dui.fake.movers["plugin.Sundry.thanks"], game.cardFrame()
        game.dui.fake.moveFrame("plugin.Sundry.thanks", "CENTER", game.session.env.UIParent, "CENTER", -200, 90)
        local placed, at, x, y = mover.placed, mover.at, card:GetCenter()
        game.set("thanksSize", 1.25)
        assert.are.same({ x, y }, { card:GetCenter() })
        assert.equals(at, mover.at)
        assert.are.same({ placed, 1, 0 }, { mover.placed, card:GetScale(), mover.saves })
    end)

    it("is that of the example too", function()
        local game = start({ saved = { thanksSize = 0.8 } })
        game.Card.Sample()
        assert.equals(258, game.cardFrame():GetWidth())
        game.set("thanksSize", 0.6)
        assert.equals("Tester", game.showing())
        assert.equals(193, game.cardFrame():GetWidth())
    end)

    it("shows news in place of the buff while it is small, and all of it in a tooltip", function()
        local game = start({ saved = { thanksEmote = true } })
        meet(game)
        game.give("nameplate1")
        local card, tooltip = game.cardFrame(), game.session.env.GameTooltip
        assert.is_true(card.buff:IsShown())
        assert.is_false(card.words:IsShown())
        game.session:script(card, "OnEnter")
        assert.is_true(card.words:IsShown())
        assert.is_false(card.buff:IsShown())
        assert.is_true(tooltip:IsOwned(card))
        game.session:script(card, "OnClick", "LeftButton")
        game.session:script(card, "OnLeave")
        assert.equals("You thanked them.", game.says())
        assert.is_true(card.words:IsShown())
        assert.is_false(tooltip:IsOwned(card))
        game.set("thanksSize", 1)
        game.session:script(card, "OnEnter")
        assert.is_true(card.buff:IsShown())
        assert.is_false(tooltip:IsOwned(card))
        assert.equals(0, #game.session:errors())
    end)
end)

describe("our messages", function()
    it("are about thirty, each thanks, each once, and each fits whoever it goes to", function()
        local game = start({ saved = { thanksWhisper = true } })
        local seen, list = {}, game.Thanks.Messages()
        assert.equals(30, #list)
        for _, line in ipairs(list) do
            assert.is_nil(seen[line], line)
            seen[line] = true
            local low = string.lower(line)
            assert.truthy(string.find(low, "thank", 1, true) or string.find(low, "appreciated", 1, true), line)
            assert.is_true(#line <= 80, line)
            assert.equals(game.Thanks.Clean(line), line)
            for word in string.gmatch(line, "{(.-)}") do
                assert.is_true(word == "name" or word == "buff", line)
            end
            -- The longest name the game allows, in letters of two bytes, and a long buff.
            local words = { name = string.rep("\195\164", 12), buff = "Greater Blessing of Sanctuary" }
            assert.is_true(#string.gsub(line, "{(%a+)}", words) <= 255, line)
        end
    end)

    it("do not replace a list of the player's own", function()
        local game = start({ saved = { thanksMessages = "Mine" } })
        assert.are.same({ "Mine" }, game.Thanks.Messages())
    end)
end)

describe("the page", function()
    local function open(game)
        local item, row = game.row("row:thanksMessages"), game.session.env.CreateFrame("Frame")
        item.build(row)
        item.update(row)
        local edit, words
        for _, button in ipairs(game.dui.fake.buttons) do
            edit = button.text:GetText() == "Edit messages" and button or edit
        end
        for _, one in ipairs(game.dui.fake.texts) do
            words = one.size == "small" and one.text:GetParent() == edit:GetParent() and one.text or words
        end
        return item, edit, function()
            item.update(row)
            return words:GetText()
        end
    end

    it("says how many messages there are and when they go out", function()
        local game = start({ saved = { thanksWhisper = true } })
        local item, _, words = open(game)
        assert.equals("30 messages. One of them is whispered to each person who buffs you.", words())
        assert.is_false(item.changed())
        game.set("thanksMessages", "One")
        assert.truthy(string.find(words(), "1 message, your own list.", 1, true))
        assert.is_true(item.changed())
        game.set("thanksWhisper", false)
        assert.truthy(string.find(words(), 'None goes out while "Whisper by itself" is off.', 1, true))
        game.Thanks.helper.Reset()
        assert.equals(30, #game.Thanks.Messages())
    end)

    it("opens the window, and only while the helper is on", function()
        local game = start()
        local _, edit, words = open(game)
        edit:Click()
        assert.is_true(game.Thanks.Editor.IsShown())
        game.set("thanks", false)
        words()
        assert.is_false(game.Thanks.Editor.IsShown())
        assert.is_false(edit:IsEnabled())
        assert.equals(0, #game.session:errors())
    end)

    it("stands aside for Manners", function()
        local game = start({
            install = function(env)
                env.C_AddOns.IsAddOnLoaded = function(name)
                    return name == "Manners"
                end
            end,
        })
        assert.equals(0, game.listeners("UNIT_AURA"))
        assert.truthy(string.find(game.words(CARD), "The AddOn Manners is on", 1, true))
    end)
end)
