-- A table: a row of headings that sort with a click, and rows that are made once and reused. It scrolls by whole
-- rows. When it gets too narrow, the columns we need least go first; a row's tooltip still has all of them.
--
-- A column is { key, title, least = the least width, grow = its share of the room left over, or nil,
-- drop = when it goes (1 first), or nil for never, right = true for numbers, down = true when the first click
-- puts the largest on top, tip() = the words of its heading's tooltip, or nil }.
-- A row is { texts = { [key] = text }, sort = { [key] = what to sort by }, mark = a color for its left edge, or
-- nil, anything else the page needs }.
local _, ns = ...

local Table = {}
ns.Table = Table

local Text, Look = ns.Text, ns.Look

local ROW_HEIGHT, HEAD_HEIGHT = 24, 24
local PAD, GAP = 4, 8
local WHEEL_ROWS = 3

--- Which columns fit in `width`, and where: a list of { index, x, width }. needs: the least width of each.
function Table.Fit(columns, needs, width)
    local shown, sum = {}, 0
    for i = 1, #columns do
        shown[i] = true
        sum = sum + needs[i] + GAP
    end
    sum = sum - GAP
    while sum > width do
        local first
        for i, column in ipairs(columns) do
            if shown[i] and column.drop and (not first or column.drop < columns[first].drop) then
                first = i
            end
        end
        if not first then
            break
        end
        shown[first] = nil
        sum = sum - needs[first] - GAP
    end
    local grow = 0
    for i, column in ipairs(columns) do
        grow = grow + (shown[i] and column.grow or 0)
    end
    -- Too narrow even for the columns that always stay: all of them smaller.
    local shrink = sum > width and width / sum or 1
    local spare = math.max(0, width - sum)
    local out, x = {}, 0
    for i, column in ipairs(columns) do
        if shown[i] then
            local wide = needs[i] * shrink + (grow > 0 and spare * (column.grow or 0) / grow or 0)
            out[#out + 1] = { index = i, x = math.floor(x), width = math.max(1, math.floor(wide)) }
            x = x + wide + GAP * shrink
        end
    end
    return out
end

--- Sorts rows by a column; rows that are equal there keep their order. Rows without a value come last.
function Table.Sort(rows, key, down)
    local order = {}
    for i, row in ipairs(rows) do
        order[row] = i
    end
    table.sort(rows, function(a, b)
        local x, y = a.sort[key], b.sort[key]
        if x == y or type(x) ~= type(y) then
            if (x == nil) ~= (y == nil) then
                return y == nil
            end
            return order[a] < order[b]
        end
        if down then
            return x > y
        end
        return x < y
    end)
    return rows
end

--- Rows as a Markdown table, for an author. names: what to swap for <me>.
function Table.Markdown(columns, rows, names)
    local head, rule = {}, {}
    for i, column in ipairs(columns) do
        head[i], rule[i] = column.title, "---"
    end
    local out = { "| " .. table.concat(head, " | ") .. " |", "| " .. table.concat(rule, " | ") .. " |" }
    for _, row in ipairs(rows) do
        local cells = {}
        for i, column in ipairs(columns) do
            cells[i] = ns.Formats.Literal(Text.Scrub(Text.Escape(row.texts[column.key]), names))
        end
        out[#out + 1] = "| " .. table.concat(cells, " | ") .. " |"
    end
    return table.concat(out, "\n")
end

--- Makes a table on `parent`. onClick(row) runs for a click on a row. more(row, lines) may add lines to a row's
--- tooltip. Gives { frame, rows, heads, shown } with
---   Set(rows)               the rows to show, in any order
---   Draw()                  the same rows in the same order, after something in them changed
---   Layout(width, height)
---   SortBy(key)             the same column again turns the order round
---   Wheel(delta)
function Table.Make(kit, parent, columns, onClick, first, down, more)
    local t = { frame = CreateFrame("Frame", nil, parent), rows = {}, heads = {}, shown = {}, offset = 0, count = 0 }
    t.key, t.down = first, down == true
    local places = {}

    local function draw()
        for i, row in ipairs(t.rows) do
            local item = i <= t.count and t.shown[t.offset + i] or nil
            row.item = item
            row:SetShown(item ~= nil)
            if item then
                row.mark:SetShown(item.mark ~= nil)
                if item.mark then
                    row.mark:SetColorTexture(item.mark[1], item.mark[2], item.mark[3], 1)
                end
                for c, column in ipairs(columns) do
                    row.cells[c]:SetText(Text.Display(item.texts[column.key]))
                end
            end
        end
    end
    local function setOffset(value)
        value = math.max(0, math.min(value, math.max(0, #t.shown - t.count)))
        if value ~= t.offset then
            t.offset = value
            draw()
        end
    end

    local function heads()
        for c, column in ipairs(columns) do
            local mark = t.key == column.key and (t.down and " v" or " ^") or ""
            t.heads[c].label:SetText(column.title .. mark)
        end
    end
    local function align(text, column)
        text:SetPoint("LEFT")
        text:SetPoint("RIGHT")
        text:SetJustifyH(column.right and "RIGHT" or "LEFT")
        text:SetWordWrap(false)
    end

    for c, column in ipairs(columns) do
        local head = CreateFrame("Button", nil, t.frame)
        head:SetHeight(HEAD_HEIGHT)
        head.label = kit.Text(head, "sm", "LABEL")
        align(head.label, column)
        head:SetScript("OnClick", function()
            t.SortBy(column.key)
        end)
        if column.tip then
            kit.Tip(head, function()
                return { column.title, column.tip() }
            end)
        end
        t.heads[c] = head
    end
    local rule = kit.Rule(t.frame)
    rule:SetPoint("TOPLEFT", 0, -HEAD_HEIGHT)
    rule:SetPoint("TOPRIGHT", 0, -HEAD_HEIGHT)

    local area = CreateFrame("Frame", nil, t.frame)
    area:SetPoint("TOPLEFT", 0, -HEAD_HEIGHT - 2)
    area:SetPoint("BOTTOMRIGHT")
    t.bar = kit.Scroll(area, {
        step = WHEEL_ROWS,
        read = function()
            return t.offset, math.max(0, #t.shown - t.count), t.count
        end,
        write = function(value)
            setOffset(math.floor(value + 0.5))
        end,
    })

    local function makeRow(i)
        return kit.Late(function(look)
            local row = CreateFrame("Button", nil, t.frame)
            row:SetHeight(ROW_HEIGHT)
            row:Hide()
            local _, light = look.Hover(row)
            row:SetScript("OnEnter", function()
                light(true)
            end)
            row:SetScript("OnLeave", function()
                light(false)
            end)
            row.mark = row:CreateTexture(nil, "ARTWORK")
            row.mark:SetPoint("LEFT")
            row.mark:SetSize(3, ROW_HEIGHT - 6)
            row.cells = {}
            for c, column in ipairs(columns) do
                local cell = CreateFrame("Frame", nil, row)
                cell:SetHeight(ROW_HEIGHT)
                row.cells[c] = look.Text(cell, "base", "TEXT")
                row.cells[c].box = cell
                align(row.cells[c], column)
            end
            look.Tip(row, function()
                local item = row.item
                if not item then
                    return nil
                end
                local lines = { item.texts[columns[1].key] }
                for c = 2, #columns do
                    lines[c] = columns[c].title .. ": " .. tostring(item.texts[columns[c].key])
                end
                if more then
                    more(item, lines)
                end
                return lines
            end)
            row:SetScript("OnClick", function(self)
                if self.item then
                    onClick(self.item)
                end
            end)
            t.rows[i] = row
            return row
        end)
    end

    function t.Set(rows)
        t.shown = Table.Sort(rows, t.key, t.down)
        t.offset = math.max(0, math.min(t.offset, #t.shown - t.count))
        draw()
    end

    t.Draw = draw

    function t.SortBy(key)
        if t.key == key then
            t.down = not t.down
        else
            t.down = false
            for _, column in ipairs(columns) do
                t.down = t.down or column.key == key and column.down == true
            end
        end
        t.key, t.offset = key, 0
        heads()
        t.Set(t.shown)
    end

    function t.Layout(width, height)
        t.frame:SetSize(width, height)
        local needs = {}
        for c, column in ipairs(columns) do
            needs[c] = math.max(column.least, math.ceil(Look.Measure(t.heads[c].label, "GetStringWidth", 0)) + 14)
            t.heads[c]:Hide()
        end
        t.count = math.max(1, math.floor((height - HEAD_HEIGHT - 2) / ROW_HEIGHT))
        places = Table.Fit(columns, needs, width - 2 * PAD)
        for _, place in ipairs(places) do
            local head = t.heads[place.index]
            head:ClearAllPoints()
            head:SetPoint("TOPLEFT", t.frame, "TOPLEFT", PAD + place.x, 0)
            head:SetWidth(place.width)
            head:Show()
        end
        for i = 1, t.count do
            local row = t.rows[i] or makeRow(i)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", t.frame, "TOPLEFT", 0, -HEAD_HEIGHT - 2 - (i - 1) * ROW_HEIGHT)
            row:SetWidth(width)
            for _, cell in ipairs(row.cells) do
                cell.box:Hide()
            end
            for _, place in ipairs(places) do
                local cell = row.cells[place.index].box
                cell:ClearAllPoints()
                cell:SetPoint("TOPLEFT", row, "TOPLEFT", PAD + place.x, 0)
                cell:SetWidth(place.width)
                cell:Show()
            end
        end
        t.offset = math.max(0, math.min(t.offset, #t.shown - t.count))
        draw()
    end

    function t.Wheel(delta)
        kit.Wheel(t.bar, delta, function()
            setOffset(t.offset - delta * WHEEL_ROWS)
        end)
    end

    heads()
    return t
end
