-- The Blocks page: one table of what the game refused to do for AddOns. It reads the same problems as the Bugs
-- page, of the kinds "blocked" and "forbidden"; a click on a row opens that problem there. Pages: PageBugs.lua.
local _, ns = ...

local PageBlocks = {}
ns.PageBlocks = PageBlocks

local Capture, Store, Text, Look = ns.Capture, ns.Store, ns.Text, ns.Look

local PAD, GAP = 12, 8
local SEARCH_WIDTH = 220
local TABLE_LEAST = 150 -- the headings and five rows
local LINE = 14
local ABOUT = "The game refuses some actions to AddOns, most of all in a fight. Once in a while is harmless. "
    .. "Tell the author if a button or frame stops working."
local OFF = "Lightning Bug does not list these now."

PageBlocks.COLUMNS = {
    { key = "addon", title = "AddOn", least = 130, grow = 1 },
    { key = "call", title = "What it tried", least = 200, grow = 2 },
    { key = "kind", title = "Kind", least = 76, drop = 3 },
    { key = "times", title = "Times", least = 56, right = true, down = true },
    { key = "last", title = "Last", least = 64, drop = 2, down = true },
    { key = "fight", title = "In a fight", least = 78, drop = 1 },
}

--- The function a blocked action named. Problems from before `call` was kept have it in our own message only.
function PageBlocks.Call(problem)
    local call = Capture.Readable(problem.call)
    if call then
        return call
    end
    local message = Capture.Readable(problem.message) or ""
    return string.match(message, "tried to call the protected function '(.-)'%.?$")
        or string.match(message, "^%[[%u_]+%] (.+)$")
        or "not known"
end

local function makeRow(problem, session)
    local fight = type(problem.context) == "table" and problem.context.fight
    local times = tonumber(session and problem.sessionCount or problem.count) or 1
    local call = PageBlocks.Call(problem)
    local kind = problem.kind == "forbidden" and "forbidden" or "blocked"
    local inFight = fight == true and "yes" or fight == false and "no" or "not known"
    return {
        problem = problem,
        texts = {
            addon = problem.addon or "not known",
            call = call,
            kind = kind,
            times = tostring(times),
            last = Text.Date(problem.last),
            fight = inFight,
        },
        sort = {
            addon = string.lower(problem.addon or "~"),
            call = string.lower(call),
            kind = kind,
            times = times,
            last = tonumber(problem.last),
            fight = inFight,
        },
    }
end

--- The rows of the table, newest first, and how many are left out because the player ignores them. session:
--- only what happened in this one. words: List.Words of the search.
function PageBlocks.Rows(problems, session, words)
    local rows, ignored = {}, 0
    for _, problem in ipairs(problems) do
        local ours = problem.kind == "blocked" or problem.kind == "forbidden"
        if ours and (not session or problem.session == session) then
            local row = makeRow(problem, session)
            local found = ns.List.Holds(string.lower(row.texts.addon .. "\n" .. row.texts.call), words)
            if found and Store.IsIgnored(problem) then
                ignored = ignored + 1
            elseif found then
                rows[#rows + 1] = row
            end
        end
    end
    return rows, ignored
end

--- The rows as a Markdown table, for an author. names: what to swap for <me>.
function PageBlocks.Markdown(rows, names)
    return ns.Client.Summary()
        .. ", Lightning Bug "
        .. tostring(ns.VERSION)
        .. "\n\n"
        .. ns.Table.Markdown(PageBlocks.COLUMNS, rows, names)
end

local function refresh(p)
    local session = p.session and Store.Session() or nil
    local rows, ignored = PageBlocks.Rows(Store.Problems("all"), session, p.words)
    p.allChip.Set(not p.session)
    p.sessionChip.Set(p.session)
    p.table.Set(rows)
    local on = Store.Get("blocked")
    p.about:SetText(on and ABOUT or OFF)
    p.turnOn:SetShown(not on)
    local foot = ""
    if #rows == 0 then
        foot = #p.words > 0 and "Nothing here matches the search."
            or "The game refused nothing" .. (p.session and " this session." or " so far.")
    end
    if ignored > 0 then
        foot = foot .. (foot ~= "" and " " or "") .. ignored .. " ignored."
    end
    p.foot:SetText(foot)
    p.copyButton:SetShown(#rows > 0 or p.copying)
end

local function setCopying(p, on)
    p.copying = on
    p.table.frame:SetShown(not on)
    p.box.scroll:SetShown(on)
    p.kit.SetLabel(p.copyButton, on and "Back to the list" or "Copy the list")
    p.hint:SetText("")
    refresh(p)
    ns.Window.Layout() -- the other words on the button may be wider
end

local function copyList(p)
    if p.copying then
        p.box.edit:ClearFocus()
        setCopying(p, false)
        return
    end
    p.box.Set(Text.Display(PageBlocks.Markdown(p.table.shown, ns.Report.Names())))
    setCopying(p, true)
    p.box.Select()
    p.hint:SetText(Look.CopyHint())
end

local function place(p, width, height)
    local room, y = width - 2 * PAD, 0
    local button = p.turnOn:IsShown() and p.turnOn:GetWidth() + GAP or 0
    p.about:SetWidth(room - button)
    p.about:SetPoint("TOPLEFT", PAD, -4)
    p.turnOn:SetPoint("TOPRIGHT", -PAD, 0)
    local high = Look.Measure(p.about, "GetStringHeight", LINE) + 4
    y = y + math.ceil(math.max(high, button > 0 and Look.BUTTON_HEIGHT or 0)) + GAP
    local items = {}
    for i, region in ipairs({ p.search, p.allChip.button, p.sessionChip.button }) do
        items[i] = { region, region:GetWidth() }
    end
    local rows = Look.Flow(items, room, 6, function(region, x, row)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD + x, -y - row * (Look.BUTTON_HEIGHT + 4))
    end)
    y = y + rows * (Look.BUTTON_HEIGHT + 4) + 4
    local below = PAD + Look.BUTTON_HEIGHT + GAP
    local list = math.max(TABLE_LEAST, height - y - below)
    p.table.frame:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -y)
    p.table.Layout(room, list)
    p.box.scroll:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -y)
    p.box.scroll:SetSize(room, list)
    p.box.SetWidth(room)
    p.copyButton:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    for _, text in ipairs({ p.foot, p.hint }) do
        text:SetPoint("BOTTOMLEFT", PAD, PAD + 6)
        text:SetWidth(room - p.copyButton:GetWidth() - GAP)
    end
    return y + TABLE_LEAST + below
end

--- Makes the page on `parent` with a kit (Look.Kit). Raises when a DaylightUI call fails.
function PageBlocks.Make(kit, parent)
    local p = { kit = kit, words = {}, session = false, copying = false }
    p.frame = CreateFrame("Frame", nil, parent)
    p.about = kit.Text(p.frame, "base", "TEXT")
    p.about:SetJustifyH("LEFT")
    p.turnOn = kit.Button(p.frame, "List blocked actions", function()
        Store.Set("blocked", true)
        ns.Window.Refresh()
    end, nil, 160)
    p.search = kit.Input(p.frame, {
        search = true,
        hint = "Search",
        maxLetters = 80,
        onChange = function(text)
            p.words = ns.List.Words(text)
            if not p.copying and p.table then
                refresh(p)
            end
        end,
    })
    p.search:SetWidth(SEARCH_WIDTH)
    local function scope(session)
        return function()
            p.session = session
            if p.copying then
                setCopying(p, false)
            end
            ns.Window.Refresh()
        end
    end
    p.allChip = kit.Chip(p.frame, "All", scope(false))
    p.sessionChip = kit.Chip(p.frame, "This session", scope(true))
    p.table = ns.Table.Make(kit, p.frame, PageBlocks.COLUMNS, function(row)
        ns.Window.OpenProblem(row.problem)
    end, "last", true)
    p.box = kit.TextBox(p.frame)
    p.box.scroll:Hide()
    p.box.onLost = function(copied)
        p.hint:SetText(copied and Look.PasteHint() or "")
    end
    p.foot = kit.Text(p.frame, "sm", "LABEL")
    p.hint = kit.Text(p.frame, "sm", "WARN")
    for _, text in ipairs({ p.foot, p.hint }) do
        text:SetJustifyH("LEFT")
        text:SetWordWrap(false)
    end
    p.copyButton = kit.Button(p.frame, "Copy the list", function()
        copyList(p)
    end, "main", 120)

    function p.Refresh()
        refresh(p)
    end
    function p.Layout(width, height)
        return place(p, width, height)
    end
    function p.Closed()
        p.search:ClearFocus()
        p.box.edit:ClearFocus()
        if p.copying then
            setCopying(p, false)
        end
    end
    function p.Wheel(delta)
        if not p.copying then
            p.table.Wheel(delta)
        end
    end
    return p
end
