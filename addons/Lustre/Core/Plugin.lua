-- Registers Lustre with DaylightUI and sets the fields the other files share
-- (docs/plan/lustre.md). Without a DaylightUI we know, it sets nothing and stays quiet:
-- every later file checks ns.me first.
local ADDON, ns = ...

local MODULE = "Lustre"
local MAJOR, MINOR = 1, 32

local DUI = DaylightUI
local API = type(DUI) == "table" and DUI.API
if type(API) ~= "table" or API.major ~= MAJOR or type(API.minor) ~= "number" or API.minor < MINOR then
    return
end

local COLOR = "9f83e7" -- in DaylightUI's sidebar and in chat: violet 70 of the V2 colors
DUI:RegisterPlugin(MODULE, { needs = { MAJOR, MINOR }, color = COLOR })

--- What our pages say when an error of ours stopped a part (ADR-0117). so = what the player sees in its place.
function ns.ErrorWords(so)
    return "An error in Lustre switched this off, so "
        .. so
        .. ". Your error catcher has the report, such as Lightning Bug (/lbug). Type /reload to turn this on again."
end

ns.Samples = {} -- by page id, see sampleOf below

-- Who listens to each setting: key -> list of functions.
local listeners = {}

-- DaylightUI refuses a page without a card, and shows no card whose rows are all hidden. So a page that gets its
-- card later starts with this one, seen only when that never comes.
-- ready() = its own card is there and works. broken() = it is not because of an error of ours: one that ns.Guard
-- caught, or one that kept a file of ours from loading. Then the second line shows, which does not blame DaylightUI.
-- so = what the player sees in its place, when that is not DaylightUI's own look.
local function noneYet(words, ready, broken, so)
    return {
        label = "Not available",
        items = {
            {
                type = "text",
                label = words,
                hidden = function()
                    return ready() or broken()
                end,
            },
            {
                type = "text",
                label = ns.ErrorWords(so or "DaylightUI draws its own look"),
                hidden = function()
                    return ready() or not broken()
                end,
            },
        },
    }
end

-- The live example above a page. The page's own file, which loads later, makes it with PageKit.lua. Without one
-- DaylightUI shows none.
local function sampleOf(id)
    return function(parent)
        local make = ns.Samples[id]
        return make and make(parent)
    end
end

-- The arrows of the Arrows page (ADR-0113), each with a switch and a look of its own, for when it does not follow
-- all arrows. Arrows.lua says how to add one.
local ARROWS = { "minimap", "map", "quest", "polestar", "restedxp", "zygor", "guidelime", "apr" }
local function arrowDefaults()
    -- The words for the colors are ArrowArt.lua's own, or those Tints.lua reads.
    local function look()
        return {
            set = "modern",
            shape = "round",
            metal = "metal:silver",
            gem = "gem:sapphire",
            size = 1,
            view = "tilted",
            layout = "arrow", -- "ring", "pill" (ArrowLayout.lua)
        }
    end
    local out = { all = look() }
    for _, id in ipairs(ARROWS) do
        out[id] = look()
        out[id].on, out[id].own = false, false
        out[id].kept = false -- true once the player has a look of its own to come back to (ArrowPage.lua)
    end
    return out
end

-- The 3D look of each kind of bar (ADR-0116): "same" as all bars. Finishes.lua has the list.
local function finishDefaults()
    local out = {}
    for _, id in ipairs({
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
        out[id] = "same"
    end
    return out
end

local function borderDefaults()
    local out = {}
    for _, place in ipairs({ "window", "frame", "plate", "small", "addon", "minimap", "action", "dayarc", "buff" }) do
        out[place] = {
            style = "same", -- as all borders, a part as what it is in (ADR-0127); "daylight"; or one of Borders.STYLES
            color = "accent",
            gems = "border",
            metal = "radial-polished-steel",
            finish = "none",
            glow = "off",
            shine = "off",
            width = 1, -- times the automatic width (ADR-0147), and times that of all borders
        }
    end
    return out
end

-- The Info Bar (docs/plan/info-bar.md, ADR-0137). Every list here must stay empty: DaylightUI takes default values out
-- of saved lists, one by one, so an entry the player removed would come back. InfoBar/Settings.lua fills them once.
local function infoBarDefaults()
    local out = {
        on = false,
        seeded = false, -- true once the first layout was made; an emptied bar then stays empty
        locked = false, -- true: only right-click and drag moves an item
        hints = true, -- tooltips name an AddOn that would tell more (ADR-0140)
        others = true, -- other AddOns may offer items (InfoBar/Public.lua)
        dataBarKept = false, -- true once the player turned DaylightUI's own bar back on beside ours
        bars = {},
        places = {},
        items = {}, -- each item's own settings; its file has their defaults
        helpers = { professions = "auto", prices = "auto", characters = "auto" }, -- who is asked (ADR-0149)
    }
    for i, place in ipairs({ "bottom", "top", "left", "right" }) do
        local upright = i > 2
        local bar = {
            on = i == 1,
            name = "", -- the player's; "" reads as "Bar 1"
            place = place, -- "top", "bottom", "left", "right", or "free" (moved in unlock mode)
            way = "auto", -- upright at the left and right, else flat; or "flat", "upright"
            settled = false, -- true once a spot saved before there was "free" was looked at
            freeX = 0, -- where a free bar stands until it is dragged: its center from the screen's
            freeY = 0,
            freeWidth = "fit", -- the width while it is free, or turned against its edge
            width = upright and "fit" or "full", -- "fit" its contents, "fixed" (length), or the "full" edge
            length = upright and 400 or 800,
            height = upright and 64 or 24, -- across the bar, also when it stands upright
            look = "daylight",
            textEffect = "auto", -- "none", "shadow", "outline", "both"; "auto" goes by the look
            sections = {},
            fade = { mode = "never", alpha = 0, mouseover = true, delay = 4.5 }, -- DaylightUI's own words
        }
        local places = {}
        for n = 1, 5 do
            bar.sections["s" .. n] = true
            places["s" .. n] = {}
        end
        out.bars["b" .. i], out.places["b" .. i] = bar, places
    end
    return out
end

-- Day and Night (docs/plan/day-arc.md, ADR-0143).
local function dayArcDefaults()
    return {
        on = false,
        shape = "arch", -- the ids of shapes, landscapes and rims are DayArc/Scene.lua's
        sky = true,
        land = "forest",
        rim = "gold",
        widths = { arch = 260, low = 400, ring = 200, line = 320 },
        around = false, -- the ring lies round the minimap
        zone = "realm", -- only the text: the sun follows the game's own day (DayArc/Time.lua)
        text = true,
        textSize = 14,
        hours = "game",
        tip = true,
        fade = { mode = "never", alpha = 0, mouseover = true, delay = 4.5 }, -- DaylightUI's own words
        newSpot = false, -- "Reset page" while it was off: its place goes with the next start
    }
end

-- Banners and Scenes (docs/plan/lustre.md, ADR-0142): DaylightUI's banners in a style of ours, and its scenes. The ids
-- of styles are those of Banners/Styles.lua; "daylight" is DaylightUI's own look.
local function bannersDefaults()
    local function banner()
        return { style = "daylight", speed = 1, size = 1, opacity = 1, color = "accent" }
    end
    local arrival = banner() -- the postcard on landing (Flights/Arrival.lua): "postcard", "runes"
    arrival.full = "daily" -- the large one: "always", once a day for each place, or "never"
    local achievement = banner() -- ours alone (Banners/Achievements.lua), so it has a switch
    achievement.on, achievement.style = false, "wings"
    return {
        place = "level", -- what the page is about: "level", "zone", "rep", "achievement" or "scenes"
        arrival = arrival,
        level = banner(),
        zone = banner(),
        rep = banner(),
        achievement = achievement,
    }
end

-- The flight window (docs/plan/flights.md). The postcard's settings are beside the banners'.
local function flightsDefaults()
    return {
        look = "daylight", -- "standard", "large", "small"; "daylight" is DaylightUI's own
        size = 1,
        flyer = "auto", -- "gryphon", "hippogryph", "windrider", "bat"
        over = true, -- the small line: the place left, then points and zones
        light = true, -- of the hour
        clouds = true,
        color = "accent",
        opacity = 1,
    }
end

local function scenesDefaults()
    return {
        look = "photo", -- "daylight" is DaylightUI's own
        height = "back", -- "bars", "windows"
        strength = 1,
        extras = {
            mist = false,
            ripples = false,
            sparks = false,
            bubbles = false,
            steam = false,
            threads = false,
            embers = false,
        },
    }
end

-- Cursor (docs/plan/cursor.md, ADR-0155): three parts round the mouse pointer. The ids of looks are those of
-- Cursor/Around.lua and Cursor/Trail.lua, the colors are words Tints.lua reads, or "class".
local function cursorDefaults()
    return {
        place = "around", -- what the page is about
        theirsKept = false, -- true once the player turned DaylightUI's own ring back on beside ours
        around = {
            on = false,
            look = "spark",
            when = "always", -- "combat", "move", "shake", "rest"
            stay = 2, -- seconds it stays after a move, a shake or a rest
            distance = 22,
            size = 9,
            speed = 1,
            reverse = false,
            counts = { spark = 1, orbs = 3, runes = 5, stars = 4, pulse = 2, embers = 14, sonar = 3, marks = 4 },
            color = "accent",
            opacity = 1,
        },
        trail = {
            on = false,
            look = "light",
            when = "always", -- or "combat"
            length = 260,
            width = 14,
            stay = 0.6,
            density = 1,
            color = "accent",
            opacity = 1,
        },
        ring = {
            on = false,
            when = "always", -- or "combat"
            size = 48,
            thickness = 3,
            color = "accent",
            opacity = 1,
            glow = 0.4,
            motion = "run",
            gcd = true,
            flash = true,
            cast = true,
        },
    }
end

-- Weather (docs/plan/lustre.md): on the frames. The ids of kinds are those of FrameArt/FrameArt.lua.
local function weatherDefaults()
    return {
        on = false,
        source = "real", -- or one kind of Weather/Art.lua, always
        amount = 0.8,
        strength = 1,
        falling = true,
        indoors = true, -- it melts and dries under a roof
        combat = "less", -- "same", "none"
        kinds = {
            unit = true,
            group = true,
            action = true,
            cast = true,
            infobar = true,
            panel = true,
            meter = true,
            dayarc = true,
            guide = true,
            plugin = true,
            xp = true,
            quest = true,
            chat = true,
            window = true,
            roll = true,
            buff = true,
            cooldown = true,
            hud = true,
            tooltip = false,
            plate = false,
            bag = false,
        },
    }
end

-- Festive decorations (docs/plan/lustre.md): on the frames. The ids of kinds are those of FrameArt/FrameArt.lua.
local function festiveDefaults()
    return {
        mode = "never", -- "real": during each holiday; or one holiday of Festive/Art.lua, always
        amount = 0.8,
        strength = 1,
        twinkle = true,
        moves = true,
        kinds = {
            unit = true,
            group = true,
            action = true,
            cast = true,
            infobar = true,
            panel = true,
            meter = true,
            dayarc = true,
            guide = true,
            plugin = true,
            xp = true,
            quest = true,
            chat = true,
            window = true,
            roll = true,
            buff = true,
            cooldown = true,
            hud = true,
            tooltip = false,
            plate = false,
            bag = false,
        },
    }
end

-- Cast Bar (docs/plan/cast-bar.md, ADR-0160): more on DaylightUI's own cast bar.
local function castBarDefaults()
    return {
        align = "top", -- where it stands between the frames: DaylightUI's own place, or "bottom"
        rank = "off", -- "full", "short"
        target = false,
        kicker = false, -- who interrupted you
        icon = false,
        iconSize = 1, -- the spell icon, up to twice DaylightUI's
        iconShape = "square", -- "round"
        iconBorder = "auto", -- as the size has it: around a larger icon only. "on", "off"
        latency = false,
    }
end

-- Shapes (docs/plan/unit-shapes.md, ADR-0193): an end of its own for the left and the right of each frame.
-- "daylight" = DaylightUI's own end, "same" = as all frames (for cast: as its frame). A depth of 0 is the end's own.
local function shapesDefaults()
    local defaults = {
        place = "all", -- what the page is about
        kept = "", -- the frames whose ends the player took back on DaylightUI's page (Shapes/Shapes.lua)
    }
    for _, place in ipairs({ "all", "player", "target", "focus", "targettarget", "pet", "party", "cast" }) do
        local id = place == "all" and "daylight" or "same"
        defaults[place] = { left = id, right = id, leftDepth = 0, rightDepth = 0 }
    end
    defaults.all.mirror = true -- the other way round on frames that face you
    return defaults
end

-- Look by school, on the Cast Bar page (docs/plan/cast-schools.md, ADR-0182).
local function castSchoolDefaults()
    local defaults = {
        on = false,
        amount = 1, -- how strong the decorations are, 0.4 to 1
        fel = false, -- for warlocks: fire spells burn green
    }
    for _, school in ipairs({ "fire", "frost", "arcane", "shadow", "holy", "nature", "physical" }) do
        defaults[school] = { color = "school", art = true } -- "school": our colors for it
    end
    return defaults
end

-- Tooltips (docs/plan/lustre-tooltips.md, ADR-0153): what we add to DaylightUI's tooltip card. "daylight" = its own.
local function tooltipsDefaults()
    return {
        on = false,
        -- Behind the text.
        opacity = 0.5, -- 0 to 1. Older versions saved "strength", 10 to 30: nothing reads it now
        pictureSize = 1, -- 0.6 to 1.4
        picture = true, -- on players
        playerPicture = "class", -- "face"
        color = "class", -- of the class picture: "accent", "own"
        creaturePicture = "ranks", -- a portrait behind elites, rares and bosses. "all", "none"
        icon = false, -- the large icon of an item, a spell or an object
        quest = true, -- a gold ! on what counts for a quest
        -- In the corners.
        playerCorner = "face", -- "icon": the class icon of DaylightUI, "model": in 3D
        creatureCorner = "face", -- "model"
        objects = true, -- an icon, like an item's
        cornerSize = 1.2, -- 1 to 2
        dragon = true, -- at the top right, on elites, rares and bosses
        dragonSize = 1, -- 0.6 to 1.5
        -- The card.
        bars = true, -- like the unit frames
        barSize = 1.5, -- 1 to 3
        corners = 12, -- pixels, 0 to 24. 0: DaylightUI's cut corner
        topLine = false, -- its colored line along the top
        -- The words. "accent", "own" = the tint beside it; for the name also "class" = class or reaction.
        nameColor = "daylight",
        nameTint = { 1, 1, 1 },
        nameCaps = false,
        labelColor = "daylight",
        labelTint = { 1, 1, 1 },
        valueColor = "daylight",
        valueTint = { 1, 1, 1 },
        smallColor = "daylight",
        smallTint = { 1, 1, 1 },
    }
end

-- Combat Text (docs/plan/combat-text.md): icons and animations on DaylightUI's lines ("you"), and the looks of lines of
-- our own ("target"). The ids are those of CombatText/Effects.lua and CombatText/Lines.lua.
local function combatTextDefaults()
    return {
        place = "target", -- what the page is about, once there is a stream on the target
        you = { on = false, icons = true, iconSize = 1, crit = "school" },
        target = {
            icon = "spell", -- "school", "none"
            iconSize = 1,
            motion = "float",
            crit = "school",
            size = 24,
            critSize = 1.5,
            life = 1.4, -- seconds
            travel = 140,
            colors = true,
        },
    }
end

-- Presets (docs/plan/presets.md): whole looks.
local function presetsDefaults()
    return {
        parts = {
            colors = true,
            casts = true,
            health = true,
            power = true,
            texture = true,
            borders = true,
            portraits = true,
            cursor = true,
            arrows = true,
            banners = true,
            tooltips = true,
            windows = true,
        },
        readyBars = false, -- whether our looks color health and power: that hides the class and power colors
        removed = 0, -- the number of the last "Reset page" that took the player's own looks away
        used = "", -- the id of the look in use
        -- Both empty, because DaylightUI takes default values out of saved lists.
        left = {}, -- what that look did not set
        before = {}, -- the way back (Presets/Presets.lua)
    }
end

-- Every setting of ours, as it is until the player changes it.
local DEFAULTS = {
    swatches = true,
    -- Kept by the swatch panel itself; they have no row.
    swatchFamily = "azure",
    recent = {},
    -- Kept by the gradient cards (GradientPlaces.lua says what they are).
    gradientPlace = "UnitFrames:colors.health",
    gradientInvert = {},
    gradientBefore = {},
    -- Textures (ADR-0116): the 3D look of all bars, none at the start, that of each kind, and what the page shows.
    finish = "none",
    finishFor = finishDefaults(),
    finishStrength = 1,
    finishPlace = "all",
    texturePreview = "fire",
    menuLooks = "all", -- the 3D versions in DaylightUI's texture menus, or "flat" for none (Media.lua, ADR-0120)
    previewColor = "accent", -- the color of the example, and what some colors ask besides (ExampleColors.lua)
    previewClass = "own",
    previewFamily = "azure",
    previewStep = "50",
    previewGradient = "synthwave-penthouse-view",
    -- Borders (ADR-0107, ADR-0109): which style is on is DaylightUI's own setting, Shell style. The colors
    -- are the words Tints.lua reads.
    borderColor = "accent",
    borderGlow = "off", -- Glass
    borderMetal = "radial-polished-steel", -- Brushed metal
    borderGems = "border", -- Jeweled: a color for its gems, or "border" for that of the border
    borderFinish = "none", -- a metal's surface on a border in a color: "brushed", "polished", "high-polish"
    borderShine = "off", -- a light that runs over the border: "open", "calm", "often" (Shine.lua, ADR-0132)
    borderWidth = 1, -- times the automatic width, which goes by the box's size (BorderWidth.lua, ADR-0147)
    borderPlace = "all", -- what the page is about
    borderFor = borderDefaults(), -- the places with a border of their own (ADR-0118, ADR-0127)
    borderGlowKept = "", -- the border glow settings the player changed while a style held them (Borders.lua)
    -- Portraits: everything off.
    portraitPlace = "ring", -- what the page is about
    stackLooks = false, -- true: ring, your own image and circle together (PortraitLooks.lua)
    portraitLast = "", -- which of the three was picked last: "ring", "own", "circle", or "" when not known
    ring = "none",
    ringColor = "accent",
    ringMetal = "radial-polished-steel",
    studs = "steel",
    studsColor = "accent",
    eliteArt = "dragon",
    eliteColor = "daylight",
    eliteLook = "drawn",
    eliteMetal = "radial-polished-steel",
    rareArt = "dragon",
    rareColor = "daylight",
    rareLook = "drawn",
    rareMetal = "radial-polished-steel",
    ownArt = "dragon",
    ownColor = "daylight",
    ownLook = "drawn",
    ownMetal = "radial-polished-steel",
    -- 3D portraits that step out of their frame (PortraitPop.lua): "off", "25", "50", "75", and on which frames.
    portraitPop = "off",
    portraitPopOn = { player = true, target = true, focus = true, others = true },
    -- The circles' design and gradient are saved by class, as circles.Mage.design; no design is off.
    circles = {
        target = false,
        focus = false,
        party = false,
        raid = false,
        speed = 1,
        bright = 1,
        sparks = "few",
        simple = false,
        reverse = false,
        width = "full",
        followTalents = false,
    },
    arrowPlace = "all", -- what the page is about
    arrows = arrowDefaults(),
    infoBar = infoBarDefaults(),
    dayArc = dayArcDefaults(),
    cursor = cursorDefaults(),
    banners = bannersDefaults(),
    scenes = scenesDefaults(),
    flights = flightsDefaults(),
    weather = weatherDefaults(),
    festive = festiveDefaults(),
    shapes = shapesDefaults(),
    castBar = castBarDefaults(),
    castSchool = castSchoolDefaults(),
    presets = presetsDefaults(),
    combatText = combatTextDefaults(),
    tooltips = tooltipsDefaults(),
    overlaps = {}, -- the answers about other AddOns: id -> { side, was } (Welcome/Overlaps.lua)
}

-- The pages in the sidebar: the Overview first, then the others by their names (ADR-0213), whatever their order below.
-- The Overview is only words and a picture: without it all else works.
local function withOverview(pages)
    table.sort(pages, function(a, b)
        return string.lower(a.label) < string.lower(b.label)
    end)
    if ns.Overview then
        table.insert(pages, 1, ns.Overview.Page(API))
    end
    return pages
end

-- The Overview page (Overview.lua), then eight with settings. Color starts with what is ours alone and where our
-- other looks appear, because most sit in DaylightUI's own menus; GradientPage.lua adds the gradient cards below
-- that. The others get their cards from TexturePage.lua, BorderPage.lua, PortraitPage.lua, ArrowPage.lua,
-- InfoBar/Page.lua, DayArc/Page.lua and Cursor/Page.lua. Their rows ask when shown, long after load.
DUI:RegisterModule(MODULE, {
    plugin = MODULE,
    label = "Lustre",
    defaults = DEFAULTS,
    options = {
        pages = withOverview({
            {
                id = "presets",
                label = "Presets",
                resetAll = function()
                    if ns.ResetPresets then
                        ns.ResetPresets()
                    end
                end,
                desc = "A whole look with one click. Click one to see it first. Your positions and sizes stay, "
                    .. "unless you use the layout of a Full preset.",
                sample = sampleOf("presets"),
                groups = {
                    noneYet("Presets do not work with this version of DaylightUI.", function()
                        return ns.ResetPresets ~= nil
                    end, function()
                        return ns.Places ~= nil and ns.Places.ready == true
                    end, "nothing of yours was changed"),
                },
            },
            {
                id = "main",
                label = "Color",
                resetAll = function()
                    if ns.ResetColors then
                        ns.ResetColors()
                    end
                end,
                desc = "Color swatches and V2 gradients for the accent, the borders and the bars.",
                sample = sampleOf("main"),
                groups = {
                    {
                        label = "Color picker",
                        items = {
                            {
                                type = "toggle",
                                key = "swatches",
                                label = "V2 swatches",
                                desc = "Shows the V2 Color Palette beside the color picker.",
                            },
                        },
                    },
                    {
                        label = "Where to find the rest",
                        items = {
                            {
                                type = "text",
                                label = "Bar textures: Look, Appearance, Bar texture. Their names start with Lustre.",
                            },
                            {
                                type = "text",
                                label = "Window animations and button glows: Look, Appearance, Motion.",
                            },
                            {
                                type = "text",
                                label = "Bar animations: Bar animation, on the page of the bars you want to change.",
                            },
                        },
                    },
                },
            },
            {
                id = "textures",
                label = "Textures",
                -- What "Reset page" does before it goes through the sliders. Our own rows are ones it does not know.
                resetAll = function()
                    if ns.ResetTextures then
                        ns.ResetTextures()
                    end
                end,
                desc = "3D looks for your bars, whatever their texture. All off until you pick one.",
                sample = sampleOf("textures"),
                groups = {
                    noneYet("DaylightUI's list of shared textures is missing, so there is nothing to show.", function()
                        return ns.ResetTextures ~= nil
                    end, function()
                        return LibStub ~= nil and LibStub("LibSharedMedia-3.0", true) ~= nil
                    end),
                },
            },
            {
                id = "borders",
                label = "Borders",
                resetAll = function()
                    if ns.ResetBorders then
                        ns.ResetBorders()
                    end
                end,
                desc = "Borders for windows, frames, nameplates, buttons and icons. All off until you pick one.",
                sample = sampleOf("borders"),
                groups = {
                    noneYet("Borders do not work with this version of DaylightUI, so it keeps its own.", function()
                        return ns.ResetBorders ~= nil and ns.Borders.ready == true
                    end, function()
                        -- Without the internals it needs, Borders.lua says so with ready = false.
                        return ns.bordersError ~= nil or not ns.Borders or ns.Borders.ready == true
                    end),
                },
            },
            {
                id = "shapes",
                label = "Shapes",
                resetAll = function()
                    if ns.ResetShapes then
                        ns.ResetShapes()
                    end
                end,
                desc = "Ends for your unit frames and cast bars, left and right apart. DaylightUI's own at first.",
                sample = sampleOf("shapes"),
                groups = {
                    noneYet("Shapes do not work with this version of DaylightUI.", function()
                        return ns.ResetShapes ~= nil
                    end, function()
                        return ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end),
                },
            },
            {
                id = "tooltips",
                label = "Tooltips",
                resetAll = function()
                    if ns.ResetTooltips then
                        ns.ResetTooltips()
                    end
                end,
                desc = "Portraits, bars like your unit frames and round corners on tooltips. All off at first.",
                sample = sampleOf("tooltips"),
                groups = {
                    noneYet("The Tooltips page does not work with this version of DaylightUI.", function()
                        return ns.ResetTooltips ~= nil
                    end, function()
                        return ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end),
                },
            },
            {
                id = "portraits",
                label = "Portraits",
                resetAll = function()
                    if ns.ResetPortraits then
                        ns.ResetPortraits()
                    end
                end,
                desc = "Rings, images and turning circles round portraits. All off until you pick one.",
                sample = sampleOf("portraits"),
                groups = {
                    noneYet("Portraits do not work with this version of DaylightUI, so it keeps its own.", function()
                        return ns.ResetPortraits ~= nil and ns.PortraitPageReady()
                    end, function()
                        return ns.ResetPortraits == nil
                            or ns.ringsError ~= nil
                            or ns.ornamentsError ~= nil
                            or ns.circlesError ~= nil
                            or ns.popError ~= nil
                    end),
                },
            },
            {
                id = "arrows",
                label = "Arrows",
                resetAll = function()
                    if ns.ResetArrows then
                        ns.ResetArrows()
                    end
                end,
                desc = "New arrows on the maps and to show the way. All off at first.",
                sample = sampleOf("arrows"),
                groups = {
                    noneYet("Arrows do not work with this version of DaylightUI, so you keep the old ones.", function()
                        return ns.ResetArrows ~= nil
                    end, function()
                        return ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end),
                },
            },
            {
                id = "infobar",
                label = "Info Bar",
                resetAll = function()
                    if ns.ResetInfoBar then
                        ns.ResetInfoBar()
                    end
                end,
                desc = "Bars for gold, durability, bags, time and more. All off at first.",
                sample = sampleOf("infobar"),
                groups = {
                    noneYet("The Info Bar does not work with this version of DaylightUI.", function()
                        return ns.ResetInfoBar ~= nil and ns.infoBarError == nil
                    end, function()
                        return ns.infoBarError ~= nil or ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end, "no bar shows"),
                },
            },
            {
                id = "daynight",
                label = "Day and Night",
                resetAll = function()
                    if ns.ResetDayArc then
                        ns.ResetDayArc()
                    end
                end,
                desc = "The time of day as a small sky with a sun and a moon. Off at first.",
                sample = sampleOf("daynight"),
                groups = {
                    noneYet("Day and Night does not work with this version of DaylightUI.", function()
                        return ns.ResetDayArc ~= nil and ns.dayArcError == nil
                    end, function()
                        return ns.dayArcError ~= nil or ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end, "it does not show"),
                },
            },
            {
                id = "flights",
                label = "Flights",
                resetAll = function()
                    if ns.ResetFlights then
                        ns.ResetFlights()
                    end
                end,
                desc = "Pictures of the places you fly over, and a postcard when you land. Off at first.",
                sample = sampleOf("flights"),
                groups = {
                    noneYet("Flights does not work with this version of DaylightUI.", function()
                        return ns.ResetFlights ~= nil
                    end, function()
                        return ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end),
                },
            },
            {
                id = "cursor",
                label = "Cursor",
                resetAll = function()
                    if ns.ResetCursor then
                        ns.ResetCursor()
                    end
                end,
                desc = "Find your mouse pointer at a glance: animations, a trail and a ring. All off at first.",
                sample = sampleOf("cursor"),
                groups = {
                    noneYet("The Cursor page does not work with this version of DaylightUI.", function()
                        return ns.ResetCursor ~= nil and ns.cursorError == nil
                    end, function()
                        return ns.cursorError ~= nil or ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end, "nothing of it shows"),
                },
            },
            {
                id = "banners",
                label = "Banners and Scenes",
                resetAll = function()
                    if ns.ResetBanners then
                        ns.ResetBanners()
                    end
                end,
                desc = "Banners for levels, zones, reputation and achievements, and scenes while you rest. "
                    .. "DaylightUI's own look is a choice too.",
                sample = sampleOf("banners"),
                groups = {
                    noneYet("Banners and Scenes does not work with this version of DaylightUI.", function()
                        return ns.ResetBanners ~= nil
                    end, function()
                        return ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end),
                },
            },
            {
                id = "weather",
                label = "Weather",
                resetAll = function()
                    if ns.ResetWeather then
                        ns.ResetWeather()
                    end
                end,
                desc = "Snow, rain and sand on your frames and the Info Bar, like the weather outside.",
                sample = sampleOf("weather"),
                groups = {
                    noneYet("Weather does not work with this version of DaylightUI.", function()
                        return ns.ResetWeather ~= nil
                    end, function()
                        return ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end),
                },
            },
            {
                id = "festive",
                label = "Festive",
                resetAll = function()
                    if ns.ResetFestive then
                        ns.ResetFestive()
                    end
                end,
                desc = "Garlands, lights and more on your frames and the Info Bar, for eight holidays.",
                sample = sampleOf("festive"),
                groups = {
                    noneYet("Festive does not work with this version of DaylightUI.", function()
                        return ns.ResetFestive ~= nil
                    end, function()
                        return ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end),
                },
            },
            {
                id = "castbar",
                label = "Cast Bar",
                resetAll = function()
                    if ns.ResetCastBar then
                        ns.ResetCastBar()
                    end
                end,
                desc = "Where your cast bar stands, what it shows, and a look by spell school. "
                    .. "DaylightUI's own at first.",
                sample = sampleOf("castbar"),
                groups = {
                    noneYet("The Cast Bar page does not work with this version of DaylightUI.", function()
                        return ns.ResetCastBar ~= nil
                    end, function()
                        return ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end),
                },
            },
            {
                id = "combattext",
                label = "Combat Text",
                resetAll = function()
                    if ns.ResetCombatText then
                        ns.ResetCombatText()
                    end
                end,
                desc = "Icons and new animations for the combat text around you. All off at first.",
                sample = sampleOf("combattext"),
                groups = {
                    noneYet("Combat Text does not work with this version of DaylightUI.", function()
                        return ns.ResetCombatText ~= nil
                    end, function()
                        return ns.me ~= nil and type(ns.me.AddOptionsGroup) == "function"
                    end),
                },
            },
        }),
    },
    OnSettingChanged = function(_, path, value)
        for _, fn in ipairs(listeners[path] or {}) do
            ns.Try(fn, value) -- an error in one keeps nothing from the others
        end
    end,
})

local me = API.For(MODULE)

ns.DUI, ns.API, ns.me = DUI, API, me

-- Errors we have passed on, so that code run on every paint cannot send the same one again and again.
local told = {}

--- Hands an error to the game's error handler, where an error catcher (Lightning Bug) picks it up. Once for each.
function ns.Report(message)
    local secret = issecretvalue(message)
    if not secret then
        message = tostring(message)
        if told[message] then
            return
        end
        told[message] = true
    end
    pcall(geterrorhandler(), message)
end

local function answer(ok, ...)
    if not ok then
        ns.Report((...))
    end
    return ok, ...
end

--- pcall for all of Lustre: the same answers, and an error is never lost. Use this, never pcall.
function ns.Try(fn, ...)
    return answer(pcall(fn, ...))
end

--- Reports the rows DaylightUI refuses (its API.md, the options rows): it names them in chat alone, where no error
--- catcher looks. defaults = where a row's default is; left out, the row has its own.
function ns.CheckRows(page, items, defaults)
    local function wrong(item)
        if type(item) ~= "table" or type(item.type) ~= "string" then
            return "has no type"
        elseif type(item.label) ~= "string" and not (item.type == "text" and type(item.label) == "function") then
            return "has no label"
        elseif item.type == "button" and type(item.func) ~= "function" then
            return "has no func"
        elseif item.type == "custom" and type(item.build) ~= "function" then
            return "has no build"
        elseif item.type == "toggle" or item.type == "slider" then
            local default = item.default
            if defaults and type(item.key) == "string" then
                default = defaults[item.key]
            end
            if type(default) == "function" then -- DaylightUI takes one on the rows of AddOptionsGroup
                default = default()
            end
            if type(item.key) ~= "string" then
                -- A switch with a get and a set of its own saves somewhere else (the one for the news).
                local own = item.type == "toggle" and type(item.get) == "function" and type(item.set) == "function"
                return not own and "has no key" or nil
            elseif item.type == "toggle" then
                return type(default) ~= "boolean" and "has no default" or nil
            elseif type(default) ~= "number" then
                return "has no default"
            elseif type(item.min) ~= "number" or type(item.max) ~= "number" or item.min >= item.max then
                return "has a bad range"
            elseif default < item.min or default > item.max then
                return "has a default outside its range"
            end
        end
    end
    for i, item in ipairs(items) do
        local why = wrong(item)
        if why then
            local name = type(item) == "table" and item.label or nil
            ns.Report(string.format("Lustre: row %d (%s) of %s %s", i, tostring(name), page, why))
        end
    end
end
for _, page in ipairs(DUI:GetModule(MODULE).options.pages) do
    for _, group in ipairs(page.groups) do
        ns.CheckRows(MODULE .. "." .. page.id, group.items, DEFAULTS)
    end
end

-- Pages of earlier test versions. A link to one opens the page that has its rows now; "Borders and portraits"
-- (looks) is two pages, so the setting in the link decides.
ns.Try(me.Wrap, API, "OpenOptions", function(open, where, setting, ...)
    if where == "Lustre.gradients" then
        where = "Lustre.main"
    elseif where == "Lustre.looks" then
        local border = type(setting) ~= "string" or string.find(setting, "^border")
        where = border and "Lustre.borders" or "Lustre.portraits"
    end
    return open(where, setting, ...)
end)

--- One of our settings, or its default. Works before login too.
function ns.Get(key)
    return me.Get(MODULE, key)
end

--- Saves one of our settings. False before login.
function ns.Set(key, value)
    return me.Set(MODULE, key, value)
end

--- What one of our settings is until the player changes it: ns.Default("circles.speed"). nil when it has none.
function ns.Default(key)
    local value = DEFAULTS
    for part in string.gmatch(key, "[^.]+") do
        if type(value) ~= "table" then
            return nil
        end
        value = value[part] -- may be false
    end
    return value
end

--- Calls fn(value) whenever that setting changes, from the options page or from ns.Set.
function ns.OnSetting(key, fn)
    listeners[key] = listeners[key] or {}
    table.insert(listeners[key], fn)
end

--- The path of one of our textures, "gem" or "metal/<name>". Its extension comes from Textures/Manifest.lua.
function ns.Texture(name, ext)
    local entry = ns.TextureManifest and ns.TextureManifest[name]
    return "Interface\\AddOns\\"
        .. ADDON
        .. "\\Textures\\"
        .. string.gsub(name, "/", "\\")
        .. "."
        .. (ext or entry and entry.ext or "tga")
end

--- A table one of DaylightUI's own modules keeps for itself, an internal: ns.Internal("UnitFrames", "UF").
--- nil when it is not there.
function ns.Internal(module, name)
    local found = DUI:GetModule(module)
    local part = found and type(found.ns) == "table" and found.ns[name]
    return type(part) == "table" and part or nil
end

--- One line in chat, with our name before it in our color.
function ns.Say(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff" .. COLOR .. "Lustre|r: " .. text)
end

-- /dui lustre opens our first page, and /dui lustre welcome, news or overlaps the window (Welcome/Kit.lua).
me.RegisterCommand("lustre", function(rest)
    local function open()
        ns.Try(API.OpenOptions, MODULE .. "." .. DUI:GetModule(MODULE).options.pages[1].id)
    end
    if ns.WelcomeCommand then
        ns.WelcomeCommand(rest, open)
    else
        open()
    end
end, "/dui lustre - open Lustre's options")

--- For code that leans on DaylightUI's internals. guard = ns.Guard(field, stop), then guard(fn) gives a
--- function that calls fn until the first error. That error is kept in ns[field], stop() puts DaylightUI's
--- own look back, and nothing guarded under the same field runs again. The game's error handler gets the error
--- once, so an error catcher shows it: a part of ours that goes away without a word cannot be fixed.
function ns.Guard(field, stop)
    return function(fn)
        return function(...)
            if ns[field] then
                return
            end
            local ok, err = ns.Try(fn, ...)
            if not ok and not ns[field] then
                ns[field] = tostring(err)
                ns.Try(stop)
                C_Timer.After(0, API.RefreshOptions) -- an open page of ours says what stopped
            end
        end
    end
end
