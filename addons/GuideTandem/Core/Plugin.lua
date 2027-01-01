-- Registers this AddOn with DaylightUI and sets the fields the other files share. Without a DaylightUI we know
-- it sets nothing and stays quiet: every later file checks ns.me first.
-- ADDON is the folder's name and what other code knows us by. TITLE is the name for people.
local ADDON, ns = ...

local MAJOR, MINOR = 1, 33
local TITLE = "Guide Tandem"
local COLOR = "23cede" -- in DaylightUI's sidebar and in chat: teal 50 of the V2 colors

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

ns.broken = {} -- parts an error of ours stopped, until a reload: part -> the message

--- Wraps the functions of one part. Its first error is reported, stops the part and calls stop(), which puts
--- everything back. After that they do nothing. part is the part's name, or a function that gives it: nil runs nothing.
function ns.Guard(part, stop)
    return function(fn)
        return function(...)
            local name = part
            if type(part) == "function" then
                name = part()
            end
            if name == nil or ns.broken[name] then
                return
            end
            local ok, result = ns.Try(fn, ...)
            if ok then
                return result
            end
            ns.broken[name] = tostring(result)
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

--- True for a number we may compare and add. A secret value never is.
function ns.IsNumber(value)
    return not issecretvalue(value) and type(value) == "number" and value == value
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

--- A function that runs fn in the next frame, once however often it is called before that.
function ns.NextFrame(fn)
    local waiting = false
    return function()
        if waiting then
            return
        end
        waiting = true
        C_Timer.After(0, function()
            waiting = false
            fn()
        end)
    end
end

local waiting, fightEnds = {}, nil -- what waits for the end of a fight: name -> what to run

--- Runs fn now, or once when the fight ends. In a fight nothing the player asks of us acts (ADR-0122). A newer call
--- with the same name takes the older one's place.
function ns.AfterFight(name, fn)
    if not InCombatLockdown() then
        waiting[name] = nil
        ns.Try(fn)
        return
    end
    waiting[name] = fn
    if not fightEnds then
        fightEnds = CreateFrame("Frame")
        fightEnds:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            local now = waiting
            waiting = {}
            for _, run in pairs(now) do
                ns.Try(run)
            end
            ns.RefreshPage()
        end)
    end
    fightEnds:RegisterEvent("PLAYER_REGEN_ENABLED")
    ns.RefreshPage()
end

--- Looks for something that comes late and tells nobody: once a second, for so many seconds at most. check() gives a
--- true answer when it is there; done(found) runs once, at the end. Gives a function that stops looking.
function ns.Await(check, seconds, done)
    local left, ticker = seconds, nil
    ticker = C_Timer.NewTicker(1, function()
        left = left - 1
        local ok, found = ns.Try(check)
        if not ok or found or left <= 0 then
            ticker:Cancel()
            ns.Try(done, ok and found and true or false)
        end
    end)
    return function()
        ticker:Cancel()
    end
end

--- True when tbl is a table and has all these functions.
function ns.Has(tbl, ...)
    if type(tbl) ~= "table" then
        return false
    end
    for i = 1, select("#", ...) do
        if type(tbl[select(i, ...)]) ~= "function" then
            return false
        end
    end
    return true
end

--- True for a frame we may touch.
function ns.IsFrame(value)
    return ns.Has(value, "GetParent", "IsShown", "IsForbidden") and not value:IsForbidden()
end

--- False while the game keeps us from showing, hiding, moving and sizing this frame: a protected one, in a fight.
function ns.MayMove(frame)
    return not InCombatLockdown() or not frame:IsProtected()
end

--- True while that AddOn runs. name is its folder's.
function ns.IsLoaded(name)
    return C_AddOns.IsAddOnLoaded(name) == true
end
