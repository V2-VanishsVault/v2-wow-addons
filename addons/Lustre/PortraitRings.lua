-- Portrait rings on DaylightUI's unit and party frames (ADR-0107). DaylightUI keeps the ring's size, place and
-- shape; we draw our own over its place, in up to five colors, the first one on top. DaylightUI's ring stays where it
-- is, clear. Its threat band and pulse lie over our colors and stay DaylightUI's.
-- We claim the ring (me.Paint with owns) only while a style is picked; DaylightUI paints its own again when
-- the claim ends. An error takes the claim back too (ns.ringsError).
-- "Brushed metal" (ADR-0119) is the Bevel ring in the metal's own color with one of the faces of Metal.lua over it, cut
-- to the ring by the ring's own picture.
local _, ns = ...
if not ns.me then
    return
end

local me, API, DUI, Tints, Metal, Looks = ns.me, ns.API, ns.DUI, ns.Tints, ns.Metal, ns.PortraitLooks
local Rings = { ready = type(me.Paint) == "function" }
ns.PortraitRings = Rings

-- What the studs can be made of. "tint": one picked color, the setting "studsColor".
local MATERIALS = {
    { id = "steel", label = "Steel" },
    { id = "gold", label = "Gold" },
    { id = "iron", label = "Iron" },
    { id = "tint", label = "Your color" },
}

local function material()
    local id = ns.Get("studs")
    for _, one in ipairs(MATERIALS) do
        if one.id == id then
            return id
        end
    end
    return "steel"
end

--- The picture of a metal's face. They are in a folder of their own.
function Rings.FaceFile(face)
    return (string.gsub(ns.Texture("metal/" .. face), "/", "\\"))
end

--- The rows for a metal or a gemstone and its finish, for one of our settings that holds a face's key. Also for the
--- images (PortraitPage.lua). option.look(id): the picture of a tile, as Rings.Picture takes it.
function Rings.MetalOptions(key)
    local function face()
        return Metal.Known(ns.Get(key))
    end
    local function row(kind, label)
        return {
            id = kind,
            key = key,
            label = label,
            choices = function()
                local out = {}
                for _, one in ipairs(Metal.Metals()) do
                    if one.kind == kind then
                        out[#out + 1] = one
                    end
                end
                return out
            end,
            get = function()
                return Metal.MetalOf(face())
            end,
            set = function(id)
                local new = Metal.InMetal(face(), id)
                if new then
                    ns.Set(key, new)
                end
            end,
            look = function(id)
                return { face = Metal.InMetal(face(), id) }
            end,
        }
    end
    return {
        row("metal", "Metal"),
        row("gem", "Gemstone"),
        {
            id = "finish",
            key = key,
            label = "Finish",
            choices = function()
                return Metal.Finishes(face())
            end,
            get = face,
            set = function(id)
                ns.Set(key, id)
            end,
            look = function(id)
                return { face = id }
            end,
        },
    }
end

--- The styles, in the page's order. id is saved in our setting "ring"; art (or id) is part of the texture names:
--- ring-<art>-<round|square|angled>-<thin|normal|thick>. color: it takes the Ring color.
--- options: what else can be picked for it, each { id, label, choices() -> { { id, label } }, get() -> id, set(id),
--- key = the setting set saves, look(id) = the third value Rings.Picture's Set takes to show that choice },
--- or { id, label, color = the setting that holds a color word, hidden() }.
Rings.STYLES = {
    { id = "bevel", label = "Bevel", desc = "One rounded band, lit from the top.", color = true },
    { id = "twin", label = "Twin", desc = "Two thin rings with a dark gap.", color = true },
    { id = "rope", label = "Rope", desc = "A twisted cord.", color = true },
    { id = "gem", label = "Gem", desc = "Cut stones all the way round.", color = true },
    {
        id = "studs",
        art = "studbed",
        label = "Studs",
        desc = "A smooth ring set with metal studs.",
        color = true,
        options = {
            {
                id = "studs",
                key = "studs",
                label = "Studs",
                choices = function()
                    return MATERIALS
                end,
                get = material,
                set = function(id)
                    ns.Set("studs", id)
                end,
                look = function(id)
                    return { studs = id, studsColor = { Tints.At(Tints.StopsOrAccent(ns.Get("studsColor")), 0.5) } }
                end,
            },
            {
                id = "studsColor",
                label = "Stud color",
                color = "studsColor",
                hidden = function()
                    return material() ~= "tint"
                end,
            },
        },
    },
}
if Metal and Metal.ready then
    Rings.STYLES[#Rings.STYLES + 1] = {
        id = "metal",
        art = "bevel",
        label = "Brushed metal",
        desc = "Metal or a gemstone, with light that runs round it.",
        color = false,
        options = Rings.MetalOptions("ringMetal"),
    }
end
local BY_ID = {}
for _, style in ipairs(Rings.STYLES) do
    BY_ID[style.id] = style
end

local KINDS = { "unit", "party" }
local SHAPES = { [""] = "round", ["square-"] = "square", ["angled-l-"] = "angled", ["angled-r-"] = "angled-r" }
local WIDTHS = { thin = true, normal = true, thick = true }

--- Shape and width, from the name of the art DaylightUI picked for this frame (frame.ringFile, an internal).
--- Both of its portrait looks take the same art of ours. nil for a hairline, none, and a wide or tall box.
function Rings.Spot(file)
    if type(file) ~= "string" then
        return nil
    end
    local name = string.match(file, "([^\\/]+)$") or ""
    local shape, rest = string.match(name, "^portrait%-(.-)band(.-)%.png$")
    if shape then
        local width = string.match(rest, "^%-(%a+)") or "normal"
        if width == "smooth" then
            width = "normal"
        end
        shape = SHAPES[shape]
        return shape and WIDTHS[width] and shape or nil, width
    end
    local width
    shape, width = string.match(name, "^socket%-(.-)ring%-(%a+)%.png$")
    shape = shape and SHAPES[shape]
    return shape and WIDTHS[width] and shape or nil, width
end

---------------------------------------------------------------------------------------------------
-- The ring: slices, one per step of the gradient
---------------------------------------------------------------------------------------------------

-- A texture's gradient has two colors, so a gradient of n colors is drawn as n - 1 slices of the ring, stacked from
-- the bottom up. Each shows its own part of the art and starts on the line where the one below ends: the light and
-- shade run on, and no pixel is drawn twice or left out. The slices take their place from DaylightUI's texture.
-- SHARE: how much of the art's height our ring fills, its outline included. The first and the last color land on the
-- ring's own ends. A flat ring (shape nil) fills its image edge to edge.
local SHARE = { round = 0.625, straight = 0.555 }
-- INSET: the rim itself is dark, so the two end colors would hardly be seen on it. They are reached this far in (a
-- share of the ring's height), on the middle of its band; the rim goes a little past them.
local INSET = 0.06
local OUTER = 0.6 -- the ring's outer diameter, as a share of its art
-- DaylightUI's ring texture -> its slices. gate: the frame they are on. A gradient ignores SetAlpha, so what is to
-- fade or hide them has to do it to that frame. It is at the ring's own level: draw layers decide what is on top.
local slicesOf = setmetatable({}, { __mode = "k" })

-- The art's height and one screen pixel, in the ring's own units. nil when the size can't be read (a secret value).
local function measure(ring)
    local h, scale = ring:GetHeight(), ring:GetEffectiveScale()
    if issecretvalue(h) or issecretvalue(scale) or h <= 0 or scale <= 0 then
        return nil
    end
    local _, high = GetPhysicalScreenSize()
    return h, 768 / (scale * high)
end

-- What a slice's edge hangs on, at a height given as a share of the ring's: the ring and an offset in whole screen
-- pixels. With a secret size there is no offset to work out: the end of an unseen status bar as tall as the ring
-- stands there instead, and the client places it.
local function lineAt(set, ring, i, at)
    if at <= 0 or at >= 1 then
        return ring, at <= 0 and "BOTTOM" or "TOP", 0
    end
    local h, one = measure(ring)
    if h then
        return ring, "BOTTOM", math.floor(at * h / one + 0.5) * one
    end
    set.lines = set.lines or {}
    local bar = set.lines[i]
    if not bar then
        bar = CreateFrame("StatusBar", nil, set.gate)
        bar:SetAllPoints(ring)
        bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        bar:SetOrientation("VERTICAL")
        bar:SetMinMaxValues(0, 1)
        bar:SetAlpha(0)
        set.lines[i] = bar
    end
    bar:SetValue(at)
    return bar:GetStatusBarTexture(), "TOP", 0
end

-- A little past color a, away from b.
local function beyond(a, b, by)
    local out = {}
    for i = 1, 3 do
        out[i] = math.max(0, math.min(1, a[i] + (a[i] - b[i]) * by))
    end
    return CreateColor(out[1], out[2], out[3], 1)
end

-- What is drawn: the style, its colors as color objects from the bottom up, and the studs. Made once: a frame is
-- painted often. stops: a list, the first on top. metal: a stud material; tint: { r, g, b } for "tint". face: the key
-- of a metal's face.
local function newLook(style, stops, metal, tint, face)
    local look = { style = style, metal = metal, tint = metal == "tint" and tint or nil, face = face, colors = {} }
    local n = #stops
    for i = 1, n do
        local c = stops[n + 1 - i]
        look.colors[i] = CreateColor(c[1], c[2], c[3], 1)
    end
    if n > 1 then
        local by = INSET * (n - 1) / (1 - INSET * (n - 1))
        look.first = beyond(stops[n], stops[n - 1], by)
        look.last = beyond(stops[1], stops[2], by)
    end
    return look
end

local function hideSlices(ring)
    local set = slicesOf[ring]
    if set then
        set.gate:Hide()
    end
end

local function paintSlices(ring, look, shape, file, mirror)
    hideSlices(ring)
    ring:SetVertexColor(1, 1, 1, 0)
    -- "No background" hides DaylightUI's ring: follow it. Never Show() it here.
    if not ring:IsShown() then
        return
    end
    local parent, set = ring:GetParent(), slicesOf[ring]
    if not set then
        set = { gate = CreateFrame("Frame", nil, parent) }
        set.gate:SetAllPoints(parent)
        set.gate:EnableMouse(false)
        slicesOf[ring] = set
    end
    set.gate:SetFrameLevel(parent:GetFrameLevel())
    set.gate:Show()
    local colors = look.colors
    local n = math.max(1, #colors - 1)
    local share = not shape and 1 or shape == "round" and SHARE.round or SHARE.straight
    local h, one = measure(ring)
    local soft = shape and (h and one / h or 0.012) or 0 -- the art's smoothed rim, past the ring's ends
    local layer, step = ring:GetDrawLayer()
    if look.face then
        step = step - 1 -- the face and its brushing go over it, and still under DaylightUI's red
    end
    local function edge(i) -- 0 to n, from the bottom
        return (1 - share) / 2 + share * i / n + (i == 0 and -soft or i == n and soft or 0)
    end
    for i = 1, math.max(n, #set) do
        local tex = set[i]
        if not tex then
            tex = set.gate:CreateTexture(nil, layer, nil, step)
            set[i] = tex
        end
        if i <= n then
            local from, to = edge(i - 1), edge(i)
            local a, ap, ay = lineAt(set, ring, i, from)
            local b, bp, by = lineAt(set, ring, i + 1, to)
            if h then -- the lines as drawn, on whole pixels: the art is cut right there
                from = ap == "BOTTOM" and ay / h or from
                to = bp == "BOTTOM" and by / h or to
            end
            tex:SetDrawLayer(layer, step)
            tex:SetTexture(file)
            tex:SetTexCoord(mirror and 1 or 0, mirror and 0 or 1, 1 - to, 1 - from)
            tex:ClearAllPoints()
            tex:SetPoint("BOTTOMLEFT", a, ap .. "LEFT", 0, ay)
            tex:SetPoint("TOPRIGHT", b, bp .. "RIGHT", 0, by)
            tex:SetGradient(
                "VERTICAL",
                shape and i == 1 and look.first or colors[i],
                shape and i == n and look.last or colors[i + 1] or colors[i]
            )
            tex:SetShown(to > from) -- a ring of a few pixels has no room for every slice
        else
            tex:Hide()
        end
    end
end

---------------------------------------------------------------------------------------------------
-- The metal: a face and its brushing over the slices, on the same frame. Two masks cut them to the ring's band and
-- leave its dark outline free. Both are the ring's own picture, one a little smaller, so that its outer edge falls on
-- the band's, and one a little larger, for the opening. All of it is done with the pictures' coordinates: every piece
-- takes DaylightUI's size and place, so nothing is measured and a secret size does no harm.
---------------------------------------------------------------------------------------------------

-- From scripts/ring-textures.ts, as shares of half the picture: the outline's width, the outside of a straight-sided
-- ring, and each width's opening as a share of the outside.
local RIM = { round = 0.025, straight = 0.023 }
local STRAIGHT = 0.6 * 0.886
local OPENING = { thin = 0.85, normal = 0.772, thick = 0.68 }
local FACE_ALPHA = 0.8 -- some of the bevel below shows through, so the band stays rounded
local FACE_SHARE = 0.64 -- the face is laid over this much of the ring's picture: the ring and a little more
local BRUSH, BRUSH_MIN = 512, 3 -- the brushing's side in texels, and the least band in pixels it is drawn on
local CLAMP = "CLAMPTOBLACKADDITIVE" -- clear beyond the picture's edge

-- Shows a picture as if it were zoom times as large, its middle in place.
local function zoomTo(tex, zoom, mirror)
    local low, high = 0.5 - 0.5 / zoom, 0.5 + 0.5 / zoom
    tex:SetTexCoord(mirror and high or low, mirror and low or high, low, high)
end

local function hideMetal(set)
    for _, tex in ipairs(set.metal or {}) do
        tex:Hide()
    end
end

local function paintMetal(ring, look, shape, width, file, mirror)
    local set = slicesOf[ring]
    if not (look.face and shape and ring:IsShown()) then
        if set then
            hideMetal(set)
        end
        return
    end
    local gate = set.gate
    if not gate.CreateMaskTexture then
        return -- the bevel alone, in the metal's color
    end
    local pieces = set.metal
    if not pieces then
        local layer, step = ring:GetDrawLayer()
        pieces = {}
        set.metal, set.cuts = pieces, {}
        for i = 1, 2 do
            pieces[i] = gate:CreateTexture(nil, layer, nil, step + i - 1)
            pieces[i]:SetAllPoints(ring)
            set.cuts[i] = gate:CreateMaskTexture()
            set.cuts[i]:SetAllPoints(ring)
        end
        for _, tex in ipairs(pieces) do
            tex:AddMaskTexture(set.cuts[1])
            tex:AddMaskTexture(set.cuts[2])
        end
    end
    local ok = true
    for _, cut in ipairs(set.cuts) do
        ok = cut:SetTexture(file, CLAMP, CLAMP) ~= false and ok
    end
    if not ok then
        return hideMetal(set) -- the bevel below it stays, in the metal's color
    end
    local round = shape == "round"
    local out, rim = round and OUTER or STRAIGHT, round and RIM.round or RIM.straight
    local opening = out * OPENING[width]
    zoomTo(set.cuts[1], out / (out + rim), mirror)
    zoomTo(set.cuts[2], opening / (opening - rim), mirror)

    local face, brush = pieces[1], pieces[2]
    face:SetTexture(Rings.FaceFile(look.face), "CLAMP", "CLAMP")
    zoomTo(face, FACE_SHARE) -- never mirrored: the light stays where it is on every ring
    face:SetAlpha(FACE_ALPHA)
    face:Show()
    -- One texel to one pixel, so the hairs are fine on any size. Not when nobody can tell the size.
    local h, one = measure(ring)
    local band = h and (out - opening) / 2 * h / one or 0
    if band >= BRUSH_MIN then
        brush:SetTexture(ns.Texture("metal-brush"), "CLAMP", "CLAMP")
        zoomTo(brush, math.max(1, BRUSH * one / h))
    end
    brush:SetShown(band >= BRUSH_MIN)
end

---------------------------------------------------------------------------------------------------
-- The studs: a texture over the smooth ring that keeps its own metal. One picked color needs a second, untinted
-- white one for the shine. Files: studs-<material>-<shape>-<width>, with "-s" for small portraits.
---------------------------------------------------------------------------------------------------

-- The ring's outer diameter in screen pixels: below SMALL fewer and larger studs, below NONE no studs.
local SMALL, NONE = 42, 22
local studsOf = setmetatable({}, { __mode = "k" }) -- DaylightUI's ring texture -> { studs, gloss }

-- In one frame DaylightUI draws the ring at OVERLAY 0, its red threat band at 2 and a dragon's eyes at 4 and 5. The
-- studs go one step above the red: it can be thinner than our ring and would cut every stud in half. The step is read
-- from the band (portrait.bandArt, an internal). Pinned to the ring, both take its size; in its frame, they fade,
-- scale and hide with the portrait.
local function studsFor(ring, portrait)
    local t = studsOf[ring]
    if not t then
        local layer, step = ring:GetDrawLayer()
        local red = type(portrait) == "table" and portrait.bandArt
        if red then
            local l, s = red:GetDrawLayer()
            step = l == layer and math.max(step, s) or step
        else
            step = step + 2
        end
        t = {}
        for i = 1, 2 do
            t[i] = ring:GetParent():CreateTexture(nil, layer, nil, math.min(7, step + i))
            t[i]:SetAllPoints(ring)
            t[i]:Hide()
        end
        studsOf[ring] = t
    end
    return t[1], t[2]
end

local function hideStuds(ring)
    for _, tex in ipairs(studsOf[ring] or {}) do
        tex:Hide()
    end
end

local function paintStuds(ring, look, shape, width, portrait)
    if look.style.id ~= "studs" or not shape or not ring:IsShown() then
        return hideStuds(ring)
    end
    local h, one = measure(ring)
    local px = h and h * OUTER / one -- nil when it is secret: the normal set of studs then
    if px and px < NONE then
        return hideStuds(ring)
    end
    local studs, gloss = studsFor(ring, portrait)
    -- Never mirrored: the light comes from the upper left, so the right-hand shape has its own art.
    local tail = "-" .. shape .. "-" .. width .. (px and px < SMALL and "-s" or "")
    studs:SetTexture(ns.Texture("studs-" .. look.metal .. tail))
    local tint = look.tint
    if tint then
        studs:SetVertexColor(tint[1], tint[2], tint[3], 1)
        gloss:SetTexture(ns.Texture("studs-gloss" .. tail))
    else
        studs:SetVertexColor(1, 1, 1, 1)
    end
    studs:Show()
    gloss:SetShown(tint ~= nil)
end

local function draw(ring, look, shape, width, flatFile, portrait)
    -- No art of ours fits a flat ring: it keeps its own solid shape and only takes the colors, because DaylightUI
    -- does not color a claimed ring.
    local file, mirror = flatFile, shape == "angled-r"
    if shape then
        local art = look.style.art or look.style.id
        file = ns.Texture(table.concat({ "ring", art, mirror and "angled" or shape, width }, "-"))
    end
    paintSlices(ring, look, shape, file, mirror)
    paintMetal(ring, look, shape, width, file, mirror)
    paintStuds(ring, look, shape, width, portrait)
end

---------------------------------------------------------------------------------------------------
-- The claim
---------------------------------------------------------------------------------------------------

local PLAIN = { 0.35, 0.35, 0.35 } -- the page's picture of DaylightUI's ring, when its color cannot be read

local current -- { look, style, colors, metal, tint, face } shown now
local handles = {}
local taken = false -- another plugin holds the ring of one of our kinds
local drawn = setmetatable({}, { __mode = "k" }) -- DaylightUI's ring textures we have drawn over

local function stop()
    -- A texture can't be deleted: hidden and kept for next time. DaylightUI's own ring is seen again.
    for ring in pairs(drawn) do
        hideSlices(ring)
        hideStuds(ring)
        ring:SetVertexColor(1, 1, 1, 1)
        drawn[ring] = nil
    end
    local old = handles
    handles, current, taken = {}, nil, false
    for _, handle in ipairs(old) do
        API.Off(handle)
    end
end

local guard = ns.Guard("ringsError", function()
    Rings.ready = false
    stop()
end)

local function paint(frame, parts)
    if not current then
        return
    end
    -- A flat ring (a hairline, a wide or tall box) is another texture: the art ring is hidden then, and so must our
    -- pieces on it be, and the other way round. portrait.ringArt and .flat are internals; without them parts.ring is
    -- all we clear.
    local ring = parts.ring
    local portrait = type(parts.portrait) == "table" and parts.portrait or {}
    for _, other in ipairs({ portrait.ringArt or false, portrait.flat or false }) do
        if other and other ~= ring then
            hideSlices(other)
            hideStuds(other)
        end
    end
    if not ring then
        return
    end
    drawn[ring] = true
    local shape, width = Rings.Spot(frame.ringFile)
    draw(ring, current.look, shape, width, frame.ringFile or ring:GetTexture(), portrait)
end

-- Does another plugin hold this kind's ring? DaylightUI refuses our claim then, but would still run our
-- painter over the other's. The public API has no way to ask, so this asks an internal; without it we go on.
local function heldByOther(kind)
    local report = DUI.APIReport
    return type(report) == "table" and type(report.Owned) == "function" and report.Owned(kind, "ring") == true
end

-- The studs as the settings have them: a material, and its color for "tint".
local function studsNow()
    local metal = material()
    return metal, metal == "tint" and { Tints.At(Tints.StopsOrAccent(ns.Get("studsColor")), 0.5) } or nil
end

local function sameColor(a, b)
    return a == b or a and b and Tints.Same({ a }, { b }) or false
end

local refresh = guard(function()
    local style = Rings.ready and BY_ID[ns.Get("ring")] or nil
    if not style or not Looks.Shows("ring") then
        return stop()
    end
    local stops, metal, tint, face
    if style.id == "metal" then
        face = Metal.Known(ns.Get("ringMetal"))
        stops = { Metal.Mean(face) }
    else
        stops = Tints.StopsOrAccent(ns.Get("ringColor"))
    end
    if style.id == "studs" then
        metal, tint = studsNow()
    end
    local was = current
    if was and style == was.style and Tints.Same(stops, was.colors) and metal == was.metal and face == was.face then
        if sameColor(tint, was.tint) then
            return
        end
    end
    stop()
    local colors = {}
    for i, c in ipairs(stops) do
        colors[i] = { c[1], c[2], c[3] }
    end
    current = {
        look = newLook(style, colors, metal, tint, face),
        style = style,
        colors = colors,
        metal = metal,
        tint = tint,
        face = face,
    }
    for _, kind in ipairs(KINDS) do
        if heldByOther(kind) then
            taken = true
        else
            handles[#handles + 1] = me.Paint(kind, guard(paint), { owns = { "ring" } })
        end
    end
end)

--- True when another plugin paints the ring on some of these frames: ours leaves those alone.
function Rings.Taken()
    return taken
end

-- The colors DaylightUI gives the ring of the player's portrait (its setting "Ring color"), the first on top, and
-- which of its files it paints then: "RING_LIT_FILE" for an accent of one color, else "RING_FILE". DaylightUI
-- paints its pairs the other way, their first at the bottom. accent: other colors for the accent than those of now.
local function ownRing(accent)
    local Style, mode = DUI.Style, API.GetSetting("UnitFrames", "player.portraitRing")
    Style = type(Style) == "table" and Style or {}
    local pair
    if mode == "class" then
        pair = Tints.ClassPair()
    elseif mode == "accent" then
        pair = accent or Tints.Accent()
    elseif mode == "daylight" then
        pair = Style.GRADIENT_SHAPE
    elseif mode == "dark" and type(Style.BAND) == "table" and type(Style.BAND_LIT) == "table" then
        pair = { Style.BAND, Style.BAND_LIT }
    end
    if type(pair) == "table" and type(pair[1]) == "table" then
        local lit = mode == "accent" and #pair == 1
        return Tints.Reversed(pair), lit and "RING_LIT_FILE" or "RING_FILE"
    end
    local UF = ns.Internal("UnitFrames", "UF")
    return { UF and type(UF.RING_COLOR) == "table" and UF.RING_COLOR or PLAIN }, "RING_FILE"
end

Rings.OwnColors = ownRing

--- How much of a picture its ring takes: there is a little room round it.
Rings.PICTURE_SHARE = 0.96

--- A picture for the page. picture.Set(style, stops, options): one of STYLES in these colors, the first on top, or
--- nil for DaylightUI's own ring in the colors it has now, shown from its own file, never copied. options: { studs = a
--- material, studsColor = { r, g, b }, face = a metal's face, width = "thin", "normal" or "thick", shape = "round" or
--- "square" }; without it the studs and the metal are as picked, and it is a round one of the normal width.
--- picture.Size(size): another size.
function Rings.Picture(parent, size)
    local frame = CreateFrame("Frame", nil, parent)
    local ring = frame:CreateTexture(nil, "ARTWORK")
    ring:SetPoint("CENTER", frame, "CENTER", 0, 0)
    function frame.Size(new)
        frame:SetSize(new, new)
        ring:SetSize(new / OUTER * Rings.PICTURE_SHARE, new / OUTER * Rings.PICTURE_SHARE)
    end
    frame.Size(size)
    function frame.Set(style, stops, options)
        if style then
            ring:Show()
            local metal, tint, face
            if style.id == "metal" then
                face = Metal.Known(options and options.face or ns.Get("ringMetal"))
                stops = { Metal.Mean(face) }
            elseif style.id == "studs" then
                metal, tint = studsNow()
                if options and options.studs then
                    metal, tint = options.studs, options.studsColor or tint or { Tints.At(stops, 0.5) }
                end
            end
            local width, square = options and options.width, options and options.shape == "square"
            draw(
                ring,
                newLook(style, stops, metal, tint, face),
                square and "square" or "round",
                WIDTHS[width] and width or "normal"
            )
            return
        end
        hideSlices(ring)
        hideStuds(ring)
        local UF = ns.Internal("UnitFrames", "UF")
        local own, which = ownRing()
        local file = UF and type(UF[which]) == "string" and UF[which] or nil
        ring:SetShown(file ~= nil)
        if file then
            ring:SetTexture(file)
            Tints.Paint(ring, own)
        end
    end
    return frame
end

Looks.Add("ring", function()
    return BY_ID[ns.Get("ring")] ~= nil
end)
me.On("Login", refresh)
me.On("StyleChanged", refresh) -- the accent may be another now
for _, key in ipairs({ "ringColor", "ringMetal", "studs", "studsColor" }) do
    ns.OnSetting(key, refresh)
end
Looks.OnChange(refresh)
