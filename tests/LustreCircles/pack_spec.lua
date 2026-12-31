-- The pack Lustre Circles: its files as the game loads them, its list as Lustre's Packs.lua takes it, and its pictures.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Portraits = dofile("tests/stubs/portraits.lua")
local DIR = "addons/LustreCircles/"

local function read(path)
    local file = assert(io.open(path, "rb"), path .. " is missing")
    local text = file:read("*a")
    file:close()
    return text
end

local function toc(field)
    return string.match(read(DIR .. "LustreCircles.toc"), "## " .. field .. ": ([^\r\n]+)")
end

-- The files of the .toc, run in order over one table, with the globals they made.
local function load()
    local ns, made = {}, {}
    local env = setmetatable({}, {
        __index = _G,
        __newindex = function(_, key, value)
            made[key] = value
        end,
    })
    for line in string.gmatch(read(DIR .. "LustreCircles.toc"), "[^\r\n]+") do
        if string.find(line, "%.lua$") and not string.find(line, "^#") then
            local chunk = assert(loadfile(DIR .. string.gsub(line, "\\", "/")))
            setfenv(chunk, env)
            chunk("LustreCircles", ns)
        end
    end
    return ns, made
end

-- Lustre with the pack installed and the given circles saved.
local function start(circles, class)
    local session = Harness.new()
    local env, world = session.env, session.world
    local seen = {}
    env.geterrorhandler = function()
        return function(message)
            seen[#seen + 1] = message
        end
    end
    env.UnitGUID = function()
        return "Player-1-000A"
    end
    local dui = Daylight.install(session, { saved = { Lustre = { circles = circles } } })
    local places = Portraits.install(session, dui)
    places.class = class or places.class
    world.installed.LustreCircles = {
        AllowAddOnTableAccess = toc("AllowAddOnTableAccess"),
        ["X-Lustre-Pack-Api"] = toc("X%-Lustre%-Pack%-Api"),
        onLoad = function()
            return (load())
        end,
    }
    local metadata = env.C_AddOns.GetAddOnMetadata
    env.C_AddOns.GetAddOnMetadata = function(name, field)
        return name == "LustreCircles" and world.installed[name][field] or metadata(name, field)
    end
    local ns = session:load("Lustre")
    dui.fake.login()
    return ns, seen, places, dui
end

describe("Every circle", function()
    -- Slower than this a circle seems to stand still. A layer counts when it is bright at every size; the light behind it
    -- and the shine do not.
    local SLOWEST, BRIGHT = 100, 0.45
    it("is seen to turn, Lustre's own and the pack's, narrow ones too", function()
        local lustre, seen = {}, 0
        assert(loadfile("addons/Lustre/CircleDesigns.lua"))("Lustre", lustre)
        for _, designs in ipairs({ lustre.CircleDesigns, load().designs }) do
            for _, wide in ipairs(designs) do
                for _, design in ipairs({ wide, lustre.NarrowCircle(wide) }) do
                    local fastest = math.huge
                    for _, layer in ipairs(design.layers) do
                        if layer[2] and math.min(layer[4], layer.small or 1) >= BRIGHT then
                            fastest = math.min(fastest, math.abs(design.turn[layer[2]]))
                        end
                    end
                    assert.is_true(fastest <= SLOWEST, design.id .. " takes " .. fastest .. " seconds")
                    seen = seen + 1
                end
            end
        end
        assert.equals(2 * (12 + 17), seen)
    end)
end)

describe("Lustre Circles", function()
    it("loads on demand, after Lustre, and only holds a list", function()
        assert.equals("1", toc("LoadOnDemand"))
        assert.equals("Lustre", toc("Dependencies"))
        assert.equals("1", toc("AllowAddOnTableAccess"))
        assert.equals("circles", toc("X%-Lustre%-Pack"))
        local ns, made = load()
        assert.equals(tostring(ns.api), toc("X%-Lustre%-Pack%-Api"))
        assert.equals("circles", ns.kind)
        assert.equals("Interface\\AddOns\\LustreCircles\\Textures\\", ns.folder)
        assert.equals(ns, made.LustreCirclesPack)
        made.LustreCirclesPack = nil
        assert.is_nil(next(made)) -- no other global
    end)

    it("has the seventeen circles that Lustre names, with the same class, tree and label", function()
        local ns = start({})
        local designs = load().designs
        local have = {}
        for _, design in ipairs(designs) do
            assert.is_nil(have[design.id], "twice: " .. design.id)
            have[design.id] = design
            assert.is_nil(ns.Packs.CircleProblem(design), design.id)
        end
        for _, one in ipairs(ns.Packs.About("circles").designs) do
            local design = assert(have[one.id], one.id .. " is not in the pack")
            assert.equals(one.class .. one.tree .. one.label, design.class .. design.tree .. design.label)
        end
        assert.equals(#ns.Packs.About("circles").designs, #designs)
    end)

    it("has every picture its circles use, and no other", function()
        local lustre = {}
        assert(loadfile("addons/Lustre/CircleDesigns.lua"))("Lustre", lustre)
        local used = {}
        local function use(id, art)
            used[id .. "-" .. art .. ".png"] = true
        end
        for _, design in ipairs(load().designs) do
            use(design.id, design.wedge[1])
            use(design.id, design.spark[1])
            for _, one in ipairs({ design, lustre.NarrowCircle(design) }) do
                for _, layer in ipairs(one.layers) do
                    for _, art in ipairs(layer[1]) do
                        use(one.id, art)
                    end
                    local veil = type(layer.veil) == "table" and layer.veil or layer.veil and design.veil
                    if veil then
                        use(design.id, veil[1])
                    end
                end
            end
        end
        local missing, unused = {}, {}
        for name in pairs(used) do
            local file = io.open(DIR .. "Textures/" .. name, "rb")
            if file then
                file:close()
            else
                missing[#missing + 1] = name
            end
        end
        local list = read("scripts/pinned-textures.json")
        for name, set in string.gmatch(list, '"name": "([^"]+)",%s*"set": "([^"]+)"') do
            if set == "pack-circles" and not used[name .. ".png"] then
                unused[#unused + 1] = name
            end
        end
        table.sort(missing)
        table.sort(unused)
        assert.equals("", table.concat(missing, " "))
        assert.equals("", table.concat(unused, " "))
    end)

    -- Pale lines alone are lost on snow, and dark ones on grass: at 40 pixels a deep shape has to stand under them.
    it("keeps a strong shape under its lines on the smallest portraits", function()
        for _, design in ipairs(load().designs) do
            local strong = 0
            for _, layer in ipairs(design.layers) do
                if layer.over and layer[3] == "glow" and string.find(layer[1][3], "body", 1, true) then
                    strong = math.max(strong, layer.small or layer[4])
                end
            end
            assert.equals(true, strong >= 0.6, design.id .. ": " .. strong)
        end
    end)

    it("is drawn by Lustre, each circle on a portrait of its class, wide, narrow and in two colors", function()
        for _, one in ipairs(load().designs) do
            local name = one.class:sub(1, 1) .. one.class:sub(2):lower()
            local ns, seen, places, dui = start({ [name] = { design = one.id } }, one.class)
            local r = ns.Circles.rings[places.frame("unit", "player")]
            assert.equals(one.id, r.set.design.id)
            assert.is_false(r.set.simple)
            dui.fake.playerSets("Lustre", "circles.width", "narrow")
            assert.equals(one.id .. "-narrow", r.set.design.id)
            dui.fake.playerSets("Lustre", "circles.simple", true)
            assert.is_true(r.set.simple)
            assert.is_nil(ns.circlesError)
            assert.equals(0, #seen, tostring(seen[1]))
        end
    end)
end)
