-- The Info Bar's Party XP item (InfoBar/Items/PartyXP.lua, InfoBar/PolestarXP.lua).
local World = dofile("tests/Lustre/infobar_world.lua")(Harness)

-- opts.state = changes to the group, opts.set = saved settings of the item, opts.off = the Info Bar is off,
-- opts.saved = LustreLedgerDB from before.
local function boot(opts)
    opts = opts or {}
    local state = {
        group = true,
        units = {
            player = { "Tester Smith", nil, level = 10, xp = 250, max = 1000 },
            party1 = { "Ana", "Jones", level = 12, xp = 0, max = 0 },
        },
        sent = {},
        waits = {},
        near = 1,
        all = 2,
        locked = false,
    }
    for key, value in pairs(opts.state or {}) do
        state[key] = value
    end
    local function of(key)
        return function(unit)
            return state.units[unit] and state.units[unit][key]
        end
    end
    local it = World.boot("PartyXP", "partyxp", {
        off = opts.off,
        with = { "Ledger" },
        set = opts.set and { partyxp = opts.set },
        game = {
            LustreLedgerDB = opts.saved,
            UnitName = function(unit)
                local one = state.units[unit]
                if one then
                    return one[1], one[2]
                end
            end,
            UnitLevel = of("level"),
            UnitXP = of("xp"),
            UnitXPMax = of("max"),
            UnitClassBase = function()
                return "MAGE"
            end,
            UnitIsConnected = function(unit)
                return state.units[unit].offline ~= true
            end,
            GetMaxPlayerLevel = function()
                return 60
            end,
            GetNumSubgroupMembers = function()
                return state.near
            end,
            GetNumGroupMembers = function()
                return state.all
            end,
            IsInGroup = function(category)
                return category == nil and state.group
            end,
            IsInRaid = function()
                return state.raid == true
            end,
            LE_PARTY_CATEGORY_INSTANCE = 2,
            C_Timer = {
                NewTimer = function(seconds, fn)
                    local handle = { seconds = seconds, fn = fn }
                    function handle.Cancel()
                        handle.cancelled = true
                    end
                    table.insert(state.waits, handle)
                    return handle
                end,
            },
            C_ChatInfo = {
                RegisterAddonMessagePrefix = function()
                    return 0
                end,
                InChatMessagingLockdown = function()
                    return state.locked
                end,
                SendAddonMessage = function(_, text, channel)
                    if state.result then
                        return state.result
                    end
                    table.insert(state.sent, channel .. " " .. text)
                    return 0
                end,
            },
        },
    })
    it.state = state
    function it.wait()
        local now = state.waits
        state.waits = {}
        for _, handle in ipairs(now) do
            if not handle.cancelled then
                it.world.now = it.world.now + handle.seconds
                handle.fn()
            end
        end
    end
    function it.waiting()
        local count = 0
        for _, handle in ipairs(state.waits) do
            count = count + (handle.cancelled and 0 or 1)
        end
        return count
    end
    function it.hear(text, sender)
        it.fire("CHAT_MSG_ADDON", "LustreShare", text, state.raid and "RAID" or "PARTY", sender or "Ana Jones-Realm")
    end
    function it.polestar(text, sender, channel)
        it.fire("CHAT_MSG_ADDON", "Polestar", text, channel or "PARTY", sender or "Ana Jones")
    end
    function it.sent()
        local out = table.concat(state.sent, ",")
        state.sent = {}
        return out
    end
    return it
end

local NOTE = "|cff9f83e7Lustre|r: Party XP shares your level and XP with your group. You can turn this off in Lustre's settings: "
    .. 'page "Info Bar", item "Party XP", "Share your XP with your group".'

local function has(text, words)
    assert(string.find(text, words, 1, true), "no '" .. words .. "' in:\n" .. text)
end
local function hasNot(text, words)
    assert(not string.find(text, words, 1, true), "'" .. words .. "' in:\n" .. text)
end

describe("Party XP on the bar", function()
    it("is an icon with its name, dimmed when alone", function()
        local it = boot()
        assert.equal("Party XP", it.show("partyxp"))
        it.state.group = false
        assert.equal("(Party XP)", it.show("partyxp"))
        assert.equal(0, #it.seen)
    end)

    it("shows its name once when words stand in place of the icon", function()
        local it = boot({ set = { show = "label", words = false } })
        local cell = it.cells("partyxp")[1]
        assert.equal("Party XP", cell.text)
        assert.is_false(cell.icon)
        assert.is_false(cell.label)
        assert.is_nil(boot({ set = { words = false } }).cells("partyxp")[1].text)
    end)
end)

describe("Party XP's tooltip", function()
    it("shows ours first, and says when a member's is not known", function()
        local it = boot()
        local text = it.tip("partyxp")
        has(text, "Tester Smith  10 | 25% done")
        has(text, "Ana Jones  12 | XP not shared")
        has(text, "Seen are those who use Lustre too")
        assert.is_true(text:find("Tester Smith", 1, true) < text:find("Ana Jones", 1, true))
    end)

    it("shows what is left instead", function()
        has(boot({ set = { amount = "left" } }).tip("partyxp"), "Tester Smith  10 | 75% left")
    end)

    it("shows only ours when alone", function()
        local text = boot({ state = { group = false } }).tip("partyxp")
        has(text, "You are in no group.")
        hasNot(text, "Ana")
    end)

    it("shows what another Lustre told", function()
        local it = boot()
        it.hear("1|xp|12;600;1200")
        local text = it.tip("partyxp")
        has(text, "Ana Jones  12 | 50% done")
        hasNot(text, "Gray:")
        it.world.now = it.world.now + 700
        has(it.tip("partyxp"), "Gray:")
        it.hear("1|xp|12;700;1200;a later field")
        hasNot(it.tip("partyxp"), "Gray:")
        it.state.units.party1.level = 13
        has(it.tip("partyxp"), "Gray:")
    end)

    it("takes the game's own number first, but not ours for theirs", function()
        local it = boot()
        it.hear("1|xp|12;600;1200")
        it.state.units.party1.xp, it.state.units.party1.max = 300, 1200
        has(it.tip("partyxp"), "Ana Jones  12 | 25% done")
        it.state.units.party1.xp, it.state.units.party1.max = 250, 1000
        has(it.tip("partyxp"), "Ana Jones  12 | 50% done")
        it.state.units.party1.xp = Harness.secret(300)
        has(it.tip("partyxp"), "Ana Jones  12 | 50% done")
        assert.equal(0, #it.seen)
    end)

    it("ignores what makes no sense", function()
        local it = boot()
        for _, payload in ipairs({
            "",
            "12",
            "12;5",
            "0;5;10",
            "12;11;10",
            "12;-1;10",
            "1e3;1;10",
            "1234;1;10",
            "12;1;9999999999",
            "12;1;10x",
            "a;b;c",
        }) do
            it.hear("1|xp|" .. payload)
        end
        has(it.tip("partyxp"), "XP not shared")
        assert.equal(0, #it.seen)
    end)

    it("has room for who is here now, after many have come and gone", function()
        local it = boot()
        for i = 1, 90 do
            it.world.now = it.world.now + 1
            it.hear("1|xp|12;1;100", "Guest Number" .. i)
        end
        it.hear("1|xp|12;500;1000")
        has(it.tip("partyxp"), "50% done")
    end)

    it("says max level", function()
        local it = boot()
        it.state.units.party1.level = 60
        has(it.tip("partyxp"), "Ana Jones  60 | max level")
        it.state.units.player.level = 60
        has(it.tip("partyxp"), "Tester Smith  60 | max level")
        it.state.units.party1.level = 50
        it.hear("1|xp|50;0;0")
        has(it.tip("partyxp"), "Ana Jones  50 | max level")
    end)

    it("reads what Polestar tells its party, after Lustre's own", function()
        local it = boot()
        it.polestar("2U|12|40|1|2|1.4.0")
        has(it.tip("partyxp"), "Ana Jones  12 | 40% done")
        it.hear("1|xp|12;600;1200")
        has(it.tip("partyxp"), "50% done")
        it.world.now = it.world.now + 700
        it.polestar("2U|12|55||")
        has(it.tip("partyxp"), "55% done")
    end)

    it("drops other messages of Polestar's and broken ones", function()
        local it = boot()
        it.polestar("1|33:5/8")
        it.polestar("2U|12|101|1|2")
        it.polestar("2U|0|50|1|2")
        it.polestar("2U|12|50|1|2x")
        it.polestar("2U|12|50|1|2", nil, "WHISPER")
        it.polestar(Harness.secret("2U|12|50|1|2"))
        it.polestar("2U|12|50|1|2", "Tester Smith")
        has(it.tip("partyxp"), "XP not shared")
        assert.equal(0, #it.seen)
    end)

    it("lists our own raid group, and counts the others", function()
        local text = boot({ state = { raid = true, near = 1, all = 12 } }).tip("partyxp")
        has(text, "Ana Jones")
        has(text, "and 10 more")
        has(text, "Only your own raid group")
    end)

    it("says who is offline", function()
        local it = boot()
        it.state.units.party1.offline = true
        has(it.tip("partyxp"), "Ana Jones  12 | offline")
    end)

    it("works with hidden names, levels and XP", function()
        local it = boot()
        it.state.units.party1 =
            { Harness.secret("Ana"), level = Harness.secret(12), xp = Harness.secret(1), max = Harness.secret(2) }
        it.state.units.player.xp = Harness.secret(250)
        it.state.units.player.level = Harness.secret(10)
        it.session:script(assert(World.Info.frame(it, "partyxp")), "OnEnter")
        assert.is_true(it.env.GameTooltip:NumLines() >= 5)
        assert.equal(0, #it.seen)
    end)

    it("says when the game takes no messages, and when we share nothing", function()
        local it = boot({ state = { locked = true } })
        has(it.tip("partyxp"), "The game lets AddOns send nothing here")
        has(boot({ set = { share = false } }).tip("partyxp"), "You do not share your own XP.")
    end)
end)

describe("sharing our XP", function()
    it("tells ours and asks for theirs after joining, once", function()
        local it = boot()
        assert.equal("", it.sent())
        it.wait()
        assert.equal("PARTY 1|xp|10;250;1000,PARTY 1|xpask|", it.sent())
        it.fire("GROUP_ROSTER_UPDATE")
        it.wait()
        assert.equal("", it.sent())
    end)

    it("sends nothing while the Info Bar is off, the switch is off or we are alone", function()
        for _, opts in ipairs({ { off = true }, { set = { share = false } }, { state = { group = false } } }) do
            local it = boot(opts)
            it.fire("PLAYER_XP_UPDATE", "player")
            it.hear("1|xpask|")
            it.wait()
            it.wait()
            assert.equal("", it.sent())
            assert.equal(0, it.waiting())
        end
    end)

    it("sends new XP every few seconds at most, and only a change", function()
        local it = boot()
        it.wait()
        it.sent()
        it.fire("PLAYER_XP_UPDATE", "player")
        it.wait()
        assert.equal("", it.sent())
        for xp = 300, 302 do
            it.state.units.player.xp = xp
            it.fire("PLAYER_XP_UPDATE", "player")
        end
        assert.equal(1, it.waiting())
        local before = it.world.now
        it.wait() -- too early after the last one: it waits for the rest
        it.wait()
        assert.equal("PARTY 1|xp|10;302;1000", it.sent())
        assert.is_true(it.world.now - before >= 4)
    end)

    it("answers many newcomers with one message", function()
        local it = boot()
        it.wait()
        it.sent()
        it.world.now = it.world.now + 60
        it.hear("1|xpask|", "Ana Jones")
        it.hear("1|xpask|", "Bert Miller")
        it.hear("1|xpask|", "Cara Fox")
        assert.equal(1, it.waiting())
        it.wait()
        assert.equal("PARTY 1|xp|10;250;1000", it.sent())
        assert.equal(0, it.waiting())
    end)

    it("answers in a raid only its own raid group", function()
        local it = boot({ state = { raid = true, all = 20 } })
        it.wait()
        it.sent()
        it.world.now = it.world.now + 60
        it.hear("1|xpask|", "Bert Miller")
        assert.equal(0, it.waiting())
        it.hear("1|xpask|", "Ana Jones")
        it.wait()
        assert.equal("RAID 1|xp|10;250;1000", it.sent())
    end)

    it("says only the level at the top, and nothing that is hidden", function()
        local it = boot()
        it.state.units.player.xp = Harness.secret(250)
        it.wait()
        assert.equal("", it.sent())
        it.state.units.player.level = 60
        it.fire("PLAYER_LEVEL_UP", 60)
        it.wait()
        assert.equal("PARTY 1|xp|60;0;0,PARTY 1|xpask|", it.sent())
        assert.equal(0, #it.seen)
    end)

    it("tries again after a time in which the game takes no messages", function()
        local it = boot({ state = { locked = true } })
        it.wait()
        assert.equal("", it.sent())
        it.state.locked = false
        it.wait()
        assert.equal("PARTY 1|xp|10;250;1000,PARTY 1|xpask|", it.sent())
    end)

    it("stops at once when it is switched off, and says hello when it is on again", function()
        local it = boot()
        assert.equal(1, it.waiting())
        it.IB.ItemSet("partyxp", "share", false)
        assert.equal(0, it.waiting())
        it.IB.ItemSet("partyxp", "share", true)
        it.wait()
        assert.equal("PARTY 1|xp|10;250;1000,PARTY 1|xpask|", it.sent())
    end)

    it("forgets the others when the group is left or the item leaves the bar", function()
        local it = boot()
        it.hear("1|xp|12;600;1200")
        it.state.group = false
        it.fire("GROUP_ROSTER_UPDATE")
        assert.equal(0, it.waiting())
        it.state.group = true
        it.fire("GROUP_ROSTER_UPDATE")
        assert.equal(1, it.waiting())
        has(it.tip("partyxp"), "XP not shared")
        it.IB.Remove("partyxp")
        it.session:flush()
        assert.equal(0, it.waiting())
        it.hear("1|xpask|")
        assert.equal(0, it.waiting())
        assert.equal(0, #it.seen)
    end)
end)

describe("the line in chat about sharing", function()
    it("comes once, when the game has taken our XP", function()
        local it = boot()
        assert.same({}, it.world.chat)
        it.wait()
        assert.same({ NOTE }, it.world.chat)
        it.world.now = it.world.now + 60
        it.state.units.player.xp = 300
        it.fire("PLAYER_XP_UPDATE", "player")
        it.wait()
        it.sent()
        it.IB.ItemSet("partyxp", "share", false)
        it.IB.ItemSet("partyxp", "share", true)
        it.wait()
        it.wait()
        assert.is_true(it.sent() ~= "")
        assert.same({ NOTE }, it.world.chat)
        assert.equal(0, #it.seen)
    end)

    it("names the page, the item and the switch as the player reads them", function()
        local it = boot()
        local page
        for _, one in ipairs(it.dui:GetModule("Lustre").options.pages) do
            page = one.id == "infobar" and one.label or page
        end
        local item = it.IB.Item("partyxp")
        local switch
        for _, row in ipairs(item.options()) do
            switch = row.key == "share" and row.label or switch
        end
        has(NOTE, 'page "' .. page .. '", item "' .. item.name .. '", "' .. switch .. '"')
    end)

    it("does not come while nothing is shared", function()
        for _, opts in ipairs({ { off = true }, { set = { share = false } }, { state = { group = false } } }) do
            local it = boot(opts)
            it.fire("PLAYER_XP_UPDATE", "player")
            it.hear("1|xpask|")
            it.hear("1|xp|12;600;1200")
            it.wait()
            it.wait()
            assert.same({}, it.world.chat)
        end
    end)

    it("waits until the game takes the message", function()
        local it = boot({ state = { locked = true } })
        it.wait()
        assert.same({}, it.world.chat)
        it.state.locked = false
        it.state.result = 5 -- not in a group: refused for good
        it.wait()
        assert.same({}, it.world.chat)
        it.state.result = nil
        it.world.now = it.world.now + 60
        it.hear("1|xpask|")
        it.wait()
        assert.same({ NOTE }, it.world.chat)
        assert.equal(0, #it.seen)
    end)

    it("stays away after a reload, on other characters and after Reset page", function()
        local it = boot()
        it.wait()
        it.IB.Reset()
        local saved = it.session:logout().LustreLedgerDB
        assert.same({ partyxp = true }, saved.told)
        local again = boot({ saved = saved })
        again.wait()
        assert.equal("PARTY 1|xp|10;250;1000,PARTY 1|xpask|", again.sent())
        assert.same({}, again.world.chat)
    end)

    it("comes with a ledger from before, and with a damaged note", function()
        for _, told in ipairs({ false, "x", { partyxp = "yes" } }) do
            local it = boot({ saved = { version = 1, told = told or nil, characters = {} } })
            it.wait()
            assert.same({ NOTE }, it.world.chat)
            assert.equal(0, #it.seen)
        end
    end)
end)
