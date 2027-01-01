-- An Info Bar item (docs/plan/info-bar.md): how the group shares loot. The leader changes it with a click.
local _, ns = ...
if not ns.me then
    return
end

local IB, API = ns.InfoBar, ns.API

-- Enum.LootMethod.
local ANYONE, TURNS, MASTER, GROUP, NEED, PERSONAL = 0, 1, 2, 3, 4, 5

-- A short name for the bar, and what it means.
local METHODS = {
    [ANYONE] = { "Free for all", "Anyone may loot any body." },
    [TURNS] = { "Round robin", "Players take turns looting bodies." },
    [MASTER] = { "Master looter", "One player gives out the good items." },
    [GROUP] = { "Group loot", "Players take turns, and everyone rolls for the good items." },
    [NEED] = {
        "Need before greed",
        "Everyone rolls for the good items. Only who can use one may roll need.",
    },
    [PERSONAL] = { "Personal loot", "Each player gets loot of their own." },
}

-- The least quality that is rolled for or given out. The game's calls for it are in no docs, so they are checked.
local QUALITIES = { [2] = "Uncommon", [3] = "Rare", [4] = "Epic" }
local QUALITY_KEYS = { "2", "3", "4" }

local function plain(value)
    if not issecretvalue(value) then
        return value
    end
end

local function call(fn)
    return type(fn) == "function" and plain(fn()) or nil
end

local function method()
    if not IsInGroup() then
        return nil
    end
    local now, party, raid = C_PartyInfo.GetLootMethod()
    return plain(now), plain(party), plain(raid)
end

-- The master looter's name. It may be secret: only shown, never joined.
local function masterName(party, raid)
    local unit
    if raid and raid > 0 then
        unit = "raid" .. raid
    elseif party then
        unit = party == 0 and "player" or "party" .. party
    end
    if unit then
        return (UnitName(unit))
    end
end

local function qualityColor(quality)
    local colors = ITEM_QUALITY_COLORS
    local c = type(colors) == "table" and colors[quality]
    return c and { c.r, c.g, c.b } or nil
end

local function leads()
    return IsInGroup() and plain(UnitIsGroupLeader("player")) == true
end

local function refused()
    ns.Say("The game did not take the new loot rule. Try again after the fight.")
end

local function methodMenu(frame)
    local keys, words = {}, {}
    for _, one in ipairs(C_PartyInfo.GetAvailableLootMethods() or {}) do
        if METHODS[one] then
            local key = tostring(one)
            keys[#keys + 1], words[key] = key, METHODS[one][1]
        end
    end
    if not keys[1] then
        return
    end
    IB.Tip.Hide(frame) -- it would lie over the menu
    API.Menu(frame, keys, words, tostring(method()), function(key)
        local pick = tonumber(key)
        -- A master looter has to be someone: the leader, until they name another in the game's own menu.
        local ok
        if pick == MASTER then
            ok = C_PartyInfo.SetLootMethod(pick, plain((UnitName("player"))))
        else
            ok = C_PartyInfo.SetLootMethod(pick)
        end
        if plain(ok) ~= true then
            refused()
        end
        IB.Refresh("loot")
    end, 180)
end

local function qualityMenu(frame)
    if type(SetLootThreshold) ~= "function" then
        return
    end
    local words = {}
    for quality, name in pairs(QUALITIES) do
        words[tostring(quality)] = name
    end
    IB.Tip.Hide(frame)
    API.Menu(frame, QUALITY_KEYS, words, tostring(call(GetLootThreshold)), function(key)
        SetLootThreshold(tonumber(key))
    end, 180)
end

IB.Register({
    id = "loot",
    name = "Party loot",
    label = "Loot",
    icon = "die",
    events = {
        "PARTY_LOOT_METHOD_CHANGED",
        "GROUP_ROSTER_UPDATE",
        "PARTY_LEADER_CHANGED",
        "PLAYER_ENTERING_WORLD",
    },
    defaults = { alone = true },
    options = function()
        return {
            {
                type = "toggle",
                key = "alone",
                label = "Show without a group",
                desc = "Off: it is on the bar only while you are in a group.",
                default = true,
            },
        }
    end,
    cells = function(get)
        local now = METHODS[method()]
        if now then
            return { { text = now[1] } }
        elseif get("alone") then
            return { { text = "No group", dim = true } }
        end
    end,
    tip = function(tip)
        local now, party, raid = method()
        local words = METHODS[now]
        if not words then
            tip:Title("Party loot")
            tip:Text("The loot rule of your group shows here once you are in one.")
            return
        end
        tip:Title("Party loot", words[1])
        tip:Text(words[2])
        if now == MASTER then
            tip:Row({ left = "Master looter", right = masterName(party, raid) })
        end
        local quality = now ~= PERSONAL and call(GetLootThreshold)
        if QUALITIES[quality] then
            tip:Row({
                left = "Good items start at",
                right = QUALITIES[quality],
                rightColor = qualityColor(quality),
            })
        end
        if now ~= PERSONAL and call(GetOptOutOfLoot) == true then
            tip:Text("You pass on all loot. The menu of your own portrait turns that off.", "WARN")
        end
        if leads() then
            tip:Click("Click: change the rule")
            if QUALITIES[quality] then
                tip:Click("Right-click: change which items count as good")
            end
        end
    end,
    click = function(button, frame)
        if not leads() then
            return
        elseif button == "LeftButton" then
            methodMenu(frame)
        elseif method() ~= PERSONAL then
            qualityMenu(frame)
        end
    end,
})
