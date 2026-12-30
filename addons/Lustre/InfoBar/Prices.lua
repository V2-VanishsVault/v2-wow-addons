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

local function add(id, name, find, call, more)
    more = more or {}
    IB.AddHelper("prices", {
        id = id,
        name = name,
        missing = more.missing,
        note = more.note,
        ready = function()
            return type(find()) == "function"
        end,
        ask = function(item)
            return price(call(find(), item))
        end,
    })
end

local function plain(fn, id)
    return (fn(id))
end

-- The order says who is asked first: DaylightUI's own, then what works with it, then others.
add("daylight", "DaylightUI", function()
    return at(ns.DUI, "AuctionPrices", "Item") -- there only while its Auction House module is on
end, plain, { missing = "DaylightUI's Auction House module", note = "Only what its own scans saw" })

add("glowey", "Glowey's Recipes", function()
    return at(_G, "DaylightRecipes", "API", "Price")
end, plain, { note = "Its own settings say whose prices it gives" })

add("auctionator", "Auctionator", function()
    return at(_G, "Auctionator", "API", "v1", "GetAuctionPriceByItemID")
end, function(fn, id)
    return (fn("Lustre", id)) -- it wants to know who asks
end)

-- DaylightUI has one setting for whose prices count, "Profit prices from" on its Professions page. There only while
-- that module is on. "daylight" is also what it says when nobody touched it, and then the order above decides anyway.
IB.FollowHelper("prices", "DaylightUI's Professions page", function()
    local source = ns.API.GetSetting("Professions", "profitPrices")
    return source == "auctionator" and source or nil
end)
