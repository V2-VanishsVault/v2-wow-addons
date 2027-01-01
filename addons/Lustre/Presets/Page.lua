-- The Presets page (docs/plan/presets.md): whole looks as tiles, the clicked one as an example with the buttons that
-- use it, what a look may change, the player's own looks, and looks as text. Core/Plugin.lua declares the page.
--
-- A click on a tile only shows a look. Nothing of the player's interface changes before "Use this look".
local _, ns = ...
if not ns.me or not ns.PageKit or not ns.Presets or not ns.PresetPicture or not ns.Presets.ready then
    return
end

local API, Kit, Presets, Picture, Text = ns.API, ns.PageKit, ns.Presets, ns.PresetPicture, ns.PresetText
local PAGE = "Lustre.presets"
local WORDS = "preset presets look looks theme style whole set "
local PAD = Kit.PAD
local SURE, DOUBLE = 3, 0.25 -- seconds a button waits for its second click, and in which one is only a double click

-- None of this is saved: the look the example shows, the line after the last click, the button that wants a second
-- click ({ what = "delete" or "over", at }), and the look whose text is open.
local shown, message, sure, copied

local function look()
    return shown and Presets.Find(shown) or Presets.State().look or ns.PresetLooks[1]
end

local function own()
    local now = look()
    return now.own and now or nil
end

-- Another click: what the last one said and asked is over.
local function fresh()
    message, sure, copied, Presets.result = nil, nil, nil, nil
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

local function status()
    local state, result = Presets.State(), Presets.result or {}
    if state.busy then
        return "Changing your look..."
    elseif message then
        return message
    elseif result.undone and not result.refused then
        local stays = result.stays[1] and " What you changed since then stays: " .. listed(result.stays) .. "." or ""
        return "Your look is back." .. stays
    elseif not state.look then
        return "You use no look from here now."
    elseif state.changed then
        return state.look.name .. ", with changes of yours."
    end
    return "Using " .. state.look.name .. "."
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

-- A look of the player's from before the colors of health and power were saved: the words for what it lacks, or nil.
local function missingBars(now)
    local out = {}
    for _, one in ipairs({ { "health", ns.Places.SHARED_HEALTH }, { "power", ns.Places.SHARED_POWER } }) do
        local rule = ns.PresetRules.Find("place:" .. one[2])
        local place = ns.PresetRules.Place(rule)
        local there = place and API.GetSetting(place.scope, place.mode) ~= nil -- else Save over would not add it
        if there and now.own and now.set[rule.key] == nil and Presets.PartIsOn(one[1]) then
            out[#out + 1] = one[1]
        end
    end
    return out[1] and table.concat(out, " and ") or nil
end

local function reason()
    local result = Presets.result or {}
    if InCombatLockdown() then
        return { text = "You can change your look after the fight." }
    elseif result.refused then
        local rest = result.back and "" or " Some settings could not be put back. Look at them on their pages."
        return { text = "Nothing was changed, because " .. result.refused .. "." .. rest }
    elseif result.notes and result.notes[1] then
        if result.undone then
            return { text = "Not back yet: " .. listed(result.notes) .. ". You can click Undo again later." }
        end
        return { text = "Not changed: " .. listed(result.notes) .. "." }
    elseif missingCircle(look()) then
        return { text = "This look uses a circle from " .. ns.Packs.About("circles").title .. "." }
    end
    local missing = missingBars(look())
    if missing then
        return {
            text = "This look was saved without the colors of your "
                .. missing
                .. " bars, so those stay as they are. To add the colors you have now, click Save over, under My looks.",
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
        sure = nil -- back on the page it asks again
    end,
    make = function(stage)
        local picture = Picture.New(stage)
        picture:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
        local use, undo, save = API.Button(stage, "", 24), API.Button(stage, "", 24), API.Button(stage, "", 24)
        fit(use, "Use this look")
        fit(undo, "Undo")
        fit(save, "Save my look")
        undo:SetPoint("LEFT", use, "RIGHT", 6, 0)
        save:SetPoint("LEFT", undo, "RIGHT", 6, 0)
        use:SetScript("OnClick", function()
            local now = look()
            fresh()
            shown = now.id
            Presets.Use(now)
            API.RefreshOptions()
        end)
        undo:SetScript("OnClick", function()
            fresh()
            if Presets.BringBack() then
                message = "Your looks are back."
            else
                Presets.Undo()
            end
            API.RefreshOptions()
        end)
        save:SetScript("OnClick", function()
            fresh()
            if Presets.IsFull() then
                message = "You have " .. Presets.MOST .. " looks. Delete one first."
            else
                local new = Presets.Save()
                message = new and "Saved as " .. new.name .. ". You can use it on all your characters." or nil
            end
            API.RefreshOptions()
        end)
        local high
        return function(wide)
            fight:RegisterEvent("PLAYER_REGEN_DISABLED")
            fight:RegisterEvent("PLAYER_REGEN_ENABLED")
            local busy = Presets.State().busy == true
            -- DaylightUI draws the page again and again while a look is written.
            if not (busy and high) then
                local scale = math.min(1, wide / Picture.WIDE)
                picture:SetScale(scale)
                picture.Set(look())
                high = math.ceil(Picture.HIGH * scale) + 10
                use:ClearAllPoints()
                use:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, -high)
            end
            local free = not busy and not InCombatLockdown()
            enable(use, free)
            enable(undo, free and (Presets.Removed() or Presets.CanUndo()) ~= nil)
            enable(save, not busy)
            return high + 24, look().line .. "\n" .. status()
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

-- A name and a button that wants a second click, as DaylightUI's do: amber while it waits, for 3 seconds, and a fast
-- double click does not count. o = { what = its word in sure, first, second = what it says, search, desc, act(look) }.
local function buttonRow(label, o)
    return Kit.Row(label, WORDS .. o.search, function(view, host)
        Kit.Line(host)
        local button = API.Button(host, "", 24)
        button:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
        view.Follow(button)
        Kit.Label(host, label, button)
        local plain = { button.text:GetTextColor() }
        button:SetScript("OnClick", function()
            local armed = sure
            if not armed or armed.what ~= o.what then
                fresh()
                local mine = { what = o.what, at = GetTime() }
                sure = mine
                C_Timer.After(SURE, function()
                    if sure == mine then
                        sure = nil
                        API.RefreshOptions()
                    end
                end)
            elseif GetTime() - armed.at < DOUBLE then
                return
            else
                fresh()
                o.act(own())
            end
            API.RefreshOptions()
        end)
        function view.Draw()
            local waits = sure ~= nil and sure.what == o.what
            local color = waits and API.Colors().WARN or plain
            fit(button, waits and o.second or o.first)
            button.text:SetTextColor(color[1], color[2], color[3])
            return 40
        end
    end, o.hidden, { desc = o.desc, light = true })
end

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
                ns.Try(Presets.Rename, id, words)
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
local copyRow = Kit.Row("Copy as text", WORDS .. "copy text share send export string code", function(view, host)
    Kit.Line(host)
    local button = API.Button(host, "", 24)
    button:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, -8)
    local label = Kit.Text(host, "body", "TEXT")
    label:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -13)
    label:SetText("Copy as text")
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
    local hint = Kit.Text(host, "small", "LABEL")
    hint:SetWordWrap(true)
    hint:SetText("Press " .. (IsMacClient() and "Command" or "Ctrl") .. "+C to copy, then send it to a friend.")
    button:SetScript("OnClick", function()
        local open, now = copied, own()
        fresh()
        local text = not open and Text.Pack(now)
        copied = text and { id = now.id, text = text } or nil
        if not open and not text then
            message = "This look could not be made into a text."
        end
        API.RefreshOptions()
    end)
    function view.Draw(width)
        local open = copied ~= nil and copied.id == own().id
        fit(button, open and "Close" or "Show the text")
        box:SetShown(open)
        hint:SetShown(open)
        if not open then
            view.text = nil
            return 40
        end
        local room = width - 2 * PAD
        box:ClearAllPoints()
        box:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -40)
        box:SetWidth(room)
        hint:ClearAllPoints()
        hint:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -72)
        hint:SetWidth(room)
        if view.text ~= copied.text then
            view.text = copied.text
            box:SetText(copied.text)
            box:SetFocus()
            box:HighlightText()
        end
        return 72 + math.max(12, math.ceil(hint:GetStringHeight())) + 10
    end
end, function()
    return notOwn() or not Text.ready
end)

local over = {
    what = "over",
    first = "Save over",
    second = "Click again to save over it",
    search = "save over replace update",
    desc = "The look you picked becomes what you use now. What it was before is lost.",
    hidden = notOwn,
    act = function(now)
        if Presets.Save(now.id) then
            message = now.name .. " is now as your look is."
        else
            message = "Nothing was saved, because your look is still changing. Try again in a moment."
        end
    end,
}
local delete = {
    what = "delete",
    first = "Delete",
    second = "Click again to delete",
    search = "delete remove",
    desc = "Only the saved look goes. Your interface stays as it is.",
    hidden = notOwn,
    act = function(now)
        Presets.Delete(now.id)
        shown = nil
        message = now.name .. " is deleted."
    end,
}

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
        Kit.TileRow({
            label = "My looks",
            search = WORDS .. "own my saved",
            tiles = function()
                return tiles(Presets.Own())
            end,
            state = function()
                return at(Presets.Own())
            end,
            width = 150,
            height = Picture.TILE_HEIGHT,
            paint = Picture.Tile,
            hidden = function()
                return Presets.Own()[1] == nil
            end,
        }),
        nameRow,
        buttonRow("Save how it is now in this look", over),
        copyRow,
        buttonRow("Delete this look", delete),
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
        return { text = "You have " .. Presets.MOST .. " looks. Delete one first." }
    end
    local found, left = Text.Unpack(text)
    if not found then
        return { text = BAD[left] }
    end
    local new = Presets.Add(found.name, found.set)
    local words = "Added: " .. new.name .. ". Click it to see it."
    if left == 1 then
        words = words .. " 1 setting in it is not known here and was left out."
    elseif left > 1 then
        words = words .. " " .. left .. " settings in it are not known here and were left out."
    end
    return { text = words, good = true }
end

Kit.AddCard(PAGE, {
    label = "Bring in a look",
    items = {
        Kit.Row("Bring in a look", WORDS .. "import paste text string code friend add", function(view, host)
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
