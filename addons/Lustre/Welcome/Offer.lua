-- What Lustre gives the shared window for the welcome, the news and the overlaps (ADR-0198): why a switch cannot run
-- now, what its preview is, who is an old player, and the rows of Overlaps.lua. The last file of all: an error here
-- takes no feature away.
local ADDON, ns = ...

local lib = LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
if not ns.me or not lib or not ns.WelcomeBase or not ns.Overview then
    return
end

local API = ns.API
local UNITS = "UnitFrames"
local offer = ns.WelcomeBase("LustreWelcomeDB")
offer.title, offer.order, offer.command = "Lustre", 1, "/dui lustre"

--- Somebody who has one of our older tables had Lustre before there was a welcome.
function offer.Old()
    return LustreLedgerDB ~= nil or LustreActivityDB ~= nil or LustrePresetsDB ~= nil
end

local TOOLTIPS = {
    simple = "The pictures need the tooltip style Rich in DaylightUI.",
    pretty = "PrettyTooltip draws your tooltips, so the pictures have no place.",
    off = "DaylightUI's tooltips are switched off.",
    unknown = "This look does not work with this version of DaylightUI.",
}

-- By the feature's id in overview.json: the reason why its switch would do nothing, or nil.
local WHY = {
    tooltips = function()
        -- "aurora" has a switch: turning it on brings the question which of the two to use.
        return TOOLTIPS[ns.Tooltips.Status()]
    end,
    castBar = function()
        if not API.IsModuleEnabled(UNITS) then
            return "Unit Frames is off in DaylightUI, so its cast bar is not there."
        elseif not ns.CastBar.Works() then
            return "This version of DaylightUI is not one we know, so your cast bar stays as it is."
        elseif API.GetSetting(UNITS, "playerCastbar.enabled") == false then
            return "Your cast bar is off in DaylightUI."
        end
    end,
    flights = function()
        if not ns.Flights or not API.IsModuleEnabled("QoL") then
            return "DaylightUI's flight timer is not there, and the pictures take its place."
        end
        local what, name = ns.Flights.Hindered()
        if what == "missing" then
            return "This version of DaylightUI is not one we know, so it keeps its own flight timer."
        elseif what == "held" then
            return name .. " shows the flight now, not DaylightUI, so the pictures have no place."
        elseif what == "timer" then
            return "DaylightUI's flight timer is switched off, and the pictures take its place."
        end
    end,
    combatText = function()
        if API.GetSetting("general", "sct.enabled") == false then
            return "DaylightUI's combat text is off, so there is nothing to add to."
        end
    end,
}
local ERRORS = {
    tooltips = "tooltipsError",
    infoBar = "infoBarError",
    castBar = "castSchoolError",
    combatText = "combatTextError",
    cursor = "cursorError",
    dayArc = "dayArcError",
    weather = "weatherError",
    festive = "festiveError",
    flights = "flightsError",
}

function offer.Why(feature)
    if ERRORS[feature.id] and ns[ERRORS[feature.id]] then
        return "An error switched this off. Type /reload to turn it on again."
    end
    return WHY[feature.id] and WHY[feature.id]() or nil
end

--- Weather and decorations show nothing on an ordinary day, so the switch plays their preview.
function offer.Switched(feature, on)
    if not on then
        return
    elseif feature.id == "weather" then
        ns.Weather.Preview("snow")
    elseif feature.id == "festive" then
        ns.Festive.Preview(ns.Festive.Today() or "winterveil")
    end
end

if ns.Overlaps then
    offer.Answer, offer.Keep, offer.Forget = ns.Overlaps.Answer, ns.Overlaps.Keep, ns.Overlaps.Forget
    function offer.Overlaps()
        return ns.Overlaps.ROWS
    end
    ns.me.On("SettingChanged", function(scope, key)
        if scope == ADDON and ns.Overlaps.Concerns(key) then
            ns.Try(lib.Changed)
        end
    end)
end

lib.Add(offer)
