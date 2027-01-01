-- An Info Bar item (docs/plan/PLAN.md): what guild members and friends did, and how much of it is new. The work is done
-- in InfoBar/Activity/: this file puts it on the bar, in the tooltip and on the page.
--
-- Nothing is read, heard or sent while the item is on no bar that is shown. Nothing is sent before "share" is on.
local _, ns = ...
if not ns.me then
    return
end

local IB, API, Kit = ns.InfoBar, ns.API, ns.PageKit
local A = IB.Activity

local IN_TIP = 12
local PAD = 14 -- as in the page's own rows

local running = false

A.OnChange(function()
    if running then
        IB.Refresh("activity")
        A.Safely(A.Window.Refresh)
    end
end)
A.OnNew(function(entry)
    if running then
        A.Safely(A.Card.Hear, entry)
    end
end)

local function personMenu(frame)
    local keys, words = {}, {}
    for i, one in ipairs(A.People()) do
        if i > 20 then
            break
        end
        keys[i], words[one.who] = one.who, A.Name(one.who)
    end
    if not keys[1] then
        return
    end
    IB.Tip.Hide(frame) -- it would lie over the menu
    API.Menu(frame, keys, words, nil, function(who)
        A.PersonMenu(frame, who, true)
    end, 200)
end

-- ---------------------------------------------------------------------------------------------
-- The page
-- ---------------------------------------------------------------------------------------------

local function toggle(key, label, desc, default, needs)
    return {
        type = "toggle",
        key = key,
        label = label,
        desc = desc,
        default = default,
        disabled = needs and function(get)
            return not get(needs)
        end or nil,
    }
end

-- What the box starts with; the player changes it for one card on the card itself.
local gratsViews = setmetatable({}, { __mode = "k" }) -- the page's box, and that of the search results
local gratsRow = Kit.Row(
    "Text for grats",
    "grats congratulations message text card",
    function(view, host)
        local box = API.Input(host, { maxLetters = 200 })
        box:SetWidth(230)
        box:SetPoint("RIGHT", host, "RIGHT", -PAD, 0)
        Kit.Label(host, "Text for grats", box, 26) -- 26: the arrow
        function view.PlaceArrow(arrow)
            arrow:SetPoint("RIGHT", box, "LEFT", -10, 0)
        end
        view.Follow(box)
        view.box, gratsViews[view] = box, true
        box:SetScript("OnEscapePressed", function()
            view.cancel = true
            box:ClearFocus()
        end)
        box:HookScript("OnEditFocusLost", function()
            local text = not view.cancel and A.Card.Tidy(box:GetText())
            view.cancel = nil
            if text then
                Kit.Record(function()
                    IB.ItemSet("activity", "gratsText", text)
                end)
            end
            C_Timer.After(0, Kit.Refresh)
        end)
        function view.Draw()
            local usable = IB.ItemGet("activity", "card") == true
            box:EnableMouse(usable) -- the page dims the row
            if not box:HasFocus() then
                box:SetText(IB.ItemGet("activity", "gratsText"))
            end
            view.Arrow(usable)
            return 40
        end
    end,
    nil,
    {
        light = true,
        desc = "What the card says at first. Enter saves it.",
        changed = function()
            return IB.ItemGet("activity", "gratsText") ~= A.Card.DEFAULT
        end,
        reset = function()
            for view in pairs(gratsViews) do
                if view.box:HasFocus() then -- else the words in it would be saved again when it loses the focus
                    view.cancel = true
                    view.box:ClearFocus()
                end
            end
            IB.ItemSet("activity", "gratsText", A.Card.DEFAULT)
        end,
    }
)
function gratsRow.disabled(get)
    return not get("card")
end

local mutedRow = {
    label = "Muted people",
    search = "mute unmute ignore people hidden",
    make = function(_, host)
        local text = Kit.Text(host, "small", "LABEL")
        text:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -10)
        text:SetWordWrap(true)
        local button = API.Button(host, "Unmute", 24)
        button:SetSize(90, 24)
        button:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, -6)
        button:SetScript("OnClick", function(self)
            local keys, words = A.Muted(), {}
            for _, who in ipairs(keys) do
                words[who] = A.Name(who)
            end
            if keys[1] then
                API.Menu(self, keys, words, nil, function(who)
                    A.Unmute(who)
                    Kit.Refresh()
                end, 200)
            end
        end)
        return function(width)
            local names = A.Muted()
            for i, who in ipairs(names) do
                names[i] = A.Name(who)
            end
            button:SetShown(names[1] ~= nil)
            text:SetWidth(width - 2 * PAD - 100)
            text:SetText(
                names[1] and "Muted: " .. table.concat(names, ", ")
                    or "Nobody is muted. A right-click on a person mutes them."
            )
            return math.max(36, math.ceil(text:GetStringHeight()) + 20)
        end
    end,
}

local function custom(row)
    return Kit.Row(row.label, row.search, function(view, host)
        local draw = row.make(view, host)
        view.Draw = view.Draw or draw
    end)
end

local function options()
    return {
        toggle("friends", "Friends too", "Level-ups of friends, also of those outside your guild.", true),
        toggle("hear", "What members share", "Shows what guild members send with Lustre: loot and more.", true),
        toggle("tipList", "Tooltip: the last entries", nil, true),
        toggle("chat", "A line in the chat", "Only you see it.", false),
        toggle(
            "card",
            "A card to say grats",
            "A small card shows what somebody just did. It waits until a fight is over. Move it in unlock mode.",
            false
        ),
        {
            type = "dropdown",
            key = "gratsTo",
            label = "Grats for guild members",
            desc = "Friends outside your guild always get a whisper. Nothing is sent until you click.",
            values = { guild = "In the guild chat", whisper = "As a whisper" },
            default = "guild",
            disabled = function(get)
                return not get("card")
            end,
        },
        gratsRow,
        { type = "text", label = "{name} stands for the person's name. You can change the text on each card." },
        toggle(
            "share",
            "Share what you do",
            "Tells the members of your guild who use Lustre what you do, as picked below. Off: nothing is sent.",
            false
        ),
        {
            type = "text",
            label = "Sent in a hidden message to your whole guild, never to anyone else: the item's number and "
                .. "how many, the number of quests you finished that day, the dungeon, how many bosses, the last "
                .. "boss's name, and how many minutes ago. Everybody sees who sent it. "
                .. "What happens in a dungeon or raid is sent when you are out.",
        },
        toggle("shareLoot", "Share: rare loot", "Items of rare quality or better that you loot.", true, "share"),
        toggle("shareCraft", "Share: crafted items", "Items of rare quality or better that you make.", true, "share"),
        toggle("shareBosses", "Share: bosses", "One line for each visit to a dungeon or raid.", true, "share"),
        toggle("shareDungeons", "Share: cleared dungeons", nil, true, "share"),
        toggle("shareQuests", "Share: finished quests", "Only how many that day, never which.", true, "share"),
        custom(mutedRow),
    }
end

-- ---------------------------------------------------------------------------------------------
-- The item
-- ---------------------------------------------------------------------------------------------

IB.Register({
    id = "activity",
    name = "Activity",
    label = "Activity",
    icon = "activity",
    events = {
        "PLAYER_ENTERING_WORLD",
        "ADDON_RESTRICTION_STATE_CHANGED",
        "PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED",
        "PLAYER_GUILD_UPDATE",
        "GUILD_ROSTER_UPDATE",
        "GUILD_NEWS_UPDATE",
        "INITIAL_CLUBS_LOADED",
        "CLUB_MEMBERS_UPDATED",
        "CLUB_MEMBER_ADDED",
        "CLUB_MEMBER_REMOVED",
        "CLUB_MEMBER_UPDATED",
        "FRIENDLIST_UPDATE",
        "BN_FRIEND_INFO_CHANGED",
        "CHAT_MSG_GUILD_ACHIEVEMENT",
        "CHAT_MSG_ACHIEVEMENT",
        "CHAT_MSG_LOOT",
        "TRADE_SKILL_ITEM_CRAFTED_RESULT",
        "QUEST_TURNED_IN",
        "BOSS_KILL",
        "LFG_COMPLETION_REWARD",
        "SCENARIO_COMPLETED",
    },
    event = function(event, ...)
        if event == "PLAYER_REGEN_DISABLED" then
            A.Card.Fight()
        elseif not A.Sharing.Event(event, ...) then
            A.Sources.Event(event, ...)
            A.Card.Go()
        end
        return false -- what changes something draws the item itself
    end,
    start = function()
        running = true
        A.Sources.Start()
        A.Sharing.Start()
        C_Timer.After(0, function() -- once the item counts as live
            A.Safely(A.Card.Sample)
        end)
    end,
    stop = function()
        running = false
        A.Sources.Stop()
        A.Sharing.Stop()
        A.Card.Stop()
        A.Window.Hide()
    end,
    defaults = {
        friends = true,
        hear = true,
        tipList = true,
        chat = false,
        card = false,
        gratsTo = "guild",
        gratsText = A.Card.DEFAULT,
        share = false,
        shareLoot = true,
        shareCraft = true,
        shareBosses = true,
        shareDungeons = true,
        shareQuests = true,
    },
    options = options,
    cells = function()
        local n = A.New()
        return { { text = n > 99 and "99+" or tostring(n), dim = n == 0 } }
    end,
    tip = function(tip, get)
        local n = A.New()
        tip:Title("Activity", n > 0 and n .. " new" or nil)
        local feed = A.Feed()
        if get("tipList") then
            local rows, now = {}, time()
            for i, e in ipairs(feed) do
                rows[i] = i <= IN_TIP and { left = A.Line(e), right = A.Age(now - e.at), rightColor = "LABEL" } or e
            end
            tip:Head("Last")
            tip:List(rows, IN_TIP)
        end
        if not feed[1] then
            tip:Text("Nothing yet. Level-ups, new members and more show up here from now on.", "OFF")
        end
        local why = A.Sources.State()
        if why then
            tip:Text(why, "WARN")
        end
        if get("share") and A.Sharing.Waiting() > 0 and not ns.Share.CanSend("GUILD") then
            tip:Text("What you did in here is shared when the game lets messages through.", "OFF")
        end
        tip:Click("Click: open the list")
        if feed[1] then
            tip:Click("Right-click: whisper, invite or mute")
        end
    end,
    click = function(button, frame)
        if button == "RightButton" then
            personMenu(frame)
        else
            IB.Tip.Hide(frame)
            A.Window.Toggle()
        end
    end,
})
