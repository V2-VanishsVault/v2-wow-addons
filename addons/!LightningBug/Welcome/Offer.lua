-- What Lightning Bug gives the shared window for the welcome, the news and the overlaps (ADR-0198). Its look is that of
-- Lightning Bug's own window: DaylightUI's when that is there, else plain (Look.lua). So it also shows alone.
-- BugGrabber is the one overlap: only one AddOn can hold the game's error handler (ADR-0022, Replace.lua).
-- What was seen is kept in LightningBugDB.welcome. That table is settled only at the login (Store.Adopt): late = true.
local ADDON, ns = ...

local lib = LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
if not lib or not ns.Overview or not ns.WelcomeWords then
    return
end

local Capture, Store, Look, Replace = ns.Capture, ns.Store, ns.Look, ns.Replace
local GOLD = Look.GOLD
local BACKGROUND = { 0.06, 0.06, 0.07, 0.96 }
local SIZES = { small = "sm", body = "base", head = "lg", title = "xl" }

--------------------------------------------------------------------------------------------------------------------
-- The look
--------------------------------------------------------------------------------------------------------------------

local function plainShell(frame)
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(frame)
    back:SetColorTexture(BACKGROUND[1], BACKGROUND[2], BACKGROUND[3], BACKGROUND[4])
    for _, edge in ipairs({
        { "TOPLEFT", "TOPRIGHT", "SetHeight" },
        { "BOTTOMLEFT", "BOTTOMRIGHT", "SetHeight" },
        { "TOPLEFT", "BOTTOMLEFT", "SetWidth" },
        { "TOPRIGHT", "BOTTOMRIGHT", "SetWidth" },
    }) do
        local line = frame:CreateTexture(nil, "BORDER")
        line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)
        line:SetPoint(edge[1])
        line:SetPoint(edge[2])
        line[edge[3]](line, 1)
    end
end

-- A gold X of two lines. No template and no file, so nothing can fail to load.
local function plainClose(parent, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(20, 20)
    for _, ends in ipairs({ { 5, -5, 15, -15 }, { 15, -5, 5, -15 } }) do
        local line = button:CreateLine(nil, "ARTWORK")
        line:SetThickness(2)
        line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
        line:SetStartPoint("TOPLEFT", button, ends[1], ends[2])
        line:SetEndPoint("TOPLEFT", button, ends[3], ends[4])
    end
    button:SetScript("OnClick", onClick)
    return button
end

-- Look.lua's kit under the names that the window uses. plain = not in DaylightUI's look.
local function newKit(plain)
    local own = Look.Kit(not plain and Look.Daylight() or nil)
    if not plain and not own.styled then
        return nil -- no DaylightUI: the window then asks for the plain one
    end
    local kit = {}
    function kit.Skin(frame)
        if own.styled then
            own.need("Skin", frame, { window = true })
        else
            plainShell(frame)
        end
    end
    function kit.Text(parent, size, color)
        return own.Text(parent, SIZES[size], color)
    end
    function kit.Card(frame)
        local back = frame:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints(frame)
        back:SetColorTexture(1, 1, 1, 0.04)
    end
    kit.Rule = own.Rule
    function kit.Label(button, words)
        own.SetLabel(button, words)
        if not own.styled then -- the game's own button does not grow with its words
            local text = button:GetFontString()
            button:SetWidth(math.max(76, math.ceil(text and Look.Measure(text, "GetStringWidth", 0) or 0) + 28))
        end
    end
    function kit.Button(parent, words, onClick, main)
        local button = own.Button(parent, words, onClick, main and "main" or nil, 76)
        kit.Label(button, words)
        return button
    end
    kit.Switch = own.Switch
    function kit.Choice(parent, words, onClick)
        local chip = own.Chip(parent, words, onClick)
        return {
            button = chip.button,
            Set = chip.Set,
            Label = function(label)
                chip.button.text:SetText(label)
                if own.styled then -- a chip of DaylightUI
                    chip.button.FitWidth()
                else
                    chip.button:SetWidth(Look.Measure(chip.button.text, "GetStringWidth", 60) + 20)
                end
            end,
        }
    end
    function kit.Close(parent, onClick)
        return own.styled and own.need("Close", parent, onClick, 20) or plainClose(parent, onClick)
    end
    kit.Paint = own.Paint
    return kit
end

--------------------------------------------------------------------------------------------------------------------
-- The offer
--------------------------------------------------------------------------------------------------------------------

local about = ns.Overview
local offer = {
    form = 1,
    id = ADDON,
    title = "Lightning Bug",
    order = 4,
    icon = Look.BUG_TEXTURE,
    command = "/lbug",
    mascot = { file = about.mascot, right = about.right, width = about.width, height = about.height },
    words = ns.WelcomeWords,
    late = true,
    plain = true,
    Say = ns.Say,
    Kit = newKit,
}

local function outcome(ok, ...)
    if not ok then
        if Look.IsRefusal((...)) then
            Look.NoteFailure((...)) -- a part of DaylightUI's is not as we know it: /lbug status says so
        else
            Capture.Fault("the welcome window", (...))
        end
    end
    return ok, ...
end

--- As Capture.Try, but what DaylightUI refused while the window was made is no error of ours (Look.lua).
function offer.Try(fn, ...)
    return outcome(pcall(fn, ...))
end

function offer.Saved()
    return Store.Data().welcome
end

function offer.Save(db)
    Store.Data().welcome = db
end

--- The saved errors count the sessions, so an older player is known.
function offer.Old()
    return Store.Session() > 1 or ns.tooLarge == true
end

--- While another AddOn blocks it, the cover says so instead of promising anything.
function offer.Cover()
    if Capture.Check() ~= "blocked" then
        return nil
    end
    local words = "Lightning Bug catches no errors yet, because another AddOn does that work now."
    if Replace.CanFix() then
        words = "Lightning Bug catches no errors yet, because BugGrabber does that work now. "
            .. "To choose which one you want, type /lbug overlaps."
    end
    return words
end

function offer.Act(name)
    if name == "test" then
        SlashCmdList.LIGHTNINGBUG("test")
    else
        ns.Window.Show()
        return ns.Window.IsShown()
    end
end

--- A tour goes through the pages of our own window.
function offer.Open(page)
    ns.Window.Open(page)
    return ns.Window.IsShown()
end

function offer.Stage()
    return ns.Window.IsShown() and ns.Window.Frame() or nil
end

--- While our own window is open after that button, the welcome stays away: it would lie over it.
function offer.Away()
    return ns.Window.IsShown()
end

function offer.Can(name)
    return name ~= "test" or Capture.Check() ~= "blocked"
end

-- DaylightUI's setup guide and its options. Without DaylightUI there is nothing to wait for.
function offer.Busy()
    local API = Look.Daylight()
    if API and API.IsSetupShown and API.IsSetupShown() then
        return "setup"
    end
    return API and API.IsOptionsShown and API.IsOptionsShown() and "options" or nil
end

--------------------------------------------------------------------------------------------------------------------
-- BugGrabber
--------------------------------------------------------------------------------------------------------------------

local function answers()
    local saved = Store.Data().welcome
    return type(saved) == "table" and saved or {}
end

-- Turns them off. What Replace.lua says when it cannot is for chat, after our name.
local function turnOff()
    local _, list = Replace.Detect()
    if Replace.TurnOff() then
        return true
    end
    local names = Replace.Names(#list > 0 and list or { "!BugGrabber" })
    return false, "This did not work. Turn off " .. names .. " in the AddOn list, then type /reload."
end

local row = {
    id = "errors:BugGrabber",
    feature = "Catching errors",
    rival = "BugGrabber",
    why = "The game has one place for an AddOn that catches errors, and BugGrabber took it first.",
    quiet = true, -- Init.lua says it at a login
    line = function()
        return "BugGrabber catches the errors now, so Lightning Bug does not."
    end,
    Due = Replace.CanFix,
    Present = function()
        return Replace.pending ~= nil
    end,
    ours = {
        reload = true,
        Use = turnOff,
    },
    theirs = {
        does = "Lightning Bug catches no errors. It still lists what the game blocked, and the game's warnings.",
    },
}
ns.ErrorsRow = row -- Init.lua asks whether its line is still needed

function offer.Overlaps()
    local _, list = Replace.Detect()
    row.ours.does = "BugGrabber goes off for all characters"
        .. (#list > 1 and ", and so does BugSack, which needs it" or "")
        .. ". Then the game reloads. The AddOn list turns "
        .. (#list > 1 and "them" or "it")
        .. " on again."
    return { row }
end

function offer.Answer()
    local answer = answers().answer
    return type(answer) == "table" and answer or nil
end

function offer.Keep(_, answer)
    answers().answer = answer
end

--- Without BugGrabber the answer is over: if it comes back one day, chat says again that it blocks us.
function offer.Forget()
    if not C_AddOns.DoesAddOnExist("!BugGrabber") then
        answers().answer = nil
    end
end

lib.Add(offer)

--- At the login (Init.lua), when the saved table is settled. Later would be too late: after a reload in the first
--- seconds the count of sessions is above 1, and a new player would never see the welcome.
function ns.LoadWelcome()
    offer.Try(lib.Load, offer)
end
