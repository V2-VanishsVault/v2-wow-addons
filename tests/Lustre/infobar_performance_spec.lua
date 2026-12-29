-- The Info Bar's Performance item (InfoBar/Items/Performance.lua).
local World = dofile("tests/Lustre/infobar_world.lua")(Harness)

local function boot(opts)
    opts = opts or {}
    local state = { fps = 60, home = 20, world = 45, kb = 200 * 1024, scans = 0, usage = { 100, 2048, 0 } }
    state.it = World.boot("Performance", "performance", {
        set = opts.set and { performance = opts.set },
        off = opts.off,
        game = {
            GetFramerate = function()
                return state.fps
            end,
            GetNetStats = function()
                return 1, 1, state.home, state.world
            end,
            collectgarbage = function(what)
                assert(what == "count", "a collection makes the game stutter")
                return state.kb
            end,
            UpdateAddOnMemoryUsage = function()
                state.scans = state.scans + 1
            end,
            GetAddOnMemoryUsage = function(i)
                return state.usage[i]
            end,
            C_AddOns = {
                GetNumAddOns = function()
                    return #state.usage
                end,
                GetAddOnInfo = function(i)
                    return "Folder" .. i, i == 1 and "" or "Title " .. i
                end,
            },
        },
    })
    return state, state.it
end

describe("the Performance item", function()
    it("shows frames, ping and memory, each on or off, and reads once a second", function()
        local state, it = boot()
        assert.equals("60 | 45 ms | 200 MB", it.show("performance"))
        assert.equals(1, it.timer())
        assert.same({ "gauge", "signal", "chip" }, {
            it.cells("performance")[1].icon,
            it.cells("performance")[2].icon,
            it.cells("performance")[3].icon,
        })
        it.IB.ItemSet("performance", "fps", false)
        it.IB.ItemSet("performance", "memory", false)
        it.IB.ItemSet("performance", "pingOf", "home")
        assert.equals("20 ms", it.show("performance"))
        state.home = 400
        assert.equals("BAD", it.cells("performance")[1].color)
        assert.equals(0, #it.seen)
    end)

    it("does nothing while the bar is off", function()
        local state, it = boot({ off = true })
        assert.equals(nil, it.timer())
        assert.equals(0, state.scans)
    end)

    it("tells the lowest and the average, one reading a second, without the time after a loading screen", function()
        local state, it = boot()
        local function read(fps)
            it.world.now, state.fps = it.world.now + 1, fps
            it.cells("performance")
            state.fps = 1 -- a second look in the same second does not count
            it.cells("performance")
        end
        read(40)
        read(20)
        it.fire("LOADING_SCREEN_DISABLED")
        read(3)
        state.fps = 50
        local text = it.tip("performance")
        assert.truthy(text:find("Lowest | 20", 1, true), text)
        assert.truthy(text:find("Average | 40", 1, true), text) -- 60, 40 and 20
    end)

    it("counts the addons' memory on hover alone, at most every 15 seconds and never in a fight", function()
        local state, it = boot()
        assert.equals(0, state.scans)
        it.session:setCombat(true)
        local text = it.tip("performance")
        assert.equals(0, state.scans)
        assert.truthy(text:find("after the fight", 1, true), text)
        it.session:setCombat(false)
        text = it.tip("performance")
        it.tip("performance")
        assert.equals(1, state.scans)
        local second, first = text:find("Title 2 | 2.0 MB", 1, true), text:find("Folder1 | 100 KB", 1, true)
        assert.truthy(second and first and second < first, text)
        assert.falsy(text:find("Title 3", 1, true), text)
        assert.truthy(text:find("All addons | 2.1 MB", 1, true), text)
        it.world.now = it.world.now + 15
        it.tip("performance")
        assert.equals(2, state.scans)
        assert.equals(0, #it.seen)
    end)
end)
