-- The pictures of whole looks for the Presets page (docs/plan/presets.md): the small one on a tile, and the example
-- above the page. Both are drawn with the pieces of our other pages, from what a look says, not from the settings: a
-- look can be seen before it is used. Only the bars of health, power and casts show the player's own colors of now
-- where the look leaves those alone. What a look leaves to DaylightUI is drawn plain.
local _, ns = ...
if not ns.me or not ns.PresetRules or not ns.PageKit then
    return
end

local API, DUI, Tints, Places, Rules = ns.API, ns.DUI, ns.Tints, ns.Places, ns.PresetRules
local Picture = { TILE_HEIGHT = 74, WIDE = 300, HIGH = 92 }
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

-- The value a bar has with a look, and whether that is the one it has now.
local function valueOf(look, id)
    local rule = Rules.Find("place:" .. id)
    local entry = Rules.Place(rule)
    if entry and (not ns.Presets.PartIsOn(rule.part) or Rules.Leaves(rule, look)) then
        local now = Places.Now(entry)
        if now.gradient then
            now.gradient = now.gradient.key
        end
        return now, true
    end
    return look.set[rule.key] or { mode = Rules.Normal(rule) }, false
end

-- The colors of the player's own bar, left to right. kind = "health", "power" or "cast", own = the place of the player
-- frame's own color, if it can have one.
local function barColors(look, kind, id, accent, own)
    local picked, now
    if own then
        picked, now = valueOf(look, own)
    end
    if not picked or picked.mode == nil and not picked.gradient or picked.mode == "global" then
        picked, now = valueOf(look, id)
    end
    if picked.mode == "accent" then
        return now and Tints.Accent() or accent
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

-- The file of its bar texture, or nil for a plain one.
local function texture(look)
    local name = string.match(look.set["general:barTexture"] or "", "^lsm:(.+)$")
    local media = name and LibStub and LibStub("LibSharedMedia-3.0", true)
    return media and media:Fetch("statusbar", name, true) or nil
end

local function bar(canvas, light, look, stops, left, top, width, height)
    Tints.Blend(canvas, stops, left, top, width, height, { texture = texture(look) })
    local finish = value(look, "finish")
    if ns.Finishes and find(ns.Finishes.FINISHES, finish) then
        local over = light.Take(ns.Finishes.File(finish))
        over:SetPoint("TOPLEFT", light.frame, "TOPLEFT", left, -top)
        over:SetSize(width, height)
    end
end

local function border(picture, look, accent)
    local Borders = ns.Borders
    local id = string.match(look.set["general:shellStyle"] or "", "^Lustre:(.+)$")
    local gems = value(look, "borderGems")
    local stops = colors(value(look, "borderColor"), accent)
    picture.Set(find(Borders.STYLES, id), stops, {
        glow = value(look, "borderGlow"),
        face = value(look, "borderMetal"),
        finish = value(look, "borderFinish"),
        gems = gems == "border" and stops or colors(gems, accent),
    })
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
        border(item.border, look, accent)
    end
    local left = item.border and 62 or 7
    local room = each - left - 7
    bar(item.canvas, item.light, look, main, left, 7, room, 18)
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

local FACE, ARROW = 60, 34
local LEFT, RIGHT = 14 + FACE + 12, Picture.WIDE - 14 - ARROW - 12 -- where the bars begin and end

-- The portrait: with the ring, the circle or the image of the player's own that the look picked last.
local function newPortrait(parent)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(FACE, FACE)
    local head = box:CreateTexture(nil, "ARTWORK")
    head:SetPoint("CENTER", box, "CENTER", 0, 0)
    local parts = {}
    local function part(name, make)
        if not parts[name] then
            parts[name] = make(box, FACE)
            parts[name]:SetPoint("CENTER", box, "CENTER", 0, 0)
            parts[name]:SetFrameLevel(box:GetFrameLevel() + 2)
        end
        parts[name]:Show()
        return parts[name]
    end
    return box,
        function(look, accent)
            for _, one in pairs(parts) do
                one:Hide()
            end
            local last = value(look, "portraitLast")
            local Rings, Circles, Ornaments = ns.PortraitRings, ns.Circles, ns.Ornaments
            local circle = last ~= "ring"
                and last ~= "own"
                and Circles
                and Circles.ready
                and find(Circles.STYLES, value(look, "circle"))
            local image = last == "own"
                and Ornaments
                and Ornaments.ready
                and find(Ornaments.STYLES, value(look, "ownArt"))
            head:SetShown(not circle)
            if circle then
                part("circle", Circles.Picture).Set(circle, value(look, "circleGradient"), false)
                return
            end
            head:SetSize(FACE * 0.76, FACE * 0.76)
            SetPortraitTexture(head, "player")
            if image then
                local word = value(look, "ownColor")
                part("image", Ornaments.Picture).Set(
                    image,
                    word == "daylight" and WHITE or colors(word, accent),
                    value(look, "ownLook"),
                    true,
                    value(look, "ownMetal")
                )
            elseif Rings and Rings.ready then
                part("ring", Rings.Picture).Set(
                    find(Rings.STYLES, value(look, "ring")),
                    colors(value(look, "ringColor"), accent),
                    {
                        studs = value(look, "studs"),
                        studsColor = { Tints.At(colors(value(look, "studsColor"), accent), 0.5) },
                        face = value(look, "ringMetal"),
                    }
                )
            end
        end
end

--- The example: Picture.WIDE by Picture.HIGH, smaller by SetScale. picture.Set(look).
function Picture.New(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(Picture.WIDE, Picture.HIGH)
    local edge = borderPicture(frame, Picture.WIDE, Picture.HIGH)
    if edge then
        edge:SetPoint("CENTER", frame, "CENTER", 0, 0)
    end
    local art = CreateFrame("Frame", nil, frame)
    art:SetAllPoints(frame)
    art:SetFrameLevel(frame:GetFrameLevel() + 6) -- the border's picture has a few levels of its own
    local canvas = Tints.Canvas(art)
    local shine = CreateFrame("Frame", nil, art)
    shine:SetAllPoints(art)
    shine:SetFrameLevel(art:GetFrameLevel() + 1)
    local light = Tints.Canvas(shine)
    local face, setFace = newPortrait(art)
    face:SetPoint("LEFT", art, "LEFT", 14, 0)
    local spot = CreateFrame("Frame", nil, art)
    spot:SetSize(ARROW, ARROW)
    spot:SetPoint("RIGHT", art, "RIGHT", -14, 0)
    local arrow = ns.ArrowArt and ns.ArrowArt.Attach(spot)
    if arrow then
        arrow.SetHeight(ARROW)
        arrow.SetAngle(0)
    end

    function frame.Set(look)
        local accent = Picture.Accent(look)
        if edge then
            border(edge, look, accent)
        end
        setFace(look, accent)
        local wide, shared = RIGHT - LEFT, "UnitFrames:player.color"
        local health = barColors(look, "health", Places.SHARED_HEALTH, accent, shared .. "Health")
        local power = barColors(look, "power", Places.SHARED_POWER, accent, shared .. "Power")
        local cast = barColors(look, "cast", "UnitFrames:casts.fill", accent)
        for _, one in ipairs({ { health, 13, 18, 0.8 }, { power, 33, 10, 0.9 }, { cast, 49, 14, 0.6 } }) do
            Tints.Blend(canvas, BACK, LEFT, one[2], wide, one[3], { under = true })
            bar(canvas, light, look, one[1], LEFT, one[2], math.floor(wide * one[4]), one[3])
        end
        Tints.Blend(canvas, accent, LEFT, 70, wide, 8)
        canvas.Done()
        light.Done()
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
