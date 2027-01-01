-- Your cast bar (docs/plan/cast-bar.md, ADR-0160): DaylightUI's own, with its place between the frames at the top or
-- the bottom, and with more on it: rank, target and interrupter (Words.lua), the spell icon, and the latency as a
-- number.
--
--   ns.CastBar.Works()                whether this DaylightUI has what we need
--   ns.CastBar.Gap(top, bottom, cut)  how far one end of the bar stands from its frame
--   ns.CastBar.Apply()                puts all as the settings say, in the next frame
--   ns.CastBar.Ends(...), Dress(...)  the same for the bar of the page's example (Example.lua)
--   ns.CastBar.Over(tall, wide)       how far a larger spell icon stands out over and under a bar of that size
--   ns.CastBar.Reach(bar, cut)        the same for a bar that is laid out; 0 while its icon is not larger
--   ns.CastBar.IsRound(), HasBorder() how the spell icon is to look; Round(...) cuts a texture to a circle
--
-- Off means nothing of ours is there: no hook, no painter, no event, no frame. DaylightUI places its bar only outside
-- combat, and our two hooks run right after it does. The one on its place between the frames is also the one of the
-- shapes (Shapes/CastShapes.lua): they go first, then "Bottom". Putting anything back is asking it to lay
-- the bar out once more, which waits for the end of a fight.
local _, ns = ...
if not ns.me or not ns.CastWords then
    return
end

local API, me, DUI, Words = ns.API, ns.me, ns.DUI, ns.CastWords
local CastBar = {}
ns.CastBar = CastBar

local UNITS = "UnitFrames"
local BETWEEN = 6 -- units from a frame to the bar, as DaylightUI's CB.AT_GAP
local SAME = 0.5 -- units two frames may differ and still end at one height
local LEAST = 40 -- units: a narrower bar is not one, so it stays where DaylightUI put it
local SMALL, ROOM, STEP = 0.8, 38, 4 -- the number beside the time: its size, the room it takes from the name, its gap
local PAD = 3 -- units from the icon to a centered name, as DaylightUI's CB.PAD
local MOST = 2 -- the largest icon, in heights of the bar
local SHARE = 0.5 -- and the most of the bar's width it takes, so that a short bar still shows its fill
local ABOVE = 12 -- levels over the holder of API.Attach: Lustre's own borders take up to 10 there (FrameArt.lua)
local LINE = 0.7 -- units: how thick each of the two lines of the icon's border is, in whole pixels
local DISC = 62 / 64 -- how much of its picture the circle of metal-disc takes, as MASK_SHARE in Metal.lua
local BEHIND = { -- the border, behind the icon, from the back: how many lines it stands out, and its gray
    { out = 2, gray = 0.04 },
    { out = 1, gray = 0.78 },
    { out = 0, gray = 0.04 }, -- seen only for a spell without an icon
}

local EVENTS = {
    rank = { "SPELL_TEXT_UPDATE" },
    target = {
        "UNIT_SPELLCAST_SENT",
        "UNIT_SPELLCAST_START",
        "UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_SUCCEEDED",
    },
    kicker = {
        "UNIT_SPELLCAST_START",
        "UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_INTERRUPTED",
        "UNIT_SPELLCAST_CHANNEL_STOP",
    },
}

local loggedIn, queued = false, false
local hooks = {} -- "Middle", "Layout" -> its handle
local moves = {} -- what tells us that a frame was moved
local painter, ear, number
local placed = false -- the number has its place and its room
local laid = " 1" -- what the bar was last laid out with

local function get(key)
    return ns.Get("castBar." .. key)
end

-- DaylightUI's cast bar code, its Unit Frames' own table and the module; nil when one of them is not as we know it.
local function inside()
    local module = DUI:GetModule(UNITS)
    local own = module and module.ns
    local CB = ns.Internal(UNITS, "CastBar")
    if
        CB
        and type(CB.Middle) == "function"
        and type(CB.Layout) == "function"
        and type(CB.EdgeInset) == "function"
        and type(own.Refresh) == "function"
        and type(own.frames) == "table"
    then
        return CB, own, module
    end
end

function CastBar.Works()
    return inside() ~= nil
end

local function barNow()
    return ns.Internal(UNITS, "playerCastbar")
end

-- DaylightUI lays the cast bar and what hangs from it out again, after a fight.
local function layOut()
    local _, own, module = inside()
    if own and module.db and API.IsModuleEnabled(UNITS) then
        ns.Try(own.Refresh, module, "playerCastbar.at")
    end
end

-- ---------------------------------------------------------------------------------------------
-- The bottom of the frames
-- ---------------------------------------------------------------------------------------------

--- top, bottom = how far the frame's end is in at the height of the bar's upper and lower edge; cut = how far the
--- bar's own upper corner is in. Both ends are straight lines, so they are nearest at one of the two heights.
function CastBar.Gap(top, bottom, cut)
    return BETWEEN - math.min(top + cut, bottom)
end

local function plainNumber(value)
    return type(value) == "number" and not issecretvalue(value) and value or nil
end

-- One of the two frames, measured in the bar's units.
local function measure(frame, scale)
    local ratio = frame:GetEffectiveScale() / scale
    local function edge(value)
        value = plainNumber(value)
        return value and value * ratio
    end
    return {
        frame = frame,
        ratio = ratio,
        tall = frame:GetHeight() * ratio,
        foot = (plainNumber(frame.foot) or 0) * ratio, -- the power as a line under the frame, in some styles
        bottom = edge(frame:GetBottom()),
        left = edge(frame:GetLeft()),
        right = edge(frame:GetRight()),
    }
end

-- low = how far the bar's lower edge is below the upper edge of that frame. As CastBar.Gap, but only over the height
-- that both share, and with the power line under the frame, where its end may bend.
local function gapTo(CB, one, side, low, tall, cut)
    local function edge(depth)
        local left, right = CB.EdgeInset(one.frame, depth / one.ratio)
        return (side == "left" and left or right) * one.ratio
    end
    -- How far in the frame's end is: the line goes on with it, and folds back under an end whose lower corner is out.
    local function inset(depth)
        if depth > one.tall and one.frame.lineSquare then
            return 0
        elseif depth > one.tall and edge(0) > edge(one.tall) then
            depth = 2 * one.tall - depth
        end
        return edge(depth)
    end
    local function between(depth)
        return inset(depth) + cut * math.max(0, math.min(1, (low - depth) / tall))
    end
    local last = one.tall + one.foot
    local from = math.max(0, math.min(last, low - tall))
    local to = math.max(0, math.min(last, low))
    local least = math.min(between(from), between(to))
    if from < one.tall and to > one.tall then
        least = math.min(least, between(one.tall))
    end
    return BETWEEN - least
end

--- How far a bar with its lower edge at the bottom of the frames stands from each. pf, tf = the frames, tf may be nil.
--- scale, tall, cut = the bar's; y = how much higher it is put, higher = how much higher the target's frame ends, both
--- in the bar's units.
function CastBar.Ends(pf, tf, scale, tall, cut, y, higher)
    local CB = inside()
    local mine, theirs = measure(pf, scale), tf and measure(tf, scale)
    return gapTo(CB, mine, "right", mine.tall + mine.foot - y, tall, cut),
        theirs and gapTo(CB, theirs, "left", theirs.tall + theirs.foot - y + higher, tall, cut)
end

-- Puts the bar's lower edge on that of the frames. Everything is worked out first, so that an error leaves the bar
-- where DaylightUI put it. Answers false when there is no room.
local function toBottom(bar)
    local CB, own = inside()
    local pf, tf = own.frames.player, own.frames.target
    if not bar.middle or bar.preview or type(pf) ~= "table" then
        return
    end
    local scale, tall = bar:GetEffectiveScale(), bar:GetHeight()
    local cut = (bar.fanRate or 0) * tall
    local y = tonumber(API.GetSetting(UNITS, "playerCastbar.y")) or 0
    local mine = measure(pf, scale)
    local low = mine.tall + mine.foot - y
    -- With a shape in it the bar stands beside the boxes of the frames (Shapes/CastShapes.lua).
    local boxed = ns.CastShapes ~= nil and ns.CastShapes.CutOf(bar) ~= nil
    local gap = boxed and BETWEEN or gapTo(CB, mine, "right", low, tall, cut)

    if type(tf) ~= "table" or API.GetSetting(UNITS, "target.enabled") == false then
        bar:ClearAllPoints() -- it keeps the width DaylightUI gave it
        bar:SetPoint("BOTTOMLEFT", pf, "BOTTOMRIGHT", gap, y - mine.foot)
        return
    end

    local theirs = measure(tf, scale)
    -- How much higher the target's frame ends.
    local higher = mine.bottom and theirs.bottom and (theirs.bottom - theirs.foot) - (mine.bottom - mine.foot) or 0
    local far = boxed and BETWEEN or gapTo(CB, theirs, "left", theirs.tall + theirs.foot - y + higher, tall, cut)
    if math.abs(higher) < SAME or not mine.right or not theirs.left then
        bar:ClearAllPoints() -- between two anchors, so it follows both frames by itself
        bar:SetPoint("BOTTOMLEFT", pf, "BOTTOMRIGHT", gap, y - mine.foot)
        bar:SetPoint("BOTTOMRIGHT", tf, "BOTTOMLEFT", -far, y - theirs.foot)
        return
    end
    -- One straight bar cannot meet both, so it goes by the player's frame.
    local width = theirs.left - mine.right - gap - far
    if width >= LEAST then
        bar:ClearAllPoints()
        bar:SetPoint("BOTTOMLEFT", pf, "BOTTOMRIGHT", gap, y - mine.foot)
        bar:SetWidth(width)
        return
    end
    return false
end

-- ---------------------------------------------------------------------------------------------
-- The icon and the number
-- ---------------------------------------------------------------------------------------------

-- How many anchors a piece has: none while the game keeps that secret.
local function anchors(piece)
    local count = piece:GetNumPoints()
    return not issecretvalue(count) and count or 0
end

-- Moves the end of the spell's name that hangs on this piece. Answers whether one does.
local function shift(text, piece, by)
    for i = 1, anchors(text) do
        local point, to, toPoint, x, y = text:GetPoint(i)
        if issecretvalue(point) then
            return false
        elseif to == piece and (by > 0 and point == "LEFT" or by < 0 and point == "RIGHT") then
            text:SetPoint(point, to, toPoint, (x or 0) + by, y or 0)
            return true
        end
    end
    return false
end

-- DaylightUI's own icon, which it keeps up to date there but does not show. It stands at the end without the time.
local function showIcon(bar, timeAtLeft, cut)
    local edge = plainNumber(bar.fillT) or 0
    local size = bar:GetHeight() - 2 * edge
    local side = timeAtLeft and "TOPRIGHT" or "TOPLEFT"
    local way = timeAtLeft and -1 or 1
    bar.icon:ClearAllPoints()
    bar.icon:SetPoint(side, bar, side, way * (edge + cut), -edge)
    bar.icon:SetSize(size, size)
    bar.icon:Show()
    shift(bar.text, bar.bar, way * size)
end

-- An icon that is larger, round or has a border (castBar.iconSize, iconShape, iconBorder) is a badge: DaylightUI's own
-- texture, which it keeps up to date, lent to a frame of ours above the bar's border. The fill and the words start past
-- it. At its normal size it stays inside the bar's border, as DaylightUI's does.
local badges = setmetatable({}, { __mode = "k" }) -- bar -> { frame, home, lent, masks, [1..3] }

local function iconScale()
    local value = plainNumber(get("iconSize")) or 1
    return math.max(1, math.min(MOST, value))
end

function CastBar.IsRound()
    return get("iconShape") == "round"
end

--- Until the player chooses, only a larger icon has a border.
function CastBar.HasBorder()
    local border = get("iconBorder")
    return border == "on" or border ~= "off" and iconScale() > 1
end

local function isBadge()
    return iconScale() > 1 or CastBar.IsRound() or CastBar.HasBorder()
end

--- Cuts a square texture to a circle; size = how wide it is, or nil to take the cut off again. masks = a table that
--- keeps the masks, frame = what the texture is on.
function CastBar.Round(masks, frame, texture, size)
    local mask = masks[texture]
    if size and not mask then
        mask = { cut = frame:CreateMaskTexture(), on = false }
        mask.cut:SetTexture(ns.Texture("metal-disc"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask.cut:SetPoint("CENTER", texture, "CENTER", 0, 0)
        masks[texture] = mask
    end
    if size then
        mask.cut:SetSize(size / DISC, size / DISC)
        if not mask.on then
            mask.on = true
            texture:AddMaskTexture(mask.cut)
        end
    elseif mask and mask.on then
        mask.on = false
        texture:RemoveMaskTexture(mask.cut)
    end
end

--- How far a larger icon stands out over a bar of that height, and as far under it. With its border it is as many times
--- as tall as the whole bar: measured by DaylightUI's icon, which is inside the bar's border, it would hardly stand out
--- of a heavy one. wide = the bar's width, or nil: on a short, tall bar the icon stays smaller.
function CastBar.Over(tall, wide)
    local over = tall * (iconScale() - 1) / 2
    wide = plainNumber(wide) or 0
    if wide > 0 then
        over = math.max(0, math.min(over, (wide * SHARE - tall) / 2))
    end
    return over
end

-- cut = how far the bar's upper corner is in while it stands between the frames, else nil.
local function wantsBadge(bar, cut)
    if not bar.icon or not isBadge() then
        return false
    elseif cut then
        return get("icon") == true
    end
    return bar.icon:IsShown() == true and plainNumber(bar.fillLead) ~= nil
end

local function giveBack(bar)
    local badge = badges[bar]
    if badge and badge.lent then
        badge.lent = false
        badge.frame:Hide()
        CastBar.Round(badge.masks, badge.frame, bar.icon, nil)
        bar.icon:SetParent(badge.home)
    end
end

local function lend(bar)
    local badge = badges[bar]
    if not badge then
        local holder = API.Attach(bar)
        if not holder then
            return
        end
        badge = { frame = CreateFrame("Frame", nil, holder), home = bar.icon:GetParent(), masks = {} }
        badge.frame:SetAllPoints(holder)
        badge.frame:SetFrameLevel(holder:GetFrameLevel() + ABOVE)
        for i, one in ipairs(BEHIND) do
            badge[i] = badge.frame:CreateTexture(nil, "BACKGROUND", nil, i)
            badge[i]:SetColorTexture(one.gray, one.gray, one.gray, 1)
        end
        badges[bar] = badge
    end
    if not badge.lent then
        badge.lent = true
        bar.icon:SetParent(badge.frame)
        badge.frame:Show()
    end
    return badge
end

-- The fill starts past the icon, as it does past DaylightUI's own. taken = from the bar's inner edge to the end of the
-- icon's border, had = how much of that DaylightUI has kept free, lean = what the name keeps free for a leaning end
-- that is under the icon now.
local function makeRoom(bar, atRight, edge, taken, had, lean)
    local fill, text, way = bar.bar, bar.text, atRight and -1 or 1
    fill:ClearAllPoints()
    fill:SetPoint("TOPLEFT", bar, "TOPLEFT", edge + (atRight and 0 or taken), -edge)
    fill:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -edge - (atRight and taken or 0), edge)

    -- The words hang on the fill. Centered ones stay at the middle of the whole bar.
    if type(bar.timeAt) == "table" and bar.timeAt.point == "CENTER" then
        local by = -way * (taken - had) / 2
        bar.timeAt.x = (plainNumber(bar.timeAt.x) or 0) + by -- DaylightUI places the time by this, often
        for i = 1, anchors(bar.time) do
            local point, to, toPoint, x, y = bar.time:GetPoint(i)
            if to == fill then
                bar.time:SetPoint(point, to, toPoint, (x or 0) + by, y or 0)
            end
        end
    end
    local first, last -- where the name begins and ends, when both hang on the fill
    local y = 0
    for i = 1, anchors(text) do
        local point, to, toPoint, x, up = text:GetPoint(i)
        if issecretvalue(point) then
            return
        elseif to == fill and point == toPoint then
            first = point == "LEFT" and (x or 0) or first
            last = point == "RIGHT" and (x or 0) or last
            y = up or 0
        end
    end
    if API.GetSetting(UNITS, "playerCastbar.spell.pos") == "center" and first and last then
        local nudge = (first + last + had) / 2
        local room = math.max((first - last + had) / 2, taken + PAD)
        text:SetPoint("LEFT", fill, "LEFT", nudge + room - (atRight and 0 or taken), y)
        text:SetPoint("RIGHT", fill, "RIGHT", nudge - room + (atRight and taken or 0), y)
    elseif atRight and last then
        text:SetPoint("RIGHT", fill, "RIGHT", last + lean, y)
    elseif not atRight and first then
        text:SetPoint("LEFT", fill, "LEFT", first - lean, y)
    end
end

function CastBar.Reach(bar, cut)
    return wantsBadge(bar, cut) and CastBar.Over(bar:GetHeight(), bar:GetWidth()) or 0
end

-- How far a round icon stands in from a leaning end. A square keeps its upper corner clear of the end; a circle has no
-- corner, so it goes on until it touches the end's border. far = from its middle to the outline it touches: half of
-- the icon, and the border's width. cut = how far the end reaches in.
local STEPS = 48
local function seat(bar, side, tall, cut, far)
    local own = ns.Shapes and ns.Shapes.EndAt(bar, side)
    local worn = not own and ns.Shapes and ns.Shapes.Of(bar)
    if worn and worn[side] and worn[side].drawing == "flat" then
        return 0
    end
    local drawing = own and own.shape or "upper"
    cut = own and own.cut or cut -- both ends can have a depth of their own, and cut is that of the deeper
    if drawing == "upper" or drawing == "lower" then
        -- A straight line, which both lean the same way for a circle at the middle of the bar.
        return cut / 2 + far * (math.sqrt(1 + (cut / tall) ^ 2) - 1)
    end
    local most = far
    for i = 0, STEPS do
        local y = (i / STEPS - 0.5) * tall
        if math.abs(y) < far then
            local at = cut * ns.ShapeProfiles.At(drawing, i / STEPS)
            most = math.max(most, at + math.sqrt(far * far - y * y))
        end
    end
    return most - far
end

-- The spell icon, just after CB.Layout. Between the frames it is only there when our switch is on.
local function layIcon(bar, cut, timeAtLeft)
    local badge = wantsBadge(bar, cut) and lend(bar)
    if not badge then
        giveBack(bar)
        if cut and get("icon") == true and bar.icon then
            showIcon(bar, timeAtLeft, cut)
        end
        return
    end
    local tall, edge = bar:GetHeight(), plainNumber(bar.fillT) or 0
    local one = type(DUI.Pixel) == "table" and type(DUI.Pixel.Px) == "function" and DUI.Pixel.Px(bar, 1) or 1
    local line = math.max(1, math.floor(LINE / one + 0.5)) * one
    local hasBorder, round = CastBar.HasBorder(), CastBar.IsRound()
    local larger = iconScale() > 1
    -- How far it is out over the bar's edge: less than nothing at its normal size.
    local out = larger and math.floor(CastBar.Over(tall, bar:GetWidth()) / one + 0.5) * one or -edge
    local whole = tall + 2 * out -- with its border
    line = math.min(line, whole / 8) -- at least half of a tiny icon is its picture
    local border = hasBorder and 2 * line or 0
    -- Between the frames it goes on along the leaning end, so its upper corner comes no nearer to the frame.
    local lead = cut and cut + cut / tall * math.max(0, out) or math.max(0, bar.fillLead - (tall - 2 * edge))
    local atRight = cut ~= nil and timeAtLeft
    local given = lead
    local ring = not cut and plainNumber(bar.lead) or 0 -- a portrait's ring over that end: DaylightUI starts past it
    if round and ring == 0 and lead > 0 then
        lead = math.min(lead, seat(bar, atRight and "right" or "left", tall, cut or lead, whole / 2 + edge))
    end
    local side = atRight and "TOPRIGHT" or "TOPLEFT"
    bar.icon:ClearAllPoints()
    bar.icon:SetPoint(side, bar, side, (atRight and -1 or 1) * (edge + lead + border), out - border)
    bar.icon:SetSize(whole - 2 * border, whole - 2 * border)
    CastBar.Round(badge.masks, badge.frame, bar.icon, round and whole - 2 * border or nil)
    bar.icon:Show()
    for i, behind in ipairs(BEHIND) do
        local past = behind.out * line
        badge[i]:SetShown(hasBorder)
        badge[i]:ClearAllPoints()
        badge[i]:SetPoint("TOPLEFT", bar.icon, "TOPLEFT", -past, past)
        badge[i]:SetPoint("BOTTOMRIGHT", bar.icon, "BOTTOMRIGHT", past, -past)
        CastBar.Round(badge.masks, badge.frame, badge[i], round and whole - 2 * border + 2 * past or nil)
    end
    if not larger and not cut and lead == given then
        return -- DaylightUI has made room for an icon of this size
    end
    makeRoom(bar, atRight, edge, lead + whole, cut and 0 or bar.fillLead, cut or 0)
end

local function newNumber(bar)
    local holder = API.Attach(bar)
    return holder and API.Text(holder, "small")
end

local function placeNumber(bar, timeAtLeft, text)
    local font, size, flags = bar.time:GetFont()
    if font then
        text:SetFont(font, size * SMALL, flags)
    end
    text:SetTextColor(bar.time:GetTextColor())
    text:ClearAllPoints()
    if timeAtLeft then
        text:SetPoint("LEFT", bar.time, "RIGHT", STEP, 0)
    else
        text:SetPoint("RIGHT", bar.time, "LEFT", -STEP, 0)
    end
    -- The name ends at the bar's own end when the time is off, or on the same side as the name.
    local by = timeAtLeft and ROOM or -ROOM
    if not shift(bar.text, bar.time, by) then
        shift(bar.text, bar.bar, by)
    end
end

local function atLeft(bar)
    return type(bar.timeAt) == "table" and bar.timeAt.point == "LEFT"
end

--- What this file adds to a bar, on the bar of the page's example, just after CB.Layout. cut = how far the bar's upper
--- corner is in while it stands between the frames, else nil. text = the number made here before, or nil. Answers the
--- number, or nil while it is off.
function CastBar.Dress(bar, cut, text)
    layIcon(bar, cut, atLeft(bar))
    if get("latency") == true then
        text = text or newNumber(bar)
        if text then
            placeNumber(bar, atLeft(bar), text)
        end
        return text
    end
end

-- As DaylightUI measures it for its zone: from sending the spell to its start, and never less than the game's own
-- world latency, because some casts start in the frame they are sent in.
local function latency(bar)
    local _, _, _, world = GetNetStats()
    return math.max((plainNumber(bar.lag) or 0) * 1000, plainNumber(world) or 0)
end

local function showNumber(bar)
    if not number then
        return
    end
    -- Only a cast and a channel have a time to be late for; an instant, an interrupt and many crafts do not.
    local on = placed and get("latency") == true and (bar.test or type(bar.duration) ~= "nil")
    on = on and not bar.batch and not bar.empowered and not bar.holding
    number:SetShown(on == true)
    if on then
        number:SetFormattedText("%d ms", math.floor(latency(bar) + 0.5))
    end
end

-- ---------------------------------------------------------------------------------------------
-- Switching on and off
-- ---------------------------------------------------------------------------------------------

local function unhook(name)
    if hooks[name] then
        me.Unhook(hooks[name])
        hooks[name] = nil
    end
end

local function stopMoves()
    for i = #moves, 1, -1 do
        API.Off(moves[i])
        moves[i] = nil
    end
end

local function stopPainter()
    if painter then
        API.Off(painter)
        painter = nil
    end
    if ear then
        ear:UnregisterAllEvents()
    end
    Words.Forget()
end

local function stop()
    unhook("Middle")
    unhook("Layout")
    stopMoves()
    stopPainter()
    placed = false
    if number then
        number:Hide()
    end
    for bar in pairs(badges) do
        giveBack(bar)
    end
    layOut()
end
local guard = ns.Guard("castBarError", stop)

-- DaylightUI has placed the bar between the frames. Its answer is how far the bar's ends reach in, for the words on it.
local shape -- what a shape makes of that, or nil
local afterMiddle = guard(function(bar, tall)
    if ns.CastShapes then
        ns.CastShapes.Middle(bar, tall)
        shape = ns.CastShapes.CutOf(bar)
    end
    if get("align") == "bottom" then
        toBottom(bar)
    end
end)
local function aroundMiddle(original, bar, cfg, edge, tall, ...)
    local cut = original(bar, cfg, edge, tall, ...)
    shape = nil
    afterMiddle(bar, tall)
    return shape or cut
end

local afterLayout = guard(function(bar)
    if bar ~= barNow() then
        return
    end
    local lent = badges[bar] and badges[bar].lent
    local cut
    if bar.middle then
        cut = ns.CastShapes and ns.CastShapes.CutOf(bar) or (bar.fanRate or 0) * bar:GetHeight()
    end
    layIcon(bar, cut, atLeft(bar))
    placed = false
    if get("latency") == true then
        number = number or newNumber(bar)
        if number then
            placeNumber(bar, atLeft(bar), number)
            placed = true
        end
    end
    showNumber(bar)
    if lent and not badges[bar].lent then
        CastBar.Apply() -- in case that was all our hook was still there for
    end
end)

local moved = guard(function(key)
    local bar = barNow()
    if key and key ~= "unitframes.player" and key ~= "unitframes.target" then
        return
    end
    if bar and bar.middle and not InCombatLockdown() and toBottom(bar) == false then
        -- It may still stand where it had room. With our hook after it, this is not asked twice.
        local CB, _, module = inside()
        CB.Middle(bar, module.db.playerCastbar, plainNumber(bar.fillT) or 0, bar:GetHeight())
    end
end)

local function hasWords()
    return get("rank") ~= "off" or get("target") == true or get("kicker") == true
end

local paint = guard(function(bar)
    if bar == barNow() then
        if hasWords() then
            Words.Write(bar)
        end
        showNumber(bar)
    end
end)

-- DaylightUI may hear an event before or after us, so the bar is written here too. Not while it fades out: then it
-- keeps its last words, such as who interrupted you, though the next spell is on its way.
local heard = guard(function(_, event, ...)
    Words.Hear(event, ...)
    local bar = barNow()
    if bar and bar:IsShown() and (type(bar.duration) ~= "nil" or bar.instant or bar.holding) then
        Words.Write(bar)
    end
end)

local function listen()
    if not ear then
        ear = CreateFrame("Frame")
        ear:SetScript("OnEvent", heard)
    end
    ear:UnregisterAllEvents()
    for key, events in pairs(EVENTS) do
        local value = get(key)
        for _, event in ipairs(value and value ~= "off" and events or {}) do
            if event == "SPELL_TEXT_UPDATE" then
                ear:RegisterEvent(event)
            else
                ear:RegisterUnitEvent(event, "player")
            end
        end
    end
end

local run = guard(function()
    queued = false
    local CB = inside()
    if not CB then
        return
    end
    local bottom = get("align") == "bottom"
    local dressed = get("icon") == true or get("latency") == true or isBadge()
    local shapes = ns.CastShapes ~= nil and ns.CastShapes.On()
    if not bottom and not shapes then
        unhook("Middle")
    elseif not hooks.Middle then
        hooks.Middle = me.Wrap(CB, "Middle", aroundMiddle) or nil
    end
    if not bottom then
        stopMoves()
    elseif #moves == 0 then
        moves[1] = me.On("FramePlaced", moved)
        moves[2] = me.On("UnlockChanged", function()
            moved()
        end)
    end
    if dressed and not hooks.Layout then
        hooks.Layout = me.Hook(CB, "Layout", afterLayout) or nil
    end

    local bar, words = barNow(), hasWords()
    if bar and bar:IsShown() and (words or painter) then
        Words.Write(bar) -- also takes the parts away that were just switched off
    end
    if words then
        listen()
    end
    if not words and get("latency") ~= true then
        stopPainter()
    else
        if not words and ear then
            ear:UnregisterAllEvents()
            Words.Forget()
        end
        painter = painter or me.Paint("castbar", paint)
    end
    if number and get("latency") ~= true then
        number:Hide()
    end

    -- Last: outside a fight DaylightUI does this at once, with the hooks that are on now.
    local now = (bottom and "bottom" or "")
        .. (shapes and " shapes" or "")
        .. (get("icon") and " icon" or "")
        .. (get("latency") and " latency" or "")
    now = now
        .. " "
        .. iconScale()
        .. (CastBar.IsRound() and " round" or "")
        .. (CastBar.HasBorder() and " border" or "")
    if now ~= laid then
        laid = now
        layOut()
    end
    -- A lent icon goes back when DaylightUI lays the bar out, which waits for the end of a fight.
    local badge = bar and badges[bar]
    if not dressed and not (badge and badge.lent) then
        unhook("Layout")
    end
end)

--- Many calls are one.
function CastBar.Apply()
    if loggedIn and not queued and not ns.castBarError then
        queued = true
        C_Timer.After(0, run)
    end
end

me.On("SettingChanged", function(scope, path)
    if scope == "Lustre" and (path == "castBar" or string.sub(path, 1, 8) == "castBar.") then
        CastBar.Apply()
    end
end)

me.On("StyleChanged", CastBar.Apply) -- another profile comes without a word of its settings

me.On("Login", function()
    loggedIn = true
    if get("align") == "bottom" or get("icon") == true or get("latency") == true or isBadge() or hasWords() then
        run()
    end
end)
