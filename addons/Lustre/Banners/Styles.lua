-- The six styles of a banner (docs/plan/lustre.md, "Banners and scenes", ADR-0142), each for a new level, a new zone,
-- a reputation and an achievement. A style lays its pieces as they rest and says how they come and go; Pieces.lua moves
-- them. Its art is drawn by scripts/banner-textures.ts, or cut from pictures by tools/banner-art/build.ts.
--
--   Styles.LIST                    { id, label, desc } in the order of the page
--   Styles.New(parent, kind, id)   a banner, hidden: o.frame is what to place and scale
--                                 o.wide, o.tall = its size with all its pieces
--   Styles.Look(o, look)           look = { color = a saved word, opacity, speed }
--   Styles.Words(o, words)         see below
--   Styles.Fill(o, value)          how far a reputation is, 0 to 1. It may be secret: only the bar gets it
--
-- words = { font, flags, label, number, gains, talents } for a level, { font, flags, name, sub, pvp, pvpColor } for a
-- zone, { font, flags, standing, standingColor, faction } for a reputation, { font, flags, icon, label, name, points,
-- more } for an achievement. Any text may be secret: it goes to its setter, and is only looked at when it is not.
local _, ns = ...
if not ns.me then
    return
end

local Kit, Tints = ns.BannerKit, ns.Tints
local Styles = {}
ns.BannerStyles = Styles

--- Width and height of a banner's art. The words of a level need the most room.
Styles.SIZES = { level = { 600, 172 }, zone = { 500, 124 }, rep = { 440, 116 }, achievement = { 540, 136 } }

local WHITE, CREAM, INK = { 1, 1, 1 }, { 1, 0.96, 0.87 }, { 0.17, 0.09, 0.04 }
local ICON, BESIDE, RIM = 46, 12, 1.5 -- an achievement's icon, the room between it and the words, and its edge
local MIN = 0.6 -- the smallest a line gets to fit, as a part of its size
local TWO = 1.8 -- what two rows hold, in widths: the first one breaks between words, so it is never quite full

-- A picture in two halves, each behind a mask of its own, so both ends move out from the middle. Answers the function
-- that lets them come. file: the picture; w, h: its size; reach: how far out from the middle the mask's end rests.
-- make: Kit.Piece, or Kit.Silk for a gradient.
local function halves(o, file, w, h, reach, make)
    local both = {}
    for i, side in ipairs({ -1, 1 }) do
        local half = Kit.Lay(o, make(o, file, "ARTWORK", 0), w / 2, h, side * w / 4, 0)
        half:SetTexCoord((i - 1) / 2, i / 2, 0, 1)
        -- The mask begins on the other side of the middle, so its soft rim cuts nothing there.
        local wide = reach + 24
        local mask = Kit.Mask(o, "half-mask", wide, h * 1.2, side * (reach - wide / 2), 0, half:GetParent())
        half:AddMaskTexture(mask)
        both[i] = { half = half, mask = mask, side = side }
    end
    return both
end

-- A light that leans and runs over something, only where that is. It lies above the pieces with a gradient.
local function sheen(o, file, w, h, delay, time, strength)
    local out = w / 2 + 70
    local on = Kit.Sheet(o, 4)
    local light = Kit.Lay(o, Kit.Piece(o, "sheen", "OVERLAY", 2, strength, "ADD", on), 120, h, -out, 0)
    light:AddMaskTexture(Kit.Mask(o, file, w, h, 0, 0, on))
    Kit.Appear(o, light, 0, 0.01)
    Kit.Run(o, light, 2 * out, delay, time)
    return light
end

-- ---------------------------------------------------------------------------------------------
-- The styles. build(o, w, h) lays the pieces and their motion, and answers paint(stops).
-- ---------------------------------------------------------------------------------------------

local function buildScroll(o, w, h)
    local long = h * 1.1 -- a roll is longer than the paper is high
    local thick = long / 4
    local rest = w / 2 - thick / 2 -- a roll's middle, once it lies open
    local way = rest - thick * 0.42
    local paper = halves(o, "paper", 2 * rest, h * 0.95, rest, Kit.Piece)
    for i, one in ipairs(paper) do
        local x = one.side * way
        local roll = Kit.Lay(o, Kit.Piece(o, "roll", "OVERLAY", 1), thick, long, one.side * rest, 0)
        if i == 2 then
            roll:SetTexCoord(1, 0, 0, 1)
        end
        Kit.Appear(o, one.half, 0.12, 0.05)
        Kit.Appear(o, roll, 0, 0.14)
        Kit.Slide(o, one.mask, -x, 0, 0.18, 0.62, "IN_OUT")
        Kit.Slide(o, roll, -x, 0, 0.18, 0.62, "IN_OUT")
        Kit.Off(o, one.mask, -x, 0, 0.1, 0.4, "IN_OUT")
        Kit.Off(o, roll, -x, 0, 0.1, 0.4, "IN_OUT")
        Kit.Vanish(o, roll, 0.44, 0.12)
        Kit.Vanish(o, one.half, 0.48, 0.04)
    end
    -- Ornaments in the player's color, as ink.
    local lines = {}
    for i, y in ipairs({ h * 0.335, -h * 0.335 }) do
        lines[i] = Kit.Lay(o, Kit.Piece(o, "rule", "ARTWORK", 2, 0.9), w * 0.62, 24, 0, y)
        Kit.Appear(o, lines[i], 0.6, 0.3)
        Kit.Grow(o, lines[i], 0.3, 1, 0.6, 0.35)
        Kit.Vanish(o, lines[i], 0, 0.12)
    end
    Kit.Appear(o, o.words, 0.55, 0.3)
    Kit.Vanish(o, o.words, 0, 0.12)
    return function(stops)
        for _, line in ipairs(lines) do
            Kit.Tint(line, Kit.Readable(Kit.At(stops, 0.5), true))
        end
    end
end

local function buildRunes(o, w, h)
    -- Wide enough that the words stand inside the ring, or nearly so.
    local across = w * 0.42
    o.tall = across * 1.04
    local haze = Kit.Lay(o, Kit.Piece(o, "haze", "BACKGROUND", 1, 0.7), w * 0.95, h * 1.1)
    -- The circle lies on a dark disc of its own, so the runes stay clear on snow.
    local disc = Kit.Lay(o, Kit.Piece(o, "disc", "BACKGROUND", 2, 0.85), across * 1.12, across * 1.12)
    local glow = Kit.Lay(o, Kit.Piece(o, "glow", "BACKGROUND", 0, 0.45, "ADD"), across * 1.3, across * 1.3)
    local star = Kit.Lay(o, Kit.Piece(o, "circle-star", "BORDER", 0, 0.5), across * 0.7, across * 0.7)
    local ring = Kit.Lay(o, Kit.Piece(o, "circle", "BORDER", 1, 1), across, across)
    local fire = Kit.Lay(o, Kit.Piece(o, "circle", "BORDER", 2, 0, "ADD"), across, across)
    local burst = Kit.Lay(o, Kit.Piece(o, "glow", "BORDER", 3, 0, "ADD"), across * 1.5, across * 1.5)
    -- Under the words the circle steps back.
    local calm = Kit.Lay(o, Kit.Piece(o, "haze", "ARTWORK", 0, 0.95), w * 0.86, h * 0.95)
    Kit.Appear(o, haze, 0, 0.3)
    Kit.Appear(o, disc, 0, 0.3)
    Kit.Appear(o, ring, 0.05, 0.35)
    Kit.Grow(o, ring, 1.35, 1.35, 0.05, 0.5)
    Kit.Appear(o, star, 0.2, 0.35)
    Kit.Grow(o, star, 0.4, 0.4, 0.2, 0.5)
    Kit.Flash(o, fire, 0.4, 0.12, 0.6, 1)
    Kit.Flash(o, burst, 0.4, 0.1, 0.5, 0.7)
    Kit.Appear(o, glow, 0.4, 0.3)
    Kit.Appear(o, calm, 0.4, 0.3)
    Kit.Appear(o, o.words, 0.45, 0.3)
    Kit.Spin(o, ring, 48)
    Kit.Spin(o, fire, 48)
    Kit.Spin(o, star, -36)
    Kit.Glimmer(o, glow, 0.2, 1.6)
    Kit.Swell(o, ring, 1.25, 0, 0.42)
    Kit.Swell(o, star, 0.6, 0, 0.42)
    for _, piece in ipairs({ ring, star, glow, haze, disc, calm, o.words }) do
        Kit.Vanish(o, piece, (piece == haze or piece == disc) and 0.12 or 0, 0.3)
    end
    return function(stops)
        local color = Kit.At(stops, 0.5)
        Kit.Tint(ring, Kit.Shade(color, 0.2))
        Kit.Tint(star, Kit.At(stops, 1))
        Kit.Tint(glow, color)
        Kit.Tint(burst, color)
        Kit.Tint(fire, Kit.Shade(color, 0.4))
    end
end

local function buildRibbon(o, w, h)
    local silk = halves(o, "ribbon", w, h, w / 2 + 12, Kit.Silk)
    for _, one in ipairs(silk) do
        local x = one.side * (w / 2 - 6)
        Kit.Appear(o, one.half, 0, 0.12)
        Kit.Slide(o, one.mask, -x, 0, 0, 0.55, "OUT")
        Kit.Off(o, one.mask, -x, 0, 0.08, 0.36, "IN")
        Kit.Vanish(o, one.half, 0.36, 0.1)
    end
    sheen(o, "ribbon", w, h, 0.4, 0.8, 0.75)
    Kit.Appear(o, o.words, 0.4, 0.3)
    Kit.Vanish(o, o.words, 0, 0.14)
    return function(stops)
        local left, middle, right = Kit.At(stops, 0), Kit.At(stops, 0.5), Kit.At(stops, 1)
        Kit.Across(o, silk[1].half, left, middle)
        Kit.Across(o, silk[2].half, middle, right)
    end
end

-- The three below are cut from photoreal pictures by tools/banner-art/build.ts (ADR-0219).

-- A cloth in the player's colors that rolls down from its pole.
local function buildStandard(o, w, h)
    local tall = h * 1.3
    o.tall = tall * 1.04
    local cloth = Kit.Lay(o, Kit.Silk(o, "banner-art/cloth", "ARTWORK", 0), w, tall)
    -- Its file is 1024 x 64 to the cloth's 512, and begins a little higher (tools/banner-art/build.ts).
    local pole = Kit.Lay(o, Kit.Piece(o, "banner-art/pole", "BORDER", 0), w * 1.012, tall * 0.143, 0, tall * 0.438)
    local mask = Kit.Mask(o, "half-mask", w * 1.15, tall * 1.15, 0, 0, cloth:GetParent())
    cloth:AddMaskTexture(mask)
    Kit.Appear(o, pole, 0, 0.16)
    Kit.Grow(o, pole, 0.5, 1, 0, 0.26)
    Kit.Appear(o, cloth, 0.14, 0.06)
    Kit.Slide(o, mask, 0, tall, 0.16, 0.6, "OUT")
    Kit.Appear(o, o.words, 0.5, 0.3)
    Kit.Vanish(o, o.words, 0, 0.14)
    Kit.Off(o, mask, 0, tall, 0.06, 0.4, "IN")
    Kit.Vanish(o, cloth, 0.42, 0.05)
    Kit.Vanish(o, pole, 0.4, 0.14)
    return function(stops)
        Kit.Across(o, cloth, Kit.At(stops, 0), Kit.At(stops, 1))
    end
end

-- Black stone in a golden frame, and two golden wings that open behind it. The player's color is the light around.
local function buildWings(o, w, h)
    o.tall = h * 1.3
    local wide, high = w * 0.74, h * 1.02
    local glow = Kit.Lay(o, Kit.Piece(o, "glow", "BACKGROUND", 0, 0.42, "ADD"), w * 1.25, h * 1.9)
    local flash = Kit.Lay(o, Kit.Piece(o, "glow", "BACKGROUND", 1, 0, "ADD"), w * 1.35, h * 2.1)
    local plaque = Kit.Lay(o, Kit.Piece(o, "banner-art/plaque", "ARTWORK", 0), wide, high)
    local shine = Kit.Lay(o, Kit.Piece(o, "glow", "ARTWORK", 1, 0.28, "ADD"), wide * 0.86, high * 0.8)
    local wingHigh = h * 0.92
    local wingWide = wingHigh * 1.33
    o.wide = wide + 1.32 * wingWide
    for _, side in ipairs({ -1, 1 }) do
        -- Its shoulder is behind the end of the plaque.
        local x = side * (wide / 2 + wingWide * 0.16)
        local wing = Kit.Lay(o, Kit.Piece(o, "banner-art/wing", "BORDER", 0), wingWide, wingHigh, x, h * 0.1)
        if side == -1 then
            wing:SetTexCoord(1, 0, 0, 1)
        end
        local shoulder = side == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT"
        Kit.Appear(o, wing, 0.16, 0.12)
        Kit.Grow(o, wing, 0.25, 0.45, 0.16, 0.5, "OUT", shoulder)
        Kit.Off(o, wing, -side * wingWide * 0.5, -h * 0.08, 0, 0.3)
        Kit.Vanish(o, wing, 0.06, 0.26)
    end
    Kit.Appear(o, plaque, 0, 0.16)
    Kit.Grow(o, plaque, 0.86, 0.86, 0, 0.28)
    Kit.Flash(o, flash, 0.22, 0.12, 0.6, 0.6)
    Kit.Appear(o, glow, 0.3, 0.4)
    Kit.Appear(o, shine, 0.3, 0.4)
    sheen(o, "banner-art/plaque", wide, high, 0.6, 0.8, 0.5)
    Kit.Appear(o, o.words, 0.34, 0.3)
    Kit.Vanish(o, o.words, 0, 0.18)
    for _, piece in ipairs({ plaque, glow, shine }) do
        Kit.Vanish(o, piece, 0.12, 0.28)
    end
    return function(stops)
        local color = Kit.At(stops, 0.5)
        Kit.Tint(glow, color)
        Kit.Tint(shine, color)
        Kit.Tint(flash, Kit.Shade(color, 0.3))
    end
end

-- Crystals in the player's colors that grow out from behind a dark slab. SPARKS: points of them that glint, as parts of
-- the width and the height.
local SPARKS = { { -0.42, 0.4 }, { -0.47, -0.01 }, { 0, 0.44 }, { 0.43, 0.39 }, { 0.3, -0.33 }, { -0.28, -0.35 } }
local function buildCrystals(o, w, h)
    local wide, tall = w * 1.1, h * 1.42
    o.wide, o.tall = wide, tall
    local glow = Kit.Lay(o, Kit.Piece(o, "glow", "BACKGROUND", 0, 0.45, "ADD"), w * 1.35, h * 2)
    local burst = Kit.Lay(o, Kit.Piece(o, "glow", "BACKGROUND", 1, 0, "ADD"), w * 1.4, h * 2.2)
    local crystals = Kit.Lay(o, Kit.Silk(o, "banner-art/crystals", "ARTWORK", 0), wide, tall)
    local slab = Kit.Lay(o, Kit.Silk(o, "banner-art/slab", "ARTWORK", 1, 1, nil, 2), wide, tall)
    Kit.Appear(o, slab, 0, 0.16)
    Kit.Grow(o, slab, 0.9, 0.9, 0, 0.24)
    -- As small as this they are behind the slab.
    Kit.Appear(o, crystals, 0.12, 0.08)
    Kit.Grow(o, crystals, 0.62, 0.44, 0.12, 0.5)
    Kit.Flash(o, burst, 0.3, 0.16, 0.6, 0.7)
    Kit.Appear(o, glow, 0.35, 0.4)
    local sparks = {}
    for i, at in ipairs(SPARKS) do
        local size = i % 2 == 1 and 34 or 24
        local spark = Kit.Lay(
            o,
            Kit.Piece(o, "star", "OVERLAY", 0, 0.9, "ADD", Kit.Sheet(o, 3)),
            size,
            size,
            at[1] * wide,
            at[2] * tall
        )
        Kit.Appear(o, spark, 0.5 + 0.05 * i, 0.2)
        Kit.Glimmer(o, spark, 0.05, 0.7 + 0.23 * (i * 3 % 5))
        Kit.Vanish(o, spark, 0, 0.14)
        sparks[i] = spark
    end
    Kit.Appear(o, o.words, 0.36, 0.3)
    Kit.Vanish(o, o.words, 0, 0.16)
    Kit.Swell(o, crystals, 0.62, 0.04, 0.34)
    Kit.Vanish(o, crystals, 0.28, 0.1)
    Kit.Vanish(o, slab, 0.24, 0.16)
    Kit.Vanish(o, glow, 0.04, 0.3)
    return function(stops)
        local left, middle, right = Kit.At(stops, 0), Kit.At(stops, 0.5), Kit.At(stops, 1)
        Kit.Across(o, crystals, Kit.Shade(left, 0.25), Kit.Shade(right, 0.25))
        Kit.Across(o, slab, Kit.Shade(left, 0.45), Kit.Shade(right, 0.45))
        Kit.Tint(glow, middle)
        Kit.Tint(burst, Kit.Shade(middle, 0.3))
        for i, at in ipairs(SPARKS) do
            Kit.Tint(sparks[i], Kit.Shade(Kit.At(stops, at[1] + 0.5), 0.6))
        end
    end
end

-- paper: the words are ink on a light ground. room: how much of the width and the height is for them. low: how far
-- below the middle they stand, as a part of the height. lift: the ground has the player's color itself, so words
-- in that color are this much whiter, and words in a color of their own a little (OWN_LIFT).
local OWN_LIFT = 0.4
Styles.LIST = {
    {
        id = "scroll",
        label = "Old scroll",
        desc = "Parchment unrolls between two rods.",
        build = buildScroll,
        paper = true,
        room = { 0.76, 0.52 },
    },
    {
        id = "runes",
        label = "Rune circle",
        desc = "A circle of runes catches fire and turns behind the words.",
        build = buildRunes,
        room = { 0.9, 0.8 },
    },
    {
        id = "ribbon",
        label = "Silk ribbon",
        desc = "A slightly arched ribbon unfurls, and a light runs over the silk.",
        build = buildRibbon,
        room = { 0.7, 0.48 },
        low = -0.088, -- its middle is the top of an arch
        lift = 0.55,
    },
    {
        id = "standard",
        label = "War banner",
        desc = "A cloth in your color rolls down from its pole.",
        build = buildStandard,
        room = { 0.68, 0.58 },
        lift = 0.55,
    },
    {
        id = "wings",
        label = "Golden wings",
        desc = "Two golden wings open behind black stone.",
        build = buildWings,
        room = { 0.58, 0.53 },
    },
    {
        id = "crystals",
        label = "Crystals",
        desc = "Crystals in your color grow out from behind a dark slab.",
        build = buildCrystals,
        room = { 0.62, 0.5 },
    },
}

local BY_ID = {}
for _, style in ipairs(Styles.LIST) do
    BY_ID[style.id] = style
end

--- A style by its saved id, or nil: DaylightUI's own look.
function Styles.Find(id)
    return BY_ID[id]
end

-- ---------------------------------------------------------------------------------------------
-- The words
-- ---------------------------------------------------------------------------------------------

-- The lines of each banner from top to bottom: the key in words, its size, the room below it, and how it is colored:
-- "main", "soft", or the word's own color, else that of the player. wrap: it may take two lines.
local LINES = {
    level = {
        { key = "label", size = 13, gap = 0, ink = "color" },
        { key = "number", size = 46, gap = 2, ink = "main" },
        { key = "gains", size = 13, gap = 3, ink = "main", wrap = true },
        { key = "talents", size = 13, gap = 0, ink = "color" },
    },
    zone = {
        { key = "name", size = 27, gap = 4, ink = "color" },
        { key = "sub", size = 15, gap = 3, ink = "main" },
        { key = "pvp", size = 12, gap = 0, ink = "own", own = "pvpColor" },
    },
    rep = {
        { key = "standing", size = 25, gap = 3, ink = "own", own = "standingColor" },
        { key = "faction", size = 14, gap = 7, ink = "main" },
        { key = "bar", size = 8, gap = 0 },
    },
    achievement = {
        { key = "label", size = 12, gap = 3, ink = "color" },
        { key = "name", size = 22, gap = 3, ink = "main", wrap = true },
        { key = "points", size = 13, gap = 2, ink = "color" },
        { key = "more", size = 12, gap = 0, ink = "main" },
    },
}

local function plain(text)
    return type(text) == "string" and not issecretvalue(text)
end

-- Colors in the words are made for a dark ground, so on paper they go.
local function forPaper(text)
    return (string.gsub(string.gsub(text, "|c%x%x%x%x%x%x%x%x", ""), "|r", ""))
end

local function makeBar(o)
    local bar = CreateFrame("StatusBar", nil, o.words)
    bar:EnableMouse(false)
    bar:SetMinMaxValues(0, 1)
    bar:SetStatusBarTexture(Kit.File("bar-fill"))
    local back = bar:CreateTexture(nil, "BACKGROUND")
    back:SetTexture(Kit.File("bar-back"))
    back:SetPoint("CENTER", bar, "CENTER", 0, 0)
    bar.back = back
    return bar
end

-- An icon left of the words, cut to its picture, with a thin edge in the player's color.
local function makeIcon(o)
    local icon = o.words:CreateTexture(nil, "ARTWORK")
    icon:SetSize(ICON, ICON)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    icon.edge = o.words:CreateTexture(nil, "BACKGROUND")
    icon.edge:SetSize(ICON + 2 * RIM, ICON + 2 * RIM)
    icon.edge:SetPoint("CENTER", icon, "CENTER", 0, 0)
    return icon
end

local function paintWords(o)
    local style, words = o.style, o.said
    if not words then
        return
    end
    local color = Kit.At(o.stops, 0.5)
    if o.icon then
        local edge = Kit.Readable(color, style.paper)
        edge = style.lift and Kit.Shade(edge, style.lift) or edge
        o.icon.edge:SetColorTexture(edge[1], edge[2], edge[3], 1)
    end
    for _, line in ipairs(LINES[o.kind]) do
        local text = o.lines[line.key]
        if line.key == "bar" then
            local own = words.standingColor or color
            text:SetStatusBarColor(own[1], own[2], own[3])
        else
            local ink = style.paper and INK or CREAM
            if line.ink ~= "main" then
                local own = line.own and words[line.own]
                ink = Kit.Readable(own or color, style.paper)
                ink = style.lift and Kit.Shade(ink, own and OWN_LIFT or style.lift) or ink
            end
            text:SetTextColor(ink[1], ink[2], ink[3])
        end
    end
end

--- Sets the words and stacks them round the middle. A line without words takes no room. An icon stands beside them, and
--- both together are in the middle.
function Styles.Words(o, words)
    o.said = words
    local style, lines = o.style, LINES[o.kind]
    local beside = o.icon and ICON + BESIDE or 0
    local wide, high, longest = o.w * style.room[1] - beside, 0, 0
    local shown = {}
    for _, line in ipairs(lines) do
        local text = o.lines[line.key]
        local value = words[line.key]
        local size = line.size
        if line.key == "bar" then
            shown[#shown + 1] = { it = text, h = size, gap = line.gap }
        else
            if style.paper and plain(value) then
                value = forPaper(value)
            end
            text:SetFont(words.font, size, style.paper and "" or words.flags or "OUTLINE")
            text:SetShadowColor(0, 0, 0, style.paper and 0 or 0.9)
            text:SetWidth(0)
            text:SetWordWrap(false)
            text:SetMaxLines(0)
            local there = issecretvalue(value) or plain(value) and value ~= ""
            if there then
                text:SetText(value)
            end
            text:SetShown(there)
            if there then
                -- A secret is not measured.
                local rows, long = 1, not issecretvalue(value) and text:GetStringWidth() or nil
                if type(long) == "number" and not issecretvalue(long) and long > wide then
                    local room = wide
                    if line.wrap then
                        rows, room = 2, TWO * wide
                        text:SetWordWrap(true)
                        text:SetMaxLines(2) -- a longer one ends in dots, not over the next line
                    end
                    if long > room then
                        size = size * math.max(MIN, room / long)
                        text:SetFont(words.font, size, style.paper and "" or words.flags or "OUTLINE")
                    end
                end
                text:SetWidth(wide)
                longest = math.max(longest, type(long) == "number" and not issecretvalue(long) and long or wide)
                shown[#shown + 1] = { it = text, h = rows * size * 1.12, gap = line.gap }
            end
        end
    end
    for i, one in ipairs(shown) do
        high = high + one.h + (i < #shown and one.gap or 0)
    end
    -- More than fits becomes smaller as a whole, such as a level with two lines of gains and talents.
    local scale = math.min(1, o.h * style.room[2] / math.max(1, high, o.icon and ICON or 0))
    scale = math.max(MIN, scale)
    o.words:SetScale(scale)
    local middle = -(style.low or 0) * o.h / scale
    local x, y = beside / 2, high / 2 + middle
    if o.icon then
        o.icon:SetTexture(words.icon)
        o.icon:ClearAllPoints()
        o.icon:SetPoint("CENTER", o.words, "CENTER", x - math.min(longest, wide) / 2 - BESIDE - ICON / 2, middle)
    end
    for _, one in ipairs(shown) do
        one.it:ClearAllPoints()
        one.it:SetPoint("TOP", o.words, "CENTER", x, y)
        y = y - one.h - one.gap
    end
    paintWords(o)
end

--- The bar of a reputation. The game's own bar takes a secret value too.
function Styles.Fill(o, value)
    if o.lines.bar then
        o.lines.bar:SetValue(value)
    end
end

-- ---------------------------------------------------------------------------------------------
-- A banner
-- ---------------------------------------------------------------------------------------------

function Styles.New(parent, kind, id)
    local style = BY_ID[id]
    local size = Styles.SIZES[kind]
    local o = Kit.New(parent, size[1], size[2])
    o.kind, o.style, o.lines = kind, style, {}
    o.wide, o.tall = size[1], size[2] * 1.12 -- with all its pieces; a style may say otherwise
    for _, line in ipairs(LINES[kind]) do
        if line.key == "bar" then
            local bar = makeBar(o)
            local wide = size[1] * 0.42
            bar:SetSize(wide, line.size - 3)
            bar.back:SetSize(wide + 8, line.size + 4)
            o.lines.bar = bar
        else
            o.lines[line.key] = ns.API.Text(o.words, "body", "CENTER")
        end
    end
    if kind == "achievement" then
        o.icon = makeIcon(o)
    end
    o.paint = style.build(o, size[1], size[2])
    Kit.Speed(o, 1)
    o.stops = { WHITE }
    return o
end

function Styles.Look(o, look)
    o.stops = ns.CursorKit.Stops(look.color) or Tints.Accent()
    o.paint(o.stops)
    paintWords(o)
    Kit.Speed(o, look.speed)
    o.frame:SetAlpha(look.opacity)
end
