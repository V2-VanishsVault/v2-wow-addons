-- NavArrows.lua (ADR-0113): ours on DaylightUI's quest arrow, Polestar's and RestedXP's, and how Arrows.lua waits
-- for an AddOn that loads later. The three are fakes of our own, so this does not prove how the real ones behave.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Nav = dofile("tests/stubs/navarrows.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "Page%.lua$" } }

-- make(session, dui) builds the fakes before Lustre loads. frames() = every frame made since then.
local function boot(make)
    local session = Harness.new(CORE)
    local dui = Daylight.install(session)
    local theirs = make and make(session, dui)
    local frames = {}
    local create = session.env.CreateFrame
    session.env.CreateFrame = function(...)
        local frame = create(...)
        frames[#frames + 1] = frame
        local texture = frame.CreateTexture
        function frame.CreateTexture(...)
            frame.testLayers = frame.testLayers or {}
            table.insert(frame.testLayers, (texture(...)))
            return frame.testLayers[#frame.testLayers]
        end
        return frame
    end
    local ns = session:load("Lustre")
    for i = #frames, 1, -1 do
        frames[i] = nil
    end
    dui.fake.login()
    return ns, theirs, session, dui, frames
end

-- One frame of the game: OnUpdate on every frame of ours that has one and can be seen. Returns how many ran.
local function tick(session, frames)
    local ran = 0
    for _, frame in ipairs(frames) do
        if frame:IsVisible() and frame:GetScript("OnUpdate") then
            session:script(frame, "OnUpdate", 0.1)
            ran = ran + 1
        end
    end
    return ran
end

-- Our arrow on their frame, or nil.
local function ours(frames, host)
    for _, frame in ipairs(frames) do
        if frame:GetParent() == host and #(frame.testLayers or {}) == 3 then
            return frame
        end
    end
end

local function why(ns, id)
    local ok, words = ns.Arrows.Available(id)
    assert.equals(false, ok)
    return words
end

local function has(text, part)
    assert.truthy(text and string.find(text, part, 1, true), tostring(text))
end

-- What is the same for these four. Each case: id, make, host(theirs), region(theirs), point(theirs, angle), and
-- break_(theirs, session) = a call of theirs that fails from now on.
local CASES = {
    {
        id = "quest",
        make = function(session, dui)
            local quest = Nav.quest(session, dui)
            quest.show()
            return quest
        end,
        host = function(quest)
            return quest.frame
        end,
        region = function(quest)
            return quest.frame.arrow
        end,
        point = function(quest, angle)
            function quest.frame.arrow.GetRotation()
                return angle
            end
        end,
        break_ = function(quest)
            quest.frame.arrow.GetRotation = nil
            quest.frame.arrow.GetRotation = function()
                error("broken by the spec")
            end
        end,
    },
    {
        id = "polestar",
        make = Nav.polestar,
        host = function(star)
            return star.frame
        end,
        region = function(star)
            return star.dial
        end,
        point = function(star, angle)
            star.angle = angle
        end,
        break_ = function(star)
            star.arrow.GetAngle = function()
                error("broken by the spec")
            end
        end,
    },
    {
        id = "restedxp",
        make = Nav.restedxp,
        host = function(rxp)
            return rxp.frame
        end,
        region = function(rxp)
            return rxp.texture
        end,
        point = function(rxp, angle)
            function rxp.texture.GetRotation()
                return angle
            end
        end,
        break_ = function(rxp)
            rxp.texture.GetRotation = function()
                error("broken by the spec")
            end
        end,
    },
    {
        id = "zygor",
        make = Nav.zygor,
        host = function(zygor)
            return zygor.frame
        end,
        region = function(zygor)
            return zygor.frame.arrow
        end,
        point = function(zygor, angle)
            zygor.travel(angle)
        end,
        break_ = function(zygor)
            zygor.frame.arrow.IsShown = function()
                error("broken by the spec")
            end
        end,
    },
}

for _, case in ipairs(CASES) do
    describe("NavArrows.lua, the " .. case.id .. " arrow", function()
        local key = "arrows." .. case.id .. ".on"
        local field = "arrow" .. string.upper(string.sub(case.id, 1, 1)) .. string.sub(case.id, 2) .. "Error"

        it("does nothing while it is off", function()
            local ns, theirs, session, dui, frames = boot(case.make)
            dui.fake.fire("StyleChanged")
            session:fire("ADDON_LOADED", "Polestar")
            session:flush()
            assert.equals(0, #frames)
            assert.equals(0, dui.fake.lookHooks(true))
            assert.equals(1, case.region(theirs):GetAlpha())
            assert.equals(false, ns.Arrows.IsLive(case.id))
        end)

        it("lies on theirs, turns with it, and makes theirs see-through without hiding it", function()
            local ns, theirs, session, _, frames = boot(case.make)
            ns.Set("arrows.all.view", "above")
            ns.Set(key, true)
            case.point(theirs, 1)
            tick(session, frames)
            local arrow = ours(frames, case.host(theirs))
            assert.equals(true, arrow:IsVisible())
            assert.equals(0, case.region(theirs):GetAlpha())
            assert.equals(true, case.region(theirs):IsShown())
            assert.equals(1, case.host(theirs):GetScale())
            local _, spot = arrow:GetPoint(1)
            assert.equals(case.region(theirs), spot)
            case.point(theirs, 2.5)
            assert.equals(1, tick(session, frames))
            assert.equals(2.5, arrow.testLayers[1]:GetRotation())
            case.region(theirs):SetAlpha(1) -- they painted
            tick(session, frames)
            assert.equals(0, case.region(theirs):GetAlpha())
            case.host(theirs):Hide()
            assert.equals(0, tick(session, frames))
            assert.equals(false, arrow:IsVisible())
        end)

        it("goes and comes back mid-use, in the same frames", function()
            local ns, theirs, session, dui, frames = boot(case.make)
            ns.Set(key, true)
            tick(session, frames)
            local arrow, made = ours(frames, case.host(theirs)), #frames
            ns.Set(key, false)
            assert.equals(1, case.region(theirs):GetAlpha())
            assert.equals(false, arrow:IsShown())
            assert.equals(0, tick(session, frames))
            assert.equals(0, dui.fake.lookHooks())
            ns.Set(key, true)
            case.point(theirs, 1)
            tick(session, frames)
            ns.Set("arrows.all.shape", "star")
            assert.equals(made, #frames)
            assert.equals(true, arrow:IsVisible())
            has(arrow.testLayers[2]:GetTexture(), "star")
            assert.equals(0, case.region(theirs):GetAlpha())
        end)

        it("passes a secret angle on, and shows theirs while there is no angle", function()
            local ns, theirs, session, _, frames = boot(case.make)
            ns.Set(key, true)
            local arrow = ours(frames, case.host(theirs))
            local secret = Harness.secret(1)
            case.point(theirs, secret)
            tick(session, frames)
            assert.equals(true, rawequal(secret, arrow.testLayers[1]._rotation))
            for _, none in ipairs({ "north", false }) do
                case.point(theirs, none or nil)
                tick(session, frames)
                assert.equals(false, arrow:IsShown())
                assert.equals(1, case.region(theirs):GetAlpha())
            end
            case.point(theirs, 1)
            tick(session, frames)
            assert.equals(true, arrow:IsShown())
            assert.equals(0, case.region(theirs):GetAlpha())
            assert.equals(nil, ns[field])
        end)

        it("puts theirs back after an error, for good", function()
            local ns, theirs, session, dui, frames = boot(case.make)
            ns.Set(key, true)
            local arrow = ours(frames, case.host(theirs))
            case.break_(theirs)
            tick(session, frames)
            has(ns[field], "broken by the spec")
            assert.equals(1, case.region(theirs):GetAlpha())
            assert.equals(false, arrow:IsShown())
            assert.equals(0, dui.fake.lookHooks())
            assert.equals(0, tick(session, frames))
            ns.Set(key, false)
            ns.Set(key, true)
            assert.equals(false, ns.Arrows.IsLive(case.id))
            has(why(ns, case.id), "does not work with this version")
        end)
    end)
end

describe("NavArrows.lua, DaylightUI's quest arrow", function()
    it("waits for the frame DaylightUI makes when its arrow is switched on, and says so", function()
        local ns, quest, session, _, frames = boot(Nav.quest)
        ns.Set("arrows.quest.on", true)
        assert.equals(true, ns.Arrows.IsLive("quest"))
        assert.equals(0, #frames)
        has(ns.Arrows.Note("quest"), "DaylightUI's arrow is off")
        quest.show()
        assert.equals(true, ours(frames, quest.frame):IsVisible())
        assert.equals(0, quest.frame.arrow:GetAlpha())
        assert.equals(nil, ns.Arrows.Note("quest"))
        quest.show(false)
        assert.equals(0, tick(session, frames))
    end)

    it("hides what DaylightUI paints at once, and gives the light its newest strength back", function()
        local ns, quest = boot(CASES[1].make)
        ns.Set("arrows.quest.on", true)
        assert.equals(0, quest.frame.glow:GetAlpha())
        quest.glowAlpha = 0.8
        quest.module.OnStyleChanged()
        assert.equals(0, quest.frame.arrow:GetAlpha())
        assert.equals(0, quest.frame.glow:GetAlpha())
        ns.Set("arrows.quest.on", false)
        assert.equals(0.8, quest.frame.glow:GetAlpha())
    end)

    it("is not offered without the module or its internals", function()
        has(why((boot()), "quest"), "quest tracker is off")
        local ns = boot(function(session, dui)
            Nav.quest(session, dui).module.Refresh = "changed"
        end)
        ns.Set("arrows.quest.on", true)
        assert.equals(false, ns.Arrows.IsLive("quest"))
        has(why(ns, "quest"), "another way")
        ns = boot(function(session, dui)
            local quest = CASES[1].make(session, dui)
            quest.frame.arrow = "changed"
        end)
        has(why(ns, "quest"), "another way")
    end)

    it("leaves a frame alone that turns out different once it is made", function()
        local ns, quest, session, dui, frames = boot(Nav.quest)
        ns.Set("arrows.quest.on", true)
        local strange = session.env.CreateFrame("Frame", nil, session.env.UIParent)
        strange.arrow = strange:CreateTexture()
        session.env.DaylightUIQuestArrow = strange
        quest.module.OnStyleChanged()
        assert.truthy(ns.arrowQuestError)
        assert.equals(1, strange.arrow:GetAlpha())
        assert.equals(0, dui.fake.lookHooks())
        assert.equals(nil, ours(frames, strange))
    end)

    it("goes back when DaylightUI refuses a hook", function()
        local ns, _, _, dui = boot(CASES[1].make)
        local hook = ns.me.Hook
        ns.me.Hook = function(tbl, name, fn)
            return name == "Refresh" and hook(tbl, name, fn) or false
        end
        ns.Set("arrows.quest.on", true)
        has(ns.arrowQuestError, "refused the hook")
        assert.equals(0, dui.fake.lookHooks())
    end)
end)

describe("NavArrows.lua, Polestar's arrow", function()
    it("shows Polestar's own signs in every other mode", function()
        local ns, star, session, _, frames = boot(Nav.polestar)
        ns.Set("arrows.polestar.on", true)
        local arrow = ours(frames, star.frame)
        for _, mode in ipairs({ "arrived", "instruction", "routing", "search", "roam", "escort", "idle" }) do
            star.mode = mode
            tick(session, frames)
            assert.equals(1, star.dial:GetAlpha(), mode)
            assert.equals(false, arrow:IsShown(), mode)
            star.mode = "travel"
            tick(session, frames)
            assert.equals(0, star.dial:GetAlpha(), mode)
            assert.equals(true, arrow:IsShown(), mode)
        end
    end)

    it("keeps out of the way of the hourglass, also when it is switched off meanwhile", function()
        local ns, star, session, _, frames = boot(Nav.polestar)
        ns.Set("arrows.polestar.on", true)
        local arrow = ours(frames, star.frame)
        star.busy(true)
        tick(session, frames)
        assert.equals(false, arrow:IsShown())
        assert.equals(0, star.dial:GetAlpha()) -- Polestar's own doing
        star.busy(false)
        tick(session, frames)
        assert.equals(true, arrow:IsShown())
        assert.equals(0, star.dial:GetAlpha())
        star.busy(true)
        ns.Set("arrows.polestar.on", false)
        assert.equals(0, star.dial:GetAlpha())
        star.busy(false)
        assert.equals(1, star.dial:GetAlpha())
    end)

    it("stands aside when an update changed what we call", function()
        for _, name in ipairs({ "GetMode", "GetAngle", "IsBusy", "frame", "dial" }) do
            for _, value in ipairs({ "changed", false }) do
                local ns, star = boot(function(session)
                    local star = Nav.polestar(session)
                    star.arrow[name] = value or nil
                    return star
                end)
                ns.Set("arrows.polestar.on", true)
                assert.equals(false, ns.Arrows.IsLive("polestar"), name)
                has(why(ns, "polestar"), "another way")
                assert.equals(1, star.dial:GetAlpha())
            end
        end
        for _, nav in ipairs({ "changed", false }) do
            local ns = boot(function(session)
                session.env.Polestar = { Nav = nav or nil }
            end)
            has(why(ns, "polestar"), "another way")
        end
    end)

    it("says when Polestar's own arrow is off", function()
        local ns, star = boot(Nav.polestar)
        star.settings["nav.arrow"] = false
        assert.equals(nil, ns.Arrows.Note("polestar"))
        ns.Set("arrows.polestar.on", true)
        has(ns.Arrows.Note("polestar"), "its own settings")
    end)

    it("says when Polestar gives way to Shortest Path Forever, and how to get the arrow back", function()
        local ns, _, session = boot(Nav.polestar)
        ns.Set("arrows.polestar.on", true)
        local nav, away, yields = session.env.Polestar.Nav, false, true
        nav.HandedOff = function()
            return away
        end
        nav.handoff = {
            Yielding = function()
                return yields
            end,
        }
        assert.equals(nil, ns.Arrows.Note("polestar"))
        away = true
        has(ns.Arrows.Note("polestar"), "/path clear")
        yields = false
        has(ns.Arrows.Note("polestar"), "Integrations")
    end)
end)

describe("NavArrows.lua, RestedXP's arrow", function()
    it("hides with their picture, and never shows or hides it", function()
        local ns, rxp, session, _, frames = boot(Nav.restedxp)
        ns.Set("arrows.restedxp.on", true)
        local arrow = ours(frames, rxp.frame)
        rxp.texture:Hide() -- Shortest Path Forever leads
        local calls = 0
        for _, name in ipairs({ "Show", "Hide", "SetShown", "SetTexture" }) do
            local original = rxp.texture[name]
            rxp.texture[name] = function(...)
                calls = calls + 1
                return original(...)
            end
        end
        tick(session, frames)
        assert.equals(false, arrow:IsShown())
        has(ns.Arrows.Note("restedxp"), "Another addon hides")
        ns.Set("arrows.restedxp.on", false)
        ns.Set("arrows.restedxp.on", true)
        assert.equals(0, calls)
        rxp.texture:Show()
        tick(session, frames)
        assert.equals(true, arrow:IsShown())
        assert.equals(nil, ns.Arrows.Note("restedxp"))
    end)

    it("stands aside for the two AddOns that restyle it", function()
        for _, name in ipairs({ "EUI-RestedXP", "FUI-RestedXP" }) do
            local ns, rxp = boot(function(session)
                session.world.loaded[name] = true
                return Nav.restedxp(session)
            end)
            ns.Set("arrows.restedxp.on", true)
            has(why(ns, "restedxp"), name)
            assert.equals(1, rxp.texture:GetAlpha())
        end
    end)

    it("is not offered when the frame is another than we know", function()
        for _, make in ipairs({
            function(session)
                session.world.loaded.RXPGuides = true
            end,
            function(session)
                Nav.restedxp(session).frame.texture = nil
            end,
            function(session)
                Nav.restedxp(session).texture.GetRotation = "changed"
            end,
        }) do
            has(why((boot(make)), "restedxp"), "another way")
        end
    end)
end)

describe("NavArrows.lua, RestedXP's arrow", function()
    it("grows with RestedXP's Arrow Scale", function()
        local ns, rxp, session, _, frames = boot(Nav.restedxp)
        ns.Set("arrows.restedxp.on", true)
        tick(session, frames)
        local before = ours(frames, rxp.frame):GetHeight()
        rxp.frame:SetSize(64, 64)
        tick(session, frames)
        assert.equals(before * 2, ours(frames, rxp.frame):GetHeight())
    end)
end)

describe("NavArrows.lua, Zygor's arrow", function()
    it("leaves Zygor's other signs alone, and moves to the frame of another arrow skin", function()
        local ns, zygor, session, _, frames = boot(Nav.zygor)
        ns.Set("arrows.zygor.on", true)
        zygor.travel(1)
        tick(session, frames)
        local first = zygor.frame
        assert.equals(0, first.arrow:GetAlpha())
        zygor.special()
        tick(session, frames)
        assert.equals(false, ours(frames, first):IsShown())
        assert.equals(1, first.arrow:GetAlpha())

        zygor.skin()
        session:flush(1)
        assert.equals(nil, ours(frames, first))
        assert.truthy(ours(frames, zygor.frame))
        zygor.travel(2)
        tick(session, frames)
        assert.equals(true, ours(frames, zygor.frame):IsVisible())
        assert.equals(0, zygor.frame.arrow:GetAlpha())
        assert.equals(nil, ns.arrowZygorError)
    end)

    it("says when Zygor's own arrow is off", function()
        local ns, _, session = boot(Nav.zygor)
        ns.Set("arrows.zygor.on", true)
        assert.equals(nil, ns.Arrows.Note("zygor"))
        session.env.ZygorGuidesViewer.db.profile.arrowshow = false
        has(ns.Arrows.Note("zygor"), "off in its own settings")
    end)
end)

describe("NavArrows.lua, the arrows of Guidelime and Azeroth Pilot", function()
    local function angle(frames, host)
        return ours(frames, host).testLayers[1]:GetRotation() % (2 * math.pi)
    end
    local function near(want, got)
        assert.truthy(math.abs(want - got) < 0.001, want .. " ~= " .. got)
    end

    it("read the angle from the picture shown", function()
        local ns, apr, session, _, frames = boot(Nav.apr)
        ns.Set("arrows.all.view", "above")
        ns.Set("arrows.apr.on", true)
        apr.turn(0, 3) -- the 27th of 108: a quarter to the left
        tick(session, frames)
        near(math.pi / 2, angle(frames, apr.frame))
        apr.texture:Hide()
        tick(session, frames)
        assert.equals(false, ours(frames, apr.frame):IsShown())
    end)

    it("glide from one picture to the next, the short way round", function()
        local ns, apr, session, _, frames = boot(Nav.apr)
        ns.Set("arrows.all.view", "above")
        ns.Set("arrows.apr.on", true)
        apr.turn(8, 11) -- the last one, just right of straight ahead
        for _, frame in ipairs(frames) do
            if frame:IsVisible() and frame:GetScript("OnUpdate") then
                session:script(frame, "OnUpdate", 1 / 24)
            end
        end
        near(2 * math.pi - math.pi / 108, angle(frames, apr.frame)) -- half of the step
    end)

    it("wait for Guidelime to make its frame, and know both of its styles", function()
        local ns, lime, session, _, frames = boot(Nav.guidelime)
        ns.Set("arrows.all.view", "above")
        ns.Set("arrows.guidelime.on", true)
        assert.equals(true, ns.Arrows.IsLive("guidelime"))
        assert.equals(0, #frames)
        lime.make()
        session:flush(1)
        lime.turn(0, 3)
        tick(session, frames)
        near(27.5 * math.pi / 54, angle(frames, lime.frame))
        lime.turn(0, 2, true) -- 16 of 64, to the right: this style counts the other way
        tick(session, frames)
        near(2 * math.pi - 16.5 * math.pi / 32, angle(frames, lime.frame))
        lime.texture:SetTexCoord(0, 1, 0, 1) -- its picture for "not active"
        tick(session, frames)
        assert.equals(false, ours(frames, lime.frame):IsShown())
        assert.equals(1, lime.texture:GetAlpha())
        assert.equals(nil, ns.arrowGuidelimeError)
    end)

    it("stay clear when theirs is painted again, and get it back when ours goes", function()
        local ns, apr, session, _, frames = boot(Nav.apr)
        ns.Set("arrows.apr.on", true)
        tick(session, frames)
        apr.texture:SetAlpha(1)
        apr.texture:SetVertexColor(1, 0, 0)
        assert.equals(0, apr.texture:GetAlpha())
        ns.Set("arrows.apr.on", false)
        assert.equals(1, apr.texture:GetAlpha())
        apr.paint()
        assert.equals(1, apr.texture:GetAlpha())
    end)

    it("leave Guidelime's arrow as dim as it painted it for a step without a place", function()
        local ns, lime, session, _, frames = boot(Nav.guidelime)
        lime.make()
        local paint = lime.texture.SetVertexColor
        function lime.texture.SetVertexColor(self, r, g, b, a) -- as in the game: a color sets the alpha too
            paint(self, r, g, b, a)
            self:SetAlpha(a or 1)
        end
        ns.Set("arrows.guidelime.on", true)
        lime.turn(0, 2, true)
        tick(session, frames)
        assert.equals(0, lime.texture:GetAlpha())
        lime.texture:SetVertexColor(1, 1, 1, 0.25)
        lime.texture:SetTexCoord(0, 1, 0, 1)
        tick(session, frames)
        assert.equals(0.25, lime.texture:GetAlpha())
        ns.Set("arrows.guidelime.on", false)
        assert.equals(0.25, lime.texture:GetAlpha())
    end)

    it("grow with their own size setting", function()
        local ns, apr, session, _, frames = boot(Nav.apr)
        ns.Set("arrows.apr.on", true)
        tick(session, frames)
        local before = ours(frames, apr.frame):GetHeight()
        apr.frame:SetSize(112, 84)
        tick(session, frames)
        near(before * 2, ours(frames, apr.frame):GetHeight())
    end)

    it("are left alone when their picture is not one we know", function()
        local ns, apr, session, _, frames = boot(Nav.apr)
        ns.Set("arrows.apr.on", true)
        apr.texture:SetTexCoord(0, 0.3, 0, 0.3)
        tick(session, frames)
        assert.equals(false, ours(frames, apr.frame):IsShown())
        assert.equals(1, apr.texture:GetAlpha())
    end)
end)

describe("Arrows.lua, an AddOn that loads later", function()
    it("says it is not loaded, and draws as soon as it is", function()
        for id, words in pairs({ polestar = "Polestar is not loaded.", restedxp = "RestedXP is not loaded." }) do
            local ns, _, session, dui, frames = boot()
            assert.equals(words, why(ns, id))
            ns.Set("arrows." .. id .. ".on", true)
            assert.equals(false, ns.Arrows.IsLive(id))
            assert.equals(1, #frames) -- what listens
            assert.equals(0, tick(session, frames))
            session:fire("ADDON_LOADED", "Another")
            assert.equals(0, #session.world.timers)
            local theirs = Nav[id](session)
            local refreshes = dui.fake.refreshes
            session:fire("ADDON_LOADED", id == "polestar" and "Polestar" or "RXPGuides")
            assert.equals(false, ns.Arrows.IsLive(id)) -- not before that AddOn has started
            session:flush()
            assert.equals(true, ns.Arrows.IsLive(id))
            assert.equals(true, ours(frames, theirs.frame):IsVisible())
            assert.equals(refreshes + 1, dui.fake.refreshes) -- the page, if it is open
            for _, event in ipairs({ "ADDON_LOADED", "PLAYER_ENTERING_WORLD" }) do
                assert.equals(nil, next(session.world.events[event] or {}), event)
            end
        end
    end)

    it("stops listening when the switch goes off", function()
        local ns, _, session = boot()
        ns.Set("arrows.polestar.on", true)
        assert.truthy(next(session.world.events.ADDON_LOADED))
        ns.Set("arrows.polestar.on", false)
        assert.equals(nil, next(session.world.events.ADDON_LOADED))
        Nav.polestar(session)
        session:fire("ADDON_LOADED", "Polestar")
        session:flush()
        assert.equals(false, ns.Arrows.IsLive("polestar"))
    end)
end)
