-- The Tooltips page (Tooltips/Page.lua, ADR-0153): what it says about who draws, the button that picks DaylightUI's
-- style Rich, the example on a card of DaylightUI's, its rows, Undo and "Reset page".
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")
local Card = dofile("tests/stubs/tooltipcard.lua")

local PICTURE, EDGE = "circles\\", "Turn on Lustre's look"

-- opts: style = DaylightUI's answer; panel = false: without its card; items = true: a card with items and parts.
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
    dui.Style.Upper = string.upper
    dui.fake.addScope("Tooltip", { style = opts.style or "rich" })
    dui.fake.modules.Tooltip.options = { pages = { { id = "tooltip" } } }
    dui.fake.addRow("Tooltip", { path = "portraits", type = "toggle" })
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
    if opts.items then
        it.Panel = Card.install(env, dui)
    end
    it.ns = session:load("Lustre")
    dui.fake.login()
    -- A row of DaylightUI's, changed as the player does it.
    function it.set(label, value)
        it.dui.Options.Set(it.fake.openPage("Lustre.tooltips"), assert(it.page.row(label), label).item, value)
    end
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

    it("picks DaylightUI's style Rich from the click alone, and DaylightUI's Undo takes it back", function()
        local it = boot(nil, { style = "simple" })
        it.page.refresh()
        it.fake.openPage("Lustre.tooltips")
        assert.equals(0, #it.fake.writes)
        it.page.fix()
        assert.equals(1, #it.fake.writes)
        assert.equals("Tooltip.style=rich", it.fake.writes[1].scope .. ".style=" .. it.fake.writes[1].value)
        assert.truthy(it.dui.Options.Undo.Back())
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
        local before = it.page.colors(it.page.stage, PICTURE)
        it.set("Color of the class picture", "accent")
        assert.equals("accent", it.ns.Get("tooltips.color"))
        it.page.refresh()
        assert.is_true(before ~= it.page.colors(it.page.stage, PICTURE))
    end)

    it(
        "shows the card a change is seen on: a creature for its portrait and the dragon, an item for the icon",
        function()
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
            assert.equals("An elite's tooltip", it.page.title())
            assert.equals(nil, it.pictures():find("drake-corner", 1, true))
            for _, name in ipairs({ "Elite", "Rare", "Boss" }) do
                it.page.click("The example shows", name)
                assert.equals(name, tags())
                assert.truthy(it.pictures():find("Head_Dragon", 1, true))
            end
            it.ns.Set("tooltips.dragon", true)
            assert.truthy(it.pictures():find("drake-corner", 1, true))
            it.ns.Set("tooltips.creaturePicture", "none")
            assert.equals(nil, it.pictures():find("Head_Dragon", 1, true))
            assert.truthy(it.page.now():find("no portrait behind this creature", 1, true))
            it.ns.Set("tooltips.creaturePicture", "ranks")

            local function icons()
                local _, found = it.pictures():gsub("Lantern", "")
                return found
            end
            flip("Large icon on items, spells and objects", true)
            assert.equals("Item", it.page.checked("The example shows"))
            assert.equals(1, icons()) -- the stub's card draws no icon of its own
            flip("Large icon on items, spells and objects", false)
            assert.equals(0, icons())
            flip("Large icon on items, spells and objects", true)
            it.page.click("The example shows", "Spell")
            assert.truthy(it.pictures():find("FlameBolt", 1, true))

            it.page.click("Class in the example", "Mage")
            assert.equals("Player", it.page.checked("The example shows"))
            assert.equals("Mage", tags())
            it.page.click("The example shows", "Item")
            it.set("Color of the class picture", "accent")
            assert.equals("Player", it.page.checked("The example shows"))
            it.page.click("The example shows", "Item")
            it.ns.ResetTooltips()
            assert.equals("Player", it.page.checked("The example shows"))
            assert.equals(0, #it.seen)
        end
    )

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
        local shown, row = it.fake.openPage("Lustre.tooltips"), it.page.row("Strength").item
        assert.equals("slider 0 1 %", string.format("%s %s %s %s", row.type, row.min, row.max, row.unit))
        for _, strength in ipairs({ 0.1, 1, 0.35 }) do
            it.dui.Options.Set(shown, row, strength)
            assert.equals(strength, alpha())
        end
        it.dui.Options.Set(shown, row, 0)
        assert.equals(nil, alpha())
    end)

    it("leaves a card without a picture when the strength or the look changes", function()
        local it = boot({ on = true, icon = false })
        it.page.click("The example shows", "Item")
        it.ns.Set("tooltips.opacity", 0.3)
        assert.equals("Player", it.page.checked("The example shows"))
        assert.truthy(it.pictures():find("warrior-swords", 1, true))
        it.page.click("The example shows", "Boss")
        it.ns.Set("tooltips.opacity", 0.1)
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
        local function usable(label)
            it.page.refresh()
            local row = it.page.row(label)
            if row.item.type ~= "custom" then
                return not row.item.disabled()
            end
            return row.control:IsEnabled()
        end
        assert.is_true(usable("Lustre's look on tooltips"))
        assert.is_false(usable("Picture behind players"))
        assert.is_false(usable("Dragon on elites, rares and bosses"))
        assert.is_false(usable("Strength"))
        it.ns.Set("tooltips.on", true)
        assert.is_true(usable("Strength"))
        assert.is_true(usable("Color of the class picture"))
        it.ns.Set("tooltips.picture", false)
        assert.is_false(usable("Color of the class picture"))
        assert.is_false(usable("Which picture"))
        assert.is_true(usable("Large icon on items, spells and objects"))
        it.ns.Set("tooltips.picture", true)
        it.ns.Set("tooltips.playerPicture", "face")
        assert.is_false(usable("Color of the class picture"))
        it.ns.Set("tooltips.dragon", false)
        assert.is_false(usable("Size of the dragon"))
    end)

    it("takes back the last change, whichever row it was, and never the look for it", function()
        local it = boot()
        local shown = it.fake.openPage("Lustre.tooltips")
        it.page.click("Lustre's look on tooltips")
        it.dui.Options.Set(shown, it.page.row("Strength").item, 0.8)
        assert.equals(nil, it.page.row("Undo the last change")) -- it would switch the look off here
        assert.truthy(it.dui.Options.Undo.Back())
        assert.equals(0.5, it.ns.Get("tooltips.opacity"))
        assert.equals(true, it.ns.Get("tooltips.on"))
        assert.truthy(it.dui.Options.Undo.Back())
        assert.equals(false, it.ns.Get("tooltips.on"))
    end)

    it("shows the size of the corner and the capitals also while the look cannot run", function()
        local it = boot({ on = true, cornerSize = 2, nameCaps = true }, { items = true, style = "simple" })
        local Panel, head = it.ns.Internal("Tooltip", "RichPanel"), nil
        local header = Panel.Header
        Panel.Header = function(card, spec)
            head = spec
            return header(card, spec)
        end
        it.page.click("The example shows", "Elite")
        assert.is_false(it.ns.Tooltips.Running())
        assert.equals(76, head.iconSize)
        assert.equals("OLD CINDERMAW", head.title)
        assert.equals(0, #it.seen)
    end)

    it("puts all of it back with Reset page", function()
        local it = boot({ on = true })
        it.ns.Set("tooltips.opacity", 1)
        it.ns.Set("tooltips.nameTint", { 0.2, 0.4, 0.6 })
        it.ns.Set("tooltips.icon", true)
        it.set("Color of the class picture", "own")
        it.ns.ResetTooltips()
        for key, value in pairs(it.ns.Default("tooltips")) do
            assert.are.same(value, it.ns.Get("tooltips." .. key))
        end
        assert.equals(false, it.ns.Get("tooltips.on"))
    end)

    it("has DaylightUI's switches for plain settings, and arrows on the rows of ours", function()
        local it = boot({ on = true })
        local shown, first = it.fake.openPage("Lustre.tooltips"), it.page.rows[1].item
        for label, name in pairs({
            ["Picture behind players"] = "picture",
            ["Dragon on elites, rares and bosses"] = "dragon",
            ["Large icon on items, spells and objects"] = "icon",
        }) do
            local item, was = it.page.row(label).item, it.ns.Get("tooltips." .. name)
            assert.equals("toggle tooltips." .. name, item.type .. " " .. item.key)
            it.dui.Options.Set(shown, item, not was)
            assert.equals(not was, it.ns.Get("tooltips." .. name))
            assert.truthy(it.dui.Options.Undo.Back())
            assert.equals(was, it.ns.Get("tooltips." .. name))
        end
        it.dui.Options.Set(shown, it.page.row("Strength").item, 0.3)
        it.ns.Set("tooltips.corners", 3)
        it.ns.Set("tooltips.nameTint", { 0.2, 0.4, 0.6 })
        assert.equals("3 settings on this page are changed", first.label()) -- the look itself is one
        it.dui.Options.Set(shown, it.page.row("Strength").item, 0.5) -- DaylightUI's own rows have their own arrow
        it.ns.Set("tooltips.corners", 12)
        it.ns.Set("tooltips.nameTint", { 1, 1, 1 })
        for _, one in ipairs(it.fake.iconButtons) do
            if one.file == "ui-reset.png" then
                it.session:script(one.button, "OnClick")
            end
        end
        for key, value in pairs(it.ns.Default("tooltips")) do
            assert.are.same(value, it.ns.Get("tooltips." .. key))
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

    it("saves each row under its own key, and has no row twice", function()
        local it = boot({ on = true })
        for _, part in ipairs({ "name", "label", "value", "small" }) do
            it.ns.Set("tooltips." .. part .. "Color", "own")
        end
        it.page.refresh()
        local open, names = it.page.shown(), {}
        for _, name in ipairs(open) do
            assert.equals(nil, names[name], name)
            names[name] = true
        end
        local found = {}
        for _, row in ipairs(it.page.rows) do
            local item, key = row.item, row.item.key
            if item.type ~= "custom" and key then
                found[key] = true
                local now = it.ns.Get(key)
                local other = item.type == "toggle" and not now
                    or item.type == "slider" and (now == item.min and item.max or item.min)
                    or item.type == "color" and { 0.1, 0.2, 0.3 }
                if item.type == "dropdown" then
                    for _, id in ipairs(item.order) do
                        other = id ~= now and id or other
                    end
                end
                it.dui.Options.Set(it.fake.openPage("Lustre.tooltips"), item, other)
                assert.are.same(other, it.ns.Get(key))
            end
        end
        for name in pairs(it.ns.Default("tooltips")) do
            assert.truthy(name == "on" or found["tooltips." .. name], name .. " has no row")
        end
        assert.equals(0, #it.seen)
    end)

    it("shows every kind of card, and moves only when a change is not seen on the one it has", function()
        local it = boot({ on = true }, { items = true })
        for _, name in ipairs(it.page.tiles("The example shows")) do
            it.page.click("The example shows", name)
            assert.equals(name, it.page.checked("The example shows"))
            assert.truthy(it.page.now() ~= "Point at a player to see it.", name)
        end
        assert.equals("Quest", it.page.checked("The example shows"))
        local function after(key, value)
            it.ns.Set("tooltips." .. key, value)
            return it.page.checked("The example shows")
        end
        assert.equals("Quest", after("corners", 4))
        assert.equals("Quest", after("labelColor", "accent"))
        assert.equals("Player", after("nameColor", "accent"))
        it.page.click("The example shows", "Enemy player")
        assert.equals("Enemy player", after("playerCorner", "model"))
        assert.equals("Elite", after("creatureCorner", "model"))
        assert.equals("Creature", after("creaturePicture", "all"))
        assert.equals("Creature", after("barSize", 2))
        assert.equals("Elite", after("dragonSize", 1.5))
        assert.equals("Item", after("icon", true))
        it.page.click("The example shows", "Buff")
        assert.equals("Buff", after("icon", false))
        assert.equals(0, #it.seen)
    end)

    it("says that a made-up creature has nobody to show in 3D, with a portrait behind it or not", function()
        local it = boot({ on = true }, { items = true })
        it.ns.Set("tooltips.creatureCorner", "model")
        for _, name in ipairs({ "Creature", "Elite", "Boss" }) do
            it.page.click("The example shows", name)
            for _, behind in ipairs({ "ranks", "none" }) do
                it.ns.Set("tooltips.creaturePicture", behind)
                it.page.refresh()
                assert.truthy(it.page.now():find("nobody to show in 3D", 1, true), name)
            end
        end
        it.ns.Set("tooltips.creatureCorner", "face")
        it.page.refresh()
        assert.equals(nil, it.page.now():find("3D", 1, true))
        assert.equals(0, #it.seen)
    end)

    it("shows an object with its icon, and a quest with the gold !", function()
        local it = boot({ on = true })
        local function corner()
            it.page.refresh()
            return tostring(it.drawn[1][2].icon)
        end
        it.page.click("The example shows", "Object")
        assert.truthy(corner():find("Trade_Herbalism", 1, true))
        assert.truthy(it.page.now():find("Large icons are off", 1, true))
        it.page.click("The example shows", "Quest")
        assert.truthy(it.pictures():find("tooltip.quest"))
        it.ns.Set("tooltips.quest", false)
        assert.equals(nil, it.pictures():find("tooltip.quest"))
        assert.truthy(it.page.now():find("gold ! behind quests is off", 1, true))
        it.page.click("The example shows", "Object")
        it.ns.Set("tooltips.objects", false)
        assert.equals("nil", corner())
        assert.truthy(it.page.now():find("Icons on objects are off", 1, true))
        assert.equals(0, #it.seen)
    end)

    it("leads from each part of the example to rows that are there", function()
        local it = boot({ on = true }, { items = true })
        local rows = {}
        for _, row in ipairs(it.page.rows) do
            rows[row.item.key or ""] = true
        end
        local function labels()
            it.page.refresh()
            local out = {}
            for _, part in ipairs(it.page.sample.Parts()) do
                out[part.label] = part
                assert.truthy(part.region:IsShown() and part.scale > 0)
                for _, key in ipairs(part.keys) do
                    assert.truthy(rows[key], key)
                end
            end
            return out
        end
        local player = labels()
        for _, name in ipairs({ "The card", "Picture behind the text", "Name", "Labels", "Values", "Health and power" }) do
            assert.truthy(player[name], name)
        end
        assert.equals(nil, player.Dragon)
        it.page.click("The example shows", "Boss")
        local boss = labels()
        assert.truthy(boss.Dragon and boss["Corner picture"] and boss["Small text"])
        assert.equals("tooltips.creatureCorner", boss["Corner picture"].keys[1])
        it.page.click("The example shows", "Object")
        assert.equals(nil, labels()["Health and power"]) -- that bar stays DaylightUI's
        -- A card that tells nothing of its items.
        it = boot({ on = true })
        assert.equals(2, #it.page.sample.Parts())
        it = boot(nil, { style = false })
        assert.equals(0, #it.page.sample.Parts())
        assert.equals(0, #it.seen)
    end)

    it("says what keeps a row from doing its work, with a button where there is one", function()
        local it = boot({ on = true }, { items = true })
        local function says(words)
            it.page.refresh()
            for _, row in ipairs(it.page.rows) do
                local item = row.item
                if item.type == "text" and not (item.hidden and item.hidden()) then
                    local label = type(item.label) == "function" and item.label() or item.label
                    if label:find(words, 1, true) then
                        return true
                    end
                end
            end
            return false
        end
        assert.equals(false, says("Portraits are off"))
        it.fake.playerSets("Tooltip", "portraits", false)
        assert.equals(true, says("Portraits are off"))
        it.page.click("Portraits are switched off")
        assert.equals(true, it.dui.API.GetSetting("Tooltip", "portraits"))
        assert.equals(false, says("Portraits are off"))

        local by, back = nil, nil
        it.ns.Tooltips.Overruled = function(key)
            return key == "corners" and by or nil
        end
        it.ns.Tooltips.TakeBack = function(key)
            back, by = key, nil
        end
        assert.equals(false, says("decides about the corners"))
        by = "player"
        assert.equals(true, says("DaylightUI's own switch decides about the corners until the next reload."))
        assert.equals(false, says("decides about the line"))
        it.page.click("Lustre decides about the corners")
        assert.equals("corners", back)
        assert.equals(false, says("decides about the corners"))

        local missing
        it.ns.Tooltips.BarsMissing = function()
            return missing
        end
        assert.equals(false, it.page.row("Health and power like your unit frames").item.disabled())
        missing = "off"
        assert.equals(true, says("unit frames are off"))
        assert.equals(true, it.page.row("Height of health and power").item.disabled())
    end)

    it("opens DaylightUI's page for fonts and sizes", function()
        local it = boot()
        it.page.click("Fonts and sizes of tooltips")
        assert.equals("Tooltip.tooltip", it.fake.opened.page)
    end)

    it("opens the Borders page", function()
        local it = boot()
        it.page.click("Border of tooltips")
        assert.equals("Lustre.borders", it.fake.opened.page)
    end)
end)
