-- The Performance page's numbers (Profile.lua, PagePerformance.lua): when it records and how often, gaps, secret
-- values, the pace of a slow computer, memory only for a click and never in a fight, and the saved sessions.
local Daylight = dofile("tests/LightningBug/daylight_fake.lua")
local Profiler = dofile("tests/LightningBug/profiler_fake.lua")

local ADDON = "!LightningBug"

local function boot(recent, opts)
    local session = Harness.new(opts)
    local profiler = Profiler.install(session, recent or { Foo = 0.4, Bar = 1 })
    session:boot({ ADDON })
    return session, session.ns[ADDON], profiler
end

local function always()
    return { saved = { LightningBugDB = { schema = 1, session = 1, settings = { perf = "always" } } } }
end

-- What was recorded, as a list of values.
local function recorded(session, ns, name, seconds)
    local out = {}
    ns.Profile.Points(name, seconds or 1800, session.world.now, function(_, value)
        out[#out + 1] = value
    end)
    return out
end

local function tip(session, frame)
    session:script(frame, "OnEnter")
    return table.concat(session.env.GameTooltip._lines, "\n")
end

describe("recording", function()
    it("does nothing at all before the page opens, and stops when it closes", function()
        local _, ns, profiler = boot()
        profiler.run(60)
        ns.Window.Show()
        profiler.run(60)
        assert.are.same({}, profiler.paces())
        assert.is_nil(profiler.calls.GetAddOnMetric)
        ns.Window.Open("performance")
        assert.are.same({ 1, 2 }, profiler.paces())
        ns.Window.Open("bugs")
        assert.are.same({}, profiler.paces())
        ns.Window.Open("performance")
        ns.Window.Hide()
        assert.are.same({}, profiler.paces())
        assert.is_nil(ns.Profile.State().pace)
        assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
    end)

    it("goes on when the whole interface was hidden and comes back", function()
        local session, ns, profiler = boot()
        ns.Window.Open("performance")
        session:flush()
        session.env.UIParent:Hide()
        assert.are.same({}, profiler.paces())
        session.env.UIParent:Show()
        session:flush()
        assert.are.same({ 1, 2 }, profiler.paces())
        ns.Window.Hide()
        session:flush()
        session.env.UIParent:Hide()
        session.env.UIParent:Show()
        session:flush()
        assert.are.same({}, profiler.paces())
    end)

    it("is not hurried by a flood of errors", function()
        local session, ns, profiler = boot()
        ns.Window.Open("performance")
        session:flush()
        local before = profiler.calls.GetAddOnMetric
        for i = 1, 20 do
            session.env.geterrorhandler()("Interface/AddOns/Foo/A.lua:" .. i .. ": new")
            session:flush()
        end
        assert.are.equal(before, profiler.calls.GetAddOnMetric)
    end)

    it("runs from login with always, slower while the page is closed", function()
        local _, ns, profiler = boot(nil, always())
        assert.are.same({ 5 }, profiler.paces())
        ns.Window.Open("performance")
        assert.are.same({ 1, 2 }, profiler.paces())
        ns.Window.Hide()
        assert.are.same({ 5 }, profiler.paces())
        ns.Profile.SetMode("off")
        assert.are.same({}, profiler.paces())
    end)

    it("does not run with off or when the game's profiler is off, and says so", function()
        local _, ns, profiler = boot()
        ns.Profile.SetMode("off")
        ns.Window.Open("performance")
        assert.are.same({ 2 }, profiler.paces())
        assert.matches("Recording is off", ns.PagePerformance.Status())
        ns.Profile.SetMode("window")
        assert.are.same({ 1, 2 }, profiler.paces())
        local _, ns2, off = boot()
        off.on = false
        ns2.Window.Open("performance")
        assert.are.same({ 2 }, off.paces())
        assert.are.equal("The game's profiler is off.", ns2.PagePerformance.Status())
        assert.are.equal(0, ns2.Capture.internalErrors, ns2.Capture.lastFault)
    end)

    it("joins 5 seconds into one place and keeps the largest", function()
        local session, ns, profiler = boot()
        session.world.now = 1000
        ns.Window.Open("performance")
        profiler.recent.Bar = 7
        profiler.run(1)
        profiler.recent.Bar = 2
        profiler.run(5)
        assert.are.same({ 7, 2 }, recorded(session, ns, "Bar"))
    end)

    it("goes round after half an hour without growing", function()
        local session, ns, profiler = boot(nil, always())
        profiler.run(2400)
        assert.are.equal(ns.Profile.PLACES, #recorded(session, ns, "Foo", 1e6))
    end)

    it("leaves a gap for a secret or broken value", function()
        local session, ns, profiler = boot(nil, always())
        profiler.recent.Foo = Harness.secret(3)
        profiler.run(5)
        profiler.recent.Foo = 0 / 0
        profiler.run(5)
        profiler.recent.Foo = 0.5
        profiler.run(5)
        assert.are.same({ 0.4, false, false, 0.5 }, recorded(session, ns, "Foo"))
        assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
    end)

    it("never counts with a secret, even one that says it is a number", function()
        local session, ns, profiler = boot(nil, { secretTypes = true, saved = always().saved })
        profiler.recent.Foo = Harness.secret(3)
        profiler.peak.Foo, profiler.average.Foo = Harness.secret(3), Harness.secret(3)
        profiler.run(10)
        ns.Window.Open("performance")
        assert.are.equal("-", ns.Window.Page("performance").byName.Foo.texts.recent)
        assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
        assert.are.equal(1, #session:logout().LightningBugDB.performance[1].addons)
    end)

    it("slows down when a sample takes long twice, and says so", function()
        local _, ns, profiler = boot()
        ns.Window.Open("performance")
        profiler.cost = 3
        profiler.run(1)
        assert.are.same({ 1, 2 }, profiler.paces())
        profiler.run(1)
        assert.are.same({ 2, 10 }, profiler.paces())
        assert.matches("only one every 10 seconds", ns.PagePerformance.Status())
    end)

    it("stops when it breaks, with one error in the list", function()
        local session, ns, profiler = boot()
        ns.Window.Open("performance")
        session.env.C_AddOnProfiler.GetAddOnMetric = function()
            error("profiler broke", 0)
        end
        profiler.run(10)
        assert.are.same({ 2 }, profiler.paces()) -- the page's own, which asks the profiler nothing now
        assert.is_true(ns.Capture.internalErrors <= 2)
        assert.matches("Recording broke", ns.PagePerformance.Status())
    end)

    it("takes at most 150 AddOns", function()
        local recent = {}
        for i = 1, 180 do
            recent[string.format("A%03d", i)] = 0.1
        end
        local _, _, profiler = boot(recent, always())
        assert.are.equal(150, profiler.calls.GetAddOnMetric)
    end)
end)

for _, styled in ipairs({ false, true }) do
    describe("the Performance page " .. (styled and "in DaylightUI's look" or "in the plain window"), function()
        local function open()
            local session, ns, profiler = boot({ A = 1, B = 5, C = 3, D = 2, E = 0.5, F = 0.1 })
            local dui = styled and Daylight.install(session)
            ns.Window.Open("performance")
            return session, ns, profiler, (ns.Window.Page("performance")), dui
        end

        it("sorts by the recent time and starts with the most expensive on the graph", function()
            local _, ns, _, page = open()
            assert.are.equal("B", page.table.shown[1].name)
            assert.are.equal("B", page.picked[1])
            assert.are.equal("5.0 ms", page.table.shown[1].texts.recent)
            assert.are.equal(styled and "daylight" or "plain", (ns.Window.Look()))
            assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
        end)

        it("keeps an AddOn's color while others come and go, and stops at four", function()
            local _, _, _, page = open()
            local function click(name)
                for i, row in ipairs(page.table.rows) do
                    if page.table.shown[i] and page.table.shown[i].name == name then
                        row:Click()
                    end
                end
            end
            click("C")
            click("B")
            assert.are.same({ [2] = "C" }, page.picked)
            click("D")
            click("A")
            click("E")
            assert.are.same({ "D", "C", "A", "E" }, page.picked)
            click("F")
            assert.matches("Four lines are the most", page.hint:GetText())
            assert.are.same({ "D", "C", "A", "E" }, page.picked)
        end)

        it("keeps the order while the mouse is over the table", function()
            local _, _, profiler, page = open()
            page.table.frame._mouseOver = true
            profiler.recent.F = 50
            profiler.run(2)
            assert.are.equal("B", page.table.shown[1].name)
            page.table.frame._mouseOver = false
            profiler.run(2)
            assert.are.equal("F", page.table.shown[1].name)
            assert.are.equal("50 ms", page.table.shown[1].texts.recent)
        end)

        it("turns always on and off with its switch", function()
            local _, ns, _, page = open()
            page.always.button:Click()
            assert.are.equal("always", ns.Store.Get("perf"))
            assert.is_true(page.always.on)
            page.always.button:Click()
            assert.are.equal("window", ns.Store.Get("perf"))
        end)
    end)
end

describe("refreshing the Performance page", function()
    it("never reaches DaylightUI", function()
        local session, ns, profiler = boot()
        local dui = Daylight.install(session)
        ns.Window.Open("performance")
        session:flush()
        local before = {}
        for name, n in pairs(dui.calls) do
            before[name] = n
        end
        profiler.run(20)
        ns.Window.Refresh()
        assert.are.same(before, dui.calls)
    end)
end)

describe("memory", function()
    it("is counted for a click only", function()
        local session, ns, profiler = boot(nil, always())
        ns.Window.Open("performance")
        profiler.run(300)
        assert.is_nil(profiler.calls.UpdateAddOnMemoryUsage)
        profiler.memory.Foo, profiler.memory.Bar = 340, Harness.secret(5)
        local page = ns.Window.Page("performance")
        page.memoryButton:Click()
        assert.are.equal(1, profiler.calls.UpdateAddOnMemoryUsage)
        assert.are.equal("340 KB", page.byName.Foo.texts.memory)
        assert.are.equal("-", page.byName.Bar.texts.memory)
        assert.matches("Measured at %d%d:%d%d", tip(session, page.table.heads[6]))
        profiler.run(300)
        assert.are.equal(1, profiler.calls.UpdateAddOnMemoryUsage)
    end)

    it("is never counted in a fight", function()
        local session, ns, profiler = boot()
        ns.Window.Open("performance")
        session:setCombat(true)
        local page = ns.Window.Page("performance")
        page.memoryButton:Click()
        assert.is_nil(profiler.calls.UpdateAddOnMemoryUsage)
        assert.matches("Not in a fight", page.hint:GetText())
    end)
end)

describe("the last sessions", function()
    it("keep the ten most expensive AddOns of five sessions, and show in the tooltip", function()
        local recent = {}
        for i = 1, 14 do
            recent[string.format("A%02d", i)] = i / 10
        end
        local saved = always().saved
        for _ = 1, 7 do
            local session, _, profiler = boot(recent, { saved = saved })
            profiler.peak.A14, profiler.slow.A14 = 31, 4
            profiler.run(5)
            saved = session:logout()
        end
        local sessions = saved.LightningBugDB.performance
        assert.are.equal(5, #sessions)
        assert.are.equal(10, #sessions[5].addons)
        assert.are.same({ "A14", 1.4, 31, 4 }, sessions[5].addons[1])
        local session, ns = boot(recent, { saved = saved })
        ns.Window.Open("performance")
        local words = tip(session, ns.Window.Page("performance").table.rows[1])
        assert.matches("average 1%.4 ms, peak 31 ms, 4 slow frames", words)
        assert.matches("Share of the frame: ", words)
    end)

    it("are not written when nothing was recorded", function()
        local session = boot()
        assert.is_nil(session:logout().LightningBugDB.performance)
    end)

    it("are cleaned of what is broken", function()
        local opts = always()
        opts.saved.LightningBugDB.performance = {
            "x",
            { t = "y" },
            { t = 1, addons = {} },
            { t = 1, addons = {} },
            { t = 1, addons = {} },
            { t = 1, addons = {} },
            { t = 1, addons = {} },
            { t = 5, addons = { { "Foo", 1, 2, 3 }, { "Bar", "1", 2, 3 }, 7 } },
        }
        local _, ns = boot(nil, opts)
        assert.are.same({ average = 1, peak = 2, slow = 3, t = 5 }, ns.Profile.Last("Foo"))
        assert.is_nil(ns.Profile.Last("Bar"))
        assert.are.equal(5, #ns.Store.Data().performance)
        opts.saved.LightningBugDB.performance = 3
        _, ns = boot(nil, opts)
        assert.is_nil(ns.Profile.Last("Foo"))
    end)
end)

describe("/lbug perf", function()
    it("sets when to record, and /lbug performance opens the page", function()
        local session, ns = boot()
        local slash = session.env.SlashCmdList.LIGHTNINGBUG
        slash("perf always")
        assert.are.equal("always", ns.Store.Get("perf"))
        slash("perf foo")
        assert.are.equal("always", ns.Store.Get("perf"))
        assert.matches("off | window | always", session:chat()[#session:chat()])
        slash("performance")
        assert.are.equal("performance", (ns.Window.Current()))
    end)
end)
