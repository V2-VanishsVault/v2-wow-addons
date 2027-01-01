-- What Guide Tandem gives the shared window for the welcome, the news and the overlaps (ADR-0198): the question which
-- guide (Core/Guides.lua, ADR-0123) and the one row for all plugins that do the same work (Core/Rivals.lua, ADR-0124).
-- The last file of all: an error here takes nothing away but the questions. The page still has the menu of guides.
local ADDON, ns = ...

local lib = LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
if not ns.me or not lib or not ns.WelcomeBase or not ns.Overview then
    return
end

local Guides, Rivals = ns.Guides, ns.Rivals
local offer = ns.WelcomeBase("GuideTandemWelcomeDB")
offer.order, offer.command = 2, "/dui tandem"

--- Somebody whose character has saved a pick or a tab had Guide Tandem before there was a welcome.
function offer.Old()
    return _G["GuideTandemCharDB"] ~= nil
end

--- Without a guide there is nothing to show: the welcome comes with the first one.
function offer.Ready()
    return #Guides.Running() > 0
end

function offer.Cover()
    if offer.Ready() then
        return nil
    end
    local names = {}
    for _, guide in ipairs(Guides.All()) do
        if not guide.companion then
            names[#names + 1] = guide.label
        end
    end
    local last = table.remove(names)
    return "No guide AddOn is running. Turn on " .. table.concat(names, ", ") .. " or " .. last .. " in the AddOn list."
end

function offer.Why(feature)
    if feature.id ~= "dock" and feature.id ~= "look" then
        return nil
    elseif Rivals.Words() then
        return Rivals.Words()
    end
    local guide = Guides.Current()
    if feature.id == "look" or not guide then
        return nil
    elseif ns.broken[guide.tabsPart] then
        return "An error switched this off. Type /reload to turn it on again."
    elseif not guide.tabs then
        return "There are no tabs for " .. guide.label .. " yet."
    end
end

offer.Question = Guides.Question

function offer.Overlaps()
    return { Rivals.Row() }
end

offer.Answer, offer.Keep = Rivals.Answer, Rivals.Keep

--- For Core/: something changed that may bring a question, and the player wants to choose again.
ns.Ask.Follow = function()
    ns.Try(lib.Changed)
end
ns.Ask.Open = function()
    return lib.Open(ADDON, "overlaps")
end

lib.Add(offer)
