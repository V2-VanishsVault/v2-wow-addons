-- For scripts/cast-art-sheet.ts and its test: runs the real Lua of the cast bar's decorations (CastBar/SchoolArt.lua)
-- on fake frames, and prints what each texture would be on the screen, one line each.
--   luajit scripts/cast-art-sheet.lua <wide> <tall> <slope left> <slope right> <past> <back 0|1> <amount> <seconds>
--     <share,share|rest> [school...]
-- A piece: piece, file, blend, depth (back, front, rim or inside), loose (0 or 1), its four corners (upper left, lower
-- left, upper right, lower right; units, y up), its part of the picture (left, right, top, foot), its color and
-- strength at the left and at the right, and the box that clips it.
local all = {} -- textures in the order they were made
local Object = {}
Object.__index = Object
local function nothing() end
for _, name in ipairs({
    "EnableMouse",
    "SetSnapToPixelGrid",
    "SetTexelSnappingBias",
    "SetAllPoints",
    "ClearAllPoints",
    "SetFrameLevel",
}) do
    Object[name] = nothing
end
local function new(parent)
    return setmetatable({ parent = parent, shown = true, alpha = 1 }, Object)
end
function Object:SetPoint(from, _, on, x, y)
    assert(on == "BOTTOMLEFT", "the sheet knows only this anchor")
    if from == "CENTER" then
        self.x, self.y = x, y
    elseif from == "BOTTOMLEFT" then
        self.left, self.foot = x, y
    else
        assert(from == "TOPRIGHT")
        self.right, self.top = x, y
    end
end
function Object:SetClipsChildren(on)
    self.clips = on
end
function Object:SetSize(w, h)
    self.w, self.h = w, h
end
function Object:Show()
    self.shown = true
end
function Object:Hide()
    self.shown = false
end
function Object:SetShown(on)
    self.shown = on
end
function Object:SetAlpha(a)
    self.alpha = math.max(0, math.min(1, a))
end
function Object:CreateTexture(_, _, _, level)
    local t = new(self)
    t.level, t.blend, t.i, t.off = level or 0, "BLEND", #all + 1, {}
    t.cut, t.from, t.to = { 0, 1, 0, 1 }, { 1, 1, 1, 1 }, { 1, 1, 1, 1 }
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
    self.cut[1], self.cut[2], self.cut[3], self.cut[4] = l, r, t, b
end
function Object:SetVertexColor(r, g, b)
    self.from, self.to = { r, g, b, 1 }, { r, g, b, 1 }
end
function Object:SetGradient(way, a, b)
    assert(way == "HORIZONTAL")
    self.from = { a.r, a.g, a.b, a.a }
    self.to = { b.r, b.g, b.b, b.a }
end
function Object:SetVertexOffset(i, x, y)
    self.off[2 * i - 1], self.off[2 * i] = x, y
end
function _G.CreateFrame(_, _, parent)
    return new(parent)
end
function _G.CreateColor(r, g, b, a)
    return { r = r, g = g, b = b, a = a }
end

local ns = { me = {} }
function ns.Texture(name, ext)
    return name .. "." .. ext
end
ns.Tints = {}
function ns.Tints.At(stops, spot) -- (as in Tints.lua)
    local at = spot * (#stops - 1)
    local i = math.max(1, math.min(#stops - 1, math.floor(at) + 1))
    local a, b, f = stops[i], stops[i + 1] or stops[i], at - (i - 1)
    return a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f
end
assert(loadfile("addons/Lustre/CastBar/SchoolArt.lua"))("Lustre", ns)

local function hex(list)
    local out = {}
    for r, g, b in list:gmatch("(%x%x)(%x%x)(%x%x)") do
        out[#out + 1] = { tonumber(r, 16) / 255, tonumber(g, 16) / 255, tonumber(b, 16) / 255 }
    end
    return out
end
-- The colors of docs/plan/cast-schools.md, and those of Fel fire.
local STOPS = {
    fire = hex("ffd84a ff8a1f d4300f"),
    fel = hex("dbff6b 5ce629 0a6b1a"),
    frost = hex("eefaff 7cc8ff 1f5fc8"),
    arcane = hex("ff9ce8 a75cff 4a2bd0"),
    shadow = hex("c9a2ff 7a35c8 2a0f4a"),
    holy = hex("fff6d0 ffcf52 d98a14"),
    nature = hex("c8f060 4fb83a 12806a"),
    lightning = hex("e8fbff 6fc4ff 2a62e8"),
    physical = hex("e2e8f0 a0a9b6 5c6470"),
}

local out = {}
local function print1(...)
    out[#out + 1] = table.concat({ ... }, "\t")
end
local wide, tall, left, right, past, back, amount, seconds = unpack(arg, 1, 8)
wide, tall, past = tonumber(wide), tonumber(tall), tonumber(past)

local function dump(art, school, share)
    print1("cell", school, share)
    local list = {}
    for _, t in ipairs(all) do
        local alpha, up, clip, depth = t.alpha, t, nil, nil
        while up do
            alpha = up.shown and alpha or 0
            depth = up == art.front and "front" or up == art.back and "back" or up == art.frame and "rim" or depth
            up = up.parent
            alpha = alpha * (up and up.alpha or 1)
            clip = up and up.clips and up or clip
        end
        if alpha > 0.002 then
            t.seen, t.clip, t.depth = alpha, clip, t == art.inner and "inside" or depth
            list[#list + 1] = t
        end
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then
            return a.level < b.level
        end
        return a.i < b.i
    end)
    for _, t in ipairs(list) do
        local o, c, a, b = t.off, t.cut, t.from, t.to
        if t.depth == "inside" then
            local x0 = art.now.edges[1].start
            local x1 = x0 + art.now.edges[1].run * art.now.share
            x0, x1 = math.min(x0, x1), math.max(x0, x1)
            o = { x0, tall, x0, 0, x1, tall, x1, 0 }
        else
            local l, r, f, h = t.x - t.w / 2, t.x + t.w / 2, t.y - t.h / 2, t.y + t.h / 2
            o = { l + o[1], h + o[2], l + o[3], f + o[4], r + o[5], h + o[6], r + o[7], f + o[8] }
        end
        local clip = t.clip or { left = 0, foot = 0, right = wide, top = tall }
        -- In the order the header says.
        local line = { "piece", t.file, t.blend, t.depth, t.loose and 1 or 0 }
        for _, part in ipairs({
            o,
            c,
            { a[1], a[2], a[3], a[4] * t.seen, b[1], b[2], b[3], b[4] * t.seen },
            { clip.left, clip.foot, clip.right, clip.top },
        }) do
            for _, v in ipairs(part) do
                line[#line + 1] = v
            end
        end
        print1(unpack(line))
    end
end

local moments = arg[9]
local schools = { unpack(arg, 10) }
for _, school in ipairs(schools[1] and schools or ns.CastArt.SCHOOLS) do
    all = {}
    local host = new()
    local art = ns.CastArt.New(host)
    art:Inside(host:CreateTexture())
    local mirrored = back == "1"
    art:Way(mirrored and 0 or past, mirrored and past or 0, mirrored)
    art:Lay(wide, tall, tonumber(left), tonumber(right))
    art:Show(school == "fel" and "fire" or school, STOPS[school], tonumber(amount))
    if moments == "rest" then
        art:Rest()
        dump(art, school, 1)
    else
        local now, frames = 0, 60 * tonumber(seconds)
        for moment in moments:gmatch("[%d.]+") do
            local to = math.floor(tonumber(moment) * frames + 0.5)
            while now < to do
                now = now + 1
                art:Step(1 / 60, now / frames)
            end
            dump(art, school, moment)
        end
    end
end
io.write(table.concat(out, "\n"), "\n")
