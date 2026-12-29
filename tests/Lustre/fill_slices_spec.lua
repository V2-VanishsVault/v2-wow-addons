-- FillSlices.lua: bars in three or more colors take a new bar texture, and nothing is hooked while no texture of
-- ours is in use. The bars here follow what DaylightUI 3.4 does: the slices keep their texture until they are laid.
local Daylight = dofile("tests/stubs/daylightui.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "Page%.lua$" } }
local OURS, OTHER = "lsm:Lustre Fire", "lsm:Solid"

local function boot(texture, change)
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, { general = { barTexture = texture } })
    local Style, bars = dui.Style, {}
    local laid = { count = 0 }
    function Style.LayBarStops(bar)
        laid.count = laid.count + 1
        bar.slices = bar.file
    end
    function Style.PaintBarStops(bar)
        if not bar.on then -- the same colors again do nothing more
            bar.on = true
            Style.LayBarStops(bar)
        end
    end
    function Style.RetextureBars()
        for _, bar in ipairs(bars) do
            bar.file = dui.fake.general.barTexture
        end
    end
    if change then
        change(Style)
    end
    local function newBar()
        local bar = { file = dui.fake.general.barTexture }
        function bar.GetStatusBarTexture()
            return {
                GetTexture = function()
                    return bar.file
                end,
            }
        end
        bars[#bars + 1] = bar
        Style.PaintBarStops(bar)
        return bar
    end
    local function repaint() -- textures, then every module's bars, then the event
        Style.RetextureBars()
        for _, bar in ipairs(bars) do
            if not bar.still then
                Style.PaintBarStops(bar)
            end
        end
        dui.fake.fire("StyleChanged")
    end
    local function pick(value)
        dui.fake.playerSets("general", "barTexture", value)
        repaint()
    end
    local function hooks()
        local count = 0
        for _, hook in ipairs(dui.fake.hooks) do
            count = count + (hook.tbl == Style and not hook.dead and 1 or 0)
        end
        return count
    end
    local ns = session:load("Lustre")
    return { ns = ns, dui = dui, laid = laid, newBar = newBar, pick = pick, repaint = repaint, hooks = hooks }
end

describe("FillSlices.lua", function()
    it("hooks nothing while no texture of ours is in use", function()
        local t = boot("daylight")
        local bar = t.newBar()
        t.dui.fake.login()
        assert.equals(0, t.hooks())
        t.pick(OTHER)
        assert.equals(0, t.hooks())
        assert.equals("daylight", bar.slices) -- as DaylightUI leaves it
    end)

    it("lays the slices again for a texture of ours, and for the one after it, then lets go", function()
        local t = boot("daylight")
        t.dui.fake.login()
        local bar = t.newBar()
        t.pick(OURS)
        assert.equals(OURS, bar.slices)
        assert.equals(2, t.hooks())
        t.pick("lsm:Lustre Storm")
        assert.equals("lsm:Lustre Storm", bar.slices)
        t.pick(OTHER)
        assert.equals(OTHER, bar.slices)
        assert.equals(0, t.hooks())
    end)

    it("reaches a known bar that its module does not paint again", function()
        local t = boot(OURS)
        t.dui.fake.login()
        local bar = t.newBar()
        bar.still = true
        t.pick("lsm:Lustre Tide")
        assert.equals("lsm:Lustre Tide", bar.slices)
    end)

    it("lays nothing again while the texture stays the same", function()
        local t = boot(OURS)
        t.dui.fake.login()
        t.newBar()
        t.repaint()
        local before = t.laid.count
        t.repaint()
        assert.equals(before, t.laid.count)
    end)

    it("stops for good at the first error, without one for the player", function()
        local t = boot(OURS)
        t.dui.fake.login()
        t.dui.Style.PaintBarStops({
            GetStatusBarTexture = function()
                error("gone")
            end,
            on = true,
        })
        assert.truthy(string.find(t.ns.slicesError, "gone", 1, true))
        assert.equals(0, t.hooks())
        t.pick("lsm:Lustre Tide")
        assert.equals(0, t.hooks())
    end)

    it("stays away when DaylightUI draws its bars another way", function()
        local t = boot(OURS, function(Style)
            Style.LayBarStops = nil
            Style.PaintBarStops = function() end
        end)
        t.dui.fake.login()
        assert.equals(0, t.hooks())
        assert.equals(nil, t.ns.slicesError)
    end)
end)
