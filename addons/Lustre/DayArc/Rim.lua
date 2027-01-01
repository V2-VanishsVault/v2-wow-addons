-- The border of Day and Night where it is no rectangle: along the arch, the low arc and the two circles of the ring
-- (ADR-0143, ADR-0150). DaylightUI's borders, and so ours, have straight edges. Here the same styles are bent.
--
--   local rim = ns.DayRim.New(view)     view = the frame that holds the picture; the border lies on it too
--   rim.Draw(shape, wide, tall, border, scale, hole)
--          shape = "arch" (a half ellipse on a straight foot, its corners rounded) or "ring"; border = Borders.Round's;
--          scale = how large the picture is beside the one on the screen; hole = the ring's inner edge, a part of its
--          width, or 0 for a full disc (ArrowLayout.lua). Answers
--          how far in from the outer edge the sky begins, and how thick the border is
--   rim.Hide()
--
-- How: an outline is a row of points, each with the way it faces. Between two points stands one texture, whose corners
-- are moved to where the border begins and ends there (SetVertexOffset). They are so short that no straight piece is
-- more than an eighth of a pixel off the curve, and neighbors share their corners, so no joint shows. All pieces fill
-- the same frame before that and none is drawn to whole pixels, or the game's rounding would tear them apart.
--
-- What lies over each other, lowest first:
--   shadow, glow   soft strips outside the border, as DaylightUI has them
--   body           the style's color or gradient, or the metal's face: each piece shows its part of the one picture
--                  that lies over the whole shape, as on a frame (Metal.lua)
--   relief         light and shade of the style: textures rim-<style> (scripts/day-arc-textures.ts). They have a cell
--                  for each width, and in it every way the border can face: lit where it looks up, dark where down
--   lines          the two black lines. The curve's only smooth edges are theirs: the body ends under them
--   shine, gems
--
-- Everything stands still, and is laid again only when something it is made of has changed.
local _, ns = ...
if not ns.me then
    return
end

local Rim = {}
ns.DayRim = Rim

local OFF = 0.12 -- pixels: how far a straight piece may be from the curve
local WIDEST, CELL, LONG, TALL = 28, 16, 512, 64 -- the strips' cells, as in scripts/day-arc-textures.ts
local FOOT = 12 -- pieces of the straight foot under a gradient
local HAIRS = 3 -- pixels of band from which on brushed metal shows its hairs (Metal.lua)
local HAIR_SIDE = 512
local GLASS, GLASS_LIT = 0.38, 0.65 -- the body of glass, and with a glow (Glass.lua)
local PLAIN = 0.45 -- DaylightUI's own dark band is lit less than a style of ours
local GEM_MIN, GEM_K, GEM_ROOM = 11, 1.9, 60 -- as on a frame (Borders.lua)
local BLACK = { { 0, 0, 0 } }

---------------------------------------------------------------------------------------------------
-- Outlines: a list of points { x, y, nx, ny } from the lower left corner, n = the way out of the border. Clockwise
-- where the border's outer side is outside.
---------------------------------------------------------------------------------------------------

-- The angle a straight piece may span on a curve of this radius, in the frame's units.
local function step(radius, one)
    return math.sqrt(8 * OFF * one / math.max(radius, one))
end

local function onEllipse(a, b, angle)
    local c, s = math.cos(angle), math.sin(angle)
    local far = math.sqrt(a * a * c * c + b * b * s * s)
    return a * a * c / far, b * b * s / far, c, s, a * a * b * b / (far * far * far)
end

-- An arc of a circle, from one angle down to another. The last point is left to what follows.
local function circle(out, x, y, radius, from, to, one)
    local n = math.max(2, math.ceil((from - to) / step(radius, one)))
    for i = 0, n - 1 do
        local angle = from + (to - from) * i / n
        local c, s = math.cos(angle), math.sin(angle)
        out[#out + 1] = { x + radius * c, y + radius * s, c, s }
    end
end

--- Half an ellipse as wide and high as the frame, on a straight foot. corner: the radius of the two corners there. The
--- second answer is how far their middles are from the frame's middle.
function Rim.Arch(wide, tall, corner, one)
    local a, b, out = wide / 2, tall, {}
    -- The corner's circle touches the foot and the curve: its middle is as far in from the curve as from the foot.
    local low, high = 0, math.pi / 2
    for _ = 1, 40 do
        local mid = (low + high) / 2
        local _, y, _, ny = onEllipse(a, b, mid)
        if y - ny * corner < corner then
            low = mid
        else
            high = mid
        end
    end
    local touch = (low + high) / 2
    local x, _, nx = onEllipse(a, b, touch)
    local middle = x - nx * corner -- of the right corner, from the middle of the frame
    circle(out, a - middle, corner, corner, 1.5 * math.pi, math.pi - touch, one)
    local angle = math.pi - touch
    while angle > touch do
        local px, py, cx, cy, radius = onEllipse(a, b, angle)
        out[#out + 1] = { a + px, py, cx, cy }
        -- The same on both sides of the top: a step that would cross it ends there.
        local after = angle - step(radius, one)
        angle = angle > math.pi / 2 + 1e-6 and after < math.pi / 2 + 1e-3 and math.pi / 2 or after
    end
    circle(out, a + middle, corner, corner, touch, -math.pi / 2, one)
    for i = 0, FOOT - 1 do
        out[#out + 1] = { a + middle * (1 - 2 * i / FOOT), 0, 0, -1 }
    end
    return out, middle
end

--- A circle. inward: its outer side looks to its middle, as at the hole of the ring.
function Rim.Circle(x, y, radius, inward, one)
    local out = {}
    circle(out, x, y, radius, 2.5 * math.pi, 0.5 * math.pi, one)
    if inward then
        local back = {}
        for i = #out, 1, -1 do
            local p = out[i]
            back[#back + 1] = { p[1], p[2], -p[3], -p[4] }
        end
        out = back
    end
    return out
end

---------------------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------------------

local function newPiece(home, layer, sub)
    local tex = home:CreateTexture(nil, layer, nil, sub)
    tex:SetAllPoints(home)
    tex:SetSnapToPixelGrid(false)
    tex:SetTexelSnappingBias(0)
    return tex
end

-- Two colors along a piece, or one.
local function paint(tex, r1, g1, b1, r2, g2, b2, a)
    if r1 == r2 and g1 == g2 and b1 == b2 then
        tex:SetVertexColor(r1, g1, b1, a)
    else
        ns.DUI.Style.Gradient(tex, "HORIZONTAL", r1, g1, b1, a, r2, g2, b2, a)
    end
end

-- Lays one strip along an outline. pieces: the textures it has, kept for the next time; at: how many are in use, and it
-- answers that. s: what is drawn:
--   file, wrap, blend, a     color(x)  its color at a part of the width, or nil for white
--   from, to                 where it begins and ends, in units in from the outer edge
--   uv(x, y, ny, inner)      the place in the file for a corner
local function lay(self, pieces, at, home, layer, sub, path, s)
    local W, H = self.wide, self.tall
    for i, p in ipairs(path) do
        local q = path[i + 1] or path[1]
        at = at + 1
        local tex = pieces[at]
        if not tex then
            tex = newPiece(home, layer, sub)
            pieces[at] = tex
        end
        tex:SetTexture(s.file, "CLAMP", "CLAMP")
        tex:SetBlendMode(s.blend or "BLEND")
        local x1, y1 = p[1] - p[3] * s.from, p[2] - p[4] * s.from
        local x2, y2 = p[1] - p[3] * s.to, p[2] - p[4] * s.to
        local x3, y3 = q[1] - q[3] * s.from, q[2] - q[4] * s.from
        local x4, y4 = q[1] - q[3] * s.to, q[2] - q[4] * s.to
        tex:SetVertexOffset(1, x1, y1 - H)
        tex:SetVertexOffset(2, x2, y2)
        tex:SetVertexOffset(3, x3 - W, y3 - H)
        tex:SetVertexOffset(4, x4 - W, y4)
        local u1, v1 = s.uv(x1, y1, p[4], false)
        local u2, v2 = s.uv(x2, y2, p[4], true)
        local u3, v3 = s.uv(x3, y3, q[4], false)
        local u4, v4 = s.uv(x4, y4, q[4], true)
        tex:SetTexCoord(u1, v1, u2, v2, u3, v3, u4, v4)
        if s.color then
            local r1, g1, b1 = s.color(p[1] / W)
            local r2, g2, b2 = s.color(q[1] / W)
            paint(tex, r1, g1, b1, r2, g2, b2, s.a or 1)
        else
            tex:SetVertexColor(1, 1, 1, s.a or 1)
        end
        tex:Show()
    end
    return at
end

local function hideFrom(pieces, at)
    for i = at + 1, #pieces do
        pieces[i]:Hide()
    end
end

-- A strip of ours for a border that many pixels thick: where it lies, and its cell.
local function strip(name, px, one)
    local cell = math.min(px, WIDEST)
    local last = 2 * (cell + 2) / TALL
    return {
        file = ns.Texture("dayarc/rim-" .. name),
        from = -px / cell * one, -- one pixel of the cell is clear on both sides
        to = (px + px / cell) * one,
        uv = function(_, _, ny, inner)
            return (cell * CELL + 0.5 + (1 - ny) / 2 * (CELL - 1)) / LONG, inner and last or 0
        end,
    }
end

local function along(stops)
    return function(spot)
        return ns.Tints.At(stops, spot)
    end
end

local function words(out, stops)
    for _, c in ipairs(stops) do
        out[#out + 1] = c[1] .. "," .. c[2] .. "," .. c[3]
    end
    out[#out + 1] = "/"
end

-- What the border is made of, in one word: the same word, the same picture.
local function wordOf(...)
    local out = {}
    for i = 1, select("#", ...) do
        local value = select(i, ...)
        if type(value) == "table" then
            words(out, value)
        else
            out[#out + 1] = tostring(value)
        end
    end
    return table.concat(out, " ")
end

-- How far in the sky of an arch is cut. Its mask has sharp corners at the foot, which the round ones of the border have
-- to cover: the flatter the curve, the further in.
local function covered(wide, tall, inset, thick, corner, middle, one)
    while inset < thick do
        local y = inset / (tall - inset)
        local x = (wide / 2 - inset) * math.sqrt(math.max(0, 1 - y * y))
        local dx, dy = x - middle, corner - inset
        if dx * dx + dy * dy < (corner - one) * (corner - one) then
            break
        end
        inset = inset + one / 4
    end
    return math.min(inset, thick)
end

function Rim.New(view)
    local rim, self = {}, {}
    local layers = {} -- "ARTWORK3" -> its textures
    local gems = {}
    local word

    local used -- layer -> how many of its textures are in use
    local function put(layer, sub, path, s)
        local key = layer .. sub
        layers[key] = layers[key] or {}
        used[key] = lay(self, layers[key], used[key] or 0, view, layer, sub, path, s)
    end

    -- A soft strip outside the border: a shadow, or a glow of so many pixels.
    -- Nobody sees half a pixel in it, so every second point of the outline will do.
    local function soft(layer, sub, path, wide, s)
        local rough = {}
        for i = 1, #path, 2 do
            rough[#rough + 1] = path[i]
        end
        path = rough
        s.file, s.from, s.to = ns.Texture("dayarc/rim-fall"), -wide, 0.75 * self.one
        s.uv = function(_, _, _, inner)
            return 0.5, inner and 63.5 / 64 or 0.5 / 64
        end
        put(layer, sub, path, s)
    end

    local function layGem(key, x, y, size, border)
        local tex = gems[key]
        if not tex then
            tex = view:CreateTexture(nil, "ARTWORK", nil, 7)
            tex:SetTexture(ns.Texture("gem"), "CLAMP", "CLAMP")
            gems[key] = tex
        end
        tex:SetSize(size, size)
        tex:SetPoint("CENTER", view, "BOTTOMLEFT", x, y)
        tex:SetVertexColor(border.gem(key))
        tex:Show()
    end

    -- As on a frame: at both ends, and at the top and bottom of a high one.
    local function layGems(shape, px, border, scale)
        for _, tex in pairs(gems) do
            tex:Hide()
        end
        local one, W, H = self.one, self.wide, self.tall
        if not (border.style and border.style.gems) or W < GEM_ROOM * one then
            return
        end
        local size = math.floor(math.max(GEM_MIN * scale, px * GEM_K) / 2 + 0.5) * 2 * one
        local half = px / 2 * one
        if shape == "ring" then
            local far = self.outer - half
            layGem("left", W / 2 - far, H / 2, size, border)
            layGem("right", W / 2 + far, H / 2, size, border)
            layGem("top", W / 2, H / 2 + far, size, border)
            layGem("bottom", W / 2, H / 2 - far, size, border)
            return
        end
        local x, y = (W / 2 - half) * math.cos(math.pi / 6), (H - half) / 2
        layGem("left", W / 2 - x, y, size, border)
        layGem("right", W / 2 + x, y, size, border)
        layGem("top", W / 2, H - half, size, border)
        if H >= GEM_ROOM * one then
            layGem("bottom", W / 2, half, size, border)
        end
    end

    local function draw(shape, px, border, scale)
        local one, W, H = self.one, self.wide, self.tall
        used = {}
        local style, look = border.style, border.look
        local light, a = border.light, border.alpha
        local glass = style ~= nil and style.glass == true
        for _, path in ipairs(self.paths) do
            if border.shadow.px > 0 and border.shadow.a > 0 then
                soft("BORDER", 2, path, border.shadow.px * scale * one, { color = along(BLACK), a = border.shadow.a })
            end
            if light then
                local blend = light.add and "ADD" or "BLEND"
                local far = math.max(3, light.px * scale) * one
                soft("ARTWORK", 1, path, far, { color = along(light.stops), a = light.a, blend = blend })
                -- Close to the border it is brighter, or it would look like a colored shadow.
                soft("ARTWORK", 1, path, far * 0.4, { color = along(light.stops), a = light.a * 0.6, blend = blend })
            end
            if not border.heavy then
                local s = strip("solid", px, one)
                s.color, s.a = along(border.lines), a
                put("ARTWORK", 2, path, s)
            elseif glass then
                local s = strip("solid", px, one)
                s.color, s.a = along(border.bands), a * (light and GLASS_LIT or GLASS)
                put("ARTWORK", 2, path, s)
                s = strip("glass", px, one)
                s.a = a
                put("ARTWORK", 4, path, s)
            else
                local face, tint
                if style then
                    face, tint = ns.BorderLooks.faceFor(style, look)
                end
                local inner = (px - 0.5) * one
                if face then
                    put("ARTWORK", 2, path, {
                        file = ns.Metal.File(face),
                        from = 0.5 * one,
                        to = inner,
                        a = a,
                        color = tint and function(spot)
                            return ns.Metal.Tint(tint, spot)
                        end,
                        uv = function(x, y)
                            return x / W, 1 - y / H
                        end,
                    })
                    if px - 2 >= HAIRS then
                        local span = math.max(HAIR_SIDE * one, W + 2 * one)
                        put("ARTWORK", 3, path, {
                            file = ns.Metal.File(),
                            from = one,
                            to = inner - 0.5 * one,
                            a = a,
                            uv = function(x, y)
                                return (x - W / 2) / span + 0.5, (H / 2 - y) / span + 0.5
                            end,
                        })
                    end
                else
                    put("ARTWORK", 2, path, {
                        file = "Interface\\Buttons\\WHITE8X8",
                        from = 0.5 * one,
                        to = inner,
                        a = a,
                        color = along(border.bands),
                        uv = function()
                            return 0.5, 0.5
                        end,
                    })
                end
                local s = strip(style and style.art or "bezel", px, one)
                s.a = style and a or a * PLAIN
                put("ARTWORK", 4, path, s)
                s = strip("line", px, one)
                s.color, s.a = along(border.lines), a
                put("ARTWORK", 5, path, s)
            end
        end
        for key, list in pairs(layers) do
            hideFrom(list, used[key] or 0)
        end
        layGems(shape, px, border, scale)
    end

    -- Shine.lua moves its light over a second copy of the border.
    local function layShine(home, mask, pieces)
        if self.shone == word then
            return
        end
        local at, s = 0, strip("shine", self.px, self.one)
        s.blend = "ADD"
        local before = #pieces
        for _, path in ipairs(self.paths) do
            at = lay(self, pieces, at, home, "ARTWORK", 6, path, s)
        end
        for i = before + 1, #pieces do
            pieces[i]:AddMaskTexture(mask)
        end
        hideFrom(pieces, at)
        self.shone = word
    end
    local function shine(border, scale)
        local look = border.look
        if not (border.style and look and scale == 1) then -- a small picture stands still
            return ns.Shine.Hide(view)
        end
        local g = { W = self.wide, H = self.tall, T = self.px * self.one, one = self.one, R = 0, lay = layShine }
        ns.Shine.Draw(view, view, g, look.shine, border.bands[1], border.alpha)
    end

    function rim.Draw(shape, wide, tall, border, scale, hole)
        local one = ns.DUI.Pixel.Px(view, 1)
        local base = border.px
        if border.heavy then
            base = math.max(3, math.floor(base * scale + 0.5))
        end
        local px = math.max(1, math.floor(base + 0.5))
        if border.heavy and shape == "ring" then
            px = ns.BorderWidth.Px(base, wide / one, (1 - hole) / 2 * wide / one, border.percent, 3)
        elseif border.heavy then
            -- Without a style of ours a border keeps DaylightUI's width, unless that would fill the shape.
            px = ns.BorderWidth.Px(base, wide / one, tall / one, border.percent, 3)
        end
        local glass = border.style ~= nil and border.style.glass == true
        local inset = (glass and px or border.heavy and px / 2 or px * 0.75) * one
        local light = border.light
        local now = wordOf(
            shape,
            wide,
            tall,
            one,
            px,
            scale,
            hole,
            border.heavy,
            border.style and border.style.id,
            border.lines,
            border.bands,
            border.alpha,
            border.shadow.px,
            border.shadow.a,
            light and light.stops,
            light and light.px,
            light and light.a,
            light and light.add,
            border.look and border.look.metal,
            border.look and border.look.finish,
            border.look and border.look.gems
        )
        if now ~= word then
            self.wide, self.tall, self.one, self.px = wide, tall, one, px
            if shape == "ring" then
                -- Half over the sky and half over its edge, which it covers.
                self.outer = 0.49 * wide + px / 2 * one
                self.paths = { Rim.Circle(wide / 2, tall / 2, self.outer, false, one) }
                if hole > 0 then
                    self.paths[2] = Rim.Circle(wide / 2, tall / 2, hole / 2 * wide - px / 2 * one, true, one)
                end
            else
                local corner = math.min((px + 2) * one, 3.2 * inset)
                local path, middle = Rim.Arch(wide, tall, corner, one)
                self.paths = { path }
                if border.heavy then
                    inset = covered(wide, tall, inset, px * one, corner, middle, one)
                end
            end
            self.inset = inset
            draw(shape, px, border, scale)
            word = now -- after it: an error is not taken for a picture that stands
        end
        shine(border, scale)
        return self.inset, px * one
    end

    function rim.Hide()
        if word then
            word = nil
            for _, list in pairs(layers) do
                hideFrom(list, 0)
            end
            for _, tex in pairs(gems) do
                tex:Hide()
            end
            ns.Shine.Hide(view)
        end
    end
    return rim
end
