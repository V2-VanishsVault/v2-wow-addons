-- For tilt.ts: runs the real Lua of an arrow seen from the side (ArrowArt.lua, ArrowTilt.lua) on a few fake frames, and
-- prints where each texture lies. So the sheet shows what the AddOn draws, not a second version of it.
--   luajit tools/lustre-arrows/tilt.lua     (from the root of the repository)
-- luacheck: ignore 121 212/self
local all = {}
local Object = {}
Object.__index = Object
local function nothing() end
for _, name in ipairs({
    "SetAllPoints",
    "EnableMouse",
    "SetSnapToPixelGrid",
    "SetTexelSnappingBias",
    "SetParent",
    "SetFrameLevel",
    "ClearAllPoints",
    "SetDrawLayer",
}) do
    Object[name] = nothing
end
local function new(parent)
    return setmetatable({ parent = parent, shown = true, w = 0, h = 0, x = 0, y = 0, turn = 0 }, Object)
end
function CreateFrame(_, _, parent)
    return new(parent)
end
function issecretvalue()
    return false
end
function Object:GetFrameLevel()
    return 1
end
function Object:SetPoint(_, _, _, x, y)
    self.x, self.y, self.placed = x, y, true
end
function Object:SetSize(w, h)
    self.w, self.h = w, h
end
function Object:SetShown(on)
    self.shown = on and true or false
end
function Object:Hide()
    self.shown = false
end
function Object:CreateTexture(_, _, _, level)
    local t = new(self)
    t.level, t.blend, t.color = level or 0, "BLEND", { 1, 1, 1, 1 }
    t.cut, t.off = { 0, 1, 0, 1 }, { 0, 0, 0, 0, 0, 0, 0, 0 }
    all[#all + 1] = t
    return t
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
    self.color = { r, g, b, a or 1 }
end
function Object:SetVertexOffset(i, x, y)
    self.off[2 * i - 1], self.off[2 * i] = x, y
end
function Object:SetRotation(turn)
    self.turn = turn
end

local ns = { me = {}, API = {}, DUI = {} }
function ns.Texture(name)
    return name
end
for _, file in ipairs({ "Data/Palette", "Data/Gradients", "Data/ArrowColors", "Tints", "ArrowTilt", "ArrowArt" }) do
    assert(loadfile("addons/Lustre/" .. file .. ".lua"))("Lustre", ns)
end

local function line(...)
    local cells = { ... }
    for i, v in ipairs(cells) do
        cells[i] = tostring(v)
    end
    io.write(table.concat(cells, "\t"), "\n")
end

-- Seen from the side the corners say all; from above, the picture fills the frame and is turned.
local function dump(look, tall, heading)
    all = {}
    local arrow = ns.ArrowArt.Attach(new(nil))
    arrow.SetHeight(tall)
    arrow.SetLook(look)
    arrow.SetAngle(heading)
    line("arrow", look.set, look.shape, look.view, tall, heading)
    local list = {}
    for i, t in ipairs(all) do
        if t.shown and t.parent.shown and t.file then
            t.i = i
            list[#list + 1] = t
        end
    end
    table.sort(list, function(a, b)
        return a.level == b.level and a.i < b.i or a.level < b.level
    end)
    for _, t in ipairs(list) do
        local w, h, x, y = t.w, t.h, t.x, t.y
        if not t.placed then
            w, h = arrow.frame.w, arrow.frame.h
            x, y = -w / 2, h / 2
        end
        local cells = { "tex", t.file, t.blend, t.color[1], t.color[2], t.color[3], t.color[4] }
        for i = 1, 4 do
            cells[#cells + 1] = t.cut[i]
        end
        for i = 1, 4 do
            local cx = x + (i > 2 and w or 0) + t.off[2 * i - 1]
            local cy = y - (i % 2 == 0 and h or 0) + t.off[2 * i]
            cells[#cells + 1] = cx * math.cos(t.turn) - cy * math.sin(t.turn)
            cells[#cells + 1] = cx * math.sin(t.turn) + cy * math.cos(t.turn)
        end
        line(unpack(cells))
    end
end

local SETS, SHAPES = ns.ArrowArt.SETS, ns.ArrowArt.SHAPES
local METALS, GEMS = ns.ArrowArt.METALS, ns.ArrowArt.GEMS
-- Every arrow with a gem, and the plain ones: large from above and in eight headings, then as large as in the game.
for i, set in ipairs(SETS) do
    for j, shape in ipairs(SHAPES) do
        local look = {
            set = set.id,
            shape = shape.id,
            size = 1,
            metal = METALS[(i * 3 + j * 2) % #METALS + 1].word,
            gem = GEMS[(i * 5 + j * 4) % #GEMS + 1].word,
        }
        for _, tall in ipairs({ 136, 40 }) do
            look.view = "above"
            dump(look, tall, 0)
            look.view = "tilted"
            for step = 0, 7 do
                dump(look, tall, -step * math.pi / 4)
            end
        end
    end
end
