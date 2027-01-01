-- Probes that change something for a moment and put it back: a sound, a macro, a set of gear, a buff, this AddOn's own
-- switch in the AddOn list, and a listener on the game's settings.
-- What is not a setting is written into LustreProbeCharDB.hold under its own key, and a cleaner below takes it back.
local _, ns = ...

local Show, Call, Line = ns.Show, ns.Call, ns.Line

local TEST_NAME = "LProbeTest" -- of our macro and our set. Nothing with another name is ever deleted

-- ---------------------------------------------------------------------------------------------------------------------
-- A protected button of the game, for what only a click of the player may do. It hangs from the screen, never from our
-- window: what such a button hangs from could not be moved in a fight any more.

local secure = {} -- all of them, to be put away when a fight begins

-- Hidden, and empty: what it was to do may hold a name.
local function putAway(button)
    button:Hide()
    for _, key in ipairs({ "type", "macrotext", "spell", "unit" }) do
        button:SetAttribute(key, nil)
    end
end

local guard = CreateFrame("Frame")
guard:RegisterEvent("PLAYER_REGEN_DISABLED") -- comes before the game locks such buttons
guard:SetScript("OnEvent", function()
    for _, button in ipairs(secure) do
        putAway(button)
    end
end)

--- Shows a button that runs a macro text on a click. Only out of a fight. Without a macro it does nothing until its
--- owner gives it something to do, in PreClick. Gives the button.
function ns.SecureButton(button, text, macro)
    if not button then
        button = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate,UIPanelButtonTemplate")
        button:SetSize(260, 34)
        button:SetPoint("TOP", UIParent, "TOP", 0, -60)
        button:SetFrameStrata("FULLSCREEN_DIALOG")
        button:RegisterForClicks("LeftButtonUp")
        button:SetAttribute("useOnKeyDown", false)
        secure[#secure + 1] = button
    end
    button:SetText(text)
    button:SetAttribute("type", macro and "macro" or nil)
    button:SetAttribute("macrotext", macro)
    button:Show()
    return button
end

--- Puts such a button away. In a fight it is away already.
function ns.HideSecure(button)
    if button and not InCombatLockdown() then
        putAway(button)
    end
end

-- ---------------------------------------------------------------------------------------------------------------------
-- A muted sound

-- The alarm of the game's clock, as a file and as the kit that plays it. DaylightUI plays this file and never mutes it.
local ALARM = 567458

local function unmute()
    if ns.char.hold.sound then
        local ok = Call("UnmuteSoundFile", ALARM)
        if ok then
            ns.char.hold.sound = nil
        end
    end
end

local sound = ns.Probe({
    id = "sound-mute",
    group = "change",
    title = "Can an AddOn mute one sound?",
    plan = "helpers-addon, probe 2",
    text = "Turn the game's sound on. Press Play: the clock's alarm is played four times, three seconds apart. The "
        .. "second and the third time it is muted, so you should hear only the first and the last. If you hear none at "
        .. "all, the sound is off or the file is another one.",
    steps = {
        {
            label = "Play",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                if type(ns.Find("MuteSoundFile")) ~= "function" or type(ns.Find("UnmuteSoundFile")) ~= "function" then
                    Line(p, "MuteSoundFile or UnmuteSoundFile is missing.")
                    return
                end
                ns.Run(p, 30)
                local kit = ns.Find("SOUNDKIT.ALARM_CLOCK_WARNING_3")
                local function play(number, path, what)
                    local ok, will = Call(path, what, "Master")
                    Line(p, "%d, %s: %s, will play %s", number, path, ok and "called" or "error", Show(will))
                end
                play(1, "PlaySound", kit)
                ns.After(p, 2.5, function()
                    ns.char.hold.sound = true
                    local ok, err = Call("MuteSoundFile", ALARM)
                    Line(p, "Muted: %s", ok and "called" or Show(err))
                    if not ok then
                        ns.char.hold.sound = nil
                    end
                end)
                ns.After(p, 3, function()
                    play(2, "PlaySound", kit)
                end)
                ns.After(p, 6, function()
                    play(3, "PlaySoundFile", ALARM)
                end)
                ns.After(p, 8.5, unmute)
                ns.After(p, 9, function()
                    play(4, "PlaySound", kit)
                    ns.After(p, 2, function()
                        ns.Stop(p)
                    end)
                end)
            end,
        },
    },
    stop = unmute,
    question = "Which ones did you hear?",
    choices = { "1 and 4", "All four", "1, 2 and 4", "1, 3 and 4", "Only 1", "None" },
})

ns.cleaners[#ns.cleaners + 1] = function(now)
    if now or not sound.running then
        unmute()
    end
end

-- ---------------------------------------------------------------------------------------------------------------------
-- A macro that changes by itself

local BODIES = {
    "#showtooltip item:117\n/use item:117",
    "#showtooltip item:4540\n/use item:4540",
}
local ICON = 134400 -- the question mark

-- Blizzard counts a character's macros after the places for all characters.
local function places()
    local account = ns.Find("Constants.MacroConsts.MAX_ACCOUNT_MACROS") or ns.Find("MAX_ACCOUNT_MACROS") or 120
    local own = ns.Find("Constants.MacroConsts.MAX_CHARACTER_MACROS") or ns.Find("MAX_CHARACTER_MACROS") or 30
    return account, own
end

-- The index of a macro with our name, and its text.
local function findMacro()
    local account, own = places()
    for i = 1, account + own do
        local ok, name, _, body = Call("GetMacroInfo", i)
        if ok and not ns.IsSecret(name) and name == TEST_NAME then
            return i, body
        end
    end
    return nil
end

local function isOurs(body)
    if ns.IsSecret(body) or type(body) ~= "string" then
        return false
    end
    for _, known in ipairs(BODIES) do
        if strtrim(body) == known then
            return true
        end
    end
    return false
end

local function macroWindowOpen()
    local window = ns.Find("MacroFrame")
    return type(window) == "table" and window:IsShown()
end

-- Takes our macro away: only with our name and one of our texts, and only after we wrote down that we made it.
local function dropMacro()
    if not ns.char.hold.macro then
        return true
    elseif InCombatLockdown() then
        ns.waiting = true
        return false
    end
    local index, body = findMacro()
    if index and not isOurs(body) then
        ns.char.hold.macro = nil -- somebody has rewritten it, so it is not ours any more
        return false, "its text is not ours any more, so it stays"
    elseif index then
        local ok, err = Call("DeleteMacro", index)
        if not ok or findMacro() then
            return false, ok and "it is still there" or err
        end
    end
    ns.char.hold.macro = nil
    return true
end

local macro = ns.Probe({
    id = "macro-edit",
    group = "change",
    title = "Can an AddOn change its own macro?",
    plan = "helpers-addon, probe 3",
    text = 'Close the macro window. Press Try: the probe makes one macro for this character, "LProbeTest", changes it '
        .. "two seconds later without a click, reads it, and deletes it. Your own macros are not touched. It needs one "
        .. "free place.",
    steps = {
        {
            label = "Try",
            combat = "out",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                local ok, _, count = Call("GetNumMacros")
                local _, most = places()
                if not ok or type(count) ~= "number" then
                    Line(p, "GetNumMacros: %s", Show(count))
                    return
                elseif count >= most then
                    Line(p, "No free place: %d of %d.", count, most)
                    return
                elseif macroWindowOpen() then
                    Line(p, "The macro window is open. Close it and try again.")
                    return
                elseif findMacro() then
                    Line(p, "There is a macro with this name already. It stays as it is, and nothing was tried.")
                    return
                end
                ns.char.hold.macro = true
                ns.Run(p, 20)
                local made, index = Call("CreateMacro", TEST_NAME, ICON, BODIES[1], true)
                Line(p, "CreateMacro: %s, place %s", made and "called" or "error", Show(index))
                local at, body = findMacro()
                Line(p, "Found again: %s, the text is ours: %s", at and "yes" or "no", isOurs(body) and "yes" or "no")
                if not at then
                    ns.Stop(p)
                    return
                end
                ns.After(p, 2, function()
                    at, body = findMacro()
                    if not at or not isOurs(body) or InCombatLockdown() or macroWindowOpen() then
                        Line(p, "Not changed: a fight or the macro window came between.")
                        ns.Stop(p)
                        return
                    end
                    local done, err = Call("EditMacro", at, nil, nil, BODIES[2])
                    Line(p, "EditMacro without a click: %s", done and "called" or Show(err))
                    at, body = findMacro()
                    Line(
                        p,
                        "The new text is there: %s",
                        type(body) == "string" and not ns.IsSecret(body) and strtrim(body) == BODIES[2] and "yes"
                            or "no"
                    )
                    ns.Stop(p)
                end)
            end,
        },
    },
    stop = function(p)
        if ns.char.hold.macro then
            local gone, why = dropMacro()
            Line(
                p,
                "The test macro is deleted: %s",
                gone and "yes" or "not yet, " .. Show(why or "it is done after the fight")
            )
        end
    end,
})

ns.cleaners[#ns.cleaners + 1] = function(now)
    if now or not macro.running then
        dropMacro()
    end
end

local eat -- the secure button of the next probe

ns.Probe({
    id = "macro-lines",
    group = "change",
    title = "Does a second /use line step in?",
    plan = "helpers-addon, probe 3, last point",
    text = "Have some plain food or drink in your bags that you can spare. Press Get ready, then click the button at the "
        .. "top of the screen. Its first line asks for a potion you do not have, the second for your food. One piece is "
        .. "eaten, if it works.",
    steps = {
        {
            label = "Get ready",
            combat = "out",
            fn = function(p)
                ns.Begin(p)
                local missing, food
                for _, id in ipairs({ 118, 858, 929, 1710, 2455, 3385 }) do
                    if not missing and ns.Get("C_Item.GetItemCount", id) == 0 then
                        missing = id
                    end
                end
                ns.EachUsable(function(id, _, _, class, sub)
                    if not food and class == 0 and sub == 5 then
                        food = id
                    end
                end)
                if not missing or not food then
                    Line(
                        p,
                        "Potion you lack: %s. Food or drink in the bags: %s. Both are needed.",
                        Show(missing),
                        Show(food)
                    )
                    return
                end
                local before = ns.Get("C_Item.GetItemCount", food)
                local name = ns.Get("C_Item.GetItemInfo", food)
                eat = ns.SecureButton(
                    eat,
                    "Use one: " .. (type(name) == "string" and Show(name) or "item " .. food),
                    string.format("/use item:%d\n/use item:%d", missing, food)
                )
                ns.Run(p, 120)
                Line(
                    p,
                    "First line: item %d, which you lack. Second line: item %d, you have %s.",
                    missing,
                    food,
                    Show(before)
                )
                ns.On(p, "BAG_UPDATE_DELAYED", function()
                    local left = ns.Get("C_Item.GetItemCount", food)
                    if type(left) == "number" and type(before) == "number" and left < before then
                        Line(p, "One is gone: the second line was used.")
                        ns.Stop(p)
                    end
                end)
            end,
        },
        {
            label = "Hide the button",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = function()
        ns.HideSecure(eat)
    end,
    question = "What did the click do?",
    choices = { "I began to eat or drink", "Nothing", "A message, and nothing else" },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- Gear that changes while mounting

-- Parts you can take off without harm, in the order we look for one you wear.
local PARTS = { { 10, "gloves" }, { 9, "bracers" }, { 8, "boots" }, { 6, "belt" } }

local function worn(slot)
    return ns.Get("GetInventoryItemID", "player", slot)
end

-- Our set, and only ours: made by this probe, with its name and the number it had then.
local function ourSet()
    return ns.Get("C_EquipmentSet.GetEquipmentSetID", TEST_NAME)
end

-- Puts the piece back on and deletes our set.
local dropGear
function dropGear()
    local held = ns.char.hold.gear
    if not held then
        return true
    elseif InCombatLockdown() then
        ns.waiting = true
        return false
    end
    if held.item and not worn(held.slot) then
        Call("C_Item.EquipItemByName", held.item, held.slot)
    end
    -- No set had this name before, so one without a number yet is ours too.
    local id = ourSet()
    if id and (held.set == nil or held.set == id) then
        local ok, err = Call("C_EquipmentSet.DeleteEquipmentSet", id)
        if not ok then
            return false, err
        end
    elseif not id and held.set == nil and not held.late then
        held.late = true -- the game makes a set a moment after it is asked: look once more
        C_Timer.After(2, dropGear)
        return false, "in two seconds"
    end
    ns.char.hold.gear = nil
    return true
end

local gear = ns.Probe({
    id = "gear-mount",
    group = "change",
    title = "Does gear change as you mount, without a click?",
    plan = "helpers-addon, probe 4",
    text = 'Press Get ready: the probe saves what you wear as a set named "LProbeTest", and names one piece. Take that '
        .. "piece off and mount up. It should go back on by itself. Then take it off once more and get off the mount: it "
        .. "should go back on again. At the end the set is deleted.",
    steps = {
        {
            label = "Get ready",
            combat = "out",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                local slot, piece, item
                for _, part in ipairs(PARTS) do
                    item = worn(part[1])
                    if item then
                        slot, piece = part[1], part[2]
                        break
                    end
                end
                if not slot then
                    Line(p, "You wear no gloves, bracers, boots or belt.")
                    return
                elseif ourSet() then
                    Line(p, "There is a set with this name already. It stays as it is, and nothing was tried.")
                    return
                elseif ns.Get("IsMounted") then
                    Line(p, "Get off the mount first.")
                    return
                end
                ns.char.hold.gear = { slot = slot, item = item }
                ns.Run(p, 300)
                local ok, err = Call("C_EquipmentSet.CreateEquipmentSet", TEST_NAME)
                if not ok then
                    Line(p, "CreateEquipmentSet: %s", Show(err))
                    ns.char.hold.gear = nil
                    ns.Stop(p)
                    return
                end
                local tried = { up = false, down = false }

                -- What a try has done, one and a half seconds later.
                local function look(words, after)
                    ns.After(p, 1.5, function()
                        local back = worn(slot) == item
                        Line(p, "%s: %s", words, back and "the piece is on again" or "nothing happened")
                        after(back)
                    end)
                end

                local function byName(words, after)
                    local fine, why = Call("C_Item.EquipItemByName", item, slot)
                    if not fine then
                        Line(p, "EquipItemByName: %s", Show(why))
                    end
                    look(words, after)
                end

                local function dismounted()
                    byName("Dismounting, EquipItemByName", function()
                        Line(p, "Finished.")
                        ns.Stop(p)
                    end)
                end

                local function mounted(id)
                    local fine, yes = Call("C_EquipmentSet.UseEquipmentSet", id)
                    Line(p, "UseEquipmentSet as you mount: %s, answer %s", fine and "called" or "error", Show(yes))
                    look("In the event itself", function(back)
                        if back then
                            Line(p, "Now take off your %s again and get off the mount.", piece)
                            return
                        end
                        Call("C_EquipmentSet.UseEquipmentSet", id)
                        look("From a timer after it", function(late)
                            if late then
                                Line(p, "Now take off your %s again and get off the mount.", piece)
                            else
                                byName("With EquipItemByName", function()
                                    Line(p, "Now take off your %s and get off the mount.", piece)
                                end)
                            end
                        end)
                    end)
                end

                ns.After(p, 1, function()
                    local id = ourSet()
                    if not id then
                        Line(
                            p,
                            "The set was not made. Are sets open to you? The game says: %s",
                            Show(select(2, Call("C_EquipmentSet.CanUseEquipmentSets")))
                        )
                        ns.Stop(p)
                        return
                    end
                    ns.char.hold.gear.set = id
                    Line(p, "Ready. Take off your %s and mount up.", piece)
                    ns.On(p, "PLAYER_MOUNT_DISPLAY_CHANGED", function()
                        if ns.Get("UnitOnTaxi", "player") or InCombatLockdown() then
                            return
                        end
                        local up = ns.Get("IsMounted") == true
                        if (up and tried.up) or (not up and (tried.down or not tried.up)) then
                            return
                        elseif worn(slot) then
                            Line(p, "You still wear your %s. Take the piece off and try again.", piece)
                            return
                        end
                        tried[up and "up" or "down"] = true
                        if up then
                            mounted(id)
                        else
                            dismounted()
                        end
                    end)
                end)
            end,
        },
        {
            label = "Stop and put back",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = function(p)
        if ns.char.hold.gear then
            local gone, why = dropGear()
            Line(
                p,
                "The set is deleted and the piece put back: %s",
                gone and "yes" or "not yet, " .. Show(why or "it is done after the fight")
            )
        end
    end,
})

ns.cleaners[#ns.cleaners + 1] = function(now)
    if now or not gear.running then
        dropGear()
    end
end

-- ---------------------------------------------------------------------------------------------------------------------
-- A buff taken off by an AddOn

local CANCEL = "HELPFUL|CANCELABLE"

-- Every buff you may take off now: auraInstanceID -> name.
local function buffs(p)
    local out = {}
    for i = 1, 40 do
        local ok, aura = Call("C_UnitAuras.GetAuraDataByIndex", "player", i, CANCEL)
        if not ok then
            Line(p, "Reading the buffs: %s", Show(aura))
            return out
        elseif ns.IsSecret(aura) then
            return out -- nothing here can be told apart
        elseif type(aura) ~= "table" then
            return out
        elseif not ns.IsSecret(aura.auraInstanceID) and type(aura.auraInstanceID) == "number" then
            out[aura.auraInstanceID] = Show(aura.name)
        end
    end
    return out
end

-- Takes off the one buff you cast for this, and says whether it went.
local function takeOff(p, words, after)
    local id = p.buff
    if not id or InCombatLockdown() then
        Line(p, "No buff to take off, or a fight began.")
        return
    end
    local ok, err = Call("C_UnitAuras.CancelAuraByInstanceID", "player", id)
    Line(p, "%s: %s", words, ok and "called" or Show(err))
    ns.After(p, 1.5, function()
        local gone = buffs(p)[id] == nil
        Line(p, "%s: the buff is %s", words, gone and "gone" or "still there")
        after(gone)
    end)
end

ns.Probe({
    id = "buff-off",
    group = "change",
    title = "May an AddOn take off a buff?",
    plan = "helpers-addon, probe 1",
    text = "Press Start, then cast a cheap buff on yourself that you can also right-click away. Only a buff that comes "
        .. "after the press is used, so your others are safe. Two seconds later the probe takes it off, without a click. "
        .. "If it stays, press Take it off: that is the same with a click.",
    steps = {
        {
            label = "Start",
            combat = "out",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                p.buff = nil
                local had = buffs(p)
                ns.Run(p, 120)
                Line(p, "Cast your buff now.")
                ns.On(p, "UNIT_AURA", function()
                    if p.buff or InCombatLockdown() then
                        return
                    end
                    for id, name in pairs(buffs(p)) do
                        if not had[id] then
                            p.buff = id
                            Line(p, "New buff: %s", name)
                            ns.After(p, 2, function()
                                takeOff(p, "Without a click", function(gone)
                                    if gone then
                                        ns.Stop(p)
                                    else
                                        Line(p, "Now press Take it off.")
                                    end
                                end)
                            end)
                            return
                        end
                    end
                end, "player")
            end,
        },
        {
            label = "Take it off",
            combat = "out",
            fn = function(p)
                if p.running and p.buff then
                    takeOff(p, "With a click", function()
                        ns.Stop(p)
                    end)
                else
                    Line(p, "Press Start first, and cast a buff.")
                end
            end,
        },
    },
    stop = function(p)
        p.buff = nil
    end,
})

-- ---------------------------------------------------------------------------------------------------------------------
-- This AddOn's own switch in the AddOn list

ns.Probe({
    id = "addon-switch",
    group = "change",
    title = "An AddOn off and on again in the list",
    plan = "lightning-bug, probe 6",
    text = "The button turns LustreProbe itself off and on again in the game's AddOn list, in one go, and looks whether "
        .. "the list is as before. Nothing is unloaded, no other AddOn is touched, and nothing is saved. First close the "
        .. "game's AddOn list.",
    steps = {
        {
            label = "Turn LustreProbe off and on again",
            combat = "out",
            fn = function(p)
                ns.Begin(p)
                local _, me = Call("UnitGUID", "player") -- never written down
                if ns.IsSecret(me) or type(me) ~= "string" then
                    Line(p, "The character's id: %s", ns.IsSecret(me) and "secret" or "missing")
                    return
                end
                local function state(words)
                    local _, mine = Call("C_AddOns.GetAddOnEnableState", ns.NAME, me)
                    local _, all = Call("C_AddOns.GetAddOnEnableState", ns.NAME)
                    Line(p, "%s: this character %s, all characters %s", words, Show(mine), Show(all))
                    return mine, all
                end
                local mine, all = state("Before")
                local off, err = Call("C_AddOns.DisableAddOn", ns.NAME, me)
                if not off then
                    Line(p, "DisableAddOn: %s", Show(err))
                end
                state("Off")
                local on, why = Call("C_AddOns.EnableAddOn", ns.NAME, me)
                if not on then
                    Line(p, "EnableAddOn: %s", Show(why))
                end
                local mineAfter, allAfter = state("On again")
                Line(p, "As before: %s", mine == mineAfter and all == allAfter and "yes" or "no")
                if mine ~= mineAfter or all ~= allAfter then
                    Call("C_AddOns.EnableAddOn", ns.NAME)
                    mineAfter, allAfter = state("On for all characters")
                    Line(p, "As before now: %s", mine == mineAfter and all == allAfter and "yes" or "no")
                end
                -- Forgets what was changed since the list was last saved.
                local reset, no = Call("C_AddOns.ResetAddOns")
                if not reset then
                    Line(p, "ResetAddOns: %s", Show(no))
                end
                state("After ResetAddOns")
            end,
        },
    },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- Who changes a setting?

local hooked -- the hook stays until a reload, so it is set once and does nothing while p.running is off
local watcher

watcher = ns.Probe({
    id = "cvar-watch",
    group = "change",
    title = "Who changes a setting of the game?",
    plan = "lightning-bug, probe 4",
    text = "Press Listen. Change one setting in the game's options and one in an AddOn, and turn both back. Then type "
        .. "/console scriptErrors 1 and /console scriptErrors 0: the probe puts that one back at Stop. Then fight an easy "
        .. "hostile mob for a minute, and press Stop. The listener stays quietly in the game until you reload.",
    steps = {
        {
            label = "Listen (until a reload)",
            combat = "out",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                p.seen, p.blocked = {}, 0
                local errors = ns.Get("C_CVar.GetCVar", "scriptErrors")
                ns.HoldCVar(p, "scriptErrors", type(errors) == "string" and errors or "0", true)
                ns.Run(p)
                local function note(words)
                    if not p.seen[words] then
                        p.seen[words] = true
                        Line(p, words)
                    end
                end
                p.heard = function(name)
                    if ns.IsSecret(name) or type(name) ~= "string" then
                        note("HOOK, name " .. Show(name))
                        return
                    end
                    local stack = type(debugstack) == "function" and debugstack(3) or ""
                    local by = "no stack"
                    if type(stack) == "string" and not ns.IsSecret(stack) then
                        by = "no AddOn in the stack"
                        for folder in string.gmatch(stack, "AddOns[/\\]([^/\\]+)[/\\]") do
                            if folder ~= ns.NAME then
                                by = "by " .. folder
                                break
                            end
                        end
                    end
                    note(string.format("HOOK %s, %s", ns.IsPrivate(name) and "(a private name)" or name, by))
                end
                if not hooked then
                    -- hook-reason: the question is what this hook sees and whether it does harm (ADR-0016).
                    local ok, err = pcall(hooksecurefunc, C_CVar, "SetCVar", function(name)
                        if watcher.running then
                            ns.Guard(watcher, watcher.heard)(name)
                        end
                    end)
                    hooked = ok
                    Line(p, "The hook: %s", ok and "set" or Show(err))
                end
                ns.On(p, "CVAR_UPDATE", function(name)
                    local plain = not ns.IsSecret(name) and type(name) == "string"
                    note("EVENT " .. (plain and ns.IsPrivate(name) and "(a private name)" or Show(name)))
                end)
                local function refused(who, call)
                    p.blocked = p.blocked + 1
                    note(string.format("REFUSED: %s, call %s", Show(who), Show(call)))
                end
                ns.On(p, "ADDON_ACTION_BLOCKED", refused)
                ns.On(p, "ADDON_ACTION_FORBIDDEN", refused)
            end,
        },
        {
            label = "Stop",
            fn = function(p)
                if p.running then
                    Line(p, "Refused actions meanwhile: %d", p.blocked)
                end
                ns.Stop(p)
            end,
        },
    },
})
