-- A shine that runs over a border from the top left to the bottom right (ADR-0132). The border's own shape is laid once
-- more in white light (the textures shine-strip and shine-corner, by the same code as the shading), and a mask with a
-- slanted band lets it show only where the band is. An animation moves the mask, so nothing of ours runs each frame,
-- and the light can never fall on the contents: there is no picture of ours there.
-- The band is a line of 45 degrees. Moved straight to the right it crosses the frame corner to corner, and the mask
-- need only be a little larger than the frame is tall.
-- Borders.lua and Glass.lua call Lay after each layout of theirs. With the shine off no frame of ours is made.
local _, ns = ...
if not ns.me then
    return
end

local Shine = {}
ns.Shine = Shine

local ART = { art = "shine" }
local REACH = 0.16 -- of the mask: from the band's middle to where its light ends (scripts/border-textures.ts)
local LEAST = 150 -- the mask's side on a low frame, or the band would be too thin to see
local LONG, SHORT = 100, 20 -- a frame smaller than this gets none: icons, buttons, thin bars
local SPEED, QUICKEST, SLOWEST = 600, 0.9, 1.8 -- units a second, and the seconds one run takes
local WHITE, STRENGTH = 0.6, 0.9 -- how far the light is from the border's color to white

-- pause: seconds between two runs; none: it runs once, each time the frame opens.
local CHOICES = {
    { id = "off", label = "Off" },
    { id = "open", label = "When it opens" },
    { id = "calm", label = "Every 20 seconds", pause = 20 },
    { id = "often", label = "Every 8 seconds", pause = 8 },
}
local BY_ID = {}
for _, choice in ipairs(CHOICES) do
    BY_ID[choice.id] = choice
end

function Shine.Choices()
    return CHOICES
end

--- A saved choice as we know it: an unknown one is off.
function Shine.Known(id)
    return BY_ID[id] and id or "off"
end

-- From Borders.lua: newRing and layoutRing as there; newRing's last argument sees each texture, also one made later.
-- ask(s): the choice for a shell (nil: it has no border of ours),
-- the border's color, how see-through it is, and the portrait set into it.
local newRing, layoutRing, ask
function Shine.Use(new, layout, about)
    newRing, layoutRing, ask = new, layout, about
end

local sets = setmetatable({}, { __mode = "k" }) -- shell, or the frame of a picture -> what we made on it

local function stop(set)
    for _, sheet in ipairs(set.sheets) do
        sheet.group:Stop()
    end
end

-- wait: the pause comes before the run, not after it.
local function play(set, wait)
    stop(set)
    local pause = set.on and BY_ID[set.id].pause or 0
    set.began = not wait and GetTime() or nil
    if set.on and ns.API.MotionOn() then -- (without a run the mask stands off the frame: no light)
        for _, sheet in ipairs(set.sheets) do
            sheet.move:SetStartDelay(wait and pause or 0)
            sheet.move:SetEndDelay(wait and 0 or pause)
            sheet.group:Play()
        end
    end
end

-- A frame with a mask of its own, as a mask stands on the frame of what it cuts, and what moves it.
local function newSheet(parent)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)
    frame:EnableMouse(false)
    local mask = frame:CreateMaskTexture()
    mask:SetTexture(ns.Texture("shine-band"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    local group = frame:CreateAnimationGroup()
    local move = group:CreateAnimation("Translation")
    move:SetTarget(mask)
    move:SetSmoothing("IN_OUT")
    return { frame = frame, mask = mask, group = group, move = move }
end

local function newSet(parent, over, own)
    -- The edges lie among the border's own layers, the corners over the contents, as the shading does.
    local edges, corners = newSheet(parent), newSheet(over)
    local function dress(tex, isCorner)
        tex:SetBlendMode("ADD")
        tex:AddMaskTexture((isCorner and corners or edges).mask)
    end
    local set = { sheets = { edges, corners }, ring = own and {} or newRing(edges.frame, corners.frame, 6, dress) }
    edges.frame:SetScript("OnShow", function()
        ns.Try(play, set)
    end)
    edges.frame:SetScript("OnHide", function()
        ns.Try(stop, set)
    end)
    return set
end

local function setRun(set, s, id, W, H)
    local side = math.max(LEAST, H / (1 - 2 * REACH))
    local out = H / 2 + REACH * side -- where the band is off the frame, from its side to the mask's middle
    local way = W + 2 * out
    set.seconds = math.min(SLOWEST, math.max(QUICKEST, way / SPEED))
    for _, sheet in ipairs(set.sheets) do
        sheet.mask:ClearAllPoints()
        sheet.mask:SetSize(side, side)
        sheet.mask:SetPoint("CENTER", s, "LEFT", -out, 0)
        sheet.move:SetOffset(way, 0)
        sheet.move:SetDuration(set.seconds)
        sheet.group:SetLooping(BY_ID[id].pause and "REPEAT" or "NONE")
    end
end

--- Takes the shine off a shell, or off a picture's frame.
function Shine.Hide(s)
    local set = sets[s]
    if set and set.on then
        set.on, set.id = false, nil
        stop(set)
        for _, sheet in ipairs(set.sheets) do
            sheet.frame:Hide()
        end
    end
end

--- Lays the shine on any border. g: T, R, one, W, H, l, r, bare, cover, as layoutRing takes it. color: the border's.
--- g.lay(frame, mask, pieces): lays a border of another shape itself, on that frame, each piece cut by that mask.
--- It starts anew only when the choice or the size is another one.
function Shine.Draw(s, over, g, id, color, alpha)
    if id == nil or id == "off" then
        return Shine.Hide(s)
    end
    local set = sets[s]
    if not set then
        set = newSet(s, over, g.lay ~= nil)
        sets[s] = set
    end
    set.sheets[1].frame:SetFrameLevel(s:GetFrameLevel())
    set.sheets[2].frame:SetFrameLevel(over:GetFrameLevel() + 1)
    if g.lay then
        g.lay(set.sheets[1].frame, set.sheets[1].mask, set.ring)
    else
        layoutRing(set.ring, s, ART, g)
    end
    if g.cover then -- the side under a portrait: its ring stands there
        set.ring[g.cover.right and "RIGHT" or "LEFT"]:Hide()
    end
    for _, tex in pairs(set.ring) do
        tex:SetVertexColor(
            color[1] + (1 - color[1]) * WHITE,
            color[2] + (1 - color[2]) * WHITE,
            color[3] + (1 - color[3]) * WHITE,
            STRENGTH * (alpha or 1)
        )
    end
    if set.on and set.id == id and set.w == g.W and set.h == g.H then
        return
    end
    -- Only the size is new: a first run on its way starts over. Else it waits out a pause, or a frame that often
    -- grows and shrinks would shine each time. One that runs when the frame opens is done.
    local grown = set.on and set.id == id
    local under = grown and set.began and GetTime() - set.began < set.seconds
    local again = not grown or under or BY_ID[id].pause ~= nil
    set.on, set.id, set.w, set.h = true, id, g.W, g.H
    stop(set)
    setRun(set, s, id, g.W, g.H)
    for i = #set.sheets, 1, -1 do -- the edges last: showing them starts both
        set.sheets[i].frame:Show()
    end
    if again and set.sheets[1].frame:IsVisible() then
        play(set, grown and not under)
    end
end

-- A tooltip opens at every step of the mouse: it would never stop shining.
local function onTooltip(frame)
    for _ = 1, 3 do
        if not frame then
            return false
        elseif frame:GetObjectType() == "GameTooltip" then
            return true
        end
        frame = frame:GetParent()
    end
    return false
end

local last = setmetatable({}, { __mode = "k" }) -- shell -> { over, g }: its last layout

--- After a shell's layout. Aura buttons and those DaylightUI wants left quiet take no script, so they get none; small
--- ones and sizes nobody may read neither.
function Shine.Lay(s, over, g)
    local id, color, alpha, cover = ask(s)
    last[s] = { over, g }
    local W, H = g.W, g.H
    if
        id == nil
        or id == "off"
        or not (W and H)
        or math.max(W, H) < LONG
        or math.min(W, H) < SHORT
        or ns.BorderLooks.aura[s]
        or s.opts.quiet
        or onTooltip(s:GetParent())
    then
        return Shine.Hide(s)
    end
    local bare = g.bare or s.opts.coveredEnd
    Shine.Draw(s, over, {
        T = g.T,
        R = g.R,
        one = g.one,
        W = W,
        H = H,
        l = g.l,
        r = g.r,
        bare = bare,
        cover = cover,
    }, id, color, alpha)
end

--- DaylightUI's switch "Motion effects" was turned.
function Shine.Motion()
    for _, set in pairs(sets) do
        if set.on and set.sheets[1].frame:IsVisible() then
            play(set)
        end
    end
end

--- Its portrait came, went or moved.
function Shine.Relay(s)
    if last[s] and sets[s] and sets[s].on then
        Shine.Lay(s, last[s][1], last[s][2])
    end
end

--- At each paint: a shell that has another border now has no shine of ours.
function Shine.Check(s)
    if sets[s] and sets[s].on and ask(s) == nil then
        Shine.Hide(s)
    end
end
