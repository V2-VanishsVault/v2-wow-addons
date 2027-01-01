-- The festive decorations (Festive/): that nothing of ours is there while they are off, which holiday the calendar's
-- answers mean, in any language and with secret values, our own dates, when the calendar is asked, what hangs and moves,
-- the previews and the page. How it looks is judged on the sheet of scripts/festive-textures.ts and in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")

local LONG = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

local function at(y, m, d, hour, minute)
    return { year = y, month = m, monthDay = d, hour = hour or 0, minute = minute or 0, weekday = 1 }
end

-- An event of the calendar, listed on the days from one to the other of one month.
local function event(id, title, from, to, kind)
    return { id = id, title = title, from = from, to = to, kind = kind or "HOLIDAY" }
end

local function boot(saved, today, events)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local t = { session = session, env = env, world = world, seen = {}, events = events or {} }
    t.now = today or at(2026, 7, 20, 12)
    t.asked, t.shown = 0, nil -- the month the calendar shows, as year * 12 + month
    env.C_DateAndTime = {
        GetCurrentCalendarTime = function()
            return t.now
        end,
    }
    env.IsInInstance = function()
        return t.inside == true, t.inside and "party" or "none"
    end
    local function on(offset, day)
        local month = (t.shown or 0) + offset
        local stamp = month * 100 + day
        local out = {}
        for _, e in ipairs(t.events) do
            local first = (e.from.year * 12 + e.from.month) * 100 + e.from.monthDay
            local last = (e.to.year * 12 + e.to.month) * 100 + e.to.monthDay
            if stamp >= first and stamp <= last then
                out[#out + 1] = e
            end
        end
        return out
    end
    env.C_Calendar = {
        OpenCalendar = function()
            t.asked = t.asked + 1
        end,
        SetAbsMonth = function(m, y)
            t.shown = y * 12 + m
        end,
        GetMonthInfo = function(offset)
            if not t.shown then
                return { year = 0, month = 0, numDays = 0 }
            end
            local month = t.shown + (offset or 0) - 1
            return { year = math.floor(month / 12), month = month % 12 + 1, numDays = LONG[month % 12 + 1] }
        end,
        GetNumDayEvents = function(offset, day)
            return #on(offset, day)
        end,
        GetDayEvent = function(offset, day, i)
            local e = on(offset, day)[i]
            local function maybe(value)
                return t.secret and Harness.secret(value) or value
            end
            return e
                and {
                    eventID = maybe(e.id),
                    title = maybe(e.title),
                    calendarType = maybe(e.kind),
                    startTime = not e.noTimes and e.from or nil,
                    endTime = not e.noTimes and e.to or nil,
                }
        end,
    }
    env.geterrorhandler = function()
        return function(message)
            t.seen[#t.seen + 1] = message
        end
    end
    local dui = Daylight.install(session, { saved = { Lustre = { festive = saved } } })
    t.dui, t.fake = dui, dui.fake
    t.ns = session:load("Lustre")
    dui.fake.login()

    function t.make(kind, w, h, parts)
        local frame = env.CreateFrame("Frame", nil, env.UIParent)
        frame:SetSize(w, h)
        frame:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 100)
        dui.fake.frames[kind] = dui.fake.frames[kind] or {}
        table.insert(dui.fake.frames[kind], { frame = frame, parts = parts })
        dui.fake.fire("FrameMade", kind, frame, "player")
        t.settle()
        return frame
    end
    -- What is due in this moment, but no timer that waits for a day or for the end of a preview.
    function t.settle()
        local later = world.timers
        world.timers = {}
        for _, fn in ipairs(later) do
            if not t.late[fn] then
                fn()
            else
                table.insert(world.timers, fn)
            end
        end
    end
    function t.spots()
        local out = {}
        if t.ns.Festive.art then
            t.ns.Festive.art:Each(function(spot)
                out[#out + 1] = spot
            end)
        end
        table.sort(out, function(a, b)
            return a.seed < b.seed
        end)
        return out
    end
    function t.events_(name)
        return next(world.events[name] or {}) ~= nil
    end
    return t
end

-- The timers of the festive decorations, kept apart from the ones of the next moment.
local function timed(saved, today, events)
    local late, timers = setmetatable({}, { __mode = "k" }), {}
    local new = Harness.new
    Harness.new = function(...)
        local session = new(...)
        local real = session.env.C_Timer.NewTimer
        session.env.C_Timer.NewTimer = function(seconds, fn)
            local handle = real(seconds, fn)
            late[session.world.timers[#session.world.timers]] = true
            handle.seconds, handle.fn = seconds, fn
            timers[#timers + 1] = handle
            return handle
        end
        return session
    end
    -- boot() uses these while it logs in.
    local ok, t = pcall(function()
        return boot(saved, today, events)
    end)
    Harness.new = new
    if not ok then
        error(t, 0)
    end
    t.late, t.timers = late, timers
    function t.waiting()
        local out = {}
        for _, handle in ipairs(timers) do
            if not handle.cancelled and not handle.done then
                out[#out + 1] = handle
            end
        end
        return out
    end
    function t.ring()
        local handle = t.waiting()[1]
        handle.done = true
        handle.fn(handle)
        t.settle()
    end
    t.settle()
    return t
end

local function pieces(spot, pool)
    local out = {}
    for _, texture in ipairs(spot.pools[pool] or {}) do
        if texture:IsShown() then
            out[#out + 1] = texture
        end
    end
    return out
end

local WINTER = event(141, "Feast of Winter Veil", at(2026, 12, 16, 6), at(2027, 1, 2, 6))

describe("Lustre's own dates of the holidays", function()
    it("knows Easter, the moon's holidays and the turn of a year", function()
        local t = timed()
        local Calendar = t.ns.FestiveCalendar
        local function own(id, year)
            local first, last = Calendar.Own(id, year)
            return Calendar.Day(first) .. " - " .. Calendar.Day(last)
        end
        assert.equals("5 Apr 2026 - 12 Apr 2026", own("noblegarden", 2026))
        assert.equals("28 Mar 2027 - 4 Apr 2027", own("noblegarden", 2027))
        assert.equals("16 Apr 2028 - 23 Apr 2028", own("noblegarden", 2028))
        assert.equals("16 Dec 2026 - 2 Jan 2027", own("winterveil", 2026))
        assert.equals("16 Feb 2026 - 2 Mar 2026", own("lunar", 2026))
        assert.equals("22 Sep 2026 - 29 Sep 2026", own("harvest", 2026))
        assert.equals("18 Oct 2028 - 1 Nov 2028", own("hallowsend", 2028))
        assert.equals("4 Feb 2040 - 18 Feb 2040", own("lunar", 2040)) -- past the table: about right
        for _, holiday in ipairs(t.ns.FestiveArt.HOLIDAYS) do
            local first, last = Calendar.Own(holiday.id, 2027)
            assert.truthy(last > first)
        end
    end)

    it("takes the one that began last when two are at once, and says when that changes", function()
        local t = timed()
        local Calendar = t.ns.FestiveCalendar
        local first = Calendar.Own("harvest", 2026)
        local id, from = Calendar.Pick({}, first + 10)
        assert.equals("harvest", id) -- Brewfest is on as well
        assert.equals("own", from)
        local change = select(3, Calendar.Pick({}, first - 10))
        assert.equals(first, change)
        assert.equals(nil, (Calendar.Pick({}, (Calendar.Own("midsummer", 2026)) - 1)))
    end)
end)

describe("the holiday of the game's calendar", function()
    local function pick(today, events, tweak)
        local t = timed({ mode = "never" }, today, events)
        if tweak then
            tweak(t)
        end
        local Calendar = t.ns.FestiveCalendar
        local list, why = Calendar.Read(-1, 1)
        local id, from = Calendar.Pick(list, Calendar.Now())
        assert.same({}, t.seen)
        return id, from, list, why
    end

    it("knows a holiday by its number near our dates, whatever its title", function()
        local id, from, list = pick(at(2026, 12, 20), { event(141, "Winterhauchfest", WINTER.from, WINTER.to) })
        assert.equals("winterveil", id)
        assert.equals("calendar", from)
        assert.equals(1, #list) -- once, over two months
    end)

    it("knows the Lunar Festival by its number when it begins two weeks before the new year of the moon", function()
        local id, from = pick(at(2026, 2, 4), { event(327, "Mondfest", at(2026, 2, 2, 10), at(2026, 3, 2, 10)) })
        assert.equals("lunar", id)
        assert.equals("calendar", from)
    end)

    it("does not trust a number at another time of the year", function()
        assert.equals(nil, (pick(at(2026, 8, 5), { event(141, "Etwas", at(2026, 8, 1), at(2026, 8, 10)) })))
    end)

    it("knows it by the English title when Forever has it at another time", function()
        local id, from =
            pick(at(2026, 8, 5), { event(9001, "Midsummer Fire Festival", at(2026, 8, 1), at(2026, 8, 10)) })
        assert.equals("midsummer", id)
        assert.equals("calendar", from)
    end)

    it("knows it by its dates alone, but not when two of ours or two of the calendar fit", function()
        local id, from = pick(at(2026, 6, 25), { event(7, "Sonnenwendfest", at(2026, 6, 21, 10), at(2026, 7, 5, 10)) })
        assert.equals("midsummer", id)
        assert.equals("calendar", from)
        local _, both = pick(at(2026, 6, 25), {
            event(7, "Eins", at(2026, 6, 21), at(2026, 7, 5)),
            event(8, "Zwei", at(2026, 6, 20), at(2026, 7, 4)),
        })
        assert.equals("own", both)
        -- In 2027 the Lunar Festival and Love is in the Air begin on the same day.
        local _, two = pick(at(2027, 2, 8), { event(7, "Eins", at(2027, 2, 5), at(2027, 2, 19)) })
        assert.equals("own", two)
    end)

    it("does not take a short or a weekly event for a holiday", function()
        local _, from = pick(at(2026, 9, 20, 5), { event(50, "Piratentag", at(2026, 9, 19), at(2026, 9, 20)) })
        assert.equals("own", from)
        local _, weekly =
            pick(at(2026, 6, 25), { event(7, "Woche", at(2026, 6, 21), at(2026, 7, 5), "BATTLEGROUND_BONUS") })
        assert.equals("own", weekly)
    end)

    it("ends with the hour of the calendar, and the calendar decides over our own dates", function()
        local events = { event(341, "Midsummer Fire Festival", at(2026, 6, 23, 10), at(2026, 7, 7, 10)) }
        assert.equals(nil, (pick(at(2026, 6, 23, 9), events)))
        assert.equals("midsummer", (pick(at(2026, 6, 23, 10), events)))
        assert.equals("midsummer", (pick(at(2026, 7, 7, 9), events)))
        assert.equals(nil, (pick(at(2026, 7, 7, 11), events)))
    end)

    it("joins the days of an event that does not say when it starts and ends", function()
        local one = event(1, "Fest", at(2026, 6, 21), at(2026, 7, 5))
        one.noTimes = true
        local id, from, list = pick(at(2026, 6, 25), { one })
        assert.equals(1, #list)
        assert.equals("midsummer", id)
        assert.equals("calendar", from)
    end)

    it("reads the right month while the player looks at another one", function()
        local id, from = pick(at(2026, 12, 20), { WINTER }, function(t)
            t.shown = 2025 * 12 + 3
        end)
        assert.equals("winterveil", id)
        assert.equals("calendar", from)
    end)

    it("reads nothing that is secret, and nothing in a dungeon", function()
        local id, from, list, why = pick(at(2026, 12, 20), { WINTER }, function(t)
            t.secret = true
        end)
        assert.equals(nil, list)
        assert.truthy(why:find("secret", 1, true))
        assert.equals("winterveil", id)
        assert.equals("own", from)
        local _, _, none = pick(at(2026, 12, 20), { WINTER }, function(t)
            t.inside = true
        end)
        assert.equals(nil, none)
    end)
end)

describe("Festive", function()
    it("is off at first: no event, no timer, no question to the calendar, nothing on a frame", function()
        local t = timed(nil, at(2026, 12, 20), { WINTER })
        t.make("unit", 200, 50)
        assert.equals(nil, t.ns.Festive.art)
        assert.equals(0, #t.waiting())
        assert.equals(0, t.asked)
        assert.equals(false, t.events_("CALENDAR_UPDATE_EVENT_LIST"))
        assert.equals(nil, t.ns.Festive.Now())
    end)

    it("hangs up the holiday of the calendar once that has answered, and then stops listening", function()
        local t = timed({ mode = "real" }, at(2026, 12, 20, 12), {})
        t.make("unit", 200, 50)
        assert.equals(1, t.asked)
        assert.equals("winterveil", t.ns.Festive.Now())
        assert.equals("own", select(2, t.ns.Festive.Today()))
        assert.equals(true, t.events_("CALENDAR_UPDATE_EVENT_LIST"))
        t.events = { WINTER }
        t.session:fire("CALENDAR_UPDATE_EVENT_LIST")
        assert.equals("calendar", select(2, t.ns.Festive.Today()))
        assert.equals(false, t.events_("CALENDAR_UPDATE_EVENT_LIST"))
        assert.equals(1, t.asked)
        assert.equals(1, #t.spots())
        assert.equals(1, #t.waiting())
        assert.equals(12 * 3600 + 5, t.waiting()[1].seconds) -- midnight
        assert.same({}, t.seen)
    end)

    it("stops listening after some empty answers", function()
        local t = timed({ mode = "real" }, at(2026, 7, 20, 12), {})
        for _ = 1, 5 do
            assert.equals(true, t.events_("CALENDAR_UPDATE_EVENT_LIST"))
            t.session:fire("CALENDAR_UPDATE_EVENT_LIST")
        end
        assert.equals(false, t.events_("CALENDAR_UPDATE_EVENT_LIST"))
        assert.equals(1, t.asked)
        assert.equals(0, #t.spots())
    end)

    it("goes on listening while the calendar's answers are secret", function()
        local t = timed({ mode = "real" }, at(2026, 12, 20, 12), { WINTER })
        t.ns.Set("festive.mode", "never")
        t.secret = true
        t.ns.Set("festive.mode", "real")
        for _ = 1, 8 do
            t.session:fire("CALENDAR_UPDATE_EVENT_LIST")
        end
        assert.equals(true, t.events_("CALENDAR_UPDATE_EVENT_LIST"))
        assert.equals("own", select(2, t.ns.Festive.Today()))
        t.secret = false
        t.session:fire("CALENDAR_UPDATE_EVENT_LIST")
        assert.equals("calendar", select(2, t.ns.Festive.Today()))
        assert.equals(false, t.events_("CALENDAR_UPDATE_EVENT_LIST"))
        assert.same({}, t.seen)
    end)

    it("asks again soon when the game does not tell the date yet", function()
        local t = timed({ mode = "never" }, at(2026, 12, 20, 12), { WINTER })
        t.make("unit", 200, 50)
        local now = t.now
        t.now = nil
        t.ns.Set("festive.mode", "real")
        assert.equals(nil, t.ns.Festive.Now())
        assert.equals(1, #t.waiting())
        t.ns.Set("festive.mode", "never")
        assert.equals(0, #t.waiting())
        t.ns.Set("festive.mode", "real")
        t.now = now
        t.ring()
        assert.equals("winterveil", t.ns.Festive.Now())
        assert.equals(1, #t.waiting())
        assert.same({}, t.seen)
    end)

    it("lights only a few lamps where frames stand close together", function()
        local t = timed({ mode = "winterveil", amount = 1 })
        for _ = 1, 40 do
            t.make("raid", 80, 36)
        end
        local lights = 0
        for _, spot in ipairs(t.spots()) do
            lights = lights + #pieces(spot, "lamps") -- those that move
        end
        assert.equals(40, #t.spots())
        assert.truthy(lights > 40 and lights <= 240, lights)
    end)

    it("asks again the next day, and takes the decorations down when the holiday is over", function()
        local t = timed({ mode = "real" }, at(2027, 1, 1, 22), { WINTER })
        t.make("unit", 200, 50)
        assert.equals(1, #t.spots())
        t.now = at(2027, 1, 2, 0, 1)
        t.ring()
        assert.equals(2, t.asked)
        assert.equals(1, #t.spots())
        assert.equals(6 * 3600 + 5, t.waiting()[1].seconds) -- until it ends at six
        t.now = at(2027, 1, 2, 6, 1)
        t.ring()
        assert.equals(2, t.asked)
        assert.equals(0, #t.spots())
        assert.equals(1, #t.waiting())
    end)

    it("waits outside a dungeon, and uses our own dates until then", function()
        local events = { event(341, "Midsummer Fire Festival", at(2026, 6, 24), at(2026, 7, 8)) }
        local t = timed({ mode = "never" }, at(2026, 6, 22), events)
        t.inside = true
        t.ns.Set("festive.mode", "real")
        assert.equals(0, t.asked)
        assert.equals("own", select(2, t.ns.Festive.Today()))
        t.inside = false
        t.session:fire("PLAYER_ENTERING_WORLD")
        assert.equals(1, t.asked)
        assert.equals(nil, (t.ns.Festive.Today()))
        t.session:fire("PLAYER_ENTERING_WORLD")
        assert.equals(1, t.asked)
        assert.same({}, t.seen)
    end)

    it("always shows the picked one, without a timer or the calendar, and leaves nothing when it is off", function()
        local t = timed({ mode = "brewfest" })
        t.make("unit", 200, 50)
        local spot = t.spots()[1]
        assert.equals(0, t.asked)
        assert.equals(0, #t.waiting())
        assert.truthy(pieces(spot, "garland")[1]:GetTexture():find("brewfest%-strip"))
        t.ns.Set("festive.mode", "love")
        assert.truthy(pieces(spot, "garland")[1]:GetTexture():find("love%-strip"))
        t.ns.Set("festive.mode", "real")
        assert.equals(0, #t.spots()) -- no holiday in July
        t.ns.Set("festive.mode", "never")
        assert.equals(false, spot.root:IsShown())
        assert.equals(0, #t.waiting())
        assert.equals(false, t.events_("PLAYER_ENTERING_WORLD") and t.events_("CALENDAR_UPDATE_EVENT_LIST"))
        for _, pool in pairs(spot.pools) do
            for _, texture in ipairs(pool) do
                assert.equals(false, texture:IsShown())
                assert.truthy(not texture.group or not texture.group._playing)
            end
        end
        assert.same({}, t.seen)
    end)

    it("dresses every kind of frame with every holiday, large and small, with few and many pieces", function()
        local t = timed({ mode = "winterveil" })
        t.make("unit", 200, 50)
        t.make("actionbutton", 36, 36)
        t.make("infopanel", 12, 10)
        t.make("window", 1400, 700)
        local portrait = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        portrait:SetSize(60, 60)
        local frame = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        frame:SetSize(200, 50)
        t.fake.frames.unit = { { frame = frame, parts = { portrait = portrait } } }
        frame.ringFile = "x\\portrait-band.png"
        t.fake.fire("FrameStyled", "unit", frame, "player")
        t.settle()
        local rounds = 0
        for _, holiday in ipairs(t.ns.FestiveArt.HOLIDAYS) do
            for _, amount in ipairs({ 0.2, 1 }) do
                t.ns.Set("festive.mode", holiday.id)
                t.ns.Set("festive.amount", amount)
                for _, spot in ipairs(t.spots()) do
                    assert.truthy(#pieces(spot, "garland") + #pieces(spot, "wreath") > 0)
                    rounds = rounds + (spot.r and 1 or 0)
                end
            end
        end
        assert.equals(16, rounds)
        assert.same({}, t.seen)
    end)

    it("puts no pumpkin on a name that stands close to the corner", function()
        local t = timed()
        local art = t.ns.FrameArt.New({
            dress = function(spot)
                spot.holes = { tab = { 6, 120 } }
                t.ns.FestiveArt.Dress(spot, "hallowsend", 1)
            end,
        })
        local frame = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        frame:SetSize(300, 50)
        local spot = art:Adopt(frame, "unit")[1]
        local corners = 0
        for _, pool in ipairs({ "cluster", "knot" }) do
            for _, texture in ipairs(pieces(spot, pool)) do
                assert.equals("TOPRIGHT", (select(3, texture:GetPoint(1))))
                corners = corners + 1
            end
        end
        assert.equals(1, corners)
    end)

    it("bends the garland round a portrait into one closed ring", function()
        local t = timed()
        local frame = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        frame:SetSize(70, 70)
        local art = t.ns.FrameArt.New({
            dress = function(spot)
                t.ns.FestiveArt.Dress(spot, "harvest", 1)
            end,
        })
        local spot = art:Adopt(frame, "unit", { round = true })[1]
        local ring = pieces(spot, "wreath")
        assert.truthy(#ring >= 20)
        local function corner(texture, i)
            local _, _, _, x, y = texture:GetPoint(1)
            local w, h, off = texture:GetWidth(), texture:GetHeight(), texture._vertexOffset[i]
            return x + (i <= 2 and -w or w) / 2 + off[1], y + (i % 2 == 1 and h or -h) / 2 + off[2]
        end
        for i, texture in ipairs(ring) do
            local following = ring[i % #ring + 1]
            for _, pair in ipairs({ { 3, 1 }, { 4, 2 } }) do
                local ax, ay = corner(texture, pair[1])
                local bx, by = corner(following, pair[2])
                assert.truthy(math.abs(ax - bx) < 0.01 and math.abs(ay - by) < 0.01)
            end
        end
    end)

    it("twinkles, sways and lets petals fall, each with its own switch, and all still without motion", function()
        local t = timed({ mode = "lunar" })
        t.make("unit", 260, 50)
        local spot = t.spots()[1]
        local light, petal = pieces(spot, "lights")[1], pieces(spot, "falling")[1]
        assert.equals("ADD", light:GetBlendMode())
        assert.equals(true, light.group._playing)
        assert.equals(true, petal.group._playing)
        t.ns.Set("festive.twinkle", false)
        assert.equals(false, light.group._playing)
        assert.truthy(light:IsShown() and light:GetAlpha() > 0.4)
        assert.equals(true, petal.group._playing)
        t.ns.Set("festive.moves", false)
        assert.equals(false, petal:IsShown())
        for _, hanging in ipairs(pieces(spot, "hanging")) do
            assert.equals(false, hanging.group._playing)
        end
        t.ns.Set("festive.twinkle", true)
        t.ns.Set("festive.moves", true)
        assert.equals(true, petal:IsShown())
        t.fake.motion = false
        t.fake.playerSets("general", "motion", false)
        assert.equals(false, light.group._playing)
        assert.equals(false, petal:IsShown())
    end)

    -- The lights of Winter Veil once were faint halos over bulbs that were painted lit: their animations ran, and nobody
    -- saw them. So this asks what is seen: the lamp itself goes out.
    it("lets the lamps of Winter Veil really go out and come on, each at its own time", function()
        local t = timed({ mode = "winterveil", amount = 1 })
        t.make("unit", 260, 50)
        local spot = t.spots()[1]
        local lamps, out, times, colors = pieces(spot, "lamps"), 0, {}, {}
        for _, lamp in ipairs(lamps) do
            assert.truthy(lamp:GetWidth() >= 10)
            assert.truthy(lamp:GetBlendMode() ~= "ADD") -- which is nothing on snow
            assert.equals(true, lamp.group._playing)
            assert.equals("REPEAT", lamp.group._looping)
            local low, high = 1, 0
            for _, anim in ipairs(lamp.group._animations) do
                low = math.min(low, anim._from, anim._to)
                high = math.max(high, anim._from, anim._to)
            end
            assert.truthy(high >= 0.95 and low <= 0.55)
            out = out + (low <= 0.1 and 1 or 0)
            times[lamp.anims[1]._delay .. " " .. lamp.anims[2]._delay] = true
            colors[lamp._texCoord[1]] = true
        end
        local function count(set)
            local n = 0
            for _ in pairs(set) do
                n = n + 1
            end
            return n
        end
        assert.truthy(#lamps >= 15, #lamps)
        assert.truthy(out >= #lamps / 2, out)
        assert.truthy(count(times) >= #lamps / 2)
        assert.equals(4, count(colors))
        assert.truthy(#pieces(spot, "glints") >= 2)
        -- Without twinkling all are lit, and no star stands on them.
        t.ns.Set("festive.twinkle", false)
        for _, lamp in ipairs(lamps) do
            assert.equals(false, lamp.group._playing)
            assert.equals(1, lamp:GetAlpha())
        end
        assert.equals(0, pieces(spot, "glints")[1]:GetAlpha())
        t.ns.Set("festive.twinkle", true)
        assert.equals(true, lamps[1].group._playing)
    end)

    it("paints the lamps of Winter Veil unlit, and has a light for each other thing that glows", function()
        local L = timed({ mode = "never" }).ns.FestiveLayout
        assert.truthy(#L.bulbs.winterveil.top > 5 and #L.bulbs.winterveil.low > 2)
        assert.equals(nil, L.lights.winterveil.top)
        assert.equals(nil, L.lights.winterveil.low)
    end)

    it("bends the garland along an arch, and hangs its swags from the straight foot", function()
        local t = timed({ mode = "lunar", amount = 1 })
        local frame = t.make("unit", 200, 100)
        local art = t.ns.Festive.art
        art:Leave(frame)
        local spot = art:Adopt(frame, "dayarc", { arch = true })[1]
        assert.truthy(#pieces(spot, "wreath") >= 12)
        assert.equals(0, #pieces(spot, "garland"))
        assert.equals(1, #pieces(spot, "swags"))
        for _, piece in ipairs(pieces(spot, "wreath")) do
            local _, _, on, x, y = piece:GetPoint(1)
            assert.equals("BOTTOM", on)
            assert.truthy(math.abs((x / 100) ^ 2 + (y / 100) ^ 2 - 1) < 0.02)
        end
    end)

    it("starts its animations again when a frame comes back into sight", function()
        local t = timed({ mode = "lunar" })
        local frame = t.make("unit", 260, 50)
        local light = pieces(t.spots()[1], "lights")[1]
        frame:Hide()
        assert.equals(false, light.group._playing)
        frame:Show()
        t.settle()
        assert.equals(true, light.group._playing)
    end)

    it("follows the strength and the switch of each kind", function()
        local t = timed({ mode = "harvest" })
        t.make("unit", 200, 50)
        t.make("actionbutton", 40, 40)
        assert.equals(2, #t.spots())
        t.ns.Set("festive.strength", 0.5)
        assert.equals(0.5, t.spots()[1].root:GetAlpha())
        t.ns.Set("festive.kinds.action", false)
        t.settle()
        assert.equals(1, #t.spots())
    end)

    it("hangs in front of the weather", function()
        local t = timed({ mode = "winterveil" })
        t.ns.Weather.Preview("snow")
        t.make("unit", 200, 50)
        local snow
        t.ns.Weather.art:Each(function(spot)
            snow = spot
        end)
        assert.truthy(t.spots()[1].root:GetFrameLevel() > snow.root:GetFrameLevel())
        t.ns.Weather.Preview(nil)
    end)

    it("previews a holiday while it is off, ends by itself, and leaves nothing", function()
        local t = timed()
        t.make("unit", 200, 50)
        t.ns.Festive.Preview("hallowsend")
        t.settle()
        assert.equals("hallowsend", t.ns.Festive.Previews())
        assert.equals(1, #t.waiting())
        t.ns.Festive.Preview("love")
        assert.equals(1, #t.waiting())
        assert.equals("love", t.ns.Festive.Now())
        t.ring()
        assert.equals(nil, t.ns.Festive.Previews())
        assert.equals(0, #t.spots())
        assert.equals(0, #t.waiting())
        t.ns.Festive.Preview("nothing like it")
        assert.equals(nil, t.ns.Festive.Now())
        assert.same({}, t.seen)
    end)

    it("lets go of everything after an error, and tells the game's error handler once", function()
        local t = timed({ mode = "real" }, at(2026, 12, 20), { WINTER })
        t.make("unit", 200, 50)
        t.ns.FestiveArt.Dress = function()
            error("a broken bauble")
        end
        t.make("unit", 210, 50)
        t.make("unit", 220, 50)
        assert.equals(1, #t.seen, table.concat(t.seen, " || "))
        assert.truthy(t.seen[1]:find("a broken bauble", 1, true))
        assert.equals(0, #t.spots())
        assert.equals(0, #t.waiting())
    end)

    it("writes the calendar's holidays to the chat with /dui festive", function()
        local t = timed(
            nil,
            at(2026, 12, 20),
            { WINTER, event(5, "A raid night", at(2026, 12, 21), at(2026, 12, 21), "PLAYER") }
        )
        t.fake.commands.festive()
        local chat = table.concat(t.session:chat(), "\n")
        assert.truthy(
            chat:find("141: Feast of Winter Veil, 16 Dec 2026 to 2 Jan 2027 = Winter Veil (by its number)", 1, true)
        )
        assert.equals(nil, chat:find("raid night", 1, true)) -- what players plan is nobody's business
        t.inside = true
        t.fake.commands.festive()
        chat = t.session:chat()
        assert.truthy(chat[#chat]:find("not read in a dungeon", 1, true))
        assert.same({}, t.seen)
    end)
end)

describe("the Festive page", function()
    it("shows the picked holiday, says what today is, previews and resets", function()
        local t = timed(nil, at(2026, 12, 20), { WINTER })
        local page = Pages.open(t.session, t.dui, "Lustre.festive")
        page.refresh()
        assert.equals("Winter Veil", page.title())
        local function row(label)
            for _, one in ipairs(page.rows) do
                if one.label == label then
                    return one.item
                end
            end
        end
        for _, holiday in ipairs(t.ns.FestiveArt.HOLIDAYS) do
            row("Preview " .. holiday.label).func()
            page.refresh()
            assert.equals(holiday.label, page.title())
            assert.equals(holiday.id, t.ns.Festive.Previews())
        end
        row("Preview Hallow's End").func()
        assert.equals(nil, t.ns.Festive.Previews())
        local function said(words)
            for _, one in ipairs(page.rows) do
                local label = one.item and one.item.label
                label = type(label) == "function" and label() or label
                if type(label) == "string" and label:find(words, 1, true) then
                    return true
                end
            end
            return false
        end
        t.ns.Set("festive.mode", "real")
        assert.equals(true, said("Today: Winter Veil, from the game's calendar."))
        t.ns.Set("festive.kinds.chat", false)
        t.ns.ResetFestive()
        assert.equals(true, t.ns.Get("festive.kinds.chat"))
        assert.equals("never", t.ns.Get("festive.mode"))
        assert.same({}, t.seen)
    end)

    it("has DaylightUI's own rows for every setting, and its Undo takes each back", function()
        local t = timed(nil, at(2026, 12, 20), { WINTER })
        local page = Pages.open(t.session, t.dui, "Lustre.festive")
        local shown = t.fake.openPage("Lustre.festive")
        local mode
        for _, row in ipairs(page.rows) do
            assert.is_true(row.item.type ~= "custom")
            mode = row.item.key == "festive.mode" and row.item or mode
        end
        assert.equals("dropdown", mode.type)
        assert.equals(#t.ns.Festive.MODES, #mode.order)
        assert.equals("never", mode.order[1])
        assert.is_true(page.rows[1].item.hidden())
        t.dui.Options.Set(shown, mode, "real")
        assert.equals("1 setting on this page is changed", page.rows[1].item.label())
        assert.truthy(t.dui.Options.Undo.Back())
        assert.equals("never", t.ns.Get("festive.mode"))
        assert.same({}, t.seen)
    end)

    it("leaves the preview's picture when a holiday is picked, the same one too", function()
        local t = timed(nil, at(2026, 12, 20), { WINTER })
        local page = Pages.open(t.session, t.dui, "Lustre.festive")
        local shown = t.fake.openPage("Lustre.festive")
        local first, second = t.ns.FestiveArt.HOLIDAYS[1], t.ns.FestiveArt.HOLIDAYS[2]
        t.ns.Set("festive.mode", first.id)
        page.click("Preview " .. second.label)
        assert.equals(second.label, page.title())
        t.dui.Options.Set(shown, page.row("Decorations").item, first.id)
        assert.equals(first.label, page.title())
    end)
end)
