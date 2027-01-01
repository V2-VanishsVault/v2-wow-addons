-- Riding set (docs/plan/helpers-addon.md): one of your equipment sets goes on when you mount, and your own gear comes
-- back when you dismount.
-- Before anything changes, your own gear is noted for this character, so a /reload or a logout on the mount does not
-- lose the note. On foot again, only what the riding set put on is taken back: a slot you changed yourself stays as
-- you left it. Nothing is ever sold, deleted or taken off into the bags by us; the worst case is a piece that stays in
-- your bags, and then the chat names it.
-- C_EquipmentSet.GetItemLocations is never called: DaylightUI notes that it crashed the game.
local _, ns = ...

if not ns.me then
    return
end

local WAIT = 0.5 -- seconds after mounting, so that the mount is really there and a quick dismount does nothing
local AGAIN = 0.5 -- while something is in the way, such as a cast
local PATIENCE, SLOWLY = 60, 5 -- so often in a row, then only every few seconds, such as during a long craft
local SWAP = 3 -- by then the game has changed the set, should it not say so itself
local SETTLE, TRIES = 1, 5 -- your own gear: a look after each try, and how many tries
local LAST_BAG, LAST_SLOT = 4, 19
local MAIN_HAND, OFF_HAND = 16, 17
local EMPTY, IGNORED = 0, 1 -- what a set says for a slot it empties, and for one it leaves alone
local NONE = "none"

local helper = ns.Helper("riding", {
    name = "Riding set",
    page = "bags",
    search = "mount gear equipment set speed",
    line = "Puts on one of your equipment sets when you mount, and your own gear again when you dismount.",
    defaults = {
        ridingNotInside = true, -- not in dungeons and battlegrounds
    },
})

local swapping = nil -- a table of its own for each time we asked for the set, until the game has finished
local waits = 0

-- The note, SundryCharDB.ridingNote: gear[slot] = the link of what you wore, want[slot] = the item number the riding
-- set has for the slot, back = how often we tried to put your own gear back (nil while you ride).

-- ---------------------------------------------------------------------------------------------------------------------
-- What is there

-- A link without your level and talents, which the game writes into every link: they may change while you ride.
local function keyOf(link)
    local item = string.match(link, "|H(item:[^|]+)|h") or link
    local front, rest = string.match(item, "^(item:" .. string.rep("[^:]*:", 7) .. "[^:]*):[^:]*:[^:]*(.*)$")
    return front and front .. "::" .. rest or item
end

local function numberOf(link)
    return tonumber(string.match(link, "item:(%d+)")) or EMPTY
end

-- What you wear: slot -> link. nil when the game cannot tell all of it now.
local function wornNow()
    local worn, any = {}, false
    for slot = 1, LAST_SLOT do
        local id, link = GetInventoryItemID("player", slot), GetInventoryItemLink("player", slot)
        if ns.IsText(link) then
            worn[slot], any = link, true
        elseif issecretvalue(link) or issecretvalue(id) or id then
            return nil
        end
    end
    return any and worn or nil -- nothing at all: at login the gear may come a moment later
end

local function wears(worn, slot, link)
    return worn[slot] ~= nil and keyOf(worn[slot]) == keyOf(link)
end

-- What the bags hold: key -> { link, locked }.
local function inBags()
    local found = {}
    for bag = 0, LAST_BAG do
        local slots = C_Container.GetContainerNumSlots(bag)
        for slot = 1, ns.IsNumber(slots) and slots or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local link = info and info.hyperlink
            if ns.IsText(link) then
                found[keyOf(link)] = { link = link, locked = info.isLocked }
            end
        end
    end
    return found
end

-- The chosen set's number, and whether you wear it. nil: none chosen, or it is gone.
local function chosen()
    local id = ns.GetOwn("ridingSet")
    if not ns.IsNumber(id) then
        return nil
    end
    local name, _, _, wearing = C_EquipmentSet.GetEquipmentSetInfo(id)
    if ns.IsText(name) then
        return id, wearing == true
    end
end

local function riding()
    return IsMounted() and not (ns.Get("ridingNotInside") and IsInInstance())
end

local function casting(name)
    return issecretvalue(name) or name ~= nil
end

-- Something that gear must not be changed in. Blizzard's own code asks for the cast and the locked items too.
local function busy(set)
    if swapping or CursorHasItem() or casting((UnitCastingInfo("player"))) or casting((UnitChannelInfo("player"))) then
        return true
    end
    for slot = 1, LAST_SLOT do
        if IsInventoryItemLocked(slot) then
            return true
        end
    end
    return set ~= nil and C_EquipmentSet.EquipmentSetContainsLockedItems(set) == true
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The two changes

local look

local function wait()
    waits = waits + 1
    helper.After(waits <= PATIENCE and AGAIN or SLOWLY, look, "look")
end

-- Mounted. An older note is there when you mounted again before all of your own gear was back: what it still holds is
-- your own, whatever you wear in that slot now.
local function putOn(set, worn, old)
    local items = C_EquipmentSet.GetItemIDs(set)
    if issecretvalue(items) or type(items) ~= "table" then
        return -- without it we could not tell later what is yours
    end
    local ignored = C_EquipmentSet.GetIgnoredSlots(set)
    ignored = not issecretvalue(ignored) and type(ignored) == "table" and ignored or {}
    local gear, want = {}, {}
    for slot = 1, LAST_SLOT do
        gear[slot] = old and old.gear[slot] or worn[slot]
        -- The docs allow no answer for a slot. Then the set empties it, unless it says that it leaves it alone.
        want[slot] = ignored[slot] and IGNORED or ns.IsNumber(items[slot]) and items[slot] or EMPTY
    end
    ns.SetOwn("ridingNote", { gear = gear, want = want })
    local this = {}
    swapping = this
    helper.After(SWAP, function()
        if swapping == this then -- not a later one
            swapping = nil
        end
    end)
    C_EquipmentSet.UseEquipmentSet(set)
end

-- Whether the riding set is why this slot does not hold what the note says.
local function changedByUs(note, worn, slot)
    local now, want = worn[slot], note.want[slot]
    if want ~= IGNORED and want == (now and numberOf(now) or EMPTY) then
        return true
    end
    -- A weapon for two hands takes the other hand's piece off, though the set says nothing about that slot.
    local weapon, mine = worn[MAIN_HAND], note.gear[MAIN_HAND]
    return slot == OFF_HAND
        and not now
        and weapon ~= nil
        and numberOf(weapon) == note.want[MAIN_HAND]
        and (not mine or keyOf(weapon) ~= keyOf(mine))
end

-- Keeps only what we have to put back.
local function prune(note, worn)
    local ours = {}
    for slot = 1, LAST_SLOT do
        local link = note.gear[slot]
        if link and not wears(worn, slot, link) and changedByUs(note, worn, slot) then
            ours[slot] = link
        end
    end
    note.gear = ours
end

-- Asks for each missing piece once. Returns the links of those that are neither worn nor in the bags, how many were
-- asked for, whether the game holds one of them locked, and the links of those that may need another try. The weapon
-- hand comes before the other one.
local function askBack(note, worn)
    local wearing, bags = {}, inBags()
    local gone, count, locked, unsure = {}, 0, false, {}
    local weapon = note.gear[MAIN_HAND]
    local newWeapon = weapon and not wears(worn, MAIN_HAND, weapon)
    for _, link in pairs(worn) do
        wearing[keyOf(link)] = true
    end
    for slot = 1, LAST_SLOT do
        local link = note.gear[slot]
        local key = link and keyOf(link)
        if link and not wears(worn, slot, link) then
            local there = bags[key]
            if there and there.locked then
                locked = true
                unsure[#unsure + 1] = link
            elseif there then
                count = count + 1
                C_Item.EquipItemByName(there.link, slot)
                if slot == OFF_HAND and newWeapon then -- a weapon for two hands may still be in the way
                    unsure[#unsure + 1] = link
                end
            elseif wearing[key] then -- a ring on the other finger is not lost
                unsure[#unsure + 1] = link
            else
                gone[#gone + 1] = link
            end
        end
    end
    return gone, count, locked, unsure
end

local function tell(links)
    if #links > 0 then
        ns.Say("Could not put this back on: " .. table.concat(links, ", ") .. ". Is it in your bags?")
    end
end

-- The pieces of the note you do not wear.
local function missing(note, worn)
    local links = {}
    for slot = 1, LAST_SLOT do
        local link = note.gear[slot]
        if link and not wears(worn, slot, link) then
            links[#links + 1] = link
        end
    end
    return links
end

-- On foot. One try, then a look a moment later, until all is back or nothing more can be done.
local function putBack(note, worn)
    if not note.back then
        prune(note, worn)
        note.back = 0
    end
    if note.back >= TRIES then
        ns.SetOwn("ridingNote", nil)
        tell(missing(note, worn))
        return
    end
    local gone, count, locked = askBack(note, worn)
    if count > 0 or locked then
        note.back = note.back + 1
        helper.After(SETTLE, look, "look")
        return
    end
    ns.SetOwn("ridingNote", nil)
    tell(gone)
end

-- ---------------------------------------------------------------------------------------------------------------------
-- When

-- Does what fits this moment. Never runs in a fight.
local function act()
    local note = ns.GetOwn("ridingNote")
    local ride = riding()
    local set, wearing
    if ride then
        set, wearing = chosen()
    end
    if note and ride and not note.back then
        return -- the riding gear is on
    elseif not note and (not set or wearing) then
        return
    elseif UnitIsDeadOrGhost("player") or UnitOnTaxi("player") then
        return -- an event tells when that ends
    end
    local worn = not busy(set) and wornNow()
    if not worn then
        wait()
        return
    end
    waits = 0
    if set then
        putOn(set, worn, note)
    else
        putBack(note, worn)
    end
end

function look()
    helper.AfterFight("gear", act)
end

local function soon()
    waits = 0
    helper.After(WAIT, look, "look")
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The page

-- The names of your sets, by their number as a text, and their order.
local function sets()
    local names, order = { [NONE] = "None" }, { NONE }
    local ids = C_EquipmentSet.GetEquipmentSetIDs()
    for _, id in ipairs(not issecretvalue(ids) and type(ids) == "table" and ids or {}) do
        local name = C_EquipmentSet.GetEquipmentSetInfo(id)
        if ns.IsText(name) then
            names[tostring(id)] = name
            order[#order + 1] = tostring(id)
        end
    end
    return names, order
end

local function noSets()
    local _, order = sets()
    return #order == 1
end

-- Daylight Armory can save what you wear when you change your talents. It is not ours, so each step is asked.
local function armorySaves()
    local db = type(DaylightArmory) == "table" and DaylightArmory.db
    return type(db) == "table" and db.autoSave == true
end

helper.rows = {
    {
        type = "dropdown",
        label = "Set to ride in",
        desc = "One of the equipment sets you saved in the character window. Each character has its own choice.",
        search = "riding mount gear equipment set speed carrot spurs",
        choices = sets,
        get = function()
            return tostring(chosen() or NONE)
        end,
        set = helper.Guard(function(value)
            ns.SetOwn("ridingSet", tonumber(value))
            soon() -- you may be riding already
            ns.RefreshPage()
        end),
        default = function()
            return NONE
        end,
        hidden = noSets,
    },
    ns.TextRow(function()
        return noSets() and "Make a set in the character window first." or nil
    end),
    {
        type = "toggle",
        key = "ridingNotInside",
        label = "Not in dungeons and battlegrounds",
        desc = "You keep your own gear on when you mount there.",
        search = "riding mount gear instance raid pvp",
    },
    {
        type = "text",
        label = "If you are attacked while you ride, you fight in your riding gear. Gear cannot change in a fight.",
    },
    { type = "text", label = "A slot that was empty before you mounted keeps the riding piece." },
    ns.TextRow(function()
        return armorySaves() and "Daylight Armory saves the gear you wear when you change your talents. Dismount first."
            or nil
    end),
}

-- ---------------------------------------------------------------------------------------------------------------------

-- The three about what you wear are not in the game's documents.
function helper.Missing()
    return type(C_EquipmentSet) ~= "table"
        or type(C_EquipmentSet.UseEquipmentSet) ~= "function"
        or type(C_EquipmentSet.GetItemIDs) ~= "function"
        or type(C_EquipmentSet.GetIgnoredSlots) ~= "function"
        or type(GetInventoryItemID) ~= "function"
        or type(GetInventoryItemLink) ~= "function"
        or type(IsInventoryItemLocked) ~= "function"
end

function helper.Start()
    local note = ns.GetOwn("ridingNote")
    if note then
        note.back = nil -- it may be old: look again at what is really from the riding set
    end
    helper.On("PLAYER_MOUNT_DISPLAY_CHANGED", soon)
    helper.On("PLAYER_ENTERING_WORLD", soon)
    helper.On("PLAYER_ALIVE", soon)
    helper.On("PLAYER_UNGHOST", soon)
    helper.On("PLAYER_CONTROL_GAINED", soon) -- the end of a flight
    helper.On("EQUIPMENT_SWAP_FINISHED", function()
        swapping = nil
    end)
    helper.On("EQUIPMENT_SETS_CHANGED", ns.RefreshPage)
    soon()
end

-- Switched off while you ride: one try to put your own gear back, without a second look, so the chat names what may
-- need one. Where gear cannot change at this moment the note stays, and the chat says so.
function helper.Stop()
    local note = ns.GetOwn("ridingNote")
    local held = swapping
    swapping, waits = nil, 0
    if not note then
        return
    end
    local free = not held and not InCombatLockdown() and not UnitIsDeadOrGhost("player") and not UnitOnTaxi("player")
    local worn = free and not busy() and wornNow()
    if not worn then
        ns.Say("Your own gear is not back on yet: it is in your bags. Turn the riding set on again on foot to get it.")
        return
    end
    if not note.back then
        prune(note, worn)
    end
    local gone, _, _, unsure = askBack(note, worn)
    ns.SetOwn("ridingNote", nil) -- only now: an error before this must not lose it
    tell(gone)
    if #unsure > 0 then
        ns.Say("Look if this is back on: " .. table.concat(unsure, ", ") .. ". If not, put it on yourself.")
    end
end

helper.Changed = soon
