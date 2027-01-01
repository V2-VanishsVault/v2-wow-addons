-- The Info Bar's Clock item (InfoBar/Items/Clock.lua).
local World = dofile("tests/Lustre/infobar_world.lua")(Harness)

local function boot(set, more)
    local state = { local_ = { 13, 5, 20 }, realm = { 0, 30 }, server = 50, day = true, military = false }
    for key, value in pairs(more or {}) do
        state[key] = value
    end
    local it = World.boot("Clock", "clock", {
        set = { clock = set },
        game = {
            date = function(format)
                local h, m, s = unpack(state.local_)
                return (
                    format
                        :gsub("%%H", string.format("%02d", h))
                        :gsub("%%M", string.format("%02d", m))
                        :gsub("%%S", string.format("%02d", s))
                        :gsub("%%A", "Tuesday")
                        :gsub("%%B", "December")
                        :gsub("%%d", "09")
                )
            end,
            GetGameTime = function()
                return unpack(state.realm)
            end,
            GetServerTime = function()
                return 600 + state.server
            end,
            GetCVarBool = function(name)
                return name == "timeMgrUseMilitaryTime" and state.military
            end,
            C_DateAndTime = {
                IsDayTime = function()
                    return state.day
                end,
                GetSecondsUntilDailyReset = function()
                    return 5 * 3600 + 12 * 60
                end,
                GetSecondsUntilWeeklyReset = function()
                    return state.weekly or 2 * 86400 + 3600
                end,
            },
            C_Calendar = {
                GetNumPendingInvites = function()
                    return state.invites or 0
                end,
            },
            GameTimeFrame = state.calendar and {} or nil,
            ToggleTimeManager = function()
                state.manager = (state.manager or 0) + 1
            end,
        },
    })
    return state, it
end

describe("the Clock item", function()
    it("shows 12 or 24 hours, here or on the realm", function()
        local state, it = boot()
        assert.equals("1:05 PM", it.show("clock"))
        state.military = true
        assert.equals("13:05", it.show("clock"))
        it.IB.ItemSet("clock", "hours", "12")
        it.IB.ItemSet("clock", "zone", "realm")
        assert.equals("12:30 AM", it.show("clock"))
        state.realm = { 12, 0 }
        assert.equals("12:00 PM", it.show("clock"))
        it.IB.ItemSet("clock", "hours", "24")
        state.realm = { 0, 7 }
        assert.equals("00:07", it.show("clock"))
        assert.equals(0, #it.seen)
    end)

    it("waits for the next minute with one timer, and none while the bar is off", function()
        local state, it = boot()
        assert.equals(40, it.timer())
        state.local_ = { 13, 6, 0 }
        local _, handle = it.timer()
        handle.fn()
        it.session:flush()
        assert.equals(60, it.timer())
        it.IB.ItemSet("clock", "zone", "realm")
        it.session:flush()
        assert.equals(10, it.timer())
        it.IB.Set("on", false)
        it.session:flush()
        assert.equals(nil, it.timer())
    end)

    it("shows the sun or the moon as the game's day goes, also when items show words", function()
        local state, it = boot({ style = "day", show = "label" })
        local cell = it.cells("clock")[1]
        assert.equals("sun", cell.icon)
        assert.equals(false, cell.label)
        state.day = false
        assert.equals("moon", it.cells("clock")[1].icon)
        assert.truthy(it.world.events.DIEL_CYCLE_CHANGED)
        assert.equals(
            nil,
            it.item("clock").cells(function(key)
                return key == "style" and "text" or key == "zone" and "local" or nil
            end)[1].icon
        )
    end)

    it("puts the spark where the time is between two midnights", function()
        local state, it = boot({ style = "line", length = 202 })
        assert.equals("line | 1:05 PM", it.show("clock"))
        local host = it.env.CreateFrame("Frame", nil, it.env.UIParent)
        local textures = {}
        local create = host.CreateTexture
        function host.CreateTexture(...)
            textures[#textures + 1] = create(...)
            return textures[#textures]
        end
        local function sparkAt(hour, room)
            state.local_ = { hour, 0, 0 }
            local wide, tall = it.cells("clock")[1].custom(host, 24, room)
            assert.truthy(tall > 0 and tall <= 24)
            return textures[#textures]._points[1][4], wide
        end
        assert.equals(1, (sparkAt(0)))
        assert.equals(101, (sparkAt(12)))
        assert.equals(151, (sparkAt(18)))
        local made = #textures
        local x, wide = sparkAt(12, 62)
        assert.equals(31, x)
        assert.equals(62, wide)
        assert.equals(made, #textures) -- drawn once, then moved
        it.IB.ItemSet("clock", "lineText", false)
        assert.equals("line", it.show("clock"))
        assert.equals(0, #it.seen)
    end)

    it("tells both times, the resets and waiting invites", function()
        local _, it = boot(nil, { invites = 2, calendar = true })
        local text = it.tip("clock")
        for _, words in ipairs({
            "Tuesday, December 9",
            "Your time | 1:05 PM",
            "Realm time | 12:30 AM",
            "It is day",
            "Daily | in 5 h 12 min",
            "Weekly | in 2 d 1 h",
            "invites waiting: 2",
            "open the calendar",
        }) do
            assert.truthy(text:find(words, 1, true), words .. " is not in\n" .. text)
        end
        _, it = boot(nil, { weekly = 0 })
        assert.falsy(it.tip("clock"):find("Weekly", 1, true))
    end)

    it("opens the calendar by the game's own button, and the alarm itself", function()
        local state, it = boot()
        assert.equals(nil, it.item("clock").secure())
        it.click("clock", "RightButton")
        assert.equals(1, state.manager)
        local _, other = boot(nil, { calendar = true })
        assert.equals("/click GameTimeFrame", other.item("clock").secure().macrotext1)
    end)
end)
