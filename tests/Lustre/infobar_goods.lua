-- A small game for the specs of the ledger and the items about goods: money, bags, currencies, a vendor, letters.
--   local Goods = dofile("tests/Lustre/infobar_goods.lua")(Harness)
--   local it = Goods.boot({ items = { "Currency" }, on = { "currency" }, setup = function(game, env) end })
-- page = true adds the options page as it.page (tests/stubs/pages.lua).
-- it.game is what the fakes read; change it, then fire an event with it.session:fire(...).
local Goods = {}
local Info

local FILES = { "Prices", "Characters", "Ledger" }

local function run(it, file)
    local chunk = assert(loadfile("addons/Lustre/InfoBar/" .. file .. ".lua"))
    setfenv(chunk, it.env)
    chunk("Lustre", it.ns)
end

-- An item in a slot: { id, count, bound }. What it is stands in game.items[id].
local function install(env, game)
    env.GetTime = function()
        return game.now
    end
    env.time = function()
        return game.clock + game.now
    end
    env.UnitGUID = function()
        return game.guid
    end
    env.UnitName = function()
        return game.name
    end
    env.GetMoney = function()
        return game.money
    end
    env.BreakUpLargeNumbers = function(n)
        local text = tostring(n)
        return (text:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
    end
    env.C_Item = {
        GetItemInfo = function(id)
            local one = game.items[id]
            if one and not one.late then
                return one.name, nil, one.quality or 1, 1, 1, "", "", one.stack or 1, "", one.icon or 1, one.sells or 0
            end
        end,
        RequestLoadItemDataByID = function(id)
            game.requested[#game.requested + 1] = id
        end,
        GetItemCount = function(id, bank)
            local n = bank and (game.bank[id] or 0) or 0
            for _, slots in pairs(game.bags) do
                for _, slot in pairs(slots) do
                    n = n + (type(slot) == "table" and slot[1] == id and (slot[2] or 1) or 0)
                end
            end
            return n
        end,
        GetItemQualityColor = function(quality)
            return quality / 10, 1, 1, ""
        end,
    }
    env.C_Container = {
        GetContainerNumSlots = function(bag)
            return game.bags[bag] and game.bags[bag].size or 0
        end,
        GetContainerNumFreeSlots = function(bag)
            local free = game.bags[bag].size
            for key in pairs(game.bags[bag]) do
                free = free - (type(key) == "number" and 1 or 0)
            end
            return free, game.bags[bag].family or 0
        end,
        GetBagName = function(bag)
            return game.bags[bag].name
        end,
        ContainerIDToInventoryID = function(bag)
            return 30 + bag
        end,
        GetContainerItemInfo = function(bag, slot)
            local one = game.bags[bag] and game.bags[bag][slot]
            if one then
                local what = game.items[one[1]] or {}
                return {
                    itemID = one[1],
                    stackCount = one[2] or 1,
                    isBound = one[3] == true,
                    itemName = what.name,
                    iconFileID = 7,
                    quality = what.quality or 1,
                    hasNoValue = (what.sells or 0) == 0,
                }
            end
        end,
        GetItemCooldown = function()
            return unpack(game.cooldown)
        end,
    }
    env.C_CurrencyInfo = {
        GetCurrencyInfo = function(id)
            game.lookups = game.lookups + 1
            return game.currencies[id]
        end,
        GetCurrencyListSize = function()
            return #game.list
        end,
        GetCurrencyListInfo = function(i)
            return game.list[i]
        end,
        GetFactionGrantedByCurrency = function(id)
            return game.factions[id]
        end,
    }
    env.C_MerchantFrame = {
        GetMerchantCurrencies = function()
            return game.vendorCurrencies
        end,
    }
    env.GetMerchantNumItems = function()
        return #game.costs
    end
    env.GetMerchantItemCostInfo = function()
        return 1
    end
    env.GetMerchantItemCostItem = function(i)
        return 1, 1, game.costs[i]
    end
    env.GetRepairAllCost = function()
        return game.repair, game.repair > 0
    end
    env.RepairAllItems = function() end
    env.GetInboxNumItems = function()
        return #game.letters, #game.letters
    end
    env.GetInboxHeaderInfo = function(i)
        local one = game.letters[i]
        return 1, 1, one.sender, one.subject or "", one.money or 0, 0, one.days or 30
    end
    env.GetInboxInvoiceInfo = function(i)
        return game.letters[i].invoice
    end
    env.TakeInboxMoney = function(i)
        table.remove(game.letters, i)
    end
    env.AutoLootMailItem = env.TakeInboxMoney
    env.SendMail = function() end
    env.HasNewMail = function()
        return game.newMail
    end
    env.GetLatestThreeSenders = function()
        return unpack(game.senders)
    end
    env.GetBindLocation = function()
        return game.inn
    end
    env.GetInventoryItemDurability = function(slot)
        if game.worn[slot] then
            return game.worn[slot][1], game.worn[slot][2]
        end
    end
    env.GetInventoryItemLink = function(_, slot)
        return game.worn[slot] and "|Hitem:1|h[Piece " .. slot .. "]|h"
    end
    env.GetInventoryItemQuality = function()
        return 2
    end
    env.GetInventoryItemTexture = function()
        return 5
    end
    env.C_TooltipInfo = {
        GetInventoryItem = function(_, slot)
            return { repairCost = game.worn[slot][3] }
        end,
    }
    env.Enum.PlayerInteractionType = { Merchant = 5, TaxiNode = 6, MailInfo = 17 }
end

function Goods.boot(opts)
    local game = {
        now = 1000,
        clock = os.time({ year = 2026, month = 12, day = 30, hour = 15 }), -- a Wednesday
        guid = "Player-1-A",
        name = "Tester",
        money = 20145,
        items = {},
        requested = {},
        bank = {},
        bags = { [0] = { size = 16, name = "Backpack" } },
        currencies = {},
        list = {},
        factions = {},
        lookups = 0,
        vendorCurrencies = {},
        costs = {},
        repair = 0,
        letters = {},
        senders = {},
        worn = {},
        cooldown = { 0, 0, 1 },
        inn = "Goldshire",
    }
    local places = {}
    for i, id in ipairs(opts.on or {}) do
        places[i] = id
    end
    local it
    it = Info.boot({
        infoBar = Info.saved({ b1 = { s1 = places } }),
        before = function(_, booted)
            it = booted
            install(it.env, game)
            it.env.LustreLedgerDB = opts.saved
            if opts.setup then
                opts.setup(game, it.env)
            end
            for _, file in ipairs(FILES) do
                run(it, file)
            end
            for _, file in ipairs(opts.items or {}) do
                run(it, "Items/" .. file)
            end
            if opts.page then
                run(it, "Page")
            end
        end,
    })
    it.game = game
    if opts.page then
        it.page = dofile("tests/stubs/pages.lua").open(it.session, it.dui, "Lustre.infobar")
    end
    if not opts.stay then
        it.session:fire("PLAYER_ENTERING_WORLD", true, false)
        it.session:flush()
    end

    --- Money changes by that much; around is run between the change and the moment the ledger decides.
    function it.money(diff, around)
        game.money = game.money + diff
        it.session:fire("PLAYER_MONEY")
        if around then
            around()
        end
        it.session:flush()
    end
    --- What the bar shows for an item, without color codes: "2g | 1s".
    function it.bar(id)
        local out = {}
        for i, cell in ipairs((it.IB.Read(id))) do
            out[i] = tostring(cell.text)
        end
        return Goods.plain(table.concat(out, " | "))
    end
    --- The tooltip of an item, as text.
    function it.tip(id)
        local item = it.IB.Item(id)
        it.IB.Tip.Show(Info.frame(it, id), item, item.get, false)
        return it.shown()
    end
    --- What the tooltip says now. A secret is "(secret)".
    function it.shown()
        local out = {}
        for i, line in ipairs(it.env.GameTooltip._lines or {}) do
            local sides = {}
            for _, side in ipairs({ "left", "right" }) do
                local value = line[side]
                if value ~= nil then
                    sides[#sides + 1] = it.env.issecretvalue(value) and "(secret)" or tostring(value)
                end
            end
            out[i] = table.concat(sides, " | ")
        end
        return Goods.plain(table.concat(out, "\n"))
    end
    return it
end

--- A text without its colors and pictures.
function Goods.plain(text)
    return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t ", ""):gsub("|A.-|a ", ""))
end

--- What the ledger says for a span, as "loot +5, vendor -3".
function Goods.sources(it, span)
    local out = {}
    for i, one in ipairs(it.IB.Ledger.Span(span or "session").sources) do
        out[i] = one.id .. (one.earned > 0 and " +" .. one.earned or "") .. (one.spent > 0 and " -" .. one.spent or "")
    end
    return table.concat(out, ", ")
end

return function(harness)
    Info = dofile("tests/Lustre/infobar.lua")(harness)
    return Goods
end
