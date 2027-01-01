-- The rows of "Thanks for a buff" on the options page (Thanks.lua). All but the list of messages are DaylightUI's.
-- The list is a row of our own: a box for each message and an empty one below them for a new one. It behaves like
-- DaylightUI's rows (ADR-0196): a light and a tooltip under the mouse, the round arrow while it is changed, and one
-- step in its Undo for each change. A box is saved with Enter or a click elsewhere; Escape leaves it as it was.
local _, ns = ...

if not ns.Thanks then
    return
end

local API, Thanks = ns.API, ns.Thanks
local helper, rows = Thanks.helper, Thanks.helper.rows

local SAVED = "thanksMessages"
local MOST, LETTERS = 10, 120
local PAD, HEAD, LINE, BOX = 14, 34, 32, 26
local TITLE = "Messages"
local DESC = "One of them is picked at random, never the same twice in a row. {name} becomes the name of "
    .. "who buffed you, and {buff} the name of the buff. To take one out, press its X or empty its box."

local views = setmetatable({}, { __mode = "k" }) -- by row frame: nothing is written onto DaylightUI's
local resets = 0 -- a box that was open during a reset is not saved after it

local function isChanged()
    return ns.Get(SAVED) ~= helper.defaults[SAVED]
end

function helper.Reset()
    resets = resets + 1
    ns.Set(SAVED, helper.defaults[SAVED])
end

-- Runs fn, which saves, as one step of DaylightUI's Undo. That is an internal of DaylightUI (ADR-0196): without it, or
-- after an error in it, fn runs all the same, and once. kind = "button" or "reset".
local function record(row, kind, fn)
    local options, ran = ns.DUI.Options, false
    local undo = type(options) == "table" and options.Undo
    local function run()
        ran = true
        ns.Try(fn)
    end
    if type(undo) == "table" and type(undo.Run) == "function" and type(row.page) == "table" then
        ns.Try(undo.Run, row.page, row.item, kind, run)
    end
    if not ran then
        run()
    end
    ns.RefreshPage()
end

-- One message becomes another. was = "": a new one. new = "": it goes. The place may have moved meanwhile.
local function change(row, place, was, new)
    local list = Thanks.Messages()
    if was == "" then
        place = #list + 1
    elseif list[place] ~= was then
        place = nil
        for i, line in ipairs(list) do
            place = place or (line == was and i or nil)
        end
    end
    if not place or new == was or place > MOST then
        return
    elseif new == "" then
        table.remove(list, place)
    else
        list[place] = new
    end
    record(row, "button", function()
        ns.Set(SAVED, table.concat(list, "\n"))
    end)
end

-- Lets every box go. What was typed is saved in the next frame.
local function letGo(view)
    for _, line in ipairs(view.lines) do
        if line.box:HasFocus() then
            line.box:ClearFocus()
        end
    end
end

local function addLine(row, view, place)
    local line, cancel = { was = "" }, false
    local box = API.Input(view.host, { maxLetters = LETTERS, hint = "A new message" })
    line.box = box
    box:SetHeight(BOX)
    local top = -HEAD - (place - 1) * LINE
    box:SetPoint("TOPLEFT", view.host, "TOPLEFT", PAD, top)
    box:SetPoint("TOPRIGHT", view.host, "TOPRIGHT", -PAD - 26, top)
    box:HookScript("OnEditFocusGained", function()
        cancel = false
    end)
    box:SetScript("OnEscapePressed", function()
        cancel = true
        box:SetText(line.was)
        box:ClearFocus()
    end)
    box:HookScript("OnEditFocusLost", function()
        local was, new, before = line.was, Thanks.Clean(box:GetText()), resets
        if cancel then
            return
        end
        -- The box can lose the focus while DaylightUI draws the page, and saving draws it again.
        C_Timer.After(
            0,
            helper.Guard(function()
                if before == resets then
                    change(row, place, was, new)
                end
            end)
        )
    end)
    view.follow(box)
    line.remove = API.IconButton(
        view.host,
        "ui-close.png",
        "Remove",
        helper.Guard(function()
            letGo(view)
            change(row, place, line.was, "")
        end),
        16,
        "Takes this message out of the list."
    )
    line.remove:SetPoint("LEFT", box, "RIGHT", 8, 0)
    view.follow(line.remove, true)
    view.lines[place] = line
    return line
end

-- The light and the tooltip of the row. Gives follow(frame, quiet), which keeps the light while the mouse is on a part
-- that takes the mouse itself. quiet = that part has a tooltip of its own.
local function addFeel(host)
    local light = host:CreateTexture(nil, "BACKGROUND")
    light:SetAllPoints(host)
    light:SetColorTexture(1, 1, 1, 0.03)
    light:Hide()
    local function hideTooltip()
        if GameTooltip:IsOwned(host) then
            GameTooltip:Hide()
        end
    end
    local function follow(frame, quiet)
        frame:HookScript(
            "OnEnter",
            helper.Guard(function()
                API.Light(light, true)
                if quiet then
                    hideTooltip()
                    return
                end
                local title, text = API.Colors().TITLE, API.Colors().TEXT
                GameTooltip:SetOwner(host, "ANCHOR_RIGHT")
                GameTooltip:SetText(TITLE, title[1], title[2], title[3])
                GameTooltip:AddLine(DESC, text[1], text[2], text[3], true)
                GameTooltip:Show()
            end)
        )
        frame:HookScript(
            "OnLeave",
            helper.Guard(function()
                if not host:IsMouseOver() then
                    API.Light(light, false)
                    hideTooltip()
                end
            end)
        )
    end
    host:EnableMouse(true)
    follow(host)
    host:SetScript("OnHide", function() -- the page was left under the mouse
        API.Light(light, false, true)
        hideTooltip()
    end)
    return follow
end

local function build(row)
    local host = CreateFrame("Frame", nil, row)
    host:SetAllPoints(row)
    local view = { host = host, lines = {}, follow = addFeel(host) }
    view.title = API.Text(host, "body", "LEFT")
    view.title:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -10)
    view.title:SetText(TITLE)
    view.title:SetTextColor(unpack(API.Colors().TEXT))
    view.arrow = API.IconButton(
        host,
        "ui-reset.png",
        "Reset",
        helper.Guard(function()
            letGo(view)
            record(row, "reset", helper.Reset)
        end),
        16,
        "Puts our messages back. Yours go."
    )
    view.arrow:SetPoint("LEFT", view.title, "RIGHT", 10, 0)
    view.follow(view.arrow, true)
    views[row] = view
end

-- Each message and, while there is room, the empty box.
local function shown()
    return math.min(MOST, #Thanks.Messages() + 1)
end

local function fill(row)
    local view, list = views[row], Thanks.Messages()
    if not view then
        return
    end
    local on = ns.Get(helper.id) == true and ns.Get("thanksWhisper") == true -- a search shows the row all the same
    for i = 1, math.max(shown(), #view.lines) do
        local line, there = view.lines[i] or addLine(row, view, i), i <= shown()
        line.box:SetShown(there)
        line.box:EnableMouse(on)
        line.remove:SetShown(there and list[i] ~= nil)
        line.remove:SetEnabled(on)
        if not line.box:HasFocus() then
            line.was = list[i] or ""
            line.box:SetText(line.was)
        end
    end
    view.arrow:SetShown(on and isChanged())
end

-- What a way cannot do, in a line below its switch, while the switch is on.
local function whyRow(way, key, more)
    return ns.TextRow(function()
        if ns.Get(key) ~= true then
            return nil
        end
        return Thanks.Why(way) or more and more() or nil
    end)
end

local function without(key)
    return function(get)
        return get(key) ~= true
    end
end

local emotes, order = {}, {}
for i, emote in ipairs(Thanks.EMOTES) do
    emotes[emote[1]], order[i] = emote[2], emote[1]
end

local function add(row)
    rows[#rows + 1] = row
end

add({
    type = "text",
    label = function()
        local words = "The game may name a stranger only while you see their nameplate. "
        if type(GetCVarBool) == "function" then
            words = words
                .. (
                    GetCVarBool("nameplateShowFriendlyPlayers") and "Friendly nameplates are on."
                    or "Friendly nameplates are off: turn them on in the game's options, under Nameplates."
                )
        end
        local n = Thanks.Unnamed()
        if n > 0 then
            words = words .. " It did not say who gave you " .. (n == 1 and "1 buff" or n .. " buffs") .. " so far."
        end
        return words
    end,
})
add({
    type = "toggle",
    key = "thanksEmote",
    label = "Emote when I click the card",
    desc = "One click on the card does the emote for who buffed you. People nearby see it.",
    search = "thank wave bow buff card",
})
add({
    type = "dropdown",
    key = "thanksEmoteKind",
    label = "Emote",
    desc = "What your character does.",
    search = "thank wave bow hug cheer salute",
    values = emotes,
    order = order,
    disabled = without("thanksEmote"),
})
add(whyRow("emote", "thanksEmote"))
add({
    type = "toggle",
    key = "thanksWhisper",
    label = "Whisper by itself",
    desc = "Whispers one of your messages to who buffed you, one to three seconds later. Not while you are away.",
    search = "thank message automatic buff",
})
add({
    type = "custom",
    key = "row:thanksMessages", -- for the jump from a search. Not the setting's name: DaylightUI would take it for that
    label = TITLE,
    search = "thank whisper messages list words name buff",
    changed = isChanged, -- for the line about changed settings (Page.lua)
    disabled = without("thanksWhisper"),
    build = helper.Guard(build),
    update = helper.Guard(fill),
    height = function()
        return HEAD + shown() * LINE + 6
    end,
})
add(whyRow("whisper", "thanksWhisper", function()
    return #Thanks.Messages() == 0 and "The list is empty, so nothing is whispered." or nil
end))
add({
    type = "toggle",
    key = "thanksBuff",
    label = "Button to buff them back",
    desc = "An icon on the card casts your class's buff on them when you click it. It shows only when you know the "
        .. "buff and they do not have it. Your target stays as it is.",
    search = "buff back fortitude intellect mark blessing card",
})
add(whyRow("buff", "thanksBuff", function()
    return not Thanks.Back.HasOne()
            and "Your class has no buff for this button. Mages, priests, druids and paladins have one."
        or nil
end))
add({
    type = "dropdown",
    key = "thanksWho",
    label = "Show it for",
    desc = "Strangers are players who are not in your group.",
    search = "thank strangers group party",
    values = { everyone = "Everyone", strangers = "Only strangers" },
    order = { "everyone", "strangers" },
})
add({
    type = "button",
    label = "Show an example",
    desc = "Shows the card with your own face for a few seconds. It sends nothing. To move the card, type /dui unlock.",
    search = "thank card test preview move",
    func = helper.Guard(function()
        Thanks.Card.Sample()
    end),
})
add({
    type = "text",
    label = "The limits: each person gets one card and one thank-you in ten minutes. At most three whispers and emotes "
        .. "together go out in a minute. Nothing comes in a fight, a raid, a dungeon or a battleground, nor for a "
        .. "buff shorter than a minute. If the game refuses one of the three ways, a line below its switch says why.",
})
