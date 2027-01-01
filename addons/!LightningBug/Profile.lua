-- Records what each AddOn costs, from the game's own profiler (C_AddOnProfiler). It is always on in Forever and
-- counts by itself; the game keeps no history, so a graph starts when we start to record. No scriptProfile: that
-- slows the whole interface. PagePerformance.lua is the page, Graph.lua draws.
--
-- The setting `perf`: "window" records while the Performance page is open, "always" in every moment, a fight too,
-- "off" never. With "window" and the page closed nothing runs: no ticker, no event but the login's.
--
-- A sample takes the recent average of every loaded AddOn (at most 150, the most expensive first): each second
-- while the page is open, else every 5 seconds. Two samples in a row over 2 ms, and it goes to one in 10 seconds
-- for the rest of the session. On the owner's computer 91 AddOns took 0.02 ms (research 43).
--
-- Rings: for each AddOn one table of 360 places, a place being 5 seconds, written in place, and one with the
-- times. Samples of the same 5 seconds are joined, the largest counts. The AddOns on the graph have a second ring
-- of 120 places, one a second. A value the game keeps secret or does not give leaves `false`, a gap.
--
-- Memory is counted only when the player asks, never in a fight: UpdateAddOnMemoryUsage took 174 ms there.
--
-- At logout, when something was recorded, LightningBugDB.performance gets the 10 most expensive AddOns of the
-- session: { { t = time, addons = { { name, average, peak, slow frames }, ... } }, ... }, the last 5 sessions.
local _, ns = ...

local Profile = {}
ns.Profile = Profile

local Capture, Store = ns.Capture, ns.Store

local PLACES, SECONDS = 360, 5
local QUICK_PLACES = 120
local PACE_OPEN, PACE_CLOSED, PACE_SLOW = 1, 5, 10 -- seconds between two samples
local TOO_LONG = 2 -- milliseconds for one sample
local LIST_AGAIN = 30 -- samples between two looks at which AddOns are loaded
local MAX_ADDONS = 150
local MAX_SESSIONS, MAX_SAVED = 5, 10
Profile.SECONDS, Profile.PLACES, Profile.QUICK_PLACES, Profile.MAX_ADDONS = SECONDS, PLACES, QUICK_PLACES, MAX_ADDONS

local names = {} -- the folders of the recorded AddOns
local rings = {} -- folder -> ring of milliseconds or false
local times, head, count = {}, 0, 0 -- times[place] is when its 5 seconds began, by GetTime
local quick, quickTimes, quickHead, quickCount = {}, {}, 0, 0
local watched = {} -- the folders on the graph
local ticker, pace, since
local pageOpen, slow, broken = false, false, false
local long, sinceList = 0, 0
local lastCost
local memory, memoryAt -- folder -> KB, and when
local listener -- the page's function, called after each sample

local function number(value)
    if Capture.IsSecret(value) or type(value) ~= "number" or value ~= value or value < 0 then
        return nil
    end
    return value
end

local function metrics()
    return type(Enum) == "table" and type(Enum.AddOnProfilerMetric) == "table" and Enum.AddOnProfilerMetric or nil
end

--- Whether the game's profiler is there and on.
function Profile.IsOn()
    if broken or type(C_AddOnProfiler) ~= "table" or not metrics() then
        return false
    end
    local ok, on = Capture.Try("the game's profiler", C_AddOnProfiler.IsEnabled)
    return ok and not Capture.IsSecret(on) and on == true
end

-- The loaded AddOns. More than 150: the ones that cost the most so far.
local function loaded()
    local out = {}
    for i = 1, number(C_AddOns.GetNumAddOns()) or 0 do
        local name = Capture.Readable((C_AddOns.GetAddOnInfo(i)))
        if name then
            local _, done = C_AddOns.IsAddOnLoaded(name)
            if not Capture.IsSecret(done) and done == true then
                out[#out + 1] = name
            end
        end
    end
    if #out <= MAX_ADDONS then
        return out
    end
    local top = {}
    for _, entry in ipairs(C_AddOnProfiler.GetTopKAddOnsForMetric(metrics().SessionAverageTime, MAX_ADDONS)) do
        local name = Capture.Readable(entry.addOnName)
        if name and #top < MAX_ADDONS then
            top[#top + 1] = name
        end
    end
    return top
end

local function newRing(places)
    local ring = {}
    for i = 1, places do
        ring[i] = false
    end
    return ring
end

local function look()
    names, sinceList = loaded(), 0
    local still = {}
    for _, name in ipairs(names) do
        still[name] = true
    end
    for name in pairs(rings) do
        if not still[name] then
            rings[name] = nil -- allowed while walking: no key is added
        end
    end
end

-- Goes to the place for this moment in the long rings. A place used before is emptied.
local function advance(now)
    local began = math.floor(now / SECONDS) * SECONDS
    if count > 0 and times[head] == began then
        return
    end
    head, count = head % PLACES + 1, math.min(PLACES, count + 1)
    times[head] = began
    for _, ring in pairs(rings) do
        ring[head] = false
    end
end

local function sample()
    local start = debugprofilestop()
    if #names == 0 or sinceList >= LIST_AGAIN then
        look()
    end
    sinceList = sinceList + 1
    local now = GetTime()
    advance(now)
    quickHead, quickCount = quickHead % QUICK_PLACES + 1, math.min(QUICK_PLACES, quickCount + 1)
    quickTimes[quickHead] = now
    local metric, get = metrics().RecentAverageTime, C_AddOnProfiler.GetAddOnMetric
    for _, name in ipairs(names) do
        local value = number(get(name, metric))
        local ring = rings[name]
        if not ring then -- made here, so that nothing is made while nothing is recorded
            ring = newRing(PLACES)
            rings[name] = ring
        end
        if value and (not ring[head] or value > ring[head]) then
            ring[head] = value
        end
        if quick[name] then
            quick[name][quickHead] = value or false
        end
    end
    lastCost = number(debugprofilestop() - start)
    long = lastCost and lastCost > TOO_LONG and long + 1 or 0
    if long >= 2 and not slow then
        slow = true
        Profile.Update()
    end
end

local function tick()
    if not Capture.Try("recording performance", sample) then
        broken = true -- it would fail each time
        Profile.Update()
    end
    if listener and not Capture.Try("the performance page", listener) then
        listener = nil
    end
end

--- Starts, stops or changes the pace of the recording, by the setting and whether the page is open.
function Profile.Update()
    local mode, want = Store.Get("perf"), nil
    if mode ~= "off" and not broken and (pageOpen or mode == "always") and Profile.IsOn() then
        want = slow and PACE_SLOW or pageOpen and PACE_OPEN or PACE_CLOSED
    end
    if want == pace then
        return
    end
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
    local starts = pace == nil
    pace = want
    if not want then
        since = nil
        return
    end
    ticker = C_Timer.NewTicker(want, tick)
    if starts then
        since = GetTime()
        tick()
    end
end

--- Changes the setting: "off", "window" or "always".
function Profile.SetMode(mode)
    Store.Set("perf", mode)
    Profile.Update()
end

--- The page tells when it opens and closes. after() runs after each sample while it is open.
function Profile.SetPageOpen(on, after)
    pageOpen, listener = on, on and after or nil
    Profile.Update()
end

--- { pace = seconds between two samples, since = when it began, by GetTime, slow, cost = the last sample's
--- milliseconds }, each nil while nothing is recorded; broken when our own code failed.
function Profile.State()
    return { pace = pace, since = since, slow = slow, cost = lastCost, broken = broken }
end

--- The AddOns on the graph: only these get a point each second.
function Profile.Watch(list)
    watched = {}
    for _, name in ipairs(list) do
        watched[name] = true
        quick[name] = quick[name] or newRing(QUICK_PLACES)
    end
    for name in pairs(quick) do
        if not watched[name] then
            quick[name] = nil -- allowed while walking: no key is added
        end
    end
end

-- Runs put(time, value or false) for the filled places of a ring that are not before `from`, oldest first.
local function walk(ring, at, last, filled, places, from, to, put)
    for i = filled - 1, 0, -1 do
        local place = (last - 1 - i) % places + 1
        if at[place] >= from and at[place] < to then
            put(at[place], ring[place])
        end
    end
end

--- What was recorded of one AddOn in the last `seconds`, oldest first: put(time, milliseconds or false) for each
--- point. Up to 2 minutes back it takes the points of each second where there are any. Returns how many seconds
--- may lie between two points before it is a gap.
function Profile.Points(name, seconds, now, put)
    local from, to, ring = now - seconds, math.huge, rings[name]
    local wide = math.max(SECONDS, pace or 0)
    local fine = seconds <= QUICK_PLACES and quick[name] or nil
    if fine then
        for i = quickCount - 1, 0, -1 do
            local place = (quickHead - 1 - i) % QUICK_PLACES + 1
            if fine[place] and quickTimes[place] >= from then
                to = math.floor(quickTimes[place] / SECONDS) * SECONDS
                break
            end
        end
    end
    if ring then
        walk(ring, times, head, count, PLACES, from, to, put)
    end
    if fine and to < math.huge then
        walk(fine, quickTimes, quickHead, quickCount, QUICK_PLACES, from, math.huge, put)
    end
    return wide * 2.5
end

--- The numbers of one AddOn now: { now, recent, peak, slow, share }, each nil when the game does not give it.
--- share: of the frame, from 0 to 1, by the rule of the game's own AddOn list.
function Profile.Numbers(name, application, overall)
    local metric, get = metrics(), C_AddOnProfiler.GetAddOnMetric
    local out = {
        now = number(get(name, metric.LastTime)),
        recent = number(get(name, metric.RecentAverageTime)),
        peak = number(get(name, metric.PeakTime)),
        slow = number(get(name, metric.CountTimeOver10Ms)),
    }
    local whole = application and overall and out.recent and application - overall + out.recent
    if whole and whole > 0 then
        out.share = math.min(1, out.recent / whole)
    end
    return out
end

--- The numbers of every recorded AddOn, by folder. Raises when the game's calls do.
function Profile.All()
    if #names == 0 then
        look()
    end
    local recent = metrics().RecentAverageTime
    local application = number(C_AddOnProfiler.GetApplicationMetric(recent))
    local overall = number(C_AddOnProfiler.GetOverallMetric(recent))
    local out = {}
    for _, name in ipairs(names) do
        out[name] = Profile.Numbers(name, application, overall)
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- Memory
-- ---------------------------------------------------------------------------------------------

--- Counts the memory of every AddOn now, for a click on the page's button. The game stands still while it does.
--- Returns the milliseconds it took, or nil and "fight" or "failed".
function Profile.MeasureMemory()
    if InCombatLockdown() then
        return nil, "fight"
    end
    local start = debugprofilestop()
    local ok, found = Capture.Try("measuring memory", function()
        if #names == 0 then
            look()
        end
        UpdateAddOnMemoryUsage()
        local out = {}
        for _, name in ipairs(names) do
            out[name] = number(GetAddOnMemoryUsage(name))
        end
        return out
    end)
    if not ok then
        return nil, "failed"
    end
    memory, memoryAt = found, time()
    return number(debugprofilestop() - start) or 0
end

--- Folder -> KB from the last count, and when that was; nil before the first.
function Profile.Memory()
    return memory, memoryAt
end

-- ---------------------------------------------------------------------------------------------
-- The last sessions
-- ---------------------------------------------------------------------------------------------

--- What the last recorded session says of an AddOn: { average, peak, slow, t }, or nil.
function Profile.Last(name)
    local saved = Store.Data().performance
    local session = saved and saved[#saved]
    for _, entry in ipairs(session and session.addons or {}) do
        if entry[1] == name then
            return { average = entry[2], peak = entry[3], slow = entry[4], t = session.t }
        end
    end
    return nil
end

-- Rounded, so that the saved file stays small.
local function short(value)
    return math.floor(value * 10000 + 0.5) / 10000
end

--- Saves the session's sums. Nothing when nothing was recorded.
function Profile.Save()
    if count == 0 or not Profile.IsOn() then
        return
    end
    local metric, get, addons = metrics(), C_AddOnProfiler.GetAddOnMetric, {}
    for _, name in ipairs(names) do
        local average = number(get(name, metric.SessionAverageTime))
        if average and average > 0 then
            local peak, frames = number(get(name, metric.PeakTime)), number(get(name, metric.CountTimeOver10Ms))
            addons[#addons + 1] = { name, short(average), short(peak or 0), frames or 0 }
        end
    end
    if #addons == 0 then
        return
    end
    table.sort(addons, function(a, b)
        if a[2] ~= b[2] then
            return a[2] > b[2]
        end
        return a[1] < b[1]
    end)
    for i = #addons, MAX_SAVED + 1, -1 do
        addons[i] = nil
    end
    local data = Store.Data()
    data.performance = data.performance or {}
    table.insert(data.performance, { t = time(), addons = addons })
    while #data.performance > MAX_SESSIONS do
        table.remove(data.performance, 1)
    end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        Capture.Try("recording performance", Profile.Update)
    else
        Capture.Try("saving the performance", Profile.Save)
    end
end)
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LOGOUT")
