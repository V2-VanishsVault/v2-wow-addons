-- Azeroth Pilot Reloaded (Guides/AzerothPilot.lua): the tabs on the window with its step, and its panels in
-- DaylightUI's look.
local Boot = dofile("tests/GuideTandem/boot.lua")
local AzerothPilot = dofile("tests/stubs/azerothpilot.lua")

local TWO = { { id = 7, state = "active" }, { id = 9, state = "active" } }
local OURS = "Fonts\\FRIZQT__.TTF" -- the fake DaylightUI's font
local THEIRS = "Fonts\\ARIALN.TTF"
local OFF = { saved = { dock = false, look_apr = false } }

-- pilot = options of the fake; the rest is Boot.start's.
local function start(pilot, opts)
    opts = opts or {}
    opts.polestar = opts.polestar or false
    opts.quests = { quests = opts.log or TWO }
    opts.install = AzerothPilot.install(pilot)
    return Boot.start(Harness, opts)
end

local function shown(game)
    return game.ns.Dock.State().shown
end

-- What of the guide shows.
local function parts(game)
    local out = {}
    for _, name in ipairs({ "holder", "optional", "order" }) do
        local frame = game.apr.frames[name]
        if frame:IsVisible() and frame:GetAlpha() > 0 then
            out[name] = true
        end
    end
    return out
end

local function clean(game)
    assert.are.same({}, game.session:errors())
    assert.is_nil(game.quests.complaint())
end

local function shellOf(game, frame)
    for _, skin in ipairs(game.dui.fake.skins) do
        if skin.frame:GetParent() == frame and not skin.opts.noBorder then
            return skin.frame
        end
    end
end

local function ground(game)
    return game.apr.frames.ground
end

-- The frame the row of tabs hangs on, and by which point.
local function rowAt(game)
    local point, to = game.ns.Tabs.Row():GetPoint(1)
    return to, point
end

local function listTop(game)
    local _, _, _, _, y = game.quests.tracker.holder:GetPoint(1)
    return y
end

-- How high the ground must be for the list as it is now: under the header's 30, with 8 over and under the quests.
local function listRoom(game)
    return 30 + 16 + game.quests.tracker.contentHeight
end

-- All of the look that can be seen, to compare.
local function lookOf(game)
    local out = { height = ground(game):GetHeight() }
    for name, frame in pairs(game.apr.frames) do
        local art = rawget(frame, "Background") or rawget(frame, "header") and frame.header.Background
        out[name] = {
            color = rawget(frame, "GetBackdropColor") and { frame:GetBackdropColor() },
            border = rawget(frame, "GetBackdropBorderColor") and { frame:GetBackdropBorderColor() },
            art = art and art:GetAlpha(),
        }
    end
    for i, entry in ipairs(game.apr.texts) do
        out[i] = { { entry.text:GetFont() }, { entry.text:GetTextColor() } }
    end
    return out
end

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for key, one in pairs(value) do
        out[key] = copy(one)
    end
    return out
end

describe("the tabs on Azeroth Pilot Reloaded's window", function()
    it("show the guide first, whole, with the row over its header", function()
        local game = start()
        assert.equals("guide", shown(game))
        assert.are.same({ holder = true, optional = true }, parts(game))
        assert.equals(game.apr.frames.header, (rowAt(game)))
        assert.equals(120 + 14, ground(game):GetHeight())
        clean(game)
    end)

    it("Quests hides the step and what hangs under it, and Guide brings back just that", function()
        local game = start({ profile = { showQuestOrderList = true } })
        game.click("quests")
        assert.equals("quests", shown(game))
        assert.are.same({}, parts(game))
        assert.is_true(game.apr.frames.root:IsShown())
        assert.is_true(ground(game):IsVisible())
        game.click("guide")
        assert.are.same({ holder = true, optional = true, order = true }, parts(game))
        assert.equals(120 + 14, ground(game):GetHeight())
        clean(game)
    end)

    it("without optional quests, Guide does not bring any", function()
        local game = start({ fillers = false })
        game.click("quests")
        game.click("guide")
        assert.are.same({ holder = true }, parts(game))
        clean(game)
    end)

    it("the ground is as high as the list, and grows and shrinks with it", function()
        local game = start()
        game.click("quests")
        local height = ground(game):GetHeight()
        assert.equals(listRoom(game), height)
        assert.equals(30, game.apr.frames.root:GetHeight())
        game.quests.setQuests({ TWO[1], TWO[2], { id = 11, state = "active" }, { id = 12, state = "active" } })
        game.session:flush()
        assert.is_true(ground(game):GetHeight() > height)
        assert.equals(listRoom(game), ground(game):GetHeight())
        clean(game)
    end)

    it("a new step while Quests is up changes nothing that can be seen", function()
        local game = start()
        game.click("quests")
        local top, height = listTop(game), ground(game):GetHeight()
        game.apr.step(300)
        assert.are.same({}, parts(game))
        assert.equals(height, ground(game):GetHeight())
        assert.equals(top, listTop(game))
        game.click("guide")
        assert.equals(300 + 14, ground(game):GetHeight())
        clean(game)
    end)

    it("optional quests and the order list that show themselves later go away again", function()
        local game = start({ profile = { showQuestOrderList = true } })
        game.click("quests")
        game.session.env.APR.fillersFrame:Show()
        assert.are.same({}, parts(game))
        game.apr.orderDrawn()
        assert.are.same({}, parts(game))
        game.click("guide")
        assert.are.same({ holder = true, optional = true, order = true }, parts(game))
        clean(game)
    end)

    it("a tab that changes while it draws: the optional quests follow at the end of that", function()
        for _, what in ipairs({ "content", "quests" }) do
            local game = start()
            local optional = game.apr.frames.optional
            game.apr.drawing(what, function()
                game.ns.Dock.Select("quests")
                assert.is_true(optional:IsShown()) -- it only noted that they must go
            end)
            assert.are.same({}, parts(game))
            game.apr.drawing(what, function()
                game.session.env.APR.fillersFrame:Show()
            end)
            assert.are.same({}, parts(game))
            game.apr.drawing(what, function()
                game.ns.Dock.Select("guide")
                assert.is_false(optional:IsShown())
            end)
            assert.are.same({ holder = true, optional = true }, parts(game))
            clean(game)
        end
    end)

    it("a folded order list that is put under the window unfolds, and stays away from Quests", function()
        local game = start({ profile = { showQuestOrderList = true, questOrderListSnapToCurrentStep = false } })
        game.apr.foldOrder()
        game.click("quests")
        assert.are.same({ order = true }, parts(game))
        game.apr.option("questOrderListSnapToCurrentStep", true)
        assert.is_false(game.apr.frames.order.collapsed)
        assert.are.same({}, parts(game))
        game.click("guide")
        assert.are.same({ holder = true, optional = true, order = true }, parts(game))
        clean(game)
    end)

    it("an order list turned off meanwhile stays away", function()
        local game = start({ profile = { showQuestOrderList = true } })
        game.click("quests")
        game.apr.option("showQuestOrderList", false)
        game.click("guide")
        assert.are.same({ holder = true, optional = true }, parts(game))
        clean(game)
    end)

    it("panels with a place of their own are left alone, also when they get it meanwhile", function()
        local own = {
            showQuestOrderList = true,
            questOrderListSnapToCurrentStep = false,
            fillersFrameSnapToCurrentStep = false,
        }
        local game = start({ profile = own })
        game.click("quests")
        assert.are.same({ optional = true, order = true }, parts(game))
        clean(game)
        game = start()
        game.click("quests")
        assert.are.same({}, parts(game))
        game.apr.option("fillersFrameSnapToCurrentStep", false)
        assert.are.same({ optional = true }, parts(game))
        clean(game)
    end)

    it("folded, the list goes home and nothing of it stays; unfolded, it comes back", function()
        local game = start({ profile = { showQuestOrderList = true } })
        local own = Boot.listState(start(nil, { saved = { dock = false } }))
        game.click("quests")
        game.apr.fold()
        assert.are.same(own, Boot.listState(game))
        assert.are.same({}, parts(game))
        assert.equals(30, ground(game):GetHeight())
        game.apr.fold()
        assert.equals("quests", shown(game))
        assert.are.same({}, parts(game))
        assert.equals(listRoom(game), ground(game):GetHeight())
        game.click("guide")
        assert.are.same({ holder = true, optional = true, order = true }, parts(game))
        clean(game)
    end)

    it("folded, then put back to its first place by its options: the tabs come back", function()
        local game = start()
        game.apr.fold()
        assert.is_nil(shown(game))
        game.apr.resetPosition()
        assert.equals("guide", shown(game))
        clean(game)
    end)

    it("turned off in its options, it gives the list back", function()
        local game = start()
        local own = Boot.listState(start(nil, { saved = { dock = false } }))
        game.click("quests")
        game.apr.show(false)
        assert.are.same(own, Boot.listState(game))
        game.apr.show(true)
        assert.equals("quests", shown(game))
        assert.are.same({}, parts(game))
        clean(game)
    end)

    it("is moved, pulled wider and dragged: the list goes along", function()
        local game = start()
        game.click("quests")
        local top = listTop(game)
        game.apr.move(-40, 800)
        assert.equals(top - 100, listTop(game))
        local width = game.quests.db.width
        game.apr.resize(350)
        assert.equals(width + 100, game.quests.db.width)
        assert.is_nil(game.ns.Tabs.Row():GetScript("OnUpdate"))
        game.apr.press()
        assert.is_not_nil(game.ns.Tabs.Row():GetScript("OnUpdate"))
        game.apr.release()
        game.session:script(game.ns.Tabs.Row(), "OnUpdate", 0.02)
        assert.is_nil(game.ns.Tabs.Row():GetScript("OnUpdate"))
        clean(game)
    end)

    it("at the top of the screen the row goes under the lowest panel, and follows it", function()
        local game = start({ profile = { showQuestOrderList = true } })
        game.apr.move(-40, 1052)
        assert.equals(game.apr.frames.order, (rowAt(game)))
        game.apr.option("showQuestOrderList", false)
        assert.equals(game.apr.frames.optional, (rowAt(game)))
        game.apr.optional(false)
        assert.equals(ground(game), (rowAt(game)))
        game.apr.afk(true)
        assert.equals(game.apr.frames.timer, (rowAt(game)))
        game.apr.afk(false)
        assert.equals(ground(game), (rowAt(game)))
        clean(game)
    end)

    it("a timer stands under the list on Quests, and under the step again on Guide", function()
        local game = start({ height = 40, fillers = false }, { log = { TWO[1], TWO[2], { id = 11 }, { id = 12 } } })
        game.apr.afk(true)
        local timer, top = game.apr.frames.timer, game.apr.frames.root:GetTop()
        assert.equals(top - 54 - 40, timer:GetBottom())
        game.click("quests")
        assert.is_true(ground(game):GetHeight() > 54)
        assert.equals(ground(game):GetBottom() - 40, timer:GetBottom())
        game.click("guide")
        assert.equals(top - 54 - 40, timer:GetBottom())
        clean(game)
    end)

    it("the list gets the room down to the end of the screen, at most half of it", function()
        local game = start()
        local tabs = game.ns.Guides.Get("apr").tabs
        assert.are.same({ 30, 540 }, { tabs.Area(tabs.Find()) })
        game.apr.move(-40, 300)
        assert.are.same({ 30, 270 }, { tabs.Area(tabs.Find()) })
        clean(game)
    end)

    it("keeps room for its buttons beside the step, on their side and on Guide only", function()
        for _, case in ipairs({ { false, 62 }, { true, 0 } }) do
            local game = start({ profile = { currentStepQuestButtonPositionRight = case[1] } })
            local tabs = game.ns.Guides.Get("apr").tabs
            local window = tabs.Find()
            assert.equals(case[2], tabs.ItemRoom(window, "guide", "left"))
            assert.equals(62 - case[2], tabs.ItemRoom(window, "guide", "right"))
            assert.equals(0, tabs.ItemRoom(window, "quests", "left"))
            assert.equals(0, tabs.ItemRoom(window, "quests", "right"))
            clean(game)
        end
    end)

    it("the switch off puts all of it back, and the settings of the guide are never written", function()
        local game = start({ profile = { showQuestOrderList = true } })
        local before = copy(game.apr.values)
        local own = Boot.listState(start(nil, { saved = { dock = false } }))
        game.click("quests")
        game.apr.press()
        game.apr.release()
        game.set("dock", false)
        assert.are.same({ holder = true, optional = true, order = true }, parts(game))
        assert.equals(120 + 14, ground(game):GetHeight())
        assert.are.same(own, Boot.listState(game))
        game.set("dock", true)
        game.set("look_apr", false)
        assert.are.same(before, game.apr.values)
        assert.equals(900, game.apr.place.saved)
        assert.equals(250, game.apr.frames.root:GetWidth())
        clean(game)
    end)
end)

describe("Azeroth Pilot Reloaded that starts late", function()
    it("gets its tabs and its look when its settings are there, and nothing is said before", function()
        local game = start({ late = true })
        assert.is_nil(shown(game))
        assert.is_nil(shellOf(game, ground(game)))
        assert.is_nil(game.page("not the one we know"))
        assert.is_not_nil(game.page("gets the look when it has started"))
        game.second()
        game.apr.init()
        game.second()
        assert.equals("guide", shown(game))
        assert.is_true(shellOf(game, ground(game)):IsShown())
        assert.is_nil(game.page("gets the look"))
        clean(game)
    end)

    it("the look switched off while we wait stays off", function()
        local game = start({ late = true })
        game.set("look_apr", false)
        game.apr.init()
        game.second()
        assert.is_nil(shellOf(game, ground(game)))
        clean(game)
    end)

    it("that never starts: the page says so", function()
        local game = start({ late = true })
        for _ = 1, 32 do
            game.second()
        end
        assert.is_not_nil(game.page("has not started"))
        clean(game)
    end)
end)

describe("Azeroth Pilot Reloaded in a fight", function()
    it("with a button on the step, its parts stay as they are, and follow after it", function()
        for _, tab in ipairs({ "guide", "quests" }) do
            local game = start({ secure = true })
            game.click(tab)
            local before = parts(game)
            game.session:setCombat(true)
            game.apr.goal("Boars slain 3/8")
            game.apr.step(200)
            game.apr.optional(true)
            game.set("dock", false)
            assert.are.same(before, parts(game))
            assert.equals(tab, shown(game))
            game.session:setCombat(false)
            game.session:flush()
            assert.are.same({ holder = true, optional = true }, parts(game))
            assert.equals(200 + 14, ground(game):GetHeight())
            clean(game)
        end
    end)

    it("rows that show again while they are locked wait for its end", function()
        local game = start({ secure = true })
        game.click("quests")
        game.session:setCombat(true)
        game.apr.frames.holder._shown = true -- the game's own code may do this
        game.session.env.APR.fillersFrame:Show()
        assert.are.same({}, game.session:errors())
        assert.are.same({ holder = true }, parts(game))
        game.session:setCombat(false)
        game.session:flush()
        assert.are.same({}, parts(game))
        clean(game)
    end)

    it("the window goes away on Quests and comes back: the step is hidden, the list in place", function()
        local game = start()
        game.click("quests")
        game.session:setCombat(true)
        game.apr.show(false)
        assert.is_false(game.ns.Dock.State().placed)
        -- Its own layout waits for the end of the fight. We have given the ground its height back.
        assert.equals(120 + 14, ground(game):GetHeight())
        game.apr.show(true)
        assert.equals("quests", shown(game))
        assert.are.same({}, parts(game))
        game.session:setCombat(false)
        game.session:flush()
        assert.are.same({}, parts(game))
        assert.equals(listRoom(game), ground(game):GetHeight())
        clean(game)
    end)
end)

describe("DaylightUI's look on Azeroth Pilot Reloaded", function()
    it("lays the shell on its panels and only on those, and takes the art of their headers away", function()
        local game = start()
        for _, name in ipairs({ "ground", "optional", "order", "timer", "party", "heirloom", "buff" }) do
            local frame = game.apr.frames[name]
            assert.is_true(shellOf(game, frame):IsShown(), name)
            assert.equals(0, (select(4, frame:GetBackdropColor())), name)
            if rawget(frame, "header") then
                assert.equals(0, frame.header.Background:GetAlpha(), name)
            end
        end
        assert.equals(0, game.apr.frames.header.Background:GetAlpha())
        assert.is_nil(shellOf(game, game.apr.frames.root))
        assert.is_nil(shellOf(game, game.apr.frames.arrow))
        assert.is_nil(shellOf(game, game.apr.frames.line))
        game.apr.color({ 0.5, 0, 0, 0.9 })
        assert.are.same({ 0.5, 0, 0, 0.9 }, { game.apr.frames.line:GetBackdropColor() })
        clean(game)
    end)

    it("gives the texts on them the font, keeps their size and color, and measures the rows again", function()
        local game = start({ profile = { textSize = 15 } })
        for _, text in ipairs({ game.apr.row, game.apr.optionalText, game.apr.partyText }) do
            assert.are.same({ OURS, 15, "" }, { text:GetFont() })
            assert.are.same({ 1, 0.82, 0, 1 }, { text:GetTextColor() })
        end
        assert.equals(THEIRS, (game.apr.arrowText:GetFont()))
        assert.equals(120 + 14, ground(game):GetHeight())
        clean(game)
    end)

    it("stays when the guide colors its panels again", function()
        local game = start()
        game.apr.color({ 0.5, 0, 0, 0.9 })
        assert.equals(0, (select(4, ground(game):GetBackdropColor())))
        assert.equals(0, (select(4, game.apr.frames.optional:GetBackdropColor())))
        game.set("look_apr", false)
        assert.are.same({ 0.5, 0, 0, 0.9 }, { ground(game):GetBackdropColor() })
        clean(game)
    end)

    it("takes the border of a quest tracker away, and gives it back", function()
        local game = start({
            before = function(starting)
                starting.apr.frames.optional.aprTrackerBackdrop = true
            end,
        })
        local optional = game.apr.frames.optional
        assert.equals(0, (select(4, optional:GetBackdropBorderColor())))
        game.set("look_apr", false)
        assert.are.same({ 1, 0.8, 0, 1 }, { optional:GetBackdropBorderColor() })
        clean(game)
    end)

    it("leaves no empty box on a folded panel", function()
        local game = start()
        game.apr.fold()
        assert.is_false(shellOf(game, ground(game)):IsShown())
        game.apr.fold()
        assert.is_true(shellOf(game, ground(game)):IsShown())
        local party = game.apr.frames.party
        party.header.MinimizeButton:Click("LeftButton")
        assert.is_false(shellOf(game, party):IsShown())
        party.header.MinimizeButton:Click("LeftButton")
        assert.is_true(shellOf(game, party):IsShown())
        clean(game)
    end)

    it("off, all is as the guide made it, and stays so", function()
        local plain = lookOf(start(nil, OFF))
        local game = start()
        assert.are_not.same(plain, lookOf(game))
        for _ = 1, 2 do
            game.set("look_apr", false)
            assert.are.same(plain, lookOf(game))
            assert.is_false(shellOf(game, ground(game)):IsShown())
            game.apr.fold()
            game.apr.fold()
            game.apr.frames.party.header.MinimizeButton:Click("LeftButton")
            game.apr.frames.party.header.MinimizeButton:Click("LeftButton")
            assert.are.same(plain, lookOf(game))
            assert.is_false(shellOf(game, game.apr.frames.party):IsShown())
            game.set("look_apr", true)
            assert.are_not.same(plain, lookOf(game))
        end
        clean(game)
    end)

    it("goes on after a login in a fight; the texts, which lay the step out, after it", function()
        local game = start(nil, {
            before = function(starting)
                starting.session.world.combat = true
            end,
        })
        assert.is_true(shellOf(game, ground(game)):IsShown())
        assert.equals(THEIRS, (game.apr.row:GetFont()))
        game.session:setCombat(false)
        game.session:flush()
        assert.equals(OURS, (game.apr.row:GetFont()))
        clean(game)
    end)

    it("follows a change of DaylightUI's font", function()
        local game = start()
        game.dui.API.Font = function()
            return "Fonts\\New.TTF"
        end
        game.dui.fake.fire("StyleChanged")
        game.session:flush()
        assert.equals("Fonts\\New.TTF", (game.apr.row:GetFont()))
        clean(game)
    end)

    it("keeps the guide's font where the letters need it", function()
        local game = start(nil, { login = false })
        game.session.env.GetLocale = function()
            return "koKR"
        end
        game.login()
        assert.equals(THEIRS, (game.apr.row:GetFont()))
        assert.is_true(shellOf(game, ground(game)):IsShown())
        clean(game)
    end)

    it("leaves another theme or skin of the guide alone, and says why", function()
        for _, pilot in ipairs({ { theme = "modern" }, { provider = "Other" } }) do
            local game = start(pilot)
            assert.is_nil(shellOf(game, ground(game)))
            assert.equals(THEIRS, (game.apr.row:GetFont()))
            assert.is_not_nil(game.page("has another theme now"))
            assert.equals("guide", shown(game))
            clean(game)
        end
    end)
end)

describe("an Azeroth Pilot Reloaded we do not know", function()
    it("a missing name: no tabs, and the page says so", function()
        local spoil = {
            function(game)
                game.session.env.APR.currentStep.contentBackdrop = nil
            end,
            function(game)
                game.session.env.APR.currentStep.layout = nil
            end,
            function(game)
                game.session.env.APR.fillersFrame.Show = nil
            end,
            function(game)
                game.session.env.CurrentStepFrame_StepHolder = nil
            end,
            function(game)
                game.apr.frames.header.MinimizeButton = false
            end,
        }
        for i, fn in ipairs(spoil) do
            local game = start({ before = fn })
            assert.are.same({}, game.session:errors())
            assert.is_not_nil(game.page("Azeroth Pilot Reloaded is not the one we know"), "case " .. i)
            assert.is_nil(shown(game))
            clean(game)
        end
    end)

    it("no way to change the texts: no look, and the tabs still work", function()
        local game = start({
            before = function(starting)
                starting.session.env.APR.ApplyTextStyle = nil
                starting.session.env.APR.RefreshTextAppearance = nil
            end,
        })
        assert.is_nil(shellOf(game, ground(game)))
        assert.is_not_nil(game.page("not the one we know"))
        game.click("quests")
        assert.are.same({}, parts(game))
        clean(game)
    end)

    it("an error in the look takes all of it off again, and the tabs go on", function()
        local plain = lookOf(start(nil, OFF))
        local game = start()
        game.dui.API.Font = function()
            error("no font", 0)
        end
        game.apr.goal("words")
        game.session.env.APR:RefreshTextAppearance()
        game.session:flush()
        assert.equals(1, #game.session:errors())
        assert.is_not_nil(game.page("switched the look of Azeroth Pilot Reloaded off"))
        assert.are.same(plain, lookOf(game))
        game.click("quests")
        assert.equals("quests", shown(game))
    end)

    it("an error in the tabs brings the guide back, and the look goes on", function()
        local game = start()
        game.click("quests")
        local fillers = game.session.env.APR.fillersFrame
        local real = fillers.Hide
        fillers.Hide = function()
            error("no answer", 0)
        end
        fillers:Show()
        fillers.Hide = real
        assert.equals(1, #game.session:errors())
        assert.is_false(game.ns.Dock.State().on)
        assert.are.same({ holder = true, optional = true }, parts(game))
        assert.is_true(shellOf(game, ground(game)):IsShown())
    end)
end)

describe("Azeroth Pilot Reloaded on the page", function()
    it("has its switch and says that it was not tested", function()
        local game = start()
        assert.is_true(game.shows("look_apr"))
        assert.is_not_nil(game.page("Not tested yet. We have not tried Azeroth Pilot Reloaded"))
        clean(game)
    end)

    it("set to stand by the game's quest tracker: the page tells what that can do", function()
        local game = start({ profile = { currentStepAttachFrameToQuestLog = true } })
        assert.is_not_nil(game.page("is set to stand by the game's quest tracker"))
        clean(game)
    end)

    it("beside Polestar: left alone, until the player picks it", function()
        local plain = lookOf(start(nil, OFF))
        local game = start(nil, { polestar = {}, char = { guide = "polestar" } })
        game.click("quests")
        assert.are.same(plain, lookOf(game))
        assert.are.same({ holder = true, optional = true }, parts(game))
        game.pick("apr")
        assert.is_true(shellOf(game, ground(game)):IsShown())
        assert.are.same({}, parts(game))
        clean(game)
    end)

    it("with both switches off nothing of it is touched", function()
        local game = start(nil, OFF)
        assert.equals(0, #game.session.world.hooks)
        assert.is_nil(shellOf(game, ground(game)))
        clean(game)
    end)
end)
