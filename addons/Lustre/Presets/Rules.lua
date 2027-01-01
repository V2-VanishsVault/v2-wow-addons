-- What a whole look may hold (docs/plan/presets.md): the one list of its settings. Using, comparing, saving and
-- bringing in a look all go through it, so a setting that is not here can never be written.
--
--   Rules.PARTS               { id, label, desc } for each part of a look, in the page's order
--   Rules.LIST                the settings, in the order they are written: our own, then DaylightUI's, Shell style last
--     key                     its name in a look: one of our settings, "general:<path>" or "place:<id>" (DaylightUI's)
--     part, words             the part it belongs to, and what the page calls it
--     fault                   the field of ns that is set when what draws it stopped after an error
--     always                  saved with its value also when that is the default
--     keeps                   a look without it leaves it alone: "own" = only a look of the player's, "all" = ours too
--     bar                     for a texture of a single frame: its kind of bar, finishFor.<bar>
--     bars                    the color of health or power: one of our looks sets it only with presets.readyBars
--   Rules.Find(key)
--   Rules.Setting(rule)       { key, absent } or { scope, path }: where it is saved. nil for a place, and for a circle
--                             while the class is not known
--   Rules.Place(rule)         its entry of GradientPlaces.lua, or nil
--   Rules.Wanted(rule, value) what is saved for a value of a look; nil stands for the default
--   Rules.Holds(rule, value)  whether it is so now
--   Rules.Same(rule, a, b)    whether two values mean the same, and Rules.Hidden(rule) whether it cannot be read now
--   Rules.Leaves(rule, look)  whether this look leaves it as it is
--   Rules.Now(rule)           its value now as a look has it, or nil for the default (but see always)
--   Rules.Normal(rule)        DaylightUI's default of one of its settings
--   Rules.Check(rule, value)  the value, cleaned, or nil when it is none
--   Rules.Clean(set)          a clean copy, the keys that were left out, and how many
--
-- A later Lustre can add a key: a look without it stands for its default, or the key gets keeps. A key keeps its name
-- and meaning once shipped. What is left out on purpose, and why, is a list in tests/Lustre/presets_rules_spec.lua: a
-- new setting of Lustre has to be here or there.
local _, ns = ...
if not ns.me or not ns.Places then
    return
end

local API, Tints, Places = ns.API, ns.Tints, ns.Places
local Rules = { LIST = {} }
ns.PresetRules = Rules

Rules.PARTS = {
    { id = "colors", label = "Colors", desc = "The accent color, and all that follows it" },
    { id = "casts", label = "Cast and experience bars", desc = "Colors, look by school, spell icon" },
    { id = "health", label = "Health bars", desc = "Their color" },
    { id = "power", label = "Power bars", desc = "Their color" },
    { id = "texture", label = "Bar texture", desc = "With its 3D look" },
    { id = "borders", label = "Borders", desc = "Style, metal, gems, glow and shine" },
    { id = "portraits", label = "Portraits", desc = "Ring, circle and dragons" },
    { id = "cursor", label = "Cursor", desc = "What moves around the pointer" },
    { id = "arrows", label = "Arrows and Info Bar", desc = "Their look" },
    { id = "banners", label = "Banners and scenes", desc = "Their style" },
    {
        id = "tooltips",
        label = "Tooltips",
        desc = "Lustre's look on them: pictures, portraits, dragon, bars, corners, colors",
    },
    { id = "windows", label = "Windows and buttons", desc = "How they move and glow" },
}

local byKey = {}
local MOST_TEXT = 80 -- letters in a word of a look

-- ---------------------------------------------------------------------------------------------
-- Checks: each gives the value, or nil
-- ---------------------------------------------------------------------------------------------

local function word(value)
    return type(value) == "string" and #value > 0 and #value <= MOST_TEXT and not string.find(value, "%c") and value
        or nil
end

local function flag(value)
    if type(value) == "boolean" then
        return value
    end
end

-- One of the ids of a list, or one of some more words. list() is asked each time: its file may not have loaded.
local function among(list, ...)
    local more = { ... }
    return function(value)
        for _, one in ipairs(more) do
            if one == value then
                return value
            end
        end
        for _, one in ipairs(word(value) and list() or {}) do
            if one.id == value then
                return value
            end
        end
    end
end

-- A word Tints.lua reads, or one of some more.
local function color(...)
    local more = { ... }
    return function(value)
        if not word(value) then
            return nil
        end
        local plain = Tints.Split(value)
        for _, one in ipairs(more) do
            if one == plain then
                return value
            end
        end
        return Tints.Stops(value) and value or nil
    end
end

local function circleColor(value)
    local key = word(value) and string.match((Tints.Split(value)), "^circle:(.+)$")
    for _, gradient in ipairs(key and ns.Circles and ns.Circles.GRADIENTS or {}) do
        if gradient.key == key then
            return value
        end
    end
    return color("design")(value)
end

local function metal(value)
    return word(value) and ns.Metal and ns.Metal.ready and ns.Metal.Known(value) == value and value or nil
end

local function between(least, most)
    return function(value)
        -- NaN is not between anything.
        return type(value) == "number" and value >= least and value <= most and value or nil
    end
end

-- Three numbers from 0 to 1, as a new table.
local function rgb(value)
    if type(value) ~= "table" then
        return nil
    end
    local out = {}
    for i = 1, 3 do
        out[i] = between(0, 1)(value[i])
        if not out[i] then
            return nil
        end
    end
    return out
end

local gradients = {}
for _, gradient in ipairs(ns.GradientData.gradients) do
    gradients[gradient.key] = gradient
end

-- A number of a slider. Its steps add up to a hair more or less than its ends.
local function slider(least, most)
    local near = between(least - 0.001, most + 0.001)
    return function(value)
        return near(value) and math.max(least, math.min(most, value))
    end
end

-- Two to five colors, as a new table.
local function colorList(value)
    local count = type(value) == "table" and #value or 0
    if count < 2 or count > 5 then
        return nil
    end
    local out = {}
    for i = 1, count do
        out[i] = rgb(value[i])
        if not out[i] then
            return nil
        end
    end
    return out
end

-- { gradient = key, invert } or { mode, stops (and stops2) or color, more }. entry = its place, which says what more
-- may hold.
local function placeValue(value, entry)
    if type(value) ~= "table" then
        return nil
    elseif value.gradient ~= nil then
        return gradients[value.gradient]
                and (value.invert == nil or type(value.invert) == "boolean")
                and { gradient = value.gradient, invert = value.invert or nil }
            or nil
    end
    local mode = word(value.mode)
    if not mode or not string.find(mode, "^[%w_:%.%- ]+$") then
        return nil
    end
    local out = { mode = mode }
    if value.stops ~= nil then
        out.stops = colorList(value.stops)
        out.stops2 = value.stops2 ~= nil and colorList(value.stops2) or nil
        if not out.stops or value.stops2 ~= nil and not out.stops2 then
            return nil
        end
    elseif value.color ~= nil then
        out.color = rgb(value.color)
        if not out.color then
            return nil
        end
    end
    if value.more ~= nil then
        if type(value.more) ~= "table" then
            return nil
        end
        for _, path in ipairs(entry and entry.more and entry.more[mode] or {}) do
            local one = value.more[path]
            if one ~= nil then
                out.more = out.more or {}
                -- A switch or a color, by its name: "casts.classColor" is the only kind of switch there.
                if string.find(path, "classColor$") then
                    out.more[path] = flag(one)
                else
                    out.more[path] = rgb(one)
                end
                if out.more[path] == nil then
                    return nil
                end
            end
        end
    end
    return out
end

local function circle(value)
    if value == "none" or value == "class" then
        return value
    end
    for _, design in ipairs(word(value) and ns.Circles and ns.Circles.STYLES or {}) do
        if design.id == value then
            return value
        end
    end
    return word(value) and ns.Packs and ns.Packs.Known("circles", value) and value or nil
end

-- ---------------------------------------------------------------------------------------------
-- The list
-- ---------------------------------------------------------------------------------------------

local function add(part, key, words, check, more)
    local rule = { part = part, key = key, words = words, check = check }
    for name, value in pairs(more or {}) do
        rule[name] = value
    end
    Rules.LIST[#Rules.LIST + 1], byKey[key] = rule, rule
end

local function styles(list, ...)
    return among(function()
        return list().STYLES
    end, ...)
end
local function looks(list, ...)
    return among(function()
        return list().LOOKS
    end, ...)
end
-- A module of ours, or an empty one when its file did not load.
local function ours(name)
    return function()
        return ns[name] or {}
    end
end
local function art(name)
    return among(function()
        return ns.ArrowArt and ns.ArrowArt[name] or {}
    end)
end
-- A metal or a gem of an arrow. It may also be any color word.
local function material(name)
    return function(value)
        for _, one in ipairs(word(value) and ns.ArrowArt and ns.ArrowArt[name] or {}) do
            if one.word == value then
                return value
            end
        end
        return color()(value)
    end
end

local FINISH = { fault = "finishError" }
local function finishes()
    return ns.Finishes and ns.Finishes.FINISHES or {}
end
add("texture", "finish", "3D look", among(finishes, "none"), FINISH)
for _, kind in ipairs({
    "health",
    "power",
    "group",
    "cast",
    "plate",
    "points",
    "swing",
    "cooldown",
    "xp",
    "meter",
    "quest",
    "tooltip",
}) do
    add("texture", "finishFor." .. kind, "3D look", among(finishes, "none", "same"), FINISH)
end

add("texture", "finishStrength", "3D look", between(0.2, 1), FINISH)

local BORDER, BUFFS = { fault = "bordersError" }, { fault = "auraBordersError" }
-- What a border has besides its style. keyOf(name) = where that is saved: for all borders, or for one place.
local function border(keyOf, drawn)
    local function one(name, words, check)
        add("borders", keyOf(name), words, check, drawn)
    end
    one("Color", "Border color", color())
    one("Gems", "Border gems", color("border"))
    one("Metal", "Border metal", metal)
    one(
        "Finish",
        "Border finish",
        among(function()
            return ns.Metal and ns.Metal.ColorFinishes() or {}
        end, "none")
    )
    one("Glow", "Border glow", among(function() end, "off", "soft", "neon"))
    one(
        "Shine",
        "Border shine",
        among(function()
            return ns.Shine and ns.Shine.Choices() or {}
        end, "off")
    )
    one("Width", "Border width", between(0.25, 2))
end
border(function(name)
    return "border" .. name
end, BORDER)
for _, place in ipairs({ "window", "frame", "plate", "small", "addon", "minimap", "action", "dayarc", "buff" }) do
    local drawn = place == "buff" and BUFFS or BORDER -- (AuraBorders.lua draws those of buffs alone)
    add(
        "borders",
        "borderFor." .. place .. ".style",
        "Border style",
        styles(ours("Borders"), "same", "daylight"),
        drawn
    )
    border(function(name)
        return "borderFor." .. place .. "." .. string.lower(name)
    end, drawn)
end

local RING, DRAGON, CIRCLE = { fault = "ringsError" }, { fault = "ornamentsError" }, { fault = "circlesError" }
add("portraits", "ring", "Ring", styles(ours("PortraitRings"), "none"), RING)
add("portraits", "ringColor", "Ring", color(), RING)
add("portraits", "ringMetal", "Ring", metal, RING)
add("portraits", "studs", "Ring", among(function() end, "steel", "gold", "iron", "tint"), RING)
add("portraits", "studsColor", "Ring", color(), RING)
for _, rank in ipairs({ { "elite", "Elite dragon" }, { "rare", "Rare dragon" }, { "own", "Your own dragon" } }) do
    add("portraits", rank[1] .. "Art", rank[2], styles(ours("Ornaments"), "dragon"), DRAGON)
    add("portraits", rank[1] .. "Color", rank[2], color("daylight"), DRAGON)
    add("portraits", rank[1] .. "Look", rank[2], looks(ours("Ornaments")), DRAGON)
    add("portraits", rank[1] .. "Metal", rank[2], metal, DRAGON)
end
add("portraits", "circle", "Circle", circle, { fault = "circlesError", saved = "design", absent = "none" })
add("portraits", "circleGradient", "Circle", circleColor, CIRCLE)
byKey.circleGradient.saved, byKey.circleGradient.absent = "gradient", "design"
add("portraits", "circles.sparks", "Circle", among(function() end, "none", "few", "more"), CIRCLE)
add(
    "portraits",
    "portraitPop",
    "3D portraits",
    among(function()
        return ns.PortraitPop and ns.PortraitPop.SIZES or {}
    end, "off"),
    { fault = "popError" }
)
add("portraits", "portraitLast", "Portrait", among(function() end, "", "ring", "own", "circle"))
-- Ring, image and circle together. Only the player's own looks name it: ours are right with both.
add("portraits", "stackLooks", "Stack looks", flag, { always = true, keeps = "all" })

local CURSOR = { fault = "cursorError" }
for _, one in ipairs({ { "around", "CursorAround" }, { "trail", "CursorTrail" } }) do
    add("cursor", "cursor." .. one[1] .. ".on", "Cursor", flag, CURSOR)
    add("cursor", "cursor." .. one[1] .. ".look", "Cursor", looks(ours(one[2])), CURSOR)
    add("cursor", "cursor." .. one[1] .. ".color", "Cursor", color("class"), CURSOR)
end

add("arrows", "arrows.all.set", "Arrows", art("SETS"))
add("arrows", "arrows.all.shape", "Arrows", art("SHAPES"))
add("arrows", "arrows.all.metal", "Arrows", material("METALS"))
add("arrows", "arrows.all.gem", "Arrows", material("GEMS"))
add("arrows", "arrows.all.view", "Arrows", art("VIEWS"))
for i = 1, 4 do
    add("arrows", "infoBar.bars.b" .. i .. ".look", "Info Bar", looks(ours("InfoBar")), { fault = "infoBarError" })
end

local BANNER, FLIGHT = { fault = "bannersError" }, { fault = "flightsError" }
local EARNED = { fault = "achievementsError" } -- wholly ours, with a guard of its own
for _, kind in ipairs({ "level", "zone", "rep", "achievement" }) do
    local o = kind == "achievement" and EARNED or BANNER
    local function banners()
        return ns.BannerStyles and ns.BannerStyles.LIST or {}
    end
    add("banners", "banners." .. kind .. ".style", "Banners", among(banners, "daylight"), o)
    add("banners", "banners." .. kind .. ".color", "Banners", color("class"), o)
end
add("banners", "scenes.look", "Scenes", looks(ours("Scenes")), { fault = "scenesError" })
add("banners", "flights.look", "Flights", among(function() end, "daylight", "standard", "large", "small"), FLIGHT)
add("banners", "flights.color", "Flights", color("class"), FLIGHT)
add(
    "banners",
    "banners.arrival.style",
    "Flights",
    among(function()
        return ns.FlightCard and ns.FlightCard.LIST or {}
    end, "daylight"),
    { fault = "arrivalError" }
)
add("banners", "banners.arrival.color", "Flights", color("class"), { fault = "arrivalError" })

-- The spell icon and the look by school of your own cast bar. Whether there is an icon at all stays the player's.
local CAST, SCHOOL = { fault = "castBarError" }, { fault = "castSchoolError" }
add("casts", "castBar.iconSize", "Spell icon", between(1, 2), CAST)
add("casts", "castBar.iconShape", "Spell icon", among(function() end, "square", "round"), CAST)
add("casts", "castBar.iconBorder", "Spell icon", among(function() end, "auto", "on", "off"), CAST)
add("casts", "castSchool.on", "Look by school", flag, SCHOOL)
add("casts", "castSchool.amount", "Look by school", between(0.4, 1), SCHOOL)
add("casts", "castSchool.fel", "Look by school", flag, SCHOOL)
for _, school in ipairs({ "fire", "frost", "arcane", "shadow", "holy", "nature", "physical" }) do
    add("casts", "castSchool." .. school .. ".color", "Look by school", color("school"), SCHOOL)
    add("casts", "castSchool." .. school .. ".art", "Look by school", flag, SCHOOL)
end

-- Lustre's look on tooltips, all of it. An own look always holds it; one without it is from before it was saved, and
-- leaves tooltips alone. So do ours, but for Plain DaylightUI. DaylightUI's own tooltip settings are not in a look.
local function tooltips(fault, list)
    for _, one in ipairs(list) do
        add("tooltips", "tooltips." .. one[1], "Tooltips", one[2], { fault = fault, always = true, keeps = "all" })
    end
end
local function oneOf(...)
    return among(function() end, ...)
end
tooltips("tooltipsError", { { "on", flag } })
tooltips("tooltipPictureError", {
    { "opacity", slider(0, 1) },
    { "pictureSize", slider(0.6, 1.4) },
    { "picture", flag },
    { "playerPicture", oneOf("class", "face") },
    { "color", oneOf("class", "accent", "own") },
    { "creaturePicture", oneOf("ranks", "all", "none") },
    { "icon", flag },
    { "quest", flag },
})
tooltips("tooltipPortraitsError", {
    { "playerCorner", oneOf("icon", "face", "model") },
    { "creatureCorner", oneOf("face", "model") },
    { "objects", flag },
    { "cornerSize", slider(1, 2) },
    { "dragon", flag },
    { "dragonSize", slider(0.6, 1.5) },
})
tooltips("tooltipBarsError", { { "bars", flag }, { "barSize", slider(1, 3) } })
tooltips("tooltipCardError", {
    { "corners", slider(0, 24) },
    { "topLine", flag },
    { "nameColor", oneOf("daylight", "class", "accent", "own") },
    { "nameTint", rgb },
    { "nameCaps", flag },
    { "labelColor", oneOf("daylight", "accent", "own") },
    { "labelTint", rgb },
    { "valueColor", oneOf("daylight", "accent", "own") },
    { "valueTint", rgb },
    { "smallColor", oneOf("daylight", "accent", "own") },
    { "smallTint", rgb },
})

-- DaylightUI's. Whether it has such a choice is asked when a look is used (Presets.lua). normal = its default, for when
-- it does not tell.
local function theirs(part, path, words, normal, check)
    add(part, "general:" .. path, words, check or word, { scope = "general", path = path, normal = normal })
end
theirs("texture", "barTexture", "Bar texture", "daylight")
-- A bar of a single frame can have a texture of its own, which goes before the one above. Only the fill: what lies
-- behind it is not in a look, for all bars neither. The ready looks put each back to "general", or theirs would not be
-- seen; a look of the player's from before these were saved leaves them alone. speaks: the 3D look in the name of this
-- texture stands for its kind of bar, while that kind has none of its own.
Rules.SINGLE = {}
local function single(path, kind, speaks)
    local key = "UnitFrames:" .. path
    add("texture", key, "Bar texture of single frames", word, {
        scope = "UnitFrames",
        path = path,
        normal = "general",
        always = true,
        keeps = "own",
        bar = kind,
        light = speaks and "finishFor." .. kind or nil,
    })
    Rules.SINGLE[#Rules.SINGLE + 1] = byKey[key]
end
local BARS = { "player", "personal", "target", "targettarget", "focus", "pet", "party", "partyPet", "raid" }
for _, frame in ipairs(BARS) do
    local group = frame == "party"
    single(frame .. ".media.health", group and "group" or "health", group or frame == "player")
    single(frame .. ".media.power", "power", frame == "player")
end
for _, frame in ipairs({ "player", "target", "focus", "party" }) do
    single(frame .. "Castbar.media.bar", "cast", frame == "player")
end
-- The places of bars are fixed, so each is looked up once.
local function placeOf(rule)
    rule.entry = rule.entry or Places.Find(rule.place)
    return rule.entry
end
local function place(part, id, words, normal, more)
    local key = "place:" .. id
    local function check(value)
        return placeValue(value, placeOf(byKey[key]))
    end
    add(part, key, words, check, { place = id, normal = normal, fault = "gradientsError" })
    for name, value in pairs(more or {}) do
        byKey[key][name] = value
    end
end
place("colors", "accent", "Accent color", "classGradient")
place("casts", "UnitFrames:casts.fill", "Cast bars", "pair", { always = true })
place("casts", "Nameplates:castFill", "Nameplate cast bars", "plain", { always = true, keeps = "all" })
place("casts", "InfoPanel:xp.color", "Experience bar", "accent")
-- The bars of health and power. Looks were saved without them once, and ours never name a frame.
local SHARED, ALONE = { always = true, bars = true, keeps = "own" }, { always = true, bars = true, keeps = "all" }
place("health", Places.SHARED_HEALTH, "Health bars", "classGradient", SHARED)
place("power", Places.SHARED_POWER, "Power bars", "type", SHARED)
for _, frame in ipairs(Places.FRAMES) do
    local normal = frame[1] == "personal" and "player" or "global"
    place("health", "UnitFrames:" .. frame[1] .. ".colorHealth", frame[2] .. " health", normal, ALONE)
    place("power", "UnitFrames:" .. frame[1] .. ".colorPower", frame[2] .. " power", normal, ALONE)
end
place("health", "Nameplates:healthColor", "Nameplate health", "class", ALONE)
place("health", "Nameplates:friendly.healthColor", "Friendly nameplate health", "class", ALONE)
place("power", "Nameplates:powerColor", "Nameplate power", "type", ALONE)
theirs("windows", "windowMotion", "Window motion", "glide")
theirs("windows", "buttonGlow", "Button glow", "circle")
theirs("borders", "borderColor", "DaylightUI's border color", "shell")
theirs("borders", "shellStyle", "Border style", "daylight")

-- ---------------------------------------------------------------------------------------------
-- Reading
-- ---------------------------------------------------------------------------------------------

function Rules.Find(key)
    return byKey[key]
end

function Rules.Setting(rule)
    if rule.scope then
        return { scope = rule.scope, path = rule.path }
    elseif rule.place then
        return nil
    elseif rule.saved then
        local class = ns.Circles and ns.Circles.OwnClass()
        return class and { key = "circles." .. ns.Circles.ClassName(class) .. "." .. rule.saved, absent = rule.absent }
            or nil
    end
    return { key = rule.key, absent = ns.Default(rule.key) }
end

function Rules.Place(rule)
    return rule.place and placeOf(rule) or nil
end

-- DaylightUI's default of a setting, asked once: a later DaylightUI may have another.
local normals = {}
local function normal(rule)
    if normals[rule.key] == nil then
        local entry = Rules.Place(rule)
        local scope, path = rule.scope or entry and entry.scope, rule.path or entry and entry.mode
        local ok, value
        if type(API.GetDefault) == "function" and scope then
            ok, value = ns.Try(API.GetDefault, scope, path)
        end
        if not ok or value == nil then
            return rule.normal -- its module may be off now and on later
        end
        normals[rule.key] = value
    end
    return normals[rule.key]
end
Rules.Normal = normal

-- The value of a place for GradientPlaces.lua, with the gradient itself.
local function full(value)
    return value and value.gradient and { gradient = gradients[value.gradient], invert = value.invert } or value
end

-- The circle a class gets with "class": its first. No pack has a part in it.
local function classCircle()
    local class = ns.Circles and ns.Circles.OwnClass()
    local first = class and ns.Circles.StylesFor(class)[1]
    return first and first.id or "none"
end

-- A color is a table: what is written must not be the one of the look, nor that of the defaults.
local function apart(value)
    return type(value) == "table" and { value[1], value[2], value[3] } or value
end

function Rules.Wanted(rule, value)
    if rule.place then
        return full(value)
    elseif rule.scope then
        return value
    elseif value == nil then
        if rule.saved then
            return rule.absent
        end
        return apart(ns.Default(rule.key))
    elseif rule.key == "circle" and value == "class" then
        return classCircle()
    end
    return apart(value)
end

local function read(at)
    if at.scope then
        return API.GetSetting(at.scope, at.path)
    end
    local value = ns.Get(at.key)
    if value == nil then
        value = at.absent
    end
    return value
end

local equal
function equal(a, b)
    if type(a) == "number" and type(b) == "number" then
        return math.abs(a - b) < 0.001
    elseif type(a) == "table" and type(b) == "table" then -- a color
        return equal(a[1], b[1]) and equal(a[2], b[2]) and equal(a[3], b[3])
    end
    return a == b
end

--- Whether its setting cannot be read: that part of DaylightUI is off, or it has no such frame.
function Rules.Hidden(rule)
    local entry = Rules.Place(rule)
    local scope, path = rule.scope or entry and entry.scope, rule.path or entry and entry.mode
    return scope ~= nil and API.GetSetting(scope, path) == nil
end

--- Whether two values of a look mean the same. Not for a place.
function Rules.Same(rule, a, b)
    local function meant(value)
        if value == nil and rule.scope then
            return normal(rule)
        end
        return Rules.Wanted(rule, value)
    end
    return equal(meant(a), meant(b))
end

function Rules.Holds(rule, value)
    local entry = Rules.Place(rule)
    if entry then
        return Places.Holds(entry, full(value), normal(rule))
    end
    local at = Rules.Setting(rule)
    if not at then
        return true
    elseif rule.normal == "general" and read(at) == nil then
        return value == nil or value == rule.normal -- there is no such frame now, so it has no texture of its own
    elseif at.scope and value == nil then
        return equal(read(at), normal(rule))
    end
    return equal(read(at), Rules.Wanted(rule, value))
end

function Rules.Leaves(rule, look)
    if rule.bars and not look.own and ns.Get("presets.readyBars") ~= true then
        return true
    end
    return look.set[rule.key] == nil and (rule.keeps == "all" or rule.keeps == "own" and look.own == true)
end

function Rules.Now(rule)
    local at, entry = Rules.Setting(rule), Rules.Place(rule)
    if not rule.always and Rules.Holds(rule, nil) then
        return nil
    elseif entry then
        local now = Places.Now(entry)
        if now.gradient then
            now.gradient = now.gradient.key
        end
        return now
    elseif not at then
        return nil
    end
    local value = read(at)
    if rule.key == "circle" and value == classCircle() then
        return "class"
    end
    return value
end

function Rules.Check(rule, value)
    if issecretvalue(value) then
        return nil
    end
    return rule.check(value)
end

function Rules.Clean(set)
    local out, gone, count = {}, {}, 0
    for key, value in pairs(type(set) == "table" and set or {}) do
        local rule = byKey[key]
        local clean
        if rule then
            clean = Rules.Check(rule, value)
        end
        if clean ~= nil then
            out[key] = clean
        else
            gone[key], count = true, count + 1
        end
    end
    return out, gone, count
end
