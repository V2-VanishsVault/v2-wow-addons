-- For scripts/banner-sheet.ts: runs the real Lua of the banner styles on a handful of fake frames, and prints what each
-- piece would be on the screen, one line each: at rest, and at moments of its animations. So the sheet shows what the
-- AddOn draws, not a second version of it.
--   luajit scripts/banner-sheet.lua [style...]     (from the root of the repository)
local all, now = {}, {} -- pieces in the order they were made; what the animations do to each at this moment
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }

local Object = {}
Object.__index = Object
local function nothing() end
for _, name in ipairs({
    "EnableMouse",
    "SetScript",
    "SetSnapToPixelGrid",
    "SetTexelSnappingBias",
    "SetMinMaxValues",
    "SetShadowColor",
    "SetMaxLines",
}) do
    Object[name] = nothing
end
local function new(parent, kind)
    local high = parent and parent.high and parent.high + 1 or 0
    return setmetatable(
        { parent = parent, kind = kind, shown = true, alpha = 1, scale = 1, w = 0, h = 0, high = high },
        Object
    )
end
function Object:SetAllPoints(to)
    self.point, self.all = { "CENTER", to, "CENTER", 0, 0 }, true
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
function Object:SetWidth(w)
    self.w = w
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
function Object:IsShown()
    return self.shown
end
Object.IsVisible = Object.IsShown
function Object:SetAlpha(a)
    self.alpha = a
end
function Object:GetAlpha()
    return self.alpha
end
function Object:GetParent()
    return self.parent
end
function Object:SetFrameLevel(level)
    self.high = level
end
function Object:GetFrameLevel()
    return self.high
end
function Object:SetScale(s)
    self.scale = s
end
local function piece(parent, kind, layer, level)
    local t = new(parent, kind)
    t.layer, t.level, t.blend = LAYER[layer or "ARTWORK"], level or 0, "BLEND"
    t.colors, t.cut, t.masks = { 1, 1, 1, 1, 1, 1 }, { 0, 1, 0, 1 }, {}
    all[#all + 1] = t
    return t
end
function Object:CreateTexture(_, layer, _, level)
    return piece(self, "tex", layer, level)
end
function Object:CreateLine(_, layer)
    return piece(self, "line", layer)
end
function Object:CreateMaskTexture()
    return new(self, "mask")
end
function Object:SetTexture(file)
    self.file = file
end
function Object:SetColorTexture(r, g, b)
    self.file = "white"
    self:SetVertexColor(r, g, b)
end
function Object:SetThickness(t)
    self.thick = t
end
function Object:SetStartPoint(_, _, x, y)
    self.from = { x, y }
end
function Object:SetEndPoint(_, _, x, y)
    self.to = { x, y }
end
function Object:SetBlendMode(mode)
    self.blend = mode
end
function Object:SetTexCoord(l, r, t, b)
    self.cut = { l, r, t, b }
end
function Object:SetVertexColor(r, g, b)
    self.colors = { r, g, b, r, g, b }
end
function Object:SetGradient(_, left, right)
    self.colors = { left[1], left[2], left[3], right[1], right[2], right[3] }
end
function Object:AddMaskTexture(mask)
    self.masks[#self.masks + 1] = mask
end
-- Words
function Object:SetFont(_, size)
    self.size = size
end
function Object:SetWordWrap(on)
    self.wrap = on
end
function Object:SetText(text)
    self.text = text
end
function Object:SetTextColor(r, g, b)
    self.ink = { r, g, b }
end
function Object:GetStringWidth()
    return 0.46 * self.size * #string.gsub(string.gsub(self.text or "", "|c%x%x%x%x%x%x%x%x", ""), "|r", "")
end
-- A bar
function Object:SetStatusBarTexture(file)
    self.fill = piece(self, "tex", "ARTWORK")
    self.fill.file = file
end
function Object:SetStatusBarColor(r, g, b)
    self.fill:SetVertexColor(r, g, b)
end
function Object:SetValue(v)
    self.fill:SetSize(self.w * v, self.h)
    self.fill:SetPoint("CENTER", self, "CENTER", -self.w * (1 - v) / 2, 0)
end

-- The game's animations: each knows what it does at a moment.
local Group, Anim = {}, {}
Group.__index, Anim.__index = Group, Anim
function Object:CreateAnimationGroup()
    return setmetatable({ anims = {} }, Group)
end
function Group:CreateAnimation(kind)
    local anim = setmetatable({ kind = kind, order = 1, delay = 0, time = 0, smooth = "NONE" }, Anim)
    self.anims[#self.anims + 1] = anim
    return anim
end
for _, name in ipairs({ "SetToFinalAlpha", "SetLooping", "Play", "Stop", "SetScript" }) do
    Group[name] = nothing
end
for setter, key in pairs({
    SetTarget = "target",
    SetOrder = "order",
    SetSmoothing = "smooth",
    SetFromAlpha = "from",
    SetToAlpha = "to",
    SetDegrees = "degrees",
    SetDuration = "time",
    SetStartDelay = "delay",
}) do
    Anim[setter] = function(self, value)
        self[key] = value
    end
end
function Anim:SetOffset(x, y)
    self.x, self.y = x, y
end
function Anim:SetScaleFrom(x, y)
    self.fromX, self.fromY = x, y
end
function Anim:SetScaleTo(x, y)
    self.toX, self.toY = x, y
end
Anim.SetOrigin = nothing
local EASE = {
    NONE = function(p)
        return p
    end,
    IN = function(p)
        return p * p
    end,
    OUT = function(p)
        return 1 - (1 - p) * (1 - p)
    end,
    IN_OUT = function(p)
        return p * p * (3 - 2 * p)
    end,
}
local function run(set, t)
    for _, anim in ipairs(set.group.anims) do
        local done = anim.order == 1 and #set.list > 1 and 1
            or anim.time > 0 and (t - anim.delay) / anim.time
            or t >= anim.delay and 1
            or 0
        if done > 0 or anim.kind == "Translation" and anim.order == 1 then
            local p = EASE[anim.smooth](math.min(1, done))
            local it = now[anim.target] or { x = 0, y = 0, sx = 1, sy = 1, turn = 0 }
            now[anim.target] = it
            if anim.kind == "Alpha" then
                it.alpha = anim.from + (anim.to - anim.from) * p
            elseif anim.kind == "Translation" then
                it.x, it.y = it.x + anim.x * p, it.y + anim.y * p
            elseif anim.kind == "Scale" then
                it.sx = it.sx * (anim.fromX + (anim.toX - anim.fromX) * p)
                it.sy = it.sy * (anim.fromY + (anim.toY - anim.fromY) * p)
            else
                it.turn = it.turn + math.rad(anim.degrees) * p
            end
        end
    end
end

function CreateFrame(kind, _, parent)
    return new(parent, kind)
end
function CreateColor(r, g, b)
    return { r, g, b }
end
function UnitClass()
    return "Mage", "MAGE"
end
function issecretvalue()
    return false
end
function GetTime()
    return 0
end

local ns = { me = {}, DUI = { Style = {} }, API = {} }
function ns.API.Accent()
    return 1, 0.76, 0.28
end
function ns.API.ClassColor()
    return 0.25, 0.78, 0.92
end
function ns.API.Text(parent)
    return piece(parent, "text", "OVERLAY")
end
function ns.Texture(name)
    return name
end
function ns.Try(fn, ...)
    return true, fn(...)
end
local FILES = { "Data/Palette", "Data/Gradients", "Tints", "Cursor/Pieces", "Banners/Pieces", "Banners/Styles" }
for _, file in ipairs(FILES) do
    assert(loadfile("addons/Lustre/" .. file .. ".lua"))("Lustre", ns)
end
local Kit, Styles = ns.BannerKit, ns.BannerStyles

local GREEN = "|cff66dd77"
local WORDS = {
    level = {
        label = "LEVEL",
        number = "42",
        gains = GREEN
            .. "+18|r Health  ·  "
            .. GREEN
            .. "+15|r Mana  ·  "
            .. GREEN
            .. "+2|r Intellect  ·  "
            .. GREEN
            .. "+1|r Spirit",
        talents = "1 new talent point",
    },
    zone = {
        name = "Stranglethorn Vale",
        sub = "Grom'gol Base Camp",
        pvp = "Contested Territory",
        pvpColor = { 1, 0.7, 0 },
    },
    rep = { standing = "Honored", standingColor = { 0.35, 0.8, 0.45 }, faction = "Timbermaw Hold" },
    achievement = {
        icon = "white",
        label = "Challenge complete  ·  Exploration",
        name = "Explore Elwynn Forest",
        points = "+10 Legacy Points",
        more = "and 2 more",
    },
}

local function center(it)
    local moved = now[it] or {}
    if not it.point then
        return 0, 0
    end
    local from, to, _, x, y = unpack(it.point)
    local cx, cy = center(to)
    if from == "TOP" then
        y = y - (it.size and it.size * 0.56 or it.h / 2) -- the middle of a first line
    end
    return cx + ((x or 0) + (moved.x or 0)) * it.parent.scale, cy + ((y or 0) + (moved.y or 0)) * it.parent.scale
end
local function size(it)
    if it.all then
        return size(it.point[2])
    end
    local moved = now[it] or {}
    return it.w * (moved.sx or 1), it.h * (moved.sy or 1)
end
local function strength(it)
    local a = 1
    while it do
        a = it.shown and a * (now[it] and now[it].alpha or it.alpha) or 0
        it = it.parent
    end
    return a
end
local function print1(...)
    local cells = { ... }
    for i, v in ipairs(cells) do
        cells[i] = tostring(v)
    end
    io.write(table.concat(cells, "\t"), "\n")
end

local function dump(name, o)
    print1("cell", name, o.kind, o.w, o.h)
    local list = {}
    for i, it in ipairs(all) do
        local a = strength(it)
        if a > 0.004 then
            list[#list + 1] = { it = it, a = a, i = i, depth = it.parent.high }
        end
    end
    table.sort(list, function(a, b)
        if a.depth ~= b.depth then
            return a.depth < b.depth
        elseif a.it.layer ~= b.it.layer then
            return a.it.layer < b.it.layer
        end
        return a.it.level == b.it.level and a.i < b.i or a.it.level < b.it.level
    end)
    for _, one in ipairs(list) do
        local it, c = one.it, one.it.colors
        local x, y = center(it)
        if it.kind == "text" then
            local by = it.parent.scale
            print1("text", it.text, one.a, x, y, it.size * by, it.wrap and it.w * by or 0, unpack(it.ink))
        else
            local w, h = size(it)
            local turn = now[it] and now[it].turn or 0
            if it.kind == "line" then
                local dx, dy = it.to[1] - it.from[1], it.to[2] - it.from[2]
                x, y = (it.from[1] + it.to[1]) / 2, (it.from[2] + it.to[2]) / 2
                w, h, turn = math.sqrt(dx * dx + dy * dy), it.thick, math.atan2(dy, dx)
            else
                w, h = w * it.parent.scale, h * it.parent.scale
            end
            local cells = { "tex", it.file, it.blend, one.a, x, y, w, h, turn }
            for _, group in ipairs({ it.cut, c }) do
                for _, v in ipairs(group) do
                    cells[#cells + 1] = v
                end
            end
            for _, mask in ipairs(it.masks) do
                local mx, my = center(mask)
                local mw, mh = size(mask)
                for _, v in ipairs({ mask.file, mx, my, mw, mh }) do
                    cells[#cells + 1] = v
                end
            end
            print1(unpack(cells))
        end
    end
end

local COLORS = { "accent", "color:azure:60", "gradient:" .. ns.GradientData.gradients[1].key }
local function make(kind, style, color)
    all, now = {}, {}
    local o = Styles.New(new(nil), kind, style.id)
    Styles.Look(o, { color = color, opacity = 1, speed = 1 })
    Styles.Words(o, setmetatable({ font = "font" }, { __index = WORDS[kind] }))
    Styles.Fill(o, 0.64)
    Kit.Enter(o, false)
    return o
end
local wanted = {}
for _, id in ipairs(arg) do
    wanted[id] = true
end
local styles = {} -- all, or the ones named
for i, style in ipairs(Styles.LIST) do
    if #arg == 0 or wanted[style.id] then
        styles[#styles + 1] = { i, style }
    end
end
for _, one in ipairs(styles) do
    local i, style = unpack(one)
    for k, kind in ipairs({ "level", "zone", "rep", "achievement" }) do
        dump("rest", make(kind, style, COLORS[(i + k) % 3 + 1]))
    end
end
-- How it comes and goes: seconds since the start, then seconds since it began to leave.
for _, one in ipairs(styles) do
    local i, style = unpack(one)
    for _, t in ipairs({ 0.08, 0.2, 0.32, 0.48, 0.7, 1.4 }) do
        local o = make("zone", style, COLORS[i % 3 + 1])
        Kit.Enter(o, true)
        for _, set in ipairs(o.loops) do
            run(set, set.late and 0 or t)
        end
        run(o.into, t)
        dump("in", o)
    end
    for _, t in ipairs({ 0.12, 0.3 }) do
        local o = make("zone", style, COLORS[i % 3 + 1])
        run(o.away, t)
        dump("out", o)
    end
end
