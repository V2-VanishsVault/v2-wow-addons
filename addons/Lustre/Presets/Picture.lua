-- The pictures of whole looks for the Presets page (docs/plan/presets.md): the small one on a tile, and the example
-- above the page. Both are drawn with the pieces of our other pages, from what a look says, not from the settings: a
-- look can be seen before it is used.
--
-- The example is the player's own frame with that look: as high and wide, with the same ends, portrait and ring width.
-- What a look leaves alone, and a part that is switched off, show as they are now. Nothing here runs on each frame but
-- what moves in those pieces (the figure, the circle, the shine), and they rest while the page is hidden.
local _, ns = ...
if not ns.me or not ns.PresetRules or not ns.PageKit then
    return
end

local API, DUI, Tints, Places, Rules = ns.API, ns.DUI, ns.Tints, ns.Places, ns.PresetRules
local Picture = { TILE_HEIGHT = 74, WIDE = 300, HIGH = 132 }
ns.PresetPicture = Picture

local WHITE = { { 1, 1, 1 } }
local BACK = { { 0.05, 0.05, 0.06 } }

-- ---------------------------------------------------------------------------------------------
-- What a look says
-- ---------------------------------------------------------------------------------------------

-- One of its settings, or its default.
local function value(look, key)
    return Rules.Wanted(Rules.Find(key), look.set[key])
end

local function gradient(key)
    for _, one in ipairs(ns.GradientData.gradients) do
        if one.key == key then
            return one
        end
    end
end

local function classColors()
    return Tints.ClassPair() or Tints.Accent()
end

-- The colors a value of a place names itself, left to right, or nil.
local function named(picked)
    local found = picked and picked.gradient and gradient(picked.gradient)
    if found then
        return Places.StopsOf(found, picked.invert)
    elseif picked and picked.stops then
        return picked.stops
    elseif picked and picked.color then
        return { picked.color }
    end
end

--- The colors of a look's accent, left to right. Its default is the gradient of the class.
function Picture.Accent(look)
    if not ns.Presets.PartIsOn("colors") then
        return Tints.Accent()
    end
    local picked = look.set["place:accent"]
    return named(picked) or picked and Tints.Accent() or classColors()
end

-- What a function of DaylightUI's gives, when it is there: two colors, or one as three numbers. Most are internals.
local function ask(home, name, ...)
    local fn = type(home) == "table" and home[name]
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c = ns.Try(fn, ...)
    if not ok or issecretvalue(a) or issecretvalue(b) or issecretvalue(c) then
        return nil
    elseif type(a) == "table" and type(b) == "table" and type(a[1]) == "number" and type(b[1]) == "number" then
        return { a, b }
    elseif type(a) == "number" and type(b) == "number" and type(c) == "number" then
        return { { a, b, c } }
    end
end

local function powerToken()
    local _, token = UnitPowerType("player")
    return not issecretvalue(token) and type(token) == "string" and token or "MANA"
end

-- DaylightUI's own choices for a bar, for the character that looks at the page. Each gives its colors, or nil.
local MODES = {
    class = function()
        return ask(API, "ClassColor", select(2, UnitClass("player")))
    end,
    classGradient = classColors,
    gradient = function(kind)
        return kind == "power" and ask(DUI.Gradients, "PaintRGB", powerToken()) or ask(DUI.Health, "GradientAt", 0.8)
    end,
    dark = function()
        return { { 0.14, 0.14, 0.16 } }
    end,
    daylight = function()
        local sweep = type(DUI.Style) == "table" and DUI.Style.SWEEP
        return type(sweep) == "table" and type(sweep[1]) == "table" and sweep or nil
    end,
    type = function()
        return ask(DUI.Style, "PowerColor", powerToken())
    end,
    pair = function(_, more)
        return more["casts.classColor"] == true and classColors() or ask(DUI.Gradients, "PaintRGB", "CAST")
    end,
    plain = function(_, more)
        local class = more["casts.classColor"] == true and ask(API, "ClassColor", select(2, UnitClass("player")))
        return class or more["casts.cast"] and { more["casts.cast"] }
    end,
}
-- While none of them can be asked.
local PLAIN = { power = "color:royal:50", cast = "color:gold:50" }

-- The value a bar has with a look.
local function valueOf(look, id)
    local rule = Rules.Find("place:" .. id)
    local entry = Rules.Place(rule)
    if entry and (not ns.Presets.PartIsOn(rule.part) or Rules.Leaves(rule, look)) then
        local now = Places.Now(entry)
        if now.gradient then
            now.gradient = now.gradient.key
        end
        return now
    end
    return look.set[rule.key] or { mode = Rules.Normal(rule) }
end

-- The colors of the player's own bar, left to right. kind = "health", "power" or "cast", own = the place of the player
-- frame's own color, if it can have one.
local function barColors(look, kind, id, accent, own)
    local picked = own and valueOf(look, own)
    if not picked or picked.mode == nil and not picked.gradient or picked.mode == "global" then
        picked = valueOf(look, id)
    end
    if picked.mode == "accent" then
        return accent
    end
    local draw = MODES[picked.mode]
    return named(picked)
        or draw and draw(kind, picked.more or {})
        or PLAIN[kind] and Tints.Stops(PLAIN[kind])
        or classColors()
end

-- The colors of a word, where "accent" is that of the look.
local function colors(word, accent)
    local plain, inverted = Tints.Split(word)
    if plain == "class" then
        return inverted and Tints.Reversed(classColors()) or classColors()
    end
    local stops = plain ~= "accent" and Tints.Stops(plain) or accent
    return inverted and Tints.Reversed(stops) or stops
end

local function find(list, id)
    for _, one in ipairs(list or {}) do
        if one.id == id then
            return one
        end
    end
end

-- Where a look has the texture of a bar of the player's frame.
local TEXTURES = {
    health = "UnitFrames:player.media.health",
    power = "UnitFrames:player.media.power",
    cast = "UnitFrames:playerCastbar.media.bar",
}

-- The file of a texture as DaylightUI has it, shown from its own folder for its own ones. nil for a plain bar.
local function fileOf(picked)
    local home, style = DUI.Media, DUI.Style
    local fetch = type(home) == "table" and home.Fetch
    local file
    if type(fetch) == "function" then -- (an internal)
        local ok, found = ns.Try(fetch, "statusbar", picked)
        file = ok and found or nil
    else
        local name = string.match(picked or "", "^lsm:(.+)$")
        local shared = name and LibStub and LibStub("LibSharedMedia-3.0", true)
        file = shared and shared:Fetch("statusbar", name, true) or nil
    end
    local plain = type(style) == "table" and type(style.BAR) == "table" and style.BAR.fill
    return file or type(plain) == "string" and plain or nil
end

-- The file of a bar's texture, or nil for a plain one, and the id of its 3D look, or nil. The frame's own texture goes
-- before the one of all bars, and a 3D look in its name before the one of its kind, as on the real bars.
local function barLook(look, kind)
    local own = look.set[TEXTURES[kind]]
    local picked = own and own ~= "general" and own or look.set["general:barTexture"]
    local Media, Finishes = ns.Media, ns.Finishes
    local light = Media and Media.LookOf(picked)
    local file = fileOf(Media and Media.Flat(picked) or picked)
    if not Finishes or ns.finishError then
        return file
    end
    local id = light and light.id or value(look, "finishFor." .. kind)
    if id == "same" then
        id = value(look, "finish")
    end
    return file, find(Finishes.FINISHES, id) and id or nil
end

-- o: as for Tints.Blend. full: how much of the bar is filled, 1 when it is left out.
local function bar(canvas, light, look, kind, stops, left, top, width, height, o)
    o = o or {}
    local file, finish = barLook(look, kind)
    local full = o.full or 1
    o.texture, o.reach = file, full
    Tints.Blend(canvas, stops, left, top, math.floor(width * full), height, o)
    if finish then
        Tints.Blend(light, WHITE, left, top, math.floor(width * full), height, {
            texture = ns.Finishes.File(finish),
            alpha = value(look, "finishStrength"),
            lean = o.lean,
            leanLeft = o.leanLeft,
        })
    end
end

-- The border of unit frames: the one they have of their own, or that of all. The style (nil = DaylightUI's), its
-- colors, and the options of Borders.Picture.
local function borderLook(look, accent)
    local id = value(look, "borderFor.frame.style")
    local own = id ~= "same"
    local function part(name)
        return value(look, own and "borderFor.frame." .. string.lower(name) or "border" .. name)
    end
    if not own then
        id = string.match(look.set["general:shellStyle"] or "", "^Lustre:(.+)$")
    end
    local gems, stops, shine = part("Gems"), colors(part("Color"), accent), part("Shine")
    return find(ns.Borders.STYLES, id),
        stops,
        {
            glow = part("Glow"),
            face = part("Metal"),
            finish = part("Finish"),
            gems = gems == "border" and stops or colors(gems, accent),
            shine = shine ~= "off" and shine or nil,
            own = ns.Presets.General(look, accent),
        }
end

local function borderPicture(parent, width, height)
    if ns.Borders and ns.Borders.ready and not ns.bordersError then
        return ns.Borders.Picture(parent, width, height)
    end
end

-- ---------------------------------------------------------------------------------------------
-- The tile
-- ---------------------------------------------------------------------------------------------

--- For Kit.TileRow's paint: a border, a bar and the colors of tile.look. The bar of a look of the player's has its
--- health color, as the player knows it; ours have their gradient there.
function Picture.Tile(item, tile, each)
    local look = tile.look
    local accent = Picture.Accent(look)
    local main = look.own and barColors(look, "health", Places.SHARED_HEALTH, accent, "UnitFrames:player.colorHealth")
        or accent
    if item.look == look and item.each == each and Tints.Same(item.accent, accent) and Tints.Same(item.main, main) then
        return
    end
    item.look, item.each, item.accent, item.main = look, each, accent, main
    if item.border == nil then
        item.border = borderPicture(item.button, 46, 38) or false
        if item.border then
            item.border:SetPoint("TOPLEFT", item.button, "TOPLEFT", 7, -7)
        end
        item.over = CreateFrame("Frame", nil, item.button)
        item.over:SetAllPoints(item.button)
        item.light = Tints.Canvas(item.over, "OVERLAY")
    end
    if item.border then
        local style, stops, options = borderLook(look, accent)
        options.shine = nil -- a page full of moving borders is too much
        item.border.Set(style, stops, options)
    end
    local left = item.border and 62 or 7
    local room = each - left - 7
    bar(item.canvas, item.light, look, "health", main, left, 7, room, 18)
    -- The three main colors: the first, the middle and the last.
    for i = 1, 3 do
        local from, to = math.floor(room * (i - 1) / 3), math.floor(room * i / 3)
        local color = { { Tints.At(accent, (i - 1) / 2) } }
        Tints.Blend(item.canvas, color, left + from, 31, to - from - (i < 3 and 3 or 0), 14)
    end
    item.canvas.Done()
    item.light.Done()
end

-- ---------------------------------------------------------------------------------------------
-- The example
-- ---------------------------------------------------------------------------------------------

local ARROW = 34
-- The player's frame as DaylightUI builds it, in shares of its height or of the portrait's radius: what its settings do
-- not say. SET_IN: a portrait set into the frame is that much larger, LINE: the outside of the thin line round it.
local PORTRAIT, SET_IN, OUT, LINE = 1.33, 1.2, 0.35, 0.785
local LINES = { thin = 0.918, normal = 0.897, thick = 0.858 } -- the inside of DaylightUI's line, as a share of it
local OPENINGS = { thin = 0.85, normal = 0.772, thick = 0.68 } -- and of a ring of ours
-- How far an animated circle is seen, as a share of the ring it goes round, its border included: a full one and a
-- narrow one.
local GLOW, GLOW_NARROW = 2, 1.65
local BETWEEN = 6 -- from the frame to the cast bar
local DISC = 62 / 64 -- how much of its picture the disc takes

local function theirs(path, other)
    local now = API.GetSetting("UnitFrames", path)
    if issecretvalue(now) or type(now) ~= type(other) then
        return other
    end
    return now
end

-- The look as it would be seen: what it leaves alone is filled in from now. The colors of bars do that by themselves.
local function seen(look)
    local view = { own = look.own, set = {} }
    for key, one in pairs(look.set) do
        view.set[key] = one
    end
    for _, rule in ipairs(Rules.LIST) do
        if not rule.place or rule.key == "place:accent" then
            if not ns.Presets.PartIsOn(rule.part) or Rules.Leaves(rule, look) then
                view.set[rule.key] = Rules.Now(rule)
            end
        end
    end
    return view
end

-- How the ends of the player's frame or of its cast bar are now: { left, right }, each { drawing, share }.
local function endsOf(kind)
    local Shapes, flat = ns.Shapes, { drawing = "flat", share = 0 }
    if not Shapes then
        return { left = flat, right = flat }
    end
    local cast = kind == "cast"
    local ends
    if cast then
        ends = ns.CastShapes and ns.CastShapes.Ends("player")
    else
        ends = Shapes.Want("player")
    end
    if ends then
        return ends
    end
    local key = cast and "playerCastbar" or "player"
    local slope = Shapes.Slope(key)
    local function one(on, under, normal)
        local picked = Shapes.Theirs(key .. on)
        if picked == nil then
            picked = normal
        end
        return Shapes.Plain(picked == true, Shapes.Theirs(key .. under) == true, slope)
    end
    return {
        left = one(cast and ".slantLeft" or ".slantOuter", cast and ".slantUnderLeft" or ".slantUnderOuter", false),
        right = one(".slant", ".slantUnder", true),
    }
end

local STRAIGHT = { upper = 1, lower = -1, flat = 0 }

-- A bar or two in a border, high units high. box.Set(...) draws it at left, top in the example.
local function newBox(parent, level, high)
    local box = CreateFrame("Frame", nil, parent)
    box:SetFrameLevel(level)
    local edge
    local edges = {} -- by width: frames are never freed
    local art = CreateFrame("Frame", nil, box)
    art:SetAllPoints(box)
    art:SetFrameLevel(level + 5) -- the border's picture has a few levels of its own
    local over = CreateFrame("Frame", nil, art)
    over:SetAllPoints(art)
    over:SetFrameLevel(level + 6)
    local canvas, light = Tints.Canvas(art), Tints.Canvas(over)
    -- An end that is no straight line: one mask for each side, over all that is drawn of the bars.
    local masks, drawn = {}, {}
    for _, one in ipairs({ canvas, light }) do
        local take = one.Take
        function one.Take(...)
            local tex = take(...)
            drawn[tex] = true
            return tex
        end
    end
    local function cut(frame, ends, deep)
        for side, mask in pairs(masks) do
            for tex in pairs(mask.worn) do
                tex:RemoveMaskTexture(mask.tex)
            end
            masks[side].worn = {}
        end
        for _, side in ipairs({ "left", "right" }) do
            local one = ends[side]
            if not STRAIGHT[one.drawing] then
                local P, at = ns.ShapeProfiles, string.upper(side)
                local mask = masks[side] or { tex = art:CreateMaskTexture(), worn = {} }
                masks[side] = mask
                local x, up, down, wide = P.Mask(one.drawing, false, high, one.share * high, deep)
                x = side == "left" and x or -x
                local file = P.Picture(one.drawing, false, side, wide)
                mask.tex:SetTexture(ns.Texture("shapes/" .. file, "png"), "CLAMP", "CLAMP")
                mask.tex:ClearAllPoints()
                mask.tex:SetPoint("TOP" .. at, frame, "TOP" .. at, x, -up)
                mask.tex:SetPoint("BOTTOM" .. at, frame, "BOTTOM" .. at, x, down)
                mask.tex:SetWidth(wide)
                for tex in pairs(drawn) do
                    if tex:IsShown() then
                        tex:AddMaskTexture(mask.tex)
                        mask.worn[tex] = true
                    end
                end
            end
        end
    end

    -- bars: { kind, stops, high, full } from the top; what is left of the height goes to the first. px: of the border.
    function box.Set(look, left, top, wide, ends, style, stops, options, px, bars)
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", parent, "TOPLEFT", left, -top)
        box:SetSize(wide, high)
        if edge ~= edges[wide] or not edge then
            if edge then
                edge:Hide()
            end
            edge = edges[wide]
            if not edge then
                edge = borderPicture(box, wide, high)
                edges[wide] = edge
            end
            if edge then
                edge:SetPoint("CENTER", box, "CENTER", 0, 0)
                edge:SetFrameLevel(level)
                edge:Show()
            end
        end
        local one = DUI.Pixel.Px(box, 1)
        local T = edge and px * one or one
        if edge then
            local function at(e)
                local way = STRAIGHT[e.drawing]
                return way and way * e.share or { shape = e.drawing, cut = e.share * high }
            end
            options.px, options.ends = px, { left = at(ends.left), right = at(ends.right) }
            edge.Set(style, stops, options)
        end
        -- Where the inside of a leaning end is, so far down, and how much a bar leans there.
        local function inset(e, y)
            local way = STRAIGHT[e.drawing] or 0
            if way == 0 then
                return 0
            end
            return e.share * (way > 0 and y or high - y) + T * (math.sqrt(1 + e.share * e.share) - 1)
        end
        local y, room = T, high - 2 * T - (#bars - 1) * one
        for i = 2, #bars do
            room = room - bars[i].high
        end
        for i, b in ipairs(bars) do
            local tall = i == 1 and room or b.high
            local function least(e)
                return math.min(inset(e, y), inset(e, y + tall))
            end
            local from, to = T + least(ends.left), wide - T - least(ends.right)
            local lean, leanLeft =
                inset(ends.right, y + tall) - inset(ends.right, y), inset(ends.left, y + tall) - inset(ends.left, y)
            Tints.Blend(canvas, BACK, from, y, to - from, tall, { under = true, lean = lean, leanLeft = leanLeft })
            local full = b.full or 1
            bar(canvas, light, look, b.kind, b.stops, from, y, to - from, tall, {
                full = full,
                lean = full == 1 and lean or 0,
                leanLeft = leanLeft,
            })
            y = y + tall + one
        end
        cut(box, ends, T)
        canvas.Done()
        light.Done()
    end
    return box
end

-- Which of ring, image and circle show: all with "Stack looks", else the one picked last. A look without that setting
-- leaves the player's.
local function turns(look)
    local last = value(look, "portraitLast")
    if last == "" or last == nil then
        last = value(look, "circle") ~= "none" and "circle" or value(look, "ownArt") ~= "dragon" and "own" or "ring"
    end
    local stack, all = Rules.Find("stackLooks"), ns.PortraitLooks and ns.PortraitLooks.Stacked()
    if ns.Presets.PartIsOn(stack.part) and not Rules.Leaves(stack, look) then
        all = value(look, "stackLooks")
    end
    return function(id)
        return all or last == id
    end
end

-- The player's portrait: circle, border, face or figure, image and ring, as on the real frame. Its middle is its own.
local function newPortrait(parent, level)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(1, 1)
    box:SetFrameLevel(level)
    local function layer(up)
        local frame = CreateFrame("Frame", nil, box)
        frame:SetAllPoints(box)
        frame:SetFrameLevel(level + up)
        return frame
    end
    local function disc(on, sub)
        local tex = on:CreateTexture(nil, "BACKGROUND", nil, sub)
        tex:SetTexture(ns.Texture("metal-disc"))
        tex:SetPoint("CENTER", box, "CENTER", 0, 0)
        return tex
    end
    -- This level has the dark disc. As on the real portrait, the figure's lower half is 1 above it, an image 2, the
    -- ring 3, the figure's upper half 4. At the disc's own level a model that is cut off is not seen.
    -- DaylightUI's thin line is a disc in its colors with a dark one on it.
    local back = layer(2)
    local dark, line, hole = disc(back, -3), disc(back, -2), disc(back, -1)
    dark:SetVertexColor(0.02, 0.02, 0.02, 1)
    hole:SetVertexColor(0.02, 0.02, 0.02, 1)
    local head = back:CreateTexture(nil, "ARTWORK")
    head:SetPoint("CENTER", box, "CENTER", 0, 0)
    local round = back:CreateMaskTexture()
    round:SetTexture(ns.Texture("metal-disc"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    round:SetAllPoints(head)
    head:AddMaskTexture(round)
    local parts = {}
    local function part(name, up, make, ...)
        if not parts[name] then
            parts[name] = make(box, ...)
            parts[name]:SetPoint("CENTER", box, "CENTER", 0, 0)
            parts[name]:SetFrameLevel(level + up)
        end
        parts[name]:Show()
        return parts[name]
    end

    -- o: mode = DaylightUI's kind of portrait, set = it is set into the frame, outer = the outside of the line or ring,
    -- half = that of all of it, R = the portrait's own radius, width = of the line, and what borderLook gave.
    function box.Set(look, accent, o)
        for name, one in pairs(parts) do
            if name ~= "figure" then
                one:Hide()
            end
        end
        local shows = turns(look)
        local Rings, Circles, Ornaments, Pop = ns.PortraitRings, ns.Circles, ns.Ornaments, ns.PortraitPop
        local image = shows("own") and Ornaments and Ornaments.ready and find(Ornaments.STYLES, value(look, "ownArt"))
        local dragon = image or Ornaments and Ornaments.ready and theirs("player.portraitDragon", false)
        local circle, word, missing
        if shows("circle") and Circles and Circles.ready then
            circle, word, missing = Circles.Would(value(look, "circle"), value(look, "circleGradient"))
            if missing and ns.AskForPack then
                ns.AskForPack("circles") -- the page is drawn again once it is there, or is known not to come
            end
        end
        if circle then
            -- By the portrait, as Circles.lua does. One that is set into the frame has the border in its size.
            local size = (o.set and o.half or o.R) * circle.size
            local one = part("circle", -9, Circles.Picture, size)
            one.NoFace()
            one.Size(size)
            one.Set(
                circle,
                Tints.Split(word) == "accent" and colors(word, accent) or word,
                true,
                dragon and true or false
            )
        end
        if o.set and ns.Borders and ns.Borders.ready and not ns.bordersError then
            part("border", 0, ns.Borders.RingPicture).Set(o.style, o.stops, o.half, o.options)
        end
        local ring = shows("ring") and Rings and Rings.ready and find(Rings.STYLES, value(look, "ring")) or nil
        local none = o.width == "none"
        local thick = LINES[o.width] and o.width or "normal"
        if o.width == "hairline" or none then
            ring = nil -- none of ours fits that
        end
        local open = none and 1 or o.width == "hairline" and 1 - DUI.Pixel.Px(box, 1) / o.outer or LINES[thick]
        if ring or not o.set then
            open = none and 1 or OPENINGS[thick]
        end
        local inside = o.outer * open
        dark:SetSize(2 * o.outer / DISC, 2 * o.outer / DISC)
        dark:SetShown(not o.bare)
        line:SetShown(not ring and not none and not o.bare)
        hole:SetShown(line:IsShown())
        if ring then
            part("ring", 5, Rings.Picture, 2 * o.outer / Rings.PICTURE_SHARE).Size(2 * o.outer / Rings.PICTURE_SHARE)
            parts.ring.Set(ring, colors(value(look, "ringColor"), accent), {
                studs = value(look, "studs"),
                studsColor = { Tints.At(colors(value(look, "studsColor"), accent), 0.5) },
                face = value(look, "ringMetal"),
                width = thick,
            })
        elseif line:IsShown() then
            line:SetSize(2 * o.outer / DISC, 2 * o.outer / DISC)
            hole:SetSize(2 * inside / DISC, 2 * inside / DISC)
            local own = Rings and Rings.OwnColors(accent) or accent
            local a, b = own[#own], own[1]
            line:SetGradient("VERTICAL", CreateColor(a[1], a[2], a[3], 1), CreateColor(b[1], b[2], b[3], 1))
        end
        if dragon then
            local paint = image and value(look, "ownColor") or "daylight"
            local size = 2 * o.outer / Ornaments.RING_SHARE
            local one = part("image", 4, Ornaments.Picture, size)
            one:SetSize(size, size)
            local plain = Ornaments.DaylightStops("own", accent)
            local stops = paint == "daylight" and plain or colors(paint, accent)
            one.Set(image or nil, stops, value(look, "ownLook"), true, value(look, "ownMetal"))
        end
        local function face()
            local atlas = o.mode == "class" and "classicon-" .. string.lower(select(2, UnitClass("player")) or "")
            head:SetSize(2 * inside * 0.97, 2 * inside * 0.97)
            head:SetTexCoord(0, 1, 0, 1)
            if atlas and C_Texture.GetAtlasInfo(atlas) then
                head:SetAtlas(atlas)
            else
                SetPortraitTexture(head, "player")
            end
            head:Show()
        end
        head:Hide()
        if o.mode == "3d" and Pop and Pop.ready and not ns.popError then
            local out = ns.Get("portraitPopOn.player") ~= false
            local figure = part("figure", 2, Pop.Figure)
            function figure.told(there)
                if there then
                    head:Hide()
                else
                    face()
                end
            end
            local step = out and find(Pop.SIZES, value(look, "portraitPop")) or Pop.SIZES[1]
            figure.Set(step, math.sqrt(2) * inside, 0.95 * o.half)
        else
            if parts.figure then
                parts.figure.Hide()
            end
            face()
        end
    end
    return box
end

--- The example: Picture.WIDE by Picture.HIGH, smaller by SetScale. picture.Set(look).
function Picture.New(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(Picture.WIDE, Picture.HIGH)
    local art = CreateFrame("Frame", nil, frame)
    art:SetAllPoints(frame)
    art:SetFrameLevel(frame:GetFrameLevel() + 1)
    local base = art:GetFrameLevel()
    local boxes = {}
    -- A box for each height: the player can change it while the page is there. Each is used again.
    local function box(name, high)
        boxes[name] = boxes[name] or {}
        for other, one in pairs(boxes[name]) do
            one:SetShown(other == high)
        end
        boxes[name][high] = boxes[name][high] or newBox(art, base + 2, high)
        return boxes[name][high]
    end
    local face = newPortrait(art, base + 10)
    local spot = CreateFrame("Frame", nil, art)
    spot:SetSize(ARROW, ARROW)
    spot:SetPoint("RIGHT", art, "RIGHT", 0, 0)
    local arrow = ns.ArrowArt and ns.ArrowArt.Attach(spot)
    if arrow then
        arrow.SetHeight(ARROW)
        arrow.SetAngle(0)
    end

    function frame.Set(picked)
        local look = seen(picked)
        local accent = Picture.Accent(look)
        local style, stops, options
        if ns.Borders then
            style, stops, options = borderLook(look, accent)
        end
        options = options or {}
        -- The frame in its own units, then how much smaller it has to be here.
        local one = DUI.Pixel.Px(frame, 1)
        local wide, high = theirs("player.width", 187), theirs("player.height", 43)
        local mode, width = theirs("player.portrait", "2d"), theirs("player.portraitRingWidth", "normal")
        local kind = theirs("player.portraitLook", "socket")
        local socket = kind ~= "classic" and kind ~= "bare"
        local general = ns.Presets.General(look, accent).borderPx
        local own = value(look, "borderFor.frame.style") ~= "same"
        local percent =
            math.floor(value(look, "borderWidth") * (own and value(look, "borderFor.frame.width") or 1) * 100 + 0.5)
        -- Only our own styles go by the size of the box.
        local function px(w, h)
            return style and ns.BorderWidth and ns.BorderWidth.Px(general, w / one, h / one, percent) or general
        end
        local edge = px(wide, high)
        local R = high * PORTRAIT * theirs("player.portraitScale", 1) * (socket and SET_IN or 1) / 2
        local outer = socket
                and R * LINE / (LINES[width] or (width == "none" or width == "hairline") and 1 or LINES.normal)
            or R
        local half = socket and outer + edge * one or R
        -- Room for the widest border a look can have, so that the frame keeps its size from look to look.
        local thickest = math.max(general, 8)
        if ns.BorderWidth then
            thickest = math.max(thickest, ns.BorderWidth.Px(thickest, wide / one, high / one, 200))
        end
        local widest = socket and outer + thickest * one or R
        local off = R * OUT
        -- The same for a circle, also with a look that has none.
        local glow = ns.Get("circles.width") == "narrow" and GLOW_NARROW or GLOW
        local bare = mode == "none"
        local k = math.min(1, Picture.HIGH / 2 / (bare and high or glow * widest), 46 / high)
        -- The rest is in units of the example.
        high = math.floor(high * k + 0.5)
        edge = math.max(math.min(edge, 3), math.floor(edge * k + 0.5))
        R, outer, half, off, widest = R * k, outer * k, half * k, off * k, widest * k
        local middle = Picture.HIGH / 2
        local center = bare and 0 or math.floor(glow * widest)
        local left = bare and 1 or math.floor(center + off)
        wide = math.min(math.floor(wide * k), Picture.WIDE - ARROW - 10 - left)
        local top = math.floor(middle - high / 2)

        local shared = "UnitFrames:player.color"
        local bars = {
            {
                kind = "health",
                stops = barColors(look, "health", Places.SHARED_HEALTH, accent, shared .. "Health"),
            },
        }
        -- Switched off, or standing on its own, it takes no room in the frame.
        if theirs("player.showPower", true) and theirs("player.powerAt", "inside") ~= "free" then
            bars[2] = {
                kind = "power",
                high = math.max(3, math.floor(theirs("player.powerHeight", 11) * k + 0.5)),
                stops = barColors(look, "power", Places.SHARED_POWER, accent, shared .. "Power"),
            }
        end
        box("frame", high).Set(look, left, top, wide, endsOf("player"), style, stops, options, edge, bars)
        face:SetShown(not bare)
        if not bare then
            face:ClearAllPoints()
            face:SetPoint("CENTER", art, "TOPLEFT", center, -middle)
            options.px, options.ends = edge, nil
            face.Set(look, accent, {
                mode = mode,
                set = socket,
                bare = kind == "bare",
                outer = outer,
                half = half,
                R = R,
                width = width,
                style = style,
                stops = stops,
                options = options,
            })
        end
        -- The cast bar begins where the portrait ends, under the frame.
        local castHigh = math.floor(theirs("playerCastbar.height", 27) * k + 0.5)
        local castTop = top + high + BETWEEN
        castHigh = math.max(8, math.min(castHigh, Picture.HIGH - castTop))
        local from = bare and left or math.ceil(center + widest) + 2
        local long = math.min(math.floor(theirs("playerCastbar.width", 285) * k), left + wide - from)
        local thin = math.max(math.min(px(long / k, castHigh / k), 3), math.floor(px(long / k, castHigh / k) * k + 0.5))
        box("cast", castHigh).Set(look, from, castTop, long, endsOf("cast"), style, stops, options, thin, {
            { kind = "cast", stops = barColors(look, "cast", "UnitFrames:casts.fill", accent), full = 0.6 },
        })
        if arrow then
            arrow.SetLook({
                set = value(look, "arrows.all.set"),
                shape = value(look, "arrows.all.shape"),
                metal = value(look, "arrows.all.metal"),
                gem = value(look, "arrows.all.gem"),
                size = 1,
                view = "above",
            })
        end
    end
    return frame
end
