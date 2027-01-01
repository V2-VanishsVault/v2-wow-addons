-- The Settings page: every switch /lbug has, in the same words. What each one means for the code is in Store.lua.
-- The format of a copy is not here: it stands on the Report tab. Pages: PageBugs.lua.
--
-- As on DaylightUI's pages, and the same without it (ADR-0196): a setting that is not at its default has a small
-- round arrow after its name that puts it back, the first line says how many there are, and "Reset settings" puts
-- all of them back with two clicks. Every reset goes through the entry's own `set`, as a click on its switch does.
-- A row has a faint light under the mouse, and a click anywhere on a switch's row is a click on the switch.
local ADDON, ns = ...

local PageSettings = {}
ns.PageSettings = PageSettings

local Capture, Store, Look = ns.Capture, ns.Store, ns.Look

local PAD, GAP = 12, 14
local SWITCH_ROOM = 52
local LINE = 14
local ARROW_ROOM = 24 -- after a name
local NOTHING_CHANGED = "Every setting is as it was at first."

local function minimapShown()
    return ns.MinimapButton ~= nil and not ns.MinimapButton.IsHidden()
end

-- { key, title, words } is a switch, with `choices` a row of chips. A setting that does more than save has `set`,
-- one that is not in Store.DEFAULTS has `default`.
PageSettings.LIST = {
    { key = "group", title = "Group by AddOn", words = "One heading for each AddOn in the list." },
    {
        key = "locals",
        title = "Keep local variables",
        words = "Helps authors. Can hold names and chat text, so they go into a copy only when you tick them.",
    },
    { key = "blocked", title = "Blocked actions", words = "List what the game refused to do for an AddOn." },
    { key = "warnings", title = "Warnings", words = "List the game's warnings about AddOns that still ran." },
    {
        key = "perf",
        title = "Record performance",
        words = '"Always" also records in a fight, every 5 seconds.',
        choices = { { "off", "Never" }, { "window", "While the page is open" }, { "always", "Always" } },
        set = function(value)
            ns.Profile.SetMode(value)
        end,
    },
    { key = "chain", title = "Pass errors on", words = "The game's own error window gets them too." },
    {
        key = "button",
        title = "Bug button",
        words = "The small glowing bug on your screen.",
        choices = { { "always", "Always" }, { "errors", "When there are errors" }, { "never", "Never" } },
        set = function(value)
            Store.Set("button", value)
            ns.Button.Update(0)
        end,
    },
    {
        key = "locked",
        title = "Lock the bug button",
        words = "It can't be dragged then.",
        set = function(value)
            ns.Button.SetLocked(value)
        end,
    },
    {
        key = "minimap",
        title = "Minimap button",
        words = "The bug at the edge of the minimap.",
        get = minimapShown,
        default = true,
        set = function(value)
            ns.MinimapButton.SetShown(value)
        end,
    },
    {
        key = "sound",
        title = "Sound",
        words = "For a problem you have not had this session.",
        choices = { { "buzz", "Buzz" }, { "game", "The game's" }, { "none", "None" } },
        play = true,
    },
    {
        key = "news",
        title = "Show what's new after updates",
        words = "Opens the news once after an update.",
        get = function()
            local lib = LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
            return not lib or not lib.NewsOn or lib.NewsOn(ADDON)
        end,
        default = true,
        set = function(value)
            local lib = LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
            if lib and lib.SetNews then
                lib.SetNews(ADDON, value)
            end
        end,
    },
    { key = "chat", title = "Say new problems in chat", words = "One line for each." },
    { key = "loadmessage", title = "Say the version at login", words = "One line in chat." },
}

function PageSettings.Get(entry)
    if entry.get then
        return entry.get()
    end
    return Store.Get(entry.key)
end

function PageSettings.Default(entry)
    if entry.default ~= nil then
        return entry.default
    end
    return Store.DEFAULTS[entry.key]
end

function PageSettings.IsChanged(entry)
    return PageSettings.Get(entry) ~= PageSettings.Default(entry)
end

local function write(entry, value)
    if entry.set then
        entry.set(value)
    else
        Store.Set(entry.key, value)
    end
end

--- Puts one setting back.
function PageSettings.Reset(entry)
    PageSettings.Set(entry, PageSettings.Default(entry))
end

--- Puts every setting of this page back. One that fails is recorded and does not stop the others.
function PageSettings.ResetAll()
    for _, entry in ipairs(PageSettings.LIST) do
        if PageSettings.IsChanged(entry) then
            Capture.Try("resetting a setting", write, entry, PageSettings.Default(entry))
        end
    end
    ns.Window.Refresh()
end

--- Changes a setting as its /lbug command does.
function PageSettings.Set(entry, value)
    write(entry, value)
    -- With the minimap button off too (ADR-0102), say how to get either back.
    local hint = (entry.key == "button" or entry.key == "minimap") and ns.MinimapButton
    hint = hint and ns.MinimapButton.BothHiddenHint()
    if hint then
        ns.Say(hint)
    end
    ns.Window.Refresh()
end

-- A value in the words of the page.
local function valueWords(entry, value)
    for _, choice in ipairs(entry.choices or {}) do
        if choice[1] == value then
            return choice[2]
        end
    end
    return value and "On" or "Off"
end

-- What lies behind a row: it takes the mouse beside the controls, and holds the light.
local function makeBack(parent, row)
    local back = CreateFrame("Button", nil, parent)
    back:SetFrameLevel(parent:GetFrameLevel()) -- under the controls
    row.back, row.light = back, back:CreateTexture(nil, "BACKGROUND")
    row.light:SetAllPoints(back)
    row.light:SetColorTexture(1, 1, 1, 0.03)
    row.light:Hide()
    local function enter()
        row.light:Show()
    end
    local function leave()
        if not back:IsMouseOver() then
            row.light:Hide()
        end
    end
    back:SetScript("OnHide", function() -- the page was left under the mouse
        row.light:Hide()
    end)
    local controls = { back, row.reset.button, row.play }
    if row.switch then
        controls[#controls + 1] = row.switch.button
        back:SetScript("OnClick", function()
            row.switch.button:Click()
        end)
    end
    for _, chip in ipairs(row.chips) do
        controls[#controls + 1] = chip.button
    end
    for _, control in pairs(controls) do
        control:HookScript("OnEnter", enter)
        control:HookScript("OnLeave", leave)
    end
end

local function makeRow(kit, parent, entry)
    local row = { entry = entry, chips = {} }
    row.title = kit.Text(parent, "lg", "VALUE")
    row.title:SetText(entry.title)
    row.words = kit.Text(parent, "base", "LABEL")
    row.words:SetText(entry.words)
    for _, text in ipairs({ row.title, row.words }) do
        text:SetJustifyH("LEFT")
    end
    row.reset = kit.Reset(parent, function()
        return "Reset", "Back to: " .. valueWords(entry, PageSettings.Default(entry))
    end, function()
        PageSettings.Reset(entry)
    end)
    if entry.choices then
        for i, choice in ipairs(entry.choices) do
            row.chips[i] = kit.Chip(parent, choice[2], function()
                PageSettings.Set(entry, choice[1])
            end)
        end
        if entry.play then
            row.play = kit.Button(parent, "Play it", function()
                ns.Say(ns.Button.TestSound())
            end, nil, 72)
        end
    else
        row.switch = kit.Switch(parent, function()
            PageSettings.Set(entry, not PageSettings.Get(entry))
        end)
    end
    makeBack(parent, row)
    return row
end

--- Makes the page on `parent` with a kit (Look.Kit). Raises when a DaylightUI call fails.
function PageSettings.Make(kit, parent)
    local p = { kit = kit, rows = {} }
    p.frame = CreateFrame("Frame", nil, parent)
    p.scroll = CreateFrame("ScrollFrame", nil, p.frame)
    p.content = CreateFrame("Frame", nil, p.scroll)
    p.scroll:SetScrollChild(p.content)
    p.changed = kit.Text(p.content, "base", "LABEL")
    p.changed:SetJustifyH("LEFT")
    p.resetAsk = kit.Confirm(p.content, {
        label = "Reset settings",
        ask = "Click again",
        run = PageSettings.ResetAll,
        width = 120,
    })
    p.resetButton = p.resetAsk.button
    kit.Tip(p.resetButton, function()
        return { "Reset settings", "Puts every setting on this page back. Your errors and pins stay." }
    end)
    for i, entry in ipairs(PageSettings.LIST) do
        p.rows[i] = makeRow(kit, p.content, entry)
    end
    p.bar = kit.ScrollWheel(p.scroll)

    function p.Refresh()
        local changed = 0
        for _, row in ipairs(p.rows) do
            local isChanged = PageSettings.IsChanged(row.entry)
            changed = changed + (isChanged and 1 or 0)
            row.reset.Set(isChanged)
            local value = PageSettings.Get(row.entry)
            if row.switch then
                row.switch.Set(value == true)
            end
            for i, chip in ipairs(row.chips) do
                chip.Set(row.entry.choices[i][1] == value)
            end
        end
        if changed == 0 then
            p.resetAsk.Disarm()
            p.changed:SetText(NOTHING_CHANGED)
        else
            p.changed:SetText(
                changed == 1 and "1 setting on this page is changed" or changed .. " settings on this page are changed"
            )
        end
        p.resetButton:SetShown(changed > 0)
    end
    function p.Closed()
        p.resetAsk.Disarm()
    end

    function p.Layout(width, height)
        local room = width - 2 * PAD - 4
        p.scroll:SetPoint("TOPLEFT", p.frame, "TOPLEFT", PAD, 0)
        p.scroll:SetSize(room, math.max(1, height - PAD))
        -- The button keeps its room while it is hidden, so that nothing moves under the mouse.
        p.resetButton:ClearAllPoints()
        p.resetButton:SetPoint("TOPRIGHT", p.content, "TOPRIGHT", 0, 0)
        p.changed:ClearAllPoints()
        p.changed:SetPoint("TOPLEFT", p.content, "TOPLEFT", 0, -5)
        p.changed:SetWidth(math.max(1, room - p.resetButton:GetWidth() - GAP))
        local first = 5 + math.ceil(Look.Measure(p.changed, "GetStringHeight", LINE))
        local y = math.max(Look.BUTTON_HEIGHT, first) + GAP
        for _, row in ipairs(p.rows) do
            local top = y - GAP / 2
            local function put(region, x, high)
                region:ClearAllPoints()
                region:SetPoint("TOPLEFT", p.content, "TOPLEFT", x, -y)
                y = y + math.ceil(high)
            end
            if row.switch then
                row.switch.button:ClearAllPoints()
                row.switch.button:SetPoint("TOPLEFT", p.content, "TOPLEFT", 0, -y)
            end
            local wide = room - SWITCH_ROOM
            row.title:SetWidth(wide - ARROW_ROOM)
            local named = math.min(Look.Measure(row.title, "GetStringWidth", wide), wide - ARROW_ROOM)
            row.reset.button:ClearAllPoints()
            row.reset.button:SetPoint("LEFT", p.content, "TOPLEFT", SWITCH_ROOM + math.ceil(named) + 4, -y - LINE / 2)
            put(row.title, SWITCH_ROOM, Look.Measure(row.title, "GetStringHeight", LINE) + 2)
            row.words:SetWidth(wide)
            put(row.words, SWITCH_ROOM, Look.Measure(row.words, "GetStringHeight", LINE))
            local items = {}
            for i, chip in ipairs(row.chips) do
                items[i] = { chip.button, chip.button:GetWidth() }
            end
            if row.play then
                items[#items + 1] = { row.play, row.play:GetWidth() }
            end
            if #items > 0 then
                y = y + 6
                local rows = Look.Flow(items, wide, 6, function(region, x, line)
                    region:ClearAllPoints()
                    region:SetPoint(
                        "TOPLEFT",
                        p.content,
                        "TOPLEFT",
                        SWITCH_ROOM + x,
                        -y - line * (Look.BUTTON_HEIGHT + 4)
                    )
                end)
                y = y + rows * (Look.BUTTON_HEIGHT + 4) - 4
            end
            y = y + GAP
            row.back:ClearAllPoints()
            row.back:SetPoint("TOPLEFT", p.content, "TOPLEFT", 0, -top)
            row.back:SetSize(room, y - GAP / 2 - top)
        end
        p.content:SetSize(room, y)
        return 0 -- it scrolls
    end
    return p
end
