-- Whole looks: using one, the way back, and the player's own (docs/plan/presets.md). Rules.lua says what a look may
-- hold, GradientPlaces.lua writes it (Places.Apply), Page.lua has the buttons. It writes DaylightUI's settings, so call
-- Use and Undo from a click only.
--
-- A look: { id, name, line, set = { key = value, as Rules.lua checks }, own = true for one of the player's, gone = the
-- keys this Lustre does not know }.
--
--   Presets.All(), Presets.Find(id)   ours, then the player's
--   Presets.Use(look, done, full)     done() runs when it is over. False when it cannot start now. full = with its
--                                     layout: Layout.lua writes that after the look
--   Presets.LayoutWhy(look)           why its layout cannot be used now: "none", "screen", "unlock", or nil
--   Presets.Undo(done)                the same. One step, look and layout together; it works after a reload too
--   Presets.Halfway()                 whether a layout was not written to its end: only Undo helps then
--   Presets.CanUndo()                 the name of the look it would take back, or nil
--   Presets.State()                   { busy, waits } or { look, changed, lookOnly }: the look in use, whether it
--                                     is no longer so, and whether its layout was not used. waits = "fight" or
--                                     "unlock": the positions follow after it
--   Presets.result                    what the last click came to, for the page's line: see finish and Undo
--   Presets.Save(o)                   the look as it is now. o = { name, id = the one it goes over, full = with the
--                                     layout }, or just an id: that one keeps its kind. Its look, or nil and why:
--                                     "busy", "full" (too many), "big", "spots" (could not be read). Third, for the
--                                     page: { stayed = true when parts of the look it went over stayed, because they
--                                     could not be read now, lost = true when a 3D look was only in the name of a
--                                     frame's texture and is not in the look }
--   Presets.Add(name, set, o)         one from a text. o = { layout, full }
--   Presets.Rename(id, name)          false when another of the player's has that name
--   Presets.Suggest(), Presets.FreeName(name), Presets.ByName(name)
--   Presets.Delete(id), Presets.IsFull()
--   Presets.RemoveOwn()               all of the player's own looks go, for "Reset page"
--   Presets.Removed()                 how many of them Undo brings back before it takes a look back, or nil
--   Presets.BringBack()               brings those back. The name, when it was a single one that was deleted
--
-- One of the player's has more: layout (LayoutRules.lua; without it the look is all there is), sent = true for one that
-- came as a text, lacks = true for a Full preset that was sent without its layout.
--
-- Saved in DaylightUI's profile: presets.parts.<part>, presets.readyBars, presets.used (an id), presets.left (what that
-- look did not set: keys, "part:<id>" for a part that was off, "layout" when only the look was used, and "ours:",
-- "sizes:" or "spots:" with a key of the layout), presets.before (the way back; its layout = { old, new, pending =
-- true until all was written }) and presets.removed (the number of the last reset or delete). The player's own
-- looks are in
-- LustrePresetsDB, for every character and profile, and so are those that were removed: removed = { { n = its number,
-- was = presets.removed before it, list, at = where the one stood that was deleted }, ... }, and resets = the highest
-- such number there ever was.
local _, ns = ...
if not ns.me or not ns.PresetRules or not ns.Layout then
    return
end

local API, me, Places, Rules = ns.API, ns.me, ns.Places, ns.PresetRules
local Presets = { MOST = 30, NAME_LETTERS = 30 }
local Layout, LayoutRules = ns.Layout, ns.LayoutRules
local RESETS, DELETES = 3, 10 -- so many can be taken back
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

local function ownLine(full, entry)
    if full and entry.from == "text" then
        return "A Full preset from somebody else: a look, and where the frames stand and how large they are."
    elseif full then
        return "A Full preset of your own: the look, and where your frames stand and how large they are."
    elseif entry.full == true then
        return "A Full preset that was sent without its layout. Only its look is here."
    end
    return "A look of your own."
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
    local layout = LayoutRules.Clean(entry.layout)
    local name = cleanName(entry.name)
    return {
        id = "own:" .. n,
        name = name ~= "" and name or "My look " .. n,
        line = ownLine(layout ~= nil, entry),
        set = set,
        gone = gone,
        own = true,
        layout = layout,
        sent = entry.from == "text",
        lacks = entry.full == true and not layout,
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

-- more = { layout, from, full } of the entry. Nothing is kept that could not be shown again.
local function put(name, set, more)
    if Presets.IsFull() then
        return nil, "full"
    end
    local all = db()
    local entry = { n = all.next, name = name, set = set }
    for key, value in pairs(more or {}) do
        entry[key] = value
    end
    if not ns.PresetText.Plain(entry) then
        return nil, "big"
    end
    all.next = all.next + 1
    all.list[#all.list + 1] = entry
    Presets.Forget()
    return Presets.Find("own:" .. entry.n)
end

--- The player's look with that name. Large and small letters are the same.
function Presets.ByName(name)
    local wanted = string.lower(cleanName(name))
    for _, look in ipairs(Presets.Own()) do
        if string.lower(look.name) == wanted then
            return look
        end
    end
end

local function numbered(base, n)
    while Presets.ByName(base .. " " .. n) do
        n = n + 1
    end
    return base .. " " .. n
end

--- "My look 1", or the next that is free.
function Presets.Suggest()
    return numbered("My look", 1)
end

--- That name, or with a number behind it when the player has it already.
function Presets.FreeName(name)
    name = cleanName(name)
    if name == "" then
        return Presets.Suggest()
    elseif not Presets.ByName(name) then
        return name
    end
    return numbered(ns.InfoBar.CleanText(name, Presets.NAME_LETTERS - 4), 2)
end

local SAME = "same" -- finishFor.<kind>: as all bars

-- The 3D look a kind of bar gets from those settings. of(key) = the value of one of them.
local function litAs(kind, of)
    local id = of("finishFor." .. kind)
    return (id == nil or id == SAME) and (of("finish") or "none") or id
end

-- "Lustre Fire (Tube)" is a texture and a 3D look in one. DaylightUI takes only the texture from a plugin, so a look
-- has the two apart. But we have 3D looks for kinds of bars, not for frames: the one in the name of a frame's texture
-- goes to its kind only from the player's own frame and the party, and only while that kind has none of its own. True
-- when one could not be kept.
local function splitNames(set)
    if not ns.Media then
        return false
    end
    local texture = set["general:barTexture"]
    local light = ns.Media.LookOf(texture)
    if light then
        set["general:barTexture"], set.finish = ns.Media.Flat(texture), light.id
    end
    local lights = {}
    for _, rule in ipairs(Rules.SINGLE) do
        light = ns.Media.LookOf(set[rule.key])
        set[rule.key] = ns.Media.Flat(set[rule.key])
        if light then
            lights[#lights + 1] = { kind = rule.bar, id = light.id }
            if rule.light and (set[rule.light] or SAME) == SAME then
                set[rule.light] = light.id
            end
        end
    end
    local lost = false
    for _, one in ipairs(lights) do
        lost = lost or litAs(one.kind, function(key)
            return set[key]
        end) ~= one.id
    end
    return lost
end

-- All parts as they are now, also those that are switched off. What is the default is not named, but for the colors of
-- bars: a look without those was saved before they were in looks. What cannot be read now stays as it was in old, the
-- look this one goes over. Also gives the keys that stayed, and whether a 3D look could not be kept.
local function current(old)
    local set, stayed = {}, {}
    for _, rule in ipairs(Rules.LIST) do
        if Rules.Hidden(rule) then
            if old and old[rule.key] ~= nil then
                set[rule.key] = Rules.Check(rule, old[rule.key])
                stayed[#stayed + 1] = rule.key
            end
        else
            local value = Rules.Now(rule)
            if value ~= nil then
                set[rule.key] = Rules.Check(rule, value)
            end
        end
    end
    return set, stayed, splitNames(set)
end

-- Whether the textures and 3D looks are as a look has them, whichever way they were picked: "Lustre Fire (Tube)" is
-- the same as Lustre Fire with the 3D look Tube. rule = the one that is not as the look says by itself.
local function sameTexture(rule, look)
    if rule.part ~= "texture" then
        return false
    end
    local set = {}
    for _, one in ipairs(Rules.LIST) do
        if one.part == "texture" then
            set[one.key] = Rules.Now(one)
        end
    end
    splitNames(set)
    return Rules.Same(rule, set[rule.key], look.set[rule.key])
end

local working = false -- a look or its layout is being written, or waits for the end of a fight

function Presets.Save(o)
    if type(o) ~= "table" then
        o = { id = o }
    end
    if working or Places.Busy() then
        return nil, "busy"
    end
    local known = o.id and own().entries[o.id]
    if o.id and not known then
        return nil
    end
    local full = o.full
    if full == nil and known then
        full = Presets.Find(o.id).layout ~= nil
    end
    local couldMove = full and Layout.CanMove()
    local set, stayed, lost = current(known and Presets.Find(o.id).set)
    local layout = full and Layout.Now() or nil
    local told = { stayed = stayed[1] ~= nil, lost = lost }
    if couldMove and not Layout.CanMove() then
        return nil, "spots" -- it failed while they were read: a Full preset without them would be half of one
    end
    if not known then
        local look, why = put(Presets.FreeName(o.name or Presets.Suggest()), set, { layout = layout })
        return look, why, told
    end
    local entry = { n = known.entry.n, name = known.entry.name, set = set, layout = layout }
    if o.name and cleanName(o.name) ~= "" then
        entry.name = cleanName(o.name)
    end
    if not ns.PresetText.Plain(entry) then
        return nil, "big"
    end
    db().list[known.at] = entry
    Presets.Forget()
    if ns.Get("presets.used") == o.id then
        ns.Set("presets.left", stayed) -- now all else is as the look says
    end
    return Presets.Find(o.id), nil, told
end

--- Keeps a look from elsewhere. set and o.layout must be clean (Rules.Clean, LayoutRules.Clean).
function Presets.Add(name, set, o)
    o = o or {}
    return put(Presets.FreeName(name), set, { layout = o.layout, full = o.full == true or nil, from = "text" })
end

--- Nothing, or only codes, leaves the old name.
function Presets.Rename(id, name)
    local known, clean = own().entries[id], cleanName(name)
    if known and clean ~= "" then
        local other = Presets.ByName(clean)
        if other and other.id ~= id then
            return false
        end
        known.entry.name = clean
        Presets.Forget()
    end
    return true
end

-- Keeps looks that were removed, so that Undo can bring them back.
local function removed(batch)
    local all = db()
    local was = number(ns.Get("presets.removed")) or 0
    batch.n, batch.was = math.max(was, number(all.resets) or 0) + 1, was
    all.removed, all.resets = all.removed or {}, batch.n
    table.insert(all.removed, batch)
    local left = batch.at and DELETES or RESETS
    for i = #all.removed, 1, -1 do
        if (all.removed[i].at ~= nil) == (batch.at ~= nil) then
            left = left - 1
            if left < 0 then
                table.remove(all.removed, i)
            end
        end
    end
    Presets.Forget()
    ns.Set("presets.removed", batch.n)
end

function Presets.Delete(id)
    local known = own().entries[id]
    if known then
        local entry = table.remove(db().list, known.at)
        removed({ list = { entry }, at = known.at })
    end
end

-- The last reset or delete that can still be taken back.
local function lastRemoved()
    local all = db().removed
    return all and all[#all]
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
    all.list = keep
    removed({ list = gone })
end

-- batch = one of db().removed. Looks that were saved since stay, behind those that come back.
local function bringBack(batch)
    local all = db()
    local first = number(batch.at) or 1
    for i, entry in ipairs(batch.list) do
        if type(entry) == "table" and Presets.ByName(entry.name) then
            entry.name = Presets.FreeName(entry.name) -- another one got that name since
        end
        table.insert(all.list, math.min(first + i - 1, #all.list + 1), entry)
    end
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
    elseif type(before) == "table" and (type(before.layout) == "table" or (before.steps or {})[1]) then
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
    return last ~= nil, last and last.at and last.list[1] and cleanName(last.list[1].name) or nil
end

-- DaylightUI's Undo puts only settings back. So a reset changes one of ours, and when its Undo puts that back, the
-- looks come back with it. Only then: another profile, or a reset of all of Lustre, changes that setting too.
me.On("SettingChanged", function(scope, path, value)
    local undo = ns.DUI.Options and ns.DUI.Options.Undo -- an internal: without it the page's own Undo is left
    if scope ~= "Lustre" or path ~= "presets.removed" or type(undo) ~= "table" or undo.busy ~= true then
        return
    end
    local all = db().removed or {}
    for i = #all, 1, -1 do
        if not all[i].at and (number(all[i].was) or 0) == (number(value) or 0) then
            bringBack(all[i])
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

local function theirStep(path, value, soft, scope)
    return { place = {}, scope = scope or "general", path = path, value = value, soft = soft }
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
                    list[#list + 1] = theirStep(rule.path, wanted, nil, rule.scope)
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

--- DaylightUI's settings for its borders as they are once that look is in use, for the example: borderPx, heavyBorder,
--- gradientBorder, borderColor, and the accent it was called with. What plan() above writes, without writing.
function Presets.General(look, accent)
    local function now(path, other)
        local value = API.GetSetting("general", path)
        return type(value) == type(other) and value or other
    end
    local out = { accent = accent }
    out.borderPx, out.heavyBorder = now("borderPx", 8), API.GetSetting("general", "heavyBorder") ~= false
    out.gradientBorder, out.borderColor = now(SWEEP, false), now("borderColor", "shell")
    if isOn("borders") then
        out.gradientBorder = false
        out.borderColor = look.set["general:borderColor"] or Rules.Normal(Rules.Find("general:borderColor"))
        if (look.set["general:shellStyle"] or "daylight") ~= "daylight" then
            for _, need in ipairs(NEEDS) do
                if not need.fine(out[need.path]) then
                    out[need.path] = need.value
                end
            end
        end
    end
    return out
end

-- A table of ours in the profile: a copy, and never nil.
local function saved(key)
    local value = ns.Get(key)
    return type(value) == "table" and value or {}
end

local function canStart()
    return Presets.ready and not working and not InCombatLockdown() and not Places.Busy()
end

-- Presets.result: { undone = true after Undo, notes = what was not changed, stays = what the player changed since,
-- refused = why nothing was changed, back = whether all could be put back then, stopped = another profile came in
-- between, halfway = an error stopped it and not all could be put back, layout = true when the layout was written
-- too, lost = true when a 3D look in the name of a frame's texture could not come back }.
local function finish(result, done)
    working = false
    Presets.result = result
    if done then
        done()
    end
    API.RefreshOptions()
end

-- fn, run as the next part of a use or an Undo. After an error in it the page must not wait for it for ever.
local function safely(done, fn)
    return function(...)
        if not ns.Try(fn, ...) then
            finish({ halfway = true }, done)
        end
    end
end

function Presets.LayoutWhy(look)
    if not look.layout then
        return "none"
    elseif not Layout.SameScreen(look.layout) then
        return "screen"
    elseif API.IsUnlocked() then
        return "unlock"
    end
end

local wayBack, writeLayout -- further down
local KINDS = { "ours", "sizes", "spots" }

local function sameIn(kind, a, b)
    if a == nil or b == nil then
        return a == b
    elseif kind == "spots" then
        return LayoutRules.SameSpot(a, b)
    end
    return LayoutRules.Equal(a, b)
end

-- Whether the player changed something after a layout that was not written to its end: it is as neither of the two.
-- Our own bars and Day and Night change by themselves when only half of theirs is written, so there nobody can tell.
local function changedSince(kind, key, is, old, new)
    if is == nil or sameIn(kind, is, old) or sameIn(kind, is, new) then
        return false
    elseif kind == "spots" then
        return not LayoutRules.MINE[key]
    end
    return string.find(key, "^infoBar%.") == nil
end

-- What the layout is now, for the way back. half = the way back of a layout that was not written to its end: what it
-- kept counts more than what is there now, which may be half of the one and half of the other. But what the player
-- arranged since is theirs, and counts most.
local function oldLayout(layout, half)
    local old = Layout.Read(layout)
    local now = half and Layout.Read(half.old)
    for _, kind in ipairs(half and KINDS or {}) do
        for key, value in pairs(half.old[kind]) do
            local is = now[kind][key]
            old[kind][key] = value
            if changedSince(kind, key, is, value, half.new[kind][key]) then
                old[kind][key] = is
            end
        end
    end
    return old
end

function Presets.Use(look, done, full)
    local layout = full and look.layout or nil
    if not canStart() or layout and Presets.LayoutWhy(look) then
        return false
    end
    Presets.result = nil
    local o, left, notes = plan(look)
    local places = {}
    for _, pick in ipairs(o.picks) do
        local key = "place:" .. pick.place.id
        places[pick.place.id] = look.set[key] and Rules.Check(Rules.Find(key), look.set[key]) or false
    end
    if look.layout and not layout then
        left[#left + 1] = "layout"
    end
    local profile = Layout.Profile()
    local earlier = {
        before = ns.InfoBar.Copy(saved("presets.before")),
        left = ns.InfoBar.Copy(saved("presets.left")),
        used = ns.Get("presets.used"),
    }
    local half = (wayBack() or {}).layout
    half = half and half.pending and half or nil
    working = true
    local started = Places.Apply(
        o,
        safely(done, function(result, journal, why, back, was)
            if Layout.Profile() ~= profile then
                finish({ stopped = true }, done)
                return
            elseif result == "refused" then
                finish({ refused = why, back = back }, done)
                return
            end
            if result == "changed" or layout then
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
                local before = {
                    name = look.name,
                    used = earlier.used,
                    left = earlier.left,
                    steps = steps,
                    places = places,
                    ours = was,
                    resets = db().resets,
                }
                if layout then
                    -- Saved before the first write: after a reload in the middle Undo still knows the way.
                    before.layout = { old = oldLayout(layout, half), new = ns.InfoBar.Copy(layout), pending = true }
                else
                    before.layout = half
                end
                ns.Set("presets.before", before)
            end
            ns.Set("presets.left", left)
            ns.Set("presets.used", look.id)
            if layout then
                writeLayout(layout, { left = left, notes = notes, earlier = earlier, done = done, half = half })
            else
                finish({ notes = notes }, done)
            end
        end)
    )
    if not started then
        working = false
    end
    return started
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
function wayBack()
    local before = saved("presets.before")
    local steps = type(before.steps) == "table" and before.steps or {}
    local layout = type(before.layout) == "table" and before.layout or nil
    if not steps[1] and not layout then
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
    for _, step in ipairs(steps) do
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
    local old = layout and LayoutRules.Clean(layout.old)
    if old then
        local empty = { ours = {}, sizes = {}, spots = {} }
        out.layout = { old = old, new = LayoutRules.Clean(layout.new) or empty, pending = layout.pending == true }
    end
    return (out.steps[1] or out.layout) and out or nil
end

--- True when a layout was not written to its end: a reload or an error came in between. Undo puts all of it back.
function Presets.Halfway()
    local before = not working and wayBack()
    return before and before.layout ~= nil and before.layout.pending or false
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
    -- stays: our settings the player changed since; lights, named: the 3D looks that were in the name of the texture
    -- of all bars, and of single frames.
    local o = { first = {}, restore = {}, stays = {}, lights = {}, named = {} }
    local wait = { steps = {}, places = {}, ours = {} }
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
        local why = not step.key and refusal(step.scope, step.path, nil) or nil
        if why and now == nil then
            -- Its module is off: nobody can tell what it is now, so it waits. (As the places above.)
            note(words, why)
            table.insert(wait.steps, 1, step)
            return
        elseif now == nil then
            now = absent
        end
        if not near(now, step.new) then
            stay(words)
            o.stays[step.key or ""] = true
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
            if rule and rule.part == "texture" and ns.Media then
                -- A texture with a 3D look in its name: DaylightUI takes only the texture from us.
                light, value = ns.Media.LookOf(value), ns.Media.Flat(value)
            end
            if why and step.path ~= SWEEP then
                note(words, why)
                table.insert(wait.steps, 1, step)
                return
            elseif refusal(step.scope, step.path, value) then
                value = nil -- a choice that is gone since
            end
            o.first[#o.first + 1] = theirStep(step.path, value, step.path == SWEEP, step.scope)
            if light and rule.bar then
                o.named[#o.named + 1] = { rule = rule, id = light.id }
            elseif light then
                o.lights.finish = light.id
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
    -- One of our settings as it is after all of this.
    local function of(key)
        for i = #o.first, 1, -1 do
            if o.first[i].key == key then
                return o.first[i].value
            end
        end
        return ns.Get(key)
    end
    -- As in splitNames: what the player picked for a kind of bar is never written over.
    for _, one in ipairs(o.named) do
        local key = one.rule.light
        if key and not o.lights[key] and (of(key) or SAME) == SAME then
            o.lights[key] = one.id
        end
    end
    for _, rule in ipairs(Rules.LIST) do
        local key = rule.key
        if o.lights[key] and not o.stays[key] then
            o.first[#o.first + 1] = {
                place = {},
                scope = "Lustre",
                path = key,
                key = key,
                value = o.lights[key],
                absent = ns.Default(key),
            }
        end
    end
    local lost = false
    for _, one in ipairs(o.named) do
        lost = lost or litAs(one.rule.bar, of) ~= one.id
    end
    return o, wait, stays, notes, lost
end

local function emptyLayout()
    return { ours = {}, sizes = {}, spots = {} }
end

local function isEmpty(layout)
    return next(layout.ours) == nil and next(layout.sizes) == nil and next(layout.spots) == nil
end

-- Calls fn when Places can take it: the Color page may be at work.
local function whenIdle(fn)
    if Places.Busy() then
        C_Timer.After(0.1, function()
            whenIdle(fn)
        end)
    else
        fn()
    end
end

-- An error stopped the layout halfway. All goes back to how it was before the click, the look too. What cannot go back
-- stays in presets.before, and Undo tries it again.
local function rollBack(old, use)
    Layout.Write(
        old,
        safely(use.done, function(result)
            if result.why == "profile" then
                finish({ stopped = true }, use.done)
                return
            elseif result.why or result.failed then
                finish({ halfway = true }, use.done)
                return
            end
            local function over(back)
                if not back then
                    finish({ halfway = true }, use.done) -- the look is still the other one: its way back has to stay
                    return
                end
                ns.Set("presets.before", use.earlier.before)
                ns.Set("presets.left", use.earlier.left)
                ns.Set("presets.used", use.earlier.used)
                finish({ refused = ERROR, back = true }, use.done)
            end
            local before = wayBack()
            if not before or not before.steps[1] then
                over(true)
                return
            end
            whenIdle(safely(use.done, function()
                local started = Places.Apply(
                    (planBack(before)),
                    safely(use.done, function(look)
                        over(look ~= "refused")
                    end)
                )
                if not started then
                    over(false)
                end
            end))
        end),
        true
    )
end

-- The second half of using a Full preset. use = { left, notes, earlier, done, half }.
function writeLayout(layout, use)
    local old = (wayBack() or {}).layout
    old = old and old.old or emptyLayout()
    Layout.Write(
        layout,
        safely(use.done, function(result)
            if result.why == "profile" then
                finish({ stopped = true }, use.done) -- the way back is in the other profile, and stays there
                return
            elseif result.why then
                rollBack(old, use)
                return
            end
            for _, note in ipairs(result.notes) do
                use.notes[#use.notes + 1] = note
            end
            -- Read again: DaylightUI may have rounded a value, and what was not written is no change of ours.
            local new = Layout.Read(old)
            local listsChanged = false
            for key, value in pairs(old.ours) do
                listsChanged = listsChanged or LayoutRules.IsList(key) and value ~= new.ours[key]
            end
            for _, kind in ipairs(KINDS) do
                for key in pairs(result.left[kind]) do
                    use.left[#use.left + 1] = kind .. ":" .. key
                    old[kind][key] = nil
                end
                for key, value in pairs(old[kind]) do
                    -- The lists of the Info Bar stay together: Undo has to see an item that went to another one since.
                    local keep = kind == "spots" or listsChanged and LayoutRules.IsList(key)
                    if not keep and sameIn(kind, value, new[kind][key]) then
                        old[kind][key] = nil
                    end
                end
                for key in pairs(new[kind]) do
                    if old[kind][key] == nil then
                        new[kind][key] = nil
                    end
                end
            end
            local before = ns.InfoBar.Copy(saved("presets.before"))
            before.layout = (result.wrote or use.half) and not isEmpty(old) and { old = old, new = new } or nil
            if before.layout or (before.steps or {})[1] then
                ns.Set("presets.before", before)
            else
                ns.Set("presets.before", use.earlier.before) -- nothing changed: the earlier way back counts still
            end
            ns.Set("presets.left", use.left)
            finish({ notes = use.notes, layout = true }, use.done)
        end)
    )
end

-- What of a layout goes back: what to write, what waits for another try, and what the player changed since.
local function planLayoutBack(layout, stay)
    local now = Layout.Read(layout.old)
    local want, wait = emptyLayout(), { old = emptyLayout(), new = emptyLayout() }
    -- The items of the Info Bar are one thing: half of them put back could take one off the bar.
    local itemsMoved = false
    for key, old in pairs(layout.old.ours) do
        if LayoutRules.IsList(key) and now.ours[key] ~= old and now.ours[key] ~= layout.new.ours[key] then
            itemsMoved = not layout.pending
        end
    end
    for _, kind in ipairs(KINDS) do
        for key, old in pairs(layout.old[kind]) do
            local is, new = now[kind][key], layout.new[kind][key]
            if is == nil then
                wait.old[kind][key], wait.new[kind][key] = old, new
            elseif not sameIn(kind, is, old) then
                local moved = not layout.pending and not sameIn(kind, is, new)
                if moved or itemsMoved and LayoutRules.IsList(key) then
                    stay(Layout.Words(kind, key))
                else
                    want[kind][key] = old
                end
            end
        end
    end
    return want, wait
end

function Presets.Undo(done)
    local before = canStart() and wayBack()
    if not before or before.layout and API.IsUnlocked() then
        return false
    end
    Presets.result = nil
    local o, wait, stays, notes, lost = planBack(before)
    local profile = Layout.Profile()
    wait.name, wait.used, wait.left = before.name, before.used, before.left
    wait.resets = saved("presets.before").resets
    local function over()
        ns.Set("presets.before", (wait.steps[1] or wait.layout) and wait or {})
        ns.Set("presets.left", before.left)
        ns.Set("presets.used", before.used)
        finish({ undone = true, notes = notes, stays = stays, lost = lost, layout = before.layout ~= nil }, done)
    end
    working = true
    local started = Places.Apply(
        o,
        safely(done, function(result, _, why, back)
            if Layout.Profile() ~= profile then
                finish({ stopped = true }, done)
                return
            elseif result == "refused" then
                finish({ undone = true, refused = why, back = back }, done)
                return
            elseif not before.layout then
                over()
                return
            end
            local seen = {}
            for _, one in ipairs(stays) do
                seen[one.words] = true
            end
            local want, later = planLayoutBack(before.layout, function(words)
                if not seen[words] then
                    seen[words] = true
                    stays[#stays + 1] = { words = words }
                end
            end)
            -- The look is back. The layout is still to come: a reload from here on must not lose it.
            -- What the player changed since is not in there, so a second try leaves it too.
            local rest = emptyLayout()
            for _, kind in ipairs(KINDS) do
                for _, from in ipairs({ later.old, want }) do
                    for key, value in pairs(from[kind]) do
                        rest[kind][key] = value
                    end
                end
            end
            wait.layout = not isEmpty(rest) and { old = rest, new = before.layout.new, pending = true } or nil
            ns.Set("presets.before", ns.InfoBar.Copy(wait))
            local couldMove = Layout.CanMove()
            Layout.Write(
                want,
                safely(done, function(answer)
                    if answer.why == "profile" then
                        finish({ stopped = true }, done)
                        return
                    elseif answer.why then
                        finish({ undone = true, halfway = true }, done) -- all of it waits for another try
                        return
                    end
                    local now = Layout.Read(want)
                    for _, kind in ipairs(KINDS) do
                        for key in pairs(answer.left[kind]) do
                            -- As it is now: when the player changes it before the next try, that stays.
                            later.old[kind][key] = want[kind][key]
                            later.new[kind][key] = now[kind][key]
                            if now[kind][key] == nil then
                                later.new[kind][key] = before.layout.new[kind][key]
                            end
                        end
                    end
                    for _, note in ipairs(answer.notes) do
                        notes[#notes + 1] = note
                    end
                    if next(later.old.sizes) ~= nil and not next(answer.left.sizes) then
                        notes[#notes + 1] = { words = "Some sizes", why = "that part of DaylightUI is off" }
                    end
                    if next(later.old.spots) ~= nil and not couldMove then
                        notes[#notes + 1] =
                            { words = "Positions", why = "this version of DaylightUI does not let Lustre move frames" }
                    end
                    wait.layout = not isEmpty(later.old) and later or nil
                    over()
                end),
                true
            )
        end)
    )
    if not started then
        working = false
    end
    return started
end

-- ---------------------------------------------------------------------------------------------
-- What is in use
-- ---------------------------------------------------------------------------------------------

function Presets.State()
    if working or Places.Busy() then
        return { busy = true, waits = Layout.Waits() }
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
        if not skipped and not Rules.Holds(rule, look.set[rule.key]) and not sameTexture(rule, look) then
            return { look = look, changed = true, lookOnly = left.layout }
        end
    end
    return {
        look = look,
        changed = look.layout ~= nil and not left.layout and not Layout.Holds(look.layout, left),
        lookOnly = left.layout,
    }
end
