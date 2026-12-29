-- What a bar is made of (ADR-0141): DaylightUI's own box, or one of our realistic materials with a frame round it.
-- tools/info-bar-art/build.ts makes them.
--
-- A material is one long picture that ends where it begins, 4096 x 64, in two files a and b. They are laid one after
-- the other along the bar. So it repeats only after 2048 units, and no two bars start at the same place. A bar up to
-- 32 thick shows a slice of its middle, a thicker one shows it larger: it is never squeezed. On an upright bar we swap
-- the picture's two axes, so that it runs down the bar. The frame has its top and left side lit, the others in shade.
local _, ns = ...
if not ns.me then
    return
end

local IB, API = ns.InfoBar, ns.API

--- The looks, in the order the player sees them.
IB.LOOKS = {
    { id = "daylight", name = "Like DaylightUI" },
    { id = "rock", name = "Rock" },
    { id = "metal", name = "Metal" },
    { id = "wood", name = "Wood" },
    { id = "glass", name = "Glass" },
    { id = "warrior", name = "Warrior" },
    { id = "paladin", name = "Paladin" },
    { id = "priest", name = "Priest" },
    { id = "shaman", name = "Shaman" },
    { id = "druid", name = "Druid" },
    { id = "rogue", name = "Rogue" },
    { id = "mage", name = "Mage" },
    { id = "warlock", name = "Warlock" },
    { id = "hunter", name = "Hunter" },
}
--- The sky behind the clock's line, 512 x 32: midnight at both ends, noon in the middle.
IB.SKY = ns.Texture("infobar/sky")

local LONG, HIGH = 2048, 64 -- the size of one file, in pixels
local DENSE = 2 -- pixels for each unit, on a bar no thicker than HIGH / DENSE
local LOOP = LONG * 2
local STARTS = { b1 = 0, b2 = 0.62, b3 = 0.31, b4 = 0.81 } -- where in the loop each bar begins
local ALPHA = { glass = 0.88 } -- the world shows through a little
local EDGE = 3 -- how wide the frame is
local SHADE = 0.62 -- the frame's color on its two sides away from the light

-- The color of each frame. scripts/info-bar-look-sheet.ts has the same.
local FRAMES = {
    rock = 0x6e6a64,
    metal = 0x9aa4b2,
    wood = 0x8a5c34,
    glass = 0xb4c8dc,
    warrior = 0x8c8488,
    paladin = 0xe0b050,
    priest = 0xe4e0d4,
    shaman = 0x5c7890,
    druid = 0x7a6a3c,
    rogue = 0x70707c,
    mage = 0x7cb0ec,
    warlock = 0x7c54a4,
    hunter = 0xa87c48,
}

local dressed = setmetatable({}, { __mode = "k" }) -- by frame: what we made for it

local function rgb(color)
    return math.floor(color / 65536) / 255, math.floor(color / 256) % 256 / 255, color % 256 / 255
end

-- A frame of ours that fills the bar and lies under everything on it.
local function under(frame)
    local out = CreateFrame("Frame", nil, frame)
    out:SetAllPoints(frame)
    out:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    return out
end

-- Lays the two files one after the other until the bar is full.
local function fit(state)
    local width, height = state.art:GetSize()
    if issecretvalue(width) or issecretvalue(height) or width <= 0 or height <= 0 then
        return
    end
    local long, thick = width, height
    if state.upright then
        long, thick = height, width
    end
    local dense = math.min(DENSE, HIGH / thick)
    local slice = thick * dense / HIGH
    local top, bottom = 0.5 - slice / 2, 0.5 + slice / 2
    local pixel = (STARTS[state.bar] or 0) * LOOP
    local at, used = 0, 0
    while long - at > 0.01 do
        used = used + 1
        local strip = state.strips[used]
        if not strip then
            strip = state.art:CreateTexture(nil, "BACKGROUND")
            state.strips[used] = strip
        end
        local from = pixel % LONG
        local size = math.min((LONG - from) / dense, long - at)
        local left, right = from / LONG, (from + size * dense) / LONG
        strip:SetTexture(state.files[pixel % LOOP < LONG and 1 or 2], "CLAMP", "CLAMP")
        strip:SetAlpha(state.alpha)
        strip:ClearAllPoints()
        if state.upright then
            strip:SetPoint("TOPLEFT", 0, -at)
            strip:SetSize(thick, size)
            strip:SetTexCoord(left, top, right, top, left, bottom, right, bottom)
        else
            strip:SetPoint("TOPLEFT", at, 0)
            strip:SetSize(size, thick)
            strip:SetTexCoord(left, right, top, bottom)
        end
        strip:Show()
        at, pixel = at + size, pixel + size * dense
    end
    for i = used + 1, #state.strips do
        state.strips[i]:Hide()
    end
end

local function makeArt(state, frame)
    local art = under(frame)
    state.art = art
    state.strips = {}
    local sides = {}
    for i, name in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local side = art:CreateTexture(nil, "BORDER", nil, i > 2 and 1 or 0)
        side:SetTexture(ns.Texture("infobar/trim"))
        sides[name] = side
    end
    sides.TOP:SetPoint("TOPLEFT")
    sides.TOP:SetPoint("TOPRIGHT")
    sides.TOP:SetHeight(EDGE)
    sides.TOP:SetTexCoord(0, 1, 0, 1)
    sides.BOTTOM:SetPoint("BOTTOMLEFT")
    sides.BOTTOM:SetPoint("BOTTOMRIGHT")
    sides.BOTTOM:SetHeight(EDGE)
    sides.BOTTOM:SetTexCoord(0, 1, 1, 0)
    sides.LEFT:SetPoint("TOPLEFT", 0, -EDGE)
    sides.LEFT:SetPoint("BOTTOMLEFT", 0, EDGE)
    sides.LEFT:SetWidth(EDGE)
    sides.LEFT:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1)
    sides.RIGHT:SetPoint("TOPRIGHT", 0, -EDGE)
    sides.RIGHT:SetPoint("BOTTOMRIGHT", 0, EDGE)
    sides.RIGHT:SetWidth(EDGE)
    sides.RIGHT:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
    state.sides = sides
    art:SetScript("OnSizeChanged", function()
        ns.Try(fit, state)
    end)
end

--- Dresses a frame. Call it again for another look, and after a new size: DaylightUI's box asks for that. look = an
--- id of IB.LOOKS; one we do not know gives DaylightUI's box, nil takes everything off. opts.upright = the bar stands;
--- opts.id = which bar it is, so that each shows another stretch of the material.
function IB.Look(frame, look, opts)
    local state = dressed[frame]
    if not state then
        if look == nil then
            return
        end
        state = {}
        dressed[frame] = state
    end
    local color = look and FRAMES[look]
    if look and not color then
        -- DaylightUI hangs its box on the frame it is given, so it gets one of ours, which can be hidden.
        if not state.box then
            state.box = under(frame)
            state.box:SetFrameLevel(math.max(1, frame:GetFrameLevel()))
        end
        state.box:Show()
        API.Skin(state.box, {})
    elseif state.box then
        state.box:Hide()
    end
    if not color then
        if state.art then
            state.art:Hide()
        end
        return
    end
    if not state.art then
        makeArt(state, frame)
    end
    state.upright = opts ~= nil and opts.upright == true
    state.bar = opts and opts.id
    state.alpha = ALPHA[look] or 1
    local file = "infobar/look-" .. look
    state.files = { ns.Texture(file .. "-a", "blp"), ns.Texture(file .. "-b", "blp") }
    local r, g, b = rgb(color)
    for name, side in pairs(state.sides) do
        local k = (name == "TOP" or name == "LEFT") and 1 or SHADE
        side:SetVertexColor(r * k, g * k, b * k)
    end
    fit(state)
    state.art:Show()
end
