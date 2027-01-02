-- Hangs art on frames: on their edges, in their corners and in front of them (docs/plan/lustre.md, "What weather and
-- festive decorations share"). It finds the frames, knows their size, shape and portrait, follows changes, and takes
-- everything off again. What is drawn, and when, is up to the feature that uses it.
--
--   ns.FrameArt.KINDS        the kinds of frames, for a page: { id, label, desc, on = its default }. The one place that
--                            decides which frames get art
--   art = ns.FrameArt.New(spec)
--       spec.wants(id)       whether that kind gets this art now
--       spec.dress(spot)     puts pieces on a spot. Called for a new spot and when its size or shape changed
--       spec.wake(spot)      its frame came into sight: start animations here, because the game stops them when a frame
--       spec.rest(spot)      is hidden. rest: it went out of sight. Both may be left out
--       spec.level           how far above the frame, 1 to 9 (else 1). Two features on one frame take two numbers
--       spec.guard           a function from ns.Guard: everything the game calls goes through it
--   art:Start()              finds all frames there are, and new ones from now on
--   art:Stop()               takes everything off and listens to nothing. The pieces stay for the next Start
--   art:Sort()               after wants() changed for some kind
--   art:Dress()              dresses every spot again
--   art:Each(fn)             calls fn(spot) for each spot in use
--   art:Adopt(frame, id, o)  also dresses a frame of our own, as an example on a page, with or without Start. o.round,
--                            o.angled ("left" or "right") = its shape, o.portrait = a frame on it to dress too, with
--                            o.portraitRound and o.portraitAngled. wants() is not asked. Returns the list of its spots
--   art:Leave(frame)         takes the art off such a frame
--   ns.FrameArt.Seen(spot)   whether a spot is on the screen now, for work that can wait for spec.wake
--   ns.FrameArt.Offer(frame, id, shape)    a frame that DaylightUI does not tell of (Sources.lua finds them).
--                            shape(frame) is asked at each look: nil = no art now, else a table: region (else the
--                            frame), parent = what our root hangs on (else the frame), base = the frame whose level
--                            counts (else the parent),
--                            round, half, arch, angled, cuts, snug, room as on a spot
--   ns.FrameArt.Again(frame) looks at an offered frame again, on the next frame of the game
--   ns.FrameArt.Known(frame) DaylightUI's word for a frame that it told of, dressed or not, while some art runs
--   ns.FrameArt.Rect(region) left, bottom, width, height, or nothing where the game does not tell. Never ask GetRect
--   ns.FrameArt.OnRun(fn)    fn(true) when the first art starts, fn(false) when the last one stops
--
-- A spot is one outline to decorate: a frame has one for its box and one for its portrait.
--   spot.id, spot.kind       of KINDS, and DaylightUI's own word for the frame ("infobar" for ours)
--   spot.root                our own frame over the outline: it takes no mouse and hides with the frame. Fade it as
--                            you like, at any time
--   spot.w, spot.h           the outline's size, in the root's units
--   spot.r                   the radius of a round one, from the middle to the ring's outer edge; nil for a box
--   spot.arch                its upper edge is a curve: half an ellipse as wide as the box, on its lower edge
--   spot.snug                frames of this kind stand close together: keep what goes past the edge small
--   spot.room                no more than so many units past the edge are seen
--   spot.angled              the slanted side of a box: "left", "right", "both"
--   spot.seed                a number of its own that stays, for spot:Chance(i)
--   spot:Chance(i)           0 to 1, always the same for that spot and i
--   spot:Take(pool, layer, sub)   a texture from a pool of the spot, hidden: texture, isNew. A pool is used again
--                            after the next dress, so keep animations on them and use one pool for one sort
--   spot:Place(t, on, x, y, w, h)    its middle at x, y from a point of the root: "TOPLEFT", "BOTTOM", "CENTER"
--   spot:Runs("top" or "bottom")     the free parts of that edge of a box, from the left: { { from, to }, ... } without
--                            what a portrait covers, what a name tab stands on, and the slanted side of an angled one.
--                            None at all where a name fills the edge, and none at the bottom over an Info Bar.
--                            An arch: where its top is not too steep
--   spot:Over(x)             how far the upper edge is above the box's top at x from the left: 0, less on an arch
--   spot:Rim(turn)           x, y from the CENTER of a point on a round outline. turn: from the top, clockwise, radians
--
-- What is safe (DaylightUI's API.md, "Attach"): API.Attach gives a plain frame of DaylightUI's on its frame, also in a
-- fight. We only make frames of our own on that and anchor them; we never move, show or change a frame that is not
-- ours, so a fight stops nothing here. Left out on purpose: "gamewindow", which are the game's own windows (Attach
-- would write on them), and "aura", whose buttons the game locks.
local _, ns = ...
if not ns.me then
    return
end

local API = ns.API
local FrameArt = {}
ns.FrameArt = FrameArt

local ABOVE = 1 -- over the holder of API.Attach, which is above DaylightUI's own art
local HOLDER = 20 -- how far that holder is above its frame; the same for a frame that has none
local STRAIGHT = 0.886 -- the outer half of a square or angled portrait's ring, as a share of its round radius
local LIFTED = 14 -- a name tab that high above its frame is out of the way
local BESIDE = 4 -- the room beside a name tab
local REACH = 26 -- how far something hangs below an edge
local SLANT = 0.3 -- how much of the bottom edge the slanted side of an angled one takes

FrameArt.KINDS = {
    { id = "unit", label = "Unit frames", kinds = { "unit" }, on = true },
    { id = "group", label = "Party and raid frames", kinds = { "party", "raid", "partypet" }, on = true, snug = true },
    { id = "action", label = "Action buttons", kinds = { "actionbutton" }, on = true, snug = true },
    { id = "cast", label = "Cast bars", kinds = { "castbar" }, on = true },
    { id = "infobar", label = "Info Bar", kinds = {}, on = true },
    { id = "panel", label = "Minimap and info panel", kinds = { "infopanel" }, on = true },
    { id = "meter", label = "Damage and threat meters", kinds = {}, on = true },
    { id = "dayarc", label = "Day and Night", kinds = {}, on = true },
    {
        id = "guide",
        label = "Guide window (Polestar)",
        kinds = {},
        on = true,
        desc = "Not in Polestar's styles without a background.",
    },
    {
        id = "plugin",
        label = "Other addons in DaylightUI's style",
        kinds = {},
        on = true,
        desc = "Windows and buttons with DaylightUI's border, like Mage's Table.",
    },
    { id = "xp", label = "Experience bar", kinds = { "xpbar" }, on = true },
    {
        id = "quest",
        label = "Quest tracker",
        kinds = {},
        on = true,
        desc = "Only with its box turned on in DaylightUI: a bare list has no edge.",
    },
    { id = "chat", label = "Chat", kinds = { "chat" }, on = true },
    { id = "window", label = "Windows", kinds = { "window" }, on = true },
    { id = "roll", label = "Loot rolls", kinds = { "rollcard" }, on = true },
    { id = "buff", label = "Buffs and reminders", kinds = { "buffreminder" }, on = true, snug = true },
    { id = "cooldown", label = "Cooldown Manager", kinds = { "cdmpiece" }, on = true, snug = true },
    { id = "hud", label = "Timers and other DaylightUI frames", kinds = {}, on = true },
    { id = "tooltip", label = "Tooltips", kinds = { "tooltip" }, on = false },
    { id = "plate", label = "Nameplates", kinds = { "nameplate" }, on = false, snug = true },
    { id = "bag", label = "Bag slots", kinds = { "bagslot" }, on = false, snug = true },
}
local GROUP = {} -- DaylightUI's word -> the entry of KINDS
local BY_ID = {}
for _, group in ipairs(FrameArt.KINDS) do
    BY_ID[group.id] = group
    for _, kind in ipairs(group.kinds) do
        GROUP[kind] = group
    end
end

local function plain(value)
    return not issecretvalue(value) and value or nil
end

local running = {} -- the arts at work now
local listeners = {}
local offered = setmetatable({}, { __mode = "k" }) -- frame -> { id, shape }
local known = setmetatable({}, { __mode = "k" }) -- frame -> DaylightUI's word for it

function FrameArt.Offer(frame, id, shape)
    if not BY_ID[id] or type(frame) ~= "table" or frame.IsForbidden and frame:IsForbidden() then
        return
    end
    offered[frame] = { id = id, shape = shape }
    for _, art in ipairs(running) do
        art:Hear(frame)
    end
end

function FrameArt.Again(frame)
    for _, art in ipairs(running) do
        if art.frames[frame] then
            art:Queue(frame)
        end
    end
end

function FrameArt.Known(frame)
    return known[frame]
end

function FrameArt.OnRun(fn)
    listeners[#listeners + 1] = fn
end

local function tell(on)
    for _, fn in ipairs(listeners) do
        fn(on)
    end
end

--- Whether a spot is on the screen now. True when the game keeps that secret.
function FrameArt.Seen(spot)
    local seen = spot.root:IsVisible()
    return issecretvalue(seen) or seen
end

-- ---------------------------------------------------------------------------------------------
-- Spots
-- ---------------------------------------------------------------------------------------------

local Spot = {}
Spot.__index = Spot
local seeds = 0

function Spot:Chance(i)
    local v = math.sin(self.seed * 127.1 + i * 311.7) * 43758.5453
    return v - math.floor(v)
end

function Spot:Take(name, layer, sub)
    local pool = self.pools[name]
    if not pool then
        pool = { used = 0 }
        self.pools[name] = pool
    end
    pool.used = pool.used + 1
    local texture = pool[pool.used]
    if texture then
        return texture, false
    end
    texture = self.root:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    texture:Hide()
    pool[pool.used] = texture
    return texture, true
end

function Spot:Place(texture, on, x, y, w, h)
    texture:ClearAllPoints()
    texture:SetPoint("CENTER", self.root, on, x, y)
    texture:SetSize(w, h)
end

function Spot:Rim(turn)
    return self.r * math.sin(turn), self.r * math.cos(turn)
end

local function without(runs, hole)
    if not hole then
        return runs
    end
    local out = {}
    for _, run in ipairs(runs) do
        if hole[2] <= run[1] or hole[1] >= run[2] then
            out[#out + 1] = run
        else
            if hole[1] > run[1] + 1 then
                out[#out + 1] = { run[1], hole[1] }
            end
            if hole[2] < run[2] - 1 then
                out[#out + 1] = { hole[2], run[2] }
            end
        end
    end
    return out
end

local LEAN = 0.09 -- how much of an arch's width is too steep on each side for anything to lie on
local FEET = 0.04 -- how much of its foot its round corners take on each side

function Spot:Over(x)
    if not self.arch then
        return 0
    end
    local far = 2 * x / self.w - 1
    return self.h * (math.sqrt(math.max(0, 1 - far * far)) - 1)
end

-- holes: where the portrait covers the box, { from, to } along the top and along the bottom; tab: where the name is.
function Spot:Runs(edge)
    local from, to = 0, self.w
    if self.arch then
        local off = (edge == "top" and LEAN or FEET) * self.w
        return { { off, self.w - off } }
    elseif self.cuts then
        local cut = self.cuts[edge]
        from, to = cut[1], self.w - cut[2]
        if to - from < 1 then
            return {}
        end
    elseif edge == "bottom" and self.angled then
        if self.angled == "left" then
            from = SLANT * self.w
        else
            to = (1 - SLANT) * self.w
        end
    end
    local runs = without({ { from, to } }, self.holes and self.holes[edge])
    for _, bar in ipairs(edge == "bottom" and self.below or {}) do
        runs = without(runs, bar)
    end
    return edge == "top" and without(runs, self.holes and self.holes.tab) or runs
end

--- Where a region is: left, bottom, width, height. Nothing when the game keeps that secret, has not laid it out yet, or
--- refuses to tell: it raises an error for whatever hangs on a nameplate. Its width and height alone may be read.
--- A refusal we did not see coming is reported, and only that one answer is missing: the art on all frames stays.
function FrameArt.Rect(region)
    local refused = region:IsAnchoringRestricted()
    if issecretvalue(refused) or refused then
        return nil
    end
    local ran, l, b, w, h = ns.Try(region.GetRect, region)
    if ran and plain(l) and plain(b) and plain(w) and plain(h) then
        return l, b, w, h
    end
end
local plainRect = FrameArt.Rect

-- The parts of a box's lower edge with an Info Bar right below: what hangs there would lie on the bar, and look like
-- the bar's own also when the player wants none on it.
local function barsBelow(box)
    local bars = ns.InfoBar and ns.InfoBar.Shown and ns.InfoBar.Shown() or {}
    if not bars[1] then
        return nil
    end
    local pl, pb, pw, ph = plainRect(box)
    local at = plain(box:GetEffectiveScale())
    if not pl or not at or at <= 0 then
        return nil
    end
    local out
    for _, bar in ipairs(bars) do
        local l, b, w, h = plainRect(bar.frame)
        local now = l and plain(bar.frame:GetEffectiveScale())
        if now then
            local k = now / at
            local top, from, to = (b + h) * k, l * k - pl, (l + w) * k - pl
            if top > pb - REACH and top <= pb + ph / 2 and to > 0 and from < pw then
                out = out or {}
                out[#out + 1] = { from, to }
            end
        end
    end
    return out
end

-- What covers the box's edges. Nothing where the game keeps a place secret, or has not laid it out yet.
-- cover: the portrait: { region, scaled = the frame that DaylightUI scales, w, h, round }; tab: the name tab.
local function holes(box, cover, tab)
    local pl, pb, pw, ph = plainRect(box)
    local at = plain(box:GetEffectiveScale())
    if not pl or not at or at <= 0 then
        return nil
    end
    local out = {}
    local l, b, w, h
    if cover then
        l, b, w, h = plainRect(cover.region)
    end
    local now = l and plain(cover.scaled:GetEffectiveScale())
    -- A new target's portrait pops in: its size at rest counts, or the box would be dressed again on each frame.
    local own = now and plain(cover.scaled:GetScale())
    if now and own and own > 0 then
        local x, y = (l + w / 2) * now / at - pl, (b + h / 2) * now / at - pb
        local half, high = cover.w / 2 * now / own / at, cover.h / 2 * now / own / at
        local function cut(line)
            local off = math.abs(line - y)
            if off >= high then
                return nil
            end
            local reach = cover.round and math.sqrt(math.max(0, half * half - off * off)) or half
            if x + reach <= 0 or x - reach >= pw then
                return nil
            end
            return { x - reach, x + reach }
        end
        out.top, out.bottom = cut(ph), cut(0)
    end
    local shown = tab and tab:IsVisible()
    if tab and not issecretvalue(shown) and shown then
        l, b, w = plainRect(tab)
        now = l and plain(tab:GetEffectiveScale())
        -- One the player lifted well above the frame leaves room for a heap below it.
        if now and b * now / at < pb + ph + LIFTED then
            out.tab = { l * now / at - pl - BESIDE, (l + w) * now / at - pl + BESIDE }
        end
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- What of a frame is dressed
-- ---------------------------------------------------------------------------------------------

-- Each finder calls add(key, region, parent, shape). parent = the frame our root is made on: DaylightUI's holder, or a
-- frame of DaylightUI's that comes and goes with that piece. It may answer what covers the box, for holes().
local function whole(frame, _, add)
    local side, cuts = FrameArt.Slant(frame)
    add("box", frame, API.Attach(frame), side and { angled = side, cuts = cuts } or nil)
end

-- A panel of DaylightUI's. Our root hangs on the panel itself: DaylightUI hides only that when the player wants none.
local function part(piece, key, add)
    if type(piece) == "table" and piece.GetParent and piece:GetParent() then
        add(key, piece, piece.CreateTexture and piece or piece:GetParent(), { own = true })
    end
end

-- The shape of a portrait whose ring is a flat line, or none: DaylightUI then draws no band, but a plain box, a hole
-- or a disc of that shape.
local function flatShape(file)
    if type(file) ~= "string" then
        return "round"
    elseif file:find("WHITE8x8", 1, true) then
        return "square"
    end
    local name = file:match("portrait%-(.-)%-hole%.png$")
    return name == "square" and "square"
        or name == "angled-l" and "angled"
        or name == "angled-r" and "angled-r"
        or "round"
end

local function withPortrait(frame, parts, add)
    whole(frame, parts, add)
    local portrait = parts and parts.portrait
    local shown = portrait and portrait:IsShown()
    if not portrait or issecretvalue(shown) or not shown then
        return nil
    end
    local file, region, half = frame.ringFile, portrait, nil
    local shape = not ns.PortraitRings and "round" or ns.PortraitRings.Spot(file)
    if not shape then
        shape = flatShape(file)
        -- The line's own size: a wide or a tall box is only told by that.
        local line = parts.ring
        local w, h = nil, nil
        if type(line) == "table" and line.GetWidth then
            w, h = plain(line:GetWidth()), plain(line:GetHeight())
        end
        if w and h and w >= 8 and h >= 8 then
            region, half = line, 1
        end
    end
    half = half or shape == "round" and 1 or STRAIGHT
    local w, h = plain(region:GetWidth()), plain(region:GetHeight())
    -- "No background" shows the bare picture: there is no ring to hang anything on.
    if not portrait.bare then
        -- A portrait of its own sits in a holder of DaylightUI's, with its own scale and fade.
        local parent = portrait:GetParent()
        local own = parent ~= frame
        add("portrait", region, own and parent or API.Attach(frame), {
            round = shape == "round",
            angled = shape == "angled" and "left" or shape == "angled-r" and "right" or nil,
            half = half,
            own = own,
        })
    end
    return w and h and { region = region, scaled = portrait, w = w * half, h = h * half, round = shape == "round" }
        or nil
end

-- An action button. DaylightUI hides an empty one, and shows it while something is dragged, by the alpha of its panel:
-- our root hangs on that panel, so it fades along. A button in another shape has no straight edge; only a circle is
-- dressed.
local function button(frame, parts, add)
    local border = parts and parts.border
    local piece = type(border) == "table" and (border[1] or select(2, next(border)))
    local panel = type(piece) == "table" and piece.GetParent and piece:GetParent()
    if type(panel) ~= "table" or not panel.CreateTexture then
        whole(frame, parts, add)
        return
    end
    local file = plain(piece:GetTexture())
    local shape = type(file) == "string" and file:lower():match("shape%-(%a+)")
    if not shape or shape == "circle" then
        add("box", frame, panel, { own = true, round = shape == "circle", half = 1 })
    end
end

local FIND = {
    unit = withPortrait,
    party = withPortrait,
    actionbutton = button,
    nameplate = function(frame, parts, add)
        if parts and parts.health then
            add("box", parts.health, API.Attach(frame))
        end
    end,
    chat = function(_, parts, add)
        part(parts and parts.panel, "box", add)
    end,
    infopanel = function(_, parts, add)
        if not parts then
            return
        end
        part(parts.body, "box", add)
        part(parts.xpBox, "xp", add)
        part(parts.meterBox, "meter", add)
        part(parts.dataBox, "data", add)
        local ring = parts.ring
        -- With Day and Night round the map, its ring is what the snow lies on.
        if type(ring) == "table" and ring:GetParent() and not (FrameArt.RoundMap and FrameArt.RoundMap()) then
            add("ring", ring, ring:GetParent(), { round = true, half = 1 }) -- above the map, below its buttons
        end
    end,
}

-- ---------------------------------------------------------------------------------------------
-- One feature's art
-- ---------------------------------------------------------------------------------------------

local Art = {}
Art.__index = Art

function FrameArt.New(spec)
    local art = setmetatable({
        spec = spec,
        level = spec.level or 1,
        guard = spec.guard or function(fn)
            return fn
        end,
        frames = setmetatable({}, { __mode = "k" }), -- frame -> { kind, id, spots = { key -> spot }, own }
        waiting = {}, -- frames to look at again, on the next frame of the game
    }, Art)
    art.nearby = art.guard(function()
        if art.around == true and art.running then
            art.around = "again"
            C_Timer.After(1, art.nearby)
        else
            art.around = nil
        end
        if art.running then
            art:Sort()
        end
    end)
    art.look = art.guard(function()
        art.queued = false
        local list = art.waiting
        art.waiting = {}
        for frame in pairs(list) do
            art:Look(frame)
        end
    end)
    return art
end

function Art:Queue(frame)
    self.waiting[frame] = true
    if not self.queued then
        self.queued = true
        C_Timer.After(0, self.look)
    end
end

function Art:NewSpot(frame, entry, key, parent)
    seeds = seeds + 1
    local root = CreateFrame("Frame", nil, parent)
    root:EnableMouse(false)
    local spot = setmetatable({
        root = root,
        frame = frame,
        key = key,
        id = entry.id,
        kind = entry.kind,
        snug = entry.snug,
        seed = seeds,
        pools = {},
    }, Spot)
    root:SetScript(
        "OnSizeChanged",
        self.guard(function()
            self:Queue(frame)
        end)
    )
    root:SetScript(
        "OnShow",
        self.guard(function()
            if spot.live then
                self:Wake(spot)
                self:Queue(frame)
            end
        end)
    )
    root:SetScript(
        "OnHide",
        self.guard(function()
            if spot.live and self.spec.rest then
                self.spec.rest(spot)
            end
        end)
    )
    entry.spots[key] = spot
    return spot
end

function Art:Wake(spot)
    if spot.dressed and self.spec.wake and FrameArt.Seen(spot) then
        self.spec.wake(spot)
    end
end

local function undress(self, spot)
    if spot.dressed and self.spec.rest then
        self.spec.rest(spot)
    end
    spot.dressed, spot.live = false, false
    for _, pool in pairs(spot.pools) do
        for i = 1, #pool do
            pool[i]:Hide()
        end
    end
    spot.root:Hide()
end

-- Its size and shape as one text: when that stays, so does what is on it.
local function sign(spot)
    local out = {
        math.floor(spot.w * 4 + 0.5),
        math.floor(spot.h * 4 + 0.5),
        spot.r and 1 or spot.arch and 2 or 0,
        spot.angled or "",
        spot.snug and 1 or 0,
        spot.room or "",
    }
    for _, edge in ipairs({ "top", "bottom" }) do
        local cut = spot.cuts and spot.cuts[edge]
        out[#out + 1] = cut and math.floor(cut[1] + 0.5) .. "/" .. math.floor(cut[2] + 0.5) or "-"
    end
    for _, edge in ipairs({ "top", "bottom", "tab" }) do
        local hole = spot.holes and spot.holes[edge]
        out[#out + 1] = hole and math.floor(hole[1] + 0.5) or "-"
        out[#out + 1] = hole and math.floor(hole[2] + 0.5) or "-"
    end
    for _, bar in ipairs(spot.below or {}) do
        out[#out + 1] = math.floor(bar[1] + 0.5) .. ":" .. math.floor(bar[2] + 0.5)
    end
    return table.concat(out, " ")
end

function Art:Put(spot, again)
    local now = sign(spot)
    if spot.dressed and spot.sign == now and not again then
        return
    end
    if spot.dressed and self.spec.rest then
        self.spec.rest(spot)
    end
    for _, pool in pairs(spot.pools) do
        for i = 1, #pool do
            pool[i]:Hide()
        end
        pool.used = 0
    end
    spot.sign, spot.dressed = now, true
    self.spec.dress(spot)
    self:Wake(spot)
end

-- Looks at a frame again: which outlines it has, and how large they are.
function Art:Look(frame, again)
    local entry = self.frames[frame]
    if not entry then
        return
    end
    local found, box, cover = {}, nil, nil
    if entry.own or self.running and self.spec.wants(entry.id) then
        local function add(key, region, parent, shape)
            if not region or not parent then
                return
            end
            local spot = entry.spots[key] or self:NewSpot(frame, entry, key, parent)
            spot.id, spot.kind = entry.id, entry.kind
            local root = spot.root
            if root:GetParent() ~= parent then
                root:SetParent(parent)
            end
            local base = shape and shape.base or parent
            root:SetFrameLevel(base:GetFrameLevel() + (shape and shape.own and HOLDER or 0) + ABOVE + self.level)
            local w, h = region:GetWidth(), region:GetHeight()
            if spot.region ~= region or spot.half ~= (shape and shape.half) then
                spot.region, spot.half = region, shape and shape.half
                root:ClearAllPoints()
                if spot.half == nil or spot.half == 1 then
                    root:SetAllPoints(region)
                else
                    root:SetPoint("CENTER", region, "CENTER", 0, 0)
                end
            end
            root:Show() -- so that it hears of a size it does not have yet
            spot.live = true
            if not plain(w) or not plain(h) or w < 8 or h < 4 then
                found[key] = spot.dressed and "keep" or "wait"
                if not plain(w) or not plain(h) then
                    found[key] = nil -- a secret size: no art there
                end
                return
            end
            local half = spot.half or 1
            if half ~= 1 then
                w, h = w * half, h * half
                root:SetSize(w, h)
            end
            spot.w, spot.h = w, h
            -- A nameplate moves with its unit, and never stands on an Info Bar.
            local stands = entry.kind ~= "infobar" and entry.kind ~= "nameplate" and not entry.own
            spot.below = stands and barsBelow(region) or nil
            spot.r = shape and shape.round and math.min(w, h) / 2 or nil
            spot.angled = shape and shape.angled or nil
            spot.arch = shape and shape.arch or nil
            spot.cuts = shape and shape.cuts or nil
            spot.room = shape and shape.room or nil
            if shape and shape.snug ~= nil then
                spot.snug = shape.snug
            end
            found[key] = spot
            if key == "box" then
                box = spot
            end
        end
        if entry.own then
            local o = entry.own
            add("box", frame, frame, o)
            if o.portrait then
                add("portrait", o.portrait, o.portrait, {
                    round = o.portraitRound,
                    angled = o.portraitAngled,
                    half = 1,
                })
                cover = {
                    region = o.portrait,
                    scaled = o.portrait,
                    w = o.portrait:GetWidth(),
                    h = o.portrait:GetHeight(),
                    round = o.portraitRound,
                }
            end
        elseif entry.shape then
            local fine, shape = ns.Try(entry.shape, frame)
            if not fine then
                entry.shape, shape = function() end, nil -- it was reported; the other frames keep their art
            end
            if shape then
                shape.own = true
                add("box", shape.region or frame, shape.parent or frame, shape)
            end
        else
            local parts = entry.kind ~= "infobar" and API.Parts(frame) or nil
            local find = FIND[entry.kind]
                or entry.kind == "infobar" and function(bar, _, put)
                    put("box", bar, bar, { own = true })
                end
                or whole
            cover = find(frame, parts, add)
        end
    end
    if box then
        local tab = not entry.own and not entry.shape and frame.tab
        tab = type(tab) == "table" and tab.GetRect and tab or nil
        box.holes = (cover or tab) and holes(box.region, cover, tab) or nil
    end
    for key, spot in pairs(entry.spots) do
        if not found[key] then
            if spot.live or spot.dressed then
                undress(self, spot)
            end
        elseif type(found[key]) == "table" then
            self:Put(spot, again)
        end
    end
end

function Art:Note(kind, frame)
    local group = kind == "infobar" and BY_ID.infobar or GROUP[kind]
    if type(frame) ~= "table" or frame.IsForbidden and frame:IsForbidden() then
        return
    end
    known[frame] = kind
    local entry = self.frames[frame]
    if not group then
        if entry then
            self:Queue(frame) -- it was offered before: its shape says now that it gets nothing
        end
        return
    end
    if not entry then
        self.frames[frame] = { kind = kind, id = group.id, snug = group.snug, spots = {} }
    elseif entry.shape then
        entry.kind, entry.id, entry.snug, entry.shape = kind, group.id, group.snug, nil -- DaylightUI knows it better
    end
    self:Queue(frame)
end

-- An offered frame.
function Art:Hear(frame)
    local entry, offer = self.frames[frame], offered[frame]
    if not entry then
        self.frames[frame] = { kind = offer.id, id = offer.id, shape = offer.shape, spots = {} }
    elseif entry.shape then
        entry.id, entry.shape = offer.id, offer.shape
    end
    self:Queue(frame)
end

function Art:InfoBars()
    if self.running and ns.InfoBar and ns.InfoBar.Shown then
        for _, bar in ipairs(ns.InfoBar.Shown()) do
            self:Note("infobar", bar.frame)
        end
    end
end

-- An Info Bar came, went or changed its size, or DaylightUI placed a frame: what may hang is asked again. Twice,
-- because DaylightUI moves its frames out of a bar's way a moment later. Only what changed is drawn again.
function Art:Around()
    if self.around then
        return
    end
    self.around = true
    C_Timer.After(0.1, self.nearby)
end

function Art:Start()
    if self.running then
        return
    end
    self.running = true
    running[#running + 1] = self
    local note = self.guard(function(kind, frame)
        self:Note(kind, frame)
    end)
    self.handles = {}
    for i, event in ipairs({ "FrameMade", "FrameUnitChanged", "FrameStyled" }) do
        self.handles[i] = API.On(event, note)
    end
    if ns.InfoBar and ns.InfoBar.OnChange then
        self.stopBars = ns.InfoBar.OnChange(self.guard(function()
            self:InfoBars()
            self:Around()
        end))
        self.handles[#self.handles + 1] = API.On(
            "FramePlaced",
            self.guard(function()
                if ns.InfoBar.Shown()[1] then
                    self:Around()
                end
            end)
        )
        self:Around()
    end
    -- DaylightUI tells of a new look for frames of units and buttons only. The minimap's box, its ring and the panels
    -- come and go with the settings of the info panel.
    self.handles[#self.handles + 1] = API.On(
        "SettingChanged",
        self.guard(function(scope)
            if scope == "InfoPanel" then
                for frame, entry in pairs(self.frames) do
                    if entry.id == "panel" then
                        self:Queue(frame)
                    end
                end
            end
        end)
    )
    self:InfoBars()
    for frame in pairs(offered) do
        self:Hear(frame)
    end
    self:Sort()
    if #running == 1 then
        tell(true)
    end
end

function Art:Stop()
    if not self.running then
        return
    end
    self.running = false
    for i = #running, 1, -1 do
        if running[i] == self then
            table.remove(running, i)
        end
    end
    if #running == 0 then
        tell(false)
    end
    for _, handle in ipairs(self.handles) do
        API.Off(handle)
    end
    self.handles = nil
    if self.stopBars then
        self.stopBars()
        self.stopBars = nil
    end
    for frame, entry in pairs(self.frames) do
        if not entry.own then
            self.waiting[frame] = nil
            for _, spot in pairs(entry.spots) do
                undress(self, spot)
            end
        end
    end
end

function Art:Sort()
    for frame in pairs(self.frames) do
        self:Queue(frame)
    end
end

function Art:Dress()
    for frame in pairs(self.frames) do
        self:Look(frame, true)
    end
end

function Art:Each(fn)
    for _, entry in pairs(self.frames) do
        for _, spot in pairs(entry.spots) do
            if spot.dressed then
                fn(spot)
            end
        end
    end
end

function Art:Adopt(frame, id, o)
    local group = BY_ID[id]
    local entry = self.frames[frame]
    if not entry then
        entry = { kind = group.kinds[1] or id, id = id, snug = group.snug, spots = {} }
        self.frames[frame] = entry
    end
    entry.own = o or {}
    self:Look(frame, true)
    local out = {}
    for _, spot in pairs(entry.spots) do
        out[#out + 1] = spot
    end
    return out
end

function Art:Leave(frame)
    local entry = self.frames[frame]
    if entry then
        for _, spot in pairs(entry.spots) do
            undress(self, spot)
        end
        self.frames[frame] = nil
    end
end
