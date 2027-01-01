-- The color of a border, a portrait ring or a portrait image, as one saved word (ADR-0107):
--   "accent"                  DaylightUI's accent, its gradient too
--   "daylight"                the color DaylightUI gives the thing itself (elites, rares, your own dragon)
--   "color:<family>:<step>"   one shade of the V2 Color Palette
--   "gradient:<key>"          one of our V2 gradients (Data/Gradients.lua)
-- With ":invert" at its end a word means the same colors in the other order.
-- A word we do not know, from a newer version perhaps, counts as the default; it stays saved.
-- Also here: drawing colors on the options pages (Canvas, Blend, Strip).
local _, ns = ...
if not ns.me then
    return
end

local API, Style = ns.API, ns.DUI.Style
local Tints = {}
ns.Tints = Tints

-- The shades offered, dark to light, by their name in the palette: the same as SHOWN_STEPS in Swatches.lua.
-- The other steps are too dark or too light to be picked (the owner's wish).
Tints.STEPS = { "30", "40", "50", "60", "70" }

local ACCENT, DAYLIGHT = "accent", "daylight"
local INVERT = ":invert"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local familyLabel, stepIndex, gradientByKey = {}, {}, {}
for _, family in ipairs(ns.Palette.families) do
    familyLabel[family.name] = family.label
end
for i, step in ipairs(ns.Palette.steps) do
    stepIndex[step] = i
end
for _, gradient in ipairs(ns.GradientData.gradients) do
    gradientByKey[gradient.key] = gradient
end

local function shade(family, step)
    local list, i = ns.Palette.hex[family], stepIndex[step]
    local hex = list and i and list[i]
    local r, g, b = string.match(hex or "", "(%x%x)(%x%x)(%x%x)$")
    if r then
        return { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
    end
end

-- An internal of DaylightUI: checked, and an error in it counts as no answer.
local function ask(name)
    local fn = type(Style) == "table" and Style[name]
    if type(fn) ~= "function" then
        return nil
    end
    local ok, a, b, c = ns.Try(fn)
    if ok then
        return a, b, c
    end
end

--- DaylightUI's accent as a list of colors, left to right. One color when it is no gradient, or when the
--- internals that tell are gone.
function Tints.Accent()
    local lo, hi = ask("AccentPair")
    if type(lo) == "table" and type(hi) == "table" then
        local stops = ask("AccentStops")
        if type(stops) == "table" and #stops >= 2 then
            return stops
        end
        return { lo, hi }
    end
    local r, g, b = API.Accent()
    return { { r, g, b } }
end

--- The colors of a class ("MAGE", or none for the player's) in DaylightUI's order: its pair for the class (an
--- internal), else its one class color. nil when the class cannot be read.
function Tints.ClassPair(class)
    if class == nil then
        class = select(2, UnitClass("player"))
    end
    if type(class) == "nil" or issecretvalue(class) then
        return nil
    end
    local gradients = ns.DUI.Gradients
    local pair = type(gradients) == "table" and gradients.PaintRGB
    if type(pair) == "function" then
        local ok, lo, hi = ns.Try(pair, class)
        if ok and type(lo) == "table" and type(hi) == "table" and type(lo[1]) == "number" then
            return { lo, hi }
        end
    end
    local r, g, b = API.ClassColor(class)
    return type(r) == "number" and { { r, g, b } } or nil
end

--- A saved word without its direction, and whether it runs the other way round.
function Tints.Split(code)
    if type(code) == "string" and string.sub(code, -#INVERT) == INVERT then
        return string.sub(code, 1, -#INVERT - 1), true
    end
    return code, false
end

--- The same word, running the other way round or not.
function Tints.Turn(code, inverted)
    return (Tints.Split(code)) .. (inverted and INVERT or "")
end

--- The same colors in the other order.
function Tints.Reversed(stops)
    local out = {}
    for i, color in ipairs(stops) do
        out[#stops + 1 - i] = color
    end
    return out
end

--- The colors a saved word stands for, left to right (or top to bottom), or nil for "daylight" and for a
--- word we do not know.
function Tints.Stops(code)
    local word, inverted = Tints.Split(code)
    if inverted then
        local stops = Tints.Stops(word)
        return stops and Tints.Reversed(stops)
    end
    if code == ACCENT then
        return Tints.Accent()
    end
    if type(code) ~= "string" then
        return nil
    end
    local family, step = string.match(code, "^color:([^:]+):([^:]+)$")
    if family then
        local color = shade(family, step)
        return color and { color }
    end
    local gradient = gradientByKey[string.match(code, "^gradient:(.+)$") or ""]
    return gradient and gradient.stops
end

--- The same, but never nil: an unknown word gives the accent.
function Tints.StopsOrAccent(code)
    return Tints.Stops(code) or Tints.Accent()
end

--- True when a color among these is red, orange or pink: easy to take for DaylightUI's threat warning.
function Tints.LooksLikeThreat(stops)
    for _, color in ipairs(stops) do
        local r, g, b = color[1], color[2], color[3]
        local most, least = math.max(r, g, b), math.min(r, g, b)
        local spread = most - least
        -- Red leads. Green up to 0.62 of the way to it is orange, before gold; blue up to 0.75 is pink.
        if r == most and most > 0.35 and spread > 0.35 * most then
            if (g - least) / spread <= 0.62 and (b - least) / spread <= 0.75 then
                return true
            end
        end
    end
    return false
end

--- True when two lists hold the same colors. DaylightUI hands out new tables for the same accent.
function Tints.Same(a, b)
    if a == b then
        return true
    end
    if not (a and b) or #a ~= #b then
        return false
    end
    for i, color in ipairs(a) do
        for j = 1, 3 do
            if color[j] ~= b[i][j] then
                return false
            end
        end
    end
    return true
end

--- The color at a spot along a list, 0 to 1, as three numbers.
function Tints.At(stops, spot)
    if #stops == 1 or spot ~= spot then -- (0 / 0 is not equal to itself, and is no spot)
        return stops[1][1], stops[1][2], stops[1][3]
    end
    local at = math.max(0, math.min(1, spot)) * (#stops - 1)
    local i = math.min(#stops - 1, math.floor(at) + 1)
    local a, b, f = stops[i], stops[i + 1], at - (i - 1)
    return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f
end

--- What the pages call a saved word.
function Tints.Label(code)
    local word, inverted = Tints.Split(code)
    if inverted then
        return Tints.Label(word) .. ", inverted"
    end
    if code == DAYLIGHT then
        return "DaylightUI's color"
    end
    local family, step = string.match(code or "", "^color:([^:]+):([^:]+)$")
    if family and shade(family, step) then
        return familyLabel[family] .. " " .. step
    end
    local gradient = gradientByKey[string.match(code or "", "^gradient:(.+)$") or ""]
    return gradient and gradient.name or "Accent color"
end

--- Colors a gray picture, the first color on top as on every ring and circle. The game blends two colors on one
--- texture, so a gradient shows its first and last.
function Tints.Paint(texture, stops)
    local first, last = stops[1], stops[#stops]
    if #stops == 1 then
        texture:SetVertexColor(first[1], first[2], first[3], 1)
        return
    end
    texture:SetVertexColor(1, 1, 1, 1)
    -- (The game's order is bottom, then top.)
    texture:SetGradient(
        "VERTICAL",
        CreateColor(last[1], last[2], last[3], 1),
        CreateColor(first[1], first[2], first[3], 1)
    )
end

--- Pairs of neighboring colors, as a strip takes them.
function Tints.Pieces(stops)
    if #stops == 1 then
        return { { stops[1], stops[1] } }
    end
    local pieces = {}
    for i = 1, #stops - 1 do
        pieces[i] = { stops[i], stops[i + 1] }
    end
    return pieces
end

--- A frame's pool of textures: Take gives the next one, Done hides those left over from last time.
function Tints.Canvas(frame, layer)
    local canvas, textures, used = {}, {}, 0
    -- under = true: below everything else on this canvas. The game does not say which of two textures on one level it
    -- draws first, whatever order they were made in, so what lies under another one must say so.
    function canvas.Take(file, under)
        used = used + 1
        local texture = textures[used]
        if not texture then
            texture = frame:CreateTexture(nil, layer or "ARTWORK")
            textures[used] = texture
        end
        texture:SetDrawLayer(layer or "ARTWORK", under and -1 or 0)
        texture:SetTexture(file or WHITE)
        texture:SetTexCoord(0, 1, 0, 1)
        texture:SetVertexColor(1, 1, 1, 1)
        for corner = 1, 4 do
            texture:SetVertexOffset(corner, 0, 0)
        end
        texture:ClearAllPoints()
        texture:Show()
        return texture
    end
    function canvas.Done()
        for i = used + 1, #textures do
            textures[i]:Hide()
        end
        used = 0
    end
    canvas.frame = frame
    return canvas
end

--- Fills a rectangle (from the frame's top left corner) with colors blending into each other: a list, or
--- "accent". The game blends two colors per texture, so five colors are four textures side by side.
--- o: texture, vertical (bottom to top), alpha, lean, leanLeft = how far the right and the left end lean, in units;
--- reach = the share of the texture that shows, from the left, for the fill of a bar that is not full (not with
--- vertical); under = true when something else on this canvas lies over it.
function Tints.Blend(canvas, colors, left, top, width, height, o)
    o = o or {}
    local alpha, lean, reach = o.alpha or 1, o.lean or 0, o.reach or 1
    local leanLeft = o.leanLeft or 0
    local count = colors == "accent" and 1 or math.max(1, #colors - 1)
    for i = 1, count do
        local texture = canvas.Take(o.texture, o.under)
        local from, to = (i - 1) / count, i / count
        local low, high = 0, 1 -- the part of the height this piece covers, from the bottom
        if o.vertical then
            low, high = from, to
            texture:SetPoint("TOPLEFT", canvas.frame, "TOPLEFT", left, -(top + height * (1 - to)))
            texture:SetSize(width, height / count)
            texture:SetTexCoord(0, 1, 1 - to, 1 - from)
        else
            local x, right = math.floor(width * from), math.floor(width * to)
            texture:SetPoint("TOPLEFT", canvas.frame, "TOPLEFT", left + x, -top)
            texture:SetSize(right - x, height)
            texture:SetTexCoord(from * reach, to * reach, 0, 1)
        end
        if colors == "accent" then
            API.PaintAccent(texture, alpha, o.vertical and "VERTICAL" or "HORIZONTAL")
        else
            local a, b = colors[i], colors[i + 1] or colors[i]
            texture:SetGradient(
                o.vertical and "VERTICAL" or "HORIZONTAL",
                CreateColor(a[1], a[2], a[3], alpha),
                CreateColor(b[1], b[2], b[3], alpha)
            )
        end
        -- Corners 1 and 2 are the upper and lower left one, 3 and 4 the right ones. The top reaches out, or the foot
        -- when the lean is below 0.
        local function back(by, share)
            return by > 0 and by * (1 - share) or -by * share
        end
        if leanLeft ~= 0 and (o.vertical or i == 1) then
            texture:SetVertexOffset(1, back(leanLeft, high), 0)
            texture:SetVertexOffset(2, back(leanLeft, low), 0)
        end
        if lean ~= 0 and (o.vertical or i == count) then
            texture:SetVertexOffset(3, -back(lean, high), 0)
            texture:SetVertexOffset(4, -back(lean, low), 0)
        end
    end
end

--- How the left and the right end of an enemy's nameplate lean, as shares of its height, from DaylightUI's settings.
--- Above 0 the upper corner is out, below 0 the lower one. Friendly nameplates have straight ends there.
function Tints.PlateLean()
    local function get(path)
        return API.GetSetting("Nameplates", path)
    end
    local lean = get("slantAngle")
    lean = type(lean) == "number" and lean > 0 and lean or 0.6
    local function at(on, flipped)
        return get(on) == true and (get(flipped) == true and -lean or lean) or 0
    end
    return at("slantLeft", "slantUnderLeft"), at("slant", "slantUnder")
end

--- A strip painted from pieces, each { from, to }. strip.Set(pieces) paints it again.
function Tints.Strip(parent, width, height, pieces)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(width, height)
    local canvas = Tints.Canvas(frame)
    function frame.Set(list)
        for i, piece in ipairs(list) do
            local left = math.floor(width * (i - 1) / #list)
            local right = math.floor(width * i / #list)
            Tints.Blend(canvas, piece, left, 0, right - left, height)
        end
        canvas.Done()
    end
    if pieces then
        frame.Set(pieces)
    end
    return frame
end
