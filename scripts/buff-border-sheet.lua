-- For scripts/buff-border-sheet.ts: loads Lustre with the game the specs use, has the real AuraBorders.lua paint buffs
-- and debuffs in every style, and prints what each texture would be on the screen, one line each. So the sheet shows
-- what the AddOn draws, not a second version of it. Only the icons themselves and DaylightUI's own line round them are
-- made here, with the sizes, gaps and corners DaylightUI has at first (read in its settings on 2027-01-01).
--   luajit scripts/buff-border-sheet.lua     (from the root of the repository)
-- One unit is one pixel. Lines: "cell" style, kind, width, size; "tex" left, top, right, bottom (from the upper left of
-- the icon, down), the colors left and right, then for each round corner its name and box. "cap" the same, for the
-- piece that rounds the icon's own corner. All in the order they are drawn; "icon" stands where the icon is.
local Harness = dofile("tests/lib/harness.lua")
local B = dofile("tests/stubs/borders.lua")(Harness, assert)

local COLOR = "color:azure:50"
local SWEEP = "gradient:synthwave-penthouse-view"
local ROUND = 6 -- DaylightUI's corners
local PLAIN = { 0.3, 0.9, 0.42, 1 } -- a category's color
-- Dispel types: Magic, which is the hardest to tell from our color here, Curse and Poison.
local MAGIC, CURSE, POISON = { 0.25, 0.55, 0.95, 1 }, { 0.62, 0.3, 0.9, 1 }, { 0.3, 0.7, 0.25, 1 }
local KINDS = {
    { id = "buff", size = 30, info = { bar = "buffs", helpful = true } },
    { id = "debuff", size = 36, type = MAGIC, info = { bar = "debuffs", helpful = false } },
    { id = "unit buff", size = 20, info = { frame = "buff", helpful = true } },
    { id = "unit debuff", size = 26, type = CURSE, info = { frame = "debuff", helpful = false } },
    { id = "raid buff", size = 14, info = { frame = "tilebuff", helpful = true, tile = true } },
    { id = "raid debuff", size = 12, type = POISON, info = { frame = "gdebuff", helpful = false, tile = true } },
}
local CORNERS = { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3 }

local t = B.boot("daylight", {
    lustre = { borderColor = COLOR, borderFor = {} },
    before = function(dui)
        dui.MEDIA = "Daylight\\"
        dui.Style.Gradient = function(tex, way, r, g, b, a, r2, g2, b2, a2)
            local new = dui.fake.env.CreateColor
            tex:SetGradient(way, new(r, g, b, a), new(r2, g2, b2, a2))
        end
        dui.fake.addScope("Buffs", { settings = { debuff = { spacing = 3 } } })
        dui.fake.addScope("UnitFrames", {
            targetAuras = { debuffs = true, debuffSpacing = 3 },
            raid = { auras = { debuffs = { show = true, spacing = 2 } } },
        })
    end,
})

-- Where a region lies on its button, as left, top, right, bottom; down is more.
local function spot(name, w, h)
    return string.find(name, "LEFT") and 0 or string.find(name, "RIGHT") and w or w / 2,
        string.find(name, "TOP") and 0 or string.find(name, "BOTTOM") and h or h / 2
end
local function boxOf(region, size)
    local xs, ys = {}, {}
    for _, p in ipairs(region._points) do
        local x, y = spot(p[3], size, size)
        x, y = x + (p[4] or 0), y - (p[5] or 0)
        for side, list in pairs({ LEFT = xs, RIGHT = xs, TOP = ys, BOTTOM = ys }) do
            if string.find(p[1], side) then
                list[side] = list == xs and x or y
            end
        end
    end
    local w, h = region._width or 0, region._height or 0
    local l, top = xs.LEFT or xs.RIGHT - w, ys.TOP or ys.BOTTOM - h
    return l, top, xs.RIGHT or l + w, ys.BOTTOM or top + h
end

local out = {}
local function say(...)
    out[#out + 1] = table.concat({ ... }, "\t")
end
local function colors(tex)
    local sweep, flat = tex._gradient, tex._vertex or { 1, 1, 1, 1 }
    local a, b = sweep and sweep[2] or flat, sweep and sweep[3] or flat
    return a[1], a[2], a[3], a[4], b[1], b[2], b[3], b[4]
end

local function draw(style, kind, width)
    local size, info = kind.size, kind.info
    local btn = t.env.CreateFrame("AuraButton", nil, t.env.UIParent)
    btn:SetSize(size, size)
    local theirs, parts = {}, { icon = btn:CreateTexture(nil, "ARTWORK") }
    local color = info.helpful and (info.bar and PLAIN or { 0, 0, 0, 1 }) or kind.type
    local function piece(l, top, r, bottom, corner, radius)
        local tex = btn:CreateTexture(nil, "BACKGROUND", nil, info.helpful and -1 or 1)
        tex:SetVertexColor(unpack(color))
        theirs[#theirs + 1] = { tex = tex, box = { l, top, r, bottom }, round = corner, radius = radius }
        return tex
    end
    local function cap(key, inner)
        local tex = btn:CreateTexture(nil, "ARTWORK", nil, 3)
        tex:SetVertexColor(unpack(color))
        local x = string.find(key, "LEFT") and width or size - width - inner
        local y = string.find(key, "TOP") and width or size - width - inner
        theirs[#theirs + 1] = { tex = tex, box = { x, y, x + inner, y + inner }, cap = key }
        return tex
    end
    -- Its corners are never rounder than 3.4 times the line, nor than half the icon.
    local R = math.min(ROUND, size / 2, 3.4 * width)
    if info.bar then
        local F = math.max(0, R - width)
        btn.edgeShape = { w = size, h = size, T = width, F = F }
        parts.edge = piece(0, 0, size / 2, size, { "TOPLEFT", "BOTTOMLEFT" }, R)
        parts.edgeR = piece(size / 2, 0, size, size, { "TOPRIGHT", "BOTTOMRIGHT" }, R)
        parts.caps = {}
        for _, key in ipairs(F > 0 and CORNERS or {}) do
            parts.caps[key] = cap(key, F)
        end
    elseif info.helpful then
        local F = math.min(math.max(0, R - width), (size - 2 * width) / 4)
        R = width + F
        local shell = t.env.CreateFrame("Frame", nil, btn)
        shell.opts, shell.radius, shell.border, shell.fillet = { borderPx = width }, R, {}, {}
        shell.border.TOP = piece(R, 0, size - R, width)
        shell.border.BOTTOM = piece(R, size - width, size - R, size)
        shell.border.LEFT = piece(0, R, width, size - R)
        shell.border.RIGHT = piece(size - width, R, size, size - R)
        for _, key in ipairs(CORNERS) do
            local x = string.find(key, "LEFT") and 0 or size - R
            local y = string.find(key, "TOP") and 0 or size - R
            shell.border[key] = piece(x, y, x + R, y + R, { key }, R)
            shell.fillet[key] = cap(key, F)
        end
        parts.border = shell
    else -- (the dispel line on a unit frame is square)
        parts.edge = piece(0, 0, size, size)
        parts.border = t.env.CreateFrame("Frame", nil, btn)
        parts.border.opts, parts.border.radius = { borderPx = width, noBorder = true }, R
    end
    t.dui.fake.paint("aura", btn, parts, info)

    local list = {}
    for _, one in ipairs(theirs) do
        list[#list + 1] = one
    end
    local mine = t.ns.AuraBorders.known[btn]
    for _, plate in pairs(mine and mine.plates or {}) do
        list[#list + 1], list[#list + 2] = { tex = plate.left }, { tex = plate.right }
    end
    for _, name in ipairs({ "light", "dark" }) do
        if mine and mine[name] then
            list[#list + 1] = { tex = mine[name] }
        end
    end
    for i, one in ipairs(list) do
        -- (DaylightUI's shell on a unit frame is a frame below the button's own.)
        local layer, sub = one.tex:GetDrawLayer()
        one.i, one.at = i, LAYER[layer] * 100 + (sub or 0) - (parts.border and info.helpful and one.round and 50 or 0)
    end
    table.sort(list, function(a, b)
        return a.at < b.at or a.at == b.at and a.i < b.i
    end)
    say("cell", style, kind.id, width, size)
    local icon = false
    for _, one in ipairs(list) do
        if one.at > 200 and not icon then
            say("icon")
            icon = true
        end
        if one.tex:IsShown() then
            local row = { one.cap and "cap" or "tex" }
            local function add(...)
                for _, value in ipairs({ ... }) do
                    row[#row + 1] = value
                end
            end
            if one.box then
                add(unpack(one.box))
            else
                add(boxOf(one.tex, size))
            end
            add(colors(one.tex))
            if one.cap then
                add(one.cap, unpack(one.box))
            end
            for _, key in ipairs(one.round or {}) do
                local r = one.radius
                local x = string.find(key, "LEFT") and 0 or size - r
                local y = string.find(key, "TOP") and 0 or size - r
                add(key, x, y, x + r, y + r)
            end
            for _, mask in ipairs(one.tex._masks or {}) do
                add(mask._points[1][1], boxOf(mask, size))
            end
            say(unpack(row))
        end
    end
    if not icon then
        say("icon")
    end
end

local looks = { { "daylight", "DaylightUI", COLOR } }
for _, style in ipairs(t.ns.Borders.STYLES) do
    looks[#looks + 1] = { style.id, style.label, COLOR }
end
looks[#looks + 1] = { "bezel", "Bezel, gradient", SWEEP }
looks[#looks + 1] = { "neon", "Neon, gradient", SWEEP }
for _, width in ipairs({ 2, 1, 4 }) do
    for _, look in ipairs(looks) do
        t.ns.Set("borderFor.buff.color", look[3])
        t.ns.Set("borderFor.buff.style", look[1])
        for _, kind in ipairs(KINDS) do
            draw(look[2], kind, width)
        end
    end
end
assert(t.ns.auraBordersError == nil, t.ns.auraBordersError)
io.write(table.concat(out, "\n"), "\n")
