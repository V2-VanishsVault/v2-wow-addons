-- LightningBugDB: problems, sessions, settings and the button's place (ADR-0014, ADR-0022).
--
-- A problem is one kind of error (one signature, see Text.Signature) with a count, first and
-- last time, the latest stack, and the AddOn blamed. Storing problems instead of occurrences
-- keeps the file small: it is parsed at every login and /reload.
--
-- The .toc sets `## LoadSavedVariablesFirst: 1`, so LightningBugDB exists when this file runs and
-- the store loads at file scope (a catcher must be ready before other AddOns load). Should the
-- saved table still arrive later, at our ADDON_LOADED, Store.Adopt merges this session into it.
--
--   LightningBugDB = {
--       schema = 1,
--       session = 12,            -- this session's number: +1 per login or /reload
--       nextId = 40,             -- the next problem's id
--       settings = {},           -- only values that differ from Store.DEFAULTS
--       button = { point = "CENTER", relativePoint = "CENTER", x = 0, y = 0 },
--       window = { w = 980, h = 660, x = 0, y = 0 },  -- its size, and its top left corner once moved
--       ignored = {  -- see Store.Ignore
--           problems = { { signature, addon, version }, ... },  -- version: only until it changes
--           addons = { "Folder", ... },
--       },
--       minimap = { minimapPos = 270, hide = true, lock = true },  -- LibDBIcon's format (ADR-0102)
--       sessions = { { id, started, errors, newProblems, dropped }, ... },  -- the last 5
--       performance = { { t, addons = { { name, average, peak, slow frames }, ... } }, ... },  -- see Profile.Save
--       names = { "Name", "Realm Name", "RealmName", ... },  -- see Store.RememberNames
--       problems = { { id, kind, signature, message, hidden, stack, locals, addon, sure, lib,
--                      source, count, first, last, session, sessionCount, call, pinned, context,
--                      firstVersion, lastVersion, reported }, ... }  -- most recent last
--   }
--
-- A problem's source is "blizzard" when Lightning Bug first saw it in Blizzard's error frame,
-- copied at load (Capture.Backfill, ADR-0022), and nil when Lightning Bug caught it itself. `call` is the
-- function of a blocked action, `context` what was going on the last time (Context.lua), and the two versions
-- are the blamed AddOn's, when this problem was first and last seen. `reported` is { t = time, v = the AddOn's
-- version, where = a kind of CopyDialog.lua }: the last time the player copied a report. All may be missing.
--
-- Keys are stable so agents can read the file after a /reload (ADR-0017). It never holds account
-- names. `names` holds the names and realms of the characters that logged in on this account (the
-- file is account-wide, so a problem caught on one character can name it), only so that copies and
-- the Report link (ADR-0055) can swap every one of them for <me>; nothing else reads it.
local addonName, ns = ...

local Store = {}
ns.Store = Store

local SCHEMA = 1
local MAX_PROBLEMS = 250
local NEW_PER_SESSION = 150
local MAX_SESSIONS = 5
local MAX_MESSAGE, MAX_STACK, MAX_LOCALS = 2048, 6144, 2048
local MAX_NAMES, MAX_NAME_BYTES = 60, 64
local MAX_PINNED, MAX_IGNORED, MAX_IGNORED_ADDONS = 50, 200, 100
local MAX_CALL, MAX_VERSION = 200, 64

Store.DEFAULTS = {
    button = "errors", -- show the bug button: "always", "errors" (errors since the last clear this session), "never"
    locked = false, -- the button can't be dragged
    sound = "buzz", -- "buzz", "game" or "none": once per burst of problems first seen this session
    chat = false, -- a chat line for each new problem
    loadmessage = true, -- a chat line with the version at each login and /reload (ADR-0095)
    chain = true, -- pass errors on to the game's own handler (its Lua error window, if turned on)
    locals = false, -- keep each error's local variables (can hold names and chat text)
    blocked = true, -- record blocked and forbidden actions
    warnings = false, -- record the game's Lua warnings
    group = true, -- one heading for each AddOn in the window's list
    format = "github", -- the last format Copy used: a key of Formats.LIST (ADR-0146)
    perf = "window", -- record performance: "off", "window" (while its page is open) or "always" (Profile.lua)
}

local data
local stats -- this session's entry in data.sessions
-- How often each problem was seen since the player last cleared the list, and how many errors were not kept
-- (neither is saved): the button's "errors" mode counts only these, without the ignored ones.
local heard, lost = {}, 0
local ignoredProblems, ignoredAddons = {}, {} -- data.ignored by signature and by folder, for fast answers
local bySignature = {}
local unread = {} -- problem -> true: activity since the window was last opened (not saved)
local unreadCount = 0
local versions = {} -- folder -> the AddOn's version, or false: read once a session

local function list(value)
    return type(value) == "table" and value or {}
end

local function index()
    bySignature = {}
    local kept = {}
    for _, problem in ipairs(data.problems) do
        -- Blocked actions saved before ADR-0146 were one problem per AddOn, whatever they called.
        if type(problem) == "table" and (problem.kind == "blocked" or problem.kind == "forbidden") then
            problem.signature = ns.Text.Signature(problem)
        end
        if type(problem) == "table" and type(problem.signature) == "string" and not bySignature[problem.signature] then
            bySignature[problem.signature] = problem
            kept[#kept + 1] = problem
            problem.pinned = problem.pinned == true or nil
            if type(problem.context) ~= "table" then
                problem.context = nil
            end
            if type(problem.reported) ~= "table" or type(problem.reported.t) ~= "number" then
                problem.reported = nil
            end
        end
    end
    data.problems = kept
end

local function mapIgnored()
    ignoredProblems, ignoredAddons = {}, {}
    for _, entry in ipairs(data.ignored.problems) do
        ignoredProblems[entry.signature] = entry
    end
    for _, folder in ipairs(data.ignored.addons) do
        ignoredAddons[folder] = true
    end
end

-- The saved ignored problems and AddOns, without what is broken.
local function loadIgnored()
    local saved = list(data.ignored)
    local problems, addons = {}, {}
    for _, entry in ipairs(list(saved.problems)) do
        if type(entry) == "table" and type(entry.signature) == "string" and #problems < MAX_IGNORED then
            problems[#problems + 1] = entry
        end
    end
    for _, folder in ipairs(list(saved.addons)) do
        if type(folder) == "string" and #addons < MAX_IGNORED_ADDONS then
            addons[#addons + 1] = folder
        end
    end
    data.ignored = { problems = problems, addons = addons }
    mapIgnored()
end

-- The saved performance of earlier sessions, without what is broken.
local function loadPerformance()
    local kept = {}
    for _, session in ipairs(list(data.performance)) do
        if type(session) == "table" and type(session.t) == "number" then
            local addons = {}
            for _, entry in ipairs(list(session.addons)) do
                local good = type(entry) == "table" and type(entry[1]) == "string"
                for i = 2, 4 do
                    good = good and type(entry[i]) == "number"
                end
                if good then
                    addons[#addons + 1] = entry
                end
            end
            kept[#kept + 1] = { t = session.t, addons = addons }
        end
    end
    while #kept > MAX_SESSIONS do
        table.remove(kept, 1)
    end
    data.performance = #kept > 0 and kept or nil
end

--- Copies the player's settings to the capture path.
function Store.Apply()
    local options = ns.Capture.options
    options.chain = Store.Get("chain")
    options.locals = Store.Get("locals")
    options.blocked = Store.Get("blocked")
    options.warnings = Store.Get("warnings")
end

--- Loads a saved table (or starts one) and begins a new session.
function Store.Load(saved)
    if type(saved) ~= "table" or saved.schema ~= SCHEMA then
        -- No earlier schema exists; a future change adds a migration here.
        saved = { schema = SCHEMA }
    end
    data = saved
    data.session = (tonumber(data.session) or 0) + 1
    data.nextId = tonumber(data.nextId) or 1
    data.settings = list(data.settings)
    data.problems = list(data.problems)
    data.sessions = list(data.sessions)
    local names = {}
    for _, name in ipairs(list(data.names)) do
        if type(name) == "string" and #name >= 2 and #name <= MAX_NAME_BYTES and #names < MAX_NAMES then
            names[#names + 1] = name
        end
    end
    data.names = names
    if type(data.button) ~= "table" then
        data.button = nil
    end
    if type(data.minimap) ~= "table" then
        data.minimap = nil
    end
    if type(data.window) ~= "table" then
        data.window = nil
    end
    loadIgnored()
    loadPerformance()
    index()
    stats = { id = data.session, started = time(), errors = 0, newProblems = 0, dropped = 0 }
    heard, lost = {}, 0
    table.insert(data.sessions, stats)
    while #data.sessions > MAX_SESSIONS do
        table.remove(data.sessions, 1)
    end
    unread, unreadCount = {}, 0
    LightningBugDB = data
    Store.Apply()
end

function Store.IsReady()
    return data ~= nil
end

function Store.Data()
    return data
end

function Store.Session()
    return data.session
end

function Store.Stats()
    return stats
end

--- Errors caught this session since the list was last cleared (all of this session's when it was
--- not), without those of ignored problems. The button's "errors" mode shows while this is above 0.
function Store.ErrorsSinceClear()
    local count = lost
    for problem, times in pairs(heard) do
        if not Store.IsIgnored(problem) then
            count = count + times
        end
    end
    return count
end

-- ---------------------------------------------------------------------------------------------
-- Settings
-- ---------------------------------------------------------------------------------------------

function Store.Get(key)
    local value = data and data.settings[key]
    if value == nil then
        return Store.DEFAULTS[key]
    end
    return value
end

--- Changes a setting. Values equal to the default are not saved.
function Store.Set(key, value)
    if Store.DEFAULTS[key] == nil then
        error("Lightning Bug: no setting named " .. tostring(key), 2)
    end
    if value == Store.DEFAULTS[key] then
        value = nil
    end
    data.settings[key] = value
    Store.Apply()
end

-- ---------------------------------------------------------------------------------------------
-- Names to scrub
-- ---------------------------------------------------------------------------------------------

--- Remembers names (a character's, its realm's) so later copies replace them with <me>. Only
--- readable strings of 2 to 64 bytes; the oldest are forgotten past 60.
function Store.RememberNames(names)
    if not data or type(names) ~= "table" then
        return
    end
    for _, name in ipairs(names) do
        name = ns.Capture.Readable(name)
        if type(name) == "string" and #name >= 2 and #name <= MAX_NAME_BYTES then
            local known = false
            for _, old in ipairs(data.names) do
                if old == name then
                    known = true
                    break
                end
            end
            if not known then
                data.names[#data.names + 1] = name
                while #data.names > MAX_NAMES do
                    table.remove(data.names, 1)
                end
            end
        end
    end
end

--- The remembered names, as a new list.
function Store.Names()
    local out = {}
    for i, name in ipairs(data and data.names or {}) do
        out[i] = name
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- Problems
-- ---------------------------------------------------------------------------------------------

local function markUnread(problem)
    if not unread[problem] then
        unread[problem] = true
        unreadCount = unreadCount + 1
    end
end

local function moveToEnd(problem)
    local problems = data.problems
    if problems[#problems] == problem then
        return
    end
    for i = #problems - 1, 1, -1 do
        if problems[i] == problem then
            table.remove(problems, i)
            break
        end
    end
    problems[#problems + 1] = problem
end

local function forget(problem)
    bySignature[problem.signature] = nil
    if unread[problem] then
        unread[problem] = nil
        unreadCount = unreadCount - 1
    end
end

-- The version of an AddOn, or nil. Read once for each AddOn and session.
local function versionOf(folder)
    if type(folder) ~= "string" then
        return nil
    end
    if versions[folder] == nil then
        local version = ns.Report.Version(folder)
        versions[folder] = version ~= "unknown" and ns.Text.Clip(version, MAX_VERSION) or false
    end
    return versions[folder] or nil
end
Store.VersionOf = versionOf

-- What the latest record says about the moment, kept with its problem.
local function keepMoment(problem, record)
    problem.context = record.context or problem.context
    local version = versionOf(problem.addon)
    if version then
        problem.lastVersion = version
    end
end

-- Counts it as heard, and as unread unless it is ignored. Returns whether it is.
local function hear(problem, count)
    heard[problem] = (heard[problem] or 0) + count
    local ignored = Store.IsIgnored(problem)
    if not ignored then
        markUnread(problem)
    end
    return ignored
end

-- Takes out the oldest problem that is not pinned.
local function dropOldest()
    for i, problem in ipairs(data.problems) do
        if not problem.pinned then
            forget(table.remove(data.problems, i))
            return
        end
    end
    forget(table.remove(data.problems, 1))
end

--- Adds one captured record. Returns the problem, whether it is new, whether this is the first time
--- this session (a new one, or one known from an earlier session), and whether the player ignores
--- it. Returns nil when this session's cap of new problems is reached (the record is then only
--- counted).
function Store.Add(record)
    local Text = ns.Text
    local count = record.count or 1
    local signature = Text.Signature(record)
    local problem = bySignature[signature]
    stats.errors = stats.errors + count
    if problem then
        problem.count = (problem.count or 0) + count
        problem.last = record.time
        local firstNow = problem.session ~= data.session
        if not firstNow then
            problem.sessionCount = (problem.sessionCount or 0) + count
        else
            problem.session, problem.sessionCount = data.session, count
        end
        if record.stack then
            problem.stack = Text.Clip(record.stack, MAX_STACK)
        end
        if record.locals then
            problem.locals = Text.Clip(record.locals, MAX_LOCALS)
        end
        keepMoment(problem, record)
        moveToEnd(problem)
        return problem, false, firstNow, hear(problem, count)
    end
    if stats.newProblems >= NEW_PER_SESSION then
        stats.dropped = stats.dropped + count
        local from = #data.ignored.addons > 0 and (record.addon or Text.Blame(record.message, record.stack))
        if not (from and Store.IsIgnored({ addon = from })) then
            lost = lost + count
        end
        return nil, false
    end
    local addon, sure, lib = Text.Blame(record.message, record.stack)
    problem = {
        id = data.nextId,
        kind = record.kind or "error",
        signature = signature,
        message = Text.Clip(record.message, MAX_MESSAGE),
        hidden = record.hidden,
        stack = Text.Clip(record.stack, MAX_STACK),
        locals = Text.Clip(record.locals, MAX_LOCALS),
        addon = record.addon or addon,
        sure = record.addon ~= nil or sure,
        lib = lib,
        call = Text.Clip(record.call, MAX_CALL),
        source = record.source,
        count = count,
        first = record.time,
        last = record.time,
        session = data.session,
        sessionCount = count,
    }
    problem.firstVersion = versionOf(problem.addon)
    keepMoment(problem, record)
    data.nextId = data.nextId + 1
    stats.newProblems = stats.newProblems + 1
    data.problems[#data.problems + 1] = problem
    bySignature[signature] = problem
    while #data.problems > MAX_PROBLEMS do
        dropOldest()
    end
    return problem, true, true, hear(problem, count)
end

--- Problems, newest first: all of them, or only this session's ("session").
function Store.Problems(filter)
    local out = {}
    local problems = data.problems
    for i = #problems, 1, -1 do
        local problem = problems[i]
        if filter ~= "session" or problem.session == data.session then
            out[#out + 1] = problem
        end
    end
    return out
end

function Store.UnreadCount()
    return unreadCount
end

function Store.IsUnread(problem)
    return unread[problem] == true
end

function Store.MarkRead()
    unread, unreadCount = {}, 0
end

function Store.PinnedCount()
    local count = 0
    for _, problem in ipairs(data.problems) do
        count = count + (problem.pinned and 1 or 0)
    end
    return count
end

--- Pins a problem, or lets it go: a pinned one is never dropped to make room, and Clear leaves it.
--- Returns false when there is no room for another pinned one.
function Store.Pin(problem, on)
    if on and not problem.pinned and Store.PinnedCount() >= MAX_PINNED then
        return false
    end
    problem.pinned = on and true or nil
    return true
end

--- Forgets every problem but the pinned ones, and returns how many of those stay. Settings, what is
--- ignored, the button's place and session counts stay; the button's "errors" mode hides until the
--- next error (Store.ErrorsSinceClear).
function Store.Clear()
    local kept = {}
    bySignature = {}
    for _, problem in ipairs(data.problems) do
        if problem.pinned then
            kept[#kept + 1] = problem
            bySignature[problem.signature] = problem
        end
    end
    data.problems = kept
    Store.MarkRead()
    heard, lost = {}, 0
    return #kept
end

--- For a problem that first appeared after an update of its AddOn: the version it came with. We know
--- of the older one only from the problems still stored.
function Store.NewSince(problem)
    if not problem.addon or not problem.firstVersion then
        return nil
    end
    for _, other in ipairs(data.problems) do
        local before = tonumber(other.first) and tonumber(problem.first) and other.first < problem.first
        if before and other.addon == problem.addon then
            if other.firstVersion and other.firstVersion ~= problem.firstVersion then
                return problem.firstVersion
            end
        end
    end
    return nil
end

-- ---------------------------------------------------------------------------------------------
-- Ignored problems. They live beside the problems, because Clear removes those. An ignored one is
-- still caught, grouped and counted, but makes no sound, no chat line and no unread mark, and the
-- button and the broker leave it out.
-- ---------------------------------------------------------------------------------------------

--- Whether the player ignores this problem. Ends an "until the AddOn is updated" that is over.
function Store.IsIgnored(problem)
    if problem.addon and ignoredAddons[problem.addon] then
        return true
    end
    local entry = problem.signature and ignoredProblems[problem.signature]
    if not entry then
        return false
    end
    local now = entry.version and versionOf(entry.addon)
    if now and now ~= entry.version then
        for i, other in ipairs(data.ignored.problems) do
            if other == entry then
                table.remove(data.ignored.problems, i)
                break
            end
        end
        mapIgnored()
        return false
    end
    return true
end

--- The ways a problem can be ignored: { problem, version, addon }, each true or false. A message the
--- game kept secret cannot be ignored alone, because all of those look the same to us.
function Store.IgnoreWays(problem)
    local alone = problem.hidden ~= true and type(problem.signature) == "string"
    return {
        problem = alone,
        version = alone and versionOf(problem.addon) ~= nil,
        addon = problem.addon ~= nil and problem.addon ~= addonName,
    }
end

--- Ignores a problem ("problem"), until its AddOn's version changes ("version"), or everything of its
--- AddOn ("addon"). Returns false when it cannot be ignored that way.
function Store.Ignore(problem, how)
    if not Store.IgnoreWays(problem)[how] then
        return false
    end
    Store.StopIgnoring(problem)
    local ignored = data.ignored
    if how == "addon" then
        ignored.addons[#ignored.addons + 1] = problem.addon
        while #ignored.addons > MAX_IGNORED_ADDONS do
            table.remove(ignored.addons, 1)
        end
    else
        ignored.problems[#ignored.problems + 1] = {
            signature = problem.signature,
            addon = problem.addon,
            version = how == "version" and versionOf(problem.addon) or nil,
        }
        while #ignored.problems > MAX_IGNORED do
            table.remove(ignored.problems, 1)
        end
    end
    mapIgnored()
    for other in pairs(unread) do
        if Store.IsIgnored(other) then
            unread[other] = nil -- allowed while walking: no key is added
            unreadCount = unreadCount - 1
        end
    end
    return true
end

--- Ends every way this problem is ignored, that of its whole AddOn too.
function Store.StopIgnoring(problem)
    local ignored = data.ignored
    for i = #ignored.addons, 1, -1 do
        if ignored.addons[i] == problem.addon then
            table.remove(ignored.addons, i)
        end
    end
    for i = #ignored.problems, 1, -1 do
        if ignored.problems[i].signature == problem.signature then
            table.remove(ignored.problems, i)
        end
    end
    mapIgnored()
end

--- The saved table arrived after our files ran (LoadSavedVariablesFirst did not apply): load it
--- and add this session's problems to it.
function Store.Adopt(saved)
    local current, session = data, data.session
    Store.Load(saved)
    for _, problem in ipairs(current.problems) do
        if problem.session == session then
            Store.Add({
                kind = problem.kind,
                message = problem.message,
                hidden = problem.hidden,
                stack = problem.stack,
                locals = problem.locals,
                addon = problem.sure and problem.addon or nil,
                call = problem.call,
                context = problem.context,
                source = problem.source,
                time = problem.last,
                count = problem.sessionCount,
            })
        end
    end
    for key, value in pairs(current.settings) do
        if data.settings[key] == nil then
            data.settings[key] = value
        end
    end
    Store.RememberNames(current.names)
    Store.Apply()
end

Store.MAX_PROBLEMS = MAX_PROBLEMS
Store.NEW_PER_SESSION = NEW_PER_SESSION
Store.MAX_PINNED = MAX_PINNED
Store.MAX_IGNORED = MAX_IGNORED
Store.MAX_IGNORED_ADDONS = MAX_IGNORED_ADDONS

Store.Load(LightningBugDB)
