-- Lightning Bug's minimap button (ADR-0102): a thin layer over LibDBIcon-1.0
-- (ADR-0091). Loads after Broker.lua.
--
-- LibDBIcon is embedded unmodified in Libs/LibDBIcon-1.0/ (after Capture.lua, so an error in it is
-- caught) and draws, places and drags the button. We register the LibDataBroker object Broker.lua
-- made (the bug icon, OnClick and OnTooltipShow: left-click opens the window, right-click opens the
-- bug button's menu at the minimap button) under the same name, "Lightning Bug", at PLAYER_LOGIN.
-- LibDBIcon names the button "LibDBIcon10_Lightning Bug", which is how minimap button collectors
-- find it. No AddOn compartment entry.
--
-- Saved in LightningBugDB.minimap, LibDBIcon's own format: { minimapPos, hide, lock }. minimapPos is
-- degrees around the minimap (0 is right, 90 is top). LibDBIcon keeps a reference to this table and
-- writes minimapPos while the player drags, so the table stays once made. Shown by default.
--
-- This file is not in the capture path: every call into LibDBIcon runs inside pcall, a failure
-- sets MinimapButton.error and is recorded as a problem (Capture.Fault), and capture, login, the bug
-- button and the broker object never depend on it. With LibDBIcon or the broker object missing
-- there is no button, and the settings below still save.
local _, ns = ...

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local NAME = "Lightning Bug"
-- 270 degrees, the bottom of the map. The rim is crowded at
-- 57 (day and night), about 185 (the news button), 225 (the group finder eye) and 310 to 320 (the
-- zoom buttons) (research 26). 270 is at least 40 degrees from each of those.
local DEFAULT_POSITION = 270

local registered = false

local function internalError(err)
    MinimapButton.error = MinimapButton.error or ns.Capture.Readable(err) or "an error with no message"
    ns.Capture.Fault("the minimap button", err)
end

-- Runs fn inside pcall; a failure is recorded. Returns fn's first result, or nil on failure.
local function guarded(fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then
        internalError(result)
        return nil
    end
    return result
end

local function library()
    local LibStub = LibStub
    if type(LibStub) ~= "table" and type(LibStub) ~= "function" then
        return nil
    end
    return guarded(LibStub, "LibDBIcon-1.0", true) -- nil, without an error, when it is not loaded
end

-- LightningBugDB.minimap, made when missing, with minimapPos set when absent; nil before the
-- store is ready.
local function settings()
    local Store = ns.Store
    if not Store or not Store.IsReady() then
        return nil
    end
    local data = Store.Data()
    if type(data.minimap) ~= "table" then
        data.minimap = {}
    end
    local db = data.minimap
    local position = db.minimapPos
    if type(position) ~= "number" or position ~= position then
        db.minimapPos = DEFAULT_POSITION
    end
    return db
end

-- LibDBIcon, while our button is registered with it; nil otherwise. When the saved table was
-- replaced, LibDBIcon is pointed at the new one.
local function registeredLibrary(db)
    local lib = registered and library() or nil
    if not lib or not lib:IsRegistered(NAME) then
        return nil
    end
    local button = lib:GetMinimapButton(NAME)
    if db and button and button.db ~= db then
        lib:Refresh(NAME, db)
    end
    return lib
end

--- Registers the broker object with LibDBIcon. Runs at PLAYER_LOGIN; returns true when the button
--- exists afterwards. Never raises.
function MinimapButton.Register()
    if registered then
        return true
    end
    local ok, result = pcall(function()
        local lib = library()
        local object = ns.Broker and ns.Broker.object
        local db = settings()
        if not lib then
            MinimapButton.error = MinimapButton.error or "LibDBIcon-1.0 is not loaded"
            return false
        elseif type(object) ~= "table" then
            MinimapButton.error = MinimapButton.error or "no broker object to show"
            return false
        elseif not db then
            return false
        end
        lib:Register(NAME, object, db)
        return lib:IsRegistered(NAME) and lib:GetMinimapButton(NAME) ~= nil
    end)
    if not ok then
        internalError(result)
        return false
    end
    registered = result == true
    return registered
end

--- The button LibDBIcon made, or nil before PLAYER_LOGIN, without LibDBIcon or after a failure.
function MinimapButton.Button()
    return guarded(function()
        local lib = registeredLibrary(nil)
        return lib and lib:GetMinimapButton(NAME) or nil
    end)
end

--- True when the button exists, so the menu offers its checkbox.
function MinimapButton.IsAvailable()
    return MinimapButton.Button() ~= nil
end

--- The saved position in degrees (270 by default).
function MinimapButton.Angle()
    local db = settings()
    return db and db.minimapPos or DEFAULT_POSITION
end

--- True while the player has turned the button off.
function MinimapButton.IsHidden()
    local db = settings()
    return db ~= nil and db.hide == true
end

--- True while the button cannot be dragged.
function MinimapButton.IsLocked()
    local db = settings()
    return db ~= nil and db.lock == true
end

--- Shows (true) or hides (false) the button, and saves the choice. Never raises.
function MinimapButton.SetShown(shown)
    local db = settings()
    if not db then
        return
    end
    db.hide = (not shown) or nil
    guarded(function()
        local lib = registeredLibrary(db)
        if lib then
            if shown then
                lib:Show(NAME)
            else
                lib:Hide(NAME)
            end
        end
    end)
end

--- Locks (true) or unlocks (false) the button's position, and saves the choice. Never raises.
function MinimapButton.SetLocked(locked)
    local db = settings()
    if not db then
        return
    end
    db.lock = locked and true or nil
    guarded(function()
        local lib = registeredLibrary(db)
        if lib then
            if locked then
                lib:Lock(NAME)
            else
                lib:Unlock(NAME)
            end
        end
    end)
end

--- Puts the button back at 270 degrees; hide and lock stay. Never raises.
function MinimapButton.Reset()
    local db = settings()
    if not db then
        return
    end
    db.minimapPos = DEFAULT_POSITION
    guarded(function()
        local lib = registeredLibrary(db)
        if lib then
            lib:Refresh(NAME, db)
        end
    end)
end

--- One line for /lbug minimap: "minimap button: shown at 270 degrees".
function MinimapButton.Describe()
    if not MinimapButton.Button() then
        local line = "minimap button: not available"
        if MinimapButton.error then
            line = line .. " (" .. MinimapButton.error .. ")"
        end
        return line .. "."
    end
    if MinimapButton.IsHidden() then
        return "minimap button: hidden."
    end
    local degrees = math.floor(MinimapButton.Angle() + 0.5) % 360
    if MinimapButton.IsLocked() then
        return string.format("minimap button: shown at %d degrees, locked.", degrees)
    end
    return string.format("minimap button: shown at %d degrees.", degrees)
end

--- When the player turned off both the bug button and the minimap button, the line that says how
--- to get either back; nil otherwise. A minimap button that was never made (no LibDBIcon) counts as
--- off, since the player cannot see it either.
function MinimapButton.BothHiddenHint()
    local ok, hint = ns.Capture.Try("the line about hidden buttons", function()
        if ns.Store.Get("button") ~= "never" then
            return nil
        end
        if MinimapButton.IsAvailable() and not MinimapButton.IsHidden() then
            return nil
        end
        if MinimapButton.IsAvailable() then
            return "the bug button and the minimap button are both hidden. "
                .. "/lbug button errors or /lbug minimap show brings one back; /lbug opens the errors."
        end
        return "the bug button is hidden and there is no minimap button. "
            .. "/lbug button errors brings the bug back; /lbug opens the errors."
    end)
    return ok and hint or nil
end

MinimapButton.NAME = NAME
MinimapButton.DEFAULT_POSITION = DEFAULT_POSITION

-- Its own frame, so nothing here can stop Init.lua's login wiring.
local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function()
    MinimapButton.Register()
end)
frame:RegisterEvent("PLAYER_LOGIN")
