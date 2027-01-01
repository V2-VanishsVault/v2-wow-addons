-- ExampleColors.lua: "Color of the example" on the Textures page: every choice, the menus that only some of them have,
-- saved words nobody knows, and a DaylightUI without the internals the colors come from. All colors here are made up.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")
local installBars = dofile("tests/stubs/bars.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "/GradientPage%.lua$" } }
local COLOR, CLASS = "Color of the example", "Class of the example"
local FAMILY, STEP, GRADIENT = "V2 color of the example", "Shade of the example", "V2 gradient of the example"
local ALL = "accent daylight class classGradient reaction health power color gradient dark"
local DIFFERENT = "your bars may look different"

local SWEEP = { { 0.1, 0.2, 0.3 }, { 0.2, 0.3, 0.4 }, { 0.3, 0.4, 0.5 }, { 0.4, 0.5, 0.6 } }
local CLASSES = { WARRIOR = { 0.5, 0.4, 0.3 }, MAGE = { 0.2, 0.6, 0.8 } }
local POWERS = { MANA = { 0, 0, 0.9 }, RAGE = { 0.9, 0, 0 }, ENERGY = { 0.9, 0.9, 0 }, FOCUS = { 0.9, 0.5, 0 } }
local DARK, GRAY = { 0.05, 0.05, 0.05 }, { 0.5, 0.5, 0.5 }

local function addColors(dui)
    local Style = dui.Style
    Style.SWEEP = SWEEP
    function Style.FlatSweep()
        return 0.25, 0.35, 0.45
    end
    function Style.Soften(r, g, b)
        return r / 2, g / 2, b / 2
    end
    function Style.Neutral()
        return unpack(GRAY)
    end
    function Style.ReactionColor(reaction)
        return reaction / 10, 0, 0
    end
    function Style.PowerColor(token)
        return unpack(POWERS[token])
    end
    dui.Health = {
        GradientAt = function(share)
            return 1 - share, share, 0
        end,
    }
    function dui.Gradients.PaintRGB(class)
        local c = CLASSES[class] or GRAY
        return { c[1] / 2, c[2] / 2, c[3] / 2 }, c
    end
    function dui.API.ClassColor(class)
        return unpack(CLASSES[class] or GRAY)
    end
    dui.fake.addScope("UnitFrames", { colors = { backBrightness = 0.4 } })
    dui.fake.modules.UnitFrames.ns = { UF = { DARK_FILL = DARK } }
end

-- o: saved = our settings, bare = without the internals, change(dui, session) before Lustre loads, width
local function boot(o)
    o = o or {}
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, { saved = { Lustre = o.saved } })
    installBars(session, dui)
    if not o.bare then
        addColors(dui)
    end
    if o.change then
        o.change(dui, session)
    end
    local ns = session:load("Lustre")
    dui.fake.login()
    local page = Pages.open(session, dui, "Lustre.textures", o.width)
    local function open(label)
        session:script(assert(page.row(label), "no row " .. label).control, "OnClick")
        return dui.fake.menu
    end
    local function choose(label, id)
        open(label).pick(id)
        page.refresh()
    end
    return page, ns, choose, open, dui, session
end

local function keys(page, ...)
    local out = {}
    for i, color in ipairs({ ... }) do
        out[i] = page.key(unpack(color))
    end
    return table.concat(out, "\n")
end

-- The textured parts of the example: { left, top, width, height, color, how much of the texture }.
local function parts(page, file)
    local out = {}
    for _, texture in ipairs(page.stage.testTextures) do
        if texture:IsShown() and texture:GetTexture() == file then
            local _, _, _, left, top = texture:GetPoint(1)
            local sweep, coord = texture._gradient, texture._texCoord
            out[#out + 1] = {
                left = left,
                top = -top,
                width = texture:GetWidth(),
                height = texture:GetHeight(),
                color = page.key(sweep[2], sweep[3]),
                reach = coord[2],
            }
        end
    end
    return out
end

-- Large bars only: every color stands there large and small.
local function large(page, file)
    local out = {}
    for _, part in ipairs(parts(page, file)) do
        if part.height == 30 then
            out[#out + 1] = part
        end
    end
    return out
end

local function has(text, piece)
    assert.truthy(string.find(text, piece, 1, true), piece .. " is not in: " .. text)
end

describe("Color of the example", function()
    it("starts on the accent and offers DaylightUI's words", function()
        local page, ns, _, open = boot()
        local menu = open(COLOR)
        assert.equals("accent", menu.current)
        assert.equals(ALL, table.concat(menu.keys, " "))
        assert.equals("By health (green to red)", menu.values.health)
        assert.equals("Dark (missing health colored)", menu.values.dark)
        assert.equals(page.key(ns.Tints.Accent()[1]), large(page, ns.Texture("fire"))[1].color)
        assert.equals("All bars: Fire, Accent color", page.title())
        for _, label in ipairs({ CLASS, FAMILY, STEP, GRADIENT }) do
            assert.equals(nil, page.row(label))
        end
    end)

    it("shows a second menu only for the colors that need one", function()
        local page, _, choose = boot()
        local wants = {
            class = { [CLASS] = true },
            classGradient = { [CLASS] = true },
            color = { [FAMILY] = true, [STEP] = true },
            gradient = { [GRADIENT] = true },
        }
        for id in string.gmatch(ALL, "%S+") do
            choose(COLOR, id)
            for _, label in ipairs({ CLASS, FAMILY, STEP, GRADIENT }) do
                assert.equals((wants[id] or {})[label] == true, page.row(label) ~= nil, id .. " and " .. label)
            end
        end
    end)

    it("draws DaylightUI's own gradient, on the example and the tiles", function()
        local page, ns, choose = boot()
        choose(COLOR, "daylight")
        local want = keys(page, { SWEEP[1], SWEEP[2] }, { SWEEP[2], SWEEP[3] }, { SWEEP[3], SWEEP[4] })
        assert.equals(want .. "\n" .. want, page.colors(page.stage, "fire"))
        assert.equals(want, page.colors(page.tile("3D look", "Glass"), "fire"))
        assert.equals("All bars: Fire, Daylight gradient", page.title())
        assert.equals("Now: no 3D look.", page.now())
        assert.equals(6, #parts(page, ns.Texture("fire")))
    end)

    it("draws a class in its color or its gradient, the player's own first", function()
        local page, ns, choose, open = boot()
        choose(COLOR, "class")
        assert.equals(keys(page, { CLASSES.WARRIOR }), large(page, ns.Texture("fire"))[1].color)
        assert.equals("All bars: Fire, Class color, Warrior", page.title())
        local menu = open(CLASS)
        assert.equals("own PALADIN HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID", table.concat(menu.keys, " "))
        assert.equals("own", menu.current)
        assert.equals("Warrior", menu.values.own)
        choose(CLASS, "MAGE")
        choose(COLOR, "classGradient")
        local c = CLASSES.MAGE
        local want = keys(page, { { c[1] / 2, c[2] / 2, c[3] / 2 }, c })
        assert.equals(want, large(page, ns.Texture("fire"))[1].color)
        assert.equals("All bars: Fire, Class gradient, Mage", page.title())
    end)

    it("finds classes whose place in the list is not their id, with the client's names", function()
        local names = { "Krieger", "Magier" }
        local files = { "WARRIOR", "MAGE" }
        local _, _, choose, open = boot({
            change = function(_, session)
                session.env.UnitClass = function()
                    return "Magierin", "MAGE", 8
                end
                session.env.GetNumClasses = function()
                    return 2
                end
                session.env.GetClassInfo = function(i)
                    return names[i], files[i]
                end
            end,
        })
        choose(COLOR, "class")
        local menu = open(CLASS)
        assert.equals("Magierin", menu.values.own)
        assert.equals("Warrior", menu.values.WARRIOR) -- C_CreatureInfo knows it by id 1
        assert.equals(nil, menu.values.MAGE)
    end)

    it("offers only the classes that can be played, from the client's own lists", function()
        local _, _, choose, open = boot({
            change = function(_, session)
                session.env.CLASS_SORT_ORDER = { "WARRIOR", "DRUID", "MAGE" }
                session.env.LOCALIZED_CLASS_NAMES_MALE =
                    { WARRIOR = "Krieger", DRUID = "Druide", MAGE = "Magier", DEATHKNIGHT = "Todesritter" }
            end,
        })
        choose(COLOR, "class")
        local menu = open(CLASS)
        assert.equals("own DRUID MAGE", table.concat(menu.keys, " "))
        assert.equals("Druide", menu.values.DRUID)
    end)

    it("shows all of the Daylight gradient when that is the accent, as a bar does", function()
        local page, _, _, _, dui = boot()
        dui.fake.general.accent, dui.fake.general.accentStops = "gradient", { SWEEP[1], SWEEP[3] }
        page.refresh()
        local want = keys(page, { SWEEP[1], SWEEP[2] }, { SWEEP[2], SWEEP[3] }, { SWEEP[3], SWEEP[4] })
        assert.equals(want .. "\n" .. want, page.colors(page.stage, "fire"))
        dui.Style.SWEEP = nil
        has(page.now(), DIFFERENT)
        dui.fake.general.accent = "customGradient" -- two colors of the player's own
        assert.equals("Now: no 3D look.", page.now())
        assert.equals(keys(page, { SWEEP[1], SWEEP[3] }), page.colors(page.tile("3D look", "Glass"), "fire"))
    end)

    it("runs a class and a V2 gradient up the bar when DaylightUI's gradients do, and no other", function()
        local page, ns, choose, _, dui = boot()
        dui.fake.general.gradients.orientation = "VERTICAL"
        local ups = { classGradient = true, gradient = true }
        for id in string.gmatch(ALL, "%S+") do
            choose(COLOR, id)
            for _, frame in ipairs({ page.stage, page.tile("3D look", "Glass") }) do
                for _, texture in ipairs(frame.testTextures) do
                    if texture:IsShown() and texture:GetTexture() == ns.Texture("fire") then
                        assert.equals(ups[id] and "VERTICAL" or "HORIZONTAL", texture._gradient[1], id)
                    end
                end
            end
        end
        choose(COLOR, "gradient")
        local tall, stops = 0, ns.GradientData.gradients[1].stops
        for _, part in ipairs(parts(page, ns.Texture("fire"))) do
            assert.equals(1, part.reach)
            tall = tall + part.height
        end
        assert.near(42, tall, 0.001) -- the pieces fill the large bar and the small one
        assert.equals(2 * (#stops - 1), #parts(page, ns.Texture("fire")))
    end)

    it("shows friendly, neutral and hostile together, with the unit frames' colors first", function()
        local page, ns, choose, _, dui = boot()
        choose(COLOR, "reaction")
        local bars = large(page, ns.Texture("fire"))
        assert.equals(3, #bars)
        assert.equals(page.key({ 0.5, 0, 0 }), bars[1].color)
        assert.equals(page.key({ 0.4, 0, 0 }), bars[2].color)
        assert.equals(page.key({ 0.2, 0, 0 }), bars[3].color)
        assert.equals("Now: no 3D look. In order: friendly, neutral, hostile.", page.now())
        dui.fake.modules.UnitFrames.ns.UF.ReactionColor = function(reaction)
            return 0, reaction / 10, 0
        end
        page.refresh()
        assert.equals(page.key({ 0, 0.5, 0 }), large(page, ns.Texture("fire"))[1].color)
    end)

    it("fills the health bars as far as their color says, on a gray ground", function()
        local page, ns, choose = boot({ saved = { finish = "tube" } })
        choose(COLOR, "health")
        local bars = large(page, ns.Texture("fire"))
        assert.equals(3, #bars)
        local wide = bars[1].width
        for i, share in ipairs({ 1, 0.5, 0.2 }) do
            assert.equals(page.key({ 1 - share, share, 0 }), bars[i].color)
            assert.near(wide * share, bars[i].width, 0.51)
            assert.near(share, bars[i].reach, 0.001) -- the texture runs on over the whole bar
        end
        local lights = {}
        for _, texture in ipairs(page.stage.testTextures) do
            if texture:IsShown() and texture:GetTexture() == ns.Texture("light-tube") and texture:GetHeight() == 30 then
                lights[#lights + 1] = texture:GetWidth()
            end
        end
        assert.equals(3, #lights)
        for i, width in ipairs(lights) do
            assert.equals(bars[i].width, width)
        end
        assert.equals(4, select(2, string.gsub(page.colors(page.stage, "WHITE8X8"), page.key({ 0.2, 0.2, 0.2 }), "")))
    end)

    it("gives the empty part of the health bars the player's own color", function()
        local page, _, choose, _, dui = boot()
        local colors = dui.API.GetSetting("UnitFrames", "colors")
        colors.backMode, colors.backColor = "custom", { 0.7, 0.1, 0.6 }
        choose(COLOR, "health")
        has(page.colors(page.stage, "WHITE8X8"), page.key({ 0.7, 0.1, 0.6 }))
        colors.backColor = "gone"
        page.refresh()
        has(page.colors(page.stage, "WHITE8X8"), page.key({ 0.2, 0.2, 0.2 }))
    end)

    it("shows the powers of the client's classes together", function()
        local page, ns, choose = boot()
        choose(COLOR, "power")
        local bars = large(page, ns.Texture("fire"))
        assert.equals(4, #bars)
        for i, token in ipairs({ "MANA", "RAGE", "ENERGY", "FOCUS" }) do
            assert.equals(page.key(POWERS[token]), bars[i].color)
        end
        has(page.now(), "mana, rage, energy, focus")
        assert.equals(page.key(POWERS.MANA), page.colors(page.tile("3D look", "Tube"), "fire"))
    end)

    it("shows one V2 color, as soft as a bar does", function()
        local page, ns, choose, open = boot()
        choose(COLOR, "color")
        assert.equals(#ns.Palette.families, #open(FAMILY).keys)
        assert.equals("30 40 50 60 70", table.concat(open(STEP).keys, " "))
        choose(FAMILY, "teal")
        choose(STEP, "70")
        local c = ns.Tints.Stops("color:teal:70")[1]
        local want = page.key({ c[1] / 2, c[2] / 2, c[3] / 2 })
        assert.equals(want, large(page, ns.Texture("fire"))[1].color)
        assert.equals("All bars: Fire, One color, Teal 70", page.title())
    end)

    it("shows each of the 30 V2 gradients", function()
        local page, ns, choose, open = boot()
        choose(COLOR, "gradient")
        local menu = open(GRADIENT)
        assert.equals(30, #menu.keys)
        assert.equals(ns.GradientData.gradients[1].key, menu.current)
        for _, gradient in ipairs(ns.GradientData.gradients) do
            choose(GRADIENT, gradient.key)
            assert.equals(#gradient.stops - 1, #large(page, ns.Texture("fire")))
            has(page.title(), gradient.name)
        end
    end)

    it("shows Dark with the missing part in the player's class color", function()
        local page, ns, choose = boot()
        choose(COLOR, "dark")
        local bars = large(page, ns.Texture("fire"))
        assert.equals(1, #bars)
        assert.equals(page.key(DARK), bars[1].color)
        assert.near(0.6 * 390, bars[1].width, 0.51)
        local missing = page.key(CLASSES.WARRIOR)
        assert.equals(missing .. "\n" .. missing, page.colors(page.stage, "WHITE8X8"))
        assert.equals("All bars: Fire, Dark", page.title())
    end)

    it("shows one color in place of a gradient while DaylightUI's gradients are off", function()
        local page, ns, choose, _, dui = boot()
        dui.fake.general.gradients.off = true
        choose(COLOR, "daylight")
        assert.equals(page.key({ 0.25, 0.35, 0.45 }), large(page, ns.Texture("fire"))[1].color)
        has(page.now(), "Gradients are off in DaylightUI")
        choose(COLOR, "gradient")
        assert.equals(1, #large(page, ns.Texture("fire")))
    end)
end)

describe("The example's bars of several colors", function()
    it("never overlap, stay as tall as a bar, and fit the room at any width", function()
        for _, width in ipairs({ 260, 420, 800, 1400 }) do
            local page, ns, choose = boot({ width = width })
            local wide = math.min(420, math.floor((width - 20) / 2))
            for id in string.gmatch(ALL, "%S+") do
                choose(COLOR, id)
                for _, room in ipairs({ 120, 204 }) do
                    page.resize(width, room)
                    local all = parts(page, ns.Texture("fire"))
                    for i, one in ipairs(all) do
                        assert.truthy(one.height == 30 or one.height == 12)
                        assert.truthy(one.width >= 5, id .. " at " .. width .. " is " .. one.width .. " wide")
                        assert.truthy(one.left >= 0 and one.left + one.width <= wide)
                        assert.truthy(one.top + one.height <= room, id .. " is too tall at " .. width)
                        for k = i + 1, #all do
                            local two = all[k]
                            local apart = one.left + one.width <= two.left
                                or two.left + two.width <= one.left
                                or one.top + one.height <= two.top
                                or two.top + two.height <= one.top
                            assert.truthy(apart, id .. ": two bars overlap at " .. width)
                        end
                    end
                end
            end
        end
    end)

    it("leave nothing behind: any choice after any other looks as on a page just opened", function()
        local function picture(page)
            local out = {}
            for _, frame in ipairs({ page.stage, page.tile("3D look", "Velvet") }) do
                for _, texture in ipairs(frame.testTextures) do
                    if texture:IsShown() and texture:GetTexture() then
                        local _, _, _, x, y = texture:GetPoint(1)
                        local sweep = texture._gradient
                        out[#out + 1] = table.concat({
                            texture:GetTexture(),
                            string.format("%.2f %.2f %.2f %.2f", x, y, texture:GetWidth(), texture:GetHeight()),
                            sweep and sweep[1] .. page.key(sweep[2], sweep[3]) or "",
                            table.concat(texture._texCoord or {}, " "),
                        }, "|")
                    end
                end
            end
            table.sort(out)
            return table.concat(out, "\n")
        end
        local fresh = {}
        for id in string.gmatch(ALL, "%S+") do
            fresh[id] = picture((boot({ saved = { finish = "tube", previewColor = id } })))
        end
        local page, _, choose = boot({ saved = { finish = "tube" } })
        for before in string.gmatch(ALL, "%S+") do
            for id in string.gmatch(ALL, "%S+") do
                choose(COLOR, before)
                choose(COLOR, id)
                page.close()
                page.reopen()
                assert.equals(fresh[id], picture(page), id .. " after " .. before)
            end
        end
    end)

    it("have no error with any class, texture and look", function()
        local page, ns, choose, _, _, session = boot()
        for _, class in ipairs({ "own", "MAGE", "DRUID" }) do
            ns.Set("previewClass", class)
            for id in string.gmatch(ALL, "%S+") do
                choose(COLOR, id)
                for i, texture in ipairs(ns.Media.TEXTURES) do
                    local finish = ns.Finishes.FINISHES[(i - 1) % #ns.Finishes.FINISHES + 1]
                    ns.Set("texturePreview", texture.id)
                    ns.Set("finish", finish.id)
                    page.refresh()
                    assert.truthy(page.stage:IsShown(), id .. " in " .. texture.id)
                    assert.truthy(page.files(page.stage):find(ns.Finishes.File(finish.id), 1, true))
                end
            end
        end
        assert.equals(0, #session:errors())
    end)

    it("keep the example's height while Strength moves", function()
        local page, _, choose, _, dui = boot({ saved = { finish = "tube" } })
        for id in string.gmatch(ALL, "%S+") do
            choose(COLOR, id)
            local tall = page.tall
            for _, strength in ipairs({ 0.2, 0.55, 1 }) do
                dui.fake.playerSets("Lustre", "finishStrength", strength)
                page.refresh()
                assert.equals(tall, page.tall)
            end
        end
    end)
end)

describe("What is saved for the example's color", function()
    it("counts as the default when nobody knows it, and stays saved", function()
        local gone = { previewColor = "gone", previewClass = "TINKER", previewFamily = "gone", previewStep = "15" }
        gone.previewGradient = "gone"
        local page, ns, choose, open = boot({ saved = gone })
        assert.equals("All bars: Fire, Accent color", page.title())
        assert.equals("accent", open(COLOR).current)
        assert.equals("gone", ns.Get("previewColor"))
        choose(COLOR, "class")
        assert.equals("own", open(CLASS).current)
        choose(COLOR, "color")
        assert.equals("All bars: Fire, One color, Azure 50", page.title())
        choose(COLOR, "gradient")
        assert.equals(ns.GradientData.gradients[1].key, open(GRADIENT).current)
    end)

    it("has defaults that exist", function()
        local _, ns, choose, open = boot()
        for _, row in ipairs({ { "class", CLASS, "Class" }, { "color", FAMILY, "Family" }, { "color", STEP, "Step" } }) do
            choose(COLOR, row[1])
            assert.equals(ns.Default("preview" .. row[3]), open(row[2]).current)
        end
        choose(COLOR, "gradient")
        assert.equals(ns.Default("previewGradient"), open(GRADIENT).current)
    end)

    it("stays through Reset page and Undo, and no real setting or bar is touched", function()
        local page, ns, choose, _, dui = boot()
        choose(COLOR, "color")
        choose(FAMILY, "teal")
        page.click("3D look", "Glass")
        page.click("Undo the last change")
        dui.fake.modules.Lustre.options.pages[16].resetAll()
        assert.equals("color", ns.Get("previewColor"))
        assert.equals("teal", ns.Get("previewFamily"))
        assert.equals(0, #dui.fake.writes)
        assert.equals(0, dui.fake.lookHooks())
    end)
end)

describe("The example's colors without DaylightUI's internals", function()
    local function noStyle(dui)
        dui.Style, dui.Health = nil, nil
    end

    it("still show every choice, and say so where a color is not DaylightUI's", function()
        local certain = { accent = true, class = true, color = true, gradient = true }
        for _, change in ipairs({ false, noStyle }) do
            local page, ns, choose, _, _, session = boot({ bare = true, change = change or nil })
            for id in string.gmatch(ALL, "%S+") do
                choose(COLOR, id)
                assert.truthy(#large(page, ns.Texture("fire")) > 0, id)
                assert.equals(certain[id] ~= true, string.find(page.now(), DIFFERENT, 1, true) ~= nil, id)
            end
            assert.equals(0, #session:errors())
        end
    end)

    it("survive an internal that gives nonsense or an error, which is reported", function()
        local page, ns, choose, _, dui, session = boot()
        dui.Style.SWEEP = { "red", "blue" }
        dui.Style.PowerColor = function() end
        dui.Style.ReactionColor = function()
            error("reaction broke")
        end
        dui.fake.modules.UnitFrames.ns.UF.DARK_FILL = 3
        for _, id in ipairs({ "daylight", "power", "reaction", "dark" }) do
            choose(COLOR, id)
            has(page.now(), DIFFERENT)
            assert.truthy(#large(page, ns.Texture("fire")) > 0)
        end
        assert.equals(1, #session:errors())
        has(tostring(session:errors()[1]), "reaction broke")
        session:errors()[1] = nil
    end)

    it("stay quiet when no class can be read", function()
        local page, _, choose, open, dui = boot({
            change = function(_, session)
                session.env.GetNumClasses, session.env.GetClassInfo, session.env.C_CreatureInfo = nil, nil, nil
                session.env.UnitClass = function() end
            end,
        })
        for _, id in ipairs({ "class", "classGradient", "dark", "power" }) do
            choose(COLOR, id)
            assert.truthy(page.tall > 0)
        end
        choose(COLOR, "class")
        dui.fake.menu = nil
        assert.equals(nil, open(CLASS)) -- nothing to pick from
        has(page.now(), DIFFERENT)
    end)
end)

describe("The options search", function()
    it("finds the menus", function()
        local page = boot()
        local words = {}
        for _, row in ipairs(page.rows) do
            words[row.label] = row.item.search
        end
        has(words[COLOR], "By health (green to red)")
        has(words[COLOR], "hostile")
        has(words[CLASS], "class")
        has(words[FAMILY], "Teal")
        has(words[STEP], "shade")
        has(words[GRADIENT], "Rainbow Path")
    end)
end)
