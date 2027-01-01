-- The pictures of whole looks for the Presets page (docs/plan/presets.md): the small one on a tile, and the example
-- above the page. Both are drawn with the pieces of our other pages, from what a look says, never from the settings:
-- a look can be seen before it is used. What a look leaves to DaylightUI is drawn plain.
local _, ns = ...
if not ns.me or not ns.PresetRules or not ns.PageKit then
    return
end

local Tints, Rules = ns.Tints, ns.PresetRules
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

-- The colors of a place, left to right. other = what stands for a choice of DaylightUI's that only it can draw.
local function placeColors(look, id, other)
    local picked = look.set["place:" .. id]
    local found = picked and picked.gradient and gradient(picked.gradient)
    if found then
        return ns.Places.StopsOf(found, picked.invert)
    elseif picked and picked.stops then
        return picked.stops
    elseif picked and picked.color then
        return { picked.color }
    end
    return other
end

--- The colors of a look's accent, left to right. Its default is the gradient of the class.
function Picture.Accent(look)
    return placeColors(look, "accent", nil) or look.set["place:accent"] and Tints.Accent() or classColors()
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

--- For Kit.TileRow's paint: a border, a bar and the colors of tile.look.
function Picture.Tile(item, tile, each)
    local look = tile.look
    local accent = Picture.Accent(look)
    if item.look == look and item.each == each and Tints.Same(item.accent, accent) then
        return
    end
    item.look, item.each, item.accent = look, each, accent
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
    bar(item.canvas, item.light, look, accent, left, 7, room, 18)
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
        local wide = RIGHT - LEFT
        local health = ns.Presets.PartIsOn("health") and placeColors(look, "UnitFrames:colors.health") or classColors()
        Tints.Blend(canvas, BACK, LEFT, 17, wide, 20, { under = true })
        bar(canvas, light, look, health, LEFT, 17, math.floor(wide * 0.8), 20)
        Tints.Blend(canvas, BACK, LEFT, 43, wide, 14, { under = true })
        local casts = placeColors(look, "UnitFrames:casts.fill", accent)
        bar(canvas, light, look, casts, LEFT, 43, math.floor(wide * 0.6), 14)
        Tints.Blend(canvas, accent, LEFT, 66, wide, 9)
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
