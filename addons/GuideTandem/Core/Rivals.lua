-- Other AddOns that dress or dock the same windows, or the quest tracker. Only one can do it, and the owner's rule is
-- that players have either ours or theirs (ADR-0122). While one is in the way we do nothing there, and ask once which
-- plugin the player wants (ADR-0124). Only that click turns another AddOn off, for this character, with one reload.
-- This is the only place that knows of them: no other file makes room for one.
-- Addon Skins dresses dozens of AddOns, so it is in the way only of the guide or companion that it has a part for, and
-- it is never turned off whole: only its switch for that part.
local _, ns = ...

if not ns.me then
    return
end

local Rivals = {}
ns.Rivals = Rivals

local API = ns.API

local LIST = { -- its folder, its name for the player, and what it does to the same windows
    { "DaylightPolestar", "Daylight Polestar", "the look of Polestar, and its place on the quest tracker" },
    { "DaylightSPF", "Daylight SPF", "the look of Shortest Path Forever, and its place on the quest tracker" },
    { "ZygorForgeSkin", "Zygor Forge Skin", "the look of Zygor Guides" },
    { "XpieUI_Zygor", "XpieUI's Zygor skin", "the look of Zygor Guides" },
    { "KstyleUI_Skins", "KstyleUI's skins", "the look of Zygor Guides, and of other AddOns" },
}

local SKINS, SKINS_TITLE = "DaylightAddonSkins", "Addon Skins"
-- The parts of Addon Skins that matter to us: the id of our adapter -> its switch there.
local PARTS = { polestar = "Polestar", restedxp = "RXPGuides", spf = "ShortestPathForever" }

-- What was found stays until a reload: what the other AddOn has done to the windows stays too.
-- An entry: { id, title, does, folder } for one that stops everything, { id, title, does, guide, words } for a part.
local found = {} -- in order
local byId = {} -- a folder, or "skins:" and the id of an adapter -> its entry
local all -- the words for the page while one stops everything

local later = {} -- id -> true: the player said Not now to it
local asked = false -- the player opened the question on the page

-- True while Addon Skins dresses the guide or companion with this id. Two of DaylightUI's own calls tell it. A module
-- that is off has no settings to read, so ask for the module first. The .toc lets it start before us.
local function skins(id)
    local part = PARTS[id]
    return part ~= nil
        and ns.IsLoaded(SKINS)
        and API.IsModuleEnabled("Skins")
        and API.IsModuleEnabled(SKINS)
        and API.GetSetting(SKINS, part) ~= false
end

-- "A", "A and B", "A, B and C". Each name once. nil for none.
local function join(names)
    local list, seen = {}, {}
    for _, name in ipairs(names) do
        if not seen[name] then
            seen[name] = true
            list[#list + 1] = name
        end
    end
    local last = table.remove(list)
    return #list > 0 and table.concat(list, ", ") .. " and " .. last or last
end

-- What is in the way now. A part for a guide only counts while that guide is the one we work with.
local function inTheWay()
    local out = {}
    for _, one in ipairs(found) do
        if not one.guide or one.guide.companion or one.guide == ns.Guides.Choice() then
            out[#out + 1] = one
        end
    end
    return out
end

-- "A and B" for these: the titles of the AddOns that stop everything, and the guides and companions of the parts.
-- Either is nil when there is none.
local function split(list)
    local addons, parts = {}, {}
    for _, one in ipairs(list) do
        if one.guide then
            parts[#parts + 1] = one.guide.label
        else
            addons[#addons + 1] = one.title
        end
    end
    return join(addons), join(parts)
end

local function titles(list)
    local out = {}
    for i, one in ipairs(list) do
        out[i] = one.title
    end
    return join(out)
end

local function add(one)
    if not byId[one.id] then
        byId[one.id] = one
        found[#found + 1] = one
    end
end

-- The rivals that the player chose instead of us, as a set of their ids. Kept for this character.
local function theirs()
    local saved = ns.GetOwn("theirs")
    return type(saved) == "table" and saved or {}
end

-- Forgets the answer for a rival that is gone. So we work again, and ask again if it comes back.
local function forget()
    local saved = theirs()
    for id in pairs(saved) do
        local part = string.match(id, "^skins:(.+)$")
        if not byId[id] and not (part and skins(part)) then
            saved[id] = nil
        end
    end
end

--- Looks for them. Without guide, for those that stop everything: at login, and for each AddOn that comes late. With a
--- guide or companion, for what is in the way of that one: before it is set up.
function Rivals.Look(guide)
    if guide then
        if skins(guide.id) then
            add({
                id = "skins:" .. guide.id,
                title = SKINS_TITLE,
                does = "the look of " .. guide.label,
                guide = guide,
                words = SKINS_TITLE
                    .. " changes "
                    .. guide.label
                    .. " too, so "
                    .. ns.TITLE
                    .. " leaves "
                    .. guide.label
                    .. " alone.",
            })
        end
        return
    end
    local n = 0
    for _, rival in ipairs(LIST) do
        if ns.IsLoaded(rival[1]) then
            n = n + 1
            add({ id = rival[1], title = rival[2], does = rival[3], folder = rival[1] })
        end
    end
    local addons = split(found)
    if addons then
        all = addons .. (n > 1 and " do" or " does") .. " the same work, so " .. ns.TITLE .. " does nothing."
    end
    forget()
end

--- The line for the page while one stops everything, or this guide or companion. Else nil.
function Rivals.Words(guide)
    local part = guide and byId["skins:" .. guide.id]
    return all or part and part.words or nil
end

--- True while anything is in the way.
function Rivals.Any()
    return #inTheWay() > 0
end

--------------------------------------------------------------------------------------------------------------------
-- The question which plugin to use, drawn by Ask.lua
--------------------------------------------------------------------------------------------------------------------

-- True while there is one that the player has not answered for.
local function open()
    local saved = theirs()
    for _, one in ipairs(inTheWay()) do
        if not saved[one.id] and not later[one.id] then
            return true
        end
    end
    return false
end

-- This character as the AddOn list knows it: by GUID, as the game's own AddOn list does. nil when the game hides it.
local function character()
    local guid = UnitGUID("player")
    return not issecretvalue(guid) and type(guid) == "string" and guid or nil
end

-- Addon Skins saves its own switch with DaylightUI:Set, and so do we. The plugin call me.SetSetting does not find it:
-- it needs a row in the options, and Addon Skins draws its switches itself.
local function turnOff(one)
    if one.guide then
        local part = PARTS[one.guide.id]
        ns.DUI:Set(SKINS, part, false)
        return API.GetSetting(SKINS, part) == false
    end
    local who = character()
    C_AddOns.DisableAddOn(one.folder, who)
    return C_AddOns.GetAddOnEnableState(one.folder, who) == 0
end

-- The player has answered, for now or for good: no question about these until the next login.
local function close(list)
    asked = false
    for _, one in ipairs(list) do
        later[one.id] = true
    end
end

-- "Guide Tandem". Runs in the player's click, just before the game reloads. True when it turned all of them off.
local function useOurs()
    local list, left, saved = inTheWay(), {}, theirs()
    for _, one in ipairs(list) do
        local ok, off = ns.Try(turnOff, one)
        if not (ok and off) then
            left[#left + 1] = one
        end
        saved[one.id] = nil
    end
    ns.Try(C_AddOns.SaveAddOns)
    close(list)
    if #left > 0 then
        ns.Say("This did not turn off " .. titles(left) .. ". Turn it off yourself, then type /reload.")
    end
    return #list > 0 and #left == 0
end

-- The other plugins: we stay away, and do not ask again for these.
local function useTheirs()
    local list, saved = inTheWay(), theirs()
    for _, one in ipairs(list) do
        saved[one.id] = true
    end
    ns.SetOwn("theirs", saved)
    close(list)
    ns.Ask.Follow()
    ns.RefreshPage()
end

-- Not now: nothing changes. The next login asks again.
local function notNow()
    local list, tell = inTheWay(), open()
    close(list)
    if tell then
        local _, parts = split(list)
        ns.Say(
            (all or titles(list) .. " changes " .. parts .. " too, so " .. ns.TITLE .. " leaves that alone.")
                .. " You will be asked again at your next login."
        )
    end
    ns.Ask.Follow()
    ns.RefreshPage()
end

-- The words of the question. can = we can turn them off ourselves.
local function text(list, can)
    local addons, parts = split(list)
    local lines = { "Only one plugin can do this work. Beside " .. ns.TITLE .. " you have:" }
    for _, one in ipairs(list) do
        lines[#lines + 1] = one.title .. ": " .. one.does
    end
    local ours = {}
    local function say(words)
        ours[#ours + 1] = words
    end
    if can then
        say("If you pick " .. ns.TITLE .. ", the game reloads at once.")
        if addons then
            say("It turns off " .. addons .. " for this character.")
        end
        if parts then
            say("Of " .. SKINS_TITLE .. " it turns off only the switch for " .. parts .. ".")
            say("That is in your DaylightUI profile, so it counts for all characters with this profile.")
        end
    else
        say("To use " .. ns.TITLE .. ":")
        if addons then
            say("Turn off " .. addons .. " in the AddOn list.")
        end
        if parts then
            say("Turn off " .. parts .. " in DaylightUI's options, on the page All Windows of " .. SKINS_TITLE .. ".")
        end
        say("Then type /reload.")
    end
    local away = all and "does nothing" or "leaves " .. parts .. " alone"
    return table.concat({
        table.concat(lines, "\n"),
        table.concat(ours, " "),
        "Otherwise "
            .. ns.TITLE
            .. " "
            .. away
            .. " on this character. You can change this later in DaylightUI's options, "
            .. "under "
            .. ns.TITLE
            .. ".",
    }, "\n\n")
end

--- The question for Ask.lua, or nil. One for all that is in the way.
function Rivals.Question()
    local list = inTheWay()
    asked = asked and #list > 0 -- the player may have picked another guide since
    if not (asked or open()) then
        return nil
    end
    local _, parts = split(list)
    local others = titles(list)
    local can = character() ~= nil and (not parts or ns.Has(ns.DUI, "Set"))
    local answers = { { label = #others <= 48 and others or "The other plugins", click = useTheirs } }
    if can then
        table.insert(answers, 1, { label = ns.TITLE, reload = useOurs })
    end
    return {
        title = "Which plugin do you want to use?",
        text = text(list, can),
        answers = answers,
        later = notNow,
    }
end

local waits = false -- the player asked for the question in a fight

--- The player wants to choose again: the button on the page. In a fight the question comes after it.
function Rivals.AskAgain()
    waits = InCombatLockdown()
    ns.AfterFight("ask", function()
        waits, asked = false, Rivals.Any()
        ns.Ask.Follow()
    end)
end

--- A line for the page while that waits, or nil.
function Rivals.Status()
    return waits and "You are in a fight. The question comes when it ends." or nil
end
