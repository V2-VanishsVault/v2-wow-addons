-- The V2 Color Palette beside the game's color picker. A click on a swatch goes through the picker's
-- own color wheel, so whoever opened the picker (DaylightUI or any AddOn) hears it as usual.
--
-- Read before changing:
--   * The picker cancels and closes on a mouse press outside its own family tree
--     (GLOBAL_MOUSE_DOWN), so the panel must stay a child of ColorPickerFrame, and the gap between
--     the two must belong to the panel.
--   * Nothing here may break the picker: its hooks run through Guard, which hides the panel instead.
--   * No fields are written on the picker. It is not protected, so combat needs no care.
local _, ns = ...
if not ns.me then
    return
end

-- Read through _G because it is the game's frame, which we only look up.
local picker = _G.ColorPickerFrame
if not picker then
    return
end

local API = ns.API
local floor = math.floor

local PAD, GAP = 12, 8
local CELL, SPACE, COLUMNS = 18, 3, 10
local PITCH = CELL + SPACE
local INNER = COLUMNS * PITCH - SPACE
local WIDTH = INNER + 2 * PAD
-- The steps offered as shades, dark to light, by their name in the palette. The other steps are too
-- dark or too light to be picked, but a color on one of them is still named and finds its family.
local SHOWN_STEPS = { "30", "40", "50", "60", "70" }
local FAMILY_STEP = "50" -- the step a family's own button shows
-- The shades fill the panel's width in one row.
local SHADE_WIDTH = (INNER - (#SHOWN_STEPS - 1) * SPACE) / #SHOWN_STEPS
local SHADE_HEIGHT = 24
local MAX_RECENT = 10
local SITE = "vanishsvault.com"

local panel -- the frame; made on the picker's first OnShow
local ready = false -- true once the whole panel was built
local broken = false -- building failed: stay away until the next reload
local side -- "RIGHT" or "LEFT" of the picker

local families, steps, recents = {}, {}, {} -- buttons
local shades = {} -- the step buttons plus white and black: what the current color can mark
local stepIndex = {} -- [step name] = its place in the palette's lists
local colorNames = {} -- [color number] = "Azure 65"
local colorFamily = {} -- [color number] = the first family that has it
local familyIndex = {} -- [family name] = its place in the palette
local family -- index of the family shown in detail
local current -- color number the picker is on, nil when unknown
local hovered -- the color button under the mouse

-- ---------------------------------------------------------------------------------------------
-- Colors: a color number is 0xRRGGBB, so comparing and looking up makes no strings while dragging
-- ---------------------------------------------------------------------------------------------

local function ToNumber(hex)
    return tonumber(hex, 16)
end

local function ToHex(number)
    return string.format("%06x", number)
end

local function ToRGB(number)
    return floor(number / 65536) / 255, floor(number / 256) % 256 / 255, number % 256 / 255
end

local function FromRGB(r, g, b)
    return floor(r * 255 + 0.5) * 65536 + floor(g * 255 + 0.5) * 256 + floor(b * 255 + 0.5)
end

local function IsHex(value)
    return type(value) == "string" and string.match(value, "^%x%x%x%x%x%x$") ~= nil
end

-- The object that holds the color: Forever loads the Mainline picker, whose ColorSelect is a child.
-- In the Classic one the frame itself is the ColorSelect.
local function Wheel()
    local content = picker.Content
    local wheel = content and content.ColorPicker
    if wheel and wheel.SetColorRGB then
        return wheel
    end
    return picker.SetColorRGB and picker or nil
end

local function ReadCurrent()
    local wheel = Wheel()
    current = wheel and FromRGB(wheel:GetColorRGB()) or nil
end

-- ---------------------------------------------------------------------------------------------
-- Painting
-- ---------------------------------------------------------------------------------------------

-- A marked swatch wears an accent ring with a dark gap, so it shows on light and dark colors alike.
local function PaintButton(button)
    if button.marked then
        local r, g, b = API.Accent()
        button.edge:SetColorTexture(r, g, b, 1)
    elseif button.over then
        local ink = API.Colors().VALUE
        button.edge:SetColorTexture(ink[1], ink[2], ink[3], 1)
    else
        local ink = API.Colors().LABEL
        button.edge:SetColorTexture(ink[1], ink[2], ink[3], 0.35)
    end
    button.gap:SetShown(button.marked)
    local inset = button.marked and 3 or 1
    button.fill:ClearAllPoints()
    button.fill:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
    button.fill:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
end

local function SetMarked(button, marked)
    if button.marked ~= marked then
        button.marked = marked
        PaintButton(button)
    end
end

local function SetColor(button, number)
    button.color = number
    button.fill:SetColorTexture(ToRGB(number))
end

-- The line under the swatches: the color under the mouse, else the current one if it is V2's.
local function PaintInfo()
    local number = hovered and hovered.color or current
    local name = hovered and hovered.name or colorNames[number]
    if number and (hovered or name) then
        local hex = "#" .. ToHex(number)
        panel.info:SetText(name and (name .. "  " .. hex) or hex)
    else
        panel.info:SetText("")
    end
end

local function PaintMarks()
    for _, button in ipairs(shades) do
        SetMarked(button, button.color == current)
    end
    PaintInfo()
end

local function ShowFamily(index)
    family = index
    local data = ns.Palette.families[index]
    local list = ns.Palette.hex[data.name]
    for i, button in ipairs(families) do
        SetMarked(button, i == index)
    end
    for i, button in ipairs(steps) do
        local step = SHOWN_STEPS[i]
        SetColor(button, ToNumber(list[stepIndex[step]]))
        button.name = data.label .. " " .. step
    end
    panel.family:SetText(data.label)
    PaintMarks()
end

-- What is saved could be anything a player or an older version left there, so only hex colors pass.
local function SavedRecents()
    local out, saved = {}, ns.Get("recent")
    for _, hex in ipairs(type(saved) == "table" and saved or {}) do
        if IsHex(hex) and #out < MAX_RECENT then
            out[#out + 1] = string.lower(hex)
        end
    end
    return out
end

local function PaintRecents()
    local list = SavedRecents()
    for i, button in ipairs(recents) do
        local number = list[i] and ToNumber(list[i])
        if number then
            SetColor(button, number)
            button.name = colorNames[number]
        end
        button:SetShown(number ~= nil)
    end
    panel.recent:SetShown(#list > 0)
end

local function Remember(number)
    local hex = ToHex(number)
    local list = { hex }
    for _, old in ipairs(SavedRecents()) do
        if old ~= hex and #list < MAX_RECENT then
            list[#list + 1] = old
        end
    end
    ns.Set("recent", list)
end

-- Shows the family the current color belongs to. The family already shown wins when it has it too.
local function FollowCurrent(fallback)
    local index = current and colorFamily[current] or fallback
    if family and current then
        for _, hex in ipairs(ns.Palette.hex[ns.Palette.families[family].name]) do
            if ToNumber(hex) == current then
                index = family
            end
        end
    end
    ShowFamily(index or family or 1)
end

local function Ink(text, key)
    local c = API.Colors()[key]
    text:SetTextColor(c[1], c[2], c[3])
end

-- DaylightUI's look, asked for again on every open and style change: accent and inks can change.
local function Style()
    API.Skin(panel, { window = true })
    Ink(panel.title, "TITLE")
    Ink(panel.family, "VALUE")
    Ink(panel.recent, "LABEL")
    Ink(panel.info, "TEXT")
    Ink(panel.site, "LABEL")
    for _, list in ipairs({ families, shades, recents }) do
        for _, button in ipairs(list) do
            PaintButton(button)
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- Placing
-- ---------------------------------------------------------------------------------------------

-- Right of the picker, or left when it would leave the screen there and the left has more room.
local function Place()
    local scale = picker:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, right = picker:GetLeft(), picker:GetRight()
    local want = "RIGHT"
    if left and right then
        local roomRight = UIParent:GetWidth() - right * scale
        if roomRight < (WIDTH + GAP) * scale and left * scale > roomRight then
            want = "LEFT"
        end
    end
    if side == want then
        return
    end
    side = want
    panel:ClearAllPoints()
    -- The hit area reaches over the gap: a press there would count as outside and cancel the picker.
    if want == "RIGHT" then
        panel:SetPoint("TOPLEFT", picker, "TOPRIGHT", GAP, 0)
        panel:SetHitRectInsets(-GAP, 0, 0, 0)
    else
        panel:SetPoint("TOPRIGHT", picker, "TOPLEFT", -GAP, 0)
        panel:SetHitRectInsets(0, -GAP, 0, 0)
    end
end

-- ---------------------------------------------------------------------------------------------
-- Guard: runs our code inside the game's scripts
-- ---------------------------------------------------------------------------------------------

-- ns.Try reports every error, and each text once, so a drag cannot repeat one on every frame.
local function Guard(fn, ...)
    if ns.Try(fn, ...) then
        return
    end
    if not ready then
        broken = true
    end
    if panel then
        ns.Try(panel.Hide, panel)
    end
end

-- ---------------------------------------------------------------------------------------------
-- The swatches' scripts: shared functions, so hovering makes nothing new
-- ---------------------------------------------------------------------------------------------

local function EnterColor(button)
    button.over = true
    hovered = button
    PaintButton(button)
    PaintInfo()
end

local function LeaveColor(button)
    button.over = false
    if hovered == button then
        hovered = nil
    end
    PaintButton(button)
    PaintInfo()
end

local function AfterPick(number)
    current = number
    Remember(number)
    PaintRecents()
    FollowCurrent(family)
end

local function ClickColor(button)
    local wheel, number = Wheel(), button.color
    if not wheel or not number then
        return
    end
    local alpha = wheel.GetColorAlpha and wheel:GetColorAlpha()
    -- Not guarded: this runs the opener's own callback, and its errors are its author's to see.
    wheel:SetColorRGB(ToRGB(number))
    -- Setting the color should leave the opacity alone; put it back if a client does not.
    if alpha and wheel.SetColorAlpha and math.abs(wheel:GetColorAlpha() - alpha) > 0.001 then
        wheel:SetColorAlpha(alpha)
    end
    Guard(AfterPick, number)
end

local function EnterFamily(button)
    button.over = true
    PaintButton(button)
    GameTooltip:SetOwner(button, "ANCHOR_TOP")
    GameTooltip:SetText(button.name)
    GameTooltip:Show()
end

local function LeaveFamily(button)
    button.over = false
    PaintButton(button)
    if GameTooltip:IsOwned(button) then
        GameTooltip:Hide()
    end
end

local function ClickFamily(button)
    ShowFamily(button.index)
    ns.Set("swatchFamily", ns.Palette.families[button.index].name)
end

-- ---------------------------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------------------------

local function NewSwatch(enter, leave, click)
    local button = CreateFrame("Button", nil, panel)
    button:SetSize(CELL, CELL)
    button.marked, button.over = false, false
    button.edge = button:CreateTexture(nil, "BACKGROUND")
    button.edge:SetAllPoints(button)
    button.gap = button:CreateTexture(nil, "BORDER")
    button.gap:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
    button.gap:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
    button.gap:SetColorTexture(0, 0, 0, 1)
    button.fill = button:CreateTexture(nil, "ARTWORK")
    button:SetScript("OnEnter", enter)
    button:SetScript("OnLeave", leave)
    button:SetScript("OnClick", click)
    return button
end

local function NewColor()
    return NewSwatch(EnterColor, LeaveColor, ClickColor)
end

-- Puts a button in a grid of COLUMNS whose first row starts `top` below the panel's top.
local function PutInGrid(button, index, top)
    local column = (index - 1) % COLUMNS
    local row = floor((index - 1) / COLUMNS)
    button:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + column * PITCH, -(top + row * PITCH))
end

local function GridHeight(count)
    return math.ceil(count / COLUMNS) * PITCH - SPACE
end

local function NewText(size, top, width, value)
    local text = API.Text(panel, size, "LEFT")
    text:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -top)
    text:SetWidth(width)
    text:SetWordWrap(false)
    text:SetText(value or "")
    return text
end

local function IndexPalette()
    for i, step in ipairs(ns.Palette.steps) do
        stepIndex[step] = i
    end
    for i, data in ipairs(ns.Palette.families) do
        familyIndex[data.name] = i
        for j, hex in ipairs(ns.Palette.hex[data.name]) do
            local number = ToNumber(hex)
            if not colorNames[number] then
                colorNames[number] = data.label .. " " .. ns.Palette.steps[j]
                colorFamily[number] = i
            end
        end
    end
    colorNames[ToNumber(ns.Palette.white)] = "White"
    colorNames[ToNumber(ns.Palette.black)] = "Black"
end

local function OnColorSelect(_, r, g, b)
    if not panel:IsVisible() then
        return
    end
    local number = FromRGB(r, g, b)
    if number ~= current then
        current = number
        PaintMarks()
    end
end

local function OnStyleChanged()
    if panel:IsVisible() then
        Style()
    end
end

local function Build()
    local palette = ns.Palette
    panel = CreateFrame("Frame", nil, picker)
    panel:Hide()
    panel:EnableMouse(true)
    panel:SetClampedToScreen(true)
    -- Before the first text: DaylightUI settles whether a text follows its window font when it makes it.
    API.Skin(panel, { window = true })
    IndexPalette()

    local top = PAD
    panel.title = NewText("head", top, INNER, "V2 Color Palette")
    top = top + 24
    for i, data in ipairs(palette.families) do
        local button = NewSwatch(EnterFamily, LeaveFamily, ClickFamily)
        button.index, button.name = i, data.label
        SetColor(button, ToNumber(palette.hex[data.name][stepIndex[FAMILY_STEP]]))
        PutInGrid(button, i, top)
        families[i] = button
    end
    top = top + GridHeight(#palette.families) + 10

    -- White and black belong to no family: they sit at the end of the family's name line.
    panel.family = NewText("body", top + 2, INNER - 2 * PITCH - SPACE)
    local whiteAndBlack = { { "White", palette.white }, { "Black", palette.black } }
    for i, entry in ipairs(whiteAndBlack) do
        local button = NewColor()
        button.name = entry[1]
        SetColor(button, ToNumber(entry[2]))
        PutInGrid(button, COLUMNS - 2 + i, top)
        shades[#shades + 1] = button
    end
    top = top + PITCH + SPACE
    for i in ipairs(SHOWN_STEPS) do
        local button = NewColor()
        button:SetSize(SHADE_WIDTH, SHADE_HEIGHT)
        button:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + (i - 1) * (SHADE_WIDTH + SPACE), -top)
        steps[i] = button
        shades[#shades + 1] = button
    end
    top = top + SHADE_HEIGHT + 10

    panel.recent = NewText("tiny", top, INNER, "Recent")
    top = top + 15
    for i = 1, MAX_RECENT do
        local button = NewColor()
        PutInGrid(button, i, top)
        recents[i] = button
    end
    top = top + CELL + 10

    panel.info = NewText("small", top, INNER)
    top = top + 17
    panel.site = NewText("tiny", top, INNER, SITE)
    top = top + 12
    panel:SetSize(WIDTH, top + PAD)

    -- The game's own scripts run first; these only follow them.
    local wheel = Wheel()
    if wheel then
        wheel:HookScript("OnColorSelect", function(...)
            Guard(OnColorSelect, ...)
        end)
    end
    -- The picker is dragged by its header bar, so a drag's end is the moment to look for room again.
    local bar = picker.DragBar
    if bar and bar.HookScript then
        bar:HookScript("OnDragStop", function()
            if panel:IsVisible() then
                Guard(Place)
            end
        end)
    end
    API.On("StyleChanged", function()
        Guard(OnStyleChanged)
    end, "Lustre")
    ready = true
end

-- A module the player switched off still reads its defaults, so that is asked separately.
local function Wanted()
    if API.IsModuleEnabled and not API.IsModuleEnabled("Lustre") then
        return false
    end
    return ns.Get("swatches") == true
end

local function Open()
    if broken then
        return
    end
    if not Wanted() or not Wheel() then
        if panel then
            panel:Hide()
        end
        return
    end
    if not panel then
        Build()
    end
    ReadCurrent()
    family = nil
    Place()
    PaintRecents()
    FollowCurrent(familyIndex[ns.Get("swatchFamily")])
    Style()
    panel:Show()
end

if picker.IsForbidden and picker:IsForbidden() then
    return
end

picker:HookScript("OnShow", function()
    Guard(Open)
end)

ns.OnSetting("swatches", function()
    if picker:IsShown() then
        Guard(Open)
    end
end)
