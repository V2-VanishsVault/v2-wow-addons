-- The Flights page (docs/plan/flights.md, "Settings", ADR-0196, ADR-0199): the window in flight and the postcard on
-- landing, with a flight above that lands in its card and starts again. Core/Plugin.lua declares the page.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Kit, Flights, Arrival, Card = ns.API, ns.PageKit, ns.Flights, ns.Arrival, ns.FlightCard
local PAGE, QOL, OWN = "Lustre.flights", "QoL", "daylight"
local WORDS = "flight fly taxi gryphon wind rider travel"
local LAND = "landing welcome postcard greeting arrival " .. WORDS
local EXAMPLE, TALL = 460, 200 -- the most the example is wide, and its height
local GROUNDS = { { 0.9, 0.93, 0.97 }, { 0.38, 0.43, 0.28 }, { 0.07, 0.07, 0.09 } }
local SECONDS, STAYS, SHORT, PAUSE = 20, 3.4, 1.8, 0.8
local SOON = 0.85 -- how much is flown already when a change of the card is to be seen

local LOOKS = {
    { id = OWN, label = "DaylightUI's own" },
    { id = "standard", label = "Standard" },
    { id = "large", label = "Large" },
    { id = "small", label = "Small" },
}
local FLYERS = {
    { id = "auto", label = "By faction and flight master" },
    { id = "gryphon", label = "Gryphon" },
    { id = "hippogryph", label = "Hippogryph" },
    { id = "windrider", label = "Wind rider" },
    { id = "bat", label = "Bat" },
}
local STYLES = { { id = OWN, label = "DaylightUI's own" } }
for _, one in ipairs(Card.LIST) do
    STYLES[#STYLES + 1] = one
end
local FULL = {
    { id = "always", label = "Each time" },
    { id = "daily", label = "Once a day for each place" },
    { id = "never", label = "Never, only the short one" },
}

local page = ns.LookEdits.New(false)

local function noWindow()
    return Flights.Get("look") == OWN
end
local function noCard()
    return Arrival.Get("style") == OWN
end

-- ---------------------------------------------------------------------------------------------
-- Polestar's own flight timer. Nothing here touches it but the two buttons
-- ---------------------------------------------------------------------------------------------

local TIMER = "maps.flightTimer"
local switched = false -- whether our button switched it off since the login

local function polestar(name)
    local theirs = _G.Polestar
    local fn = type(theirs) == "table" and theirs[name]
    return type(fn) == "function" and fn or nil
end

local function polestarOn()
    local get = polestar("Get")
    if not get or not polestar("Set") then
        return nil
    end
    local ok, on = ns.Try(get, TIMER)
    if ok and type(on) == "boolean" then
        return on
    end
end

local function setPolestar(on)
    local set = polestar("Set")
    if set and ns.Try(set, TIMER, on) then
        switched = not on and polestarOn() == false
    end
    Kit.Refresh()
end

-- ---------------------------------------------------------------------------------------------
-- Why something does not show
-- ---------------------------------------------------------------------------------------------

local function turnOn(scope, path)
    return function()
        page.Save({ { scope = scope, path = path, value = true } })
    end
end

local function reason()
    local air, what = Flights.Status()
    local land, by = Arrival.Status()
    if air == "off" and land == "off" then
        return nil
    elseif ns.flightsExampleError then
        return { text = ns.ErrorWords("this example stopped") }
    elseif air == "error" then
        return { text = ns.ErrorWords("DaylightUI shows its own flight timer") }
    elseif land == "error" then
        return { text = ns.ErrorWords("DaylightUI shows its own welcome") }
    elseif not API.IsModuleEnabled(QOL) then
        return { text = "Quality of Life is off in DaylightUI, so there is no flight to show." }
    elseif air == "missing" then
        return { text = "This version of DaylightUI is not one we know, so it keeps its own timer." }
    elseif air == "held" then
        return { text = what .. " shows the flight now, not DaylightUI. Your look waits until it stops." }
    elseif air == "timer" then
        return {
            text = "DaylightUI's flight timer is switched off, so there is no flight to show.",
            button = "Turn it on",
            fix = turnOn(QOL, "flightTimer"),
        }
    elseif land == "missing" then
        return { text = "This version of DaylightUI is not one we know, so it keeps its own welcome." }
    elseif land == "held" then
        return { text = by .. " greets you on landing now, not DaylightUI. Your postcard waits until it stops." }
    elseif land == "welcome" then
        return {
            text = "DaylightUI's welcome on landing is switched off, so no postcard comes.",
            button = "Turn it on",
            fix = turnOn(QOL, "flightWelcome"),
        }
    elseif air == "odd" then
        return { text = "The last flight kept DaylightUI's own timer: a piece of it was not as we know it." }
    elseif air ~= "off" and polestarOn() then
        return {
            text = "Polestar shows a flight timer too, and both are at the top of the screen. Without it, Polestar "
                .. "offers no games in flight.",
            button = "Switch Polestar's off",
            fix = function()
                setPolestar(false)
            end,
        }
    elseif not API.MotionOn() then
        return {
            text = "Motion effects is off in DaylightUI, so nothing glides and the card is there at once.",
            button = "Turn it on",
            fix = turnOn("general", "motion"),
        }
    end
end

-- ---------------------------------------------------------------------------------------------
-- The live example: a flight of 20 seconds, the landing, and again
-- ---------------------------------------------------------------------------------------------

-- All that changes the card, in one word: after a change it lands soon.
local function cardLook()
    local all = {}
    for i, key in ipairs({ "style", "full", "color", "size", "speed", "opacity" }) do
        all[i] = tostring(Arrival.Get(key))
    end
    return table.concat(all, " ")
end

local function example(stage)
    local view = CreateFrame("Frame", nil, stage)
    view:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
    view:SetClipsChildren(true)
    local grounds = {}
    for i, color in ipairs(GROUNDS) do
        grounds[i] = view:CreateTexture(nil, "BACKGROUND")
        grounds[i]:SetColorTexture(color[1], color[2], color[3], 1)
    end
    -- As wide as the largest card, and scaled as a whole, so that the card opens from the window as on the screen.
    local sky = CreateFrame("Frame", nil, view)
    sky:SetPoint("TOP", view, "TOP", 0, -4)
    sky:SetSize(460, 10)

    local flight = Flights.Example(sky)
    flight.frame:ClearAllPoints()
    flight.frame:SetPoint("TOP", sky, "TOP", 0, 0)
    local card = Card.New(sky, flight.guard)
    card.frame:SetClampedToScreen(false)
    local driver = CreateFrame("Frame", nil, stage) -- hidden with the page, and then it runs nothing
    function flight.Halted()
        driver:SetScript("OnUpdate", nil)
        card.Hide()
    end

    local state, since = "off", 0 -- "fly", "land", "away"
    local was -- the look of the card in the last drawing
    local windowed, carded = false, false

    local function rest()
        state, since = "away", GetTime()
    end

    local function start(from)
        card.Hide()
        flight.Stop()
        state = "fly"
        if windowed then
            flight.Play("long", SECONDS, true, from)
        end
    end

    local function land()
        local _, route = flight.State()
        local window = windowed and flight.window or nil
        state = "land"
        if window then
            window.Land(carded, not carded and rest or nil)
        end
        if not carded then
            return
        end
        route = route or ns.FlightRoute.Sample("long")
        local point = route.points[route.goal]
        local form = Arrival.Get("full") == "never" and "short" or Arrival.Get("style")
        if window then
            window.Hold()
        end
        local size = form == "short" and 1 or Arrival.Get("size")
        card.frame:SetScale(size)
        card.frame:ClearAllPoints()
        -- On the screen the window is 134 above the holder of DaylightUI's welcome.
        card.frame:SetPoint("TOP", sky, "TOP", 0, (Card.TOP[form] - 134) / size)
        Arrival.Play(card, {
            form = form,
            place = point.place,
            goal = route.goal,
            node = route.points[1].id,
            name = point.name,
            since = GetTime(),
            total = form == "short" and SHORT or STAYS,
            words = function()
                return "Dustwallow Marsh  ·  Alliance Territory"
            end,
            done = function()
                if window then
                    window.Close(true)
                end
                rest()
            end,
        }, window)
    end

    local pass = flight.guard(function()
        if state == "fly" then
            if not windowed or flight.State() >= 1 then
                land()
            end
        elseif state == "away" and GetTime() - since > PAUSE then
            start()
        end
    end)

    return function(wide)
        view:SetSize(wide, TALL)
        for i, ground in ipairs(grounds) do
            local left, right = math.floor(wide * (i - 1) / 3), math.floor(wide * i / 3)
            ground:ClearAllPoints()
            ground:SetPoint("TOPLEFT", view, "TOPLEFT", left, 0)
            ground:SetSize(right - left, TALL)
        end
        local hadWindow = windowed
        windowed, carded = not noWindow(), not noCard()
        if not windowed and not carded then
            driver:SetScript("OnUpdate", nil)
            card.Hide()
            flight.Stop()
            state, was = "off", nil
            return TALL, "Pick a look below and it plays here. DaylightUI's own timer and welcome have no example."
        end

        ns.AskForPack("postcards") -- the strip and the card take its pictures once they are there

        -- As large as it is on the screen, unless that is more than there is room for.
        local across, down = 0, 0
        if windowed then
            flight.Restyle()
            across, down = flight.window.Box()
        end
        local form = carded and (Arrival.Get("full") == "never" and "short" or Arrival.Get("style")) or nil
        if form and form ~= "short" then
            local size = Arrival.Get("size")
            across = math.max(across, Card.SIZES[form][1] * size)
            down = math.max(down, 134 - Card.TOP[form] + Card.SIZES[form][2] * size)
        elseif form then
            across, down = math.max(across, Card.SIZES.short[1]), math.max(down, Card.SIZES.short[2])
        end
        local room = math.min(1, (wide - 12) / across, (TALL - 8) / down)
        sky:SetScale(room)

        local look = carded and cardLook() or nil
        if state == "off" then
            start()
        elseif hadWindow ~= windowed or look ~= was then
            start(look ~= was and carded and SOON or nil)
        end
        was = look
        driver:SetScript("OnUpdate", pass)
        return TALL,
            "A flight in 20 seconds"
                .. (carded and ", and the landing" or "")
                .. ". The picture stands in the middle over its point as well as DaylightUI knows the time."
                .. (room < 1 and " Smaller than on the screen." or "")
    end
end

ns.Samples.flights = Kit.Sample({
    title = function()
        return noWindow() and not noCard() and "On landing" or "In flight"
    end,
    wide = function(width)
        return math.min(width, EXAMPLE)
    end,
    make = example,
    reason = reason,
})

ns.Packs.OnLoaded("postcards", function()
    C_Timer.After(0, Kit.Refresh) -- the row about the pack goes
end)

-- ---------------------------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------------------------

local function named(list)
    local names = {}
    for i, one in ipairs(list) do
        names[i] = one.label
    end
    return table.concat(names, " ")
end

-- The rows of one card of the page. words: what finds all of them.
local function card(words)
    local items = {}
    local c = { items = items }
    function c.add(row)
        items[#items + 1] = row
    end
    function c.slider(key, label, min, max, unit, desc, hidden)
        c.add(Kit.Slider({
            key = key,
            label = label,
            desc = desc,
            min = min,
            max = max,
            step = 0.05,
            unit = unit,
            hidden = hidden,
        }))
    end
    function c.menu(key, label, search, list, desc, hidden)
        c.add(Kit.Dropdown({
            key = key,
            label = label,
            desc = desc,
            search = words .. " " .. search .. " " .. named(list),
            list = list,
            hidden = hidden,
        }))
    end
    function c.toggle(key, label, desc, hidden)
        c.add(Kit.Toggle({ key = key, label = label, desc = desc, hidden = hidden }))
    end
    function c.color(key, of, hidden)
        local rows = ns.LookColors.Rows(page.Resets({
            words = words,
            get = function()
                return ns.Get(key)
            end,
            set = function(word)
                page.Save({ { key = key, value = word } })
            end,
            first = function()
                return {
                    {
                        name = "Class color",
                        word = "class",
                        colors = function()
                            return ns.CursorKit.Stops("class")
                        end,
                    },
                }
            end,
            hidden = hidden,
            title = "Color",
            of = of,
            calm = true,
        }, key))
        for _, row in ipairs(rows) do
            c.add(row)
        end
    end
    return c
end

local air = card(WORDS)
air.add(Kit.ChangedRow(PAGE))
air.add(page.UndoRow)
air.menu(
    "flights.look",
    "Flight window",
    "timer look picture strip journey",
    LOOKS,
    "Pictures of the points on your way go by in place of DaylightUI's flight timer. It stands where that stands, and "
        .. "DaylightUI's unlock mode moves it."
)
air.slider("flights.size", "Size", 0.7, 1.5, "x", "On top of the size DaylightUI's unlock mode gives it.", noWindow)
air.menu("flights.flyer", "Who carries you", "creature", FLYERS, "The creature on the line.", noWindow)
air.add({
    type = "text",
    label = function()
        return "The pictures of the hippogryph and the bat are still to come. Until then the "
            .. (Flights.Get("flyer") == "bat" and "wind rider" or "gryphon")
            .. " flies for them."
    end,
    hidden = function()
        local flyer = Flights.Get("flyer")
        return noWindow() or flyer ~= "hippogryph" and flyer ~= "bat"
    end,
})
air.toggle(
    "flights.over",
    "Now passing over",
    "A small line names the points and zones on the way. While it shows, the large zone banner stays away in flight.",
    noWindow
)
air.toggle("flights.light", "Light of the hour", "The pictures take the light of dawn, dusk and night.", noWindow)
air.toggle("flights.clouds", "Clouds", "Thin clouds drift past.", noWindow)
air.slider("flights.opacity", "Opacity", 0.5, 1, "%", "From light to solid.", noWindow)
air.color("flights.color", " for the flight window", noWindow)
air.add({
    type = "button",
    label = "Polestar's flight timer",
    desc = "You switched it off with the button above. This turns it on again.",
    text = "Turn it on again",
    func = function()
        setPolestar(true)
    end,
    hidden = function()
        return not switched or polestarOn() ~= false
    end,
})

air.add(ns.PackRow({
    kind = "postcards",
    title = "Pictures of the places",
    search = LAND .. " postcards places towns paintings",
    what = "A painted picture for each of 54 flight points. Without them, landscapes show.",
    hidden = function()
        return noWindow() and noCard()
    end,
}))

local land = card(LAND)
land.menu(
    "banners.arrival.style",
    "Welcome on landing",
    "style look runes ring stamp",
    STYLES,
    "The picture of the place you land at opens into a card, in place of DaylightUI's welcome. It works without the "
        .. "flight window too."
)
land.add({
    type = "button",
    label = "A landing on the screen",
    desc = "Plays once at its place, without a flight. /dui landing does the same.",
    text = "Preview",
    func = function()
        if InCombatLockdown() then
            ns.Say("The landing can be previewed after the fight.")
        elseif not Arrival.Preview() then
            ns.Say("The landing can be previewed once you are on the ground.")
        end
    end,
})
land.menu(
    "banners.arrival.full",
    "The large card",
    "often short daily",
    FULL,
    "At other times a short one: the window stays as it is, says the name, and is gone after two seconds.",
    noCard
)
land.slider(
    "banners.arrival.size",
    "Size",
    0.6,
    1.6,
    "x",
    "On top of the size DaylightUI's unlock mode gives its welcome.",
    noCard
)
land.slider(
    "banners.arrival.speed",
    "Speed",
    0.5,
    2,
    "x",
    "How fast it comes and goes. How long it stays is DaylightUI's.",
    noCard
)
land.slider("banners.arrival.opacity", "Opacity", 0.3, 1, "%", "From faint to solid.", noCard)
land.color("banners.arrival.color", " for the postcard", noCard)
land.add({
    type = "text",
    label = "Only one thing greets you: while the card shows, the zone banner waits, and it stays away if it would say "
        .. "the same. A new level always comes first. No card comes after an early landing.",
    hidden = noCard,
})

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua). The postcard's settings are beside the banners'.
function ns.ResetFlights()
    local keys = {}
    for _, path in ipairs({ "flights", "banners.arrival" }) do
        for name in pairs(ns.Default(path)) do
            keys[#keys + 1] = path .. "." .. name
        end
    end
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "In flight", items = air.items })
Kit.AddCard(PAGE, { label = "On landing", items = land.items })
