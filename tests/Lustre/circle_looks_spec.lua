-- The circles as the owner approved them: approved_circles.txt holds every design's data, one field a line. The
-- pictures are pinned by scripts/pinned-textures.json. A line may change only after the owner has said yes to the
-- new look; the failure prints the lines as they are now.
local FILE = "tests/Lustre/approved_circles.txt"

local function text(value)
    if type(value) == "number" then
        return string.format("%.6g", value)
    elseif type(value) ~= "table" then
        return tostring(value)
    end
    local keys, out = {}, {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    table.sort(keys, function(a, b)
        if type(a) ~= type(b) then
            return type(a) == "number"
        end
        return a < b
    end)
    for i, key in ipairs(keys) do -- with its key: a layer that does not turn has a hole at 2
        out[i] = key .. "=" .. text(value[key])
    end
    return "{" .. table.concat(out, " ") .. "}"
end

local function linesOf(design)
    local out = {}
    for key, value in pairs(design) do
        if key == "layers" then
            for i, layer in ipairs(value) do
                out[#out + 1] = design.id .. ".layers." .. i .. " " .. text(layer)
            end
        elseif key ~= "id" and key ~= "tree" then -- tree says whom a circle is for, not how it looks
            out[#out + 1] = design.id .. "." .. key .. " " .. text(value)
        end
    end
    table.sort(out)
    return out
end

describe("Circles: the approved looks", function()
    it("changes nothing the owner approved", function()
        local ns = {}
        assert(loadfile("addons/Lustre/CircleDesigns.lua"))("Lustre", ns)
        local approved, now, problems = {}, {}, {}
        for line in io.lines(FILE) do
            approved[line] = true
        end
        for _, design in ipairs(ns.CircleDesigns) do
            for _, line in ipairs(linesOf(design)) do
                now[line] = true
                if not approved[line] then
                    problems[#problems + 1] = "now:      " .. line
                end
            end
        end
        for line in io.lines(FILE) do
            if not now[line] then
                problems[#problems + 1] = "approved: " .. line
            end
        end
        assert.is_true(
            #problems == 0,
            "The owner approved these circles as drawn. Ask before you change a look, then update "
                .. FILE
                .. ":\n"
                .. table.concat(problems, "\n")
        )
    end)
end)
