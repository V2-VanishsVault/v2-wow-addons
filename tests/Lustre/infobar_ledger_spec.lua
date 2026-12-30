-- The gold ledger (InfoBar/Ledger.lua) and the AddOns that help it (Characters.lua, Prices.lua).
local Goods = dofile("tests/Lustre/infobar_goods.lua")(Harness)
local sources = Goods.sources

local function boot(opts)
    opts = opts or {}
    opts.items, opts.on = { "Currency" }, { "currency" }
    return Goods.boot(opts)
end

local function has(text, part)
    if not string.find(text, part, 1, true) then
        error("not found: " .. part .. "\nin:\n" .. text, 2)
    end
end

local function character(more)
    local out = { name = "Other", realm = "Test Realm", class = "MAGE", money = 500, seen = 1, days = {} }
    for key, value in pairs(more or {}) do
        out[key] = value
    end
    return out
end

describe("the ledger's sources", function()
    it("takes loot from the chat's signal, without reading its words", function()
        local it = boot()
        it.money(35, function()
            it.session:fire("CHAT_MSG_MONEY", Harness.secret("You loot 35 copper"))
        end)
        assert.equals("loot +35", sources(it))
        assert.equals(0, #it.seen)
    end)

    it("knows a quest by its amount, also when the quest is told first", function()
        local it = boot()
        it.session:fire("QUEST_TURNED_IN", 1, 100, 250)
        it.money(250)
        assert.equals("quest +250", sources(it))
    end)

    it("gives each change its own reason when two come together", function()
        local it = boot()
        it.session:fire("QUEST_TURNED_IN", 1, 100, 250)
        it.game.money = it.game.money + 7
        it.session:fire("PLAYER_MONEY")
        it.session:fire("CHAT_MSG_MONEY", "x")
        it.money(250)
        assert.equals("quest +250, loot +7", sources(it))
    end)

    it("takes the open window, and one that just closed", function()
        local it = boot()
        it.session:fire("MERCHANT_SHOW")
        it.money(40)
        it.session:fire("MERCHANT_CLOSED")
        it.money(-15)
        assert.equals("vendor +40 -15", sources(it))
        it.game.now = it.game.now + 10
        it.money(-3)
        assert.equals("vendor +40 -15, other -3", sources(it))
    end)

    it("does not blame a flight for a gain", function()
        local it = boot()
        it.session:fire("TAXIMAP_OPENED", 1)
        it.money(-50)
        it.money(8)
        assert.equals("flight -50, other +8", sources(it))
    end)

    it("closes a window by the game's other way to say it", function()
        local it = boot()
        it.session:fire("MAIL_SHOW")
        it.session:fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 17)
        it.game.now = it.game.now + 10
        it.money(8)
        assert.equals("other +8", sources(it))
    end)

    it("tells repairs from purchases, all at once or a single piece", function()
        local it = boot()
        it.game.repair = 300
        it.session:fire("MERCHANT_SHOW")
        it.game.repair = 220 -- one piece, for 80
        it.session:fire("UPDATE_INVENTORY_DURABILITY")
        it.money(-80)
        assert.equals("repair -80", sources(it))
        it.money(-10)
        it.env.RepairAllItems()
        it.game.repair = 0
        it.money(-220)
        assert.equals("repair -300, vendor -10", sources(it))
    end)

    it("does not count a repair the guild pays as a reason", function()
        local it = boot()
        it.game.repair = 300
        it.session:fire("MERCHANT_SHOW")
        it.env.RepairAllItems(true)
        it.money(-10)
        assert.equals("vendor -10", sources(it))
    end)

    it("tells auction income, letters and gold of one's own characters apart", function()
        local it = boot({ saved = { characters = { ["Player-1-B"] = character() } } })
        it.game.letters = {
            { sender = "Auction House", money = 900, invoice = "seller" },
            { sender = "Friend", money = 70 },
            { sender = "Other", money = 5000 },
        }
        it.session:fire("MAIL_SHOW")
        it.session:fire("MAIL_INBOX_UPDATE")
        it.session:flush()
        for _, amount in ipairs({ 900, 70, 5000 }) do
            it.env.TakeInboxMoney(1)
            it.money(amount)
            it.session:fire("MAIL_INBOX_UPDATE")
            it.session:flush()
        end
        assert.equals("auction +900, mail +70", sources(it))
        it.env.SendMail("other")
        it.money(-1000)
        it.env.SendMail("Friend")
        it.money(-30)
        assert.equals("auction +900, mail +70 -30", sources(it))
    end)

    it("books a bid that came back at the Auction House, not as income from mail", function()
        for subject, words in pairs({ ["Outbid on Linen Cloth"] = "Outbid on %s", ["Tuch: Gebot"] = "%1$s: Gebot" }) do
            local it = boot({
                setup = function(_, env)
                    env.AUCTION_OUTBID_MAIL_SUBJECT = words
                end,
            })
            it.session:fire("AUCTION_HOUSE_SHOW")
            it.money(-5000)
            it.session:fire("AUCTION_HOUSE_CLOSED")
            it.game.letters = {
                { sender = "Auction House", subject = subject, money = 5000 },
                { sender = "Friend", subject = "Hello", money = 70 },
                { sender = "Friend", subject = Harness.secret(subject), money = 80 },
            }
            it.session:fire("MAIL_SHOW")
            it.session:fire("MAIL_INBOX_UPDATE")
            it.session:flush()
            it.env.TakeInboxMoney(1)
            it.money(5000)
            assert.equals("auction +5000 -5000", sources(it))
            for _, amount in ipairs({ 70, 80 }) do
                it.session:fire("MAIL_INBOX_UPDATE")
                it.session:flush()
                it.env.TakeInboxMoney(1)
                it.money(amount)
            end
            assert.equals("auction +5000 -5000, mail +150", sources(it))
            assert.equals(0, #it.seen)
        end
    end)

    it("knows a character only a helper knows as the player's own", function()
        local asked = 0
        local it = boot()
        it.IB.AddHelper("characters", {
            name = "Knows",
            ready = function()
                return true
            end,
            ask = function()
                asked = asked + 1
                return {
                    { name = "Alt", realm = "TestRealm", money = 5 },
                    { name = "Far", realm = "Elsewhere", money = 5 },
                    { name = "Tester", realm = "Test Realm", money = 5 },
                    { realm = 7 },
                }
            end,
        })
        for _, to in ipairs({ "Alt", "Alt-TestRealm", "far-elsewhere" }) do
            it.env.SendMail(to)
            it.money(-1000)
        end
        assert.equals("", sources(it))
        it.env.SendMail("Far")
        it.money(-30)
        assert.equals("other -30", sources(it))
        it.game.letters = { { sender = "Alt", money = 400 }, { sender = "Tester", money = 20 } }
        asked = 0
        it.session:fire("MAIL_SHOW")
        it.session:fire("MAIL_INBOX_UPDATE")
        it.session:flush()
        assert.equals(1, asked) -- once for all letters
        it.env.TakeInboxMoney(1)
        it.money(400)
        assert.equals("other -30", sources(it))
        assert.equals(0, #it.seen)
    end)

    it("does not use a reason that is too old", function()
        local it = boot()
        it.session:fire("QUEST_TURNED_IN", 1, 100, 250)
        it.game.now = it.game.now + 20
        it.money(250)
        assert.equals("other +250", sources(it))
    end)
end)

describe("the ledger's time", function()
    it("counts session, today and the week from Monday", function()
        local it = boot({
            saved = {
                characters = {
                    ["Player-1-A"] = character({
                        name = "Tester",
                        days = {
                            ["2026-12-30"] = { earned = { loot = 10 }, spent = {} },
                            ["2026-12-28"] = { earned = { loot = 5 }, spent = { repair = 2 } }, -- Monday
                            ["2026-12-27"] = { earned = { loot = 1000 }, spent = {} },
                        },
                    }),
                },
            },
        })
        it.money(3)
        local L = it.IB.Ledger
        assert.equals(3, L.Span("session").earned)
        assert.equals(13, L.Span("today").earned)
        assert.equals(18, L.Span("week").earned)
        assert.equals(16, L.Span("week").net)
    end)

    it("adds all characters up when asked", function()
        local it = boot({
            saved = {
                characters = {
                    ["Player-1-B"] = character({ days = { ["2026-12-30"] = { earned = { loot = 10 }, spent = {} } } }),
                },
            },
        })
        it.money(3)
        assert.equals(3, it.IB.Ledger.Span("today").earned)
        assert.equals(13, it.IB.Ledger.Span("today", true).earned)
    end)

    it("keeps 90 days", function()
        local days = { ["2026-10-02"] = { earned = { loot = 1 } }, ["2026-10-01"] = { earned = { loot = 1 } } }
        local it = boot({ saved = { characters = { ["Player-1-A"] = character({ days = days }) } } })
        local kept = it.IB.Ledger.Mine().days
        assert.is_true(kept["2026-10-02"] ~= nil)
        assert.equals(nil, kept["2026-10-01"])
    end)

    it("keeps the session over a reload and starts a new one at a login", function()
        local it = boot()
        it.money(12)
        local saved = it.session:logout().LustreLedgerDB
        local again = boot({
            saved = saved,
            stay = true,
            setup = function(game)
                game.money = 20157
            end,
        })
        again.session:fire("PLAYER_ENTERING_WORLD", false, true)
        assert.equals(12, again.IB.Ledger.Span("session").earned)
        local login = boot({ saved = saved })
        assert.equals(0, login.IB.Ledger.Span("session").earned)
        assert.equals(12, login.IB.Ledger.Span("today").earned)
    end)

    it("does not count what changed while Lustre was not there", function()
        local it = boot({ saved = { characters = { ["Player-1-A"] = character({ name = "Tester", money = 5 }) } } })
        assert.equals("", sources(it, "today"))
        assert.equals(20145, it.IB.Ledger.Mine().money)
    end)

    it("keeps the session while the bar is away for a moment, and calls the gap Other", function()
        local it = boot()
        it.game.now = it.game.now + 4000 -- nothing happened for an hour
        it.IB.Set("on", false)
        it.session:flush()
        it.game.money = it.game.money + 5
        it.session:fire("PLAYER_MONEY")
        it.session:flush()
        it.IB.Set("on", true)
        it.session:flush()
        assert.equals("other +5", sources(it))
    end)

    it("is silent while the bar is off, hooks included", function()
        local it = boot()
        it.IB.Set("on", false)
        it.session:flush()
        for _, event in ipairs({ "PLAYER_MONEY", "LOOT_OPENED", "MAIL_INBOX_UPDATE", "PLAYER_LOGOUT" }) do
            assert.equals(nil, next(it.world.events[event] or {}))
        end
        it.env.RepairAllItems()
        it.IB.Set("on", true)
        it.session:flush()
        it.money(-5)
        assert.equals("other -5", sources(it))
    end)

    it("writes down what still waits at logout", function()
        local it = boot()
        it.game.money = it.game.money + 9
        it.session:fire("PLAYER_MONEY")
        local saved = it.session:logout().LustreLedgerDB
        assert.equals(9, saved.characters["Player-1-A"].days["2026-12-30"].earned.other)
        assert.equals(20154, saved.characters["Player-1-A"].money)
    end)
end)

describe("damaged saved data", function()
    it("starts again from something that is no table, and says so", function()
        local it = boot({ saved = "broken" })
        it.money(4)
        assert.equals("other +4", sources(it))
        assert.equals(1, #it.seen)
    end)

    it("keeps what makes sense and drops the rest", function()
        local it = boot({
            saved = {
                characters = {
                    ["Player-1-A"] = {
                        name = "Tester",
                        money = "much",
                        session = 5,
                        days = {
                            ["2026-12-30"] = { earned = { loot = 10, quest = -5, trade = "x", odd = 3 }, spent = 7 },
                            yesterday = { earned = { loot = 1 } },
                            [3] = 4,
                        },
                    },
                    ["Player-1-B"] = { money = 5 },
                    ["Player-1-C"] = "gone",
                    [7] = character(),
                },
                tokens = { [20] = true, x = true, [21] = 4 },
                scan = { build = 7 },
            },
        })
        assert.equals("loot +10, other +3", sources(it, "today"))
        local count = 0
        for _ in pairs(it.env.LustreLedgerDB.characters) do
            count = count + 1
        end
        assert.equals(1, count)
        assert.is_true(it.IB.Ledger.Shelf().tokens[20])
        assert.equals(nil, it.IB.Ledger.Shelf().tokens[21])
        assert.equals(0, #it.seen)
    end)
end)

describe("the ledger with secret money", function()
    it("waits, and counts on from the last number it saw", function()
        local it = boot()
        local real = it.game.money
        it.game.money = Harness.secret(1)
        it.session:fire("PLAYER_MONEY")
        it.session:flush()
        assert.equals("2g 1s 45c", it.bar("currency"))
        it.game.money = real
        it.money(6)
        assert.equals("other +6", sources(it))
        assert.equals(0, #it.seen)
    end)
end)

describe("characters", function()
    local function syndicator(env)
        local known = {
            ["Other-TestRealm"] = { "Other", "Test Realm", "MAGE", 99999 },
            ["New-TestRealm"] = { "New", "Test Realm", "ROGUE", 700 },
        }
        env.Syndicator = {
            API = {
                GetAllCharacters = function()
                    return { "Other-TestRealm", "New-TestRealm", "Broken" }
                end,
                GetByCharacterFullName = function(name)
                    local one = known[name]
                    return one
                        and { money = one[4], details = { character = one[1], realm = one[2], className = one[3] } }
                end,
            },
        }
    end

    it("lists ours first of all, adds those a helper knows, and sums up", function()
        local it = boot({
            saved = { characters = { ["Player-1-B"] = character() } },
            setup = function(_, env)
                syndicator(env)
            end,
        })
        local list, total = it.IB.Ledger.Characters()
        assert.equals(3, #list)
        assert.equals("Tester", list[1].name)
        assert.equals("New", list[2].name)
        assert.equals("Syndicator", list[2].from)
        assert.equals(500, list[3].money) -- ours, not the 99999 of the helper
        assert.equals(20145 + 700 + 500, total)
        has(it.tip("currency"), "From Syndicator.")
    end)

    it("leaves out one whose gold was never read, and lets a helper tell it", function()
        local saved = { characters = { ["Player-1-B"] = character({ money = 0, seen = 0 }) } }
        local list, total = boot({ saved = saved }).IB.Ledger.Characters()
        assert.equals(1, #list)
        assert.equals(20145, total)
        saved = { characters = { ["Player-1-B"] = character({ money = 0, seen = 0 }) } }
        list, total = boot({
            saved = saved,
            setup = function(_, env)
                syndicator(env)
            end,
        }).IB.Ledger.Characters()
        assert.equals(3, #list)
        assert.equals(99999, list[1].money)
        assert.equals(20145 + 99999 + 700, total)
    end)

    it("saves the gold with the first record, also when only the mail asks for one", function()
        local it = Goods.boot({ items = { "Mail" }, on = { "mail" } })
        it.session:fire("MAIL_INBOX_UPDATE")
        it.session:flush()
        local saved = it.session:logout().LustreLedgerDB
        assert.equals(20145, saved.characters["Player-1-A"].money)
        assert.is_true(saved.characters["Player-1-A"].seen > 0)
    end)

    it("names the helper when there is none", function()
        local it = boot()
        has(it.tip("currency"), "Syndicator shows more here")
    end)
end)

describe("a helper that is not ready", function()
    it("is named by what is missing, and by its own name once it is there", function()
        local it = boot()
        local _, name = it.IB.Helper("prices")
        assert.equals("DaylightUI's Auction House module", name)
        local function first()
            for _, kind in ipairs(it.IB.Helpers()) do
                if kind.kind == "prices" then
                    return kind.helpers[1]
                end
            end
        end
        assert.equals("DaylightUI", first().name)
        assert.equals("DaylightUI's Auction House module", first().missing)
        it.ns.DUI.AuctionPrices = { Item = function() end }
        assert.equals("DaylightUI", it.IB.Helper("prices").name)
        assert.is_true(first().used)
        _, name = it.IB.Helper("characters")
        assert.equals("Syndicator", name) -- one without the field
    end)

    it("promises only what is shown", function()
        for _, kind in ipairs(boot().IB.Helpers()) do
            if kind.kind == "characters" then
                assert.equals("Gold of characters Lustre has not seen yet", kind.adds)
            end
        end
    end)
end)

describe("prices", function()
    it("asks DaylightUI first, then Glowey's Recipes, then Auctionator, and drops odd answers", function()
        local it = boot()
        local IB, env = it.IB, it.env
        assert.equals(nil, IB.Ask("prices", 5))
        env.Auctionator = {
            API = {
                v1 = {
                    GetAuctionPriceByItemID = function(who, id)
                        return who == "Lustre" and id * 10
                    end,
                },
            },
        }
        assert.equals(50, IB.Ask("prices", 5))
        env.DaylightRecipes = {
            API = {
                Price = function(id)
                    return id * 20
                end,
            },
        }
        assert.equals(100, IB.Ask("prices", 5))
        it.ns.DUI.AuctionPrices = {
            Item = function()
                return "dear"
            end,
        }
        assert.equals("DaylightUI", IB.Helper("prices").name)
        assert.equals(nil, IB.Ask("prices", 5)) -- answers are never mixed
    end)

    it("come from the AddOn DaylightUI's Professions page names, unless the player picks another", function()
        local it = boot()
        local IB, env = it.IB, it.env
        it.fake.addScope("Professions", { profitPrices = "auctionator" })
        it.ns.DUI.AuctionPrices = {
            Item = function()
                return 7
            end,
        }
        assert.equals("DaylightUI", IB.Helper("prices").name) -- Auctionator is not on
        env.Auctionator = {
            API = {
                v1 = {
                    GetAuctionPriceByItemID = function()
                        return 9
                    end,
                },
            },
        }
        assert.equals(9, IB.Ask("prices", 5))
        IB.Set("helpers.prices", "daylight")
        assert.equals(7, IB.Ask("prices", 5))
        IB.Set("helpers.prices", "glowey") -- picked, but not on: as if nothing was picked
        assert.equals(9, IB.Ask("prices", 5))
        it.ns.DUI:Set("Professions", "profitPrices", "daylight")
        assert.equals(7, IB.Ask("prices", 5))
        assert.equals(0, #it.seen)
    end)
end)
