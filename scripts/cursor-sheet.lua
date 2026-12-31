-- For scripts/cursor-sheet.ts: runs the real Lua of the Cursor page on a handful of fake frames, and prints what each
-- texture would be on the screen, one line each. So the sheet shows what the AddOn draws, not a second version of it.
--   luajit scripts/cursor-sheet.lua     (from the root of the repository)
local all = {} -- textures in the order they were made
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }

local Object = {}
Object.__index = Object
local function nothing() end
for _, name in ipairs({ "EnableMouse", "SetSnapToPixelGrid", "SetTexelSnappingBias", "SetScript", "SetDrawEdge" }) do
    Object[name] = nothing
end
for _, name in ipairs({ "SetDrawSwipe", "SetDrawBling", "SetHideCountdownNumbers", "SetFrameLevel" }) do
    Object[name] = nothing
end
local function new(parent)
    return setmetatable({ parent = parent, shown = true, alpha = 1, w = 0, h = 0, x = 0, y = 0 }, Object)
end
function Object:GetFrameLevel()
    return 1
end
function Object:SetAllPoints(to)
    self.point = { "CENTER", to, "CENTER", 0, 0 }
    self.all = true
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
function Object:GetSize()
    if self.all then
        return self.point[2]:GetSize()
    end
    return self.w, self.h
end
function Object:Center()
    if not self.point then
        return self.w / 2, self.h / 2 -- the ground of a cell
    end
    local from, to, on, x, y = unpack(self.point)
    local tx, ty = to:Center()
    local tw, th = to:GetSize()
    local w, h = self:GetSize()
    local function side(name, wide, high)
        local sx = string.find(name, "LEFT") and -wide / 2 or string.find(name, "RIGHT") and wide / 2 or 0
        local sy = string.find(name, "BOTTOM") and -high / 2 or string.find(name, "TOP") and high / 2 or 0
        return sx, sy
    end
    local ox, oy = side(on, tw, th)
    local ix, iy = side(from, w, h)
    return tx + ox + x - ix, ty + oy + y - iy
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
    t.layer, t.level, t.blend = LAYER[layer or "ARTWORK"], level or 0, "BLEND"
    t.colors, t.cut, t.off, t.turn = { 1, 1, 1, 1, 1, 1 }, { 0, 1, 0, 1 }, { 0, 0, 0, 0, 0, 0, 0, 0 }, 0
    all[#all + 1] = t
    return t
end
function Object:SetDrawLayer(layer, level)
    self.layer, self.level = LAYER[layer], level or 0
end
function Object:SetTexture(file)
    self.file = file
end
function Object:SetBlendMode(mode)
    self.blend = mode
end
function Object:SetTexCoord(l, r, t, b)
    self.cut = { l, r, t, b }
end
function Object:SetVertexColor(r, g, b, a)
    self.colors = { r, g, b, r, g, b }
    self.alpha = a or 1
end
function Object:SetGradient(_, low, high) -- vertical only: bottom, then top
    self.colors = { low[1], low[2], low[3], high[1], high[2], high[3] }
end
function Object:SetRotation(turn)
    self.turn = turn
end
function Object:SetVertexOffset(i, x, y)
    self.off[2 * i - 1], self.off[2 * i] = x, y
end
-- A cooldown shows the part of its picture that is left, or that is done, as the game's swipe does.
function Object:SetSwipeTexture(file)
    self.swipe = self.swipe or self:CreateTexture(nil, "ARTWORK")
    self.swipe.file, self.swipe.shown = file, false
    self.swipe.all, self.swipe.point = true, { "CENTER", self, "CENTER", 0, 0 }
end
function Object:SetSwipeColor(r, g, b)
    self.swipe:SetVertexColor(r, g, b)
end
function Object:SetReverse(on)
    self.reverse = on
end
function Object:SetCooldown(start, seconds)
    self.swipe.shown = true
    local done = -start / seconds
    self.swipe.arc = self.reverse and { 0, done } or { done, 1 }
end
function Object:Clear()
    if self.swipe then
        self.swipe.shown = false
    end
end

function CreateFrame(_, _, parent)
    return new(parent)
end
function CreateColor(r, g, b)
    return { r, g, b }
end
function GetTime()
    return 0
end
function UnitClass()
    return "Mage", "MAGE"
end
function issecretvalue()
    return false
end

local ns = { me = {}, DUI = { Style = {} }, API = {} }
function ns.API.Accent()
    return 1, 0.76, 0.28
end
function ns.API.ClassColor()
    return 0.25, 0.78, 0.92
end
function ns.Texture(name)
    return name
end
function ns.Try(fn, ...)
    return true, fn(...)
end
for _, file in ipairs({
    "Data/Palette",
    "Data/Gradients",
    "Tints",
    "Cursor/Pieces",
    "Cursor/Around",
    "Cursor/Trail",
    "Cursor/Ring",
}) do
    assert(loadfile("addons/Lustre/" .. file .. ".lua"))("Lustre", ns)
end
local Around, Trail, Ring = ns.CursorAround, ns.CursorTrail, ns.CursorRing

local GOLD, ICE, WARM = "accent", "color:azure:60", "gradient:" .. ns.GradientData.gradients[1].key

-- The settings a new player has, from the AddOn itself: a look is judged as it comes, not at its best.
local plugin = assert(io.open("addons/Lustre/Core/Plugin.lua")):read("*a")
local DEFAULTS =
    assert(loadstring(string.match(plugin, "local function cursorDefaults%(%)(.-)\nend\n"), "cursorDefaults"))()
local function look(part, more)
    local set = {}
    for name, value in pairs(DEFAULTS[part]) do
        set[name] = value
    end
    for name, value in pairs(more) do
        set[name] = value
    end
    return set
end

local function print1(...)
    io.write(table.concat({ ... }, "\t"), "\n")
end
-- Everything that shows, lowest first.
local function dump(kind, id, w, h)
    print1("cell", kind, id, w, h)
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
        if a.t.layer ~= b.t.layer then
            return a.t.layer < b.t.layer
        end
        return a.t.level == b.t.level and a.i < b.i or a.t.level < b.t.level
    end)
    for _, one in ipairs(list) do
        local t = one.t
        local x, y = t:Center()
        local tw, th = t:GetSize()
        local arc = t.arc or { 0, 1 }
        local cells = { "tex", t.file, t.blend, one.alpha, x, y, tw, th, t.turn, arc[1], arc[2] }
        for _, group in ipairs({ t.colors, t.cut, t.off }) do
            for _, v in ipairs(group) do
                cells[#cells + 1] = v
            end
        end
        for i, v in ipairs(cells) do
            cells[i] = tostring(v)
        end
        print1(unpack(cells))
    end
    all = {}
end

local function root(w, h)
    local frame = new(nil)
    frame:SetSize(w, h)
    return frame
end

local function around(kind, id, color, opacity)
    local o = Around.New(root(150, 150))
    Around.Set(o, look("around", { look = id, count = DEFAULTS.around.counts[id], color = color, opacity = opacity }))
    Around.Fade(o, 1)
    Around.Step(o, 0.01, 75, 75)
    dump(kind, id, 150, 150)
end
-- A quick loop of half a second, seen that many times.
local function trail(kind, id, color, opacity, frames)
    local o = Trail.New(root(220, 150))
    Trail.Set(o, look("trail", { look = id, color = color, opacity = opacity }))
    for k = 0, frames do
        local s = k / frames
        local a = -0.6 + s * 5.6
        Trail.Step(o, 0.5 / frames, 50 + 120 * s + 30 * math.cos(a), 72 + 42 * math.sin(a))
    end
    dump(kind, id, 220, 150)
end

-- What circles in space, at eight moments of its way, with the pointer where the page's example has it.
local MOMENTS, APART = 8, 0.3
local function moments(id, color, count)
    local frame = root(84, 84)
    local o = Around.New(frame)
    local set = look("around", { look = id, count = count or DEFAULTS.around.counts[id], color = color })
    Around.Set(o, set)
    Around.Fade(o, 1)
    local kept = all
    for _ = 1, MOMENTS do
        all = {}
        for i, t in ipairs(kept) do
            all[i] = t
        end
        Around.Step(o, APART, 42, 42)
        local hand = frame:CreateTexture(nil, "OVERLAY", nil, 7)
        hand:SetTexture("cursor/pointer")
        hand:SetSize(18, 18)
        hand:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 42 - 3, 42 + 3)
        dump("moment", id, 84, 84)
    end
end

local COLORS = { [0] = WARM, GOLD, ICE }
for i, one in ipairs(Around.LOOKS) do
    around("around", one.id, COLORS[i % 3], 1)
end
for i, one in ipairs(Trail.LOOKS) do
    trail("trail", one.id, one.id == "colors" and WARM or COLORS[i % 3], 1, 30)
end
-- As Page.lua's paintAround does it.
for i, one in ipairs(Around.LOOKS) do
    local o = Around.New(root(104, 62))
    local set = { look = one.id, distance = 19, size = 9, count = DEFAULTS.around.counts[one.id], moves = false }
    set.speed, set.color = 1, COLORS[i % 3]
    Around.Set(o, set)
    Around.Fade(o, 1)
    Around.Step(o, 0, 52 - o.middleX, 31 - o.middleY)
    dump("tile", one.id, 104, 62)
end
moments("orbs", ICE)
moments("atom", WARM)
moments("runes", GOLD)
moments("stars", ICE)
moments("orbs", WARM, 6)
moments("runes", WARM, 8)
moments("stars", GOLD, 8)
-- The same at 20 frames a second.
trail("trail", "light", GOLD, 1, 10)
trail("trail", "ribbon", ICE, 1, 10)
for _, opacity in ipairs({ 0.1, 0.25, 0.5, 1 }) do
    around("opacity", "spark", GOLD, opacity)
end
for _, opacity in ipairs({ 0.1, 0.25, 0.5, 1 }) do
    trail("opacity of the trail", "light", GOLD, opacity, 30)
end
for i = 1, 5 do
    local o = Ring.New(root(150, 150))
    Ring.Set(o, {
        size = 48,
        thickness = i,
        color = i % 2 == 0 and WARM or i == 5 and ICE or GOLD,
        opacity = 1,
        glow = i == 1 and 0 or 0.5,
        motion = i < 4 and "run" or "still",
        gcd = true,
        flash = true,
        cast = true,
    })
    Ring.Fade(o, 1)
    if i ~= 1 then
        Ring.Gcd(o, -0.6, 1.5)
        Ring.Cast(o, -1.8, 2.5, false)
    end
    Ring.Step(o, 0.4, 75, 75)
    dump("ring", "ring-" .. i, 150, 150)
end
