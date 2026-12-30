-- Shortest Path Forever's adapter (Guides/ShortestPath.lua) against our strict fake of it. What only the game can show
-- is in docs/agents/in-game-test-run.md.
local Boot = dofile("tests/GuideTandem/boot.lua")
local Path = dofile("tests/stubs/shortestpath.lua")

local TWO = { { id = 7, state = "active" }, { id = 9, state = "active" } } -- the list is 100 high
local THREE = { TWO[1], TWO[2], { id = 11, state = "active" } }
local FONT = "Fonts\\FRIZQT__.TTF" -- DaylightUI's, in the fake
local TEXT, TITLE = { 0.9, 0.9, 0.9, 1 }, { 0.95, 0.9, 0.85, 1 }
local HOME = { "TOPLEFT", Path.HOME.x, Path.HOME.y }
-- Under the list, whose right edge is at 1900 and whose foot is at 680.
local BY_LIST = { "TOPLEFT", 1900 - 8 - Path.WIDTH, 680 - 12 }

-- opts: path = options of the fake, begun = false: it has not started yet. The rest is Boot's.
local function start(opts)
    opts = opts or {}
    if opts.polestar == nil then
        opts.polestar = false
    end
    opts.quests = opts.quests or { quests = TWO }
    opts.install = function(game)
        game.path = Path.install(game, opts.path)
    end
    local game = Boot.start(Harness, opts)
    if opts.begun ~= false then
        Path.begin(game)
    end
    return game
end

local function clean(game)
    assert.are.same({}, game.session:errors())
    assert.equals(0, game.path.foreignWrites)
end

local function round(at)
    return { at[1], math.floor(at[2] + 0.5), math.floor(at[3] + 0.5) }
end

local function stands(at, game, words)
    assert.are.same(at, round(game.path.at()), words)
end

local function colorOf(text)
    return { text:GetTextColor() }
end

local function shellOf(game)
    return game.ns.Paint.ShellOf(game.path.column)
end

-- The look of one text, to compare.
local function textLook(text)
    local file, size, flags = text:GetFont()
    return { file, size, flags, text:GetFontObject(), text:GetJustifyH(), text:GetJustifyV(), colorOf(text) }
end

local function lookOf(path)
    local header, line = path.section.Header, path.line("go")
    return {
        title = textLook(header.Text),
        block = textLook(path.section.block.HeaderText),
        line = textLook(line.Text),
        dash = textLook(line.Dash),
        art = header.Background:IsShown(),
        fold = { header.MinimizeButton.art:GetVertexColor() },
        foldGray = header.MinimizeButton.art:GetDesaturation(),
        thumb = path.section.scrollBar.Track.Thumb.Middle:GetDesaturation(),
    }
end

describe("Shortest Path Forever", function()
    it("is a companion with two switches, and never a guide", function()
        local game = start()
        assert.is_true(game.shows("look_spf"))
        assert.is_true(game.shows("place_spf"))
        assert.is_nil(game.ns.Guides.Current())
        assert.is_nil(game.question())
        assert.is_not_nil(game.page("Not tested yet"))
        assert.is_not_nil(game.page("No guide AddOn is running"))
        clean(game)
    end)

    it("is not there: no row, no hook, no frame", function()
        local game = Boot.start(Harness, { polestar = false })
        assert.is_false(game.shows("look_spf"))
        assert.is_false(game.shows("place_spf"))
        assert.equals(0, #game.session.world.hooks)
        assert.equals(0, game.ownFrames)
        assert.are.same({}, game.session:errors())
    end)

    it("costs nothing with both switches off", function()
        local game = start({ saved = { look_spf = false, place_spf = false } })
        assert.equals(0, #game.session.world.hooks)
        assert.equals(0, game.dui.fake.lookHooks(true))
        assert.equals(0, game.ownFrames)
        assert.is_nil(shellOf(game))
        stands(HOME, game)
        clean(game)
    end)

    it("comes late, and is found", function()
        local game = start({ begun = false })
        assert.is_not_nil(game.page("Waiting for Shortest Path Forever"))
        for _ = 1, 60 do
            game.second()
        end
        game.path.start()
        game.second()
        assert.equals(0, #game.session.world.hooks) -- not in the column yet: a hook now would be lost
        game.path.attach()
        game.second()
        stands(BY_LIST, game)
        assert.is_true(shellOf(game):IsShown())
        assert.is_nil(game.page("Waiting for"))
        clean(game)
    end)

    it("is found after a long fight, which does not count", function()
        local game = start({ begun = false })
        game.session:setCombat(true)
        game.path.start()
        game.path.attach()
        for _ = 1, 500 do
            game.second()
        end
        assert.is_not_nil(game.page("Waiting for Shortest Path Forever"))
        game.session:setCombat(false)
        game.session:flush()
        game.second()
        stands(BY_LIST, game)
        assert.is_true(shellOf(game):IsShown())
        clean(game)
    end)

    it("never shows its tracker: we stop looking, and say so", function()
        local game = start({ begun = false })
        for _ = 1, 130 do
            game.second()
        end
        assert.is_not_nil(game.page("has not shown its journey tracker"))
        Path.begin(game)
        assert.is_nil(shellOf(game))
        game.set("look_spf", false)
        game.set("look_spf", true)
        assert.is_true(shellOf(game):IsShown())
        clean(game)
    end)

    it("is another version: left alone, with a line", function()
        for _, name in ipairs({ "IsAttached", "IsAttachedToQuestTracker", "column.MarkDirty" }) do
            local game = start({ begun = false, path = { lacks = { name } } })
            game.path.start()
            game.second()
            assert.is_not_nil(game.page("is not the version we know"), name)
            assert.equals(0, #game.session.world.hooks)
            assert.are.same({}, game.session:errors())
        end
        local game = start({ path = { lacks = { "section.EndLayout" } }, begun = false })
        game.path.start()
        game.path.section.usedBlocks = nil
        game.path.host.IsAttached = function()
            return true
        end
        game.second()
        assert.is_not_nil(game.page("is not the version we know"))
        assert.is_nil(shellOf(game))
        assert.are.same({}, game.session:errors())
    end)

    it("stands in another AddOn's frame: both parts stay out", function()
        local game = start({ begun = false })
        game.path.start()
        game.path.column:SetParent(game.session.env.CreateFrame("Frame"))
        game.path.attach()
        game.second()
        stands(HOME, game)
        assert.is_nil(shellOf(game))
        assert.is_not_nil(game.page("into a frame of its own"))
        clean(game)
    end)
end)

describe("the place of Shortest Path Forever", function()
    it("is by the quest list without a guide, and goes with it", function()
        local game = start()
        stands(BY_LIST, game)
        game.quests.setQuests({ TWO[1] })
        game.session:flush()
        stands({ "TOPLEFT", BY_LIST[2], 730 - 12 }, game)
        game.quests.db.growUp = true -- the list's foot is at 620, its head at 670 then
        game.quests.tracker.Apply()
        game.session:flush()
        stands({ "BOTTOMLEFT", BY_LIST[2], 670 + 12 }, game)
        clean(game)
    end)

    it("is right at the end of the list's glide to another height, longer or shorter, locked or not", function()
        for _, locked in ipairs({ false, true }) do
            local game = start({ path = { locked = locked } })
            local view = game.quests.tracker.view
            for _, case in ipairs({ { THREE, 150 }, { { TWO[1] }, 50 }, { TWO, 100 } }) do
                game.quests.setQuests(case[1])
                assert.are_not.equal(case[2], view:GetHeight()) -- it is still on its way
                game.session:flush()
                assert.equals(case[2], view:GetHeight())
                stands({ "TOPLEFT", BY_LIST[2], 780 - case[2] - 12 }, game, tostring(locked))
            end
            clean(game)
        end
    end)

    it("is right at the end of that glide when the list was made after us", function()
        local game = start({ quests = { quests = TWO, off = true } })
        stands(HOME, game)
        game.quests.wanted = true
        game.quests.tracker.Follow()
        Path.measureList(game)
        game.session:flush()
        stands(BY_LIST, game)
        game.quests.setQuests(THREE)
        game.session:flush()
        stands({ "TOPLEFT", BY_LIST[2], 630 - 12 }, game)
        clean(game)
    end)

    it("is by the free edge of the guide's window, on both tabs, and moves with it", function()
        local game = start({ polestar = {} })
        local frame = game.frame
        local function under()
            local _, edge, distance = game.ns.Dock.Stand()
            assert.equals("BOTTOM", edge)
            local left = frame:GetLeft() + frame:GetRight() > 1920 and frame:GetRight() - 8 - Path.WIDTH
                or frame:GetLeft() + 8
            return { "TOPLEFT", math.floor(left + 0.5), math.floor(frame:GetBottom() - distance - 12 + 0.5) }
        end
        stands(under(), game)
        game.click("quests")
        stands(under(), game)
        game.click("guide")
        game.polestar.Set("ui.pos", { 100, 700 })
        game.session:flush()
        stands(under(), game)
        assert.equals(108, game.path.at()[2]) -- on the left half of the screen: in line with the left edge
        game.polestar.Set("ui.growUp", true) -- our row goes under the window
        game.session:flush()
        assert.equals("TOP", (select(2, game.ns.Dock.Stand())))
        assert.equals("BOTTOMLEFT", game.path.at()[1])
        assert.is_true(game.path.at()[3] >= frame:GetTop() + 12)
        clean(game)
    end)

    it("goes to the list while the window is hidden, and home without either", function()
        local game = start({ polestar = {} })
        local by = round(game.path.at())
        game.polestar.fake.hide(true)
        game.session:flush()
        assert.are_not.same(by, round(game.path.at()))
        assert.are_not.same(HOME, round(game.path.at()))
        game.polestar.fake.hide(false)
        game.session:flush()
        stands(by, game)
        game = start()
        game.quests.tracker.instanceAway = true
        game.quests.tracker.Follow()
        game.session:flush()
        stands(HOME, game)
        game.quests.tracker.instanceAway = nil
        game.quests.tracker.Follow()
        game.session:flush()
        stands(BY_LIST, game)
        clean(game)
    end)

    it("is beside the list where there is no room under it, clear of its item buttons", function()
        local rows = {}
        for i = 1, 60 do
            rows[i] = { "row" .. i, "Walk", "Normal" }
        end
        local game = start({ path = { rows = rows } })
        -- The list is at 1674, its buttons reach 34 further left. The column is as high as the list's head at most.
        local height = game.path.column:GetHeight()
        assert.is_true(height > 668)
        stands({ "TOPLEFT", 1674 - 12 - 34 - Path.WIDTH, math.floor(math.max(780, height) + 0.5) }, game)
        game.path.show({ { "go", "Go", "Normal" } })
        stands(BY_LIST, game)
        clean(game)
    end)

    it("counts in the column's own scale", function()
        local game = start({ path = { scale = 0.5 } })
        stands({ "TOPLEFT", 1900 * 2 - 8 - Path.WIDTH, 680 * 2 - 12 }, game)
        clean(game)
    end)

    it("comes back at once after each layout, without one more", function()
        local game = start()
        local layouts = game.path.layouts
        for i = 1, 5 do
            game.path.show({ { "go", "Go " .. i, "Normal" } })
            stands(BY_LIST, game)
        end
        assert.equals(layouts + 5, game.path.layouts)
        game.path.column:ClearAllPoints()
        game.path.column:SetPoint("TOPLEFT", game.session.env.UIParent, "BOTTOMLEFT", 1, 900)
        stands(BY_LIST, game) -- in the same frame, so nothing jumps
        clean(game)
    end)

    it("is the player's after a drag or another choice, until they bring it back", function()
        local game = start({ path = { away = { 50, -60 } } })
        stands({ "TOPLEFT", 50, -60 }, game)
        assert.is_not_nil(game.page("You put the journey somewhere else"))
        game.path.pick("under")
        stands(BY_LIST, game)
        assert.is_nil(game.page("You put the journey somewhere else"))
        game.path.drag(70, -80)
        stands({ "TOPLEFT", 70, -80 }, game)
        assert.is_not_nil(game.page("You put the journey somewhere else"))
        game.quests.setQuests({ TWO[1] })
        game.session:flush()
        stands({ "TOPLEFT", 70, -80 }, game)
        game.path.pick("left")
        stands({ "TOPRIGHT", 300, 900 }, game)
        game.set("place_spf", false)
        stands({ "TOPRIGHT", 300, 900 }, game)
        clean(game)
    end)

    it("does not take the column out of the player's hand", function()
        local game = start()
        game.path.drags()
        game.path.held(300, -300)
        game.quests.setQuests({ TWO[1] })
        game.path.show({ { "go", "Go", "Normal" }, { "on", "On", "Normal" } })
        stands({ "TOPLEFT", 300, -300 }, game)
        game.path.drops()
        stands({ "TOPLEFT", 300, -300 }, game)
        clean(game)
    end)

    it("is its own again when the switch goes off, locked too", function()
        for _, locked in ipairs({ false, true }) do
            local game = start({ path = { locked = locked } })
            stands(BY_LIST, game)
            game.path.show({ { "go", "Go on", "Normal" } })
            stands(BY_LIST, game)
            game.set("place_spf", false)
            stands(HOME, game, tostring(locked))
            game.path.show({ { "go", "Go on", "Normal" }, { "b", "Go", "Normal" } })
            stands(HOME, game)
            assert.is_true(shellOf(game):IsShown())
            game.set("place_spf", true)
            stands(BY_LIST, game)
            clean(game)
        end
    end)

    it("is right when a locked column grows, over the list and beside it", function()
        local game = start({ path = { locked = true } })
        game.quests.db.growUp = true
        game.quests.tracker.Apply()
        game.session:flush()
        assert.equals("BOTTOMLEFT", game.path.at()[1])
        game.path.show({ { "go", "Go", "Normal" }, { "b", "Go", "Normal" } }) -- it asks for the place it has
        stands({ "BOTTOMLEFT", BY_LIST[2], 720 + 12 }, game)
        game.set("place_spf", false)
        stands(HOME, game)
        game = start({ path = { locked = true } })
        local rows = {}
        for i = 1, 60 do
            rows[i] = { "row" .. i, "Walk", "Normal" }
        end
        game.path.show(rows) -- and now it asks for nothing
        assert.equals(1674 - 12 - 34 - Path.WIDTH, game.path.at()[2])
        clean(game)
    end)

    it("does not change in a fight, and is right after it", function()
        local game = start({ polestar = {} })
        local before = round(game.path.at())
        game.session:setCombat(true)
        game.polestar.Set("ui.pos", { 100, 700 })
        game.session:flush()
        game.session:fire("UI_SCALE_CHANGED")
        game.session:flush()
        stands(before, game)
        game.set("place_spf", false)
        stands(before, game)
        game.set("place_spf", true)
        game.session:setCombat(false)
        game.session:flush()
        assert.equals(108, game.path.at()[2])
        clean(game)
    end)
end)

describe("the look of Shortest Path Forever", function()
    it("is DaylightUI's: shell, font, colors", function()
        local game =
            start({ path = { rows = { { "go", "Go", "Normal" }, { "late", "Late", { r = 1, g = 0, b = 0 } } } } })
        local path = game.path
        local shell, header = shellOf(game), path.section.Header
        assert.equals(16 + 14 + 14 + 14 + 10, path.column:GetHeight()) -- measured in the new font
        assert.equals(path.column, shell:GetParent())
        assert.is_true(shell:GetFrameLevel() < path.column:GetFrameLevel())
        assert.is_false(shell:IsMouseEnabled())
        assert.are.same({ FONT, 15 }, { header.Text:GetFont(), (select(2, header.Text:GetFont())) })
        assert.equals(FONT, (path.line("go").Text:GetFont()))
        assert.equals(13, (select(2, path.line("go").Text:GetFont())))
        assert.are.same(TITLE, colorOf(path.section.block.HeaderText))
        assert.are.same(TEXT, colorOf(path.line("go").Text))
        assert.are.same({ 1, 0, 0, 1 }, colorOf(path.line("late").Text)) -- a warning stays one
        assert.equals(FONT, (path.line("late").Text:GetFont()))
        assert.is_false(header.Background:IsShown())
        assert.equals(1, header.MinimizeButton.art:GetDesaturation())
        assert.are.same({ 0.8, 0.7, 0.6, 0.6 }, { header.MinimizeButton.art:GetVertexColor() })
        clean(game)
    end)

    it("goes away without a trace", function()
        local plain = lookOf(start({ saved = { look_spf = false } }).path)
        -- The fonts are other tables in each game, so they are compared by their role.
        local game = start()
        local path = game.path
        local roles = { [path.headerFont] = "header", [path.lineFont] = "line" }
        assert.are_not.same(plain.line[1], lookOf(path).line[1])
        game.set("look_spf", false)
        local now = lookOf(path)
        for _, name in ipairs({ "title", "block", "line", "dash" }) do
            assert.equals(name == "title" and "header" or "line", roles[now[name][4]])
            plain[name][4], now[name][4] = nil, nil
        end
        assert.are.same(plain, now)
        assert.is_false(shellOf(game):IsShown())
        stands(BY_LIST, game) -- the place is another switch
        path.show({ { "go", "Go", "Normal" }, { "new", "New", "Normal" } })
        assert.equals(Path.OWN_FONT, (path.line("new").Text:GetFont()))
        game.dui.fake.fire("StyleChanged")
        game.session:flush()
        assert.is_false(shellOf(game):IsShown())
        clean(game)
    end)

    it("is on new lines too, and between two layouts", function()
        local game = start()
        local path = game.path
        path.show({ { "go", "Go", "Normal" }, { "new", "New", "Normal" } })
        assert.equals(FONT, (path.line("new").Text:GetFont()))
        assert.are.same(TEXT, colorOf(path.line("new").Text))
        path.tick("new", "Hurry", { r = 1, g = 0, b = 0 })
        assert.are.same({ 1, 0, 0, 1 }, colorOf(path.line("new").Text))
        path.tick("new", "Walk", "Normal")
        assert.are.same(TEXT, colorOf(path.line("new").Text))
        path.hover(true)
        path.tick("new", "Walk 2", "Normal")
        assert.are.same({ 1, 1, 1, 1 }, colorOf(path.line("new").Text))
        path.hover(false)
        path.tick("new", "Walk 3", "Normal")
        assert.are.same(TEXT, colorOf(path.line("new").Text))
        game.set("look_spf", false)
        path.tick("new", "Walk 4", { r = 1, g = 0, b = 0 })
        path.tick("new", "Walk 5", "Normal")
        assert.are.same({ 0.8, 0.8, 0.8, 1 }, colorOf(path.line("new").Text))
        clean(game)
    end)

    it("leaves a text that goes to another AddOn's section", function()
        local game = start()
        local path = game.path
        local block, line = path.section.block, path.line("go")
        path.show({})
        path.other({ { "herb", "Peacebloom", "Normal" } })
        assert.equals(block, path.second.block)
        assert.equals(line, path.second.block.usedLines.herb)
        assert.equals(Path.OWN_FONT, (line.Text:GetFont()))
        assert.are.same({ 0.8, 0.8, 0.8, 1 }, colorOf(line.Text))
        assert.equals(Path.OWN_FONT, (path.second.Header.Text:GetFont()))
        clean(game)
    end)

    it("asks for one layout when its font changes heights, never without an end", function()
        local game = start({ path = { readable = false } })
        local path = game.path
        assert.equals(12, (select(2, path.line("go").Text:GetFont())))
        assert.equals(FONT, (path.line("go").Text:GetFont()))
        assert.equals(14, (select(2, path.section.Header.Text:GetFont())))
        assert.equals(15 + 13 + 13 + 10, path.column:GetHeight()) -- measured in the new sizes
        local layouts = path.layouts
        assert.is_true(layouts < 6)
        for _ = 1, 5 do
            path.show({ { "go", "Go", "Normal" } })
        end
        assert.equals(layouts + 5, path.layouts)
        clean(game)
    end)

    it("gives in when something else puts the font back each time", function()
        local game = start({ path = { stubborn = true } })
        assert.is_true(game.path.layouts < 10)
        assert.equals(FONT, (game.path.line("go").Text:GetFont()))
        clean(game)
    end)

    it("follows a change of DaylightUI's look", function()
        local game = start()
        game.dui.API.Font = function()
            return "Fonts\\Other.ttf"
        end
        game.dui.API.Colors = function()
            return { TITLE = { 1, 0, 1 }, TEXT = { 0, 1, 1 }, LABEL = { 0, 0, 1 } }
        end
        game.dui.fake.fire("StyleChanged")
        game.session:flush()
        local text = game.path.line("go").Text
        assert.equals("Fonts\\Other.ttf", (text:GetFont()))
        assert.are.same({ 0, 1, 1, 1 }, colorOf(text))
        game.set("look_spf", false)
        assert.equals(Path.OWN_FONT, (text:GetFont()))
        assert.are.same({ 0.8, 0.8, 0.8, 1 }, colorOf(text))
        clean(game)
    end)

    it("keeps the game's letters where DaylightUI's font has none", function()
        local game = start({
            before = function(game)
                game.session.world.locale = "koKR"
            end,
        })
        assert.equals(Path.OWN_FONT, (game.path.line("go").Text:GetFont()))
        assert.are.same(TEXT, colorOf(game.path.line("go").Text))
        clean(game)
    end)

    it("follows a change of DaylightUI's look in a fight after it", function()
        local game = start()
        game.session:setCombat(true)
        game.dui.API.Font = function()
            return "Fonts\\Other.ttf"
        end
        game.dui.fake.fire("StyleChanged")
        game.session:flush()
        assert.equals(FONT, (game.path.line("go").Text:GetFont()))
        game.session:setCombat(false)
        game.session:flush()
        assert.equals("Fonts\\Other.ttf", (game.path.line("go").Text:GetFont()))
        clean(game)
    end)

    it("waits for the end of a fight, on and off", function()
        local game = start({ saved = { look_spf = false } })
        game.session:setCombat(true)
        game.set("look_spf", true)
        assert.is_nil(shellOf(game))
        game.session:setCombat(false)
        game.session:flush()
        assert.is_true(shellOf(game):IsShown())
        game.session:setCombat(true)
        game.set("look_spf", false)
        assert.is_true(shellOf(game):IsShown())
        game.session:setCombat(false)
        game.session:flush()
        assert.is_false(shellOf(game):IsShown())
        clean(game)
    end)
end)

describe("an error with Shortest Path Forever", function()
    it("in its place leaves the look on", function()
        local game = start()
        game.path.host.IsAttachedToQuestTracker = function()
            error("no answer", 0)
        end
        game.path.show({ { "go", "Go", "Normal" } })
        assert.are.same({ "no answer" }, game.session:errors())
        assert.is_not_nil(game.page("the place of Shortest Path Forever"))
        assert.is_true(shellOf(game):IsShown())
        assert.equals(FONT, (game.path.line("go").Text:GetFont()))
    end)

    it("in its look leaves the place on, and takes the look away", function()
        local game = start()
        game.ns.API.Accent = function()
            error("no accent", 0)
        end
        game.path.show({ { "go", "Go", "Normal" } })
        assert.are.same({ "no accent" }, game.session:errors())
        assert.is_false(shellOf(game):IsShown())
        assert.equals(Path.OWN_FONT, (game.path.line("go").Text:GetFont()))
        stands(BY_LIST, game)
        game.quests.setQuests({ TWO[1] })
        game.session:flush()
        assert.equals(730 - 12, game.path.at()[3])
    end)
end)

describe("another AddOn that dresses Shortest Path Forever", function()
    it("has it alone", function()
        local game = start({
            saved = {},
            before = function(game)
                game.session.world.loaded.DaylightSPF = true
            end,
        })
        assert.equals(0, #game.session.world.hooks)
        assert.is_nil(shellOf(game))
        stands(HOME, game)
        clean(game)
    end)
end)

describe("who shows the way", function()
    -- The row, found by its words: it is no setting of ours, so it has no key.
    local function row(game)
        for _, group in ipairs(game.dui.fake.modules[Boot.ADDON].options.pages[2].groups) do
            for _, item in ipairs(group.items) do
                if item.label == "Who shows the way" and not item.hidden(game.ns.Get) then
                    return item
                end
            end
        end
    end
    local function both(handoff, more)
        local opts = { polestar = { handoff = handoff } }
        for key, value in pairs(more or {}) do
            opts[key] = value
        end
        return start(opts)
    end

    it("is Polestar's own setting, written by the player's click alone", function()
        local game = both({})
        local stored = game.polestar.fake.stored
        assert.equals("polestar", row(game).get())
        assert.is_nil(stored["nav.spfHandoff"])
        row(game).set("spf")
        assert.is_true(stored["nav.spfHandoff"])
        assert.equals("spf", row(game).get())
        row(game).set("polestar")
        assert.is_nil(stored["nav.spfHandoff"])
        assert.is_false(row(game).set("nobody"))
        clean(game)
    end)

    it("shows what the player set in Polestar", function()
        local game = both({}, { settings = { ["nav.spfHandoff"] = true } })
        assert.equals("spf", row(game).get())
    end)

    it("waits for the end of a fight, and the last click counts", function()
        local game = both({})
        game.session:setCombat(true)
        row(game).set("polestar")
        row(game).set("spf")
        assert.is_nil(game.polestar.fake.stored["nav.spfHandoff"])
        assert.equals("spf", row(game).get())
        assert.is_not_nil(game.page("You are in a fight"))
        game.session:setCombat(false)
        assert.is_true(game.polestar.fake.stored["nav.spfHandoff"])
        assert.is_nil(game.page("You are in a fight"))
        clean(game)
    end)

    it("says why Polestar is quiet while the other one runs a journey of its own", function()
        local handoff = {}
        local game = both(handoff)
        assert.is_nil(game.page("Type /path clear"))
        handoff.yielding = true
        assert.is_not_nil(game.page("Type /path clear"))
    end)

    it("is there only with both of them, and with Polestar as the guide", function()
        assert.is_nil(row(both({ away = true })))
        assert.is_nil(row(both(nil))) -- a Polestar without the hand-off
        assert.is_nil(row(start()))
        assert.is_nil(row(Boot.start(Harness, { polestar = { handoff = {} } })))
    end)
end)
