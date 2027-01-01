-- What Sundry gives the shared window for the welcome and the news (ADR-0198): who is an old player, and why a helper
-- cannot run now. No other AddOn is in its way. The last file of all: an error here takes no helper away.
local _, ns = ...

local lib = LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
if not ns.me or not lib or not ns.WelcomeBase or not ns.Overview then
    return
end

local offer = ns.WelcomeBase("SundryWelcomeDB")
offer.order, offer.command = 3, "/dui sundry"

--- Somebody whose character has saved something had Sundry before there was a welcome.
function offer.Old()
    return SundryCharDB ~= nil
end

-- A feature's id in overview.json is the id of its helper.
local function helperOf(id)
    for _, helper in ipairs(ns.Helpers.Built()) do
        if helper.id == id then
            return helper
        end
    end
end

function offer.Why(feature)
    local helper = helperOf(feature.id)
    if not helper then
        return "This helper is not there."
    elseif ns.broken[helper.id] then
        return "An error switched this off. Type /reload to turn it on again."
    end
    return ns.Helpers.MissingWords(helper)
end

lib.Add(offer)
