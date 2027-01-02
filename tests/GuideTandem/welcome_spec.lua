-- The window for the welcome, the news and the overlaps (ADR-0198) on Guide Tandem's copy of it, its welcome, and the
-- question which plugin to use (ADR-0124), which is a row of that window.
local Checks = dofile("tests/lib/welcome_checks.lua")

Checks.run(
    { describe = describe, it = it, assert = assert, Harness = Harness },
    "addons/GuideTandem/Welcome/Window.lua"
)
if not Checks.wired("GuideTandem") then
    pending("Guide Tandem's own part of the window: its .toc does not load it yet")
    return
end

local Boot = dofile("tests/GuideTandem/boot.lua")

-- loaded = folders that run; skins = the settings of Addon Skins; more = fn(game) before the login.
local function start(loaded, opts)
    opts = opts or {}
    opts.before = function(game)
        if opts.more then
            opts.more(game)
        end
        for _, folder in ipairs(loaded) do
            game.session.world.loaded[folder] = true
        end
        game.dui.fake.addScope("Skins", {})
        game.dui.fake.addScope("DaylightAddonSkins", opts.skins or {})
        game.dui.fake.modules.DaylightAddonSkins.enabled = true
    end
    return Boot.start(Harness, opts)
end

local function own(game)
    return game.session.env[Boot.ADDON .. "CharDB"]
end
local function kept(game)
    return game.session.env[Boot.ADDON .. "WelcomeDB"]
end

local function lines(game, words)
    local n = 0
    for _, line in ipairs(game.session:chat()) do
        n = n + (string.find(line, words, 1, true) and 1 or 0)
    end
    return n
end

describe("Guide Tandem's welcome", function()
    it("comes for a new player with a guide, and its tour goes through the pages", function()
        local game = start({}, { new = true })
        assert.equals("Guide Tandem", game.view.name())
        game.answer("Show me around")
        assert.equals("Two tabs", game.view.card().title)
        assert.is_not_nil(game.view.card().try)
        assert.equals(#game.ns.WelcomeWords.stops, #Checks.walk(game.view))
        local pages = {}
        for _, page in ipairs(game.dui.fake.modules[Boot.ADDON].options.pages) do
            pages[Boot.ADDON .. "." .. page.id] = page
        end
        Checks.stops(assert, game.ns.WelcomeWords, pages, game.dui.fake.groups)
        assert.are.same({}, game.session:errors())
    end)

    it("waits for the first guide, and says so when the player asks for it", function()
        local game = start({}, { new = true, polestar = false })
        assert.is_false(game.view.up())
        assert.is_false(kept(game).welcomed)
        game.dui.fake.commands.tandem("tour")
        assert.is_nil(game.view.button("Show me around"))
        assert.is_not_nil(string.find(game.lib.parts.cover:GetText(), "Turn on Polestar, RestedXP", 1, true))
        game.answer("Close")
        assert.is_false(kept(game).welcomed)
    end)

    it("does not come for a character that has used it", function()
        local game = start({}, { new = true, char = { tab = "guide" } })
        assert.is_false(game.view.up())
        assert.is_true(kept(game).welcomed)
    end)

    it("says why the tabs cannot be turned on while another plugin is in the way", function()
        local game = start({ "DaylightPolestar" }, { new = true })
        game.answer("Show me around")
        local dock = game.view.card()
        assert.is_nil(dock.try)
        assert.is_not_nil(string.find(dock.note, "Daylight Polestar does the same work", 1, true))
    end)
end)

describe("the question which plugin to use", function()
    local BOTH = { "DaylightPolestar", "DaylightSPF" }
    local THEIRS = "Daylight Polestar and Daylight SPF"
    local ME = "Player-1-00000001"

    it("says before the click what is turned off, for whom, and that the game reloads", function()
        local game = start(BOTH)
        local row = game.question().row
        assert.equals(THEIRS, row.heading)
        assert.equals("now: " .. THEIRS, row.now)
        assert.is_not_nil(string.find(row.why, "Daylight Polestar: the look of Polestar", 1, true))
        assert.is_not_nil(string.find(row.why, "Daylight SPF: the look of Shortest Path Forever", 1, true))
        assert.equals("Guide Tandem does nothing on this character.", row.does)
        row.pick("ours")
        local does = game.question().row.does
        assert.is_not_nil(string.find(does, "The game reloads at once.", 1, true))
        assert.is_not_nil(string.find(does, "turns off " .. THEIRS .. " for this character.", 1, true))
        assert.are.same({}, game.session.world.addonCalls)
    end)

    it("ours turns them off for this character only, saves that, and reloads, all in the one click", function()
        local game = start(BOTH, { char = { theirs = { DaylightPolestar = true } } })
        game.choose("ours")
        assert.are.same({
            { "DisableAddOn", "DaylightPolestar", 2, ME },
            { "DisableAddOn", "DaylightSPF", 2, ME },
            { "SaveAddOns" },
            { "macro /reload" },
        }, game.session.world.addonCalls)
        assert.is_nil(next(own(game).theirs))
        assert.is_nil(game.question())
        assert.are.same({}, game.session:errors())
        local after = start({}, { char = own(game), welcome = kept(game) })
        assert.is_nil(after.question())
        assert.is_true(after.ns.Dock.State().placed)
    end)

    it("never turns Addon Skins off: only its switch for this guide, and says that this is for the profile", function()
        local game = start({ "DaylightAddonSkins" })
        game.question().row.pick("ours")
        local does = game.question().row.does
        assert.is_not_nil(string.find(does, "it turns off only the switch for Polestar.", 1, true))
        assert.is_not_nil(string.find(does, "all characters with this profile", 1, true))
        game.choose("ours")
        assert.are.same({ { "SaveAddOns" }, { "macro /reload" } }, game.session.world.addonCalls)
        assert.are.same({ Polestar = false }, game.dui.fake.modules.DaylightAddonSkins.db)
    end)

    it("is one row for an AddOn and a part of Addon Skins, and one click turns both off", function()
        local game = start({ "DaylightSPF", "DaylightAddonSkins" })
        assert.equals(1, #game.view.rows())
        assert.equals("Daylight SPF and Addon Skins", game.question().row.heading)
        game.choose("ours")
        assert.equals(1, game.reloads)
        assert.are.same({ "DisableAddOn", "DaylightSPF", 2, ME }, game.session.world.addonCalls[1])
        assert.is_false(game.dui.fake.modules.DaylightAddonSkins.db.Polestar)
    end)

    it("names one AddOn as one, also when it looks again and a part of Addon Skins was found", function()
        local game = start({ "DaylightSPF", "DaylightAddonSkins" }, {
            more = function(starting)
                starting.session.world.installed.RXPGuides = {}
            end,
        })
        game.loads("RXPGuides")
        assert.is_not_nil(game.page("Daylight SPF does the same work"))
    end)

    it("has no choice that cannot be made, and says what to turn off and where", function()
        for _, case in ipairs({
            {
                { "DaylightAddonSkins" },
                function(game)
                    game.session.env.DaylightUI.Set = nil
                end,
                "Turn off Polestar in DaylightUI's options, on the page All Windows of Addon Skins. Then type /reload.",
            },
            {
                { "DaylightSPF" },
                function(game)
                    game.session.env.UnitGUID = function()
                        return nil
                    end
                end,
                "Turn off Daylight SPF in the AddOn list. Then type /reload.",
            },
        }) do
            local game = start(case[1], { more = case[2] })
            assert.is_false(game.question().row.choice)
            assert.is_not_nil(string.find(game.question().row.does, case[3], 1, true))
            assert.equals(0, #game.keys)
            game.answer("Understood")
            game.answer("Keep it this way")
            local again = start(case[1], { more = case[2], char = own(game), welcome = kept(game) })
            assert.is_nil(again.question())
            assert.equals(0, #again.session:chat())
        end
    end)

    it("does not reload when the game did not turn one off, and the row says so", function()
        local game = start(BOTH)
        local disable = game.session.env.C_AddOns.DisableAddOn
        game.session.env.C_AddOns.DisableAddOn = function(name, ...)
            if name ~= "DaylightSPF" then
                disable(name, ...)
            end
        end
        game.choose("ours")
        assert.equals(0, game.reloads)
        assert.equals(
            "This did not turn off Daylight SPF. Turn it off yourself, then type /reload.",
            game.question().row.does
        )
        assert.is_not_nil(game.again())
    end)

    it("hands an error to the error handler, and does not reload", function()
        local game = start({ "DaylightSPF" })
        game.session.env.C_AddOns.DisableAddOn = function()
            error("no")
        end
        game.choose("ours")
        assert.equals(0, game.reloads)
        assert.equals(1, #game.session:errors())
    end)

    it("the other plugins: kept for this character, and never a word about it again", function()
        local game = start(BOTH)
        game.choose("theirs")
        for _ = 1, 2 do
            assert.is_nil(game.question())
            assert.are.same({}, game.session.world.addonCalls)
            assert.equals(0, #game.session:chat())
            assert.equals(0, #game.session.world.hooks)
            assert.is_not_nil(game.page(THEIRS))
            assert.is_not_nil(game.again())
            game = start(BOTH, { char = own(game), welcome = kept(game) })
        end
    end)

    it("an answer from before this window counts too", function()
        local game = start(BOTH, { char = { theirs = { DaylightPolestar = true, DaylightSPF = true } } })
        assert.is_nil(game.question())
        assert.equals(0, #game.session:chat())
    end)

    it("comes again for another rival than the ones that were answered for", function()
        local game = start({ "DaylightPolestar" }, { char = { theirs = { DaylightPolestar = true } } })
        assert.is_nil(game.question())
        game = start(BOTH, { char = own(game), welcome = kept(game) })
        assert.equals(THEIRS, game.question().row.heading)
    end)

    it("forgets the answer when they are gone: we work, and say a line if they come back", function()
        local game = start({}, { char = { theirs = { DaylightPolestar = true, ["skins:polestar"] = true } } })
        assert.is_true(game.ns.Dock.State().placed)
        assert.is_nil(next(own(game).theirs))
        assert.is_not_nil(start({ "DaylightPolestar" }, { char = own(game) }).question())
    end)

    it("Not now changes nothing. Each login then says one line", function()
        local game = start(BOTH)
        game.answer("Not now")
        assert.is_nil(game.question())
        game.second()
        assert.is_nil(game.question())
        local says = THEIRS .. " do the same work, so Guide Tandem does nothing. Type /dui tandem overlaps to choose."
        assert.equals(1, lines(game, says))
        assert.is_nil((own(game) or {}).theirs)
        local again = start(BOTH, { char = own(game), welcome = kept(game) })
        assert.is_nil(again.question())
        assert.equals(1, #again.session:chat())
        assert.equals(1, lines(again, says))
    end)

    it("opens again from the page and with /dui tandem overlaps, also after an answer", function()
        local game = start(BOTH, { char = { theirs = { DaylightPolestar = true, DaylightSPF = true } } })
        game.again().func()
        assert.equals("theirs", game.question().row.picked)
        game.answer("Not now")
        assert.equals(0, #game.session:chat())
        assert.is_true(own(game).theirs.DaylightSPF)
        game.dui.fake.commands.tandem("overlaps")
        game.choose("ours")
        assert.equals(1, game.reloads)
    end)

    it("opens from the page after the fight, and the page says so", function()
        local game = start(BOTH, { char = { theirs = { DaylightPolestar = true, DaylightSPF = true } } })
        game.session:setCombat(true)
        game.again().func()
        assert.is_nil(game.question())
        assert.is_not_nil(game.page("The question comes when it ends"))
        game.session:setCombat(false)
        assert.is_not_nil(game.question())
        assert.is_nil(game.page("The question comes when it ends"))
    end)

    it("comes after the question which guide, in one window, with what is in the way of that guide", function()
        local game = start({ "RXPGuides", "DaylightAddonSkins" }, { skins = { Polestar = false } })
        assert.are.same({ "Polestar", "RestedXP" }, game.question().guides)
        game.answer("RestedXP")
        assert.is_not_nil(string.find(game.question().row.why, "the look of RestedXP", 1, true))
        game.choose("ours")
        assert.equals(1, game.reloads)
        assert.is_false(game.dui.fake.modules.DaylightAddonSkins.db.RXPGuides)
    end)

    it("/dui tandem alone opens the options", function()
        local game = start({})
        game.dui.fake.commands.tandem("")
        assert.equals("GuideTandem.main", game.dui.fake.opened.page)
        assert.is_false(game.view.up())
    end)
end)
