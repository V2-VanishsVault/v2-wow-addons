-- DaylightUI's banners for a new level, a new zone and a reputation, in a style of ours (docs/plan/lustre.md, "Banners
-- and scenes", ADR-0142). DaylightUI goes on deciding when each plays, in what order, where and for how long: its own
-- banner plays as always, but on a holder that is see-through, and ours plays on the same spot. When its banner is
-- over, or anything of ours fails, the holder is as it was.
--
--   ns.Banners.PARTS            { id, label, module, key } for "level", "zone" and "rep"
--   ns.Banners.Get(key)         a setting under banners
--   ns.Banners.Look(id)         what Styles.Look takes
--   ns.Banners.Works(id)        whether this DaylightUI has all we need for it
--   ns.Banners.Missing(id)      true once a banner played without a piece we look for
--   ns.Banners.HeldBy(id)       the name of the plugin that shows it instead (DaylightAurora's Presence), or nil
--   ns.Banners.Preview(id)      plays DaylightUI's own preview, in the style picked
--   ns.Banners.Quiet("zone", want)   while want is set, a zone banner is there but not seen, DaylightUI's or ours
--                               (Flights/, "Only one greeting"). want: true, a function(zone, sub) that says it for
--                               each, or nil. One that is under way goes on unseen. The flag works with no style picked
--   ns.Banners.Quieted(id)      what was given there
--   ns.Banners.Hushed(id)       whether a banner plays unseen now
--   ns.Banners.Showing()       whether a banner of ours is on the screen, also one that is fading
--   ns.Banners.Unsaid(id)       the last zone that want = true kept unseen, once, or nil
--
-- All of this leans on tables and frames DaylightUI keeps for itself. Each function, frame and text is looked at before
-- it is used, and DaylightUI's look stays when one is missing. With no style picked there is no hook and no frame, but
-- for the zone banner while Quiet is set.
local _, ns = ...
if not ns.me then
    return
end

local API, me = ns.API, ns.me
local Kit, Styles = ns.BannerKit, ns.BannerStyles
local Banners = {}
ns.Banners = Banners

local QOL = "QoL"
-- DaylightUI's own times (its Motion.lua), and how long each banner stays when its table does not say.
local SLOW, NORMAL, CLOSE = 0.4, 0.2, 0.3
local LONE = 0.74 -- the size of a subzone that shows alone
local BUSY = 0.8 -- the most of its time a banner may spend on coming and going, whatever its speed
local LATE = 1.5 -- seconds after which we no longer wait for DaylightUI to say that its banner is over

Banners.PARTS = {
    { id = "level", label = "Level up", module = "LevelUp", key = "levelUp", frame = "DaylightUILevelUp" },
    { id = "zone", label = "New zone", module = "ZoneTitle", key = "zoneTitle", frame = "DaylightUIZoneTitle" },
    { id = "rep", label = "Reputation", module = "RepBanner", key = "repBanner", frame = "DaylightUIRepBanner" },
}
local LEVEL_WORD = _G.LEVEL or "Level" -- the game's word
-- The functions we follow, and the texts we take, of each.
local CALLS = { level = { "Play" }, zone = { "Play", "Sub", "Stop" }, rep = { "StandingName", "Stop" } }
local TEXTS = {
    level = { "label", "new", "gains", "talents" },
    zone = { "name", "sub", "pvp" },
    rep = { "standing", "faction" },
}

local BY_ID = {}
for _, part in ipairs(Banners.PARTS) do
    BY_ID[part.id] = part
end

local hooks = {} -- id -> our hooks on its table
local made = {} -- id -> the banner we made
local shows = {} -- id -> { o, holder, theirs, timers } while ours is up
-- A frame of DaylightUI's -> true: it has our script. A script stays, and does nothing while ours is off.
local watched = {}
local missing = {}
local quiet, unsaid = {}, {}
local hushed = {} -- id -> { holder } while DaylightUI's plays and nobody sees it
local loggedIn = false

function Banners.Get(key)
    return ns.Get("banners." .. key)
end
local get = Banners.Get

function Banners.Look(id)
    local set = {}
    for name in pairs(ns.Default("banners." .. id)) do
        set[name] = get(id .. "." .. name)
    end
    return set
end

local function tableOf(id)
    return ns.Internal(QOL, BY_ID[id].module)
end

function Banners.Works(id)
    local part = tableOf(id)
    if not part or type(me.Hook) ~= "function" or type(me.Unhook) ~= "function" then
        return false
    end
    for _, name in ipairs(CALLS[id]) do
        if type(part[name]) ~= "function" then
            return false
        end
    end
    return true
end

function Banners.Missing(id)
    return missing[id] == true
end

function Banners.HeldBy(id)
    if API.GetSetting(QOL, BY_ID[id].key) ~= false then
        return nil
    end
    local info = type(API.SettingInfo) == "function" and API.SettingInfo(QOL, BY_ID[id].key)
    local name = type(info) == "table" and info.heldBy
    return type(name) == "string" and name or nil
end

-- ---------------------------------------------------------------------------------------------
-- One show
-- ---------------------------------------------------------------------------------------------

-- Gives DaylightUI its place back. Ours may still be fading.
local function release(id)
    local show = shows[id]
    if show then
        shows[id] = nil
        show.holder:SetAlpha(1) -- first, whatever comes after
        for _, timer in ipairs(show.timers) do
            timer:Cancel()
        end
    end
end

-- The end of one that nobody saw.
local function unhush(id)
    local one = hushed[id]
    if one then
        hushed[id] = nil
        one.holder:SetAlpha(1)
    end
end

local function drop(id)
    release(id)
    if made[id] then
        Kit.Hide(made[id])
    end
end

local function stopAll()
    for id, list in pairs(hooks) do
        hooks[id] = nil
        for _, handle in ipairs(list) do
            me.Unhook(handle)
        end
    end
    for _, part in ipairs(Banners.PARTS) do
        drop(part.id)
        unhush(part.id)
    end
end
local guard = ns.Guard("bannersError", stopAll)

-- Its frame and the holder that places it, when both are as we know them; else nil.
local function framesOf(id)
    local name = BY_ID[id].frame
    local theirs, holder = _G[name], _G[name .. "Holder"]
    if type(theirs) ~= "table" or type(holder) ~= "table" or type(theirs.GetParent) ~= "function" then
        return nil
    elseif theirs:IsForbidden() or holder:IsForbidden() or theirs:GetParent() ~= holder then
        return nil
    end
    for _, key in ipairs(TEXTS[id]) do
        if type(theirs[key]) ~= "table" or type(theirs[key].GetText) ~= "function" then
            return nil
        end
    end
    local bar = theirs.bar
    if id == "rep" and (type(bar) ~= "table" or type(bar.GetValue) ~= "function" or not bar.HookScript) then
        return nil
    end
    return theirs, holder
end

-- Their banner is over, or another one took its place.
local hidden = guard(function(id, theirs)
    if theirs:IsShown() then
        return -- only the whole interface is hidden
    end
    unhush(id)
    local show = shows[id]
    if show and show.theirs == theirs then
        release(id)
        Kit.Leave(show.o, API.MotionOn(), true)
    end
end)

local filled = guard(function(value)
    if shows.rep then
        Styles.Fill(shows.rep.o, value)
    end
end)

local function watch(id, theirs)
    if watched[theirs] then
        return
    end
    watched[theirs] = true
    theirs:HookScript("OnHide", function(self)
        hidden(id, self)
    end)
    if id == "rep" then
        theirs.bar:HookScript("OnValueChanged", function(_, value)
            filled(value)
        end)
    end
end

-- The banner in the style picked. It is made anew for another style; the old one is hidden for good.
local function bannerFor(id, style)
    local o = made[id]
    if not o or o.style ~= style then
        if o then
            Kit.Hide(o)
        end
        o = Styles.New(UIParent, id, style.id)
        o.frame:SetFrameStrata("HIGH") -- as DaylightUI's own
        -- Theirs may have ended while the whole interface was hidden: then it told nobody.
        o.frame:SetScript(
            "OnShow",
            guard(function()
                local show = shows[id]
                if show and show.o == o and not show.theirs:IsShown() then
                    drop(id)
                end
            end)
        )
        made[id] = o
    end
    return o
end

-- Plays ours over theirs. seconds = until theirs is gone. smaller = a part of its size.
local function play(id, words, seconds, smaller)
    local style = Styles.Find(get(id .. ".style"))
    local theirs, holder = framesOf(id)
    missing[id] = style ~= nil and theirs == nil
    release(id)
    unhush(id)
    if not style or not theirs or not theirs:IsShown() then
        return
    end
    watch(id, theirs)
    local look, o = Banners.Look(id), bannerFor(id, style)
    local font, _, flags = theirs[TEXTS[id][1]]:GetFont() -- the player's
    words.font, words.flags = font or STANDARD_TEXT_FONT, flags
    Styles.Look(o, look)
    -- A subzone shows for two seconds in all. A slow banner has to be faster then, or it goes before it can be read.
    Kit.Speed(o, math.max(look.speed, look.speed * (o.comes + o.goes) / (BUSY * seconds)))
    Styles.Words(o, words)
    o.frame:ClearAllPoints()
    o.frame:SetPoint("CENTER", holder, "CENTER", 0, 0)
    local scale = holder:GetEffectiveScale() / UIParent:GetEffectiveScale() -- the player's, from the unlock mode
    o.frame:SetScale(scale * look.size * (smaller or 1))
    local show = { o = o, holder = holder, theirs = theirs, timers = {} }
    shows[id] = show
    holder:SetAlpha(0)
    if id == "rep" then
        Styles.Fill(o, theirs.bar:GetValue())
    end
    local moves = API.MotionOn()
    Kit.Enter(o, moves)
    local function after(wait, fn)
        show.timers[#show.timers + 1] = C_Timer.NewTimer(
            wait,
            guard(function()
                if shows[id] == show then
                    fn()
                end
            end)
        )
    end
    if moves then
        after(math.max(o.comes, seconds - o.goes), function()
            Kit.Leave(o, API.MotionOn())
        end)
    end
    -- Their frame says when it is over, and that ends ours. This is for the case that it never does.
    after(seconds + LATE, function()
        drop(id)
    end)
end

local function number(value, otherwise)
    return type(value) == "number" and not issecretvalue(value) and value or otherwise
end

-- A text of theirs as it is, secret or not. Only the setters get it.
local function textOf(theirs, key)
    return theirs[key]:GetText()
end

-- The color of a text, or nil when there is none to read.
local function colorOf(text)
    local r, g, b = text:GetTextColor()
    if issecretvalue(r) or issecretvalue(g) or issecretvalue(b) or type(r) ~= "number" then
        return nil
    end
    return { r, g, b }
end

local function upper(text)
    local change = type(ns.DUI.Style) == "table" and ns.DUI.Style.Upper
    return type(change) == "function" and change(text) or text
end

local function empty(text)
    return not issecretvalue(text) and (text == nil or text == "")
end

local function playLevel(level)
    local theirs = framesOf("level")
    local plain = type(level) == "number" and not issecretvalue(level)
    if theirs and (not plain or not theirs:IsShown()) then
        return
    end
    play("level", theirs and {
        label = upper(LEVEL_WORD),
        number = tostring(level),
        gains = textOf(theirs, "gains"),
        talents = textOf(theirs, "talents"),
    } or {}, number(tableOf("level").HOLD, 6.6) + SLOW)
end

local function muted(id, ...)
    local want = quiet[id]
    if type(want) == "function" then
        return want(...) == true
    end
    return want == true
end

-- DaylightUI's plays on, and counts as shown, but nobody sees it. Nor ours, which may be up from the one before.
local function hush(id, seconds)
    local theirs, holder = framesOf(id)
    if not theirs or not theirs:IsShown() then
        return
    end
    watch(id, theirs)
    if shows[id] then
        Kit.Leave(shows[id].o, API.MotionOn(), true)
        release(id)
    end
    local one = { holder = holder }
    hushed[id] = one
    holder:SetAlpha(0)
    C_Timer.After(
        seconds + LATE,
        guard(function() -- for the case that it never says that it is over
            if hushed[id] == one then
                unhush(id)
            end
        end)
    )
end

local function playZone(zone, sub)
    local theirs = framesOf("zone")
    if type(zone) ~= "string" or issecretvalue(zone) or zone == "" then
        return
    end
    local hold = number(API.GetSetting(QOL, "zoneTitleHold"), number(tableOf("zone").HOLD, 2.5))
    if muted("zone", zone, sub) then
        unsaid.zone = quiet.zone == true and zone or nil
        hush("zone", SLOW + hold + CLOSE)
        return
    end
    unsaid.zone = nil
    if API.GetSetting(QOL, "zoneTitleCaps") == true then
        zone = upper(zone)
    end
    play("zone", theirs and {
        name = zone,
        sub = textOf(theirs, "sub"),
        pvp = textOf(theirs, "pvp"),
        pvpColor = colorOf(theirs.pvp),
    } or {}, SLOW + hold + CLOSE)
end

-- A subzone: alone it is a small banner. While a zone shows, its second line changes.
local function playSub(sub)
    local theirs = framesOf("zone")
    if not theirs or not theirs:IsShown() or type(sub) ~= "string" or issecretvalue(sub) or sub == "" then
        return
    elseif not empty(textOf(theirs, "name")) then
        if shows.zone then -- else the zone is not seen, or DaylightUI's own
            local words = shows.zone.o.said
            words.sub, words.pvp, words.pvpColor = textOf(theirs, "sub"), textOf(theirs, "pvp"), colorOf(theirs.pvp)
            Styles.Words(shows.zone.o, words)
        end
    elseif muted("zone", nil, sub) then
        hush("zone", NORMAL + number(tableOf("zone").SUB_HOLD, 1.5) + CLOSE)
    else
        play("zone", {
            name = textOf(theirs, "sub"),
            pvp = textOf(theirs, "pvp"),
            pvpColor = colorOf(theirs.pvp),
        }, NORMAL + number(tableOf("zone").SUB_HOLD, 1.5) + CLOSE, LONE)
    end
end

-- A reputation is played by a function of DaylightUI's own that no hook reaches. But it asks for the name of the
-- standing right before, and nothing else does. So ours comes one frame later, when theirs has begun.
local asked = false
local playRep = guard(function()
    if not asked or not hooks.rep then
        asked = false
        return -- it had to step aside, or was turned off since
    end
    asked = false
    local theirs = framesOf("rep")
    if theirs and not theirs:IsShown() then
        return
    end
    play("rep", theirs and {
        standing = textOf(theirs, "standing"),
        standingColor = colorOf(theirs.standing),
        faction = textOf(theirs, "faction"),
    } or {}, SLOW + number(tableOf("rep").HOLD, 2.5) + CLOSE)
end)
local function askRep()
    if not asked then
        asked = true
        C_Timer.After(0, playRep)
    end
end

-- Another banner takes the place, and theirs fades at once.
local function stepAside(id)
    return function()
        if shows[id] then
            Kit.Leave(shows[id].o, API.MotionOn(), true)
        end
    end
end

local repAside = stepAside("rep")

local FOLLOW = {
    level = { Play = playLevel },
    zone = { Play = playZone, Sub = playSub, Stop = stepAside("zone") },
    rep = {
        StandingName = askRep,
        Stop = function()
            asked = false -- a level came in that one frame: ours must not come up over it
            repAside()
        end,
    },
}

-- ---------------------------------------------------------------------------------------------
-- On and off
-- ---------------------------------------------------------------------------------------------

local function follow(id)
    local wanted = Styles.Find(get(id .. ".style")) ~= nil or quiet[id] ~= nil
    local on = not ns.bannersError and wanted and Banners.Works(id)
    if on and not hooks[id] then
        local list = {}
        hooks[id] = list -- first: an error below takes off what is on
        for name, fn in pairs(FOLLOW[id]) do
            list[#list + 1] = me.Hook(tableOf(id), name, guard(fn))
        end
    elseif not on and hooks[id] then
        for _, handle in ipairs(hooks[id]) do
            me.Unhook(handle)
        end
        hooks[id] = nil
        missing[id] = nil
        drop(id)
    end
end

Banners.Apply = guard(function()
    if loggedIn then
        for _, part in ipairs(Banners.PARTS) do
            follow(part.id)
        end
    end
end)

function Banners.Quiet(id, want)
    quiet[id] = want or nil
    Banners.Apply()
end

function Banners.Quieted(id)
    return quiet[id]
end

function Banners.Hushed(id)
    return hushed[id] ~= nil
end

function Banners.Showing()
    for _, o in pairs(made) do
        if o.frame:IsShown() then
            return true
        end
    end
    return false
end

function Banners.Unsaid(id)
    local zone = unsaid[id]
    unsaid[id] = nil
    return zone
end

--- False when there is nothing to play.
function Banners.Preview(id)
    local part = tableOf(id)
    if not part or type(part.Preview) ~= "function" then
        return false
    end
    return (ns.Try(part.Preview))
end

for _, part in ipairs(Banners.PARTS) do
    ns.OnSetting("banners." .. part.id .. ".style", Banners.Apply)
end
me.On("Login", function()
    loggedIn = true
    Banners.Apply()
end)
