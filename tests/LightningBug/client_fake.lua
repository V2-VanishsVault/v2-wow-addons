-- What the pages Globals and CVars ask the client, for their specs.
--
--   local Client = dofile("tests/LightningBug/client_fake.lua")
--   local client = Client.install(session)
--
-- client.writers maps a global's name to the folder that wrote it ("" for none); client.add(name, value, folder)
-- makes one. client.cvars is a list of { name, value, default, flags, help }; client.read counts reads by name. A
-- private name raises when its value is read. session.env.debugprofilestop moves client.cost milliseconds a call.
local Client = {}

local PRIVATE = { "account", "realm", "character", "guid", "email", "login", "password", "token", "portal", "bnet" }

function Client.install(session)
    local env = session.env
    local client = { writers = {}, read = {}, cost = 0, clock = 0, frames = 0 }
    function client.add(name, value, folder)
        rawset(env, name, value)
        client.writers[name] = folder
    end
    env.issecurevariable = function(name)
        assert(type(name) == "string", "fake: a name")
        local folder = client.writers[name]
        if folder == nil then
            return true, nil
        end
        return false, folder
    end
    local frame = env.CreateFrame("Frame")
    rawset(frame, 0, newproxy()) -- what every frame of the client has
    client.add("FooFrame", frame, "Foo")
    client.add("SLASH_FOO1", "/foo", "Foo")
    client.add("i", 3, "Foo")
    client.add("Frame", function() end, "Foo")
    client.add("BigHelper", {}, "Foo")
    client.add("BarThing", true, "Bar")

    client.cvars = {
        { "cameraDistance", "2.6", "1.9", {}, "How far the camera goes" },
        { "autoLoot", "1", "1.0", {}, "Loot by itself" },
        { "accountName", "someone", "", {}, "" },
        { "lastCharacterIndex", "3", "0", {}, "" },
        { "realmList", "x", "y", {}, "" },
        { "textLocale", "xxXX", "enUS", { locked = true, secure = true }, "The language" },
    }
    env.Enum.ConsoleCommandType = { Cvar = 0, Command = 1, Macro = 2, Script = 3 }
    env.ConsoleGetAllCommands = function()
        local out = { { command = "reloadui", help = "", commandType = 1 } }
        for _, cvar in ipairs(client.cvars) do
            out[#out + 1] = { command = cvar[1], help = cvar[5], commandType = 0 }
        end
        return out
    end
    env.C_CVar.GetCVarInfo = function(name)
        for _, word in ipairs(PRIVATE) do
            if string.find(string.lower(name), word, 1, true) then
                client.leak = name -- the caller may be in a pcall
            end
        end
        client.read[name] = (client.read[name] or 0) + 1
        for _, cvar in ipairs(client.cvars) do
            if cvar[1] == name then
                assert(cvar[2] ~= "REFUSED", "fake: refused")
                local flags = cvar[4]
                return cvar[2],
                    cvar[3],
                    flags.account == true,
                    flags.character == true,
                    flags.locked == true,
                    flags.secure == true,
                    flags.readOnly == true
            end
        end
        return nil
    end
    for _, name in ipairs({ "SetCVar", "SetCVarBitfield" }) do
        env.C_CVar[name] = function()
            error("fake: Lightning Bug must never change a setting")
        end
    end
    env.debugprofilestop = function()
        client.clock = client.clock + client.cost
        return client.clock
    end
    return client
end

return Client
