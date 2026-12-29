-- The LibDataBroker-1.1 object (ADR-0100), so broker displays (XIV_Databar Continued, Titan Panel,
-- ChocolateBar and the like) show Lightning Bug. A "data source" named "Lightning Bug": the bug
-- icon, the label "Lightning Bug" and, as its text, this session's errors since the last Clear all
-- (Store.ErrorsSinceClear, the count the button's "errors" mode uses): "0", "1 error", "3 errors".
-- Left-click opens or closes the error window; right-click opens the button's context menu
-- (Button.OpenMenu, ADR-0097) at the display's frame.
--
-- LibStub, CallbackHandler-1.0 and LibDataBroker-1.1 are embedded unmodified in Libs/ and listed in
-- the .toc after Capture.lua, so the error handler is in place before any library code runs. This
-- file is not in the capture path: everything here runs inside pcall, a failure sets
-- Broker.error and is recorded as a problem (Capture.Fault), and the button, window and capture never
-- depend on it. The object is created when this file loads, not at login, so a display
-- that only looks once, when it loads, still finds it.
--
-- The text is updated from Button.Update, which runs after every drain and every Clear all: no
-- polling. Setting it calls the displays' callbacks; when a display raises an error from one, our
-- own handler catches it, that error is counted on the next drain, and the text changes again. To
-- stop that loop, an update during which a new error arrived counts as failed, and after
-- MAX_FAILURES failed updates in a row the text stops following the count for the rest of the
-- session. A successful update starts the count again, so separate one-off display errors in a long
-- session never add up. Once stopped, the tooltip and /lbug status say so (Broker.STOPPED).
local addonName, ns = ...

local Broker = {}
ns.Broker = Broker

local NAME = "Lightning Bug"
local ICON = "Interface\\AddOns\\" .. addonName .. "\\Media\\icon.png"
local MAX_FAILURES = 3
local STOPPED = "The text here stopped updating after repeated errors in a display AddOn."

local failures = 0

local function count()
    return ns.Store.ErrorsSinceClear()
end

--- The text a display shows for `n` errors.
function Broker.Text(n)
    n = n or count()
    if n == 0 then
        return "0"
    elseif n == 1 then
        return "1 error"
    end
    return string.format("%d errors", n)
end

--- Fills a display's tooltip (GameTooltip or its own).
function Broker.FillTooltip(tooltip)
    local n = count()
    tooltip:AddLine(NAME)
    if n == 0 then
        tooltip:AddLine("No errors since login or the last Clear all", 1, 1, 1)
    else
        tooltip:AddLine(string.format("%s since login or the last Clear all", Broker.Text(n)), 1, 1, 1)
    end
    local unread = ns.Store.UnreadCount()
    if unread > 0 then
        tooltip:AddLine(string.format("%d unread", unread), 1, 1, 1)
    end
    if ns.Capture.mode == "blocked" then
        local problem = ns.Replace.Explain()
        tooltip:AddLine(problem, 1, 0.38, 0.38, true)
    end
    if Broker.stopped then
        tooltip:AddLine(STOPPED, 1, 0.38, 0.38, true)
    end
    tooltip:AddLine("Left-click: open errors. Right-click: options.")
end

--- What a click does. `owner` is the display's frame, `mouseButton` "LeftButton" or "RightButton".
function Broker.Click(owner, mouseButton)
    if mouseButton == "RightButton" then
        ns.Button.OpenMenu(owner)
    elseif ns.Window then
        ns.Window.Toggle()
    end
end

local function internalError(err)
    Broker.error = Broker.error or ns.Capture.Readable(err) or "an error with no message"
    ns.Capture.Fault("the broker display", err)
end

--- Creates the data object. Returns it, or nil when LibDataBroker is missing, the name is taken or
--- creating it failed (Broker.error says why).
function Broker.Register()
    if Broker.object then
        return Broker.object
    end
    local ok, result = pcall(function()
        local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
        if not LDB then
            Broker.error = Broker.error or "LibDataBroker-1.1 is not loaded"
            return nil
        end
        return LDB:NewDataObject(NAME, {
            type = "data source",
            label = NAME,
            icon = ICON,
            text = Broker.Text(),
            OnClick = function(owner, mouseButton)
                local clicked, err = pcall(Broker.Click, owner, mouseButton)
                if not clicked then
                    internalError(err)
                end
            end,
            OnTooltipShow = function(tooltip)
                if tooltip and tooltip.AddLine then
                    local filled, err = pcall(Broker.FillTooltip, tooltip)
                    if not filled then
                        internalError(err)
                    end
                end
            end,
        })
    end)
    if not ok then
        internalError(result)
        return nil
    end
    Broker.object = result
    return result
end

--- Sets the object's text to the current count. Never raises.
function Broker.Update()
    local object = Broker.object
    if not object or failures >= MAX_FAILURES then
        return
    end
    local before = ns.Capture.Pending()
    local ok, err = pcall(function()
        object.text = Broker.Text()
    end)
    if not ok then
        internalError(err)
    end
    if not ok or ns.Capture.Pending() > before then
        failures = failures + 1
        Broker.stopped = failures >= MAX_FAILURES
    else
        failures = 0
    end
end

--- A line for /lbug status when the broker object is missing or has stopped updating, else nil.
function Broker.Problem()
    if Broker.stopped then
        local line = "the broker display text stopped updating after repeated errors in a display AddOn"
        if Broker.error then
            line = line .. " (" .. Broker.error .. ")"
        end
        return line .. "."
    elseif not Broker.object and Broker.error then
        return "no broker display object: " .. Broker.error .. "."
    end
    return nil
end

Broker.MAX_FAILURES = MAX_FAILURES
Broker.STOPPED = STOPPED

Broker.Register()
