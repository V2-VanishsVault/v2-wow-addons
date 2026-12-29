-- PortraitRings.lua: which picture goes over which of DaylightUI's rings, the claim, and giving it back. Our ring is
-- drawn in slices over DaylightUI's, which is clear meanwhile. How it looks is only to be seen in the game.
local Daylight = dofile("tests/stubs/daylightui.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$" } }
local MEDIA = "Interface\\AddOns\\DaylightUI\\Media\\"

local function boot(saved, before, opts)
    opts = opts or {}
    opts.saved = { Lustre = saved or {} }
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    local env = session.env
    local made = {} -- every texture
    local create = env.CreateFrame
    local masks -- "none": a client without masks. "bad": one that loads no picture into them.
    env.CreateFrame = function(...)
        local frame = create(...)
        if masks == "none" then
            frame.CreateMaskTexture = false
        elseif masks == "bad" then
            local mask = frame.CreateMaskTexture
            frame.CreateMaskTexture = function(...)
                local out = mask(...)
                out.SetTexture = function()
                    return false
                end
                return out
            end
        end
        local texture = frame.CreateTexture
        frame.CreateTexture = function(...)
            made[#made + 1] = texture(...)
            return made[#made]
        end
        return frame
    end
    local function add(kind, file)
        local frame = env.CreateFrame("Frame", nil, env.UIParent)
        frame.ringFile = file and MEDIA .. file
        local ring = frame:CreateTexture(nil, "OVERLAY")
        ring:SetPoint("CENTER", frame, "CENTER", 0, 0)
        ring:SetSize(opts.size or 100, opts.size or 100)
        dui.fake.frames[kind] = dui.fake.frames[kind] or {}
        local portrait = { bandArt = frame:CreateTexture(nil, "OVERLAY", nil, 2) }
        portrait.bandArt:SetDrawLayer("OVERLAY", 2)
        table.insert(dui.fake.frames[kind], { frame = frame, parts = { ring = ring, portrait = portrait } })
        return ring, frame
    end
    local rings = { add = add, made = made }
    function rings.breakMasks(how)
        masks = how
    end
    if before then
        before(dui, rings)
    end
    local ns = session:load("Lustre")
    dui.fake.login()
    return ns, dui, rings
end

-- What shows over one of DaylightUI's rings: its slices from the bottom up, and the studs.
local function over(rings, ring)
    local slices, studs = {}, {}
    for _, tex in ipairs(rings.made) do
        local parent = tex:GetParent()
        local file = string.match(tex:GetTexture() or "", "([^\\]+)%.%a+$")
        if tex ~= ring and file and tex:IsShown() then
            if string.find(file, "^studs%-") and parent == ring:GetParent() then
                studs[#studs + 1] = tex
            elseif tex._gradient and parent:IsShown() and parent:GetParent() == ring:GetParent() then
                slices[#slices + 1] = tex
            end
        end
    end
    return slices, studs
end

local function nameOf(tex)
    return tex and string.match(tex:GetTexture() or "", "([^\\]+)%.%a+$")
end

local function clear(ring)
    return (select(4, ring:GetVertexColor())) == 0
end

local function near(want, got)
    assert.truthy(math.abs(want - got) < 0.002, want .. " expected, got " .. tostring(got))
end

describe("portrait rings", function()
    it("reads shape and width from DaylightUI's file names", function()
        local ns = boot()
        for name, want in pairs({
            ["portrait-band.png"] = "round normal",
            ["portrait-band-thin.png"] = "round thin",
            ["portrait-band-smooth.png"] = "round normal",
            ["portrait-square-band-thick-smooth.png"] = "square thick",
            ["portrait-angled-l-band.png"] = "angled normal",
            ["portrait-angled-r-band-thin.png"] = "angled-r thin",
            ["socket-ring-normal.png"] = "round normal",
            ["socket-angled-r-ring-thick.png"] = "angled-r thick",
        }) do
            local shape, width = ns.PortraitRings.Spot(MEDIA .. name)
            assert.equals(want, tostring(shape) .. " " .. tostring(width))
        end
        for _, name in ipairs({ "portrait-square-hole.png", "disc.png", "portrait-band-new.png", "" }) do
            assert.equals(nil, (ns.PortraitRings.Spot(MEDIA .. name)))
        end
        assert.equals(nil, ns.PortraitRings.Spot(nil))
    end)

    it("claims nothing and paints nothing until a style is picked", function()
        local ring
        local _, dui = boot({}, function(_, rings)
            ring = rings.add("unit", "portrait-band.png")
        end)
        assert.equals(0, #dui.fake.painters)
        assert.equals(nil, ring:GetTexture())
    end)

    it("dresses unit and party frames, turns the right-hand art, and colors flat rings only", function()
        local round, party, right, flat
        local ns, dui, rings = boot({ ring = "rope", ringColor = "color:azure:50" }, function(_, rings)
            round = rings.add("unit", "portrait-band.png")
            right = rings.add("unit", "portrait-angled-r-band-thick.png")
            flat = rings.add("unit", "portrait-square-hole.png")
            party = rings.add("party", "socket-square-ring-thin.png")
        end)
        assert.equals("ring-rope-round-normal", nameOf(over(rings, round)[1]))
        assert.equals("ring-rope-angled-thick", nameOf(over(rings, right)[1]))
        assert.equals(1, over(rings, right)[1]._texCoord[1])
        assert.equals("ring-rope-square-thin", nameOf(over(rings, party)[1]))
        assert.equals("portrait-square-hole", nameOf(over(rings, flat)[1]))
        for _, ring in ipairs({ round, right, flat, party }) do
            assert.equals(1, #over(rings, ring))
            assert.truthy(clear(ring))
            assert.equals(nil, ring:GetTexture()) -- never touched but for its color
        end
        assert.equals(true, dui.APIReport.Owned("unit", "ring"))
        assert.equals(nil, ns.ringsError)

        ns.Set("ring", "none")
        assert.equals(false, dui.APIReport.Owned("unit", "ring"))
        assert.equals(false, dui.APIReport.Owned("party", "ring"))
        for _, ring in ipairs({ round, right, flat, party }) do
            assert.equals(0, #over(rings, ring))
            assert.equals(false, clear(ring))
        end
        assert.truthy(dui.fake.repaints.unit >= 2)
    end)

    it("draws two to five colors in slices that meet, the first color on top", function()
        for n = 2, 5 do
            for _, size in ipairs({ 100, Harness.secret(100) }) do
                local stops, ring = {}, nil
                for i = 1, n do
                    stops[i] = { i / 10, 0.5, 0.5 }
                end
                local ns, _, rings = boot({ ring = "bevel" }, function(dui, rings)
                    dui.fake.general.accentStops = stops
                    ring = rings.add("unit", "portrait-band.png")
                end, { size = size })
                assert.equals(nil, ns.ringsError)
                local slices = over(rings, ring)
                assert.equals(n - 1, #slices)
                for i, slice in ipairs(slices) do
                    if i > 1 then -- each starts where the one below ends, in color and in the picture
                        near(slices[i - 1]._gradient[3][1], slice._gradient[2][1])
                        near((n + 1 - i) / 10, slice._gradient[2][1])
                        near(slices[i - 1]._texCoord[3], slice._texCoord[4])
                    end
                    assert.truthy(slice._gradient[2][1] > slice._gradient[3][1]) -- bottom, then top
                end
                assert.truthy(slices[n - 1]._texCoord[3] < 0.21 and slices[1]._texCoord[4] > 0.79)
            end
        end
    end)

    it("keeps the slices under DaylightUI's red threat band, at its frame's own level", function()
        local ring
        local _, _, rings = boot({ ring = "bevel" }, function(_, rings)
            ring = rings.add("unit", "portrait-band.png")
        end)
        local slice = over(rings, ring)[1]
        assert.equals("OVERLAY", slice._layer)
        assert.equals(ring:GetParent():GetFrameLevel(), slice:GetParent():GetFrameLevel())
        assert.equals(false, slice:GetParent():IsMouseEnabled())
    end)

    it("follows DaylightUI when it hides the ring, or swaps it for a flat one", function()
        local ring
        local _, dui, rings = boot({ ring = "studs" }, function(_, rings)
            ring = rings.add("unit", "portrait-band.png")
        end)
        local entry = dui.fake.frames.unit[1]
        assert.equals(1, #over(rings, ring))
        ring:Hide()
        dui.fake.paint("unit", entry.frame, entry.parts)
        assert.equals(0, #over(rings, ring))
        assert.equals(0, #select(2, over(rings, ring)))
        ring:Show()
        dui.fake.paint("unit", entry.frame, entry.parts)
        assert.equals(1, #over(rings, ring))

        local flat = entry.frame:CreateTexture(nil, "OVERLAY")
        flat:SetSize(100, 100)
        flat:SetTexture(MEDIA .. "disc.png")
        entry.parts.portrait.ringArt, entry.parts.portrait.flat = ring, flat
        entry.parts.ring, entry.frame.ringFile = flat, nil
        dui.fake.paint("unit", entry.frame, entry.parts)
        local slices, studs = over(rings, flat)
        assert.equals(0, #studs)
        for _, slice in ipairs(slices) do
            assert.equals("disc", nameOf(slice))
        end
        assert.equals(1, #slices)
    end)

    it("sets studs in each material over the red band, and lights only the tinted ones apart", function()
        local ring, right
        local ns, _, rings = boot({ ring = "studs" }, function(_, rings)
            ring = rings.add("unit", "portrait-band.png")
            right = rings.add("unit", "portrait-angled-r-band-thin.png")
        end)
        local style = ns.PortraitRings.STYLES[5]
        local material = style.options[1]
        assert.equals("studs", style.id)
        assert.equals("steel", material.get())
        for _, one in ipairs(material.choices()) do
            material.set(one.id)
            local slices, studs = over(rings, ring)
            assert.equals("ring-studbed-round-normal", nameOf(slices[1]))
            assert.equals("studs-" .. one.id .. "-round-normal", nameOf(studs[1]))
            assert.equals(3, select(2, studs[1]:GetDrawLayer()))
            assert.equals(one.id == "tint" and 2 or 1, #studs)
            assert.equals(one.id ~= "tint", style.options[2].hidden())
            local _, turned = over(rings, right)
            assert.equals("studs-" .. one.id .. "-angled-r-thin", nameOf(turned[1])) -- its own art: the light stays
        end
        ns.Set("studsColor", "color:azure:50")
        local _, studs = over(rings, ring)
        assert.equals("studs-gloss-round-normal", nameOf(studs[2]))
        assert.equals(ns.Tints.Stops("color:azure:50")[1][1], (studs[1]:GetVertexColor()))
        assert.equals(1, (studs[2]:GetVertexColor()))
        ns.Set("studs", "from-a-newer-version")
        assert.equals("steel", material.get())
        ns.Set("ring", "bevel")
        assert.equals(0, #select(2, over(rings, ring)))
        ns.Set("ring", "none")
        assert.equals(0, #over(rings, ring))
        assert.equals(nil, ns.ringsError)
    end)

    it("uses fewer studs on a small portrait, and none on a tiny one", function()
        for size, want in pairs({ [60] = "studs-steel-round-normal-s", [30] = false }) do
            local ring
            local _, _, rings = boot({ ring = "studs" }, function(_, rings)
                ring = rings.add("unit", "portrait-band.png")
            end, { size = size * 768 / 1440 })
            local slices, studs = over(rings, ring)
            assert.equals(1, #slices)
            assert.equals(want or nil, nameOf(studs[1]))
        end
    end)

    it("follows the accent, and does nothing when a repaint changed no color", function()
        local _, dui = boot({ ring = "gem" })
        local before = #dui.fake.painters
        dui.fake.fire("StyleChanged")
        assert.equals(before, #dui.fake.painters)
        dui.fake.general.accentStops = { { 0, 0, 1 }, { 1, 0, 0 } }
        dui.fake.fire("StyleChanged")
        assert.equals(before + 2, #dui.fake.painters)
    end)

    it("leaves a ring another plugin holds alone, and says so", function()
        local ring, party
        local ns, _, rings = boot({ ring = "twin" }, function(dui, rings)
            ring = rings.add("unit", "portrait-band.png")
            party = rings.add("party", "portrait-band.png")
            dui.API.For("Other").Paint("unit", function() end, { owns = { "ring" } })
        end)
        assert.equals(0, #over(rings, ring))
        assert.equals(false, clear(ring))
        assert.equals("ring-twin-round-normal", nameOf(over(rings, party)[1]))
        assert.equals(true, ns.PortraitRings.Taken())
        ns.Set("ring", "none")
        assert.equals(false, ns.PortraitRings.Taken())
    end)

    it("gives the claim back after an error, without raising it", function()
        local ring
        local ns, dui, rings = boot({ ring = "studs" }, function(_, rings)
            ring = rings.add("unit", "portrait-band.png")
        end)
        assert.equals(1, #over(rings, ring))
        ring.GetDrawLayer = function()
            error("changed")
        end
        local entry = dui.fake.frames.unit[1]
        dui.fake.paint("unit", entry.frame, entry.parts)
        assert.truthy(string.find(ns.ringsError, "changed", 1, true))
        assert.equals(false, ns.PortraitRings.ready)
        assert.equals(false, dui.APIReport.Owned("party", "ring"))
        assert.equals(false, clear(ring))
        local slices, studs = over(rings, ring)
        assert.equals(0, #slices + #studs)
        ns.Set("ring", "rope") -- off for the session
        assert.equals(false, dui.APIReport.Owned("unit", "ring"))
    end)

    it("draws the page's picture of every style, and DaylightUI's own from its file", function()
        local ns, dui, rings = boot()
        local picture = ns.PortraitRings.Picture(rings.add("unit"):GetParent(), 40)
        local function names()
            local out = {}
            for _, tex in ipairs(rings.made) do
                if tex:IsShown() and tex:GetParent():IsShown() and nameOf(tex) and not clear(tex) then
                    out[nameOf(tex)] = (out[nameOf(tex)] or 0) + 1
                end
            end
            return out
        end
        local stops = { { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }
        for _, style in ipairs(ns.PortraitRings.STYLES) do
            assert.truthy(style.label and style.desc)
            picture.Set(style, stops)
            local slices = style.id == "metal" and 1 or 2 -- a metal has one color of its own
            assert.equals(slices, names()["ring-" .. (style.art or style.id) .. "-round-normal"])
        end
        picture.Set(ns.PortraitRings.STYLES[5], stops, { studs = "tint", studsColor = { 1, 1, 0 } })
        local shown = names()
        assert.truthy(shown["studs-tint-round-normal"] or shown["studs-tint-round-normal-s"])
        picture.Set(nil)
        assert.equals(nil, names()["ring-studbed-round-normal"])
        assert.equals(0, #dui.fake.painters)
        assert.equals(nil, ns.ringsError)
    end)

    -- The pieces of the metal over a ring: its face and its brushing, shown or not.
    local function metal(rings, ring)
        local face, brush
        for _, tex in ipairs(rings.made) do
            local file = tex:GetTexture() or ""
            if tex:GetParent():GetParent() == ring:GetParent() then
                face = string.find(file, "\\metal\\", 1, true) and tex or face
                brush = string.find(file, "metal-brush", 1, true) and tex or brush
            end
        end
        return face, brush
    end
    local METAL = { ring = "metal", ringMetal = "radial-polished-gold" }

    it("lays a metal's face over every shape and width of ring, cut by the ring's own picture", function()
        for name, picture in pairs({
            ["portrait-band.png"] = "ring-bevel-round-normal",
            ["portrait-band-thin.png"] = "ring-bevel-round-thin",
            ["portrait-square-band-thick.png"] = "ring-bevel-square-thick",
            ["portrait-angled-l-band.png"] = "ring-bevel-angled-normal",
            ["portrait-angled-r-band.png"] = "ring-bevel-angled-normal",
        }) do
            local ring
            local ns, _, rings = boot(METAL, function(_, made)
                ring = made.add("unit", name)
            end)
            local slices = over(rings, ring)
            assert.equals(1, #slices)
            assert.equals(picture, nameOf(slices[1]))
            local mean = ns.Metal.Mean("radial-polished-gold")
            near(mean[1], slices[1]._gradient[2].r or slices[1]._gradient[2][1])
            local face, brush = metal(rings, ring)
            assert.equals("radial-polished-gold", nameOf(face))
            assert.equals(true, face:IsShown() and brush:IsShown())
            assert.equals(2, face:GetNumMaskTextures())
            -- Under DaylightUI's red at 2, over the bevel.
            local _, low = slices[1]:GetDrawLayer()
            local _, middle = face:GetDrawLayer()
            local _, high = brush:GetDrawLayer()
            assert.equals("-1 0 1", low .. " " .. middle .. " " .. high)
            -- The masks: the outer one smaller than the ring, the opening's larger, and turned with the right-hand art.
            local right = string.find(name, "angled-r", 1, true) ~= nil
            for i = 1, 2 do
                local mask = face:GetMaskTexture(i)
                assert.equals(picture, nameOf(mask))
                local l, r, top = mask._texCoord[1], mask._texCoord[2], mask._texCoord[3]
                assert.equals(right, l > r)
                assert.equals(i == 1, top < 0)
            end
            assert.equals(true, face._texCoord[1] < face._texCoord[2]) -- the light is never turned
            assert.equals(true, clear(ring))
            assert.equals(nil, ns.ringsError)
        end
    end)

    it("leaves the brushing out on a band with no room for hairs, and when the size is secret", function()
        for _, size in ipairs({ 24, Harness.secret(100) }) do
            local ring
            local ns, _, rings = boot(METAL, function(_, made)
                ring = made.add("unit", "portrait-band-thin.png")
            end, { size = size })
            local face, brush = metal(rings, ring)
            assert.equals(true, face:IsShown())
            assert.equals(false, brush ~= nil and brush:IsShown())
            assert.equals(nil, ns.ringsError)
        end
    end)

    it("changes the metal, and leaves it with another style and with None", function()
        local ring
        local ns, _, rings = boot(METAL, function(_, made)
            ring = made.add("unit", "portrait-band.png")
        end)
        ns.Set("ringMetal", "divine-ruby")
        local face, brush = metal(rings, ring)
        assert.equals("divine-ruby", nameOf(face))
        ns.Set("ringMetal", "a-metal-of-later") -- stays saved; the default shows
        assert.equals(ns.Metal.DEFAULT, nameOf(face))
        assert.equals("a-metal-of-later", ns.Get("ringMetal"))
        ns.Set("ring", "bevel")
        assert.equals(false, face:IsShown() or brush:IsShown())
        local _, step = over(rings, ring)[1]:GetDrawLayer()
        assert.equals(0, step)
        ns.Set("ring", "metal")
        assert.equals(true, face:IsShown())
        ns.Set("ring", "none")
        assert.equals(false, face:GetParent():IsShown())
        assert.equals(false, clear(ring))
    end)

    it("shows the bevel in the metal's color when a mask is missing or does not load", function()
        for _, broken in ipairs({ "none", "bad" }) do
            local ring
            local ns, _, rings = boot(METAL, function(_, made)
                ring = made.add("unit", "portrait-band.png")
                made.breakMasks(broken)
            end)
            local face = metal(rings, ring)
            assert.equals(false, face ~= nil and face:IsShown())
            assert.equals("ring-bevel-round-normal", nameOf(over(rings, ring)[1]))
            assert.equals(true, clear(ring))
            assert.equals(nil, ns.ringsError)
        end
    end)

    it("offers metals and gemstones apart, and keeps the finish when the metal changes", function()
        local ns = boot(METAL)
        local options = ns.PortraitRings.STYLES[6].options
        assert.equals(
            "Metal, Gemstone, Finish",
            options[1].label .. ", " .. options[2].label .. ", " .. options[3].label
        )
        local kinds = {}
        for _, one in ipairs(ns.Metal.Metals()) do
            kinds[one.id] = one.kind
        end
        for i, kind in ipairs({ "metal", "gem" }) do
            assert.truthy(#options[i].choices() > 0)
            for _, one in ipairs(options[i].choices()) do
                assert.equals(kind, kinds[one.id])
            end
        end
        local finish = options[3].get()
        options[2].set(options[2].choices()[1].id)
        assert.equals(options[2].choices()[1].id, options[1].get())
        assert.falsy(finish == ns.Get("ringMetal"))
        options[1].set("no such metal")
        assert.equals(options[2].choices()[1].id, options[1].get())
    end)

    it("keeps an unknown saved style, and shows DaylightUI's ring", function()
        local ns, dui = boot({ ring = "future" })
        assert.equals(0, #dui.fake.painters)
        assert.equals("future", ns.Get("ring"))
    end)
end)
