-- The window of the Info Bar's Activity item: Today and the days before, all people or one of them.
--
--   Window.Toggle(), Window.Open(who), Window.Hide(), Window.IsShown()
--   A.PersonMenu(frame, who, pick)   whisper, invite, mute; pick = "their page" stands there too
--
-- It is made at the first click. It is a plain window of ours: it may open and close in a fight. Escape closes it,
-- heard by our own frame, because UISpecialFrames is Blizzard's table. The game takes no such keys in a fight or under
-- its restrictions, so only the X closes it then.
local _, ns = ...
if not ns.me then
    return
end

local IB, API, me = ns.InfoBar, ns.API, ns.me
local A = IB.Activity
local Window = {}
A.Window = Window

local WIDE, TALL, PAD = 460, 420, 16
local ROW, HEAD = 22, 28
local MOST = 150 -- lines: each is a frame
local DAY = 86400

local frame
local closing = false -- it fades out: for everybody else it is closed already
local page, only = "today", nil -- "today" or "earlier"; one person or nil
local waits -- how often it is drawn again for names of items the game still loads

-- ---------------------------------------------------------------------------------------------
-- What can be done with a person: only ever by a click
-- ---------------------------------------------------------------------------------------------

function A.PersonMenu(owner, who, pick)
    IB.Tip.Hide(owner) -- it would lie over the menu
    GameTooltip:Hide()
    local keys = { "whisper", "invite", "mute" }
    if pick then
        table.insert(keys, 1, "page")
    end
    local words = {
        page = "Show only " .. A.Name(who),
        whisper = "Whisper",
        invite = "Invite to group",
        mute = "Mute in Activity",
    }
    API.Menu(owner, keys, words, nil, function(key)
        if key == "page" then
            Window.Open(who)
        elseif key == "whisper" then
            ChatFrameUtil.SendTell(A.Name(who))
        elseif key == "invite" then
            C_PartyInfo.InviteUnit(A.Name(who))
        else
            if only == who then
                only = nil
            end
            A.Mute(who)
            ns.Say(A.Name(who) .. " no longer shows in Activity. The item's settings can undo that.")
        end
    end, 200)
end

-- ---------------------------------------------------------------------------------------------
-- Escape
-- ---------------------------------------------------------------------------------------------

local function keys(on)
    if not frame or InCombatLockdown() then
        return
    end
    frame:EnableKeyboard(false)
    if on then
        frame:SetPropagateKeyboardInput(true)
        -- If the game did not take that, the frame would swallow every key.
        frame:EnableKeyboard(frame:GetPropagateKeyboardInput() == true)
    end
end

-- A cast, a spell that waits for its target, or a question of the game comes first.
local function gameWantsIt()
    for _, ask in ipairs({ UnitCastingInfo, UnitChannelInfo }) do
        local name = ask("player")
        if issecretvalue(name) or name ~= nil then
            return true
        end
    end
    if type(SpellIsTargeting) == "function" and A.Plain(SpellIsTargeting()) ~= false then
        return true
    end
    local asks = false
    if type(StaticPopup_ForEachShownDialog) == "function" then
        StaticPopup_ForEachShownDialog(function()
            asks = true
        end)
    end
    return asks
end

local function onKey(self, key)
    if key ~= "ESCAPE" or InCombatLockdown() then
        return
    end
    local ok, theirs = ns.Try(gameWantsIt)
    if not ok or theirs then
        return
    end
    self:SetPropagateKeyboardInput(false)
    if self:GetPropagateKeyboardInput() ~= false then
        return -- the game did not take it, and gets the key
    end
    Window.Hide()
    C_Timer.After(0, function()
        if not InCombatLockdown() then
            self:SetPropagateKeyboardInput(true)
        end
    end)
end

-- ---------------------------------------------------------------------------------------------
-- Its lines
-- ---------------------------------------------------------------------------------------------

local function overRow(row)
    local e = row.entry
    if not e then
        return
    end
    API.Light(row.light, true)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if e.k == "loot" or e.k == "craft" then
        GameTooltip:SetItemByID(e.v)
    else
        local c = API.Colors()
        GameTooltip:AddLine(A.Line(e), c.TEXT[1], c.TEXT[2], c.TEXT[3], true)
        for _, name in ipairs(e.names or {}) do
            GameTooltip:AddLine(name, c.VALUE[1], c.VALUE[2], c.VALUE[3])
        end
        if e.names and e.n > #e.names then
            GameTooltip:AddLine(string.format("and %d more", e.n - #e.names), c.OFF[1], c.OFF[2], c.OFF[3])
        end
        if e.away then
            GameTooltip:AddLine("While you were away.", c.LABEL[1], c.LABEL[2], c.LABEL[3])
        end
    end
    GameTooltip:Show()
end

local function newRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.light = row:CreateTexture(nil, "BACKGROUND")
    row.light:SetAllPoints(row)
    row.light:SetColorTexture(1, 1, 1, 0.06)
    row.light:Hide()
    row.mark = row:CreateTexture(nil, "ARTWORK") -- a new one
    row.mark:SetSize(3, 12)
    row.mark:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.right = API.Text(row, "small", "RIGHT")
    row.right:SetPoint("RIGHT", row, "RIGHT", -6, 0)
    row.right:SetWidth(64)
    row.left = API.Text(row, "body", "LEFT")
    row.left:SetPoint("LEFT", row, "LEFT", 8, 0)
    row.left:SetPoint("RIGHT", row.right, "LEFT", -6, 0)
    row.left:SetWordWrap(false)
    row:SetScript("OnEnter", function(self)
        ns.Try(overRow, self)
    end)
    row:SetScript("OnLeave", function(self)
        API.Light(self.light, false)
        GameTooltip:Hide()
    end)
    row:SetScript("OnClick", function(self, button)
        local e = self.entry
        if e and e.who and button == "RightButton" then
            ns.Try(A.PersonMenu, self, e.who, only == nil)
        end
    end)
    return row
end

local function ink(text, color)
    local c = API.Colors()[color]
    text:SetTextColor(c[1], c[2], c[3])
end

local function dayWords(day)
    if day == A.DayOf(time()) then
        return "Today"
    elseif day == A.DayOf(time() - DAY) then
        return "Yesterday"
    end
    return nil
end

-- The lines of this page: headings { head = "Yesterday" } and { entry = e }; how many there are more.
local function lines()
    local out, today, last, more = {}, A.DayOf(time()), nil, 0
    for _, e in ipairs(A.Feed()) do
        local day = A.DayOf(e.at)
        if (day == today) == (page == "today") and (not only or e.who == only) then
            if #out >= MOST then
                more = more + 1
            else
                if page ~= "today" and day ~= last then
                    out[#out + 1] = { head = dayWords(day) or date("%A, %B %d", e.at) }
                    last = day
                end
                out[#out + 1] = { entry = e }
            end
        end
    end
    return out, more
end

local EMPTY = {
    today = "Nothing yet today. Level-ups, new members and more show up here.",
    earlier = "Nothing from the days before.",
}

local function draw()
    if not frame then
        return
    end
    for id, tab in pairs(frame.tabs) do
        tab.Pick(id == page)
    end
    frame.person.text:SetText(only and A.Name(only) or "Everyone")
    local list, more = lines()
    local y = 0
    local width = WIDE - 2 * PAD - 10
    for i, line in ipairs(list) do
        local row = frame.rows[i] or newRow(frame.list)
        frame.rows[i] = row
        row.entry = line.entry
        row:SetHeight(line.head and HEAD or ROW)
        row:SetWidth(width)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", frame.list, "TOPLEFT", 0, -y)
        row.light:Hide()
        if line.head then
            row.mark:Hide()
            row.left:SetText(line.head)
            row.right:SetText("")
            ink(row.left, "TITLE")
        else
            local e = line.entry
            row.mark:SetShown(e.s > frame.seen)
            row.mark:SetColorTexture(API.Accent())
            row.left:SetText(A.Line(e))
            row.right:SetText(page == "today" and A.Age(time() - e.at) or date("%H:%M", e.at))
            ink(row.left, "TEXT")
            ink(row.right, "LABEL")
        end
        row:Show()
        y = y + (line.head and HEAD or ROW)
    end
    for i = #list + 1, #frame.rows do
        frame.rows[i].entry = nil
        frame.rows[i]:Hide()
    end
    local words = more > 0 and string.format("and %d more. Pick a person to see them.", more)
        or not list[1] and EMPTY[page]
        or ""
    frame.note:SetText(words)
    frame.note:ClearAllPoints()
    frame.note:SetPoint("TOPLEFT", frame.list, "TOPLEFT", 8, -(y + 8))
    frame.list:SetSize(width, math.max(1, y + (words ~= "" and 48 or 0)))
    frame.bar.Update()
    frame.state:SetText(A.Sources.State() or "")
end

-- Names of items may come a moment later.
local function again()
    if waits and waits > 0 then
        waits = waits - 1
        C_Timer.After(1.2, function()
            if Window.IsShown() then
                ns.Try(draw)
                again()
            end
        end)
    end
end

-- ---------------------------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------------------------

local function place()
    local spot = A.Shelf().window or { x = 0, y = 60 }
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", spot.x, spot.y)
end

local function dropped()
    frame:StopMovingOrSizing()
    local x, y = frame:GetCenter()
    local ux, uy = UIParent:GetCenter()
    if x and ux then
        A.Shelf().window = { x = math.floor(x - ux + 0.5), y = math.floor(y - uy + 0.5) }
    end
    place()
end

-- The strip with the title: what moves the window, and a right-click puts it back.
local function addHead()
    local head = CreateFrame("Frame", nil, frame)
    frame.head = head
    head:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    head:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -40, -38)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    head:SetScript("OnDragStop", function()
        ns.Try(dropped)
    end)
    head:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            A.Shelf().window = nil
            place()
        end
    end)
    head:SetScript("OnEnter", function(self)
        local c = API.Colors().TEXT
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Drag to move. Right-click puts it back where it was at first.", c[1], c[2], c[3], true)
        GameTooltip:Show()
    end)
    head:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function personMenu(self)
    local order, words = { "all" }, { all = "Everyone" }
    for i, one in ipairs(A.People()) do
        if i > 30 then
            break
        end
        order[#order + 1] = one.who
        words[one.who] = string.format("%s  %d", A.Name(one.who), one.n)
    end
    API.Menu(self, order, words, only or "all", function(key)
        only = key ~= "all" and key or nil
        frame.scroll:SetVerticalScroll(0)
        draw()
    end, 200)
end

local function tab(id, label)
    local one = API.Tab(frame, label)
    one:SetSize(80, 24)
    one:SetScript("OnClick", function()
        page = id
        frame.scroll:SetVerticalScroll(0)
        ns.Try(draw)
    end)
    frame.tabs[id] = one
    return one
end

local function build()
    frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame.rows, frame.tabs, frame.seen = {}, {}, 0
    frame:SetSize(WIDE, TALL)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function()
        ns.Try(dropped)
    end)
    frame:SetScript("OnKeyDown", onKey)
    frame:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            keys(false) -- just before the game takes no more changes
        else
            keys(frame:IsShown())
        end
    end)
    frame:EnableKeyboard(false)
    API.Skin(frame, { window = true })
    addHead()
    local title = API.Text(frame, "title", "LEFT")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -14)
    title:SetText("Activity")
    API.Close(frame, function()
        Window.Hide()
    end):SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -10)
    tab("today", "Today"):SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -42)
    tab("earlier", "Earlier"):SetPoint("LEFT", frame.tabs.today, "RIGHT", 8, 0)
    frame.person = API.Button(frame, "", 24)
    frame.person:SetSize(170, 24)
    frame.person:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -42)
    frame.person:SetScript("OnClick", function(self)
        ns.Try(personMenu, self)
    end)
    frame.state = API.Text(frame, "small", "LEFT")
    frame.state:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD, 12)
    frame.state:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, 12)
    frame.state:SetWordWrap(true)
    ink(frame.state, "WARN")
    frame.scroll = CreateFrame("ScrollFrame", nil, frame)
    frame.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -76)
    frame.scroll:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD - 10, 44)
    frame.list = CreateFrame("Frame", nil, frame.scroll)
    frame.list:SetSize(1, 1)
    frame.scroll:SetScrollChild(frame.list)
    frame.bar = API.Scroll(frame.scroll, { x = 4, step = ROW * 3 })
    frame.note = API.Text(frame.list, "small", "LEFT")
    frame.note:SetWidth(WIDE - 2 * PAD - 30)
    frame.note:SetWordWrap(true)
    ink(frame.note, "OFF")
    place()
end

function Window.IsShown()
    return frame ~= nil and not closing and frame:IsShown() == true
end

-- Fades to an alpha, then calls done. At once while DaylightUI's Motion effects is off, or when it cannot fade: the
-- window must never stay unseen, or half closed.
local function fade(to, speed, done)
    local ok, runs = ns.Try(me.Tween, frame, frame:GetAlpha(), to, speed, function(alpha)
        frame:SetAlpha(alpha)
    end, done)
    if not ok or runs == false then
        frame:SetAlpha(to)
        if done then
            done()
        end
    end
end

--- Opens it, for one person or for all.
function Window.Open(who)
    if not frame then
        build()
    end
    local was = Window.IsShown()
    only = who
    if who then
        page = "today"
        local list = lines()
        if not list[1] then
            page = "earlier"
        end
    end
    if not was then
        -- What is new keeps its mark until the window closes, though it counts as seen from now on.
        local least
        for _, e in ipairs(A.Feed()) do
            if A.IsNew(e) and (not least or e.s < least) then
                least = e.s
            end
        end
        frame.seen = least and least - 1 or A.Shelf().seq
        waits = 3
        frame:RegisterEvent("PLAYER_REGEN_DISABLED")
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        frame:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
        if not closing then -- else it turns round where it is
            frame:SetAlpha(0)
        end
        closing = false
        frame:Show()
        frame:Raise()
        fade(1, "NORMAL")
        keys(true)
    end
    frame.scroll:SetVerticalScroll(0)
    draw()
    A.Look()
    again()
end

function Window.Hide()
    if Window.IsShown() then
        keys(false)
        frame:UnregisterAllEvents()
        only, page, closing = nil, "today", true
        fade(0, "NORMAL", function()
            closing = false
            frame:Hide()
        end)
    end
end

function Window.Toggle()
    if Window.IsShown() then
        Window.Hide()
    else
        Window.Open()
    end
end

--- Draws it again, when it is open. What comes in meanwhile is seen at once.
function Window.Refresh()
    if Window.IsShown() then
        draw()
        A.Look()
    end
end
