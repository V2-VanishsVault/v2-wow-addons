-- A banner for an achievement, which WoW: Forever calls a challenge (docs/plan/lustre.md, "Banners and scenes").
-- DaylightUI has none, so unlike Banners.lua this one is wholly ours: when it plays, for how long and where.
--
--   ns.Achievements.KIND           "achievement", its name in Styles.lua and in the settings under banners
--   ns.Achievements.Style()        the style picked, one of Styles.LIST
--   ns.Achievements.Preview(many)  so many examples, one after another (1). Also while the banner is switched off,
--                                  but not while a real one shows or waits
--   ns.Achievements.Sample()       the words of an example
--   ns.Achievements.Read(id, already)   what a banner would say, or nil when the game's own pop-up is to do it
--   ns.Achievements.Apply()        reads the switch anew
--
-- One at a time, and never together with a level, a zone or a reputation, in DaylightUI's look or ours: it waits for
-- them, and when one of them begins it goes at once and plays again afterwards. DaylightUI does not say when it begins,
-- so that is looked up ten times a second, but only while a banner of ours shows or waits.
--
-- The game's own pop-up goes on as always. Only while ours shows the same achievement it is made see-through, and it
-- ends by itself. Whatever stops ours gives it back. While the switch is off there is no event and no timer, and the
-- hook does nothing.
local _, ns = ...
if not ns.me then
    return
end

local API, me = ns.API, ns.me
local Kit, Styles, Banners = ns.BannerKit, ns.BannerStyles, ns.Banners
local Achievements = {}
ns.Achievements = Achievements

local KIND, QOL = "achievement", "QoL"
Achievements.KIND = KIND

local PLACE = { "CENTER", UIParent, "TOP", 0, -200 } -- where DaylightUI's banners are, which never show with it
local STAYS = 5.6 -- seconds in all: the game's pop-up takes 5.5, so it does not outlast ours
local ALONE = 3 -- of several at once so many get a banner; the last one counts the rest
local TICK = 0.1
-- The game shows no pop-up for what another character has earned, unless the achievement asks for it (AlertFrames.lua).
local AGAIN = ACHIEVEMENT_FLAGS_TOAST_ON_REPEAT_COMPLETION or 0x02000000
local PLAYS = { "LevelUp", "ZoneTitle", "RepBanner", "LastLight" } -- DaylightUI's, at the top of the screen
local SAMPLE = { name = "Explore Elwynn Forest", points = 10, icon = "Interface\\Icons\\INV_Misc_Map_01" }

local loggedIn, on, hooked, mover = false, false, false, nil
local holder, fonts, driver, ticker
local made = {} -- id of a style -> the banner we made
local queue, burst = {}, 0 -- what waits; how many banners there were since the last quiet moment
local current -- { item, o, timer } while ours shows
local standing -- the banner that stands still in unlock mode, as an example
-- Frames of the game's pop-ups. alerts: seen so far. held: see-through now -> { alphas, clicks }.
local alerts, held = setmetatable({}, { __mode = "k" }), setmetatable({}, { __mode = "k" })

local function get(key)
    return Banners.Get(KIND .. "." .. key)
end

function Achievements.Style()
    return Styles.Find(get("style")) or Styles.Find(ns.Default("banners." .. KIND .. ".style"))
end

-- ---------------------------------------------------------------------------------------------
-- What it says
-- ---------------------------------------------------------------------------------------------

local function isText(value)
    return not issecretvalue(value) and type(value) == "string" and value ~= ""
end
local function isNumber(value)
    return not issecretvalue(value) and type(value) == "number"
end

-- The game's words for it, then the name of the group it is in, also in the game's words. Exploring has such a group of
-- its own where the game has those achievements; nothing else in the game's code tells them apart.
local function labelFor(id)
    local label = isText(ACHIEVEMENT_UNLOCKED) and ACHIEVEMENT_UNLOCKED or "Challenge complete"
    local at, group = id and GetAchievementCategory(id), nil
    for _ = 1, 6 do
        if not isNumber(at) or at == -1 then
            break
        end
        local name, parent = GetCategoryInfo(at)
        group, at = isText(name) and name or group, parent
    end
    return group and label .. "  ·  " .. group or label
end

-- Legacy Points, which is what an achievement is worth on Forever. DaylightUI has the words in the player's language.
local function pointsWords(points)
    local words = "%s Legacy Points"
    local theirs = type(ns.DUI.L) == "table" and ns.DUI.L[words]
    return string.format(isText(theirs) and theirs or words, "+" .. points)
end

local function pointsOf(id)
    local legacy = type(Constants) == "table" and Constants.LegacyConsts
    local currency = type(legacy) == "table" and legacy.LEGACY_POINTS_TRAIT_CURRENCY_ID
    local points = currency and C_Traits.GetTraitCurrencyForAchievement(currency, id)
    return isNumber(points) and points > 0 and pointsWords(points) or nil
end

function Achievements.Read(id, already)
    if not isNumber(id) or issecretvalue(already) then
        return nil
    end
    local _, name, _, _, _, _, _, _, flags, icon, _, guild = GetAchievementInfo(id)
    if not isText(name) or not (isNumber(icon) or isText(icon)) or issecretvalue(guild) or guild then
        return nil
    elseif already and not (isNumber(flags) and bit.band(flags, AGAIN) == AGAIN) then
        return nil
    end
    return {
        id = id,
        name = name,
        icon = icon,
        label = labelFor(id),
        points = not already and pointsOf(id) or nil, -- the game gives them once
    }
end

local function wordsOf(item)
    local font, _, flags = fonts:GetFont()
    return {
        font = font or STANDARD_TEXT_FONT,
        flags = flags,
        icon = item.icon,
        label = item.label,
        name = item.name,
        points = item.points,
        more = item.more and "and " .. item.more .. " more" or nil,
    }
end

-- ---------------------------------------------------------------------------------------------
-- The game's own pop-up
-- ---------------------------------------------------------------------------------------------

local function giveBack(alert)
    local was = held[alert]
    if was then
        held[alert] = nil
        for piece, alpha in pairs(was.alphas) do
            piece:SetAlpha(alpha)
        end
        if was.clicks then
            alert:SetMouseClickEnabled(true)
        end
    end
end

local function giveAllBack()
    for alert in pairs(held) do
        giveBack(alert)
    end
end

-- Its pieces become see-through, not the frame: the game's own animations set the frame's alpha, and its end, which
-- frees the place for the next pop-up, hangs on them. So no code of the game's runs from here. The two lights have
-- animations of their own; they are put to the state in which those leave them.
local function seeThrough(alert)
    if held[alert] or alert:IsForbidden() or alert:IsProtected() and InCombatLockdown() then
        return
    end
    local was = { alphas = {}, clicks = alert:IsMouseClickEnabled() }
    held[alert] = was
    for _, light in ipairs({ alert.glow or false, alert.shine or false }) do
        if light then
            light:Hide()
        end
    end
    for _, pieces in ipairs({ { alert:GetRegions() }, { alert:GetChildren() } }) do
        for _, piece in ipairs(pieces) do
            if piece ~= alert.glow and piece ~= alert.shine and not piece:IsForbidden() then
                was.alphas[piece] = piece:GetAlpha()
                piece:SetAlpha(0)
            end
        end
    end
    -- Or it takes clicks nobody can see. It still has to notice the mouse: one that came up under it, or that it points
    -- at, only ends once the mouse leaves (AlertFrame_PlayOutroAnimation, AlertFrame_ResumeOutAnimation).
    alert:SetMouseClickEnabled(false)
end

-- Ours shows this one now: its pop-up, if that is up already, steps back.
local function takeOver(item)
    for alert in pairs(alerts) do
        if item.id and alert.id == item.id and alert:IsShown() then
            seeThrough(alert)
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- One after another
-- ---------------------------------------------------------------------------------------------

-- Everything off. What the player sees of it is gone at once.
local function stop()
    on = false
    giveAllBack() -- first, whatever comes after
    queue, burst = {}, 0
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
    if driver then
        driver:UnregisterAllEvents()
    end
    if current then
        current.timer:Cancel()
    end
    current, standing = nil, nil
    for _, o in pairs(made) do
        Kit.Hide(o)
    end
    if mover then
        me.SuspendMover(KIND, true) -- no handle for what is not there
    end
end
local guard = ns.Guard("achievementsError", stop)

local function film()
    return InCinematic() or IsInCinematicScene() or type(MovieFrame) == "table" and MovieFrame:IsShown()
end

-- Something else has the top of the screen, or the player would not see ours.
local function busy()
    if not UIParent:IsVisible() or film() or type(API.IsAfkScreen) == "function" and API.IsAfkScreen() then
        return true
    end
    for _, name in ipairs(PLAYS) do
        local part = ns.Internal(QOL, name)
        if part and type(part.Showing) == "function" and part.Showing() == true then
            if name ~= "ZoneTitle" or not Banners.Hushed("zone") then
                return true
            end
        end
    end
    local flight = ns.Internal(QOL, "Flight")
    if flight and type(flight.Welcoming) == "function" and flight.Welcoming() == true then
        return true
    end
    local toasts = EventToastManagerFrame -- the game's own, in the same place
    return Banners.Showing()
        or type(toasts) == "table"
            and type(toasts.IsCurrentlyToasting) == "function"
            and toasts:IsShown()
            and toasts:IsCurrentlyToasting() ~= nil
end

local function bannerFor(style)
    for id, o in pairs(made) do
        if id ~= style.id then
            Kit.Hide(o)
        end
    end
    local o = made[style.id]
    if not o then
        o = Styles.New(holder, KIND, style.id)
        o.frame:SetFrameStrata("HIGH") -- as DaylightUI's banners
        o.frame:SetPoint("CENTER", holder, "CENTER", 0, 0)
        made[style.id] = o
    end
    return o
end

local function dress(item)
    local look, o = Banners.Look(KIND), bannerFor(Achievements.Style())
    Styles.Look(o, look)
    Styles.Words(o, wordsOf(item))
    o.frame:SetScale(look.size) -- on top of the size from the unlock mode, which the holder has
    return o
end

--- What an example says.
function Achievements.Sample()
    return {
        sample = true,
        name = SAMPLE.name,
        icon = SAMPLE.icon,
        label = labelFor(),
        points = pointsWords(SAMPLE.points),
    }
end

-- In unlock mode one stands still, so that it can be placed.
local function stand()
    if current then
        return
    elseif on and API.IsUnlocked() == true then
        standing = dress(Achievements.Sample())
        Kit.Enter(standing, false)
    elseif standing then
        Kit.Hide(standing)
        standing = nil
    end
end

-- Something about its look changed meanwhile, such as its size from the page.
local restand = guard(function()
    if standing then
        stand()
    end
end)

local function begin(item)
    local o, moves = dress(item), API.MotionOn()
    standing = nil
    local show = { item = item, o = o }
    current = show
    Kit.Enter(o, moves)
    show.timer = C_Timer.NewTimer(
        STAYS - (moves and o.goes or 0),
        guard(function()
            if current == show then
                Kit.Leave(o, API.MotionOn())
            end
        end)
    )
    takeOver(item) -- last: now ours is there
end

-- Another banner has the place now. The player has hardly seen ours, so it plays again; an example just goes.
local function stepAside()
    local item, o, timer = current.item, current.o, current.timer
    timer:Cancel()
    if o.leaving then
        Kit.Hide(o) -- it was seen
    else
        Kit.Leave(o, API.MotionOn(), true)
        giveAllBack()
        if not item.sample then
            table.insert(queue, 1, item)
        end
    end
    current = nil
end

local function rest()
    burst = 0
    if ticker then
        ticker:Cancel()
        ticker = nil
    end
    stand()
end

local function pump()
    if not current and #queue > 0 and not busy() then
        local item = table.remove(queue, 1)
        if not item.counted then
            item.counted, burst = true, burst + 1
        end
        if burst >= ALONE and #queue > 0 then
            item.more = (item.more or 0) + #queue
            queue = {}
        end
        begin(item)
    end
end

local tick = guard(function()
    if current and not current.o.frame:IsShown() then
        current = nil -- it is over
    elseif current and busy() then
        stepAside()
    end
    pump()
    if not current and #queue == 0 then
        rest()
    end
end)

local function go()
    pump()
    if not ticker then
        ticker = C_Timer.NewTicker(TICK, tick)
    end
end

-- Examples make way for what was really earned, and never wait behind it: they would be counted with it.
local function dropSamples()
    for i = #queue, 1, -1 do
        if queue[i].sample then
            table.remove(queue, i)
        end
    end
    if current and current.item.sample then
        current.timer:Cancel()
        Kit.Hide(current.o)
        current = nil
    end
    if not current and #queue == 0 then
        burst = 0
    end
end

local function earned(id, already)
    local item = Achievements.Read(id, already)
    if not item then
        return -- the game's pop-up says it, or nothing does
    end
    dropSamples()
    if current and burst >= ALONE and not current.o.leaving then
        current.item.more = (current.item.more or 0) + 1
        Styles.Words(current.o, wordsOf(current.item))
    else
        queue[#queue + 1] = item
        go()
    end
end

-- ---------------------------------------------------------------------------------------------
-- On and off
-- ---------------------------------------------------------------------------------------------

-- The frame that is placed. It has the size of the art; ours stands in its middle.
local function make()
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent)
        holder:EnableMouse(false)
        holder:SetSize(Styles.SIZES[KIND][1], Styles.SIZES[KIND][2])
        holder:SetPoint(PLACE[1], PLACE[2], PLACE[3], PLACE[4], PLACE[5])
        fonts = API.Text(holder, "head", "CENTER") -- only to ask for the player's font
        fonts:Hide()
        mover = me.RegisterMover(holder, KIND, "Achievement banner", PLACE, { page = "Lustre.banners" }) == true
        if not mover then
            ns.Report("Lustre: DaylightUI did not take the mover of the achievement banner")
        elseif not on then
            me.SuspendMover(KIND, true) -- an example while it is off: at its place, but without a handle
        end
    end
end

local alerted = guard(function(alert)
    if type(alert) ~= "table" or alert:IsForbidden() then
        return
    end
    giveBack(alert) -- the game uses its frames again
    if on and alert.queue ~= nil and alert.queue == AchievementAlertSystem then
        alerts[alert] = true
        if current and not current.o.leaving and alert.id ~= nil and alert.id == current.item.id then
            seeThrough(alert)
        end
    end
end)

Achievements.Apply = guard(function()
    local want = get("on") == true
    if not loggedIn or want == on then
        return
    elseif not want then
        return stop()
    end
    on = true
    make()
    if mover then
        me.SuspendMover(KIND, false)
    end
    if not hooked and type(AlertFrame_ShowNewAlert) == "function" then
        hooked = true
        -- hook-reason: every pop-up passes here once its words are set and before it is drawn. DaylightUI hooks the
        -- same function for its skins.
        hooksecurefunc("AlertFrame_ShowNewAlert", alerted)
    end
    if not driver then
        driver = CreateFrame("Frame")
        driver:SetScript(
            "OnEvent",
            guard(function(_, _, id, already)
                earned(id, already)
            end)
        )
    end
    driver:RegisterEvent("ACHIEVEMENT_EARNED")
    stand()
end)

Achievements.Preview = guard(function(many)
    make()
    dropSamples()
    if current or #queue > 0 then
        return
    end
    for _ = 1, many or 1 do
        queue[#queue + 1] = Achievements.Sample()
    end
    go()
end)

ns.OnSetting("banners." .. KIND .. ".on", Achievements.Apply)
for _, key in ipairs({ "style", "color", "size", "opacity" }) do
    ns.OnSetting("banners." .. KIND .. "." .. key, restand)
end
me.On("StyleChanged", restand) -- another font or accent
me.On("UnlockChanged", guard(stand))
me.On("Login", function()
    loggedIn = true
    Achievements.Apply()
end)
