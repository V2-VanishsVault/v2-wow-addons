-- PortraitLooks.lua (ADR-0119): the ring, the image on the player's own portrait and the animated circle take turns,
-- or are stacked. A look that rests is not drawn and costs nothing, and its pick stays saved.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Portraits = dofile("tests/stubs/portraits.lua")
local Pages = dofile("tests/stubs/pages.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "/GradientPage%.lua$" } }

local function boot(saved)
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, { saved = { Lustre = saved or {} }, general = { motion = true } })
    local world = Portraits.install(session, dui)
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
    dui.fake.addScope("Nameplates", {})
    local UF = { RING_FILE = "daylight-ring", RING_COLOR = { 0.3, 0.3, 0.4 }, DRAGON_FILE = "daylight-dragon" }
    UF.PaintElite = function() end
    dui.fake.modules.UnitFrames.ns = { UF = UF }
    local ns = session:load("Lustre")
    dui.fake.login()
    return ns, dui, world, session
end

local function set(dui, path, value)
    dui.fake.playerSets("Lustre", path, value)
end

-- How many painters and listeners are held now.
local function held(world)
    local n = 0
    for _, one in ipairs(world.painters) do
        n = n + (one.dead and 0 or 1)
    end
    for _, one in ipairs(world.listeners) do
        n = n + ((one.dead or one.event ~= "FrameMade") and 0 or 1)
    end
    return n
end

local ALL = { ring = "rope", ownArt = "drake", circles = { Mage = { design = "astral" } } }
local function saved(more)
    local out = {}
    for key, value in pairs(ALL) do
        out[key] = value
    end
    for key, value in pairs(more or {}) do
        out[key] = value
    end
    return out
end

local function shows(ns)
    local out = {}
    for _, id in ipairs({ "ring", "own", "circle" }) do
        out[#out + 1] = ns.PortraitLooks.Shows(id) and id or nil
    end
    return table.concat(out, " ")
end

describe("portrait looks", function()
    it("knows the classes' names that Circles.lua saves under", function()
        local ns = boot()
        assert.equals(#ns.Circles.CLASSES, #ns.PortraitLooks.CLASSES)
        local names = {}
        for _, name in ipairs(ns.PortraitLooks.CLASSES) do
            names[name] = true
        end
        for _, class in ipairs(ns.Circles.CLASSES) do
            assert.equals(true, names[class.name])
        end
    end)

    it("is off by default: one look at a time", function()
        local ns = boot()
        assert.equals(false, ns.Default("stackLooks"))
        assert.equals("", ns.Default("portraitLast"))
        assert.equals(nil, ns.PortraitLooks.Turn())
    end)

    it("shows circle, then image, then ring when an older version saved several, and deletes nothing", function()
        local ns, dui = boot(saved())
        assert.equals("circle", shows(ns))
        assert.equals(true, ns.Circles.IsOn())
        set(dui, "circles.Mage.design", "none")
        assert.equals("own", shows(ns))
        assert.equals(false, ns.Circles.IsOn())
        set(dui, "ownArt", "dragon")
        assert.equals("ring", shows(ns))
        assert.equals("rope", ns.Get("ring"))
    end)

    it("shows the one picked last, also when that pick is None", function()
        for _, last in ipairs({ "ring", "own", "circle" }) do
            assert.equals(last, shows((boot(saved({ portraitLast = last })))))
        end
        local ns = boot(saved({ portraitLast = "ring", ring = "none" }))
        assert.equals("ring", shows(ns))
        assert.equals(false, ns.Circles.IsOn())
        -- A word of a later version counts as not known.
        assert.equals("circle", shows((boot(saved({ portraitLast = "hat" })))))
    end)

    it("draws only the look with the turn, and all of them stacked", function()
        local ns, dui, world = boot(saved({ portraitLast = "circle" }))
        local frame = world.frame("unit", "player")
        frame.dragon = frame.portrait:CreateTexture()
        world.paint(frame)
        assert.equals(true, ns.Circles.rings[frame].root:IsShown())
        assert.equals(false, ns.Ornaments.Covers(frame) == true)
        set(dui, "portraitLast", "ring")
        assert.equals(false, ns.Circles.rings[frame].root:IsShown())
        assert.equals(0, (world.playing()))
        assert.equals(false, ns.Circles.IsOn())
        set(dui, "stackLooks", true)
        assert.equals("ring own circle", shows(ns))
        assert.equals(true, ns.Circles.rings[frame].root:IsShown())
        assert.equals("drake", ns.Get("ownArt"))
        assert.equals("rope", ns.Get("ring"))
    end)

    it("holds nothing for a look that rests", function()
        -- Each look alone, and the same look with the others saved but resting, ask DaylightUI for the same.
        for look, alone in pairs({
            ring = { ring = "rope" },
            own = { ownArt = "drake" },
            circle = { circles = { Mage = { design = "astral" } } },
        }) do
            local _, _, one = boot(alone)
            local _, _, several = boot(saved({ portraitLast = look }))
            assert.truthy(held(one) > 0, look)
            assert.equals(held(one), held(several))
        end
        local _, _, none = boot(saved({ portraitLast = "ring", ring = "none" }))
        assert.equals(0, held(none))
    end)

    it("rests the circles of other players only while our ring is on their portraits", function()
        local ns, dui, world = boot({ ring = "rope", circles = { target = true } })
        local frame = world.frame("unit", "target")
        assert.equals(nil, ns.Circles.rings[frame])
        set(dui, "stackLooks", true)
        assert.equals(true, ns.Circles.rings[frame].root:IsShown())
        set(dui, "stackLooks", false)
        assert.equals(false, ns.Circles.rings[frame].root:IsShown())
        set(dui, "ring", "none")
        assert.equals(true, ns.Circles.rings[frame].root:IsShown())
        assert.equals(nil, ns.circlesError)
    end)

    it("never rests the images of elites and rares", function()
        local ns = boot(saved({ portraitLast = "circle", eliteArt = "phoenix" }))
        assert.equals(false, ns.PortraitLooks.Shows("own"))
        assert.equals(true, #ns.Ornaments.PageStops("elite") > 0)
        assert.equals("phoenix", ns.Get("eliteArt"))
    end)
end)

describe("portrait looks on the page", function()
    local function open(more)
        local ns, dui, world, session = boot(more)
        local page = Pages.open(session, dui, "Lustre.portraits")
        function page.pick(id)
            session:script(page.row("Settings for").control, "OnClick")
            dui.fake.menu.pick(id)
            page.refresh()
        end
        return page, ns, dui, world
    end
    local CIRCLE = "Circle on your own portrait"

    -- What the example draws. A circle's frame gets its parent late, so page.files does not see it.
    local function drawn(page, ns)
        page.refresh()
        local files, out = page.files(page.stage) or "", {}
        for _, one in ipairs({ { "ring-rope", "ring" }, { "ornament-drake", "image" } }) do
            out[#out + 1] = string.find(files, one[1], 1, true) and one[2] or nil
        end
        for picture, r in pairs(ns.Circles.rings) do
            if r.sample and picture:GetParent():GetParent() == page.stage and picture:IsShown() then
                out[#out + 1] = r.root:IsShown() and "circle" or nil
            end
        end
        return table.concat(out, " ")
    end

    it("gives the turn to every pick, and Undo gives it back", function()
        local page, ns = open()
        page.click("Ring", "Rope")
        assert.equals("ring", ns.Get("portraitLast"))
        assert.equals("ring", drawn(page, ns))
        page.pick("own")
        page.click("Image", "Drake")
        assert.equals("own", ns.Get("portraitLast"))
        assert.equals("image", drawn(page, ns))
        page.pick("circle")
        page.click(CIRCLE, "Astral")
        assert.equals("circle", ns.Get("portraitLast"))
        assert.equals("circle", drawn(page, ns))
        page.click("Undo the last change")
        assert.equals("own", ns.Get("portraitLast"))
        assert.equals("none", ns.Circles.Picked("MAGE"))
        assert.equals("image", drawn(page, ns))
        assert.equals("rope", ns.Get("ring"))
        page.pick("elite") -- a mark of rank takes no turn
        page.click("Image", "Phoenix")
        assert.equals("own", ns.Get("portraitLast"))
    end)

    it("says which look rests and why, and a button gives it its turn", function()
        local page, ns = open(saved({ portraitLast = "circle" }))
        assert.equals(
            "Your ring rests: your animated circle shows, because one look shows at a time and you picked it last.",
            page.why()
        )
        page.fix()
        assert.equals("ring", ns.Get("portraitLast"))
        assert.equals(
            "Your own image and your animated circle rest, because only one look shows at a time.",
            page.why()
        )
        page.fix()
        assert.equals(true, ns.Get("stackLooks"))
        assert.equals("Stack looks is on, so your looks show together.", page.why())
        page.fix() -- the same button takes it back
        assert.equals(false, ns.Get("stackLooks"))
        assert.equals("ring", drawn(page, ns))
        page.fix()
        assert.equals(true, ns.Get("stackLooks"))
        page.click("Undo the last change")
        assert.equals(false, ns.Get("stackLooks"))
    end)

    it("has other words when nothing tells what was picked last, and after None", function()
        local page, ns = open(saved())
        assert.equals("Your ring rests: your animated circle shows, because only one look shows at a time.", page.why())
        page.pick("circle")
        page.click(CIRCLE, "None")
        page.pick("ring")
        assert.equals(
            "Your ring rests: your animated circle has its turn, because you picked None there last.",
            page.why()
        )
        assert.equals("Now: none of these looks", page.now())
        assert.equals("", drawn(page, ns))
    end)

    it("keeps the look that shows when None is clicked on one that rests", function()
        local TITLE = { ring = "Ring", own = "Image", circle = CIRCLE }
        local WORD = { ring = "ring", own = "image", circle = "circle" }
        for shown, word in pairs(WORD) do
            for resting, title in pairs(TITLE) do
                if resting ~= shown then
                    local page, ns = open(saved({ portraitLast = shown }))
                    page.pick(resting)
                    page.click(title, "None")
                    assert.equals(shown, ns.Get("portraitLast"))
                    assert.equals(false, ns.PortraitLooks.Picked(resting))
                    assert.equals(word, drawn(page, ns))
                    page.click(title, "None") -- once more, with nothing picked there
                    assert.equals(word, drawn(page, ns))
                    page.click("Undo the last change")
                    assert.equals(true, ns.PortraitLooks.Picked(resting))
                end
            end
        end
        -- Nothing tells what was picked last: the circle shows, and None on the ring does not change that.
        local page, ns = open(saved())
        page.click("Ring", "None")
        assert.equals("circle", drawn(page, ns))
        page.pick("circle")
        page.click(CIRCLE, "None") -- None in the look that shows still shows none
        assert.equals("", drawn(page, ns))
    end)

    it("draws and names all looks with Stack looks, and one without", function()
        local page, ns = open(saved({ portraitLast = "ring" }))
        assert.equals("ring", drawn(page, ns))
        assert.truthy(page.now():find("Rope", 1, true))
        assert.falsy(page.now():find("Drake", 1, true))
        page.click("Stack looks")
        assert.equals(true, ns.PortraitLooks.Stacked())
        assert.equals("ring image circle", drawn(page, ns))
        for _, name in ipairs({ "Rope", "Drake", "Astral" }) do
            assert.truthy(page.now():find(name, 1, true), name)
        end
        page.click("Stack looks")
        assert.equals("ring", drawn(page, ns))
    end)

    it("says when the circles of other players rest because of the ring", function()
        local page, ns = open({ ring = "rope", circles = { target = true } })
        page.pick("circle")
        assert.equals("The circles of other players rest, because your ring is on their portraits.", page.why())
        page.fix()
        assert.equals(true, ns.PortraitLooks.OthersShow())
    end)

    it("picks a metal for the ring and for an image, each with its own rows, and undoes it", function()
        local page, ns = open()
        page.click("Ring", "Brushed metal")
        assert.equals(nil, page.row("Ring color"))
        page.click("Metal", "Gold")
        assert.equals("Gold", ns.Metal.MetalOf(ns.Get("ringMetal")))
        assert.equals("Gold", page.checked("Metal"))
        assert.equals(nil, page.checked("Gemstone"))
        assert.truthy(page.now():find("Now: Brushed metal, Gold, ", 1, true))
        page.click("Gemstone", page.tiles("Gemstone")[1])
        assert.equals(nil, page.checked("Metal"))
        page.click("Undo the last change")
        assert.equals("Gold", page.checked("Metal"))
        page.click("Finish", page.tiles("Finish")[1])
        assert.equals(page.tiles("Finish")[1], page.checked("Finish"))

        for _, rank in ipairs({ "elite", "rare", "own" }) do
            page.pick(rank)
            assert.equals(nil, page.row("Metal"))
            page.click("Image", "Drake")
            page.click("Drawn, realistic or metal", "Metal or gemstone")
            assert.equals(nil, page.row("Color"))
            assert.equals(ns.Default(rank .. "Metal"), ns.Get(rank .. "Metal"))
            page.click("Metal", "Gold")
            assert.equals("Gold", ns.Metal.MetalOf(ns.Get(rank .. "Metal")))
            assert.truthy(page.now():find("Now: Drake, Gold, ", 1, true))
        end
        assert.equals(nil, ns.ringsError or ns.ornamentsError)
    end)
end)
