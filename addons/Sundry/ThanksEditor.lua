-- The window in which the player changes the messages of "Thanks for a buff" (Thanks.lua): a list that scrolls, a box
-- for a new one, our list again, a look at one in your own chat, and one step back.
--
--   Editor.Open()   Editor.Hide()   Editor.IsShown()
--   Editor.Draw()   draws it again while it is open: the list changed somewhere else
--
-- It is made at the first click and is a plain window of ours, so it may open and close in a fight. A box is saved with
-- Enter, or when the player goes on to something else in the window; Escape leaves it as it was. An empty box keeps its
-- old words: only the X takes a message out, so that no line moves away under the mouse.
-- Escape without a box closes the window, heard by our own frame, because UISpecialFrames is Blizzard's table. Every
-- other key goes on to the game. The game takes no such setting in a fight, so only the X closes it then.
local _, ns = ...

if not ns.Thanks then
    return
end

local API, me, Thanks = ns.API, ns.me, ns.Thanks
local helper = Thanks.helper
local Editor = {}
Thanks.Editor = Editor

local SAVED, SPOT = "thanksMessages", "thanksWindow"
local WIDE, TALL, PAD = 600, 500, 16
local LINE, BOX, BUTTON = 32, 26, 24
local TOP, FOOT = 92, 112 -- what lies above and below the list
local MOST, LETTERS = 100, 120
local ASKS, TOO_FAST = 3, 0.25 -- seconds: how long a button waits for its second click, and a double click
local ABOUT = "When somebody buffs you, one of these goes to them as a whisper, picked at random. {name} becomes their "
    .. "name, and {buff} the name of the buff. To change a message, click it. Enter saves it."

Editor.MOST = MOST

local frame
local closing = false -- it fades out: for everybody else it is closed already
local armed -- { at } while "Put our list back" waits for its second click
local before -- the list as it was before the last change here, for "Undo"
local known -- the list as this window last saw it: another one means that it changed somewhere else
local removedAt = 0
local news -- what the line at the bottom says in place of the number

local function ink(text, role)
    local c = API.Colors()[role]
    text:SetTextColor(c[1], c[2], c[3])
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Changes
-- ---------------------------------------------------------------------------------------------------------------------

local function save(text, words)
    local was = ns.Get(SAVED)
    if text ~= was then
        before, news, known = was, words, text
        Thanks.Record("button", function()
            ns.Set(SAVED, text)
        end)
    end
    Editor.Draw()
end

-- One message becomes another, or goes (new = nil). Its place may have moved meanwhile.
local function change(place, was, new)
    local list = Thanks.Messages()
    if list[place] ~= was then
        place = nil
        for i, line in ipairs(list) do
            place = place or (line == was and i or nil)
        end
    end
    if place and new then
        list[place] = new
    elseif place then
        table.remove(list, place)
    end
    save(place and table.concat(list, "\n") or ns.Get(SAVED), new and "Saved." or "Taken out.")
end

-- Lets every box go, which saves what was typed into a message.
local function letGo()
    for _, line in ipairs(frame.lines) do
        if line.busy then
            line.box:ClearFocus()
        end
    end
    frame.new:ClearFocus()
end

local function add()
    local text, list = Thanks.Clean(frame.new:GetText()), Thanks.Messages()
    local there = false
    for _, line in ipairs(list) do
        there = there or line == text
    end
    if text == "" then
        frame.new:SetFocus()
        return
    elseif #list >= MOST or there then
        news = there and "This one is in the list already." or "The list is full: " .. MOST .. " is the most."
        Editor.Draw()
        return
    end
    list[#list + 1] = text
    frame.new:SetText("")
    save(table.concat(list, "\n"), "Added.")
    frame.scroll:SetVerticalScroll(math.max(0, frame.list:GetHeight() - frame.scroll:GetHeight()))
    frame.bar.Update()
end

local function putBack()
    if not armed then
        local mine = { at = GetTime() }
        armed = mine
        C_Timer.After(
            ASKS,
            helper.Guard(function()
                if armed == mine then
                    armed = nil
                    Editor.Draw()
                end
            end)
        )
        Editor.Draw()
    elseif GetTime() - armed.at >= TOO_FAST then
        armed = nil
        save(helper.defaults[SAVED], "Our list is back.")
    end
end

local function undo()
    if before then
        local was = before
        save(was, "One step back.")
        before = nil
        Editor.Draw()
    end
end

local function preview()
    local text = Thanks.Preview()
    ns.Say(text and "only you see this. The whisper would be: " .. text or "the list is empty.")
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Escape
-- ---------------------------------------------------------------------------------------------------------------------

local function keys(on)
    if InCombatLockdown() then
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
    if type(SpellIsTargeting) == "function" then
        local aims = SpellIsTargeting()
        if issecretvalue(aims) or aims then
            return true
        end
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
    Editor.Hide()
    C_Timer.After(0, function()
        if not InCombatLockdown() then
            self:SetPropagateKeyboardInput(true)
        end
    end)
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------------------------------------------------

local function newLine(place)
    local line = { was = "", busy = false }
    local top = -(place - 1) * LINE
    local box = API.Input(frame.list, { maxLetters = LETTERS })
    line.box = box
    box:SetHeight(BOX)
    box:SetPoint("TOPLEFT", frame.list, "TOPLEFT", 0, top)
    box:SetPoint("TOPRIGHT", frame.list, "TOPRIGHT", -28, top)
    box:HookScript("OnEditFocusGained", function()
        line.busy, line.cancel = true, false
    end)
    box:SetScript("OnEscapePressed", function()
        line.cancel = true
        box:ClearFocus()
    end)
    box:HookScript(
        "OnEditFocusLost",
        helper.Guard(function()
            line.busy = false
            local was, new = line.was, Thanks.Clean(box:GetText())
            if line.cancel or new == "" or new == was then
                Editor.Draw()
            else
                change(place, was, new)
            end
        end)
    )
    line.remove = API.IconButton(
        frame.list,
        "ui-close.png",
        "Remove",
        helper.Guard(function()
            if GetTime() - removedAt >= TOO_FAST then -- a double click would take out the next one too
                letGo()
                removedAt = GetTime()
                change(place, line.was, nil)
            end
        end),
        16,
        "Takes this message out of the list."
    )
    line.remove:SetPoint("LEFT", box, "RIGHT", 8, 0)
    frame.lines[place] = line
    return line
end

--- Draws it again while it is open. A box in which the player writes keeps its words.
function Editor.Draw()
    if not Editor.IsShown() then
        return
    end
    local saved = ns.Get(SAVED)
    if saved ~= known then -- by DaylightUI's Undo or a reset: one step back from here would be a wrong one
        before, news, known = nil, nil, saved
    end
    local list, ours = Thanks.Messages(), saved == helper.defaults[SAVED]
    for i = 1, math.max(#list, #frame.lines) do
        local line, text = frame.lines[i] or newLine(i), list[i]
        if not line.busy then
            line.was = text or ""
            line.box:SetText(line.was)
            line.box:SetCursorPosition(0) -- else a long one shows its end
        end
        line.box:SetShown(text ~= nil)
        line.remove:SetShown(text ~= nil)
    end
    frame.list:SetHeight(math.max(1, #list * LINE))
    frame.bar.Update()
    frame.empty:SetShown(#list == 0)
    frame.back.text:SetText(armed and "Click again: yours go" or "Put our list back")
    ink(frame.back.text, armed and "WARN" or "TEXT")
    frame.back:SetShown(not ours)
    frame.undo:SetShown(before ~= nil)
    local count = #list == 1 and "1 message." or #list .. " messages."
    local off = ns.Get("thanksWhisper") ~= true and ' "Whisper by itself" is off, so none of them goes out.' or ""
    frame.state:SetText((news and news .. " " or "") .. count .. off)
    ink(frame.state, off ~= "" and "WARN" or "LABEL")
end

local function place()
    local spot = ns.GetOwn(SPOT)
    local there = type(spot) == "table" and ns.IsNumber(spot.x) and ns.IsNumber(spot.y)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", there and spot.x or 0, there and spot.y or 40)
end

local function dropped()
    frame:StopMovingOrSizing()
    local x, y = frame:GetCenter()
    local ux, uy = UIParent:GetWidth() / 2, UIParent:GetHeight() / 2
    if x then
        ns.SetOwn(SPOT, { x = math.floor(x - ux + 0.5), y = math.floor(y - uy + 0.5) })
    end
    place()
end

local function addHead()
    local head = CreateFrame("Frame", nil, frame)
    head:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    head:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -40, -40)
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
            ns.SetOwn(SPOT, nil)
            place()
        end
    end)
    head:SetScript("OnEnter", function(self)
        local c = API.Colors().TEXT
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Drag to move. Right-click puts it back where it was at first.", c[1], c[2], c[3], true)
        GameTooltip:Show()
    end)
    local function leave(self)
        if GameTooltip:IsOwned(self) then
            GameTooltip:Hide()
        end
    end
    head:SetScript("OnLeave", leave)
    head:SetScript("OnHide", leave)
    frame.head = head
end

local function newButton(words, wide, onClick)
    local button = API.Button(frame, words, BUTTON)
    button:SetSize(wide, BUTTON)
    button:SetScript(
        "OnClick",
        helper.Guard(function()
            if onClick ~= add then -- after Add the next one can be typed at once
                letGo()
            end
            onClick()
        end)
    )
    return button
end

local function build()
    frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame.lines = {}
    frame:SetSize(WIDE, TALL)
    frame:SetFrameStrata("DIALOG") -- that of DaylightUI's options, from which it is opened
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:SetScript("OnMouseDown", helper.Guard(letGo))
    frame:SetScript("OnKeyDown", onKey)
    frame:SetScript("OnEvent", function(_, event)
        -- The first comes just before the game takes no more changes.
        keys(event ~= "PLAYER_REGEN_DISABLED" and Editor.IsShown())
    end)
    frame:EnableKeyboard(false)
    API.Skin(frame, { window = true })
    addHead()

    local title = API.Text(frame, "title", "LEFT")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -14)
    title:SetText("Messages for who buffed you")
    ink(title, "TITLE")
    frame.close = API.Close(frame, function()
        Editor.Hide()
    end)
    frame.close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -10)
    local about = API.Text(frame, "small", "LEFT")
    about:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -44)
    about:SetWidth(WIDE - 2 * PAD)
    about:SetWordWrap(true)
    about:SetText(ABOUT)
    ink(about, "LABEL")

    frame.scroll = CreateFrame("ScrollFrame", nil, frame)
    frame.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -TOP)
    frame.scroll:SetSize(WIDE - 2 * PAD - 10, TALL - TOP - FOOT)
    frame.list = CreateFrame("Frame", nil, frame.scroll)
    frame.list:SetSize(WIDE - 2 * PAD - 10, 1)
    frame.scroll:SetScrollChild(frame.list)
    frame.bar = API.Scroll(frame.scroll, { x = 4, step = LINE * 3 })
    frame.empty = API.Text(frame, "small", "LEFT")
    frame.empty:SetPoint("TOPLEFT", frame.scroll, "TOPLEFT", 0, -4)
    frame.empty:SetText("The list is empty, so nothing is whispered.")
    ink(frame.empty, "LABEL")

    frame.new = API.Input(frame, { maxLetters = LETTERS, hint = "Write a new message" })
    frame.new:SetSize(WIDE - 2 * PAD - 88, BOX)
    frame.new:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD, 74)
    frame.new:SetScript("OnEnterPressed", helper.Guard(add))
    frame.add = newButton("Add", 80, add)
    frame.add:SetPoint("LEFT", frame.new, "RIGHT", 8, 0)

    frame.try = newButton("Show one in my chat", 170, preview)
    frame.try:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD, 38)
    frame.undo = newButton("Undo", 80, undo)
    frame.undo:SetPoint("LEFT", frame.try, "RIGHT", 8, 0)
    frame.back = newButton("Put our list back", 170, putBack)
    frame.back:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, 38)
    frame.state = API.Text(frame, "small", "LEFT")
    frame.state:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD, 14)
    frame.state:SetWidth(WIDE - 2 * PAD)
    frame.state:SetWordWrap(false)
    place()
end

-- Fades to an alpha, then calls done. At once when it cannot fade: the window must never stay half closed.
local function fade(to, done)
    local ok, runs = ns.Try(me.Tween, "thanksEditor", frame:GetAlpha(), to, "NORMAL", function(alpha)
        frame:SetAlpha(alpha)
    end, done)
    if not ok or runs == false then
        frame:SetAlpha(to)
        if done then
            done()
        end
    end
end

function Editor.IsShown()
    return frame ~= nil and not closing and frame:IsShown() == true
end

function Editor.Open()
    if not frame then
        build()
    end
    if not Editor.IsShown() then
        armed, before, news = nil, nil, nil
        frame:RegisterEvent("PLAYER_REGEN_DISABLED")
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        frame:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
        if not closing then -- else it turns round where it is
            frame:SetAlpha(0)
            frame.scroll:SetVerticalScroll(0)
        end
        closing = false
        frame:Show()
        fade(1)
        keys(true)
    end
    frame:Raise()
    Editor.Draw()
end

function Editor.Hide()
    if Editor.IsShown() then
        ns.Try(letGo) -- what was typed into a message is kept
        frame:StopMovingOrSizing() -- Escape in the middle of a drag: else it hangs on the mouse when it opens again
        keys(false)
        frame:UnregisterAllEvents()
        armed, closing = nil, true
        fade(0, function()
            if closing then
                closing = false
                frame:Hide()
            end
        end)
    end
end
