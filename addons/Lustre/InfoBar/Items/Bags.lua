-- An Info Bar item (docs/plan/info-bar.md): Bags. The bar tells how full they are, the tooltip where there is room
-- and how to make more: gray items and what they bring, what takes the most slots, what could be stacked.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local BACKPACK, LAST_BAG = 0, 5 -- 1 to 4 are the bags, 5 is the one for reagents
local GRAY = 0 -- Enum.ItemQuality.Poor
local CUT = 0.95 -- what the Auction House leaves the seller
local TIGHT = 3 -- so few free slots are a warning

local function clean(value)
    return not issecretvalue(value) and value or nil
end

local function slotsOf(bag)
    local count = clean(C_Container.GetContainerNumSlots(bag)) or 0
    if count == 0 then
        return 0, 0, 0
    end
    local free, family = C_Container.GetContainerNumFreeSlots(bag)
    return count, clean(free) or 0, clean(family) or 0
end

-- The bags anything goes into. A quiver or a soul bag has a family, and room there helps nobody else.
local function general()
    local free, count = 0, 0
    for bag = BACKPACK, LAST_BAG do
        local slots, open, family = slotsOf(bag)
        if family == 0 and bag ~= LAST_BAG then
            free, count = free + open, count + slots
        end
    end
    return free, count
end

local function mood(free)
    return free == 0 and "BAD" or free <= TIGHT and "WARN" or nil
end

local function plural(n, one)
    return string.format("%d %s", n, n == 1 and one or one .. "s")
end

local function bagRow(bag, count, free)
    local name, icon = clean(C_Container.GetBagName(bag)), "bag"
    if bag ~= BACKPACK then
        local slot = clean(C_Container.ContainerIDToInventoryID(bag))
        icon = slot and clean(GetInventoryItemTexture("player", slot)) or icon
    end
    return {
        icon = icon,
        left = name or bag == BACKPACK and "Backpack" or "Bag " .. bag,
        right = free == 0 and "full, " .. plural(count, "slot") or string.format("%d of %d free", free, count),
        rightColor = mood(free),
    }
end

-- Everything in the bags, once: stacks by item, and what vendors and the Auction House would give.
local function contents()
    local out = { stacks = {}, gray = 0, grayMoney = 0, auction = 0, sellable = {}, spare = 0, unknown = false }
    local byItem, prices = {}, IB.Helper("prices") ~= nil
    for bag = BACKPACK, LAST_BAG do
        for slot = 1, (slotsOf(bag)) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and clean(info.itemID)
            if id then
                local count = clean(info.stackCount) or 1
                local facts = IB.ItemFacts(id, "bags")
                out.unknown = out.unknown or not facts
                facts = facts or {}
                local bound = clean(info.isBound) == true
                -- Bound and unbound ones do not stack.
                local key = id .. (bound and "b" or "")
                local item = byItem[key]
                if not item then
                    item = {
                        id = id,
                        name = facts.name or clean(info.itemName) or "?",
                        icon = clean(info.iconFileID),
                        quality = clean(info.quality) or facts.quality,
                        stack = facts.stack or 1,
                        bound = bound,
                        count = 0,
                        slots = 0,
                    }
                    byItem[key] = item
                    out.stacks[#out.stacks + 1] = item
                end
                item.count, item.slots = item.count + count, item.slots + 1
                if item.quality == GRAY and clean(info.hasNoValue) ~= true then
                    local worth = (facts.sells or 0) * count
                    out.gray, out.grayMoney = out.gray + 1, out.grayMoney + worth
                    if facts.sells and (not out.least or worth < out.least.worth) then
                        out.least = { name = item.name, icon = item.icon, count = count, worth = worth }
                    end
                end
            end
        end
    end
    for _, item in ipairs(out.stacks) do
        out.spare = out.spare + math.max(0, item.slots - math.ceil(item.count / math.max(1, item.stack)))
        local each = prices and not item.bound and item.quality ~= GRAY and IB.Ask("prices", item.id)
        if each then
            item.worth = math.floor(each * item.count * CUT)
            out.auction = out.auction + item.worth
            out.sellable[#out.sellable + 1] = item
        end
    end
    table.sort(out.stacks, function(a, b)
        if a.slots ~= b.slots then
            return a.slots > b.slots
        elseif a.count ~= b.count then
            return a.count > b.count
        end
        return a.id < b.id
    end)
    table.sort(out.sellable, function(a, b)
        if a.worth ~= b.worth then
            return a.worth > b.worth
        end
        return a.id < b.id
    end)
    return out
end

local function quality(n)
    if type(n) == "number" and n ~= 1 then
        local r, g, b = C_Item.GetItemQualityColor(n)
        return type(r) == "number" and { r, g, b } or nil
    end
end

local function times(n)
    return n > 1 and " x" .. n or ""
end

local function tipBags(tip)
    local special = {}
    tip:Head("Your bags")
    for bag = BACKPACK, LAST_BAG do
        local count, free, family = slotsOf(bag)
        if count > 0 then
            local row = bagRow(bag, count, free)
            if family ~= 0 or bag == LAST_BAG then
                special[#special + 1] = row
            else
                tip:Row(row)
            end
        end
    end
    tip:Head("Special bags")
    tip:List(special)
end

local function tipRoom(tip, all, free)
    local rows = {}
    for _, item in ipairs(all.stacks) do
        if item.slots > 1 then
            rows[#rows + 1] = {
                icon = item.icon,
                left = item.name .. times(item.count),
                right = plural(item.slots, "slot"),
                color = quality(item.quality),
            }
        end
    end
    if all.gray > 0 then
        tip:Head("Gray items")
        tip:Row({ left = plural(all.gray, "slot") .. ", a vendor pays", right = IB.MoneyText(all.grayMoney) })
        if all.least and free <= TIGHT then
            local least = all.least
            tip:Row({
                icon = least.icon,
                left = "Worth the least: " .. least.name .. times(least.count),
                right = IB.MoneyText(least.worth),
            })
        end
    end
    tip:Head("Takes the most slots")
    tip:List({ unpack(rows, 1, 6) })
    if all.spare > 0 and not all.unknown then
        tip:Text("Full stacks would free " .. plural(all.spare, "slot") .. ".", "GOOD")
    end
end

local function tipAuction(tip, all)
    local helper, best = IB.Helper("prices")
    if helper then
        if all.auction > 0 then
            tip:Head("At the Auction House")
            for i = 1, math.min(3, #all.sellable) do
                local item = all.sellable[i]
                tip:Row({
                    icon = item.icon,
                    left = item.name .. times(item.count),
                    right = IB.MoneyText(item.worth, { short = true }),
                    color = quality(item.quality),
                })
            end
            tip:Row({
                left = "All you could sell, less the 5% cut",
                right = IB.MoneyText(all.auction, { short = true }),
                color = "TITLE",
            })
            tip:Source(helper.name)
        end
    else
        tip:Hint(best, "what your things would bring at the Auction House")
    end
end

local BUTTON = "MainMenuBarBackpackButton"

IB.Register({
    id = "bags",
    name = "Bags",
    label = "Bags",
    icon = "bag",
    events = { "BAG_UPDATE_DELAYED", "BAG_CONTAINER_UPDATE", "PLAYER_ENTERING_WORLD" },
    defaults = { style = "free", tipBags = true, tipRoom = true, tipAuction = true },
    options = function()
        return {
            {
                type = "dropdown",
                key = "style",
                label = "Shows",
                values = { free = "Free of all", used = "Used of all", left = "Only the free ones" },
                order = { "free", "used", "left" },
            },
            { type = "toggle", key = "tipBags", label = "Tooltip: each bag" },
            { type = "toggle", key = "tipRoom", label = "Tooltip: gray items and what takes room" },
            { type = "toggle", key = "tipAuction", label = "Tooltip: worth at the Auction House" },
        }
    end,
    available = function()
        return type(C_Container) == "table" and type(C_Item) == "table"
    end,
    cells = function(get)
        local free, count = general()
        if count == 0 then
            return { { text = "?", dim = true } } -- right after login
        end
        local style = get("style")
        local words = tostring(free)
        if style ~= "left" then
            words = string.format("%d/%d", style == "used" and count - free or free, count)
        end
        return { { text = words, color = mood(free) } }
    end,
    tip = function(tip, get)
        local free, count = general()
        tip:Title("Bags", string.format("%d of %d free", free, count))
        tip:Bar(count - free, count, string.format("%d used", count - free), mood(free) or "GOOD")
        if get("tipBags") then
            tipBags(tip)
        end
        if get("tipRoom") or get("tipAuction") then
            local all = contents()
            if get("tipRoom") then
                tipRoom(tip, all, free)
            end
            if get("tipAuction") then
                tipAuction(tip, all)
            end
        end
        if type(_G[BUTTON]) == "table" and not InCombatLockdown() then
            tip:Click("Click: open your bags")
        end
    end,
    -- The game's own button opens them. If our code did, the game would block the use of items from them.
    secure = function()
        return type(_G[BUTTON]) == "table" and { type1 = "macro", macrotext1 = "/click " .. BUTTON } or nil
    end,
})
