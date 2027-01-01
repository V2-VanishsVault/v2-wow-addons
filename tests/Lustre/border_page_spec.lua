-- BorderPage.lua: what stands on the Borders page, picking, the line with its fixes, Undo and the pictures.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "/GradientPage%.lua$" } }
local ALL = "Windows, frames and nameplates follow this, unless they have a border of their own."
local STYLES = { "Daylight Default", "Bezel", "Neon tube", "Double line", "Jeweled", "Glass", "Brushed metal" }

local function boot(opts)
    opts = opts or {}
    opts.general = opts.general or {}
    local general = opts.general
    general.shellStyle = general.shellStyle or "daylight"
    general.borderPx = general.borderPx or 8
    general.borderColor = general.borderColor or "shell"
    if general.heavyBorder == nil then
        general.heavyBorder = true
    end
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    local keys = { "daylight", "Other:x" }
    for _, id in ipairs({ "bezel", "neon", "double", "jewel", "glass", "metal" }) do
        keys[#keys + 1] = "Lustre:" .. id
    end
    dui.fake.addRow("general", { path = "shellStyle", type = "dropdown", choices = keys })
    dui.fake.addRow("general", { path = "heavyBorder", type = "toggle" })
    dui.fake.addRow("general", { path = "gradientBorder", type = "toggle" })
    dui.fake.addRow("general", { path = "borderPx", type = "slider", min = 1, max = 16 })
    dui.fake.addRow("general", { path = "borderColor", type = "dropdown", choices = { "shell", "accent" } })
    if opts.before then
        opts.before(dui)
    end
    local ns = session:load("Lustre")
    dui.fake.login()
    return Pages.open(session, dui, "Lustre.borders"), ns, dui, session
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

describe("the Borders page", function()
    it("starts with the dropdown, Undo and the styles, Daylight Default in use, and no colors", function()
        local page = boot()
        assert.equals("Settings for, Undo the last change, " .. ALL .. ", Style", list(page.shown()))
        assert.equals("Daylight Default", page.checked("Style"))
        assert.equals("Now: Daylight Default", page.now())
        assert.equals(nil, page.why())
        local glass = page.tile("Style", "Glass") ~= nil
        local want = {}
        for _, name in ipairs(STYLES) do
            if name ~= "Glass" or glass then
                want[#want + 1] = name
            end
        end
        assert.equals(list(want), list(page.tiles("Style")))
    end)

    it("saves a click on a tile, shows its colors, and takes the click back", function()
        local page, ns, dui = boot()
        page.click("Style", "Bezel")
        assert.equals("Lustre:bezel", dui.fake.general.shellStyle)
        assert.equals("Bezel", page.checked("Style"))
        assert.equals("Accent color", page.checked("Color"))
        assert.equals(
            "1 setting on this page is changed, Settings for, Undo the last change, "
                .. ALL
                .. ", Style, Finish, Shine, Border width, Color, V2 colors, Invert gradient, "
                .. "V2 Synthwave, V2 Cyberpunk, V2 Pop, V2 Rare Earth, "
                .. "Red, orange and pink are easy to confuse with the threat warning.", -- the accent is orange
            list(page.shown())
        )
        page.click("V2 colors", "Azure")
        assert.equals("color:azure:50", ns.Get("borderColor"))
        assert.equals("Now: Bezel, Azure 50", page.now())
        assert.equals("30, 40, 50, 60, 70", list(page.tiles("Shade")))
        page.click("Shade", "70")
        page.click("V2 colors", "Teal")
        assert.equals("color:teal:70", ns.Get("borderColor")) -- the shade stays
        page.click("Undo the last change")
        assert.equals("color:azure:70", ns.Get("borderColor"))
        assert.equals(true, page.row("Undo the last change").item.disabled())
        page.click("Style", "Daylight Default")
        assert.equals("daylight", dui.fake.general.shellStyle)
        assert.equals(nil, page.row("Color"))
    end)

    it("inverts a gradient, keeps the direction for the next one, and has none for one color", function()
        local page, ns = boot({ general = { shellStyle = "Lustre:bezel" } })
        local first, second = ns.GradientData.gradients[1], ns.GradientData.gradients[2]
        page.click(first.pack, first.name)
        page.click("Invert gradient")
        assert.equals("gradient:" .. first.key .. ":invert", ns.Get("borderColor"))
        assert.equals(first.name, page.checked(first.pack))
        assert.equals("Now: Bezel, " .. first.name .. ", inverted", page.now())
        page.click(second.pack, second.name)
        assert.equals("gradient:" .. second.key .. ":invert", ns.Get("borderColor"))
        page.click("V2 colors", "Azure")
        assert.equals("color:azure:50", ns.Get("borderColor"))
        assert.equals(false, page.row("Invert gradient").control:IsEnabled())
    end)

    it("shows only the picked style's own options, and no color for metal", function()
        local page, ns = boot()
        assert.equals(nil, page.row("Metal"))
        page.click("Style", "Brushed metal")
        assert.equals(nil, page.row("Color"))
        assert.equals(nil, page.row("Glow"))
        assert.equals(#ns.Metal.Metals(), #page.tiles("Metal") + #page.tiles("Gemstone"))
        local was, last = ns.Get("borderMetal"), page.tiles("Metal")
        page.click("Metal", last[#last])
        assert.equals(last[#last], page.checked("Metal"))
        assert.truthy(ns.Get("borderMetal") ~= was)
        page.click("Undo the last change")
        assert.equals(was, ns.Get("borderMetal"))
        page.click("Finish", page.tiles("Finish")[1])
        assert.equals(page.tiles("Finish")[1], page.checked("Finish"))
    end)

    it("has the shine for every style of ours, but not for nameplates and small icons", function()
        local page, ns = boot()
        assert.equals(nil, page.row("Shine"))
        for _, style in ipairs(page.tiles("Style")) do
            page.click("Style", style)
            assert.equals(style ~= "Daylight Default", page.row("Shine") ~= nil)
        end
        page.click("Style", "Bezel")
        assert.equals("Off, When it opens, Every 20 seconds, Every 8 seconds", list(page.tiles("Shine")))
        assert.equals("Off", page.checked("Shine"))
        page.click("Shine", "Every 8 seconds")
        assert.equals("often", ns.Get("borderShine"))
        assert.equals("Now: Bezel, Accent color, shine: Every 8 seconds", page.now())
        page.click("Undo the last change")
        assert.equals("off", ns.Get("borderShine"))
        for _, place in ipairs({ "plate", "small" }) do
            ns.Set("borderPlace", place)
            ns.Set("borderFor." .. place .. ".style", "bezel")
            assert.equals(nil, page.row("Shine"))
        end
    end)

    it("says why a border does not show, and the button fixes it, with Undo", function()
        local page, _, dui = boot({ general = { heavyBorder = false, borderPx = 2 } })
        assert.equals(nil, page.why()) -- nothing is picked
        page.click("Style", "Double line")
        assert.truthy(page.why():find("Heavy border is off", 1, true))
        page.fix()
        assert.equals(true, dui.fake.general.heavyBorder)
        assert.equals(8, dui.fake.general.borderPx)
        assert.equals(nil, page.why())
        page.click("Undo the last change")
        assert.equals(false, dui.fake.general.heavyBorder)
        assert.equals(2, dui.fake.general.borderPx)
        dui.fake.playerSets("general", "heavyBorder", true)
        assert.truthy(page.why():find("too thin", 1, true))
        page.fix()
        dui.fake.playerSets("general", "borderColor", "accent")
        assert.truthy(page.why():find("Border color is set", 1, true))
        page.fix()
        assert.equals("shell", dui.fake.general.borderColor)
        assert.equals(nil, page.why())
    end)

    it("says that Gradient window borders covers it, only while the accent is a gradient", function()
        local page, _, dui = boot({ general = { shellStyle = "Lustre:bezel", gradientBorder = true } })
        assert.equals(nil, page.why())
        dui.fake.general.accentStops = { { 0, 0, 1 }, { 0, 1, 0 } }
        assert.truthy(page.why():find("Gradient window borders is on", 1, true))
        page.fix()
        assert.equals(false, dui.fake.general.gradientBorder)
    end)

    it("names on the first tile whom a place follows", function()
        local page, ns = boot()
        ns.Set("borderPlace", "small")
        page.refresh()
        assert.equals("Same as all borders", page.checked("Style"))
        ns.Set("borderFor.frame.style", "double")
        page.refresh()
        assert.equals("Same as frames", page.checked("Style"))
        ns.Set("borderFor.window.style", "bezel")
        ns.Set("borderPlace", "addon")
        page.refresh()
        assert.equals("Same as windows", page.checked("Style"))
        ns.Set("borderPlace", "plate")
        page.refresh()
        assert.equals("Same as all borders", page.checked("Style"))
    end)

    it("offers a better thickness for a thin border", function()
        local page, _, dui = boot({ general = { shellStyle = "Lustre:bezel", borderPx = 4 } })
        page.click("Border thickness")
        assert.equals(8, dui.fake.general.borderPx)
        assert.equals(nil, page.row("Border thickness"))
    end)

    it("changes nothing when DaylightUI refuses, says so once, and leaves Undo for the click before", function()
        local page, ns, dui = boot({ general = { heavyBorder = false, borderPx = 2 } })
        page.click("Style", "Bezel")
        local said = {}
        ns.Say = function(text)
            said[#said + 1] = text
        end
        dui.fake.refuse["general.borderPx"] = "locked"
        page.fix()
        assert.equals(false, dui.fake.general.heavyBorder) -- written, then put back
        assert.equals(1, #said)
        page.click("Undo the last change")
        assert.equals("daylight", dui.fake.general.shellStyle)
    end)

    it("gives Undo back another addon's border, and grays Undo out once the setting was changed elsewhere", function()
        local page, _, dui = boot({ general = { shellStyle = "Other:x" } })
        assert.equals(nil, page.checked("Style"))
        assert.equals("Now: a border from another addon", page.now())
        page.click("Style", "Bezel")
        page.click("Undo the last change")
        assert.equals("Other:x", dui.fake.general.shellStyle)
        page.click("Style", "Bezel")
        dui.fake.playerSets("general", "shellStyle", "daylight")
        assert.equals(true, page.row("Undo the last change").item.disabled())
    end)

    it("says that a change waits for the end of a fight", function()
        local page, _, _, session = boot()
        session.env.InCombatLockdown = function()
            return true
        end
        page.click("Style", "Bezel")
        assert.truthy(page.why():find("when the fight ends", 1, true))
        session:fire("PLAYER_REGEN_ENABLED")
        assert.equals(nil, page.why())
    end)

    it("draws every style with its own art, and nothing for rows that are not shown", function()
        local page, ns = boot()
        local before = page.made
        page.refresh()
        assert.equals(before, page.made) -- made once
        assert.truthy(page.files(page.tile("Style", "Neon tube")):find("neon", 1, true))
        assert.truthy(page.files(page.tile("Style", "Double line")):find("double", 1, true))
        assert.truthy(page.files(page.tile("Style", "Jeweled")):find("gem", 1, true))
        assert.truthy(page.files(page.tile("Style", "Brushed metal")):find("metal", 1, true))
        for _, row in ipairs(page.rows) do
            if row.label == "Metal" then
                assert.equals(0, #row.host.testKids)
            end
        end
        assert.equals(nil, ns.bordersError)
    end)

    it("warns about colors that look like the threat warning", function()
        local page = boot({ general = { shellStyle = "Lustre:bezel" } })
        local words = "Red, orange and pink are easy to confuse with the threat warning."
        page.click("V2 colors", "Azure")
        assert.equals(nil, page.row(words))
        page.click("V2 colors", "Crimson")
        assert.truthy(page.row(words))
        page.click("Style", "Daylight Default")
        assert.equals(nil, page.row(words))
    end)

    it("shows nothing of its own when the borders do not work", function()
        local page, ns = boot()
        ns.Borders.ready = false
        assert.equals("", list(page.shown())) -- so DaylightUI shows no card
        page.refresh()
        assert.equals(0, page.tall) -- and no example
    end)

    -- What the example shows: the band's colors, bottom to top or left to right, and the art.
    local function example(page)
        page.refresh()
        return page.stage
    end
    local function has(page, host, file, first, last)
        local found = page.colors(host, file)
        assert.truthy(found:find(page.key(first, last), 1, true), page.key(first, last) .. " is not in:\n" .. found)
    end
    local BAND = { 0.3, 0.2, 0.1 } -- the stub's

    it("draws the picked style in the picked colors in the example, and the old ones after Undo", function()
        local page, ns = boot()
        assert.equals(nil, page.files(example(page)):find("Lustre", 1, true))
        page.click("Style", "Bezel")
        page.click("V2 colors", "Azure")
        local azure = ns.Tints.Stops("color:azure:50")[1]
        assert.truthy(page.files(example(page)):find("bezel-strip", 1, true))
        has(page, example(page), "WHITE8X8", azure)
        local gradient = ns.GradientData.gradients[1]
        page.click(gradient.pack, gradient.name)
        for i = 1, #gradient.stops - 1 do
            has(page, example(page), "WHITE8X8", gradient.stops[i], gradient.stops[i + 1])
        end
        page.click("Undo the last change")
        has(page, example(page), "WHITE8X8", azure)
        page.click("Style", "Double line")
        assert.truthy(page.files(example(page)):find("double", 1, true))
        page.click("Undo the last change")
        assert.equals(nil, page.files(example(page)):find("double", 1, true))
        page.click("Style", "Brushed metal")
        assert.truthy(page.files(example(page)):find("metal\\" .. ns.Get("borderMetal"), 1, true))
    end)

    it("shows ground and sky behind Glass, in the example and on its tile, and behind nothing else", function()
        local page = boot()
        local grass, sky = { 0.3, 0.44, 0.28 }, { 0.42, 0.55, 0.72 }
        page.click("Style", "Glass")
        has(page, example(page), "WHITE8X8", grass, sky)
        has(page, page.tile("Style", "Glass"), "WHITE8X8", grass, sky)
        assert.equals(nil, page.colors(page.tile("Style", "Bezel"), "WHITE8X8"):find(page.key(grass, sky), 1, true))
        page.click("Style", "Bezel")
        assert.equals(nil, page.colors(example(page), "WHITE8X8"):find(page.key(grass, sky), 1, true))
    end)

    it("draws DaylightUI's own border as its settings have it while nothing is picked", function()
        local page, ns, dui = boot()
        local black, blue, green = { 0, 0, 0 }, { 0, 0, 1 }, { 0, 1, 0 }
        has(page, example(page), "WHITE8X8", BAND)
        dui.fake.general.heavyBorder = false
        assert.equals(nil, page.colors(example(page), "WHITE8X8"):find(page.key(BAND), 1, true))
        has(page, example(page), "WHITE8X8", black) -- the outline alone
        dui.Style.BORDER = { 0.2, 0.4, 0.6 }
        has(page, example(page), "WHITE8X8", { 0.2, 0.4, 0.6 })
        dui.fake.general.accentStops = { blue, green }
        dui.fake.general.gradientBorder = true
        has(page, example(page), "WHITE8X8", blue, green)
        dui.fake.general.heavyBorder = true
        has(page, example(page), "WHITE8X8", blue, green)
        has(page, example(page), "WHITE8X8", { 0.2, 0.4, 0.6 })
        dui.fake.general.gradientBorder = false
        has(page, example(page), "WHITE8X8", BAND)
        dui.fake.general.borderColor = "accent"
        has(page, example(page), "WHITE8X8", blue, green)
        page.click("Style", "Bezel") -- a style of ours keeps its black outline
        has(page, example(page), "WHITE8X8", black)
        assert.equals(nil, ns.bordersError)
    end)

    it("draws the tiles in the picked color, and each option as it would look", function()
        local page, ns = boot({ general = { shellStyle = "Lustre:bezel" } })
        page.click("V2 colors", "Azure")
        has(page, page.tile("Style", "Double line"), "WHITE8X8", ns.Tints.Stops("color:azure:50")[1])
        page.click("V2 colors", "Teal")
        has(page, page.tile("Style", "Double line"), "WHITE8X8", ns.Tints.Stops("color:teal:50")[1])
        -- The shades are of the color in use now, and the accent's tile has the accent.
        has(page, page.tile("Shade", "70"), "WHITE8X8", ns.Tints.Stops("color:teal:70")[1])
        page.click("V2 colors", "Azure")
        has(page, page.tile("Shade", "70"), "WHITE8X8", ns.Tints.Stops("color:azure:70")[1])
        page.click("Style", "Glass")
        local soft = page.colors(page.tile("Glow", "Soft"), "soft-radial")
        assert.equals("", page.colors(page.tile("Glow", "Off"), "soft-radial"))
        assert.truthy(soft ~= "")
        page.click("Style", "Brushed metal")
        for _, row in ipairs({ "Metal", "Finish" }) do
            local names = page.tiles(row)
            local first, second = page.files(page.tile(row, names[1])), page.files(page.tile(row, names[2]))
            assert.truthy(first:find("metal\\", 1, true))
            assert.truthy(first ~= second, row .. " tiles look the same")
        end
    end)

    it("follows the accent on its tile", function()
        local page, _, dui = boot({ general = { shellStyle = "Lustre:bezel" } })
        dui.fake.general.accentStops = { { 0, 0, 1 }, { 0, 1, 0 } }
        has(page, page.tile("Color", "Accent color"), "WHITE8X8", { 0, 0, 1 }, { 0, 1, 0 })
        has(page, example(page), "WHITE8X8", { 0, 0, 1 }, { 0, 1, 0 })
    end)

    it("shows Invert gradient on and off, and makes room for the line", function()
        local page, ns, dui = boot({ general = { shellStyle = "Lustre:bezel" } })
        local gradient = ns.GradientData.gradients[1]
        page.click(gradient.pack, gradient.name)
        assert.falsy(page.row("Invert gradient").control.on)
        page.click("Invert gradient")
        assert.equals(true, page.row("Invert gradient").control.on)
        has(page, example(page), "WHITE8X8", gradient.stops[#gradient.stops], gradient.stops[#gradient.stops - 1])
        page.click("Undo the last change")
        assert.falsy(page.row("Invert gradient").control.on)
        dui.fake.playerSets("general", "heavyBorder", false)
        assert.truthy(page.why())
        local _, below, _, _, top = page.whyText:GetPoint(1)
        local _, _, _, left, button = page.fixButton:GetPoint(1)
        assert.equals(page.sample.frame, below)
        assert.truthy(button < top - 12)
        assert.truthy(left >= 272) -- beside the picture
        assert.truthy(page.tall >= 24 - button)
        page.fix()
        assert.equals(96, page.tall)
    end)

    it("says nothing of DaylightUI's Border color for Glass, which does not take it", function()
        local page = boot({ general = { shellStyle = "Lustre:glass", borderColor = "accent" } })
        assert.equals(nil, page.why())
        page.click("Style", "Bezel")
        assert.truthy(page.why():find("Border color is set", 1, true))
    end)

    it("says that the player's own Border glow setting keeps the light off, and lights it again", function()
        local page, ns, dui, session = boot()
        page.click("Style", "Neon tube")
        session:flush() -- the light follows in the next frame
        assert.equals(nil, page.why())
        dui.fake.playerSets("general", "glow", "off")
        assert.truthy(page.why():find("turned Border glow off", 1, true))
        page.fix()
        assert.equals("", ns.Get("borderGlowKept"))
        session:flush()
        assert.truthy(dui.fake.held[1].values.glow)
        assert.equals(nil, page.why())
    end)

    -- Neon's light is DaylightUI's own glow, held by us. Taken inside the click, DaylightUI would see the held values as
    -- a part of it.
    it("leaves Neon's light out of a click, so that Ctrl+Z leaves the player's own glow", function()
        local page, ns, dui, session = boot({ general = { glow = "off", glowPx = 8, glowColor = "border" } })
        local general, undo = dui.fake.general, dui.Options.Undo
        dui.fake.holdsWrite = true
        dui.fake.openPage("Lustre.borders")
        local function click(...)
            page.click(...)
            session:flush()
        end
        local function back()
            assert.truthy(undo.Back())
            session:flush()
        end
        click("Style", "Neon tube")
        assert.equals("soft", general.glow)
        assert.equals("", ns.Get("borderGlowKept")) -- our own hold is not the player's doing
        assert.equals(1, undo.Count())
        ns.PageKit.Record(function()
            ns.Set("borderColor", "color:azure:50")
        end)
        session:flush()
        assert.equals("custom", general.glowColor)
        back()
        assert.equals("accent", ns.Get("borderColor"))
        assert.equals("border", general.glowColor)
        click("Style", "Daylight Default")
        assert.equals("off", general.glow)
        back()
        assert.equals("Lustre:neon", general.shellStyle)
        assert.equals("soft", general.glow)
        click("Style", "Daylight Default")
        assert.equals("off", general.glow)
        assert.equals(8, general.glowPx)
        back()
        back()
        assert.equals("daylight", general.shellStyle)
        assert.equals("off", general.glow)
        assert.equals(0, undo.Count())
    end)

    it("puts the whole page back with Reset page, but not another addon's border", function()
        local page, ns, dui = boot()
        local reset = dui.fake.modules.Lustre.options.pages[5].resetAll
        page.click("Style", "Glass")
        page.click("Glow", "Soft")
        page.click("V2 colors", "Azure")
        ns.Set("borderMetal", ns.Metal.Metals()[2] and ns.Metal.InMetal(ns.Metal.DEFAULT, ns.Metal.Metals()[2].id))
        for place in pairs(ns.Default("borderFor")) do -- a preset may have given any of them one
            ns.Set("borderFor." .. place .. ".style", "jewel")
        end
        reset()
        page.refresh()
        assert.equals("daylight", dui.fake.general.shellStyle)
        for _, key in ipairs({ "borderColor", "borderGlow", "borderMetal", "borderGlowKept" }) do
            assert.equals(ns.Default(key), ns.Get(key))
        end
        for place in pairs(ns.Default("borderFor")) do
            assert.equals("same", ns.Get("borderFor." .. place .. ".style"), place)
        end
        assert.equals(true, page.row("Undo the last change").item.disabled())
        dui.fake.playerSets("general", "shellStyle", "Other:x")
        reset()
        assert.equals("Other:x", dui.fake.general.shellStyle)
    end)

    -- What Lustre saves, and what each place has.
    local function own(ns, place, name)
        return ns.Get("borderFor." .. place .. "." .. name)
    end

    it("gives windows a border of their own, which starts as the one they had, and takes it back", function()
        local page, ns, dui = boot()
        page.click("Style", "Jeweled")
        page.click("V2 colors", "Azure")
        page.click("Finish", "Polished")
        page.click("V2 colors for the gems", "Teal")
        assert.equals("Now: Jeweled, Azure 50, Polished, gems Teal 50", page.now())
        ns.Set("borderPlace", "window")
        page.refresh()
        assert.equals("Windows", page.title())
        assert.equals("Now: Jeweled, Azure 50, Polished, gems Teal 50, as all borders", page.now())
        assert.equals("Same as all borders", page.checked("Style"))
        assert.equals("Same as all borders, " .. "Daylight Default", list(page.tiles("Style")):sub(1, 37))
        assert.equals(nil, page.row("Color")) -- nothing to pick while it follows
        assert.equals(nil, page.row("Finish"))
        page.click("Style", "Bezel")
        assert.equals("Lustre:jewel", dui.fake.general.shellStyle)
        assert.equals("bezel", own(ns, "window", "style"))
        assert.equals("color:azure:50", own(ns, "window", "color"))
        assert.equals("polished", own(ns, "window", "finish"))
        assert.equals("color:teal:50", own(ns, "window", "gems"))
        page.click("V2 colors", "Crimson")
        assert.equals("color:crimson:50", own(ns, "window", "color"))
        assert.equals("color:azure:50", ns.Get("borderColor"))
        page.click("Undo the last change")
        assert.equals("color:azure:50", own(ns, "window", "color"))
        page.click("V2 colors", "Crimson")
        page.click("Style", "Same as all borders")
        page.click("Style", "Double line") -- what it had is still there
        assert.equals("color:crimson:50", own(ns, "window", "color"))
        page.click("Undo the last change")
        assert.equals("same", own(ns, "window", "style"))
        ns.Set("borderPlace", "from-a-newer-version")
        page.refresh()
        assert.equals("All borders", page.title())
        assert.equals(nil, ns.bordersError)
    end)

    it("takes back a border of its own and all it was given in one click", function()
        local page, ns = boot({ general = { shellStyle = "Lustre:bezel" } })
        page.click("V2 colors", "Azure")
        ns.Set("borderPlace", "plate")
        page.refresh()
        page.click("Style", "Brushed metal")
        page.click("Undo the last change")
        assert.equals("same", own(ns, "plate", "style"))
        assert.equals("accent", own(ns, "plate", "color"))
    end)

    it("puts one row back with its arrow: a style for all, one place's style, an option", function()
        local page, ns, dui, session = boot()
        assert.equals(nil, arrow(page, dui, "Style"))
        page.click("Style", "Bezel")
        page.click("Finish", "Polished")
        assert.equals("2 settings on this page are changed", page.shown()[1]())
        session:script(arrow(page, dui, "Finish"), "OnClick")
        assert.equals("none", ns.Get("borderFinish"))
        assert.equals(nil, arrow(page, dui, "Finish"))
        session:script(arrow(page, dui, "Style"), "OnClick")
        assert.equals("daylight", dui.fake.general.shellStyle)
        ns.Set("borderPlace", "window")
        page.refresh()
        page.click("Style", "Daylight Default")
        session:script(arrow(page, dui, "Style"), "OnClick")
        assert.equals("same", own(ns, "window", "style"))
        page.click("Undo the last change")
        assert.equals("daylight", own(ns, "window", "style"))
    end)

    it("has one arrow for a metal and its finish, which are one setting", function()
        local page, ns, dui, session = boot({ general = { shellStyle = "Lustre:metal" } })
        page.click("Gemstone", page.tiles("Gemstone")[1])
        assert.equals(nil, arrow(page, dui, "Gemstone"))
        assert.equals(nil, arrow(page, dui, "Finish"))
        session:script(arrow(page, dui, "Metal"), "OnClick")
        assert.equals(ns.Default("borderMetal"), ns.Get("borderMetal"))
    end)

    it("has one arrow for a color, over its first tiles, in whatever row it was picked", function()
        local page, ns, dui, session = boot({ general = { shellStyle = "Lustre:bezel" } })
        local first = ns.Get("borderColor")
        assert.equals(nil, arrow(page, dui, "Color"))
        page.click("V2 colors", page.tiles("V2 colors")[2])
        assert.are_not.equal(first, ns.Get("borderColor"))
        assert.equals(nil, arrow(page, dui, "V2 colors"))
        session:script(arrow(page, dui, "Color"), "OnClick")
        assert.equals(first, ns.Get("borderColor"))
        assert.equals(nil, arrow(page, dui, "Color"))
    end)

    it("says beside Invert gradient only why it cannot be used, and the rest under the mouse", function()
        local page, ns = boot({ general = { shellStyle = "Lustre:bezel" } })
        local function beside()
            page.refresh()
            return page.row("Invert gradient").texts[2]:GetText()
        end
        ns.Set("borderColor", "gradient:" .. ns.GradientData.gradients[1].key)
        assert.equals("", beside())
        ns.Set("borderColor", "color:teal:50")
        assert.equals("One color has nothing to invert", beside())
        assert.equals("Runs the colors the other way round.", page.row("Invert gradient").item.desc)
    end)

    it("leaves another addon's border for all borders alone", function()
        local page, _, dui = boot({ general = { shellStyle = "Other:x" } })
        assert.equals(nil, arrow(page, dui, "Style"))
    end)

    it("says what each place holds", function()
        local page, ns = boot()
        for place, first in pairs({
            window = "Windows: bags",
            frame = "Frames: unit",
            plate = "Nameplates: the",
            small = "Small icons: square",
            addon = "Other addons: what",
            minimap = "Minimap: the box",
        }) do
            ns.Set("borderPlace", place)
            assert.truthy(list(page.shown()):find("Undo the last change, " .. first, 1, true), place)
        end
    end)

    it("has Daylight Default for one place, and a style of ours for one while all have DaylightUI's", function()
        local page, ns, dui = boot({ general = { shellStyle = "Lustre:bezel" } })
        ns.Set("borderPlace", "frame")
        page.refresh()
        page.click("Style", "Daylight Default")
        assert.equals("Lustre:bezel", dui.fake.general.shellStyle)
        assert.equals("daylight", own(ns, "frame", "style"))
        assert.equals("Now: Daylight Default", page.now())
        assert.equals(nil, page.row("Color"))
        dui.fake.playerSets("general", "shellStyle", "daylight")
        page.click("Style", "Neon tube")
        assert.equals("daylight", dui.fake.general.shellStyle)
        assert.equals("Now: Neon tube, Accent color", page.now())
    end)

    it("has metals and gemstones in two rows, with one picked over both", function()
        local page, ns = boot({ general = { shellStyle = "Lustre:metal" } })
        assert.equals("Steel", page.checked("Metal"))
        assert.equals(nil, page.checked("Gemstone"))
        for _, one in ipairs(ns.Metal.Metals()) do
            local row = one.kind == "gem" and "Gemstone" or "Metal"
            assert.truthy(page.tile(row, one.label), one.label)
        end
        page.click("Gemstone", page.tiles("Gemstone")[1])
        assert.equals(nil, page.checked("Metal"))
        assert.equals(page.tiles("Gemstone")[1], page.checked("Gemstone"))
        page.click("Undo the last change")
        assert.equals("Steel", page.checked("Metal"))
    end)

    it("has a finish for every style with a color but Glass", function()
        local page = boot()
        for _, name in ipairs({ "Bezel", "Neon tube", "Double line", "Jeweled" }) do
            page.click("Style", name)
            assert.equals("None, Brushed, Polished, High Polish", list(page.tiles("Finish")))
        end
        assert.equals("None", page.checked("Finish"))
        page.click("Finish", "Brushed")
        assert.truthy(page.files(example(page)):find("circular-brushed-aluminum", 1, true))
        assert.truthy(page.now():find("Brushed", 1, true))
        page.click("Undo the last change")
        assert.equals(nil, page.files(example(page)):find("brushed", 1, true))
        page.click("Style", "Glass")
        assert.equals(nil, page.row("Finish"))
    end)

    it("has the gems' color for Jeweled alone, drawn in the example", function()
        local page, ns = boot({ general = { shellStyle = "Lustre:jewel" } })
        assert.equals("Same as the border", page.checked("Gem color"))
        assert.equals(false, page.row("Invert gradient for the gems").control:IsEnabled())
        page.click("V2 colors for the gems", "Teal")
        assert.equals("color:teal:50", ns.Get("borderGems"))
        has(page, example(page), "gem", ns.Tints.Stops("color:teal:50")[1])
        local gradient = ns.GradientData.gradients[1]
        page.click(gradient.pack .. " for the gems", gradient.name)
        page.click("Invert gradient for the gems")
        assert.equals("gradient:" .. gradient.key .. ":invert", ns.Get("borderGems"))
        assert.equals("accent", ns.Get("borderColor"))
        page.click("Gem color", "Same as the border")
        assert.equals("border", ns.Get("borderGems"))
        page.click("Undo the last change")
        assert.equals("gradient:" .. gradient.key .. ":invert", ns.Get("borderGems"))
        page.click("Style", "Bezel")
        assert.equals(nil, page.row("Gem color"))
    end)

    it("draws the example of a place at its own size, and only that one", function()
        local page, ns = boot({ general = { shellStyle = "Lustre:bezel" } })
        page.refresh()
        for place, width in pairs({
            all = 260,
            window = 260,
            frame = 220,
            plate = 160,
            small = 40,
            addon = 200,
            minimap = 64,
        }) do
            ns.Set("borderPlace", place)
            page.refresh()
            local seen = {}
            for _, kid in ipairs(page.stage.testKids) do
                if kid:IsShown() then
                    seen[#seen + 1] = kid:GetWidth()
                end
            end
            assert.equals(tostring(width), list(seen))
            assert.equals(96, page.tall)
        end
    end)

    it("says when a nameplate's border is under 3 pixels, and makes up for a small Border width", function()
        local plates = { frameStyle = { global = true }, width = 170, height = 16, scale = 1 }
        local page, ns = boot({
            general = { shellStyle = "Lustre:bezel", borderPx = 2 },
            before = function(dui)
                dui.fake.addScope("Nameplates", plates)
            end,
        })
        assert.truthy(page.why():find("too thin", 1, true))
        ns.Set("borderPlace", "plate")
        page.refresh()
        assert.equals(nil, page.why()) -- DaylightUI gives nameplates 3 pixels at least
        plates.height = 6
        page.refresh()
        assert.truthy(page.why():find("so low that their border is under 3 pixels", 1, true))
        plates.height = 16
        ns.Set(ns.Borders.SettingKey("plate", "width"), 0.5)
        page.refresh()
        assert.truthy(page.why():find("At this Border width", 1, true))
        page.fix()
        assert.equals(1, ns.Get(ns.Borders.SettingKey("plate", "width")))
        assert.equals(nil, page.why())
        -- DaylightUI goes by the height as it is set, however many pixels that is.
        plates.height, plates.scale = 7, 2
        page.refresh()
        assert.truthy(page.why():find("so low that their border is under 3 pixels", 1, true))
        -- Twice a quarter is still too thin, so there is no button that does nothing.
        plates.height, plates.scale = 16, 1
        ns.Set(ns.Borders.SettingKey("all", "width"), 0.25)
        page.refresh()
        assert.truthy(page.why():find("Border width under All borders is so low", 1, true))
    end)

    it("gives the line that is right for the place", function()
        local page, ns, dui = boot({
            general = { shellStyle = "Lustre:bezel" },
            before = function(dui)
                dui.fake.addScope("Nameplates", { frameStyle = { global = false, heavyBorder = false, borderPx = 8 } })
                dui.fake.addRow("Nameplates", { path = "frameStyle.heavyBorder", type = "toggle" })
            end,
        })
        assert.equals(nil, page.why())
        ns.Set("borderPlace", "plate")
        page.refresh()
        assert.truthy(page.why():find("Heavy border is off", 1, true)) -- nameplates have their own there
        page.fix()
        assert.equals(nil, page.why())
        assert.equals(true, dui.API.GetSetting("Nameplates", "frameStyle.heavyBorder"))
        dui.fake.playerSets("general", "heavyBorder", false)
        assert.equals(nil, page.why())
        ns.Set("borderPlace", "window")
        page.refresh()
        assert.truthy(page.why():find("Heavy border is off", 1, true))
        page.click("Style", "Daylight Default")
        assert.equals(nil, page.why())
        for _, place in ipairs({ "frame", "plate" }) do
            ns.Set("borderFor." .. place .. ".style", "bezel")
        end
        ns.Set("borderPlace", "all")
        page.refresh()
        assert.truthy(page.why():find("each have a border of their own", 1, true))
    end)

    it("shows and copies what a part follows, until it has a border of its own", function()
        local page, ns = boot({ general = { shellStyle = "Lustre:bezel" } })
        ns.Set("borderPlace", "small")
        page.refresh()
        assert.equals("Small icons", page.title())
        assert.equals("Now: Bezel, Accent color, as all borders", page.now())
        assert.equals("Same as all borders", page.checked("Style"))
        ns.Set("borderFor.frame.style", "neon")
        ns.Set("borderFor.frame.color", "color:teal:50")
        page.refresh()
        assert.equals("Now: Neon tube, Teal 50, as frames", page.now())
        page.click("Style", "Daylight Default")
        assert.equals("Now: Daylight Default", page.now())
        page.click("Undo the last change")
        assert.equals("same", own(ns, "small", "style"))
        page.click("Style", "Double line")
        assert.equals("color:teal:50", own(ns, "small", "color"))
        assert.equals("Now: Double line, Teal 50", page.now())
    end)

    it("has a width for the place it is about, of its own also while that follows", function()
        local page, ns = boot({ general = { shellStyle = "Lustre:bezel" } })
        assert.equals("borderWidth", page.row("Border width").item.key)
        ns.Set("borderPlace", "small")
        page.refresh()
        local row = page.row("Border width").item
        assert.equals("borderFor.small.width", row.key)
        assert.equals(1, row.default)
        assert.equals("Same as all borders", page.checked("Style"))
        ns.Set("borderFor.small.width", 1.5)
        ns.Set("borderWidth", 0.5)
        assert.equals(75, ns.Borders.WidthOf("small"))
        page.click("Style", "Daylight Default")
        assert.falsy(page.row("Border width")) -- DaylightUI's own thickness there
    end)

    it("offers action buttons where there are any, which begin with DaylightUI's thin border", function()
        local page, ns = boot({
            general = { shellStyle = "Lustre:bezel" },
            before = function(dui)
                local Skin = {}
                for _, name in ipairs({ "Apply", "LookFor", "Shape", "PaintShape", "ShapeOf", "GetParts" }) do
                    Skin[name] = function() end
                end
                dui.fake.addScope("ActionBars", {})
                dui.fake.modules.ActionBars.ns = { Skin = Skin }
            end,
        })
        assert.equals(9, #ns.Borders.Places())
        ns.Set("borderPlace", "action")
        page.refresh()
        assert.equals("Now: DaylightUI's thin border", page.now())
        assert.equals("DaylightUI's thin border", page.checked("Style"))
        assert.falsy(page.row("Border width"))
        page.click("Style", "Brushed metal")
        assert.equals("metal", own(ns, "action", "style"))
        assert.truthy(page.row("Border width"))
        assert.falsy(page.row("Shine"))
        assert.equals(nil, ns.bordersError)
    end)

    it("offers buffs and debuffs where DaylightUI has them, which begin as small icons", function()
        local page, ns = boot({
            general = { shellStyle = "Lustre:bezel" },
            before = function(dui)
                dui.MEDIA = "Daylight\\"
                dui.fake.addScope("Buffs", {})
            end,
        })
        assert.equals(9, #ns.Borders.Places())
        ns.Set("borderPlace", "buff")
        page.refresh()
        assert.equals("Buffs and debuffs", page.title())
        assert.equals("Same as small icons", page.checked("Style"))
        assert.equals("Now: Bezel, Accent color, as all borders", page.now())
        assert.truthy(list(page.shown()):find("Buffs and debuffs: the icons", 1, true))
        ns.Set("borderFor.small.style", "neon")
        page.refresh()
        assert.equals("Now: Neon tube, Accent color, as small icons", page.now())
        page.click("Style", "Glass")
        assert.equals("glass", own(ns, "buff", "style"))
        assert.falsy(page.row("Glow"))
        assert.falsy(page.row("Shine"))
        assert.falsy(page.row("Border width"))
        assert.equals(nil, page.why())
        page.click("Style", "Same as small icons")
        assert.equals("same", own(ns, "buff", "style"))
        page.click("Style", "Jeweled")
        assert.falsy(page.row("Gem color"))
        assert.falsy(page.row("Finish"))
        ns.ResetBorders()
        assert.equals("same", own(ns, "buff", "style"))
        assert.equals(nil, ns.auraBordersError)
    end)

    it("says when the buff or the debuff bar has no border in DaylightUI, and gives it one", function()
        local page, ns, dui = boot({
            general = { shellStyle = "Lustre:bezel" },
            before = function(dui)
                dui.MEDIA = "Daylight\\"
                dui.fake.addScope("Buffs", { settings = { borderPx = 0, debuff = { borderPx = 2 } } })
                for _, path in ipairs({ "settings.borderPx", "settings.debuff.borderPx" }) do
                    dui.fake.addRow("Buffs", { path = path, type = "slider", min = 0, max = 6 })
                end
            end,
        })
        ns.Set("borderPlace", "buff")
        page.refresh()
        assert.truthy(page.why():find("0 for your buff bar", 1, true))
        page.fix()
        assert.equals(nil, page.why())
        assert.equals(2, dui.API.GetSetting("Buffs", "settings.borderPx"))
        page.click("Undo the last change")
        assert.truthy(page.why())
        page.click("Style", "Daylight Default")
        assert.equals(nil, page.why()) -- nothing of ours to miss
    end)

    it("is found by a search for each place", function()
        local page = boot()
        local words = string.lower(page.row("Settings for").item.search)
        for _, word in ipairs({ "buff", "debuff", "small icons", "minimap", "action buttons", "nameplate" }) do
            assert.truthy(string.find(words, word, 1, true), word)
        end
    end)

    it("has no place for the minimap or other addons where the client cannot tell them", function()
        local _, ns, _, session = boot()
        assert.equals(8, #ns.Borders.Places()) -- with Day and Night; no action bars here
        session.env.Minimap = nil
        rawset(session.env.UIParent, "GetSourceLocation", false)
        assert.equals(6, #ns.Borders.Places())
    end)

    it("puts every place back with Reset page, and stays with the one it is about", function()
        local page, ns, dui = boot()
        page.click("Style", "Jeweled")
        page.click("V2 colors for the gems", "Teal")
        page.click("Finish", "Brushed")
        for _, place in ipairs({ "window", "frame", "plate", "small", "addon", "minimap", "dayarc" }) do
            ns.Set("borderPlace", place)
            ns.Set("borderFor." .. place .. ".width", 1.5)
            page.refresh()
            page.click("Style", "Neon tube")
            page.click("V2 colors", "Azure")
        end
        dui.fake.modules.Lustre.options.pages[5].resetAll()
        page.refresh()
        assert.equals("daylight", dui.fake.general.shellStyle)
        assert.equals("dayarc", ns.Get("borderPlace"))
        for _, key in ipairs({ "borderColor", "borderGems", "borderFinish", "borderMetal", "borderGlow" }) do
            assert.equals(ns.Default(key), ns.Get(key))
        end
        for _, place in ipairs({ "window", "frame", "plate", "small", "addon", "minimap", "dayarc" }) do
            for _, name in ipairs({ "style", "color", "gems", "metal", "finish", "glow", "width" }) do
                assert.equals(ns.Default("borderFor." .. place .. "." .. name), own(ns, place, name))
            end
        end
        assert.equals(nil, ns.bordersError)
    end)

    it("is about all borders alone with a DaylightUI that cannot tell them apart", function()
        local page, ns = boot({
            before = function(dui)
                dui.Style.WindowSlotOf = nil
            end,
        })
        assert.equals(1, #ns.Borders.Places())
        ns.Set("borderPlace", "window")
        ns.Set("borderFor.window.style", "bezel")
        assert.equals("same", ns.Borders.PlaceStyle("window"))
        page.refresh()
        assert.equals("Settings for, Undo the last change, Style", list(page.shown()))
        assert.equals("All borders", page.title())
    end)
end)
