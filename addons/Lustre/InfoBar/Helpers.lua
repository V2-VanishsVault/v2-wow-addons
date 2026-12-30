-- Other AddOns that know what the game does not tell (ADR-0140, ADR-0149). For each kind of data there is an ordered
-- list. One helper is asked, the others are not: the player is told where a number comes from.
--
-- Who is asked: the one the player picked (infoBar.helpers.<kind>, its id). While that is "auto", or the picked one is
-- not on: the one DaylightUI's own settings name for the same data, when there is such a setting; else the first that
-- is on.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar or {}
ns.InfoBar = IB

local kinds, byKind = {}, {}

--- A kind of data, in the order the page shows them. adds = what the player gets, in a few words. from = the name of
--- the choice who is asked.
function IB.HelperKind(kind, adds, from)
    if not byKind[kind] then
        byKind[kind] = { kind = kind, adds = adds, from = from, helpers = {} }
        kinds[#kinds + 1] = byKind[kind]
    end
end

--- Adds a helper to a kind; the best goes in first. helper.id = its short name in the player's settings: keep it once
--- shipped. helper.name = the title players know, helper.ready() = it is on and offers what we need, helper.ask(...) =
--- the answer or nil. helper.missing = what to name while it is not ready, when that is only a part of it.
--- helper.note = more about it for the page. More fields are the caller's own.
function IB.AddHelper(kind, helper)
    helper.id = helper.id or helper.name
    local list = byKind[kind].helpers
    list[#list + 1] = helper
end

--- fn() = the id of the helper DaylightUI's own settings name for this kind, or nil. where = the place of that setting.
function IB.FollowHelper(kind, where, fn)
    byKind[kind].where, byKind[kind].follow = where, fn
end

local function ready(helper)
    local ok, on = ns.Try(helper.ready)
    return ok and on == true
end

local function readyOne(entry, id)
    for _, helper in ipairs(entry.helpers) do
        if helper.id == id then
            return ready(helper) and helper or nil
        end
    end
end

-- The helper in use and why: "picked", "followed", "first" or "only". Nil when none is on. Asked for each thing in the
-- bags, so it makes no table.
local function inUse(entry)
    local helper = readyOne(entry, IB.Get("helpers." .. entry.kind))
    if helper then
        return helper, "picked"
    end
    if entry.follow then
        local ok, id = ns.Try(entry.follow)
        helper = ok and id ~= nil and readyOne(entry, id)
        if helper then
            return helper, "followed"
        end
    end
    local first
    for _, one in ipairs(entry.helpers) do
        if ready(one) then
            if first then
                return first, "first"
            end
            first = one
        end
    end
    return first, "only"
end

--- The helper in use for a kind, or nil and the name of the one to recommend.
function IB.Helper(kind)
    local entry = byKind[kind]
    if not entry then
        return nil
    end
    local helper = inUse(entry)
    if helper then
        return helper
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

--- For the page, a fresh list: { kind, adds, from, picked, where, on = how many are on, helpers = { { id, name,
--- missing, note, on, used, why } } }. picked = the id the player chose, also when it is not on, or "auto". missing and
--- note may be nil.
function IB.Helpers()
    local out = {}
    for _, entry in ipairs(kinds) do
        local used, why = inUse(entry)
        local picked = IB.Get("helpers." .. entry.kind)
        local row = { kind = entry.kind, adds = entry.adds, from = entry.from, where = entry.where }
        row.picked, row.on, row.helpers = "auto", 0, {}
        for _, helper in ipairs(entry.helpers) do
            local on = ready(helper)
            row.on = row.on + (on and 1 or 0)
            if helper.id == picked then
                row.picked = picked
            end
            row.helpers[#row.helpers + 1] = {
                id = helper.id,
                name = helper.name,
                missing = helper.missing,
                note = helper.note,
                on = on,
                used = helper == used,
                why = helper == used and why or nil,
            }
        end
        out[#out + 1] = row
    end
    return out
end

IB.HelperKind("professions", "What still gives you a skill point, also when gathering", "Skill points from")
IB.HelperKind("prices", "What the things in your bags would bring at the Auction House", "Prices from")
IB.HelperKind("characters", "Gold of characters Lustre has not seen yet", "Other characters from")
