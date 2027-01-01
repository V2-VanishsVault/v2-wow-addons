-- An Info Bar item (docs/plan/info-bar.md): Currency. The gold on the bar. In the tooltip: what came in and went out,
-- every currency of this game version, the marks and tokens that are items, and the gold of the other characters.
--
-- The game lists only the currencies it has shown the player. To find the others we ask it for one number after the
-- other, some in each frame, at the first hover with a new game build, and keep the answer. Its files may also hold the
-- currencies of the other World of Warcraft, and no field tells the two apart. So we count: this game has a few, the
-- other hundreds. Up to FEW of them all count. With more, only those the player has met or a vendor takes do. The
-- tooltip lists those that count, LINES at a time: a right-click turns the page.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar
local L = IB.Ledger

local LAST, STEP = 5000, 40 -- the last number asked for (Blizzard's files name up to 3485); how many a frame
local FEW = 60
local LINES = 30 -- currencies on one page of the tooltip
local MOST_TOKENS = 80
local BAGS = 5 -- the last bag, the one for reagents
local NO_ICON = 134400 -- the question mark

local SPANS = { "session", "today", "week" }
local SPAN_NAMES = { session = "this session", today = "today", week = "this week" }

-- Items the game counts as things, not as currencies, although they are spent like one. The numbers are those of
-- Classic; where the client is English the item's name must fit too, in case this game uses a number for another thing.
-- More are learned from the player's bags (by the English names) and from what vendors ask for.
local TOKENS = {
    20558, -- Warsong Gulch Mark of Honor
    20559, -- Arathi Basin Mark of Honor
    20560, -- Alterac Valley Mark of Honor
    21100, -- Coin of Ancestry
    23247, -- Burning Blossom
    19182, -- Darkmoon Faire Prize Ticket
    21815, -- Love Token
    22484, -- Necrotic Rune
    12844, -- Argent Dawn Valor Token
}
local TOKEN_NAMES = {
    ["Coin of Ancestry"] = true,
    ["Burning Blossom"] = true,
    ["Darkmoon Faire Prize Ticket"] = true,
    ["Love Token"] = true,
    ["Necrotic Rune"] = true,
    ["Argent Dawn Valor Token"] = true,
}

local function isToken(name)
    return type(name) == "string" and (TOKEN_NAMES[name] or string.find(name, "Mark of Honor$") ~= nil)
end

-- ---------------------------------------------------------------------------------------------
-- Currencies
-- ---------------------------------------------------------------------------------------------

local function clean(value)
    return not issecretvalue(value) and value or nil
end

local function infoOf(id)
    local info = C_CurrencyInfo.GetCurrencyInfo(id)
    if type(info) == "table" and not clean(info.isHeader) and (clean(info.name) or "") ~= "" then
        return info
    end
end

-- A currency a player could know, and not one the game counts with behind the scenes.
local function isReal(id, info)
    local icon = clean(info.iconFileID)
    if not icon or icon == 0 or icon == NO_ICON or (clean(info.description) or "") == "" then
        return false
    end
    -- One that only stands for reputation is not money.
    local grants = C_CurrencyInfo.GetFactionGrantedByCurrency
    return not (type(grants) == "function" and grants(id))
end

local function isMet(id, info)
    return clean(info.discovered) == true
        or (clean(info.quantity) or 0) > 0
        or (clean(info.totalEarned) or 0) > 0
        or L.Shelf().vendorCurrencies[id] == true
end

local function build()
    local version, number = GetBuildInfo()
    return tostring(version) .. "." .. tostring(number)
end

local search -- { next, all, met } while we look
local live = false

local look = ns.Guard("currencyError", function()
    search = nil
end)

local step
step = look(function()
    if not search or not live then
        return
    end
    search.waits = false
    local last = math.min(LAST, search.next + STEP - 1)
    for id = search.next, last do
        local info = infoOf(id)
        if info and isReal(id, info) then
            search.all[#search.all + 1] = id
            if isMet(id, info) then
                search.met[#search.met + 1] = id
            end
        end
    end
    search.next = last + 1
    if last < LAST then
        search.waits = true
        C_Timer.After(0, step)
        return
    end
    local few = #search.all <= FEW
    L.Shelf().scan = {
        build = build(),
        ids = few and search.all or search.met,
        hidden = few and 0 or #search.all - #search.met,
    }
    search = nil
    IB.Refresh("currency")
end)

-- What the search found, or nil while it runs.
local function found()
    local scan = L.Shelf().scan
    if scan and scan.build == build() then
        return scan
    elseif live and not ns.currencyError then
        search = search or { next = 1, all = {}, met = {} }
        if not search.waits then
            search.waits = true
            C_Timer.After(0, step)
        end
    end
end

local function row(info)
    local have, most = clean(info.quantity), clean(info.maxQuantity)
    local right = info.quantity -- a secret stands alone
    if type(have) == "number" then
        right = IB.Grouped(have)
        if type(most) == "number" and most > 0 then
            right = right .. " / " .. IB.Grouped(most)
        end
    end
    return {
        icon = clean(info.iconFileID),
        left = info.name,
        right = right,
        dim = have == 0,
        rightColor = have and most and most > 0 and have >= most and "WARN" or nil,
    }
end

-- Those the player has, then the others, each in the game's order and then by number; and the search's answer.
local function currencies()
    local held, empty, seen = {}, {}, {}
    local function add(id, info)
        if type(id) == "number" and not seen[id] then
            seen[id] = true
            local list = clean(info.quantity) == 0 and empty or held
            list[#list + 1] = row(info)
        end
    end
    for i = 1, clean(C_CurrencyInfo.GetCurrencyListSize()) or 0 do
        local info = C_CurrencyInfo.GetCurrencyListInfo(i)
        if type(info) == "table" and not clean(info.isHeader) then
            add(clean(info.currencyID), info)
        end
    end
    local scan = found()
    local more = {}
    for _, id in ipairs(scan and scan.ids or {}) do
        more[#more + 1] = id
    end
    for id in pairs(L.Shelf().vendorCurrencies) do
        more[#more + 1] = id
    end
    table.sort(more)
    for _, id in ipairs(more) do
        local info = not seen[id] and infoOf(id)
        if info then
            add(id, info)
        end
    end
    for _, one in ipairs(empty) do
        held[#held + 1] = one
    end
    return held, scan
end

local page, pages = 1, 1 -- of the list of currencies, as shown last

local function tipCurrencies(tip)
    local rows, scan = currencies()
    pages = math.max(1, math.ceil(#rows / LINES))
    page = math.min(page, pages)
    local first = (page - 1) * LINES + 1
    local last = math.min(#rows, first + LINES - 1)
    tip:Head("Currencies")
    for i = first, last do
        tip:Row(rows[i])
    end
    if pages > 1 then
        tip:Text(string.format("%d to %d of %d", first, last, #rows), "OFF")
        tip:Click("Right-click: more currencies")
    end
    if search then
        tip:Text("Looking for more...", "OFF")
    elseif scan and scan.hidden > 0 then
        local words = "%d more in the game's files are left out: most belong to other versions of the game."
        tip:Text(string.format(words, scan.hidden), "OFF")
    end
end

-- ---------------------------------------------------------------------------------------------
-- Marks and tokens
-- ---------------------------------------------------------------------------------------------

local function learn(id)
    local tokens, count = L.Shelf().tokens, 0
    for _ in pairs(tokens) do
        count = count + 1
    end
    if type(id) == "number" and count < MOST_TOKENS then
        tokens[id] = true
    end
end

-- What a vendor takes instead of gold.
local function askVendor()
    if type(GetMerchantNumItems) == "function" and type(GetMerchantItemCostInfo) == "function" then
        for i = 1, clean(GetMerchantNumItems()) or 0 do
            for n = 1, clean(GetMerchantItemCostInfo(i)) or 0 do
                local _, _, link, currency = GetMerchantItemCostItem(i, n)
                link = clean(link)
                if type(link) == "string" and not clean(currency) then
                    learn(tonumber(string.match(link, "item:(%d+)")))
                end
            end
        end
    end
    if type(C_MerchantFrame) == "table" and type(C_MerchantFrame.GetMerchantCurrencies) == "function" then
        local list = C_MerchantFrame.GetMerchantCurrencies()
        for _, id in ipairs(type(list) == "table" and list or {}) do
            if type(clean(id)) == "number" then
                L.Shelf().vendorCurrencies[id] = true
            end
        end
    end
end

local function askBags()
    for bag = 0, BAGS do
        for slot = 1, clean(C_Container.GetContainerNumSlots(bag)) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and isToken(clean(info.itemName)) then
                learn(clean(info.itemID))
            end
        end
    end
end

local function tokens()
    askBags()
    local out, ids = {}, IB.Copy(L.Shelf().tokens)
    local english = string.sub(GetLocale(), 1, 2) == "en"
    for _, id in ipairs(TOKENS) do
        ids[id] = ids[id] or "ours"
    end
    for id, from in pairs(ids) do
        local facts = IB.ItemFacts(id, "currency")
        if facts and (from ~= "ours" or not english or isToken(facts.name)) then
            local bags, all = clean(C_Item.GetItemCount(id)) or 0, clean(C_Item.GetItemCount(id, true)) or 0
            out[#out + 1] = {
                icon = facts.icon,
                left = facts.name,
                right = IB.Grouped(all) .. (all > bags and string.format(" (%s in the bank)", all - bags) or ""),
                dim = all == 0,
                all = all,
            }
        end
    end
    table.sort(out, function(a, b)
        if (a.all > 0) ~= (b.all > 0) then
            return a.all > 0
        end
        return a.left < b.left
    end)
    return out
end

-- ---------------------------------------------------------------------------------------------
-- The item
-- ---------------------------------------------------------------------------------------------

local GOOD, BAD = "|cff5fd35f", "|cffe8685a"

local function inAndOut(earned, spent)
    local parts = {}
    if earned > 0 then
        parts[1] = GOOD .. "+|r" .. IB.MoneyText(earned, { short = true })
    end
    if spent > 0 then
        parts[#parts + 1] = BAD .. "-|r" .. IB.MoneyText(spent, { short = true })
    end
    return parts
end

local function tipGold(tip, span)
    tip:Head("Your gold")
    for _, one in ipairs(SPANS) do
        local sums = L.Span(one)
        local parts = inAndOut(sums.earned, sums.spent)
        if #parts == 2 then
            parts[3] = "= " .. IB.MoneyText(sums.net, { short = true })
        end
        tip:Row({
            left = string.gsub(SPAN_NAMES[one], "^%l", string.upper),
            right = parts[1] and table.concat(parts, "  ") or "no change",
            dim = not parts[1],
        })
    end
    local sources, other = L.Span(span).sources, false
    local rows = {}
    for i, source in ipairs(sources) do
        rows[i] = { left = source.name, right = table.concat(inAndOut(source.earned, source.spent), "  ") }
        other = other or source.id == "other"
    end
    tip:Head("Where from and where to, " .. SPAN_NAMES[span])
    tip:List(rows, 10)
    if other then
        tip:Text("Other: the game does not say why gold changed, and nothing around it told us.", "OFF")
    end
end

local function classColor(class)
    if class then
        local ok, r, g, b = ns.Try(ns.API.ClassColor, class)
        if ok and type(r) == "number" then
            return { r, g, b }
        end
    end
end

local function bankGold()
    local account = Enum.BankType and Enum.BankType.Account
    if account and type(C_Bank) == "table" and C_Bank.CanViewBank(account) then
        return clean(C_Bank.FetchDepositedMoney(account)) or 0
    end
    return 0
end

local function tipCharacters(tip)
    local list, total = L.Characters()
    local rows, realm, from = {}, GetRealmName(), nil
    for i, one in ipairs(list) do
        rows[i] = {
            left = one.name .. (one.realm ~= "" and one.realm ~= realm and " (" .. one.realm .. ")" or ""),
            right = IB.MoneyText(one.money, { short = true }),
            color = classColor(one.class),
        }
        from = from or one.from
    end
    local bank = bankGold()
    if bank > 0 then
        rows[#rows + 1] = { left = "Account bank", right = IB.MoneyText(bank, { short = true }) }
    end
    if #rows > 1 then
        tip:Head("All your characters")
        tip:List(rows, 10)
        tip:Row({ left = "Together", right = IB.MoneyText(total + bank, { short = true }), color = "TITLE" })
        if from then
            tip:Source(from)
        end
    end
    local helper, best = IB.Helper("characters")
    if not helper then
        tip:Hint(best, "characters that have not logged in with Lustre yet")
    end
end

local function spanOf(get)
    local span = get("span")
    return SPAN_NAMES[span] and span or "today"
end

local function nextSpan(span)
    for i, one in ipairs(SPANS) do
        if one == span then
            return SPANS[i % #SPANS + 1]
        end
    end
end

local last -- the copper read last, for while the game hides it

-- ---------------------------------------------------------------------------------------------
-- Taking out a character the player no longer has
-- ---------------------------------------------------------------------------------------------

local NOBODY = { id = "", label = "Pick one" }
local leaving -- the id picked on the page

-- Every other character saved here: { id, label }.
local function others()
    local _, me = L.Mine()
    local out, realm = {}, GetRealmName()
    for id, one in pairs(L.Shelf().characters) do
        if id ~= me then
            local where = one.realm ~= "" and one.realm ~= realm and " (" .. one.realm .. ")" or ""
            out[#out + 1] = { id = id, label = one.name .. where }
        end
    end
    table.sort(out, function(a, b)
        if a.label ~= b.label then
            return a.label < b.label
        end
        return a.id < b.id
    end)
    return out
end

local function picked()
    for _, one in ipairs(others()) do
        if one.id == leaving then
            return one
        end
    end
end

-- Two rows: who, and a button of its own that does it. confirm: DaylightUI's button asks to click again.
local function forgetRows()
    return ns.PageKit.MenuRow({
        label = "A character you no longer have",
        search = "delete remove forget character gold",
        hidden = function()
            return others()[1] == nil
        end,
        choices = function()
            local out = others()
            table.insert(out, 1, NOBODY)
            return out
        end,
        current = function()
            return picked() or NOBODY
        end,
        choose = function(id)
            leaving = id
            ns.API.RefreshOptions()
        end,
    }),
        {
            type = "button",
            label = "Take it out of the list",
            desc = "Forgets the gold, the history and the mailbox of the character you picked. It cannot be undone.",
            confirm = true,
            hidden = function()
                return picked() == nil
            end,
            func = function()
                local one = picked()
                leaving = nil
                if one then
                    L.Forget(one.id)
                    IB.RefreshAll()
                end
                ns.API.RefreshOptions()
            end,
        }
end

IB.Register({
    id = "currency",
    name = "Currency",
    label = "Gold",
    icon = "coin",
    events = { "PLAYER_MONEY", "CURRENCY_DISPLAY_UPDATE", "MERCHANT_SHOW", "MERCHANT_UPDATE" },
    event = function(event)
        if event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
            askVendor()
            return false
        end
    end,
    start = function()
        live = true
        L.Start()
    end,
    stop = function()
        live = false
        if search then
            search.waits = false
        end
        L.Stop()
    end,
    defaults = {
        coins = false,
        copper = true,
        span = "today",
        tipGold = true,
        tipCurrencies = true,
        tipTokens = true,
        tipCharacters = true,
    },
    options = function()
        local who, out = forgetRows()
        return {
            {
                type = "toggle",
                key = "coins",
                label = "Coins",
                desc = "Shows a coin before each number, not g, s and c.",
            },
            { type = "toggle", key = "copper", label = "Copper", desc = "Shows the copper too." },
            { type = "toggle", key = "tipGold", label = "Tooltip: earned and spent" },
            { type = "toggle", key = "tipCurrencies", label = "Tooltip: currencies" },
            { type = "toggle", key = "tipTokens", label = "Tooltip: marks and tokens" },
            { type = "toggle", key = "tipCharacters", label = "Tooltip: your characters" },
            who,
            out,
        }
    end,
    available = function()
        return type(GetMoney) == "function" and type(C_CurrencyInfo) == "table"
    end,
    cells = function(get)
        local money = L.Money()
        last = money or last
        if not last then
            return { { text = "?", dim = true } }
        end
        local dim = not money
        local shown = last
        if not get("copper") and shown >= 100 then
            shown = shown - shown % 100
        end
        local coins = get("coins")
        if not coins and not IB.Upright("currency") then
            return { { text = IB.MoneyText(shown), dim = dim } }
        end
        local cells = {} -- one for each metal; an upright bar puts them below each other
        for _, coin in ipairs({
            { "gold", math.floor(shown / 10000), 10000 },
            { "silver", math.floor(shown / 100) % 100, 100 },
            { "copper", shown % 100, 1 },
        }) do
            if coin[2] > 0 or coin[1] == "copper" and not cells[1] then
                cells[#cells + 1] = coins and { icon = coin[1], label = false, text = IB.Grouped(coin[2]), dim = dim }
                    or { text = IB.MoneyText(coin[2] * coin[3]), dim = dim }
            end
        end
        return cells
    end,
    tip = function(tip, get)
        local span = spanOf(get)
        local money = L.Money()
        tip:Title("Currency", money and IB.MoneyText(money) or nil)
        if get("tipGold") then
            if ns.ledgerError then
                tip:Text(ns.ErrorWords("gold is not counted"), "WARN")
            else
                tipGold(tip, span)
            end
        end
        if get("tipCurrencies") then
            tipCurrencies(tip)
        end
        if get("tipTokens") then
            local rows = tokens()
            tip:Head("Marks and tokens")
            tip:List(rows, 20)
            if not rows[1] then
                tip:Text("None met yet. They show here once you hold one, or see a vendor who takes them.", "OFF")
            end
        end
        if get("tipCharacters") then
            tipCharacters(tip)
        end
        if get("tipGold") and not ns.ledgerError then
            tip:Click("Click: where it came from " .. SPAN_NAMES[nextSpan(span)])
        end
    end,
    click = function(button)
        if button == "LeftButton" then
            IB.ItemSet(
                "currency",
                "span",
                nextSpan(spanOf(function(key)
                    return IB.ItemGet("currency", key)
                end))
            )
            IB.Refresh("currency")
        elseif button == "RightButton" and pages > 1 then
            page = page % pages + 1
            IB.Refresh("currency")
        end
    end,
})
