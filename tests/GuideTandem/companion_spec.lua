-- The contract for a companion, an AddOn that stands beside the guide's window (Core/Guides.lua, Dock.Stand and
-- Dock.OnMoved): with the made-up Compass as one, beside Polestar, and with Compass as the guide.
local Other = dofile("tests/GuideTandem/other_guide.lua")

local TWO = { { id = 7, state = "active" }, { id = 9, state = "active" } }

local function start(opts)
    opts = opts or {}
    opts.compass = opts.compass or {}
    opts.compass.companion = true
    opts.quests = { quests = TWO }
    return Other.start(Harness, opts)
end

local function clean(game)
    assert.are.same({}, game.session:errors())
end

describe("a companion", function()
    it("never has the tabs, and does not count as a guide", function()
        local game = start({ polestar = false, char = { guide = "compass" } })
        assert.is_nil(game.ns.Guides.Current())
        assert.is_false(game.ns.Dock.State().on)
        assert.is_not_nil(game.page("No guide AddOn is running"))
        assert.is_nil(string.find(game.page("No guide AddOn is running"), "Compass", 1, true))
        assert.are.same({}, (select(2, game.menu().choices())))
        assert.is_nil(game.question())
        assert.is_nil(game.compass.at[1]) -- it asked, and there is no window
        clean(game)
        game = start()
        assert.is_false(game.asksForGuide())
        clean(game)
    end)

    it("has a look and a place, each with a switch and a line on its card", function()
        local game = start({ compass = { placeWords = "It stands under the guide." } })
        assert.is_true(game.compass.look)
        assert.is_true(game.shows("look_compass"))
        assert.is_true(game.shows("place_compass"))
        assert.is_not_nil(game.page("It stands under the guide."))
        assert.equals(game.frame, game.compass.at[1])
        game.set("place_compass", false)
        assert.is_nil(game.compass.at)
        assert.is_true(game.compass.look)
        game.session:setCombat(true)
        game.set("place_compass", true)
        assert.is_nil(game.compass.at)
        assert.is_not_nil(game.page("This changes when it ends"))
        game.session:setCombat(false)
        assert.equals(game.frame, game.compass.at[1])
        clean(game)
        assert.is_nil(start({ compass = { placeDefault = false } }).compass.at)
    end)

    it("gets its place after a login or a late start in a fight, and its look at once", function()
        for _, late in ipairs({ false, true }) do
            local game = start({ login = false, compass = { away = late } })
            if late then
                game.login()
            end
            game.session:setCombat(true)
            if late then
                game.loads(Other.FOLDER)
            else
                game.login()
            end
            assert.is_true(game.compass.look)
            assert.is_nil(game.compass.at)
            assert.are.same({}, game.compass.placed)
            assert.is_not_nil(game.page("This changes when it ends"))
            game.session:setCombat(false)
            game.session:flush()
            assert.are.same({ true }, game.compass.placed)
            assert.equals(game.frame, game.compass.at[1])
            assert.is_nil(game.page("This changes when it ends"))
            clean(game)
        end
    end)

    it("an error in its place in a fight stops it at once, and puts it back after", function()
        local game = start()
        game.session:setCombat(true)
        game.ns.failPlace = true
        game.polestar.UI.GuideFrame.ApplyPosition()
        game.session:flush()
        assert.are.same({ "no place" }, game.session:errors())
        assert.are.same({ true }, game.compass.placed)
        local follows = game.compass.follows
        game.polestar.UI.GuideFrame.ApplyPosition()
        assert.equals(follows, game.compass.follows)
        assert.is_not_nil(game.page("the place of Compass"))
        game.session:setCombat(false)
        assert.are.same({ true, false }, game.compass.placed)
        assert.is_nil(game.compass.at)
        assert.is_true(game.compass.look)
    end)

    it("an error in its place stops that alone", function()
        local game = start()
        game.ns.failPlace = true
        game.click("quests")
        assert.are.same({ "no place" }, game.session:errors())
        assert.equals("quests", game.ns.Dock.State().shown)
        assert.is_not_nil(game.page("the place of Compass"))
        assert.is_true(game.compass.look)
    end)

    it("hears when the window moves, goes, comes back and is dragged, in a fight too", function()
        local game = start()
        game.session:setCombat(true)
        local before = game.compass.follows
        game.polestar.UI.GuideFrame.ApplyPosition()
        assert.is_true(game.compass.follows > before)
        game.polestar.fake.hide(true)
        assert.is_nil(game.compass.at[1])
        game.polestar.fake.hide(false)
        assert.equals(game.frame, game.compass.at[1])
        game.polestar.UI.GuideFrame.DragStart()
        before = game.compass.follows
        game.session:script(game.ns.Tabs.Row(), "OnUpdate", 0.02)
        assert.equals(before + 1, game.compass.follows)
        game.polestar.UI.GuideFrame.DragStop()
        game.session:setCombat(false)
        game.set("dock", false)
        assert.is_nil(game.compass.at[1])
        clean(game)
    end)
end)

describe("a companion without the tabs", function()
    local function cases()
        return {
            ["the tabs off"] = { saved = { dock = false } },
            ["no guide"] = { polestar = false },
        }
    end

    it("has its look and its place all the same, and stands by the quest list", function()
        for name, opts in pairs(cases()) do
            local game = start(opts)
            assert.is_true(game.compass.look, name)
            assert.are.same({ true }, game.compass.placed)
            assert.is_true(game.shows("look_compass"))
            assert.is_true(game.shows("place_compass"))
            assert.are.same({}, game.compass.at)
            assert.is_false(game.ns.Dock.State().on)
            local tracker = game.quests.tracker
            assert.are.same({ tracker.view, "BOTTOM", 0 }, { game.ns.Dock.StandByList() })
            tracker.box:Show()
            assert.equals(tracker.box, (game.ns.Dock.StandByList()))
            game.quests.db.growUp = true
            assert.equals("TOP", (select(2, game.ns.Dock.StandByList())))
            clean(game)
        end
    end)

    it("hears when the quest list grows, moves, goes, or a fight ends", function()
        for name, opts in pairs(cases()) do
            local game = start(opts)
            local function hears(what, fn)
                local before = game.compass.follows
                fn()
                game.session:flush()
                assert.is_true(game.compass.follows > before, name .. ": " .. what)
            end
            hears("grows", function()
                game.quests.setQuests({ TWO[1] })
            end)
            hears("moves", function()
                game.dui.Movers.Apply("quests.tracker")
            end)
            hears("a setting", function()
                game.dui.fake.playerSets("Quests", "growUp", true)
            end)
            hears("the scale", function()
                game.session:fire("UI_SCALE_CHANGED")
            end)
            game.session:setCombat(true)
            hears("the end of a fight", function()
                game.session:setCombat(false)
            end)
            hears("goes", function()
                game.quests.tracker.instanceAway = true
                game.quests.tracker.Follow()
            end)
            assert.is_nil(game.ns.Dock.StandByList())
            clean(game)
        end
    end)

    it("costs nothing while its place is off", function()
        local game = start({ polestar = false, saved = { place_compass = false, look_compass = false } })
        assert.equals(0, #game.session.world.hooks)
        assert.equals(0, game.dui.fake.lookHooks(true))
        assert.equals(0, game.ownFrames)
        game.set("place_compass", true)
        assert.equals(2, game.dui.fake.lookHooks())
        game.set("place_compass", false)
        assert.equals(0, game.dui.fake.lookHooks())
        local follows = game.compass.follows
        game.quests.setQuests({})
        game.session:fire("UI_SCALE_CHANGED")
        game.session:flush()
        assert.equals(follows, game.compass.follows)
        clean(game)
    end)

    it("goes on when the tabs have an error, and when the guide becomes another one", function()
        local game = start()
        game.ns.Guides.Get("polestar").tabs.HideGuide = function()
            error("cannot hide", 0)
        end
        game.click("quests")
        assert.are.same({ "cannot hide" }, game.session:errors())
        assert.are.same({}, game.compass.at)
        assert.is_not_nil(game.ns.Dock.StandByList())
        assert.are.same({ true }, game.compass.placed)
    end)

    it("has a row in no menu, and no question is asked for it", function()
        local game = start()
        assert.is_nil(game.question())
        assert.is_false(game.asksForGuide())
        assert.equals("polestar", game.ns.Guides.Current().id)
    end)

    it("is not beside the list while that is on the window", function()
        local game = start()
        assert.is_nil(game.ns.Dock.StandByList())
        game.polestar.fake.hide(true)
        assert.equals(game.quests.tracker.view, (game.ns.Dock.StandByList()))
    end)
end)

describe("where a companion may stand", function()
    local function stand(game)
        return { game.ns.Dock.Stand() }
    end

    it("on the edge without the row, clear of what the guide has there", function()
        local game = start()
        assert.are.same({ game.frame, "BOTTOM", 0 }, stand(game))
        game.frame.psBottomReach = 12
        assert.are.same({ game.frame, "BOTTOM", 12 }, stand(game))
        game.polestar.Set("ui.growUp", true) -- the row goes under the window
        assert.are.same({ game.frame, "TOP", 0 }, stand(game))
        clean(game)
    end)

    it("clear of our panel, and nowhere when the guide keeps the other side for itself", function()
        local function compass()
            return Other.start(Harness, { polestar = false, quests = { quests = TWO } })
        end
        local game = compass()
        assert.are.same({}, stand(game)) -- its steps stand over the window, our row under it
        game = compass()
        local frame, env = game.compass.frame, game.session.env
        game.guide.tabs.Edges = function()
            return { over = frame, under = frame }
        end
        game.guide.Changed()
        game.session:flush()
        assert.are.same({ frame, "BOTTOM", 0 }, stand(game))
        game.click("quests")
        assert.are.same({ frame, "BOTTOM", 8 + 100 + 8 - (125 - 35) }, stand(game))
        game.click("guide")
        local foot = env.CreateFrame("Frame", nil, env.UIParent)
        foot:SetSize(240, 30)
        foot:SetPoint("TOPLEFT", env.UIParent, "BOTTOMLEFT", 100, 600 - 125)
        game.guide.tabs.Edges = function()
            return { over = frame, under = foot, underGap = 4 }
        end
        assert.are.same({ frame, "BOTTOM", 34 }, stand(game))
        clean(game)
    end)

    it("nowhere while there is no window with the tabs", function()
        assert.are.same({}, stand(start({ polestar = false })))
        assert.are.same({}, stand(start({ saved = { dock = false } })))
        local game = start()
        game.polestar.fake.hide(true)
        assert.are.same({}, stand(game))
    end)

    it("an error in the guide's adapter is that guide's, not the companion's", function()
        local game = start()
        game.ns.Guides.Get("polestar").tabs.Edges = function()
            error("no edges", 0)
        end
        assert.are.same({}, stand(game))
        assert.is_true(game.ns.broken["tabs:polestar"] ~= nil)
        assert.is_nil(game.ns.broken["place:compass"])
        assert.are.same({ "no edges" }, game.session:errors())
    end)
end)
