-- Which names AddOns put into the shared space (_G, where every AddOn and the game keep their globals), and which
-- of them look like a forgotten `local`.
--
-- The game says who wrote a name last: issecurevariable(name) gives false and the AddOn's folder. It is not in the
-- game's documentation; research 43 measured it (50,812 names listed in 15 ms, all asked in about 77 ms). Who had
-- the name before, nobody knows.
--
-- Values belong to others. We ask only for their type, with rawget, so no foreign code runs; nothing of a value is
-- called, compared, shown or saved. One walk through the names goes first, in one go: a name added between two
-- halves of it would break it. The questions follow in slices (Slices.lua). Never in a fight.
local _, ns = ...

local Globals = {}
ns.Globals = Globals

local Capture = ns.Capture
local readable = Capture.Readable

-- The three groups, in the order of the page.
Globals.ODD, Globals.OTHER, Globals.EXPECTED = 1, 2, 3
Globals.NOBODY = "No AddOn is named" -- typed in chat, or the game does not say

local SHORT = 3 -- letters
local LEAST_OWN = 3 -- a shorter folder or title would stand at the start of too many names

-- Names that are nearly always meant to be local, in small letters.
local COMMON = {}
for name in
    string.gmatch(
        "addon addonname args bottom button buttons callback child children color colors config count counter current "
            .. "data debug default enabled entry event events flag font frame frames func handler header height icon "
            .. "index info item items label left line lines list loaded message name names namespace number offset "
            .. "options parent player point prefix result results right self settings size spell start state status "
            .. "string temp test text texture title total unit value values version width",
        "%S+"
    )
do
    COMMON[name] = true
end

local PREFIXES = { { "^SLASH_", "slash command" }, { "^BINDING_", "key binding" } }
local KINDS = { string = "text", boolean = "yes or no" }

--- What a name holds: "frame", "table", "function", "text", "number" and so on, or "hidden" for a secret.
function Globals.Kind(name)
    local value = rawget(_G, name)
    if Capture.IsSecret(value) then
        return "hidden"
    end
    local kind = type(value)
    if kind == "table" then
        -- A question: a table the game locks raises an error, and then it is just a table. The userdata at 0 is
        -- what every frame has.
        local ok, inside = pcall(rawget, value, 0)
        if ok and type(inside) == "userdata" then
            return "frame"
        end
    end
    return KINDS[kind] or kind
end

local function plain(text)
    return (string.gsub(string.lower(text), "[^%w]", ""))
end

-- What we know about an AddOn's own names: the starts it may use, and its saved variables.
local function ownNames(folder)
    local own = { starts = {}, saved = {} }
    for _, text in ipairs({ folder, ns.Replace.Names({ folder }) }) do
        local start = plain(text)
        if #start >= LEAST_OWN then
            own.starts[#own.starts + 1] = start
        end
    end
    -- Whether the game hands these two fields out is not known. Without them such a name is only "other".
    for _, field in ipairs({ "SavedVariables", "SavedVariablesPerCharacter" }) do
        for name in string.gmatch(ns.Authors.Field(folder, field) or "", "[^,%s]+") do
            own.saved[name] = true
        end
    end
    return own
end

--- The group of a name and why it is there. own: what ownNames() gives, or nil when no AddOn is named.
function Globals.Judge(name, kind, own)
    for _, prefix in ipairs(PREFIXES) do
        if string.find(name, prefix[1]) then
            return Globals.EXPECTED, prefix[2]
        end
    end
    if own and own.saved[name] then
        return Globals.EXPECTED, "saved variable"
    end
    local bare = plain(name)
    for _, start in ipairs(own and own.starts or {}) do
        if string.sub(bare, 1, #start) == start then
            return Globals.EXPECTED, "named after the AddOn"
        end
    end
    if kind == "frame" then
        return Globals.EXPECTED, "a frame"
    elseif #name <= SHORT then
        return Globals.ODD, "very short"
    elseif COMMON[string.lower(name)] then
        return Globals.ODD, "a common word"
    end
    return Globals.OTHER, ""
end

--- Whether the client can say who made a name.
function Globals.CanAsk()
    return type(issecurevariable) == "function"
end

local function outOfFight()
    return not InCombatLockdown()
end

--- Looks at every name. Calls done(result, why, run) once: result is { addons, asked, refused }, or nil with why
--- "fight" or "broken". An AddOn is { folder (or nil), names = { { name, kind, group, why } }, counts by group }.
--- Returns the run (Slices.Run), to stop it, or nil and why when it did not start: "fight" or "cannot".
function Globals.Look(done)
    if not Globals.CanAsk() then
        return nil, "cannot"
    elseif not outOfFight() then
        return nil, "fight"
    end
    local names, at = nil, 0
    local result = { addons = {}, asked = 0, refused = 0 }
    local byFolder, owns = {}, {}

    local function keep(name, folder)
        local key = folder or Globals.NOBODY
        local addon = byFolder[key]
        if not addon then
            addon = { folder = folder, names = {}, counts = { 0, 0, 0 } }
            byFolder[key], result.addons[#result.addons + 1] = addon, addon
            owns[key] = folder and ownNames(folder) or nil
        end
        local kind = Globals.Kind(name)
        local group, why = Globals.Judge(name, kind, owns[key])
        addon.counts[group] = addon.counts[group] + 1
        addon.names[#addon.names + 1] = { name = name, kind = kind, group = group, why = why }
    end
    local function step()
        if not names then
            names = {}
            for name in pairs(_G) do
                if type(name) == "string" then
                    names[#names + 1] = name
                end
            end
            return false
        end
        at = at + 1
        local name = names[at]
        if not name then
            return true
        end
        -- A question: a name the game will not answer for is counted, and the page says how many.
        local ok, secure, folder = pcall(issecurevariable, name)
        if not ok or Capture.IsSecret(secure) then
            result.refused = result.refused + 1
        elseif not secure then
            folder = readable(folder)
            -- "*** TaintForced ***" and the like: the game's own marks, no folder.
            keep(name, folder and folder ~= "" and not string.find(folder, "^%*") and folder or nil)
        end
        result.asked = result.asked + 1
        return false
    end
    return ns.Slices.Run("looking at the globals", step, function(finished, run)
        if finished then
            done(result, nil, run)
        else
            done(nil, outOfFight() and "broken" or "fight", run)
        end
    end, outOfFight)
end
