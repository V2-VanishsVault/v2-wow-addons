-- An Info Bar item (docs/plan/info-bar.md): Durability. The bar shows the worst piece or the average. The tooltip lists
-- each worn piece, the worst first, and what the repair costs, where the game tells it.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar
local L = IB.Ledger

local LAST_SLOT = 19
local LOW, POOR = 50, 20

local function clean(value)
    return not issecretvalue(value) and value or nil
end

local function mood(percent)
    return percent <= POOR and "BAD" or percent <= LOW and "WARN" or nil
end

-- Rounded so that a damaged piece never says 100 and one that still works never says 0.
local function percentOf(now, most)
    if now <= 0 then
        return 0
    end
    return math.max(1, math.floor(now / most * 100))
end

-- The worn pieces that can wear out, the worst first; then the lowest and the average, nil without any. hidden = true
-- when the game keeps a number to itself.
local function pieces()
    local out, sum, hidden = {}, 0, false
    for slot = 1, LAST_SLOT do
        local now, most = GetInventoryItemDurability(slot)
        if issecretvalue(now) or issecretvalue(most) then
            hidden = true
        elseif type(now) == "number" and type(most) == "number" and most > 0 then
            out[#out + 1] = { slot = slot, percent = percentOf(now, most), share = now / most }
            sum = sum + now / most
        end
    end
    table.sort(out, function(a, b)
        if a.share ~= b.share then
            return a.share < b.share
        end
        return a.slot < b.slot
    end)
    return out, out[1] and out[1].percent, out[1] and math.floor(sum / #out * 100), hidden
end

local quote -- copper, from the vendor visited last, until everything is whole again
local atVendor = false

local function askVendor()
    if type(GetRepairAllCost) == "function" then
        local cost, can = GetRepairAllCost()
        cost = clean(cost)
        if type(cost) == "number" and cost > 0 and clean(can) then
            quote = cost
        end
    end
end

-- What the repair of the worn pieces costs, asked of the game piece by piece. It may tell only at a vendor.
local function costNow(list)
    if type(C_TooltipInfo) ~= "table" or type(C_TooltipInfo.GetInventoryItem) ~= "function" then
        return nil
    end
    local sum = 0
    for _, piece in ipairs(list) do
        if piece.share < 1 then
            local data = C_TooltipInfo.GetInventoryItem("player", piece.slot)
            local cost = type(data) == "table" and clean(data.repairCost)
            if type(cost) ~= "number" or cost <= 0 then
                return nil -- a sum of only some would be too low
            end
            sum = sum + cost
        end
    end
    return sum > 0 and sum or nil
end

local function row(piece)
    local link = clean(GetInventoryItemLink("player", piece.slot))
    local quality = clean(GetInventoryItemQuality("player", piece.slot))
    local color
    if type(quality) == "number" then
        local r, g, b = C_Item.GetItemQualityColor(quality)
        color = type(r) == "number" and { r, g, b } or nil
    end
    return {
        icon = clean(GetInventoryItemTexture("player", piece.slot)),
        left = type(link) == "string" and string.match(link, "%[(.-)%]") or "Slot " .. piece.slot,
        right = piece.percent == 0 and "broken" or piece.percent .. "%",
        color = color,
        rightColor = mood(piece.percent) or "GOOD",
    }
end

local BUTTON = "CharacterMicroButton"
local last -- what the bar showed last

IB.Register({
    id = "durability",
    name = "Durability",
    label = "Durability",
    icon = "anvil",
    events = {
        "UPDATE_INVENTORY_DURABILITY",
        "PLAYER_EQUIPMENT_CHANGED",
        "PLAYER_ENTERING_WORLD",
        "MERCHANT_SHOW",
        "MERCHANT_CLOSED",
    },
    event = function(event)
        if event == "MERCHANT_SHOW" then
            atVendor = true
        elseif event == "MERCHANT_CLOSED" or event == "PLAYER_ENTERING_WORLD" then
            atVendor = false
        end
        if atVendor then -- again after each repair: the rest costs less
            askVendor()
        end
    end,
    stop = function()
        atVendor = false
    end,
    defaults = { average = false, tipCost = true },
    options = function()
        return {
            { type = "toggle", key = "average", label = "Average", desc = "Shows the average, not the worst piece." },
            { type = "toggle", key = "tipCost", label = "Tooltip: repair cost" },
        }
    end,
    available = function()
        return type(GetInventoryItemDurability) == "function"
    end,
    cells = function(get)
        local _, worst, average, hidden = pieces()
        if hidden then
            return { last or { text = "?", dim = true } }
        end
        local percent = get("average") and average or worst
        if worst == 100 then
            quote = nil
        end
        if not percent then
            return { { text = "-", dim = true } } -- nothing worn that wears out
        end
        last = { text = percent .. "%", color = mood(percent), dim = false }
        return { last }
    end,
    tip = function(tip, get)
        local list, worst, average, hidden = pieces()
        tip:Title("Durability", average and average .. "% on average" or nil)
        if hidden then
            tip:Text("The game does not show it to addons right now.", "OFF")
            return
        elseif not worst then
            tip:Text("You wear nothing that can wear out.")
            return
        end
        local rows = {}
        for i, piece in ipairs(list) do
            rows[i] = row(piece)
        end
        tip:Head("What you wear")
        tip:List(rows, LAST_SLOT)
        if get("tipCost") and worst < 100 then
            local cost, words = costNow(list), "Repair"
            if not cost and quote then
                cost, words = quote, "Repair, at your last visit to a vendor"
            end
            tip:Head("Repair")
            if cost then
                local money = L.Money()
                local short = money and money < cost
                tip:Row({ left = words, right = IB.MoneyText(cost), rightColor = short and "BAD" or nil })
                if short then
                    tip:Text("That is more than you have.", "BAD")
                end
            else
                tip:Text("A vendor who repairs tells what it costs. It then shows here too.", "OFF")
            end
        end
        if type(_G[BUTTON]) == "table" and not InCombatLockdown() then
            tip:Click("Click: open your character")
        end
    end,
    -- The game's own button opens the window: opened by our code, it could be blocked later.
    secure = function()
        return type(_G[BUTTON]) == "table" and { type1 = "macro", macrotext1 = "/click " .. BUTTON } or nil
    end,
})
