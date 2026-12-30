-- Lightning Bug's sound (ADR-0146): once per burst of problems met for the first time this session,
-- known from an earlier session or not, for errors and blocked actions, whether the button shows or
-- not; the game's sound when the buzz is refused; and what /lbug status and /lbug sound test say.

local ADDON = "!LightningBug"

--- A session past its login, with world.kits for PlaySound's calls. `prepare(session)` runs first.
local function boot(opts, prepare)
    local session = Harness.new(opts)
    session.world.kits = {}
    session.env.PlaySound = function(kit, channel)
        table.insert(session.world.kits, { kit, channel })
        return true, 1
    end
    session.clock = 100
    session.env.GetTime = function()
        return session.clock
    end
    if prepare then
        prepare(session)
    end
    session:boot({ ADDON })
    return session, session.ns[ADDON]
end

local function raise(session, message)
    session.env.geterrorhandler()(message or "Interface/AddOns/Foo/Core.lua:12: boom")
    session:flush()
end

local function say(session, input)
    local from = #session:chat() + 1
    session.env.SlashCmdList.LIGHTNINGBUG(input)
    return table.concat(session:chat(), "\n", from)
end

describe("Lightning Bug's sound", function()
    it("plays for the first of a problem in a session, not for its repeats", function()
        local session = boot()
        assert.are.equal(0, #session.world.sounds)
        raise(session)
        assert.are.same({ { "Interface\\AddOns\\!LightningBug\\Media\\buzz.ogg", "Master" } }, session.world.sounds)
        session.clock = 200
        raise(session)
        assert.are.equal(1, #session.world.sounds)
        raise(session, "Interface/AddOns/Foo/Core.lua:13: other")
        assert.are.equal(2, #session.world.sounds)
        assert.are.equal(0, #session.world.kits)
    end)

    it("plays again in the next session for a problem already in the list", function()
        local session = boot()
        raise(session)
        local again, ns = boot({ saved = session:logout() })
        raise(again)
        assert.are.equal(1, #ns.Store.Problems())
        assert.are.equal(2, ns.Store.Problems()[1].count)
        assert.are.equal(1, #again.world.sounds)
        again.clock = 200
        raise(again)
        assert.are.equal(1, #again.world.sounds)
    end)

    it("plays for blocked and forbidden actions, each function of an AddOn on its own", function()
        local session, ns = boot()
        for i, action in ipairs({ "CastSpellByName()", "TargetUnit()", "TargetUnit()" }) do
            session.clock = 100 * i
            session:fire("ADDON_ACTION_BLOCKED", "Foo", action)
            session:flush()
        end
        assert.are.equal(2, #session.world.sounds)
        assert.are.equal(2, #ns.Store.Problems())
        session.clock = 400
        session:fire("ADDON_ACTION_FORBIDDEN", "Foo", "TargetUnit()")
        session:flush()
        session.clock = 500
        session:fire("MACRO_ACTION_BLOCKED", "TargetUnit()")
        session:flush()
        assert.are.equal(4, #session.world.sounds)
    end)

    it("finds a blocked action again that an older version saved", function()
        local message = "[ADDON_ACTION_BLOCKED] Foo tried to call the protected function 'TargetUnit()'."
        local session, ns = boot({
            saved = {
                LightningBugDB = {
                    schema = 1,
                    session = 3,
                    nextId = 2,
                    problems = {
                        {
                            id = 1,
                            kind = "blocked",
                            message = message,
                            signature = "blocked||[ADDON_ACTION_BLOCKED] Foo tried to call the protected function '?'.|",
                            count = 5,
                            session = 2,
                        },
                    },
                },
            },
        })
        session.env.debugstack = function()
            return ""
        end
        session:fire("ADDON_ACTION_BLOCKED", "Foo", "TargetUnit()")
        session:flush()
        assert.are.equal(1, #ns.Store.Problems())
        assert.are.equal(6, ns.Store.Problems()[1].count)
        assert.are.equal(1, #session.world.sounds)
    end)

    it("plays with the button hidden for good, and once for a burst", function()
        local session, ns = boot()
        ns.Store.Set("button", "never")
        for i = 1, 5 do
            raise(session, "Interface/AddOns/Foo/File" .. i .. ".lua:1: x")
        end
        assert.is_false(ns.Button.Frame():IsShown())
        assert.are.equal(1, #session.world.sounds)
    end)

    it("waits for the world after errors at load, then plays once", function()
        local session = Harness.new()
        session:load(ADDON)
        raise(session, "Interface/AddOns/Foo/A.lua:1: x")
        session:fire("PLAYER_LOGIN")
        raise(session, "Interface/AddOns/Foo/B.lua:1: x")
        assert.are.equal(0, #session.world.sounds)
        session:fire("PLAYER_ENTERING_WORLD", true, false)
        session:flush()
        assert.are.equal(1, #session.world.sounds)
        assert.are.same({}, { session.ns[ADDON].Capture.lastFault })
    end)

    it("waits behind a later loading screen too", function()
        local session = boot()
        session:fire("PLAYER_LEAVING_WORLD")
        raise(session)
        assert.are.equal(0, #session.world.sounds)
        session:fire("PLAYER_ENTERING_WORLD", false, false)
        session:flush()
        assert.are.equal(1, #session.world.sounds)
    end)

    it("stays quiet when it is off, and says nothing of a try", function()
        local session, ns = boot()
        ns.Store.Set("sound", "none")
        raise(session)
        assert.are.equal(0, #session.world.sounds + #session.world.kits)
        assert.matches("sound: off%. /lbug sound buzz turns it on%.", say(session, "sound test"))
        assert.are.equal(0, #session.world.sounds + #session.world.kits)
    end)

    it("plays the game's sound when the game refuses the buzz, and says so", function()
        for _, answer in ipairs({ "false", "nothing", "missing" }) do
            local session = boot(nil, function(s)
                if answer == "missing" then
                    s.world.noPlaySoundFile = true
                else
                    s.env.PlaySoundFile = function()
                        if answer == "false" then
                            return false
                        end
                    end
                end
            end)
            raise(session)
            assert.are.same({ { 0, "SFX" } }, session.world.kits, answer)
            assert.matches("the game would not play the buzz, so its own warning sound played", say(session, "status"))
        end
    end)

    it("says in /lbug status what the last try did", function()
        local session, ns = boot()
        assert.matches("sound: buzz, no try yet this session%.", say(session, "status"))
        raise(session)
        assert.matches(
            "sound: buzz, last try at %d%d:%d%d:%d%d: the game says the buzz played%.",
            say(session, "status")
        )
        session.env.PlaySoundFile = function() end
        session.env.PlaySound = function() end
        session.world.cvars.Sound_EnableAllSound = "0"
        local line = say(session, "sound test")
        assert.matches("the game would not play any sound%. The game's sound is turned off", line)
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("can be heard at once with /lbug sound test, which keeps the setting", function()
        local session, ns = boot()
        raise(session)
        say(session, "sound test") -- right after another sound
        assert.are.equal(2, #session.world.sounds)
        ns.Store.Set("sound", "game")
        assert.matches("sound: game, last try at .* the game says its warning sound played", say(session, "sound test"))
        assert.are.equal(1, #session.world.kits)
        assert.are.equal("game", ns.Store.Get("sound"))
    end)
end)
