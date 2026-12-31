-- Loading: what the AddOn registers with DaylightUI, its options page, and that it stays quiet where it cannot work.
local Boot = dofile("tests/GuideTandem/boot.lua")

local function toc(name)
    for line in io.lines("addons/" .. Boot.ADDON .. "/" .. Boot.ADDON .. ".toc") do
        local value = string.match(line, "^## " .. name .. ": (.*)$")
        if value then
            return value
        end
    end
end

describe("the .toc", function()
    it("follows DaylightUI's rules for plugins", function()
        assert.equals(Boot.TITLE .. " (DaylightUI Plugin)", toc("Title"))
        assert.equals("DaylightUI", toc("Dependencies"))
        local optional = {}
        for name in string.gmatch(toc("OptionalDeps"), "[^,%s]+") do
            optional[name] = true
        end
        -- They load before us, so their windows and settings are there first.
        for _, name in ipairs({
            "Polestar",
            "RXPGuides",
            "Guidelime",
            "ZygorGuidesViewerForever",
            "APR",
            "ShortestPathForever",
        }) do
            assert.is_true(optional[name], name)
        end
        assert.is_true(optional.DaylightAddonSkins) -- its module must be on before Core/Rivals.lua asks for it
        assert.equals("DaylightUI Plugins", toc("Category"))
        assert.equals(Boot.ADDON, toc("Group"))
        assert.equals(Boot.ADDON .. "CharDB", toc("SavedVariablesPerCharacter"))
    end)
end)

describe("the name for people", function()
    it("is on the page, in chat and in errors, and the folder's name never is", function()
        local game = Boot.start(Harness, {
            before = function(game)
                game.session.world.loaded.DaylightSPF = true
            end,
        })
        game.answer("Not now")
        assert.is_not_nil(string.find(game.session:chat()[1], "^" .. Boot.TITLE .. ": "))
        assert.is_not_nil(game.page(Boot.TITLE .. " does nothing"))
        assert.is_not_nil(string.find(game.ns.ErrorWords("it"), Boot.TITLE, 1, true))
        for _, text in ipairs({ game.session:chat()[1], game.page(), game.ns.ErrorWords("it") }) do
            assert.is_nil(string.find(text, Boot.ADDON, 1, true))
        end
    end)
end)

describe("registering", function()
    it("is one plugin with an Overview and one page of few settings for a player of one guide", function()
        local game = Boot.start(Harness)
        local plugin = game.dui.fake.plugins[Boot.ADDON]
        assert.are.same({ 1, 33 }, plugin.needs)
        local module = game.dui.fake.modules[Boot.ADDON]
        assert.equals(2, #module.options.pages)
        local keys = {}
        for _, group in ipairs(module.options.pages[2].groups) do
            for _, item in ipairs(group.items) do
                if item.key then
                    if not (item.hidden and item.hidden(game.ns.Get)) then
                        keys[#keys + 1] = item.key
                    end
                    assert.is_not_nil(module.defaults[item.key], item.key)
                    assert.is_not_nil(item.desc)
                end
            end
        end
        assert.are.same({ "look_polestar", "mark_polestar", "sparks_polestar", "dock", "bring" }, keys)
        assert.equals("nothing", module.defaults.bring)
        assert.equals(Boot.TITLE, module.label)
        assert.is_false(game.asksForGuide()) -- one guide: nothing to pick
        assert.equals(0, #game.session:errors())
    end)

    it("dims what belongs to the tabs while they are off", function()
        local game = Boot.start(Harness, { saved = { dock = false } })
        assert.is_true(game.row("bring").disabled(game.ns.Get))
        game.set("dock", true)
        assert.is_false(game.row("bring").disabled(game.ns.Get))
    end)

    it("stays quiet without a DaylightUI it knows", function()
        for _, daylight in ipairs({ { noAPI = true }, { minor = 32 }, { major = 2 } }) do
            local game = Boot.start(Harness, { daylight = daylight, login = false })
            assert.is_nil(game.ns.me)
            assert.is_nil(game.dui.fake.plugins[Boot.ADDON])
            assert.equals(0, #game.session:errors())
        end
    end)
end)

describe("without a Polestar we know", function()
    it("says so when Polestar runs without the parts we use", function()
        local game = Boot.start(Harness, {
            before = function(game)
                game.polestar.Off = nil
            end,
        })
        assert.is_not_nil(game.page("This version of Polestar is not supported"))
        assert.is_false(game.ns.Dock.State().held)
        assert.equals(0, #game.session:errors())
    end)

    it("says that Polestar is too old for the look, and the tabs still work", function()
        for _, polestar in ipairs({ { noTheme = true }, { api = 1 } }) do
            local game = Boot.start(Harness, { polestar = polestar })
            assert.is_not_nil(game.page("cannot take a skin"))
            assert.equals("guide", game.ns.Dock.State().shown)
            assert.equals(0, #game.session:errors())
        end
    end)

    it("says so when the guide window has other parts", function()
        local game = Boot.start(Harness, {
            before = function(game)
                local login = game.polestar.fake.login
                game.polestar.fake.login = function()
                    local frame = login()
                    game.polestar.UI.GuideFrame.parts.view = nil
                    return frame
                end
            end,
        })
        assert.is_not_nil(game.page("not the one we know"))
        assert.is_false(game.ns.Dock.State().held)
        assert.equals(0, #game.session:errors())
    end)
end)

describe("errors", function()
    it("reach the error handler, each message once", function()
        local game = Boot.start(Harness)
        for _ = 1, 3 do
            game.ns.Try(error, "boom", 0)
        end
        assert.are.same({ "boom" }, game.session:errors())
    end)
end)
