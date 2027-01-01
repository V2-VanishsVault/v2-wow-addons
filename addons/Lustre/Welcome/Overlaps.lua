-- Where another AddOn does the same work as a part of Lustre, and what the player's answer changes (ADR-0198). Each row
-- is as docs/plan/welcome-and-overlaps.md has it, and the shared window (Welcome/Window.lua) asks the question.
-- One of the few files that write settings that are not ours: only in the click on the window's button, with
-- DaylightUI's own me.SetSetting, and each old value is kept and comes back.
--
-- The other AddOns hold DaylightUI's own switch at false while they work. So "false" alone does not tell what the
-- player wants: Banners.HeldBy and API.SettingInfo say who holds it.
local _, ns = ...

if not ns.me then
    return
end

local API, me = ns.API, ns.me
local QOL = "QoL"
local FISHING, AURORA = "DaylightFishing", "DaylightAurora"
local NAMES = { [FISHING] = "Daylight Fishing", [AURORA] = "Daylight Aurora" }
local HERE = " Counts for all characters that share these DaylightUI settings."
-- Under which name each one saves its settings. The first is the folder's, and a part may have one of its own.
local SCOPES = { [FISHING] = { FISHING, "Fishing" }, [AURORA] = { AURORA, "Presence", "Aurora", "Tooltip" } }

local function read(addon, key)
    for _, scope in ipairs(SCOPES[addon]) do
        local value = API.GetSetting(scope, key)
        if value ~= nil then
            return value, scope
        end
    end
end

-- True only for a value that is true: nil is a part that is off, or a name that has changed.
local function isOn(addon, key)
    return C_AddOns.IsAddOnLoaded(addon) == true and read(addon, key) == true
end

local function write(addon, key, value)
    local _, scope = read(addon, key)
    if not scope then
        return false, "no row"
    end
    local ok, why = me.SetSetting(scope, key, value)
    if ok ~= true then
        return false, type(why) == "string" and why or "refused"
    elseif read(addon, key) ~= value then
        return false, "it did not stay"
    end
    return true
end

local function byHand(addon, why)
    return "This could not be changed (" .. why .. "). Turn it off in the settings of " .. NAMES[addon] .. "."
end

-- Switches off those of the keys that are on. All or nothing. Returns true and the old values, or false and the reason.
local function switchOff(addon, keys)
    local was = {}
    for _, key in ipairs(keys) do
        if read(addon, key) == true then
            local ok, why = write(addon, key, false)
            if not ok then
                for old, value in pairs(was) do
                    write(addon, old, value)
                end
                return false, byHand(addon, why)
            end
            was[key] = true
        end
    end
    return true, was
end

-- Puts the old values back, but for those that the player has changed since.
local function switchBack(addon, was)
    for key, value in pairs(type(was) == "table" and was or {}) do
        if read(addon, key) == false then
            local ok, why = write(addon, key, value)
            if not ok then
                return false,
                    "This could not be changed (" .. why .. "). Turn it on in the settings of " .. NAMES[addon] .. "."
            end
        end
    end
    return true
end

local function present(addon)
    return function()
        return C_AddOns.IsAddOnLoaded(addon) == true
    end
end

--------------------------------------------------------------------------------------------------------------------
-- Fishing scene
--------------------------------------------------------------------------------------------------------------------

-- Any scene setting of ours that is not as it was at first.
local function scenesChanged()
    for _, key in ipairs({ "look", "height", "strength" }) do
        if ns.Get("scenes." .. key) ~= ns.Default("scenes." .. key) then
            return true
        end
    end
    for _, extra in ipairs(ns.Scenes.EXTRAS) do
        if ns.Get("scenes.extras." .. extra.id) == true then
            return true
        end
    end
    return false
end

-- DaylightUI's own look, and none of ours on it.
local function scenesPlain()
    if ns.Get("scenes.look") ~= "daylight" or ns.Get("scenes.height") ~= "back" or ns.Get("scenes.strength") ~= 1 then
        return false
    end
    for _, extra in ipairs(ns.Scenes.EXTRAS) do
        if ns.Get("scenes.extras." .. extra.id) == true then
            return false
        end
    end
    return true
end

-- True while DaylightUI would show this part, or while another AddOn holds its switch.
local function wanted(key)
    if API.GetSetting(QOL, key) == true then
        return true
    end
    local info = type(API.SettingInfo) == "function" and API.SettingInfo(QOL, key)
    return type(info) == "table" and type(info.heldBy) == "string"
end

local fishing = {
    id = "fishing:" .. FISHING,
    addon = FISHING,
    feature = "Fishing scene",
    rival = NAMES[FISHING],
    why = "Daylight Fishing hides the water picture, and Lustre's scene is drawn there.",
    keys = { "scenes.look" },
    Present = present(FISHING),
    Due = function()
        return ns.Scenes ~= nil
            and not ns.scenesError
            and not scenesPlain()
            and ns.Scenes.Works()
            and isOn(FISHING, "hideWater")
            and wanted("fishScene")
    end,
    -- Our scenes are on from the start, so this alone is no reason to open a window.
    Ask = scenesChanged,
    ours = {
        does = "Daylight Fishing stops hiding the water picture, and Lustre's scene shows." .. HERE,
        Use = function()
            return switchOff(FISHING, { "hideWater" })
        end,
        Back = function(was)
            return switchBack(FISHING, was)
        end,
    },
    theirs = { does = "Lustre's fishing scene stays hidden." },
}

--------------------------------------------------------------------------------------------------------------------
-- Banners
--------------------------------------------------------------------------------------------------------------------

local function styled(id)
    local Banners = ns.Banners
    return Banners ~= nil
        and not ns.bannersError
        and Banners.Get(id .. ".style") ~= "daylight"
        and Banners.Works(id) == true
end

local LEVEL, ZONES = { "presenceLevelUp" }, { "presenceZoneChange", "presenceSubzoneChange" }

local level = {
    id = "level:" .. AURORA,
    addon = AURORA,
    feature = "Level-up banner",
    rival = NAMES[AURORA],
    why = "Both show a banner for a new level, and only one of them can be seen.",
    keys = { "banners.level.style" },
    Present = present(AURORA),
    Due = function()
        return styled("level") and isOn(AURORA, LEVEL[1]) and ns.Banners.HeldBy("level") ~= nil
    end,
    ours = {
        does = "Aurora's banner for a new level goes off, and Lustre's shows." .. HERE,
        Use = function()
            return switchOff(AURORA, LEVEL)
        end,
        Back = function(was)
            return switchBack(AURORA, was)
        end,
    },
    theirs = { does = "Lustre's banner stays hidden." },
}

local zone = {
    id = "zone:" .. AURORA,
    addon = AURORA,
    feature = "New zone banner",
    rival = NAMES[AURORA],
    why = "Both show a banner for a new zone.",
    keys = { "banners.zone.style" },
    Present = present(AURORA),
    Due = function()
        if not styled("zone") then
            return false
        end
        local first, second = isOn(AURORA, ZONES[1]), isOn(AURORA, ZONES[2])
        if first and second then
            return ns.Banners.HeldBy("zone") ~= nil
        end
        return (first or second) and API.GetSetting(QOL, "zoneTitle") == true
    end,
    ours = {
        does = "Aurora's banners for a new zone go off, and Lustre's shows." .. HERE,
        Use = function()
            return switchOff(AURORA, ZONES)
        end,
        Back = function(was)
            return switchBack(AURORA, was)
        end,
    },
    theirs = { does = "Lustre's banner stays hidden, or both show." },
}

--------------------------------------------------------------------------------------------------------------------
-- Tooltips
--------------------------------------------------------------------------------------------------------------------

local TOOLTIP = "DaylightUI_Tooltip"

local function tooltipIsOff()
    return C_AddOns.DoesAddOnExist(TOOLTIP) and C_AddOns.GetAddOnEnableState(TOOLTIP, UnitGUID("player")) == 0
end

local before -- the old value, when the first click could only do half

local tooltips = {
    id = "tooltips:" .. AURORA,
    addon = AURORA,
    feature = "Tooltip pictures",
    rival = NAMES[AURORA],
    why = "Aurora draws the tooltips, so Lustre's pictures have no place.",
    keys = { "tooltips.on" },
    Present = present(AURORA),
    Due = function()
        return ns.Tooltips ~= nil
            and ns.Get("tooltips.on") == true
            and ns.Tooltips.Status() == "aurora"
            and isOn(AURORA, "tooltipEnabled")
    end,
    ours = {
        does = "Aurora's tooltips go off and DaylightUI's come back, with Lustre's pictures. "
            .. "They need the tooltip style Rich in DaylightUI."
            .. HERE,
        reload = true,
        Use = function()
            local ok, was = switchOff(AURORA, { "tooltipEnabled" })
            if ok then
                was = next(was) and was or before or was
                before = was
            end
            if ok and tooltipIsOff() then
                -- Aurora turns DaylightUI's tooltips on again if it was Aurora that turned them off.
                return false,
                    "Aurora's tooltips are off now, but those of DaylightUI are too. Turn on DaylightUI_Tooltip in the "
                        .. "AddOn list, then type /reload."
            end
            return ok, was
        end,
        Back = function(was)
            return switchBack(AURORA, was)
        end,
    },
    theirs = { does = "Lustre's pictures stay away." },
}

--------------------------------------------------------------------------------------------------------------------
-- The answers
--------------------------------------------------------------------------------------------------------------------

local Overlaps = { ROWS = { fishing, level, zone, tooltips } }
ns.Overlaps = Overlaps

-- Beside our other settings, because what an answer changes is in the same DaylightUI profile.
local function answers()
    local saved = ns.Get("overlaps")
    return type(saved) == "table" and saved or {}
end

-- A new table each time: DaylightUI sees a change by it.
local function keep(id, answer)
    local all = {}
    for key, value in pairs(answers()) do
        all[key] = value
    end
    all[id] = answer
    ns.Set("overlaps", all)
end

function Overlaps.Answer(row)
    local answer = answers()[row.id]
    return type(answer) == "table" and answer or nil
end

function Overlaps.Keep(row, answer)
    keep(row.id, answer)
end

--- Drops the answers about AddOns that are not installed any more.
function Overlaps.Forget()
    for _, row in ipairs(Overlaps.ROWS) do
        if answers()[row.id] and not C_AddOns.DoesAddOnExist(row.addon) then
            keep(row.id, nil)
        end
    end
end

--- Whether a setting of ours can make a row due.
function Overlaps.Concerns(key)
    return string.find(key, "^banners%.") ~= nil or string.find(key, "^scenes%.") ~= nil or key == "tooltips.on"
end
