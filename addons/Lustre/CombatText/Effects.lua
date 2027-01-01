-- Combat Text: the animations of critical hits (docs/plan/combat-text.md). Pictures of ours round a number, moved by
-- the game's own animations, so nothing of ours runs in a frame.
--
--   Effects.STYLES                                     { { id, label } }, as the page shows them
--   Effects.Play(host, text, size, style, school)      host = the frame the text moves with, size = the height of the
--                                                      text, school = the mask of a hit, "heal", or nil
--   Effects.Stop(host)
--   Effects.Still(host, text, size, style, school)     one moment of it, for a tile
--
-- The pictures hang from the text, whose place and width may be secret: they are never asked for a place, and every
-- size comes from the height of the text. They lie on a frame under the host, so a number is always in front.
local _, ns = ...
if not ns.me then
    return
end

local API, Icons = ns.API, ns.CombatIcons
local Effects = {}
ns.CombatEffects = Effects

Effects.MOST, Effects.LONGEST = 10, 0.7 -- pictures in one effect, and its seconds
local MOMENT = 0.5 -- the part of its time a still picture shows
local RUNES_ACROSS, RUNES_DOWN = 4, 2 -- cells of cursor/runes

-- A picture: its file, what colors it (SHADE: as it is, dark; BODY: the color of the school; LIGHT: that color, whiter,
-- added to what is under it), and, in heights of the text: w, h, where it starts (x, y) and how far it goes (dx, dy).
-- from, to = its size at both ends; turn = as it lies, in radians; spin = how far it turns, in degrees; alpha; delay,
-- up = until it is there, time = until it is gone; cell = one rune of the sheet; grow = the side it grows from.
local SHADE, BODY, LIGHT = 1, 2, 3
local LAYER = { "BACKGROUND", "BORDER", "ARTWORK" }

local function under(w, h, time)
    return { file = "cursor/shade", look = SHADE, w = w, h = h, alpha = 0.5, time = time }
end
local function glow(w, time, alpha)
    return { file = "cursor/glow", look = LIGHT, w = w, h = w, from = 0.5, to = 1.2, alpha = alpha or 0.7, time = time }
end

local function burst()
    local out = {
        under(5, 3, 0.6),
        glow(4.6, 0.5),
        {
            file = "cursor/star",
            look = BODY,
            w = 2.8,
            h = 2.8,
            from = 0.3,
            to = 1.3,
            spin = 45,
            alpha = 0.9,
            time = 0.5,
        },
    }
    for _, degrees in ipairs({ 22, 90, 158, 202, 270, 338 }) do
        local angle = math.rad(degrees)
        local x, y = math.cos(angle), math.sin(angle)
        out[#out + 1] = {
            file = "cursor/streak",
            look = BODY,
            w = 1,
            h = 1,
            x = 0.9 * x,
            y = 0.4 * y,
            dx = 2 * x,
            dy = 1.3 * y,
            from = 1,
            to = 0.6,
            turn = angle,
            time = 0.6,
        }
    end
    return out
end

local function wave()
    local function ring(delay, alpha)
        return {
            file = "banners/ripple",
            look = BODY,
            w = 6,
            h = 2.4,
            from = 0.3,
            to = 1.25,
            alpha = alpha,
            delay = delay,
            time = 0.52,
        }
    end
    return {
        under(5, 2.6, 0.6),
        ring(0, 1),
        ring(0.14, 0.7),
        { file = "cursor/ring-glow", look = LIGHT, w = 3, h = 2, from = 0.4, to = 1.5, alpha = 0.6, time = 0.4 },
    }
end

local function embers()
    local out = { under(4.6, 3, 0.7), glow(4, 0.5, 0.5) }
    for i = 1, 8 do
        local side = (i - 4.5) / 3.5 -- -1 to 1
        local high = 1.2 + 0.9 * ((i * 5) % 8) / 8
        out[#out + 1] = {
            file = "cursor/ember",
            look = BODY,
            w = 0.6,
            h = 0.6,
            x = 1.7 * side,
            y = -0.35,
            dx = 0.35 * side,
            dy = high,
            from = 1.1,
            to = 0.4,
            spin = 30 * side,
            delay = 0.02 * ((i * 3) % 8),
            time = 0.54,
        }
    end
    return out
end

local function shards()
    local out = {
        under(4.8, 3, 0.6),
        { file = "cursor/glint", look = LIGHT, w = 3.6, h = 3.6, from = 0.4, to = 1.2, time = 0.35 },
    }
    for i, degrees in ipairs({ 15, 75, 135, 195, 255, 315 }) do
        local angle = math.rad(degrees)
        local x, y = math.cos(angle), math.sin(angle)
        out[#out + 1] = {
            file = "cursor/facet",
            look = BODY,
            w = 0.95,
            h = 0.95,
            x = 0.9 * x,
            y = 0.35 * y,
            dx = 1.6 * x,
            dy = 1.2 * y - 0.3,
            from = 1.1,
            to = 0.5,
            turn = angle,
            spin = i % 2 == 0 and 80 or -80,
            time = 0.6,
        }
    end
    return out
end

local function slash()
    return {
        under(5.2, 2, 0.6),
        { file = "banners/stroke-thin", look = BODY, w = 7, h = 1.1, from = 0.1, to = 1, grow = "LEFT", time = 0.5 },
        {
            file = "banners/stroke-thin",
            look = LIGHT,
            w = 7,
            h = 0.7,
            from = 0.1,
            to = 1,
            grow = "LEFT",
            alpha = 0.8,
            delay = 0.05,
            time = 0.35,
        },
        { file = "cursor/glint", look = LIGHT, w = 1.8, h = 1.8, x = -2.8, dx = 5.6, time = 0.35 },
    }
end

local function swirl()
    return {
        under(4.6, 4, 0.7),
        glow(4, 0.5, 0.5),
        { file = "cursor/swirl", look = BODY, w = 4, h = 4, from = 0.5, to = 1.2, spin = 200, alpha = 0.9, time = 0.7 },
    }
end

local function runes()
    local out = { under(5, 3.2, 0.7), glow(4, 0.5, 0.5) }
    for i, degrees in ipairs({ 90, 18, 162, 306, 234 }) do
        local angle = math.rad(degrees)
        local x, y = math.cos(angle), math.sin(angle)
        out[#out + 1] = {
            file = "cursor/runes",
            look = BODY,
            w = 0.8,
            h = 0.8,
            x = 1.5 * x,
            y = 0.6 * y,
            dx = 0.8 * x,
            dy = 0.6 * y + 0.25,
            from = 0.6,
            to = 1.15,
            cell = i - 1,
            delay = 0.03 * (i - 1),
            time = 0.56,
        }
    end
    return out
end

local PIECES = {
    burst = burst(),
    wave = wave(),
    embers = embers(),
    shards = shards(),
    slash = slash(),
    swirl = swirl(),
    runes = runes(),
}
-- "By school": what each school does.
local OF =
    { [1] = "slash", [2] = "burst", [4] = "embers", [8] = "wave", [16] = "shards", [32] = "swirl", [64] = "runes" }

Effects.PIECES = PIECES
Effects.STYLES = {
    { id = "school", label = "By school" },
    { id = "burst", label = "Burst" },
    { id = "wave", label = "Shockwave" },
    { id = "embers", label = "Embers" },
    { id = "shards", label = "Shards" },
    { id = "slash", label = "Slash" },
    { id = "none", label = "None" },
}

local function piecesOf(style, school)
    if style == "none" then
        return nil
    elseif PIECES[style] then
        return PIECES[style]
    elseif school == "heal" then
        return PIECES.burst
    end
    return PIECES[OF[Icons.Bit(school)] or "slash"]
end

-- ---------------------------------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------------------------------

local made = setmetatable({}, { __mode = "k" }) -- host -> what hangs there

local PARTS =
    { { "size", "Scale" }, { "turn", "Rotation" }, { "go", "Translation" }, { "up", "Alpha" }, { "down", "Alpha" } }

local function newSlot(frame)
    local texture = frame:CreateTexture(nil, "ARTWORK")
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    local group = texture:CreateAnimationGroup()
    group:SetToFinalAlpha(true)
    local slot = { texture = texture, group = group }
    for _, one in ipairs(PARTS) do
        local name = one[1]
        slot[name] = group:CreateAnimation(one[2])
        slot[name]:SetTarget(texture)
        slot[name]:SetOrder(1)
        slot[name]:SetSmoothing("OUT")
    end
    slot.up:SetFromAlpha(0)
    slot.down:SetToAlpha(0)
    slot.down:SetSmoothing("IN")
    slot.turn:SetOrigin("CENTER", 0, 0)
    return slot
end

local function holder(host)
    local o = made[host]
    if not o then
        local frame = CreateFrame("Frame", nil, host)
        frame:SetAllPoints(host)
        frame:EnableMouse(false)
        o = { frame = frame, slots = {}, left = 0 }
        made[host] = o
    end
    o.frame:SetFrameLevel(math.max(0, host:GetFrameLevel() - 1))
    return o
end

-- The picture as it starts, or at a moment of its way (0 to 1). Its color sets its strength to 1, so that comes last.
local function dress(slot, piece, text, size, color, at)
    local texture = slot.texture
    local grown = at and (piece.from or 1) + ((piece.to or 1) - (piece.from or 1)) * at or 1
    local x = (piece.x or 0) + (at or 0) * (piece.dx or 0)
    local y = (piece.y or 0) + (at or 0) * (piece.dy or 0)
    texture:SetTexture(ns.Texture(piece.file, "png"))
    texture:SetDrawLayer(LAYER[piece.look], 0)
    texture:SetBlendMode(piece.look == LIGHT and "ADD" or "BLEND")
    texture:SetSize(piece.w * size * grown, piece.h * size * grown)
    texture:ClearAllPoints()
    texture:SetPoint("CENTER", text, "CENTER", x * size, y * size)
    if piece.cell then
        local column, row = piece.cell % RUNES_ACROSS, math.floor(piece.cell / RUNES_ACROSS)
        texture:SetRotation(0) -- first: it writes the corners of the picture too
        texture:SetTexCoord(
            column / RUNES_ACROSS,
            (column + 1) / RUNES_ACROSS,
            row / RUNES_DOWN,
            (row + 1) / RUNES_DOWN
        )
    else
        texture:SetTexCoord(0, 1, 0, 1)
        texture:SetRotation((piece.turn or 0) + (at or 0) * math.rad(piece.spin or 0))
    end
    local r, g, b = 1, 1, 1
    if piece.look == BODY then
        r, g, b = color[1], color[2], color[3]
    elseif piece.look == LIGHT then
        r, g, b = (1 + color[1]) / 2, (1 + color[2]) / 2, (1 + color[3]) / 2
    end
    texture:SetVertexColor(r, g, b)
    texture:SetAlpha(at and (piece.alpha or 1) or 0)
    texture:Show()
end

local WAYS = { "go", "size", "turn" }

local function move(slot, piece, size)
    local delay, time, alpha = piece.delay or 0, piece.time, piece.alpha or 1
    local up = math.min(0.08, time / 4)
    slot.up:SetToAlpha(alpha)
    slot.up:SetStartDelay(delay)
    slot.up:SetDuration(up)
    slot.down:SetFromAlpha(alpha)
    slot.down:SetStartDelay(delay + up)
    slot.down:SetDuration(time - up)
    slot.go:SetOffset((piece.dx or 0) * size, (piece.dy or 0) * size)
    local from, to = piece.from or 1, piece.to or 1
    slot.size:SetScaleFrom(from, piece.grow and 1 or from)
    slot.size:SetScaleTo(to, piece.grow and 1 or to)
    slot.size:SetOrigin(piece.grow or "CENTER", 0, 0)
    slot.turn:SetDegrees(piece.spin or 0)
    for _, name in ipairs(WAYS) do
        slot[name]:SetStartDelay(delay)
        slot[name]:SetDuration(time)
    end
end

function Effects.Stop(host)
    local o = made[host]
    if o and o.left > 0 then
        o.left = 0
        for _, slot in ipairs(o.slots) do
            slot.group:Stop()
            slot.texture:Hide()
        end
        o.frame:Hide()
    end
end

-- at = nil: it plays. Answers how many pictures it has.
local function draw(host, text, size, style, school, at)
    Effects.Stop(host)
    local pieces = piecesOf(style, school)
    if not pieces then
        return 0
    end
    local o, color = holder(host), Icons.Color(school)
    o.left = #pieces
    o.frame:Show()
    for i, piece in ipairs(pieces) do
        local slot = o.slots[i]
        if not slot then
            slot = newSlot(o.frame)
            o.slots[i] = slot
            slot.group:SetScript("OnFinished", function()
                o.left = o.left - 1
                slot.texture:Hide()
                if o.left <= 0 then
                    o.frame:Hide()
                end
            end)
        end
        dress(slot, piece, text, size, color, at)
        if not at then
            move(slot, piece, size)
            slot.group:Play()
        end
    end
    return #pieces
end

function Effects.Play(host, text, size, style, school)
    if not API.MotionOn() then
        Effects.Stop(host)
        return 0
    end
    return draw(host, text, size, style, school)
end

function Effects.Still(host, text, size, style, school)
    return draw(host, text, size, style, school, MOMENT)
end
