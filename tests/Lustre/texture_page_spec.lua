-- TexturePage.lua: the Textures page with its 3D looks: what stands on it, the example, the tiles, a look for one
-- kind of bar, Undo and "Reset page".
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")
local installBars = dofile("tests/stubs/bars.lua")
local installMedia = dofile("tests/stubs/media.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "/GradientPage%.lua$" } }
local LOOKS = { "None", "Tube", "Glass", "Bevel", "Ingot", "Satin", "Velvet" }

local function boot(opts, width)
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    local bars = not (opts and opts.noStyle) and installBars(session, dui)
    local media = bars and installMedia(session, dui, bars)
    local ns = session:load("Lustre")
    dui.fake.login()
    local page = Pages.open(session, dui, "Lustre.textures", width)
    local function choose(label, id)
        session:script(page.row(label).control, "OnClick")
        dui.fake.menu.pick(id)
        page.refresh()
    end
    return page, ns, dui, session, choose, bars, media
end

-- How many textures with this file show in a frame.
local function count(page, frame, file)
    return select(2, string.gsub(page.files(frame), string.gsub(file, "%p", "%%%0"), ""))
end

-- The reset arrow of a row of ours, or nil while it is not there.
local function arrow(page, dui, label)
    page.refresh()
    local host = page.row(label).host
    for _, one in ipairs(dui.fake.iconButtons) do
        if one.file == "ui-reset.png" and one.button:GetParent() == host and one.button:IsShown() then
            return one.button
        end
    end
end

describe("the Textures page", function()
    it("starts with all bars, Fire as the example and no 3D look", function()
        local page, ns, dui, session = boot()
        local shown = page.shown()
        for i, label in ipairs({
            "Settings for",
            "Texture of the example",
            "Color of the example",
            "The texture and the color of the example change only the pictures on this page, never your bars.",
            "Undo the last change",
            "3D look",
            "Strength",
        }) do
            assert.equals(label, shown[i])
        end
        assert.equals(table.concat(LOOKS, ", "), table.concat(page.tiles("3D look"), ", "))
        assert.equals("None", page.checked("3D look"))
        assert.equals("Now: no 3D look.", page.now())
        assert.equals(nil, page.why())
        assert.equals(2, count(page, page.stage, ns.Texture("fire")))
        assert.equals(0, count(page, page.stage, "light-"))
        session:script(page.row("Texture of the example").control, "OnClick")
        assert.equals("fire", dui.fake.menu.current)
        assert.equals(#ns.Media.TEXTURES, #dui.fake.menu.keys)
        assert.equals("Futhark Runes", dui.fake.menu.values["futhark-runes"])
        session:script(page.row("Settings for").control, "OnClick")
        assert.equals(1 + #ns.Finishes.KINDS, #dui.fake.menu.keys)
    end)

    it("draws each look on its tile, in the accent and at the picked strength", function()
        local page, ns, dui = boot()
        dui.fake.playerSets("Lustre", "finishStrength", 0.6)
        for i, name in ipairs(LOOKS) do
            local tile = page.tile("3D look", name)
            assert.equals(1, count(page, tile, ns.Texture("fire")))
            assert.equals(page.key(ns.Tints.Accent()[1]), page.colors(tile, "fire"))
            local finish = ns.Finishes.FINISHES[i - 1]
            assert.equals(i == 1 and 0 or 1, count(page, tile, "light-"))
            for _, texture in ipairs(tile.testTextures) do
                if finish and texture:GetTexture() == ns.Finishes.File(finish.id) then
                    assert.equals("OVERLAY", (texture:GetDrawLayer()))
                    assert.equals(0.6, texture:GetAlpha())
                end
            end
        end
    end)

    it("puts a look on the bars at once, and Undo takes it back", function()
        local page, ns, _, session, _, bars = boot()
        local bar = bars.new("uf.player.health")
        page.click("3D look", "Glass")
        session:flush()
        assert.equals("glass", ns.Get("finish"))
        assert.equals("Glass", page.checked("3D look"))
        assert.equals("Now: Glass, a pane with its top half lit.", page.now())
        assert.equals(2, count(page, page.stage, ns.Texture("light-glass")))
        assert.equals(ns.Texture("light-glass"), bars.light(bar):GetTexture())
        page.click("Undo the last change")
        session:flush()
        assert.equals("None", page.checked("3D look"))
        assert.equals(nil, bars.light(bar))
    end)

    it("gives one kind of bar its own look, or the look of all bars", function()
        local page, ns, _, _, choose = boot({ saved = { Lustre = { finish = "tube" } } })
        choose("Settings for", "cast")
        assert.equals("Same as all bars, " .. table.concat(LOOKS, ", "), table.concat(page.tiles("3D look"), ", "))
        assert.equals("Same as all bars", page.checked("3D look"))
        assert.equals("Now: Tube, a round rod with a bright line.", page.now())
        assert.equals(1, count(page, page.tile("3D look", "Same as all bars"), "light-tube"))
        page.click("3D look", "Bevel")
        assert.equals("bevel", ns.Get("finishFor.cast"))
        assert.equals("tube", ns.Get("finish"))
        page.click("3D look", "None")
        assert.equals("Now: no 3D look.", page.now())
        choose("Settings for", "all")
        assert.equals("Tube", page.checked("3D look"))
        assert.equals(#LOOKS, #page.tiles("3D look"))
    end)

    it("shows another texture, and says when it has light of its own", function()
        local page, ns, _, _, choose = boot({ saved = { Lustre = { finish = "tube" } } })
        choose("Texture of the example", "elven-script")
        assert.equals("elven-script", ns.Get("texturePreview"))
        assert.equals(2, count(page, page.stage, ns.Texture("elven-script")))
        assert.equals(nil, page.why())
        choose("Texture of the example", "satin")
        assert.truthy(string.find(page.why(), "light of its own", 1, true))
        page.click("3D look", "None")
        assert.equals(nil, page.why())
    end)

    it("shows the look in the name of the picked texture, which goes first, and says so", function()
        local page, ns, dui =
            boot({ general = { barTexture = "lsm:Lustre Fire (Tube)" }, saved = { Lustre = { finish = "glass" } } })
        assert.equals("Now: Tube, a round rod with a bright line, from the name of your texture.", page.now())
        assert.equals(2, count(page, page.stage, ns.Texture("light-tube")))
        assert.equals("Glass", page.checked("3D look"))
        assert.equals(
            "These bars have the texture Lustre Fire (Tube). The look in its name goes before the one picked here.",
            page.why()
        )
        dui.fake.playerSets("general", "barTexture", "lsm:Lustre Fire")
        page.refresh()
        assert.equals(nil, page.why())
        assert.equals(2, count(page, page.stage, ns.Texture("light-glass")))
    end)

    it("tells when only some bars of a kind have a look in the name of their texture", function()
        local page, _, dui, _, choose, _, media = boot()
        media.slot("uf.player.health", "UnitFrames", "player.media.health")
        media.slot("uf.target.health", "UnitFrames", "target.media.health")
        dui.fake.addScope("UnitFrames", {
            player = { media = { health = "lsm:Lustre Tide (Bevel)" } },
            target = { media = { health = "general" } },
        })
        choose("Settings for", "health")
        assert.equals("Now: no 3D look.", page.now())
        assert.truthy(page.why():find("Some of these bars have the texture Lustre Tide (Bevel).", 1, true))
        dui.fake.playerSets("UnitFrames", "target.media.health", "lsm:Lustre Fire (Bevel)")
        page.refresh()
        assert.truthy(page.why():find("These bars have", 1, true) == 1)
        choose("Settings for", "cast")
        assert.equals(nil, page.why())
    end)

    it("has the choice for DaylightUI's menus as a dropdown of DaylightUI's, with Reset page", function()
        local page, ns, dui = boot()
        local item = page.row("3D versions in the texture menus").item
        assert.same({ "dropdown", "menuLooks", "all" }, { item.type, item.key, item.default })
        assert.same({ all = "All", flat = "Only the flat ones" }, item.values)
        ns.Set("menuLooks", "flat")
        dui.fake.modules.Lustre.options.pages[16].resetAll()
        assert.equals("all", ns.Get("menuLooks"))
    end)

    it("leaves that choice out when this DaylightUI cannot do it, and names an error of ours", function()
        local page, ns, dui = boot()
        dui.Media.Fetch = nil
        page.refresh()
        for _, label in ipairs(page.shown()) do
            assert.truthy(label ~= "3D versions in the texture menus" and not label:find("two ways", 1, true))
        end
        ns.menuError = "x"
        page.refresh()
        assert.truthy(page.why():find("only the flat textures", 1, true))
        ns.mediaError = "x"
        page.refresh()
        assert.truthy(page.why():find("error in Lustre", 1, true))
    end)

    it("counts what is changed, and puts a look back with the arrow of its row", function()
        local page, ns, dui, session = boot()
        assert.equals(nil, arrow(page, dui, "3D look"))
        page.click("3D look", "Tube")
        assert.equals("1 setting on this page is changed", page.shown()[1]())
        session:script(arrow(page, dui, "3D look"), "OnClick")
        assert.equals("none", ns.Get("finish"))
        assert.equals("Settings for", page.shown()[1])
        page.click("Undo the last change")
        assert.equals("tube", ns.Get("finish"))
        ns.Set("finishPlace", "cooldown")
        page.refresh()
        assert.equals(nil, arrow(page, dui, "3D look")) -- this kind has none of its own
    end)

    it("says which bars stay flat, and which take a look only by name", function()
        local page, _, _, _, choose = boot()
        local function says(words)
            return table.concat(page.shown(), "|"):find(words, 1, true) ~= nil
        end
        assert.equals(true, says("the empty part of a bar have only the flat textures"))
        assert.equals(true, says("the execute range on nameplates"))
        assert.equals(false, says("Cooldown Manager stay flat"))
        choose("Settings for", "cooldown")
        assert.equals(true, says("Cooldown Manager stay flat"))
    end)

    it("starts from the first of a list, or None, when what was saved is gone", function()
        local saved = { texturePreview = "gone", finishPlace = "gone", finish = "gone" }
        local page, ns = boot({ saved = { Lustre = saved } })
        assert.equals(2, count(page, page.stage, ns.Texture(ns.Media.TEXTURES[1].id)))
        assert.equals("None", page.checked("3D look"))
        assert.equals("Now: no 3D look.", page.now())
    end)

    it("goes back to no look with Reset page, and leaves what the page shows", function()
        local saved = { finish = "tube", finishStrength = 0.5, finishFor = { cast = "none", xp = "glass" } }
        local _, ns, dui, _, choose = boot({ saved = { Lustre = saved } })
        choose("Texture of the example", "tide")
        choose("Settings for", "xp")
        dui.fake.modules.Lustre.options.pages[16].resetAll()
        assert.equals("none", ns.Get("finish"))
        assert.equals(1, ns.Get("finishStrength"))
        for _, kind in ipairs(ns.Finishes.KINDS) do
            assert.equals("same", ns.Get("finishFor." .. kind.id))
        end
        assert.equals("tide", ns.Get("texturePreview"))
        assert.equals("xp", ns.Get("finishPlace"))
        assert.equals(1, dui.fake.lookHooks()) -- the menus
    end)

    it("says so and cannot be clicked when this DaylightUI cannot do it", function()
        local page = boot({ noStyle = true })
        assert.truthy(string.find(page.why(), "do not work", 1, true))
        assert.equals(false, page.tile("3D look", "Tube"):IsEnabled())
    end)

    it("does not blame DaylightUI for an error of ours", function()
        local page, ns = boot()
        ns.finishError = "x"
        assert.truthy(page.why():find("error in Lustre", 1, true))
        assert.falsy(page.why():find("version of DaylightUI", 1, true))
        assert.equals(false, page.tile("3D look", "Tube"):IsEnabled())
    end)

    it("names what the example is about", function()
        local page, _, _, _, choose = boot()
        assert.truthy(page.title():find("All bars", 1, true))
        choose("Settings for", "cast")
        assert.falsy(page.title():find("All bars", 1, true))
    end)

    it("draws no wider than a bar, and fits a narrow window", function()
        for _, width in ipairs({ 260, 800, 1400 }) do
            local page, ns = boot(nil, width)
            local widest = 0
            for _, texture in ipairs(page.stage.testTextures) do
                if texture:IsShown() and texture:GetTexture() == ns.Texture("fire") then
                    widest = math.max(widest, texture:GetWidth())
                end
            end
            assert.equals(math.min(420, math.floor((width - 20) / 2)), widest)
        end
    end)
end)
