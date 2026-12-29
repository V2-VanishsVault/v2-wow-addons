-- The V2 swatch panel beside the game's color picker. Swatches.lua is loaded alone, with the shared
-- fields of docs/plan/lustre.md built here, so these specs do not depend on the other files.
-- The picker is a small fake of our own with the two shapes the game's has (Mainline and Classic).
local Daylight = dofile("tests/stubs/daylightui.lua")

local NAME = "Lustre"
local STEPS = {}
for step = 5, 95, 5 do
    STEPS[#STEPS + 1] = string.format("%02d", step)
end

--- 30 families of 19 different colors: the family in red, the step in green, the sum in blue.
local function palette()
    local out = { families = {}, steps = STEPS, hex = {}, white = "ffffff", black = "000000" }
    for i = 1, 30 do
        local name = i == 19 and "azure" or ("family" .. i)
        out.families[i] = { name = name, label = i == 19 and "Azure" or ("Family " .. i) }
        out.hex[name] = {}
        for j = 1, 19 do
            out.hex[name][j] = string.format("%02x%02x%02x", i * 8, j * 13, i + j)
        end
    end
    return out
end

local function toRGB(hex)
    local n = tonumber(hex, 16)
    return math.floor(n / 65536) / 255, math.floor(n / 256) % 256 / 255, n % 256 / 255
end

local function toHex(r, g, b)
    return string.format(
        "%02x%02x%02x",
        math.floor(r * 255 + 0.5),
        math.floor(g * 255 + 0.5),
        math.floor(b * 255 + 0.5)
    )
end

--- Gives a frame the ColorSelect methods; setting a color runs OnColorSelect, as the game does.
local function asWheel(session, frame)
    frame.color, frame.alpha = { 1, 1, 1 }, 1
    frame.SetColorRGB = function(self, r, g, b)
        self.color = { r, g, b }
        if self.losesAlpha then
            self.alpha = 1
        end
        session:script(self, "OnColorSelect", r, g, b)
    end
    frame.GetColorRGB = function(self)
        return unpack(self.color)
    end
    frame.GetColorAlpha = function(self)
        return self.alpha
    end
    frame.SetColorAlpha = function(self, alpha)
        self.alpha = alpha
    end
    return frame
end

--- opts: noPicker, classic, saved (settings), prepare(session, picker).
local function boot(opts)
    opts = opts or {}
    local session = Harness.new()
    local env = session.env
    local dui = Daylight.install(session)
    -- Core/Plugin.lua, which registers the module, is not part of these specs.
    dui.API.IsModuleEnabled = function()
        return true
    end
    local t = { session = session, env = env, dui = dui, calls = 0, palette = palette() }
    if not opts.noPicker then
        local picker = env.CreateFrame("Frame", "ColorPickerFrame", env.UIParent)
        picker:Hide()
        picker:SetSize(388, 210)
        picker:SetPoint("CENTER", env.UIParent, "CENTER", 0, 0)
        if opts.classic then
            -- The stubs raise on an unknown capital key, where the game's frame gives nil.
            picker.Content, picker.DragBar = false, false
            t.wheel = asWheel(session, picker)
        else
            picker.Content = env.CreateFrame("Frame", nil, picker)
            picker.Content.ColorPicker = asWheel(session, env.CreateFrame("Frame", nil, picker.Content))
            picker.DragBar = env.CreateFrame("Frame", nil, picker)
            t.wheel = picker.Content.ColorPicker
        end
        t.wheel:SetScript("OnColorSelect", function()
            t.calls = t.calls + 1
            if t.swatchFunc then
                t.swatchFunc()
            end
        end)
        env.ColorPickerFrame = picker
        t.picker = picker
        t.fields = {}
        for key in pairs(picker) do
            t.fields[key] = true
        end
    end

    local settings = { swatches = true, swatchFamily = "azure", recent = {} }
    for key, value in pairs(opts.saved or {}) do
        settings[key] = value
    end
    local listeners, told = {}, {}
    local ns = {
        -- As the shared one does (Core/Plugin.lua): every error goes to the error handler, each text once.
        Try = function(fn, ...)
            local ok, message = pcall(fn, ...)
            if not ok and not told[message] then
                told[message] = true
                env.geterrorhandler()(message)
            end
            return ok, message
        end,
        DUI = dui,
        API = dui.API,
        me = dui.API.For(NAME),
        Palette = t.palette,
        Get = function(key)
            return settings[key]
        end,
        Set = function(key, value)
            settings[key] = value
            if listeners[key] then
                listeners[key](value)
            end
        end,
        OnSetting = function(key, fn)
            listeners[key] = fn
        end,
    }
    t.ns, t.settings = ns, settings
    local before = #session.world.frames
    local chunk = assert(loadfile("addons/Lustre/Swatches.lua"))
    setfenv(chunk, env)
    chunk(NAME, ns)
    t.madeAtLoad = #session.world.frames - before

    -- Opens the picker on a color, in the game's order: the color first, then Show.
    function t.open(hex)
        t.picker:Hide()
        t.wheel:SetColorRGB(toRGB(hex or "123456"))
        t.picker:Show()
        t.calls = 0
        return t.panel()
    end
    function t.panel()
        for _, child in ipairs(t.picker._children) do
            if child.title then
                return child
            end
        end
    end
    -- The panel's buttons that match a test, in the order they were made.
    function t.buttons(test)
        local out = {}
        for _, child in ipairs(t.panel()._children) do
            if child._type == "Button" and test(child) then
                out[#out + 1] = child
            end
        end
        return out
    end
    function t.familyButton(index)
        return t.buttons(function(b)
            return b.index == index
        end)[1]
    end
    -- The first color button with this name: White, Black and the steps come before the recents.
    function t.shade(name)
        return t.buttons(function(b)
            return b.name == name and not b.index
        end)[1]
    end
    function t.marked()
        local names = {}
        for _, b in
            ipairs(t.buttons(function(b)
                return b.marked
            end))
        do
            names[#names + 1] = b.name
        end
        return names
    end
    return t
end

describe("Lustre swatches", function()
    it("makes nothing at load, and one panel inside the picker on its first show", function()
        local t = boot()
        assert.equal(0, t.madeAtLoad)
        assert.is_nil(t.panel())
        local panel = t.open()
        assert.equal(t.picker, panel:GetParent())
        assert.is_true(panel:IsVisible())
        assert.is_true(panel:IsMouseEnabled())
        assert.equal(panel, t.open())
        assert.same({}, t.session:errors())
    end)

    it("is skinned as a window before its texts are made, so they follow the window font", function()
        local t = boot()
        t.open()
        assert.is_true(#t.dui.fake.texts > 0)
        for _, made in ipairs(t.dui.fake.texts) do
            assert.is_true(made.inWindow, tostring(made.text:GetText()))
        end
    end)

    it("writes no field on the picker", function()
        local t = boot()
        t.open()
        t.shade("Azure 60"):Click()
        for key in pairs(t.picker) do
            assert.is_true(t.fields[key] == true, "new field " .. tostring(key))
        end
    end)

    it("shows 30 families, five steps, white, black and plain text for the site", function()
        local t = boot()
        local panel = t.open()
        local isFamily = function(b)
            return b.index ~= nil
        end
        assert.equal(30, #t.buttons(isFamily))
        -- Five steps, white, black and the ten places for recent colors.
        assert.equal(17, #t.buttons(function(b)
            return not isFamily(b)
        end))
        assert.equal("V2 Color Palette", panel.title:GetText())
        assert.equal("vanishsvault.com", panel.site:GetText())
        assert.equal("FontString", panel.site:GetObjectType())
        assert.equal(tonumber(t.palette.hex.azure[10], 16), t.familyButton(19).color)
        assert.same({ window = true }, t.dui.fake.skins[1].opts)
    end)

    it("offers steps 30 to 70 by name, each with its own color", function()
        local t = boot()
        t.open()
        t.familyButton(5):Click()
        local names = {}
        for _, b in
            ipairs(t.buttons(function(b)
                return not b.index and b.name ~= nil and b.name:match("^Family 5 ") ~= nil
            end))
        do
            names[#names + 1] = b.name .. " " .. string.format("%06x", b.color)
        end
        local hex = t.palette.hex.family5
        assert.same({
            "Family 5 30 " .. hex[6],
            "Family 5 40 " .. hex[8],
            "Family 5 50 " .. hex[10],
            "Family 5 60 " .. hex[12],
            "Family 5 70 " .. hex[14],
        }, names)
    end)

    it("finds the shown steps by name in the real palette", function()
        local real = {}
        assert(loadfile("addons/Lustre/Data/Palette.lua"))(NAME, real)
        local t = boot()
        for key, value in pairs(real.Palette) do
            t.palette[key] = value
        end
        t.open()
        assert.same({}, t.session:errors())
        assert.is_nil(t.shade("Azure 45"))
        assert.equal(tonumber(real.Palette.hex.azure[6], 16), t.shade("Azure 30").color)
        assert.equal(tonumber(real.Palette.hex.azure[14], 16), t.shade("Azure 70").color)
    end)

    it("lays the shades out in one row as wide as the other grids", function()
        local t = boot()
        local panel = t.open()
        -- Where a region starts inside the panel: from the left, and down from the top.
        local function at(region)
            local point, parent, _, x, y = region:GetPoint(1)
            assert.equal("TOPLEFT", point)
            assert.equal(panel, parent)
            return x, -y
        end
        local function offset(region)
            return (select(2, at(region)))
        end
        local first, last, corner = t.shade("Azure 30"), t.shade("Azure 70"), t.familyButton(10)
        assert.equal((at(t.familyButton(1))), (at(first)))
        assert.equal(at(corner) + corner:GetWidth(), at(last) + last:GetWidth())
        assert.equal(panel:GetWidth() - 12, at(last) + last:GetWidth())
        assert.equal(offset(first), offset(last))
        local black = t.shade("Black")
        assert.is_true(offset(first) > offset(black) + black:GetHeight())
        assert.equal(offset(first) + first:GetHeight() + 10, offset(panel.recent))
        assert.equal(offset(panel.site) + 24, panel:GetHeight())
    end)

    it("docks on the right with the same top, over the gap for the mouse", function()
        local t = boot()
        local insets
        local panel = t.open()
        assert.same({ "TOPLEFT", t.picker, "TOPRIGHT", 8, 0 }, { panel:GetPoint(1) })
        panel.SetHitRectInsets = function(_, ...)
            insets = { ... }
        end
        t.picker:ClearAllPoints()
        t.picker:SetPoint("RIGHT", t.env.UIParent, "RIGHT", 0, 0)
        t.open()
        assert.same({ "TOPRIGHT", t.picker, "TOPLEFT", -8, 0 }, { panel:GetPoint(1) })
        assert.equal(1, panel:GetNumPoints())
        assert.same({ 0, -8, 0, 0 }, insets)
    end)

    it("looks for room again when a drag of the picker ends", function()
        local t = boot()
        local panel = t.open()
        t.picker:ClearAllPoints()
        t.picker:SetPoint("RIGHT", t.env.UIParent, "RIGHT", -10, 0)
        t.session:script(t.picker.DragBar, "OnDragStop")
        assert.equal("TOPRIGHT", (panel:GetPoint(1)))
        t.picker:ClearAllPoints()
        t.picker:SetPoint("LEFT", t.env.UIParent, "LEFT", 0, 0)
        t.session:script(t.picker.DragBar, "OnDragStop")
        assert.equal("TOPLEFT", (panel:GetPoint(1)))
        assert.is_nil(panel:GetScript("OnUpdate"))
    end)

    it("counts the picker's scale when it looks for room", function()
        local t = boot()
        t.picker:ClearAllPoints()
        t.picker:SetPoint("LEFT", t.env.UIParent, "LEFT", 700, 0)
        assert.equal("TOPLEFT", (t.open():GetPoint(1)))
        t.picker:SetScale(1.7)
        assert.equal("TOPRIGHT", (t.open():GetPoint(1)))
    end)

    it("sets a clicked color through the wheel, once, and keeps the opacity", function()
        local t = boot()
        t.open()
        t.wheel.alpha = 0.4
        local heard
        t.swatchFunc = function()
            heard = toHex(t.wheel:GetColorRGB())
        end
        t.shade("Azure 60"):Click()
        assert.equal(1, t.calls)
        assert.equal(t.palette.hex.azure[12], heard)
        assert.equal(0.4, t.wheel.alpha)
        assert.same({ "Azure", "Azure 60" }, t.marked())
    end)

    it("puts the opacity back when setting the color loses it", function()
        local t = boot()
        t.open()
        t.wheel.alpha, t.wheel.losesAlpha = 0.4, true
        t.shade("White"):Click()
        assert.equal(0.4, t.wheel.alpha)
    end)

    it("round trips every 8 bit value exactly", function()
        local t = boot()
        t.open()
        local button = t.shade("Azure 60")
        for value = 0, 255 do
            button.color = value * 65536 + (255 - value) * 256 + value
            button:Click()
            assert.equal(string.format("%02x%02x%02x", value, 255 - value, value), toHex(t.wheel:GetColorRGB()))
        end
    end)

    it("selects the family and step of the color the picker opens on", function()
        local t = boot()
        local panel = t.open(t.palette.hex.family3[8])
        assert.equal("Family 3", panel.family:GetText())
        assert.same({ "Family 3", "Family 3 40" }, t.marked())
        assert.equal("Family 3 40  #" .. t.palette.hex.family3[8], panel.info:GetText())
        -- Following an opened color is not a choice of the player's, so it is not saved.
        assert.equal("azure", t.settings.swatchFamily)
        t.open("123456")
        assert.equal("Azure", panel.family:GetText())
        assert.same({ "Azure" }, t.marked())
        assert.equal("", panel.info:GetText())
    end)

    it("names a color on a step it does not show, and marks its family but no shade", function()
        local t = boot()
        for step, name in pairs({ [1] = "05", [9] = "45", [19] = "95" }) do
            local hex = t.palette.hex.family3[step]
            local panel = t.open(hex)
            assert.equal("Family 3", panel.family:GetText())
            assert.same({ "Family 3" }, t.marked())
            assert.equal("Family 3 " .. name .. "  #" .. hex, panel.info:GetText())
        end
    end)

    it("matches a color that is a rounding error away", function()
        local t = boot()
        t.open()
        t.picker:Hide()
        local r, g, b = toRGB(t.palette.hex.family3[8])
        t.wheel:SetColorRGB(r + 0.0005, g - 0.0005, b)
        t.picker:Show()
        assert.same({ "Family 3", "Family 3 40" }, t.marked())
    end)

    it("moves the mark when the color changes in the picker", function()
        local t = boot()
        t.open()
        t.wheel:SetColorRGB(toRGB(t.palette.hex.azure[6]))
        assert.same({ "Azure", "Azure 30" }, t.marked())
        t.wheel:SetColorRGB(0.5, 0.5, 0.5)
        assert.same({ "Azure" }, t.marked())
    end)

    it("shows and remembers a clicked family without setting a color", function()
        local t = boot()
        local panel = t.open()
        t.familyButton(5):Click()
        assert.equal(0, t.calls)
        assert.equal("Family 5", panel.family:GetText())
        assert.equal("family5", t.settings.swatchFamily)
        assert.is_not_nil(t.shade("Family 5 30"))
        t.session:script(t.familyButton(5), "OnEnter")
        assert.same({ "Family 5" }, t.env.GameTooltip._lines)
        t.session:script(t.familyButton(5), "OnLeave")
        assert.is_false(t.env.GameTooltip:IsShown())
    end)

    it("names the color under the mouse, with its hex", function()
        local t = boot()
        local panel = t.open()
        local button = t.shade("Azure 60")
        t.session:script(button, "OnEnter")
        assert.equal("Azure 60  #" .. t.palette.hex.azure[12], panel.info:GetText())
        t.session:script(button, "OnLeave")
        assert.equal("", panel.info:GetText())
    end)

    it("keeps the last ten picks, newest first, without repeats", function()
        local t = boot()
        t.open()
        -- Two families' five shades, White, then the third pick once more.
        local picks = {}
        for _, family in ipairs({ 4, 5 }) do
            t.familyButton(family):Click()
            for _, step in ipairs({ 6, 8, 10, 12, 14 }) do
                t.shade("Family " .. family .. " " .. STEPS[step]):Click()
                picks[#picks + 1] = t.palette.hex["family" .. family][step]
            end
        end
        t.shade("White"):Click()
        t.familyButton(4):Click()
        t.shade("Family 4 50"):Click()
        local expected = { picks[3], "ffffff" }
        for _, i in ipairs({ 10, 9, 8, 7, 6, 5, 4, 2 }) do
            expected[#expected + 1] = picks[i]
        end
        assert.same(expected, t.settings.recent)
    end)

    it("offers recent colors, skips saved junk, and follows a click to the family", function()
        local t = boot({ saved = { recent = { "nope", 5, "ABCDEF", "" } } })
        t.settings.recent[4] = t.palette.hex.family2[1]
        local panel = t.open()
        local shown = t.buttons(function(b)
            return b:IsShown() and not b.index
        end)
        assert.equal(9, #shown)
        assert.equal(0xabcdef, shown[8].color)
        shown[9]:Click()
        assert.equal(t.palette.hex.family2[1], toHex(t.wheel:GetColorRGB()))
        assert.equal("Family 2", panel.family:GetText())
        assert.same({ t.palette.hex.family2[1], "abcdef" }, t.settings.recent)
    end)

    it("follows the swatches setting while the picker is open", function()
        local t = boot({ saved = { swatches = false } })
        assert.is_nil(t.open())
        t.ns.Set("swatches", true)
        local panel = t.panel()
        assert.is_true(panel:IsVisible())
        t.ns.Set("swatches", false)
        assert.is_false(panel:IsShown())
        t.open()
        assert.is_false(panel:IsShown())
    end)

    it("stays away while the player has the module switched off", function()
        local t = boot()
        local on = false
        t.dui.API.IsModuleEnabled = function(name)
            assert.equal(NAME, name)
            return on
        end
        assert.is_nil(t.open())
        on = true
        assert.is_true(t.open():IsVisible())
    end)

    it("takes DaylightUI's look again when the style changes", function()
        local t = boot()
        t.open()
        local before = #t.dui.fake.skins
        t.dui.fake.fire("StyleChanged")
        assert.equal(before + 1, #t.dui.fake.skins)
        t.picker:Hide()
        t.dui.fake.fire("StyleChanged")
        assert.equal(before + 1, #t.dui.fake.skins)
    end)

    it("works with the Classic picker, which is the wheel itself", function()
        local t = boot({ classic = true })
        local panel = t.open(t.palette.hex.family3[8])
        assert.same({ "Family 3", "Family 3 40" }, t.marked())
        t.shade("Black"):Click()
        assert.equal(1, t.calls)
        assert.equal("000000", toHex(t.wheel:GetColorRGB()))
        assert.is_true(panel:IsVisible())
    end)

    it("does nothing without a picker or without DaylightUI", function()
        local t = boot({ noPicker = true })
        assert.equal(0, t.madeAtLoad)
        local chunk = assert(loadfile("addons/Lustre/Swatches.lua"))
        setfenv(chunk, t.env)
        chunk(NAME, {})
        assert.same({}, t.session:errors())
    end)

    it("keeps the picker open when building the panel fails, and says so once", function()
        local t = boot()
        t.dui.API.Text = function()
            error("no text today")
        end
        t.open()
        t.open()
        assert.is_true(t.picker:IsShown())
        assert.equal(1, #t.session:errors())
        assert.matches("no text today", t.session:errors()[1])
        for _, child in ipairs(t.picker._children) do
            assert.is_true(child == t.picker.Content or child == t.picker.DragBar or not child:IsShown())
        end
    end)

    it("hides the panel on a later failure and comes back at the next open", function()
        local t = boot()
        local panel = t.open()
        local accent = t.dui.API.Accent
        t.dui.API.Accent = function()
            error("no accent")
        end
        t.wheel:SetColorRGB(toRGB(t.palette.hex.azure[6]))
        assert.is_false(panel:IsShown())
        assert.is_true(t.picker:IsShown())
        assert.equal(1, #t.session:errors())
        t.dui.API.Accent = accent
        t.open()
        assert.is_true(panel:IsVisible())
    end)

    it("hands every different error to the error handler, and the same one once", function()
        local t = boot()
        local panel = t.open()
        local accent = t.dui.API.Accent
        t.dui.API.Accent = function()
            error("no accent")
        end
        t.wheel:SetColorRGB(toRGB(t.palette.hex.azure[6]))
        t.open(t.palette.hex.azure[8])
        assert.equal(1, #t.session:errors())
        t.dui.API.Accent = accent
        t.dui.API.Skin = function()
            error("no skin")
        end
        t.open()
        assert.is_false(panel:IsShown())
        assert.is_true(t.picker:IsShown())
        assert.equal(2, #t.session:errors())
        assert.matches("no accent", t.session:errors()[1])
        assert.matches("no skin", t.session:errors()[2])
    end)
end)
