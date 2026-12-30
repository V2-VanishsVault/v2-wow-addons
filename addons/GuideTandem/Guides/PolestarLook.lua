-- Polestar in DaylightUI's look: a skin made with Polestar's Skin API (Polestar.Theme, API 2). The colors and
-- the font are read each time Polestar asks. The window itself is DaylightUI's own shell on a frame of ours, so
-- a border style from any plugin comes along.
-- The target list is Polestar's own too (QoL/Buttons.lua there): it comes to us through the hook actionButton.
-- Polestar calls our functions under its own pcall and tells no error handler, so ours never raise into it.
local ADDON, ns = ...

local Polestar = ns.Polestar
if not Polestar then
    return
end

local Look = {}
local SWITCH = "look_polestar" -- the setting of our switch (Guides.Parts)
Polestar.guide.look = Look
Look.desc = "Polestar's windows use your DaylightUI colors, font, border and background, "
    .. "and its target list the colors and font. "
    .. "Your own accent and text colors from Polestar stay. "
    .. "Off gives you back the skin you had."

local API, DUI, me, Paint, Controls = ns.API, ns.DUI, ns.me, ns.Paint, Polestar.Controls

local ID = string.lower(ADDON) -- our skin's name in Polestar
-- The parts of the look that can break.
local WINDOWS, CONTROLS, TARGETS = "polestar.windows", "polestar.controls", "polestar.targets"

local SETTING = "ui.skin" -- Polestar's own setting for its skin
local BEFORE = "skinBefore" -- ours: the skin the player had before, in the Polestar profile that has ours now

local on = false -- the switch, as far as we have followed it
local registered = false
local writing = false -- we are writing Polestar's setting
local before -- the same as BEFORE, for this session: DaylightUI may change its own profile. nil = not known
local settings -- Polestar's table of settings in which we put our skin: another profile has another table
local problem -- a line for the page
local handles = {} -- what to let go of when the switch goes off

--------------------------------------------------------------------------------------------------------------------
-- What DaylightUI has now
--------------------------------------------------------------------------------------------------------------------

local plain, over = Paint.Plain, Paint.Over -- solid colors: Polestar judges its texts by them

local function luminance(c)
    return 0.2126 * c[1] + 0.7152 * c[2] + 0.0722 * c[3]
end

-- The far end of a gradient accent, or nil. An internal of DaylightUI.
local function secondAccent()
    local style = DUI.Style
    if not ns.Has(style, "AccentPair") then
        return nil
    end
    local _, high = style.AccentPair()
    if type(high) == "table" and type(high.GetRGB) == "function" then
        high = { high:GetRGB() }
    end
    return plain(high)
end

local function colors()
    local card, text = API.CardColors(), API.Colors()
    local black = { 0, 0, 0 }
    local bg = over(black, card.window) or { 0.06, 0.06, 0.06, 1 }
    local accent = plain({ API.Accent() })
    local tokens = {
        bg = bg,
        panel = over(bg, card.card),
        panelAlt = over(bg, card.control),
        sidebar = over(bg, card.sidebar),
        footer = over(bg, card.sidebar),
        sky = over(bg, card.stage),
        text = plain(text.VALUE),
        textDim = plain(text.TEXT),
        textMuted = plain(text.LABEL),
        windowBorder = over(bg, card.cardEdge),
        accent = accent,
    }
    if accent then
        tokens.onAccent = luminance(accent) > 0.45 and { 0, 0, 0, 1 } or { 1, 1, 1, 1 }
        tokens.accent2 = secondAccent()
    end
    return tokens
end

local function font()
    local path = Paint.Font()
    return path and { regular = path } or nil
end

-- Polestar's resolver. No answer leaves the colors of Polestar's own look.
local function resolve()
    Controls.Forget()
    local ok, tokens = ns.Try(colors)
    local fine, face = ns.Try(font)
    return ok and tokens or nil, fine and face or nil
end

--------------------------------------------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------------------------------------------

local function drawShell(frame, kit)
    local shell = Paint.Shell(frame)
    kit.bare(frame) -- Polestar's own ground, border and shadow away
    shell:Show()
    kit.store(frame).shell = shell -- Polestar hides what is in here when another skin comes
end

local function hideShell(frame)
    local shell = Paint.ShellOf(frame)
    if shell then
        shell:Hide()
    end
end

-- Polestar's painter for its windows. base draws its own look; it stands in for a bare window and for an error.
local function paint(frame, base, kit)
    if ns.broken[WINDOWS] or frame.psBare then
        hideShell(frame)
        return base(frame)
    end
    local ok, err = ns.Try(drawShell, frame, kit)
    if not ok then
        ns.broken[WINDOWS] = tostring(err)
        ns.RefreshPage()
        hideShell(frame)
        return base(frame)
    end
end

local painters = { window = paint, guide = paint, toast = paint }
for kind, painter in pairs(Controls.PAINT) do
    painters[kind] = painter
end

--------------------------------------------------------------------------------------------------------------------
-- The switch
--------------------------------------------------------------------------------------------------------------------

local function inUse()
    local theme = Polestar.Theme()
    return on and theme ~= nil and theme.SkinId() == ID
end
Look.InUse = inUse -- for PolestarMark.lua

--- Called after the look went on or off, or its colors changed. PolestarMark.lua sets it.
function Look.Changed() end

-- Polestar has our skin but does not show it: it found a fault in it, and said so in chat alone.
local function checkFault()
    local theme, polestar = Polestar.Theme()
    if not (theme and on) or polestar.Get(SETTING) ~= ID or theme.SkinId() == ID then
        return
    end
    local info = ns.Has(theme, "SkinInfo") and theme.SkinInfo(ID)
    local why = type(info) == "table" and info.failed or "no reason given"
    problem = "Polestar did not take the look. Your error catcher has the report. Type /reload to try again."
    ns.Report(ns.TITLE .. ": Polestar refused our skin: " .. tostring(why))
    ns.RefreshPage()
end

local refresh = ns.NextFrame(function()
    if inUse() then
        Controls.Forget()
        ns.Try(Polestar.Theme().Refresh)
        checkFault()
        Look.Changed()
    end
end)

Controls.OnBroken = refresh

local function write(polestar, value)
    writing = true
    local ok = ns.Try(polestar.Set, SETTING, value)
    writing = false
    return ok
end

local function playersSkin()
    if before == nil then
        return ns.Get(BEFORE) or nil
    end
    return before or nil
end

-- Polestar keeps the settings of its other profiles in a table of its own. The one just left still has our skin,
-- and so has a copy made of the one in use. Both had, or came from, the skin we remember. Internals of Polestar;
-- without them only the profile in use is looked after. The setups the player saved there hold a skin too.
local function database(polestar)
    local db = ns.Has(polestar, "DB") and polestar.DB()
    return type(db) == "table" and db or {}
end

local function cleanSaved(polestar)
    local db = database(polestar)
    for _, profile in pairs(type(db.profiles) == "table" and db.profiles or {}) do
        local ui = type(profile) == "table" and profile.ui
        if type(ui) == "table" and ui.skin == ID then
            ui.skin = playersSkin()
        end
    end
    for _, setup in pairs(type(db.lookSnapshots) == "table" and db.lookSnapshots or {}) do
        local values = type(setup) == "table" and setup.values
        if type(values) == "table" and values[SETTING] == ID then
            values[SETTING] = playersSkin()
        end
    end
end

-- Many settings changed at once and ours is gone. True when the player brought another skin with a saved setup: the
-- same profile, and a skin that is not the one they had. A reset leaves none, and a setup saved while our look was on
-- has the one they had.
local function broughtSkin(polestar)
    if not settings or database(polestar).settings ~= settings or not ns.Has(polestar, "GetStored") then
        return false
    end
    local now = polestar.GetStored(SETTING)
    return type(now) == "string" and now ~= playersSkin()
end

-- Puts our skin in Polestar's setting and remembers the one that was there.
local function take()
    local theme, polestar = Polestar.Theme()
    if not theme then
        problem = polestar
        return
    end
    problem = nil
    if not registered then
        local ok, done, why = ns.Try(theme.RegisterSkin, ID, {
            api = 2,
            name = ns.TITLE,
            addon = ADDON,
            version = ns.VERSION,
            desc = "The colors, font, border and background of your DaylightUI.",
            base = "polestar",
            resolve = resolve,
            paint = painters,
            hooks = { actionButton = Controls.ActionButton },
            shadow = false, -- DaylightUI's shell has its own
        })
        if not (ok and done) then
            problem = "Polestar did not take the look. Your error catcher has the report."
            if ok then
                ns.Report(ns.TITLE .. ": Polestar refused our skin: " .. tostring(why))
            end
            return
        end
        registered = true
    end
    local now = polestar.Get(SETTING)
    if now ~= ID then
        if ns.Has(polestar, "GetStored") then
            now = polestar.GetStored(SETTING) -- nil while the player never picked one
        end
        before = type(now) == "string" and now or false
        ns.Set(BEFORE, before)
        write(polestar, ID)
    end
    settings = database(polestar).settings
    checkFault()
end

-- Gives the player's own skin back, if ours is still the one picked, in every Polestar profile.
local function giveBack()
    local polestar = Polestar.Find()
    if not polestar then
        return
    end
    if polestar.Get(SETTING) == ID then
        write(polestar, playersSkin())
    end
    ns.Try(cleanSaved, polestar)
end

local takeAgain = ns.NextFrame(function()
    if on then
        take()
    end
end)

local giveBackSoon = ns.NextFrame(function()
    if not on then
        ns.Try(giveBack)
    end
end)

-- Somebody else changed a setting of Polestar's.
local function changed(path)
    if writing or not (path == SETTING or path == "ui" or path == "") then
        return
    end
    local _, polestar = Polestar.Theme()
    if type(polestar) ~= "table" then
        return
    end
    if on and path == "" then
        ns.Try(cleanSaved, polestar) -- first: take() remembers the skin of the next profile
    end
    local ours = polestar.Get(SETTING) == ID
    if on and not ours then
        if path == SETTING or path == "" and broughtSkin(polestar) then -- the player picked another
            ns.Set(SWITCH, false)
            ns.RefreshPage()
        else -- another profile, or a reset: the switch is still on
            takeAgain()
        end
    elseif ours and not ns.Guides.IsOurs(ns.Guides.Get("polestar")) then -- another guide is set up: it stays off
        giveBackSoon()
    elseif ours and not on then -- picked in Polestar's own menu
        ns.Set(SWITCH, true)
        ns.RefreshPage()
    end
end

-- Polestar's saved settings never keep our skin, in no profile and no saved setup: it is put in the profile in use at
-- login, taken out when another profile comes, and at logout. So the player's own choice is there when this AddOn is
-- gone.
local events = nil

local function stop()
    on = false
    for _, handle in ipairs(handles) do
        ns.Try(API.Off, handle)
    end
    handles = {}
    if events then
        events:UnregisterAllEvents()
    end
end

local function start()
    on = true
    local _, polestar = Polestar.Theme()
    if type(polestar) ~= "table" then
        problem = polestar
        return
    end
    handles = { me.On("StyleChanged", refresh), me.On("Login", refresh) }
    if not events then
        events = CreateFrame("Frame")
        events:SetScript("OnEvent", function()
            ns.Try(giveBack)
        end)
        polestar.On("SETTING_CHANGED", function(path)
            ns.Try(changed, path)
        end)
        polestar.On("PROFILES_CHANGED", function() -- a copy or a new profile, with no change of the one in use
            if on then
                ns.Try(cleanSaved, polestar)
            end
        end)
    end
    events:RegisterEvent("PLAYER_LOGOUT")
    take()
end

--- Puts the look on or takes it off.
function Look.Set(want)
    if want == on then
        return
    elseif want then
        ns.Try(start)
    else
        problem = nil
        stop()
        ns.Try(giveBack)
    end
    Look.Changed()
end

--- A line for the page while something is wrong, else nil.
function Look.Status()
    if not on then
        return nil
    elseif ns.broken[WINDOWS] then
        return ns.ErrorWords("the look of the windows")
    elseif ns.broken[CONTROLS] then
        return ns.ErrorWords("the look of the buttons")
    elseif ns.broken[TARGETS] then
        return ns.ErrorWords("the look of the target list")
    end
    return problem
end
