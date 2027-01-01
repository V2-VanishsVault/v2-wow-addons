-- What Lustre adds to DaylightUI's tooltips (Tooltips/Tooltips.lua, ADR-0153): that nothing of ours runs while they are off,
-- what each card gets, that an old picture never stays on a card, secret answers, who draws, and an error. Cards are
-- plain frames here; how it looks is judged in the game.
local Card = dofile("tests/stubs/tooltipcard.lua")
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
    -- icon: of its header.
    function it.build(card, info, icon)
        it.Panel.Begin(card, "unit")
        if info then
            local art = icon and env.CreateFrame("Frame"):CreateTexture()
            if art then
                art.GetTexture = function()
                    return icon
                end
            end
            dui.fake.paint("tooltip", card, { panel = card, icon = art }, info)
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
        assert.equals("true 0.20 0.40 0.60 0.50", look())
        it.ns.Set("tooltips.opacity", 1)
        it.ns.Set("tooltips.color", "accent")
        assert.equals("true 0.90 0.60 0.30 1.00", look())
        it.ns.Set("tooltips.color", "own")
        assert.equals("false 1.00 1.00 1.00 1.00", look())
        for damaged, alpha in pairs({ [400] = "1.00", much = "0.50" }) do
            it.ns.Set("tooltips.opacity", damaged)
            assert.equals("false 1.00 1.00 1.00 " .. alpha, look())
        end
        it.ns.Set("tooltips.opacity", 0)
        it.build(card, UNIT)
        assert.is_false(it.shown(card))
        it.ns.Set("tooltips.opacity", 0.5)
        it.ns.Set("tooltips.picture", false)
        it.build(card, UNIT)
        assert.is_false(it.shown(card))
    end)

    it("do not read the strength of older versions", function()
        local it = boot({ on = true, strength = 30 })
        it.world.classBase.mouseover = "MAGE"
        local card = it.card()
        it.build(card, UNIT)
        assert.equals(0.5, card.art:GetAlpha())
        assert.equals(0, #it.seen)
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

    it("stay as they are when a card is painted again after its unit has left", function()
        local it = boot({ on = true })
        it.world.classBase.mouseover, it.world.guids = "MAGE", { mouseover = "Player-1" }
        local card = it.card()
        it.build(card, UNIT)
        local file = card.art:GetTexture()
        for _, leave in ipairs({
            function()
                it.world.gone = { mouseover = true }
            end,
            function()
                it.world.gone = nil
                it.world.guids.mouseover, it.world.classBase.mouseover = "Creature-2", nil
            end,
        }) do
            leave()
            it.fake.paint("tooltip", card, { panel = card }, UNIT)
            assert.is_true(it.shown(card))
            assert.equals(file, card.art:GetTexture())
        end
        it.build(card, UNIT) -- a new card of whoever is there now
        assert.is_false(it.shown(card))
        assert.equals(0, #it.seen)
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
            local function none(why, info, icon)
                it.build(card, info or UNIT, icon)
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
            none("no icon", { kind = "spell", spellID = 7 })
            none("secret icon", { kind = "spell", spellID = 7 }, Harness.secret(222))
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

    it("are the portrait of an elite, a rare and a boss, and of other creatures only if wanted", function()
        local it = boot({ on = true })
        local function seen(rank)
            it.world.classifications.mouseover = rank
            local card = it.card()
            it.build(card, UNIT)
            return it.shown(card) and card.art._portrait or nil, card
        end
        for _, rank in ipairs({ "elite", "worldboss", "rare", "rareelite" }) do
            local unit, card = seen(rank)
            assert.equals("mouseover", unit)
            assert.equals(nil, card.art:GetTexture()) -- no dragon behind the text
            assert.is_true(card.art._square)
            assert.is_false(card.art._desaturated)
        end
        for _, rank in ipairs({ "normal", "trivial", "minus" }) do
            assert.equals(nil, (seen(rank)))
        end
        it.ns.Set("tooltips.creaturePicture", "all")
        assert.equals("mouseover", (seen("normal")))
        it.ns.Set("tooltips.creaturePicture", "none")
        assert.equals(nil, (seen("elite")))
        assert.equals(0, #it.seen)
    end)

    it("are the portrait of a player who wants it, and the class of one too far away", function()
        local it = boot({ on = true, playerPicture = "face" })
        it.world.classBase.mouseover = "MAGE"
        local card = it.card(300)
        it.build(card, UNIT)
        assert.equals("mouseover", card.art._portrait)
        -- The mask is clear in its left third: it starts to show where the portrait begins.
        assert.equals(225, math.floor(card.art:GetMaskTexture(1):GetWidth() + 0.5))
        it.world.unseen = { mouseover = true }
        it.build(card, UNIT)
        assert.equals(nil, card.art._portrait)
        assert.truthy(card.art:GetTexture():find("circles", 1, true))
        it.ns.Set("tooltips.picture", false)
        it.build(card, UNIT)
        assert.is_false(it.shown(card))
    end)

    it("are as large as picked", function()
        local it = boot({ on = true, pictureSize = 0.6 })
        it.world.classBase.mouseover = "MAGE"
        local card = it.card(300)
        it.build(card, UNIT)
        assert.equals(90, card.art:GetHeight())
        it.ns.Set("tooltips.pictureSize", 9)
        it.build(card, UNIT)
        assert.equals(210, math.floor(card.art:GetHeight() + 0.5))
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
        it.build(card, spell, 222) -- the one on the card: a macro's spellID is the number of the macro
        assert.equals(222, card.art:GetTexture())
        it.world.classBase.mouseover = "MAGE" -- and the whole picture again after an icon
        it.build(card, UNIT)
        assert.equals(0, card.art._texCoord[1])
        assert.is_true(card.art._desaturated)
    end)

    it("are a gold ! on what counts for a quest, which no edge fades and which fits into the card", function()
        local it = boot({ on = true })
        local card = it.card()
        local function tell(data)
            card.tip = {
                IsObjectType = function(_, kind)
                    return kind == "GameTooltip"
                end,
                GetPrimaryTooltipData = function()
                    return data
                end,
            }
            it.build(card, { kind = "other" })
            return it.shown(card) and tostring(card.art:GetTexture())
        end
        local quest = { type = 4, lines = { { leftText = "Crate" }, { type = 8, leftText = "0/5" } } }
        assert.truthy(tell(quest):find("tooltip.quest"))
        assert.is_true(card.art:GetHeight() <= card:GetHeight())
        assert.truthy(tell({ type = 23, lines = {} }):find("tooltip.quest"))
        assert.is_false(tell({ type = 4, lines = {} }))
        it.ns.Set("tooltips.icon", true) -- the large icon of an object comes after the !
        assert.truthy(tell(quest):find("tooltip.quest"))
        assert.truthy(tell({ type = 4, lines = {} }):find("Gear", 1, true))
        it.ns.Set("tooltips.quest", false)
        assert.truthy(tell(quest):find("Gear", 1, true))
        it.ns.Set("tooltips.objects", false)
        assert.is_false(tell(quest))
        assert.is_false(tell(nil))
    end)

    it(
        "go by what an object needs, not by a quest's words, and outlast the game's data while the tooltip fades",
        function()
            local it = boot({ on = true })
            it.env.C_TradeSkillUI = {
                GetProfessionInfoBySkillLineID = function(id)
                    return { professionName = id == 186 and "Mining" or "" }
                end,
            }
            local card, data, title = it.card(), nil, "Crate"
            card.tip = {
                IsObjectType = function()
                    return true
                end,
                GetPrimaryTooltipData = function()
                    return data
                end,
                GetLeftLine = function()
                    return {
                        GetText = function()
                            return title
                        end,
                    }
                end,
            }
            local function thing()
                return it.ns.Tooltips.Thing(card)
            end
            data =
                { type = 4, lines = { { leftText = "Crate" }, { type = 17, leftText = "Trouble at the Mining Camp" } } }
            assert.truthy(thing().icon:find("Gear", 1, true))
            assert.is_true(thing().quest)
            data.lines[3] = { leftText = "Requires Mining" }
            assert.truthy(thing().icon:find("Mining", 1, true))
            data = nil
            assert.truthy(thing().icon:find("Mining", 1, true))
            assert.is_true(thing().quest)
            title = "Something else"
            assert.same({}, thing())
        end
    )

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

    it("stop alone after an error of theirs, with one report", function()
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
        assert.equals(2, it.painters() + it.hooks()) -- the other pieces go on
        assert.equals("rich", it.ns.Tooltips.Status())
        assert.equals("the picture behind the text", table.concat(it.ns.Tooltips.Broken(), ", "))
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

describe("A portrait that comes late", function()
    local function rare(opts)
        local it = boot({ on = true }, opts)
        it.session:flush(1) -- the card takes its holds a frame later
        it.world.classifications.mouseover = "rare"
        it.world.guids = { mouseover = "Creature-1" }
        it.unitCard = it.card()
        it.build(it.unitCard, UNIT)
        return it, it.unitCard.art
    end

    it("is asked for a few times more, by one timer at a time, and then no more", function()
        local it, art = rare()
        assert.equals(1, art._portraits)
        it.build(it.unitCard, UNIT) -- a second build while the timer waits
        assert.equals(1, #it.world.timers)
        for i = 1, 5 do -- that timer, and the four of the second build
            it.session:flush(1)
            assert.equals(2 + i, art._portraits)
        end
        assert.equals(0, #it.world.timers)
        assert.equals(0, #it.seen)
    end)

    it("is left alone once the card shows something else, the unit is gone or is another", function()
        for _, change in ipairs({
            function(it)
                it.build(it.unitCard, { kind = "item", link = "item:1" })
            end,
            function(it)
                it.build(it.unitCard) -- only a frame
            end,
            function(it)
                it.world.gone = { mouseover = true }
            end,
            function(it)
                it.world.guids.mouseover = "Creature-2"
            end,
            function(it)
                it.unitCard:Hide()
            end,
            function(it)
                it.ns.Set("tooltips.on", false)
            end,
        }) do
            local it, art = rare()
            change(it)
            for _ = 1, 5 do
                it.session:flush(1)
            end
            assert.equals(1, art._portraits)
            assert.equals(0, #it.seen)
        end
    end)

    it("comes with DaylightUI's own, but not with those of other units", function()
        local it, art = rare({
            before = function(new)
                new.Panel.RedrawPortrait = function() end
            end,
        })
        local function redraw(only)
            local was = art._portraits
            it.Panel.RedrawPortrait(it.unitCard, only)
            return art._portraits - was
        end
        assert.equals(1, redraw())
        assert.equals(1, redraw("mouseover"))
        assert.equals(0, redraw("nameplate3"))
        it.world.same = { nameplate3 = "mouseover" }
        assert.equals(1, redraw("nameplate3"))
        it.world.same = { nameplate3 = Harness.secret(true) } -- cannot be told: better once too often
        assert.equals(1, redraw("nameplate3"))
        it.Panel.RedrawPortrait(nil)
        assert.equals(0, #it.seen)
    end)
end)

describe("The pieces of Lustre's tooltips", function()
    -- One piece that writes down what it is told. broken = the function with an error.
    local function probe(broken, opts)
        opts = opts or {}
        local told, kept = {}, {}
        local it = boot(opts.saved or { on = true }, {
            before = function(new)
                local piece = { field = "probeError", label = "the probe" }
                for _, name in ipairs({ "Start", "Stop", "Begin", "Paint", "Example" }) do
                    piece[name] = function(...)
                        told[#told + 1] = name
                        kept[name] = { ... }
                        if name == broken then
                            error("a broken " .. name)
                        end
                    end
                end
                new.guard = new.ns.Tooltips.Add(piece)
            end,
        })
        it.told, it.kept = told, kept
        function it.words()
            local words = table.concat(told, " ")
            for i = #told, 1, -1 do
                told[i] = nil
            end
            return words
        end
        return it
    end

    it("start, begin, paint and stop in order", function()
        local it = probe()
        assert.equals("Start", it.words())
        assert.equals(it.Panel, it.kept.Start[1])
        local card = it.card()
        it.build(card, UNIT)
        assert.equals("Begin Paint", it.words())
        it.fake.paint("tooltip", card, { panel = card }, UNIT) -- once more on the same card
        assert.equals("Begin Paint", it.words())
        it.fake.paint("tooltip", card, { panel = card })
        assert.equals("Begin", it.words())
        it.build(card)
        assert.equals("Begin", it.words())
        it.ns.Set("tooltips.on", false)
        assert.equals("Stop", it.words())
        it.build(card, UNIT)
        assert.equals("", it.words())
    end)

    it("are not asked anything while the look is off", function()
        local it = probe(nil, { saved = { on = false } })
        it.build(it.card(), UNIT)
        assert.equals("", it.words())
        assert.is_false(it.ns.Tooltips.Running())
    end)

    it("stop alone after an error, in each of their functions", function()
        for _, name in ipairs({ "Start", "Begin", "Paint" }) do
            local it = probe(name)
            it.world.classBase.mouseover = "MAGE"
            local card = it.card()
            it.build(card, UNIT)
            it.build(card, UNIT)
            assert.equals(1, #it.seen)
            assert.truthy(it.seen[1]:find("a broken " .. name, 1, true))
            assert.is_true(it.shown(card)) -- the picture goes on
            assert.equals("the probe", table.concat(it.ns.Tooltips.Broken(), ", "))
            assert.truthy(it.words():find("Stop$"))
        end
    end)

    it("are told who the card is about", function()
        local it = probe()
        local world = it.world
        local function who(change)
            world.classBase, world.classifications, world.friends, world.bosses, world.same = {}, {}, {}, {}, {}
            change()
            it.build(it.card(), UNIT)
            return it.kept.Paint[4]
        end
        local function words(w)
            local out = {}
            for _, key in ipairs({ "player", "self", "friend", "look", "class", "rank" }) do
                out[#out + 1] = tostring(w[key])
            end
            return table.concat(out, " ")
        end
        assert.equals(
            "true true true player MAGE nil",
            words(who(function()
                world.classBase.mouseover, world.same.mouseover = "MAGE", "player"
            end))
        )
        assert.equals(
            "true false true player MAGE nil",
            words(who(function()
                world.classBase.mouseover, world.friends.mouseover = "MAGE", true
            end))
        )
        assert.equals(
            "true false false target MAGE nil",
            words(who(function()
                world.classBase.mouseover = "MAGE"
            end))
        )
        assert.equals(
            "false false true target nil nil",
            words(who(function()
                world.friends.mouseover = true -- a friendly creature
            end))
        )
        for rank, word in pairs({ worldboss = "boss", rare = "rare", rareelite = "rare", elite = "elite" }) do
            assert.equals(
                word,
                who(function()
                    world.classifications.mouseover = rank
                end).rank
            )
        end
        assert.equals(
            "boss", -- a boss of a dungeon reads as an elite
            who(function()
                world.classifications.mouseover, world.bosses.mouseover = "elite", true
            end).rank
        )
        assert.equals(
            "elite",
            who(function()
                world.classifications.mouseover, world.bosses.mouseover = "elite", Harness.secret(true)
            end).rank
        )
        assert.equals(
            "true nil nil target nil nil",
            words(who(function()
                world.classBase.mouseover = Harness.secret("MAGE")
                world.friends.mouseover = Harness.secret(true)
                world.same.mouseover = Harness.secret(true)
            end))
        )
        assert.equals(0, #it.seen)
    end)

    it("can tell a late answer that came too late", function()
        local it = probe()
        local Tooltips, card = it.ns.Tooltips, it.card()
        it.build(card, UNIT)
        local serial = Tooltips.Serial(card)
        assert.is_true(Tooltips.Same(card, serial))
        it.build(card, UNIT)
        assert.is_false(Tooltips.Same(card, serial))
        serial = Tooltips.Serial(card)
        card:Hide()
        assert.is_false(Tooltips.Same(card, serial))
    end)

    it("draw the card of the page with its own who, also while the look is off", function()
        local it = probe(nil, { saved = { on = false } })
        local Tooltips, card = it.ns.Tooltips, it.card()
        local made = { kind = "unit", player = true, class = "MAGE" }
        assert.equals(nil, Tooltips.Place(card))
        Tooltips.Own(card, made)
        assert.equals("page", Tooltips.Place(card))
        assert.equals(made, Tooltips.Made(card))
        Tooltips.Example(card)
        assert.equals("Begin Example", it.words())
        assert.equals(card, it.kept.Example[2].panel)
        assert.equals(made, it.kept.Example[3])
        assert.is_true(it.shown(card))
        Tooltips.Own(card)
        Tooltips.Example(card)
        assert.equals("Begin", it.words())
        assert.is_false(it.shown(card))
        assert.equals("page", Tooltips.Place(card))
    end)

    it("work on a card built as DaylightUI builds it", function()
        local it = probe()
        it.ns.Set("tooltips.on", false)
        local Panel = Card.install(it.env, it.dui)
        it.ns.Set("tooltips.on", true)
        it.words()
        it.world.classBase.mouseover = "MAGE"
        local tip = Card.tip(it.env)
        local function fill(card)
            Panel.Header(card, { icon = 1, title = "Wren" })
            Panel.Bar(card, { value = 1, max = 2 })
        end
        local card = Card.build(it.dui, Panel, tip, UNIT, fill)
        assert.equals("Begin Begin Paint", it.words())
        assert.equals("game", it.ns.Tooltips.Place(card))
        assert.equals(card.items[1].icon.art, it.kept.Paint[2].icon)
        Card.build(it.dui, Panel, tip)
        assert.equals("Begin", it.words())
        assert.equals(0, #it.seen)
    end)
end)
