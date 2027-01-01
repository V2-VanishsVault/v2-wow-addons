-- The Info Bar's Activity item: a line in the chat and a small card for what somebody just did, both off until the
-- player turns them on. The card has a "Say grats" button. Nothing is ever said without the player's click on it: one
-- click is one message, the text can be changed before, and the button is gone after.
--
--   Card.Hear(entry)       one more entry
--   Card.Go()              shows the next, when the game lets us
--   Card.Sample()          in test mode and unlock mode, an example that sends nothing; gone again after
--   Card.Stop()            hides it and forgets what waits
--   Card.Text(who)         the player's own text for a person
local _, ns = ...
if not ns.me then
    return
end

local IB, API, me = ns.InfoBar, ns.API, ns.me
local A = IB.Activity
local Card = {}
A.Card = Card

local KEY = "activityCard"
local PLACE = { "TOP", UIParent, "TOP", 0, -170 }
local WIDE, TALL, PAD = 320, 84, 12
local STAYS, AFTER = 15, 2 -- seconds: a card, and what is left of it after the message
local MOST = 3 -- cards that wait
local FRESH = 600 -- older news is no reason to say grats
local LETTERS = 200 -- the game takes 255 bytes
local DEFAULT = "Grats, {name}!"
Card.DEFAULT = DEFAULT

local FOR = { level = true, achievement = true, loot = true, craft = true, boss = true }

local frame, now, timer -- now = the card shown: { entry, said, sample }
local waiting = {}

local function get(key)
    return IB.ItemGet("activity", key)
end

--- What a typed text may be: one line without codes, and not too long.
function Card.Tidy(text)
    return A.Clean(text, LETTERS, true)
end

function Card.Text(who)
    local first = string.match(A.Name(who), "^[^%s%-]+") or A.Name(who)
    local text = Card.Tidy(get("gratsText")) or DEFAULT
    return (string.gsub(text, "{name}", function()
        return first
    end))
end

-- The guild's members are told in the guild, unless the player wants whispers; friends always by a whisper.
local function channelOf(e)
    if IsInGuild() and not e.friend and get("gratsTo") == "guild" then
        return "GUILD"
    end
    return "WHISPER"
end

local function quiet()
    return InCombatLockdown() or A.Plain(C_ChatInfo.InChatMessagingLockdown()) ~= false
end

local function hide()
    if timer then
        timer:Cancel()
        timer = nil
    end
    now = nil
    if frame then
        frame.box:ClearFocus()
        frame:Hide()
    end
end

local function leaveIn(seconds)
    if timer then
        timer:Cancel()
    end
    timer = C_Timer.NewTimer(seconds, function()
        timer = nil
        if frame.box:HasFocus() or frame:IsMouseOver() then
            leaveIn(3) -- the player is busy with it
            return
        end
        hide()
        ns.Try(Card.Go)
    end)
end

local function say()
    if not now or now.said or now.sample then
        return
    end
    if A.Plain(C_ChatInfo.InChatMessagingLockdown()) ~= false then
        frame.where:SetText("The game takes no messages from AddOns here.")
        return
    end
    local text = Card.Tidy(frame.box:GetText())
    if not text then
        return
    end
    local e, channel = now.entry, channelOf(now.entry)
    now.said = true -- first: a second click finds nothing to do
    frame.button:Hide()
    frame.box:ClearFocus()
    frame.box:Hide()
    frame.where:SetText("")
    if channel == "GUILD" then
        C_ChatInfo.SendChatMessage(text, "GUILD")
    else
        C_ChatInfo.SendChatMessage(text, "WHISPER", nil, A.Name(e.who))
    end
    leaveIn(AFTER)
end

local function build()
    frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetSize(WIDE, TALL)
    frame:SetFrameStrata("MEDIUM")
    frame:SetPoint(PLACE[1], PLACE[2], PLACE[3], PLACE[4], PLACE[5])
    frame:EnableMouse(true)
    API.Skin(frame, { window = true })
    frame.text = API.Text(frame, "body", "LEFT")
    frame.text:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -PAD)
    frame.text:SetPoint("RIGHT", frame, "RIGHT", -34, 0)
    frame.text:SetWordWrap(false)
    API.Close(frame, function()
        hide()
        ns.Try(Card.Go)
    end, 16):SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -8)
    frame.button = API.Button(frame, "Say grats", 24)
    frame.button:SetSize(90, 24)
    if type(API.MainButton) == "function" then -- since 1.8
        ns.Try(API.MainButton, frame.button, true)
    end
    frame.button:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -34)
    frame.button:SetScript("OnClick", function()
        ns.Try(say)
    end)
    frame.box = API.Input(frame, { maxLetters = LETTERS })
    frame.box:SetAutoFocus(false) -- never takes the keys by itself
    frame.box:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -34)
    frame.box:SetPoint("RIGHT", frame.button, "LEFT", -8, 0)
    frame.box:SetHeight(24)
    frame.box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    frame.box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus() -- the button sends, nothing else
    end)
    frame.where = API.Text(frame, "tiny", "LEFT")
    frame.where:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD, 8)
    if
        me.RegisterMover(frame, KEY, "Activity card", PLACE, { page = "Lustre.infobar", setting = "infoBar.on" })
        ~= true
    then
        ns.Report("Lustre: DaylightUI did not take the mover of the Activity card")
    end
end

local function show(e, sample)
    if not frame then
        build()
    end
    now = { entry = e, sample = sample }
    frame.text:SetText(A.Line(e))
    frame.box:SetText(Card.Text(e.who))
    frame.box:Show()
    frame.button:Show()
    local c = API.Colors().LABEL
    frame.where:SetTextColor(c[1], c[2], c[3])
    frame.where:SetText(
        sample and "An example. It sends nothing."
            or channelOf(e) == "GUILD" and "Goes to the guild chat."
            or "Goes to " .. A.Name(e.who) .. " alone."
    )
    frame:Show()
    if not sample then
        leaveIn(STAYS)
    end
end

-- Only while the card could come by itself: the item is on a bar that shows, and the card is on.
local function available()
    return IB.IsLive("activity") and get("card") == true
end

--- Shows the example, or takes it away. A real card always goes first.
function Card.Sample()
    local there = available()
    if there and not frame then
        build() -- unlock mode makes its handles for the movers there are
    end
    local wanted = there and not InCombatLockdown() and me.IsPreviewing(KEY) == true
    if wanted and not now then
        show({ k = "level", who = "Anna", v = 20, at = time() }, true)
    elseif not wanted and now and now.sample then
        hide()
        Card.Go()
    end
end

function Card.Go()
    if now and not now.sample or quiet() then
        return
    end
    while waiting[1] do
        local e = table.remove(waiting, 1)
        if get("card") and time() - e.at < FRESH and not A.Shelf().muted[e.who] then
            show(e)
            return
        end
    end
    Card.Sample()
end

function Card.Hear(e)
    if get("chat") and e.k ~= "quests" then
        ns.Say(A.Line(e) .. ".")
    end
    if get("card") and FOR[e.k] and not e.away and time() - e.at < FRESH then
        waiting[#waiting + 1] = e
        if #waiting > MOST then
            table.remove(waiting, 1)
        end
        Card.Go()
    end
end

--- A fight starts: the card goes, and comes back after it.
function Card.Fight()
    if now then
        local e = not (now.said or now.sample) and now.entry
        hide()
        if e then
            table.insert(waiting, 1, e)
        end
    end
end

function Card.Stop()
    waiting = {}
    hide()
end

function Card.IsShown()
    return now ~= nil
end

if type(me.RegisterTestPart) == "function" then
    me.RegisterTestPart(KEY, "Activity card", available)
end
if type(me.IsPreviewing) == "function" then
    local function sample()
        ns.Try(Card.Sample)
    end
    me.On("TestModeChanged", sample)
    me.On("UnlockChanged", sample)
    ns.OnSetting("infoBar.items.activity.card", sample)
    -- A checkbox of the test box. An internal: without it the example goes when test mode ends.
    if type(ns.DUI.On) == "function" then
        ns.Try(ns.DUI.On, "TestPartChanged", sample)
    end
else
    Card.Sample = function() end
end
