-- ArrowLayout.lua, and what NavArrows.lua gives it: the Ring and the Pill around the arrows that show the way. The
-- guide AddOns are fakes of our own (tests/stubs/navarrows.lua), so this does not prove how the real ones behave.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Nav = dofile("tests/stubs/navarrows.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$", "Page%.lua$" } }

-- facing: what GetPlayerFacing answers, in a table, so that a spec can change it.
local function boot(make, prepare)
    local session = Harness.new(CORE)
    local dui = Daylight.install(session)
    local at = { session = session, dui = dui, facing = 0.5, plates = {}, textures = {} }
    session.env.GetPlayerFacing = function()
        return at.facing
    end
    at.theirs = make(session, dui)
    local frames, create = {}, session.env.CreateFrame
    session.env.CreateFrame = function(...)
        local frame = create(...)
        frames[#frames + 1] = frame
        local texture = frame.CreateTexture
        function frame.CreateTexture(...)
            at.textures[#at.textures + 1] = (texture(...))
            return at.textures[#at.textures]
        end
        return frame
    end
    local ns = session:load("Lustre")
    at.ns = ns
    local attach = ns.ArrowLayout.Attach
    function ns.ArrowLayout.Attach(...)
        local plate = attach(...)
        at.plates[#at.plates + 1] = plate
        local set = plate.SetWords
        function plate.SetWords(d, t, n, floor)
            at.said = { d, t, n, floor }
            return set(d, t, n, floor)
        end
        return plate
    end
    dui.fake.login()
    if prepare then
        prepare(at)
    end
    function at.tick(seconds)
        for _, frame in ipairs(frames) do
            if frame:IsVisible() and frame:GetScript("OnUpdate") then
                session:script(frame, "OnUpdate", seconds or 0.2)
            end
        end
    end
    return at
end

local function wear(at, id, layout)
    at.ns.Set("arrows.all.layout", layout)
    at.ns.Set("arrows." .. id .. ".on", true)
    at.tick()
end

local function quest(session, dui)
    local it = Nav.quest(session, dui)
    it.show()
    return it
end

local function lime(session)
    local it = Nav.guidelime(session)
    it.make()
    return it
end

-- texts(theirs) = what of theirs must be out of sight; says = distance, time, name
local CASES = {
    {
        id = "quest",
        make = quest,
        texts = function(it)
            return { it.frame.dist }
        end,
        says = { "142 yd", nil, nil },
    },
    {
        id = "polestar",
        make = Nav.polestar,
        texts = function(it)
            return { it.arrow.distText, it.arrow.etaText, it.arrow.labelText, it.arrow.backing }
        end,
        says = { "142 yd", "1:05", "Marshal Dughan" },
    },
    {
        id = "restedxp",
        make = Nav.restedxp,
        texts = function(it)
            return { it.frame.text }
        end,
        says = { "142 yd", nil, "Marshal Dughan" },
    },
    {
        id = "zygor",
        make = Nav.zygor,
        ready = function(it)
            it.travel(1)
        end,
        texts = function(it)
            return { it.frame.title, it.frame.desc }
        end,
        says = { "142 yd", "1:05", "Marshal Dughan" },
    },
    {
        id = "guidelime",
        make = lime,
        texts = function(it)
            return { it.frame.text, it.frame.eta }
        end,
        says = { "142 yards", "1:05", nil },
    },
    {
        id = "apr",
        make = Nav.apr,
        texts = function(it)
            return { it.frame.distance, it.frame.actionTextFrame }
        end,
        says = { "142 yards", nil, "Speak to Marshal Dughan" },
    },
}

describe("the Ring and the Pill", function()
    for _, case in ipairs(CASES) do
        for _, layout in ipairs({ "ring", "pill" }) do
            it(layout .. " on " .. case.id .. ": says what theirs says, hides theirs, and gives it back", function()
                local at = boot(case.make)
                local before = {}
                for i, text in ipairs(case.texts(at.theirs)) do
                    before[i] = text:GetAlpha()
                end
                wear(at, case.id, layout)
                if case.ready then
                    case.ready(at.theirs)
                    at.tick()
                end
                assert.equals(1, #at.plates)
                assert.truthy(at.plates[1].frame:IsShown())
                for i = 1, 3 do
                    assert.equals(case.says[i], at.said[i])
                end
                for _, text in ipairs(case.texts(at.theirs)) do
                    assert.equals(0, text:GetAlpha())
                end
                at.ns.Set("arrows." .. case.id .. ".on", false)
                assert.falsy(at.plates[1].frame:IsShown())
                for i, text in ipairs(case.texts(at.theirs)) do
                    assert.equals(before[i], text:GetAlpha())
                end
                assert.is_nil(at.ns["arrow" .. case.id:sub(1, 1):upper() .. case.id:sub(2) .. "Error"])
            end)
        end
    end

    it("makes nothing while the layout is Arrow, and comes and goes with the choice", function()
        local at = boot(Nav.polestar)
        wear(at, "polestar", "arrow")
        assert.equals(0, #at.plates)
        assert.equals(1, at.theirs.arrow.distText:GetAlpha())
        at.ns.Set("arrows.all.layout", "ring")
        at.tick()
        assert.equals(1, #at.plates)
        assert.equals(0, at.theirs.arrow.distText:GetAlpha())
        at.ns.Set("arrows.all.layout", "arrow")
        at.tick()
        assert.falsy(at.plates[1].frame:IsShown())
        assert.equals(1, at.theirs.arrow.distText:GetAlpha())
        assert.equals(0, at.theirs.dial:GetAlpha()) -- the arrow is still ours
    end)

    it("steps aside with the arrow when theirs shows something else", function()
        local at = boot(Nav.polestar)
        wear(at, "polestar", "ring")
        at.theirs.mode = "arrived"
        at.tick()
        assert.falsy(at.plates[1].frame:IsShown())
        assert.equals(1, at.theirs.arrow.labelText:GetAlpha())
        at.theirs.mode = "travel"
        at.tick()
        assert.truthy(at.plates[1].frame:IsShown())
        assert.equals(0, at.theirs.arrow.labelText:GetAlpha())
    end)

    it("leaves out a line the player switched off there, and follows a new one", function()
        local at = boot(Nav.polestar)
        wear(at, "polestar", "pill")
        at.theirs.arrow.etaText:Hide()
        at.theirs.arrow.distText:SetText("99 yd")
        at.theirs.arrow.timerText:SetText("3:20 left")
        at.session.env.Polestar.Nav.FloorHint = function()
            return "up"
        end
        at.tick()
        assert.equals("99 yd", at.said[1])
        assert.is_nil(at.said[2])
        assert.equals("3:20 left\nMarshal Dughan", at.said[3])
        assert.equals("up", at.said[4])
    end)

    it("offers only the Ring, with their words in place, when their text is not as we know it", function()
        local at = boot(function(session)
            local star = Nav.polestar(session)
            star.arrow.labelText = nil
            return star
        end)
        local laid, pill = at.ns.Arrows.Layouts("polestar")
        assert.equals(true, laid)
        assert.equals(false, pill)
        wear(at, "polestar", "pill")
        assert.equals("ring", at.ns.Arrows.Look("polestar").layout)
        assert.truthy(at.plates[1].frame:IsShown())
        assert.is_nil(at.said)
        assert.equals(1, at.theirs.arrow.distText:GetAlpha())
        -- It ends where their arrow ends, so that it does not cover their words.
        local _, high = at.plates[1].Size()
        local _, _, _, _, up = at.plates[1].frame:GetPoint(1)
        assert.truthy(math.abs(up - high / 2 + 25) < 0.01)
    end)

    it("does not read or compare a secret text", function()
        local at = boot(Nav.polestar)
        at.theirs.arrow.distText.GetText = function()
            return Harness.secret("142 yd")
        end
        wear(at, "polestar", "ring")
        assert.is_nil(at.said[1])
        assert.equals("1:05", at.said[2])
        assert.is_nil(at.ns.arrowPolestarError)
    end)

    it("keeps the name of a gathering node out of sight however DaylightUI fades it, and says it itself", function()
        local at = boot(quest)
        wear(at, "quest", "ring")
        local what = at.theirs.frame.what
        what:SetText("Peacebloom")
        what:SetAlpha(1)
        assert.falsy(what:IsShown())
        at.tick()
        assert.equals("Peacebloom", at.said[3])
        what:SetAlpha(0)
        at.tick()
        assert.is_nil(at.said[3])
        what:SetAlpha(0.8)
        for _, gone in ipairs({ "arrow", "off" }) do
            at.ns.Set("arrows.all.layout", "ring")
            at.tick()
            assert.falsy(what:IsShown())
            if gone == "arrow" then
                at.ns.Set("arrows.all.layout", "arrow")
            else
                at.ns.Set("arrows.quest.on", false)
            end
            assert.truthy(what:IsShown())
            assert.equals(0.8, what:GetAlpha())
        end
    end)

    it("gives Polestar's floor sign and plate back after its hourglass", function()
        local at = boot(Nav.polestar)
        local arrow = at.theirs.arrow
        arrow.backing:SetAlpha(0.4)
        wear(at, "polestar", "ring")
        assert.equals(0, arrow.backing:GetAlpha())
        at.theirs.busy(true)
        at.tick()
        assert.equals(0, arrow.labelText:GetAlpha()) -- Polestar's own doing
        assert.equals(1, arrow.floorIcon:GetAlpha())
        assert.equals(0.4, arrow.backing:GetAlpha())
        at.theirs.busy(false)
        at.tick()
        assert.equals(0, arrow.floorIcon:GetAlpha())
        at.ns.Set("arrows.polestar.on", false)
        assert.equals(1, arrow.floorIcon:GetAlpha())
        assert.equals(0.4, arrow.backing:GetAlpha())
        assert.equals(1, arrow.labelText:GetAlpha())
    end)

    it("can be asked about Zygor before Zygor has its pointer", function()
        local at = boot(Nav.zygor)
        at.session.env.ZygorGuidesViewer.Pointer = nil
        local wrong = 0
        local try = at.ns.Try
        function at.ns.Try(...)
            local ran, a, b = try(...)
            wrong = wrong + (ran and 0 or 1)
            return ran, a, b
        end
        at.ns.Arrows.Layouts("zygor")
        assert.equals(0, wrong)
    end)

    it("puts Guidelime's advice and Zygor's second line under the name", function()
        local at = boot(lime)
        at.theirs.frame.text:SetText("Follow current step")
        wear(at, "guidelime", "ring")
        assert.is_nil(at.said[1])
        assert.equals("Follow current step", at.said[3])
        at = boot(Nav.zygor)
        wear(at, "zygor", "pill")
        at.theirs.travel(1)
        at.theirs.frame.desc:SetText("|cff00ff0054 yd|r|nWaiting for the boat")
        at.tick()
        assert.equals("54 yd", at.said[1])
        assert.is_nil(at.said[2])
        assert.equals("Marshal Dughan\nWaiting for the boat", at.said[3])
    end)

    it("shows the mark for north only while the game gives a facing", function()
        local at = boot(Nav.polestar)
        wear(at, "polestar", "ring")
        local north
        for _, texture in ipairs(at.textures) do
            if texture:GetTexture() == at.ns.Texture("arrow-layout/north", "png") then
                north = texture
            end
        end
        for _, case in ipairs({ { 1, true }, { nil, false }, { 2, true }, { Harness.secret(1), false } }) do
            at.facing = case[1]
            at.tick()
            assert.equals(case[2], north:IsShown())
        end
        at.facing = 2
        at.tick()
        assert.equals(-2, north:GetRotation())
        assert.is_nil(at.ns.arrowPolestarError)
    end)

    it("sees the arrow from above in the Pill, and has no layout for the arrows on the maps", function()
        local at = boot(Nav.polestar)
        at.ns.Set("arrows.all.layout", "pill")
        assert.equals("above", at.ns.Arrows.Look("polestar").view)
        assert.equals("arrow", at.ns.Arrows.Look("minimap").layout)
        assert.equals(false, (at.ns.Arrows.Layouts("minimap")))
        at.ns.Set("arrows.all.layout", "ring")
        assert.equals("tilted", at.ns.Arrows.Look("polestar").view)
    end)
end)
