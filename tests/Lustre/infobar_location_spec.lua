-- The Info Bar's Location item (InfoBar/Items/Location.lua).
local World = dofile("tests/Lustre/infobar_world.lua")(Harness)

local function boot(opts)
    opts = opts or {}
    local state = {
        zone = "Westfall",
        sub = "Sentinel Hill",
        rule = "contested",
        least = 10,
        most = 20,
        level = 12,
        x = 0.5,
        y = 0.25,
        maps = 0,
    }
    for key, value in pairs(opts.state or {}) do
        state[key] = value
    end
    local function give(key)
        return function()
            return state[key]
        end
    end
    local it = World.boot("Location", "location", {
        set = opts.set and { location = opts.set },
        game = {
            GetZoneText = give("zone"),
            GetSubZoneText = give("sub"),
            GetMinimapZoneText = give("zone"),
            IsInInstance = function()
                return state.inside ~= nil, state.inside or "none"
            end,
            IsResting = give("resting"),
            UnitLevel = give("level"),
            UnitIsPVP = give("flagged"),
            UnitIsPVPFreeForAll = give("free"),
            IsPVPTimerRunning = give("running"),
            GetPVPTimer = give("left"),
            C_PvP = {
                GetZonePVPInfo = function()
                    if state.rule then
                        return state.rule, false, state.side
                    end
                end,
            },
            C_Map = {
                GetBestMapForUnit = function()
                    return 52
                end,
                GetMapLevels = function()
                    if state.least then
                        return state.least, state.most, 0, 0
                    end
                end,
                GetPlayerMapPosition = function()
                    return state.x
                        and {
                            GetXY = function()
                                return state.x, state.y
                            end,
                        }
                end,
            },
            ToggleWorldMap = function()
                state.maps = state.maps + 1
            end,
            MinimapCluster = opts.button and { ZoneTextButton = opts.button } or nil,
        },
    })
    return state, it
end

describe("the Location item", function()
    it("shows zone and subzone, levels and PvP, each as the player wants it", function()
        local state, it = boot()
        assert.equals("Westfall, Sentinel Hill | 10-20 | Contested", it.show("location"))
        assert.equals("WARN", it.cells("location")[1].color)
        assert.equals("GOOD", it.cells("location")[2].color)
        it.IB.ItemSet("location", "place", "sub")
        it.IB.ItemSet("location", "pvp", false)
        assert.equals("Sentinel Hill | 10-20", it.show("location"))
        state.sub = ""
        state.level = 3
        assert.equals("Westfall | 10-20", it.show("location"))
        assert.equals("BAD", it.cells("location")[2].color)
        state.sub, state.rule, state.least = "Westfall", nil, nil
        it.IB.ItemSet("location", "place", "both")
        assert.equals("Westfall", it.show("location"))
        assert.equals(0, #it.seen)
    end)

    it("puts zone and subzone below each other on an upright bar", function()
        local state, it = boot()
        it.IB.Set("bars.b1.place", "right")
        assert.equals("Westfall | Sentinel Hill | 10-20 | Contested", it.show("location"))
        assert.equals("WARN", it.cells("location")[2].color)
        it.IB.ItemSet("location", "place", "sub")
        assert.equals("Sentinel Hill | 10-20 | Contested", it.show("location"))
        it.IB.ItemSet("location", "place", "both")
        state.sub = ""
        assert.equals("Westfall | 10-20 | Contested", it.show("location"))
    end)

    it("reads on a timer only while the coordinates are on the bar", function()
        local state, it = boot()
        assert.equals(nil, it.timer())
        it.IB.ItemSet("location", "coords", true)
        it.session:flush()
        assert.equals(0.5, it.timer())
        assert.truthy(it.show("location"):find("50.0, 25.0", 1, true))
        state.x = nil
        assert.falsy(it.show("location"):find("50.0", 1, true))
        it.IB.ItemSet("location", "coords", false)
        it.session:flush()
        assert.equals(nil, it.timer())
    end)

    it("tells who the zone belongs to, how it fits you, and how long you can be attacked", function()
        local _, it = boot({
            state = { rule = "hostile", side = "Horde", level = 30, flagged = true, running = true, left = 65000 },
        })
        local text = it.tip("location")
        for _, words in ipairs({
            "Westfall",
            "Sentinel Hill",
            "Levels | 10-20, below you",
            "Coordinates | 50.0, 25.0",
            "This zone | Hostile (Horde territory)",
            "You | Can be attacked",
            "Ends in | 1:05",
        }) do
            assert.truthy(text:find(words, 1, true), words .. " is not in\n" .. text)
        end
    end)

    it("never calculates with a secret position or level", function()
        local secret = Harness.secret
        local _, it =
            boot({ state = { x = secret(0.5), y = secret(0.5), level = secret(12) }, set = { coords = true } })
        assert.equals("Westfall, Sentinel Hill | 10-20 | Contested", it.show("location"))
        assert.truthy(it.tip("location"):find("Levels | 10-20", 1, true))
        assert.equals(0, #it.seen)
    end)

    it("opens the map through the game's own button, itself only without one and never in a fight", function()
        local button = {}
        local _, it = boot({ button = button })
        assert.same({ type1 = "click", clickbutton1 = button }, it.item("location").secure())
        local state
        state, it = boot()
        assert.equals(nil, it.item("location").secure())
        it.click("location", "LeftButton")
        assert.equals(1, state.maps)
        it.session:setCombat(true)
        it.click("location", "LeftButton")
        assert.equals(1, state.maps)
        assert.truthy(it.tip("location"):find("Click: open the map (after combat)", 1, true))
    end)
end)
