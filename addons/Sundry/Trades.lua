-- Trade log (docs/plan/helpers-addon.md): a list of your trades on this character, newest first. It is kept in
-- SundryCharDB.trades and goes nowhere else: no name from it may stand in an error, a report or a test.
--   { at = time(), who = "Name", gave = side, got = side }
--   side = { money = copper, items = { { what = link or name, n = 2 } }, enchant = { what, by } or nil }
-- Only the game can show the order of a trade's events. So the message "trade complete" may come before or after
-- TRADE_CLOSED, and once a side has accepted, slots that the game empties do not change what we noted.
local _, ns = ...

if not ns.me then
    return
end

local API = ns.API

local MOST = 200 -- trades kept
local ITEM_SLOTS = 6
local SHOWN_SLOT = 7 -- not given: only shown, to be enchanted
local LATE = 3 -- seconds the message may come after the window closed
local ASKS, TOO_FAST = 3, 0.25 -- seconds the button waits for its second click, and a double click that does not count
local PAD, ROW, LINES, BUTTON = 14, 22, 10, 24 -- the list on the page: pixels, and the lines it shows at once

local helper = ns.Helper("trades", {
    name = "Trade log",
    page = "players",
    search = "trade history list gold items",
    line = "Keeps your last 200 trades on this character. The list stays on your computer.",
    defaults = {
        tradesChat = false, -- also one line in the chat
    },
})

-- The trade that is open, or that closed a moment ago: { who, gave, got, held, closed }.
local note

-- What lies in a slot, or nil. A name or link the game hides is "Something".
local function itemIn(slot, infoOf, linkOf, idAt)
    local info, link = { infoOf(slot) }, linkOf(slot)
    local name, id = info[1], info[idAt]
    local what
    if issecretvalue(name) or issecretvalue(link) then
        what = "Something"
    elseif ns.IsText(link) then
        what = link
    elseif ns.IsText(name) then
        what = name
    elseif ns.IsNumber(id) and id > 0 then
        what = "Item " .. id -- the game has not loaded it yet
    else
        return nil
    end
    local n = info[3]
    return { what = what, n = ns.IsNumber(n) and n > 0 and n or 1 }, info
end

local function side(infoOf, linkOf, idAt, money)
    local out = { money = ns.IsNumber(money) and money or 0, items = {} }
    for slot = 1, ITEM_SLOTS do
        out.items[#out.items + 1] = itemIn(slot, infoOf, linkOf, idAt)
    end
    return out
end

-- The item in the last slot, when the other one enchants it. by = the game's words for what it gets.
local function enchantment(infoOf, linkOf, idAt, byAt)
    local item, info = itemIn(SHOWN_SLOT, infoOf, linkOf, idAt)
    if item and ns.IsText(info[byAt]) then
        return { what = item.what, by = info[byAt] }
    end
end

local function partner()
    local name, realm = UnitName("NPC")
    if ns.IsText(name) then
        return ns.IsText(realm) and name .. "-" .. realm or name
    end
end

-- Notes both sides as they are now. The places in the answers of GetTrade...ItemInfo are those that Blizzard's
-- TradeFrame.lua reads: our enchantment is the 5th and our item's number the 8th, theirs are the 6th and the 7th.
local function look()
    note.who = partner() or note.who
    note.gave = side(GetTradePlayerItemInfo, GetTradePlayerItemLink, 8, GetPlayerTradeMoney())
    note.got = side(GetTradeTargetItemInfo, GetTradeTargetItemLink, 7, GetTargetTradeMoney())
    note.got.enchant = enchantment(GetTradePlayerItemInfo, GetTradePlayerItemLink, 8, 5)
    note.gave.enchant = enchantment(GetTradeTargetItemInfo, GetTradeTargetItemLink, 7, 6)
end

local function onChange()
    if note and not note.closed and not note.held then
        look()
    end
end

-- Any change of the offer takes the accepting back, and the game says so with this event too.
local function onAccept(mine, theirs)
    if not note or note.closed then
        return
    end
    local me, them = ns.IsNumber(mine) and mine == 1, ns.IsNumber(theirs) and theirs == 1
    if not (note.held and me and them) then
        look()
    end
    note.held = me or them
end

local function onClosed()
    local mine = note
    if not mine or mine.closed then
        return -- the game can send it twice
    end
    mine.closed = true
    helper.After(LATE, function()
        if note == mine then
            note = nil
        end
    end)
end

local function isComplete(kind, message)
    if ns.IsNumber(kind) and type(GetGameMessageInfo) == "function" then
        local id = GetGameMessageInfo(kind)
        if ns.IsText(id) and id == "ERR_TRADE_COMPLETE" then
            return true
        end
    end
    return ns.IsText(message) and ns.IsText(ERR_TRADE_COMPLETE) and message == ERR_TRADE_COMPLETE
end

local function isNothing(one)
    return #one.items == 0 and one.money == 0 and not one.enchant
end

-- 15003 -> "1g 50s 3c"
local function moneyWords(copper)
    local out = {}
    for _, coin in ipairs({
        { math.floor(copper / 10000), "g" },
        { math.floor(copper / 100) % 100, "s" },
        { copper % 100, "c" },
    }) do
        if coin[1] > 0 then
            out[#out + 1] = coin[1] .. coin[2]
        end
    end
    return table.concat(out, " ")
end

-- Each thing of one side, for the tooltip and the chat.
local function things(one)
    local out = {}
    for _, item in ipairs(one.items) do
        out[#out + 1] = item.n > 1 and item.what .. " x" .. item.n or item.what
    end
    if one.money > 0 then
        out[#out + 1] = moneyWords(one.money)
    end
    if one.enchant then
        out[#out + 1] = "Enchanted: " .. one.enchant.what .. " (" .. one.enchant.by .. ")"
    end
    return out
end

local function listed(one)
    local words = table.concat(things(one), ", ")
    return words ~= "" and words or "nothing"
end

-- One side in short: "2 items, 1g 50s".
local function short(one)
    local n, out = 0, {}
    for _, item in ipairs(one.items) do
        n = n + item.n
    end
    if n > 0 then
        out[1] = n == 1 and "1 item" or n .. " items"
    end
    if one.money > 0 then
        out[#out + 1] = moneyWords(one.money)
    end
    if one.enchant then
        out[#out + 1] = "an enchantment"
    end
    return #out > 0 and table.concat(out, ", ") or "nothing"
end

local function all()
    local list = ns.GetOwn("trades")
    return type(list) == "table" and list or {}
end

local function keep(done)
    if isNothing(done.gave) and isNothing(done.got) then
        return
    end
    local list = all()
    table.insert(list, 1, { at = time(), who = done.who or "Someone", gave = done.gave, got = done.got })
    for i = #list, MOST + 1, -1 do
        list[i] = nil
    end
    ns.SetOwn("trades", list)
    if ns.Get("tradesChat") then
        ns.Say("Trade with " .. list[1].who .. ". Gave: " .. listed(done.gave) .. ". Got: " .. listed(done.got) .. ".")
    end
    ns.RefreshPage()
end

function helper.Missing()
    local calls = {
        GetTradePlayerItemInfo,
        GetTradePlayerItemLink,
        GetTradeTargetItemInfo,
        GetTradeTargetItemLink,
        GetPlayerTradeMoney,
        GetTargetTradeMoney,
    }
    for i = 1, 6 do -- not ipairs: it stops at the first that is missing
        if type(calls[i]) ~= "function" then
            return true
        end
    end
    return false
end

function helper.Start()
    helper.On("TRADE_SHOW", function()
        note = {}
        look()
    end)
    for _, event in ipairs({
        "TRADE_UPDATE",
        "TRADE_PLAYER_ITEM_CHANGED",
        "TRADE_TARGET_ITEM_CHANGED",
        "TRADE_MONEY_CHANGED",
    }) do
        helper.On(event, onChange)
    end
    helper.On("TRADE_ACCEPT_UPDATE", onAccept)
    helper.On("TRADE_CLOSED", onClosed)
    helper.On("UI_INFO_MESSAGE", function(kind, message)
        if note and isComplete(kind, message) then
            local done = note
            note = nil
            keep(done)
        end
    end)
end

-- The list on the page: a custom row with its own scroll bar, and the button that clears it below.
local views = setmetatable({}, { __mode = "k" }) -- by row frame: nothing is written onto DaylightUI's
local armed -- { at = when the button was clicked once }, while it waits for the second click

function helper.Stop()
    note, armed = nil, nil
end

local function tooltip(line)
    local trade, colors = line.trade, API.Colors()
    local function add(text, role)
        local c = colors[role]
        GameTooltip:AddLine(text, c[1], c[2], c[3])
    end
    GameTooltip:SetOwner(line, "ANCHOR_TOP")
    GameTooltip:SetText(trade.who, unpack(colors.TITLE))
    add(date("%d %b %Y, %H:%M", trade.at), "TEXT")
    for _, part in ipairs({ { "You gave:", trade.gave }, { "You got:", trade.got } }) do
        local out = things(part[2])
        add(part[1], "LABEL")
        for _, thing in ipairs(out) do
            add(thing, "VALUE")
        end
        if #out == 0 then
            add("Nothing", "LABEL")
        end
    end
    GameTooltip:Show()
end

local function addLine(view, i)
    local line = CreateFrame("Frame", nil, view.list)
    line:SetHeight(ROW)
    line:SetPoint("TOPLEFT", view.list, "TOPLEFT", 0, -(i - 1) * ROW)
    line:SetPoint("RIGHT", view.list, "RIGHT", 0, 0)
    line:EnableMouse(true)
    line.text = API.Text(line, "small", "LEFT")
    line.text:SetPoint("LEFT", line, "LEFT", 0, 0)
    line.text:SetPoint("RIGHT", line, "RIGHT", 0, 0)
    line.text:SetWordWrap(false)
    line.text:SetTextColor(unpack(API.Colors().TEXT))
    line:SetScript("OnEnter", helper.Guard(tooltip))
    line:SetScript("OnLeave", function(self)
        if GameTooltip:IsOwned(self) then
            GameTooltip:Hide()
        end
    end)
    view.lines[i] = line
    return line
end

local function listHeight()
    return math.max(1, math.min(#all(), LINES)) * ROW
end

local function fill(row)
    local view, list = views[row], all()
    if not view then
        return
    end
    for i, trade in ipairs(list) do
        local line = view.lines[i] or addLine(view, i)
        line.trade = trade
        line.text:SetText(
            string.format(
                "%s, %s. Gave: %s. Got: %s.",
                date("%d %b %H:%M", trade.at),
                trade.who,
                short(trade.gave),
                short(trade.got)
            )
        )
        line:Show()
    end
    for i = #list + 1, #view.lines do
        view.lines[i]:Hide()
    end
    view.scroll:SetHeight(listHeight())
    view.list:SetHeight(math.max(1, #list * ROW))
    if #list <= LINES then
        view.scroll:SetVerticalScroll(0)
    end
    view.bar.Update()
    view.none:SetShown(#list == 0)
    view.clear:SetShown(#list > 0)
    view.clear.text:SetText(armed and "Click again to clear" or "Clear the list")
    view.clear.text:SetTextColor(unpack(API.Colors()[armed and "WARN" or "TEXT"]))
end

local function disarm()
    if armed then
        armed = nil
        ns.RefreshPage()
    end
end

-- The first click only asks, as DaylightUI's own buttons do when something would be lost.
local function clear()
    if not helper.IsRunning() then
        return -- a search can show the button while the helper is off
    elseif not armed then
        local mine = { at = GetTime() }
        armed = mine
        helper.After(ASKS, function()
            if armed == mine then
                disarm()
            end
        end)
    elseif GetTime() - armed.at < TOO_FAST then
        return
    else
        armed = nil
        ns.SetOwn("trades", nil)
    end
    ns.RefreshPage()
end

local function build(row)
    local view = { lines = {} }
    view.scroll = CreateFrame("ScrollFrame", nil, row)
    view.scroll:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -8)
    view.scroll:SetPoint("RIGHT", row, "RIGHT", -PAD - 10, 0)
    view.list = CreateFrame("Frame", nil, view.scroll)
    view.list:SetSize(1, 1)
    view.scroll:SetScrollChild(view.list)
    -- A row takes its width from anchors, which the game works out a frame later.
    view.scroll:SetScript("OnSizeChanged", function(_, width)
        view.list:SetWidth(math.max(1, width))
    end)
    view.bar = API.Scroll(view.scroll, { x = 4, step = ROW * 3 })
    view.none = API.Text(row, "small", "LEFT")
    view.none:SetPoint("TOPLEFT", row, "TOPLEFT", PAD, -12)
    view.none:SetTextColor(unpack(API.Colors().LABEL))
    view.none:SetText("No trades yet.")
    view.clear = API.Button(row, "Clear the list", BUTTON)
    view.clear:SetSize(160, BUTTON)
    view.clear:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", PAD, 8)
    view.clear:SetScript("OnClick", helper.Guard(clear))
    view.clear:HookScript("OnHide", helper.Guard(disarm)) -- the page was left: it asks again the next time
    views[row] = view
end

helper.rows[1] = {
    type = "toggle",
    key = "tradesChat",
    label = "Also write each trade in the chat",
    desc = "One line after each trade. Only you see it.",
    search = "trade log print message",
}
helper.rows[2] = {
    type = "custom",
    key = "row:trades", -- only for the jump from a search
    label = "Your trades",
    search = "trade log list history gold items clear",
    build = helper.Guard(build),
    update = helper.Guard(fill),
    height = function()
        return #all() == 0 and 40 or listHeight() + BUTTON + 24
    end,
}
