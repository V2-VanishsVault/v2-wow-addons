-- The Info Bar's arithmetic (docs/plan/info-bar.md): where sections and items go along a bar, what gives way when they
-- do not fit, and which place a pointer is over. Numbers in, numbers out: no frames, no settings.
--
-- A bar has one axis: from left to right, or from top to bottom when it stands upright. Everything here is a distance
-- along it from the bar's start.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar
local Layout = {}
IB.Layout = Layout

local PAD, GAP, SPACE = 8, 14, 22 -- at the bar's ends, between items, between sections
Layout.PAD, Layout.GAP, Layout.SPACE = PAD, GAP, SPACE

local LEAST = 60 -- an empty bar that fits its contents: something to drop an item on

local function sizeOf(item, compact)
    return compact and item.small or item.size
end

-- Each section's length, and the least the bar needs. empty = what a section without items takes.
local function measure(sections, compact, hidden, empty)
    local need, used = 2 * PAD, 0
    local lengths = {}
    for i, section in ipairs(sections) do
        local length, count = 0, 0
        for _, item in ipairs(section.items) do
            if not hidden[item.id] then
                length = length + sizeOf(item, compact) + (count > 0 and GAP or 0)
                count = count + 1
            end
        end
        if count == 0 then
            length = empty
        end
        lengths[i] = length
        if length > 0 then
            need = need + length + (used > 0 and SPACE or 0)
            used = used + 1
        end
    end
    return lengths, need
end

-- The shown item furthest from both ends, counted in items. Of two, the later one.
local function middle(sections, hidden)
    local list = {}
    for _, section in ipairs(sections) do
        for _, item in ipairs(section.items) do
            if not hidden[item.id] then
                list[#list + 1] = item.id
            end
        end
    end
    return list[math.floor(#list / 2) + 1]
end

-- Where a section would like to start: the first at the start, the last at the end, the others round a quarter, half
-- and three quarters of the bar.
local WISH = { s1 = 0, s2 = 0.25, s3 = 0.5, s4 = 0.75, s5 = 1 }

local function wish(id, length, own)
    local at = WISH[id] or 0.5
    if at == 0 then
        return PAD
    elseif at == 1 then
        return length - PAD - own
    end
    return length * at - own / 2
end

--- Lays out one bar. o:
---   sections  the sections that are on, in order: { { id = "s1", items = { { id, size, small } } } }; small = the size
---             with an icon in place of the label
---   length    how long the bar is, or the most it may be when fit is true
---   fit       the bar is as long as its contents
---   empty     what an empty section takes on a bar that fits (while an item is dragged), or nil
--- Answers { length, compact, hidden = { [id] = true }, at = { [id] = start }, size = { [id] = size }, sections =
--- { { id, from, to, items = { ids shown } } } }. Nothing overlaps: first the labels give way to icons, then the items
--- furthest from the ends are hidden.
function Layout.Solve(o)
    local sections, most = o.sections, o.length
    local hidden, compact = {}, false
    local empty = o.fit and o.empty or 0
    local lengths, need = measure(sections, compact, hidden, empty)
    if need > most and empty > 0 then
        empty = 0
        lengths, need = measure(sections, compact, hidden, empty)
    end
    if need > most then
        compact = true
        lengths, need = measure(sections, compact, hidden, empty)
    end
    while need > most do
        local id = middle(sections, hidden)
        if not id then
            break
        end
        hidden[id] = true
        lengths, need = measure(sections, compact, hidden, empty)
    end

    local length = o.fit and math.min(most, math.max(need, LEAST)) or most
    -- Each section where it would like to be, pushed on by the one before it, then back by the one after it. As all of
    -- them fit, none leaves the bar.
    local starts, edge = {}, nil
    for i, section in ipairs(sections) do
        starts[i] = wish(section.id, length, lengths[i])
        if lengths[i] > 0 then
            starts[i] = math.max(starts[i], edge or PAD)
            edge = starts[i] + lengths[i] + SPACE
        end
    end
    edge = length - PAD
    for i = #sections, 1, -1 do
        if lengths[i] > 0 then
            starts[i] = math.min(starts[i], edge - lengths[i])
            edge = starts[i] - SPACE
        end
    end

    local out = { length = length, compact = compact, hidden = hidden, at = {}, size = {}, sections = {} }
    for i, section in ipairs(sections) do
        -- Whole numbers, so that text stays sharp. Down for all, so that nothing grows into its neighbor.
        local at = math.max(0, math.floor(starts[i]))
        local place = { id = section.id, from = at, to = at + lengths[i], items = {} }
        for _, item in ipairs(section.items) do
            if not hidden[item.id] then
                out.at[item.id], out.size[item.id] = at, sizeOf(item, compact)
                at = at + out.size[item.id] + GAP
                place.items[#place.items + 1] = item.id
            end
        end
        out.sections[i] = place
    end
    -- An empty section that found others on its spot stands between its neighbors.
    for i, place in ipairs(out.sections) do
        if lengths[i] == 0 then
            local least = i > 1 and out.sections[i - 1].to or 0
            local after = length
            for k = i + 1, #out.sections do
                if lengths[k] > 0 then
                    after = out.sections[k].from
                    break
                end
            end
            place.from = math.max(least, math.min(after, place.from))
            place.to = place.from
        end
    end
    return out
end

--- Where an item let go at `at` would land: section, the item it would stand before (nil = last), and where along the
--- bar to show that. nil on a bar without sections.
function Layout.Drop(solved, at)
    local places = solved.sections
    local chosen = places[1]
    for i = 2, #places do
        if at > (places[i - 1].to + places[i].from) / 2 then
            chosen = places[i]
        end
    end
    if not chosen then
        return nil
    end
    local last
    for _, id in ipairs(chosen.items) do
        local start, size = solved.at[id], solved.size[id]
        if at < start + size / 2 then
            return chosen.id, id, math.max(0, start - (last and GAP / 2 or 3))
        end
        last = start + size
    end
    return chosen.id, nil, last and last + 3 or (chosen.from + chosen.to) / 2
end
