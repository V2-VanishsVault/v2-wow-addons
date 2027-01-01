-- An Info Bar item (docs/plan/info-bar.md): Hearthstone. The inn, and the time until it can be used again. A click uses
-- it, through DaylightUI's secure button, which is not there in a fight.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local ID = 6948
local SHORT = 3 -- seconds: less is the pause after any spell, not the Hearthstone's own

local function clean(value)
    return not issecretvalue(value) and value or nil
end

local ends, length = 0, 0 -- as read last

-- Seconds until it is ready, 0 when it is. While the game hides the answer, the last one keeps running.
local function left()
    local now = GetTime()
    local start, duration = C_Container.GetItemCooldown(ID)
    if not issecretvalue(start) and not issecretvalue(duration) then
        if type(start) == "number" and type(duration) == "number" and start > 0 and duration > SHORT then
            ends, length = start + duration, duration
        elseif type(start) == "number" then
            if (type(duration) ~= "number" or duration == 0) or ends <= now then
                ends = 0
            end
        end
    end
    return math.max(0, ends - now)
end

local function words(seconds)
    if seconds > 90 then
        return math.ceil(seconds / 60) .. " min"
    end
    return math.ceil(seconds) .. " s"
end

local function inn()
    local place = type(GetBindLocation) == "function" and clean(GetBindLocation()) or nil
    return type(place) == "string" and place ~= "" and place or nil
end

local function has()
    return (clean(C_Item.GetItemCount(ID)) or 0) > 0
end

IB.Register({
    id = "hearthstone",
    name = "Hearthstone",
    label = "Inn",
    icon = "hearthstone",
    events = {
        "HEARTHSTONE_BOUND",
        "BAG_UPDATE_COOLDOWN",
        "SPELL_UPDATE_COOLDOWN",
        "BAG_UPDATE_DELAYED",
        "PLAYER_ENTERING_WORLD",
    },
    event = function(event)
        if event == "SPELL_UPDATE_COOLDOWN" then -- after every spell, and seldom about this
            local before = ends
            left()
            return ends ~= before
        end
    end,
    -- Only while it cools down, and each second only at the end of it.
    every = function()
        local seconds = left()
        if seconds > 0 then
            return seconds > 100 and 10 or 1
        end
    end,
    defaults = { inn = true, time = true },
    options = function()
        return {
            { type = "toggle", key = "inn", label = "Inn", desc = "Shows where it takes you." },
            { type = "toggle", key = "time", label = "Time", desc = "Shows how long until you can use it again." },
        }
    end,
    available = function()
        return type(C_Container) == "table" and type(C_Item) == "table"
    end,
    cells = function(get)
        local seconds, cells = left(), {}
        local missing = not has()
        if get("inn") then
            cells[1] = { text = inn() or "No inn", dim = missing or not inn() }
        end
        if get("time") and not missing and (seconds > 0 or not cells[1]) then
            local text = seconds > 0 and words(seconds) or "Ready"
            cells[#cells + 1] = { text = text, color = seconds > 0 and "LABEL" or "GOOD" }
        end
        return cells[1] and cells or { { text = missing and "None" or "", dim = missing } }
    end,
    tip = function(tip)
        local seconds, place = left(), inn()
        tip:Title("Hearthstone", place)
        if not has() then
            tip:Text("You have none with you. An innkeeper gives you a new one.", "WARN")
            return
        elseif not place then
            tip:Text("It has no home yet. Ask an innkeeper.")
        end
        if seconds > 0 then
            tip:Bar(length - seconds, length, "Ready in " .. words(seconds))
            tip:Row({ left = "Ready at", right = date("%H:%M", time() + math.ceil(seconds)) })
        else
            tip:Text("Ready.", "GOOD")
            if InCombatLockdown() then
                tip:Text("It cannot be used from here in a fight.", "OFF")
            else
                tip:Click("Click: go to " .. (place or "your inn"))
            end
        end
    end,
    -- "item:" matters: a bare number would mean what is worn in that place.
    secure = function()
        return has() and { type1 = "item", item1 = "item:" .. ID } or nil
    end,
})
