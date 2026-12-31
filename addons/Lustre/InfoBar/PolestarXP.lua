-- The XP that Polestar, a guide AddOn, already sends to its party (docs/plan/info-bar.md, Party XP). The only file of
-- the Info Bar that knows its message. We listen and never send one: to Polestar's users we do not exist.
--
-- Polestar (Quests/Party.lua) writes with the prefix "Polestar" to the party, never to a raid, and only once two of its
-- users have met there: "2U|<level>|<XP in percent>|<class>|<race>|<version>". More fields may follow. Anything else is
-- not for us. Should the form change, nothing matches, and the tooltip says "XP not shared" again.
--
--   IB.PolestarXP.On(fn)   fn(sender, level, percent); answers a function that stops listening
local _, ns = ...
if not ns.me then
    return
end

local PREFIX = "Polestar"
local ADDED = { name = "Polestar" }
ns.InfoBar.PolestarXP = ADDED

local ear, told

local function hear(_, _, prefix, text, channel, sender)
    if issecretvalue(prefix) or prefix ~= PREFIX then
        return
    elseif issecretvalue(text) or issecretvalue(channel) or issecretvalue(sender) then
        return
    elseif channel ~= "PARTY" or type(text) ~= "string" or type(sender) ~= "string" then
        return
    end
    local level, percent, rest = string.match(text, "^2U|(%d+)|(%d+)|%d*|%d*(.*)$")
    if not level or #level > 3 or #percent > 3 or rest ~= "" and string.sub(rest, 1, 1) ~= "|" then
        return
    end
    level, percent = tonumber(level), tonumber(percent)
    if level >= 1 and percent <= 100 then
        told(sender, level, percent)
    end
end

function ADDED.On(fn)
    if type(C_ChatInfo) ~= "table" or type(C_ChatInfo.RegisterAddonMessagePrefix) ~= "function" then
        return function() end
    end
    -- Without this the game keeps the messages from us when Polestar is not installed. Asking twice does no harm: the
    -- second one is told that the prefix is known.
    ns.Try(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    local function off()
        ear:UnregisterAllEvents()
    end
    told = ns.Guard("polestarXPError", off)(fn)
    if not ear then
        ear = CreateFrame("Frame")
        ear:SetScript("OnEvent", function(...)
            ns.Try(hear, ...)
        end)
    end
    ear:RegisterEvent("CHAT_MSG_ADDON")
    return off
end
