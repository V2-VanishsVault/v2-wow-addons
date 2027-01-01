-- The row with the two tabs, Guide and Quests, on the edge of a guide's window, and the panel under the quest list for
-- a window that is too small for it. Both are frames of ours on that window, so they take its scale and opacity, and go
-- when the window goes. This file only draws and tells of clicks: Dock.lua decides what a tab does. In a fight the row
-- is dimmed and takes no clicks; its dots and the number of quests go on.
-- window is what the guide's adapter found: { frame, strata, level, panel }.
local _, ns = ...

if not ns.me then
    return
end

local Tabs = {}
ns.Tabs = Tabs

local API = ns.API

local HEIGHT, GAP, DOT = 26, 3, 6
Tabs.ABOVE = 40 -- how many levels the list stands over the window
Tabs.ROOM = HEIGHT + GAP -- what the row takes of the screen, over or under the window

local row, panel -- made at the first use
local buttons = {}
local onClick

local WORDS = { guide = "Guide", quests = "Quests" }
local LOCKED = "Locked during a fight"
local DIM = 0.45 -- how bright a locked tab is

local function tip(button)
    if row.locked then
        GameTooltip:SetOwner(button, "ANCHOR_TOP")
        GameTooltip:SetText(LOCKED, unpack(API.Colors().OFF))
        GameTooltip:Show()
    end
end

local function hideTip(button)
    if GameTooltip:IsOwned(button) then
        GameTooltip:Hide()
    end
end

local function build(frame)
    row = CreateFrame("Frame", nil, frame)
    row:SetHeight(HEIGHT)
    row:SetClampedToScreen(true) -- a window as tall as the screen has no room for it on either side
    API.Skin(row, { window = true, noBorder = true })
    for i, tab in ipairs({ "guide", "quests" }) do
        local button = API.Tab(row, WORDS[tab])
        button:SetPoint("TOP" .. (i == 1 and "LEFT" or "RIGHT"), row, "TOP" .. (i == 1 and "LEFT" or "RIGHT"), 0, 0)
        button:SetHeight(HEIGHT)
        button:SetScript("OnClick", function()
            if onClick then
                onClick(tab)
            end
        end)
        button:SetMotionScriptsWhileDisabled(true) -- so that a locked tab can say why
        button:HookScript("OnEnter", tip)
        button:HookScript("OnLeave", hideTip)
        button.dot = row:CreateTexture(nil, "OVERLAY") -- the row's, so it stays bright on a dimmed tab
        button.dot:SetTexture("Interface\\Buttons\\WHITE8X8")
        button.dot:SetSize(DOT, DOT)
        button.dot:SetPoint("LEFT", button.text, "RIGHT", 5, 0)
        button.dot:Hide()
        buttons[tab] = button
    end
    row.note = API.Text(row, "body", "CENTER")
    row.note:Hide()
end

--- What a click calls: fn("guide" or "quests").
function Tabs.OnClick(fn)
    onClick = fn
end

-- Puts one of our frames on this window. A window in the back, or one with a panel, says how high our frames stand.
local function attach(ours, window, above)
    local frame = window.frame
    local own = window.strata ~= nil or window.level ~= nil or window.panel == true
    if ours:GetParent() ~= frame then
        ours:SetParent(frame)
        own = true -- the last window may have had wishes of its own
    end
    if own then
        ours:SetFrameStrata(window.strata or frame:GetFrameStrata())
        ours:SetFrameLevel((window.level or frame:GetFrameLevel()) + above)
    end
end

--- Places the row on the edge of the window. edges: { over = the frame it stands on, overGap = how far from it, under,
--- underGap }. under = which of the two sides.
function Tabs.Place(window, edges, under)
    local frame = window.frame
    if not row then
        build(frame)
    end
    attach(row, window, window.panel and Tabs.ABOVE or 1)
    row:ClearAllPoints()
    if under then
        row:SetPoint("TOPLEFT", edges.under, "BOTTOMLEFT", 0, -(GAP + edges.underGap))
    else
        row:SetPoint("BOTTOMLEFT", edges.over, "TOPLEFT", 0, GAP + edges.overGap)
    end
    local width = frame:GetWidth()
    row:SetWidth(width)
    buttons.guide:SetWidth(width / 2)
    buttons.quests:SetWidth(width / 2)
end

--- Lays our panel over the window from top down, and gives its frame. It takes no clicks.
function Tabs.Panel(window, top, height)
    local frame = window.frame
    if not panel then
        panel = CreateFrame("Frame", nil, frame)
        panel:EnableMouse(false)
        API.Skin(panel, { window = true })
    end
    attach(panel, window, Tabs.ABOVE / 2)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -top)
    panel:SetWidth(frame:GetWidth())
    panel:SetHeight(height)
    panel:Show()
    return panel
end

function Tabs.HidePanel()
    if panel then
        panel:Hide()
    end
end

--- Draws the state: { tab = the one shown, locked = in a fight, count = quests, dots = { tab = true when it has
--- something new }, empty = the list has nothing to show, top = how far under the top edge of the window the list
--- starts }.
function Tabs.Draw(window, state)
    row.locked = state.locked
    for tab, button in pairs(buttons) do
        local words = WORDS[tab]
        if tab == "quests" and state.count > 0 then
            words = words .. " (" .. state.count .. ")"
        end
        button.text:SetText(words)
        button.Pick(state.tab == tab)
        button:SetEnabled(not state.locked)
        button:SetAlpha(state.locked and DIM or 1)
        if not state.locked then
            hideTip(button)
        end
        button.dot:SetShown(state.dots[tab] == true)
        if state.dots[tab] then
            API.PaintAccent(button.dot, 1)
        end
    end
    row.note:SetShown(state.empty == true)
    if state.empty then
        row.note:SetText("No quests on your list here.")
        row.note:ClearAllPoints()
        row.note:SetPoint("TOP", window.frame, "TOP", 0, -state.top)
    end
    row:Show()
end

function Tabs.Hide()
    if row then
        row:Hide()
    end
    Tabs.HidePanel()
end

--- The row's frame, or nil before the first use.
function Tabs.Row()
    return row
end
