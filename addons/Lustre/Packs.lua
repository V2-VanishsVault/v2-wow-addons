-- Packs (docs/plan/lustre-packs.md, ADR-0152): AddOns of ours with more art for Lustre. A pack is data: a list and its
-- pictures. It loads on demand, and only Lustre asks for it: when a design of it is picked, or when its page opens.
-- Never in a fight. There are two kinds: "circles" (Lustre Circles) and "postcards" (Lustre Postcards, the painted
-- places of Flights).
--
-- Its folder name never changes once shipped: it is in the paths of the pictures. Its list is checked entry by entry,
-- because a pack and a Lustre of different ages meet here. What is wrong is left out and reported.
--
-- Lustre reads the list with C_AddOns.GetAddOnLocalTable. No AddOn we know of uses that call, so should the game refuse
-- it, the pack has one global with the same table.
local _, ns = ...
if not ns.me then
    return
end

local Packs = {
    -- Where every AddOn of this repository is released. No link of a store: a pack has none until it is out.
    LINK = "https://github.com/V2-VanishsVault/v2-wow-addons/releases",
}
ns.Packs = Packs

local DISABLED = 0 -- Enum.AddOnEnableState.None

local PACKS = {
    circles = {
        addon = "LustreCircles",
        title = "Lustre Circles",
        global = "LustreCirclesPack",
        api = 1, -- the version of the list's form this Lustre reads
        out = false, -- whether players can download it. True in the release that comes after the pack's first
        -- What is in it, so that Lustre can name a circle of a pack that is not there. In the order of the classes.
        designs = {
            { id = "pyre", label = "Pyre", class = "MAGE", tree = 2 },
            { id = "glacier", label = "Glacier", class = "MAGE", tree = 3 },
            { id = "cinderfall", label = "Cinderfall", class = "WARLOCK", tree = 3 },
            { id = "bloodrage", label = "Bloodrage", class = "WARRIOR", tree = 2 },
            { id = "bulwark", label = "Bulwark", class = "WARRIOR", tree = 3 },
            { id = "riposte", label = "Riposte", class = "ROGUE", tree = 2 },
            { id = "nightfall", label = "Nightfall", class = "ROGUE", tree = 3 },
            { id = "aegis", label = "Aegis", class = "PALADIN", tree = 2 },
            { id = "verdict", label = "Verdict", class = "PALADIN", tree = 3 },
            { id = "concord", label = "Concord", class = "PRIEST", tree = 1 },
            { id = "umbra", label = "Umbra", class = "PRIEST", tree = 3 },
            { id = "moonwheel", label = "Moonwheel", class = "DRUID", tree = 1 },
            { id = "fangandclaw", label = "Fang and Claw", class = "DRUID", tree = 2 },
            { id = "deadeye", label = "Deadeye", class = "HUNTER", tree = 2 },
            { id = "snare", label = "Snare", class = "HUNTER", tree = 3 },
            { id = "windfury", label = "Windfury", class = "SHAMAN", tree = 2 },
            { id = "tidecaller", label = "Tidecaller", class = "SHAMAN", tree = 3 },
        },
    },
    postcards = {
        addon = "LustrePostcards",
        title = "Lustre Postcards",
        global = "LustrePostcardsPack",
        api = 1,
        out = false,
        designs = {}, -- nobody picks one, so Lustre names none. Flights/Places.lua has the places
    },
}

--- What a pack is: { addon, title, out, designs = { { id, label, class, tree } } }.
function Packs.About(kind)
    return PACKS[kind]
end

--- What a pack has under an id: { id, label, class, tree }, or nil.
function Packs.Known(kind, id)
    for _, one in ipairs(PACKS[kind].designs) do
        if one.id == id then
            return one
        end
    end
end

--- Which design of a pack is for a tree of a class, or nil.
function Packs.ForTree(kind, class, tree)
    for _, one in ipairs(PACKS[kind].designs) do
        if one.class == class and one.tree == tree then
            return one
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- What the game says about it
-- ---------------------------------------------------------------------------------------------

-- This character as the AddOn list knows it. nil when the game hides it.
local function character()
    local guid = UnitGUID("player")
    return not issecretvalue(guid) and type(guid) == "string" and guid or nil
end

--- How a pack stands. It loads nothing. The words:
---   "loaded"   its designs are in our lists
---   "ready"    installed and switched on: Packs.Load loads it
---   "missing"  not installed
---   "off"      installed, but switched off in the AddOn list
---   "newer"    it needs a newer Lustre
---   "older"    this Lustre needs a newer one of it
---   "error"    it did not load; the second answer is why, in the game's words or ours, or nil
function Packs.State(kind)
    local pack = PACKS[kind]
    if pack.loaded then
        return "loaded"
    elseif pack.failed then
        return "error", pack.why
    elseif not C_AddOns.DoesAddOnExist(pack.addon) then
        return "missing"
    elseif C_AddOns.GetAddOnEnableState(pack.addon, character()) == DISABLED then
        return "off"
    end
    local api = tonumber(C_AddOns.GetAddOnMetadata(pack.addon, "X-Lustre-Pack-Api")) or 0
    if api ~= pack.api then
        return api > pack.api and "newer" or "older"
    end
    return "ready"
end

-- ---------------------------------------------------------------------------------------------
-- Checking a circle: the form is at the head of CircleDesigns.lua
-- ---------------------------------------------------------------------------------------------

local CLASSES = {
    WARRIOR = true,
    PALADIN = true,
    HUNTER = true,
    ROGUE = true,
    PRIEST = true,
    SHAMAN = true,
    MAGE = true,
    WARLOCK = true,
    DRUID = true,
}
local NO_TABLE = "it is no table"
local KINDS = { glow = true, line = true, orbit = true, bloom = true, warm = true, hot = true } -- of Circles.lua
local MOST_LAYERS = 8 -- the sublevels below the shimmer

local function isNumber(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

-- { first type, second type, ... }: as many as said, more do no harm. "n" = a number, "s" = a word.
local function row(value, types)
    if type(value) ~= "table" then
        return false
    end
    for i = 1, #types do
        local one = value[i]
        if string.sub(types, i, i) == "n" then
            if not isNumber(one) then
                return false
            end
        elseif type(one) ~= "string" or one == "" then
            return false
        end
    end
    return true
end

local function colors(value, count)
    if type(value) ~= "table" or #value < 2 or #value > 5 or count and #value ~= count then
        return false
    end
    for _, one in ipairs(value) do
        if not row(one, "nnn") then
            return false
        end
    end
    return true
end

local function layerProblem(design, layer)
    if type(layer) ~= "table" or not (row(layer[1], "sss") and (layer[1][4] == nil or row(layer[1], "ssss"))) then
        return "pictures"
    elseif layer[2] ~= nil and not design.turn[layer[2]] then
        return "turn"
    elseif not KINDS[layer[3]] then
        return "color"
    elseif not isNumber(layer[4]) or layer.small ~= nil and not isNumber(layer.small) then
        return "strength"
    end
    local veil = layer.veil
    if veil and not row(veil, "snn") and not (veil == true and design.veil) then
        return "veil"
    end
end

--- What is wrong with a design, as a word or two, or nil. A layer's picture takes three masks at the most, because
--- there are no more kinds than its own, the wedge and one veil.
function Packs.CircleProblem(design)
    if type(design) ~= "table" then
        return NO_TABLE
    elseif type(design.id) ~= "string" or not string.find(design.id, "^[%l%d]+$") then
        return "id"
    elseif type(design.label) ~= "string" or design.label == "" then
        return "label"
    elseif not CLASSES[design.class] then
        return "class"
    elseif not isNumber(design.tree) or design.tree < 1 or design.tree > 3 or design.tree % 1 ~= 0 then
        return "tree"
    elseif not isNumber(design.size) or design.size < 2 or design.size > 10 then
        return "size"
    end
    local gradient = design.gradient
    if type(gradient) ~= "table" or type(gradient.name) ~= "string" or not colors(gradient.stops) then
        return "gradient"
    elseif gradient.line ~= nil and not colors(gradient.line, #gradient.stops) then
        return "gradient line"
    elseif type(design.turn) ~= "table" then
        return "turn"
    end
    for _, seconds in pairs(design.turn) do
        if not isNumber(seconds) or seconds == 0 then
            return "turn"
        end
    end
    if design.veil ~= nil and not row(design.veil, "snn") then
        return "veil"
    elseif type(design.layers) ~= "table" or #design.layers < 1 or #design.layers > MOST_LAYERS then
        return "number of layers"
    end
    for i, layer in ipairs(design.layers) do
        local problem = layerProblem(design, layer)
        if problem then
            return problem .. " of layer " .. i
        end
    end
    if type(design.shimmer) ~= "table" or type(design.places) ~= "table" or #design.places < 1 then
        return "shimmer or places"
    end
    for _, one in ipairs(design.shimmer) do
        if not (row(one, "nsn") and design.layers[one[1]] and KINDS[one[2]]) then
            return "shimmer"
        end
    end
    for _, one in ipairs(design.places) do
        if not (row(one, "snn") and design.turn[one[1]]) then
            return "places"
        end
    end
    if not row(design.breathe, "nn") then
        return "breathe"
    elseif not row(design.wedge, "snn") or design.wedge[3] == 0 then
        return "wedge"
    elseif not row(design.spark, "snn") or design.spark.rise ~= nil and not isNumber(design.spark.rise) then
        return "spark"
    end
end

--- The same for a postcard: { id = a place of Flights/Places.lua }. Its picture is <folder><id>.blp, 1024 x 512.
function Packs.PostcardProblem(design)
    if type(design) ~= "table" then
        return NO_TABLE
    elseif type(design.id) ~= "string" then
        return "id"
    elseif not ns.FlightPlaces.Find(design.id) then
        return "Lustre does not know this place"
    end
end

local PROBLEM = { circles = Packs.CircleProblem, postcards = Packs.PostcardProblem }

-- ---------------------------------------------------------------------------------------------
-- Loading
-- ---------------------------------------------------------------------------------------------

local listeners = {}

--- fn(designs) runs once the pack is loaded, with those of its designs that are in order.
function Packs.OnLoaded(kind, fn)
    listeners[kind] = listeners[kind] or {}
    table.insert(listeners[kind], fn)
end

local function fail(pack, why)
    pack.failed, pack.why = true, why
    return false
end

-- The table the pack's files share.
local function listOf(pack)
    local found
    if type(C_AddOns.GetAddOnLocalTable) == "function" then
        local ok, answer = ns.Try(C_AddOns.GetAddOnLocalTable, pack.addon)
        found = ok and type(answer) == "table" and type(answer.designs) == "table" and answer or nil
    end
    return found or _G[pack.global]
end

local function take(kind, pack)
    local list = listOf(pack)
    if type(list) ~= "table" or type(list.designs) ~= "table" or type(list.folder) ~= "string" then
        ns.Report("Lustre: " .. pack.title .. " loaded, but its list cannot be read.")
        return fail(pack, "Its list cannot be read.")
    elseif list.api ~= pack.api or list.kind ~= kind then
        return fail(pack, "Its list is of another version.")
    end
    local good, taken = {}, {}
    for i, design in ipairs(list.designs) do
        local problem = PROBLEM[kind](design)
        if not problem and taken[design.id] then
            problem = "the id is there twice"
        end
        if problem then
            local name = type(design) == "table" and type(design.id) == "string" and design.id or "number " .. i
            ns.Report("Lustre: " .. pack.title .. ", design " .. name .. " is left out: " .. problem)
        else
            taken[design.id] = true
            design.folder = list.folder
            good[#good + 1] = design
        end
    end
    pack.loaded, pack.failed, pack.why = true, nil, nil
    for _, fn in ipairs(listeners[kind] or {}) do
        ns.Try(fn, good)
    end
    return true
end

local waiting -- a frame, once a pack had to wait for the end of a fight
local wanted = {}

--- Loads a pack that is "ready", in a fight only after it. Asking again does no harm; after an error only Packs.Retry
--- tries again. True once it is loaded.
function Packs.Load(kind)
    local pack = PACKS[kind]
    local state = Packs.State(kind)
    if state ~= "ready" or pack.busy then
        return state == "loaded"
    elseif InCombatLockdown() then
        wanted[kind] = true
        if not waiting then
            waiting = CreateFrame("Frame")
            waiting:SetScript("OnEvent", function(self)
                self:UnregisterAllEvents()
                for one in pairs(wanted) do
                    wanted[one] = nil
                    Packs.Load(one)
                end
            end)
        end
        waiting:RegisterEvent("PLAYER_REGEN_ENABLED")
        return false
    end
    pack.busy = true
    local ok, loaded, why = ns.Try(C_AddOns.LoadAddOn, pack.addon)
    pack.busy = nil
    if not ok or not loaded then
        return fail(pack, ok and type(why) == "string" and _G["ADDON_" .. why] or nil)
    end
    return take(kind, pack)
end

--- Tries again after an error.
function Packs.Retry(kind)
    local pack = PACKS[kind]
    pack.failed, pack.why = nil, nil
    return Packs.Load(kind)
end

--- Switches a pack on in the AddOn list, for this character, and loads it. Not in a fight.
function Packs.SwitchOn(kind)
    if InCombatLockdown() then
        ns.Say(PACKS[kind].title .. " can be switched on after the fight.")
        return false
    end
    C_AddOns.EnableAddOn(PACKS[kind].addon, character())
    ns.Try(C_AddOns.SaveAddOns)
    return Packs.Load(kind)
end
