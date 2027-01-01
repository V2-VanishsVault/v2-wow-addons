-- Turning circles behind a portrait. CircleDesigns.lua holds the designs; each comes from a class. A player may
-- pick any of them (ADR-0119); other players get one of their own class. More designs come with a pack, Lustre Circles
-- (Packs.lua, ADR-0152). While a picked one is not there, the class's first in Lustre stands in, and the pick stays.
--
-- The game blends two colors per texture, so the colors are a stack of plain slices, one for each pair of
-- stops, and the art is a mask over them. The mask turns; the slices never do. So the colors hold still, the
-- lines turn through them, and there is no turning seam between two colors. A bright copy of a layer shares its
-- mask and has a second one, a soft wedge of light. A veil, a mask of smoke, is the third: three is the most a
-- texture takes. Without the veil's picture its layers are drawn whole, and fainter to make up for it.
--
-- "Two colors only" (circles.simple, or by itself when masks are missing) draws each layer as one turning
-- picture with a gradient of two colors, without any mask, so without a veil too.
--
-- All frames of a circle share one frame level, so only the sublevels order their pictures: -8 to -1 for the
-- eight layers, 0 up for the shimmer. The sparks have a level of their own, one above.
--
-- Off until picked: the player's class has no design, and no other portrait is asked for. Then there is no
-- painter, no listener and no frame. The same while the circles rest because another look has its turn
-- (PortraitLooks.lua). The client moves everything through AnimationGroups; Lua runs when a frame
-- is painted, and at the start and end of a spark. All frames are plain ones of ours, so nothing here needs to
-- wait for the end of a fight. An error switches the circles off (ns.circlesError).
--
-- Sizes and places are in portrait radii, angles in degrees clockwise from the top.
local _, ns = ...
if not ns.me then
    return
end

local API, me, Tints, Looks = ns.API, ns.me, ns.Tints, ns.PortraitLooks
local Circles = {
    ready = type(me.Paint) == "function" and type(API.Attach) == "function" and type(API.Parts) == "function" and type(
        API.MotionOn
    ) == "function",
}
ns.Circles = Circles

local WHITE = "Interface\\Buttons\\WHITE8X8"
local CLAMP = "CLAMPTOBLACKADDITIVE" -- clear beyond the edge, so a turning mask smears nothing
local NONE, OWN_COLORS = "none", "design"
local UNVEILED = 0.6 -- how strong a veiled layer is without its veil: what our veils let through, on average

---------------------------------------------------------------------------------------------------
-- What the page needs
---------------------------------------------------------------------------------------------------

--- Every design, those of a loaded pack last: { id, label, class, gradient = { name, stops }, ... }.
Circles.STYLES = ns.CircleDesigns
--- Our gradients of two colors: { key, name, stops, line }. The saved word is "circle:<key>".
Circles.GRADIENTS = ns.CircleGradients
--- The classes: id is the game's word, name is what we save under and show.
Circles.CLASSES = {
    { id = "WARRIOR", name = "Warrior" },
    { id = "PALADIN", name = "Paladin" },
    { id = "HUNTER", name = "Hunter" },
    { id = "ROGUE", name = "Rogue" },
    { id = "PRIEST", name = "Priest" },
    { id = "SHAMAN", name = "Shaman" },
    { id = "MAGE", name = "Mage" },
    { id = "WARLOCK", name = "Warlock" },
    { id = "DRUID", name = "Druid" },
}
local NAMES = {}
for _, class in ipairs(Circles.CLASSES) do
    NAMES[class.id] = class.name
end

--- The settings that hold for every class, with their defaults. Saved as "circles.<key>". By class there are
--- "circles.<Mage>.design" (an id or "none") and "circles.<Mage>.gradient" (a word, see Circles.Gradient).
Circles.DEFAULTS = {
    target = false,
    focus = false,
    party = false,
    raid = false,
    speed = 1,
    bright = 1,
    sparks = "few",
    simple = false,
    reverse = false, -- everything turns the other way
    width = "full", -- or "narrow": the same hole, the outer edge closer (ns.NarrowCircle)
    followTalents = false, -- the player's own circle is that of the talent tree with the most points
}
-- count = how many a circle has, rest = the least and most seconds between two flares of one, size = how much larger
-- than the design says. The designs' own sizes are for the rays; the bright middle is a fifth of that.
local SPARKS = {
    none = { count = 0, rest = { 1, 1 }, size = 1 },
    few = { count = 4, rest = { 2.5, 7 }, size = 1.4 },
    more = { count = 8, rest = { 0.6, 2.6 }, size = 1.7 },
    others = { count = 2, rest = { 3, 9 }, size = 1.4 }, -- on party and raid frames, for "few" and "more"
}

local function get(key)
    local value = ns.Get("circles." .. key)
    if value == nil then
        return Circles.DEFAULTS[key]
    end
    return value
end

-- A secret may not be compared, not even with nil, so issecretvalue comes first.
local function plain(v)
    return not issecretvalue(v) and v ~= nil
end

--- The class of the player's character ("MAGE"), or nil.
function Circles.OwnClass()
    local class = UnitClassBase("player")
    return plain(class) and NAMES[class] and class or nil
end

--- The designs of a class, in order. Empty when it has none yet.
function Circles.StylesFor(class)
    local out = {}
    for _, design in ipairs(Circles.STYLES) do
        if design.class == class then
            out[#out + 1] = design
        end
    end
    return out
end

--- Every design, by class: those of this class first. In a class, the talent trees in their order come before the rest.
function Circles.AllFor(class)
    local out, rank, count = {}, { [class or 0] = 0 }, 0
    for i, design in ipairs(Circles.STYLES) do
        if not rank[design.class] then
            count = count + 1
            rank[design.class] = count
        end
        out[i] = design
    end
    local place = {}
    for i, design in ipairs(out) do
        place[design] = rank[design.class] * 10000 + (design.tree or 9) * 1000 + i
    end
    table.sort(out, function(a, b)
        return place[a] < place[b]
    end)
    return out
end

--- What we save and show a class under: "Mage" for "MAGE".
function Circles.ClassName(class)
    return NAMES[class]
end

-- The word saved for a class's design, or "none".
local function pickedId(class)
    local id = NAMES[class] and get(NAMES[class] .. ".design")
    return type(id) == "string" and id or NONE
end

local function byId(id)
    for _, design in ipairs(Circles.STYLES) do
        if design.id == id then
            return design
        end
    end
end

-- The design picked for a class, of whatever class it is itself, and whether another one stands in for it. nil for
-- none.
local function pickedStyle(class)
    local id = pickedId(class)
    if id == NONE then
        return nil
    end
    local design = byId(id)
    if design then
        return design, false
    end
    return Circles.StylesFor(class)[1], true
end

-- The design another player of a class gets: the picked one when it is of that class, else its first. Their talents
-- count for nothing: the game tells us only our own.
local function othersStyle(class)
    local design = pickedStyle(class)
    if design and design.class == class then
        return design
    end
    return Circles.StylesFor(class)[1]
end

-- The player's own tree: read in refresh, so that painting a frame asks the game nothing. place is nil without one,
-- and why then says why (TalentTree.Own).
local ownTree = {}

local function treeStyle(class, tree)
    for _, design in ipairs(Circles.STYLES) do
        if design.class == class and design.tree == tree then
            return design
        end
    end
end

--- Whether "Follow my talents" is on, and what it found: the place of the tree, 1 to 3, or nil and why, as from
--- TalentTree.Own.
function Circles.Following()
    return get("followTalents") == true, ownTree.place, ownTree.why
end

--- The design on the player's own portrait: the picked one, or with "Follow my talents" that of the talent tree with
--- the most points. The second answer is true when it is the tree's. Picking none is off, whatever the talents.
function Circles.OwnStyle(class)
    local design = pickedStyle(class)
    if design and get("followTalents") == true and ownTree.place then
        local tree = treeStyle(class, ownTree.place)
        if tree then
            return tree, true
        end
    end
    return design, false
end

--- What should be on the player's own portrait but is not there: a design's id. nil when all is. The second answer is
--- true when it is the talents' and not the player's pick.
function Circles.Missing(class)
    local design, standsIn = pickedStyle(class)
    if design and get("followTalents") == true and ownTree.place then
        if treeStyle(class, ownTree.place) then
            return nil
        end
        local one = ns.Packs.ForTree("circles", class, ownTree.place)
        if one then
            return one.id, true
        end
    end
    return standsIn and pickedId(class) or nil, false
end

-- A design as wide as the player wants it.
local narrow = setmetatable({}, { __mode = "k" })
local function version(design)
    if get("width") ~= "narrow" then
        return design
    end
    narrow[design] = narrow[design] or ns.NarrowCircle(design)
    return narrow[design]
end

--- The id of the design picked for a class, or "none". It may be one that is not there (Circles.Missing).
function Circles.Picked(class)
    return pickedId(class)
end

--- Saves the design of a class: an id or "none".
function Circles.Pick(class, id)
    return NAMES[class] ~= nil and ns.Set("circles." .. NAMES[class] .. ".design", id)
end

--- The saved word for the colors of a class. "design" = the design's own.
function Circles.GradientWord(class)
    return NAMES[class] and get(NAMES[class] .. ".gradient") or OWN_COLORS
end

-- The first tree's circle of a mage is blue like the third's: while it stands for the tree it is violet.
local TREE_WORDS = { astral = "circle:violet" }

local function treeWord(word, design, follows)
    local base, inverted = Tints.Split(word)
    if follows and base == OWN_COLORS and TREE_WORDS[design.id] then
        return TREE_WORDS[design.id] .. (inverted and ":invert" or "")
    end
    return word
end

--- The word for the colors on the player's own portrait. Colors the player picked win over those of a tree.
function Circles.OwnWord(class)
    return treeWord(Circles.GradientWord(class), Circles.OwnStyle(class))
end

--- What the player's own portrait would show with this pick and these colors: the design and the word, or nil for none.
--- The third is true while a pack would have another one.
--- For a picture of a look that is not in use: "Follow my talents" and a pack that is not there count as on the frame.
function Circles.Would(id, word)
    local class = Circles.OwnClass()
    if not class or id == nil or id == NONE then
        return nil
    end
    local design, follows = byId(id), false
    local missing = design == nil
    design = design or Circles.StylesFor(class)[1]
    if design and get("followTalents") == true and ns.TalentTree.Available() then
        local place = ownTree.place
        if not place then -- not read while no circle shows
            local ok, tree = ns.Try(ns.TalentTree.Own, class)
            place = ok and tree or nil
        end
        local tree = place and treeStyle(class, place)
        if tree then
            design, follows, missing = tree, true, false
        elseif place and ns.Packs.ForTree("circles", class, place) then
            missing = true
        end
    end
    return design, design and treeWord(word, design, follows), missing
end

--- Saves the colors of a class: "design", "circle:<key>" or one of the words of Tints.lua.
function Circles.PickGradient(class, word)
    return NAMES[class] ~= nil and ns.Set("circles." .. NAMES[class] .. ".gradient", word)
end

--- The gradient a word stands for, the first color on top: { name, stops, line or nil }. An unknown word gives
--- the design's own. A word may end in ":invert" (Tints.lua), also "design:invert". A list of colors stands for itself.
function Circles.Gradient(word, design)
    if type(word) == "table" then
        return { name = "", stops = #word > 1 and word or { word[1], word[1] } }
    end
    local base, inverted = Tints.Split(word)
    if inverted then
        local gradient = Circles.Gradient(base, design)
        return {
            name = gradient.name .. ", inverted",
            stops = Tints.Reversed(gradient.stops),
            line = gradient.line and Tints.Reversed(gradient.line),
        }
    end
    local key = type(word) == "string" and string.match(word, "^circle:(.+)$")
    for _, gradient in ipairs(key and Circles.GRADIENTS or {}) do
        if gradient.key == key then
            return gradient
        end
    end
    local stops = not key and Tints.Stops(word)
    if stops then
        return { name = Tints.Label(word), stops = #stops > 1 and stops or { stops[1], stops[1] } }
    end
    return design.gradient
end

---------------------------------------------------------------------------------------------------
-- Colors
---------------------------------------------------------------------------------------------------

local function mix(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end
local ONE = { 1, 1, 1 }

-- The pale, glowing line for a stop: as bright as its hue goes, then part of the way to white.
local function lift(c)
    local most = math.max(c[1], c[2], c[3], 0.001)
    return mix({ c[1] / most, c[2] / most, c[3] / most }, ONE, 0.3)
end

-- What each kind of layer does with a stop's line and glow color.
local KINDS = {
    glow = function(_, glow)
        return glow
    end,
    line = function(line)
        return line
    end,
    orbit = function(line, glow)
        return mix(line, glow, 0.35)
    end,
    bloom = function(line, glow)
        return mix(glow, line, 0.15)
    end,
    warm = function(line, glow)
        return mix(glow, line, 0.6)
    end,
    hot = function(line)
        return mix(line, ONE, 0.5)
    end,
}

--- A gradient's colors for every kind of layer, top first: { glow = { {r,g,b}, ... }, line = ... }.
function Circles.Colors(gradient)
    local out = {}
    for kind, make in pairs(KINDS) do
        out[kind] = {}
        for i, stop in ipairs(gradient.stops) do
            out[kind][i] = make(gradient.line and gradient.line[i] or lift(stop), stop)
        end
    end
    return out
end

--- Where the stops lie, from 0 at the canvas's top to 1. A circle is narrow at its top and bottom, so evenly
--- spread stops would leave the first and last color only the tips. The ones between are drawn to the middle.
function Circles.Edges(count)
    local edges = { 0 }
    for i = 2, count - 1 do
        edges[i] = 0.5 + 0.62 * ((i - 1) / (count - 1) - 0.5)
    end
    edges[count] = 1
    return edges
end

--- The color at height t (0 = top) of a list from Circles.Colors.
function Circles.At(colors, t)
    local edges = Circles.Edges(#colors)
    for i = 1, #colors - 1 do
        if t <= edges[i + 1] or i == #colors - 1 then
            local part = (t - edges[i]) / (edges[i + 1] - edges[i])
            return mix(colors[i], colors[i + 1], math.min(1, math.max(0, part)))
        end
    end
end

--- The two stops that stand for the whole gradient in the two-color look: the ones farthest apart. The two
--- ends would not do, because some of our gradients start and end in the same color.
function Circles.TwoOf(stops)
    local first, last, most = 1, #stops, -1
    for i = 1, #stops - 1 do
        for j = i + 1, #stops do
            local far = 0
            for k = 1, 3 do
                far = far + (stops[i][k] - stops[j][k]) ^ 2
            end
            if far > most + 1e-9 then
                first, last, most = i, j, far
            end
        end
    end
    return first, last
end

---------------------------------------------------------------------------------------------------
-- Building one design on one frame
---------------------------------------------------------------------------------------------------

local function picture(design, art)
    if design.folder then -- a pack's
        return design.folder .. design.id .. "-" .. art .. ".png"
    end
    return (string.gsub(ns.Texture("circles/" .. design.id .. "-" .. art), "/", "\\"))
end

-- The wedge, a veil or the spark: a narrow version has no such pictures of its own.
local function shared(design, art)
    return picture(design.full or design, art)
end

local function paintGradient(texture, bottom, top, alpha)
    texture:SetGradient(
        "VERTICAL",
        CreateColor(bottom[1], bottom[2], bottom[3], alpha),
        CreateColor(top[1], top[2], top[3], alpha)
    )
end

-- Snapping a turning picture to pixels makes it jitter. The slices keep it: they do not turn, and it puts
-- the shared edge of two slices on the same pixel.
local function free(region)
    region:SetSnapToPixelGrid(false)
    region:SetTexelSnappingBias(0)
end

local function animate(group, target, kind, seconds, smoothing)
    local anim = group:CreateAnimation(kind)
    if anim:SetTarget(target) == false then
        return nil
    end
    anim:SetDuration(seconds)
    anim:SetSmoothing(smoothing)
    return anim
end

local function loop(owner, how)
    local group = owner:CreateAnimationGroup()
    group:SetLooping(how)
    return group
end

-- Positive degrees turn counter-clockwise in the game, so clockwise is minus. way = -1 turns it all round.
local function turnWay(set, way)
    if set.way ~= way then
        set.way = way
        for _, one in ipairs(set.spins) do
            one.anim:SetDegrees(one.seconds * way > 0 and -360 or 360)
        end
    end
end

local function spin(set, group, target, seconds)
    local anim = animate(group, target, "Rotation", math.abs(seconds), "NONE")
    if not anim then
        return false
    end
    anim:SetOrigin("CENTER", 0, 0)
    set.spins[#set.spins + 1] = { anim = anim, seconds = seconds }
    return true
end

local function breathe(set, target, from, seconds)
    local group = loop(target, "BOUNCE")
    local anim = animate(group, target, "Alpha", seconds, "IN_OUT")
    if anim then
        anim:SetFromAlpha(from)
        anim:SetToAlpha(1)
        set.loops[#set.loops + 1] = group
    end
    return anim
end

local function child(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)
    frame:EnableMouse(false)
    return frame
end

-- The veil a layer asks for: its own, or the design's.
local function veilOf(design, spec)
    if type(spec.veil) == "table" then
        return spec.veil
    end
    return spec.veil and design.veil or nil
end

-- A veil's mask, or false when its picture does not load. It turns with the group of a turn that takes as long, so
-- the two never drift apart.
local function buildVeil(set, veil)
    local mask = set.frame:CreateMaskTexture()
    mask:SetPoint("CENTER", set.frame, "CENTER", 0, 0)
    if mask:SetTexture(shared(set.design, veil[1]), CLAMP, CLAMP) == false then
        mask:Hide()
        return false
    end
    free(mask)
    local name = "veil " .. veil[3]
    for turn, seconds in pairs(set.design.turn) do
        if seconds == veil[3] then
            name = turn
        end
    end
    set.turns[name] = set.turns[name] or loop(set.frame, "REPEAT")
    return spin(set, set.turns[name], mask, veil[3]) and mask
end

-- A set is one design on one frame: made once, then only shown, colored and sized. Returns nil when the
-- game refuses a mask or an animation, and the caller takes the two-color look.
local function build(root, design, simple)
    if not simple and not root.CreateMaskTexture then
        return nil
    end
    local set = {
        design = design,
        simple = simple,
        frame = child(root),
        loops = {}, -- groups that always run at the same speed
        turns = {}, -- groups that follow the player's turning speed
        spins = {}, -- everything that turns: { anim, seconds }
        layers = {},
        shimmer = {},
        veils = {}, -- by the design's veil table: a mask, or false
    }
    set.glow = child(set.frame) -- the breathing layer has a frame of its own: a gradient's alpha is taken
    set.shine = child(set.frame)

    local ok = true
    local function turn(name, region)
        if not design.turn[name] then
            return
        end
        set.turns[name] = set.turns[name] or loop(set.frame, "REPEAT")
        ok = spin(set, set.turns[name], region, design.turn[name]) and ok
    end

    local function layer(parent, i, over)
        local texture = parent:CreateTexture(nil, "BACKGROUND", nil, i)
        texture:SetBlendMode(over and "BLEND" or "ADD")
        return texture
    end

    for i, spec in ipairs(design.layers) do
        local parent = i == 1 and set.glow or set.frame
        local part = { spec = spec, parent = parent, slices = {} }
        set.layers[i] = part
        if simple then
            part.picture = layer(parent, i - 9, spec.over)
            part.picture:SetAllPoints(set.frame)
            free(part.picture)
            turn(spec[2], part.picture)
        else
            part.mask = set.frame:CreateMaskTexture()
            part.mask:SetAllPoints(set.frame)
            free(part.mask)
            turn(spec[2], part.mask)
            local veil = veilOf(design, spec)
            if veil then
                if set.veils[veil] == nil then
                    set.veils[veil] = buildVeil(set, veil)
                end
                part.veil = set.veils[veil] or nil
            end
        end
    end

    if not simple then
        set.wedge = set.frame:CreateMaskTexture()
        set.wedge:SetPoint("CENTER", set.frame, "CENTER", 0, 0)
        ok = set.wedge:SetTexture(shared(design, design.wedge[1]), CLAMP, CLAMP) ~= false and ok
        free(set.wedge)
        local group = loop(set.frame, "REPEAT")
        ok = spin(set, group, set.wedge, design.wedge[3]) and ok
        set.loops[#set.loops + 1] = group
    end
    for i, spec in ipairs(design.shimmer) do
        local part = { spec = spec, of = set.layers[spec[1]], parent = set.shine, slices = {} }
        set.shimmer[i] = part
        if simple then
            part.picture = layer(set.shine, i - 1)
            part.picture:SetAllPoints(set.frame)
            free(part.picture)
            turn(part.of.spec[2], part.picture)
        end
    end

    set.breath = breathe(set, set.glow, 1, design.breathe[2] / 2) -- dress says how deep
    if simple then -- no wedge without masks: the bright copies swell and fade instead
        breathe(set, set.shine, 0, math.abs(design.wedge[3]) / 2)
    end
    if not ok then
        set.frame:Hide()
        return nil
    end
    turnWay(set, 1)
    return set
end

-- One slice for each pair of stops, made when first needed and kept. The veil goes on last: a client that
-- takes fewer masks then loses only that.
local function slice(set, part, k, sublevel, over)
    local texture = part.slices[k]
    if not texture then
        texture = part.parent:CreateTexture(nil, "BACKGROUND", nil, sublevel)
        texture:SetTexture(WHITE)
        texture:SetBlendMode(over and "BLEND" or "ADD")
        local of = part.of or part
        texture:AddMaskTexture(of.mask)
        if part.of then
            texture:AddMaskTexture(set.wedge)
        end
        if of.veil then
            texture:AddMaskTexture(of.veil)
        end
        part.slices[k] = texture
    end
    return texture
end

local function hideSlices(part, from)
    for k = from, #part.slices do
        part.slices[k]:Hide()
    end
end

-- Colors, sizes and art. Nothing here restarts an animation. Returns false when a picture is missing.
local function dress(set, cut, size, colors)
    local design, ok = set.design, true
    local count = #colors.line
    local edges = Circles.Edges(count)
    local function color(part, kind, alpha, sublevel, over)
        if set.simple then
            part.picture:SetShown(alpha > 0)
            paintGradient(part.picture, colors[kind][2], colors[kind][1], alpha)
            return
        end
        local used = alpha > 0 and count - 1 or 0
        for k = 1, used do
            local texture = slice(set, part, k, sublevel, over)
            texture:ClearAllPoints()
            texture:SetPoint("TOPLEFT", set.frame, "TOPLEFT", 0, -edges[k] * size)
            texture:SetPoint("BOTTOMRIGHT", set.frame, "TOPRIGHT", 0, -edges[k + 1] * size)
            paintGradient(texture, colors[kind][k + 1], colors[kind][k], alpha)
            texture:Show()
        end
        hideSlices(part, used + 1)
    end
    -- A turning picture that is set again would load again, so only another picture is.
    local function art(part, spec, region, wrap)
        local name = spec[1][math.min(cut, #spec[1])]
        if part.art ~= name then
            part.art = name
            ok = region:SetTexture(picture(design, name), wrap, wrap) ~= false and ok
        end
    end

    for i, part in ipairs(set.layers) do
        local spec = part.spec
        local alpha = cut >= 3 and spec.small or spec[4]
        part.shown = alpha > 0
        if i == 1 and part.shown then
            local strong = alpha + design.breathe[1]
            local low = (strong - 2 * design.breathe[1]) / strong
            if set.breath and set.low ~= low then
                set.low = low
                set.breath:SetFromAlpha(low)
            end
            alpha = strong
        end
        part.strength = veilOf(design, spec) and not part.veil and UNVEILED or 1
        art(part, spec, part.picture or part.mask, part.mask and CLAMP or nil)
        color(part, spec[3], alpha * part.strength, i - 9, spec.over)
    end
    for i, part in ipairs(set.shimmer) do
        if set.simple then
            art(part, part.of.spec, part.picture)
        end
        -- A layer that is left out when small takes its bright copy along.
        color(part, part.spec[2], part.of.shown and part.spec[3] * part.of.strength or 0, i - 1)
    end
    if set.wedge then
        set.wedge:SetSize(size * design.wedge[2], size * design.wedge[2])
    end
    for veil, mask in pairs(set.veils) do
        if mask then
            mask:SetSize(size * veil[2], size * veil[2])
        end
    end
    return ok
end

---------------------------------------------------------------------------------------------------
-- Sparks: one pool for every circle
---------------------------------------------------------------------------------------------------

-- Each spark is a small frame of its own. A timer shows it, in full, and hides it again; the animations only soften
-- that. So a spark is seen even where an animation does nothing (ADR-0148).
local UP, HOLD, FLARE = 0.15, 0.4, 1.2 -- seconds: brightening, then staying; and the whole flare
local LEAST = 14 -- a spark is never smaller than this, in the frame's units
local GAP = 0.55 -- between the starts of any two flares of one queue, so never three in a second
local NEVER = -100

local pool, booked = {}, {} -- free sparks; and those in use, each with .at, the start of its flare
local guard

-- The first moment from `when` on with no other flare's start within GAP. Party and raid frames have a queue of
-- their own, or forty of them would leave no room for the player's.
local function freeTime(spark, when)
    local moved = true
    while moved do
        moved = false
        for _, other in ipairs(booked) do
            if other ~= spark and other.ring.crowd == spark.ring.crowd and math.abs(other.at - when) < GAP then
                -- By a varied amount: a fixed one lines the flares up into a steady tick.
                when, moved = other.at + GAP + 0.001 + math.random() * 0.3, true
            end
        end
    end
    return when
end

local function point(angle, distance)
    local rad = math.rad(angle)
    return math.sin(rad) * distance, math.cos(rad) * distance
end

local function after(spark, seconds, fn)
    spark.timer = C_Timer.NewTimer(seconds, spark[fn])
end

-- Books the next flare.
local function nextFlare(spark, first)
    local r = spark.ring
    if not (r and r.running) then
        return
    end
    local low, high = r.sparkKind.rest[1], r.sparkKind.rest[2]
    local now = GetTime()
    spark.at = freeTime(spark, now + (first and 0.3 + math.random() or low + math.random() * (high - low)))
    after(spark, spark.at - now, "flare")
end

-- The flare: where, how large, and which color of the gradient lies there.
local function flare(spark)
    local r = spark.ring
    if not (r and r.running) then
        return
    end
    local design = r.set.design
    local n
    repeat
        n = math.random(#design.places)
        local taken = false
        for _, other in ipairs(r.sparks) do
            taken = taken or other.place == n -- its own last place counts too
        end
    until not taken
    spark.place = n

    -- The turning is known, so the spark is put where its glyph is now and moves along with it.
    local place, R = design.places[n], r.R
    local turned = r.way * r.speed * 360 / design.turn[place[1]] -- degrees a second
    local from = place[2] + (GetTime() - r.startedAt) * turned
    local x0, y0 = point(from, place[3])
    local x1, y1 = point(from + FLARE * turned, place[3] + math.random() * 0.08)
    y1 = y1 + (design.spark.rise or 0)
    local size = 2 * R * (design.spark[2] + (design.spark[3] - design.spark[2]) * math.random()) * r.sparkKind.size
    size = math.max(LEAST, size)
    local height = 0.5 - y0 / design.size
    local glow, line = Circles.At(r.colors.glow, height), mix(Circles.At(r.colors.line, height), ONE, 0.65)
    for _, part in ipairs(spark.parts) do
        local color = part.wide and glow or line
        part.texture:SetSize(size * (part.wide or 1), size * (part.wide or 1))
        part.texture:SetVertexColor(color[1], color[2], color[3], 1)
    end
    spark.frame:SetSize(size, size)
    spark.frame:ClearAllPoints()
    spark.frame:SetPoint("CENTER", r.root, "CENTER", x0 * R, y0 * R)
    spark.move:SetOffset((x1 - x0) * R, (y1 - y0) * R)
    spark.frame:SetAlpha(1) -- the last flare ended at 0
    spark.frame:Show()
    spark.group:Play()
    after(spark, FLARE, "fade")
end

local function fade(spark)
    spark.group:Stop()
    spark.frame:Hide()
    nextFlare(spark)
end

local function newSpark()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:EnableMouse(false)
    frame:Hide()
    local spark = { frame = frame, parts = {}, at = NEVER }
    for i, wide in ipairs({ 1.5, false }) do -- a colored one, and a nearly white one on it
        local texture = frame:CreateTexture(nil, "OVERLAY", nil, i)
        texture:SetBlendMode("ADD")
        texture:SetPoint("CENTER", frame, "CENTER", 0, 0)
        free(texture)
        spark.parts[i] = { texture = texture, wide = wide or nil }
    end
    -- All of them move the frame that owns the group, so none needs a target.
    local group = frame:CreateAnimationGroup()
    group:SetToFinalAlpha(true) -- else it would shine once more before the timer hides it
    local function anim(kind, seconds, smoothing)
        local one = group:CreateAnimation(kind)
        one:SetDuration(seconds)
        one:SetSmoothing(smoothing)
        return one
    end
    local up = anim("Alpha", UP, "OUT")
    up:SetFromAlpha(0)
    up:SetToAlpha(1)
    local down = anim("Alpha", FLARE - UP - HOLD, "IN")
    down:SetStartDelay(UP + HOLD)
    down:SetFromAlpha(1)
    down:SetToAlpha(0)
    local grow = anim("Scale", UP + HOLD, "OUT")
    grow:SetScaleFrom(0.5, 0.5)
    grow:SetScaleTo(1, 1)
    grow:SetOrigin("CENTER", 0, 0)
    spark.move = anim("Translation", FLARE, "NONE")
    spark.group = group
    spark.flare = guard(function()
        flare(spark)
    end)
    spark.fade = guard(function()
        fade(spark)
    end)
    return spark
end

local function takeSpark(r)
    local spark = table.remove(pool) or newSpark()
    spark.ring, spark.place = r, nil
    spark.frame:SetParent(r.root)
    spark.frame:SetFrameLevel(r.level + 1)
    local file = shared(r.set.design, r.set.design.spark[1])
    for _, part in ipairs(spark.parts) do
        if part.texture:SetTexture(file) == false then
            ns.Report("the circle's spark does not load: " .. file)
        end
    end
    booked[#booked + 1] = spark
    r.sparks[#r.sparks + 1] = spark
    return spark
end

local function dropSparks(r)
    for i = #r.sparks, 1, -1 do
        local spark = r.sparks[i]
        r.sparks[i] = nil
        spark.at = NEVER
        if spark.timer then
            spark.timer:Cancel()
            spark.timer = nil
        end
        spark.group:Stop()
        spark.frame:Hide()
        for k = #booked, 1, -1 do
            if booked[k] == spark then
                table.remove(booked, k)
            end
        end
        spark.ring = nil
        pool[#pool + 1] = spark
    end
end

---------------------------------------------------------------------------------------------------
-- Running
---------------------------------------------------------------------------------------------------

local rings = setmetatable({}, { __mode = "k" }) -- DaylightUI's frame, or a picture on the page -> ring
Circles.rings, Circles.pool, Circles.booked = rings, pool, booked -- for the specs

local function rest(r)
    r.running = false
    if r.set then
        for _, group in ipairs(r.set.loops) do
            group:Stop()
        end
        for _, group in pairs(r.set.turns) do
            group:Stop()
        end
        r.set.shine:Hide()
    end
    dropSparks(r)
end

-- Starts what should move, or stops it all. With motion off the circle stays, still and in full color.
local function run(r)
    local visible = r.root:IsVisible()
    if not (r.set and API.MotionOn() and plain(visible) and visible) then
        rest(r)
        return
    end
    if r.running then
        return
    end
    r.running, r.startedAt = true, GetTime()
    r.set.shine:Show()
    for _, group in ipairs(r.set.loops) do
        group:Play()
    end
    for _, group in pairs(r.set.turns) do
        group:SetAnimationSpeedMultiplier(r.speed)
        group:Play()
    end
    for _ = 1, r.sparkKind.count do
        nextFlare(takeSpark(r), true)
    end
end

local function newRing()
    local root = CreateFrame("Frame", nil, UIParent)
    root:EnableMouse(false)
    root:Hide()
    local r = { root = root, sets = {}, sparks = {}, level = 0 }
    root:SetScript(
        "OnShow",
        guard(function()
            run(r)
        end)
    )
    root:SetScript(
        "OnHide",
        guard(function()
            rest(r)
        end)
    )
    return r
end

--- 1 = large, 2 = middle, 3 = small, 4 = tiny, by the circle's width in screen pixels. The game may make no
--- smaller copies of a picture, and then a fine line drawn at half its size or less breaks up while it turns. So
--- the tiny cut is 128 pixels wide, with heavier lines.
function Circles.CutFor(root, size)
    local scale = root:GetEffectiveScale()
    local _, screen = GetPhysicalScreenSize()
    if not (plain(scale) and plain(screen)) then
        return 2
    end
    local pixels = size * scale * screen / 768
    return pixels > 290 and 1 or pixels > 165 and 2 or pixels > 128 and 3 or 4
end

-- The set of a design, in the full look if the game can, else in the two-color look. nil when neither works.
local function setOf(r, design, simple)
    for _, plainer in ipairs(simple and { true } or { false, true }) do
        local key = design.id .. (plainer and "-simple" or "")
        if r.sets[key] == nil then
            r.sets[key] = build(r.root, design, plainer) or false
        end
        if r.sets[key] then
            return r.sets[key]
        end
    end
end

-- Draws a ring whose root has its parent and place. look = { design, gradient, speed, bright, sparks (one of
-- SPARKS), simple, reverse, crowd = true for party and raid }, R = the portrait's radius.
local function show(r, look, R, level, alpha)
    local root, design = r.root, look.design
    local size = R * design.size
    root:SetSize(size, size)

    local set = setOf(r, design, look.simple)
    if not set then
        root:Hide()
        return
    end
    -- What the turning and the sparks depend on. A new color alone restarts nothing.
    -- The radius only roughly: it must not start everything again when the portrait's width comes back a hair other.
    local way, kind = look.reverse and -1 or 1, look.sparks
    local motion = table.concat({ design.id, tostring(set.simple), look.speed, way, kind.count }, "/")
        .. string.format("/%.1f", R)
    if r.set ~= set or r.motion ~= motion then
        rest(r)
        if r.set and r.set ~= set then
            r.set.frame:Hide()
        end
    end
    r.set, r.motion, r.R, r.speed, r.way = set, motion, R, look.speed, way
    r.sparkKind, r.crowd = kind, look.crowd == true
    turnWay(set, way)

    -- By the full version's width, so that a narrow circle leaves out no more of the design.
    local cut = Circles.CutFor(root, R * (design.full or design).size)
    if r.gradient ~= look.gradient or r.dressed ~= set or r.cut ~= cut or r.size ~= size then
        local gradient = look.gradient
        if set.simple then
            local a, b = Circles.TwoOf(gradient.stops)
            local line = gradient.line
            gradient = { stops = { gradient.stops[a], gradient.stops[b] }, line = line and { line[a], line[b] } }
        end
        r.gradient, r.dressed, r.cut, r.size = look.gradient, set, cut, size
        r.colors = Circles.Colors(gradient)
        if not dress(set, cut, size, r.colors) and not set.simple then
            r.sets[design.id] = false -- a picture did not load as a mask: the two-color look from now on
            show(r, look, R, level, alpha)
            return
        end
    end

    r.level = plain(level) and math.max(0, level) or 0
    for _, frame in ipairs({ root, set.frame, set.glow, set.shine }) do
        frame:SetFrameLevel(r.level)
    end
    for _, spark in ipairs(r.sparks) do
        spark.frame:SetFrameLevel(r.level + 1)
    end
    set.frame:Show()
    root:SetAlpha(look.bright * alpha)
    root:Show()
    run(r) -- also when it was shown already: OnShow does not fire then
end

-- Draws, changes or hides the circle of one of DaylightUI's frames. look = nil for none.
local function apply(frame, isPreview, look)
    local r = rings[frame]
    local parts = look and API.Parts(frame)
    local portrait = parts and parts.portrait
    local width, height, shown
    if portrait then
        width, height, shown = portrait:GetWidth(), portrait:GetHeight(), portrait:IsShown()
    end
    local parent, own
    if plain(shown) and shown and plain(width) and plain(height) and width > 0 then
        -- A portrait on its own sits in a holder of DaylightUI's, with its own scale and fade.
        parent = portrait:GetParent()
        own = parent ~= frame
        parent = own and parent or API.Attach(frame)
    end
    if not parent then
        if r then
            r.root:Hide()
        end
        return
    end
    if not r then
        r = newRing()
        rings[frame] = r
    end
    if r.root:GetParent() ~= parent then
        r.root:SetParent(parent)
    end
    r.root:ClearAllPoints()
    r.root:SetPoint("CENTER", portrait, "CENTER", 0, 0)

    local level = 0 -- below the unit frame's bars and shell
    if own then
        level = portrait:GetFrameLevel() - 1
    elseif isPreview then
        level = frame:GetFrameLevel() - 2 -- above the page's own background
    end
    -- A dragon, or our image in its place, is drawn over the circle's outer half, so the circle steps back.
    local dragon = parts.dragon and parts.dragon:IsShown()
    local covered = plain(dragon) and dragon or ns.Ornaments.Covers(frame)
    -- The circle stays round for every portrait shape; a wide or tall one gets a larger circle. Square and
    -- angled corners reach 1.25 R, still inside the writing, which starts at 1.3 R.
    show(r, look, math.max(width, height) / 2, level, covered and 0.5 or 1)
end

---------------------------------------------------------------------------------------------------
-- When to draw
---------------------------------------------------------------------------------------------------

local UNITS = { player = true, target = true, focus = true }
local running = false
local ownClass
local looks = {} -- place -> class -> look or false; made anew after a setting
local seen = {} -- frame -> { kind, unit, isPreview }, while on
local handles, painters = {}, {}
local talents -- the frame that hears of new talents, made when "Follow my talents" first needs it

-- The class of the player a frame shows; nil for creatures, and when the game keeps it secret.
local function classOf(frame, unit, isPreview)
    local sample = frame.test -- DaylightUI's test mode; an internal field, so only a hint
    if type(sample) == "table" and type(sample.portraitClass) == "string" then
        return sample.portraitClass
    end
    if isPreview then
        return ownClass
    end
    local isPlayer = UnitIsPlayer(unit)
    if not plain(isPlayer) or not isPlayer then
        return nil
    end
    local class = UnitClassBase(unit)
    return plain(class) and class or nil
end

local function makeLook(place, class)
    local design
    local word = Circles.GradientWord(class)
    if place == "player" then
        design, word = Circles.OwnStyle(class), Circles.OwnWord(class)
    else
        design = othersStyle(class)
    end
    if not design then
        return false
    end
    local sparks, speed, bright = SPARKS[get("sparks")] or SPARKS.none, get("speed"), get("bright")
    return {
        design = version(design),
        gradient = Circles.Gradient(word, design),
        speed = type(speed) == "number" and speed > 0 and speed or 1,
        bright = type(bright) == "number" and bright or 1,
        sparks = (UNITS[place] or sparks.count == 0) and sparks or SPARKS.others,
        crowd = not UNITS[place],
        simple = get("simple") == true,
        reverse = get("reverse") == true,
    }
end

local function lookFor(frame, info)
    local place = info.kind == "unit" and info.unit or info.kind
    if place == "player" then
        if not Looks.Shows("circle") then
            return nil
        end
    elseif get(place) ~= true or not Looks.OthersShow() then
        return nil
    end
    local class = place == "player" and ownClass or place ~= "player" and classOf(frame, info.unit, info.isPreview)
    if not class then
        return nil
    end
    looks[place] = looks[place] or {}
    if looks[place][class] == nil then
        looks[place][class] = makeLook(place, class)
    end
    return looks[place][class] or nil
end

-- Remembers the frame, also while its kind is switched off: Paint names no unit when it first runs over the
-- frames there are, so switching a kind on draws from what is kept here.
local function draw(kind, frame, unit, isPreview)
    local info = seen[frame] or {}
    unit = type(unit) == "string" and unit or info.unit
    if not unit then
        return
    end
    if kind == "unit" and not UNITS[unit] then
        if seen[frame] then
            seen[frame] = nil
            apply(frame)
        end
        return
    end
    info.kind, info.unit = kind, unit
    if isPreview ~= nil then
        info.isPreview = isPreview
    end
    seen[frame] = info
    apply(frame, info.isPreview, lookFor(frame, info))
end

local function off(handle)
    if type(handle) == "table" then
        API.Off(handle)
    end
end

local function stop()
    running = false
    if talents then
        talents:UnregisterAllEvents()
        talents.hears = false
    end
    local oldHandles, oldPainters = handles, painters
    handles, painters, seen, looks = {}, {}, {}, {}
    for _, r in pairs(rings) do
        if not r.sample then
            ns.Try(rest, r) -- by hand: after an error the guarded OnHide does nothing
            r.root:Hide()
        end
    end
    for _, handle in ipairs(oldHandles) do
        off(handle)
    end
    for _, handle in pairs(oldPainters) do
        off(handle)
    end
end

guard = ns.Guard("circlesError", function()
    Circles.ready = false
    for _, r in pairs(rings) do
        if r.sample then
            ns.Try(rest, r)
            r.root:Hide()
        end
    end
    stop()
end)

-- Asks DaylightUI to tell us of a kind's paints only while a circle may be on it, so party and raid frames
-- cost nothing as they repaint while they are off.
local function listen(wanted)
    for _, kind in ipairs({ "unit", "party", "raid" }) do
        if wanted[kind] and not painters[kind] then
            local painter = me.Paint(
                kind,
                guard(function(frame, _, unit)
                    draw(kind, frame, unit)
                end)
            )
            if Circles.ready then
                painters[kind] = painter or true
            else
                off(painter) -- it raised an error on its first run
            end
        elseif not wanted[kind] and painters[kind] then
            off(painters[kind])
            painters[kind] = nil
        end
    end
end

-- New talents may mean another tree. Heard of only while a circle follows them. A change comes as several events at
-- once, so they are answered together, in the next frame; in a fight, after it.
local TALENT_EVENTS = {
    "PLAYER_TALENT_UPDATE",
    "ACTIVE_TALENT_GROUP_CHANGED",
    "TRAIT_CONFIG_UPDATED",
    "PLAYER_ENTERING_WORLD", -- at login the game may not know them yet
}
local function hearTalents(wanted, fn)
    if not wanted then
        if talents then
            talents:UnregisterAllEvents()
            talents.hears = false
        end
        return
    elseif not talents then
        talents = CreateFrame("Frame")
        talents:SetScript("OnEvent", function(self, event)
            if event == "PLAYER_REGEN_ENABLED" then
                self:UnregisterEvent(event)
            end
            if self.asked then
                return
            end
            self.asked = true
            C_Timer.After(0, function()
                self.asked = false
                if not self.hears then
                    return
                elseif InCombatLockdown() then
                    self:RegisterEvent("PLAYER_REGEN_ENABLED")
                else
                    fn()
                end
            end)
        end)
    end
    if not talents.hears then
        talents.hears = true
        for _, event in ipairs(TALENT_EVENTS) do
            talents:RegisterEvent(event)
        end
    end
end

-- Loads the pack when a design of it is asked for: on the player's own portrait, or as the pick of a class while other
-- players have circles. Lustre alone and a pack that did not load change nothing here.
local function fetch(mine, others)
    local wants = mine and Circles.Missing(ownClass) ~= nil
    for _, class in ipairs(others and Circles.CLASSES or {}) do
        local _, standsIn = pickedStyle(class.id)
        wants = wants or standsIn
    end
    if wants and ns.Packs.State("circles") == "ready" then
        ns.Packs.Load("circles")
    end
end

-- Paint does not say whether a frame is a sample; these events do. DaylightUI tells a new listener of every frame
-- there is, so nothing has to be kept while the circles are off.
local function made(kind, frame, unit, isPreview)
    if kind == "unit" or kind == "party" or kind == "raid" then
        draw(kind, frame, unit, isPreview == true)
    end
end

local function hear(event, fn)
    if not Circles.ready then
        return
    end
    local handle = me.On(event, guard(fn))
    if Circles.ready then
        handles[#handles + 1] = handle
    else
        off(handle)
    end
end

local refresh
refresh = guard(function()
    if not Circles.ready then
        return
    end
    looks, ownClass = {}, Circles.OwnClass()
    local others = Looks.OthersShow()
    local mine = ownClass and pickedStyle(ownClass) ~= nil and Looks.Shows("circle")
    local follows = mine and get("followTalents") == true
    ownTree.place, ownTree.why = nil, nil
    if follows then
        local ok, tree, why = ns.Try(ns.TalentTree.Own, ownClass) -- an error there costs the tree, not the circle
        ownTree.place, ownTree.why = ok and tree or nil, ok and why or "none"
    end
    local wanted = {
        unit = mine or others and (get("target") == true or get("focus") == true),
        party = others and get("party") == true,
        raid = others and get("raid") == true,
    }
    if not (wanted.unit or wanted.party or wanted.raid) then
        if running then
            stop()
        end
        return
    end
    fetch(mine, others and Circles.ForOthers()) -- when it loads, all of this runs again inside
    listen(wanted)
    hearTalents(follows, refresh)
    if running then
        for frame, info in pairs(seen) do
            apply(frame, info.isPreview, lookFor(frame, info))
        end
        return
    end
    running = true
    hear("FrameMade", made)
    hear("FrameUnitChanged", made)
    hear("FrameRemoved", function(_, frame)
        if seen[frame] then
            seen[frame] = nil
            apply(frame)
        end
    end)
    hear("SettingChanged", function(scope, path)
        if scope == "general" and path == "motion" then
            for _, r in pairs(rings) do
                run(r)
            end
        end
    end)
end)

--- True while a circle may be drawn on some frame.
function Circles.IsOn()
    return running
end

--- True while circles are asked for on other portraits than the player's own.
function Circles.ForOthers()
    return get("target") == true or get("focus") == true or get("party") == true or get("raid") == true
end

---------------------------------------------------------------------------------------------------
-- The page's pictures
---------------------------------------------------------------------------------------------------

--- A picture for the page: a circle `size` wide, turning round the player's own face while it is seen.
--- picture.Set(style, word, live, covered): one of STYLES or nil for none, and a gradient's word (nil = the design's
--- own) or a list of colors, the first on top. live = true: at the picked speed, brightness and direction, with the
--- sparks. covered = true: stepped back, as behind an image. picture.NoFace(): without the face, for a portrait that
--- is drawn over it.
--- picture.Size(size): another size, seen from the next Set on.
function Circles.Picture(parent, size)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(size, size)
    local face = child(frame)
    local head = face:CreateTexture(nil, "ARTWORK")
    head:SetPoint("CENTER", frame, "CENTER", 0, 0)
    function frame.Size(new)
        size = new
        frame:SetSize(new, new)
    end
    function frame.NoFace()
        head:Hide()
    end
    local gradient, from, word -- kept, so that painting the page again does not work the colors out again
    frame.Set = guard(function(style, newWord, live, covered)
        local r = rings[frame]
        face:SetShown(style ~= nil)
        if not (style and Circles.ready) then
            if r then
                r.root:Hide()
            end
            return
        end
        if not r then
            r = newRing()
            r.sample = true
            rings[frame] = r
            r.root:SetParent(frame)
            r.root:SetPoint("CENTER", frame, "CENTER", 0, 0)
        end
        local new = Circles.Gradient(newWord, style)
        if from ~= style or word ~= newWord or not Tints.Same(gradient.stops, new.stops) then
            gradient, from, word = new, style, newWord
        end
        local R = size / style.size
        local level = frame:GetFrameLevel()
        show(r, {
            design = version(style), -- the face stays as large: a narrow circle is one that ends closer to it
            gradient = gradient,
            speed = live and get("speed") or 1,
            bright = live and get("bright") or 1,
            sparks = live and SPARKS[get("sparks")] or SPARKS.none,
            simple = get("simple"),
            reverse = live and get("reverse") == true,
        }, R, level, covered and 0.5 or 1)
        face:SetFrameLevel(level + 1)
        head:SetSize(2 * R, 2 * R)
        SetPortraitTexture(head, "player")
    end)
    return frame
end

Looks.Add("circle", function()
    local class = Circles.OwnClass()
    return class ~= nil and pickedStyle(class) ~= nil
end)
ns.Packs.OnLoaded("circles", function(designs)
    for _, design in ipairs(designs) do
        if byId(design.id) then
            ns.Report("Lustre: there is a circle " .. design.id .. " already, so the one of the pack is left out.")
        else
            Circles.STYLES[#Circles.STYLES + 1] = design
        end
    end
    refresh()
end)
me.On("Login", refresh)
me.On("StyleChanged", function()
    if running then
        refresh() -- the accent may be the gradient
    end
end)
for key in pairs(Circles.DEFAULTS) do
    ns.OnSetting("circles." .. key, refresh)
end
for _, class in ipairs(Circles.CLASSES) do
    ns.OnSetting("circles." .. class.name .. ".gradient", refresh)
end
-- The designs too. And our image on the player's own portrait comes and goes: Ornaments.lua heard of it first.
Looks.OnChange(refresh)
