-- The Performance page: a graph of the time up to four AddOns take in a frame, and a table of all of them.
-- Profile.lua records, Graph.lua draws, Table.lua holds the rows. No frame rate and no ping: those belong to
-- Lustre's Info Bar. Lightning Bug stands in the table like any other, so the player sees what recording costs.
--
-- The page tells Profile.lua when it shows, and has one ticker of its own, every 2 seconds, for the numbers. Both
-- end when it hides. While the mouse is over the table the rows keep their order. Pages: PageBugs.lua.
local _, ns = ...

local PagePerformance = {}
ns.PagePerformance = PagePerformance

local Capture, Store, Text, Look = ns.Capture, ns.Store, ns.Text, ns.Look
local Profile, Graph = ns.Profile, ns.Graph

local PAD, GAP = 12, 8
local LINE = 14
local GRAPH_SHARE, GRAPH_LEAST = 0.4, 160
local TABLE_LEAST = 150 -- the headings and five rows
local TABLE_SECONDS = 2
local MINUTES = { 2, 10, 30 }
local NONE = "-"
local OFF = "The game's profiler is off."
local BROKEN = "Recording broke. The error is in the list."
local NEVER = "Recording is off, so the graph stays empty."
local FULL = "Four lines are the most. Click one of them in the table to take it off."
local FIGHT = "Not in a fight: the game would stand still for a moment. Try again after it."
local FAILED = "The game did not say. The error is in the list."
local MEMORY = "With what the game has not cleaned up yet."

-- When the memory was counted, as "14:05", or nil.
local function measuredAt()
    local _, at = Profile.Memory()
    return at and string.sub(Text.Date(at), 12, 16) or nil
end

local function says(words)
    return function()
        return words
    end
end

PagePerformance.COLUMNS = {
    { key = "addon", title = "AddOn", least = 150, grow = 1 },
    { key = "now", title = "Now", least = 70, drop = 1, right = true, down = true, tip = says("The last frame.") },
    {
        key = "recent",
        title = "Recent",
        least = 74,
        right = true,
        down = true,
        tip = says("Average of the last 60 frames."),
    },
    {
        key = "peak",
        title = "Peak",
        least = 74,
        right = true,
        down = true,
        tip = says("The slowest frame since login."),
    },
    {
        key = "slow",
        title = "Slow frames",
        least = 90,
        right = true,
        down = true,
        tip = says("Frames in which this AddOn alone took more than 10 ms, since login."),
    },
    {
        key = "memory",
        title = "Memory",
        least = 80,
        drop = 2,
        right = true,
        down = true,
        tip = function()
            local at = measuredAt()
            return MEMORY .. (at and " Measured at " .. at .. "." or ' "Measure memory" counts it.')
        end,
    },
}

--- KB in words: "340 KB", "1.2 MB".
function PagePerformance.Size(kb)
    return kb >= 1000 and string.format("%.1f MB", kb / 1024) or string.format("%.0f KB", kb)
end

--- "1 minute", "12 minutes", or "a moment" for less than one.
local function span(seconds)
    local minutes = math.floor(seconds / 60)
    return minutes < 1 and "a moment" or minutes == 1 and "1 minute" or minutes .. " minutes"
end

--- The line under the graph: whether we record, and for how long.
function PagePerformance.Status()
    local state, mode = Profile.State(), Store.Get("perf")
    if state.broken then
        return BROKEN
    elseif not Profile.IsOn() then
        return OFF
    elseif not state.pace then
        return NEVER
    end
    local out = "Recording for " .. span(GetTime() - state.since) .. "."
    out = out .. (mode == "always" and " It goes on when you close this page." or " It stops when you close this page.")
    if state.slow then
        out = out .. " A sample takes long here, so there is only one every 10 seconds."
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- The table and the graph
-- ---------------------------------------------------------------------------------------------

-- Which of the four lines an AddOn has, or nil.
local function lineOf(p, name)
    for i = 1, Graph.MAX_LINES do
        if p.picked[i] == name then
            return i
        end
    end
    return nil
end

local function fillRow(p, row, numbers, memory)
    local function put(key, value, words)
        row.sort[key], row.texts[key] = value, value and words(value) or NONE
    end
    for _, key in ipairs({ "now", "recent", "peak" }) do
        put(key, numbers[key], Graph.Words)
    end
    put("slow", numbers.slow, tostring)
    put("memory", memory, PagePerformance.Size)
    row.share = numbers.share
    local line = lineOf(p, row.name)
    row.mark = line and Graph.COLORS[line][p.graph.light and 2 or 1] or nil
end

local function isMouseOver(frame)
    local over = frame:IsMouseOver()
    return not Capture.IsSecret(over) and over == true
end

-- Reads every number again. The order stays while the mouse is over the table, or a row would move away under it.
local function drawTable(p, sort)
    if not Profile.IsOn() then
        p.table.Set({})
        return
    end
    local memory = Profile.Memory() or {}
    local rows, all = {}, Profile.All()
    for name, numbers in pairs(all) do
        local row = p.byName[name] or { name = name, texts = { addon = name }, sort = { addon = string.lower(name) } }
        p.byName[name] = row
        fillRow(p, row, numbers, memory[name])
        rows[#rows + 1] = row
    end
    if sort or #p.table.shown == 0 or not isMouseOver(p.table.frame) then
        table.sort(rows, function(a, b) -- the same order each time for equal ones
            return a.sort.addon < b.sort.addon
        end)
        p.table.Set(rows)
    else
        p.table.Draw()
    end
end

local function drawGraph(p)
    local seconds, now, series = p.minutes * 60, GetTime(), {}
    for i = 1, Graph.MAX_LINES do
        local name = p.picked[i]
        if name then
            series[#series + 1] = {
                name = name,
                color = i,
                each = function(put)
                    return Profile.Points(name, seconds, now, put)
                end,
            }
        end
    end
    p.graph.Draw(series, seconds, now)
end

local function watch(p)
    local names = {}
    for i = 1, Graph.MAX_LINES do
        names[#names + 1] = p.picked[i]
    end
    Profile.Watch(names)
end

-- Puts an AddOn on the graph, or takes it off. It keeps its color as long as it is there.
local function toggle(p, name)
    local line = lineOf(p, name)
    if line then
        p.picked[line] = nil
    else
        for i = Graph.MAX_LINES, 1, -1 do
            line = p.picked[i] == nil and i or line
        end
        if not line then
            p.hint:SetText(FULL)
            return
        end
        p.picked[line] = name
    end
    p.hint:SetText("")
    watch(p)
    drawTable(p)
    drawGraph(p)
end

-- At first the most expensive one is on the graph.
local function pickFirst(p)
    local row = p.table.shown[1]
    if p.chosen or not row then
        return
    end
    p.chosen, p.picked[1] = true, row.name
    watch(p)
end

local function drawWords(p)
    p.status:SetText(PagePerformance.Status())
    p.always.Set(Store.Get("perf") == "always")
    for _, minutes in ipairs(MINUTES) do
        p.minuteChips[minutes].Set(minutes == p.minutes)
    end
end

local function drawAll(p, sort)
    drawWords(p)
    drawTable(p, sort)
    drawGraph(p)
end

-- ---------------------------------------------------------------------------------------------
-- Open and closed
-- ---------------------------------------------------------------------------------------------

local function stop(p)
    if not p.open then
        return
    end
    p.open = false
    p.ticker:Cancel()
    p.ticker = nil
    Profile.SetPageOpen(false)
end

local function start(p)
    if p.open or not p.frame:IsVisible() then
        return
    end
    p.open = true
    p.ticker = C_Timer.NewTicker(TABLE_SECONDS, function()
        local ok = Capture.Try("the performance page", function()
            drawWords(p)
            drawTable(p)
        end)
        if not ok then
            stop(p)
        end
    end)
    Profile.SetPageOpen(true, function()
        drawGraph(p)
    end)
    drawTable(p, true)
    pickFirst(p)
end

local function measure(p)
    local took, why = Profile.MeasureMemory()
    if took then
        p.hint:SetText(string.format("Counted in %.0f ms.", took))
        drawTable(p)
    else
        p.hint:SetText(why == "fight" and FIGHT or FAILED)
    end
end

-- What a row's tooltip says beside its columns.
local function more(p, row, lines)
    if row.share then
        lines[#lines + 1] = string.format("Share of the frame: %.1f%%", row.share * 100)
    end
    local last = Profile.Last(row.name)
    if last then
        lines[#lines + 1] = string.format(
            "Last recorded session (%s): average %s, peak %s, %d slow frames.",
            string.sub(Text.Date(last.t), 6, 10),
            Graph.Words(last.average),
            Graph.Words(last.peak),
            last.slow
        )
    end
    lines[#lines + 1] = lineOf(p, row.name) and "Click: take it off the graph." or "Click: put it on the graph."
end

-- ---------------------------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------------------------

local function place(p, width, height)
    local room, y = width - 2 * PAD, 0
    local function flow(items)
        local rows = Look.Flow(items, room, GAP, function(region, x, row)
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD + x, -y - row * (Look.BUTTON_HEIGHT + 4))
        end)
        y = y + rows * (Look.BUTTON_HEIGHT + 4) + 2
    end
    local chips = {}
    for i, minutes in ipairs(MINUTES) do
        local chip = p.minuteChips[minutes].button
        chips[i] = { chip, chip:GetWidth() }
    end
    flow(chips)

    p.status:SetWidth(room)
    local words = math.ceil(Look.Measure(p.status, "GetStringHeight", LINE))
    local controls = words + 6 + Look.BUTTON_HEIGHT + 6 + GAP
    local foot = PAD + math.ceil(Look.Measure(p.hint, "GetStringHeight", LINE)) + 4
    local least = y + GRAPH_LEAST + GAP + controls + TABLE_LEAST + foot
    local high = math.floor(math.min(height * GRAPH_SHARE, height - least + GRAPH_LEAST))
    high = math.max(GRAPH_LEAST, high)
    p.graph.frame:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -y)
    p.graph.Layout(room, high)
    y = y + high + GAP

    p.status:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -y)
    y = y + words + 6
    local label = math.ceil(Look.Measure(p.alwaysText, "GetStringWidth", 100))
    p.alwaysRow:SetSize(p.always.button:GetWidth() + GAP + label, Look.BUTTON_HEIGHT)
    flow({ { p.alwaysRow, p.alwaysRow:GetWidth() }, { p.memoryButton, p.memoryButton:GetWidth() } })
    y = y + 2

    p.table.frame:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -y)
    p.table.Layout(room, math.max(TABLE_LEAST, height - y - foot))
    p.hint:SetWidth(room)
    return y - high + GRAPH_LEAST + TABLE_LEAST + foot
end

--- Makes the page on `parent` with a kit (Look.Kit). Raises when a DaylightUI call fails.
function PagePerformance.Make(kit, parent)
    local p = { kit = kit, picked = {}, byName = {}, minutes = MINUTES[2], minuteChips = {}, open = false }
    p.frame = CreateFrame("Frame", nil, parent)
    for _, minutes in ipairs(MINUTES) do
        p.minuteChips[minutes] = kit.Chip(p.frame, "Last " .. minutes .. " minutes", function()
            p.minutes = minutes
            drawWords(p)
            drawGraph(p)
        end)
    end
    p.graph = Graph.Make(kit, p.frame)
    p.status = kit.Text(p.frame, "base", "TEXT")
    p.status:SetJustifyH("LEFT")

    p.alwaysRow = CreateFrame("Frame", nil, p.frame)
    p.always = kit.Switch(p.alwaysRow, function()
        Profile.SetMode(Store.Get("perf") == "always" and "window" or "always")
        ns.Window.Refresh()
    end)
    p.always.button:SetPoint("LEFT")
    p.alwaysText = kit.Text(p.alwaysRow, "base", "LABEL")
    p.alwaysText:SetText("Keep recording always")
    p.alwaysText:SetPoint("LEFT", p.always.button, "RIGHT", GAP, 0)
    kit.Tip(p.always.button, function()
        return { "Keep recording always", "In a fight too, every 5 seconds, from login on." }
    end)
    p.memoryButton = kit.Button(p.frame, "Measure memory", function()
        measure(p)
    end, nil, 130)
    kit.Tip(p.memoryButton, function()
        return { "Measure memory", "Counts it for every AddOn. The game stands still for a moment. Not in a fight." }
    end)

    p.table = ns.Table.Make(
        kit,
        p.frame,
        PagePerformance.COLUMNS,
        function(row)
            toggle(p, row.name)
        end,
        "recent",
        true,
        function(row, lines)
            more(p, row, lines)
        end
    )
    p.hint = kit.Text(p.frame, "sm", "WARN")
    p.hint:SetPoint("BOTTOMLEFT", PAD, PAD)
    p.hint:SetJustifyH("LEFT")
    p.hint:SetWordWrap(false)
    p.frame:SetScript("OnHide", function()
        stop(p)
    end)
    p.frame:SetScript("OnShow", function()
        -- The whole interface was hidden (Alt+Z, a film) and comes back: nobody else tells the page.
        C_Timer.After(0, function()
            if not p.open and p.frame:IsVisible() then
                ns.Window.Refresh()
            end
        end)
    end)

    function p.Refresh()
        if p.open then
            drawWords(p) -- a new error, maybe one a frame: the numbers have their own pace
            return
        end
        start(p)
        if p.open then
            drawAll(p)
        end
    end
    function p.Layout(width, height)
        return place(p, width, height)
    end
    function p.Closed()
        stop(p)
        p.hint:SetText("")
    end
    function p.Wheel(delta)
        p.table.Wheel(delta)
    end
    return p
end
