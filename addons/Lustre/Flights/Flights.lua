-- Takes DaylightUI's flight timer over and gives it back (docs/plan/flights.md, "Taking over DaylightUI's timer").
-- DaylightUI goes on counting, learning and deciding. Its timer only gets alpha 0: hidden, it would stop moving the bar
-- we read. With the look "daylight" there is no hook, no frame, no timer, no event and no saved flight.
--
--   ns.Flights.Get(key)          a setting under flights
--   ns.Flights.Status()          "off", "works", "error", "held" and the plugin's name, "timer" (DaylightUI's timer
--                                is switched off), "missing" (a piece of DaylightUI is not there) or "odd" (it is not
--                                as we know it) and what is odd
--   ns.Flights.Example(parent)   a window that plays a flight, for the options page: { frame, window,
--                                Play(key, seconds, ends, from), State(), Stop(), Restyle(), guard; Halted() is called
--                                after an error, if the page gives one }
--   ns.Flights.Window()          the window while it is on the screen, or nil (Window.lua: Box, Hold, Close)
--   ns.Flights.Last()            the flight that is under way or has just ended: { key, points, shares, goal, early }.
--                                DaylightUI's own record is gone at landing. It is kept until ns.Flights.Done()
--   ns.Flights.Arrived(route)    whether the player is where the flight ends: true, false, or nil = not known
--   ns.Flights.Greet             nil, or a function(route, window) for the postcard. Called one frame after DaylightUI
--                                has welcomed the player, with the window still there. When it returns true, the window
--                                stays at rest until window.Close(), and Done() is the caller's to call
--   ns.Flights.Dim(on)           the window steps back while a banner plays
--   ns.Flights.Silent()          whether the small line names the zones now, so that the zone banner need not. Not once
--                                an early landing is asked, nor after a login in the air: DaylightUI counts it as one
--   ns.Flights.Apply()           reads the settings anew
--
-- Not a secret is compared here: every text and number of DaylightUI goes through plain().
local _, ns = ...
if not ns.me then
    return
end

local API, me, Tints = ns.API, ns.me, ns.Tints
local Route, Places, Flyer, FlightWindow = ns.FlightRoute, ns.FlightPlaces, ns.Flyer, ns.FlightWindow
local Flights = {}
ns.Flights = Flights

local QOL, HOLDER = "QoL", "DaylightUIFlightTimer"
local MOVER = "qol.flight" -- its key in DaylightUI's unlock mode
local CALLS = { "Update", "OnTake", "Hops", "Welcoming", "LandEarly", "LeaveTip" }
local TEXTS = { "label", "name", "from", "time" }
local UP = 12 -- DaylightUI's box begins so much above its holder
local STANDS = 5 -- seconds a bar stands at 0 until we take the time as not known
local GONE = 1 -- seconds after which DaylightUI's timer has faded too

local window, hooks, source
local route, flying -- flying: "flight", "sample" or nil
local start, wall -- when the flight began, and the moment DaylightUI saved for it
local total
local taken = false
local odd, oddKey -- what is not as we know it, and in which flight
local blocked = false -- the game refused our button
local began = 0
local waiting = false
local listening = false
local watcher
local silent = false -- whether we keep the zone banner unseen

local function get(key)
    return ns.Get("flights." .. key)
end
Flights.Get = get

local function plain(value, kind)
    return not issecretvalue(value) and type(value) == kind and value or nil
end

local function theirs()
    return ns.Internal(QOL, "Flight")
end

-- DaylightUI's timer with all we read, or nil. It is made when it is first wanted.
local function timer()
    local holder = _G[HOLDER]
    local f = type(holder) == "table" and holder.f
    if type(f) ~= "table" or type(f.bar) ~= "table" or type(f.stops) ~= "table" then
        return nil
    end
    for _, key in ipairs(TEXTS) do
        if type(f[key]) ~= "table" or type(f[key].GetText) ~= "function" then
            return nil
        end
    end
    return holder, f
end

local function switchedOn()
    return API.GetSetting(QOL, "flightTimer") == true
end

local function switch(key)
    return API.GetSetting(QOL, key) ~= false
end

local function saved()
    local db = ns.DUI.DB
    local char = type(db) == "table" and type(db.Character) == "function" and db.Character()
    local flight = type(char) == "table" and char.flight
    return type(flight) == "table" and flight or nil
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

-- ---------------------------------------------------------------------------------------------
-- DaylightUI's timer: taken, and given back
-- ---------------------------------------------------------------------------------------------

local function take()
    local holder, f = timer()
    if not holder then
        return false
    end
    taken = true
    holder:SetAlpha(0)
    for _, dot in ipairs(f.stops) do
        if dot.hit then
            dot.hit:EnableMouse(false)
        end
    end
    if f.leave then
        f.leave:EnableMouse(false)
    end
    return true
end

local function giveBack()
    if not taken then
        return
    end
    taken = false
    local holder = _G[HOLDER]
    holder:SetAlpha(1) -- first, whatever comes after
    for _, dot in ipairs(holder.f.stops) do
        if dot.hit then
            dot.hit:SetMouseMotionEnabled(true) -- pointing only, as DaylightUI has it
            dot.hit:SetMouseClickEnabled(false)
        end
    end
    if holder.f.leave then
        holder.f.leave:EnableMouse(true)
    end
end

-- After our window has gone. DaylightUI's may still be fading, and would flash.
local function giveBackLater()
    local holder = _G[HOLDER]
    if not (taken and holder:IsShown()) then
        giveBack()
        return
    end
    C_Timer.After(GONE, function()
        if not flying then
            giveBack()
        end
    end)
end

-- While the small line names the zones, the large zone banner says it twice. Only Banners.lua touches that one.
local function silence(on)
    on = on and flying == "flight" and route and not route.early and window and window.Says() or false
    if on ~= silent then
        silent = on
        ns.Banners.Quiet("zone", on)
    end
end

-- A level, a reputation or a zone at the top of the screen. Their samples in unlock and test mode do not count:
-- DaylightUI's own Showing leaves them out.
local PLAYS = { "LevelUp", "RepBanner", "LastLight", "ZoneTitle" }
local function playing()
    for _, name in ipairs(PLAYS) do
        local part = ns.Internal(QOL, name)
        if part and type(part.Showing) == "function" and part.Showing() == true then
            if name ~= "ZoneTitle" or not ns.Banners.Hushed("zone") then
                return true
            end
        end
    end
    return false
end
-- The window steps back for them. Asked ten times a second.
local function busy()
    return flying == "flight" and playing()
end

local function stop()
    silence(false)
    flying, waiting, start, wall, total = nil, false, nil, nil, nil
    giveBack()
    if hooks then
        for _, handle in ipairs(hooks) do
            me.Unhook(handle)
        end
        hooks = nil
    end
    if watcher then
        watcher:UnregisterAllEvents()
        listening = false
    end
    if window then
        window.Close(true)
    end
    route = nil
    Route.Forget()
end
local guard = ns.Guard("flightsError", stop)

-- ---------------------------------------------------------------------------------------------
-- The window
-- ---------------------------------------------------------------------------------------------

local function styleNow()
    local look = get("look")
    local flyer = get("flyer")
    if flyer == "auto" then
        local first = route and route.points[1]
        flyer = Flyer.Guess(plain((UnitFactionGroup("player")), "string"), first and first.id)
    end
    local holder, f = timer()
    local font = holder and type(f.name.GetFont) == "function" and f.name:GetFont()
    local stops = Tints.StopsOrAccent(get("color"))
    local red, green, blue = Tints.At(stops, 0.5)
    return {
        look = look,
        flyer = flyer,
        over = get("over") == true,
        light = get("light") == true,
        clouds = get("clouds") == true,
        color = { red, green, blue },
        opacity = get("opacity"),
        font = plain(font, "string") or API.Font(),
        moves = API.MotionOn() == true,
    }
end

-- It hangs on DaylightUI's holder, so the player moves and scales it in DaylightUI's unlock mode.
local function hang()
    local holder = _G[HOLDER]
    local frame = window.frame
    local scale = get("size")
    frame:SetScale(holder:GetScale() * scale)
    frame:ClearAllPoints()
    frame:SetPoint("TOP", holder, "TOP", 0, UP / scale)
end

-- The game says so when it refuses what an AddOn asks for. Heard only for a second after our button.
local function listen()
    if not watcher then
        watcher = CreateFrame("Frame")
        watcher:SetScript(
            "OnEvent",
            guard(function(_, _, _, what)
                what = plain(what, "string")
                if what and string.find(what, "TaxiRequestEarlyLanding", 1, true) then
                    blocked = true
                    window.Hint("The game does not let an addon land early. Use the game's own leave button.")
                end
            end)
        )
    end
    if not listening then
        listening = true
        watcher:RegisterEvent("ADDON_ACTION_FORBIDDEN")
        watcher:RegisterEvent("ADDON_ACTION_BLOCKED")
        C_Timer.After(1, function()
            listening = false
            watcher:UnregisterAllEvents()
        end)
    end
end

-- How far it is, and how long it takes in all. DaylightUI keeps the seconds to itself, so they follow from the time
-- gone by and the part flown.
local function progress()
    local _, f = timer()
    local p = plain(f.bar:GetValue(), "number")
    if flying == "sample" then
        return p or 0, route.total
    elseif not p or f.time.tone == "VALUE" then
        return nil
    end
    local gone = GetTime() - start
    if p <= 0 then
        if gone > STANDS and GetTime() - began > STANDS then
            return nil
        end
    elseif p < 1 and gone > 0 then
        total = gone / p
    end
    return p, total
end

local function words()
    local _, f = timer()
    local red, green, blue = f.time:GetTextColor()
    local can = f.leave and f.leave.want == true and not blocked and not (route and route.early)
    return plain(f.label:GetText(), "string"),
        Route.Short(f.name:GetText()),
        plain(f.time:GetText(), "string"),
        red,
        green,
        blue,
        can
end

local function map()
    return plain(C_Map.GetBestMapForUnit("player"), "number")
end

local function make()
    if not window then
        window = FlightWindow.New(UIParent, guard)
        source = {
            show = {},
            Progress = progress,
            Words = words,
            Map = map,
            Busy = busy,
            Leave = {
                tip = function()
                    local ok, title, more = ns.Try(theirs().LeaveTip)
                    return ok and title or "Land early", ok and more or nil
                end,
                click = guard(function()
                    listen()
                    theirs().LandEarly()
                end),
            },
        }
    end
    local show = source.show
    show.label, show.time, show.from = switch("flightLabel"), switch("flightTime"), switch("flightFrom")
    show.line, show.stops = switch("flightLine"), switch("flightStops")
    window.Style(styleNow())
end

-- ---------------------------------------------------------------------------------------------
-- A flight
-- ---------------------------------------------------------------------------------------------

local function refuse(why, key)
    odd, oddKey = why, key
    silence(false)
    flying, route = nil, nil
    if window then
        window.Close(true)
    end
    giveBack()
    API.RefreshOptions()
end

local function fly(kind, new)
    Places.Ask()
    route = new
    if flying ~= kind then
        began = GetTime()
    end
    flying = kind
    make()
    if not take() then
        refuse("its timer")
        return
    end
    hang()
    window.Set(route, source)
    window.Open()
    silence(true)
end

-- The zone we kept unseen in the air, when nothing greets on landing. DaylightUI would say nothing: for it the zone is
-- not new.
local function sayZone()
    local zone, title = ns.Banners.Unsaid("zone"), ns.Internal(QOL, "ZoneTitle")
    if not zone or zone ~= plain(GetZoneText(), "string") or not title or playing() then
        return -- a new level comes first
    elseif type(title.Play) == "function" and type(title.PvP) == "function" and switch("zoneTitle") then
        local pvp, color = title.PvP()
        title.Play(zone, plain(GetSubZoneText(), "string") or "", pvp, color)
    end
end

-- One frame after DaylightUI has ended a flight: it welcomes the player right after it has hidden its timer.
local function land()
    waiting = false
    if flying or not window then
        return
    end
    local ended, greeted = route, false
    local welcome = ended and not ended.early and theirs().Welcoming() == true
    window.Land(welcome, giveBackLater)
    if welcome and Flights.Greet then
        window.Hold()
        greeted = Flights.Greet(ended, window) == true
        if not greeted then
            window.Close()
        end
    end
    if welcome then
        ns.Banners.Unsaid("zone")
    else
        sayZone()
    end
    Route.Forget()
    if not greeted and route == ended then
        route = nil
    end
end

local function sampleWanted()
    local DUI, flight = ns.DUI, theirs()
    if DUI.testMode then
        if type(DUI.TestPartShown) ~= "function" or not flight.TEST_PART or DUI.TestPartShown(flight.TEST_PART) then
            return true
        end
    end
    return API.IsUnlocked() == true
end

-- What DaylightUI shows now, and ours with it.
local function sync()
    if not hooks then
        return
    end
    -- Right after a /reload the saved flight is there, but DaylightUI has not taken it up yet: its bar stands full and
    -- its words are empty. And it can be an old one that it drops without a word to us. Its timer shows when it counts.
    local holder = _G[HOLDER]
    local counts = type(holder) == "table" and holder:IsShown()
    local flight = counts and switchedOn() and saved()
    if flight and (flying == "flight" or UnitOnTaxi("player")) then
        local key = plain(flight.wall, "number")
        if odd and oddKey == key then
            return
        end
        local known, f = timer()
        local low, high
        if known then
            low, high = f.bar:GetMinMaxValues()
        end
        local new, why = Route.Make(flight)
        if not new or not known or plain(low, "number") ~= 0 or plain(high, "number") ~= 1 or not key then
            refuse(why or "its timer", key)
            return
        end
        odd, oddKey = nil, nil
        if flying ~= "flight" or wall ~= key then
            -- Exact in the frame in which DaylightUI saves it, which is when it calls us.
            wall, start, total = key, GetTime() - (time() - key), nil
        end
        fly("flight", new)
    elseif switchedOn() and sampleWanted() then
        fly("sample", Route.Sample("theirs"))
    elseif flying == "sample" then
        flying, route = nil, nil
        window.Land(false, giveBackLater)
    elseif flying then
        silence(false)
        flying = nil
        if not waiting then
            waiting = true
            C_Timer.After(0, guard(land))
        end
    end
end

local function restyle()
    if flying then
        make()
        hang()
        window.Refresh()
        silence(true)
    end
end

local function begin()
    local flight = theirs()
    hooks = {
        me.Hook(flight, "Update", guard(sync)),
        -- The map is still open: the legs of the way can be asked for, and the pictures begin to load.
        me.Hook(
            flight,
            "OnTake",
            guard(function(slot)
                Route.Pick(theirs().Hops(slot))
                local ahead = Route.Ahead()
                if ahead and switchedOn() and not flying then
                    Places.Ask()
                    make()
                    window.Ahead(ahead)
                end
            end)
        ),
    }
    sync()
end

local function apply()
    local on = get("look") ~= "daylight"
    if on and not hooks and works() then
        begin()
    elseif not on and hooks then
        stop()
        odd, oddKey = nil, nil
    elseif hooks then
        restyle()
    end
end
Flights.Apply = guard(apply)

for key in pairs(ns.Default("flights")) do
    ns.OnSetting("flights." .. key, Flights.Apply)
end
me.On("Login", Flights.Apply)
-- For these DaylightUI keeps its first Update, which our hook does not see. Ours comes after its own.
local again = guard(function()
    if hooks then
        sync()
    end
end)
me.On("TestModeChanged", again)
me.On("UnlockChanged", again)
-- One sample ticked on or off in the test box. Plugins are not told of it.
if type(ns.DUI.On) == "function" then
    ns.Try(ns.DUI.On, "TestPartChanged", again)
end
-- The player moves or scales the timer in unlock mode. Our window hangs on it, but its scale is its own.
me.On(
    "FramePlaced",
    guard(function(key)
        if key == MOVER and flying then
            hang()
        end
    end)
)
me.On(
    "StyleChanged",
    guard(function()
        if hooks then
            restyle()
        end
    end)
)

-- ---------------------------------------------------------------------------------------------
-- For the page and the postcard
-- ---------------------------------------------------------------------------------------------

local function heldBy()
    local info = type(API.SettingInfo) == "function" and API.SettingInfo(QOL, "flightTimer")
    local name = type(info) == "table" and info.heldBy
    return type(name) == "string" and name or nil
end

--- What keeps our window away whatever the look: "missing", "held" with a name, or "timer". Nil when nothing does.
function Flights.Hindered()
    if not works() then
        return "missing"
    elseif not switchedOn() then
        local name = heldBy()
        if name then
            return "held", name
        end
        return "timer"
    end
end

function Flights.Status()
    if get("look") == "daylight" then
        return "off"
    elseif ns.flightsError then
        return "error", ns.flightsError
    end
    local what, name = Flights.Hindered()
    if what then
        return what, name
    elseif odd then
        return "odd", odd
    end
    return "works"
end

function Flights.Window()
    return window and window.State() ~= "off" and window or nil
end

function Flights.Last()
    return route
end

function Flights.Done()
    if not flying then
        route = nil
    end
end

function Flights.Arrived(one)
    return Places.Holds(one.points[one.goal].place, map())
end

function Flights.Dim(on)
    if window then
        window.Dim(on)
    end
end

function Flights.Silent()
    return silent
end

local SECONDS = 20
-- The zones of the page's flight, each up to that share of the way.
local ZONES = { { 0.2, "Winterspring" }, { 0.55, "Azshara" }, { 0.87, "The Barrens" }, { 1, "Dustwallow Marsh" } }
function Flights.Example(parent)
    local example = {}
    local play, long, since, key = nil, SECONDS, 0, nil
    -- An error on the page ends the example, not the flight.
    local function halt()
        example.Stop()
        if example.Halted then
            example.Halted()
        end
    end
    local careful = ns.Guard("flightsExampleError", halt)
    local one = FlightWindow.New(parent, careful)
    example.window, example.frame, example.guard = one, one.frame, careful
    one.frame:SetClampedToScreen(false)
    local feed = { show = { label = true, time = true, from = true, line = true, stops = true } }
    local once
    local function part()
        local gone = (GetTime() - since) / long
        return once and math.min(1, gone) or gone % 1
    end
    function feed.Progress()
        return part(), long
    end
    function feed.Zone()
        local now = part()
        for i = 1, #ZONES do
            if key == "long" and now <= ZONES[i][1] then
                return ZONES[i][2]
            end
        end
    end
    local left, text
    function feed.Words()
        local now = math.ceil((1 - part()) * play.total)
        if now ~= left then
            left = now
            text = string.format("%d:%02d", math.floor(now / 60), now % 60)
        end
        return "Flying to", play.points[#play.points].name, text, nil, nil, nil, false
    end
    --- key: "long" (Everlook to Theramore) or "theirs" (DaylightUI's sample).
    --- ends: it flies once and waits at the destination, for the page to land it. from: the share it has flown already.
    function example.Play(which, seconds, ends, from)
        key, long, once = which or "long", seconds or SECONDS, ends == true
        since = GetTime() - (from or 0) * long
        play = Route.Sample(key)
        example.Restyle()
        one.Set(play, feed)
        one.Open()
    end
    --- With the look "daylight" it shows the standard window: the page hides it if it wants none.
    function example.Restyle()
        local style = styleNow()
        if get("flyer") == "auto" and play then
            style.flyer = Flyer.Guess(plain((UnitFactionGroup("player")), "string"), play.points[1].id)
        end
        one.Style(style)
    end
    --- How much of it is flown, 0 to 1, and its route.
    function example.State()
        return part(), play
    end
    function example.Stop()
        one.Close(true)
    end
    return example
end
