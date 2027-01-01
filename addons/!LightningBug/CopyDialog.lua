-- The copy dialog: the report to copy, and where it can go. It stands in the place of the Bugs page while it is
-- open, for any AddOn.
--
-- Right: the text, selected and with the focus, so that Copy and then the copy keys are all it takes. Left: which
-- AddOn it is about (a choice only while the blame is not sure), then one row for each place its author names
-- (Authors.lua), best first, and "Just the text" last. Copy opens on "Just the text" in the format picked last,
-- Report on the best place. A click on a row puts what belongs there into the box; "Copy the address" puts the
-- place's address there.
--
-- Lightning Bug sends nothing and opens nothing: an AddOn has no network, browser or clipboard. It cannot see
-- either whether a copy worked, so the text stays until the player goes on. Local variables go only into "Just
-- the text", and only when ticked.
--
-- PageBugs.lua makes it once, on the first Copy, and tells it when to open. It draws only when the player does
-- something, never on a refresh.
local _, ns = ...

local CopyDialog = {}
ns.CopyDialog = CopyDialog

local Capture, Store, Text, Look = ns.Capture, ns.Store, ns.Text, ns.Look
local Report, Formats, Authors = ns.Report, ns.Formats, ns.Authors

local PAD, GAP = 12, 8
local ROW_HEIGHT, LINE = 24, 14
local LEFT_SHARE, LEFT_LEAST, LEFT_MOST = 0.32, 250, 380
local BOX_LEAST = 100
local MAX_ADDONS, MAX_ROWS = 4, 10

CopyDialog.FOOTER = "Lightning Bug sends nothing. Names of your characters and realms are taken out. "
    .. "Read the text before you send it."

local BROWSER = "Paste it into your browser's address bar. Check the text, then submit. You need a GitHub account."
local ON_PAGE = "Paste it as a comment on the AddOn's page."
local GIVEN = "The author gave this address."
local COPIED = "Copied. Now open the address and paste it."
local COPIED_LINK = "Copied. Now paste it into your browser's address bar."
local NOWHERE = "This AddOn names no place for reports. Search its name on the site you got it from."
local BLIZZARD = "This is the game's own code. An AddOn may still be behind it."
local UNKNOWN = "Lightning Bug can't tell which AddOn this is from."

-- By the kind of a place: the row's name, what to do there, and whether the box gets a link for the browser.
local KINDS = {
    ours = { "GitHub", BROWSER, true },
    github = { "GitHub", BROWSER .. " If the page opens empty, go back and copy the report instead.", true },
    search = { "GitHub: known already?", "Look here first. Authors get the same report many times.", true },
    page = { "The author's page", "The author wants reports here." },
    discord = { "Discord", "Join the server, look for a channel for bugs, paste it there." },
    curse = { "CurseForge", ON_PAGE },
    wago = { "Wago", ON_PAGE },
    wowi = { "WoWInterface", ON_PAGE },
    website = { "Website", GIVEN },
    email = { "Email", GIVEN },
    text = { "Just the text", "Paste it where you need it." },
}
CopyDialog.KINDS = KINDS

--- The AddOns a problem may be from: the blamed one first, and while that is not sure up to three others of the
--- stack.
function CopyDialog.Choices(problem)
    local out = { Capture.Readable(problem.addon) }
    if #out == 1 and not problem.sure then
        for _, folder in ipairs(ns.Context.Others(problem)) do
            if #out < MAX_ADDONS then
                out[#out + 1] = folder
            end
        end
    end
    return out
end

--- The rows of "Where it can go" for an AddOn, and what Authors.For says about it. `folder` may be nil.
function CopyDialog.Places(folder)
    local author = Authors.For(folder)
    local rows = {}
    local function add(place)
        rows[#rows + 1] = place
        if place.owner then
            rows[#rows + 1] =
                { kind = "search", address = place.address .. "/issues", owner = place.owner, name = place.name }
        end
    end
    local ours = folder ~= nil and Report.ADDONS[folder] ~= nil
    if ours then -- whatever its .toc says: we know our own form
        local owner, name = Authors.Repository(Report.URL)
        add({ kind = "ours", address = "https://github.com/" .. owner .. "/" .. name, owner = owner, name = name })
    end
    for _, place in ipairs(author.places) do
        if not (ours and place.kind == "github") then
            add(place)
        end
    end
    rows[#rows + 1] = { kind = "text" }
    return rows, author
end

-- The problem as the picked AddOn's. The player has confirmed it then, so the blame is no longer "likely".
local function viewOf(problem, folder)
    if folder == problem.addon then
        return problem
    end
    local view = {}
    for key, value in pairs(problem) do
        view[key] = value
    end
    view.addon, view.sure, view.lib = folder, true, nil
    return view
end

--- What a place's row puts in the box. said: what the player was doing. locals: for "Just the text" only.
function CopyDialog.Words(place, problem, folder, said, locals)
    local view, kind = viewOf(problem, folder), place.kind
    local out
    if kind == "ours" then
        out = Report.Url(view, nil, said)
    elseif kind == "github" then
        out = Report.RepoUrl(place.owner, place.name, view, nil, said)
    elseif kind == "search" then
        out = Report.SearchUrl(place.owner, place.name, view)
    elseif kind == "discord" then
        out = Formats.Make("discord", view, Report.Info(view, said))
    elseif kind == "text" then
        out = Formats.Make(Store.Get("format"), view, Report.Info(view, said, locals))
    end
    return out or Formats.Make("plain", view, Report.Info(view, said))
end

-- A line of the left side that can be picked.
local function makeRow(kit, parent, onClick)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_HEIGHT)
    row.picked = kit.Accent(row, "BACKGROUND")
    row.picked:SetAllPoints()
    local _, light = kit.Hover(row)
    row:SetScript("OnEnter", function()
        light(true)
    end)
    row:SetScript("OnLeave", function()
        light(false)
    end)
    row.label = kit.Text(row, "base", "TEXT")
    row.label:SetPoint("LEFT", 6, 0)
    row.label:SetPoint("RIGHT", -6, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row:SetScript("OnClick", function(self)
        onClick(self.value)
    end)
    kit.Tip(row, function()
        return row.tip and { row.tip[1], row.tip[2] } or nil
    end)
    row:Hide()
    return row
end

local function setRow(row, value, words, tip, picked)
    row.value, row.tip = value, tip
    row:SetShown(value ~= nil)
    row.picked:SetShown(picked == true)
    row.label:SetText(Text.Display(words or ""))
end

-- The lines under the rows: where the places come from, the author's wish, an earlier report.
local function notesOf(d)
    local out, author = {}, d.author
    local name = d.folder
    if not name then
        out[1] = UNKNOWN
    elseif string.find(name, "^Blizzard_") then
        out[1] = BLIZZARD
    elseif #d.places == 1 then
        out[1] = NOWHERE
    elseif author.from and not Report.ADDONS[name] then
        out[1] = author.how == "group" and name .. " is a part of " .. author.from .. ". These are its places."
            or name .. " names no place. These are from " .. author.from .. ", which it needs."
    end
    if author.note then
        out[#out + 1] = "The author asks: " .. author.note
    end
    local before = d.problem.reported
    if before then
        out[#out + 1] = "You copied a report for this on " .. string.sub(Text.Date(before.t), 6, 10) .. "."
    end
    return Text.Display(table.concat(out, "\n\n"))
end

-- Everything the player's last click changed.
local function draw(d)
    local sure = #d.choices < 2
    local version = d.folder and Report.Version(d.folder)
    d.which:SetText(sure and "The AddOn" or "Which AddOn?")
    for i, row in ipairs(d.addonRows) do
        local folder = d.choices[i]
        local words = folder
        if i == 1 and not folder then
            words = "not known"
        elseif folder and sure and version and version ~= "unknown" then
            words = folder .. " " .. version
        end
        local tip = folder and not sure and { folder, i == 1 and "Most likely this one." or "Stands in the stack too." }
        setRow(row, words and (folder or false), words, tip or nil, not sure and folder == d.folder)
        row:EnableMouse(not sure)
    end
    for i, row in ipairs(d.placeRows) do
        local place = d.places[i]
        local kind = place and KINDS[place.kind]
        local tip = kind and { kind[1], place.address or kind[2] }
        setRow(row, place, kind and kind[1], tip, place == d.place)
    end
    d.notes:SetText(notesOf(d))

    local kind, address = d.place.kind, d.place.address
    d.words:SetText(KINDS[kind][2])
    d.address:SetText(address and Text.Display(address) or "")
    local isText, isLink = kind == "text", KINDS[kind][3]
    for key, chip in pairs(d.formatChips) do
        chip.button:SetShown(isText)
        chip.Set(key == Formats.Key(Store.Get("format")))
    end
    d.localsChip.button:SetShown(isText and d.problem.locals ~= nil and Store.Get("format") ~= "discord")
    d.localsChip.Set(d.locals)
    d.addressButton:SetShown(address ~= nil and not isLink)
    d.kit.SetLabel(d.addressButton, d.showsAddress and "Back to the report" or "Copy the address")
end

-- Puts the picked row's text in the box, selected for the copy keys.
local function fill(d)
    draw(d)
    local words = d.showsAddress and d.place.address or CopyDialog.Words(d.place, d.problem, d.folder, d.said, d.locals)
    d.box.Set(Text.Display(words))
    ns.Window.Layout()
    d.box.Select()
    d.hint:SetText(Look.CopyHint())
end

local function pickPlace(d, place)
    d.place, d.showsAddress = place, false
    fill(d)
end

-- The places of an AddOn, with the same kind picked again when it has one.
local function pickAddOn(d, folder, kind)
    d.folder = folder or nil
    d.places, d.author = CopyDialog.Places(d.folder)
    local found = d.places[1]
    for _, place in ipairs(d.places) do
        found = place.kind == kind and place or found
    end
    pickPlace(d, found)
end

-- The copy keys were pressed. The search and an address are no report.
local function copied(d)
    local kind = d.place.kind
    if d.showsAddress or KINDS[kind][3] then
        d.hint:SetText(COPIED_LINK)
    else
        d.hint:SetText(kind == "text" and Look.PasteHint() or COPIED)
    end
    if not d.showsAddress and kind ~= "search" then
        d.problem.reported = { t = time(), v = Store.VersionOf(d.folder), where = kind }
    end
end

-- The left side, which scrolls when the texts are large. Returns nothing: it takes what room there is.
local function layoutLeft(d, width, height, top)
    d.left:ClearAllPoints()
    d.left:SetPoint("TOPLEFT", d.frame, "TOPLEFT", PAD, -top)
    d.left:SetSize(width, height)
    local y = 0
    local function put(region, high)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", d.content, "TOPLEFT", 0, -y)
        region:SetWidth(width)
        y = y + math.ceil(high)
    end
    local function rows(list)
        for _, row in ipairs(list) do
            if row:IsShown() then
                put(row, ROW_HEIGHT)
            end
        end
        y = y + GAP
    end
    put(d.which, Look.Measure(d.which, "GetStringHeight", LINE) + 4)
    rows(d.addonRows)
    put(d.where, Look.Measure(d.where, "GetStringHeight", LINE) + 4)
    rows(d.placeRows)
    put(d.notes, Look.Measure(d.notes, "GetStringHeight", LINE))
    d.content:SetSize(width, math.max(1, y))
end

local function layout(d, width, height)
    local leftWide = math.floor(math.max(LEFT_LEAST, math.min(LEFT_MOST, width * LEFT_SHARE)))
    local left = PAD + leftWide + 2 * PAD
    local room = width - left - PAD
    local top = math.ceil(math.max(Look.BUTTON_HEIGHT, Look.Measure(d.title, "GetStringHeight", LINE))) + GAP

    d.footer:SetWidth(width - 2 * PAD)
    local foot = PAD + math.ceil(Look.Measure(d.footer, "GetStringHeight", LINE)) + GAP
    layoutLeft(d, leftWide, height - top - foot, top)

    local y = top
    local function put(region, high)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", d.frame, "TOPLEFT", left, -y)
        y = y + math.ceil(high) + GAP
    end
    for _, text in ipairs({ d.words, d.address }) do
        text:SetWidth(room)
        if text:GetText() ~= "" then
            put(text, Look.Measure(text, "GetStringHeight", LINE))
        end
    end
    local items = {}
    local function item(region)
        if region:IsShown() then
            items[#items + 1] = { region, region:GetWidth() }
        end
    end
    for _, format in ipairs(Formats.LIST) do
        item(d.formatChips[format.key].button)
    end
    item(d.localsChip.button)
    item(d.addressButton)
    local rows = Look.Flow(items, room, 6, function(region, x, row)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", d.frame, "TOPLEFT", left + x, -y - row * (Look.BUTTON_HEIGHT + 4))
    end)
    y = y + rows * (Look.BUTTON_HEIGHT + 4) + (rows > 0 and 4 or 0)

    d.hint:SetWidth(room)
    local line = math.ceil(Look.Measure(d.hint, "GetStringHeight", LINE))
    d.hint:ClearAllPoints()
    d.hint:SetPoint("BOTTOMLEFT", d.frame, "BOTTOMLEFT", left, foot)
    d.box.scroll:ClearAllPoints()
    d.box.scroll:SetPoint("TOPLEFT", d.frame, "TOPLEFT", left, -y)
    d.box.scroll:SetSize(room, math.max(BOX_LEAST, height - y - foot - line - 4))
    d.box.SetWidth(room)
    return y + BOX_LEAST + foot + line + 4
end

local function build(d, kit, onClose)
    d.title = kit.Text(d.frame, "xl", "TITLE")
    d.title:SetPoint("TOPLEFT", PAD, 0)
    d.title:SetText("Copy the report")
    d.backButton = kit.Button(d.frame, "Back", function()
        onClose()
    end)
    d.backButton:SetPoint("TOPRIGHT", -PAD, 0)

    d.left = CreateFrame("ScrollFrame", nil, d.frame)
    d.content = CreateFrame("Frame", nil, d.left)
    d.left:SetScrollChild(d.content)
    kit.ScrollWheel(d.left)
    d.which = kit.Text(d.content, "sm", "LABEL")
    d.where = kit.Text(d.content, "sm", "LABEL")
    d.where:SetText("Where it can go")
    d.notes = kit.Text(d.content, "base", "TEXT")
    for i = 1, MAX_ADDONS do
        d.addonRows[i] = makeRow(kit, d.content, function(folder)
            pickAddOn(d, folder, d.place.kind)
        end)
    end
    for i = 1, MAX_ROWS do
        d.placeRows[i] = makeRow(kit, d.content, function(place)
            pickPlace(d, place)
        end)
    end

    d.words = kit.Text(d.frame, "lg", "VALUE")
    d.address = kit.Text(d.frame, "base", "LABEL")
    d.address:SetNonSpaceWrap(true) -- the whole address must show: it says where the player is sent
    d.notes:SetNonSpaceWrap(true)
    for _, format in ipairs(Formats.LIST) do
        d.formatChips[format.key] = kit.Chip(d.frame, format.label, function()
            Store.Set("format", format.key)
            fill(d)
        end)
    end
    d.localsChip = kit.Chip(d.frame, "With locals", function()
        d.locals = not d.locals
        fill(d)
    end)
    d.addressButton = kit.Button(d.frame, "Copy the address", function()
        d.showsAddress = not d.showsAddress
        fill(d)
    end, nil, 140)
    d.box = kit.TextBox(d.frame)
    d.box.onLost = function(wasCopied)
        d.hint:SetText("")
        if wasCopied then
            copied(d)
        end
    end
    d.hint = kit.Text(d.frame, "sm", "WARN")
    d.hint:SetWordWrap(false)
    d.footer = kit.Text(d.frame, "sm", "LABEL")
    d.footer:SetPoint("BOTTOMLEFT", PAD, PAD)
    d.footer:SetText(CopyDialog.FOOTER)
    for _, text in ipairs({ d.which, d.where, d.notes, d.words, d.address, d.hint, d.footer }) do
        text:SetJustifyH("LEFT")
    end
end

--- Makes the dialog on `parent` with a kit (Look.Kit), hidden. onClose() runs for its Back button. Raises when a
--- DaylightUI call fails. Gives { frame, box, hint, ... } with
---   Open(problem, { report, said, locals })   report: start on the best place, else on "Just the text"
---   Close(), IsOpen(), Layout(width, height)  Layout gives back the height it needs
function CopyDialog.Make(kit, parent, onClose)
    local d = { kit = kit, addonRows = {}, placeRows = {}, formatChips = {}, choices = {}, places = {} }
    d.frame = CreateFrame("Frame", nil, parent)
    d.frame:SetAllPoints()
    d.frame:Hide()
    build(d, kit, onClose)
    kit.Paint()

    function d.Open(problem, opts)
        d.problem, d.said, d.locals = problem, opts.said, opts.locals == true
        d.choices = CopyDialog.Choices(problem)
        d.left:SetVerticalScroll(0)
        d.frame:Show()
        pickAddOn(d, d.choices[1], not opts.report and "text" or nil)
    end
    function d.Close()
        d.box.edit:ClearFocus()
        d.frame:Hide()
    end
    function d.IsOpen()
        return d.frame:IsShown()
    end
    function d.Layout(width, height)
        return layout(d, width, height)
    end
    return d
end
