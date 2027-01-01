-- Auction House prices for the Info Bar (ADR-0140). The game tells them only at the Auction House; these AddOns keep
-- what they saw. IB.Ask("prices", itemID) answers copper for one, or nil. Only their public functions are used.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

-- What is at a path of names, or nil when a step is missing.
local function at(root, ...)
    for i = 1, select("#", ...) do
        if type(root) ~= "table" then
            return nil
        end
        root = root[select(i, ...)]
    end
    return root
end

-- An answer of another shape counts as none.
local function price(value)
    if not issecretvalue(value) and type(value) == "number" and value > 0 and value < 1e15 then
        return value
    end
end

local function add(name, find, call, missing)
    IB.AddHelper("prices", {
        name = name,
        missing = missing,
        ready = function()
            return type(find()) == "function"
        end,
        ask = function(id)
            return price(call(find(), id))
        end,
    })
end

local function plain(fn, id)
    return (fn(id))
end

-- The order says who is asked: DaylightUI's own, then what works with it, then others.
add("DaylightUI", function()
    return at(ns.DUI, "AuctionPrices", "Item") -- there only while its Auction House module is on
end, plain, "DaylightUI's Auction House module")

add("Glowey's Recipes", function()
    return at(_G, "DaylightRecipes", "API", "Price")
end, plain)

add("Auctionator", function()
    return at(_G, "Auctionator", "API", "v1", "GetAuctionPriceByItemID")
end, function(fn, id)
    return (fn("Lustre", id)) -- it wants to know who asks
end)
