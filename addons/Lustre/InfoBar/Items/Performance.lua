-- An Info Bar item (docs/plan/info-bar.md): frames per second, ping and memory.
--
-- The game has no event for any of them, so it is read once a second while it is on a shown bar. What each AddOn uses
-- is another matter: the game counts all of them again for that, which can be felt. So it is asked only when the
-- tooltip opens, at most every 15 seconds, and never in a fight.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local DEFAULTS = {
    fps = true,
    ping = true,
    pingOf = "world",
    memory = true,
    tipFrames = true,
    tipPing = true,
    tipAddOns = true,
}

local KEPT = 300 -- how many readings are kept, one a second
local LOADING = 5 -- seconds after a loading screen that say nothing about the game
local SCAN_AGAIN, LONGEST = 15, 10 -- seconds between two counts of the AddOns' memory; how many are listed

local samples, at, count = {}, 0, 0 -- a ring of the last readings
local lastSample, quietUntil = 0, 0
local scan -- { rows = { { name, kb } }, total, time } from the last count

local function sample(fps)
    local now = GetTime()
    -- A changed setting reads the item again too: such a reading is not a second.
    if now < quietUntil or now - lastSample < 0.9 then
        return
    end
    lastSample = now
    at = at % KEPT + 1
    samples[at] = fps
    count = math.min(KEPT, count + 1)
end

local function forget()
    samples, at, count, lastSample = {}, 0, 0, 0
end

-- The lowest and the average reading, or nil without one.
local function history()
    if count == 0 then
        return nil
    end
    local least, sum = samples[1], 0
    for i = 1, count do
        least = math.min(least, samples[i])
        sum = sum + samples[i]
    end
    return least, sum / count
end

local function whole(value)
    return string.format("%d", math.floor(value + 0.5))
end

local function megabytes(kb)
    if kb < 1024 then
        return whole(kb) .. " KB"
    elseif kb < 10 * 1024 then
        return string.format("%.1f MB", kb / 1024)
    end
    return whole(kb / 1024) .. " MB"
end

-- What all Lua code holds, the game's own windows included, in KB. It costs nothing to ask.
local function used()
    if type(collectgarbage) ~= "function" then
        return nil
    end
    local ok, kb = ns.Try(collectgarbage, "count")
    return ok and type(kb) == "number" and kb or nil
end

local function fpsColor(fps)
    return fps < 20 and "BAD" or fps < 40 and "WARN" or nil
end

local function pingColor(ms)
    return ms >= 300 and "BAD" or ms >= 150 and "WARN" or nil
end

local function pings()
    local _, _, home, world = GetNetStats()
    return home, world
end

local function countAddOns()
    if InCombatLockdown() or scan and GetTime() - scan.time < SCAN_AGAIN then
        return
    end
    UpdateAddOnMemoryUsage()
    local rows, total = {}, 0
    for i = 1, C_AddOns.GetNumAddOns() do
        local kb = GetAddOnMemoryUsage(i)
        if kb > 0 then
            local name, title = C_AddOns.GetAddOnInfo(i)
            total = total + kb
            rows[#rows + 1] = { name = title ~= "" and title or name, kb = kb, index = i }
        end
    end
    table.sort(rows, function(a, b)
        if a.kb ~= b.kb then
            return a.kb > b.kb
        end
        return a.index < b.index
    end)
    scan = { rows = rows, total = total, time = GetTime() }
end

local function toggle(key, label, desc)
    return { type = "toggle", key = key, label = label, desc = desc, default = DEFAULTS[key] }
end

IB.Register({
    id = "performance",
    name = "Performance",
    icon = "gauge",
    every = 1,
    events = { "LOADING_SCREEN_DISABLED" },
    event = function()
        quietUntil = GetTime() + LOADING
        return false
    end,
    defaults = DEFAULTS,
    stop = forget, -- the readings would have a hole
    options = function(get)
        return {
            toggle("fps", "Frames per second"),
            toggle("ping", "Ping"),
            {
                type = "dropdown",
                key = "pingOf",
                label = "Which ping",
                desc = "World is what you feel in a fight. Home is for chat and the Auction House.",
                values = { world = "World", home = "Home" },
                default = DEFAULTS.pingOf,
                hidden = function()
                    return not get("ping")
                end,
            },
            toggle("memory", "Memory", "What the game's windows and your addons use together."),
            toggle("tipFrames", "Tooltip: frames per second"),
            toggle("tipPing", "Tooltip: both pings"),
            toggle("tipAddOns", "Tooltip: addons that use the most memory"),
        }
    end,
    cells = function(get)
        local cells = {}
        local fps = GetFramerate()
        sample(fps)
        if get("fps") then
            cells[#cells + 1] = { icon = "gauge", label = "FPS", text = whole(fps), color = fpsColor(fps) }
        end
        if get("ping") then
            local home, world = pings()
            local ms = get("pingOf") == "home" and home or world
            cells[#cells + 1] = { icon = "signal", label = "Ping", text = whole(ms) .. " ms", color = pingColor(ms) }
        end
        local kb = get("memory") and used()
        if kb then
            cells[#cells + 1] = { icon = "chip", label = "Memory", text = megabytes(kb) }
        end
        return cells
    end,
    tip = function(tip, get)
        tip:Title("Performance")
        if get("tipFrames") then
            local fps, least, average = GetFramerate(), history()
            tip:Row({ icon = "gauge", left = "Frames per second", right = whole(fps), rightColor = fpsColor(fps) })
            if least then
                tip:Row({ left = "Lowest", right = whole(least), rightColor = fpsColor(least) })
                tip:Row({ left = "Average", right = whole(average), rightColor = fpsColor(average) })
                local minutes = math.ceil(count / 60)
                tip:Text(minutes > 1 and string.format("Over the last %d minutes.", minutes) or "Over the last minute.")
            end
        end
        if get("tipPing") then
            local home, world = pings()
            tip:Head("Ping")
            tip:Row({
                icon = "signal",
                left = "World: fights and movement",
                right = whole(world) .. " ms",
                rightColor = pingColor(world),
            })
            tip:Row({
                icon = "signal",
                left = "Home: chat and Auction House",
                right = whole(home) .. " ms",
                rightColor = pingColor(home),
            })
        end
        if get("tipAddOns") then
            countAddOns()
            tip:Head("Addons that use the most memory")
            if scan then
                local rows = {}
                for i, row in ipairs(scan.rows) do
                    rows[i] = { left = row.name, right = megabytes(row.kb) }
                end
                tip:List(rows, LONGEST)
                tip:Row({ icon = "chip", left = "All addons", right = megabytes(scan.total), color = "TITLE" })
            else
                tip:Text("Counted after the fight, because counting takes a moment.", "OFF")
            end
        end
    end,
})
