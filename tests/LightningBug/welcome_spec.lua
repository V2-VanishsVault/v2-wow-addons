-- The window for the welcome, the news and the overlaps (ADR-0198) on Lightning Bug's copy of it, and what Lightning
-- Bug gives it: its welcome with and without DaylightUI, and the question about BugGrabber.
local Checks = dofile("tests/lib/welcome_checks.lua")

Checks.run(
    { describe = describe, it = it, assert = assert, Harness = Harness },
    "addons/!LightningBug/Welcome/Window.lua"
)
if not Checks.wired("!LightningBug") then
    pending("Lightning Bug's own part of the window: its .toc does not load it yet")
    return
end

local Daylight = dofile("tests/LightningBug/daylight_fake.lua")
local ADDON = "!LightningBug"

-- opts: blocker = BugGrabber took the place first; sack = BugSack is there; installed = BugGrabber is there
-- but off; db = the saved table; dui = DaylightUI runs.
local function start(opts)
    opts = opts or {}
    local session = Harness.new()
    local game = { session = session, events = Checks.events(session), keys = Checks.secure(session) }
    session.world.saved.LightningBugDB = opts.db
    if opts.blocker then
        session:takeHandlerSlot("!BugGrabber", { global = "BugGrabber" })
        session.world.installed.BugSack = opts.sack and { Title = "BugSack" } or nil
    end
    if opts.installed then
        session.world.installed["!BugGrabber"] = { Title = "BugGrabber" }
    end
    session:boot({ ADDON })
    game.events.loaded(ADDON)
    game.ns = session.ns[ADDON]
    game.dui = opts.dui and Daylight.install(session, type(opts.dui) == "table" and opts.dui or nil) or nil
    game.lib = session.env.LibStub("V2Welcome-1.0")
    game.view = Checks.view(session, game.lib)
    session:fire("PLAYER_LOGIN")
    game.events.enter()
    function game.slash(words)
        session.env.SlashCmdList.LIGHTNINGBUG(words)
    end
    function game.chat(words)
        local n = 0
        for _, line in ipairs(session:chat()) do
            n = n + (string.find(line, words, 1, true) and 1 or 0)
        end
        return n
    end
    function game.db()
        return session.env.LightningBugDB
    end
    return game
end

describe("Lightning Bug's welcome", function()
    it("shows alone in the plain look, and in DaylightUI's look with it", function()
        for _, dui in ipairs({ false, true }) do
            local game = start({ dui = dui })
            assert.equals("Lightning Bug", game.view.name())
            assert.equals("Welcome", game.view.title())
            if dui then
                assert.equals(1, #game.dui.skins)
            end
            game.view.press("Next")
            assert.is_true(#game.view.cards() > 0)
            while game.view.button("Next") do
                game.view.press("Next")
            end
            game.view.press("Done")
            assert.is_true(game.db().welcome.welcomed)
            assert.equals(0, game.ns.Capture.internalErrors, game.ns.Capture.lastFault)
        end
    end)

    it("is plain when a part of DaylightUI is not as we know it, and notes why", function()
        local session = Harness.new()
        local events = Checks.events(session)
        session:boot({ ADDON })
        events.loaded(ADDON)
        local dui = Daylight.install(session)
        dui.fail("Skin")
        session:fire("PLAYER_LOGIN")
        events.enter()
        local lib = session.env.LibStub("V2Welcome-1.0")
        assert.is_true(lib.frame:IsVisible())
        assert.is_not_nil(string.find(session.ns[ADDON].Capture.lastFault, "API.Skin failed", 1, true))
    end)

    it("does not come for somebody who has used it, and keeps its state out of the settings", function()
        local first = start()
        first.view.close()
        local again = start({ db = first.db() })
        assert.is_false(again.view.up())
        assert.is_nil(again.ns.Store.DEFAULTS.welcome)
    end)

    it("still comes when the player reloads before it could show", function()
        for _, blocker in ipairs({ false, true }) do
            local session = Harness.new()
            local events = Checks.events(session)
            if blocker then
                session:takeHandlerSlot("!BugGrabber", { global = "BugGrabber" })
            end
            session:boot({ ADDON }) -- the login, and the seconds after the loading screen never pass
            events.loaded(ADDON)
            local db = session:logout().LightningBugDB
            local game = start({ db = db, blocker = blocker })
            assert.equals(2, game.ns.Store.Session())
            assert.equals("Welcome", game.view.title())
        end
    end)

    it("makes room for the window that its button opens, and comes back after it", function()
        local game = start()
        game.view.press("Next")
        game.view.press("Open")
        assert.is_true(game.ns.Window.IsShown())
        assert.is_false(game.view.up())
        game.events.seconds(5)
        assert.is_false(game.view.up())
        game.ns.Window.Hide()
        game.events.seconds(5)
        assert.equals("When something breaks", game.view.title())
        game.session.world.timerErrors = true -- the test error comes in a timer
        game.view.press("Try it") -- opens nothing, so the welcome stays
        assert.is_true(game.view.up())
        assert.equals(0, game.ns.Capture.internalErrors, game.ns.Capture.lastFault)
    end)

    it("opens with /lbug welcome, and from the window's Overview", function()
        local game = start()
        game.view.close()
        game.slash("welcome")
        assert.equals("Welcome", game.view.title())
        game.view.close()
        game.slash("overlaps")
        assert.equals("Overlaps with other AddOns", game.view.title())
    end)

    it("says on the cover that it catches nothing yet while BugGrabber has the place", function()
        local game = start({ blocker = true })
        assert.is_not_nil(string.find(game.lib.parts.cover:GetText(), "BugGrabber does that work now", 1, true))
    end)
end)

describe("the question about BugGrabber", function()
    local function row(game)
        game.slash("overlaps")
        return game.view.rows()[1]
    end

    it("turns it and BugSack off for all characters and reloads, in one click", function()
        local game = start({ blocker = true, sack = true })
        game.view.close()
        assert.equals(0, #game.session.world.addonCalls)
        local entry = row(game)
        assert.is_not_nil(string.find(entry.why, "one place", 1, true))
        entry.pick("ours")
        game.view.press("Change 1 and reload")
        assert.are.same({
            { "DisableAddOn", "!BugGrabber", 1 },
            { "DisableAddOn", "BugSack", 1 },
            { "SaveAddOns" },
        }, { unpack(game.session.world.addonCalls, 1, 3) })
        assert.equals(1, game.keys.reloads)
        assert.equals("ours", game.db().welcome.answer.side)
        assert.equals(0, game.ns.Capture.internalErrors, game.ns.Capture.lastFault)
    end)

    it("names BugSack only where it is, and says in whole sentences when the game refuses", function()
        for _, sack in ipairs({ true, false }) do
            local game = start({ blocker = true, sack = sack })
            game.view.close()
            local entry = row(game)
            entry.pick("ours")
            local does = game.view.rows()[1].does
            assert.equals(sack, string.find(does, "BugSack", 1, true) ~= nil)
            game.session.env.C_AddOns.DisableAddOn = function()
                error("no")
            end
            game.view.press("Change 1 and reload")
            assert.equals(
                "This did not work. Turn off BugGrabber"
                    .. (sack and " and BugSack" or "")
                    .. " in the AddOn list, then type /reload.",
                game.view.rows()[1].does
            )
            assert.equals(0, game.keys.reloads)
        end
    end)

    it("leaves BugGrabber alone when the player keeps it, and then says nothing at a login", function()
        local game = start({ blocker = true })
        game.view.close()
        row(game).pick("theirs")
        game.view.press("Keep it this way")
        assert.equals("theirs", game.db().welcome.answer.side)
        local again = start({ blocker = true, db = game.db() })
        assert.is_false(again.view.up())
        assert.equals(0, again.chat("BugGrabber"))
        assert.equals(0, #again.session.world.addonCalls)
    end)

    it("forgets the answer once BugGrabber is gone, and says it again when that comes back", function()
        local game = start({ blocker = true })
        game.view.close()
        row(game).pick("theirs")
        game.view.press("Keep it this way")
        local off = start({ db = game.db(), installed = true }) -- only switched off: the answer stays
        assert.equals("theirs", off.db().welcome.answer.side)
        local gone = start({ db = off.db() })
        assert.is_nil(gone.db().welcome.answer)
        local back = start({ db = gone.db(), blocker = true })
        assert.is_false(back.view.up())
        assert.equals(1, back.chat("BugGrabber is blocking"))
    end)

    it("has no row without BugGrabber", function()
        local game = start()
        game.view.close()
        assert.is_nil(row(game))
    end)
end)
