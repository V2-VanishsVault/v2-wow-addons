-- "Color of the example" on the Textures page (ADR-0116): the colors DaylightUI gives a health or a power bar, to
-- judge a texture and a 3D look in. It changes the example and the tiles, never a real bar, and only reads.
-- TexturePage.lua draws what Now() gives and puts Rows() on the page.
--
-- The colors are DaylightUI's own, asked at each drawing, so they follow the player's palette, softness and custom
-- reaction colors. Most come from internals: each is checked, and without it a V2 color stands in and the line beside
-- the example says so.
local _, ns = ...
if not ns.me or not ns.PageKit then
    return
end

local API, DUI, Tints, Kit = ns.API, ns.DUI, ns.Tints, ns.PageKit
local Style = type(DUI.Style) == "table" and DUI.Style or {}
local Example = {}
ns.ExampleColors = Example

local OWN = "own" -- the class of whoever plays, so another character sees its own
local HALF, LOW, DARK_FULL = 0.5, 0.2, 0.6 -- how full those bars are

-- The one a saved word stands for. A word we do not know counts as the default.
local function pick(list, key)
    local id, default = ns.Get(key), ns.Default(key)
    local other
    for _, one in ipairs(list) do
        if one.id == id then
            return one
        elseif one.id == default then
            other = one
        end
    end
    return other or list[1]
end

-- ---------------------------------------------------------------------------------------------
-- Asking DaylightUI
-- ---------------------------------------------------------------------------------------------

local function isColor(c)
    return type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number"
end

-- The color a function of DaylightUI's gives, or nil when it is gone, has an error or gives something else.
local function ask(home, name, ...)
    local fn = type(home) == "table" and home[name]
    if type(fn) ~= "function" then
        return nil
    end
    local ok, r, g, b = ns.Try(fn, ...)
    local color = { r, g, b }
    return ok and isColor(color) and color or nil
end

local function v2(family)
    return Tints.Stops("color:" .. family .. ":50")[1]
end

-- A picked color as a bar shows it, with DaylightUI's softness and brightness, and one color in place of a gradient
-- while its gradients are off.
local function onBar(stops)
    local out = {}
    for i, c in ipairs(stops) do
        out[i] = ask(Style, "Soften", c[1], c[2], c[3]) or c
    end
    return ns.Places.Flat() and { { Tints.At(out, 0.5) } } or out
end

-- ---------------------------------------------------------------------------------------------
-- Classes
-- ---------------------------------------------------------------------------------------------

local function word(value)
    return not issecretvalue(value) and type(value) == "string" and value ~= "" and value or nil
end

-- Every class that can be played on this client, with the client's own names: Blizzard's two lists (its
-- Blizzard_FrameXMLBase). Without them the classes are asked one by one, which may add one nobody can play.
-- GetNumClasses and GetClassInfo are not in the API docs, but Blizzard's own code calls them. GetClassInfo
-- may count classes where the other one takes an id, so both are asked.
local known
local function clientClasses()
    if known then
        return known
    end
    local list, seen = {}, {}
    local function add(name, file)
        name, file = word(name), word(file)
        if name and file and not seen[file] then
            seen[file] = true
            list[#list + 1] = { id = file, file = file, label = name }
        end
    end
    local names = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE or {}
    for _, file in ipairs(type(CLASS_SORT_ORDER) == "table" and CLASS_SORT_ORDER or {}) do
        add(names[file], file)
    end
    local count = #list == 0 and type(GetNumClasses) == "function" and GetNumClasses() or 0
    for i = 1, count do
        if type(C_CreatureInfo) == "table" and type(C_CreatureInfo.GetClassInfo) == "function" then
            local ok, info = ns.Try(C_CreatureInfo.GetClassInfo, i)
            if ok and type(info) == "table" then
                add(info.className, info.classFile)
            end
        end
        if type(GetClassInfo) == "function" then
            local ok, name, file = ns.Try(GetClassInfo, i)
            if ok then
                add(name, file)
            end
        end
    end
    known = #list > 0 and list or nil
    return list
end

local function ownClass()
    local name, file = UnitClass("player")
    name, file = word(name), word(file)
    return name and file and { id = OWN, file = file, label = name } or nil
end

-- The menu: the player's own class first.
local function classes()
    local own = ownClass()
    local list = { own }
    for _, class in ipairs(clientClasses()) do
        if not own or class.file ~= own.file then
            list[#list + 1] = class
        end
    end
    return list
end

local function class()
    return pick(classes(), "previewClass")
end

local function hasClass(file)
    for _, one in ipairs(classes()) do
        if one.file == file then
            return true
        end
    end
    return false
end

-- A class's color, from DaylightUI's API. Gray when no class can be read, as DaylightUI does it.
local function classColor(one)
    local color = one and ask(API, "ClassColor", one.file)
    return color or v2("gray"), color ~= nil
end

-- ---------------------------------------------------------------------------------------------
-- The choices
-- ---------------------------------------------------------------------------------------------

local families, steps, gradients = {}, {}, {}
for i, family in ipairs(ns.Palette.families) do
    families[i] = { id = family.name, label = family.label }
end
for i, step in ipairs(Tints.STEPS) do
    steps[i] = { id = step, label = step }
end
for i, gradient in ipairs(ns.GradientData.gradients) do
    gradients[i] = { id = gradient.key, label = gradient.name }
end

-- Several bars: list = { name, the color DaylightUI gave or nil, the V2 family that stands in, how full }.
local function several(list)
    local bars, all = {}, true
    for i, one in ipairs(list) do
        all = all and one[2] ~= nil
        bars[i] = { name = one[1], stops = { one[2] or v2(one[3]) }, fill = one[4] }
    end
    return bars, all
end

local function reaction(number)
    -- The unit frames' own answer has the player's NPC colors.
    return ask(ns.Internal("UnitFrames", "UF"), "ReactionColor", number) or ask(Style, "ReactionColor", number)
end

-- True while DaylightUI lays its gradients from the bottom to the top (Look, Gradients). The accent and the Daylight
-- gradient always run from left to right.
local function upward()
    return API.GetSetting("general", "gradients.orientation") == "VERTICAL"
end

-- The Daylight gradient, and whether it is DaylightUI's own.
local function daylight()
    local sweep = Style.SWEEP
    local whole = type(sweep) == "table" and #sweep >= 2
    for _, color in ipairs(whole and sweep or {}) do
        whole = whole and isColor(color)
    end
    return whole and sweep or { v2("azure"), v2("purple"), v2("pink"), v2("pumpkin") }, whole
end

-- What the empty part keeps of a color, or the player's own color for it.
local function dim(color)
    local own = API.GetSetting("UnitFrames", "colors.backColor")
    if API.GetSetting("UnitFrames", "colors.backMode") == "custom" and isColor(own) then
        return own
    end
    local k = API.GetSetting("UnitFrames", "colors.backBrightness")
    k = type(k) == "number" and k or 0.3
    return { color[1] * k, color[2] * k, color[3] * k }
end

-- id is saved, label is DaylightUI's word for it in its color menus. get() gives the bars and whether all their
-- colors are DaylightUI's; more() what the title says besides, short the label when it is too long there; gradient =
-- it shows one color while DaylightUI's gradients are off.
local CHOICES = {
    {
        id = "accent",
        label = "Accent color",
        get = function()
            local stops = Tints.Accent()
            -- For the Daylight gradient DaylightUI names two ends, for borders. A bar has all of it.
            if #stops == 2 and API.GetSetting("general", "accent") == "gradient" then
                local sweep, whole = daylight()
                return { { stops = sweep } }, whole
            end
            return { { stops = stops } }, true
        end,
    },
    {
        id = "daylight",
        label = "Daylight gradient",
        gradient = true,
        get = function()
            if ns.Places.Flat() then
                local color = ask(Style, "FlatSweep")
                return { { stops = { color or v2("purple") } } }, color ~= nil
            end
            local sweep, whole = daylight()
            return { { stops = sweep } }, whole
        end,
    },
    {
        id = "class",
        label = "Class color",
        class = true,
        get = function()
            local color, real = classColor(class())
            return { { stops = { color } } }, real
        end,
    },
    {
        id = "classGradient",
        label = "Class gradient",
        class = true,
        gradient = true,
        get = function()
            local one = class()
            local pair = one and Tints.ClassPair(one.file)
            return { { stops = pair or { (classColor(one)) }, vertical = upward() } }, pair ~= nil and #pair > 1
        end,
    },
    {
        id = "reaction",
        label = "Reaction",
        get = function()
            return several({
                { "friendly", reaction(5), "forest" },
                { "neutral", reaction(4), "gold" },
                { "hostile", reaction(2), "crimson" },
            })
        end,
    },
    {
        id = "health",
        label = "By health (green to red)",
        short = "By health",
        get = function()
            local bars, all = several({
                { "full", ask(DUI.Health, "GradientAt", 1), "forest", 1 },
                { "half", ask(DUI.Health, "GradientAt", HALF), "gold", HALF },
                { "low", ask(DUI.Health, "GradientAt", LOW), "crimson", LOW },
            })
            -- The empty part comes from gray in this mode, whatever the health.
            local back = dim(ask(Style, "Neutral") or v2("gray"))
            for _, bar in ipairs(bars) do
                bar.back = back
            end
            return bars, all
        end,
    },
    {
        id = "power",
        label = "By power type",
        get = function()
            local list = {
                { "mana", ask(Style, "PowerColor", "MANA"), "royal" },
                { "rage", ask(Style, "PowerColor", "RAGE"), "crimson" },
                { "energy", ask(Style, "PowerColor", "ENERGY"), "gold" },
            }
            if hasClass("HUNTER") then
                list[4] = { "focus (a hunter's pet)", ask(Style, "PowerColor", "FOCUS"), "pumpkin" }
            end
            return several(list)
        end,
    },
    {
        id = "color",
        label = "One color",
        more = function()
            return pick(families, "previewFamily").label .. " " .. pick(steps, "previewStep").label
        end,
        get = function()
            local family, step = pick(families, "previewFamily").id, pick(steps, "previewStep").id
            return { { stops = onBar(Tints.Stops("color:" .. family .. ":" .. step)) } }, true
        end,
    },
    {
        id = "gradient",
        label = "V2 gradient",
        gradient = true,
        more = function()
            return pick(gradients, "previewGradient").label
        end,
        get = function()
            local stops = onBar(Tints.Stops("gradient:" .. pick(gradients, "previewGradient").id))
            return { { stops = stops, vertical = upward() } }, true
        end,
    },
    {
        id = "dark",
        label = "Dark (missing health colored)",
        short = "Dark",
        get = function()
            local UF = ns.Internal("UnitFrames", "UF")
            local fill = UF and UF.DARK_FILL
            local back, real = classColor(ownClass())
            local near = isColor(fill)
            return { { stops = { near and fill or { 0.1, 0.1, 0.1 } }, fill = DARK_FULL, back = back } }, near and real
        end,
    },
}

local function choice()
    return pick(CHOICES, "previewColor")
end

--- What the example shows: its bars, the color's name for the title, and a sentence or two for the line under it, ""
--- when there is nothing to add. A bar: { stops, fill = how full (nil: all of it), back = the color of the empty part,
--- vertical = its gradient runs up (full bars only) }.
function Example.Now()
    local one = choice()
    local bars, real = one.get()
    local more = one.class and class() or nil
    more = more and more.label or one.more and one.more()
    local words = ""
    if #bars > 1 then
        local names = {}
        for i, bar in ipairs(bars) do
            names[i] = bar.name
        end
        words = " In order: " .. table.concat(names, ", ") .. "."
    end
    if one.gradient and ns.Places.Flat() then
        words = words .. " Gradients are off in DaylightUI, so you see one color."
    end
    if not real then
        words = words .. " DaylightUI did not give all of these colors, so your bars may look different."
    end
    return { bars = bars, title = (one.short or one.label) .. (more and ", " .. more or ""), words = words }
end

-- ---------------------------------------------------------------------------------------------
-- The rows
-- ---------------------------------------------------------------------------------------------

local function named(list)
    local out = {}
    for i, one in ipairs(list) do
        out[i] = one.label
    end
    return table.concat(out, " ")
end

--- The menus: the color, then those that only some of its choices have. words = what finds them in the search.
function Example.Rows(words)
    local function menu(label, key, list, search, shows)
        return Kit.MenuRow({
            label = label,
            search = words .. " preview show color " .. search,
            choices = type(list) == "function" and list or function()
                return list
            end,
            current = function()
                return pick(type(list) == "function" and list() or list, key)
            end,
            choose = function(id)
                ns.Set(key, id)
                API.RefreshOptions()
            end,
            nothing = "No class can be read",
            hidden = shows and function()
                return not shows(choice())
            end,
        })
    end
    local function only(id)
        return function(one)
            return one.id == id
        end
    end
    return {
        menu(
            "Color of the example",
            "previewColor",
            CHOICES,
            "friendly neutral hostile mana rage energy focus " .. named(CHOICES)
        ),
        menu("Class of the example", "previewClass", classes, "class gradient", function(one)
            return one.class == true
        end),
        menu("V2 color of the example", "previewFamily", families, "V2 palette " .. named(families), only("color")),
        menu("Shade of the example", "previewStep", steps, "V2 shade dark light", only("color")),
        menu("V2 gradient of the example", "previewGradient", gradients, "V2 " .. named(gradients), only("gradient")),
    }
end
