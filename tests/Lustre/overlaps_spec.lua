-- Where another AddOn does the work of a part of Lustre (Welcome/Overlaps.lua, ADR-0198): when each row is due, what an
-- answer changes in the other AddOn's settings, and that the old values come back. Then one way through Lustre's own
-- part of the shared window. What DaylightFishing and DaylightAurora really save is judged in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Checks = dofile("tests/lib/welcome_checks.lua")

-- opts: saved = Lustre's settings; loaded = folders that run; scopes = scope -> settings; held = settings of QoL that
-- another AddOn holds; before = fn(game), before Lustre loads; db = LustreWelcomeDB.
local function boot(opts)
    opts = opts or {}
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local game =
        { session = session, env = session.env, events = Checks.events(session), keys = Checks.secure(session) }
    local dui = Daylight.install(session, { saved = { Lustre = opts.saved } })
    game.fake, game.held = dui.fake, opts.held or {}
    dui.fake.addScope("QoL", opts.qol or { fishScene = true, levelUp = true, zoneTitle = true })
    for scope, db in pairs(opts.scopes or {}) do
        dui.fake.addScope(scope, db)
        for key in pairs(db) do
            dui.fake.addRow(scope, { path = key, type = "toggle" }) -- DaylightUI changes only what has a row
        end
    end
    for _, folder in ipairs(opts.loaded or {}) do
        session.world.loaded[folder] = true
        session.world.installed[folder] = session.world.installed[folder] or {}
    end
    session.world.saved.LustreWelcomeDB = opts.db or Checks.seen()
    if opts.before then
        opts.before(game)
    end
    game.ns = session:load("Lustre")
    dui.fake.login()
    -- The parts of DaylightUI that these look at have specs of their own.
    local scene = { Cast = function() end, Craft = function() end, Wake = function() end }
    scene.Scene = scene
    game.ns.Internal = function()
        return scene
    end
    game.ns.Banners.Works = function()
        return true
    end
    game.ns.Banners.HeldBy = function(id)
        return game.held[id]
    end
    game.ns.Tooltips.Status = function()
        return game.status or "rich"
    end
    game.events.loaded("Lustre")
    game.lib = session.env.LibStub("V2Welcome-1.0")
    game.view = Checks.view(session, game.lib)
    function game.db(scope)
        return dui.fake.modules[scope].db
    end
    function game.row(id)
        for _, row in ipairs(game.ns.Overlaps.ROWS) do
            if row.id == id then
                return row
            end
        end
    end
    return game
end

local FISH = "fishing:DaylightFishing"
local LEVEL, ZONE, TIPS = "level:DaylightAurora", "zone:DaylightAurora", "tooltips:DaylightAurora"

local function fishing(saved, db)
    return boot({
        saved = { scenes = saved or { look = "photo", strength = 0.8 } },
        loaded = { "DaylightFishing" },
        scopes = { DaylightFishing = db or { hideWater = true } },
    })
end

describe("the fishing scene", function()
    it("is due while Daylight Fishing hides the water and ours would show", function()
        assert.is_true(fishing().row(FISH).Due())
        assert.is_false(fishing(nil, { hideWater = false }).row(FISH).Due())
        assert.is_false(fishing(nil, {}).row(FISH).Due()) -- a name that is not there is no reason
        assert.is_false(fishing({ look = "daylight" }).row(FISH).Due())
        assert.is_false(boot({ saved = { scenes = { look = "photo" } } }).row(FISH).Due())
    end)

    it("is not due when the player switched the scene of DaylightUI off, and is when another AddOn holds it", function()
        local game = fishing()
        game.db("QoL").fishScene = false
        assert.is_false(game.row(FISH).Due())
        game.ns.API.SettingInfo = function()
            return { heldBy = "DaylightFishing" }
        end
        assert.is_true(game.row(FISH).Due())
    end)

    it("is no reason to ask while the player never touched our scenes", function()
        local game = fishing({})
        assert.is_false(game.row(FISH).Ask())
        game.fake.playerSets("Lustre", "scenes.strength", 0.5)
        assert.is_true(game.row(FISH).Ask())
    end)

    it("ours shows the water again, and the old value comes back with theirs", function()
        local game = fishing()
        local ok, was = game.row(FISH).ours.Use()
        assert.is_true(ok)
        assert.are.same({ hideWater = true }, was)
        assert.is_false(game.db("DaylightFishing").hideWater)
        assert.is_false(game.row(FISH).Due())
        assert.is_true((game.row(FISH).ours.Back(was)))
        assert.is_true(game.db("DaylightFishing").hideWater)
    end)

    it("says what to do by hand when DaylightUI does not take the change", function()
        local game = fishing()
        game.ns.me.SetSetting = function()
            return false, "combat"
        end
        local ok, why = game.row(FISH).ours.Use()
        assert.is_false(ok)
        assert.equals("This could not be changed (combat). Turn it off in the settings of Daylight Fishing.", why)
    end)
end)

describe("the banners", function()
    local function aurora(db, held, scope)
        return boot({
            saved = { banners = { level = { style = "royal" }, zone = { style = "royal" } } },
            loaded = { "DaylightAurora" },
            scopes = { [scope or "DaylightAurora"] = db },
            held = held,
        })
    end

    it("for a new level: due while Aurora shows its own and holds DaylightUI's", function()
        local db = { presenceLevelUp = true }
        assert.is_true(aurora(db, { level = "DaylightAurora" }).row(LEVEL).Due())
        assert.is_false(aurora(db).row(LEVEL).Due())
        assert.is_false(aurora({ presenceLevelUp = false }, { level = "x" }).row(LEVEL).Due())
        local game = aurora(db, { level = "x" })
        game.fake.playerSets("Lustre", "banners.level.style", "daylight")
        assert.is_false(game.row(LEVEL).Due())
    end)

    it("finds Aurora's settings under the name of its part too", function()
        local game = aurora({ presenceLevelUp = true }, { level = "x" }, "Presence")
        assert.is_true(game.row(LEVEL).Due())
        assert.is_true((game.row(LEVEL).ours.Use()))
        assert.is_false(game.db("Presence").presenceLevelUp)
    end)

    it("for a new zone: with one of Aurora's two on, both would show", function()
        local one = { presenceZoneChange = true, presenceSubzoneChange = false }
        local game = aurora(one)
        assert.is_true(game.row(ZONE).Due())
        game.db("QoL").zoneTitle = false
        assert.is_false(game.row(ZONE).Due())
        local both = aurora({ presenceZoneChange = true, presenceSubzoneChange = true }, { zone = "x" })
        assert.is_true(both.row(ZONE).Due())
    end)

    it("turn off only what was on, and bring back only that", function()
        local game = aurora({ presenceZoneChange = true, presenceSubzoneChange = false })
        local _, was = game.row(ZONE).ours.Use()
        assert.are.same({ presenceZoneChange = true }, was)
        game.row(ZONE).ours.Back(was)
        assert.is_true(game.db("DaylightAurora").presenceZoneChange)
        assert.is_false(game.db("DaylightAurora").presenceSubzoneChange)
    end)

    it("change nothing when one of the two cannot be changed", function()
        local game = aurora({ presenceZoneChange = true, presenceSubzoneChange = true }, { zone = "x" })
        local set = game.ns.me.SetSetting
        game.ns.me.SetSetting = function(scope, key, value)
            if key == "presenceSubzoneChange" then
                return false, "refused"
            end
            return set(scope, key, value)
        end
        assert.is_false((game.row(ZONE).ours.Use()))
        assert.is_true(game.db("DaylightAurora").presenceZoneChange)
    end)
end)

describe("the tooltips", function()
    local function aurora(before)
        local game = boot({
            saved = { tooltips = { on = true } },
            loaded = { "DaylightAurora" },
            scopes = { DaylightAurora = { tooltipEnabled = true } },
            before = before,
        })
        game.status = "aurora"
        return game
    end

    it("are due while Aurora draws them and our pictures are on. The change needs a reload", function()
        local game = aurora()
        assert.is_true(game.row(TIPS).Due())
        assert.is_true(game.row(TIPS).ours.reload)
        game.fake.playerSets("Lustre", "tooltips.on", false)
        assert.is_false(game.row(TIPS).Due())
    end)

    it("do not reload while DaylightUI's tooltips are off in the AddOn list, and say so", function()
        local game = aurora(function(game)
            game.session.world.installed.DaylightUI_Tooltip = {}
            game.env.C_AddOns.GetAddOnEnableState = function()
                return 0
            end
        end)
        local ok, why = game.row(TIPS).ours.Use()
        assert.is_false(ok)
        assert.is_not_nil(string.find(why, "Turn on DaylightUI_Tooltip in the AddOn list", 1, true))
        game.env.C_AddOns.GetAddOnEnableState = function()
            return 2
        end
        local _, was = game.row(TIPS).ours.Use()
        assert.are.same({ tooltipEnabled = true }, was) -- the value from before the first click
    end)
end)

describe("Lustre in the shared window", function()
    it("asks about what is due, and saves the answer beside Lustre's settings", function()
        local game = fishing()
        game.events.enter()
        assert.equals("Overlaps with other AddOns", game.view.title())
        assert.equals("Fishing scene", game.view.rows()[1].feature)
        game.view.rows()[1].pick("ours")
        game.view.press("Change 1")
        assert.is_false(game.db("DaylightFishing").hideWater)
        local answer = game.ns.Get("overlaps")[FISH]
        assert.equals("ours", answer.side)
        assert.are.same({ hideWater = true }, answer.was)
        assert.are.same({}, game.session:errors())
    end)

    it("says nothing at a login about a scene that the player never touched", function()
        local game = fishing({})
        game.events.enter()
        assert.is_false(game.view.up())
        assert.equals(0, #game.session:chat())
    end)

    it("asks when the player turns the part on later", function()
        local game = boot({
            saved = { scenes = { look = "daylight" } },
            loaded = { "DaylightFishing" },
            scopes = { DaylightFishing = { hideWater = true } },
        })
        game.events.enter()
        assert.is_false(game.view.up())
        game.fake.playerSets("Lustre", "scenes.strength", 0.8)
        game.fake.playerSets("Lustre", "scenes.look", "photo")
        game.session:flush()
        game.events.seconds(8)
        assert.is_true(game.view.up())
        assert.equals("ours", game.view.rows()[1].picked)
    end)

    it("forgets an answer about an AddOn that is not installed any more", function()
        local game = boot({ saved = { overlaps = { [FISH] = { side = "theirs" } } } })
        game.events.enter()
        assert.is_nil(game.ns.Get("overlaps")[FISH])
    end)

    it("has a tour through its pages, and says why a feature cannot run", function()
        local game = boot({ db = {} })
        game.session.world.saved.LustreWelcomeDB = nil
        game.lib.Open("Lustre", "tour")
        assert.equals("Lustre, a tour", game.view.card().name)
        assert.equals("1 of 8", game.view.card().place)
        local stops = game.ns.WelcomeWords.stops
        local opened = {}
        local titles = Checks.walk(game.view, function()
            opened[#opened + 1] = game.fake.opened.page
        end)
        assert.equals(#stops, #titles)
        for i, stop in ipairs(stops) do
            assert.equals(stop.title, titles[i])
            assert.equals(stop.page, opened[i])
        end
        game.status = "pretty"
        assert.is_not_nil(string.find(game.lib.offers.Lustre.Why({ id = "tooltips" }), "PrettyTooltip", 1, true))
        game.status = "aurora"
        assert.is_nil(game.lib.offers.Lustre.Why({ id = "tooltips" }))
        assert.are.same({}, game.session:errors())
    end)

    it("ends its tour when the options are closed, and waits while frames are moved", function()
        local game = boot({ db = {} })
        game.events.enter()
        game.lib.Open("Lustre", "tour")
        -- The click on Unlock puts the options away, and Lock brings them back.
        game.fake.unlocked, game.fake.optionsShown = true, false
        game.events.seconds(1)
        assert.is_nil(game.view.card())
        -- The player can open them with the frames still unlocked.
        game.fake.optionsShown = true
        game.events.seconds(1)
        assert.equals("1 of 8", game.view.card().place)
        game.fake.unlocked = false
        game.fake.optionsShown = false
        game.events.seconds(1)
        game.fake.optionsShown = true
        game.events.seconds(1)
        assert.is_nil(game.view.card())
    end)

    it("/dui lustre tour starts it, and welcome does the same", function()
        for _, word in ipairs({ "tour", "welcome" }) do
            local game = boot()
            game.events.enter()
            game.fake.commands.lustre(word)
            assert.equals("1 of 8", game.view.card().place)
        end
    end)
end)
