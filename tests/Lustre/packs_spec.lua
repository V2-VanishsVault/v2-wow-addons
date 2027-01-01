-- Packs.lua: how a pack stands, when it loads, what is taken from it, and the circles that come with it.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Postcards = dofile("tests/stubs/postcards.lua")
local Portraits = dofile("tests/stubs/portraits.lua")
local FOLDER = "Interface\\AddOns\\LustreCircles\\Textures\\"
local GUID = "Player-1-000A"

-- A design as a pack has it: Astral's data under another id.
local function design(id, class, tree)
    local ns = {}
    assert(loadfile("addons/Lustre/CircleDesigns.lua"))("Lustre", ns)
    local out = ns.CircleDesigns[1]
    out.id, out.label, out.class, out.tree = id, id, class or "MAGE", tree or 3
    return out
end

-- opts: circles = saved settings; meta = false: not installed; api = of the .toc; list = the pack's table;
-- loadError, refuse = the game gives no tables; global = the list is found as the global; combat.
local function boot(opts)
    opts = opts or {}
    local session = Harness.new()
    local env, world = session.env, session.world
    local seen = {}
    env.geterrorhandler = function()
        return function(message)
            seen[#seen + 1] = message
        end
    end
    env.UnitGUID = function()
        return GUID
    end
    local dui = Daylight.install(session, { saved = { Lustre = { circles = opts.circles or {} } } })
    local places = Portraits.install(session, dui)
    local list = opts.list or { api = 1, kind = "circles", folder = FOLDER, designs = { design("glacier") } }
    if opts.meta ~= false then
        world.installed.LustreCircles = {
            Title = "Lustre Circles",
            AllowAddOnTableAccess = "1",
            ["X-Lustre-Pack-Api"] = opts.api or "1",
            loadError = opts.loadError,
            onLoad = function()
                if opts.global then
                    env.LustreCirclesPack = list
                end
                return not opts.global and list or {}
            end,
        }
        -- The real call answers for an AddOn that is not loaded too.
        local metadata = env.C_AddOns.GetAddOnMetadata
        env.C_AddOns.GetAddOnMetadata = function(name, field)
            local meta = world.installed[name]
            if meta then
                return meta[field]
            end
            return metadata(name, field)
        end
    end
    world.refuseTables = opts.refuse
    if opts.off then
        world.disabledAddOns.LustreCircles = { [GUID] = true }
    end
    local ns = session:load("Lustre")
    if opts.combat then
        session:setCombat(true)
    end
    dui.fake.login()
    local function loads()
        local count = 0
        for _, call in ipairs(world.addonCalls) do
            count = count + (call[1] == "LoadAddOn" and 1 or 0)
        end
        return count
    end
    return { ns = ns, dui = dui, session = session, world = world, places = places, seen = seen, loads = loads }
end

local GLACIER = { Mage = { design = "glacier" } }

describe("Packs: how it stands", function()
    it("tells what the AddOn list says, and loads nothing for it", function()
        assert.equals("missing", boot({ meta = false }).ns.Packs.State("circles"))
        assert.equals("off", boot({ off = true }).ns.Packs.State("circles"))
        assert.equals("newer", boot({ api = "2" }).ns.Packs.State("circles"))
        assert.equals("older", boot({ api = "0" }).ns.Packs.State("circles"))
        local it = boot()
        assert.equals("ready", it.ns.Packs.State("circles"))
        assert.equals(0, it.loads())
        assert.equals(0, #it.seen)
    end)

    it("names what is in it, none of it in Lustre", function()
        local ns = boot().ns
        local ids = {}
        for _, one in ipairs(ns.CircleDesigns) do
            ids[one.id] = true
        end
        for _, one in ipairs(ns.Packs.About("circles").designs) do
            assert.is_nil(ids[one.id], one.id)
            ids[one.id] = true
        end
        assert.equals(17, #ns.Packs.About("circles").designs)
        assert.equals("Fang and Claw", ns.Packs.Known("circles", "fangandclaw").label)
        assert.is_nil(ns.Packs.Known("circles", "astral"))
    end)
end)

describe("Packs: loading", function()
    it("loads at login only for a circle that is picked and not in Lustre", function()
        assert.equals(0, boot({ circles = { Mage = { design = "astral" } } }).loads())
        assert.equals(0, boot({ circles = { target = true } }).loads())
        assert.equals(0, boot({ circles = GLACIER, meta = false }).loads())
        assert.equals(0, boot({ circles = GLACIER, off = true }).loads())
        local it = boot({ circles = GLACIER })
        assert.equals(1, it.loads())
        assert.equals("loaded", it.ns.Packs.State("circles"))
        assert.equals(0, #it.seen)
        local r = it.ns.Circles.rings[it.places.frame("unit", "player")]
        assert.equals("glacier", r.set.design.id)
        assert.equals(FOLDER .. "glacier-star.png", r.set.layers[3].mask:GetTexture())
        assert.equals(FOLDER .. "glacier-wedge.png", r.set.wedge:GetTexture())
        it.dui.fake.playerSets("Lustre", "circles.width", "narrow")
        assert.equals(FOLDER .. "glacier-narrow-star.png", r.set.layers[3].mask:GetTexture())
        assert.equals(FOLDER .. "glacier-wedge.png", r.set.wedge:GetTexture())
        assert.is_nil(it.ns.circlesError)
        assert.is_nil(it.ns.Circles.Missing("MAGE"))
    end)

    it("loads for the pick of another class once other players have circles", function()
        local circles = { Mage = { design = "astral" }, Warlock = { design = "cinderfall" } }
        local it = boot({ circles = circles })
        assert.equals(0, it.loads())
        it.dui.fake.playerSets("Lustre", "circles.target", true)
        assert.equals(1, it.loads())
    end)

    it("waits for the end of a fight", function()
        local it = boot({ circles = GLACIER, combat = true })
        assert.equals(0, it.loads())
        local r = it.ns.Circles.rings[it.places.frame("unit", "player")]
        assert.equals("astral", r.set.design.id)
        it.session:setCombat(false)
        it.session:flush()
        assert.equals(1, it.loads())
        assert.equals("glacier", r.set.design.id)
    end)

    it("takes the global when the game does not hand out the table", function()
        for _, refuse in ipairs({ true, false }) do
            local it = boot({ circles = GLACIER, refuse = refuse, global = true })
            assert.equals("loaded", it.ns.Packs.State("circles"))
            assert.equals("glacier", it.ns.Circles.OwnStyle("MAGE").id)
        end
    end)

    it("keeps the pick and shows the class's first when the pack does not load, and tries again when asked", function()
        local it = boot({ circles = GLACIER, loadError = "CORRUPT" })
        local Packs = it.ns.Packs
        assert.equals("error", (Packs.State("circles")))
        assert.equals("astral", it.ns.Circles.OwnStyle("MAGE").id)
        assert.equals("glacier", it.ns.Circles.Picked("MAGE"))
        it.dui.fake.playerSets("Lustre", "circles.bright", 0.5)
        assert.equals(1, it.loads()) -- not again by itself
        it.world.installed.LustreCircles.loadError = nil
        assert.is_true(Packs.Retry("circles"))
        assert.equals("glacier", it.ns.Circles.OwnStyle("MAGE").id)
    end)

    it("switches it on for this character and loads it, not in a fight", function()
        local it = boot({ off = true })
        it.session:setCombat(true)
        assert.is_false(it.ns.Packs.SwitchOn("circles"))
        assert.equals(0, #it.world.addonCalls)
        it.session:setCombat(false)
        assert.is_true(it.ns.Packs.SwitchOn("circles"))
        assert.equals("EnableAddOn", it.world.addonCalls[1][1])
        assert.equals(GUID, it.world.addonCalls[1][3])
    end)

    it("does not take a list of another form", function()
        for _, list in ipairs({
            { api = 2, kind = "circles", folder = FOLDER, designs = {} },
            { api = 1, kind = "fonts", folder = FOLDER, designs = {} },
            { api = 1, kind = "circles", designs = {} },
            {},
        }) do
            local it = boot({ circles = GLACIER, list = list })
            assert.equals("error", (it.ns.Packs.State("circles")))
            assert.equals("astral", it.ns.Circles.OwnStyle("MAGE").id)
        end
    end)
end)

describe("Packs: the postcards", function()
    local function cards(more, saved)
        local session = Harness.new()
        local env, seen, said = session.env, {}, {}
        env.geterrorhandler = function()
            return function(message)
                seen[#seen + 1] = message
            end
        end
        env.UnitGUID = function()
            return GUID
        end
        local dui = Daylight.install(session, { saved = { Lustre = saved or {} } })
        Postcards.install(session, more)
        local ns = session:load("Lustre")
        ns.Say = function(text)
            said[#said + 1] = text
        end
        dui.fake.login()
        return ns, session, seen, said
    end

    it("do not load at login, and load beside the circles", function()
        local ns, _, seen = cards()
        assert.equals("ready", ns.Packs.State("postcards"))
        assert.equals("missing", ns.Packs.State("circles"))
        assert.is_true(ns.Packs.Load("postcards"))
        assert.equals("loaded", ns.Packs.State("postcards"))
        assert.equals("missing", ns.Packs.State("circles"))
        assert.same({}, seen)
    end)

    it("leave out a place that Lustre does not know, say so, and take the rest", function()
        local ns, _, seen = cards({
            onLoad = function()
                return {
                    api = 1,
                    kind = "postcards",
                    folder = "Pack\\",
                    designs = { { id = "nowhere" }, "stormwind", { id = 4 }, { id = "ironforge" } },
                }
            end,
        })
        assert.is_true(ns.Packs.Load("postcards"))
        assert.equals(3, #seen)
        assert.equals("Pack\\ironforge.blp", ns.FlightPlaces.Art(ns.FlightPlaces.Find("ironforge")))
        assert.is_nil(ns.FlightPlaces.Art(ns.FlightPlaces.Find("stormwind")))
    end)

    it("name themselves when a fight is in the way", function()
        local ns, session, _, said = cards()
        session.world.disabledAddOns.LustrePostcards = { [GUID] = true }
        session:setCombat(true)
        assert.is_false(ns.Packs.SwitchOn("postcards"))
        assert.same({ "Lustre Postcards can be switched on after the fight." }, said)
        session:setCombat(false)
        assert.is_true(ns.Packs.SwitchOn("postcards"))
    end)
end)

describe("Packs: what is taken", function()
    it("accepts every circle of ours, so its rules are those of the drawing", function()
        local ns = boot().ns
        for _, one in ipairs(ns.CircleDesigns) do
            local id, tree = one.id, one.tree
            one.id, one.tree = string.gsub(id, "%-", ""), tree or 1
            assert.is_nil(ns.Packs.CircleProblem(one), id)
            one.id, one.tree = id, tree
        end
    end)

    it("leaves out what is wrong, says so, and takes the rest", function()
        local bad = {
            class = function(d)
                d.class = "MONK"
            end,
            tree = function(d)
                d.tree = 4
            end,
            ["number of layers"] = function(d)
                for i = 1, 9 do
                    d.layers[i] = d.layers[1]
                end
            end,
            ["turn of layer 2"] = function(d)
                d.layers[2][2] = "nowhere"
            end,
            ["color of layer 1"] = function(d)
                d.layers[1][3] = "pink"
            end,
            ["pictures of layer 1"] = function(d)
                d.layers[1][1] = { "one" }
            end,
            gradient = function(d)
                d.gradient = { name = "x", stops = { { 1, 1 } } }
            end,
            shimmer = function(d)
                d.shimmer = { { 12, "hot", 0.4 } }
            end,
            places = function(d)
                d.places = { { "nowhere", 0, 1 } }
            end,
            spark = function(d)
                d.spark = nil
            end,
        }
        local list = { api = 1, kind = "circles", folder = FOLDER, designs = { "no table" } }
        local count = 1
        for word, spoil in pairs(bad) do
            local one = design("bad" .. count)
            spoil(one)
            assert.equals(word, boot().ns.Packs.CircleProblem(one))
            list.designs[#list.designs + 1] = one
            count = count + 1
        end
        list.designs[#list.designs + 1] = design("glacier")
        list.designs[#list.designs + 1] = design("glacier")
        list.designs[#list.designs + 1] = design("astral") -- Lustre has it
        local it = boot({ circles = GLACIER, list = list })
        assert.equals("loaded", it.ns.Packs.State("circles"))
        assert.equals(count + 2, #it.seen)
        assert.equals(13, #it.ns.Circles.STYLES)
        assert.equals("glacier", it.ns.Circles.STYLES[13].id)
        assert.is_nil(it.ns.circlesError)
    end)
end)
