-- Lustre's summoning circles (Circles.lua): what is built, colored, moved and stopped. How it looks can
-- only be judged in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Portraits = dofile("tests/stubs/portraits.lua")

local FIVE = "gradient:synthwave-neon-circuit"
local RETRO = "gradient:synthwave-retro-blast"
local PATH = "Interface\\AddOns\\Lustre\\Textures\\circles\\"

-- A mage with Astral on the own portrait, unless settings say otherwise: their keys are those under "circles.",
-- Mage = false for a player who never picked anything.
local function start(settings, prepare)
    local session = Harness.new()
    local saved = { Mage = { design = "astral" } }
    for key, value in pairs(settings or {}) do
        saved[key] = value or nil
    end
    if settings and settings.Mage == false then
        saved.Mage = nil
    end
    local dui = Daylight.install(session, { saved = { Lustre = { circles = saved } } })
    local world = Portraits.install(session, dui)
    if prepare then
        prepare(world, session)
    end
    local ns = session:load("Lustre")
    dui.fake.login()
    return ns, world, dui, session
end

local function mage(gradient, design)
    return { design = design or "astral", gradient = gradient }
end

local function set(dui, key, value)
    dui.fake.playerSets("Lustre", "circles." .. key, value)
end

local function alive(list)
    local count = 0
    for _, handle in ipairs(list) do
        count = count + (handle.dead and 0 or 1)
    end
    return count
end

local function shownSlices(part)
    local out = {}
    for _, slice in ipairs(part.slices) do
        if slice:IsShown() then
            out[#out + 1] = slice
        end
    end
    return out
end

local function near(a, b)
    return math.abs(a - b) < 1e-6
end

-- Every design we ship, each on the portrait of a player of its class: for _, design, ring, world, frame, ns, dui.
local function everyDesign(settings, width)
    local i = 0
    return function()
        i = i + 1
        local all = { Mage = false }
        for key, value in pairs(settings or {}) do
            all[key] = value
        end
        -- The list is only known once the addon is loaded, so the design is picked after that.
        local ns, world, dui = start(all, function(new)
            new.class = nil
        end)
        local design = ns.Circles.STYLES[i]
        if not design then
            return nil
        end
        world.class = design.class
        ns.Circles.Pick(design.class, design.id)
        local frame = world.frame("unit", "player", { width = width or 120 })
        local r = ns.Circles.rings[frame]
        assert.equals(design, r.set.design)
        assert.is_nil(ns.circlesError)
        return i, design, r, world, frame, ns, dui
    end
end

describe("Circles: colors", function()
    it("draws a slice for each pair of stops, for 2 to 5 stops", function()
        local ns, world, dui = start({ Mage = mage(nil, "summoner") })
        local r = ns.Circles.rings[world.frame("unit", "player")]
        for count = 2, 5 do
            local stops = {}
            for i = 1, count do
                stops[i] = { i / 5, 1 - i / 5, 0.5 }
            end
            ns.Circles.GRADIENTS[1] = { key = "test", name = "Test", stops = stops }
            set(dui, "Mage.gradient", "circle:test")
            set(dui, "bright", count / 10) -- the same word twice, so another setting draws again
            for _, list in ipairs({ r.set.layers, r.set.shimmer }) do
                for _, part in ipairs(list) do
                    assert.equals(count - 1, #shownSlices(part))
                end
            end
        end
        assert.is_nil(ns.circlesError)
    end)

    it("puts the first color on top", function()
        local ns, world = start({ Mage = mage(FIVE) })
        local r = ns.Circles.rings[world.frame("unit", "player")]
        local stops = ns.Tints.Stops(FIVE)
        local high = shownSlices(r.set.layers[1])[1]._gradient[3] -- a glow layer shows the stops as they are
        for k = 1, 3 do
            assert.is_true(near(stops[1][k], high[k]))
        end
    end)

    it("joins the slices in place and in color, from edge to edge", function()
        local ns, world = start({ Mage = mage(FIVE) })
        local r = ns.Circles.rings[world.frame("unit", "player")]
        for _, part in ipairs(r.set.layers) do
            local slices = shownSlices(part)
            assert.equals(4, #slices)
            local last, color = 0, nil
            for _, slice in ipairs(slices) do
                local top, bottom = slice._points[1], slice._points[2]
                assert.is_true(near(top[5], last))
                last = bottom[5]
                local way, low, high = slice._gradient[1], slice._gradient[2], slice._gradient[3]
                assert.equals("VERTICAL", way)
                if color then
                    for k = 1, 4 do
                        assert.is_true(near(color[k], high[k]))
                    end
                end
                color = low
            end
            assert.is_true(near(last, -r.size))
        end
    end)

    it("keeps every color in range for every gradient we ship", function()
        local ns = start()
        for _, list in ipairs({ ns.Circles.GRADIENTS, ns.GradientData.gradients }) do
            for _, gradient in ipairs(list) do
                for _, colors in pairs(ns.Circles.Colors(gradient)) do
                    assert.equals(#gradient.stops, #colors)
                    for _, c in ipairs(colors) do
                        for k = 1, 3 do
                            assert.is_true(c[k] >= 0 and c[k] <= 1)
                        end
                    end
                end
            end
        end
    end)

    it("changes colors without starting the motion again", function()
        local ns, world, dui = start()
        local r = ns.Circles.rings[world.frame("unit", "player")]
        local before = r.set.turns.star._plays
        set(dui, "Mage.gradient", FIVE)
        assert.equals(4, #shownSlices(r.set.layers[1]))
        set(dui, "Mage.gradient", "design")
        assert.equals(1, #shownSlices(r.set.layers[1]))
        assert.equals(before, r.set.turns.star._plays)
    end)
end)

describe("Circles: masks and motion", function()
    it("turns the masks and never the slices, with at most three masks on a texture", function()
        for _, design, r, world in everyDesign() do
            local turned = {}
            for _, group in ipairs(world.groups) do
                for _, anim in ipairs(group._animations) do
                    if anim._kind == "Rotation" then
                        turned[anim._target] = true
                        assert.equals("CENTER", anim._origin[1])
                        assert.equals("REPEAT", group._looping)
                    end
                end
            end
            for _, part in ipairs(r.set.layers) do
                assert.equals(part.spec[2] ~= nil, turned[part.mask] == true)
                assert.equals(design.veil ~= nil and part.spec.veil ~= nil, part.veil ~= nil)
                assert.is_true(part.veil == nil or turned[part.veil])
                assert.is_true(#part.slices > 0)
                for _, slice in ipairs(part.slices) do
                    assert.equals(part.veil and 2 or 1, slice:GetNumMaskTextures())
                    assert.is_nil(turned[slice])
                end
            end
            for _, part in ipairs(r.set.shimmer) do
                for _, slice in ipairs(part.slices) do
                    assert.equals(part.of.veil and 3 or 2, slice:GetNumMaskTextures()) -- three is the most
                end
            end
        end
    end)

    it("runs only while shown, and stops everything when hidden", function()
        local ns, world = start()
        local frame = world.frame("unit", "player")
        assert.equals(5, (world.playing())) -- three turns, the wedge, the breath
        assert.equals(4, #ns.Circles.booked)
        frame:Hide()
        local loops, sparks = world.playing()
        assert.equals(0, loops + sparks)
        assert.equals(4, #ns.Circles.pool)
        assert.equals(0, #ns.Circles.booked)
        world.advance(60)
        loops, sparks = world.playing()
        assert.equals(0, loops + sparks)
        frame:Show()
        assert.equals(5, (world.playing()))
        assert.equals(4, #ns.Circles.booked)
        assert.equals(0, #ns.Circles.pool)
    end)

    it("stays, still and in full color, while DaylightUI's motion is off", function()
        local ns, world, dui = start({ Mage = mage(FIVE) })
        local r = ns.Circles.rings[world.frame("unit", "player")]
        world.motion = false
        dui.fake.fire("SettingChanged", "general", "motion", false)
        local loops, sparks = world.playing()
        assert.equals(0, loops + sparks)
        assert.is_true(r.root:IsShown())
        assert.is_false(r.set.shine:IsShown())
        assert.equals(4, #shownSlices(r.set.layers[3]))
        world.motion = true
        dui.fake.fire("SettingChanged", "general", "motion", true)
        assert.equals(5, (world.playing()))
    end)

    it("uses no OnUpdate", function()
        local file = assert(io.open("addons/Lustre/Circles.lua"))
        local text = file:read("*a")
        file:close()
        assert.is_nil(string.find(text, '"OnUpdate"', 1, true))
    end)
end)

describe("Circles: sparks", function()
    it("reuses its sparks, and never starts three flares in a second", function()
        local ns, world, dui = start({ sparks = "more", target = true })
        world.frame("unit", "player")
        world.frame("unit", "target")
        assert.equals(16, #ns.Circles.booked)
        local made = #world.groups
        local starts, lit = {}, 0
        for _ = 1, 3000 do
            world.advance(0.1)
            for _, spark in ipairs(ns.Circles.booked) do
                starts[string.format("%.3f", spark.at)] = spark.at
                lit = lit + (spark.frame:IsShown() and 1 or 0)
            end
        end
        assert.is_true(lit / 3000 > 1, "more than one spark shines at most moments: " .. lit / 3000)
        assert.equals(made, #world.groups)
        local list = {}
        for _, when in pairs(starts) do
            list[#list + 1] = when
        end
        table.sort(list)
        assert.is_true(#list > 300)
        for i = 3, #list do
            assert.is_true(list[i] - list[i - 2] >= 1)
        end
        set(dui, "sparks", "none")
        assert.equals(0, #ns.Circles.booked)
        assert.equals(16, #ns.Circles.pool)
        set(dui, "Mage.design", "moonscript")
        set(dui, "sparks", "few")
        assert.equals(8, #ns.Circles.booked)
        assert.equals(8, #ns.Circles.pool)
    end)

    -- Goes on until a spark has just been lit: the spark.
    local function lit(ns, world)
        for _ = 1, 400 do
            world.advance(0.05)
            for _, spark in ipairs(ns.Circles.booked) do
                if spark.frame:IsShown() then
                    return spark
                end
            end
        end
        error("no spark in 20 seconds")
    end

    it("lights a spark in full by itself, so that it is seen even where no animation runs", function()
        local ns, world = start({ sparks = "few" })
        local r = ns.Circles.rings[world.frame("unit", "player")]
        local spark = lit(ns, world)
        assert.is_true(world.now - 1000 < 1.6, "the first one comes soon")
        assert.equals(1, spark.frame:GetAlpha())
        assert.is_true(spark.group._playing)
        assert.is_true(spark.group._toFinal ~= false)
        assert.equals(r.root, spark.frame:GetParent())
        assert.equals(r.level + 1, spark.frame:GetFrameLevel()) -- over every layer of the circle
        assert.is_true(spark.frame:GetWidth() >= 14)
        for _, part in ipairs(spark.parts) do
            assert.equals(PATH .. "astral-spark.png", part.texture:GetTexture())
            assert.equals("ADD", part.texture:GetBlendMode())
        end
        world.advance(1.25)
        assert.is_false(spark.frame:IsShown())
        assert.is_nil(ns.circlesError)
    end)

    it("reports a spark picture that does not load", function()
        local ns, world, _, session = start()
        local told = {}
        ns.Report = function(message)
            told[#told + 1] = message
        end
        local create = session.env.CreateFrame
        session.env.CreateFrame = function(...)
            local frame = create(...)
            local make = frame.CreateTexture
            frame.CreateTexture = function(self, ...)
                local texture = make(self, ...)
                local load = texture.SetTexture
                texture.SetTexture = function(this, file)
                    load(this, file)
                    return not string.find(file, "spark", 1, true)
                end
                return texture
            end
            return frame
        end
        world.frame("unit", "player")
        assert.truthy(string.find(told[1], "astral-spark", 1, true))
    end)

    it("puts a spark on its glyph and gives it the color at its height", function()
        local ns, world = start({ Mage = mage(FIVE) })
        local r = ns.Circles.rings[world.frame("unit", "player")]
        for _ = 1, 5 do
            local spark = lit(ns, world)
            local point = spark.frame._points[1]
            local x, y = point[4] / r.R, point[5] / r.R
            local place = ns.Circles.STYLES[1].places[spark.place]
            assert.is_true(math.abs(math.sqrt(x * x + y * y) - place[3]) < 1e-6)
            local color = ns.Circles.At(r.colors.glow, 0.5 - y / 4.5)
            local got = spark.parts[1].texture._vertex
            for k = 1, 3 do
                assert.is_true(near(color[k], got[k]))
            end
            world.advance(1.3)
        end
    end)

    it("does not begin again when the portrait's width comes back a hair other", function()
        local ns, world = start()
        local frame = world.frame("unit", "player")
        local r = ns.Circles.rings[frame]
        local plays = r.set.turns.star._plays
        local spark = ns.Circles.booked[1]
        local at = spark.at
        frame.portrait:SetSize(72.0001, 72)
        world.paint(frame)
        assert.equals(plays, r.set.turns.star._plays)
        assert.equals(at, spark.at)
    end)

    it("leaves the player's sparks their room beside a full raid", function()
        local ns, world = start({ sparks = "more", raid = true })
        local mine = ns.Circles.rings[world.frame("unit", "player")]
        for i = 1, 40 do
            world.frame("raid", "raid" .. i)
        end
        for _, spark in ipairs(mine.sparks) do
            assert.is_true(spark.at - world.now < 12)
        end
    end)
end)

describe("Circles: direction and width", function()
    it("turns everything the other way together, and the sparks with it", function()
        for _, design, r, world, _, _, dui in everyDesign({ sparks = "more" }) do
            local before = {}
            local function each(fn)
                for _, group in ipairs(world.groups) do
                    for _, anim in ipairs(group._animations) do
                        if anim._kind == "Rotation" then
                            fn(anim)
                        end
                    end
                end
            end
            each(function(anim)
                before[anim] = anim._degrees
            end)
            assert.truthy(next(before))
            set(dui, "reverse", true)
            each(function(anim)
                assert.equals(-before[anim], anim._degrees, design.id)
            end)
            assert.equals(-1, r.way)
            local turning = 0
            for _, group in pairs(r.set.turns) do
                turning = turning + (group._playing and 1 or 0)
            end
            assert.is_true(turning > 0)
            set(dui, "reverse", false)
            each(function(anim)
                assert.equals(before[anim], anim._degrees)
            end)
        end
    end)

    it("moves a spark the way its glyph goes", function()
        for _, reverse in ipairs({ false, true }) do
            local ns, world = start({ reverse = reverse, speed = 3 })
            local r = ns.Circles.rings[world.frame("unit", "player")]
            for _ = 1, 200 do
                world.advance(0.05)
                for _, spark in ipairs(ns.Circles.booked) do
                    if spark.frame:IsShown() then
                        local place = r.set.design.places[spark.place]
                        local point, off = spark.frame._points[1], spark.move._offset
                        local cross = point[5] * off[1] - point[4] * off[2] -- above 0 = clockwise
                        local clockwise = (r.set.design.turn[place[1]] > 0) == not reverse
                        assert.equals(clockwise, cross > 0)
                    end
                end
            end
        end
    end)

    it("keeps the hole and brings the outer edge closer when narrow, for every design", function()
        for _, design, r, _, _, ns, dui in everyDesign() do
            local slices, root = #shownSlices(r.set.layers[1]), r.root:GetWidth()
            set(dui, "width", "narrow")
            local now = r.set.design
            assert.equals(design, now.full)
            assert.is_true(r.root:GetWidth() < 0.8 * root, design.id)
            assert.is_true(r.root:GetWidth() > 2.2 * r.R)
            assert.equals(#design.layers, #now.layers)
            assert.equals(slices, #shownSlices(r.set.layers[1]))
            assert.equals(design.turn, now.turn)
            for i, place in ipairs(now.places) do
                assert.equals(design.places[i][2], place[2])
                assert.is_true(place[3] <= design.places[i][3] and place[3] >= 1.1)
            end
            for _, part in ipairs(r.set.layers) do
                assert.truthy(string.find(part.mask:GetTexture(), PATH .. design.id .. "-narrow-", 1, true))
            end
            assert.equals(PATH .. design.id .. "-" .. design.wedge[1] .. ".png", r.set.wedge:GetTexture())
            assert.is_false(r.set.simple)
            assert.is_nil(ns.circlesError)
            set(dui, "width", "full")
            assert.equals(design, r.set.design)
            assert.equals(root, r.root:GetWidth())
        end
    end)

    it("changes cuts at the same portrait size, narrow or not", function()
        for _, width in ipairs({ 120, 48, 35, 25 }) do
            local ns, world, dui = start()
            local r = ns.Circles.rings[world.frame("unit", "player", { width = width })]
            local cut = r.cut
            set(dui, "width", "narrow")
            assert.equals(cut, r.cut)
        end
    end)
end)

describe("Circles: Follow my talents", function()
    local NAMES = { "Arcane", "Fire", "Frost" }
    -- Talents as the client's own talent window reads them. points = what is spent in each tree.
    local function talents(session, points, names)
        local env = session.env
        env.C_SpecializationInfo = {
            GetActiveSpecGroup = function()
                return 1
            end,
            GetCombatConfigIDForSpecGroup = function(group)
                return points and group == 1 and 77 or nil
            end,
        }
        env.C_Traits = {
            GetConfigInfo = function(config)
                return config == 77 and { treeIDs = { 9 } } or nil
            end,
            GetGroupDisplayInfoByTreeID = function(tree)
                local out = {}
                for i, name in ipairs(tree == 9 and (names or NAMES) or {}) do
                    out[i] = { groupID = 30 + i, displayName = name }
                end
                return out
            end,
            GetGroupCurrencyInfo = function(_, ids)
                local out = {}
                for i = #ids, 1, -1 do -- in no order the caller may count on
                    out[#out + 1] = { traitNodeGroupID = ids[i], currencyInfos = { { spent = points[i] } } }
                end
                return out
            end,
        }
    end
    local function addFrost(ns)
        local frost = {}
        for key, value in pairs(ns.Circles.STYLES[2]) do
            frost[key] = value
        end
        frost.tree, frost.label, frost.id = 3, "Frost", "frost"
        table.insert(ns.Circles.STYLES, frost)
        return frost
    end
    local function hears(session)
        return next(session.world.events.TRAIT_CONFIG_UPDATED or {}) ~= nil
    end

    it("asks nothing and hears of no talents while it is off", function()
        local ns, world, _, session = start()
        talents(session, { 0, 0, 5 })
        session.env.C_Traits.GetConfigInfo = function()
            error("asked")
        end
        world.frame("unit", "player")
        ns.Circles.OwnStyle("MAGE")
        assert.is_false((ns.Circles.Following()))
        assert.is_false(hears(session))
    end)

    it("shows the circle of the tree with the most points, for the player alone, and keeps the pick", function()
        local ns, world, dui, session = start({ target = true, Mage = { design = "moonscript" } })
        local frost = addFrost(ns)
        local points = { 0, 0, 5 }
        talents(session, points)
        local mine, other = world.frame("unit", "player"), world.frame("unit", "target")
        local r = ns.Circles.rings[mine]
        assert.equals("moonscript", r.set.design.id)
        set(dui, "followTalents", true)
        assert.equals(frost, r.set.design)
        assert.equals("moonscript", ns.Circles.rings[other].set.design.id) -- what others have is not known
        assert.equals("moonscript", ns.Circles.Picked("MAGE"))
        points[3] = 0
        session:fire("PLAYER_TALENT_UPDATE")
        session:fire("TRAIT_CONFIG_UPDATED", 77)
        assert.equals(frost, r.set.design) -- both are answered together, a frame later
        session:flush()
        assert.equals("moonscript", r.set.design.id) -- no tree leads
        points[3] = 12
        session:fire("TRAIT_CONFIG_UPDATED", 77)
        session:flush()
        assert.equals(frost, r.set.design)
        set(dui, "followTalents", false)
        assert.equals("moonscript", r.set.design.id)
        assert.is_false(hears(session))
        set(dui, "followTalents", true)
        set(dui, "Mage.design", "none")
        assert.is_false(r.root:IsShown())
        assert.is_nil(ns.circlesError)
    end)

    it("answers a change in a fight after it", function()
        local ns, world, dui, session = start()
        local frost = addFrost(ns)
        local points = { 5, 0, 0 }
        talents(session, points)
        local r = ns.Circles.rings[world.frame("unit", "player")]
        set(dui, "followTalents", true)
        session:setCombat(true)
        points[3] = 9
        session:fire("PLAYER_TALENT_UPDATE")
        session:flush()
        assert.equals("astral", r.set.design.id)
        session:setCombat(false)
        session:flush()
        assert.equals(frost, r.set.design)
    end)

    it("gives Astral violet while it stands for Arcane, unless the player picked colors", function()
        local ns, world, dui, session = start({ Mage = { design = "summoner" } })
        talents(session, { 5, 0, 0 })
        local r = ns.Circles.rings[world.frame("unit", "player")]
        set(dui, "followTalents", true)
        assert.equals("astral", r.set.design.id)
        assert.equals("Violet to pink", r.gradient.name)
        set(dui, "Mage.gradient", "design:invert")
        assert.equals("Violet to pink, inverted", r.gradient.name)
        set(dui, "Mage.gradient", "circle:lime")
        assert.equals("Lime to azure", r.gradient.name)
        set(dui, "Mage.gradient", "design")
        set(dui, "followTalents", false)
        set(dui, "Mage.design", "astral")
        assert.equals("Ice blue", r.gradient.name)
    end)

    it("names the tree's circle when it is not there, and shows the pick", function()
        local ns, world, dui, session = start({ Mage = { design = "summoner" } })
        talents(session, { 0, 5, 0 })
        local r = ns.Circles.rings[world.frame("unit", "player")]
        set(dui, "followTalents", true)
        assert.equals("summoner", r.set.design.id)
        local id, byTalents = ns.Circles.Missing("MAGE")
        assert.equals("pyre", id)
        assert.is_true(byTalents)
    end)

    it("follows no tree it cannot tell", function()
        local ns, world, dui, session = start({ Mage = { design = "summoner" } })
        addFrost(ns)
        talents(session, { 0, 0, 5 }, { "Arkan", "Feuer", "Frost?" })
        local r = ns.Circles.rings[world.frame("unit", "player")]
        set(dui, "followTalents", true)
        assert.equals("summoner", r.set.design.id)
        local on, tree, why = ns.Circles.Following()
        assert.is_true(on)
        assert.is_nil(tree)
        assert.equals("unknown", why)
        assert.is_nil(ns.Circles.Missing("MAGE"))
    end)

    it("has a circle of ours or of the pack for every tree, each once", function()
        local ns = start()
        for _, class in ipairs(ns.Circles.CLASSES) do
            for tree = 1, 3 do
                local count = ns.Packs.ForTree("circles", class.id, tree) and 1 or 0
                for _, design in ipairs(ns.Circles.StylesFor(class.id)) do
                    count = count + (design.tree == tree and 1 or 0)
                end
                assert.equals(1, count, class.id .. " " .. tree)
                assert.truthy(ns.TalentTree.Name(class.id, tree))
            end
        end
    end)
end)

describe("Circles: following the portrait", function()
    it("takes the cut for the portrait's size on screen", function()
        local ns, world = start()
        local function art(width)
            local r = ns.Circles.rings[world.frame("unit", "player", { width = width })]
            return r.set.layers[3].mask:GetTexture()
        end
        assert.equals(PATH .. "astral-star.png", art(120))
        assert.equals(PATH .. "astral-star-mid.png", art(48))
        assert.equals(PATH .. "astral-star-small.png", art(35))
        assert.equals(PATH .. "astral-star-tiny.png", art(25))
        assert.is_nil(ns.circlesError)
    end)

    it("sits behind the frame, takes no clicks, and follows size, hiding and a free portrait", function()
        local ns, world, _, session = start()
        local frame = world.frame("unit", "player")
        local r = ns.Circles.rings[frame]
        assert.equals(0, r.root:GetFrameLevel())
        assert.is_false(r.root:IsMouseEnabled())
        assert.equals(frame.holder, r.root:GetParent())
        assert.is_true(near(r.root:GetWidth(), 36 * 4.5))
        frame.portrait:SetSize(100, 72)
        world.paint(frame)
        assert.is_true(near(r.root:GetWidth(), 50 * 4.5))
        assert.is_true(near(r.root:GetHeight(), 50 * 4.5))
        frame.portrait:SetSize(60, 60)
        world.paint(frame, true) -- a paint that names no unit
        assert.is_true(near(r.root:GetWidth(), 30 * 4.5))
        frame.portrait:Hide()
        world.paint(frame)
        assert.is_false(r.root:IsShown())
        assert.equals(0, (world.playing()))
        frame.portrait:Show()
        local home = session.env.CreateFrame("Frame", nil, session.env.UIParent)
        frame.portrait:SetParent(home)
        frame.portrait:SetFrameLevel(22)
        world.paint(frame)
        assert.equals(home, r.root:GetParent())
        assert.equals(21, r.root:GetFrameLevel())
        assert.equals(21, r.set.shine:GetFrameLevel())
    end)

    it("leaves party and raid alone until switched on, and a tile without a portrait always", function()
        local ns, world, dui = start()
        local party, tile = world.frame("party", "party1"), world.frame("raid", "raid1", { width = false })
        for _, handle in ipairs(world.painters) do
            assert.equals("unit", handle.kind)
        end
        assert.is_nil(ns.Circles.rings[party])
        set(dui, "party", true)
        set(dui, "raid", true)
        assert.is_true(ns.Circles.rings[party].root:IsShown())
        assert.equals(2, #ns.Circles.rings[party].sparks)
        assert.is_nil(ns.Circles.rings[tile])
        set(dui, "party", false)
        assert.is_false(ns.Circles.rings[party].root:IsShown())
    end)

    it("draws party frames made while off, for the unit each shows by then", function()
        local ns, world, dui = start()
        local first, second = world.frame("party", "party1"), world.frame("party", "party2")
        local asked = {}
        local isPlayer = world.isPlayerUnit
        world.isPlayerUnit = function(unit)
            asked[unit] = true
            return isPlayer(unit)
        end
        second.unit = "party3"
        dui.fake.fire("FrameUnitChanged", "party", second, "party3", false)
        set(dui, "party", true)
        assert.is_true(ns.Circles.rings[first].root:IsShown())
        assert.is_true(ns.Circles.rings[second].root:IsShown())
        assert.is_true(asked.party1 and asked.party3)
        assert.is_nil(asked.party2)
        set(dui, "party", false)
        dui.fake.fire("FrameRemoved", "party", first, "party1", false)
        set(dui, "party", true)
        assert.is_false(ns.Circles.rings[first].root:IsShown())
        assert.is_true(ns.Circles.rings[second].root:IsShown())
    end)

    it("hides rather than read a secret class, size or visibility", function()
        local ns, world = start({ target = true })
        local frame = world.frame("unit", "target")
        local r = ns.Circles.rings[frame]
        world.classes.target = Harness.secret("MAGE")
        world.paint(frame)
        assert.is_false(r.root:IsShown())
        world.classes.target = nil
        world.paint(frame)
        assert.is_true(r.root:IsShown())
        frame.portrait.GetWidth = function()
            return Harness.secret(72)
        end
        world.paint(frame)
        assert.is_false(r.root:IsShown())
        frame.portrait.GetWidth = nil
        r.root.IsVisible = function()
            return Harness.secret(true)
        end
        world.paint(frame)
        assert.equals(0, (world.playing()))
        assert.is_nil(ns.circlesError)
    end)
end)

describe("Circles: the two-color look", function()
    local function check(ns, world)
        local r = ns.Circles.rings[world.frame("unit", "player")]
        assert.is_true(r.set.simple)
        assert.is_true(r.root:IsShown())
        for _, part in ipairs(r.set.layers) do
            assert.equals(0, #part.slices)
            assert.equals(0, part.picture:GetNumMaskTextures())
            assert.is_true(string.find(part.picture:GetTexture(), "%.png$") ~= nil)
        end
        assert.equals(5, (world.playing()))
        local a, b = r.colors.glow[1], r.colors.glow[2]
        assert.is_true(math.abs(a[1] - b[1]) + math.abs(a[2] - b[2]) + math.abs(a[3] - b[3]) > 0.5)
    end

    it("is used when the game has no masks", function()
        check(start({ Mage = mage(RETRO) }, function(world)
            world.noMasks = true
        end))
    end)
    it("is used when a picture does not load as a mask", function()
        check(start({ Mage = mage(RETRO) }, function(world)
            world.badMask = true
        end))
    end)
    it("is used when the player picks it, and goes back again", function()
        local ns, world, dui = start({ Mage = mage(RETRO), simple = true })
        check(ns, world)
        set(dui, "simple", false)
        for _, r in pairs(ns.Circles.rings) do
            assert.is_false(r.set.simple)
            assert.equals(5, (world.playing()))
        end
    end)
end)

describe("Circles: off until picked", function()
    local function quiet(ns, world)
        assert.equals(0, alive(world.painters))
        local loops, sparks = world.playing()
        assert.equals(0, loops + sparks)
        assert.equals(0, #ns.Circles.booked)
        assert.is_false(ns.Circles.IsOn())
        for _, r in pairs(ns.Circles.rings) do
            assert.is_false(r.root:IsShown())
        end
        for _, handle in ipairs(world.listeners) do
            if handle.event == "FrameMade" or handle.event == "FrameRemoved" or handle.event == "FrameUnitChanged" then
                assert.is_true(handle.dead)
            end
        end
    end

    it("has no painter, listener or frame before a design is picked", function()
        local ns, world, dui = start({ Mage = false })
        local frame = world.frame("unit", "player")
        world.frame("unit", "target")
        world.frame("party", "party1")
        assert.is_nil(next(ns.Circles.rings))
        assert.equals(0, #world.groups)
        assert.equals(0, dui.fake.lookHooks(true))
        assert.equals(0, #dui.fake.held)
        quiet(ns, world)
        -- Settings of the look alone, and another class's design, change nothing.
        set(dui, "speed", 2)
        set(dui, "Warlock.design", "astral")
        assert.is_nil(next(ns.Circles.rings))
        quiet(ns, world)
        assert.is_true(ns.Circles.Pick("MAGE", "astral"))
        assert.is_true(ns.Circles.rings[frame].root:IsShown())
        assert.equals("astral", ns.Circles.Picked("MAGE"))
        ns.Circles.Pick("MAGE", "none")
        quiet(ns, world)
        frame:Hide()
        frame:Show()
        quiet(ns, world)
        ns.Circles.Pick("MAGE", "summoner")
        assert.is_true(ns.Circles.rings[frame].root:IsShown())
    end)

    it("switches itself off after an error, sparks and all", function()
        local ns, world, dui = start()
        local frame = world.frame("unit", "player")
        frame.portrait.GetParent = function()
            error("changed")
        end
        world.paint(frame)
        assert.truthy(string.find(ns.circlesError, "changed", 1, true))
        assert.is_false(ns.Circles.ready)
        quiet(ns, world)
        set(dui, "target", true)
        quiet(ns, world)
    end)

    it("leaves nothing behind when the very first frame raises the error", function()
        local ns, world, dui = start({ Mage = false })
        local frame = world.frame("unit", "player")
        frame.portrait.GetParent = function()
            error("changed")
        end
        set(dui, "Mage.design", "astral")
        assert.truthy(ns.circlesError)
        quiet(ns, world)
    end)
end)

describe("Circles: classes", function()
    -- A made-up design of three cuts and a veil, as the first of the warlocks.
    local function addDraft(ns, veil)
        local mages = ns.Circles.STYLES[1]
        local design = {}
        for key, value in pairs(mages) do
            design[key] = value
        end
        design.id, design.label, design.class = "draft", "Draft", "WARLOCK"
        design.gradient = { name = "Fel", stops = { { 0.6, 0.4, 0.9 }, { 0.2, 0.8, 0.4 }, { 0.3, 0.9, 0.5 } } }
        design.turn = { star = 75, script = -110 }
        design.layers = {
            { { "glow", "glow", "glow-small" }, "star", "glow", 0.7, over = true },
            { { "wisps", "wisps", "wisps-small" }, "star", "line", 1, small = 0.8, over = true, veil = true },
            { { "star", "star-mid", "star-small" }, "star", "line", 1 },
        }
        design.shimmer = { { 2, "hot", 0.4 }, { 3, "warm", 0.5 } }
        design.veil = veil or { "veil", 1.15, -52 }
        design.spark = { "ember", 0.13, 0.26, rise = 0.3 }
        design.places = {}
        for i = 1, 12 do
            design.places[i] = { "star", i * 30, 1.8 }
        end
        table.insert(ns.Circles.STYLES, 1, design)
        return design
    end

    -- Every class has a design now, so a class without one is made up.
    local function takeAway(ns, class)
        for i = #ns.Circles.STYLES, 1, -1 do
            if ns.Circles.STYLES[i].class == class then
                table.remove(ns.Circles.STYLES, i)
            end
        end
    end

    it("shows the design of the character's own class", function()
        local ns, world, dui = start({ Mage = false, Warlock = { design = "draft" } }, function(world)
            world.class = "WARLOCK"
        end)
        local hex = addDraft(ns)
        set(dui, "bright", 0.9)
        local frame = world.frame("unit", "player")
        local r = ns.Circles.rings[frame]
        assert.equals(hex, r.set.design)
        assert.equals(2, #shownSlices(r.set.layers[1])) -- its own three colors
        assert.equals("WARLOCK", ns.Circles.OwnClass())
        -- Any class may use any design, in the design's own colors (ADR-0119).
        set(dui, "Warlock.design", "astral")
        assert.is_true(r.root:IsShown())
        assert.equals("astral", r.set.design.id)
        assert.equals(ns.Circles.Gradient(nil, r.set.design).stops, r.gradient.stops)
        -- A circle that is not there keeps its place in the settings, and the first of the class stands in (ADR-0152).
        set(dui, "Warlock.design", "future")
        assert.is_true(r.root:IsShown())
        assert.equals("WARLOCK", r.set.design.class)
        assert.equals("future", ns.Circles.Picked("WARLOCK"))
        assert.equals("future", (ns.Circles.Missing("WARLOCK")))
        assert.equals("future", ns.Get("circles.Warlock.design"))
    end)

    it("lists every design for a class, its own first", function()
        local ns = start({})
        local all = ns.Circles.AllFor("PALADIN")
        assert.equals(#ns.Circles.STYLES, #all)
        assert.equals("PALADIN", all[1].class)
        local seen = {}
        for _, design in ipairs(all) do
            assert.is_nil(seen[design.id])
            seen[design.id] = true
        end
        assert.equals("Paladin", ns.Circles.ClassName("PALADIN"))
    end)

    it("gives another player the first design of their class when the pick for it is another class's", function()
        local ns, world = start({ target = true, Mage = mage(nil, "oathbound") })
        assert.equals("oathbound", ns.Circles.Picked("MAGE"))
        local mine, other = world.frame("unit", "player"), world.frame("unit", "target")
        world.paint(mine)
        world.paint(other)
        assert.equals("oathbound", ns.Circles.rings[mine].set.design.id)
        assert.equals(ns.Circles.StylesFor("MAGE")[1], ns.Circles.rings[other].set.design)
        assert.is_nil(ns.circlesError)
    end)

    it("shows a target its own class's design, only when asked, and nothing for others", function()
        local ns, world, dui = start({ Mage = mage(nil, "summoner") })
        local hex = addDraft(ns)
        local frame = world.frame("unit", "target")
        world.classes.target = "WARLOCK"
        world.paint(frame)
        assert.is_nil(ns.Circles.rings[frame])
        set(dui, "target", true)
        local r = ns.Circles.rings[frame]
        assert.equals(hex, r.set.design)
        world.classes.target = nil -- another mage: the design picked for mages
        world.paint(frame)
        assert.equals("summoner", r.set.design.id)
        assert.is_true(r.root:IsShown())
        takeAway(ns, "WARRIOR")
        world.classes.target = "WARRIOR"
        world.paint(frame)
        assert.is_false(r.root:IsShown())
        world.classes.target = nil
        world.isPlayerUnit = function()
            return false
        end
        world.paint(frame)
        assert.is_false(r.root:IsShown())
        set(dui, "target", false)
        assert.is_false(r.root:IsShown())
    end)

    -- The gradient on the ring, and the glow of the first slice's top, which is the first stop as it is.
    local function wears(r, gradient)
        assert.equals(gradient.stops, r.gradient.stops)
        local top = shownSlices(r.set.layers[1])[1]._gradient[3]
        for k = 1, 3 do
            assert.is_true(near(gradient.stops[1][k], top[k]))
        end
    end

    it("gives another player the colors saved for their class, not your own", function()
        local ns, world, dui = start({ Mage = mage("circle:ember"), target = true })
        local frame = world.frame("unit", "target")
        world.classes.target = "WARLOCK"
        world.paint(frame)
        local r = ns.Circles.rings[frame]
        local fumes = ns.Circles.StylesFor("WARLOCK")[1]
        assert.equals(fumes, r.set.design)
        wears(r, fumes.gradient)
        set(dui, "Warlock.gradient", "circle:ice")
        wears(r, ns.Circles.Gradient("circle:ice", fumes))
        world.classes.target = nil -- another mage
        world.paint(frame)
        wears(r, ns.Circles.Gradient("circle:ember", fumes))
    end)

    it("changes the design and the colors at once, for every class", function()
        for _, design, r, _, _, ns, dui in everyDesign() do
            local name
            for _, class in ipairs(ns.Circles.CLASSES) do
                name = class.id == design.class and class.name or name
            end
            wears(r, design.gradient)
            set(dui, name .. ".gradient", "circle:ember")
            wears(r, ns.Circles.Gradient("circle:ember", design))
            set(dui, name .. ".design", "none")
            assert.is_false(r.root:IsShown())
        end
    end)

    it("shows nothing when the game names no class", function()
        local ns, world, _, session = start({ target = true })
        session.env.UnitClassBase = function() end
        local frame = world.frame("unit", "target")
        assert.is_nil(ns.Circles.rings[frame])
        assert.is_nil(ns.Circles.OwnClass())
        assert.is_nil(ns.circlesError)
    end)

    local function warlock(veil, prepare)
        local ns, world, dui = start({ Mage = false, target = true }, prepare)
        local design = addDraft(ns, veil)
        world.classes.target = "WARLOCK"
        local frame = world.frame("unit", "target")
        return ns.Circles.rings[frame], design, ns, world, dui, frame
    end

    it("takes the smallest of three cuts for a tiny portrait too", function()
        local r, _, _, world, _, frame = warlock()
        frame.portrait:SetSize(20, 20)
        world.paint(frame)
        assert.equals(4, r.cut)
        assert.truthy(string.find(r.set.layers[3].mask:GetTexture(), PATH .. "draft-star-small", 1, true))
    end)

    it("lays a turning veil over the layers that ask for it, never a fourth mask", function()
        local r, design = warlock()
        local plain, veiled = r.set.layers[3], r.set.layers[2]
        assert.equals(1, plain.slices[1]:GetNumMaskTextures())
        assert.equals(2, veiled.slices[1]:GetNumMaskTextures())
        assert.equals(3, r.set.shimmer[1].slices[1]:GetNumMaskTextures()) -- art, wedge, veil
        assert.equals(2, r.set.shimmer[2].slices[1]:GetNumMaskTextures())
        local mask = r.set.veils[design.veil]
        assert.equals(mask, veiled.slices[1]:GetMaskTexture(2))
        assert.is_true(near(mask:GetWidth(), r.size * 1.15))
        local turn = r.set.turns["veil -52"]._animations[1]
        assert.equals(mask, turn._target)
        assert.equals(52, turn._duration)
        assert.equals(360, turn._degrees) -- against the art, which turns the other way
        assert.equals(-360, r.set.turns.star._animations[1]._degrees)
    end)

    it("turns a veil in step with the turn that takes as long", function()
        local r = warlock({ "veil", 1, 75 })
        assert.equals(4, #r.set.turns.star._animations) -- three layers and the veil in one group
        assert.is_nil(r.set.turns["veil 75"])
    end)

    it("draws the layers whole when the veil does not load", function()
        local r, design, ns = warlock(nil, function(world)
            world.badVeil = "draft-veil"
        end)
        assert.is_false(r.set.simple)
        assert.is_true(r.root:IsShown())
        assert.is_false(r.set.veils[design.veil])
        assert.equals(1, r.set.layers[2].slices[1]:GetNumMaskTextures())
        assert.equals(2, r.set.shimmer[1].slices[1]:GetNumMaskTextures())
        -- Fainter, because nothing takes light away from them; the others stay as they are.
        assert.is_true(near(0.6, r.set.layers[2].slices[1]._gradient[2][4]))
        assert.is_true(near(0.6 * 0.4, r.set.shimmer[1].slices[1]._gradient[2][4]))
        assert.is_true(near(1, r.set.layers[3].slices[1]._gradient[2][4]))
        assert.is_nil(ns.circlesError)
    end)

    it("lets embers rise", function()
        local r, _, ns, world = warlock()
        local spark = ns.Circles.booked[1]
        world.advance(spark.at - world.now + 0.01)
        assert.is_true(spark.frame:IsShown())
        -- What the turn alone adds is far less than the 0.3 radii it lifts.
        local up = spark.move._offset[2]
        assert.is_true(up > 0.1 * r.R, tostring(up))
    end)
end)

describe("Circles: with DaylightUI's frames", function()
    it("steps back for a dragon, and for our image in its place", function()
        local ns, world, dui = start({ bright = 0.8 })
        dui.fake.playerSets("Lustre", "stackLooks", true)
        local frame = world.frame("unit", "player")
        local r = ns.Circles.rings[frame]
        assert.is_true(near(0.8, r.root:GetAlpha()))
        frame.dragon = frame.portrait:CreateTexture()
        world.paint(frame)
        assert.is_true(near(0.4, r.root:GetAlpha()))
        frame.dragon:Hide()
        world.paint(frame)
        assert.is_true(near(0.8, r.root:GetAlpha()))
        dui.fake.playerSets("Lustre", "ownArt", "phoenix")
        assert.is_true(ns.Ornaments.Covers(frame))
        assert.is_true(near(0.4, r.root:GetAlpha()))
    end)

    it("changes only frames of its own, so a fight changes nothing", function()
        local ns, world, _, session = start({ target = true })
        session.env.InCombatLockdown = function()
            return true
        end
        local frame = world.frame("unit", "target")
        for _, name in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "Show", "Hide", "SetParent", "SetFrameLevel" }) do
            local function refuse()
                error("a protected frame was changed: " .. name)
            end
            frame[name], frame.portrait[name] = refuse, refuse
        end
        world.paint(frame)
        world.classes.target = "PRIEST"
        world.paint(frame)
        world.classes.target = nil
        world.paint(frame)
        assert.is_true(ns.Circles.rings[frame].root:IsShown())
        assert.is_nil(ns.circlesError)
    end)
end)

-- What the approved drawings need of the engine, over all designs.
describe("Circles: every design", function()
    it("gives each class its first design", function()
        local ns = start()
        local first = {
            WARRIOR = "warrior",
            PALADIN = "oathbound",
            HUNTER = "wildhunt",
            ROGUE = "rogue",
            PRIEST = "vesper",
            SHAMAN = "stormcall",
            MAGE = "astral",
            WARLOCK = "warlock-smoke",
            DRUID = "wildgrove",
        }
        for _, class in ipairs(ns.Circles.CLASSES) do
            assert.equals(first[class.id], ns.Circles.StylesFor(class.id)[1].id)
        end
        assert.equals("Fumes", ns.Circles.StylesFor("WARLOCK")[1].label)
        assert.equals("warlock-hex", ns.Circles.StylesFor("WARLOCK")[2].id)
        assert.equals(12, #ns.Circles.STYLES)
    end)

    it("has a key of its own for each gradient, and a name", function()
        local ns = start()
        local byKey, names = {}, {}
        local function check(gradient)
            assert.truthy(gradient.key and gradient.name)
            assert.is_true(byKey[gradient.key] == nil or byKey[gradient.key] == gradient, gradient.key)
            assert.is_true(names[gradient.name] == nil or names[gradient.name] == gradient, gradient.name)
            byKey[gradient.key], names[gradient.name] = gradient, gradient
        end
        for i, gradient in ipairs(ns.Circles.GRADIENTS) do
            check(gradient)
            for k = 1, i - 1 do
                assert.is_true(ns.Circles.GRADIENTS[k] ~= gradient)
            end
        end
        for _, design in ipairs(ns.Circles.STYLES) do
            check(design.gradient)
        end
    end)

    it("adds or lays over every layer as the design says, one above the other, the bright copies on top", function()
        for _, simple in ipairs({ false, true }) do
            for _, _, r in everyDesign({ simple = simple }) do
                local last = -9
                for _, list in ipairs({ r.set.layers, r.set.shimmer }) do
                    for i, part in ipairs(list) do
                        local texture = part.picture or part.slices[1]
                        local over = list == r.set.layers and part.spec.over
                        assert.equals(over and "BLEND" or "ADD", texture:GetBlendMode())
                        assert.is_true(texture._subLevel > last)
                        assert.equals(list == r.set.layers and i - 9 or i - 1, texture._subLevel)
                        last = texture._subLevel
                    end
                end
                assert.is_true(last < 6) -- the sparks
            end
        end
    end)

    it("shows all colors of the design's own gradient, at the design's strength", function()
        for _, design, r in everyDesign() do
            for i, part in ipairs(r.set.layers) do
                assert.equals(#design.gradient.stops - 1, #shownSlices(part))
                local alpha = part.spec[4] + (i == 1 and design.breathe[1] or 0)
                assert.is_true(near(alpha, part.slices[1]._gradient[2][4]))
            end
            for _, part in ipairs(r.set.shimmer) do
                assert.is_true(near(part.spec[3], part.slices[1]._gradient[2][4]))
            end
        end
    end)

    it("turns a veil at the player's speed, in one group with a turn as long as its own", function()
        local shared = {}
        for _, design, r in everyDesign({ speed = 2 }) do
            for name, group in pairs(r.set.turns) do
                assert.equals(2, group._rate)
                assert.is_true(group._playing)
                for _, anim in ipairs(group._animations) do
                    if anim._target == r.set.veils[design.veil] then
                        shared[design.id] = name
                        assert.equals(math.abs(design.veil[3]), anim._duration)
                        assert.equals(design.veil[3] > 0 and -360 or 360, anim._degrees)
                    end
                end
            end
            assert.equals(design.veil ~= nil, shared[design.id] ~= nil)
        end
        -- These two veils hold the blades' shadow.
        assert.equals("blades", shared.warrior)
        assert.equals("knives", shared.rogue)
    end)

    it("leaves out what the design leaves out when small, bright copy and all", function()
        local hidden = {}
        for _, design, r in everyDesign(nil, 30) do
            assert.is_true(r.cut >= 3)
            for i, part in ipairs(r.set.layers) do
                assert.equals(part.spec.small ~= 0, #shownSlices(part) > 0)
                local alpha = part.spec.small or part.spec[4]
                if i == 1 then -- breathing up and down by the same amount as when large
                    local up, low = alpha + design.breathe[1], r.set.breath._from
                    assert.is_true(near(alpha - design.breathe[1], up * low))
                end
            end
            for _, part in ipairs(r.set.shimmer) do
                assert.equals(part.of.spec.small ~= 0, #shownSlices(part) > 0)
                if part.of.spec.small == 0 then
                    hidden[#hidden + 1] = design.id
                end
            end
        end
        assert.equals("vesper rogue", table.concat(hidden, " "))
    end)

    it("breathes as deep as it should when the portrait grows or shrinks", function()
        local ns, world = start({ Mage = false, Rogue = { design = "rogue" } }, function(world)
            world.class = "ROGUE"
        end)
        local frame = world.frame("unit", "player", { width = 120 })
        local breath = ns.Circles.rings[frame].set.breath
        assert.is_true(near((0.75 - 0.12) / (0.75 + 0.12), breath._from))
        frame.portrait:SetSize(30, 30)
        world.paint(frame)
        assert.is_true(near((0.5 - 0.12) / (0.5 + 0.12), breath._from))
    end)

    it("draws two colors without a mask, the veiled layers fainter", function()
        for _, design, r in everyDesign({ simple = true }) do
            assert.is_true(r.set.simple)
            for i, part in ipairs(r.set.layers) do
                assert.equals(0, part.picture:GetNumMaskTextures())
                local alpha = part.spec[4] + (i == 1 and design.breathe[1] or 0)
                local got = part.picture._gradient[2][4]
                assert.is_true(near(alpha * (part.spec.veil and 0.6 or 1), got))
            end
            for _, part in ipairs(r.set.shimmer) do
                local got = part.picture._gradient[2][4]
                assert.is_true(near(part.spec[3] * (part.of.spec.veil and 0.6 or 1), got))
            end
        end
    end)

    it("lifts the sparks of the designs that say so, and only those", function()
        for _, design, r, world in everyDesign({ speed = 0.01 }) do -- so slow that the turn adds next to nothing
            world.advance(6) -- every one has flared
            for _, spark in ipairs(r.sparks) do
                local up = spark.move._offset[2] / r.R - (design.spark.rise or 0)
                assert.is_true(math.abs(up) < 0.1, design.id .. " " .. up)
            end
        end
    end)
end)

describe("Circles: for the page", function()
    it("gives well-formed designs whose pictures exist", function()
        local ns = start()
        local KINDS = ns.Circles.Colors(ns.Circles.GRADIENTS[1])
        local classes, ids = {}, {}
        for _, class in ipairs(ns.Circles.CLASSES) do
            classes[class.id] = true
        end
        for _, d in ipairs(ns.Circles.STYLES) do
            local function has(art)
                assert.truthy(ns.TextureManifest["circles/" .. d.id .. "-" .. art], d.id .. "-" .. art)
            end
            local function veil(v)
                has(v[1])
                assert.is_true(v[2] >= 1 and v[3] ~= 0)
            end
            assert.is_nil(ids[d.id])
            ids[d.id] = true
            assert.is_true(classes[d.class] and d.label ~= nil)
            assert.is_true(d.gradient.name ~= nil and #d.gradient.stops >= 2 and #d.gradient.stops <= 5)
            assert.is_true(#d.layers <= 8)
            for _, layer in ipairs(d.layers) do
                assert.is_true(#layer[1] == 3 or #layer[1] == 4)
                for _, art in ipairs(layer[1]) do
                    has(art)
                end
                assert.is_true(layer[2] == nil or d.turn[layer[2]] ~= nil)
                assert.truthy(KINDS[layer[3]])
                if type(layer.veil) == "table" then
                    veil(layer.veil)
                elseif layer.veil then
                    assert.truthy(d.veil)
                end
            end
            if d.veil then
                veil(d.veil)
            end
            for _, shimmer in ipairs(d.shimmer) do
                assert.truthy(d.layers[shimmer[1]] and KINDS[shimmer[2]])
            end
            assert.is_true(#d.shimmer <= 6) -- the sparks lie on the two sublevels above
            has(d.wedge[1])
            has(d.spark[1])
            assert.is_true(#d.places >= 9) -- eight sparks, and none twice in one place
            for _, place in ipairs(d.places) do
                assert.truthy(d.turn[place[1]])
            end
        end
    end)

    it("gives the gradient of a saved word, turned round with its line colors when inverted", function()
        local ns = start()
        local style = ns.Circles.STYLES[1]
        -- One color is drawn as two alike, and an unknown word gives the design's own.
        assert.equals(2, #ns.Circles.Gradient("color:azure:50", style).stops)
        assert.equals(style.gradient, ns.Circles.Gradient("circle:gone", style))
        for _, word in ipairs({ "design", "circle:ember", FIVE }) do
            local gradient, turned = ns.Circles.Gradient(word, style), ns.Circles.Gradient(word .. ":invert", style)
            assert.equals(gradient.stops[1], turned.stops[#turned.stops])
            assert.equals(gradient.line and gradient.line[1], turned.line and turned.line[#turned.line])
            assert.equals(gradient.name .. ", inverted", turned.name)
        end
        ns.Circles.PickGradient("MAGE", FIVE)
        assert.equals(FIVE, ns.Circles.GradientWord("MAGE"))
    end)

    it("draws a design on a sample frame, turning only while it is seen, with the circles off", function()
        local ns, world, _, session = start({ Mage = false })
        local page = session.env.CreateFrame("Frame", nil, session.env.UIParent)
        local picture = ns.Circles.Picture(page, 90)
        assert.equals(0, (world.playing()))
        picture.Set(ns.Circles.STYLES[2], FIVE)
        local r = ns.Circles.rings[picture]
        assert.is_true(near(90, r.root:GetWidth()))
        assert.equals(4, #shownSlices(r.set.layers[2]))
        assert.equals(5, (world.playing()))
        assert.equals(0, #ns.Circles.booked)
        assert.is_false(ns.Circles.IsOn())
        local plays = r.set.turns.star._plays
        picture.Set(ns.Circles.STYLES[2], FIVE)
        assert.equals(plays, r.set.turns.star._plays)
        page:Hide()
        assert.equals(0, (world.playing()))
        page:Show()
        assert.equals(5, (world.playing()))
        ns.Circles.Pick("MAGE", "astral")
        ns.Circles.Pick("MAGE", "none")
        assert.is_true(r.root:IsShown()) -- switching the circles off leaves the page's pictures
        picture.Set(nil)
        assert.is_false(r.root:IsShown())
        assert.equals(0, (world.playing()))
    end)
end)
