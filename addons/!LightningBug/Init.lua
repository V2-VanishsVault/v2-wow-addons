-- Wiring at load and login. Loads last. Capture.lua and Store.lua already run at file scope; this
-- connects the drain to the button and window, re-checks the handler slot, adopts a saved table
-- that arrived late, and tells the player once per session when Lightning Bug is blocked
-- (ADR-0022). Another AddOn taking over the slot ("displaced") gets no chat line: most such
-- AddOns pass errors on, so /lbug status, the window and the tooltip say it quietly (ADR-0038).
--
-- At PLAYER_LOGIN (every login and /reload, once chat is ready) it prints one line with the
-- version, "Lightning Bug: v1.2.3 loaded. /lbug shows errors." (ADR-0095), unless the player
-- turned it off with /lbug loadmessage off. It comes first, so the blocked line, the only other
-- line Lightning Bug prints at login, follows it and reads as its detail. A development checkout
-- shows "v0.0.0" as it is.
local addonName, ns = ...

local Capture, Store = ns.Capture, ns.Store
local announced = false
local SOUND_DELAY = 2 -- seconds after entering the world, when the loading screen is gone

--- Prints the line with the version, unless the player turned it off. Never raises: a failure
--- here must not stop the login wiring that follows it (the blocked line and the button). A
--- failure is recorded as a problem of Lightning Bug's own (Capture.Fault).
function ns.LoadMessage()
    Capture.Try("the load line", function()
        if Store.Get("loadmessage") then
            ns.Say(string.format("v%s loaded. /lbug shows errors.", tostring(ns.VERSION)))
        end
    end)
end

--- Tells the player once per session that Lightning Bug can't catch errors, and what to do.
function ns.Announce()
    if announced then
        return
    end
    if Capture.mode == "blocked" then
        announced = true
        -- The shared window asks about it some seconds later, or the player wants BugGrabber (ADR-0198).
        local lib = ns.ErrorsRow and LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
        if ns.Replace.CanFix() and lib and lib.Settles(addonName, ns.ErrorsRow) then
            return
        end
        if ns.Replace.CanFix() then
            local _, list = ns.Replace.Detect()
            ns.Say(
                "BugGrabber is blocking Lightning Bug, so Lua errors aren't caught. Type /lbug replace to turn off "
                    .. ns.Replace.Names(list)
                    .. " for every character, or click the bug."
            )
        else
            ns.Say((ns.Replace.Explain()) .. " Click the bug or type /lbug status for more.")
        end
    end
end

--- Called by the drain with the problems it just added for the first time, and how many it met for
--- the first time this session, which counts those known from an earlier one too. The sound comes
--- first, so that nothing after it can keep it away.
function ns.Notify(fresh, count, firsts)
    if firsts > 0 then
        ns.Button.Alert()
    end
    if Store.Get("chat") then
        for i = 1, count do
            local problem = fresh[i]
            ns.Say(
                ns.Text.Display(
                    string.format("new problem from %s: %s", problem.addon or "?", ns.Text.Words(problem.message))
                )
            )
        end
    end
    ns.Button.Update(firsts)
    ns.Window.Refresh()
end

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" then
        if name == addonName and LightningBugDB ~= Store.Data() then
            Store.Adopt(LightningBugDB)
        end
        local _, changed = Capture.Check(name)
        if changed then
            ns.Announce()
        end
    elseif event == "PLAYER_LOGIN" then
        -- This character's and realm's names, so copies made later on another character of the
        -- account still replace them with <me> (ADR-0055).
        Store.RememberNames(ns.Report.CurrentNames())
        Capture.Check(nil, "login")
        if ns.LoadWelcome then -- before the next reload, which would make a new player look like an old one
            ns.LoadWelcome()
        end
        ns.LoadMessage()
        ns.Announce()
        ns.Button.Update(0)
    elseif event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(SOUND_DELAY, function()
            ns.Button.SoundReady()
            ns.Button.CheckMotion() -- an error during loading lit the bug before DaylightUI could be asked
        end)
    elseif event == "PLAYER_LEAVING_WORLD" then
        ns.Button.SoundWait()
    elseif event == "SAVED_VARIABLES_TOO_LARGE" and name == addonName then
        ns.tooLarge = true -- this player is not new (Welcome/Offer.lua)
        ns.Say("the saved errors file was too large to load, so errors won't be saved this session. /lbug clear")
    end
end)
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_LEAVING_WORLD")
frame:RegisterEvent("SAVED_VARIABLES_TOO_LARGE")
