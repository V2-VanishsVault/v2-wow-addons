-- Media.lua and Finishes.lua: "Lustre Fire (Tube)" in DaylightUI's texture menus (ADR-0120). What the menus offer, that
-- such a pick shows the flat file with its light on every bar that has it, and that nothing stays behind.
local Daylight = dofile("tests/stubs/daylightui.lua")
local installBars = dofile("tests/stubs/bars.lua")
local installMedia = dofile("tests/stubs/media.lua")
local CORE = { secretTypes = true, skipFiles = { "/Animations/", "/Swatches%.lua$" } }
local TUBE = "lsm:Lustre Fire (Tube)"
local LOOKS = { "Tube", "Glass", "Bevel", "Ingot", "Satin", "Velvet" }

-- o: saved = Lustre's settings, general = DaylightUI's, change(t) runs before Lustre loads, stay = no login yet
local function boot(o)
    o = o or {}
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, { saved = { Lustre = o.saved }, general = o.general })
    local bars = installBars(session, dui)
    local t = { dui = dui, bars = bars, session = session, media = installMedia(session, dui, bars) }
    if o.change then
        o.change(t)
    end
    t.ns = session:load("Lustre")
    function t.login()
        dui.fake.login()
        session:flush()
    end
    function t.set(key, value)
        dui.fake.playerSets("Lustre", key, value)
        session:flush()
    end
    function t.look(bar) -- "tube", or nil
        local light = bars.light(bar)
        return light and string.match(light:GetTexture(), "light%-(%a+)%.png$")
    end
    function t.hooked(name) -- live hooks and wraps on that function
        local count = 0
        for _, hook in ipairs(dui.fake.hooks) do
            if hook.name == name and not hook.dead then
                count = count + 1
            end
        end
        return count
    end
    if not o.stay then
        t.login()
    end
    return t
end

-- Errors the game's error handler gets from here on.
local function catch(t)
    local seen = {}
    t.session.env.geterrorhandler = function()
        return function(err)
            seen[#seen + 1] = tostring(err)
        end
    end
    return seen
end

local function indexOf(list, value)
    for i, one in ipairs(list) do
        if one == value then
            return i
        end
    end
end

local function versions(menu)
    local count = 0
    for _, key in ipairs(menu.keys) do
        count = count + (string.find(key, "^lsm:Lustre .+ %(%a+%)$") and 1 or 0)
    end
    return count
end

describe("the 3D versions in a menu for the fill of bars", function()
    it("follow each flat texture of ours, in the order of the looks, and nothing else changes", function()
        local t = boot()
        local menu, keys, values = t.media.open(t.media.fill("barTexture"), "daylight")
        local at = indexOf(menu.keys, "lsm:Lustre Fire")
        for i, look in ipairs(LOOKS) do
            assert.equals("lsm:Lustre Fire (" .. look .. ")", menu.keys[at + i])
            assert.equals("Lustre Fire (" .. look .. ")", menu.values[menu.keys[at + i]])
        end
        assert.equals(51 * 6, versions(menu))
        assert.equals(#keys + 51 * 6, #menu.keys)
        assert.equals("daylight", menu.current)
        assert.equals(nil, values[TUBE]) -- DaylightUI's own tables are left alone
        local rest = {}
        for _, key in ipairs(menu.keys) do
            if not string.find(key, "^lsm:Lustre .+%)$") then
                rest[#rest + 1] = key
            end
        end
        assert.equals(table.concat(keys, "|"), table.concat(rest, "|"))
    end)

    it("are never told to LibSharedMedia, so no other AddOn lists them", function()
        local t = boot({ general = { barTexture = TUBE } })
        t.media.open(t.media.fill("barTexture"), TUBE)
        for name in pairs(t.session.env.LibStub("LibSharedMedia-3.0"):HashTable("statusbar")) do
            assert.falsy(string.find(name, "^Lustre .+%)$"), name)
        end
    end)

    it("show the flat picture with their light over it, also when a row is used again", function()
        local t = boot({ saved = { finishStrength = 0.5 } })
        local menu = t.media.open(t.media.fill("barTexture"))
        local at = indexOf(menu.keys, "lsm:Lustre Fire")
        t.media.scroll(at)
        local rows = t.media.rows
        assert.equals(nil, t.media.light(rows[1]))
        for i, look in ipairs(LOOKS) do
            local file, light = t.media.light(rows[i + 1])
            assert.equals(t.ns.Finishes.File(string.lower(look)), file)
            assert.equals(0.5, light:GetAlpha())
            assert.equals("BORDER", (light:GetDrawLayer()))
            assert.equals(t.ns.Texture("fire"), rows[i + 1].swatch:GetTexture())
        end
        t.media.scroll(at + 1)
        assert.equals(t.ns.Finishes.File("tube"), (t.media.light(rows[1])))
        t.media.open(t.media.back("barBack")) -- another menu takes the rows
        for _, row in ipairs(rows) do
            assert.equals(nil, t.media.light(row))
        end
    end)

    it("light the row General too, when the texture it stands for has a look in its name", function()
        local t = boot({ general = { barTexture = TUBE } })
        t.media.slot("bars.cdm", "Cooldowns", "media.bar")
        t.dui.fake.addScope("Cooldowns", { media = { bar = "general" } })
        t.media.open(t.media.fill("media.bar", "Cooldowns"), "general")
        assert.equals("Lustre Fire (Tube) (General)", t.media.rows[1].word)
        assert.equals(t.ns.Finishes.File("tube"), (t.media.light(t.media.rows[1])))
        t.media.sets("general", "barTexture", "lsm:Lustre Fire")
        t.media.open(t.media.fill("media.bar", "Cooldowns"), "general")
        assert.equals(nil, t.media.light(t.media.rows[1]))
    end)

    it("are not offered for the empty part of a bar, or in another kind of menu", function()
        local t = boot()
        assert.equals(0, versions(t.media.open(t.media.back("barBack"))))
        t.dui.Widgets.OpenMenu(nil, { "lsm:Lustre Fire" }, { ["lsm:Lustre Fire"] = "x" }, nil, function() end)
        assert.equals(1, #t.media.menu.keys)
        local opts = { preview = "bar", fetch = t.media.fill("barTexture").fetch, over = function() end }
        t.dui.Widgets.OpenMenu(nil, { "lsm:Lustre Fire" }, { ["lsm:Lustre Fire"] = "x" }, nil, function() end, 9, opts)
        assert.equals(opts, t.media.menu.opts) -- somebody else draws on these rows
        assert.equals(9, t.media.menu.width)
        assert.equals(nil, t.ns.menuError)
    end)

    it("are gone with 'Only the flat ones', without a hook, and a hidden one that is picked keeps working", function()
        local t = boot({ saved = { menuLooks = "flat" }, general = { barTexture = TUBE } })
        local bar = t.bars.new("uf.player.health")
        t.session:flush()
        assert.equals(0, versions(t.media.open(t.media.fill("barTexture"), TUBE)))
        assert.equals(0, t.hooked("OpenMenu"))
        assert.equals("tube", t.look(bar))
        assert.equals(t.ns.Texture("fire"), t.dui.Style.SharedBar())
        t.set("menuLooks", "all")
        assert.equals(51 * 6, versions(t.media.open(t.media.fill("barTexture"))))
        t.set("menuLooks", "flat")
        assert.equals(0, t.hooked("OpenMenu"))
    end)

    it("leave DaylightUI's own menu when something breaks, and the error is reported", function()
        local t = boot()
        local seen = catch(t)
        local item = t.media.fill("barTexture")
        local fetch, broken = item.fetch, true
        item.fetch = function(key)
            if broken then
                broken = false
                error("changed")
            end
            return fetch(key)
        end
        local menu, keys = t.media.open(item)
        assert.equals(#keys, #menu.keys)
        assert.equals(1, #seen)
        assert.truthy(string.find(t.ns.menuError, "changed", 1, true))
        assert.equals(0, t.hooked("OpenMenu"))
    end)

    it("leave no light on DaylightUI's rows after an error", function()
        local t = boot()
        local seen = catch(t)
        local menu = t.media.open(t.media.fill("barTexture"))
        t.media.scroll(indexOf(menu.keys, "lsm:Lustre Fire"))
        assert.truthy(t.media.light(t.media.rows[2]))
        t.ns.Finishes.Strength = function()
            error("changed")
        end
        t.media.scroll(indexOf(menu.keys, "lsm:Lustre Fire") + 1)
        t.media.open(t.media.back("barBack"))
        for _, row in ipairs(t.media.rows) do
            assert.equals(nil, t.media.light(row))
        end
        assert.equals(1, #seen)
        assert.truthy(string.find(t.ns.menuError, "changed", 1, true))
    end)

    it("stay out when this DaylightUI lacks a call they need", function()
        for _, cut in ipairs({
            function(t)
                t.dui.Media.Fetch = nil
            end,
            function(t)
                t.dui.Style.BarKey = nil
            end,
            function(t)
                t.dui.Style.FollowFill = nil -- no light on the bars, so none in the menus
            end,
            function(t)
                t.dui.Widgets.OpenMenu = nil
            end,
        }) do
            local t = boot({ change = cut })
            if t.dui.Widgets.OpenMenu then
                t.dui.Widgets.OpenMenu(
                    nil,
                    { "lsm:Lustre Fire" },
                    { ["lsm:Lustre Fire"] = "x" },
                    nil,
                    function() end,
                    nil,
                    {
                        preview = "bar",
                        fetch = function()
                            return "a"
                        end,
                    }
                )
                assert.equals(1, #t.media.menu.keys)
            end
            assert.equals(nil, t.ns.menuError)
            assert.equals(nil, t.ns.mediaError)
        end
    end)
end)

describe("a pick with a look in its name", function()
    it("is resolved from the start, before login, and lights the bars made then", function()
        local t = boot({ stay = true, general = { barTexture = TUBE } })
        local file = t.dui.Style.SharedBar("uf.player.health") -- as DaylightUI makes a bar while it logs in
        assert.equals(t.ns.Texture("fire"), file)
        local bar = t.bars.new("uf.player.health")
        t.login()
        assert.equals("tube", t.look(bar))
        assert.equals(nil, t.ns.finishError)
    end)

    it("needs no hook of the looks while nobody picked one, and changes no other texture", function()
        local t = boot()
        assert.equals(0, t.hooked("Fetch"))
        assert.equals(0, t.hooked("Bar"))
        assert.equals(1, t.dui.fake.lookHooks()) -- the menus
        t.media.sets("general", "barTexture", TUBE)
        assert.equals(1, t.hooked("Fetch"))
        local Media = t.dui.Media
        assert.equals(t.ns.Texture("tide"), Media.Fetch("statusbar", "lsm:Lustre Tide"))
        assert.equals(nil, Media.Fetch("statusbar", "daylight"))
        assert.equals(nil, Media.Fetch("statusbar", "lsm:Somebody Else (Tube)"))
        assert.equals(nil, Media.Fetch("font", TUBE))
        assert.equals(TUBE, t.media.fetched[#t.media.fetched])
    end)

    it("shows at once when picked in the menu, and goes without a trace", function()
        local t = boot()
        local bar = t.bars.new("uf.player.health")
        local menu = t.media.open(t.media.fill("barTexture"))
        menu.pick(TUBE)
        assert.equals(TUBE, t.dui.fake.general.barTexture)
        assert.equals("tube", t.look(bar))
        menu.pick("lsm:Lustre Fire (Glass)")
        assert.equals("glass", t.look(bar))
        menu.pick("lsm:Lustre Fire")
        assert.equals(nil, t.look(bar))
        assert.equals(1, t.dui.fake.lookHooks())
    end)

    it("is resolved before the module of its setting draws, which is before anybody is told", function()
        local t = boot()
        local drawn
        t.media.slot("uf.player.health", "UnitFrames", "player.media.health")
        t.dui.fake.addScope("UnitFrames", { player = { media = { health = "general" } } })
        t.dui.fake.modules.UnitFrames.OnSettingChanged = function()
            drawn = t.dui.Style.SharedBar("uf.player.health")
        end
        t.media.open(t.media.fill("player.media.health", "UnitFrames"), "general").pick(TUBE)
        assert.equals(t.ns.Texture("fire"), drawn)
    end)

    it("goes before the look of our page, and a flat name follows the page", function()
        local t =
            boot({ saved = { finish = "glass", finishFor = { cast = "bevel" } }, general = { barTexture = TUBE } })
        t.media.slot("uf.cast.player", "UnitFrames", "cast.media")
        t.dui.fake.addScope("UnitFrames", { cast = { media = "general" } })
        local health, cast = t.bars.new("uf.player.health"), t.bars.new("uf.cast.player")
        t.session:flush()
        assert.equals("tube", t.look(health))
        assert.equals("tube", t.look(cast))
        t.media.sets("UnitFrames", "cast.media", "lsm:Lustre Tide")
        assert.equals("bevel", t.look(cast))
        t.media.sets("general", "barTexture", "daylight")
        assert.equals("glass", t.look(health))
    end)

    it("follows DaylightUI's rules: a bar's own pick, then its parent's, then that of all bars", function()
        local t = boot({ general = { barTexture = "lsm:Lustre Tide (Satin)" } })
        t.media.slot("bars.parent", "Cooldowns", "parent")
        t.media.slot("bars.cdm", "Cooldowns", "child", "bars.parent")
        t.dui.fake.addScope("Cooldowns", { parent = "general", child = "general" })
        local bar, other = t.bars.new("bars.cdm"), t.bars.new("uf.player.health")
        t.session:flush()
        assert.equals("satin", t.look(bar))
        t.media.sets("Cooldowns", "parent", "lsm:Lustre Fire (Ingot)")
        assert.equals("ingot", t.look(bar))
        t.media.sets("Cooldowns", "child", "lsm:Lustre Fire (Velvet)")
        assert.equals("velvet", t.look(bar))
        t.media.sets("Cooldowns", "child", "daylight")
        assert.equals(nil, t.look(bar))
        assert.equals("satin", t.look(other))
        assert.equals(nil, t.ns.finishError)
    end)

    it("comes with another profile, which tells of no setting: DaylightUI draws once more", function()
        local t = boot()
        local bar, before = t.bars.new("uf.player.health"), t.media.repaints
        t.dui.fake.general.barTexture = TUBE
        t.dui.fake.fire("StyleChanged")
        t.session:flush()
        assert.equals("tube", t.look(bar))
        assert.equals(before + 1, t.media.repaints)
    end)

    it("falls back to DaylightUI's texture after an error, which is reported", function()
        local t = boot({
            stay = true,
            general = { barTexture = TUBE },
            change = function(t)
                t.dui.API.For("Lustre").Wrap = function()
                    return false
                end
            end,
        })
        assert.truthy(string.find(t.ns.mediaError or "", "refused", 1, true))
        assert.equals(nil, t.dui.Style.SharedBar())
        assert.equals(false, t.ns.Media.NamesWork())
    end)
end)

describe("a look by name in DaylightUI's windows", function()
    it("lights bars there are and new ones, in their round shape, and only a name does so", function()
        local t = boot({ saved = { finish = "glass" } })
        local old = t.media.pill()
        t.session:flush()
        assert.equals(0, t.hooked("PaintBarTexture"))
        t.media.sets("general", "windowBar", TUBE)
        local new = t.media.pill()
        for _, bar in ipairs({ old, new }) do
            local light
            for _, texture in ipairs(t.bars.lights(bar)) do
                if texture ~= bar.grain then
                    light = texture
                end
            end
            assert.equals(t.ns.Finishes.File("tube"), light:GetTexture())
            assert.equals(true, light:IsShown())
            assert.equals(2, light:GetNumMaskTextures())
            assert.equals(bar.grain:GetMaskTexture(1), light:GetMaskTexture(1))
            bar.testLight = light
        end
        t.media.sets("general", "windowBar", "lsm:Lustre Fire")
        assert.equals(false, old.testLight:IsShown())
        assert.equals(false, new.testLight:IsShown())
        assert.equals(0, t.hooked("PaintBarTexture"))
    end)

    it("follows Strength, and puts nothing on the other bars", function()
        local t = boot({ general = { windowBar = TUBE } })
        local pill, bar = t.media.pill(), t.bars.new("uf.player.health")
        t.set("finishStrength", 0.4)
        local list = t.bars.lights(pill)
        assert.equals(0.4, list[#list]:GetAlpha())
        assert.equals(nil, t.look(bar))
        assert.equals(0, t.hooked("Bar"))
    end)
end)

describe("a look by name on a shield", function()
    it("is offered in both menus, and lights the shield no stronger than the shield is", function()
        local t = boot()
        local frame = t.media.unitFrames()
        t.media.sets("general", "barBack", "daylight")
        assert.equals(0, t.hooked("StylePrediction"))
        assert.equals(51 * 6, versions(t.media.open(t.media.shield("colors.overshieldStyle"))))
        t.media.open(t.media.shield("colors.absorbStyle")).pick(TUBE)
        for _, bar in ipairs({ frame.absorbs, frame.absorbs.wedge, frame.healAbsorbs, frame.overshield }) do
            assert.equals("tube", t.look(bar))
            assert.equals(0.5, t.bars.light(bar):GetAlpha())
        end
        t.media.sets("UnitFrames", "colors.overshieldStyle", "lsm:Lustre Fire (Glass)")
        assert.equals("glass", t.look(frame.overshield))
        assert.equals("tube", t.look(frame.absorbs))
        t.media.sets("UnitFrames", "colors.overshieldStyle", "stripes")
        assert.equals(nil, t.look(frame.overshield))
        t.media.sets("UnitFrames", "colors.absorbStyle", "stripes")
        assert.equals(nil, t.look(frame.absorbs))
        assert.equals(1, t.dui.fake.lookHooks())
        assert.equals(nil, t.ns.finishError)
    end)

    it("takes a secret color, and a look of our page leaves shields alone", function()
        local t = boot({ saved = { finish = "glass" } })
        local frame = t.media.unitFrames()
        t.media.sets("general", "barBack", "daylight")
        assert.equals(nil, t.look(frame.absorbs))
        frame.overshield.GetStatusBarColor = function()
            return 1, 1, 1, Harness.secret(0.5)
        end
        t.media.sets("UnitFrames", "colors.absorbStyle", TUBE)
        assert.equals("tube", t.look(frame.overshield))
        assert.equals(nil, t.ns.finishError)
    end)

    it("is not offered when DaylightUI draws shields another way", function()
        local t = boot()
        t.media.unitFrames()
        t.media.UF.StylePrediction = nil
        assert.equals(0, versions(t.media.open(t.media.shield("colors.absorbStyle"))))
    end)
end)

describe("a look by name on the execute range of nameplates", function()
    local TEAL = "lsm:Lustre Tide (Glass)"
    local function plateBoot(settings, general, saved)
        return boot({
            general = general,
            saved = saved,
            change = function(t)
                t.media.nameplate(settings)
            end,
        })
    end
    -- Our lights that show among those DaylightUI hands the answer to.
    local function lights(plate)
        local out = {}
        for _, light in ipairs(plate.exec.lights) do
            if light ~= plate.exec.hotTex and light:IsShown() then
                out[#out + 1] = light
            end
        end
        return out
    end

    it("is offered in its menu, and lights both bands with their shape and strength", function()
        local t = plateBoot()
        local plate = t.media.plate
        local made = {}
        local create = plate.exec.CreateTexture
        plate.exec.CreateTexture = function(...)
            made[#made + 1] = create(...)
            return made[#made]
        end
        assert.equals(0, t.hooked("LayoutExecute"))
        local menu = t.media.open(t.media.fill("media.execute", "Nameplates"), "general")
        assert.equals(51 * 6, versions(menu))
        menu.pick(TEAL)
        assert.equals(1, t.hooked("LayoutExecute"))
        assert.equals(1, #made)
        local lit = lights(plate)
        assert.equals(1, #lit)
        for _, light in ipairs({ made[1], lit[1] }) do
            assert.equals(t.ns.Finishes.File("glass"), light:GetTexture())
            assert.equals(-6, (light:GetVertexOffset(4)))
        end
        assert.equals(0.2, made[1]:GetAlpha())
        assert.equals(1, lit[1]:GetAlpha())
        assert.equals(0.5, lit[1]:GetParent():GetAlpha())
        assert.equals(plate.exec.hot, lit[1]:GetParent():GetParent())
        t.set("finishStrength", 0.5)
        assert.equals(0.1, made[1]:GetAlpha())
        assert.equals(0.25, lit[1]:GetParent():GetAlpha())
        assert.equals(1, #lights(plate)) -- once in the list
        t.media.sets("Nameplates", "media.execute", "lsm:Lustre Tide")
        assert.equals(false, made[1]:IsShown())
        assert.equals(false, lit[1]:IsShown())
        assert.equals(0, t.hooked("LayoutExecute"))
        assert.equals(nil, t.ns.finishError)
    end)

    it("takes the secret answer whether the enemy is low without looking at it", function()
        local t = plateBoot({ media = { execute = TEAL } })
        local secret = Harness.secret(0)
        t.media.low = secret
        t.media.Plate.UpdateExecute(t.media.plate)
        t.media.Plate.LayoutExecute(t.media.plate)
        assert.equals(1, #lights(t.media.plate))
        assert.equals(nil, t.ns.finishError)
    end)

    it("follows the texture of all bars, but only while the range is set to Bar texture", function()
        local t = plateBoot({ executeTexture = "flat" }, { barTexture = TUBE })
        assert.equals(0, #lights(t.media.plate))
        assert.equals(0, t.hooked("LayoutExecute"))
        t.media.sets("Nameplates", "executeTexture", "bar")
        assert.equals(t.ns.Finishes.File("tube"), lights(t.media.plate)[1]:GetTexture())
        t.media.sets("Nameplates", "executeTexture", "neon")
        assert.equals(0, #lights(t.media.plate))
    end)

    it("wakes up for Bar texture when nothing else has a look", function()
        local t = plateBoot({ executeTexture = "flat", media = { execute = TEAL } })
        assert.equals(0, t.hooked("LayoutExecute"))
        t.media.sets("Nameplates", "executeTexture", "bar")
        assert.equals(1, #lights(t.media.plate))
    end)

    it("lights the whole bar only while the health bar has no light of its own", function()
        local t = plateBoot({ executeStyle = "bar", media = { execute = TEAL } })
        local lit = lights(t.media.plate)
        assert.equals(1, #lit)
        assert.equals(t.media.plate.health, lit[1]:GetParent():GetParent())
        assert.equals(1, lit[1].follows)
        t.set("finish", "tube")
        assert.equals(0, #lights(t.media.plate))
        assert.equals("tube", t.look(t.media.plate.health))
        t.set("finish", "none")
        assert.equals(1, #lights(t.media.plate))
    end)

    it("puts nothing on a line or an icon, on a range that is off, or for a look of our page", function()
        for _, settings in ipairs({ { executeStyle = "line" }, { executeStyle = "icon" }, { execute = "off" } }) do
            settings.media = { execute = TEAL }
            local t = plateBoot(settings)
            assert.equals(0, #lights({ exec = { lights = t.media.plate.exec.lights or {} } }))
            assert.equals(nil, t.ns.finishError)
        end
        local t = plateBoot(nil, nil, { finish = "tube" })
        assert.equals(0, #lights(t.media.plate))
        assert.equals(0, t.hooked("LayoutExecute"))
    end)

    it("goes after an error, which is reported, and is not offered without DaylightUI's part", function()
        local t = plateBoot({ media = { execute = TEAL } })
        local seen, lit = catch(t), lights(t.media.plate)
        t.media.plate.exec.band = nil
        t.ns.Set("finishStrength", 0.5)
        t.session:flush()
        assert.equals(1, #seen)
        assert.truthy(t.ns.finishError)
        assert.equals(false, lit[1]:IsShown())
        assert.equals(0, t.hooked("LayoutExecute"))
        t = plateBoot()
        t.media.Plate.UpdateExecute = nil
        assert.equals(0, versions(t.media.open(t.media.fill("media.execute", "Nameplates"))))
    end)
end)
