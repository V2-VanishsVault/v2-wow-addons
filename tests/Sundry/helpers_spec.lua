-- The register of helpers: what starts and stops them, and that one that fails stops nobody else.
local Boot = dofile("tests/Sundry/boot.lua")

-- Two helpers of our own, with a log of what ran. extra(helper, log) may change the first.
local function start(opts, extra)
    local log, first, second = {}, nil, nil
    opts = opts or {}
    opts.adapter = function(ns)
        local function add(id)
            local helper =
                ns.Helper(id, { name = id, page = "moments", line = "A line.", defaults = { [id .. "Size"] = 1 } })
            function helper.Start()
                log[#log + 1] = id .. " start"
                helper.On("SOME_EVENT", function(value)
                    log[#log + 1] = id .. " hears " .. tostring(value)
                end)
            end
            function helper.Stop()
                log[#log + 1] = id .. " stop"
            end
            function helper.Changed(path)
                log[#log + 1] = id .. " " .. path
            end
            return helper
        end
        first, second = add("first"), add("second")
        if extra then
            extra(first, log, ns)
        end
    end
    local game = Boot.start(Harness, opts)
    return game, log, first, second
end

describe("a helper", function()
    it("starts and stops with its switch", function()
        local game, log, first = start()
        assert.are.same({}, log)
        game.set("first", true)
        assert.is_true(first.IsRunning())
        game.session:fire("SOME_EVENT", 7)
        game.set("first", false)
        game.session:fire("SOME_EVENT", 8)
        assert.are.same({ "first start", "first hears 7", "first stop" }, log)
        assert.equals(0, game.listeners("SOME_EVENT"))
        game.set("first", true)
        game.session:fire("SOME_EVENT", 9)
        assert.equals("first hears 9", log[#log])
        assert.equals(1, game.ownFrames()) -- the same frame again
    end)

    it("starts at login when its switch is on, also in a fight", function()
        for _, combat in ipairs({ false, true }) do
            local _, log = start({ saved = { second = true }, combat = combat })
            assert.are.same({ "second start" }, log)
        end
    end)

    it("hears of its own settings, and only while it runs", function()
        local game, log = start()
        game.set("firstSize", 2)
        game.set("first", true)
        game.set("firstSize", 3)
        game.set("secondSize", 3)
        assert.are.same({ "first start", "first firstSize" }, log)
    end)

    it("waits for the end of a fight when its switch is flipped in one", function()
        local game, log = start()
        game.session:setCombat(true)
        game.set("first", true)
        assert.are.same({}, log)
        assert.is_not_nil(string.find(game.words("first"), "starts when it ends", 1, true))
        game.session:setCombat(false)
        assert.are.same({ "first start" }, log)
        assert.is_nil(string.find(game.words("first"), "starts when it ends", 1, true))
        -- On and off again in one fight: nothing happens.
        game.session:setCombat(true)
        game.set("second", true)
        game.set("second", false)
        game.session:setCombat(false)
        assert.are.same({ "first start" }, log)
    end)

    it("has no card and never runs until it is built", function()
        local game = start({ saved = { first = true } }, function(helper)
            helper.Start = nil
        end)
        assert.is_nil(game.card("first"))
        assert.is_nil(game.module.defaults.first)
        game.set("first", true)
        game.set("firstSize", 2)
        assert.equals(0, game.ownFrames())
        assert.equals(0, #game.session:errors())
    end)
end)

describe("what a helper holds", function()
    it("is let go when it stops", function()
        local game, log, first = start({ saved = { first = true } })
        first.After(5, function()
            log[#log + 1] = "late"
        end)
        assert.are.same({ 5 }, game.timers())
        game.set("first", false)
        assert.are.same({}, game.timers())
        game.session:flush()
        assert.are.same({ "first start", "first stop" }, log)
    end)

    it("cannot be taken while it is off", function()
        local game, log, first = start()
        local function run()
            log[#log + 1] = "ran"
        end
        first.On("SOME_EVENT", run)
        first.After(1, run)
        first.AfterFight("x", run)
        game.session:fire("SOME_EVENT")
        game.session:flush()
        assert.are.same({}, log)
        assert.equals(0, game.ownFrames())
    end)

    it("holds one timer of a name, and as many as you like without", function()
        local game, log, first = start({ saved = { first = true } })
        for i = 1, 2 do
            first.After(1, function()
                log[#log + 1] = "named " .. i
            end, "name")
            first.After(1, function()
                log[#log + 1] = "plain " .. i
            end)
        end
        game.session:flush()
        assert.are.same({ "first start", "named 1", "plain 1", "plain 2" }, log)
        first.After(1, function()
            log[#log + 1] = "named again"
        end, "name")
        game.session:flush()
        assert.equals("named again", log[#log])
    end)

    it("waits for the end of a fight, the newest of a name once", function()
        local game, log, first = start({ saved = { first = true } })
        local function wait(words)
            first.AfterFight("gear", function()
                log[#log + 1] = words
            end)
        end
        wait("now")
        game.session:setCombat(true)
        wait("old")
        wait("new")
        assert.are.same({ "first start", "now" }, log)
        game.session:setCombat(false)
        game.session:setCombat(true)
        game.session:setCombat(false)
        assert.are.same({ "first start", "now", "new" }, log)
    end)
end)

describe("a helper that fails", function()
    it("stops, is reported once, and the others go on", function()
        for _, where in ipairs({ "start", "event", "timer", "changed", "fight" }) do
            local game, log, first, second = start({ saved = { second = true } }, function(helper)
                local function boom()
                    error("boom", 0)
                end
                local Start = helper.Start
                function helper.Start()
                    Start()
                    helper.After(9, function() end)
                    if where == "start" then
                        boom()
                    elseif where == "event" then
                        helper.On("BAD_EVENT", boom)
                    elseif where == "timer" then
                        helper.After(1, boom)
                    elseif where == "fight" then
                        helper.On("BAD_EVENT", function()
                            helper.AfterFight("x", boom)
                        end)
                    end
                end
                if where == "changed" then
                    helper.Changed = boom
                end
            end)
            game.set("first", true)
            game.session:fire("BAD_EVENT")
            game.session:flush()
            game.set("firstSize", 2)
            assert.are.same({ "boom" }, game.session:errors(), where)
            assert.is_false(first.IsRunning(), where)
            assert.equals("first stop", log[#log], where)
            assert.are.same({}, game.timers(), where)
            assert.is_not_nil(string.find(game.words("first"), 'An error in Sundry switched "first" off', 1, true))
            -- Its switch does not start it again before a reload.
            game.set("first", false)
            game.set("first", true)
            assert.is_false(first.IsRunning(), where)
            assert.is_true(second.IsRunning(), where)
            game.session:fire("SOME_EVENT", 1)
            assert.equals("second hears 1", log[#log], where)
        end
    end)

    it("is still let go of when its Stop fails too", function()
        local game, _, first = start({ saved = { first = true } }, function(helper)
            function helper.Stop()
                error("stop", 0)
            end
        end)
        game.set("first", false)
        assert.are.same({ "stop" }, game.session:errors())
        assert.is_false(first.IsRunning())
        assert.equals(0, game.listeners("SOME_EVENT"))
    end)

    it("hears nothing more of an event whose first listener stopped it", function()
        local game, log = start({ saved = { first = true } }, function(helper, log)
            function helper.Start()
                helper.On("SOME_EVENT", function()
                    error("boom", 0)
                end)
                helper.On("SOME_EVENT", function()
                    log[#log + 1] = "second listener"
                end)
            end
        end)
        game.session:fire("SOME_EVENT")
        assert.are.same({ "first stop" }, log)
    end)
end)

describe("registering", function()
    it("refuses what would break another helper", function()
        start(nil, function(_, _, ns)
            local function bad(id, spec)
                spec.name, spec.line, spec.page = spec.name or "Name", "Line.", spec.page or "moments"
                assert.is_false((pcall(ns.Helper, id, spec)), id)
            end
            bad("first", {}) -- the id is taken
            bad("third", { defaults = { firstSize = 1 } }) -- so is this key
            bad("third", { defaults = { third = true } }) -- a switch is never on at first
            bad("third", { page = "nowhere" })
            bad("third", { name = "" })
            bad("bad id", {})
            ns.Helper("third", { name = "Name", line = "Line.", page = "moments" }) -- the refused ones left nothing
        end)
    end)
end)
