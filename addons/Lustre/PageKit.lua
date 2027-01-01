-- What Lustre's options pages are made of (ADR-0106, ADR-0109, ADR-0110): the live example that stays in sight above
-- the page, with its line, and the rows: the dropdown at the top, a switch, and tiles to click. GradientPage.lua,
-- TexturePage.lua, BorderPage.lua and PortraitPage.lua say what goes into them. The drawing is ours; colors, texts,
-- buttons and the switch come from DaylightUI's API, so the cards fit the page.
--
-- The rows here are "custom" rows. DaylightUI builds a row once and calls update on every
-- refresh, also while something is being written, and builds the same row again on another frame for its
-- search results. So each view is made from the frame it gets, and update only reads.
--
-- HOW TO USE IT (ADR-0196: our pages follow DaylightUI's conventions). The model is Weather/Page.lua.
--
-- 1. A plain setting of ours is a row of DaylightUI's. It has the arrow, Undo, light, tooltip, sound and controller by
--    itself. The default comes from Core/Plugin.lua, and key, label and desc are needed:
--        add(Kit.Toggle({ key = "weather.on", label = "...", desc = "..." }))
--        add(Kit.Slider({ key = ..., label = ..., desc = ..., min = 0.2, max = 1, step = 0.05, unit = "%" }))
--        add(Kit.Dropdown({ key = ..., label = ..., desc = ..., list = { { id = "real", label = "..." }, ... } }))
--    All three also take search, disabled(get) and hidden(get). Units: see Kit.UNITS.
--    Such a row only saves. When more must happen, listen for the change with ns.OnSetting, or with me.On
--    ("SettingChanged") when it may not wait for the end of a fight. When a pick does more than save one value (it
--    moves a frame, loads a pack, writes DaylightUI's settings), stay with Kit.MenuRow or Kit.SwitchRow.
-- 2. Rows of our own: Kit.MenuRow, Kit.SwitchRow, Kit.TileRow, or Kit.Row for anything else. All take, besides what
--    stands at each:
--        desc       the explanation, a tooltip under the mouse: words, or a function that gives them
--        changed()  true while the setting is not at its default, and reset(), which puts it back: the round arrow
--                   shows. page.Resets(o, key, ...) of LookEdits.lua fills in both. Never for a "Settings for" picker,
--                   it is no setting. In tiles the arrow stands behind the title, so they need one
--        spread     true when reset writes over several frames: DaylightUI's Undo then does not list it
--        key        what search jumps to. Left out, it is made from the label
--    A view of a Kit.Row can call view.Arrow(usable) in its Draw, once it gave view.PlaceArrow, a function that puts
--    the arrow in its place; Kit.Dim(region, off) dims a part.
-- 3. Words in a row only say why it cannot be used: the third answer of state(), or the second of a menu's usable().
--    Everything else is desc. (Words are still shown for a row that can be used, for the pages from before.)
-- 4. Save with page.Save or page.Around of LookEdits.lua. They run inside Kit.Record, so Ctrl+Z takes the click back
--    as one step, also when it changes settings of ours and of DaylightUI's. What saves with ns.Set is not listed
--    there; wrap it: Kit.Record(function() ... end). Do not wrap what writes over several frames (GradientPlaces.lua):
--    only its first write would be taken back. Write each setting once in one click: a step with two writes is dropped.
-- 5. The first row of a page: add(Kit.ChangedRow(PAGE)), the line that says how many settings are changed.
-- 6. Kit.AddCard(PAGE, { label = ..., items = items }). It makes the keys differ and reports rows that are wrong.
-- 7. Draw again with Kit.Refresh, not API.RefreshOptions: inside Kit.Record it waits for the end.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, me = ns.API, ns.me
local MODULE = "Lustre" -- the name our settings are saved under
local Kit = {}
ns.PageKit = Kit

local ROW_HEIGHT, PAD, GAP = 30, 14, 8 -- as DaylightUI's rows
local HEAD_HEIGHT, CHECK = 22, 14
local LABEL_GAP = 14 -- the least between a row's name and what stands behind it
local TWO_LINES = 44 -- a row whose words stand below its name
local LEAST_WIDTH = 180 + 2 * PAD -- a row is never drawn narrower: its parent may have no size yet
local OFF_ALPHA = 0.35 -- a row that cannot be used, as DaylightUI's
local ARROW, ARROW_GAP = 16, 10 -- the reset arrow, and the room between it and the control
local REASON = 18 -- the line above tiles that says why they cannot be used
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

-- ---------------------------------------------------------------------------------------------
-- A click, and DaylightUI's Undo
-- ---------------------------------------------------------------------------------------------

-- DaylightUI's Undo button and Ctrl+Z list only what ran inside DaylightUI.Options.Undo.Run, an internal (ADR-0196).
-- Without it, or after an error in it, everything is saved all the same.
local acting -- the row whose click runs now, as DaylightUI made it: it holds .page and .item
local depth, refreshLater = 0, false
local stale = true -- a setting may have changed since ChangedRow counted

--- Redraws the page, after the click that is being recorded.
function Kit.Refresh()
    if depth > 0 then
        refreshLater = true
    else
        API.RefreshOptions()
    end
end

local function undoOf()
    local options = ns.DUI.Options
    local undo = type(options) == "table" and options.Undo
    if type(undo) == "table" and type(undo.Run) == "function" then
        return undo, options
    end
end

-- The page in DaylightUI's window, for a click that is on no row of the kit: a plain button, or the live example.
local function shownPage(options)
    local panel = ns.DUI.OptionsPanel
    if type(panel) == "table" and type(panel.Current) == "function" and type(options.GetPage) == "function" then
        local id = panel.Current()
        return id and options.GetPage(id) or nil
    end
end

local function recorded(run, kind, row)
    local undo, options = undoOf()
    local page = undo and (row and row.page or shownPage(options))
    if type(page) == "table" then
        undo.Run(page, row and row.item or nil, kind, run)
    end
end

--- Runs fn, which saves something, as one action of the player's: DaylightUI's Undo takes all of it back in one step.
--- Inside another Kit.Record it is part of that one. kind = "button", or "reset" for a row put back to its default.
function Kit.Record(fn, kind)
    local ran = false
    local function run()
        ran = true
        ns.Try(fn) -- an error is ours to report, not DaylightUI's
    end
    depth = depth + 1
    ns.Try(recorded, run, kind or "button", acting)
    if not ran then
        run()
    end
    depth, stale = depth - 1, true
    if depth == 0 and refreshLater then
        refreshLater = false
        API.RefreshOptions()
    end
end

--- Tells DaylightUI's Undo button that its list may be another one now.
function Kit.UndoChanged()
    local undo = undoOf()
    if undo and type(undo.onChange) == "function" then
        ns.Try(undo.onChange)
    end
end

-- Runs fn(...), what a click on that row does. Kit.Record inside it then knows the row.
local function act(row, fn, ...)
    local was = acting
    acting, stale = row, true
    ns.Try(fn, ...)
    acting = was
end

-- ---------------------------------------------------------------------------------------------
-- What all rows of ours have: light, tooltip, arrow
-- ---------------------------------------------------------------------------------------------

-- What fn answers, or nil after an error, which the error handler has then.
local function ask(fn)
    local ok, value = ns.Try(fn)
    return ok and value or nil
end

function Kit.Dim(region, off)
    region:SetAlpha(off and OFF_ALPHA or 1)
end

local function tooltip(owner, name, desc)
    if type(desc) == "function" then
        desc = ask(desc)
    end
    local title, text = API.Colors().TITLE, API.Colors().TEXT
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(name, title[1], title[2], title[3])
    if desc and desc ~= "" then
        GameTooltip:AddLine(desc, text[1], text[2], text[3], true)
    end
    GameTooltip:Show()
end

local function hideTooltip(owner)
    if GameTooltip:IsOwned(owner) then
        GameTooltip:Hide()
    end
end

-- The light and the tooltip of a row. view.Follow(frame, tip) keeps them while the mouse is on a part of the row that
-- takes the mouse itself; tip() = true shows a tooltip of its own instead, tip = false shows none.
local function addFeel(view, host, label, o)
    local light
    local function enter(tip)
        if o.light and not light then
            light = host:CreateTexture(nil, "BACKGROUND")
            light:SetAllPoints(host)
            light:SetColorTexture(1, 1, 1, 0.03)
            light:Hide()
        end
        if light then
            API.Light(light, true)
        end
        if tip ~= false and not (tip and tip()) and o.desc then
            tooltip(host, label, o.desc)
        end
    end
    local function leave()
        if not host:IsMouseOver() then
            if light then
                API.Light(light, false)
            end
            hideTooltip(host)
        end
    end
    host:EnableMouse(true)
    host:SetScript("OnEnter", function()
        enter()
    end)
    host:SetScript("OnLeave", leave)
    host:SetScript("OnHide", function() -- the page was left under the mouse
        if light then
            API.Light(light, false, true)
        end
        hideTooltip(host)
    end)
    function view.Follow(frame, tip)
        frame:HookScript("OnEnter", function()
            enter(tip)
        end)
        frame:HookScript("OnLeave", leave)
    end
end

-- view.Arrow(usable): shows the round arrow while the row is changed and can be used, and makes it the first time. It
-- is DaylightUI's picture and button (API.IconButton). place(arrow) puts it where it belongs.
local function addArrow(view, host, o, place)
    local arrow, shown
    local function fade(alpha)
        arrow:SetAlpha(alpha)
    end
    local function gone()
        if not shown then
            arrow:Hide()
        end
    end
    local function spin(angle)
        arrow.icon:SetRotation(angle)
    end
    local function click()
        if type(arrow.icon) == "table" and API.MotionOn() then
            me.Tween(arrow.icon, 0, math.pi, "FAST", spin, function()
                spin(0)
            end)
        end
        act(view.row, function()
            if o.spread then
                o.reset()
            else
                Kit.Record(o.reset, "reset")
            end
        end)
        Kit.Refresh()
    end
    function view.Arrow(usable)
        local on = usable and ask(o.changed) == true
        if on == (shown == true) then
            return
        end
        if not arrow then
            arrow = API.IconButton(host, "ui-reset.png", "Reset", click, ARROW, "Back to how it was at first.")
            place(arrow)
            if view.Follow then
                view.Follow(arrow, false)
            end
        end
        local first = shown == nil
        shown = on
        arrow:SetEnabled(on)
        if on then
            arrow:Show()
        end
        -- From a value to itself ends at once, and stops what ran.
        local to = on and 1 or 0
        me.Tween(arrow, (first or not arrow:IsVisible()) and to or arrow:GetAlpha(), to, "FAST", fade, gone)
    end
end

-- How wide the room is that a row keeps free for its arrow: always, so that nothing moves when the arrow comes.
local function arrowRoom(o)
    return o.reset and ARROW + ARROW_GAP or 0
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

--- make(view, host), hidden() = true while the row is not on the page. o: see the top of this file (desc, changed,
--- reset, spread, key); light = true for a row that lights up under the mouse. make finds them ready as view.Follow
--- (with a desc or a light), view.Arrow and view.row.
function Kit.Row(label, search, make, hidden, o)
    o = o or {}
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
        key = "row:" .. (o.key or label), -- never the name of a setting: DaylightUI would take it for that row
        desc = type(o.desc) == "string" and o.desc or nil,
        changed = o.reset and o.changed or nil, -- for ChangedRow
        hidden = hidden,
        build = function(row)
            local host = CreateFrame("Frame", nil, row)
            host:SetAllPoints(row)
            local view = { width = 0, height = ROW_HEIGHT, row = row }
            views[row] = view
            if o.desc or o.light then
                addFeel(view, host, label, o)
            end
            if o.changed and o.reset then
                addArrow(view, host, o, function(arrow)
                    view.PlaceArrow(arrow)
                end)
            end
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
--- never runs under it. room = more that is kept free before it, for the arrow.
function Kit.Label(host, words, control, room)
    local out = Kit.Text(host, "body", "TEXT")
    out:SetPoint("LEFT", host, "LEFT", PAD, 0)
    if control then
        out:SetPoint("RIGHT", control, "LEFT", -LABEL_GAP - (room or 0), 0)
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

-- Puts a row's arrow left of its control.
local function beforeControl(control)
    return function(arrow)
        arrow:SetPoint("RIGHT", control, "LEFT", -ARROW_GAP, 0)
    end
end

-- Closes the menu when it is open under this button. DaylightUI closes one on any click with the mouse; this is for a
-- click that comes another way. An internal: without it nothing happens.
local function closeMenu(button)
    local widgets = ns.DUI.Widgets
    if type(widgets) == "table" and widgets.menuOwner == button and type(widgets.CloseMenu) == "function" then
        return (ns.Try(widgets.CloseMenu))
    end
    return false
end

--- A dropdown: what the rest of the card is about, or a setting whose pick does more than save. o = { label, search,
--- choices() -> { { id, label } }, current() -> one of them or nil, choose(id), nothing = the words when there is
--- none, hidden, usable() -> whether it can be used, and why not (left out: it can) }, and the fields at the top of
--- this file.
function Kit.MenuRow(o)
    o.light = true
    return Kit.Row(o.label, o.search, function(view, host)
        local button = API.Button(host, "", 26)
        button:SetWidth(230)
        local label = Kit.Label(host, o.label, button, arrowRoom(o))
        button:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
        view.PlaceArrow = beforeControl(button)
        button.text:ClearAllPoints()
        button.text:SetPoint("LEFT", button, "LEFT", 12, 0)
        button.text:SetPoint("RIGHT", button, "RIGHT", -26, 0)
        button.text:SetJustifyH("LEFT")
        button.text:SetWordWrap(false)
        API.Icon(button, "ui-chevron.png", 10):SetPoint("RIGHT", button, "RIGHT", -10, 0)
        view.Follow(button, function() -- a name that is cut off shows in full
            if button.text:GetUnboundedStringWidth() <= button:GetWidth() - 38 + 0.5 then
                return false
            end
            tooltip(host, button.text:GetText())
            return true
        end)
        local function choose(id)
            act(view.row, o.choose, id)
        end
        button:SetScript("OnClick", function(self)
            hideTooltip(host)
            if closeMenu(self) then
                return
            end
            local keys, words = {}, {}
            for i, choice in ipairs(o.choices()) do
                keys[i], words[choice.id] = choice.id, choice.label
            end
            local chosen = o.current()
            if chosen then
                API.Menu(self, keys, words, chosen.id, choose, 230)
            end
        end)
        local note
        function view.Draw()
            local chosen = o.current()
            button.text:SetText(chosen and chosen.label or o.nothing)
            local usable, why = true, nil
            if o.usable then
                usable, why = o.usable()
            end
            why = not usable and why or nil
            button:SetEnabled(usable)
            Kit.Dim(button, not usable)
            Kit.Dim(label, not usable)
            if why and not note then
                note = Kit.Text(host, "small", "LABEL")
                note:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -25)
                note:SetPoint("RIGHT", button, "LEFT", -LABEL_GAP, 0)
                note:SetJustifyH("LEFT")
                note:SetWordWrap(false)
            end
            if note then
                note:SetShown(why ~= nil)
                note:SetText(why or "")
                label:SetPoint("LEFT", host, "LEFT", PAD, why and 8 or 0)
            end
            if view.Arrow then
                view.Arrow(usable)
            end
            return why and TWO_LINES or ROW_HEIGHT
        end
    end, o.hidden, o)
end

local LEAST_TALL = 96 -- the least an example takes, so that a line that comes or goes seldom moves the page
local BESIDE, SPACE = 180, 20 -- the least width for words beside the picture, and the space between them
local HINT = "A live example. It shows each change at once."
local BROKEN =
    "An error in Lustre stopped this example. Your error catcher has the report, such as Lightning Bug (/lbug)."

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
---   parts(stage)        optional: what in the picture jumps to its rows when it is clicked, asked after each drawing:
---                       { { label, keys = { "tooltips.bars" }, region, scale = the scale of the text it is }, ... }.
---                       The later ones lie on top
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
        local function parts()
            local ok, list = ns.Try(o.parts, stage)
            return ok and type(list) == "table" and list or {}
        end
        return { frame = host, Refresh = refresh, hint = HINT, Parts = o.parts and parts or nil }
    end
end

-- ---------------------------------------------------------------------------------------------
-- Cards, and the line about changed settings
-- ---------------------------------------------------------------------------------------------

local onPage = {} -- page id -> the rows of its cards
local VALUES = { toggle = true, slider = true, dropdown = true, color = true, gradient = true } -- rows with a setting

me.On("SettingChanged", function()
    stale = true
end)

local function getter(key)
    return ns.Get(key)
end

local function isChanged(item)
    if item.type == "custom" then
        return item.changed ~= nil and ask(item.changed) == true
    end
    return VALUES[item.type] and type(item.key) == "string" and API.IsDefault(MODULE, item.key) == false
end

-- The changed rows among those, without the hidden ones: the player would look for them in vain.
local function countIn(items)
    local count = 0
    for _, item in ipairs(items) do
        local hidden = item.hidden
        if type(hidden) == "function" then
            hidden = hidden(getter)
        end
        if not hidden and isChanged(item) then
            count = count + 1
        end
    end
    return count
end

-- All rows of a page: its own cards (Core/Plugin.lua) and those of AddCard.
local function countOn(page)
    local count = countIn(onPage[page] or {})
    local module = ns.DUI:GetModule(MODULE)
    for _, own in ipairs(module and module.options.pages or {}) do
        if MODULE .. "." .. own.id == page then
            for _, group in ipairs(own.groups or {}) do
                count = count + countIn(group.items or {})
            end
        end
    end
    return count
end

--- The first row of a page: how many of its settings are changed. Hidden while none is. DaylightUI asks several times
--- at each drawing of the page; it is counted once for that moment, and again after a click or a change of a setting.
function Kit.ChangedRow(page)
    local count, at = 0, nil
    local function current()
        local now = GetTime()
        if stale or at ~= now then
            stale, at = false, now
            count = ask(function()
                return countOn(page)
            end) or 0
        end
        return count
    end
    return {
        type = "text",
        label = function()
            local n = current()
            return n == 1 and "1 setting on this page is changed" or n .. " settings on this page are changed"
        end,
        hidden = function()
            return current() == 0
        end,
    }
end

--- Puts a card on one of our pages. DaylightUI leaves a bad row out with no more than a line in chat, so what is wrong
--- also goes to the error handler (ns.CheckRows). An error in a row's hidden or disabled would stop the whole options
--- window from drawing: it is passed on too, and the row is hidden, or grayed out. after = the label of the card it
--- follows; left out, it goes last.
function Kit.AddCard(page, card, after)
    onPage[page] = onPage[page] or {}
    local rows, used = onPage[page], {}
    for _, item in ipairs(rows) do
        used[item.key or ""] = true
    end
    for _, item in ipairs(card.items) do
        -- Two rows may have one name, and search jumps to the first of a key.
        if item.type == "custom" and item.key then
            local key, n = item.key, 1
            while used[item.key] do
                n = n + 1
                item.key = key .. " " .. n
            end
            used[item.key] = true
        end
        rows[#rows + 1] = item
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
    if ns.me.AddOptionsGroup(page, card, after) == false then
        ns.Report("Lustre: DaylightUI did not take the card " .. tostring(card.label) .. " for " .. page)
    end
end

-- ---------------------------------------------------------------------------------------------
-- Rows of DaylightUI's
-- ---------------------------------------------------------------------------------------------

--- The units of a slider's number. px: whole pixels. %: 0 to 1, shown as 0 to 100. x: times. s: seconds. yd: yards, or
--- meters for a player who picked those. c: whole copper. Only the first three are in DaylightUI's API.md. It shows a
--- number without one of these as it is, so a lost unit does no harm; one it does not know is reported here and left
--- out.
Kit.UNITS = { ["px"] = true, ["%"] = true, ["x"] = true, ["s"] = true, ["yd"] = true, ["c"] = true }

-- A copy of o as a row with its default.
local function native(kind, o)
    local row = { type = kind }
    for field, value in pairs(o) do
        row[field] = value
    end
    row.default = ns.Default(o.key)
    if row.default == nil then
        ns.Report("Lustre: " .. tostring(o.key) .. " has no default")
    end
    return row
end

--- A switch of DaylightUI's. o = { key, label, desc, search, disabled(get), hidden(get) }.
function Kit.Toggle(o)
    return native("toggle", o)
end

--- A color of DaylightUI's, saved as { r, g, b }. o as for Toggle. The default is a copy, never our own table.
function Kit.Color(o)
    local row = native("color", o)
    row.default = { unpack(row.default or { 1, 1, 1 }) }
    return row
end

--- A slider of DaylightUI's. o as for Toggle, and min, max, step, unit.
function Kit.Slider(o)
    local row = native("slider", o)
    if row.unit ~= nil and not Kit.UNITS[row.unit] then
        ns.Report("Lustre: " .. tostring(o.key) .. " has an unknown unit, " .. tostring(row.unit))
        row.unit = nil
    end
    return row
end

--- A dropdown of DaylightUI's. o as for Toggle, and list = { { id, label }, ... }, or a function that gives it each
--- time.
function Kit.Dropdown(o)
    local row = native("dropdown", o)
    local function read()
        local values, order = {}, {}
        for i, one in ipairs(type(o.list) == "function" and o.list() or o.list) do
            values[one.id], order[i] = one.label, one.id
        end
        return values, order
    end
    row.list = nil
    row.values, row.order = read() -- order is not in API.md: without it DaylightUI sorts by the words
    if type(o.list) == "function" then
        row.choices = read
    elseif row.values[row.default] == nil then
        ns.Report("Lustre: the default of " .. tostring(o.key) .. " is not in its list")
    end
    row.fallback = row.default
    return row
end

-- ---------------------------------------------------------------------------------------------
-- Rows of ours
-- ---------------------------------------------------------------------------------------------

--- A switch. A click anywhere on its row flips it. o = { label, search, state() -> on, whether it can be clicked, and
--- the words that say why not; click(), at = where the words start (130), hidden }, and the fields at the top of this
--- file. Rows with one `at` line up. Behind a longer name the words start later, and where that leaves too little room
--- for them they stand below it.
function Kit.SwitchRow(o)
    o.light = true
    return Kit.Row(o.label, o.search, function(view, host)
        Kit.Line(host)
        local switch = API.Switch(host)
        switch:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
        switch:SetScript("OnClick", function(...)
            act(view.row, o.click, ...)
        end)
        host:SetScript("OnMouseUp", function(_, button)
            if button == "LeftButton" then
                switch:Click() -- does nothing while it cannot be used
            end
        end)
        view.Follow(switch)
        view.PlaceArrow = beforeControl(switch)
        local label = Kit.Label(host, o.label)
        label:SetWordWrap(false)
        local note = Kit.Text(host, "small", "LABEL")
        note:SetWordWrap(false)
        function view.Draw(width)
            local on, usable, words = o.state()
            note:SetText(words)
            switch.SetOn(on)
            switch:SetEnabled(usable)
            Kit.Dim(switch, not usable)
            Kit.Dim(label, not usable) -- the words stay bright: they say why
            if view.Arrow then
                view.Arrow(usable)
            end

            local ends = width - PAD - switch:GetWidth() - LABEL_GAP - arrowRoom(o) -- where the switch wants its room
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
    end, o.hidden, o)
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

-- The checkmark: DaylightUI's picture in the accent color. Its file name is no promise, so without it the game's own.
local function newCheck(button)
    local check = API.Icon(button, "ui-check.png", CHECK, nil, "OVERLAY")
    local own = check:GetTexture() ~= nil
    if not own then
        check:SetAtlas("common-icon-checkmark")
        check:SetVertexColor(1, 1, 1, 1)
    end
    check:SetSize(CHECK, CHECK)
    check:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -5, 4)
    return check, own
end

-- One tile: a button with a name at its foot and a checkmark. The rest of it is paint's (see TileRow).
local function newTile(view, host, height)
    local surfaces = API.CardColors()
    local button = CreateFrame("Button", nil, host)
    button:SetHeight(height)
    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(button)
    local over = false
    local item = { button = button, canvas = newCanvas(button) }
    local from, now, to = {}, {}, nil -- its color, on the way from one to the next
    local function step(p)
        for i = 1, 4 do
            now[i] = from[i] + ((to[i] or 1) - from[i]) * p
        end
        back:SetColorTexture(now[1], now[2], now[3], now[4])
    end
    function item.Paint()
        local c = item.picked and surfaces.cardLit or over and surfaces.controlHover or surfaces.control
        if c == to then
            return
        end
        local first = to == nil
        for i = 1, 4 do
            from[i] = first and (c[i] or 1) or now[i]
        end
        to = c
        -- From 1 to 1 ends at once, and stops what ran: a tile nobody sees does not move.
        me.Tween(button, (first or not button:IsVisible()) and 1 or 0, 1, "FAST", step)
    end
    button:SetScript("OnClick", function()
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION) -- DaylightUI turns it into its own click, or none, as the player chose
        act(view.row, item.tile.click)
    end)
    button:SetScript("OnEnter", function()
        over = true
        item.Paint()
        local cut = item.name:GetUnboundedStringWidth() > button:GetWidth() - CHECK - 14 + 0.5
        if cut or item.tile.desc then
            tooltip(button, item.tile.name, item.tile.desc)
        end
    end)
    button:SetScript("OnLeave", function()
        over = false
        item.Paint()
        hideTooltip(button)
    end)
    button:SetScript("OnHide", function()
        over = false
        item.Paint()
        hideTooltip(button)
    end)
    item.name = Kit.Text(button, "small", "TEXT")
    item.name:SetWordWrap(false)
    item.name:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 6, 5)
    item.name:SetPoint("RIGHT", button, "RIGHT", -(CHECK + 8), 0)
    item.check, item.ownCheck = newCheck(button)
    return item
end

--- Tiles in as many columns as fit. o:
---   label, search, title (words above the tiles, or nil), hidden
---   tiles    a list of { name, click, desc, ... }, or a function that gives it while the page is drawn. desc = a
---            tooltip
---   state()  the index of the tile with the checkmark (or nil), whether they can be clicked, and why not: a line
---            above them
---   the fields at the top of this file: desc is the tooltip beside the tiles, the arrow stands behind the title
---   width, height, columns = the least a tile needs, its height, the most columns (180, 42 and 4)
---   paint(item, tile, each)  draws a tile's picture, each = its width; item.canvas is its pool of textures, and
---            what paint makes it keeps on item. Left out: a tile of words only.
function Kit.TileRow(o)
    local least, tall, most = o.width or 180, o.height or 42, o.columns or 4
    return Kit.Row(o.label, o.search, function(view, host)
        Kit.Line(host)
        local top, heading = 8, nil
        if o.title then
            heading = Kit.Text(host, "body", "TITLE")
            heading:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -8)
            heading:SetText(o.title)
            top = 8 + HEAD_HEIGHT
            function view.PlaceArrow(arrow)
                arrow:SetPoint("LEFT", heading, "RIGHT", ARROW_GAP, 0)
            end
        end
        local made, note = {}, nil
        local function fill(tiles)
            for i, tile in ipairs(tiles) do
                made[i] = made[i] or newTile(view, host, tall)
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
            local picked, on, why = o.state()
            why = not on and why or nil
            if why and not note then
                note = Kit.Text(host, "small", "LABEL")
                note:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -top)
                note:SetWordWrap(false)
            end
            if note then
                note:SetShown(why ~= nil)
                note:SetText(why or "")
            end
            local head = top + (why and REASON or 0)
            if heading then
                Kit.Dim(heading, not on)
                if view.Arrow then
                    view.Arrow(on)
                end
            end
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
                if item.picked and item.ownCheck then
                    API.PaintAccent(item.check, 1)
                end
                item.button:SetEnabled(on)
                Kit.Dim(item.button, not on)
                item.Paint()
            end
            return head + math.ceil(shown / columns) * (tall + GAP) + (8 - GAP)
        end
    end, o.hidden, o)
end
