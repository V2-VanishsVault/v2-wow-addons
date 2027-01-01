-- Other AddOns that do the same work (Core/Rivals.lua): ours or theirs, never both (ADR-0122). The question which one to
-- use is in welcome_spec.lua.
local Boot = dofile("tests/GuideTandem/boot.lua")

-- loaded = folders that run; skins = the settings of Addon Skins; noSkins = DaylightUI's Skins module is off;
-- skinsOff = Addon Skins' own module is off, which gives nil for each of its settings; more = fn(game) before login.
local function start(loaded, opts)
    opts = opts or {}
    opts.before = function(game)
        if opts.more then
            opts.more(game)
        end
        for _, folder in ipairs(loaded) do
            game.session.world.loaded[folder] = true
        end
        if not opts.noSkins then
            game.dui.fake.addScope("Skins", {})
        end
        game.dui.fake.addScope("DaylightAddonSkins", opts.skins or {})
        game.dui.fake.modules.DaylightAddonSkins.enabled = not opts.skinsOff
    end
    return Boot.start(Harness, opts)
end

local function untouched()
    return Boot.listState(start({}, { saved = { dock = false } }))
end

-- Nothing of ours is anywhere, and one line says why, on the page with its button. The question comes, chat is quiet.
local function away(game, title)
    assert.are.same(untouched(), Boot.listState(game))
    assert.are_not.equal(Boot.ID, game.polestar.Theme.SkinId())
    assert.equals(0, #game.session.world.hooks)
    assert.equals(0, game.dui.fake.lookHooks(true))
    assert.is_nil(game.ns.Tabs.Row())
    assert.equals(0, #game.dui.fake.held)
    local shown = 0
    for _, group in ipairs(game.dui.fake.modules[Boot.ADDON].options.pages[2].groups) do
        for _, item in ipairs(group.items) do
            if not (item.hidden and item.hidden(game.ns.Get)) then
                shown = shown + 1
            end
        end
    end
    assert.equals(2, shown)
    assert.is_not_nil(game.page(title))
    assert.equals("Use Guide Tandem instead", game.again().label)
    assert.equals(0, #game.session:chat())
    assert.is_not_nil(string.find(game.question().row.why, title, 1, true))
    assert.are.same({}, game.session.world.addonCalls)
    assert.are.same({}, game.dui.fake.writes)
    assert.are.same({}, game.session:errors())
end

describe("another AddOn for the same work", function()
    for folder, title in pairs({
        DaylightPolestar = "Daylight Polestar",
        DaylightSPF = "Daylight SPF",
        ZygorForgeSkin = "Zygor Forge Skin",
        XpieUI_Zygor = "XpieUI",
        KstyleUI_Skins = "KstyleUI",
    }) do
        it("is " .. folder .. ": we do nothing at all, and ask", function()
            local game = start({ folder })
            away(game, title)
            game.set("dock", false) -- a switch of ours starts nothing
            game.set("dock", true)
            game.session:fire("PLAYER_ENTERING_WORLD", false, false)
            game.session:flush()
            away(game, title)
        end)
    end

    it("are several: one line and one question name them all", function()
        local game = start({ "DaylightPolestar", "DaylightSPF" })
        assert.is_not_nil(
            game.page("Daylight Polestar and Daylight SPF do the same work, so Guide Tandem does nothing.")
        )
        assert.equals("Daylight Polestar and Daylight SPF", game.question().row.heading)
        assert.equals(0, #game.session.world.hooks)
        game = start({ "KstyleUI_Skins", "DaylightPolestar", "ZygorForgeSkin" })
        assert.is_not_nil(game.page("Daylight Polestar, Zygor Forge Skin and KstyleUI's skins do the same work"))
        assert.equals("The other plugins", game.question().row.heading) -- the names would not fit
    end)

    it("is Addon Skins, while its part for one of our guides is on", function()
        away(start({ "DaylightAddonSkins" }), "Addon Skins")
        away(start({ "DaylightAddonSkins" }, { skins = { Polestar = true } }), "Addon Skins")
    end)

    it("is Addon Skins only for what it dresses: a guide of another kind, or a companion, is not in its way", function()
        local game = start({ "DaylightAddonSkins", "RXPGuides" }, {
            skins = { Polestar = false },
            char = { guide = "polestar" },
        })
        assert.is_true(game.ns.Dock.State().placed)
        assert.equals(0, #game.session:chat())
        assert.is_nil(game.question())
        assert.is_nil(game.again())
        game.pick("restedxp")
        assert.is_false(game.ns.Dock.State().on)
        assert.is_not_nil(game.page("Addon Skins changes RestedXP"))
        assert.is_not_nil(game.question()) -- asked about only now that this guide is ours
        game.answer("Not now")
        game.pick("polestar")
        assert.is_true(game.ns.Dock.State().placed)
        assert.is_nil(game.question())
        assert.is_nil(game.again())
    end)

    it("is Addon Skins for Shortest Path Forever: that stays as it is, and the guide has all of ours", function()
        for _, part in ipairs({ true, false }) do
            local looks = {}
            local game = start({ "DaylightAddonSkins", "ShortestPathForever" }, {
                skins = { Polestar = false, ShortestPathForever = part },
                adapter = function(ns)
                    local path = ns.Guides.Get("spf")
                        or ns.Guides.Add({
                            id = "spf",
                            label = "Shortest Path Forever",
                            folders = { "ShortestPathForever" },
                            companion = true,
                        })
                    path.look = {
                        Set = function(on)
                            looks[#looks + 1] = on
                        end,
                    }
                end,
            })
            assert.are.same(part and {} or { true }, looks)
            assert.equals(part, game.question() ~= nil)
            assert.equals(part, game.page("Addon Skins changes Shortest Path Forever") ~= nil)
            assert.equals(not part, game.shows("look_spf"))
            assert.equals(Boot.ID, game.polestar.Theme.SkinId())
            assert.is_true(game.ns.Dock.State().placed)
            assert.are.same({}, game.session:errors())
        end
    end)

    it("is not Addon Skins when it only dresses other AddOns", function()
        for _, opts in ipairs({ { skins = { Polestar = false } }, { noSkins = true }, { skinsOff = true } }) do
            local game = start({ "DaylightAddonSkins" }, opts)
            assert.is_true(game.ns.Dock.State().placed)
            assert.equals(Boot.ID, game.polestar.Theme.SkinId())
            assert.equals(0, #game.session:chat())
            assert.is_nil(game.question())
        end
    end)
end)
