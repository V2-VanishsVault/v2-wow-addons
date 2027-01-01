-- Optional probes: they need a battleground, a dungeon or another player. Everything else can be built without them.
local _, ns = ...

local Show, Call, Line = ns.Show, ns.Call, ns.Line

local started -- GetTime() of the newest start, for short times in the lines

local function at()
    return string.format("%.1f s", GetTime() - (started or GetTime()))
end

local function stopStep(label)
    return {
        label = label or "Stop",
        fn = function(p)
            ns.Stop(p)
        end,
    }
end

ns.Probe({
    id = "opt-card",
    group = "optional",
    title = "Tooltip cards in a dungeon or battleground",
    plan = "lustre-tooltips, probe 1",
    text = "In a dungeon or a battleground, with DaylightUI's tooltip style Rich. Press Start, and point at yourself, at "
        .. "someone in your group and at a stranger, once out of a fight and once in one.",
    steps = {
        {
            label = "Start",
            fn = function(p)
                if not p.running then
                    ns.Begin(p)
                    ns.WatchCards(p)
                end
            end,
        },
        stopStep(),
    },
    stop = ns.StopCards,
})

ns.Probe({
    id = "opt-mount",
    group = "optional",
    title = "The mount of another player",
    plan = "lustre-tooltips, probe 2",
    text = "Target a player who is riding, then press Look.",
    steps = {
        {
            label = "Look",
            combat = "out",
            fn = function(p)
                ns.Begin(p)
                if ns.Get("UnitExists", "target") ~= true then
                    Line(p, "You have no target.")
                    return
                end
                ns.LookForMount(p, "target")
            end,
        },
    },
})

ns.Probe({
    id = "opt-queue",
    group = "optional",
    title = "How long is a battleground open?",
    plan = "helpers-addon, probe 5",
    text = "Press Start, then join a queue for a battleground. When it opens, do not enter: let it run out. Then press "
        .. "Stop. If you can, do it with a second battleground too. It listens for an hour.",
    steps = {
        {
            label = "Start",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                started = GetTime()
                ns.Run(p, 3600)
                Line(p, "GetBattlefieldPortExpiration: %s", type(ns.Find("GetBattlefieldPortExpiration")))
                local last = {}
                ns.On(p, "UPDATE_BATTLEFIELD_STATUS", function(index)
                    if ns.IsSecret(index) or type(index) ~= "number" then
                        return
                    end
                    local _, status = Call("GetBattlefieldStatus", index)
                    local _, left = Call("GetBattlefieldPortExpiration", index)
                    local words = string.format("queue %d, %s", index, Show(status))
                    if last[index] ~= words then
                        last[index] = words
                        Line(p, "%s: %s, left: %s", at(), words, Show(left))
                    end
                end)
            end,
        },
        stopStep(),
    },
})

ns.Probe({
    id = "opt-trade",
    group = "optional",
    title = "What does a trade tell us?",
    plan = "helpers-addon, probe 6",
    text = "Press Start. Make one small trade with a friend, and cancel a second one. Then press Stop. Who it was, and "
        .. "what was traded, is not written down.",
    steps = {
        {
            label = "Start",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                started = GetTime()
                ns.Run(p)
                local done = ns.Find("ERR_TRADE_COMPLETE")
                Line(p, "ERR_TRADE_COMPLETE: %s", Show(done))
                for _, event in ipairs({ "TRADE_SHOW", "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED", "TRADE_REQUEST_CANCEL" }) do
                    ns.On(p, event, function(a, b)
                        -- Only numbers: another value of a trade could be a name.
                        Line(
                            p,
                            "%s: %s %s %s",
                            at(),
                            event,
                            type(a) == "number" and Show(a) or "",
                            type(b) == "number" and Show(b) or ""
                        )
                    end)
                end
                ns.On(p, "UI_INFO_MESSAGE", function(number, message)
                    local same = "other words"
                    if ns.IsSecret(message) then
                        same = "secret words"
                    elseif message ~= nil and message == done then
                        same = "the words of ERR_TRADE_COMPLETE"
                    end
                    Line(p, "%s: message number %s, %s", at(), Show(number), same)
                end)
            end,
        },
        stopStep(),
    },
})

ns.Probe({
    id = "opt-invite",
    group = "optional",
    title = "May an AddOn invite by itself?",
    plan = "helpers-addon, probe 7",
    text = "Ask a friend or guild member to help. Press Start, and let them whisper you the word inv. The probe invites "
        .. "that one person, once, and then stops. Who it was is not written down. Leave the group afterwards.",
    steps = {
        {
            label = "Start: invite the next one who whispers inv",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                ns.Run(p, 300)
                local _, can = Call("C_PartyInfo.CanInvite")
                Line(p, "May invite: %s", Show(can))
                ns.On(p, "CHAT_MSG_WHISPER", function(text, name, ...)
                    if ns.IsSecret(text) or ns.IsSecret(name) then
                        Line(
                            p,
                            "A whisper came. Words secret: %s, name secret: %s",
                            Show(ns.IsSecret(text)),
                            Show(ns.IsSecret(name))
                        )
                        return
                    elseif type(text) ~= "string" or strtrim(string.lower(text)) ~= "inv" then
                        return
                    end
                    local id = select(10, ...)
                    if not ns.IsSecret(id) and type(id) == "string" then
                        local _, friend = Call("C_FriendList.IsFriend", id)
                        local _, account = Call("C_BattleNet.GetGameAccountInfoByGUID", id)
                        local _, member = Call("IsGuildMember", id)
                        Line(
                            p,
                            "A friend: %s. A Battle.net friend: %s. IsGuildMember: %s",
                            Show(friend),
                            type(account) ~= "nil" and "yes" or "no",
                            Show(member)
                        )
                    else
                        Line(p, "The whisperer's id: %s", Show(id))
                    end
                    local _, inGuild = Call("C_GuildInfo.MemberExistsByName", name)
                    Line(p, "MemberExistsByName: %s", Show(inGuild))
                    local ok, err = Call("C_PartyInfo.InviteUnit", name)
                    Line(p, "InviteUnit, without a click: %s", ok and "called" or Show(err))
                    ns.Stop(p)
                end)
            end,
        },
        stopStep(),
    },
    question = "Did your friend get the invitation?",
    choices = { "Yes", "No" },
})
