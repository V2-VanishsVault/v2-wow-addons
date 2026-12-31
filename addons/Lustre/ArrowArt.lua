-- Draws one arrow of ours (ADR-0113): a black outline, the metal and the gem, three gray pictures on top of each
-- other, colored here and turned together. Every arrow of Lustre is drawn with this, wherever it points.
--
--   local arrow = ns.ArrowArt.Attach(host, { layer = "ARTWORK", level = 1 })
--       An arrow in the middle of a frame, hidden until it has an angle. level = how many frame levels above
--       the host (1 when left out). arrow.frame is ours: anchor or scale it as you like.
--   arrow.SetLook(look)      look = { set, shape, metal, gem, size, view }, as ns.Arrows.Look gives it.
--                            view = "tilted": seen from the side (ArrowTilt.lua), else from above
--   arrow.SetHeight(units)   how tall the arrow is at size 1, from its point to its foot
--   arrow.SetAngle(radians)  0 points up, more turns it to the left, as GetPlayerFacing and SetRotation count.
--                            nil hides it. A secret angle is passed on, never read: then it is seen from
--                            above, because lying down needs its sine. Fine to call every frame.
--   arrow.SetShown(shown)    false hides it whatever the angle; true shows it once there is one
--   arrow.Release()          takes it off its host. The game cannot delete a frame, so the next Attach gets it.
--                            Do not use the arrow after this.
local _, ns = ...
if not ns.me then
    return
end

local Tints = ns.Tints
local Art = {}
ns.ArrowArt = Art

--- The three sets and the seven shapes, as the page lists them. An id is saved in the player's settings.
Art.SETS = {
    { id = "modern", label = "Modern" },
    { id = "gilded", label = "Gilded" },
    { id = "flat", label = "Flat" },
}
Art.SHAPES = {
    { id = "arrow", label = "Plain" }, -- the one without a gem
    { id = "round", label = "Round" },
    { id = "teardrop", label = "Teardrop" },
    { id = "diamond", label = "Diamond" },
    { id = "trillion", label = "Trillion" },
    { id = "star", label = "Star" },
    { id = "heart", label = "Heart" },
}

--- How an arrow that shows the way is seen. The player's own arrow on a map is always seen from above, as the map is.
Art.VIEWS = { { id = "tilted", label = "Tilted" }, { id = "above", label = "From above" } }

local LAYERS = { "outline", "metal", "gem" }
local FILLS = 200 / 256 -- how much of its picture an arrow fills
local FALLBACK = { set = "modern", shape = "round", metal = "metal:silver", gem = "gem:sapphire" }

local label = { set = {}, shape = {} }
for _, one in ipairs(Art.SETS) do
    label.set[one.id] = one.label
end
for _, one in ipairs(Art.SHAPES) do
    label.shape[one.id] = one.label
end

-- Our own metals and gems, saved as "metal:silver" and "gem:ruby". Every other color is a word of Tints.lua.
local own = {}
local function materials(kind, list)
    local out = {}
    for i, one in ipairs(list) do
        local r, g, b = string.match(one.hex, "(%x%x)(%x%x)(%x%x)")
        local color = { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
        out[i] = { word = kind .. ":" .. one.key, name = one.label, stops = { color } }
        own[out[i].word] = out[i]
    end
    return out
end
--- { word, name, stops = { color } } for each.
Art.METALS = materials("metal", ns.ArrowColors.metals)
Art.GEMS = materials("gem", ns.ArrowColors.gems)

function Art.HasGem(shape)
    return shape ~= "arrow"
end

--- The one color a saved word stands for, as r, g, b. A gradient gives its middle: a color that runs over a
--- turning picture would stay behind. part = "metal" or "gem", for a word we do not know.
function Art.Color(word, part)
    local found = own[word]
    local stops = found and found.stops or Tints.Stops(word) or own[FALLBACK[part]].stops
    return Tints.At(stops, 0.5)
end

local function colorName(word, part)
    local found = own[word] or not Tints.Stops(word) and own[FALLBACK[part]]
    return found and found.name or Tints.Label(word)
end

--- A look in words: "Modern Round, Silver with Sapphire".
function Art.Label(look)
    local set, shape = label.set[look.set] or label.set.modern, label.shape[look.shape] or label.shape.round
    local words = set .. " " .. shape .. ", " .. colorName(look.metal, "metal")
    if Art.HasGem(look.shape) then
        words = words .. " with " .. colorName(look.gem, "gem")
    end
    return words
end

-- The outlines are shared: one for a set's shapes with a gem and one for its plain arrow, the same for Gilded and Flat.
local function file(set, shape, layer)
    if layer == "outline" then
        return "arrows/"
            .. (set == "modern" and "modern" or "drawn")
            .. (shape == "arrow" and "-arrow" or "")
            .. "-outline"
    end
    return "arrows/" .. set .. "-" .. shape .. "-" .. layer
end

local spare = {}

local function build(host)
    local frame = CreateFrame("Frame", nil, host)
    frame:EnableMouse(false)
    frame:Hide()
    local arrow, layers = { frame = frame }, {}
    for i, name in ipairs(LAYERS) do
        layers[i] = frame:CreateTexture(nil, "ARTWORK", nil, i)
        layers[i]:SetAllPoints(frame)
        layers[name] = layers[i]
    end
    local outline, metal, gem = layers.outline, layers.metal, layers.gem
    local height, size = 32, 1
    local wanted, pointed, angle = true, false, nil -- angle: the last one, when it may be compared
    local secret, isSecret, layerName = nil, false, "ARTWORK" -- secret: the last one, when it may not; never tested
    local lying -- the arrow seen from the side, made when one is first wanted
    local tilted, lies, hasGem = false, false, true -- lies: that one shows now

    local function resize()
        local side = height * size / FILLS
        frame:SetSize(side, side)
        if tilted then
            lying.SetSide(side)
        end
    end
    local function show()
        frame:SetShown(wanted and pointed)
    end

    local function turn(radians)
        outline:SetRotation(radians)
        metal:SetRotation(radians)
        gem:SetRotation(radians)
    end

    -- Turns what shows. The other one is turned when it shows again.
    local function point()
        if lies then
            lying.SetAngle(angle)
            return
        end
        if isSecret then
            turn(secret)
        elseif angle then
            turn(angle)
        end
    end

    local function lie(on)
        lies = on
        outline:SetShown(not on)
        metal:SetShown(not on)
        gem:SetShown(not on and hasGem)
        if lying then
            lying.SetShown(on)
        end
    end

    function arrow.SetLook(look)
        local set = label.set[look.set] and look.set or FALLBACK.set
        local shape = label.shape[look.shape] and look.shape or FALLBACK.shape
        for _, name in ipairs(LAYERS) do
            if name ~= "gem" or Art.HasGem(shape) then
                -- Trilinear: the pictures are 256 pixels and often drawn at 30.
                layers[name]:SetTexture(ns.Texture(file(set, shape, name)), "CLAMP", "CLAMP", "TRILINEAR")
            end
        end
        metal:SetVertexColor(Art.Color(look.metal, "metal"))
        gem:SetVertexColor(Art.Color(look.gem, "gem"))
        hasGem = Art.HasGem(shape)
        size = type(look.size) == "number" and look.size or 1
        tilted = look.view == "tilted"
        if tilted then
            lying = lying or ns.ArrowTilt.New(frame)
            lying.SetLayer(layerName)
            local with = hasGem or nil
            lying.SetLook({
                outline = ns.Texture(file(set, shape, "outline")),
                -- With a gem always the same body: the hole drawn for each gem would show beside the setting.
                metal = ns.Texture(file(set, hasGem and "diamond" or shape, "metal")),
                seat = with and ns.Texture("arrows/seat-" .. set .. "-metal"),
                shape = with and ns.Texture(file("flat", shape, "gem")),
                stone = with and ns.Texture("arrows/cut-" .. shape .. "-gem"),
                spot = with and ns.Texture("arrows/spot"),
            }, { Art.Color(look.metal, "metal") }, with and { Art.Color(look.gem, "gem") }, shape)
        end
        resize()
        lie(tilted and angle ~= nil)
        point()
    end

    function arrow.SetHeight(units)
        height = units
        resize()
    end

    function arrow.SetAngle(radians)
        if issecretvalue(radians) then
            angle, secret, isSecret = nil, radians, true
        elseif type(radians) ~= "number" then
            if pointed then
                pointed = false
                show()
            end
            return
        elseif pointed and radians == angle then
            return
        else
            angle, secret, isSecret = radians, nil, false
        end
        if lies ~= (tilted and angle ~= nil) then
            lie(not lies)
        end
        point()
        if not pointed then
            pointed = true
            show()
        end
    end

    function arrow.SetShown(shown)
        wanted = shown == true
        show()
    end

    function arrow.Release()
        frame:Hide()
        frame:ClearAllPoints()
        frame:SetScale(1)
        frame:SetParent(UIParent)
        spare[#spare + 1] = arrow
    end

    -- For Attach only.
    function arrow.Reset(layer)
        height, size, wanted, pointed = 32, 1, true, false
        angle, secret, isSecret = nil, nil, false
        layerName, tilted = layer, false
        lie(false)
        for i, name in ipairs(LAYERS) do
            layers[name]:SetDrawLayer(layer, i)
        end
        resize()
        show()
    end
    return arrow
end

function Art.Attach(host, o)
    local arrow = table.remove(spare) or build(host)
    arrow.Reset(o and o.layer or "ARTWORK")
    local frame = arrow.frame
    frame:SetParent(host)
    frame:SetFrameLevel(host:GetFrameLevel() + (o and o.level or 1))
    frame:SetPoint("CENTER", host, "CENTER", 0, 0)
    return arrow
end
