-- The two looks of the window, and the only file that may call DaylightUI (ADR-0105).
--
-- Look.Kit(API) gives a kit: everything a page draws with (texts, buttons, chips, tabs, text boxes, switches,
-- scroll pills, lights, fills). With DaylightUI's API it makes DaylightUI's own pieces, else plain WoW frames
-- with the same calls, so a page never asks which look it has. Each page may have its own kit: a page that
-- fails in DaylightUI's look is built again with a plain one, inside the same window.
--
-- While something is built, a DaylightUI call that fails raises { call, why } (Look.IsRefusal), and the builder
-- turns to the plain look. Once it is built a failure is noted (Look.NoteFailure) and never raised.
--
-- A button that loses something is a kit.Confirm: a second click within 3 seconds, as in DaylightUI (ADR-0196).
--
-- No loops: DaylightUI hands some of its own errors to the error handler, which is Lightning Bug, and each new
-- error refreshes the window. So nothing a refresh calls may reach DaylightUI: chips, tabs and switches are
-- told only what changed, and texts are font strings we hold ourselves.
local addonName, ns = ...

local Look = {}
ns.Look = Look

local Capture = ns.Capture

local API_MAJOR, API_MINOR = 1, 18 -- 1.18 added Light, PaintAccent, CardColors, Scroll, Rule, Tab and Chip
local WHITE_TEXTURE = "Interface\\Buttons\\WHITE8X8" -- a plain fill the accent can tint
local GOLD = { 1, 0.83, 0.35 }
local TEXT_CONTRAST = 4.5 -- WCAG AA, for a text box's words on its own background
local WHITE, BLACK = { 1, 1, 1 }, { 0, 0, 0 }
local PICKED_ALPHA = 0.18
local SCROLL_GAP = 4 -- the scroll pill sits in the 12 units beside a list
local WHEEL_UNITS = 40 -- one wheel notch in a text box
local COPIED_SECONDS = 0.3 -- after the copy keys: the game copies first
local BUTTON_HEIGHT, BUTTON_PAD = 24, 10
local CONFIRM_SECONDS = 3 -- how long "Click again" waits
local CONFIRM_GUARD = 0.25 -- seconds: a second click this fast is the end of a double click and does not count
local AMBER = "|cffffa033" -- the plain look's "Click again": its buttons have gold words
local RESET_SIZE = 16
local CHIP_HEIGHT, CHIP_PAD = 20, 10
local TAB_HEIGHT, TAB_PAD = 24, 8

Look.GOLD = GOLD
Look.BUTTON_HEIGHT, Look.CHIP_HEIGHT, Look.TAB_HEIGHT = BUTTON_HEIGHT, 22, TAB_HEIGHT
Look.LINE = 14 -- the height of a line of text that cannot be measured
Look.BUG_TEXTURE = "Interface\\AddOns\\" .. addonName .. "\\Media\\icon.png"

-- Font sizes by our four size names: the plain look's units, and API.Text's names.
local SIZES = { sm = 11, base = 12, lg = 13, xl = 18 }
local STYLED_SIZES = { sm = "small", base = "body", lg = "head", xl = "title" }
-- The plain look's colors, by the names of API.Colors().
local PLAIN = {
    TITLE = GOLD,
    VALUE = { 1, 0.95, 0.85 },
    TEXT = { 0.9, 0.88, 0.82 },
    LABEL = { 0.75, 0.73, 0.68 },
    OFF = { 0.5, 0.48, 0.44 },
    GOOD = { 0.55, 0.85, 0.5 },
    WARN = GOLD,
    BAD = { 1, 0.45, 0.4 },
}
local KEYS = { "TITLE", "VALUE", "TEXT", "LABEL", "WARN", "BAD", "GOOD", "OFF" }

-- The first failure of DaylightUI's look this session, for /lbug status: the call, and why.
Look.errorCall, Look.error = nil, nil

-- ---------------------------------------------------------------------------------------------
-- Small helpers both looks use
-- ---------------------------------------------------------------------------------------------

local function plainFill(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer)
    t:SetColorTexture(r, g, b, a)
    return t
end

local function luminance(c)
    local out = 0
    for i, weight in ipairs({ 0.2126, 0.7152, 0.0722 }) do
        local v = c[i]
        v = v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
        out = out + v * weight
    end
    return out
end

local function contrast(a, b)
    local la, lb = luminance(a), luminance(b)
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end

-- `color` when it reads on `back`, else white or black, whichever reads better: one of the two
-- always passes, so the text stays readable whatever colors a theme picks.
local function readableOn(color, back)
    if contrast(color, back) >= TEXT_CONTRAST then
        return color
    end
    return contrast(WHITE, back) >= contrast(BLACK, back) and WHITE or BLACK
end

--- A region's measure, or `fallback` when the game gives none we may read.
function Look.Measure(region, method, fallback)
    local value = region[method](region)
    if Capture.IsSecret(value) or type(value) ~= "number" or value <= 0 then
        return fallback
    end
    return value
end

--- Places things in rows from the left, `width` wide, and starts a new row when one does not fit. items:
--- { { region, width }, ... }. place(region, x, row) puts one there, the first row being 0. Returns the rows.
function Look.Flow(items, width, gap, place)
    local x, row = 0, 0
    for _, item in ipairs(items) do
        if x > 0 and x + item[2] > width then
            x, row = 0, row + 1
        end
        place(item[1], x, row)
        x = x + item[2] + gap
    end
    return #items > 0 and row + 1 or 0
end

--- Places a page's bottom line: p.copyButton at the right, p.foot and p.hint beside it, one of them at a time.
--- Returns how high it is, with the padding below it.
function Look.Foot(p, room, pad)
    p.copyButton:SetPoint("BOTTOMRIGHT", -pad, pad)
    local high = BUTTON_HEIGHT
    for _, text in ipairs({ p.foot, p.hint }) do
        text:SetPoint("BOTTOMLEFT", pad, pad + 6)
        text:SetWidth(room - p.copyButton:GetWidth() - 8)
        high = math.max(high, math.ceil(Look.Measure(text, "GetStringHeight", Look.LINE)) + 6)
    end
    return pad + high
end

local function isMac()
    return type(IsMacClient) == "function" and IsMacClient() == true
end

--- The copy hint for this client: Command+C on a Mac, Ctrl+C elsewhere (and when IsMacClient is
--- missing).
function Look.CopyHint()
    return isMac() and "Press Command+C to copy." or "Press Ctrl+C to copy."
end

--- What to do after the copy keys.
function Look.PasteHint()
    return isMac() and "Now paste it with Command+V." or "Now paste it with Ctrl+V."
end

--- Whether the key of a copy is held: Ctrl, or Command on a Mac.
function Look.CopyKeyDown()
    for _, held in ipairs({ IsControlKeyDown or false, IsMetaKeyDown or false }) do
        if type(held) == "function" and held() then
            return true
        end
    end
    return false
end

-- ---------------------------------------------------------------------------------------------
-- DaylightUI
-- ---------------------------------------------------------------------------------------------

--- DaylightUI.API when it is there and new enough, else nil and, when DaylightUI is loaded, why not.
function Look.Daylight()
    local ok, API, why = Capture.Try("reading DaylightUI's API", function()
        local DUI = _G.DaylightUI
        if type(DUI) ~= "table" then
            return nil
        end
        local api = DUI.API
        if type(api) ~= "table" then
            return nil, "it did not finish loading"
        end
        if api.major ~= API_MAJOR or type(api.minor) ~= "number" or api.minor < API_MINOR then
            return nil,
                string.format(
                    "its API is %s.%s and Lightning Bug needs %d.%d or a later %d.x",
                    tostring(api.major),
                    tostring(api.minor),
                    API_MAJOR,
                    API_MINOR,
                    API_MAJOR
                )
        end
        return api
    end)
    if not ok then
        return nil, "its API could not be read"
    end
    return API, why
end

local motionBroken = false

--- DaylightUI's Motion switch: true or false, or nil when nobody can say (no DaylightUI, or its call failed,
--- which is recorded and not tried again). Never raises.
function Look.MotionOn()
    local API = not motionBroken and Look.Daylight()
    if not API or type(API.MotionOn) ~= "function" then
        return nil
    end
    local ok, on = Capture.Try("asking DaylightUI about motion", API.MotionOn)
    if not ok then
        motionBroken = true
        return nil
    end
    return on ~= false
end

-- Raises a failure that names the DaylightUI call. Every caller runs inside a pcall.
local function refuse(name, why)
    error({ call = "API." .. name, why = why }, 0)
end

--- True for what refuse() raised: DaylightUI failed, not our own code.
function Look.IsRefusal(err)
    return not Capture.IsSecret(err) and type(err) == "table" and type(err.call) == "string"
end

--- Records a failure of DaylightUI's look as a problem, and keeps the first reason, so /lbug status
--- can say it. Each reason is recorded once (Capture.Fault), so it cannot loop with the window.
function Look.NoteFailure(err)
    local name, why = "look", nil
    if Look.IsRefusal(err) then
        name, why = err.call, err.why
        err = name .. " failed: " .. why
    end
    Capture.Fault("DaylightUI's look", err)
    if not Look.error then
        Look.errorCall, Look.error = name, why or Capture.Readable(err) or "an error with no message"
    end
end

-- One color of a set DaylightUI returned, as our own { r, g, b }.
local function pick(name, set, key)
    local c = set[key]
    if type(c) ~= "table" or type(c[1]) ~= "number" or type(c[2]) ~= "number" or type(c[3]) ~= "number" then
        refuse(name, "it has no " .. key .. " color")
    end
    return { c[1], c[2], c[3] }
end

-- ---------------------------------------------------------------------------------------------
-- The kit
-- ---------------------------------------------------------------------------------------------

-- A piece with two states ({ button, on, Set(on) }). Only a change reaches `tell`, so a refresh that changes
-- nothing never calls DaylightUI, and a failure there is noted.
local function stateful(button, name, tell)
    local entry = { button = button, on = nil }
    function entry.Set(on)
        on = on == true
        if entry.on == on then
            return
        end
        entry.on = on
        local ok, err = pcall(tell, on)
        if not ok then
            Look.NoteFailure({ call = "API." .. name, why = Capture.Readable(err) or "it raised an error" })
        end
    end
    return entry
end

-- The parts that only the two looks' own functions touch: texts, accents and fits wait here for Paint().
local function newKit(API)
    local kit = { styled = API ~= nil, texts = {}, accents = {}, fits = {}, fitOf = {}, painters = {}, colors = nil }
    kit.asks, kit.inkOf = {}, {} -- by button: the two labels of a Confirm, and the entry in `texts` of a red one

    -- Calls DaylightUI.API[name] and returns its first result; raises when it is missing or raises.
    function kit.call(name, ...)
        local fn = API[name]
        if type(fn) ~= "function" then
            refuse(name, "it is missing")
        end
        local ok, result = pcall(fn, ...)
        if not ok then
            refuse(name, Capture.Readable(result) or "it raised an error")
        end
        return result
    end

    -- call() for one that must give back a table (a frame, a font string, a set of colors, a handle).
    function kit.need(name, ...)
        local result = kit.call(name, ...)
        if type(result) ~= "table" then
            refuse(name, "it returned nothing")
        end
        return result
    end

    --- call() for after the window is built: a failure is noted and never raised. Returns whether it
    --- worked; false in the plain look.
    function kit.Try(name, ...)
        if not API then
            return false
        end
        local ok, err = pcall(kit.call, name, ...)
        if not ok then
            Look.NoteFailure(err)
        end
        return ok
    end

    --- Runs make(kit) for a piece that is made after its page was. When DaylightUI fails it is made plain.
    --- make must leave nothing visible behind when it raises.
    function kit.Late(make)
        if not API then
            return make(kit)
        end
        local ok, result = pcall(make, kit)
        if ok then
            return result
        end
        Look.NoteFailure(result)
        return make(Look.Kit(nil))
    end
    return kit
end

-- The tooltip goes when the mouse leaves its frame or the frame hides.
local function tipLeaves(owner)
    local function leave(self)
        Capture.Try("a tooltip", function()
            if GameTooltip:IsOwned(self) then
                GameTooltip:Hide()
            end
        end)
    end
    owner:HookScript("OnLeave", leave)
    owner:HookScript("OnHide", leave)
end

local function addTexts(kit)
    --- A font string. size: sm, base, lg or xl. key: a color of API.Colors(). plain: another color for the
    --- plain look.
    function kit.Text(parent, size, key, plain)
        if kit.styled then
            local text = kit.need("Text", parent, STYLED_SIZES[size])
            kit.texts[#kit.texts + 1] = { region = text, key = key }
            if kit.colors then
                local c = kit.colors[key]
                text:SetTextColor(c[1], c[2], c[3], 1)
            end
            return text
        end
        local c = plain or PLAIN[key]
        local text = parent:CreateFontString(nil, "OVERLAY")
        text:SetFont(STANDARD_TEXT_FONT, SIZES[size], "")
        text:SetTextColor(c[1], c[2], c[3], 1)
        return text
    end

    --- A fill in the player's accent (their gradient when they picked one); gold in the plain look.
    function kit.Accent(parent, layer)
        if not kit.styled then
            return plainFill(parent, layer, GOLD[1], GOLD[2], GOLD[3], 0.15)
        end
        local t = parent:CreateTexture(nil, layer)
        t:SetTexture(WHITE_TEXTURE)
        kit.accents[#kit.accents + 1] = t
        if kit.colors then
            kit.call("PaintAccent", t, PICKED_ALPHA)
        end
        return t
    end

    --- A thin line across.
    function kit.Rule(parent)
        if kit.styled then
            return kit.need("Rule", parent)
        end
        local t = plainFill(parent, "ARTWORK", 1, 1, 1, 0.1)
        t:SetHeight(1)
        return t
    end

    --- The faint light under the mouse for a row or a tile. Returns it and light(on).
    function kit.Hover(owner)
        local hover = plainFill(owner, "BORDER", 1, 1, 1, 0.06)
        hover:SetAllPoints()
        hover:Hide()
        if kit.styled then
            kit.call("Light", hover, false, true)
        end
        return hover,
            function(on)
                if not kit.Try("Light", hover, on) then
                    hover:SetShown(on)
                end
            end
    end

    --- A tooltip for a frame: lines() gives the title and the lines below it, or nil for none. Returns a
    --- function that writes them again if the tooltip shows now.
    function kit.Tip(owner, lines)
        local function show()
            Capture.Try("a tooltip", function()
                local all = lines()
                if not all then
                    return
                end
                GameTooltip:SetOwner(owner, "ANCHOR_TOP")
                GameTooltip:SetText(ns.Text.Display(all[1]), 1, 1, 1, 1, true)
                for i = 2, #all do
                    GameTooltip:AddLine(ns.Text.Display(all[i]), 0.9, 0.88, 0.82, true)
                end
                GameTooltip:Show()
            end)
        end
        owner:HookScript("OnEnter", show)
        tipLeaves(owner)
        return function()
            local ok, owned = Capture.Try("a tooltip", GameTooltip.IsOwned, GameTooltip, owner)
            if ok and owned then
                show()
            end
        end
    end
end

local function addButtons(kit)
    --- A button. kind: "main" for the window's main action, "danger" for the ones that delete or turn things
    --- off (red words in DaylightUI's look). It is at least `width` wide, wider when its text needs it.
    function kit.Button(parent, label, onClick, kind, width)
        local button
        width = width or 96
        if kit.styled then
            button = kit.need("Button", parent, label, BUTTON_HEIGHT)
            if type(button.text) ~= "table" then
                refuse("Button", "it has no text") -- SetLabel and the red words need it
            end
            if kind == "main" then
                kit.call("MainButton", button, true)
            elseif kind == "danger" then
                kit.inkOf[button] = { region = button.text, key = "BAD" }
                kit.texts[#kit.texts + 1] = kit.inkOf[button]
            end
            kit.fitOf[button] = function()
                local wide = Look.Measure(button.text, "GetStringWidth", 0)
                if kit.asks[button] then
                    -- As wide as the wider label, so that it does not move between the two clicks.
                    local now = button.text:GetText()
                    for _, words in ipairs(kit.asks[button]) do
                        button.text:SetText(words)
                        wide = math.max(wide, Look.Measure(button.text, "GetStringWidth", 0))
                    end
                    button.text:SetText(now)
                end
                button:SetWidth(math.max(width, math.ceil(wide + 2 * BUTTON_PAD)))
            end
            kit.fits[#kit.fits + 1] = kit.fitOf[button]
        else
            button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
            button:SetText(label)
        end
        button:SetSize(width, BUTTON_HEIGHT)
        button:SetScript("OnClick", function()
            onClick()
        end)
        return button
    end

    function kit.SetLabel(button, label)
        if kit.styled then
            button.text:SetText(label) -- a font string: DaylightUI's button has no SetText of its own
            kit.fitOf[button]()
        else
            button:SetText(label)
        end
    end

    --- A danger button that asks for a second click: { button, armed, Click(), Disarm() }. opts: label, ask (the
    --- words while it waits), run, width, changed(armed) (called after each change). It forgets the first click
    --- after 3 seconds and when it hides. A second click at once is a double click and does nothing.
    function kit.Confirm(parent, opts)
        local entry = { armed = false }
        local timer, since
        local function tint()
            local ink = kit.inkOf[entry.button]
            if ink and kit.colors then
                local c = kit.colors[ink.key]
                ink.region:SetTextColor(c[1], c[2], c[3], 1)
            end
        end
        local function arm(on)
            entry.armed = on
            if timer then
                timer:Cancel()
                timer = nil
            end
            if on then
                since = GetTime()
                timer = C_Timer.NewTimer(CONFIRM_SECONDS, entry.Disarm)
            end
            if kit.styled then
                kit.inkOf[entry.button].key = on and "WARN" or "BAD"
                kit.SetLabel(entry.button, on and opts.ask or opts.label)
                tint()
            else
                kit.SetLabel(entry.button, on and AMBER .. opts.ask .. "|r" or opts.label)
            end
            if opts.changed then
                opts.changed(on)
            end
        end
        function entry.Disarm()
            if entry.armed then
                arm(false)
            end
        end
        function entry.Click()
            if not entry.armed then
                arm(true)
            elseif GetTime() - since >= CONFIRM_GUARD then
                arm(false)
                opts.run()
            end
        end
        local button = kit.Button(parent, opts.label, function()
            entry.Click()
        end, "danger", opts.width)
        entry.button = button
        if kit.styled then
            kit.asks[button] = { opts.label, opts.ask }
            kit.fitOf[button]()
            -- DaylightUI may paint the words in its own color when the mouse comes or goes.
            button:HookScript("OnEnter", tint)
            button:HookScript("OnLeave", tint)
        end
        button:HookScript("OnHide", function()
            entry.Disarm()
        end)
        return entry
    end

    -- The plain look's reset arrow: most of a circle with a head, drawn with lines, so no file can be missing.
    local function plainReset(parent, tip, onClick)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(RESET_SIZE, RESET_SIZE)
        b.lines = {}
        local function line(x1, y1, x2, y2)
            local l = b:CreateLine(nil, "ARTWORK")
            l:SetThickness(1.5)
            l:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
            l:SetStartPoint("CENTER", b, x1, y1)
            l:SetEndPoint("CENTER", b, x2, y2)
            b.lines[#b.lines + 1] = l
        end
        local parts, radius = 9, 5
        local x, y = nil, nil
        for i = 0, parts do -- from the top right, over the bottom, to the top left
            local angle = math.rad(50 - i * 280 / parts)
            local nextX, nextY = radius * math.cos(angle), radius * math.sin(angle)
            if x then
                line(x, y, nextX, nextY)
            end
            x, y = nextX, nextY
        end
        line(x, y, x - 3.5, y + 0.5)
        line(x, y, x + 0.5, y - 3.5)
        b:SetAlpha(0.7)
        b:SetScript("OnEnter", function(self)
            self:SetAlpha(1)
        end)
        b:SetScript("OnLeave", function(self)
            self:SetAlpha(0.7)
        end)
        b:SetScript("OnClick", function()
            onClick()
        end)
        kit.Tip(b, function()
            return { tip() }
        end)
        return b
    end

    --- The round arrow of a changed setting: { button, on, Set(on) }, hidden until Set(true). tip() gives its
    --- tooltip's title and line.
    function kit.Reset(parent, tip, onClick)
        local button
        if kit.styled then
            button = kit.need("IconButton", parent, "ui-reset.png", function()
                -- The tooltip comes a moment after the mouse, and a click may have hidden the arrow by then.
                if button and button:IsShown() then
                    return tip()
                end
            end, function()
                onClick()
            end)
            if type(button.HookScript) ~= "function" then
                refuse("IconButton", "it is no button")
            end
            tipLeaves(button)
        else
            button = plainReset(parent, tip, onClick)
        end
        button:Hide()
        return stateful(button, "IconButton", function(on)
            button:SetShown(on)
        end)
    end

    -- A plain choice: words on a faint fill, gold when picked.
    local function plainChoice(parent, label, size, height, pad)
        local b = CreateFrame("Button", nil, parent)
        b.text = kit.Text(b, size, "TEXT")
        b.text:SetPoint("CENTER")
        b.text:SetText(label)
        b:SetSize(Look.Measure(b.text, "GetStringWidth", 40) + 2 * pad, height)
        return b
    end

    --- A small choice that fills when picked: { button, on, Set(on) }.
    function kit.Chip(parent, label, onClick)
        local chip, entry
        if kit.styled then
            chip = kit.need("Chip", parent, label)
            if type(chip.SetOn) ~= "function" or type(chip.FitWidth) ~= "function" then
                refuse("Chip", "it has no SetOn or FitWidth")
            end
            chip.FitWidth()
            kit.fits[#kit.fits + 1] = chip.FitWidth
            entry = stateful(chip, "Chip", function(on)
                chip.SetOn(on)
            end)
        else
            chip = plainChoice(parent, label, "sm", CHIP_HEIGHT, CHIP_PAD)
            plainFill(chip, "BACKGROUND", 1, 1, 1, 0.06):SetAllPoints()
            chip.picked = plainFill(chip, "BORDER", GOLD[1], GOLD[2], GOLD[3], 0.3)
            chip.picked:SetAllPoints()
            chip.picked:Hide()
            entry = stateful(chip, "Chip", function(on)
                chip.picked:SetShown(on)
            end)
        end
        chip:SetScript("OnClick", function()
            onClick()
        end)
        return entry
    end

    --- A page or a tab: words with a line under the picked one. { button, on, Set(on) }.
    function kit.Tab(parent, label, onClick)
        local tab, entry
        if kit.styled then
            tab = kit.need("Tab", parent, label)
            if type(tab.Pick) ~= "function" or type(tab.FitWidth) ~= "function" then
                refuse("Tab", "it has no Pick or FitWidth")
            end
            local function fit()
                tab.FitWidth(2 * TAB_PAD)
            end
            fit()
            tab:SetHeight(TAB_HEIGHT)
            kit.fits[#kit.fits + 1] = fit
            entry = stateful(tab, "Tab", function(on)
                tab.Pick(on)
            end)
        else
            tab = plainChoice(parent, label, "base", TAB_HEIGHT, TAB_PAD)
            local line = plainFill(tab, "ARTWORK", GOLD[1], GOLD[2], GOLD[3], 0.9)
            line:SetPoint("BOTTOMLEFT")
            line:SetPoint("BOTTOMRIGHT")
            line:SetHeight(2)
            line:Hide()
            tab.picked = line
            entry = stateful(tab, "Tab", function(on)
                line:SetShown(on)
                local c = on and PLAIN.TITLE or PLAIN.LABEL
                tab.text:SetTextColor(c[1], c[2], c[3], 1)
            end)
        end
        tab:SetScript("OnClick", function()
            onClick()
        end)
        return entry
    end

    --- An on/off switch: { button, on, Set(on) }. It only shows what it is told.
    function kit.Switch(parent, onClick)
        local switch, entry
        if kit.styled then
            switch = kit.need("Switch", parent)
            if type(switch.SetOn) ~= "function" then
                refuse("Switch", "it has no SetOn")
            end
            entry = stateful(switch, "Switch", function(on)
                switch.SetOn(on)
            end)
        else
            switch = CreateFrame("Button", nil, parent)
            switch:SetSize(34, 18)
            local track = plainFill(switch, "BACKGROUND", 1, 1, 1, 0.12)
            track:SetAllPoints()
            local knob = plainFill(switch, "ARTWORK", 0.9, 0.88, 0.82, 1)
            knob:SetSize(14, 14)
            entry = stateful(switch, "Switch", function(on)
                if on then
                    track:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.6)
                else
                    track:SetColorTexture(1, 1, 1, 0.12)
                end
                knob:ClearAllPoints()
                knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
            end)
        end
        switch:SetScript("OnClick", function()
            onClick()
        end)
        return entry
    end
end

-- ---------------------------------------------------------------------------------------------
-- Scrolling and text boxes
-- ---------------------------------------------------------------------------------------------

local function addScroll(kit)
    --- A scroll pill beside `area`, or nil in the plain look. opts as API.Scroll takes them.
    function kit.Scroll(area, opts)
        if not kit.styled then
            return nil
        end
        opts.x, opts.wheel = SCROLL_GAP, false
        return kit.need("Scroll", area, opts)
    end

    --- A wheel notch: DaylightUI's scroll pill glides there; without one, or when it fails, `direct`
    --- scrolls at once.
    function kit.Wheel(bar, delta, direct)
        if bar then
            local ok, err = pcall(function()
                bar.Wheel(delta)
            end)
            if ok then
                return
            end
            Look.NoteFailure({ call = "API.Scroll", why = Capture.Readable(err) or "it raised an error" })
        end
        direct()
    end

    --- The wheel for a ScrollFrame, with its pill. Returns the pill, or nil.
    function kit.ScrollWheel(scroll)
        local bar = kit.Scroll(scroll, { step = WHEEL_UNITS })
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            kit.Wheel(bar, delta, function()
                local value = self:GetVerticalScroll() - delta * WHEEL_UNITS
                self:SetVerticalScroll(math.max(0, math.min(value, self:GetVerticalScrollRange())))
            end)
        end)
        return bar
    end
end

-- The plain look's one-line text box: a dark fill, and the hint while it is empty.
local function plainInput(kit, parent, opts)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetAutoFocus(false)
    box:SetFont(STANDARD_TEXT_FONT, SIZES.base, "")
    box:SetTextColor(PLAIN.TEXT[1], PLAIN.TEXT[2], PLAIN.TEXT[3], 1)
    box:SetTextInsets(8, 8, 0, 0)
    if opts.maxLetters then
        box:SetMaxLetters(opts.maxLetters)
    end
    plainFill(box, "BACKGROUND", 0, 0, 0, 0.4):SetAllPoints()
    box.hint = kit.Text(box, "base", "OFF")
    box.hint:SetPoint("LEFT", 8, 0)
    box.hint:SetPoint("RIGHT", -8, 0)
    box.hint:SetJustifyH("LEFT")
    box.hint:SetWordWrap(false)
    box.hint:SetText(opts.hint)
    box:SetScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        self.hint:SetShown(text == "")
        opts.onChange(text)
    end)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    box:SetScript("OnEscapePressed", function(self)
        if opts.search and (self:GetText() or "") ~= "" then
            self:SetText("")
        else
            self:ClearFocus()
        end
    end)
    return box
end

local function addBoxes(kit)
    --- A one-line text box. opts: search (Escape empties it first), hint, maxLetters, onChange(text). Escape
    --- closes the window, unless it only emptied a search. Its own scripts are the look's: add to them with
    --- HookScript.
    function kit.Input(parent, opts)
        local box
        if kit.styled then
            box = kit.need("Input", parent, opts)
            if type(box.HookScript) ~= "function" then
                refuse("Input", "it is no text box")
            end
        else
            box = plainInput(kit, parent, opts)
        end
        box:SetHeight(BUTTON_HEIGHT)
        box:HookScript("OnEscapePressed", function(self)
            -- Both looks keep the focus when Escape only emptied the box.
            if not self:HasFocus() then
                ns.Window.Escape()
            end
        end)
        return box
    end

    --- A read-only box of text to read and to copy from: { scroll, edit, back, bar } with
    ---   Set(text, color, keep)  the text, already through Text.Display. color(text, colors) adds color codes;
    ---                           they show only while the box has no focus, so no copy can hold one. keep: stay
    ---                           where the reader scrolled to
    ---   Select()                focuses the box and selects all, for the copy keys
    ---   SetWidth(width)
    ---   selecting               true from Select() until the focus goes
    ---   onLost(copied)          called when the focus went, with true after the copy keys
    function kit.TextBox(parent)
        local box = { text = "", selecting = false, colors = ns.Highlight.DARK }
        local scroll = CreateFrame("ScrollFrame", nil, parent)
        local edit = CreateFrame("EditBox", nil, scroll)
        box.scroll, box.edit = scroll, edit
        if kit.styled then
            box.back = scroll:CreateTexture(nil, "BACKGROUND")
            box.back:SetTexture(WHITE_TEXTURE)
        else
            box.back = plainFill(scroll, "BACKGROUND", 0, 0, 0, 0.35)
        end
        box.back:SetAllPoints()

        local function draw()
            local text = box.text
            if text ~= "" and box.color and not edit:HasFocus() then
                local ok, colored = Capture.Try("the report's colors", box.color, text, box.colors)
                text = ok and colored or text
            end
            edit:SetText(text)
        end
        function box.Set(text, color, keep)
            if box.text ~= text or box.color ~= color then
                box.text, box.color = text, color
                draw()
            end
            if not keep then
                edit:SetCursorPosition(0)
                scroll:SetVerticalScroll(0)
            end
        end
        function box.Select()
            box.selecting = true
            edit:SetCursorPosition(0)
            scroll:SetVerticalScroll(0)
            edit:SetFocus()
            edit:HighlightText()
        end
        function box.SetWidth(width)
            edit:SetWidth(math.max(1, width - 8))
        end

        edit:SetMultiLine(true)
        edit:SetAutoFocus(false)
        edit:SetFont(STANDARD_TEXT_FONT, 11, "")
        edit:SetTextColor(0.88, 0.86, 0.8, 1)
        edit:SetTextInsets(6, 6, 6, 6)
        -- The box has the keys while it has focus, so Escape there closes the dialog or the window itself.
        edit:SetScript("OnEscapePressed", function(self)
            self:ClearFocus()
            ns.Window.Escape()
        end)
        edit:SetScript("OnEditFocusGained", draw)
        edit:SetScript("OnEditFocusLost", function()
            local copied = box.copied == true
            box.selecting, box.copied = false, nil
            draw()
            if box.onLost then
                box.onLost(copied)
            end
        end)
        edit:SetScript("OnTextChanged", function(self, userInput)
            if userInput then
                self:SetText(box.text) -- read-only
                if box.selecting then
                    self:HighlightText() -- the stray key took the selection away
                end
            end
        end)
        edit:SetScript("OnKeyDown", function(self, key)
            if key == "C" and box.selecting and Look.CopyKeyDown() then
                local text = box.text
                C_Timer.After(COPIED_SECONDS, function()
                    if box.selecting and box.text == text then
                        box.copied = true
                        self:ClearFocus()
                    end
                end)
            end
        end)
        scroll:SetScrollChild(edit)
        box.bar = kit.ScrollWheel(scroll)

        if kit.styled then
            kit.painters[#kit.painters + 1] = function(colors, card, light)
                -- Solid, though the window may be see-through: the text must not depend on what is behind it.
                box.back:SetVertexColor(card[1], card[2], card[3], 1)
                local text = readableOn(colors.TEXT, card)
                edit:SetTextColor(text[1], text[2], text[3], 1)
                box.colors = {}
                for kind, color in pairs(light and ns.Highlight.LIGHT or ns.Highlight.DARK) do
                    box.colors[kind] = readableOn(color, card)
                end
                -- DaylightUI's font, or the client's own when that file does not load (an EditBox without a
                -- font raises errors).
                local file = kit.call("Font")
                if type(file) ~= "string" then
                    refuse("Font", "it returned no font")
                end
                local ok, loaded = Capture.Try("the report's font", edit.SetFont, edit, file, SIZES.base, "")
                if not ok or loaded == false then
                    edit:SetFont(STANDARD_TEXT_FONT, SIZES.base, "")
                end
                draw()
            end
        end
        return box
    end
end

-- ---------------------------------------------------------------------------------------------
-- Painting
-- ---------------------------------------------------------------------------------------------

-- Paints everything we color ourselves in the player's style now. DaylightUI repaints its own
-- shell, fonts, buttons and scroll pills. Reads every color before it changes anything.
local function addPaint(kit)
    --- paint(colors, card, light) runs on each Paint(): colors by API.Colors()'s names, card the fill of cards
    --- { r, g, b }, light when that is a light one. In the plain look it runs once, now.
    function kit.OnPaint(paint)
        if kit.styled then
            kit.painters[#kit.painters + 1] = paint
        else
            paint(PLAIN, nil, false)
        end
    end

    --- Raises when DaylightUI fails. Does nothing in the plain look.
    function kit.Paint()
        if not kit.styled then
            return
        end
        local ink, cards = kit.need("Colors"), kit.need("CardColors")
        local colors = {}
        for _, key in ipairs(KEYS) do
            colors[key] = pick("Colors", ink, key)
        end
        local card = pick("CardColors", cards, "card")
        kit.colors = colors
        for _, entry in ipairs(kit.texts) do
            local c = colors[entry.key]
            entry.region:SetTextColor(c[1], c[2], c[3], 1)
        end
        local light = contrast(BLACK, card) > contrast(WHITE, card)
        for _, paint in ipairs(kit.painters) do
            paint(colors, card, light)
        end
        for _, region in ipairs(kit.accents) do
            kit.call("PaintAccent", region, PICKED_ALPHA)
        end
        for _, fit in ipairs(kit.fits) do
            fit() -- the font or the text scale may have changed
        end
    end

    --- Paint() for after the window is built: a failure is noted, the colors stay as they were, and the next
    --- opening tries again (kit.stale).
    function kit.Repaint()
        local ok, err = pcall(kit.Paint)
        kit.stale = not ok
        if not ok then
            Look.NoteFailure(err)
        end
    end
end

--- A new kit: with DaylightUI's API in its look, with nil in the plain one.
function Look.Kit(API)
    local kit = newKit(API)
    addTexts(kit)
    addButtons(kit)
    addScroll(kit)
    addBoxes(kit)
    addPaint(kit)
    return kit
end
