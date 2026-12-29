-- Our bar animations for DaylightUI (me.AddBarMotion, API 1.32). Each one is a table of pieces and
-- loops below; one builder turns it into the build, layout, paint and react functions.
--
-- What DaylightUI's handle allows, and what we make of it:
--
-- * A layer lies exactly over the fill, so its picture stretches as the fill grows. Noise, veins,
--   sparks and soft bands survive that; a drawn shape (a flame, a ring, a star) does not, so those
--   appear only on a tip, which keeps its shape. The bloom sheet is the exception: stretched, it is
--   a lens of light opening along the bar.
-- * A layer shows a window of its picture (SetTexCoord), chosen from the bar's size so the picture
--   is close to its own shape on a full bar. DaylightUI sets a tip's own coordinates: never touch them.
-- * At most six layers, or three with flow, or they run into the bar's own marks.
-- * Only Alpha and FlipBook animations. Translation and Scale move the picture off the fill, and
--   only an angled fill has a mask to hide that; the distance would also need the fill's width,
--   which follows a secret value. TextureCoordTranslation cannot be made from Lua on this client.
--   VertexColor would stay inside the fill, but it shares its alpha with the Alpha animations and
--   we have not tried the two together. So movement here is one window fading into the next.
-- * A FlipBook on a tip needs a mirrored sheet for bars filling left. We have none, so tips have none.
-- * No OnUpdate and no reading of the bar's value.
local _, ns = ...
if not ns.me then
    return
end

local WARM = { 1, 0.86, 0.56 }
local ICE = { 0.86, 0.96, 1 }
local WHITE = { 1, 1, 1 }

-- A piece: its name, then
--   file          a texture of ours, or nil for plain white
--   tip           set for a tip: its width in bar heights
--   aspect        the picture's width / height; with offset (0 top, 1 bottom), the part shown
--   least, most   the smallest and largest share of the picture's height shown
--   top           instead of offset: exactly where in the picture the part starts
--   upside        shows the part upside down, so one picture can serve two layers
--   at            instead of aspect: where along the fill the middle of a band sits (0 to 1)
--   from          "lo" for the first color, else the second; toward and mix tint that color
--   peak          its brightest alpha at full strength
--   hit           lit by react only: dark until then
-- A loop: the layers it fades, in the order of the levels in each step, { seconds, level, ... }.
-- The first step starts from the last one's levels, so a loop has no jump; `start` overrides that.
-- `sheet` = { layer, rows, columns, frames } plays a flipbook over the loop's one step.
local MOTIONS = {
    -- Glowing cracks over slow heat.
    {
        key = "ember",
        label = "Ember",
        pieces = {
            { "heat", file = "smoke", aspect = 4, offset = 0.2, least = 0.3, from = "lo", mix = 0.15, peak = 0.35 },
            { "cracksA", file = "ridged-noise", aspect = 1, offset = 0.1, least = 0.3, mix = 0.35, peak = 0.5 },
            { "cracksB", file = "ridged-noise", aspect = 1, offset = 0.9, least = 0.3, mix = 0.35, peak = 0.5 },
            { "sparks", file = "spark-field", aspect = 4, offset = 1, least = 0.35, mix = 0.7, peak = 0.7 },
            { "hit", mix = 0.6, hit = { hurt = 0.35, heal = 0.6 } },
        },
        toward = WARM,
        loops = {
            { "cracksA", "cracksB", steps = { { 1.7, 1, 0.15 }, { 1.7, 0.15, 1 } } },
            { "heat", "sparks", steps = { { 1.1, 1, 0.2 }, { 1.5, 0.5, 1 }, { 1.3, 0.7, 0.1 } } },
        },
    },
    -- Frost hanging from the top edge, light passing through ice; a hit lights every vein.
    {
        key = "frost",
        label = "Frost",
        pieces = {
            { "rime", file = "rime", aspect = 8, offset = 0, least = 0.7, mix = 0.7, peak = 0.35 },
            { "veinsA", file = "ice-veins", aspect = 4, offset = 0, least = 0.3, mix = 0.4, peak = 0.4 },
            { "veinsB", file = "ice-veins", aspect = 4, offset = 1, least = 0.3, mix = 0.4, peak = 0.4 },
            { "front", file = "wave-edge", tip = 0.35, mix = 0.8, peak = 0.6 },
            {
                "hit",
                file = "ice-veins",
                aspect = 4,
                offset = 0.5,
                least = 0.3,
                mix = 0.9,
                hit = { hurt = 0.6, heal = 0.9 },
            },
        },
        toward = ICE,
        loops = {
            {
                "veinsA",
                "veinsB",
                "front",
                steps = { { 2.4, 1, 0, 0.6 }, { 0.8, 0.8, 0.1, 1 }, { 2.4, 0, 1, 0.6 }, { 0.8, 0.1, 0.8, 1 } },
            },
        },
    },
    -- Veils of power and a lens of light opening again and again; a ring rides the end.
    {
        key = "arcane",
        label = "Arcane",
        pieces = {
            {
                "veilA",
                file = "flow-noise-wide",
                aspect = 8,
                offset = 0,
                least = 0.4,
                from = "lo",
                mix = 0.2,
                peak = 0.4,
            },
            { "veilB", file = "flow-noise-wide", aspect = 8, offset = 1, least = 0.4, mix = 0.2, peak = 0.4 },
            { "bloom", file = "fx-bloom-sheet", mix = 0.45, peak = 0.6 },
            { "ring", file = "halo", tip = 1, mix = 0.4, peak = 0.55 },
            { "hit", file = "starburst", tip = 1.5, mix = 0.7, hit = { hurt = 0.7, heal = 1 } },
        },
        loops = {
            { "veilA", "veilB", "ring", steps = { { 2.2, 1, 0.1, 0.4 }, { 2.2, 0.1, 1, 1 } } },
            -- One step only: a second one would wait for the sheet to finish.
            { "bloom", start = { 1 }, steps = { { 2.6, 0 } }, smoothing = "IN", sheet = { "bloom", 4, 8, 24 } },
        },
    },
    -- Dark weather with a fork of lightning now and then. Two strikes in five seconds, so the
    -- flashes stay far below three a second (the usual limit for flashing light).
    {
        key = "storm",
        label = "Storm",
        pieces = {
            { "clouds", file = "smoke", aspect = 4, offset = 0.7, least = 0.35, from = "lo", mix = 0.1, peak = 0.4 },
            { "sky", mix = 0.5, peak = 0.16 },
            { "arcA", file = "forked-arc", aspect = 4, offset = 0.4, least = 0.6, mix = 0.7, peak = 0.9 },
            {
                "arcB",
                file = "forked-arc",
                aspect = 4,
                offset = 0.4,
                least = 0.6,
                upside = true,
                mix = 0.7,
                peak = 0.8,
            },
            {
                "hit",
                file = "forked-arc",
                aspect = 4,
                offset = 0.6,
                least = 0.6,
                mix = 0.9,
                hit = { hurt = 0.7, heal = 1 },
            },
        },
        loops = {
            { "clouds", steps = { { 2.3, 1 }, { 2.7, 0.4 } } },
            {
                "sky",
                "arcA",
                "arcB",
                smoothing = "OUT",
                steps = {
                    { 1.6, 0, 0, 0 },
                    { 0.08, 1, 1, 0 },
                    { 0.55, 0, 0, 0 },
                    { 2.1, 0, 0, 0 },
                    { 0.08, 0.8, 0, 1 },
                    { 0.6, 0, 0, 0 },
                },
            },
        },
    },
    -- Light through water, over Flow's rolling colors. Flow leaves room for three layers.
    {
        key = "caustics",
        label = "Caustics",
        flow = true,
        pieces = {
            { "netA", file = "light-net", aspect = 1, offset = 0, least = 0.3, mix = 0.6, peak = 0.5 },
            { "netB", file = "light-net", aspect = 1, offset = 1, least = 0.3, mix = 0.6, peak = 0.5 },
            {
                "hit",
                file = "light-net",
                aspect = 1,
                offset = 0.5,
                least = 0.4,
                mix = 0.9,
                hit = { hurt = 0.5, heal = 0.8 },
            },
        },
        loops = { { "netA", "netB", steps = { { 1.9, 1, 0.2 }, { 1.9, 0.2, 1 } } } },
    },
    -- Slanted stripes marching toward the end, a light streaking ahead of them.
    {
        key = "synthwave",
        label = "Synthwave",
        pieces = {
            -- The stripes repeat every half picture, so three windows a sixth apart make one march.
            {
                "stripesA",
                file = "stripes-wide",
                aspect = 1,
                top = 1 / 3,
                most = 0.5,
                from = "lo",
                mix = 0.1,
                peak = 0.45,
            },
            { "stripesB", file = "stripes-wide", aspect = 1, top = 1 / 6, most = 0.5, mix = 0.1, peak = 0.45 },
            { "stripesC", file = "stripes-wide", aspect = 1, top = 0, most = 0.5, mix = 0.35, peak = 0.45 },
            { "streak", file = "streak", tip = 4, mix = 0.5, peak = 0.9 },
            { "hit", mix = 0.4, hit = { hurt = 0.35, heal = 0.6 } },
        },
        loops = {
            {
                "stripesA",
                "stripesB",
                "stripesC",
                smoothing = "NONE",
                steps = { { 0.7, 1, 0, 0 }, { 0.7, 0, 1, 0 }, { 0.7, 0, 0, 1 } },
            },
            { "streak", steps = { { 0.9, 1 }, { 1.2, 0.35 } } },
        },
    },
    -- Three fields of stars taking turns, a four-point star on the end.
    {
        key = "starlight",
        label = "Starlight",
        pieces = {
            { "haze", file = "flow-noise", aspect = 8, offset = 0, least = 0.5, from = "lo", mix = 0.1, peak = 0.22 },
            { "starsA", file = "spark-field", aspect = 4, offset = 0, least = 0.3, mix = 0.8, peak = 0.85 },
            { "starsB", file = "spark-field", aspect = 4, offset = 0.5, least = 0.3, mix = 0.5, peak = 0.85 },
            {
                "starsC",
                file = "spark-field",
                aspect = 4,
                offset = 0,
                least = 0.3,
                upside = true,
                mix = 0.8,
                peak = 0.85,
            },
            { "star", file = "twinkle", tip = 1, mix = 0.8, peak = 1 },
            { "hit", file = "soft-radial", mix = 0.7, hit = { hurt = 0.4, heal = 0.7 } },
        },
        loops = {
            {
                "starsA",
                "starsB",
                "starsC",
                steps = { { 1.3, 1, 0.25, 0 }, { 1.3, 0, 1, 0.25 }, { 1.3, 0.25, 0, 1 } },
            },
            { "star", steps = { { 0.5, 1 }, { 0.9, 0.3 }, { 0.4, 0.7 }, { 1.4, 0.15 } } },
        },
    },
    -- One gloss passing along the fill, then a rest. The bands overlap, so four read as one moving.
    {
        key = "sheen",
        label = "Sheen",
        pieces = {
            { "bandA", file = "sheen-band", at = 0.08, mix = 0.7, peak = 0.5 },
            { "bandB", file = "sheen-band", at = 0.36, mix = 0.7, peak = 0.5 },
            { "bandC", file = "sheen-band", at = 0.64, mix = 0.7, peak = 0.5 },
            { "bandD", file = "sheen-band", at = 0.92, mix = 0.7, peak = 0.5 },
            { "tip", file = "glow-core", tip = 1, mix = 0.6, peak = 0.7 },
            { "hit", file = "sheen-band", at = 0.5, mix = 0.9, hit = { hurt = 0.5, heal = 0.8 } },
        },
        loops = {
            {
                "bandA",
                "bandB",
                "bandC",
                "bandD",
                "tip",
                smoothing = "NONE",
                steps = {
                    { 0.25, 1, 0, 0, 0, 0.2 },
                    { 0.25, 0, 1, 0, 0, 0.2 },
                    { 0.25, 0, 0, 1, 0, 0.3 },
                    { 0.25, 0, 0, 0, 1, 1 },
                    { 0.45, 0, 0, 0, 0, 0.6 },
                    { 2.2, 0, 0, 0, 0, 0.2 },
                },
            },
        },
    },
}

local function fade(m, group, layer, order, step, from, to, peak, smoothing)
    local anim = group:CreateAnimation("Alpha")
    anim:SetTarget(layer)
    anim:SetOrder(order)
    anim:SetDuration(step[1])
    anim:SetSmoothing(smoothing)
    -- The alphas wait for paint, which knows the strength.
    m.fades[#m.fades + 1] = { anim = anim, from = from * peak, to = to * peak }
end

local function addLoop(m, loop, peaks)
    local group = m:Loop()
    local steps = loop.steps
    local before = loop.start
    for order, step in ipairs(steps) do
        for i, name in ipairs(loop) do
            -- Levels start at the second place of a step; `start` has no seconds in front.
            local from = before and before[i] or steps[order > 1 and order - 1 or #steps][i + 1]
            fade(m, group, m.pieces[name], order, step, from, step[i + 1], peaks[name], loop.smoothing or "IN_OUT")
            m.moving[name] = true
        end
        before = nil
    end
    if loop.sheet then
        local book = group:CreateAnimation("FlipBook")
        book:SetTarget(m.pieces[loop.sheet[1]])
        book:SetOrder(1)
        book:SetDuration(steps[1][1])
        book:SetFlipBookRows(loop.sheet[2])
        book:SetFlipBookColumns(loop.sheet[3])
        book:SetFlipBookFrames(loop.sheet[4])
        -- 0 lets the game work the cell size out from the rows and columns.
        book:SetFlipBookFrameWidth(0)
        book:SetFlipBookFrameHeight(0)
    end
end

local function build(motion, m)
    m.pieces, m.moving, m.fades = {}, {}, {}
    m.strength = 0
    local peaks = {}
    for _, piece in ipairs(motion.pieces) do
        local name, file = piece[1], piece.file and ns.Texture(piece.file) or nil
        local layer
        if piece.tip then
            layer = m:Tip(piece.tip, file, "ADD")
        else
            layer = m:Layer(file, "ADD")
        end
        if piece.hit then
            layer:SetAlpha(0)
        end
        m.pieces[name], peaks[name] = layer, piece.peak
    end
    for _, loop in ipairs(motion.loops) do
        addLoop(m, loop, peaks)
    end
end

-- The part of the picture a layer shows. Everything runs toward the moving end, so a bar whose end
-- is on the left gets the same picture mirrored.
local function layout(motion, m)
    local width, height = m.width, m.height
    if not width or not height or width <= 0 or height <= 0 then
        return
    end
    for _, piece in ipairs(motion.pieces) do
        local left, right, top, bottom
        if piece.at then
            -- Outside the picture its clear edge goes on (the layer's texture is clamped).
            left, right, top, bottom = 0.5 - piece.at, 1.5 - piece.at, 0, 1
        elseif piece.aspect then
            local share = height / width * piece.aspect
            share = math.max(piece.least or 0, math.min(piece.most or 1, share))
            top = piece.top or piece.offset * (1 - share)
            left, right, bottom = 0, 1, top + share
        end
        if left then
            if m.left then
                left, right = right, left
            end
            if piece.upside then
                top, bottom = bottom, top
            end
            m.pieces[piece[1]]:SetTexCoord(left, right, top, bottom)
        end
    end
end

local function paint(motion, m, lo, hi, strength)
    m.strength = strength
    local toward = motion.toward or WHITE
    for _, piece in ipairs(motion.pieces) do
        local name = piece[1]
        local layer, color, mix = m.pieces[name], piece.from == "lo" and lo or hi, piece.mix or 0
        -- A new color may bring the alpha back to 1, so what the layer had is put back after it.
        local alpha = piece.hit and layer:GetAlpha() or piece.peak * strength
        layer:SetVertexColor(
            color[1] + (toward[1] - color[1]) * mix,
            color[2] + (toward[2] - color[2]) * mix,
            color[3] + (toward[3] - color[3]) * mix
        )
        -- The loops set the alpha of the layers they fade.
        if not m.moving[name] then
            layer:SetAlpha(alpha)
        end
    end
    for _, entry in ipairs(m.fades) do
        entry.anim:SetFromAlpha(entry.from * strength)
        entry.anim:SetToAlpha(entry.to * strength)
    end
end

-- Those that DaylightUI plays over Flow's rolling colors, as it saves their names. GradientLooks.lua asks:
-- they can cover a bar's gradient.
ns.flowMotions = {}

for _, motion in ipairs(MOTIONS) do
    ns.flowMotions["Lustre:" .. motion.key] = motion.flow
    local hit
    for _, piece in ipairs(motion.pieces) do
        hit = piece.hit or hit
    end
    ns.me.AddBarMotion(motion.key, {
        label = motion.label,
        flow = motion.flow,
        build = function(m)
            build(motion, m)
        end,
        layout = function(m)
            layout(motion, m)
        end,
        paint = function(m, lo, hi, strength)
            paint(motion, m, lo, hi, strength)
        end,
        react = function(m, heal, size)
            m:Flash(m.pieces.hit, (heal and hit.heal or hit.hurt) * size * m.strength)
        end,
    })
end
