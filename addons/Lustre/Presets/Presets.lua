-- Whole looks: using one, the way back, and the player's own (docs/plan/presets.md). Rules.lua says what a look may
-- hold, GradientPlaces.lua writes it (Places.Apply), Page.lua has the buttons. It writes DaylightUI's settings, so call
-- Use and Undo from a click only.
--
-- A look: { id, name, line, set = { key = value, as Rules.lua checks }, own = true for one of the player's, gone = the
-- keys this Lustre does not know }.
--
--   Presets.All(), Presets.Find(id)   ours, then the player's
--   Presets.Use(look, done)           done() runs when it is over. False when it cannot start now
--   Presets.Undo(done)                the same. One step; it works after a reload too
--   Presets.CanUndo()                 the name of the look it would take back, or nil
--   Presets.State()                   { busy } or { look, changed }: the look in use, and whether it is so still
--   Presets.result                    what the last click came to, for the page's line: see finish and Undo
--   Presets.Save(id)                  the look as it is now, as a new one or over one of the player's. Its look, or nil
--   Presets.Add(name, set), Presets.Rename(id, name), Presets.Delete(id), Presets.IsFull()
--   Presets.RemoveOwn()               all of the player's own looks go, for "Reset page"
--   Presets.Removed()                 how many of them Undo brings back before it takes a look back, or nil
--   Presets.BringBack()               brings those back
--
-- Saved in DaylightUI's profile: presets.parts.<part>, presets.readyBars, presets.used (an id), presets.left (what that
-- look did not set: keys, and "part:<id>" for a part that was off), presets.before (the way back) and presets.removed
-- (the number of the last reset). The player's own looks are in LustrePresetsDB, for every character and profile, and
-- so are those a reset removed: removed = { { n = its number, was = presets.removed before it, list }, ... }, and
-- resets = the highest such number there ever was.
local _, ns = ...
if not ns.me or not ns.PresetRules then
    return
end

local API, me, Places, Rules = ns.API, ns.me, ns.Places, ns.PresetRules
local Presets = { MOST = 30, NAME_LETTERS = 30 }
local RESETS = 3 -- so many resets can be taken back
ns.Presets = Presets

Presets.ready = Places.ready

-- What DaylightUI needs for a border of ours to be seen, and is no part of a look: { path, whether it is fine, value }.
local NEEDS = {
    {
        path = "heavyBorder",
        fine = function(value)
            return value ~= false
        end,
        value = true,
    },
    {
        path = "borderPx",
        fine = function(value)
            return type(value) ~= "number" or value >= 3
        end,
        value = 8,
    },
}
-- It runs the accent over a border style, a metal one too.
local SWEEP = "gradientBorder"
local EXTRA = { [SWEEP] = "Borders", heavyBorder = "Borders", borderPx = "Borders" }

-- ---------------------------------------------------------------------------------------------
-- The player's own looks
-- ---------------------------------------------------------------------------------------------

local function cleanName(text)
    return ns.InfoBar.CleanText(text, Presets.NAME_LETTERS)
end
Presets.CleanName = cleanName

local function number(value)
    return type(value) == "number" and value >= 1 and value < 1e9 and math.floor(value) or nil -- (no NaN either)
end

local function db()
    if type(LustrePresetsDB) ~= "table" then
        LustrePresetsDB = { v = 1 }
    end
    local all = LustrePresetsDB
    if type(all.list) ~= "table" then
        all.list = {}
    end
    local removed = {}
    for _, batch in pairs(type(all.removed) == "table" and all.removed or {}) do
        if type(batch) == "table" and number(batch.n) and type(batch.list) == "table" then
            removed[#removed + 1] = batch
        end
    end
    table.sort(removed, function(a, b)
        return a.n < b.n
    end)
    all.removed = removed[1] and removed or nil
    local highest = 0
    local function count(list)
        for _, entry in pairs(list) do
            highest = math.max(highest, type(entry) == "table" and number(entry.n) or 0)
        end
    end
    count(all.list)
    for _, batch in ipairs(removed) do
        count(batch.list) -- a look that comes back keeps its number
    end
    if type(all.next) ~= "number" or not (all.next > highest and all.next < 2e9) then
        all.next = highest + 1
    end
    return all
end

-- A saved entry as a look, or nil when it is not in order: then it stays saved, and is not shown.
local function asLook(entry)
    local n = type(entry) == "table" and entry.n
    if type(n) ~= "number" or n < 1 or n >= 1e9 or n ~= math.floor(n) then
        return nil
    elseif not ns.PresetText.Plain(entry) or type(entry.set) ~= "table" then
        return nil
    end
    local set, gone = Rules.Clean(entry.set)
    local name = cleanName(entry.name)
    return {
        id = "own:" .. n,
        name = name ~= "" and name or "My look " .. n,
        line = "A look of your own.",
        set = set,
        gone = gone,
        own = true,
    }
end

-- The looks and their entries, in order.
local cached
local function own()
    if not cached then
        cached = { looks = {}, entries = {} }
        local seen = {}
        for i, entry in ipairs(db().list) do
            local look = asLook(entry)
            if look and not seen[look.id] then
                seen[look.id] = true
                table.insert(cached.looks, look)
                cached.entries[look.id] = { at = i, entry = entry }
            end
        end
    end
    return cached
end

--- Reads the saved looks again next time.
function Presets.Forget()
    cached = nil
end

function Presets.Own()
    return own().looks
end

function Presets.All()
    local out = {}
    for _, list in ipairs({ ns.PresetLooks, Presets.Own() }) do
        for _, look in ipairs(list) do
            out[#out + 1] = look
        end
    end
    return out
end

function Presets.Find(id)
    for _, look in ipairs(Presets.All()) do
        if look.id == id then
            return look
        end
    end
end

function Presets.IsFull()
    return #Presets.Own() >= Presets.MOST
end

local function put(name, set)
    if Presets.IsFull() then
        return nil
    end
    local all = db()
    local entry = { n = all.next, name = name, set = set }
    all.next = all.next + 1
    all.list[#all.list + 1] = entry
    Presets.Forget()
    return Presets.Find("own:" .. entry.n)
end

-- All parts as they are now, also those that are switched off. What is the default is not named, but for the colors of
-- bars: a look without those was saved before they were in looks.
local function current()
    local set = {}
    for _, rule in ipairs(Rules.LIST) do
        local value = Rules.Now(rule)
        if value ~= nil then
            set[rule.key] = Rules.Check(rule, value)
        end
    end
    -- "Lustre Fire (Tube)" is a texture and a 3D look in one. DaylightUI takes only the texture from a plugin.
    local texture = set["general:barTexture"]
    local light = ns.Media and ns.Media.LookOf(texture)
    if light then
        set["general:barTexture"], set.finish = ns.Media.Flat(texture), light.id
    end
    return set
end

function Presets.Save(id)
    if Places.Busy() then
        return nil
    elseif not id then
        local taken, n = {}, 1
        for _, look in ipairs(Presets.Own()) do
            taken[look.name] = true
        end
        while taken["My look " .. n] do
            n = n + 1
        end
        return put("My look " .. n, current())
    end
    local known = own().entries[id]
    if known then
        known.entry.set = current()
        Presets.Forget()
        if ns.Get("presets.used") == id then
            ns.Set("presets.left", {}) -- now all of it is as the look says
        end
        return Presets.Find(id)
    end
end

--- Keeps a look from elsewhere. set must be clean (Rules.Clean).
function Presets.Add(name, set)
    return put(cleanName(name), set)
end

--- Nothing, or only codes, leaves the old name.
function Presets.Rename(id, name)
    local known, clean = own().entries[id], cleanName(name)
    if known and clean ~= "" then
        known.entry.name = clean
        Presets.Forget()
    end
end

function Presets.Delete(id)
    local known = own().entries[id]
    if known then
        table.remove(db().list, known.at)
        Presets.Forget()
    end
end

-- The last reset that can still be taken back.
local function lastRemoved()
    local removed = db().removed
    return removed and removed[#removed]
end

function Presets.RemoveOwn()
    local all, keep, gone, entries = db(), {}, {}, {}
    for _, known in pairs(own().entries) do
        entries[known.at] = true
    end
    if next(entries) == nil then
        return
    end
    for i, entry in ipairs(all.list) do
        table.insert(entries[i] and gone or keep, entry) -- what is not in order is not shown, so it stays
    end
    local was = number(ns.Get("presets.removed")) or 0
    local n = math.max(was, number(all.resets) or 0) + 1
    all.list, all.removed, all.resets = keep, all.removed or {}, n
    table.insert(all.removed, { n = n, was = was, list = gone })
    if #all.removed > RESETS then
        table.remove(all.removed, 1)
    end
    Presets.Forget()
    ns.Set("presets.removed", n)
end

-- batch = one of db().removed. Looks that were saved since stay, behind those that come back.
local function bringBack(batch)
    local all, list = db(), {}
    for _, entries in ipairs({ batch.list, all.list }) do
        for _, entry in ipairs(entries) do
            list[#list + 1] = entry
        end
    end
    all.list = list
    for i, one in ipairs(all.removed or {}) do
        if one == batch then
            table.remove(all.removed, i)
            break
        end
    end
    Presets.Forget()
    API.RefreshOptions()
end

--- nil also when a look was used after the reset: Undo takes that back first.
function Presets.Removed()
    local last, before = lastRemoved(), ns.Get("presets.before")
    if not last then
        return nil
    elseif type(before) == "table" and type(before.steps) == "table" and before.steps[1] then
        if (number(before.resets) or 0) >= last.n then
            return nil
        end
    end
    return #last.list
end

function Presets.BringBack()
    local last = Presets.Removed() and lastRemoved()
    if last then
        bringBack(last)
    end
    return last ~= nil
end

-- DaylightUI's Undo puts only settings back. So a reset changes one of ours, and when its Undo puts that back, the
-- looks come back with it. Only then: another profile, or a reset of all of Lustre, changes that setting too.
me.On("SettingChanged", function(scope, path, value)
    local undo = ns.DUI.Options and ns.DUI.Options.Undo -- an internal: without it the page's own Undo is left
    if scope ~= "Lustre" or path ~= "presets.removed" or type(undo) ~= "table" or undo.busy ~= true then
        return
    end
    local removed = db().removed or {}
    for i = #removed, 1, -1 do
        if (number(removed[i].was) or 0) == (number(value) or 0) then
            bringBack(removed[i])
            return
        end
    end
end)

-- ---------------------------------------------------------------------------------------------
-- Using a look
-- ---------------------------------------------------------------------------------------------

local ERROR = "it stopped after an error in Lustre"

-- Why DaylightUI would not take a setting now, from its row.
local function whyNot(scope, path, row)
    if not row then
        return scope ~= "general" and not API.IsModuleEnabled(scope) and "that part of DaylightUI is off"
            or "this DaylightUI does not have it"
    elseif row.heldBy then
        return "another AddOn holds it"
    elseif row.disabled then
        local moves = path == "windowMotion" or path == "buttonGlow"
        return moves and API.GetSetting("general", "motion") == false and "animations are off in DaylightUI"
            or "it is grayed out in DaylightUI"
    end
    return "DaylightUI does not show it now"
end

local function offers(row, value)
    if value == nil or row.type ~= "dropdown" then
        return true
    end
    for _, choice in ipairs(row.choices or {}) do
        if choice.key == value then
            return true
        end
    end
    return false
end

-- nil when DaylightUI would take it, else why not.
local function refusal(scope, path, value)
    local usable, row = Places.Writable(scope, path)
    if usable ~= true then
        return whyNot(scope, path, row)
    elseif not offers(row, value) then
        return "it is not there now"
    end
end

-- Words for the page, each once: { words, why }.
local function newNotes()
    local list, seen = {}, {}
    return list,
        function(words, why)
            if not seen[words] then
                seen[words] = true
                list[#list + 1] = { words = words, why = why }
            end
        end
end

local function isOn(part)
    return ns.Get("presets.parts." .. part) == true
end
Presets.PartIsOn = isOn

local function theirStep(path, value, soft)
    return { place = {}, scope = "general", path = path, value = value, soft = soft }
end

-- What to write for a look: what Places.Apply takes, what is left out, and why.
local function plan(look)
    local o, left, keys = { first = {}, picks = {}, last = {} }, {}, {}
    local notes, note = newNotes()
    for _, part in ipairs(Rules.PARTS) do
        if not isOn(part.id) then
            left[#left + 1] = "part:" .. part.id
        end
    end
    local function skip(rule, why)
        left[#left + 1] = rule.key
        keys[rule.key] = true
        note(rule.words, why)
    end
    for _, rule in ipairs(Rules.LIST) do
        local value = look.set[rule.key]
        if not isOn(rule.part) then
            keys[rule.key] = true
        elseif Rules.Leaves(rule, look) then
            left[#left + 1] = rule.key
        elseif look.gone and look.gone[rule.key] then
            skip(rule, "this Lustre does not know it")
        elseif not Rules.Holds(rule, value) then
            local entry, wanted = Rules.Place(rule), Rules.Wanted(rule, value)
            if rule.fault and ns[rule.fault] then
                skip(rule, ERROR)
            elseif entry then
                local takes, row = Places.CanTake(entry, wanted)
                if takes then
                    o.picks[#o.picks + 1] = { place = entry, value = wanted }
                else
                    skip(rule, whyNot(entry.scope, entry.mode, row))
                end
            elseif rule.scope then
                local why = refusal(rule.scope, rule.path, wanted)
                if why then
                    skip(rule, why)
                else
                    -- The texture before the colors, the border style last: so it is drawn once, and right.
                    local list = rule.part == "texture" and o.first or o.last
                    list[#list + 1] = theirStep(rule.path, wanted)
                end
            else
                local at = Rules.Setting(rule)
                o.first[#o.first + 1] =
                    { place = {}, scope = "Lustre", path = at.key, key = at.key, value = wanted, absent = at.absent }
            end
        end
    end
    if isOn("borders") and not keys["general:shellStyle"] then
        if (look.set["general:shellStyle"] or "daylight") ~= "daylight" then
            for _, need in ipairs(NEEDS) do
                if
                    not need.fine(API.GetSetting("general", need.path))
                    and not refusal("general", need.path, need.value)
                then
                    table.insert(o.last, 1, theirStep(need.path, need.value))
                end
            end
        end
        if API.GetSetting("general", SWEEP) == true then
            -- After the accent: it is gray without a gradient accent, and then has no effect either.
            table.insert(o.last, 1, theirStep(SWEEP, false, true))
        end
    end
    return o, left, notes
end

-- A table of ours in the profile: a copy, and never nil.
local function saved(key)
    local value = ns.Get(key)
    return type(value) == "table" and value or {}
end

local function canStart()
    return Presets.ready and not InCombatLockdown() and not Places.Busy()
end

-- Presets.result: { undone = true after Undo, notes = what was not changed, stays = what the player changed since,
-- refused = why nothing was changed, back = whether all could be put back then }.
local function finish(result, done)
    Presets.result = result
    if done then
        done()
    end
    API.RefreshOptions()
end

function Presets.Use(look, done)
    if not canStart() then
        return false
    end
    Presets.result = nil
    local o, left, notes = plan(look)
    local places = {}
    for _, pick in ipairs(o.picks) do
        local key = "place:" .. pick.place.id
        places[pick.place.id] = look.set[key] and Rules.Check(Rules.Find(key), look.set[key]) or false
    end
    return Places.Apply(o, function(result, journal, why, back, was)
        if result == "refused" then
            finish({ refused = why, back = back }, done)
            return
        end
        if result == "changed" then
            local steps = {}
            for i, entry in ipairs(journal) do
                steps[i] = {
                    key = entry.key,
                    scope = not entry.key and entry.scope or nil,
                    path = not entry.key and entry.path or nil,
                    place = entry.place.id,
                    old = entry.old,
                    new = entry.new,
                }
            end
            ns.Set("presets.before", {
                name = look.name,
                used = ns.Get("presets.used"),
                left = saved("presets.left"),
                steps = steps,
                places = places,
                ours = was,
                resets = db().resets,
            })
        end
        ns.Set("presets.left", left)
        ns.Set("presets.used", look.id)
        finish({ notes = notes }, done)
    end)
end

-- ---------------------------------------------------------------------------------------------
-- The way back
-- ---------------------------------------------------------------------------------------------

local function simple(value)
    if type(value) == "table" then
        for i = 1, 3 do
            if type(value[i]) ~= "number" then
                return false
            end
        end
        return true
    end
    return value == nil or type(value) == "string" or type(value) == "number" or type(value) == "boolean"
end

-- The rule of a setting. A circle is saved by class, and the way back may be from another character with this profile.
local function ruleFor(step)
    if step.key == nil then
        return Rules.Find(tostring(step.scope) .. ":" .. tostring(step.path))
    elseif type(step.key) ~= "string" then
        return nil
    end
    local class, what = string.match(step.key, "^circles%.(%a+)%.(%a+)$")
    for _, one in ipairs(class and ns.PortraitLooks.CLASSES or {}) do
        if one == class then
            return what == "design" and Rules.Find("circle")
                or what == "gradient" and Rules.Find("circleGradient")
                or nil
        end
    end
    local rule = Rules.Find(step.key)
    return rule and not (rule.scope or rule.place or rule.saved) and rule or nil
end

-- True for one of the other settings that color a place (more in GradientPlaces.lua).
local function isMore(place, path)
    for _, paths in pairs(place.more or {}) do
        for _, one in ipairs(paths) do
            if one == path then
                return true
            end
        end
    end
    return false
end

-- True for a setting a place itself has.
local function partOf(place, path)
    if path == place.mode or path == place.one or isMore(place, path) then
        return true
    end
    for _, base in ipairs(place.stops or {}) do
        if type(path) == "string" and string.sub(path, 1, #base + 1) == base .. "." then
            return true
        end
    end
    return false
end

-- The saved way back, or nil. It may come from a DaylightUI profile of somebody else, so what is not in order is left
-- out: a step can only be for a setting a look can change.
local function wayBack()
    local before = saved("presets.before")
    if type(before.steps) ~= "table" or not before.steps[1] then
        return nil
    end
    local out = {
        name = cleanName(before.name),
        used = type(before.used) == "string" and before.used or "",
        left = type(before.left) == "table" and before.left or {},
        steps = {},
        places = {},
        ours = {},
    }
    local was = type(before.places) == "table" and before.places or {}
    for _, step in ipairs(before.steps) do
        local good = type(step) == "table" and simple(step.old) and simple(step.new)
        if good and step.place ~= nil then
            local rule = Rules.Find("place:" .. tostring(step.place))
            local entry = rule and Rules.Place(rule)
            good = entry ~= nil and step.scope == entry.scope and partOf(entry, step.path)
            if good and out.places[step.place] == nil then
                out.places[step.place] = was[step.place] and Rules.Check(rule, was[step.place]) or false
            end
        elseif good then
            good = ruleFor(step) ~= nil or step.scope == "general" and EXTRA[step.path] ~= nil
        end
        if good then
            out.steps[#out.steps + 1] = step
        end
    end
    for key, old in pairs(type(before.ours) == "table" and before.ours or {}) do
        if type(key) == "string" and type(old) == "table" then
            local list = type(old.before) == "table" and old.before or nil
            for _, entry in ipairs(list or {}) do
                if type(entry) ~= "table" or type(entry.path) ~= "string" or not simple(entry.value) then
                    list = nil
                    break
                end
            end
            out.ours[key] = { before = list or false, invert = old.invert == true }
        end
    end
    return out.steps[1] and out or nil
end

function Presets.CanUndo()
    local before = Presets.ready and wayBack()
    return before and (before.name ~= "" and before.name or "the last look") or nil
end

local function near(a, b)
    if type(a) == "table" and type(b) == "table" then
        return near(a[1], b[1]) and near(a[2], b[2]) and near(a[3], b[3])
    elseif type(a) == "number" and type(b) == "number" then
        return math.abs(a - b) <= 0.002
    end
    return a == b
end

local function keyOf(place)
    return place.scope .. ":" .. place.mode -- as in GradientPlaces.lua
end

-- What to write to go back: what Places.Apply takes, what the player changed since, and what cannot go back now, as
-- notes and as steps that are kept for another try.
local function planBack(before)
    local o, wait = { first = {}, restore = {} }, { steps = {}, places = {}, ours = {} }
    local stays, stay = newNotes()
    local notes, note = newNotes()
    -- A gradient is one thing: all of it goes back, or none. Whether it is as the look left it can only be told while
    -- its module is on.
    local goes = {}
    for _, rule in ipairs(Rules.LIST) do
        local id, entry = rule.place, Rules.Place(rule)
        local value = id and before.places[id]
        if entry and value ~= nil then
            local key = keyOf(entry)
            local takes, row = Places.CanTake(entry, nil)
            if not takes then
                note(rule.words, whyNot(entry.scope, entry.mode, row))
                wait.places[id], wait.ours[key] = value, before.ours[key]
                goes[id] = "later"
            elseif not Rules.Holds(rule, value or nil) then
                stay(rule.words)
            else
                o.restore[key] = before.ours[key]
                goes[id] = entry
            end
        end
    end
    local function back(step, rule)
        local words = rule and rule.words or EXTRA[step.path]
        local absent, now
        if step.key then
            absent = rule.absent or ns.Default(step.key)
            now = ns.Get(step.key)
        else
            now = API.GetSetting(step.scope, step.path)
        end
        if now == nil then
            now = absent
        end
        if not near(now, step.new) then
            stay(words)
            o.keepsFinish = o.keepsFinish or step.key == "finish"
        elseif step.key then
            local old = Rules.Check(rule, step.old)
            -- A way back holds the circle itself, never the word for the class. A color may well be "class".
            if old == nil or old == "class" and rule.key == "circle" then
                old = absent
            end
            o.first[#o.first + 1] =
                { place = {}, scope = "Lustre", path = step.key, key = step.key, value = old, absent = absent }
        else
            local value, light = step.old, nil
            if step.path == "barTexture" and ns.Media then
                -- A texture with a 3D look in its name: DaylightUI takes only the texture from us.
                light, value = ns.Media.LookOf(value), ns.Media.Flat(value)
            end
            local why = refusal(step.scope, step.path, nil)
            if why and step.path ~= SWEEP then
                note(words, why)
                table.insert(wait.steps, 1, step)
                return
            elseif refusal(step.scope, step.path, value) then
                value = nil -- a choice that is gone since
            end
            o.first[#o.first + 1] = theirStep(step.path, value, step.path == SWEEP)
            if light then
                o.light = light.id
            end
        end
    end
    for i = #before.steps, 1, -1 do
        local step = before.steps[i]
        local place = step.place and goes[step.place]
        if not step.place then
            back(step, ruleFor(step))
        elseif place == "later" then
            table.insert(wait.steps, 1, step)
        elseif place then
            local old = step.old
            if step.path == place.mode and not (Places.CanTake(place, { mode = old })) then
                old = nil -- an accent of an AddOn that is gone
            end
            o.first[#o.first + 1] =
                { place = place, scope = step.scope, path = step.path, value = old, soft = isMore(place, step.path) }
        end
    end
    if o.light and not o.keepsFinish then
        o.first[#o.first + 1] = {
            place = {},
            scope = "Lustre",
            path = "finish",
            key = "finish",
            value = o.light,
            absent = ns.Default("finish"),
        }
    end
    return o, wait, stays, notes
end

function Presets.Undo(done)
    local before = canStart() and wayBack()
    if not before then
        return false
    end
    Presets.result = nil
    local o, wait, stays, notes = planBack(before)
    return Places.Apply(o, function(result, _, why, back)
        if result == "refused" then
            finish({ undone = true, refused = why, back = back }, done)
            return
        end
        if wait.steps[1] then
            wait.name, wait.used, wait.left = before.name, before.used, before.left
            wait.resets = saved("presets.before").resets
            ns.Set("presets.before", wait)
        else
            ns.Set("presets.before", {})
        end
        ns.Set("presets.left", before.left)
        ns.Set("presets.used", before.used)
        finish({ undone = true, notes = notes, stays = stays }, done)
    end)
end

-- ---------------------------------------------------------------------------------------------
-- What is in use
-- ---------------------------------------------------------------------------------------------

function Presets.State()
    if Places.Busy() then
        return { busy = true }
    end
    local used = ns.Get("presets.used")
    local look = type(used) == "string" and used ~= "" and Presets.Find(used)
    if not look then
        return {}
    end
    local left = {}
    for _, key in pairs(saved("presets.left")) do
        if type(key) == "string" then
            left[key] = true
        end
    end
    for _, rule in ipairs(Rules.LIST) do
        local skipped = left[rule.key] or left["part:" .. rule.part] or Rules.Leaves(rule, look)
        if not skipped and not Rules.Holds(rule, look.set[rule.key]) then
            return { look = look, changed = true }
        end
    end
    return { look = look, changed = false }
end
