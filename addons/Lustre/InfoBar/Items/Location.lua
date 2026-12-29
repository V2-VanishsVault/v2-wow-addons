-- An Info Bar item (docs/plan/info-bar.md): where you are, the levels of the zone, and what its PvP rules are.
--
-- The game has an event for a new zone but none for a step, so the coordinates on the bar are read on a timer, and
-- only while the player wants them there.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local DEFAULTS = {
    place = "both",
    levels = true,
    pvp = true,
    coords = false,
    tipLevels = true,
    tipPvp = true,
    tipCoords = true,
}

-- What the game calls the rules of a zone: our color, and words. %s = the side it belongs to.
local RULES = {
    sanctuary = { { 0.45, 0.78, 0.95 }, "Sanctuary" },
    friendly = { "GOOD", "Friendly", "%s territory" },
    hostile = { "BAD", "Hostile", "%s territory" },
    contested = { "WARN", "Contested" },
    arena = { "BAD", "Free for all" },
    combat = { "BAD", "Combat zone" },
}

local INSTANCES = { party = "Dungeon", raid = "Raid", pvp = "Battleground", arena = "Arena", scenario = "Scenario" }

local function plain(value)
    if not issecretvalue(value) then
        return value
    end
end

-- Zone and subzone; the second is nil where there is none.
local function names()
    local zone, sub = GetZoneText(), GetSubZoneText()
    if zone == "" then
        zone = GetMinimapZoneText()
    end
    return zone, sub ~= "" and sub ~= zone and sub or nil
end

-- The color and the words for the zone's rules, or nil where there are none.
local function rules(long)
    local kind, _, side = C_PvP.GetZonePVPInfo()
    local rule = RULES[kind]
    if not rule then
        return nil
    end
    local words = rule[2]
    if long and rule[3] and side and side ~= "" then
        words = string.format("%s (%s)", words, string.format(rule[3], side))
    end
    return rule[1], words
end

-- The levels a zone is for, or nil when the game does not say.
local function levels()
    local map = C_Map.GetBestMapForUnit("player")
    if not map then
        return nil
    end
    local least, most = C_Map.GetMapLevels(map)
    if type(least) == "number" and type(most) == "number" and least > 0 and most >= least then
        return least, most
    end
end

local function levelWords(least, most)
    return least == most and tostring(least) or string.format("%d-%d", least, most)
end

-- How the zone fits the player: the color, and what to say about it.
local function fit(least, most)
    local own = plain(UnitLevel("player"))
    if not own then
        return nil
    elseif own < least then
        return own < least - 4 and "BAD" or "WARN", "above you"
    elseif own > most then
        return "OFF", "below you"
    end
    return "GOOD", "right for you"
end

-- "42.1, 65.3", or nil where the game gives no position, as in most dungeons.
local function coordinates()
    local map = C_Map.GetBestMapForUnit("player")
    local spot = map and C_Map.GetPlayerMapPosition(map, "player")
    if not spot then
        return nil
    end
    local x, y = spot:GetXY()
    x, y = plain(x), plain(y)
    if x and y and (x > 0 or y > 0) then
        return string.format("%.1f, %.1f", x * 100, y * 100)
    end
end

local function minutes(seconds)
    return string.format("%d:%02d", math.floor(seconds / 60), math.floor(seconds % 60))
end

-- The game's own button above the minimap, which opens the map without our code in it.
local function mapButton()
    local cluster = MinimapCluster
    local button = type(cluster) == "table" and cluster.ZoneTextButton
    return type(button) == "table" and button or nil
end

local function toggle(key, label, desc)
    return { type = "toggle", key = key, label = label, desc = desc, default = DEFAULTS[key] }
end

IB.Register({
    id = "location",
    name = "Location",
    label = "Location",
    icon = "pin",
    events = {
        "ZONE_CHANGED",
        "ZONE_CHANGED_INDOORS",
        "ZONE_CHANGED_NEW_AREA",
        "PLAYER_ENTERING_WORLD",
        "PLAYER_LEVEL_UP",
        "PLAYER_UPDATE_RESTING",
        { "UNIT_FACTION", "player" },
    },
    every = function(get)
        return get("coords") and 0.5 or nil
    end,
    defaults = DEFAULTS,
    options = function()
        return {
            {
                type = "dropdown",
                key = "place",
                label = "Place",
                desc = "Its color shows the PvP rules: green is your side, orange contested, red dangerous.",
                values = { both = "Zone and subzone", zone = "Zone", sub = "Subzone" },
                default = DEFAULTS.place,
            },
            toggle("levels", "Levels of the zone", "Green fits you, orange and red are above you, gray is below."),
            toggle("pvp", "PvP rules in words"),
            toggle("coords", "Coordinates"),
            toggle("tipLevels", "Tooltip: levels"),
            toggle("tipPvp", "Tooltip: PvP"),
            toggle("tipCoords", "Tooltip: coordinates"),
        }
    end,
    cells = function(get)
        local zone, sub = names()
        local color, words = rules()
        local place = get("place")
        local cells = { { text = zone, color = color } }
        if sub and place == "sub" then
            cells[1].text = sub
        elseif sub and place == "both" then
            if IB.Upright("location") then -- too narrow for both in one line
                cells[2] = { text = sub, color = color }
            else
                cells[1].text = zone .. ", " .. sub
            end
        end
        local least, most = levels()
        if get("levels") and least then
            cells[#cells + 1] = { text = levelWords(least, most), color = (fit(least, most)) }
        end
        if get("pvp") and words then
            cells[#cells + 1] = { text = words, color = color }
        end
        local spot = get("coords") and coordinates()
        if spot then
            cells[#cells + 1] = { text = spot }
        end
        return cells
    end,
    tip = function(tip, get)
        local zone, sub = names()
        tip:Title(zone)
        if sub then
            tip:Text(sub, "TEXT")
        end
        local inside, kind = IsInInstance()
        if inside and INSTANCES[kind] then
            tip:Text(INSTANCES[kind])
        end
        local least, most = levels()
        if get("tipLevels") and least then
            local color, words = fit(least, most)
            local right = levelWords(least, most) .. (words and ", " .. words or "")
            tip:Row({ left = "Levels", right = right, rightColor = color })
        end
        local spot = get("tipCoords") and coordinates()
        if spot then
            tip:Row({ left = "Coordinates", right = spot })
        end
        if IsResting() then
            tip:Row({ left = "Resting", right = "You gain rested XP", rightColor = "GOOD" })
        end
        if get("tipPvp") then
            tip:Head("PvP")
            local color, words = rules(true)
            if words then
                tip:Row({ left = "This zone", right = words, rightColor = color })
            end
            if plain(UnitIsPVPFreeForAll("player")) or plain(UnitIsPVP("player")) then
                tip:Row({ left = "You", right = "Can be attacked", rightColor = "BAD" })
                local left = IsPVPTimerRunning() and plain(GetPVPTimer())
                if left and left > 0 then
                    tip:Row({ left = "Ends in", right = minutes(left / 1000) })
                end
            else
                tip:Row({ left = "You", right = "Not flagged", rightColor = "GOOD" })
            end
        end
        if not InCombatLockdown() then
            tip:Click("Click: open the map")
        end
    end,
    secure = function()
        local button = mapButton()
        return button and { type1 = "click", clickbutton1 = button } or nil
    end,
    click = function(button)
        -- Only where the button above is missing. The game refuses to open a window for us in a fight.
        if button == "LeftButton" and not mapButton() and not InCombatLockdown() then
            ToggleWorldMap()
        end
    end,
})
