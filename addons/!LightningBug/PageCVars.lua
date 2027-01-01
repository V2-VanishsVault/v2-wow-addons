-- The CVars page: the game's settings, first those that differ from their default. Lightning Bug shows them and
-- never changes one. CVars.lua reads; the page reads anew each time it opens, and for "Look again".
--
-- Below the table stands all that is known about the picked setting. "Copy the reset line" puts the line to type in
-- chat into that same box, selected for the copy keys. Pages: PageBugs.lua.
local _, ns = ...

local PageCVars = {}
ns.PageCVars = PageCVars

local Text, Look, CVars = ns.Text, ns.Look, ns.CVars

local PAD, GAP = 12, 8
local LINE = Look.LINE
local SEARCH_WIDTH = 220
local BOX_HEIGHT = 96 -- all about the picked setting
local TABLE_LEAST = 150 -- the headings and five rows
local ABOUT = "The game's settings, also called CVars. Lightning Bug only shows them and never changes one."
local READING = "Reading the settings..."
local BROKEN = "That broke. The error is in the list."
local PICK = "Click a setting to read more about it."
local NONE = "-"

PageCVars.COLUMNS = {
    { key = "name", title = "Setting", least = 220, grow = 2 },
    { key = "value", title = "Now", least = 130, grow = 1 },
    { key = "default", title = "Default", least = 130, grow = 1 },
}

local function makeRow(setting)
    local texts = { name = setting.name, value = setting.value, default = setting.default or NONE }
    local row = { setting = setting, texts = texts, sort = { name = string.lower(setting.name) } }
    for _, key in ipairs({ "value", "default" }) do
        row.sort[key] = string.lower(texts[key])
    end
    return row
end

--- The rows for a search (List.Words), by name. all: those at their default too.
function PageCVars.Rows(settings, all, words)
    local rows = {}
    for _, setting in ipairs(settings) do
        if
            (all or setting.differs)
            and ns.List.Holds(string.lower(setting.name .. "\n" .. (setting.help or "")), words)
        then
            rows[#rows + 1] = makeRow(setting)
        end
    end
    return rows
end

--- All about one setting, as lines of text.
function PageCVars.Describe(setting)
    local lines = {
        setting.name,
        "Now: " .. setting.value,
        "Default: " .. (setting.default or "the game names none"),
    }
    lines[#lines + 1] = CVars.Help(setting)
    if setting.account or setting.character then
        lines[#lines + 1] = "Kept on the game's server for "
            .. (setting.character and "this character." or "the account.")
    end
    if setting.locked then
        lines[#lines + 1] = "Locked: you can't change it now."
    end
    if setting.readOnly then
        lines[#lines + 1] = "Read-only: nobody can change it."
    end
    if setting.secure then
        lines[#lines + 1] = "Secure: only the game may change it."
    end
    return table.concat(lines, "\n")
end

local function counted(count, one, many)
    return count .. " " .. (count == 1 and one or many)
end

--- The line under the page: what was read, how long it took, and what is missing.
function PageCVars.Foot(result, run, rows)
    local out = { counted(rows, "setting", "settings") .. " of " .. #result.settings .. "." }
    out[2] = "Read " .. ns.Slices.Words(run) .. "."
    if result.private > 0 then
        out[#out + 1] = result.private .. " left out: they may name you or your account."
    end
    if result.refused > 0 then
        out[#out + 1] = "No value for " .. result.refused .. "."
    end
    return table.concat(out, " ")
end

local function drawPicked(p)
    local setting = p.picked
    p.box.Set(Text.Display(setting and PageCVars.Describe(setting) or PICK))
    p.copyButton:SetShown(setting ~= nil and CVars.ResetLine(setting) ~= nil and setting.differs)
end

local function draw(p)
    p.differChip.Set(not p.all)
    p.allChip.Set(p.all)
    if not p.result then
        return
    end
    local rows = PageCVars.Rows(p.result.settings, p.all, p.words)
    for _, row in ipairs(rows) do
        row.mark = p.picked and row.setting.name == p.picked.name and Look.GOLD or nil
    end
    p.table.Set(rows)
    p.foot:SetText(PageCVars.Foot(p.result, p.readBy, #rows))
    ns.Window.Layout() -- it may need another line
end

-- Another setting, or none. The copy is given up first, so the box may change.
local function pick(p, setting)
    p.box.edit:ClearFocus()
    p.hint:SetText("")
    p.foot:Show()
    p.picked = setting
    drawPicked(p)
    for _, row in ipairs(p.table.shown) do
        row.mark = setting and row.setting.name == setting.name and Look.GOLD or nil
    end
    p.table.Draw()
end

local function start(p)
    if p.run then
        return
    end
    p.fresh = true -- also when it fails: the error refreshes this page, and it must not try again by itself
    p.foot:SetText(READING)
    p.run = CVars.Read(function(result, run)
        p.run = nil
        if not result then
            p.foot:SetText(BROKEN)
            return
        end
        p.result, p.readBy = result, run
        local before = p.picked and p.picked.name
        if before then
            p.picked = nil
            for _, setting in ipairs(result.settings) do
                p.picked = setting.name == before and setting or p.picked
            end
        end
        draw(p)
        if not p.box.selecting then
            drawPicked(p)
        end
    end)
end

local function copyReset(p)
    local line = p.picked and CVars.ResetLine(p.picked)
    if line then
        p.box.Set(Text.Display(line))
        p.box.Select()
        p.hint:SetText(Look.CopyHint())
        p.foot:Hide()
    end
end

local function place(p, width, height)
    local room = width - 2 * PAD
    p.about:SetWidth(room)
    p.about:SetPoint("TOPLEFT", PAD, -4)
    local y = math.ceil(Look.Measure(p.about, "GetStringHeight", LINE)) + 4 + GAP
    local items = {}
    for i, region in ipairs({ p.search, p.differChip.button, p.allChip.button, p.again }) do
        items[i] = { region, region:GetWidth() }
    end
    local rows = Look.Flow(items, room, 6, function(region, x, row)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD + x, -y - row * (Look.BUTTON_HEIGHT + 4))
    end)
    y = y + rows * (Look.BUTTON_HEIGHT + 4) + 4
    local foot = Look.Foot(p, room, PAD) + GAP
    local list = math.max(TABLE_LEAST, height - y - GAP - BOX_HEIGHT - foot)
    p.table.frame:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -y)
    p.table.Layout(room, list)
    p.box.scroll:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, -y - list - GAP)
    p.box.scroll:SetSize(room, BOX_HEIGHT)
    p.box.SetWidth(room)
    return y + TABLE_LEAST + GAP + BOX_HEIGHT + foot
end

--- Makes the page on `parent` with a kit (Look.Kit). Raises when a DaylightUI call fails.
function PageCVars.Make(kit, parent)
    local p = { kit = kit, words = {}, all = false, fresh = false }
    p.frame = CreateFrame("Frame", nil, parent)
    p.about = kit.Text(p.frame, "base", "TEXT")
    p.about:SetText(ABOUT)
    p.search = kit.Input(p.frame, {
        search = true,
        hint = "Search all settings",
        maxLetters = 80,
        onChange = function(text)
            local began = #p.words == 0
            p.words = ns.List.Words(text)
            if p.table then
                p.all = p.all or began and #p.words > 0 -- a search finds any setting
                draw(p)
            end
        end,
    })
    p.search:SetWidth(SEARCH_WIDTH)
    local function scope(all)
        return function()
            p.all = all
            draw(p)
        end
    end
    p.differChip = kit.Chip(p.frame, "Not the default", scope(false))
    p.allChip = kit.Chip(p.frame, "All", scope(true))
    p.again = kit.Button(p.frame, "Look again", function()
        start(p)
    end, nil, 100)
    p.table = ns.Table.Make(kit, p.frame, PageCVars.COLUMNS, function(row)
        pick(p, row.setting)
    end, "name")
    p.box = kit.TextBox(p.frame)
    p.foot = kit.Text(p.frame, "sm", "LABEL")
    p.hint = kit.Text(p.frame, "sm", "WARN")
    for _, text in ipairs({ p.about, p.foot, p.hint }) do
        text:SetJustifyH("LEFT")
    end
    p.box.onLost = function(copied)
        p.hint:SetText(copied and "Now paste it into the chat box and press Enter." or "")
        p.foot:SetShown(not copied)
        drawPicked(p)
    end
    p.copyButton = kit.Button(p.frame, "Copy the reset line", function()
        copyReset(p)
    end, "main", 150)
    p.copyButton:Hide()
    p.box.Set(Text.Display(PICK))

    function p.Refresh() -- a new error changes nothing here
        if not p.fresh and p.frame:IsVisible() then -- not behind "About"
            draw(p)
            start(p)
        end
    end
    function p.Layout(width, height)
        return place(p, width, height)
    end
    function p.Closed()
        if p.run then
            p.run.Stop()
            p.run = nil
        end
        p.fresh = false
        p.search:ClearFocus()
        p.box.edit:ClearFocus()
        p.hint:SetText("")
        p.foot:Show()
    end
    function p.Wheel(delta)
        p.table.Wheel(delta)
    end
    return p
end
