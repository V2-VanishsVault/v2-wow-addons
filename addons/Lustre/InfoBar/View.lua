-- Draws one bar of the Info Bar: its items and what is in them (docs/plan/info-bar.md). Bars.lua has one view for each
-- bar on the screen; the options page can have one more, for its example.
--
--   local view = IB.NewView(parent, mouse)
--   view.Set(bar, places)      bar = IB.Bar("b1"), or a table like it; places = { s1 = { ids }, ... }: only the ids to
--                              draw. Reads the items that are new, and forgets the others
--   view.Read(id)              reads one item again; true when its size changed, so that the bar needs a Lay
--   view.ReadAll()
--   view.Lay(most, empty)      puts everything in its place. most = how long the bar may be. Answers what Layout.Solve
--                              does: its length is that of the bar. view.solved keeps it, with swapped = true when
--                              an icon stands for a name the player wanted
--   view.FrameOf(id)           the button of an item, or nil
--   view.Clear()               nothing is shown any more
--
-- mouse = { enter(id, frame), leave(id, frame), click(id, frame, button), drag(id, frame, button), drop(id, frame) };
-- left out, the items take no mouse.
--
-- Frames cannot be thrown away, so each item keeps its button and each cell its pieces, and spare ones are hidden. Only
-- what changed is set again. A text that may be secret has a font string of its own: a secret stays on it.
--
-- A text in the color "BAD" is white on a red badge: thin red letters cannot be read on wood, leather or stone.
--
-- An upright bar has little width, so a text there wraps to at most three lines, and its height counts. A secret one
-- cannot be measured and stays on one line.
local _, ns = ...
if not ns.me then
    return
end

local IB, API = ns.InfoBar, ns.API

local WHITE = "Interface\\Buttons\\WHITE8X8"
local CELL_GAP, PART_GAP = 9, 4 -- between two cells of an item, between the pieces of a cell
local SECRET_WIDTH, BAR_WIDTH = 46, 44
local LINES = 3 -- the most lines of a text on an upright bar
-- The badge: its red, and what it has beside the text. White on it has a contrast of 6.2.
local BADGE, BADGE_PAD = { 0.75, 0.09, 0.11 }, 5
local ROUNDED = { { 0, 6 }, { 2, 2 }, { 6, 0 } } -- its corners: three boxes, each this much less wide and less high
local TEXT_PIXELS = { tiny = 10, small = 12, body = 13, head = 15, title = 18 } -- API.Text's own sizes

local function textSize(thick, upright)
    if upright then
        return "small"
    end
    return thick <= 17 and "tiny"
        or thick <= 25 and "small"
        or thick <= 34 and "body"
        or thick <= 46 and "head"
        or "title"
end

local function iconSize(thick, upright)
    local size = upright and thick * 0.4 or thick * 0.68
    return math.floor(math.max(10, math.min(upright and 28 or 40, size)))
end

-- ---------------------------------------------------------------------------------------------
-- Setting only what changed
-- ---------------------------------------------------------------------------------------------

local was = setmetatable({}, { __mode = "k" }) -- region -> what we set last

local function memory(region)
    was[region] = was[region] or {}
    return was[region]
end

local function setText(text, words)
    local last = memory(text)
    if last.words ~= words then
        last.words = words
        text:SetText(words)
    end
end

local function setColor(text, r, g, b)
    local last = memory(text)
    if last.r ~= r or last.g ~= g or last.b ~= b then
        last.r, last.g, last.b = r, g, b
        text:SetTextColor(r, g, b)
    end
end

local function sameCoords(a, b)
    return a == b or a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] and a[4] == b[4]
end

local function setIcon(texture, art, color)
    local last = memory(texture)
    local c = color or art.color
    local r, g, b = c and c[1] or 1, c and c[2] or 1, c and c[3] or 1
    local source = art.atlas or art.file
    if
        last.source ~= source
        or not sameCoords(last.coords, art.coords)
        or last.r ~= r
        or last.g ~= g
        or last.b ~= b
    then
        last.source, last.coords, last.r, last.g, last.b = source, art.coords, r, g, b
        IB.PaintIcon(texture, art, color)
    end
end

local function put(region, point, parent, x, y, width, height)
    local last = memory(region)
    if last.point ~= point or last.parent ~= parent or last.x ~= x or last.y ~= y then
        last.point, last.parent, last.x, last.y = point, parent, x, y
        region:ClearAllPoints()
        region:SetPoint(point, parent, point, x, y)
    end
    if width and last.width ~= width then
        last.width = width
        region:SetWidth(width)
    end
    if height and last.height ~= height then
        last.height = height
        region:SetHeight(height)
    end
    region:Show()
end

-- ---------------------------------------------------------------------------------------------
-- Cells
-- ---------------------------------------------------------------------------------------------

local function newCell(frame)
    return { frame = frame, texts = {} }
end

local PARTS = { "icon", "bar", "host" }

-- Hides what a cell has, but for the regions in keep. What stays is not hidden and shown again: a custom cell would
-- hear of it.
local function hideCell(cell, keep)
    for _, text in pairs(cell.texts) do
        if not (keep and keep[text]) then
            text:Hide()
        end
    end
    for _, name in ipairs(PARTS) do
        local region = cell[name]
        if region and not (keep and keep[region]) then
            region:Hide()
        end
    end
    for _, box in ipairs(not (keep and keep.badge) and cell.badge or {}) do
        box:Hide()
    end
end

-- Lays the badge behind a text.
local function putBadge(cell, text, width, height)
    if not cell.badge then
        cell.badge = {}
        for i = 1, #ROUNDED do
            local box = cell.frame:CreateTexture(nil, "BORDER")
            box:SetColorTexture(BADGE[1], BADGE[2], BADGE[3], 1)
            cell.badge[i] = box
        end
    end
    for i, less in ipairs(ROUNDED) do
        local box, last = cell.badge[i], memory(cell.badge[i])
        if last.text ~= text then
            last.text = text
            box:ClearAllPoints()
            box:SetPoint("CENTER", text, "CENTER")
        end
        if last.width ~= width or last.height ~= height then
            last.width, last.height = width, height
            box:SetSize(width - less[1], height - less[2])
        end
        box:Show()
    end
end

-- Outline and shadow as the player picked them for the bar. DaylightUI writes its own again when its font changes, so
-- each view.Set does this once more; pass = its number.
local function dress(text, effect, pass)
    local last = memory(text)
    if last.effect == effect and last.pass == pass then
        return
    end
    last.effect, last.pass = effect, pass
    local file, size, flags = text:GetFont()
    local want = (effect == "outline" or effect == "both") and "OUTLINE" or ""
    if file and flags ~= want then
        text:SetFont(file, size, want)
    end
    text:SetShadowColor(0, 0, 0, (effect == "shadow" or effect == "both") and 1 or 0)
end

-- A text that follows DaylightUI is another font string than one with an effect of ours, so none has to be undone.
local function textOf(cell, kind, size, bar, pass)
    local own = bar.textEffect ~= nil and bar.textEffect ~= "auto"
    local key = kind .. size .. (own and " own" or "")
    local text = cell.texts[key]
    if not text then
        text = API.Text(cell.frame, size, "CENTER")
        text:SetWordWrap(false)
        cell.texts[key] = text
    end
    if own then
        dress(text, bar.textEffect, pass)
    end
    return text
end

-- Not GetStringWidth: a text that was wrapped on an upright bar still has its width from there.
local function widthOf(text)
    local width = text:GetUnboundedStringWidth()
    return issecretvalue(width) and SECRET_WIDTH or math.ceil(width)
end

-- Lets a text wrap within room, or keeps it on one line without one. Answers how high it is then; line = one line.
local function heightOf(text, room, line)
    local last = memory(text)
    if last.wraps ~= (room ~= nil) then
        last.wraps = room ~= nil
        text:SetWordWrap(last.wraps)
        text:SetNonSpaceWrap(last.wraps) -- a word wider than the bar goes on in the next line
        text:SetMaxLines(last.wraps and LINES or 0)
    end
    if not room then
        return line
    elseif last.width ~= room then
        last.width = room
        text:SetWidth(room)
    end
    local height = text:GetStringHeight()
    if issecretvalue(height) then
        return line
    end
    return math.max(line, math.min(LINES * line, math.ceil(height)))
end

function IB.NewView(parent, mouse)
    local view = {}
    local bar, pass = { height = 24, upright = false }, 0
    local sections, pieces, colors = {}, {}, API.Colors()
    local current = {} -- the ids that are on this bar now; pieces also has those that were

    local function ink(color, default)
        local c = type(color) == "table" and color or colors[color] or colors[default]
        return c[1], c[2], c[3]
    end

    -- Takes in what one cell shows. The pieces that show, in order, are in cell.full and, with an icon in place of
    -- words, in cell.short: { region, width, height, words, auto }. words = a text, whose height is its font's.
    -- auto = as wide as its text, so no width is set: the game could then measure the cut text the next time.
    local function fill(id, cell, data, icon, label)
        local thick, upright = bar.height, bar.upright
        local size = textSize(thick, upright)
        local tall, room = TEXT_PIXELS[size] + 2, upright and thick - 4 or nil
        local full, short = {}, {}
        cell.full, cell.short = full, short
        if data.custom then
            if not cell.host then
                cell.host = CreateFrame("Frame", nil, cell.frame)
            end
            local host = cell.host
            local ok, width, height = ns.Try(data.custom, host, upright and 20 or thick, room)
            if not ok then
                IB.BreakItem(id)
                return
            end
            width = math.ceil(type(width) == "number" and width or room or 120)
            height = math.ceil(type(height) == "number" and height or upright and 20 or thick)
            full[1] = { host, room and math.min(room, width) or width, height }
            short[1] = full[1]
            return
        end

        local function add(part, always)
            if always ~= "short" then
                full[#full + 1] = part
            end
            if always then
                short[#short + 1] = part
            end
        end
        local dim = data.dim == true
        if data.icon ~= nil then
            icon = data.icon
        end
        local hushed = issecretvalue(data.label)
        if hushed or data.label ~= nil then
            label = data.label
        end
        local style = IB.ItemGet(id, "iconStyle")
        local art = icon and IB.IconArt(icon, style)
        local words = (hushed or label) and (IB.ItemGet(id, "show") == "label" or not art)
        if art then
            cell.icon = cell.icon or cell.frame:CreateTexture(nil, "ARTWORK")
            local own = style == "solid" and (art.solidColor or IB.ItemGet(id, "iconColor")) or nil
            setIcon(cell.icon, art, own)
            cell.icon:SetAlpha(dim and 0.5 or 1)
            local edge = iconSize(thick, upright)
            add({ cell.icon, edge, edge }, words and "short" or true)
        end
        if words then
            local text = textOf(cell, hushed and "secret label" or "label", upright and "tiny" or size, bar, pass)
            if hushed then
                text:SetText(label) -- alone: nothing may be joined to it, and it cannot be measured
            else
                setText(text, upright and tostring(label) or label .. ":")
            end
            setColor(text, ink("LABEL"))
            local high = upright and TEXT_PIXELS.tiny + 2 or tall
            if not hushed then
                high = heightOf(text, room, high)
            end
            local wide = room or hushed and SECRET_WIDTH or widthOf(text)
            add({ text, wide, high, words = true, auto = not room and not hushed })
        end
        local value, secret = data.text, false
        if issecretvalue(value) then
            secret = true
        elseif value == nil and (issecretvalue(data.secret) or data.secret ~= nil) then
            value, secret = data.secret, true
        end
        if secret then
            local text = textOf(cell, "secret", size, bar, pass)
            text:SetText(value)
            setColor(text, ink(dim and "OFF" or data.color, "VALUE"))
            add({ text, room or SECRET_WIDTH, tall, words = true }, true)
        elseif value ~= nil and value ~= "" then
            local text = textOf(cell, "text", size, bar, pass)
            setText(text, tostring(value))
            local badge = data.color == "BAD" and not dim
            if badge then
                setColor(text, 1, 1, 1)
            else
                setColor(text, ink(dim and "OFF" or data.color, "VALUE"))
            end
            local high = heightOf(text, room, tall)
            local part = { text, room or widthOf(text), high, words = true, auto = not room }
            if badge then
                local wide = widthOf(text) + 2 * BADGE_PAD
                part.badge =
                    { room and math.min(thick - 2, wide) or wide, room and high + 2 or math.min(thick - 2, high + 2) }
                part.pad = room and 1 or BADGE_PAD -- along the bar, on both sides
                if room then
                    part[3] = high + 2
                else
                    part[2] = wide
                end
            end
            add(part, true)
        end
        if data.bar then
            if not cell.bar then
                cell.bar = CreateFrame("StatusBar", nil, cell.frame)
                cell.bar:SetStatusBarTexture(WHITE)
                local back = cell.bar:CreateTexture(nil, "BACKGROUND")
                back:SetAllPoints(cell.bar)
                back:SetColorTexture(0, 0, 0, 0.45)
            end
            local most = data.bar.max
            if not issecretvalue(most) and (type(most) ~= "number" or most <= 0) then
                most = 1
            end
            cell.bar:SetMinMaxValues(0, most)
            cell.bar:SetValue(data.bar.value)
            if data.bar.color then
                cell.bar:SetStatusBarColor(ink(data.bar.color, "VALUE"))
            else
                cell.bar:SetStatusBarColor(API.Accent())
            end
            local wide, high = room and room - 6 or BAR_WIDTH, upright and 5 or math.max(4, math.floor(thick * 0.28))
            add({ cell.bar, wide, high }, true)
        end
        return art ~= nil and words -- true: without room the icon takes the place of the name
    end

    -- How long an item is along the bar.
    local function total(piece, which)
        local sum, count = 0, 0
        for i = 1, piece.count do
            local length = 0
            for k, part in ipairs(piece.cells[i][which] or {}) do
                length = length + part[bar.upright and 3 or 2] + (k > 1 and PART_GAP or 0)
            end
            if length > 0 then
                sum = sum + length + (count > 0 and CELL_GAP or 0)
                count = count + 1
            end
        end
        return sum
    end

    local function newPiece(id)
        local frame = CreateFrame("Button", nil, parent)
        local piece = { id = id, frame = frame, cells = {}, count = 0, size = 0, small = 0 }
        frame:EnableMouse(mouse ~= nil)
        if mouse then
            frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            frame:RegisterForDrag("LeftButton", "RightButton")
            for script, name in pairs({
                OnEnter = "enter",
                OnLeave = "leave",
                OnClick = "click",
                OnDragStart = "drag",
                OnDragStop = "drop",
            }) do
                frame:SetScript(script, function(self, button)
                    mouse[name](id, self, button)
                end)
            end
        end
        return piece
    end

    function view.Read(id)
        local piece = current[id] and pieces[id]
        if not piece then
            return false
        end
        local size, small = piece.size, piece.small
        local list, icon, label = IB.Read(id)
        piece.count, piece.swaps = #list, false
        for i, data in ipairs(list) do
            piece.cells[i] = piece.cells[i] or newCell(piece.frame)
            if fill(id, piece.cells[i], data, i == 1 and icon or nil, i == 1 and label or nil) then
                piece.swaps = true
            end
        end
        for i = #list + 1, #piece.cells do
            hideCell(piece.cells[i])
        end
        piece.size, piece.small = total(piece, "full"), total(piece, "short")
        if piece.size == size and piece.small == small then
            view.Arrange(id)
            return false
        end
        return true
    end

    function view.ReadAll()
        colors = API.Colors()
        for _, section in ipairs(sections) do
            for _, id in ipairs(section.ids) do
                view.Read(id)
            end
        end
    end

    -- Puts an item's pieces beside each other, or below each other on an upright bar.
    function view.Arrange(id)
        local piece = pieces[id]
        local compact = view.solved ~= nil and view.solved.compact
        local at, first = 0, true
        for i = 1, piece.count do
            local cell = piece.cells[i]
            local parts, keep = cell[compact and "short" or "full"] or {}, {}
            for _, part in ipairs(parts) do
                keep[part[1]] = true
                keep.badge = keep.badge or part.badge ~= nil
            end
            hideCell(cell, keep)
            if parts[1] then
                at = at + (first and 0 or CELL_GAP)
                first = false
            end
            for k, part in ipairs(parts) do
                at = at + (k > 1 and PART_GAP or 0)
                local region, width, height = part[1], part[2], part[3]
                local set = part.auto and 0 or width -- 0 = as wide as the text
                local pad = part.pad or 0
                if bar.upright then
                    put(region, "TOP", piece.frame, 0, -at - pad, set, not part.words and height or nil)
                    at = at + height
                else
                    put(region, "LEFT", piece.frame, at + pad, 0, set, not part.words and height or nil)
                    at = at + width
                end
                if part.badge then
                    putBadge(cell, region, part.badge[1], part.badge[2])
                end
            end
        end
    end

    function view.Set(newBar, places)
        bar, pass = newBar, pass + 1
        sections, current = {}, {}
        for _, section in ipairs(IB.SECTIONS) do
            if bar.sections[section] then
                local ids = places[section] or {}
                sections[#sections + 1] = { id = section, ids = ids }
                for _, id in ipairs(ids) do
                    current[id] = true
                    pieces[id] = pieces[id] or newPiece(id)
                end
            end
        end
        for id, piece in pairs(pieces) do
            if not current[id] then
                piece.frame:Hide()
            end
        end
        view.ReadAll()
    end

    function view.Lay(most, empty)
        local list = {}
        for i, section in ipairs(sections) do
            local items = {}
            for _, id in ipairs(section.ids) do
                local piece = pieces[id]
                if piece.size > 0 then
                    items[#items + 1] = { id = id, size = piece.size, small = piece.small }
                else
                    piece.frame:Hide() -- nothing to show now
                end
            end
            list[i] = { id = section.id, items = items }
        end
        local solved = IB.Layout.Solve({ sections = list, length = most, fit = bar.width == "fit", empty = empty })
        view.solved = solved
        for _, section in ipairs(list) do
            for _, item in ipairs(section.items) do
                local id = item.id
                local frame, at, size = pieces[id].frame, solved.at[id], solved.size[id]
                if not at or size <= 0 then
                    frame:Hide()
                else
                    if bar.upright then
                        put(frame, "TOPLEFT", parent, 0, -at, bar.height, size)
                    else
                        put(frame, "TOPLEFT", parent, at, 0, size, bar.height)
                    end
                    view.Arrange(id)
                    solved.swapped = solved.swapped or solved.compact and pieces[id].swaps
                end
            end
        end
        return solved
    end

    function view.FrameOf(id)
        return current[id] and pieces[id].frame or nil
    end

    function view.Clear()
        sections, current = {}, {}
        view.solved = nil
        for _, piece in pairs(pieces) do
            piece.frame:Hide()
        end
    end

    return view
end
