-- Other AddOns that know what the game does not tell (ADR-0140). For each kind of data there is an ordered list. The
-- first helper that is on is asked, the others are not: the player is told where a number comes from.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar or {}
ns.InfoBar = IB

local kinds, byKind = {}, {}

--- A kind of data, in the order the page shows them. adds = what the player gets, in a few words.
function IB.HelperKind(kind, adds)
    if not byKind[kind] then
        byKind[kind] = { kind = kind, adds = adds, helpers = {} }
        kinds[#kinds + 1] = byKind[kind]
    end
end

--- Adds a helper to a kind; the best goes in first. helper.name = the title players know, helper.ready() = it is on
--- and offers what we need, helper.ask(...) = the answer or nil. helper.missing = what to name while it is not ready,
--- when that is only a part of it. More fields are the caller's own.
function IB.AddHelper(kind, helper)
    local list = byKind[kind].helpers
    list[#list + 1] = helper
end

local function ready(helper)
    local ok, on = ns.Try(helper.ready)
    return ok and on == true
end

--- The helper in use for a kind, or nil and the name of the one to recommend.
function IB.Helper(kind)
    local entry = byKind[kind]
    if not entry then
        return nil
    end
    for _, helper in ipairs(entry.helpers) do
        if ready(helper) then
            return helper
        end
    end
    local best = entry.helpers[1]
    return nil, best and (best.missing or best.name)
end

--- Asks the helper in use. Returns its answers, or nil when there is none or it has none.
function IB.Ask(kind, ...)
    local helper = IB.Helper(kind)
    if not helper then
        return nil
    end
    local ok, first, second, third = ns.Try(helper.ask, ...)
    if ok then
        return first, second, third
    end
end

--- For the page: { kind, adds, helpers = { { name, missing, on, used } } }, a fresh list. missing may be nil.
function IB.Helpers()
    local out = {}
    for _, entry in ipairs(kinds) do
        local row, used = { kind = entry.kind, adds = entry.adds, helpers = {} }, false
        for _, helper in ipairs(entry.helpers) do
            local on = ready(helper)
            row.helpers[#row.helpers + 1] = {
                name = helper.name,
                missing = helper.missing,
                on = on,
                used = on and not used,
            }
            used = used or on
        end
        out[#out + 1] = row
    end
    return out
end

IB.HelperKind("professions", "What still gives you a skill point, also when gathering")
IB.HelperKind("prices", "What the things in your bags would bring at the Auction House")
IB.HelperKind("characters", "Gold of characters Lustre has not seen yet")
