-- Characters that never logged in with Lustre (ADR-0140). IB.Ask("characters") answers a new table, { { name, realm,
-- class, money } }. Syndicator's own tables are read, never kept or changed.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local function api()
    local found = type(_G.Syndicator) == "table" and _G.Syndicator.API
    if
        type(found) == "table"
        and type(found.GetAllCharacters) == "function"
        and type(found.GetByCharacterFullName) == "function"
    then
        return found
    end
end

IB.AddHelper("characters", {
    id = "syndicator",
    name = "Syndicator",
    ready = function()
        local found = api()
        -- Until its saved data is there it has nothing to say.
        return found ~= nil and (type(found.IsReady) ~= "function" or found.IsReady() == true)
    end,
    ask = function()
        local found, out = api(), {}
        local names = found.GetAllCharacters()
        for _, full in ipairs(type(names) == "table" and names or {}) do
            local data = found.GetByCharacterFullName(full)
            local who = type(data) == "table" and data.details
            if type(who) == "table" and type(who.character) == "string" and type(data.money) == "number" then
                out[#out + 1] = {
                    name = who.character,
                    realm = type(who.realm) == "string" and who.realm or who.realmNormalized,
                    class = who.className,
                    money = data.money,
                }
            end
        end
        return out
    end,
})
