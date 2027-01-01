-- Macros that keep up (docs/plan/helpers-addon.md): macros that always use the best food, drink, potion or bandage you
-- carry. A macro is made by a click only. We change one only if it has our name and its text is, line for line, what
-- we would write: a macro the player rewrote is never touched, and none is ever deleted.
-- No macro changes in a fight, or while the macro window is open: that window may save its old text over ours.
local _, ns = ...

if not ns.me then
    return
end

local ICON = 134400 -- the question mark: the game then shows the item's own picture
local LAST_BAG = 4 -- 0 is the backpack. The fifth holds only reagents
local WAIT, WINDOW = 0.5, 2 -- seconds: many changes at once count as one; how often we look for a closed window
local CONSUMABLE = 0 -- Enum.ItemClass.Consumable
local WELL_FED = 19705 -- a spell with the game's word for it in every language

-- sub: Enum.ItemConsumableSubclass. An item is of a kind when its spell has the same name as one of the sample spells,
-- or as the spell of a sample item: names, because every rank has its own number. Only the game can show that these
-- samples are right on Forever. lines: how many /use lines. In a fight the next potion is used when the best runs out.
local KINDS = {
    { id = "food", name = "Sundry Food", word = "Food", a = "food", sub = 5, spell = 433 },
    { id = "drink", name = "Sundry Drink", word = "Drink", a = "drink", sub = 5, spell = 430 },
    {
        id = "heal",
        name = "Sundry Heal",
        word = "Healing potion",
        a = "healing potion",
        sub = 1,
        spell = 439,
        item = 118,
        lines = 3,
    },
    {
        id = "mana",
        name = "Sundry Mana",
        word = "Mana potion",
        a = "mana potion",
        sub = 1,
        spell = 437,
        item = 2455,
        lines = 3,
    },
    { id = "bandage", name = "Sundry Bandage", word = "Bandage", a = "bandage", sub = 7, target = "[@player] " },
}

local helper = ns.Helper("macros", {
    name = "Macros that keep up",
    page = "bags",
    search = "food drink potion bandage heal mana",
    line = "Macros that always use the best food, drink, potion or bandage you carry. Drag them to your action bar.",
    defaults = {
        macrosConjured = true, -- conjured food and water first
    },
})

local facts = {} -- item number -> what it is, or false when it is nothing for us. Never changes, so it is kept
local asked = {} -- item numbers whose data we asked the game for
local spells = {} -- spell numbers whose text we asked the game for -> true once it answered
local refused = {} -- kind -> a text the game did not take. Not tried again until another one is wanted
local state = {} -- kind -> { made, changed, words }: what the page shows
local waiting = false -- a macro should change, but the macro window is open

-- ---------------------------------------------------------------------------------------------------------------------
-- What you carry

local function text(value)
    return ns.IsText(value) and value or nil
end

local function askFor(id)
    if not asked[id] then
        asked[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
end

-- The names of a kind's sample spells, as a set. Second: false while the game has not loaded all of them.
local function sampleNames(kind)
    local names = {}
    local spell = kind.spell and text(C_Spell.GetSpellName(kind.spell))
    local item = kind.item and text((C_Item.GetItemSpell(kind.item)))
    if spell then
        names[spell] = true
    end
    if item then
        names[item] = true
    elseif kind.item then
        askFor(kind.item)
        return names, false
    end
    return names, next(names) ~= nil
end

-- The kind of an item, by its group and its spell. Second: false while the game has not told all of it yet.
local function kindOf(id, sub)
    local known, spell = true, nil
    for _, kind in ipairs(KINDS) do
        if kind.sub == sub then
            if not kind.spell then
                return kind, true
            end
            spell = spell or text((C_Item.GetItemSpell(id)))
            local names, all = sampleNames(kind)
            if spell and names[spell] then
                return kind, true
            end
            known = known and spell ~= nil and all
        end
    end
    return nil, known
end

-- Whether the game has the text of the item's spell. Until then the item's own text lacks it, and food that gives a
-- buff would look plain.
local function hasSpellText(id)
    local _, spell = C_Item.GetItemSpell(id)
    if not ns.IsNumber(spell) or spells[spell] or C_Spell.IsSpellDataCached(spell) then
        return true
    elseif spells[spell] == nil then
        spells[spell] = false
        C_Spell.RequestLoadSpellData(spell)
    end
    return false
end

-- Whether the item's text says that it is conjured, and whether it gives the buff of good food. nil: no text yet.
local function readText(id)
    local data = C_TooltipInfo.GetItemByID(id)
    if issecretvalue(data) or type(data) ~= "table" or type(data.lines) ~= "table" then
        return nil
    end
    local word = text(C_Spell.GetSpellName(WELL_FED))
    local conjured, buff = false, false
    for _, line in ipairs(data.lines) do
        local words = text(line.leftText)
        if words then
            conjured = conjured or words == ITEM_CONJURED
            buff = buff or word ~= nil and string.find(string.lower(words), string.lower(word), 1, true) ~= nil
        end
    end
    return conjured, buff
end

-- What an item is, false when it is nothing for us, or nil when the game cannot say yet.
local function learn(id)
    local _, _, _, _, _, class, sub = C_Item.GetItemInfoInstant(id)
    if not ns.IsNumber(class) or not ns.IsNumber(sub) then
        return nil
    elseif class ~= CONSUMABLE then
        return false
    end
    local name, _, _, itemLevel, level = C_Item.GetItemInfo(id)
    if not ns.IsText(name) then
        askFor(id)
        return nil
    end
    local kind, known = kindOf(id, sub)
    if not kind then
        if known then
            return false
        end
        return nil
    end
    local conjured = false
    if kind.sub == 5 then
        if not hasSpellText(id) then
            return nil
        end
        local buff
        conjured, buff = readText(id)
        if conjured == nil then
            return nil
        elseif buff then -- never eaten by mistake
            return false
        end
    end
    return {
        id = id,
        kind = kind.id,
        name = name,
        level = ns.IsNumber(level) and level or 0,
        itemLevel = ns.IsNumber(itemLevel) and itemLevel or 0,
        conjured = conjured,
    }
end

local function usable(item, myLevel)
    if item.level > myLevel then
        return false
    end
    local can = C_PlayerInfo.CanUseItem(item.id) -- such as a bandage that needs more First Aid
    return issecretvalue(can) or can ~= false
end

-- Best first: conjured if you want that, then the highest level needed, the highest item level, the fewest left.
local function sorter()
    local conjuredFirst = ns.Get("macrosConjured")
    return function(a, b)
        if conjuredFirst and a.conjured ~= b.conjured then
            return a.conjured
        elseif a.level ~= b.level then
            return a.level > b.level
        elseif a.itemLevel ~= b.itemLevel then
            return a.itemLevel > b.itemLevel
        elseif a.count ~= b.count then
            return a.count < b.count
        end
        return a.id < b.id
    end
end

-- What the bags hold: kind -> items, best first.
local function carried()
    local lists, seen, myLevel = {}, {}, UnitLevel("player")
    for _, kind in ipairs(KINDS) do
        lists[kind.id] = {}
    end
    if not ns.IsNumber(myLevel) then
        return lists
    end
    for bag = 0, LAST_BAG do
        local slots = C_Container.GetContainerNumSlots(bag)
        for slot = 1, ns.IsNumber(slots) and slots or 0 do
            local id = C_Container.GetContainerItemID(bag, slot)
            if ns.IsNumber(id) and not seen[id] then
                seen[id] = true
                if facts[id] == nil then
                    facts[id] = learn(id)
                end
                local item = facts[id]
                if item and usable(item, myLevel) then
                    local count = C_Item.GetItemCount(id)
                    item.count = ns.IsNumber(count) and count or 0
                    table.insert(lists[item.kind], item)
                end
            end
        end
    end
    local better = sorter()
    for _, list in pairs(lists) do
        table.sort(list, better)
    end
    return lists
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The macros

local function bodyOf(kind, ids)
    local lines = { "#showtooltip item:" .. ids[1] }
    for i = 1, math.min(#ids, kind.lines or 1) do
        lines[#lines + 1] = "/use " .. (kind.target or "") .. "item:" .. ids[i]
    end
    return table.concat(lines, "\n")
end

-- Ours only if we would write exactly this text for the items in it.
local function isOurs(kind, body)
    local ids = {}
    for id in string.gmatch(body, "/use [^\n]-item:(%d+)") do
        ids[#ids + 1] = id
    end
    return ids[1] ~= nil and bodyOf(kind, ids) == body
end

local function places()
    local const = type(Constants) == "table" and Constants.MacroConsts
    const = type(const) == "table" and const or {}
    return const.MAX_ACCOUNT_MACROS or 120, const.MAX_CHARACTER_MACROS or 30
end

-- Our macro among those of this character: its place and its text. Third: one with our name has another text.
local function find(kind)
    local _, count = GetNumMacros()
    local before, changed = places(), false
    for place = before + 1, before + (ns.IsNumber(count) and count or 0) do
        local name, _, body = GetMacroInfo(place)
        if ns.IsText(name) and name == kind.name then
            body = ns.IsText(body) and strtrim(body) or ""
            if isOurs(kind, body) then
                return place, body, false
            end
            changed = true
        end
    end
    return nil, nil, changed
end

local function windowOpen()
    return MacroFrame ~= nil and MacroFrame:IsShown()
end

local function wantedBody(kind, list)
    local ids = {}
    for i, item in ipairs(list) do
        ids[i] = item.id
    end
    return bodyOf(kind, ids)
end

-- Writes one macro if it has to change. The place was found a moment ago in the same call.
local function write(kind, place, body, wanted)
    if body == wanted or refused[kind.id] == wanted then
        return
    elseif windowOpen() then
        waiting = true
        return
    end
    EditMacro(place, nil, nil, wanted)
    local _, now = find(kind)
    refused[kind.id] = now ~= wanted and wanted or nil
end

local check

local function update()
    local lists, before = nil, {}
    for _, kind in ipairs(KINDS) do
        local old = state[kind.id]
        before[kind.id] = old and old.words
    end
    local waited = waiting
    waiting = false
    local news = false
    for _, kind in ipairs(KINDS) do
        local place, body, changed = find(kind)
        local words
        if place then
            lists = lists or carried() -- no macro of ours: the bags are not read at all
            local list = lists[kind.id]
            if list[1] then
                write(kind, place, body, wantedBody(kind, list))
                words = kind.word .. ": " .. list[1].name .. " (" .. list[1].count .. ")"
                if refused[kind.id] then
                    words = kind.word .. ": The game did not let this macro change."
                end
            else -- the macro stays as it was
                words = kind.word .. ": Nothing in your bags."
            end
        elseif changed then
            words = kind.word .. ": You changed this macro, so it stays as it is."
        end
        state[kind.id] = { made = place ~= nil, changed = changed, words = words }
        news = news or words ~= before[kind.id]
    end
    if waiting then
        helper.After(WINDOW, check, "window")
    end
    if news or waiting ~= waited then
        ns.RefreshPage()
    end
end

function check()
    helper.AfterFight("macros", update)
end

local function soon()
    helper.After(WAIT, check, "check")
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The page

-- Why no macro can be made or picked up now.
local function refusal()
    if InCombatLockdown() then
        return "Not in a fight. Try again after it."
    elseif windowOpen() then
        return "Close the macro window first."
    end
end

local function make(kind)
    if not helper.IsRunning() then
        return
    end
    local why = refusal()
    local place, _, changed = find(kind)
    local _, count = GetNumMacros()
    local _, most = places()
    local list = not why and not place and carried()[kind.id]
    if why then
        ns.Say(why)
    elseif changed then
        ns.Say('You already have another macro named "' .. kind.name .. '". It stays as it is.')
    elseif place then
        update()
    elseif not ns.IsNumber(count) or count >= most then
        ns.Say("This character has no room for another macro. Delete one first.")
    elseif not list[1] then
        ns.Say("There is no " .. kind.a .. " in your bags that you can use. Carry some, then make the macro.")
    else
        CreateMacro(kind.name, ICON, wantedBody(kind, list), true)
        if find(kind) then
            ns.Say('Made the macro "' .. kind.name .. '". Pick it up and drop it on your action bar.')
        else
            ns.Say("The game did not make the macro.")
        end
        update()
    end
end

local function pickUp(kind)
    if not helper.IsRunning() then
        return
    end
    local why = refusal()
    local place = find(kind)
    if why then
        ns.Say(why)
    elseif place then
        PickupMacro(place)
    else -- deleted or changed since
        update()
    end
end

local rows = helper.rows

for _, kind in ipairs(KINDS) do
    local function has(what)
        return state[kind.id] ~= nil and state[kind.id][what]
    end
    rows[#rows + 1] = {
        type = "button",
        label = "Make the " .. kind.a .. " macro",
        desc = 'Makes a macro named "' .. kind.name .. '" for this character.',
        search = "macro create action bar " .. kind.name,
        func = helper.Guard(function()
            make(kind)
        end),
        hidden = function()
            return has("made") or has("changed")
        end,
    }
    rows[#rows + 1] = {
        type = "button",
        label = "Pick up the " .. kind.a .. " macro",
        desc = "Puts the macro on your mouse pointer. Click a place on your action bar to drop it.",
        search = "macro drag action bar " .. kind.name,
        func = helper.Guard(function()
            pickUp(kind)
        end),
        hidden = function()
            return not has("made")
        end,
    }
    rows[#rows + 1] = ns.TextRow(function()
        return has("words") or nil
    end)
end

rows[#rows + 1] = {
    type = "toggle",
    key = "macrosConjured",
    label = "Use conjured food and water first",
    desc = "Even when you carry something better. Conjured things are gone when you log out for a while.",
    search = "macro mage conjure eat drink",
    hidden = function()
        return not ns.IsText(ITEM_CONJURED) -- without the game's word for it we cannot tell
    end,
}
rows[#rows + 1] = ns.TextRow(function()
    return waiting and "The macro window is open. Your macros change when you close it." or nil
end)
rows[#rows + 1] = { type = "text", label = "In a fight a macro cannot change. It changes right after." }

-- ---------------------------------------------------------------------------------------------------------------------

-- None of these is in the game's documents.
function helper.Missing()
    return type(CreateMacro) ~= "function"
        or type(EditMacro) ~= "function"
        or type(GetMacroInfo) ~= "function"
        or type(GetNumMacros) ~= "function"
        or type(PickupMacro) ~= "function"
end

function helper.Start()
    helper.On("BAG_UPDATE_DELAYED", soon)
    helper.On("PLAYER_LEVEL_UP", soon)
    helper.On("UPDATE_MACROS", soon) -- the macros have come at login, or the player made, changed or deleted one
    helper.On("ITEM_DATA_LOAD_RESULT", function(id)
        if ns.IsNumber(id) and asked[id] then
            soon()
        end
    end)
    helper.On("SPELL_DATA_LOAD_RESULT", function(id)
        if ns.IsNumber(id) and spells[id] == false then
            spells[id] = true -- also when the game has no text for it: then there is nothing to wait for
            soon()
        end
    end)
    soon()
end

-- The macros stay as they are. They only stop changing.
function helper.Stop()
    asked, spells, refused, state, waiting = {}, {}, {}, {}, false
end

helper.Changed = soon
