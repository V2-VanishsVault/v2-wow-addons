-- Other AddOns that do the same work (Core/Rivals.lua): ours or theirs, never both (ADR-0122), and the question which
-- one to use (ADR-0124).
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

local function lines(game, words)
    local n = 0
    for _, line in ipairs(game.session:chat()) do
        n = n + (string.find(line, words, 1, true) and 1 or 0)
    end
    return n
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
    assert.is_not_nil(string.find(game.question().text, title, 1, true))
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
        assert.are.same({ "Not now", "Guide Tandem", "Daylight Polestar and Daylight SPF" }, game.question().words)
        assert.equals(0, #game.session.world.hooks)
        game = start({ "KstyleUI_Skins", "DaylightPolestar", "ZygorForgeSkin" })
        assert.is_not_nil(game.page("Daylight Polestar, Zygor Forge Skin and KstyleUI's skins do the same work"))
        assert.is_not_nil(game.question().buttons["The other plugins"]) -- the names would not fit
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

describe("the question which plugin to use", function()
    local BOTH = { "DaylightPolestar", "DaylightSPF" }
    local THEIRS = "Daylight Polestar and Daylight SPF"
    local ME = "Player-1-00000001"

    local function own(game)
        return game.session.env[Boot.ADDON .. "CharDB"]
    end

    it("says before the click what is turned off, for whom, and that the game reloads", function()
        local question = start(BOTH).question()
        assert.equals("Which plugin do you want to use?", question.title)
        for _, words in ipairs({
            "Daylight Polestar: the look of Polestar",
            "Daylight SPF: the look of Shortest Path Forever",
            "the game reloads at once",
            "It turns off Daylight Polestar and Daylight SPF for this character.",
        }) do
            assert.is_not_nil(string.find(question.text, words, 1, true))
        end
    end)

    it("Guide Tandem turns them off for this character only, saves that, and reloads, all in the one click", function()
        local game = start(BOTH, { char = { theirs = { DaylightPolestar = true } } })
        game.answer("Guide Tandem")
        assert.are.same({
            { "DisableAddOn", "DaylightPolestar", 2, ME },
            { "DisableAddOn", "DaylightSPF", 2, ME },
            { "SaveAddOns" },
            { "macro /reload" },
        }, game.session.world.addonCalls)
        assert.is_nil(next(own(game).theirs))
        assert.is_nil(game.question())
        assert.are.same({}, game.session:errors())
        local after = start({}, { char = own(game) })
        assert.is_nil(after.question())
        assert.is_true(after.ns.Dock.State().placed)
    end)

    it("never turns Addon Skins off: only its switch for this guide, and says that this is for the profile", function()
        local game = start({ "DaylightAddonSkins" })
        local text = game.question().text
        assert.is_not_nil(string.find(text, "it turns off only the switch for Polestar.", 1, true))
        assert.is_not_nil(string.find(text, "all characters with this profile", 1, true))
        game.answer("Guide Tandem")
        assert.are.same({ { "SaveAddOns" }, { "macro /reload" } }, game.session.world.addonCalls)
        assert.are.same({ Polestar = false }, game.dui.fake.modules.DaylightAddonSkins.db)
    end)

    it("asks about an AddOn and a part of Addon Skins in one window, and turns both off in one click", function()
        local game = start({ "DaylightSPF", "DaylightAddonSkins" })
        assert.is_not_nil(game.question().buttons["Daylight SPF and Addon Skins"])
        game.answer("Guide Tandem")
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

    it("offers no button that cannot do it, and says what to turn off and where", function()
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
            assert.is_nil(game.question().buttons["Guide Tandem"])
            assert.is_not_nil(string.find(game.question().text, case[3], 1, true))
            assert.equals(0, #game.keys)
        end
    end)

    it("does not reload when the game did not turn one off, and says so", function()
        local game = start(BOTH)
        local disable = game.session.env.C_AddOns.DisableAddOn
        game.session.env.C_AddOns.DisableAddOn = function(name, ...)
            if name ~= "DaylightSPF" then
                disable(name, ...)
            end
        end
        game.answer("Guide Tandem")
        assert.equals(0, game.reloads)
        assert.equals(1, lines(game, "This did not turn off Daylight SPF. Turn it off yourself, then type /reload."))
        assert.is_nil(game.question())
        assert.is_not_nil(game.again())
    end)

    it("hands an error to the error handler, and does not reload", function()
        local game = start({ "DaylightSPF" })
        game.session.env.C_AddOns.DisableAddOn = function()
            error("no")
        end
        game.answer("Guide Tandem")
        assert.equals(0, game.reloads)
        assert.equals(1, #game.session:errors())
    end)

    it("asks the player to type /reload when only our own button hears the click", function()
        local game = start({ "DaylightSPF" })
        game.question().buttons["Guide Tandem"]:Click("LeftButton")
        game.session:flush()
        assert.equals("SaveAddOns", game.session.world.addonCalls[2][1])
        assert.equals(0, game.reloads)
        assert.equals(1, lines(game, "Type /reload to finish."))
    end)

    it("the other plugins: kept for this character, and never a word about it again", function()
        local game = start(BOTH)
        game.answer(THEIRS)
        for _ = 1, 2 do
            assert.is_nil(game.question())
            assert.are.same({}, game.session.world.addonCalls)
            assert.equals(0, #game.session:chat())
            assert.equals(0, #game.session.world.hooks)
            assert.is_not_nil(game.page(THEIRS))
            assert.is_not_nil(game.again())
            game = start(BOTH, { char = own(game) })
        end
    end)

    it("comes again for another rival than the ones that were answered for", function()
        local game = start({ "DaylightPolestar" }, { char = { theirs = { DaylightPolestar = true } } })
        assert.is_nil(game.question())
        game = start(BOTH, { char = own(game) })
        assert.is_not_nil(game.question().buttons[THEIRS])
    end)

    it("forgets the answer when they are gone: we work, and ask if they come back", function()
        local game = start({}, { char = { theirs = { DaylightPolestar = true, ["skins:polestar"] = true } } })
        assert.is_true(game.ns.Dock.State().placed)
        assert.is_nil(next(own(game).theirs))
        assert.is_not_nil(start({ "DaylightPolestar" }, { char = own(game) }).question())
    end)

    it("keeps the answer for a part of Addon Skins that is still on", function()
        local game = start({ "DaylightAddonSkins" })
        game.answer("Addon Skins")
        game = start({ "DaylightAddonSkins" }, { char = own(game) })
        assert.is_nil(game.question())
        assert.is_not_nil(game.page("Addon Skins changes Polestar"))
    end)

    it("Not now and Escape change nothing, say one line, and ask again at the next login", function()
        for _, how in ipairs({ "button", "key" }) do
            local game = start(BOTH)
            if how == "button" then
                game.answer("Not now")
            else
                assert.is_false(game.session:key(game.question().frame, "ESCAPE"))
            end
            assert.is_nil(game.question())
            game.second()
            assert.is_nil(game.question())
            assert.equals(1, #game.session:chat())
            assert.equals(1, lines(game, "at your next login"))
            assert.are.same({}, game.session.world.addonCalls)
            assert.is_nil((own(game) or {}).theirs)
            assert.is_not_nil(start(BOTH, { char = own(game) }).question())
        end
    end)

    it("opens again from the page, also after an answer, and Not now then keeps that answer", function()
        local game = start(BOTH, { char = { theirs = { DaylightPolestar = true, DaylightSPF = true } } })
        game.again().func()
        assert.is_not_nil(game.question())
        game.answer("Not now")
        assert.is_nil(game.question())
        assert.equals(0, #game.session:chat())
        assert.is_true(own(game).theirs.DaylightSPF)
        game.again().func()
        game.answer("Guide Tandem")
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

    it("stands over DaylightUI's options, which are in DIALOG, and in front of what is beside it", function()
        local game = start(BOTH, { char = { theirs = { DaylightPolestar = true, DaylightSPF = true } } })
        local other = game.session.env.CreateFrame("Frame", nil, game.session.env.UIParent)
        for _ = 1, 2 do
            other:Raise()
            game.again().func()
            local frame = game.question().frame
            assert.equals("FULLSCREEN", frame:GetFrameStrata())
            assert.is_true(frame:IsToplevel())
            assert.is_true(frame._raised > other._raised)
            game.answer("Not now")
        end
    end)

    it("has the unseen secure button only while the mouse is on Guide Tandem", function()
        local game = start(BOTH)
        local buttons = game.question().buttons
        local ours = buttons["Guide Tandem"]
        assert.equals(0, #game.keys) -- a window that covers ours has no such button over it
        game.hover(buttons[THEIRS])
        assert.equals(0, #game.keys)
        for _ = 1, 2 do
            local key = game.hover(ours)
            assert.equals(1, #game.keys)
            assert.equals(key, game.keyOver(ours))
            assert.equals("FULLSCREEN_DIALOG", key:GetFrameStrata()) -- on top, or the click would miss it
            game.unhover(key)
            assert.is_false(key:IsShown())
            assert.equals(0, key:GetNumPoints())
        end
        -- The mouse was gone before the key could take it from the button.
        local key = game.hover(ours)
        key._mouseOver = false
        game.session:script(ours, "OnLeave")
        assert.is_false(key:IsShown())
        -- The window is drawn again under the mouse.
        key = game.hover(ours)
        game.ns.Ask.Follow()
        assert.is_false(key:IsShown())
        assert.are.same({}, game.session.world.addonCalls)
        assert.are.same({}, game.session:errors())
    end)

    it("goes, without an error, when the player picks a guide that nothing is in the way of", function()
        local game = start({ "DaylightAddonSkins", "RXPGuides" }, {
            skins = { Polestar = false },
            char = { guide = "restedxp", theirs = { ["skins:restedxp"] = true } },
        })
        game.again().func()
        local old = game.ns.Rivals.Question()
        game.pick("polestar")
        assert.is_nil(game.question())
        assert.are.same({}, game.session:errors())
        assert.is_false(old.answers[1].reload()) -- nothing to turn off, so no reload
        game.pick("restedxp")
        assert.is_nil(game.question()) -- the answer from before still counts
    end)

    it("lets go of the secure button before a fight, which would lock our window too", function()
        local game = start(BOTH)
        local key = game.hover(game.question().buttons["Guide Tandem"])
        assert.is_true(key:IsShown())
        game.session:setCombat(true)
        assert.is_nil(game.question())
        assert.is_false(key:IsShown())
        assert.equals(0, key:GetNumPoints())
        game.session:setCombat(false)
        assert.equals(key, game.hover(game.question().buttons["Guide Tandem"]))
        game.answer("Not now")
        assert.is_false(key:IsShown())
        assert.equals(0, key:GetNumPoints())
        assert.are.same({}, game.session:errors())
    end)

    it("comes before the question which guide to use, one window at a time", function()
        local game = start({ "DaylightPolestar", "RXPGuides" })
        assert.equals("Which plugin do you want to use?", game.question().title)
        game.answer("Daylight Polestar")
        assert.is_nil(game.question())
        game = start({ "RXPGuides" })
        assert.equals("Which guide do you use?", game.question().title)
        assert.equals(0, #game.keys)
        -- Both are due: a part for a companion does not wait for the guide.
        game = start({ "RXPGuides", "ShortestPathForever", "DaylightAddonSkins" })
        assert.equals("Which plugin do you want to use?", game.question().title)
        game.answer("Addon Skins")
        assert.equals("Which guide do you use?", game.question().title)
    end)

    it("waits for a few seconds after the loading screen", function()
        local game = start(BOTH, { loading = true })
        assert.is_nil(game.question())
        game.session:fire("LOADING_SCREEN_DISABLED")
        assert.is_nil(game.question())
        game.session:flush()
        assert.is_not_nil(game.question())
    end)

    it("waits for DaylightUI's setup guide and for the windows of its plugins, and makes way for them", function()
        local flags = {}
        local game = start(BOTH, {
            more = function(starting)
                starting.dui.fake.setupShown = true
                starting.session.env.DaylightGuides = flags
            end,
        })
        assert.is_nil(game.question())
        local function check(set)
            set(true)
            game.second()
            assert.is_nil(game.question())
            set(false)
            game.second()
            assert.is_not_nil(game.question())
        end
        check(function(on)
            game.dui.fake.setupShown = on
        end)
        check(function(on)
            flags.Another = on
        end)
        for _, name in ipairs({
            "DaylightUIAsk",
            "DaylightUITour",
            "DaylightUITourAsk",
            "DaylightUIQuestieChoice",
            "DaylightAutolootConflictsFrame",
            "DaylightAutolootWhatsNewFrame",
            "DaylightAutolootSourceDialog",
            "GloweyClashWindow",
        }) do
            local box = game.session.env.CreateFrame("Frame", name, game.session.env.UIParent)
            check(function(on)
                box:SetShown(on)
            end)
        end
        assert.are.same({}, game.session:errors())
    end)

    it("leaves Escape to a window of theirs that has just come up", function()
        local game = start(BOTH)
        local box = game.session.env.CreateFrame("Frame", "GloweyClashWindow", game.session.env.UIParent)
        assert.is_true(game.session:key(game.question().frame, "ESCAPE"))
        assert.equals(0, #game.session:chat())
        game.second()
        assert.is_nil(game.question())
        box:Hide()
        game.second()
        assert.is_not_nil(game.question())
    end)

    it("leaves no ticker and no event behind when it is answered", function()
        local game = start(BOTH)
        game.answer(THEIRS)
        for _, ticker in ipairs(game.session.world.tickers or {}) do
            assert.is_true(ticker.cancelled)
        end
        game.session:setCombat(true)
        game.session:setCombat(false)
        assert.is_nil(game.question())
    end)
end)
