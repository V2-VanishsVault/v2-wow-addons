-- Lustre's border styles (ADR-0107): a colored band inside DaylightUI's black outline.
-- DaylightUI keeps drawing its own border (we hide none of it), so angled ends, the portrait's join, threat
-- red, quality colors and secret threat all go on working. We change two things:
--   1. the band's resting color, where DaylightUI would use its own dark one (wraps of Style.RestColorsOf and
--      RestColors);
--   2. eight shading pieces laid over the band (one more on a portrait's ring). No masks: angled ends are
--      moved corners (SetVertexOffset), and so are the ends of the Shapes page, in several pieces
--      (Shapes/Pieces.lua).
-- Colors are never on the shading, so a band turned red by DaylightUI is red under the same shading.
-- Two styles draw more, in files of their own: Brushed metal lies between the band and the shading (Metal.lua),
-- and Glass puts DaylightUI's border away and draws a clear one (Glass.lua). Nothing about the band is Glass's.
--
-- Which style is on is DaylightUI's own setting, "Shell style". Windows, frames and nameplates can each have a border
-- of their own instead (ADR-0118), in settings of ours. Our hooks are in place only while a style of ours is picked
-- somewhere: with none, DaylightUI runs exactly as without Lustre. The few that tell the three apart are in only while
-- one of them differs.
--
-- How wide each border is goes by the size of its box (ADR-0147, BorderWidth.lua). Action buttons are a place of their
-- own, with hooks of their own (ActionBorders.lua).
--
-- An error is always reported, and costs as little as it can. One about a single frame or nameplate leaves that one
-- with DaylightUI's border until another style is picked (see each). Several of them, or one in putting our hooks in
-- or out, take everything out again (ns.bordersError).
-- The client locks its aura buttons in a fight, and all we made on them: see onAuraButton.
local _, ns = ...
if not ns.me then
    return
end

local me, API, DUI, Metal, Glass, Shine = ns.me, ns.API, ns.DUI, ns.Metal, ns.Glass, ns.Shine
local Style = DUI.Style
local Borders, Looks, Width, Actions = ns.Borders, ns.BorderLooks, ns.BorderWidth, ns.ActionBorders
local PLACES, used, ALL, looks, busy = Looks.PLACES, Looks.used, Looks.ALL, Looks.of, Looks.busy
local during, placeOf, lookOf = Looks.during, Looks.placeOf, Looks.lookOf
local banded, styleOf, faceFor, facedOn = Looks.banded, Looks.styleOf, Looks.faceFor, Looks.facedOn

-- Curve radius over band width, per corner cell and per portrait ring cell: the same numbers as in
-- scripts/border-textures.ts.
local RATIOS = { 0.5, 0.75, 1, 1.5, 2, 3, 4.5, 8 }
local RING_RATIOS = { 3.2, 4.6, 6.5 }
local RING_SMALL = 11 -- the fourth ring cell: the thin-band shading
local COLUMN = { TOP = 0, BOTTOM = 1, SIDE = 2, LEAN = 3 } -- LEAN fades at both rims: an angled piece has no mask
local CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local EDGES = { "TOP", "BOTTOM", "LEFT", "RIGHT" }
local SHADE_MIN = 2 -- a band of one pixel has no room for shading: flat color
local FINE = 3.5 -- a band thinner than this many pixels takes the two-tone shading, with nothing under a pixel
local LIT_ALPHA, LIT_BAND = 0.3, 0.8 -- a border lit by DaylightUI: our shading steps back, its band comes up

---------------------------------------------------------------------------------------------------
-- The shading ring: four edges and four corners
---------------------------------------------------------------------------------------------------

-- parent: the frame that draws the band, so our edges take their place between its layers (the portrait's
-- join is on the same frame, one sublevel up, and stays over them). over: a frame above the contents, for
-- the corners, as DaylightUI's own corner caps in the band's color are up there.
-- dress(texture, isCorner): sees each texture once, when it is made.
-- An end of ours adds pieces along it, "LEFT1" and on, when it is first laid (Shapes/Pieces.lua).
local function newRing(parent, over, sublevel, dress)
    local ring = {}
    dress = dress or function() end
    local function edge()
        local tex = parent:CreateTexture(nil, "BORDER", nil, sublevel)
        dress(tex, false)
        return tex
    end
    for _, key in ipairs(EDGES) do
        ring[key] = edge()
    end
    for _, key in ipairs(CORNERS) do
        ring[key] = over:CreateTexture(nil, "OVERLAY", nil, 7)
        dress(ring[key], true)
    end
    ring.TOP.lustreMore = edge -- makes one more piece
    return ring
end

local function hideRing(ring)
    for _, tex in pairs(ring) do
        tex:Hide()
    end
end

local function nearest(list, ratio)
    local best, off = 1, math.huge
    for i, r in ipairs(list) do
        local o = math.abs(math.log(ratio / r))
        if o < off then
            best, off = i, o
        end
    end
    return best
end

local quadsOf = setmetatable({}, { __mode = "k" }) -- ring -> { q = corners by edge, o = offsets by edge }
local function offsets(tex, ulx, uly, llx, lly, urx, ury, lrx, lry)
    local shape = tex.lustreShape
    if shape then
        shape[1], shape[2], shape[3], shape[4], shape[5], shape[6], shape[7], shape[8] =
            ulx, uly, llx, lly, urx, ury, lrx, lry
    end
    if not tex.SetVertexOffset then
        return
    end
    tex:SetVertexOffset(1, ulx, uly)
    tex:SetVertexOffset(2, llx, lly)
    tex:SetVertexOffset(3, urx, ury)
    tex:SetVertexOffset(4, lrx, lry)
end

-- How far in an end's line is, y down from the top and d in from the line itself.
local function inAt(e, y, d, H)
    if not e.angled then
        return d
    elseif e.shape then
        return ns.ShapeProfiles.Across(e.shape, H, e.own, d, y)
    end
    local lean = e.bottom - e.top
    return e.top + lean * y / H + d * math.sqrt(H * H + lean * lean) / H
end

-- Where a portrait set into the frame hides it, y down from the top: how far in from that end its ring's own
-- band begins. nil where the ring does not reach. c: { cy = its middle, down from the top; r = its radius or
-- half-side; off = how far its middle is outside the end; square; wide }.
local function coverAt(c, y)
    local dy = y - c.cy
    if math.abs(dy) >= c.r then
        return nil
    end
    return (c.square and c.r + c.wide or math.sqrt(c.r * c.r - dy * dy)) - c.off
end

-- g: T, R, one (border, corner curve and a pixel, in the frame's units), W, H (nil when secret),
-- l, r (each end: angled, top, bottom = how far in its line is there, shape = it is no straight line: EndPieces),
-- bare (an end with no corner), cover (its portrait, as coverAt takes it: the long edges then begin at the portrait's
-- ring, and the end has no side).
-- face: a metal face goes under it.
local function layoutRing(ring, s, style, g, face)
    local d0, d1 = g.one, g.T - g.one
    local t = d1 - d0
    local H = g.H
    if
        t < SHADE_MIN * g.one * 0.99
        or ((g.l.angled or g.r.angled) and not H)
        or ((g.l.shape or g.r.shape) and H <= 2 * g.T)
    then
        hideRing(ring)
        return
    end
    local r = math.max(0, g.R - d0)
    -- A curve under half the band's width reads as square: its edges meet in a miter then.
    local C = r / t >= 0.35 and math.max(r, t) or 0
    local cl, cr = g.l.angled and 0 or C, g.r.angled and 0 or C
    -- Where each long edge starts, at its outer and inner line, and at the top and bottom.
    local function from(e, c, y, d)
        if g.cover and e == (g.cover.right and g.r or g.l) then
            return math.max(d0 + c, coverAt(g.cover, y) or 0)
        end
        return c > 0 and d0 + c or inAt(e, y, d, H)
    end
    local h = H or 0
    local lto, lti = from(g.l, cl, d0, d0), from(g.l, cl, d1, d1)
    local lbo, lbi = from(g.l, cl, h - d0, d0), from(g.l, cl, h - d1, d1)
    local rto, rti = from(g.r, cr, d0, d0), from(g.r, cr, d1, d1)
    local rbo, rbi = from(g.r, cr, h - d0, d0), from(g.r, cr, h - d1, d1)

    local fine = t < FINE * g.one
    local shape = face and { q = {}, o = {} } or nil
    quadsOf[ring] = shape
    for _, key in ipairs(EDGES) do
        if shape then
            shape.o[key] = {}
        end
        ring[key].lustreShape = shape and shape.o[key] or nil
        ring[key]:SetTexture(ns.Texture(style.art .. "-strip"), "CLAMP", "CLAMP")
        ring[key]:ClearAllPoints()
    end

    local top, bottom, left, right = ring.TOP, ring.BOTTOM, ring.LEFT, ring.RIGHT
    top:SetPoint("TOPLEFT", s, "TOPLEFT", lto, -d0)
    top:SetPoint("BOTTOMRIGHT", s, "TOPRIGHT", -rto, -d1)
    offsets(top, 0, 0, lti - lto, 0, 0, 0, rto - rti, 0)
    bottom:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", lbo, d0)
    bottom:SetPoint("TOPRIGHT", s, "BOTTOMRIGHT", -rbo, d1)
    offsets(bottom, lbi - lbo, 0, 0, 0, rbo - rbi, 0, 0, 0)

    -- A side runs between its corners, or between the mitered ends of the top and bottom.
    local ml, mr = cl > 0 and 0 or t, cr > 0 and 0 or t
    if cl > 0 then
        lto, lti, lbo, lbi = d0, d1, d0, d1
    end
    if cr > 0 then
        rto, rti, rbo, rbi = d0, d1, d0, d1
    end
    left:SetPoint("TOPLEFT", s, "TOPLEFT", lto, -(d0 + cl))
    left:SetPoint("BOTTOMRIGHT", s, "BOTTOMLEFT", lto + t, d0 + cl)
    offsets(left, 0, 0, lbo - lto, 0, lti - lto - t, -ml, lbi - lto - t, ml)
    right:SetPoint("TOPRIGHT", s, "TOPRIGHT", -rto, -(d0 + cr))
    right:SetPoint("BOTTOMLEFT", s, "BOTTOMRIGHT", -(rto + t), d0 + cr)
    offsets(right, rto + t - rti, -mr, rto + t - rbi, mr, 0, 0, rto - rbo, 0)

    if shape then
        -- { x, y, from the right, from the bottom }: upper left, lower left, upper right, lower right.
        local L, R2 = d0 + cl, d0 + cr
        -- A band wider than its curve: the bevel's corner cell is the band's width, but only the curve itself
        -- needs a corner. The metal runs on into the rest of the cell.
        local hidL, hidR = g.cover and not g.cover.right, g.cover and g.cover.right
        shape.left, shape.right = cl > 0 and not hidL and C - r or 0, cr > 0 and not hidR and C - r or 0
        shape.skip = hidL and "LEFT" or hidR and "RIGHT" or nil
        shape.curve, shape.round = C > 0 and r or nil, {}
        shape.q.TOP = {
            { from(g.l, cl, d0, d0), d0 },
            { from(g.l, cl, d1, d1), d1 },
            { from(g.r, cr, d0, d0), d0, true },
            { from(g.r, cr, d1, d1), d1, true },
        }
        shape.q.BOTTOM = {
            { from(g.l, cl, h - d1, d1), d1, false, true },
            { from(g.l, cl, h - d0, d0), d0, false, true },
            { from(g.r, cr, h - d1, d1), d1, true, true },
            { from(g.r, cr, h - d0, d0), d0, true, true },
        }
        shape.q.LEFT = { { lto, L }, { lbo, L, false, true }, { lti, L + ml }, { lbi, L + ml, false, true } }
        shape.q.RIGHT =
            { { rti, R2 + mr, true }, { rbi, R2 + mr, true, true }, { rto, R2, true }, { rbo, R2, true, true } }
    end

    local function column(name)
        return (COLUMN[name] + (fine and 4 or 0) + 0.5) / 8
    end
    local ct, cb = column("TOP"), column("BOTTOM")
    local l, rr = column(g.l.angled and "LEAN" or "SIDE"), column(g.r.angled and "LEAN" or "SIDE")
    top:SetTexCoord(ct, 0, ct, 1, ct, 0, ct, 1)
    bottom:SetTexCoord(cb, 1, cb, 0, cb, 1, cb, 0)
    left:SetTexCoord(l, 0, l, 0, l, 1, l, 1)
    right:SetTexCoord(rr, 1, rr, 1, rr, 0, rr, 0)
    for _, key in ipairs(EDGES) do
        ring[key]:SetShown(not (shape and shape.skip == key))
    end
    for key, e in pairs({ LEFT = g.l, RIGHT = g.r }) do
        if e.shape then
            ring[key]:Hide()
            ns.EndPieces.Lay(ring, key, s, e, H, d0, d1, top.lustreMore, function(tex, o)
                tex:SetTexture(ns.Texture(style.art .. "-corner"), "CLAMP", "CLAMP")
                ns.EndPieces.Shade(tex, o, key, fine)
            end)
        elseif ring[key .. 1] then
            ns.EndPieces.Hide(ring, key)
        end
    end

    local cell = C > 0 and nearest(RATIOS, r / t) or 1
    for _, key in ipairs(CORNERS) do
        local tex = ring[key]
        local isLeft, isTop = key:find("LEFT") ~= nil, key:find("TOP") ~= nil
        local c = isLeft and cl or cr
        local on = c > 0 and g.bare ~= (isLeft and "left" or "right")
        if on then
            tex:SetTexture(ns.Texture(style.art .. "-corner"), "CLAMP", "CLAMP")
            local u0, u1 = ((cell - 1) * 16 + 0.5) / 128, (cell * 16 - 0.5) / 128
            local v0 = ((isTop and 0 or 16) + (fine and 32 or 0) + 0.5) / 64
            if not isLeft then
                u0, u1 = u1, u0
            end
            tex:SetTexCoord(u0, u1, v0, v0 + 15 / 64)
            tex:ClearAllPoints()
            tex:SetSize(c, c)
            tex:SetPoint(key, s, key, isLeft and d0 or -d0, isTop and -d0 or d0)
            if shape then
                shape.round[key] = true
            end
        end
        tex:SetShown(on)
    end
end

---------------------------------------------------------------------------------------------------
-- Jeweled: a gem in the middle of each end, and of the top and bottom on a tall frame (a window)
---------------------------------------------------------------------------------------------------

local GEM_MIN, GEM_K = 11, 1.9 -- its size: pixels at least, and border widths
local GEM_ROOM, GEM_TALL = 60, 60 -- no gems on anything narrower (buttons); top and bottom from this height
local covered = setmetatable({}, { __mode = "k" }) -- shell -> the end a portrait set into it covers

local function newGems(over)
    local gems = {}
    for _, key in ipairs({ "left", "right", "top", "bottom" }) do
        gems[key] = over:CreateTexture(nil, "OVERLAY", nil, 7)
        gems[key]:SetTexture(ns.Texture("gem"), "CLAMP", "CLAMP")
    end
    return gems
end

-- Each gem hangs on the middle of its own side: DaylightUI resizes windows without laying their shell out again.
local function layoutGems(gems, s, g)
    local W, H, one = g.W, g.H, g.one
    if not (W and H) or W < GEM_ROOM * one then
        return hideRing(gems)
    end
    local size = math.min(H * 0.9, math.max(GEM_MIN * one, g.T * GEM_K))
    size = math.max(2, math.floor(size / one / 2 + 0.5) * 2) * one
    local lx, rx = inAt(g.l, H / 2, g.T / 2, H), inAt(g.r, H / 2, g.T / 2, H)
    local tall = H >= GEM_TALL * one
    local function place(key, side, x, y, on)
        local tex = gems[key]
        tex:ClearAllPoints()
        tex:SetSize(size, size)
        tex:SetPoint("CENTER", s, side, x, y)
        tex:SetShown(on)
    end
    place("left", "LEFT", lx, 0, g.bare ~= "left" and covered[s] ~= "left")
    place("right", "RIGHT", -rx, 0, g.bare ~= "right" and covered[s] ~= "right")
    place("top", "TOP", 0, -g.T / 2, tall)
    place("bottom", "BOTTOM", 0, g.T / 2, tall)
end

---------------------------------------------------------------------------------------------------
-- The band's color
---------------------------------------------------------------------------------------------------

local function at(stops, isLeft)
    return isLeft and stops[1] or stops[#stops]
end

local function paintSide(tex, stops, isLeft, a)
    local c = at(stops, isLeft)
    tex:SetVertexColor(c[1], c[2], c[3], a)
end

local function lighter(value)
    return value + (1 - value) * 0.45
end

-- Gems in no color of their own are a step lighter than the band, so they stand out of it. The left and the right one
-- have a gradient's ends, the others its middle. c: every gem in this color (aggro).
local function gemColor(look, key, c)
    local spot = key == "left" and 0 or key == "right" and 1 or 0.5
    if not c and look.gems then
        return ns.Tints.At(look.gems, spot)
    end
    c = c or look.stops and spot ~= 0.5 and at(look.stops, spot == 0) or look.rest
    return lighter(c[1]), lighter(c[2]), lighter(c[3])
end

local function paintGems(gems, look, c)
    for key, tex in pairs(gems) do
        tex:SetVertexColor(gemColor(look, key, c))
    end
end

local function isLeftKey(key)
    return key == "left" or key:find("LEFT") ~= nil
end

-- The band is in its resting color: no threat, no lit glow, no accent sweep. A color for the outline alone (a
-- tooltip's quality, a picked tile) leaves the band as it is, in DaylightUI too.
local function atRest(s)
    if s.opts.bandColor or s.lean or not Style.IsHeavy(s) then
        return false
    end
    local _, band = Style.RestColors(s)
    if band ~= lookOf(s).rest then
        return false
    end
    local a, _, sweep = Style.ShellSweeps(s)
    return not sweep and not (DUI.ShellGlow and DUI.ShellGlow.Lit(s)), a
end

local rings = setmetatable({}, { __mode = "k" }) -- shell -> its ring
local gemsOf = setmetatable({}, { __mode = "k" }) -- shell or plate -> its gems
local placed = setmetatable({}, { __mode = "k" }) -- shell -> the measures its gems were placed by; nil: no gems
local flagged = setmetatable({}, { __mode = "k" }) -- shell -> { flag, border, band }: a secret flag's colors stand
local reds = setmetatable({}, { __mode = "k" }) -- shell -> { TOP, BOTTOM }: aggro over a gradient, by a secret flag

local function ringAlpha(ring, a)
    for _, tex in pairs(ring) do
        tex:SetAlpha(a)
    end
end

-- Aggro on a frame's border: DaylightUI makes the band 45% of the outline, which drowns under shading. The
-- band takes most of the outline's color and the shading fades. A border in a color with DaylightUI's usual
-- band (70%: quality, a hovered or accent action button) is no alarm: it stays as DaylightUI paints it.
local function isAlarm(border, band)
    return math.max(band[1], band[2], band[3]) < 0.6 * math.max(border[1], border[2], border[3])
end

-- DaylightUI's Elite outline is as dark as threat, but it is only the frame's rank: no alarm. It paints with the
-- very table it keeps in the frame's eliteEdge (an internal); a threat color is another table.
local function isRank(s, border)
    local edge = s:GetParent().eliteEdge
    return type(edge) == "table" and edge == border
end

local function brightBand(border)
    return border[1] * LIT_BAND, border[2] * LIT_BAND, border[3] * LIT_BAND
end

local function paintLit(s)
    local ring, o = rings[s], s.opts
    local lit = o.borderColor
        and o.bandColor
        and Style.IsHeavy(s)
        and isAlarm(o.borderColor, o.bandColor)
        and not isRank(s, o.borderColor)
    if ring then
        ringAlpha(ring, lit and LIT_ALPHA or 1)
    end
    if gemsOf[s] then
        paintGems(gemsOf[s], lookOf(s), o.borderColor)
    end
    if lit and ring then
        local r, g, b = brightBand(o.borderColor)
        local a = Style.ShellSweeps(s)
        for _, list in ipairs({ s.band, s.bandCap, s.bandSlant }) do
            for _, tex in pairs(list) do
                tex:SetVertexColor(r, g, b, a)
            end
        end
    end
end

local function paintBand(s, stops, a)
    local lo, hi = stops[1], stops[#stops]
    for key, tex in pairs(s.band) do
        if key ~= "TOP" and key ~= "BOTTOM" then
            paintSide(tex, stops, isLeftKey(key), a)
        elseif #stops > 2 and Style.PaintEdge then
            Style.PaintEdge(tex, stops, a)
        else
            tex:SetVertexColor(1, 1, 1, a)
            Style.Gradient(tex, "HORIZONTAL", lo[1], lo[2], lo[3], a, hi[1], hi[2], hi[3], a)
        end
    end
    for _, list in ipairs({ s.bandCap, s.bandSlant }) do
        for key, tex in pairs(list) do
            paintSide(tex, stops, isLeftKey(key), a)
        end
    end
end

local flagColors = {} -- "r g b a" -> a color object; a handful of colors, so it stays small
local function colorObject(r, g, b, a)
    a = a or 1
    local key = string.format("%.3f %.3f %.3f %.2f", r, g, b, a)
    flagColors[key] = flagColors[key] or CreateColor(r, g, b, a)
    return flagColors[key]
end

-- Aggro only the client can tell (a secret flag). It picks one color per piece, so DaylightUI's own call
-- would rest a gradient's long edges in its middle color, aggro or not. Ours stay painted, and red edges over
-- them show by the flag; sides, corners and angled ends have one color anyway and pick between two.
-- Two parts, before and after DaylightUI's own. The first gives the band color to hand to it, or nil for its own.
local function beforeFlag(s, flag, border, band)
    if not (styleOf(s) and rings[s]) then
        return nil
    end
    Metal.PlainSlant(s.bandSlant) -- one color per piece from here on
    flagged[s] = { flag = flag, border = border, band = band }
    return { brightBand(border) }
end

local function afterFlag(s, flag, border)
    local ring, look = rings[s], lookOf(s)
    local r, g, b = brightBand(border)
    local rest, a = atRest(s)
    for _, tex in pairs(ring) do
        if tex.SetAlphaFromBoolean then
            tex:SetAlphaFromBoolean(flag, LIT_ALPHA, 1)
        end
    end
    local function pick(tex, on, r2, g2, b2, a2)
        if tex.SetVertexColorFromBoolean then
            tex:SetVertexColorFromBoolean(flag, on, colorObject(r2, g2, b2, a2))
        end
    end
    local gems = gemsOf[s]
    if gems then
        local on = colorObject(gemColor(look, "left", border))
        for key, tex in pairs(gems) do
            pick(tex, on, gemColor(look, key))
        end
    end
    local faced = rest and facedOn(ring, styleOf(s), look)
    local stops = look.stops
    if not (rest and (faced or stops)) then
        return
    end
    if faced then
        Metal.ShownByFlag(ring, flag, a)
    end
    if stops then
        paintBand(s, stops, a)
    end
    local on = colorObject(r, g, b, a)
    for _, list in ipairs({ s.band, s.bandCap, s.bandSlant }) do
        for key, tex in pairs(list) do
            if faced and not (stops and (key == "TOP" or key == "BOTTOM")) then
                local r2, g2, b2 = Metal.FlatOf(ring, key, look.metal)
                pick(tex, on, r2, g2, b2, a)
            elseif not faced and key ~= "TOP" and key ~= "BOTTOM" then
                local c = at(stops, isLeftKey(key))
                pick(tex, on, c[1], c[2], c[3], a)
            end
        end
    end
    if not stops then
        return
    end
    local red = reds[s]
    if not red then
        red = {}
        reds[s] = red
        for _, key in ipairs({ "TOP", "BOTTOM" }) do
            red[key] = s:CreateTexture(nil, "BORDER", nil, 2)
            red[key]:SetAllPoints(s.band[key])
        end
    end
    for key, tex in pairs(red) do
        tex:SetColorTexture(r, g, b, a)
        if Style.ClipLike then
            Style.ClipLike(tex, s.band[key]) -- an angled end's masks
        end
        if tex.SetAlphaFromBoolean then
            tex:SetAlphaFromBoolean(flag, 1, 0)
            tex:Show()
        end
    end
end

local function hideGems(s)
    placed[s] = nil
    if gemsOf[s] then
        hideRing(gemsOf[s])
    end
end

-- The metal's part of a paint: at rest the face shows and DaylightUI's band takes its colors, else neither.
-- Runs after DaylightUI's paint and again after our layout, which comes later (Style.LayoutShell).
local paintFillets
local function paintMetal(s)
    local ring = rings[s]
    Metal.PlainSlant(s.bandSlant)
    if not (ring and facedOn(ring, styleOf(s), lookOf(s))) then
        return
    end
    local rest, a = atRest(s)
    Metal.Shown(ring, rest, a or Style.ShellSweeps(s))
    if rest then
        Metal.PaintBand(ring, Style.Gradient, a, s.band, s.bandCap)
        Metal.PaintSlant(ring, s.bandSlant, a)
    end
    if s.join then
        paintFillets(s.join, s)
    end
end

-- Runs in every layout and every repaint, before a style's own layout: what is no longer ours goes here, since
-- the shell's hidden frames get no OnHide.
local function paintShell(s)
    Shine.Check(s)
    if reds[s] then
        hideRing(reds[s]) -- a repaint drops the flag's colors, DaylightUI's and ours
    end
    flagged[s] = nil
    if not styleOf(s) then
        if rings[s] then
            hideRing(rings[s])
            Metal.Hide(rings[s])
        end
        Metal.PlainSlant(s.bandSlant)
        hideGems(s)
        return
    end
    paintLit(s)
    local rest, a = atRest(s)
    if rest and lookOf(s).stops then
        paintBand(s, lookOf(s).stops, a)
    end
    paintMetal(s)
end

-- shell -> the portrait set into it, as layoutRing's cover, and where its two fillets are (Socket.LayoutEdges)
local covers = setmetatable({}, { __mode = "k" })

-- What the shine asks about a shell. A metal's own color is its mean.
Shine.Use(newRing, layoutRing, function(s)
    if not Looks.fullStyleOf(s) then
        return nil
    end
    local look = lookOf(s)
    return look.shine, look.rest, (Style.ShellSweeps(s)), covers[s]
end)

-- The small curved pieces between a round portrait and the frame's top and bottom edges are the frame's own
-- border to DaylightUI, never red. They take the metal of the bar right beside them.
local FILLET_LIT, FILLET_SHADE = 0.25, 0.7
function paintFillets(j, s)
    local c, ring = covers[s], rings[s]
    if not (c and c.fillet and ring and j.bands and facedOn(ring, styleOf(s), lookOf(s))) then
        return
    end
    local rest, a = atRest(s)
    if not rest then
        return
    end
    for i, tex in ipairs(j.bands) do -- 1 the top edge, 2 the bottom
        local x = c.fillet[i]
        if x then
            local r, g, b = Metal.ColorAt(ring, c.right and c.w - x or x, i == 1 and 0 or c.h, lookOf(s).metal)
            -- No bevel reaches them, so they take its light at the bar's rim: bright on top, shaded below.
            local k, up = i == 1 and 1 - FILLET_LIT or FILLET_SHADE, i == 1 and FILLET_LIT or 0
            tex:SetVertexColor(r * k + up, g * k + up, b * k + up, a)
        end
    end
end

-- A portrait's ring in all the colors. DaylightUI's ring is one solid disc in one color, so upright slices of the same
-- disc go over it, one per step of the gradient, each cut on a whole pixel. On its own a portrait runs through the
-- colors like a frame. Set into a frame it runs outward from it: where the two meet, both are in the frame's color at
-- that end, and the ring shows them all too. DaylightUI's own disc is clear meanwhile, or its one color would show at
-- the smoothed rim and through a see-through border; with a secret flag the client shows it red and the slices not.
local slices = setmetatable({}, { __mode = "k" }) -- DaylightUI's texture -> our slices of it
-- DaylightUI's texture -> the frame its slices are on. A gradient ignores SetAlpha and SetAlphaFromBoolean, so what
-- fades them goes on this frame (as in Style.FadeGate; the same level, so draw layers still decide what is on top).
local gates = setmetatable({}, { __mode = "k" })
local homes = setmetatable({}, { __mode = "k" }) -- join -> { frame, sublevel, shell }, while a ring can take slices

-- What is under them stays clear until DaylightUI paints it again (Style.PaintJoin): its alpha is not ours to guess.
local function dropSlices(src)
    if src and slices[src] then
        hideRing(slices[src])
    end
end

-- span: the width the colors run over, in the middle of src (a halo is wider than its ring).
local function slice(src, home, layer, sub, span, stops, a, blend)
    local w = src:GetWidth()
    local file = src:GetTexture()
    if not file or issecretvalue(w) or issecretvalue(span) or w <= 0 then
        return nil
    end
    local set, one, n = slices[src] or {}, DUI.Pixel.Px(home, 1), #stops - 1
    slices[src] = set
    local gate = gates[src]
    if not gate then
        gate = CreateFrame("Frame", nil, home)
        gate:SetAllPoints(home)
        gate:EnableMouse(false)
        gates[src] = gate
    end
    gate:SetFrameLevel(home:GetFrameLevel())
    local function cut(i)
        if i == 0 or i == n then
            return i == 0 and 0 or w
        end
        return math.floor((w / 2 + span * (i / n - 0.5)) / one + 0.5) * one
    end
    for i = 1, math.max(n, #set) do
        local tex = set[i]
        if not tex then
            tex = gate:CreateTexture(nil, layer, nil, sub)
            set[i] = tex
        end
        if i <= n then
            local x0, x1, p, q = cut(i - 1), cut(i), stops[i], stops[i + 1]
            tex:SetTexture(file)
            tex:SetTexCoord(x0 / w, x1 / w, 0, 1)
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", src, "TOPLEFT", x0, 0)
            tex:SetPoint("BOTTOMRIGHT", src, "BOTTOMRIGHT", x1 - w, 0)
            tex:SetBlendMode(blend)
            Style.Gradient(tex, "HORIZONTAL", p[1], p[2], p[3], a, q[1], q[2], q[3], a)
        end
        tex:SetShown(i <= n and cut(i) > cut(i - 1))
    end
    return gate
end

local function outward(j, stops)
    if j.sweep then
        return stops
    end
    local out = {}
    for i, c in ipairs(stops) do
        out[#stops + 1 - i] = c
    end
    return out
end

-- Ours or DaylightUI's: flag is a secret yes or no for its red, which the client answers. srcs: DaylightUI's textures
-- the slices stand in for. They are plain from here on, so the client can pick between red at alpha a and clear.
local function byFlag(j, gate, srcs, flag, a)
    local on = type(flag) ~= "nil" and gate.SetAlphaFromBoolean and j.boolColors and j.boolColors.on
    if on then
        gate:SetAlphaFromBoolean(flag, 0, 1)
    else
        gate:SetAlpha(1)
    end
    for _, tex in ipairs(srcs) do
        if on and tex.SetVertexColorFromBoolean then
            tex:SetVertexColorFromBoolean(flag, colorObject(on.r, on.g, on.b, a), colorObject(1, 1, 1, 0))
        else
            tex:SetVertexColor(1, 1, 1, 0)
        end
    end
end

-- join -> its shading ({ disc = its two halves, box = ring, collar = its metal face })
local shades = setmetatable({}, { __mode = "k" })

-- Whether a portrait's ring wears a metal face, as facedOn for its frame.
local function joinFaced(j, s)
    local sh, style = shades[j], styleOf(s)
    local on = sh and (sh.collar and sh.collar.on or sh.box and Metal.IsOn(sh.box))
    return on and style ~= nil and faceFor(style, lookOf(s)) ~= nil or false
end

-- Runs last, once DaylightUI and we have painted the ring whole.
local function paintSlices(j, s, flag)
    for _, key in ipairs({ "band", "glow", "glowTight" }) do
        dropSlices(j[key])
    end
    local home, style, colors = homes[j], styleOf(s), lookOf(s).stops
    if not (home and style and not style.metal and colors and j.band:IsShown()) then
        return
    end
    local rest, a = atRest(s)
    rest = rest and not joinFaced(j, s) -- (the face has all the colors)
    -- (Neon's white core line, when the player turned it up, would lie under them.)
    if rest and not j.color and not j.litNow and not (j.core and j.core:IsShown()) then
        local gate = slice(j.band, home[1], "BACKGROUND", home[2], j.band:GetWidth(), outward(j, colors), a, "BLEND")
        if gate then
            byFlag(j, gate, { j.band, unpack(j.rings or {}) }, flag, a)
        end
    end
    -- Neon's light round the ring, in the colors the frame's own light has.
    local Glow = DUI.ShellGlow
    local spec = style.glow and j.glowOn and Glow and Glow.OfJoin(j, s)
    if not spec then
        return
    end
    -- (As DaylightUI has it: a light its owner colors for now does not follow aggro.)
    local border = spec.color == "border" and j.glowOver == nil
    if border and j.color or not Style.StopsBetween then
        return
    end
    local lo, hi = Glow.Colors(spec, s, j.glowOver)
    local stops = lo ~= hi and (Style.StopsBetween(lo, hi) or { lo, hi })
    for _, key in ipairs(stops and { "glow", "glowTight" } or {}) do
        local src = j[key]
        if src and src:IsShown() then
            local layer, sub = src:GetDrawLayer()
            local strength = key == "glow" and spec.a or spec.tight
            local around, light = j.band:GetWidth(), outward(j, stops)
            local gate = slice(src, src:GetParent(), layer, sub, around, light, strength, spec.blend)
            if gate then
                byFlag(j, gate, { src }, border and flag or nil, strength)
            end
        end
    end
end

-- Under the slices a ring set into the frame takes the color of its own end.
local joinOf = setmetatable({}, { __mode = "k" }) -- unit frame -> the join shaded last

local function eachShade(j, fn, ...)
    local sh = shades[j]
    if sh then
        for _, set in ipairs({ sh.disc, sh.box }) do
            for _, tex in pairs(set) do
                fn(tex, ...)
            end
        end
    end
end

-- Takes our shading, slices and metal off a portrait's ring. DaylightUI has to paint it again: its own ring is clear
-- under slices.
local function clearJoin(j)
    homes[j] = nil
    for _, key in ipairs({ "band", "glow", "glowTight" }) do
        dropSlices(j[key])
    end
    local sh = shades[j]
    if sh then
        hideRing(sh.disc)
        if sh.box then
            hideRing(sh.box)
            Metal.Hide(sh.box)
        end
        Metal.HideCollar(sh.collar)
    end
end

local function setAlpha(tex, a)
    tex:SetAlpha(a)
end

local function flagAlpha(tex, flag)
    if tex.SetAlphaFromBoolean then
        tex:SetAlphaFromBoolean(flag, LIT_ALPHA, 1)
    end
end

-- The client's pick for a ring rests in the band's one flat color: a gradient's middle. Ours is its end's.
local function fixJoinFlag(j, s)
    local bc, stops = j.boolColors, lookOf(s).stops
    if not (bc and stops and styleOf(s)) or j.litNow or not atRest(s) then
        return
    end
    local c = at(stops, j.side ~= "right")
    bc.off = colorObject(c[1], c[2], c[3], bc.a)
    for _, list in ipairs({ { j.band }, j.rings or {} }) do
        for _, tex in ipairs(list) do
            if tex.SetVertexColorFromBoolean then
                tex:SetVertexColorFromBoolean(j.flag, bc.on, bc.off)
            end
        end
    end
end

-- The collar's metal follows the ring's color as a frame's does. how: true or false, or a secret flag.
local function paintCollar(j, s, on, flag)
    local sh = shades[j]
    if not sh then
        return
    end
    local a = Style.ShellSweeps(s)
    if sh.box then
        Metal.Shown(sh.box, on, a)
        if on and type(flag) ~= "nil" then
            Metal.ShownByFlag(sh.box, flag, a)
        end
    end
    if sh.collar and sh.collar.on then
        Metal.PaintCollar(sh.collar, on, a, flag, joinFaced(j, s) and j.band:IsShown() and a or 0)
    end
end

local function paintWhole(j, s)
    local style = styleOf(s)
    local there = j.band:IsShown() -- DaylightUI paints a join it has put away, too
    if there then
        paintFillets(j, s)
    end
    paintCollar(j, s, there and joinFaced(j, s) and not j.color and not j.litNow and atRest(s) or false, j.flag)
    if not style or not there then
        return eachShade(j, setAlpha, 0)
    end
    if type(j.flag) ~= "nil" then
        eachShade(j, flagAlpha, j.flag)
        return fixJoinFlag(j, s)
    end
    eachShade(j, setAlpha, j.color and LIT_ALPHA or 1)
    local stops = lookOf(s).stops
    if not stops or j.color or j.litNow then
        return
    end
    local rest, a = atRest(s)
    if not rest then
        return
    end
    for _, list in ipairs({ { j.band }, j.rings or {}, j.bands or {} }) do
        for _, tex in ipairs(list) do
            paintSide(tex, stops, j.side ~= "right", a)
        end
    end
    if facedOn(rings[s], style, lookOf(s)) then
        return paintFillets(j, s)
    end
    -- The two curved joints: the bar's color right beside them.
    local c = covers[s]
    for i, x in pairs(c and c.fillet or {}) do
        local tex = x and j.bands and j.bands[i]
        if tex then
            local r, g, b = ns.Tints.At(stops, (c.right and c.w - x or x) / c.w)
            tex:SetVertexColor(r, g, b, a)
        end
    end
end

local function paintJoin(j, s)
    paintWhole(j, s)
    paintSlices(j, s, j.flag)
end

---------------------------------------------------------------------------------------------------
-- The styles
---------------------------------------------------------------------------------------------------

-- An end's line at a shell's own top and bottom, from its slant ({ side, cut, under, ref }).
local function endOf(sl, side, H)
    local e = { angled = false, top = 0, bottom = 0 }
    if not sl or not H or not (sl.side == side or sl.side == "both") or not (sl.cut and sl.cut > 0) then
        return e
    end
    e.angled, e.cut = true, sl.cut
    if sl.under == side or sl.under == "both" then
        e.top = sl.cut
        return e
    end
    local refH = sl.ref and sl.ref.height or H
    local drop = sl.ref and sl.ref.drop or 0
    if type(drop) == "table" then
        drop = drop[side] or 0
    end
    e.top = sl.cut * math.max(0, refH - drop - H) / refH
    e.bottom = e.top + sl.cut * H / refH
    return e
end

-- The metal goes over the band (and DaylightUI's lit line, sublevel 2) and under the bevel.
-- face: which, or nil for none. tint: its colors, when it has none of its own.
local function layoutMetal(ring, parent, over, g, sublevel, face, tint)
    local shape = face and ring.TOP:IsShown() and quadsOf[ring]
    for key, tex in pairs(ring) do
        if not (key:find("^TOP.") or key:find("^BOTTOM.")) then -- (all but the corners)
            tex:SetDrawLayer("BORDER", face and sublevel + 2 or sublevel - 1)
        end
    end
    if shape then
        Metal.Layout(ring, parent, over, shape, g, sublevel, face, tint)
    else
        Metal.Hide(ring)
    end
end

local function onePixel(frame)
    return DUI.Pixel.Px(frame, 1)
end

---------------------------------------------------------------------------------------------------
-- The client's aura buttons, and what an error costs
---------------------------------------------------------------------------------------------------

local function weak()
    return setmetatable({}, { __mode = "k" })
end

-- DaylightUI's Cooldown Manager puts whole shells on the client's aura buttons, its buff icons put a glow there.
-- While auras are secret (a fight, a boss, a keystone, a PvP match) the client refuses every call on such a button
-- and on all that was made on it, ours too. So no clean-up may touch them then: DUI.AfterRestrictions runs it later.
-- They may take no script either (DaylightUI notes that in alwaysLayout), and nobody repaints them with the rest.
-- Asked while the frame is open, when we first draw on it, and kept.
local auraButtons = weak() -- frame -> true or false
local function onAuraButton(frame)
    local on = auraButtons[frame]
    if on == nil then
        on = frame.alwaysLayout == true and not (frame.opts and frame.opts.quiet)
        local up = frame
        for _ = 1, 2 do -- a shell's frame is the button, or lies on it
            up = not on and up and up:GetParent()
            on = on or up and type(up.SetApplicationCount) == "function" or false
        end
        auraButtons[frame] = on
        Looks.placeBy[frame] = on and "frame" or Looks.placeBy[frame] -- it can be asked nothing later
        Looks.aura[frame] = on or nil
    end
    return on
end

local active = false -- our hooks are in place
local fail
-- For work on all borders at once: the first error in it is the end of them all, see fail() below.
local guard = ns.Guard("bordersError", function()
    fail()
end)

-- For work on one border: each(kind, fn) runs fn, and an error leaves that one border to DaylightUI. Whose border it
-- is, by kind, from what fn is given:
local OWNER = {
    shell = function(s)
        return s
    end,
    layer = function(layer)
        return layer:GetParent()
    end,
    join = function(_, s)
        return s
    end,
    unit = function(f)
        return Style.GetShell(f)
    end,
    plate = function(b)
        return b
    end,
}
local MOST = 5 -- so many borders lost under one style, and it is no accident: all go
local spared, lost = weak(), 0 -- shell or nameplate -> true: an error happened on it, and we leave it alone
local restoreShell, restorePlate

local function lose(owner, kind, err)
    spared[owner] = true
    lost = lost + 1
    if lost >= MOST then
        guard(error)(err, 0) -- (reported once: ns.Report knows it)
    else
        ns.Try(kind == "plate" and restorePlate or restoreShell, owner)
    end
end

local function each(kind, fn)
    local ownerOf, whole = OWNER[kind], guard(fn)
    return function(...)
        if not active or ns.bordersError then
            return nil
        end
        local found, owner = ns.Try(ownerOf, ...)
        if not found or owner == nil then
            return whole(...)
        elseif spared[owner] then
            return nil
        end
        local ran, out = ns.Try(fn, ...)
        if ran then
            return out
        end
        lose(owner, kind, out)
    end
end

-- fn(s, w, h) runs when over gets another size. DaylightUI lays an aura button's shell out itself at every change.
local function watchSize(over, s, fn)
    if onAuraButton(s) then
        return
    end
    local run = each("shell", fn)
    ns.Try(over.SetScript, over, "OnSizeChanged", function(_, w, h)
        run(s, w, h)
    end)
end

-- A size as we can use it: nil when it is secret, or while the frame has none.
local function known(size)
    return type(size) == "number" and not issecretvalue(size) and size > 0 and size or nil
end

local function endsOf(s, H)
    local frame = s:GetParent()
    local sl = Style.GetSlant and Style.GetSlant(frame)
    local left, right = endOf(sl, "left", H), endOf(sl, "right", H)
    if ns.EndPieces then
        ns.EndPieces.Read(left, frame, "left")
        ns.EndPieces.Read(right, frame, "right")
    end
    return left, right
end

-- shell -> { over, style, g }: its last layout, laid again when its portrait or its size changes
local laid = setmetatable({}, { __mode = "k" })

local function layShell(s, over, style, g)
    local face, tint = faceFor(style, lookOf(s))
    g.cover = face and g.H and covers[s] or nil
    layoutRing(rings[s], s, style, g, face)
    layoutMetal(rings[s], s, over, g, 3, face, tint)
    laid[s] = { over = over, style = style, g = g, faced = face ~= nil }
end

-- DaylightUI painted before a layout of ours: on a frame's first one there was nothing of ours to paint, and after
-- a resize the metal's colors are the old size's.
local function paintLaid(s)
    paintLit(s)
    paintMetal(s)
end

-- The metal again, on a frame whose portrait or size has changed. A secret flag's colors go back on after it.
local function relayMetal(s)
    local last, by = laid[s], flagged[s]
    if not (last and last.faced and styleOf(s) == last.style) then
        return
    end
    local had = Metal.IsOn(rings[s])
    layShell(s, last.over, last.style, last.g)
    if had and not Metal.IsOn(rings[s]) then
        ns.Try(Style.PaintShellColors, s) -- too small for a face now: the band has its colors, not the border's own
    end
    paintLaid(s)
    if by then
        ns.Try(Style.ShellColorsFromBoolean, s, by.flag, by.border, by.band)
    end
end

-- The shell has another size, maybe without a layout: whether gems fit, how many and how large, and the metal.
local function resize(s, w, h)
    local g = laid[s] and laid[s].g
    if Width.Changed(s) then
        return Style.LayoutShell(s) -- which comes back here with nothing left to change
    elseif not (styleOf(s) and g and known(w) and known(h)) then
        return
    end
    g.W, g.H = w, h
    g.l, g.r = endsOf(s, h)
    if placed[s] and gemsOf[s] then
        layoutGems(gemsOf[s], s, g)
    end
    relayMetal(s)
    Shine.Lay(s, laid[s].over, g)
end

local function layoutShell(style, layer, look)
    if style.glass then
        return Glass.Layout(layer, look, watchSize)
    end
    local s = layer:GetParent()
    local ring = layer.lustreRing
    local cut = Style.GetCut and look.frame and Style.GetCut(look.frame) or 0
    if not look.heavy or look.border[4] == 0 or cut > 0 then
        Shine.Hide(s)
        if ring then
            hideRing(ring)
            Metal.Hide(ring)
            Metal.PlainSlant(s.bandSlant)
            laid[s] = nil
            hideGems(s)
        end
        return
    end
    if not ring then
        local over = CreateFrame("Frame", nil, layer)
        over:SetAllPoints(layer)
        over:EnableMouse(false)
        layer.lustreOver = over
        ring = newRing(s, over, 2)
        layer.lustreRing = ring
        rings[s] = ring
        watchSize(over, s, resize)
    end
    layer.lustreOver:SetFrameLevel(s:GetParent():GetFrameLevel() + 11)
    local W, H = known(look.w), known(look.h)
    local left, right = endsOf(s, H)
    local g = {
        T = look.borderPx,
        R = look.cornerPx,
        one = onePixel(s),
        W = W,
        H = H,
        l = left,
        r = right,
        bare = s.opts.coveredEnd,
    }
    layShell(s, layer.lustreOver, style, g)
    if style.gems then
        gemsOf[s] = gemsOf[s] or newGems(layer.lustreOver)
        placed[s] = g
        layoutGems(gemsOf[s], s, g)
    else
        hideGems(s)
    end
    paintLaid(s)
    Shine.Lay(s, layer.lustreOver, g)
end

-- Neon's light is DaylightUI's own border glow, held in our color while the style is picked. It follows
-- angled ends, portraits and nameplates, and the player's own glow comes back with API.Off. Glass holds one only
-- when the player picks it, at DaylightUI's own size and strength for it, and is lit by it.
--
-- Who changes one of the held settings takes it back: DaylightUI drops our hold on it. We remember that in our own
-- setting "borderGlowKept" (their names, a space between), so that neither the next color nor a reload takes it
-- again. Picking the style or its glow again clears it.
local GLASS_GLOW = { soft = { px = 8, a = 0.5 }, neon = { px = 16, a = 0.6 } }
local held, heldFor
local heldPaths = {} -- the settings we hold now: name -> true
local noting = false -- we write borderGlowKept ourselves
-- Windows, frames and nameplates with different lights cannot share DaylightUI's one setting. Then we hold nothing and
-- answer for each when DaylightUI asks what its glow is (wrapLights).
local splitLights = false
local lights = {} -- place -> the glow settings its style brings, or nil

local function setKept(names)
    noting = true
    ns.Set("borderGlowKept", names)
    noting = false
end

local function keptGlow()
    local names = ns.Get("borderGlowKept")
    return type(names) == "string" and names or ""
end

-- The light a look brings: a key that changes with it, and the glow settings that make it. nil for none.
local function lightOf(look)
    local style = look.style
    local glass = style and style.glass and look.glow or "off"
    if not (style and (style.glow or glass ~= "off")) then
        return nil
    end
    local lo, hi = look.read[1], look.read[#look.read]
    -- "border" rests in the accent and turns red with aggro; a color of our own cannot do the second.
    local mode = look.word == "accent" and "border" or #look.read > 1 and "custom2" or "custom"
    local set = GLASS_GLOW[glass]
    return table.concat({ mode, glass, lo[1], lo[2], lo[3], hi[1], hi[2], hi[3] }, " "),
        {
            glow = set and glass or "soft",
            glowLit = set ~= nil,
            glowColor = mode,
            glowCustom = { lo[1], lo[2], lo[3] },
            glowCustom2 = { hi[1], hi[2], hi[3] },
            glowPx = set and set.px or 9,
            glowAlpha = set and set.a or 0.7,
            glowBlend = set and "normal" or "add",
            glowShadow = false,
            glowCore = set and 0 or nil, -- (its core line would be a solid one under the glass)
            glowTight = set and 0.6 or nil,
        }
end

--- True when a place's border (no place: all borders) brings a light that the player has switched off in DaylightUI.
function Borders.LightIsOff(place)
    if splitLights or keptGlow() == "" or API.GetSetting("general", "glow") ~= "off" then
        return false
    end
    return lightOf(looks[place] or ALL) ~= nil
end

local halos = weak() -- a glow's ring of textures whose long edges we had split -> the frame they are on
local lateHalos = weak() -- those on aura buttons, to be joined when the client lets us
local function joinHalo(set)
    Style.JoinEdge(set.TOP)
    Style.JoinEdge(set.BOTTOM)
end
local function joinLateHalos()
    local now = lateHalos
    lateHalos = weak()
    for set in pairs(now) do
        ns.Try(joinHalo, set)
    end
end

-- DaylightUI draws the shells on aura buttons again only when a General glow setting changes, and lights that differ
-- hold none. So we ask for them ourselves. It leaves glowSeen on each such shell: we find them by it, those from before
-- the lights differed too, and need no hook for it. Only a click on our page, a login or a profile comes here.
local function relayUntracked()
    if type(EnumerateFrames) ~= "function" then
        return
    end
    local found = {} -- first all, as a layout may make new frames
    local frame = EnumerateFrames()
    while frame do
        if rawget(frame, "glowSeen") then
            found[#found + 1] = frame
        end
        frame = EnumerateFrames(frame)
    end
    for _, s in ipairs(found) do
        ns.Try(Style.LayoutShell, s)
    end
end

-- True when it changed. none: no light of ours at all.
local wrapLights
local function holdGlow(none)
    local first, values
    local keys, split = {}, false
    lights = {}
    for i, place in ipairs(none and {} or used) do
        local key, light = lightOf(looks[place])
        lights[place], keys[i] = light, place .. " " .. (key or "-")
        if i == 1 then
            first, values = key, light
        end
        split = split or key ~= first
    end
    local kept = keptGlow()
    local want = split and table.concat(keys, " ") or first and first .. " " .. kept or nil
    if want == heldFor then
        return false
    end
    if held then
        for set, home in pairs(halos) do -- before DaylightUI paints its own light again
            halos[set] = nil
            if onAuraButton(home) then
                lateHalos[set] = true
            else
                ns.Try(joinHalo, set)
            end
        end
        if next(lateHalos) then
            DUI.AfterRestrictions(joinLateHalos, "Lustre:halos")
        end
        API.Off(held)
    end
    held, heldFor, heldPaths = nil, want, {}
    local wasSplit = splitLights
    wrapLights(split)
    if want and not split then
        for name in string.gmatch(kept, "%S+") do
            values[name] = nil
        end
        for name in pairs(values) do
            heldPaths[name] = true
        end
        held = next(values) and me.Override("general", values) or nil
    end
    if split or wasSplit then
        DUI.AfterRestrictions(relayUntracked, "Lustre:lights")
    end
    return true
end

-- Registering a style that is picked has DaylightUI paint every border again, after a fight if need be.
local function register(style)
    me.AddShellStyle(style.id, {
        label = style.label,
        desc = style.desc,
        hide = {},
        layout = each("layer", function(layer, look)
            layoutShell(style, layer, look)
        end),
    })
end

local plateRings = setmetatable({}, { __mode = "k" })

-- Lays a nameplate's border out again with DaylightUI's own code, so that what we had changed or put away returns.
local function relayPlate(b)
    local Body, g = ns.Internal("Nameplates", "Body"), b.geo
    if Body and type(Body.Layout) == "function" and g and not b.shellMode then
        ns.Try(Body.Layout, b, g.r.top, g.r.bottom, g.l.top, g.l.bottom)
    end
end

local function hideSet(set)
    if set then
        hideRing(set)
        Metal.Hide(set)
    end
end

-- Takes all of ours off one shell. DaylightUI's band keeps its last color until it paints again.
local function clearShell(s)
    Shine.Hide(s)
    hideSet(rings[s])
    hideSet(gemsOf[s])
    hideSet(reds[s])
    Metal.PlainSlant(s.bandSlant)
    placed[s], laid[s], covers[s], flagged[s] = nil, nil, nil, nil
    Glass.Clear(s)
end

local late = weak() -- shells on aura buttons, to be cleared when the client lets us
local function clearLate()
    local now = late
    late = weak()
    for s in pairs(now) do
        ns.Try(clearShell, s)
        -- Nobody else has these painted again. With a style of ours picked since, this draws it.
        ns.Try(Style.LayoutShell, s)
    end
end

local function putOff(s)
    late[s] = true
    DUI.AfterRestrictions(clearLate, "Lustre:borders")
end

function restorePlate(b)
    local had = plateRings[b] ~= nil
    hideSet(plateRings[b])
    hideSet(gemsOf[b])
    if had and Style.JoinEdge and b.layers.band.mid then
        Style.JoinEdge(b.layers.band.mid)
    end
    if Glass.ClearPlate(b) or had or spared[b] then -- (an error before its first piece: the band has our color)
        relayPlate(b)
    end
end

-- After an error on it: DaylightUI's own border, with the colors it stands in now.
function restoreShell(s)
    if onAuraButton(s) then
        return putOff(s)
    end
    local by, j = flagged[s] or Glass.FlagOf(s), joinOf[s:GetParent()]
    ns.Try(clearShell, s)
    ns.Try(Style.PaintShellColors, s)
    if j then
        ns.Try(clearJoin, j)
        ns.Try(Glass.ClearJoin, j)
        ns.Try(Style.PaintJoin, j, s)
    end
    if by then
        ns.Try(Style.ShellColorsFromBoolean, s, by.flag, by.border, by.band)
    end
end

-- A portrait's shading, out of sight: the next paint of a style brings it back where it is.
local function fadeJoin(j)
    eachShade(j, setAlpha, 0)
    Metal.HideCollar(shades[j].collar)
    Metal.Hide(shades[j].box)
end

-- Frames DaylightUI does not lay out while they are hidden: nothing of ours may wait on them. Our hooks are gone,
-- so what DaylightUI paints here is its own. One frame that refuses does not keep the others from it.
local function hideAll()
    local shells, plates = {}, {}
    for _, list in ipairs({ rings, Glass.panes }) do
        for s in pairs(list) do
            shells[s] = true
        end
    end
    for _, list in ipairs({ plateRings, Glass.plates }) do
        for b in pairs(list) do
            plates[b] = true
        end
    end
    Glass.Stop()
    for s in pairs(shells) do
        if onAuraButton(s) then
            putOff(s)
        else
            ns.Try(clearShell, s)
        end
    end
    for b in pairs(plates) do
        ns.Try(restorePlate, b)
    end
    for j in pairs(shades) do
        ns.Try(fadeJoin, j)
    end
    -- DaylightUI's ring is clear under our slices: painted again, on a hidden portrait too.
    for j, home in pairs(homes) do
        homes[j] = nil
        for _, key in ipairs({ "band", "glow", "glowTight" }) do
            ns.Try(dropSlices, j[key])
        end
        ns.Try(Style.PaintJoin, j, home[3])
    end
end

---------------------------------------------------------------------------------------------------
-- Nameplates: they draw their border themselves, without Style.Shell, so no shell style reaches them.
---------------------------------------------------------------------------------------------------

local PLATE_LOOK = { "Nameplates", "frameStyle" }

-- A plate's band has one long middle piece. More than two colors go over it in DaylightUI's own split pieces, as on a
-- frame's edges. They are square, so the outer two take the lean of an angled end. True when they were painted.
local function sweepMiddle(mid, g, stops, a)
    if
        #stops < 3
        or not (Style.PaintEdge and Style.EdgePieces and Style.JoinEdge)
        or InCombatLockdown() and not Style.EdgePieces(mid)
    then
        return false -- (none are made in a fight: two colors until the next paint after it)
    end
    local pieces = Style.PaintEdge(mid, stops, a)
    local d, H = g.one, g.H
    pieces[1]:SetVertexOffset(2, inAt(g.l, H - d, d, H) - inAt(g.l, d, d, H), 0)
    pieces[#pieces]:SetVertexOffset(4, inAt(g.r, d, d, H) - inAt(g.r, H - d, d, H), 0)
    return true
end

-- DaylightUI's resting band color for a nameplate, which it looks up without saying for whom.
local function plateBand(gen)
    local _, band
    if Looks.apart then
        _, band = during("plate", true, Style.RestColorsOf, gen, true)
    else
        _, band = Style.RestColorsOf(gen, true)
    end
    return band
end

local function platePaint(b)
    if Style.JoinEdge and b.layers.band.mid then
        Style.JoinEdge(b.layers.band.mid) -- DaylightUI has just painted the middle whole
    end
    local g, ring, look = b.geo, plateRings[b], looks.plate
    local style = banded(look.style)
    local lit = b.borderColor and b.bandColor and isAlarm(b.borderColor, b.bandColor)
    if gemsOf[b] and style then
        paintGems(gemsOf[b], look, b.borderColor)
    end
    if ring and style then
        ringAlpha(ring, lit and LIT_ALPHA or 1)
        if lit then
            local r, gr, bl = brightBand(b.borderColor)
            local a = b.opts.noBorder and 0 or Style.LookOf(PLATE_LOOK).borderAlpha
            for _, list in ipairs({ b.layers.band, b.bandCap }) do
                for _, tex in pairs(list) do
                    tex:SetVertexColor(r, gr, bl, a)
                end
            end
        end
    end
    local faced = ring and facedOn(ring, style, look)
    if faced then
        Metal.Shown(ring, false, 1)
    end
    -- (Threat always colors the band. The focus look colors only the outline: the band keeps ours then.)
    if not (style and (look.stops or faced or style.metal) and g and g.heavy) or b.bandColor then
        return
    end
    local gen = Style.LookOf(PLATE_LOOK)
    -- Gradient window borders only counts with a gradient accent; DaylightUI leaves it on without one.
    local sweeps = gen.gradientBorder and type(Style.AccentPair) == "function" and Style.AccentPair()
    local lightOn = not b.borderColor and b.glow and b.glow.on and b.glow.spec.lit
    if plateBand(gen) ~= look.rest or sweeps or lightOn then
        return
    end
    local a = b.opts.noBorder and 0 or gen.borderAlpha
    if look.stops then
        local lo, hi = at(look.stops, true), at(look.stops, false)
        for key, tex in pairs(b.layers.band) do
            if key == "mid" then
                if not sweepMiddle(tex, g, look.stops, a) then
                    tex:SetVertexColor(1, 1, 1, 1)
                    Style.Gradient(tex, "HORIZONTAL", lo[1], lo[2], lo[3], a, hi[1], hi[2], hi[3], a)
                end
            else
                paintSide(tex, look.stops, isLeftKey(key), a)
            end
        end
        for key, tex in pairs(b.bandCap) do
            paintSide(tex, look.stops, isLeftKey(key), a)
        end
    end
    if faced then
        Metal.Shown(ring, true, a)
        Metal.PaintBand(ring, Style.Gradient, a, b.layers.band, b.bandCap)
    end
end

local function plateLayout(b)
    -- DaylightUI's plates know nothing of a halo's split pieces: they show and hide with their edge.
    for _, set in ipairs({ b.glow and b.glow.wide or {}, b.glow and b.glow.tight or {} }) do
        for _, tex in ipairs({ set.TOP, set.BOTTOM }) do
            if Style.ShowEdge and Style.EdgePieces and Style.EdgePieces(tex) then
                Style.ShowEdge(tex, tex:IsShown())
            end
        end
    end
    local style = banded(looks.plate.style)
    local ring = plateRings[b]
    local g = b.geo
    if not (style and g and g.heavy) or b.shellMode or b.opts.noBorder then
        if ring then
            hideRing(ring)
            Metal.Hide(ring)
        end
        if gemsOf[b] then
            hideRing(gemsOf[b])
        end
        return
    end
    local face, tint = faceFor(style, looks.plate)
    if not ring or style.gems and not gemsOf[b] or face and not Metal.Made(ring, tint) then
        if InCombatLockdown() then
            hideSet(ring)
            hideSet(gemsOf[b])
            return -- the plate's next layout after the fight makes them
        end
        ring = ring or newRing(b.holder, b.over, 3)
        plateRings[b] = ring
        gemsOf[b] = style.gems and newGems(b.over) or gemsOf[b]
    end
    layoutRing(ring, b.holder, style, g, face)
    layoutMetal(ring, b.holder, b.over, g, 4, face, tint)
    if style.gems then
        layoutGems(gemsOf[b], b.holder, g)
    elseif gemsOf[b] then
        hideRing(gemsOf[b])
    end
    platePaint(b)
end

-- What is hooked now, in three lists: while a style of ours is on, while a place has a border of its own, and while the
-- places have different lights. hook() adds a guarded call after one of DaylightUI's functions.
local handles, placeHandles, lightHandles = {}, {}, {}
local function keep(handle, list)
    if type(handle) ~= "table" then
        error("DaylightUI refused a hook")
    end
    list = list or handles
    list[#list + 1] = handle
end
local function hook(tbl, name, fn, kind)
    keep(me.Hook(tbl, name, each(kind, fn)))
end
local function drop(list)
    for i = #list, 1, -1 do
        me.Unhook(table.remove(list, i))
    end
end

local function has(tbl, first, second)
    return tbl and type(tbl[first]) == "function" and type(tbl[second]) == "function"
end

---------------------------------------------------------------------------------------------------
-- A portrait set into its frame: the shading runs on round its ring.
---------------------------------------------------------------------------------------------------

-- Tells the frame's metal where its portrait is. Its top and bottom edges begin at the ring's own band, as they
-- are drawn over it: a ring turned red must stay whole.
local COVER_KEYS = { "right", "cy", "r", "off", "square", "wide", "w", "h" }
local FILLET_IN = 2 -- pixels past the ring where a fillet's colored part has its middle
local function setCover(f, s, geo)
    local w, h = f:GetWidth(), f:GetHeight()
    local c
    if geo and not geo.free and f.socketOn and not issecretvalue(w) and not issecretvalue(h) then
        local one = onePixel(f)
        c = {
            right = geo.outerRight and true or false,
            cy = h / 2 - (f.portraitY or 0),
            off = geo.off or 0,
            square = geo.shapeArt ~= nil,
            wide = geo.wide or 0,
            w = w,
            h = h,
        }
        -- (A hard end a third of a pixel out keeps off the round ring's smooth rim.)
        c.r = geo.half - (c.square and one or 0.7 * one)
        if not c.square then
            c.fillet = {}
            for i, y in ipairs({ 0, h }) do
                local dy = y - c.cy
                local x = math.abs(dy) < geo.half and math.sqrt(geo.half * geo.half - dy * dy) - c.off
                c.fillet[i] = x and x + FILLET_IN * one
            end
        end
    end
    local old = covers[s]
    local same = (old == nil) == (c == nil)
    for _, k in ipairs(c and old and COVER_KEYS or {}) do
        same = same and old[k] == c[k]
    end
    covers[s] = c
    if not same then
        relayMetal(s)
        Shine.Relay(s)
    end
end

-- One texture in two halves on the frame just under the portrait, over both parts of the ring (the shell's and the one
-- inside the bar). A square portrait takes four edges like a bar. Its angled one has the
-- colors but no shading.
local function shadeJoin(f, geo, Socket)
    local s = Style.GetShell(f)
    if s then
        setCover(f, s, geo)
    end
    local j = s and Socket.Join(f) or nil
    -- The portrait went away, or moved between the frame and a place of its own: that is another join, and
    -- DaylightUI does not hide the frame the old one's shading is on.
    local old = joinOf[f]
    joinOf[f] = j
    if old and old ~= j then
        clearJoin(old)
    end
    local under = j and not f.portraitFree and (j.side or "left") or nil
    if s and covered[s] ~= under then
        covered[s] = under -- the portrait is there: no gem under it
        if placed[s] and gemsOf[s] then
            layoutGems(gemsOf[s], s, placed[s])
        end
    end
    if not j then
        return
    end
    local sh = shades[j]
    local home = f.portraitFree and f.portrait or f.socket
    local style = styleOf(s)
    local sub = f.portraitFree and -4 or 2 -- the slices' and the metal's; the shading goes over them
    local mine = homes[j] ~= nil or style ~= nil
    clearJoin(j)
    homes[j] = home and style and { home, sub, s } or nil
    local T = home and DUI.Pixel.Px(home, Style.BorderPx(f)) or 0
    local one = home and onePixel(home) or 1
    local t = T - 2 * one
    local round, square = geo and not geo.shapeArt and (geo.wide or 0) == 0, geo and geo.shapeArt == "square"
    local on = style and home and j.band:IsShown() and t >= SHADE_MIN * one * 0.99 and (round or square)
    on = on and geo.half > T -- else the ring has no hole
    if on and not sh then
        sh = {
            disc = {
                LEFT = home:CreateTexture(nil, "BACKGROUND", nil, sub + 1),
                RIGHT = home:CreateTexture(nil, "BACKGROUND", nil, sub + 1),
            },
        }
        shades[j] = sh
    end
    if not on then
        if mine then
            -- DaylightUI's first, ours after it: what was clear under slices is needed again
            ns.Try(Style.PaintJoin, j, s)
        end
        return
    end
    local face, tint = faceFor(style, lookOf(s))
    tint = tint and outward(j, tint)
    if square then
        if not sh.box then
            sh.frame = CreateFrame("Frame", nil, home)
            sh.box = newRing(sh.frame, sh.frame, 0)
        end
        local w, h = 2 * (geo.half + (geo.wide or 0)), 2 * geo.half
        sh.frame:SetFrameLevel(home:GetFrameLevel())
        sh.frame:ClearAllPoints()
        sh.frame:SetPoint("CENTER", j.band, "CENTER", 0, 0)
        sh.frame:SetSize(w, h)
        local flat = { angled = false, top = 0, bottom = 0 }
        local g = { T = T, R = 0, one = one, W = w, H = h, l = flat, r = flat }
        layoutRing(sh.box, sh.frame, style, g, face)
        layoutMetal(sh.box, sh.frame, sh.frame, g, 1, face, tint)
    else
        local r = geo.half - one
        if face then
            sh.collar = Metal.Collar(sh.collar, home, sub, j.band, r, t, one, face, tint)
        end
        for _, tex in pairs(sh.disc) do
            tex:SetDrawLayer("BACKGROUND", face and sub + 2 or sub + 1)
        end
        local fine = t < FINE * one
        local cell = fine and 4 or nearest(RING_RATIOS, r / t)
        local q = fine and RING_SMALL or RING_RATIOS[cell]
        -- The drawn band is a little thicker or thinner than ours: middle on middle, the rest is under a pixel.
        local size = (r - t / 2) / (1 - 0.5 / q)
        for side, tex in pairs(sh.disc) do
            local u0, u1 = (cell - 1 + 0.5 / 32) / 4, (cell - 0.5 / 32) / 4
            if side == "RIGHT" then
                u0, u1 = u1, u0
            end
            tex:SetTexture(ns.Texture(style.art .. "-ring"), "CLAMP", "CLAMP")
            tex:SetTexCoord(u0, u1, 0, 1)
            tex:ClearAllPoints()
            tex:SetSize(size * 31 / 30.5, 2 * size * 32 / 31) -- the art has a clear texel round it
            tex:SetPoint(side == "LEFT" and "RIGHT" or "LEFT", j.band, "CENTER", 0, 0)
            tex:Show()
        end
    end
    ns.Try(Style.PaintJoin, j, s) -- DaylightUI's first, ours after it (the hook)
end

---------------------------------------------------------------------------------------------------
-- In and out
---------------------------------------------------------------------------------------------------

-- A held glow has only our two end colors. Asked for what lies between them, DaylightUI gets the rest from us. Its
-- nameplates never ask, so their halos are told.
local function wrapStops()
    if type(Style.StopsBetween) ~= "function" then
        return
    end
    local function same(c, d)
        return type(c) == "table" and c[1] == d[1] and c[2] == d[2] and c[3] == d[3]
    end
    keep(me.Wrap(Style, "StopsBetween", function(original, lo, hi)
        for place in pairs(lights) do
            local stops = looks[place].stops
            if stops and #stops > 2 and same(lo, stops[1]) and same(hi, stops[#stops]) then
                return stops
            end
        end
        return original(lo, hi)
    end))
    local Glow = DUI.ShellGlow
    if Glow and type(Glow.PaintRing) == "function" and Style.EdgePieces and Style.JoinEdge then
        keep(me.Wrap(Glow, "PaintRing", function(original, set, lo, hi, a, blend, stops)
            if next(lights) and not stops and lo ~= hi and (not InCombatLockdown() or Style.EdgePieces(set.TOP)) then
                stops = Style.StopsBetween(lo, hi)
                halos[set], lateHalos[set] = stops and set.TOP:GetParent() or nil, nil
                if halos[set] then
                    onAuraButton(halos[set]) -- asked now: later it may be locked
                end
            end
            return original(set, lo, hi, a, blend, stops)
        end))
    end
end

-- Windows, frames and nameplates apart: DaylightUI asks for its one style in the middle of a shell's layout, so we keep
-- in mind whose that is (aroundLayout), and answer for its place.
local function wrapPlaces(on)
    if not on then
        return drop(placeHandles)
    elseif next(placeHandles) then
        return
    end
    keep(
        me.Wrap(Style, "PickedShellStyle", function(original)
            local s = busy.laying
            local look = s and not s.opts.shellStyle and lookOf(s) or ALL
            if look == ALL then
                return original()
            end
            local key = look.style and Borders.Key(look.style.id)
            local st = key and Style.SHELL_STYLES[key]
            if st and not st.broken then
                return key, st
            end
        end),
        placeHandles
    )
    local Body = ns.Internal("Nameplates", "Body")
    if has(Body, "Layout", "Paint") then
        keep(
            me.Wrap(Body, "Layout", function(original, b, ...)
                return during("plate", b, original, b, ...)
            end),
            placeHandles
        )
    end
end

-- Their lights apart. DaylightUI reads General's settings for every glow that has none of its own. For those of a place
-- whose style brings a light, it reads General's with that light in them. (It keeps what it reads by table.)
local GENERAL = {
    __index = function(_, key)
        return DUI.DB.General()[key]
    end,
}
local lightViews = {}
function wrapLights(on)
    splitLights = on
    for _, place in ipairs(on and used or {}) do
        local view = lightViews[place] or setmetatable({}, GENERAL)
        lightViews[place] = view
        for key in pairs(view) do
            view[key] = nil
        end
        for key, value in pairs(lights[place] or {}) do
            view[key] = value
        end
    end
    local Glow = DUI.ShellGlow
    if not on then
        return drop(lightHandles)
    elseif next(lightHandles) or not Glow then
        return
    end
    keep(
        me.Wrap(Glow, "Of", function(original, s, ...)
            return during("lit", s, original, s, ...)
        end),
        lightHandles
    )
    keep(
        me.Wrap(Glow, "OfLook", function(original, look, ...)
            if look == DUI.DB.General() then
                local place = busy.lit and placeOf(busy.lit) or busy.plate and "plate" or "frame"
                look = lights[place] and lightViews[place] or look
            end
            return original(look, ...)
        end),
        lightHandles
    )
end

-- Around every layout of a shell, while a style of ours is on somewhere: who it is, and how wide its border.
local function aroundLayout()
    local take = each("shell", function(s)
        -- (An action button's width is its own look's, also while it has no style of ours: ActionBorders.lua.)
        if
            Looks.fullStyleOf(s)
            and not s.opts.shellStyle
            and placeOf(s) ~= "plate"
            and not Actions.Has(s:GetParent())
        then
            Width.Take(s, Looks.Percent(s))
        else
            Width.Give(s)
        end
    end)
    local laidOut = each("shell", Width.Laid)
    return function(original, s, ...)
        if type(s) ~= "table" then
            return original(s, ...)
        end
        local aura = onAuraButton(s)
        Looks.Forget(s, aura) -- it may have been marked, moved or resized since
        if not aura then
            take(s)
        end
        Looks.Watch(s)
        Looks.Laid(s)
        during("laying", s, original, s, ...)
        laidOut(s)
    end
end

local ownBand = false -- true while DaylightUI paints a nameplate we gave up: the band's color is its own then

local function install()
    active = true
    -- Only DaylightUI's own dark band is replaced: a Border color the player picked keeps its band.
    -- (A look with its own accent pair is a sample of another theme: the setup guide's cards.)
    -- It asks for a shell through RestColors; whoever has none is a nameplate at work, or a frame.
    keep(me.Wrap(Style, "RestColorsOf", function(original, look, heavy)
        local s = busy.asking
        busy.asking = nil
        local border, band, shadow, pair = original(look, heavy)
        -- (Who gives no look either draws action buttons: small icons.)
        local other = look == nil and looks.small ~= ALL and looks.small or looks.frame
        if look == nil and Actions.Asking() then
            other = looks.action
        end
        local mine = s and lookOf(s) or busy.plate and looks.plate or other
        if heavy and band == Style.BAND and not (type(look) == "table" and look.accentPair) and banded(mine.style) then
            band = ownBand and band or mine.rest
        end
        return border, band, shadow, pair
    end))
    -- A shell we gave up after an error gets back the one color the wrap above replaces.
    keep(me.Wrap(Style, "RestColors", function(original, s)
        busy.asking = Looks.apart and s or nil
        local border, band, shadow, pair = original(s)
        busy.asking = nil
        if s and spared[s] and band == lookOf(s).rest then
            band = Style.BAND
        elseif s and border == Style.BORDER and Looks.fullStyleOf(s) and Width.Thin(s) then
            border = lookOf(s).rest -- a tiny icon: one thin line, in the border's color instead of black
        end
        return border, band, shadow, pair
    end))
    -- DaylightUI's own part runs outside our guard: once, whatever ours does, and an error in it is not ours.
    local before, after = each("shell", beforeFlag), each("shell", afterFlag)
    keep(me.Wrap(Style, "ShellColorsFromBoolean", function(original, s, flag, border, band, ...)
        local bright = before(s, flag, border, band)
        original(s, flag, border, bright or band, ...)
        if bright then
            after(s, flag, border)
        end
    end))
    hook(Style, "PaintShellColors", paintShell, "shell")
    hook(Style, "PaintJoin", paintJoin, "join")
    hook(Style, "JoinBandFromBoolean", function(j, s, flag)
        local style = styleOf(s)
        if style and j.band:IsShown() then
            eachShade(j, flagAlpha, flag)
            fixJoinFlag(j, s)
            paintSlices(j, s, flag)
            paintCollar(j, s, joinFaced(j, s) and atRest(s) or false, flag)
        end
    end, "join")
    wrapStops()
    keep(me.Wrap(Style, "LayoutShell", aroundLayout()))
    local Body, Socket = ns.Internal("Nameplates", "Body"), ns.Internal("UnitFrames", "Socket")
    if has(Body, "Layout", "Paint") then
        -- The same for a nameplate, which asks RestColorsOf without saying who it is.
        keep(me.Wrap(Body, "Paint", function(original, b)
            if not (spared[b] or Looks.apart) then
                return original(b)
            end
            local was = busy.plate
            busy.plate, ownBand = b, spared[b] == true
            local ran, why = ns.Try(original, b)
            busy.plate, ownBand = was, false
            if not ran then
                error(why, 0) -- DaylightUI's own: its caller hears of it as without us
            end
        end))
        -- A nameplate's own thickness, by the player's "Border width" for nameplates. DaylightUI asks for it here
        -- alone.
        keep(me.Wrap(Body, "Layout", function(original, b, ...)
            local theirs, percent = b.opts.borderPx, Borders.WidthOf("plate")
            if percent == 100 or not looks.plate.style then
                return original(b, ...)
            end
            b.opts.borderPx = function(general)
                local px = theirs
                if type(px) == "function" then
                    px = px(general)
                end
                local w, h = Width.Size(b.frame)
                return Width.Px(px or general, w, h, percent)
            end
            local ran, why = ns.Try(original, b, ...)
            b.opts.borderPx = theirs
            if not ran then
                error(why, 0) -- DaylightUI's own: its caller hears of it as without us
            end
        end))
        hook(Body, "Paint", platePaint, "plate")
        hook(Body, "Layout", plateLayout, "plate")
    end
    if has(Socket, "Layout", "Join") then
        hook(Socket, "Layout", function(f, geo)
            shadeJoin(f, geo, Socket)
        end, "unit")
    end
    if Glass.Known() then
        Glass.Install(hook, Socket, Body)
    end
end

local function remove()
    active = false
    -- Every step runs, whatever went wrong in one before it.
    local wrong, why = false, nil
    local function step(fn, ...)
        local ok, err = ns.Try(fn, ...)
        if not ok then
            wrong, why = true, err
        end
    end
    for _, list in ipairs({ handles, placeHandles, lightHandles }) do
        for i = #list, 1, -1 do
            step(me.Unhook, table.remove(list, i))
        end
    end
    ownBand = false
    for what in pairs(busy) do
        busy[what] = nil
    end
    step(Looks.Unwatch)
    step(Actions.Hook, false)
    step(Width.Stop)
    step(Looks.SettleGlow)
    step(hideAll)
    if wrong then
        guard(error)(why, 0) -- (nothing more once ns.bordersError is set)
    end
end

-- Has DaylightUI draw every border again, after a fight if need be. A style registered anew works again, too, if
-- DaylightUI had given it up after an error.
local function repaint()
    local done = {}
    local function again(look)
        if look.style and not done[look.style] then
            done[look.style] = true
            register(look.style)
        end
    end
    for _, place in ipairs(used) do
        again(looks[place])
    end
    again(ALL)
    if not ALL.style and DUI.NotifyStyleChanged then
        DUI.NotifyStyleChanged()
    end
end

-- Holding a setting, or letting it go, waits for the next frame while a setting is being changed (Looks.changing).
-- Inside a change DaylightUI names whoever makes it, not us, so our hold would look like the player's own doing. And
-- its Undo would take the held values for a part of that click: it then drops the click, or saves them as the player's.
do
    local asked = false
    local hold = guard(function()
        if holdGlow() then
            repaint()
        end
    end)
    local function later()
        asked = false
        if active then
            hold()
        else
            ns.Try(holdGlow, true)
        end
    end
    -- True when the light changed now.
    function Looks.SettleGlow()
        if not Looks.changing then
            return holdGlow(not active)
        elseif not asked then
            asked = true
            C_Timer.After(0, later)
        end
        return false
    end
end

-- What lies in a nameplate is moved in by its border, and only its whole layout does that. DaylightUI does that one for
-- its own settings alone, so it is asked for whenever ours change the width.
local function widenPlates()
    local percent = looks.plate.style and Borders.ready and Borders.WidthOf("plate") or 100
    local was = Looks.plateWidth or 100
    Looks.plateWidth = percent
    local Manager = percent ~= was and ns.Internal("Nameplates", "Manager")
    if Manager and type(Manager.Refresh) == "function" then
        DUI.AfterRestrictions(function()
            ns.Try(Manager.Refresh)
        end, "Lustre:plates")
    end
end

function fail()
    Borders.ready = false
    remove()
    ALL.style = Looks.chosen()
    repaint() -- our colors go off the bands
    widenPlates()
end

-- Nameplates in the style they have now, or in none of ours.
local function restylePlates()
    local style = banded(looks.plate.style)
    for b in pairs(plateRings) do
        ns.Try(style and relayPlate or restorePlate, b)
    end
    if not looks.plate.style then
        for b in pairs(Glass.plates) do
            ns.Try(restorePlate, b)
        end
    end
end

local shown = {} -- place (and "all") -> the style our hooks are in for
local refresh = guard(function()
    local wasApart = Looks.apart
    local changed = Looks.Read()
    local styles = { all = ALL.style }
    for _, place in ipairs(used) do
        styles[place] = looks[place].style
    end
    if next(styles) == nil then
        if active then
            remove()
            if wasApart then
                repaint() -- a setting of ours, which DaylightUI does not follow by itself
            end
        end
        shown = {}
        widenPlates()
        return
    end
    for _, part in ipairs(Looks.PARTS) do
        styles[part .. "Pick"] = Borders.PlaceStyle(part) -- it may turn from following to Daylight Default
    end
    local restyled = shown.all ~= styles.all
    for _, place in ipairs(PLACES) do
        local pick = place .. "Pick"
        restyled = restyled or shown[place] ~= styles[place] or shown[pick] ~= styles[pick]
    end
    if restyled then
        spared, lost = weak(), 0 -- another style may do what the last one could not
    end
    if not active then
        install()
    end
    wrapPlaces(Looks.apart)
    Actions.Hook(styles.action ~= nil, guard)
    changed = Looks.SettleGlow() or changed
    if changed or restyled then
        local before = shown.plate
        local small = styles.smallPick ~= "same" or (shown.smallPick or "same") ~= "same"
        shown = styles
        repaint()
        if small then -- (nobody else has the ones on aura buttons laid out again)
            DUI.AfterRestrictions(relayUntracked, "Lustre:lights")
        end
        if before and before ~= styles.plate then -- (a nameplate is told by nobody but its own layout)
            restylePlates()
        end
        widenPlates()
    end
end)

---------------------------------------------------------------------------------------------------
-- The page's picture of a style: a small bar with that border
---------------------------------------------------------------------------------------------------

local SAMPLE_BORDER = 7 -- the picture's border, unless options.px says another
local FLAT_END = { angled = false, top = 0, bottom = 0 }

-- A border glow round the picture: eight pieces of one round light, its middle stretched along the edges.
local HALO = {
    { "TOPLEFT", 0, 0.5, 0, 0.5 },
    { "TOPRIGHT", 0.5, 1, 0, 0.5 },
    { "BOTTOMLEFT", 0, 0.5, 0.5, 1 },
    { "BOTTOMRIGHT", 0.5, 1, 0.5, 1 },
    { "TOP", 0.5, 0.5, 0, 0.5 },
    { "BOTTOM", 0.5, 0.5, 0.5, 1 },
    { "LEFT", 0, 0.5, 0.5, 0.5 },
    { "RIGHT", 0.5, 1, 0.5, 0.5 },
}
local OPPOSITE = { TOP = "BOTTOM", BOTTOM = "TOP", LEFT = "RIGHT", RIGHT = "LEFT" }
OPPOSITE.TOPLEFT, OPPOSITE.BOTTOMRIGHT = "BOTTOMRIGHT", "TOPLEFT"
OPPOSITE.TOPRIGHT, OPPOSITE.BOTTOMLEFT = "BOTTOMLEFT", "TOPRIGHT"

local function newHalo(frame)
    local halo = {}
    for _, piece in ipairs(HALO) do
        local key = piece[1]
        local tex = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
        tex:SetTexture(ns.Texture("soft-radial"), "CLAMP", "CLAMP")
        tex:SetTexCoord(piece[2], piece[3], piece[4], piece[5])
        halo[key] = tex
    end
    return halo
end

-- g: the picture's measures, as layoutRing takes them. At an angled end the light stands along its line.
local function setHalo(halo, stops, px, a, g)
    local lo, hi = stops[1], stops[#stops]
    for key, tex in pairs(halo) do
        local long, upright = key == "TOP" or key == "BOTTOM", key == "LEFT" or key == "RIGHT"
        local row = key:find("TOP") and "top" or "bottom"
        local l, r = g.l[row], g.r[row]
        tex:SetSize(long and g.W - l - r or px, upright and g.H or px)
        tex:ClearAllPoints()
        if upright then
            local e, way = key == "LEFT" and g.l or g.r, key == "LEFT" and 1 or -1
            tex:SetPoint(OPPOSITE[key], tex:GetParent(), key, 0, 0)
            offsets(tex, way * e.top, 0, way * e.bottom, 0, way * e.top, 0, way * e.bottom, 0)
        else
            tex:SetPoint(OPPOSITE[key], tex:GetParent(), key, long and (l - r) / 2 or isLeftKey(key) and l or -r, 0)
        end
        if long then
            tex:SetGradient("HORIZONTAL", CreateColor(lo[1], lo[2], lo[3], a), CreateColor(hi[1], hi[2], hi[3], a))
        else
            local c = isLeftKey(key:upper()) and lo or hi
            tex:SetVertexColor(c[1], c[2], c[3], a)
        end
        tex:Show()
    end
end

--- Whether DaylightUI's gradients are off as a whole (an internal).
function Borders.GradientsOff()
    local gradients = DUI.Gradients
    if type(gradients) == "table" and type(gradients.Flat) == "function" then
        local ran, flat = ns.Try(gradients.Flat)
        return ran and flat == true
    end
    return false
end

-- DaylightUI's own border as its settings have it: whether it has a band, how many pixels it is thick, and the
-- colors of its outline and band, left to right. o = { heavyBorder, borderPx, borderColor, gradientBorder, accent = its
-- colors }: as they are with a look that is not in use.
local function ownBorder(o)
    local function general(path)
        if o then
            return o[path]
        end
        return API.GetSetting("general", path)
    end
    local accent = o and o.accent or ns.Tints.Accent()
    local px = general("borderPx")
    px = type(px) == "number" and px or SAMPLE_BORDER
    local heavy = general("heavyBorder") ~= false and px >= (Style.HEAVY_MIN_PX or 3)
    local line, band = Style.RestColorsOf(o and {
        borderColor = o.borderColor,
        borderCustom = API.GetSetting("general", "borderCustom"),
        accentPair = { accent[1], accent[#accent] },
    } or nil, heavy)
    local ours = band == ALL.rest
    for _, look in pairs(Looks.own) do
        ours = ours or band == look.rest
    end
    if ours then
        band = Style.BAND -- a style of ours is on, and has its color there
    end
    local lines, bands = { line }, { band }
    if #accent > 1 and not Borders.GradientsOff() then
        if general("borderColor") == "accent" then
            lines = accent
        end
        if general("gradientBorder") == true then
            if heavy then
                bands = accent
            else
                lines = accent
            end
        end
    end
    return heavy, px, lines, bands
end

--- What a border that is no rectangle has to look like (DayArc/Rim.lua), as a table:
---   heavy, px      whether it has a band, and DaylightUI's thickness in pixels
---   lines, bands   the colors of its outline and of its band, each left to right
---   percent        the player's width
---   style, look    the style of ours on that place and its look (BorderLooks.lua), or nil; gem(key) = a gem's color
---   alpha          how solid it is; shadow = { px, a }
---   light          its glow, { stops, px, a, add }, or nil
function Borders.Round(place)
    local function general(path, other)
        local value = API.GetSetting("general", path)
        return type(value) == type(other) and value or other
    end
    local heavy, px, lines, bands = ownBorder()
    local out = {
        heavy = heavy,
        px = px,
        lines = lines,
        bands = bands,
        percent = 100,
        alpha = general("borderAlpha", 1),
        shadow = { px = general("shadowPx", 4), a = general("shadowAlpha", 0.35) },
    }
    local function lit(set, stops)
        out.light = { stops = stops, px = set("glowPx", 8), a = set("glowAlpha", 0.5) }
        out.light.add = set("glowBlend", "normal") ~= "normal"
    end
    local look, light = Looks.At(place), nil
    if Borders.ready and look.style then
        out.heavy, out.style, out.look, out.percent = true, look.style, look, Borders.WidthOf(place)
        out.lines, out.bands = { { 0, 0, 0 } }, look.style.metal and { look.rest } or look.read
        function out.gem(key)
            return gemColor(look, key)
        end
        light = not Borders.LightIsOff(place) and select(2, lightOf(look)) or nil
    end
    if light then
        lit(function(path, other)
            return light[path] or other
        end, look.read)
    elseif general("glow", "off") ~= "off" then
        local mode, stops = general("glowColor", "border"), ns.Tints.Accent()
        if mode == "custom" or mode == "custom2" then
            stops = { general("glowCustom", stops[1]), mode == "custom2" and general("glowCustom2", stops[1]) or nil }
        end
        lit(general, stops)
        if not out.style and general("glowLit", true) then
            out.lines, out.bands = out.heavy and out.lines or stops, stops -- DaylightUI lights the border itself, too
        end
    end
    return out
end

-- The metal of a picture's border, its colors when it has none of its own, and the colors of the band under it.
function Looks.SampleFace(style, stops, options)
    local face = style and style.metal and Metal.Known(options.face or ns.Get("borderMetal"))
    if face then
        return face, nil, { Metal.Mean(face) }
    elseif style and style.finish and Metal.ready then
        face = Metal.FinishFace(options.finish)
        return face, face and stops, stops
    end
    return nil, nil, stops
end

--- The ring a border makes round a portrait that is set into its frame, as shadeJoin above has it on the real one.
--- ring.Set(style, stops, half, options): as for Borders.Picture, half = how far it reaches from its middle. The colors
--- run outward from the frame, which is at its right. What lies inside is dark. ring.Inside() = the radius of that.
function Borders.RingPicture(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(1, 1)
    local top = CreateFrame("Frame", nil, frame)
    top:SetAllPoints(frame)
    local canvas = ns.Tints.Canvas(frame)
    local DISC = 62 / 64 -- how much of its picture the disc takes
    local inner = top:CreateTexture(nil, "BACKGROUND", nil, -5)
    inner:SetTexture(ns.Texture("metal-disc"))
    inner:SetVertexColor(0.02, 0.02, 0.02, 1)
    inner:SetPoint("CENTER", top, "CENTER", 0, 0)
    local collar, pane
    local shade = {}
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        shade[side] = top:CreateTexture(nil, "BACKGROUND", nil, -2)
        shade[side]:SetPoint(side == "LEFT" and "RIGHT" or "LEFT", top, "CENTER", 0, 0)
    end
    local inside = 0
    function frame.Inside()
        return inside
    end
    -- A disc in colors from left to right: upright pieces of the same picture.
    local function disc(radius, stops, under)
        local side, pieces = 2 * radius / DISC, ns.Tints.Pieces(stops)
        for i, piece in ipairs(pieces) do
            local tex = canvas.Take(ns.Texture("metal-disc"), under)
            local from, to = (i - 1) / #pieces, i / #pieces
            tex:SetTexCoord(from, to, 0, 1)
            tex:SetPoint("LEFT", frame, "CENTER", side * (from - 0.5), 0)
            tex:SetSize(side * (to - from), side)
            local a, b = piece[1], piece[2]
            tex:SetGradient("HORIZONTAL", CreateColor(a[1], a[2], a[3], 1), CreateColor(b[1], b[2], b[3], 1))
        end
    end
    function frame.Set(style, stops, half, options)
        options = options or {}
        local one = onePixel(frame)
        local T = (options.px or SAMPLE_BORDER) * one
        frame:SetSize(2 * half, 2 * half)
        top:SetFrameLevel(frame:GetFrameLevel() + 1)
        inside = half - T + one
        inner:SetSize(2 * inside / DISC, 2 * inside / DISC)
        Metal.HideCollar(collar)
        hideRing(shade)
        local glass = style and style.glass
        if glass and not pane then
            pane = Glass.NewRingSample(top)
        end
        if pane then
            pane.Set(glass and ns.Tints.Reversed(stops) or nil, half, T, (options.glow or "off") ~= "off")
        end
        if glass then
            return canvas.Done()
        elseif not style then
            local heavy, _, lines, bands = ownBorder(options.own)
            disc(half, ns.Tints.Reversed(lines), true)
            if heavy then
                disc(half - one, ns.Tints.Reversed(bands))
            end
            return canvas.Done()
        end
        local face, tint
        face, tint, stops = Looks.SampleFace(style, stops, options)
        disc(half, { { 0, 0, 0 } }, true)
        disc(half - one, ns.Tints.Reversed(stops))
        canvas.Done()
        local r, t = half - one, T - 2 * one
        if t < SHADE_MIN * one * 0.99 then
            return
        end
        if face then
            collar = Metal.Collar(collar, top, -4, top, r, t, one, face, tint and ns.Tints.Reversed(tint))
            Metal.PaintCollar(collar, true, 1, nil, 1)
        end
        local fine = t < FINE * one
        local cell = fine and 4 or nearest(RING_RATIOS, r / t)
        local size = (r - t / 2) / (1 - 0.5 / (fine and RING_SMALL or RING_RATIOS[cell]))
        for side, tex in pairs(shade) do
            local u0, u1 = (cell - 1 + 0.5 / 32) / 4, (cell - 0.5 / 32) / 4
            if side == "RIGHT" then
                u0, u1 = u1, u0
            end
            tex:SetTexture(ns.Texture(style.art .. "-ring"), "CLAMP", "CLAMP")
            tex:SetTexCoord(u0, u1, 0, 1)
            tex:SetSize(size * 31 / 30.5, 2 * size * 32 / 31) -- the art has a clear texel round it
            tex:Show()
        end
    end
    return frame
end

--- A picture, width by height. picture.Set(style, stops, options): one of STYLES in these colors, or nil for
--- DaylightUI's own border as its settings have it now. options: { glow = "off", "soft" or "neon" } for Glass, {
--- face = a metal face's key } for Brushed metal, { finish = as saved } for a style with a color, { gems = their
--- colors }, { shine = the id of one of Shine.Choices() }, { px = how many pixels wide it is }, { ends = { left,
--- right } }, how far each end leans as a share of the height: 0 is straight, below 0 the lower corner sticks out,
--- and without it both are straight. An end can also be a drawing of ShapeProfiles, { shape, cut } (not with
--- Glass), { own = DaylightUI's settings for its own border, as ownBorder takes them, in place of those of now }.
--- Without a glow or a face it shows the one picked for all borders, without the others none. Glass is clear: what
--- lies behind the picture shows through its edge.
function Borders.Picture(parent, width, height)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(width, height)
    local one = onePixel(frame)
    local T = SAMPLE_BORDER * one
    local g = { T = T, R = 0, one = one, W = width, H = height, l = FLAT_END, r = FLAT_END }
    -- Where the corners of a piece that lies d in on all sides have to go, as offsets() takes them.
    local function lean(d)
        local low = height - d
        local function off(e, y)
            return e.shape and 0 or inAt(e, y, d, height) - d -- (a shape is cut by a mask instead)
        end
        return off(g.l, d), off(g.l, low), -off(g.r, d), -off(g.r, low)
    end
    -- Cuts a layer of the picture that begins d in to the ends that are no straight line. on: its frame.
    local cuts = {}
    local function shaped(on, textures, d)
        for side, e in pairs({ LEFT = g.l, RIGHT = g.r }) do
            local key = tostring(on) .. side
            local mask = cuts[key]
            if e.shape and not mask then
                mask = { tex = on:CreateMaskTexture(), worn = {} }
                cuts[key] = mask
            end
            if e.shape then
                local P = ns.ShapeProfiles
                local x, up, down, wide = P.Mask(e.shape, false, height, e.own, d)
                local file = "shapes/" .. P.Picture(e.shape, false, side:lower(), wide)
                mask.tex:SetTexture(ns.Texture(file, "png"), "CLAMP", "CLAMP")
                mask.tex:ClearAllPoints()
                mask.tex:SetPoint("TOP" .. side, frame, "TOP" .. side, side == "LEFT" and x or -x, -up)
                mask.tex:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, side == "LEFT" and x or -x, down)
                mask.tex:SetWidth(wide)
            end
            for _, tex in ipairs(mask and textures or {}) do
                if (mask.worn[tex] == true) ~= (e.shape ~= nil) then
                    mask.worn[tex] = e.shape ~= nil
                    tex[e.shape and "AddMaskTexture" or "RemoveMaskTexture"](tex, mask.tex)
                end
            end
        end
    end
    -- A box of color d in, from left to right through its pieces, with its two ends along the picture's.
    local function newFill(d, level)
        local fill = CreateFrame("Frame", nil, frame)
        fill:SetPoint("TOPLEFT", frame, "TOPLEFT", d, -d)
        fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -d, d)
        fill:SetFrameLevel(frame:GetFrameLevel() + level)
        local canvas, W = ns.Tints.Canvas(fill), width - 2 * d
        local take, first, last, all = canvas.Take, nil, nil, {}
        function canvas.Take(...)
            last = take(...)
            first = first or last
            all[#all + 1] = last
            return last
        end
        function fill.Set(pieces)
            first, all = nil, {}
            for i, piece in ipairs(pieces) do
                local left, right = math.floor(W * (i - 1) / #pieces), math.floor(W * i / #pieces)
                ns.Tints.Blend(canvas, piece, left, 0, right - left, height - 2 * d)
            end
            canvas.Done()
            local ul, ll, ur, lr = lean(d)
            first:SetVertexOffset(1, ul, 0)
            first:SetVertexOffset(2, ll, 0)
            last:SetVertexOffset(3, ur, 0)
            last:SetVertexOffset(4, lr, 0)
            shaped(fill, all, d)
        end
        return fill
    end
    local back, band = newFill(0, 0), newFill(one, 1)
    local top = CreateFrame("Frame", nil, frame)
    top:SetAllPoints(frame)
    top:SetFrameLevel(frame:GetFrameLevel() + 2)
    local inner = top:CreateTexture(nil, "BACKGROUND", nil, 0)
    inner:SetColorTexture(0, 0, 0, 1)
    local BLACK = { { 0, 0, 0 } }
    local function setMiddle(thick) -- thick: how wide the border is before the picture's middle begins
        inner:SetPoint("TOPLEFT", top, "TOPLEFT", thick, -thick)
        inner:SetPoint("BOTTOMRIGHT", top, "BOTTOMRIGHT", -thick, thick)
        local ul, ll, ur, lr = lean(thick)
        offsets(inner, ul, 0, ll, 0, ur, 0, lr, 0)
        shaped(top, { inner }, thick)
    end
    setMiddle(T - one)
    -- line, bandColors: the outline's and the band's colors, left to right; no band without them.
    local function setBase(line, bandColors, thick)
        back.Set(ns.Tints.Pieces(line))
        band:SetShown(bandColors ~= nil)
        if bandColors then
            band.Set(ns.Tints.Pieces(bandColors))
        end
        setMiddle(thick)
    end
    local ring, gems = newRing(top, top, 2), newGems(top)
    local function endAt(share, glass)
        if type(share) == "table" then
            return not glass and { angled = true, top = 0, bottom = 0, shape = share.shape, own = share.cut }
                or FLAT_END
        end
        local cut = math.floor((share or 0) * height / one + 0.5) * one
        if cut == 0 then
            return FLAT_END
        end
        return { angled = true, top = math.max(0, -cut), bottom = math.max(0, cut) }
    end
    local pane, halo -- made when Glass is first shown

    local function setGlass(style, stops, glow)
        local on = style and style.glass
        back:SetShown(not on)
        band:SetShown(not on)
        if on then
            setMiddle(T - one)
        end
        if on and not pane then
            pane, halo = Glass.NewSample(top), newHalo(frame)
        end
        if pane then
            local light = on and GLASS_GLOW[glow or Looks.glow()]
            Glass.PaintSample(pane, g, on and stops or nil, light ~= nil and light ~= false)
            hideRing(halo)
            if light then
                setHalo(halo, stops, light.px * one, light.a, g)
            end
        end
        return on
    end

    function frame.Set(style, stops, options)
        options = options or {}
        T = (options.px or SAMPLE_BORDER) * one
        g.T = T
        local ends = options.ends or {}
        local glass = style and style.glass
        g.l, g.r = endAt(ends.left, glass), endAt(ends.right, glass)
        local face, tint
        face, tint, stops = Looks.SampleFace(style, stops, options)
        if style and options.shine then
            Shine.Draw(top, top, g, options.shine, { ns.Tints.At(stops, 0.5) })
        else
            Shine.Hide(top)
        end
        Metal.Hide(ring)
        if setGlass(style, stops, options.glow) or not style then
            hideRing(ring)
            hideRing(gems)
            if not style then
                local heavy, px, lines, bands = ownBorder(options.own)
                setBase(lines, heavy and bands or nil, heavy and T - one or math.min(px, SAMPLE_BORDER) * one)
            end
            return
        end
        setBase(BLACK, stops, T - one)
        layoutRing(ring, top, style, g, face)
        layoutMetal(ring, top, top, g, 3, face, tint)
        if face then
            Metal.Shown(ring, true, 1)
        end
        if style.gems then
            layoutGems(gems, top, g)
            local look = { gems = options.gems, stops = stops, rest = { ns.Tints.At(stops, 0.5) } }
            for key, tex in pairs(gems) do
                local r, gr, b = gemColor(look, key)
                tex:SetVertexColor(r, gr, b, 1)
            end
        else
            hideRing(gems)
        end
    end
    return frame
end

---------------------------------------------------------------------------------------------------

-- The internals above, by name. Without one of them no style is offered and nothing is changed (ADR-0107).
local NEEDS = {
    "RestColorsOf",
    "RestColors",
    "PickedShellStyle",
    "ShellSweeps",
    "IsHeavy",
    "Gradient",
    "LookOf",
    "ShellColorsFromBoolean",
    "PaintShellColors",
    "PaintJoin",
    "JoinBandFromBoolean",
    "GetShell",
    "BorderPx",
    "LayoutShell",
}

local function supported()
    if type(Style) ~= "table" or type(Style.BAND) ~= "table" then
        return false
    end
    for _, name in ipairs(NEEDS) do
        if type(Style[name]) ~= "function" then
            return false
        end
    end
    for _, name in ipairs({ "AddShellStyle", "Hook", "Wrap", "Unhook", "Override", "SetSetting" }) do
        if type(me[name]) ~= "function" then
            return false
        end
    end
    if type(DUI.AfterRestrictions) ~= "function" then
        return false
    end
    return type(DUI.Pixel) == "table" and type(DUI.Pixel.Px) == "function"
end

if not supported() then
    return
end
Borders.ready = true
for _, style in ipairs(Borders.STYLES) do
    register(style)
end
me.On("Login", refresh) -- the player's own settings are there from now on
me.On("StyleChanged", refresh) -- another profile, theme or accent; nothing happens when all is the same
function Looks.Changed() -- a setting changed, and DaylightUI is still at it
    Looks.changing = true
    refresh()
    Looks.changing = false
end
me.On("SettingChanged", function(scope, path, _, source)
    if scope ~= "general" then
        return
    elseif path == "motion" then
        ns.Try(Shine.Motion)
    elseif path == "shellStyle" then
        if keptGlow() ~= "" then
            setKept("")
        end
        Looks.Changed()
    elseif heldPaths[path] and source ~= "hold" then
        -- Only noted: DaylightUI may not have dropped our hold yet, and giving it back now would undo the change.
        heldPaths[path], heldFor = nil, false -- (false: what we hold is no longer what we asked for)
        local names = keptGlow()
        setKept(names == "" and path or names .. " " .. path)
    end
end)
-- A style or a light picked anew has its light, whatever was switched off before.
local function lightAnew()
    if keptGlow() ~= "" then
        setKept("")
    end
    Looks.Changed()
end
for i = 0, #PLACES do
    local place = PLACES[i] or "all"
    for _, name in ipairs({ "color", "gems", "metal", "finish", "shine", "width" }) do
        ns.OnSetting(Borders.SettingKey(place, name), Looks.Changed)
    end
    ns.OnSetting(Borders.SettingKey(place, "glow"), lightAnew)
    if place ~= "all" then
        ns.OnSetting(Borders.SettingKey(place, "style"), lightAnew)
    end
end
ns.OnSetting("borderGlowKept", function()
    if not noting then
        Looks.Changed()
    end
end)
