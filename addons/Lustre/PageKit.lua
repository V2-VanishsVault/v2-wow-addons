-- What Lustre's options pages are made of (ADR-0106, ADR-0109, ADR-0110): the live example that stays in sight above
-- the page, with its line, and the rows: the dropdown at the top, a switch, and tiles to click. GradientPage.lua,
-- TexturePage.lua, BorderPage.lua and PortraitPage.lua say what goes into them. The drawing is ours; colors, texts,
-- buttons and the switch come from DaylightUI's API, so the cards fit the page.
--
-- The rows here are "custom" rows. DaylightUI builds a row once and calls update on every
-- refresh, also while something is being written, and builds the same row again on another frame for its
-- search results. So each view is made from the frame it gets, and update only reads.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API = ns.API
local Kit = {}
ns.PageKit = Kit

local ROW_HEIGHT, PAD, GAP = 30, 14, 8 -- as DaylightUI's rows
local HEAD_HEIGHT, CHECK = 22, 14
local LABEL_GAP = 14 -- the least between a row's name and what stands behind it
local TWO_LINES = 44 -- a row whose words stand below its name
local LEAST_WIDTH = 180 + 2 * PAD -- a row is never drawn narrower: its parent may have no size yet
Kit.PAD, Kit.GAP, Kit.STRIP_HEIGHT = PAD, GAP, 14

-- ---------------------------------------------------------------------------------------------
-- Drawing colors
-- ---------------------------------------------------------------------------------------------

local newCanvas, blend = ns.Tints.Canvas, ns.Tints.Blend

--- A line around a rectangle: the gradient runs along the top and the bottom, its ends are the sides.
function Kit.Outline(canvas, colors, left, top, width, height, thick, alpha)
    blend(canvas, colors, left, top, width, thick, { alpha = alpha })
    blend(canvas, colors, left, top + height - thick, width, thick, { alpha = alpha })
    local first = colors == "accent" and colors or { colors[1] }
    local last = colors == "accent" and colors or { colors[#colors] }
    blend(canvas, first, left, top + thick, thick, height - 2 * thick, { alpha = alpha })
    blend(canvas, last, left + width - thick, top + thick, thick, height - 2 * thick, { alpha = alpha })
end

-- ---------------------------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------------------------

function Kit.Text(parent, size, color)
    local out = API.Text(parent, size)
    local c = API.Colors()[color]
    out:SetTextColor(c[1], c[2], c[3])
    return out
end

local refreshAsked = false
local function refreshSoon()
    if not refreshAsked then
        refreshAsked = true
        C_Timer.After(0, function()
            refreshAsked = false
            API.RefreshOptions()
        end)
    end
end

-- A custom row. make(view, host) builds it once; view.Draw(width) draws it for a width and returns its
-- height. Drawn again when the options window changes size; when that changes its height, the page is
-- laid out again. A hidden row is not drawn at all: DaylightUI updates those too.
--
-- The width is the parent's, as in DaylightUI's own text rows: a row takes its width from anchors, and the
-- game works those out a frame later. DaylightUI calls update before it sizes the card and height after,
-- so height draws again when the width is another one; else the page would open too tall and then jump.
local function widthOf(row)
    local parent = row:GetParent()
    local width = parent and parent:GetWidth()
    if type(width) ~= "number" or width <= 0 then
        width = row:GetWidth() or 0
    end
    return width
end

--- make(view, host), hidden() = true while the row is not on the page.
function Kit.Row(label, search, make, hidden)
    local views = setmetatable({}, { __mode = "k" }) -- by row frame: nothing is written onto DaylightUI's
    local function draw(view, width)
        if hidden and hidden() then
            view.width = 0 -- so that it is drawn when it comes back
            return false
        end
        view.width = width
        local height = view.Draw(math.max(width, LEAST_WIDTH))
        local changed = height ~= view.height
        view.height = height
        return changed
    end
    return {
        type = "custom",
        label = label,
        search = search,
        hidden = hidden,
        build = function(row)
            local host = CreateFrame("Frame", nil, row)
            host:SetAllPoints(row)
            local view = { width = 0, height = ROW_HEIGHT }
            views[row] = view
            make(view, host)
            host:SetScript("OnSizeChanged", function(_, width)
                if math.abs(width - view.width) >= 1 and draw(view, width) then
                    refreshSoon()
                end
            end)
        end,
        update = function(row)
            draw(views[row], widthOf(row))
        end,
        height = function(row)
            local view = views[row]
            if not view then
                return ROW_HEIGHT
            end
            local width = widthOf(row)
            if width > 0 and math.abs(width - view.width) >= 1 then
                draw(view, width)
            end
            return view.height
        end,
    }
end

function Kit.Line(host)
    local rule = API.Rule(host)
    rule:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, 0)
    rule:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, 0)
end

--- The name of a row. control = what stands at its right end: a name too long for the room before it is cut there and
--- never runs under it.
function Kit.Label(host, words, control)
    local out = Kit.Text(host, "body", "TEXT")
    out:SetPoint("LEFT", host, "LEFT", PAD, 0)
    if control then
        out:SetPoint("RIGHT", control, "LEFT", -LABEL_GAP, 0)
        out:SetJustifyH("LEFT")
        out:SetWordWrap(false)
    end
    out:SetText(words)
    return out
end

-- How wide a text is by itself, whatever room it has.
local function wordsWide(text)
    return math.ceil(text:GetUnboundedStringWidth())
end

--- The dropdown at the top: what the rest of the card is about. o = { label, search, choices() -> { { id,
--- label } }, current() -> one of them or nil, choose(id), nothing = the words when there is none, hidden }.
function Kit.MenuRow(o)
    return Kit.Row(o.label, o.search, function(view, host)
        local button = API.Button(host, "", 26)
        button:SetWidth(230)
        Kit.Label(host, o.label, button)
        button:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
        button.text:ClearAllPoints()
        button.text:SetPoint("LEFT", button, "LEFT", 12, 0)
        button.text:SetPoint("RIGHT", button, "RIGHT", -26, 0)
        button.text:SetJustifyH("LEFT")
        button.text:SetWordWrap(false)
        API.Icon(button, "ui-chevron.png", 10):SetPoint("RIGHT", button, "RIGHT", -10, 0)
        button:SetScript("OnClick", function(self)
            local keys, words = {}, {}
            for i, choice in ipairs(o.choices()) do
                keys[i], words[choice.id] = choice.id, choice.label
            end
            local chosen = o.current()
            if chosen then
                API.Menu(self, keys, words, chosen.id, o.choose, 230)
            end
        end)
        function view.Draw()
            local chosen = o.current()
            button.text:SetText(chosen and chosen.label or o.nothing)
            return ROW_HEIGHT
        end
    end, o.hidden)
end

local LEAST_TALL = 96 -- the least an example takes, so that a line that comes or goes seldom moves the page
local BESIDE, SPACE = 180, 20 -- the least width for words beside the picture, and the space between them
local HINT = "A live example. It shows each change at once."
local BROKEN =
    "An error in Lustre stopped this example. Your error catcher has the report, such as Lightning Bug (/lbug)."

-- What fn answers, or nil after an error, which the error handler has then.
local function ask(fn)
    local ok, value = ns.Try(fn)
    return ok and value or nil
end

--- The live example of a page. DaylightUI keeps it above the part that scrolls (its API.md, "A live sample above your
--- page"). Gives the function for the page's `sample`; a page file puts it in ns.Samples, Core/Plugin.lua hands it on.
--- The picture stands at the left. Beside it, or below it when there is no room: what it is about, what it shows in
--- words, and a line that says why it may not show in game, with a button when something can be done about it.
---
--- DaylightUI hides the frame when the page is left, on a search and when the window closes, so what turns in it
--- rests. It calls Refresh on every refresh of the page and at every new size of the window.
---
--- o:
---   title()             what the example is about: the choice under "Settings for"
---   wraps               true for a title that may take two lines
---   wide(width, room)   how wide the picture is
---   make(stage, canvas) builds it once and gives draw(wide, room), which draws it from the stage's top left corner
---                       and returns its height and the words. After an error the words stay, and say so.
---   reason()            { text, button, fix } or nil
---   hidden()            true while the page has no example
---   onHide()            the example is out of sight
function Kit.Sample(o)
    return function(parent)
        local host = CreateFrame("Frame", nil, parent)
        host:SetScript("OnHide", o.onHide)
        local stage = CreateFrame("Frame", nil, host)
        local canvas = newCanvas(stage)
        local made, draw = ns.Try(o.make, stage, canvas)
        local title = Kit.Text(host, "body", "TITLE")
        title:SetWordWrap(o.wraps == true)
        local word = Kit.Text(host, "small", "LABEL")
        word:SetWordWrap(true)
        local why = Kit.Text(host, "small", "WARN")
        why:SetWordWrap(true)
        local button = API.Button(host, "", 24)
        local reason
        button:SetScript("OnClick", function()
            if reason and reason.fix then
                reason.fix()
            end
        end)

        -- Puts a text at a place, as wide as there is room. Returns where the next one starts.
        local function put(text, words, left, top, width)
            text:ClearAllPoints()
            text:SetPoint("TOPLEFT", host, "TOPLEFT", left, -top)
            text:SetWidth(width)
            text:SetText(words)
            return top + math.max(12, math.ceil(text:GetStringHeight()))
        end

        local function refresh(width, room)
            if o.hidden and o.hidden() then
                return 0
            end
            local wide = math.min(width, o.wide(width, room))
            local ok, tall, words = made, 0, BROKEN
            if made then
                ok, tall, words = ns.Try(draw, wide, room)
            end
            canvas.Done()
            stage:SetShown(ok) -- never half a picture
            if not ok then
                tall, words = 0, BROKEN
            end

            reason = ask(o.reason)
            local left, side, top = wide + SPACE, width - wide - SPACE, 0
            local beside = side >= BESIDE
            if not beside then
                left, side, top = 0, width, tall + (tall > 0 and 6 or 0)
            end
            top = put(title, ask(o.title) or "", left, top, side) + 4
            top = put(word, words, left, top, side)
            why:SetShown(reason ~= nil)
            button:SetShown(reason ~= nil and reason.button ~= nil)
            if reason then
                top = put(why, reason.text, left, top + 6, side)
                if reason.button then
                    button.text:SetText(reason.button)
                    button:SetWidth(math.min(side, math.ceil(button.text:GetStringWidth()) + 24))
                    button:ClearAllPoints()
                    button:SetPoint("TOPLEFT", host, "TOPLEFT", left, -(top + 5))
                    top = top + 5 + 24
                end
            end

            local height = math.max(LEAST_TALL, tall, top)
            stage:SetSize(wide, math.max(1, tall))
            stage:ClearAllPoints()
            stage:SetPoint("TOPLEFT", host, "TOPLEFT", 0, beside and -math.floor((height - tall) / 2) or 0)
            host:SetSize(width, height)
            return height
        end
        return { frame = host, Refresh = refresh, hint = HINT }
    end
end

--- Puts a card on one of our pages. DaylightUI leaves a bad row out with no more than a line in chat, so what is wrong
--- also goes to the error handler (ns.CheckRows). An error in a row's hidden or disabled would stop the whole options
--- window from drawing: it is passed on too, and the row is hidden, or grayed out.
function Kit.AddCard(page, card)
    for _, item in ipairs(card.items) do
        for _, name in ipairs({ "hidden", "disabled" }) do
            local fn = item[name]
            if type(fn) == "function" then
                item[name] = function(...)
                    local ok, answer = ns.Try(fn, ...)
                    return not ok or not not answer
                end
            end
        end
    end
    ns.CheckRows(page, card.items)
    if ns.me.AddOptionsGroup(page, card) == false then
        ns.Report("Lustre: DaylightUI did not take the card " .. tostring(card.label) .. " for " .. page)
    end
end

--- A switch with a few words beside its name. o = { label, search, state() -> on, whether it can be clicked,
--- the words; click(), at = where the words start (130), hidden }. Rows with one `at` line up. Behind a longer name the
--- words start later, and where that leaves too little room for them they stand below it.
function Kit.SwitchRow(o)
    return Kit.Row(o.label, o.search, function(view, host)
        Kit.Line(host)
        local switch = API.Switch(host)
        switch:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
        switch:SetScript("OnClick", o.click)
        local label = Kit.Label(host, o.label)
        label:SetWordWrap(false)
        local note = Kit.Text(host, "small", "LABEL")
        note:SetWordWrap(false)
        function view.Draw(width)
            local on, usable, words = o.state()
            note:SetText(words)
            switch.SetOn(on)
            switch:SetEnabled(usable)
            switch:SetAlpha(usable and 1 or 0.4)

            local ends = width - PAD - switch:GetWidth() - LABEL_GAP -- where the switch wants its room
            local start = math.max(o.at or 130, PAD + wordsWide(label) + LABEL_GAP)
            local below = start + wordsWide(note) > ends
            label:ClearAllPoints()
            note:ClearAllPoints()
            if below then
                label:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -7)
                note:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -25)
            else
                label:SetPoint("LEFT", host, "LEFT", PAD, 0)
                note:SetPoint("LEFT", host, "LEFT", start, 0)
            end
            return below and TWO_LINES or ROW_HEIGHT
        end
    end, o.hidden)
end

--- Draws a tile's strip: pieces = lists of colors side by side, or nil for an empty one. The same table at the
--- same width is not drawn again.
function Kit.Strips(item, pieces, each)
    if item.each == each and item.pieces == pieces then
        return
    end
    item.each, item.pieces = each, pieces
    local room = each - 12
    if not pieces then
        Kit.Outline(item.canvas, { API.CardColors().line }, 6, 6, room, Kit.STRIP_HEIGHT, 1)
    end
    for k, colors in ipairs(pieces or {}) do
        local left = math.floor(room * (k - 1) / #pieces)
        local right = math.floor(room * k / #pieces)
        blend(item.canvas, colors, 6 + left, 6, right - left, Kit.STRIP_HEIGHT)
    end
    item.canvas.Done()
end

-- One tile: a button with a name at its foot and a checkmark. The rest of it is paint's (see TileRow).
local function newTile(host, height)
    local surfaces = API.CardColors()
    local button = CreateFrame("Button", nil, host)
    button:SetHeight(height)
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(button)
    local over = false
    local item = { button = button, canvas = newCanvas(button) }
    function item.Paint()
        local c = item.picked and surfaces.cardLit or over and surfaces.controlHover or surfaces.control
        back:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
    end
    button:SetScript("OnClick", function()
        item.tile.click()
    end)
    button:SetScript("OnEnter", function()
        over = true
        item.Paint()
    end)
    button:SetScript("OnLeave", function()
        over = false
        item.Paint()
    end)
    item.name = Kit.Text(button, "small", "TEXT")
    item.name:SetWordWrap(false)
    item.name:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 6, 5)
    item.name:SetPoint("RIGHT", button, "RIGHT", -(CHECK + 8), 0)
    item.check = button:CreateTexture(nil, "OVERLAY")
    item.check:SetAtlas("common-icon-checkmark")
    item.check:SetSize(CHECK, CHECK)
    item.check:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -5, 4)
    return item
end

--- Tiles in as many columns as fit. o:
---   label, search, title (words above the tiles, or nil), hidden
---   tiles    a list of { name, click, ... }, or a function that gives it while the page is drawn
---   state()  the index of the tile with the checkmark (or nil), and whether they can be clicked
---   width, height, columns = the least a tile needs, its height, the most columns (180, 42 and 4)
---   paint(item, tile, each)  draws a tile's picture, each = its width; item.canvas is its pool of textures, and
---            what paint makes it keeps on item. Left out: a tile of words only.
function Kit.TileRow(o)
    local least, tall, most = o.width or 180, o.height or 42, o.columns or 4
    return Kit.Row(o.label, o.search, function(view, host)
        Kit.Line(host)
        local head = 8
        if o.title then
            local heading = Kit.Text(host, "body", "TITLE")
            heading:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -8)
            heading:SetText(o.title)
            head = 8 + HEAD_HEIGHT
        end
        local made = {}
        local function fill(tiles)
            for i, tile in ipairs(tiles) do
                made[i] = made[i] or newTile(host, tall)
                made[i].tile = tile
                made[i].name:SetText(tile.name)
                made[i].button:Show()
            end
            for i = #tiles + 1, #made do
                made[i].button:Hide()
            end
            return #tiles
        end
        local count = type(o.tiles) == "table" and fill(o.tiles)

        function view.Draw(full)
            local width = full - 2 * PAD
            local shown = count or fill(o.tiles())
            local columns = math.floor((width + GAP) / (least + GAP))
            columns = math.max(1, math.min(most, columns))
            local each = math.floor((width - GAP * (columns - 1)) / columns)
            local picked, on = o.state()
            for i = 1, shown do
                local item = made[i]
                local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
                item.button:ClearAllPoints()
                item.button:SetPoint(
                    "TOPLEFT",
                    host,
                    "TOPLEFT",
                    PAD + column * (each + GAP),
                    -(head + row * (tall + GAP))
                )
                item.button:SetWidth(each)
                if o.paint then
                    o.paint(item, item.tile, each)
                end
                item.picked = picked == i
                item.check:SetShown(item.picked)
                item.button:SetEnabled(on)
                item.button:SetAlpha(on and 1 or 0.4)
                item.Paint()
            end
            return head + math.ceil(shown / columns) * (tall + GAP) + (8 - GAP)
        end
    end, o.hidden)
end
