-- What goes on in a fight (ADR-0122): the tabs are locked, but kills and loot show on the open tab at once, whichever
-- it is, and the other tab gets its dot. For each guide with tabs, and with frames that the game protects or not.
-- The fakes draw as the real AddOns do; what the game itself protects is only seen in the game.
local Boot = dofile("tests/GuideTandem/boot.lua")
local Other = dofile("tests/GuideTandem/other_guide.lua")
local RestedXP = dofile("tests/stubs/restedxp.lua")
local Guidelime = dofile("tests/stubs/guidelime.lua")
local Zygor = dofile("tests/stubs/zygor.lua")
local AzerothPilot = dofile("tests/stubs/azerothpilot.lua")

local function log(boars, talons, extra)
    return {
        { id = 7, state = "active", objs = { { text = "Boars slain " .. boars .. "/8", done = boars == 8 } } },
        {
            id = 9,
            state = "active",
            item = extra ~= nil, -- a quest with an item button
            extra = extra,
            objs = { { text = "Sharp Talon " .. talons .. "/12", done = false } },
        },
    }
end

-- Each: start(tab, protected) -> game; goal(game, words) = the guide counts it; sees(game, words); frame(game).
local GUIDES = {
    {
        name = "Polestar",
        start = function(opts)
            return Boot.start(Harness, opts)
        end,
        goal = function(game, words)
            game.polestar.fake.goal(words)
        end,
        sees = function(game, words)
            return game.polestar.fake.sees(words)
        end,
        frame = function(game)
            return game.frame
        end,
    },
    {
        name = "Guidelime",
        start = function(opts, protected)
            opts.polestar = false
            opts.install = Guidelime.install({ locked = protected and "window" or nil })
            local game = Boot.start(Harness, opts)
            game.second()
            return game
        end,
        goal = function(game, words)
            game.lime.goal(words)
        end,
        sees = function(game, words)
            return game.lime.sees(words)
        end,
        frame = function() end, -- its fake protects it
    },
    {
        name = "Azeroth Pilot Reloaded",
        start = function(opts, protected)
            opts.polestar = false
            opts.install = AzerothPilot.install({ secure = protected })
            return Boot.start(Harness, opts)
        end,
        goal = function(game, words)
            game.apr.goal(words)
        end,
        sees = function(game, words)
            return game.apr.sees(words)
        end,
        frame = function() end, -- its fake protects it
    },
    {
        name = "Zygor Guides",
        start = function(opts, protected)
            opts.polestar = false
            opts.install = function(game)
                game.zygor = Zygor.install(game, { protected = protected, bar = "snapped" })
            end
            local game = Boot.start(Harness, opts)
            game.zygor.start()
            game.second()
            return game
        end,
        goal = function(game, words)
            game.zygor.goal(words)
        end,
        sees = function(game, words)
            return game.zygor.sees(words)
        end,
        frame = function() end, -- its fake protects it
    },
    {
        name = "a made-up guide",
        start = function(opts, protected)
            opts.polestar = false
            opts.compass = { protected = protected }
            return Other.start(Harness, opts)
        end,
        goal = function(game, words)
            game.compass.goal(words)
        end,
        sees = function(game, words)
            return game.compass.sees(words)
        end,
        frame = function() end,
    },
}
for _, second in ipairs({ false, true }) do
    GUIDES[#GUIDES + 1] = {
        name = second and "RestedXP's V2 window" or "RestedXP's V1 window",
        start = function(opts)
            opts.polestar = false
            opts.install = function(game)
                game.fake = RestedXP.install(game.session, { v2 = second }).fake
            end
            return Boot.start(Harness, opts)
        end,
        goal = function(game, words)
            game.fake.goal(words)
        end,
        sees = function(game, words)
            return game.fake.sees(words)
        end,
        frame = function(game)
            return game.fake.frame
        end,
    }
end

for _, guide in ipairs(GUIDES) do
    for _, protected in ipairs({ "nothing", "the guide's window", "the quest list" }) do
        describe(guide.name .. " in a fight, with " .. protected .. " protected", function()
            local function start(tab)
                local game = guide.start({
                    char = { tab = tab },
                    quests = { quests = log(0, 0) },
                }, protected == "the guide's window")
                local frame = protected == "the guide's window" and guide.frame(game)
                    or protected == "the quest list" and game.quests.tracker.holder
                if frame then
                    Boot.protect(game.session, frame)
                end
                assert.equals(tab, game.ns.Dock.State().shown)
                game.session:setCombat(true)
                game.session:flush()
                return game
            end
            -- The quest log changes: the guide hears it, and DaylightUI's list. Nobody waits for the fight's end.
            local function credit(game, words, quests)
                guide.goal(game, words)
                game.quests.setQuests(quests)
                game.session:flush()
            end
            local function done(game, tab)
                assert.equals(tab, game.ns.Dock.State().shown)
                game.session:setCombat(false)
                game.session:flush()
                assert.equals(tab, game.ns.Dock.State().shown)
                assert.are.same({}, game.session:errors())
                assert.is_nil(game.quests.complaint())
            end

            it("a kill and a looted corpse show in the guide, and put a dot on Quests", function()
                local game = start("guide")
                assert.is_false(game.dot("quests"))
                credit(game, "Boars slain 1/8", log(1, 0))
                assert.is_true(guide.sees(game, "Boars slain 1/8"))
                assert.is_true(game.dot("quests"))
                assert.is_false(game.dot("guide"))
                assert.is_false(game.quests.tracker.view:IsShown())
                credit(game, "Sharp Talon 1/12", log(1, 1))
                assert.is_true(guide.sees(game, "Sharp Talon 1/12"))
                done(game, "guide")
            end)

            it("a kill and a looted corpse show on the quest list, and put a dot on Guide", function()
                local game = start("quests")
                local at = { game.quests.tracker.holder:GetPoint(1) }
                assert.is_true(game.quests.sees("Boars slain 0/8"))
                assert.is_false(game.dot("guide"))
                credit(game, "Boars slain 1/8", log(1, 0))
                assert.is_true(game.quests.sees("Boars slain 1/8"))
                assert.is_true(game.dot("guide"))
                assert.is_false(game.dot("quests"))
                credit(game, "Sharp Talon 1/12", log(1, 1))
                assert.is_true(game.quests.sees("Sharp Talon 1/12"))
                assert.is_false(guide.sees(game, "Sharp Talon 1/12")) -- the guide drew itself, and stays out of sight
                assert.are.same(at, { game.quests.tracker.holder:GetPoint(1) })
                done(game, "quests")
            end)
        end)
    end
end

describe("a quest list that waits with its height for the end of a fight", function()
    -- A row that grows over a quest with an item button: DaylightUI paints the new numbers, and moves nothing.
    local function start(tab)
        local game = Boot.start(Harness, { char = { tab = tab }, quests = { quests = log(0, 0, 0) } })
        game.session:setCombat(true)
        return game
    end
    local function change(game)
        local quests = log(1, 1, 0)
        quests[1].extra = 14
        game.quests.setQuests(quests)
        game.session:flush()
    end

    it("still shows the new numbers", function()
        local game = start("quests")
        local height = game.quests.tracker.contentHeight
        change(game)
        assert.equals(height, game.quests.tracker.contentHeight)
        assert.is_true(game.quests.sees("Boars slain 1/8"))
        assert.is_true(game.quests.sees("Sharp Talon 1/12"))
        assert.is_true(game.dot("guide"))
        game.session:setCombat(false)
        game.session:flush()
        assert.equals(height + 14, game.quests.tracker.contentHeight)
        assert.are.same({}, game.session:errors())
    end)

    it("still puts the dot on Quests, and a DaylightUI that does not tell puts it there after the fight", function()
        local game = start("guide")
        change(game)
        assert.is_true(game.dot("quests"))

        game = Boot.start(Harness, {
            quests = { quests = log(0, 0, 0) },
            before = function(starting)
                starting.quests.tracker.ReportRows = nil
            end,
        })
        game.session:setCombat(true)
        change(game)
        assert.is_false(game.dot("quests"))
        game.session:setCombat(false)
        game.session:flush()
        assert.is_true(game.dot("quests"))
        assert.are.same({}, game.session:errors())
    end)
end)
