-- The banner for an achievement (Banners/Achievements.lua): that nothing of ours is there while it is off, what it
-- says, that several play one after another and never over another banner, a film or a welcome, and that the game's own
-- pop-up is see-through only while ours shows the same one. How it looks is judged on scripts/banner-sheet.ts.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")

local AGAIN = 0x02000000

-- saved = what banners.achievement holds; change(it) before Lustre loads.
local function boot(saved, change)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env, world = session.env, session.world
    local it = { session = session, env = env, world = world, seen = {}, frames = {}, film = false }
    world.now = 100
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    local dui = Daylight.install(session, { saved = { Lustre = { banners = { achievement = saved } } } })
    it.dui, it.fake = dui, dui.fake

    -- DaylightUI's banners: only whether one shows.
    it.theirs = {}
    local qol = { Flight = {} }
    for _, name in ipairs({ "LevelUp", "ZoneTitle", "RepBanner", "LastLight" }) do
        qol[name] = {
            Showing = function()
                return it.theirs[name] == true
            end,
        }
    end
    function qol.Flight.Welcoming()
        return it.theirs.Flight == true
    end
    if not dui:GetModule("QoL") then
        dui.fake.modules.QoL = { name = "QoL", options = { pages = {} } }
    end
    dui:GetModule("QoL").ns = qol

    -- The game: achievements 1 to 9, in Exploration, which is in World.
    it.list = {}
    for id = 1, 9 do
        it.list[id] = { name = "Challenge " .. id, flags = 0, icon = 1000 + id, guild = false, worth = 10 }
    end
    env.bit = bit
    env.ACHIEVEMENT_UNLOCKED = "Herausforderung"
    env.ACHIEVEMENT_FLAGS_TOAST_ON_REPEAT_COMPLETION = AGAIN
    env.GetAchievementInfo = function(id)
        local a = it.list[id]
        if a then
            return id, a.name, 5, true, 1, 1, 27, "text", a.flags, a.icon, "", a.guild, true, "", false
        end
    end
    env.GetAchievementCategory = function()
        return 97
    end
    env.GetCategoryInfo = function(id)
        if id == 97 then
            return "Kalimdor", 96
        end
        return "Erkundung", -1
    end
    env.Constants = env.Constants or {}
    env.Constants.LegacyConsts = { LEGACY_POINTS_TRAIT_CURRENCY_ID = 4225 }
    env.C_Traits = env.C_Traits or {}
    env.C_Traits.GetTraitCurrencyForAchievement = function(currency, id)
        assert.equals(4225, currency)
        return it.list[id].worth
    end
    env.InCinematic = function()
        return it.film
    end
    env.IsInCinematicScene = function()
        return false
    end
    env.AchievementAlertSystem = {}
    -- As Blizzard_FrameXML/Mainline/AlertFrames.lua: under the mouse it only begins to end once the mouse leaves.
    env.AlertFrame_ShowNewAlert = function(alert)
        alert:Show()
        alert.ending = not alert:IsMouseOver()
    end
    if change then
        change(it)
    end
    local create = env.CreateFrame
    env.CreateFrame = function(...)
        local frame = create(...)
        it.frames[#it.frames + 1] = frame
        return frame
    end
    it.ns = session:load("Lustre")
    local new = it.ns.BannerStyles.New
    it.ns.BannerStyles.New = function(parent, kind, style)
        local o = new(parent, kind, style)
        if kind == "achievement" then
            it.last = o
        end
        return o
    end
    dui.fake.login()
    session:flush()
    it.ticks = #(world.tickers or {})

    -- One look of our timer.
    function it.tick()
        for _, ticker in ipairs(world.tickers or {}) do
            if not ticker.cancelled then
                ticker.fn(ticker)
            end
        end
    end
    function it.running()
        local n = 0
        for _, ticker in ipairs(world.tickers or {}) do
            n = n + (ticker.cancelled and 0 or 1)
        end
        return n
    end
    function it.earn(id, already)
        session:fire("ACHIEVEMENT_EARNED", id, already)
    end
    function it.up()
        return it.last ~= nil and it.last.frame:IsShown()
    end
    function it.says(key)
        local text = it.last.lines[key]
        return it.up() and text:IsShown() and text:GetText() or nil
    end
    -- Its time is over, and it is gone.
    function it.done()
        local timers = world.timers
        world.timers = {}
        for _, fn in ipairs(timers) do
            fn()
        end
        it.ns.BannerKit.Hide(it.last)
        it.tick()
    end
    -- A pop-up of the game's for an achievement.
    function it.alert(id, queue)
        local alert = create("Button", nil, env.UIParent)
        alert:Hide()
        alert:EnableMouse(true)
        local art, icon = alert:CreateTexture(), create("Frame", nil, alert)
        alert.glow, alert.shine = alert:CreateTexture(), alert:CreateTexture()
        art:SetAlpha(0.8)
        icon:SetAlpha(1)
        alert.GetRegions = function()
            return art, alert.glow, alert.shine
        end
        alert.GetChildren = function()
            return icon
        end
        alert:SetScript("OnEnter", function()
            alert.ending = false
        end)
        alert:SetScript("OnLeave", function()
            alert.ending = true
        end)
        -- The mouse goes there or away. The game only says so to a frame that notices it.
        function alert.point(over)
            alert._mouseOver = over
            if alert:IsMouseMotionEnabled() then
                alert:GetScript(over and "OnEnter" or "OnLeave")(alert)
            end
        end
        alert.id, alert.queue, alert.art, alert.icon = id, queue or env.AchievementAlertSystem, art, icon
        return alert
    end
    function it.seeThrough(alert)
        assert.truthy(alert:IsShown()) -- never hidden: its end frees the place for the next one
        assert.equals(1, alert:GetAlpha()) -- the game animates this one
        local gone = alert.art:GetAlpha() == 0
        assert.equals(gone and 0 or 0.8, alert.art:GetAlpha())
        assert.equals(gone and 0 or 1, alert.icon:GetAlpha())
        assert.equals(not gone, alert:IsMouseClickEnabled())
        assert.is_true(alert:IsMouseMotionEnabled()) -- or one under the mouse never ends
        return gone
    end
    return it
end

local ON = { on = true }

describe("the banner for achievements", function()
    it("is off at first: no event, no timer, no hook, no mover, and the pop-up as always", function()
        local it = boot()
        assert.equals(false, it.ns.Get("banners.achievement.on"))
        assert.equals(0, #it.world.hooks)
        assert.is_nil(it.fake.movers["plugin.Lustre.achievement"])
        it.earn(1, false)
        local alert = it.alert(1)
        it.env.AlertFrame_ShowNewAlert(alert)
        assert.falsy(it.seeThrough(alert))
        assert.is_nil(it.last)
        assert.equals(0, it.running())
        assert.equals(0, #it.seen)
    end)

    it("says the game's word with the group, the name and the points, and shows the icon", function()
        local it = boot(ON)
        it.earn(1, false)
        assert.equals("Herausforderung  ·  Erkundung", it.says("label"))
        assert.equals("Challenge 1", it.says("name"))
        assert.truthy(string.find(it.says("points"), "+10", 1, true))
        assert.is_nil(it.says("more"))
        assert.equals(1001, it.last.icon:GetTexture())
        assert.equals(0, #it.seen)
    end)

    it("leaves out points there are none of, and a group without a name", function()
        local it = boot(ON)
        it.list[1].worth = 0
        it.env.GetCategoryInfo = function() end
        it.earn(1, false)
        assert.equals("Herausforderung", it.says("label"))
        assert.is_nil(it.says("points"))
    end)

    it("does nothing for a guild's, for missing or secret data, and leaves those to the pop-up", function()
        local it = boot(ON)
        it.list[1].guild = true
        it.list[2].name = nil
        it.list[3].icon = nil
        it.list[4].name = Harness.secret("Hidden")
        for _, id in ipairs({ 1, 2, 3, 4, 99 }) do
            it.earn(id, false)
            local alert = it.alert(id)
            it.env.AlertFrame_ShowNewAlert(alert)
            assert.falsy(it.seeThrough(alert))
        end
        assert.is_nil(it.last)
        assert.equals(0, #it.seen)
    end)

    it(
        "follows the game for one another character has: only when the achievement asks for it, without points",
        function()
            local it = boot(ON)
            it.earn(1, true)
            assert.is_nil(it.last)
            it.list[2].flags = AGAIN + 1
            it.earn(2, true)
            assert.equals("Challenge 2", it.says("name"))
            assert.is_nil(it.says("points"))
        end
    )

    it("plays several one after another, and the third counts the rest", function()
        local it = boot(ON)
        for id = 1, 5 do
            it.earn(id, false)
        end
        assert.equals("Challenge 1", it.says("name"))
        it.done()
        assert.equals("Challenge 2", it.says("name"))
        assert.is_nil(it.says("more"))
        it.done()
        assert.equals("Challenge 3", it.says("name"))
        assert.equals("and 2 more", it.says("more"))
        it.earn(6, false)
        assert.equals("and 3 more", it.says("more"))
        it.done()
        assert.falsy(it.up())
        assert.equals(0, it.running())
        it.earn(7, false) -- a new burst begins anew
        assert.equals("Challenge 7", it.says("name"))
        assert.is_nil(it.says("more"))
        assert.equals(0, #it.seen)
    end)

    it("waits for every other banner, a welcome, a film and the AFK screen", function()
        for _, name in ipairs({ "LevelUp", "ZoneTitle", "RepBanner", "LastLight", "Flight" }) do
            local it = boot(ON)
            it.theirs[name] = true
            it.earn(1, false)
            it.tick()
            assert.falsy(it.up(), name)
            it.theirs[name] = false
            it.tick()
            assert.truthy(it.up(), name)
        end
        local it = boot(ON)
        it.film = true
        it.earn(1, false)
        it.tick()
        assert.falsy(it.up())
        it.film = false
        it.ns.Banners.Showing = function()
            return true
        end
        it.tick()
        assert.falsy(it.up())
        it.ns.Banners.Showing = function()
            return false
        end
        it.env.EventToastManagerFrame = it.env.CreateFrame("Frame")
        local toast = {}
        it.env.EventToastManagerFrame.IsCurrentlyToasting = function()
            return toast
        end
        it.tick()
        assert.falsy(it.up())
        toast = nil
        it.tick()
        assert.truthy(it.up())
        assert.equals(0, #it.seen)
    end)

    it("goes when another banner begins, gives the pop-up back, and plays again afterwards", function()
        local it = boot(ON)
        it.earn(1, false)
        local alert = it.alert(1)
        it.env.AlertFrame_ShowNewAlert(alert)
        assert.truthy(it.seeThrough(alert))
        it.theirs.LevelUp = true
        it.tick()
        assert.truthy(it.last.leaving or not it.up())
        assert.falsy(it.seeThrough(alert))
        it.ns.BannerKit.Hide(it.last)
        it.tick()
        assert.falsy(it.up())
        it.theirs.LevelUp = false
        it.tick()
        assert.equals("Challenge 1", it.says("name"))
        assert.truthy(it.seeThrough(alert))
        assert.equals(0, #it.seen)
    end)

    it("plays in a fight, without the mouse", function()
        local it = boot(ON)
        it.world.combat = true
        it.earn(1, false)
        assert.truthy(it.up())
        assert.falsy(it.last.frame:IsMouseEnabled())
        assert.equals(0, #it.seen)
    end)
end)

describe("the game's pop-up for an achievement", function()
    it("is see-through in either order of the events, and only for the one ours shows", function()
        local it = boot(ON)
        local first, second = it.alert(1), it.alert(2)
        it.env.AlertFrame_ShowNewAlert(first)
        assert.falsy(it.seeThrough(first))
        it.earn(1, false)
        assert.truthy(it.seeThrough(first))
        it.earn(2, false)
        it.env.AlertFrame_ShowNewAlert(second)
        assert.falsy(it.seeThrough(second))
        it.done()
        assert.truthy(it.seeThrough(second))
        assert.truthy(it.seeThrough(first)) -- ours was seen: it stays so to its end
        assert.falsy(first.glow:IsShown())
        assert.falsy(first.shine:IsShown())
        first.id = 9 -- the game uses the frame again
        it.env.AlertFrame_ShowNewAlert(first)
        assert.falsy(it.seeThrough(first))
        assert.equals(0, #it.seen)
    end)

    it("still ends when it came up under the mouse, or the mouse was on it", function()
        for _, early in ipairs({ true, false }) do
            local it = boot(ON)
            local alert = it.alert(1)
            if early then
                alert._mouseOver = true
                it.earn(1, false)
                it.env.AlertFrame_ShowNewAlert(alert)
            else
                it.env.AlertFrame_ShowNewAlert(alert)
                alert.point(true)
                it.earn(1, false)
            end
            assert.truthy(it.seeThrough(alert))
            assert.falsy(alert.ending)
            alert.point(false)
            assert.truthy(alert.ending)
            assert.equals(0, #it.seen)
        end
    end)

    it("leaves every other pop-up alone", function()
        local it = boot(ON)
        it.earn(1, false)
        local loot = it.alert(1, {})
        it.env.AlertFrame_ShowNewAlert(loot)
        assert.falsy(it.seeThrough(loot))
    end)

    it("is back at once when the banner is turned off, and hooked only once", function()
        local it = boot(ON)
        it.earn(1, false)
        local alert, hooks = it.alert(1), #it.world.hooks
        it.env.AlertFrame_ShowNewAlert(alert)
        assert.truthy(it.seeThrough(alert))
        it.ns.Set("banners.achievement.on", false)
        assert.falsy(it.seeThrough(alert))
        assert.falsy(it.up())
        assert.equals(0, it.running())
        assert.is_true(it.fake.movers["plugin.Lustre.achievement"].suspended)
        it.earn(2, false)
        assert.falsy(it.up())
        it.ns.Set("banners.achievement.on", true)
        assert.falsy(it.fake.movers["plugin.Lustre.achievement"].suspended)
        assert.equals(hooks, #it.world.hooks)
        it.earn(3, false)
        assert.equals("Challenge 3", it.says("name"))
    end)

    it("is back after an error of ours, which is reported", function()
        local it = boot(ON)
        it.earn(1, false)
        local alert = it.alert(1)
        it.env.AlertFrame_ShowNewAlert(alert)
        assert.truthy(it.seeThrough(alert))
        it.ns.Banners.Showing = function()
            error("broken")
        end
        it.tick()
        assert.equals(1, #it.seen)
        assert.falsy(it.seeThrough(alert))
        assert.falsy(it.up())
        assert.equals(0, it.running())
        it.earn(2, false)
        local second = it.alert(2)
        it.env.AlertFrame_ShowNewAlert(second)
        assert.falsy(it.seeThrough(second))
        assert.equals(1, #it.seen)
    end)
end)

describe("the place and the preview of the achievement banner", function()
    it("has a mover of its own, and stands still in unlock mode", function()
        local it = boot(ON)
        local mover = it.fake.movers["plugin.Lustre.achievement"]
        assert.equals("Achievement banner", mover.label)
        assert.falsy(mover.suspended)
        assert.is_nil(it.last)
        it.fake.unlocked = true
        it.dui.fake.fire("UnlockChanged", true)
        assert.equals("Explore Elwynn Forest", it.says("name"))
        it.fake.unlocked = false
        it.dui.fake.fire("UnlockChanged", false)
        assert.falsy(it.up())
        assert.equals(0, #it.seen)
    end)

    it("follows the page while it stands still in unlock mode, and only then", function()
        local it = boot(ON)
        it.ns.Set("banners.achievement.size", 1.2)
        assert.is_nil(it.last)
        it.fake.unlocked = true
        it.dui.fake.fire("UnlockChanged", true)
        local plate = it.last
        it.ns.Set("banners.achievement.size", 1.5)
        it.ns.Set("banners.achievement.opacity", 0.5)
        assert.equals(1.5, plate.frame:GetScale())
        assert.equals(0.5, plate.frame:GetAlpha())
        it.ns.Set("banners.achievement.style", "runes")
        assert.equals("runes", it.last.style.id)
        assert.truthy(it.up())
        assert.falsy(plate.frame:IsShown())
        assert.equals(1.5, it.last.frame:GetScale())
        local dressed, words = 0, it.ns.BannerStyles.Words
        it.ns.BannerStyles.Words = function(...)
            dressed = dressed + 1
            return words(...)
        end
        it.dui.fake.fire("StyleChanged")
        assert.equals(1, dressed)
        it.fake.unlocked = false
        it.dui.fake.fire("UnlockChanged", false)
        it.ns.Set("banners.achievement.style", "scroll")
        it.dui.fake.fire("StyleChanged")
        assert.falsy(it.up())
        assert.equals(1, dressed)
        assert.equals(0, #it.seen)
    end)

    it("does not count examples with what was really earned", function()
        local it = boot(ON)
        for id = 1, 3 do
            it.earn(id, false)
        end
        it.done()
        it.ns.Achievements.Preview(5)
        it.done()
        assert.equals("Challenge 3", it.says("name"))
        assert.is_nil(it.says("more"))
        it.done()
        assert.falsy(it.up())
        it.ns.Achievements.Preview()
        assert.equals("Explore Elwynn Forest", it.says("name"))
        assert.equals(0, #it.seen)
    end)

    it("previews while it is off, one or five, and makes way for a real one", function()
        local it = boot()
        it.ns.Achievements.Preview()
        assert.equals("Explore Elwynn Forest", it.says("name"))
        assert.is_true(it.fake.movers["plugin.Lustre.achievement"].suspended)
        it.done()
        assert.falsy(it.up())
        assert.equals(0, it.running())
        it.ns.Set("banners.achievement.on", true)
        it.ns.Achievements.Preview(5)
        it.done()
        it.done()
        assert.equals("and 2 more", it.says("more"))
        it.earn(4, false)
        assert.equals("Challenge 4", it.says("name"))
        assert.is_nil(it.says("more"))
        it.done()
        assert.falsy(it.up())
        assert.equals(0, #it.seen)
    end)

    -- A letter is 6 wide in the stubs, whatever its size: so what fits is reckoned from the size it got.
    it("draws every style, and a long name over two lines that hold it", function()
        for _, style in ipairs({ "scroll", "runes", "ribbon", "standard", "wings", "crystals" }) do
            local it = boot({ on = true, style = style })
            it.earn(1, false)
            local name = it.last.lines.name
            local wide = name:GetWidth()
            local function say(letters)
                it.list[2].name = string.rep("x", letters)
                it.ns.Set("banners.achievement.on", false)
                it.ns.Set("banners.achievement.on", true)
                it.earn(2, false)
                assert.truthy(it.up(), style)
                local _, size = name:GetFont()
                return size / 22, name._oneLine, name._maxLines
            end
            local one = math.floor(wide / 6)
            local part, single = say(one)
            assert.equals(1, part, style)
            assert.truthy(single, style)
            for _, letters in ipairs({ one + 2, one * 2, one * 2 + 15 }) do
                local most
                part, single, most = say(letters)
                assert.falsy(single, style)
                assert.equals(2, most, style)
                assert.truthy(part >= 0.6 and letters * 6 * part <= 1.8 * wide + 0.01, style .. " " .. letters)
                assert.equals(letters == one + 2, part == 1, style)
            end
            part, single = say(one * 9) -- no size would hold it: two lines, and the game ends them in dots
            assert.equals(0.6, part, style)
            assert.falsy(single, style)
            part, single = say(5)
            assert.equals(1, part, style)
            assert.truthy(single, style)
            assert.equals(0, #it.seen, style)
        end
    end)
end)

describe("the page for the achievement banner", function()
    local function open(saved)
        local it = boot(saved)
        it.ns.Set("banners.place", "achievement")
        return it, Pages.open(it.session, it.dui, "Lustre.banners")
    end

    it("has six styles without DaylightUI's own, the switch, and says when it is off", function()
        local it, page = open()
        assert.equals("Achievements", page.title())
        assert.equals(6, #page.tiles("Style: achievements"))
        assert.equals("Golden wings", page.checked("Style: achievements"))
        assert.truthy(string.find(page.why(), "This banner is off", 1, true))
        it.ns.Set("banners.achievement.on", true)
        page.refresh()
        assert.falsy(string.find(page.why() or "", "This banner is off", 1, true))
        page.click("Achievements on the screen")
        assert.truthy(it.up())
        assert.equals(0, #it.seen)
    end)

    it("counts what is changed, and Reset page puts it back", function()
        local it, page = open()
        assert.is_true(page.rows[1].item.hidden())
        page.click("Style: achievements", "Rune circle")
        it.ns.Set("banners.achievement.on", true)
        page.refresh()
        assert.equals("2 settings on this page are changed", page.rows[1].item.label())
        it.ns.ResetBanners()
        assert.equals(false, it.ns.Get("banners.achievement.on"))
        assert.equals("wings", it.ns.Get("banners.achievement.style"))
        assert.equals(0, #it.seen)
    end)
end)
