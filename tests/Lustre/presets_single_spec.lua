-- The bar textures of single frames in a whole look (addons/Lustre/Presets/): saved, used, brought back, and left alone
-- by a look from before they were saved.
local P = dofile("tests/stubs/presets.lua")
local HEALTH, POWER, CAST = "player.media.health", "player.media.power", "playerCastbar.media.bar"
local EMBER, STORM = "lsm:Lustre Ember", "lsm:Lustre Storm"

describe("The bar textures of single frames in a look", function()
    local function boot(opts)
        local t = P.boot(Harness, opts)
        function t.own(path, value)
            t.dui.fake.playerSets("UnitFrames", path, value)
        end
        function t.at(path)
            return t.get("UnitFrames", path)
        end
        return t
    end
    local function mine(t)
        t.own(HEALTH, EMBER)
        t.own(POWER, STORM)
        return t.ns.Presets.Save()
    end

    it("are saved and used", function()
        local t = boot()
        local look = mine(t)
        assert.equals(EMBER, look.set["UnitFrames:" .. HEALTH])
        assert.equals(STORM, look.set["UnitFrames:" .. POWER])
        assert.equals("general", look.set["UnitFrames:" .. CAST])
        t.own(HEALTH, "daylight")
        t.own(POWER, "general")
        t.own(CAST, EMBER)
        assert.truthy(t.use(look.id))
        assert.equals(EMBER, t.at(HEALTH))
        assert.equals(STORM, t.at(POWER))
        assert.equals("general", t.at(CAST))
        t.undo()
        assert.equals("daylight", t.at(HEALTH))
        assert.equals("general", t.at(POWER))
        assert.equals(EMBER, t.at(CAST))
    end)

    it("stay as they are with a look that was saved without them, until it is saved over", function()
        local old = { n = 1, name = "Old", set = { ring = "gem", ["general:barTexture"] = EMBER } }
        local t = boot({ db = { v = 1, next = 2, list = { old } } })
        t.own(HEALTH, STORM)
        t.use("own:1")
        assert.equals(EMBER, t.get("general", "barTexture"))
        assert.equals(STORM, t.at(HEALTH))
        t.ns.Presets.Save({ id = "own:1" })
        assert.equals(STORM, t.ns.Presets.Find("own:1").set["UnitFrames:" .. HEALTH])
    end)

    it("go back to the texture of all bars with a ready look, which would not be seen else", function()
        local t = boot()
        mine(t)
        t.use("frost")
        assert.equals("general", t.at(HEALTH))
        assert.equals("general", t.at(POWER))
        t.undo()
        assert.equals(EMBER, t.at(HEALTH))
        assert.equals(STORM, t.at(POWER))
    end)

    it("are left alone while the part Bar texture is off", function()
        local t = boot()
        mine(t)
        t.ns.Set("presets.parts.texture", false)
        t.use("frost")
        assert.equals(EMBER, t.at(HEALTH))
    end)

    it("give the 3D look in their name to their kind of bar", function()
        local t = boot()
        t.own(HEALTH, EMBER .. " (Tube)")
        local named = t.ns.Presets.Save()
        assert.equals(EMBER, named.set["UnitFrames:" .. HEALTH])
        assert.equals("tube", named.set["finishFor.health"])
        -- Undo cannot write such a name, so the 3D look comes back beside the texture.
        t.use("frost")
        t.undo()
        assert.equals(EMBER, t.at(HEALTH))
        assert.equals("tube", t.ns.Get("finishFor.health"))
    end)

    it("wait for another Undo while their part of DaylightUI is off", function()
        local t = boot()
        t.own(HEALTH, EMBER)
        t.use("frost")
        local function switch(on)
            t.dui.fake.modules.UnitFrames.enabled = on
            t.ns.Places.Forget()
        end
        switch(false)
        t.undo()
        assert.same({}, t.ns.Presets.result.stays)
        switch(true)
        assert.equals("general", t.at(HEALTH))
        assert.equals("Frozen Crown", t.ns.Presets.CanUndo())
        t.undo()
        assert.equals(EMBER, t.at(HEALTH))
        assert.is_nil(t.ns.Presets.CanUndo())
    end)

    it("stay in a look that is saved over while their part of DaylightUI is off", function()
        local t = boot()
        local look = mine(t)
        t.use(look.id)
        t.dui.fake.modules.UnitFrames.enabled = false
        t.ns.Places.Forget()
        t.ns.Set("ring", "gem")
        local new, _, told = t.ns.Presets.Save({ id = look.id })
        assert.equals("gem", new.set.ring)
        assert.equals(EMBER, new.set["UnitFrames:" .. HEALTH])
        assert.same(look.set["place:UnitFrames:colors.health"], new.set["place:UnitFrames:colors.health"])
        assert.equals(true, told.stayed)
        assert.equals(false, t.ns.Presets.State().changed)
        -- A new look has nothing to keep.
        local _, _, other = t.ns.Presets.Save()
        assert.equals(false, other.stayed)
    end)

    it("say so when a 3D look in the name of another frame's texture cannot be kept", function()
        local t = boot()
        t.own("target.media.health", EMBER .. " (Tube)")
        local look, _, told = t.ns.Presets.Save()
        assert.equals(EMBER, look.set["UnitFrames:target.media.health"])
        assert.is_nil(look.set["finishFor.health"])
        assert.equals(true, told.lost)
        t.use("frost")
        t.undo()
        assert.equals(EMBER, t.at("target.media.health"))
        assert.equals(true, t.ns.Presets.result.lost)
        -- Nothing is lost while its kind has the same one.
        t.ns.Set("finishFor.health", "tube")
        t.own("target.media.health", EMBER .. " (Tube)")
        _, _, told = t.ns.Presets.Save()
        assert.equals(false, told.lost)
        t.use("frost")
        t.undo()
        assert.equals(false, t.ns.Presets.result.lost)
    end)

    it("never write a 3D look over the one picked for a kind of bar", function()
        local t = boot()
        t.ns.Set("finishFor.health", "glass")
        t.own(HEALTH, EMBER .. " (Tube)")
        local look, _, told = t.ns.Presets.Save()
        assert.equals("glass", look.set["finishFor.health"])
        assert.equals(true, told.lost)
        t.use("frost")
        t.undo()
        assert.equals("glass", t.ns.Get("finishFor.health"))
        assert.equals(true, t.ns.Presets.result.lost)
    end)

    it("are no change of the player's right after Save over, with a 3D look in the name", function()
        for _, general in ipairs({ true, false }) do
            local t = boot()
            local look = mine(t)
            t.use(look.id)
            if general then
                t.dui.fake.playerSets("general", "barTexture", STORM .. " (Tube)")
            else
                t.own(HEALTH, STORM .. " (Tube)")
            end
            assert.equals(true, t.ns.Presets.State().changed)
            t.ns.Presets.Save({ id = look.id })
            assert.equals(false, t.ns.Presets.State().changed)
            t.ns.Set(general and "finishStrength" or "finishFor.power", general and 0.5 or "satin")
            assert.equals(true, t.ns.Presets.State().changed)
        end
    end)

    it("go into the text of a look and come back, and a wrong one is left out", function()
        local t = boot()
        local look = mine(t)
        local read = assert(t.ns.PresetText.Unpack((t.ns.PresetText.Pack(look))))
        assert.equals(EMBER, read.set["UnitFrames:" .. HEALTH])
        local clean = t.ns.PresetRules.Clean({
            ["UnitFrames:" .. HEALTH] = string.rep("x", 200),
            ["UnitFrames:" .. POWER] = { 1 },
            ["UnitFrames:player.width"] = 900,
            ring = "gem",
        })
        assert.same({ ring = "gem" }, clean)
    end)

    it("count as held on a frame that is not there", function()
        local t = boot()
        local rule = t.ns.PresetRules.Find("UnitFrames:raid.media.health")
        assert.equals(true, t.ns.PresetRules.Holds(rule, "general"))
        assert.equals(false, t.ns.PresetRules.Holds(rule, EMBER))
    end)
end)

describe("Stack looks in a look", function()
    it("is saved and used, and Undo brings the player's back", function()
        for _, stacked in ipairs({ true, false }) do
            local t = P.boot(Harness)
            t.ns.Set("stackLooks", stacked)
            local look = t.ns.Presets.Save()
            assert.equals(stacked, look.set.stackLooks)
            t.ns.Set("stackLooks", not stacked)
            assert.truthy(t.use(look.id))
            assert.equals(stacked, t.ns.Get("stackLooks"))
            t.undo()
            assert.equals(not stacked, t.ns.Get("stackLooks"))
        end
    end)

    it("stays as it is with a ready look and with one from before it was saved", function()
        local old = { n = 1, name = "Old", set = { ring = "gem" } }
        local t = P.boot(Harness, { db = { v = 1, next = 2, list = { old } } })
        t.ns.Set("stackLooks", true)
        t.use("own:1")
        assert.equals(true, t.ns.Get("stackLooks"))
        t.use("frost")
        assert.equals(true, t.ns.Get("stackLooks"))
    end)
end)
