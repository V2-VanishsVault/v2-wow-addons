-- Starts a game with our fakes of DaylightUI, its quest tracker and the guide AddOns, for the specs of this AddOn.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Polestar = dofile("tests/stubs/polestar.lua")
local Quests = dofile("tests/stubs/quests.lua")

local Boot = { ADDON = "GuideTandem", TITLE = "Guide Tandem", ID = "guidetandem", protect = Quests.protect }

--- opts: saved = our settings; char = this character's saved table; settings = Polestar's; daylight, polestar,
--- quests = options of the three fakes (false leaves the last two out); install = fn(game), before our files load, as
--- the guide AddOns in OptionalDeps do; adapter = fn(ns, game), as one more file in Guides/; before = fn(game), just
--- before login; loading = true: the loading screen stays up after login.
--- Returns { session, ns, dui, polestar, quests, frame }.
function Boot.start(Harness, opts)
    opts = opts or {}
    local game = { session = Harness.new() }
    local session = game.session
    local daylight = { saved = { [Boot.ADDON] = opts.saved } }
    for key, value in pairs(opts.daylight or {}) do
        daylight[key] = value
    end
    game.dui = Daylight.install(session, daylight)
    if opts.polestar ~= false then
        local polestar = { settings = opts.settings }
        for key, value in pairs(opts.polestar or {}) do
            polestar[key] = value
        end
        game.polestar = Polestar.install(session, polestar)
    end
    if opts.quests ~= false and not daylight.noAPI then
        game.quests = Quests.install(session, game.dui, Boot.ADDON, opts.quests)
    end
    session.env[Boot.ADDON .. "CharDB"] = opts.char
    if opts.install then
        opts.install(game)
    end
    -- Blizzard_SharedXML/EventUtil.lua: runs fn once, now if that AddOn has loaded, else when it has.
    local waiting = {}
    session.env.EventUtil = {
        ContinueOnAddOnLoaded = function(folder, fn)
            if session.world.loaded[folder] then
                return fn()
            end
            waiting[folder] = waiting[folder] or {}
            table.insert(waiting[folder], fn)
        end,
    }
    -- The game's secure button: protected, moved and changed only outside a fight. A click of the player's runs
    -- PreClick, then the macro, then PostClick. Only this may reload the game: C_UI.Reload is refused from an AddOn.
    local CreateFrame = session.env.CreateFrame
    game.keys, game.reloads = {}, 0
    session.env.CreateFrame = function(kind, name, parent, template, ...)
        local frame = CreateFrame(kind, name, parent, template, ...)
        if template ~= "SecureActionButtonTemplate" then
            return frame
        end
        Boot.protect(session, frame)
        for _, method in ipairs({ "SetAllPoints", "SetAttribute" }) do
            local original = frame[method]
            frame[method] = function(...)
                assert(not session.world.combat, "action blocked: " .. method .. " on a protected frame in a fight")
                return original(...)
            end
        end
        function frame.Click()
            assert(frame:IsVisible() and frame._clicks and frame._clicks[1] == "LeftButtonUp")
            assert(frame:GetAttribute("useOnKeyDown") == false, "a setting of the player's may eat this click")
            session:script(frame, "PreClick", "LeftButton", false)
            if frame:GetAttribute("type") == "macro" and frame:GetAttribute("macrotext") == "/reload" then
                game.reloads = game.reloads + 1
                table.insert(session.world.addonCalls, { "macro /reload" })
            end
            session:script(frame, "PostClick", "LeftButton", false)
        end
        game.keys[#game.keys + 1] = frame
        return frame
    end
    --- An AddOn loads after us, while playing. It must have been installed: world.installed[folder] = {}.
    function game.loads(folder)
        session.world.loaded[folder] = true
        session:fire("ADDON_LOADED", folder)
        for _, fn in ipairs(waiting[folder] or {}) do
            fn()
        end
        waiting[folder] = nil
        session:flush()
    end
    --- One second goes by for all tickers.
    function game.second()
        for _, ticker in ipairs({ unpack(session.world.tickers or {}) }) do
            if not ticker.cancelled then
                ticker.fn(ticker)
            end
        end
        session:flush()
    end
    session.world.beforeFile = function(path)
        if opts.adapter and string.find(path, "/Page.lua", 1, true) then
            opts.adapter(session.ns[Boot.ADDON], game)
        end
    end
    local framesBefore = #session.world.frames
    game.ns = session:load(Boot.ADDON)
    function game.login()
        if opts.before then
            opts.before(game)
        end
        if game.polestar then
            game.frame = game.polestar.fake.login()
        end
        game.dui.fake.login()
        session:fire("PLAYER_LOGIN")
        session:fire("PLAYER_ENTERING_WORLD", true, false)
        session:flush()
        if opts.loading ~= true then
            session:fire("LOADING_SCREEN_DISABLED")
            session:flush()
        end
        game.ownFrames = #session.world.frames - framesBefore
        return game
    end
    if opts.login ~= false then
        game.login()
    end
    function game.set(key, value)
        game.dui.fake.playerSets(Boot.ADDON, key, value)
        session:flush()
    end
    function game.click(tab)
        game.button(tab):Click("LeftButton") -- a disabled button hears nothing
        session:flush()
    end
    -- The tab's button: found by its words, as a player finds it.
    function game.button(tab)
        for _, entry in ipairs(game.dui.fake.texts) do
            local parent = entry.text:GetParent()
            if rawget(parent, "Pick") and string.find(string.lower(entry.text:GetText() or ""), "^" .. tab) then
                return parent
            end
        end
    end
    function game.words(tab)
        return game.button(tab).text:GetText()
    end
    --- True while a dot shows on that tab.
    function game.dot(tab)
        return game.button(tab).dot:IsShown()
    end
    -- The menu of guides on our page. Its row has get and set of its own, as DaylightUI allows, instead of a key.
    function game.menu()
        for _, group in ipairs(game.dui.fake.modules[Boot.ADDON].options.pages[2].groups) do
            for _, item in ipairs(group.items) do
                if item.get then
                    assert(item.type == "dropdown" and item.key == nil and type(item.set) == "function")
                    return item
                end
            end
        end
    end
    --- True while that menu shows.
    function game.asksForGuide()
        return not game.menu().hidden(game.ns.Get)
    end
    --- The player picks a guide in it, by its id. Like the real menu it takes only what it lists.
    function game.pick(id)
        local _, order = game.menu().choices()
        local listed = false
        for _, one in ipairs(order) do
            listed = listed or one == id
        end
        assert(listed and game.asksForGuide(), "not in the menu: " .. id)
        assert(game.menu().set(id) ~= false, "refused: " .. id)
        session:flush()
    end
    --- Our question, while it shows: { frame, title, text, buttons = words -> button, words }. Else nil.
    function game.question()
        local window = game.ns.Ask.Window()
        if not window or not window:IsVisible() then
            return nil
        end
        local found = { frame = window, buttons = {}, words = {} }
        found.title, found.text = window.title:GetText(), window.text:GetText()
        for _, button in ipairs(game.dui.fake.buttons) do
            if button:GetParent() == window and button:IsShown() then
                found.buttons[button.text:GetText()] = button
                found.words[#found.words + 1] = button.text:GetText()
            end
        end
        return found
    end
    --- The secure button that lies over this one, or nil.
    function game.keyOver(button)
        for _, key in ipairs(game.keys) do
            local _, to = key:GetPoint(1)
            if key:IsVisible() and to == button then
                return key
            end
        end
    end
    --- The mouse goes onto a button of the question. A key that comes to lie over it takes the mouse from it.
    --- Returns what is on top there.
    function game.hover(button)
        session:script(button, "OnEnter")
        local key = game.keyOver(button)
        if key then
            key._mouseOver = true
            session:script(button, "OnLeave")
            session:script(key, "OnEnter")
        end
        return key or button
    end
    --- The mouse goes away from what game.hover returned.
    function game.unhover(top)
        top._mouseOver = false
        session:script(top, "OnLeave")
    end
    --- The player presses a button of the question.
    function game.answer(words)
        game.hover(game.question().buttons[words]):Click("LeftButton")
        session:flush()
    end
    --- The button on our page to choose again, while it shows, else nil.
    function game.again()
        for _, group in ipairs(game.dui.fake.modules[Boot.ADDON].options.pages[2].groups) do
            for _, item in ipairs(group.items) do
                if item.type == "button" and not (item.hidden and item.hidden(game.ns.Get)) then
                    return item
                end
            end
        end
    end
    --- The row of our options page for one setting.
    function game.row(key)
        for _, group in ipairs(game.dui.fake.modules[Boot.ADDON].options.pages[2].groups) do
            for _, item in ipairs(group.items) do
                if item.key == key then
                    return item
                end
            end
        end
    end
    --- True when that row shows.
    function game.shows(key)
        local row = game.row(key)
        return row ~= nil and not (row.hidden and row.hidden(game.ns.Get))
    end
    --- The button that turns on DaylightUI's own quest tracker, while the page shows it, else nil.
    function game.trackerButton()
        for _, group in ipairs(game.dui.fake.modules[Boot.ADDON].options.pages[2].groups) do
            for _, item in ipairs(group.items) do
                if item.label == "Use DaylightUI's quest tracker" and not item.hidden(game.ns.Get) then
                    return item
                end
            end
        end
        return nil
    end
    --- A line that shows on our options page and contains the words. Without words: any line but the one that says
    --- that nobody has tried the guide yet.
    function game.page(words)
        local module = game.dui.fake.modules[Boot.ADDON]
        local function get(key)
            return game.ns.Get(key)
        end
        for _, group in ipairs(module.options.pages[2].groups) do
            for _, item in ipairs(group.items) do
                if item.type == "text" and not item.hidden(get) then
                    local label = item.label()
                    if
                        words and string.find(label, words, 1, true)
                        or not words and not string.find(label, "^Not tested yet")
                    then
                        return label
                    end
                end
            end
        end
    end
    return game
end

--- How the quest list is now, to compare: where, how high, how visible, which settings.
function Boot.listState(game)
    local quests = game.quests
    local holder = quests.tracker.holder
    local points = {}
    for i = 1, holder:GetNumPoints() do
        local point, to, toPoint, x, y = holder:GetPoint(i)
        points[i] = { point, to:GetName(), toPoint, x, y }
    end
    local db = {}
    for key, value in pairs(quests.db) do
        db[key] = value
    end
    return {
        parent = holder:GetParent():GetName(),
        points = points,
        strata = holder:GetFrameStrata(),
        level = holder:GetFrameLevel(),
        clamped = holder:IsClampedToScreen(),
        scale = holder:GetScale(),
        alpha = holder:GetAlpha(),
        itemsAlpha = quests.items.holder:GetAlpha(),
        shown = quests.tracker.view:IsShown(),
        suspended = quests.mover.suspended,
        fadeHeld = quests.fade.held,
        settings = db,
    }
end

return Boot
