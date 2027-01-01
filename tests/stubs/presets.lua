-- DaylightUI with every setting a whole look of Lustre can change (addons/Lustre/Presets/), for the specs of that part.
--   local P = dofile("tests/stubs/presets.lua")
--   local it = P.boot(Harness, { general = { ... }, units = { ... }, lustre = { ... }, db = LustrePresetsDB, class,
--     before = function(dui) end, files = skipFiles, secondClass })
--   it.ns, it.dui, it.session, it.env
--   it.values() = every setting a look may touch, as one table: to compare before and after
--   it.use(id), it.undo() = a click, and all it starts
--   it.reload() = the same player after /reload, with what was saved
local Daylight = dofile("tests/stubs/daylightui.lua")
local P = {}

P.SKIP = { "/Swatches%.lua$" }

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for key, inner in pairs(value) do
        out[key] = copy(inner)
    end
    return out
end
P.copy = copy

local function addPlace(dui, scope, mode, stops, default, value, more)
    value = value or "customGradient"
    local choices = { default, "class", value }
    for _, one in ipairs(more or {}) do
        choices[#choices + 1] = one
    end
    dui.fake.addRow(scope, { path = mode, type = "dropdown", choices = choices, default = default })
    for _, base in ipairs(type(stops) == "table" and stops or { stops }) do
        for i = 0, 5 do
            dui.fake.addRow(scope, {
                path = base .. "." .. (i == 0 and "count" or "c" .. i),
                type = i == 0 and "slider" or "color",
                min = 2,
                max = 5,
                hidden = function(get)
                    return get(mode) ~= value or i > 2 and (get(base .. ".count") or 0) < i
                end,
            })
        end
    end
end

-- A single color of a place, shown while its mode is one of these.
local function addColor(dui, scope, path, mode, default, ...)
    local with = { ... }
    dui.fake.addRow(scope, {
        path = path,
        type = type(default) == "boolean" and "toggle" or "color",
        default = default,
        hidden = function(get)
            for _, one in ipairs(with) do
                if get(mode) == one then
                    return false
                end
            end
            return true
        end,
    })
end

local function stops()
    return { count = 2, c1 = { 0.1, 0.2, 0.3 }, c2 = { 0.4, 0.5, 0.6 } }
end

-- DaylightUI's unit frames (two of its frames) and nameplates, as far as they color bars.
local FRAMES = { "player", "target" }
local function units()
    local out = {
        colors = {
            health = "classGradient",
            healthGradient = stops(),
            healthColor = { 0.3, 0.7, 0.3 },
            power = "type",
            powerGradient = stops(),
            powerColor = { 0.3, 0.3, 0.9 },
        },
        casts = {
            fill = "pair",
            customGradient = stops(),
            cast = { 0.7, 0.6, 0.3 },
            channel = { 0.7, 0.6, 0.3 },
            classColor = false,
        },
        targetCasts = {
            customGradient = stops(),
            cast = { 0.7, 0.6, 0.3 },
            channel = { 0.7, 0.6, 0.3 },
            classColor = false,
        },
    }
    for _, id in ipairs(FRAMES) do
        out[id] = {
            colorHealth = "global",
            colorHealthCustom = { 0.3, 0.7, 0.3 },
            colorHealthGradient = stops(),
            colorPower = "global",
            colorPowerCustom = { 0.3, 0.3, 0.9 },
            colorPowerGradient = stops(),
            media = { health = "general", power = "general" }, -- a texture of its own, or that of all bars
        }
    end
    out.playerCastbar = { media = { bar = "general" } }
    return out
end
local function plates()
    return {
        healthColor = "class",
        healthCustom = { 0.9, 0.2, 0.2 },
        healthGradient = stops(),
        powerColor = "type",
        powerCustom = { 0.3, 0.3, 0.9 },
        powerGradient = stops(),
        castFill = "plain",
        castColor = { 0.7, 0.6, 0.3 },
        castGradient = stops(),
        friendly = { healthColor = "class", healthCustom = { 0.2, 0.9, 0.2 }, healthGradient = stops() },
    }
end

function P.general()
    return {
        accent = "classGradient",
        accentGradient = stops(),
        accentColor = { 0.5, 0.5, 0.5 },
        gradientBorder = false,
        gradients = { palette = "daylight" },
        barTexture = "daylight",
        shellStyle = "daylight",
        heavyBorder = true,
        borderPx = 8,
        borderColor = "shell",
        motion = true,
        windowMotion = "glide",
        buttonGlow = "circle",
    }
end

function P.boot(Harness, opts)
    opts = opts or {}
    local general = P.general()
    for key, value in pairs(opts.general or {}) do
        general[key] = copy(value)
    end
    local session = Harness.new({ skipFiles = opts.files or P.SKIP, saved = { LustrePresetsDB = opts.db } })
    local env = session.env
    local dui = Daylight.install(session, { general = general, saved = { Lustre = copy(opts.lustre or {}) } })
    env.UnitClassBase = function()
        return opts.class or "MAGE"
    end
    dui.fake.addScope("UnitFrames", copy(opts.units) or units())
    dui.fake.addScope("Nameplates", copy(opts.plates) or plates())
    dui.fake.addScope("InfoPanel", copy(opts.panel) or { xp = { color = "accent", customGradient = stops() } })
    local function row(path, kind, default, more)
        local one = { path = path, type = kind, default = default }
        for key, value in pairs(more or {}) do
            one[key] = value
        end
        dui.fake.addRow("general", one)
        return one
    end
    local function still(get)
        return get("motion") == false
    end
    addPlace(dui, "general", "accent", "accentGradient", "classGradient", nil, { "custom", "gradient" })
    row("accentColor", "color", nil, {
        disabled = function(get)
            return get("accent") ~= "custom"
        end,
    })
    row("gradientBorder", "toggle", false, {
        disabled = function(get)
            return not string.find(get("accent"), "radient")
        end,
    })
    row("heavyBorder", "toggle", true)
    row("borderPx", "slider", 8, { min = 1, max = 16 })
    row("borderColor", "dropdown", "shell", { choices = { "shell", "class", "custom" } })
    local texture = row("barTexture", "dropdown", "daylight", { choices = { "daylight" } })
    local singles = {}
    for _, path in ipairs({
        "player.media.health",
        "player.media.power",
        "target.media.health",
        "target.media.power",
        "playerCastbar.media.bar",
    }) do
        singles[#singles + 1] =
            { path = path, type = "dropdown", default = "general", choices = { "general", "daylight" } }
        dui.fake.addRow("UnitFrames", singles[#singles])
    end
    local shell = row("shellStyle", "dropdown", "daylight", { choices = { "daylight" } })
    local motion = row("windowMotion", "dropdown", "glide", { choices = { "glide" }, disabled = still })
    local glow = row("buttonGlow", "dropdown", "circle", { choices = { "circle", "off" }, disabled = still })
    addPlace(
        dui,
        "UnitFrames",
        "colors.health",
        "colors.healthGradient",
        "classGradient",
        nil,
        { "custom", "gradient" }
    )
    addColor(dui, "UnitFrames", "colors.healthColor", "colors.health", nil, "custom")
    addPlace(dui, "UnitFrames", "colors.power", "colors.powerGradient", "type", nil, { "custom", "gradient" })
    addColor(dui, "UnitFrames", "colors.powerColor", "colors.power", nil, "custom")
    for _, id in ipairs(FRAMES) do
        for _, kind in ipairs({ "Health", "Power" }) do
            local mode = id .. ".color" .. kind
            addPlace(dui, "UnitFrames", mode, mode .. "Gradient", "global", nil, { "custom", "gradient", "accent" })
            addColor(dui, "UnitFrames", mode .. "Custom", mode, nil, "custom")
        end
    end
    addPlace(dui, "Nameplates", "healthColor", "healthGradient", "class", nil, { "custom" })
    addColor(dui, "Nameplates", "healthCustom", "healthColor", nil, "custom")
    addPlace(dui, "Nameplates", "friendly.healthColor", "friendly.healthGradient", "class", nil, { "custom" })
    addColor(dui, "Nameplates", "friendly.healthCustom", "friendly.healthColor", nil, "custom")
    addPlace(dui, "Nameplates", "powerColor", "powerGradient", "type", nil, { "custom" })
    addColor(dui, "Nameplates", "powerCustom", "powerColor", nil, "custom")
    addPlace(dui, "Nameplates", "castFill", "castGradient", "plain", nil, { "pair", "daylight" })
    addColor(dui, "Nameplates", "castColor", "castFill", nil, "plain")
    addPlace(
        dui,
        "UnitFrames",
        "casts.fill",
        { "casts.customGradient", "targetCasts.customGradient" },
        "pair",
        nil,
        { "plain", "daylight" }
    )
    for _, one in ipairs({ "casts", "targetCasts" }) do
        addColor(dui, "UnitFrames", one .. ".cast", "casts.fill", nil, "plain")
        addColor(dui, "UnitFrames", one .. ".channel", "casts.fill", nil, "plain")
        addColor(dui, "UnitFrames", one .. ".classColor", "casts.fill", false, "plain", "pair")
    end
    addPlace(dui, "InfoPanel", "xp.color", "xp.customGradient", "accent", "custom")
    if opts.before then
        opts.before(dui, session)
    end
    local ns = session:load("Lustre")
    -- What Lustre registered is in DaylightUI's menus.
    for _, pair in ipairs({
        { shell, dui.fake.shellStyles },
        { motion, dui.fake.windowMotions },
        { glow, dui.fake.glowStyles },
    }) do
        for key in pairs(pair[2]) do
            table.insert(pair[1].choices, key)
        end
    end
    for _, name in ipairs(env.LibStub("LibSharedMedia-3.0"):List("statusbar")) do
        table.insert(texture.choices, "lsm:" .. name)
        for _, one in ipairs(singles) do
            table.insert(one.choices, "lsm:" .. name)
        end
    end
    dui.fake.login()

    local it = { ns = ns, dui = dui, session = session, env = env }
    function it.get(scope, path)
        return dui.API.GetSetting(scope, path)
    end
    function it.values()
        local out = {}
        for _, rule in ipairs(ns.PresetRules.LIST) do
            local at, place = ns.PresetRules.Setting(rule), ns.PresetRules.Place(rule)
            if at and at.scope then
                out[rule.key] = it.get(at.scope, at.path)
            elseif at then
                out[at.key] = ns.Get(at.key)
                if out[at.key] == nil then
                    out[at.key] = at.absent
                end
                if type(out[at.key]) == "table" then -- a color, as the others below
                    out[at.key] = table.concat(out[at.key], ",")
                end
            else
                local function keep(path)
                    local value = it.get(place.scope, path)
                    out[place.scope .. ":" .. path] = type(value) == "table" and table.concat(value, ",") or value
                end
                keep(place.mode)
                if place.one then
                    keep(place.one)
                end
                for _, paths in pairs(place.more or {}) do
                    for _, path in ipairs(paths) do
                        keep(path)
                    end
                end
                for _, base in ipairs(it.get(place.scope, place.mode) ~= nil and place.stops or {}) do
                    local count = it.get(place.scope, base .. ".count")
                    out[place.scope .. ":" .. base .. ".count"] = count
                    for i = 1, count do
                        local color = it.get(place.scope, base .. ".c" .. i)
                        out[place.scope .. ":" .. base .. ".c" .. i] = table.concat(color, ",")
                    end
                end
            end
        end
        for _, path in ipairs({ "gradientBorder", "heavyBorder", "borderPx" }) do
            out["general:" .. path] = it.get("general", path)
        end
        return out
    end
    function it.use(id)
        local started = ns.Presets.Use((assert(ns.Presets.Find(id), "no look " .. id)))
        session:flush(200)
        return started
    end
    function it.undo()
        local started = ns.Presets.Undo()
        session:flush(200)
        return started
    end
    function it.reload(changes)
        local next = copy(opts)
        next.general = copy(dui.fake.general)
        next.lustre = copy(dui.fake.saved.Lustre)
        next.units = copy(dui.fake.modules.UnitFrames.db)
        next.panel = copy(dui.fake.modules.InfoPanel.db)
        next.plates = copy(dui.fake.modules.Nameplates.db)
        next.db = copy(env.LustrePresetsDB)
        for key, value in pairs(changes or {}) do
            next[key] = value
        end
        return P.boot(Harness, next)
    end
    return it
end

return P
