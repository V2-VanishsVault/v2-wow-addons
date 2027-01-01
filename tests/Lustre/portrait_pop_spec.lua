-- PortraitPop.lua: 3D portraits that step out of the frame. What is made, where it is cut, that it goes with
-- DaylightUI's model, and that off takes all of it back. Nothing here draws: whether both halves are seen over
-- DaylightUI's disc, whether a line shows between them and how the figure looks, only the game shows. The levels,
-- anchors, units and alphas checked here are what we think the drawing hangs on.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Portraits = dofile("tests/stubs/portraits.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$" } }

-- DaylightUI's side, written from what its functions do: SetModel, FollowModels and LayoutPortrait, and a repaint.
local function boot(saved, opts)
    opts = opts or {}
    opts.saved = { Lustre = saved or {} }
    local session = Harness.new(CORE)
    local dui = Daylight.install(session, opts)
    local world = Portraits.install(session, dui)
    local env = session.env
    local models = {}
    local create = env.CreateFrame
    env.CreateFrame = function(kind, ...)
        local frame = create(kind, ...)
        if kind == "PlayerModel" then
            models[#models + 1] = frame
            -- As the owner's report says of the game: a model that is not seen takes no unit.
            local set = frame.SetUnit
            frame.SetUnit = function(self, unit)
                self.asked = (self.asked or 0) + 1
                return self:IsVisible() and set(self, unit)
            end
        end
        return frame
    end
    session.world.noModel = {}
    local UF = { MODEL_CLOSER = 0.92, MODEL_TURN = 0.45, calls = 0 }
    function UF.SetModel(model, unit)
        UF.calls = UF.calls + 1
        local who = not UF.hidden and "guid-" .. unit or nil -- hidden: the GUID is secret
        if who == nil or who ~= model.wearer then
            model:ClearModel()
            model.wearer = who
        end
        return model:SetUnit(unit)
    end
    function UF.FollowModels(frame)
        local p = frame.portrait
        if p and p.model:IsShown() then
            p.model:SetAlpha(UF.alpha or 1)
        end
    end
    function UF.LayoutPortrait(frame, size)
        frame.portrait:SetSize(size, size)
        frame.portrait.model:SetSize(size * 0.7, size * 0.7)
    end
    function UF.UpdatePortrait(frame)
        local model = frame.portrait.model
        model:Show()
        if UF.SetModel(model, frame.unitToken) then
            frame.portrait.rim:Show()
            model:SetPortraitZoom(1)
            model:SetCamDistanceScale(0.92)
            model:SetFacing(frame.spec.slant == "left" and -0.45 or 0)
            UF.FollowModels(frame)
            return
        end
        model:Hide()
    end
    if not dui.fake.modules.UnitFrames then
        dui.fake.addScope("UnitFrames")
    end
    dui.fake.modules.UnitFrames.ns = { UF = UF }
    if opts.broken then
        UF[opts.broken] = nil
    end
    local game = { world = world, UF = UF, models = models, session = session, dui = dui }
    function game.frame(unit, slant, test)
        local frame = world.frame("unit", unit, { width = 100 })
        local p = frame.portrait
        frame.test = test
        frame.spec, frame.unitToken = { unit = unit, slant = slant }, unit
        p.rim = p:CreateTexture()
        p.rim:SetTexture("rim")
        p.rim:SetSize(80, 80)
        p.rim:Hide()
        p.vignette, p.vignetteMask = p:CreateTexture(), p:CreateMaskTexture()
        p.vignette:SetTexture("vignette")
        p.vignette:SetSize(80, 80)
        p.vignetteMask:SetTexture("disc")
        p.vignetteMask:SetSize(80, 80)
        p.model = env.CreateFrame("PlayerModel", nil, p)
        p.model:SetSize(70, 70)
        p.model:SetPoint("CENTER", p, "CENTER", 0, 0)
        UF.UpdatePortrait(frame)
        world.paint(frame)
        return frame
    end
    -- Ours on a frame: lower, upper. Only the shown ones.
    function game.ours(frame)
        local out = {}
        for _, model in ipairs(models) do
            local part = model:GetParent()
            local root = part ~= frame.portrait and part:GetParent()
            if root and root:GetParent() == frame.portrait and model:IsVisible() then
                out[#out + 1] = model
            end
        end
        return out[1], out[2], #out
    end
    game.ns = session:load("Lustre")
    dui.fake.login()
    return game
end

local function points(frame)
    local out = {}
    for _, p in ipairs(frame._points) do
        out[p[1]] = p
    end
    return out
end

describe("3D portraits that step out of the frame", function()
    it("makes, hooks and hides nothing until a size is picked", function()
        local game = boot()
        local frame = game.frame("player")
        assert.equals(0, game.dui.fake.lookHooks(true))
        assert.equals(1, #game.models)
        assert.equals(1, frame.portrait.model:GetAlpha())
    end)

    it("draws the figure twice alike, one part below the ring and one above it", function()
        local game = boot({ portraitPop = "50" })
        local frame = game.frame("player")
        local p = frame.portrait
        local lower, upper, count = game.ours(frame)
        assert.equals(2, count)
        assert.equals(0, p.model:GetAlpha()) -- DaylightUI's rests, and is still shown
        assert.truthy(p.model:IsShown())
        for _, model in ipairs({ lower, upper }) do
            assert.equals("player", model._unit)
            assert.equals(1, model._zoom)
            assert.truthy(model:GetParent():DoesClipChildren())
            -- The frame grows with the camera's distance, so the figure is 1.5 times as large.
            local grown = (model:GetWidth() / p.model:GetWidth()) / (model._camera / 0.92)
            assert.truthy(math.abs(grown - 1.5) < 0.001)
            assert.same({ 0, 0 }, model._animation)
        end
        assert.equals(lower:GetWidth(), upper:GetWidth())
        assert.same(points(lower).CENTER, points(upper).CENTER)
        assert.truthy(points(upper).CENTER[5] > 0)
        local level = p:GetFrameLevel()
        assert.truthy(lower:GetFrameLevel() < level + 2)
        assert.truthy(upper:GetFrameLevel() > level + 3)
        assert.truthy(upper:GetFrameLevel() < level + 6)
        -- The upper part starts at the middle; the lower one ends there and keeps to DaylightUI's box.
        local top = points(upper:GetParent())
        assert.equals(p, top.BOTTOMLEFT[2])
        assert.equals("CENTER", top.BOTTOMLEFT[3])
        assert.equals(0, top.BOTTOMLEFT[5])
        assert.truthy(top.TOPRIGHT[5] > p:GetHeight() / 2)
        local box = points(lower:GetParent()).BOTTOMLEFT[2]
        assert.same({ p.model:GetSize() }, { box:GetSize() })
        assert.equals("RIGHT", points(lower:GetParent()).TOPRIGHT[3])
        assert.equals(nil, game.ns.popError)
    end)

    it("turns as DaylightUI's model does on a frame that faces left", function()
        local game = boot({ portraitPop = "25" })
        local lower, upper = game.ours(game.frame("target", "left"))
        assert.equals(-0.45, lower._facing)
        assert.equals(-0.45, upper._facing)
        assert.equals(0, (game.ours(game.frame("focus")))._facing)
    end)

    it("takes another unit, and goes away where the game has no model", function()
        local game = boot({ portraitPop = "50" })
        local frame = game.frame("target")
        frame.unitToken = "boss1"
        game.UF.UpdatePortrait(frame)
        local lower, upper = game.ours(frame)
        assert.equals("boss1", lower._unit)
        assert.equals("boss1", upper._unit)
        game.session.world.noModel.party1 = true
        frame.unitToken = "party1"
        game.UF.UpdatePortrait(frame)
        assert.equals(nil, (game.ours(frame)))
        assert.equals(1, frame.portrait.model:GetAlpha())
        frame.unitToken = "target"
        game.UF.UpdatePortrait(frame)
        assert.truthy(game.ours(frame))
        frame.portrait.model:Hide() -- an icon instead
        assert.equals(nil, (game.ours(frame)))
    end)

    it("starts both animations together, again after loading or an end, never at a refresh", function()
        local game = boot({ portraitPop = "50" })
        local frame = game.frame("player")
        local lower, upper = game.ours(frame)
        assert.equals(1, lower._animations)
        game.UF.UpdatePortrait(frame)
        assert.equals(1, lower._animations)
        lower._camera = 9
        game.session:script(lower, "OnModelLoaded")
        assert.truthy(lower._camera < 2)
        assert.equals(2, lower._animations)
        game.session:script(upper, "OnAnimFinished") -- at once: an animation without a length
        assert.equals(2, upper._animations)
        game.world.now = game.world.now + 3
        game.session:script(upper, "OnAnimFinished")
        assert.equals(3, lower._animations)
        assert.equals(3, upper._animations)
    end)

    it("starts both together each time for a unit that is secret: its model loads anew", function()
        local game = boot({ portraitPop = "50" })
        game.UF.hidden = true
        local frame = game.frame("target")
        local lower, upper = game.ours(frame)
        game.UF.UpdatePortrait(frame)
        assert.equals(2, lower._animations)
        assert.equals(2, upper._animations)
    end)

    it("fades with the frame, also by a secret alpha", function()
        local game = boot({ portraitPop = "50" })
        local frame = game.frame("target")
        local lower, upper = game.ours(frame)
        game.UF.alpha = 0.4
        game.UF.FollowModels(frame)
        assert.equals(0.4, lower:GetAlpha())
        assert.equals(0.4, upper:GetAlpha())
        assert.equals(0, frame.portrait.model:GetAlpha())
        game.UF.alpha = Harness.secret(0.3)
        game.UF.FollowModels(frame)
        assert.equals(nil, game.ns.popError)
        assert.equals(0, frame.portrait.model:GetAlpha())
    end)

    it("follows a new size, and stays inside without a frame round it", function()
        local game = boot({ portraitPop = "50" })
        local frame = game.frame("player")
        local lower = game.ours(frame)
        local was = lower:GetWidth()
        game.UF.LayoutPortrait(frame, 200)
        assert.equals(was * 2, lower:GetWidth())
        frame.portrait.bare = true
        game.UF.LayoutPortrait(frame, 200)
        assert.equals(nil, (game.ours(frame)))
        assert.equals(1, frame.portrait.model:GetAlpha())
    end)

    it("reaches over the border of a square and of a wide portrait", function()
        local game = boot({ portraitPop = "50" })
        local frame = game.frame("player")
        local p = frame.portrait
        p.shapeArt, p.maskW, p.maskH = "square", 80, 80
        game.UF.LayoutPortrait(frame, 100)
        local _, upper = game.ours(frame)
        local square = points(upper:GetParent()).TOPRIGHT[4]
        assert.truthy(math.abs(square - 0.95 * 0.886 * 50) < 0.001)
        p.maskW = 110
        game.UF.LayoutPortrait(frame, 100)
        assert.truthy(math.abs(points(upper:GetParent()).TOPRIGHT[4] - square - 15) < 0.001)
    end)

    it("shows only on the frames picked, and changes size at once", function()
        local game = boot({ portraitPop = "50", portraitPopOn = { target = false } })
        local player, target, pet = game.frame("player"), game.frame("target"), game.frame("pet")
        assert.truthy(game.ours(player))
        assert.equals(nil, (game.ours(target)))
        assert.truthy(game.ours(pet))
        game.ns.Set("portraitPopOn.target", true)
        assert.truthy(game.ours(target))
        game.ns.Set("portraitPopOn.others", false)
        assert.equals(nil, (game.ours(pet)))
        local lower = game.ours(player)
        local was = lower:GetWidth()
        game.ns.Set("portraitPop", "75")
        assert.truthy(lower:GetWidth() > was)
    end)

    it("gives all back when it is switched off, and takes the same frames the next time", function()
        local game = boot({ portraitPop = "50" })
        local frame = game.frame("player")
        local made = #game.models
        game.ns.Set("portraitPop", "off")
        assert.equals(nil, (game.ours(frame)))
        assert.equals(1, frame.portrait.model:GetAlpha())
        assert.equals(0, game.dui.fake.lookHooks())
        for _, painter in ipairs(game.world.painters) do
            assert.truthy(painter.dead)
        end
        game.UF.UpdatePortrait(frame)
        assert.equals(nil, (game.ours(frame)))
        game.ns.Set("portraitPop", "25")
        assert.truthy(game.ours(frame))
        assert.equals(made, #game.models)
    end)

    it("keeps the page's figure at the alpha of the page, which fades in after it is drawn", function()
        local game = boot()
        game.UF.FollowModels = function(frame)
            frame.portrait.model:SetAlpha(game.UF.alpha)
        end
        game.UF.alpha = 0 -- as DaylightUI's window opens
        local picture = game.ns.PortraitPop.Picture(game.session.env.UIParent, 96)
        game.session:script(picture.figure, "OnUpdate", 0.01) -- before anything is drawn in it
        picture.Set(game.ns.PortraitPop.SIZES[3])
        assert.equals(2, #game.models)
        assert.equals(0, game.models[1]:GetAlpha())
        game.UF.alpha = 1
        game.session:script(picture.figure, "OnUpdate", 0.01)
        assert.equals(1, game.models[1]:GetAlpha())
        assert.equals(1, game.models[2]:GetAlpha())
        assert.equals(nil, game.ns.popError)
    end)

    it("puts the lower part over the portrait's dark disc, and under images and ring", function()
        local game = boot({ portraitPop = "25" })
        local frame = game.frame("player")
        local lower = game.ours(frame)
        local level = frame.portrait:GetFrameLevel()
        -- The frame that cuts, too: the game may draw all that is in it at its level.
        for _, one in ipairs({ lower, lower:GetParent() }) do
            assert.truthy(one:GetFrameLevel() > level)
            assert.truthy(one:GetFrameLevel() < level + 2)
        end
    end)

    it("has its levels from the start, also on a frame that is hidden", function()
        local game = boot()
        local frame = game.frame("target")
        frame:Hide()
        game.ns.Set("portraitPop", "25")
        -- DaylightUI notes the distances now and keeps to them from then on.
        local level = frame.portrait:GetFrameLevel()
        local lower, upper = game.models[2], game.models[3]
        assert.equals(level, lower:GetParent():GetParent():GetFrameLevel())
        assert.equals(level + 1, lower:GetParent():GetFrameLevel())
        assert.equals(level + 1, lower:GetFrameLevel())
        assert.equals(level + 4, upper:GetParent():GetFrameLevel())
        assert.equals(level + 4, upper:GetFrameLevel())
    end)

    it("hangs on a plain frame of ours, where an angled portrait has its model", function()
        local game = boot({ portraitPop = "25" })
        local frame = game.frame("player")
        local p = frame.portrait
        p.model:SetPoint("CENTER", p, "CENTER", -6, 0)
        game.UF.LayoutPortrait(frame, 120)
        local lower, upper = game.ours(frame)
        local box = points(lower:GetParent()).BOTTOMLEFT[2]
        assert.equals("Frame", box:GetObjectType())
        assert.same({ "CENTER", p, "CENTER", -6, 0 }, points(box).CENTER)
        assert.same({ 84, 84 }, { box:GetSize() })
        for _, model in ipairs({ lower, upper }) do
            assert.equals(box, points(model).CENTER[2])
        end
    end)

    it("empties DaylightUI's model meanwhile, and gives the figure back as it was", function()
        local game = boot({ portraitPop = "25" })
        local frame = game.frame("target", "left")
        local own = frame.portrait.model
        assert.equals(nil, own._unit)
        assert.truthy(own:IsShown())
        game.UF.UpdatePortrait(frame) -- DaylightUI fills it at each refresh
        assert.equals(nil, own._unit)
        own._zoom, own._camera, own._facing = nil, nil, nil
        game.ns.Set("portraitPop", "off")
        assert.equals("target", own._unit)
        assert.equals(1, own._zoom)
        assert.equals(0.92, own._camera)
        assert.equals(-0.45, own._facing)
        assert.equals(1, own:GetAlpha())
    end)

    it("gives it back when the frame is seen again, if it was hidden at the switch", function()
        local game = boot({ portraitPop = "25" })
        local frame = game.frame("target")
        local own = frame.portrait.model
        frame:Hide()
        game.ns.Set("portraitPop", "off")
        frame:Show()
        assert.equals("target", own._unit)
        assert.equals(nil, (game.ours(frame)))
        assert.equals(nil, game.ns.popError)
    end)

    it("gives it back after an error of ours", function()
        local game = boot({ portraitPop = "25" })
        local frame, hidden = game.frame("player"), game.frame("target")
        hidden:Hide()
        frame.portrait.GetHeight = function()
            error("broken on purpose")
        end
        game.UF.LayoutPortrait(frame, 100)
        assert.truthy(game.ns.popError)
        assert.equals("player", frame.portrait.model._unit)
        assert.equals(1, frame.portrait.model:GetAlpha())
        hidden:Show()
        assert.equals("target", hidden.portrait.model._unit)
    end)

    it("asks no model for a unit while the frame is hidden, and does it when it is seen", function()
        local game = boot({ portraitPop = "25" })
        local frame = game.frame("target")
        local lower, upper = game.ours(frame)
        local asked = lower.asked + upper.asked
        frame:Hide()
        game.ns.Set("portraitPop", "50")
        assert.equals(asked, lower.asked + upper.asked)
        frame:Show()
        assert.equals(lower, (game.ours(frame)))
        assert.equals("target", upper._unit)
        assert.equals(nil, frame.portrait.model._unit)
    end)

    it("follows the page's fade on a sample, with a script only there and only while it is seen", function()
        local game = boot({ portraitPop = "25" })
        game.UF.alpha = 0.05 -- as DaylightUI's window opens
        local frame = game.frame("player", nil, {})
        local lower, upper = game.ours(frame)
        local root = lower:GetParent():GetParent()
        assert.equals(0.05, lower:GetAlpha())
        game.UF.alpha = 1
        game.session:script(root, "OnUpdate", 0.01)
        assert.equals(1, lower:GetAlpha())
        assert.equals(1, upper:GetAlpha())
        assert.equals(0, frame.portrait.model:GetAlpha())
        frame.portrait.model:Hide()
        assert.equals(false, root:IsShown())
        local real = game.ours(game.frame("target"))
        assert.equals(nil, real:GetParent():GetParent():GetScript("OnUpdate"))
    end)

    it("leaves a sample's figure alone when the page is drawn again, and loads anew when it opens", function()
        local game = boot({ portraitPop = "25" })
        local frame = game.frame("player", nil, {})
        local lower, upper = game.ours(frame)
        local function redraw()
            game.UF.LayoutPortrait(frame, 100)
            game.UF.UpdatePortrait(frame)
        end
        redraw() -- in the same moment: still loading
        assert.equals(1, lower.asked)
        game.world.now = game.world.now + 1
        redraw() -- it never said that it was loaded
        assert.equals(2, lower.asked)
        game.session:script(lower, "OnModelLoaded")
        game.session:script(upper, "OnModelLoaded")
        for _ = 1, 4 do
            game.world.now = game.world.now + 1
            redraw()
        end
        assert.equals(2, lower.asked)
        assert.equals(2, upper.asked)
        assert.equals(lower, (game.ours(frame)))
        frame:Hide()
        frame:Show() -- the game drops the figure of a hidden model: it is asked for without a redraw of the page
        assert.equals(3, lower.asked)
        assert.equals(3, upper.asked)
        redraw()
        assert.equals(3, lower.asked)
        local real = game.frame("target")
        game.UF.UpdatePortrait(real)
        assert.equals(2, (game.ours(real)).asked) -- a real frame: each time DaylightUI does
    end)

    it("shows the normal figure in the page's picture at Off, and both parts again after it", function()
        local game = boot()
        local picture = game.ns.PortraitPop.Picture(game.session.env.UIParent, 96)
        local SIZES = game.ns.PortraitPop.SIZES
        picture.Set(SIZES[2])
        local lower, upper = game.models[1], game.models[2]
        local started = upper._animations
        picture.Set(SIZES[1])
        assert.truthy(lower:IsVisible())
        assert.equals("player", lower._unit)
        assert.falsy(upper:IsVisible())
        assert.equals("TOPRIGHT", points(lower:GetParent()).TOPRIGHT[3]) -- all of it, not the half
        picture.Set(SIZES[2])
        assert.truthy(lower:IsVisible() and upper:IsVisible())
        assert.truthy(upper._animations > started) -- it rested meanwhile: both start together
        assert.equals(nil, game.ns.popError)
    end)

    it("shows it when it is first drawn at Off, or while the page is hidden", function()
        local game = boot()
        local page = game.session.env.CreateFrame("Frame", nil, game.session.env.UIParent)
        page:Hide()
        local picture = game.ns.PortraitPop.Picture(page, 96)
        picture.Set(game.ns.PortraitPop.SIZES[1])
        page:Show()
        assert.truthy(game.models[1]:IsVisible())
        assert.equals("player", game.models[1]._unit)
        assert.equals(nil, game.ns.popError)
    end)

    it("loads the page's figure again when it is seen again, and not at each redraw", function()
        local game = boot()
        local picture = game.ns.PortraitPop.Picture(game.session.env.UIParent, 96)
        local size = game.ns.PortraitPop.SIZES[2]
        picture.Set(size)
        local lower, upper = game.models[1], game.models[2]
        game.session:script(lower, "OnModelLoaded")
        game.session:script(upper, "OnModelLoaded")
        game.world.now = game.world.now + 1
        picture.Set(size)
        assert.equals(1, lower.asked)
        picture:Hide()
        picture:Show()
        assert.equals(2, lower.asked)
        assert.equals(2, upper.asked)
        assert.equals(nil, game.ns.popError)
    end)

    it("has a dark disc in the page's picture, where DaylightUI's portrait has its own", function()
        local game = boot()
        local made = {}
        local create = game.session.env.CreateFrame
        game.session.env.CreateFrame = function(...)
            local frame = create(...)
            local texture = frame.CreateTexture
            frame.CreateTexture = function(self, ...)
                local tex = texture(self, ...)
                made[#made + 1] = tex
                return tex
            end
            return frame
        end
        local picture = game.ns.PortraitPop.Picture(game.session.env.UIParent, 96)
        picture.Set(game.ns.PortraitPop.SIZES[2])
        local disc
        for _, tex in ipairs(made) do
            if string.find(tostring(tex:GetTexture()), "metal-disc", 1, true) then
                disc = tex
            end
        end
        assert.truthy(disc and disc:IsVisible())
        assert.equals(1, select(4, disc:GetVertexColor()))
        local root = game.models[1]:GetParent():GetParent()
        assert.equals(root:GetParent(), picture.figure)
        assert.equals(picture.figure:GetParent(), disc:GetParent())
        assert.equals(disc:GetParent():GetFrameLevel() + 1, game.models[1]:GetParent():GetFrameLevel())
    end)

    it("stands down with a DaylightUI that lacks what it needs", function()
        local game = boot({ portraitPop = "50" }, { broken = "FollowModels" })
        assert.equals(false, game.ns.PortraitPop.ready)
        assert.equals(0, game.dui.fake.lookHooks(true))
    end)
end)
