-- The rows of "Thanks for a buff" on the options page (Thanks.lua). All but one are DaylightUI's. Our own says
-- how many messages there are and when they go out, and opens the window for them (ThanksEditor.lua). It behaves like
-- DaylightUI's rows (ADR-0196): a light and a tooltip under the mouse, the round arrow while the list is changed, and
-- one step in its Undo for each change.
local _, ns = ...

if not ns.Thanks then
    return
end

local API, Thanks = ns.API, ns.Thanks
local helper, rows = Thanks.helper, Thanks.helper.rows

local SAVED = "thanksMessages"
local PAD, HIGH = 14, 78
local TITLE = "Messages for the whisper"
local DESC = "These are the words for who buffed you. Only the whisper uses them. The emote and your own buff back "
    .. "send no words. The same message never goes out twice in a row."

local views = setmetatable({}, { __mode = "k" }) -- by row frame: nothing is written onto DaylightUI's
local listRow -- the row, once DaylightUI has made it: its Undo asks for it

local function isChanged()
    return ns.Get(SAVED) ~= helper.defaults[SAVED]
end

function helper.Reset()
    ns.Set(SAVED, helper.defaults[SAVED])
end

--- Runs fn, which saves the messages, as one step of DaylightUI's Undo. That is an internal of DaylightUI (ADR-0196):
--- without it, or after an error in it, fn runs all the same, and once. kind = "button" or "reset".
function Thanks.Record(kind, fn)
    local options, ran = ns.DUI.Options, false
    local undo = type(options) == "table" and options.Undo
    local function run()
        ran = true
        ns.Try(fn)
    end
    if type(undo) == "table" and type(undo.Run) == "function" and listRow and type(listRow.page) == "table" then
        ns.Try(undo.Run, listRow.page, listRow.item, kind, run)
    end
    if not ran then
        run()
    end
    ns.RefreshPage()
end

-- The light and the tooltip of the row. Gives follow(frame), which keeps the light while the mouse is on a part that
-- takes the mouse itself.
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
    local function follow(frame)
        frame:HookScript(
            "OnEnter",
            helper.Guard(function()
                API.Light(light, true)
                if frame ~= host then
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
    local view, follow = { host = host }, addFeel(host)
    view.title = API.Text(host, "body", "LEFT")
    view.title:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -14)
    view.title:SetText(TITLE)
    view.title:SetTextColor(unpack(API.Colors().TEXT))
    view.arrow = API.IconButton(
        host,
        "ui-reset.png",
        "Reset",
        helper.Guard(function()
            Thanks.Record("reset", helper.Reset)
        end),
        16,
        "Puts our messages back. Yours go."
    )
    view.arrow:SetPoint("LEFT", view.title, "RIGHT", 10, 0)
    follow(view.arrow)
    view.edit = API.Button(host, "Edit messages", 24)
    view.edit:SetSize(130, 24)
    view.edit:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, -9)
    view.edit:SetScript("OnClick", helper.Guard(Thanks.Editor.Open))
    follow(view.edit)
    view.words = API.Text(host, "small", "LEFT")
    view.words:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -40)
    view.words:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
    view.words:SetWordWrap(true)
    view.words:SetTextColor(unpack(API.Colors().LABEL))
    views[row], listRow = view, row
end

local function summary()
    local n = #Thanks.Messages()
    local words = (n == 1 and "1 message" or n .. " messages") .. (isChanged() and ", your own list. " or ". ")
    if ns.Get("thanksWhisper") ~= true then
        return words .. 'None goes out while "Whisper by itself" is off.'
    elseif n == 0 then
        return "There is no message in the list."
    end
    return words .. "One of them is whispered to each person who buffs you."
end

local function fill(row)
    local view = views[row]
    if view then
        local on = ns.Get(helper.id) == true -- a search shows the row all the same
        view.words:SetText(summary())
        view.edit:SetEnabled(on)
        view.arrow:SetShown(on and isChanged())
    end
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
    desc = "Whispers one of the messages below to who buffed you, one to three seconds later. Not while you are away.",
    search = "thank message automatic buff",
})
add({
    type = "custom",
    key = "row:thanksMessages", -- for the jump from a search. Not the setting's name: DaylightUI would take it for that
    label = TITLE,
    search = "thank whisper messages list words name buff edit funny",
    changed = isChanged, -- for the line about changed settings (Page.lua)
    build = helper.Guard(build),
    update = helper.Guard(fill),
    height = function()
        return HIGH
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
        .. "buff and they do not have it. Your target stays as it is. It sends no message.",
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
    type = "slider",
    key = "thanksSize",
    label = "Size of the card",
    desc = "A small card has two lines and shows the rest in a tooltip. From 95% on it has three.",
    search = "thank card size small large scale",
    min = 0.5,
    max = 1.25,
    step = 0.05,
    unit = "%",
})
add({
    type = "button",
    label = "Show an example",
    desc = "Shows the card with your own face, in this size, for a few seconds. It sends nothing. To move the card, "
        .. "type /dui unlock.",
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
