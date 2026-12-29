-- The Info Bar's tooltip (docs/plan/info-bar.md): the game's own GameTooltip, filled in one form for every item. An
-- item's tip(tip, get) gets the builder:
--
--   tip:Title(name, value)        the first line
--   tip:Head(text)                a heading; left out when nothing follows it
--   tip:Row({ icon, left, right, color, rightColor, dim })
--   tip:Bar(value, max, text, color)
--   tip:Text(text, color)         a sentence, wrapped
--   tip:List(rows, max)           rows, 12 unless max says otherwise, then "and 5 more"
--   tip:More(n)
--   tip:Source(name)              "Prices from ...": who a helped number comes from (ADR-0140)
--   tip:Hint(name, adds)          "Glowey's Recipes shows more here: ...", unless the player turned hints off
--   tip:Click(words)              "Click: open your bags"; they all stand at the bottom
--
-- A color is a word of API.Colors() ("GOOD", "WARN", "BAD", "LABEL" and so on) or { r, g, b }. An icon is a name in
-- Icons.lua, a file or its number, or { atlas = "..." }. A value may be secret: it is shown alone, never joined.
local _, ns = ...
if not ns.me then
    return
end

local IB, API = ns.InfoBar, ns.API
local Tip = {}
IB.Tip = Tip

local WHITE = "Interface\\Buttons\\WHITE8X8"
local ICON, LIST, AWAY = 14, 12, 4 -- an icon's size, the longest list, the space to the bar
local BAR_HEIGHT, LEAST_WIDTH = 9, 190

-- ---------------------------------------------------------------------------------------------
-- Icons, for the tooltip and the bar
-- ---------------------------------------------------------------------------------------------

-- The game's square icons have a dark rim, cut off here.
local CROPPED = { 0.08, 0.92, 0.08, 0.92 }

--- What to draw for an icon: { file or atlas, coords = { l, r, t, b }, color = { r, g, b } }, or nil when there is
--- none. icon = a name in Icons.lua, a file, its number, or such a table. style = "solid" or "color". size = how
--- large it will be, or nil.
function IB.IconArt(icon, style, size)
    if type(icon) == "string" and not string.find(icon, "[\\/]") then
        if type(IB.Icon) ~= "function" then
            return nil
        end
        local ok, art = ns.Try(IB.Icon, icon, style or "color", size)
        icon = ok and art or nil
    end
    if type(icon) == "number" then
        return { file = icon, coords = CROPPED }
    elseif type(icon) == "string" then
        return { file = icon }
    elseif type(icon) == "table" and (icon.file or icon.atlas) then
        return icon
    end
end

--- Puts an icon on a texture.
function IB.PaintIcon(texture, art, color)
    if art.atlas then
        texture:SetAtlas(art.atlas)
    else
        texture:SetTexture(art.file)
        local c = art.coords
        texture:SetTexCoord(c and c[1] or 0, c and c[2] or 1, c and c[3] or 0, c and c[4] or 1)
    end
    color = color or art.color
    texture:SetVertexColor(color and color[1] or 1, color and color[2] or 1, color and color[3] or 1)
end

-- The icon as part of a text.
local function markup(icon)
    local art = IB.IconArt(icon, "color", ICON)
    if not art then
        return ""
    elseif art.atlas then
        return string.format("|A:%s:%d:%d|a ", art.atlas, ICON, ICON)
    end
    local c, color = art.coords or { 0, 1, 0, 1 }, art.color or { 1, 1, 1 }
    return string.format(
        "|T%s:%d:%d:0:0:64:64:%d:%d:%d:%d:%d:%d:%d|t ",
        tostring(art.file),
        ICON,
        ICON,
        c[1] * 64,
        c[2] * 64,
        c[3] * 64,
        c[4] * 64,
        color[1] * 255,
        color[2] * 255,
        color[3] * 255
    )
end

-- ---------------------------------------------------------------------------------------------
-- Progress bars: our own, laid on an empty line. The game's helper for them keeps a pool on GameTooltip itself, which
-- our call would taint.
-- ---------------------------------------------------------------------------------------------

local bars, used = {}, 0
local watched = false

local function dropBars()
    for i = 1, used do
        bars[i]:Hide()
    end
    used = 0
end

-- The tooltip belongs to everyone: our bars must go as soon as it is emptied or hidden.
local function watch()
    if not watched then
        watched = true
        GameTooltip:HookScript("OnTooltipCleared", dropBars)
        GameTooltip:HookScript("OnHide", dropBars)
    end
end

local function newBar()
    local bar = CreateFrame("StatusBar", nil, GameTooltip)
    bar:SetHeight(BAR_HEIGHT)
    bar:SetStatusBarTexture(WHITE)
    local back = bar:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(bar)
    back:SetColorTexture(0, 0, 0, 0.5)
    bar.text = API.Text(bar, "tiny", "CENTER")
    bar.text:SetPoint("CENTER", bar, "CENTER", 0, 0)
    return bar
end

-- ---------------------------------------------------------------------------------------------
-- The builder
-- ---------------------------------------------------------------------------------------------

local builder = {}
local colors, head, clicks, lines = {}, nil, {}, 0

local function ink(color, default)
    local c = type(color) == "table" and color or colors[color] or colors[default] or { 1, 1, 1 }
    return c[1], c[2], c[3]
end

local function dimmed(on, r, g, b)
    if on then
        return ink("OFF")
    end
    return r, g, b
end

-- Whether there is a value at all. A secret may not even be compared with nil.
local function given(value)
    return issecretvalue(value) or value ~= nil
end

local function gap()
    if lines > 0 then
        GameTooltip:AddLine(" ")
    end
end

-- A heading waits for its first line, so an empty part leaves nothing behind.
local function begin()
    if head then
        local words = head
        head = nil
        gap()
        GameTooltip:AddLine(words, ink("TITLE"))
    end
    lines = lines + 1
end

function builder.Title(_, name, value)
    begin()
    if not given(value) then
        GameTooltip:AddLine(name, ink("TITLE"))
    else
        local r, g, b = ink("TITLE")
        GameTooltip:AddDoubleLine(name, value, r, g, b, ink("VALUE"))
    end
end

function builder.Head(_, text)
    head = text
end

function builder.Row(_, row)
    begin()
    local left = row.left
    if not given(left) then
        left = ""
    end
    if row.icon and not issecretvalue(left) then
        left = markup(row.icon) .. left
    end
    local r, g, b = dimmed(row.dim, ink(row.color, "TEXT"))
    if not given(row.right) then
        GameTooltip:AddLine(left, r, g, b)
        return
    end
    local right = row.right
    if not issecretvalue(right) then
        right = tostring(right)
    end
    GameTooltip:AddDoubleLine(left, right, r, g, b, dimmed(row.dim, ink(row.rightColor, "VALUE")))
end

function builder.Bar(_, value, max, text, color)
    local secret = issecretvalue(value) or issecretvalue(max)
    if not secret and not (type(value) == "number" and type(max) == "number" and max > 0) then
        return
    end
    begin()
    GameTooltip:AddLine(" ")
    local line = GameTooltip:GetLeftLine(GameTooltip:NumLines())
    if not line then
        return
    end
    watch()
    used = used + 1
    bars[used] = bars[used] or newBar()
    local bar = bars[used]
    bar:SetMinMaxValues(0, max)
    bar:SetValue(value)
    if color then
        bar:SetStatusBarColor(ink(color))
    else
        bar:SetStatusBarColor(API.Accent())
    end
    bar.text:SetText(given(text) and text or "")
    bar:ClearAllPoints()
    bar:SetPoint("LEFT", line, "LEFT", 0, 0)
    bar:SetPoint("RIGHT", GameTooltip, "RIGHT", -10, 0)
    bar:Show()
    GameTooltip:SetMinimumWidth(LEAST_WIDTH)
end

function builder.Text(_, text, color)
    begin()
    local r, g, b = ink(color, "LABEL")
    GameTooltip:AddLine(text, r, g, b, true)
end

function builder:More(n)
    if n > 0 then
        self:Text(string.format("and %d more", n), "OFF")
    end
end

function builder:List(rows, max)
    max = max or LIST
    for i = 1, math.min(max, #rows) do
        self:Row(rows[i])
    end
    self:More(#rows - max)
end

function builder:Source(name)
    self:Text("From " .. name .. ".", "OFF")
end

function builder:Hint(name, adds)
    if name and IB.Get("hints") ~= false then
        self:Text(name .. " shows more here" .. (adds and ": " .. adds or "") .. ".", "OFF")
    end
end

function builder.Click(_, words)
    clicks[#clicks + 1] = words
end

-- ---------------------------------------------------------------------------------------------
-- Showing it
-- ---------------------------------------------------------------------------------------------

local shown -- { frame, item, upright } while ours is up

-- On the side of the bar where there is room: above or below, beside an upright bar.
local function place(frame, upright)
    local x, y = frame:GetCenter()
    if not x then
        GameTooltip:SetPoint("BOTTOM", frame, "TOP", 0, AWAY)
        return
    end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if upright then
        if x * scale > UIParent:GetWidth() / 2 then
            GameTooltip:SetPoint("RIGHT", frame, "LEFT", -AWAY, 0)
        else
            GameTooltip:SetPoint("LEFT", frame, "RIGHT", AWAY, 0)
        end
    elseif y * scale > UIParent:GetHeight() / 2 then
        GameTooltip:SetPoint("TOP", frame, "BOTTOM", 0, -AWAY)
    else
        GameTooltip:SetPoint("BOTTOM", frame, "TOP", 0, AWAY)
    end
end

local function fill(item, get)
    item.tip(builder, get)
    if clicks[1] then
        head = nil
        gap()
        for _, words in ipairs(clicks) do
            GameTooltip:AddLine(words, ink("LABEL"))
        end
    end
end

--- Shows an item's tooltip at a frame. Without item.tip there is none.
function Tip.Show(frame, item, get, upright)
    if type(item.tip) ~= "function" then
        return
    end
    colors, head, clicks, lines = API.Colors(), nil, {}, 0
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    place(frame, upright)
    dropBars()
    if ns.Try(fill, item, get) and (lines > 0 or clicks[1]) then
        shown = { frame = frame, item = item, get = get, upright = upright }
        GameTooltip:Show()
    else
        shown = nil
        GameTooltip:Hide() -- never half a tooltip
    end
end

--- Hides it, when it is ours and at that frame (any frame of ours without one).
function Tip.Hide(frame)
    if shown and (frame == nil or shown.frame == frame) then
        local owner = shown.frame
        shown = nil
        if GameTooltip:IsOwned(owner) then
            GameTooltip:Hide()
        end
    end
end

--- Fills it again after its item changed. An item with still = true keeps what it showed first.
function Tip.Again(id)
    if not shown or shown.item.id ~= id or shown.item.still then
        return
    elseif GameTooltip:IsOwned(shown.frame) then
        Tip.Show(shown.frame, shown.item, shown.get, shown.upright)
    else
        shown = nil -- another AddOn or the game took it over
    end
end
