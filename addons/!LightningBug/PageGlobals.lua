-- The Globals page: the names AddOns put into the shared space. On the left the AddOns with their counts, on the
-- right the names of the picked one, those that look like a forgotten `local` first. Globals.lua looks and judges.
--
-- It looks by itself once, when the page first opens out of a fight, and again only for a click. The answer lives
-- as long as the window does and is never saved. Pages: PageBugs.lua.
local _, ns = ...

local PageGlobals = {}
ns.PageGlobals = PageGlobals

local Capture, Text, Look = ns.Capture, ns.Text, ns.Look
local Globals = ns.Globals

local PAD, GAP = 12, 8
local LINE = Look.LINE
local BETWEEN = 20 -- the left table's scroll pill stands here
local LEFT_SHARE, LEFT_LEAST, LEFT_MOST = 0.38, 290, 440
local TABLE_LEAST = 150 -- the headings and five rows
local MAX_COPY = 500 -- rows: a text box with thousands stops the game for a moment
local ABOUT = "A name here is not an error. Short, common names can overwrite those of another AddOn."
local LOOKING = "Looking at every name..."
local FIGHT = "Not in a fight. Try again after it."
local BROKEN = "That broke. The error is in the list."
local CANNOT = "The game does not say here who made a name."
local NOTHING = "Not looked yet."
local NOBODY_PICKED = "Pick an AddOn on the left."

local function says(words)
    return function()
        return words
    end
end

PageGlobals.ADDONS = {
    { key = "addon", title = "AddOn", least = 110, grow = 1 },
    {
        key = "odd",
        title = "Odd",
        least = 48,
        right = true,
        down = true,
        tip = says("Names that look like a forgotten local: very short, or a common word."),
    },
    {
        key = "all",
        title = "All",
        least = 48,
        right = true,
        down = true,
        tip = says("All names this AddOn wrote last."),
    },
}
PageGlobals.NAMES = {
    { key = "name", title = "Name", least = 160, grow = 2 },
    { key = "kind", title = "Holds", least = 70 },
    { key = "why", title = "Why it stands out", least = 130, grow = 1 },
}

local function addonRow(addon)
    local title = addon.folder or Globals.NOBODY
    local odd, all = addon.counts[Globals.ODD], #addon.names
    return {
        addon = addon,
        texts = { addon = title, odd = tostring(odd), all = tostring(all) },
        sort = { addon = string.lower(title), odd = odd, all = all },
    }
end

local function nameRow(entry)
    local low = string.lower(entry.name)
    return {
        texts = { name = entry.name, kind = entry.kind, why = entry.why },
        sort = { name = low, kind = entry.kind, why = entry.group .. entry.why .. "\n" .. low },
        mark = entry.group == Globals.ODD and Look.GOLD or nil,
    }
end

--- The names of an AddOn as rows; the expected ones only when asked for.
function PageGlobals.Rows(addon, expected)
    local rows = {}
    for _, entry in ipairs(addon.names) do
        if expected or entry.group ~= Globals.EXPECTED then
            rows[#rows + 1] = nameRow(entry)
        end
    end
    return rows
end

--- "Foo: 2 look like a forgotten local, 1 other, 4 expected."
function PageGlobals.Summary(addon)
    local odd, other, expected = unpack(addon.counts)
    return string.format(
        "%s: %d %s like a forgotten local, %d %s, %d expected.",
        addon.folder or Globals.NOBODY,
        odd,
        odd == 1 and "looks" or "look",
        other,
        other == 1 and "other" or "others",
        expected
    )
end

--- What an author gets: the AddOn, its version, the client and the names shown, at most 500.
function PageGlobals.Markdown(addon, rows, names)
    local first = { unpack(rows, 1, math.min(#rows, MAX_COPY)) }
    local rest = #rows > MAX_COPY and "\n\nAnd " .. #rows - MAX_COPY .. " more." or ""
    local who = Globals.NOBODY
    if addon.folder then
        who = ns.Formats.Literal(Text.Scrub(Text.Escape(addon.folder), names))
            .. " "
            .. ns.Formats.Literal(Text.Escape(ns.Report.Version(addon.folder)))
    end
    return "Global names of "
        .. who
        .. " ("
        .. ns.Client.Summary()
        .. ", Lightning Bug "
        .. tostring(ns.VERSION)
        .. ")\n\n"
        .. ns.Table.Markdown(PageGlobals.NAMES, first, names)
        .. rest
end

local function isMouseOver(frame)
    local over = frame:IsMouseOver()
    return not Capture.IsSecret(over) and over == true
end

local function drawNames(p)
    local addon = p.picked
    p.names.Set(addon and PageGlobals.Rows(addon, p.expected) or {})
    p.summary:SetText(addon and Text.Display(PageGlobals.Summary(addon)) or NOBODY_PICKED)
    p.expectedChip.Set(p.expected)
    p.copyButton:SetShown(p.copying or #p.names.shown > 0)
end

local function setCopying(p, on)
    p.copying = on
    p.names.frame:SetShown(not on)
    p.box.scroll:SetShown(on)
    p.kit.SetLabel(p.copyButton, on and "Back to the list" or "Copy the list")
    p.hint:SetText("")
    p.foot:SetShown(not on)
    drawNames(p)
    ns.Window.Layout() -- the other words on the button may be wider
end

local function pick(p, row)
    p.picked = row and row.addon or nil
    for _, other in ipairs(p.addons.shown) do
        other.mark = other == row and Look.GOLD or nil
    end
    p.addons.Draw()
    if p.copying then
        p.box.edit:ClearFocus()
        setCopying(p, false)
    else
        drawNames(p)
        ns.Window.Layout() -- the words above the names may need another line
    end
end

local WHY = { fight = FIGHT, broken = BROKEN, cannot = CANNOT }

-- The result is here, or the reason why there is none; an older result stays.
local function arrived(p, result, why, run)
    p.run = nil
    if not result then
        p.foot:SetText(WHY[why])
        return
    end
    p.result = result
    local rows, before = {}, p.picked and p.picked.folder
    for i, addon in ipairs(result.addons) do
        rows[i] = addonRow(addon)
    end
    table.sort(rows, function(a, b) -- the order of equal ones
        return a.sort.addon < b.sort.addon
    end)
    p.addons.Set(rows)
    local picked = p.addons.shown[1]
    for _, row in ipairs(p.addons.shown) do
        picked = before and row.addon.folder == before and row or picked
    end
    pick(p, picked)
    local foot = result.asked .. " names looked at " .. ns.Slices.Words(run) .. "."
    if result.refused > 0 then
        foot = foot .. " The game gave no answer for " .. result.refused .. "."
    end
    p.foot:SetText(foot)
    ns.Window.Layout() -- it may need another line
end

local function start(p)
    if p.run then
        return
    end
    local why
    p.run, why = Globals.Look(function(result, reason, run)
        arrived(p, result, reason, run)
    end)
    p.foot:SetText(p.run and LOOKING or WHY[why])
    -- By itself only once: a look that failed puts an error in the list, which refreshes this page.
    p.tried = p.tried or why ~= "fight"
end

local function copyList(p)
    if p.copying then
        p.box.edit:ClearFocus()
        setCopying(p, false)
        return
    end
    p.box.Set(Text.Display(PageGlobals.Markdown(p.picked, p.names.shown, ns.Report.Names())))
    setCopying(p, true)
    p.box.Select()
    p.hint:SetText(Look.CopyHint())
end

local function place(p, width, height)
    local room = width - 2 * PAD
    p.about:SetWidth(room)
    p.about:SetPoint("TOPLEFT", PAD, -4)
    local y = math.ceil(Look.Measure(p.about, "GetStringHeight", LINE)) + 4 + GAP
    local items = {}
    for i, region in ipairs({ p.again, p.expectedChip.button }) do
        items[i] = { region, region:GetWidth() }
    end
    local rows = Look.Flow(items, room, GAP, function(region, x, row)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD + x, -y - row * (Look.BUTTON_HEIGHT + 4))
    end)
    y = y + rows * (Look.BUTTON_HEIGHT + 4) + 4
    local head = math.ceil(Look.Measure(p.summary, "GetStringHeight", LINE)) + 6
    local below = Look.Foot(p, room, PAD) + GAP
    local left = math.floor(math.max(LEFT_LEAST, math.min(LEFT_MOST, room * LEFT_SHARE)))
    local right = room - left - BETWEEN
    local list = math.max(TABLE_LEAST, height - y - head - below)
    p.addons.frame:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -y)
    p.addons.Layout(left, list + head)
    p.summary:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD + left + BETWEEN, -y)
    p.summary:SetWidth(right)
    p.names.frame:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD + left + BETWEEN, -y - head)
    p.names.Layout(right, list)
    p.box.scroll:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD + left + BETWEEN, -y - head)
    p.box.scroll:SetSize(right, list)
    p.box.SetWidth(right)
    return y + head + TABLE_LEAST + below
end

--- Makes the page on `parent` with a kit (Look.Kit). Raises when a DaylightUI call fails.
function PageGlobals.Make(kit, parent)
    local p = { kit = kit, expected = false, copying = false, tried = false }
    p.frame = CreateFrame("Frame", nil, parent)
    p.about = kit.Text(p.frame, "base", "TEXT")
    p.about:SetText(ABOUT)
    p.again = kit.Button(p.frame, "Look again", function()
        start(p)
    end, nil, 100)
    p.expectedChip = kit.Chip(p.frame, "Show expected names", function()
        p.expected = not p.expected
        if p.copying then
            setCopying(p, false)
        else
            drawNames(p)
        end
    end)
    kit.Tip(p.expectedChip.button, function()
        return {
            "Show expected names",
            "Slash commands, key bindings, saved variables, frames, and names that begin with the AddOn's own.",
        }
    end)
    p.addons = ns.Table.Make(kit, p.frame, PageGlobals.ADDONS, function(row)
        pick(p, row)
    end, "odd", true)
    p.summary = kit.Text(p.frame, "base", "VALUE")
    -- A row does nothing: its tooltip has the whole name.
    p.names = ns.Table.Make(kit, p.frame, PageGlobals.NAMES, function() end, "why")
    p.box = kit.TextBox(p.frame)
    p.box.scroll:Hide()
    p.box.onLost = function(copied)
        p.hint:SetText(copied and Look.PasteHint() or "")
    end
    p.foot = kit.Text(p.frame, "sm", "LABEL")
    p.hint = kit.Text(p.frame, "sm", "WARN")
    for _, text in ipairs({ p.about, p.summary, p.foot, p.hint }) do
        text:SetJustifyH("LEFT")
    end
    p.foot:SetText(NOTHING)
    p.summary:SetText(NOBODY_PICKED)
    p.copyButton = kit.Button(p.frame, "Copy the list", function()
        copyList(p)
    end, "main", 120)
    p.copyButton:Hide()

    function p.Refresh()
        if not p.tried and not p.run and p.frame:IsVisible() then -- not behind "About"
            start(p)
        end
    end
    function p.Layout(width, height)
        return place(p, width, height)
    end
    function p.Closed()
        if p.run then -- it starts anew with the next opening
            p.run.Stop()
            p.run, p.tried = nil, false
            p.foot:SetText(NOTHING)
        end
        p.box.edit:ClearFocus()
        if p.copying then
            setCopying(p, false)
        end
    end
    function p.Wheel(delta)
        if isMouseOver(p.addons.frame) then
            p.addons.Wheel(delta)
        elseif not p.copying then
            p.names.Wheel(delta)
        end
    end
    return p
end
