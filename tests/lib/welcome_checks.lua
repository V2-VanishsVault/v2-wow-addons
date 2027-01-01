-- The checks of the window that our AddOns share (ADR-0198, docs/plan/welcome-and-overlaps.md, "Tests"), with made-up
-- offers. The specs of all four AddOns run them on their own copy of Welcome/Window.lua. Checks.events also gives an
-- AddOn's own specs what the window listens to, and Checks.view reads the open window as a player does.
local Checks = {}

--- False while the .toc of this AddOn does not load the window yet: its specs then wait.
function Checks.wired(addon)
    for line in io.lines("addons/" .. addon .. "/" .. addon .. ".toc") do
        if string.find(line, "^Welcome\\Offer%.lua") then
            return true
        end
    end
    return false
end

-- Blizzard_SharedXML/EventUtil.lua, as far as we use it: both run fn once. Returns fire(event, ...), and how many wait.
function Checks.events(session)
    local once, late = {}, {}
    local old = session.env.EventUtil
    session.env.EventUtil = {
        ContinueOnAddOnLoaded = old and old.ContinueOnAddOnLoaded or function(folder, fn)
            if session.world.loaded[folder] then
                fn()
            else
                late[folder] = late[folder] or {}
                table.insert(late[folder], fn)
            end
        end,
        RegisterOnceFrameEventAndCallback = function(event, fn)
            once[event] = once[event] or {}
            table.insert(once[event], fn)
        end,
    }
    local events = {}
    function events.fire(event, ...)
        local list = once[event] or {}
        once[event] = nil
        for _, fn in ipairs(list) do
            fn(...)
        end
        session:fire(event, ...)
    end
    function events.loaded(folder)
        session.world.loaded[folder] = true
        for _, fn in ipairs(late[folder] or {}) do
            fn()
        end
        late[folder] = nil
    end
    --- The player is in the world, and the first seconds are over.
    function events.enter(reload)
        events.fire("PLAYER_ENTERING_WORLD", not reload, reload == true)
        events.fire("LOADING_SCREEN_DISABLED")
        session:flush()
    end
    function events.waiting()
        local n = 0
        for _, list in pairs(once) do
            n = n + #list
        end
        return n
    end
    --- So many seconds go by, one after the other.
    function events.seconds(count)
        for _ = 1, count or 1 do
            session.world.now = session.world.now + 1
            for _, ticker in ipairs({ unpack(session.world.tickers or {}) }) do
                if not ticker.cancelled then
                    ticker.fn(ticker)
                end
            end
            session:flush()
        end
    end
    function events.tickers()
        local n = 0
        for _, ticker in ipairs(session.world.tickers or {}) do
            n = n + (ticker.cancelled and 0 or 1)
        end
        return n
    end
    return events
end

-- The game's secure button. Only its macro may reload the game.
function Checks.secure(session)
    local CreateFrame, keys = session.env.CreateFrame, { reloads = 0 }
    session.env.CreateFrame = function(kind, name, parent, template, ...)
        local frame = CreateFrame(kind, name, parent, template, ...)
        if template ~= "SecureActionButtonTemplate" then
            return frame
        end
        for _, method in ipairs({ "Show", "Hide", "SetAllPoints", "ClearAllPoints", "SetAttribute" }) do
            local original = frame[method]
            frame[method] = function(...)
                assert(not session.world.combat, "action blocked: " .. method .. " in a fight")
                return original(...)
            end
        end
        function frame.Click()
            assert(frame:IsVisible(), "the key is not there")
            session:script(frame, "PreClick", "LeftButton", false)
            assert(frame:IsVisible(), "the key went away in its own click")
            if frame:GetAttribute("macrotext") == "/reload" then
                keys.reloads = keys.reloads + 1
            end
            session:script(frame, "PostClick", "LeftButton", false)
        end
        return frame
    end
    return keys
end

local function wordsOf(region)
    return region and region:IsVisible() and region:GetText() or nil
end

-- What shows in the window now. lib = the library, events = Checks.events.
function Checks.view(session, lib)
    local view = {}
    function view.up()
        return lib.frame ~= nil and lib.frame:IsVisible()
    end
    function view.name()
        return view.up() and lib.parts.name:GetText() or nil
    end
    function view.title()
        return view.up() and lib.parts.title:GetText() or nil
    end
    function view.place()
        return view.up() and lib.parts.count:GetText() or nil
    end
    local function labels(button)
        return button.text and type(button.text) == "table" and button.text:GetText() or button:GetText()
    end
    --- The button of the foot, of an answer or of a card with these words, or nil.
    function view.button(words)
        local W = lib.parts
        local list = { W.next, W.apply, W.later, W.back, W.skip }
        for _, one in ipairs(W.answers) do
            list[#list + 1] = one
        end
        for _, card in ipairs(W.cards) do
            list[#list + 1] = card.button
        end
        for _, row in ipairs(W.rows) do
            list[#list + 1], list[#list + 2] = row.fine, row.all
        end
        for _, button in ipairs(list) do
            if button:IsVisible() and labels(button) == words then
                return button
            end
        end
    end
    function view.press(words)
        local button = view.button(words)
        assert(button, "no such button: " .. words)
        session:script(button, "OnEnter")
        local key = lib.key
        if key and key:IsVisible() and select(2, key:GetPoint(1)) == button then
            key:Click()
        else
            button:Click("LeftButton")
        end
        session:flush()
    end
    function view.close()
        lib.parts.close:Click("LeftButton")
        session:flush()
    end
    --- The cards that show: { title, text, note, switch = its button, button }.
    function view.cards()
        local out = {}
        for _, card in ipairs(lib.parts.cards) do
            if card:IsVisible() then
                out[#out + 1] = {
                    title = card.title:GetText(),
                    text = card.words:GetText(),
                    note = wordsOf(card.note),
                    switch = card.switch.button:IsVisible() and card.switch.button or nil,
                    button = card.button:IsVisible() and card.button or nil,
                    picture = card.picture:IsVisible() and card.picture or nil,
                }
            end
        end
        return out
    end
    --- The rows that show: { feature, rival, now, does, pick = fn(side) }.
    function view.rows()
        local out = {}
        for _, row in ipairs(lib.parts.rows) do
            if row:IsVisible() then
                out[#out + 1] = {
                    feature = row.feature:GetText(),
                    heading = wordsOf(row.heading),
                    now = wordsOf(row.now),
                    why = row.why:GetText(),
                    does = row.does:GetText(),
                    choice = row.ours.button:IsVisible(),
                    picked = row.entry.pick,
                    pick = function(side)
                        row[side].button:Click("LeftButton")
                    end,
                }
            end
        end
        return out
    end
    return view
end

-- A plain look for the made-up offers, with all that Welcome/Window.lua asks of a kit.
local function kitOf(env)
    local kit = {}
    local function text(parent)
        return parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    end
    function kit.Skin() end
    function kit.Text(parent, size, color)
        assert(({ small = true, body = true, head = true, title = true })[size], "no such size")
        assert(({ TITLE = true, VALUE = true, TEXT = true, LABEL = true })[color], "no such color")
        return text(parent)
    end
    function kit.Card() end
    function kit.Rule(parent)
        return parent:CreateTexture(nil, "ARTWORK")
    end
    function kit.Label(button, words)
        button.text:SetText(words)
        button:SetWidth(100)
    end
    function kit.Button(parent, words, onClick)
        local button = env.CreateFrame("Button", nil, parent)
        button.text = text(button)
        button:SetHeight(24)
        kit.Label(button, words)
        button:SetScript("OnClick", onClick)
        return button
    end
    local function stateful(parent, onClick)
        local button = kit.Button(parent, "", onClick)
        return {
            button = button,
            Set = function(on)
                button.on = on
            end,
            Label = function(words)
                kit.Label(button, words)
            end,
        }
    end
    kit.Switch = stateful
    function kit.Choice(parent, _, onClick)
        return stateful(parent, onClick)
    end
    function kit.Close(parent, onClick)
        return kit.Button(parent, "", onClick)
    end
    function kit.Paint() end
    return kit
end

local function feature(id, more)
    local out = { id = id, title = "Feature " .. id, text = "It does " .. id .. ".", page = "Made.up" }
    for key, value in pairs(more or {}) do
        out[key] = value
    end
    return out
end

-- Words as scripts/welcome.ts writes them.
local function words(news)
    return {
        headline = "A headline.",
        cover = "A cover.",
        pages = {
            {
                title = "First page",
                features = { feature("one", { switch = { key = "one", on = true, off = false } }), feature("two") },
            },
            { title = "Second page", features = { feature("three"), feature("four", { picture = "Interface\\x" }) } },
        },
        news = news or {},
    }
end

--- A game with the window's file of this AddOn and no AddOn of ours.
function Checks.game(Harness, path)
    local session = Harness.new()
    local env, world = session.env, session.world
    local game = { session = session, env = env, world = world, said = {}, errors = {} }
    assert(loadfile("addons/!LightningBug/Libs/LibStub/LibStub.lua"))
    for _, file in ipairs({ "addons/!LightningBug/Libs/LibStub/LibStub.lua" }) do
        setfenv(assert(loadfile(file)), env)()
    end
    game.events = Checks.events(session)
    game.keys = Checks.secure(session)
    --- Loads a copy of the window, as an AddOn does. number = another one than it has; change = fn(source).
    function game.copy(number, change)
        local file = assert(io.open(path, "r"))
        local source = file:read("*a")
        file:close()
        if number then
            local count
            source, count = string.gsub(source, '(local LIB, NUMBER = "V2Welcome%-1%.0", )%d+', "%1" .. number)
            assert(count == 1, "the number is not where it was")
        end
        local chunk = assert(loadstring(change and change(source) or source, "@" .. path))
        setfenv(chunk, env)
        chunk("Made", {})
        game.lib = env.LibStub("V2Welcome-1.0")
        game.view = Checks.view(session, game.lib)
        return game.lib
    end
    --- An offer of an AddOn that is not there. more = other fields of it. db = its saved table.
    function game.offer(id, order, db, more)
        local offer = {
            form = 1,
            id = id,
            title = id,
            order = order,
            icon = "Interface\\x",
            command = "/" .. string.lower(id),
            mascot = { file = "Interface\\m", right = 1, width = 200, height = 200 },
            words = words(),
            settings = { one = false },
            sets = {},
            db0 = db,
        }
        offer.Try = function(fn, ...)
            local function back(ok, ...)
                if not ok then
                    table.insert(game.errors, { id = id, err = (...) })
                end
                return ok, ...
            end
            return back(pcall(fn, ...))
        end
        offer.Say = function(line)
            table.insert(game.said, id .. ": " .. line)
        end
        offer.Kit = function()
            return kitOf(env)
        end
        offer.Saved = function()
            return offer.saved or db
        end
        offer.Save = function(new)
            offer.saved = new
        end
        offer.Old = function()
            return false
        end
        offer.Get = function(key)
            return offer.settings[key]
        end
        offer.Set = function(key, value)
            offer.settings[key] = value
            table.insert(offer.sets, { key, value })
        end
        offer.Open = function(page)
            offer.opened = page
            offer.away = true
        end
        offer.Away = function()
            return offer.away == true
        end
        offer.Busy = function()
            return game.busy
        end
        for key, value in pairs(more or {}) do
            offer[key] = value
        end
        world.loaded[id] = nil
        game.lib.Add(offer)
        game.events.loaded(id)
        return offer
    end
    --- What is saved now, as the next login gets it.
    function game.kept(offer)
        return env.CopyTable(offer.saved or offer.db0)
    end
    function game.enter(reload)
        game.events.enter(reload)
        return game
    end
    function game.chat(part)
        local n = 0
        for _, line in ipairs(game.said) do
            n = n + (string.find(line, part, 1, true) and 1 or 0)
        end
        return n
    end
    return game
end

--- A row of a made-up overlap, with a state to look at. state.due, state.there, state.fails.
function Checks.row(id, state, more)
    local row = {
        id = id,
        feature = "Feature " .. id,
        rival = "Rival",
        why = "Both do it.",
        Due = function()
            return state.due == true
        end,
        Present = function()
            return state.there ~= false
        end,
        ours = {
            does = "Ours does it.",
            Use = function()
                if state.fails then
                    return false, "Turn it off by hand."
                end
                state.due = false
                return true, { old = true }
            end,
            Back = function(was)
                state.back = was
                state.due = true
                return true
            end,
        },
        theirs = { does = "Theirs does it." },
    }
    for key, value in pairs(more or {}) do
        row[key] = value
    end
    return row
end

-- The functions of an offer that has these rows. answers = what this character has answered.
local function rowsOf(rows, answers)
    return {
        Overlaps = function()
            return rows
        end,
        Answer = function(row)
            return answers[row.id]
        end,
        Keep = function(row, answer)
            answers[row.id] = answer
        end,
    }
end
Checks.rowsOf = rowsOf

local function seen(more)
    local db = { form = 1, welcomed = true, seen = 0, news = true, asked = {} }
    for key, value in pairs(more or {}) do
        db[key] = value
    end
    return db
end
Checks.seen = seen

local function release(number, version, count)
    local out = { number = number, version = version, features = {} }
    for i = 1, count or 1 do
        out.features[i] = feature("n" .. number .. i, { kind = "new", page = nil })
    end
    return out
end

--- All checks. T = { describe, it, assert, Harness } of the spec, path = the AddOn's Welcome/Window.lua.
function Checks.run(T, path)
    local describe, it, assert, Harness = T.describe, T.it, T.assert, T.Harness
    local function new()
        local game = Checks.game(Harness, path)
        game.copy()
        return game
    end
    local function clean(game)
        assert.are.same({}, game.errors)
        assert.are.same({}, game.session:errors())
    end

    describe("the shared window: who sees what", function()
        it("shows a new player the welcome: a cover and the pages, and keeps that it was seen", function()
            local game = new()
            local offer = game.offer("Alpha", 1)
            assert.is_false(game.view.up())
            game.enter()
            assert.is_true(game.view.up())
            assert.equals("Alpha", game.view.name())
            assert.equals("Welcome", game.view.title())
            assert.equals("1 of 3", game.view.place())
            game.view.press("Next")
            assert.equals("First page", game.view.title())
            game.view.press("Next")
            assert.is_false(offer.db.welcomed)
            game.view.press("Done")
            assert.is_false(game.view.up())
            assert.is_true(offer.db.welcomed)
            assert.is_nil(offer.db.page)
            clean(game)
            local again = new()
            again.offer("Alpha", 1, game.kept(offer))
            again.enter()
            assert.is_false(again.view.up())
        end)

        it("shows somebody who had the AddOn before no welcome, and the next news", function()
            local game = new()
            local offer = game.offer("Alpha", 1, nil, {
                Old = function()
                    return true
                end,
                words = words({ release(1, "0.2.0") }),
            })
            game.enter()
            assert.is_true(offer.db.welcomed)
            assert.equals("New in Alpha 0.2", game.view.title())
            assert.equals("New: Feature n11", game.view.cards()[1].title)
            game.view.press("Done")
            assert.equals(1, offer.db.seen)
            clean(game)
        end)

        it(
            "shows all releases that were skipped, newest first, and the welcome includes them for a new player",
            function()
                local news = { release(1, "0.2.0"), release(2, "0.3.0", 4) }
                local game = new()
                game.offer("Alpha", 1, seen(), { words = words(news) })
                game.enter()
                assert.equals("New in Alpha 0.3", game.view.title())
                assert.equals(3, #game.view.cards())
                assert.equals("1 of 3", game.view.place())
                game = new()
                local offer = game.offer("Alpha", 1, nil, { words = words(news) })
                game.enter()
                assert.equals("Welcome", game.view.title())
                game.view.close()
                assert.equals(2, offer.db.seen)
            end
        )

        it("stops after four pages of news and says that there is more", function()
            local game = new()
            game.offer("Alpha", 1, seen(), { words = words({ release(1, "0.2.0", 3), release(2, "0.3.0", 12) }) })
            game.enter()
            assert.equals("1 of 4", game.view.place())
            for _ = 1, 3 do
                game.view.press("Next")
            end
            assert.is_not_nil(string.find(game.lib.parts.more:GetText(), "There is more", 1, true))
        end)

        it("shows no news while they are turned off, and they do not come back in a heap", function()
            local game = new()
            local offer = game.offer("Alpha", 1, seen({ news = false }), { words = words({ release(1, "0.2.0") }) })
            game.enter()
            assert.is_false(game.view.up())
            assert.equals(1, offer.db.seen)
            game.lib.SetNews("Alpha", true)
            assert.is_true(game.lib.NewsOn("Alpha"))
            assert.is_true(offer.db.news)
        end)

        it("opens from a command, as often as the player likes", function()
            local game = new()
            local offer = game.offer("Alpha", 1, seen({ seen = 1 }), { words = words({ release(1, "0.2.0") }) })
            game.enter()
            for what, title in pairs({
                welcome = "Welcome",
                news = "New in Alpha 0.2",
                overlaps = "Overlaps with other AddOns",
            }) do
                assert.is_true(game.lib.Open("Alpha", what))
                assert.equals(title, game.view.title())
                game.view.close()
                assert.is_false(game.view.up())
            end
            assert.is_false(game.lib.Open("Alpha", "help"))
            assert.is_false(game.lib.Open("Beta", "welcome"))
            assert.is_true(offer.db.welcomed)
            clean(game)
        end)

        it("without a guide or so, only its cover can be opened, and that does not count as seen", function()
            local game = new()
            local offer = game.offer("Alpha", 1, nil, {
                Ready = function()
                    return false
                end,
                Cover = function()
                    return "Nothing runs."
                end,
            })
            game.enter()
            assert.is_false(game.view.up())
            game.lib.Open("Alpha", "welcome")
            assert.equals("Nothing runs.", game.lib.parts.cover:GetText())
            game.view.press("Done")
            assert.is_false(offer.db.welcomed)
        end)
    end)

    describe("the shared window: switches and settings", function()
        it("turns a feature on and off, and gives back what was there", function()
            local game = new()
            local offer = game.offer("Alpha", 1)
            offer.settings.one = false
            game.enter()
            game.view.press("Next")
            game.view.cards()[1].switch:Click("LeftButton")
            assert.is_true(offer.settings.one)
            offer.settings.one = "winter"
            game.view.cards()[1].switch:Click("LeftButton")
            assert.is_false(offer.settings.one)
            game.view.cards()[1].switch:Click("LeftButton")
            assert.equals("winter", offer.settings.one)
            clean(game)
        end)

        it("says why a feature cannot run, without a switch", function()
            local game = new()
            game.offer("Alpha", 1, nil, {
                Why = function()
                    return "It is off."
                end,
            })
            game.enter()
            game.view.press("Next")
            local card = game.view.cards()[1]
            assert.is_nil(card.switch)
            assert.equals("It is off.", card.note)
            assert.is_not_nil(card.button)
        end)

        it("has no empty place where a picture is missing", function()
            local game = new()
            game.offer("Alpha", 1)
            game.enter()
            game.view.press("Next")
            game.view.press("Next")
            local cards = game.view.cards()
            assert.is_nil(cards[1].picture)
            assert.is_not_nil(cards[2].picture)
            local parts = game.lib.parts.cards
            assert.is_true(select(4, parts[1].title:GetPoint(1)) < 20)
            assert.is_true(select(4, parts[2].title:GetPoint(1)) > 256)
            assert.is_true(parts[1]:GetHeight() >= 128) -- as high as a picture, so the page is as full
            assert.equals(parts[2]:GetHeight(), parts[1]:GetHeight())
        end)

        it("hides while the options are open and comes back on the same page", function()
            local game = new()
            local offer = game.offer("Alpha", 1)
            game.enter()
            game.view.press("Next")
            game.view.cards()[2].button:Click("LeftButton")
            assert.equals("Made.up", offer.opened)
            assert.is_false(game.view.up())
            game.events.seconds(3)
            assert.is_false(game.view.up())
            offer.away = false
            game.events.seconds(1)
            assert.equals("First page", game.view.title())
        end)
    end)

    describe("the shared window: leaving", function()
        it("X, Escape and Skip: all chapters count as seen, and chat names those not reached", function()
            for _, how in ipairs({ "x", "escape" }) do
                local game = new()
                local first, second = game.offer("Alpha", 1), game.offer("Beta", 2)
                game.enter()
                assert.is_not_nil(game.view.button("Skip to Beta"))
                if how == "x" then
                    game.view.close()
                else
                    assert.is_false(game.session:key(game.lib.frame, "ESCAPE"))
                end
                assert.is_false(game.view.up())
                assert.is_true(first.db.welcomed and second.db.welcomed)
                assert.equals(1, game.chat("Alpha: Not seen yet: Beta (/beta welcome)."))
                clean(game)
            end
        end)

        it("every other key goes on to the game, and Escape too while the game's menu is open", function()
            local game = new()
            game.offer("Alpha", 1)
            game.enter()
            assert.is_true(game.session:key(game.lib.frame, "W"))
            local menu = game.env.CreateFrame("Frame", "GameMenuFrame", game.env.UIParent)
            menu:Show()
            assert.is_true(game.session:key(game.lib.frame, "ESCAPE"))
            menu:Hide()
            assert.is_false(game.session:key(game.lib.frame, "ESCAPE"))
        end)

        it("leaves the keyboard alone while the game restricts AddOns outside a fight", function()
            local game = new()
            local calls = game.session.world.restrictedCalls
            game.offer("Alpha", 1)
            game.enter()
            game.session:setRestriction(game.env.Enum.AddOnRestrictionType.PvPMatch, true)
            assert.is_true(game.session:key(game.lib.frame, "W"))
            assert.is_true(game.session:key(game.lib.frame, "ESCAPE"))
            game.view.press("Next")
            assert.is_true(game.session:key(game.lib.frame, "ESCAPE"))
            assert.is_true(game.view.up())
            assert.are.same({}, calls)
            game.session:setRestriction(game.env.Enum.AddOnRestrictionType.PvPMatch, false)
            game.view.press("Back")
            assert.is_false(game.session:key(game.lib.frame, "ESCAPE"))
            assert.is_false(game.view.up())
            clean(game)
        end)

        it("goes on at the same page after a reload or a logout in the middle", function()
            local game = new()
            local first, second = game.offer("Alpha", 1), game.offer("Beta", 2)
            game.enter()
            game.view.press("Skip to Beta")
            game.view.press("Next")
            local again = new()
            again.offer("Alpha", 1, game.kept(first))
            again.offer("Beta", 2, game.kept(second))
            again.enter(true)
            assert.equals("Beta", again.view.name())
            assert.equals("First page", again.view.title())
        end)
    end)

    describe("the shared window: several AddOns", function()
        it("is one window with a chapter for each, in order, and a cover links to its pages", function()
            local game = new()
            game.offer("Beta", 2)
            game.offer("Alpha", 1)
            game.enter()
            assert.equals("1 of 6", game.view.place())
            assert.equals("Alpha", game.view.name())
            assert.equals(2, #game.lib.parts.links)
            game.lib.parts.links[2]:Click("LeftButton")
            assert.equals("Second page", game.view.title())
            game.view.press("Next")
            assert.equals("Beta", game.view.name())
        end)

        it("is made by the newest copy, whichever loads first, and keeps the offers of the older one", function()
            for _, order in ipairs({ { 1, 2 }, { 2, 1 } }) do
                local game = Checks.game(Harness, path)
                for i, number in ipairs(order) do
                    game.copy(number, function(source)
                        return source .. "\nlib.made = " .. number .. "\n"
                    end)
                    game.offer(i == 1 and "Alpha" or "Beta", i)
                end
                assert.equals(2, game.lib.made)
                game.enter()
                assert.equals("1 of 6", game.view.place())
                assert.equals(0, game.events.waiting())
                clean(game)
            end
        end)

        it("is not taken over once it is there", function()
            local game = Checks.game(Harness, path)
            game.copy(1)
            game.offer("Alpha", 1)
            game.enter()
            local open = game.lib.Open
            game.copy(2)
            assert.equals(open, game.lib.Open)
            assert.equals(1, select(2, game.env.LibStub("V2Welcome-1.0")))
        end)

        it("leaves out an AddOn with an error, in its name, and shows the others", function()
            local game = new()
            game.offer("Alpha", 1, nil, {
                Saved = function()
                    error("broken")
                end,
            })
            game.offer("Beta", 2, nil, {
                Why = function()
                    error("broken too")
                end,
            })
            game.offer("Gamma", 3)
            game.enter()
            assert.equals("Beta", game.view.name())
            game.view.press("Next")
            assert.equals("Gamma", game.view.name())
            assert.equals(2, #game.errors)
            assert.equals("Alpha", game.errors[1].id)
            assert.equals("Beta", game.errors[2].id)
        end)

        it("takes the next look when the first one fails, and the plain one last", function()
            local game = new()
            local asked = {}
            game.offer("Alpha", 1, nil, {
                Kit = function(plain)
                    asked[#asked + 1] = plain
                    return nil
                end,
                plain = true,
            })
            game.enter()
            assert.is_false(game.view.up())
            assert.are.same({ false, true }, asked)
            assert.equals(0, game.events.tickers())
            clean(game)
        end)

        it("reads an offer as the first release made it", function()
            -- Frozen: this is what form 1 was. Never change it, a newer window must go on reading it.
            local game = new()
            local saved
            game.lib.Add({
                form = 1,
                id = "Frozen",
                title = "Frozen",
                order = 1,
                icon = "Interface\\x",
                command = "/frozen",
                words = {
                    headline = "H",
                    cover = "C",
                    pages = { { title = "P", features = { { id = "a", title = "A", text = "T." } } } },
                    news = {},
                },
                Try = pcall,
                Say = function() end,
                Kit = function()
                    return kitOf(game.env)
                end,
                Saved = function()
                    return saved
                end,
                Save = function(db)
                    saved = db
                end,
            })
            game.events.loaded("Frozen")
            game.enter()
            assert.equals("Frozen", game.view.name())
            game.view.press("Next")
            assert.equals("A", game.view.cards()[1].title)
            game.view.press("Done")
            assert.is_true(saved.welcomed)
        end)
    end)

    describe("the shared window: the quiet moment", function()
        it("nothing due: one check, and then no frame, no ticker and no listener of ours", function()
            local game = new()
            game.offer("Alpha", 1, seen())
            local before = #game.world.frames
            game.enter()
            assert.equals(before, #game.world.frames)
            assert.equals(0, game.events.tickers())
            assert.equals(0, game.events.waiting())
            assert.is_nil(game.lib.frame)
            assert.is_nil(game.lib.events)
        end)

        it("leaves no ticker and no event behind when it is through", function()
            local game = new()
            game.offer("Alpha", 1)
            game.enter()
            game.view.close()
            assert.equals(0, game.events.tickers())
            game.session:setCombat(true)
            game.session:setCombat(false)
            assert.is_false(game.view.up())
        end)

        it("waits for the end of a fight, an instance, a dead player, movement and a window of the game", function()
            local function waits(set, after)
                local game = new()
                local kinds = game.env.Enum
                kinds.PlayerInteractionType = { Merchant = 5, Gossip = 3 }
                local state = {}
                game.env.IsPlayerMoving = function()
                    return state.moving == true
                end
                game.env.UnitOnTaxi = function()
                    return state.taxi == true
                end
                game.env.IsInInstance = function()
                    return state.instance == true
                end
                game.env.UnitIsDeadOrGhost = function()
                    return state.dead == true
                end
                game.env.C_PlayerInteractionManager = {
                    IsInteractingWithNpcOfType = function(kind)
                        return state.shop == kind
                    end,
                }
                game.offer("Alpha", 1)
                set(state, game)
                game.enter()
                assert.is_false(game.view.up())
                game.events.seconds(2)
                assert.is_false(game.view.up())
                for key in pairs(state) do
                    state[key] = nil
                end
                if after then
                    after(game)
                end
                game.events.seconds(4)
                assert.is_true(game.view.up())
                clean(game)
            end
            for _, what in ipairs({ "moving", "instance", "dead" }) do
                waits(function(state)
                    state[what] = true
                end)
            end
            waits(function(state)
                state.shop = 5
            end)
            waits(function(_, game)
                game.world.combat = true
            end, function(game)
                game.session:setCombat(false)
            end)
            -- A value that the game keeps to itself: we wait, and never read it.
            waits(function(_, game)
                game.env.UnitIsDeadOrGhost = function()
                    return Harness.secret(false)
                end
            end, function(game)
                game.env.UnitIsDeadOrGhost = function()
                    return false
                end
            end)
        end)

        it("shows on a flight", function()
            local game = new()
            game.env.IsPlayerMoving = function()
                return true
            end
            game.env.UnitOnTaxi = function()
                return true
            end
            game.offer("Alpha", 1)
            game.enter()
            assert.is_true(game.view.up())
        end)

        it("gives up after ten minutes, and the next login tries again", function()
            local game = new()
            game.env.IsInInstance = function()
                return true
            end
            local offer = game.offer("Alpha", 1)
            game.enter()
            game.events.seconds(602)
            assert.equals(0, game.events.tickers())
            assert.is_false(offer.db.welcomed)
        end)

        it("goes in a fight and comes back after it, the second time it closes with a line in chat", function()
            local game = new()
            local offer = game.offer("Alpha", 1)
            game.enter()
            game.view.press("Next")
            game.session:setCombat(true)
            assert.is_false(game.view.up())
            game.session:setCombat(false)
            assert.equals("First page", game.view.title())
            game.session:setCombat(true)
            game.session:setCombat(false)
            assert.is_false(game.view.up())
            assert.equals(1, game.chat("It goes on at your next login."))
            assert.equals(0, game.events.tickers())
            assert.equals(2, offer.db.page)
            clean(game)
        end)

        it("goes behind a loading screen and comes back", function()
            local game = new()
            game.offer("Alpha", 1)
            game.enter()
            game.events.fire("LOADING_SCREEN_ENABLED")
            assert.is_false(game.view.up())
            game.events.seconds(2)
            assert.is_false(game.view.up())
            game.events.fire("LOADING_SCREEN_DISABLED")
            assert.is_true(game.view.up())
        end)

        it("makes way for each window of others, and for DaylightUI's setup and options", function()
            for _, name in ipairs({
                "DaylightUIAsk",
                "DaylightUITour",
                "DaylightUITourAsk",
                "DaylightUIQuestieChoice",
                "DaylightAutolootConflictsFrame",
                "DaylightAutolootWhatsNewFrame",
                "DaylightAutolootSourceDialog",
                "DaylightAutolootGearPopup",
                "DaylightAutolootGearSourceDialog",
                "GloweyClashWindow",
            }) do
                local game = new()
                local box = game.env.CreateFrame("Frame", name, game.env.UIParent)
                box:Show()
                game.offer("Alpha", 1)
                game.enter()
                assert.is_false(game.view.up(), name)
                box:Hide()
                game.events.seconds(3)
                assert.is_false(game.view.up(), name) -- they may open one more
                game.events.seconds(5)
                assert.is_true(game.view.up(), name)
                box:Show()
                game.events.seconds(1)
                assert.is_false(game.view.up(), name)
                box:Hide()
                game.events.seconds(1)
                assert.is_true(game.view.up(), name)
                clean(game)
            end
            for _, what in ipairs({ "setup", "options" }) do
                local game = new()
                game.busy = what
                game.offer("Alpha", 1)
                game.enter()
                assert.is_false(game.view.up())
                game.busy = nil
                game.events.seconds(7)
                assert.is_true(game.view.up())
            end
        end)
    end)

    describe("the shared window: overlaps", function()
        local function start(state, db, answers, more, rowMore)
            local game = new()
            answers = answers or {}
            local fields = rowsOf({ Checks.row("a", state, rowMore) }, answers)
            for key, value in pairs(more or {}) do
                fields[key] = value
            end
            return game, game.offer("Alpha", 1, db or seen(), fields), answers
        end

        it(
            "asks once about a row that is due, with what runs now picked, and nothing changes before the click",
            function()
                local state = { due = true }
                local game, offer, answers = start(state)
                game.enter()
                assert.equals("Overlaps with other AddOns", game.view.title())
                local row = game.view.rows()[1]
                assert.equals("theirs", row.picked)
                assert.equals("now: Rival", row.now)
                assert.equals("Theirs does it.", row.does)
                assert.equals("Rival", row.heading)
                row.pick("ours")
                assert.equals("Ours does it.", game.view.rows()[1].does)
                assert.is_true(state.due)
                game.view.press("Change 1")
                assert.is_false(state.due)
                assert.are.same({ side = "ours", was = { old = true } }, answers.a)
                assert.equals("ours", offer.db.asked.a)
                assert.is_false(game.view.up())
                assert.equals(0, #game.said)
                clean(game)
            end
        )

        it("keeps theirs with one click, and then says nothing any more", function()
            local state = { due = true }
            local game, offer, answers = start(state)
            game.enter()
            game.view.press("Keep it this way")
            assert.equals("theirs", answers.a.side)
            assert.is_true(state.due)
            local again = start(state, game.kept(offer), answers)
            again.enter()
            assert.is_false(again.view.up())
            assert.equals(0, #again.said)
        end)

        it(
            "Not now: one line now and at each login, none after a reload, and the window does not come again",
            function()
                local state = { due = true }
                local game, offer, answers = start(state)
                game.enter()
                game.view.press("Not now")
                assert.is_nil(answers.a)
                assert.equals(
                    1,
                    game.chat("Another AddOn does the same work: Feature a (Rival). Type /alpha overlaps to choose.")
                )
                local kept = game.kept(offer)
                for _, reload in ipairs({ true, false }) do
                    local again = start(state, kept, answers)
                    again.enter(reload)
                    assert.is_false(again.view.up())
                    assert.equals(reload and 0 or 1, #again.said)
                end
            end
        )

        it("another character gets the line only, and the row names the answer of the others", function()
            local game, offer = start({ due = true }, seen({ asked = { a = "ours" } }))
            game.enter()
            assert.is_false(game.view.up())
            assert.equals(1, #game.said)
            game.lib.Open(offer.id, "overlaps")
            local row = game.view.rows()[1]
            assert.equals("ours", row.picked)
            assert.is_not_nil(string.find(row.why, "On your other characters: Alpha.", 1, true))
        end)

        it("goes back to theirs with the old values", function()
            local state = { due = false }
            local game, offer, answers = start(state, nil, { a = { side = "ours", was = { old = 7 } } })
            game.enter()
            assert.is_false(game.view.up())
            game.lib.Open(offer.id, "overlaps")
            local row = game.view.rows()[1]
            assert.equals("now: Alpha", row.now)
            row.pick("theirs")
            game.view.press("Change 1")
            assert.are.same({ old = 7 }, state.back)
            assert.are.same({ side = "theirs" }, answers.a)
        end)

        it("says in the row what to do when a change fails, and keeps the window open", function()
            local state = { due = true, fails = true }
            local game, _, answers = start(state)
            game.enter()
            game.view.rows()[1].pick("ours")
            game.view.press("Change 1")
            assert.is_true(game.view.up())
            assert.equals("Turn it off by hand.", game.view.rows()[1].does)
            assert.equals("theirs", game.view.rows()[1].picked)
            assert.is_nil(answers.a)
        end)

        it("has no choice where we cannot switch the other one off: Understood is an answer", function()
            local state = { due = true }
            local game, _, answers = start(state, nil, nil, nil, { where = "Look there." })
            game.lib.offers.Alpha.Overlaps()[1].ours = nil
            game.enter()
            local row = game.view.rows()[1]
            assert.is_false(row.choice)
            assert.equals("Look there.", row.does)
            game.view.press("Understood")
            assert.equals("understood", answers.a.side)
            game.view.press("Keep it this way")
            assert.equals(0, #game.said)
        end)

        it("does not open again for a row without a choice that was only shown", function()
            local game, offer = start({ due = true }, nil, nil, nil, { where = "Look there." })
            game.lib.offers.Alpha.Overlaps()[1].ours = nil
            game.enter()
            game.view.press("Keep it this way")
            local again = start({ due = true }, game.kept(offer), nil, nil, { where = "Look there." })
            again.lib.offers.Alpha.Overlaps()[1].ours = nil
            again.enter()
            assert.is_false(again.view.up())
            assert.equals(1, #again.said)
        end)

        it("goes by what the player turns on after a step back from it", function()
            local game = new()
            local state, other = { due = true }, { due = false }
            local rows = { Checks.row("a", state), Checks.row("b", other, { keys = { "one" } }) }
            game.offer("Alpha", 1, nil, rowsOf(rows, {}))
            game.lib.offers.Alpha.Switched = function(_, on)
                other.due = on
            end
            game.enter()
            for _ = 1, 3 do
                game.view.press("Next")
            end
            assert.equals(1, #game.view.rows())
            game.view.press("Back")
            game.view.press("Back")
            game.view.cards()[1].switch:Click("LeftButton")
            game.view.press("Next")
            game.view.press("Next")
            assert.equals(2, #game.view.rows())
            assert.equals("ours", game.view.rows()[2].picked)
            clean(game)
        end)

        it("does not list a rival that is gone, and lists one that is back", function()
            local state = { due = false, there = false }
            local game, offer = start(state, nil, { a = { side = "ours" } })
            game.enter()
            game.lib.Open(offer.id, "overlaps")
            assert.equals(0, #game.view.rows())
            assert.is_not_nil(string.find(game.lib.parts.cover:GetText(), "No other AddOn", 1, true))
            game.view.press("Close")
            state.due, state.there = true, true
            game.lib.Open(offer.id, "overlaps")
            assert.equals("theirs", game.view.rows()[1].picked)
            assert.equals("now: Rival", game.view.rows()[1].now)
        end)

        it("does not ask in a login where another AddOn has asked about overlaps, but greets a new player", function()
            local game = start({ due = true })
            local box = game.env.CreateFrame("Frame", "DaylightUIAsk", game.env.UIParent)
            box:Show()
            game.enter()
            box:Hide()
            game.events.seconds(10)
            assert.is_false(game.view.up())
            assert.equals(0, game.events.tickers())
        end)

        it("asks when a feature is turned on later, with ours picked, once the options are closed", function()
            local state = { due = false }
            local game = start(state)
            game.enter()
            state.due = true
            game.busy = "options"
            game.lib.Changed()
            game.session:flush()
            assert.is_false(game.view.up())
            game.events.seconds(2)
            game.busy = nil
            game.events.seconds(8)
            assert.equals("ours", game.view.rows()[1].picked)
        end)

        it("leaves a row alone while its Ask says no, also in chat", function()
            local game = start({ due = true }, nil, nil, nil, {
                Ask = function()
                    return false
                end,
            })
            game.enter()
            assert.is_false(game.view.up())
            assert.equals(0, #game.said)
        end)

        it("has one button for all rows of a rival", function()
            local one, two = { due = true }, { due = true }
            local game, answers = new(), {}
            game.offer("Alpha", 1, seen(), rowsOf({ Checks.row("a", one), Checks.row("b", two) }, answers))
            game.enter()
            game.view.press("Use Alpha for all of these")
            game.view.press("Change 2")
            assert.is_false(one.due or two.due)
            assert.is_true(answers.a.side == "ours" and answers.b.side == "ours")
        end)

        it("comes after the welcome in the same window, with ours picked for a new player", function()
            local game = start({ due = true }, {})
            game.lib.offers.Alpha.db.welcomed = false
            game.enter()
            assert.equals("1 of 4", game.view.place())
            for _ = 1, 3 do
                game.view.press("Next")
            end
            assert.equals("ours", game.view.rows()[1].picked)
        end)
    end)

    describe("the shared window: the question which guide", function()
        local function start(db)
            local game, state = new(), { open = true }
            game.offer("Alpha", 1, db or seen(), {
                Question = function()
                    return state.open
                            and {
                                id = "guide",
                                title = "Which guide?",
                                text = "Pick one.",
                                answers = {
                                    {
                                        label = "Left",
                                        click = function()
                                            state.open, state.pick = false, "left"
                                        end,
                                    },
                                    { label = "Right", click = function() end },
                                },
                            }
                        or nil
                end,
            })
            return game, state
        end

        it("has a button for each, and the click is the answer", function()
            local game, state = start()
            game.enter()
            assert.equals("Which guide?", game.view.title())
            assert.is_nil(game.view.button("Done"))
            game.view.press("Left")
            assert.equals("left", state.pick)
            assert.is_false(game.view.up())
            assert.equals(0, #game.said)
            clean(game)
        end)

        it("Not now leaves it open, with a line at each login", function()
            local game = start()
            game.enter()
            game.view.press("Not now")
            assert.equals(1, game.chat("You have not picked a guide yet. Type /alpha overlaps to choose."))
            local again = start(game.kept(game.lib.offers.Alpha))
            again.enter()
            assert.is_false(again.view.up())
            assert.equals(1, #again.said)
        end)
    end)

    describe("the shared window: the reload", function()
        local function start(states)
            local game, answers, rows = new(), {}, {}
            for i, state in ipairs(states) do
                rows[i] = Checks.row("r" .. i, state)
                rows[i].ours.reload = state.reload
            end
            local offer = game.offer("Alpha", 1, seen(), rowsOf(rows, answers))
            game.enter()
            for _, row in ipairs(game.view.rows()) do
                row.pick("ours")
            end
            return game, offer
        end

        it("is one click and one reload, by the game's own button", function()
            local game = start({ { due = true, reload = true }, { due = true } })
            assert.is_nil(game.lib.key) -- not before the mouse is on our button
            game.view.press("Change 2 and reload")
            assert.equals(1, game.keys.reloads)
            assert.is_false(game.lib.key:IsShown())
            assert.equals(0, game.lib.key:GetNumPoints())
            assert.equals(1, game.chat("Type /reload to finish.")) -- the game of this spec did not do it
            clean(game)
        end)

        it("does not come in a click where a change failed. Then the button is for the rest", function()
            local bad = { due = true, fails = true }
            local game = start({ { due = true, reload = true }, bad })
            game.view.press("Change 2 and reload")
            assert.equals(0, game.keys.reloads)
            assert.is_true(game.view.up())
            assert.is_not_nil(game.view.button("Reload for the rest"))
            game.view.press("Reload for the rest")
            assert.equals(1, game.keys.reloads)
            clean(game)
        end)

        it("is asked for in chat when the player leaves with a change that still needs it", function()
            local game = start({ { due = true, reload = true }, { due = true, fails = true } })
            game.view.press("Change 2 and reload")
            game.view.close()
            assert.equals(1, game.chat("Type /reload to finish the change you made."))
            assert.equals(0, game.keys.reloads)
        end)

        it("does not come in a click that raised an error, whatever an earlier click left", function()
            local state = { due = true, reload = true }
            local row = Checks.row("r1", state)
            row.ours.reload = true
            local game = new()
            game.offer("Alpha", 1, seen(), rowsOf({ row }, {}))
            game.enter()
            game.view.rows()[1].pick("ours")
            local button = game.view.button("Change 1 and reload")
            game.session:script(button, "OnEnter")
            game.lib.key:SetAttribute("macrotext", "/reload") -- of a click where the game did not reload
            row.ours.Use = function()
                return false
            end
            row.rival = nil -- the line for a failed change needs it
            game.view.press("Change 1 and reload")
            assert.is_true(#game.errors > 0)
            assert.equals(0, game.keys.reloads)
        end)

        it("is not needed for a change that acts at once", function()
            local game = start({ { due = true } })
            game.view.press("Change 1")
            assert.is_nil(game.lib.key)
            assert.equals(0, game.keys.reloads)
        end)

        it("has its button only while the mouse is on ours, and never in a fight", function()
            local game = start({ { due = true, reload = true } })
            local button = game.view.button("Change 1 and reload")
            game.session:script(button, "OnEnter")
            assert.is_true(game.lib.key:IsShown())
            assert.equals("FULLSCREEN_DIALOG", game.lib.key:GetFrameStrata())
            game.session:script(game.lib.key, "OnLeave")
            assert.is_false(game.lib.key:IsShown())
            game.session:script(button, "OnEnter")
            game.session:setCombat(true)
            assert.is_false(game.view.up())
            assert.is_false(game.lib.key:IsShown())
            assert.equals(0, game.lib.key:GetNumPoints())
            game.session:setCombat(false)
            assert.is_true(game.view.up())
            clean(game)
        end)

        it("asks for /reload when only our own button hears the click", function()
            local game = start({ { due = true, reload = true } })
            game.view.button("Change 1 and reload"):Click("LeftButton")
            game.session:flush()
            assert.equals(0, game.keys.reloads)
            assert.equals(1, game.chat("Type /reload to finish."))
        end)
    end)
end

return Checks
