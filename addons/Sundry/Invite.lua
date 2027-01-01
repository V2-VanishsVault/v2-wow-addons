-- Invite by whisper (docs/plan/helpers-addon.md): who whispers you one of your words is invited to your group.
-- Whispers through Battle.net are not read: they name an account and not a character.
-- Where the game hides whispers (dungeons, raids, PvP matches) text, name and guid are secret: then we do nothing.
local _, ns = ...

if not ns.me then
    return
end

local API = ns.API

local LETTERS = 100 -- the most the box takes
local REST = 10 -- seconds: nobody is invited twice in them,
local AT_ONCE = 5 -- and no more people than this
local PAD = 14 -- as DaylightUI's rows

local helper = ns.Helper("invite", {
    name = "Invite by whisper",
    page = "players",
    search = "inv group party guild friend auto",
    line = "Invites someone to your group when they whisper you one of these words.",
    defaults = {
        inviteWords = "inv invite",
        inviteWho = "known", -- "known" = friends and guild, or "everyone"
    },
})

-- Who was invited in the last seconds, oldest first: { guid, at }.
local recent = {}

-- An answer of the game's we may read, and it is yes.
local function yes(answer)
    return not issecretvalue(answer) and answer ~= nil and answer ~= false
end

-- Is the whisper one of the words, and nothing else? AddOns can make only the letters A to Z small.
local function isWord(text)
    text = string.lower(strtrim(text))
    for word in string.gmatch(string.lower(ns.Get("inviteWords")), "[^%s,]+") do
        if word == text then
            return true
        end
    end
    return false
end

-- IsGuildMember is not in the game's documents, but Blizzard's own code asks it by guid. The documented one asks by
-- name, and only the game can show which form of the name it knows: both are asked.
local function inGuild(guid, name)
    return type(IsGuildMember) == "function" and yes(IsGuildMember(guid))
        or yes(C_GuildInfo.MemberExistsByName(name))
        or yes(C_GuildInfo.MemberExistsByName(Ambiguate(name, "none")))
end

local function isKnown(guid, name)
    return yes(C_FriendList.IsFriend(guid)) or yes(C_BattleNet.GetGameAccountInfoByGUID(guid)) or inGuild(guid, name)
end

-- Room in our own group, and we may invite. A full party stays a party: we never make a raid of it.
local function mayInvite(guid)
    local home = LE_PARTY_CATEGORY_HOME
    return yes(C_PartyInfo.CanInvite())
        and not yes(C_PartyInfo.IsPartyFull(home))
        and not yes(C_PartyInfo.IsGUIDInGroup(guid, home))
end

-- False while this person, or enough others, were invited a moment ago.
local function rested(guid, now)
    while recent[1] and now - recent[1].at >= REST do
        table.remove(recent, 1)
    end
    for _, one in ipairs(recent) do
        if one.guid == guid then
            return false
        end
    end
    return #recent < AT_ONCE
end

local function onWhisper(text, name, ...)
    local flag, guid, me = select(4, ...), select(10, ...), UnitGUID("player")
    if not (ns.IsText(text) and ns.IsText(name) and ns.IsText(guid)) or not isWord(text) then
        return
    elseif flag == "GM" or flag == "DEV" or (ns.IsText(me) and guid == me) then
        return
    end
    local now = GetTime()
    if (ns.Get("inviteWho") == "everyone" or isKnown(guid, name)) and mayInvite(guid) and rested(guid, now) then
        recent[#recent + 1] = { guid = guid, at = now }
        C_PartyInfo.InviteUnit(name)
    end
end

function helper.Missing()
    return type(C_PartyInfo) ~= "table" or type(C_PartyInfo.InviteUnit) ~= "function"
end

function helper.Start()
    helper.On("CHAT_MSG_WHISPER", onWhisper)
end

function helper.Stop()
    recent = {}
end

-- The row for the words, with what DaylightUI's own rows have: a light and a tooltip under the mouse, a round arrow
-- while the words are not the first ones, and one step in its Undo for each change.
-- The words are saved with Enter or a click elsewhere; Escape leaves the old ones. Saved in the next frame: the box can
-- lose the focus while DaylightUI draws the page, and saving draws it again.
local WORDS, WORDS_DESC = "Words", "Whoever whispers you just one of these words is invited. Put a space between them."
local ARROW, ARROW_GAP = 16, 10
local views = setmetatable({}, { __mode = "k" }) -- by row frame: nothing is written onto DaylightUI's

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
end

local function isChanged()
    return ns.Get("inviteWords") ~= helper.defaults.inviteWords
end

function helper.Reset()
    ns.Set("inviteWords", helper.defaults.inviteWords)
end

local save = helper.Guard(function(row, words)
    record(row, "button", function()
        ns.Set("inviteWords", strtrim(words))
    end)
    ns.RefreshPage()
end)

local function showTooltip(host)
    local title, text = API.Colors().TITLE, API.Colors().TEXT
    GameTooltip:SetOwner(host, "ANCHOR_RIGHT")
    GameTooltip:SetText(WORDS, title[1], title[2], title[3])
    GameTooltip:AddLine(WORDS_DESC, text[1], text[2], text[3], true)
    GameTooltip:Show()
end

-- The light and the tooltip. Gives follow(frame, quiet), which keeps the light while the mouse is on a part that takes
-- the mouse itself. quiet = that part has a tooltip of its own.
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
    local leave = helper.Guard(function()
        if not host:IsMouseOver() then
            API.Light(light, false)
            hideTooltip()
        end
    end)
    local function follow(frame, quiet)
        frame:HookScript(
            "OnEnter",
            helper.Guard(function()
                API.Light(light, true)
                if quiet then
                    hideTooltip()
                else
                    showTooltip(host)
                end
            end)
        )
        frame:HookScript("OnLeave", leave)
    end
    host:EnableMouse(true)
    follow(host)
    host:SetScript("OnHide", function() -- the page was left under the mouse
        API.Light(light, false, true)
        hideTooltip()
    end)
    return follow
end

-- The round arrow. Gives show(on).
local function addArrow(host, box, follow, reset)
    local arrow, shown
    local function fade(alpha)
        arrow:SetAlpha(alpha)
    end
    local function spin(angle)
        arrow.icon:SetRotation(angle)
    end
    arrow = API.IconButton(
        host,
        "ui-reset.png",
        "Reset",
        helper.Guard(function()
            if type(arrow.icon) == "table" and API.MotionOn() then
                ns.me.Tween(arrow.icon, 0, math.pi, "FAST", spin, function()
                    spin(0)
                end)
            end
            reset()
        end),
        ARROW,
        "Back to how it was at first."
    )
    arrow:SetPoint("RIGHT", box, "LEFT", -ARROW_GAP, 0)
    arrow:Hide()
    follow(arrow, true)
    return function(on)
        if on == (shown == true) then
            return
        end
        shown = on
        arrow:SetEnabled(on)
        if on then
            arrow:Show()
        end
        local to = on and 1 or 0
        ns.me.Tween(arrow, arrow:IsVisible() and 1 - to or to, to, "FAST", fade, function()
            arrow:SetShown(shown)
        end)
    end
end

local function buildBox(row)
    local host = CreateFrame("Frame", nil, row)
    host:SetAllPoints(row)
    local follow = addFeel(host)
    local label, cancel, resets = API.Text(host, "body", "LEFT"), false, 0
    label:SetTextColor(unpack(API.Colors().TEXT))
    label:SetText("Words, with a space between them")
    local box = API.Input(host, { maxLetters = LETTERS })
    box:SetWidth(230)
    box:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
    label:SetPoint("LEFT", host, "LEFT", PAD, 0)
    label:SetPoint("RIGHT", box, "LEFT", -PAD - ARROW - ARROW_GAP, 0) -- cut there: it never runs under the arrow
    label:SetWordWrap(false)
    follow(box)
    box:HookScript("OnEditFocusGained", function()
        cancel = false
    end)
    box:SetScript("OnEscapePressed", function()
        cancel = true
        box:ClearFocus()
    end)
    box:HookScript("OnEditFocusLost", function()
        local words, before = cancel and ns.Get("inviteWords") or box:GetText(), resets
        C_Timer.After(0, function()
            if before == resets then -- else the arrow was clicked meanwhile, and its words stay
                save(row, words)
            end
        end)
    end)
    local showArrow = addArrow(host, box, follow, function()
        resets = resets + 1
        record(row, "reset", helper.Reset)
        cancel = true
        box:ClearFocus()
        box:SetText(ns.Get("inviteWords"))
        ns.RefreshPage()
    end)
    views[row] = { box = box, showArrow = showArrow }
end

local function fillBox(row)
    local view = views[row]
    if not view then
        return
    end
    local on = ns.Get(helper.id) == true -- a search shows the row also while the helper is off
    view.box:EnableMouse(on) -- off: no click gets into it
    if not view.box:HasFocus() then
        view.box:SetText(ns.Get("inviteWords"))
    end
    view.showArrow(on and isChanged())
end

helper.rows[1] = {
    type = "custom",
    key = "row:inviteWords", -- for the jump from a search. Not the setting's name: DaylightUI would take it for that
    label = WORDS,
    search = "invite whisper words inv group party",
    changed = isChanged, -- for the line about changed settings (Page.lua)
    build = helper.Guard(buildBox),
    update = helper.Guard(fillBox),
    height = function()
        return 40
    end,
}
helper.rows[2] = ns.TextRow(function()
    return not string.find(ns.Get("inviteWords"), "[^%s,]") and "The box is empty, so nobody is invited." or nil
end)
helper.rows[3] = {
    type = "dropdown",
    key = "inviteWho",
    label = "Who is invited",
    desc = "Friends are those on this character's list and your Battle.net friends. "
        .. "Everyone means strangers too, if they whisper the word.",
    search = "invite whisper guild strangers",
    values = { known = "Friends and guild", everyone = "Everyone" },
    order = { "known", "everyone" },
}
helper.rows[4] = {
    type = "text",
    label = "The whisper must be just the word. It does not work in dungeons, raids and battlegrounds, where the game "
        .. "hides whispers, and not with Battle.net whispers. A full group stays as it is.",
}
