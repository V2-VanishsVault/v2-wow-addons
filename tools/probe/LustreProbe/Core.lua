-- The heart of the probe AddOn: the list of probes, their answers, and everything that is put back. Never shipped.
--
-- Three rules hold here:
-- 1. A call that may be missing or refused goes through ns.Call. What comes back is an answer, also "missing" and the
--    words of an error. An error in our own code goes through ns.Guard: into the answer and to the error handler.
-- 2. Each change of the game (a setting, a macro, a set, a muted sound) is written into LustreProbeCharDB.hold before it is
--    made, and taken back by ns.Stop, at logout, or at the next login.
-- 3. No name of a player, realm, guild or account goes into an answer. Probes write only what they know is none, and
--    every line goes through ns.Scrub as well.
local addonName, ns = ...

ns.NAME = addonName
ns.probes = {} -- in the order of the window
ns.byId = {}

-- ---------------------------------------------------------------------------------------------------------------------
-- Values

--- Whether the game keeps this value to itself. A client without the call has no secrets.
function ns.IsSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) == true
end

-- Names that must not get into an answer. Read each time: a guild is known only some seconds after login.
local function ownNames()
    local names = {}
    local function add(fn, ...)
        if type(fn) ~= "function" then
            return
        end
        local ok, name = pcall(fn, ...) -- a name we cannot have is a name we cannot leak
        if ok and not ns.IsSecret(name) and type(name) == "string" and #name > 1 then
            names[#names + 1] = name
        end
    end
    add(UnitName, "player")
    add(GetRealmName)
    add(GetNormalizedRealmName)
    add(GetGuildInfo, "player")
    return names
end

-- Plain search and replace that does not care about upper and lower case.
local function cut(text, name, with)
    local low, want = string.lower(text), string.lower(name)
    local out, from = {}, 1
    while true do
        local a, b = string.find(low, want, from, true)
        if not a then
            break
        end
        out[#out + 1] = string.sub(text, from, a - 1)
        out[#out + 1] = with
        from = b + 1
    end
    out[#out + 1] = string.sub(text, from)
    return table.concat(out)
end

--- The text without our own names, ids of players and Battle.net names.
function ns.Scrub(text)
    for _, name in ipairs(ownNames()) do
        text = cut(text, name, "<me>")
    end
    text = string.gsub(text, "Player%-%d+%-%x+", "<id>")
    text = string.gsub(text, "|K.-|k", "<friend>")
    text = string.gsub(text, "[%w_]+#%d%d%d%d+", "<friend>")
    return text
end

--- Any value as a short text. A secret is never read, only named.
function ns.Show(value)
    if ns.IsSecret(value) then
        return "secret"
    end
    local kind = type(value)
    if kind == "string" then
        -- Names go first: a cut in the middle of one would hide it from the search.
        local text = ns.Scrub((string.gsub(value, "[%c]+", " ")))
        return #text > 160 and string.sub(text, 1, 160) .. "..." or text
    elseif kind == "number" then
        return value == math.floor(value) and string.format("%.0f", value) or string.format("%.4f", value)
    elseif kind == "nil" or kind == "boolean" then
        return tostring(value)
    end
    return "a " .. kind
end

--- A function or table by its path, such as "C_Spell.GetSpellName". nil when any part of it is missing.
function ns.Find(path)
    local at = _G
    for part in string.gmatch(path, "[^%.]+") do
        if type(at) ~= "table" then
            return nil
        end
        at = at[part]
    end
    return at
end

--- Calls the game's function of that path. Gives true and its answers, or false and why not.
--- An error is one of the answers here, so the plain pcall is right: each caller writes it down.
function ns.Call(path, ...)
    local fn = ns.Find(path)
    if type(fn) ~= "function" then
        return false, path .. " is missing"
    end
    return pcall(fn, ...)
end

--- The first answer of such a call when it can be read, and nil when it is missing, refused or secret. For our own
--- decisions; a secret may not even be compared with nil.
function ns.Get(path, ...)
    local ok, value = ns.Call(path, ...)
    if not ok or ns.IsSecret(value) then
        return nil
    end
    return value
end

--- Whether it is a table we may look into.
function ns.IsTable(value)
    return not ns.IsSecret(value) and type(value) == "table"
end

--- The milliseconds of the game's own stopwatch, and nil where it has none.
function ns.Clock()
    return type(debugprofilestop) == "function" and debugprofilestop() or nil
end

--- "1" and "1.0" are the same setting.
function ns.Same(a, b)
    if ns.IsSecret(a) or ns.IsSecret(b) then
        return false
    end
    local x, y = tonumber(a), tonumber(b)
    if x and y then
        return math.abs(x - y) < 0.0001
    end
    return a == b
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Probes and their answers

--- A probe: id, group, title, plan (the plan file and the number there), text (what to do), steps (buttons: label, fn,
--- combat = "out" or "in" when it needs one) and, when the player has to look, question and choices.
--- p.quick marks those that only read and need nothing prepared. p.stop undoes what a step has made.
function ns.Probe(p)
    assert(ns.byId[p.id] == nil, "two probes with one id: " .. p.id)
    ns.probes[#ns.probes + 1] = p
    ns.byId[p.id] = p
    p.steps = p.steps or {}
    return p
end

local function entry(p)
    local db = ns.db
    db.answers[p.id] = db.answers[p.id] or { lines = {} }
    return db.answers[p.id]
end

--- What a probe has found so far: { lines = { ... }, choice = "..." } or nil.
function ns.Answer(p)
    return ns.db and ns.db.answers[p.id]
end

function ns.Refresh()
    if ns.Window then
        ns.Window.Refresh()
    end
end

--- Empties a probe's answer, for a new try.
function ns.Begin(p)
    ns.db.answers[p.id] = { lines = {} }
    p.cutShort = nil
end

local MOST = 70

--- One line of an answer. The caller has put every value through ns.Show.
function ns.Line(p, text, ...)
    if select("#", ...) > 0 then
        text = string.format(text, ...)
    end
    local lines = entry(p).lines
    if #lines >= MOST then
        p.cutShort = true
        lines[MOST] = "(more lines were left out)"
        return
    end
    lines[#lines + 1] = ns.Scrub(text)
    ns.Refresh()
end

function ns.Choose(p, text)
    entry(p).choice = text
    ns.Refresh()
end

--- An error of our own: into the answer, everything of this probe back, then to the error handler.
function ns.Fault(p, err)
    ns.Line(p, "Error in the probe itself: %s", ns.Show(err))
    ns.Stop(p)
    geterrorhandler()(err)
end

--- fn, so that an error in it ends this probe and nothing else.
function ns.Guard(p, fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then
            ns.Fault(p, err)
        end
    end
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Listening and waiting. All of it ends with ns.Stop.

--- Listens to an event while the probe runs. An event the game does not know is an answer.
function ns.On(p, event, fn, unit)
    if not p.frame then
        p.frame = CreateFrame("Frame")
        p.events = {}
        p.frame:SetScript("OnEvent", function(_, name, ...)
            local heard = p.events[name]
            if heard then
                ns.Guard(p, heard)(...)
            end
        end)
    end
    local ok, err
    if unit then
        ok, err = pcall(p.frame.RegisterUnitEvent, p.frame, event, unit)
    else
        ok, err = pcall(p.frame.RegisterEvent, p.frame, event)
    end
    if not ok then
        ns.Line(p, "The event %s: %s", event, ns.Show(err))
        return false
    end
    p.events[event] = fn
    return true
end

--- Runs fn after some seconds, without a click. Dropped when the probe is stopped first.
function ns.After(p, seconds, fn)
    p.round = p.round or 0
    local round = p.round
    C_Timer.After(seconds, function()
        if p.round == round then
            ns.Guard(p, fn)()
        end
    end)
end

local LONGEST = 600

--- Marks a probe as running. It stops by itself after ten minutes, so that nothing stays changed for a whole evening.
function ns.Run(p, seconds)
    p.running = true
    ns.After(p, seconds or LONGEST, function()
        ns.Line(p, "Stopped by itself: the time was up.")
        ns.Stop(p)
    end)
    ns.Refresh()
end

--- Ends a probe: no event, no timer, and everything it changed is put back.
function ns.Stop(p)
    p.round = (p.round or 0) + 1
    p.running = nil
    if p.frame then
        p.frame:UnregisterAllEvents()
        p.events = {}
        p.frame:SetScript("OnUpdate", nil)
    end
    if p.stop then
        local ok, err = pcall(p.stop, p)
        if not ok then
            ns.Line(p, "Error while stopping: %s", ns.Show(err))
            geterrorhandler()(err)
        end
    end
    ns.FreeCVars(p)
    ns.Refresh()
end

-- ---------------------------------------------------------------------------------------------------------------------
-- What is held. LustreProbeCharDB.hold.cvars[name] = { old, ours, by }; the macro, set, gear and sound are in Change.lua.

--- Sets a setting of the game for the time of a probe. Gives true when it took.
--- force: what the player does to it meanwhile is a part of the probe, so the old value always comes back.
function ns.HoldCVar(p, name, value, force)
    local cvars = ns.char.hold.cvars
    local held = cvars[name]
    local ok, now = ns.Call("C_CVar.GetCVar", name)
    if not ok or ns.IsSecret(now) or type(now) ~= "string" then
        ns.Line(p, "The setting %s cannot be read: %s", name, ns.Show(now))
        return false
    end
    if held and held.by ~= p.id then
        ns.Line(p, 'The probe "%s" still holds %s. Stop that one first.', held.by, name)
        return false
    end
    -- Written down first: if the next line were the last, the login after it would still put it back.
    cvars[name] = { old = held and held.old or now, ours = value, by = p.id, force = force }
    if ns.Same(now, value) then
        return true
    end
    local done, err = ns.Call("C_CVar.SetCVar", name, value)
    local _, after = ns.Call("C_CVar.GetCVar", name)
    if not done or not ns.Same(after, value) then
        ns.Line(p, "The game did not take %s = %s: %s", name, value, ns.Show(err))
        cvars[name].force = true -- a third value came from our own write, so it is no change of the player's
        ns.FreeCVar(name)
        return false
    end
    return true
end

--- Puts one setting back. A change somebody else made meanwhile wins. Gives false when the game refused.
--- keep leaves the note in place, for the logout: the login after it looks whether the game has kept the write.
function ns.FreeCVar(name, keep)
    local cvars = ns.char.hold.cvars
    local held = cvars[name]
    if not held then
        return true
    end
    local ok, now = ns.Call("C_CVar.GetCVar", name)
    if not ok or ns.IsSecret(now) then
        return false
    end
    if (held.force or ns.Same(now, held.ours)) and not ns.Same(now, held.old) then
        ns.Call("C_CVar.SetCVar", name, held.old)
        local _, after = ns.Call("C_CVar.GetCVar", name)
        if not ns.Same(after, held.old) then
            return false
        end
    end
    if not keep then
        cvars[name] = nil
    end
    return true
end

--- Puts back the settings of one probe, or of all.
function ns.FreeCVars(p, keep)
    if not ns.char then
        return
    end
    local names = {}
    for name, held in pairs(ns.char.hold.cvars) do
        if not p or held.by == p.id then
            names[#names + 1] = name
        end
    end
    table.sort(names)
    for _, name in ipairs(names) do
        if not ns.FreeCVar(name, keep) then
            ns.waiting = true -- tried again after the fight
            if p then
                ns.Line(p, "%s is not back yet. It is tried again after the fight and at the next login.", name)
            end
        end
    end
end

-- Functions that take back what is not a setting. Each leaves things alone while its probe runs, unless it is called
-- with true (at logout), and sets ns.waiting when it has to wait for the end of a fight.
ns.cleaners = {}

--- Stops every probe and puts everything back. Gives the count of things that could not be put back yet.
function ns.StopAll()
    for _, p in ipairs(ns.probes) do
        if p.running then
            ns.Stop(p)
        end
    end
    ns.FreeCVars()
    for _, clean in ipairs(ns.cleaners) do
        local ok, err = pcall(clean)
        if not ok then
            geterrorhandler()(err)
        end
    end
    return ns.Left()
end

--- How many changes of the game are still written down as not put back.
function ns.Left()
    local left = 0
    for _ in pairs(ns.char.hold.cvars) do
        left = left + 1
    end
    for key in pairs(ns.char.hold) do
        if key ~= "cvars" then
            left = left + 1
        end
    end
    return left
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Login and logout

ns.atLogin = {} -- fn(reloaded): runs before anything is put back, so a probe can look at what the game has kept

local function adopt()
    local db = type(LustreProbeDB) == "table" and LustreProbeDB or {}
    LustreProbeDB = db
    db.answers = type(db.answers) == "table" and db.answers or {}
    -- What is held belongs to one character: a macro, a set, and many settings are the character's own.
    local char = type(LustreProbeCharDB) == "table" and LustreProbeCharDB or {}
    LustreProbeCharDB = char
    char.hold = type(char.hold) == "table" and char.hold or {}
    char.hold.cvars = type(char.hold.cvars) == "table" and char.hold.cvars or {}
    for id, answer in pairs(db.answers) do
        if type(answer) ~= "table" or type(answer.lines) ~= "table" then
            db.answers[id] = nil
        end
    end
    ns.db, ns.char = db, char
end

local frame = CreateFrame("Frame")
ns.frame = frame
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("PLAYER_LOGOUT")

local function each(list, ...)
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn, ...)
        if not ok then
            geterrorhandler()(err)
        end
    end
end

frame:SetScript("OnEvent", function(_, event, a, b)
    if event == "ADDON_LOADED" then
        if a == addonName then
            frame:UnregisterEvent("ADDON_LOADED")
            adopt()
        end
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- a: a fresh login, b: a reload. Neither is a loading screen, which changes nothing here.
        if (a or b) and ns.db then
            each(ns.atLogin, b == true)
            ns.StopAll()
            ns.ready = true
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.waiting and ns.db then
            ns.waiting = nil
            each(ns.cleaners)
            for name, held in pairs(CopyTable(ns.char.hold.cvars)) do
                local p = ns.byId[held.by]
                if not (p and p.running) then
                    ns.FreeCVar(name)
                end
            end
        end
    elseif event == "PLAYER_LOGOUT" and ns.db then
        for _, p in ipairs(ns.probes) do
            if p.atLogout then
                local ok, err = pcall(p.atLogout, p)
                if not ok then
                    geterrorhandler()(err)
                end
            end
        end
        ns.FreeCVars(nil, true)
        for _, clean in ipairs(ns.cleaners) do
            local ok, err = pcall(clean, true)
            if not ok then
                geterrorhandler()(err)
            end
        end
    end
end)
