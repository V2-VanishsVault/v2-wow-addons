-- The gold ledger of the Info Bar (docs/plan/info-bar.md, ADR-0137): what each character earned and spent, by source
-- and day, in LustreLedgerDB. It runs only while the Currency item stands on a bar.
--
--   L.Start(), L.Stop()
--   L.Money()                 the character's copper, or nil while the game hides it
--   L.Span(span, everyone)    span = "session", "today" or "week" (from Monday). Answers { earned, spent, net,
--                             sources = { { id, name, earned, spent } } }, the largest first. everyone = all
--                             characters together
--   L.Characters()            { { id, name, realm, class, money, seen, mine, from } }, the richest first, and the sum.
--                             from = the AddOn that knew one we have not seen
--   L.Mine()                  the saved record of this character, for what an item keeps for it (Mail.lua)
--   L.Shelf()                 the saved table for all characters: .tokens, .vendorCurrencies, .scan (Currency.lua),
--                             .told = { [item's id] = true }, what is said in chat only once (PartyXP.lua)
--                             .sunrise, .sunset, the hours the game has shown (DayArc/Time.lua)
--   L.Forget(id)              takes a character out
--   IB.MoneyText(copper, how) "2g 1s 45c". how = { short, plain, plus }
--   IB.ItemFacts(id, who)     what an item is, or nil until the game has loaded it; then item who is drawn again
--
-- The game never says why money changed. A change waits half a second for what happens around it: first what names the
-- same amount, then what else just happened, then the window that is open or was a moment ago. The rest is "Other".
-- Gold between a player's own characters or into a bank is "moved": neither earned nor spent, so it is not kept.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar
local L = {}
IB.Ledger = L

local VERSION = 1
local KEEP_DAYS, DAY = 90, 86400
local WAIT = 0.5 -- how long a change waits for its reason
local NEAR = 4 -- how old a reason may be
local GRACE = 3 -- how long a window counts after it closed: the money can come late
local AWAY = 300 -- a longer gap than a reload takes starts a new session

local NAMES = {
    loot = "Loot",
    quest = "Quests",
    vendor = "Vendors",
    repair = "Repairs",
    auction = "Auction House",
    deposit = "Auction House deposits",
    mail = "Mail",
    trade = "Trades",
    flight = "Flights",
    training = "Training",
    talents = "Talent resets",
    guild = "Guild",
    other = "Other",
}

-- ---------------------------------------------------------------------------------------------
-- What a money amount and an item look like
-- ---------------------------------------------------------------------------------------------

local function grouped(n)
    local text = type(BreakUpLargeNumbers) == "function" and BreakUpLargeNumbers(n)
    return type(text) == "string" and text or tostring(n)
end
IB.Grouped = grouped

local LETTERS = { g = "|cffffd100g|r", s = "|cffc7c7cfs|r", c = "|cffeda55fc|r" }

--- Copper as "2g 1s 45c". how.short leaves out what is too small to matter, how.plain has no colors, how.plus puts a
--- "+" before a gain.
function IB.MoneyText(copper, how)
    how = how or {}
    local minus = copper < 0
    copper = math.floor(math.abs(copper) + 0.5)
    local gold, silver, rest = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local parts = {}
    local function add(n, letter)
        parts[#parts + 1] = grouped(n) .. (how.plain and letter or LETTERS[letter])
    end
    if gold > 0 then
        add(gold, "g")
    end
    if silver > 0 and not (how.short and gold >= 1000) then
        add(silver, "s")
    end
    if (rest > 0 and not (how.short and gold > 0)) or not parts[1] then
        add(rest, "c")
    end
    return (minus and "-" or how.plus and copper > 0 and "+" or "") .. table.concat(parts, " ")
end

local asked, later = {}, {} -- item -> how often it was asked for; who waits for one

--- { name, quality, stack, icon, sells } of an item; sells = what a vendor pays for one.
function IB.ItemFacts(id, who)
    local name, _, quality, _, _, _, _, stack, _, icon, sells = C_Item.GetItemInfo(id)
    if name then
        return { name = name, quality = quality, stack = stack, icon = icon, sells = sells }
    end
    asked[id] = (asked[id] or 0) + 1
    if asked[id] <= 3 then -- an item the game does not have would be asked for without end
        C_Item.RequestLoadItemDataByID(id)
        if who and not later[who] then
            later[who] = true
            C_Timer.After(1, function()
                later[who] = nil
                IB.Refresh(who)
            end)
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- The saved table. A file on disk can be damaged or edited, so everything is read once and only what makes sense is
-- taken over.
-- ---------------------------------------------------------------------------------------------

local function number(value)
    -- The last two: not a number, and endless.
    if type(value) == "number" and value == value and value >= 0 and value < 1e15 then
        return math.floor(value)
    end
end

local function text(value)
    return type(value) == "string" and value ~= "" and value or nil
end

local function each(value)
    return pairs(type(value) == "table" and value or {})
end

local function amounts(saved)
    local out = {}
    for kind, amount in each(saved) do
        amount = number(amount)
        if type(kind) == "string" and amount and amount > 0 then
            kind = NAMES[kind] and kind or "other"
            out[kind] = (out[kind] or 0) + amount
        end
    end
    return out
end

local function flow(saved)
    saved = type(saved) == "table" and saved or {}
    return { earned = amounts(saved.earned), spent = amounts(saved.spent) }
end

local function ids(saved, kind)
    local out = {}
    for id, on in each(saved) do
        if type(id) == (kind or "number") and on == true then
            out[id] = true
        end
    end
    return out
end

-- Noon of the day so many days ago: noon, so that a change to summer time never skips a day.
local function noon(ago)
    local now = time()
    local into = tonumber(date("%H", now)) * 3600 + tonumber(date("%M", now)) * 60 + tonumber(date("%S", now))
    return now - into + DAY / 2 - ago * DAY
end

local function dayKey(ago)
    return date("%Y-%m-%d", noon(ago or 0))
end

local function character(saved)
    if type(saved) ~= "table" or not text(saved.name) then
        return nil
    end
    local out = {
        name = saved.name,
        realm = text(saved.realm) or "",
        class = text(saved.class),
        money = number(saved.money) or 0,
        seen = number(saved.seen) or 0,
        days = {},
    }
    local oldest = dayKey(KEEP_DAYS - 1)
    for day, values in each(saved.days) do
        if type(day) == "string" and string.match(day, "^%d%d%d%d%-%d%d%-%d%d$") and day >= oldest then
            out.days[day] = flow(values)
        end
    end
    if type(saved.session) == "table" then
        out.session = flow(saved.session)
        out.session.last = number(saved.session.last) or 0
    end
    if type(saved.mail) == "table" and number(saved.mail.count) and number(saved.mail.seen) then
        out.mail = {
            count = number(saved.mail.count),
            money = number(saved.mail.money) or 0,
            ends = number(saved.mail.ends),
            seen = number(saved.mail.seen),
        }
    end
    return out
end

local function scan(saved)
    if type(saved) ~= "table" or not text(saved.build) or type(saved.ids) ~= "table" then
        return nil
    end
    local list = {}
    for _, id in ipairs(saved.ids) do
        if type(id) == "number" then
            list[#list + 1] = id
        end
    end
    return { build = saved.build, ids = list, hidden = number(saved.hidden) or 0 }
end

local function repaired(saved)
    if saved ~= nil and type(saved) ~= "table" then
        ns.Report("Lustre: the saved gold history was damaged and starts again.")
        saved = nil
    end
    saved = saved or {}
    local out = {
        version = VERSION,
        characters = {},
        tokens = ids(saved.tokens),
        vendorCurrencies = ids(saved.vendorCurrencies),
        scan = scan(saved.scan),
        told = ids(saved.told, "string"),
        sunrise = number(saved.sunrise),
        sunset = number(saved.sunset),
    }
    for id, one in each(saved.characters) do
        out.characters[id] = type(id) == "string" and character(one) or nil
    end
    return out
end

local checked
function L.Shelf()
    if checked == nil or LustreLedgerDB ~= checked then
        checked = repaired(LustreLedgerDB)
        LustreLedgerDB = checked
    end
    return checked
end

local function plainRealm(realm)
    return string.lower((string.gsub(realm or "", "[%s%-']", "")))
end

local function myId()
    local id = UnitGUID("player")
    if issecretvalue(id) or type(id) ~= "string" then
        id = tostring(UnitName("player")) .. "-" .. GetRealmName()
    end
    return id
end

function L.Money()
    local money = GetMoney()
    return not issecretvalue(money) and number(money) or nil
end

local running = false

function L.Mine()
    local all, id = L.Shelf().characters, myId()
    local mine = all[id]
    if not mine then
        mine = { name = "", realm = "", money = 0, seen = 0, days = {} }
        all[id] = mine
    end
    local name, _, class = (UnitName("player")), UnitClass("player")
    if not issecretvalue(name) then
        mine.name = name or mine.name
    end
    if not issecretvalue(class) then
        mine.class = class or mine.class
    end
    mine.realm = GetRealmName() or mine.realm
    if not running or mine.seen == 0 then -- also without the Currency item, so that the gold is right
        local money = L.Money()
        if money then
            mine.money, mine.seen = money, time()
        end
    end
    return mine, id
end

function L.Forget(id)
    local _, mine = L.Mine()
    if id ~= mine then
        L.Shelf().characters[id] = nil
    end
end

-- ---------------------------------------------------------------------------------------------
-- Writing a change down
-- ---------------------------------------------------------------------------------------------

local function add(into, kind, diff)
    local side = diff > 0 and into.earned or into.spent
    side[kind] = (side[kind] or 0) + math.abs(diff)
end

local function book(kind, diff, day)
    if kind == "moved" then
        return
    end
    local mine = L.Mine()
    if not mine.days[day] then
        mine.days[day] = flow()
        local oldest = dayKey(KEEP_DAYS - 1)
        for old in pairs(mine.days) do
            if old < oldest then
                mine.days[old] = nil
            end
        end
    end
    add(mine.days[day], kind, diff)
    add(mine.session, kind, diff)
end

-- ---------------------------------------------------------------------------------------------
-- Why it changed
-- ---------------------------------------------------------------------------------------------

local known -- the copper we counted last
local waiting = {} -- changes: { diff, at, day, window, repair }
local reasons = {} -- { kind, sign, amount, at, how }
local windows = {} -- what is open, the newest last: { kind, closed }
local repairCost -- what all repairs cost at this vendor, before the change that comes next
local inbox, inboxAsked = {}, false

-- A window that explains only gains or only losses.
local ONLY = { loot = 1, flight = -1, training = -1 }

local function open(kind)
    for i = #windows, 1, -1 do
        if windows[i].kind == kind then
            table.remove(windows, i)
        end
    end
    windows[#windows + 1] = { kind = kind }
end

local function close(kind)
    for _, window in ipairs(windows) do
        if window.kind == kind then
            window.closed = window.closed or GetTime()
        end
    end
end

local function windowFor(sign)
    local now = GetTime()
    for i = #windows, 1, -1 do
        local window = windows[i]
        if window.closed and now - window.closed > GRACE then
            table.remove(windows, i)
        elseif (ONLY[window.kind] or sign) == sign then
            return window.kind
        end
    end
end

-- sign = 1 for a gain, -1 for a loss. An amount must match, unless how is "about". how = "alone": only where no window
-- explains the change.
local function because(kind, sign, amount, how)
    amount = not issecretvalue(amount) and number(amount) or nil
    reasons[#reasons + 1] = { kind = kind, sign = sign, amount = amount, at = GetTime(), how = how }
end

local function take(change, exact)
    local sign = change.diff > 0 and 1 or -1
    for i, reason in ipairs(reasons) do
        if reason.sign == sign then
            local fits
            if exact then
                fits = reason.amount == math.abs(change.diff)
            elseif reason.how == "alone" then
                fits = not change.window or change.window == reason.kind
            else
                fits = reason.amount == nil or reason.how == "about"
            end
            if fits then
                table.remove(reasons, i)
                return reason.kind
            end
        end
    end
end

local function repairAll()
    local cost = type(GetRepairAllCost) == "function" and GetRepairAllCost() or nil
    return not issecretvalue(cost) and number(cost) or nil
end

local function settle()
    if not waiting[1] then
        return
    end
    local changes, now = waiting, GetTime()
    waiting = {}
    for i = #reasons, 1, -1 do
        if now - reasons[i].at > NEAR then
            table.remove(reasons, i)
        end
    end
    for _, change in ipairs(changes) do
        change.kind = take(change, true)
    end
    -- A piece repaired by itself calls nothing we can hear, but then all repairs cost just as much less.
    local cost = repairAll()
    for _, change in ipairs(changes) do
        if not change.kind and change.window == "vendor" and change.repair and cost then
            if change.repair - cost == -change.diff then
                change.kind = "repair"
            end
        end
    end
    repairCost = cost
    for _, change in ipairs(changes) do
        book(change.kind or take(change, false) or change.window or "other", change.diff, change.day)
    end
    IB.Refresh("currency")
end

-- An error here is ours: the ledger stops, the bar stays.
local guard = ns.Guard("ledgerError", function()
    L.Stop()
end)
local settleLater = guard(function()
    if running then
        settle()
    end
end)

local function changed()
    local money = L.Money()
    if not money then
        return
    end
    local diff = known and money - known or 0
    known = money
    local mine = L.Mine()
    mine.money, mine.seen, mine.session.last = money, time(), time()
    if diff == 0 then
        return
    end
    waiting[#waiting + 1] = {
        diff = diff,
        day = dayKey(),
        window = windowFor(diff > 0 and 1 or -1),
        repair = repairCost,
    }
    if #waiting == 1 then
        C_Timer.After(WAIT, settleLater)
    end
end

-- ---------------------------------------------------------------------------------------------
-- What the game tells
-- ---------------------------------------------------------------------------------------------

-- True when that is another character of the player's: "Name", or "Name-Realm". others = what a helper knows
-- (Characters.lua), or nil.
local function isMine(who, others)
    if issecretvalue(who) or type(who) ~= "string" then
        return false
    end
    local name, realm = string.match(string.lower(who), "^%s*([^%-%s]+)%-?(.-)%s*$")
    realm = plainRealm(realm ~= "" and realm or GetRealmName())
    local mine, me = L.Mine()
    if string.lower(mine.name) == name and plainRealm(mine.realm) == realm then
        return false
    end
    for id, one in pairs(L.Shelf().characters) do
        if id ~= me and string.lower(one.name) == name and plainRealm(one.realm) == realm then
            return true
        end
    end
    for _, one in each(others) do
        if string.lower(text(one.name) or "") == name and plainRealm(text(one.realm)) == realm then
            return true
        end
    end
    return false
end

-- True for the letter that brings back a bid after a higher one. The game gives it no invoice, so its subject tells:
-- the client's own words, with the item in place of %s.
local function isOutbid(subject)
    local words = _G.AUCTION_OUTBID_MAIL_SUBJECT
    if issecretvalue(subject) or type(subject) ~= "string" or type(words) ~= "string" then
        return false
    end
    local first, last = string.match(words, "^(.-)%%[%d%$]*s(.*)$")
    if not first or first .. last == "" or #subject < #first + #last then
        return false
    end
    return string.sub(subject, 1, #first) == first and string.sub(subject, #subject - #last + 1) == last
end

-- Before a letter is emptied: afterwards its row may be another one.
local readInbox = guard(function()
    inboxAsked = false
    inbox = {}
    if not running or type(GetInboxNumItems) ~= "function" then
        return
    end
    local count = GetInboxNumItems()
    local others = IB.Ask("characters")
    for i = 1, not issecretvalue(count) and number(count) or 0 do
        local _, _, sender, subject, money = GetInboxHeaderInfo(i)
        if not issecretvalue(money) and number(money) and money > 0 then
            local kind = "mail"
            local invoice = type(GetInboxInvoiceInfo) == "function" and GetInboxInvoiceInfo(i) or nil
            if not issecretvalue(invoice) and invoice == "seller" then
                kind = "auction"
            elseif isOutbid(subject) then
                kind = "auction" -- where the bid was booked as spent, so the two cancel out
            elseif isMine(sender, others) then
                kind = "moved"
            end
            inbox[i] = { kind = kind, money = money }
        end
    end
end)

local WINDOWS = {
    LOOT_OPENED = "loot",
    MERCHANT_SHOW = "vendor",
    AUCTION_HOUSE_SHOW = "auction",
    MAIL_SHOW = "mail",
    TRADE_SHOW = "trade",
    TAXIMAP_OPENED = "flight",
    TRAINER_SHOW = "training",
    GUILDBANKFRAME_OPENED = "guild",
}
local CLOSED = {
    LOOT_CLOSED = "loot",
    MERCHANT_CLOSED = "vendor",
    AUCTION_HOUSE_CLOSED = "auction",
    MAIL_CLOSED = "mail",
    TRADE_CLOSED = "trade",
    TAXIMAP_CLOSED = "flight",
    TRAINER_CLOSED = "training",
    GUILDBANKFRAME_CLOSED = "guild",
}
-- The same by the game's other way to say it: MAIL_CLOSED is said not to come on Forever.
local INTERACTIONS = {
    Merchant = "vendor",
    Auctioneer = "auction",
    MailInfo = "mail",
    TradePartner = "trade",
    TaxiNode = "flight",
    Trainer = "training",
    GuildBanker = "guild",
}

local function interaction(kind)
    for name, window in pairs(INTERACTIONS) do
        if Enum.PlayerInteractionType and Enum.PlayerInteractionType[name] == kind then
            return window
        end
    end
end

local on = {}

function on.PLAYER_MONEY()
    changed()
end

function on.PLAYER_ENTERING_WORLD(isLogin)
    windows = {}
    if isLogin == true then
        settle()
        known = L.Money() or known
        L.Mine().session = flow()
        L.Mine().session.last = time()
    end
end

function on.PLAYER_LOGOUT()
    changed()
    settle()
    L.Mine().session.last = time()
end

function on.CHAT_MSG_MONEY()
    because("loot", 1, nil, "alone") -- its words may be secret, so they stay unread
end

function on.QUEST_TURNED_IN(_, _, money)
    if not issecretvalue(money) and type(money) == "number" and money ~= 0 then
        because("quest", money > 0 and 1 or -1, math.abs(money), "about")
    end
end

function on.AUCTION_HOUSE_AUCTION_CREATED()
    because("deposit", -1)
end

function on.UPDATE_INVENTORY_DURABILITY()
    -- Only a rise is news here. A fall belongs to the payment that is on its way.
    local cost = windowFor(-1) == "vendor" and repairAll()
    if cost and (not repairCost or cost > repairCost) then
        repairCost = cost
    end
end

function on.MAIL_INBOX_UPDATE()
    if not inboxAsked then
        inboxAsked = true
        C_Timer.After(0, readInbox)
    end
end

function on.PLAYER_INTERACTION_MANAGER_FRAME_SHOW(kind)
    local window = interaction(kind)
    if window then
        open(window)
    end
end

function on.PLAYER_INTERACTION_MANAGER_FRAME_HIDE(kind)
    local window = interaction(kind)
    if window then
        close(window)
    end
end

local hear = guard(function(event, ...)
    if WINDOWS[event] then
        open(WINDOWS[event])
        if event == "MERCHANT_SHOW" then
            repairCost = repairAll()
        end
    elseif CLOSED[event] then
        close(CLOSED[event])
    elseif on[event] then
        on[event](...)
    end
end)

-- Hooks see what the player asked for just before the money goes. They cannot be taken off again, so they are set at
-- the first start and do nothing while the ledger is off.
local hooked = false
local function hook(owner, name, fn)
    if type(owner) == "table" and type(owner[name]) == "function" then
        local safe = guard(fn)
        ns.Try(hooksecurefunc, owner, name, function(...)
            if running then
                safe(...)
            end
        end)
    end
end

local function hookAll()
    if hooked then
        return
    end
    hooked = true
    hook(_G, "RepairAllItems", function(guildPays)
        if not guildPays then
            because("repair", -1, repairCost, "about")
        end
    end)
    local function letter(index)
        local row = inbox[index]
        if row then
            inbox[index] = nil
            because(row.kind, 1, row.money)
        end
    end
    hook(_G, "TakeInboxMoney", letter)
    hook(_G, "AutoLootMailItem", letter)
    hook(_G, "SendMail", function(to)
        if isMine(to, IB.Ask("characters")) then
            because("moved", -1)
        end
    end)
    hook(_G, "ConfirmTalentWipe", function()
        because("talents", -1)
    end)
    hook(_G, "BuyGuildCharter", function()
        because("guild", -1)
    end)
    hook(_G, "DepositGuildBankMoney", function(amount)
        because("moved", -1, amount)
    end)
    hook(_G, "WithdrawGuildBankMoney", function(amount)
        because("moved", 1, amount)
    end)
    hook(C_Bank, "DepositMoney", function(_, amount)
        because("moved", -1, amount)
    end)
    hook(C_Bank, "WithdrawMoney", function(_, amount)
        because("moved", 1, amount)
    end)
end

local frame
function L.Start()
    if running or ns.ledgerError then
        return
    end
    running = true
    guard(function()
        local mine = L.Mine()
        local session = mine.session
        local fresh = not session or time() - session.last > AWAY
        if fresh then
            mine.session = flow()
        end
        mine.session.last = time()
        -- After a pause within a session the difference counts, as "Other". From an earlier day it would be a guess.
        if fresh or not known then
            known = L.Money()
        end
        changed()
        if known then
            mine.money, mine.seen = known, time()
        end
        hookAll()
        frame = frame or CreateFrame("Frame")
        frame:SetScript("OnEvent", function(_, event, ...)
            hear(event, ...)
        end)
        for _, list in ipairs({ WINDOWS, CLOSED, on }) do
            for event in pairs(list) do
                ns.Try(frame.RegisterEvent, frame, event) -- the game raises an error for one it does not know
            end
        end
    end)()
end

function L.Stop()
    if not running then
        return
    end
    running = false
    if frame then
        frame:UnregisterAllEvents()
    end
    if not ns.ledgerError then
        settle()
        L.Mine().session.last = time() -- a bar that is away for a moment does not end the session
    end
    waiting, reasons, windows, inbox, repairCost = {}, {}, {}, {}, nil
end

-- ---------------------------------------------------------------------------------------------
-- Reading it
-- ---------------------------------------------------------------------------------------------

local function sum(into, values)
    for _, side in ipairs({ "earned", "spent" }) do
        for kind, amount in pairs(values[side]) do
            into[kind] = into[kind] or { id = kind, name = NAMES[kind], earned = 0, spent = 0 }
            into[kind][side] = into[kind][side] + amount
        end
    end
end

function L.Span(span, everyone)
    local mine = L.Mine()
    local kinds = {}
    if span == "session" then
        sum(kinds, mine.session or flow())
    else
        local days = 1
        if span == "week" then
            days = (tonumber(date("%w", noon(0))) + 6) % 7 + 1 -- Monday is the first
        end
        for _, one in pairs(everyone and L.Shelf().characters or { mine }) do
            for ago = 0, days - 1 do
                local day = one.days[dayKey(ago)]
                if day then
                    sum(kinds, day)
                end
            end
        end
    end
    local out = { earned = 0, spent = 0, sources = {} }
    for _, source in pairs(kinds) do
        out.earned, out.spent = out.earned + source.earned, out.spent + source.spent
        out.sources[#out.sources + 1] = source
    end
    out.net = out.earned - out.spent
    table.sort(out.sources, function(a, b)
        local x, y = a.earned + a.spent, b.earned + b.spent
        if x ~= y then
            return x > y
        end
        return a.id < b.id
    end)
    return out
end

function L.Characters()
    local mine, me = L.Mine()
    mine.money = L.Money() or mine.money
    local out, total, have = {}, 0, {}
    for id, one in pairs(L.Shelf().characters) do
        if one.seen > 0 or id == me then -- else its gold was never read, and a helper may know it
            have[string.lower(one.name) .. "-" .. plainRealm(one.realm)] = true
            out[#out + 1] = {
                id = id,
                name = one.name,
                realm = one.realm,
                class = one.class,
                money = one.money,
                seen = one.seen,
                mine = id == me,
            }
        end
    end
    -- What another AddOn knows of characters that never logged in with Lustre (Characters.lua).
    local others = IB.Ask("characters")
    local helper = others and IB.Helper("characters")
    for _, one in each(others) do
        local name, money = text(one.name), number(one.money)
        local key = name and string.lower(name) .. "-" .. plainRealm(one.realm)
        if name and money and not have[key] then
            have[key] = true
            out[#out + 1] = {
                id = key,
                name = name,
                realm = text(one.realm) or "",
                class = text(one.class),
                money = money,
                mine = false,
                from = helper and helper.name,
            }
        end
    end
    for _, one in ipairs(out) do
        total = total + one.money
    end
    table.sort(out, function(a, b)
        if a.money ~= b.money then
            return a.money > b.money
        end
        return a.id < b.id
    end)
    return out, total
end
