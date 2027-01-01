-- The Info Bar's icons and looks (InfoBar/Icons.lua, InfoBar/Looks.lua, ADR-0139): a name always gives something to
-- draw, the game's art only where the game has it, and a bar wears one look at a time.
local Daylight = dofile("tests/stubs/daylightui.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "Page%.lua$", "/InfoBar/Items/" } }

local function boot(opts)
    opts = opts or {}
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, {})
    local env = session.env
    env.C_Texture = env.C_Texture or {}
    env.C_Texture.GetAtlasInfo = function(atlas)
        if not opts.noAtlases then
            return { width = 32, height = 32, name = atlas }
        end
    end
    env.C_Item = env.C_Item or {}
    env.C_Item.GetItemIconByID = function(id)
        return not opts.noItems and id + 1000 or nil
    end
    env.C_Spell = env.C_Spell or {}
    env.C_Spell.GetSpellTexture = function(id)
        if not opts.noItems then
            return id + 1, id + 1
        end
    end
    env.GetPhysicalScreenSize = function()
        return 1920, opts.screen or 768
    end
    local ns = session:load("Lustre")
    return ns.InfoBar, env, dui, ns
end

-- The file on disk for a path as the game writes it, and whether the manifest has it.
local function ships(ns, path)
    local strip = string.match(path, "Textures\\infobar\\(look%-%a+%-[ab]%.blp)$")
    if strip then
        local found = io.open("addons/Lustre/Textures/infobar/" .. strip, "rb")
        if found then
            found:close()
        end
        return found ~= nil
    end
    local name = string.match(path, "Textures\\(.+)%.png$")
    name = name and string.gsub(name, "\\", "/")
    local file = name and io.open("addons/Lustre/Textures/" .. name .. ".png", "rb")
    if file then
        file:close()
    end
    return file ~= nil and ns.TextureManifest[name] ~= nil
end

describe("IB.Icon", function()
    it("gives a file we ship for every name in one color, for the caller to color", function()
        local IB, _, _, ns = boot()
        local names = IB.IconNames()
        assert.truthy(#names > 50)
        for _, name in ipairs(names) do
            local art = IB.Icon(name, "solid")
            assert.truthy(ships(ns, art.file), name)
            assert.equals(nil, art.color)
        end
    end)

    it("keeps the metal's color on the coins in one color, as they share one drawing", function()
        local IB = boot()
        local seen = {}
        for _, name in ipairs({ "gold", "silver", "copper" }) do
            local c = IB.Icon(name, "solid").solidColor
            seen[table.concat(c, ",")] = true
            assert.equals(nil, IB.Icon(name, "color").solidColor)
        end
        local count = 0
        for _ in pairs(seen) do
            count = count + 1
        end
        assert.equals(3, count)
        assert.equals(nil, IB.Icon("coin", "solid").solidColor) -- the player's color
    end)

    it("takes the game's picture in color, by reference only", function()
        local IB = boot()
        assert.equals("coin-silver", IB.Icon("silver", "color").atlas)
        assert.equals(7948, IB.Icon("hearthstone", "color").file)
        assert.equals("SpellIcon-256x256-Repair", IB.Icon("anvil", "color").atlas)
        assert.equals(1025, IB.Icon("sword", "color").file)
        assert.equals(8076, IB.Icon("strength", "color").file)
        assert.truthy(string.find(IB.Icon("gauge", "color").file, "gauge%-color%-32")) -- the game has none
    end)

    it("falls back to a drawing of ours where the game has no such picture", function()
        local IB, _, _, ns = boot({ noAtlases = true, noItems = true })
        for _, name in ipairs(IB.IconNames()) do
            local art = IB.Icon(name, "color")
            assert.equals(nil, art.atlas)
            if string.find(art.file, "Lustre", 1, true) then
                assert.truthy(ships(ns, art.file), name)
                -- A white drawing standing in for a color picture has a color to wear.
                assert.truthy(art.color or string.find(art.file, "-color-", 1, true), name)
            end
        end
        assert.truthy(string.find(IB.Icon("hearthstone", "color").file, "hearthstone%-color"))
    end)

    it("knows other names and spellings, and says nil to one it does not know", function()
        local IB = boot()
        assert.equals(IB.Icon("gauge", "solid").file, IB.Icon("FPS", "solid").file)
        assert.equals(IB.Icon("firstaid", "solid").file, IB.Icon("First Aid", "solid").file)
        assert.equals(IB.Icon("sword2h", "solid").file, IB.Icon("two-hand-sword", "solid").file)
        assert.equals(nil, IB.Icon("nothing-like-it", "color"))
        assert.equals(nil, IB.Icon(nil, "solid"))
    end)

    it("takes the large drawing only when the small one is too small", function()
        assert.truthy(string.find(boot().Icon("anvil", "solid", 20).file, "%-32%.png$"))
        assert.truthy(string.find(boot().Icon("anvil", "solid", 40).file, "%-64%.png$"))
        assert.truthy(string.find(boot({ screen = 2160 }).Icon("anvil", "solid", 20).file, "%-64%.png$"))
    end)
end)

describe("the Info Bar's pictures", function()
    it("are all asked for by name", function()
        local IB, _, _, ns = boot({ noAtlases = true, noItems = true })
        local asked = { [IB.SKY] = true, [ns.Texture("infobar/trim")] = true }
        for _, name in ipairs(IB.IconNames()) do
            for _, style in ipairs({ "solid", "color" }) do
                asked[IB.Icon(name, style, 16).file] = true
                asked[IB.Icon(name, style, 64).file] = true
            end
        end
        local seen = 0
        for name in pairs(ns.TextureManifest) do
            if string.find(name, "^infobar/") then
                seen = seen + 1
                assert.truthy(asked[ns.Texture(name)], name)
            end
        end
        assert.equals(168, seen)
    end)
end)

-- A bar of 800 x 25, and what Looks.lua drew on it.
local function bar(env, width, height)
    local frame = env.CreateFrame("Frame", nil, env.UIParent)
    frame:SetFrameLevel(5)
    local made = {}
    local create = env.CreateFrame
    env.CreateFrame = function(...)
        local one = create(...)
        one:SetSize(width, height) -- the stub does not work a size out from anchors
        one.textures = {}
        local make = one.CreateTexture
        function one.CreateTexture(...)
            one.textures[#one.textures + 1] = make(...)
            return one.textures[#one.textures]
        end
        made[#made + 1] = one
        return one
    end
    return frame, made
end

describe("IB.Look", function()
    -- What of the loop each strip shows: file, first and last pixel, place and length on the bar.
    local function strips(art)
        local out = {}
        for _, one in ipairs(art.textures) do
            local look, part = string.match(one:GetTexture(), "look%-(%a+)%-([ab])%.blp$")
            if part and one:IsShown() then
                local c = one._texCoord
                local flat = #c == 4
                local _, x, y = one:GetPoint(1)
                out[#out + 1] = {
                    look = look,
                    part = part,
                    from = c[1] * 2048,
                    to = (flat and c[2] or c[3]) * 2048,
                    top = flat and c[3] or c[2],
                    bottom = flat and c[4] or c[6],
                    at = flat and x or -y,
                    long = flat and one:GetWidth() or one:GetHeight(),
                    thick = flat and one:GetHeight() or one:GetWidth(),
                }
            end
        end
        return out
    end

    it("has every look of the list, with the art it needs", function()
        local IB, env, dui, ns = boot()
        assert.equals(14, #IB.LOOKS)
        assert.equals("daylight", IB.LOOKS[1].id)
        assert.truthy(ships(ns, IB.SKY))
        for i = 2, #IB.LOOKS do
            local frame, made = bar(env, 800, 25)
            IB.Look(frame, IB.LOOKS[i].id, {})
            assert.equals(1, #made)
            for _, texture in ipairs(made[1].textures) do
                assert.truthy(ships(ns, texture:GetTexture()), IB.LOOKS[i].id)
            end
        end
        assert.equals(0, #dui.fake.skins)
    end)

    it("wears one look at a time, and none after nil", function()
        local IB, env, dui = boot()
        local frame, made = bar(env, 800, 25)
        IB.Look(frame, "daylight")
        assert.equals(1, #dui.fake.skins)
        local box = dui.fake.skins[1].frame
        assert.is_true(box ~= frame) -- or it could not be hidden again
        IB.Look(frame, "rock")
        assert.is_false(box:IsShown())
        IB.Look(frame, "wood")
        assert.equals(2, #made) -- the box and one frame for all materials
        local first = strips(made[2])[1]
        assert.equals("wood", first and first.look)
        IB.Look(frame, "no such look")
        assert.is_true(box:IsShown())
        assert.is_false(made[2]:IsShown())
        IB.Look(frame, nil)
        assert.is_false(box:IsShown())
    end)

    it("lays both files one after the other, and repeats only after 2048 units", function()
        local IB, env = boot()
        local frame, made = bar(env, 2560, 32)
        IB.Look(frame, "metal", { id = "b1" })
        local got = strips(made[1])
        assert.equals(3, #got)
        assert.same(
            { look = "metal", part = "a", from = 0, to = 2048, top = 0, bottom = 1, at = 0, long = 1024, thick = 32 },
            got[1]
        )
        assert.same(
            { look = "metal", part = "b", from = 0, to = 2048, top = 0, bottom = 1, at = 1024, long = 1024, thick = 32 },
            got[2]
        )
        assert.same(
            { look = "metal", part = "a", from = 0, to = 1024, top = 0, bottom = 1, at = 2048, long = 512, thick = 32 },
            got[3]
        )
    end)

    it("shows a slice on a thin bar and grows on a thick one, never squeezed", function()
        local IB, env = boot()
        local frame, made = bar(env, 800, 24)
        IB.Look(frame, "metal")
        local thin = strips(made[1])[1]
        assert.equals(0.125, thin.top)
        assert.equals(0.875, thin.bottom)
        assert.equals(1600, thin.to) -- two pixels for a unit, as on a bar 32 thick
        made[1]:SetSize(800, 64)
        made[1]:GetScript("OnSizeChanged")(made[1])
        local thick = strips(made[1])[1]
        assert.equals(0, thick.top)
        assert.equals(800, thick.to)
    end)

    it("begins elsewhere in the loop on each bar", function()
        local IB, env = boot()
        local seen = {}
        for _, id in ipairs({ "b1", "b2", "b3", "b4" }) do
            local frame, made = bar(env, 300, 24)
            IB.Look(frame, "druid", { id = id })
            local first = strips(made[1])[1]
            local start = first.part .. math.floor(first.from)
            assert.equals(nil, seen[start])
            seen[start] = true
        end
    end)

    it("runs down an upright bar, with the picture's axes swapped", function()
        local IB, env = boot()
        local frame, made = bar(env, 32, 1400)
        IB.Look(frame, "metal", { upright = true })
        local got = strips(made[1])
        assert.equals(2, #got)
        assert.equals(1024, got[2].at)
        assert.equals(376, got[2].long)
        assert.equals(32, got[2].thick)
        -- Upper left, lower left, upper right, lower right: down the bar is along the strip.
        assert.same({ 0, 0, 1, 0, 0, 1, 1, 1 }, made[1].textures[#made[1].textures - 1]._texCoord)
    end)

    it("follows a new size, hides what is left over, and leaves a size it cannot use alone", function()
        local IB, env = boot()
        local frame, made = bar(env, 2000, 32)
        IB.Look(frame, "metal")
        assert.equals(2, #strips(made[1]))
        made[1]:SetSize(400, 32)
        made[1]:GetScript("OnSizeChanged")(made[1])
        assert.equals(1, #strips(made[1]))
        made[1]:SetSize(400, 0)
        made[1]:GetScript("OnSizeChanged")(made[1])
        assert.equals(400, strips(made[1])[1].long)
    end)

    it("lies under what is on the bar", function()
        local IB, env = boot()
        local frame, made = bar(env, 800, 25)
        IB.Look(frame, "rock")
        assert.truthy(made[1]:GetFrameLevel() < frame:GetFrameLevel())
    end)

    it("has the frame colors of the sheet they were judged on", function()
        local function colors(path)
            local file = assert(io.open(path))
            local out = {}
            for id, color in string.gmatch(file:read("*a"), "\n%s+(%a+) ?[=:] (0x%x+),") do
                out[id] = color
            end
            file:close()
            return out
        end
        local ours = colors("addons/Lustre/InfoBar/Looks.lua")
        assert.equals("0x6e6a64", ours.rock)
        assert.same(ours, colors("scripts/info-bar-look-sheet.ts"))
    end)
end)
