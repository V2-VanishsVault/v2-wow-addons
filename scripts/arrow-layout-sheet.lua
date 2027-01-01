-- For scripts/arrow-layout-sheet.ts: runs the real Lua of the Ring and the Pill (ArrowLayout.lua, ArrowArt.lua,
-- ArrowTilt.lua, DayArc/Rim.lua) on a handful of fake frames, and prints what each texture and each word would be on
-- the screen, one line each. So the sheet shows what the AddOn draws, not a second version of it. Only the shell of the
-- box is DaylightUI's: it is printed as a box, and the sheet draws a plain one.
--   luajit scripts/arrow-layout-sheet.lua     (from the root of the repository)
-- luacheck: ignore 121 212/self
local all = {}
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }
local SIZES = { title = 18, body = 13, small = 12, tiny = 10, head = 15 }

local Object = {}
Object.__index = Object
local function nothing() end
for _, name in ipairs({
    "EnableMouse",
    "SetSnapToPixelGrid",
    "SetTexelSnappingBias",
    "SetShadowColor",
    "SetShadowOffset",
    "SetWordWrap",
    "SetMaxLines",
    "SetJustifyH",
    "AddMaskTexture",
}) do
    Object[name] = nothing
end
local function new(parent)
    return setmetatable({ parent = parent, shown = true, w = 0, h = 0, zoom = 1, level = 1, turn = 0 }, Object)
end
function Object:SetParent(parent)
    self.parent = parent
end
function Object:GetFrameLevel()
    return self.level
end
function Object:SetFrameLevel(level)
    self.level = level
end
function Object:SetScale(zoom)
    self.zoom = zoom
end
function Object:SetAllPoints(to)
    self.all = to or self.parent
end
function Object:SetPoint(from, to, on, x, y)
    self.all, self.point = nil, { from, to, on, x or 0, y or 0 }
end
function Object:ClearAllPoints()
    self.point, self.all = nil, nil
end
function Object:SetSize(w, h)
    self.w, self.h = w, h
end
function Object:SetWidth(w)
    self.room = w
end
function Object:Show()
    self.shown = true
end
function Object:Hide()
    self.shown = false
end
function Object:SetShown(on)
    self.shown = on and true or false
end
-- On the screen: how large a unit of it is, and its box.
function Object:Scale()
    local scale, up = 1, self
    while up do
        scale, up = scale * up.zoom, up.parent
    end
    return scale
end
local function spot(box, name)
    local l, b, r, t = unpack(box)
    return name:find("LEFT") and l or name:find("RIGHT") and r or (l + r) / 2,
        name:find("BOTTOM") and b or name:find("TOP") and t or (b + t) / 2
end
function Object:Box()
    if self.all then
        return self.all:Box()
    elseif not self.point then
        if self.parent then
            return self.parent:Box()
        end
        return { 0, 0, 0, 0 }
    end
    local s = self:Scale()
    local w, h = self.w * s, self.h * s
    local x, y = spot(self.point[2]:Box(), self.point[3])
    local fx, fy = spot({ 0, 0, w, h }, self.point[1])
    x, y = x + self.point[4] * s - fx, y + self.point[5] * s - fy
    return { x, y, x + w, y + h }
end
function Object:CreateTexture(_, layer, _, level)
    local t = new(self)
    t.layer, t.sub, t.blend = LAYER[layer or "ARTWORK"], level or 0, "BLEND"
    t.colors, t.cut, t.off = { 1, 1, 1, 1, 1, 1, 1, 1 }, { 0, 0, 0, 1, 1, 0, 1, 1 }, { 0, 0, 0, 0, 0, 0, 0, 0 }
    all[#all + 1] = t
    return t
end
function Object:SetDrawLayer(layer, level)
    self.layer, self.sub = LAYER[layer], level or 0
end
function Object:SetTexture(file)
    self.file = file
end
function Object:SetBlendMode(mode)
    self.blend = mode
end
function Object:SetTexCoord(l, r, t, b, ...)
    self.cut = select("#", ...) > 0 and { l, r, t, b, ... } or { l, t, l, b, r, t, r, b }
end
function Object:SetVertexColor(r, g, b, a)
    self.colors = { r, g, b, a or 1, r, g, b, a or 1 }
end
Object.SetTextColor = Object.SetVertexColor
function Object:SetVertexOffset(i, x, y)
    self.off[2 * i - 1], self.off[2 * i] = x, y
end
function Object:SetRotation(turn)
    self.turn = turn
end
-- Words: as wide as the font makes them, near enough; the sheet sets them in Source Sans.
function Object:SetText(text)
    self.text = text
    self.w = self:GetStringWidth()
    self.h = self.size * 1.2
end
function Object:GetStringWidth()
    return #(self.text or "") * self.size * 0.49
end
UIParent = new()
function CreateFrame(_, _, parent)
    local frame = new(parent)
    frame.level = parent and parent.level + 1 or 1
    return frame
end
function issecretvalue()
    return false
end

local ACCENT = { 1, 0.76, 0.28 }
local ns = { me = {}, DUI = { Style = {}, Pixel = {} }, API = {}, Shine = {} }
ns.Shine.Draw, ns.Shine.Hide = nothing, nothing
function ns.API.Skin(frame)
    frame.skin = true
    for _, t in ipairs(all) do
        if t == frame then
            return
        end
    end
    frame.layer, frame.sub = -1, 0
    all[#all + 1] = frame
end
function ns.API.Text(parent, size)
    local text = parent:CreateTexture(nil, "OVERLAY")
    text.size = SIZES[size]
    return text
end
function ns.API.Accent()
    return unpack(ACCENT)
end
function ns.DUI.Pixel.Px(_, n)
    return n
end
function ns.DUI.Style.Gradient(tex, _, ...)
    tex.colors = { ... }
end
function ns.Texture(name)
    return name
end
function ns.Try(fn, ...)
    return true, fn(...)
end
for _, file in ipairs({
    "Textures/metal/Metals",
    "Data/Palette",
    "Data/Gradients",
    "Data/ArrowColors",
    "Tints",
    "Metal",
    "BorderWidth",
    "DayArc/Rim",
    "ArrowTilt",
    "ArrowArt",
    "ArrowLayout",
}) do
    assert(loadfile("addons/Lustre/" .. file .. ".lua"))("Lustre", ns)
end
ns.BorderLooks = {
    faceFor = function(style, look) -- (as in BorderLooks.lua)
        if style.metal then
            return look.metal
        elseif look.finish then
            return look.finish, look.read
        end
    end,
}

-- The borders of the sheet, as Borders.Round gives them.
local function border(id, stops, more)
    local out = {
        heavy = true,
        px = 8,
        lines = { { 0, 0, 0 } },
        bands = stops,
        percent = 100,
        alpha = 1,
        shadow = { px = 4, a = 0.35 },
        style = id and { id = id, art = id } or nil,
        look = { read = stops },
        gem = function()
            return 1, 0.9, 0.6
        end,
    }
    for key, value in pairs(more or {}) do
        out[key] = value
    end
    return out
end
local DARK = { { 0.1, 0.09, 0.065 } }
local GOLD, SKY = { { 0.93, 0.68, 0.2 } }, ns.Tints.Stops("color:azure:50")
local BORDERS = {
    thin = border(nil, DARK, { heavy = false, px = 1, lines = { { 0.05, 0.05, 0.06 } } }),
    heavy = border(nil, DARK),
    bezel = border("bezel", SKY),
    neon = border("neon", SKY, { light = { stops = SKY, px = 9, a = 0.7, add = true } }),
    jewel = border("jewel", GOLD, { style = { id = "jewel", art = "bezel", gems = true } }),
}

local out = {}
local function print1(...)
    out[#out + 1] = table.concat({ ... }, "\t")
end

local function dump(name)
    print1("cell", name)
    local list = {}
    for i, t in ipairs(all) do
        local seen, up = true, t
        while up do
            seen, up = seen and up.shown, up.parent
        end
        if seen and (t.file or t.skin or t.text and t.text ~= "") then
            list[#list + 1] = { t = t, i = i, level = t.skin and t.level or t.parent.level }
        end
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then
            return a.level < b.level
        elseif a.t.layer ~= b.t.layer then
            return a.t.layer < b.t.layer
        elseif a.t.sub ~= b.t.sub then
            return a.t.sub < b.t.sub
        end
        return a.i < b.i
    end)
    for _, one in ipairs(list) do
        local t = one.t
        local box, s = t:Box(), t:Scale()
        local l, b, r, top = unpack(box)
        if t.skin then
            print1("box", l, b, r, top)
        elseif t.text then
            local c = t.colors
            print1("text", t.text, t.size * s, t.point[1], l, b, r, top, (t.room or 0) * s, c[1], c[2], c[3])
        else
            local o, row = t.off, { "quad", t.file, t.blend }
            local mx, my, c, n = (l + r) / 2, (b + top) / 2, math.cos(t.turn), math.sin(t.turn)
            for i, p in ipairs({ { l, top }, { l, b }, { r, top }, { r, b } }) do
                local x, y = p[1] + o[2 * i - 1] * s - mx, p[2] + o[2 * i] * s - my
                row[#row + 1], row[#row + 2] = mx + x * c - y * n, my + x * n + y * c
            end
            for _, list_ in ipairs({ t.cut, t.colors }) do
                for _, value in ipairs(list_) do
                    row[#row + 1] = value
                end
            end
            print1(unpack(row))
        end
    end
end

-- One arrow with what stands around it, in the middle of a frame at 0, 0.
local function scene(name, o)
    all = {}
    ns.Borders = {
        Round = function()
            return BORDERS[o.border or "thin"]
        end,
    }
    local host = new()
    host.point = { "CENTER", new(), "CENTER", 0, 0 }
    local look = { set = o.set or "modern", shape = o.shape or "round", metal = o.metal or "metal:silver" }
    look.gem, look.size, look.view = o.gem or "gem:sapphire", o.size or 1, o.view or "above"
    local arrow = ns.ArrowArt.Attach(host)
    local plate = ns.ArrowLayout.Attach(host)
    arrow.SetLook(look)
    plate.Set(o.kind, look.size, o.high or 46)
    plate.Hold(arrow)
    arrow.SetHeight(plate.ArrowHeight(look.size))
    plate.SetWords(o.dist, o.time, o.name, o.floor)
    plate.SetNorth(o.north)
    arrow.SetAngle(o.angle or 0)
    dump(name)
end

local function both(o)
    for _, kind in ipairs({ "ring", "pill" }) do
        o.kind = kind
        o.view = kind == "ring" and o.tilted and "tilted" or "above"
        scene(kind, o)
    end
end
both({ dist = "142 m", time = "1:05", name = "Marshal Dughan", angle = -0.7, north = 0.5 })
both({ dist = "1,204 yd", time = "12:40", name = "Deliver the sealed letter to the harbor", angle = 2.4, north = -1.9 })
both({ dist = "38 yd", name = "Kobold Vermin", angle = 0.9, tilted = true, shape = "diamond", gem = "gem:ruby" })
both({ dist = "86 yd", time = "0:21", floor = "up", angle = -2, north = 3, set = "flat", shape = "arrow" })
both({ border = "heavy", dist = "142 m", time = "1:05", name = "Marshal Dughan", angle = -0.7, north = 0.5 })
both({
    border = "bezel",
    dist = "142 m",
    time = "1:05",
    name = "Marshal Dughan",
    angle = 0.4,
    north = 1.5,
    set = "gilded",
})
both({ border = "neon", dist = "54 yd", time = "0:09", name = "The Jasperlode Mine", angle = 1.2, north = -0.6 })
both({ border = "jewel", dist = "54 yd", time = "0:09", name = "Goldshire", angle = -1.2, north = 0.2, set = "gilded" })
both({ high = 30, dist = "142 yd", name = "RestedXP, its small arrow", angle = -0.7, north = 0.5 })
both({ size = 1.35, dist = "142 m", time = "1:05", name = "Size 1.35", angle = -0.7, north = 0.5, tilted = true })
io.write(table.concat(out, "\n"), "\n")
