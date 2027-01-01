-- An Info Bar item (docs/plan/info-bar.md): Spec and character. The bar shows the talent tree with the most points
-- beside the class icon. The tooltip has the talents, the stats and XP of Stats.lua, and a button for each window.
--
-- Without points, or with two trees at the top, there is no spec: the class stands alone. TalentTree.lua reads them.
--
-- A name for a set belongs to one character, so it is saved under the character's GUID: names.<guid>.s1.
local _, ns = ...
if not ns.me then
    return
end

local IB, API, TalentTree = ns.InfoBar, ns.API, ns.TalentTree
local Character = IB.Character -- Stats.lua

local SETS = { "s1", "s2" }
local TALENTS, CHARACTER = "TalentMicroButton", "CharacterMicroButton" -- the game's own buttons

local function plain(value)
    if not issecretvalue(value) then
        return value
    end
end

local function number(value)
    value = plain(value)
    return type(value) == "number" and value or nil
end

local function text(value)
    value = plain(value)
    return type(value) == "string" and value ~= "" and value or nil
end

-- ---------------------------------------------------------------------------------------------
-- What the game says
-- ---------------------------------------------------------------------------------------------

local function className()
    local name, token = UnitClass("player")
    return text(name) or "Spec", text(token)
end

local activeSet, read = TalentTree.Active, TalentTree.Read

-- 2 once the character has learned dual specialization. In no docs, but Blizzard's talent window asks it.
local function countSets()
    local count = type(GetNumSpecGroups) == "function" and number(GetNumSpecGroups()) or 1
    return math.max(1, math.min(#SETS, count))
end

-- ---------------------------------------------------------------------------------------------
-- The two sets and their names
-- ---------------------------------------------------------------------------------------------

local function nameKey(index)
    local guid = text(UnitGUID("player"))
    return guid and "names." .. guid .. "." .. SETS[index]
end

local function usualName(index)
    if index == 1 then
        return text(DUAL_SPEC_PRIMARY) or "First set"
    end
    return text(DUAL_SPEC_SECONDARY) or "Second set"
end

local function setName(index)
    local key = nameKey(index)
    local own = key and IB.CleanName(IB.ItemGet("spec", key)) or ""
    return own ~= "" and own or usualName(index)
end

local function saveName(index, words)
    local key, name = nameKey(index), IB.CleanName(words)
    if name == usualName(index) then
        name = ""
    end
    if key and (IB.ItemGet("spec", key) or "") ~= name then
        IB.ItemSet("spec", key, name)
    end
end

-- The game's own Activate button makes the same call. It is a cast: the game itself says when something is in the way.
local function switch(index)
    if InCombatLockdown() then
        ns.Say("Talent sets cannot be switched in a fight.")
    elseif index ~= activeSet() then
        ns.Try(C_SpecializationInfo.SetActiveSpecGroup, index)
    end
end

-- The game turns its button for the talents off until there is a talent point.
local function canOpen(name)
    local button = _G[name]
    return type(button) == "table" and button:IsEnabled()
end

-- A window opened by a click on the game's own button has none of our code in it.
local function press(name)
    return canOpen(name) and { type1 = "macro", macrotext1 = "/click " .. name } or nil
end

local function setMenu(frame)
    local words = {}
    for i, key in ipairs(SETS) do
        local set = read(i)
        words[key] = setName(i) .. (set and set.top and ": " .. set.top.name or "")
    end
    IB.Tip.Hide(frame) -- it would lie over the menu
    API.Menu(frame, SETS, words, SETS[activeSet()], function(key)
        switch(key == SETS[2] and 2 or 1)
    end, 220)
end

-- ---------------------------------------------------------------------------------------------
-- The item
-- ---------------------------------------------------------------------------------------------

-- In one color, our drawing: the game's pictures of classes and trees are painted.
local function icon(get)
    if get("iconStyle") == "solid" then
        return "spec"
    end
    local set = get("picture") == "tree" and read(activeSet())
    if set and set.top and set.top.icon then
        return set.top.icon
    end
    local _, token = className()
    local atlas = token and "classicon-" .. string.lower(token)
    return atlas and C_Texture.GetAtlasInfo(atlas) and { atlas = atlas } or "spec"
end

local function showSet(tip, set)
    if not set then
        tip:Text("No talents in it yet.", "OFF")
        return
    end
    for _, tree in ipairs(set.trees) do
        tip:Row({
            icon = tree.icon,
            left = tree.name,
            right = tree.points,
            rightColor = tree == set.top and "GOOD" or nil,
            dim = tree.points == 0,
        })
        tip:Bar(tree.points, set.spent + set.left, nil, tree == set.top and "GOOD" or nil)
    end
    if set.left > 0 then
        tip:Row({ left = "Points to spend", right = set.left, rightColor = "WARN" })
    end
end

local function talents(tip, get, active, count, now)
    if count == 1 then
        tip:Head("Talents")
        if now then
            showSet(tip, now)
        else
            tip:Text("You have no talents yet.", "OFF")
        end
    else
        tip:Head(setName(active) .. " (active)")
        showSet(tip, now)
        if get("tipOther") then
            local other = active == 1 and 2 or 1
            tip:Head(setName(other))
            showSet(tip, read(other))
        end
    end
end

-- The two windows, at the bottom. In a fight the game lets no AddOn open them, also not through its own buttons.
local function windows(tip)
    local toTalents, toCharacter = press(TALENTS), press(CHARACTER)
    if InCombatLockdown() then
        if toTalents and toCharacter then
            tip:Text("Talents and Character open from here after the fight.", "OFF")
        elseif toTalents or toCharacter then
            tip:Text((toTalents and "Talents" or "Character") .. " opens from here after the fight.", "OFF")
        end
        return
    end
    local list = {}
    if toTalents then
        list[1] = { text = "Talents", secure = toTalents, instead = "Click: open your talents" }
    end
    if toCharacter then
        list[#list + 1] = { text = "Character", secure = toCharacter }
    end
    tip:Buttons(list)
end

local function tooltip(tip, get)
    local active, count = activeSet(), countSets()
    local now = read(active)
    local more = IsShiftKeyDown() and Character.Available()
    tip:Title(className(), now and now.top and now.top.name or nil)
    if not more then
        talents(tip, get, active, count, now)
    end
    Character.Tip(tip, more)
    tip:Head(nil)
    if count > 1 then
        tip:Click("Right-click: switch talent set", true)
    end
    windows(tip)
end

-- The name of a set: saved with Enter or a click elsewhere, as the name of a bar on the same page. Saved in the next
-- frame: the box can lose the focus while DaylightUI draws the page, and saving draws it again.
local function nameRow(index)
    local Kit = ns.PageKit
    local label = index == 1 and "Name of your first talent set" or "Name of your second talent set"
    return Kit.Row(label, "talent set name rename spec dual", function(view, host)
        Kit.Line(host)
        Kit.Label(host, label)
        local box = API.Input(host, { maxLetters = IB.NAME_LETTERS })
        box:SetWidth(230)
        box:SetPoint("RIGHT", host, "RIGHT", -Kit.PAD, 0)
        box:HookScript("OnEditFocusGained", function()
            view.busy, view.cancel = true, nil
        end)
        box:SetScript("OnEscapePressed", function()
            view.cancel = true
            box:ClearFocus()
        end)
        box:HookScript("OnEditFocusLost", function()
            local words = view.busy and not view.cancel and box:GetText() or nil
            view.busy, view.cancel = nil, nil
            C_Timer.After(0, function()
                if words then
                    Kit.Record(function()
                        saveName(index, words)
                    end)
                end
                Kit.Refresh()
            end)
        end)
        function view.Draw()
            if not view.busy then
                box:SetText(setName(index))
            end
            return 40
        end
    end, function()
        return countSets() < 2
    end)
end

-- What changes the bar itself. All else is only in the tooltip.
local ON_BAR = {
    PLAYER_TALENT_UPDATE = true,
    ACTIVE_TALENT_GROUP_CHANGED = true,
    ACTIVE_COMBAT_CONFIG_CHANGED = true,
    TRAIT_CONFIG_UPDATED = true,
    TRAIT_TREE_CURRENCY_INFO_UPDATED = true,
    PLAYER_ENTERING_WORLD = true,
}

-- The last three: the tooltip tells more while Shift is down, and its buttons go for a fight.
local events = { "MODIFIER_STATE_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }
for event in pairs(ON_BAR) do
    events[#events + 1] = event
end
local ofCharacter = { PLAYER_ENTERING_WORLD = true, PLAYER_TALENT_UPDATE = true }
for _, event in ipairs(Character.EVENTS) do
    events[#events + 1] = event
    ofCharacter[type(event) == "table" and event[1] or event] = true
end

IB.Register({
    id = "spec",
    name = "Spec and character",
    label = "Spec",
    icon = icon,
    events = events,
    event = function(event, ...)
        if ofCharacter[event] and Character.Available() then
            ns.Try(Character.Event, event, ...) -- an error there must not take the spec off the bar
        end
        if not ON_BAR[event] and not IB.Tip.IsUp("spec") then
            return false
        end
    end,
    start = function()
        if Character.Available() then
            ns.Try(Character.Start)
        end
    end,
    stop = function()
        if Character.Available() then
            ns.Try(Character.Stop)
        end
    end,
    defaults = { picture = "class", tipOther = true },
    options = function()
        return {
            {
                type = "text",
                label = "Your spec on the bar. The tooltip has your talents, stats and XP, and buttons for Talents and "
                    .. "Character. Hold Shift there for more about each stat.",
                search = "stats xp level rested character sheet talents",
            },
            {
                type = "dropdown",
                key = "picture",
                label = "Icon of",
                desc = "In one color, both have the same icon.",
                values = { class = "Your class", tree = "Your talent tree" },
                order = { "class", "tree" },
            },
            {
                type = "toggle",
                key = "tipOther",
                label = "Tooltip: your other talent set",
                default = true,
                hidden = function()
                    return countSets() < 2
                end,
            },
            nameRow(1),
            nameRow(2),
        }
    end,
    available = TalentTree.Available,
    cells = function()
        local set = read(activeSet())
        return { { text = set and set.top and set.top.name or (className()) } }
    end,
    tip = tooltip,
    secure = function()
        return press(TALENTS)
    end,
    click = function(button, frame)
        if button == "RightButton" then
            if countSets() < 2 then
                return
            elseif InCombatLockdown() then
                ns.Say("Talent sets cannot be switched in a fight.")
            else
                setMenu(frame)
            end
        elseif not canOpen(TALENTS) then
            ns.Say("You have no talents yet.")
        elseif InCombatLockdown() then
            ns.Say("Talents open from here after the fight. The key for your talents works now too.")
        end
    end,
})
