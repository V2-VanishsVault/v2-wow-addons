-- Loading: what the AddOn registers with DaylightUI, and that it stays quiet where it cannot work.
local Boot = dofile("tests/Sundry/boot.lua")

local function toc(name)
    for line in io.lines("addons/Sundry/Sundry.toc") do
        local value = string.match(line, "^## " .. name .. ": (.*)$")
        if value then
            return value
        end
    end
end

describe("the .toc", function()
    it("follows DaylightUI's rules for plugins", function()
        assert.equals("Sundry (DaylightUI Plugin)", toc("Title"))
        assert.equals("DaylightUI", toc("Dependencies"))
        assert.equals("DaylightUI Plugins", toc("Category"))
        assert.equals("Sundry", toc("Group"))
        assert.equals("SundryCharDB", toc("SavedVariablesPerCharacter"))
    end)
end)

describe("loading", function()
    it("registers one plugin and one module", function()
        local game = Boot.start(Harness)
        assert.are.same({ 1, 33 }, game.dui.fake.plugins.Sundry.needs)
        assert.equals(Boot.COLOR, game.dui.fake.plugins.Sundry.spec.color)
        assert.equals("Sundry", game.module.label)
        assert.equals("0.0.0", game.ns.VERSION)
        assert.equals(0, #game.session:errors())
    end)

    it("makes no frame, no timer and hears nothing while everything is off", function()
        local game = Boot.start(Harness)
        assert.equals(0, game.ownFrames())
        assert.are.same({}, game.timers())
        for _, helper in ipairs(game.ns.Helpers.Built()) do
            assert.is_false(helper.IsRunning(), helper.id)
        end
    end)

    it("stays quiet without a DaylightUI it knows", function()
        for _, daylight in ipairs({ { noAPI = true }, { minor = 32 }, { major = 2 } }) do
            local game = Boot.start(Harness, { daylight = daylight, login = false })
            assert.is_nil(game.ns.me)
            assert.is_nil(game.module)
            assert.equals(0, game.ownFrames())
            assert.equals(0, #game.session:errors())
        end
    end)
end)

describe("/dui sundry", function()
    it("opens our first page", function()
        local game = Boot.start(Harness)
        game.dui.fake.commands.sundry("")
        assert.equals("Sundry.overview", game.dui.fake.opened.page)
        assert.equals(0, #game.session:errors())
    end)
end)

describe("this character's own values", function()
    it("are kept apart from the profile", function()
        local game = Boot.start(Harness)
        assert.is_nil(game.ns.GetOwn("trades"))
        game.ns.SetOwn("trades", { 1 })
        assert.are.same({ trades = { 1 } }, game.session.env.SundryCharDB)
        assert.are.same({ 1 }, game.ns.GetOwn("trades"))
        game = Boot.start(Harness, { char = { trades = { 2 } } })
        assert.are.same({ 2 }, game.ns.GetOwn("trades"))
    end)
end)

describe("what the game keeps secret", function()
    it("is neither a text nor a number to us", function()
        local game = Boot.start(Harness)
        assert.is_true(game.ns.IsText("a"))
        assert.is_false(game.ns.IsText(""))
        assert.is_false(game.ns.IsText(Harness.secret("a")))
        assert.is_true(game.ns.IsNumber(1))
        assert.is_false(game.ns.IsNumber(Harness.secret(1)))
    end)
end)
