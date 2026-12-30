-- Our settings and their page in DaylightUI's options. The last file: all guides are known by now. The page shows
-- the guide that is set up, with its look and the tabs, and a card for each companion that runs. While another AddOn
-- does the same work (Core/Rivals.lua) the page is one line and a button to choose again. In a fight a change is saved
-- at once and acts when the fight ends: DaylightUI itself calls OnSettingChanged only then. Its message SettingChanged
-- comes at once, so the page can say that the change waits.
local ADDON, ns = ...

if not ns.me then
    return
end

local Guides, Dock, Rivals, List = ns.Guides, ns.Dock, ns.Rivals, ns.List

local defaults = {
    dock = true, -- the quest tracker as a tab
    bring = "nothing", -- what opens the Quests tab by itself: nothing, accepted, progress
}

-- A line on the page that is there only while words() has something to say.
local function textRow(words)
    return {
        type = "text",
        label = function()
            return words() or ""
        end,
        hidden = function()
            return words() == nil
        end,
    }
end

--------------------------------------------------------------------------------------------------------------------
-- Which guide
--------------------------------------------------------------------------------------------------------------------

local function rival()
    return Rivals.Words() ~= nil
end

-- DaylightUI asks for the choices each time it draws or opens the menu.
local function choices()
    local values, order = { [""] = "Not picked yet" }, {}
    for i, guide in ipairs(Guides.Running()) do
        values[guide.id], order[i] = guide.label, guide.id
    end
    return values, order
end

local function guideStatus()
    local pick, wanted = Guides.Pick(), Guides.Wanted()
    if rival() then
        return nil
    elseif #Guides.Running() == 0 then
        local names = {}
        for _, guide in ipairs(Guides.All()) do
            if not guide.companion then
                names[#names + 1] = guide.label
            end
        end
        return "No guide AddOn is running. Turn one on in the AddOn list: " .. table.concat(names, ", ") .. "."
    elseif InCombatLockdown() and wanted ~= Guides.Current() then
        return "You are in a fight. Your guide changes when it ends."
    elseif not wanted then
        return "More than one guide AddOn is running. Pick the one you use. The others are left alone."
    elseif pick and pick ~= wanted then
        return pick.label .. " is not running, so " .. wanted.label .. " stands in for it."
    end
    return nil
end

local guideGroup = {
    label = "Your guide",
    items = {
        {
            type = "dropdown",
            label = "Your guide",
            desc = "The guide AddOn that this one works with, for this character. All others are left alone.",
            choices = choices,
            -- Not one of our settings in DaylightUI's profile: the pick is this character's (Core/Guides.lua).
            get = function()
                local wanted = Guides.Wanted()
                return wanted and wanted.id or ""
            end,
            set = function(id)
                local guide = Guides.Get(id)
                if not guide or guide.companion or not Guides.IsLoaded(guide) then
                    return false
                end
                Guides.SetPick(guide)
            end,
            hidden = function()
                return rival() or #Guides.Running() < 2
            end,
        },
        textRow(guideStatus),
    },
}

--------------------------------------------------------------------------------------------------------------------
-- A card for each guide and companion. A guide's shows only while it is the one that is set up.
--------------------------------------------------------------------------------------------------------------------

local function card(guide)
    local items = {}
    local function away()
        return rival() or not Guides.IsOurs(guide)
    end
    local function blocked()
        return away() or Rivals.Words(guide) ~= nil
    end
    items[1] = textRow(function()
        return not away() and Rivals.Words(guide) or nil
    end)
    for _, part in ipairs(Guides.Parts(guide)) do
        local isLook = part.spec == guide.look
        if part.key then
            defaults[part.key] = part.spec.default ~= false
            items[#items + 1] = {
                type = "toggle",
                key = part.key,
                label = isLook and "Match DaylightUI's look" or "Stand beside the guide",
                desc = part.spec.desc
                    or isLook and guide.label .. "'s window uses your DaylightUI colors, font, border and background."
                    or guide.label
                        .. " stands beside the window of your guide, and moves with it. "
                        .. "Without a guide or without the tabs it stands by the quest tracker.",
                hidden = blocked,
            }
        end
        items[#items + 1] = textRow(function()
            return not blocked() and Guides.PartStatus(guide, part) or nil
        end)
    end
    for _, extra in ipairs(guide.extras or {}) do -- rows of the adapter's own
        local row = extra.row
        local own = row.hidden
        row.hidden = function(get)
            return blocked() or own ~= nil and own(get)
        end
        if row.key then
            defaults[row.key] = extra.default
        end
        items[#items + 1] = row
        items[#items + 1] = textRow(function()
            return not blocked() and extra.words and extra.words() or nil
        end)
    end
    items[#items + 1] = textRow(function()
        if guide.tested or blocked() then
            return nil
        end
        return "Not tested yet. We have not tried " .. guide.label .. " with this AddOn in the game."
    end)
    return { label = guide.label, items = items }
end

--------------------------------------------------------------------------------------------------------------------
-- The tabs
--------------------------------------------------------------------------------------------------------------------

-- The one guide with tabs that we may touch, or nil.
local function tabbed()
    local guide = Guides.Current()
    return guide and guide.tabs and not Rivals.Words(guide) and guide or nil
end

local function noTabs()
    return tabbed() == nil
end

local function tabsStatus()
    local guide = Guides.Current()
    if not guide or Rivals.Words(guide) then
        return nil
    elseif not guide.tabs then
        return "There are no tabs for " .. guide.label .. " yet."
    end
    return Dock.Status()
end

local tabsGroup = {
    label = "Tabs",
    items = {
        {
            type = "toggle",
            key = "dock",
            label = "Dock the quest tracker as a tab",
            desc = "Two tabs on the guide's window: Guide and Quests. "
                .. "While the window is hidden, the quest tracker goes back to its own place.",
            hidden = noTabs,
        },
        {
            type = "dropdown",
            key = "bring",
            label = "Open Quests by itself",
            desc = "What opens the Quests tab without a click. "
                .. "In a fight a dot shows on the tab, and it opens when the fight ends.",
            values = {
                nothing = "Never",
                accepted = "On a new quest",
                progress = "On a new quest or progress",
            },
            order = { "nothing", "accepted", "progress" },
            hidden = noTabs,
            disabled = function(get)
                return not get("dock")
            end,
        },
        textRow(tabsStatus),
        {
            type = "button",
            label = "Use DaylightUI's quest tracker",
            text = "Turn on",
            desc = "Turns on DaylightUI's own switch. Its tracker then takes the place of the game's or Questie's. "
                .. "DaylightUI asks for a reload if it needs one.",
            func = List.TurnOn,
            hidden = function()
                return rival() or not List.CanTurnOn()
            end,
        },
    },
}

-- The button opens the question again: only a click on the window there can reload the game (Ask.lua).
local rivalGroup = {
    label = "Another plugin is in the way",
    items = {
        textRow(function()
            return Rivals.Words()
        end),
        {
            type = "button",
            label = "Use " .. ns.TITLE .. " instead",
            text = "Choose",
            desc = "Asks which plugin you want to use. It says what is turned off before you click.",
            func = Rivals.AskAgain,
            hidden = function()
                return not Rivals.Any()
            end,
        },
        textRow(Rivals.Status),
    },
}

-- First the guide with its look and its tabs, then the companions.
local groups = { rivalGroup, guideGroup }
for _, companions in ipairs({ false, true }) do
    for _, guide in ipairs(Guides.All()) do
        if guide.companion == companions then
            groups[#groups + 1] = card(guide)
        end
    end
    if not companions then
        groups[#groups + 1] = tabsGroup
    end
end

--------------------------------------------------------------------------------------------------------------------
-- The module
--------------------------------------------------------------------------------------------------------------------

local pages = {
    {
        id = "main",
        label = "Guide",
        desc = "Your guide AddOn in DaylightUI's look, with your quests on its window.",
        groups = groups,
    },
}
if ns.Overview then -- only words and a picture: without it all else works
    table.insert(pages, 1, ns.Overview.Page(ns.API))
end

ns.DUI:RegisterModule(ADDON, {
    plugin = ADDON,
    label = ns.TITLE,
    defaults = defaults,
    options = { pages = pages },
    OnEnable = function()
        ns.me.On("SettingChanged", function(scope, path)
            -- The switch of DaylightUI's tracker shows on our page too.
            if scope == ADDON or scope == "Quests" and path == "tracker" then
                ns.RefreshPage()
            end
        end)
        ns.Try(Guides.Follow)
        ns.enabled = true
        Guides.WhenLate(Guides.Follow)
    end,
    OnSettingChanged = function(_, path)
        if not ns.enabled then
            return
        elseif path == "dock" then
            Dock.Follow()
        else
            Guides.FollowParts()
            for _, guide in ipairs(Guides.All()) do
                for _, extra in ipairs(guide.extras or {}) do
                    if extra.follow and Guides.IsOurs(guide) then
                        ns.Try(extra.follow)
                    end
                end
            end
        end
    end,
})
