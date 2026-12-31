-- For scripts/scene-sheet.ts: runs the real Lua of the photoreal scenes (Banners/SceneArt.lua) on fake frames,
-- and prints where each texture would be on the screen at some moments, one line each. So the sheet shows
-- what the AddOn draws.
--   luajit scripts/scene-sheet.lua <width> <height> [scene]     (from the root of the repository)
local W, H, ONLY = tonumber(arg[1]), tonumber(arg[2]), arg[3]
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }
local AT = { CENTER = { 0.5, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 } }

local Object, all = {}, {}
Object.__index = Object
local function nothing() end
for _, name in ipairs({ "EnableMouse", "SetSnapToPixelGrid", "SetTexelSnappingBias", "ClearAllPoints" }) do
    Object[name] = nothing
end
local function new(parent, kind)
    local o =
        { parent = parent, kind = kind, shown = true, a = 1, w = 0, h = 0, level = 0, children = {}, scripts = {} }
    if parent then
        o.level = parent.level + 1
        if kind == "frame" then
            table.insert(parent.children, o)
        end
    end
    return setmetatable(o, Object)
end
function Object:SetAllPoints()
    self.all = true
end
function Object:SetPoint(from, to, on, x, y)
    self.point = { from, to, on, x or 0, y or 0 }
end
function Object:SetSize(w, h)
    self.w, self.h = w, h
end
function Object:SetWidth(w)
    self.w = w
end
function Object:GetWidth()
    return self.w
end
function Object:GetSize()
    return self.w, self.h
end
function Object:GetChildren()
    return unpack(self.children)
end
function Object:Show()
    self.shown = true
end
function Object:Hide()
    self.shown = false
end
function Object:IsVisible()
    return self.shown
end
function Object:SetAlpha(a)
    self.a = a
    self.corners = nil -- as in the game: a gradient does not outlive it
end
function Object:SetIgnoreParentAlpha(on)
    self.alone = on
end
function Object:SetFrameLevel(level)
    self.level = level
end
function Object:GetFrameLevel()
    return self.level
end
function Object:SetScript(name, fn)
    self.scripts[name] = fn
end
function Object:CreateTexture(_, layer, _, sub)
    local t = new(self, "texture")
    t.layer, t.sub, t.add, t.masks, t.color = LAYER[layer or "ARTWORK"], sub or 0, false, {}, { 1, 1, 1, 1 }
    t.uv, t.move, t.turn = { 0, 0, 0, 1, 1, 0, 1, 1 }, { 0, 0, 0, 0, 0, 0, 0, 0 }, 0
    all[#all + 1] = t
    return t
end
function Object:CreateMaskTexture()
    return new(self, "mask")
end
function Object:SetTexture(file, wrap)
    self.file, self.wrap = file, wrap
end
function Object:SetColorTexture()
    self.file = "white"
end
function Object:SetBlendMode(mode)
    self.add = mode == "ADD"
end
local moved, drawn = 0, 0
function Object:SetTexCoord(...)
    if select("#", ...) == 4 then
        local left, right, top, bottom = ...
        self.uv = { left, top, left, bottom, right, top, right, bottom }
        return
    end
    moved = moved + 1
    self.uv = { ... }
end
function Object:SetVertexOffset(i, x, y)
    self.move[i * 2 - 1], self.move[i * 2] = x, y
end
function Object:SetRotation(turn)
    self.turn = turn
end
function Object:SetVertexColor(r, g, b, a)
    self.color, self.a, self.corners = { r, g, b, 1 }, a or 1, nil
end
function Object:SetGradient(_, low, high)
    self.corners = { low, high }
end
function Object:AddMaskTexture(mask)
    self.masks[#self.masks + 1] = mask
end
function CreateFrame(_, _, parent)
    return new(parent, "frame")
end
function CreateColor(r, g, b, a)
    return { r, g, b, a or 1 }
end
function issecretvalue()
    return false
end

local ns = { me = {}, API = {} }
function ns.API.MotionOn()
    return true
end
function ns.Texture(name, ext)
    return name .. "." .. (ext or "tga")
end
assert(loadfile("addons/Lustre/Banners/SceneArt.lua"))("Lustre", ns)

local function strength(it)
    local a = 1
    while it do
        a = it.shown and a * it.a or 0
        if it.alone then
            it = it.parent
            return it.shown and a or 0
        end
        it = it.parent
    end
    return a
end
local function middle(it)
    local from, _, on, x, y = unpack(it.point)
    return x + AT[on][1] * W + (0.5 - AT[from][1]) * it.w, y + AT[on][2] * H + (0.5 - AT[from][2]) * it.h
end
local function dump(scene, label)
    io.write("cell\t", scene, "\t", label, "\n")
    local list = {}
    for i, it in ipairs(all) do
        local a = strength(it)
        if a > 0.003 and it.file and it.point then
            list[#list + 1] = { it = it, a = a, i = i }
        end
    end
    table.sort(list, function(p, q)
        local a, b = p.it, q.it
        if a.parent.level ~= b.parent.level then
            return a.parent.level < b.parent.level
        elseif a.layer ~= b.layer then
            return a.layer < b.layer
        end
        return a.sub == b.sub and p.i < q.i or a.sub < b.sub
    end)
    drawn = math.max(drawn, #list)
    for _, one in ipairs(list) do
        local it = one.it
        local x, y = middle(it)
        local low, high = unpack(it.corners or { it.color, it.color })
        local cells = { it.file, it.wrap or "CLAMP", it.add and 1 or 0, one.a, it.turn }
        -- Upper left, lower left, upper right, lower right, as the game counts them.
        for n, at in ipairs({ { -0.5, 0.5 }, { -0.5, -0.5 }, { 0.5, 0.5 }, { 0.5, -0.5 } }) do
            local dx, dy = at[1] * it.w, at[2] * it.h
            local c, s = math.cos(it.turn), math.sin(it.turn)
            cells[#cells + 1] = x + dx * c - dy * s + it.move[n * 2 - 1]
            cells[#cells + 1] = y + dx * s + dy * c + it.move[n * 2]
        end
        for _, list1 in ipairs({ it.uv, low, high }) do
            for _, v in ipairs(list1) do
                cells[#cells + 1] = v
            end
        end
        for _, mask in ipairs(it.masks) do
            local mx, my = middle(mask)
            for _, v in ipairs({ mask.file, mx, my, mask.w, mask.h }) do
                cells[#cells + 1] = v
            end
        end
        for i, v in ipairs(cells) do
            cells[i] = type(v) == "number" and string.format("%.4f", v) or tostring(v)
        end
        io.write("tex\t", table.concat(cells, "\t"), "\n")
    end
end

-- Moments: seconds since the start; what has happened; how much is made (or left, for the lake).
local MOMENTS = {
    { 0.7, "coming", 0.04, 0.97 },
    { 3.0, "early", 0.15, 0.85 },
    { 6.13, "at work", 0.55, 0.6 },
    { 8.5, "done", 0.85, 0.42, 0.22 },
    { 12.3, "late", 1, 0.2 },
}
for _, scene in ipairs({ "water", "forge", "brew", "workshop", "sewing", "campfire" }) do
    if not ONLY or ONLY == scene then
        math.randomseed(7)
        all = {}
        local frame = new(nil, "frame")
        frame.w, frame.h, frame.level = W, H, 12
        frame.tide = new(frame, "part")
        frame.bobber = new(frame, "part")
        frame.countBox = new(frame, "part")
        frame.mark, frame.count, frame.words = new(frame, "part"), new(frame, "part"), {}
        frame.count.SetText = nothing
        local function guard(fn)
            return fn
        end
        local tide = scene == "water" and 1 or 0
        frame.tide.w = W * 1.1 * tide
        if scene == "water" then -- where DaylightUI's lies: 7 above its water line, 34 wide on a screen 768 high
            local b, unit = frame:CreateTexture(nil, "ARTWORK"), H / 768
            b.w, b.h, b.file, b.alone = 34 * unit, 34 * unit, "bobber", true
            b:SetPoint("CENTER", frame, "BOTTOMLEFT", W / 2, H * 0.095 + 7 * unit)
        end
        moved, drawn = 0, 0
        local frames = 0
        assert(ns.SceneArt.Begin(frame, scene, 1, guard, nothing))
        local root, t = frame.children[1], 0
        for _, at in ipairs(MOMENTS) do
            local to, struck = at[scene == "water" and 4 or 3], false
            while t < at[1] do
                local dt = 1 / 60
                t = t + dt
                tide = tide + (to - tide) * dt / math.max(dt, at[1] - t + dt)
                frame.tide.w = W * 1.1 * tide
                if at[5] and not struck and t >= at[1] - at[5] then
                    struck = true
                    ns.SceneArt.Strike(frame)
                end
                root.scripts.OnUpdate(root, dt)
                frames = frames + 1
            end
            dump(scene, at[2])
        end
        -- What it costs: textures made, the most seen at once, pieces of meshes moved in a frame at 60 frames a second.
        local cost = { scene, #all, drawn, string.format("%.1f", moved / frames) }
        io.write("count\t", table.concat(cost, "\t"), "\n")
    end
end
