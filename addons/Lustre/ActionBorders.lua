-- The borders of action buttons (ADR-0147): a place of its own on the Borders page, "Action buttons".
--
-- DaylightUI's action buttons have a thin border of their own thickness, 3 pixels unless the player says otherwise,
-- and that leaves a style nothing to be drawn on. So while action buttons have a border of ours, each gets a look with
-- another border: as wide as BorderWidth.lua finds right for the button, and Daylight's own kind. DaylightUI then lays
-- out the button from it, the icon, the cooldown and every wash inside the border. A square button's border is a shell,
-- which Borders.lua draws like any other.
--
-- A button in another shape (circle, diamond, hexagon, octagon, shield) draws none of its shell. DaylightUI fills two
-- shapes behind the icon with the outline's and the band's color and cuts their middle out. We lay thin rings of the
-- same shape over them (below: RINGS), so the shading follows every shape without a picture for each.
--
-- What a button says with its border stays DaylightUI's: proc, pressed, pointed at, stance, active. Its color is under
-- our rings, which step back while it stands. Nothing here touches the button itself, its attributes or its scripts:
-- only textures on DaylightUI's own frame behind the icon. DaylightUI lays buttons out outside of fights only.
local _, ns = ...
if not ns.me then
    return
end

local DUI, me = ns.DUI, ns.me
local Width = ns.BorderWidth
local Actions = {}
ns.ActionBorders = Actions

local LEAST = 3 -- pixels: DaylightUI draws no band under it, and a style is drawn on the band
local LIT = 0.35 -- how much of our shading stays over a border that says something

local function skin()
    return ns.Internal("ActionBars", "Skin")
end

local NEEDS = { "Apply", "LookFor", "Shape", "PaintShape", "ShapeOf", "GetParts" }

--- Whether DaylightUI's action bars are there, with all we need of them.
function Actions.Known()
    local Skin = skin()
    if not Skin then
        return false
    end
    for _, name in ipairs(NEEDS) do
        if type(Skin[name]) ~= "function" then
            return false
        end
    end
    return true
end

--- Whether a frame is one of its buttons.
function Actions.Has(frame)
    return Actions.Known() and skin().GetParts(frame) ~= nil
end

-- ---------------------------------------------------------------------------------------------
-- The look a button gets
-- ---------------------------------------------------------------------------------------------

local views = {} -- DaylightUI's look -> { [pixels] = the same with our border }
local isView = setmetatable({}, { __mode = "k" })
local version

local function viewOf(L, px)
    local now = skin().version
    if version ~= now then -- the settings changed, and with them the tables
        version, views = now, {}
    end
    views[L] = views[L] or {}
    local view = views[L][px]
    if not view then
        view = setmetatable({ border = px, borderStyle = "daylight", borderColor = "shell" }, { __index = L })
        views[L][px], isView[view] = view, true
    end
    return view
end

local function pxOf(button, L)
    local w, h = Width.Size(button)
    local base = 16 -- (no limit by DaylightUI's General: these buttons never had its thickness)
    if not w then
        return math.max(LEAST, type(L.border) == "number" and L.border or LEAST)
    end
    return Width.Px(base, w, h, ns.Borders.WidthOf("action"), LEAST)
end

-- ---------------------------------------------------------------------------------------------
-- The rings of a shape
-- ---------------------------------------------------------------------------------------------

local WHITE, BLACK = { 1, 1, 1 }, { 0, 0, 0 }

-- What a style lays over the band, outermost first. T: the border's width in pixels; the band runs from 1 to T. Each is
-- { from, to, color, alpha at the top, alpha at the bottom }.
local function bevel(T, light, shade)
    local rings = { { 1, T, WHITE, light, 0 }, { 1, T, BLACK, 0, shade } }
    if T > 3 then
        rings[3] = { T - 1, T, BLACK, 1, 1 } -- the line round the icon
    end
    return rings
end
local RINGS = {
    bezel = function(T)
        return bevel(T, 0.55, 0.6)
    end,
    metal = function(T)
        local rings = bevel(T, 0.75, 0.65)
        rings[#rings + 1] = { 1, 2, WHITE, 0.6, 0.15 } -- the turned edge catches the light
        return rings
    end,
    neon = function(T)
        local t = T - 1
        local core = math.max(1, t - 2)
        local from = 1 + math.floor((t - core) / 2)
        return { { from, from + core, WHITE, 0.7, 0.7 } }
    end,
    double = function(T)
        local t = T - 1
        local line = math.max(1, math.floor(t * 0.35 + 0.5))
        if t < 3 then
            return {}
        end
        return { { 1 + line, T - line, BLACK, 1, 1 } }
    end,
    glass = function(T)
        return { { 0, 1, BLACK, 0.45, 0.45 }, { 1, T, WHITE, 0.55, 0.1 }, { T - 1, T, BLACK, 0.35, 0.35 } }
    end,
}
RINGS.jewel = RINGS.bezel
local GLASS = 0.38 -- how much color a clear edge has, as Glass.lua's

local ringsOf = setmetatable({}, { __mode = "k" }) -- a button's parts -> its rings
Actions.rings = ringsOf

local function hide(st)
    for _, ring in ipairs(ringsOf[st] or {}) do
        ring.tex:Hide()
    end
end

local function newRing(back)
    local ring = { tex = back:CreateTexture(nil, "BORDER", nil, 3), hole = back:CreateMaskTexture() }
    ring.tex:AddMaskTexture(ring.hole)
    return ring
end

local function span(object, to, inset)
    object:ClearAllPoints()
    object:SetPoint("TOPLEFT", to, "TOPLEFT", inset, -inset)
    object:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT", -inset, inset)
end

local function look()
    return ns.BorderLooks.of.action
end

local function lay(st, host, back, L)
    local style = look().style
    local make = style and RINGS[style.id]
    hide(st)
    if not (make and isView[L] and st.shape) then
        return
    end
    local one = DUI.Pixel.Px(host, 1)
    local list = ringsOf[st] or {}
    ringsOf[st] = list
    for i, spec in ipairs(make(L.border)) do
        local ring = list[i] or newRing(back)
        list[i] = ring
        ring.spec = spec
        ring.tex:SetDrawLayer("BORDER", 2 + i)
        ring.tex:SetTexture(DUI.MEDIA .. "shape-" .. st.shape .. ".png")
        ring.hole:SetTexture(DUI.MEDIA .. "shape-" .. st.shape .. "-hole.png", "CLAMPTOWHITE", "CLAMPTOWHITE")
        span(ring.tex, host, spec[1] * one)
        span(ring.hole, host, spec[2] * one)
        ring.tex:Show()
    end
end

-- lit: the border says something, in DaylightUI's color.
local function paint(st, lit)
    local style = look().style
    if not (style and st.shape and isView[st.L]) then
        return
    end
    for _, ring in ipairs(ringsOf[st] or {}) do
        local spec, k = ring.spec, lit and LIT or 1
        local c = spec and spec[3]
        if c then
            DUI.Style.Gradient(
                ring.tex,
                "VERTICAL",
                c[1],
                c[2],
                c[3],
                spec[5] * k,
                c[1],
                c[2],
                c[3],
                spec[4] * k -- from the bottom up
            )
        end
    end
    if lit then
        return
    elseif style.glass then
        local c = look().rest
        st.shapeOuter:SetVertexColor(c[1], c[2], c[3], GLASS)
        st.shapeBand:SetVertexColor(c[1], c[2], c[3], 0)
        return
    end
    local stops = look().stops
    if stops then
        local a, b = stops[1], stops[#stops]
        DUI.Style.Gradient(st.shapeBand, "HORIZONTAL", a[1], a[2], a[3], 1, b[1], b[2], b[3], 1)
    end
end

-- ---------------------------------------------------------------------------------------------
-- In and out
-- ---------------------------------------------------------------------------------------------

local handles = {}
local button, shaped -- whom DaylightUI is at work for

--- True while DaylightUI looks up the colors of one of our shaped buttons (Borders.lua's wrap of RestColorsOf).
function Actions.Asking()
    return shaped == true
end

--- Puts the hooks in, or takes them out. each(fn): fn guarded, so that an error stops the borders. DaylightUI has to
--- lay its buttons out after both; Borders.lua's repaint has it do so.
function Actions.Hook(on, each)
    if not on then
        for i = #handles, 1, -1 do
            me.Unhook(table.remove(handles, i))
        end
        button, shaped = nil, nil
        for st in pairs(ringsOf) do
            ns.Try(hide, st)
        end
        return
    elseif next(handles) or not Actions.Known() then
        return
    end
    local Skin = skin()
    local function keep(handle)
        if type(handle) ~= "table" then
            error("DaylightUI refused a hook")
        end
        handles[#handles + 1] = handle
    end
    -- DaylightUI's own part runs outside our guard: an error in it is not ours.
    keep(me.Wrap(Skin, "Apply", function(original, btn, ...)
        local was = button
        button = btn
        local ran, why = ns.Try(original, btn, ...)
        button = was
        if not ran then
            error(why, 0)
        end
    end))
    local found -- (a guarded function answers nothing)
    local find = each(function(L)
        if type(L) == "table" and not isView[L] then
            found = viewOf(L, pxOf(button, L))
        end
    end)
    keep(me.Wrap(Skin, "LookFor", function(original, ...)
        local L = original(...)
        found = nil
        if button then
            find(L)
        end
        return found or L
    end))
    keep(me.Wrap(Skin, "PaintShape", function(original, st, ...)
        local was = shaped
        shaped = type(st) == "table" and isView[st.L] or nil
        local ran, why = ns.Try(original, st, ...)
        shaped = was
        if not ran then
            error(why, 0)
        end
    end))
    keep(me.Hook(
        Skin,
        "PaintShape",
        each(function(st, border)
            paint(st, border ~= nil)
        end)
    ))
    keep(me.Hook(
        Skin,
        "Shape",
        each(function(st, host, back, _, _, _, L)
            lay(st, host, back, L)
            paint(st, false)
        end)
    ))
end
