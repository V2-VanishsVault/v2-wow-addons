-- The Glass border's own drawing (ADR-0107): a clear pane the game world shows through, faintly tinted in the
-- player's color. Borders.lua owns it: it reads the color, puts the hooks in (Glass.Install), holds the glow, and
-- takes everything back, after an error too (Glass.Stop, Glass.Clear and the like).
-- DaylightUI's border is solid: its black outline is as thick as the whole border and the band lies on top, so a
-- see-through band only shows black. Glass puts both away and draws the edge itself. DaylightUI's shadow and glow
-- stay, with a hole cut where they run on under the glass (their corners and a portrait's halo are solid there):
--   body   a plain shape in the player's color, faint          (BORDER 1)
--   alarm  the same shape, nearly solid: aggro, quality, hover (BORDER 2, made when first needed)
--   light  white shine and dark rims, never tinted             (BORDER 3)
--   caps   a curve wider than the border: the same three, over the contents' square corners
--   sheen, two sparkles                                        (over the contents)
-- Shells we cannot follow (no band, a cut corner, a size the game keeps secret on an angled frame, a frame that
-- paints its own border corners, an end of the Shapes page that is no straight line) keep DaylightUI's border whole.
local _, ns = ...
if not ns.me then
    return
end

local DUI, Tints = ns.DUI, ns.Tints
local Style = DUI.Style
local Glass = {}
ns.Glass = Glass

local TINT, TINT_LIT, ALARM = 0.38, 0.65, 1 -- body at rest, lit by DaylightUI's border glow, and the alarm shape
local SHEEN, SPARK, SPARK_LOW = 0.6, 0.95, 0.55

-- The textures' cells (scripts/glass-textures.ts).
local SIZES = { 3, 4, 6, 8, 12, 16 }
local STRIDE, CURVES = 20, 10
local RINGS, RING_PAD = { 3.4, 4.75, 6.5, 9.5 }, 0.86
local HOLES = { 0, 0.4, 0.75, 1 } -- the masks' curve, as a share of their half-size; 1 is a disc

local CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local EDGES = { "TOP", "BOTTOM", "LEFT", "RIGHT" }

-- The colors of a shell's or a nameplate's glass, left to right (one color, or a gradient's), or nil when it has
-- another border. Borders.lua knows, as windows, frames and nameplates can differ (ADR-0118).
local function shellColors() end
local function plateColors() end

--- shell(s) and plate() as above. Borders.lua has the frames painted again when an answer changes.
function Glass.Use(shell, plate)
    shellColors, plateColors = shell, plate
end

local function file(name)
    return ns.Texture("glass-" .. name)
end

local function alphaByFlag(tex, flag, on, off)
    if tex.SetAlphaFromBoolean then
        tex:SetAlphaFromBoolean(flag, on, off)
    else
        tex:SetAlpha(off)
    end
end

-- The colors between two ends DaylightUI names: all of its accent's, when they are its two ends.
local function between(lo, hi)
    if lo == hi then
        return { lo }
    end
    return Style.StopsBetween and Style.StopsBetween(lo, hi) or { lo, hi }
end

---------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------

local function nearest(list, v)
    local best, off = 1, math.huge
    for i, x in ipairs(list) do
        local o = math.abs(math.log(v / x))
        if o < off then
            best, off = i, o
        end
    end
    return best
end

local function hideAll(set)
    for _, tex in pairs(set or {}) do
        tex:Hide()
    end
end

-- Four corners in any shape. The left two are measured from side L of s and the right two from side R, the
-- upper two from edge t and the lower two from edge b (x right, y up). s2: what the right two are measured from,
-- when it is not s. A side of "" is the middle.
local function quad(tex, s, L, R, t, b, ulx, uly, llx, lly, urx, ury, lrx, lry, s2)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", s, t .. L, ulx, uly)
    tex:SetPoint("BOTTOMRIGHT", s2 or s, b .. R, lrx, lry)
    tex:SetVertexOffset(1, 0, 0)
    tex:SetVertexOffset(2, llx - ulx, lly - lry)
    tex:SetVertexOffset(3, urx - lrx, ury - uly)
    tex:SetVertexOffset(4, 0, 0)
    tex:Show()
end

-- How far in an end's line is, y down from the frame's top and d in from the line.
local function inAt(e, y, d, H)
    if not e.angled then
        return d
    end
    local lean = e.bottom - e.top
    return e.top + lean * y / H + d * math.sqrt(H * H + lean * lean) / H
end

-- Where a long edge starts at one end, at its outer and inner line. e.join: a portrait's ring stands there.
local function startOf(e, C, g, bottom)
    local j, H, T = e.join, g.H, g.T
    if j and H then
        local function x(d)
            local y = math.abs((bottom and d or H - d) - j.y) -- from the ring's middle
            if j.square then
                return j.half + j.wide - j.off
            end
            return y < j.half and math.sqrt(j.half * j.half - y * y) - j.off or 0
        end
        return x(0), x(T)
    end
    if not e.angled then
        return C, C
    end
    return inAt(e, bottom and H or 0, 0, H), inAt(e, bottom and H - T or T, T, H)
end

local function newSet(parent, sublevel, over)
    local set = {}
    for _, key in ipairs(EDGES) do
        set[key] = parent:CreateTexture(nil, "BORDER", nil, sublevel)
    end
    for _, key in ipairs(CORNERS) do
        set[key] = parent:CreateTexture(nil, "BORDER", nil, sublevel)
        set["CAP" .. key] = over:CreateTexture(nil, "OVERLAY", nil, sublevel)
    end
    return set
end

-- The left and right half of a pane whose width is secret, never seen: their middles are its quarters.
local halvesOf = setmetatable({}, { __mode = "k" })
local function halves(set, s)
    local h = halvesOf[set]
    if not h then
        h = { s:CreateTexture(nil, "BORDER", nil, 1), s:CreateTexture(nil, "BORDER", nil, 1) }
        h[1]:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
        h[1]:SetPoint("BOTTOMRIGHT", s, "BOTTOM", 0, 0)
        h[2]:SetPoint("TOPLEFT", s, "TOP", 0, 0)
        h[2]:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 0, 0)
        h[1]:Hide()
        h[2]:Hide()
        halvesOf[set] = h
    end
    return h
end

-- kind: "light" or "body". pieces: more textures over a long edge, one per step of a gradient (set.TOP1...).
local function layoutSet(set, s, g, kind, stops)
    hideAll(set)
    local T, one, H = g.T, g.one, g.H
    local px = math.max(2, math.min(16, math.floor(T / one + 0.5)))
    local C = math.max(T, g.R)
    local light = kind == "light"
    local v1 = (1 + px) / 32
    local function strip(tex, group)
        tex:SetTexture(file("strip"), "CLAMP", "CLAMP")
        return ((light and group or 3) * 15 + px - 2 + 0.5) / 128
    end
    local lt, li = startOf(g.l, C, g, false)
    local rt, ri = startOf(g.r, C, g, false)
    local lb, lj = startOf(g.l, C, g, true)
    local rb, rj = startOf(g.r, C, g, true)

    -- With a secret width there is nothing to divide: quarters then, which three and five colors land on exactly.
    local steps = not light and stops and #stops > 2 and (g.W and #stops - 1 or 4) or 1
    for i = 1, steps do
        local top, bottom = set.TOP, set.BOTTOM
        if i > 1 then
            for _, key in ipairs({ "TOP", "BOTTOM" }) do
                set[key .. i] = set[key .. i] or s:CreateTexture(nil, "BORDER", nil, g.sub)
            end
            top, bottom = set["TOP" .. i], set["BOTTOM" .. i]
        end
        local u, w = strip(top, 0), strip(bottom, 1)
        if steps == 1 then
            top.from, top.to, bottom.from, bottom.to = 0, 1, 0, 1
            quad(top, s, "LEFT", "RIGHT", "TOP", "TOP", lt, 0, li, -T, -rt, 0, -ri, -T)
            quad(bottom, s, "LEFT", "RIGHT", "BOTTOM", "BOTTOM", lj, T, lb, 0, -rj, T, -rb, 0)
        elseif not g.W then
            local h = halves(set, s)
            local on = { { s, "LEFT" }, { h[1], "" }, { s, "" }, { h[2], "" }, { s, "RIGHT" } }
            local a, z, first, last = on[i], on[i + 1], i == 1 and 1 or 0, i == 4 and 1 or 0
            top.from, top.to, bottom.from, bottom.to = (i - 1) / 4, i / 4, (i - 1) / 4, i / 4
            quad(
                top,
                a[1],
                a[2],
                z[2],
                "TOP",
                "TOP",
                lt * first,
                0,
                li * first,
                -T,
                -rt * last,
                0,
                -ri * last,
                -T,
                z[1]
            )
            quad(
                bottom,
                a[1],
                a[2],
                z[2],
                "BOTTOM",
                "BOTTOM",
                lj * first,
                T,
                lb * first,
                0,
                -rj * last,
                T,
                -rb * last,
                0,
                z[1]
            )
        else
            -- The sweep runs from end to end of the edge, so each side meets it in its own color.
            local W = g.W
            local function step(tex, t, b, x0, x1, y0, y1, yt, yb) -- x at the upper and lower line, left and right
                local from, to = math.max(x0, x1), math.min(W - y0, W - y1)
                local first, span = t == "TOP" and x0 or x1, W - x0 - y0
                if t ~= "TOP" then
                    span = W - x1 - y1
                end
                local function cut(k) -- on a whole pixel, so two steps never share one; clear of slanted ends
                    local x = math.floor((first + span * k / steps) / one + 0.5) * one
                    return math.max(from, math.min(to, x))
                end
                local a, z = i > 1 and cut(i - 1), i < steps and cut(i)
                local there = span > 0 -- not on a frame as wide as its two ends
                tex.from = a and there and (a - first) / span or 0
                tex.to = z and there and (z - first) / span or 1
                quad(tex, s, "LEFT", "LEFT", t, b, a or x0, yt, a or x1, yb, z or W - y0, yt, z or W - y1, yb)
                if a and z and z - a < one / 2 then
                    tex:Hide()
                end
            end
            step(top, "TOP", "TOP", lt, li, rt, ri, 0, -T)
            step(bottom, "BOTTOM", "BOTTOM", lj, lb, rj, rb, T, 0)
        end
        top:SetTexCoord(u, 1 / 32, u, v1, u, 1 / 32, u, v1)
        bottom:SetTexCoord(w, v1, w, 1 / 32, w, v1, w, 1 / 32)
    end
    for i = steps + 1, 4 do
        if set["TOP" .. i] then
            set["TOP" .. i]:Hide()
            set["BOTTOM" .. i]:Hide()
        end
    end

    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local e, tex = side == "LEFT" and g.l or g.r, set[side]
        local dir = side == "LEFT" and 1 or -1
        if not (e.bare or e.join) then
            local u = strip(tex, e.angled and 4 or 2)
            local v0, vT, xo, xi, yo, yi = 1 / 32, v1, 0, T, C, C
            local bo, bi = xo, xi
            if e.angled then
                -- A pixel wider on both sides, where the art is clear: that smooths the slope.
                v0, vT = 0, (2 + px) / 32
                yo, yi = -one, T + one
                xo, xi = inAt(e, yo, -one, H), inAt(e, yi, T + one, H)
                bo, bi = inAt(e, H - yo, -one, H), inAt(e, H - yi, T + one, H)
            end
            if side == "LEFT" then
                if e.ours then -- (its lower corner may be out: then the corners below would give no rectangle)
                    ns.EndPieces.Place(tex, s, side, H, { xo, yo, bo, H - yo }, { xi, yi, bi, H - yi })
                    tex:Show()
                else
                    quad(tex, s, "LEFT", "LEFT", "TOP", "BOTTOM", xo, -yo, bo, yo, xi, -yi, bi, yi)
                end
                tex:SetTexCoord(u, v0, u, v0, u, vT, u, vT)
            elseif e.ours then
                ns.EndPieces.Place(tex, s, side, H, { xo, yo, bo, H - yo }, { xi, yi, bi, H - yi })
                tex:Show()
                tex:SetTexCoord(u, vT, u, vT, u, v0, u, v0)
            else
                quad(tex, s, "RIGHT", "RIGHT", "TOP", "BOTTOM", -xi, -yi, -bi, yi, -xo, -yo, -bo, yo)
                tex:SetTexCoord(u, vT, u, vT, u, v0, u, v0)
            end
            if not e.angled then
                -- The cell with the frame's own share of curve to border. The widest curves have none at the
                -- border's size: a smaller one's is drawn larger.
                local row, col = nearest(SIZES, px), nil
                repeat
                    col = math.floor(g.R / T * SIZES[row] / 2 + 0.5)
                    row = row - 1
                until col < CURVES or row == 0
                col = math.min(CURVES - 1, col)
                local size = SIZES[row + 1]
                local cell = math.max(size, col * 2)
                local tall = light and 256 or 128
                -- The cell from texel `from` in, `inset` in from the frame's corner.
                local function put(c, v, from, inset)
                    c:SetTexture(file(light and "corner" or "body"), "CLAMP", "CLAMP")
                    local u0, u1 = (col * STRIDE + 1 + from) / 256, (col * STRIDE + 1 + cell) / 256
                    local t0 = (light and (row * 2 + (v == "BOTTOM" and 1 or 0)) or row) * STRIDE + 1
                    local t1 = t0 + cell
                    if light and v == "BOTTOM" then -- drawn the way it lies: the middle is at its top
                        t1 = t1 - from
                    else
                        t0 = t0 + from
                    end
                    t0, t1 = t0 / tall, t1 / tall
                    if dir < 0 then
                        u0, u1 = u1, u0
                    end
                    if not light and v == "BOTTOM" then
                        t0, t1 = t1, t0
                    end
                    c:SetTexCoord(u0, u1, t0, t1)
                    c:ClearAllPoints()
                    c:SetSize(C - inset, C - inset)
                    c:SetPoint(v .. side, s, v .. side, dir * inset, v == "TOP" and -inset or inset)
                    c:Show()
                end
                for _, v in ipairs({ "TOP", "BOTTOM" }) do
                    put(set[v .. side], v, 0, 0)
                    local cap = set["CAP" .. v .. side]
                    cap.unused = C - T < g.one / 2
                    if not cap.unused then
                        put(cap, v, size, T)
                    end
                end
            end
        end
    end
end

local function isLeft(key)
    return key:find("LEFT") ~= nil
end

local function paintBody(set, stops, a)
    local lo, hi = stops[1], stops[#stops]
    for key, tex in pairs(set) do
        if key:find("^TOP%d*$") or key:find("^BOTTOM%d*$") then
            local r1, g1, b1 = Tints.At(stops, #stops > 2 and tex.from or 0)
            local r2, g2, b2 = Tints.At(stops, #stops > 2 and tex.to or 1)
            tex:SetVertexColor(r1, g1, b1, a)
            if #stops > 1 then
                tex:SetVertexColor(1, 1, 1, 1)
                Style.Gradient(tex, "HORIZONTAL", r1, g1, b1, a, r2, g2, b2, a)
            end
        else
            local c = isLeft(key) and lo or hi
            tex:SetVertexColor(c[1], c[2], c[3], a)
        end
    end
end

---------------------------------------------------------------------------------------------------
-- Sheen and sparkles: what says "glass" at a glance
---------------------------------------------------------------------------------------------------

local function newShine(over)
    local shine = {}
    for _, key in ipairs({ "sheen", "low", "spark", "sparkLow" }) do
        local tex = over:CreateTexture(nil, "OVERLAY", nil, 7)
        tex:SetTexture(file(key:find("spark") and "glint" or "sheen"), "CLAMP", "CLAMP")
        tex:SetBlendMode(key:find("spark") and "ADD" or "BLEND")
        shine[key] = tex
    end
    shine.sheen:SetVertexColor(1, 1, 1, SHEEN)
    shine.low:SetVertexColor(1, 1, 1, SHEEN * 0.6)
    shine.spark:SetVertexColor(1, 1, 1, SPARK)
    shine.sparkLow:SetVertexColor(1, 1, 1, SPARK_LOW)
    return shine
end

local function layoutShine(shine, s, g)
    hideAll(shine)
    local T, one, W, H = g.T, g.one, g.W, g.H
    local function px(v)
        return math.floor(v / one + 0.5) * one
    end
    local size = px(math.max(9 * one, math.min(26 * one, T * 2.2)))
    if H then
        size = math.min(size, px(H * 1.1))
    end
    local bend = one * 1.5 + g.R * 0.29
    if not (g.l.bare or g.l.join) then
        shine.spark:ClearAllPoints()
        shine.spark:SetSize(size, size)
        shine.spark:SetPoint("CENTER", s, "TOPLEFT", g.l.angled and inAt(g.l, 0, one * 2, H or 1) or bend, -bend)
        shine.spark:Show()
    end
    if not (g.r.bare or g.r.join) then
        local small = px(size * 0.7)
        shine.sparkLow:ClearAllPoints()
        shine.sparkLow:SetSize(small, small)
        shine.sparkLow:SetPoint("CENTER", s, "BOTTOMRIGHT", -(g.r.angled and inAt(g.r, H, one * 2, H) or bend), bend)
        shine.sparkLow:Show()
    end
    if not W or T < 4 * one then
        return
    end
    -- The reflection lies in the band only: under the outer line, short of the inner one.
    local w = px(math.max(T * 2.5, math.min(T * 13, W * 0.36)))
    local x0 = px(math.max((startOf(g.l, math.max(T, g.R), g, false)), T) + W * 0.05)
    local h = math.max(one, px(T * 0.62))
    shine.sheen:ClearAllPoints()
    shine.sheen:SetPoint("TOPLEFT", s, "TOPLEFT", x0, -one)
    shine.sheen:SetSize(w, h)
    shine.sheen:SetTexCoord(0, 1, 0, 1)
    shine.sheen:Show()
    -- Its weaker echo along the bottom, near the other end, turned round.
    local x1 = px(math.max((startOf(g.r, math.max(T, g.R), g, true)), T) + W * 0.05)
    shine.low:ClearAllPoints()
    shine.low:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -x1, one)
    shine.low:SetSize(px(w * 0.7), h)
    shine.low:SetTexCoord(1, 0, 1, 0)
    shine.low:SetShown(T >= 6 * one)
end

---------------------------------------------------------------------------------------------------
-- What lies outside: DaylightUI's shadow and glow keep their own art, colors and answers to secret flags. Their
-- corners and a portrait's halo are solid under the frame, so a mask cuts that part away.
---------------------------------------------------------------------------------------------------

-- masks: texture -> { corner = mask, ring = mask }
local function unmask(masks, tex, slot)
    for t, by in pairs(masks) do
        if tex == nil or t == tex then
            for name, m in pairs(by) do
                if m.on and (slot == nil or name == slot) then
                    t:RemoveMaskTexture(m)
                    m.on = false
                end
            end
        end
    end
end

-- A mask on tex, ready to be placed. share: how round its hole is.
local function cut(masks, tex, slot, share)
    local by = masks[tex] or {}
    masks[tex] = by
    local m = by[slot]
    if not m then
        m = tex:GetParent():CreateMaskTexture()
        by[slot] = m
    end
    local best = 1
    for i, h in ipairs(HOLES) do
        if math.abs(h - share) < math.abs(HOLES[best] - share) then
            best = i
        end
    end
    m:SetTexture(file("hole-" .. best), "CLAMPTOWHITE", "CLAMPTOWHITE")
    m:ClearAllPoints()
    if not m.on then
        tex:AddMaskTexture(m)
        m.on = true
    end
    return m
end

-- One soft ring's four corners. hollow: DaylightUI cuts a curve wider than the border itself.
local function cutCorners(p, set, hollow)
    local g = p.g
    for _, key in ipairs(CORNERS) do
        local tex = set[key]
        local e = isLeft(key) and g.l or g.r
        local top = key:find("TOP") ~= nil
        if tex and (e.ours or hollow and g.R > g.T and not e.angled) then -- (ours is clear inside: Shapes.lua)
            unmask(p.masks, tex, "corner")
        elseif tex then
            local E = e.angled and g.T or math.max(g.T, g.R)
            local m = cut(p.masks, tex, "corner", e.angled and 0 or g.R / E)
            local x = 0
            if e.angled then -- a square hole on a slanted line: its side where the line is half way down the corner
                local half = (e.bottom - e.top) * E / g.H / 2
                x = top and e.top + half or e.bottom - half
            end
            -- Twice the corner's size, so one picture does for all four: the shadow's corner ends at its middle.
            m:SetSize(2 * E, 2 * E)
            m:SetPoint(key, p.s, key, isLeft(key) and x or -x, 0)
        end
    end
end

-- A soft ring where a portrait's glass ring stands on it.
local function cutRing(p, set)
    local j = p.g.l.join or p.g.r.join
    for _, key in ipairs(j and { "TOP", "BOTTOM" } or {}) do
        for _, tex in ipairs(Style.EdgePieces(set[key]) or {}) do
            cut(p.masks, tex, "ring", j.square and 0 or 1):SetAllPoints(j.tex)
        end
    end
    for _, tex in pairs(set) do
        if j then
            cut(p.masks, tex, "ring", j.square and 0 or 1):SetAllPoints(j.tex)
        end
    end
end

local GLOWS = { "wide", "tight", "alarm", "alarmTight" }

local function cutOutside(p, shadow, glow, hollow)
    unmask(p.masks, nil, "ring")
    cutCorners(p, shadow, false)
    cutRing(p, shadow)
    for _, name in ipairs(GLOWS) do
        if glow and glow[name] then
            cutCorners(p, glow[name], hollow)
            cutRing(p, glow[name])
        end
    end
end

---------------------------------------------------------------------------------------------------
-- One pane: everything Glass draws on one frame
---------------------------------------------------------------------------------------------------

local function newPane(s, over)
    local body, light = newSet(s, 1, over), newSet(s, 3, over)
    return { s = s, caps = over, body = body, light = light, shine = newShine(over), masks = {} }
end

local function hidePane(p)
    if p then
        hideAll(p.body)
        hideAll(p.light)
        hideAll(p.shine)
        hideAll(p.alarm)
        unmask(p.masks)
        p.on = false
    end
end

local function layoutPane(p, g, stops)
    p.g, p.on, p.byFlag = g, true, nil
    g.sub = 1
    layoutSet(p.body, p.s, g, "body", stops)
    p.laid = #stops
    layoutSet(p.light, p.s, g, "light")
    layoutShine(p.shine, p.s, g)
    if p.alarm then
        p.alarmLaid = nil
        hideAll(p.alarm)
    end
end

-- c: the color it lights up in ({ r, g, b }), or nil for none. flag: a secret yes or no, answered by the client.
local function alarmPane(p, c, flag)
    if not c then
        return hideAll(p.alarm)
    end
    p.alarm = p.alarm or newSet(p.s, 2, p.caps)
    if not p.alarmLaid then
        layoutSet(p.alarm, p.s, p.g, "body")
        p.alarmLaid = true
    end
    local shown = {}
    for _, key in ipairs(EDGES) do
        shown[key] = true
    end
    for key, tex in pairs(p.alarm) do
        local e = isLeft(key) and p.g.l or key:find("RIGHT") and p.g.r or nil
        local out = tex.unused or e and (e.bare or e.join or (e.angled and not shown[key]))
        tex:SetVertexColor(c[1], c[2], c[3], 1)
        if type(flag) ~= "nil" then
            alphaByFlag(tex, flag, ALARM, 0)
        else
            tex:SetAlpha(ALARM)
        end
        tex:SetShown(not out)
    end
end

local function paintPane(p, stops, a, alarm)
    if #stops ~= p.laid then -- a border with a gradient of its own came or went
        layoutSet(p.body, p.s, p.g, "body", stops)
        p.laid = #stops
    end
    paintBody(p.body, stops, a)
    alarmPane(p, alarm)
    p.byFlag = nil -- DaylightUI's repaint drops a secret flag's colors, and so do we
end

---------------------------------------------------------------------------------------------------
-- Shells: unit frames, windows, bars, buttons
---------------------------------------------------------------------------------------------------

local panes = setmetatable({}, { __mode = "k" }) -- shell -> its pane
local joins = setmetatable({}, { __mode = "k" }) -- shell -> its portrait's ring { side, half, off, y, ... }
local sockets = setmetatable({}, { __mode = "k" }) -- shell -> { geo, Socket, join }: its portrait's last layout

local function put(list, tex)
    if tex and tex:IsShown() then
        tex:Hide()
        list[#list + 1] = tex
    end
end

-- list: DaylightUI shows these again at the start of the shell's next layout (its own list for hidden groups).
local function putAway(s, p, list)
    p.hid = list
    for _, name in ipairs({ "border", "fillet", "slantFill", "lineSlant", "band", "bandCap", "bandSlant" }) do
        for _, tex in pairs(s[name] or {}) do
            put(list, tex)
        end
    end
    for _, name in ipairs({ "border", "band" }) do
        for _, key in ipairs({ "TOP", "BOTTOM" }) do
            for _, tex in ipairs(s[name] and Style.EdgePieces(s[name][key]) or {}) do
                put(list, tex)
            end
        end
    end
    put(list, s.lit)
    for _, tex in pairs(s.glow and s.glow.core or {}) do -- Neon's core line: the glass has its own
        put(list, tex)
    end
end

-- The same before that layout: the style is off, and the frame may be hidden or in a fight.
local function takeBack(s, p)
    if p.hid and p.hid == s.styleHid then
        for _, tex in ipairs(p.hid) do
            tex:Show()
        end
        s.styleHid = nil
    end
    p.hid = nil
end

-- An end's line at a shell's own top and bottom, from its slant ({ side, cut, under, ref }).
local function endOf(sl, side, H)
    local e = { angled = false, top = 0, bottom = 0 }
    if not sl or not H or not (sl.side == side or sl.side == "both") or not (sl.cut and sl.cut > 0) then
        return e
    end
    e.angled = true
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

local function paintShell(s)
    local p = panes[s]
    if not (p and p.on) then
        return
    end
    local colors = shellColors(s)
    if not colors then
        return hidePane(p)
    end
    if s.lit then
        s.lit:Hide() -- a repaint shows it again
    end
    if s.glow and s.glow.on and s.glow.wide then
        cutRing(p, s.glow.wide) -- a repaint can split an edge into pieces
        cutRing(p, s.glow.tight or {})
    end
    local o, a = s.opts, (Style.ShellSweeps(s))
    local stops, tint = colors, TINT
    local lo, hi
    if DUI.ShellGlow then
        lo, hi = DUI.ShellGlow.Lit(s)
    end
    if o.borderPair then
        stops, tint = o.borderPair.stops or { o.borderPair[1], o.borderPair[2] }, TINT_LIT
    elseif lo then
        stops, tint = between(lo, hi), TINT_LIT
    end
    paintPane(p, stops, tint * a, not o.borderPair and (o.borderColor or o.bandColor) or nil)
end

-- A shell's two ends, with the portrait that stands there.
local function endsOf(s, H)
    local frame = s:GetParent()
    local sl = Style.GetSlant(frame)
    local l, r = endOf(sl, "left", H), endOf(sl, "right", H)
    if ns.EndPieces then
        ns.EndPieces.Read(l, frame, "left")
        ns.EndPieces.Read(r, frame, "right")
    end
    if s.opts.coveredEnd then
        (s.opts.coveredEnd == "left" and l or r).bare = true
    end
    local j = joins[s]
    if j then
        (j.side == "left" and l or r).join = j
    end
    return l, r
end

local function known(size)
    return type(size) == "number" and not issecretvalue(size) and size > 0 and size or nil
end

-- Lays a pane out again in place: its portrait came or went, or the frame has another size.
local function relayShell(s)
    local p = panes[s]
    local colors = p and p.on and shellColors(s)
    if not colors then
        return
    end
    local by = p.byFlag
    p.g.l, p.g.r = endsOf(s, p.g.H)
    layoutPane(p, p.g, colors)
    cutOutside(p, s.shadow or {}, s.glow, true)
    paintShell(s)
    if by then
        alarmPane(p, by.color, by.flag)
        p.byFlag = by
    end
    ns.Shine.Lay(s, p.over, p.g)
end

-- DaylightUI resizes windows without laying their shell out again.
local function resize(s, w, h)
    local p = panes[s]
    if p and p.on and known(w) and known(h) then
        p.g.W, p.g.H = w, h
        relayShell(s)
    end
end

local layoutPortrait -- below

--- Borders.lua calls this from the style's layout, with what DaylightUI hands a shell style.
--- watchSize(over, s, fn): fn(s, w, h) runs when over gets another size.
function Glass.Layout(layer, look, watchSize)
    local s = layer:GetParent()
    local frame = s:GetParent()
    local p, H, colors = panes[s], known(look.h), shellColors(s)
    local sl = Style.GetSlant(frame)
    local slanted = sl and sl.cut and sl.cut > 0 and sl.side
    local l, r = endsOf(s, H)
    if
        not (Glass.active and colors)
        or not look.heavy
        or look.border[4] == 0
        or Style.GetCut(frame) > 0
        or s.opts.onPaint
        or type(s.styleHid) ~= "table"
        or (slanted and not H)
        or l.shape
        or r.shape
    then
        ns.Shine.Hide(s)
        -- Between two ends as deep as each other DaylightUI lays the portrait before the shell, while our pane is still
        -- on: then its ring would stay glass.
        local socket = p and p.on and sockets[s]
        if socket then
            joins[s] = nil
            Glass.ClearJoin(socket[3])
        end
        return hidePane(p)
    end
    local was = p and p.on
    if not p then
        local over = CreateFrame("Frame", nil, layer)
        over:SetAllPoints(layer)
        over:EnableMouse(false)
        p = newPane(s, over)
        p.over = over
        panes[s] = p
        watchSize(over, s, resize)
    end
    p.over:SetFrameLevel(frame:GetFrameLevel() + 11)
    local g = { T = look.borderPx, R = look.cornerPx, one = DUI.Pixel.Px(s, 1), W = known(look.w), H = H, l = l, r = r }
    layoutPane(p, g, colors)
    cutOutside(p, s.shadow or {}, s.glow, true)
    putAway(s, p, s.styleHid)
    paintShell(s)
    ns.Shine.Lay(s, p.over, g)
    if not was and sockets[s] then -- the other way round: the portrait was laid while there was no pane
        layoutPortrait(frame, sockets[s][1], sockets[s][2])
    end
end

---------------------------------------------------------------------------------------------------
-- Nameplates draw their own border: three solid shapes, one on the other. All three go.
---------------------------------------------------------------------------------------------------

local platePanes = setmetatable({}, { __mode = "k" })
local PLATE_LOOK = { "Nameplates", "frameStyle" }

local function paintPlate(b)
    local p = platePanes[b]
    if not (p and p.on) then
        return
    end
    local colors = plateColors()
    if not colors then
        return hidePane(p)
    end
    local stops, tint = colors, TINT
    local gl = b.glow
    if gl and gl.on and gl.spec.lit and not b.borderColor then
        tint = TINT_LIT
        if gl.spec.color ~= "border" then
            local lo, hi = DUI.ShellGlow.Colors(gl.spec, nil)
            stops = between(lo, hi)
        end
    end
    paintPane(p, stops, tint * Style.LookOf(PLATE_LOOK).borderAlpha, b.borderColor or b.bandColor)
end

local function layoutPlate(b)
    local g, p, colors = b.geo, platePanes[b], plateColors()
    if not (colors and g and g.heavy) or b.shellMode or b.opts.noBorder then
        return hidePane(p)
    end
    if not p then
        if InCombatLockdown() then
            return -- DaylightUI's own border until the plate's next layout after the fight
        end
        p = newPane(b.holder, b.over)
        p.alarm = newSet(b.holder, 2, b.over) -- now: a plate turns red in a fight
        platePanes[b] = p
    end
    layoutPane(p, { T = g.T, R = g.R, one = g.one, W = g.W, H = g.H, l = g.l, r = g.r }, colors)
    cutOutside(p, b.shadow or {}, b.glow, false)
    for _, name in ipairs({ "outline", "band", "line" }) do
        hideAll(b.layers[name]) -- the plate's next layout shows them again
    end
    hideAll(b.fillet)
    hideAll(b.bandCap)
    if b.lit then
        b.lit:Hide()
    end
    paintPlate(b)
end

---------------------------------------------------------------------------------------------------
-- A portrait set into its frame: a glass ring, on the frame between the bars and the picture. The health bar
-- runs on under it and shows through.
---------------------------------------------------------------------------------------------------

local ringsOf = setmetatable({}, { __mode = "k" }) -- join -> { tex..., away = what of DaylightUI's we hid }

local function giveBack(r)
    for _, tex in ipairs(r.away) do
        tex:Show()
    end
    r.away = {}
end

local function hideRing(r)
    if r then
        hideAll(r.round)
        hideAll(r.body)
        hidePane(r.pane)
        unmask(r.masks)
        if r.back then
            r.back:Hide()
        end
        r.on = false
    end
end

-- The ring's colors, left to right. A portrait on its own runs through them like a frame. One set into a frame runs
-- outward from it, so where the two meet both are in the frame's color at that end, and the ring shows them all too.
local function ringStops(j, stops)
    if j.sweep or #stops == 1 then
        return stops
    end
    local out = {}
    for i, c in ipairs(stops) do
        out[#stops + 1 - i] = c
    end
    return out
end

-- The round body in upright pieces, one per step of the gradient and always a cut in the middle: the art is half a
-- ring, turned over for the right. The cuts are on whole pixels, each shared by two pieces.
local function layoutBody(r, n)
    local g, cuts = r.geo, { { 0, 0.5 } } -- { x from the ring's middle, place in the sweep }
    local function u(x)
        return g.u0 + (g.u1 - g.u0) * (1 - math.abs(x) / g.size)
    end
    for i = 1, n - 2 do
        local t = i / (n - 1)
        if t ~= 0.5 then
            cuts[#cuts + 1] = { math.floor(g.half * (2 * t - 1) / g.one + 0.5) * g.one, t }
        end
    end
    local out = math.min(g.size, g.half + g.one) -- the art is clear past the ring
    cuts[#cuts + 1], cuts[#cuts + 2] = { -out, 0 }, { out, 1 }
    table.sort(cuts, function(a, b)
        return a[1] < b[1] or a[1] == b[1] and a[2] < b[2]
    end)
    hideAll(r.body)
    for i = 1, #cuts - 1 do
        local tex, a, z = r.body[i], cuts[i], cuts[i + 1]
        if not tex then
            tex = r.home:CreateTexture(nil, "BACKGROUND", nil, r.sub)
            tex:SetTexture(file("ringbody"), "CLAMP", "CLAMP")
            r.body[i] = tex
        end
        tex.from, tex.to = a[2], z[2]
        tex:SetTexCoord(u(a[1]), u(z[1]), 0, 1)
        tex:ClearAllPoints()
        tex:SetSize(math.max(g.one / 100, z[1] - a[1]), g.tall)
        tex:SetPoint("LEFT", g.on, "CENTER", a[1], 0)
        tex:SetShown(z[1] > a[1])
    end
    r.laid = n
end

local function paintRing(j, s)
    local r = ringsOf[j]
    if not (r and r.on) then
        return
    end
    local colors = shellColors(s)
    if not colors then
        giveBack(r)
        return hideRing(r)
    end
    local a = (Style.ShellSweeps(s))
    local stops, tint = colors, TINT
    if j.litNow and DUI.ShellGlow then -- lit by its own border glow
        local spec = DUI.ShellGlow.OfJoin(j, s)
        if spec then
            stops, tint = between(DUI.ShellGlow.Colors(spec, s, j.glowOver)), TINT_LIT
        end
    end
    stops = ringStops(j, stops)
    local alarm, flag = j.color or s.opts.bandColor, j.flag
    if type(flag) ~= "nil" and j.boolColors then
        local on = j.boolColors.on
        alarm = { on.r, on.g, on.b }
    end
    if r.pane.on then
        if #stops ~= r.pane.laid then
            layoutSet(r.pane.body, r.pane.s, r.pane.g, "body", stops)
            r.pane.laid = #stops
        end
        paintBody(r.pane.body, stops, tint * a)
        return alarmPane(r.pane, alarm, flag)
    end
    if #stops ~= r.laid then
        layoutBody(r, #stops)
    end
    for _, tex in ipairs(r.body) do
        local r1, g1, b1 = Tints.At(stops, tex.from)
        local r2, g2, b2 = Tints.At(stops, tex.to)
        tex:SetVertexColor(1, 1, 1, 1)
        Style.Gradient(tex, "HORIZONTAL", r1, g1, b1, tint * a, r2, g2, b2, tint * a)
    end
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local tex = r.round["alarm" .. side]
        tex:SetShown(alarm ~= nil)
        if alarm then
            tex:SetVertexColor(alarm[1], alarm[2], alarm[3], 1)
            if type(flag) ~= "nil" then
                alphaByFlag(tex, flag, ALARM, 0)
            else
                tex:SetAlpha(ALARM)
            end
        end
    end
end

local function newRing(home, sub)
    local r = { round = {}, body = {}, away = {}, masks = {}, home = home, sub = sub }
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        local tex = home:CreateTexture(nil, "BACKGROUND", nil, sub + 1)
        tex:SetTexture(file("ringbody"), "CLAMP", "CLAMP")
        r.round["alarm" .. side] = tex
    end
    r.round.light = home:CreateTexture(nil, "BACKGROUND", nil, sub + 2)
    r.round.light:SetTexture(file("ring"), "CLAMP", "CLAMP")
    local spark = home:CreateTexture(nil, "BACKGROUND", nil, sub + 3)
    spark:SetTexture(file("glint"), "CLAMP", "CLAMP")
    spark:SetBlendMode("ADD")
    spark:SetVertexColor(1, 1, 1, SPARK)
    r.round.spark = spark
    local box = CreateFrame("Frame", nil, home)
    box:EnableMouse(false)
    r.box, r.pane = box, newPane(box, box)
    r.back = box:CreateTexture(nil, "BACKGROUND", nil, -7)
    r.back:SetColorTexture(0.02, 0.02, 0.025, 0.97)
    return r
end

function layoutPortrait(f, geo, Socket)
    local s = Style.GetShell(f)
    local j = s and geo and Socket.Join(f)
    if s then
        sockets[s] = j and { geo, Socket, j } or nil
    end
    if s and s.join and s.join ~= j then
        hideRing(ringsOf[s.join])
    end
    local own = f.portrait and f.portrait.own
    if own and own ~= j then
        hideRing(ringsOf[own])
    end
    local r = j and ringsOf[j]
    local pane = s and panes[s]
    local round = geo and not geo.shapeArt and (geo.wide or 0) == 0
    local square = geo and geo.shapeArt == "square"
    -- DaylightUI has just laid all of its ring out again, so nothing of it is hidden now.
    if r then
        r.away = {}
    end
    if s then
        joins[s] = nil
    end
    local colors = s and shellColors(s)
    if not (j and pane and pane.on and colors and (round or square) and geo.half > 0) then
        hideRing(r)
        return s and relayShell(s)
    end
    local home = f.portraitFree and f.portrait or f.socket
    if not home then
        return
    end
    if not r then
        r = newRing(home, f.portraitFree and -6 or 0)
        ringsOf[j] = r
    end
    hideRing(r)
    r.on = true
    -- Our ring is one piece on this frame, so all of DaylightUI's goes: the solid discs, the part inside the bar,
    -- the fillets and Neon's core line (more solid discs). Its shadow and glow stay, cut away under the ring.
    for _, name in ipairs({ "outline", "band", "core", "coreCover", "coreUnder" }) do
        put(r.away, j[name])
    end
    for _, tex in pairs({
        j.shadow,
        j.glow or false,
        j.glowTight or false,
        not f.portraitFree and f.socket and f.socket.cast,
    }) do
        if tex then
            cut(r.masks, tex, "ring", square and 0 or 1):SetAllPoints(j.outline)
        end
    end
    if not f.portraitFree then
        for _, tex in ipairs({ f.socket.gap, f.socket.gapBand }) do
            put(r.away, tex)
        end
        for _, list in ipairs({ j.outlines or {}, j.bands or {} }) do
            for _, tex in ipairs(list) do
                put(r.away, tex)
            end
        end
        local tall = known(f:GetHeight()) -- without it the edges run on under the ring
        joins[s] = tall
            and {
                side = geo.outerRight and "right" or "left",
                half = geo.half,
                wide = geo.wide or 0,
                off = geo.off or 0,
                y = tall / 2 + (f.portraitY or 0),
                square = square,
                tex = j.outline,
            }
    end
    local one = DUI.Pixel.Px(home, 1)
    local T = DUI.Pixel.Px(home, Style.BorderPx(f))
    if square then
        local w, h = 2 * (geo.half + (geo.wide or 0)), 2 * geo.half
        r.box:SetFrameLevel(home:GetFrameLevel())
        r.box:ClearAllPoints()
        r.box:SetPoint("CENTER", j.outline, "CENTER", 0, 0)
        r.box:SetSize(w, h)
        r.back:ClearAllPoints()
        r.back:SetPoint("TOPLEFT", r.box, "TOPLEFT", T, -T)
        r.back:SetPoint("BOTTOMRIGHT", r.box, "BOTTOMRIGHT", -T, T)
        r.back:Show()
        local flat = { angled = false, top = 0, bottom = 0 }
        layoutPane(r.pane, { T = T, R = 0, one = one, W = w, H = h, l = flat, r = flat }, colors)
    else
        local cell = nearest(RINGS, geo.half / T)
        -- (63 texels of 64: the art's outermost one is clear.)
        local size = geo.half / RING_PAD
        r.geo = {
            half = geo.half,
            size = size,
            tall = 2 * size * 64 / 63,
            one = one,
            on = j.outline,
            u0 = (cell - 1 + 0.5 / 64) / 4,
            u1 = (cell - 0.5 / 64) / 4,
        }
        r.laid = nil
        for key, tex in pairs(r.round) do
            if key == "light" then -- whole: its reflections are not the same on both sides
                tex:SetTexCoord((cell - 1 + 0.5 / 128) / 4, (cell - 0.5 / 128) / 4, 0, 1)
                tex:ClearAllPoints()
                tex:SetSize(2 * size * 63.5 / 63, 2 * size * 64 / 63)
                tex:SetPoint("CENTER", j.outline, "CENTER", 0, 0)
                tex:Show()
            elseif key ~= "spark" then
                local left = isLeft(key)
                local u0, u1 = (cell - 1 + 0.5 / 64) / 4, (cell - 0.5 / 64) / 4
                if not left then
                    u0, u1 = u1, u0
                end
                tex:SetTexCoord(u0, u1, 0, 1)
                tex:ClearAllPoints()
                tex:SetSize(size, 2 * size * 64 / 63)
                tex:SetPoint(left and "RIGHT" or "LEFT", j.outline, "CENTER", 0, 0)
                tex:Hide() -- until there is an alarm
            end
        end
        local at = (geo.half - 2 * one) * math.sqrt(0.5)
        local spark = math.floor(math.max(9 * one, math.min(26 * one, T * 2.4)) / one + 0.5) * one
        r.round.spark:ClearAllPoints()
        r.round.spark:SetSize(spark, spark)
        r.round.spark:SetPoint("CENTER", j.outline, "CENTER", -at, at)
        r.round.spark:Show()
    end
    relayShell(s)
    paintRing(j, s)
end

---------------------------------------------------------------------------------------------------
-- In and out: Borders.lua calls these
---------------------------------------------------------------------------------------------------

local function has(tbl, names)
    for _, name in ipairs(names) do
        if type(tbl) ~= "table" or type(tbl[name]) ~= "function" then
            return false
        end
    end
    return true
end

--- False with a DaylightUI we do not know: the style is not offered then, and the others go on.
function Glass.Known()
    return has(Style, {
        "PickedShellStyle",
        "ShellSweeps",
        "Gradient",
        "LookOf",
        "PaintShellColors",
        "ShellColorsFromBoolean",
        "PaintJoin",
        "JoinBandFromBoolean",
        "GetShell",
        "GetSlant",
        "GetCut",
        "BorderPx",
        "EdgePieces",
        "PlaceSoftRing",
    })
end

--- Puts the hooks in. hook(tbl, name, fn, kind) adds a guarded call after a function of DaylightUI's; kind says
--- whose border it is about (OWNER in Borders.lua). Socket and Body: the unit frames' portrait and the nameplates'
--- border, or nil.
function Glass.Install(hook, Socket, Body)
    Glass.active = true
    hook(Style, "PaintShellColors", paintShell, "shell")
    hook(Style, "ShellColorsFromBoolean", function(s, flag, border, band)
        local p = panes[s]
        if p and p.on and shellColors(s) then
            alarmPane(p, border, flag)
            p.byFlag = { flag = flag, color = border, border = border, band = band }
        end
    end, "shell")
    hook(Style, "PlaceSoftRing", function(s, set) -- rings laid outside a layout: an alarm's, a fuse's copies
        local p = panes[s]
        if p and p.on and set ~= s.shadow and shellColors(s) then
            cutCorners(p, set, true)
        end
    end, "shell")
    hook(Style, "PaintJoin", paintRing, "join")
    hook(Style, "JoinBandFromBoolean", paintRing, "join")
    if has(Socket, { "Layout", "Join" }) then
        hook(Socket, "Layout", function(f, geo)
            layoutPortrait(f, geo, Socket)
        end, "unit")
    end
    if has(Body, { "Layout", "Paint" }) then
        hook(Body, "Paint", paintPlate, "plate")
        hook(Body, "Layout", layoutPlate, "plate")
    end
end

--- What has a pane, for the clean-up in Borders.lua: shells and nameplates.
Glass.panes, Glass.plates = panes, platePanes

--- The secret flag whose colors stand on a shell's pane ({ flag, border, band }), or nil.
function Glass.FlagOf(s)
    return panes[s] and panes[s].byFlag
end

--- Takes the pane and its masks off a shell and shows what we had put away of DaylightUI's, on a hidden frame too:
--- nobody tells us about those later.
function Glass.Clear(s)
    local p = panes[s]
    joins[s] = nil
    if p then
        hidePane(p)
        takeBack(s, p)
    end
end

--- The same for a nameplate. True when it had a pane on: DaylightUI has to lay its border out again.
function Glass.ClearPlate(b)
    local p = platePanes[b]
    local on = p and p.on
    hidePane(p)
    return on
end

--- The same for a portrait's ring.
function Glass.ClearJoin(j)
    local r = ringsOf[j]
    if r and r.on then
        giveBack(r)
    end
    hideRing(r)
end

--- No pane from now on. The ones there are go with the calls above, the portraits' rings here.
function Glass.Stop()
    Glass.active = false
    for j in pairs(ringsOf) do
        ns.Try(Glass.ClearJoin, j)
    end
end

--- A pane on any frame of our own, for a picture. Give it to Glass.PaintSample.
function Glass.NewSample(frame)
    return newPane(frame, frame)
end

--- The ring of glass round a portrait, for a picture: ring.Set(stops, half, T, lit). No stops: nothing shows.
function Glass.NewRingSample(parent)
    local ring, body = {}, {}
    local light = parent:CreateTexture(nil, "BACKGROUND", nil, -2)
    light:SetTexture(file("ring"), "CLAMP", "CLAMP")
    light:SetPoint("CENTER", parent, "CENTER", 0, 0)
    for _, side in ipairs({ "LEFT", "RIGHT" }) do
        body[side] = parent:CreateTexture(nil, "BACKGROUND", nil, -3)
        body[side]:SetTexture(file("ringbody"), "CLAMP", "CLAMP")
        body[side]:SetPoint(side == "LEFT" and "RIGHT" or "LEFT", parent, "CENTER", 0, 0)
    end
    function ring.Set(stops, half, T, lit)
        light:SetShown(stops ~= nil)
        for _, tex in pairs(body) do
            tex:SetShown(stops ~= nil)
        end
        if not stops then
            return
        end
        local cell, size, a = nearest(RINGS, half / T), half / RING_PAD, lit and TINT_LIT or TINT
        light:SetTexCoord((cell - 1 + 0.5 / 128) / 4, (cell - 0.5 / 128) / 4, 0, 1)
        light:SetSize(2 * size * 63.5 / 63, 2 * size * 64 / 63)
        for side, tex in pairs(body) do
            local left = side == "LEFT"
            local u0, u1 = (cell - 1 + 0.5 / 64) / 4, (cell - 0.5 / 64) / 4
            tex:SetTexCoord(left and u0 or u1, left and u1 or u0, 0, 1)
            tex:SetSize(size, 2 * size * 64 / 63)
            local r1, g1, b1 = Tints.At(stops, left and 0 or 0.5)
            local r2, g2, b2 = Tints.At(stops, left and 0.5 or 1)
            tex:SetGradient("HORIZONTAL", CreateColor(r1, g1, b1, a), CreateColor(r2, g2, b2, a))
        end
    end
    return ring
end

--- g: T, R, one, W, H, l, r, as for a shell. lit: a border glow is on. No stops: nothing shows.
function Glass.PaintSample(p, g, stops, lit)
    if not stops then
        return hidePane(p)
    end
    layoutPane(p, g, stops)
    paintPane(p, stops, lit and TINT_LIT or TINT)
end
