-- Moving an item by hand (docs/plan/info-bar.md): right-click and drag always, left-click and drag unless the player
-- locked the places. A small copy follows the pointer and a mark shows where the item would go, on any bar and in empty
-- sections too. The item itself is not touched until it is let go. Escape and a fight cancel.
--
--   IB.Drag.Start(id, frame, button)   true when it began
--   IB.Drag.Stop()                     let go: moves the item when the pointer is over a bar
--   IB.Drag.Cancel()                   nothing moves
--   IB.Drag.Busy()                     while one is dragged, and until the click that may follow is over
local _, ns = ...
if not ns.me then
    return
end

local IB, API = ns.InfoBar, ns.API
local Drag = {}
IB.Drag = Drag

local REACH = 14 -- how far beside a bar still counts as on it: some are thin
local MARK = 2

local ghost, mark
local dragged -- { id, button, target } while an item is dragged
local settling = false

local function paintGhost(id)
    local item = IB.Item(id)
    local art = IB.IconArt(IB.IconOf(item), "color")
    ghost.icon:SetShown(art ~= nil)
    if art then
        IB.PaintIcon(ghost.icon, art)
    end
    ghost.text:SetText(item.name)
    ghost:SetSize(math.ceil(ghost.text:GetStringWidth()) + 40, 26)
end

-- The bar under the pointer, or else the nearest within reach, and how far along it. In the screen's pixels, because
-- each bar has a scale of its own.
local function barAt(x, y)
    local best, least, along
    for _, bar in ipairs(IB.Shown()) do
        local frame = bar.frame
        local k = frame:GetEffectiveScale()
        local left, bottom, width, height = frame:GetLeft(), frame:GetBottom(), frame:GetWidth(), frame:GetHeight()
        if left and bottom then
            left, bottom, width, height = left * k, bottom * k, width * k, height * k
            local beside = math.max(left - x, x - left - width, 0)
            local above = math.max(bottom - y, y - bottom - height, 0)
            local away, past = above, beside
            if bar.upright then
                away, past = beside, above
            end
            if past == 0 and away <= REACH * k and (not least or away < least) then
                best, least, along = bar, away, (bar.upright and bottom + height - y or x - left) / k
            end
        end
    end
    return best, along
end

local function showMark(bar, at)
    mark:ClearAllPoints()
    mark:SetParent(bar.frame) -- its scale
    mark:SetFrameStrata("TOOLTIP")
    if bar.upright then
        mark:SetSize(bar.frame:GetWidth(), MARK)
        mark:SetPoint("TOPLEFT", bar.frame, "TOPLEFT", 0, -(at - MARK / 2))
    else
        mark:SetSize(MARK, bar.frame:GetHeight())
        mark:SetPoint("TOPLEFT", bar.frame, "TOPLEFT", at - MARK / 2, 0)
    end
    mark:Show()
end

local function follow()
    if IsMouseButtonDown(dragged.button) == false then
        Drag.Stop() -- let go where no frame of ours heard it
        return
    end
    local x, y = GetCursorPosition()
    local k = UIParent:GetEffectiveScale()
    ghost:ClearAllPoints()
    ghost:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / k + 12, y / k + 8)
    dragged.target = nil
    local bar, at = barAt(x, y)
    if bar and bar.view.solved then
        local section, before, where = IB.Layout.Drop(bar.view.solved, at)
        if section then
            dragged.target = { bar = bar.id, section = section, before = before }
            showMark(bar, where)
            return
        end
    end
    mark:Hide()
end

-- Only Escape is ours; every other key goes on to the game, as Drag.Start set it.
local function onKey(self, key)
    if key == "ESCAPE" then
        self:SetPropagateKeyboardInput(false)
        Drag.Cancel()
    end
end

local function make()
    ghost = CreateFrame("Frame", nil, UIParent)
    ghost:Hide()
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetAlpha(0.9)
    API.Skin(ghost, {})
    ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
    ghost.icon:SetSize(16, 16)
    ghost.icon:SetPoint("LEFT", ghost, "LEFT", 7, 0)
    ghost.text = API.Text(ghost, "small")
    ghost.text:SetPoint("LEFT", ghost, "LEFT", 29, 0)
    ghost:SetScript("OnUpdate", IB.Guard(follow)) -- runs only while the ghost is shown
    ghost:SetScript("OnKeyDown", onKey)
    mark = CreateFrame("Frame", nil, UIParent)
    local line = mark:CreateTexture(nil, "OVERLAY")
    line:SetAllPoints(mark)
    line:SetColorTexture(1, 1, 1, 1)
    mark.line = line
    mark:Hide()
end

local function finish()
    dragged = nil
    ghost:EnableKeyboard(false)
    ghost:Hide()
    mark:Hide()
    -- The game may still send the click of the same mouse button. It is over in the next frame. Set first: the bars are
    -- laid out below, and must leave the secure button alone until then.
    settling = true
    IB.SetRoomy(false)
    C_Timer.After(0, function()
        settling = false
    end)
end

function Drag.Start(id, _, button)
    if dragged or InCombatLockdown() or not IB.Item(id) then
        return false
    elseif button ~= "RightButton" and IB.Get("locked") == true then
        return false
    end
    if not ghost then
        make()
    end
    IB.Tip.Hide()
    dragged = { id = id, button = button or "LeftButton" }
    paintGhost(id)
    mark.line:SetVertexColor(API.Accent())
    IB.SetRoomy(true)
    ghost:SetPropagateKeyboardInput(true)
    -- Under some of the game's restrictions that call does nothing. Then no Escape, rather than keys that go nowhere.
    ghost:EnableKeyboard(ghost:GetPropagateKeyboardInput() == true)
    ghost:Show()
    follow()
    return true
end

function Drag.Stop()
    if not dragged then
        return
    end
    local id, target = dragged.id, dragged.target
    finish()
    if target then
        IB.MoveBefore(id, target.bar, target.section, target.before)
    end
end

function Drag.Cancel()
    if dragged then
        finish()
    end
end

function Drag.Busy()
    return dragged ~= nil or settling
end
