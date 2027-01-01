-- The game's settings (CVars, short for console variables): every name, its value, its default and the game's help.
-- Only read, never changed: no call here sets one. Nothing is saved.
--
-- Some settings hold an account, a realm or a character. A name that sounds like it is left out before its value is
-- read, and every text that shows has the player's names taken out. Research 43: 1,868 commands listed in 5 ms,
-- 1,761 settings read in 9 ms, none secret.
--
-- Who changed a setting is not known: watching needs a hook on C_CVar.SetCVar, and its test in the game is open
-- (probe 4 in docs/plan/lightning-bug.md).
local _, ns = ...

local CVars = {}
ns.CVars = CVars

local Capture, Text = ns.Capture, ns.Text
local readable = Capture.Readable

local MAX_VALUE = 200 -- bytes: the game packs whole tables into some settings
local MAX_RESET = 100
local CUT = " ... (cut)"

-- In small letters, anywhere in a name.
local PRIVATE = { "account", "realm", "character", "guid", "email", "login", "password", "token", "portal", "bnet" }

function CVars.IsPrivate(name)
    name = string.lower(name)
    for _, word in ipairs(PRIVATE) do
        if string.find(name, word, 1, true) then
            return true
        end
    end
    return false
end

--- Whether two values are the same: "1" and "1.0" are.
function CVars.Same(a, b)
    if a == b then
        return true
    end
    local x, y = tonumber(a), tonumber(b)
    return x ~= nil and x == y
end

-- A value for the page: names out first, so that none is left cut in half. Most are numbers and hold none.
local function shown(value, names)
    if tonumber(value) then
        return value
    end
    local text = Text.Scrub(Text.Escape(value), names)
    return #text > MAX_VALUE and ns.Report.Cut(text, MAX_VALUE) .. CUT or text
end

--- What to type in chat to put a setting back, or nil: not when only the game may change it, and not for a default
--- that is empty or more than one plain word, because we do not know how the console reads those.
function CVars.ResetLine(setting)
    local default = setting.reset
    -- An AddOn may have made this setting, and the line must do one thing only.
    local plain = string.find(setting.name, "^[%w_%.%-]+$") ~= nil
    if setting.locked or setting.readOnly or setting.secure or not default or not plain then
        return nil
    end
    return "/console " .. setting.name .. " " .. default
end

--- The game's words about a setting, without the player's names, or nil.
function CVars.Help(setting)
    return setting.help and Text.Scrub(Text.Escape(setting.help), ns.Report.Names()) or nil
end

local function read(name, help, names)
    -- A question: the client may refuse a name. Those are counted, and the page says how many.
    local ok, value, default, account, character, locked, secure, readOnly = pcall(C_CVar.GetCVarInfo, name)
    if not ok then
        return nil
    end
    local hidden = Capture.IsSecret(value) or Capture.IsSecret(default)
    value, default = readable(value), readable(default)
    if not hidden and not value then
        return nil -- the client knows the name and no value
    end
    local function yes(flag)
        return not Capture.IsSecret(flag) and flag == true
    end
    local plain = default and #default <= MAX_RESET and string.find(default, "^[%w%.%-_,:/+#]+$") ~= nil
    return {
        name = name,
        help = help ~= "" and help or nil,
        value = hidden and "hidden" or shown(value, names),
        default = hidden and "hidden" or default and shown(default, names) or nil,
        reset = not hidden and plain and default or nil,
        differs = not hidden and default ~= nil and not CVars.Same(value, default),
        account = yes(account),
        character = yes(character),
        locked = yes(locked),
        secure = yes(secure),
        readOnly = yes(readOnly),
    }
end

--- Reads all settings in slices. Calls done(result, run) once: result is { settings (by name), private, refused }:
--- how many were left out for their name, and how many the game gave no value for; nil when reading failed.
--- Returns the run (Slices.Run), to stop it.
function CVars.Read(done)
    local commands, at, names, seen = nil, 0, nil, {}
    local result = { settings = {}, private = 0, refused = 0 }
    local function step()
        if not commands then
            commands, names = ConsoleGetAllCommands(), ns.Report.Names()
            return false
        end
        at = at + 1
        local command = commands[at]
        if not command then
            table.sort(result.settings, function(a, b)
                return string.lower(a.name) < string.lower(b.name)
            end)
            return true
        end
        local name = readable(command.command)
        if command.commandType ~= Enum.ConsoleCommandType.Cvar or not name or seen[name] then
            return false
        end
        seen[name] = true
        if CVars.IsPrivate(name) then
            result.private = result.private + 1
            return false
        end
        local setting = read(name, readable(command.help), names)
        if setting then
            result.settings[#result.settings + 1] = setting
        else
            result.refused = result.refused + 1
        end
        return false
    end
    return ns.Slices.Run("reading the game's settings", step, function(finished, run)
        done(finished and result or nil, run)
    end)
end
