-- Lustre's core (Core/Plugin.lua): what it registers with DaylightUI, the shared fields the
-- other files use, and that it stays quiet without a DaylightUI it knows. DaylightUI is our own
-- small fake (tests/stubs/daylightui.lua), written from its public API.md.
local Daylight = dofile("tests/stubs/daylightui.lua")

-- The animations and the swatches have specs of their own.
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$" } }

local function boot(opts)
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    return session:load("Lustre"), dui, session
end

local function tocField(name)
    for line in io.lines("addons/Lustre/Lustre.toc") do
        local value = string.match(line, "^## " .. name .. ": (.*)$")
        if value then
            return value
        end
    end
end

describe("Lustre.toc", function()
    it("follows DaylightUI's rules for plugins", function()
        assert.equals("Lustre (DaylightUI Plugin)", tocField("Title"))
        assert.equals("DaylightUI", tocField("Dependencies"))
        assert.equals("DaylightUI Plugins", tocField("Category"))
        assert.equals("Lustre", tocField("Group"))
    end)
end)

describe("Core/Plugin.lua", function()
    it("registers one plugin and one module for API 1.32", function()
        local ns, dui = boot()
        assert.equals("0.0.0", ns.VERSION)
        assert.equals(1, #dui.fake.pluginOrder)
        local plugin = dui.fake.plugins.Lustre
        assert.equals(1, plugin.needs[1])
        assert.equals(32, plugin.needs[2])
        assert.equals(1, #dui.fake.moduleOrder)
        assert.equals("Lustre", dui.fake.modules.Lustre.plugin)
        assert.equals(dui, ns.DUI)
        assert.equals(dui.API, ns.API)
        assert.equals(dui.API.For("Lustre"), ns.me)
        assert.equals(0, #dui.fake.chat)
    end)

    it(
        "has an Overview and seventeen more pages; the second of those, Color: a toggle for a setting that exists, then labeled text rows",
        function()
            local _, dui = boot()
            local def = dui.fake.modules.Lustre
            assert.equals(18, #def.options.pages)
            assert.equals("overview", def.options.pages[1].id)
            assert.equals("presets", def.options.pages[2].id)
            assert.equals("Presets", def.options.pages[2].label)
            assert.equals("main", def.options.pages[3].id)
            assert.equals("Color", def.options.pages[3].label)
            assert.equals("textures", def.options.pages[4].id)
            assert.equals("Textures", def.options.pages[4].label)
            assert.equals("borders", def.options.pages[5].id)
            assert.equals("Borders", def.options.pages[5].label)
            assert.equals("shapes", def.options.pages[6].id)
            assert.equals("Shapes", def.options.pages[6].label)
            assert.equals("tooltips", def.options.pages[7].id)
            assert.equals("Tooltips", def.options.pages[7].label)
            assert.equals("portraits", def.options.pages[8].id)
            assert.equals("Portraits", def.options.pages[8].label)
            assert.equals("arrows", def.options.pages[9].id)
            assert.equals("Arrows", def.options.pages[9].label)
            assert.equals("infobar", def.options.pages[10].id)
            assert.equals("Info Bar", def.options.pages[10].label)
            assert.equals("daynight", def.options.pages[11].id)
            assert.equals("flights", def.options.pages[12].id)
            assert.equals("Flights", def.options.pages[12].label)
            assert.equals("cursor", def.options.pages[13].id)
            assert.equals("Day and Night", def.options.pages[11].label)
            assert.equals("banners", def.options.pages[14].id)
            assert.equals("Banners and Scenes", def.options.pages[14].label)
            assert.equals("weather", def.options.pages[15].id)
            assert.equals("Weather", def.options.pages[15].label)
            assert.equals("festive", def.options.pages[16].id)
            assert.equals("Festive", def.options.pages[16].label)
            assert.equals("castbar", def.options.pages[17].id)
            assert.equals("Cast Bar", def.options.pages[17].label)
            assert.equals("combattext", def.options.pages[18].id)
            assert.equals("Combat Text", def.options.pages[18].label)
            assert.equals("Color picker", def.options.pages[3].groups[1].label)
            local toggles, texts = 0, 0
            for _, group in ipairs(def.options.pages[3].groups) do
                for _, item in ipairs(group.items) do
                    assert.equals("string", type(item.label))
                    if item.type == "toggle" then
                        toggles = toggles + 1
                        assert.equals("swatches", item.key)
                        assert.equals("boolean", type(def.defaults[item.key]))
                    else
                        texts = texts + 1
                        assert.equals("text", item.type)
                    end
                end
            end
            assert.equals(1, toggles)
            assert.equals(3, texts)
        end
    )

    it("gives every page a card, without which DaylightUI refuses it, seen only when nothing works", function()
        local ns, dui = boot()
        for i = 4, 10 do
            local groups = dui.fake.modules.Lustre.options.pages[i].groups
            assert.equals(1, #groups)
            assert.equals(2, #groups[1].items) -- the second is for an error of ours
        end
        local pages = dui.fake.modules.Lustre.options.pages
        assert.equals(true, pages[4].groups[1].items[1].hidden())
        ns.Borders.ready = true
        assert.equals(true, pages[5].groups[1].items[1].hidden())
        ns.Borders.ready = false
        assert.equals(false, pages[5].groups[1].items[1].hidden())
        assert.equals(true, pages[5].groups[1].items[2].hidden())
        ns.bordersError = "x" -- our own error: DaylightUI's version is not to blame
        assert.equals(true, pages[5].groups[1].items[1].hidden())
        assert.equals(false, pages[5].groups[1].items[2].hidden())
        ns.bordersError = nil
        -- Which of the two lines shows: "1", "2" or "" (neither, so DaylightUI shows no card).
        local function line(i)
            local items, out = pages[i].groups[1].items, ""
            for n, item in ipairs(items) do
                out = out .. (item.hidden() and "" or n)
            end
            return out
        end
        ns.PortraitRings.ready, ns.Ornaments.ready, ns.Circles.ready = false, false, true
        ns.PortraitPop.ready = false
        assert.equals("", line(8))
        ns.Circles.ready = false
        assert.equals("1", line(8))
        ns.circlesError = "x"
        assert.equals("2", line(8))
        assert.equals("", line(9))
        ns.ResetArrows = nil -- as when an error stopped ArrowPage.lua while it loaded
        assert.equals("2", line(9))
        assert.equals("", line(4))
        ns.ResetTextures = nil
        assert.equals("2", line(4))
        assert.equals("", line(10))
        ns.infoBarError = "x"
        assert.equals("2", line(10))
        for i = 4, 10 do
            local ours = pages[i].groups[1].items[2].label
            assert.truthy(ours:find("error in Lustre", 1, true) and ours:find("/lbug", 1, true))
        end
    end)

    it("blames the missing list of textures, and nothing else, when DaylightUI has none", function()
        local _, dui = boot({ noMedia = true })
        local items = dui.fake.modules.Lustre.options.pages[4].groups[1].items
        assert.equals(false, items[1].hidden())
        assert.equals(true, items[2].hidden())
    end)

    it(
        "gives every page but the Overview a live example that DaylightUI keeps above it, or none when its file did not load",
        function()
            local ns, dui, session = boot()
            local pages = dui.fake.modules.Lustre.options.pages
            assert.equals(nil, pages[1].sample)
            for i = 2, #pages do
                local page = pages[i]
                if page.id == "infobar" and not ns.Samples.infobar then
                    break -- its page may come later than its bars
                end
                local sample = page.sample(session.env.UIParent)
                assert.equals("table", type(sample.frame))
                assert.truthy(type(sample.hint) == "string") -- DaylightUI's own hint speaks of parts to click
                ns.Samples[page.id] = nil
                assert.equals(nil, page.sample(session.env.UIParent))
            end
        end
    )

    -- Everything the game's error handler gets.
    local function catch(session)
        local seen = {}
        session.env.geterrorhandler = function()
            return function(message)
                seen[#seen + 1] = message
            end
        end
        return seen
    end

    it("refreshes an open page after an error, so that its line shows", function()
        local ns, dui, session = boot()
        catch(session)
        local before = dui.fake.refreshes
        ns.Guard("testError", function() end)(function()
            error("a broken border")
        end)()
        session:flush()
        assert.equals(before + 1, dui.fake.refreshes)
    end)

    it("keeps an error in one listener from the others, and reports it", function()
        local ns, dui, session = boot()
        dui.fake.login()
        local seen, heard = catch(session), 0
        ns.OnSetting("swatches", function()
            error("a broken listener")
        end)
        ns.OnSetting("swatches", function()
            heard = heard + 1
        end)
        dui.fake.playerSets("Lustre", "swatches", false)
        assert.equals(1, heard)
        assert.equals(1, #seen)
        assert.truthy(seen[1]:find("a broken listener", 1, true))
    end)

    it("reports what DaylightUI would name in chat alone: a bad row and a refused card", function()
        local ns, _, session = boot()
        local seen = catch(session)
        ns.CheckRows("Lustre.test", {
            { type = "text", label = "Fine" },
            { type = "slider", key = "x", label = "Size", min = 1, max = 2 },
            { type = "slider", key = "x", label = "Size", min = 1, max = 2, default = 3 },
            { type = "toggle", key = "y", label = "Switch" },
            { type = "custom", label = "Tiles" },
            { type = "text" },
        })
        assert.equals(5, #seen)
        assert.truthy(seen[1]:find("row 2 (Size) of Lustre.test has no default", 1, true))
        ns.me.AddOptionsGroup = function()
            return false
        end
        ns.PageKit.AddCard("Lustre.test", { label = "Refused", items = {} })
        assert.equals(6, #seen)
        assert.truthy(seen[6]:find("Refused", 1, true))
    end)

    it("hides a row whose hidden breaks, and reports it, so that the page still draws", function()
        local ns, _, session = boot()
        local seen = catch(session)
        local item = {
            type = "text",
            label = "Row",
            hidden = function()
                error("a broken row")
            end,
        }
        ns.PageKit.AddCard("Lustre.test", { label = "Card", items = { item } })
        assert.equals(true, item.hidden())
        assert.equals(1, #seen)
        assert.truthy(seen[1]:find("a broken row", 1, true))
    end)

    it("reports nothing about the rows it has", function()
        local session = Harness.new(CORE)
        Daylight.install(session)
        local seen = catch(session)
        session:load("Lustre")
        assert.equals("", table.concat(seen, "\n"))
    end)

    it("tells the game's error handler about an error of ours, once, and then falls back", function()
        local ns, _, session = boot()
        local seen, stopped = {}, 0
        session.env.geterrorhandler = function()
            return function(message)
                seen[#seen + 1] = message
            end
        end
        local call = ns.Guard("testError", function()
            stopped = stopped + 1
        end)(function()
            error("a broken border")
        end)
        call()
        call()
        assert.equals(1, #seen)
        assert.truthy(seen[1]:find("a broken border", 1, true))
        assert.equals(1, stopped)
    end)

    it("gives a default to every row that saves a setting: DaylightUI leaves out a row without one", function()
        local ns, dui = boot()
        local found = 0
        for _, entry in ipairs(dui.fake.groups) do
            for _, item in ipairs(entry.group.items) do
                if item.key and item.type ~= "custom" then
                    found = found + 1
                    local default = item.default
                    if type(default) == "function" then
                        default = default()
                    end
                    assert.equals(ns.Get(item.key), default)
                end
            end
        end
        -- Page by page. Rows of the kit have a key too, but only for the search. A page that is changed from rows of the
        -- kit to DaylightUI's raises its number here.
        local KINDS = #ns.FrameArt.KINDS
        assert.equals(
            (#ns.PresetRules.PARTS + 1) -- Presets: and whether our looks color health and power
                + 2 -- Textures: the strength, and 3D versions in the menus
                + (1 + #ns.BorderLooks.PLACES)
                + 3 -- Tooltips
                + 8 -- Portraits: six switches of the circles, their speed and brightness
                + 17 -- Shapes: a depth for each end of each place, and the mirror
                + 4 -- Cast Bar
                + (1 + #ns.Arrows.TARGETS)
                + 16 -- Day and Night
                + 12 -- Flights
                + 30 -- Cursor
                + (3 * #ns.Banners.PARTS + 3 + #ns.Scenes.EXTRAS)
                + (7 + KINDS) -- Weather
                + (5 + KINDS) -- Festive
                + 11, -- Combat Text
            found
        )
    end)

    it("opens that page for a link to the Gradients page of earlier versions, and only for that", function()
        local _, dui = boot()
        assert.equals(true, dui.API.OpenOptions("Lustre.gradients", "swatches"))
        assert.equals("Lustre.main", dui.fake.opened.page)
        assert.equals("swatches", dui.fake.opened.setting)
        assert.equals(true, dui.API.OpenOptions("Lustre.main"))
        assert.equals(false, dui.API.OpenOptions("Lustre.other"))
    end)

    it("opens Borders or Portraits for a link to the one page they were", function()
        local _, dui = boot()
        for setting, want in pairs({ borderColor = "borders", ring = "portraits", eliteArt = "portraits" }) do
            assert.equals(true, dui.API.OpenOptions("Lustre.looks", setting))
            assert.equals("Lustre." .. want, dui.fake.opened.page)
            assert.equals(setting, dui.fake.opened.setting)
        end
        assert.equals(true, dui.API.OpenOptions("Lustre.looks"))
        assert.equals("Lustre.borders", dui.fake.opened.page)
    end)

    it("reads defaults before login, and saves and announces a change after it", function()
        local ns, dui = boot()
        assert.equals(true, ns.Get("swatches"))
        assert.equals("azure", ns.Get("swatchFamily"))
        assert.equals(0, #ns.Get("recent"))
        assert.equals(false, ns.Set("swatches", false))

        dui.fake.login()
        local heard = {}
        ns.OnSetting("swatches", function(value)
            heard[#heard + 1] = value
        end)
        ns.OnSetting("swatches", function(value)
            heard[#heard + 1] = value
        end)
        ns.Set("swatchFamily", "teal")
        assert.equals(0, #heard)
        dui.fake.playerSets("Lustre", "swatches", false)
        assert.equals(2, #heard)
        assert.equals(false, heard[1])
        assert.equals(false, ns.Get("swatches"))
        ns.Set("swatches", true)
        assert.equals(4, #heard)
        assert.equals("teal", ns.Get("swatchFamily"))
    end)

    it("reads what the player saved", function()
        local ns = boot({ saved = { Lustre = { swatches = false } } })
        assert.equals(false, ns.Get("swatches"))
    end)

    it("has everything on the Textures, Borders and Portraits pages off by default", function()
        local ns = boot()
        assert.equals("none", ns.Get("finish"))
        assert.equals("none", ns.Get("ring"))
        for _, rank in ipairs({ "elite", "rare", "own" }) do
            assert.equals("dragon", ns.Get(rank .. "Art"))
            assert.equals("daylight", ns.Get(rank .. "Color"))
            assert.equals("drawn", ns.Get(rank .. "Look"))
        end
        for key, value in pairs(ns.Circles.DEFAULTS) do
            assert.equals(value, ns.Get("circles." .. key))
        end
        assert.equals("none", ns.Circles.Picked("MAGE"))
        assert.equals("off", ns.Get("borderGlow"))
        assert.equals(ns.Metal.DEFAULT, ns.Get("borderMetal"))
    end)

    it("names textures by their path, with the extension of the manifest", function()
        local ns = boot()
        assert.equals("Interface\\AddOns\\Lustre\\Textures\\gem.png", ns.Texture("gem"))
        assert.equals("Interface\\AddOns\\Lustre\\Textures\\halo.tga", ns.Texture("halo"))
        local inside = ns.Texture("metal/circular-brushed-brass")
        assert.equals("Interface\\AddOns\\Lustre\\Textures\\metal\\circular-brushed-brass.png", inside)
    end)

    it("sets nothing and raises nothing without a DaylightUI it knows", function()
        for _, opts in ipairs({ { noAPI = true }, { major = 2 }, { minor = 31 } }) do
            local ns, dui, session = boot(opts)
            assert.equals(nil, ns.me)
            assert.equals(nil, ns.DUI)
            assert.equals(nil, ns.API)
            assert.equals(0, #dui.fake.pluginOrder)
            assert.equals(0, #dui.fake.moduleOrder)
            assert.equals(0, #dui.fake.calls)
            assert.equals(0, #dui.fake.paletteOrder)
            local LSM = session.env.LibStub("LibSharedMedia-3.0")
            assert.equals(false, LSM:IsValid("statusbar", "Lustre Fire"))
        end
        -- No DaylightUI at all.
        local ns = Harness.new(CORE):load("Lustre")
        assert.equals(nil, ns.me)
    end)
end)
