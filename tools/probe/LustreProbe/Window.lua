-- The window: groups on top, the probes of one group at the left, the picked probe at the right, and the Copy view.
-- Plain frames only, so it may be opened, moved and closed in a fight. Last in the .toc, as it reads the list of probes.
local _, ns = ...

local Show, Call = ns.Show, ns.Call

local Window = {}
ns.Window = Window

local GROUPS = {
    { "quick", "1 Quick" },
    { "look", "2 Look" },
    { "fight", "3 Fight" },
    { "change", "4 Change" },
    { "reload", "5 Reload" },
    { "optional", "6 Optional" },
    { "thanks", "7 Thanks" },
    { "flight", "8 Flight" },
}

local ABOUT = {
    quick = 'These only read. "Run all quick checks" below does them in one go.',
    look = "You look, and press the answer that fits.",
    fight = "With easy hostile mobs.",
    change = "These change something for a moment and put it back.",
    reload = "The only two that reload your interface.",
    optional = "They need a battleground, a dungeon or another player. Leave them out if you like.",
    thanks = "Thanks for a buff. Three of these do something others can notice, once for each press. Read the text first.",
    flight = 'Flights and postcards. They only watch, but for one: "Land early now, at the next point" changes your flight.',
}

local WIDTH, HEIGHT, LEFT, TEXT = 842, 580, 270, 430
local frame
local group, picked = "quick", nil
local hint = ""

local function inGroup(name)
    local list = {}
    for _, p in ipairs(ns.probes) do
        if p.group == name then
            list[#list + 1] = p
        end
    end
    return list
end

local function isDone(p)
    local answer = ns.Answer(p)
    return answer ~= nil and #answer.lines > 0 and (p.question == nil or answer.choice ~= nil)
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The report

--- Everything that was found, as one text to paste.
function ns.Report()
    local out = {}
    local function add(text, ...)
        out[#out + 1] = select("#", ...) > 0 and string.format(text, ...) or text
    end
    local _, version, build, _, interface = Call("GetBuildInfo")
    add("LUSTRE PROBE REPORT")
    add(
        "Client %s (%s), interface %s, language %s",
        Show(version),
        Show(build),
        Show(interface),
        Show(select(2, Call("GetLocale")))
    )
    for _, name in ipairs({ "DaylightUI", "Lustre", "!LightningBug" }) do
        local loaded = ns.Get("C_AddOns.IsAddOnLoaded", name) == true
        add(
            "%s: %s",
            name,
            loaded and Show(select(2, Call("C_AddOns.GetAddOnMetadata", name, "Version"))) or "not loaded"
        )
    end
    add("Changes not put back yet: %d", ns.Left())
    local open = {}
    for _, p in ipairs(ns.probes) do
        local answer = ns.Answer(p)
        if answer and (#answer.lines > 0 or answer.choice) then
            add("")
            add("[%s] %s", p.id, p.title)
            add("Plan: %s", p.plan)
            if p.question then
                add("%s -> %s", p.question, answer.choice or "(no answer picked)")
            end
            for _, line in ipairs(answer.lines) do
                add("- " .. line)
            end
        else
            open[#open + 1] = p.id
        end
    end
    add("")
    add("Not done: %s", #open > 0 and table.concat(open, ", ") or "none")
    -- Each line was cleaned when it was written. Once more, as a guild may be known only now.
    return ns.Scrub(table.concat(out, "\n"))
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Actions

--- Runs one button of a probe, when the moment is right for it.
function Window.Step(p, step)
    hint = ""
    if step.combat == "out" and InCombatLockdown() then
        hint = "Not in a fight. Wait until it is over."
    elseif step.combat == "in" and not InCombatLockdown() then
        hint = "This one needs a fight. Attack an easy hostile mob first."
    else
        ns.Guard(p, step.fn)(p)
    end
    Window.Refresh()
end

--- All quick checks, one after another with a short pause, so that no single frame has to do it all.
function Window.Quick()
    local list = {}
    for _, p in ipairs(ns.probes) do
        if p.quick then
            list[#list + 1] = p
        end
    end
    for i, p in ipairs(list) do
        C_Timer.After(0.2 * i, function()
            Window.Step(p, p.steps[1])
            hint = i == #list and "All quick checks are done." or string.format("%d of %d", i, #list)
            Window.Refresh()
        end)
    end
end

function Window.PutBack()
    local left = ns.StopAll()
    if left == 0 then
        hint = "Everything is stopped and put back."
    elseif InCombatLockdown() then
        hint = left .. " things wait for the end of the fight."
    else
        hint = left .. " things are not back yet. Press it again in some seconds."
    end
    Window.Refresh()
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Drawing

local function button(parent, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetScript("OnClick", onClick)
    return b
end

local function text(parent, template, width)
    local fs = parent:CreateFontString(nil, "ARTWORK", template)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWidth(width)
    return fs
end

local function makeCopy()
    local copy = CreateFrame("Frame", nil, frame)
    copy:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -38)
    copy:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 46)
    copy:SetFrameLevel(frame:GetFrameLevel() + 20)
    copy:EnableMouse(true)
    local back = copy:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(copy)
    back:SetColorTexture(0.03, 0.03, 0.04, 1)
    local head = text(copy, "GameFontHighlight", WIDTH - 60)
    head:SetPoint("TOPLEFT", copy, "TOPLEFT", 8, -8)
    head:SetText("The whole report is marked. Press Ctrl+C, or Cmd+C on a Mac, and paste it into the chat with Claude.")
    local scroll = CreateFrame("ScrollFrame", nil, copy, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", copy, "TOPLEFT", 8, -40)
    scroll:SetPoint("BOTTOMRIGHT", copy, "BOTTOMRIGHT", -30, 8)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetMaxLetters(0)
    box:SetFontObject("ChatFontNormal")
    box:SetWidth(WIDTH - 70)
    box:SetScript("OnEscapePressed", function()
        box:ClearFocus()
        copy:Hide()
    end)
    box:SetScript("OnTextChanged", function(_, byPlayer)
        if byPlayer then -- a report is read and copied, never typed into
            box:SetText(copy.report)
            box:HighlightText()
        end
    end)
    scroll:SetScrollChild(box)
    copy.box = box
    copy:Hide()
    return copy
end

--- Opens the Copy view with a fresh report.
function Window.Copy()
    frame.copy = frame.copy or makeCopy()
    local copy = frame.copy
    if copy:IsShown() then
        copy:Hide()
        return
    end
    copy.report = ns.Report()
    copy:Show()
    copy.box:SetText(copy.report)
    copy.box:SetFocus()
    copy.box:HighlightText()
end

local function make()
    frame = CreateFrame("Frame", nil, UIParent)
    Window.frame = frame
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", -160, 0)
    frame:SetFrameStrata("HIGH")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    local edge = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    edge:SetPoint("TOPLEFT", frame, "TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(0.45, 0.4, 0.3, 1)
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(frame)
    back:SetColorTexture(0.06, 0.06, 0.08, 0.97)

    local title = text(frame, "GameFontNormalLarge", 400)
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -12)
    title:SetText("Lustre Probe")
    local close = button(frame, 60, function()
        frame:Hide()
    end)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -10)
    close:SetText("Close")

    frame.tabs = {}
    for i, entry in ipairs(GROUPS) do
        local tab = button(frame, 100, function()
            group, picked, hint = entry[1], inGroup(entry[1])[1], ""
            Window.Refresh()
        end)
        tab:SetPoint("TOPLEFT", frame, "TOPLEFT", 12 + (i - 1) * 102, -42)
        frame.tabs[i] = tab
    end
    frame.about = text(frame, "GameFontHighlightSmall", WIDTH - 30)
    frame.about:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -70)

    frame.rows = {}
    for i = 1, 12 do
        local row = CreateFrame("Button", nil, frame)
        row:SetSize(LEFT, 30)
        row:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -92 - (i - 1) * 32)
        row.lit = row:CreateTexture(nil, "BACKGROUND")
        row.lit:SetAllPoints(row)
        row.lit:SetColorTexture(1, 1, 1, 0.1)
        row.name = text(row, "GameFontHighlightSmall", LEFT - 12)
        row.name:SetPoint("LEFT", row, "LEFT", 6, 0)
        row:SetScript("OnClick", function()
            picked, hint = row.probe, ""
            Window.Refresh()
        end)
        frame.rows[i] = row
    end

    local x = LEFT + 26
    frame.title = text(frame, "GameFontNormal", TEXT)
    frame.title:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -92)
    frame.text = text(frame, "GameFontHighlightSmall", TEXT)
    frame.text:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -112)
    frame.steps = {}
    for i = 1, 6 do -- the fourth to the sixth stand in a second column
        local step = button(frame, 300, function()
            Window.Step(picked, picked.steps[i])
        end)
        local column = math.floor((i - 1) / 3)
        step:SetPoint("TOPLEFT", frame, "TOPLEFT", x + column * (TEXT / 2), -206 - (i - 1) % 3 * 25)
        frame.steps[i] = step
    end
    frame.question = text(frame, "GameFontNormalSmall", TEXT)
    frame.question:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -288)
    frame.choices = {}
    for i = 1, 6 do
        local choice = button(frame, TEXT / 2 - 4, function()
            ns.Choose(picked, picked.choices[i])
        end)
        choice:SetPoint("TOPLEFT", frame, "TOPLEFT", x + (i - 1) % 2 * (TEXT / 2), -316 - math.floor((i - 1) / 2) * 25)
        frame.choices[i] = choice
    end
    frame.lines = text(frame, "GameFontDisableSmall", TEXT)
    frame.lines:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -400)
    frame.lines:SetHeight(108)
    frame.hint = text(frame, "GameFontNormalSmall", WIDTH - 30)
    frame.hint:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, 40)

    local quick = button(frame, 180, Window.Quick)
    quick:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 12)
    quick:SetText("Run all quick checks")
    local put = button(frame, 220, Window.PutBack)
    put:SetPoint("LEFT", quick, "RIGHT", 8, 0)
    put:SetText("Stop all and put everything back")
    local copy = button(frame, 180, Window.Copy)
    copy:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 12)
    copy:SetText("Copy the report")
    frame:Hide()
end

-- The newest lines first, as the list may be longer than the room for it.
local function newest(p)
    local answer = ns.Answer(p)
    if not answer or #answer.lines == 0 then
        return "No answer yet."
    end
    local out = {}
    for i = #answer.lines, math.max(1, #answer.lines - 7), -1 do
        out[#out + 1] = answer.lines[i]
    end
    return table.concat(out, "\n")
end

--- Draws what has changed. Called after each answer; does nothing while the window is closed.
function Window.Refresh()
    if not frame or not frame:IsShown() then
        return
    end
    local list = inGroup(group)
    picked = picked or list[1]
    for i, entry in ipairs(GROUPS) do
        local done, all = 0, inGroup(entry[1])
        for _, p in ipairs(all) do
            done = done + (isDone(p) and 1 or 0)
        end
        frame.tabs[i]:SetText(string.format("%s %d/%d", entry[2], done, #all))
        frame.tabs[i]:SetEnabled(entry[1] ~= group)
        frame.tabs[i]:SetShown(#all > 0) -- a file added since the game started is loaded only after its next start
    end
    frame.about:SetText(ABOUT[group])
    for i, row in ipairs(frame.rows) do
        local p = list[i]
        row.probe = p
        row:SetShown(p ~= nil)
        if p then
            local state = p.running and "|cffffd100running|r  " or isDone(p) and "|cff66dd66done|r  " or ""
            row.name:SetText(state .. p.title)
            row.lit:SetShown(p == picked)
        end
    end
    frame.title:SetText(picked.title)
    frame.text:SetText(picked.text)
    for i, b in ipairs(frame.steps) do
        local step = picked.steps[i]
        b:SetShown(step ~= nil)
        if step then
            b:SetWidth(#picked.steps > 3 and TEXT / 2 - 4 or 300)
            b:SetText(step.label)
        end
    end
    local answer = ns.Answer(picked)
    local chosen = answer and answer.choice
    frame.question:SetShown(picked.question ~= nil)
    if picked.question then
        frame.question:SetText(picked.question .. (chosen and "  Your answer: " .. chosen or ""))
    end
    for i, b in ipairs(frame.choices) do
        local choice = picked.choices and picked.choices[i]
        b:SetShown(choice ~= nil)
        if choice then
            b:SetText(choice)
        end
    end
    frame.lines:SetText(newest(picked))
    frame.hint:SetText(hint)
end

--- Opens the window, on one probe when it is given.
function Window.Open(p)
    if not ns.db then
        return
    end
    if not frame then
        make()
    end
    if p then
        group, picked = p.group, p
    end
    frame:Show()
    Window.Refresh()
end

function Window.Toggle()
    if frame and frame:IsShown() then
        frame:Hide()
    else
        Window.Open()
    end
end

SLASH_LUSTREPROBE1 = "/lprobe"
SlashCmdList.LUSTREPROBE = Window.Toggle
