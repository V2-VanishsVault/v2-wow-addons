-- What was going on when an error happened: the zone, a fight or not, how long after login, the game's build.
--
-- Capture.Drain calls Context.Now once for all the errors it takes, one frame after they happened, and never
-- from the error handler. So it costs the same for one error or for two hundred. In rare cases a fight begins
-- or ends in that one frame. A problem keeps the latest context only.
--
-- A context is { fight = true or false, zone = text, place = "none", "party", ..., up = seconds after login,
-- build = "1.60.1 (71427)" }. Each but fight may be missing; `up` is while the game still loads.
local addonName, ns = ...

local Context = {}
ns.Context = Context

local Capture, Text = ns.Capture, ns.Text

local MAX_ZONE = 80
local PLACES = {
    none = "the open world",
    party = "a dungeon",
    raid = "a raid",
    pvp = "a battleground",
    arena = "an arena",
    scenario = "a scenario",
}

local loginAt -- GetTime() at PLAYER_LOGIN

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function()
    loginAt = GetTime()
end)
events:RegisterEvent("PLAYER_LOGIN")

local function ask(fn)
    if type(fn) == "function" then
        return fn()
    end
end

function Context.Now()
    local zone = Capture.Readable((ask(GetRealZoneText)))
    local _, place = ask(IsInInstance)
    return {
        fight = InCombatLockdown() == true,
        zone = zone and zone ~= "" and ns.Report.Cut(zone, MAX_ZONE) or nil,
        place = Capture.Readable(place),
        up = loginAt and math.max(0, math.floor(GetTime() - loginAt)) or nil,
        build = ns.Report.Client(),
    }
end

-- "40 seconds", "1 minute", "2 hours 5 minutes".
local function span(seconds)
    local function many(n, word)
        return n .. " " .. word .. (n == 1 and "" or "s")
    end
    if seconds < 60 then
        return many(seconds, "second")
    end
    local minutes = math.floor(seconds / 60)
    if minutes < 60 then
        return many(minutes, "minute")
    end
    local rest = minutes % 60
    return many(math.floor(minutes / 60), "hour") .. (rest > 0 and " " .. many(rest, "minute") or "")
end

--- A problem's context in words: { zone, fight, when, build }, or nil when it has none. A zone or a build
--- may be missing. Saved values of a wrong type count as missing.
function Context.Words(problem)
    local context = type(problem.context) == "table" and problem.context or nil
    if not context then
        return nil
    end
    local zone = Capture.Readable(context.zone)
    local place = PLACES[context.place]
    local up = type(context.up) == "number" and context.up or nil
    return {
        zone = zone and zone .. (place and " (" .. place .. ")" or "") or place,
        fight = context.fight == true and "yes" or "no",
        when = up and span(up) .. " after login" or "while the game was loading",
        build = Capture.Readable(context.build),
    }
end

--- The other AddOns in a problem's stack, as their folders, in the order they stand there.
function Context.Others(problem)
    local out, seen = {}, {}
    for line in string.gmatch(Capture.Readable(problem.stack) or "", "[^\n]+") do
        local folder = Text.FolderOf(line)
        if
            folder
            and folder ~= problem.addon
            and folder ~= addonName
            and not string.find(folder, "^Blizzard_")
            and not seen[folder]
        then
            seen[folder] = true
            out[#out + 1] = folder
        end
    end
    return out
end

Context.UNKNOWN = "Not known: it was caught by an older Lightning Bug."

--- The Context tab: lines of text.
function Context.Describe(problem)
    local lines = {}
    local words = Context.Words(problem)
    if problem.addon then
        local first, last, now = problem.firstVersion, problem.lastVersion, ns.Store.VersionOf(problem.addon)
        if first and last and first ~= last then
            lines[#lines + 1] = string.format("%s: first seen with %s, last with %s.", problem.addon, first, last)
        elseif last or first then
            lines[#lines + 1] = string.format("%s: seen with %s.", problem.addon, last or first)
        else
            lines[#lines + 1] = problem.addon .. ": its version is not known."
        end
        if first and now and first ~= now then
            lines[#lines + 1] = string.format("First seen with %s. You have %s now.", first, now)
        end
        local since = ns.Store.NewSince(problem)
        if since then
            lines[#lines + 1] = "New since " .. since .. "."
        end
        lines[#lines + 1] = ""
    end
    if words then
        lines[#lines + 1] = "The last time it happened:"
        lines[#lines + 1] = "Zone: " .. (words.zone or "not known")
        lines[#lines + 1] = "In a fight: " .. words.fight
        lines[#lines + 1] = "When: " .. words.when
        lines[#lines + 1] = "Game: " .. (words.build or "not known")
    else
        lines[#lines + 1] = Context.UNKNOWN
    end
    lines[#lines + 1] = ""
    local others = Context.Others(problem)
    lines[#lines + 1] = #others > 0 and "Other AddOns in the stack: " .. table.concat(others, ", ")
        or "No other AddOn is in the stack."
    return table.concat(lines, "\n")
end
