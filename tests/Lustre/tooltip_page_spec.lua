-- The Tooltips page (Tooltips/Page.lua, ADR-0153): what it says about who draws, the button that picks DaylightUI's
-- style Rich, the example on a card of DaylightUI's, its rows, Undo and "Reset page".
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")

local PICTURE, EDGE = "circles\\", "Turn on Lustre's look"

-- opts: style = DaylightUI's answer; panel = false: without its card.
local function boot(saved, opts)
    opts = opts or {}
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env = session.env
    local it = { session = session, env = env, world = session.world, seen = {}, drawn = {} }
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    local dui = Daylight.install(session, { saved = { Lustre = { tooltips = saved } } })
    it.dui, it.fake = dui, dui.fake
    dui.fake.tooltipStyle = opts.style
    dui.fake.addScope("Tooltip", { style = opts.style or "rich" })
    dui.fake.addRow("Tooltip", { path = "style", type = "dropdown", choices = { "rich", "simple", "verysimple" } })
    -- DaylightUI's card, as far as the example calls it.
    local Panel = {}
    function Panel.For(holder)
        it.card = env.CreateFrame("Frame", nil, holder)
        return it.card
    end
    function Panel.Begin(card)
        assert(card == it.card)
        it.drawn = {}
    end
    for _, name in ipairs({ "Header", "Gap", "Row", "Bar" }) do
        Panel[name] = function(card, ...)
            assert(card == it.card)
            table.insert(it.drawn, { name, ... })
        end
    end
    function Panel.Finish(card)
        if it.breaks then
            error("another DaylightUI")
        end
        card:SetSize(300, 190)
    end
    it.Panel = Panel
    dui.fake.modules.Tooltip.ns = { RichPanel = opts.panel ~= false and Panel or nil }
    it.ns = session:load("Lustre")
    dui.fake.login()
    it.page = Pages.open(session, dui, "Lustre.tooltips")
    function it.pictures()
        it.page.refresh()
        return it.page.files(it.page.stage)
    end
    return it
end

describe("The Tooltips page", function()
    it("says why the look cannot show", function()
        local it = boot()
        local function why(style, loaded)
            it.fake.tooltipStyle = style
            it.world.loaded.PrettyTooltip, it.world.loaded.DaylightAurora = nil, nil
            if loaded then
                it.world.loaded[loaded] = true
            end
            return it.page.why()
        end
        assert.equals(nil, why("rich"))
        assert.equals("This look needs DaylightUI's tooltip style Rich.", why("simple"))
        assert.truthy(why(false, "PrettyTooltip"):find("PrettyTooltip draws your tooltips", 1, true))
        assert.truthy(why(false, "DaylightAurora"):find("Enable Aurora Tooltip", 1, true))
        assert.truthy(why(false):find("DaylightUI's tooltips are switched off", 1, true))
        it.Panel.Begin = nil
        assert.equals("This look does not work with this version of DaylightUI.", why("rich"))
        it.ns.tooltipsError = "x"
        assert.truthy(why("rich"):find("error in Lustre", 1, true))
    end)

    it("turns DaylightUI's tooltips on with its own switch, and then asks for the reload", function()
        local it = boot(nil, { style = false })
        local state, asked = "off", {}
        it.dui.Options = it.dui.Options or {}
        it.dui.Options.ModuleState = function(name)
            return name == "Tooltip" and state or nil
        end
        it.dui.Options.SetModule = function(name, on, done)
            asked[#asked + 1] = name .. "=" .. tostring(on)
            state = "on"
            done()
        end
        assert.truthy(it.page.why():find("switched off", 1, true))
        assert.equals(0, #asked)
        it.page.fix()
        assert.are.same({ "Tooltip=true" }, asked)
        assert.truthy(it.page.why():find("next reload", 1, true))
        assert.equals(false, it.page.fixButton:IsShown()) -- nothing is left to click
        assert.equals(0, #it.seen)
    end)

    it("picks DaylightUI's style Rich from the click alone, and Undo takes it back", function()
        local it = boot(nil, { style = "simple" })
        it.page.refresh()
        assert.equals(0, #it.fake.writes)
        it.page.fix()
        assert.equals(1, #it.fake.writes)
        assert.equals("Tooltip.style=rich", it.fake.writes[1].scope .. ".style=" .. it.fake.writes[1].value)
        it.page.click("Undo the last change")
        assert.equals("simple", it.dui.API.GetSetting("Tooltip", "style"))
    end)

    it("says it when DaylightUI refuses that", function()
        local it = boot(nil, { style = "simple" })
        it.fake.refuse["Tooltip.style"] = "locked"
        local said = {}
        it.ns.Say = function(words)
            said[#said + 1] = words
        end
        it.page.fix()
        assert.equals(1, #said)
        assert.truthy(said[1]:find("DaylightUI did not take that change", 1, true))
        assert.equals("simple", it.dui.API.GetSetting("Tooltip", "style"))
    end)

    it("shows DaylightUI's own card without a picture until the look is on", function()
        local it = boot()
        assert.truthy(it.page.now():find(EDGE, 1, true))
        assert.equals(nil, it.pictures():find(PICTURE, 1, true))
        assert.equals("Header", it.drawn[1][1])
        it.page.click("Lustre's look on tooltips")
        assert.equals(true, it.ns.Get("tooltips.on"))
        assert.truthy(it.pictures():find("warrior-swords", 1, true))
        it.ns.Set("tooltips.picture", false)
        assert.equals(nil, it.pictures():find(PICTURE, 1, true))
        assert.equals(0, #it.seen)
    end)

    it("follows the tiles of the classes and the color, and saves no class", function()
        local it = boot({ on = true })
        local seen = {}
        assert.equals(9, #it.page.tiles("Class in the example"))
        for _, name in ipairs(it.page.tiles("Class in the example")) do
            it.page.click("Class in the example", name)
            assert.equals(name, it.page.checked("Class in the example"))
            assert.equals(name, it.drawn[1][2].tags[1][1])
            seen[it.pictures()] = true
        end
        local count = 0
        for _ in pairs(seen) do
            count = count + 1
        end
        assert.equals(9, count)
        assert.equals(0, #it.fake.writes)
        assert.is_true(it.page.row("Undo the last change").item.disabled())
        local before = it.page.colors(it.page.stage, PICTURE)
        it.page.click("Color of the picture", "Accent")
        assert.equals("accent", it.ns.Get("tooltips.color"))
        assert.is_true(before ~= it.page.colors(it.page.stage, PICTURE))
    end)

    it("shows the card a change is seen on: a creature for the dragon, an item for the icon", function()
        local it = boot({ on = true })
        local function tags()
            return it.drawn[1][2].tags[1][1]
        end
        assert.equals("Player", it.page.checked("The example shows"))
        assert.equals("A player's tooltip", it.page.title())

        local shown = it.fake.openPage("Lustre.tooltips")
        local function flip(label, value)
            it.dui.Options.Set(shown, it.page.row(label).item, value)
        end
        flip("Dragon on elites, rares and bosses", false)
        assert.equals("Elite", it.page.checked("The example shows"))
        assert.equals(nil, it.pictures():find("ornament-drake", 1, true))
        assert.truthy(it.page.now():find("The dragon is off", 1, true))
        flip("Dragon on elites, rares and bosses", true)
        assert.truthy(it.pictures():find("ornament-drake", 1, true))
        assert.equals("An elite's tooltip", it.page.title())

        local colors = {}
        for _, name in ipairs({ "Elite", "Rare", "Boss" }) do
            it.page.click("The example shows", name)
            assert.equals(name, tags())
            colors[it.page.colors(it.page.stage, "ornament-drake")] = true
        end
        local count = 0
        for _ in pairs(colors) do
            count = count + 1
        end
        assert.equals(3, count)

        local function icons()
            local _, found = it.pictures():gsub("Lantern", "")
            return found
        end
        flip("Large icon on items and spells", true)
        assert.equals("Item", it.page.checked("The example shows"))
        assert.equals(1, icons()) -- the stub's card draws no icon of its own
        flip("Large icon on items and spells", false)
        assert.equals(0, icons())
        flip("Large icon on items and spells", true)
        it.page.click("The example shows", "Spell")
        assert.truthy(it.pictures():find("FlameBolt", 1, true))

        it.page.click("Class in the example", "Mage")
        assert.equals("Player", it.page.checked("The example shows"))
        assert.equals("Mage", tags())
        it.page.click("The example shows", "Item")
        it.page.click("Color of the picture", "Accent")
        assert.equals("Player", it.page.checked("The example shows"))
        it.page.click("The example shows", "Item")
        it.ns.ResetTooltips()
        assert.equals("Player", it.page.checked("The example shows"))
        assert.equals(0, #it.seen)
    end)

    it("shows each step of the strength at once", function()
        local it = boot({ on = true })
        local function alpha()
            it.page.refresh()
            for _, texture in ipairs(it.card.testTextures) do
                if texture:IsShown() and tostring(texture:GetTexture()):find(PICTURE, 1, true) then
                    return texture:GetAlpha()
                end
            end
        end
        for _, percent in ipairs({ 10, 30, 15 }) do
            it.page.click("Strength", percent .. "%")
            assert.equals(percent / 100, alpha())
        end
    end)

    it("leaves a card without a picture when the strength or the look changes", function()
        local it = boot({ on = true, icon = false })
        it.page.click("The example shows", "Item")
        it.page.click("Strength", "30%")
        assert.equals("Player", it.page.checked("The example shows"))
        assert.truthy(it.pictures():find("warrior-swords", 1, true))
        it.page.click("The example shows", "Boss")
        it.page.click("Strength", "10%")
        assert.equals("Boss", it.page.checked("The example shows"))
        it.ns.Set("tooltips.on", false)
        it.page.click("The example shows", "Spell")
        it.page.click("Lustre's look on tooltips")
        assert.equals("Player", it.page.checked("The example shows"))
        assert.equals(0, #it.seen)
    end)

    it("keeps the picture of the example when DaylightUI runs the painters with nothing to show", function()
        local it = boot({ on = true })
        assert.truthy(it.pictures():find("warrior-swords", 1, true))
        it.fake.paint("tooltip", it.card, { panel = it.card }, nil)
        assert.truthy(it.page.files(it.page.stage):find("warrior-swords", 1, true))
    end)

    it("makes the card fit the room it has", function()
        local it = boot()
        it.page.resize(800, 120)
        assert.equals(120, it.page.tall)
        it.page.resize(220, 400)
        assert.is_true(it.card:GetParent():GetScale() < 1)
    end)

    it("goes on without an example where DaylightUI's card is missing or breaks", function()
        local it = boot({ on = true }, { panel = false })
        assert.equals("Point at a player to see it.", it.page.now())
        assert.equals(0, #it.seen)

        it = boot({ on = true })
        it.breaks = true
        assert.equals("Point at a player to see it.", it.page.now())
        assert.equals("Point at a player to see it.", it.page.now())
        assert.equals(1, #it.seen)
        assert.equals(nil, it.pictures():find(PICTURE, 1, true))
    end)

    it("draws no example while DaylightUI's tooltips are off", function()
        local it = boot(nil, { style = false })
        assert.equals("Point at a player to see it.", it.page.now())
        assert.equals(nil, it.card)
    end)

    it("grays out what waits for another switch", function()
        local it = boot()
        local function usable(label, tile)
            it.page.refresh()
            local row = it.page.row(label)
            if row.item.type == "toggle" then
                return not row.item.disabled()
            end
            return (tile and it.page.tile(label, tile) or row.control):IsEnabled()
        end
        assert.is_true(usable("Lustre's look on tooltips"))
        assert.is_false(usable("Class pictures on players"))
        assert.is_false(usable("Dragon on elites, rares and bosses"))
        assert.is_false(usable("Strength", "20%"))
        it.ns.Set("tooltips.on", true)
        assert.is_true(usable("Strength", "20%"))
        assert.is_true(usable("Color of the picture", "Accent"))
        it.ns.Set("tooltips.picture", false)
        assert.is_false(usable("Color of the picture", "Accent"))
        assert.is_true(usable("Large icon on items and spells"))
    end)

    it("takes a click back, and Reset page puts all of it back", function()
        local it = boot({ on = true })
        assert.equals("20%", it.page.checked("Strength"))
        it.page.click("Strength", "30%")
        assert.equals(30, it.ns.Get("tooltips.strength"))
        it.page.click("Undo the last change")
        assert.equals(20, it.ns.Get("tooltips.strength"))
        it.ns.Set("tooltips.icon", true)
        it.page.click("Color of the picture", "Its own colors")
        it.ns.ResetTooltips()
        for key, value in pairs(it.ns.Default("tooltips")) do
            assert.equals(value, it.ns.Get("tooltips." .. key))
        end
        assert.equals(false, it.ns.Get("tooltips.on"))
    end)

    it("says over the tiles why they cannot be used", function()
        local it = boot()
        local function why(label)
            it.page.refresh()
            for _, text in ipairs(it.page.row(label).host.testTexts) do
                local words = text:IsShown() and text:GetText() or ""
                if string.find(words, " off.", 1, true) or string.find(words, " are off.", 1, true) then
                    return words
                end
            end
        end
        assert.equals("Lustre's look on tooltips is off.", why("Strength"))
        assert.equals("Lustre's look on tooltips is off.", why("Color of the picture"))
        it.ns.Set("tooltips.on", true)
        it.ns.Set("tooltips.picture", false)
        assert.equals(nil, why("Strength"))
        assert.equals("Class pictures on players are off.", why("Color of the picture"))
    end)

    it("has DaylightUI's switches for plain settings, and arrows on the rows of ours", function()
        local it = boot({ on = true })
        local shown, first = it.fake.openPage("Lustre.tooltips"), it.page.rows[1].item
        for label, name in pairs({
            ["Class pictures on players"] = "picture",
            ["Dragon on elites, rares and bosses"] = "dragon",
            ["Large icon on items and spells"] = "icon",
        }) do
            local item, was = it.page.row(label).item, it.ns.Get("tooltips." .. name)
            assert.equals("toggle tooltips." .. name, item.type .. " " .. item.key)
            it.dui.Options.Set(shown, item, not was)
            assert.equals(not was, it.ns.Get("tooltips." .. name))
            assert.truthy(it.dui.Options.Undo.Back())
            assert.equals(was, it.ns.Get("tooltips." .. name))
        end
        it.page.click("Strength", "30%")
        it.page.click("Color of the picture", "Accent")
        assert.equals("3 settings on this page are changed", first.label()) -- the look itself is one
        for _, one in ipairs(it.fake.iconButtons) do
            if one.file == "ui-reset.png" then
                it.session:script(one.button, "OnClick")
            end
        end
        for key, value in pairs(it.ns.Default("tooltips")) do
            assert.equals(value, it.ns.Get("tooltips." .. key), key)
        end
        assert.is_true(first.hidden())
        assert.equals(0, #it.seen)
    end)

    it("says that the look waits for the end of a fight", function()
        local it = boot()
        it.session:setCombat(true)
        it.page.click("Lustre's look on tooltips")
        assert.truthy(it.page.why():find("waits for the end of the fight", 1, true))
        it.session:setCombat(false)
        assert.equals(nil, it.page.why())
    end)

    it("opens the Borders page", function()
        local it = boot()
        it.page.click("Border of tooltips")
        assert.equals("Lustre.borders", it.fake.opened.page)
    end)
end)
