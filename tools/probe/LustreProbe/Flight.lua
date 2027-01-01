-- Flights and postcards: do the pictures of the planned window move well, and what does the game tell before, during and
-- after a flight? All of it only watches. One button changes a flight, "Land early now", and its text says so.
-- The test pictures are made by tools/probe/flight-art.ts.
local _, ns = ...

local Show, Call, Get, Line, IsSecret = ns.Show, ns.Call, ns.Get, ns.Line, ns.IsSecret

local PLAN = 'flights, "What the probe must ask first"'
local FOLDER = "Interface\\AddOns\\" .. ns.NAME .. "\\Flight\\"
local LONG = 1800 -- seconds. The longest flight takes 16 minutes, and the way to the flight master comes before it

local stopStep = {
    label = "Stop",
    fn = function(p)
        ns.Stop(p)
    end,
}

-- A number we may calculate with, or nil.
local function number(value)
    return not IsSecret(value) and type(value) == "number" and value or nil
end

local function words(value)
    return not IsSecret(value) and type(value) == "string" and value ~= "" and value or nil
end

-- "Ratchet" of "Ratchet, The Barrens"
local function short(name)
    return words(name) and string.match(name, "^([^,]+)") or Show(name)
end

-- What a call answers, as one word or value: "refused" and "secret" are answers too.
local function told(path, ...)
    local ok, value = Call(path, ...)
    return ok and Show(value) or "refused"
end

-- ---------------------------------------------------------------------------------------------------------------------
-- fly-strip: on the ground

-- The sizes of the Standard window (flights.md, "The strip of pictures").
local WIDE, HIGH = 340, 124
local PICTURE, STEP = 490, 410
local TOP, FOOT = 0.247, 0.753
local PLACES = { "everlook", "talrendis", "ratchet" }

-- Without this a picture hops from pixel to pixel. Masks need it as well.
local function free(texture)
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
end

local function picture(parent, name, wide, high, level)
    local texture = parent:CreateTexture(nil, "ARTWORK", nil, level)
    texture:SetTexture(FOLDER .. name)
    texture:SetSize(wide, high)
    free(texture)
    return texture
end

-- A frame of ours at the right edge of the screen, beside the window. It can be dragged.
local function stage(wide, high)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(wide, high)
    frame:SetPoint("RIGHT", UIParent, "RIGHT", -16, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    return frame
end

local strip, busy -- made at the first press, then used again
local lost -- a texture whose file is not there

-- There and back over the whole band. It runs only while the strip shows, and makes nothing new.
local function moveStrip(self, elapsed)
    local most = (#PLACES - 1) * STEP
    local x = self.x + self.speed * self.way * elapsed
    if x >= most then
        x, self.way = most, -1
    elseif x <= 0 then
        x, self.way = 0, 1
    end
    self.x = x
    self.band:SetPoint("CENTER", self, "CENTER", -x, 0)
end

local function makeStrip(p)
    strip = stage(WIDE, HIGH)
    strip:SetClipsChildren(true)
    strip.band = CreateFrame("Frame", nil, strip)
    strip.band:SetSize(WIDE, HIGH)
    strip.pictures = {}
    for i, name in ipairs(PLACES) do
        local one = picture(strip.band, name .. ".blp", PICTURE, HIGH, i)
        one:SetTexCoord(0, 1, TOP, FOOT)
        one:SetPoint("CENTER", strip.band, "CENTER", (i - 1) * STEP, 0)
        if i > 1 then
            local mask = strip.band:CreateMaskTexture()
            mask:SetTexture(FOLDER .. "seam.png", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetSize(PICTURE + 4, HIGH + 4) -- larger, so that one that lags cuts nothing off
            mask:SetPoint("CENTER", one, "CENTER", 0, 0)
            free(mask)
            one:AddMaskTexture(mask)
        end
        strip.pictures[i] = one
    end
    strip:SetScript("OnUpdate", ns.Guard(p, moveStrip))
end

-- One crowded picture in the two sizes it is shown in, whole. Both go to and fro, as a shimmer needs movement.
local function moveBusy(self, elapsed)
    local x = self.x + 4 * self.way * elapsed
    if x > 12 then
        x, self.way = 12, -1
    elseif x < -12 then
        x, self.way = -12, 1
    end
    self.x = x
    self.large:SetPoint("TOP", self, "TOP", x, -8)
    self.small:SetPoint("BOTTOM", self, "BOTTOM", x, 8)
end

local function makeBusy(p)
    busy = stage(520, 449)
    local back = busy:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(busy)
    back:SetColorTexture(0.03, 0.03, 0.04, 1)
    busy.large = picture(busy, "everlook.blp", 490, 245, 1)
    busy.small = picture(busy, "everlook.blp", 360, 180, 1)
    busy.x, busy.way = 0, 1
    busy:SetScript("OnUpdate", ns.Guard(p, moveBusy))
end

-- IsObjectLoaded as a word.
local function isLoaded(texture)
    if type(texture.IsObjectLoaded) ~= "function" then
        return "missing"
    end
    local ok, value = pcall(texture.IsObjectLoaded, texture)
    return ok and Show(value) or "refused"
end

-- Asked once in a session: later the files are in memory, and the answer is another one.
local function askLoaded(p)
    lost = strip.band:CreateTexture(nil, "BACKGROUND")
    local ok, took = pcall(lost.SetTexture, lost, FOLDER .. "not-there.blp")
    Line(p, "SetTexture for a file that is not there gives: %s", ok and Show(took) or "an error")
    local there, missing = {}, {}
    local function look(when)
        there[#there + 1] = when .. " " .. isLoaded(strip.pictures[1])
        missing[#missing + 1] = when .. " " .. isLoaded(lost)
    end
    look("at once")
    for _, seconds in ipairs({ 0.1, 0.5, 2 }) do
        ns.After(p, seconds, function()
            look(seconds .. " s:")
            if seconds == 2 then
                Line(p, "IsObjectLoaded for a picture that is there: %s", table.concat(there, ", "))
                Line(p, "IsObjectLoaded for a file that is not there: %s", table.concat(missing, ", "))
            end
        end)
    end
end

local function openStage(p)
    if not p.running then
        ns.Run(p)
        ns.On(p, "PLAYER_REGEN_DISABLED", function()
            Line(p, "A fight began, so the pictures are gone.")
            ns.Stop(p)
        end)
    end
end

local function speedStep(speed)
    return {
        label = "Strip: " .. speed .. " a second",
        combat = "out",
        fn = function(p)
            openStage(p)
            if busy then
                busy:Hide()
            end
            local isNew = strip == nil
            if isNew then
                makeStrip(p)
            end
            strip.speed, strip.way = speed, 1
            strip.x = STEP / 2 -- a join stands in the middle: that is what looks worst
            strip.band:SetPoint("CENTER", strip, "CENTER", -strip.x, 0)
            strip:Show()
            if isNew then
                askLoaded(p)
            end
            Line(p, "Shown: the strip at %s a second", speed)
        end,
    }
end

ns.Probe({
    id = "fly-strip",
    group = "flight",
    title = "Do the pictures move well?",
    plan = PLAN .. ", fly-strip",
    text = "On the ground, out of a fight. Press the four speeds one after another. Three pictures pass in a small window "
        .. "at the right edge of the screen; you can drag it. Look for three things: it moves without jerks, one picture "
        .. "melts softly into the next, and nothing stands out of the window. At 0.03 it almost stands still: look for "
        .. "half a minute whether it hops. Then press the fifth button, and look whether fine lines and roofs shimmer.",
    steps = {
        speedStep(50),
        speedStep(5),
        speedStep(1),
        speedStep(0.03),
        {
            label = "Busy picture, two sizes",
            combat = "out",
            fn = function(p)
                openStage(p)
                if strip then
                    strip:Hide()
                end
                if not busy then
                    makeBusy(p)
                end
                busy:Show()
                Line(p, "Shown: the busy picture, 490 and 360 wide")
            end,
        },
        {
            label = "Put the pictures away",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = function()
        if strip then
            strip:Hide()
        end
        if busy then
            busy:Hide()
        end
    end,
    question = "What did you see?",
    choices = {
        "All smooth, soft and cut",
        "It jerks or hops",
        "The soft edges look wrong",
        "Pictures stand out of it",
        "The busy picture shimmers",
        "More than one is wrong",
    },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- fly-book: on the ground

local COLUMNS, ROWS, BEAT = 8, 2, 9 -- nine pictures of 8 x 2 places, one beat a second
local book

-- Our own way, if the game's fails: another part of the file, only when the picture changes.
local function stepBook(self, elapsed)
    self.time = (self.time + elapsed) % 1
    local cell = math.floor(self.time * BEAT)
    if cell ~= self.cell then
        self.cell = cell
        local column, row = cell % COLUMNS, math.floor(cell / COLUMNS)
        self.own:SetTexCoord(column / COLUMNS, (column + 1) / COLUMNS, row / ROWS, (row + 1) / ROWS)
    end
end

local function makeBook(p)
    book = stage(300, 150)
    local back = book:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(book)
    back:SetColorTexture(0.2, 0.27, 0.33, 1)
    book.game = picture(book, "gryphon.png", 128, 128, 1)
    book.game:SetPoint("LEFT", book, "LEFT", 12, 0)
    book.own = picture(book, "gryphon.png", 128, 128, 1)
    book.own:SetPoint("RIGHT", book, "RIGHT", -12, 0)
    book.time = 0
    stepBook(book, 0)
    book:SetScript("OnUpdate", ns.Guard(p, stepBook))
    -- A refusal is an answer here, so the plain pcall is right.
    local ok, err = pcall(function()
        local group = book.game:CreateAnimationGroup()
        group:SetLooping("REPEAT")
        local anim = group:CreateAnimation("FlipBook")
        anim:SetDuration(1)
        anim:SetFlipBookRows(ROWS)
        anim:SetFlipBookColumns(COLUMNS)
        anim:SetFlipBookFrames(BEAT)
        anim:SetFlipBookFrameWidth(0)
        anim:SetFlipBookFrameHeight(0)
        book.group = group
    end)
    book.answer = ok and "FlipBook was set up without an error" or "FlipBook: " .. Show(err)
end

ns.Probe({
    id = "fly-book",
    group = "flight",
    title = "Does the gryphon flap?",
    plan = PLAN .. ", fly-book",
    text = "On the ground, out of a fight. Press Show. Two gryphons come at the right edge of the screen. The left one is "
        .. "moved by the game's own animation for such pictures (FlipBook), the right one by our code. Both should beat "
        .. "their wings once a second, at one place, and only one creature should be seen on each side.",
    steps = {
        {
            label = "Show",
            combat = "out",
            fn = function(p)
                ns.Begin(p)
                openStage(p)
                if not book then
                    makeBook(p)
                end
                book:Show()
                if book.group then
                    book.group:Play()
                end
                Line(p, book.answer)
            end,
        },
        {
            label = "Put it away",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = function()
        if book then
            book:Hide()
            if book.group then
                book.group:Stop()
            end
        end
    end,
    question = "Which one flaps as it should?",
    choices = { "Both", "Only the left one", "Only the right one", "Neither" },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- DaylightUI's flight timer: found by its internals, only read

local function flightPart()
    local ok, part, module = pcall(function()
        local found = ns.Find("DaylightUI"):GetModule("QoL")
        return found.ns.Flight, found
    end)
    if ok and ns.IsTable(part) then
        return part, module
    end
end

local function savedFlight()
    local ok, flight = pcall(function()
        return ns.Find("DaylightUI.DB").Character().flight
    end)
    return ok and ns.IsTable(flight) and flight or nil
end

-- How far DaylightUI's line is, 0 to 1.
local function lineAt()
    local ok, value = pcall(function()
        return ns.Find("DaylightUIFlightTimer").f.bar:GetValue()
    end)
    return ok and number(value) or nil
end

local function tellTimer(p, part, module)
    if not part then
        Line(p, "DaylightUI's flight timer was not found. Only the game itself is watched.")
        return
    end
    local db = ns.IsTable(module.db) and module.db or {}
    Line(p, "DaylightUI's flight timer is on: %s, its welcome: %s", Show(db.flightTimer), Show(db.flightWelcome))
end

-- A post-hook can't be taken off. So each is set once, at the first Start, and asks here who listens now.
local listeners = {} -- name of the function -> { [probe] = fn }

local function hear(p, part, name, fn)
    if not part or type(part[name]) ~= "function" or type(hooksecurefunc) ~= "function" then
        Line(p, "DaylightUI's Flight.%s cannot be watched", name)
        return
    end
    if not listeners[name] then
        listeners[name] = {}
        hooksecurefunc(part, name, function(...)
            for who, heard in pairs(listeners[name]) do
                ns.Guard(who, heard)(...)
            end
        end)
    end
    listeners[name][p] = fn
end

local function deaf(p)
    for _, list in pairs(listeners) do
        list[p] = nil
    end
end

local function inAir()
    return Get("UnitOnTaxi", "player") == true
end

-- What one part finds and another needs. In memory only.
local trip = {
    points = {}, -- id -> { name, x, y }: where it is in the world
    ids = nil, -- the points of this flight, in their order
}

-- ---------------------------------------------------------------------------------------------------------------------
-- fly-map: at the flight master

-- The points of the open flight map as the game lists them, and the id of that map. nil and why when there are none.
local function readPoints()
    local ok, map = Call("GetTaxiMapID")
    if not ok or not number(map) then
        return nil, "the map's id: " .. Show(map)
    end
    local listed, list = Call("C_TaxiMap.GetAllTaxiNodes", map)
    if not listed or not ns.IsTable(list) then
        return nil, "the list of points: " .. Show(list)
    elseif #list == 0 then
        return nil, "the list of points is empty"
    end
    trip.points = {} -- only this continent: another one has the same numbers for other places
    for _, node in ipairs(list) do
        local id = ns.IsTable(node) and number(node.nodeID)
        if id and ns.IsTable(node.position) then
            local found, _, at = Call("C_Map.GetWorldPosFromMapPos", map, node.position)
            local x = found and ns.IsTable(at) and number(at.x)
            local y = x and number(at.y)
            trip.points[id] = { name = short(node.name), x = y and x, y = y }
        end
    end
    return list, map
end

-- The map under a point, by its place on the flight map.
local function mapUnder(map, node)
    local at = node.position
    local x = ns.IsTable(at) and number(at.x)
    local y = x and number(at.y)
    if not y then
        return "no place"
    end
    local ok, info = Call("C_Map.GetMapInfoAtPosition", map, x, y)
    if not ok then
        return "refused"
    elseif not ns.IsTable(info) then
        return Show(info)
    end
    return Show(info.mapID) .. " " .. Show(info.name)
end

-- Points that stand in the client twice. Which id does the game give?
local TWICE = { { "Thorium Point", 74, 75, 3206 }, { "Southshore", 14, 3207 }, { "Ratchet", 80, 3208 } }

-- How many of the ways can be read while the map is open, without a pick.
local function countWays(list)
    local reachable = ns.Find("Enum.FlightPathState.Reachable") or 1
    local all, known = 0, 0
    for _, node in ipairs(list) do
        if ns.IsTable(node) and number(node.state) == reachable and number(node.slotIndex) then
            all = all + 1
            local legs = number(Get("GetNumRoutes", node.slotIndex))
            if legs and legs > 0 and number(Get("TaxiGetNodeSlot", node.slotIndex, 1, false)) then
                known = known + 1
            end
        end
    end
    return known, all
end

local function tellMap(p)
    local list, map = readPoints()
    if not list then
        return false, map
    end
    local there, pair, placed = {}, {}, 0
    for _, node in ipairs(list) do
        if ns.IsTable(node) then
            local id = number(node.nodeID)
            if id then
                there[id] = Show(node.state)
                placed = placed + (trip.points[id] and trip.points[id].x and 1 or 0)
            end
            pair[#pair + 1] = string.format("%s %s = %s", Show(node.nodeID), short(node.name), mapUnder(map, node))
            if #pair == 2 then
                Line(p, table.concat(pair, "; "))
                pair = {}
            end
        end
    end
    if #pair > 0 then
        Line(p, pair[1])
    end
    for _, place in ipairs(TWICE) do
        local out = {}
        for i = 2, #place do
            out[#out + 1] = place[i] .. ": " .. (there[place[i]] and "state " .. there[place[i]] or "not listed")
        end
        Line(p, "%s: %s", place[1], table.concat(out, ", "))
    end
    Line(p, "Flight map %s, points listed: %d, with a place in the world: %d", Show(map), #list, placed)
    Line(p, "Ways that can be read at the opening, without a pick: %d of %d", countWays(list))
    return true
end

local function mapStep(label, more)
    return {
        label = label,
        fn = function(p)
            if p.running then
                return
            end
            if not more then
                ns.Begin(p)
            end
            ns.Run(p, LONG)
            local function read(last)
                local ok, why = tellMap(p)
                if ok or last then
                    if not ok then
                        Line(p, "The flight map could not be read: %s", why)
                    end
                    ns.Stop(p)
                end
                return ok
            end
            if
                ns.On(p, "TAXIMAP_OPENED", function()
                    Line(p, "The flight map opened.")
                    if not read() then
                        ns.After(p, 0.5, function()
                            Line(p, "Nothing in the event itself. Half a second later:")
                            read(true)
                        end)
                    end
                end)
            then
                Line(p, "Waiting. Talk to a flight master now.")
            end
        end,
    }
end

ns.Probe({
    id = "fly-map",
    group = "flight",
    title = "What does the flight map tell?",
    plan = PLAN .. ", fly-map",
    text = "Close the flight map if it is open. Press Start, then talk to a flight master. When his map opens, the ids, "
        .. "the names and the zone of all points on it are written down, and the line ends by itself. You need not fly. "
        .. "If you get to the other continent, or play the other faction, press the second button there: it adds to the "
        .. "list, and the first one begins anew.",
    steps = { mapStep("Start"), mapStep("Add another flight map", true), stopStep },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- fly-route: from the pick to the take-off

local function tellSaved(p)
    local saved = savedFlight()
    if not saved then
        Line(p, "DaylightUI's saved flight: none")
        return
    end
    Line(
        p,
        "DaylightUI's saved flight: key %s, from %s to %s, its guess %s s, sure: %s",
        Show(saved.key),
        short(saved.from),
        short(saved.name),
        Show(saved.guess),
        Show(saved.sure)
    )
    local stops, names, rising, before = {}, {}, true, 0
    for i, at in ipairs(ns.IsTable(saved.stops) and saved.stops or {}) do
        stops[i] = Show(at)
        local share = number(at)
        rising = rising and share ~= nil and share > before and share < 1
        before = share or before
    end
    for i, name in ipairs(ns.IsTable(saved.names) and saved.names or {}) do
        names[i] = short(name)
    end
    Line(
        p,
        "Its stops: %s. Shares: %s. Each between 0 and 1, and rising: %s",
        #names > 0 and table.concat(names, ", ") or "none",
        #stops > 0 and table.concat(stops, ", ") or "none",
        rising and "yes" or "no"
    )
end

-- The ids of the way to a slot, by DaylightUI's own reading.
local function idsOf(part, slot)
    local ok, hops = pcall(part.Hops, slot)
    if not ok or not ns.IsTable(hops) or not ns.IsTable(hops[1]) then
        return nil, Show(hops)
    end
    local ids = { number(hops[1][1]) }
    for _, hop in ipairs(hops) do
        ids[#ids + 1] = ns.IsTable(hop) and number(hop[2]) or nil
    end
    if #ids ~= #hops + 1 then
        return nil, "not all ids can be read"
    end
    return ids
end

local function startRoute(p)
    if p.running then
        return
    end
    ns.Begin(p)
    trip.ids = nil
    ns.Run(p, LONG)
    local part, module = flightPart()
    tellTimer(p, part, module)
    p.open, p.picked = nil, nil
    ns.On(p, "TAXIMAP_OPENED", function()
        p.open = true
        readPoints()
    end)
    ns.On(p, "TAXIMAP_CLOSED", function()
        p.open = false
        if p.picked then
            Line(p, "The flight map closed %.2f s after the pick", GetTime() - p.picked)
        end
    end)
    hear(p, part, "OnTake", function(slot)
        p.picked = GetTime()
        trip.ids = nil
        local count = Get("NumTaxiNodes")
        Line(
            p,
            "A point was picked, slot %s. The map had closed before: %s. Points the game still lists: %s",
            Show(slot),
            p.open == false and "yes" or p.open and "no" or "cannot tell",
            Show(count)
        )
        local ids, why = idsOf(part, slot)
        trip.ids = ids
        Line(p, "Flight.Hops in our hook: %s", ids and table.concat(ids, " > ") or "nothing, " .. why)
        -- One line of waiting for each pick; the newest counts.
        local pick = p.picked
        local function wait()
            if p.picked ~= pick then
                return
            elseif inAir() then
                Line(p, "In the air %.0f s after the pick", GetTime() - pick)
                ns.After(p, 1, function()
                    tellSaved(p)
                    ns.Stop(p)
                end)
            elseif GetTime() - pick > 15 then
                Line(p, "No take-off in 15 seconds after the pick. Pick again.")
                p.picked = nil
            else
                ns.After(p, 0.5, wait)
            end
        end
        ns.After(p, 0.5, wait)
    end)
    Line(p, "Waiting for your pick on the flight map.")
end

-- ---------------------------------------------------------------------------------------------------------------------
-- fly-air: once a second in the air

local MOST_ZONES = 24 -- lines, so that the sums at the end still find room
local NEAR = 500 -- yards: a point this close was flown over, or nearly
local ZONE_EVENTS = { "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA" }

-- How close we came to each point, and when.
local function measure(air, x, y, second)
    for id, point in pairs(trip.points) do
        if point.x then
            local dx, dy = point.x - x, point.y - y
            local far = math.sqrt(dx * dx + dy * dy)
            local best = air.close[id]
            if not best then
                best = { far = far }
                air.close[id] = best
            end
            if far <= best.far then
                best.far, best.second, best.line = far, second, lineAt()
            end
        end
    end
end

local function look(p)
    local air = p.air
    local second = GetTime() - air.start
    air.seconds = air.seconds + 1

    local zone = told("GetZoneText")
    local map = told("C_Map.GetBestMapForUnit", "player")
    if zone ~= air.zone or map ~= air.map then
        air.changes = air.changes + 1
        if air.changes <= MOST_ZONES then
            Line(p, "%.0f s: zone %s, map %s", second, zone == "" and "(empty)" or zone, map)
        end
        air.zone, air.map = zone, map
    end
    local sub = told("GetSubZoneText")
    if sub ~= air.sub then
        air.sub, air.subs = sub, air.subs + 1
    end

    local ok, x, y = Call("UnitPosition", "player")
    if not ok then
        air.why = Show(x)
    elseif IsSecret(x) or IsSecret(y) then
        air.why = "secret"
    elseif not (number(x) and number(y)) then
        air.why = "gives nothing"
    else
        air.read = air.read + 1
        if air.x and (air.x ~= x or air.y ~= y) then
            air.moved = air.moved + 1
        end
        air.x, air.y = x, y
        measure(air, x, y, second)
    end

    local banner = ns.Find("DaylightUIZoneTitle")
    local shown = ns.IsTable(banner) and banner:IsShown() == true
    if shown and not air.banner then
        air.banners = air.banners + 1
    end
    air.banner = shown
end

local function tellClose(p, air)
    local onWay, list = {}, {}
    for i, id in ipairs(trip.ids or {}) do
        onWay[id] = i
    end
    for id, best in pairs(air.close) do
        if onWay[id] or best.far <= NEAR then
            list[#list + 1] = { id = id, best = best }
        end
    end
    table.sort(list, function(a, b)
        return a.best.second < b.best.second
    end)
    for i = 1, math.min(#list, 14) do
        local id, best = list[i].id, list[i].best
        local nth = onWay[id]
        local dot = nth and number(ns.IsTable(air.stops) and air.stops[nth - 1])
        if nth == 1 then
            dot = 0
        elseif nth and nth == #trip.ids then
            dot = 1
        end
        Line(
            p,
            "%s (%d)%s: closest at second %.0f, %.0f yards. DaylightUI's line then at %s, its dot at %s",
            trip.points[id].name,
            id,
            nth and "" or ", not on the way",
            best.second,
            best.far,
            best.line and string.format("%.3f", best.line) or "nothing",
            dot and string.format("%.3f", dot) or "nothing"
        )
    end
    if #list == 0 then
        Line(p, "No point to compare with. They are known when fly-map or fly-route saw the flight map.")
    end
end

local function tellAir(p)
    local air = p.air
    p.air = nil
    Line(p, "Landed after %.0f s, looked %d times", GetTime() - air.start, air.seconds)
    if air.changes > MOST_ZONES then
        Line(p, "Changes of zone or map that were left out: %d", air.changes - MOST_ZONES)
    end
    Line(p, "The subzone changed %d times. DaylightUI's zone banner came %d times", air.subs - 1, air.banners)
    local counts = {}
    for i, event in ipairs(ZONE_EVENTS) do
        counts[i] = string.format("%s %d", event, air.events[event])
    end
    Line(p, "Events: %s", table.concat(counts, ", "))
    Line(
        p,
        "UnitPosition could be read %d times and had changed %d times%s",
        air.read,
        air.moved,
        air.why and ". Else: " .. air.why or ""
    )
    if air.read > 0 then
        tellClose(p, air)
    end
    trip.ids = nil -- the next flight has others
end

local function startAir(p)
    if p.running then
        return
    end
    ns.Begin(p)
    ns.Run(p, LONG)
    p.air = nil
    for _, event in ipairs(ZONE_EVENTS) do
        ns.On(p, event, function()
            local air = p.air
            if not air then
                return
            end
            air.events[event] = air.events[event] + 1
            if event == "ZONE_CHANGED_NEW_AREA" and air.events[event] <= 12 then
                Line(p, "%.1f s: %s, GetZoneText now: %s", GetTime() - air.start, event, told("GetZoneText"))
            end
        end)
    end
    Line(p, inAir() and "You are in the air already, so the seconds count from now." or "Waiting for the take-off.")
    local function tick()
        local up = inAir()
        if up then
            if not p.air then
                p.air = {
                    start = GetTime(),
                    seconds = 0,
                    changes = 0,
                    subs = 0,
                    banners = 0,
                    read = 0,
                    moved = 0,
                    close = {},
                    events = { ZONE_CHANGED = 0, ZONE_CHANGED_INDOORS = 0, ZONE_CHANGED_NEW_AREA = 0 },
                }
            end
            local saved = savedFlight() -- gone at the landing, so its stops are kept
            p.air.stops = saved and saved.stops or p.air.stops
            look(p)
        elseif p.air then
            tellAir(p)
            ns.Stop(p)
            return
        end
        ns.After(p, 1, tick)
    end
    tick()
end

-- ---------------------------------------------------------------------------------------------------------------------
-- fly-land: the order of things at touchdown

local BEFORE, AFTER = 3, 10 -- seconds round the touchdown that are written down

local function note(p, text, ...)
    local land = p.land
    if not land then
        return
    end
    if select("#", ...) > 0 then
        text = string.format(text, ...)
    end
    land.notes[#land.notes + 1] = { at = GetTime(), text = text }
    if not land.down and #land.notes > 40 then
        table.remove(land.notes, 1) -- what came long before the landing is of no use
    end
end

local function where()
    return string.format(
        "zone %s, subzone %s, map %s",
        told("GetZoneText"),
        told("GetSubZoneText"),
        told("C_Map.GetBestMapForUnit", "player")
    )
end

local function tellLand(p)
    local land = p.land
    p.land = nil
    for _, one in ipairs(land.notes) do
        local at = one.at - land.down
        if at >= -BEFORE then
            Line(p, "%+.2f s: %s", at, one.text)
        end
    end
    ns.Stop(p)
end

local function isUp(name)
    local frame = _G[name]
    return type(frame) == "table" and frame:IsShown() == true
end

-- Every frame, as the order counts. Until something changes it makes no table, function or text.
local function watchLanding(p)
    local land = p.land
    if not land then
        return
    end
    local onTaxi, hasControl = land.onTaxi, land.hasControl
    local ok, up = pcall(onTaxi, "player")
    if not ok or IsSecret(up) then
        Line(p, "UnitOnTaxi cannot be read: %s", ok and "secret" or "refused")
        p.land = nil
        ns.Stop(p)
        return
    end
    if up == true and not land.up then
        land.up = true
        Line(p, "In the air. The landing is awaited.")
    elseif land.up and up ~= true and not land.down then
        land.down = GetTime()
        note(p, "the taxi flag is gone; %s", where())
        for _, seconds in ipairs({ 1, 5 }) do
            ns.After(p, seconds, function()
                note(p, "%s", where())
            end)
        end
        ns.After(p, AFTER, function()
            tellLand(p)
        end)
    end
    if not land.up then
        return
    end
    if type(hasControl) == "function" then
        local asked, control = pcall(hasControl)
        if asked and not IsSecret(control) and control ~= land.control then
            land.control = control
            note(p, "HasFullControl: %s", Show(control))
        end
    end
    local welcome, zone = isUp("DaylightUIFlightWelcome"), isUp("DaylightUIZoneTitle")
    if welcome ~= land.welcome then
        land.welcome = welcome
        note(p, "DaylightUI's welcome %s", welcome and "shows" or "is hidden")
    end
    if zone ~= land.zone then
        land.zone = zone
        note(p, "DaylightUI's zone banner %s", zone and "shows" or "is hidden")
    end
end

local function startLand(p)
    if p.running then
        return
    end
    ns.Begin(p)
    if type(ns.Find("UnitOnTaxi")) ~= "function" then
        Line(p, "UnitOnTaxi is missing")
        return
    end
    ns.Run(p, LONG)
    local part, module = flightPart()
    tellTimer(p, part, module)
    p.land = {
        notes = {},
        welcome = false,
        zone = false,
        onTaxi = ns.Find("UnitOnTaxi"), -- found once, as ns.Find makes texts
        hasControl = ns.Find("HasFullControl"),
    }
    for _, event in ipairs({
        "PLAYER_CONTROL_GAINED",
        "ZONE_CHANGED",
        "ZONE_CHANGED_INDOORS",
        "ZONE_CHANGED_NEW_AREA",
    }) do
        ns.On(p, event, function()
            note(p, "%s, zone %s, subzone %s", event, told("GetZoneText"), told("GetSubZoneText"))
        end)
    end
    hear(p, part, "Update", function()
        note(p, "Flight.Update, a saved flight is there: %s", savedFlight() and "yes" or "no")
    end)
    hear(p, part, "Welcome", function(name)
        local ok, shows = pcall(part.Welcoming)
        note(p, "Flight.Welcome for %s, Welcoming() after it: %s", short(name), ok and Show(shows) or "refused")
    end)
    hear(p, part, "OnEarly", function()
        Line(p, "An early landing was asked for.")
    end)
    Line(p, inAir() and "You are in the air already." or "Waiting for the take-off.")
    p.frame:SetScript(
        "OnUpdate",
        ns.Guard(p, function()
            watchLanding(p)
        end)
    )
end

ns.Probe({
    id = "fly-route",
    group = "flight",
    title = "Which points will you fly over?",
    plan = PLAN .. ", fly-route",
    text = "On the ground, with the flight map closed. Press the first button: it starts this line and the next two in one "
        .. "go. Then open the flight map and pick a point with at least one stop on the way, best over a zone border. "
        .. "Fly to the end, do not reload, and do not land early this time. All three end by themselves, the last one 10 "
        .. "seconds after the landing. They only watch.",
    steps = {
        {
            label = "Start this and the next two",
            fn = function(p)
                startRoute(p)
                for id, start in pairs({ ["fly-air"] = startAir, ["fly-land"] = startLand }) do
                    local other = ns.byId[id]
                    ns.Guard(other, start)(other)
                end
            end,
        },
        { label = "Start only this", fn = startRoute },
        stopStep,
    },
    stop = deaf,
})

ns.Probe({
    id = "fly-air",
    group = "flight",
    title = "What can be read in the air?",
    plan = PLAN .. ", fly-air",
    text = "The line above starts this one too. Alone: press Start before you take off, or in the air. Once a second it asks "
        .. "for the zone, the map and your position in the world, and how close you come to each flight point. That says "
        .. "how many seconds DaylightUI's dots are off. It ends at the landing.",
    steps = { { label = "Start", fn = startAir }, stopStep },
    stop = function(p)
        p.air = nil
    end,
})

ns.Probe({
    id = "fly-land",
    group = "flight",
    title = "What happens at the landing, in which order?",
    plan = PLAN .. ", fly-land",
    text = "The first of these three lines starts this one too. Alone: press Start before the landing. Fly to the end, and "
        .. "stand still for 10 seconds after it. Then the order and the times come: the taxi flag, your control, the "
        .. "zone, and DaylightUI's welcome and zone banner. Second 0 is when the taxi flag goes.",
    steps = { { label = "Start", fn = startLand }, stopStep },
    stop = function(p)
        p.land = nil
        deaf(p)
    end,
})

-- ---------------------------------------------------------------------------------------------------------------------
-- fly-early: the one that changes a flight

local function landEarly(p)
    if p.running then
        Line(p, "It was asked already. Wait for the landing.")
        return
    end
    ns.Begin(p)
    if not inAir() then
        Line(p, "Nothing was asked: you are not on a flight path.")
        return
    end
    ns.Run(p, LONG)
    local part = flightPart()
    local blocked, pressed = false, GetTime()
    for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
        ns.On(p, event, function(who, call)
            -- The game may blame DaylightUI, whose function it is.
            if words(who) and (who == ns.NAME or string.find(who, "^DaylightUI")) then
                blocked = true
                Line(p, "%s: blamed on %s, call %s", event, Show(who), Show(call))
            end
        end)
    end
    Line(p, "Asked in %s", where())
    local saved = savedFlight()
    local ok, err, way
    if part and type(part.LandEarly) == "function" and saved then
        way = "DaylightUI's Flight.LandEarly"
        ok, err = pcall(part.LandEarly)
    else
        way = "the game's TaxiRequestEarlyLanding"
        ok, err = Call("TaxiRequestEarlyLanding")
    end
    Line(p, "%s: %s", way, ok and "called without an error" or Show(err))
    ns.After(p, 1, function()
        local now = savedFlight()
        Line(
            p,
            "A word of a block: %s. DaylightUI goes to %s now, its early stop: %s",
            blocked and "yes" or "no",
            now and short(now.name) or "nothing",
            now and Show(now.landAt) or "nothing"
        )
    end)
    local function wait()
        if inAir() then
            ns.After(p, 1, wait)
            return
        end
        Line(p, "Landed %.0f s after the press: %s", GetTime() - pressed, where())
        ns.Stop(p)
    end
    ns.After(p, 1, wait)
end

ns.Probe({
    id = "fly-early",
    group = "flight",
    title = "May our button land you early?",
    plan = PLAN .. ", fly-early",
    text = "THIS ONE CHANGES YOUR FLIGHT. Do it on a second flight, with at least one stop still ahead. In the air, press the "
        .. "button once: it asks the game to set you down at the next flight point, as the game's own leave button does. "
        .. "Then wait until you have landed, and answer the question. If a message about a blocked action comes, press "
        .. "Ignore in it, not Disable. You can fly on from there.",
    steps = { { label = "Land early now, at the next point", combat = "out", fn = landEarly }, stopStep },
    question = "Where did you land?",
    choices = { "At the next flight point", "At the chosen end", "A message said it was blocked" },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- fly-creature: optional

local model

ns.Probe({
    id = "fly-creature",
    group = "flight",
    title = "Optional: what carries you?",
    plan = PLAN .. ", fly-creature",
    text = "In the air. Press the button, and pick what you ride. A small figure of you comes at the right edge of the screen "
        .. "for three seconds: the game may give its numbers only for a figure that shows. It is worth a second look from a "
        .. "night elf or a Forsaken flight point. Each press adds a line; note your pick when you do it more than once.",
    steps = {
        {
            label = "Write down what carries me",
            combat = "out",
            fn = function(p)
                if p.running then
                    return
                elseif not inAir() then
                    Line(p, "Nothing was read: you are not on a flight path.")
                    return
                end
                ns.Run(p, 60)
                if not model then
                    model = CreateFrame("PlayerModel", nil, UIParent)
                    model:SetSize(140, 140)
                    model:SetPoint("RIGHT", UIParent, "RIGHT", -16, 0)
                end
                model:Show()
                model:SetUnit("player")
                ns.After(p, 3, function()
                    local function answer(method)
                        if type(model[method]) ~= "function" then
                            return "missing"
                        end
                        local ok, value = pcall(model[method], model)
                        return ok and Show(value) or "refused"
                    end
                    local saved = savedFlight()
                    Line(
                        p,
                        "Flight %s, faction %s: display id %s, model file %s",
                        saved and Show(saved.key) or "not known",
                        told("UnitFactionGroup", "player"),
                        answer("GetDisplayInfo"),
                        answer("GetModelFileID")
                    )
                    ns.Stop(p)
                end)
            end,
        },
        stopStep,
    },
    stop = function()
        if model then
            model:Hide()
        end
    end,
    question = "What carries you?",
    choices = { "Gryphon", "Hippogryph", "Wind rider", "Bat", "Something else" },
})
