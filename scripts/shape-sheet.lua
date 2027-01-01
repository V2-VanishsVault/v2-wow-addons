-- For scripts/shape-sheet.ts and shape-textures.test.ts: runs the real addons/Lustre/Shapes/Profiles.lua and prints its
-- numbers, one line each, so that no number stands there twice.
--   luajit scripts/shape-sheet.lua                 the ends: id, name, and their drawing at the left and at the right;
--                                                  then the drawings: id, depth, and At in 1/64 of the height
--   luajit scripts/shape-sheet.lua H,T,S,depth...  for each end on a frame H high, a border of T and a shadow of S: its
--                                                  cut, then every mask and the shadow: what, side, picture, box
local ns = { me = true }
assert(loadfile("addons/Lustre/Shapes/Profiles.lua"))("Lustre", ns)
local P = ns.ShapeProfiles

local function out(...)
    local t = { ... }
    for i, v in ipairs(t) do
        t[i] = type(v) == "number" and string.format("%.6f", v) or v
    end
    print(table.concat(t, "\t"))
end

if #arg == 0 then
    local drawings, seen = {}, { flat = true }
    for _, shape in ipairs(P.LIST) do
        out("choice", shape.id, shape.name, P.Inward(shape.id, "left"), P.Inward(shape.id, "right"))
        for _, side in ipairs({ "right", "left" }) do
            local id = P.Inward(shape.id, side)
            if not seen[id] then
                seen[id] = true
                drawings[#drawings + 1] = { id, shape.depth }
            end
        end
    end
    for _, drawing in ipairs(drawings) do
        local at = {}
        for i = 0, 64 do
            at[#at + 1] = P.At(drawing[1], i / 64)
        end
        out("drawing", drawing[1], drawing[2], unpack(at))
    end
end
for _, case in ipairs(arg) do
    local H, T, S, depth = case:match("^([%d.]+),([%d.]+),([%d.]+),([%d.]+)$")
    H, T, S, depth = tonumber(H), tonumber(T), tonumber(S), tonumber(depth)
    -- The lines as DaylightUI has them (Style.LayoutSlant), in pixels; a stop lies one pixel deeper.
    local lines = { { "outer", 0 }, { "band", 1 }, { "line", T - 1 }, { "inner", T } }
    for _, shape in ipairs(P.LIST) do
        local cut = P.Cut(shape.id, H, depth)
        out("end", shape.id, shape.name, cut)
        for _, side in ipairs(shape.id == "flat" and {} or { "left", "right" }) do
            local id = P.Inward(shape.id, side)
            for _, line in ipairs(lines) do
                for _, stop in ipairs({ false, true }) do
                    local near, top, bottom, width = P.Mask(id, stop, H, cut, line[2] + (stop and 1 or 0))
                    local what = (stop and "stop-" or "keep-") .. line[1]
                    out("mask", what, side, P.Picture(id, stop, side, width), near, top, bottom, width)
                end
            end
            if S > 0 then
                out("mask", "shadow", side, P.Shadow(id, H, cut, S))
            end
        end
    end
end
