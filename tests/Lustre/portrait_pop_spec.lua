-- PortraitPop.lua: 3D portraits that step out of the frame. What is made, where it is cut, that it goes with
-- DaylightUI's model, and that off takes all of it back. Whether the line between the two models is seen, and how the
-- figure looks, only the game shows.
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
    function game.frame(unit, slant)
        local frame = world.frame("unit", unit, { width = 100 })
        local p = frame.portrait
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
        assert.equals(p.model, points(lower:GetParent()).BOTTOMLEFT[2])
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
        game.session:script(picture, "OnUpdate", 0.01) -- before anything is drawn in it
        picture.Set(game.ns.PortraitPop.SIZES[3])
        assert.equals(2, #game.models)
        assert.equals(0, game.models[1]:GetAlpha())
        game.UF.alpha = 1
        game.session:script(picture, "OnUpdate", 0.01)
        assert.equals(1, game.models[1]:GetAlpha())
        assert.equals(1, game.models[2]:GetAlpha())
        assert.equals(nil, game.ns.popError)
    end)

    it("stands down with a DaylightUI that lacks what it needs", function()
        local game = boot({ portraitPop = "50" }, { broken = "FollowModels" })
        assert.equals(false, game.ns.PortraitPop.ready)
        assert.equals(0, game.dui.fake.lookHooks(true))
    end)
end)
