-- Zygor Guides (Guides/Zygor.lua): its look and its tabs, against a fake that does what Zygor's files do.
local Boot = dofile("tests/GuideTandem/boot.lua")
local Zygor = dofile("tests/stubs/zygor.lua")

local OURS = "Fonts\\FRIZQT__.TTF" -- the font of the DaylightUI fake

-- opts.zygor = the fake's options; the rest is Boot.start's. The window is there one second after login, unless
-- opts.zygor.asleep.
local function start(opts)
    opts = opts or {}
    opts.polestar = opts.polestar or false
    local zygor = opts.zygor or {}
    opts.install = function(game)
        game.zygor = Zygor.install(game, zygor)
    end
    local game = Boot.start(Harness, opts)
    if not (zygor.asleep or zygor.away) then
        game.zygor.start()
        game.second()
    end
    return game
end

local function tabFont(game, i)
    return (game.zygor.z.Tabs.Pool[i or 1].Text:GetFont())
end

local function numberFont(game)
    return (game.zygor.frame.Controls.StepNum.Step:GetFont())
end

local function shell(game)
    return game.ns.Paint.ShellOf(game.zygor.frame.Border)
end

local function dressed(game)
    local fake = game.zygor
    assert.are_not.equal(fake.style, fake.z.CurrentSkinStyle)
    assert.are.same({ 0, 0, 0, 0 }, fake.drawn.WindowBackdropColor)
    assert.equals(OURS, fake.z.Font)
    assert.equals(OURS, fake.z.FontBold)
    assert.equals(OURS, fake.stepFont)
    assert.equals(OURS, tabFont(game))
    assert.equals(OURS, numberFont(game))
    assert.is_true(shell(game):IsShown())
end

-- All of Zygor is as it would be without us.
local function untouched(game)
    local fake = game.zygor
    assert.equals(fake.style, fake.z.CurrentSkinStyle)
    assert.equals(Zygor.OWN_FONT, fake.z.Font)
    assert.equals(Zygor.OWN_BOLD, fake.z.FontBold)
    assert.equals(Zygor.OWN_FONT, tabFont(game))
    assert.equals(Zygor.OWN_FONT, numberFont(game))
    assert.are.same({ skinstyle = fake.style.id, fullheight = 400, resizeup = false, progress = true }, fake.saved)
    assert.is_true(shell(game) == nil or not shell(game):IsShown())
    if fake.draws > 0 then
        assert.equals(fake.style.WindowBackdropColor, fake.drawn.WindowBackdropColor)
        assert.equals(Zygor.OWN_FONT, fake.stepFont or Zygor.OWN_FONT)
    end
end

local function clean(game)
    assert.are.same({}, game.session:errors())
    assert.is_true(game.zygor.unhooked())
end

describe("Zygor's look", function()
    it("is a style of ours over the player's own, with DaylightUI's shell and font", function()
        local game = start()
        dressed(game)
        local fake = game.zygor
        assert.equals("starlight", fake.drawn.id)
        assert.equals(0.9, fake.drawn.Accent[1])
        assert.equals("Zygor\\bar", fake.drawn.bar) -- Zygor colors its progress by what it counts
        assert.equals(fake.style.ProgressBarTextureColor, fake.drawn.ProgressBarTextureColor)
        assert.equals(1, fake.z.CurrentSkinStyle.StepFontSizeMod)
        assert.equals(0.2, fake.style.WindowBackdropColor[1])
        assert.are.same({ "OUTLINE", 9 }, {
            select(3, fake.frame.Controls.StepNum.Step:GetFont()),
            (select(2, fake.frame.Controls.StepNum.Step:GetFont())),
        })
        assert.equals(1, fake.draws)
        assert.is_false(shell(game):IsMouseEnabled())
        clean(game)
    end)

    it("goes away without a trace, and comes back", function()
        local game = start()
        game.set("look_zygor", false)
        untouched(game)
        game.set("look_zygor", true)
        dressed(game)
        assert.equals(1, #game.zygor.handlers.SKIN_UPDATED)
        clean(game)
    end)

    it("with its switch off from the start there is nothing of ours", function()
        local game = start({ saved = { look_zygor = false, dock = false } })
        untouched(game)
        assert.equals(0, game.zygor.draws)
        assert.is_nil(next(game.zygor.handlers))
        assert.equals(0, #(game.session.world.tickers or {}))
        assert.equals(0, #game.session.world.hooks)
        assert.equals(0, game.ownFrames)
        clean(game)
    end)

    it("keeps the font on the step number when Zygor gives it its own again", function()
        local game = start({ saved = { dock = false } })
        local fake = game.zygor
        fake.size(380, function() end)
        assert.equals(OURS, numberFont(game)) -- at once: nobody sees the other font
        assert.equals(2, fake.draws)
        assert.equals(1, #game.session.world.hooks)
        game.set("look_zygor", false)
        fake.size(320, function() end)
        assert.equals(Zygor.OWN_FONT, numberFont(game))
        game.set("look_zygor", true)
        assert.equals(1, #game.session.world.hooks)
        clean(game)
    end)

    it("draws Zygor once for each change", function()
        local game = start()
        local draws, own = 0, game.zygor.controls.Toolbar.Show
        game.zygor.controls.Toolbar.Show = function(...)
            draws = draws + 1
            return own(...)
        end
        game.set("look_zygor", false)
        assert.equals(2, game.zygor.draws)
        assert.is_true(draws <= 3) -- the skin, the steps, the state: each shows it once
        clean(game)
    end)

    it("leaves out a color that this Zygor does not have", function()
        local game = start({ zygor = { asleep = true } })
        game.zygor.style.Accent = nil
        game.zygor.style.ScrollBarColor = "gray"
        game.zygor.start()
        game.zygor.frame.ApplySkin = function() end -- the real one would stop at such a color
        game.second()
        local style = game.zygor.z.CurrentSkinStyle
        assert.is_nil(style.Accent)
        assert.equals("gray", style.ScrollBarColor)
        assert.are.same({ 0, 0, 0, 0 }, style.WindowBackdropColor)
        clean(game)
    end)

    it("keeps Zygor's fonts where DaylightUI's has no letters for the language", function()
        local game = start({
            zygor = { asleep = true },
            before = function(game)
                game.session.env.GetLocale = function()
                    return "koKR"
                end
            end,
        })
        game.zygor.start()
        game.second()
        assert.equals(Zygor.OWN_FONT, game.zygor.z.Font)
        assert.equals(Zygor.OWN_FONT, tabFont(game))
        assert.are.same({ 0, 0, 0, 0 }, game.zygor.drawn.WindowBackdropColor)
        clean(game)
    end)
end)

describe("a Zygor that comes late", function()
    it("is left alone until its window is made", function()
        local game = start({ zygor = { asleep = true } })
        game.second()
        assert.is_nil(next(game.zygor.handlers))
        assert.is_not_nil(game.page("Waiting for Zygor's window"))
        game.zygor.start()
        game.second()
        dressed(game)
        assert.is_nil(game.page("Waiting"))
        clean(game)
    end)

    it("is not looked for without end, and the page says so", function()
        local game = start({ zygor = { asleep = true } })
        for _ = 1, 300 do
            game.second()
        end
        assert.is_not_nil(game.page("has not come up"))
        game.zygor.start()
        game.second()
        untouched(game)
        game.set("look_zygor", false)
        game.set("look_zygor", true)
        dressed(game)
        clean(game)
    end)

    it("the switch off ends the look-out", function()
        local game = start({ zygor = { asleep = true } })
        game.set("look_zygor", false)
        game.zygor.start()
        game.second()
        untouched(game)
        assert.equals(0, game.zygor.draws)
        clean(game)
    end)

    it("may be loaded while playing", function()
        local game = start({ zygor = { away = true } })
        assert.is_false(game.shows("look_zygor"))
        assert.is_nil(game.page("Not tested yet"))
        game.zygor.arrive()
        assert.is_true(game.shows("look_zygor"))
        game.zygor.start()
        game.second()
        dressed(game)
        clean(game)
    end)
end)

describe("changes while the look is on", function()
    it("another style of the player's becomes the new ground, and comes back at the end", function()
        local game = start()
        game.zygor.pick(Zygor.style("midnight", 0.05))
        game.session:flush()
        dressed(game)
        assert.equals("midnight", game.zygor.drawn.id)
        assert.equals(3, game.zygor.draws) -- ours, theirs, ours
        game.set("look_zygor", false)
        untouched(game)
        clean(game)
    end)

    it("a style that came without a message is found at Zygor's next one", function()
        local game = start({ zygor = { silent = true } })
        game.zygor.pick(Zygor.style("stealth", 0.1))
        game.session:flush()
        assert.equals(game.zygor.style, game.zygor.z.CurrentSkinStyle)
        game.zygor.z:SendMessage("ZGV_FRAME_VISIBILITY", true)
        game.session:flush()
        dressed(game)
        clean(game)
    end)

    it("a new guide tab gets the font", function()
        local game = start()
        local text = game.zygor.addTab()
        game.zygor.guide("Westfall")
        game.session:flush()
        assert.equals(OURS, tabFont(game, 2))
        assert.equals(1, game.zygor.draws)
        game.set("look_zygor", false)
        assert.equals(Zygor.OWN_FONT, (text:GetFont()))
        clean(game)
    end)

    it("a new look in DaylightUI is followed, and nothing after the switch is off", function()
        local game = start()
        local api = game.dui.API
        api.Accent = function()
            return 0.1, 0.2, 0.3
        end
        api.Font = function()
            return "Fonts\\ARIALN.TTF"
        end
        game.dui.fake.fire("StyleChanged")
        game.session:flush()
        assert.equals(0.1, game.zygor.drawn.Accent[1])
        assert.equals("Fonts\\ARIALN.TTF", game.zygor.stepFont)
        assert.equals("Fonts\\ARIALN.TTF", tabFont(game))
        game.set("look_zygor", false)
        untouched(game)
        local draws = game.zygor.draws
        game.dui.fake.fire("StyleChanged")
        game.zygor.z:SendMessage("SKIN_UPDATED")
        game.session:flush()
        assert.equals(draws, game.zygor.draws)
        clean(game)
    end)
end)

describe("a fight", function()
    -- The game protects Zygor's window while a secure bar hangs on it. Drawing waits either way.
    for _, protected in ipairs({ false, true }) do
        local words = protected and "protected" or "free"
        it("lets the look wait, with the window " .. words, function()
            local game = start({ zygor = { asleep = true, protected = protected } })
            game.session:setCombat(true)
            game.zygor.start()
            game.second()
            untouched(game)
            assert.is_not_nil(game.page("Zygor's look changes when the fight ends"))
            game.session:setCombat(false)
            game.session:flush()
            dressed(game)
            assert.is_nil(game.page("the fight ends"))

            game.session:setCombat(true)
            game.set("look_zygor", false)
            dressed(game)
            assert.is_not_nil(game.page("This changes when it ends"))
            game.session:setCombat(false)
            game.session:flush()
            untouched(game)
            clean(game)
        end)
    end

    it("lets Zygor draw its own steps and numbers as ever", function()
        local game = start()
        game.session:setCombat(true)
        for _, words in ipairs({ "Boars slain 1/8", "Boars slain 2/8" }) do
            game.zygor.goal(words)
            assert.is_true(game.zygor.sees(words))
        end
        game.session:flush()
        dressed(game)
        game.session:setCombat(false)
        clean(game)
    end)

    it("off and on again in one fight changes nothing for good", function()
        local game = start()
        game.session:setCombat(true)
        game.set("look_zygor", false)
        game.set("look_zygor", true)
        game.session:setCombat(false)
        game.session:flush()
        dressed(game)
        clean(game)
    end)
end)

describe("a Zygor we do not know", function()
    for _, name in ipairs({
        "SendMessage",
        "AddMessageHandler",
        "CurrentSkinStyle",
        "Frame.ApplySkin",
        "Frame.Border",
        "Frame.Controls",
    }) do
        it("is left alone without " .. name .. ", and the page says so", function()
            local game = start({ saved = { dock = false }, zygor = { without = { name } } })
            local z = game.zygor.z
            assert.is_nil(game.page("not the one we know"))
            for _ = 1, 10 do
                game.second()
            end
            assert.is_not_nil(game.page("not the one we know"))
            assert.equals(0, game.zygor.draws)
            assert.is_nil(next(game.zygor.handlers))
            assert.equals(Zygor.OWN_FONT, z.Font)
            assert.is_true(not z.CurrentSkinStyle or z.CurrentSkinStyle == game.zygor.style)
            clean(game)
        end)
    end

    it("is left alone without its global", function()
        local game = start({
            zygor = { asleep = true },
            before = function(game)
                game.session.env.ZygorGuidesViewer, game.session.env.ZGV = nil, nil
            end,
        })
        for _ = 1, 10 do
            game.second()
        end
        assert.is_not_nil(game.page("not the one we know"))
        clean(game)
    end)

    it("may get its parts one after another while it starts", function()
        local game = start({ zygor = { without = { "Frame.Border" } } })
        local frame = game.zygor.frame
        game.second()
        frame.Border = game.zygor.controls.Toolbar:GetParent()
        game.second()
        dressed(game)
        clean(game)
    end)

    it("still gets its look when only the step number and the tabs are elsewhere", function()
        local game = start({ zygor = { asleep = true } })
        game.zygor.start()
        game.zygor.z.Tabs = nil
        game.zygor.frame.Controls.StepNum = false
        game.second()
        assert.equals(OURS, game.zygor.stepFont)
        clean(game)
    end)
end)

describe("an error", function()
    it("is reported once, stops this look only and puts Zygor back", function()
        local game = start({ polestar = {}, char = { guide = "zygor" }, zygor = { asleep = true } })
        game.zygor.start()
        game.zygor.failDraw = true
        game.second()
        assert.equals(1, #game.session:errors())
        game.zygor.failDraw = false
        untouched(game)
        assert.is_not_nil(game.page("switched the look of Zygor Guides off"))
        game.zygor.z:SendMessage("SKIN_UPDATED")
        game.session:flush()
        untouched(game)
    end)

    it("of a late kind in a fight: Zygor gets its own look back after the fight", function()
        local game = start()
        game.session:setCombat(true)
        game.zygor.z.Tabs.Pool[2] = {
            Text = {
                GetFont = function()
                    error("no font", 0)
                end,
                SetFont = function() end,
            },
        }
        game.zygor.z:SendMessage("ZGV_GUIDE_LOADED")
        game.session:flush()
        assert.equals(1, #game.session:errors())
        game.zygor.z.Tabs.Pool[2] = nil
        game.session:setCombat(false)
        game.session:flush()
        untouched(game)
    end)
end)

describe("the page", function()
    it("says that Zygor was not tested, and has the switch for the tabs", function()
        local game = start()
        assert.is_not_nil(game.page("Not tested yet"))
        assert.is_nil(game.page())
        assert.is_true(game.shows("dock"))
        clean(game)
    end)

    it("leaves Zygor alone while Polestar is the guide, and dresses it when picked", function()
        local game = start({ polestar = {}, char = { guide = "polestar" } })
        untouched(game)
        assert.equals("guide", game.ns.Dock.State().shown)
        game.pick("zygor")
        dressed(game)
        assert.is_true(game.ns.Dock.State().on)
        game.pick("polestar")
        untouched(game)
        clean(game)
    end)
end)

describe("the tabs on Zygor's window", function()
    local PARTS = { "Toolbar", "Scroll", "ProgressBar" }

    local function open(tab, zygor)
        return start({ char = { tab = tab }, saved = { look_zygor = false }, zygor = zygor })
    end
    local function tabOf(game)
        return game.ns.Dock.State().shown
    end
    -- What the player sees of the guide: nothing, and Zygor's window and its two bars as ever.
    local function onQuests(game)
        local fake = game.zygor
        assert.equals("quests", tabOf(game))
        for _, name in ipairs(PARTS) do
            assert.is_false(fake.controls[name]:IsShown())
        end
        assert.is_false(fake.flash:IsShown())
        assert.equals(0, fake.controls.DefaultStateButton:GetAlpha())
        assert.is_false(fake.controls.DefaultStateButton:IsMouseEnabled())
        assert.is_true(fake.frame:IsShown() and fake.frame:GetAlpha() == 1)
        assert.is_true(game.quests.tracker.view:IsShown())
    end
    local function onGuide(game)
        local fake = game.zygor
        assert.equals("guide", tabOf(game))
        for _, name in ipairs(PARTS) do
            assert.is_true(fake.controls[name]:IsShown())
        end
        assert.equals(1, fake.controls.DefaultStateButton:GetAlpha())
        assert.is_true(fake.controls.DefaultStateButton:IsMouseEnabled())
        assert.is_false(game.quests.tracker.view:IsShown())
    end
    local function listTop(game)
        local point, _, _, _, y = game.quests.tracker.holder:GetPoint(1)
        assert.equals("TOPRIGHT", point)
        return y
    end

    it("open Quests in place of the steps, under Zygor's own two bars, and give all back", function()
        local game = start()
        local before = Boot.listState(game)
        onGuide(game)
        game.click("quests")
        onQuests(game)
        assert.is_true(game.zygor.controls.TabContainer:IsShown())
        assert.equals(640 - Zygor.BARS - 8, listTop(game)) -- 8 is our padding
        game.click("guide")
        onGuide(game)
        assert.are.same(before.points, Boot.listState(game).points)
        clean(game)
    end)

    it("hide a blink that has begun, and lay DaylightUI's panel under a list that is higher than the window", function()
        local game = open("guide")
        game.zygor.blink()
        assert.is_true(game.zygor.flash:IsShown())
        game.click("quests")
        onQuests(game)
        local panel
        for _, skin in ipairs(game.dui.fake.skins) do
            if skin.frame:GetParent() == game.zygor.frame and skin.frame ~= game.ns.Tabs.Row() then
                panel = skin.frame
            end
        end
        assert.is_true(panel:IsShown())
        local quests = {}
        for i = 1, 6 do
            quests[i] = { id = i, state = "active", objs = { { text = "0/8", done = false } } }
        end
        game.quests.setQuests(quests)
        game.session:flush()
        game.zygor.height = 80
        game.zygor.redraw()
        assert.equals(8 + game.quests.tracker.contentHeight + 8, panel:GetHeight()) -- the list and our padding
        assert.is_true(panel:GetHeight() > 80 - Zygor.BARS)
        clean(game)
    end)

    it("leave no trace when they are turned off", function()
        local plain = open("guide")
        plain.set("dock", false)
        local home = Boot.listState(plain)
        local game = open("quests")
        onQuests(game)
        game.set("dock", false)
        for _, name in ipairs(PARTS) do
            assert.is_true(game.zygor.controls[name]:IsShown())
        end
        assert.equals(1, game.zygor.controls.DefaultStateButton:GetAlpha())
        assert.is_true(game.zygor.controls.DefaultStateButton:IsMouseEnabled())
        assert.are.same(home, Boot.listState(game))
        game.zygor.step()
        game.zygor.blink()
        assert.is_true(game.zygor.flash:IsShown())
        untouched(game)
        clean(game)
    end)

    it("wait until Zygor has started, and stay away from it before", function()
        local game = start({ char = { tab = "quests" }, zygor = { asleep = true } })
        game.second()
        game.zygor.make() -- the window is there, but Zygor still starts
        game.second()
        assert.equals(0, #game.session.world.hooks)
        assert.is_nil(next(game.zygor.handlers))
        assert.is_true(game.zygor.unhooked())
        assert.is_nil(tabOf(game))
        game.zygor.start()
        game.second()
        onQuests(game)
        clean(game)
    end)

    it("stay through a step, a drawing, a blink, a size, a new style and a drag", function()
        local game = open("quests")
        local fake = game.zygor
        local function nothing() end
        for _, change in ipairs({
            function()
                fake.step()
            end,
            fake.redraw,
            fake.blink,
            function()
                fake.size(400, nothing)
            end,
            function()
                fake.pick(Zygor.style("stealth", 0.1))
            end,
            function()
                fake.drag(300, 700, nothing)
            end,
        }) do
            change()
            onQuests(game) -- before the next frame: nothing flickers
            game.session:flush()
            onQuests(game)
        end
        game.click("guide")
        onGuide(game)
        clean(game)
    end)

    it("follow a window that moves, also while the player drags or sizes it", function()
        local game = open("quests")
        local fake = game.zygor
        fake.place(300, 700)
        assert.equals(700 - Zygor.BARS - 8, listTop(game))
        local function frames()
            local row = game.ns.Tabs.Row()
            row:GetScript("OnUpdate")(row, 0.02)
        end
        fake.drag(300, 800, function()
            frames()
            assert.equals(800 - Zygor.BARS - 8, listTop(game))
        end)
        frames()
        assert.is_nil((game.ns.Tabs.Row():GetScript("OnUpdate")))
        local right = select(4, game.quests.tracker.holder:GetPoint(1))
        fake.size(420, function()
            frames()
            assert.equals(right + 100, (select(4, game.quests.tracker.holder:GetPoint(1))))
        end)
        frames()
        assert.is_nil((game.ns.Tabs.Row():GetScript("OnUpdate")))
        clean(game)
    end)

    it("place the list right on a window with a scale of its own", function()
        local game = open("quests", { scale = 1.25 })
        assert.equals(640 - (Zygor.BARS + 8) * 1.25, listTop(game))
        clean(game)
    end)

    it("hold the big button of a window without a guide out of sight, and never hide it", function()
        for _, state in ipairs({ "select", "loading" }) do
            local game = open("quests")
            game.zygor.state(state)
            onQuests(game)
            assert.is_true(game.zygor.controls.DefaultStateButton:IsShown())
            game.click("guide")
            assert.equals(1, game.zygor.controls.DefaultStateButton:GetAlpha())
            assert.is_true(game.zygor.controls.DefaultStateButton:IsMouseEnabled())
            assert.is_false(game.zygor.controls.Scroll:IsShown()) -- Zygor has no step to show
            clean(game)
        end
        local game = open("quests", { noGuide = true })
        onQuests(game)
        game.click("guide")
        assert.is_false(game.zygor.controls.Toolbar:IsShown())
        clean(game)
    end)

    it("come off a window in the middle of a new guide without an error", function()
        local game = open("quests")
        game.zygor.z.CurrentStep = nil -- so it is while Zygor loads one
        game.set("dock", false)
        clean(game)
    end)

    it("a new guide opens Guide without a click, and the player's own last tab stays", function()
        local game = open("quests")
        game.zygor.guide("Elwynn") -- the same one, loaded anew
        game.session:flush()
        onQuests(game)
        game.zygor.guide("Westfall")
        game.session:flush()
        onGuide(game)
        assert.equals("quests", game.ns.GetOwn("tab"))
        game.click("quests")
        game.zygor.guide("Westfall")
        game.session:flush()
        onQuests(game)
        clean(game)
    end)

    it("the question at a guide's end opens Guide once", function()
        local game = open("quests")
        local last = { words = "How was it?", score = true }
        game.zygor.step(last)
        assert.equals("guide", tabOf(game))
        assert.is_false(game.zygor.controls.ProgressBar:IsShown()) -- Zygor hides it for this
        assert.equals("quests", game.ns.GetOwn("tab"))
        game.click("quests")
        game.zygor.redraw()
        onQuests(game)
        clean(game)
    end)

    for ask, name in pairs({
        rate = "GuideRatingViewer",
        cancelled = "CancelledRatingFrame",
        next = "NoRatingFrame",
    }) do
        it("take what Zygor asks at a guide's end (" .. ask .. ") from under the quest list, clicks too", function()
            local game = open("quests")
            local ending = game.zygor.ending
            game.zygor.step({ words = "The end", score = true, ask = ask })
            game.session:flush()
            assert.equals("guide", tabOf(game))
            assert.is_true(ending.seen() and ending.takesClicks())
            local height = game.zygor.frame:GetHeight()
            game.click("quests")
            for _ = 1, 2 do
                onQuests(game)
                assert.is_false(ending.seen())
                assert.is_false(ending.takesClicks())
                assert.is_true(ending.frame(name):IsShown()) -- Zygor asks that for the window's height
                game.zygor.redraw()
                assert.equals(height, game.zygor.frame:GetHeight())
            end
            game.click("guide")
            assert.is_true(ending.seen() and ending.takesClicks())
            game.click("quests")
            game.set("dock", false)
            assert.is_true(ending.seen() and ending.takesClicks())
            clean(game)
        end)
    end

    it("let go of the keys when the player was typing about the guide", function()
        local game = open("guide")
        game.zygor.step({ score = true })
        game.zygor.ending.frame("GuideRatingViewer").box:SetFocus()
        game.click("quests")
        assert.is_nil(game.session.world.focus)
        clean(game)
    end)

    it("a guide that ends in a fight: nothing of it lies under Quests, and Guide opens after it", function()
        for _, protected in ipairs({ true, false }) do
            local game = open("quests", { protected = protected })
            local ending = game.zygor.ending
            game.session:setCombat(true)
            game.zygor.step({ score = true })
            game.session:flush()
            assert.equals("quests", tabOf(game))
            assert.is_false(ending.seen() or ending.takesClicks())
            game.session:setCombat(false)
            game.session:flush()
            assert.equals("guide", tabOf(game))
            assert.is_true(ending.seen() and ending.takesClicks())
            clean(game)
        end
    end)

    it("leave Zygor's own popup alone, also with faces that were on the window before", function()
        local game = open("guide")
        local ending = game.zygor.ending
        game.zygor.step({ score = true })
        game.click("quests")
        assert.is_false(ending.takesClicks())
        game.session:setCombat(true) -- so Quests stays
        game.zygor.step({ score = true, ask = "popup" })
        assert.equals("quests", tabOf(game))
        assert.is_true(ending.seen() and ending.takesClicks())
        assert.equals(0, ending.frame("ZygorPopupOn"):GetAlpha())
        game.session:setCombat(false)
        game.session:flush()
        assert.equals(1, ending.frame("ZygorPopupOn"):GetAlpha())
        clean(game)
    end)

    it("another step puts a dot on Guide, a drawing of the same one does not", function()
        local game = open("quests")
        game.zygor.redraw()
        game.zygor.z:SendMessage("ZGV_STEP_CHANGED", 1)
        assert.is_false(game.dot("guide"))
        game.zygor.step()
        assert.is_true(game.dot("guide"))
        clean(game)
    end)

    describe("on a window that is upside down", function()
        it("are not there, and the page says why", function()
            local game = open("quests", { resizeup = true })
            game.second()
            assert.is_nil(tabOf(game))
            assert.is_not_nil(game.page("flipped upside down"))
            assert.is_true(game.zygor.controls.Scroll:IsShown())
            clean(game)
        end)

        it("go and come when the player turns it, however late", function()
            local game = open("quests", { resizeup = true })
            for _ = 1, 301 do
                game.second()
            end
            game.zygor.flip(false)
            game.session:flush()
            onQuests(game)
            assert.is_nil(game.page("upside down"))
            game.zygor.flip(true)
            game.session:flush()
            assert.is_nil(tabOf(game))
            assert.is_true(game.zygor.controls.Scroll:IsShown())
            assert.is_not_nil(game.page("flipped upside down"))
            clean(game)
        end)

        it("still leave the look", function()
            local game = start({ zygor = { resizeup = true } })
            assert.equals(OURS, game.zygor.stepFont)
            assert.is_true(shell(game):IsShown())
            clean(game)
        end)
    end)

    describe("and Zygor's action bar", function()
        local function gap(game)
            local guide = game.ns.Guides.Get("zygor")
            return guide.tabs.Edges(guide.tabs.Find()).overGap
        end
        local function rowGap(game)
            for i = 1, game.ns.Tabs.Row():GetNumPoints() do
                local _, to, _, _, y = game.ns.Tabs.Row():GetPoint(i)
                if to == game.zygor.frame then
                    return y
                end
            end
        end

        it("leave room for the bar on the window's top edge, and only while it is there", function()
            local game = open("guide", { bar = "snapped" })
            assert.equals(45, gap(game))
            local with = rowGap(game)
            game.zygor.z.ActionBar:ToggleFrame()
            game.session:flush()
            assert.equals(0, gap(game))
            assert.equals(45, with - rowGap(game))
            game.zygor.z.ActionBar:ToggleFrame()
            game.session:flush()
            assert.equals(with, rowGap(game))
            game.zygor.bar.snapped = false
            game.zygor.z.ActionBar:SavePosition()
            game.session:flush()
            assert.equals(45, with - rowGap(game))
            clean(game)
        end)

        it("measure it on a window with another scale, and do not mind one that stands elsewhere", function()
            assert.equals(45 / 1.25, gap(open("guide", { bar = "snapped", scale = 1.25 })))
            assert.equals(0, gap(open("guide", { bar = "loose" })))
            assert.equals(0, gap(open("guide")))
        end)
    end)

    for _, protected in ipairs({ false, true }) do
        describe("in a fight, with the window " .. (protected and "protected" or "free"), function()
            it("keep Quests up through steps, and open Guide for a new guide only after it", function()
                local game = open("quests", { protected = protected })
                game.session:setCombat(true)
                game.zygor.step()
                onQuests(game)
                game.zygor.blink()
                onQuests(game)
                game.zygor.height = 330
                game.zygor.redraw()
                onQuests(game)
                game.zygor.guide("Westfall")
                game.session:flush()
                onQuests(game)
                assert.is_true(game.dot("guide"))
                game.session:setCombat(false)
                game.session:flush()
                onGuide(game)
                clean(game)
            end)
        end)
    end

    it("go home while Zygor hides its window, and fade with it", function()
        local game = open("quests")
        game.zygor.window("SetAlpha", 0.4)
        assert.equals(0.4, game.quests.tracker.holder:GetAlpha())
        game.zygor.window("SetAlpha", 1)
        game.zygor.window("Hide")
        game.session:flush()
        assert.is_nil(tabOf(game))
        game.zygor.window("Show")
        game.session:flush()
        onQuests(game)
        clean(game)
    end)

    for _, name in ipairs({
        "MasterFrame",
        "Frame.ShowSpecialState",
        "Frame.StartSizing",
        "Frame.ThinFlash",
        "Frame.Controls.TabContainer",
        "Frame.Controls.Toolbar",
        "Frame.Controls.Scroll",
        "Frame.Controls.ProgressBar",
        "Frame.Controls.DefaultStateButton",
    }) do
        it("stay away without " .. name .. ", and the page says so", function()
            local game = open("quests", { without = { name } })
            game.second()
            assert.is_nil(tabOf(game))
            assert.is_not_nil(game.page("not the one we know"))
            assert.equals(0, #game.session.world.hooks)
            clean(game)
        end)
    end

    it("set their hooks and handlers once, however often they are turned on", function()
        local game = open("quests", { bar = "snapped" })
        local hooks, handlers = #game.session.world.hooks, #game.zygor.handlers.ZGV_GUIDE_LOADED
        game.set("dock", false)
        game.set("dock", true)
        game.second()
        onQuests(game)
        assert.equals(hooks, #game.session.world.hooks)
        assert.equals(handlers, #game.zygor.handlers.ZGV_GUIDE_LOADED)
        clean(game)
    end)
end)
