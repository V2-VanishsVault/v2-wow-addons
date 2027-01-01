-- The gradient cards of the Color page (GradientPlaces.lua, GradientLooks.lua, GradientPage.lua): the
-- places in "Settings for", the example and its line, the tiles, "None", "Invert gradient" and Undo, the
-- order it writes in, and that a refusal or Undo puts everything back.
local Daylight = dofile("tests/stubs/daylightui.lua")
local CORE = {
    skipFiles = {
        "/Animations/",
        "/Swatches%.lua$",
        "/BorderPage%.lua$",
        "/Shapes/",
        "/PortraitPage%.lua$",
        "/TexturePage%.lua$",
        "/ArrowPage%.lua$",
        "/InfoBar/Page%.lua$",
        "/DayArc/Page%.lua$",
        "/Cursor/Page%.lua$",
        "/Banners/Page%.lua$",
        "/Flights/Page%.lua$",
        "/Weather/Page%.lua$",
        "/Festive/Page%.lua$",
        "/CastBar/Page%.lua$",
        "/Tooltips/Page%.lua$",
        "/CombatText/Page%.lua$",
        "/Presets/Page%.lua$",
    },
}

local MODES = { "global", "class", "customGradient" }

-- A color mode with its custom gradient rows, hidden until the mode is set, as DaylightUI has them.
local function addPlace(dui, scope, mode, stops, extra)
    extra = extra or {}
    local value = extra.value or "customGradient"
    dui.fake.addRow(scope, {
        path = mode,
        type = "dropdown",
        choices = extra.choices or { "global", "class", value },
        hidden = extra.hidden,
        disabled = extra.disabled,
        locked = extra.locked,
        window = extra.window,
    })
    local function add(path, row, from)
        row.path = path
        row.window = extra.window
        row.disabled = extra.disabled
        row.hidden = function(get)
            return get(mode) ~= value or (from > 2 and (get(stops .. ".count") or 0) < from)
        end
        dui.fake.addRow(scope, row)
    end
    add(stops .. ".count", { type = "slider", min = 2, max = 5 }, 0)
    for i = 1, 5 do
        add(stops .. ".c" .. i, { type = "color" }, i)
    end
end

local MINE = { count = 2, c1 = { 0.1, 0.2, 0.3 }, c2 = { 0.4, 0.5, 0.6 } }

local function mine()
    return { count = MINE.count, c1 = MINE.c1, c2 = MINE.c2 }
end

local function boot(opts, before)
    opts = opts or {}
    opts.general = opts.general
        or {
            accent = "class",
            accentGradient = mine(),
            gradientBorder = false,
            glow = "off",
            glowColor = "border",
            gradients = { palette = "daylight" },
        }
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    dui.fake.addScope("UnitFrames", {
        colors = { health = "class", healthGradient = mine(), power = "class", powerGradient = mine() },
        casts = { fill = "class", customGradient = mine() },
        targetCasts = { customGradient = mine() },
        target = { colorHealth = "global" },
        focus = { colorHealth = "class" },
    })
    addPlace(dui, "general", "accent", "accentGradient")
    dui.fake.addRow("general", { path = "gradients.off", type = "toggle", invert = true })
    dui.fake.addRow("general", { path = "glow", type = "dropdown", choices = { "off", "soft", "neon" } })
    dui.fake.addRow("general", {
        path = "gradientBorder",
        type = "toggle",
        disabled = function(get)
            return get("accent") ~= "customGradient" or get("gradients.off") == true
        end,
    })
    local function glowOff(get)
        return get("glow") == "off"
    end
    dui.fake.addRow(
        "general",
        { path = "glowColor", type = "dropdown", choices = { "border", "custom2" }, disabled = glowOff }
    )
    for _, path in ipairs({ "glowCustom", "glowCustom2" }) do
        dui.fake.addRow("general", {
            path = path,
            type = "color",
            disabled = function(get)
                return get("glowColor") ~= "custom2"
            end,
        })
    end
    dui.fake.addRow("general", {
        path = "gradients.palette",
        type = "dropdown",
        choices = { "daylight", "lustre-v2", "lustre-pop" },
    })
    addPlace(dui, "UnitFrames", "colors.health", "colors.healthGradient")
    addPlace(dui, "UnitFrames", "colors.power", "colors.powerGradient")
    addPlace(dui, "UnitFrames", "casts.fill", "casts.customGradient")
    -- The target's cast bars hang on the same color mode, so only their color rows are added.
    for i = 0, 5 do
        dui.fake.addRow("UnitFrames", {
            path = "targetCasts.customGradient." .. (i == 0 and "count" or "c" .. i),
            type = i == 0 and "slider" or "color",
            min = 2,
            max = 5,
            hidden = function(get)
                return get("casts.fill") ~= "customGradient"
            end,
        })
    end
    addPlace(dui, "UnitFrames", "target.colorHealth", "target.colorHealthGradient", { choices = MODES })
    addPlace(dui, "UnitFrames", "focus.colorHealth", "focus.colorHealthGradient", { choices = MODES })
    if before then
        before(dui)
    end
    local ns = session:load("Lustre")
    dui.fake.login()
    return ns, dui, session
end

local function gradientOf(ns, key)
    for _, gradient in ipairs(ns.GradientData.gradients) do
        if gradient.key == key then
            return gradient
        end
    end
end

local HEALTH, POWER, CASTS = "UnitFrames:colors.health", "UnitFrames:colors.power", "UnitFrames:casts.fill"
local WIDTH = 800

-- The page as the options window draws it: every custom row built once, on a card of that width.
-- page.Refresh() is what DaylightUI does after a change; the reading functions do it first.
local function open(dui, session, width)
    local page = { rows = {}, width = width or WIDTH }
    local made, create = {}, session.env.CreateFrame -- textures by the frame they are in
    session.env.CreateFrame = function(...)
        local frame = create(...)
        local texture = frame.CreateTexture
        frame.CreateTexture = function(self, ...)
            made[self] = made[self] or {}
            local new = texture(self, ...)
            table.insert(made[self], new)
            return new
        end
        return frame
    end
    for _, entry in ipairs(dui.fake.groups) do
        for _, item in ipairs(entry.group.items) do
            if item.type == "custom" then
                local card = session.env.CreateFrame("Frame", nil, session.env.UIParent)
                card:SetSize(page.width, 30)
                local frame = session.env.CreateFrame("Frame", nil, card)
                frame:SetSize(page.width, 30)
                local row =
                    { item = item, card = card, frame = frame, buttons = #dui.fake.buttons, texts = #dui.fake.texts }
                item.build(frame)
                row.button, row.first = dui.fake.buttons[row.buttons + 1], dui.fake.texts[row.texts + 1]
                page.rows[item.label] = row
            end
        end
    end
    local strip = session.env.CreateFrame("Frame", nil, session.env.UIParent)
    page.sample = dui.fake.modules.Lustre.options.pages[6].sample(strip)
    local last = #dui.fake.texts
    page.titleText, page.nowText, page.whyText =
        dui.fake.texts[last - 2].text, dui.fake.texts[last - 1].text, dui.fake.texts[last].text
    page.stage = dui.fake.texts[last - 3].text:GetParent() -- the names of the bars of "All bars" are on it
    page.fixButton = dui.fake.buttons[#dui.fake.buttons]
    session.env.CreateFrame = create
    page.switch = dui.fake.switches[1]

    function page.Refresh()
        for _, row in pairs(page.rows) do
            row.item.update(row.frame)
        end
        page.tall = page.sample.Refresh(math.max(200, page.width) - 20, 204)
    end
    -- The tile with this name; last = the last one, for a palette named like a pack.
    function page.Tile(name)
        local found
        for _, entry in ipairs(dui.fake.texts) do
            if entry.text:GetText() == name and entry.text:GetParent():GetScript("OnEnter") then
                found = entry.text:GetParent()
            end
        end
        return found
    end
    function page.Click(name)
        session:script(page.Tile(name), "OnClick")
    end
    function page.Choose(id)
        session:script(page.rows["Settings for"].button, "OnClick")
        dui.fake.menu.pick(id)
    end
    function page.Invert()
        session:script(page.switch, "OnClick")
    end
    -- The names of the tiles with a checkmark, a palette of ours too.
    function page.Checked()
        page.Refresh()
        local out, seen = {}, {}
        for _, entry in ipairs(dui.fake.texts) do
            local tile = entry.text:GetParent()
            for _, texture in ipairs(made[tile] or {}) do
                if texture:GetAtlas() == "common-icon-checkmark" and texture:IsShown() and not seen[tile] then
                    seen[tile] = true
                    out[#out + 1] = entry.text:GetText()
                end
            end
        end
        return table.concat(out, ",")
    end
    function page.Now()
        page.Refresh()
        return page.nowText:GetText()
    end
    function page.Why()
        page.Refresh()
        return page.whyText:IsShown() and page.whyText:GetText() or nil
    end
    function page.Fix()
        page.Refresh()
        assert.equals(true, page.fixButton:IsShown())
        session:script(page.fixButton, "OnClick")
    end
    -- The textures shown in a row's own frame or a tile.
    function page.Textures(frame)
        page.Refresh()
        local out = {}
        for _, texture in ipairs(made[frame] or {}) do
            if texture:IsShown() then
                out[#out + 1] = texture
            end
        end
        return out
    end
    function page.ExampleTextures()
        return page.Textures(page.stage)
    end
    page.Refresh()
    return page
end

local function snapshot(dui)
    local out = {}
    local function walk(value, path)
        if type(value) ~= "table" then
            out[#out + 1] = path .. "=" .. tostring(value)
            return
        end
        for k, v in pairs(value) do
            walk(v, path .. "." .. tostring(k))
        end
    end
    walk(dui.fake.general, "general")
    walk(dui.fake.modules.UnitFrames.db, "UnitFrames")
    table.sort(out)
    return table.concat(out, "\n")
end

local function keys(menu)
    return table.concat(menu.keys, ",")
end

local function dbOf(dui, scope)
    return dui.fake.modules[scope or "UnitFrames"].db
end

local function has(text, part)
    assert.truthy(text and string.find(text, part, 1, true), tostring(text) .. " lacks: " .. part)
end

describe("the Color page's gradient cards", function()
    it("are two cards on the page, wide, and found by the words of the old page", function()
        local ns, dui = boot()
        assert.equals(2, #dui.fake.groups)
        assert.equals("Gradients", dui.fake.groups[1].group.label)
        assert.equals("Bar palettes", dui.fake.groups[2].group.label)
        local words = {}
        for _, entry in ipairs(dui.fake.groups) do
            assert.equals("Lustre.main", entry.page)
            for _, item in ipairs(entry.group.items) do
                if item.type == "custom" then
                    assert.equals(nil, item.fits) -- so that the card is as wide as the page
                    words[#words + 1] = item.search
                end
            end
        end
        local all = table.concat(words, " ")
        for _, gradient in ipairs(ns.GradientData.gradients) do
            has(all, gradient.name)
            has(all, gradient.pack)
        end
        for _, palette in ipairs(ns.GradientData.palettes) do
            has(all, palette.label)
        end
        for _, word in ipairs({ "apply", "accent", "border", "bar", "color", "gradient", "palette", "invert" }) do
            has(all, word)
        end
    end)

    it("start with the place, then the switch, Undo, None and the packs", function()
        local _, dui = boot()
        local labels = {}
        for i, item in ipairs(dui.fake.groups[1].group.items) do
            labels[i] = type(item.label) == "function" and "(changed settings)" or item.label
        end
        assert.equals(
            "(changed settings),Settings for,Invert gradient,Undo the last change,None,"
                .. "V2 Synthwave,V2 Cyberpunk,V2 Pop,V2 Rare Earth",
            table.concat(labels, ",")
        )
    end)

    it("draw each tile's strip from all of the gradient's colors, over its whole width", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        for _, gradient in ipairs(ns.GradientData.gradients) do
            local tile, strip, width = page.Tile(gradient.name), {}, 0
            for _, texture in ipairs(page.Textures(tile)) do
                if texture._gradient then
                    strip[#strip + 1] = texture
                    width = width + texture:GetWidth()
                    assert.equals(gradient.stops[#strip][1], texture._gradient[2][1])
                    assert.equals(gradient.stops[#strip + 1][1], texture._gradient[3][1])
                end
            end
            assert.equals(#gradient.stops - 1, #strip)
            assert.equals(tile:GetWidth() - 12, width)
        end
    end)

    it("put the tiles in as many columns as fit, and lay the page out again when that changes", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        local row = page.rows["V2 Pop"]
        local wide = row.item.height(row.frame)
        row.card:SetWidth(400)
        page.Refresh()
        local narrow = row.item.height(row.frame)
        assert.truthy(narrow > wide)
        local host = page.Tile("Fire"):GetParent()
        local refreshes = dui.fake.refreshes
        row.card:SetWidth(WIDTH)
        session:script(host, "OnSizeChanged", WIDTH, 30)
        session:script(host, "OnSizeChanged", WIDTH, 30)
        session:flush()
        assert.equals(refreshes + 1, dui.fake.refreshes)
        assert.equals(wide, row.item.height(row.frame))
        -- A row that has no width yet does not break.
        row.card:SetWidth(0)
        row.frame:SetWidth(0)
        page.Refresh()
    end)

    -- DaylightUI updates the rows first and gives the card its width after that, then asks for heights.
    it("know their height as soon as the card has its width, without a second look", function()
        local _, dui, session = boot(nil, function(dui)
            dbOf(dui).player = { colorHealth = "class" }
            dui.fake.addRow("UnitFrames", { path = "player.colorHealth", type = "dropdown", choices = MODES })
        end)
        local page = open(dui, session)
        page.Click("Fire") -- so that the example has its line too
        page.Refresh()
        local right = {}
        for name, row in pairs(page.rows) do
            right[name] = row.item.height(row.frame)
        end
        local fresh = open(dui, session, 0)
        local refreshes = dui.fake.refreshes
        for name, row in pairs(fresh.rows) do
            row.card:SetWidth(WIDTH)
            assert.equals(right[name], row.item.height(row.frame))
            assert.equals(right[name], row.item.height(row.frame))
        end
        session:flush()
        assert.equals(refreshes, dui.fake.refreshes)
    end)

    it("read DaylightUI's rows once, and again only for what a change is about", function()
        local _, dui, session = boot(nil, function(dui)
            dui.fake.addScope("InfoPanel", { xp = { color = "class" } })
            addPlace(dui, "InfoPanel", "xp.color", "xp.customGradient", { value = "custom" })
        end)
        local page, reads = open(dui, session), dui.fake.rowReads
        local function since(act)
            local before = { UnitFrames = reads.UnitFrames, InfoPanel = reads.InfoPanel }
            act()
            page.Refresh()
            page.Refresh()
            return reads.UnitFrames - before.UnitFrames, reads.InfoPanel - before.InfoPanel
        end
        local frames, info = since(function() end)
        assert.equals("0 0", frames .. " " .. info)
        frames, info = since(function()
            page.Choose("accent")
        end)
        assert.equals("0 0", frames .. " " .. info)
        frames, info = since(function()
            dui.fake.playerSets("InfoPanel", "xp.color", "custom")
        end)
        assert.equals("0 1", frames .. " " .. info)
        frames, info = since(function()
            dui.fake.playerSets("general", "motion", false)
        end)
        assert.equals("1 1", frames .. " " .. info)
        -- One click writes seven settings; the rows are read again once, when it is done.
        page.Choose(HEALTH)
        frames, info = since(function()
            page.Click("Fire")
        end)
        assert.equals("1 0", frames .. " " .. info)
        -- Closed and opened again: something may have changed without an event.
        frames, info = since(function()
            session:script(page.nowText:GetParent(), "OnHide")
        end)
        assert.equals("1 1", frames .. " " .. info)
    end)

    it("keep the frames and textures they have on every refresh", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Click("Fire")
        page.Refresh()
        local texts, buttons, count = #dui.fake.texts, #dui.fake.buttons, #page.ExampleTextures()
        for _ = 1, 5 do
            page.Refresh()
        end
        assert.equals(texts, #dui.fake.texts)
        assert.equals(buttons, #dui.fake.buttons)
        assert.equals(count, #page.ExampleTextures())
    end)

    it("work twice at once, as in the search results", function()
        local _, dui, session = boot()
        local first, second = open(dui, session), open(dui, session, 500)
        second.Click("Fire")
        assert.equals("Now: Fire", first.Now())
    end)

    it("explain themselves and offer nothing when DaylightUI has no settings calls", function()
        local ns, dui = boot({ noSettings = true })
        assert.equals(false, ns.Places.ready)
        assert.equals(0, #ns.Places.Offered())
        assert.equals(1, #dui.fake.groups)
        has(dui.fake.groups[1].group.items[1].label, "does not let Lustre")
    end)

    it("say so in place of the palettes when DaylightUI does not take them", function()
        local _, dui = boot({ noGradients = true })
        local items = dui.fake.groups[2].group.items
        assert.equals(1, #items)
        assert.equals("text", items[1].type)
        has(items[1].label, "version of DaylightUI")
    end)

    it("do not blame DaylightUI when an error lost the palettes", function()
        local session = Harness.new(CORE)
        local dui, seen = Daylight.install(session), {}
        session.env.geterrorhandler = function()
            return function(message)
                seen[#seen + 1] = message
            end
        end
        dui.Gradients.RegisterPalette = function()
            error("a broken palette")
        end
        session:load("Lustre")
        local label = dui.fake.groups[2].group.items[1].label
        has(label, "error in Lustre")
        assert.falsy(label:find("version of DaylightUI", 1, true))
        assert.equals(1, #seen)
        has(seen[1], "a broken palette")
    end)
end)

describe("Settings for", function()
    it("lists the places that exist and take a gradient, and the glow while it is off", function()
        local _, dui, session = boot(nil, function(dui)
            addPlace(dui, "UnitFrames", "swing.fill", "swing.customGradient", { disabled = true })
            addPlace(dui, "UnitFrames", "party.colorHealth", "party.colorHealthGradient", { locked = true })
            addPlace(dui, "UnitFrames", "boss.colorHealth", "boss.colorHealthGradient", { hidden = true })
            addPlace(dui, "UnitFrames", "pet.colorHealth", "pet.colorHealthGradient", { choices = { "class" } })
            addPlace(dui, "Tooltip", "barGradient", "barStops") -- the Tooltip module is off
        end)
        local page = open(dui, session)
        page.Choose("accent")
        assert.equals(
            "accent,borders,glow,allBars,UnitFrames:colors.health,UnitFrames:colors.power,UnitFrames:casts.fill,"
                .. "UnitFrames:target.colorHealth,UnitFrames:focus.colorHealth",
            keys(dui.fake.menu)
        )
        has(dui.fake.menu.values.borders, "changes the accent")
        assert.equals("Target health", dui.fake.menu.values["UnitFrames:target.colorHealth"])
        assert.equals(0, #dui.fake.writes)
    end)

    it("starts with the health bars and remembers the last choice", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        assert.equals("Health bars", page.rows["Settings for"].button.text:GetText())
        page.Choose("accent")
        page.Refresh()
        assert.equals("Accent color", page.rows["Settings for"].button.text:GetText())
        assert.equals("accent", dui.fake.saved.Lustre.gradientPlace)

        local _, dui2, session2 = boot({ saved = { Lustre = { gradientPlace = "glow" } } })
        page = open(dui2, session2)
        has(page.rows["Settings for"].button.text:GetText(), "Border glow")
    end)

    it("shows another place while the chosen one's module is off, and keeps the choice", function()
        local _, dui, session = boot({ saved = { Lustre = { gradientPlace = "Tooltip:barGradient" } } })
        local page = open(dui, session)
        assert.equals("Health bars", page.rows["Settings for"].button.text:GetText())
        assert.equals("Tooltip:barGradient", dui.fake.saved.Lustre.gradientPlace)
    end)

    it("lists meter windows and other modules when they are there", function()
        local meters = {
            { id = "main", kind = "meter", name = "Damage", path = "meters.main" },
            { id = "w2", kind = "summary", name = "Summary", path = "meters.windows.w2" },
        }
        local _, dui, session = boot({ meters = meters }, function(dui)
            dui.fake.addScope("InfoPanel", { xp = { color = "class" } })
            addPlace(dui, "InfoPanel", "xp.color", "xp.customGradient", { value = "custom" })
            addPlace(dui, "InfoPanel", "meters.main.barColor", "meters.main.barGradient", { window = "main" })
        end)
        local page = open(dui, session)
        page.Choose("InfoPanel:xp.color")
        page.Click("Fire")
        assert.equals("custom", dbOf(dui, "InfoPanel").xp.color)
        assert.equals("Meter: Damage", dui.fake.menu.values["meter:main"])
        assert.equals(nil, dui.fake.menu.values["meter:w2"])
        page.Choose("meter:main")
        page.Click("Fire")
        assert.equals("customGradient", dbOf(dui, "InfoPanel").meters.main.barColor)
    end)

    it("says so when nothing takes a gradient, and a click does nothing", function()
        local _, dui, session = boot(nil, function(dui)
            dui.fake.rows = {}
        end)
        local page = open(dui, session)
        page.Click("Fire")
        page.Invert()
        session:script(page.rows["Settings for"].button, "OnClick")
        assert.equals(nil, dui.fake.menu)
        has(page.Now(), "nothing to color")
        assert.equals(0, #dui.fake.writes)
    end)
end)

describe("the example", function()
    it("shows the bar partly full, in the gradient, with the player's texture", function()
        local ns, dui, session = boot({
            general = {
                accent = "class",
                accentGradient = mine(),
                barTexture = "lsm:Lustre Fire",
                gradients = { palette = "daylight" },
            },
        })
        local page = open(dui, session)
        page.Click("Fire")
        local fire, shown = gradientOf(ns, "pop-fire"), page.ExampleTextures()
        -- One for the empty bar, then the gradient's pieces.
        assert.equals(1 + #fire.stops - 1, #shown)
        local whole = shown[1]:GetWidth()
        assert.equals(360, whole) -- the widest it gets, on a page this wide
        local width = 0
        for i = 2, #shown do
            width = width + shown[i]:GetWidth()
            assert.equals(fire.stops[i - 1][1], shown[i]._gradient[2][1])
            has(shown[i]:GetTexture(), "Lustre")
        end
        assert.truthy(width < whole * 0.75 and width > whole * 0.6)
        -- The game does not promise an order on one level: the empty bar has to be below the gradient.
        local _, under = shown[1]:GetDrawLayer()
        for i = 2, #shown do
            local _, over = shown[i]:GetDrawLayer()
            assert.truthy(under < over)
        end
        assert.equals("Now: Fire", page.Now())
    end)

    it("eases colors as DaylightUI's two settings say, and leans as the frame does", function()
        local ns, dui, session = boot(nil, function(dui)
            dui.fake.general.softness, dui.fake.general.brightness = 0, 0.5
            local frames = dbOf(dui)
            frames.look, frames.player = { slant = 0.5 }, { slant = true }
        end)
        local page = open(dui, session)
        page.Click("Fire")
        local shown = page.ExampleTextures()
        assert.equals(gradientOf(ns, "pop-fire").stops[1][1] * 0.5, shown[2]._gradient[2][1])
        -- The last piece only: its foot is drawn back by half the bar's height.
        assert.equals(-9, shown[#shown]._vertexOffset[4][1])
        assert.equals(0, shown[2]._vertexOffset[4][1])
        dbOf(dui).player.slantUnder = true
        shown = page.ExampleTextures()
        assert.equals(-9, shown[#shown]._vertexOffset[3][1])
        assert.equals(0, shown[#shown]._vertexOffset[4][1])
    end)

    it("leans the example of nameplate health at both ends, and a friendly one at none", function()
        local ns, dui, session = boot()
        local plates = { slant = true, slantUnder = true, slantLeft = true, slantAngle = 0.5 }
        plates.healthColor, plates.friendly = "class", { healthColor = "class" }
        dui.fake.addScope("Nameplates", plates)
        local function leanOf(mode)
            local look = ns.Places.Look(ns.Places.Find("Nameplates:" .. mode))
            return look.lean, look.leanLeft
        end
        local right, left = leanOf("healthColor")
        assert.equals(-0.5, right)
        assert.equals(0.5, left)
        assert.equals(0, (leanOf("friendly.healthColor")))
        local frame = session.env.CreateFrame("Frame")
        local canvas = ns.Tints.Canvas(frame)
        local taken = {}
        local take = canvas.Take
        function canvas.Take(...)
            taken[#taken + 1] = take(...)
            return taken[#taken]
        end
        local colors = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
        ns.Tints.Blend(canvas, colors, 0, 0, 100, 18, { lean = -9, leanLeft = 9 })
        assert.equals(0, taken[1]._vertexOffset[1][1])
        assert.equals(9, taken[1]._vertexOffset[2][1])
        assert.equals(-9, taken[2]._vertexOffset[3][1])
        assert.equals(0, taken[2]._vertexOffset[4][1])
    end)

    it("stacks the colors when DaylightUI's gradients run upward", function()
        local _, dui, session = boot()
        dui.fake.general.gradients.orientation = "VERTICAL"
        local page = open(dui, session)
        page.Click("Fire")
        local shown = page.ExampleTextures()
        assert.equals("VERTICAL", shown[2]._gradient[1])
        assert.equals(9, shown[2]:GetHeight())
    end)

    it("follows a change made in DaylightUI's own options", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Click("Fire")
        dui.fake.playerSets("UnitFrames", "colors.health", "class")
        assert.equals("Now: class", page.Now())
        assert.equals("None (as it was before)", page.Checked())
        assert.equals(0.8, page.ExampleTextures()[2]._gradient[2][1]) -- the class color
    end)

    it("shows what a frame that follows takes from the shared look", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Click("Fire")
        page.Choose("UnitFrames:target.colorHealth")
        assert.equals("None (as it was before)", page.Checked())
        -- DaylightUI turns the target's gradient round, and so does the example.
        local fire = gradientOf(ns, "pop-fire")
        assert.equals(fire.stops[#fire.stops][1], page.ExampleTextures()[2]._gradient[2][1])
        has(page.Now(), "mirrors")
        dbOf(dui).colors.mirrorGradient = false
        assert.equals(fire.stops[1][1], page.ExampleTextures()[2]._gradient[2][1])
    end)

    it("draws a box for the borders and the glow, and a strip for the accent", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Choose("accent")
        assert.equals(1, #page.ExampleTextures())
        page.Click("Fire")
        assert.equals(2, #page.ExampleTextures())
        page.Choose("borders")
        assert.equals("Now: The plain border color", page.Now())
        assert.equals(5, #page.ExampleTextures())
        page.Click("Fire")
        assert.equals(7, #page.ExampleTextures()) -- top and bottom are two pieces each
        dui.fake.playerSets("general", "glow", "soft")
        page.Choose("glow")
        page.Click("Fire")
        assert.equals(25, #page.ExampleTextures()) -- the border and five rings of light
    end)

    it("shows three bars for All bars", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Choose("allBars")
        assert.equals("Now: each bar has its own color", page.Now())
        assert.equals(6, #page.ExampleTextures())
        page.Click("Fire")
        assert.equals("Now: Fire", page.Now())
        assert.equals(9, #page.ExampleTextures())
    end)
end)

describe("the line under the example", function()
    it("is not there when there is nothing to say", function()
        local _, dui, session = boot(nil, function(dui)
            dbOf(dui).focus.colorHealth = "global"
        end)
        local page = open(dui, session)
        assert.equals(nil, page.Why())
        page.Click("Fire")
        assert.equals(nil, page.Why())
    end)

    -- The owner's case: a shared gradient that a frame with a color of its own does not show.
    it("names the frames that keep their own color, and its button makes them follow", function()
        local ns, dui, session = boot(nil, function(dui)
            local db = dbOf(dui)
            db.player = { colorHealth = "daylight" }
            db.pet = { colorHealth = "class", enabled = false }
            db.raid = { enabled = true, colorHealth = "class" }
            db.raid20 = { follow = true, colorHealth = "class" }
            for _, path in ipairs({ "player.colorHealth", "raid.colorHealth" }) do
                dui.fake.addRow(
                    "UnitFrames",
                    { path = path, type = "dropdown", choices = { "global", "class", "daylight" } }
                )
            end
        end)
        local page = open(dui, session)
        page.Click("Fire")
        assert.equals("daylight", dbOf(dui).player.colorHealth) -- never by itself
        assert.equals("These frames keep their own color: Player, Focus, Raid.", page.Why())
        assert.equals("Use it on these frames too", page.fixButton.text:GetText())
        local before = snapshot(dui)
        page.Fix()
        assert.equals("global", dbOf(dui).player.colorHealth)
        assert.equals("global", dbOf(dui).raid.colorHealth)
        assert.equals("class", dbOf(dui).raid20.colorHealth)
        assert.equals(nil, page.Why())
        ns.Places.Undo()
        assert.equals(before, snapshot(dui))

        -- None gives these frames their color back too, but not one the player changed since.
        page.Fix()
        dui.fake.playerSets("UnitFrames", "focus.colorHealth", "customGradient")
        page.Click("None (as it was before)")
        assert.equals("class", dbOf(dui).colors.health)
        assert.equals("daylight", dbOf(dui).player.colorHealth)
        assert.equals("class", dbOf(dui).raid.colorHealth)
        assert.equals("customGradient", dbOf(dui).focus.colorHealth)
    end)

    it("does not name a frame that shows the same gradient", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Choose("allBars")
        page.Click("Fire")
        assert.equals(nil, page.Why())
        page.Choose(HEALTH)
        assert.equals(nil, page.Why())
    end)

    -- DaylightUI has color menus for raid frames, but no rows for a gradient's colors.
    local function withRaid(raid, raid20)
        return function(dui)
            local frames = dbOf(dui)
            frames.raid, frames.raid20 = raid, raid20
            for _, path in ipairs({ "raid.colorHealth", "raid.colorPower", "raid20.colorHealth" }) do
                dui.fake.addRow("UnitFrames", {
                    path = path,
                    type = "dropdown",
                    choices = MODES,
                    disabled = function(get)
                        return get("raid.enabled") == false
                            or (string.find(path, "Power", 1, true) and get("raid.showPower") == false)
                    end,
                })
            end
        end
    end
    for _, case in ipairs({
        { "names raid frames with their own color", "Raid", { enabled = true, colorHealth = "class" } },
        { "says nothing of raid frames that follow", nil, { enabled = true, colorHealth = "global" } },
        { "says nothing of raid frames that are off", nil, { enabled = false, colorHealth = "class" } },
        {
            "says nothing of a power color whose bar is hidden",
            nil,
            { enabled = true, colorHealth = "global", colorPower = "type", showPower = false },
        },
        {
            "names a raid size set up on its own",
            "Raid 20",
            { enabled = true, colorHealth = "global" },
            { follow = false, colorHealth = "class" },
        },
    }) do
        it("for All bars " .. case[1], function()
            local _, dui, session = boot(nil, withRaid(case[3], case[4]))
            local page = open(dui, session)
            page.Choose("allBars")
            page.Click("Fire")
            assert.equals(nil, dui.fake.menu.values["UnitFrames:raid.colorHealth"])
            assert.equals(case[2] and "These frames keep their own color: " .. case[2] .. "." or nil, page.Why())
        end)
    end

    it("says when All bars have different colors", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Click("Fire")
        page.Choose("allBars")
        assert.equals("", page.Checked())
        has(page.Why(), "different colors")
    end)

    it("says that the glow is off, and its button turns it on", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Choose("glow")
        has(page.Why(), "glow is off")
        page.Click("Fire")
        assert.equals(0, #dui.fake.writes)
        page.Fix()
        assert.equals("soft", dui.fake.general.glow)
        assert.equals(nil, page.Why())
        page.Click("Fire")
        assert.equals("custom2", dui.fake.general.glowColor)
        ns.Places.Undo()
        assert.equals("border", dui.fake.general.glowColor)
        assert.equals("soft", dui.fake.general.glow) -- one step for each click
    end)

    it("says that gradients are switched off, and turns them on through DaylightUI's flipped switch", function()
        local ns, dui, session = boot()
        dui.fake.playerSets("general", "gradients.off", true)
        local page = open(dui, session)
        page.Click("Fire")
        has(page.Why(), "switched off")
        assert.equals(2, #page.ExampleTextures()) -- one flat color, as in game
        page.Choose("borders")
        local writes = #dui.fake.writes
        page.Click("Fire")
        assert.equals(writes, #dui.fake.writes)
        page.Fix()
        assert.equals(false, dui.fake.general.gradients.off)
        ns.Places.Undo()
        assert.equals(true, dui.fake.general.gradients.off)
    end)

    it("says that a bar is off, or that its own gradient switch is", function()
        local _, dui, session = boot(nil, function(dui)
            dui.fake.addScope("InfoPanel", { xp = { color = "class", gradient = false } })
            addPlace(dui, "InfoPanel", "xp.color", "xp.customGradient", { value = "custom" })
            dui.fake.addRow("InfoPanel", { path = "xp.gradient", type = "toggle" })
        end)
        local page = open(dui, session)
        page.Choose("InfoPanel:xp.color")
        page.Click("Fire")
        has(page.Why(), "own gradient switch is off")
        page.Fix()
        assert.equals(true, dbOf(dui, "InfoPanel").xp.gradient)
        assert.equals(nil, page.Why())
        dui.fake.playerSets("InfoPanel", "xp.enabled", false)
        has(page.Why(), "switched off in DaylightUI's options")
        assert.equals(false, page.fixButton:IsShown())
    end)

    it("names bars that a bar animation covers in colors of its own", function()
        local _, dui, session = boot(nil, function(dui)
            local db = dbOf(dui)
            db.focus.colorHealth = "global"
            db.target.barFx = { health = { style = "flow", colors = "accent" } }
            db.focus.barFx = { health = { style = "tide", colors = "accent" } }
            dui.fake.addRow("UnitFrames", {
                path = "target.barFx.health.colors",
                type = "dropdown",
                choices = { "bar", "accent" },
                disabled = function()
                    return dui.fake.general.motion == false
                end,
            })
        end)
        local page = open(dui, session)
        page.Click("Fire")
        assert.equals("A bar animation with colors of its own covers it here: Target.", page.Why())
        dui.fake.playerSets("general", "motion", false) -- then DaylightUI plays none
        assert.equals(nil, page.Why())
        dui.fake.playerSets("general", "motion", true)
        page.Fix()
        assert.equals("bar", dbOf(dui).target.barFx.health.colors)
        assert.equals(nil, page.Why())
    end)

    it("says when the player sees a bar that is not always there", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Choose(CASTS)
        assert.equals(nil, page.Why())
        page.Click("Fire")
        has(page.Why(), "while something is being cast")
    end)

    it("says in a fight that the change shows after it, until the fight ends", function()
        local ns, dui, session = boot()
        dui.fake.playerSets("UnitFrames", "focus.colorHealth", "global")
        local page = open(dui, session)
        session:setCombat(true)
        page.Click("Fire")
        assert.equals("customGradient", dbOf(dui).colors.health)
        has(page.Why(), "when the fight ends")
        ns.Places.Undo()
        has(page.Why(), "when the fight ends")
        local refreshes = dui.fake.refreshes
        session:setCombat(false)
        session:fire("PLAYER_REGEN_ENABLED")
        assert.equals(refreshes + 1, dui.fake.refreshes)
        assert.equals(nil, page.Why())
        -- It listens only while it has something to say.
        session:fire("PLAYER_REGEN_ENABLED")
        assert.equals(refreshes + 1, dui.fake.refreshes)
        assert.equals(0, #session:chat())
    end)
end)

-- Colors as DaylightUI eases them: toward their own gray by a share, then dimmed.
local function eased(color, amount, light)
    local gray = 0.299 * color[1] + 0.587 * color[2] + 0.114 * color[3]
    return (color[1] + (gray - color[1]) * amount) * (light or 1)
end

local function near(want, got)
    assert.truthy(math.abs(want - got) < 1e-6, "expected " .. want .. ", got " .. tostring(got))
end

local function first(texture)
    return texture._gradient[2][1]
end

describe("the example's colors", function()
    local function soft(dui)
        local general = dui.fake.general
        general.softness, general.brightness, general.accentSoftness = 0.15, 0.95, 0.4
    end

    it("are softened as DaylightUI does it: bars, the accent and the glow each their own way", function()
        local ns, dui, session = boot(nil, soft)
        local fire, page = gradientOf(ns, "pop-fire").stops, open(dui, session)
        page.Click("Fire")
        near(eased(fire[1], 0.15, 0.95), first(page.ExampleTextures()[2]))
        page.Choose("borders")
        page.Click("Fire")
        near(eased(fire[1], 0.4), first(page.ExampleTextures()[2])) -- the first is the window's inside
        page.Choose("accent")
        near(eased(fire[1], 0.4), first(page.ExampleTextures()[1]))
        dui.fake.playerSets("general", "glow", "soft")
        page.Choose("glow")
        page.Click("Fire")
        near(fire[1][1], first(page.ExampleTextures()[2]))
    end)

    it("are the accent's on a bar that follows it: eased like it, from left to right, never mirrored", function()
        local ns, dui, session = boot(nil, function(dui)
            soft(dui)
            dbOf(dui).colors.health = "accent"
        end)
        local fire, page = gradientOf(ns, "pop-fire").stops, open(dui, session)
        page.Choose("accent")
        page.Click("Fire")
        dui.fake.general.gradients.orientation = "VERTICAL"
        for _, id in ipairs({ HEALTH, "UnitFrames:target.colorHealth" }) do
            page.Choose(id)
            local shown = page.ExampleTextures()
            assert.equals(#fire, #shown) -- the empty bar, and every color of the accent
            near(eased(fire[1], 0.4), first(shown[2]))
            assert.equals("HORIZONTAL", shown[2]._gradient[1])
            assert.equals(nil, string.find(page.Now(), "mirrors", 1, true))
        end
    end)

    it("are the last one on the experience bar while its own switch is off, else the middle", function()
        local ns, dui, session = boot(nil, function(dui)
            dui.fake.general.softness, dui.fake.general.brightness = 0, 1
            dui.fake.addScope("InfoPanel", { xp = { color = "class", gradient = false } })
            addPlace(dui, "InfoPanel", "xp.color", "xp.customGradient", { value = "custom" })
        end)
        local fire, page = gradientOf(ns, "pop-fire").stops, open(dui, session)
        page.Choose("InfoPanel:xp.color")
        page.Click("Fire")
        near(fire[#fire][1], first(page.ExampleTextures()[2]))
        near(fire[#fire][2], page.ExampleTextures()[2]._gradient[2][2])
        dui.fake.playerSets("general", "gradients.off", true)
        near(fire[#fire][2], page.ExampleTextures()[2]._gradient[2][2])
        dui.fake.playerSets("InfoPanel", "xp.gradient", true)
        local middle = page.ExampleTextures()[2]._gradient[2][2]
        assert.truthy(math.abs(middle - fire[#fire][2]) > 0.01)
        assert.equals(2, #page.ExampleTextures())
    end)

    it("are not made up when DaylightUI does not tell them: an outline, and the word says so", function()
        local _, dui, session = boot(nil, function(dui)
            dbOf(dui).colors.power = "type"
        end)
        local page = open(dui, session)
        page.Choose(POWER)
        assert.equals("Now: type (its colors cannot be shown here)", page.Now())
        assert.equals(4, #page.ExampleTextures()) -- four sides, nothing filled
        page.Choose("allBars")
        page.Refresh()
        local told = 0
        for _, entry in ipairs(dui.fake.texts) do
            if entry.text:GetText() == "Power bars (its colors cannot be shown here)" then
                told = told + 1
            end
        end
        assert.equals(1, told)
        page.Choose(POWER)
        page.Click("Fire")
        assert.equals("Now: Fire", page.Now())
    end)
end)

describe("the button under the example", function()
    -- A bar animation's color row; page = where DaylightUI has it.
    local function animation(dui, scope, path, style, more)
        local colors = path .. ".colors"
        local node = dbOf(dui, scope)
        for part in string.gmatch(path, "[^.]+") do
            node[part] = node[part] or {}
            node = node[part]
        end
        node.style, node.colors = style, "accent"
        local row = { path = colors, type = "dropdown", choices = { "bar", "accent" } }
        for key, value in pairs(more or {}) do
            row[key] = value
        end
        dui.fake.addRow(scope, row)
    end

    it("leaves out frames whose row DaylightUI has switched off, so that it always works", function()
        local _, dui, session = boot(nil, function(dui)
            dbOf(dui).party = { colorHealth = "class" } -- the raid frames stand in for it
            dui.fake.addRow(
                "UnitFrames",
                { path = "party.colorHealth", type = "dropdown", choices = MODES, disabled = true }
            )
        end)
        local page = open(dui, session)
        page.Click("Fire")
        assert.equals("These frames keep their own color: Focus.", page.Why())
        page.Fix()
        assert.equals("global", dbOf(dui).focus.colorHealth)
        assert.equals("class", dbOf(dui).party.colorHealth)
        assert.equals(0, #session:chat())
        assert.equals(nil, page.Why())
    end)

    it("says nothing of an animation on a bar that is not shown", function()
        local _, dui, session = boot(nil, function(dui)
            animation(dui, "UnitFrames", "targetCastbar.barFx", "flow", { disabled = true })
        end)
        local page = open(dui, session)
        page.Choose(CASTS)
        page.Click("Fire")
        assert.equals("You see it while something is being cast.", page.Why())
    end)

    it("opens DaylightUI's row when that takes the change only there", function()
        local _, dui, session = boot(nil, function(dui)
            dui.fake.pages["UnitFrames.castbars"] = true
            animation(dui, "UnitFrames", "playerCastbar.barFx", "flow", { page = "UnitFrames.castbars" })
            animation(dui, "UnitFrames", "targetCastbar.barFx", "flow", { page = "UnitFrames.castbars", hidden = true })
        end)
        local page = open(dui, session)
        page.Choose(CASTS)
        page.Click("Fire")
        has(page.Why(), "covers it here: Your cast bar, Target cast bar.")
        assert.equals("Give the animation the bar's colors", page.fixButton.text:GetText())
        page.Fix()
        assert.equals("bar", dbOf(dui).playerCastbar.barFx.colors)
        has(page.Why(), "covers it here: Target cast bar. Set its Animation colors")
        assert.equals("Show me that setting", page.fixButton.text:GetText())
        local writes = #dui.fake.writes
        page.Fix()
        assert.equals("UnitFrames.castbars", dui.fake.opened.page)
        assert.equals("targetCastbar.barFx.colors", dui.fake.opened.setting)
        assert.equals(writes, #dui.fake.writes)
        assert.equals(0, #session:chat())
    end)

    it("clears everything in the way of All bars with one click, and Undo takes it back", function()
        local ns, dui, session = boot(nil, function(dui)
            dbOf(dui).raid = { colorHealth = "class" }
            dui.fake.addRow("UnitFrames", { path = "raid.colorHealth", type = "dropdown", choices = MODES })
            animation(dui, "UnitFrames", "target.barFx.health", "flow")
            dui.fake.addScope("InfoPanel", { xp = { color = "class", gradient = false } })
            addPlace(dui, "InfoPanel", "xp.color", "xp.customGradient", { value = "custom" })
            dui.fake.addRow("InfoPanel", { path = "xp.gradient", type = "toggle" })
        end)
        local page = open(dui, session)
        page.Choose("allBars")
        page.Click("Fire")
        has(page.Why(), "keep their own color: Raid.")
        has(page.Why(), "one flat color: Experience bar.")
        has(page.Why(), "covers it here: Target.")
        assert.equals("Show it on all of these", page.fixButton.text:GetText())
        local before = snapshot(dui)
        page.Fix()
        assert.equals("global", dbOf(dui).raid.colorHealth)
        assert.equals("bar", dbOf(dui).target.barFx.health.colors)
        assert.equals(true, dbOf(dui, "InfoPanel").xp.gradient)
        assert.equals(nil, page.Why())
        ns.Places.Undo()
        assert.equals(before, snapshot(dui))
        assert.equals(false, dbOf(dui, "InfoPanel").xp.gradient)
    end)

    for _, case in ipairs({
        { "flow", true },
        { "aurora", true, "one DaylightUI no longer has" },
        { "Lustre:caustics", true, "one of ours over Flow" },
        { "Lustre:ember", false },
        { "auto", true, "By power type, with mana" },
        { "auto", false, "By power type, with rage", "RAGE" },
        { "none", false },
    }) do
        it("knows whether an animation covers the bar: " .. (case[3] or case[1]), function()
            local ns, dui, session = boot(nil, function(dui)
                dbOf(dui).player = { colorPower = "global" }
                animation(dui, "UnitFrames", "player.barFx.power", case[1])
            end)
            ns.flowMotions = { ["Lustre:caustics"] = true }
            session.env.UnitPowerType = function()
                return 0, case[4] or "MANA"
            end
            local page = open(dui, session)
            page.Choose(POWER)
            page.Click("Fire")
            if case[2] then
                has(page.Why(), "covers it here: Player.")
            else
                assert.equals(nil, page.Why())
            end
        end)
    end
end)

describe("a change in a fight", function()
    it("is announced only at the places it is about", function()
        local ns, dui, session = boot(nil, function(dui)
            addPlace(dui, "UnitFrames", "swing.fill", "swing.customGradient")
        end)
        local page = open(dui, session)
        page.Choose("UnitFrames:swing.fill")
        page.Click("Fire")
        session:setCombat(true)
        page.Choose(HEALTH)
        page.Click("Fire")
        -- What stays wrong after the fight is said first.
        has(page.Why(), "keep their own color: Focus.")
        has(page.Why(), "drawn when the fight ends")
        page.Choose("UnitFrames:target.colorHealth") -- follows the shared color
        has(page.Why(), "when the fight ends")
        page.Choose("allBars")
        assert.equals(true, ns.Places.Waiting(ns.Places.Chosen()))
        for _, id in ipairs({ POWER, "UnitFrames:focus.colorHealth", "accent", "UnitFrames:swing.fill" }) do
            page.Choose(id)
            assert.equals(nil, string.find(page.Why() or "", "fight ends", 1, true))
        end
        session:setCombat(false)
        session:fire("PLAYER_REGEN_ENABLED")
        page.Choose(HEALTH)
        assert.equals("These frames keep their own color: Focus.", page.Why())
    end)
end)

describe("the tooltip of Invert gradient", function()
    it("says what the switch is for: the next gradient, or the one that is on", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        local words
        session.env.GameTooltip.AddLine = function(_, text)
            words = text
        end
        local function tip()
            session:script(page.switch, "OnEnter")
            return words
        end
        has(tip(), "the next gradient you click")
        page.Click("Fire")
        has(tip(), "Runs the colors the other way")
        page.Click("None (as it was before)")
        has(tip(), "the next gradient you click")
    end)
end)

describe("Reset page on Color", function()
    local DROP = "[^\n]*%.c[345]%.[^\n]*\n?" -- colors that were never saved before

    -- What DaylightUI does for its "Reset page".
    local function reset(dui)
        local page = dui.fake.openPage("Lustre.main")
        dui.fake.env.DaylightUI.Options.Undo.Run(page, nil, "reset", page.resetAll)
    end
    local function clean(dui)
        return (string.gsub(snapshot(dui), DROP, ""))
    end

    it("gives every place back what it had, and the bar palette", function()
        local ns, dui, session = boot()
        local page, before = open(dui, session), snapshot(dui)
        page.Choose("allBars")
        page.Invert()
        page.Click("Fire")
        page.Choose("borders")
        page.Click("Molten Core")
        page.Click("V2 Colors")
        reset(dui)
        assert.equals(before, clean(dui))
        assert.is_nil(next(ns.Get("gradientBefore")))
        assert.is_nil(next(ns.Get("gradientInvert")))
        assert.equals("borders", ns.Get("gradientPlace")) -- a choice of the page, no setting
        assert.is_false(ns.Places.CanUndo())
        assert.equals(0, #session:chat())
    end)

    it("is one step of DaylightUI's Undo", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Choose("allBars")
        page.Click("Fire")
        page.Choose("accent")
        page.Click("Retro Blast")
        page.Click("V2 Colors")
        local with, known = snapshot(dui), ns.Get("gradientBefore")
        reset(dui)
        assert.are_not.equal(with, snapshot(dui))
        assert.equals(1, #dui.fake.undoSteps)
        assert.truthy(dui.fake.env.DaylightUI.Options.Undo.Back())
        assert.equals(with, snapshot(dui))
        assert.are.same(known, ns.Get("gradientBefore"))
        assert.equals("Retro Blast,V2 Colors", page.Checked())
    end)

    it("keeps a color the player chose since, and one of the player's own", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Click("Fire")
        dui.fake.playerSets("UnitFrames", "colors.health", "global")
        dui.fake.playerSets("UnitFrames", "colors.power", "customGradient")
        local before = snapshot(dui)
        reset(dui)
        assert.equals(before, snapshot(dui))
    end)

    it("gives a longer gradient of the player's back in one step", function()
        for _, count in ipairs({ 4, 5 }) do
            local _, dui, session = boot(nil, function(dui)
                local colors = dbOf(dui).colors
                colors.health = "customGradient"
                colors.healthGradient = { count = count }
                for i = 1, count do
                    colors.healthGradient["c" .. i] = { i / 10, 0, 0 }
                end
            end)
            local page, before = open(dui, session), snapshot(dui)
            page.Click("Retro Blast")
            page.Click("Fire") -- three colors: DaylightUI hides the rest
            reset(dui)
            local after = snapshot(dui)
            if count == 4 then -- a fifth one that is not in use stays hidden
                after = string.gsub(after, "[^\n]*%.c5%.[^\n]*\n?", "")
            end
            assert.equals(before, after)
            assert.equals(1, #dui.fake.undoSteps)
        end
    end)

    it("leaves a place that is switched off, says which, and knows its colors later", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Click("Fire")
        dui.fake.playerSets("general", "glow", "soft")
        page.Choose("glow")
        page.Click("Fire")
        dui.fake.playerSets("general", "glow", "off")
        reset(dui)
        assert.equals("class", dbOf(dui).colors.health)
        assert.equals("custom2", dui.fake.general.glowColor)
        assert.equals(1, #session:chat())
        has(session:chat()[1], "Border glow (first and last color) (first turn on Border glow")
        dui.fake.playerSets("general", "glow", "soft")
        reset(dui)
        assert.equals("border", dui.fake.general.glowColor)
        assert.is_nil(next(ns.Get("gradientBefore")))
    end)

    it("puts one place back when DaylightUI refuses it, and goes on with the others", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Choose("allBars")
        page.Click("Fire")
        dui.fake.refuse["UnitFrames.colors.healthGradient.c1"] = "refused"
        reset(dui)
        assert.equals("customGradient", dbOf(dui).colors.health)
        assert.equals("class", dbOf(dui).colors.power)
        has(session:chat()[1], "Health bars (DaylightUI refused the change)")
        page.Choose(HEALTH)
        assert.equals("Fire", page.Checked())
    end)

    it("draws each module once where DaylightUI can, and does not need that", function()
        local _, dui, session = boot()
        local page, batches, inside = open(dui, session), 0, nil
        page.Click("Fire")
        dui.fake.env.DaylightUI.Batch = function(fn)
            batches = batches + 1
            fn()
            inside = dbOf(dui).colors.health
        end
        reset(dui)
        assert.equals(1, batches)
        assert.equals("class", inside)
    end)

    it("takes DaylightUI's default for a palette that is gone", function()
        local ns, dui, session = boot()
        dui.fake.general.gradients.palette = "Gone"
        local page = open(dui, session)
        page.Click("V2 Colors")
        reset(dui)
        assert.are_not.equal("lustre-v2", ns.API.GetSetting("general", "gradients.palette"))
        assert.equals(0, #session:chat())
    end)
end)

describe("clicking a gradient", function()
    it("writes the mode, then the count, then the colors, and checks the tile", function()
        local ns, dui, session = boot()
        local page, fire = open(dui, session), gradientOf(ns, "pop-fire")
        assert.equals("None (as it was before)", page.Checked())
        page.Click("Fire")
        local writes = dui.fake.writes
        assert.equals("colors.health", writes[1].path)
        assert.equals("colors.healthGradient.count", writes[2].path)
        assert.equals("colors.healthGradient.c1", writes[3].path)
        assert.equals(2 + #fire.stops, #writes)
        assert.equals("customGradient", dbOf(dui).colors.health)
        assert.equals("class", dbOf(dui).colors.power)
        assert.equals("Fire", page.Checked())
        -- Clicked again: nothing changes, and Undo still means the first click.
        page.Click("Fire")
        assert.equals(2 + #fire.stops, #writes)
        assert.equals(true, ns.Places.CanUndo())
        assert.equals(0, #session:chat())
    end)

    it("loses its checkmark once the player gives the place another color", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Click("Fire")
        dui.fake.playerSets("UnitFrames", "colors.healthGradient.c1", { 0, 0, 0 })
        assert.equals("None (as it was before)", page.Checked())
        assert.equals("Now: customGradient", page.Now())
    end)

    it("turns gradient borders on after the accent, which then has it too", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Choose("borders")
        page.Click("Fire")
        assert.equals("customGradient", dui.fake.general.accent)
        assert.equals(true, dui.fake.general.gradientBorder)
        assert.equals("gradientBorder", dui.fake.writes[#dui.fake.writes].path)
        assert.equals("Fire", page.Checked())
        page.Choose("accent")
        assert.equals("Fire", page.Checked())
    end)

    it("gives the border glow the first and the last color", function()
        local ns, dui, session = boot()
        local page, fire = open(dui, session), gradientOf(ns, "pop-fire")
        dui.fake.playerSets("general", "glow", "soft")
        page.Choose("glow")
        page.Click("Fire")
        assert.equals(fire.stops[1][1], dui.fake.general.glowCustom[1])
        assert.equals(fire.stops[#fire.stops][2], dui.fake.general.glowCustom2[2])
        assert.equals("Fire", page.Checked())
        -- Neither color was saved before, so going back resets them.
        page.Click("None (as it was before)")
        assert.equals("border", dui.fake.general.glowColor)
        assert.equals(nil, dui.fake.general.glowCustom)
    end)

    it("does not offer the border glow while our Neon border holds it", function()
        local ns, dui, session = boot()
        dui.fake.addRow("general", { path = "shellStyle", type = "dropdown", choices = { "daylight", "Lustre:neon" } })
        dui.fake.playerSets("general", "glow", "soft")
        local page = open(dui, session)
        local function offered()
            page.Refresh()
            for _, place in ipairs(ns.Places.Offered()) do
                if place.id == "glow" then
                    return true
                end
            end
            return false
        end
        assert.equals(true, offered())
        dui.fake.playerSets("general", "shellStyle", "Lustre:neon")
        dui.fake.fire("StyleChanged")
        assert.equals(1, #dui.fake.held)
        assert.equals(false, offered())
        dui.fake.playerSets("general", "shellStyle", "daylight")
        dui.fake.fire("StyleChanged")
        session:flush() -- it is let go in the next frame
        assert.equals(0, #dui.fake.held)
        assert.equals(true, offered())
        assert.equals("border", dui.fake.general.glowColor)
    end)

    it("tells every gradient from every other, both ways round, also by its ends alone", function()
        local ns = boot()
        local seen = {}
        for _, gradient in ipairs(ns.GradientData.gradients) do
            for _, inverted in ipairs({ false, true }) do
                local stops = ns.Places.StopsOf(gradient, inverted)
                local parts = {}
                for _, color in ipairs({ stops[1], stops[#stops] }) do
                    parts[#parts + 1] = string.format("%.2f %.2f %.2f", color[1], color[2], color[3])
                end
                local key = table.concat(parts, " ")
                assert.equals(nil, seen[key])
                seen[key] = gradient.name
            end
        end
    end)

    it("changes both sets of cast bar colors", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Choose(CASTS)
        page.Click("Fire")
        local db = dbOf(dui)
        assert.equals(db.casts.customGradient.count, db.targetCasts.customGradient.count)
        assert.equals(db.casts.customGradient.c3[1], db.targetCasts.customGradient.c3[1])
        page.Click("None (as it was before)")
        assert.equals("class", db.casts.fill)
        assert.equals(MINE.c1[1], db.targetCasts.customGradient.c1[1])
    end)

    it("changes all bars, but no unit frame that follows the shared color", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Choose("allBars")
        page.Click("Fire")
        local db = dbOf(dui)
        assert.equals("customGradient", db.colors.health)
        assert.equals("customGradient", db.colors.power)
        assert.equals("customGradient", db.casts.fill)
        assert.equals("customGradient", db.focus.colorHealth)
        assert.equals("global", db.target.colorHealth)
        assert.equals("class", dui.fake.general.accent)
        assert.equals("Fire", page.Checked())
    end)

    it("leaves bars alone that follow another one, and the tooltip that follows the unit frames", function()
        local _, dui, session = boot(nil, function(dui)
            local modes = { "player", "global", "class", "customGradient" }
            addPlace(dui, "UnitFrames", "personal.colorHealth", "personal.colorHealthGradient", { choices = modes })
            addPlace(dui, "UnitFrames", "personal.colorPower", "personal.colorPowerGradient", { choices = modes })
            dbOf(dui).personal = { colorHealth = "global", colorPower = "player" }
            dui.fake.addScope("Tooltip", { barGradient = "frames" })
            addPlace(dui, "Tooltip", "barGradient", "barStops", { choices = { "frames", "flat", "customGradient" } })
        end)
        local page = open(dui, session)
        page.Choose("allBars")
        page.Click("Fire")
        assert.equals("global", dbOf(dui).personal.colorHealth)
        assert.equals("player", dbOf(dui).personal.colorPower)
        assert.equals("frames", dbOf(dui, "Tooltip").barGradient)
        -- A tooltip color of its own is changed.
        dui.fake.playerSets("Tooltip", "barGradient", "flat")
        page.Click("Molten Core")
        assert.equals("customGradient", dbOf(dui, "Tooltip").barGradient)
    end)
end)

describe("None", function()
    local NONE = "None (as it was before)"

    it("gives back what was there before the first gradient, also after swaps and a reload", function()
        local _, dui, session = boot()
        local page, before = open(dui, session), snapshot(dui)
        page.Click("Fire")
        page.Click("Retro Blast") -- five colors, so it writes two more settings
        page.Click("Molten Core") -- three again: DaylightUI hides the last two
        local saved = dui.fake.saved
        local general, frames = dui.fake.general, dbOf(dui)

        local _, later, session2 = boot({ saved = saved, general = general }, function(fresh)
            fresh.fake.modules.UnitFrames.db = frames
        end)
        page = open(later, session2)
        assert.equals("Molten Core", page.Checked())
        page.Click(NONE)
        assert.equals(NONE, page.Checked())
        local after = string.gsub(snapshot(later), "[^\n]*%.c[45][^\n]*\n?", "") -- never saved before, so reset
        assert.equals(before, after)
        assert.equals(0, #session2:chat())
        -- Again: nothing to do.
        local writes = #later.fake.writes
        page.Click(NONE)
        assert.equals(writes, #later.fake.writes)
    end)

    it("gives back a custom gradient of five colors the player made", function()
        local _, dui, session = boot(nil, function(dui)
            local colors = dbOf(dui).colors
            colors.health = "customGradient"
            colors.healthGradient = { count = 5 }
            for i = 1, 5 do
                colors.healthGradient["c" .. i] = { i / 10, 0, 0 }
            end
        end)
        local page, before = open(dui, session), snapshot(dui)
        page.Click("Retro Blast")
        page.Click("Fire")
        page.Click(NONE)
        assert.equals(before, snapshot(dui))
    end)

    it("can be undone", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Click("Retro Blast")
        page.Click("Fire")
        local fire = snapshot(dui)
        page.Click(NONE)
        assert.equals(true, ns.Places.CanUndo())
        ns.Places.Undo()
        assert.equals(fire, snapshot(dui))
        assert.equals("Fire", page.Checked())
        page.Click(NONE) -- and what came before is known again
        assert.equals("class", dbOf(dui).colors.health)
    end)

    it("never overwrites a color the player chose since", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Click("Fire")
        dui.fake.playerSets("UnitFrames", "colors.health", "global")
        local before = snapshot(dui)
        page.Click(NONE)
        assert.equals(before, snapshot(dui))
        -- The next gradient remembers the new color, not the old one.
        page.Click("Fire")
        page.Click(NONE)
        assert.equals("global", dbOf(dui).colors.health)
    end)

    it("is DaylightUI's default when nobody knows what was there", function()
        local _, dui, session = boot(nil, function(dui)
            for _, row in ipairs(dui.fake.rows.UnitFrames) do
                if row.path == "colors.health" then
                    row.default = "global"
                elseif row.path == "colors.healthGradient.count" then
                    row.default = 2
                end
            end
        end)
        local page = open(dui, session)
        page.Click("Fire")
        dui.fake.saved.Lustre.gradientBefore = {}
        page.Click("Molten Core") -- ours is not remembered as the player's
        page.Click(NONE)
        assert.equals("global", dbOf(dui).colors.health)
        assert.equals(2, dbOf(dui).colors.healthGradient.count)
    end)

    it("takes the default for a choice DaylightUI no longer has", function()
        local _, dui, session = boot({
            general = { accent = "Gone:red", accentGradient = mine(), gradients = { palette = "daylight" } },
        })
        local page = open(dui, session)
        page.Choose("accent")
        page.Click("Fire")
        page.Click(NONE)
        assert.equals(nil, dui.fake.general.accent) -- this fake has no default for it
        assert.equals(0, #session:chat())
    end)

    it("gives the accent and the borders back together, whichever of the two is picked", function()
        for _, id in ipairs({ "accent", "borders" }) do
            local _, dui, session = boot()
            local page, before = open(dui, session), snapshot(dui)
            page.Choose("accent")
            page.Click("Fire")
            page.Choose("borders")
            assert.equals(NONE, page.Checked())
            page.Click("Fire")
            page.Click("Molten Core")
            page.Choose(id)
            page.Click(NONE)
            assert.equals("class", dui.fake.general.accent)
            assert.equals(false, dui.fake.general.gradientBorder)
            assert.equals(before, (string.gsub(snapshot(dui), "[^\n]*%.c3%.[^\n]*\n?", "")))
        end
    end)

    it("clears our gradients from all bars and leaves the others alone", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Choose("allBars")
        page.Click("Fire")
        dui.fake.playerSets("UnitFrames", "colors.power", "global")
        assert.equals("", page.Checked())
        page.Click(NONE)
        local db = dbOf(dui)
        assert.equals("class", db.colors.health)
        assert.equals("global", db.colors.power)
        assert.equals("class", db.casts.fill)
        assert.equals("class", db.focus.colorHealth)
        assert.equals(NONE, page.Checked())
    end)
end)

describe("Invert gradient", function()
    it("turns the gradient round at once, keeps the checkmark, and is remembered for the place", function()
        local ns, dui, session = boot()
        local page, fire = open(dui, session), gradientOf(ns, "pop-fire")
        page.Click("Fire")
        assert.equals(false, page.switch.on)
        page.Invert()
        local stops = dbOf(dui).colors.healthGradient
        assert.equals(fire.stops[#fire.stops][1], stops.c1[1])
        assert.equals(fire.stops[1][1], stops["c" .. #fire.stops][1])
        assert.equals("Fire", page.Checked())
        assert.equals(true, page.switch.on)
        assert.equals("Now: Fire, inverted", page.Now())
        -- The next gradient goes in the same way; another place has its own switch.
        page.Click("Molten Core")
        assert.equals("Now: Molten Core, inverted", page.Now())
        page.Choose(POWER)
        page.Refresh()
        assert.equals(false, page.switch.on)
        page.Choose(HEALTH)
        page.Invert()
        assert.equals("Now: Molten Core", page.Now())
        page.Click("None (as it was before)")
        assert.equals("class", dbOf(dui).colors.health)
    end)

    it("is kept for the next gradient when none is on, and writes nothing", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Invert()
        page.Refresh()
        assert.equals(true, page.switch.on)
        assert.equals(0, #dui.fake.writes)
        page.Click("Fire")
        assert.equals("Now: Fire, inverted", page.Now())
    end)

    it("goes by the colors when the player turned them round in DaylightUI", function()
        local ns, dui, session = boot()
        local page, fire = open(dui, session), gradientOf(ns, "pop-fire")
        page.Click("Fire")
        for i, color in ipairs(ns.Places.StopsOf(fire, true)) do
            dui.fake.playerSets("UnitFrames", "colors.healthGradient.c" .. i, color)
        end
        page.Refresh()
        assert.equals(true, page.switch.on)
        page.Invert()
        assert.equals(fire.stops[1][1], dbOf(dui).colors.healthGradient.c1[1])
    end)

    it("can be undone, as one step", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Click("Fire")
        local before = snapshot(dui)
        page.Invert()
        ns.Places.Undo()
        assert.equals(before, snapshot(dui))
        page.Refresh()
        assert.equals(false, page.switch.on)
    end)

    it("moves for a gradient that reads the same both ways", function()
        local ns, dui, session = boot()
        table.insert(ns.GradientData.gradients, {
            key = "same",
            name = "Same",
            pack = "V2 Pop",
            stops = { { 1, 0, 0 }, { 0, 1, 0 }, { 1, 0, 0 } },
        })
        local place = ns.Places.Find(HEALTH)
        ns.Places.Pick(place, ns.GradientData.gradients[#ns.GradientData.gradients])
        local page = open(dui, session)
        page.Invert()
        assert.equals("Now: Same, inverted", page.Now())
        assert.equals(true, page.switch.on)
        page.Invert()
        assert.equals("Now: Same", page.Now())
    end)

    it("turns every bar of All bars, each in the gradient it has", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Click("Fire")
        page.Choose(POWER)
        page.Click("Molten Core")
        page.Choose("allBars")
        page.Invert()
        page.Refresh()
        assert.equals(true, page.switch.on)
        for id, key in pairs({ [HEALTH] = "pop-fire", [POWER] = "pop-molten-core" }) do
            local state, gradient, inverted = ns.Places.Current(ns.Places.Find(id))
            assert.equals("ours", state)
            assert.equals(gradientOf(ns, key), gradient)
            assert.equals(true, inverted)
        end
        assert.equals("class", dbOf(dui).casts.fill)
        page.Click("Fire")
        assert.equals("Now: Fire, inverted", page.Now())
    end)

    it("is off while the place takes no gradient", function()
        local _, dui, session = boot()
        local page = open(dui, session)
        page.Choose("glow")
        page.Refresh()
        assert.equals(0.35, page.switch:GetAlpha())
        page.Invert()
        page.Refresh()
        assert.equals(false, page.switch.on)
    end)
end)

describe("a refusal", function()
    for _, why in ipairs({ "no row", "locked", "hidden", "disabled", "value", "refused", "something new" }) do
        it("puts everything back and says one line: " .. why, function()
            local ns, dui, session = boot()
            local before = snapshot(dui)
            dui.fake.refuse["UnitFrames.colors.powerGradient.c2"] = why
            local page = open(dui, session)
            page.Choose("allBars")
            page.Click("Fire")
            assert.equals(before, snapshot(dui))
            assert.equals(1, #session:chat())
            assert.truthy(string.find(session:chat()[1], "Lustre|r: All bars: not changed", 1, true))
            assert.equals(false, ns.Places.CanUndo())
            assert.equals(nil, next(ns.Get("gradientBefore"))) -- nothing is remembered of it either
            assert.equals("None (as it was before)", page.Checked())
        end)
    end

    it("says so when an earlier color cannot be put back", function()
        local _, dui, session = boot()
        dui.fake.refuse["UnitFrames.colors.healthGradient.c2"] = "refused"
        dui.fake.refuse["UnitFrames.colors.healthGradient.c1"] = function(value)
            return value[1] == MINE.c1[1] and "refused" or nil
        end
        local page = open(dui, session)
        page.Choose(HEALTH)
        page.Click("Fire")
        assert.equals(1, #session:chat())
        assert.truthy(string.find(session:chat()[1], "could not be put back", 1, true))
        assert.equals("class", dui.fake.modules.UnitFrames.db.colors.health)
    end)

    it("survives an error inside DaylightUI", function()
        local ns, dui, session = boot()
        local before = snapshot(dui)
        local real = ns.me.SetSetting
        ns.me.SetSetting = function(scope, path, value)
            if path == "accentGradient.c2" and value[1] ~= MINE.c2[1] then
                error("changed")
            end
            return real(scope, path, value)
        end
        local page = open(dui, session)
        page.Choose("accent")
        page.Click("Fire")
        assert.equals(before, snapshot(dui))
        assert.equals(1, #session:chat())
    end)
end)

describe("a change that takes long", function()
    -- Every look at the clock costs 5 ms, so a frame's slice is used up after two writes.
    local function slow(session)
        local time = 0
        session.env.GetTimePreciseSec = function()
            time = time + 0.005
            return time
        end
    end

    it("is spread over frames, takes no other click, and redraws our page once", function()
        local ns, dui, session = boot()
        local page, before = open(dui, session), snapshot(dui)
        page.Choose("accent")
        page.Click("Molten Core")
        ns.Places.Undo()
        assert.equals(before, snapshot(dui))
        page.Choose("allBars")
        assert.equals("None (as it was before)", page.Checked())
        local writes, refreshes = #dui.fake.writes, dui.fake.refreshes
        slow(session)
        page.Click("Fire")
        assert.truthy(#dui.fake.writes - writes <= 2, "a frame wrote too much")
        assert.equals(refreshes, dui.fake.refreshes)
        assert.equals(false, ns.Places.CanUndo())

        -- Clicks in between change nothing and say one line each.
        local after = #dui.fake.writes
        page.Click("Molten Core")
        page.Click("None (as it was before)")
        page.Click("V2 Colors")
        page.Invert()
        ns.Places.Undo()
        assert.equals(after, #dui.fake.writes)
        assert.equals(5, #session:chat())
        -- The checkmark moves when it is done.
        assert.equals("None (as it was before)", page.Checked())

        session:flush(100)
        assert.equals("customGradient", dui.fake.modules.UnitFrames.db.focus.colorHealth)
        assert.equals(refreshes + 1, dui.fake.refreshes)
        assert.equals("Fire", page.Checked())
        assert.equals(true, ns.Places.CanUndo())
        ns.Places.Undo()
        assert.truthy(before ~= snapshot(dui))
        session:flush(100)
        assert.equals(before, snapshot(dui))
    end)

    it("still puts everything back when a late write is refused", function()
        local ns, dui, session = boot()
        local before = snapshot(dui)
        local page = open(dui, session)
        slow(session)
        dui.fake.refuse["UnitFrames.focus.colorHealthGradient.c2"] = "refused"
        page.Choose("allBars")
        page.Click("Fire")
        session:flush(100)
        assert.equals(before, snapshot(dui))
        assert.equals(1, #session:chat())
        assert.equals(false, ns.Places.CanUndo())
        -- And the next change is taken.
        page.Choose("accent")
        page.Click("Fire")
        session:flush(100)
        assert.equals("customGradient", dui.fake.general.accent)
    end)
end)

describe("Undo", function()
    it("puts back a custom gradient the player made", function()
        local ns, dui, session = boot()
        dui.fake.playerSets("general", "accent", "customGradient")
        local before = snapshot(dui)
        assert.equals(false, ns.Places.CanUndo())
        local page = open(dui, session)
        page.Choose("borders")
        page.Click("Fire")
        assert.truthy(before ~= snapshot(dui))
        assert.equals(true, ns.Places.CanUndo())
        ns.Places.Undo()
        assert.equals(before, snapshot(dui))
        assert.equals(false, ns.Places.CanUndo())
        assert.equals(0, #session:chat())
    end)

    it("does nothing once the player changed one of those settings", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Choose("accent")
        page.Click("Fire")
        dui.fake.playerSets("general", "accent", "class")
        assert.equals(false, ns.Places.CanUndo())
        local before = snapshot(dui)
        ns.Places.Undo()
        assert.equals(before, snapshot(dui))
        assert.equals(1, #session:chat())
    end)

    it("says one line when DaylightUI refuses to go back", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Choose("accent")
        page.Click("Fire")
        local applied = snapshot(dui)
        dui.fake.refuse["general.accent"] = "refused"
        ns.Places.Undo()
        assert.equals(1, #session:chat())
        -- All or nothing: the colors it had put back are Fire's again, and the step is kept.
        assert.equals(applied, snapshot(dui))
        assert.equals(true, ns.Places.CanUndo())
        dui.fake.refuse["general.accent"] = nil
        ns.Places.Undo()
        assert.equals("class", dui.fake.general.accent)
    end)

    it("waits, and names the setting, while the glow is off", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        dui.fake.playerSets("general", "glow", "soft")
        page.Choose("glow")
        page.Click("Fire")
        dui.fake.playerSets("general", "glow", "off")
        local writes = #dui.fake.writes
        ns.Places.Undo()
        assert.equals(writes, #dui.fake.writes)
        assert.truthy(string.find(session:chat()[1], "Border glow (Look, Appearance)", 1, true))
        assert.equals(true, ns.Places.CanUndo())
        dui.fake.playerSets("general", "glow", "soft")
        ns.Places.Undo()
        assert.equals("border", dui.fake.general.glowColor)
        assert.equals(1, #session:chat())
    end)

    it("waits while gradients are switched off, so the borders do not end up half undone", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Choose("borders")
        page.Click("Fire")
        dui.fake.playerSets("general", "gradients.off", true)
        local writes = #dui.fake.writes
        ns.Places.Undo()
        assert.equals(writes, #dui.fake.writes)
        assert.truthy(string.find(session:chat()[1], "Gradients (Look, Gradients)", 1, true))
        dui.fake.playerSets("general", "gradients.off", false)
        ns.Places.Undo()
        assert.equals("class", dui.fake.general.accent)
        assert.equals(false, dui.fake.general.gradientBorder)
    end)

    it("is off once a setting it did not have to write was changed", function()
        local ns, dui, session = boot()
        dui.fake.playerSets("general", "accent", "customGradient") -- so the mode is not written again
        local page = open(dui, session)
        page.Choose("accent")
        page.Click("Fire")
        assert.equals(true, ns.Places.CanUndo())
        dui.fake.playerSets("general", "accent", "class")
        assert.equals(false, ns.Places.CanUndo())
    end)
end)

describe("the bar palettes", function()
    it("sets DaylightUI's palette, checks the tile, and can be undone", function()
        local ns, dui, session = boot()
        local page = open(dui, session)
        page.Click("V2 Colors")
        assert.equals("lustre-v2", dui.fake.general.gradients.palette)
        assert.equals("None (as it was before),V2 Colors", page.Checked())
        ns.Places.Undo()
        assert.equals("daylight", dui.fake.general.gradients.palette)
    end)

    it("says one line when DaylightUI does not have the palette", function()
        local _, dui, session = boot()
        open(dui, session).Click("V2 Rare Earth")
        assert.equals("daylight", dui.fake.general.gradients.palette)
        assert.equals(1, #session:chat())
    end)
end)
