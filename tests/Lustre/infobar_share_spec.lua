-- The hidden messages between Lustre users (InfoBar/Share.lua).
local Info = dofile("tests/Lustre/infobar.lua")(Harness)

local RESULTS =
    { Success = 0, AddonMessageThrottle = 3, NotInGroup = 5, ChannelThrottle = 8, AddOnMessageLockdown = 11 }

local function boot(state)
    state = state or {}
    state.sent, state.prefixes, state.result, state.waits = {}, {}, state.result or 0, {}
    if state.group == nil then
        state.group = true
    end
    local it = Info.boot({
        before = function(_, it)
            local env = it.env
            it.world.now = 1000
            it.world.playerName = "Tester Smith"
            env.Enum.SendAddonMessageResult = RESULTS
            env.Enum.RegisterAddonMessagePrefixResult =
                { Success = 0, DuplicatePrefix = 1, InvalidPrefix = 2, MaxPrefixes = 3 }
            env.LE_PARTY_CATEGORY_INSTANCE = 2
            env.IsInGroup = function(category)
                if category == 2 then
                    return state.instance == true
                end
                return state.group
            end
            env.IsInRaid = function()
                return state.raid == true
            end
            env.IsInGuild = function()
                return state.guild == true
            end
            env.C_ChatInfo = {
                RegisterAddonMessagePrefix = function(prefix)
                    table.insert(state.prefixes, prefix)
                    return state.registered or 0
                end,
                InChatMessagingLockdown = function()
                    return state.locked or false
                end,
                SendAddonMessage = function(prefix, text, channel)
                    if state.raise then
                        error("no")
                    end
                    table.insert(state.sent, prefix .. " " .. channel .. " " .. text)
                    return state.result
                end,
            }
            env.C_Timer.NewTimer = function(seconds, fn)
                local handle = { seconds = seconds, fn = fn }
                function handle.Cancel()
                    handle.cancelled = true
                end
                table.insert(state.waits, handle)
                return handle
            end
        end,
    })
    it.state, it.Share = state, it.ns.Share
    --- Lets the waiting timers run, once.
    function it.wait()
        local now = state.waits
        state.waits = {}
        for _, handle in ipairs(now) do
            if not handle.cancelled then
                it.world.now = it.world.now + handle.seconds
                handle.fn()
            end
        end
    end
    function it.hear(text, channel, sender, prefix)
        it.session:fire(
            "CHAT_MSG_ADDON",
            prefix or "LustreShare",
            text,
            channel or "PARTY",
            sender or "Ana Jones-Realm"
        )
    end
    return it
end

describe("the channel between Lustre users", function()
    it("does nothing until someone listens or sends", function()
        local it = boot()
        assert.equal(0, #it.state.prefixes)
        assert.equal(0, #it.state.sent)
    end)

    it("sends to the channel of the group we are in", function()
        local it = boot()
        assert.is_true(it.Share.Send("xp", "1;2", "PARTY"))
        it.state.raid = true
        assert.is_true(it.Share.Send("xp", "1;2", "PARTY"))
        it.state.instance, it.state.guild = true, true
        assert.is_true(it.Share.Send("xp", "1;2", "PARTY"))
        it.world.now = 2000
        assert.is_true(it.Share.Send("did", "a", "GUILD"))
        assert.equal(
            "LustreShare PARTY 1|xp|1;2,LustreShare RAID 1|xp|1;2,LustreShare INSTANCE_CHAT 1|xp|1;2,LustreShare GUILD 1|did|a",
            table.concat(it.state.sent, ",")
        )
    end)

    it("says why it sends nothing", function()
        local it = boot({ group = false })
        local function why(...)
            local ok, reason = it.Share.Send(...)
            assert.is_false(ok)
            return reason
        end
        assert.equal("you are in no group", why("xp", "1", "PARTY"))
        assert.equal("you are in no guild", why("xp", "1", "GUILD"))
        assert.equal("no such place", why("xp", "1", "SAY"))
        assert.equal("the message is too long", why("xp", string.rep("a", 201), "PARTY"))
        assert.equal("the message has signs that cannot be sent", why("xp", "a|b", "PARTY"))
        assert.equal("the message has signs that cannot be sent", why("xp", "a\nb", "PARTY"))
        assert.equal("a kind is a short word", why("x p", "1", "PARTY"))
        assert.equal("a message is text", why("xp", 5, "PARTY"))
        assert.equal("a hidden value cannot be sent", why("xp", Harness.secret("1"), "PARTY"))
        assert.equal(0, #it.state.sent)
        assert.equal(0, #it.seen)
    end)

    it("sends nothing while the game restricts messages, also when it hides whether it does", function()
        local it = boot({ locked = true })
        assert.is_false(it.Share.CanSend("PARTY"))
        assert.is_false((it.Share.Send("xp", "1", "PARTY")))
        it.state.locked = Harness.secret(false)
        assert.is_false(it.Share.CanSend("PARTY"))
        it.state.locked = false
        assert.is_true(it.Share.CanSend("PARTY"))
        assert.equal(0, #it.state.sent)
    end)

    it("sends three at once, then one a second", function()
        local it = boot()
        for i = 1, 5 do
            assert.is_true(it.Share.Send("k" .. i, "", "PARTY"))
        end
        assert.equal(3, #it.state.sent)
        it.wait()
        assert.equal(4, #it.state.sent)
        it.wait()
        assert.equal(5, #it.state.sent)
        assert.equal("LustreShare PARTY 1|k5|", it.state.sent[5])
        assert.equal(0, #it.state.waits)
    end)

    it("puts a newer message in the place of a waiting one, when asked to", function()
        local it = boot()
        for _ = 1, 3 do
            it.Share.Send("a", "", "PARTY")
        end
        it.Share.Send("xp", "1", "PARTY", "latest")
        it.Share.Send("xp", "2", "PARTY", "latest")
        it.Share.Send("other", "1", "PARTY")
        it.Share.Send("other", "2", "PARTY")
        for _ = 1, 6 do
            it.wait()
        end
        assert.equal(6, #it.state.sent)
        assert.equal("LustreShare PARTY 1|xp|2", it.state.sent[4])
    end)

    it("keeps a message the game had no room for, and forgets an old one", function()
        local it = boot({ result = RESULTS.AddonMessageThrottle })
        assert.is_true(it.Share.Send("xp", "1", "PARTY"))
        it.state.result = 0
        it.wait()
        assert.equal(2, #it.state.sent)
        it.state.result = RESULTS.ChannelThrottle
        it.Share.Send("xp", "2", "PARTY")
        it.world.now = it.world.now + 100
        it.wait()
        assert.equal(3, #it.state.sent)
        assert.equal(0, #it.state.waits)
    end)

    it("drops what waits when we leave the group or the feature goes off", function()
        local it = boot()
        for _ = 1, 4 do
            it.Share.Send("a", "", "PARTY")
        end
        it.state.group = false
        it.wait()
        assert.equal(3, #it.state.sent)
        it.state.group = true
        for _ = 1, 5 do
            it.Share.Send("a", "", "PARTY")
        end
        local before = #it.state.sent
        it.Share.Drop("a")
        it.wait()
        assert.equal(before, #it.state.sent)
    end)

    it("asks again before a waiting message goes out", function()
        local it = boot()
        local on, asked = true, 0
        local function may()
            asked = asked + 1
            return on
        end
        for i = 1, 5 do
            assert.is_true(it.Share.Send("a", tostring(i), "PARTY", nil, may))
        end
        assert.equal(3, #it.state.sent)
        assert.truthy(asked >= 3)
        on = false -- the switch goes off in a fight, and nobody calls Drop
        it.wait()
        it.wait()
        assert.equal(3, #it.state.sent)
        it.Share.Send("a", "6", "PARTY", nil, function()
            error("the question broke")
        end)
        assert.equal(3, #it.state.sent)
        assert.equal(1, #it.seen)
    end)

    it("tells who sent it once the game has taken a message, and only then", function()
        local it = boot({ result = RESULTS.AddonMessageThrottle })
        local gone = 0
        local function send(may)
            it.Share.Send("a", "", "PARTY", nil, may, function()
                gone = gone + 1
            end)
        end
        send()
        assert.equal(0, gone)
        it.state.result = 0
        it.wait()
        assert.equal(1, gone)
        it.state.result = RESULTS.NotInGroup
        send()
        it.state.raise = true
        send()
        it.state.raise, it.state.result = false, 0
        it.world.now = it.world.now + 10
        send(function()
            return false
        end)
        assert.equal(1, gone)
        assert.equal(1, #it.seen) -- the raised one
        it.Share.Send("a", "", "PARTY", nil, nil, function()
            error("the sender broke")
        end)
        send()
        assert.equal(2, gone)
        assert.equal(2, #it.seen)
    end)

    it("takes no endless queue", function()
        local it = boot()
        local taken = 0
        for _ = 1, 40 do
            taken = taken + (it.Share.Send("a", "", "PARTY") and 1 or 0)
        end
        assert.equal(23, taken)
    end)

    it("reports an error of the game's and goes on", function()
        local it = boot({ raise = true })
        assert.is_true(it.Share.Send("a", "", "PARTY"))
        assert.equal(1, #it.seen)
        it.state.raise = false
        it.Share.Send("b", "", "PARTY")
        assert.equal(1, #it.state.sent)
    end)

    it("hears others, and only well-formed messages", function()
        local it = boot()
        local got = {}
        it.Share.On("xp", function(sender, payload, where)
            got[#got + 1] = sender .. " " .. payload .. " " .. where
        end)
        assert.equal("LustreShare", it.state.prefixes[1])
        it.hear("1|xp|5;6")
        it.hear("1|xp|", "INSTANCE_CHAT")
        it.hear("1|xp|7", "GUILD")
        assert.equal("Ana Jones-Realm 5;6 PARTY,Ana Jones-Realm  PARTY,Ana Jones-Realm 7 GUILD", table.concat(got, ","))
        it.hear("2|xp|5")
        it.hear("1|other|5")
        it.hear("1|xp")
        it.hear("")
        it.hear("1|xp|a|b")
        it.hear("1|xp||cffff0000red")
        it.hear("1|xp|" .. string.rep("a", 201))
        it.hear("1|xp|5", "WHISPER")
        it.hear("1|xp|5", "PARTY", "")
        it.hear("1|xp|5", "PARTY", "|cffff0000Ana")
        it.hear("1|xp|5", "PARTY", nil, "Another")
        it.hear(Harness.secret("1|xp|5"))
        it.hear("1|xp|5", Harness.secret("PARTY"))
        it.hear("1|xp|5", "PARTY", Harness.secret("Ana"))
        it.hear("1|xp|5", "PARTY", nil, Harness.secret("LustreShare"))
        assert.equal(3, #got)
        assert.equal(0, #it.seen)
    end)

    it("does not give our own messages back, but hears a namesake from another realm", function()
        local it = boot()
        local got = 0
        it.Share.On("xp", function()
            got = got + 1
        end)
        it.hear("1|xp|5", "PARTY", "Tester Smith")
        it.hear("1|xp|5", "PARTY", "Tester Smith-TestRealm")
        assert.equal(0, got)
        it.hear("1|xp|5", "PARTY", "Tester Smith-Elsewhere")
        assert.equal(1, got)
    end)

    it("joins a name and a surname as the senders have it", function()
        local it = boot()
        it.env.UnitName = function()
            return "Ana", "Jones"
        end
        assert.equal("Ana Jones", it.Share.UnitName("party1"))
        assert.equal("Ana Jones", it.Share.SenderName("Ana Jones-Realm"))
        it.env.UnitName = function()
            return Harness.secret("Ana"), nil
        end
        assert.is_nil(it.Share.UnitName("party1"))
        assert.is_nil(it.Share.SenderName(Harness.secret("Ana")))
    end)

    it("keeps the others when one listener fails", function()
        local it = boot()
        local got, calls = 0, 0
        it.Share.On("bad", function()
            calls = calls + 1
            error("bad one")
        end)
        it.Share.On("xp", function()
            got = got + 1
        end)
        it.hear("1|bad|")
        it.hear("1|bad|")
        it.hear("1|xp|")
        assert.equal(1, calls)
        assert.equal(1, got)
        assert.equal(1, #it.seen)
    end)

    it("stops listening", function()
        local it = boot()
        local got = 0
        local off = it.Share.On("xp", function()
            got = got + 1
        end)
        off()
        off()
        it.hear("1|xp|")
        assert.equal(0, got)
        it.Share.On("xp", function()
            got = got + 1
        end)
        it.hear("1|xp|")
        assert.equal(1, got)
        assert.equal(1, #it.state.prefixes)
    end)

    it("says so when the game refuses the prefix", function()
        local it = boot({ registered = 3 })
        it.Share.On("xp", function() end)
        assert.equal(1, #it.seen)
    end)
end)
