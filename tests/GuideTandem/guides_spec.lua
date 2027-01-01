-- More than one guide AddOn: the core (Core/Guides.lua, Dock.lua, Page.lua) with a made-up second guide.
local Boot = dofile("tests/GuideTandem/boot.lua")
local Other = dofile("tests/GuideTandem/other_guide.lua")

local TWO = { { id = 7, state = "active" }, { id = 9, state = "active" } }

-- With Compass only, unless opts.polestar is given.
local function start(opts)
    opts = opts or {}
    opts.polestar = opts.polestar or false
    if opts.quests == nil then
        opts.quests = { quests = TWO }
    end
    return Other.start(Harness, opts)
end

-- Polestar too. It is the one picked unless opts.char says otherwise.
local function both(opts)
    opts = opts or {}
    opts.char = opts.char or { guide = "polestar" }
    opts.polestar = {}
    return start(opts)
end

local function state(game)
    return game.ns.Dock.State()
end

local function clean(game)
    assert.are.same({}, game.session:errors())
    assert.is_nil(game.quests.complaint())
end

local function listAt(game)
    local _, _, _, x, y = game.quests.tracker.holder:GetPoint(1)
    return x, y
end

local function untouched()
    return Boot.listState(start({ saved = { dock = false } }))
end

describe("without any guide AddOn", function()
    it("there is one line on the page, and no hook, no frame and no hold on the quest list", function()
        local game = Boot.start(Harness, { polestar = false })
        assert.is_not_nil(game.page("No guide AddOn is running"))
        assert.is_not_nil(game.page("Polestar"))
        assert.equals(0, #game.session.world.hooks)
        assert.equals(0, game.dui.fake.lookHooks(true))
        assert.equals(0, #game.dui.fake.byMethod("Override"))
        assert.equals(0, game.ownFrames)
        assert.is_nil(game.ns.Tabs.Row())
        assert.is_false(game.shows("look_polestar"))
        assert.is_false(game.shows("dock"))
        assert.is_false(game.asksForGuide())
        assert.is_nil(game.question())
        assert.equals(0, #game.session:errors())
    end)
end)

describe("a guide of another kind", function()
    it("has the tabs: its parts go, the list hangs under its header, its size and place stay", function()
        local game = start()
        assert.equals("guide", state(game).shown)
        assert.is_true(game.compass.body:IsShown())
        assert.is_true(game.compass.steps:IsShown())
        game.click("quests")
        assert.equals("quests", state(game).shown)
        assert.is_false(game.compass.body:IsShown())
        assert.is_false(game.compass.steps:IsShown())
        local x, y = listAt(game)
        assert.equals(100 + 240 - 14, x)
        assert.equals(600 - 35 - 8, y)
        assert.equals(240 - 24, game.quests.db.width)
        assert.equals("LOW", game.quests.tracker.holder:GetFrameStrata())
        assert.equals(125, game.compass.frame:GetHeight())
        game.click("guide")
        assert.is_true(game.compass.body:IsShown())
        assert.is_true(game.compass.steps:IsShown())
        assert.are.same({ "hide", "show" }, game.compass.log)
        clean(game)
    end)

    local function panelOf(game)
        for _, skin in ipairs(game.dui.fake.skins) do
            if skin.frame:GetParent() == game.compass.frame and skin.frame ~= game.ns.Tabs.Row() then
                return skin.frame
            end
        end
    end

    it("has a panel under a list that is longer than its window, and the row under that", function()
        local game = start()
        local row = game.ns.Tabs.Row()
        assert.is_nil(panelOf(game))
        local point, to = row:GetPoint(1)
        assert.equals("TOPLEFT", point)
        assert.equals(game.compass.frame, to)
        game.click("quests")
        local panel = panelOf(game)
        assert.is_true(panel:IsShown())
        assert.equals(8 + 100 + 8, panel:GetHeight())
        assert.equals("LOW", panel:GetFrameStrata())
        assert.is_true(panel:GetFrameLevel() < game.quests.tracker.holder:GetFrameLevel())
        assert.equals(panel, (select(2, row:GetPoint(1))))
        game.quests.setQuests({}) -- a short list: the panel covers the emptied window, the row is at its edge
        game.session:flush()
        assert.equals(125 - 35, panel:GetHeight())
        assert.equals(game.compass.frame, (select(2, row:GetPoint(1))))
        game.click("guide")
        assert.is_false(panel:IsShown())
        clean(game)
    end)

    it("has no list that hangs out of the screen", function()
        local long = {}
        for i = 1, 40 do
            long[i] = { id = i, state = "active" }
        end
        local game = start({ quests = { quests = long } })
        game.click("quests")
        assert.equals(500 - 16, game.quests.db.maxHeight)
        local low = start({
            quests = { quests = long },
            before = function(starting)
                starting.compass.frame._points =
                    { { "TOPLEFT", starting.session.env.UIParent, "BOTTOMLEFT", 100, 300 } }
            end,
        })
        low.click("quests")
        assert.equals(300 - 35 - 29 - 16, low.quests.db.maxHeight)
    end)

    it("what it shows again by itself goes again, without a loop", function()
        local game = start()
        game.click("quests")
        game.compass.redraw()
        assert.is_false(game.compass.body:IsShown())
        game.click("guide")
        game.compass.redraw()
        assert.is_true(game.compass.body:IsShown())
        clean(game)
    end)

    it("folded, it gives the list back, and takes it again", function()
        local own = untouched()
        local game = start()
        game.click("quests")
        game.compass.folded = true
        game.guide.Changed()
        game.session:flush()
        assert.are.same(own, Boot.listState(game))
        assert.is_true(game.compass.body:IsShown())
        assert.is_nil(game.guide.Tab())
        game.compass.folded = false
        game.guide.Changed()
        game.session:flush()
        assert.equals("quests", game.guide.Tab())
        clean(game)
    end)

    it("the player picks a guide or drags the window: the tabs follow", function()
        local game = start()
        game.click("quests")
        game.guide.Drag(true)
        game.compass.frame._points = { { "TOPLEFT", game.session.env.UIParent, "BOTTOMLEFT", 300, 700 } }
        game.session:script(game.ns.Tabs.Row(), "OnUpdate", 0.02)
        assert.equals(300 + 240 - 14, (listAt(game)))
        game.guide.Drag(false)
        game.session:script(game.ns.Tabs.Row(), "OnUpdate", 0.02)
        assert.is_nil(game.ns.Tabs.Row():GetScript("OnUpdate"))
        game.guide.Open()
        assert.equals("guide", state(game).shown)
        clean(game)
    end)
end)

describe("a window that comes late", function()
    it("is there when the guide says so", function()
        local game = start({ compass = { late = true } })
        assert.is_false(state(game).placed)
        assert.is_nil(game.page("Compass has"))
        game.compass.open()
        game.guide.Changed()
        game.session:flush()
        assert.equals("guide", state(game).shown)
        clean(game)
    end)

    it("is looked for once a second, for as long as the adapter asks", function()
        local game = start({ compass = { late = true, wait = 3 } })
        game.second()
        game.compass.open()
        assert.is_false(state(game).placed)
        game.second()
        assert.equals("guide", state(game).shown)
        clean(game)

        game = start({ compass = { late = true, wait = 3 } })
        for _ = 1, 3 do
            assert.is_nil(game.page("has not come up yet"))
            game.second()
        end
        assert.is_not_nil(game.page("Compass's window has not come up yet"))
        for _, ticker in ipairs(game.session.world.tickers) do
            assert.is_true(ticker.cancelled)
        end
        game.compass.open()
        game.guide.Changed()
        game.session:flush()
        assert.equals("guide", state(game).shown)
        assert.is_nil(game.page("has not come up yet"))
        clean(game)
    end)

    it("may be another one in a fight: the list waits on the old one, without asking again and again", function()
        local game = start()
        game.click("quests")
        local old = game.compass.frame
        Boot.protect(game.session, game.quests.tracker.holder)
        game.session:setCombat(true)
        game.compass.open()
        local asked, find = 0, game.guide.tabs.Find
        game.guide.tabs.Find = function()
            asked = asked + 1
            return find()
        end
        game.guide.Changed()
        game.session:flush()
        assert.equals(1, asked)
        assert.equals(old, game.ns.Tabs.Row():GetParent())
        game.session:setCombat(false)
        game.session:flush()
        assert.equals(game.compass.frame, game.ns.Tabs.Row():GetParent())
        assert.equals("quests", state(game).shown)
        clean(game)
    end)

    it("is not looked for any more when the switch goes off", function()
        local game = start({ compass = { late = true, wait = 60 } })
        game.set("dock", false)
        game.compass.open()
        game.second()
        assert.is_false(state(game).placed)
        assert.is_true(game.session.world.tickers[1].cancelled)
    end)

    it("may be another one later: the list moves over, and each window is hooked once", function()
        local game = start()
        game.click("quests")
        local body = game.compass.body
        game.compass.open()
        game.guide.Changed()
        game.session:flush()
        assert.equals("quests", state(game).shown)
        assert.is_false(game.compass.body:IsShown())
        assert.equals(game.compass.frame, game.ns.Tabs.Row():GetParent())
        assert.equals(2, game.compass.hooks)
        assert.is_not_nil(body)
        clean(game)
    end)

    it("so may the AddOn itself: it gets its look and the tabs then", function()
        local game = start({ compass = { away = true } })
        assert.is_not_nil(game.page("No guide AddOn is running"))
        assert.is_false(game.compass.look)
        game.loads(Other.FOLDER)
        assert.is_true(game.compass.look)
        assert.equals("guide", state(game).shown)
        assert.is_true(game.shows("look_compass"))
        assert.is_nil(game.page("No guide AddOn is running"))
        clean(game)
    end)
end)

-- Nothing of ours is on Polestar.
local function polestarAlone(game)
    assert.are_not.equal(Boot.ID, game.polestar.Theme.SkinId())
    assert.is_true(game.polestar.UI.GuideFrame.parts.view:IsShown())
    assert.is_true(game.polestar.UI.GuideFrame.parts.foot:IsShown())
end

describe("two guides", function()
    it("only the picked one has a look and the tabs, and the page has one switch for each", function()
        local game = both()
        assert.is_true(state(game).placed)
        assert.equals(game.frame, game.ns.Tabs.Row():GetParent())
        assert.equals(Boot.ID, game.polestar.Theme.SkinId())
        assert.is_false(game.compass.look)
        assert.is_nil(game.compass.hooks)
        assert.are.same({}, game.compass.log)
        for _, key in ipairs({ "look_polestar", "dock", "bring" }) do
            assert.is_true(game.shows(key), key)
        end
        assert.is_false(game.shows("look_compass"))
        assert.is_nil(game.question())
        clean(game)

        game = both({ char = { guide = "compass" } })
        polestarAlone(game)
        assert.is_true(game.compass.look)
        assert.equals(game.compass.frame, game.ns.Tabs.Row():GetParent())
        assert.is_true(game.shows("look_compass"))
        assert.is_false(game.shows("look_polestar"))
        clean(game)
    end)

    it("the menu shows only then, with those that run", function()
        assert.is_false(start().asksForGuide())
        assert.is_true(both({ compass = { noTabs = true } }).asksForGuide())
        local game = both({ compass = { away = true } })
        assert.is_false(game.asksForGuide())
        game.loads(Other.FOLDER)
        assert.is_true(game.asksForGuide())
        local values, order = game.menu().choices()
        assert.are.same({ "polestar", "compass" }, order)
        assert.equals("Compass", values.compass)
        assert.equals("polestar", game.menu().get())
        assert.is_false(game.menu().set("restedxp")) -- it does not run
        assert.equals(game.frame, game.ns.Tabs.Row():GetParent())
        assert.is_nil(game.question())
    end)

    it("the player picks the other: the first is whole again, the list goes over, and back", function()
        local own = untouched()
        local game = both()
        local height = game.frame:GetHeight()
        game.click("quests")
        game.pick("compass")
        assert.equals("compass", game.session.env[Boot.ADDON .. "CharDB"].guide)
        polestarAlone(game)
        assert.is_true(game.compass.look)
        assert.equals(height, game.frame:GetHeight())
        assert.equals("quests", state(game).shown)
        assert.is_false(game.compass.body:IsShown())
        assert.equals(game.compass.frame, game.ns.Tabs.Row():GetParent())
        -- Polestar goes on, and nothing of ours answers.
        game.polestar.UI.GuideFrame.Layout()
        game.polestar.Engine.OpenTab("another")
        game.polestar.fake.hide(true)
        game.polestar.fake.hide(false)
        game.session:flush()
        assert.equals("quests", state(game).shown)
        polestarAlone(game)
        game.pick("polestar")
        assert.is_false(game.compass.look)
        assert.equals(Boot.ID, game.polestar.Theme.SkinId())
        assert.is_true(game.compass.body:IsShown())
        assert.is_true(game.compass.steps:IsShown())
        assert.equals("MEDIUM", game.ns.Tabs.Row():GetFrameStrata())
        assert.equals("MEDIUM", game.quests.tracker.holder:GetFrameStrata())
        assert.equals(178, game.frame:GetHeight())
        game.set("dock", false)
        assert.are.same(own, Boot.listState(game))
        clean(game)
    end)

    it("the old guide is all given back before the new one gets anything", function()
        local game = both()
        local skin
        local set = game.guide.look.Set
        game.guide.look.Set = function(want)
            skin = game.polestar.Theme.SkinId()
            assert.is_false(state(game).held)
            return set(want)
        end
        game.pick("compass")
        assert.is_not_nil(skin)
        assert.are_not.equal(Boot.ID, skin)
        clean(game)
    end)

    it("a guide without tabs leaves the quest list at home", function()
        local own = untouched()
        local game = both({ compass = { noTabs = true } })
        game.pick("compass")
        assert.is_true(game.compass.look)
        assert.are.same(own, Boot.listState(game))
        assert.is_not_nil(game.page("There are no tabs for Compass yet"))
        assert.is_false(game.shows("dock"))
        clean(game)
    end)

    it("a pick that does not run is kept, and the only other one stands in", function()
        local game = both({ char = { guide = "compass" }, compass = { away = true } })
        assert.equals(game.frame, game.ns.Tabs.Row():GetParent())
        assert.is_nil(game.question())
        assert.is_not_nil(game.page("Compass is not running, so Polestar stands in for it."))
        assert.equals("compass", game.ns.GetOwn("guide"))
        game.loads(Other.FOLDER)
        polestarAlone(game)
        assert.equals(game.compass.frame, game.ns.Tabs.Row():GetParent())
        assert.is_nil(game.page("stands in"))
        clean(game)
    end)

    it("a pick in a fight acts after it", function()
        for _, protected in ipairs({ false, true }) do
            local own = untouched()
            local game = both()
            game.click("quests")
            if protected then
                Boot.protect(game.session, game.quests.tracker.holder)
            end
            game.session:setCombat(true)
            game.pick("compass")
            assert.equals("compass", game.menu().get())
            assert.is_true(game.compass.body:IsShown())
            assert.is_false(game.compass.look)
            assert.equals(Boot.ID, game.polestar.Theme.SkinId())
            assert.is_false(game.polestar.UI.GuideFrame.parts.view:IsShown())
            assert.is_not_nil(game.page("Your guide changes when it ends"))
            game.session:setCombat(false)
            game.session:flush()
            polestarAlone(game)
            assert.is_true(game.compass.look)
            assert.is_false(game.compass.body:IsShown())
            assert.equals("quests", state(game).shown)
            assert.equals(240 - 24, game.quests.db.width)
            assert.is_nil(game.page("Your guide changes"))
            game.set("dock", false)
            assert.are.same(own, Boot.listState(game))
            clean(game)
        end
    end)
end)

describe("the question which guide to use", function()
    local function ask(opts)
        opts = opts or {}
        opts.char = opts.char or {}
        return both(opts)
    end

    it("never comes for one guide", function()
        local game = start()
        assert.is_nil(game.question())
        assert.is_true(state(game).placed)
    end)

    it("comes for two: a button for each, both left alone meanwhile, and the answer is kept", function()
        local own = untouched()
        local game = ask()
        assert.are.same({ "Polestar", "Compass" }, game.question().guides)
        assert.is_not_nil(game.view.button("Not now"))
        assert.are.same({ window = true }, game.dui.fake.skins[#game.dui.fake.skins].opts)
        polestarAlone(game)
        assert.is_false(game.compass.look)
        assert.equals(0, #game.session.world.hooks)
        assert.equals(0, game.dui.fake.lookHooks(true))
        assert.are.same(own, Boot.listState(game))
        assert.is_not_nil(game.page("Pick the one you use"))
        assert.equals("", game.menu().get())
        game.answer("Compass")
        assert.is_nil(game.question())
        assert.is_true(game.compass.look)
        assert.equals(game.compass.frame, game.ns.Tabs.Row():GetParent())
        polestarAlone(game)
        clean(game)
        local again = both({ char = game.session.env[Boot.ADDON .. "CharDB"] })
        assert.is_nil(again.question())
        assert.equals(again.compass.frame, again.ns.Tabs.Row():GetParent())
    end)

    it("Not now, Escape and the X leave all alone. The next login says one line, and the page has the menu", function()
        for _, how in ipairs({ "button", "key", "x" }) do
            local game = ask()
            local frame = game.question().frame
            if how == "button" then
                game.answer("Not now")
            elseif how == "x" then
                game.view.close()
            else
                assert.is_true(game.session:key(frame, "W")) -- walking goes on
                assert.is_not_nil(game.question())
                assert.is_false(game.session:key(frame, "ESCAPE")) -- and the game menu stays shut
            end
            assert.is_nil(game.question())
            assert.is_true(game.session:key(frame, "ESCAPE"))
            polestarAlone(game)
            game.session:setCombat(true)
            game.session:setCombat(false)
            game.events.fire("LOADING_SCREEN_ENABLED")
            game.events.fire("LOADING_SCREEN_DISABLED")
            assert.is_nil(game.question())
            assert.is_nil(game.ns.GetOwn("guide"))
            local again = ask({
                char = game.session.env[Boot.ADDON .. "CharDB"],
                welcome = game.session.env[Boot.ADDON .. "WelcomeDB"],
            })
            assert.is_nil(again.question())
            assert.is_not_nil(string.find(again.session:chat()[1], "You have not picked a guide yet", 1, true))
            game.pick("polestar")
            assert.equals(Boot.ID, game.polestar.Theme.SkinId())
            assert.is_true(state(game).placed)
            clean(game)
        end
    end)

    it("waits for the end of the loading screen", function()
        local game = ask({ loading = true })
        assert.is_nil(game.question())
        game.events.fire("LOADING_SCREEN_DISABLED")
        assert.is_nil(game.question())
        game.session:flush()
        assert.is_not_nil(game.question())
        game.events.fire("LOADING_SCREEN_ENABLED")
        assert.is_nil(game.question())
        game.events.fire("LOADING_SCREEN_DISABLED")
        assert.is_not_nil(game.question())
    end)

    it("goes when a fight starts and comes back after it, and never touches the keys in one", function()
        local game = ask()
        local frame = game.question().frame
        game.session:setCombat(true)
        assert.is_nil(game.question())
        assert.is_false(frame._keyboard)
        game.session:setCombat(false)
        assert.is_not_nil(game.question())
        assert.are.same({}, game.session.world.restrictedCalls)

        game = ask({ login = false })
        game.session:setCombat(true)
        game.login()
        assert.is_nil(game.question())
        game.session:setCombat(false)
        assert.is_not_nil(game.question())
        assert.are.same({}, game.session.world.restrictedCalls)
        clean(game)
    end)

    it("comes when a second guide starts while playing. The first one keeps what it has until the answer", function()
        local game = ask({ compass = { away = true } })
        assert.is_nil(game.question())
        assert.equals(Boot.ID, game.polestar.Theme.SkinId())
        game.loads(Other.FOLDER)
        assert.is_not_nil(game.question())
        assert.equals(game.frame, game.ns.Tabs.Row():GetParent())
        assert.is_false(game.compass.look)
        game.answer("Not now")
        assert.equals(game.frame, game.ns.Tabs.Row():GetParent())
        clean(game)
    end)

    it("comes again when the picked guide is gone and more than one other runs", function()
        local game = ask({ char = { guide = "restedxp" } })
        assert.is_not_nil(game.question())
        assert.equals("restedxp", game.ns.GetOwn("guide"))
        game = ask({ char = { guide = "a guide of long ago" } })
        assert.is_not_nil(game.question())
        clean(game)
    end)

    it("comes before the question about other plugins, and not for a character that leaves the work to them", function()
        local function rival(starting)
            starting.session.world.loaded.DaylightPolestar = true
        end
        local game = ask({ before = rival })
        assert.equals("Which guide do you use?", game.question().title)
        assert.is_false(game.asksForGuide())
        game.answer("Compass")
        assert.equals("Overlaps with other AddOns", game.question().title)
        game = ask({ before = rival, char = { theirs = { DaylightPolestar = true } } })
        assert.is_nil(game.question())
        assert.equals(0, #game.session:chat())
    end)
end)

describe("the guide's own buttons beside its window", function()
    -- Compass has buttons of 38 there, but only on the Guide tab.
    local function withRoom(opts)
        opts = opts or {}
        opts.before = function(game)
            game.compass.frame:SetScale(opts.scale or 1)
            game.guide = Other.guide
            game.guide.tabs.ItemRoom = function(window, tab, side)
                assert.equals(game.compass.frame, window.frame)
                game.side = side
                return tab == "guide" and 38 or 0
            end
        end
        return start(opts)
    end

    it("DaylightUI's item buttons stand further out by that much, and the list stays", function()
        local plain, game = start(), withRoom()
        assert.equals("left", game.side)
        assert.equals(10 + 38, game.quests.items.GAP)
        plain.quests.items.Follow() -- DaylightUI looks by itself, every now and then, if the list has moved
        assert.equals(plain.quests.items.at - 38, game.quests.items.at)
        assert.equals(plain.quests.db.width, game.quests.db.width)
        assert.are.same({ listAt(plain) }, { listAt(game) })
        game.click("quests")
        assert.equals(10, game.quests.items.GAP)
        local moves = game.quests.items.moves
        game.guide.Moved()
        assert.equals(moves, game.quests.items.moves) -- nothing changed: not placed again
        game.click("guide")
        assert.equals(48, game.quests.items.GAP)
        clean(game)
        assert.equals("right", withRoom({ quests = { quests = TWO, saved = { itemSide = "right" } } }).side)
        assert.equals(10 + 76, withRoom({ scale = 2 }).quests.items.GAP) -- the distance is in the screen's units
    end)

    it("get their distance back with the list: at the switch, for a hidden window and for another guide", function()
        for _, how in ipairs({ "dock", "hide", "error" }) do
            local own = untouched()
            local game = withRoom()
            if how == "dock" then
                game.set("dock", false)
            elseif how == "hide" then
                game.compass.frame:Hide()
                game.session:flush()
            else
                game.ns.failHide = true
                game.click("quests")
                assert.equals(1, #game.session:errors())
            end
            assert.equals(10, game.quests.items.GAP, how)
            assert.are.same(own, Boot.listState(game))
        end
    end)

    it("never change in a fight, only after it", function()
        local game = withRoom()
        game.session:setCombat(true)
        game.guide.tabs.ItemRoom = function()
            return 0
        end
        game.guide.Moved()
        assert.equals(48, game.quests.items.GAP)
        game.compass.frame:Hide()
        game.session:flush()
        assert.equals(48, game.quests.items.GAP)
        game.session:setCombat(false)
        game.session:flush()
        assert.equals(10, game.quests.items.GAP)
        clean(game)
    end)

    it("stay where they are in a DaylightUI whose table we do not know", function()
        local game = start({
            before = function(game)
                game.guide = Other.guide
                game.quests.items.Follow = nil
                game.guide.tabs.ItemRoom = function()
                    return 38
                end
            end,
        })
        assert.equals(10, game.quests.items.GAP)
        assert.is_true(state(game).placed)
        clean(game)
    end)
end)

describe("a player who chose Questie's quest tracker", function()
    it("reads on the page where to change that, and nothing in chat", function()
        local function questie(settings, loaded)
            return start({
                quests = { quests = TWO, saved = settings },
                before = function(game)
                    game.session.world.loaded.Questie = loaded
                end,
            })
        end
        local game = questie({ tracker = false }, true)
        assert.is_not_nil(game.page("DaylightUI is set to show Questie's quest tracker"))
        assert.equals(0, #game.session:chat())
        assert.is_false(state(game).held)
        clean(game)
        assert.is_nil(questie({ tracker = true }, true).page("Questie"))
        assert.is_nil(questie({ tracker = false }, nil).page("Questie"))
    end)

    it("reads in chat what else stands in the way", function()
        local game = start({ quests = { off = true, saved = { tracker = false } } })
        assert.equals(1, #game.session:chat())
        assert.is_not_nil(game.page("Turn on DaylightUI's quest tracker"))
    end)
end)

describe("what a guide can leave out", function()
    it("the tabs: only its look, and the page says so", function()
        local game = start({ compass = { noTabs = true } })
        assert.is_true(game.compass.look)
        assert.is_not_nil(game.page("There are no tabs for Compass yet"))
        assert.is_false(game.shows("dock"))
        assert.equals(0, #game.session.world.hooks)
        assert.is_nil(game.ns.Tabs.Row())
        clean(game)
    end)

    it("a look of ours: no switch, only words", function()
        local game = start({ compass = { look = "DaylightUI has a look for it." } })
        assert.is_nil(game.row("look_compass"))
        assert.is_not_nil(game.page("DaylightUI has a look for it."))
        assert.is_false(game.compass.look)
        assert.is_true(state(game).placed)
        clean(game)
    end)

    it("a look that is on from the start: this one waits for the player", function()
        local game = start({ compass = { lookDefault = false } })
        assert.is_false(game.compass.look)
        game.set("look_compass", true)
        assert.is_true(game.compass.look)
    end)
end)

describe("a guide that nobody has tried", function()
    it("says so on its card while it runs; a tested one does not", function()
        assert.is_not_nil(start().page("Not tested yet"))
        assert.is_nil(start({ compass = { away = true } }).page("Not tested yet"))
        assert.is_nil(start({ compass = { tested = true } }).page("Not tested yet"))
    end)
end)

describe("a fault in one guide", function()
    it("in its tabs: stops those, and the other can still be picked", function()
        local own = untouched()
        local game = both({ char = { guide = "compass" } })
        game.ns.failHide = true
        game.click("quests")
        assert.are.same({ "cannot hide" }, game.session:errors())
        assert.are.same(own, Boot.listState(game))
        assert.is_false(game.ns.Tabs.Row():IsVisible())
        assert.is_not_nil(game.page("An error in " .. Boot.TITLE))
        assert.is_true(game.compass.look)
        game.pick("polestar")
        assert.is_nil(game.page("An error in"))
        assert.equals("quests", state(game).shown)
        game.polestar.UI.GuideFrame.Layout()
        game.click("guide")
        assert.is_true(state(game).placed)
        game.pick("compass")
        assert.is_false(state(game).on)
        assert.is_not_nil(game.page("An error in"))
        assert.equals(1, #game.session:errors())
    end)

    it("at the start of its tabs: nothing of them stays on", function()
        local listeners = -1 -- one is the page's
        local game = both({
            char = { guide = "compass" },
            before = function(game)
                game.ns.failStart = true
                local on = game.ns.me.On
                game.ns.me.On = function(name, ...)
                    listeners = listeners + (name == "SettingChanged" and 1 or 0)
                    return on(name, ...)
                end
            end,
        })
        assert.are.same({ "cannot start" }, game.session:errors())
        assert.is_false(state(game).on)
        assert.equals(0, listeners)
        assert.is_not_nil(game.page("An error in"))
        game.pick("polestar")
        assert.equals("guide", state(game).shown)
        assert.equals(1, listeners)
    end)

    it("in its look: stops that look, and nothing else", function()
        local game = both({
            char = { guide = "compass" },
            before = function(game)
                game.ns.failLook = true
            end,
        })
        assert.are.same({ "no look" }, game.session:errors())
        assert.is_false(game.compass.look)
        assert.is_not_nil(game.page("the look of Compass"))
        assert.is_true(state(game).placed)
        game.set("look_compass", false)
        assert.is_nil(game.page("the look of Compass"))
    end)

    it("a missing part: that guide is left alone, and the page says so", function()
        local game = start({
            before = function(game)
                game.compass.steps = nil
            end,
        })
        assert.is_not_nil(game.page("other parts than we know"))
        assert.is_false(state(game).held)
        assert.equals(0, #game.session.world.hooks)
        clean(game)
    end)
end)

local NAMES = {
    "polestar",
    "rxp",
    "restedxp",
    "guidelime",
    "zygor",
    "zgv",
    "azeroth",
    "apr",
    "shortest",
    "spf",
}

describe("the core", function()
    -- Core/Rivals.lua is the one file that may: it names other AddOns that dress the guides' windows.
    it("names no guide AddOn", function()
        for _, file in ipairs({ "Core/Plugin", "Core/Guides", "Paint", "List", "Tabs", "Dock", "Page" }) do
            for line in io.lines("addons/" .. Boot.ADDON .. "/" .. file .. ".lua") do
                for _, name in ipairs(NAMES) do
                    assert.is_nil(string.find(string.lower(line), name, 1, true), file .. ": " .. line)
                end
            end
        end
    end)
end)
