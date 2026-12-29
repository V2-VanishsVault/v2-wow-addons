-- ArrowPage.lua: "Settings for", the switches, the look all arrows share and an arrow's own, the turning example,
-- Undo and Reset page.
local Daylight = dofile("tests/stubs/daylightui.lua")
local WorldMap = dofile("tests/stubs/worldmap.lua")
local Pages = dofile("tests/stubs/pages.lua")
local Nav = dofile("tests/stubs/navarrows.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "/GradientPage%.lua$" } }

local function boot(opts)
    opts = opts or {}
    opts.general = opts.general or { motion = true }
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    local map = WorldMap.install(session)
    if opts.nav then
        Nav[opts.nav](session, dui)
    end
    if opts.noMap then
        session.env.WorldMapFrame = nil
    end
    local ns = session:load("Lustre")
    dui.fake.login()
    local page = Pages.open(session, dui, "Lustre.arrows")
    function page.pick(id)
        session:script(page.row("Settings for").control, "OnClick")
        dui.fake.menu.pick(id)
        page.refresh()
    end
    return page, ns, dui, session, map
end

local function list(values)
    return table.concat(values, ", ")
end

-- Every frame under one that turns something, as the game would run it.
local function run(session, frame, elapsed)
    local ran = 0
    if frame:IsShown() then
        if frame:GetScript("OnUpdate") then
            session:script(frame, "OnUpdate", elapsed)
            ran = 1
        end
        for _, kid in ipairs(frame.testKids or {}) do
            ran = ran + run(session, kid, elapsed)
        end
    end
    return ran
end

local function rotation(frame)
    for _, texture in ipairs(frame.testTextures or {}) do
        if texture._rotation then
            return texture._rotation
        end
    end
    for _, kid in ipairs(frame.testKids or {}) do
        local found = rotation(kid)
        if found then
            return found
        end
    end
end

describe("the Arrows page", function()
    it("starts with all arrows: a switch for each, all off, and the look they share", function()
        local page, ns, dui = boot()
        assert.equals(
            "Settings for, Undo the last change, Minimap arrow, World map arrow, "
                .. "DaylightUI arrow, Polestar arrow, RestedXP arrow, Zygor arrow, Guidelime arrow, "
                .. "Azeroth Pilot arrow, Set, Shape, View, "
                .. "For the arrows that show the way. Your own arrow on the maps is always seen from above., "
                .. "Body color, V2 colors for the body, Inset color, V2 colors for the inset, Size",
            list(page.shown())
        )
        assert.equals("Now: Modern Round, Silver with Sapphire. Beside it: about as large as in game.", page.now())
        assert.truthy(page.why():find("No arrow is switched on", 1, true))
        assert.equals(false, ns.Get("arrows.minimap.on"))
        assert.equals(false, ns.Get("arrows.map.on"))
        page.pick("minimap")
        local names = {}
        for i, key in ipairs(dui.fake.menu.keys) do
            names[i] = dui.fake.menu.values[key]
        end
        assert.equals(
            "All arrows, Minimap arrow, World map arrow, DaylightUI arrow, Polestar arrow, RestedXP arrow, "
                .. "Zygor arrow, Guidelime arrow, Azeroth Pilot arrow",
            list(names)
        )
    end)

    it("switches an arrow on and off, and takes it back", function()
        local page, ns = boot()
        page.click("Minimap arrow")
        assert.equals(true, ns.Arrows.IsLive("minimap"))
        assert.equals(nil, page.why())
        assert.equals("On", page.row("Minimap arrow").texts[2]:GetText())
        page.click("Undo the last change")
        assert.equals(false, ns.Arrows.IsLive("minimap"))
        page.pick("map")
        page.fix() -- "Turn it on"
        assert.equals(true, ns.Get("arrows.map.on"))
    end)

    it("changes the look of all arrows with tiles, each showing what a click gives", function()
        local page, ns = boot()
        assert.equals("Modern, Gilded, Flat", list(page.tiles("Set")))
        assert.equals("Plain, Round, Teardrop, Diamond, Trillion, Star, Heart", list(page.tiles("Shape")))
        assert.equals("Modern", page.checked("Set"))
        page.click("Set", "Gilded")
        page.click("Shape", "Heart")
        page.click("Body color", "Gold")
        page.click("Inset color", "Ruby")
        assert.equals("Gold", page.checked("Body color"))
        assert.equals("Ruby", page.checked("Inset color"))
        assert.truthy(page.files(page.tile("Set", "Flat")):find("flat%-heart%-gem"))
        assert.truthy(page.files(page.tile("Shape", "Star")):find("gilded%-star%-metal"))
        assert.truthy(page.now():find("Gilded Heart, Gold with Ruby", 1, true))
        assert.equals("heart", ns.Arrows.Look("map").shape)
        page.click("V2 colors for the inset", "Azure")
        assert.equals("color:azure:50", ns.Get("arrows.all.gem"))
        assert.equals("metal:gold", ns.Get("arrows.all.metal"))
        page.click("Shade for the inset", "70")
        assert.equals("color:azure:70", ns.Get("arrows.all.gem"))
        assert.equals(nil, page.row("Shade for the body"))
        page.click("Undo the last change")
        assert.equals("color:azure:50", ns.Get("arrows.all.gem"))
    end)

    it("hides the gem's colors for the plain arrow", function()
        local page = boot()
        page.click("Shape", "Plain")
        assert.equals(nil, page.row("Inset color"))
        assert.equals(nil, page.row("V2 colors for the inset"))
        assert.truthy(page.row("Body color"))
        assert.truthy(page.now():find("Modern Plain, Silver.", 1, true))
    end)

    it("lets one arrow look its own way, starting from what it looks like now", function()
        local page, ns = boot()
        page.click("Shape", "Star")
        page.pick("minimap")
        assert.equals(nil, page.row("Shape"))
        assert.equals(nil, page.row("Size"))
        assert.equals(nil, page.row("World map arrow"))
        page.click("Its own look")
        assert.equals("Star", page.checked("Shape"))
        page.click("Shape", "Diamond")
        assert.equals("diamond", ns.Arrows.Look("minimap").shape)
        assert.equals("star", ns.Arrows.Look("map").shape)
        -- Off and on again keeps what was picked.
        page.click("Its own look")
        assert.equals("star", ns.Arrows.Look("minimap").shape)
        page.click("Its own look")
        assert.equals("diamond", ns.Arrows.Look("minimap").shape)
    end)

    it("keeps a picked look of its own, also one that equals the defaults", function()
        local page, ns = boot()
        page.click("Shape", "Heart")
        page.pick("minimap")
        page.click("Its own look")
        page.click("Shape", "Round")
        page.click("Its own look")
        assert.equals("heart", ns.Arrows.Look("minimap").shape)
        page.click("Its own look")
        assert.equals("round", ns.Arrows.Look("minimap").shape)
        -- Also when all arrows looked the same for a while.
        ns.Set("arrows.all.shape", "round")
        page.click("Its own look")
        ns.Set("arrows.all.shape", "star")
        page.click("Its own look")
        assert.equals("round", ns.Arrows.Look("minimap").shape)
    end)

    it("copies the look of all arrows anew when nothing was picked, and Undo forgets a pick", function()
        local page, ns = boot()
        page.click("Shape", "Star")
        page.pick("minimap")
        page.click("Its own look")
        page.click("Its own look")
        ns.Set("arrows.all.shape", "heart")
        page.click("Its own look")
        assert.equals("heart", ns.Arrows.Look("minimap").shape)
        ns.Set("arrows.minimap.size", 2) -- the slider saves by itself
        page.click("Its own look")
        assert.equals(true, ns.Get("arrows.minimap.kept"))
        page.click("Undo the last change")
        assert.equals(true, ns.Arrows.HasOwn("minimap"))
        assert.equals(false, ns.Get("arrows.minimap.kept"))
    end)

    it("shows the size in the small example alone, with room for the largest from the start", function()
        local page, ns = boot({ nav = "polestar" })
        page.pick("polestar")
        page.click("Its own look")
        local function arrows()
            page.refresh()
            local large, small = page.stage.testKids[1], page.stage.testKids[2]
            return large.testKids[1], small.testKids[1], small, page.tall
        end
        local large, small, spot, height = arrows()
        local wide, usual = large:GetHeight(), small:GetHeight()
        assert.truthy(math.abs(usual - 50 * 256 / 200) < 0.001)
        assert.equals(160, spot:GetHeight())
        ns.Set("arrows.polestar.size", 2.5)
        local taller
        large, small, spot, taller = arrows()
        assert.truthy(math.abs(large:GetHeight() - wide) < 0.001)
        assert.truthy(math.abs(small:GetHeight() - 2.5 * usual) < 0.001)
        assert.truthy(spot:GetHeight() >= small:GetHeight())
        assert.equals(height, taller) -- the slider below stays where it is while it is dragged
        local _, _, _, words = page.nowText:GetPoint(1)
        assert.truthy(words >= 84 + 12 + small:GetHeight())
        assert.truthy(page.now():find("as large as in game", 1, true))
        -- A window lower than DaylightUI allows today: smaller, and it says so.
        page.resize(800, 120)
        assert.equals(120, page.tall)
        assert.truthy(math.abs(select(2, arrows()):GetHeight() - 120) < 0.001)
        assert.truthy(page.now():find("smaller than in game", 1, true))
        -- The tiles stay as they are.
        assert.truthy(page.tile("Set", "Flat").testKids[1]:GetHeight() < 60)
    end)

    it("hides the gem while an arrow follows all arrows, and lets one that is gone be switched off", function()
        local page, ns = boot({ noMap = true })
        page.pick("map")
        assert.equals(nil, page.row("Body color"))
        assert.equals(nil, page.row("Inset color"))
        ns.Set("arrows.map.on", true)
        page.refresh()
        assert.equals(true, page.row("World map arrow").control:IsEnabled())
        page.click("World map arrow")
        assert.equals(false, ns.Get("arrows.map.on"))
    end)

    it("says nothing about the threat warning, which no arrow is near", function()
        local page, ns = boot()
        ns.Set("arrows.all.metal", "accent") -- orange
        ns.Set("arrows.all.gem", "accent")
        assert.equals(nil, list(page.shown()):find("threat", 1, true))
    end)

    it("names a look it does not know by the one it draws", function()
        local page, ns = boot()
        ns.Set("arrows.all.set", "gone")
        ns.Set("arrows.all.shape", "gone")
        assert.truthy(page.now():find("Modern Round", 1, true))
    end)

    it("says why an arrow cannot be changed, and does not offer its switch", function()
        local page = boot({ noMap = true })
        page.pick("map")
        assert.truthy(page.why():find("world map", 1, true))
        assert.equals(false, page.row("World map arrow").control:IsEnabled())
    end)

    it("gives a short reason for the arrow of an AddOn that is not there", function()
        local page = boot()
        for id, case in pairs({
            quest = { "DaylightUI arrow", "DaylightUI's quest tracker is off." },
            polestar = { "Polestar arrow", "Polestar is not loaded." },
            restedxp = { "RestedXP arrow", "RestedXP is not loaded." },
        }) do
            page.pick(id)
            assert.equals(case[2], page.why())
            assert.equals(false, page.row(case[1]).control:IsEnabled())
        end
    end)

    it("offers the view from the side for the arrows that show the way alone", function()
        local page, ns = boot()
        page.click("View", "From above")
        assert.equals("above", ns.Get("arrows.all.view"))
        page.click("Undo the last change")
        assert.equals("tilted", ns.Get("arrows.all.view"))
        page.pick("minimap")
        page.click("Its own look")
        assert.truthy(page.row("Shape"))
        assert.falsy(page.row("View"))
        page.pick("polestar")
        page.click("Its own look")
        assert.truthy(page.row("View"))
    end)

    it("does not count a view against an arrow on a map, which has none", function()
        local page, ns = boot()
        page.pick("minimap")
        page.click("Its own look")
        ns.Set("arrows.all.view", "above")
        page.refresh()
        page.click("Its own look")
        assert.equals(false, ns.Get("arrows.minimap.kept"))
        ns.Set("arrows.all.shape", "heart")
        page.refresh()
        page.click("Its own look")
        assert.equals("heart", ns.Arrows.Look("minimap").shape)
    end)

    it("says which arrow is not tested, and what is missing to see one", function()
        local page = boot({ nav = "restedxp" })
        page.pick("restedxp")
        assert.truthy(page.row("RestedXP arrow").texts[2]:GetText():find("Not tested in the game yet", 1, true))
        page = boot({ nav = "quest" })
        page.pick("quest")
        page.click("DaylightUI arrow")
        assert.truthy(page.why():find("Turn it on in DaylightUI", 1, true))
        assert.equals("On", page.row("DaylightUI arrow").texts[2]:GetText())
    end)

    it("says what to do when the world map does not get its arrow back", function()
        local page = boot()
        page.pick("map")
        page.click("World map arrow")
        page.click("World map arrow")
        assert.truthy(page.why():find("/reload", 1, true))
    end)

    it("turns the example while it can be seen, and lets it stand while motion is off", function()
        local page, ns, _, session = boot()
        ns.Set("arrows.all.view", "above") -- there a texture itself tells how far it is turned
        page.refresh()
        local host = page.strip
        assert.equals(1, run(session, host, 1))
        local first = rotation(host)
        run(session, host, 1)
        assert.truthy(rotation(host) ~= first)
        host:Hide()
        assert.equals(0, run(session, host, 1))

        local still, stillNs, dui, other = boot()
        stillNs.Set("arrows.all.view", "above")
        dui.fake.motion = false
        still.refresh()
        assert.equals(0, run(other, still.strip, 1))
        assert.truthy(rotation(still.strip))
    end)

    it("names an error of ours for the arrow it stopped, and for no other", function()
        local page, ns = boot()
        ns.arrowMapError = "x"
        page.pick("map")
        assert.truthy(page.why():find("error in Lustre", 1, true))
        assert.truthy(page.row("World map arrow").texts[2]:GetText():find("error in Lustre", 1, true))
        page.pick("minimap")
        assert.falsy((page.why() or ""):find("error in Lustre", 1, true))
    end)

    it("stops turning when its page is left, and turns again when it is back", function()
        local page, _, _, session = boot()
        page.close()
        assert.equals(0, run(session, page.strip, 1))
        page.reopen()
        assert.equals(1, run(session, page.strip, 1))
    end)

    -- While a slider is dragged DaylightUI writes without a word and redraws the example alone.
    it("follows a slider while it is dragged, at the same height", function()
        local page, ns, dui = boot()
        local function small()
            return page.stage.testKids[2].testKids[1]:GetHeight()
        end
        local before, tall = small(), page.tall
        dui.fake.modules.Lustre.db.arrows.all.size = 2
        assert.equals(2, ns.Get("arrows.all.size"))
        assert.equals(tall, page.sample.Refresh(780, 204))
        assert.truthy(math.abs(small() - before * 2) < 0.001)
    end)

    it("says that the example stopped after an error in it, keeps the words, and works again", function()
        local page, ns, _, session = boot()
        local seen = {}
        session.env.geterrorhandler = function()
            return function(message)
                seen[#seen + 1] = message
            end
        end
        local label = ns.ArrowArt.Label
        ns.ArrowArt.Label = function()
            error("a broken example")
        end
        page.sample.Refresh(780, 204)
        assert.equals(false, page.stage:IsShown())
        assert.truthy(page.nowText:GetText():find("error in Lustre", 1, true))
        assert.truthy(page.whyText:IsShown()) -- the line about the switches
        assert.equals(1, #seen)
        ns.ArrowArt.Label = label
        page.refresh()
        assert.equals(true, page.stage:IsShown())
        assert.truthy(page.now():find("Now:", 1, true))
    end)

    it("puts the words below the picture when there is no room beside it", function()
        local page = boot()
        page.resize(300, 204)
        local _, _, _, left, top = page.titleText:GetPoint(1)
        assert.equals(0, left)
        assert.truthy(-top >= page.stage:GetHeight())
    end)

    it("makes nothing new on a refresh or a change", function()
        local page = boot()
        page.tiles("Set")
        local made = page.made
        page.click("Set", "Flat")
        page.click("Shape", "Star")
        page.refresh()
        assert.equals(made, page.made)
    end)

    it("puts everything back with Reset page, but for what the page is about", function()
        local page, ns, dui = boot()
        page.click("Minimap arrow")
        page.click("Shape", "Star")
        page.pick("map")
        page.click("Its own look")
        page.click("Body color", "Gold")
        page.click("Its own look")
        assert.equals(true, ns.Get("arrows.map.kept"))
        local ours = dui.fake.modules.Lustre.options.pages[6]
        assert.equals("arrows", ours.id)
        ours.resetAll()
        page.refresh()
        assert.equals(true, page.row("Undo the last change").item.disabled())
        for _, id in ipairs({ "all", "minimap", "map", "quest", "polestar", "restedxp" }) do
            for _, part in ipairs({ "set", "shape", "metal", "gem", "size", "on", "own", "kept" }) do
                local key = ns.Arrows.Key(id, part)
                assert.equals(ns.Default(key), ns.Get(key), key)
            end
        end
        assert.equals("map", ns.Get("arrowPlace"))
        assert.equals(false, ns.Arrows.IsLive("minimap"))
    end)
end)
