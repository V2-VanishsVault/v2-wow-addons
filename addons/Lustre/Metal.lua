-- The Brushed metal border's own drawing (ADR-0107). Borders.lua calls it: it owns the band under the metal and
-- the bevel over it, and decides when any of this shows. No hook or setting is touched here.
-- A colored style with a finish (ADR-0118) wears the same face, a nearly gray one, tinted in the border's own colors.
-- One round metal face lies over the whole framed area, its middle on the frame's middle, and each border edge
-- shows its own part of it. Nothing repeats, and the light runs on round the frame. Two layers, because they
-- want opposite things:
--   the face      a Rare Earth gradient turning round the middle, stretched to the frame's own size, so its
--                 lights are spread evenly along a wide flat bar instead of crowding in the middle;
--   the brushing  true circles, one texel to one pixel, so the hairs stay fine on any frame.
local _, ns = ...
if not ns.me then
    return
end

local Metal = {}
ns.Metal = Metal

local EDGES = { "TOP", "BOTTOM", "LEFT", "RIGHT" }
local BRUSH = 512 -- the brushing image's side, in texels
local BRUSH_MIN = 3 -- pixels of band: a thinner one has no room for hairs
local TRIM = 0.75 -- pixels
local CORNER_MIN = 8 -- pixels: a border thicker than this has corners large enough to need the image itself
local WHITE = "Interface\\Buttons\\WHITE8X8"
local MASK_SHARE = 62 / 64 -- how much of its image a ring mask's circle takes
-- A frame whose size is secret: its edges still know where they start, so any likely size will do.
local GUESS_W, GUESS_H = 180, 40

---------------------------------------------------------------------------------------------------
-- The metals and their finishes (Textures/metal/Metals.lua: 32 colors round each face, as drawn in its image)
---------------------------------------------------------------------------------------------------

--- The face used when none is picked, or one we do not know.
Metal.DEFAULT = "radial-polished-steel"

local DATA = type(ns.MetalData) == "table" and ns.MetalData or { order = {}, around = {} }
local placeOf = {} -- face key -> { its group in DATA.order, its finish }
for i, metal in ipairs(DATA.order) do
    for j, face in ipairs(metal.faces) do
        placeOf[face.key] = { i, j }
    end
end
Metal.ready = DATA.around[Metal.DEFAULT] ~= nil and placeOf[Metal.DEFAULT] ~= nil

--- A face's key as saved, or the default for a word we do not know.
function Metal.Known(key)
    return DATA.around[key] and placeOf[key] and key or Metal.DEFAULT
end

--- Every metal, as { { id, label, kind } }, kind "metal" or "gem". A metal's id is its name.
function Metal.Metals()
    local out = {}
    for i, metal in ipairs(DATA.order) do
        out[i] = { id = metal.group, label = metal.group, kind = metal.kind }
    end
    return out
end

--- The finishes of the metal a face belongs to, as { { id, label } }. A finish's id is its face's key.
function Metal.Finishes(key)
    local out = {}
    for i, face in ipairs(DATA.order[placeOf[Metal.Known(key)][1]].faces) do
        out[i] = { id = face.key, label = face.label }
    end
    return out
end

--- The metal a face belongs to, by its id.
function Metal.MetalOf(key)
    return DATA.order[placeOf[Metal.Known(key)][1]].group
end

--- The face of another metal in the same finish. nil for a metal we do not know.
function Metal.InMetal(key, id)
    for _, metal in ipairs(DATA.order) do
        if metal.group == id then
            local face = metal.faces[placeOf[Metal.Known(key)][2]] or metal.faces[1]
            return face.key
        end
    end
end

-- A face: { key, mean = its flat color, 1.. = the colors round it }. One table for each while the game runs:
-- DaylightUI caches by the mean color's table.
local faces = {}
local function faceOf(key)
    key = Metal.Known(key)
    local face = faces[key]
    if not face then
        face = { key = key, mean = { 0, 0, 0 } }
        for r, g, b in string.gmatch(DATA.around[key], "(%x%x)(%x%x)(%x%x)") do
            face[#face + 1] = { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
        end
        for i = 1, 3 do
            for _, c in ipairs(face) do
                face.mean[i] = face.mean[i] + c[i] / #face
            end
        end
        faces[key] = face
    end
    return face
end

--- A face's flat color ({ r, g, b }), one table for each face.
function Metal.Mean(key)
    return faceOf(key).mean
end

local function file(name)
    return (string.gsub(ns.Texture(name), "/", "\\")) -- the metals are in a folder of their own
end

-- The finishes for a border in a color of its own: the faces of the brightest and least colored metal, so the color
-- picked is what the eye sees. Without them in the data there is only None.
local FINISHES = {
    { id = "brushed", face = "circular-brushed-aluminum", label = "Brushed" },
    { id = "polished", face = "radial-polished-aluminum", label = "Polished" },
    { id = "high-polish", face = "radial-high-polish-aluminum", label = "High Polish" },
}

--- The finishes a border in a color can have, as { { id, label } }, None first.
function Metal.ColorFinishes()
    local out = { { id = "none", label = "None" } }
    for _, one in ipairs(FINISHES) do
        if DATA.around[one.face] and placeOf[one.face] then
            out[#out + 1] = { id = one.id, label = one.label }
        end
    end
    return out
end

--- The face of one of those, to be tinted. nil for "none" and for a word we do not know.
function Metal.FinishFace(id)
    for _, one in ipairs(FINISHES) do
        if one.id == id and DATA.around[one.face] and placeOf[one.face] then
            return one.face
        end
    end
end

-- The face darkens a color to about 0.8 of it. So the color first goes this far toward white, as light on metal does.
local LIFT = 0.18
local function tintAt(stops, spot)
    local r, g, b = ns.Tints.At(stops, spot)
    return r + (1 - r) * LIFT, g + (1 - g) * LIFT, b + (1 - b) * LIFT
end

--- For metal on a border of another shape (DayArc/Rim.lua): a face's file, or without one that of the brushing, and
--- the color a tinted face takes at a part of the width.
function Metal.File(key)
    return file(key and "metal/" .. Metal.Known(key) or "metal-brush")
end
Metal.Tint = tintAt

local function dress(tex, name, face)
    tex:SetTexture(file(name == "face" and "metal/" .. face.key or "metal-brush"), "CLAMP", "CLAMP")
end

-- The face's color at u, v (0 to 1 over the frame, from its top left).
local function faceAt(face, u, v)
    local t = (math.atan2(u - 0.5, 0.5 - v) / (2 * math.pi)) % 1 * #face
    local i = math.floor(t)
    local a, b, f = face[i % #face + 1], face[(i + 1) % #face + 1], t - i
    return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f
end

-- The same on a frame, in the border's colors when it has a tint.
local function colorAt(set, u, v)
    local r, g, b = faceAt(set.metal, u, v)
    if not set.tint then
        return r, g, b
    end
    local gray = 0.3 * r + 0.59 * g + 0.11 * b
    r, g, b = tintAt(set.tint, u)
    return gray * r, gray * g, gray * b
end

local function meanColor(key)
    local mean = faceOf(key).mean
    return mean[1], mean[2], mean[3]
end

local function paintTint(tex, stops, from, to, a)
    local r1, g1, b1 = tintAt(stops, from)
    if #stops == 1 or from == to then
        tex:SetVertexColor(r1, g1, b1, a)
        return
    end
    local r2, g2, b2 = tintAt(stops, to)
    tex:SetVertexColor(1, 1, 1, 1)
    tex:SetGradient("HORIZONTAL", CreateColor(r1, g1, b1, a), CreateColor(r2, g2, b2, a))
end

---------------------------------------------------------------------------------------------------
-- A frame's edges and corners. On a border up to CORNER_MIN pixels DaylightUI's rounded corner takes the
-- face's colors (Metal.PaintBand). On a thicker one a corner shows the image too, cut round by a mask.
---------------------------------------------------------------------------------------------------

-- The bevel ring -> { plain, tinted, brush = its textures by edge, face = plain or tinted, whichever is in use, and the
-- frame's w, h, band, inset }. A gradient does not listen to a texture's own alpha, and only the client can answer a
-- secret flag. So the tinted face is on frames of its own that fade as a whole, at the same level, where draw layers
-- still decide what is on top.
local sets = setmetatable({}, { __mode = "k" })

local function newEdges(parent, sublevel)
    local list = {}
    for _, key in ipairs(EDGES) do
        list[key] = parent:CreateTexture(nil, "BORDER", nil, sublevel)
    end
    return list
end

local function each(list, method, ...)
    for _, tex in pairs(list or {}) do
        tex[method](tex, ...)
    end
end

local function newGate(parent)
    local gate = CreateFrame("Frame", nil, parent)
    gate:SetAllPoints(parent)
    gate:EnableMouse(false)
    return gate
end

-- Fades the tinted face: on is true or false; flag, when there is one, a secret yes or no that takes it away.
local function fadeGates(set, on, flag)
    for _, gate in ipairs(set.gates or {}) do
        if type(flag) ~= "nil" and gate.SetAlphaFromBoolean then
            gate:SetAlphaFromBoolean(flag, 0, on and 1 or 0)
        else
            gate:SetAlpha(on and type(flag) == "nil" and 1 or 0)
        end
    end
end

local function hideFaces(set)
    each(set.plain, "Hide")
    each(set.tinted, "Hide")
    each(set.brush, "Hide")
end

local function newCut(home)
    local cut = { disc = home:CreateMaskTexture(), hole = home:CreateMaskTexture() }
    cut.disc:SetTexture(file("metal-disc"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    cut.hole:SetTexture(file("metal-hole"), "CLAMPTOWHITE", "CLAMPTOWHITE")
    return cut
end

-- One corner: a square as wide as the curve, cut by a disc, and by a hole when the curve is wider than the band.
local function layoutCorner(set, over, s, key, r, t, d0, uvOf)
    local isLeft, isTop = key:find("LEFT") ~= nil, key:find("TOP") ~= nil
    local sx, sy = isLeft and 1 or -1, isTop and -1 or 1
    local function round(mask, radius)
        mask:ClearAllPoints()
        mask:SetSize(2 * radius / MASK_SHARE, 2 * radius / MASK_SHARE)
        mask:SetPoint("CENTER", s, key, sx * (d0 + r), sy * (d0 + r))
    end
    -- The masks stand on the frame of what they cut.
    set.masks = set.masks or {}
    local function cutOn(home)
        local all = set.masks[home] or {}
        set.masks[home] = all
        local cut = all[key]
        if not cut then
            cut = newCut(home)
            all[key] = cut
        end
        round(cut.disc, r)
        round(cut.hole, math.max(r - t, 0.01)) -- no hole to speak of: the band is wider than its curve
        return cut
    end
    for name, sub in pairs({ face = 5, brush = 6 }) do -- the bevel's corner is at 7
        local home = name == "face" and set.tint and set.gates[2] or over
        local tex, cut = set[name][key], cutOn(home)
        if not tex then
            tex = home:CreateTexture(nil, "OVERLAY", nil, sub)
            tex:AddMaskTexture(cut.disc)
            tex:AddMaskTexture(cut.hole)
            set[name][key] = tex
        end
        dress(tex, name, set.metal)
        tex:ClearAllPoints()
        tex:SetSize(r, r)
        tex:SetPoint(key, s, key, sx * d0, sy * d0)
        tex:SetTexCoord(uvOf(name, isLeft, isTop))
    end
end

-- A long edge of the tinted face, in one piece for each step of the gradient, as one texture blends two colors only.
-- p: its four corners in the game's order, each { x, y } from the frame's top left. uv(x, y) = the image there.
local function layoutSteps(set, parent, key, p, uv, one)
    local n, W = #set.tint - 1, set.w
    local from, to = math.max(p[1][1], p[2][1]), math.min(p[3][1], p[4][1])
    local cuts = { false }
    for i = 1, n - 1 do
        local x = math.floor(W * i / n / one + 0.5) * one -- on a whole pixel: two pieces never share one
        if x > from and x < to then
            cuts[#cuts + 1] = x
        end
    end
    local function along(a, b, x) -- where the line from a to b is at x
        return { x, a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1]) }
    end
    for i, x in ipairs(cuts) do
        local after = cuts[i + 1]
        local ul, ll = x and along(p[1], p[3], x) or p[1], x and along(p[2], p[4], x) or p[2]
        local ur, lr = after and along(p[1], p[3], after) or p[3], after and along(p[2], p[4], after) or p[4]
        local tex = set.face[key .. i]
        if not tex then
            tex = set.gates[1]:CreateTexture(nil, "BORDER", nil, set.sublevel)
            set.face[key .. i] = tex
        end
        dress(tex, "face", set.metal)
        tex:ClearAllPoints()
        tex:SetPoint("TOPLEFT", parent, "TOPLEFT", ul[1], -ul[2])
        tex:SetPoint("BOTTOMRIGHT", parent, "TOPLEFT", lr[1], -lr[2])
        tex:SetVertexOffset(1, 0, 0)
        tex:SetVertexOffset(2, ll[1] - ul[1], lr[2] - ll[2])
        tex:SetVertexOffset(3, ur[1] - lr[1], ul[2] - ur[2])
        tex:SetVertexOffset(4, 0, 0)
        local u1, v1 = uv(ul[1], ul[2])
        local u2, v2 = uv(ll[1], ll[2])
        local u3, v3 = uv(ur[1], ur[2])
        local u4, v4 = uv(lr[1], lr[2])
        tex:SetTexCoord(u1, v1, u2, v2, u3, v3, u4, v4)
        set.spans[tex] = { (x or from) / W, (after or to) / W }
        tex:Show()
    end
end

-- An end of ours that is no single straight line (Shapes/Pieces.lua): face and brushing in pieces along it, short of
-- both rims as on an angled end, where DaylightUI's own strip shows the same image, smooth.
local function layoutEnd(set, parent, key, e, g, uv, hairs)
    local d0, d1 = (1 + TRIM) * g.one, g.T - (1 + TRIM) * g.one
    for name, sub in pairs({ face = set.sublevel, brush = set.sublevel + 1 }) do
        local home = name == "face" and set.tint and set.gates[1] or parent
        ns.EndPieces.Lay(set[name], key, parent, e, g.H, d0, d1, function()
            return home:CreateTexture(nil, "BORDER", nil, sub)
        end, function(tex, o, i)
            dress(tex, name, set.metal)
            local a, b = key == "LEFT" and o or i, key == "LEFT" and i or o
            local function at(x, y)
                return uv(name, key == "LEFT" and x or set.w - x, y)
            end
            local u1, v1 = at(a[1], a[2])
            local u2, v2 = at(a[3], a[4])
            local u3, v3 = at(b[1], b[2])
            local u4, v4 = at(b[3], b[4])
            tex:SetTexCoord(u1, v1, u2, v2, u3, v3, u4, v4)
            if name == "face" and set.tint then
                set.spans[tex] = key == "LEFT" and { 0, 0 } or { 1, 1 }
            end
        end)
    end
    if not hairs then
        ns.EndPieces.Hide(set.brush, key)
    end
end

-- The tinted face's colors at a strength. What each texture spans of the gradient was noted when it was laid.
local function paintFace(set, a)
    if set.painted ~= a then
        set.painted = a
        for tex, span in pairs(set.spans) do
            paintTint(tex, set.tint, span[1], span[2], a)
        end
    end
end

--- Lays the metal on the four quads the bevel's edges take, and on thick corners.
--- shape.q[key]: { { x, y, fromRight, fromBottom } x 4 } in the game's corner order (upper left, lower left,
--- upper right, lower right), and shape.o[key], the eight offsets SetVertexOffset took on the bevel's edge.
--- shape.left, shape.right: how far the metal runs on into a corner past the bevel's edge. shape.curve: the
--- corners' curve (nil: none), shape.round[key]: which corners have one. shape.skip: an edge under a portrait.
--- g: T, one, W, H (nil when secret). sublevel: the face's; the brushing takes the next.
--- faceKey: the face. tint: the border's own colors for it, left to right, or nil for the metal's own.
--- A frame smaller than its own two borders gets none: the image's coordinates divide by its size.
function Metal.Layout(ring, parent, over, shape, g, sublevel, faceKey, tint)
    local least = 2 * g.T
    if g.W and g.W > 0 and g.W < least or g.H and g.H > 0 and g.H < least then
        return Metal.Hide(ring)
    end
    local set = sets[ring]
    if not set then
        set = { plain = {}, tinted = {}, brush = newEdges(parent, sublevel + 1), spans = {} }
        sets[ring] = set
    end
    if tint and not set.gates then
        set.gates = { newGate(parent), newGate(over) }
    elseif not tint and not set.plain.TOP then
        set.plain = newEdges(parent, sublevel)
    end
    if tint then
        set.gates[1]:SetFrameLevel(parent:GetFrameLevel())
        set.gates[2]:SetFrameLevel(over:GetFrameLevel())
    end
    set.metal, set.tint, set.face, set.sublevel = faceOf(faceKey), tint, tint and set.tinted or set.plain, sublevel
    set.spans, set.painted = {}, nil
    local one = g.one
    local W, H = g.W, g.H -- (0: a window made before it has a size)
    W, H = W and W > 0 and W or GUESS_W * one, H and H > 0 and H or GUESS_H * one
    set.w, set.h, set.band, set.inset, set.on = W, H, g.T, math.max(g.R, one), true
    local hairs = g.W and g.H and g.T - 2 * one >= BRUSH_MIN * one * 0.99
    -- The hairs' middle sits on a whole pixel, so they are drawn sharp. A window larger than the image
    -- spreads it out: never past its rim, never repeating.
    local mx, my = math.floor(W / 2 / one + 0.5) * one, math.floor(H / 2 / one + 0.5) * one
    local span = math.max(BRUSH * one, W + 2 * one, H + 2 * one)
    local function uv(name, x, y)
        if name == "face" then
            return x / W, y / H
        end
        return (x - mx) / span + 0.5, (y - my) / span + 0.5
    end
    hideFaces(set)
    for _, key in ipairs(EDGES) do
        local q, o = shape.q[key], shape.o[key]
        local flat = key == "TOP" or key == "BOTTOM"
        local own = key == "LEFT" and g.l or key == "RIGHT" and g.r
        if own and own.shape then
            layoutEnd(set, parent, key, own, g, uv, hairs)
        end
        -- A shell's angled end is cut by masks, smooth. This face has none, so it stops short of both rims and
        -- DaylightUI's own piece shows there, wearing the same image (Metal.PaintSlant). A nameplate's angled
        -- end has hard rims of its own, and the face takes the same line.
        local e = key == "LEFT" and g.l or key == "RIGHT" and g.r
        local trim = e and e.angled and e.cut and TRIM * one or 0
        for _, name in ipairs({ "face", "brush" }) do
            local coords, move, corners = {}, {}, {}
            for i = 1, 4 do
                local p = q[i]
                local x, y = p[3] and W - p[1] or p[1], p[4] and H - p[2] or p[2]
                local dx, dy = i < 3 and trim or -trim, 0
                if flat then
                    dx = i < 3 and -shape.left or shape.right
                elseif name == "face" or (i < 3) == (key == "LEFT") then
                    -- (The brushing is see-through: a side's runs on along its outer line only, or its hairs
                    -- would lie twice over the long edge's own in the inner corner.)
                    local more = key == "LEFT" and shape.left or shape.right
                    dy = p[4] and more or -more
                end
                move[i * 2 - 1], move[i * 2] = o[i * 2 - 1] + dx, o[i * 2] - dy
                coords[i * 2 - 1], coords[i * 2] = uv(name, x + dx, y + dy)
                corners[i] = { x + dx, y + dy }
            end
            if name == "face" and tint and flat and #tint > 2 and g.W and g.W > 0 then
                layoutSteps(set, parent, key, corners, function(x, y)
                    return uv(name, x, y)
                end, one)
            else
                local tex = set[name][key]
                if not tex then
                    tex = set.gates[1]:CreateTexture(nil, "BORDER", nil, sublevel)
                    set.face[key] = tex
                end
                dress(tex, name, set.metal)
                tex:SetTexCoord(unpack(coords))
                tex:SetAllPoints(ring[key])
                for i = 1, 4 do
                    tex:SetVertexOffset(i, move[i * 2 - 1], move[i * 2])
                end
                tex:SetShown(shape.skip ~= key and not (own and own.shape) and (name == "face" or hairs))
                if name == "face" and tint then
                    set.spans[tex] = flat and { 0, 1 } or key == "LEFT" and { 0, 0 } or { 1, 1 }
                end
            end
        end
    end
    local r = shape.curve
    if r and r > 0 and g.T > CORNER_MIN * one * 1.01 then
        for key in pairs(shape.round) do
            layoutCorner(set, over, parent, key, r, g.T - 2 * one, one, function(name, isLeft, isTop)
                local x0, y0 = isLeft and one or W - one - r, isTop and one or H - one - r
                local u0, v0 = uv(name, x0, y0)
                local u1, v1 = uv(name, x0 + r, y0 + r)
                return u0, u1, v0, v1
            end)
            set.face[key]:Show()
            set.brush[key]:SetShown(hairs)
            if tint then
                local isLeft = key:find("LEFT") ~= nil
                set.spans[set.face[key]] = isLeft and { 0, 0 } or { 1, 1 }
            end
        end
    end
    -- The rectangle of DaylightUI's own piece at an angled end, on the image.
    set.slant = {}
    for side, e in pairs({ left = g.l, right = g.r }) do
        if e.angled and e.cut then
            local w = (e.cut + 3 * g.T) / W
            set.slant[side] = { side == "left" and 0 or 1 - w, side == "left" and w or 1, one / H, 1 - one / H }
        end
    end
end

function Metal.Hide(ring)
    local set = ring and sets[ring]
    if set then
        set.on = false
        hideFaces(set)
    end
end

--- True while a face is laid on this ring's frame.
function Metal.IsOn(ring)
    local set = ring and sets[ring]
    return set ~= nil and set.on == true
end

--- True when everything for it is made: laying it out then makes no new frame or edge.
function Metal.Made(ring, tint)
    local set = ring and sets[ring]
    return set ~= nil and (not tint and set.plain.TOP ~= nil or tint ~= nil and set.gates ~= nil)
end

--- DaylightUI's own band at an angled end (Style's bandSlant: a rectangle its masks cut to the slanted line)
--- wears the metal image at rest, so both of its smooth rims show the metal of that very spot.
function Metal.PaintSlant(ring, pieces, a)
    local set = sets[ring]
    for side, tex in pairs(pieces or {}) do
        local uv = set and set.on and set.slant[side]
        if uv then
            dress(tex, "face", set.metal)
            tex:SetTexCoord(uv[1], uv[2], uv[3], uv[4])
            local r, gr, b = 1, 1, 1
            if set.tint then
                r, gr, b = tintAt(set.tint, side == "left" and 0 or 1)
            end
            tex:SetVertexColor(r, gr, b, a)
            tex.lustreMetal = true
        end
    end
end

--- Gives those pieces back their plain white, for any color DaylightUI paints on them.
function Metal.PlainSlant(pieces)
    for _, tex in pairs(pieces or {}) do
        if tex.lustreMetal then
            tex:SetTexture(WHITE)
            tex:SetTexCoord(0, 1, 0, 1)
            tex.lustreMetal = nil
        end
    end
end

--- The face's color at a point of the frame, x from its left and y from its top. faceKey: the face whose flat color it
--- is while none is laid.
function Metal.ColorAt(ring, x, y, faceKey)
    local set = sets[ring]
    if not (set and set.on) then
        return meanColor(faceKey)
    end
    return colorAt(set, x / set.w, y / set.h)
end

--- The metal shows only on a border at rest. Under any other color (aggro, quality, hover) the face goes and
--- DaylightUI's band shows, with the brushing still over it: the same metal, tinted by the alarm.
function Metal.Shown(ring, on, alpha)
    local set = ring and sets[ring]
    if not set then
        return
    end
    each(set.brush, "SetAlpha", alpha)
    if not set.tint then
        return each(set.face, "SetAlpha", on and alpha or 0)
    end
    if on then
        paintFace(set, alpha)
    end
    fadeGates(set, on)
end

--- The same from a flag only the client can read.
function Metal.ShownByFlag(ring, flag, alpha)
    local set = ring and sets[ring]
    if set and set.tint then
        paintFace(set, alpha)
        return fadeGates(set, true, flag)
    end
    for _, tex in pairs(set and set.face or {}) do
        if tex.SetAlphaFromBoolean then
            tex:SetAlphaFromBoolean(flag, 0, alpha)
        else
            tex:SetAlpha(0)
        end
    end
end

-- The face's color at both ends of a corner, on the band's middle line: the upper end, then the lower.
local function cornerColors(set, key)
    local left, top = key:find("LEFT") ~= nil, key:find("TOP") ~= nil
    local function at(x, y) -- in from the corner's own two sides
        return colorAt(set, left and x / set.w or 1 - x / set.w, top and y / set.h or 1 - y / set.h)
    end
    local r1, g1, b1 = at(set.inset, set.band / 2)
    local r2, g2, b2 = at(set.band / 2, set.inset)
    if top then
        return r1, g1, b1, r2, g2, b2
    end
    return r2, g2, b2, r1, g1, b1
end

local function cornerFlat(set, key)
    local r1, g1, b1, r2, g2, b2 = cornerColors(set, key)
    return (r1 + r2) / 2, (g1 + g2) / 2, (b1 + b2) / 2
end

-- An edge's two corners, in SetGradient's order (left to right, bottom to top).
local ENDS = {
    TOP = { "TOPLEFT", "TOPRIGHT" },
    BOTTOM = { "BOTTOMLEFT", "BOTTOMRIGHT" },
    MID = { "TOPLEFT", "TOPRIGHT" },
    LEFT = { "BOTTOMLEFT", "TOPLEFT" },
    RIGHT = { "BOTTOMRIGHT", "TOPRIGHT" },
}

--- The middle color of one of DaylightUI's band pieces, for a flat paint (a secret flag's pick).
function Metal.FlatOf(ring, key, faceKey)
    local set = sets[ring]
    if not (set and set.w) then
        return meanColor(faceKey)
    end
    key = key:upper()
    if key == "LEFT" or key == "RIGHT" then
        return colorAt(set, key == "LEFT" and 0 or 1, 0.5)
    end
    local ends = ENDS[key]
    if not ends then
        return cornerFlat(set, key)
    end
    if set.tint then -- the middle of the gradient, not the mix of its ends
        return colorAt(set, 0.5, key == "BOTTOM" and 1 or 0)
    end
    local r1, g1, b1 = cornerFlat(set, ends[1])
    local r2, g2, b2 = cornerFlat(set, ends[2])
    return (r1 + r2) / 2, (g1 + g2) / 2, (b1 + b2) / 2
end

--- Paints DaylightUI's own band under the metal, so its corners and any sliver by an edge match the face.
--- gradient: Style.Gradient. lists: tables of textures by corner, edge or side name.
function Metal.PaintBand(ring, gradient, a, ...)
    local set = sets[ring]
    if not (set and set.on) then
        return -- DaylightUI's flat paint stands: the metal's mean color
    end
    for i = 1, select("#", ...) do
        for name, tex in pairs((select(i, ...))) do
            local key = name:upper()
            local ends = ENDS[key]
            local side = key == "LEFT" or key == "RIGHT"
            -- (A long edge under a gradient's tinted face keeps the gradient it has.)
            local stays = ends and not side and set.tint and #set.tint > 1
            if not stays then
                tex:SetVertexColor(1, 1, 1, a)
            end
            if ends and not stays then
                local r1, g1, b1 = cornerFlat(set, ends[1])
                local r2, g2, b2 = cornerFlat(set, ends[2])
                gradient(tex, side and "VERTICAL" or "HORIZONTAL", r1, g1, b1, a, r2, g2, b2, a)
            elseif not ends then
                local r1, g1, b1, r2, g2, b2 = cornerColors(set, key)
                gradient(tex, "VERTICAL", r2, g2, b2, a, r1, g1, b1, a)
            end
        end
    end
end

---------------------------------------------------------------------------------------------------
-- A round portrait's ring: a turned collar with its own middle. The same two images, cut to the ring by a
-- disc and a hole (DaylightUI cuts its own corners with the same kind of hole). Two textures, two masks.
---------------------------------------------------------------------------------------------------

local function centerOn(region, center, size)
    region:ClearAllPoints()
    region:SetSize(size, size)
    region:SetPoint("CENTER", center, "CENTER", 0, 0)
end

-- The tinted collar: one upright piece for each step of the gradient, on a frame that fades as a whole.
local function layoutCollarSteps(set, parent, sublevel, center, r, t, one, face, tint)
    if not set.gate then
        set.gate, set.steps = newGate(parent), {}
        set.cut = newCut(set.gate)
    end
    set.gate:SetFrameLevel(parent:GetFrameLevel())
    centerOn(set.cut.disc, center, 2 * r / MASK_SHARE)
    centerOn(set.cut.hole, center, 2 * (r - t) / MASK_SHARE)
    local n = math.max(1, #tint - 1)
    local function cut(i)
        if i == 0 or i == n then
            return i == 0 and 0 or 2 * r
        end
        return math.floor(2 * r * i / n / one + 0.5) * one
    end
    for i = 1, n do
        local tex = set.steps[i]
        if not tex then
            tex = set.gate:CreateTexture(nil, "BACKGROUND", nil, sublevel)
            tex:AddMaskTexture(set.cut.disc)
            tex:AddMaskTexture(set.cut.hole)
            set.steps[i] = tex
        end
        local x0, x1 = cut(i - 1), cut(i)
        dress(tex, "face", face)
        tex:SetTexCoord(x0 / (2 * r), x1 / (2 * r), 0, 1)
        tex:ClearAllPoints()
        tex:SetSize(math.max(one / 100, x1 - x0), 2 * r)
        tex:SetPoint("LEFT", center, "CENTER", x0 - r, 0)
        tex:SetShown(x1 > x0)
    end
end

--- parent, sublevel: where the pieces go. center: the region the ring is centered on. r, t: its outer radius
--- and width, in the parent's units. faceKey, tint: as for Metal.Layout. Returns the ring's set, to give back the next
--- time.
function Metal.Collar(set, parent, sublevel, center, r, t, one, faceKey, tint)
    if not set then
        set = newCut(parent)
        set.face = parent:CreateTexture(nil, "BACKGROUND", nil, sublevel)
        set.brush = parent:CreateTexture(nil, "BACKGROUND", nil, sublevel + 1)
        for _, key in ipairs({ "face", "brush" }) do
            set[key]:AddMaskTexture(set.disc)
            set[key]:AddMaskTexture(set.hole)
        end
    end
    centerOn(set.face, center, 2 * r)
    centerOn(set.brush, center, 2 * r)
    centerOn(set.disc, center, 2 * r / MASK_SHARE)
    centerOn(set.hole, center, 2 * (r - t) / MASK_SHARE)
    set.on, set.tint = true, tint
    each(set.steps, "Hide")
    local face = faceOf(faceKey)
    dress(set.face, "face", face)
    dress(set.brush, "brush")
    local half = math.min(0.5, r / one / BRUSH)
    set.brush:SetTexCoord(0.5 - half, 0.5 + half, 0.5 - half, 0.5 + half)
    set.face:SetShown(not tint)
    if tint then
        layoutCollarSteps(set, parent, sublevel, center, r, t, one, face, tint)
    end
    set.brush:SetShown(t >= BRUSH_MIN * one * 0.99)
    return set
end

--- Shows a collar at rest (on), or takes its face away for another color. flag: a secret yes or no that takes it away.
--- brushed: how strong the brushing is, which stays under any color.
function Metal.PaintCollar(set, on, a, flag, brushed)
    set.brush:SetAlpha(brushed)
    if set.tint then
        local n = math.max(1, #set.tint - 1)
        for i = 1, n do
            paintTint(set.steps[i], set.tint, (i - 1) / n, i / n, a)
        end
        if not on then
            flag = nil
        end
        return fadeGates({ gates = { set.gate } }, on, flag)
    end
    if on and type(flag) ~= "nil" then
        if set.face.SetAlphaFromBoolean then
            set.face:SetAlphaFromBoolean(flag, 0, a)
        else
            set.face:SetAlpha(0)
        end
    else
        set.face:SetAlpha(on and a or 0)
    end
end

function Metal.HideCollar(set)
    if set then
        set.on = false
        set.face:Hide()
        set.brush:Hide()
        each(set.steps, "Hide")
    end
end
