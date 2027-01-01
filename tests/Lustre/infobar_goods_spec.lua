-- The Info Bar's items about goods: Currency, Bags, Durability, Mail and Hearthstone (InfoBar/Items/).
local Goods = dofile("tests/Lustre/infobar_goods.lua")(Harness)

local function has(text, part)
    if not string.find(text, part, 1, true) then
        error("not found: " .. part .. "\nin:\n" .. text, 2)
    end
end

local function hasNot(text, part)
    if string.find(text, part, 1, true) then
        error("should not be there: " .. part .. "\nin:\n" .. text, 2)
    end
end

local function before(text, one, other)
    has(text, one)
    has(text, other)
    assert.is_true(text:find(one, 1, true) < text:find(other, 1, true))
end

local function currency(name, quantity, more)
    local out = {
        name = name,
        quantity = quantity or 0,
        maxQuantity = 0,
        iconFileID = 9,
        description = "Spent somewhere",
        discovered = false,
    }
    for key, value in pairs(more or {}) do
        out[key] = value
    end
    return out
end

local function boot(file, id, setup, saved)
    return Goods.boot({ items = { file }, on = { id }, setup = setup, saved = saved })
end

describe("money as text", function()
    it("leaves out nothing but zeros, and only small change when short", function()
        local text = boot("Currency", "currency").IB.MoneyText
        local function plain(copper, how)
            how = how or {}
            how.plain = true
            return text(copper, how)
        end
        assert.equals("0c", plain(0))
        assert.equals("2g 1s 45c", plain(20145))
        assert.equals("1,234g 5c", plain(12340005))
        assert.equals("-3s", plain(-300))
        assert.equals("2g 1s", plain(20145, { short = true }))
        assert.equals("45c", plain(45, { short = true }))
        assert.equals("1,234g", plain(12345678, { short = true }))
        assert.equals("+5c", plain(5, { plus = true }))
    end)
end)

describe("the Currency item on the bar", function()
    it("shows text or a coin before each number, with or without copper", function()
        local it = boot("Currency", "currency")
        assert.equals("2g 1s 45c", it.bar("currency"))
        it.IB.ItemSet("currency", "copper", false)
        assert.equals("2g 1s", it.bar("currency"))
        it.IB.ItemSet("currency", "coins", true)
        local cells = it.IB.Read("currency")
        assert.equals("gold", cells[1].icon)
        assert.equals("silver", cells[2].icon)
        assert.equals(nil, cells[3])
        it.game.money = 45 -- all the player has is never hidden
        assert.equals("45", it.bar("currency"))
    end)

    it("puts gold, silver and copper below each other on an upright bar", function()
        local it = boot("Currency", "currency")
        it.IB.Set("bars.b1.place", "left")
        assert.equals("2g | 1s | 45c", it.bar("currency"))
        it.IB.ItemSet("currency", "copper", false)
        assert.equals("2g | 1s", it.bar("currency"))
        it.game.money = 30000
        assert.equals("3g", it.bar("currency"))
        it.game.money = 0
        assert.equals("0c", it.bar("currency"))
        it.IB.Set("bars.b1.place", "bottom")
        it.game.money = 20145
        assert.equals("2g 1s", it.bar("currency"))
    end)
end)

describe("the Currency tooltip", function()
    it("tells the gold and where it came from, and a click turns to the next span", function()
        local it = boot("Currency", "currency")
        it.session:fire("MERCHANT_SHOW")
        it.money(300)
        it.money(-100)
        local text = it.tip("currency")
        has(text, "This session | +3s  -1s  = 2s")
        has(text, "Where from and where to, today")
        has(text, "Vendors | +3s  -1s")
        hasNot(text, "Other:")
        it.IB.Item("currency").click("LeftButton")
        has(it.tip("currency"), "Where from and where to, this week")
    end)

    it("says so when a source is not known", function()
        local it = boot("Currency", "currency")
        it.money(300)
        has(it.tip("currency"), "Other: the game does not say")
    end)

    it("lists what the player has first, then the others, with their cap", function()
        local it = boot("Currency", "currency", function(game)
            game.list = {
                { name = "Header", isHeader = true, currencyID = 0 },
                currency("Empty", 0, { currencyID = 3 }),
                currency("Honor", 1200, { currencyID = 4, maxQuantity = 15000 }),
            }
            game.currencies = { [3] = game.list[2], [4] = game.list[3], [900] = currency("Never met") }
        end)
        has(it.tip("currency"), "Looking for more")
        it.session:flush(300)
        local text = it.shown() -- filled again by itself
        has(text, "Honor | 1,200 / 15,000")
        before(text, "Honor", "Empty")
        before(text, "Empty", "Never met")
        hasNot(text, "Header")
        hasNot(text, "Looking for more")
        local _, count = text:gsub("Honor", "")
        assert.equals(1, count)
    end)

    it("does not look before the first hover, only some in a frame, and once for a game build", function()
        local it = boot("Currency", "currency")
        it.session:flush(300)
        assert.equals(0, it.game.lookups)
        it.tip("currency")
        it.session:flush(1)
        assert.is_true(it.game.lookups > 0 and it.game.lookups <= 50)
        it.session:flush(300)
        assert.equals(5000, it.game.lookups)
        it.tip("currency")
        it.session:flush(300)
        assert.equals(5000, it.game.lookups)
        it.env.GetBuildInfo = function()
            return "1.61.0", "80000"
        end
        it.tip("currency")
        it.session:flush(300)
        assert.equals(10000, it.game.lookups)
    end)

    it("stops looking when the bar goes, and goes on later", function()
        local it = boot("Currency", "currency")
        it.tip("currency")
        it.session:flush(1)
        it.IB.Set("on", false)
        it.session:flush(300)
        assert.is_true(it.game.lookups < 200)
        it.IB.Set("on", true)
        it.session:flush()
        it.tip("currency")
        it.session:flush(300)
        assert.equals(5000, it.game.lookups)
    end)

    it("leaves out what is no money, and the hundreds of the other game that nobody met", function()
        local it = boot("Currency", "currency", function(game)
            for id = 1, 200 do
                game.currencies[id] = currency("Retail " .. id)
            end
            game.currencies[201] = currency("Met", 0, { discovered = true })
            game.currencies[202] = currency("For a vendor")
            game.currencies[203] = currency("Reputation", 0, { discovered = true })
            game.currencies[204] = currency("Hidden", 0, { discovered = true, description = "" })
            game.currencies[205] = currency("No picture", 0, { discovered = true, iconFileID = 134400 })
            game.factions[203] = 50
            game.vendorCurrencies = { 202 }
        end)
        it.session:fire("MERCHANT_SHOW")
        it.tip("currency")
        it.session:flush(300)
        local text = it.tip("currency")
        has(text, "Met | 0")
        has(text, "For a vendor | 0")
        hasNot(text, "Retail")
        hasNot(text, "Reputation")
        hasNot(text, "Hidden")
        hasNot(text, "No picture")
        has(text, "200 more in the game's files are left out")
    end)

    it("lists every currency it found, a page at a time", function()
        local it = boot("Currency", "currency", function(game)
            for id = 1, 60 do
                game.currencies[id] = currency(string.format("Kind %02d", id), id <= 2 and 5 or 0)
            end
        end)
        it.tip("currency")
        it.session:flush(300)
        local text = it.tip("currency")
        has(text, "Kind 30 | 0")
        hasNot(text, "Kind 31")
        has(text, "1 to 30 of 60")
        has(text, "Right-click: more currencies")
        it.IB.Item("currency").click("RightButton")
        text = it.tip("currency")
        has(text, "Kind 31 | 0")
        has(text, "Kind 60 | 0")
        has(text, "31 to 60 of 60")
        hasNot(text, "Kind 30")
        it.IB.Item("currency").click("RightButton")
        has(it.tip("currency"), "Kind 01 | 5")
    end)

    it("does not offer pages for a short list", function()
        hasNot(boot("Currency", "currency").tip("currency"), "Right-click")
    end)

    it("learns marks from the bags and from what vendors ask, and shows those at zero too", function()
        local it = boot("Currency", "currency", function(game)
            game.items[77] = { name = "Some Valley Mark of Honor" }
            game.items[78] = { name = "Vendor Token" }
            game.items[79] = { name = "Linen Cloth" }
            game.bags[0][1] = { 77, 3 }
            game.bags[0][2] = { 79, 20 }
            game.bank[77] = 4
            game.costs = { "|Hitem:78:0|h[Vendor Token]|h" }
        end)
        it.session:fire("MERCHANT_SHOW")
        local text = it.tip("currency")
        has(text, "Some Valley Mark of Honor | 7 (4 in the bank)")
        before(text, "Mark of Honor", "Vendor Token | 0")
        hasNot(text, "Linen")
        it.game.bags[0][1], it.game.bank[77] = nil, nil
        has(it.tip("currency"), "Some Valley Mark of Honor | 0")
    end)

    it("shows marks and tokens the player never met, once the game's name says what they are", function()
        local it = boot("Currency", "currency", function(game)
            game.items[20558] = { name = "Warsong Gulch Mark of Honor" }
            game.items[21100] = { name = "Coin of Ancestry" }
            game.items[21815] = { name = "Something else now" }
        end)
        local text = it.tip("currency")
        has(text, "Warsong Gulch Mark of Honor | 0")
        has(text, "Coin of Ancestry | 0")
        hasNot(text, "Something else now")
        assert.are.same({}, it.IB.Ledger.Shelf().tokens) -- known by heart, not saved
    end)

    it("asks for an item the game has not loaded, but not without end", function()
        local it = boot("Currency", "currency", function(game)
            game.items[78] = { name = "Vendor Token", late = true }
        end, { tokens = { [78] = true } })
        it.tip("currency")
        it.session:flush(400)
        for _ = 1, 10 do
            it.tip("currency")
            it.session:flush(5)
        end
        local asked = 0
        for _, id in ipairs(it.game.requested) do
            asked = asked + (id == 78 and 1 or 0)
        end
        assert.equals(3, asked)
        it.game.items[78].late = false
        has(it.tip("currency"), "Vendor Token | 0")
    end)

    it("shows a secret amount without looking at it", function()
        local it = boot("Currency", "currency", function(game)
            game.list = { currency("Hush", Harness.secret(5), { currencyID = 4 }) }
        end)
        has(it.tip("currency"), "Hush | (secret)")
        assert.equals(0, #it.seen)
    end)
end)

describe("the Currency options", function()
    local function open(characters)
        local it = Goods.boot({
            items = { "Currency" },
            on = { "currency" },
            page = true,
            saved = { characters = characters },
        })
        it.session:script(it.page.row("Settings for").control, "OnClick")
        it.fake.menu.pick("item:currency")
        it.session:flush()
        it.page.refresh()
        return it
    end
    local PICK, GO = "A character you no longer have", "Take it out of the list"

    it("take a character out, after it was picked and the button pressed", function()
        local it = open({
            ["Player-1-B"] = { name = "Zed", realm = "Test Realm", money = 500, seen = 1 },
            ["Player-1-C"] = { name = "Gone", realm = "Elsewhere", money = 700, seen = 1 },
        })
        assert.equals(nil, it.page.row(GO))
        it.session:script(it.page.row(PICK).control, "OnClick")
        local menu = it.fake.menu
        assert.are.same({ "", "Player-1-C", "Player-1-B" }, menu.keys)
        assert.equals("Gone (Elsewhere)", menu.values["Player-1-C"])
        menu.pick("Player-1-C")
        it.page.refresh()
        assert.is_true(it.IB.Ledger.Shelf().characters["Player-1-C"] ~= nil) -- picked is not gone
        assert.is_true(it.page.row(GO).item.confirm)
        it.page.click(GO)
        assert.equals(nil, it.IB.Ledger.Shelf().characters["Player-1-C"])
        assert.is_true(it.IB.Ledger.Shelf().characters["Player-1-B"] ~= nil)
        assert.equals(nil, it.page.row(GO))
        local text = it.tip("currency")
        hasNot(text, "Gone")
        has(text, "Together | 2g 6s")
        assert.are.same({}, it.seen)
    end)

    it("do not offer it while there is no other character", function()
        assert.equals(nil, open({}).page.row(PICK))
    end)
end)

describe("the Bags item", function()
    local function full(game)
        game.items = {
            [1] = { name = "Broken Fang", quality = 0, sells = 6, stack = 5 },
            [2] = { name = "Ruined Pelt", quality = 0, sells = 50, stack = 5 },
            [3] = { name = "Linen Cloth", sells = 13, stack = 20 },
            [4] = { name = "Bound Ring", quality = 2, sells = 100 },
        }
        game.bags = {
            [0] = { size = 6, name = "Backpack", { 1, 3 }, { 2, 5 }, { 3, 12 }, { 3, 5 }, { 3, 2 } },
            [1] = { size = 1, name = "Small Pouch", { 4, 1, true } },
            [2] = { size = 8, name = "Quiver", family = 1 },
        }
    end

    it("counts the bags anything goes into, and warns when they get full", function()
        local it = boot("Bags", "bags", full)
        assert.equals("1/7", it.bar("bags"))
        assert.equals("WARN", it.IB.Read("bags")[1].color)
        it.IB.ItemSet("bags", "style", "used")
        assert.equals("6/7", it.bar("bags"))
        it.IB.ItemSet("bags", "style", "left")
        it.game.bags[0][6] = { 3, 1 }
        assert.equals("0", it.bar("bags"))
        assert.equals("BAD", it.IB.Read("bags")[1].color)
    end)

    it("tells each bag, the special ones apart", function()
        local text = boot("Bags", "bags", full).tip("bags")
        has(text, "Bags | 1 of 7 free")
        has(text, "Backpack | 1 of 6 free")
        has(text, "Small Pouch | full, 1 slot")
        before(text, "Special bags", "Quiver | 8 of 8 free")
    end)

    it("tells how to make room", function()
        local text = boot("Bags", "bags", full).tip("bags")
        has(text, "2 slots, a vendor pays | 2s 68c")
        has(text, "Worth the least: Broken Fang x3 | 18c")
        has(text, "Linen Cloth x19 | 3 slots")
        has(text, "Full stacks would free 2 slots.")
        hasNot(text, "Broken Fang x3 | 1 slot")
    end)

    it("says nothing of full stacks while it does not know every item", function()
        local it = boot("Bags", "bags", full)
        it.game.items[3].late = true
        hasNot(it.tip("bags"), "Full stacks")
        assert.equals(3, it.game.requested[1])
    end)

    it("tells what can be sold at the Auction House, less the cut, and who says so", function()
        local it = boot("Bags", "bags", full)
        has(it.tip("bags"), "DaylightUI's Auction House module shows more here")
        it.env.MainMenuBarBackpackButton = {}
        it.session:setCombat(true)
        has(it.tip("bags"), "Click: open your bags (after combat)")
        it.session:setCombat(false)
        it.env.Auctionator = {
            API = {
                v1 = {
                    GetAuctionPriceByItemID = function()
                        return 100
                    end,
                },
            },
        }
        local text = it.tip("bags")
        has(text, "All you could sell, less the 5% cut | 18s 5c") -- 19 cloth; not the ring, not the gray
        has(text, "From Auctionator.")
    end)

    it("lets the game's own button open them", function()
        local it = boot("Bags", "bags", full)
        assert.equals(nil, it.IB.Item("bags").secure())
        it.env.MainMenuBarBackpackButton = {}
        assert.equals("/click MainMenuBarBackpackButton", it.IB.Item("bags").secure().macrotext1)
        assert.equals(nil, it.IB.Item("bags").click)
    end)

    it("stands secret numbers", function()
        local it = boot("Bags", "bags", full)
        it.env.C_Container.GetContainerNumFreeSlots = function()
            return Harness.secret(3), Harness.secret(0)
        end
        it.bar("bags")
        it.tip("bags")
        assert.equals(0, #it.seen)
    end)
end)

describe("the Durability item", function()
    local function worn(game)
        game.worn = { [1] = { 40, 50 }, [5] = { 0, 100 }, [16] = { 99.9, 100 }, [4] = { 0, 0 } }
    end

    it("shows the worst or the average", function()
        local it = boot("Durability", "durability", worn)
        assert.equals("0%", it.bar("durability"))
        assert.equals("BAD", it.IB.Read("durability")[1].color)
        it.IB.ItemSet("durability", "average", true)
        assert.equals("59%", it.bar("durability"))
        it.game.worn = {}
        assert.equals("-", it.bar("durability"))
    end)

    it("lists the worst first and never calls a damaged piece whole", function()
        local text = boot("Durability", "durability", worn).tip("durability")
        has(text, "Piece 5 | broken")
        before(text, "Piece 5", "Piece 1 | 80%")
        before(text, "Piece 1 | 80%", "Piece 16 | 99%")
        hasNot(text, "Piece 4")
    end)

    it("tells the repair cost only when it is known", function()
        local it = boot("Durability", "durability", worn)
        it.game.worn[5][3] = 70 -- the others say nothing: a sum would be too low
        has(it.tip("durability"), "A vendor who repairs tells what it costs")
        it.game.repair = 20200
        it.session:fire("MERCHANT_SHOW")
        local text = it.tip("durability")
        has(text, "Repair, at your last visit to a vendor | 2g 2s")
        has(text, "more than you have")
        it.game.worn[1][3], it.game.worn[16][3] = 20, 10
        has(it.tip("durability"), "Repair | 1s")
        it.game.worn = { [1] = { 50, 50 } }
        it.session:fire("UPDATE_INVENTORY_DURABILITY")
        it.session:flush()
        it.game.worn = { [1] = { 20, 50 } }
        has(it.tip("durability"), "A vendor who repairs tells what it costs") -- the old price is no longer true
    end)

    it("asks the vendor again after each repair while the window is open", function()
        local it = boot("Durability", "durability", worn)
        it.game.repair = 5000
        it.session:fire("MERCHANT_SHOW")
        it.game.repair = 1000
        it.session:fire("UPDATE_INVENTORY_DURABILITY")
        it.session:flush()
        it.session:fire("MERCHANT_CLOSED")
        has(it.tip("durability"), "Repair, at your last visit to a vendor | 10s")
        it.game.repair = 7000 -- away from a vendor it means nothing
        it.session:fire("UPDATE_INVENTORY_DURABILITY")
        it.session:flush()
        has(it.tip("durability"), "Repair, at your last visit to a vendor | 10s")
        it.game.repair = 0 -- a vendor who does not repair
        it.session:fire("MERCHANT_SHOW")
        it.session:fire("PLAYER_EQUIPMENT_CHANGED")
        it.session:flush()
        has(it.tip("durability"), "Repair, at your last visit to a vendor | 10s")
    end)

    it("keeps the last number while the game hides it", function()
        local it = boot("Durability", "durability", worn)
        assert.equals("0%", it.bar("durability"))
        it.game.worn[5] = { Harness.secret(1), 100 }
        assert.equals("0%", it.bar("durability"))
        has(it.tip("durability"), "does not show it")
        assert.equals(0, #it.seen)
    end)
end)

describe("the Mail item", function()
    it("keeps this character's gold up to date for the others, also without the Currency item", function()
        local it = boot("Mail", "mail")
        it.IB.Ledger.Mine()
        it.game.money = 777000
        assert.equals(777000, it.session:logout().LustreLedgerDB.characters["Player-1-A"].money)
    end)

    it("tells new mail and who it is from", function()
        local it = boot("Mail", "mail")
        assert.equals("None", it.bar("mail"))
        it.IB.ItemSet("mail", "always", false)
        assert.equals("", it.bar("mail"))
        it.game.newMail, it.game.senders = true, { "Friend", Harness.secret("Hush") }
        assert.equals("New", it.bar("mail"))
        has(it.tip("mail"), "Friend\n(secret)")
        assert.equals(0, #it.seen)
        it.game.newMail = Harness.secret(true)
        it.IB.ItemSet("mail", "always", true)
        assert.equals("?", it.bar("mail"))
    end)

    it("remembers what is left in the mailbox and when it runs out", function()
        local it = boot("Mail", "mail", nil, {
            characters = {
                ["Player-1-B"] = { name = "Other", mail = { count = 2, seen = 1, ends = 4e9 } },
                ["Player-1-C"] = { name = "Third", mail = { count = "x" } },
            },
        })
        it.game.letters = { { money = 500, days = 2.5 }, { days = 20 } }
        it.session:fire("MAIL_INBOX_UPDATE")
        it.session:flush()
        local text = it.tip("mail")
        has(text, "You | 2 letters, first runs out in 2 days")
        has(text, "Gold in it | 5s")
        has(text, "Other | 2 letters")
        hasNot(text, "Third")
    end)
end)

describe("the Hearthstone item", function()
    local function stone(game)
        game.items[6948] = { name = "Hearthstone" }
        game.bags[0][1] = { 6948 }
    end
    local function ticking(it)
        local n = 0
        for _, ticker in ipairs(it.world.tickers or {}) do
            n = n + (ticker.cancelled and 0 or 1)
        end
        return n
    end

    it("shows the inn, and the time only while it cools down", function()
        local it = boot("Hearthstone", "hearthstone", stone)
        assert.equals("Goldshire", it.bar("hearthstone"))
        assert.equals(0, ticking(it))
        it.game.cooldown = { 900, 1800, 1 }
        it.session:fire("BAG_UPDATE_COOLDOWN")
        it.session:flush()
        assert.equals("Goldshire | 29 min", it.bar("hearthstone"))
        assert.equals(1, ticking(it))
        has(it.tip("hearthstone"), "Ready at")
        it.game.now, it.game.cooldown = 2700, { 0, 0, 1 }
        it.session:fire("BAG_UPDATE_COOLDOWN")
        it.session:flush()
        assert.equals("Goldshire", it.bar("hearthstone"))
        assert.equals(0, ticking(it))
    end)

    it("gives the inn and the time a line each on an upright bar", function()
        local it = boot("Hearthstone", "hearthstone", stone)
        it.IB.Set("bars.b1.place", "left")
        it.game.inn = "The Crossroads"
        it.game.cooldown = { 900, 1800, 1 }
        assert.equals("The Crossroads | 29 min", it.bar("hearthstone"))
    end)

    it("does not take the pause after a spell for its cooldown, nor lose its own to one", function()
        local it = boot("Hearthstone", "hearthstone", stone)
        it.game.cooldown = { 999, 1.5, 1 }
        assert.equals("Goldshire", it.bar("hearthstone"))
        it.game.cooldown = { 900, 1800, 1 }
        it.bar("hearthstone")
        it.game.cooldown = { Harness.secret(1), Harness.secret(2), 1 }
        assert.equals("Goldshire | 29 min", it.bar("hearthstone"))
        assert.equals(0, #it.seen)
    end)

    it("casts by the item's number, and only when there is one", function()
        local it = boot("Hearthstone", "hearthstone", stone)
        assert.equals("item:6948", it.IB.Item("hearthstone").secure().item1)
        has(it.tip("hearthstone"), "Click: go to Goldshire")
        it.session:setCombat(true)
        has(it.tip("hearthstone"), "Click: go to Goldshire (after combat)")
        it.game.bags[0][1] = nil
        assert.equals(nil, it.IB.Item("hearthstone").secure())
        has(it.tip("hearthstone"), "You have none with you")
    end)
end)
