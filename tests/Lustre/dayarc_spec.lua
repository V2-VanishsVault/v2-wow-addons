-- Day and Night (DayArc/): the time and where in the day it is, what the scene draws for it, the frame with its mover,
-- fade, timer and tooltip, the ring round the minimap, and the page.
local Info = dofile("tests/Lustre/infobar.lua")(Harness)
local Pages = dofile("tests/stubs/pages.lua")

local PATH = "addons/Lustre/DayArc/Page.lua"

-- set = saved settings under dayArc. Answers what Info.boot does, with page, and:
--   clock        { hour, minute }, what the realm says; it.server = the second
--   arc()        the frame on the screen, or nil while it is not there
--   shown()      the files drawn on it now, without folder and extension: "sky-day, land-forest, ..."
--   timer()      the seconds of the one timer, and its handle
--   mover, fade  what DaylightUI was given
local function boot(set)
    local it
    local clock, state = { 12, 0 }, { server = 20 }
    it = Info.boot({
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
            env.C_DateAndTime.IsDayTime = function()
                return true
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
                out[file:match("([%w-]+)%.%a+$")] = texture
            end
        end
        return out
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
        assert.equals("disc, glow-core, ring, sun", it.shown())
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

    it("stands in DaylightUI's own border, which knows it, but for the ring and with the sky off", function()
        local it = boot({ on = true, rim = "gold" }) -- (what earlier versions saved changes nothing)
        assert.equals(true, it.box().lustreDayArc)
        local function framed()
            return it.box():IsShown()
        end
        local last = function()
            return it.fake.skins[#it.fake.skins]
        end
        assert.truthy(framed())
        assert.equals(it.box(), last().frame)
        assert.equals(8, last().opts.borderPx(8)) -- 130 high: DaylightUI's own
        assert.equals(1, last().opts.borderPx(1))
        it.set("shape", "line")
        assert.truthy(framed())
        assert.equals(5, last().opts.borderPx(8)) -- 27 high
        it.set("shape", "ring")
        assert.falsy(framed())
        it.set("shape", "low")
        assert.truthy(framed())
        it.set("sky", false)
        assert.falsy(framed())
        assert.equals(0, #it.seen)
    end)

    it("draws the ring's two borders in the colors and width of Day and Night's place", function()
        local it = boot({ on = true, shape = "ring" })
        local function band() -- the second of four circles at the outer edge: the band
            local n, sizes = 0, {}
            for _, texture in ipairs(it.view().drawn) do
                if tostring(texture:GetTexture()):find("dayarc.disc") and texture:IsShown() then
                    n = n + 1
                    sizes[n] = texture
                end
            end
            return sizes[2], n
        end
        local tex, count = band()
        assert.equals(8, count)
        assert.same(it.ns.DUI.Style.BAND[1], tex.swept[2])
        local wide = tex:GetWidth()
        it.ns.Set("borderFor.dayarc.style", "bezel")
        it.ns.Set("borderFor.dayarc.color", "color:teal:50")
        it.session:flush()
        tex = band()
        assert.equals(it.ns.Tints.Stops("color:teal:50")[1][1], tex.swept[2])
        local before = tex:GetWidth()
        assert.equals(wide, before) -- it goes by the size of the ring, with or without a style
        it.ns.Set("borderFor.dayarc.width", 0.6)
        it.session:flush()
        assert.truthy((band()):GetWidth() < before)
        assert.equals(0, #it.seen)
    end)

    it("cuts sun and moon only where there is an edge", function()
        local it = boot({ on = true })
        assert.equals(1, #it.textures().sun._masks)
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
        local says = {}
        for _, one in ipairs(page.row("Show it").host.testTexts) do
            says[#says + 1] = one:GetText()
        end
        says = table.concat(says, " ")
        assert.truthy(says:find("follows the minimap", 1, true), says)
        page.click("Undo the last change")
        assert.equals("Arch", page.checked("Shape"))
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
end)
