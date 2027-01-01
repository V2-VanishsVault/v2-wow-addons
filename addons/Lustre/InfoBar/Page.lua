-- The Info Bar's page (docs/plan/info-bar.md). From top to bottom: an example of the bar while it cannot be seen, the
-- switch, the list of bars, sections and items with "Add an item", what is picked under "Settings for" (one bar or one
-- item), and the AddOns that add more. Core/Plugin.lua declares the page, Bars.lua has its "Reset page".
--
-- The cards are made at login, when every item is there and knows its character. An item's options are rows as in
-- DaylightUI's API.md. Here their key is short, "worst" for infoBar.items.<id>.worst; a default left out is the item's
-- own; hidden(get) and disabled(get) get the item's get.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Kit, IB = ns.API, ns.PageKit, ns.InfoBar
local PAGE = "Lustre.infobar"
local WORDS = "info bar bars item items"
local PAD = Kit.PAD
local LINE, HEAD, SIDE = 24, 30, 112 -- a line of the list, a bar's name, the column with the sections
local BUTTON = 20
local WHITE = "Interface\\Buttons\\WHITE8X8"
local THICK, THICK_UPRIGHT = IB.THICK, IB.THICK_UPRIGHT

local page = ns.LookEdits.New(false)

-- What the settings are about: { bar = "b1" } or { item = "bags" }; nothing picked yet = the first bar that is on.
local focus = {}

-- ---------------------------------------------------------------------------------------------
-- What the page is about
-- ---------------------------------------------------------------------------------------------

-- The bar an item stands on. Every hidden row asks on every refresh, so this reads the saved lists and makes nothing.
local function barOf(id)
    local places = IB.Get("places")
    for _, bar in ipairs(IB.BARS) do
        for _, section in ipairs(IB.SECTIONS) do
            local lists = type(places) == "table" and places[bar]
            local list = type(lists) == "table" and lists[section]
            for _, one in ipairs(type(list) == "table" and list or {}) do
                if one == id then
                    return bar
                end
            end
        end
    end
end

-- The item in focus, or nil: then it is a bar.
local function theItem()
    return focus.item and IB.Item(focus.item) and barOf(focus.item) and focus.item or nil
end

-- The bar in focus, or the one the item in focus stands on.
local function theBar()
    local item = theItem()
    if item then
        return barOf(item)
    elseif focus.bar then
        return focus.bar
    end
    for _, bar in ipairs(IB.BARS) do
        if IB.Get("bars." .. bar .. ".on") == true then
            return bar
        end
    end
    return IB.BARS[1]
end

local function pick(item, bar)
    focus = { item = item, bar = bar }
    Kit.Refresh()
end

-- Runs fn, which saves something, as one click for DaylightUI's Undo, and draws the page again.
local function save(fn, ...)
    local given = { ... }
    Kit.Record(function()
        fn(unpack(given))
    end)
    Kit.Refresh()
end

local function set(key, value)
    save(IB.Set, key, value)
end

-- For a row's hidden.
local function notBar()
    return theItem() ~= nil
end

local function turnOn()
    set("on", true)
end

-- The bars with their sections and items, as the list shows them: { { id, name, on, sections = { { bar, id, name, on,
-- items = { ids } } } } }. A bar that is off is there while something stands on it, so that nothing gets lost.
local function plan()
    local all, out = IB.AllPlaces(), {}
    for _, id in ipairs(IB.BARS) do
        local spec, count = IB.Bar(id), 0
        local bar = { id = id, name = IB.BarName(id), on = spec.on, sections = {} }
        for _, section in ipairs(IB.SECTIONS) do
            local items = {}
            for _, item in ipairs(all[id][section]) do
                if IB.Item(item) then -- one of a later version stays saved, unseen
                    items[#items + 1] = item
                end
            end
            local on = spec.on and spec.sections[section]
            count = count + #items
            if on or items[1] then
                bar.sections[#bar.sections + 1] =
                    { bar = id, id = section, name = IB.SectionName(id, section), on = on, items = items }
            end
        end
        if spec.on or count > 0 then
            out[#out + 1] = bar
        end
    end
    return out
end

-- Where the button up (way = -1) or down (1) would put an item: { bar, section, before }. From the end of a section it
-- goes on into the next one that is on, also on another bar, for who cannot drag. nil at the very end.
local function step(bars, id, way)
    local sections, at, index = {}, nil, nil
    for _, bar in ipairs(bars) do
        for _, section in ipairs(bar.sections) do
            sections[#sections + 1] = section
            for i, item in ipairs(section.items) do
                if item == id then
                    at, index = #sections, i
                end
            end
        end
    end
    local own = at and sections[at]
    if not own then
        return nil
    elseif own.items[index + way] then
        return { own.bar, own.id, own.items[way < 0 and index - 1 or index + 2] }
    end
    at = at + way
    while sections[at] and not sections[at].on do
        at = at + way
    end
    local other = sections[at]
    return other and { other.bar, other.id, way > 0 and other.items[1] or nil }
end

-- The first layout comes with the first look at the page, so that there is something to change before the bar is on.
-- Not while DaylightUI draws the page: saving draws it again.
local seeding = false
local function seedSoon()
    if not seeding and IB.Get("seeded") ~= true then
        seeding = true
        C_Timer.After(0, function()
            seeding = false
            ns.Try(IB.Seed)
            Kit.Refresh()
        end)
    end
end

-- ---------------------------------------------------------------------------------------------
-- The example
-- ---------------------------------------------------------------------------------------------

local MOST_THICK = 80 -- a thicker bar would leave no room for the words

local function reason()
    local bar = theBar()
    if ns.infoBarError then
        return { text = ns.ErrorWords("no bar shows") }
    elseif not IB.IsOn() then
        return { text = "The Info Bar is switched off.", button = "Turn it on", fix = turnOn }
    end
    if not IB.Bar(bar).on then
        return {
            text = IB.BarName(bar) .. " is switched off.",
            button = "Turn it on",
            fix = function()
                set("bars." .. bar .. ".on", true)
            end,
        }
    end
end

-- The same drawing as on the screen (View.lua, Looks.lua), without the mouse. The items are read once at each refresh:
-- no event and no timer runs for them.
local function example(stage)
    local body = CreateFrame("Frame", nil, stage)
    local view = IB.NewView(body)
    return function(wide, room)
        local spec, places, count = IB.Bar(theBar()), IB.AllPlaces()[theBar()], 0
        for section, list in pairs(places) do
            for i = #list, 1, -1 do
                if not spec.sections[section] or not IB.Available(list[i]) then
                    table.remove(list, i)
                end
            end
            count = count + #list
        end
        local real = spec.height
        spec.height = math.min(real, MOST_THICK)
        local most = spec.upright and room or wide
        if spec.width == "fixed" then
            most = math.min(most, spec.length)
        end
        view.Set(spec, places)
        local length = view.Lay(math.floor(most)).length
        if spec.width == "full" then
            length = most
        end
        local width, height = spec.upright and spec.height or length, spec.upright and length or spec.height
        body:SetSize(width, height)
        body:ClearAllPoints()
        body:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
        if type(IB.Look) == "function" then
            IB.Look(body, spec.look, spec)
        else
            API.Skin(body, {})
        end
        local words = count == 0 and "Nothing stands on this bar yet. Add an item below."
            or real > spec.height and "An example, thinner than on the screen."
            or "An example. On the screen the bar has more room."
        return height, words
    end
end

ns.Samples.infobar = Kit.Sample({
    title = function()
        return IB.BarName(theBar())
    end,
    wide = function(width)
        local spec = IB.Bar(theBar())
        return spec.upright and math.min(spec.height, MOST_THICK) or width
    end,
    make = example,
    reason = reason,
    -- The bar itself is the best example. One that fades shows while this page is open (Bars.lua).
    hidden = function()
        return IB.IsOn() and not ns.infoBarError and IB.Bar(theBar()).on
    end,
})

-- ---------------------------------------------------------------------------------------------
-- Adding an item
-- ---------------------------------------------------------------------------------------------

local function menu(owner, choices, fn)
    local keys, words = {}, {}
    for i, choice in ipairs(choices) do
        keys[i], words[choice.id] = choice.id, choice.name
    end
    API.Menu(owner, keys, words, nil, function(id)
        for _, choice in ipairs(choices) do
            if choice.id == id then
                C_Timer.After(0, function() -- the menu closes after this; the next one must open later
                    ns.Try(fn, choice)
                end)
            end
        end
    end, 230)
end

-- One menu, or none when there is nothing to choose.
local function ask(owner, choices, fn)
    if #choices == 1 then
        fn(choices[1])
    elseif choices[1] then
        menu(owner, choices, fn)
    end
end

-- The same choices, each with the item's name in front: a menu has no title that could say what is asked.
local function forItem(name, choices)
    local out = {}
    for i, choice in ipairs(choices) do
        out[i] = { id = choice.id, name = name .. ": " .. choice.name, sections = choice.sections }
    end
    return out
end

local function toAdd()
    local out = {}
    for _, item in ipairs(IB.Items()) do
        if item.available and not item.bar then
            local name = item.from and item.name .. ", from " .. item.from or item.name
            out[#out + 1] = { id = item.id, name = name, from = item.from, index = #out }
        end
    end
    table.sort(out, function(a, b) -- ours in their own order, then those of other AddOns by name
        if a.from and b.from and a.name ~= b.name then
            return a.name < b.name
        elseif (a.from == nil) ~= (b.from == nil) then
            return a.from == nil
        end
        return a.index < b.index
    end)
    return out
end

local function addItem(owner)
    menu(owner, toAdd(), function(choice)
        local item = IB.Item(choice.id)
        ask(owner, forItem(item.name, IB.Choices()), function(bar)
            ask(owner, forItem(item.name, bar.sections), function(section)
                local added
                Kit.Record(function()
                    added = IB.Add(item.id, bar.id, section.id)
                end)
                if added then
                    pick(item.id)
                else
                    ns.Say(item.name .. " could not be added.")
                end
            end)
        end)
    end)
end

local addRow = Kit.Row(
    "Add an item",
    WORDS .. " add new put gold bags clock durability professions",
    function(view, host)
        Kit.Label(host, "Add an item")
        local note = Kit.Text(host, "small", "LABEL")
        note:SetPoint("LEFT", host, "LEFT", 130, 0)
        local button = API.Button(host, "Add...", 26)
        button:SetWidth(110)
        button:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
        button:SetScript("OnClick", addItem)
        function view.Draw()
            local left, open = #toAdd(), IB.Choices()[1] ~= nil
            note:SetText(
                not open and "Turn on a bar and a section first"
                    or left == 0 and "Every item stands on a bar"
                    or left == 1 and "1 item is not on a bar"
                    or left .. " items are not on a bar"
            )
            button:SetEnabled(open and left > 0)
            button:SetAlpha(open and left > 0 and 1 or 0.4)
            return 34
        end
    end
)

-- ---------------------------------------------------------------------------------------------
-- The list, and dragging in it
-- ---------------------------------------------------------------------------------------------

local ghost
local drag -- { id, view, target } while an item is dragged

local function finish()
    if drag then
        drag.view.mark:Hide()
        drag = nil
        ghost:Hide()
        Kit.Refresh()
    end
end

local function drop()
    local held = drag
    finish()
    if held and held.target then
        save(IB.MoveBefore, held.id, held.target[1], held.target[2], held.target[3])
    end
end

-- Where an item let go at y (from the list's top) would land, and where to show that. slots: the lines an item can
-- stand on, { section, index = nil for "Empty", top }. Of two lines the nearer one counts.
local function landing(slots, y)
    local best, least
    for _, slot in ipairs(slots) do
        local away = math.max(slot.top - y, y - slot.top - LINE, 0)
        if not least or away < least then
            best, least = slot, away
        end
    end
    if not best then
        return nil
    end
    local section, index = best.section, best.index
    if not index then
        return { section.bar, section.id }, best.top + LINE - 1
    elseif y < best.top + LINE / 2 then
        return { section.bar, section.id, section.items[index] }, best.top
    end
    return { section.bar, section.id, section.items[index + 1] }, best.top + LINE
end

-- The ghost follows the pointer on the screen, not in the page: the options window stays where it is, and the mouse
-- wheel still scrolls the page, because the ghost takes no mouse.
local function follow()
    if IsMouseButtonDown("LeftButton") == false then
        drop() -- let go where no line of ours heard it
        return
    end
    local x, y = GetCursorPosition()
    local k = UIParent:GetEffectiveScale()
    ghost:ClearAllPoints()
    ghost:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / k + 12, y / k + 8)

    local view = drag.view
    local host = view.host
    local left, right, top = host:GetLeft(), host:GetRight(), host:GetTop()
    k = host:GetEffectiveScale()
    drag.target = nil
    if left and right and top and x / k >= left and x / k <= right then
        local down = top - y / k
        if down >= 0 and down <= view.tall then
            local at
            drag.target, at = landing(view.slots, down)
            if at then
                view.mark:ClearAllPoints()
                view.mark:SetPoint("TOPLEFT", host, "TOPLEFT", PAD + SIDE, -(at - 1))
                view.mark:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, -(at - 1))
            end
        end
    end
    view.mark:SetShown(drag.target ~= nil)
end

local guard = ns.Guard("infoBarListError", finish)

local function start(view, line)
    if drag or not line.item or ns.infoBarListError then
        return
    end
    if not ghost then
        ghost = CreateFrame("Frame", nil, UIParent)
        ghost:Hide()
        ghost:SetFrameStrata("TOOLTIP")
        ghost:SetAlpha(0.9)
        API.Skin(ghost, {})
        ghost.text = API.Text(ghost, "small")
        ghost.text:SetPoint("LEFT", ghost, "LEFT", 10, 0)
        ghost:SetScript("OnUpdate", guard(follow)) -- runs only while the ghost is shown
    end
    drag = { id = line.item, view = view }
    ghost.text:SetText(IB.Item(line.item).name)
    ghost:SetSize(math.ceil(ghost.text:GetStringWidth()) + 20, 24)
    view.mark.line:SetVertexColor(API.Accent())
    line.frame:SetAlpha(0.4)
    ghost:Show()
    guard(follow)()
end

-- One line for an item, an empty section or a bar's name; Draw says which.
local function newLine(view, host)
    local line = {}
    local frame = CreateFrame("Button", nil, host)
    line.frame = frame
    line.back = frame:CreateTexture(nil, "BACKGROUND")
    line.back:SetAllPoints(frame)
    line.over = frame:CreateTexture(nil, "BORDER")
    line.over:SetAllPoints(frame)
    line.over:SetColorTexture(1, 1, 1, 0.06)
    line.over:Hide()
    line.section = Kit.Text(host, "small", "LABEL")
    line.section:SetWordWrap(false)
    line.section:SetWidth(SIDE - 8)
    line.grip = {}
    for i = 1, 3 do
        local bar = frame:CreateTexture(nil, "ARTWORK")
        bar:SetColorTexture(1, 1, 1, 0.35)
        bar:SetSize(10, 1)
        bar:SetPoint("LEFT", frame, "LEFT", 6, 8 - 4 * i)
        line.grip[i] = bar
    end
    line.icon = frame:CreateTexture(nil, "ARTWORK")
    line.icon:SetSize(16, 16)
    line.icon:SetPoint("LEFT", frame, "LEFT", 24, 0)
    line.name = Kit.Text(frame, "body", "TEXT")
    line.name:SetWordWrap(false)
    line.note = Kit.Text(frame, "small", "LABEL")
    line.note:SetWordWrap(false)

    local function move(way)
        return function()
            local to = line.item and step(plan(), line.item, way)
            if to then
                save(IB.MoveBefore, line.item, to[1], to[2], to[3])
            end
        end
    end
    line.remove = API.IconButton(frame, "ui-close.png", "Take it off the bar", function()
        if line.item then
            save(IB.Remove, line.item)
        end
    end, BUTTON)
    line.remove:SetPoint("RIGHT", frame, "RIGHT", -4, 0)
    line.down = API.IconButton(frame, "ui-chevron.png", "Move it down", move(1), BUTTON)
    line.down:SetPoint("RIGHT", line.remove, "LEFT", 0, 0)
    line.up = API.IconButton(frame, "ui-chevron.png", "Move it up", move(-1), BUTTON)
    line.up.icon:SetRotation(math.pi)
    line.up:SetPoint("RIGHT", line.down, "LEFT", 0, 0)
    line.note:SetPoint("RIGHT", line.up, "LEFT", -8, 0)

    frame:RegisterForClicks("LeftButtonUp")
    frame:SetScript("OnClick", function()
        if line.item or line.bar then
            pick(line.item, line.bar)
        end
    end)
    frame:SetScript("OnEnter", function()
        line.over:SetShown(line.item ~= nil or line.bar ~= nil)
    end)
    frame:SetScript("OnLeave", function()
        line.over:Hide()
    end)
    -- Also on a line that cannot be dragged: else the drag would move the options window.
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function()
        start(view, line)
    end)
    frame:SetScript("OnDragStop", function()
        if drag then
            drop()
        end
    end)
    return line
end

local function fillItem(line, id, bars, on)
    local item = IB.Item(id)
    local art = IB.IconArt(IB.IconOf(item), "color", 16)
    line.icon:SetShown(art ~= nil)
    if art then
        IB.PaintIcon(line.icon, art)
    end
    line.name:SetText(item.name)
    local solved = IB.Solved(barOf(id))
    line.note:SetText(
        IB.IsBroken(id) and "Stopped by an error"
            or item.from and IB.Get("others") == false and "Switched off below"
            or not IB.Available(id) and "Not available now"
            or not on and "Hidden"
            or solved and solved.hidden[id] and "No room on the bar"
            or item.from and "from " .. IB.ShortFrom(item)
            or ""
    )
    line.up.SetOff(step(bars, id, -1) == nil)
    line.down.SetOff(step(bars, id, 1) == nil)
end

local listRow = Kit.Row(
    "Bars and items",
    WORDS .. " order list move drag sort remove section left center right",
    function(view, host)
        local lines = {}
        view.host, view.slots, view.tall = host, {}, 0
        view.mark = CreateFrame("Frame", nil, host)
        view.mark:SetHeight(2)
        view.mark:SetFrameLevel(host:GetFrameLevel() + 20)
        view.mark.line = view.mark:CreateTexture(nil, "OVERLAY")
        view.mark.line:SetAllPoints(view.mark)
        view.mark.line:SetTexture(WHITE)
        view.mark:Hide()
        host:SetScript("OnHide", function() -- the page or the window closed
            if drag and drag.view == view then
                finish()
            end
        end)
        local none = Kit.Text(host, "small", "LABEL")
        none:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -10)
        none:SetText("No bar is on. Pick one under Settings for, and turn it on there.")

        function view.Draw(width)
            seedSoon()
            local bars, used, top = plan(), 0, 4
            local lit, plain = API.CardColors().cardLit, API.CardColors().control
            local colors = API.Colors()
            view.slots = {}

            local function add(kind, tall, left)
                used = used + 1
                local line = lines[used] or newLine(view, host)
                lines[used] = line
                line.item, line.bar = nil, nil
                line.frame:ClearAllPoints()
                line.frame:SetPoint("TOPLEFT", host, "TOPLEFT", left, -top)
                line.frame:SetSize(width - left - PAD, tall)
                line.frame:SetAlpha(1)
                line.frame:Show()
                local item = kind == "item"
                for _, part in ipairs({ line.up, line.down, line.remove, line.grip[1], line.grip[2], line.grip[3] }) do
                    part:SetShown(item)
                end
                line.icon:Hide()
                line.section:Hide()
                line.name:ClearAllPoints()
                line.name:SetPoint("LEFT", line.frame, "LEFT", item and 46 or 6, 0)
                line.name:SetPoint("RIGHT", line.note, "LEFT", -6, 0)
                line.note:SetText("")
                top = top + tall
                return line
            end
            local function color(line, name, picked)
                local c = colors[name]
                line.name:SetTextColor(c[1], c[2], c[3])
                local back = picked and lit or plain
                line.back:SetColorTexture(back[1], back[2], back[3], back[4] or 1)
                line.back:SetShown(picked or line.item ~= nil)
            end

            local item, bar = theItem(), theBar()
            for _, one in ipairs(bars) do
                local head = add("bar", HEAD, PAD)
                head.bar = one.id
                head.name:SetText(one.name)
                local solved = IB.Solved(one.id)
                head.note:SetText(
                    not one.on and "Off" or solved and solved.swapped and "Too short for names, so icons show" or ""
                )
                color(head, "TITLE", not item and bar == one.id)
                for _, section in ipairs(one.sections) do
                    local first = top
                    for i, id in ipairs(section.items) do
                        if section.on then
                            view.slots[#view.slots + 1] = { section = section, index = i, top = top }
                        end
                        local line = add("item", LINE, PAD + SIDE)
                        line.item = id
                        fillItem(line, id, bars, section.on)
                        color(line, section.on and "TEXT" or "OFF", item == id)
                        if drag and drag.id == id then
                            line.frame:SetAlpha(0.4)
                        end
                    end
                    if not section.items[1] then
                        view.slots[#view.slots + 1] = { section = section, top = top }
                        local line = add("empty", LINE, PAD + SIDE)
                        line.name:SetText("Empty")
                        color(line, "OFF", false)
                    end
                    -- The section's name stands beside its first line.
                    local label = lines[used - math.max(1, #section.items) + 1].section
                    label:ClearAllPoints()
                    label:SetPoint("TOPLEFT", host, "TOPLEFT", PAD + 6, -(first + 6))
                    label:SetText(section.name .. (section.on and "" or " (off)"))
                    label:Show()
                    top = top + 2
                end
                top = top + 6
            end
            for i = used + 1, #lines do
                lines[i].item, lines[i].bar = nil, nil
                lines[i].frame:Hide()
                lines[i].section:Hide()
            end
            none:SetShown(used == 0)
            view.tall = used == 0 and 34 or top
            return view.tall
        end
    end
)

-- ---------------------------------------------------------------------------------------------
-- The settings of one bar
-- ---------------------------------------------------------------------------------------------

local rows = {} -- of the card "Settings"
local function add(row)
    rows[#rows + 1] = row
end

-- A menu for one of the bar's settings whose pick does more than save one value. choices = a list, or a function(bar)
-- that gives it. o.now(bar) = the id it has, o.first(bar) = the one it has at first, o.save(bar, id) saves the choice.
local function barMenu(label, words, desc, choices, o)
    local function list()
        return type(choices) == "function" and choices(theBar()) or choices
    end
    add(Kit.MenuRow({
        label = label,
        search = WORDS .. " " .. words,
        desc = desc,
        hidden = notBar,
        choices = list,
        current = function()
            local id, all = o.now(theBar()), list()
            for _, choice in ipairs(all) do
                if choice.id == id then
                    return choice
                end
            end
            return all[1]
        end,
        choose = function(id)
            local bar = theBar()
            if id ~= o.now(bar) then -- else a bar the player moved along its edge would go back to the middle
                save(o.save, bar, id)
            end
        end,
        changed = function()
            return o.now(theBar()) ~= o.first(theBar())
        end,
        reset = function()
            o.save(theBar(), o.first(theBar()))
        end,
        nothing = "",
    }))
end

-- A row of DaylightUI's own for one bar, shown while it is in focus. make = Kit.Slider, Kit.Toggle or Kit.Dropdown.
-- hidden(bar) = more reasons to hide it.
local function barRow(make, bar, row, hidden)
    local one = {}
    for key, value in pairs(row) do
        one[key] = value
    end
    one.key = "infoBar.bars." .. bar .. "." .. row.key
    one.hidden = function()
        return notBar() or theBar() ~= bar or hidden ~= nil and hidden(bar)
    end
    one = make(one)
    add(one)
    return one
end

local function eachBar(make, row, hidden)
    for _, bar in ipairs(IB.BARS) do
        barRow(make, bar, row, hidden)
    end
end

-- The same setting of the bar in focus, for page.Resets.
local function ofBar(key)
    return function()
        return "infoBar.bars." .. theBar() .. "." .. key
    end
end

local function upright(bar)
    return IB.Bar(bar).upright
end

local function choices()
    local out = {}
    for _, bar in ipairs(IB.BARS) do
        out[#out + 1] = { id = "bar:" .. bar, label = IB.BarName(bar) .. (IB.Bar(bar).on and "" or ", off") }
    end
    for _, bar in ipairs(plan()) do
        for _, section in ipairs(bar.sections) do
            for _, id in ipairs(section.items) do
                out[#out + 1] = { id = "item:" .. id, label = IB.Item(id).name }
            end
        end
    end
    return out
end

add(Kit.MenuRow({
    label = "Settings for",
    search = WORDS .. " settings for bar 1 2 3 4 icon label color tooltip",
    choices = choices,
    current = function()
        local item = theItem()
        local id = item and "item:" .. item or "bar:" .. theBar()
        for _, choice in ipairs(choices()) do
            if choice.id == id then
                return choice
            end
        end
    end,
    choose = function(id)
        local kind, name = string.match(id, "^(%a+):(.+)$")
        pick(kind == "item" and name or nil, kind == "bar" and name or nil)
    end,
    nothing = "",
}))

do
    local row = page.Resets({
        label = "Show this bar",
        search = WORDS .. " on off show switch second third fourth",
        desc = "A bar that is off keeps its items.",
        hidden = notBar,
        state = function()
            return IB.Bar(theBar()).on, true
        end,
        click = function()
            local bar = theBar()
            focus = { bar = bar } -- else a bar that goes off would hand the page to the next one
            set("bars." .. bar .. ".on", not IB.Bar(bar).on)
        end,
    }, ofBar("on"))
    local reset = row.reset
    function row.reset()
        focus = { bar = theBar() }
        reset()
    end
    add(Kit.SwitchRow(row))
end

-- The player's name for a bar. It is saved with Enter or a click elsewhere; Escape leaves the old one. Saved in the
-- next frame: the box can lose the focus while DaylightUI draws the page, and saving draws it again.
local nameRow = page.Resets({ desc = "Enter saves it. Left empty, the bar has its number again." }, ofBar("name"))
local nameViews, nameBack = setmetatable({}, { __mode = "k" }), nameRow.reset
function nameRow.reset()
    for view, box in pairs(nameViews) do
        if box:HasFocus() then -- else the words in it would be saved again when it loses the focus
            view.cancel = true
            box:ClearFocus()
        end
    end
    nameBack()
end
add(Kit.Row("Name", WORDS .. " name rename call title", function(view, host)
    Kit.Line(host)
    Kit.Label(host, "Name")
    local box = API.Input(host, { maxLetters = IB.NAME_LETTERS })
    box:SetWidth(230)
    box:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
    nameViews[view] = box
    function view.PlaceArrow(arrow)
        arrow:SetPoint("RIGHT", box, "LEFT", -10, 0)
    end
    box:HookScript("OnEditFocusGained", function()
        view.bar, view.cancel = theBar(), nil
    end)
    box:SetScript("OnEscapePressed", function()
        view.cancel = true
        box:ClearFocus()
    end)
    box:HookScript("OnEditFocusLost", function()
        local bar, text = view.bar, not view.cancel and box:GetText() or nil
        view.bar, view.cancel = nil, nil
        C_Timer.After(0, function()
            if bar and text then
                Kit.Record(function()
                    IB.SetName(bar, text)
                end)
            end
            Kit.Refresh()
        end)
    end)
    function view.Draw()
        local bar = theBar()
        if view.bar and view.bar ~= bar then
            box:ClearFocus() -- the page went on to another bar
        end
        if not view.bar then
            box:SetText(IB.BarName(bar))
        end
        view.Arrow(true)
        return 40
    end
end, notBar, nameRow))

barMenu(
    "Place",
    "place edge side screen top bottom left right free move unlock snap",
    "The bar turns to fit its edge.",
    {
        { id = "top", label = "Top" },
        { id = "bottom", label = "Bottom" },
        { id = "left", label = "Left" },
        { id = "right", label = "Right" },
        { id = "free", label = "Free" },
    },
    {
        now = function(bar)
            return IB.Bar(bar).place
        end,
        first = function(bar)
            return ns.Default("infoBar.bars." .. bar .. ".place")
        end,
        save = IB.SetPlace,
    }
)

local function placeText(label, places)
    add({
        type = "text",
        label = label,
        hidden = function()
            return notBar() or not places[IB.Bar(theBar()).place]
        end,
    })
end
placeText("Type /dui unlock to drag this bar anywhere. It stays where you drop it.", { free = true })
placeText(
    "DaylightUI makes room for a bar at the bottom only. Here, this bar lies over what is there.",
    { top = true, left = true, right = true }
)

barMenu("Direction", "direction vertical horizontal upright flat turn orientation", "Turns the bar where it is.", {
    { id = "flat", label = "Horizontal" },
    { id = "upright", label = "Vertical" },
}, {
    now = function(bar)
        return upright(bar) and "upright" or "flat"
    end,
    first = function(bar) -- as its place has it
        local place = IB.Bar(bar).place
        return (place == "left" or place == "right") and "upright" or "flat"
    end,
    save = function(bar, id)
        IB.SetUpright(bar, id == "upright")
    end,
})

local LENGTHS = {
    { id = "full", label = "The whole edge" },
    { id = "fit", label = "As long as its items" },
    { id = "fixed", label = "Fixed" },
}
local FREE_LENGTHS = { { id = "full", label = "The whole screen" }, LENGTHS[2], LENGTHS[3] }
barMenu("Length", "length width fixed full fit contents whole screen", "Never longer than the screen.", function(bar)
    return IB.Bar(bar).along and LENGTHS or FREE_LENGTHS
end, {
    now = function(bar)
        return IB.Bar(bar).width
    end,
    first = function(bar)
        return ns.Default("infoBar.bars." .. bar .. "." .. IB.Bar(bar).widthKey)
    end,
    save = function(bar, id)
        IB.Set("bars." .. bar .. "." .. IB.Bar(bar).widthKey, id)
    end,
})

for _, bar in ipairs(IB.BARS) do
    barRow(Kit.Slider, bar, {
        key = "length",
        label = "Fixed length",
        desc = "Never longer than the screen.",
        min = 60,
        max = 3000,
        step = 10,
        unit = "px",
    }, function()
        return IB.Bar(bar).width ~= "fixed"
    end)
end

local HEIGHT = {
    key = "height",
    label = "Height",
    desc = "Text and icons grow with it.",
    min = 14,
    max = 120,
    step = 1,
    unit = "px",
}
local WIDTH = {
    key = "height",
    label = "Width",
    desc = "How wide the bar is. Longer texts take more lines on a narrow one.",
    min = IB.LEAST_UPRIGHT,
    max = 120,
    step = 1,
    unit = "px",
}
local function flat(bar)
    return not upright(bar)
end
-- Both rows save the same number, and a bar that was turned has another one at first. The default of the row that is
-- not on the page is what is saved: "Reset page" goes through hidden rows too, and would save the number twice. Only
-- once the cards are made: Kit.AddCard wants a default the slider can show.
local made = false
local function thick(bar, row, hidden, first)
    barRow(Kit.Slider, bar, row, hidden).default = function()
        return made and hidden(bar) and IB.Get("bars." .. bar .. ".height") or first
    end
end
for _, bar in ipairs(IB.BARS) do
    thick(bar, HEIGHT, upright, THICK)
    thick(bar, WIDTH, flat, THICK_UPRIGHT)
end

do
    local tiles, names = {}, {}
    for i, look in ipairs(IB.LOOKS or { { id = "daylight", name = "Like DaylightUI" } }) do
        names[i] = look.name
        tiles[i] = {
            name = look.name,
            id = look.id,
            click = function()
                set("bars." .. theBar() .. ".look", look.id)
            end,
        }
    end
    add(Kit.TileRow(page.Resets({
        label = "Look",
        title = "Look",
        search = WORDS .. " look background style class " .. table.concat(names, " "),
        hidden = notBar,
        width = 110,
        height = 50,
        columns = 5,
        tiles = tiles,
        state = function()
            local now = IB.Bar(theBar()).look
            for i, tile in ipairs(tiles) do
                if tile.id == now then
                    return i, true
                end
            end
            return 1, true -- a look we do not know is drawn as DaylightUI's (Looks.lua)
        end,
        paint = function(item, tile, each)
            if not item.piece then
                item.piece = CreateFrame("Frame", nil, item.button)
                item.piece:SetPoint("TOPLEFT", item.button, "TOPLEFT", 6, -6)
                item.piece:SetFrameLevel(item.button:GetFrameLevel() + 3) -- its look lies one below it
            end
            item.piece:SetSize(each - 12, 20)
            if type(IB.Look) == "function" then
                IB.Look(item.piece, tile.id, { upright = false })
            else
                API.Skin(item.piece, {})
            end
        end,
    }, ofBar("look"))))
end

eachBar(Kit.Dropdown, {
    key = "textEffect",
    label = "Text",
    desc = "How the words stand out from the bar.",
    search = WORDS .. " text font outline shadow plain read",
    list = {
        { id = "auto", label = "Fits the look" },
        { id = "none", label = "Plain" },
        { id = "shadow", label = "Shadow" },
        { id = "outline", label = "Outline" },
        { id = "both", label = "Outline and shadow" },
    },
})

-- The five switches in one row: their names follow the bar, which DaylightUI's own rows could not.
local sectionKeys = {}
for i, section in ipairs(IB.SECTIONS) do
    sectionKeys[i] = ofBar("sections." .. section)
end
add(Kit.Row("Sections", WORDS .. " section sections left center right top bottom on off", function(view, host)
    Kit.Line(host)
    local title = Kit.Text(host, "body", "TITLE")
    title:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -8)
    title:SetText("Sections")
    function view.PlaceArrow(arrow)
        arrow:SetPoint("LEFT", title, "RIGHT", 10, 0)
    end
    local cells = {}
    for i, section in ipairs(IB.SECTIONS) do
        local cell = { name = Kit.Text(host, "small", "TEXT"), switch = API.Switch(host) }
        cell.name:SetWordWrap(false)
        cell.name:SetPoint("LEFT", cell.switch, "RIGHT", 8, 0)
        cell.switch:SetScript("OnClick", function()
            local bar = theBar()
            set("bars." .. bar .. ".sections." .. section, not IB.Bar(bar).sections[section])
        end)
        view.Follow(cell.switch)
        cells[i] = cell
    end
    function view.Draw(full)
        local bar = theBar()
        local spec, width = IB.Bar(bar), full - 2 * PAD
        local columns = math.max(1, math.min(#cells, math.floor(width / 140)))
        local each = math.floor(width / columns)
        for i, cell in ipairs(cells) do
            local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
            cell.switch:ClearAllPoints()
            cell.switch:SetPoint("TOPLEFT", host, "TOPLEFT", PAD + column * each, -(32 + row * 26))
            cell.switch.SetOn(spec.sections[IB.SECTIONS[i]])
            cell.name:SetText(IB.SectionName(bar, IB.SECTIONS[i]))
        end
        view.Arrow(true)
        return 32 + math.ceil(#cells / columns) * 26 + 4
    end
end, notBar, page.Resets({ desc = "A section that is off keeps its items." }, unpack(sectionKeys))))

-- The words DaylightUI has for fading.
eachBar(Kit.Dropdown, {
    key = "fade.mode",
    label = "Visible",
    desc = "When this bar fades away. It shows while this page is open.",
    search = WORDS .. " fade hide combat mouse visible",
    list = {
        { id = "never", label = "Always" },
        { id = "ooc", label = "Fade out of combat" },
        { id = "combat", label = "Fade in combat" },
        { id = "always", label = "Fade until mouseover" },
    },
})

local function stays(bar)
    return IB.Get("bars." .. bar .. ".fade.mode") == "never"
end
eachBar(Kit.Slider, {
    key = "fade.alpha",
    label = "Faded opacity",
    desc = "How much of the bar you still see. At 0 it is gone.",
    min = 0,
    max = 0.9,
    step = 0.05,
    unit = "%",
}, stays)
eachBar(Kit.Toggle, {
    key = "fade.mouseover",
    label = "Show on mouseover",
    desc = "A faded bar comes back while the mouse is over it.",
}, stays)
eachBar(Kit.Slider, {
    key = "fade.delay",
    label = "Delay",
    desc = "How long the bar waits before it fades.",
    min = 0,
    max = 30,
    step = 0.5,
    unit = "s",
}, stays)

-- ---------------------------------------------------------------------------------------------
-- The settings of one item
-- ---------------------------------------------------------------------------------------------

add({
    type = "text",
    label = "An error in Lustre stopped this item. Your error catcher has the report, such as Lightning Bug (/lbug). "
        .. "Type /reload to try it again.",
    hidden = function()
        local id = theItem()
        return id == nil or not IB.IsBroken(id) or IB.Item(id).from ~= nil
    end,
})
add({
    type = "text",
    label = function()
        local id = theItem()
        return "An error in "
            .. (id and IB.Item(id).from or "another AddOn")
            .. " stopped this item. Your error catcher has the report, such as Lightning Bug (/lbug). "
            .. "Type /reload to try it again."
    end,
    hidden = function()
        local id = theItem()
        return id == nil or not IB.IsBroken(id) or IB.Item(id).from == nil
    end,
})

-- One row for every item: the one in focus.
local function itemMenu(label, words, desc, key, list)
    add(Kit.MenuRow({
        label = label,
        desc = desc,
        search = WORDS .. " " .. words,
        hidden = function()
            return theItem() == nil
        end,
        choices = function()
            return list
        end,
        current = function()
            return IB.ItemGet(theItem() or "", key) == list[2].id and list[2] or list[1]
        end,
        choose = function(id)
            save(IB.ItemSet, theItem(), key, id)
        end,
        changed = function()
            return IB.ItemGet(theItem() or "", key) == list[2].id
        end,
        reset = function()
            IB.ItemSet(theItem(), key, list[1].id)
        end,
        nothing = "",
    }))
end
itemMenu("In front", "icon label word name show", "What stands before the number.", "show", {
    { id = "icon", label = "Its icon" },
    { id = "label", label = "Its name" },
})
itemMenu("Icon colors", "icon style one color full", "One color takes the color you pick.", "iconStyle", {
    { id = "color", label = "Full color" },
    { id = "solid", label = "One color" },
})

-- An item's own row, for DaylightUI: the short key made long, shown only while the item is in focus.
local function ownRow(item, row)
    local out = {}
    for key, value in pairs(row) do
        out[key] = value
    end
    if type(row.key) == "string" and string.sub(row.key, 1, 8) ~= "infoBar." then
        out.key = "infoBar.items." .. item.id .. "." .. row.key
        if out.default == nil and item.defaults then
            out.default = IB.Copy(item.defaults[row.key])
        end
    end
    out.hidden = function()
        return theItem() ~= item.id or type(row.hidden) == "function" and row.hidden(item.get)
    end
    if type(row.disabled) == "function" then
        out.disabled = function()
            return row.disabled(item.get)
        end
    end
    out.search = (row.search and row.search .. " " or "") .. item.name
    return out
end

-- The rows of one item: the color every item has, then its own.
local function rowsOf(item, available)
    local out = {
        {
            type = "color",
            key = "infoBar.items." .. item.id .. ".iconColor",
            label = "Icon color",
            desc = "White unless you pick another.",
            search = item.name,
            default = { 1, 1, 1 },
            hidden = function()
                return theItem() ~= item.id or IB.ItemGet(item.id, "iconStyle") ~= "solid"
            end,
        },
    }
    -- Not while it cannot be used: what its options read may not be there. Those of other AddOns are a list, made once.
    if item.options and (available or item.from) then
        local ok, own = ns.Try(item.options, item.get, item.set)
        for _, row in ipairs(ok and type(own) == "table" and own or {}) do
            if type(row) == "table" then
                out[#out + 1] = ownRow(item, row)
            end
        end
    end
    return out
end

local function itemRows()
    for _, entry in ipairs(IB.Items()) do
        for _, row in ipairs(rowsOf(IB.Item(entry.id), entry.available)) do
            add(row)
        end
    end
end

-- An item that comes after the cards were made gets one of its own. It shows while the item is in focus.
local function lateCard(item)
    Kit.AddCard(PAGE, { label = "Settings of " .. item.name, items = rowsOf(item, true) }, "Settings")
    Kit.Refresh()
end

-- ---------------------------------------------------------------------------------------------
-- AddOns that add more (ADR-0140)
-- ---------------------------------------------------------------------------------------------

-- Who is asked, for each kind of data. There only while there is a choice, or one was made.
local function helperMenu(kind)
    local function row()
        for _, one in ipairs(IB.Helpers()) do
            if one.kind == kind.kind then
                return one
            end
        end
    end
    local function options()
        local out, now = { { id = "auto", label = "Automatic" } }, row()
        for _, helper in ipairs(now.helpers) do
            if helper.on or helper.id == now.picked then
                out[#out + 1] = { id = helper.id, label = helper.name .. (helper.on and "" or ", not on") }
            end
        end
        return out, now.picked
    end
    return Kit.MenuRow(page.Resets({
        label = kind.from,
        desc = "Who is asked first. Automatic takes the first one that is on.",
        search = WORDS .. " helper addon source prices auctionator auction house",
        hidden = function()
            local now = row()
            return now.on < 2 and now.picked == "auto"
        end,
        choices = function()
            return (options())
        end,
        current = function()
            local all, picked = options()
            for _, option in ipairs(all) do
                if option.id == picked then
                    return option
                end
            end
        end,
        choose = function(id)
            set("helpers." .. kind.kind, id)
        end,
        nothing = "",
    }, "infoBar.helpers." .. kind.kind))
end

local USED = { picked = "Used, your choice", first = "Used, the first in this list that is on" }

-- Whether a helper is asked, and why.
local function helperWords(kind, helper)
    local words = helper.on and "On, not used"
        or helper.id and helper.id == kind.picked and "Your choice, but not on"
        or "Not on"
    if helper.used then
        words = helper.why == "followed" and "Used, " .. kind.where .. " says so" or USED[helper.why] or "Used"
    end
    return words .. (helper.on and helper.note and ". " .. helper.note or "")
end

local helperRow = Kit.Row(
    "AddOns that add more",
    WORDS .. " helper addon addons more data prices recipes",
    function(view, host)
        local texts = {}
        local intro = Kit.Text(host, "small", "LABEL")
        intro:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -8)
        intro:SetWordWrap(true)
        intro:SetText("All items work without them. If you have one, its data shows in the tooltips by itself.")
        function view.Draw(width)
            local colors, used = API.Colors(), 0
            intro:SetWidth(width - 2 * PAD)
            local top = 8 + math.max(12, math.ceil(intro:GetStringHeight())) + 8
            local function put(words, color, left, wide)
                used = used + 1
                local text = texts[used] or Kit.Text(host, "small", "TEXT")
                texts[used] = text
                local c = colors[color]
                text:SetTextColor(c[1], c[2], c[3])
                text:ClearAllPoints()
                text:SetPoint("TOPLEFT", host, "TOPLEFT", PAD + left, -top)
                text:SetWidth(wide)
                text:SetText(words)
                text:Show()
                return math.max(12, math.ceil(text:GetStringHeight()))
            end
            for _, kind in ipairs(IB.Helpers()) do
                if kind.helpers[1] then
                    top = top + put(kind.adds, "TEXT", 0, width - 2 * PAD) + 4
                    for _, helper in ipairs(kind.helpers) do
                        local name = not helper.on and helper.missing or helper.name
                        local high = put(name, helper.on and "VALUE" or "OFF", 14, 170)
                        local wide = math.max(120, width - 2 * PAD - 190)
                        local words = helperWords(kind, helper)
                        top = top + math.max(high, put(words, helper.used and "GOOD" or "OFF", 190, wide)) + 4
                    end
                    top = top + 6
                end
            end
            for i = used + 1, #texts do
                texts[i]:Hide()
            end
            return top
        end
    end
)

-- Who offers items of their own (Public.lua, API.md).
local function offerWords()
    local out = {}
    for i, one in ipairs(IB.Offers()) do
        out[i] = one.name .. ": " .. one.count .. (one.count == 1 and " item" or " items")
    end
    return out[1] and table.concat(out, ", ") or "No other AddOn offers an item now."
end

-- ---------------------------------------------------------------------------------------------
-- The cards
-- ---------------------------------------------------------------------------------------------

local function addCards()
    itemRows()
    Kit.AddCard(PAGE, {
        label = "Info Bar",
        wide = true,
        items = {
            Kit.ChangedRow(PAGE),
            Kit.Toggle({
                key = "infoBar.on",
                label = "Info Bar",
                desc = "Shows your bars. DaylightUI's own bar at the bottom rests meanwhile.",
                search = WORDS .. " enable on off",
            }),
            {
                type = "text",
                label = "Your bars show after the fight: DaylightUI puts its own bar away only then.",
                hidden = function()
                    return IB.AfterFight() ~= "on"
                end,
            },
            {
                type = "text",
                label = "Your bars go after the fight: DaylightUI brings its own bar back only then.",
                hidden = function()
                    return IB.AfterFight() ~= "off"
                end,
            },
            Kit.Toggle({
                key = "infoBar.locked",
                label = "Lock positions",
                desc = "On the bars, only right-click and drag moves an item then.",
                search = WORDS .. " lock drag move",
            }),
        },
    })
    Kit.AddCard(PAGE, { label = "Bars and items", items = { addRow, listRow } })
    Kit.AddCard(PAGE, { label = "Settings", items = rows })
    made = true
    local helpers = {}
    for _, kind in ipairs(IB.Helpers()) do
        if kind.helpers[2] then
            helpers[#helpers + 1] = helperMenu(kind)
        end
    end
    helpers[#helpers + 1] = helperRow
    helpers[#helpers + 1] = Kit.Toggle({
        key = "infoBar.hints",
        label = "Name them in the tooltips",
        desc = "A line that says which AddOn would show more there.",
        search = WORDS .. " hint tooltip helper",
    })
    helpers[#helpers + 1] = Kit.Toggle({
        key = "infoBar.others",
        label = "Items of other AddOns",
        desc = "AddOns can offer items for your bars. Nothing shows until you add it. "
            .. "Off: theirs leave your bars, and come back when you turn this on.",
        search = WORDS .. " other addons offer plugin",
    })
    helpers[#helpers + 1] = { type = "text", label = offerWords }
    Kit.AddCard(PAGE, { label = "AddOns that add more", items = helpers })
    IB.LateItem = function(item)
        ns.Try(lateCard, item)
    end
end

ns.me.On("Login", function()
    ns.Try(addCards)
end)
