-- For scripts/frame-art-sheet.ts: runs the real Lua of the weather, or of the festive decorations, on a handful of fake
-- frames and prints what each texture would be on the screen, one line each. So the sheet shows what the AddOn draws,
-- not a second version of it.
--   luajit scripts/frame-art-sheet.lua [festive]     (from the root of the repository)
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }
local all = {}
local function nothing() end

local Object = {}
Object.__index = Object
for _, name in ipairs({
    "EnableMouse",
    "SetScript",
    "SetSnapToPixelGrid",
    "SetTexelSnappingBias",
    "SetParent",
    "SetClipsChildren",
}) do
    Object[name] = nothing
end
local function new(parent, x, y, w, h)
    return setmetatable({ parent = parent, x = x, y = y, w = w, h = h, shown = true, alpha = 1, level = 1 }, Object)
end
function Object:GetParent()
    return self.parent
end
function Object:SetFrameLevel(level)
    self.level = level
end
function Object:GetFrameLevel()
    return self.level
end
function Object:SetAllPoints(to)
    self.x, self.y, self.w, self.h = to.x, to.y, to.w, to.h
end
function Object:ClearAllPoints() end
function Object:GetWidth()
    return self.w
end
function Object:GetHeight()
    return self.h
end
function Object:GetEffectiveScale()
    return 1
end
function Object:GetScale()
    return 1
end
function Object:IsAnchoringRestricted()
    return false
end
function Object:GetRect()
    return self.x, self.y, self.w, self.h
end
function Object:IsShown()
    return self.shown
end
Object.IsVisible = Object.IsShown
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
function Object:SetSize(w, h)
    self.w, self.h = w, h
end
-- Every piece hangs by its middle from one point of its root.
function Object:SetPoint(_, to, on, x, y)
    self.cx = to.x + (on:find("LEFT") and 0 or on:find("RIGHT") and to.w or to.w / 2) + x
    self.cy = to.y + (on:find("TOP") and to.h or on:find("BOTTOM") and 0 or to.h / 2) + y
end
function Object:SetTexture(file)
    self.file = file
end
function Object:SetTexCoord(a, b, c, d, e, f, g, h)
    -- upper left, lower left, upper right, lower right
    self.cut = e and { a, b, c, d, e, f, g, h } or { a, c, a, d, b, c, b, d }
end
function Object:SetBlendMode(mode)
    self.add = mode == "ADD"
end
function Object:SetVertexColor(r, g, b)
    self.tint = { r, g, b }
end
function Object:SetVertexOffset(i, x, y)
    self.bent = self.bent or {}
    self.bent[i] = { x, y }
end
function Object:CreateTexture(_, layer, _, sub)
    local t = new(self, 0, 0, 0, 0)
    t.layer, t.sub, t.cut = LAYER[layer], sub or 0, { 0, 0, 0, 1, 1, 0, 1, 1 }
    t.root = self
    all[#all + 1] = t
    return t
end

local Group, Anim = {}, {}
Group.__index, Anim.__index = Group, Anim
function Object:CreateAnimationGroup()
    self.steps = {}
    return setmetatable({ of = self }, Group)
end
Group.Play, Group.Stop = nothing, nothing
function Group:SetLooping(how)
    self.of.bounce = how == "BOUNCE"
end
function Group:CreateAnimation(kind)
    local anim = setmetatable({ kind = kind, delay = 0, time = 1, smooth = "NONE" }, Anim)
    table.insert(self.of.steps, anim)
    return anim
end
for setter, key in pairs({
    SetFromAlpha = "from",
    SetToAlpha = "to",
    SetDuration = "time",
    SetStartDelay = "delay",
    SetSmoothing = "smooth",
    SetDegrees = "degrees",
}) do
    Anim[setter] = function(self, value)
        self[key] = value
    end
end
function Anim:SetOffset(x, y)
    self.x, self.y = x, y
end
function Anim:SetScaleFrom(x, y)
    self.fx, self.fy = x, y
end
function Anim:SetScaleTo(x, y)
    self.tx, self.ty = x, y
end
function Anim:SetOrigin(point)
    self.point = point
end

-- Where a texture is at a moment of its animation.
local function at(t, time)
    local x, y, w, h, alpha, turn = t.cx, t.cy, t.w, t.h, t.alpha, 0
    if not t.steps then
        return x, y, w, h, alpha, turn
    end
    local long = 0
    for _, a in ipairs(t.steps) do
        long = math.max(long, a.delay + a.time)
    end
    time = time % (t.bounce and 2 * long or long)
    time = time > long and 2 * long - time or time
    for _, a in ipairs(t.steps) do
        local p = math.max(0, math.min(1, (time - a.delay) / a.time))
        if a.kind == "Alpha" and time >= a.delay then
            alpha = a.from + (a.to - a.from) * p
        elseif a.kind == "Translation" then
            p = a.smooth == "IN" and p * p or p
            x, y = x + a.x * p, y + a.y * p
        elseif a.kind == "Scale" then
            local sx, sy = a.fx + (a.tx - a.fx) * p, a.fy + (a.ty - a.fy) * p
            y = y + (a.point == "TOP" and 1 or a.point == "CENTER" and 0 or -1) * h * (1 - sy) / 2
            w, h = w * sx, h * sy
        elseif a.kind == "Rotation" then
            turn = turn + math.rad(a.degrees) * p
        end
    end
    -- Round the middle of its upper side, when it hangs.
    if turn ~= 0 and t.steps[1].point == "TOP" then
        x, y = x + h / 2 * math.sin(turn), y + h / 2 * (1 - math.cos(turn))
    end
    return x, y, w, h, alpha, turn
end

function CreateFrame(_, _, parent)
    return new(parent, 0, 0, 0, 0)
end
function issecretvalue()
    return false
end
C_Timer = { After = nothing }
local ns = { me = {}, API = {} }
function ns.Try(fn, ...)
    return true, fn(...)
end
function ns.Texture(name)
    return name
end
for _, file in ipairs({ "FrameArt/FrameArt", "Weather/Art", "Festive/Layout", "Festive/Art" }) do
    assert(loadfile("addons/Lustre/" .. file .. ".lua"))("Lustre", ns)
end

-- One card of the sheet: x and y from its lower left. { id, x, y, w, h, shape }; the first has a portrait.
local FRAMES = {
    { "unit", 46, 196, 214, 52, face = { 18, 187, 70, 70, round = true } },
    { "unit", 330, 200, 190, 44, face = { 484, 190, 64, 64 } },
    { "action", 26, 112, 40, 40 },
    { "action", 70, 112, 40, 40 },
    { "action", 114, 112, 40, 40 },
    { "action", 158, 112, 40, 40 },
    { "group", 226, 114, 78, 36 },
    { "group", 308, 114, 78, 36 },
    { "cast", 410, 124, 150, 20 },
    { "window", 594, 70, 120, 120, round = true },
    { "infobar", 20, 40, 540, 24 },
    { "dayarc", 760, 120, 230, 115, arch = true },
    { "dayarc", 760, 30, 230, 57.5, arch = true },
}
local function weather(kind, level, moves)
    return ns.FrameArt.New({
        level = 1,
        dress = function(spot)
            ns.WeatherArt.Dress(spot, kind)
            ns.WeatherArt.Show(spot, level)
            ns.WeatherArt.Move(spot, moves)
        end,
    })
end
local function festive(id, amount)
    return ns.FrameArt.New({
        level = 2,
        dress = function(spot)
            ns.FestiveArt.Dress(spot, id, amount)
            ns.FestiveArt.Move(spot, true, true)
        end,
    })
end
local function card(name, time, ...)
    all = {}
    local arts = { ... }
    io.write("card\t", name, "\n")
    for _, f in ipairs(FRAMES) do
        local frame = new(nil, f[2], f[3], f[4], f[5])
        frame.level = 1
        local face = f.face and new(frame, unpack(f.face))
        if face then
            face.level = 30
        end
        for _, art in ipairs(arts) do
            art:Adopt(
                frame,
                f[1],
                { round = f.round, arch = f.arch, portrait = face, portraitRound = f.face and f.face.round }
            )
        end
    end
    for i, t in ipairs(all) do
        t.i = i
    end
    table.sort(all, function(a, b)
        if a.root.level ~= b.root.level then
            return a.root.level < b.root.level
        elseif a.layer ~= b.layer then
            return a.layer < b.layer
        elseif a.sub ~= b.sub then
            return a.sub < b.sub
        end
        return a.i < b.i
    end)
    for _, t in ipairs(all) do
        local x, y, w, h, alpha, turn = at(t, time or 0)
        if t.shown and alpha > 0.01 then
            local out = { "tex", t.root.level, t.file, alpha, x, y, w, h, unpack(t.cut) }
            for _, v in ipairs({ turn, t.add and 1 or 0, unpack(t.tint or { 1, 1, 1 }) }) do
                out[#out + 1] = v
            end
            for i = 1, t.bent and 4 or 0 do
                out[#out + 1], out[#out + 2] = t.bent[i][1], t.bent[i][2]
            end
            io.write(table.concat(out, "\t"), "\n")
        end
    end
end

if arg[1] == "festive" then
    for _, holiday in ipairs(ns.FestiveArt.HOLIDAYS) do
        card(holiday.id, 3.37, festive(holiday.id, 0.8))
    end
    card("winterveil, later", 5.1, festive("winterveil", 0.8))
    card("winterveil, a little", 1, festive("winterveil", 0.3))
    card("winterveil and snow", 3.37, weather("snow", 0.8, true), festive("winterveil", 0.8))
    card("hallowsend and rain", 3.37, weather("rain", 0.8, true), festive("hallowsend", 0.8))
else
    for _, kind in ipairs(ns.WeatherArt.KINDS) do
        card(kind, nil, weather(kind, 0.3, false))
        card(kind, 3.37, weather(kind, 1, true))
    end
end
