-- The postcard on landing (docs/plan/flights.md, "The postcard" and "Only one greeting"). DaylightUI goes on deciding
-- when it welcomes and for how long: its own welcome plays as always, but its holder is see-through, and our card
-- stands there. Card.lua draws it. It works without the flight window too. With the style "daylight" there is no hook,
-- no frame, no timer and no event.
--
--   ns.Arrival.Get(key)     a setting under banners.arrival
--   ns.Arrival.Status()     "off", "works", "error" and its text, "missing" (a piece of DaylightUI is not as we know
--                           it), "held" and the plugin's name, or "welcome" (DaylightUI's welcome is switched off)
--   ns.Arrival.Preview()    a landing on the screen without a flight, as /dui landing does. False when there is none
--   ns.Arrival.Play(card, o, window, strata)   the card in the player's look, here and in the page's example. o: what
--                           differs, see Card.Play; goal: which point it is. window: the flight window it opens from
--   ns.Arrival.Apply()      reads the settings anew
--
-- It is no part of Banners.PARTS: the Banners page and DaylightUI's three banners are made alike, and this one is not.
-- DaylightUI's welcome also shows a sample in its unlock and test mode. That one stays as it is.
local _, ns = ...
if not ns.me then
    return
end

local API, me, Tints = ns.API, ns.me, ns.Tints
local Route, Places, Flyer, Flights, Kit = ns.FlightRoute, ns.FlightPlaces, ns.Flyer, ns.Flights, ns.BannerKit
local Card, Banners = ns.FlightCard, ns.Banners
local Arrival = {}
ns.Arrival = Arrival

local QOL, THEIRS = "QoL", "DaylightUIFlightWelcome"
local CALLS = { "Update", "OnTake", "Hops", "Welcome", "Welcoming", "StopWelcome" }
local SLOW, HOLD = 0.4, 2.6 -- DaylightUI's own times, when its table does not say
local SHORT = 1.8
local LATE = 1.5 -- seconds after which we no longer wait for DaylightUI to say that its welcome is over
local WAITED = 1 -- seconds after it in which a zone banner that waited is decided on
local PREVIEW = 2 -- Stormwind, the place of DaylightUI's own preview
local BETWEEN = "  ·  "

local hooks, card, fight
local watched = {}
local show -- the landing that is greeted
local mine, flew = nil, false -- the flight as we noted it, for when the flight window does not
local strange = false

local function get(key)
    return ns.Get("banners.arrival." .. key)
end
Arrival.Get = get

local function plain(value)
    return not issecretvalue(value) and type(value) == "string" and value ~= "" and value or nil
end

local function theirs()
    return ns.Internal(QOL, "Flight")
end

local function style()
    for _, one in ipairs(Card.LIST) do
        if one.id == get("style") then
            return one.id
        end
    end
end

local function works()
    local flight = theirs()
    if not flight or type(me.Hook) ~= "function" or type(me.Unhook) ~= "function" then
        return false
    end
    for _, name in ipairs(CALLS) do
        if type(flight[name]) ~= "function" then
            return false
        end
    end
    return true
end

-- Its frame and the holder that places it, when both are as we know them.
local function frames()
    local f, holder = _G[THEIRS], _G[THEIRS .. "Holder"]
    local name = type(f) == "table" and type(holder) == "table" and f.name
    if type(name) ~= "table" or type(name.GetText) ~= "function" then
        return nil
    elseif f:IsForbidden() or holder:IsForbidden() or f:GetParent() ~= holder then
        return nil
    end
    return f, holder
end

-- ---------------------------------------------------------------------------------------------
-- One landing
-- ---------------------------------------------------------------------------------------------

-- Gives DaylightUI its place back. Ours may still be fading.
local function release()
    local old = show
    if old then
        show = nil
        old.holder:SetAlpha(1) -- first, whatever comes after
    end
    return old
end

local function unquiet(old)
    if old and old.quiet and Banners.Quieted("zone") == old.quiet then
        Banners.Quiet("zone", nil)
    end
end

local function drop()
    unquiet(release())
    if card then
        card.Hide()
    end
end

local function stop()
    if hooks then
        for _, handle in ipairs(hooks) do
            me.Unhook(handle)
        end
        hooks = nil
    end
    Flights.Greet = nil
    drop()
    if Flights.Status() ~= "works" then
        Route.Forget()
    end
    mine, flew = nil, false
end
local guard = ns.Guard("arrivalError", stop)

-- The zone banner that waited for the card. It stays unseen if it says what stood on the card, and after the first one
-- all is as always.
local function quieten(now)
    now.quiet = function(zone, sub)
        C_Timer.After(
            0,
            guard(function()
                unquiet(now)
            end)
        )
        if zone then
            return zone == now.zone
        end
        return sub == now.sub or sub == now.name
    end
    Banners.Quiet("zone", now.quiet)
end

-- DaylightUI's welcome is over, or a level-up took its place.
local over = guard(function(f)
    if not show or show.theirs ~= f or f:IsShown() then
        return -- only the whole interface is hidden
    end
    local old = release()
    card.Leave(true)
    if old.quiet then
        C_Timer.After(
            WAITED,
            guard(function()
                unquiet(old)
            end)
        )
    end
end)

local function watch(f)
    if not watched[f] then
        watched[f] = true
        f:HookScript("OnHide", over)
    end
end

-- "Dustwallow Marsh · Alliance Territory": the subzone, or the zone when the subzone is the name that stands above.
local function same(a, b)
    return string.sub(a, 1, #b) == b or string.sub(b, 1, #a) == a
end
local function line(now, onPaper)
    now.zone, now.sub = plain(GetZoneText()), plain(GetSubZoneText())
    local where = now.sub
    if not where or same(where, now.name) then
        where = now.zone
        if where and same(where, now.name) then
            where = nil
        end
    end
    local title = ns.Internal(QOL, "ZoneTitle")
    local pvp, color
    if title and type(title.PvP) == "function" then
        pvp, color = title.PvP()
        pvp = plain(pvp)
    end
    if pvp and type(color) == "table" and type(color[1]) == "number" then
        local ink = Kit.Readable(color, onPaper)
        pvp = string.format("|cff%02x%02x%02x%s|r", ink[1] * 255, ink[2] * 255, ink[3] * 255, pvp)
    end
    return where and pvp and where .. BETWEEN .. pvp or where or pvp
end

-- The moment the fight starts, a large card is in the way.
local function watchFight(on)
    if not fight then
        fight = CreateFrame("Frame")
        fight:SetScript(
            "OnEvent",
            guard(function()
                card.Leave(true)
            end)
        )
    end
    if on then
        fight:RegisterEvent("PLAYER_REGEN_DISABLED")
    else
        fight:UnregisterEvent("PLAYER_REGEN_DISABLED")
    end
end

local boxOf
--- o: form, place, name, since, total, and what else differs. The rest is the player's.
function Arrival.Play(on, o, window, strata)
    local middle = { Tints.At(ns.CursorKit.Stops(get("color")) or Tints.Accent(), 0.5) }
    local flyer = Flights.Get("flyer")
    if flyer == "auto" then
        local faction = UnitFactionGroup("player")
        flyer = Flyer.Guess(not issecretvalue(faction) and faction or nil, o.node)
    end
    o.flyer, o.color = flyer, middle
    o.opacity, o.speed = get("opacity"), get("speed")
    o.moves, o.light = API.MotionOn() == true, Flights.Get("light") == true
    o.font = o.font or API.Font()
    o.box = { w = 340, h = 124, pw = 490 }
    if window then
        o.box.w, o.box.h, o.box.pw = window.Box()
        o.ready = window.Ready
        o.begin = function()
            local from = boxOf(window, on)
            if from then
                from.turned = window.strip.Turned(o.goal)
            end
            window.Yield(strata)
            return from
        end
    end
    on.Play(o)
end

-- From the middle of the card's top edge to the middle of the window, in the card's units.
function boxOf(window, on)
    local frame, wide, high, whole = window.frame, window.Box()
    local x, y = frame:GetCenter()
    local cardX, cardTop = on.frame:GetCenter(), on.frame:GetTop()
    local a, b = frame:GetEffectiveScale(), on.frame:GetEffectiveScale()
    for _, value in ipairs({ x or false, y or false, cardX or false, cardTop or false }) do
        if issecretvalue(value) or not value then
            return nil
        end
    end
    local part = a / b
    return {
        x = x * part - cardX,
        y = cardTop - y * part,
        w = wide * part,
        h = high * part,
        pw = whole * part,
        alpha = frame:GetAlpha(),
    }
end

local function hang(now, form, window)
    local frame, holder = card.frame, now.holder
    frame:SetFrameStrata("HIGH") -- as DaylightUI's own
    frame:ClearAllPoints()
    if form == "short" and window then
        frame:SetScale(window.frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
        frame:SetPoint("CENTER", window.frame, "CENTER", 0, 0)
        return
    end
    local size = get("size")
    frame:SetScale(holder:GetEffectiveScale() / UIParent:GetEffectiveScale() * size)
    frame:SetPoint("TOP", holder, "TOP", 0, Card.TOP[form] / size)
end

local function full(now)
    local first = not now.flew or Route.First(now.place.id ~= "unknown" and now.place.id or now.name)
    local when = get("full")
    return when == "always" or when ~= "never" and first
end

-- One frame after DaylightUI's welcome: with the window, if there is one to open from.
local function begin(now, window)
    now.begun = true
    if not card then
        card = Card.New(UIParent, guard)
    end
    local form = full(now) and style() or "short"
    hang(now, form, window)
    local hold = theirs().WELCOME_HOLD
    hold = type(hold) == "number" and not issecretvalue(hold) and hold or HOLD
    watchFight(true)
    now.zone, now.sub = plain(GetZoneText()), plain(GetSubZoneText())
    Arrival.Play(card, {
        form = form,
        place = now.place,
        node = now.node,
        name = now.name,
        font = now.font,
        since = now.since,
        total = form == "short" and SHORT or SLOW + hold + SLOW,
        goal = now.goal,
        words = function()
            return line(now, form == "postcard")
        end,
        done = function()
            watchFight(false)
            if window then
                if window.State() == "land" then
                    window.Close() -- it may still wait for the card
                end
                Flights.Done()
            end
        end,
    }, window, "HIGH")
    C_Timer.After(
        SLOW + hold + SLOW + LATE,
        guard(function()
            if show == now then
                drop()
            end
        end)
    )
end

local function saved()
    local db = ns.DUI.DB
    local char = type(db) == "table" and type(db.Character) == "function" and db.Character()
    local flight = type(char) == "table" and char.flight
    return type(flight) == "table" and flight or nil
end

-- The flight DaylightUI follows now. With its timer switched off in the air it forgets the flight, but leaves it saved.
local function underWay()
    return API.GetSetting(QOL, "flightTimer") == true and saved() or nil
end

-- DaylightUI has welcomed the player, or has chosen not to.
local function welcomed()
    if theirs().Welcoming() ~= true then
        return
    end
    local f, holder = frames()
    strange = f == nil
    if not f then
        return
    end
    local route
    local landed = flew and not saved() -- with a flight still there it is /dui landing in the air
    if landed then
        route = Flights.Status() == "works" and Flights.Last() or mine
        -- Without the way there is no picture to choose. And who was put down elsewhere is not where the picture is.
        if not route or Flights.Arrived(route) == false then
            return
        end
    end
    local name = Route.Short(f.name:GetText())
    if not name or name == "" then
        return
    end
    drop()
    Places.Ask() -- its pictures come now at the latest; until then the landscape shows
    watch(f)
    local goal = route and route.goal or 1
    local point = route and route.points[goal] or { id = PREVIEW, place = Places.Of(PREVIEW) }
    local font = type(f.name.GetFont) == "function" and f.name:GetFont()
    local now = {
        theirs = f,
        holder = holder,
        since = GetTime(),
        name = name,
        place = point.place,
        node = route and route.points[1].id or nil,
        goal = goal,
        flew = landed,
        font = plain(font) or nil,
    }
    show = now
    holder:SetAlpha(0)
    if landed then
        quieten(now)
    end
    -- The flight window lands one frame after DaylightUI's timer, asks Greet, and hands itself over.
    C_Timer.After(
        0,
        guard(function()
            if show == now and not now.begun then
                begin(now)
            end
        end)
    )
end

-- Whether we fly, and where to, in case the flight window does not know it.
local function note()
    local flight = underWay()
    if flight and (flew or UnitOnTaxi("player")) then
        flew = true
        if Flights.Status() ~= "works" then
            Places.Ask()
            mine = Route.Make(flight) or nil
        end
    elseif flew then
        -- DaylightUI welcomes right after this, in the same call.
        C_Timer.After(
            0,
            guard(function()
                if not underWay() then
                    flew, mine = false, nil
                    if Flights.Status() ~= "works" then
                        Route.Forget()
                    end
                end
            end)
        )
    end
end

-- With the flight window there: it stays at rest until the card takes its place. A guard gives no answer back.
local handOver = guard(begin)
local function greet(_, window)
    local now = show
    if not now or now.begun or ns.arrivalError then
        return false
    end
    handOver(now, window)
    return not ns.arrivalError
end

local function start()
    local flight = theirs()
    hooks = {
        me.Hook(flight, "Update", guard(note)),
        me.Hook(
            flight,
            "OnTake",
            guard(function(slot)
                if Flights.Status() ~= "works" then
                    Route.Pick(theirs().Hops(slot))
                end
            end)
        ),
        me.Hook(flight, "Welcome", guard(welcomed)),
        me.Hook(
            flight,
            "StopWelcome",
            guard(function()
                if show then
                    card.Leave(true)
                end
            end)
        ),
    }
    Flights.Greet = greet
    note()
end

Arrival.Apply = guard(function()
    local on = style() ~= nil
    if on and not hooks and works() then
        start()
    elseif not on and hooks then
        stop()
    end
end)

ns.OnSetting("banners.arrival.style", Arrival.Apply)
me.On("Login", Arrival.Apply)

-- ---------------------------------------------------------------------------------------------
-- For the page
-- ---------------------------------------------------------------------------------------------

function Arrival.Status()
    if not style() then
        return "off"
    elseif ns.arrivalError then
        return "error", ns.arrivalError
    elseif not works() or strange then
        return "missing"
    elseif API.GetSetting(QOL, "flightWelcome") == false then
        local info = type(API.SettingInfo) == "function" and API.SettingInfo(QOL, "flightWelcome")
        local name = type(info) == "table" and info.heldBy
        if type(name) == "string" then
            return "held", name
        end
        return "welcome"
    end
    return "works"
end

function Arrival.Preview()
    local flight = theirs()
    if flew or UnitOnTaxi("player") or not flight or type(flight.PreviewWelcome) ~= "function" then
        return false
    end
    return (ns.Try(flight.PreviewWelcome))
end
