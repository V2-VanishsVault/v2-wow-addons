-- The graph of the Performance page: up to four lines of milliseconds over time, one axis, drawn with the game's
-- own Line regions, which are made once and used again. It knows nothing of the profiler: the page hands it a
-- function that gives the points.
--
-- At most 120 points for each line, each the largest value in its piece of time, so that no peak is lost. A gap in
-- the recording is a gap in the line. It draws when the page tells it to, never by itself.
local _, ns = ...

local Graph = {}
ns.Graph = Graph

local Capture, Look = ns.Capture, ns.Look

Graph.MAX_POINTS = 120
Graph.MAX_LINES = 4
-- Blue, brown orange, green, pink: every pair stays apart for color-blind players and stands out from a dark and a
-- light card (checked with a color tool, worst pair 8.1 and 10.6 OKLab units of 8). Never the accent, which the player
-- picks. The first for dark cards, the second for light ones.
Graph.COLORS = {
    { { 0.173, 0.447, 0.863 }, { 0.302, 0.514, 0.847 } },
    { { 0.659, 0.357, 0.024 }, { 0.533, 0.298, 0.035 } },
    { { 0.184, 0.733, 0.345 }, { 0.176, 0.573, 0.310 } },
    { { 0.902, 0.376, 0.725 }, { 0.710, 0.188, 0.545 } },
}
local THICK, MARK = 2, 12
local PAD, GAP, LINE = 12, 4, 12
local HITCH = "A short hitch can fall between two samples. Peak and Slow frames in the table miss none."

--- The end of the axis: 0.1, 0.2, 0.5, 1, 2, 5, 10 and so on, the first that holds `most`.
function Graph.Top(most)
    local step = 0.1
    while true do
        for _, times in ipairs({ 1, 2, 5 }) do
            if most <= step * times * 1.000001 then
                return step * times
            end
        end
        step = step * 10
        if step > 1e6 then
            return most
        end
    end
end

--- Joins points into at most `pieces` pieces of time, which stand still while the time goes on. each(put) calls
--- put(time, value or false), oldest first, and returns how many seconds may lie between two points before it is a
--- gap. Gives a list of { time, value }, with `false` between two where there was one, and the largest value.
function Graph.Join(each, seconds, pieces)
    local out, most, size = {}, 0, seconds / (pieces - 1)
    local piece, last, gap = nil, nil, false
    local waiting = {} -- time, value of the piece that is filled now
    local function close()
        if waiting[1] then
            out[#out + 1] = { waiting[1], waiting[2] }
            waiting[1] = nil
        end
    end
    local rows = {}
    local allowed = each(function(t, value)
        rows[#rows + 1] = { t, value }
    end) or math.huge
    for _, row in ipairs(rows) do
        local t, value = row[1], row[2]
        gap = gap or not value or last ~= nil and t - last > allowed
        last = t
        if value then
            local now = math.floor(t / size)
            if now ~= piece then
                close()
                if gap and #out > 0 then
                    out[#out + 1] = false
                end
            end
            gap, piece = false, now
            if not waiting[1] or value > waiting[2] then
                waiting[1], waiting[2] = t, value
            end
            most = math.max(most, value)
        end
    end
    close()
    return out, most
end

--- Milliseconds in words.
function Graph.Words(value)
    return value >= 10 and string.format("%.0f ms", value)
        or value >= 1 and string.format("%.1f ms", value)
        or string.format("%.2f ms", value)
end

--- How long ago, for the axis and the tooltip: "now", "40 s ago", "2 min 30 s ago".
function Graph.Ago(seconds)
    seconds = math.floor(seconds + 0.5)
    if seconds < 1 then
        return "now"
    elseif seconds < 60 then
        return seconds .. " s ago"
    end
    local rest = seconds % 60
    return math.floor(seconds / 60) .. " min" .. (rest > 0 and " " .. rest .. " s" or "") .. " ago"
end

-- The point of a drawn line that is nearest to x, or nil when none is near.
local function nearest(points, x, near)
    local found, best
    for _, point in ipairs(points) do
        local away = math.abs(point.x - x)
        if away <= near and (not best or away < best) then
            found, best = point, away
        end
    end
    return found
end

-- Where the mouse is over the plot, from its left edge, or nil.
local function mouseAt(g)
    local x = GetCursorPosition()
    local left, scale = g.plot:GetLeft(), g.plot:GetEffectiveScale()
    for _, value in ipairs({ x or false, left or false, scale or false }) do
        if Capture.IsSecret(value) or type(value) ~= "number" then
            return nil
        end
    end
    return scale > 0 and x / scale - left or nil
end

local function tipLines(g)
    local lines, at = {}, nil
    if g.mouse then
        for _, line in ipairs(g.drawn) do
            local point = nearest(line.points, g.mouse, g.wide / Graph.MAX_POINTS * 1.5)
            if point then
                at = at or point.t
                lines[#lines + 1] = line.name .. ": " .. Graph.Words(point.value)
            end
        end
    end
    table.insert(lines, 1, at and Graph.Ago(g.now - at) or "Time each AddOn takes in a frame")
    lines[#lines + 1] = HITCH
    return lines
end

-- One line region from a point to another, from the pool.
local function stroke(g, color, x1, y1, x2, y2)
    g.used = g.used + 1
    local line = g.lines[g.used]
    if not line then
        line = g.plot:CreateLine(nil, "ARTWORK")
        line:SetThickness(THICK)
        g.lines[g.used] = line
    end
    line:SetColorTexture(color[1], color[2], color[3], 1)
    line:SetStartPoint("BOTTOMLEFT", g.plot, x1, y1)
    line:SetEndPoint("BOTTOMLEFT", g.plot, x2, y2)
    line:Show()
end

local function drawLine(g, entry, points, top)
    local color = Graph.COLORS[entry.color][g.light and 2 or 1]
    local drawn, before = { name = entry.name, points = {} }, nil
    for i, point in ipairs(points) do
        if point then
            local x = (point[1] - (g.now - g.seconds)) / g.seconds * g.wide
            local y = point[2] / top * g.high
            drawn.points[#drawn.points + 1] = { x = x, t = point[1], value = point[2] }
            if before then
                stroke(g, color, before[1], before[2], x, y)
            elseif not points[i + 1] then
                stroke(g, color, math.max(0, x - 1), y, x + 1, y) -- alone between two gaps
            end
            before = { x, y }
        else
            before = nil
        end
    end
    g.drawn[#g.drawn + 1] = drawn
end

-- The room the numbers of the axis need at the left.
local function axisRoom(g)
    local left = 12
    for _, text in ipairs(g.axis) do
        left = math.max(left, math.ceil(Look.Measure(text, "GetStringWidth", 40)) + 12)
    end
    return left
end

local layout

local function draw(g)
    if not g.now or not g.frame:IsVisible() then
        return
    end
    g.used, g.drawn = 0, {}
    local joined, most = {}, 0
    for i, entry in ipairs(g.series) do
        local large
        joined[i], large = Graph.Join(entry.each, g.seconds, Graph.MAX_POINTS)
        most = math.max(most, large)
    end
    local top = Graph.Top(most)
    for i, entry in ipairs(g.series) do
        drawLine(g, entry, joined[i], top)
    end
    for i = g.used + 1, #g.lines do
        g.lines[i]:Hide()
    end
    for i, item in ipairs(g.legend) do
        local entry = g.series[i]
        item.text:SetShown(entry ~= nil)
        item.mark:SetShown(entry ~= nil)
        if entry then
            local color = Graph.COLORS[entry.color][g.light and 2 or 1]
            item.mark:SetColorTexture(color[1], color[2], color[3], 1)
            item.text:SetText(ns.Text.Display(entry.name))
        end
    end
    g.top = top
    g.axis[1]:SetText("0 ms")
    g.axis[2]:SetText(Graph.Words(top / 2))
    g.axis[3]:SetText(Graph.Words(top))
    g.start:SetText(Graph.Ago(g.seconds))
    local some = false
    for _, drawn in ipairs(g.drawn) do
        some = some or #drawn.points > 0
    end
    g.empty:SetShown(not some)
    g.rewrite()
    if g.left and axisRoom(g) > g.left then -- a longer number than before: once more, with room for it
        layout(g, g.width, g.height)
    end
end

function layout(g, width, height)
    g.frame:SetSize(width, height)
    local line = math.ceil(Look.Measure(g.start, "GetStringHeight", LINE))
    local left = axisRoom(g)
    if g.width == width and g.height == height and g.left == left and g.line == line then
        return -- each new error asks for it
    end
    g.width, g.height, g.left, g.line = width, height, left, line
    g.wide = math.max(1, width - left - PAD)
    g.high = math.max(1, height - 2 * line - 4 * GAP)
    g.plot:ClearAllPoints()
    g.plot:SetPoint("BOTTOMLEFT", g.frame, "BOTTOMLEFT", left, line + 2 * GAP)
    g.plot:SetSize(g.wide, g.high)
    for i, text in ipairs(g.axis) do
        local y = (i - 1) / 2 * g.high
        text:ClearAllPoints()
        text:SetPoint("RIGHT", g.plot, "BOTTOMLEFT", -6, y)
        g.grid[i]:ClearAllPoints()
        g.grid[i]:SetPoint("BOTTOMLEFT", g.plot, "BOTTOMLEFT", 0, y)
        g.grid[i]:SetSize(g.wide, 1)
    end
    local each = math.floor((width - 2 * PAD) / #g.legend)
    for i, item in ipairs(g.legend) do
        item.mark:ClearAllPoints()
        item.mark:SetPoint("LEFT", g.frame, "TOPLEFT", PAD + (i - 1) * each, -GAP - line / 2)
        item.text:SetWidth(math.max(1, each - MARK - 12))
    end
    g.cross:SetHeight(g.high)
    draw(g)
end

-- The mouse moves over the plot: the only OnUpdate, and only while it is there.
local function follow(g)
    local x = mouseAt(g)
    x = x and x >= 0 and x <= g.wide and math.floor(x) or nil
    if x ~= g.mouse then
        g.mouse = x
        g.cross:SetShown(x ~= nil)
        g.cross:ClearAllPoints()
        g.cross:SetPoint("BOTTOMLEFT", g.plot, "BOTTOMLEFT", x or 0, 0)
        g.rewrite()
    end
end

local function leave(g)
    g.frame:SetScript("OnUpdate", nil)
    g.mouse = nil
    g.cross:Hide()
end

--- Makes a graph on `parent`: { frame, lines, Draw(series, seconds, now), Layout(width, height) }.
--- series: at most four of { name, color = 1 to 4, each = see Graph.Join }. now: the time at the right edge.
function Graph.Make(kit, parent)
    local g = { lines = {}, used = 0, series = {}, drawn = {}, light = false, wide = 1, high = 1, seconds = 1 }
    g.axis, g.grid, g.legend = {}, {}, {}
    g.frame = CreateFrame("Frame", nil, parent)
    g.frame:EnableMouse(true)
    g.back = g.frame:CreateTexture(nil, "BACKGROUND")
    g.back:SetAllPoints()
    g.back:SetColorTexture(0, 0, 0, 0.35)
    g.plot = CreateFrame("Frame", nil, g.frame)
    g.cross = g.plot:CreateTexture(nil, "BORDER")
    g.cross:SetWidth(1)
    g.cross:Hide()
    for i = 1, 3 do
        g.axis[i] = kit.Text(g.frame, "sm", "LABEL")
        g.grid[i] = g.plot:CreateTexture(nil, "BACKGROUND")
    end
    for i = 1, Graph.MAX_LINES do
        local mark, text = g.frame:CreateTexture(nil, "ARTWORK"), kit.Text(g.frame, "sm", "TEXT")
        mark:SetSize(MARK, 3)
        text:SetPoint("LEFT", mark, "RIGHT", 6, 0)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
        g.legend[i] = { mark = mark, text = text }
    end
    g.start, g.finish = kit.Text(g.frame, "sm", "LABEL"), kit.Text(g.frame, "sm", "LABEL")
    g.start:SetPoint("TOPLEFT", g.plot, "BOTTOMLEFT", 0, -GAP)
    g.finish:SetPoint("TOPRIGHT", g.plot, "BOTTOMRIGHT", 0, -GAP)
    g.finish:SetText("now")
    g.empty = kit.Text(g.plot, "base", "LABEL")
    g.empty:SetPoint("CENTER")
    g.empty:SetText("Nothing recorded for this time.")
    g.rewrite = kit.Tip(g.frame, function()
        return tipLines(g)
    end)
    g.frame:HookScript("OnEnter", function(self)
        self:SetScript("OnUpdate", function()
            follow(g)
        end)
    end)
    g.frame:HookScript("OnLeave", function()
        leave(g)
    end)
    g.frame:HookScript("OnHide", function()
        leave(g)
    end)
    kit.OnPaint(function(_, card, light)
        if card then
            g.back:SetColorTexture(card[1], card[2], card[3], 1) -- solid: the lines are checked against a card
        end
        g.light = light
        local ink = light and 0 or 1
        g.cross:SetColorTexture(ink, ink, ink, 0.35)
        for _, rule in ipairs(g.grid) do
            rule:SetColorTexture(ink, ink, ink, 0.1)
        end
        draw(g)
    end)

    function g.Draw(series, seconds, now)
        g.series, g.seconds, g.now = series, seconds, now
        draw(g)
    end
    function g.Layout(width, height)
        layout(g, width, height)
    end
    return g
end
