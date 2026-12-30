-- Polestar's target list in DaylightUI's look (Guides/PolestarControls.lua) and the mark of the current step
-- (Guides/PolestarMark.lua), against our strict fake of Polestar.
local Boot = dofile("tests/GuideTandem/boot.lua")

local ID = Boot.ID
local CONTROL, LIT = { 0.2, 0.2, 0.25, 1 }, { 1, 1, 1, 0.2 }

-- cards = other surfaces of DaylightUI, accent = its accent.
local function start(opts)
    opts = opts or {}
    opts.login = false
    local game = Boot.start(Harness, opts)
    game.dui.API.CardColors = function()
        return opts.cards
            or { window = { 0.05, 0.05, 0.05, 0.9 }, control = CONTROL, cardEdge = { 0.4, 0.4, 0.4, 1 }, cardLit = LIT }
    end
    if opts.accent then
        game.dui.API.Accent = function()
            return unpack(opts.accent)
        end
    end
    return game.login()
end

local function color(texture)
    return { texture:GetVertexColor() }
end

local function own(button)
    return button.psKit and button.psKit[ID] or {}
end

local function shown(list)
    for _, texture in ipairs(list or {}) do
        if texture:IsShown() then
            return true
        end
    end
    return false
end

describe("the target list", function()
    it("has DaylightUI's ground, light line, black rim and accent, on rows made later too", function()
        local game = start()
        for _, kind in ipairs({ "targetRow", "targetMark", "targetRow" }) do
            local button = game.polestar.fake.target(kind)
            assert.are.same(CONTROL, color(button.psSkinParts.ground))
            assert.are.same(LIT, color(own(button).light))
            assert.are.same({ 0, 0, 0, 1 }, color(own(button).rim[1]))
            assert.equals(4, #own(button).rim)
            assert.equals("HIGHLIGHT", (own(button).glow[1]:GetDrawLayer()))
            assert.equals(ID, game.polestar.Theme.SkinId())
        end
        assert.are.same({}, game.session:errors())
    end)

    it("leaves Polestar's other buttons alone", function()
        local game = start()
        local button = game.polestar.fake.target("item")
        assert.is_nil(next(own(button)))
    end)

    it("changes only textures in a fight, and keeps the green edge of a mob that is close", function()
        local game = start()
        local fake = game.polestar.fake
        local row = fake.target("targetRow")
        game.session:setCombat(true)
        fake.near(row, true)
        assert.are.same({ 0, 1, 0, 1 }, color(row.psBorder[1]))
        fake.hoverTarget(row, true)
        fake.hoverTarget(row, false)
        assert.are.same({ 0, 1, 0, 1 }, color(row.psBorder[1]))
        game.dui.fake.fire("StyleChanged")
        game.session:flush()
        assert.are.same(CONTROL, color(row.psSkinParts.ground))
        assert.are.same({}, game.session:errors())
    end)

    it("keeps what the player set for these buttons in Polestar", function()
        local game = start({
            settings = {
                ["buttons.backingColor"] = { 1, 0, 0 },
                ["buttons.border"] = false,
                ["buttons.hoverColor"] = { 0, 1, 1 },
            },
        })
        local row = game.polestar.fake.target("targetRow")
        assert.are.same({ 1, 0, 0, 1 }, color(row.psSkinParts.ground))
        assert.is_nil(next(own(row)))
    end)

    it("gets Polestar's own look back with the switch", function()
        local game = start()
        local row = game.polestar.fake.target("targetRow")
        game.set("look_polestar", false)
        assert.is_false(own(row).light:IsShown())
        assert.is_false(shown(own(row).rim) or shown(own(row).glow))
        assert.are.same({ 0.5, 0.5, 0.5, 1 }, color(row.psSkinParts.ground))
    end)

    it("an error of ours is told once and never turns the whole skin off", function()
        local game = start()
        local row = game.polestar.fake.target("targetRow")
        game.dui.API.PaintAccent = function()
            error("no accent", 0)
        end
        game.polestar.fake.target("targetRow")
        game.polestar.fake.target("targetRow")
        game.session:flush()
        assert.equals(1, #game.session:errors())
        assert.equals(ID, game.polestar.Theme.SkinId())
        assert.is_false(own(row).light:IsShown())
        assert.is_not_nil(game.page("the look of the target list"))
    end)
end)

-- WCAG 2.1, worked out here once more on purpose.
local function light(c)
    local function part(v)
        return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * part(c[1]) + 0.7152 * part(c[2]) + 0.0722 * part(c[3])
end
local function contrast(a, b)
    local x, y = light(a), light(b)
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end
local function over(ground, c)
    local out = {}
    for i = 1, 3 do
        out[i] = c[i] * c[4] + ground[i] * (1 - c[4])
    end
    return out
end

-- The textures of ours that show on a line, and Polestar's own.
local function marksOn(game, index)
    local line = game.polestar.UI.GuideFrame.rows[index]
    local found = {}
    for _, texture in ipairs(line.added) do
        if texture:IsShown() then
            found[#found + 1] = texture
        end
    end
    return found, line.Mark
end

describe("the mark of the current step", function()
    it("is an outline inside DaylightUI's border at the start, and Polestar's line is see-through", function()
        local game = start()
        local found, theirs = marksOn(game, 1)
        assert.equals(4, #found)
        assert.is_true(theirs:IsShown())
        assert.equals(0, theirs:GetAlpha())
        for _, texture in ipairs(found) do
            local point = { texture:GetPoint(1) }
            local x = point[#point - 1]
            assert.is_true(math.abs(x) >= 3 and math.abs(x) <= 9)
        end
        assert.equals(0, #marksOn(game, 2))
        assert.is_nil(game.page())
        assert.are.same({}, game.session:errors())
    end)

    it("goes with the arrow, in a fight too, also to a line made later", function()
        local game = start()
        game.session:setCombat(true)
        game.polestar.fake.line()
        game.polestar.fake.aim(4)
        assert.equals(0, #marksOn(game, 1))
        assert.equals(4, #marksOn(game, 4))
        assert.are.same({}, game.session:errors())
    end)

    it("changes with the setting, and Polestar's own line comes back", function()
        local game = start()
        for kind, count in pairs({ bar = 1, fill = 1, outline = 4 }) do
            game.set("mark_polestar", kind)
            assert.equals(count, #marksOn(game, 1), kind)
        end
        game.set("mark_polestar", "polestar")
        local found, theirs = marksOn(game, 1)
        assert.equals(0, #found)
        assert.equals(1, theirs:GetAlpha())
        game.polestar.fake.aim(2)
        assert.equals(0, #marksOn(game, 2))
    end)

    it("does nothing at all while it is Polestar's own, or the look is off", function()
        for _, saved in ipairs({ { mark_polestar = "polestar" }, { look_polestar = false } }) do
            local game = start({ saved = saved })
            for _, hook in ipairs(game.session.world.hooks) do
                assert.is_false(hook.method == "ShowMark" or hook.target == game.polestar.UI.GuideFrame.rows[1].Mark)
            end
            local found, theirs = marksOn(game, 1)
            assert.equals(0, #found)
            assert.equals(1, theirs:GetAlpha())
        end
    end)

    it("goes with the look, and is dimmed on the page without it", function()
        local game = start()
        game.set("look_polestar", false)
        local found, theirs = marksOn(game, 1)
        assert.equals(0, #found)
        assert.equals(1, theirs:GetAlpha())
        assert.is_true(game.row("mark_polestar").disabled(game.ns.Get))
        game.set("look_polestar", true)
        assert.equals(4, #marksOn(game, 1))
        assert.equals(0, theirs:GetAlpha())
        assert.are.same({}, game.session:errors())
    end)

    it("stays the only one when Polestar paints its line again", function()
        local game = start()
        game.dui.fake.fire("StyleChanged")
        game.session:flush()
        game.polestar.Set("guideWindow.targetBarWidth", 5)
        local _, theirs = marksOn(game, 1)
        assert.equals(0, theirs:GetAlpha())
    end)

    it("is off with Polestar's own target bar, and the page says so", function()
        local game = start()
        game.polestar.Set("guideWindow.targetBar", false)
        game.session:flush()
        assert.equals(0, #marksOn(game, 1))
        assert.is_not_nil(game.page("the target bar is off in Polestar's options"))
        game.polestar.Set("guideWindow.targetBar", true)
        game.session:flush()
        assert.equals(4, #marksOn(game, 1))
        assert.is_nil(game.page())
    end)

    it("has the player's own color from Polestar", function()
        local game = start({ settings = { ["guideWindow.targetBarColor"] = { 1, 1, 0 } } })
        assert.are.same({ 1, 1, 0, 1 }, color(marksOn(game, 1)[1]))
    end)

    it("can be seen with every accent on dark and light windows, and the text on a filled row can be read", function()
        for _, ground in ipairs({ { 0, 0, 0, 1 }, { 0.1, 0.1, 0.12, 1 }, { 0.25, 0.2, 0.15, 1 }, { 0.9, 0.88, 0.8, 1 } }) do
            for _, accent in ipairs({
                { 0.05, 0.1, 0.4 },
                { 0.1, 0.5, 1 },
                { 1, 0.9, 0.4 },
                { 0.2, 0.2, 0.2 },
                { 1, 1, 1 },
            }) do
                local game = start({
                    accent = accent,
                    cards = { window = ground, control = CONTROL, cardEdge = CONTROL, cardLit = LIT },
                })
                local mark = color(marksOn(game, 1)[1])
                assert.is_true(contrast(mark, ground) >= 3)
                game.dui.API.Colors = function()
                    local v = ground[1] > 0.5 and 0 or 0.85
                    return { VALUE = { v, v, v }, TEXT = { v, v, v }, LABEL = { v, v, v } }
                end
                game.set("mark_polestar", "fill")
                local fill = color(marksOn(game, 1)[1])
                local v = ground[1] > 0.5 and 0 or 0.85
                assert.is_true(fill[4] > 0.09)
                assert.is_true(contrast({ v, v, v }, over(ground, fill)) >= 4.5)
                assert.are.same({}, game.session:errors())
            end
        end
    end)

    it("on a filled row leaves the small gray line readable too", function()
        local ground, gray = { 0.05, 0.05, 0.05, 1 }, { 0.55, 0.55, 0.55 }
        local game = start({
            accent = { 0.3, 0.7, 1 },
            cards = { window = ground, control = CONTROL, cardEdge = CONTROL, cardLit = LIT },
        })
        game.dui.API.Colors = function()
            return { VALUE = { 1, 1, 1 }, TEXT = { 0.9, 0.9, 0.9 }, LABEL = gray }
        end
        game.set("mark_polestar", "fill")
        assert.is_true(contrast(gray, over(ground, color(marksOn(game, 1)[1]))) >= 3)
    end)

    it("leaves a Polestar without that mark alone, and says so", function()
        local game = start({ polestar = { noMark = true } })
        assert.is_not_nil(game.page("draws its mark in a way we do not know"))
        assert.are.same({}, game.session:errors())
    end)

    it("an error of ours is told once, and Polestar's own line is back", function()
        local game = start()
        local line = game.polestar.UI.GuideFrame.rows[2]
        line.CreateTexture = function()
            error("no texture", 0)
        end
        game.polestar.fake.aim(2)
        game.polestar.fake.aim(2)
        assert.equals(1, #game.session:errors())
        assert.equals(1, line.Mark:GetAlpha())
        assert.is_not_nil(game.page("the mark of the current step"))
        assert.equals(ID, game.polestar.Theme.SkinId())
    end)

    it("is not on the page without Polestar", function()
        local game = Boot.start(Harness, { polestar = false })
        assert.is_false(game.shows("mark_polestar"))
        assert.equals(0, #game.session.world.hooks)
        assert.are.same({}, game.session:errors())
    end)
end)
