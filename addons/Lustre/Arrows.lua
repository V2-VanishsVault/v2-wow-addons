-- The list of arrows Lustre can restyle, their switches and their looks (ADR-0113). An arrow is a target: a file
-- that knows one arrow declares it here, and this file turns it on and off and tells it when its look changes. The
-- Arrows page is made from the list, so a new target needs no change there or here. Load its file before
-- ArrowPage.lua, and add its id to ARROWS in Core/Plugin.lua, for its defaults.
--
--   local handle
--   handle = ns.Arrows.Register({
--       id = "minimap",             the name in the settings: arrows.minimap.on and so on. Keep it once shipped
--       label = "Minimap arrow",    in the menu and beside the switch
--       height = 22,                how tall the arrow is there at size 1; also the page's small example
--       tilts = true,               it shows the way, so it can be seen from the side. Left out: from above
--       pill = function() end,      with tilts: whether it can have the Pill, which needs the words of the other AddOn
--                                   (ArrowLayout.lua). Left out: it has neither Pill nor Ring
--       available = function() end, true, or false and a sentence that says why not. Asked at login, at every
--                                   change and by the page, so it only looks. Left out: always there
--       on = function(look) end,    draw ours over or instead of theirs
--       repaint = function(look) end,  the look changed while it is on
--       off = function() end,       everything back as it was. Also called after an error, so it must work half done
--       addon = "Polestar",         the AddOn the arrow belongs to, when it is not the game's. While the switch is on
--                                   and the arrow is not there, we ask again when that AddOn loads
--       guide = "Polestar",         what the page calls the guide AddOn in addon. The page shows this arrow only while
--                                   that AddOn is loaded; what the player picked for it stays saved
--       untested = true,            the page says beside the switch that nobody has tested it in the game
--       hint = "...",               a line the page always shows for this arrow, or nil
--       note = function() end,      a line for now under the example, or nil
--   })
--   handle.Guard(fn)   fn, run safely: use it for every script, hook and event of the target. After the first
--                      error the target is off until a reload, and ns.arrowMinimapError holds the error.
--   handle.Refresh()   ask available() again, for example when the other AddOn has loaded
--
-- on, repaint and off already run through the guard. While a target is off nothing of it may run: no frame shown,
-- no hook that does anything, no OnUpdate.
local _, ns = ...
if not ns.me then
    return
end

local Arrows = {}
ns.Arrows = Arrows

--- What makes a look, and the id that stands for the look all arrows share.
Arrows.PARTS = { "set", "shape", "metal", "gem", "size", "view", "layout" }
Arrows.ALL = "all"
--- Every target, in the order they were registered.
Arrows.TARGETS = {}

local BROKEN = "This one does not work with this version, so you see the arrow as it was."
local GONE = "This arrow is not there now."
local MIN_SIZE, MAX_SIZE = 0.5, 2.5
Arrows.MIN_SIZE, Arrows.MAX_SIZE = MIN_SIZE, MAX_SIZE

local states = {} -- id -> { target, live, field, call, Guard }
local loggedIn = false

local function key(id, name)
    return "arrows." .. id .. "." .. name
end
Arrows.Key = key

--- True when this arrow has a look of its own.
function Arrows.HasOwn(id)
    return id ~= Arrows.ALL and ns.Get(key(id, "own")) == true
end

--- True when an arrow can be seen from the side: one that shows the way, or the look all arrows share.
function Arrows.Tilts(id)
    return id == Arrows.ALL or states[id] ~= nil and states[id].target.tilts == true
end

--- Whether an arrow has a choice of layouts, and whether the Pill is among them.
function Arrows.Layouts(id)
    if id == Arrows.ALL then
        return true, true
    end
    local target = states[id] and states[id].target
    if not target or not target.tilts or not target.pill then
        return false, false
    end
    local ran, pill = ns.Try(target.pill)
    return true, ran and pill == true
end

--- The look an arrow has now: its own, or the one of all arrows. A new table.
function Arrows.Look(id)
    local from, look = Arrows.HasOwn(id) and id or Arrows.ALL, {}
    for _, part in ipairs(Arrows.PARTS) do
        look[part] = ns.Get(key(from, part))
    end
    local size = type(look.size) == "number" and look.size or 1
    look.size = math.max(MIN_SIZE, math.min(MAX_SIZE, size))
    local laid, pill = Arrows.Layouts(id)
    if not laid then
        look.layout = "arrow"
    elseif look.layout == "pill" and not pill then
        look.layout = "ring"
    end
    if not Arrows.Tilts(id) or look.layout == "pill" then
        look.view = "above" -- tilted it is too small to read in the Pill
    end
    return look
end

--- True when the player switched it on.
function Arrows.IsOn(id)
    return ns.Get(key(id, "on")) == true
end

--- True while ours is drawn there.
function Arrows.IsLive(id)
    return states[id] ~= nil and states[id].live
end

--- Whether an arrow can be restyled now, and if not, why.
function Arrows.Available(id)
    local state = states[id]
    if not state then
        return false, GONE
    elseif ns[state.field] then
        return false, BROKEN
    elseif not state.target.available then
        return true
    end
    local ran, ok, why = ns.Try(state.target.available)
    if ran and ok == true then
        return true
    end
    return false, ran and type(why) == "string" and why or GONE
end

--- True when the page shows this arrow: always, but for one of a guide AddOn that is not loaded.
function Arrows.IsThere(id)
    local target = states[id] and states[id].target
    return target ~= nil and (target.guide == nil or C_AddOns.IsAddOnLoaded(target.addon) == true)
end

--- The line a target has for now under the example, or nil.
function Arrows.Note(id)
    local note = states[id] and states[id].target.note
    if not note then
        return nil
    end
    local ran, words = ns.Try(note)
    return ran and type(words) == "string" and words or nil
end

local catchUp -- below: asks again when an AddOn loads

local function refresh(id)
    local state = states[id]
    if not loggedIn or ns[state.field] then
        return
    end
    local want = Arrows.IsOn(id) and Arrows.Available(id)
    if want and state.live then
        state.call("repaint", Arrows.Look(id))
    elseif want then
        state.live = true
        state.call("on", Arrows.Look(id))
    elseif state.live then
        state.live = false
        state.call("off")
    end
end

-- Arrows of AddOns that load later. The frame exists only once a switched on arrow has waited, or the page was open
-- without one of the guide AddOns. It hears events only for that long.
local waiter
local watched = false -- the Arrows page is in sight

local function waits(state)
    return state.target.addon ~= nil and not state.live and not ns[state.field] and Arrows.IsOn(state.target.id)
end

local function listen()
    local any = false
    for id, state in pairs(states) do
        any = any or waits(state) or watched and not Arrows.IsThere(id)
    end
    if any then
        if not waiter then
            waiter = CreateFrame("Frame")
            waiter:SetScript("OnEvent", function(_, event, name)
                catchUp(event == "ADDON_LOADED" and name or nil)
            end)
        end
        waiter:RegisterEvent("ADDON_LOADED")
        waiter:RegisterEvent("PLAYER_ENTERING_WORLD")
    elseif waiter then
        waiter:UnregisterAllEvents()
    end
end

local function askAgain()
    local found = false
    for id, state in pairs(states) do
        if waits(state) then
            refresh(id)
            found = found or state.live
        end
    end
    if found then
        ns.API.RefreshOptions()
    end
    listen()
end

-- An AddOn may make its arrow only after its own start, so not at once, and once more a little later.
function catchUp(addon)
    for id, state in pairs(states) do
        if watched and state.target.guide and addon == state.target.addon and Arrows.IsThere(id) then
            C_Timer.After(0, ns.API.RefreshOptions) -- its rows come onto the page
            C_Timer.After(5, ns.API.RefreshOptions)
            break
        end
    end
    for _, state in pairs(states) do
        if waits(state) and (addon == nil or addon == state.target.addon) then
            C_Timer.After(0, askAgain)
            C_Timer.After(5, askAgain)
            return
        end
    end
end

--- The page says whether it is in sight, so that a guide AddOn that loads meanwhile gets its rows.
function Arrows.Watch(on)
    if watched ~= on then
        watched = on
        listen()
    end
end

local function refreshAll()
    for _, target in ipairs(Arrows.TARGETS) do
        refresh(target.id)
    end
    listen()
end

--- Adds a target; the top of this file says what one is.
function Arrows.Register(target)
    local id = target.id
    assert(type(id) == "string" and id ~= Arrows.ALL and not states[id], "an arrow needs an id of its own")
    local state = {
        target = target,
        live = false,
        field = "arrow" .. string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2) .. "Error",
    }
    states[id] = state
    Arrows.TARGETS[#Arrows.TARGETS + 1] = target
    state.Guard = ns.Guard(state.field, function()
        state.live = false
        target.off()
    end)
    state.call = state.Guard(function(name, look)
        target[name](look)
    end)
    local function again()
        refresh(id)
        listen()
    end
    for _, name in ipairs({ "on", "own", unpack(Arrows.PARTS) }) do
        ns.OnSetting(key(id, name), again)
    end
    again()
    return { Guard = state.Guard, Refresh = again }
end

for _, part in ipairs(Arrows.PARTS) do
    ns.OnSetting(key(Arrows.ALL, part), refreshAll)
end
ns.me.On("Login", function()
    loggedIn = true
    refreshAll()
end)
ns.me.On("StyleChanged", refreshAll) -- another profile or accent
