-- Polestar's buttons, boxes, tabs, scroll bars and panels in DaylightUI's look. There are hundreds of them, so each
-- gets a few flat textures of our own, not DaylightUI's whole shell. All we add is in Polestar's store for the
-- frame, which Polestar hides when another skin comes. The fill and the border are Polestar's own, in our colors:
-- its code colors those again for a main button, a warning and the one a gamepad has picked.
local _, ns = ...

local Polestar = ns.Polestar
if not Polestar then
    return
end

local Controls = {}
Polestar.Controls = Controls

local API, plain, over = ns.API, ns.Paint.Plain, ns.Paint.Over

local BROKEN = "polestar.controls" -- this part's name in ns.broken
local TARGETS = "polestar.targets" -- the same for the target list

local WHITE = "Interface\\Buttons\\WHITE8X8"

-- DaylightUI's surfaces, read once for all the frames of one repaint.
local surfaces

local function read()
    if not surfaces then
        local card = API.CardColors()
        surfaces = {}
        for _, name in ipairs({ "card", "cardEdge", "cardLit", "control", "list", "track" }) do
            surfaces[name] = plain(card[name])
        end
        local ground = over({ 0, 0, 0 }, card.window)
        surfaces.ground = ground
        surfaces.menu = ground and over(ground, card.card) -- a menu lies over text: never see-through
        surfaces.row = ground and over(ground, card.control) -- a row of the target list lies over the world
    end
    return surfaces
end

-- The accent Polestar shows: DaylightUI's, or the player's own from Polestar, which stays.
local function accent()
    local theme = Polestar.Theme()
    local own = theme and ns.Has(theme, "Accent") and plain({ theme.Accent() })
    return own or plain({ API.Accent() })
end

-- DaylightUI's accent may be a gradient, so it fills the texture itself.
local function paintAccent(texture)
    local own, theirs = accent(), plain({ API.Accent() })
    local same = own == nil or theirs == nil
    if not same then
        same = true
        for i = 1, 3 do
            same = same and math.abs(own[i] - theirs[i]) < 0.02
        end
    end
    if same then
        API.PaintAccent(texture, 1)
    else
        texture:SetTexture(WHITE)
        texture:SetVertexColor(unpack(own))
    end
end

Controls.Accent, Controls.Surfaces = accent, read -- for PolestarMark.lua

--- DaylightUI's colors have changed: read them again at the next paint.
function Controls.Forget()
    surfaces = nil
end

--------------------------------------------------------------------------------------------------------------------
-- Pieces
--------------------------------------------------------------------------------------------------------------------

local function hide(piece)
    if type(piece) == "table" then
        if type(piece.Hide) == "function" then
            piece:Hide()
        else
            for _, inner in pairs(piece) do
                hide(inner)
            end
        end
    end
end

local function pixel(frame)
    local theme = Polestar.Theme()
    local size = theme and ns.Has(theme, "Pixel") and theme.Pixel(frame)
    return ns.IsNumber(size) and size > 0 and size or 1
end

local function strip(frame, layer, sub)
    local texture = frame:CreateTexture(nil, layer, nil, sub)
    texture:SetTexture(WHITE)
    return texture
end

-- Along one side of the frame, inside it. from and to are its two corners.
local function along(texture, frame, from, to, x, y)
    texture:ClearAllPoints()
    texture:SetPoint(from, frame, from, x or 0, y or 0)
    texture:SetPoint(to, frame, to, -(x or 0), y or 0)
end

local function ground(frame, kit, fill, edge)
    kit.fill(frame):SetVertexColor(unpack(fill))
    kit.border(frame, unpack(edge))
end

-- The thin light line under the top edge.
local function light(frame, kit, color)
    local store = kit.store(frame)
    if not color then
        return
    end
    if not store.light then
        store.light = strip(frame, "BORDER", 1)
    end
    local size = pixel(frame)
    along(store.light, frame, "TOPLEFT", "TOPRIGHT", size, -size)
    store.light:SetHeight(size)
    store.light:SetVertexColor(unpack(color))
    store.light:Show()
end

-- The accent around the frame while the mouse is on it. The game shows this layer by itself, so no script is needed.
local SIDES = {
    { "TOPLEFT", "TOPRIGHT", "SetHeight" },
    { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight" },
    { "TOPLEFT", "BOTTOMLEFT", "SetWidth" },
    { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth" },
}

local function glow(frame, kit)
    local store = kit.store(frame)
    store.glow = store.glow or {}
    local size = pixel(frame)
    for i, side in ipairs(SIDES) do
        local texture = store.glow[i]
        if not texture then
            texture = strip(frame, "HIGHLIGHT")
            along(texture, frame, side[1], side[2])
            store.glow[i] = texture
        end
        texture[side[3]](texture, size)
        paintAccent(texture)
        texture:Show()
    end
end

--------------------------------------------------------------------------------------------------------------------
-- One function for each kind. base draws Polestar's own look.
--------------------------------------------------------------------------------------------------------------------

local function button(frame, base, kit)
    local color = read()
    if not (color.control and color.cardEdge) then
        return base(frame)
    end
    ground(frame, kit, color.control, color.cardEdge)
    kit.hoverWash(frame)
    light(frame, kit, color.cardLit)
    glow(frame, kit)
end

local function editbox(frame, base, kit)
    local color = read()
    local edge = frame.psFocused and accent() or color.cardEdge
    if not (color.control and edge) then
        return base(frame)
    end
    ground(frame, kit, color.control, edge)
end

local function checkbox(frame, base, kit)
    base(frame) -- the box, the tick and what keeps it right
    local box = type(frame.psSkin) == "table" and frame.psSkin.box
    local color = read()
    if box and not frame.psOnWorld and color.control and color.cardEdge then
        ground(box, kit, color.control, color.cardEdge)
    end
end

local function tab(frame, base, kit)
    base(frame)
    local theirs = type(frame.psSkin) == "table" and frame.psSkin.bar
    if theirs then
        theirs:Hide()
    end
    local store = kit.store(frame)
    if not store.line then
        store.line = strip(frame, "OVERLAY")
        along(store.line, frame, "BOTTOMLEFT", "BOTTOMRIGHT")
    end
    store.line:SetHeight(ns.IsNumber(API.LINE) and API.LINE or 2)
    paintAccent(store.line)
    store.line:SetShown(frame.psSelected == true)
end

local function scrollbar(frame, base, kit)
    base(frame)
    local color = read()
    if not color.track then
        return
    end
    local store = kit.store(frame)
    if not store.track then
        store.track = strip(frame, "BACKGROUND")
        store.track:SetPoint("TOPRIGHT")
        store.track:SetPoint("BOTTOMRIGHT")
        store.track:SetWidth(2)
    end
    store.track:SetVertexColor(unpack(color.track))
    store.track:Show()
end

local function panel(frame, base, kit)
    local color = read()
    local fill = frame.psMenu and color.menu or color.card
    if frame.psBare or not (fill and color.cardEdge) then
        kit.bare(frame)
        return base(frame)
    end
    ground(frame, kit, fill, color.cardEdge)
    light(frame, kit, color.cardLit)
end

local function inset(frame, base, kit)
    local color = read()
    if not color.list then
        return base(frame)
    end
    kit.fill(frame):SetVertexColor(unpack(color.list))
    kit.hideBorder(frame)
end

--------------------------------------------------------------------------------------------------------------------
-- The target list: the rows under the guide window with the names to look for, and the small mark that folds them.
-- The rows are secure buttons. Polestar's Skin API hands each one over after it has painted it: when it is made, at
-- each change of the theme, under the mouse, in a fight too. We only color textures of theirs and add some of ours, so
-- nothing of the button's size, place, clicks or attributes is touched. Polestar's border stays, since it turns green
-- while a mob is close, and has DaylightUI's color already (the token windowBorder).
--------------------------------------------------------------------------------------------------------------------

local ROWS = { targetRow = true, targetMark = true }

local function setting(path)
    local polestar = Polestar.Find()
    return polestar and polestar.Get(path)
end

-- A black line round Polestar's border, as DaylightUI has round its own.
local function rim(frame, kit)
    local store = kit.store(frame)
    store.rim = store.rim or {}
    local size = pixel(frame)
    local lines = ns.IsNumber(frame.psBorderSize) and frame.psBorderSize or 1
    local out = size * lines -- Polestar's border grows outward from its first line
    for i, side in ipairs(SIDES) do
        local texture = store.rim[i]
        if not texture then
            texture = strip(frame, "BORDER")
            texture:SetVertexColor(0, 0, 0, 1)
            store.rim[i] = texture
        end
        local top, left = string.find(side[1], "TOP") ~= nil, string.find(side[1], "LEFT") ~= nil
        local endTop, endLeft = string.find(side[2], "TOP") ~= nil, string.find(side[2], "LEFT") ~= nil
        texture:ClearAllPoints()
        texture:SetPoint(side[1], frame, side[1], left and -out or out, top and out or -out)
        texture:SetPoint(side[2], frame, side[2], endLeft and -out or out, endTop and out or -out)
        texture[side[3]](texture, size)
        texture:Show()
    end
end

local function row(frame, parts, kit)
    hide(kit.store(frame))
    local color = read()
    -- What the player set for these buttons in Polestar stays.
    if color.row and setting("buttons.backing") == "panel" and type(setting("buttons.backingColor")) ~= "table" then
        parts.ground:SetVertexColor(unpack(color.row))
        light(frame, kit, color.cardLit)
    end
    if setting("buttons.border") then
        rim(frame, kit)
    end
    if type(setting("buttons.hoverColor")) ~= "table" then
        glow(frame, kit)
    end
end

--------------------------------------------------------------------------------------------------------------------
-- What Polestar gets
--------------------------------------------------------------------------------------------------------------------

-- Polestar's own drawing stands in from the first error on. It goes once to the error handler (ADR-0117).
local function painter(draw)
    return function(frame, base, kit)
        if not ns.broken[BROKEN] then
            local ok, err = ns.Try(draw, frame, base, kit)
            if ok then
                return
            end
            ns.broken[BROKEN] = tostring(err)
            ns.RefreshPage()
            Controls.OnBroken()
        end
        hide(kit.store(frame))
        return base(frame)
    end
end

--- Called at the first error, so the frames painted before it are painted again. PolestarLook.lua sets it.
function Controls.OnBroken() end

--- Polestar's hook for the buttons it puts on the screen. The others keep Polestar's own look, in our colors. An error
--- must not reach Polestar: it would turn the whole skin off. Its own drawing is under ours, so that stays.
function Controls.ActionButton(frame, kind, parts)
    if not ROWS[kind] or ns.broken[TARGETS] then
        return
    end
    local theme = Polestar.Theme()
    local kit = theme and theme.SkinKit
    if not ns.Has(kit, "store") or type(parts) ~= "table" or not ns.Has(parts.ground, "SetVertexColor") then
        return
    end
    local ok, err = ns.Try(row, frame, parts, kit)
    if not ok then
        ns.broken[TARGETS] = tostring(err)
        ns.Try(hide, kit.store(frame))
        ns.RefreshPage()
        Controls.OnBroken()
    end
end

--- The painters by Polestar's names for the kinds. Its other kinds keep its own drawing, in our colors.
Controls.PAINT = {
    button = painter(button),
    dropdown = painter(button),
    tile = painter(button),
    editbox = painter(editbox),
    checkbox = painter(checkbox),
    tab = painter(tab),
    scrollbar = painter(scrollbar),
    panel = painter(panel),
    inset = painter(inset),
}
