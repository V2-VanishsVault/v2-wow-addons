-- The first login with all our AddOns as one game loads them: Lightning Bug first, then DaylightUI, then its plugins in
-- the order of their folders. One window, one line in chat, and every setting of an older player as it was.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Checks = dofile("tests/lib/welcome_checks.lua")

local BUG = "!LightningBug"
local ALL = { BUG, "GuideTandem", "Lustre", "Sundry" }
-- What the harness does not load: the tables of one character.
local OF_CHARACTER = { GuideTandem = "GuideTandemCharDB", Lustre = "LustreFlightDB", Sundry = "SundryCharDB" }

-- opts: addons = which of ours (ALL); saved, char = saved tables by name; settings = those in DaylightUI's profile;
-- daylight = false: without DaylightUI; minor = its API version; blocker = BugGrabber took the errors first.
local function login(opts)
    opts = opts or {}
    local session = Harness.new({ saved = opts.saved })
    local game = { session = session, env = session.env, events = Checks.events(session) }
    Checks.secure(session)
    if opts.blocker then
        session:takeHandlerSlot("!BugGrabber", { global = "BugGrabber" })
    end
    for _, folder in ipairs(opts.addons or ALL) do
        if folder ~= BUG and not game.dui then
            game.dui = Daylight.install(session, { saved = opts.settings, minor = opts.minor })
        end
        if OF_CHARACTER[folder] then
            session.env[OF_CHARACTER[folder]] = (opts.char or {})[OF_CHARACTER[folder]]
        end
        session:load(folder)
        game.events.loaded(folder)
    end
    game.ns = session.ns
    game.lib = session.env.LibStub("V2Welcome-1.0")
    game.view = Checks.view(session, game.lib)
    if game.dui then
        game.dui.fake.login()
    end
    session:fire("PLAYER_LOGIN")
    game.events.enter()
    game.events.seconds(8)
    assert.are.same({}, session:errors())
    if game.ns[BUG] then
        assert.equals(0, game.ns[BUG].Capture.internalErrors, game.ns[BUG].Capture.lastFault)
        assert.equals(0, #game.ns[BUG].Store.Problems())
    end
    return game
end

-- The AddOns that the start window lists, in order. Then the player wants none of them, and nothing else may follow.
local function through(game)
    local names = {}
    if game.view.name() == "Welcome" then
        for _, pick in ipairs(game.lib.parts.offers) do
            if pick:IsVisible() then
                names[#names + 1] = pick.title:GetText()
            end
        end
    else
        names[1] = game.view.name()
    end
    game.view.press("Not now")
    assert.is_false(game.view.up())
    return names
end

local function before() -- saved by the version before there was a welcome
    return {
        saved = {
            LightningBugDB = {
                schema = 1,
                session = 12,
                nextId = 3,
                settings = { sound = "game", chat = true },
                problems = {},
                sessions = {},
                button = { point = "CENTER", relativePoint = "CENTER", x = 5, y = 9 },
                minimap = { hide = true },
            },
            LustreLedgerDB = { version = 1 },
        },
        char = { GuideTandemCharDB = { guide = "polestar" } },
        settings = {
            Lustre = {
                swatches = false,
                borderColor = "class",
                arrows = { all = { shape = "sharp" }, minimap = { on = true } },
                castBar = { icon = true, iconSize = 1.5 },
            },
        },
    }
end

describe("All our AddOns at one login", function()
    it("show a new player one window with all of them, and say in chat how to start a tour later", function()
        local game = login()
        assert.equals("3 new AddOns", game.view.title())
        assert.equals(1, #game.session:chat())
        -- No guide runs: Guide Tandem waits.
        assert.are.same({ "Lustre", "Sundry", "Lightning Bug" }, through(game))
        assert.equals(2, #game.session:chat())
        assert.is_true(game.env.LustreWelcomeDB.welcomed)
        assert.is_true(game.env.SundryWelcomeDB.welcomed)
        assert.is_false(game.env.GuideTandemWelcomeDB.welcomed)
        assert.is_true(game.env.LightningBugDB.welcome.welcomed)
    end)

    it("go from one tour to the next, each in its own window", function()
        local game = login()
        for left = 3, 1, -1 do
            local pick = left > 1 and game.lib.parts.offers[1].button or game.view.button("Show me around")
            pick:Click("LeftButton")
            Checks.walk(game.view)
            assert.is_nil(game.view.card())
            game.dui.fake.optionsShown = false
            game.ns[BUG].Window.Hide()
            game.events.seconds(8)
        end
        assert.is_false(game.view.up())
        assert.equals(0, game.events.tickers())
        assert.is_true(game.env.LightningBugDB.welcome.welcomed)
        assert.are.same({}, game.session:errors())
    end)

    it("each show alone, also Lightning Bug without DaylightUI", function()
        for _, one in ipairs({ { "Lustre", "Lustre" }, { "Sundry", "Sundry" }, { BUG, "Lightning Bug" } }) do
            local game = login({ addons = { one[1] } })
            assert.are.same({ one[2] }, (through(game)))
        end
    end)

    it("leave out the plugins that DaylightUI is too old for", function()
        assert.are.same({ "Lustre", "Lightning Bug" }, (through(login({ minor = 32 }))))
        assert.are.same({ "Lightning Bug" }, (through(login({ minor = 20 }))))
    end)

    it("keep what an older player had set, and greet only for the AddOn that is new", function()
        local game = login(before())
        assert.are.same({ "Sundry" }, (through(game)))
        local get, bug = game.ns.Lustre.Get, game.ns[BUG].Store
        assert.is_false(get("swatches"))
        assert.equals("class", get("borderColor"))
        assert.equals("sharp", get("arrows.all.shape"))
        assert.is_true(get("arrows.minimap.on"))
        assert.equals("arrow", get("arrows.all.layout")) -- new since: as it looked before
        assert.equals(1.5, get("castBar.iconSize"))
        assert.equals("auto", get("castBar.iconBorder"))
        assert.equals("polestar", game.env.GuideTandemCharDB.guide)
        assert.equals("game", bug.Get("sound"))
        assert.is_true(bug.Get("chat"))
        assert.equals(5, bug.Data().button.x)
        assert.is_true(bug.Data().minimap.hide)
    end)

    it("ask an older player with BugGrabber once, and then only say it in chat", function()
        local opts = before()
        opts.blocker, opts.addons = true, { BUG, "GuideTandem", "Lustre" }
        local game = login(opts)
        assert.equals("Overlaps with other AddOns", game.view.title())
        assert.equals(1, #game.session:chat()) -- the window says it
        game.view.close()
        assert.equals(2, #game.session:chat())
        opts.saved = game.session:logout()
        game = login(opts)
        assert.is_false(game.view.up())
        assert.equals(2, #game.session:chat()) -- it has loaded, and BugGrabber blocks it
    end)
end)

describe("The .toc files", function()
    it("list every table that our code keeps under a name of its own", function()
        local listed = {}
        for _, folder in ipairs(ALL) do
            for line in io.lines("addons/" .. folder .. "/" .. folder .. ".toc") do
                for name in string.gmatch(string.match(line, "^## SavedVariables%a*: (.*)$") or "", "[%w_]+") do
                    assert.is_nil(listed[name], name .. " is in two places")
                    listed[name] = folder
                end
            end
        end
        for _, folder in ipairs(ALL) do
            local files = assert(io.popen('find "addons/' .. folder .. '" -name "*.lua" -not -path "*/Libs/*"'))
            for path in files:lines() do
                for line in io.lines(path) do
                    local code = string.gsub(line, "%-%-.*$", "")
                    for name in string.gmatch(code, "%f[%w]%u%l%a*DB%f[%W]") do
                        local ours = string.match(name, "^Lustre") or string.match(name, "^Sundry")
                        if ours or string.find(name, "^GuideTandem") or listed[name] then
                            assert.equals(folder, listed[name], name .. " in " .. path)
                        end
                    end
                end
            end
            files:close()
        end
    end)
end)
