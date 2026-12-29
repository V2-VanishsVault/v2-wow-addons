-- RestedXP's adapter (Guides/RestedXP.lua) on the fake of tests/stubs/restedxp.lua: its two windows, V1 and V2.
local Boot = dofile("tests/GuideTandem/boot.lua")
local RestedXP = dofile("tests/stubs/restedxp.lua")

local QUESTS = { { id = 7, state = "active" }, { id = 9, state = "active" } }

-- opts.rxp = the fake's options; the rest is Boot.start's.
local function start(opts)
    opts = opts or {}
    opts.polestar = opts.polestar or false
    opts.quests = opts.quests or { quests = QUESTS }
    local prepare = opts.install
    opts.install = function(game)
        game.rxp = RestedXP.install(game.session, opts.rxp)
        game.fake = game.rxp.fake
        if prepare then
            prepare(game)
        end
    end
    return Boot.start(Harness, opts)
end

local function state(game)
    return game.ns.Dock.State()
end

local function clean(game)
    assert.are.same({}, game.session:errors())
    assert.is_nil(game.quests.complaint())
    assert.equals(0, game.fake.hides) -- RXPFrame was never hidden
end

local function listAt(game)
    local _, _, _, x, y = game.quests.tracker.holder:GetPoint(1)
    return x, y
end

-- Where the row stands: "under" or "over", the frame it hangs on, and how far from it.
local function rowAt(game)
    local point, to, _, _, y = game.ns.Tabs.Row():GetPoint(1)
    return point == "TOPLEFT" and "under" or "over", to, y
end

local function same(expected, ...)
    assert.are.same(expected, { ... })
end

local function untouched()
    return Boot.listState(start({ saved = { dock = false } }))
end

local function setting(fields)
    return { profile = fields }
end

for _, second in ipairs({ false, true }) do
    local NAME = second and "RestedXP's V2 window" or "RestedXP's V1 window"
    local HEADER, TOP, WIDTH = second and 36 or 12, second and 8 or 23, second and 265 or 235
    local HEIGHT = second and 270 or 125

    local function open(opts)
        opts = opts or {}
        opts.rxp = opts.rxp or {}
        opts.rxp.v2 = second
        return start(opts)
    end

    describe(NAME, function()
        it("gets the tabs on the free side, under the window", function()
            local game = open()
            assert.equals("guide", state(game).shown)
            assert.equals(game.fake.frame, game.ns.Tabs.Row():GetParent())
            same({ "under", game.fake.frame, -3 }, rowAt(game))
            assert.equals("LOW", game.ns.Tabs.Row():GetFrameStrata())
            assert.is_nil(game.page("not supported"))
            clean(game)
        end)

        it("the Quests tab hides the step list and the current steps, and only those", function()
            local game = open()
            game.click("quests")
            assert.is_false(game.fake.body:IsShown())
            assert.is_false(game.fake.steps:IsShown())
            assert.is_true(game.fake.header:IsVisible())
            assert.is_true(game.rxp.RXPFrame:IsVisible())
            assert.is_false(game.rxp.isHidden)
            local x, y = listAt(game)
            assert.equals(WIDTH - 14, x)
            assert.equals(game.fake.frame:GetTop() - HEADER - 8, y)
            assert.equals(WIDTH - 24, game.quests.db.width)
            game.click("guide")
            assert.is_true(game.fake.body:IsShown())
            assert.is_true(game.fake.steps:IsShown())
            clean(game)
        end)

        it("leaves nothing in what RestedXP saves", function()
            local own = open({ saved = { dock = false } }).fake.logout()
            local game = open()
            game.click("quests")
            game.fake.refresh()
            assert.are.same(own.profile, game.fake.logout().profile)
            for key, saved in pairs(own.windows) do
                for i = 1, 6 do
                    local now = game.fake.saved[key][i]
                    if type(now) == "table" then
                        assert.equals(game.session.env.UIParent, now)
                    else
                        assert.equals(saved[i], now)
                    end
                end
            end
            game.set("dock", false)
            assert.is_true(game.fake.body:IsShown())
            assert.is_true(game.fake.steps:IsShown())
            assert.are.same(own.profile, game.fake.logout().profile)
            assert.are.same(untouched(), Boot.listState(game))
            clean(game)
        end)

        it("what it shows again at a new step goes again", function()
            local game = open()
            game.click("quests")
            for _ = 1, 3 do
                game.fake.refresh()
                assert.is_false(game.fake.body:IsShown())
                assert.is_false(game.fake.steps:IsShown())
            end
            game.click("guide")
            game.fake.refresh()
            assert.is_true(game.fake.body:IsShown())
            assert.is_true(game.fake.steps:IsShown())
            clean(game)
        end)

        it("the step list turned off while Quests is up stays off after it", function()
            local game = open()
            game.click("quests")
            game.rxp.settings:SetStepListShown(false)
            assert.equals("quests", state(game).shown)
            game.click("guide")
            assert.is_false(game.fake.body:IsShown())
            assert.is_true(game.fake.steps:IsShown())
            clean(game)
        end)

        it("without its step list it still has room for the quests, and turned on it comes back", function()
            local game = open({ rxp = setting({ frameHeight = 10 }) })
            game.fake.refresh()
            assert.is_false(game.fake.body:IsShown())
            game.click("quests")
            assert.is_true(game.quests.tracker.view:IsVisible())
            assert.is_true(game.quests.db.maxHeight > 300)
            game.rxp.settings:SetStepListShown(true)
            assert.is_false(game.fake.body:IsShown())
            game.click("guide")
            assert.is_true(game.fake.body:IsShown())
            clean(game)
        end)

        it("with the current steps below, the tabs go over it", function()
            local game = open({ rxp = setting({ anchorOrientation = "bottom" }) })
            game.fake.refresh()
            same({ "over", game.fake.frame, 3 + TOP }, rowAt(game))
            clean(game)
        end)

        it("at the foot of the screen the tabs go over the current steps, however high those are", function()
            local game = open()
            game.fake.move(0, HEIGHT + 5)
            game.session:flush()
            local side, _, gap = rowAt(game)
            assert.equals("over", side)
            local boxes = game.fake.steps:GetTop() - game.fake.frame:GetTop() + (second and 0 or 5)
            assert.equals(3 + boxes, gap)
            game.fake.setSteps(90)
            assert.equals(3 + boxes + (second and 30 or 40), (select(3, rowAt(game))))
            game.click("quests")
            assert.equals(3 + TOP, (select(3, rowAt(game)))) -- they are away: at the header
            clean(game)
        end)

        it("moved, scaled or dragged, it takes the list along", function()
            local game = open()
            game.click("quests")
            game.fake.move(300, 800)
            game.session:flush()
            same({ 300 + WIDTH - 14, 800 - HEADER - 8 }, listAt(game))
            game.fake.press("header")
            assert.is_not_nil(game.ns.Tabs.Row():GetScript("OnUpdate"))
            assert.equals("quests", state(game).shown)
            game.fake.release()
            game.session:script(game.ns.Tabs.Row(), "OnUpdate", 0.02)
            assert.is_nil(game.ns.Tabs.Row():GetScript("OnUpdate"))
            game.fake.asRXP(function()
                game.fake.frame:SetScale(2)
            end)
            game.session:flush()
            assert.equals((300 + WIDTH - 14) * 2, (listAt(game)))
            clean(game)
        end)

        it("a press on the resize corner opens the guide, so that RestedXP keeps the new height", function()
            local game = open()
            game.click("quests")
            game.fake.press("corner")
            assert.equals("guide", state(game).shown)
            assert.is_true(game.fake.body:IsShown())
            game.fake.release(300)
            local saved = game.fake.logout().profile
            assert.equals(300, second and saved.v2GuideWindowExpandedHeight or saved.frameHeight)
            clean(game)
        end)

        it("a locked window keeps the tab", function()
            local game = open({ rxp = setting({ lockFrames = true }) })
            game.click("quests")
            game.fake.press("corner")
            assert.equals("quests", state(game).shown)
            clean(game)
        end)

        it("hidden by the player, the list goes home, and comes back with it", function()
            local own = untouched()
            local game = open()
            game.click("quests")
            game.rxp.settings.ToggleActive()
            game.session:flush()
            assert.are.same(own, Boot.listState(game))
            assert.equals(not second, game.fake.steps:IsShown())
            game.rxp.settings.ToggleActive()
            game.session:flush()
            assert.equals("quests", state(game).shown)
            assert.is_false(game.fake.steps:IsShown())
            game.rxp.settings:SetHidden(true)
            game.session:flush()
            assert.are.same(own, Boot.listState(game))
            assert.is_true(game.fake.steps:IsShown()) -- its own flag, or it would stay away for good
            game.rxp.settings:SetHidden(false)
            game.session:flush()
            game.click("guide")
            assert.is_true(game.fake.steps:IsVisible())
            assert.is_true(game.fake.body:IsVisible())
            assert.are.same({}, game.session:errors())
        end)

        it("a new height the player gives it in a fight opens Guide after it", function()
            local game = open()
            game.click("quests")
            game.session:setCombat(true)
            game.fake.press("corner")
            game.fake.release()
            game.session:flush()
            assert.equals("quests", state(game).shown)
            assert.is_false(game.fake.body:IsShown())
            game.session:setCombat(false)
            game.session:flush()
            assert.equals("guide", state(game).shown)
            assert.is_true(game.fake.body:IsShown())
            clean(game)
        end)

        it("a step that waits for a hidden script opens the guide", function()
            local game = open()
            game.click("quests")
            game.session:fire("CONFIRM_BINDER")
            game.session:flush()
            assert.equals("quests", state(game).shown) -- a home the guide did not ask for
            local step = game.session.env.CreateFrame("Frame", nil, game.fake.steps)
            game.rxp.RXPFrame.activeSteps[1].elements[1].frame = step
            game.session:fire("CONFIRM_BINDER")
            step:SetScript("OnUpdate", function() end) -- RestedXP hears it after us
            game.session:flush()
            assert.equals("guide", state(game).shown)
            assert.is_true(step:IsVisible())
            assert.equals("quests", game.session.env[Boot.ADDON .. "CharDB"].tab) -- the player's own last tab
            clean(game)
        end)

        it("in a frame of another AddOn it is left alone", function()
            local game = open({
                install = function(game)
                    game.fake.asRXP(function()
                        game.fake.frame:SetParent(game.session.env.CreateFrame("Frame"))
                    end)
                end,
            })
            assert.is_not_nil(game.page("Another AddOn has moved RestedXP's window"))
            assert.is_false(state(game).placed)
            clean(game)
        end)

        it("the other window chosen while playing: the tabs wait for a reload", function()
            local own = untouched()
            local game = open()
            game.click("quests")
            local body, steps = game.fake.body, game.fake.steps
            game.rxp.settings.profile.enableV2Interface = not second
            game.session:fire("PLAYER_ENTERING_WORLD", false, false)
            game.session:flush()
            assert.is_not_nil(game.page("Type /reload"))
            assert.is_true(body:IsShown())
            assert.is_true(steps:IsShown())
            assert.are.same(own, Boot.listState(game))
            game.rxp.settings.profile.enableV2Interface = second
            game.session:fire("PLAYER_ENTERING_WORLD", false, false)
            game.session:flush()
            assert.equals("quests", state(game).shown)
            clean(game)
        end)

        it("a missing name: RestedXP is left alone, and the page says so", function()
            local function without(change)
                local game = open({ install = change })
                assert.is_not_nil(game.page("This version of RestedXP is not supported"))
                assert.is_false(state(game).held)
                assert.equals(0, #game.session.world.hooks)
                assert.is_nil(game.ns.Tabs.Row())
                clean(game)
            end
            without(function(game)
                game.session.env.RXP = nil
            end)
            without(function(game)
                game.rxp.v2.IsEnabled = nil
            end)
            without(function(game)
                game.rxp.settings = nil
            end)
            without(function(game)
                game.rxp.SortTimers = nil
            end)
            without(function(game)
                if second then
                    game.rxp.v2.state.guideWindow.upperFrame = nil
                else
                    game.rxp.RXPFrame.CurrentStepFrame = false
                end
            end)
            without(function(game)
                if second then
                    game.rxp.v2.state.player = nil
                else
                    game.rxp.RXPFrame.BottomFrame = false
                end
            end)
        end)

        it("with the tabs off there is no hook and no frame", function()
            local game = open({ saved = { dock = false } })
            assert.equals(0, #game.session.world.hooks)
            assert.is_nil(game.ns.Tabs.Row())
            clean(game)
        end)
    end)

    describe("the timers of " .. NAME, function()
        it("one on its foot: the list ends above it", function()
            local game = open()
            game.click("quests")
            local full = game.quests.db.maxHeight
            game.fake.timer("flight")
            game.session:flush()
            local foot = second and 16 or 20
            assert.equals(HEIGHT - HEADER - foot - 16, game.quests.db.maxHeight)
            assert.equals(game.fake.frame:GetTop() - HEADER - 8, (select(2, listAt(game))))
            game.fake.stopTimer("flight")
            game.session:flush()
            assert.equals(full, game.quests.db.maxHeight)
            clean(game)
        end)

        it("one in a window without a step list: the list starts under it", function()
            local game = open({ rxp = setting({ frameHeight = 10 }) })
            game.fake.refresh()
            game.click("quests")
            local bar = game.fake.timer("flight")
            game.session:flush()
            assert.equals(bar:GetBottom() - 8, (select(2, listAt(game))))
            clean(game)
        end)

        it("two: the second hangs under the window, and the tabs under that", function()
            local game = open()
            game.fake.timer("a")
            local last = game.fake.timer("b")
            assert.equals(-3 - (game.fake.frame:GetBottom() - last:GetBottom()), (select(3, rowAt(game))))
            clean(game)
        end)

        it("have a scale of their own", function()
            local game = open({ rxp = setting({ windowScale = 0.5 }) })
            game.fake.move(0, 500)
            game.session:flush()
            game.fake.timer("a")
            local last = game.fake.timer("b")
            assert.equals(-3 - (game.fake.frame:GetBottom() - last:GetBottom() / 0.5), (select(3, rowAt(game))))
            clean(game)
        end)
    end)
end

describe("RestedXP's V1 window alone", function()
    it("two timers stand on the header while the current steps are below: the tabs go over them", function()
        local game = start({ rxp = setting({ anchorOrientation = "bottom" }) })
        game.fake.refresh()
        game.fake.timer("a")
        game.fake.timer("b")
        same({ "over", game.fake.frame, 3 + 23 + 32 }, rowAt(game))
        game.click("quests")
        assert.equals(game.fake.frame:GetTop() - 12 - 8, (select(2, listAt(game)))) -- they are not in the list's way
        clean(game)
    end)

    it("the current steps change sides by themselves: the tabs go to the other", function()
        local game = start()
        assert.equals("under", (rowAt(game)))
        game.fake.move(0, 1070)
        game.fake.refresh()
        assert.equals("BOTTOM", game.fake.steps.anchor)
        game.session:flush()
        local side, _, gap = rowAt(game)
        assert.equals("under", side) -- no room over it: under the steps
        assert.equals(-3 - 50, gap)
        game.fake.move(0, 1000)
        game.session:flush()
        assert.equals("over", (rowAt(game)))
        clean(game)
    end)

    it("a guide that hides its step list while Quests is up: it stays hidden", function()
        local game = start()
        game.click("quests")
        game.rxp.currentGuide.hidewindow = true
        game.fake.refresh()
        game.click("guide")
        assert.is_false(game.fake.body:IsShown())
        clean(game)
    end)
end)

describe("RestedXP's V2 window alone", function()
    it("its step list drawn while Quests is up has its bar, its wheel and the current step again", function()
        local game = start({ rxp = { v2 = true } })
        local list = game.fake.list
        assert.is_true(list.bar:IsShown())
        game.click("quests")
        game.fake.refresh()
        list:UpdateScrollbar() -- its size changed: RestedXP does this alone then
        assert.is_false(list.bar:IsShown())
        assert.equals(0, list.scroll)
        game.click("guide")
        assert.is_true(list.bar:IsShown())
        assert.equals(90, list.scroll)
        game.fake.wheel(20)
        assert.equals(110, list.scroll)
        clean(game)
    end)

    it("a step list turned off meanwhile is not woken", function()
        local game = start({ rxp = { v2 = true } })
        game.click("quests")
        game.rxp.settings:SetStepListShown(false)
        game.click("guide")
        assert.is_false(game.fake.list.bar:IsShown())
        assert.equals(0, game.fake.list.scroll)
        clean(game)
    end)

    it("a list without those two names still comes back", function()
        local game = start({ rxp = { v2 = true } })
        game.click("quests")
        game.fake.list.UpdateScrollbar, game.fake.list.ScrollToActive = nil, nil
        game.click("guide")
        assert.is_true(game.fake.body:IsShown())
        clean(game)
    end)

    it("the tabs over it stay clear of its close button, while it has one", function()
        local game = start({ rxp = { v2 = true, profile = { anchorOrientation = "bottom" } } })
        same({ "over", game.fake.frame, 3 + 8 }, rowAt(game))
        game.fake.close:Hide() -- its older theme has none
        game.fake.refresh()
        game.session:flush()
        same({ "over", game.fake.frame, 3 }, rowAt(game))
        game.rxp.v2.state.guideWindow.closebutton = nil
        game.session:fire("PLAYER_ENTERING_WORLD", false, false)
        game.session:flush()
        same({ "over", game.fake.frame, 3 }, rowAt(game))
        clean(game)
    end)

    it("the player puts the current steps below it: the tabs go over it at once", function()
        local game = start({ rxp = { v2 = true } })
        assert.equals("under", (rowAt(game)))
        game.rxp.settings.profile.anchorOrientation = "bottom"
        game.rxp.v2:SetActiveStepsFrameAnchor()
        assert.equals("over", (rowAt(game)))
        clean(game)
    end)

    it("made late, it gets the tabs then", function()
        local game = start({ rxp = { v2 = true, late = true } })
        assert.is_false(state(game).placed)
        game.fake.openV2()
        game.second()
        assert.equals("guide", state(game).shown)
        clean(game)
    end)

    it("an older name of its question works too", function()
        local game = start({
            rxp = { v2 = true },
            install = function(game)
                game.rxp.v2.IsGuideWindowEnabled, game.rxp.v2.IsEnabled = game.rxp.v2.IsEnabled, nil
                local ask = game.rxp.v2.IsGuideWindowEnabled
                game.rxp.v2.SetActiveStepsFrameAnchor = function() end
                assert.is_true(ask())
            end,
        })
        assert.equals(game.fake.frame, game.ns.Tabs.Row():GetParent())
        clean(game)
    end)
end)

describe("RestedXP on the page", function()
    it("says that it is not tested, and where DaylightUI's switch for its look is", function()
        local game = start()
        assert.is_not_nil(game.page("Not tested yet"))
        assert.is_nil(game.row("look_restedxp"))
        assert.is_not_nil(game.page("Turn on DaylightUI's Game window skins"))
        game.dui.fake.addScope("Skins", { addonSkins = { rxp = true } })
        assert.is_not_nil(game.page("DaylightUI itself gives most of RestedXP its look"))
        game.dui.fake.modules.Skins.db.addonSkins.rxp = false
        assert.is_not_nil(game.page("and it is off"))
        clean(game)
    end)

    it("not there: no hook, no frame, one line", function()
        local game = Boot.start(Harness, { polestar = false })
        assert.equals(0, #game.session.world.hooks)
        assert.equals(0, game.ownFrames)
        assert.is_nil(game.page("Not tested yet"))
        assert.is_not_nil(game.page("RestedXP"))
    end)

    it("settings that are read late: it waits, then gets the tabs", function()
        local game = start({ rxp = { noProfile = true } })
        assert.is_false(state(game).placed)
        assert.is_nil(game.page("not supported"))
        game.fake.readSettings()
        game.second()
        assert.equals("guide", state(game).shown)
        clean(game)
    end)
end)

describe("RestedXP beside Polestar", function()
    it("gets the tabs when the player picks it, and is whole again after", function()
        local game = start({ polestar = {}, char = { guide = "polestar" } })
        assert.equals(game.frame, game.ns.Tabs.Row():GetParent())
        game.click("quests")
        game.pick("restedxp")
        assert.equals(game.fake.frame, game.ns.Tabs.Row():GetParent())
        assert.is_false(game.fake.body:IsShown())
        game.pick("polestar")
        assert.is_true(game.fake.body:IsShown())
        assert.is_true(game.fake.steps:IsShown())
        game.fake.press("corner")
        game.fake.release(200)
        game.fake.timer("flight")
        assert.equals("quests", state(game).shown)
        assert.is_true(game.fake.body:IsShown())
        clean(game)
    end)
end)

describe("a fault in RestedXP's tabs", function()
    it("stops them and leaves RestedXP whole", function()
        local own = untouched()
        local game = start()
        game.click("quests")
        game.rxp.RXPFrame.GuideName.GetBottom = function()
            error("no such edge", 0)
        end
        game.fake.refresh()
        game.session:flush()
        assert.are.same({ "no such edge" }, game.session:errors())
        assert.is_true(game.fake.body:IsShown())
        assert.is_true(game.fake.steps:IsShown())
        assert.are.same(own, Boot.listState(game))
        assert.is_not_nil(game.page("An error in"))
    end)
end)
