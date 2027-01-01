-- The window for the welcome and the news (ADR-0198) on Sundry's copy of it, and Sundry's welcome.
local Checks = dofile("tests/lib/welcome_checks.lua")

Checks.run({ describe = describe, it = it, assert = assert, Harness = Harness }, "addons/Sundry/Welcome/Window.lua")
if not Checks.wired("Sundry") then
    pending("Sundry's own part of the window: its .toc does not load it yet")
    return
end

local Boot = dofile("tests/Sundry/boot.lua")

-- opts as Boot.start; welcome = what the shared window has kept.
local function start(opts)
    opts = opts or {}
    local events
    opts.install = function(game)
        events = Checks.events(game.session)
        game.session.world.saved.SundryWelcomeDB = opts.welcome
        local env = game.session.env -- what invite by whisper needs
        env.C_PartyInfo = env.C_PartyInfo or {}
        env.C_PartyInfo.InviteUnit = function() end
        env.LE_PARTY_CATEGORY_HOME = 1
    end
    local game = Boot.start(Harness, opts)
    events.loaded("Sundry")
    game.events = events
    game.lib = game.session.env.LibStub("V2Welcome-1.0")
    game.view = Checks.view(game.session, game.lib)
    game.login()
    game.before = game.ownFrames()
    events.enter()
    return game
end

describe("Sundry's welcome", function()
    it("shows a new player the helpers, and a switch there is the helper's own", function()
        local game = start()
        assert.equals("Sundry", game.view.name())
        game.view.press("Next")
        game.view.press("Next")
        local card = game.view.cards()[1]
        assert.equals("Invite by whisper", card.title)
        assert.is_false(card.switch.on)
        card.switch:Click("LeftButton")
        assert.is_true(game.ns.Get("invite"))
        assert.is_true(game.view.cards()[1].switch.on)
        game.view.press("Done")
        assert.is_true(game.session.env.SundryWelcomeDB.welcomed)
        assert.are.same({}, game.session:errors())
    end)

    it("names a helper for each feature, with a default for its switch and a page that is there", function()
        local game = start()
        local pages = {}
        for _, page in ipairs(game.module.options.pages) do
            pages["Sundry." .. page.id] = true
        end
        for _, page in ipairs(game.ns.WelcomeWords.pages) do
            for _, feature in ipairs(page.features) do
                assert.is_true(pages[feature.page], feature.id)
                assert.not_equal("This helper is not there.", game.lib.offers.Sundry.Why(feature))
                if feature.switch then
                    assert.equals(feature.switch.off, game.module.defaults[feature.switch.key], feature.id)
                end
            end
        end
    end)

    it("says it on the card when the game lacks what a helper needs", function()
        local game = start()
        game.ns.broken.invite = "an error"
        game.view.press("Next")
        game.view.press("Next")
        local card = game.view.cards()[1]
        assert.is_nil(card.switch)
        assert.is_not_nil(string.find(card.note, "Type /reload", 1, true))
    end)

    it("does not come for a character that has used it, and then there is no frame of ours", function()
        local game = start({ char = {} })
        assert.is_false(game.view.up())
        assert.is_true(game.session.env.SundryWelcomeDB.welcomed)
        assert.equals(game.before, game.ownFrames())
        assert.equals(0, game.events.tickers())
    end)

    it("opens with /dui sundry welcome, and /dui sundry alone opens the options", function()
        local game = start({ char = {} })
        game.dui.fake.commands.sundry("")
        assert.equals("Sundry.overview", game.dui.fake.opened.page)
        assert.is_false(game.view.up())
        game.dui.fake.commands.sundry("Welcome")
        assert.equals("Welcome", game.view.title())
    end)

    it("has its buttons and the switch for the news on the Overview page", function()
        local game = start({ char = {} })
        local items = {}
        for _, item in ipairs(game.module.options.pages[1].groups[2].items) do
            items[item.label] = item
            assert.is_false(item.hidden())
        end
        items["Overlaps with other AddOns"].func()
        assert.equals("Overlaps with other AddOns", game.view.title())
        game.view.press("Close")
        local news = items["Show what's new after updates"]
        assert.is_true(news.get())
        news.set(false)
        assert.is_false(news.get())
        assert.is_false(game.session.env.SundryWelcomeDB.news)
    end)
end)
