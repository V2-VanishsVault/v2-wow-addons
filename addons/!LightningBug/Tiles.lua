-- The tiles of the error window: a row across the top (Session, Problems, Times seen, Errors, Blocked,
-- Warnings, Catching) and one with the picked problem's facts (AddOn, Where, Seen, First, Last). Each has a
-- small dim label and a large value.
--
-- Two halves. The first makes what the tiles say, from plain values and without a frame (Count, Summary,
-- Facts). The second makes and lays out a strip of tiles (Make). Window.lua hands it a `kit` with the look
-- (DaylightUI's or the plain one), so nothing here knows DaylightUI.
--
-- Window.lua makes every call through Capture.Try: when one fails, the tiles go and its texts say the same.
-- Nothing here runs while an error is caught.
--
-- A cell is { label, value, tone, tip = { title, line, ... }, on = the filter is on }. Every value and tip
-- goes through Text.Display, so a secret shows as nothing and a "|" as itself.
--
-- Only a tile with a click looks like a button: an edge, and a light under the mouse. The others let clicks
-- through, so the window can still be dragged there. All have a tooltip with the whole text. It is drawn when
-- the mouse comes or clicks, never on a refresh: another AddOn that breaks in tooltips would loop.
local _, ns = ...

local Tiles = {}
ns.Tiles = Tiles

local Capture, Text = ns.Capture, ns.Text

local GAP = 6 -- between tiles, and between their rows
local PAD = 6 -- a tile's left and right margin
local TOP, MIDDLE, BOTTOM = 5, 3, 5 -- above the label, below it, below the value
local THICK = 2 -- the edge of a filter that is on; the others have a line of 1
local CUT = 7 -- a long name may be cut to this many times its text's height
local LETTER = 0.55 -- a letter's width for its size, when the game gives no measure

-- The kinds the player can pick. A forbidden action counts as a blocked one.
Tiles.KINDS = { "error", "blocked", "warning" }
Tiles.NOUNS = { error = "Lua errors", blocked = "blocked actions", warning = "warnings" }
local LABELS = { error = "Errors", blocked = "Blocked", warning = "Warnings" }
local ABOUT = {
    error = "Something in an AddOn's code broke.",
    blocked = "Actions the game refused to do for an AddOn.",
    warning = "The game warns, but the AddOn still ran.",
}
local TONES = { error = "bad", blocked = "warn", warning = "warn" }
-- The edge of each kind's tile: red, orange and gold, on a dark tile and on a light one. The one place for them.
Tiles.EDGES = {
    dark = { error = { 1, 0.27, 0.24 }, blocked = { 1, 0.53, 0.1 }, warning = { 1, 0.85, 0.28 } },
    light = { error = { 0.78, 0.09, 0.08 }, blocked = { 0.76, 0.33, 0 }, warning = { 0.56, 0.42, 0 } },
}
local REST, WASH = 0.75, 0.2 -- the edge's opacity while nothing happens there, and that of the color in a picked tile
-- What to say when a kind is not recorded at all: the setting, and the command that turns it on.
local UNRECORDED = {
    blocked = "Lightning Bug does not record these now. /lbug blocked on turns that on.",
    warning = "Lightning Bug does not record these now. /lbug warnings on turns that on.",
}

-- ---------------------------------------------------------------------------------------------
-- What the tiles say
-- ---------------------------------------------------------------------------------------------

function Tiles.Kind(problem)
    local kind = problem.kind
    if kind == "blocked" or kind == "forbidden" then
        return "blocked"
    end
    return kind == "warning" and "warning" or "error"
end

--- The problems of one kind, in the same order.
function Tiles.Only(problems, kind)
    local out = {}
    for _, problem in ipairs(problems) do
        if Tiles.Kind(problem) == kind then
            out[#out + 1] = problem
        end
    end
    return out
end

--- Counts a list of problems: { problems, seen, error, blocked, warning, oldest }. `session` true counts
--- how often each was seen this session, else ever.
function Tiles.Count(problems, session)
    local counts = { problems = #problems, seen = 0, error = 0, blocked = 0, warning = 0 }
    for _, problem in ipairs(problems) do
        local kind = Tiles.Kind(problem)
        counts[kind] = counts[kind] + 1
        counts.seen = counts.seen + (tonumber(session and problem.sessionCount or problem.count) or 1)
        local first = tonumber(problem.first)
        if first and (not counts.oldest or first < counts.oldest) then
            counts.oldest = first
        end
    end
    return counts
end

--- A count of at most five letters: 9999, 12.3k, 123k, 4.5m.
function Tiles.Number(n)
    if n < 10000 then
        return tostring(n)
    elseif n < 100000 then
        return string.format("%.1fk", math.floor(n / 100) / 10)
    elseif n < 1000000 then
        return string.format("%dk", math.floor(n / 1000))
    end
    return string.format("%.1fm", math.floor(n / 100000) / 10)
end

--- A stored time, short: the hour today, else the month and day.
function Tiles.When(t)
    if type(t) ~= "number" then
        return "?"
    end
    return date(date("%Y-%m-%d", t) == date("%Y-%m-%d", time()) and "%H:%M" or "%m-%d", t)
end

local function times(n)
    return n == 1 and "once" or n .. " times"
end

-- "1 error", "3 errors".
local function many(n, word)
    return n .. " " .. word .. (n == 1 and "" or "s")
end

--- What the settings say when problems of this kind are not recorded, else nil.
function Tiles.Unrecorded(kind)
    if UNRECORDED[kind] and not ns.Store.Get(kind == "warning" and "warnings" or "blocked") then
        return UNRECORDED[kind]
    end
    return nil
end

local function catching()
    local cell = { label = "Catching", value = "On", tone = "good" }
    if Capture.mode == "blocked" then
        cell.value, cell.tone = "Off", "bad"
        cell.tip = { "Lightning Bug is not catching Lua errors", ns.Replace.Explain() }
    elseif Capture.maybePaused then
        cell.value, cell.tone = "Paused", "bad"
        cell.tip = {
            "The game may have paused error reporting",
            "It does that after many errors at once. Type /reload to start it again.",
        }
    else
        cell.tip = { "Lightning Bug is catching Lua errors", (ns.Replace.Slot()) }
    end
    return cell
end

--- The cells of the top row. `problems` is the list before the filter, `scope` "session" or "all", `picked`
--- the kind the filter shows, or nil.
function Tiles.Summary(problems, scope, picked)
    local session = scope == "session"
    local counts, stats = Tiles.Count(problems, session), ns.Store.Stats()
    local where = session and "this session" or "in all saved sessions"
    local since = counts.oldest
    if session then
        since = stats.started
    end
    local cells = {
        session = {
            label = session and "Session since" or "All since",
            value = since and Tiles.When(since) or "-",
            tone = not since and "quiet" or nil,
            tip = {
                session and "The list shows this session" or "The list shows every saved problem",
                since and (session and "It started " or "The oldest was first seen ") .. Text.Date(since) .. "."
                    or "There is none now.",
                string.format(
                    "Session %d: %s, %s.",
                    stats.id,
                    many(stats.errors, "error"),
                    many(stats.newProblems, "new kind")
                ),
                'The "Session / all" button switches.',
            },
        },
        problems = {
            label = "Problems",
            value = Tiles.Number(counts.problems),
            tone = counts.problems == 0 and "quiet" or nil,
            tip = {
                many(counts.problems, counts.problems == 1 and "problem" or "different problem") .. " " .. where,
                "The same error again counts as one problem.",
            },
        },
        seen = {
            label = "Times seen",
            value = Tiles.Number(counts.seen),
            tone = counts.seen == 0 and "quiet" or nil,
            tip = { "All of these together were seen " .. times(counts.seen) .. " " .. where },
        },
        catching = catching(),
    }
    for _, kind in ipairs(Tiles.KINDS) do
        local count, on = counts[kind], picked == kind
        local tip = { LABELS[kind] .. ": " .. count .. " " .. where, ABOUT[kind] }
        tip[#tip + 1] = Tiles.Unrecorded(kind)
        tip[#tip + 1] = on and "Click again to show every kind." or "Click to show only these."
        cells[kind] = {
            label = LABELS[kind],
            value = Tiles.Number(count),
            tone = count == 0 and "quiet" or TONES[kind],
            tip = tip,
            on = on,
        }
    end
    return cells
end

--- The cells with one problem's facts.
function Tiles.Facts(problem)
    local place, line = Text.Place(problem.message, problem.stack)
    local count = tonumber(problem.count) or 1
    local now = problem.session == ns.Store.Session() and tonumber(problem.sessionCount) or 0
    local addon = { label = "AddOn", value = "Unknown", tone = "quiet", tip = { "No AddOn is named in this problem" } }
    if problem.addon then
        local version = ns.Report.Version(problem.addon)
        addon.value, addon.tone = problem.addon, nil
        addon.tip = { problem.addon .. (version and version ~= "unknown" and " " .. version or "") }
        if not problem.sure then
            addon.label = "AddOn, likely"
            addon.tip[2] = "Likely, not certain: it is the first AddOn on the way to the error."
        end
        if problem.lib then
            addon.tip[#addon.tip + 1] = "In its copy of " .. problem.lib .. "."
        end
    end
    local where = { label = "Where", value = "Unknown", tone = "quiet", tip = { "No file is named in this problem" } }
    if place then
        -- The file and line only: the AddOn stands beside it, and a cut would take the line first.
        where.value, where.tone = (string.match(place, "([^/\\]+)$") or place) .. ":" .. tostring(line), nil
        where.tip = { place .. ", line " .. tostring(line) }
    end
    return {
        addon = addon,
        where = where,
        seen = {
            label = "Seen",
            value = Tiles.Number(count),
            tip = { "Seen " .. times(count), now .. " of them this session." },
        },
        first = {
            label = "First",
            value = Tiles.When(problem.first),
            tip = {
                "First seen " .. Text.Date(problem.first),
                problem.source == "blizzard" and Text.FROM_BLIZZARD or nil,
            },
        },
        last = {
            label = "Last",
            value = Tiles.When(problem.last),
            tip = { "Last seen " .. Text.Date(problem.last) },
        },
    }
end

-- The strips: the tiles in order, and how many stand in each row, best first. The first plan with room for
-- every text is taken. `cut` marks a name that may be cut, `grow` one that takes the room left over.
Tiles.TOP = {
    { key = "session" },
    { key = "problems" },
    { key = "seen" },
    { key = "error", click = true },
    { key = "blocked", click = true },
    { key = "warning", click = true },
    { key = "catching" },
    plans = { { 7 }, { 4, 3 }, { 3, 2, 2 }, { 2, 2, 2, 1 } },
    size = "xl",
    height = 46,
    even = true, -- all as wide as the widest, while that fits
}
Tiles.PROBLEM = {
    { key = "addon", cut = true, grow = 1 },
    { key = "where", cut = true, grow = 2 },
    { key = "seen" },
    { key = "first" },
    { key = "last" },
    plans = { { 5 }, { 2, 3 }, { 1, 1, 3 }, { 1, 1, 2, 1 } },
    size = "lg",
    height = 40,
}

-- ---------------------------------------------------------------------------------------------
-- Widths
-- ---------------------------------------------------------------------------------------------

local function fits(needs, plan, width)
    local i = 0
    for _, count in ipairs(plan) do
        local sum = (count - 1) * GAP
        for _ = 1, count do
            i = i + 1
            sum = sum + needs[i]
        end
        if sum > width then
            return false
        end
    end
    return true
end

--- Where each tile goes: a list of { x, row, width }, and the number of rows. `needs` is the width each text
--- asks for, `defs` a strip as above. Without room even in the last plan, the tiles share what there is.
function Tiles.Place(defs, needs, width)
    local plan, widths = nil, needs
    if defs.even then
        local widest, even = 0, {}
        for _, need in ipairs(needs) do
            widest = math.max(widest, need)
        end
        for i = 1, #needs do
            even[i] = widest
        end
        if fits(even, defs.plans[1], width) then
            plan, widths = defs.plans[1], even
        end
    end
    for _, try in ipairs(defs.plans) do
        if not plan and fits(needs, try, width) then
            plan = try
        end
    end
    plan = plan or defs.plans[#defs.plans]

    local out, i = {}, 0
    for row, count in ipairs(plan) do
        local sum, grow = 0, 0
        for k = i + 1, i + count do
            sum = sum + widths[k]
            grow = grow + (defs[k].grow or 0)
        end
        local room = math.max(count, width - (count - 1) * GAP)
        local x = 0
        for k = i + 1, i + count do
            local wide
            if sum > room then
                wide = widths[k] * room / sum
            elseif grow > 0 then
                wide = widths[k] + (room - sum) * (defs[k].grow or 0) / grow
            else
                wide = widths[k] + (room - sum) / count
            end
            local last = k == i + count
            wide = last and room + (count - 1) * GAP - x or math.max(1, math.floor(wide))
            out[k] = { x = x, row = row, width = wide }
            x = x + wide + GAP
        end
        i = i + count
    end
    return out, #plan
end

-- ---------------------------------------------------------------------------------------------
-- The tiles themselves
-- ---------------------------------------------------------------------------------------------

-- A measure of a text, or `fallback` when the game gives none. Never a secret one: every text went through
-- Text.Display, but a measure can be secret for other reasons.
local function measure(region, method, fallback)
    local value = region[method](region)
    if issecretvalue and issecretvalue(value) or type(value) ~= "number" or value <= 0 then
        return fallback
    end
    return value
end

local function textWidth(region, height)
    return measure(region, "GetUnboundedStringWidth", #(region:GetText() or "") * height * LETTER)
end

local function showTip(tile)
    local tip = tile.cell and tile.cell.tip
    if not tip then
        return
    end
    GameTooltip:SetOwner(tile, "ANCHOR_TOP")
    GameTooltip:SetText(Text.Display(tip[1]), 1, 1, 1, 1, true)
    for i = 2, 5 do -- a line can be nil
        if tip[i] then
            GameTooltip:AddLine(Text.Display(tip[i]), 0.9, 0.88, 0.82, true)
        end
    end
    GameTooltip:Show()
end

local function hideTip(tile)
    if GameTooltip:IsOwned(tile) then
        GameTooltip:Hide()
    end
end

-- Four lines around a tile the player can click. drawEdges gives them their color and width.
local function edges(tile)
    local out = {}
    for i, e in ipairs({
        { "TOPLEFT", "TOPRIGHT" },
        { "BOTTOMLEFT", "BOTTOMRIGHT" },
        { "TOPLEFT", "BOTTOMLEFT" },
        { "TOPRIGHT", "BOTTOMRIGHT" },
    }) do
        local t = tile:CreateTexture(nil, "ARTWORK")
        local gap = i > 2 and 1 or 0 -- the corners belong to the top and the bottom line, or they show brighter
        t:SetPoint(e[1], 0, -gap)
        t:SetPoint(e[2], 0, gap)
        out[i] = t
    end
    return out
end

-- How the edge stands: full under the mouse, full and thicker around a filter that is on.
local function drawEdges(tile)
    local color = tile.edgeColor
    if not color then
        return
    end
    local thick = tile.on and THICK or 1
    for i, line in ipairs(tile.edges) do
        line:SetColorTexture(color[1], color[2], color[3], (tile.on or tile.lit) and 1 or REST)
        if i <= 2 then
            line:SetHeight(thick)
        else
            line:SetWidth(thick)
        end
    end
    tile.picked:SetColorTexture(color[1], color[2], color[3], WASH)
    tile.picked:SetShown(tile.on == true)
end

local function makeTile(parent, kit, def, size, onClick)
    local tile = CreateFrame(def.click and "Button" or "Frame", nil, parent)
    tile.fill = tile:CreateTexture(nil, "BACKGROUND")
    tile.fill:SetAllPoints()
    tile.label = kit.text(tile, "sm", "LABEL")
    tile.label:SetPoint("TOPLEFT", PAD, -TOP)
    tile.label:SetPoint("TOPRIGHT", -PAD, -TOP)
    tile.value = kit.text(tile, size, "VALUE")
    tile.value:SetPoint("BOTTOMLEFT", PAD, BOTTOM)
    tile.value:SetPoint("BOTTOMRIGHT", -PAD, BOTTOM)
    for _, text in ipairs({ tile.label, tile.value }) do
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false) -- too long: cut, with the whole text in the tooltip
    end
    local light
    if def.click then
        tile.edges = edges(tile)
        tile.picked = tile:CreateTexture(nil, "BORDER")
        tile.picked:SetAllPoints()
        tile.picked:Hide()
        tile.hover, light = kit.hover(tile)
        tile:SetScript("OnClick", function()
            onClick(def.key)
            if GameTooltip:IsOwned(tile) then
                Capture.Try("a tile's tooltip", showTip, tile) -- it says what the next click does
            end
        end)
    else
        tile:SetMouseMotionEnabled(true)
        tile:SetMouseClickEnabled(false) -- a drag here still moves the window
    end
    tile.lit = false
    tile:SetScript("OnEnter", function()
        if light then
            tile.lit = true
            drawEdges(tile)
            light(true)
        end
        Capture.Try("a tile's tooltip", showTip, tile)
    end)
    local function leave()
        if tile.lit then
            tile.lit = false
            drawEdges(tile)
            light(false)
        end
        Capture.Try("a tile's tooltip", hideTip, tile)
    end
    tile:SetScript("OnLeave", leave)
    tile:SetScript("OnHide", leave)
    return tile
end

--- Makes a strip of tiles on `parent` from Tiles.TOP or Tiles.PROBLEM. onClick(key) runs for a tile with a
--- click. The kit: text(parent, size, key) makes a font string, hover(tile) the light under the mouse and a
--- function that turns it on and off.
---
--- Gives { frame, tiles, height } with Paint(palette), Set(cells) and Layout(width), which places the tiles
--- and returns the height. The palette has a color { r, g, b } for each tone (value, quiet, good, warn, bad)
--- and { r, g, b, a } for fill and button; light = true says that the tiles are light.
function Tiles.Make(parent, kit, defs, onClick)
    local strip = { frame = CreateFrame("Frame", nil, parent), tiles = {}, height = defs.height }
    local palette
    for i, def in ipairs(defs) do
        local tile = makeTile(strip.frame, kit, def, defs.size, onClick)
        strip.tiles[i], strip.tiles[def.key] = tile, tile
    end

    local function tint(tile)
        local color = palette and palette[tile.cell and tile.cell.tone or "value"]
        if color then
            tile.value:SetTextColor(color[1], color[2], color[3], 1)
        end
    end

    function strip.Paint(colors)
        palette = colors
        for i, tile in ipairs(strip.tiles) do
            local fill = tile.edges and colors.button or colors.fill
            tile.fill:SetColorTexture(fill[1], fill[2], fill[3], fill[4])
            if tile.edges then
                tile.edgeColor = Tiles.EDGES[colors.light and "light" or "dark"][defs[i].key]
                drawEdges(tile)
            end
            tint(tile)
        end
    end

    function strip.Set(cells)
        for i, def in ipairs(defs) do
            local tile, cell = strip.tiles[i], cells[def.key]
            tile.cell = cell
            tile.label:SetText(cell.label)
            tile.value:SetText(Text.Display(cell.value))
            tint(tile)
            if tile.edges then
                tile.on = cell.on == true
                drawEdges(tile)
            end
        end
    end

    function strip.Layout(width)
        local needs, high = {}, defs.height
        for i, def in ipairs(defs) do
            local tile = strip.tiles[i]
            local small = measure(tile.label, "GetStringHeight", 12)
            local large = measure(tile.value, "GetStringHeight", 18)
            local value = textWidth(tile.value, large)
            if def.cut then
                value = math.min(value, CUT * large)
            end
            needs[i] = math.ceil(math.max(textWidth(tile.label, small), value)) + 2 * PAD
            high = math.max(high, math.ceil(small + large) + TOP + MIDDLE + BOTTOM)
        end
        local places, rows = Tiles.Place(defs, needs, width)
        for i, place in ipairs(places) do
            local tile = strip.tiles[i]
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT", strip.frame, "TOPLEFT", place.x, -(place.row - 1) * (high + GAP))
            tile:SetSize(place.width, high)
        end
        strip.height = rows * high + (rows - 1) * GAP
        strip.frame:SetSize(width, strip.height)
        return strip.height
    end

    return strip
end
