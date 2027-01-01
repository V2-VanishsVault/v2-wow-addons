-- Invite by whisper.
local Boot = dofile("tests/Sundry/boot.lua")

local NAME, GUID = "Friend-TestRealm", "Player-1-0000000A"

-- world: friends, battlenet and guild are sets of guids (guild also of names); may = false, full = true, inside = a set
-- of guids in our group. game.invited = the names, in order; game.at = the clock.
local function start(opts)
    opts = opts or {}
    opts.saved = opts.saved or { invite = true }
    local who = opts.who or {}
    opts.install = function(game)
        local env = game.session.env
        game.invited, game.at, game.who = {}, 1000, who
        local function has(set, key)
            assert(not env.issecretvalue(key), "secret argument")
            return (who[set] or {})[key] == true
        end
        env.GetTime = function()
            return game.at
        end
        env.LE_PARTY_CATEGORY_HOME = 1
        env.Ambiguate = function(name)
            return (string.gsub(name, "%-TestRealm$", ""))
        end
        env.C_FriendList = {
            IsFriend = function(guid)
                return has("friends", guid)
            end,
        }
        env.C_BattleNet = {
            GetGameAccountInfoByGUID = function(guid)
                return has("battlenet", guid) and {} or nil
            end,
        }
        env.C_GuildInfo = {
            MemberExistsByName = function(name)
                return has("guild", name)
            end,
        }
        if opts.guildCall then
            env.IsGuildMember = function(guid)
                return has("guild", guid)
            end
        end
        env.C_PartyInfo = {
            CanInvite = function()
                return who.may ~= false
            end,
            IsPartyFull = function(category)
                assert(category == 1)
                return who.full == true
            end,
            IsGUIDInGroup = function(guid)
                return has("inside", guid)
            end,
            InviteUnit = function(name)
                assert(not env.issecretvalue(name), "secret argument")
                table.insert(game.invited, name)
            end,
        }
        if opts.noCall then
            env.C_PartyInfo.InviteUnit = nil
        end
    end
    local game = Boot.start(Harness, opts)
    function game.whisper(text, name, guid, flag)
        name, guid = name or NAME, guid or GUID
        game.session:fire("CHAT_MSG_WHISPER", text, name, "", "", name, flag or "", 0, 0, "", 0, 7, guid, 0)
        return #game.invited
    end
    return game
end

local EVERYONE = { invite = true, inviteWho = "everyone" }

describe("a whisper with one of the words", function()
    it("invites a friend, by the name the game gave", function()
        local game = start({ who = { friends = { [GUID] = true } } })
        game.whisper("inv")
        assert.are.same({ NAME }, game.invited)
        assert.equals(0, #game.session:errors())
    end)

    it("counts in capital letters and with spaces around it, never inside a sentence", function()
        for text, invited in pairs({
            [" INV "] = 1,
            Invite = 1,
            ["invite me please"] = 0,
            ["inv invite"] = 0,
            invited = 0,
            ["."] = 0,
            [" "] = 0,
        }) do
            assert.equals(invited, start({ saved = EVERYONE }).whisper(text), text)
        end
    end)

    it("takes the player's own words, and none from an empty box", function()
        local game = start({ saved = { invite = true, inviteWho = "everyone", inviteWords = "Raid, 123 [x]" } })
        assert.equals(0, game.whisper("inv"))
        assert.equals(1, game.whisper("raid"))
        assert.equals(2, game.whisper("123", "B", "b"))
        assert.equals(3, game.whisper("[X]", "C", "c"))
        game.set("inviteWords", " ")
        assert.equals(3, game.whisper("", "D", "d"))
        assert.equals(3, game.whisper(" ", "D", "d"))
    end)

    it("works in a fight", function()
        local game = start({ saved = EVERYONE })
        game.session:setCombat(true)
        assert.equals(1, game.whisper("inv"))
    end)
end)

describe("who is invited", function()
    it("is friends, Battle.net friends and the guild, and no stranger", function()
        assert.equals(0, start().whisper("inv"))
        assert.equals(1, start({ who = { battlenet = { [GUID] = true } } }).whisper("inv"))
        assert.equals(1, start({ who = { guild = { [GUID] = true } }, guildCall = true }).whisper("inv"))
        assert.equals(1, start({ who = { guild = { [NAME] = true } } }).whisper("inv"))
        assert.equals(1, start({ who = { guild = { Friend = true } } }).whisper("inv"))
        assert.equals(0, start({ who = { guild = { Friend = true } } }).whisper("inv", "Friend-Elsewhere"))
    end)

    it("is everyone when the player says so", function()
        local game = start()
        assert.equals(0, game.whisper("inv"))
        game.set("inviteWho", "everyone")
        assert.equals(1, game.whisper("inv"))
    end)

    it("is never a game master, yourself or someone in the group", function()
        local game = start({ saved = EVERYONE, who = { inside = { In = true } } })
        game.whisper("inv", nil, nil, "GM")
        game.whisper("inv", nil, nil, "DEV")
        game.whisper("inv", "Tester", "Player-1-00000001")
        game.whisper("inv", "In", "In")
        assert.are.same({}, game.invited)
    end)

    it("is nobody when the group is full or we may not invite", function()
        assert.equals(0, start({ saved = EVERYONE, who = { full = true } }).whisper("inv"))
        assert.equals(0, start({ saved = EVERYONE, who = { may = false } }).whisper("inv"))
    end)
end)

describe("the limits", function()
    it("are one invite in ten seconds for one person", function()
        local game = start({ saved = EVERYONE })
        game.whisper("inv")
        game.at = 1009
        assert.equals(1, game.whisper("inv"))
        game.at = 1010
        assert.equals(2, game.whisper("inv"))
    end)

    it("are five people in ten seconds", function()
        local game = start({ saved = EVERYONE })
        for i = 1, 7 do
            game.at = 1000 + i
            game.whisper("inv", "P" .. i, "p" .. i)
        end
        assert.equals(5, #game.invited)
        game.at = 1011 -- the first one's ten seconds are over
        assert.equals(6, game.whisper("inv", "P6", "p6"))
        assert.equals(6, game.whisper("inv", "P7", "p7"))
    end)

    it("do not count somebody who was not invited", function()
        local game = start({ saved = EVERYONE, who = { full = true } })
        game.whisper("inv")
        game.who.full = false
        assert.equals(1, game.whisper("inv"))
    end)
end)

describe("what the game hides", function()
    it("does nothing and makes no error", function()
        local S = Harness.secret
        local game = start({ saved = EVERYONE })
        game.whisper(S("inv"))
        game.whisper("inv", S(NAME))
        game.whisper("inv", NAME, S(GUID))
        assert.are.same({}, game.invited)
        assert.equals(0, #game.session:errors())
    end)
end)

describe("the card of invite by whisper", function()
    -- Builds the row with the words, as DaylightUI does, and gives its box.
    local function open(game)
        local env, item = game.session.env, nil
        for _, one in ipairs(game.card("Invite by whisper").items) do
            item = one.type == "custom" and one or item
        end
        local row = env.CreateFrame("Frame", nil, env.UIParent)
        item.build(row)
        item.update(row)
        assert.equals(40, item.height(row))
        return game.dui.fake.inputs[1], function()
            item.update(row)
        end, row, item
    end

    it("hears nothing while the switch is off", function()
        local game = start({ saved = {} })
        assert.equals("invite", game.card("Invite by whisper").switch)
        assert.equals(0, game.listeners("CHAT_MSG_WHISPER"))
        game.set("invite", true)
        assert.equals(1, game.listeners("CHAT_MSG_WHISPER"))
        game.set("invite", false)
        assert.equals(0, game.listeners("CHAT_MSG_WHISPER"))
    end)

    it("saves the words when the box loses the focus, and not after Escape", function()
        local game = start()
        local box, update = open(game)
        assert.equals("inv invite", box:GetText())
        box:SetFocus()
        game.session:type(box, " group ")
        update() -- a page drawn meanwhile leaves the typing alone
        assert.equals(" group ", box:GetText())
        box:ClearFocus()
        assert.equals("inv invite", game.ns.Get("inviteWords"))
        game.session:flush()
        assert.equals("group", game.ns.Get("inviteWords"))
        box:SetFocus()
        game.session:type(box, "other")
        game.session:script(box, "OnEscapePressed")
        game.session:flush()
        update()
        assert.equals("group", game.ns.Get("inviteWords"))
        assert.equals("group", box:GetText())
        assert.equals(0, #game.session:errors())
    end)

    -- The same, with the options window open at the page: DaylightUI gives a row its page and item.
    local function openPage(game)
        local page = game.dui.fake.openPage("Sundry.players")
        local create, made = game.session.env.CreateFrame, {}
        game.session.env.CreateFrame = function(...)
            made[#made + 1] = create(...)
            return made[#made]
        end
        local box, update, row, item = open(game)
        game.session.env.CreateFrame = create
        row.page, row.item = page, item
        local icon = game.dui.fake.iconButtons[1]
        return { box = box, update = update, row = row, host = made[2], arrow = icon.button, icon = icon }
    end
    local function say(game, at, words)
        at.box:SetFocus()
        game.session:type(at.box, words)
        at.box:ClearFocus()
        game.session:flush()
        at.update()
    end

    it("shows the round arrow while the words are others, and it puts them back", function()
        local game = start()
        local at = openPage(game)
        assert.equals("ui-reset.png", at.icon.file)
        assert.is_false(at.arrow:IsShown())
        say(game, at, "group")
        assert.is_true(at.arrow:IsShown())
        game.session:script(at.arrow, "OnClick")
        game.session:flush()
        at.update()
        assert.equals("inv invite", game.ns.Get("inviteWords"))
        assert.equals("inv invite", at.box:GetText())
        assert.is_false(at.arrow:IsShown())
        assert.equals(0, #game.session:errors())
    end)

    it("keeps what the arrow put back from words that were still being typed", function()
        local game = start()
        local at = openPage(game)
        say(game, at, "group")
        for _, first in ipairs({ true, false }) do -- does the click take the focus, or do we?
            game.ns.Set("inviteWords", "group")
            at.box:SetFocus()
            game.session:type(at.box, "half a wo")
            if first then
                at.box:ClearFocus()
            end
            game.session:script(at.arrow, "OnClick")
            game.session:flush()
            at.update()
            assert.equals("inv invite", game.ns.Get("inviteWords"))
            assert.equals("inv invite", at.box:GetText())
        end
    end)

    it("is one step each in DaylightUI's Undo", function()
        local game = start()
        local at, undo = openPage(game), game.dui.Options.Undo
        say(game, at, "group")
        assert.equals(1, undo.Count())
        game.session:script(at.arrow, "OnClick")
        game.session:flush()
        assert.equals(2, undo.Count())
        undo.Back()
        assert.equals("group", game.ns.Get("inviteWords"))
        undo.Back()
        assert.equals("inv invite", game.ns.Get("inviteWords"))
    end)

    it("saves without that Undo too, and when it breaks", function()
        for _, breaks in ipairs({ false, true }) do
            local game = start({ daylight = { noUndo = not breaks } })
            local box, update, row = open(game)
            row.page = {}
            if breaks then
                game.dui.Options.Undo.Run = function()
                    error("boom", 0)
                end
            end
            say(game, { box = box, update = update }, "group")
            assert.equals("group", game.ns.Get("inviteWords"))
            assert.equals(breaks and 1 or 0, #game.session:errors())
        end
    end)

    it("lights up under the mouse and explains itself, but not over the arrow", function()
        local game = start()
        local at, tip, lit = openPage(game), game.session.env.GameTooltip, nil
        game.dui.API.Light = function(_, on)
            lit = on
        end
        for _, part in ipairs({ at.host, at.box }) do
            game.session:script(part, "OnEnter")
            assert.is_true(lit)
            assert.equals("Words", tip._lines[1])
            assert.equals(2, #tip._lines)
            game.session:script(part, "OnLeave")
            assert.is_false(lit)
            assert.is_false(tip:IsOwned(at.host))
        end
        game.session:script(at.host, "OnEnter")
        game.session:script(at.arrow, "OnEnter")
        assert.is_true(lit)
        assert.is_false(tip:IsOwned(at.host))
        assert.equals(0, #game.session:errors())
    end)

    it("cannot be used from a search while the helper is off", function()
        local game = start({ saved = { inviteWords = "group" } })
        local at = openPage(game)
        assert.is_false(at.box:IsMouseEnabled())
        assert.is_false(at.arrow:IsShown())
        game.set("invite", true)
        at.update()
        assert.is_true(at.box:IsMouseEnabled())
        assert.is_true(at.arrow:IsShown())
    end)

    it("counts for the line at the top of the page, but not while the card is closed", function()
        local game = start({ saved = { invite = true } })
        local _, page = game.card("Invite by whisper")
        local first = page.groups[1].items[1]
        assert.equals("1 setting on this page is changed", first.label()) -- the helper is on
        game.set("inviteWords", "group")
        game.set("inviteWho", "everyone")
        assert.equals("3 settings on this page are changed", first.label())
        game.set("invite", false)
        assert.is_true(first.hidden())
    end)

    it("goes back with Reset page", function()
        local game = start({ saved = { invite = true, inviteWords = "group" } })
        local _, page = game.card("Invite by whisper")
        page.resetAll()
        assert.equals("inv invite", game.ns.Get("inviteWords"))
    end)

    it("says when the box is empty, and nothing about BigWigs: its own word list is empty at first", function()
        local game = start()
        assert.is_nil(string.find(game.words("Invite by whisper"), "empty", 1, true))
        game.set("inviteWords", " , ")
        game.session.env.C_AddOns.IsAddOnLoaded = function(name)
            return name == "BigWigs"
        end
        assert.is_not_nil(string.find(game.words("Invite by whisper"), "The box is empty", 1, true))
        assert.is_nil(string.find(game.words("Invite by whisper"), "BigWigs", 1, true))
    end)

    it("has no switch where the game cannot invite", function()
        local game = start({ noCall = true })
        assert.is_nil(game.card("Invite by whisper").switch)
        assert.equals(0, game.listeners("CHAT_MSG_WHISPER"))
    end)
end)
