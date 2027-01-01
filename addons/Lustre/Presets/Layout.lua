-- The layout of a Full preset: reading it from the game and writing it back (docs/plan/presets.md). LayoutRules.lua
-- says what belongs to it, Presets.lua when it is used. All that knows DaylightUI's own mover code is in this file.
--
-- DaylightUI has no promised call for the spot of a frame. So spots go through its internal Movers and DB, behind a
-- guard (Layout.CanMove): when one of them is missing or fails, only the spots are off, and the page says so. One
-- record is written for each frame, as DaylightUI saves it: a copy lands where the first one stood.
--
--   Layout.CanMove()           whether spots can be read and written
--   Layout.Now()               the layout as it is
--   Layout.Read(like)          what the same settings and frames have now: the way back
--   Layout.Write(want, done)   writes it, over some frames. done(result):
--     why      nil, or "profile" (another profile came in between: nothing more is written) or "error"
--     left     { ours, sizes, spots }, each { key = true }: what was not written
--     notes    { { words, why } } for the page
--     wrote    whether anything changed
--     failed   whether something that is there now could not be written
--   Layout.Holds(layout, left) whether all of it is so now, but for what is in left
--   Layout.SameScreen(layout)  whether it was made on a screen like this one
--   Layout.Profile()           something that is another one in another profile
--   Layout.Busy(), Layout.Waits()  whether it writes now, and what it waits for: "fight", "unlock" or nil
local _, ns = ...
if not ns.me or not ns.LayoutRules then
    return
end

local API, me, IB, Rules = ns.API, ns.me, ns.InfoBar, ns.LayoutRules
local Layout = {}
ns.Layout = Layout

local SLICE = 0.008 -- seconds one frame may be spent on writes; one slow write can still take longer
local ROUNDS = 4 -- so often a setting that was gray is tried again
local SETTLE = 3 -- frames until everything has its new size

local NAMES = {
    general = "DaylightUI",
    ActionBars = "Action Bars",
    Buffs = "Buffs",
    Chat = "Chat",
    InfoPanel = "Info Panel",
    QoL = "Quality of Life",
    Quests = "Quests",
    UnitFrames = "Unit Frames",
}
-- Those two DaylightUI shows the other way round than it saves them. Only for Holds: what is written goes by the row.
local TURNED = { ["UnitFrames:swing.attach"] = true, ["UnitFrames:druid.attach"] = true }

-- ---------------------------------------------------------------------------------------------
-- DaylightUI's internals
-- ---------------------------------------------------------------------------------------------

local MOVERS = { "Keys", "Get", "Apply", "Valid", "Locked", "Scalable", "DefaultSpot", "Width" }
local SAVED = { "Positions", "General", "Keep" }

local function has(part, names)
    if type(part) ~= "table" then
        return false
    end
    for _, name in ipairs(names) do
        if type(part[name]) ~= "function" then
            return false
        end
    end
    return true
end

local function there()
    return has(ns.DUI.Movers, MOVERS) and has(ns.DUI.DB, SAVED)
end

-- ns.layoutError = the first error in there. The spots are off then, until a reload.
local function try(fn, ...)
    local ok, a, b = ns.Try(fn, ...)
    if not ok then
        ns.layoutError = ns.layoutError or tostring(a)
        return false
    end
    return true, a, b
end

function Layout.CanMove()
    if ns.layoutError or not there() then
        return false
    end
    local ok, fine = try(function()
        return type(ns.DUI.DB.Positions()) == "table" and type(ns.DUI.DB.General()) == "table"
    end)
    return ok and fine == true
end

function Layout.Profile()
    if has(ns.DUI.DB, { "Positions" }) then -- also when the rest of it is another code
        local ok, positions = ns.Try(ns.DUI.DB.Positions)
        return ok and positions or nil
    end
end

local function finite(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function fieldOf(name, key)
    local all = ns.DUI.DB.General()[name]
    if type(all) == "table" then
        return all[key]
    end
end

-- The spot of a frame. Read from what is saved, so it works for one of ours that was not shown yet.
local function spotOf(key)
    local M, wish = ns.DUI.Movers, Rules.MINE[key]
    local saved, entry = ns.DUI.DB.Positions()[key], M.Get(key)
    local own = fieldOf("frameScales", key)
    local out = { s = finite(own) and math.max(0.5, math.min(2, own)) or 1, pin = fieldOf("frameAnchors", key) }
    if M.Valid(saved) and not (wish and ns.Get(wish) == true) then
        out.x, out.y = saved[1], saved[2]
        if saved.at and finite(saved.ax) and finite(saved.ay) then
            out.at, out.ax, out.ay = saved.at, saved.ax, saved.ay
        end
        return out
    end
    out.d = true
    if entry and not entry.proxy then
        local at, ax, ay, x, y = M.DefaultSpot(key)
        if at and finite(ax) and finite(ay) and finite(x) and finite(y) then
            out.at, out.ax, out.ay, out.x, out.y = at, ax, ay, x, y -- for a later Lustre that fits it to other screens
        end
    end
    return out
end

local function put(name, key, value)
    local general = ns.DUI.DB.General()
    if type(general[name]) == "table" then
        general[name][key] = value
    elseif value ~= nil then
        general[name] = { [key] = value }
    end
end

-- Writes a spot as DaylightUI saves one, and lets it place the frame.
local function setSpot(key, spot)
    local M, DB = ns.DUI.Movers, ns.DUI.DB
    local entry, wish = M.Get(key), Rules.MINE[key]
    DB.Positions()[key] = not spot.d and { spot.x, spot.y, at = spot.at, ax = spot.ax, ay = spot.ay } or nil
    if not entry or M.Scalable(key) then
        put("frameScales", key, math.abs(spot.s - 1) > 0.001 and spot.s or nil)
    end
    put("frameAnchors", key, spot.pin)
    if wish and ns.Get(wish) == true then
        ns.Set(wish, false) -- an old wish to forget the spot
    end
    DB.Keep()
    if entry then
        M.Apply(key)
    end
end

-- The same spot to the last digit.
local function exact(a, b)
    if (a.d == true) ~= (b.d == true) or a.pin ~= b.pin or math.abs(a.s - b.s) > 0.001 then
        return false
    elseif a.d then
        return true
    end
    for _, field in ipairs({ "x", "y", "ax", "ay" }) do
        if math.abs((a[field] or 0) - (b[field] or 0)) > 0.01 then
            return false
        end
    end
    return a.at == b.at
end

-- ---------------------------------------------------------------------------------------------
-- Reading
-- ---------------------------------------------------------------------------------------------

local function ourValue(key)
    local value = ns.Get(key)
    local bar = string.match(key, "^infoBar%.bars%.(%w+)%.place$")
    if bar and IB.Get("bars." .. bar .. ".edge") ~= nil then
        return IB.Bar(bar).place -- an old profile: that setting says where the bar is
    end
    if value == nil then
        value = ns.Default(key)
    end
    if Rules.IsList(key) then
        return Rules.Joined(value)
    end
    return value
end

local function usable(row)
    return row ~= nil and not (row.hidden or row.disabled or row.locked or row.heldBy)
end

-- The rows of a part of DaylightUI that belong in a layout, by path. A path can have several; one that works wins.
-- Each meter window has its own.
local function rowsOf(scope)
    local out = {}
    local function take(rows)
        for _, row in ipairs(rows) do
            if
                Rules.Takes(scope, row.path)
                and Rules.TakesType(row.type)
                and not (row.reload or row.restart)
                and not usable(out[row.path])
            then
                out[row.path] = row
            end
        end
    end
    take(API.SettingRows(scope))
    if scope == "InfoPanel" and API.IsModuleEnabled(scope) then
        for _, window in ipairs(API.MeterWindows()) do
            take(API.SettingRows(scope, window.id))
        end
    end
    return out
end

-- The screen as DaylightUI counts it: how wide its play area is, and how high the screen.
local function screen()
    local wide = UIParent:GetWidth()
    if there() then
        local ok, area = ns.Try(ns.DUI.Movers.Width)
        wide = ok and finite(area) and area or wide
    end
    return { w = wide, h = UIParent:GetHeight() }
end

function Layout.SameScreen(layout)
    local was, now = layout.screen, screen()
    return was ~= nil and math.abs(was.h / now.h - 1) <= 0.01 and math.abs(was.w / now.w - 1) <= 0.01
end

function Layout.Now()
    local out = { v = Rules.VERSION, screen = screen(), ours = {}, sizes = {}, spots = {} }
    for _, key in ipairs(Rules.ORDER) do
        out.ours[key] = ourValue(key)
    end
    for _, scope in ipairs(Rules.SCOPES) do
        for path, row in pairs(rowsOf(scope)) do
            if usable(row) and row.value ~= nil then
                out.sizes[scope .. ":" .. path] = row.value
            end
        end
    end
    if Layout.CanMove() then
        local ok, spots = try(function()
            local found = {}
            for _, key in ipairs(ns.DUI.Movers.Keys()) do
                local entry = ns.DUI.Movers.Get(key)
                if entry and not entry.proxy and Rules.TakesSpot(key) then
                    found[key] = spotOf(key)
                end
            end
            for _, ours in ipairs({ Rules.MINE, Rules.LATE }) do
                for key in pairs(ours) do
                    found[key] = spotOf(key)
                end
            end
            return found
        end)
        out.spots = ok and spots or {}
    end
    return (Rules.Clean(out))
end

function Layout.Read(like)
    local out = { v = Rules.VERSION, screen = like.screen, ours = {}, sizes = {}, spots = {} }
    local bars = false
    for key in pairs(like.ours) do
        out.ours[key] = ourValue(key)
        bars = bars or string.sub(key, 1, 8) == "infoBar."
    end
    local rows = {}
    for key in pairs(like.sizes) do
        local scope, path = Rules.Split(key)
        rows[scope] = rows[scope] or rowsOf(scope)
        local row = rows[scope][path]
        if row then
            out.sizes[key] = row.value
        end
    end
    if Layout.CanMove() then
        local ok, spots = try(function()
            local found = {}
            for key in pairs(like.spots) do
                found[key] = spotOf(key)
            end
            -- A bar with another place forgets its spot, whether the layout has one or not.
            for key in pairs(bars and Rules.MINE or {}) do
                found[key] = found[key] or spotOf(key)
            end
            return found
        end)
        out.spots = ok and spots or {}
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- Writing
-- ---------------------------------------------------------------------------------------------

local job -- what is being written now

function Layout.Busy()
    return job ~= nil
end

function Layout.Waits()
    return job and job.waits or nil
end

local function finish(one, why)
    if job ~= one then
        return
    end
    job = nil
    if one.held then
        ns.Try(IB.Hold, false)
    end
    if ns.Places and ns.Places.Forget then
        ns.Places.Forget()
    end
    one.done({ why = why, left = one.left, notes = one.notes, wrote = one.wrote, failed = one.failed })
end

-- Runs fn as a part of that job. After an error in it the job is over, and Presets.lua puts all back.
local function part(one, fn)
    if job == one and not ns.Try(fn) then
        finish(one, "error")
    end
end

local function later(one, frames, fn)
    C_Timer.After(0, function()
        if frames > 1 then
            later(one, frames - 1, fn)
        elseif job == one and Layout.Profile() ~= one.profile then
            finish(one, "profile") -- it can change between any two frames
        else
            part(one, fn)
        end
    end)
end

-- Calls each(item) for all of them, over as many frames as it takes, then goes on.
local function overFrames(one, list, each, next)
    local i = 0
    local function go()
        local stop = GetTimePreciseSec() + SLICE
        while i < #list do
            i = i + 1
            each(list[i])
            if job ~= one then
                return
            elseif i < #list and GetTimePreciseSec() >= stop then
                later(one, 1, go)
                return
            end
        end
        next()
    end
    go()
end

local listener = CreateFrame("Frame")
local resume -- what goes on when the fight or unlock mode is over

listener:SetScript("OnEvent", function()
    if resume then
        resume()
    end
end)
me.On("UnlockChanged", function()
    if resume then
        resume()
    end
end)

-- Goes on when no fight runs and the frames are locked: DaylightUI places nothing in a fight, and a frame that changes
-- its size in one saves the spot it still has. Two frames later, so that DaylightUI's own queue has run. In another
-- profile the job is over.
local function whenFree(one, fn)
    if Layout.Profile() ~= one.profile then
        finish(one, "profile")
        return
    end
    local waits = InCombatLockdown() and "fight" or API.IsUnlocked() and "unlock" or nil
    if waits ~= one.waits then
        one.waits = waits
        API.RefreshOptions()
    end
    if not waits then
        fn()
        return
    end
    listener:RegisterEvent("PLAYER_REGEN_ENABLED")
    resume = function()
        resume = nil
        listener:UnregisterAllEvents()
        later(one, 2, function()
            whenFree(one, fn)
        end)
    end
end

local function note(one, words, why)
    one.notes[#one.notes + 1] = { words = words, why = why }
end

-- The name of a frame. One of ours that was not shown yet has none in DaylightUI.
local function labelOf(key)
    local entry = there() and ns.DUI.Movers.Get(key)
    if entry and type(entry.label) == "string" then
        return entry.label
    elseif Rules.MINE[key] then
        return key == "plugin.Lustre.dayarc" and "Day and Night" or "Info Bar"
    end
    return Rules.LATE[key] or "A frame that is not there now"
end

local function noteLocked(one, key)
    local label = labelOf(key)
    if not one.named[label] then
        one.named[label] = true
        one.locked[#one.locked + 1] = label
    end
end

-- Our settings that move a frame: a locked one keeps them. { setting = the frame }
local MOVES = { ["dayArc.around"] = "plugin.Lustre.dayarc" }
for key, wish in pairs(Rules.MINE) do
    for _, name in ipairs({ "place", "freeX", "freeY", "settled" }) do
        if string.find(wish, "^infoBar") then
            MOVES[(string.gsub(wish, "newSpot$", name))] = key
        end
    end
end

local function writeOurs(one)
    local moves = Layout.CanMove() or one.back
    for _, bar in ipairs(IB.BARS) do
        if IB.Get("bars." .. bar .. ".edge") ~= nil then
            IB.Migrate() -- an old profile: that setting would win over the place
            break
        end
    end
    for _, key in ipairs(Rules.ORDER) do
        local value = one.want.ours[key]
        if value ~= nil and not Rules.Equal(ourValue(key), value) then
            local frame = MOVES[key]
            if frame and there() and ns.DUI.Movers.Locked(frame) then
                one.left.ours[key] = true
                if not string.find(key, "%.settled$") and not string.find(key, "%.free[XY]$") then
                    noteLocked(one, frame)
                end
            -- Where a bar stands is a position too: without the spots it would lose its own for good.
            elseif not moves and string.find(key, "^infoBar%.bars%.%w+%.place$") then
                one.left.ours[key], one.noSpots = true, true
            elseif ns.Set(key, Rules.IsList(key) and Rules.Listed(value) or value) == false then
                one.left.ours[key], one.failed = true, true
            else
                one.wrote = true
            end
        end
    end
end

-- Writes DaylightUI's settings. One can be gray until another is written, or change with it, so all are looked at again
-- as long as something changes.
local function writeSizes(one, todo, round, next)
    local rows, refused, moved = {}, {}, false
    overFrames(one, todo, function(step)
        if rows[step.scope] == nil then
            rows[step.scope] = rowsOf(step.scope)
        end
        local row = rows[step.scope][step.path]
        if not row then
            step.why = API.IsModuleEnabled(step.scope) or step.scope == "general" and "gone" or "off"
            refused[#refused + 1] = step
        elseif not Rules.Equal(row.value, step.value) then
            local ran, ok = ns.Try(me.SetSetting, step.scope, step.path, step.value)
            if ran and ok == true then
                moved, one.wrote = true, true
            else
                step.why = "gray"
                refused[#refused + 1] = step
            end
        end
    end, function()
        if moved and round < ROUNDS then
            later(one, 1, function()
                writeSizes(one, todo, round + 1, next)
            end)
            return
        end
        local counts = {}
        for _, step in ipairs(refused) do
            one.left.sizes[step.scope .. ":" .. step.path] = true
            counts[step.scope] = counts[step.scope] or { n = 0, off = step.why == "off" }
            counts[step.scope].n = counts[step.scope].n + 1
            one.failed = one.failed or step.why == "gray"
        end
        for _, scope in ipairs(Rules.SCOPES) do
            local count = counts[scope]
            if count then
                local words = (count.n == 1 and "1 size of " or count.n .. " sizes of ") .. NAMES[scope]
                note(one, words, count.off and "that part of DaylightUI is off" or "grayed out in DaylightUI")
            end
        end
        next()
    end)
end

local function sizeSteps(want)
    local out = {}
    for key, value in pairs(want.sizes) do
        local scope, path = Rules.Split(key)
        out[#out + 1] = { scope = scope, path = path, value = value, at = Rules.Takes(scope, path) }
    end
    table.sort(out, function(a, b)
        if a.at ~= b.at then
            return a.at < b.at
        elseif a.scope ~= b.scope then
            return a.scope < b.scope
        end
        return a.path < b.path
    end)
    return out
end

local function keysOf(spots)
    local out = {}
    for key in pairs(spots) do
        out[#out + 1] = key
    end
    table.sort(out)
    return out
end

local function writeSpots(one, next)
    local keys = keysOf(one.want.spots)
    if not (Layout.CanMove() or one.back and there()) then
        for _, key in ipairs(keys) do
            one.left.spots[key] = true
        end
        if keys[1] or one.noSpots then
            note(one, "Positions", "this version of DaylightUI does not let Lustre move frames")
        end
        next()
        return
    end
    local M, gone, locked = ns.DUI.Movers, 0, one.locked
    overFrames(one, keys, function(key)
        local spot = one.want.spots[key]
        local entry = M.Get(key)
        if entry and entry.proxy or not entry and not (Rules.MINE[key] or Rules.LATE[key]) then
            one.left.spots[key], gone = true, gone + 1
        elseif M.Locked(key) then
            one.left.spots[key] = true
            if not Rules.SameSpot(spotOf(key), spot) then
                noteLocked(one, key)
            end
        elseif not exact(spotOf(key), spot) then
            if try(setSpot, key, spot) then
                one.wrote = true
            elseif one.back then
                if not exact(spotOf(key), spot) then
                    one.left.spots[key], one.failed = true, true
                end
            else
                finish(one, "error")
            end
        end
    end, function()
        if locked[1] then
            note(one, table.concat(locked, ", "), "locked in DaylightUI")
        end
        if gone > 0 then
            note(one, gone == 1 and "1 frame" or gone .. " frames", "not there now")
        end
        next()
    end)
end

-- A part of DaylightUI may save a spot once more when its size changes. So each is looked at again.
local function checkSpots(one)
    if Layout.CanMove() then
        for key, spot in pairs(one.want.spots) do
            if not one.left.spots[key] and not Rules.SameSpot(spotOf(key), spot) then
                try(setSpot, key, spot)
            end
        end
    end
end

--- back = true: it puts something back, so it goes on after an error.
function Layout.Write(want, done, back)
    if job then
        return false
    end
    local one = {
        want = want,
        done = done,
        back = back,
        profile = Layout.Profile(),
        left = { ours = {}, sizes = {}, spots = {} },
        notes = {},
        locked = {},
        named = {},
        wrote = false,
    }
    job = one
    part(one, function()
        whenFree(one, function()
            if type(IB.Hold) == "function" then
                one.held = true
                IB.Hold(true)
            end
            writeOurs(one)
            writeSizes(one, sizeSteps(want), 1, function()
                later(one, SETTLE, function()
                    whenFree(one, function()
                        writeSpots(one, function()
                            if one.held then
                                one.held = false
                                IB.Hold(false)
                            end
                            later(one, SETTLE, function()
                                whenFree(one, function()
                                    checkSpots(one)
                                    finish(one)
                                end)
                            end)
                        end)
                    end)
                end)
            end)
        end)
    end)
    return true
end

-- ---------------------------------------------------------------------------------------------
-- Comparing
-- ---------------------------------------------------------------------------------------------

-- A page asks many times while it is drawn.
local known = {}
local function forget()
    known = {}
end
me.On("SettingChanged", forget)
me.On("FramePlaced", forget)

local NOTES = { seeded = true, dataBarKept = true }

local function holds(layout, left)
    for key, value in pairs(layout.ours) do
        local isNote = NOTES[string.match(key, "^infoBar%.(%a+)$") or ""] or string.find(key, "%.settled$")
        local quiet = string.find(key, "%.free[XY]$")
        if not isNote and not quiet and not left["ours:" .. key] and not Rules.Equal(ourValue(key), value) then
            return false
        end
    end
    for key, value in pairs(layout.sizes) do
        local scope, path = Rules.Split(key)
        local now = API.GetSetting(scope, path)
        if TURNED[key] and type(now) == "boolean" then
            now = not now
        end
        if now ~= nil and not left["sizes:" .. key] and not Rules.Equal(now, value) then
            return false
        end
    end
    if Layout.CanMove() then
        for key, spot in pairs(layout.spots) do
            local frame = Rules.MINE[key] or Rules.LATE[key] or ns.DUI.Movers.Get(key)
            if frame and not left["spots:" .. key] and not Rules.SameSpot(spotOf(key), spot) then
                return false
            end
        end
    end
    return true
end

--- What the page calls a setting or a frame of a layout. kind = "ours", "sizes" or "spots".
function Layout.Words(kind, key)
    if kind == "spots" then
        return labelOf(key)
    elseif kind == "sizes" then
        return "Sizes of " .. NAMES[(Rules.Split(key))]
    end
    local area = string.match(key, "^%a+")
    return area == "infoBar" and "Info Bar"
        or area == "dayArc" and "Day and Night"
        or area == "arrows" and "Arrows"
        or area == "castBar" and "Cast Bar"
        or area == "scenes" and "Scenes"
        or area == "flights" and "Flights"
        or "Banners"
end

function Layout.Holds(layout, left)
    local profile = Layout.Profile()
    if known.layout ~= layout or known.profile ~= profile then
        local ok, answer = ns.Try(holds, layout, left)
        known = { layout = layout, profile = profile, holds = not ok or answer }
    end
    return known.holds
end
