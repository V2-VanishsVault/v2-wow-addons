-- The Bugs page: the tiles, the list and the picked problem. Window.lua makes it with a kit of Look.lua, so it
-- knows neither DaylightUI nor the window around it.
--
-- Across the top: the tiles with the counts (Tiles.lua). A click on Errors, Blocked or Warnings shows only that
-- kind, a second click all again. When there is more to say (records lost, another AddOn's error handler, a
-- pause), a line under them says it. When Tiles.lua is missing or fails, that line and the details say in words
-- what the tiles did. While another AddOn blocks the error handler (Capture.mode "blocked", ADR-0022), a notice
-- says so; its button turns BugGrabber off and takes two clicks. So does
-- Clear all, and the hint under the text then says how many pinned ones stay (kit.Confirm).
--
-- Left: the search, and the list List.lua makes: pinned ones first, then one group for each AddOn. Filter,
-- search, folds and "Show ignored" are off again each time the window opens, and while one of the first three
-- hides something, nothing counts as read. Right: what the picked problem means, its facts, and four tabs over
-- one text box: Stack, Locals, Context, Report.
--
-- Copy and Report open the copy dialog (CopyDialog.lua) in the place of the page, for any AddOn: Copy on the
-- report's text, Report on the best place its author names. A click on a format on the Report tab selects the
-- text right there. Should the dialog fail, Copy does that too. AddOn code never calls CopyToClipboard: whether
-- Forever lets tainted code use it is open (research 27).
--
-- A page is { frame, Layout(width, height), Refresh(), Opened(), Closed(), Seen(), Wheel(delta) }. Layout gives
-- back the height the page needs. `p` below is that table, and holds its parts for the specs too.
local _, ns = ...

local PageBugs = {}
ns.PageBugs = PageBugs

local Capture, Store, Text, Look = ns.Capture, ns.Store, ns.Text, ns.Look

local PAD, GAP = 12, 8
local LIST_SHARE, LIST_LEAST, LIST_MOST = 0.3, 270, 400
local ROW_HEIGHT, ROWS_LEAST = 24, 6
local ROWS_FIRST = 20 -- made with the page, a little more than its first size shows
local WHEEL_ROWS = 3
local REPORT_MIN = 100 -- the text box never gets shorter than this
local NOTICE_HEIGHT = 72 -- the notice and the gap below it
local NOTICE_ALPHA = 0.18
local LINE = 14 -- a small text's height when the game gives no measure
local SEARCH_SECONDS = 0.15 -- after the last letter
local DOING_MAX = 300
local FIX_LABEL = "Turn off BugGrabber"
local FIX_WIDTH = 220
local CONFIRM_LABEL = "Click again to confirm"
local STACK_KEY_LINES = 12

local TABS = { { "stack", "Stack" }, { "locals", "Locals" }, { "context", "Context" }, { "report", "Report" } }
local LOCALS_OFF = "Lightning Bug does not keep local variables now.\n\nThey show the author what the code was "
    .. "working with. They can hold names and chat text, so they go into a copy only when you tick them."
local LOCALS_NONE = "The game gave none for this one."
local LOCALS_LATER = "Lightning Bug keeps them from now on. The next time this happens, they stand here."
local NO_STACK = "The game gave no stack for this one."

local refresh, layout -- below

-- ---------------------------------------------------------------------------------------------
-- The tiles, the note and the notice
-- ---------------------------------------------------------------------------------------------

-- Runs one call into Tiles.lua. When it fails the tiles go for good, the filter with them, and the texts take
-- over: the failure is a new problem, so the page is drawn again. Returns the call's result, or nil.
local function tiled(p, fn, ...)
    local ok, result = Capture.Try("the window's tiles", fn, ...)
    if ok then
        return result
    end
    for _, strip in ipairs({ p.tiles or false, p.facts or false }) do
        if strip then
            Capture.Try("the window's tiles", strip.frame.Hide, strip.frame)
        end
    end
    p.tiles, p.facts, p.kind = nil, nil, nil
    return nil
end

-- What the tiles have no room for, or "". Without the tiles, their counts too.
local function noteText(p)
    local stats = Store.Stats()
    local parts = {}
    if not p.tiles then
        parts[1] = string.format("Session %d: %d errors, %d new kinds", stats.id, stats.errors, stats.newProblems)
        if Capture.mode == "blocked" then
            parts[2] = "|cffff6060not catching Lua errors|r"
        end
    end
    if stats.dropped > 0 then
        parts[#parts + 1] = string.format("%d not kept (too many new kinds this session)", stats.dropped)
    end
    if Capture.dropped > 0 then
        parts[#parts + 1] = string.format("%d lost in a flood", Capture.dropped)
    end
    -- "displaced" and "chained" (ADR-0038): plain text, no warning colour. The notice says it when blocked.
    local _, short = ns.Replace.Slot()
    if short then
        parts[#parts + 1] = short
    end
    if Capture.maybePaused then
        parts[#parts + 1] = "|cffff6060the game may have paused error reporting: /reload|r"
    end
    return table.concat(parts, "  ·  ")
end

-- The notice's second click: turns BugGrabber off for every character, and chat asks for /reload (Replace.Run).
local function fix()
    if not ns.Replace.CanFix() then
        return
    end
    local ok, why = ns.Replace.Run()
    if not ok and ns.Say then
        ns.Say(why)
    end
end

-- Places the tiles, the note and the notice from the top, and returns where the list begins.
local function layoutTop(p, width)
    local y = 0
    local high = p.tiles and tiled(p, p.tiles.Layout, width)
    if high then
        p.tiles.frame:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, 0)
        y = high + GAP
    end
    local words = noteText(p)
    p.note:SetText(words)
    if words ~= "" then
        p.note:SetWidth(width - 4)
        p.note:ClearAllPoints()
        p.note:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD + 4, -y)
        y = y + math.ceil(Look.Measure(p.note, "GetStringHeight", LINE)) + GAP
    end
    local problem, advice = ns.Replace.Explain()
    local canFix = problem ~= nil and ns.Replace.CanFix()
    p.notice:SetShown(problem ~= nil)
    p.fix:SetShown(canFix)
    if not canFix then
        p.fixAsk.Disarm()
    end
    if problem then
        p.notice:ClearAllPoints()
        p.notice:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -y)
        p.notice:SetSize(width, NOTICE_HEIGHT - 8)
        p.noticeText:ClearAllPoints()
        p.noticeText:SetPoint("TOPLEFT", p.notice, "TOPLEFT", 8, -6)
        local right = canFix and -(p.fix:GetWidth() + 16) or -8
        p.noticeText:SetPoint("BOTTOMRIGHT", p.notice, "BOTTOMRIGHT", right, 6)
        p.noticeText:SetText(problem .. " " .. advice)
        y = y + NOTICE_HEIGHT
    end
    return y
end

-- ---------------------------------------------------------------------------------------------
-- The text of the picked tab
-- ---------------------------------------------------------------------------------------------

-- One coloring function for each AddOn, so that the text box sees the same one again.
local stackColors = {}
local function stackColor(addon)
    local key = addon or ""
    stackColors[key] = stackColors[key]
        or function(text, colors)
            return ns.Highlight.Stack(text, colors, addon)
        end
    return stackColors[key]
end

local function stackText(p)
    local problem = p.selected
    local message = Capture.Readable(problem.message) or (problem.hidden and ns.Report.HIDDEN or ns.Report.NO_MESSAGE)
    local stack = Capture.Readable(problem.stack)
    if not stack or stack == "" then
        return message .. "\n\n" .. NO_STACK
    end
    if p.keyLines then
        stack = table.concat(Text.KeyLines(stack, problem.addon, STACK_KEY_LINES), "\n")
    end
    return message .. "\n\n" .. stack
end

-- The text of the tab and the function that colors it, or nil for plain text.
local function tabText(p)
    local problem = p.selected
    if not problem then
        return ""
    elseif p.tab == "stack" then
        return Text.Display(stackText(p)), stackColor(problem.addon)
    elseif p.tab == "locals" then
        local locals = Capture.Readable(problem.locals)
        if locals and locals ~= "" then
            return Text.Display(locals), ns.Highlight.Locals
        end
        return not Store.Get("locals") and LOCALS_OFF or p.askedLocals and LOCALS_LATER or LOCALS_NONE
    elseif p.tab == "context" then
        return Text.Display(ns.Context.Describe(problem))
    end
    local info = ns.Report.Info(problem, p.said, p.withLocals)
    return Text.Display(ns.Formats.Make(Store.Get("format"), problem, info)), ns.Highlight.Report
end

-- Puts the tab's text in the box. While the player reads or copies there, a new error leaves it alone, unless
-- `force` says that the player changed something.
local function showText(p, force)
    local same = p.shownProblem == p.selected and p.shownTab == p.tab
    if same and not force and p.box.edit:HasFocus() then
        return
    end
    p.shownProblem, p.shownTab = p.selected, p.tab
    local text, color = tabText(p)
    p.box.Set(text, color, same)
end

-- ---------------------------------------------------------------------------------------------
-- The details
-- ---------------------------------------------------------------------------------------------

-- The facts of a problem as text, for when its tiles are gone.
local function factsText(problem)
    local place, line = Text.Place(problem.message, problem.stack)
    local who = problem.addon and (problem.addon .. (problem.sure and "" or " (likely)")) or "unknown"
    return Text.Display(
        string.format(
            "AddOn: %s\nWhere: %s\nSeen %d times (%d this session). First %s, last %s.%s",
            who,
            place and (place .. ", line " .. tostring(line)) or "unknown",
            problem.count or 1,
            problem.session == Store.Session() and problem.sessionCount or 0,
            Text.Date(problem.first),
            Text.Date(problem.last),
            problem.source == "blizzard" and ("\n" .. Text.FROM_BLIZZARD) or ""
        )
    )
end

-- The details of an empty list: why it is empty, and the way out.
local function drawEmpty(p)
    local when = p.filter == "session" and " this session." or "."
    local title, lines = "No problems" .. when, {}
    if p.hidden.search > 0 then
        title = "Nothing here matches the search."
        lines[1] = "Empty the search box to show the others."
    elseif p.kind then
        title = "No " .. ns.Tiles.NOUNS[p.kind] .. when
        lines[1] = ns.Tiles.Unrecorded(p.kind)
        lines[#lines + 1] = "Click the lit tile again to show every kind."
    elseif p.hidden.ignored > 0 then
        title = "Every problem here is ignored."
        lines[1] = '"Show ignored" under the list shows them.'
    end
    p.meaning:SetText(title)
    p.info:SetText(table.concat(lines, "\n"))
end

local function drawWords(p)
    local problem = p.selected
    local hasFacts = problem ~= nil
    if p.facts then
        if hasFacts then
            tiled(p, function()
                p.facts.Set(ns.Tiles.Facts(problem))
            end)
        end
        if p.facts then
            p.facts.frame:SetShown(hasFacts)
        end
    end
    if problem then
        local meaning = Text.Meaning(problem.message) or "No plain-words explanation for this one yet."
        p.meaning:SetText(Text.Display(meaning))
        p.info:SetText(p.facts and "" or factsText(problem))
    else
        drawEmpty(p)
    end
end

-- The tabs, what stands between them and the text, and the buttons below it. Show and hide only: a refresh that
-- changes nothing reaches no piece of DaylightUI.
local function drawControls(p)
    local problem = p.selected
    for key, tab in pairs(p.tabs) do
        tab.Set(key == p.tab)
        tab.button:SetShown(problem ~= nil)
    end
    local format = ns.Formats.Key(Store.Get("format"))
    for key, chip in pairs(p.formatChips) do
        chip.Set(key == format)
    end
    p.localsChip.Set(p.withLocals)
    p.keyChip.Set(p.keyLines)
    p.ignoredChip.Set(p.showIgnored)

    local tab = problem and p.tab
    local onReport = tab == "report"
    p.tools = {}
    local function tool(region, shown)
        region:SetShown(shown == true)
        if shown then
            p.tools[#p.tools + 1] = region
        end
    end
    tool(p.keyChip.button, tab == "stack" and (Capture.Readable(problem.stack) or "") ~= "")
    tool(p.keepLocals, tab == "locals" and not problem.locals and not Store.Get("locals"))
    tool(p.copyAs, onReport)
    for _, entry in ipairs(ns.Formats.LIST) do
        tool(p.formatChips[entry.key].button, onReport)
    end
    tool(p.localsChip.button, onReport and problem.locals ~= nil and format ~= "discord")
    p.toolRow:SetShown(#p.tools > 0)
    p.doing:SetShown(onReport)

    p.reportButton:SetShown(problem ~= nil)
    p.copyButton:SetShown(problem ~= nil)
    p.pinButton:SetShown(problem ~= nil)
    p.ignoreButton:SetShown(problem ~= nil)
    if problem then
        p.kit.SetLabel(p.pinButton, problem.pinned and "Unpin" or "Pin")
        p.kit.SetLabel(p.ignoreButton, Store.IsIgnored(problem) and "Stop ignoring" or "Ignore")
    end
end

-- Draws everything about the picked problem. force: see showText.
local function drawDetails(p, force)
    drawWords(p)
    drawControls(p)
    showText(p, force)
end

-- ---------------------------------------------------------------------------------------------
-- The list
-- ---------------------------------------------------------------------------------------------

local function lineText(p, problem)
    local mark = Store.IsUnread(problem) and "|cffffd35a•|r " or "  "
    local out = (problem.count or 1) .. "x "
    if problem.pinned or not Store.Get("group") then
        out = out .. (problem.addon or "?") .. ": "
    end
    if p.showIgnored and Store.IsIgnored(problem) then
        out = "ignored, " .. out
    end
    return mark .. Text.Display(out .. Text.Words(problem.message))
end

local function drawList(p)
    for i, row in ipairs(p.rows) do
        local line = i <= p.rowCount and p.lines[p.offset + i] or nil
        row.problem, row.key = line and line.problem, line and line.key
        row:SetShown(line ~= nil)
        row.label:SetShown(row.problem ~= nil)
        row.heading:SetShown(row.key ~= nil)
        row.selectedBg:SetShown(row.problem ~= nil and row.problem == p.selected)
        if row.problem then
            row.label:SetText(lineText(p, row.problem))
        elseif line then
            local new = line.new > 0 and ", " .. line.new .. " new" or ""
            local sign = line.folded and "+ " or "- "
            row.heading:SetText(Text.Display(sign .. line.heading .. " (" .. line.count .. new .. ")"))
        end
    end
end

local function setOffset(p, value)
    value = math.max(0, math.min(value, math.max(0, #p.lines - p.rowCount)))
    if value ~= p.offset then
        p.offset = value
        drawList(p)
    end
end

-- Takes a problem into the details. `tab` picks one; the tab stays as it is without it.
local function select(p, problem, tab)
    local changed = problem ~= p.selected
    if changed or tab then
        p.selected = problem
        p.tab = tab or p.tab
        if changed then
            p.withLocals, p.askedLocals = false, false
            if p.said ~= "" then
                p.said = ""
                p.doing:SetText("")
            end
        end
        p.hint:SetText("") -- it was about another copy
        if p.box.edit:HasFocus() then
            p.box.edit:ClearFocus()
        end
    end
end

-- Takes the copy dialog away, when it stands there. Returns whether it did.
local function closeDialog(p)
    if not (p.dialog and p.dialog.IsOpen()) then
        return false
    end
    p.dialog.Close()
    p.frame:Show()
    return true
end

local function choose(p, problem, tab)
    closeDialog(p)
    select(p, problem, tab)
    drawDetails(p, true)
    drawList(p)
    layout(p)
end

-- The line above or below the picked one, for the arrow keys in the search box.
local function step(p, by)
    local at
    local order = {}
    for i, line in ipairs(p.lines) do
        if line.problem then
            order[#order + 1] = i
            at = line.problem == p.selected and #order or at
        end
    end
    local index = order[at and math.max(1, math.min(#order, at + by)) or 1]
    if not index then
        return
    end
    choose(p, p.lines[index].problem)
    if index <= p.offset then
        setOffset(p, index - 1)
    elseif index > p.offset + p.rowCount then
        setOffset(p, index - p.rowCount)
    end
end

local function stepTab(p, by)
    for i, tab in ipairs(TABS) do
        if tab[1] == p.tab and p.selected then
            choose(p, p.selected, TABS[(i - 1 + by) % #TABS + 1][1])
            return
        end
    end
end

-- Adds a row below the others. Rows a larger window needs later come through kit.Late.
local function addRow(p, kit)
    local row = CreateFrame("Button", nil, p.frame)
    row:SetHeight(ROW_HEIGHT)
    row:Hide()
    row.selectedBg = kit.Accent(row, "BACKGROUND")
    row.selectedBg:SetAllPoints()
    row.selectedBg:Hide()
    local light
    row.hover, light = kit.Hover(row)
    row:SetScript("OnEnter", function()
        light(true)
    end)
    row:SetScript("OnLeave", function()
        light(false)
    end)
    row.label = kit.Text(row, "base", "TEXT")
    row.heading = kit.Text(row, "base", "TITLE")
    for _, text in ipairs({ row.label, row.heading }) do
        text:SetPoint("LEFT", 4, 0)
        text:SetPoint("RIGHT", -4, 0)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
    end
    row:SetScript("OnClick", function(self)
        if self.problem then
            choose(p, self.problem)
        elseif self.key then
            p.folded[self.key] = not p.folded[self.key] or nil
            refresh(p)
        end
    end)
    p.rows[#p.rows + 1] = row
    return row
end

-- ---------------------------------------------------------------------------------------------
-- Layout
-- ---------------------------------------------------------------------------------------------

-- Places buttons in rows that end `bottom` above the page's lower edge. Returns the height they take.
local function buttonRows(p, buttons, left, width, toRight)
    local items, ends, rows = {}, {}, 1
    for _, button in ipairs(buttons) do
        if button:IsShown() then
            items[#items + 1] = { button, button:GetWidth() }
        end
    end
    Look.Flow(items, width, GAP, function(button, x, row)
        ends[row], rows = x + button:GetWidth(), row + 1
    end)
    Look.Flow(items, width, GAP, function(button, x, row)
        local shift = toRight and math.max(0, width - ends[row]) or 0
        button:ClearAllPoints()
        button:SetPoint(
            "BOTTOMLEFT",
            p.frame,
            "BOTTOMLEFT",
            left + shift + x,
            PAD + (rows - 1 - row) * (Look.BUTTON_HEIGHT + 4)
        )
    end)
    return rows * (Look.BUTTON_HEIGHT + 4) - 4
end

-- The left side from `top` down. Returns the height it needs.
local function layoutList(p, top, width, height)
    local buttons = buttonRows(p, { p.whichButton, p.clearButton }, PAD, width)
    p.search:ClearAllPoints()
    p.search:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -top)
    p.search:SetWidth(width)

    local foot, chip = PAD + buttons + GAP, p.ignoredChip.button
    local room = width - 4 - (chip:IsShown() and chip:GetWidth() + GAP or 0)
    p.hiddenLine:SetWidth(math.max(1, room))
    local line = p.hiddenLine:GetText() ~= "" and Look.Measure(p.hiddenLine, "GetStringHeight", LINE) or LINE
    line = math.ceil(math.max(line, chip:IsShown() and chip:GetHeight() or 0))
    p.hiddenLine:ClearAllPoints()
    p.hiddenLine:SetPoint("TOPLEFT", p.frame, "BOTTOMLEFT", PAD + 4, foot + line)
    chip:ClearAllPoints()
    chip:SetPoint("TOPRIGHT", p.frame, "BOTTOMLEFT", PAD + width, foot + line)

    local first = top + Look.BUTTON_HEIGHT + 6
    local below = foot + line + 4
    p.rowCount = math.max(1, math.floor((height - first - below) / ROW_HEIGHT))
    for i = 1, p.rowCount do
        local row = p.rows[i] or p.kit.Late(function(kit)
            return addRow(p, kit)
        end)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -first - (i - 1) * ROW_HEIGHT)
        row:SetWidth(width)
    end
    p.listArea:ClearAllPoints()
    p.listArea:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -first)
    p.listArea:SetSize(width, p.rowCount * ROW_HEIGHT)
    return first + ROWS_LEAST * ROW_HEIGHT + below
end

-- The right side from `top` down. Returns the height it needs.
local function layoutDetails(p, top, left, width, height)
    local y = top
    local function put(region, high)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", p.frame, "TOPLEFT", left, -y)
        y = y + math.ceil(high) + GAP
    end
    p.meaning:SetWidth(width)
    put(p.meaning, Look.Measure(p.meaning, "GetStringHeight", LINE))
    p.info:SetWidth(width)
    local high = p.facts and p.facts.frame:IsShown() and tiled(p, p.facts.Layout, width)
    if high then
        put(p.facts.frame, high)
    elseif (p.info:GetText() or "") ~= "" then
        put(p.info, Look.Measure(p.info, "GetStringHeight", LINE))
    end

    local function flow(regions, rowHigh)
        local items = {}
        for _, region in ipairs(regions) do
            local isText = region == p.copyAs
            items[#items + 1] = { region, isText and Look.Measure(region, "GetStringWidth", 40) or region:GetWidth() }
        end
        local rows = Look.Flow(items, width, 6, function(region, x, row)
            region:ClearAllPoints()
            region:SetPoint("TOPLEFT", p.frame, "TOPLEFT", left + x, -y - row * rowHigh)
        end)
        y = y + rows * rowHigh + 2
    end
    if p.selected then
        local tabs = {}
        for i, tab in ipairs(TABS) do
            tabs[i] = p.tabs[tab[1]].button
        end
        flow(tabs, Look.TAB_HEIGHT + 2)
    end
    if #p.tools > 0 then
        y = y + 4
        flow(p.tools, Look.BUTTON_HEIGHT + 4)
    end
    if p.doing:IsShown() then
        p.doing:SetWidth(width)
        put(p.doing, Look.BUTTON_HEIGHT)
    end

    local buttons = buttonRows(p, { p.ignoreButton, p.pinButton, p.reportButton, p.copyButton }, left, width, true)
    local line = math.ceil(Look.Measure(p.copyAs, "GetStringHeight", LINE))
    p.hint:ClearAllPoints()
    p.hint:SetPoint("BOTTOMLEFT", p.frame, "BOTTOMLEFT", left, PAD + buttons + 4)
    p.hint:SetWidth(width)
    local below = PAD + buttons + 4 + line + 4
    p.box.scroll:ClearAllPoints()
    p.box.scroll:SetPoint("TOPLEFT", p.frame, "TOPLEFT", left, -y)
    p.box.scroll:SetSize(width, math.max(REPORT_MIN, height - y - below))
    p.box.SetWidth(width)
    return y + REPORT_MIN + below
end

-- Places the page in the room the window gave it last, or in a new one. Returns the height it needs.
local function place(p, width, height)
    p.width, p.height = width, height
    local top = layoutTop(p, width - 2 * PAD)
    local list = math.floor(math.max(LIST_LEAST, math.min(LIST_MOST, width * LIST_SHARE)))
    local left = PAD + list + PAD
    local need = math.max(layoutList(p, top, list, height), layoutDetails(p, top, left, width - left - PAD, height))
    p.offset = math.max(0, math.min(p.offset, #p.lines - p.rowCount))
    drawList(p)
    if p.dialog and p.dialog.IsOpen() then
        local dialog = p.dialog
        local ok, high = Capture.Try("the copy dialog", dialog.Layout, width, height)
        if ok then
            need = math.max(need, high)
        else -- without the dialog the page still works
            p.dialog = false
            dialog.frame:Hide()
            p.frame:Show()
        end
    end
    return need
end

-- After something on the page changed its height: the window asks the page what it needs now.
function layout()
    ns.Window.Layout()
end

-- ---------------------------------------------------------------------------------------------
-- What the player does
-- ---------------------------------------------------------------------------------------------

function refresh(p)
    local session, problems, counted = Store.Session(), {}, {}
    for _, problem in ipairs(Store.Problems("all")) do
        local now = p.filter == "all" or problem.session == session
        if now or problem.pinned then -- a pinned one stands there whatever session it is from
            problems[#problems + 1] = problem
        end
        if now and (p.showIgnored or not Store.IsIgnored(problem)) then
            counted[#counted + 1] = problem
        end
    end
    if p.tiles then
        tiled(p, function()
            p.tiles.Set(ns.Tiles.Summary(counted, p.filter, p.kind))
        end)
    end
    local matched
    p.lines, matched, p.hidden = ns.List.Build(problems, {
        kind = p.kind,
        words = p.words,
        group = Store.Get("group"),
        folded = p.folded,
        showIgnored = p.showIgnored,
    })
    p.hiddenLine:SetText(ns.List.HiddenWords(p.hidden))
    p.ignoredChip.button:SetShown(p.showIgnored or p.hidden.ignored > 0)
    local keep
    for _, problem in ipairs(matched) do
        keep = problem == p.selected and problem or keep
    end
    keep = keep or matched[1]
    if keep ~= p.selected then -- else a new error must not take away what the player is about to copy
        select(p, keep)
    end
    drawDetails(p)
    layout()
end

-- Selects the report on its tab, for the copy keys.
local function copyHere(p)
    if not p.selected then
        return
    end
    closeDialog(p)
    p.tab = "report"
    drawDetails(p, true)
    layout()
    p.box.Select()
    p.hint:SetText(Look.CopyHint())
end

-- The dialog closes by its button or Escape: the page comes back, measured again now that it shows.
local function leaveDialog(p)
    if closeDialog(p) then
        refresh(p)
        return true
    end
    return false
end

-- Opens the copy dialog, which is made the first time. report: on the best place, else on the text. It may fail as
-- a whole: then it is not tried again, and the report is copied from its tab.
local function openDialog(p, report)
    if not p.selected then
        return
    end
    if p.dialog == nil and ns.CopyDialog then
        local ok, dialog = Capture.Try("the copy dialog", p.kit.Late, function(kit)
            return ns.CopyDialog.Make(kit, p.frame:GetParent(), function()
                leaveDialog(p)
            end)
        end)
        p.dialog = ok and dialog or false
    end
    local made = p.dialog
    if made then
        for _, box in ipairs({ p.box.edit, p.search, p.doing }) do
            box:ClearFocus()
        end
        p.hint:SetText("")
        p.frame:Hide()
        local opts = { report = report, said = p.said, locals = p.withLocals }
        if Capture.Try("the copy dialog", made.Open, p.selected, opts) and p.dialog then
            return -- its layout may have failed inside Open: then p.dialog is gone
        end
        made.frame:Hide()
        p.frame:Show()
        p.dialog = false
    end
    copyHere(p)
end

-- What an ignored problem was and how to get it back, where the player is looking.
local function ignore(p, problem, how)
    if Store.Ignore(problem, how) then
        refresh(p)
        ns.Button.Update(0)
        p.hint:SetText('Ignored. "Show ignored" under the list brings it back.')
    end
end

local function ignoreMenu(p)
    local problem = p.selected
    if not problem then
        return
    end
    if Store.IsIgnored(problem) then
        Store.StopIgnoring(problem)
        refresh(p)
        ns.Button.Update(0)
        p.hint:SetText("Not ignored any more.")
        return
    end
    local ways = Store.IgnoreWays(problem)
    local words = {
        { "problem", "This problem" },
        { "version", "This problem, until the AddOn is updated" },
        { "addon", "Everything from " .. Text.Display(problem.addon or "") },
    }
    if type(MenuUtil) == "table" and type(MenuUtil.CreateContextMenu) == "function" then
        local ok = Capture.Try("the Ignore menu", MenuUtil.CreateContextMenu, p.ignoreButton, function(_, root)
            root:CreateTitle("Ignore")
            for _, way in ipairs(words) do
                if ways[way[1]] then
                    root:CreateButton(way[2], function()
                        ignore(p, problem, way[1])
                    end)
                end
            end
        end)
        if ok then
            return
        end
    end
    -- Without the game's menu: the smallest way there is, and the hint says how to take it back.
    if ways.problem then
        ignore(p, problem, "problem")
    else
        p.hint:SetText("The game's menu is not there, and this problem can't be ignored alone.")
    end
end

local function pin(p)
    if not p.selected then
        return
    end
    if Store.Pin(p.selected, not p.selected.pinned) then
        refresh(p)
    else
        p.hint:SetText(string.format("%d problems are pinned. Unpin one first.", Store.MAX_PINNED))
    end
end

-- ---------------------------------------------------------------------------------------------
-- Building. Each part raises when a DaylightUI call fails; see Window.lua.
-- ---------------------------------------------------------------------------------------------

local function buildNotice(p)
    local kit = p.kit
    local notice = CreateFrame("Frame", nil, p.frame)
    local back = notice:CreateTexture(nil, "BACKGROUND")
    back:SetTexture("Interface\\Buttons\\WHITE8X8")
    back:SetAllPoints()
    back:SetVertexColor(0.55, 0.1, 0.08, 0.35)
    if kit.styled then
        kit.OnPaint(function(colors)
            back:SetVertexColor(colors.BAD[1], colors.BAD[2], colors.BAD[3], NOTICE_ALPHA)
        end)
    end
    p.noticeText = kit.Text(notice, "base", "TEXT", { 1, 0.85, 0.8 })
    p.noticeText:SetJustifyH("LEFT")
    p.noticeText:SetJustifyV("TOP")
    p.notice = notice
    p.fixAsk = kit.Confirm(notice, { label = FIX_LABEL, ask = CONFIRM_LABEL, run = fix, width = FIX_WIDTH })
    p.fix = p.fixAsk.button
    p.fix:SetPoint("RIGHT", notice, "RIGHT", -8, 0)
    notice:Hide()
end

-- DaylightUI's failures go on to the window, which then takes the plain look. Any other failure leaves the page
-- without tiles.
local function buildTiles(p)
    local kit = p.kit
    p.note = kit.Text(p.frame, "sm", "LABEL", { 0.6, 0.58, 0.52 })
    p.note:SetJustifyH("LEFT")
    if not ns.Tiles then
        return
    end
    local pieces = { text = kit.Text, hover = kit.Hover }
    local top, below
    local ok, err = pcall(function()
        top = ns.Tiles.Make(p.frame, pieces, ns.Tiles.TOP, p.Filter)
        below = ns.Tiles.Make(p.frame, pieces, ns.Tiles.PROBLEM)
    end)
    if not ok then
        if Look.IsRefusal(err) then
            error(err, 0)
        end
        Capture.Fault("the window's tiles", err)
        if top then
            top.frame:Hide()
        end
        return
    end
    p.tiles, p.facts = top, below
    kit.OnPaint(function(colors, card, light)
        for _, strip in ipairs({ p.tiles or false, p.facts or false }) do
            if strip then
                strip.Paint({
                    value = colors.VALUE,
                    quiet = colors.OFF,
                    good = colors.GOOD,
                    warn = colors.WARN,
                    bad = colors.BAD,
                    light = light,
                    fill = card and { card[1], card[2], card[3], 1 } or { 1, 1, 1, 0.04 },
                    button = card and { card[1], card[2], card[3], 1 } or { 1, 1, 1, 0.09 },
                })
            end
        end
    end)
end

local function buildSearch(p)
    local timer
    p.search = p.kit.Input(p.frame, {
        search = true,
        hint = "Search",
        maxLetters = 80,
        onChange = function(text)
            if timer then
                timer:Cancel()
            end
            timer = C_Timer.NewTimer(SEARCH_SECONDS, function()
                timer = nil
                local words = ns.List.Words(text)
                if table.concat(words, " ") ~= table.concat(p.words, " ") then
                    p.words, p.offset = words, 0
                    refresh(p)
                end
            end)
        end,
    })
    p.search:HookScript("OnArrowPressed", function(_, key)
        if key == "UP" or key == "DOWN" then
            step(p, key == "UP" and -1 or 1)
        end
    end)
    p.search:HookScript("OnTabPressed", function()
        stepTab(p, IsShiftKeyDown() and -1 or 1)
    end)
    p.search:HookScript("OnEnterPressed", function()
        openDialog(p)
    end)
end

-- "2 pinned ones stay.", or nil when none is pinned.
local function pinnedStay()
    local pinned = Store.PinnedCount()
    return pinned > 0 and string.format("%d pinned %s.", pinned, pinned == 1 and "one stays" or "ones stay") or nil
end

local function buildList(p)
    local kit = p.kit
    buildSearch(p)
    p.listArea = CreateFrame("Frame", nil, p.frame)
    p.listBar = kit.Scroll(p.listArea, {
        step = WHEEL_ROWS,
        read = function()
            return p.offset, math.max(0, #p.lines - p.rowCount), p.rowCount
        end,
        write = function(value)
            setOffset(p, math.floor(value + 0.5))
        end,
    })
    for _ = 1, ROWS_FIRST do
        addRow(p, kit)
    end
    p.hiddenLine = kit.Text(p.frame, "sm", "WARN")
    p.hiddenLine:SetJustifyH("LEFT")
    p.ignoredChip = kit.Chip(p.frame, "Show ignored", function()
        p.showIgnored = not p.showIgnored
        refresh(p)
    end)
    p.whichButton = kit.Button(p.frame, "Session / all", function()
        p.filter = p.filter == "session" and "all" or "session"
        p.offset = 0
        refresh(p)
    end)
    local said, showTip
    p.clearAsk = kit.Confirm(p.frame, {
        label = "Clear all",
        ask = "Click again",
        run = function()
            ns.Button.ClearAll()
        end,
        changed = function(armed)
            if armed then
                said = "Click again to forget every saved problem. " .. (pinnedStay() or "")
                p.hint:SetText(said)
            elseif p.hint:GetText() == said then
                p.hint:SetText("")
            end
            showTip()
        end,
    })
    p.clearButton = p.clearAsk.button
    showTip = kit.Tip(p.clearButton, function()
        return {
            p.clearAsk.armed and "Click again to clear" or "Clear all",
            "Forgets every saved problem.",
            pinnedStay(),
        }
    end)
end

local function buildDetails(p)
    local kit, frame = p.kit, p.frame
    p.meaning = kit.Text(frame, "lg", "VALUE")
    p.meaning:SetJustifyH("LEFT")
    p.info = kit.Text(frame, "base", "LABEL")
    p.info:SetJustifyH("LEFT")
    p.tabs = {}
    for _, tab in ipairs(TABS) do
        p.tabs[tab[1]] = kit.Tab(frame, tab[2], function()
            choose(p, p.selected, tab[1])
        end)
    end

    p.toolRow = CreateFrame("Frame", nil, frame)
    p.toolRow:SetAllPoints()
    p.keyChip = kit.Chip(p.toolRow, "Only the key lines", function()
        p.keyLines = not p.keyLines
        choose(p, p.selected)
    end)
    p.keepLocals = kit.Button(p.toolRow, "Keep locals from now on", function()
        Store.Set("locals", true)
        p.askedLocals = true
        drawDetails(p, true)
        layout()
    end, nil, 170)
    p.copyAs = kit.Text(p.toolRow, "sm", "LABEL")
    p.copyAs:SetText("Copy as")
    p.copyAs:SetHeight(Look.CHIP_HEIGHT)
    p.formatChips = {}
    for _, format in ipairs(ns.Formats.LIST) do
        p.formatChips[format.key] = kit.Chip(p.toolRow, format.label, function()
            p.CopyAs(format.key)
        end)
    end
    p.localsChip = kit.Chip(p.toolRow, "With locals", function()
        p.withLocals = not p.withLocals
        copyHere(p)
    end)
    p.doing = kit.Input(frame, {
        hint = "What were you doing? It goes into the report.",
        maxLetters = DOING_MAX,
        onChange = function(text)
            text = Capture.Readable(text) or ""
            if text ~= p.said then
                p.said = text
                showText(p)
            end
        end,
    })

    p.box = kit.TextBox(frame)
    p.box.onLost = function(copied)
        p.hint:SetText(copied and Look.PasteHint() or "")
        showText(p)
    end
    p.hint = kit.Text(frame, "sm", "WARN")
    p.hint:SetJustifyH("LEFT")
    p.hint:SetWordWrap(false)

    p.ignoreButton = kit.Button(frame, "Ignore", function()
        ignoreMenu(p)
    end, nil, 104)
    p.pinButton = kit.Button(frame, "Pin", function()
        pin(p)
    end, nil, 64)
    p.reportButton = kit.Button(frame, "Report", function()
        openDialog(p, true)
    end)
    p.copyButton = kit.Button(frame, "Copy", function()
        openDialog(p)
    end, "main")
end

--- Makes the page on `parent` with a kit (Look.Kit). Raises when a DaylightUI call fails.
function PageBugs.Make(kit, parent)
    local p = {
        kit = kit,
        filter = "session",
        tab = "stack",
        words = {},
        folded = {},
        showIgnored = false,
        keyLines = false,
        withLocals = false,
        said = "",
        rows = {},
        lines = {},
        tools = {},
        offset = 0,
        rowCount = 0,
        hidden = { ignored = 0, filter = 0, search = 0, folded = 0, new = 0 },
    }
    p.frame = CreateFrame("Frame", nil, parent)

    --- Shows only one kind of problem (a key of Tiles.KINDS); the same kind again shows all.
    function p.Filter(kind)
        if p.tiles then
            p.kind = p.kind ~= kind and kind or nil
            p.offset = 0
            refresh(p)
        end
    end
    function p.Copy()
        openDialog(p)
    end
    --- Picks the format of a copy (a key of Formats.LIST), remembers it, and selects the text on the Report tab.
    function p.CopyAs(format)
        Store.Set("format", ns.Formats.Key(format))
        copyHere(p)
    end
    function p.Report()
        openDialog(p, true)
    end
    --- Escape: closes the dialog. Returns false when there was none, and the window closes.
    function p.Escape()
        return leaveDialog(p)
    end
    function p.Fix()
        if ns.Replace.CanFix() then
            p.fixAsk.Click()
        end
    end
    --- Shows one problem, for the Blocks page. What could hide it is turned off.
    function p.Open(problem)
        p.Opened()
        p.filter = problem.session == Store.Session() and p.filter or "all"
        p.showIgnored = Store.IsIgnored(problem)
        select(p, problem)
        refresh(p)
        for i, line in ipairs(p.lines) do
            if line.problem == p.selected then
                setOffset(p, i - math.ceil(p.rowCount / 2))
            end
        end
    end
    function p.Refresh()
        refresh(p)
    end
    function p.Layout(width, height)
        return place(p, width, height)
    end
    --- The window opens: nothing from before may hide what is new.
    function p.Opened()
        p.kind, p.folded, p.showIgnored, p.words, p.offset = nil, {}, false, {}, 0
        p.tab = "stack"
        closeDialog(p)
        p.hint:SetText("")
        if (p.search:GetText() or "") ~= "" then
            p.search:SetText("")
        end
    end
    --- The player has the list before them. While something hides a part of it, all stay unread: the line under
    --- the list counts the new ones among them.
    function p.Seen()
        if ns.List.ShowsAll(p.hidden) then
            Store.MarkRead()
        end
    end
    function p.Closed()
        for _, box in ipairs({ p.box.edit, p.search, p.doing }) do
            box:ClearFocus()
        end
        p.fixAsk.Disarm()
        p.clearAsk.Disarm()
        closeDialog(p)
    end
    function p.Wheel(delta)
        if p.dialog and p.dialog.IsOpen() then
            return -- its own parts scroll by themselves
        end
        kit.Wheel(p.listBar, delta, function()
            setOffset(p, p.offset - delta * WHEEL_ROWS)
        end)
    end

    buildNotice(p)
    buildList(p)
    buildDetails(p)
    buildTiles(p)
    return p
end
