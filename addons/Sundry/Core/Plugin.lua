-- Registers this AddOn with DaylightUI and sets the fields the other files share. Without a DaylightUI we know
-- it sets nothing and stays quiet: every later file checks ns.me first.
-- ADDON is the folder's name and what other code knows us by. TITLE is the name for people.
local ADDON, ns = ...

local MAJOR, MINOR = 1, 33
local TITLE = "Sundry"
local COLOR = "f6bb0c" -- in DaylightUI's sidebar and in chat: amber 50 of the V2 colors

local DUI = DaylightUI
local API = type(DUI) == "table" and DUI.API
if type(API) ~= "table" or API.major ~= MAJOR or type(API.minor) ~= "number" or API.minor < MINOR then
    return
end

DUI:RegisterPlugin(ADDON, { needs = { MAJOR, MINOR }, color = COLOR })

local me = API.For(ADDON)
ns.ADDON, ns.TITLE, ns.DUI, ns.API, ns.me = ADDON, TITLE, DUI, API, me

local told = {} -- the messages that went to the error handler

--- Hands an error to the game's error handler, where an error catcher shows it. Each message goes once, so code
--- that runs often cannot flood the list (ADR-0117).
function ns.Report(message)
    if not issecretvalue(message) then
        message = tostring(message)
        if told[message] then
            return
        end
        told[message] = true
    end
    pcall(geterrorhandler(), message)
end

local function answer(ok, ...)
    if not ok then
        ns.Report((...))
    end
    return ok, ...
end

--- pcall for this whole AddOn: the same answers, and an error is never lost. Use this, never pcall.
function ns.Try(fn, ...)
    return answer(pcall(fn, ...))
end

ns.broken = {} -- helpers an error of ours stopped, until a reload: id -> the message

--- Wraps the functions of one part. Its first error is reported, stops the part and calls stop(), which puts
--- everything back. After that they do nothing. A helper uses its own helper.Guard (Core/Helpers.lua).
function ns.Guard(part, stop)
    return function(fn)
        return function(...)
            if ns.broken[part] then
                return
            end
            local ok, result = ns.Try(fn, ...)
            if ok then
                return result
            end
            ns.broken[part] = issecretvalue(result) and "secret" or tostring(result)
            ns.Try(stop)
            ns.RefreshPage()
        end
    end
end

--- What the page says when an error of ours stopped a part.
function ns.ErrorWords(what)
    return "An error in "
        .. TITLE
        .. " switched "
        .. what
        .. " off. Your error catcher has the report, such as Lightning Bug (/lbug). Type /reload to turn it on again."
end

--- One of our settings, or its default. Works before login too.
function ns.Get(key)
    return me.Get(ADDON, key)
end

--- Saves one of our settings. False before login.
function ns.Set(key, value)
    return me.Set(ADDON, key, value)
end

--- This character's own value, or nil: what belongs to one character and not to DaylightUI's profile, such as
--- trades. Not at file scope: the game gives us the saved table only after our last file. A table comes as it is, so
--- what you write into it is saved.
function ns.GetOwn(key)
    if type(SundryCharDB) == "table" then
        return SundryCharDB[key]
    end
end

function ns.SetOwn(key, value)
    if type(SundryCharDB) ~= "table" then
        SundryCharDB = {}
    end
    SundryCharDB[key] = value
end

--- True for a number we may compare and add. A secret value never is.
function ns.IsNumber(value)
    return not issecretvalue(value) and type(value) == "number" and value == value
end

--- True for a text we may read, with something in it. A secret value never is.
function ns.IsText(value)
    return not issecretvalue(value) and type(value) == "string" and value ~= ""
end

--- One line in chat, with our name before it in our color.
function ns.Say(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff" .. COLOR .. TITLE .. "|r: " .. text)
end

local refreshing = false

--- Draws our open options page again, once a frame at most.
function ns.RefreshPage()
    if refreshing then
        return
    end
    refreshing = true
    C_Timer.After(0, function()
        refreshing = false
        ns.Try(API.RefreshOptions)
    end)
end
