-- The Info Bar's tooltip (docs/plan/info-bar.md): the game's own GameTooltip, filled in one form for every item. An
-- item's tip(tip, get) gets the builder:
--
--   tip:Title(name, value)        the first line
--   tip:Head(text)                a heading; left out when nothing follows it
--   tip:Row({ icon, left, right, color, rightColor, dim })
--   tip:Bar(value, max, text, color)
--   tip:Text(text, color)         a sentence, wrapped
--   tip:List(rows, max)           rows, 12 unless max says otherwise, then "and 5 more"
--   tip:More(n)
--   tip:Source(name)              "Prices from ...": who a helped number comes from (ADR-0140)
--   tip:Hint(name, adds)          "Glowey's Recipes shows more here: ...", unless the player turned hints off
--   tip:Rule()                    a thin line across, before what follows it
--   tip:Click(words, rests)       "Click: open your bags"; they all stand at the bottom. rests = true for what the game
--                                 lets us do only out of a fight: in one the line ends with "(after combat)"
--   tip:Buttons({ one, two })     real buttons at the very bottom, one or two: { text, secure = attributes for a secure
--                                 button, as an item's, instead = words for tip:Click while no button can be pressed }.
--                                 The tooltip then stays while the pointer goes to it. None in a fight
--
-- A color is a word of API.Colors() ("GOOD", "WARN", "BAD", "LABEL" and so on) or { r, g, b }. An icon is a name in
-- Icons.lua, a file or its number, or { atlas = "..." }. A value may be secret: it is shown alone, never joined.
--
-- The buttons lie on a panel of ours, a child of the tooltip. It takes the mouse, so what stands in the world behind
-- the tooltip does not take it over on the way there. The panel holds nothing secure: over the button under the
-- pointer lies DaylightUI's caster, placed by coordinates and only out of a fight. Its click goes to the game's own
-- button, so no code of ours is in the window that opens.
local _, ns = ...
if not ns.me then
    return
end

local IB, API = ns.InfoBar, ns.API
local Tip = {}
IB.Tip = Tip

local WHITE = "Interface\\Buttons\\WHITE8X8"
local ICON, LIST, AWAY = 14, 12, 4 -- an icon's size, the longest list, the space to the bar
local BAR_HEIGHT, LEAST_WIDTH = 9, 190
local BUTTON_HEIGHT, BUTTONS_WIDTH, BETWEEN = 24, 230, 6
local PAD = 10 -- the game's own room between a tooltip's edge and its text
local LOOK, MISSES = 0.1, 3 -- seconds between two looks where the pointer is, and how many may find it elsewhere

-- ---------------------------------------------------------------------------------------------
-- Icons, for the tooltip and the bar
-- ---------------------------------------------------------------------------------------------

-- The game's square icons have a dark rim, cut off here.
local CROPPED = { 0.08, 0.92, 0.08, 0.92 }

--- What to draw for an icon: { file or atlas, coords = { l, r, t, b }, color = { r, g, b } }, or nil when there is
--- none. icon = a name in Icons.lua, a file, its number, or such a table. style = "solid" or "color". size = how
--- large it will be, or nil.
function IB.IconArt(icon, style, size)
    if type(icon) == "string" and not string.find(icon, "[\\/]") then
        if type(IB.Icon) ~= "function" then
            return nil
        end
        local ok, art = ns.Try(IB.Icon, icon, style or "color", size)
        icon = ok and art or nil
    end
    if type(icon) == "number" then
        return { file = icon, coords = CROPPED }
    elseif type(icon) == "string" then
        return { file = icon }
    elseif type(icon) == "table" and (icon.file or icon.atlas) then
        return icon
    end
end

--- Puts an icon on a texture.
function IB.PaintIcon(texture, art, color)
    if art.atlas then
        texture:SetAtlas(art.atlas)
    else
        texture:SetTexture(art.file)
        local c = art.coords
        texture:SetTexCoord(c and c[1] or 0, c and c[2] or 1, c and c[3] or 0, c and c[4] or 1)
    end
    color = color or art.color
    texture:SetVertexColor(color and color[1] or 1, color and color[2] or 1, color and color[3] or 1)
end

-- The icon as part of a text.
local function markup(icon)
    local art = IB.IconArt(icon, "color", ICON)
    if not art then
        return ""
    elseif art.atlas then
        return string.format("|A:%s:%d:%d|a ", art.atlas, ICON, ICON)
    end
    local c, color = art.coords or { 0, 1, 0, 1 }, art.color or { 1, 1, 1 }
    return string.format(
        "|T%s:%d:%d:0:0:64:64:%d:%d:%d:%d:%d:%d:%d|t ",
        tostring(art.file),
        ICON,
        ICON,
        c[1] * 64,
        c[2] * 64,
        c[3] * 64,
        c[4] * 64,
        color[1] * 255,
        color[2] * 255,
        color[3] * 255
    )
end

-- ---------------------------------------------------------------------------------------------
-- Progress bars and lines: our own, laid on an empty line. The game's helper for them keeps a pool on GameTooltip
-- itself, which our call would taint.
-- ---------------------------------------------------------------------------------------------

local bars, used = {}, 0
local rules, ruled = {}, 0
local watched = false
local filling = false -- we are at it ourselves: what is emptied now is full again in a moment
local dropPanel -- below

local function dropBars()
    for i = 1, used do
        bars[i]:Hide()
    end
    for i = 1, ruled do
        rules[i]:Hide()
    end
    used, ruled = 0, 0
    if not filling then
        dropPanel()
    end
end

-- The tooltip belongs to everyone: our bars must go as soon as it is emptied or hidden.
local function watch()
    if not watched then
        watched = true
        GameTooltip:HookScript("OnTooltipCleared", dropBars)
        GameTooltip:HookScript("OnHide", dropBars)
    end
end

local function newBar()
    local bar = CreateFrame("StatusBar", nil, GameTooltip)
    bar:SetHeight(BAR_HEIGHT)
    bar:SetStatusBarTexture(WHITE)
    local back = bar:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(bar)
    back:SetColorTexture(0, 0, 0, 0.5)
    bar.text = API.Text(bar, "tiny", "CENTER")
    bar.text:SetPoint("CENTER", bar, "CENTER", 0, 0)
    return bar
end

local function newRule()
    local rule = CreateFrame("Frame", nil, GameTooltip)
    rule:SetHeight(BAR_HEIGHT)
    local line = API.Rule(rule)
    line:SetHeight(1)
    line:SetPoint("LEFT", rule, "LEFT", 0, 0)
    line:SetPoint("RIGHT", rule, "RIGHT", 0, 0)
    return rule
end

-- Lays a frame of ours across the tooltip, on its last line.
local function across(frame)
    local line = GameTooltip:GetLeftLine(GameTooltip:NumLines())
    if not line then
        return false
    end
    watch()
    frame:ClearAllPoints()
    frame:SetPoint("LEFT", line, "LEFT", 0, 0)
    frame:SetPoint("RIGHT", GameTooltip, "RIGHT", -PAD, 0)
    frame:Show()
    return true
end

-- ---------------------------------------------------------------------------------------------
-- The buttons
-- ---------------------------------------------------------------------------------------------

local panel -- { frame, host, live, [1], [2] }; made for the first tooltip with buttons
local caster -- DaylightUI's secure button; false when it has none for us
local hot -- the button it lies over

local function makeCaster()
    if caster == nil then
        caster = type(API.Caster) == "function"
                and API.Caster({
                    name = "LustreInfoBarTipButton",
                    above = function()
                        return GameTooltip
                    end,
                    -- It takes the mouse from ours, so ours is told what it would have seen.
                    enter = function(button)
                        if button.over then
                            button:over()
                        end
                    end,
                    leave = function(button)
                        hot = nil
                        if button.out then
                            button:out()
                        end
                    end,
                    post = function(_, mouseButton)
                        if mouseButton == "LeftButton" then
                            C_Timer.After(0, function()
                                Tip.Hide() -- it would lie over the window that opens
                            end)
                        end
                    end,
                })
            or false
    end
    return caster
end

local function uncover()
    if hot then
        hot = nil
        caster.Hide()
    end
end

local function cover(button)
    if InCombatLockdown() or not button.secure or not makeCaster() then
        return
    elseif issecretvalue(button:GetLeft()) or issecretvalue(button:GetWidth()) then
        return -- the game does not tell where it is
    end
    local secure = caster.Over(button, button.secure)
    if secure then
        hot = button
        secure:SetFrameLevel(button:GetFrameLevel() + 10) -- the tooltip is on the highest strata already
    end
end

function dropPanel()
    if panel and panel.live then
        panel.live = false
        uncover()
        panel.frame:Hide()
    end
end

local function newButton()
    local button = API.Button(panel.host, "", BUTTON_HEIGHT)
    -- DaylightUI's look under the mouse
    button.over, button.out = button:GetScript("OnEnter"), button:GetScript("OnLeave")
    button:HookScript("OnEnter", function(self)
        ns.Try(cover, self)
    end)
    button:SetScript("OnClick", function()
        if InCombatLockdown() then -- else the click is the caster's
            ns.Say("That opens only after the fight.")
        end
    end)
    return button
end

local function newPanel()
    panel = {}
    panel.frame = CreateFrame("Frame", nil, GameTooltip)
    panel.frame:EnableMouse(true)
    panel.frame:SetPoint("TOPLEFT", GameTooltip, "TOPLEFT", -AWAY, AWAY) -- as far as the bar: no gap on the way
    panel.frame:SetPoint("BOTTOMRIGHT", GameTooltip, "BOTTOMRIGHT", AWAY, -AWAY)
    panel.host = CreateFrame("Frame", nil, panel.frame)
end

-- Two empty lines at the bottom make the room. list = what tip:Buttons was given.
local function layButtons(list)
    GameTooltip:AddLine(" ")
    local top = GameTooltip:GetLeftLine(GameTooltip:NumLines())
    GameTooltip:AddLine(" ")
    if not top then
        return
    elseif not panel then
        newPanel()
    end
    watch()
    local host = panel.host
    -- Above DaylightUI's own art on the tooltip, which goes up to ten levels over it.
    panel.frame:SetFrameLevel(GameTooltip:GetFrameLevel() + 12)
    host:ClearAllPoints()
    host:SetPoint("TOPLEFT", top, "TOPLEFT", 0, 0)
    host:SetPoint("BOTTOMRIGHT", GameTooltip, "BOTTOMRIGHT", -PAD, PAD)
    for i = 1, 2 do
        local one = list[i]
        if one and not panel[i] then
            panel[i] = newButton()
        end
        local button = panel[i]
        if button then
            button:SetShown(one ~= nil)
        end
        if one then
            button.secure = one.secure
            button.text:SetText(one.text)
            button:ClearAllPoints()
            button:SetPoint("LEFT", host, i == 1 and "LEFT" or "CENTER", i == 1 and 0 or BETWEEN / 2, 0)
            local last = i == #list
            button:SetPoint("RIGHT", host, last and "RIGHT" or "CENTER", last and 0 or -BETWEEN / 2, 0)
        end
    end
    panel.live = true
    panel.frame:Show()
    GameTooltip:SetMinimumWidth(BUTTONS_WIDTH)
end

-- ---------------------------------------------------------------------------------------------
-- The builder
-- ---------------------------------------------------------------------------------------------

local builder = {}
local colors, head, clicks, lines = {}, nil, {}, 0
local rule, buttons, hidden = false, nil, false -- a line waits; what tip:Buttons got; a secret value is shown

local function ink(color, default)
    local c = type(color) == "table" and color or colors[color] or colors[default] or { 1, 1, 1 }
    return c[1], c[2], c[3]
end

local function dimmed(on, r, g, b)
    if on then
        return ink("OFF")
    end
    return r, g, b
end

-- Whether there is a value at all. A secret may not even be compared with nil.
local function given(value)
    if issecretvalue(value) then
        hidden = true -- the tooltip cannot be measured then
        return true
    end
    return value ~= nil
end

local function gap()
    if lines > 0 then
        GameTooltip:AddLine(" ")
    end
end

-- A heading waits for its first line, so an empty part leaves nothing behind. So does a line across.
local function begin()
    local drawn = rule and lines > 0
    rule = false
    if drawn then
        GameTooltip:AddLine(" ")
        rules[ruled + 1] = rules[ruled + 1] or newRule()
        if across(rules[ruled + 1]) then
            ruled = ruled + 1
        end
    end
    if head then
        local words = head
        head = nil
        if not drawn then
            gap()
        end
        GameTooltip:AddLine(words, ink("TITLE"))
    end
    lines = lines + 1
end

function builder.Title(_, name, value)
    begin()
    if not given(value) then
        GameTooltip:AddLine(name, ink("TITLE"))
    else
        local r, g, b = ink("TITLE")
        GameTooltip:AddDoubleLine(name, value, r, g, b, ink("VALUE"))
    end
end

function builder.Head(_, text)
    head = text
end

function builder.Rule()
    rule = true
end

function builder.Row(_, row)
    begin()
    local left = row.left
    if not given(left) then
        left = ""
    end
    if row.icon and not issecretvalue(left) then
        left = markup(row.icon) .. left
    end
    local r, g, b = dimmed(row.dim, ink(row.color, "TEXT"))
    if not given(row.right) then
        GameTooltip:AddLine(left, r, g, b)
        return
    end
    local right = row.right
    if not issecretvalue(right) then
        right = tostring(right)
    end
    GameTooltip:AddDoubleLine(left, right, r, g, b, dimmed(row.dim, ink(row.rightColor, "VALUE")))
end

function builder.Bar(_, value, max, text, color)
    local secret = issecretvalue(value) or issecretvalue(max)
    if not secret and not (type(value) == "number" and type(max) == "number" and max > 0) then
        return
    end
    begin()
    GameTooltip:AddLine(" ")
    bars[used + 1] = bars[used + 1] or newBar()
    local bar = bars[used + 1]
    if not across(bar) then
        return
    end
    used = used + 1
    bar:SetMinMaxValues(0, max)
    bar:SetValue(value)
    if color then
        bar:SetStatusBarColor(ink(color))
    else
        bar:SetStatusBarColor(API.Accent())
    end
    bar.text:SetText(given(text) and text or "")
    GameTooltip:SetMinimumWidth(LEAST_WIDTH)
end

function builder.Text(_, text, color)
    begin()
    local r, g, b = ink(color, "LABEL")
    GameTooltip:AddLine(text, r, g, b, true)
end

function builder:More(n)
    if n > 0 then
        self:Text(string.format("and %d more", n), "OFF")
    end
end

function builder:List(rows, max)
    max = max or LIST
    for i = 1, math.min(max, #rows) do
        self:Row(rows[i])
    end
    self:More(#rows - max)
end

function builder:Source(name)
    self:Text("From " .. name .. ".", "OFF")
end

function builder:Hint(name, adds)
    if name and IB.Get("hints") ~= false then
        self:Text(name .. " shows more here" .. (adds and ": " .. adds or "") .. ".", "OFF")
    end
end

function builder.Click(_, words, rests)
    clicks[#clicks + 1] = rests and InCombatLockdown() and words .. " (after combat)" or words
end

function builder.Buttons(_, list)
    buttons = list[1] and list or nil
end

-- ---------------------------------------------------------------------------------------------
-- Showing it
-- ---------------------------------------------------------------------------------------------

local shown -- { frame, item, upright } while ours is up
local looker, misses -- the timer that looks where the pointer went, once it left the item

local function stopLooking()
    if looker then
        looker:Cancel()
        looker = nil
    end
end

-- On the side of the bar where there is room: above or below, beside an upright bar.
local function place(frame, upright)
    local x, y = frame:GetCenter()
    if not x then
        GameTooltip:SetPoint("BOTTOM", frame, "TOP", 0, AWAY)
        return
    end
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if upright then
        if x * scale > UIParent:GetWidth() / 2 then
            GameTooltip:SetPoint("RIGHT", frame, "LEFT", -AWAY, 0)
        else
            GameTooltip:SetPoint("LEFT", frame, "RIGHT", AWAY, 0)
        end
    elseif y * scale > UIParent:GetHeight() / 2 then
        GameTooltip:SetPoint("TOP", frame, "BOTTOM", 0, -AWAY)
    else
        GameTooltip:SetPoint("BOTTOM", frame, "TOP", 0, AWAY)
    end
end

local function fill(item, get)
    item.tip(builder, get)
    local pressed = buttons and not hidden and not InCombatLockdown()
    if buttons and not pressed and not InCombatLockdown() then
        for _, one in ipairs(buttons) do
            clicks[#clicks + 1] = one.instead
        end
    end
    head, rule = nil, false
    if clicks[1] or pressed then
        gap()
    end
    for _, words in ipairs(clicks) do
        GameTooltip:AddLine(words, ink("LABEL"))
    end
    if pressed then
        layButtons(buttons)
    else
        dropPanel()
    end
end

-- Whether the pointer is on a region. In some places the game does not tell: then it is not.
local function isOn(region)
    local on = region:IsMouseOver()
    return not issecretvalue(on) and on == true
end

local function look()
    if not shown or not GameTooltip:IsOwned(shown.frame) then
        stopLooking() -- another AddOn or the game took it over
    elseif isOn(shown.frame) or panel and panel.live and isOn(panel.frame) then
        misses = 0
    else
        misses = misses + 1
        if misses >= MISSES then
            Tip.Hide()
        end
    end
end

--- Shows an item's tooltip at a frame. Without item.tip there is none.
function Tip.Show(frame, item, get, upright)
    if type(item.tip) ~= "function" then
        return
    end
    stopLooking()
    colors, head, clicks, lines = API.Colors(), nil, {}, 0
    rule, buttons, hidden = false, nil, false
    filling = true
    GameTooltip:SetOwner(frame, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    place(frame, upright)
    dropBars()
    local ok = ns.Try(fill, item, get)
    filling = false
    if ok and (lines > 0 or clicks[1]) then
        shown = { frame = frame, item = item, get = get, upright = upright }
        GameTooltip:Show()
        if hot and hot:IsShown() then
            ns.Try(cover, hot) -- the button may have moved
        end
    else
        shown = nil
        GameTooltip:Hide() -- never half a tooltip
        dropPanel()
    end
end

--- Hides it, when it is ours and at that frame (any frame of ours without one).
function Tip.Hide(frame)
    if shown and (frame == nil or shown.frame == frame) then
        stopLooking()
        local owner = shown.frame
        shown = nil
        if GameTooltip:IsOwned(owner) then
            GameTooltip:Hide()
        end
        dropPanel()
    end
end

--- The pointer left the frame. A tooltip with buttons stays for a moment, and as long as the pointer is on it.
function Tip.Leave(frame)
    if not (shown and shown.frame == frame) then
        return
    elseif not (panel and panel.live) then
        Tip.Hide(frame)
    elseif not looker then
        misses = 0
        looker = C_Timer.NewTicker(LOOK, look)
    end
end

--- Whether the tooltip of this item is up.
function Tip.IsUp(id)
    return shown ~= nil and shown.item.id == id and GameTooltip:IsOwned(shown.frame)
end

--- Fills it again after its item changed. An item with still = true keeps what it showed first.
function Tip.Again(id)
    if not shown or shown.item.id ~= id or shown.item.still then
        return
    elseif GameTooltip:IsOwned(shown.frame) then
        local left = looker ~= nil
        Tip.Show(shown.frame, shown.item, shown.get, shown.upright)
        if left and shown then -- the pointer is on the tooltip, or on its way
            misses = 0
            looker = C_Timer.NewTicker(LOOK, look)
        end
    else
        shown = nil -- another AddOn or the game took it over
    end
end
