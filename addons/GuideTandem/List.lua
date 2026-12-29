-- Finds DaylightUI's quest list, and says why when it cannot be borrowed. Only reads, but for List.TurnOn. Nearly all
-- of this is internal to DaylightUI (ADR-0121), so each name is checked each time.
local _, ns = ...

if not ns.me then
    return
end

local List = {}
ns.List = List

local DUI = ns.DUI

local TRACKER_OFF = "Turn on DaylightUI's quest tracker to use this tab."
local NO_MODULE =
    "DaylightUI's Quest Tracker is not running. Turn on DaylightUI's quest tracker in the AddOn list to use this tab."
local NOT_STARTED = "DaylightUI's quest tracker starts after a reload. Type /reload to use this tab."
local QUESTIE_PICKED = "DaylightUI is set to show Questie's quest tracker. To use this tab, turn on "
    .. "\"Use Daylight UI's quest tracker\" in DaylightUI's quest tracker options, under Behavior."

--- The internals of DaylightUI's quest module, or nil while it is off.
function List.Module()
    local module = DUI:GetModule("Quests")
    if type(module) ~= "table" or module.enabled == false or type(module.ns) ~= "table" then
        return nil
    end
    return ns.Has(module.ns.Tracker, "SetHeight", "Follow") and module.ns or nil
end

-- The switch "Use Daylight UI's quest tracker". While it is on, DaylightUI keeps the game's own tracker from starting.
local function switchedOff()
    return ns.API.GetSetting("Quests", "tracker") == false
end

-- The name of a quest tracker AddOn that DaylightUI's tracker stays off for, or nil.
local function clash(quests)
    if not ns.Has(quests.Blizzard, "Clash") then
        return nil
    end
    local other = quests.Blizzard.Clash()
    return type(other) == "table" and type(other.label) == "string" and other.label or nil
end

-- Why DaylightUI's tracker does not draw. A switch that is on can still wait for a reload.
local function whyOff(quests)
    local other = clash(quests)
    if other then
        return other .. " is on, so DaylightUI's quest tracker stays off. Turn off " .. other .. " to use this tab."
    end
    return switchedOff() and TRACKER_OFF or NOT_STARTED
end

--- True while the player can get DaylightUI's tracker with its own switch, and we can turn that switch.
function List.CanTurnOn()
    local quests = List.Module()
    return quests ~= nil and switchedOff() and clash(quests) == nil and ns.Has(DUI, "Set")
end

--- Turns DaylightUI's own switch on, as its page does. DaylightUI asks for the reload when it needs one. Only for a
--- click of the player.
function List.TurnOn()
    if List.CanTurnOn() then
        DUI:Set("Quests", "tracker", true)
    end
end

--- DaylightUI's quest list: { tracker, holder, view, controls, items, buttons, gap }. Otherwise nil, a line for the
--- page, and true when that line is not for the chat: the player chose it so.
--- The game's own tracker is not used: our code near its item buttons can block them.
function List.Find()
    local quests = List.Module()
    if not quests then
        return nil, NO_MODULE
    end
    local tracker = quests.Tracker
    if ns.IsLoaded("Questie") and switchedOff() and not clash(quests) then
        return nil, QUESTIE_PICKED, true
    elseif not tracker.built or (ns.Has(tracker, "Wanted") and not tracker.Wanted()) then
        return nil, whyOff(quests)
    elseif not ns.IsFrame(tracker.holder) or not ns.IsFrame(tracker.view) or not ns.Has(DUI.Movers, "Suspend") then
        return nil, "This version of DaylightUI's quest tracker is not supported. Update DaylightUI or this AddOn."
    elseif not tracker.holder:IsShown() or tracker.going then
        return nil -- away in an instance or a pet battle, as the player set it
    end
    local buttons = type(quests.Items) == "table" and quests.Items or {}
    local items, gap = buttons.holder, buttons.GAP
    return {
        tracker = tracker,
        holder = tracker.holder,
        view = tracker.view,
        controls = ns.IsFrame(tracker.controls) and tracker.controls or nil,
        items = ns.IsFrame(items) and items or nil,
        -- DaylightUI's own table of the item buttons, when we may change its GAP: it is asked for at each Follow().
        buttons = ns.IsNumber(gap) and ns.Has(buttons, "Follow") and buttons or nil,
        gap = ns.IsNumber(gap) and gap or 10, -- between the list and its item buttons, in the screen's units
    }
end
