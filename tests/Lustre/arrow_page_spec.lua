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
    for _, name in ipairs(type(opts.nav) == "table" and opts.nav or { opts.nav }) do
        Nav[name](session, dui)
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
    local words = {}
    for i, value in ipairs(values) do
        words[i] = type(value) == "function" and value() or value
    end
    return table.concat(words, ", ")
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

local GUIDES = { "polestar", "restedxp", "zygor", "guidelime", "apr" }

-- The names in the menu of "Settings for".
local function offered(page, dui)
    page.pick("all")
    local names = {}
    for i, key in ipairs(dui.fake.menu.keys) do
        names[i] = dui.fake.menu.values[key]
    end
    return list(names)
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
    it("offers the layouts, shows the picked one in its example, and no View for the Pill", function()
        local page, ns, _, session = boot({ nav = GUIDES })
        for _, name in ipairs({ "Ring", "Pill", "Arrow" }) do
            page.click("Layout", name)
            assert.equals(string.lower(name), ns.Get("arrows.all.layout"))
            page.refresh()
            assert.equals(name ~= "Pill", page.row("View") ~= nil)
            assert.truthy(page.now():find("Beside it: ", 1, true))
        end
        page.pick("minimap")
        page.click("Its own look")
        assert.equals(nil, page.row("Layout"))
        page.pick("polestar")
        page.click("Its own look")
        assert.truthy(page.row("Layout"))
        -- Its words are not as we know them: no Pill.
        session.env.Polestar.Nav.arrow.labelText = nil
        ns.Set("arrows.polestar.layout", "pill")
        page.refresh()
        assert.equals("ring", ns.Arrows.Look("polestar").layout)
        -- The page says why, also while this arrow follows a Pill of all arrows.
        local NONE = "There is no Pill for this arrow now"
        assert.equals("Arrow, Ring", list(page.tiles("Layout")))
        assert.truthy(list(page.shown()):find(NONE, 1, true))
        page.click("Its own look")
        assert.falsy(list(page.shown()):find(NONE, 1, true))
        ns.Set("arrows.all.layout", "pill")
        page.refresh()
        assert.truthy(list(page.shown()):find(NONE, 1, true))
        page.pick("zygor")
        assert.falsy(list(page.shown()):find(NONE, 1, true))
    end)

    it("has a reset arrow for the layout, and counts it as changed", function()
        local page, ns, dui, session = boot({ nav = GUIDES })
        assert.equals(nil, arrow(page, dui, "Layout"))
        page.click("Layout", "Ring")
        assert.truthy(list(page.shown()):find("1 setting on this page is changed", 1, true))
        session:script(arrow(page, dui, "Layout"), "OnClick")
        assert.equals("arrow", ns.Get("arrows.all.layout"))
    end)

    it("starts with all arrows: a switch for each, all off, and the look they share", function()
        local page, ns, dui = boot({ nav = GUIDES })
        assert.equals(
            "Settings for, Undo the last change, Minimap arrow, World map arrow, "
                .. "DaylightUI arrow, Polestar arrow, RestedXP arrow, Zygor arrow, Guidelime arrow, "
                .. "Azeroth Pilot arrow, Set, Shape, Layout, View, "
                .. "Layout and View are for the arrows that show the way. Your own arrow on the maps is always seen "
                .. "from above, and so is the small one in the Pill., "
                .. "Body color, V2 colors for the body, Inset color, V2 colors for the inset, Size",
            list(page.shown())
        )
        assert.equals("Now: Modern Round, Silver with Sapphire. Beside it: about as large as in game.", page.now())
        assert.truthy(page.why():find("No arrow is switched on", 1, true))
        assert.equals(false, ns.Get("arrows.minimap.on"))
        assert.equals(false, ns.Get("arrows.map.on"))
        assert.equals(
            "All arrows, Minimap arrow, World map arrow, DaylightUI arrow, Polestar arrow, RestedXP arrow, "
                .. "Zygor arrow, Guidelime arrow, Azeroth Pilot arrow",
            offered(page, dui)
        )
    end)

    it("switches an arrow on and off, and takes it back", function()
        local page, ns = boot()
        page.click("Minimap arrow")
        assert.equals(true, ns.Arrows.IsLive("minimap"))
        assert.equals(nil, page.why())
        assert.equals(nil, page.row("Minimap arrow").texts[2]:GetText()) -- the switch says it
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

    it("has one arrow for a color, over its first tiles, in whatever row it was picked", function()
        local page, _, dui, session = boot()
        local first = page.checked("Body color")
        assert.equals(nil, arrow(page, dui, "Body color"))
        page.click("V2 colors for the body", page.tiles("V2 colors for the body")[2])
        assert.are_not.equal(first, page.checked("Body color"))
        assert.equals(nil, arrow(page, dui, "V2 colors for the body"))
        session:script(arrow(page, dui, "Body color"), "OnClick")
        assert.equals(first, page.checked("Body color"))
        assert.equals(nil, arrow(page, dui, "Body color"))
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

    it("keeps DaylightUI's own arrow there without its quest tracker, with the reason", function()
        local page = boot()
        page.pick("quest")
        assert.equals("DaylightUI's quest tracker is off.", page.why())
        assert.equals(false, page.row("DaylightUI arrow").control:IsEnabled())
    end)

    describe("with guide AddOns", function()
        local LINE = "Lustre can also restyle the arrow of a guide AddOn once it is loaded: Polestar, RestedXP, "
            .. "Zygor Guides, Guidelime and Azeroth Pilot Reloaded."

        -- What DaylightUI's "Reset page" does: the page's own part first, then every row that saves, hidden or not.
        local function resetPage(page, ns, dui)
            dui.fake.modules.Lustre.options.pages[2].resetAll()
            for _, row in ipairs(page.rows) do
                local item = row.item
                if item.key then
                    local default = item.default
                    if type(default) == "function" then
                        default = default()
                    end
                    ns.Set(item.key, default)
                end
            end
            page.refresh()
        end

        it("shows none that is not loaded, and one line that names them all", function()
            local page, _, dui = boot()
            assert.truthy(
                list(page.shown()):find("DaylightUI arrow, " .. LINE .. ", Set, Shape, Layout, View", 1, true),
                list(page.shown())
            )
            assert.equals("All arrows, Minimap arrow, World map arrow, DaylightUI arrow", offered(page, dui))
            page.pick("minimap")
            assert.equals(nil, page.row(LINE))
        end)

        it("shows the loaded ones alone, without the line", function()
            local page, _, dui = boot({ nav = { "zygor", "apr" } })
            assert.equals(
                "All arrows, Minimap arrow, World map arrow, DaylightUI arrow, Zygor arrow, Azeroth Pilot arrow",
                offered(page, dui)
            )
            assert.truthy(list(page.shown()):find("DaylightUI arrow, Zygor arrow, Azeroth Pilot arrow, Set", 1, true))
        end)

        it("is found by a guide AddOn's name only on that one's own rows, which hide with it", function()
            local page = boot()
            for _, row in ipairs(page.rows) do
                local words = string.lower((row.item.search or "") .. " " .. tostring(row.label))
                for _, name in ipairs({ "polestar", "restedxp", "zygor", "guidelime", "azeroth pilot" }) do
                    if row.item.type ~= "text" and words:find(name, 1, true) then
                        assert.equals(true, row.item.hidden(), row.label)
                    end
                end
            end
            page = boot({ nav = "zygor" })
            assert.truthy(page.row("Zygor arrow").item.search:find("Zygor", 1, true))
        end)

        it("still shows a loaded one that something else keeps us from", function()
            local page, _, _, session = boot({ nav = "restedxp" })
            session.world.loaded["EUI-RestedXP"] = true
            page.pick("restedxp")
            assert.equals("EUI-RestedXP changes this arrow already.", page.why())
            assert.equals(false, page.row("RestedXP arrow").control:IsEnabled())
        end)

        it("never calls a loaded one not loaded, also when its arrow is missing", function()
            local page, _, _, session = boot()
            for id, addon in pairs({
                polestar = "Polestar",
                restedxp = "RXPGuides",
                zygor = "ZygorGuidesViewerForever",
            }) do
                session.world.loaded[addon] = true
                page.refresh()
                page.pick(id)
                assert.truthy(page.why():find("draws its arrow another way now", 1, true), page.why())
            end
        end)

        it("keeps what was picked for one that is away, through Reset page too", function()
            local page, ns, dui, session = boot()
            local kept = { on = true, own = true, kept = true, shape = "heart", size = 2 }
            for name, value in pairs(kept) do
                ns.Set("arrows.polestar." .. name, value)
            end
            ns.Set("arrowPlace", "polestar")
            ns.Set("arrows.all.size", 2)
            assert.equals("All arrows", page.title())
            assert.truthy(page.why():find("No arrow is switched on", 1, true)) -- none that is here
            resetPage(page, ns, dui)
            assert.equals(1, ns.Get("arrows.all.size"))
            for name, value in pairs(kept) do
                assert.equals(value, ns.Get("arrows.polestar." .. name), name)
            end
            assert.equals("polestar", ns.Get("arrowPlace"))

            Nav.polestar(session)
            session:fire("ADDON_LOADED", "Polestar")
            session:flush()
            page.refresh()
            assert.equals("Polestar arrow", page.title())
            assert.equals("Heart", page.checked("Shape"))
            assert.equals(true, ns.Arrows.IsLive("polestar"))
            resetPage(page, ns, dui)
            assert.equals(1, ns.Get("arrows.polestar.size"))
            assert.equals(false, ns.Get("arrows.polestar.on"))
        end)

        it("shows one that loads while the page is open, and listens only for that long", function()
            local page, _, dui, session = boot()
            local function hears()
                return next(session.world.events.ADDON_LOADED or {}) ~= nil
            end
            assert.equals(true, hears())
            session:fire("ADDON_LOADED", "Another")
            assert.equals(0, #session.world.timers)
            Nav.zygor(session)
            local refreshes = dui.fake.refreshes
            session:fire("ADDON_LOADED", "ZygorGuidesViewerForever")
            session:flush()
            assert.truthy(dui.fake.refreshes > refreshes)
            page.refresh()
            assert.truthy(page.row("Zygor arrow"))
            assert.equals(nil, page.row(LINE))
            page.close()
            assert.equals(false, hears())
            page.reopen()
            assert.equals(true, hears())
        end)

        it("listens to nothing when all of them are there", function()
            local _, _, _, session = boot({ nav = GUIDES })
            assert.equals(nil, next(session.world.events.ADDON_LOADED or {}))
        end)
    end)

    it("offers the view from the side for the arrows that show the way alone", function()
        local page, ns = boot({ nav = "polestar" })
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
        assert.equals(nil, page.row("DaylightUI arrow").texts[2]:GetText())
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

    it("puts one row back with its arrow, and counts what is changed", function()
        local page, ns, dui, session = boot()
        assert.equals(nil, arrow(page, dui, "Shape"))
        page.click("Minimap arrow")
        page.click("Shape", "Star")
        assert.equals("2 settings on this page are changed", page.shown()[1]())
        session:script(arrow(page, dui, "Shape"), "OnClick")
        assert.equals("round", ns.Get("arrows.all.shape"))
        session:script(arrow(page, dui, "Minimap arrow"), "OnClick")
        assert.equals(false, ns.Arrows.IsLive("minimap"))
        assert.equals("Settings for", page.shown()[1])
        page.pick("map")
        page.click("Its own look")
        page.click("Shape", "Star")
        session:script(arrow(page, dui, "Its own look"), "OnClick") -- as a click: what was picked is kept
        assert.same({ false, true, "star" }, {
            ns.Get("arrows.map.own"),
            ns.Get("arrows.map.kept"),
            ns.Get("arrows.map.shape"),
        })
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
        local ours = dui.fake.modules.Lustre.options.pages[2]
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
