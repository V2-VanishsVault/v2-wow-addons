-- The card of Lustre's tooltips (Tooltips/Card.lua): the two settings of DaylightUI's it holds off and how they go
-- back, the round corners after every size a card takes, and the colors and capitals of the words. How round it looks
-- is judged in the game.
local Card = dofile("tests/stubs/tooltipcard.lua")
local Daylight = dofile("tests/stubs/daylightui.lua")

local function boot(saved, before)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, layouts = 0 }
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    env.UnitReaction = function(unit)
        return (world.reactions or {})[unit]
    end
    world.classBase, world.classifications = {}, {}
    local dui = Daylight.install(session, { saved = { Lustre = { tooltips = saved } } })
    it.dui, it.fake = dui, dui.fake
    dui.API.ClassColor = function(class)
        return class == "MAGE" and 0.1 or 0.9, 0.2, 0.3
    end
    local Style = dui.Style
    Style.ReactionColor = function(reaction)
        return reaction / 10, 0, 0
    end
    Style.Upper = string.upper
    Style.CutShell = function(card, cut)
        card.cut = cut
    end
    -- As DaylightUI limits the curve: by its border, here 27 in all, and by the size of the card.
    Style.LayoutShell = function(shell)
        it.layouts = it.layouts + 1
        local card = shell:GetParent()
        local w, h = card:GetSize()
        shell.radius = math.min(shell.opts.cornerPx or 0, 27, math.min(w, h) / 2)
    end
    it.Panel = Card.install(env, dui)
    it.ns = session:load("Lustre")
    if before then
        before(it)
    end
    dui.fake.login()
    session:flush(1)
    function it.held(path)
        return dui.API.GetSetting("Tooltip", path) == false
    end
    function it.build(tip, fill, info)
        return Card.build(dui, it.Panel, tip or Card.tip(env), info or { kind = "unit", unit = "mouseover" }, fill)
    end
    return it
end

local function color(fs)
    local r, g, b = fs:GetTextColor()
    return string.format("%.1f %.1f %.1f", r, g, b)
end

local function fillWith(it, title, extra)
    return function(p)
        p.kind = "unit"
        local spec = { title = title, sub = "Level 60", tags = { { "PvP" } }, wash = { 1, 0, 0 } }
        for key, value in pairs(extra or {}) do
            spec[key] = value
        end
        it.Panel.Header(p, spec)
        it.Panel.Row(p, "Guild", "Dawn")
    end
end

describe("the settings of DaylightUI's that Lustre's tooltips hold off", function()
    it("are left alone while the look is off, with no hook", function()
        local it = boot()
        assert.is_false(it.held("cardCut"))
        assert.is_false(it.held("cardLight"))
        for _, hook in ipairs(it.fake.hooks) do
            assert.is_true(hook.tbl ~= it.Panel or hook.dead == true)
        end
    end)

    it("are taken a frame after the look starts, and go back a frame after it stops", function()
        local it = boot()
        it.ns.Set("tooltips.on", true)
        assert.is_false(it.held("cardCut"))
        it.session:flush(1)
        assert.is_true(it.held("cardCut"))
        assert.is_true(it.held("cardLight"))
        it.ns.Set("tooltips.on", false)
        assert.is_true(it.held("cardCut"))
        it.session:flush(1)
        assert.is_false(it.held("cardCut"))
        assert.is_false(it.held("cardLight"))
        assert.equals(0, #it.seen)
    end)

    it("go one by one with our rows", function()
        local it = boot({ on = true })
        it.ns.Set("tooltips.topLine", true)
        it.session:flush(1)
        assert.is_false(it.held("cardLight"))
        assert.is_true(it.held("cardCut"))
        it.ns.Set("tooltips.corners", 0)
        it.session:flush(1)
        assert.is_false(it.held("cardCut"))
        it.ns.Set("tooltips.topLine", false)
        it.session:flush(1)
        assert.is_true(it.held("cardLight"))
    end)

    it("belong to the player once they change them, until they take ours back", function()
        local it = boot({ on = true })
        local card = it.build()
        assert.equals(12, card.shell.opts.cornerPx)
        it.fake.playerSets("Tooltip", "cardCut", true)
        it.session:flush(1)
        assert.is_false(it.held("cardCut"))
        assert.is_true(it.held("cardLight"))
        assert.equals("player", it.ns.Tooltips.Overruled("corners"))
        it.build(card.tip)
        assert.equals(0, card.shell.opts.cornerPx)
        assert.equals(12, card.cut)

        it.ns.Tooltips.TakeBack("corners")
        it.session:flush(1)
        assert.is_true(it.held("cardCut"))
        assert.equals(nil, it.ns.Tooltips.Overruled("corners"))
        it.fake.playerSets("Tooltip", "cardCut", true)
        it.session:flush(1)
        it.ns.Set("tooltips.corners", 16)
        it.session:flush(1)
        assert.is_true(it.held("cardCut"))
        assert.equals(0, #it.seen)
    end)

    it("stay as they are when another plugin holds them", function()
        local it = boot({ on = true }, function(it)
            it.fake.otherHolds["Tooltip.cardCut"] = true
        end)
        assert.is_true(it.held("cardLight"))
        assert.equals("plugin", it.ns.Tooltips.Overruled("corners"))
        local card = it.build()
        assert.equals(0, card.shell.opts.cornerPx)
    end)
end)

describe("round corners on tooltips", function()
    it("are laid out again only for a card of another size", function()
        local it = boot({ on = true, corners = 24 })
        local tip = Card.tip(it.env)
        it.Panel.wide, it.Panel.high = 300, 30
        local card = it.build(tip)
        assert.equals(15, card.shell.radius)
        it.Panel.high = 200
        it.build(tip)
        assert.equals(24, card.shell.radius)
        local before = it.layouts
        it.Panel.high = 260
        it.build(tip)
        assert.equals(before, it.layouts)
        it.Panel.high = 30
        it.build(tip)
        assert.equals(15, card.shell.radius)
        assert.equals(0, #it.seen)
    end)

    it("are on a card that is only a frame too", function()
        local it = boot({ on = true })
        local card = Card.build(it.dui, it.Panel, Card.tip(it.env))
        assert.equals(12, card.shell.radius)
    end)

    it("keep the corner pieces over the card, after a loan too, until the look stops", function()
        local it = boot({ on = true })
        local card = it.build()
        local function above()
            return card.shell.over:GetFrameLevel() - card:GetFrameLevel()
        end
        assert.equals(1, above())
        it.build(card.tip)
        assert.equals(1, above())
        local tip = card.tip
        card.tip = Card.tip(it.env) -- DaylightUI lends it to a fading copy
        card.tip:SetFrameLevel(40)
        it.Panel.Level(card)
        assert.equals(1, above())
        card.tip = tip
        it.Panel.Level(card)
        assert.equals(1, above())
        it.ns.Set("tooltips.on", false)
        assert.equals(0, above())
        assert.equals(0, card.shell.opts.cornerPx)
        assert.equals(0, card.shell.radius)
    end)

    it("leave DaylightUI's cut at 0", function()
        local it = boot({ on = true, corners = 0 })
        local card = it.build()
        assert.equals(12, card.cut)
        assert.equals(0, card.shell.opts.cornerPx)
    end)

    it("have the wash inside the border", function()
        local it = boot({ on = true })
        local card = it.build(nil, fillWith(it, "Aria"))
        local _, _, _, x, y = card.wash[1]:GetPoint(1)
        assert.equals("8 -8", x .. " " .. y)
    end)

    it("end DaylightUI's line where the curve begins, when it stays", function()
        local it = boot({ on = true, topLine = true, corners = 16 })
        local card = it.build(nil, fillWith(it, "Aria"))
        local _, _, _, left = card.light[1]:GetPoint(1)
        assert.equals(16, left)
        assert.equals(0, #it.seen)
    end)

    it("are on the page's example also while the look cannot run", function()
        local it = boot({ on = true }, function(it)
            it.fake.tooltipStyle = "simple"
        end)
        assert.is_false(it.held("cardCut"))
        local card = it.Panel.For(it.env.CreateFrame("Frame", nil, it.env.UIParent))
        local function draw(who)
            it.ns.Tooltips.Own(card, who)
            it.Panel.Begin(card, "unit", { { 1, 0, 0 }, { 0, 0, 1 } })
            it.Panel.Finish(card)
            it.ns.Tooltips.Example(card)
        end
        draw({ kind = "unit", unit = "player", player = true, self = true, friend = true, look = "player" })
        assert.equals(12, card.shell.radius)
        assert.is_false(card.light[1]:IsShown())
        draw(nil)
        assert.equals(0, card.shell.radius)
        assert.is_true(card.light[1]:IsShown())
        assert.equals(0, #it.seen)
    end)
end)

describe("the words on tooltips", function()
    local LAST = "Aria |cff112233Dawn|r"

    it("are DaylightUI's until a color is picked", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover = "MAGE"
        local card = it.build(nil, fillWith(it, LAST))
        assert.equals(LAST, card.items[1].title:GetText())
        assert.equals("1.0 1.0 1.0", color(card.items[1].title))
        assert.equals("1.0 1.0 1.0", color(card.items[2].label))
    end)

    it("give the whole name one color, both words of it", function()
        local it = boot({ on = true, nameColor = "class" })
        it.env.UnitIsPlayer = function()
            return true
        end
        it.world.classBase.mouseover = "MAGE"
        local card = it.build(nil, fillWith(it, LAST))
        assert.equals("Aria Dawn", card.items[1].title:GetText())
        assert.equals("0.1 0.2 0.3", color(card.items[1].title))
    end)

    it("give a creature's name the color of its mood", function()
        local it = boot({ on = true, nameColor = "class" })
        it.env.UnitIsPlayer = function()
            return false
        end
        it.world.reactions = { mouseover = 2 }
        local card = it.build(nil, fillWith(it, "Wolf"))
        assert.equals("0.2 0.0 0.0", color(card.items[1].title))
        it.world.reactions.mouseover = Harness.secret(2)
        card = it.build(nil, fillWith(it, "Wolf"))
        assert.equals("1.0 1.0 1.0", color(card.items[1].title))
        assert.equals(0, #it.seen)
    end)

    it("never read a secret name", function()
        local own = { on = true, nameColor = "own", nameTint = { 0.5, 0.6, 0.7 }, nameCaps = true }
        local it = boot(own)
        local secret = Harness.secret("Aria |cff112233Dawn|r")
        local card = it.build(nil, fillWith(it, secret))
        assert.equals(secret, card.items[1].title:GetText())
        assert.equals("0.5 0.6 0.7", color(card.items[1].title))
        assert.equals(0, #it.seen)
    end)

    it("have a color for each part", function()
        local it = boot({
            on = true,
            labelColor = "own",
            labelTint = { 0.1, 0.1, 0.1 },
            valueColor = "own",
            valueTint = { 0.2, 0.2, 0.2 },
            smallColor = "own",
            smallTint = { 0.3, 0.3, 0.3 },
        })
        local card = it.build(nil, fillWith(it, "Aria"))
        assert.equals("1.0 1.0 1.0", color(card.items[1].title))
        assert.equals("0.3 0.3 0.3", color(card.items[1].sub))
        assert.equals("0.3 0.3 0.3", color(card.items[1].tags[1].text))
        assert.equals("0.1 0.1 0.1", color(card.items[2].label))
        assert.equals("0.2 0.2 0.2", color(card.items[2].value))
    end)

    it("leave an item's name its quality", function()
        local it = boot({ on = true, nameColor = "own", nameTint = { 0.5, 0.5, 0.5 }, nameCaps = true })
        local card = it.build(nil, function(p)
            p.kind = "item"
            it.Panel.Header(p, { title = "Sword", titleColor = { 0, 1, 0 } })
        end, { kind = "item", link = "item:1" })
        assert.equals("Sword", card.items[1].title:GetText())
        assert.equals("0.0 1.0 0.0", color(card.items[1].title))
    end)

    it("write a name in capitals, but not its color codes, and keep DaylightUI's words", function()
        local it = boot({ on = true, nameCaps = true })
        local mine = { title = LAST }
        local card = it.build(nil, function(p)
            p.kind = "unit"
            it.Panel.Header(p, mine)
        end)
        assert.equals("ARIA |cff112233DAWN|r", card.items[1].title:GetText())
        assert.equals(LAST, mine.title)
    end)

    it("leave DaylightUI's own example alone", function()
        local it = boot({ on = true, nameCaps = true })
        local card = it.build(it.env.CreateFrame("Frame", nil, it.env.UIParent), fillWith(it, "Aria"))
        assert.equals("Aria", card.items[1].title:GetText())
    end)

    it("come through an error of ours", function()
        local it = boot({ on = true, nameCaps = true }, function(it)
            it.dui.Style.Upper = function()
                error("no capitals")
            end
        end)
        local card = it.build(nil, fillWith(it, "Aria"))
        assert.equals("Aria", card.items[1].title:GetText())
        assert.equals(1, #it.seen)
        it.session:flush(1)
        assert.is_false(it.held("cardCut"))
        assert.is_false(it.held("cardLight"))
        assert.equals(0, card.shell.opts.cornerPx)
        it.build(card.tip, fillWith(it, "Aria"))
        assert.equals(1, #it.seen)
    end)
end)
