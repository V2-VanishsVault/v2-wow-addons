-- The portraits and the dragon on tooltips (Tooltips/Portraits.lua): what is drawn for whom, when a 3D portrait is
-- loaded and when it is left alone, that nothing old stays, and that off means off. How it looks is judged in the game.
local Card = dofile("tests/stubs/tooltipcard.lua")
local Daylight = dofile("tests/stubs/daylightui.lua")

local ICON = "class-icon"

local function boot(saved)
    saved = saved or {}
    saved.on = saved.on ~= false
    saved.bars = false
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, models = {}, textures = {} }
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    world.classBase = { mouseover = "MAGE", target = "MAGE", player = "MAGE" }
    world.classifications = {}
    world.guids = { mouseover = "Player-1", target = "Creature-1" }
    local create = env.CreateFrame
    env.CreateFrame = function(kind, ...)
        local frame = create(kind, ...)
        if kind == "PlayerModel" then
            it.models[#it.models + 1] = frame
        end
        local make = frame.CreateTexture
        frame.CreateTexture = function(...)
            it.textures[#it.textures + 1] = make(...)
            return it.textures[#it.textures]
        end
        return frame
    end
    it.dui = Daylight.install(session, { saved = { Lustre = { tooltips = saved } } })
    it.Panel = Card.install(env, it.dui)
    it.player = { mouseover = true, player = true }
    env.UnitIsPlayer = function(unit)
        return it.player[unit] or false
    end
    it.ns = session:load("Lustre")
    it.dui.fake.login()
    env.GameTooltip:Show()
    env.GameTooltip.GetLeftLine = function() end
    env.GameTooltip.GetPrimaryTooltipData = function()
        return it.data
    end
    env.GameTooltip.IsObjectType = function(_, kind)
        return kind == "GameTooltip"
    end

    -- A tooltip about a unit, as DaylightUI builds it. word: the kind of card. noIcon: its row Portraits is off.
    function it.hover(unit, tip, noIcon)
        local player = it.player[unit]
        it.panel = Card.build(it.dui, it.Panel, tip or env.GameTooltip, { kind = "unit", unit = unit }, function(p)
            p.kind = player and "unit" or "mob"
            local spec = { title = "Somebody", iconSize = player and 38 or 36 }
            if not noIcon then
                spec[player and "icon" or "portrait"] = player and ICON or unit
            end
            it.spec = spec
            it.Panel.Header(p, spec)
        end)
        return it.panel
    end
    function it.item(tip)
        return Card.build(it.dui, it.Panel, tip or env.GameTooltip, { kind = "item", link = "item:1" }, function(p)
            p.kind = "item"
            it.Panel.Header(p, { icon = 5, iconSize = 36, title = "A thing" })
        end)
    end
    -- Every texture of ours that is seen: its own frame and all above it are shown.
    function it.find(test)
        for _, texture in ipairs(it.textures) do
            if test(texture) and texture:IsVisible() then
                return texture
            end
        end
    end
    function it.face()
        return it.find(function(region)
            return region._portrait and region._square and region:GetParent() ~= it.panel.items[1].icon
        end)
    end
    function it.dragon(layer)
        return it.find(function(region)
            return tostring(region.GetTexture and region:GetTexture()):find("drake%-corner" .. (layer or "%."))
        end)
    end
    function it.units()
        local count = 0
        for _, model in ipairs(it.models) do
            count = count + (model._units or 0)
        end
        return count
    end
    function it.came(i)
        session:script(it.models[i or 1], "OnModelLoaded")
    end
    return it
end

local function fine(it)
    assert.are.same({}, it.seen)
    assert.equals(nil, it.ns.tooltipPortraitsError)
end

describe("The portrait in the corner of a tooltip", function()
    it("lies over the class icon of a player, and is larger", function()
        local it = boot()
        local card = it.hover("mouseover")
        local icon = card.items[1].icon
        assert.equals("mouseover", it.face()._portrait)
        assert.truthy(it.face():GetParent():GetFrameLevel() > icon:GetFrameLevel())
        assert.equals(46, icon:GetWidth()) -- 38 at 1.2
        assert.equals(38, it.spec.iconSize) -- DaylightUI's own table is as it was
        assert.equals(0, #it.models)
        fine(it)
    end)

    it("stays DaylightUI's for the class icon, somebody far away, a creature, and without its picture", function()
        local it = boot({ playerCorner = "icon" })
        it.hover("mouseover")
        assert.equals(nil, it.face())
        it = boot()
        it.world.unseen = { mouseover = true }
        it.hover("mouseover")
        assert.equals(nil, it.face())
        it.hover("target")
        assert.equals(nil, it.face())
        it.world.unseen = nil
        it.hover("mouseover", nil, true)
        assert.equals(nil, it.face())
        fine(it)
    end)

    it("goes when the card turns into an item", function()
        local it = boot()
        it.world.classifications.target = "elite"
        it.hover("mouseover")
        it.item()
        assert.equals(nil, it.face())
        it.hover("target")
        assert.truthy(it.dragon())
        it.item()
        assert.equals(nil, it.dragon())
        fine(it)
    end)

    it("changes the size on the cards of players and creatures alone", function()
        local it = boot({ cornerSize = 2 })
        assert.equals(72, it.hover("target").items[1].icon:GetWidth())
        assert.equals(36, it.item().items[1].icon:GetWidth())
        -- DaylightUI's own example on its page: a card on a plain frame.
        local plain = it.env.CreateFrame("Frame", nil, it.env.UIParent)
        assert.equals(38, it.hover("mouseover", plain).items[1].icon:GetWidth())
        fine(it)
    end)
end)

describe("The 3D portrait of a tooltip", function()
    local MODEL = { playerCorner = "model", creatureCorner = "model" }
    local function model3d()
        return boot({ playerCorner = MODEL.playerCorner, creatureCorner = MODEL.creatureCorner })
    end

    it("shows only once it is loaded, over the flat one", function()
        local it = model3d()
        it.hover("mouseover")
        assert.equals("mouseover", it.face()._portrait)
        assert.equals(0, it.units())
        it.session:flush(1)
        local model = it.models[1]
        assert.equals(1, it.units())
        assert.equals(0, model:GetAlpha())
        it.came()
        assert.equals(1, model:GetAlpha())
        assert.equals(1, model._zoom)
        assert.equals(true, model._keeps)
        fine(it)
    end)

    it("is not asked for when the unit is secret or too far away", function()
        local it = model3d()
        it.world.restricted = { mouseover = true }
        it.hover("mouseover")
        it.session:flush(1)
        it.world.restricted, it.world.unseen = nil, { target = true }
        it.hover("target")
        it.session:flush(1)
        -- Secret by the time it would load.
        it.world.unseen = nil
        it.hover("target")
        it.world.restricted = { target = true }
        it.session:flush(1)
        assert.equals(0, it.units())
        fine(it)
    end)

    it("keeps the flat one when the game refuses the unit", function()
        local it = model3d()
        it.world.noModel = { mouseover = true }
        it.hover("mouseover")
        it.session:flush(1)
        it.came()
        assert.equals(0, it.models[1]:GetAlpha())
        assert.truthy(it.face())
        fine(it)
    end)

    it("is loaded once while the card stays on the same unit, and again the next time", function()
        local it = model3d()
        it.hover("mouseover")
        it.session:flush(1)
        it.came()
        for _ = 1, 3 do
            it.hover("mouseover")
            assert.equals(1, it.models[1]:GetAlpha())
            it.session:flush(1)
        end
        assert.equals(1, it.units())
        it.session:script(it.models[1]:GetParent(), "OnHide")
        local cleared, clear = 0, it.models[1].ClearModel
        it.models[1].ClearModel = function(...)
            cleared = cleared + 1
            return clear(...)
        end
        it.hover("mouseover")
        it.session:flush(1)
        assert.equals(2, it.units())
        assert.equals(1, cleared) -- a fresh load, or the game might not say that it is there
        it.came()
        assert.equals(1, it.models[1]:GetAlpha())
        fine(it)
    end)

    it("loads only the last when the pointer runs over many", function()
        local it = model3d()
        it.hover("mouseover")
        for i = 2, 5 do
            it.world.guids.mouseover = "Player-" .. i
            it.hover("mouseover")
        end
        it.session:flush(3)
        assert.equals(1, it.units())
        -- Somebody else now: the last one's figure must not show.
        it.world.guids.mouseover = "Player-9"
        it.hover("mouseover")
        it.came()
        assert.equals(0, it.models[1]:GetAlpha())
        fine(it)
    end)

    it("is in the game's main tooltip alone; the others have the flat one", function()
        local it = model3d()
        it.hover("mouseover", Card.tip(it.env))
        it.session:flush(1)
        assert.equals(0, #it.models)
        assert.truthy(it.face())
        fine(it)
    end)

    it("is clear at once when the card begins anew, and hidden a frame later with one timer", function()
        local it = model3d()
        it.hover("mouseover")
        it.session:flush(1)
        it.came()
        local timers, after = 0, it.env.C_Timer.After
        it.env.C_Timer.After = function(...)
            timers = timers + 1
            return after(...)
        end
        it.Panel.Begin(it.panel, "item")
        it.Panel.Begin(it.panel, "item")
        assert.equals(0, it.models[1]:GetAlpha())
        assert.equals(1, timers)
        it.session:flush(1)
        assert.equals(false, it.models[1]:GetParent():IsShown())
        fine(it)
    end)

    it("leaves nothing behind when the look goes off", function()
        local it = model3d()
        it.world.classifications.target = "elite"
        it.hover("target")
        it.session:flush(1)
        it.came()
        it.dui.fake.playerSets("Lustre", "tooltips.on", false)
        it.session:flush(3)
        assert.equals(nil, it.dragon())
        assert.equals(nil, it.models[1]._unit)
        assert.equals(false, it.models[1]:GetParent():IsShown())
        for _, hook in ipairs(it.dui.fake.hooks) do
            assert.truthy(hook.tbl ~= it.Panel or hook.dead)
        end
        fine(it)
    end)
end)

describe("The dragon of a tooltip", function()
    it("stands on the corner in the color of the rank, and only on elites, rares and bosses", function()
        local it = boot({ dragonSize = 1.5 })
        for word, rank in pairs({ elite = "elite", rareelite = "rare", worldboss = "boss" }) do
            it.world.classifications.target = word
            local card = it.hover("target")
            local base, light = it.dragon(), it.dragon("%-shine")
            local color = it.ns.Tooltips.RANKS[rank]
            assert.are.same({ color[1], color[2], color[3], 1 }, { base:GetVertexColor() })
            assert.truthy((light:GetVertexColor()) >= color[1])
            local frame = base:GetParent()
            local point, to, _, x, y = frame:GetPoint(1)
            assert.equals("TOPRIGHT", point)
            assert.equals(card, to)
            assert.equals(144, frame:GetWidth())
            assert.near(36.4, x, 0.1)
            assert.near(36, y, 0.1)
        end
        it.world.classifications.target = "normal"
        it.hover("target")
        assert.equals(nil, it.dragon())
        it.hover("mouseover")
        assert.equals(nil, it.dragon())
        fine(it)
    end)

    it("stays away when the player does not want it", function()
        local it = boot({ dragon = false })
        it.world.classifications.target = "elite"
        it.hover("target")
        assert.equals(nil, it.dragon())
        fine(it)
    end)
end)

describe("The icon of an object's tooltip", function()
    local TITLE, OBJECTIVE = 17, 8
    local function object(...)
        return { type = 4, lines = { { leftText = "Peacebloom" }, ... } }
    end
    local function header(it, data, spec)
        it.data = data
        local card = Card.build(it.dui, it.Panel, it.env.GameTooltip, { kind = "other" }, function(p)
            p.kind = "other"
            it.Panel.Header(p, spec or { title = "Peacebloom", titleSize = 20 })
        end)
        return card.items[1].spec
    end
    local function withSkills(it)
        it.env.C_TradeSkillUI = {
            GetProfessionInfoBySkillLineID = function(id)
                return { professionName = ({ [182] = "Herbalism", [186] = "Mining", [633] = "Lockpicking" })[id] }
            end,
        }
    end

    it("goes by the skill it needs, and is a gear for all else", function()
        local it = boot()
        withSkills(it)
        assert.truthy(header(it, object({ leftText = "Requires Herbalism" })).icon:find("Trade_Herbalism", 1, true))
        assert.truthy(header(it, object({ leftText = "Requires Mining" })).icon:find("Trade_Mining", 1, true))
        assert.truthy(header(it, object()).icon:find("Gear", 1, true))
        -- Its name alone says nothing about a skill.
        local named = { type = 4, lines = { { leftText = "Herbalism trainer's sign" } } }
        assert.truthy(header(it, named).icon:find("Gear", 1, true))
        assert.equals(0, #it.seen)
    end)

    it("leaves DaylightUI's own words as they are, and everything that is no object", function()
        local it = boot()
        local spec = { title = "Peacebloom" }
        header(it, object(), spec)
        assert.equals(nil, spec.icon)
        assert.equals(nil, header(it, { type = 3, lines = {} }).icon)
        assert.equals(nil, header(it, nil).icon)
        assert.equals(9, header(it, object(), { title = "x", icon = 9 }).icon)
        it.ns.Set("tooltips.objects", false)
        assert.equals(nil, header(it, object()).icon)
        assert.equals(0, #it.seen)
    end)

    it("has a golden edge on a quest's object", function()
        local it = boot()
        assert.equals(nil, header(it, object()).iconEdge)
        for _, kind in ipairs({ TITLE, OBJECTIVE }) do
            local gold = header(it, object({ type = kind, leftText = "0/5" }))
            assert.same(it.ns.Tooltips.QUEST, gold.iconEdge)
            assert.same(it.ns.Tooltips.QUEST, gold.wash)
        end
    end)

    it("never reads a secret", function()
        local it = boot()
        withSkills(it)
        local secret = Harness.secret
        local hidden = object({ type = secret(TITLE), leftText = secret("Requires Herbalism") })
        local spec = header(it, hidden)
        assert.truthy(spec.icon:find("Gear", 1, true))
        assert.equals(nil, spec.iconEdge)
        hidden.type = secret(4)
        assert.equals(nil, header(it, hidden).icon)
        assert.equals(0, #it.seen)
    end)
end)
