-- Lustre's textures and Media.lua: the bar textures reach LibSharedMedia as
-- "Lustre <Name>", and nothing else does.
local Daylight = dofile("tests/stubs/daylightui.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$" } }

local function boot(opts, before)
    local session = Harness.new(CORE)
    Daylight.install(session, opts)
    local LSM = session.env.LibStub and session.env.LibStub("LibSharedMedia-3.0")
    if before then
        before(LSM)
    end
    return session:load("Lustre"), LSM, session
end

local function count(tbl)
    local n = 0
    for _ in pairs(tbl) do
        n = n + 1
    end
    return n
end

-- Every texture name the border, ring and image styles put together, from their own lists.
local function composed(ns)
    local names = { gem = true }
    for _, style in ipairs(ns.Borders.STYLES) do
        for _, part in ipairs({ "strip", "corner", "ring" }) do
            names[style.art .. "-" .. part] = true
        end
    end
    for _, shape in ipairs({ "round", "square", "angled" }) do
        for _, style in ipairs(ns.PortraitRings.STYLES) do
            for _, width in ipairs({ "thin", "normal", "thick" }) do
                names["ring-" .. (style.art or style.id) .. "-" .. shape .. "-" .. width] = true
            end
        end
        for _, style in ipairs(ns.Ornaments.STYLES) do
            names["ornament-" .. style.id .. "-" .. shape] = true
            names["ornament-" .. style.id .. "-" .. shape .. "-shine"] = true
            names["ornament-" .. style.id .. "-" .. shape .. "-real"] = true
        end
    end
    for _, part in ipairs({ "body", "ringbody", "sheen", "glint", "hole-1", "hole-2", "hole-3", "hole-4" }) do
        names["glass-" .. part] = true
    end
    for _, part in ipairs({ "brush", "disc", "hole" }) do
        names["metal-" .. part] = true
    end
    for _, metal in ipairs(ns.Metal.Metals()) do
        for _, finish in ipairs(ns.Metal.Finishes(ns.Metal.InMetal(ns.Metal.DEFAULT, metal.id))) do
            names["metal/" .. finish.id] = true
        end
    end
    for _, finish in ipairs(ns.Finishes.FINISHES) do
        names[(string.match(ns.Finishes.File(finish.id), "(light%-%a+)%.png$"))] = true
    end
    names["arrows/clear"] = true
    -- The dragon at the corner of a tooltip (Tooltips/Portraits.lua).
    names["ornament-drake-corner"], names["ornament-drake-corner-shine"] = true, true
    for _, art in ipairs({ "strip", "corner", "band" }) do
        names["shine-" .. art] = true
    end
    for _, set in ipairs(ns.ArrowArt.SETS) do
        for _, shape in ipairs(ns.ArrowArt.SHAPES) do
            local base = set.id == "modern" and "arrows/modern" or "arrows/drawn"
            names[base .. (shape.id == "arrow" and "-arrow" or "") .. "-outline"] = true
            names["arrows/" .. set.id .. "-" .. shape.id .. "-metal"] = true
            if ns.ArrowArt.HasGem(shape.id) then
                names["arrows/" .. set.id .. "-" .. shape.id .. "-gem"] = true
                names["arrows/cut-" .. shape.id .. "-gem"] = true
            end
        end
        names["arrows/seat-" .. set.id .. "-metal"] = true
    end
    names["arrows/spot"] = true
    for _, material in ipairs({ "steel", "gold", "iron", "tint", "gloss" }) do
        for _, shape in ipairs({ "round", "square", "angled", "angled-r" }) do
            for _, width in ipairs({ "thin", "normal", "thick" }) do
                local name = table.concat({ "studs", material, shape, width }, "-")
                names[name], names[name .. "-s"] = true, true
            end
        end
    end
    for _, design in ipairs(ns.Circles.STYLES) do
        local function add(art)
            names["circles/" .. design.id .. "-" .. art] = true
        end
        for _, layer in ipairs(design.layers) do
            for _, art in ipairs(layer[1]) do
                add(art)
            end
        end
        add(design.wedge[1])
        add(design.spark[1])
        if design.veil then
            add(design.veil[1])
        end
        for _, layer in ipairs(ns.NarrowCircle(design).layers) do
            for _, art in ipairs(layer[1]) do
                add("narrow-" .. art)
            end
        end
    end
    return names
end

describe("the texture manifest", function()
    it("lists files that exist", function()
        local ns = boot()
        assert.equals(932, count(ns.TextureManifest))
        for name, texture in pairs(ns.TextureManifest) do
            local file = io.open("addons/Lustre/Textures/" .. name .. "." .. texture.ext, "rb")
            assert.truthy(file, name)
            file:close()
        end
    end)

    it("ships no picture that nothing draws: every texture but the bars is named by code or a style", function()
        local code = {}
        for _, name in ipairs({ "BarMotions", "WindowMotions", "Glows" }) do
            local file = assert(io.open("addons/Lustre/Animations/" .. name .. ".lua", "rb"))
            code[#code + 1] = file:read("*a")
            file:close()
        end
        code = table.concat(code, "\n")
        local ns = boot()
        local names = composed(ns)
        for _, name in ipairs({ "sun", "disc", "hole" }) do
            names["dayarc/" .. name] = true
        end
        for _, name in ipairs({ "solid", "line", "bezel", "neon", "double", "glass", "shine", "fall" }) do
            names["dayarc/rim-" .. name] = true
        end
        for name, texture in pairs(ns.TextureManifest) do
            -- The Info Bar's are looked at in infobar_art_spec.lua.
            local other = names[name] or string.find(name, "^infobar/")
            if texture.kind ~= "bar" and not other then
                assert.truthy(string.find(code, '"' .. name .. '"', 1, true), name)
            end
        end
    end)

    it("has every picture the styles ask for", function()
        local ns = boot()
        for name in pairs(composed(ns)) do
            assert.truthy(ns.TextureManifest[name], name)
        end
        assert.truthy(ns.TextureManifest["soft-radial"])
    end)
end)

-- The names of ours in the bar texture list, and how many.
local function ours(LSM)
    local names, total = {}, 0
    for name, path in pairs(LSM:HashTable("statusbar")) do
        if string.find(path, "AddOns\\Lustre\\", 1, true) then
            names[name], total = path, total + 1
        end
    end
    return names, total
end

local FLAT = 51
local PATH = "Interface\\AddOns\\Lustre\\Textures\\"

describe("the light pictures", function()
    it("are six, one for each look, and no bar texture has light baked in", function()
        local ns = boot()
        local lights = 0
        for file, texture in pairs(ns.TextureManifest) do
            if string.find(file, "^light%-") and texture.ext == "png" then
                lights = lights + 1
                assert.equals("relief", texture.kind)
            end
            assert.equals(nil, texture.finish)
        end
        assert.equals(6, lights)
        assert.equals(6, #ns.Finishes.FINISHES)
    end)
end)

describe("Media.lua", function()
    it("registers the 51 flat textures, and nothing else", function()
        local ns, LSM = boot()
        local names, total = ours(LSM)
        assert.equals(FLAT, total)
        assert.equals(FLAT, #ns.Media.TEXTURES)
        for name in pairs(names) do
            assert.truthy(string.find(name, "^Lustre [%a ]+$"), name)
        end
        assert.equals(PATH .. "fire.tga", names["Lustre Fire"])
        assert.equals(PATH .. "futhark-runes.png", names["Lustre Futhark Runes"])
        assert.equals(PATH .. "brushed-steel.png", names["Lustre Brushed Steel"])
        assert.truthy(names["Lustre Carbon"])
        assert.equals(PATH .. "bar-smoke.png", names["Lustre Smoke"])
        assert.equals(PATH .. "honeycomb.tga", names["Lustre Honeycomb"])
        -- The realistic ones have a folder of their own, which the name leaves out.
        assert.equals(PATH .. "bars\\walnut.png", names["Lustre Walnut"])
        assert.equals(PATH .. "bars\\cracked-stone.png", names["Lustre Cracked Stone"])
        -- A soft texture and a sharp one of the same idea.
        for soft, sharp in pairs({
            Arcane = "Arcane Circle",
            Shadow = "Smoke",
            Holy = "Holy Beams",
            Parchment = "Torn Parchment",
            Hammered = "Beaten Metal",
        }) do
            assert.truthy(names["Lustre " .. soft], soft)
            assert.truthy(names["Lustre " .. sharp], sharp)
        end
        for _, gone in ipairs({ "Claws", "Frost", "Leaves", "Nature", "Snowfall", "Hex" }) do
            assert.equals(nil, names["Lustre " .. gone])
        end
        for _, path in pairs(LSM:HashTable("background") or {}) do
            assert.equals(nil, string.find(path, "Lustre", 1, true))
        end
    end)

    it("knows the six that have light of their own", function()
        local lit = {}
        for _, texture in ipairs(boot().Media.TEXTURES) do
            if texture.lit then
                lit[#lit + 1] = texture.id
            end
        end
        assert.equals("gloss ingot matte satin soft velvet", table.concat(lit, " "))
    end)

    it('says neither "Bar", "Vault" nor "Daylight" in a name', function()
        local ns, LSM = boot()
        for file in pairs(ns.TextureManifest) do
            assert.truthy(file == "bar-smoke" or not string.find(file, "^bar%-"), file)
        end
        for name in pairs((ours(LSM))) do
            for _, word in ipairs({ "Bar", "Vault", "Daylight" }) do
                assert.equals(nil, string.find(name, word, 1, true))
            end
        end
    end)

    it("tells whether the player uses a texture of ours, in general or for one frame", function()
        assert.equals(false, boot({ general = { barTexture = "lsm:Somebody Else" } }).Media.InUse())
        assert.equals(true, boot({ general = { barTexture = "lsm:Lustre Fire (Tube)" } }).Media.InUse())
        for _, key in ipairs({ "barTexture", "barBack", "windowBar", "windowBack" }) do
            assert.equals(true, boot({ general = { [key] = "lsm:Lustre Fire" } }).Media.InUse())
        end
        local ns, _, session = boot()
        local dui = session.env.DaylightUI
        dui.Media = { SLOTS = { a = { scope = "UnitFrames", key = "player.media.health", kind = "bar" }, b = false } }
        dui.fake.addScope("UnitFrames", { player = { media = { health = "lsm:Lustre Tide" } } })
        assert.equals(true, ns.Media.InUse())
        dui.fake.playerSets("UnitFrames", "player.media.health", "general")
        assert.equals(false, ns.Media.InUse())
    end)

    it("reads the texture and the look out of a pick, and leaves every other pick alone", function()
        local Media = boot().Media
        assert.equals("lsm:Lustre Fire", Media.Flat("lsm:Lustre Fire (Tube)"))
        assert.equals("tube", Media.LookOf("lsm:Lustre Fire (Tube)").id)
        assert.equals("glass", Media.LookOf("lsm:Lustre Futhark Runes (Glass)").id)
        assert.equals("lsm:Lustre Fire", Media.Flat("lsm:Lustre Fire (Gone)")) -- a look we no longer have: flat
        assert.equals(nil, Media.LookOf("lsm:Lustre Fire (Gone)"))
        for _, value in ipairs({ "daylight", "general", "", "lsm:Lustre Fire", "lsm:Somebody Else (Tube)", 7, true }) do
            assert.equals(value, Media.Flat(value))
            assert.equals(nil, Media.LookOf(value))
        end
        assert.equals(nil, Media.Flat(nil))
    end)

    it("leaves a name another AddOn registered first alone", function()
        local theirs = "Interface\\AddOns\\Another\\fire.tga"
        local _, LSM = boot(nil, function(media)
            media:Register("statusbar", "Lustre Fire", theirs)
        end)
        assert.equals(theirs, LSM:Fetch("statusbar", "Lustre Fire"))
    end)

    it("does nothing without LibSharedMedia, and the page says so", function()
        local ns, _, session = boot({ noMedia = true })
        assert.truthy(ns.me)
        assert.equals(nil, ns.Media)
        local pages = session.env.DaylightUI.fake.modules.Lustre.options.pages
        assert.equals(false, pages[16].groups[1].items[1].hidden())
    end)
end)
