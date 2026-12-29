-- A made-up second guide AddOn, "Compass", with its adapter, to prove that the core serves more than Polestar. Its
-- window is what Polestar's is not: it keeps its own size and place (and saves them), the current step stands in a
-- frame above it, it may come late or be made anew, and it may be protected in a fight.
--
--   local Other = dofile("tests/GuideTandem/other_guide.lua")
--   local game = Boot.start(Harness, { install = Other.install(opts), adapter = Other.adapter(opts) })
--
-- opts: late = true: no window until game.compass.open(); away = true: installed, but it does not run yet;
-- noTabs = a guide with a look only; wait = seconds the core looks for the window; look = "words" for a guide whose
-- look DaylightUI has already; tested = true; companion = true: it is no guide but stands beside one, with a place part
-- instead of tabs. game.compass has frame, steps, body, log (what the adapter was asked),
-- placed (each call of the place's Set).
local Boot = dofile("tests/GuideTandem/boot.lua")

local Other = { FOLDER = "CompassGuide" }

function Other.install(opts)
    opts = opts or {}
    return function(game)
        local env, world = game.session.env, game.session.world
        local compass = { saved = {}, log = {}, look = false, placed = {} }
        game.compass = compass
        env.CompassGuide = compass
        function compass.fighting()
            return world.combat
        end
        if opts.away then
            world.installed[Other.FOLDER] = { Title = "Compass" }
        else
            world.loaded[Other.FOLDER] = true
        end
        -- The window. Whoever sizes or moves it changes what this AddOn saves, so nobody else may.
        function compass.open()
            local frame = env.CreateFrame("Frame", nil, env.UIParent)
            frame:SetSize(240, 125)
            frame:SetPoint("TOPLEFT", env.UIParent, "BOTTOMLEFT", 100, 600)
            frame:SetFrameStrata("BACKGROUND")
            frame:SetFrameLevel(100)
            for _, method in ipairs({ "SetSize", "SetHeight", "SetWidth", "SetPoint", "ClearAllPoints", "SetParent" }) do
                frame[method] = function()
                    error("Compass saves its size and place: " .. method, 0)
                end
            end
            compass.frame = frame
            compass.body = env.CreateFrame("Frame", nil, frame)
            compass.steps = env.CreateFrame("Frame", nil, env.UIParent)
            compass.steps:SetSize(240, 40)
            compass.steps:SetPoint("BOTTOMLEFT", env.UIParent, "BOTTOMLEFT", 100, 600)
            if opts.protected then
                Boot.protect(game.session, frame) -- a secure button is its child: its ordinary children stay free
            end
            return frame
        end
        --- A kill or loot counts for the step, in a fight too. sees(words): the player sees them in the guide now.
        function compass.goal(text)
            compass.words = text
            if not (compass.steps:IsProtected() and world.combat) then
                compass.redraw()
            end
        end
        function compass.sees(text)
            return compass.steps:IsVisible() and string.find(compass.words or "", text, 1, true) ~= nil
        end
        --- It draws itself again, and shows what it wants to show.
        function compass.redraw()
            compass.body:Show()
            compass.steps:Show()
        end
        if not opts.late then
            compass.open()
        end
    end
end

function Other.adapter(opts)
    opts = opts or {}
    return function(ns)
        local guide = ns.Guides.Add({
            id = "compass",
            label = "Compass",
            folders = { Other.FOLDER },
            tested = opts.tested,
            companion = opts.companion,
        })
        Other.guide = guide
        local function compass()
            return _G.CompassGuide or ns.compass
        end
        guide.look = {
            default = opts.lookDefault,
            Set = not opts.look and function(on)
                if on and ns.failLook then
                    error("no look", 0)
                end
                compass().look = on
            end or nil,
            Status = function()
                return opts.look
            end,
        }
        if opts.companion then
            -- As a real one would do it: its column asks again each time something moves.
            local on = false
            local follow = guide.GuardPlace(function()
                if ns.failPlace then
                    error("no place", 0)
                end
                compass().at = on and { ns.Dock.Stand() } or nil
                compass().follows = (compass().follows or 0) + 1
            end)
            guide.place = {
                default = opts.placeDefault,
                Set = function(want)
                    assert(not compass().fighting(), "the contract: a place is never set in a fight")
                    table.insert(compass().placed, want)
                    on = want
                    follow()
                    if not want then
                        compass().at = nil
                    end
                end,
                Status = function()
                    return opts.placeWords
                end,
            }
            ns.Dock.OnMoved(follow)
        end
        if opts.noTabs or opts.companion then
            return
        end
        guide.tabs = {
            wait = opts.wait,
            Start = function()
                if ns.failStart then
                    error("cannot start", 0)
                end
            end,
            Find = function()
                local own = compass()
                if type(own) ~= "table" then
                    return nil, "This version of Compass is not supported."
                elseif not own.frame then
                    return nil
                elseif not (ns.IsFrame(own.body) and ns.IsFrame(own.steps)) then
                    return nil, "Compass has other parts than we know."
                end
                return {
                    frame = own.frame,
                    parts = { own.body, own.steps },
                    strata = "LOW",
                    panel = true,
                }
            end,
            Area = function()
                return 35, 500
            end,
            Edges = function(window)
                return { under = window.frame } -- the steps stand over it
            end,
            HideGuide = function()
                local own = compass()
                if ns.failHide then
                    error("cannot hide", 0)
                end
                own.log[#own.log + 1] = "hide"
                own.body:Hide()
                own.steps:Hide()
            end,
            ShowGuide = function()
                local own = compass()
                own.log[#own.log + 1] = "show"
                own.body:Show()
                own.steps:Show()
            end,
            Folded = function()
                return compass().folded == true
            end,
            Hook = function(window)
                local own = compass()
                own.hooks = (own.hooks or 0) + 1
                own.body:HookScript(
                    "OnShow",
                    guide.GuardTabs(function()
                        if guide.Tab() == "quests" and window.frame == own.frame then
                            guide.Moved()
                        end
                    end)
                )
            end,
        }
    end
end

--- Starts a game with Compass. opts.compass = the options above; the rest is Boot.start's.
function Other.start(Harness, opts)
    opts = opts or {}
    local install = Other.install(opts.compass)
    opts.install = function(game)
        install(game)
    end
    local adapter = Other.adapter(opts.compass)
    opts.adapter = function(ns, game)
        ns.compass = game.compass
        adapter(ns)
    end
    local game = Boot.start(Harness, opts)
    game.guide = Other.guide
    return game
end

return Other
