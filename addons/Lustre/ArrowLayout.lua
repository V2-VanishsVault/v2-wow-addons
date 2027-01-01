-- What stands around an arrow that shows the way: the Ring and the Pill. "Arrow", the third layout, has nothing around
-- it, and then nothing here is made.
--
--   Ring   the arrow in a dark round dial with a thin light ring and a mark for north. Below it the distance, the time
--          and the name
--   Pill   a low dark box. The arrow is small in a tinted square at its left end, the distance and the time stand
--          beside it, the name below the box
--
--   local plate = ns.ArrowLayout.Attach(host, { level = 1 })   in the middle of host
--   plate.Set("ring", size, height, bare)   size = the player's; height = how tall the arrow is there without a layout;
--                                           bare = true: no words, the other AddOn shows its own
--   plate.Hold(arrow)                       puts an arrow of ArrowArt.lua in its place, as large as it has to be there
--   plate.SetWords(distance, time, name, floor)   each a text or nil: what is not known leaves no gap. floor = "up",
--                                           "down" or nil
--   plate.SetNorth(facing)                  GetPlayerFacing's answer; nil hides the mark
--   plate.SetShown(on), plate.SetLift(units), plate.Size() = how wide and high it is
--   plate.Release()                         hides it and keeps it for the next Attach
--
-- The dial's border is the one of Day and Night's ring (DayArc/Rim.lua), the box is DaylightUI's: so both wear the
-- player's border style. The words are in a frame with a scale of its own, and nothing else is: a border inside a
-- scaled frame would not lie on whole pixels.
local _, ns = ...
if not ns.me then
    return
end

local API = ns.API
local Layout = {}
ns.ArrowLayout = Layout

--- As the page lists them. An id is saved in the player's settings.
Layout.LIST = {
    { id = "arrow", label = "Arrow" },
    { id = "ring", label = "Ring" },
    { id = "pill", label = "Pill" },
}

-- All sizes are for an arrow that is BASE high without a layout, at size 1.
local BASE, LEAST = 46, 0.85 -- a smaller arrow makes a smaller plate, down to this: the words have to stay readable
local DIAL, IN_DIAL = 72, 41
local EDGE = 0.45 -- where the dial ends in its file, as in scripts/arrow-layout-textures.ts
local RIM = 0.6 -- the border of something this small, beside one on a frame
local HIGH, TILE, PAD, IN_TILE = 44, 34, 5, 23
local GAP, RIGHT, NARROW, STEP = 9, 12, 104, 8 -- the box grows in steps, so that it does not follow each digit
local NAME, LINES = 168, 3 -- Polestar may put a timer or a warning over the name
local FAR, NEAR = 4, 1 -- from the dial or the box to the words, and between two lines
local ROOMS = { ring = { 124, 130, 29 }, pill = { 144, 64, 10 } } -- with words, for an example on a page
local LIGHT = { 0.86, 0.89, 0.95 }
local DIM = 0.3 -- a border color darker than this leaves the thin ring light

--- How much larger or smaller all of it is for an arrow that is so high without a layout.
function Layout.Scale(size, height)
    return size * math.max(LEAST, height / BASE)
end

--- How far up a Ring without words stands, so that it ends where the other AddOn's arrow ends: its words are below.
function Layout.Clear(size, height)
    return math.max(0, DIAL / 2 - height / 2 / Layout.Scale(size, height))
end

--- For an example: how wide and high a layout is with a short name, at scale 1, and the lift that centers it.
function Layout.Room(kind)
    return unpack(ROOMS[kind])
end

local function piece(parent, name, layer, level)
    local tex = parent:CreateTexture(nil, layer, nil, level)
    tex:SetTexture(ns.Texture("arrow-layout/" .. name, "png"), "CLAMP", "CLAMP", "TRILINEAR")
    return tex
end

local function line(parent, size)
    local text = API.Text(parent, size, "CENTER")
    text:SetShadowColor(0, 0, 0, 0.9) -- over the world, not over a window
    text:SetShadowOffset(1, -1)
    return text
end

-- Puts a text in a line and says whether there is one.
local function say(text, words)
    local there = type(words) == "string" and words ~= ""
    text:SetShown(there)
    text:SetText(there and words or "")
    return there
end

-- The thin ring's color: that of the player's border, when one can see it on the dark dial.
local function ringColor(border)
    local stops = (border.heavy or border.style) and border.bands or border.lines
    local r, g, b = ns.Tints.At(stops, 0.5)
    if math.max(r, g, b) < DIM then
        return LIGHT[1], LIGHT[2], LIGHT[3]
    end
    return r + (1 - r) * 0.35, g + (1 - g) * 0.35, b + (1 - b) * 0.35
end

local spare = {}

local function build(host)
    local plate, frame = {}, CreateFrame("Frame", nil, host)
    frame:SetSize(1, 1)
    frame:EnableMouse(false)
    plate.frame = frame

    local words = CreateFrame("Frame", nil, frame)
    words:SetSize(1, 1)
    words:SetPoint("CENTER", frame, "CENTER", 0, 0)
    local dist, time, name = line(words, "title"), line(words, "body"), line(words, "small")
    name:SetWidth(NAME)
    name:SetWordWrap(true)
    name:SetMaxLines(LINES)
    local floor = piece(words, "floor", "OVERLAY")
    floor:SetSize(13, 13)

    local dial, box -- made when one is first wanted
    local kind, scale, bare = nil, 1, false
    local said = {} -- the words that show now
    local lift, wide, level = 0, NARROW, 1

    local function makeDial()
        dial = CreateFrame("Frame", nil, frame)
        dial:SetPoint("CENTER", frame, "CENTER", 0, 0)
        dial.glass = piece(dial, "dial", "BACKGROUND")
        dial.ring = piece(dial, "ring", "ARTWORK", 1)
        for _, tex in ipairs({ dial.glass, dial.ring }) do
            tex:SetPoint("CENTER", dial, "CENTER", 0, 0)
        end
        -- The border, over the glass and under the mark.
        dial.edge = CreateFrame("Frame", nil, dial)
        dial.edge:SetPoint("CENTER", dial, "CENTER", 0, 0)
        dial.rim = ns.DayRim.New(dial.edge)
        dial.top = CreateFrame("Frame", nil, dial)
        dial.top:SetAllPoints(dial)
        dial.north = piece(dial.top, "north", "OVERLAY")
        dial.north:SetPoint("CENTER", dial, "CENTER", 0, 0)
        dial.north:Hide()
    end

    local function paintDial()
        local side = DIAL * scale
        local border = ns.Borders.Round("frame")
        dial:SetSize(side, side)
        dial.glass:SetSize(side / (2 * EDGE), side / (2 * EDGE))
        local thin = side
        if border.heavy or border.light then
            dial.edge:SetSize(side / 0.98, side / 0.98)
            local _, thick = dial.rim.Draw("ring", side / 0.98, side / 0.98, border, RIM, 0)
            thin = border.heavy and side - thick or side -- just inside it
        else
            dial.rim.Hide()
        end
        dial.ring:SetSize(thin / (2 * EDGE), thin / (2 * EDGE))
        dial.ring:SetVertexColor(ringColor(border))
        dial.north:SetSize(side / (2 * EDGE), side / (2 * EDGE))
    end

    local function makeBox()
        box = CreateFrame("Frame", nil, frame)
        box:SetPoint("CENTER", frame, "CENTER", 0, 0)
        box.tile = CreateFrame("Frame", nil, box)
        box.wash = piece(box.tile, "tile", "ARTWORK")
        box.wash:SetAllPoints(box.tile)
    end

    local function paintBox()
        box.tile:SetSize(TILE * scale, TILE * scale)
        box.tile:ClearAllPoints()
        box.tile:SetPoint("LEFT", box, "LEFT", PAD * scale, 0)
        box.wash:SetVertexColor(API.Accent())
    end

    -- Where each line stands, in the scale of the words. What is missing closes up.
    local function stack()
        local d, t, n = said.dist ~= nil, said.time ~= nil, said.name ~= nil
        dist:ClearAllPoints()
        time:ClearAllPoints()
        name:ClearAllPoints()
        if kind == "ring" then
            local last, to, gap = words, "CENTER", DIAL / 2 + FAR
            for _, text in ipairs({ d and dist or false, t and time or false, n and name or false }) do
                if text then
                    text:SetPoint("TOP", last, to, 0, -gap)
                    last, to, gap = text, "BOTTOM", NEAR + (text == time and 1 or 0)
                end
            end
        else
            local room =
                math.max(d and dist:GetStringWidth() + (said.floor and 17 or 0) or 0, t and time:GetStringWidth() or 0)
            local now = 2 * PAD + TILE -- only the arrow
            if room > 0 then
                now = PAD + TILE + GAP + math.ceil(room) + RIGHT
                now = math.max(NARROW, math.ceil(now / STEP) * STEP)
            end
            if now ~= wide then
                wide = now
                box:SetSize(wide * scale, HIGH * scale)
                API.Skin(box, { bgAlpha = 0.9 })
            end
            local left = -wide / 2 + PAD + TILE + GAP
            if d then
                dist:SetPoint("LEFT", words, "CENTER", left, t and 8 or 0)
            end
            if t then
                time:SetPoint("LEFT", words, "CENTER", left, d and -10 or 0)
            end
            if n then
                name:SetPoint("TOP", words, "CENTER", 0, -(HIGH / 2 + FAR))
            end
        end
        floor:ClearAllPoints()
        if kind == "ring" then
            floor:SetPoint("RIGHT", dist, "LEFT", -4, 0)
        else
            floor:SetPoint("LEFT", dist, "RIGHT", 4, 0)
        end
        floor:SetShown(d and said.floor ~= nil)
    end

    function plate.Set(what, size, height, silent)
        kind, bare = what, silent == true
        scale = Layout.Scale(size, height)
        words:SetScale(scale)
        words:SetShown(not bare)
        if kind == "ring" then
            if not dial then
                makeDial()
            end
            dial:SetFrameLevel(level)
            dial.edge:SetFrameLevel(level + 1)
            dial.top:SetFrameLevel(level + 2)
            paintDial()
        else
            if not box then
                makeBox()
            end
            box:SetFrameLevel(level)
            box.tile:SetFrameLevel(level + 2)
            paintBox()
            wide = nil -- laid out and skinned anew
        end
        words:SetFrameLevel(level + 3)
        if dial then
            dial:SetShown(kind == "ring")
        end
        if box then
            box:SetShown(kind ~= "ring")
        end
        dist:SetTextColor(1, 1, 1)
        time:SetTextColor(API.Accent())
        name:SetTextColor(0.92, 0.93, 0.96)
        floor:SetVertexColor(API.Accent())
        plate.SetLift(lift, true)
        stack()
    end

    function plate.Hold(arrow)
        local spot = kind == "ring" and dial or box.tile
        arrow.frame:ClearAllPoints()
        arrow.frame:SetPoint("CENTER", spot, "CENTER", 0, 0)
        arrow.frame:SetFrameLevel(level + 4)
    end

    --- How tall the arrow is in there at size 1, for its SetHeight.
    function plate.ArrowHeight(size)
        return (kind == "ring" and IN_DIAL or IN_TILE) * scale / size
    end

    function plate.SetWords(d, t, n, updown)
        if bare or said.d == d and said.t == t and said.n == n and said.updown == updown then
            return
        end
        said.d, said.t, said.n, said.updown = d, t, n, updown
        said.dist = say(dist, d) and d or nil
        said.time = say(time, t) and t or nil
        said.name = say(name, n) and n or nil
        said.floor = (updown == "up" or updown == "down") and updown or nil
        floor:SetTexCoord(0, 1, said.floor == "down" and 1 or 0, said.floor == "down" and 0 or 1)
        stack()
    end

    local north = nil
    function plate.SetNorth(facing)
        if kind ~= "ring" then
            return
        elseif issecretvalue(facing) or type(facing) ~= "number" then
            north = nil
            dial.north:Hide()
        elseif facing ~= north then
            north = facing
            dial.north:SetRotation(-facing)
            dial.north:Show()
        end
    end

    function plate.SetShown(on)
        frame:SetShown(on)
    end

    --- Moves it up from the middle of its host, so that a button of the other AddOn below stays free.
    function plate.SetLift(units, again)
        if units ~= lift or again then
            lift = units
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", plate.spot, "CENTER", 0, lift * scale)
        end
    end

    function plate.Size()
        if kind == "ring" then
            return DIAL * scale, DIAL * scale
        end
        return wide * scale, HIGH * scale
    end

    function plate.Release()
        frame:Hide()
        frame:ClearAllPoints()
        frame:SetParent(UIParent)
        bare = false
        plate.SetWords()
        spare[#spare + 1] = plate
    end

    -- For Attach only.
    function plate.Reset(spot, at)
        plate.spot, level, lift, north = spot, at, 0, nil
        if dial then
            dial.north:Hide()
        end
        frame:SetPoint("CENTER", spot, "CENTER", 0, 0)
        frame:SetFrameLevel(at)
        frame:Show()
    end
    return plate
end

--- o: level = how far above the host; spot = the region to stand on, the host itself when left out.
function Layout.Attach(host, o)
    local plate = table.remove(spare) or build(host)
    plate.frame:SetParent(host)
    plate.Reset(o and o.spot or host, host:GetFrameLevel() + (o and o.level or 1))
    return plate
end
