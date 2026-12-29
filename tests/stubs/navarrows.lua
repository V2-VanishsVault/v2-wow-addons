-- Small fakes of the three arrows that show the way, for the specs of Lustre's NavArrows.lua. Our own code, written
-- from what we call on them (ADR-0113 lists it); nothing is copied. RestedXP's is written from research 31 alone.
--   local Nav = dofile("tests/stubs/navarrows.lua")
--   local quest = Nav.quest(session, dui)      -- before login. quest.show() = the player switches the arrow on;
--                                                 quest.module = the Quests module's Arrow table
--   local star = Nav.polestar(session)         -- sets the global Polestar. star.mode, star.angle, star.busy(on)
--   local rxp = Nav.restedxp(session)          -- sets RXPG_ARROW. rxp.texture, rxp.frame
--   local zygor = Nav.zygor(session)           -- sets ZygorGuidesViewer. zygor.travel(angle), zygor.special(),
--                                                 zygor.skin() = another arrow skin
--   local lime = Nav.guidelime(session)        -- lime.make() sets GuidelimeArrow, as at its first use
--   local apr = Nav.apr(session)               -- sets APR_Arrow. Both: turn(column, row), the picture shown
local Nav = {}

local function frameOf(session, name)
    local frame = session.env.CreateFrame("Frame", nil, session.env.UIParent)
    session.env[name] = frame
    return frame
end

function Nav.quest(session, dui)
    local quest = { module = {}, glowAlpha = 0.35 }
    dui.fake.addScope("Quests", { nav = { arrow = false } })
    local module = dui.fake.modules.Quests
    module.ns = { Arrow = quest.module }
    local function paint()
        local f = quest.frame
        if f then
            f.arrow:SetVertexColor(1, 0.5, 0, 1)
            f.arrow:SetAlpha(1) -- in the game a color sets the alpha too
            f.glow:SetAlpha(quest.glowAlpha)
        end
    end
    function quest.module.Refresh()
        if not module.db.nav.arrow then
            if quest.frame then
                quest.frame:Hide()
            end
            return
        end
        if not quest.frame then
            local f = frameOf(session, "DaylightUIQuestArrow")
            f.arrow = f:CreateTexture()
            f.glow = f:CreateTexture()
            f.arrow:SetRotation(0.6)
            quest.frame = f
        end
        quest.frame:Show()
        paint()
    end
    function quest.module.OnStyleChanged()
        paint()
    end
    function quest.show(on)
        module.db.nav.arrow = on ~= false
        quest.module.Refresh()
    end
    return quest
end

function Nav.polestar(session)
    local star = { mode = "travel", angle = 1 }
    local frame = frameOf(session, "PolestarNavArrow")
    local dial = session.env.CreateFrame("Frame", nil, frame)
    local glass = false
    star.frame, star.dial = frame, dial
    star.arrow = {
        frame = frame,
        dial = dial,
        GetMode = function()
            return frame:IsShown() and star.mode or nil
        end,
        GetAngle = function()
            return star.angle
        end,
        IsBusy = function()
            return glass
        end,
    }
    function star.busy(on)
        glass = on
        dial:SetAlpha(on and 0 or 1)
    end
    star.settings = {}
    session.env.Polestar = {
        Nav = { arrow = star.arrow },
        Get = function(key)
            return star.settings[key]
        end,
    }
    session.world.loaded.Polestar = true
    return star
end

function Nav.restedxp(session)
    local frame = frameOf(session, "RXPG_ARROW")
    frame:SetSize(32, 32)
    frame.texture = frame:CreateTexture()
    frame.texture:SetRotation(2)
    session.world.loaded.RXPGuides = true
    return { frame = frame, texture = frame.texture }
end

function Nav.zygor(session)
    local zygor = { pointer = {} }
    local function make()
        local frame = session.env.CreateFrame("Frame", nil, session.env.UIParent)
        frame.arrow = session.env.CreateFrame("Frame", nil, frame)
        function frame.ShowTraveling(self)
            self.arrow:Show()
        end
        zygor.frame, zygor.pointer.ArrowFrame = frame, frame
    end
    function zygor.travel(angle)
        zygor.frame:ShowTraveling(0.05, angle, 100)
    end
    function zygor.special()
        zygor.frame.arrow:Hide()
    end
    function zygor.skin()
        zygor.frame:Hide()
        make()
    end
    make()
    session.env.ZygorGuidesViewer = { Pointer = zygor.pointer, db = { profile = { arrowshow = true } } }
    session.world.loaded.ZygorGuidesViewerForever = true
    return zygor
end

-- A picture out of a sheet of 9 columns, each 56 x 42 of 512; coarse: of 8 columns, each an eighth.
local function sheet(session, name, key)
    local it = {}
    function it.turn(column, row, coarse)
        local width, height = coarse and 1 / 8 or 56 / 512, coarse and 1 / 8 or 42 / 512
        it.texture:SetTexCoord(column * width, (column + 1) * width, row * height, (row + 1) * height)
    end
    function it.paint()
        it.texture:SetVertexColor(0.5, 1, 0.2, 1)
        it.texture:SetAlpha(1) -- in the game a color sets the alpha too
    end
    function it.make()
        it.frame = frameOf(session, name)
        it.frame:SetSize(56, 42)
        it.texture = it.frame:CreateTexture()
        it.frame[key] = it.texture
        function it.texture.GetTexCoord(self)
            local left, right, top, bottom = unpack(self._texCoord)
            return left, top, left, bottom, right, top, right, bottom
        end
        it.turn(0, 0)
    end
    return it
end

function Nav.guidelime(session)
    session.world.loaded.Guidelime = true
    return sheet(session, "GuidelimeArrow", "texture")
end

function Nav.apr(session)
    session.world.loaded.APR = true
    local apr = sheet(session, "APR_Arrow", "arrow")
    apr.make()
    return apr
end

return Nav
