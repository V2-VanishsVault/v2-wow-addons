-- An Info Bar item (docs/plan/info-bar.md): Mail. Whether there is new mail, who it is from, and what was still in the
-- mailbox at the last visit. Away from a mailbox the game does not tell how many letters wait.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar
local L = IB.Ledger

local DAY = 86400
local SOON = 3 * DAY

local function clean(value)
    return not issecretvalue(value) and value or nil
end

-- True, false, or nil when the game does not say.
local function hasNew()
    local new = HasNewMail()
    if issecretvalue(new) then
        return nil
    end
    return new and true or false
end

-- What is in the open mailbox, kept with the character: the letters that run out are easily forgotten.
local function look()
    if type(GetInboxNumItems) ~= "function" then
        return
    end
    local shown, all = GetInboxNumItems()
    shown, all = clean(shown), clean(all)
    if type(shown) ~= "number" then
        return
    end
    local money, ends = 0, nil
    for i = 1, shown do
        local _, _, _, _, gold, _, days = GetInboxHeaderInfo(i)
        gold, days = clean(gold), clean(days)
        if type(gold) == "number" then
            money = money + gold
        end
        if type(days) == "number" then
            local at = time() + math.floor(days * DAY)
            ends = math.min(ends or at, at)
        end
    end
    L.Mine().mail = {
        count = type(all) == "number" and math.max(all, shown) or shown,
        money = money,
        ends = ends,
        seen = time(),
    }
end

local function inDays(seconds)
    if seconds <= 0 then
        return "now"
    elseif seconds < DAY then
        return "today"
    end
    local days = math.floor(seconds / DAY)
    return days == 1 and "in 1 day" or string.format("in %d days", days)
end

local function boxRow(name, mail)
    local left = mail.ends and mail.ends - time()
    local words = mail.count == 1 and "1 letter" or mail.count .. " letters"
    return {
        left = name,
        right = words .. (left and ", first runs out " .. inDays(left) or ""),
        rightColor = left and left <= SOON and "WARN" or nil,
        ends = mail.ends or math.huge,
    }
end

IB.Register({
    id = "mail",
    name = "Mail",
    label = "Mail",
    icon = "envelope",
    events = { "UPDATE_PENDING_MAIL", "MAIL_INBOX_UPDATE", "MAIL_CLOSED", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT" },
    event = function(event)
        if event == "MAIL_INBOX_UPDATE" then
            look()
        elseif event == "PLAYER_LOGOUT" then
            L.Mine() -- the gold, which other characters see
            return false
        end
    end,
    defaults = { always = true, tipBox = true },
    options = function()
        return {
            { type = "toggle", key = "always", label = "Always there", desc = "Also shows when there is no new mail." },
            { type = "toggle", key = "tipBox", label = "Tooltip: left in the mailbox" },
        }
    end,
    available = function()
        return type(HasNewMail) == "function"
    end,
    cells = function(get)
        local new = hasNew()
        if new then
            return { { text = "New", color = "GOOD" } }
        elseif get("always") then
            return { { text = new == nil and "?" or "None", dim = true } }
        end
    end,
    tip = function(tip, get)
        local new = hasNew()
        tip:Title("Mail", new and "New mail" or new == false and "No new mail" or nil)
        if new and type(GetLatestThreeSenders) == "function" then
            tip:Head("The newest is from")
            local senders = { GetLatestThreeSenders() }
            for i = 1, 3 do
                -- A name may be secret: it is shown, not looked at.
                if issecretvalue(senders[i]) or senders[i] ~= nil then
                    tip:Row({ left = senders[i] })
                end
            end
        end
        if get("tipBox") then
            local mine, me = L.Mine()
            local rows = {}
            for id, one in pairs(L.Shelf().characters) do
                if id ~= me and one.mail and one.mail.count > 0 then
                    rows[#rows + 1] = boxRow(one.name, one.mail)
                end
            end
            table.sort(rows, function(a, b)
                if a.ends ~= b.ends then
                    return a.ends < b.ends
                end
                return a.left < b.left
            end)
            tip:Head("In the mailbox at the last visit")
            if mine.mail and mine.mail.count > 0 then
                tip:Row(boxRow("You", mine.mail))
                if mine.mail.money > 0 then
                    tip:Row({ left = "Gold in it", right = IB.MoneyText(mine.mail.money) })
                end
            elseif mine.mail then
                tip:Row({ left = "You", right = "empty", dim = true })
            end
            tip:List(rows, 8)
        end
    end,
})
