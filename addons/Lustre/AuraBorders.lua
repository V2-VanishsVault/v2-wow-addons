-- The borders of buffs and debuffs: a place of its own on the Borders page, "Buffs and debuffs". The icons of
-- DaylightUI's buff bars, and those on the unit frames. Until the player picks, they look like small icons.
--
-- The game makes these buttons and locks them in a fight, with all that was made on them. So this file never touches
-- one by itself: DaylightUI's plugin call Paint (its API.md, kind "aura") hands us each button when it is open, and
-- what we ask for later waits in DUI.AfterRestrictions. An icon the game makes in the middle of a fight has
-- DaylightUI's border until the fight ends.
--
--   a buff    DaylightUI's own line round the icon takes our color (we claim "edge" and "border"), and thin lines of
--             ours lie on it. It stays as wide as DaylightUI's settings for these icons say, 2 pixels at first.
--   a debuff  Its line is the dispel color, drawn by the game, and says what can be taken off: never claimed, never
--             covered. Ours goes round it, in the gap between two icons.
--
-- All of ours lies behind the icon, which hides the middle, so one line is a plate of two halves and no frame is made.
-- There can be thousands of these icons (a raid's), so a style uses as few textures as it can. The size of a button may
-- be secret: none is read here.
--
-- This place is not in PLACES of BorderLooks.lua: nothing of it is a shell of ours, so a pick here lays no window or
-- frame out again, and it has no width and no light.
local _, ns = ...
if not ns.me then
    return
end

local DUI, me, API = ns.DUI, ns.me, ns.API
local Borders, Looks = ns.Borders, ns.BorderLooks
local Auras = {}
ns.AuraBorders = Auras

local PLACE = "buff"
local GAP, TILE_GAP = 3, 2 -- DaylightUI's room between two icons, in the frame's units; on party and raid tiles
-- Where the player's own room is. An icon does not say on which frame it is, so the least of those it can be counts.
local ROWS = {
    debuff = { "targetAuras", "focusAuras", "bossAuras", "arenaAuras" },
    selfdebuff = { "playerAuras", "petAuras", "personal.auras" },
}
local TILES = { "party", "raid", "raid20", "raid40" }
local TILE_ROWS = { gdebuff = "debuffs", gcc = "cc" }
local MOST_AROUND = 2 -- pixels: how wide the border round a debuff may be
local CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local MASKS = {
    TOPLEFT = "mask-round-tl.png",
    TOPRIGHT = "mask-round-tr.png",
    BOTTOMLEFT = "mask-round-bl.png",
    BOTTOMRIGHT = "mask-round-br.png",
}
local WHITE = "Interface\\Buttons\\WHITE8X8"
local GLASS = 0.38 -- how much color a clear edge has, as Glass.lua's

-- ---------------------------------------------------------------------------------------------
-- The styles, thin
-- ---------------------------------------------------------------------------------------------

-- What a style draws on T pixels: plates from the outside in, { how far in, color or "black", alpha, how far the color
-- goes to white }, and how strong the light along the top and the dark along the bottom are.
local function bevel(T, light, dark)
    if T < 3 then
        return { { 0, "color" } }, light, dark
    end
    return { { 0, "black" }, { 1, "color" }, T > 3 and { T - 1, "black" } or nil }, light, dark
end
local DRAW = {
    bezel = function(T, finished)
        return bevel(T, finished and 0.55 or 0.4, finished and 0.5 or 0.4)
    end,
    metal = function(T)
        return bevel(T, 0.6, 0.5)
    end,
    neon = function(T)
        if T < 2 then
            return { { 0, "color", 1, 0.3 } }
        end
        return { { 0, "color" }, { 1, "color", 1, 0.65 }, T > 2 and { T - 1, "color" } or nil }
    end,
    double = function(T)
        return { { 0, "color" }, T > 1 and { 1, "black" } or nil, T > 2 and { T - 1, "color" } or nil }
    end,
    glass = function()
        return { { 0, "color", GLASS } }, 0.5, 0
    end,
}
DRAW.jewel = DRAW.bezel -- (no room for a gem)

local look -- what the icons wear now (BorderLooks.lua), or nil
local sign -- the same as text, to tell a change

local BLACK = { { 0, 0, 0 } }
local function colorsOf(plate)
    if plate[2] == "black" then
        return BLACK
    end
    return look.style.metal and { look.rest } or look.read
end

-- A plate's color at a spot from left to right.
local function colorAt(plate, spot)
    local r, g, b = ns.Tints.At(colorsOf(plate), spot)
    local white = plate[4] or 0
    return r + (1 - r) * white, g + (1 - g) * white, b + (1 - b) * white
end

local function sweep(tex, plate, from, to)
    local a = plate[3] or 1
    local r, g, b = colorAt(plate, from)
    local r2, g2, b2 = colorAt(plate, to)
    DUI.Style.Gradient(tex, "HORIZONTAL", r, g, b, a, r2, g2, b2, a)
end

local function flat(tex, plate, spot)
    local r, g, b = colorAt(plate, spot)
    tex:SetVertexColor(r, g, b, plate[3] or 1)
end

-- ---------------------------------------------------------------------------------------------
-- Our pieces
-- ---------------------------------------------------------------------------------------------

-- button -> { parts, info, plates, light, dark, first, last }. Parts and info are DaylightUI's, of its last paint.
-- First and last are the outermost and the innermost plate.
local known = setmetatable({}, { __mode = "k" })
Auras.known = known

local function newTexture(btn)
    local tex = btn:CreateTexture(nil, "BACKGROUND")
    tex:SetTexture(WHITE)
    return tex
end

-- Two halves, as a texture takes three masks at most and a round plate needs four. inset: how far inside the button
-- its edge is (less than nothing: outside). radius: its corners'.
local function layPlate(btn, mine, i, layer, inset, radius)
    local plate = mine.plates[i]
    if not plate then
        plate = { left = newTexture(btn), right = newTexture(btn), masks = {} }
        mine.plates[i] = plate
    end
    plate.left:SetDrawLayer("BACKGROUND", layer)
    plate.right:SetDrawLayer("BACKGROUND", layer)
    plate.left:ClearAllPoints()
    plate.left:SetPoint("TOPLEFT", btn, "TOPLEFT", inset, -inset)
    plate.left:SetPoint("BOTTOMRIGHT", btn, "BOTTOM", 0, inset)
    plate.right:ClearAllPoints()
    plate.right:SetPoint("TOPLEFT", btn, "TOP", 0, -inset)
    plate.right:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -inset, inset)
    for _, key in ipairs(CORNERS) do
        local half = string.find(key, "LEFT") and plate.left or plate.right
        local mask = plate.masks[key]
        if radius > 0 then
            if not mask then
                mask = btn:CreateMaskTexture()
                mask:SetTexture(DUI.MEDIA .. MASKS[key], "CLAMP", "CLAMP")
                plate.masks[key] = mask
            end
            local x = string.find(key, "LEFT") and inset or -inset
            local y = string.find(key, "TOP") and -inset or inset
            mask:ClearAllPoints()
            mask:SetSize(radius, radius)
            mask:SetPoint(key, btn, key, x, y)
            if not mask.lustreOn then
                half:AddMaskTexture(mask)
                mask.lustreOn = true
            end
        elseif mask and mask.lustreOn then
            half:RemoveMaskTexture(mask)
            mask.lustreOn = nil
        end
    end
    plate.left:Show()
    plate.right:Show()
    return plate
end

-- The light along the top, or the dark along the bottom: one pixel of it, so that a thick or a clear edge has no patch
-- of white over a small icon. side: how far in from both ends, where the corners' curve meets that pixel.
local function layStrip(btn, mine, name, strength, layer, from, to, side)
    if not (strength and strength > 0) then
        return
    end
    local tex = mine[name] or newTexture(btn)
    mine[name] = tex
    local white, edge, down = name == "light" and 1 or 0, "TOP", -1
    if name == "dark" then
        edge, down = "BOTTOM", 1
    end
    tex:SetDrawLayer("BACKGROUND", layer)
    tex:SetVertexColor(white, white, white, strength)
    tex:ClearAllPoints()
    tex:SetPoint(edge .. "LEFT", btn, edge .. "LEFT", side, down * from)
    tex:SetPoint((edge == "TOP" and "BOTTOM" or "TOP") .. "RIGHT", btn, edge .. "RIGHT", -side, down * to)
    tex:Show()
end

local function hide(mine)
    for _, plate in pairs(mine.plates) do -- (a buff has no first one: that is DaylightUI's line)
        plate.left:Hide()
        plate.right:Hide()
    end
    for _, name in ipairs({ "light", "dark" }) do
        if mine[name] then
            mine[name]:Hide()
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- DaylightUI's pieces
-- ---------------------------------------------------------------------------------------------

local function number(value)
    return type(value) == "number" and not issecretvalue(value) and value or nil
end

-- How wide DaylightUI's line round a buff is, and the radius of the icon's corners, in the frame's units.
local function measures(btn, parts)
    local shape, shell = btn.edgeShape, parts.border
    -- (The line round a debuff on a unit frame has square corners, whatever the player's corners are.)
    local square = parts.edge ~= nil and parts.edgeR == nil
    if type(shape) == "table" and number(shape.T) then -- a buff bar's
        local inner = number(shape.F) or 0
        return shape.T, inner > 0 and inner + shape.T or 0
    elseif shell and type(shell.opts) == "table" then -- a unit frame's
        if shell.opts.borderAlpha == 0 then
            return 0, 0 -- the player has no border on these
        end
        return DUI.Pixel.Px(btn, number(shell.opts.borderPx) or 2), not square and number(shell.radius) or 0
    end
    return DUI.Pixel.Px(btn, 2), 0
end

local function spotOf(key)
    return string.find(key, "LEFT") and 0 or 1
end

-- A buff bar's line: two halves, and over the icon's corners caps in the innermost color.
local function paintEdge(parts, first, last)
    sweep(parts.edge, first, 0, 0.5)
    if parts.edgeR then
        sweep(parts.edgeR, first, 0.5, 1)
    end
    for key, tex in pairs(parts.caps or {}) do
        flat(tex, last, spotOf(key))
    end
end

-- A unit frame's: a thin shell of DaylightUI's.
local function paintShell(shell, first, last)
    for key, tex in pairs(shell.border or {}) do
        if key == "TOP" or key == "BOTTOM" then
            sweep(tex, first, 0, 1)
        else
            flat(tex, first, spotOf(key))
        end
    end
    for key, tex in pairs(shell.fillet or {}) do
        flat(tex, last, spotOf(key))
    end
end

-- ---------------------------------------------------------------------------------------------
-- One icon
-- ---------------------------------------------------------------------------------------------

local on = false -- we paint

-- The least room between two debuffs of a kind (info.frame) on the unit frames. Only rows that show count.
local function readGap(kind, tile)
    local least
    local function take(row, shown)
        local gap = type(row) == "table" and shown(row) and number(row.spacing or row.debuffSpacing)
        least = gap and math.min(least or gap, gap) or least
    end
    for _, path in ipairs(ROWS[kind] or {}) do
        take(API.GetSetting("UnitFrames", path), function(row)
            return row.debuffs ~= false
        end)
    end
    for _, path in ipairs(TILE_ROWS[kind] and TILES or {}) do
        take(API.GetSetting("UnitFrames", path .. ".auras." .. TILE_ROWS[kind]), function(row)
            return row.show ~= false
        end)
    end
    return least or tile and TILE_GAP or GAP
end

local gaps, gapsAt = {}, nil -- kind -> room, read once in a frame: a raid has hundreds of these icons
local function gapOf(info)
    if info.bar then
        return number(API.GetSetting("Buffs", "settings.debuff.spacing")) or GAP
    end
    local now, kind = GetTime(), info.frame or ""
    if gapsAt ~= now then
        gaps, gapsAt = {}, now
    end
    gaps[kind] = gaps[kind] or readGap(kind, info.tile)
    return gaps[kind]
end

-- Room round a debuff, in whole pixels: half the gap to the next icon, so that two borders do not meet.
local function around(btn, info)
    local gap = gapOf(info)
    return math.max(0, math.min(MOST_AROUND, math.floor(gap / DUI.Pixel.Px(btn, 1) / 2 + 0.01)))
end

local guard -- below

local function paint(btn, mine)
    local parts, info = mine.parts, mine.info
    hide(mine)
    mine.first, mine.last = nil, nil
    local draw = look and DRAW[look.style.id]
    if not draw then
        return
    end
    local one = DUI.Pixel.Px(btn, 1)
    local wide, radius = measures(btn, parts)
    local T = math.floor(wide / one + 0.5)
    local out, layer = 0, 1 -- over DaylightUI's line
    if not info.helpful and T > 0 then
        T = around(btn, info)
        out, layer = T * one, -7 -- under it
        radius = radius > 0 and radius + out or 0
    end
    if T < 1 then
        return
    end
    local list, light, dark = draw(T, look.finish ~= nil)
    mine.first, mine.last = list[1], list[#list]
    for i, plate in ipairs(list) do
        if i > 1 or not info.helpful then
            local inset = plate[1] * one
            local halves = layPlate(btn, mine, i, layer + i - 1, inset - out, math.max(0, radius - inset))
            sweep(halves.left, plate, 0, 0.5)
            sweep(halves.right, plate, 0.5, 1)
        end
    end
    local first = list[2] and list[1][2] == "black" and 1 or 0 -- (not on a dark outline)
    local curve = math.max(1, radius / one - first) -- of the corners there, in pixels
    local side = (first + curve - math.sqrt(curve - 0.25)) * one - out
    layStrip(btn, mine, "light", light, layer + 3, first * one - out, (first + 1) * one - out, side)
    layStrip(btn, mine, "dark", dark, layer + 3, first * one - out, (first + 1) * one - out, side)
    if not info.helpful then
        return
    elseif parts.edge then
        paintEdge(parts, mine.first, mine.last)
    elseif parts.border then
        local shell = parts.border
        paintShell(shell, mine.first, mine.last)
        -- DaylightUI paints this shell again for a glow of its own, and tells only this.
        if type(shell.opts) == "table" and shell.opts.onPaint == nil then
            shell.opts.onPaint = guard(function(s)
                if on and look and mine.first then
                    paintShell(s, mine.first, mine.last)
                end
            end)
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- In and out
-- ---------------------------------------------------------------------------------------------

local handle

-- All icons as they are to be now, once the game lets us.
local settle
local function settleLater()
    DUI.AfterRestrictions(settle, "Lustre:auraborders")
end

local function stop()
    on = false
    if handle then
        local was = handle
        handle = nil
        API.Off(was) -- DaylightUI paints its own line again
    end
    settleLater()
end

guard = ns.Guard("auraBordersError", stop)

local paintAll = guard(function()
    for btn, mine in pairs(known) do
        paint(btn, mine)
    end
end)

function settle()
    if on then
        return paintAll()
    end
    for _, mine in pairs(known) do
        ns.Try(hide, mine)
    end
end

-- The player moves the icons apart or together, or switches a row on: DaylightUI does not paint them for that.
local waiting = false
local function spaced()
    if not on or waiting then
        return
    end
    waiting = true
    C_Timer.After(0, function() -- (a slider says it many times)
        waiting, gapsAt = false, nil
        settleLater()
    end)
end
local SPACED = {
    Buffs = { "^settings%.debuff%.spacing$" },
    UnitFrames = { "[aA]uras%..*[sS]pacing$", "[aA]uras%.debuffs$", "%.auras%..*%.show$" },
}

-- DaylightUI painted a button: never while it is locked.
local painted = guard(function(btn, parts, info)
    local mine = known[btn] or { plates = {} }
    known[btn] = mine
    mine.parts, mine.info = parts, info or mine.info
    if on and mine.info then -- (without info nobody can tell a buff from a debuff)
        paint(btn, mine)
    end
end)

local function start()
    if on then
        return settleLater()
    end
    on = true
    handle = me.Paint("aura", painted, { owns = { "edge", "border" } })
    if not handle then
        on = false
        ns.Report("Lustre: DaylightUI did not let us paint the buffs")
    elseif not on then -- an error in the first paints, before there was a handle to give back
        stop()
    end
end

--- Whether this DaylightUI has all that the place needs.
function Auras.Known()
    return Borders.ready
        and ns.auraBordersError == nil
        and type(me.Paint) == "function"
        and type(API.Off) == "function"
        and type(DUI.MEDIA) == "string"
        and (DUI:GetModule("Buffs") ~= nil or DUI:GetModule("UnitFrames") ~= nil)
end

local own = { place = PLACE, rest = { 0, 0, 0 } }

-- The look the icons are to have: their own, or that of small icons.
local function lookNow()
    if not Auras.Known() then
        return nil
    end
    local id = Borders.PlaceStyle(PLACE)
    if id == "same" then
        return Looks.At("small")
    end
    for _, style in ipairs(Borders.STYLES) do
        if style.id == id then
            Looks.ReadOne(own, style)
            return own
        end
    end
end

local function signOf(one)
    local out = { one.style.id, one.finish or "" }
    for _, c in ipairs(one.style.metal and { one.rest } or one.read) do
        out[#out + 1] = string.format("%.4f %.4f %.4f", c[1], c[2], c[3])
    end
    return table.concat(out, " ")
end

local function refresh()
    local now = lookNow()
    now = now and now.style and DRAW[now.style.id] and now or nil
    local text = now and signOf(now) or nil
    if text == sign then
        return
    end
    look, sign = now, text
    if now then
        start()
    else
        stop()
    end
end

me.On("Login", refresh) -- after Borders.lua has read the looks: it asked first
me.On("StyleChanged", refresh)
me.On("SettingChanged", function(scope, path)
    if scope == "general" and path == "shellStyle" then
        refresh()
    end
    for _, pattern in ipairs(type(path) == "string" and SPACED[scope] or {}) do
        if string.find(path, pattern) then
            return spaced()
        end
    end
end)
-- Whom the place follows, and its own.
for _, place in ipairs({ "all", "frame", "small", PLACE }) do
    for _, name in ipairs({ "style", "color", "metal", "finish" }) do
        local key = Borders.SettingKey(place, name)
        if key then
            ns.OnSetting(key, refresh)
        end
    end
end
