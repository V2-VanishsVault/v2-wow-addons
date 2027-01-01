-- The Presets page (docs/plan/presets.md): whole looks as tiles, the clicked one as an example with the buttons that
-- use it, what a look may change, the player's own looks, and looks as text. Core/Plugin.lua declares the page.
--
-- A click on a tile only shows a look. Nothing of the player's interface changes before a button that uses it.
-- The player's own come in two kinds: Look only, and Full preset, which has the layout too.
local _, ns = ...
if not ns.me or not ns.PageKit or not ns.Presets or not ns.PresetPicture or not ns.Presets.ready then
    return
end

local API, Kit, Presets, Picture, Text = ns.API, ns.PageKit, ns.Presets, ns.PresetPicture, ns.PresetText
local Layout = ns.Layout
local PAGE = "Lustre.presets"
local WORDS = "preset presets look looks theme style whole set "
local PAD = Kit.PAD
local SURE, DOUBLE = 3, 0.25 -- seconds a button waits for its second click, and in which one is only a double click

-- None of this is saved: the look the example shows, the line after the last click, the button that wants a second
-- click ({ what = "delete", "over" or "use", at }), the look whose text is open ({ id, text, full = with its layout }),
-- the question for a name ({ full = the kind, clash = the look that has the name already, at }), and the kind picked
-- for Save over ({ id, full }).
local shown, message, sure, copied, naming, overKind

local KINDS = { { full = false, words = "Look only" }, { full = true, words = "Full preset (includes layout)" } }
local FULL = "You have " .. Presets.MOST .. " looks. Delete one first."
local NOT_SAVED = {
    busy = "Nothing was saved, because your look is still changing. Try again in a moment.",
    full = FULL,
    big = "Nothing was saved, because this is too much for one preset.",
    spots = "Nothing was saved, because Lustre could not read where your frames stand.",
}

local function look()
    return shown and Presets.Find(shown) or Presets.State().look or ns.PresetLooks[1]
end

local function own()
    local now = look()
    return now.own and now or nil
end

-- Another click: what the last one said and asked is over.
local function fresh()
    message, sure, copied, naming, Presets.result = nil, nil, nil, nil, nil
end

-- A button that wants a second click, as DaylightUI's do: for 3 seconds, and a fast double click does not count.
local function waitsFor(what)
    return sure ~= nil and sure.what == what
end
local function twice(what, act)
    if not waitsFor(what) then
        fresh()
        local mine = { what = what, at = GetTime() }
        sure = mine
        C_Timer.After(SURE, function()
            if sure == mine then
                sure = nil
                API.RefreshOptions()
            end
        end)
    elseif GetTime() - sure.at < DOUBLE then
        return
    else
        fresh()
        act()
    end
    API.RefreshOptions()
end

local function show(id)
    fresh()
    shown = id
    API.RefreshOptions()
end

-- ---------------------------------------------------------------------------------------------
-- What the page says
-- ---------------------------------------------------------------------------------------------

local function listed(notes)
    local out = {}
    for i, note in ipairs(notes) do
        out[i] = note.words .. (note.why and " (" .. note.why .. ")" or "")
    end
    return table.concat(out, ", ")
end

-- After Undo, and after a look was saved: what could not be kept, and why.
local LOST = " A 3D look that is part of the name of one frame's texture could not be kept for that frame alone."
local STAYED = " What DaylightUI does not show now stayed in it as it was."

local function told(what)
    return (what and what.stayed and STAYED or "") .. (what and what.lost and LOST or "")
end

local WAITS = {
    fight = "The positions follow after the fight.",
    unlock = "The positions follow when you lock your frames.",
}

local function status()
    local state, result = Presets.State(), Presets.result or {}
    if state.busy then
        return WAITS[state.waits] or "Changing your look..."
    elseif message then
        return message
    elseif result.stopped then
        return "Stopped, because DaylightUI went to another profile. Nothing was changed in this one."
    elseif result.undone and not result.refused and not result.halfway then
        local stays = result.stays[1] and " What you changed since then stays: " .. listed(result.stays) .. "." or ""
        return (result.layout and "Your look and layout are back." or "Your look is back.") .. stays .. told(result)
    elseif not state.look then
        return "You use no look from here now."
    elseif state.changed then
        return state.look.name .. ", with changes of yours."
    end
    return "Using " .. state.look.name .. (state.lookOnly and ", look only." or ".")
end

-- A circle of the pack that is not there, by the look on show.
local function missingCircle(now)
    local id = now.set.circle
    if not id or not ns.Packs.Known("circles", id) then
        return false
    end
    for _, design in ipairs(ns.Circles.STYLES) do
        if design.id == id then
            return false
        end
    end
    return true
end

-- What a look of the player's from before it was saved lacks, for the sentence below, or nil. The textures of single
-- frames count only while one has its own: without, nothing is different.
local function missing(now)
    local Rules, bars, out = ns.PresetRules, {}, {}
    if not now.own then
        return nil
    end
    for _, one in ipairs({ { "health", ns.Places.SHARED_HEALTH }, { "power", ns.Places.SHARED_POWER } }) do
        local rule = Rules.Find("place:" .. one[2])
        local place = Rules.Place(rule)
        local there = place and API.GetSetting(place.scope, place.mode) ~= nil -- else Save over would not add it
        if there and now.set[rule.key] == nil and Presets.PartIsOn(one[1]) then
            bars[#bars + 1] = one[1]
        end
    end
    if bars[1] then
        out[1] = "the colors of your " .. table.concat(bars, " and ") .. " bars"
    end
    for _, rule in ipairs(Presets.PartIsOn("texture") and Rules.SINGLE or {}) do
        local texture = API.GetSetting(rule.scope, rule.path)
        if now.set[rule.key] == nil and texture ~= nil and texture ~= rule.normal then
            out[#out + 1] = "the bar textures of single frames"
            break
        end
    end
    if now.set["tooltips.on"] == nil and Presets.PartIsOn("tooltips") and ns.Get("tooltips.on") == true then
        out[#out + 1] = "your tooltip settings"
    end
    return out[1] and table.concat(out, " and without ") or nil
end

local function reason()
    local result = Presets.result or {}
    local why = Presets.LayoutWhy(look())
    if Layout.Waits() then
        return nil -- the line above says it
    elseif InCombatLockdown() then
        return { text = "You can change your look after the fight." }
    elseif Presets.Halfway() then
        return { text = "Your last layout was not finished. Undo puts all of it back as it was before." }
    elseif result.refused then
        local rest = result.back and "" or " Some settings could not be put back. Look at them on their pages."
        return { text = "Nothing was changed, because " .. result.refused .. "." .. rest }
    elseif result.notes and result.notes[1] then
        if result.undone then
            return { text = "Not back yet: " .. listed(result.notes) .. ". You can click Undo again later." }
        end
        return { text = "Not changed: " .. listed(result.notes) .. "." }
    elseif why == "screen" then
        return { text = "This preset was made on a screen of another size, so only its look can be used here." }
    elseif why == "unlock" then
        return { text = "Lock your frames first. Then you can use the layout." }
    elseif missingCircle(look()) then
        return { text = "This look uses a circle from " .. ns.Packs.About("circles").title .. "." }
    end
    local lacks = missing(look())
    if lacks then
        return {
            text = "This look was saved without "
                .. lacks
                .. ", so those stay as they are. To add them, use this look first, "
                .. "then click Save over under My looks.",
        }
    end
end

-- ---------------------------------------------------------------------------------------------
-- The example and its buttons
-- ---------------------------------------------------------------------------------------------

local function fit(button, words)
    button.text:SetText(words)
    button:SetWidth(math.ceil(button.text:GetStringWidth()) + 24)
end

local function enable(button, on)
    button:SetEnabled(on)
    button:SetAlpha(on and 1 or 0.4)
end

-- The buttons are gray in a fight. The events are listened to only while the page is open.
local fight = CreateFrame("Frame")
fight:SetScript("OnEvent", function()
    C_Timer.After(0, API.RefreshOptions) -- the lockdown starts after the first of the two events
end)

-- The accent of DaylightUI's own main buttons (since its API 1.8).
local function main(button)
    if type(API.MainButton) == "function" then
        ns.Try(API.MainButton, button, true)
    end
end

-- Gives the words of those buttons the color of a warning, or their own again.
local function ambers(...)
    local plain = {}
    for _, button in ipairs({ ... }) do
        plain[button] = { button.text:GetTextColor() }
    end
    return function(button, on)
        local color = on and API.Colors().WARN or plain[button]
        button.text:SetTextColor(color[1], color[2], color[3])
    end
end

-- Puts buttons side by side from a height on, in as many lines as they need. Returns where the last line ends.
local function flow(host, buttons, top, wide)
    local left = 0
    for _, button in ipairs(buttons) do
        local width = button:GetWidth()
        if left > 0 and left + width > wide then
            left, top = 0, top + 30
        end
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", host, "TOPLEFT", left, -(top + (24 - button:GetHeight()) / 2))
        button:Show()
        left = left + width + 6
    end
    return top + 24
end

-- Two buttons for the kind, a check on the picked one. pick(full) on a click. Returns them and draw(full).
local function kindButtons(host, pick)
    local buttons = {}
    for i, kind in ipairs(KINDS) do
        buttons[i] = API.Button(host, "", 24)
        buttons[i]:SetScript("OnClick", function()
            pick(kind.full)
        end)
    end
    return buttons,
        function(full)
            for i, kind in ipairs(KINDS) do
                local picked = kind.full == full
                fit(buttons[i], (picked and "|A:common-icon-checkmark:12:12|a " or "") .. kind.words)
                buttons[i]:SetAlpha(picked and 1 or 0.7)
            end
        end
end

-- What a Full preset does not hold, for the question and for Save over.
local function fullHint()
    return "The look, and where your frames stand and how large they are. "
        .. (Layout.CanMove() and "" or "This version of DaylightUI shows Lustre only the sizes, not the positions. ")
        .. "The direction in which party and raid frames grow is not saved."
end

-- "Save my look": asks for the name and the kind, in place of the buttons. Nothing is saved before Save or Enter.
local function nameStep(stage)
    local step = CreateFrame("Frame", nil, stage)
    step:SetAllPoints(stage)
    step:Hide()
    local box = API.Input(step, { maxLetters = Presets.NAME_LETTERS })
    box:SetHeight(26)
    local save, cancel = API.Button(step, "", 24), API.Button(step, "", 24)
    main(save)
    local hint = Kit.Text(step, "small", "LABEL")
    hint:SetWordWrap(true)
    local kinds, drawKinds = kindButtons(step, function(full)
        if naming then
            naming.full, naming.clash = full, nil
            API.RefreshOptions()
        end
    end)

    local function words()
        return ns.InfoBar.CleanText(box:GetText(), Presets.NAME_LETTERS)
    end
    local function close()
        box:ClearFocus()
        fresh()
    end
    local function keep(over)
        local new, why, what = Presets.Save({ name = words(), full = naming.full, id = over and over.id or nil })
        close()
        if new then
            shown = new.id
            message = over and new.name .. " is saved over."
                or "Saved as " .. new.name .. ". You can use it on all your characters."
            message = message .. told(what)
        else
            message = NOT_SAVED[why] or NOT_SAVED.busy
        end
    end
    -- byEnter: a name that is taken needs a click, so that a second Enter never saves over something.
    local function go(byEnter)
        if not naming or words() == "" then
            return
        end
        local clash = Presets.ByName(words())
        if not clash then
            keep()
        elseif naming.clash ~= clash.id then
            naming.clash, naming.at = clash.id, GetTime()
        elseif not byEnter and GetTime() - naming.at >= DOUBLE then
            keep(clash)
        end
        API.RefreshOptions()
    end
    save:SetScript("OnClick", function()
        go(false)
    end)
    box:SetScript("OnEnterPressed", function()
        go(true)
    end)
    cancel:SetScript("OnClick", function()
        if naming and naming.clash then
            naming.clash = nil
            box:SetFocus()
            box:HighlightText()
        else
            close()
        end
        API.RefreshOptions()
    end)
    box:SetScript("OnEscapePressed", function()
        close()
        API.RefreshOptions()
    end)
    box:HookScript("OnTextChanged", function(_, byPlayer)
        if naming and byPlayer then
            if naming.clash then
                naming.clash = nil
                API.RefreshOptions()
            end
            enable(save, words() ~= "")
        end
    end)

    function step.Open()
        naming = { full = false }
        step:Show()
        box:SetText(Presets.Suggest())
        box:SetFocus()
        box:HighlightText()
    end
    function step.Draw(top, wide)
        local clash = naming.clash and Presets.Find(naming.clash)
        fit(save, clash and "Save over it" or "Save")
        fit(cancel, clash and "Change the name" or "Cancel")
        enable(save, words() ~= "")
        drawKinds(naming.full)
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", step, "TOPLEFT", 0, -top)
        box:SetWidth(math.min(wide, 260))
        top = flow(step, kinds, top + 32, wide) + 6
        top = flow(step, { save, cancel }, top, wide) + 6
        local text = naming.full and fullHint() or "Colors, borders, bars, rings and circles. Using it moves nothing."
        if clash then
            text = "You already have a preset called "
                .. clash.name
                .. ". Save over it? What it was before is lost"
                .. (clash.layout and not naming.full and ", its layout too." or ".")
        end
        local color = API.Colors()[clash and "WARN" or "LABEL"]
        hint:SetTextColor(color[1], color[2], color[3])
        hint:SetText(text)
        hint:SetWidth(wide)
        hint:ClearAllPoints()
        hint:SetPoint("TOPLEFT", step, "TOPLEFT", 0, -top)
        return top + math.max(12, math.ceil(hint:GetStringHeight()))
    end
    return step
end

ns.Samples.presets = Kit.Sample({
    wraps = true,
    title = function()
        return look().name
    end,
    wide = function(width)
        return math.min(width, Picture.WIDE)
    end,
    reason = reason,
    onHide = function()
        fight:UnregisterAllEvents()
        sure, naming = nil, nil -- back on the page it asks again
    end,
    make = function(stage)
        local picture = Picture.New(stage)
        picture:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
        local layoutUse, use = API.Button(stage, "", 24), API.Button(stage, "", 24)
        local undo, save, delete = API.Button(stage, "", 24), API.Button(stage, "", 24), API.Button(stage, "", 24)
        main(layoutUse)
        local amber = ambers(layoutUse, delete)
        fit(undo, "Undo")
        fit(save, "Save my look")
        local function start(full)
            local now = look()
            fresh()
            shown = now.id
            Presets.Use(now, nil, full)
            API.RefreshOptions()
        end
        layoutUse:SetScript("OnClick", function()
            if look().sent then
                twice("use", function()
                    start(true)
                end)
            else
                start(true)
            end
        end)
        use:SetScript("OnClick", function()
            start(false)
        end)
        undo:SetScript("OnClick", function()
            fresh()
            local back, name = Presets.BringBack()
            if name then
                local again = Presets.ByName(name)
                shown, message = again and again.id or shown, name .. " is back."
            elseif back then
                message = "Your looks are back."
            elseif not Presets.Undo() and API.IsUnlocked() then
                message = "Lock your frames first. Then click Undo."
            end
            API.RefreshOptions()
        end)
        delete:SetScript("OnClick", function()
            local now = own()
            twice("delete", function()
                Presets.Delete(now.id)
                shown = nil
                message = now.name .. " is deleted. Undo brings it back."
            end)
        end)
        local step = nameStep(stage)
        save:SetScript("OnClick", function()
            fresh()
            if Presets.IsFull() then
                message = FULL
            else
                step.Open()
            end
            API.RefreshOptions()
        end)

        local high
        return function(wide)
            fight:RegisterEvent("PLAYER_REGEN_DISABLED")
            fight:RegisterEvent("PLAYER_REGEN_ENABLED")
            local state, now = Presets.State(), look()
            local busy = state.busy == true
            -- DaylightUI draws the page again and again while a look is written.
            if not (busy and high) then
                local scale = math.min(1, wide / Picture.WIDE)
                picture:SetScale(scale)
                picture.Set(now)
                high = math.ceil(Picture.HIGH * scale) + 10
            end
            step:SetShown(naming ~= nil)
            for _, button in ipairs({ layoutUse, use, undo, save, delete }) do
                button:Hide()
            end
            if naming then
                return step.Draw(high, wide), now.line .. "\n" .. status()
            end
            local free = not busy and not InCombatLockdown()
            local why = Presets.LayoutWhy(now)
            local offers = why == nil or why == "unlock"
            fit(layoutUse, waitsFor("use") and "Click again to move your frames" or "Use look and layout")
            amber(layoutUse, waitsFor("use"))
            enable(layoutUse, free and why == nil)
            fit(use, now.layout and "Use look only" or "Use this look")
            use:SetHeight(offers and 20 or 24)
            enable(use, free)
            enable(undo, free and (Presets.Removed() or Presets.CanUndo()) ~= nil)
            enable(save, not busy)
            fit(delete, waitsFor("delete") and "Click again to delete" or "Delete")
            amber(delete, waitsFor("delete"))
            enable(delete, not busy)
            local list = offers and { layoutUse, use, undo, save } or { use, undo, save }
            if now.own then
                list[#list + 1] = delete
            end
            return flow(stage, list, high, wide), now.line .. "\n" .. status()
        end
    end,
})

-- ---------------------------------------------------------------------------------------------
-- The cards
-- ---------------------------------------------------------------------------------------------

local function tiles(list)
    local out = {}
    for i, one in ipairs(list) do
        out[i] = {
            name = one.name,
            look = one,
            click = function()
                show(one.id)
            end,
        }
    end
    return out
end

local function at(list)
    local id = look().id
    for i, one in ipairs(list) do
        if one.id == id then
            return i, true
        end
    end
    return nil, true
end

Kit.AddCard(PAGE, {
    label = "Looks",
    items = {
        Kit.ChangedRow(PAGE),
        Kit.TileRow({
            label = "Looks",
            search = WORDS .. "forge frost neon arcana gold grove tide shadow library steel plain",
            tiles = tiles(ns.PresetLooks),
            state = function()
                return at(ns.PresetLooks)
            end,
            width = 150,
            height = Picture.TILE_HEIGHT,
            paint = Picture.Tile,
        }),
    },
})

local parts = {}
for i, part in ipairs(ns.PresetRules.PARTS) do
    parts[i] = Kit.Toggle({
        key = "presets.parts." .. part.id,
        label = part.label,
        search = WORDS .. "part change keep",
        desc = part.desc .. ".",
    })
end
parts[#parts + 1] = Kit.Toggle({
    key = "presets.readyBars",
    label = "Lustre's looks color health and power",
    search = WORDS .. "health power class color bars",
    desc = "Then you no longer see class colors and power type colors there. "
        .. "Your own looks always bring the colors you saved.",
    disabled = function()
        return not Presets.PartIsOn("health") and not Presets.PartIsOn("power")
    end,
})
Kit.AddCard(PAGE, { label = "What a look changes", items = parts })

local function notOwn()
    return own() == nil
end

-- The name is saved with Enter or a click elsewhere; Escape leaves the old one. Saved in the next frame: the box can
-- lose the focus while DaylightUI draws the page, and saving draws it again.
local nameRow = Kit.Row("Name", WORDS .. "name rename call title", function(view, host)
    Kit.Line(host)
    local box = API.Input(host, { maxLetters = Presets.NAME_LETTERS })
    box:SetWidth(230)
    box:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
    Kit.Label(host, "Name", box)
    box:HookScript("OnEditFocusGained", function()
        local now = own()
        view.id, view.cancel = now and now.id, nil
    end)
    box:SetScript("OnEscapePressed", function()
        view.cancel = true
        box:ClearFocus()
    end)
    box:HookScript("OnEditFocusLost", function()
        local id, words = view.id, not view.cancel and box:GetText() or nil
        view.id, view.cancel = nil, nil
        C_Timer.After(0, function()
            if id and words then
                local ok, done = ns.Try(Presets.Rename, id, words)
                if ok and not done then
                    message = "You already have a preset with that name."
                end
            end
            API.RefreshOptions()
        end)
    end)
    function view.Draw()
        local now = own()
        if view.id and view.id ~= now.id then
            box:ClearFocus() -- the page went on to another look
        end
        if not view.id then
            box:SetText(now.name)
        end
        return 40
    end
end, notOwn)

-- The text to copy: selected as it opens, and whatever is typed gives way to it again. AddOns cannot
-- copy by themselves.
local copyRow = Kit.Row("Copy export text", WORDS .. "copy as text share send export string code", function(view, host)
    Kit.Line(host)
    local button = API.Button(host, "", 24)
    button:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, -8)
    local label = Kit.Text(host, "body", "TEXT")
    label:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -13)
    label:SetText("Copy export text")
    local box = API.Input(host, {})
    box:SetHeight(26)
    box:HookScript("OnTextChanged", function(self, byPlayer)
        if byPlayer and copied then
            self:SetText(copied.text)
            self:HighlightText()
        end
    end)
    box:HookScript("OnEditFocusGained", function(self)
        self:HighlightText()
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    -- Off every time: the layout is the player's own, and not everybody wants to send it along.
    local with = API.Switch(host)
    with:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, -76)
    local withLabel = Kit.Text(host, "small", "TEXT")
    withLabel:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -79)
    withLabel:SetText("With the layout")
    local function pack(now, full)
        local text = Text.Pack(now, full)
        copied = text and { id = now.id, text = text, full = full } or nil
        if not text then
            message = "This preset could not be made into a text."
        end
    end
    with:SetScript("OnClick", function()
        if copied then
            pack(own(), not copied.full)
            API.RefreshOptions()
        end
    end)
    local hint = Kit.Text(host, "small", "LABEL")
    hint:SetWordWrap(true)
    hint:SetText("Press " .. (IsMacClient() and "Command" or "Ctrl") .. "+C to copy, then send it to a friend.")
    button:SetScript("OnClick", function()
        local open, now = copied, own()
        fresh()
        if not open then
            pack(now, false)
        end
        API.RefreshOptions()
    end)
    function view.Draw(width)
        local open = copied ~= nil and copied.id == own().id
        fit(button, open and "Close" or "Show the text")
        local full = open and own().layout ~= nil
        box:SetShown(open)
        hint:SetShown(open)
        with:SetShown(full)
        withLabel:SetShown(full)
        if not open then
            view.text = nil
            return 40
        end
        local room = width - 2 * PAD
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -40)
        box:SetWidth(room)
        hint:ClearAllPoints()
        local top = full and 102 or 72
        hint:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -top)
        hint:SetWidth(room)
        if view.text ~= copied.text then
            view.text = copied.text
            box:SetText(copied.text)
            box:SetFocus()
            box:HighlightText()
        end
        with.SetOn(copied.full)
        return top + math.max(12, math.ceil(hint:GetStringHeight())) + 10
    end
end, function()
    return notOwn() or not Text.ready
end)

-- Saves over the preset on show. The kind starts at its own, and can be turned into the other one.
local overRow = Kit.Row(
    "Save how it is now in this preset",
    WORDS .. "save over replace update kind layout",
    function(view, host)
        Kit.Line(host)
        local button = API.Button(host, "", 24)
        button:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, -8)
        view.Follow(button)
        local label = Kit.Text(host, "body", "TEXT")
        label:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -13)
        label:SetText("Save how it is now in this preset")
        local amber = ambers(button)
        local hint = Kit.Text(host, "small", "LABEL")
        hint:SetWordWrap(true)
        local holder = CreateFrame("Frame", nil, host)
        holder:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, 0)
        holder:SetSize(1, 1)
        local kinds, drawKinds = kindButtons(holder, function(full)
            sure, overKind = nil, { id = own().id, full = full }
            API.RefreshOptions()
        end)
        local function kind(now)
            if overKind and overKind.id == now.id then
                return overKind.full
            end
            return now.layout ~= nil
        end
        button:SetScript("OnClick", function()
            twice("over", function()
                local now = own()
                local new, why, what = Presets.Save({ id = now.id, full = kind(now) })
                overKind = nil
                message = NOT_SAVED[why] or NOT_SAVED.busy
                if new then
                    local words = new.layout and ", with the layout." or "."
                    message = now.name .. " is now as your look is" .. words .. told(what)
                end
            end)
        end)
        function view.Draw(width)
            local now = own()
            local full, room = kind(now), width - 2 * PAD
            fit(button, waitsFor("over") and "Click again to save over it" or "Save over")
            amber(button, waitsFor("over"))
            drawKinds(full)
            local top = flow(holder, kinds, 40, room) + 6
            local words = "What it was before is lost."
            if full then
                words = fullHint() .. " " .. words
            elseif now.layout then
                words = "It becomes a Look only preset. The layout in it is lost."
            end
            hint:SetText(words)
            hint:SetWidth(room)
            hint:ClearAllPoints()
            hint:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -top)
            return top + math.max(12, math.ceil(hint:GetStringHeight())) + 10
        end
    end,
    notOwn,
    {
        desc = "The preset you picked becomes what you use now.",
        light = true,
    }
)

-- The player's own of one kind.
local function ofKind(full)
    local out = {}
    for _, one in ipairs(Presets.Own()) do
        if (one.layout ~= nil) == full then
            out[#out + 1] = one
        end
    end
    return out
end

local function ownTiles(label, full, search)
    return Kit.TileRow({
        label = label,
        title = label,
        search = WORDS .. "own my saved " .. search,
        tiles = function()
            return tiles(ofKind(full))
        end,
        state = function()
            return at(ofKind(full))
        end,
        width = 150,
        height = Picture.TILE_HEIGHT,
        paint = Picture.Tile,
        hidden = function()
            return ofKind(full)[1] == nil
        end,
    })
end

Kit.AddCard(PAGE, {
    label = "My looks",
    items = {
        {
            type = "text",
            label = "You have none yet. Save my look, at the top, keeps how all of it is now.",
            hidden = function()
                return Presets.Own()[1] ~= nil
            end,
        },
        ownTiles("Look only", false, ""),
        ownTiles("Full presets", true, "full layout positions sizes"),
        nameRow,
        overRow,
        copyRow,
    },
})

-- ---------------------------------------------------------------------------------------------
-- A look from a text
-- ---------------------------------------------------------------------------------------------

local BAD = {
    bad = "This is not a look from Lustre, or a part of it is missing.",
    newer = "This look was made with a newer Lustre. Update Lustre first.",
}
local answer -- { text, good } after a click on the button

local function bringIn(text)
    if Presets.IsFull() then
        return { text = FULL }
    end
    local found, left = Text.Unpack(text)
    if not found then
        return { text = BAD[left] }
    end
    local new, why = Presets.Add(found.name, found.set, { layout = found.layout, full = found.full })
    if not new then
        return { text = NOT_SAVED[why] or NOT_SAVED.busy }
    end
    local words = "Added: " .. new.name .. ". Click it to see it."
    if new.layout then
        words = words .. " It is a Full preset: its layout moves your frames only when you use it."
    elseif new.lacks then
        words = words .. " It was a Full preset, sent without its layout."
    end
    if left == 1 then
        words = words .. " 1 setting in it is not known here and was left out."
    elseif left > 1 then
        words = words .. " " .. left .. " settings in it are not known here and were left out."
    end
    return { text = words, good = true }
end

Kit.AddCard(PAGE, {
    label = "Import",
    items = {
        Kit.Row("Import", WORDS .. "bring in a look paste text string code friend add", function(view, host)
            local intro = Kit.Text(host, "small", "LABEL")
            intro:SetWordWrap(true)
            intro:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -8)
            intro:SetText("Paste the text of a look here. It joins your looks, and changes nothing until you use it.")
            local box = API.Input(host, { hint = "!LUSTRE1!..." })
            box:SetHeight(26)
            local button = API.Button(host, "", 24)
            fit(button, "Add to my looks")
            local said = Kit.Text(host, "small", "TEXT")
            said:SetWordWrap(true)
            button:SetScript("OnClick", function()
                fresh()
                answer = bringIn(box:GetText())
                if answer.good then
                    box:SetText("")
                end
                box:ClearFocus()
                API.RefreshOptions()
            end)
            box:SetScript("OnEscapePressed", function(self)
                self:ClearFocus()
            end)
            function view.Draw(width)
                local room = width - 2 * PAD
                intro:SetWidth(room)
                local tall = 8 + math.max(12, math.ceil(intro:GetStringHeight())) + 8
                box:ClearAllPoints()
                box:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -tall)
                box:SetWidth(room - button:GetWidth() - 8)
                button:ClearAllPoints()
                button:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, -(tall + 1))
                tall = tall + 26 + 8
                said:SetShown(answer ~= nil)
                if answer then
                    local color = API.Colors()[answer.good and "TEXT" or "WARN"]
                    said:SetTextColor(color[1], color[2], color[3])
                    said:SetText(answer.text)
                    said:SetWidth(room)
                    said:ClearAllPoints()
                    said:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -tall)
                    tall = tall + math.max(12, math.ceil(said:GetStringHeight())) + 8
                end
                return tall
            end
        end, function()
            return not Text.ready
        end),
    },
})

--- "Reset page": the switches, and the player's own looks go. What is on the screen now stays. The page's Undo brings
--- the looks back, DaylightUI's Undo the looks and the switches.
function ns.ResetPresets()
    fresh()
    local count = #Presets.Own()
    Presets.RemoveOwn()
    for _, part in ipairs(ns.PresetRules.PARTS) do
        local key = "presets.parts." .. part.id
        ns.Set(key, ns.Default(key))
    end
    ns.Set("presets.readyBars", ns.Default("presets.readyBars"))
    if count > 0 then
        shown, message = nil, "Your looks were removed. Undo brings them back."
    end
    API.RefreshOptions()
end
