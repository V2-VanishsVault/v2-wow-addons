-- The quest list as a tab of Polestar's window (Dock.lua, Tabs.lua, List.lua, Guides/Polestar.lua).
local Boot = dofile("tests/GuideTandem/boot.lua")

local TWO = {
    { id = 7, state = "active", objs = { { text = "0/8 Boars", done = false } } },
    { id = 9, state = "active", objs = {} },
}

-- A kill has counted for the first quest.
local function moved()
    return {
        { id = 7, state = "active", objs = { { text = "1/8 Boars", done = false } } },
        TWO[2],
    }
end

local function start(opts)
    opts = opts or {}
    if opts.quests == nil then
        opts.quests = { quests = TWO }
    end
    return Boot.start(Harness, opts)
end

local function state(game)
    return game.ns.Dock.State()
end

local function parts(game)
    return game.polestar.UI.GuideFrame.parts
end

local function clean(game)
    assert.are.same({}, game.session:errors())
    assert.is_nil(game.quests.fake and game.quests.fake.complaint())
end

-- How everything is while our tabs are off, from a game of its own.
local function untouched(opts)
    opts = opts or {}
    local copy = {}
    for key, value in pairs(opts) do
        copy[key] = value
    end
    copy.saved = { dock = false }
    return Boot.listState(start(copy))
end

describe("the tabs", function()
    it("start on Guide: the guide is whole, the list is put away, the row shows both tabs", function()
        local game = start()
        assert.are.same(
            { on = true, held = true, placed = true, shown = "guide", locked = false, dots = {} },
            state(game)
        )
        assert.is_true(parts(game).view:IsShown())
        assert.is_true(parts(game).foot:IsShown())
        assert.is_false(game.quests.tracker.view:IsShown())
        assert.equals("Guide", game.words("guide"))
        assert.equals("Quests (2)", game.words("quests"))
        assert.is_true(game.button("guide").picked)
        assert.is_nil(game.button("quests").picked)
        clean(game)
    end)

    it("Quests shows the list in the guide's place, as wide as the window", function()
        local game = start()
        game.click("quests")
        assert.equals("quests", state(game).shown)
        assert.is_false(parts(game).view:IsShown())
        assert.is_false(parts(game).foot:IsShown())
        assert.is_true(parts(game).strip:IsShown())
        assert.is_true(game.quests.tracker.view:IsShown())
        assert.equals(340 - 10 - 14, game.quests.db.width)
        assert.is_false(game.quests.db.matchMap)
        -- strip 28 + navigator 34 + list 2 x 50 + 8 over and 8 under it
        assert.equals(178, game.frame:GetHeight())
        local holder = game.quests.tracker.holder
        local point, to, toPoint, x, y = holder:GetPoint(1)
        assert.are.same({ "TOPRIGHT", "BOTTOMLEFT" }, { point, toPoint })
        assert.equals(game.session.env.UIParent, to)
        assert.equals(1500 + 340 - 14, x)
        assert.equals(840 - 62 - 8, y)
        assert.equals("MEDIUM", holder:GetFrameStrata())
        assert.is_true(holder:GetFrameLevel() > game.frame:GetFrameLevel())
        clean(game)
    end)

    it("never gives the list another parent, nor hides it from DaylightUI's own check", function()
        local game = start()
        for _, tab in ipairs({ "quests", "guide" }) do
            game.click(tab)
            assert.equals(game.session.env.UIParent, game.quests.tracker.holder:GetParent())
            assert.is_nil(game.quests.complaint())
        end
    end)

    it("Guide brings the guide back at its height", function()
        local game = start()
        local height = game.frame:GetHeight()
        game.click("quests")
        game.click("guide")
        assert.equals(height, game.frame:GetHeight())
        assert.is_true(parts(game).view:IsShown())
        assert.is_true(parts(game).foot:IsShown())
        assert.is_false(game.quests.tracker.view:IsShown())
        clean(game)
    end)

    it("a click on a guide in Polestar's strip opens Guide, another mouse button does not", function()
        local game = start()
        game.click("quests")
        local tab = game.polestar.fake.guideTabs[1]
        game.session:script(tab, "OnClick", "RightButton")
        assert.equals("quests", state(game).shown)
        game.session:script(tab, "OnClick", "LeftButton")
        assert.equals("guide", state(game).shown)
    end)

    it("a click on a guide opens Guide in each of Polestar's tab styles, also on the one that is open", function()
        for style, name in pairs({ edge = "edge", strip = "side", stripRight = "side" }) do
            local game = start({ settings = { ["guideWindow.tabStyle"] = style } })
            game.click("quests")
            local first = game.polestar.UI.GuideFrame.TabStyleFrames()[name].tabs[1]
            game.session:script(first, "OnClick", "RightButton")
            assert.equals("quests", state(game).shown)
            game.session:script(first, "OnClick", "LeftButton")
            assert.equals("guide", state(game).shown, style)
            -- A guide opened later brings a button without a layout.
            game.polestar.Engine.OpenTab("another", false)
            game.polestar.UI.GuideFrame.RenderTabStyle()
            game.click("quests")
            game.polestar.fake.active = 2
            local second = game.polestar.UI.GuideFrame.TabStyleFrames()[name].tabs[2]
            game.session:script(second, "OnClick", "LeftButton")
            assert.equals("guide", state(game).shown, style)
            clean(game)
        end
    end)

    it("a guide picked in a menu or the guide list opens Guide, one opened behind does not", function()
        local game = start({ settings = { ["guideWindow.tabStyle"] = "switcher" } })
        game.click("quests")
        game.polestar.Engine.OpenTab("another", false)
        assert.equals("quests", state(game).shown)
        game.polestar.Engine.SelectTab(2)
        assert.equals("guide", state(game).shown)
        game.click("quests")
        game.polestar.Engine.OpenTab("one more")
        assert.equals("guide", state(game).shown)
        game.set("dock", false)
        game.polestar.Engine.SelectTab(1)
        assert.is_false(state(game).placed)
        clean(game)
    end)

    it("remember the last one for this character", function()
        local game = start()
        game.click("quests")
        local char = game.session.env[Boot.ADDON .. "CharDB"]
        assert.are.same({ tab = "quests" }, char)
        assert.equals("quests", state(start({ char = char })).shown)
        assert.equals("guide", state(start({ char = "broken" })).shown)
    end)

    it("keep the buttons All and This zone away from the guide", function()
        local game = start()
        local tracker = game.quests.tracker
        tracker.view._mouseOver = true
        tracker.Hovered()
        assert.is_false(tracker.controls:IsShown())
        game.click("quests")
        tracker.Hovered()
        assert.is_true(tracker.controls:IsShown())
        game.click("guide")
        assert.is_false(tracker.controls:IsShown())
    end)

    it("say so when the list is empty", function()
        local game = start({ quests = { quests = {} } })
        game.click("quests")
        assert.equals("Quests", game.words("quests"))
        local note
        for _, entry in ipairs(game.dui.fake.texts) do
            if string.find(entry.text:GetText() or "", "No quests", 1, true) then
                note = entry.text
            end
        end
        assert.is_true(note:IsShown())
        assert.equals(62 + 8 + 60 + 8, game.frame:GetHeight())
    end)
end)

describe("Polestar's window changes", function()
    it("a layout keeps the Quests tab: no progress bar, the list's height", function()
        local game = start()
        game.click("quests")
        game.polestar.UI.GuideFrame.Layout()
        assert.is_false(parts(game).foot:IsShown())
        assert.equals(178, game.frame:GetHeight())
    end)

    it("a guide that folds sets the height too: ours stays", function()
        local game = start()
        game.click("quests")
        game.frame:SetHeight(300)
        assert.equals(178, game.frame:GetHeight())
        game.click("guide")
        game.frame:SetHeight(300)
        assert.equals(300, game.frame:GetHeight())
    end)

    it("a long list stops at the window's greatest height, and scrolls", function()
        local long = {}
        for i = 1, 40 do
            long[i] = { id = i, state = "active" }
        end
        local game = start({ quests = { quests = long } })
        game.click("quests")
        assert.equals(540, game.frame:GetHeight()) -- half the screen
        assert.equals(540 - 62 - 16, game.quests.db.maxHeight)
        assert.equals(540 - 62 - 16, game.quests.tracker.view:GetHeight())
    end)

    it("another width gives the list that width, once the player lets go", function()
        local game = start()
        game.click("quests")
        for width = 350, 400, 10 do
            game.polestar.Set("ui.width", width)
        end
        local before = game.quests.renders
        game.session:flush()
        assert.equals(376, game.quests.db.width)
        assert.is_true(game.quests.renders - before <= 12)
        assert.equals(1500 + 400 - 14, (select(4, game.quests.tracker.holder:GetPoint(1))))
        clean(game)
    end)

    it("the list follows a move and a drag", function()
        local game = start()
        game.click("quests")
        local holder = game.quests.tracker.holder
        game.polestar.Set("ui.pos", { 200, 700 })
        assert.equals(200 + 340 - 14, (select(4, holder:GetPoint(1))))
        local GF, row = game.polestar.UI.GuideFrame, game.ns.Tabs.Row()
        assert.is_nil(row:GetScript("OnUpdate"))
        GF.DragStart()
        game.frame:ClearAllPoints()
        game.frame:SetPoint("TOPLEFT", game.session.env.UIParent, "BOTTOMLEFT", 300, 700)
        game.session:script(row, "OnUpdate", 0.02)
        assert.equals(300 + 340 - 14, (select(4, holder:GetPoint(1))))
        GF.DragStop()
        game.session:script(row, "OnUpdate", 0.02)
        assert.is_nil(row:GetScript("OnUpdate"))
    end)

    it("the list has the window's opacity; the item buttons are never unseen", function()
        local game = start({ quests = { quests = TWO } })
        game.click("quests")
        game.polestar.Set("ui.opacity", 0.4)
        assert.equals(0.4, game.quests.tracker.holder:GetAlpha())
        assert.equals(1, game.quests.items.holder:GetAlpha())
    end)

    it("scales: the list stands where the window does", function()
        local game = start({
            before = function(game)
                game.quests.tracker.holder:SetScale(0.5)
            end,
        })
        game.click("quests")
        assert.equals((340 - 24) * 2, game.quests.db.width)
        assert.equals((1500 + 340 - 14) * 2, (select(4, game.quests.tracker.holder:GetPoint(1))))
        assert.equals(62 + 16 + 60, game.frame:GetHeight()) -- 2 x 50 of its units are 50, the least is 60
    end)

    it("compact: without the strip the list starts higher", function()
        local game = start({ settings = { ["ui.compact"] = true } })
        game.click("quests")
        assert.equals(840 - 34 - 8, (select(5, game.quests.tracker.holder:GetPoint(1))))
    end)

    it("bars at the bottom: the list starts at the top", function()
        local game = start({ settings = { ["ui.barsBottom"] = true } })
        game.click("quests")
        assert.equals(840 - 8, (select(5, game.quests.tracker.holder:GetPoint(1))))
        assert.equals(178, game.frame:GetHeight())
    end)

    it("a fixed height stays fixed, and docked buttons keep their room", function()
        local game = start({ settings = { ["ui.heightMode"] = "fixed" } })
        game.click("quests")
        assert.equals(540, game.frame:GetHeight())
        game = start()
        game.frame.psDock = 40
        game.click("quests")
        assert.equals(178 + 40, game.frame:GetHeight())
    end)

    it("the row stands over the window, or under it when it grows upward or the screen ends", function()
        local game = start()
        assert.equals("BOTTOMLEFT", (game.ns.Tabs.Row():GetPoint(1)))
        game.polestar.Set("ui.pos", { 1500, 1075 })
        game.session:flush()
        assert.equals("TOPLEFT", (game.ns.Tabs.Row():GetPoint(1)))
        game = start({ settings = { ["ui.growUp"] = true, ["ui.pos"] = { 1500, 100 } } })
        assert.equals("TOPLEFT", (game.ns.Tabs.Row():GetPoint(1)))
    end)

    it("the row takes the side with room, and the game holds it on the screen when there is none", function()
        local function side(settings, prepare)
            local game = start({ settings = settings, before = prepare })
            return (game.ns.Tabs.Row():GetPoint(1)) == "TOPLEFT" and "under" or "over", game
        end
        -- Growing upward from the foot of the screen: nothing would be seen under it.
        assert.equals("over", (side({ ["ui.growUp"] = true, ["ui.pos"] = { 1500, 0 } })))
        assert.equals("over", (side({ ["ui.growUp"] = true, ["ui.pos"] = { 1500, 28 } })))
        assert.equals("under", (side({ ["ui.growUp"] = true, ["ui.pos"] = { 1500, 29 } })))
        -- Polestar's own tabs stand out there and need room too.
        assert.equals("over", (side({ ["ui.growUp"] = true, ["ui.pos"] = { 1500, 40 } }, function(game)
            game.polestar.Theme.GuideReach = function()
                return 0, 20
            end
        end)))
        local where, game = side({ ["ui.maxHeight"] = 1, ["ui.pos"] = { 1500, 1080 } }, function(game)
            game.polestar.fake.content = 5000
        end)
        assert.equals("over", where)
        assert.is_true(game.ns.Tabs.Row()._clamped)
    end)

    it("the item buttons stay clear of the window on either side of the list, at any scale", function()
        for _, itemSide in ipairs({ "left", "right" }) do
            for _, scale in ipairs({ 0.8, 1, 1.5 }) do
                local game = start({
                    quests = { quests = TWO, saved = { itemSide = itemSide } },
                    before = function(game)
                        game.polestar.UIParent:SetScale(scale)
                    end,
                })
                game.click("quests")
                local at, on = game.quests.items.Edge()
                assert.equals(itemSide, on)
                if on == "right" then
                    assert.is_true(at >= game.frame:GetRight() * scale - 0.51, itemSide .. " at " .. scale)
                else
                    assert.is_true(at <= game.frame:GetLeft() * scale + 0.51, itemSide .. " at " .. scale)
                end
                clean(game)
            end
        end
    end)

    it("the list moves over when the player puts the item buttons on the other side", function()
        local game = start()
        game.click("quests")
        game.dui.fake.playerSets("Quests", "itemSide", "right")
        game.session:flush()
        assert.equals(1500 + 340 - 10, (select(4, game.quests.tracker.holder:GetPoint(1))))
        assert.equals(340 - 10 - 10, game.quests.db.width)
        clean(game)
    end)

    it("the row keeps clear of tabs that Polestar puts on that edge", function()
        local game = start({
            before = function(game)
                game.polestar.Theme.GuideReach = function()
                    return 20, 0
                end
            end,
        })
        assert.equals(23, (select(5, game.ns.Tabs.Row():GetPoint(1))))
    end)

    it("a click for Polestar's list of steps opens Guide with that list, at the guide's height", function()
        local game = start()
        local steps, height = game.polestar.UI.StepList, game.frame:GetHeight()
        game.click("quests")
        steps.Toggle()
        assert.equals("guide", state(game).shown)
        assert.is_true(steps.On())
        assert.is_true(steps.frame:IsVisible())
        assert.equals(height, game.frame:GetHeight())
        -- Left open under Guide it is no reason to leave Quests, and the next click shows it.
        game.click("quests")
        game.polestar.UI.GuideFrame.Layout()
        assert.equals("quests", state(game).shown)
        steps.Toggle()
        assert.equals("guide", state(game).shown)
        assert.is_true(steps.frame:IsVisible())
        assert.equals(height, game.frame:GetHeight())
        steps.Toggle() -- under Guide it is Polestar's own again
        assert.is_false(steps.On())
        clean(game)
    end)

    it("Polestar closing its list of steps by itself does not open Guide", function()
        local game = start()
        game.polestar.UI.StepList.Toggle()
        game.click("quests")
        game.polestar.UI.StepList.Toggle(false)
        assert.equals("quests", state(game).shown)
        clean(game)
    end)

    it("a short list stays in the window at the foot of the screen", function()
        local own = untouched({ quests = { quests = { TWO[1] } } })
        local game = start({
            quests = { quests = { TWO[1] } },
            settings = { ["ui.growUp"] = true, ["ui.pos"] = { 1500, 0 } },
        })
        game.click("quests")
        assert.equals(game.frame:GetTop() - 62 - 8, game.quests.tracker.holder:GetTop())
        game.set("dock", false)
        assert.are.same(own, Boot.listState(game)) -- held on the screen again
        clean(game)
    end)
end)

describe("the list goes back to its own place", function()
    local ways = {
        ["the switch goes off"] = {
            function(game)
                game.set("dock", false)
            end,
            function(game)
                game.set("dock", true)
            end,
        },
        ["Polestar hides its window"] = {
            function(game)
                game.polestar.fake.hide(true)
            end,
            function(game)
                game.polestar.fake.hide(false)
            end,
        },
        ["super compact comes on"] = {
            function(game)
                game.polestar.Set("ui.minimal", true)
                game.session:flush()
            end,
            function(game)
                game.polestar.Set("ui.minimal", false)
                game.session:flush()
            end,
        },
    }
    for name, way in pairs(ways) do
        for _, tab in ipairs({ "guide", "quests" }) do
            it("when " .. name .. ", from " .. tab, function()
                local own = untouched()
                local game = start()
                game.click(tab)
                way[1](game)
                assert.are.same(own, Boot.listState(game))
                assert.is_false(state(game).held)
                assert.is_false(state(game).placed)
                assert.is_true(parts(game).view:IsShown())
                assert.is_false(game.ns.Tabs.Row():IsVisible())
                assert.equals(0, #game.dui.fake.held)
                way[2](game)
                assert.equals(tab, state(game).shown)
                assert.is_true(game.ns.Tabs.Row():IsVisible())
                clean(game)
            end)
        end
    end

    it("the guide window is as Polestar has it after the switch goes off", function()
        local game = start()
        local height = game.frame:GetHeight()
        game.click("quests")
        game.set("dock", false)
        assert.equals(height, game.frame:GetHeight())
        assert.is_true(parts(game).foot:IsShown())
        game.frame:SetHeight(300)
        assert.equals(300, game.frame:GetHeight())
    end)

    it("the player's own settings of the tracker come back, and a change made meanwhile stays", function()
        local game = start({ quests = { quests = TWO, saved = { width = 260, matchMap = false, box = true } } })
        game.click("quests")
        assert.is_false(game.quests.db.box)
        game.dui.fake.playerSets("Quests", "maxHeight", 400)
        game.session:flush()
        game.set("dock", false)
        assert.equals(260, game.quests.db.width)
        assert.equals(400, game.quests.db.maxHeight)
        assert.is_true(game.quests.db.box)
        clean(game)
    end)

    it("copes when the player turns on growing upward for the list", function()
        local game = start()
        game.click("quests")
        game.dui.fake.playerSets("Quests", "growUp", true)
        game.session:flush()
        local point, _, _, _, y = game.quests.tracker.holder:GetPoint(1)
        assert.equals("BOTTOMRIGHT", point)
        assert.equals(840 - 62 - 8 - 100, y)
    end)

    it("leaves nothing hooked in DaylightUI after the switch goes off", function()
        local game = start()
        game.set("dock", false)
        assert.equals(0, game.dui.fake.lookHooks())
    end)

    it("off from the start costs nothing: no hooks, no row", function()
        local game = start({ saved = { dock = false, look_polestar = false } })
        assert.equals(0, game.dui.fake.lookHooks(true))
        assert.equals(0, #game.session.world.hooks)
        assert.is_nil(game.ns.Tabs.Row())
        assert.equals(0, #game.dui.fake.byMethod("Override"))
    end)
end)

describe("in a fight", function()
    it("the tabs are locked: dimmed, they say so, a click does nothing, not even later", function()
        local game = start()
        local tip = game.session.env.GameTooltip
        game.session:fire("PLAYER_REGEN_DISABLED") -- a moment before the game locks its frames
        local button = game.button("quests")
        assert.is_true(button:GetAlpha() < 1)
        assert.is_false(button:IsEnabled())
        game.session.world.combat = true
        game.click("quests")
        game.session:script(button, "OnClick", "LeftButton") -- should the game let one through
        local SetText, color = tip.SetText, nil
        function tip.SetText(self, text, ...)
            color = { ... }
            SetText(self, text, ...)
        end
        game.session:script(button, "OnEnter")
        assert.are.same({ "Locked during a fight" }, tip._lines)
        assert.are.same(game.dui.API.Colors().OFF, color)
        assert.equals("guide", state(game).shown)
        assert.is_nil(game.session.env[Boot.ADDON .. "CharDB"])
        game.session:setCombat(false)
        game.session:flush()
        assert.equals("guide", state(game).shown)
        assert.equals(1, button:GetAlpha())
        assert.is_true(button:IsEnabled())
        assert.is_false(tip:IsOwned(button))
        game.session:script(button, "OnEnter")
        assert.is_false(tip:IsOwned(button))
        game.click("quests")
        assert.equals("quests", state(game).shown)
        clean(game)
    end)

    it("after a login in one, the guide and the quest tracker are left whole until it ends", function()
        local own = untouched()
        local game = start({ login = false, char = { tab = "quests" } })
        game.session.world.combat = true
        game.login()
        assert.are.same(own, Boot.listState(game))
        assert.is_nil(game.ns.Tabs.Row())
        assert.equals(Boot.ID, game.polestar.Theme.SkinId()) -- the look was chosen before the fight
        assert.is_not_nil(game.page("The tabs change when it ends"))
        game.session:setCombat(false)
        game.session:flush()
        assert.equals("quests", state(game).shown)
        assert.is_nil(game.page())
        clean(game)
    end)

    it("a guide window that the player opens gets its tabs after it", function()
        local game = start({ settings = { ["ui.shown"] = false } })
        assert.is_false(state(game).held)
        game.session:setCombat(true)
        game.polestar.Set("ui.shown", true)
        game.session:flush()
        assert.is_false(state(game).placed)
        assert.is_not_nil(game.page("joins the window when the fight ends"))
        game.session:setCombat(false)
        game.session:flush()
        assert.equals("guide", state(game).shown)
        assert.is_nil(game.page())
        clean(game)
    end)

    it("a guide the player picks opens Guide after it, once", function()
        local game = start({ char = { tab = "quests" } })
        game.session:setCombat(true)
        game.polestar.Engine.SelectTab(2)
        game.session:flush()
        assert.equals("quests", state(game).shown)
        assert.is_false(parts(game).view:IsShown())
        game.session:setCombat(false)
        game.session:flush()
        assert.equals("guide", state(game).shown)
        assert.equals("guide", game.session.env[Boot.ADDON .. "CharDB"].tab)
        game.click("quests")
        game.session:setCombat(true)
        game.session:setCombat(false)
        game.session:flush()
        assert.equals("quests", state(game).shown)
        clean(game)
    end)

    it("so does Polestar's list of steps, open and at the guide's height", function()
        for _, clicks in ipairs({ 1, 2 }) do
            local game = start({ char = { tab = "quests" } })
            local steps = game.polestar.UI.StepList
            game.session:setCombat(true)
            for _ = 1, clicks do
                steps.Toggle()
            end
            game.session:flush()
            assert.equals("quests", state(game).shown)
            assert.is_false(parts(game).view:IsShown())
            assert.is_true(game.quests.tracker.view:IsShown())
            game.session:setCombat(false)
            game.session:flush()
            assert.equals("guide", state(game).shown)
            assert.is_true(steps.On())
            assert.is_true(steps.frame:IsVisible())
            assert.equals(200 + 28 + 34 + 26, game.frame:GetHeight())
            clean(game)
        end
    end)

    it("what the player asked for goes before what opens by itself", function()
        local game = start({ saved = { bring = "accepted" } })
        game.session:setCombat(true)
        game.session:fire("QUEST_ACCEPTED", 7)
        game.polestar.Engine.SelectTab(2)
        game.session:fire("QUEST_ACCEPTED", 9)
        game.session:setCombat(false)
        game.session:flush()
        assert.equals("guide", state(game).shown)
        assert.is_true(game.dot("quests"))
        clean(game)
    end)

    it("the credit of the last kill, drawn after it, does not open Quests over what the player asked for", function()
        local game = start({ saved = { bring = "progress" } })
        game.click("quests")
        game.session:setCombat(true)
        game.polestar.Engine.SelectTab(2)
        game.quests.setQuestsLate(moved())
        game.session:setCombat(false)
        assert.equals("guide", state(game).shown)
        game.session:flush()
        assert.equals("guide", state(game).shown)
        assert.is_true(game.dot("quests"))
        game.session.world.now = game.session.world.now + 1.1 -- then it opens for new progress as ever
        local more = moved()
        more[1].state = "done"
        game.quests.setQuests(more)
        game.session:flush()
        assert.equals("quests", state(game).shown)
        clean(game)
    end)

    it("the credit of the last kill opens Quests when nothing was asked for", function()
        local game = start({ saved = { bring = "progress" } })
        game.session:setCombat(true)
        game.quests.setQuestsLate(moved())
        game.session:setCombat(false)
        game.session:flush()
        assert.equals("quests", state(game).shown)
        clean(game)
    end)

    it("a list taken before DaylightUI has faded it in is seen when it goes home", function()
        local game = start({
            before = function(game)
                game.quests.tracker.holder:SetAlpha(0)
                game.quests.items.holder:SetAlpha(0)
            end,
        })
        game.click("quests")
        game.session:setCombat(true)
        game.polestar.fake.hide(true)
        assert.equals(1, game.quests.tracker.holder:GetAlpha())
        assert.equals(1, game.quests.items.holder:GetAlpha())
        assert.is_true(game.quests.tracker.holder:IsClampedToScreen())
        game.quests.fadeTo = 0.3 -- what DaylightUI wants by now
        game.session:setCombat(false)
        game.session:flush()
        assert.equals(0.3, game.quests.tracker.holder:GetAlpha())
        assert.equals(0.3, game.quests.items.holder:GetAlpha())
        clean(game)
    end)

    it("a window that goes takes the list home at once; the rest follows after the fight", function()
        local own = untouched()
        local game = start()
        game.click("quests")
        game.session:setCombat(true)
        game.polestar.fake.hide(true)
        assert.is_true(game.quests.tracker.view:IsShown())
        assert.are.same(own.points, Boot.listState(game).points)
        assert.equals("LOW", game.quests.tracker.holder:GetFrameStrata())
        assert.is_true(state(game).held)
        game.polestar.fake.hide(false) -- back before the fight ends
        assert.equals("quests", state(game).shown)
        game.polestar.fake.hide(true)
        game.session:setCombat(false)
        game.session:flush()
        assert.are.same(own, Boot.listState(game))
        clean(game)
    end)

    it("a switch is saved, the page says when it acts, and it acts once after it", function()
        local own = untouched()
        local game = start()
        game.click("quests")
        game.session:setCombat(true)
        game.session:flush()
        local drawn = game.dui.fake.refreshes
        game.set("dock", false)
        assert.is_true(game.dui.fake.refreshes > drawn) -- DaylightUI tells the module after the fight, the page now
        drawn = game.dui.fake.refreshes
        game.set("look_polestar", false)
        assert.is_true(game.dui.fake.refreshes > drawn)
        assert.is_false(game.ns.Get("dock"))
        assert.equals("quests", state(game).shown)
        assert.equals(Boot.ID, game.polestar.Theme.SkinId())
        assert.is_not_nil(game.page("The tabs change when it ends"))
        assert.is_not_nil(game.page("This changes when it ends"))
        game.session:setCombat(false)
        game.session:flush()
        assert.are.same(own, Boot.listState(game))
        assert.are_not.equal(Boot.ID, game.polestar.Theme.SkinId())
        assert.is_false(game.ns.Tabs.Row():IsVisible())
        assert.equals("2 settings on this page are changed", game.page()) -- and nothing else
        clean(game)
    end)

    it("off and on again in one fight changes nothing", function()
        local game = start()
        game.click("quests")
        game.session:setCombat(true)
        game.set("dock", false)
        game.set("dock", true)
        game.set("look_polestar", false)
        game.set("look_polestar", true)
        assert.is_nil(game.page("when it ends"))
        game.session:setCombat(false)
        game.session:flush()
        assert.equals("quests", state(game).shown)
        assert.equals(Boot.ID, game.polestar.Theme.SkinId())
        clean(game)
    end)

    it("an error of ours puts back what the game allows, and the rest after it", function()
        for _, protected in ipairs({ false, true }) do
            local own = untouched()
            local game = start()
            game.click("quests")
            if protected then
                Boot.protect(game.session, game.quests.tracker.holder)
            end
            game.session:setCombat(true)
            game.ns.Guides.Get("polestar").tabs.Area = function()
                error("no area", 0)
            end
            game.quests.setQuests({ TWO[1] })
            game.session:flush()
            assert.are.same({ "no area" }, game.session:errors())
            assert.equals(protected, state(game).placed)
            game.session:setCombat(false)
            game.session:flush()
            game.quests.setQuests(TWO)
            assert.are.same(own, Boot.listState(game))
            assert.is_true(parts(game).view:IsShown())
        end
    end)

    it("a window that grows upward keeps its height, so the list stays beside its item buttons", function()
        local game = start({ settings = { ["ui.growUp"] = true, ["ui.pos"] = { 1500, 100 } } })
        game.click("quests")
        local height = game.frame:GetHeight()
        game.session:setCombat(true)
        game.quests.setQuests({ TWO[1] })
        game.session:flush()
        assert.equals(height, game.frame:GetHeight())
        game.session:setCombat(false)
        game.session:flush()
        assert.equals(height - 40, game.frame:GetHeight()) -- 50 less, but never under the least
        clean(game)
    end)

    it("another width waits for the end", function()
        local game = start()
        game.click("quests")
        game.session:setCombat(true)
        game.polestar.Set("ui.width", 400)
        game.session:flush()
        assert.equals(316, game.quests.db.width)
        game.session:setCombat(false)
        game.session:flush()
        assert.equals(376, game.quests.db.width)
        clean(game)
    end)
end)

describe("news on the quest list", function()
    local function dotShown(game)
        return game.dot("quests")
    end

    it("only a dot by default, gone once the tab was open", function()
        local game = start()
        assert.is_false(dotShown(game))
        game.session:fire("QUEST_ACCEPTED", 7)
        assert.equals("guide", state(game).shown)
        assert.is_true(dotShown(game))
        game.click("quests")
        assert.is_false(dotShown(game))
        game.click("guide")
        assert.is_false(dotShown(game))
        game.quests.setQuests(moved())
        game.session:flush()
        assert.is_true(dotShown(game))
    end)

    it("quests of another zone are not progress", function()
        local game = start()
        game.quests.setQuests({ { id = 11, state = "active" } })
        game.session:flush()
        assert.is_false(dotShown(game))
        assert.equals("Quests (1)", game.words("quests"))
        game.quests.setQuests(TWO)
        game.session:flush()
        assert.is_false(dotShown(game))
    end)

    it("opens Quests when the player asked for it, and does not keep that as the last tab", function()
        local game = start({ saved = { bring = "accepted" } })
        game.quests.setQuests(moved())
        game.session:flush()
        assert.equals("guide", state(game).shown)
        game.session:fire("QUEST_ACCEPTED", 7)
        assert.equals("quests", state(game).shown)
        assert.is_nil(game.session.env[Boot.ADDON .. "CharDB"])
        game = start({ saved = { bring = "progress" } })
        game.quests.setQuests(moved())
        game.session:flush()
        assert.equals("quests", state(game).shown)
    end)

    it("opens no tab in a fight, but after it, and shows the dot meanwhile", function()
        for _, asks in ipairs({ "progress", "accepted" }) do
            local game = start({ saved = { bring = asks } })
            game.session:setCombat(true)
            if asks == "accepted" then
                game.session:fire("QUEST_ACCEPTED", 7)
            else
                game.quests.setQuests(moved())
                game.session:flush()
            end
            assert.equals("guide", state(game).shown)
            assert.is_true(dotShown(game))
            game.session:setCombat(false)
            game.session:flush()
            assert.equals("quests", state(game).shown)
            assert.is_false(dotShown(game))
            assert.is_nil(game.session.env[Boot.ADDON .. "CharDB"])
            clean(game)
        end
    end)

    it("while Quests is up the dot is on Guide: for progress, and for another step", function()
        local game = start()
        game.click("quests")
        game.session:fire("QUEST_ACCEPTED", 7)
        assert.is_false(game.dot("guide"))
        game.quests.setQuests(moved())
        game.session:flush()
        assert.is_true(game.dot("guide"))
        assert.is_false(dotShown(game))
        game.click("guide")
        assert.is_false(game.dot("guide"))
        game.polestar.fake.step()
        assert.is_false(game.dot("guide"))
        game.click("quests")
        assert.is_false(game.dot("guide"))
        game.polestar.fake.step()
        assert.is_true(game.dot("guide"))
        clean(game)
    end)
end)

describe("what stands in the way", function()
    local function blocked(game, words)
        assert.is_not_nil(game.page(words), words)
        assert.is_false(state(game).held)
        assert.is_false(state(game).placed)
        assert.is_true(parts(game).view:IsShown())
        assert.are.same({}, game.session:errors())
    end

    it("DaylightUI's tracker is off, then on", function()
        local game = start({ quests = { off = true, quests = TWO } })
        blocked(game, "starts after a reload")
        game.quests.wanted = true
        game.quests.tracker.Follow()
        game.session:flush()
        assert.equals("guide", state(game).shown)
        assert.is_nil(game.page())
        game.quests.wanted = false
        game.quests.tracker.Follow()
        game.session:flush()
        blocked(game, "starts after a reload")
    end)

    it("DaylightUI has no quest module", function()
        local game = start({ quests = false })
        blocked(game, "Turn on DaylightUI's quest tracker in the AddOn list")
        assert.is_nil(game.trackerButton())
    end)

    it("its switch is off: a button on our page turns that switch on, and the page then asks for the reload", function()
        local game = start({ quests = { off = true, quests = TWO, saved = { tracker = false } } })
        blocked(game, "Turn on DaylightUI's quest tracker")
        local before = game.dui.fake.refreshes
        game.trackerButton().func()
        game.session:flush()
        assert.is_true(game.dui.API.GetSetting("Quests", "tracker"))
        assert.is_true(game.dui.fake.refreshes > before)
        assert.is_nil(game.trackerButton())
        blocked(game, "starts after a reload")
    end)

    it("Questie's tracker is picked: the button brings the tabs at once", function()
        local game = start({
            quests = { quests = TWO, saved = { tracker = false } },
            before = function(starting)
                starting.session.world.loaded.Questie = true
            end,
        })
        blocked(game, "DaylightUI is set to show Questie's quest tracker")
        game.trackerButton().func()
        game.quests.tracker.Follow() -- as the quest module does for its switch
        game.session:flush()
        assert.equals("guide", state(game).shown)
        assert.is_nil(game.page())
        clean(game)
    end)

    it("another quest tracker AddOn is on: the page names it, and has no button that cannot help", function()
        for _, saved in ipairs({ {}, { tracker = false } }) do
            local game = start({ quests = { off = true, quests = TWO, saved = saved, clash = "Kaliel's Tracker" } })
            blocked(game, "Kaliel's Tracker is on")
            assert.is_nil(game.trackerButton())
        end
    end)

    it("the switch is on: no button", function()
        assert.is_nil(start().trackerButton())
    end)

    it("the list is away in an instance: no tabs, no line, and they come back", function()
        local game = start()
        game.quests.tracker.instanceAway = true
        game.quests.tracker.Follow()
        game.session:flush()
        assert.is_false(state(game).placed)
        assert.is_nil(game.page())
        game.quests.tracker.instanceAway = nil
        game.quests.tracker.Follow()
        game.session:flush()
        assert.is_true(state(game).placed)
        clean(game)
    end)

    it("a list that DaylightUI fades away fades on in its own place, never brighter on the way", function()
        for _, tab in ipairs({ "quests", "guide" }) do
            local game = start()
            game.click(tab)
            local tracker, fade = game.quests.tracker, game.quests.fade
            tracker.instanceAway = true
            tracker.Follow()
            assert.is_true(tracker.going)
            local last, frames, risen, set = tracker.holder:GetAlpha(), 0, false, tracker.holder.SetAlpha
            function tracker.holder.SetAlpha(self, alpha)
                risen, last = risen or alpha > last, alpha
                set(self, alpha)
            end
            while tracker.going do
                game.session:flush(1)
                frames = frames + 1
                assert.is_false(risen, "frame " .. frames)
                assert.is_true(fade.held) -- DaylightUI holds it, not we
            end
            assert.is_true(frames > 1)
            assert.is_false(state(game).held)
            tracker.holder.SetAlpha = nil
            assert.is_false(tracker.holder:IsShown())
            tracker.instanceAway = nil
            tracker.Follow()
            game.session:flush()
            assert.is_true(state(game).placed)
            assert.equals(1, tracker.holder:GetAlpha())
            game.set("dock", false)
            assert.is_false(fade.held)
            assert.equals(1, tracker.holder:GetAlpha())
            assert.equals(1, game.quests.items.holder:GetAlpha())
            clean(game)
        end
    end)

    it("a list that comes back in the middle of its fade is seen", function()
        local game = start()
        local tracker = game.quests.tracker
        tracker.instanceAway = true
        tracker.Follow()
        game.session:flush(2)
        assert.is_true(tracker.going)
        tracker.instanceAway = nil
        tracker.Follow()
        game.session:flush()
        assert.is_true(state(game).placed)
        assert.equals(1, tracker.holder:GetAlpha())
        game.set("dock", false)
        assert.is_false(game.quests.fade.held)
        assert.equals(1, tracker.holder:GetAlpha())
        clean(game)
    end)

    it("another AddOn holds Polestar's window in a frame of its own", function()
        local game = start({
            before = function(game)
                local login = game.polestar.fake.login
                game.polestar.fake.login = function()
                    local frame = login()
                    frame:SetParent(game.session.env.UIParent)
                    return frame
                end
            end,
        })
        blocked(game, "Another AddOn has moved")
    end)
end)

describe("another AddOn that holds the tracker's size", function()
    it("keeps it: the tabs work, and the page says why the list may not fit", function()
        local game = start({
            before = function(game)
                game.dui.fake.held[1] = {
                    scope = "Quests",
                    values = { matchMap = true, width = 1, maxHeight = 1, box = true, growUp = false },
                }
            end,
        })
        game.click("quests")
        assert.equals("quests", state(game).shown)
        assert.is_not_nil(game.page("holds the size"))
        game.set("dock", false)
        assert.equals(226, game.quests.db.width)
        assert.are.same({}, game.session:errors())
    end)
end)

describe("late loading", function()
    it("waits for Polestar's window", function()
        local game = start({ login = false })
        game.dui.fake.login()
        game.session:flush()
        assert.is_false(state(game).placed)
        assert.is_nil(game.page())
        game.frame = game.polestar.fake.login()
        game.session:fire("PLAYER_ENTERING_WORLD", true, false)
        game.session:flush()
        assert.equals("guide", state(game).shown)
        clean(game)
    end)
end)

describe("an error of ours in the tabs", function()
    it("puts everything back, is reported once, and the page says so", function()
        local own = untouched()
        local game = start()
        game.click("quests")
        local GF = game.polestar.UI.GuideFrame
        local cap = GF.CapHeight
        GF.CapHeight = function()
            error("no cap", 0)
        end
        game.click("quests")
        GF.CapHeight = cap
        GF.Layout()
        assert.are.same({ "no cap" }, game.session:errors())
        assert.are.same(own, Boot.listState(game))
        assert.is_true(parts(game).view:IsShown())
        assert.is_true(parts(game).foot:IsShown())
        assert.is_false(game.ns.Tabs.Row():IsVisible())
        assert.is_not_nil(game.page("An error in " .. Boot.TITLE))
        GF.Layout()
        game.session:fire("QUEST_ACCEPTED", 7)
        game.session:flush()
        assert.equals(1, #game.session:errors())
        assert.equals(Boot.ID, game.polestar.Theme.SkinId()) -- the look is another part
    end)

    it("one step that fails on the way back does not keep the others from running", function()
        local own = untouched()
        local game = start()
        game.click("quests")
        local off = game.dui.API.Off
        game.dui.API.Off = function(handle)
            off(handle)
            error("late trouble", 0)
        end
        game.set("dock", false)
        assert.are.same({ "late trouble" }, game.session:errors())
        assert.are.same(own, Boot.listState(game))
    end)

    it("works without the internals that only make it nicer", function()
        local game = start({
            before = function(game)
                game.dui.Fade, game.dui.Batch = nil, nil
                game.quests.tracker.Hovered = nil
                game.polestar.UI.NameTargets = nil
                game.polestar.Theme.GuideReach = nil
            end,
        })
        game.polestar.UI.NameTargets = nil
        game.click("quests")
        assert.equals("quests", state(game).shown)
        game.click("guide")
        game.set("dock", false)
        assert.is_true(game.quests.tracker.view:IsShown())
        assert.are.same({}, game.session:errors())
    end)
end)
