-- Finishes.lua: the light of a 3D look on DaylightUI's bars. Which bars get it, that it follows the player's
-- choices, and that nothing of ours is there while no look is picked.
local Daylight = dofile("tests/stubs/daylightui.lua")
local install = dofile("tests/stubs/bars.lua")
local CORE = { secretTypes = true, skipFiles = { "/Animations/", "/Swatches%.lua$" } }

-- saved = Lustre's saved settings; change(dui, bars, env) runs before Lustre loads.
local function boot(saved, change)
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, { saved = { Lustre = saved } })
    local bars = install(session, dui)
    if change then
        change(dui, bars, session.env)
    end
    local ns = session:load("Lustre")
    local t = { ns = ns, dui = dui, bars = bars, session = session, env = session.env }
    function t.set(key, value)
        dui.fake.playerSets("Lustre", key, value)
        session:flush()
    end
    function t.look(bar) -- "tube", or nil
        local light = bars.light(bar)
        return light and string.match(light:GetTexture(), "light%-(%a+)%.png$")
    end
    return t
end

local function login(t)
    t.dui.fake.login()
    t.session:flush()
end

describe("Finishes.lua, with no look picked", function()
    it("hooks nothing, makes no frame, looks at no frame and draws nothing", function()
        local t = boot()
        local bar = t.bars.new("uf.player.health")
        local frames = #t.bars.all
        login(t)
        t.dui.fake.playerSets("general", "barTexture", "lsm:Lustre Tide")
        t.dui.fake.fire("StyleChanged")
        t.session:flush()
        assert.equals(0, t.dui.fake.lookHooks(true))
        assert.equals(0, t.bars.walks)
        assert.equals(frames, #t.bars.all)
        assert.equals(0, #t.bars.lights(bar))
        assert.equals(nil, t.ns.finishError)
        assert.equals("none", t.ns.Get("finish"))
    end)
end)

describe("Finishes.lua, with a look picked", function()
    it("lights the bars there are and those made later: one texture, over the fill, in a normal blend", function()
        local t = boot()
        login(t)
        local old = t.bars.new("uf.player.health")
        t.set("finish", "tube")
        assert.equals(3, t.dui.fake.lookHooks())
        local new = t.bars.new("uf.target.power")
        assert.equals(nil, t.bars.light(new)) -- a frame later: its maker is not done with it
        t.session:flush()
        for _, bar in ipairs({ old, new }) do
            local light = t.bars.light(bar)
            assert.equals("tube", t.look(bar))
            local layer, sublevel = light:GetDrawLayer()
            assert.equals("ARTWORK", layer)
            assert.equals(5, sublevel)
            assert.equals("BLEND", light:GetBlendMode())
            assert.equals(bar:GetStatusBarTexture(), light.masksOf)
            assert.equals(1, light.follows)
            assert.equals(1, light:GetAlpha())
        end
        assert.equals(nil, t.ns.finishError)
    end)

    it("is there as it loads when it was saved, so bars made at login have it", function()
        local t = boot({ finish = "glass" })
        assert.equals(3, t.dui.fake.lookHooks())
        local bar = t.bars.new("uf.player.health")
        login(t)
        assert.equals("glass", t.look(bar))
        assert.equals(3, t.dui.fake.lookHooks(true)) -- login puts in none again
    end)

    it("needs no texture of ours: any bar texture takes it", function()
        for _, texture in ipairs({ "daylight", "lsm:Somebody Else", "lsm:Lustre Fire" }) do
            local t = boot({ finish = "tube" })
            t.dui.fake.general.barTexture = texture
            local bar = t.bars.new("uf.player.health")
            login(t)
            assert.equals("tube", t.look(bar), texture)
        end
    end)

    it("changes the look and the strength on the same texture, and takes all of it away again", function()
        local t = boot({ finish = "tube" })
        local bar = t.bars.new("uf.player.health")
        login(t)
        t.set("finish", "velvet")
        t.set("finishStrength", 0.4)
        assert.equals("velvet", t.look(bar))
        assert.equals(0.4, t.bars.light(bar):GetAlpha())
        assert.equals(1, t.bars.light(bar).follows) -- tied once: the fill is the same
        t.set("finish", "none")
        assert.equals(nil, t.bars.light(bar))
        assert.equals(0, t.dui.fake.lookHooks())
        local later = t.bars.new("uf.player.power")
        t.session:flush()
        assert.equals(0, #t.bars.lights(later))
        t.set("finish", "ingot")
        assert.equals("ingot", t.look(bar))
        assert.equals("ingot", t.look(later))
        assert.equals(1, #t.bars.lights(bar))
    end)

    it("gives a kind of bar a look of its own, or none, or only that kind one", function()
        local t = boot({ finish = "tube", finishFor = { cast = "bevel", health = "none" } })
        local health, power = t.bars.new("uf.player.health"), t.bars.new("uf.player.power")
        local cast, plain = t.bars.new("uf.cast.player"), t.bars.new(nil)
        login(t)
        assert.equals(nil, t.look(health))
        assert.equals("tube", t.look(power))
        assert.equals("bevel", t.look(cast))
        assert.equals("tube", t.look(plain))
        t.set("finish", "none")
        assert.equals(nil, t.look(power))
        assert.equals("bevel", t.look(cast))
        assert.equals(3, t.dui.fake.lookHooks())
        t.set("finishFor.cast", "same")
        assert.equals(0, t.dui.fake.lookHooks())
    end)

    it("counts a word it does not know as the default", function()
        local t = boot({ finish = "gone", finishFor = { cast = "gone" } })
        assert.equals(nil, t.ns.Finishes.Look())
        assert.equals(0, t.dui.fake.lookHooks())
        t = boot({ finish = "tube", finishFor = { cast = "gone" } })
        assert.equals("tube", t.ns.Finishes.Look("cast").id)
    end)

    it("knows the kind of every bar DaylightUI names", function()
        local Finishes = boot().ns.Finishes
        local want = {
            ["uf.player.health"] = "health",
            ["uf.personal.health"] = "health",
            ["uf.targettarget.power"] = "power",
            ["uf.personal.power"] = "power",
            ["uf.druid"] = "power",
            ["uf.party.health"] = "group",
            ["uf.raid.power"] = "group",
            ["uf.partyPet.health"] = "group",
            ["uf.cast.boss"] = "cast",
            ["plates.health"] = "plate",
            ["plates.cast"] = "plate",
            ["plates.combo"] = "plate",
            ["uf.combo"] = "points",
            ["uf.res.runes"] = "points",
            ["uf.swing"] = "swing",
            ["bars.cdm"] = "cooldown",
            ["panel.xp"] = "xp",
            ["panel.meter"] = "meter",
            ["quests.progress"] = "quest",
            ["tooltip.health"] = "tooltip",
        }
        local seen = {}
        for slot, kind in pairs(want) do
            assert.equals(kind, Finishes.KindOf(slot), slot)
            seen[kind] = true
        end
        assert.equals(nil, Finishes.KindOf(nil))
        assert.equals(nil, Finishes.KindOf("new.thing"))
        for _, kind in ipairs(Finishes.KINDS) do
            assert.truthy(seen[kind.id], kind.id)
            assert.equals("same", boot().ns.Get("finishFor." .. kind.id)) -- each has its default
        end
    end)

    it("leaves see-through bars over another bar bare", function()
        local t = boot()
        login(t)
        local function make()
            return {
                t.bars.new("uf.player.health", { over = true, alpha = 0.82 }), -- a heal
                t.bars.new("uf.player.power", { over = true }), -- a cost that has not got its color yet
                t.bars.new("plates.health", { over = true }),
                t.bars.new("uf.druid", { over = true, alpha = 0.3 }), -- what a druid may get
                t.bars.new(nil, { over = true, alpha = Harness.secret(1) }), -- cannot be told
            }
        end
        local early = make()
        t.set("finish", "tube")
        local late = make()
        t.session:flush()
        for i = 1, #early do
            assert.equals(0, #t.bars.lights(early[i]), i)
            assert.equals(0, #t.bars.lights(late[i]), i)
        end
        assert.equals(nil, t.ns.finishError)
    end)

    it("lights a solid bar that covers or replaces another, and the experience bar", function()
        local t = boot({ finish = "tube" })
        local low = t.bars.new(nil, { over = true }) -- a healer's low mana
        local energy = t.bars.new("uf.druid", { over = true }) -- a druid's energy while it is secret
        local experience = t.bars.new("panel.xp", { over = true, alpha = 0.9 }) -- however solid
        login(t)
        for _, bar in ipairs({ low, energy, experience }) do
            assert.equals("tube", t.look(bar))
        end
    end)

    it("takes the game's bars that DaylightUI styles for a slot, and asks nothing of any other frame", function()
        local t = boot()
        login(t)
        local early, foreign = t.bars.game("bars.cdm"), t.bars.foreign()
        local window = t.bars.game(nil)
        t.set("finish", "satin")
        local late = t.bars.game("tooltip.health")
        t.dui.Style.TrackBar(late, nil, "tooltip.health")
        t.session:flush()
        assert.equals("satin", t.look(early))
        assert.equals("satin", t.look(late))
        assert.equals(1, t.bars.asked[late])
        assert.equals(nil, t.bars.asked[foreign])
        assert.equals(nil, t.bars.asked[window])
        -- One styled now, without a slot, stays as it is too.
        local fresh = t.bars.game(nil)
        t.session:flush()
        assert.equals(nil, t.bars.asked[fresh])
        assert.equals(0, #t.bars.lights(fresh))
        -- A known bar that comes by again is not looked at again.
        t.dui.Style.TrackBar(late, nil, "tooltip.health")
        t.dui.Style.TrackBar(early, nil, "bars.cdm")
        t.session:flush()
        assert.equals(1, t.bars.asked[late])
        assert.equals(1, t.bars.asked[early])
        -- DaylightUI also tracks plain textures, such as the trail of lost health.
        local trail = foreign:CreateTexture()
        t.dui.Style.TrackBar(trail, "fill", "uf.player.health")
        t.session:flush()
        assert.equals(nil, t.ns.finishError)
    end)

    it("leaves a fill to the plugin that claimed it, and comes back when it is free", function()
        local t = boot({ finish = "tube" })
        local plate = t.env.CreateFrame("Frame")
        local body = t.env.CreateFrame("Frame", nil, plate)
        local health = t.bars.new("plates.health", { parent = body })
        local cast = t.bars.new("plates.cast", { parent = body })
        t.bars.claims[plate] = { healthFill = true }
        login(t)
        assert.equals(nil, t.look(health))
        assert.equals("tube", t.look(cast))
        t.bars.claims[plate] = nil
        t.dui.fake.fire("StyleChanged")
        t.session:flush()
        assert.equals("tube", t.look(health))
    end)

    it("leaves every kind of claimed fill alone", function()
        for slot, part in pairs({
            ["uf.player.health"] = "healthFill",
            ["uf.player.power"] = "powerFill",
            ["plates.power"] = "powerFill",
            ["uf.cast.player"] = "fill",
            ["plates.cast"] = "fill",
            ["panel.meter"] = "fill",
            ["panel.xp"] = "fill",
        }) do
            local t = boot({ finish = "tube" })
            local owner = t.env.CreateFrame("Frame")
            local bar = t.bars.new(slot, { parent = owner })
            t.bars.claims[owner] = { [part] = true }
            login(t)
            assert.equals(nil, t.look(bar), slot)
            t.bars.claims[owner] = { name = true }
            t.dui.fake.fire("StyleChanged")
            t.session:flush()
            assert.equals("tube", t.look(bar), slot)
        end
    end)

    it("sees a claim that begins or ends while playing", function()
        local t = boot({ finish = "tube" })
        local owner = t.env.CreateFrame("Frame")
        local bar = t.bars.new("panel.meter", { parent = owner })
        login(t)
        t.bars.claim(owner, { fill = true })
        t.session:flush()
        assert.equals(nil, t.look(bar))
        t.bars.claim(owner, nil)
        t.session:flush()
        assert.equals("tube", t.look(bar))
        local asked = t.bars.asked[bar]
        t.dui.APIReport.Count("Other", "hooks") -- a count of something else is no claim
        t.session:flush()
        assert.equals(asked, t.bars.asked[bar])
    end)

    it("works without the count that tells of claims", function()
        local t = boot({ finish = "tube" }, function(dui)
            dui.APIReport.Count = nil
        end)
        local bar = t.bars.new("uf.player.health")
        login(t)
        assert.equals("tube", t.look(bar))
        assert.equals(2, t.dui.fake.lookHooks())
    end)

    it("takes a look that is known only at login", function()
        local t = boot()
        local bar = t.bars.new("uf.player.health")
        t.dui.fake.saved.Lustre = { finish = "bevel" } -- the profile of the player's talents, without an event
        login(t)
        assert.equals("bevel", t.look(bar))
    end)

    it("waits for a bar that has no fill yet", function()
        local t = boot({ finish = "tube" })
        local bar, good = t.bars.new("uf.player.health"), t.bars.new("uf.player.power")
        local fill = bar:GetStatusBarTexture()
        bar._bar = nil
        login(t)
        assert.equals(nil, t.ns.finishError)
        assert.equals(0, #t.bars.lights(bar))
        assert.equals("tube", t.look(good))
        bar._bar = fill
        t.dui.fake.fire("StyleChanged")
        t.session:flush()
        assert.equals("tube", t.look(bar))
    end)

    it("stops the picture at its edges, so the top does not bleed into the foot", function()
        local t = boot({ finish = "tube" })
        local bar = t.bars.new("uf.player.health")
        login(t)
        assert.equals("CLAMP CLAMP", table.concat(t.bars.light(bar)._wrap, " "))
    end)

    it("stands up with an upright bar: the top of the picture is at the left", function()
        local t = boot({ finish = "tube" })
        t.dui.fake.addScope("UnitFrames", {})
        local bar = t.bars.new("uf.raid.health", { upright = true })
        login(t)
        assert.equals("0 0 1 0 0 1 1 1", table.concat(t.bars.light(bar)._texCoord, " "))
        bar.turn = "HORIZONTAL"
        t.dui.fake.playerSets("UnitFrames", "raid.fillVertical", false)
        t.session:flush()
        assert.equals("0 1 0 1", table.concat(t.bars.light(bar)._texCoord, " "))
    end)

    it("looks again after a fight, when DaylightUI lays out what was changed in it", function()
        local t = boot({ finish = "tube" })
        t.dui.fake.addScope("UnitFrames", {})
        local bar = t.bars.new("uf.raid.health")
        login(t)
        t.session:setCombat(true)
        t.dui.fake.playerSets("UnitFrames", "raid.fillVertical", true)
        t.session:flush()
        bar.turn = "VERTICAL"
        t.session:setCombat(false)
        t.session:flush()
        assert.equals(8, #t.bars.light(bar)._texCoord)
    end)

    it("does not touch a bar that is closed to AddOns", function()
        local t = boot({ finish = "tube" })
        local shut, later = t.bars.new("plates.health", { forbidden = true }), t.bars.new("plates.health")
        login(t)
        assert.equals(nil, t.bars.asked[shut])
        assert.equals(0, #t.bars.lights(shut))
        later._forbidden = true
        t.bars.lights(later)[1].Hide = function()
            error("forbidden")
        end
        t.set("finish", "none")
        t.set("finish", "tube")
        assert.equals(nil, t.ns.finishError)
    end)

    it("ties the light again when a bar has another fill", function()
        local t = boot({ finish = "tube" })
        local bar = t.bars.new("uf.player.health")
        login(t)
        local fill = bar:CreateTexture()
        fill:Hide()
        bar._bar = fill
        t.dui.fake.fire("StyleChanged")
        t.session:flush()
        assert.equals(fill, t.bars.light(bar).masksOf)
        assert.equals(2, t.bars.light(bar).follows)
    end)
end)

describe("Finishes.lua, when DaylightUI is another one", function()
    it("switches all of it off at the first error, and keeps the error for us", function()
        local t = boot({ finish = "tube" })
        local good = t.bars.new("uf.player.health")
        login(t)
        t.dui.Style.FollowFill = function()
            error("changed")
        end
        t.bars.new("uf.player.power")
        t.session:flush()
        assert.truthy(string.find(t.ns.finishError, "changed", 1, true))
        assert.equals(false, t.ns.Finishes.Works())
        assert.equals(nil, t.bars.light(good))
        assert.equals(0, t.dui.fake.lookHooks())
        t.set("finish", "glass")
        assert.equals(nil, t.bars.light(good))
        assert.equals(0, t.dui.fake.lookHooks())
    end)

    it("stays away when a call it needs is missing", function()
        for _, name in ipairs({ "Bar", "TrackBar", "BarBack", "BarSlot", "FollowFill", "SameMasks" }) do
            local t = boot({ finish = "tube" }, function(dui)
                dui.Style[name] = nil
            end)
            login(t)
            assert.equals(false, t.ns.Finishes.Works(), name)
            assert.equals(0, t.dui.fake.lookHooks(true))
            assert.equals(nil, t.ns.finishError)
        end
        local t = boot({ finish = "tube" }, function(_, _, env)
            env.EnumerateFrames = nil
        end)
        assert.equals(false, t.ns.Finishes.Works())
    end)
end)
