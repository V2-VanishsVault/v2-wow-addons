-- Guidelime (Guides/Guidelime.lua): its window in DaylightUI's look, and the tabs on it.
local Boot = dofile("tests/GuideTandem/boot.lua")
local Guidelime = dofile("tests/stubs/guidelime.lua")

local TWO = { { id = 7, state = "active" }, { id = 9, state = "active" } }
local OURS = "Fonts\\FRIZQT__.TTF" -- the fake DaylightUI's font
local THEIRS = "Fonts\\ARIALN.TTF"

-- lime = options of the fake; the rest is Boot.start's.
local function start(lime, opts)
    opts = opts or {}
    opts.polestar = opts.polestar or false
    opts.quests = { quests = TWO }
    opts.install = Guidelime.install(lime)
    local game = Boot.start(Harness, opts)
    if opts.login ~= false then
        game.second() -- the window comes after login, and we find it within a second
    end
    return game
end

local function pinned(place, opts)
    return start({ saved = { pinOngoingSteps = place } }, opts)
end

local function window(game)
    return game.session.env.GuidelimeWindow
end

local function ongoing(game)
    return game.session.env.GuidelimeOngoingWindow
end

local function shown(game)
    return game.ns.Dock.State().shown
end

local function rowAt(game)
    local point, to = game.ns.Tabs.Row():GetPoint(1)
    return point, to
end

local function listAt(game)
    local _, _, _, x, y = game.quests.tracker.holder:GetPoint(1)
    return x, y
end

-- What of the guide shows.
local function parts(game)
    local main, out = window(game), {}
    for name, part in pairs({
        steps = main.scrollFrame,
        title = main.titleBox,
        pinned = main.pinnedStepsFrame,
        button = main.searchBtn,
        search = main.searchBox,
        ongoing = ongoing(game),
    }) do
        if part:IsShown() then
            out[name] = true
        end
    end
    if main.titleLine:IsShown() and main.titleLine:GetAlpha() > 0 then
        out.line = true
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

-- How DaylightUI was last asked to draw the ground there.
local function opacity(game, frame)
    local shell, found = shellOf(game, frame), nil
    for _, skin in ipairs(game.dui.fake.skins) do
        if skin.frame == shell then
            assert.is_true(skin.opts.window)
            found = skin.opts.bgAlpha
        end
    end
    return found
end

-- All of the look that can be seen, to compare.
local function lookOf(game)
    local main = window(game)
    local bar = main.scrollFrame.ScrollBar
    local out = {
        line = { main.titleLine:GetVertexColor() },
        title = { main.titleBox:GetFont() },
        titleColor = { main.titleBox:GetTextColor() },
        bar = bar:GetAlpha(),
        mouse = { bar:IsMouseEnabled(), bar.ScrollUpButton:IsMouseEnabled(), bar.ScrollDownButton:IsMouseEnabled() },
        lineTexture = main.titleLine._color,
    }
    for name, frame in pairs({ main = main, ongoing = ongoing(game) }) do
        out[name] = { { frame:GetBackdropColor() }, { frame:GetBackdropBorderColor() } }
    end
    for i, step in pairs(main.steps) do
        out[i] = { { step.textBox:GetFont() }, { step.textBox:GetTextColor() } }
    end
    return out
end

local OFF = { saved = { dock = false, look_guidelime = false } }

describe("the tabs on Guidelime's window", function()
    it("show the guide first, whole", function()
        local game = start()
        assert.equals("guide", shown(game))
        assert.are.same({ steps = true, title = true, line = true, ongoing = true }, parts(game))
        clean(game)
    end)

    it("Quests hides the ordinary parts, not the window, and Guide brings back just what showed", function()
        local game = start()
        game.click("quests")
        assert.equals("quests", shown(game))
        assert.are.same({}, parts(game))
        assert.is_true(window(game):IsShown())
        assert.is_true(window(game).lockBtn:IsShown())
        assert.is_true(window(game).sizeGrabber:IsShown())
        local x, y = listAt(game)
        assert.equals(1920 - 14, x)
        assert.equals(540 + 200 - 18 - 8, y)
        assert.equals(350 - 24, game.quests.db.width)
        assert.equals(400 - 18 - 5 - 16, game.quests.db.maxHeight)
        game.click("guide")
        assert.are.same({ steps = true, title = true, line = true, ongoing = true }, parts(game))
        clean(game)
    end)

    it("stand over the frame levels Guidelime uses", function()
        local game = start()
        game.click("quests")
        assert.is_true(game.quests.tracker.holder:GetFrameLevel() > 1030)
        assert.is_true(game.ns.Tabs.Row():GetFrameLevel() > 1002)
        clean(game)
    end)

    it("what a drawing shows again goes again, and comes back as Guidelime last wanted it", function()
        local game = start()
        game.click("quests")
        game.lime.redraw()
        assert.are.same({}, parts(game))
        game.lime.hover(true)
        assert.are.same({}, parts(game))
        game.lime.hover(false)
        game.lime.ongoing = false
        game.lime.redraw(true)
        assert.are.same({}, parts(game))
        game.click("guide")
        assert.are.same({ steps = true, title = true, line = true }, parts(game))
        clean(game)
    end)

    it("a title turned off meanwhile stays away", function()
        local game = start()
        game.click("quests")
        game.lime.values.showTitle = false
        game.lime.redraw()
        game.click("guide")
        assert.are.same({ steps = true, ongoing = true }, parts(game))
        clean(game)
    end)

    it("pinned steps: a drawing under Quests leaves the steps where they belong", function()
        local game = pinned("PINNED")
        assert.equals("pinned", game.lime.stepsUnder)
        game.click("quests")
        assert.are.same({}, parts(game))
        game.lime.redraw()
        assert.equals("pinned", game.lime.stepsUnder)
        assert.are.same({}, parts(game))
        game.click("guide")
        assert.are.same({ steps = true, title = true, line = true, pinned = true }, parts(game))
        clean(game)
    end)

    it("a drawing that ends without the sign we know is cleaned up in the next frame", function()
        local game = start()
        game.click("quests")
        window(game).titleBox:Show()
        assert.is_true(window(game).titleBox:IsShown())
        game.session:flush()
        assert.are.same({}, parts(game))
        clean(game)
    end)

    it("an open search is closed by Guidelime itself, so the steps are not left under it", function()
        local game = start()
        game.lime.hover(true)
        game.lime.search()
        assert.equals("search", game.lime.stepsUnder)
        game.lime.mouseOver = false
        game.click("quests")
        assert.are.same({}, parts(game))
        assert.equals("title", game.lime.stepsUnder)
        game.click("guide")
        assert.are.same({ steps = true, title = true, line = true, ongoing = true }, parts(game))
        clean(game)
    end)

    it("with no guide loaded they work too", function()
        local game = start({ noGuide = true })
        game.click("quests")
        game.lime.redraw()
        assert.are.same({}, parts(game))
        game.click("guide")
        assert.are.same({ steps = true }, parts(game))
        clean(game)
    end)

    it("leave Guidelime's window and settings alone when the switch goes off", function()
        local game = start()
        local own = Boot.listState(start(nil, { saved = { dock = false } }))
        game.click("quests")
        game.set("dock", false)
        assert.are.same({ steps = true, title = true, line = true, ongoing = true }, parts(game))
        assert.are.same(own, Boot.listState(game))
        game.lime.redraw()
        assert.is_true(window(game).titleBox:IsShown())
        clean(game)
    end)
end)

describe("Guidelime's own buttons beside its window", function()
    local function gap(game)
        return game.quests.items.GAP - 10
    end

    it("DaylightUI's item buttons stand behind them, on both tabs", function()
        local game = start()
        assert.equals(38, gap(game))
        game.click("quests")
        assert.equals(38, gap(game))
        game.lime.buttons("RIGHT", "LEFT")
        assert.equals(38, gap(game))
        game.lime.buttons("RIGHT", "RIGHT")
        assert.equals(0, gap(game))
        game.lime.buttons(false, "LEFT")
        assert.equals(38, gap(game))
        clean(game)
    end)

    it("another side picked while Guide is open counts at once", function()
        local game = start()
        game.lime.buttons("RIGHT", false)
        assert.equals(0, gap(game))
        game.lime.buttons("RIGHT", "LEFT")
        assert.equals(38, gap(game))
        clean(game)
    end)

    it("on the right they stand behind the scroll bar, and the bar takes room alone too", function()
        for _, tab in ipairs({ "guide", "quests" }) do
            local game = start(nil, { char = { tab = tab } })
            game.dui.fake.playerSets("Quests", "itemSide", "right")
            game.session:flush()
            assert.equals(18, gap(game))
            game.lime.buttons("LEFT", "RIGHT")
            assert.equals(56, gap(game))
            game.lime.scrollBar(false) -- Guidelime draws nothing for that
            game.session:flush()
            assert.equals(38, gap(game))
            game.lime.buttons(false, false)
            assert.equals(0, gap(game))
            clean(game)
        end
    end)

    it("the distance is DaylightUI's again after the switch, and is never touched in a fight", function()
        local game = start()
        game.session:setCombat(true)
        game.lime.buttons("RIGHT", "RIGHT")
        assert.equals(38, gap(game))
        game.session:setCombat(false)
        game.session:flush()
        assert.equals(0, gap(game))
        game.lime.buttons("LEFT", "LEFT")
        assert.equals(38, gap(game))
        game.set("dock", false)
        assert.equals(0, gap(game))
        clean(game)
    end)
end)

describe("a guide picked in Guidelime", function()
    local function kept(game)
        return game.session.env[Boot.ADDON .. "CharDB"].tab
    end

    it("opens Guide; a drawing of the same guide does not", function()
        local game = start()
        game.click("quests")
        game.lime.redraw(true)
        assert.equals("quests", shown(game))
        game.lime.pick("Westfall")
        assert.equals("guide", shown(game))
        assert.equals("guide", kept(game))
        assert.are.same({ steps = true, title = true, line = true, ongoing = true }, parts(game))
        game.click("quests")
        game.lime.redraw(true)
        assert.equals("quests", shown(game))
        clean(game)
    end)

    it("in a fight Guide waits for the end, and the drawing stays out of sight", function()
        local game = start()
        game.click("quests")
        game.session:setCombat(true)
        game.lime.pick("Westfall")
        assert.equals("quests", shown(game))
        assert.are.same({}, parts(game))
        game.session:setCombat(false)
        game.session:flush()
        assert.equals("guide", shown(game))
        assert.are.same({ steps = true, title = true, line = true, ongoing = true }, parts(game))
        clean(game)
    end)

    it("the first one, which Guidelime picks itself, is not kept as the player's tab", function()
        local game = start({ saved = { currentGuide = "" } })
        game.click("quests")
        game.lime.pick("Northshire")
        assert.equals("guide", shown(game))
        assert.equals("quests", kept(game))
        clean(game)
    end)

    it("while the tabs are off is not news when they come back", function()
        local game = start(nil, { char = { tab = "quests" } })
        game.set("dock", false)
        game.lime.pick("Westfall")
        game.set("dock", true)
        game.lime.redraw()
        assert.equals("quests", shown(game))
        clean(game)
    end)

    it("while the window is closed opens it on Guide", function()
        local game = start()
        game.click("quests")
        game.lime.toggle()
        game.lime.pick("Westfall")
        game.session:flush()
        assert.equals("guide", shown(game))
        clean(game)
    end)
end)

describe("the ongoing steps", function()
    it("pulled off the window by the player: the row follows, though Guidelime draws nothing", function()
        local game = pinned("ABOVE")
        assert.equals("TOPLEFT", (rowAt(game)))
        game.lime.dragSteps()
        game.session:flush()
        assert.equals("BOTTOMLEFT", (rowAt(game)))
        clean(game)
    end)

    it("over the window: the row stands under it, on both tabs", function()
        local game = pinned("ABOVE")
        for _, tab in ipairs({ "guide", "quests", "guide" }) do
            game.click(tab)
            local point, to = rowAt(game)
            assert.equals("TOPLEFT", point)
            assert.equals(window(game), to)
        end
        clean(game)
    end)

    it("over a window at the foot of the screen: the row stands on the steps", function()
        local game = pinned("ABOVE")
        game.lime.reset(0, -330)
        local point, to = rowAt(game)
        assert.equals("BOTTOMLEFT", point)
        assert.equals(ongoing(game), to)
        game.lime.ongoing = false
        game.lime.redraw()
        assert.equals(window(game), (select(2, rowAt(game))))
        game.lime.ongoing = true
        game.lime.redraw()
        assert.equals(ongoing(game), (select(2, rowAt(game))))
        game.click("quests")
        assert.equals(window(game), (select(2, rowAt(game))))
        clean(game)
    end)

    it("under the window, or in it: the row stands over it", function()
        for _, place in ipairs({ "BELOW", "PINNED", "DISABLED" }) do
            local game = pinned(place)
            for _, tab in ipairs({ "quests", "guide" }) do
                game.click(tab)
                local point, to = rowAt(game)
                assert.equals("BOTTOMLEFT", point)
                assert.equals(window(game), to)
            end
            clean(game)
        end
    end)

    it("in a window of their own they stay on both tabs", function()
        local game = pinned("MOVABLE")
        game.click("quests")
        assert.are.same({ ongoing = true }, parts(game))
        game.lime.redraw()
        assert.are.same({ ongoing = true }, parts(game))
        clean(game)
    end)

    it("the player gives them another place while Quests is up", function()
        local game = pinned("ABOVE")
        game.click("quests")
        game.lime.values.pinOngoingSteps = "MOVABLE"
        game.lime.redraw()
        assert.are.same({ ongoing = true }, parts(game))
        assert.equals("BOTTOMLEFT", (rowAt(game)))
        game.lime.values.pinOngoingSteps = "BELOW"
        game.lime.redraw()
        assert.are.same({}, parts(game))
        game.lime.values.pinOngoingSteps = "DISABLED"
        game.lime.redraw()
        game.click("guide")
        assert.are.same({ steps = true, title = true, line = true }, parts(game))
        clean(game)
    end)
end)

describe("Guidelime's window", function()
    it("comes later than we do: found within a second, or when the player opens it", function()
        local game = start({ closed = true })
        assert.is_false(game.ns.Dock.State().placed)
        assert.is_not_nil(game.page("gets the look when it opens"))
        game.lime.open()
        game.second()
        assert.equals("guide", shown(game))
        assert.is_not_nil(shellOf(game, window(game)))
        assert.is_nil(game.page("gets the look when it opens"))
        clean(game)

        game = start({ closed = true })
        for _ = 1, 31 do
            game.second()
        end
        assert.is_not_nil(game.page("Guidelime's window has not come up yet"))
        game.lime.toggle()
        assert.equals("guide", shown(game))
        assert.is_not_nil(shellOf(game, window(game)))
        clean(game)
    end)

    it("opened from a page of Guidelime's: an event that comes now and then finds it, once", function()
        local game = start({ closed = true })
        for _ = 1, 31 do
            game.second()
        end
        game.session:fire("QUEST_LOG_UPDATE")
        game.lime.open()
        game.session:fire("QUEST_LOG_UPDATE")
        game.session:flush()
        assert.equals("guide", shown(game))
        assert.is_not_nil(shellOf(game, window(game)))
        assert.is_nil(next(game.session.world.events.QUEST_LOG_UPDATE or {}))
        clean(game)
    end)

    it("is not looked for while both switches are off", function()
        local game = start({ closed = true }, OFF)
        assert.is_nil(next(game.session.world.events.QUEST_LOG_UPDATE or {}))
        assert.equals(0, #game.session.world.hooks)
        assert.equals(0, game.ownFrames)
        game.set("look_guidelime", true)
        game.set("look_guidelime", false)
        game.lime.toggle()
        game.session:fire("QUEST_LOG_UPDATE")
        assert.is_nil(shellOf(game, window(game)))
        assert.is_nil(next(game.session.world.events.QUEST_LOG_UPDATE or {}))
        clean(game)
    end)

    it("closed, it gives the list back; opened, it takes it again", function()
        local game = start()
        local own = Boot.listState(start(nil, { saved = { dock = false } }))
        game.click("quests")
        game.lime.toggle()
        assert.are.same(own, Boot.listState(game))
        assert.is_false(ongoing(game):IsShown())
        game.lime.toggle()
        assert.equals("quests", shown(game))
        assert.are.same({}, parts(game))
        clean(game)
    end)

    it("moves and is dragged: the list goes along", function()
        local game = start()
        game.click("quests")
        game.lime.reset(-150, 0)
        assert.equals(1920 - 150 - 14, (listAt(game)))
        window(game):StartMoving()
        assert.is_not_nil(game.ns.Tabs.Row():GetScript("OnUpdate"))
        window(game):StopMovingOrSizing()
        game.session:script(game.ns.Tabs.Row(), "OnUpdate", 0.02)
        assert.is_nil(game.ns.Tabs.Row():GetScript("OnUpdate"))
        clean(game)
    end)

    it("is sized: the list follows; too low, it goes home, and the page says why", function()
        local game = start()
        game.click("quests")
        game.lime.resize(500, 300)
        assert.equals(500 - 24, game.quests.db.width)
        assert.equals(300 - 23 - 16, game.quests.db.maxHeight)
        assert.are.same({}, parts(game))
        game.lime.resize(500, 90)
        assert.is_false(game.ns.Dock.State().placed)
        assert.is_true(window(game).scrollFrame:IsShown())
        assert.is_not_nil(game.page("too low for the quest tracker"))
        game.lime.resize(500, 300)
        assert.equals("quests", shown(game))
        assert.is_nil(game.page("too low"))
        clean(game)
    end)
end)

describe("Guidelime in a fight", function()
    it("its parts are locked: they stay, and are put right after it", function()
        local game = start({ locked = "all" })
        game.click("quests")
        game.session:setCombat(true)
        game.set("dock", false)
        assert.are.same({}, parts(game))
        assert.equals("quests", shown(game))
        game.session:setCombat(false)
        game.session:flush()
        assert.are.same({ steps = true, title = true, line = true, ongoing = true }, parts(game))
        clean(game)
    end)

    it("its look switched off and on goes with the rest, after it", function()
        local game = start({ locked = "window" })
        game.session:setCombat(true)
        game.set("look_guidelime", false)
        assert.is_not_nil(game.page("This changes when it ends"))
        game.session:setCombat(false)
        game.session:flush()
        assert.is_nil(game.page("This changes when it ends"))
        clean(game)
    end)
end)

describe("DaylightUI's look on Guidelime", function()
    it("lays the shell behind both windows, and colors the title, its line and the steps", function()
        local game = start()
        local main = window(game)
        for _, frame in ipairs({ main, ongoing(game) }) do
            local shell = shellOf(game, frame)
            assert.is_true(shell:IsShown())
            assert.is_true(shell:GetFrameLevel() < frame:GetFrameLevel())
            assert.equals(0, (select(4, frame:GetBackdropColor())))
            assert.equals(0, (select(4, frame:GetBackdropBorderColor())))
        end
        for _, box in ipairs({ main.titleBox, main.steps[3].textBox, main.steps[9].textBox, main.message[1] }) do
            local path, size = box:GetFont()
            assert.equals(OURS, path)
            assert.equals(14, size)
        end
        assert.equals(0.95, (main.titleBox:GetTextColor()))
        assert.equals(0.9, (main.steps[4].textBox:GetTextColor()))
        assert.are.same({ 0.1, 0.35, 0.75, 1 }, main.steps[4].textBox._backdropColor)
        clean(game)
    end)

    it("stays through a drawing, with new steps, another text size and another opacity", function()
        local game = start()
        local main = window(game)
        game.lime.values.mainFrameFontSize = 18
        game.lime.redraw(true)
        assert.are.same({ OURS, 18, "" }, { main.titleBox:GetFont() })
        assert.are.same({ OURS, 18, "" }, { main.steps[9].textBox:GetFont() })
        game.lime.alpha(0.8)
        assert.equals(0, (select(4, main:GetBackdropColor())))
        assert.equals(0, (select(4, ongoing(game):GetBackdropBorderColor())))
        game.set("look_guidelime", false)
        assert.equals(0.8, (select(4, main:GetBackdropColor())))
        assert.are.same({ THEIRS, 18, "" }, { main.titleBox:GetFont() })
        clean(game)
    end)

    it("keeps Guidelime's option for the background opacity", function()
        local game = start()
        local main, steps = window(game), ongoing(game)
        assert.equals(0.5, opacity(game, main))
        assert.equals(0.5, opacity(game, steps))
        game.lime.alpha(0.8)
        assert.equals(0.8, opacity(game, main))
        assert.equals(0.8, opacity(game, steps))
        game.dui.fake.fire("StyleChanged")
        assert.equals(0.8, opacity(game, main))
        game.lime.alpha(0) -- Guidelime has no border then either
        assert.is_false(shellOf(game, main):IsShown())
        assert.is_false(shellOf(game, steps):IsShown())
        game.lime.alpha(1)
        assert.is_true(shellOf(game, main):IsShown())
        assert.equals(1, opacity(game, main))
        game.set("look_guidelime", false)
        game.lime.alpha(0.3)
        assert.is_false(shellOf(game, main):IsShown())
        assert.equals(0.3, (select(4, main:GetBackdropColor())))
        game.set("look_guidelime", true)
        assert.equals(0.3, opacity(game, main))
        clean(game)
    end)

    it("dresses the line that says to wait for Questie, and the steps that come after it", function()
        local game = start({ questie = "late" })
        local main = window(game)
        assert.are.same({ OURS, 14, "" }, { main.waitMessage:GetFont() })
        assert.equals(0.9, (main.waitMessage:GetTextColor()))
        game.click("quests")
        game.lime.questieReady()
        assert.equals("quests", shown(game))
        assert.are.same({}, parts(game))
        assert.are.same({ OURS, 14, "" }, { main.steps[3].textBox:GetFont() })
        game.click("guide")
        assert.are.same({ steps = true, title = true, line = true, ongoing = true }, parts(game))
        game.set("look_guidelime", false)
        assert.are.same({ THEIRS, 14, "" }, { main.waitMessage:GetFont() })
        clean(game)
    end)

    it("has DaylightUI's scroll bar in place of Guidelime's, which keeps its option", function()
        local game = start()
        local scroll = window(game).scrollFrame
        assert.equals(0, scroll.ScrollBar:GetAlpha())
        assert.is_false(scroll.ScrollBar.ScrollUpButton:IsMouseEnabled())
        local holder
        for _, child in ipairs(scroll._children) do
            holder = child ~= scroll.ScrollBar and child or holder
        end
        assert.is_true(holder:IsShown())
        game.lime.scrollBar(false)
        assert.is_false(holder:IsShown())
        game.lime.scrollBar(true)
        assert.is_true(holder:IsShown())
        assert.equals(0, scroll.ScrollBar:GetAlpha())
        game.set("look_guidelime", false)
        assert.is_false(holder:IsShown())
        assert.equals(1, scroll.ScrollBar:GetAlpha())
        assert.is_true(scroll.ScrollBar.ScrollUpButton:IsMouseEnabled())
        clean(game)
    end)

    it("off, all is as Guidelime made it, and stays so", function()
        local plain = lookOf(start(nil, OFF))
        local game = start()
        assert.are_not.same(plain, lookOf(game))
        game.set("look_guidelime", false)
        assert.are.same(plain, lookOf(game))
        assert.is_false(shellOf(game, window(game)):IsShown())
        game.lime.redraw(true)
        game.lime.alpha(0.5)
        assert.are.same(plain, lookOf(game))
        game.set("look_guidelime", true)
        assert.are_not.same(plain, lookOf(game))
        game.set("look_guidelime", false)
        assert.are.same(plain, lookOf(game))
        clean(game)
    end)

    it("follows a change of DaylightUI's font and colors", function()
        local game = start()
        game.dui.API.Font = function()
            return "Fonts\\New.TTF"
        end
        game.dui.API.Colors = function()
            return { TITLE = { 0.2, 0.2, 0.2 }, TEXT = { 0.3, 0.3, 0.3 } }
        end
        game.dui.fake.fire("StyleChanged")
        local main = window(game)
        assert.are.same({ "Fonts\\New.TTF", 14, "" }, { main.steps[3].textBox:GetFont() })
        assert.equals(0.2, (main.titleBox:GetTextColor()))
        game.set("look_guidelime", false)
        assert.are.same({ THEIRS, 14, "" }, { main.steps[3].textBox:GetFont() })
        clean(game)
    end)

    it("keeps Guidelime's font where the letters need it", function()
        local game = start(nil, { login = false })
        game.session.env.GetLocale = function()
            return "koKR"
        end
        game.login()
        game.second()
        assert.equals(THEIRS, (window(game).titleBox:GetFont()))
        assert.equals(0.95, (window(game).titleBox:GetTextColor()))
        clean(game)
    end)
end)

describe("a Guidelime we do not know", function()
    it("a missing part: we leave it alone, and the page says so", function()
        for _, name in ipairs({ "scrollFrame", "titleBox", "titleLine", "pinnedStepsFrame", "searchBtn", "searchBox" }) do
            local game = start({
                before = function(starting)
                    window(starting)[name] = nil
                end,
            })
            assert.is_not_nil(game.page("Guidelime's window is not the one we know"))
            assert.is_false(game.ns.Dock.State().placed)
            assert.is_nil(shellOf(game, window(game)))
            clean(game)
        end
    end)

    it("no scroll bar and no toggle: the rest works", function()
        local game = start({
            before = function(starting)
                window(starting).scrollFrame.ScrollBar = false
                starting.session.env.Guidelime = nil
            end,
        })
        game.click("quests")
        assert.are.same({}, parts(game))
        assert.is_not_nil(shellOf(game, window(game)))
        clean(game)
    end)

    it("an error in the look takes all of it off again, and the tabs go on", function()
        local plain = lookOf(start(nil, OFF))
        local game = start()
        game.dui.API.Colors = function()
            error("no colors", 0)
        end
        game.lime.redraw(true)
        assert.equals(1, #game.session:errors())
        assert.is_not_nil(game.page("switched the look of Guidelime off"))
        assert.are.same(plain, lookOf(game))
        game.click("quests")
        assert.equals("quests", shown(game))
    end)

    it("an error in the tabs brings the guide back, and the look goes on", function()
        local game = start()
        game.click("quests")
        ongoing(game).IsShown = function()
            error("no answer", 0)
        end
        game.lime.redraw()
        ongoing(game).IsShown = nil
        assert.equals(1, #game.session:errors())
        assert.is_false(game.ns.Dock.State().on)
        assert.is_true(window(game).scrollFrame:IsShown())
        assert.is_not_nil(game.page("switched the tabs off"))
        assert.is_true(shellOf(game, window(game)):IsShown())
    end)
end)

describe("Guidelime on the page", function()
    it("Questie's quest tracker picked in DaylightUI: a line, no tabs, no chat, and the look stays", function()
        local game = start({
            before = function(starting)
                starting.session.world.loaded.Questie = true
                starting.dui.fake.modules.Quests.db.tracker = false
            end,
        })
        assert.is_not_nil(game.page("DaylightUI is set to show Questie's quest tracker"))
        assert.is_false(game.ns.Dock.State().placed)
        assert.equals(0, #game.session:chat())
        assert.is_not_nil(shellOf(game, window(game)))
        clean(game)
    end)

    it("has its switch and says that it was not tested", function()
        local game = start()
        assert.is_true(game.shows("look_guidelime"))
        assert.is_not_nil(game.page("Not tested yet. We have not tried Guidelime"))
        clean(game)
    end)

    it("beside Polestar: left alone, until the player picks it", function()
        local game = start(nil, { polestar = {}, char = { guide = "polestar" } })
        assert.is_nil(shellOf(game, window(game)))
        assert.is_true(window(game).titleBox:IsShown())
        game.click("quests")
        assert.is_true(window(game).titleBox:IsShown())
        game.pick("guidelime")
        assert.is_not_nil(shellOf(game, window(game)))
        assert.equals(window(game), game.ns.Tabs.Row():GetParent())
        assert.are.same({}, parts(game))
        clean(game)
    end)
end)
