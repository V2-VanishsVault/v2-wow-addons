-- Polestar in DaylightUI's look (Guides/PolestarLook.lua, Guides/PolestarControls.lua): the skin, its
-- colors, the switch and the player's own skin.
local Boot = dofile("tests/GuideTandem/boot.lua")
local Other = dofile("tests/GuideTandem/other_guide.lua")

local ID = Boot.ID

local function shellOf(game, frame)
    for _, skin in ipairs(game.dui.fake.skins) do
        if skin.frame:GetParent() == frame and skin.opts.window and not skin.opts.noBorder then
            return skin.frame
        end
    end
end

describe("the look", function()
    it("puts our skin in Polestar and paints its windows with DaylightUI's shell", function()
        local game = Boot.start(Harness)
        assert.equals(ID, game.polestar.Theme.SkinId())
        local shell = shellOf(game, game.frame)
        assert.is_true(shell:IsShown())
        assert.is_false(game.frame.psGround)
        assert.is_nil(game.page())
        assert.are.same({}, game.session:errors())
        local other = game.polestar.fake.window("toast")
        assert.is_not_nil(shellOf(game, other))
    end)

    it("gives Polestar DaylightUI's colors and font", function()
        local game = Boot.start(Harness, {
            daylight = {
                general = { accentStops = { { 0.1, 0.2, 0.3 }, { 0.4, 0.5, 0.6 } } },
            },
        })
        local tokens = game.polestar.fake.tokens
        assert.are.same({ 0.9, 0.6, 0.3, 1 }, tokens.accent)
        assert.are.same({ 0.4, 0.5, 0.6, 1 }, tokens.accent2)
        assert.are.same({ 1, 1, 1, 1 }, tokens.text)
        assert.are.same({ 0, 0, 0, 1 }, tokens.onAccent)
        assert.are.same({ regular = "Fonts\\FRIZQT__.TTF" }, game.polestar.fake.font)
    end)

    it("lays a see-through color over the window's, and leaves out one that is no color", function()
        local game = Boot.start(Harness, { login = false })
        game.dui.API.CardColors = function()
            return { window = { 0, 0, 0, 1 }, card = { 1, 1, 1, 0.1 }, control = { 2, 1, 1, 1 }, stage = { "x" } }
        end
        game.login()
        local tokens = game.polestar.fake.tokens
        assert.are.same({ 0.1, 0.1, 0.1, 1 }, tokens.panel)
        assert.are.same({ 1, 1, 1, 1 }, tokens.panelAlt)
        assert.is_nil(tokens.sky)
        assert.is_nil(tokens.sidebar)
        assert.equals(ID, game.polestar.Theme.SkinId())
    end)

    it("keeps Polestar's own fonts where the letters need them", function()
        for _, locale in ipairs({ "koKR", "zhCN", "zhTW", "jaJP" }) do
            local game = Boot.start(Harness, { login = false })
            game.session.env.GetLocale = function()
                return locale
            end
            game.login()
            assert.is_nil(game.polestar.fake.font)
            assert.is_not_nil(game.polestar.fake.tokens)
        end
    end)

    it("paints again once when DaylightUI's look changes", function()
        local game = Boot.start(Harness)
        local before = game.polestar.fake.refreshes
        game.dui.API.Accent = function()
            return 0.2, 0.3, 0.4
        end
        for _ = 1, 5 do
            game.dui.fake.fire("StyleChanged")
        end
        game.session:flush()
        assert.equals(before + 1, game.polestar.fake.refreshes)
        assert.are.same({ 0.2, 0.3, 0.4, 1 }, game.polestar.fake.tokens.accent)
    end)

    it("draws no ground on a window that has none", function()
        local game = Boot.start(Harness)
        local shell = shellOf(game, game.frame)
        game.frame.psBare = true
        game.polestar.fake.paint(game.frame)
        assert.is_false(shell:IsShown())
        game.frame.psBare = nil
        game.polestar.fake.paint(game.frame)
        assert.is_true(shell:IsShown())
    end)
end)

describe("the switch", function()
    it("gives the player's own skin back, and is quiet after that", function()
        local game = Boot.start(Harness, { settings = { ["ui.skin"] = "hearth" } })
        local shell = shellOf(game, game.frame)
        game.set("look_polestar", false)
        assert.equals("hearth", game.polestar.fake.stored["ui.skin"])
        assert.is_false(shell:IsShown())
        assert.is_true(game.frame.psGround)
        local before = game.polestar.fake.refreshes
        game.dui.fake.fire("StyleChanged")
        game.session:flush()
        assert.equals(before, game.polestar.fake.refreshes)
        game.set("look_polestar", true)
        assert.equals(ID, game.polestar.Theme.SkinId())
        assert.is_true(shell:IsShown())
        assert.are.same({}, game.session:errors())
    end)

    it("leaves a player without a saved skin without one", function()
        local game = Boot.start(Harness)
        game.set("look_polestar", false)
        assert.is_nil(game.polestar.fake.stored["ui.skin"])
    end)

    it("does nothing at all in Polestar while it is off", function()
        local game = Boot.start(Harness, { saved = { look_polestar = false }, settings = { ["ui.skin"] = "hearth" } })
        assert.equals("hearth", game.polestar.fake.stored["ui.skin"])
        assert.is_nil(game.polestar.Theme.SkinInfo(ID))
        assert.is_nil(shellOf(game, game.frame))
    end)

    it("takes our skin out of the saved settings at logout, and comes back at login", function()
        local game = Boot.start(Harness, { settings = { ["ui.skin"] = "hearth" } })
        game.session:fire("PLAYER_LOGOUT")
        assert.equals("hearth", game.polestar.fake.stored["ui.skin"])
        assert.is_true(game.ns.Get("look_polestar"))
        local again = Boot.start(Harness, {
            saved = game.dui.fake.saved[Boot.ADDON],
            settings = game.polestar.fake.stored,
        })
        assert.equals(ID, again.polestar.Theme.SkinId())
        again.set("look_polestar", false)
        assert.equals("hearth", again.polestar.fake.stored["ui.skin"])
    end)

    it("goes off when the player picks another skin in Polestar", function()
        local game = Boot.start(Harness, { settings = { ["ui.skin"] = "hearth" } })
        game.polestar.Set("ui.skin", "polestar")
        game.session:flush()
        assert.is_false(game.ns.Get("look_polestar"))
        assert.equals("polestar", game.polestar.fake.stored["ui.skin"])
    end)

    it("stays on over another Polestar profile, and knows that profile's skin", function()
        local game = Boot.start(Harness, {
            settings = { ["ui.skin"] = "hearth" },
            polestar = { profiles = { Raid = { ["ui.skin"] = "polestar" } } },
        })
        game.polestar.Profiles.Switch("Raid")
        game.session:flush()
        assert.equals(ID, game.polestar.Theme.SkinId())
        assert.is_true(game.ns.Get("look_polestar"))
        game.set("look_polestar", false)
        assert.equals("polestar", game.polestar.fake.stored["ui.skin"])
    end)

    local function skinOf(game, profile)
        local settings = game.polestar.DB().profiles[profile]
        return settings.ui and settings.ui.skin
    end

    it("leaves no Polestar profile with our skin: not the one left, nor at logout", function()
        local game = Boot.start(Harness, {
            settings = { ["ui.skin"] = "hearth" },
            polestar = { profiles = { Raid = { ["ui.skin"] = "polestar" }, Plain = {} } },
        })
        local profiles = game.polestar.Profiles
        profiles.Switch("Raid")
        assert.equals("hearth", skinOf(game, "Default")) -- at once, not at logout
        game.session:flush()
        assert.equals(ID, game.polestar.Theme.SkinId())
        profiles.Switch("Plain")
        game.session:flush()
        assert.equals("polestar", skinOf(game, "Raid"))
        profiles.Switch("Default")
        game.session:flush()
        assert.is_nil(skinOf(game, "Plain"))
        assert.equals(ID, game.polestar.Theme.SkinId())
        game.session:fire("PLAYER_LOGOUT")
        assert.equals("hearth", game.polestar.fake.stored["ui.skin"])
        assert.equals("polestar", skinOf(game, "Raid"))
        assert.is_true(game.ns.Get("look_polestar"))
        assert.are.same({}, game.session:errors())
    end)

    it("goes off when a saved setup brings another skin, and stays on over one that brings none", function()
        local function restore(values)
            local game = Boot.start(Harness, { settings = { ["ui.skin"] = "hearth" } })
            game.polestar.UI.LayoutCard.Restore({ keys = { "ui.skin", "ui.width" }, values = values })
            game.session:flush()
            assert.are.same({}, game.session:errors())
            return game
        end
        local game = restore({ ["ui.skin"] = "polestar", ["ui.width"] = 400 })
        assert.is_false(game.ns.Get("look_polestar"))
        assert.equals("polestar", game.polestar.fake.stored["ui.skin"])
        for _, skin in ipairs({ "hearth", false }) do -- the one they had; a reset
            game = restore({ ["ui.skin"] = skin or nil, ["ui.width"] = 400 })
            assert.is_true(game.ns.Get("look_polestar"))
            assert.equals(ID, game.polestar.Theme.SkinId())
            game.set("look_polestar", false)
            assert.equals(skin or nil, game.polestar.fake.stored["ui.skin"])
        end
    end)

    it("leaves no saved setup with our skin: not after another profile, the switch or a logout", function()
        local ways = {
            function(game)
                game.polestar.Profiles.Switch("Raid")
            end,
            function(game)
                game.set("look_polestar", false)
            end,
            function(game)
                game.session:fire("PLAYER_LOGOUT")
            end,
        }
        for _, leave in ipairs(ways) do
            local game = Boot.start(Harness, {
                settings = { ["ui.skin"] = "hearth" },
                polestar = { profiles = { Raid = { ["ui.skin"] = "polestar" } } },
            })
            local setup = game.polestar.UI.LayoutCard.Take("mine")
            assert.equals(ID, setup.values["ui.skin"])
            leave(game)
            game.session:flush()
            assert.equals("hearth", setup.values["ui.skin"])
            game.session:fire("PLAYER_LOGOUT")
            assert.equals("hearth", setup.values["ui.skin"])
            assert.are.same({}, game.session:errors())
        end
    end)

    it("two changes of the profile in one frame lose no skin", function()
        local game = Boot.start(Harness, {
            settings = { ["ui.skin"] = "hearth" },
            polestar = { profiles = { Raid = { ["ui.skin"] = "polestar" } } },
        })
        game.polestar.Profiles.Switch("Raid")
        game.polestar.Profiles.Switch("Default")
        game.session:flush()
        assert.equals("polestar", skinOf(game, "Raid"))
        game.set("look_polestar", false)
        assert.equals("hearth", game.polestar.fake.stored["ui.skin"])
    end)

    it("a copy of the profile in use gets the player's own skin, also after a rename", function()
        local game = Boot.start(Harness, {
            settings = { ["ui.skin"] = "hearth" },
            polestar = { profiles = { Raid = { ["ui.skin"] = "polestar" } } },
        })
        local profiles = game.polestar.Profiles
        profiles.New("Second", "Default")
        assert.equals("hearth", skinOf(game, "Second"))
        profiles.Copy("Default", "Raid")
        assert.equals("hearth", skinOf(game, "Raid"))
        profiles.Rename("Second", "Third")
        profiles.Switch("Third")
        game.session:flush()
        profiles.Rename("Third", "Fourth")
        game.set("look_polestar", false)
        assert.equals("hearth", game.polestar.fake.stored["ui.skin"])
        profiles.Switch("Default")
        game.session:flush()
        assert.equals("hearth", game.polestar.fake.stored["ui.skin"])
        assert.is_false(game.ns.Get("look_polestar"))
    end)

    it("knows the player's skin after DaylightUI changed its own profile", function()
        local game = Boot.start(Harness, { settings = { ["ui.skin"] = "hearth" } })
        game.ns.Set("skinBefore", nil)
        game.set("look_polestar", false)
        assert.equals("hearth", game.polestar.fake.stored["ui.skin"])
    end)

    it("works with a Polestar that shows no profiles", function()
        local game = Boot.start(Harness, {
            settings = { ["ui.skin"] = "hearth" },
            before = function(game)
                game.polestar.DB = nil
            end,
        })
        game.set("look_polestar", false)
        assert.equals("hearth", game.polestar.fake.stored["ui.skin"])
        assert.are.same({}, game.session:errors())
    end)

    it("goes on when the player picks our skin in Polestar's menu", function()
        local game = Boot.start(Harness)
        game.set("look_polestar", false)
        game.polestar.Set("ui.skin", ID)
        game.session:flush()
        assert.is_true(game.ns.Get("look_polestar"))
    end)

    it("does not when another guide is set up: the player's own skin comes back", function()
        local game = Other.start(Harness, { char = { guide = "polestar" }, settings = { ["ui.skin"] = "hearth" } })
        assert.equals(ID, game.polestar.Theme.SkinId())
        game.pick("compass")
        assert.equals("hearth", game.polestar.fake.stored["ui.skin"])
        game.set("look_polestar", false)
        game.polestar.Set("ui.skin", ID)
        game.session:flush()
        assert.is_false(game.ns.Get("look_polestar"))
        assert.are_not.equal(ID, game.polestar.fake.stored["ui.skin"])
        assert.are.same({}, game.session:errors())
    end)
end)

describe("a fault of ours in the look", function()
    it("in a window: is reported once, Polestar's own drawing stands in, and the page says so", function()
        local game = Boot.start(Harness, { login = false })
        local skin = game.dui.API.Skin
        game.dui.API.Skin = function(frame, opts)
            if opts.noBorder then
                return skin(frame, opts)
            end
            error("no shell today", 0)
        end
        game.login()
        game.polestar.fake.window("window")
        assert.are.same({ "no shell today" }, game.session:errors())
        assert.is_true(game.frame.psGround)
        assert.equals(ID, game.polestar.Theme.SkinId()) -- the colors stay
        assert.are.same({}, game.polestar.fake.chat)
        assert.is_not_nil(game.page("An error in " .. Boot.TITLE))
        assert.equals("guide", game.ns.Dock.State().shown) -- the tabs are another part
    end)

    it("in the colors: is reported, and Polestar's own colors stand in", function()
        local game = Boot.start(Harness, { login = false })
        game.dui.API.Colors = function()
            error("no colors", 0)
        end
        game.login()
        assert.are.same({ "no colors" }, game.session:errors())
        assert.is_nil(game.polestar.fake.tokens)
        assert.equals(ID, game.polestar.Theme.SkinId())
    end)

    it("a skin that Polestar refuses reaches the error handler, not only the chat", function()
        local game = Boot.start(Harness, { login = false })
        game.polestar.Theme.RegisterSkin = function()
            return false, "not today"
        end
        game.login()
        assert.equals(1, #game.session:errors())
        assert.is_true(string.find(game.session:errors()[1], "not today", 1, true) ~= nil)
        assert.is_not_nil(game.page("did not take the look"))
        assert.is_nil(game.polestar.fake.stored["ui.skin"])
    end)
end)

describe("Polestar's controls", function()
    local CARD = {
        window = { 0.1, 0.1, 0.1, 1 },
        card = { 1, 1, 1, 0.1 },
        cardEdge = { 0.2, 0.3, 0.4, 0.5 },
        cardLit = { 1, 1, 1, 0.1 },
        control = { 0.3, 0.2, 0.1, 1 },
        list = { 0.05, 0.05, 0.05, 1 },
        track = { 0.4, 0.4, 0.4, 0.4 },
    }
    local GRAY = { 0.5, 0.5, 0.5, 1 }

    local function start(opts)
        opts = opts or {}
        opts.login = false
        local game = Boot.start(Harness, opts)
        game.dui.API.CardColors = function()
            return CARD
        end
        return game.login()
    end
    local function pieces(_, frame)
        return frame.psKit and frame.psKit[ID] or {}
    end
    local function color(texture)
        return { texture:GetVertexColor() }
    end

    it("buttons: DaylightUI's fill and edge, a light line, the accent under the mouse", function()
        local game = start()
        for _, kind in ipairs({ "button", "dropdown", "tile" }) do
            local button = game.polestar.fake.control(kind)
            assert.are.same(CARD.control, color(button.psSkin.bg))
            assert.are.same(CARD.cardEdge, color(button.psBorder[1]))
            local own = pieces(game, button)
            assert.are.same(CARD.cardLit, color(own.light))
            assert.equals(0.5, own.light:GetHeight()) -- one pixel, as Polestar counts them
            assert.equals(4, #own.glow)
            assert.equals("HIGHLIGHT", (own.glow[1]:GetDrawLayer()))
            assert.are.same({ 0.9, 0.6, 0.3, 1 }, color(own.glow[1]))
        end
        assert.are.same({}, game.session:errors())
    end)

    it("a box to type in has the accent around it while it is in use", function()
        local game = start()
        local box = game.polestar.fake.control("editbox")
        assert.are.same(CARD.cardEdge, color(box.psBorder[1]))
        box.psFocused = true
        game.polestar.fake.paint(box)
        assert.are.same({ 0.9, 0.6, 0.3, 1 }, color(box.psBorder[1]))
    end)

    it("the player's own accent from Polestar stays", function()
        local game = start({ settings = { ["ui.accent"] = { 0.1, 0.9, 0.2 } } })
        local tab = game.polestar.fake.control("tab", { psSelected = true })
        assert.are.same({ 0.1, 0.9, 0.2, 1 }, color(pieces(game, tab).line))
        local box = game.polestar.fake.control("editbox", { psFocused = true })
        assert.are.same({ 0.1, 0.9, 0.2, 1 }, color(box.psBorder[1]))
    end)

    it("a tab has our line instead of Polestar's, only while it is the open one", function()
        local game = start()
        local tab = game.polestar.fake.control("tab", { psSelected = true })
        assert.is_true(pieces(game, tab).line:IsShown())
        assert.is_false(tab.psSkin.bar:IsShown())
        tab.psSelected = false
        game.polestar.fake.paint(tab)
        assert.is_false(pieces(game, tab).line:IsShown())
    end)

    it("tick boxes keep Polestar's tick, and its own drawing over the open world", function()
        local game = start()
        local box = game.polestar.fake.control("checkbox").psSkin.box
        assert.are.same(CARD.control, color(box.psSkin.bg))
        assert.are.same(CARD.cardEdge, color(box.psBorder[1]))
        box = game.polestar.fake.control("checkbox", { psOnWorld = true }).psSkin.box
        assert.are.same(GRAY, color(box.psSkin.bg))
    end)

    it("scroll bars, panels, menus and wells", function()
        local game = start()
        local bar = game.polestar.fake.control("scrollbar")
        assert.are.same(CARD.track, color(pieces(game, bar).track))
        local panel = game.polestar.fake.control("panel")
        assert.are.same(CARD.card, color(panel.psSkin.bg))
        local menu = game.polestar.fake.control("panel", { psMenu = true })
        assert.equals(1, color(menu.psSkin.bg)[4]) -- never see-through
        local inset = game.polestar.fake.control("inset")
        assert.are.same(CARD.list, color(inset.psSkin.bg))
        panel.psBare = true
        game.polestar.fake.paint(panel)
        assert.is_false(panel.psSkin.bg:IsShown())
        assert.is_false(pieces(game, panel).light:IsShown())
    end)

    it("go with the skin", function()
        local game = start()
        local button = game.polestar.fake.control("button")
        local tab = game.polestar.fake.control("tab", { psSelected = true })
        local own = pieces(game, button)
        game.set("look_polestar", false)
        assert.are.same(GRAY, color(button.psSkin.bg))
        assert.is_false(own.light:IsShown())
        assert.is_false(own.glow[1]:IsShown())
        assert.is_false(pieces(game, tab).line:IsShown())
        assert.is_true(tab.psSkin.bar:IsShown())
    end)

    it("read DaylightUI's colors once for a repaint, and again when they change", function()
        local game = start()
        local reads = 0
        game.dui.API.CardColors = function()
            reads = reads + 1
            return { control = { 1, 0, 0, 1 }, cardEdge = { 0, 1, 0, 1 }, window = { 0, 0, 0, 1 } }
        end
        local buttons = {}
        for i = 1, 20 do
            buttons[i] = game.polestar.fake.control("button")
        end
        assert.equals(0, reads) -- the mark of the current step has read them
        game.dui.fake.fire("StyleChanged")
        game.session:flush()
        assert.are.same({ 1, 0, 0, 1 }, color(buttons[20].psSkin.bg))
        assert.equals(2, reads) -- the skin's colors, and the controls'
    end)

    it("a color that is no color leaves Polestar's own drawing", function()
        local game = start()
        game.dui.API.CardColors = function()
            return { control = { "x" } }
        end
        game.dui.fake.fire("StyleChanged")
        game.session:flush()
        assert.are.same(GRAY, color(game.polestar.fake.control("button").psSkin.bg))
        assert.are.same({}, game.session:errors())
    end)

    it("an error of ours is reported once, and Polestar's own drawing stands in for all of them", function()
        local game = start()
        local before = game.polestar.fake.control("button")
        game.dui.API.PaintAccent = function()
            error("no paint", 0)
        end
        local after = game.polestar.fake.control("button")
        game.polestar.fake.control("tab", { psSelected = true })
        game.session:flush()
        assert.are.same({ "no paint" }, game.session:errors())
        for _, button in ipairs({ before, after }) do
            assert.are.same(GRAY, color(button.psSkin.bg))
            assert.is_false(pieces(game, button).light:IsShown())
        end
        assert.equals(ID, game.polestar.Theme.SkinId()) -- Polestar did not switch the skin off
        assert.are.same({}, game.polestar.fake.chat)
        assert.is_false(game.frame.psGround) -- the windows are another part
        assert.is_not_nil(game.page("the look of the buttons"))
    end)
end)
