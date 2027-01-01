-- The guide AddOns we know, each described by an adapter in Guides/, and the one that is set up. The rest of this AddOn
-- asks here, and never names a guide AddOn nor reads its fields. The adapter's contract is in CLAUDE.md.
-- One guide at a time (ADR-0123): only that one gets its look and the tabs, all others are left alone. If one runs, it
-- is that one. If more run, it is the player's pick, and the shared window asks for it (Welcome/Offer.lua).
-- A companion is an AddOn that is no guide, such as one that stands beside the guide's window. It never has the tabs,
-- and goes by its own switches, whichever guide is set up and also without one.
local ADDON, ns = ...

if not ns.me then
    return
end

local Guides = {}
ns.Guides = Guides

local all = {} -- in the .toc's order
local byId = {}
local running = {} -- "look:<id>" or "place:<id>" -> true while that part is on
local current -- the guide that is set up, or nil

--------------------------------------------------------------------------------------------------------------------
-- This character's saved table
--------------------------------------------------------------------------------------------------------------------

-- Which guide a character follows, and its last tab, belong to the character: guide AddOns are turned on for each
-- character apart, and one profile of DaylightUI may serve them all.
local SAVED = ADDON .. "CharDB"

--- This character's own value: "guide" (the id of the pick), "tab" (the last tab) or "theirs" (the other plugins that
--- the player chose instead of us, see Core/Rivals.lua).
function ns.GetOwn(key)
    local saved = _G[SAVED]
    return type(saved) == "table" and saved[key] or nil
end

function ns.SetOwn(key, value)
    if type(_G[SAVED]) ~= "table" then
        _G[SAVED] = {}
    end
    _G[SAVED][key] = value
end

--------------------------------------------------------------------------------------------------------------------
-- The adapters
--------------------------------------------------------------------------------------------------------------------

-- The companions' places need to hear of the quest list while one of them is on.
local function watchForPlaces()
    local any = false
    for _, guide in ipairs(all) do
        any = any or running[guide.placePart] == true
    end
    ns.Dock.Watch(any)
end

--- Adds a guide AddOn and gives its table, on which the adapter puts look, tabs and place. spec: id (small letters),
--- label (its name for the player), folders (any of them running means it is there), tested, companion.
function Guides.Add(spec)
    local id = spec.id
    assert(type(id) == "string" and not byId[id], "a guide needs an id of its own")
    local guide = {
        id = id,
        label = spec.label,
        folders = spec.folders,
        tested = spec.tested == true,
        companion = spec.companion == true,
        lookPart = "look:" .. id,
        tabsPart = "tabs:" .. id,
        placePart = "place:" .. id,
    }
    -- For all that the game or the guide AddOn calls. The first error stops this part of this guide, nothing else.
    guide.GuardLook = ns.Guard(guide.lookPart, function()
        running[guide.lookPart] = nil
        guide.look.Set(false)
    end)
    guide.GuardPlace = ns.Guard(guide.placePart, function()
        running[guide.placePart] = nil
        watchForPlaces()
        ns.AfterFight("home:" .. id, function()
            guide.place.Set(false)
        end)
    end)
    guide.GuardTabs = ns.Guard(guide.tabsPart, function()
        ns.Dock.Drop(guide)
    end)

    --- True while the tabs are on, and on this guide's window or waiting for it.
    function guide.IsHost()
        return ns.Dock.IsHost(guide)
    end
    --- The tab that is on this guide's window now: "guide", "quests", or nil while the quest list is not on it.
    function guide.Tab()
        return ns.Dock.TabOf(guide)
    end
    --- The window has come, gone, folded or become another one. Looks at it again in the next frame.
    function guide.Changed()
        ns.Dock.Changed(guide)
    end
    --- The window was laid out, moved or sized. Puts everything of ours in its place, at once.
    function guide.Moved()
        ns.Dock.Moved(guide)
    end
    --- The player starts (true) or ends (false) a drag of the window.
    function guide.Drag(moving)
        ns.Dock.Drag(guide, moving)
    end
    --- Opens the guide's tab if Quests is up: the player did something that asks for the guide. In a fight, after it.
    --- byItself = it was not the player, so it is not kept as their last tab.
    function guide.Open(byItself)
        ns.Dock.Open(guide, byItself == true)
    end
    --- The guide has something new, such as another step. A dot shows on its tab while Quests is up, in a fight too.
    function guide.News()
        ns.Dock.News(guide)
    end
    all[#all + 1] = guide
    byId[id] = guide
    return guide
end

--- All guides and companions we know, in order. Not to be changed.
function Guides.All()
    return all
end

--- The guide or companion with this id, or nil.
function Guides.Get(id)
    return byId[id]
end

--- True while that AddOn runs.
function Guides.IsLoaded(guide)
    for _, folder in ipairs(guide.folders) do
        if ns.IsLoaded(folder) then
            return true
        end
    end
    return false
end

--------------------------------------------------------------------------------------------------------------------
-- The one guide
--------------------------------------------------------------------------------------------------------------------

--- The guides that run, in order, without the companions.
function Guides.Running()
    local found = {}
    for _, guide in ipairs(all) do
        if not guide.companion and Guides.IsLoaded(guide) then
            found[#found + 1] = guide
        end
    end
    return found
end

--- The guide the player picked, running or not, or nil.
function Guides.Pick()
    local guide = byId[ns.GetOwn("guide")]
    return guide and not guide.companion and guide or nil
end

--- The guide we would work with, or nil, and true when only the player can tell. As Wanted(), but also while another
--- AddOn does our work.
function Guides.Choice()
    local found, pick = Guides.Running(), Guides.Pick()
    if pick and Guides.IsLoaded(pick) then
        return pick, false
    elseif #found > 1 then
        return current, true
    end
    return found[1], false
end

--- The guide that should be set up, or nil; and true when only the player can tell. A pick that does not run is kept:
--- the only other guide stands in for it. When a guide AddOn loads while playing, the one that is set up stays.
function Guides.Wanted()
    if ns.Rivals.Words() then
        return nil, false
    end
    return Guides.Choice()
end

--- The guide that is set up, or nil. In a fight it can still be another one than Wanted() says.
function Guides.Current()
    return current
end

--- The question which guide to use, for the shared window, or nil. It asks also while another AddOn does our work: the
--- pick decides what of that is in the way, so this question comes first (ADR-0198).
function Guides.Question()
    local _, ask = Guides.Choice()
    if not ask or ns.Rivals.Away() then
        return nil
    end
    local answers = {}
    for i, guide in ipairs(Guides.Running()) do
        answers[i] = {
            label = guide.label,
            click = function()
                Guides.SetPick(guide)
            end,
        }
    end
    return {
        id = "guide",
        title = "Which guide do you use?",
        text = "More than one guide AddOn is on. "
            .. ns.TITLE
            .. " works with one of them and leaves the others alone. "
            .. "You can change this later in DaylightUI's options, under "
            .. ns.TITLE
            .. ".",
        answers = answers,
    }
end

-- Takes the old guide down, all of it, and then sets the new one up.
local function settle()
    local wanted = (Guides.Wanted())
    if current and current ~= wanted then
        current = nil
        ns.Dock.Follow()
        Guides.FollowParts()
    end
    current = wanted
    if current then
        ns.Rivals.Look(current)
    end
    Guides.FollowParts()
    ns.Dock.Follow()
    ns.Ask.Follow() -- another AddOn may be in the way of this guide
end

--- The player picks this guide: in the question or on the page. Saved at once; in a fight it acts after it.
function Guides.SetPick(guide)
    ns.SetOwn("guide", guide.id)
    ns.Rivals.Look(guide) -- so that the next page of the window has all that is in its way
    ns.AfterFight("guide", settle)
    ns.RefreshPage()
end

--- Sets up what runs now. At login, and for each AddOn of ours that comes late. Only taking a guide down waits for the
--- end of a fight: the player chose the looks before it, so they go on at once (ADR-0122).
function Guides.Follow()
    ns.Rivals.Look()
    for _, guide in ipairs(all) do
        if guide.companion and Guides.IsLoaded(guide) then
            ns.Rivals.Look(guide)
        end
    end
    local guide = Guides.Choice()
    if guide then -- also while everything is stopped, so that one question names all
        ns.Rivals.Look(guide)
    end
    if current and current ~= Guides.Wanted() then
        Guides.FollowParts()
        ns.AfterFight("guide", settle)
        ns.Ask.Follow()
    else
        settle()
    end
end

--------------------------------------------------------------------------------------------------------------------
-- The parts with a switch of their own: a guide's look, and a companion's place
--------------------------------------------------------------------------------------------------------------------

--- What follows the switches of an adapter, in the page's order: { spec = guide.look or guide.place, name = the
--- guard's part, key = the setting (nil when there is nothing to switch), Guard, what = its name in an error }.
function Guides.Parts(guide)
    local parts = {}
    local function add(spec, name, prefix, guard, what)
        if spec then
            local key = spec.Set and prefix .. guide.id or nil
            parts[#parts + 1] = { spec = spec, name = name, key = key, Guard = guard, what = what .. guide.label }
        end
    end
    add(guide.look, guide.lookPart, "look_", guide.GuardLook, "the look of ")
    if guide.companion then
        add(guide.place, guide.placePart, "place_", guide.GuardPlace, "the place of ")
    end
    return parts
end

--- True for the guide that is set up, and for a companion that runs: the ones we may touch.
function Guides.IsOurs(guide)
    if guide.companion then
        return Guides.IsLoaded(guide)
    end
    return guide == current
end

local function wants(guide, part)
    return part.key ~= nil
        and Guides.IsOurs(guide)
        and ns.Get(part.key) == true
        and not ns.broken[part.name]
        and not ns.Rivals.Words(guide)
end

-- True while the part is not as its switch asks.
local function lags(guide, part)
    return wants(guide, part) ~= (running[part.name] == true)
end

-- field = "look" or "place": all parts of that kind.
local function followAll(field)
    for _, guide in ipairs(all) do
        for _, part in ipairs(Guides.Parts(guide)) do
            if part.spec == guide[field] and lags(guide, part) then
                local want = wants(guide, part)
                running[part.name] = want or nil
                part.Guard(part.spec.Set)(want)
            end
        end
    end
end

--- Makes all these parts follow their switches. For each change of one, and when another guide is set up.
--- The looks at once. A place moves a frame, which the game may protect, so it waits for the end of a fight.
function Guides.FollowParts()
    followAll("look")
    ns.AfterFight("places", function()
        followAll("place")
        watchForPlaces()
    end)
    ns.RefreshPage()
end

--- A line for the page about one of these parts, or nil.
function Guides.PartStatus(guide, part)
    if part.key and ns.broken[part.name] and ns.Get(part.key) then
        return ns.ErrorWords(part.what)
    elseif InCombatLockdown() and lags(guide, part) then -- DaylightUI, or we, hold the change back
        return "You are in a fight. This changes when it ends."
    elseif part.spec.Status then
        local ok, words = ns.Try(part.spec.Status)
        return ok and words or nil
    end
    return nil
end

--------------------------------------------------------------------------------------------------------------------
-- AddOns that come late
--------------------------------------------------------------------------------------------------------------------

--- Calls fn after each AddOn of an adapter that is installed and does not run yet has loaded. The game's own helper
--- listens, so without such an AddOn there is nothing of ours.
function Guides.WhenLate(fn)
    for _, guide in ipairs(all) do
        for _, folder in ipairs(guide.folders) do
            if not ns.IsLoaded(folder) and C_AddOns.DoesAddOnExist(folder) then
                EventUtil.ContinueOnAddOnLoaded(folder, function()
                    ns.Try(fn)
                end)
            end
        end
    end
end
