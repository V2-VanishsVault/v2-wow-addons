-- For scripts/shape-border-sheet.ts: loads Lustre with the game the specs use, has the real Borders.lua lay a style on
-- a frame with an end of the Shapes page on both sides, and prints each texture it made, one line each: so the sheet
-- shows what the AddOn draws, not a second version of it.
--   luajit scripts/shape-border-sheet.lua W,H,T,style,face,end...     (from the root of the repository)
-- face: a face of Brushed metal, or "none". One unit is one pixel. Lines: "cell" end, then the band's color; "tex"
-- file, blend mode, then for each corner (upper left, lower left, upper right, lower right) x, y (down), u, v, then the
-- colors left and right, each red, green, blue, alpha. In the order they are drawn.
local Harness = dofile("tests/lib/harness.lua")
local B = dofile("tests/stubs/borders.lua")(Harness, assert)
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }

local size, ends = arg[1], { select(2, unpack(arg)) }
local W, H, T, id, face = size:match("^(%d+),(%d+),(%d+),(%w+),([%w:-]+)$")
W, H, T = tonumber(W), tonumber(H), tonumber(T)

local function spot(name, l, t, r, b)
    return name:find("LEFT") and l or name:find("RIGHT") and r or (l + r) / 2,
        name:find("TOP") and t or name:find("BOTTOM") and b or (t + b) / 2
end
local function boxOf(region, root)
    if region == root then
        return 0, 0, W, H
    end
    local at = {}
    for _, p in ipairs(region._points or {}) do
        local l, t, r, b = boxOf(p[2] or region:GetParent(), root)
        if not l or p[1] == "ALL" then
            return l, t, r, b
        end
        local x, y = spot(p[3] or p[1], l, t, r, b)
        at[p[1]:find("LEFT") and "l" or p[1]:find("RIGHT") and "r" or "x"] = x + (p[4] or 0)
        at[p[1]:find("TOP") and "t" or p[1]:find("BOTTOM") and "b" or "y"] = y - (p[5] or 0)
    end
    if next(at) == nil then
        return nil
    end
    local w, h = region:GetWidth(), region:GetHeight()
    local l, t = at.l or at.r and at.r - w or at.x - w / 2, at.t or at.b and at.b - h or at.y - h / 2
    return l, t, at.r or l + w, at.b or t + h
end

for _, name in ipairs(ends) do
    local t = B.boot("daylight", { lustre = { borderColor = "color:azure:50", borderMetal = face } })
    local P = t.ns.ShapeProfiles
    local cut = P.Cut(name, H)
    function t.Style.GetSlant()
        return cut > 0 and { side = "both", cut = cut } or nil
    end
    function t.ns.Shapes.EndAt(_, side)
        local drawing = P.Inward(name, side)
        if cut > 0 then
            return { shape = drawing, cut = cut, top = cut * P.At(drawing, 0), bottom = cut * P.At(drawing, 1) }
        end
    end
    t.pick("Lustre:" .. id)
    local s = t.shell()
    s:SetSize(W, H)
    s.layer:SetAllPoints(s)
    local made = B.record(t, s, s.layer)
    t.layout(s, { borderPx = T, w = W, h = H })
    made.stop()
    assert(not t.ns.bordersError, t.ns.bordersError)
    local rest = select(2, t.Style.RestColors(s))
    print(table.concat({ "cell", name, rest[1], rest[2], rest[3] }, "\t"))
    local order = {}
    for i, tex in ipairs(made) do
        local l, top, r, b = boxOf(tex, s)
        if tex:IsVisible() and tex:GetAlpha() > 0 and l and tostring(tex:GetTexture()):find("Lustre", 1, true) then
            local layer, sub = tex:GetDrawLayer()
            order[#order + 1] = {
                tex = tex,
                box = { l, top, r, b },
                rank = tex:GetParent():GetFrameLevel() * 1e6 + LAYER[layer] * 1e5 + (sub + 8) * 1e3 + i,
            }
        end
    end
    table.sort(order, function(a, b)
        return a.rank < b.rank
    end)
    for _, one in ipairs(order) do
        local tex, l, top, r, b = one.tex, unpack(one.box)
        local u = tex._texCoord or { 0, 1, 0, 1 }
        u = #u == 8 and u or { u[1], u[3], u[1], u[4], u[2], u[3], u[2], u[4] }
        local line = { "tex", tex:GetTexture():match("Textures\\(.+)$"):gsub("\\", "/"), tex:GetBlendMode() }
        for i, c in ipairs({ { l, top }, { l, b }, { r, top }, { r, b } }) do
            local x, y = tex:GetVertexOffset(i)
            for _, v in ipairs({ c[1] + x, c[2] - y, u[2 * i - 1], u[2 * i] }) do
                line[#line + 1] = v
            end
        end
        local sweep, flat = tex._gradient, tex._vertex or { 1, 1, 1, 1 }
        for _, c in ipairs({ sweep and sweep[2] or flat, sweep and sweep[3] or flat }) do
            for i = 1, 4 do
                line[#line + 1] = (c[i] or 1) * (i == 4 and tex:GetAlpha() or 1)
            end
        end
        print(table.concat(line, "\t"))
    end
end
