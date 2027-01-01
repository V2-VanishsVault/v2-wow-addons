-- For scripts/presets-example-sheet.ts: loads Lustre with the DaylightUI the specs use, has the real
-- Presets/Picture.lua draw the example of the Presets page, and prints each texture it made, one line each. So the
-- sheet shows what the AddOn draws, not a second version of it.
--   luajit scripts/presets-example-sheet.lua     (from the root of the repository)
-- One unit is one pixel. Lines: "cell" words, width, height; "tex" file, blend mode, then for each corner (upper left,
-- lower left, upper right, lower right) x, y (down), u, v, then the direction of the gradient and its two colors, each
-- red, green, blue, alpha; "mask" the same as far as the corners, for the "tex" before it; "model" the box of a figure
-- and the box it is cut to, each left, top, right, bottom. In the order they are drawn.
local Harness = dofile("tests/lib/harness.lua")
local P = dofile("tests/stubs/presets.lua")
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3, HIGHLIGHT = 4 }

local function spot(name, l, t, r, b)
    return name:find("LEFT") and l or name:find("RIGHT") and r or (l + r) / 2,
        name:find("TOP") and t or name:find("BOTTOM") and b or (t + b) / 2
end
-- Left, top, right and bottom of a region in the picture, and its scale.
local function boxOf(region, root)
    if region == root then
        return 0, 0, root:GetWidth(), root:GetHeight(), 1
    end
    local parent = region:GetParent()
    if not parent then
        return nil
    end
    local _, _, _, _, scale = boxOf(parent, root)
    if not scale then
        return nil
    end
    scale = scale * (region.GetScale and region:GetScale() or 1)
    local at = {}
    for _, p in ipairs(region._points or {}) do
        local l, t, r, b = boxOf(p[2] or parent, root)
        if not l or p[1] == "ALL" then
            return l, t, r, b, scale
        end
        local x, y = spot(p[3] or p[1], l, t, r, b)
        at[p[1]:find("LEFT") and "l" or p[1]:find("RIGHT") and "r" or "x"] = x + (p[4] or 0) * scale
        at[p[1]:find("TOP") and "t" or p[1]:find("BOTTOM") and "b" or "y"] = y - (p[5] or 0) * scale
    end
    if next(at) == nil then
        return nil
    end
    local w, h = region:GetWidth() * scale, region:GetHeight() * scale
    local l, t = at.l or at.r and at.r - w or at.x - w / 2, at.t or at.b and at.b - h or at.y - h / 2
    return l, t, at.r or l + w, at.b or t + h, scale
end

local function alphaOf(region, root)
    local alpha = 1
    while region and region ~= root do
        alpha, region = alpha * region:GetAlpha(), region:GetParent()
    end
    return alpha
end

-- The file, the mode and the corners, as the lines have them.
local function corners(tex, root)
    local l, top, r, b, scale = boxOf(tex, root)
    local u = tex._texCoord or { 0, 1, 0, 1 }
    u = #u == 8 and u or { u[1], u[3], u[1], u[4], u[2], u[3], u[2], u[4] }
    local file = tex:GetTexture() and tostring(tex:GetTexture()):match("Textures\\(.+)$")
    local line = { file and file:gsub("\\", "/") or tex:GetTexture() or "solid", tex:GetBlendMode() }
    local turn, cx, cy = tex:GetRotation(), (l + r) / 2, (top + b) / 2
    for i, c in ipairs({ { l, top }, { l, b }, { r, top }, { r, b } }) do
        local x, y = tex:GetVertexOffset(i)
        x, y = c[1] + x * scale - cx, c[2] - y * scale - cy
        line[#line + 1] = cx + x * math.cos(turn) + y * math.sin(turn)
        line[#line + 1] = cy - x * math.sin(turn) + y * math.cos(turn)
        line[#line + 1], line[#line + 2] = u[2 * i - 1], u[2 * i]
    end
    return table.concat(line, "\t")
end

local made -- every texture and model since the picture was begun
local function boot(opts)
    local function before(dui, session)
        local env = session.env
        local create = env.CreateFrame
        env.CreateFrame = function(kind, ...)
            local frame = create(kind, ...)
            if kind == "PlayerModel" and made then
                made[#made + 1] = frame
            end
            -- As the client does: a new frame is one above its parent, and takes its children along.
            local parent = frame:GetParent()
            frame._level = parent and parent:GetFrameLevel() + 1 or 0
            local function raise(one, by)
                one._level = math.max(0, one._level + by)
                for _, child in ipairs(one._children or {}) do
                    if child._level then
                        raise(child, by)
                    end
                end
            end
            frame.SetFrameLevel = function(self, level)
                raise(self, level - self._level)
            end
            local texture = frame.CreateTexture
            frame.CreateTexture = function(...)
                local tex = texture(...)
                if made then
                    made[#made + 1] = tex
                end
                return tex
            end
            return frame
        end
        env.SetPortraitTexture = function(tex)
            tex:SetTexture("portrait")
        end
        dui.fake.modules.UnitFrames.ns = {
            UF = {
                RING_COLOR = { 0.4, 0.62, 0.85 },
                SetModel = function(model, unit)
                    return model:SetUnit(unit)
                end,
                FollowModels = function() end,
            },
        }
    end
    opts.before = before
    local t = P.boot(Harness, opts)
    function t.ns.DUI.Style.Gradient(tex, way, r1, g1, b1, a1, r2, g2, b2, a2)
        local color = t.env.CreateColor
        tex:SetGradient(way, color(r1, g1, b1, a1), color(r2, g2, b2, a2))
    end
    return t
end

local function dump(words, t, look)
    made = {}
    local picture = t.ns.PresetPicture.New(t.env.UIParent)
    picture.Set(look)
    local list = made
    made = nil
    for _, field in ipairs({ "bordersError", "ringsError", "circlesError", "popError", "ornamentsError" }) do
        assert(not t.ns[field], t.ns[field])
    end
    print(table.concat({ "cell", words, picture:GetWidth(), picture:GetHeight() }, "\t"))
    local order = {}
    for i, one in ipairs(list) do
        local model = one._camera ~= nil
        if one:IsVisible() and boxOf(one, picture) and (model or alphaOf(one, picture) > 0) then
            local layer, sub = "ARTWORK", 0
            if not model then
                layer, sub = one:GetDrawLayer()
            end
            local level = (model and one or one:GetParent()):GetFrameLevel()
            order[#order + 1] = {
                one = one,
                model = model,
                rank = level * 1e6 + (model and 0 or LAYER[layer] * 1e5 + (sub + 8) * 1e3) + i,
            }
        end
    end
    table.sort(order, function(a, b)
        return a.rank < b.rank
    end)
    for _, entry in ipairs(order) do
        local one = entry.one
        if entry.model then
            local l, top, r, b = boxOf(one, picture)
            local cl, ct, cr, cb = boxOf(one:GetParent(), picture)
            print(table.concat({ "model", l, top, r, b, cl, ct, cr, cb }, "\t"))
        else
            local sweep, flat = one._gradient, one._color or one._vertex or { 1, 1, 1, 1 }
            local line = { "tex", corners(one, picture), sweep and sweep[1] or "HORIZONTAL" }
            local alpha = alphaOf(one, picture)
            for _, c in ipairs({ sweep and sweep[2] or flat, sweep and sweep[3] or flat }) do
                for i = 1, 4 do
                    line[#line + 1] = (c[i] or 1) * (i == 4 and alpha or 1)
                end
            end
            print(table.concat(line, "\t"))
            for _, mask in ipairs(one._masks or {}) do
                -- (Beyond its picture a mask hides all, or goes on as it is at its edge.)
                local black = mask._wrap and tostring(mask._wrap[1]):find("BLACK")
                print("mask\t" .. corners(mask, picture) .. "\t" .. (black and "clear" or "edge"))
            end
        end
    end
end

local function stops(...)
    local out = { count = select("#", ...) }
    for i, color in ipairs({ ... }) do
        out["c" .. i] = color
    end
    return out
end
local function custom(colors)
    return { mode = "customGradient", stops = colors }
end

-- The player's frame: DaylightUI's sizes, a 3D portrait set into the frame, and all looks of a portrait together.
local function units(more)
    local out = {
        colors = {
            health = "classGradient",
            healthGradient = stops({ 0.1, 0.2, 0.3 }, { 0.4, 0.5, 0.6 }),
            power = "type",
            powerGradient = stops({ 0.1, 0.2, 0.3 }, { 0.4, 0.5, 0.6 }),
        },
        casts = { fill = "pair", customGradient = stops({ 0.1, 0.2, 0.3 }, { 0.4, 0.5, 0.6 }) },
        targetCasts = { customGradient = stops({ 0.1, 0.2, 0.3 }, { 0.4, 0.5, 0.6 }) },
        player = {
            width = 187,
            height = 43,
            powerHeight = 11,
            portrait = "3d",
            portraitLook = "socket",
            portraitRingWidth = "normal",
            portraitScale = 1,
            slant = true,
            colorHealth = "global",
            colorPower = "global",
            media = { health = "general", power = "general" },
        },
        playerCastbar = { width = 285, height = 27, slant = true, media = { bar = "general" } },
    }
    for key, value in pairs(more or {}) do
        out.player[key] = value
    end
    return out
end

local function first(t, list, id)
    for _, one in ipairs(t.ns[list].STYLES) do
        if one.id == id then
            return one
        end
    end
end

-- A look like the one that was compared with the real frame.
local STEEL = {
    ["general:shellStyle"] = "Lustre:metal",
    borderMetal = "radial-polished-steel",
    ["general:barTexture"] = "lsm:Lustre Flat",
    ["UnitFrames:player.media.health"] = "lsm:Lustre Ember",
    ["UnitFrames:player.media.power"] = "lsm:Lustre Storm",
    ["UnitFrames:playerCastbar.media.bar"] = "general",
    ["place:UnitFrames:colors.health"] = custom({ { 0.75, 0.16, 0.1 }, { 0.95, 0.6, 0.1 }, { 0.3, 0.75, 0.25 } }),
    ["place:UnitFrames:colors.power"] = custom({ { 0.5, 0.25, 0.75 }, { 0.75, 0.45, 0.95 } }),
    ["place:UnitFrames:casts.fill"] = custom({ { 0.2, 0.5, 0.85 }, { 0.45, 0.8, 1 } }),
    circle = "astral",
    circleGradient = "circle:ice",
    portraitPop = "50",
}
local function steel(more)
    local set = {}
    for key, value in pairs(STEEL) do
        set[key] = value
    end
    for key, value in pairs(more or {}) do
        set[key] = value
    end
    return { id = "own:1", name = "Steel", line = "", own = true, set = set }
end

local all = boot({ units = units(), lustre = { stackLooks = true } })
assert(first(all, "Circles", "astral"))
-- With the narrow circles of the Portraits page.
local narrow = boot({ units = units(), lustre = { stackLooks = true, circles = { width = "narrow" } } })
dump("Steel, ember and lightning", narrow, steel())
dump(
    "A 3D look for each bar, a ring, neon",
    all,
    steel({
        ["general:shellStyle"] = "Lustre:neon",
        borderColor = "color:azure:50",
        ring = "rope",
        ringColor = "color:gold:50",
        circle = "none",
        ["finishFor.health"] = "tube",
        ["finishFor.power"] = "glass",
        ["finishFor.cast"] = "ingot",
    })
)
for _, id in ipairs({ "forge", "frost", "arcana", "grove", "plain" }) do
    local look = assert(all.ns.Presets.Find(id))
    dump(look.name, all, look)
end
local face = boot({ units = units({ portrait = "2d", slantUnder = true }), lustre = { stackLooks = true } })
dump(
    "The flat face, the other slant",
    face,
    steel({ ["general:shellStyle"] = "Lustre:bezel", borderColor = "color:gold:50" })
)
local shaped = boot({ units = units(), lustre = { stackLooks = true, shapes = { player = { right = "spear" } } } })
dump("An end of the Shapes page", shaped, steel())
local glass = boot({ units = units({ portraitRingWidth = "thin", height = 60, width = 260 }) })
dump(
    "Glass, on a large frame",
    glass,
    steel({ ["general:shellStyle"] = "Lustre:glass", borderColor = "color:azure:50" })
)
local none = boot({ units = units({ portrait = "none" }) })
dump("No portrait, DaylightUI's border", none, steel({ ["general:shellStyle"] = "daylight" }))
