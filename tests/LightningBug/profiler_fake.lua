-- The game's profiler for Lightning Bug's performance specs, from the documentation of C_AddOnProfiler.
--
--   local Profiler = dofile("tests/LightningBug/profiler_fake.lua")
--   local profiler = Profiler.install(session, { Foo = 0.4, Bar = 1 })   -- recent milliseconds by folder
--
-- profiler.recent, .last, .peak, .slow, .average and .memory are by folder and may hold secrets. .on is the switch,
-- .cost the milliseconds each reading of the clock adds, .calls counts the calls by name. run(seconds) moves the
-- clock a second at a time and runs the tickers that are due.
local Profiler = {}

local METRICS = {
    SessionAverageTime = 0,
    RecentAverageTime = 1,
    EncounterAverageTime = 2,
    LastTime = 3,
    PeakTime = 4,
    CountTimeOver10Ms = 7,
}

function Profiler.install(session, recent)
    local env, world = session.env, session.world
    local p = { recent = recent, last = {}, peak = {}, slow = {}, average = {}, memory = {} }
    p.on, p.cost, p.calls, p.tickers, p.clock = true, 0, {}, {}, 0
    local function count(name)
        p.calls[name] = (p.calls[name] or 0) + 1
    end
    local function names()
        local out = {}
        for name in pairs(p.recent) do
            out[#out + 1] = name
        end
        table.sort(out)
        return out
    end

    env.Enum.AddOnProfilerMetric = METRICS
    env.C_AddOnProfiler = {
        IsEnabled = function()
            return p.on
        end,
        GetAddOnMetric = function(name, metric)
            count("GetAddOnMetric")
            assert(p.recent[name] ~= nil, "fake: the profiler knows no " .. tostring(name))
            local from = {
                [0] = p.average[name] or p.recent[name],
                [1] = p.recent[name],
                [3] = p.last[name] or 0,
                [4] = p.peak[name] or 0,
                [7] = p.slow[name] or 0,
            }
            return from[metric]
        end,
        GetOverallMetric = function()
            return 2
        end,
        GetApplicationMetric = function()
            return 10
        end,
        GetTopKAddOnsForMetric = function(_, most)
            local out = {}
            for i, name in ipairs(names()) do
                if i <= most then
                    out[i] = { addOnName = name, metricValue = p.recent[name] }
                end
            end
            return out
        end,
    }
    env.debugprofilestop = function()
        p.clock = p.clock + p.cost
        return p.clock
    end
    env.UpdateAddOnMemoryUsage = function()
        count("UpdateAddOnMemoryUsage")
    end
    env.GetAddOnMemoryUsage = function(name)
        return p.memory[name] or 0
    end
    env.C_AddOns.GetNumAddOns = function()
        return #names()
    end
    local info, isLoaded = env.C_AddOns.GetAddOnInfo, env.C_AddOns.IsAddOnLoaded
    env.C_AddOns.GetAddOnInfo = function(which)
        if type(which) == "number" then
            return names()[which], "", "", true, nil, "INSECURE"
        end
        return info(which)
    end
    env.C_AddOns.IsAddOnLoaded = function(name)
        if p.recent[name] ~= nil then
            return true, true
        end
        return isLoaded(name)
    end
    env.C_Timer.NewTicker = function(seconds, fn)
        local handle = { seconds = seconds, due = world.now + seconds }
        function handle:Cancel()
            self.cancelled = true
        end
        p.tickers[#p.tickers + 1] = { handle = handle, fn = fn }
        return handle
    end

    --- The seconds of the tickers that run, sorted.
    function p.paces()
        local out = {}
        for _, ticker in ipairs(p.tickers) do
            if not ticker.handle.cancelled then
                out[#out + 1] = ticker.handle.seconds
            end
        end
        table.sort(out)
        return out
    end
    function p.run(seconds)
        for _ = 1, seconds do
            world.now = world.now + 1
            for i = 1, #p.tickers do
                local ticker = p.tickers[i]
                if not ticker.handle.cancelled and ticker.handle.due <= world.now then
                    ticker.handle.due = ticker.handle.due + ticker.handle.seconds
                    ticker.fn(ticker.handle)
                end
            end
        end
    end
    return p
end

return Profiler
