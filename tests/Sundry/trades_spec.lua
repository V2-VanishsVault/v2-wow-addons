-- Trade log. The names here are made up.
local Boot = dofile("tests/Sundry/boot.lua")

local SAYS = Boot.SAYS

local DONE = "Trade complete."
local KINDS = { [7] = "ERR_TRADE_COMPLETE", [8] = "ERR_TRADE_CANCELLED" }

-- game.mine and game.theirs are the trade window: slot = { link, n, by = the enchantment }, and money.
local function start(opts)
    opts = opts or {}
    opts.saved = opts.saved or { trades = true }
    opts.install = function(game)
        local env = game.session.env
        game.mine, game.theirs, game.partner = { money = 0 }, { money = 0 }, { "Ann" }
        env.UnitName = function(unit)
            if unit == "NPC" then
                return game.partner[1], game.partner[2]
            end
            return "Tester"
        end
        local function link(which)
            return function(slot)
                local item = game[which][slot]
                return item and item[1]
            end
        end
        env.GetTradePlayerItemLink, env.GetTradeTargetItemLink = link("mine"), link("theirs")
        env.GetTradePlayerItemInfo = function(slot)
            local item = game.mine[slot]
            if item then
                return item.name == nil and "Thing" or item.name,
                    1,
                    item[2] or 1,
                    1,
                    item.by,
                    false,
                    false,
                    item.id or 5
            end
            return nil, nil, 0, nil, nil, false, false, 0
        end
        env.GetTradeTargetItemInfo = function(slot)
            local item = game.theirs[slot]
            if item then
                return item.name == nil and "Thing" or item.name, 1, item[2] or 1, 1, true, item.by, item.id or 5
            end
            return nil, nil, 0, nil, nil, nil, 0
        end
        env.GetPlayerTradeMoney = function()
            return game.mine.money
        end
        env.GetTargetTradeMoney = function()
            return game.theirs.money
        end
        env.GetGameMessageInfo = function(kind)
            return KINDS[kind]
        end
        env.ERR_TRADE_COMPLETE = DONE
        if opts.change then
            opts.change(env)
        end
    end
    local game = Boot.start(Harness, opts)
    local session = game.session
    function game.show()
        session:fire("TRADE_SHOW")
    end
    function game.put(which, slot, item)
        game[which][slot] = item
        session:fire(which == "mine" and "TRADE_PLAYER_ITEM_CHANGED" or "TRADE_TARGET_ITEM_CHANGED", slot)
    end
    function game.pay(which, copper)
        game[which].money = copper
        session:fire("TRADE_MONEY_CHANGED")
    end
    -- The window is empty again, before the game says that it closed.
    function game.empty()
        game.mine, game.theirs = { money = 0 }, { money = 0 }
        session:fire("TRADE_PLAYER_ITEM_CHANGED", 1)
        session:fire("TRADE_MONEY_CHANGED")
    end
    function game.accept(mine, theirs)
        session:fire("TRADE_ACCEPT_UPDATE", mine, theirs)
    end
    function game.close()
        session:fire("TRADE_CLOSED")
    end
    function game.say(kind, message)
        session:fire("UI_INFO_MESSAGE", kind, message)
    end
    --- A whole trade: we give this much money.
    function game.trade(copper)
        game.show()
        game.pay("mine", copper)
        game.accept(1, 1)
        game.close()
        game.say(7, DONE)
    end
    function game.list()
        return (session.env.SundryCharDB or {}).trades or {}
    end
    return game
end

describe("a trade that is done", function()
    it("is kept with who, what and how much", function()
        local game = start()
        game.show()
        game.put("mine", 1, { "[Linen]", 20 })
        game.put("mine", 2, { "[Ore]" })
        game.pay("mine", 15003)
        game.put("theirs", 6, { "[Sword]" })
        game.accept(1, 0)
        game.accept(1, 1)
        game.close()
        assert.are.same({}, game.list())
        game.say(7, DONE)
        assert.are.same({
            {
                at = game.session.env.time(),
                who = "Ann",
                gave = { money = 15003, items = { { what = "[Linen]", n = 20 }, { what = "[Ore]", n = 1 } } },
                got = { money = 0, items = { { what = "[Sword]", n = 1 } } },
            },
        }, game.list())
        assert.equals(0, #game.session:errors())
        assert.equals(0, #game.session:chat())
    end)

    it("is kept too when the message comes before the window closes, and once", function()
        local game = start()
        game.show()
        game.pay("theirs", 5)
        game.accept(1, 1)
        game.say(7, DONE)
        game.say(7, DONE)
        game.close()
        game.close()
        game.session:flush()
        assert.equals(1, #game.list())
        assert.equals(5, game.list()[1].got.money)
    end)

    it("keeps what was accepted when the game empties the slots first", function()
        local game = start()
        game.show()
        game.put("mine", 1, { "[Ore]", 3 })
        game.accept(0, 1)
        game.empty()
        game.accept(1, 1)
        game.close()
        game.say(7, DONE)
        assert.are.same({ { what = "[Ore]", n = 3 } }, game.list()[1].gave.items)
    end)

    it("has the last offer when it changed after one side accepted", function()
        for _, changeFirst in ipairs({ true, false }) do
            local game = start()
            game.show()
            game.pay("mine", 100)
            game.accept(1, 0)
            if changeFirst then
                game.pay("mine", 50)
                game.accept(0, 0)
            else
                game.accept(0, 0)
                game.pay("mine", 50)
            end
            game.accept(1, 1)
            game.close()
            game.say(7, DONE)
            assert.equals(50, game.list()[1].gave.money)
        end
    end)

    it("is known by the message's number alone, or by its words alone", function()
        for _, case in ipairs({
            { Harness.secret(DONE), nil },
            { DONE, "GetGameMessageInfo" },
            { "Other words", "ERR_TRADE_COMPLETE" },
        }) do
            local game = start({
                change = function(env)
                    if case[2] then
                        env[case[2]] = nil
                    end
                end,
            })
            game.show()
            game.pay("mine", 1)
            game.close()
            game.say(7, case[1])
            assert.equals(1, #game.list())
            assert.equals(0, #game.session:errors())
        end
    end)

    it("names what the last slot got, and does not count it as given", function()
        local game = start()
        game.show()
        game.put("mine", 7, { "[Blade]", by = "Fiery" })
        game.put("theirs", 7, { "[Cloak]", by = "Agility" })
        game.close()
        game.say(7, DONE)
        local one = game.list()[1]
        assert.are.same({ money = 0, items = {}, enchant = { what = "[Blade]", by = "Fiery" } }, one.got)
        assert.are.same({ money = 0, items = {}, enchant = { what = "[Cloak]", by = "Agility" } }, one.gave)
    end)

    it("is left out when nothing changed hands", function()
        local game = start()
        game.show()
        game.put("mine", 7, { "[Blade]" }) -- only shown
        game.close()
        game.say(7, DONE)
        assert.are.same({}, game.list())
    end)
end)

describe("a trade that is not done", function()
    it("leaves nothing", function()
        local game = start()
        game.show()
        game.pay("mine", 100)
        game.accept(1, 1)
        game.say(8, "Trade canceled.")
        game.close()
        game.session:flush() -- the seconds the message may be late
        game.say(7, DONE) -- of something else
        assert.are.same({}, game.list())
        assert.are.same({}, game.timers())
    end)

    it("does not take the next one with it", function()
        local game = start()
        game.show()
        game.pay("mine", 100)
        game.close()
        game.show() -- the first one's wait is still running
        game.pay("mine", 200)
        game.session:flush()
        game.close()
        game.say(7, DONE)
        assert.equals(1, #game.list())
        assert.equals(200, game.list()[1].gave.money)
    end)
end)

describe("what the game hides or does not know yet", function()
    it("is Someone and Something", function()
        local S = Harness.secret
        local game = start()
        game.partner = { S("Ann") }
        game.show()
        game.put("mine", 1, { S("[Ore]"), S(3) })
        game.put("mine", 2, { nil, name = false, id = 77 })
        game.pay("theirs", S(100))
        game.accept(S(1), S(1))
        game.close()
        game.say(S(7), DONE)
        local one = game.list()[1]
        assert.equals("Someone", one.who)
        assert.are.same({ { what = "Something", n = 1 }, { what = "Item 77", n = 1 } }, one.gave.items)
        assert.equals(0, one.got.money)
        assert.equals(0, #game.session:errors())
    end)

    it("has the realm of a stranger from another one", function()
        local game = start()
        game.partner = { "Bo", "Elsewhere" }
        game.trade(1)
        assert.equals("Bo-Elsewhere", game.list()[1].who)
    end)
end)

describe("the list", function()
    it("keeps the newest 200", function()
        local game = start()
        for i = 1, 203 do
            game.trade(i)
        end
        assert.equals(200, #game.list())
        assert.equals(203, game.list()[1].gave.money)
        assert.equals(4, game.list()[200].gave.money)
    end)

    it("is this character's, and is there again after a reload", function()
        local char =
            { trades = { { at = 5, who = "Ann", gave = { money = 1, items = {} }, got = { money = 0, items = {} } } } }
        local game = start({ char = char })
        game.trade(2)
        assert.equals(2, #game.list())
        assert.equals(1, game.list()[2].gave.money)
    end)

    it("writes the trade in the chat only when asked", function()
        local game = start({ saved = { trades = true, tradesChat = true } })
        game.show()
        game.put("mine", 1, { "[Linen]", 20 })
        game.put("theirs", 7, { "[Cloak]", by = "Agility" })
        game.pay("mine", 20010)
        game.close()
        game.say(7, DONE)
        assert.are.same(
            { SAYS .. "Trade with Ann. Gave: [Linen] x20, 2g 10c, Enchanted: [Cloak] (Agility). Got: nothing." },
            game.session:chat()
        )
    end)
end)

describe("the card of the trade log", function()
    -- Builds the row with the list, as DaylightUI does. Gives its lines, the button and the redraw.
    local function open(game)
        local env, item, made = game.session.env, nil, {}
        for _, one in ipairs(game.card("Trade log").items) do
            item = one.type == "custom" and one or item
        end
        local create = env.CreateFrame
        env.CreateFrame = function(...)
            made[#made + 1] = create(...)
            return made[#made]
        end
        local row = create("Frame", nil, env.UIParent)
        item.build(row)
        item.update(row)
        local page = { button = game.dui.fake.buttons[#game.dui.fake.buttons] }
        function page.update()
            item.update(row)
            return item.height(row)
        end
        function page.lines()
            local out = {}
            for _, frame in ipairs(made) do
                if frame.trade and frame:IsShown() then
                    out[#out + 1] = frame
                end
            end
            return out
        end
        return page
    end

    -- Writes down the color of each line of the tooltip, and gives the roles of DaylightUI's that they are.
    local function rolesOf(game)
        local tip, out = game.session.env.GameTooltip, {}
        local SetText, AddLine = tip.SetText, tip.AddLine
        local function role(r, g, b)
            for name, c in pairs(game.dui.API.Colors()) do
                if c[1] == r and c[2] == g and c[3] == b then
                    return name
                end
            end
            return "none"
        end
        function tip.SetText(self, text, ...)
            out = { role(...) }
            SetText(self, text, ...)
        end
        function tip.AddLine(self, text, ...)
            out[#out + 1] = role(...)
            AddLine(self, text, ...)
        end
        return function()
            return out
        end
    end

    it("hears nothing while the switch is off", function()
        local game = start({ saved = {} })
        assert.equals("trades", game.card("Trade log").switch)
        game.trade(5)
        assert.are.same({}, game.list())
        assert.equals(0, game.ownFrames())
        game.set("trades", true)
        game.show()
        game.set("trades", false)
        for _, event in ipairs({ "TRADE_SHOW", "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED", "UI_INFO_MESSAGE" }) do
            assert.equals(0, game.listeners(event), event)
        end
    end)

    it("shows a line for each trade, newest first, with its things in the tooltip", function()
        local game = start()
        game.session.env.date = function(form)
            return form == "%d %b %H:%M" and "31 Dec 20:14" or "31 Dec 2026, 20:14"
        end
        local roles = rolesOf(game)
        local page = open(game)
        assert.equals(40, page.update())
        assert.is_false(page.button:IsShown())
        game.trade(1)
        game.show()
        game.pay("mine", 15000)
        game.put("mine", 1, { "[Ore]", 2 })
        game.put("theirs", 1, { "[Sword]" })
        game.close()
        game.say(7, DONE)
        assert.is_true(page.update() > 40)
        local lines = page.lines()
        assert.equals(2, #lines)
        assert.equals("31 Dec 20:14, Ann. Gave: 2 items, 1g 50s. Got: 1 item.", lines[1].text:GetText())
        game.session:script(lines[1], "OnEnter")
        assert.are.same(
            { "Ann", "31 Dec 2026, 20:14", "You gave:", "[Ore] x2", "1g 50s", "You got:", "[Sword]" },
            game.session.env.GameTooltip._lines
        )
        assert.are.same({ "TITLE", "TEXT", "LABEL", "VALUE", "VALUE", "LABEL", "VALUE" }, roles())
        game.session:script(lines[1], "OnLeave")
        assert.is_false(game.session.env.GameTooltip:IsOwned(lines[1]))
        assert.equals(0, #game.session:errors())
    end)

    it("names an empty side as DaylightUI names an empty list", function()
        local game = start()
        local roles, page = rolesOf(game), open(game)
        game.trade(1) -- the other side gives nothing
        page.update()
        game.session:script(page.lines()[1], "OnEnter")
        local lines, colors = game.session.env.GameTooltip._lines, roles()
        assert.equals("Nothing", lines[#lines])
        assert.equals("LABEL", colors[#colors])
    end)

    it("is no taller for 200 trades than for ten", function()
        local game = start()
        local page = open(game)
        for i = 1, 10 do
            game.trade(i)
        end
        local ten = page.update()
        game.trade(11)
        assert.equals(ten, page.update())
        assert.equals(11, #page.lines())
    end)

    it("clears the list with two clicks, and forgets a single one", function()
        local game = start()
        local page = open(game)
        game.trade(1)
        page.update()
        local function click()
            game.session:script(page.button, "OnClick")
            page.update()
            return page.button.text:GetText()
        end
        local at = 50
        game.session.env.GetTime = function()
            return at
        end
        local colors = game.dui.API.Colors()
        local function color()
            return { page.button.text:GetTextColor() }
        end
        local waiting = #game.timers()
        assert.equals("Click again to clear", click())
        assert.equals(colors.WARN[2], color()[2])
        assert.equals(waiting + 1, #game.timers())
        for _, seconds in ipairs(game.timers()) do
            assert.equals(3, seconds)
        end
        game.session:flush()
        page.update()
        assert.equals(colors.TEXT[2], color()[2])
        assert.equals("Clear the list", page.button.text:GetText())
        click()
        assert.equals(1, #game.list())
        at = at + 0.1
        assert.equals("Click again to clear", click()) -- a double click
        assert.equals(1, #game.list())
        at = at + 0.2
        click()
        assert.equals(0, #game.list())
        assert.equals(0, #page.lines())
        assert.equals(0, #game.session:errors())
    end)

    it("asks again after the page was left", function()
        local game = start()
        local page = open(game)
        game.trade(1)
        page.update()
        game.session:script(page.button, "OnClick")
        game.session:script(page.button, "OnHide")
        page.update()
        assert.equals("Clear the list", page.button.text:GetText())
        assert.equals(1, #game.list())
    end)

    it("clears nothing by a click while the helper is off", function()
        local char =
            { trades = { { at = 5, who = "Ann", gave = { money = 1, items = {} }, got = { money = 0, items = {} } } } }
        local game = start({ saved = {}, char = char })
        local page = open(game)
        for _ = 1, 2 do
            game.session:script(page.button, "OnClick")
        end
        page.update()
        assert.equals(1, #game.list())
        assert.equals("Clear the list", page.button.text:GetText())
    end)

    it("has no switch where the game lacks one of the calls", function()
        local game = start({
            change = function(env)
                env.GetTargetTradeMoney = nil
            end,
        })
        assert.is_nil(game.card("Trade log").switch)
        assert.equals(0, game.ownFrames())
    end)
end)
