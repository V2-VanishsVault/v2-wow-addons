-- For scripts/day-arc-sheet.ts: runs the real Lua of Day and Night (DayArc/Rim.lua and Scene.lua) on a handful of fake
-- frames, and prints what each texture would be on the screen, one line each. So the sheet shows what the AddOn draws,
-- not a second version of it. The line's own border is DaylightUI's, so it is not here.
--   luajit scripts/day-arc-sheet.lua     (from the root of the repository)
local all = {} -- textures in the order they were made
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }

local Object = {}
Object.__index = Object
local function nothing() end
for _, name in ipairs({ "EnableMouse", "SetSnapToPixelGrid", "SetTexelSnappingBias", "SetFrameLevel" }) do
    Object[name] = nothing
end
local function new(parent)
    return setmetatable({ parent = parent, shown = true, alpha = 1, w = 0, h = 0 }, Object)
end
function Object:GetFrameLevel()
    return 1
end
function Object:SetAllPoints(to)
    self.all = to
end
function Object:SetPoint(from, to, on, x, y)
    self.point = { from, to, on, x, y }
end
function Object:ClearAllPoints()
    self.point = nil
end
function Object:SetSize(w, h)
    self.w, self.h = w, h
end
-- The box: left, bottom, right, top. All frames of a scene fill it, and begin at 0, 0.
function Object:Box()
    if self.all then
        return self.all:Box()
    elseif not self.point then
        return 0, 0, self.w, self.h
    end
    local from, to, on, x, y = unpack(self.point)
    local l, b, r, t = to:Box()
    x = x + (on:find("LEFT") and l or on:find("RIGHT") and r or (l + r) / 2)
    y = y + (on:find("BOTTOM") and b or on:find("TOP") and t or (b + t) / 2)
    if from == "BOTTOM" then
        y = y + self.h / 2
    end
    return x - self.w / 2, y - self.h / 2, x + self.w / 2, y + self.h / 2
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
function Object:SetAlpha(a)
    self.alpha = a
end
function Object:CreateTexture(_, layer, _, level)
    local t = new(self)
    t.layer, t.level, t.blend, t.masks = LAYER[layer], level or 0, "BLEND", {}
    t.colors, t.cut, t.off = { 1, 1, 1, 1, 1, 1, 1, 1 }, { 0, 0, 0, 1, 1, 0, 1, 1 }, { 0, 0, 0, 0, 0, 0, 0, 0 }
    all[#all + 1] = t
    return t
end
function Object:CreateMaskTexture()
    return new(self)
end
function Object:AddMaskTexture(mask)
    self.masks[#self.masks + 1] = mask
end
function Object:RemoveMaskTexture(mask)
    for i, one in ipairs(self.masks) do
        if one == mask then
            return table.remove(self.masks, i)
        end
    end
end
function Object:SetDrawLayer(layer, level)
    self.layer, self.level = LAYER[layer], level or 0
end
function Object:SetTexture(file, wrap)
    self.file, self.wrap = file, wrap
end
function Object:SetBlendMode(mode)
    self.blend = mode
end
function Object:SetTexCoord(...)
    self.cut = { ... }
end
function Object:SetVertexColor(r, g, b, a)
    self.colors = { r, g, b, a or 1, r, g, b, a or 1 }
end
function Object:SetVertexOffset(i, x, y)
    self.off[2 * i - 1], self.off[2 * i] = x, y
end
function CreateFrame(_, _, parent)
    return new(parent)
end

local function mean(face)
    local r, g, b = face:match("(%x%x)(%x%x)(%x%x)")
    return { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
end

local ns = { me = {}, DUI = { Style = {}, Pixel = {} }, API = {}, Shine = {} }
ns.API.Skin, ns.Shine.Draw, ns.Shine.Hide = nothing, nothing, nothing
function ns.DUI.Pixel.Px(_, n)
    return n
end
function ns.DUI.Style.BorderPx()
    return 5
end
function ns.DUI.Style.Gradient(tex, _, ...)
    tex.colors = { ... }
end
function ns.API.Accent()
    return 1, 0.76, 0.28
end
function ns.Texture(name, ext)
    return name .. (ext and "." .. ext or "")
end
function ns.Try(fn, ...)
    return true, fn(...)
end
for _, file in ipairs({
    "Textures/metal/Metals",
    "Data/Palette",
    "Data/Gradients",
    "Tints",
    "Metal",
    "BorderWidth",
    "DayArc/Rim",
    "DayArc/Scene",
}) do
    assert(loadfile("addons/Lustre/" .. file .. ".lua"))("Lustre", ns)
end
ns.BorderLooks = {}
function ns.BorderLooks.faceFor(style, look) -- (as in BorderLooks.lua)
    if style.metal then
        return look.metal
    elseif look.finish then
        return look.finish, look.read
    end
end

local SKY, PINK = ns.Tints.Stops("color:azure:50"), ns.Tints.Stops("gradient:" .. ns.GradientData.gradients[1].key)
local GOLD, RED = { { 0.93, 0.68, 0.2 } }, ns.Tints.Stops("color:rose:50")
local DARK = { { 0.1, 0.09, 0.065 } }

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
    }
    for key, value in pairs(more or {}) do
        out[key] = value
    end
    function out.gem(key)
        local r, g, b = ns.Tints.At(out.look.gems or stops, key == "left" and 0 or key == "right" and 1 or 0.5)
        local up = out.look.gems and 0 or 0.45
        return r + (1 - r) * up, g + (1 - g) * up, b + (1 - b) * up
    end
    return out
end
local function glow(stops, px, a, add)
    return { stops = stops, px = px, a = a, add = add }
end
local METAL = "radial-polished-steel"
local BORDERS = {
    { "daylight", border(nil, DARK) },
    { "thin", border(nil, DARK, { heavy = false, px = 1, lines = SKY }) },
    { "bezel", border("bezel", SKY) },
    { "bezel gradient", border("bezel", PINK) },
    { "neon", border("neon", RED, { light = glow(RED, 9, 0.7, true) }) },
    { "neon gradient", border("neon", PINK, { light = glow(PINK, 9, 0.7, true) }) },
    { "double", border("double", GOLD) },
    { "jewel", border("jewel", GOLD, { style = { id = "jewel", art = "bezel", gems = true } }) },
    { "glass", border("glass", SKY, { style = { id = "glass", art = "glass", glass = true } }) },
    {
        "glass soft",
        border("glass", PINK, { style = { id = "glass", art = "glass", glass = true }, light = glow(PINK, 8, 0.5) }),
    },
    {
        "metal",
        border("metal", { mean(ns.MetalData.around[METAL]) }, {
            style = { id = "metal", art = "bezel", metal = true },
            look = { metal = METAL },
        }),
    },
    { "finish", border("bezel", PINK, { look = { read = PINK, finish = ns.Metal.FinishFace("polished") } }) },
    { "wide", border("bezel", SKY, { percent = 200, look = { read = SKY, finish = ns.Metal.FinishFace("brushed") } }) },
}

local out = {}
local function print1(...)
    out[#out + 1] = table.concat({ ... }, "\t")
end
-- Everything that shows, lowest first.
local function dump(shape, name, wide, tall)
    print1("cell", shape, name, wide, tall)
    local list = {}
    for i, t in ipairs(all) do
        local alpha, up = t.alpha, t
        while up do
            alpha = up.shown and alpha or 0
            up = up.parent
            alpha = alpha * (up and up.alpha or 1)
        end
        if alpha > 0.002 and t.file then
            list[#list + 1] = { t = t, alpha = alpha, i = i }
        end
    end
    table.sort(list, function(a, b)
        local x, y = a.t, b.t
        if x.layer ~= y.layer then
            return x.layer < y.layer
        elseif x.level ~= y.level then
            return x.level < y.level
        end
        return a.i < b.i
    end)
    for _, one in ipairs(list) do
        local t = one.t
        local l, b, r, top = t:Box()
        local o = t.off
        local row = { "quad", t.file, t.blend, one.alpha }
        for i, p in ipairs({ { l, top }, { l, b }, { r, top }, { r, b } }) do
            row[#row + 1], row[#row + 2] = p[1] + o[2 * i - 1], p[2] + o[2 * i]
        end
        for _, value in ipairs(t.cut) do
            row[#row + 1] = value
        end
        for _, value in ipairs(t.colors) do
            row[#row + 1] = value
        end
        print1(unpack(row))
        for _, mask in ipairs(t.masks) do
            print1("mask", mask.file, mask.wrap, mask:Box())
        end
    end
end

local WIDTHS = { arch = 260, low = 300, ring = 200 }
local HOURS = { 0.5, 0.29, 0.7, 0.05, 0.4, 0.62 }
local LANDS = { "forest", "mountains", "desert" }
for _, small in ipairs({ false, true }) do
    for i, one in ipairs(BORDERS) do
        for k, shape in ipairs({ "arch", "low", "ring" }) do
            local wide = small and (shape == "ring" and 54 or 92) or WIDTHS[shape]
            ns.Borders = {
                Round = function()
                    return one[2]
                end,
            }
            all = {}
            local frame = new()
            local scene = ns.DayScene.New(frame)
            local look = { shape = shape, sky = true, land = LANDS[(i + k) % 3 + 1], scale = small and 0.5 or 1 }
            local w, h = scene.Set(look, wide)
            scene.At(small and 0.4 or HOURS[(i + k) % 6 + 1])
            dump(shape .. (small and " tile" or ""), one[1], w, h)
        end
    end
end
io.write(table.concat(out, "\n"), "\n")
