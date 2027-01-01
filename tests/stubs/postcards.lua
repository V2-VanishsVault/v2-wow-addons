-- The pack Lustre Postcards beside Lustre, with its real files: Postcards.install(session) before Lustre is loaded.
-- Postcards.files() runs them over one table and answers it, with the globals they made.
local Postcards = { DIR = "addons/LustrePostcards/" }

function Postcards.read(path)
    local file = assert(io.open(path, "rb"), path .. " is missing")
    local text = file:read("*a")
    file:close()
    return text
end

function Postcards.toc(field)
    local text = Postcards.read(Postcards.DIR .. "LustrePostcards.toc")
    return string.match(text, "## " .. string.gsub(field, "%-", "%%-") .. ": ([^\r\n]+)")
end

function Postcards.files()
    local ns, made = {}, {}
    local env = setmetatable({}, {
        __index = _G,
        __newindex = function(_, key, value)
            made[key] = value
        end,
    })
    for line in string.gmatch(Postcards.read(Postcards.DIR .. "LustrePostcards.toc"), "[^\r\n]+") do
        if string.find(line, "%.lua$") and not string.find(line, "^#") then
            local chunk = assert(loadfile(Postcards.DIR .. string.gsub(line, "\\", "/")))
            setfenv(chunk, env)
            chunk("LustrePostcards", ns)
        end
    end
    return ns, made
end

--- more = what differs, such as { ["X-Lustre-Pack-Api"] = "2" } or { loadError = "CORRUPT" }.
function Postcards.install(session, more)
    local env, world = session.env, session.world
    local meta = {
        AllowAddOnTableAccess = Postcards.toc("AllowAddOnTableAccess"),
        ["X-Lustre-Pack-Api"] = Postcards.toc("X-Lustre-Pack-Api"),
        onLoad = function()
            return (Postcards.files())
        end,
    }
    for key, value in pairs(more or {}) do
        meta[key] = value
    end
    world.installed.LustrePostcards = meta
    -- The real call answers for an AddOn that is not loaded too.
    local metadata = env.C_AddOns.GetAddOnMetadata
    env.C_AddOns.GetAddOnMetadata = function(name, field)
        if name == "LustrePostcards" then
            return meta[field]
        end
        return metadata(name, field)
    end
end

return Postcards
