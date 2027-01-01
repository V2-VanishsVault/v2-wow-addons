-- Day and Night (DayArc/): the time and where in the day it is, what the scene draws for it, the frame with its mover,
-- fade, timer and tooltip, the ring round the minimap, and the page.
local Info = dofile("tests/Lustre/infobar.lua")(Harness)
local Pages = dofile("tests/stubs/pages.lua")

local PATH = "addons/Lustre/DayArc/Page.lua"

-- set = saved settings under dayArc. Answers what Info.boot does, with page, and:
--   clock        { hour, minute }, what the realm says; it.state.server = the second; it.state.day = what the game
--                says, else it is day from 6 to 18, as saved
--   arc()        the frame on the screen, or nil while it is not there
--   shown()      the files drawn on it now, without folder and extension: "sky-day, land-forest, ..."
--   timer()      the seconds of the one timer, and its handle
--   mover, fade  what DaylightUI was given
local function boot(set)
    local it
    local clock, state = { 12, 0 }, { server = 20 }
    it = Info.boot({
        ledger = true,
        before = function(_, own)
            local env = own.env
            env.GetGameTime = function()
                return unpack(clock)
            end
            env.GetServerTime = function()
                return 600 + state.server
            end
            env.GetCVarBool = function()
                return false
            end
            env.date = function(format)
                return (format:gsub("%%H", "07"):gsub("%%M", "30"):gsub("%%S", "10"))
            end
            env.C_DateAndTime = env.C_DateAndTime or {}
            env.LustreLedgerDB = { sunrise = 6 * 60, sunset = 18 * 60 }
            env.C_DateAndTime.IsDayTime = function()
                if state.day ~= nil then
                    return state.day
                end
                return clock[1] >= 6 and clock[1] < 18
            end
            env.C_DateAndTime.GetSecondsUntilDailyReset = function()
                return 3600
            end
            env.C_DateAndTime.GetSecondsUntilWeeklyReset = env.C_DateAndTime.GetSecondsUntilDailyReset
            env.C_Calendar = {
                GetNumPendingInvites = function()
                    return 0
                end,
            }
            local newTicker = env.C_Timer.NewTicker
            env.C_Timer.NewTicker = function(seconds, fn)
                local handle = newTicker(seconds, fn)
                handle.seconds = seconds
                return handle
            end
            -- Every texture of a frame is kept, to ask what is drawn.
            local create = env.CreateFrame
            env.CreateFrame = function(...)
                local frame = create(...)
                frame.drawn, frame.kids = {}, {}
                local make = frame.CreateTexture
                function frame.CreateTexture(...)
                    local texture = make(...)
                    frame.drawn[#frame.drawn + 1] = texture
                    return texture
                end
                local parent = select(3, ...)
                if parent and parent.kids then
                    table.insert(parent.kids, frame)
                end
                return frame
            end
            local chunk = assert(loadfile(PATH))
            setfenv(chunk, env)
            chunk("Lustre", own.ns)
        end,
    })
    it.clock, it.state = clock, state
    it.page = Pages.open(it.session, it.dui, "Lustre.daynight")
    function it.set(key, value)
        it.ns.Set("dayArc." .. key, value)
        it.session:flush()
    end
    function it.mover()
        return it.fake.movers["plugin.Lustre.dayarc"]
    end
    function it.arc()
        local mover = it.mover()
        return mover and mover.frame:IsShown() and mover.frame or nil
    end
    -- What lies on the frame: DaylightUI's border, the picture, and what has the mouse.
    function it.box()
        return it.arc().kids[1].kids[1]
    end
    function it.view()
        return it.arc().kids[1].kids[2]
    end
    function it.textures()
        local out = {}
        for _, texture in ipairs(it.view().drawn) do
            local file = texture:GetTexture()
            if texture:IsShown() and file and texture:GetAlpha() > 0 then
                local name = file:match("([%w-]+)%.%a+$")
                local rim = not name or name:find("^rim%-") or name:find("^metal%-") or file:find("metal[\\/]")
                if not rim and name ~= "gem" then
                    out[name] = texture
                end
            end
        end
        return out
    end
    -- The pieces of the bent border: { ["rim-line"] = { textures }, ... }; "body" = the plain ones under the shading.
    function it.rim()
        local out = {}
        for _, texture in ipairs(it.view().drawn) do
            local file = texture:IsShown() and texture:GetTexture()
            local name = file and (file:find("WHITE8X8") and "body" or file:match("([%w-]+)%.%a+$"))
            if name and (name == "body" or name == "gem" or name:find("^rim%-") or file:find("metal")) then
                out[name] = out[name] or {}
                table.insert(out[name], texture)
            end
        end
        return out
    end
    function it.pick(settings)
        for key, value in pairs(settings) do
            it.ns.Set("borderFor.dayarc." .. key, value)
        end
        it.session:flush()
    end
    function it.shown()
        local out = {}
        for name in pairs(it.textures()) do
            out[#out + 1] = name
        end
        table.sort(out)
        return table.concat(out, ", ")
    end
    function it.timer()
        local found
        for _, handle in ipairs(it.world.tickers or {}) do
            if not handle.cancelled then
                assert(not found, "two timers")
                found = handle
            end
        end
        return found and found.seconds, found
    end
    function it.at(hour, minute)
        clock[1], clock[2] = hour, minute or 0
        local _, handle = it.timer()
        if handle then
            handle.fn()
        end
    end
    function it.hover()
        return it.arc().kids[1].kids[3]
    end
    for key, value in pairs(set or {}) do
        it.set(key, value)
    end
    return it
end

local function near(want, have)
    assert.truthy(math.abs(want - have) < 0.01, want .. " is not " .. tostring(have))
end

describe("the time of day", function()
    it("puts sunrise, noon and sunset at the quarters, whenever they are", function()
        local Time = boot().ns.DayTime
        for _, hours in ipairs({ { 6, 18 }, { 3, 22 }, { 10, 14 } }) do
            local rise, set = hours[1], hours[2]
            near(0, Time.Phase(0, 0, rise, set))
            near(0.25, Time.Phase(rise, 0, rise, set))
            near(0.5, Time.Phase(12, 0, rise, set))
            near(0.75, Time.Phase(set, 0, rise, set))
            local last = -1
            for minute = 0, 24 * 60 - 1 do
                local now = Time.Phase(math.floor(minute / 60), minute % 60, rise, set)
                assert.truthy(now > last and now < 1)
                last = now
            end
        end
    end)
end)

describe("the sky of the game", function()
    it("begins and ends the day when the game does, and remembers it", function()
        local it = boot({ on = true })
        local Time = it.ns.DayTime
        local function at(hour, minute, day)
            it.clock[1], it.clock[2], it.state.day = hour, minute, day
            return Time.Sky()
        end
        local phase, _, set = at(18, 5, true) -- still day, as the sky says
        assert.truthy(phase < 0.75 and phase > 0.74)
        assert.equals(18 * 60 + 6, set)
        at(20, 30, true)
        near(0.75, (at(20, 31, false)))
        assert.equals(20 * 60 + 31, it.env.LustreLedgerDB.sunset)
        near(0.75, (at(20, 20, false))) -- earlier than thought
        assert.equals(20 * 60 + 20, it.env.LustreLedgerDB.sunset)
        near(0.25, (at(5, 20, true)))
        assert.equals(5 * 60 + 20, it.env.LustreLedgerDB.sunrise)
        assert.truthy(at(5, 19, false) < 0.25)
        assert.equals(5 * 60 + 20, it.env.LustreLedgerDB.sunrise)
    end)

    it("shows the right one of sun and moon also where the clock cannot be right", function()
        local it = boot({ on = true })
        it.state.day = false
        it.at(12)
        assert.truthy(it.shown():find("moon", 1, true))
        it.state.day = true
        it.at(0)
        assert.truthy(it.shown():find("sun", 1, true))
        assert.equals(6 * 60, it.env.LustreLedgerDB.sunrise)
        assert.equals(18 * 60, it.env.LustreLedgerDB.sunset)
        assert.equals(0, #it.seen)
    end)

    -- at(hour, minute, day) is Time.Sky then, and the saved hours.
    local function sky(saved)
        local it = boot({ on = true })
        it.env.LustreLedgerDB = saved
        return function(hour, minute, day)
            it.clock[1], it.clock[2], it.state.day = hour, minute, day
            return it.ns.DayTime.Sky()
        end, function()
            return it.env.LustreLedgerDB
        end
    end

    it("does not leave the sun on the horizon for hours after a wrong sunset", function()
        local at, saved = sky({ sunrise = 330, sunset = 15 * 60 })
        for minute = 0, 14 do
            at(15, minute, true)
            assert.equals(15 * 60 + minute + 1, saved().sunset)
        end
        local phase, _, set = at(15, 15, true)
        assert.equals(21 * 60, set)
        assert.truthy(phase < 0.65)
        near(0.75, (at(20, 30, false)))
        assert.equals(20 * 60 + 30, saved().sunset) -- and the game still has the last word

        at = sky({ sunrise = 330, sunset = 15 * 60 }) -- who comes later does not wait at all
        assert.equals(21 * 60, select(3, at(17, 0, true)))
    end)

    it("does not keep a sunrise that was far too late", function()
        local at, saved = sky({ sunrise = 9 * 60 + 30, sunset = 1260 })
        assert.truthy(at(8, 0, true) > 0.3)
        assert.equals(330, saved().sunrise)
    end)

    it("learns nothing outside the hours it can keep", function()
        local at, saved = sky({ sunrise = 360, sunset = 1260 })
        assert.equals(600, select(2, at(9, 59, false)))
        assert.falsy(select(2, at(10, 0, false)))
        assert.equals(600, saved().sunrise)
        at, saved = sky({ sunrise = 360, sunset = 1260 })
        assert.falsy(select(2, at(23, 30, true)))
        assert.equals(1260, saved().sunset)
    end)

    it("agrees with the game at every minute, whenever the sun rises and sets", function()
        local it = boot({ on = true })
        for edge = 180, 600 do
            local rise, set = edge, 900 + edge - 180
            it.env.LustreLedgerDB = { sunrise = rise, sunset = set }
            for _, now in ipairs({ rise - 1, rise, set - 1, set }) do
                it.clock[1], it.clock[2] = math.floor(now / 60), now % 60
                it.state.day = now >= rise and now < set
                local phase, known = it.ns.DayTime.Sky()
                assert.equals(it.state.day, phase >= 0.25 and phase < 0.75)
                assert.equals(rise, known)
            end
        end
    end)

    it("starts with the hours players report, also after damaged ones", function()
        local it = boot({ on = true })
        for _, bad in ipairs({ {}, { sunrise = "x", sunset = 5 } }) do
            it.env.LustreLedgerDB = bad
            it.state.day = true
            local _, rise, set = it.ns.DayTime.Sky()
            assert.equals(330, rise)
            assert.equals(1260, set)
        end
    end)
end)

describe("Day and Night", function()
    it("makes nothing until it is on, and stops all of it when it is off again", function()
        local it = boot()
        assert.equals(nil, it.mover())
        assert.equals(nil, it.timer())
        assert.equals(nil, it.fake.fades["plugin.Lustre.dayarc"])
        it.set("on", true)
        local frame = it.arc()
        assert.equals(40, it.timer())
        assert.equals(frame, it.fake.fades["plugin.Lustre.dayarc"].frames()[1])
        assert.equals("Lustre.daynight", it.mover().opts.page)
        it.set("on", false)
        assert.equals(nil, it.arc())
        assert.equals(nil, it.timer())
        assert.equals(0, #it.fake.fades["plugin.Lustre.dayarc"].frames())
        assert.equals(true, it.mover().suspended)
        it.set("shape", "low")
        assert.equals(nil, it.timer())
        it.set("on", true)
        assert.equals(frame, it.arc())
        assert.equals(false, it.mover().suspended)
        assert.equals(0, #it.seen)
    end)

    it("shows sun and moon in the sky of the hour, behind the land", function()
        local it = boot({ on = true })
        assert.equals("glow-core, land-forest, sky-day, sun", it.shown())
        it.at(0)
        assert.equals("glow-core, land-forest, moon, sky-night", it.shown())
        it.at(6)
        assert.equals("glow-core, land-forest, sky-dawn, sun", (it.shown():gsub("sky%-night, ", "")))
        it.at(18)
        assert.truthy(it.shown():find("moon", 1, true))
        assert.truthy(it.shown():find("sky-dusk", 1, true))
        assert.equals(0, #it.seen)
    end)

    it("never lets the world shine through two skies that fade", function()
        local it = boot({ on = true })
        for minute = 0, 24 * 60 - 1, 7 do
            it.at(math.floor(minute / 60), minute % 60)
            local whole = false
            for name, texture in pairs(it.textures()) do
                whole = whole or name:find("^sky") ~= nil and texture:GetAlpha() == 1
            end
            assert.truthy(whole, "minute " .. minute)
        end
    end)

    it("moves the sun up from the left, highest at noon, and down on the right", function()
        for _, shape in ipairs({ "arch", "low" }) do
            local it = boot({ on = true, shape = shape })
            local function spot(hour, minute)
                it.at(hour, minute)
                local point = it.textures()[hour >= 6 and hour < 18 and "sun" or "moon"]._points[1]
                return point[4], point[5]
            end
            local width, height = it.arc():GetWidth(), it.arc():GetHeight()
            local left, low = spot(6)
            local middle, high = spot(12)
            local right, down = spot(17, 59)
            assert.truthy(left < middle and middle < right)
            near(width / 2, middle)
            assert.truthy(low < high and high < height)
            assert.truthy(math.abs(low - down) < 1)
            local x, y = spot(0)
            near(middle, x)
            near(high, y)
        end
    end)

    it("shows the whole day at once on the ring and the line", function()
        local it = boot({ on = true, shape = "ring" })
        assert.equals("glow-core, ring, sun", it.shown())
        local function spot(hour)
            it.at(hour)
            local point = it.textures()[hour == 12 and "sun" or "moon"]._points[1]
            return point[4], point[5]
        end
        local x, noon = spot(12)
        local _, midnight = spot(0)
        near(100, x)
        assert.truthy(noon > 180 and midnight < 20)
        it.set("shape", "line")
        assert.equals("glow-core, line, moon", it.shown())
        assert.truthy(spot(0) < 20)
        near(160, (spot(12)))
        it.set("sky", false)
        assert.equals("glow-core, sun", it.shown())
        assert.equals(0, #it.seen)
    end)

    it("aims one timer at the next minute of the time it shows", function()
        local it = boot({ on = true })
        assert.equals(40, it.timer())
        it.state.server = 0
        it.at(12, 1)
        assert.equals(60, it.timer())
        it.set("zone", "local")
        assert.equals(50, it.timer())
    end)

    it("saves its corner after a new size, but does not for the same one", function()
        local it = boot({ on = true })
        local saves = it.mover().saves
        it.set("land", "desert")
        assert.equals(saves, it.mover().saves)
        it.set("widths.arch", 300)
        assert.equals(saves + 1, it.mover().saves)
        assert.equals(300, it.arc():GetWidth())
        assert.equals(150, it.arc():GetHeight())
    end)

    it("saves no spot in a fight before DaylightUI has put the frame there", function()
        local it = boot({ on = true, shape = "ring" })
        it.set("around", true)
        local fight = true
        it.env.InCombatLockdown = function()
            return fight
        end
        local saves = it.mover().saves
        it.set("around", false) -- still on the map until the fight ends
        it.set("widths.ring", 300)
        assert.equals(saves, it.mover().saves)
        fight = false
        it.fake.placeMover("plugin.Lustre.dayarc")
        it.set("widths.ring", 320)
        assert.equals(saves + 1, it.mover().saves)
    end)

    it("writes the time, where the shape has room for it", function()
        local it = boot({ on = true })
        local function text()
            return it.view().testTexts[1]
        end
        assert.equals("12:00 PM", text():GetText())
        assert.equals("BOTTOM", text()._points[1][1])
        it.at(12, 1)
        assert.equals("12:01 PM", text():GetText())
        it.set("hours", "24")
        assert.equals("12:01", text():GetText())
        it.set("shape", "ring")
        assert.equals("CENTER", text()._points[1][1])
        it.set("around", true)
        assert.equals("TOP", text()._points[1][1])
        it.set("text", false)
        assert.falsy(text():IsShown())
        assert.equals(0, #it.seen)
    end)

    it("asks only for files that ship", function()
        local it = boot({ on = true })
        local Scene, looked = it.ns.DayScene, 0
        for _, shape in ipairs(Scene.SHAPES) do
            it.set("shape", shape.id)
            for _, land in ipairs(Scene.LANDS) do
                it.set("land", land.id)
                for _, hour in ipairs({ 0, 6, 12, 18 }) do
                    it.at(hour)
                    for _, texture in pairs(it.textures()) do -- (the border's own file is DaylightUI's)
                        local path = texture:GetTexture():gsub("\\", "/"):gsub("^Interface/AddOns/", "addons/")
                        local file = assert(io.open(path, "rb"), path)
                        file:close()
                        looked = looked + 1
                    end
                end
            end
        end
        assert.truthy(looked > 100)
    end)

    it("stands in DaylightUI's own border as a line, and never as another shape", function()
        local it = boot({ on = true, shape = "line", rim = "gold" }) -- (what earlier versions saved changes nothing)
        assert.equals(true, it.box().lustreDayArc)
        local last = it.fake.skins[#it.fake.skins]
        assert.truthy(it.box():IsShown())
        assert.equals(it.box(), last.frame)
        assert.equals(5, last.opts.borderPx(8)) -- 27 high
        assert.equals(1, last.opts.borderPx(1))
        assert.equals(nil, next(it.rim()))
        for _, id in ipairs({ "arch", "low", "ring" }) do
            it.set("shape", id)
            assert.falsy(it.box():IsShown())
            assert.truthy(#it.rim()["rim-line"] > 20, id)
        end
        it.set("shape", "line")
        assert.truthy(it.box():IsShown())
        assert.equals(nil, next(it.rim()))
        it.set("shape", "arch")
        it.set("sky", false)
        assert.falsy(it.box():IsShown())
        assert.equals(nil, next(it.rim()))
        assert.equals(0, #it.seen)
    end)

    -- Where the four corners of a piece stand, from the lower left of the frame.
    local function corners(it, tex)
        local w, h = it.arc():GetWidth(), it.arc():GetHeight()
        local o, out = tex._vertexOffset, {}
        for i, p in ipairs({ { 0, h }, { 0, 0 }, { w, h }, { w, 0 } }) do
            out[i] = { p[1] + o[i][1], p[2] + o[i][2] }
        end
        return out
    end

    it("bends the border round the arch and the low arc, on a straight foot, without a gap", function()
        for _, id in ipairs({ "arch", "low", "ring" }) do
            local it = boot({ on = true, shape = id })
            local w, h = it.arc():GetWidth(), it.arc():GetHeight()
            local begins, ends, top, foot = {}, {}, 0, 0
            local function word(a, b)
                return string.format("%.3f %.3f %.3f %.3f", a[1], a[2], b[1], b[2])
            end
            for _, tex in ipairs(it.rim()["body"]) do
                local c = corners(it, tex)
                begins[word(c[1], c[2])], ends[word(c[3], c[4])] = true, true
                if id ~= "ring" then
                    for i = 1, 3, 2 do -- the outer corners: half a pixel in from the edge of an ellipse, or on the foot
                        local x, y = c[i][1], c[i][2]
                        local far = math.sqrt(((x - w / 2) / (w / 2)) ^ 2 + (y / h) ^ 2)
                        assert.truthy(far < 1, id)
                        assert.truthy(y > 0.4)
                        if math.abs(y - 0.5) < 0.01 then
                            foot = math.max(foot, math.abs(x - w / 2))
                        elseif y > 12 then
                            assert.truthy(far > 0.97, id .. " " .. x .. " " .. y)
                        end
                        top = math.max(top, y)
                    end
                end
            end
            for one in pairs(begins) do
                assert.truthy(ends[one], id .. " has a gap at " .. one)
            end
            if id ~= "ring" then
                near(h - 0.5, top)
                assert.truthy(foot > 0.4 * w)
            end
        end
    end)

    it("cuts the sky to the same curve", function()
        local it = boot({ on = true })
        local round, foot = unpack(it.textures()["sky-day"]._masks)
        -- An ellipse on the lower edge, as wide and high as the border's middle line: 7 pixels of it, half of them.
        assert.truthy(tostring(round:GetTexture()):find("dayarc.disc"))
        local disc = it.ns.DayScene.DISC
        assert.truthy(math.abs(round:GetWidth() * disc * 2 - (260 - 7)) < 2)
        assert.truthy(math.abs(round:GetHeight() * disc - (130 - 3.5)) < 1)
        assert.same({ 130, 0 }, { round._points[1][4], round._points[1][5] })
        assert.truthy(foot._points[1][5] >= 130 / 2 + 3.5)
        it.set("shape", "ring")
        round, foot = unpack(it.textures().ring._masks)
        near(0.49 * 200, round:GetWidth() * disc)
        near(0.37 * 200, foot:GetWidth() * disc)
        assert.truthy(tostring(foot:GetTexture()):find("dayarc.hole"))
    end)

    it("wears the style, colors and width picked for Day and Night, on every shape", function()
        for _, id in ipairs({ "arch", "low", "ring" }) do
            local it = boot({ on = true, shape = id })
            local Tints = it.ns.Tints
            assert.same(it.ns.DUI.Style.BAND[1], it.rim().body[1]._vertex[1]) -- until then DaylightUI's dark band
            for _, style in ipairs({ "bezel", "neon", "double" }) do
                it.pick({ style = style, color = "color:teal:50" })
                local rim = it.rim()
                assert.equals(#rim.body, #rim["rim-" .. style])
                assert.equals(#rim.body, #rim["rim-line"])
                assert.equals(Tints.Stops("color:teal:50")[1][1], rim.body[1]._vertex[1])
            end
            local function thick()
                local c = corners(it, it.rim()["rim-line"][1])
                return math.sqrt((c[1][1] - c[2][1]) ^ 2 + (c[1][2] - c[2][2]) ^ 2)
            end
            it.pick({ style = "bezel" })
            local before = thick()
            it.pick({ width = 0.5 })
            assert.truthy(thick() < before)
            it.pick({ width = 1 })
            near(before, thick())
            -- A gradient runs from the left to the right of the whole shape.
            local word = "gradient:" .. it.ns.GradientData.gradients[1].key
            it.pick({ color = word })
            local stops, runs = Tints.Stops(word), 0
            for _, tex in ipairs(it.rim().body) do
                runs = runs + (tex.swept and 1 or 0)
            end
            assert.truthy(#stops > 1 and runs > 20)
            it.pick({ style = "jewel" })
            assert.equals(4, #it.rim().gem)
            it.pick({ style = "metal" })
            assert.equals(nil, it.rim().body)
            assert.equals(nil, it.rim().gem)
            assert.truthy(it.rim()["radial-polished-steel"])
            it.pick({ style = "glass" })
            assert.equals(nil, it.rim()["rim-line"]) -- clear, without black lines
            assert.truthy(it.rim()["rim-glass"])
            local soft = #it.rim()["rim-fall"]
            it.pick({ glow = "soft" })
            assert.equals(3 * soft, #it.rim()["rim-fall"]) -- the shadow, and the light in two strips
            it.pick({ style = "bezel", finish = "polished" })
            assert.truthy(it.rim()["radial-polished-aluminum"])
            it.pick({ style = "daylight" })
            assert.same(it.ns.DUI.Style.BAND[1], it.rim().body[1]._vertex[1])
            assert.equals(0, #it.seen)
        end
    end)

    it("lays the border again only when something about it is new", function()
        local it = boot({ on = true })
        local pieces, moved = #it.view().drawn, 0
        for _, tex in ipairs(it.view().drawn) do
            local set = tex.SetVertexOffset
            tex.SetVertexOffset = function(...)
                moved = moved + 1
                return set(...)
            end
        end
        it.at(12, 1)
        it.set("land", "desert")
        it.set("text", false)
        assert.equals(0, moved)
        it.set("shape", "low")
        assert.truthy(moved > 0)
        it.set("shape", "arch")
        it.set("shape", "low")
        it.set("shape", "arch")
        assert.equals(pieces, #it.view().drawn) -- the same textures, used again
    end)

    it("lets the shine of the border run along the curve", function()
        local it = boot({ on = true })
        it.pick({ style = "bezel", shine = "calm" })
        local function shining()
            local n = 0
            for _, kid in ipairs(it.view().kids) do
                for _, tex in ipairs(kid.drawn) do
                    if kid:IsShown() and tex:IsShown() and tostring(tex:GetTexture()):find("rim-shine", 1, true) then
                        assert.equals(1, #tex._masks)
                        n = n + 1
                    end
                end
            end
            return n
        end
        assert.equals(#it.rim()["rim-line"], shining())
        it.pick({ shine = "off" })
        assert.equals(0, shining())
        assert.equals(0, #it.seen)
    end)

    it("cuts sun and moon only where there is an edge", function()
        local it = boot({ on = true })
        assert.equals(2, #it.textures().sun._masks)
        it.set("sky", false)
        assert.equals(0, #it.textures().sun._masks)
        assert.equals(0, #it.textures()["glow-core"]._masks)
    end)

    it("has the clock's tooltip and leaves every click to the world", function()
        local it = boot({ on = true, hours = "24" })
        local hover = it.hover()
        assert.equals(true, hover._mouseMotion)
        assert.equals(false, hover._mouseClicks)
        it.session:script(hover, "OnEnter")
        local text = it.env.GameTooltip:text()
        assert.truthy(text:find("Realm time | 12:00", 1, true), text)
        assert.truthy(text:find("Daily | in 1 h", 1, true), text)
        assert.falsy(text:find("Click", 1, true))
        it.set("on", false)
        assert.falsy(it.env.GameTooltip:IsShown())
        it.set("on", true)
        it.set("tip", false)
        assert.equals(false, hover._mouseMotion)
    end)

    it("lays the ring round the minimap, as large as that is, and gives it back to its mover", function()
        local it = boot({ on = true, shape = "ring" })
        local map = it.env.Minimap
        it.set("around", true)
        local frame = it.arc()
        near(198 / 0.74, frame:GetWidth())
        assert.equals(map, frame._points[1][2])
        assert.equals(true, it.mover().suspended)
        assert.equals(false, frame._clamped)
        map:SetSize(120, 120)
        it.session:script(map, "OnSizeChanged")
        it.session:flush()
        near(120 / 0.74, frame:GetWidth())
        map:SetScale(1.5) -- the game's Edit Mode: no script of the map tells it
        it.env.EventRegistry:TriggerEvent("Minimap.OnScaleUpdated", 1.5)
        it.session:flush()
        near(180 / 0.74, frame:GetWidth())
        map:SetScale(1)
        map:Hide()
        it.session:script(map, "OnHide")
        it.session:flush()
        assert.falsy(frame.kids[1]:IsShown())
        map:Show()
        it.session:script(map, "OnShow")
        it.session:flush()
        assert.truthy(frame.kids[1]:IsShown())
        it.set("shape", "arch")
        assert.equals(false, it.mover().suspended)
        assert.equals(true, frame._clamped)
        assert.equals(it.env.UIParent, frame._points[1][2])
        assert.equals(1, #frame._points)
        assert.equals(260, frame:GetWidth())
        assert.equals(0, #it.seen)
    end)

    it("is gone after an error of ours, which is reported once", function()
        local it = boot({ on = true })
        it.env.GetGameTime = function()
            error("no time")
        end
        local _, handle = it.timer()
        handle.fn()
        it.session:flush()
        assert.equals(1, #it.seen)
        assert.equals(nil, it.arc())
        assert.equals(nil, it.timer())
        assert.truthy(it.ns.dayArcError)
        it.page.refresh()
        assert.truthy(it.page.why():find("An error in Lustre", 1, true))
    end)
end)

describe("the Day and Night page", function()
    it("switches it on, and offers what the shape has", function()
        local it = boot()
        local page = it.page
        assert.truthy(page.why():find("switched off", 1, true))
        page.fix()
        it.session:flush()
        assert.truthy(it.arc())
        assert.equals(nil, page.why())
        assert.equals("Arch, Low arc, Ring, Line", table.concat(page.tiles("Shape"), ", "))
        assert.equals("Forest", page.checked("Landscape"))
        assert.falsy(page.row("Round the minimap"))
        page.click("Shape", "Ring")
        it.session:flush()
        page.refresh()
        assert.equals("Ring", page.checked("Shape"))
        assert.truthy(page.row("Round the minimap"))
        assert.falsy(page.row("Landscape"))
        assert.truthy(page.row("Width"))
        it.set("around", true)
        assert.falsy(page.row("Width"))
        page.refresh()
        assert.truthy(page.row("Show it").item.desc:find("follows the minimap", 1, true))
        page.click("Undo the last change")
        assert.equals("Arch", page.checked("Shape"))
        assert.equals(0, #it.seen)
    end)

    it("has DaylightUI's rows for plain settings, which its Undo takes back, and units on the numbers", function()
        local it = boot({ on = true, text = true })
        local shown = it.fake.openPage("Lustre.daynight")
        local function row(label)
            return assert(it.page.row(label), label).item
        end
        for label, want in pairs({
            ["Show it"] = "toggle dayArc.on",
            ["Which time the text shows"] = "dropdown dayArc.zone",
            ["Hours"] = "dropdown dayArc.hours",
            ["Visible"] = "dropdown dayArc.fade.mode",
        }) do
            local item = row(label)
            assert.equals(want, item.type .. " " .. item.key)
            assert.equals(it.ns.Default(item.key), item.default)
        end
        assert.equals("px", row("Width").unit)
        assert.equals("px", row("Size of the text").unit)
        it.dui.Options.Set(shown, row("Show it"), false)
        assert.equals(false, it.ns.Get("dayArc.on"))
        assert.truthy(it.dui.Options.Undo.Back())
        assert.equals(true, it.ns.Get("dayArc.on"))
        assert.equals(0, #it.seen)
    end)

    it("fades with DaylightUI's words in its order, grayed out while it never fades", function()
        local it = boot({ on = true })
        local function rows()
            local out = {}
            for _, row in ipairs(it.page.rows) do
                if string.find(row.item.key or "", "^dayArc%.fade%.") then
                    out[#out + 1] = row.label
                    assert.falsy(row.item.hidden and row.item.hidden())
                    if row.label ~= "Visible" then
                        assert.equals(it.ns.Get("dayArc.fade.mode") == "never", row.item.disabled())
                    end
                end
            end
            return table.concat(out, ", ")
        end
        local all = "Visible, Faded opacity, Show on mouseover, Delay"
        assert.equals(all, rows())
        local visible = it.page.row("Visible").item
        assert.same({ "never", "ooc", "combat", "always" }, visible.order)
        assert.equals("Fade until mouseover", visible.values.always)
        assert.equals("s", it.page.row("Delay").item.unit)
        it.set("fade.mode", "ooc")
        assert.equals(all, rows())
    end)

    it("shows while its page is open, so no line warns of the fade, and its handle leads to its switch", function()
        local it = boot({ on = true, ["fade.mode"] = "always" })
        it.set("fade.mode", "always")
        local fade = it.fake.fades["plugin.Lustre.dayarc"]
        assert.equals("Lustre.daynight", fade.page)
        assert.equals(nil, it.page.why())
        local opts = it.mover().opts
        assert.equals("Lustre.daynight", opts.page)
        local found
        for _, row in ipairs(it.page.rows) do
            found = found or row.item.key == opts.setting and row.item.type
        end
        assert.equals("toggle", found)
    end)

    it("counts what is changed, and its tiles have the arrow that puts them back", function()
        local it = boot()
        local function line()
            local item = it.page.rows[1].item
            return not item.hidden() and item.label() or nil
        end
        assert.equals(nil, line())
        local arrows = #it.fake.iconButtons
        it.page.click("Shape", "Low arc")
        it.page.click("Landscape", it.page.tiles("Landscape")[2])
        assert.equals("2 settings on this page are changed", line())
        assert.equals(arrows + 2, #it.fake.iconButtons)
        for i = arrows + 1, arrows + 2 do
            it.session:script(it.fake.iconButtons[i].button, "OnClick")
        end
        assert.equals("Arch", it.page.checked("Shape"))
        assert.equals("Forest", it.page.checked("Landscape"))
        assert.equals(nil, line())
        assert.equals(0, #it.seen)
    end)

    it("lets a day pass in the example, and the hour stand while motion is off", function()
        for _, moves in ipairs({ true, false }) do
            local it = boot()
            it.fake.motion = moves
            it.page.refresh()
            local ran = 0
            for _, frame in ipairs(it.world.frames) do
                if frame:GetScript("OnUpdate") and frame:IsVisible() then
                    it.session:script(frame, "OnUpdate", 40)
                    ran = ran + 1
                end
            end
            assert.equals(moves and 1 or 0, ran)
            assert.truthy(it.page.now():find(moves and "half a minute" or "As it is now", 1, true))
            assert.equals(0, #it.seen)
        end
    end)

    it("puts everything back with Reset page, also its place", function()
        local it = boot({ on = true, shape = "ring", around = true, zone = "local", ["fade.mode"] = "ooc" })
        it.ns.ResetDayArc()
        it.session:flush()
        local ns = it.ns
        for _, key in ipairs({ "on", "shape", "around", "zone", "fade.mode", "newSpot" }) do
            assert.equals(ns.Default("dayArc." .. key), ns.Get("dayArc." .. key))
        end
        assert.equals(1, it.mover().resets)
        assert.equals(0, #it.seen)
        -- Never on in this session: DaylightUI does not know the frame yet.
        it = boot()
        it.ns.ResetDayArc()
        assert.equals(true, it.ns.Get("dayArc.newSpot"))
        it.set("on", true)
        assert.equals(1, it.mover().resets)
        assert.equals(false, it.ns.Get("dayArc.newSpot"))
    end)

    it("leaves one step of DaylightUI's Undo after Reset page, known to DaylightUI or not", function()
        for _, on in ipairs({ true, false }) do
            local it = boot({ on = on, shape = "ring" })
            local shown, Undo = it.fake.openPage("Lustre.daynight"), it.dui.Options.Undo
            Undo.Run(shown, nil, "reset", shown.resetAll)
            it.session:flush()
            assert.equals("arch", it.ns.Get("dayArc.shape"))
            assert.truthy(Undo.Back())
            it.session:flush()
            assert.equals("ring", it.ns.Get("dayArc.shape"))
            assert.equals(on, it.ns.Get("dayArc.on"))
            assert.equals(false, it.ns.Get("dayArc.newSpot"))
            assert.equals(0, #it.seen)
        end
    end)
end)
