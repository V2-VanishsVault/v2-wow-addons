-- The pictures on DaylightUI's tooltips (Tooltips/Tooltips.lua, ADR-0153): that nothing of ours runs while they are off,
-- what each card gets, that an old picture never stays on a card, secret answers, who draws, and an error. Cards are
-- plain frames here; how it looks is judged in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local COLOR = { 0.2, 0.4, 0.6 } -- of every class here

-- saved = the player's tooltips settings. opts: style = DaylightUI's answer; panel = false: no RichPanel.
local function boot(saved, opts)
    opts = opts or {}
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {} }
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    env.C_Item = {
        GetItemIconByID = function(link)
            return link == "item:1" and 111 or nil
        end,
    }
    env.C_Spell = {
        GetSpellTexture = function(spell)
            if spell == 7 then
                return 222, 222
            end
        end,
    }
    world.classBase, world.classifications = {}, {}
    local dui = Daylight.install(session, { saved = { Lustre = { tooltips = saved } } })
    it.dui, it.fake = dui, dui.fake
    dui.fake.tooltipStyle = opts.style
    dui.API.ClassColor = function()
        return COLOR[1], COLOR[2], COLOR[3]
    end
    it.begun = 0
    it.Panel = {
        Begin = function()
            it.begun = it.begun + 1
        end,
    }
    it.begin = it.Panel.Begin
    dui.fake.addScope("Tooltip", { style = "rich" })
    dui.fake.modules.Tooltip.ns = { RichPanel = opts.panel ~= false and it.Panel or nil }

    it.textures = 0
    function it.card(width)
        local card = env.CreateFrame("Frame", nil, env.UIParent)
        card:SetSize(width or 300, 200)
        local make = card.CreateTexture
        function card.CreateTexture(...)
            it.textures = it.textures + 1
            card.art = make(...)
            return card.art
        end
        return card
    end
    -- DaylightUI builds a card and lets its painters at it. Without info it is a card that is only a frame.
    function it.build(card, info)
        it.Panel.Begin(card, "unit")
        if info then
            dui.fake.paint("tooltip", card, { panel = card }, info)
        end
    end
    function it.shown(card)
        return card.art ~= nil and card.art:IsShown()
    end
    function it.painters()
        local count = 0
        for _, painter in ipairs(dui.fake.painters) do
            count = count + (painter.kind == "tooltip" and not painter.dead and 1 or 0)
        end
        return count
    end
    function it.hooks()
        local count = 0
        for _, hook in ipairs(dui.fake.hooks) do
            count = count + (hook.tbl == it.Panel and not hook.dead and 1 or 0)
        end
        return count
    end
    it.ns = session:load("Lustre")
    if opts.before then
        opts.before(it)
    end
    dui.fake.login()
    return it
end

local UNIT = { kind = "unit", unit = "mouseover" }

describe("Lustre's pictures on tooltips", function()
    it("leave everything alone while they are off, and after they were on", function()
        local it = boot()
        assert.equals(false, it.ns.Get("tooltips.on"))
        it.world.classBase.mouseover = "MAGE"
        local card = it.card()
        it.build(card, UNIT)
        assert.equals(0, it.painters() + it.hooks() + it.textures)
        assert.equals(it.begin, it.Panel.Begin)

        it.ns.Set("tooltips.on", true)
        assert.equals(1, it.painters())
        assert.equals(1, it.hooks())
        it.build(card, UNIT)
        assert.is_true(it.shown(card))
        it.ns.Set("tooltips.on", false)
        assert.equals(0, it.painters() + it.hooks())
        assert.is_false(it.shown(card))
        it.build(card, UNIT)
        assert.is_false(it.shown(card))
        assert.equals(0, #it.seen)
    end)

    it("give each class its own picture, from a file that is there", function()
        local it = boot({ on = true })
        local files = {}
        for _, class in ipairs(CLASSES) do
            it.world.classBase.mouseover = class
            local card = it.card()
            it.build(card, UNIT)
            assert.is_true(it.shown(card), class)
            local file = card.art:GetTexture()
            assert.equals(nil, files[file])
            files[file] = class
            local path = string.gsub(string.gsub(file, "^Interface\\AddOns", "addons"), "\\", "/")
            assert(io.open(path, "rb"), "no file " .. path):close()
        end
        assert.equals(#CLASSES, #it.ns.Tooltips.PICTURES)
        assert(io.open("addons/Lustre/Textures/tooltip/edge.png", "rb")):close()
    end)

    it("lie under the words, with two soft masks, as high as half the card's width", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover = "MAGE"
        local card = it.card(260)
        it.build(card, UNIT)
        local layer, sub = card.art:GetDrawLayer()
        assert.equals("BACKGROUND/0", layer .. "/" .. sub)
        assert.equals(2, card.art:GetNumMaskTextures())
        for i = 1, 2 do
            local mask = card.art:GetMaskTexture(i)
            assert.truthy(mask:GetTexture():find("tooltip\\edge.png", 1, true))
            assert.equals("CLAMPTOBLACKADDITIVE", mask._wrap[1])
        end
        assert.equals(130, card.art:GetHeight())
        assert.equals(130, card.art:GetMaskTexture(1):GetHeight())
        local wide = it.card(390) -- a square one is never higher than this
        it.build(wide, UNIT)
        assert.equals(150, wide.art:GetHeight())
    end)

    it("fill the card's width once a picture is as wide as the card", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover = "MAGE"
        for _, picture in ipairs(it.ns.Tooltips.PICTURES) do
            picture.square = nil
        end
        local card = it.card(390)
        it.build(card, UNIT)
        assert.equals(195, card.art:GetHeight())
        assert.equals(2, card.art:GetNumPoints())
    end)

    it("make no second texture for the same card", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover = "MAGE"
        local card = it.card()
        for _ = 1, 5 do
            it.build(card, UNIT)
        end
        assert.equals(1, it.textures)
        assert.equals(2, card.art:GetNumMaskTextures())
    end)

    it("take the color and the strength that are picked", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover = "MAGE"
        local card = it.card()
        local function look()
            it.build(card, UNIT)
            local r, g, b = card.art:GetVertexColor()
            return string.format(
                "%s %.2f %.2f %.2f %.2f",
                tostring(card.art._desaturated),
                r,
                g,
                b,
                card.art:GetAlpha()
            )
        end
        assert.equals("true 0.20 0.40 0.60 0.20", look())
        it.ns.Set("tooltips.strength", 30)
        it.ns.Set("tooltips.color", "accent")
        assert.equals("true 0.90 0.60 0.30 0.30", look())
        it.ns.Set("tooltips.color", "own")
        assert.equals("false 1.00 1.00 1.00 0.30", look())
        it.ns.Set("tooltips.strength", 400) -- damaged settings never cover the words
        assert.equals("false 1.00 1.00 1.00 0.30", look())
        it.ns.Set("tooltips.picture", false)
        it.build(card, UNIT)
        assert.is_false(it.shown(card))
    end)

    it("use one color of an accent with a gradient, its middle", function()
        local it = boot({ on = true, color = "accent" })
        it.fake.general.accentStops = { { 0, 0, 0 }, { 1, 0.5, 0 } }
        it.world.classBase.mouseover = "MAGE"
        local card = it.card()
        it.build(card, UNIT)
        local r, g, b = card.art:GetVertexColor()
        assert.equals("0.50 0.25 0.00", string.format("%.2f %.2f %.2f", r, g, b))
        assert.equals(nil, card.art._gradient)
    end)

    it("never stay on a card that shows something else now", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover = "MAGE"
        local card = it.card()
        for _, after in ipairs({ { kind = "item", link = "item:1" }, { kind = "other" }, false }) do
            it.build(card, UNIT)
            assert.is_true(it.shown(card))
            it.build(card, after) -- false: a card that is only a frame, which is no paint at all
            assert.is_false(it.shown(card))
        end
    end)

    it("skip the cards there are when they start, and a paint without info", function()
        local it
        it = boot({ on = true }, {
            before = function(new)
                new.world.classBase.mouseover = "MAGE"
                new.old = new.card()
                new.fake.frames.tooltip = { { frame = new.old, parts = { panel = new.old } } }
            end,
        })
        assert.is_false(it.shown(it.old))
        it.fake.paint("tooltip", it.old, { panel = it.old })
        assert.is_false(it.shown(it.old))
        assert.equals(0, #it.seen)
    end)

    it("draw nothing for what the game keeps secret or does not say", function()
        for _, secretTypes in ipairs({ false, true }) do
            local it = boot({ on = true, icon = true })
            it.world.secretTypes = secretTypes
            local card = it.card()
            local function none(why, info)
                it.build(card, info or UNIT)
                assert.is_false(it.shown(card), why)
                assert.equals("", table.concat(it.seen, "\n"))
            end
            it.world.classBase.mouseover = Harness.secret("MAGE")
            none("secret class")
            it.world.classBase.mouseover = "TINKER"
            none("unknown class")
            it.world.classBase.mouseover = nil
            it.world.classifications.mouseover = Harness.secret("elite")
            none("secret rank")
            it.env.UnitIsPlayer = function()
                return true
            end
            none("no class")
            it.env.UnitIsPlayer = function()
                return Harness.secret(true)
            end
            none("secret player")
            none("no unit", { kind = "unit" })
            none("no link", { kind = "item" })
            none("no spell", { kind = "spell" })
            none("unknown spell", { kind = "spell", spellID = 8 })
            it.env.C_Spell.GetSpellTexture = function()
                return Harness.secret(222)
            end
            none("secret icon", { kind = "spell", spellID = 7 })
        end
    end)

    it("are 150 high when the card's width is secret", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover = "MAGE"
        local card = it.card()
        card.GetWidth = function()
            return Harness.secret(300)
        end
        it.build(card, UNIT)
        assert.equals(150, card.art:GetHeight())
        assert.equals(0, #it.seen)
    end)

    it("end inside the border, however wide it is", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover = "MAGE"
        it.fake.general.borderPx = 6
        local card = it.card()
        it.build(card, UNIT)
        local point, _, _, x, y = card.art:GetPoint(1)
        assert.equals("TOPRIGHT -6 -6", string.format("%s %d %d", point, x, y))
        it.dui.Style.BorderPx = nil -- a DaylightUI without it
        it.build(card, UNIT)
        assert.equals(-1, (select(4, card.art:GetPoint(1))))
    end)

    it("are a dragon in the color of the rank, on no normal creature", function()
        local it = boot({ on = true })
        local seen = {}
        for _, rank in ipairs({ "elite", "worldboss", "rare", "rareelite", "normal", "trivial", "minus" }) do
            it.world.classifications.mouseover = rank
            local card = it.card()
            it.build(card, UNIT)
            if it.shown(card) then
                assert.truthy(card.art:GetTexture():find("ornament-drake-round.png", 1, true))
                seen[rank] = string.format("%.1f %.1f %.1f", card.art:GetVertexColor())
            end
        end
        assert.equals("1.0 0.9 0.1", seen.elite)
        assert.equals("0.9 0.2 0.2", string.gsub(seen.worldboss, "0%.3", "0.2"))
        assert.equals("0.8 0.8 0.9", seen.rare)
        assert.equals(seen.rare, seen.rareelite)
        assert.equals(nil, seen.normal or seen.trivial or seen.minus)
        it.ns.Set("tooltips.dragon", false)
        it.world.classifications.mouseover = "elite"
        local card = it.card()
        it.build(card, UNIT)
        assert.is_false(it.shown(card))
    end)

    it("are the icon of an item or a spell in its own colors, only when that is switched on", function()
        local it = boot({ on = true })
        local card = it.card()
        local item, spell = { kind = "item", link = "item:1" }, { kind = "spell", spellID = 7 }
        it.build(card, item)
        assert.is_false(it.shown(card))
        it.ns.Set("tooltips.icon", true)
        it.build(card, item)
        assert.equals(111, card.art:GetTexture())
        assert.is_false(card.art._desaturated)
        assert.equals(0.08, card.art._texCoord[1])
        it.build(card, spell)
        assert.equals(222, card.art:GetTexture())
        it.world.classBase.mouseover = "MAGE" -- and the whole picture again after an icon
        it.build(card, UNIT)
        assert.equals(0, card.art._texCoord[1])
        assert.is_true(card.art._desaturated)
    end)

    it("run only on DaylightUI's style Rich, and follow it", function()
        for _, style in ipairs({ "simple", false }) do
            local it = boot({ on = true }, { style = style })
            assert.equals(0, it.painters() + it.hooks())
            it.fake.tooltipStyle = "rich"
            it.fake.fire("TooltipStyleChanged", "rich")
            assert.equals(2, it.painters() + it.hooks())
            it.world.classBase.mouseover = "MAGE"
            local card = it.card()
            it.build(card, UNIT)
            it.fake.tooltipStyle = "simple"
            it.fake.fire("TooltipStyleChanged", "simple")
            assert.equals(0, it.painters() + it.hooks())
            assert.is_false(it.shown(card))
        end
    end)

    it("do nothing in a DaylightUI that is not as we know it, and say so", function()
        local it = boot({ on = true }, { panel = false })
        assert.equals(0, it.painters() + it.hooks())
        assert.equals("unknown", it.ns.Tooltips.Status())

        it = boot({ on = true }, {
            before = function(new)
                new.ns.me.Hook = function()
                    return false
                end
            end,
        })
        assert.equals(0, it.painters() + it.hooks())
        assert.equals("unknown", it.ns.Tooltips.Status())
        assert.equals(0, #it.seen)
    end)

    it("say who draws", function()
        local it = boot()
        local function status(style, loaded)
            it.fake.tooltipStyle = style
            it.world.loaded.PrettyTooltip, it.world.loaded.DaylightAurora = nil, nil
            for _, name in ipairs(loaded or {}) do
                it.world.loaded[name] = true
            end
            return it.ns.Tooltips.Status()
        end
        assert.equals("rich", status("rich"))
        assert.equals("simple", status("simple"))
        assert.equals("pretty", status(false, { "PrettyTooltip" }))
        assert.equals("aurora", status(false, { "DaylightAurora" }))
        assert.equals("off", status(false))
        it.world.loaded.DaylightUI_Tooltip = true
        assert.equals("off", status(false, { "DaylightAurora" }))
    end)

    it("stop after an error of ours, with one report", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover = "MAGE"
        local good, bad = it.card(), it.card()
        it.build(good, UNIT)
        it.dui.API.ClassColor = function()
            error("a broken color")
        end
        it.build(bad, UNIT)
        it.build(bad, UNIT)
        assert.equals(1, #it.seen)
        assert.truthy(it.seen[1]:find("a broken color", 1, true))
        assert.is_false(it.shown(good) or it.shown(bad))
        assert.equals(0, it.painters() + it.hooks())
        assert.equals("error", it.ns.Tooltips.Status())
    end)

    it("show in a fight too", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover = "MAGE"
        it.world.combat = true
        local card = it.card()
        it.build(card, UNIT)
        assert.is_true(it.shown(card))
        assert.equals(0, #it.seen)
    end)
end)
