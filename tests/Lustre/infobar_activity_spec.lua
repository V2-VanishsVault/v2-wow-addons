-- The Info Bar's Activity item: what the game itself tells (InfoBar/Activity/Record.lua, Sources.lua), the item on the
-- bar, its window and its card.
local T = dofile("tests/Lustre/infobar_activity.lua")(Harness)
local member = T.member

local DAY = 86400

local function has(text, words)
    assert.truthy(text:find(words, 1, true), words .. " is not in\n" .. text)
end

local function crowd(n, level)
    local out = { T.me() }
    for i = 1, n do
        out[i + 1] = member("Member" .. string.char(64 + math.ceil(i / 26)) .. string.char(65 + i % 26), level or 10)
    end
    return out
end

describe("the guild list of the Activity item", function()
    it("makes no entries the first time", function()
        local it = T.boot()
        assert.same({}, it.lines())
        assert.equals("(0)", it.show("activity"))
        assert.truthy(it.A.Guild(7).read)
        assert.equals(0, #it.seen)
    end)

    it("tells of a level, a new member and one who left", function()
        local it = T.boot()
        it.state.members[2].level = 13
        table.insert(it.state.members, member("Cara", 5))
        it.read()
        assert.equals("2", it.show("activity"))
        local lines = table.concat(it.lines(), ",")
        has(lines, "Anna reached level 13")
        has(lines, "Cara joined the guild")
        table.remove(it.state.members, 3)
        it.fire("CLUB_MEMBER_REMOVED", 7, 3)
        it.later(22)
        assert.equals(2, #it.lines()) -- still only missing
        it.later(60)
        assert.equals("Bert left the guild", it.lines()[1])
    end)

    it("says nothing of our own levels", function()
        local it = T.boot()
        it.state.members[1].level = 21
        it.read()
        assert.same({}, it.lines())
    end)

    it("does not take a hidden list for an empty one", function()
        local it = T.boot()
        it.state.locked = true
        it.read()
        assert.same({}, it.lines())
        has(it.tip("activity"), "hides the guild list")
        it.state.locked, it.state.secretList = false, true
        it.read()
        has(it.tip("activity"), "hides the guild list")
        it.state.secretList = nil
        it.state.members[2] = Harness.secret({})
        it.read()
        it.state.members[2] = member(Harness.secret("Anna"), 40, { guid = "Player-1-Anna" })
        it.read()
        it.state.members[2] = member("Anna", Harness.secret(40))
        it.read()
        assert.same({}, it.lines())
        assert.equals(0, #it.seen)
        it.state.members[2] = member("Anna", 14)
        it.read()
        assert.same({ "Anna reached level 14" }, it.lines())
        assert.falsy(it.tip("activity"):find("hides", 1, true))
    end)

    it("takes nobody for gone while the list is only half there", function()
        local it = T.boot({ state = { members = crowd(20) } })
        local all = it.state.members
        it.state.members, it.state.count = { all[1], all[2], all[3] }, 21
        it.read()
        it.later(4000)
        assert.same({}, it.lines())
        has(it.tip("activity"), "3 of 21")
        it.state.members, it.state.count = {}, nil -- not even we are in it
        it.read()
        it.later(4000)
        assert.same({}, it.lines())
        it.state.members = all
        it.read()
        assert.same({}, it.lines())
        assert.equals(0, #it.seen)
    end)

    it("waits long before it believes that many left, and says so in one line", function()
        local it = T.boot({ state = { members = crowd(20) } })
        local all = it.state.members
        it.state.members = { all[1], all[2], all[3] }
        it.read()
        it.later(600)
        assert.same({}, it.lines())
        it.later(2000)
        assert.same({ "18 people left the guild" }, it.lines())
        assert.equals(10, #it.A.Feed()[1].names)
    end)

    it("joins what happened while the player was away", function()
        local it = T.boot({ state = { members = crowd(20) } })
        local saved = it.session:logout().LustreActivityDB
        local again = T.boot({ saved = saved, state = { members = crowd(20, 12) } })
        assert.same({ "20 people gained levels" }, again.lines())
        assert.is_nil(again.A.Feed()[1].away)
        saved = it.session:logout().LustreActivityDB
        saved.guilds["7"].read = saved.guilds["7"].read - 3 * DAY
        local late = T.boot({ saved = saved, state = { members = crowd(20, 12) } })
        assert.is_true(late.A.Feed()[1].away)
    end)

    it("keeps two guilds apart", function()
        local it = T.boot()
        it.state.members[2].level = 13
        it.read()
        assert.equals(1, #it.lines())
        it.state.club, it.state.members = 8, { T.me(), member("Zoe", 9) }
        it.fire("PLAYER_GUILD_UPDATE", "player")
        it.later(30)
        assert.same({}, it.lines())
        it.state.club, it.state.members = 7, { T.me(), member("Anna", 13), member("Bert", 30) }
        it.fire("PLAYER_GUILD_UPDATE", "player")
        it.later(30)
        assert.same({ "Anna reached level 13" }, it.lines())
        it.state.club = nil
        it.fire("PLAYER_GUILD_UPDATE", "player")
        it.later(30)
        assert.same({}, it.lines())
        assert.equals(0, #it.seen)
    end)

    it("asks the game to load the members, once", function()
        local it = T.boot({ state = { ready = false } })
        it.read()
        local n = 0
        for _, what in ipairs(it.state.did) do
            n = n + (what == "FocusMembers 7" and 1 or 0)
        end
        assert.equals(1, n)
        has(it.tip("activity"), "still loading")
    end)

    it("asks for them again when another window let go of them", function()
        local it = T.boot({ state = { ready = false } })
        it.state.ready = true
        it.read()
        assert.falsy(it.tip("activity"):find("still loading", 1, true))
        it.state.ready, it.state.did = false, {}
        it.read()
        assert.equals("FocusMembers 7", it.state.did[1])
    end)

    it("does not ask the game anew for the guilds of others near us", function()
        local it = T.boot()
        local before = it.state.asked
        for i = 1, 40 do
            it.fire("PLAYER_GUILD_UPDATE", "raid" .. i)
        end
        assert.equals(before, it.state.asked)
        it.fire("PLAYER_GUILD_UPDATE", "player")
        assert.equals(before + 1, it.state.asked)
    end)

    it("does nothing while it is on no bar", function()
        local it = T.boot({ off = true })
        assert.equals(0, it.state.asked)
        assert.is_nil(it.state.walked)
        it.fire("GUILD_ROSTER_UPDATE", true)
        it.hear("Anna-TestRealm", "quests;0;3")
        it.later(400)
        assert.is_nil(it.state.walked)
        assert.equals(0, #it.timers)
    end)

    it("leaves the bar after an error, and the error is told", function()
        local it = T.boot()
        it.env.C_Club.GetClubMembers = function()
            error("the club broke")
        end
        it.read()
        assert.is_true(it.IB.IsBroken("activity"))
        has(tostring(it.seen[1]), "the club broke")
    end)
end)

describe("the friends of the Activity item", function()
    local function friend(name, level)
        return { name = name, connected = true, level = level, guid = "Player-1-" .. name }
    end

    it("tells of their levels, once also for one in the guild", function()
        local it = T.boot({ state = { friends = { friend("Fred", 5), friend("Anna", 12) } } })
        assert.same({}, it.lines())
        it.state.friends[1].level, it.state.friends[2].level = 6, 13
        it.state.members[2].level = 13
        it.fire("FRIENDLIST_UPDATE")
        it.read()
        local lines = it.lines()
        assert.equals(2, #lines)
        it.state.friends[1] = { name = "Fred", connected = false, level = 0, guid = "Player-1-Fred" }
        it.read()
        assert.equals(2, #it.lines())
        it.IB.ItemSet("activity", "friends", false)
        it.state.friends[1] = friend("Fred", 9)
        it.read()
        assert.equals(2, #it.lines())
    end)

    it("shows no card for a level reached while nobody looked", function()
        local it = T.boot({ state = { friends = { friend("Fred", 5) } } })
        local saved = it.session:logout().LustreActivityDB
        local again = T.boot({ saved = saved, set = { card = true }, state = { friends = {} } })
        again.world.clock = again.world.clock + 3 * DAY
        again.state.friends = { friend("Fred", 7) }
        again.read()
        assert.same({ "Fred reached level 7" }, again.lines())
        assert.is_true(again.A.Feed()[1].away)
        assert.is_false(again.A.Card.IsShown())
        again.state.friends = { friend("Fred", 8) }
        again.read()
        assert.is_true(again.A.Card.IsShown())
    end)

    it("reads the character of a Battle.net friend and never keeps the account's name", function()
        local game = {
            isOnline = true,
            clientProgram = "WoW",
            wowProjectID = 18,
            characterName = "Gwen",
            realmName = "Test Realm",
            characterLevel = 8,
            classFilename = "MAGE",
            playerGuid = "Player-1-Gwen",
        }
        local it = T.boot({ state = { accounts = { { accountName = "|Kq1|k", gameAccountInfo = game } } } })
        game.characterLevel = 9
        it.read()
        assert.same({ "Gwen reached level 9" }, it.lines())
        game.characterLevel, game.characterName = 10, "|Kq2|k"
        it.read()
        game.characterName = Harness.secret("Gwen")
        it.read()
        assert.equals(1, #it.lines())
        local function look(value)
            for key, one in pairs(value) do
                if type(one) == "table" then
                    look(one)
                else
                    assert.falsy(tostring(key):find("|K", 1, true) or tostring(one):find("|K", 1, true))
                end
            end
        end
        look(it.env.LustreActivityDB)
        assert.equals(0, #it.seen)
    end)
end)

describe("guild news and achievements", function()
    local START = 1767225600 -- the clock of the stub
    -- days = how long after the start; the game counts months and days from 0
    local function news(who, id, kind, days)
        local at = os.date("*t", START + (days or 0) * DAY)
        return {
            newsType = kind or 3,
            whoText = who,
            whatText = "|cff0070dd|Hitem:" .. id .. "::::|h[Fake Name]|h|r",
            newsDataID = id,
            year = 126,
            month = at.month - 1,
            day = at.day - 1,
        }
    end

    it("keeps the old news to itself and tells of new ones with the game's own item name", function()
        local it = T.boot({ state = { news = { news("Anna", 102) } } })
        it.fire("GUILD_NEWS_UPDATE")
        assert.same({}, it.lines())
        table.insert(it.state.news, 1, news("Bert", 100))
        table.insert(it.state.news, 1, news("Anna", 20, 1))
        it.fire("GUILD_NEWS_UPDATE")
        it.fire("GUILD_NEWS_UPDATE")
        assert.same({ "Anna earned Level 20", "Bert found [Blue Sword]" }, it.lines()) -- the newest first
        it.hear("Bert-TestRealm", "loot;0;100;1") -- the same sword
        assert.equals(2, #it.lines())
        assert.equals("Bert found [Blue Sword]", it.lines()[2])
        it.state.news = { Harness.secret({}) }
        it.fire("GUILD_NEWS_UPDATE")
        assert.equals(0, #it.seen)
    end)

    it("are no flood after days away, and keep their day", function()
        local it = T.boot({ state = { news = { news("Anna", 102) } }, set = { chat = true, card = true } })
        it.fire("GUILD_NEWS_UPDATE")
        it.world.clock = it.world.clock + 5 * DAY
        for i = 1, 150 do
            it.state.items[1000 + i] = { "Thing " .. i, 3 }
            table.insert(it.state.news, 1, news("Bert", 1000 + i, 3, 3))
        end
        it.fire("GUILD_NEWS_UPDATE")
        assert.equals(20, #it.lines())
        assert.equals("Bert found [Thing 150]", it.lines()[1])
        assert.equals(os.date("%Y-%m-%d", START + 3 * DAY), it.A.DayOf(it.A.Feed()[1].at))
        assert.equals(0, #it.session:chat())
        assert.is_false(it.A.Card.IsShown())
        assert.equals(0, #it.seen)
    end)

    it("takes no old item for a new one when the game sends it late", function()
        local late = news("Bert", 100, 3, 1)
        local link = late.whatText
        late.whatText = nil
        local it = T.boot({ state = { news = { news("Anna", 102, 3, 4), late } } })
        it.world.clock = it.world.clock + 4 * DAY
        it.fire("GUILD_NEWS_UPDATE")
        late.whatText = link
        it.fire("GUILD_NEWS_UPDATE")
        assert.same({}, it.lines())
    end)

    it("does without them where the game has none", function()
        local it = T.boot()
        it.env.GetNumGuildNews = nil
        it.fire("GUILD_NEWS_UPDATE")
        assert.equals(0, #it.seen)
    end)

    it("hears achievements of the guild and of friends, not of strangers", function()
        local it = T.boot()
        local function say(event, who, text)
            it.fire(event, text or "%s has earned |cffffff00|Hachievement:6:x|h[Y]|h|r!", who)
        end
        say("CHAT_MSG_GUILD_ACHIEVEMENT", "Anna")
        say("CHAT_MSG_ACHIEVEMENT", "Anna")
        say("CHAT_MSG_ACHIEVEMENT", "Stranger")
        say("CHAT_MSG_GUILD_ACHIEVEMENT", Harness.secret("Bert"))
        say("CHAT_MSG_GUILD_ACHIEVEMENT", "Bert", Harness.secret("x"))
        say("CHAT_MSG_GUILD_ACHIEVEMENT", "Tester")
        assert.same({ "Anna earned Level 20" }, it.lines())
        assert.equals(0, #it.seen)
    end)
end)

describe("the saved activity", function()
    it("starts again from damage, and says so", function()
        local it = T.boot({ saved = "broken" })
        assert.same({}, it.lines())
        assert.equals(1, #it.seen)
        has(it.seen[1], "damaged")
    end)

    it("takes over only what makes sense", function()
        local now = 1767225600
        local it = T.boot({
            saved = {
                seq = "x",
                muted = { ["Evil-Realm"] = 5, [3] = 1, ["a|b"] = 1 },
                window = { x = "a", y = 1 },
                mine = { ["Player-1-00000001"] = { out = { 1, { what = "loot" }, { what = "nonsense", at = 1 } } } },
                friends = 5,
                guilds = {
                    ["7"] = {
                        read = now,
                        seen = 0,
                        people = { ["Player-1-Anna"] = { n = "Anna-TestRealm", l = 12 }, x = { n = 3 }, y = 1 },
                        entries = {
                            { k = "level", s = 4, at = now - 10, who = "Anna-TestRealm", v = 12 },
                            { k = "level", s = 5, at = now - 10, who = "Anna-TestRealm" },
                            { k = "level", s = 6, at = now - 40 * DAY, who = "Anna-TestRealm", v = 3 },
                            { k = "odd", s = 7, at = now, who = "Anna-TestRealm" },
                            { k = "level", s = 0 / 0, at = now, who = "Anna-TestRealm", v = 3 },
                            { k = "level", s = 8, at = now, who = "|cffff0000Anna", v = 3 },
                            { k = "many", s = 9, at = now, of = "nonsense", n = 3 },
                            "text",
                        },
                    },
                },
            },
        })
        assert.same({ "Bert joined the guild", "Anna reached level 12" }, it.lines())
        assert.same({ "Evil-Realm" }, it.A.Muted())
        assert.equals(0, it.A.Sharing.Waiting())
        assert.equals(0, #it.seen)
    end)

    it("keeps at most 300 entries of 30 days", function()
        local it = T.boot()
        local book = it.A.Guild(7)
        for i = 1, 320 do
            it.A.Add(book, { k = "level", who = "Anna-TestRealm", v = i }, true)
        end
        assert.equals(300, #book.entries)
        it.world.clock = it.world.clock + 31 * DAY
        it.A.Add(book, { k = "level", who = "Anna-TestRealm", v = 400 }, true)
        assert.equals(1, #book.entries)
    end)

    it("knows a person with a surname by that name alone", function()
        local it = T.boot()
        assert.equals("Ana Jones", it.A.Full("Ana Jones-Other"))
        assert.equals("Ana-Other", it.A.Full("Ana-Other"))
        assert.equals("Ana", it.A.Name(it.A.Full("Ana")))
        assert.equals("Ana-Other", it.A.Name("Ana-Other"))
        assert.is_nil(it.A.Full("|Kq1|k"))
        assert.is_nil(it.A.Full(Harness.secret("Ana")))
    end)
end)

describe("the Activity item's window", function()
    local function rows(it)
        local out = {}
        for _, one in ipairs(it.world.frames) do
            if one.entry and one.left and one:IsVisible() then
                out[#out + 1] = one
            end
        end
        return out
    end

    local function booted()
        local it = T.boot()
        it.state.members[2].level, it.state.members[3].level = 13, 31
        it.read()
        return it
    end

    it("opens by a click and counts all as seen", function()
        local it = booted()
        has(T.plain(it.tip("activity")), "Anna reached level 13 | now")
        has(it.tip("activity"), "2 new")
        assert.equals("2", it.show("activity"))
        it.click("activity", "LeftButton")
        assert.is_true(it.A.Window.IsShown())
        assert.equals("(0)", it.show("activity"))
        assert.equals(2, #rows(it))
        assert.is_true(rows(it)[1].mark:IsShown())
        it.state.members[2].level = 14
        it.read()
        assert.equals(3, #rows(it))
        it.click("activity", "LeftButton")
        assert.is_false(it.A.Window.IsShown())
        assert.equals(0, #it.seen)
    end)

    it("shows one person, and the days before apart", function()
        local it = booted()
        it.click("activity", "RightButton")
        local menu = it.fake.menu
        assert.equals(2, #menu.keys)
        menu.pick("Anna-TestRealm")
        assert.equals("Show only Anna", it.fake.menu.values.page)
        it.fake.menu.pick("page")
        assert.equals(1, #rows(it))
        it.A.Window.Hide()
        it.world.clock = it.world.clock + DAY
        it.A.Window.Open()
        assert.equals(0, #rows(it))
        it.A.Window.Open("Anna-TestRealm") -- goes to the page that has something
        assert.equals(1, #rows(it))
    end)

    it("whispers, invites and mutes by a right-click, and a muted one can come back", function()
        local it = booted()
        it.A.Window.Open()
        local row = rows(it)[1]
        local who = row.entry.who
        it.session:script(row, "OnClick", "RightButton")
        it.fake.menu.pick("whisper")
        it.fake.menu.pick("invite")
        local name = it.A.Name(who)
        assert.equals("InviteUnit " .. name, it.state.did[#it.state.did])
        assert.equals("SendTell " .. name, it.state.did[#it.state.did - 1])
        it.fake.menu.pick("mute")
        assert.equals(1, #rows(it))
        assert.same({ who }, it.A.Muted())
        it.A.Unmute(who)
        assert.equals(2, #rows(it))
        assert.equals(0, #it.state.said)
    end)

    it("closes with Escape, but not in a fight or when a cast wants the key", function()
        local it = booted()
        it.A.Window.Open()
        local window
        for _, one in ipairs(it.world.frames) do
            window = one.tabs and one.person and one or window
        end
        assert.is_true(it.session:key(window, "A"))
        it.state.casting = "Fireball"
        assert.is_true(it.session:key(window, "ESCAPE"))
        it.state.casting = nil
        it.session:setCombat(true)
        assert.is_true(it.session:key(window, "ESCAPE"))
        assert.is_true(it.A.Window.IsShown())
        it.A.Window.Hide()
        it.A.Window.Open()
        assert.is_true(it.A.Window.IsShown())
        it.session:setCombat(false)
        assert.is_false(it.session:key(window, "ESCAPE"))
        assert.is_false(it.A.Window.IsShown())
        assert.equals(0, #it.seen)
    end)

    it("remembers where it was put", function()
        local it = booted()
        it.A.Shelf().window = { x = 40, y = -30 }
        it.A.Window.Open()
        local window
        for _, one in ipairs(it.world.frames) do
            window = one.tabs and one.person and one or window
        end
        local _, _, _, x, y = window:GetPoint(1)
        assert.same({ 40, -30 }, { x, y })
        window.GetCenter = function()
            return 100.4, 50.6
        end
        it.env.UIParent.GetCenter = function()
            return 90, 60
        end
        it.session:script(window, "OnDragStart")
        it.session:script(window, "OnDragStop")
        assert.same({ x = 10, y = -9 }, it.A.Shelf().window)
        local again = T.boot({ saved = it.session:logout().LustreActivityDB })
        assert.same({ x = 10, y = -9 }, again.A.Shelf().window)
        assert.equals(0, #it.seen)
    end)

    it("fades in and out, and counts as closed as soon as it goes", function()
        local it = booted()
        local tween
        it.ns.me.Tween = function(_, from, to, _, step, done)
            tween = { from = from, to = to, step = step, done = done }
            step(from)
        end
        it.A.Window.Open()
        local window
        for _, one in ipairs(it.world.frames) do
            window = one.tabs and one.person and one or window
        end
        assert.same({ 0, 1, 0 }, { tween.from, tween.to, window:GetAlpha() })
        tween.step(1)
        it.A.Window.Hide()
        assert.is_false(it.A.Window.IsShown())
        assert.is_true(window:IsShown())
        assert.is_true(it.session:key(window, "ESCAPE")) -- the key is the game's again
        tween.step(0.4)
        it.A.Window.Open() -- turns round where it is
        assert.same({ 0.4, 1 }, { tween.from, tween.to })
        assert.is_true(it.A.Window.IsShown())
        it.A.Window.Hide()
        tween.step(0)
        tween.done()
        assert.is_false(window:IsShown())
        assert.equals(0, #it.seen)
    end)

    it("is there at once, and gone at once, when DaylightUI cannot fade it", function()
        for _, case in ipairs({ "refuses", "breaks" }) do
            local it = booted()
            it.ns.me.Tween = function()
                if case == "breaks" then
                    error("no fading today", 0)
                end
                return false
            end
            it.A.Window.Open()
            local window
            for _, one in ipairs(it.world.frames) do
                window = one.tabs and one.person and one or window
            end
            assert.is_true(window:IsShown(), case)
            assert.equals(1, window:GetAlpha(), case)
            it.A.Window.Hide()
            assert.is_false(window:IsShown(), case)
            it.A.Window.Open()
            assert.is_true(it.A.Window.IsShown(), case)
            assert.equals(1, window:GetAlpha(), case)
            assert.equals(case == "breaks", #it.seen > 0) -- the error is told
        end
    end)

    it("goes back to its first place with a right-click on its head, which says so", function()
        local it = booted()
        it.A.Shelf().window = { x = 40, y = -30 }
        it.A.Window.Open()
        local window
        for _, one in ipairs(it.world.frames) do
            window = one.tabs and one.person and one or window
        end
        local words
        it.env.GameTooltip.AddLine = function(_, text)
            words = text
        end
        it.session:script(window.head, "OnEnter")
        has(words, "Right-click puts it back")
        it.session:script(window.head, "OnMouseUp", "LeftButton")
        assert.same({ x = 40, y = -30 }, it.A.Shelf().window)
        it.session:script(window.head, "OnMouseUp", "RightButton")
        assert.is_nil(it.A.Shelf().window)
        local _, _, _, x, y = window:GetPoint(1)
        assert.same({ 0, 60 }, { x, y })
    end)

    it("goes when the item leaves the bar", function()
        local it = booted()
        it.A.Window.Open()
        it.IB.Remove("activity")
        it.later(10)
        assert.is_false(it.A.Window.IsShown())
        for _, handle in ipairs(it.timers) do
            assert.is_true(handle.cancelled)
        end
    end)
end)

describe("the Activity item's card and chat line", function()
    local function card(it)
        for _, one in ipairs(it.world.frames) do
            if one.box and one.button and one.where then
                return one
            end
        end
    end

    local function booted(set, up)
        local it = T.boot({ set = set })
        it.state.members[2].level = 13
        if up then
            up(it)
        end
        it.read()
        return it
    end

    it("are both off at the start", function()
        local it = booted()
        assert.is_nil(card(it))
        assert.equals(0, #it.session:chat())
    end)

    it("writes a line only the player sees", function()
        local it = booted({ chat = true })
        assert.equals(1, #it.session:chat())
        has(T.plain(tostring(it.session:chat()[1])), "Lustre: Anna reached level 13.")
        assert.equals(0, #it.state.said)
    end)

    it("sends one message for one click, and only then", function()
        local it = booted({ card = true })
        local frame = card(it)
        assert.is_true(frame:IsShown())
        assert.equals("Grats, Anna!", frame.box:GetText())
        assert.equals(0, #it.state.said)
        it.session:type(frame.box, "Well |cffff0000done|r <3")
        local press = frame.button:GetScript("OnClick")
        press(frame.button)
        press(frame.button)
        assert.same({ "GUILD Well cffff0000doner <3" }, it.state.said)
        assert.is_false(frame.button:IsShown())
        it.later(3)
        assert.is_false(frame:IsShown())
        assert.equals(0, #it.seen)
    end)

    it("whispers when the player wants that, and to friends", function()
        local it = booted({ card = true, gratsTo = "whisper", gratsText = "Hi {name} 100%" })
        local frame = card(it)
        it.session:script(frame.button, "OnClick")
        assert.same({ "WHISPER:Anna Hi Anna 100%" }, it.state.said)
    end)

    it("goes without a word when nobody clicks", function()
        local it = booted({ card = true })
        it.later(20)
        assert.is_false(card(it):IsShown())
        assert.equals(0, #it.state.said)
    end)

    it("waits for the end of a fight", function()
        local it = booted({ card = true }, function(it)
            it.session:setCombat(true)
        end)
        assert.is_false(card(it):IsShown())
        it.session:setCombat(false)
        assert.is_true(card(it):IsShown())
        it.session:setCombat(true)
        assert.is_false(card(it):IsShown())
        it.session:setCombat(false)
        assert.is_true(card(it):IsShown())
    end)

    it("sends nothing where the game takes no messages, and keeps the button", function()
        local it = booted({ card = true })
        it.state.locked = true
        it.session:script(card(it).button, "OnClick")
        assert.equals(0, #it.state.said)
        assert.is_true(card(it).button:IsShown())
    end)

    it("has DaylightUI's main button, and its handle leads to the page", function()
        local main
        local it = T.boot({ set = { card = true } })
        it.ns.API.MainButton = function(button, on)
            main = { button, on }
            return true
        end
        assert.equals("infoBar.on", it.fake.movers["plugin.Lustre.activityCard"].opts.setting)
        local Card = assert(loadfile("addons/Lustre/InfoBar/Activity/Card.lua"))
        it.fake.movers["plugin.Lustre.activityCard"] = nil
        setfenv(Card, it.env)("Lustre", it.ns)
        it.A.Card.Sample()
        assert.equals(true, main[2])
        assert.equals("Say grats", main[1].text:GetText())
    end)

    describe("the example", function()
        local function preview(it, on)
            it.fake.unlocked = on
            it.fake.fire("UnlockChanged", on)
            it.later(0)
        end

        it("shows while the places are unlocked, sends nothing, and goes again", function()
            local it = T.boot({ set = { card = true } })
            assert.is_false(card(it):IsShown())
            preview(it, true)
            assert.is_true(card(it):IsShown())
            assert.equals("Anna reached level 20", T.plain(card(it).text:GetText()))
            assert.equals("An example. It sends nothing.", card(it).where:GetText())
            it.session:script(card(it).button, "OnClick")
            it.later(30)
            assert.is_true(card(it):IsShown())
            assert.equals(0, #it.state.said)
            assert.equals(0, #it.A.Feed()) -- nothing was made up
            preview(it, false)
            assert.is_false(card(it):IsShown())
            assert.equals(0, #it.seen)
        end)

        it("makes room for a real one and rests in a fight", function()
            local it = T.boot({ set = { card = true } })
            preview(it, true)
            it.state.members[3].level = 31
            it.read()
            assert.truthy(T.plain(card(it).text:GetText()):find("Bert", 1, true))
            it.later(20)
            assert.truthy(T.plain(card(it).text:GetText()):find("Anna", 1, true))
            it.session:setCombat(true)
            assert.is_false(card(it):IsShown())
            it.session:setCombat(false)
            assert.is_true(card(it):IsShown())
            it.IB.ItemSet("activity", "card", false)
            it.later(0)
            assert.is_false(card(it):IsShown())
        end)

        it("is not there while the card or the item is off", function()
            local it = T.boot({ set = {} })
            preview(it, true)
            assert.is_nil(card(it))
            it = T.boot({ set = { card = true } })
            it.IB.Remove("activity")
            it.later(1)
            preview(it, true)
            assert.is_false(card(it):IsShown())
        end)
    end)

    it("shows at most three after another", function()
        local it = booted({ card = true }, function(it)
            for i = 1, 4 do
                it.hear("Anna-TestRealm", "loot;0;" .. (i % 2 == 0 and 100 or 102) .. ";1")
            end
        end)
        for _ = 1, 6 do
            it.later(16)
        end
        assert.is_false(card(it):IsShown())
        assert.equals(0, #it.state.said)
        assert.equals(0, #it.seen)
    end)
end)
