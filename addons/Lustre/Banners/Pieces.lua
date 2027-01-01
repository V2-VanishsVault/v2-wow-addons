-- What the banner styles are drawn and moved with (docs/plan/lustre.md, "Banners and scenes", ADR-0142). A banner `o`
-- lies as it rests: every piece is at its place, and `rest` holds how strong it is. To come in, the game's own
-- animations bring each piece there from somewhere else; to go, they take it away. So nothing of ours runs in a frame,
-- and a banner without motion is the same banner with no animation played.
--
-- Three groups of animations: `into` (it comes), `away` (it goes) and `out` (it fades at once, whatever else runs).
-- What turns or glimmers for as long as it shows has a group of its own that repeats.
--
-- In the game the strength (alpha) of a texture and its colors are one: SetAlpha, or an Alpha animation, on a texture
-- with a gradient takes the gradient away, and the piece is gray. So a piece with a gradient (Kit.Silk) lies on a frame
-- of its own, and only that frame is made stronger or fainter. Kit.Across refuses any other piece.
local _, ns = ...
if not ns.me then
    return
end

local Tints = ns.Tints
local Kit = {}
ns.BannerKit = Kit

local QUICK = 0.18 -- seconds to fade when it has to go at once
local WORDS = 6 -- how many levels the words lie above the pieces: the frames of pieces with a gradient go between

--- name: a file of Textures/banners, or one of another folder with that before it: "banner-art/wing".
function Kit.File(name)
    return ns.Texture(string.find(name, "/", 1, true) and name or "banners/" .. name, "png")
end

--- A piece. rest = how strong it is once it is there. It is not pulled onto the pixel grid, because it moves.
function Kit.Piece(o, file, layer, level, rest, blend, on)
    local texture = (on or o.body):CreateTexture(nil, layer, nil, level)
    texture:SetTexture(Kit.File(file))
    texture:SetBlendMode(blend or "BLEND")
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    o.rest[texture] = rest or 1
    return texture
end

--- A piece that gets a gradient, on a frame of its own. over: how many frames above the banner's own pieces it lies.
function Kit.Silk(o, file, layer, level, rest, blend, over)
    local texture = Kit.Piece(o, file, layer, level, rest, blend, Kit.Sheet(o, over or 1))
    o.veil[texture] = texture:GetParent()
    return texture
end

--- An empty frame as large as the banner, so many levels above its own pieces.
function Kit.Sheet(o, over)
    local sheet = CreateFrame("Frame", nil, o.body)
    sheet:EnableMouse(false)
    sheet:SetAllPoints(o.body)
    sheet:SetFrameLevel(o.body:GetFrameLevel() + over)
    return sheet
end

--- What makes a piece stronger and fainter: the piece, or the frame it has for itself.
function Kit.Veil(o, piece)
    return o.veil[piece] or piece
end

--- At a place from the banner's middle, in its size.
function Kit.Lay(o, texture, w, h, x, y)
    texture:SetSize(w, h)
    texture:SetPoint("CENTER", o.body, "CENTER", x or 0, y or 0)
    return texture
end

--- A mask from one of our files. Outside the file it lets nothing through. on: the frame of the piece it is for.
function Kit.Mask(o, file, w, h, x, y, on)
    local mask = (on or o.body):CreateMaskTexture()
    mask:SetTexture(Kit.File(file), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetSize(w, h)
    mask:SetPoint("CENTER", o.body, "CENTER", x or 0, y or 0)
    return mask
end

-- ---------------------------------------------------------------------------------------------
-- Motion. Delays and times are for speed 1; Kit.Speed divides them.
-- ---------------------------------------------------------------------------------------------

local function newGroup(o, finalAlpha)
    local group = o.body:CreateAnimationGroup()
    group:SetToFinalAlpha(finalAlpha == true)
    return { group = group, list = {}, ends = 0 }
end

local function add(set, kind, target, delay, time, smoothing, order)
    local anim = set.group:CreateAnimation(kind)
    anim:SetTarget(target)
    anim:SetOrder(order or 2) -- the first order puts pieces off their place, in no time
    anim:SetSmoothing(smoothing or "OUT")
    set.list[#set.list + 1] = { anim = anim, delay = delay, time = time }
    set.ends = math.max(set.ends, delay + time)
    return anim
end

local function alpha(o, set, piece, from, to, delay, time, smoothing)
    local anim = add(set, "Alpha", Kit.Veil(o, piece), delay, time, smoothing or "IN_OUT")
    anim:SetFromAlpha(from)
    anim:SetToAlpha(to)
end

--- A piece appears.
function Kit.Appear(o, piece, delay, time)
    alpha(o, o.into, piece, 0, o.rest[piece], delay, time)
end

--- A light flares up and is gone again. Its rest is 0.
function Kit.Flash(o, piece, delay, up, down, strength)
    alpha(o, o.into, piece, 0, strength, delay, up, "OUT")
    alpha(o, o.into, piece, strength, 0, delay + up, down, "IN")
end

--- A piece comes from x, y away to its place.
function Kit.Slide(o, piece, x, y, delay, time, smoothing)
    add(o.into, "Translation", piece, 0, 0, nil, 1):SetOffset(x, y)
    add(o.into, "Translation", piece, delay, time, smoothing):SetOffset(-x, -y)
end

--- A light runs over from its place by x, and is back where it was, out of sight.
function Kit.Run(o, piece, x, delay, time)
    add(o.into, "Translation", piece, delay, time, "IN_OUT"):SetOffset(x, 0)
end

--- A piece grows, or shrinks, to its size. The point says from which side.
function Kit.Grow(o, piece, fromX, fromY, delay, time, smoothing, point)
    local anim = add(o.into, "Scale", piece, delay, time, smoothing)
    anim:SetScaleFrom(fromX, fromY)
    anim:SetScaleTo(1, 1)
    anim:SetOrigin(point or "CENTER", 0, 0)
end

--- As it goes: a piece is off by x, y in the end; it has another size; it is gone.
function Kit.Off(o, piece, x, y, delay, time, smoothing)
    add(o.away, "Translation", piece, delay, time, smoothing or "IN"):SetOffset(x, y)
end
function Kit.Swell(o, piece, to, delay, time)
    local anim = add(o.away, "Scale", piece, delay, time, "IN")
    anim:SetScaleFrom(1, 1)
    anim:SetScaleTo(to, to)
    anim:SetOrigin("CENTER", 0, 0)
end
function Kit.Vanish(o, piece, delay, time)
    alpha(o, o.away, piece, o.rest[piece], 0, delay, time)
end

--- Turns round once in so many seconds, for as long as it shows. Below 0: the other way.
function Kit.Spin(o, piece, seconds)
    local set = newGroup(o)
    set.group:SetLooping("REPEAT")
    add(set, "Rotation", piece, 0, math.abs(seconds), "NONE", 1):SetDegrees(seconds > 0 and -360 or 360)
    o.loops[#o.loops + 1] = set
end

--- Grows stronger and fainter for as long as it shows, once all is there.
function Kit.Glimmer(o, piece, low, seconds)
    local set = newGroup(o)
    set.group:SetLooping("BOUNCE")
    set.late = true
    local anim = add(set, "Alpha", Kit.Veil(o, piece), 0, seconds, "IN_OUT", 1)
    anim:SetFromAlpha(o.rest[piece])
    anim:SetToAlpha(low)
    o.loops[#o.loops + 1] = set
end

--- How long it takes to come and to go, in seconds, with the speed it has.
function Kit.Speed(o, speed)
    o.speed = speed
    local sets = { o.into, o.away }
    for _, set in ipairs(o.loops) do
        sets[#sets + 1] = set
    end
    for _, set in ipairs(sets) do
        for _, one in ipairs(set.list) do
            one.anim:SetStartDelay(one.delay / speed)
            one.anim:SetDuration(one.time / speed)
        end
    end
    o.comes, o.goes = o.into.ends / speed, o.away.ends / speed
end

local function setAll(o, by)
    for piece, rest in pairs(o.rest) do
        Kit.Veil(o, piece):SetAlpha(rest * by)
    end
end

--- Ends every animation. What it leaves on the screen is up to the caller.
function Kit.Halt(o)
    o.into.group:Stop()
    o.away.group:Stop()
    o.out:Stop()
    for _, set in ipairs(o.loops) do
        set.group:Stop()
    end
end

local function loop(o, late)
    for _, set in ipairs(o.loops) do
        if (set.late == true) == late then
            set.group:Play()
        end
    end
end

--- Shows it, coming in; or with moves = false, there at once and still. So it is too when the whole interface is
--- hidden (Alt-Z, a cutscene): no animation runs there, and it would stay out of sight once that is back.
function Kit.Enter(o, moves)
    Kit.Halt(o)
    o.leaving, o.moving = false, false
    o.body:SetAlpha(1)
    o.frame:Show()
    moves = moves and o.body:IsVisible()
    setAll(o, moves and 0 or 1)
    o.arrived, o.moving = not moves, moves == true
    if moves then
        loop(o, false)
        o.into.group:Play()
    end
end

function Kit.Hide(o)
    if o.frame:IsShown() then
        Kit.Halt(o)
        o.leaving = false
        o.frame:Hide()
    end
end

--- Takes it away: as its style does, or quick, or with moves = false at once.
function Kit.Leave(o, moves, quick)
    if o.leaving or not o.frame:IsShown() then
        return
    elseif not moves or not o.body:IsVisible() then
        return Kit.Hide(o)
    end
    o.leaving = true
    -- One that has not come in wholly yet only fades: its pieces are on their way.
    if quick or not o.arrived then
        o.out:Play()
    else
        for _, set in ipairs(o.loops) do
            if set.late then
                set.group:Stop()
            end
        end
        o.away.group:Play()
    end
end

--- A new, empty banner, hidden. A style puts its pieces on o.body and its words on o.words.
function Kit.New(parent, w, h)
    local frame = CreateFrame("Frame", nil, parent)
    frame:EnableMouse(false)
    frame:SetSize(w, h)
    frame:Hide()
    local body = CreateFrame("Frame", nil, frame)
    body:EnableMouse(false)
    body:SetAllPoints(frame)
    local words = CreateFrame("Frame", nil, body)
    words:EnableMouse(false)
    words:SetAllPoints(body)
    words:SetFrameLevel(body:GetFrameLevel() + WORDS)
    local o = { frame = frame, body = body, words = words, w = w, h = h, loops = {}, speed = 1 }
    o.rest, o.veil = { [words] = 1 }, {}
    o.into, o.away = newGroup(o, true), newGroup(o, true)
    o.out = body:CreateAnimationGroup()
    o.out:SetToFinalAlpha(true)
    local fade = o.out:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetDuration(QUICK)
    o.into.group:SetScript("OnFinished", function()
        ns.Try(function()
            o.arrived = true
            if not o.leaving then
                loop(o, true)
            end
        end)
    end)
    local function gone()
        ns.Try(Kit.Hide, o)
    end
    -- The whole interface is hidden, or the page it plays on: its animations would not go on from there. DaylightUI's
    -- banner is still up behind ours, so ours is there at rest when the interface is back, unless it was leaving.
    body:SetScript("OnHide", function()
        if o.moving and frame:IsShown() then
            ns.Try(function()
                if o.leaving then
                    return Kit.Hide(o)
                end
                Kit.Halt(o)
                setAll(o, 1)
                o.arrived = true
            end)
        end
    end)
    body:SetScript("OnShow", function()
        if o.moving and o.arrived and not o.leaving and frame:IsShown() then
            ns.Try(function()
                loop(o, false)
                loop(o, true)
            end)
        end
    end)
    o.away.group:SetScript("OnFinished", gone)
    o.out:SetScript("OnFinished", gone)
    return o
end

-- ---------------------------------------------------------------------------------------------
-- Colors
-- ---------------------------------------------------------------------------------------------

--- A color toward white (by above 0) or toward black (below).
function Kit.Shade(color, by)
    local to = by > 0 and 1 or 0
    by = math.abs(by)
    return { color[1] + (to - color[1]) * by, color[2] + (to - color[2]) * by, color[3] + (to - color[3]) * by }
end

local function light(color)
    return 0.299 * color[1] + 0.587 * color[2] + 0.114 * color[3]
end

--- The color as words can have it: light enough on a dark ground, dark enough on paper.
function Kit.Readable(color, onPaper)
    local bright = light(color)
    if onPaper then
        return bright > 0.26 and Kit.Shade(color, 0.26 / bright - 1) or color
    end
    return bright < 0.62 and Kit.Shade(color, (0.62 - bright) / (1 - bright)) or color
end

function Kit.At(stops, spot)
    return { Tints.At(stops, spot) }
end

--- One color. A color without a strength makes a texture solid in the game, so it keeps the one it has: a light that
--- waits for its moment would flare up when the player picks another color.
function Kit.Tint(texture, color)
    texture:SetVertexColor(color[1], color[2], color[3], texture:GetAlpha())
end

--- From left to right, on a piece made with Kit.Silk.
function Kit.Across(o, texture, left, right)
    assert(o.veil[texture], "a piece with a gradient needs a frame of its own")
    texture:SetGradient(
        "HORIZONTAL",
        CreateColor(left[1], left[2], left[3], 1),
        CreateColor(right[1], right[2], right[3], 1)
    )
end
