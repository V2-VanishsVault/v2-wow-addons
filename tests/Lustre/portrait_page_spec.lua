-- PortraitPage.lua: the six things under "Settings for", their tiles and colors, the line with its fixes,
-- Undo, and that nothing moves while the page is closed.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Portraits = dofile("tests/stubs/portraits.lua")
local Pages = dofile("tests/stubs/pages.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "/GradientPage%.lua$" } }

local ROWS = {
    { "player.portrait", { "none", "class", "3d" } },
    { "target.portrait", { "none", "class" } },
    { "player.portraitLook", { "bare", "socket" } },
    { "player.portraitRingWidth", { "none", "hairline", "normal" } },
    { "player.portraitBox", { "square", "wide" } },
}

local function boot(opts)
    opts = opts or {}
    opts.general = opts.general or { motion = true }
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    local world = Portraits.install(session, dui)
    world.class = opts.class or "MAGE"
    dui.fake.addScope("UnitFrames", {
        player = {
            portrait = "class",
            portraitLook = "socket",
            portraitRingWidth = "normal",
            portraitShape = "round",
            portraitDragon = false,
        },
        target = { portrait = "class", showClassification = true, eliteDragon = true },
    })
    for _, row in ipairs(ROWS) do
        dui.fake.addRow("UnitFrames", { path = row[1], type = "dropdown", choices = row[2] })
    end
    for _, path in ipairs({ "player.portraitDragon", "target.showClassification", "target.eliteDragon" }) do
        dui.fake.addRow("UnitFrames", { path = path, type = "toggle" })
    end
    dui.fake.addRow("general", { path = "motion", type = "toggle" })
    dui.fake.modules.UnitFrames.ns = {
        UF = {
            RING_FILE = "daylight-ring",
            RING_COLOR = { 0.3, 0.3, 0.4 },
            DRAGON_FILE = "daylight-dragon",
            SetModel = function(model, unit)
                return model:SetUnit(unit)
            end,
            FollowModels = function() end,
            LayoutPortrait = function() end,
        },
    }
    if opts.prepare then
        opts.prepare(session.env, session.world)
    end
    local ns = session:load("Lustre")
    if opts.noCircles then -- every class has designs, so a class without any is made up
        local styles = ns.Circles.STYLES
        for i = #styles, 1, -1 do
            if styles[i].class == world.class then
                table.remove(styles, i)
            end
        end
    end
    dui.fake.login()
    local page = Pages.open(session, dui, "Lustre.portraits")
    -- Picks an entry of "Settings for".
    function page.pick(id)
        session:script(page.row("Settings for").control, "OnClick")
        dui.fake.menu.pick(id)
        page.refresh()
    end
    page.session = session
    return page, ns, dui, world
end

local function list(values)
    return table.concat(values, ", ")
end

local function setting(dui, path, value)
    dui.fake.playerSets("UnitFrames", path, value)
end

describe("the Portraits page", function()
    it("offers six things, and starts with the ring, None in use", function()
        local page, _, dui = boot()
        assert.equals("Settings for, Stack looks, Undo the last change, Ring", list(page.shown()))
        assert.equals("None, Bevel, Twin, Rope, Gem, Studs, Brushed metal", list(page.tiles("Ring")))
        assert.equals("None", page.checked("Ring"))
        assert.equals("Now: DaylightUI's own ring", page.now())
        page.pick("elite")
        local names = {}
        for i, key in ipairs(dui.fake.menu.keys) do
            names[i] = dui.fake.menu.values[key]
        end
        assert.equals("Ring, Elites and bosses, Rares, Your own portrait, Animated circle, 3D portrait", list(names))
    end)

    it("picks a ring, its studs and both colors, and takes the last click back", function()
        local page, ns = boot()
        page.click("Ring", "Studs")
        assert.equals("studs", ns.Get("ring"))
        assert.equals("Steel, Gold, Iron, Your color", list(page.tiles("Studs")))
        assert.equals(nil, page.row("Stud color"))
        page.click("Studs", "Your color")
        assert.equals("tint", ns.Get("studs"))
        assert.truthy(page.row("Stud color"))
        page.click("Ring color", "Accent color")
        local gradient = ns.GradientData.gradients[1]
        page.click(gradient.pack, gradient.name)
        assert.equals("gradient:" .. gradient.key, ns.Get("ringColor"))
        assert.equals("Now: Studs, " .. gradient.name, page.now())
        assert.equals("accent", ns.Get("studsColor"))
        page.click("Undo the last change")
        assert.equals("accent", ns.Get("ringColor"))
        page.click("Ring", "Rope")
        assert.equals(nil, page.row("Studs"))
        assert.truthy(page.files(page.tile("Ring", "Rope")):find("ring-rope", 1, true))
        assert.truthy(page.files(page.tile("Ring", "None")):find("daylight-ring", 1, true))
    end)

    it("says why a ring does not show, and fixes it", function()
        local page, _, dui = boot()
        setting(dui, "player.portrait", "none")
        assert.equals(nil, page.why()) -- nothing is picked
        page.click("Ring", "Bevel")
        assert.truthy(page.why():find("portrait is off", 1, true))
        page.fix()
        assert.equals("class", dui.fake.modules.UnitFrames.db.player.portrait)
        assert.equals(nil, page.why())
        for _, case in ipairs({
            { "player.portraitLook", "bare", "no ring" },
            { "player.portraitRingWidth", "none", "turned off" },
            { "player.portraitRingWidth", "hairline", "one pixel" },
        }) do
            setting(dui, case[1], case[2])
            assert.truthy(page.why():find(case[3], 1, true), case[3])
            page.fix()
            assert.equals(nil, page.why())
        end
    end)

    it("keeps an image, look and color for each rank", function()
        local page, ns = boot()
        page.pick("elite")
        assert.equals("None, Drake, Phoenix, Serpent, Thorned rose, Crystal crown", list(page.tiles("Image")))
        assert.equals(nil, page.row("Drawn, realistic or metal"))
        assert.equals("DaylightUI's color", page.checked("Color"))
        assert.equals("Now: DaylightUI's own dragon, DaylightUI's color", page.now())
        page.click("Image", "Phoenix")
        page.click("V2 colors", "Azure")
        assert.equals("phoenix", ns.Get("eliteArt"))
        assert.equals("color:azure:50", ns.Get("eliteColor"))
        page.pick("rare")
        assert.equals("None", page.checked("Image"))
        page.click("Image", "Serpent")
        assert.equals("serpent", ns.Get("rareArt"))
        assert.equals("daylight", ns.Get("rareColor"))
        page.pick("elite")
        assert.equals("Phoenix", page.checked("Image"))
    end)

    it("has no colors for a realistic image, and says so", function()
        local page, ns = boot()
        local words = "Realistic images keep their own colors. Pick Drawn to choose a color."
        page.pick("own")
        page.click("Image", "Drake")
        assert.equals("Drawn", page.checked("Drawn, realistic or metal"))
        assert.equals(nil, page.row(words))
        page.click("Drawn, realistic or metal", "Realistic")
        assert.equals("realistic", ns.Get("ownLook"))
        assert.truthy(page.row(words))
        assert.equals(nil, page.row("Color"))
        assert.equals(nil, page.row("Invert gradient"))
        assert.equals("Now: Drake, realistic", page.now())
        assert.truthy(page.files(page.tile("Image", "Phoenix")):find("real", 1, true))
        page.click("Image", "None") -- DaylightUI's dragon takes a color again
        assert.truthy(page.row("Color"))
    end)

    it("says why an image does not show, and fixes it", function()
        local page, _, dui = boot()
        page.pick("elite")
        assert.equals(nil, page.why())
        page.click("Image", "Drake")
        assert.equals("You see it while you target an elite or a boss.", page.why())
        setting(dui, "target.eliteDragon", false)
        assert.truthy(page.why():find("Elite dragon is off", 1, true))
        page.fix()
        assert.equals(true, dui.fake.modules.UnitFrames.db.target.eliteDragon)
        setting(dui, "target.showClassification", false)
        page.fix()
        assert.equals(true, dui.fake.modules.UnitFrames.db.target.showClassification)
        page.pick("own")
        page.click("V2 colors", "Azure")
        assert.truthy(page.why():find("no dragon to color", 1, true))
        page.fix()
        assert.equals(true, dui.fake.modules.UnitFrames.db.player.portraitDragon)
        assert.equals(nil, page.why())
    end)

    it("picks a circle for the player's class, its colors and where it shows", function()
        local page, ns = boot()
        page.pick("circle")
        assert.equals("Now: no circle", page.now())
        assert.equals(nil, page.row("Color"))
        assert.equals(nil, page.row("Sparks"))
        local names = page.tiles("Circle on your own portrait")
        assert.equals(1 + #ns.Circles.STYLES, #names)
        assert.equals("None", names[1])
        page.click("Circle on your own portrait", names[2])
        assert.equals(ns.Circles.STYLES[1].id, ns.Circles.Picked("MAGE"))
        assert.equals(true, ns.Circles.IsOn())
        assert.equals("The circle's own", page.checked("Color"))
        page.click("Made for the circles", "Gold to ember")
        assert.equals("circle:ember", ns.Circles.GradientWord("MAGE"))
        page.click("Invert gradient")
        assert.equals("circle:ember:invert", ns.Circles.GradientWord("MAGE"))
        ns.Set("circles.target", true)
        assert.equals(true, ns.Get("circles.target"))
        ns.Set("circles.simple", true)
        assert.equals(true, ns.Get("circles.simple"))
        ns.Set("circles.simple", false)
        assert.equals(false, ns.Get("circles.simple"))
        assert.equals("Few", page.checked("Sparks"))
        page.click("Sparks", "More")
        assert.equals("more", ns.Get("circles.sparks"))
        assert.truthy(page.row("Turning speed"))
        assert.equals("Full", page.checked("Width"))
        page.click("Width", "Narrow")
        assert.equals("narrow", ns.Get("circles.width"))
        page.click("Undo the last change")
        assert.equals("full", ns.Get("circles.width"))
        ns.Set("circles.reverse", true)
        assert.equals(true, ns.Get("circles.reverse"))
        assert.equals(nil, page.row("Follow my talents")) -- a client without the calls
        ns.Set("circles.target", false)
        page.click("Circle on your own portrait", "None")
        assert.equals(false, ns.Circles.IsOn())
    end)

    it("offers every class all circles, its own first, named and in the order of the list", function()
        for class, want in pairs({
            WARLOCK = "None, Fumes, Hex",
            PALADIN = "None, Oathbound",
            PRIEST = "None, Vesper",
            WARRIOR = "None, Battle-forged",
            ROGUE = "None, Venom and Shadow",
            DRUID = "None, Wildgrove",
            HUNTER = "None, Wild Hunt",
            SHAMAN = "None, Stormcall",
        }) do
            local page, ns = boot({ class = class })
            page.pick("circle")
            local names = page.tiles("Circle on your own portrait")
            assert.equals(1, (string.find(list(names), want, 1, true)), list(names))
            assert.equals(1 + #ns.Circles.STYLES, #names)
            for i, design in ipairs(ns.Circles.AllFor(class)) do -- the others say which class they are from
                local from = design.class ~= class and " (" .. ns.Circles.ClassName(design.class) .. ")" or ""
                assert.equals(design.label .. from, names[i + 1])
            end
            page.click("Circle on your own portrait", names[2])
            assert.equals(ns.Circles.StylesFor(class)[1].id, ns.Circles.Picked(class))
            assert.equals("The circle's own", page.checked("Color"))
            assert.equals(nil, ns.circlesError)
        end
    end)

    it("saves the design whose tile is clicked, for every design of every class", function()
        local clicked = 0
        for _, class in ipairs({
            "MAGE",
            "WARLOCK",
            "PALADIN",
            "PRIEST",
            "WARRIOR",
            "ROGUE",
            "DRUID",
            "HUNTER",
            "SHAMAN",
        }) do
            local page, ns = boot({ class = class })
            page.pick("circle")
            local before = "none"
            for _, design in ipairs(ns.Circles.StylesFor(class)) do
                page.click("Circle on your own portrait", design.label)
                assert.equals(design.id, ns.Circles.Picked(class))
                assert.equals(design.label, page.checked("Circle on your own portrait"))
                assert.equals("Now: " .. design.label .. ", " .. design.gradient.name, page.now())
                page.click("Undo the last change")
                assert.equals(before, ns.Circles.Picked(class))
                page.click("Circle on your own portrait", design.label)
                before, clicked = design.id, clicked + 1
            end
        end
        assert.equals(12, clicked)
    end)

    it("undoes the very first pick of a circle", function()
        local page, ns = boot()
        page.pick("circle")
        page.click("Circle on your own portrait", page.tiles("Circle on your own portrait")[2])
        page.click("Undo the last change")
        assert.equals("none", ns.Circles.Picked("MAGE"))
        assert.equals(false, ns.Circles.IsOn())
    end)

    it("offers a class without circles of its own those of the others", function()
        local page, ns = boot({ class = "WARRIOR", noCircles = true })
        page.pick("circle")
        local first = page.tiles("Circle on your own portrait")[2]
        assert.equals(
            ns.Circles.STYLES[1].label .. " (" .. ns.Circles.ClassName(ns.Circles.STYLES[1].class) .. ")",
            first
        )
        page.click("Circle on your own portrait", first)
        assert.equals(ns.Circles.STYLES[1].id, ns.Circles.Picked("WARRIOR"))
        assert.equals(true, ns.Circles.IsOn())
        assert.truthy(page.row("Color"))
        assert.equals(nil, ns.circlesError)
    end)

    it("says that a circle stands still while DaylightUI's motion is off", function()
        local page, _, dui = boot()
        page.pick("circle")
        page.click("Circle on your own portrait", page.tiles("Circle on your own portrait")[2])
        assert.equals(nil, page.why())
        dui.fake.playerSets("general", "motion", false)
        assert.truthy(page.why():find("stands still", 1, true))
        page.fix()
        assert.equals(true, dui.fake.general.motion)
    end)

    it("moves nothing while the page is closed, or about something else", function()
        local page, _, _, world = boot()
        assert.equals(0, (world.playing()))
        page.pick("circle")
        assert.truthy((world.playing()) > 0)
        page.close()
        assert.equals(0, (world.playing()))
        page.reopen()
        assert.truthy((world.playing()) > 0)
        page.pick("ring")
        assert.equals(0, (world.playing()))
    end)

    it("says so when a part stops working, and when another addon paints the same", function()
        local page, ns = boot()
        ns.PortraitRings.ready = false
        assert.truthy(page.why():find("does not work", 1, true))
        assert.equals(nil, page.row("Ring"))
        page.pick("elite")
        assert.truthy(page.row("Image"))
        page.click("Image", "Drake")
        ns.Ornaments.Taken = function()
            return true
        end
        assert.truthy(page.why():find("Another addon", 1, true))
    end)

    it("names an error of ours for the part it stopped, and the other parts still work", function()
        local page, ns = boot()
        for id, case in pairs({
            ring = { "PortraitRings", "ringsError", "its own ring" },
            elite = { "Ornaments", "ornamentsError", "its own dragon" },
            circle = { "Circles", "circlesError", "no circles" },
            pop = { "PortraitPop", "popError", "stay inside their frame" },
        }) do
            local part = ns[case[1]]
            part.ready, ns[case[2]] = false, "x"
            page.pick(id)
            assert.truthy(page.why():find("error in Lustre", 1, true))
            assert.truthy(page.why():find(case[3], 1, true))
            assert.falsy(page.why():find("version of DaylightUI", 1, true))
            page.pick(id == "ring" and "elite" or "ring")
            assert.falsy((page.why() or ""):find("error in Lustre", 1, true))
            part.ready, ns[case[2]] = true, nil
        end
        ns.PortraitRings.ready, ns.Ornaments.ready, ns.Circles.ready = false, false, false
        ns.PortraitPop.ready = false
        page.refresh()
        assert.equals(0, page.tall) -- no example above a page with nothing on it
        assert.equals(false, page.strip:IsShown())
    end)

    it("lets a 3D portrait step out, and says so when no portrait is 3D", function()
        local page, ns, dui = boot()
        page.pick("pop")
        assert.equals("Off, 25% larger, 50% larger, 75% larger", list(page.tiles("Step out of the frame")))
        assert.equals("Off", page.checked("Step out of the frame"))
        assert.equals(nil, page.row("Focus"))
        assert.equals(nil, page.why())
        page.click("Step out of the frame", "50% larger")
        assert.equals("50", ns.Get("portraitPop"))
        assert.truthy(
            page.row("Your portrait") and page.row("Target") and page.row("Focus") and page.row("Other frames")
        )
        assert.truthy(page.why():find("not 3D in DaylightUI", 1, true))
        page.fix()
        assert.equals("3d", dui.fake.modules.UnitFrames.db.player.portrait)
        assert.equals(nil, page.why())
        setting(dui, "player.portraitLook", "bare")
        assert.truthy(page.why():find("nothing to step out of", 1, true))
        page.fix()
        assert.equals(nil, page.why())
        assert.equals("Now: steps out of the frame, 50% larger", page.now())
        for _, id in ipairs(ns.PortraitPop.FRAMES) do
            ns.Set("portraitPopOn." .. id, false)
        end
        page.refresh()
        assert.truthy(page.why():find("No frame is switched on", 1, true))
        assert.equals(nil, ns.popError)
    end)

    local function example(page)
        page.refresh()
        return page.stage
    end
    local function has(page, host, file, first, last)
        local found = page.colors(host, file)
        assert.truthy(found:find(page.key(first, last), 1, true), page.key(first, last) .. " is not in:\n" .. found)
    end

    it("draws the picked ring in the picked colors in the example, and the old ones after Undo", function()
        local page, ns = boot()
        page.click("Ring", "Bevel")
        page.click("V2 colors", "Azure")
        local azure = ns.Tints.Stops("color:azure:50")[1]
        has(page, example(page), "ring-bevel", azure)
        page.click("V2 colors", "Teal")
        has(page, example(page), "ring-bevel", ns.Tints.Stops("color:teal:50")[1])
        page.click("Undo the last change")
        has(page, example(page), "ring-bevel", azure)
        page.click("Ring", "Rope")
        assert.truthy(page.files(example(page)):find("ring-rope", 1, true))
        assert.equals(nil, page.files(example(page)):find("ring-bevel", 1, true))
        page.click("Undo the last change")
        assert.truthy(page.files(example(page)):find("ring-bevel", 1, true))
    end)

    it("draws DaylightUI's own ring in the color its settings give it while nothing is picked", function()
        local page, _, dui = boot()
        local uf = dui.fake.modules.UnitFrames
        uf.ns.UF.RING_LIT_FILE = "daylight-lit"
        dui.Gradients.PaintRGB = function()
            return { 0.7, 0.4, 0 }, { 1, 0.9, 0.4 }
        end
        dui.Style.BAND_LIT = { 0.6, 0.5, 0.4 }
        dui.Style.GRADIENT_SHAPE = { { 0.1, 0, 0 }, { 0.2, 0, 0 } }
        for mode, want in pairs({
            class = { { 0.7, 0.4, 0 }, { 1, 0.9, 0.4 } }, -- bottom, top
            dark = { dui.Style.BAND, dui.Style.BAND_LIT },
            daylight = dui.Style.GRADIENT_SHAPE,
            light = { { 0.3, 0.3, 0.4 } },
        }) do
            uf.db.player.portraitRing = mode
            has(page, example(page), "daylight-ring", want[1], want[2])
            has(page, page.tile("Ring", "None"), "daylight-ring", want[1], want[2])
        end
        uf.db.player.portraitRing = "accent"
        has(page, example(page), "daylight-lit", { 0.9, 0.6, 0.3 })
        dui.fake.general.accentStops = { { 0, 0, 1 }, { 0, 1, 0 } }
        has(page, example(page), "daylight-ring", { 0, 0, 1 }, { 0, 1, 0 })
    end)

    it("draws the picked image, its colors and its realistic look in the example, and takes them back", function()
        local page, ns = boot()
        page.pick("elite")
        page.click("Image", "Drake")
        page.click("V2 colors", "Azure")
        local azure = ns.Tints.Stops("color:azure:50")[1]
        has(page, example(page), "ornament-drake-round.png", azure)
        assert.truthy(page.files(example(page)):find("shine", 1, true))
        local gradient = ns.GradientData.gradients[1]
        page.click(gradient.pack, gradient.name)
        has(page, example(page), "ornament-drake-round.png", gradient.stops[#gradient.stops], gradient.stops[1])
        page.click("Undo the last change")
        has(page, example(page), "ornament-drake-round.png", azure)
        page.click("Drawn, realistic or metal", "Realistic")
        assert.equals(page.key({ 1, 1, 1 }), page.colors(example(page), "ornament-drake-round-real"))
        assert.equals(nil, page.files(example(page)):find("shine", 1, true))
        page.click("Undo the last change")
        has(page, example(page), "ornament-drake-round.png", azure)
        page.click("Image", "Serpent")
        assert.truthy(page.files(example(page)):find("ornament-serpent", 1, true))
        page.click("Undo the last change")
        assert.equals(nil, page.files(example(page)):find("ornament-serpent", 1, true))
    end)

    it("turns the images for the player's own portrait round, as they are in game", function()
        local page, _, dui = boot()
        page.pick("own")
        assert.equals(nil, (page.files(example(page)) or ""):find("daylight-dragon", 1, true)) -- it is off
        setting(dui, "player.portraitDragon", true)
        for _, rank in ipairs({ "elite", "rare", "own" }) do
            page.pick(rank)
            local mine = rank == "own"
            assert.equals(mine and 1 or 0, page.turned(example(page), "daylight-dragon"))
            assert.equals(mine and 1 or 0, page.turned(page.tile("Image", "None"), "daylight-dragon"))
            assert.equals(mine and 2 or 0, page.turned(page.tile("Image", "Phoenix"), "ornament-phoenix"))
            page.click("Image", "Drake")
            assert.equals(mine and 2 or 0, page.turned(example(page), "ornament-drake"))
            local look = page.tile("Drawn, realistic or metal", "Realistic")
            assert.equals(mine and 1 or 0, page.turned(look, "ornament-drake-round-real"))
        end
    end)

    it("gives DaylightUI's dragon its own color back with None, in one step of Undo", function()
        local page, ns = boot()
        page.pick("elite")
        page.click("Image", "Drake")
        page.click("V2 colors", "Azure")
        page.click("Image", "None")
        assert.equals("dragon", ns.Get("eliteArt"))
        assert.equals("daylight", ns.Get("eliteColor"))
        page.click("Undo the last change")
        assert.equals("drake", ns.Get("eliteArt"))
        assert.equals("color:azure:50", ns.Get("eliteColor"))
        page.click("Image", "None")
        page.click("V2 colors", "Teal") -- the dragon alone can still take one
        assert.equals("dragon", ns.Get("eliteArt"))
        assert.equals("color:teal:50", ns.Get("eliteColor"))
    end)

    it("draws the picked circle and gradient in the example, and takes them back", function()
        local page, ns = boot()
        page.pick("circle")
        local function shown()
            page.refresh()
            for picture, r in pairs(ns.Circles.rings) do
                if r.sample and picture:GetParent():GetParent() == page.stage then
                    return picture:IsShown() and r.root:IsShown() and r or nil
                end
            end
        end
        assert.equals(nil, shown())
        local design = ns.Circles.STYLES[1]
        page.click("Circle on your own portrait", design.label)
        assert.equals(ns.Circles.Gradient(nil, design).stops, shown().gradient.stops)
        page.click("Made for the circles", "Gold to ember")
        assert.equals(ns.Circles.Gradient("circle:ember", design).stops, shown().gradient.stops)
        page.click("Undo the last change")
        assert.equals(ns.Circles.Gradient(nil, design).stops, shown().gradient.stops)
        page.click("Circle on your own portrait", "None")
        assert.equals(nil, shown())
    end)

    it("shows width, direction and sparks in the example", function()
        local page, ns = boot()
        page.pick("circle")
        local function shown()
            page.refresh()
            for picture, r in pairs(ns.Circles.rings) do
                if r.sample and picture:GetParent():GetParent() == page.stage then
                    return r
                end
            end
        end
        page.click("Circle on your own portrait", ns.Circles.STYLES[1].label)
        local r = shown()
        local radius, wide = r.R, r.root:GetWidth()
        assert.equals(4, #r.sparks)
        assert.equals(1, r.way)
        page.click("Sparks", "More")
        assert.equals(8, #shown().sparks)
        page.click("Sparks", "None")
        assert.equals(0, #shown().sparks)
        ns.Set("circles.reverse", true)
        assert.equals(-1, shown().way)
        page.click("Width", "Narrow")
        assert.equals(radius, shown().R) -- the same hole
        assert.is_true(shown().root:GetWidth() < 0.8 * wide)
    end)

    it("has two sliders, for settings that exist and with their defaults", function()
        local page, ns = boot()
        local found = {}
        for _, row in ipairs(page.rows) do
            local item = row.item
            if item.type == "slider" then
                found[#found + 1] = table.concat({ item.key, item.min, item.max, item.step }, " ")
                assert.equals(ns.Default(item.key), item.default)
                assert.equals(item.default, ns.Get(item.key))
            end
        end
        assert.equals("circles.speed 0.25 3 0.25, circles.bright 0.2 1 0.05", list(found))
    end)

    it("puts everything back with Reset page, for every class, and grays Undo out", function()
        local page, ns, dui = boot()
        for key, value in pairs({
            stackLooks = true,
            portraitPop = "75",
            ["portraitPopOn.target"] = false,
            ringMetal = "divine-ruby",
            ownMetal = "divine-ruby",
            ring = "studs",
            ringColor = "color:azure:50",
            studs = "tint",
            studsColor = "color:teal:50",
            eliteArt = "drake",
            eliteColor = "color:azure:50",
            eliteLook = "realistic",
            rareArt = "serpent",
            ownArt = "phoenix",
            ownColor = "accent",
            ["circles.target"] = true,
            ["circles.speed"] = 2,
            ["circles.sparks"] = "more",
            ["circles.simple"] = true,
        }) do
            ns.Set(key, value)
        end
        page.pick("circle")
        page.click("Circle on your own portrait", page.tiles("Circle on your own portrait")[2])
        page.click("Made for the circles", "Gold to ember")
        for _, class in ipairs(ns.Circles.CLASSES) do
            local designs = ns.Circles.StylesFor(class.id)
            ns.Circles.Pick(class.id, designs[#designs].id)
            ns.Circles.PickGradient(class.id, "circle:ember")
            assert.equals(designs[#designs].id, ns.Circles.Picked(class.id))
            assert.equals("circle:ember", ns.Circles.GradientWord(class.id))
        end
        dui.fake.modules.Lustre.options.pages[13].resetAll()
        page.refresh()
        for _, key in ipairs({ "stackLooks", "portraitLast", "ring", "ringColor", "ringMetal", "studs", "studsColor" }) do
            assert.equals(ns.Default(key), ns.Get(key))
        end
        assert.equals("off", ns.Get("portraitPop"))
        assert.equals(true, ns.Get("portraitPopOn.target"))
        for _, rank in ipairs({ "elite", "rare", "own" }) do
            for _, name in ipairs({ "Art", "Color", "Look", "Metal" }) do
                assert.equals(ns.Default(rank .. name), ns.Get(rank .. name))
            end
        end
        for key, value in pairs(ns.Circles.DEFAULTS) do
            assert.equals(value, ns.Get("circles." .. key))
        end
        for _, class in ipairs(ns.Circles.CLASSES) do
            assert.equals("none", ns.Circles.Picked(class.id))
            assert.equals("design", ns.Circles.GradientWord(class.id))
        end
        assert.equals(false, ns.Circles.IsOn())
        assert.equals(true, page.row("Undo the last change").item.disabled())
    end)
end)

describe("the Portraits page: more circles", function()
    local ROW, OWN = "More circles", "Circle on your own portrait"
    local GUID = "Player-1-000A"
    local LINK = "https://github.com/V2-VanishsVault/v2-wow-addons/releases"

    -- Lustre Circles is installed. meta = more of its .toc; first = what else to prepare.
    local function installed(meta, first)
        return function(env, world)
            env.UnitGUID = function()
                return GUID
            end
            local data = {}
            assert(loadfile("addons/Lustre/CircleDesigns.lua"))("Lustre", data)
            local glacier = data.CircleDesigns[1]
            glacier.id, glacier.label, glacier.tree = "glacier", "Glacier", 3
            world.installed.LustreCircles = {
                AllowAddOnTableAccess = "1",
                ["X-Lustre-Pack-Api"] = "1",
                onLoad = function()
                    return { api = 1, kind = "circles", folder = "Pack\\", designs = { glacier } }
                end,
            }
            for key, value in pairs(meta or {}) do
                world.installed.LustreCircles[key] = value
            end
            env.C_AddOns.GetAddOnMetadata = function(name, field)
                return (world.installed[name] or world.metadata[name] or {})[field]
            end
            if first then
                first(env, world)
            end
        end
    end
    local function words(page)
        page.refresh()
        local out = {}
        for i, text in ipairs(page.row(ROW).texts) do
            out[i] = text:IsShown() and text:GetText() or ""
        end
        return list(out)
    end

    it("says truthfully that the pack is not out, on the circles alone, and shows the link", function()
        local page, _, dui = boot()
        assert.equals(nil, page.row(ROW))
        page.pick("circle")
        assert.truthy(words(page):find("17 more circles", 1, true))
        assert.truthy(words(page):find("not out yet", 1, true))
        local box = dui.fake.inputs[#dui.fake.inputs]
        assert.is_false(box:IsShown())
        page.click(ROW)
        assert.is_true(box:IsShown())
        assert.equals(LINK, box:GetText())
        assert.truthy(words(page):find("Press Ctrl+C", 1, true))
        box:SetText("typed over")
        page.session:script(box, "OnTextChanged", true)
        assert.equals(LINK, box:GetText())
        page.click(ROW)
        assert.is_false(box:IsShown())
    end)

    it("loads the pack when its circles are looked at, and lists them by talent tree", function()
        local page, ns = boot({ prepare = installed() })
        page.session:flush()
        assert.equals("ready", ns.Packs.State("circles"))
        page.pick("circle")
        page.session:flush()
        assert.equals("loaded", ns.Packs.State("circles"))
        page.refresh()
        assert.equals(nil, page.row(ROW))
        assert.equals(1, (list(page.tiles(OWN)):find("None, Astral, Glacier, Summoner, Moonscript, Fumes", 1, true)))
        assert.equals("Frost", page.tile(OWN, "Glacier").testTexts[2]:GetText())
        assert.equals("", page.tile(OWN, "Summoner").testTexts[2]:GetText())
        page.click(OWN, "Glacier")
        assert.equals("glacier", ns.Get("circles.Mage.design"))
        assert.equals("Now: Glacier, Ice blue", page.now())
        assert.equals(nil, page.why())
    end)

    it("waits for the end of a fight without drawing the page again and again", function()
        local page, ns, dui = boot({ prepare = installed() })
        local count = 0
        dui.API.RefreshOptions = function() -- as in the game: it draws the open page
            count = count + 1
            page.refresh()
        end
        page.session:setCombat(true)
        page.pick("circle")
        page.session:flush(20)
        assert.equals("ready", ns.Packs.State("circles"))
        assert.equals(true, count < 3, "drawn " .. count .. " times") -- each drawing would ask for the next, without end
        page.session:setCombat(false)
        page.session:flush()
        page.refresh()
        assert.equals("loaded", ns.Packs.State("circles"))
        assert.truthy(page.tile(OWN, "Glacier"))
    end)

    it("says so when the pack is there but the picked circle is not in it", function()
        local page, ns = boot({
            saved = { Lustre = { circles = { Mage = { design = "pyre" } } } },
            prepare = installed(),
        })
        page.pick("circle")
        page.session:flush()
        assert.equals("loaded", ns.Packs.State("circles"))
        assert.equals("Your circle Pyre is not in your version of Lustre Circles. Astral shows until then.", page.why())
        assert.equals("pyre", ns.Get("circles.Mage.design"))
    end)

    it("switches on a pack that is off", function()
        local page, ns = boot({
            prepare = installed(nil, function(_, world)
                world.disabledAddOns.LustreCircles = { [GUID] = true }
            end),
        })
        page.pick("circle")
        assert.truthy(words(page):find("installed but switched off", 1, true))
        page.click(ROW)
        assert.equals("loaded", ns.Packs.State("circles"))
        assert.equals(nil, page.row(ROW))
    end)

    it("says which side is too old, and offers no button then", function()
        for api, want in pairs({ ["2"] = "needs a newer Lustre", ["0"] = "This Lustre needs a newer Lustre Circles" }) do
            local page = boot({ prepare = installed({ ["X-Lustre-Pack-Api"] = api }) })
            page.pick("circle")
            assert.truthy(words(page):find(want, 1, true), words(page))
            assert.is_false(page.row(ROW).control:IsShown())
        end
    end)

    it("says why a pack did not load, and tries again", function()
        local page, ns, _, world = boot({ prepare = installed({ loadError = "CORRUPT" }) })
        page.pick("circle")
        page.session:flush()
        assert.truthy(words(page):find("could not be loaded", 1, true))
        page.session.world.installed.LustreCircles.loadError = nil
        page.click(ROW)
        assert.equals("loaded", ns.Packs.State("circles"))
        assert.truthy(world)
    end)

    it("names a picked circle that is not there, and what shows meanwhile", function()
        local page, ns = boot({ saved = { Lustre = { circles = { Mage = { design = "glacier" } } } } })
        page.pick("circle")
        assert.equals(
            "Your circle Glacier is in Lustre Circles, which is not out yet. Astral shows until then.",
            page.why()
        )
        assert.equals(nil, page.checked(OWN))
        page.click(OWN, "None")
        assert.equals("none", ns.Get("circles.Mage.design"))
        assert.is_false(ns.Circles.IsOn())
    end)

    it("offers to follow the talents, and says what it found", function()
        local points, names = { 0, 0, 5 }, { "Arcane", "Fire", "Frost" }
        local page, ns = boot({
            prepare = function(env)
                env.C_SpecializationInfo = {
                    GetActiveSpecGroup = function()
                        return 1
                    end,
                    GetCombatConfigIDForSpecGroup = function()
                        return 77
                    end,
                }
                env.C_Traits = {
                    GetConfigInfo = function()
                        return { treeIDs = { 9 } }
                    end,
                    GetGroupDisplayInfoByTreeID = function()
                        local out = {}
                        for i, name in ipairs(names) do
                            out[i] = { groupID = i, displayName = name }
                        end
                        return out
                    end,
                    GetGroupCurrencyInfo = function()
                        local out = {}
                        for i, spent in ipairs(points) do
                            out[i] = { traitNodeGroupID = i, currencyInfos = { { spent = spent } } }
                        end
                        return out
                    end,
                }
            end,
        })
        local FOLLOW = "Follow my talents"
        page.pick("circle")
        assert.equals(nil, page.row(FOLLOW)) -- nothing to follow with while there is no circle
        page.click(OWN, "Summoner")
        assert.truthy(page.row(FOLLOW))
        page.click(FOLLOW)
        assert.equals(true, ns.Get("circles.followTalents"))
        assert.truthy(list({ page.row(FOLLOW).texts[2]:GetText() }):find("Frost", 1, true))
        assert.equals(
            "The circle of your talents, Glacier, is in Lustre Circles, which is not out yet. Summoner shows instead.",
            page.why()
        )
        points[1] = 20
        page.session:fire("TRAIT_CONFIG_UPDATED", 77)
        page.session:flush()
        assert.equals("Now: Astral, Violet to pink", page.now())
        assert.equals("Summoner", page.checked(OWN)) -- the pick stays
        points[1] = 5
        page.session:fire("TRAIT_CONFIG_UPDATED", 77)
        page.session:flush()
        page.refresh()
        assert.truthy(page.row(FOLLOW).texts[2]:GetText():find("No talent tree leads", 1, true))
        points[1], names[1] = 20, "Arkan"
        page.session:fire("TRAIT_CONFIG_UPDATED", 77)
        page.session:flush()
        page.refresh()
        assert.truthy(page.row(FOLLOW).texts[2]:GetText():find("not known", 1, true))
        assert.equals("Now: Summoner, Ice blue", page.now())
    end)
end)
