-- A small fake of DaylightUI for the specs, written from the contracts in its public API.md (API 1.33).
-- It is our own code: nothing is copied from DaylightUI. It records what a plugin asks for, so a spec
-- can check the calls without the game.
--
--   local Daylight = dofile("tests/stubs/daylightui.lua")
--   local session = Harness.new()
--   local dui = Daylight.install(session)            -- before session:load("Lustre")
--   local ns = session:load("Lustre")
--   dui.fake.login()                                  -- turns the registered modules on, fires Login
--
-- opts: major, minor = the API version (1, 33); noAPI = true leaves DaylightUI.API out; noGradients =
-- true leaves out the internal DaylightUI.Gradients; noMedia = true leaves out LibSharedMedia, which
-- DaylightUI embeds; saved = { Lustre = { swatches = false } } seeds saved module settings;
-- general = { accent = "..." } seeds DaylightUI's own settings; noSettings = true leaves out the calls
-- that read and save its options rows; noStyle = true leaves out the internals DaylightUI.Style, Pixel and
-- APIReport; meters = the list API.MeterWindows gives.
--
-- dui.fake holds the records:
--   plugins[name], modules[name], pluginOrder, palettes[id], paletteOrder
--   calls = every me.* call in order: { plugin, method, key, spec }
--   accents, barMotions, windowMotions, glowStyles = by "Plugin:key"
--   hooks = { tbl, name, fn, kind, owner }, chat = lines DaylightUI would say
--   groups = cards from me.AddOptionsGroup: { plugin, page, group }; menu = the last API.Menu call
--   addScope(scope, db) = one of DaylightUI's own modules, switched on; addRow(scope, row) = one of its
--     options rows: { path, type, choices = { keys }, words = { key = shown word }, min, max, default,
--     invert, hidden, disabled, locked } (the last three true, or a function given a getter);
--     refuse["scope.path"] = a reason to refuse that write
--   switches = every API.Switch, with the state it shows in .on
--   movers, fades, casters, bottomRoom, addInfoPanel() = what the Info Bar uses; each is explained where it is made
--   writes = every me.SetSetting and me.ResetSetting: { scope, path, value, ok, why }
--   shellStyles["Plugin:key"], painters = { kind, fn, owns, owner, dead }, held = live me.Override handles
--   paint(kind, frame, parts, info) = DaylightUI painted a frame: every live painter of its kind runs
--   frames[kind] = list of { frame, parts, info }: painted when a painter starts, as in DaylightUI
--   lookHooks(all) = how many hooks our looks have now, or ever had
--   repaints[kind] = how often DaylightUI put its own look back; styleRepaints = whole-look repaints asked
--     (also by DaylightUI.NotifyStyleChanged, an internal)
--   threat(kind, frame, level) = a frame's threat changed; a new FrameThreat listener hears those that last
--   login(), fire(event, ...), playerSets(scope, path, value), byMethod(method) -> list of calls
--   openPage(id), closeWindow() = the options window at one of our pages: only then Undo keeps its list
--   sounds = the soft sounds heard, "click" or "toggle": the game's click of the menus is one of them, and none is
--     heard while fake.noClicks is true; iconButtons = every API.IconButton: { button, file, tip, desc }
--   icons[texture] = the file of an API.Icon. It has a texture only with the option pictures = true. Without, it is
--     as with a DaylightUI that no longer has the file
--   noUndo = true (an option) leaves out the internal DaylightUI.Options and OptionsPanel
local Daylight = {}

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for k, v in pairs(value) do
        out[k] = copy(v)
    end
    return out
end

local function getPath(tbl, path)
    for part in string.gmatch(path, "[^.]+") do
        if type(tbl) ~= "table" then
            return nil
        end
        tbl = tbl[tonumber(part) or part]
    end
    return tbl
end

local function setPath(tbl, path, value)
    local parts = {}
    for part in string.gmatch(path, "[^.]+") do
        parts[#parts + 1] = part
    end
    for i = 1, #parts - 1 do
        if type(tbl[parts[i]]) ~= "table" then
            tbl[parts[i]] = {}
        end
        tbl = tbl[parts[i]]
    end
    tbl[parts[#parts]] = value
end

local function isText(value)
    return type(value) == "string" and value ~= ""
end

-- The libraries DaylightUI embeds, from the unmodified, test-only copies in tests/vendor.
local function loadMedia(env)
    local root = "tests/vendor/"
    for _, file in ipairs({
        "LibStub/LibStub.lua",
        "CallbackHandler-1.0/CallbackHandler-1.0.lua",
        "LibSharedMedia-3.0/LibSharedMedia-3.0.lua",
    }) do
        local chunk = assert(loadfile(root .. file))
        setfenv(chunk, env)
        chunk("DaylightUI", {})
    end
end

-- The frame helpers of API.md's "Look like Daylight UI", as bare stub frames that keep their arguments.
local function addLook(API, env, fake, pictures)
    local CreateFrame = env.CreateFrame
    fake.sounds, fake.icons, fake.iconButtons = {}, {}, {}
    -- Soft sounds, once each however they are asked for. The game's own click turns into one (Sound.lua).
    local function sound(name)
        if not fake.noClicks then
            fake.sounds[#fake.sounds + 1] = name
        end
    end
    env.SOUNDKIT = setmetatable({ IG_MAINMENU_OPTION = 852 }, getmetatable(env.SOUNDKIT))
    local play = env.PlaySound
    env.PlaySound = function(kit, ...)
        if kit == 852 then
            sound("click")
        end
        return play(kit, ...)
    end
    -- As in the real one the sound is the button's PostClick: Session:script(button, "OnClick") makes none.
    local function audible(button, name)
        button:SetScript("PostClick", function()
            sound(name)
        end)
        local click = button.Click
        function button.Click(self, ...)
            click(self, ...)
            if self:IsEnabled() then
                self:GetScript("PostClick")(self, ...)
            end
        end
    end
    fake.skins, fake.buttons, fake.texts, fake.switches = {}, {}, {}, {}
    local windows = {}
    API.LINE = 2
    API.Speed = { FAST = 0.12, NORMAL = 0.2, SLOW = 0.4 }

    function API.Skin(frame, opts)
        fake.skins[#fake.skins + 1] = { frame = frame, opts = opts }
        if opts and opts.window then
            windows[frame] = true
        end
        return frame
    end
    local SIZES = { tiny = true, small = true, body = true, head = true, title = true }
    function API.Text(parent, size, justify)
        -- DaylightUI falls back to "body" without a word; here a wrong size fails the spec.
        assert(size == nil or SIZES[size], "API.Text has no size " .. tostring(size))
        local text = parent:CreateFontString(nil, "OVERLAY")
        text:SetFont(API.Font(), 13, "")
        text:SetJustifyH(justify or "LEFT")
        -- As in DaylightUI, a text follows the window font only when a frame above it was already
        -- skinned as a window when the text was made; a later skin does not change it.
        local inWindow, above = false, parent
        while above and not inWindow do
            inWindow, above = windows[above] == true, above:GetParent()
        end
        fake.texts[#fake.texts + 1] = { text = text, size = size, inWindow = inWindow }
        return text
    end
    function API.Button(parent, label, height)
        local button = CreateFrame("Button", nil, parent)
        button:SetHeight(height or 24)
        button.text = button:CreateFontString(nil, "OVERLAY")
        button.text:SetFont(API.Font(), 12, "")
        button.text:SetText(label)
        fake.buttons[#fake.buttons + 1] = button
        audible(button, "click")
        return button
    end
    -- A bare icon as a button (1.18). tip is its name, or a function that gives it; desc a line under it. Its tooltip
    -- comes after the mouse rested on it for 0.3 seconds.
    function API.IconButton(parent, file, tip, onClick, size, desc)
        assert(type(file) == "string" and tip ~= nil, "API.IconButton needs a file and a name")
        local button = CreateFrame("Button", nil, parent)
        button:SetSize(size or 20, size or 20)
        button.icon = button:CreateTexture(nil, "ARTWORK")
        button.icon:SetSize(14, 14)
        button.icon:SetPoint("CENTER", button, "CENTER", 0, 0)
        function button.SetIcon(name)
            button.file = name
            button.icon:SetTexture("Interface\\AddOns\\DaylightUI\\Media\\" .. name)
        end
        button.SetIcon(file)
        function button.SetOff(on)
            button.off = on == true
        end
        function button.SetLit(on)
            button.lit = on == true
        end
        button:SetScript("OnEnter", function() end)
        button:SetScript("OnLeave", function() end)
        button:SetScript("OnClick", function(self, which)
            if onClick and not button.off then
                onClick(self, which)
            end
        end)
        audible(button, "click")
        fake.iconButtons[#fake.iconButtons + 1] = { button = button, file = file, tip = tip, desc = desc }
        return button
    end
    -- A tab: the caller sizes and places it and sets OnClick; Pick shows the state, SetOff dims it.
    function API.Tab(parent, label)
        local tab = CreateFrame("Button", nil, parent)
        tab.text = API.Text(tab, "body", "CENTER")
        tab.text:SetText(label or "")
        function tab.Pick(on)
            tab.picked = on and true or nil
        end
        function tab.SetOff(on)
            tab.off = on and true or nil
            tab:SetEnabled(not on)
        end
        return tab
    end
    -- A choice that fills while it is picked. The caller sets OnClick.
    function API.Chip(parent, label)
        local chip = CreateFrame("Button", nil, parent)
        chip:SetHeight(20)
        chip.text = API.Text(chip, "small", "CENTER")
        chip.text:SetText(label or "")
        function chip.SetOn(on)
            chip.on = on and true or nil
        end
        function chip.FitWidth()
            chip:SetWidth(chip.text:GetStringWidth() + 20)
        end
        chip.FitWidth()
        return chip
    end
    -- The one button of a window that goes on.
    function API.MainButton(button, on)
        button.main = on == true
    end
    function API.Close(parent, onClick, size)
        local button = CreateFrame("Button", nil, parent)
        button:SetSize(size or 20, size or 20)
        button:SetScript("OnClick", function(self)
            if onClick then
                onClick(self)
            end
        end)
        return button
    end
    function API.Scroll(scrollFrame, opts)
        local bar = CreateFrame("Frame", nil, scrollFrame:GetParent())
        bar.opts = opts
        bar.Update = function() end
        return bar
    end
    -- A button; the caller sets OnClick and shows the state with SetOn.
    function API.Switch(parent)
        local switch = CreateFrame("Button", nil, parent)
        switch:SetSize(34, 18)
        switch.SetOn = function(on)
            switch.on = on
        end
        fake.switches[#fake.switches + 1] = switch
        audible(switch, "toggle")
        return switch
    end
    -- A StatusBar with the player's fill, from 0 to 1.
    function API.Bar(parent)
        local bar = CreateFrame("StatusBar", nil, parent)
        bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        bar:SetMinMaxValues(0, 1)
        return bar
    end
    function API.ProgressBar(parent, height)
        local bar = API.Bar(parent)
        bar:SetHeight(height or 6)
        return bar
    end
    function API.BarAccent(bar, alpha)
        bar:SetAlpha(alpha or 1)
    end
    -- A box to type in: opts = { search, hint, numeric, onChange }. Session:type types into it.
    function API.Input(parent, inputOpts)
        local box = CreateFrame("EditBox", nil, parent)
        box.opts = inputOpts or {}
        fake.inputs = fake.inputs or {}
        fake.inputs[#fake.inputs + 1] = box
        box:SetScript("OnTextChanged", function(self, byPlayer)
            if box.opts.onChange and byPlayer then
                box.opts.onChange(self:GetText())
            end
        end)
        return box
    end
    function API.IsUnlocked()
        return fake.unlocked == true
    end
    -- fake.tooltipStyle = "simple", or false for tooltips that are off; "rich" until a spec sets it.
    function API.TooltipStyle()
        if fake.tooltipStyle == nil then
            return "rich"
        end
        return fake.tooltipStyle or nil
    end
    -- One secure button for the rows of a window. fake.casters holds each: its spec, and as in DaylightUI its button
    -- (made at the first Over, with the row it lies on). It takes nothing in a fight, and lets go when one starts.
    -- While it is dragged, Hide only forgets the row and the button stays shown. It is never hidden in its OnDragStop;
    -- a second later it goes by itself, unless it has a row again or the pointer is still on it (button._mouseOver).
    function API.Caster(spec)
        if type(spec) ~= "table" or type(spec.name) ~= "string" then
            return nil
        end
        local caster = { spec = spec }
        fake.casters[#fake.casters + 1] = caster
        local function make()
            local button = CreateFrame("Button", spec.name, env.UIParent, "SecureActionButtonTemplate")
            button:RegisterForDrag("LeftButton")
            button._protected = true
            local hide = button.Hide
            function button.Hide(self)
                assert(not self.stopping, "the caster's button was hidden inside its OnDragStop")
                hide(self)
            end
            local function tell(name, row, ...)
                if row and spec[name] then
                    spec[name](row, ...)
                end
            end
            button:SetScript("OnEnter", function(self)
                tell("enter", self.row)
            end)
            button:SetScript("OnLeave", function(self)
                if env.InCombatLockdown() then
                    tell("leave", self.row)
                else
                    caster.Hide()
                end
            end)
            button:SetScript("OnDragStart", function(self)
                if self.row then
                    self.dragging, self.dragRow = true, self.row
                    tell("drag", self.row)
                end
            end)
            button:SetScript("OnDragStop", function(self)
                local from = self.dragRow
                self.dragging, self.dragRow, self.stopping = nil, nil, true
                tell("drop", from)
                self.stopping = nil
                if not self.row then
                    env.C_Timer.After(1, function()
                        if not (self.row or self.dragging or env.InCombatLockdown() or self:IsMouseOver()) then
                            self:Hide()
                        end
                    end)
                end
            end)
            button:SetScript("PostClick", function(self, mouseButton)
                tell("post", self.row, mouseButton)
            end)
            return button
        end
        function caster.Over(row, attributes)
            local button = caster.button
            if env.InCombatLockdown() or button and button.dragging then
                return nil
            elseif not attributes then
                caster.Hide()
                return nil
            end
            button = button or make()
            caster.button = button
            button.row, button.attributes = row, attributes
            button:Show()
            return button
        end
        function caster.Hide(entering)
            local button = caster.button
            if not button then
                return
            end
            local row = button.row
            button.row = nil
            if entering then
                button.dragging = nil
            end
            if not button.dragging and (entering or not env.InCombatLockdown()) then
                button:Hide()
            end
            if row and spec.leave then
                spec.leave(row)
            end
        end
        local watcher = CreateFrame("Frame")
        watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
        watcher:SetScript("OnEvent", function()
            caster.Hide(true)
        end)
        return caster
    end
    function API.Icon(parent, file, size, color, layer)
        assert(type(file) == "string", "API.Icon needs a file name")
        local icon = parent:CreateTexture(nil, layer or "ARTWORK")
        icon:SetSize(size or 16, size or 16)
        if pictures then
            icon:SetTexture("Interface\\AddOns\\DaylightUI\\Media\\" .. file)
        end
        if color then
            icon:SetVertexColor(color[1], color[2], color[3], 1)
        end
        fake.icons[icon] = file
        return icon
    end
    function API.Rule(parent, vertical)
        local line = parent:CreateTexture(nil, "ARTWORK")
        line.vertical = vertical
        return line
    end
    function API.Light(texture, on)
        texture:SetShown(on == true)
    end
    function API.MotionOn()
        return fake.motion ~= false
    end
    -- fake.glows[frame] = the options of the lights that run round it now, or nil. As in the real one, a change of
    -- Motion effects alone (fake.motion) reaches no light that runs already.
    fake.glows = {}
    function API.GlowAround(frame, on, glow)
        if type(frame) ~= "table" or type(frame.CreateTexture) ~= "function" then
            return false
        end
        fake.glows[frame] = on ~= false and API.MotionOn() and (glow or {}) or nil
        return true
    end
    -- A plain frame of DaylightUI's, the same one each time.
    local holders = {}
    function API.Attach(frame)
        holders[frame] = holders[frame] or CreateFrame("Frame", nil, frame)
        return holders[frame]
    end
    function API.Parts(frame)
        for _, list in pairs(fake.frames) do
            for _, entry in ipairs(list) do
                if entry.frame == frame then
                    return entry.parts
                end
            end
        end
    end
    function API.PaintAccent(texture, alpha)
        local r, g, b = API.Accent()
        texture:SetVertexColor(r, g, b, alpha or 1)
        return true
    end
    function API.Fade(region, toAlpha)
        region:SetAlpha(toAlpha)
    end
    function API.Pop(region)
        region:SetAlpha(1)
    end
    function API.SlideIn(region)
        region:SetAlpha(1)
    end
    function API.Accent()
        return 0.9, 0.6, 0.3
    end
    function API.ClassColor()
        return 0.8, 0.8, 0.8
    end
    function API.Font()
        return "Fonts\\FRIZQT__.TTF"
    end
    function API.FontFile()
        return API.Font()
    end
    function API.Colors()
        return {
            TITLE = { 0.95, 0.9, 0.85 },
            VALUE = { 1, 1, 1 },
            TEXT = { 0.9, 0.9, 0.9 },
            LABEL = { 0.8, 0.7, 0.6 },
            OFF = { 0.45, 0.45, 0.45 },
            GOOD = { 0.4, 0.9, 0.4 },
            WARN = { 0.95, 0.75, 0.3 },
            BAD = { 0.9, 0.35, 0.3 },
            DAMAGE = { 0.9, 0.5, 0.3 },
            MONEY = { 0.95, 0.85, 0.4 },
        }
    end
    function API.CardColors()
        local out = {}
        for _, name in ipairs({
            "window",
            "sidebar",
            "list",
            "stage",
            "card",
            "cardEdge",
            "cardLit",
            "line",
            "control",
            "controlHover",
            "track",
        }) do
            out[name] = { 0.1, 0.1, 0.1, 1 }
        end
        return out
    end
end

-- The internals of DaylightUI that draw its borders (not in API.md), as far as Lustre's border styles touch
-- them (ADR-0107): plain data and recording functions of our own. A spec may replace any of them.
local function addStyle(DUI, fake)
    -- Work on the client's aura buttons waits until they are open, one run for each key.
    local waiting, order, watcher = {}, {}, nil
    function DUI.Restricted()
        local world = fake.world
        if world.combat then
            return true
        end
        for kind, on in pairs(world.restrictions) do
            if on == true and kind ~= 5 then -- (5 is chat)
                return true
            end
        end
        return false
    end
    function DUI.AfterRestrictions(fn, key)
        if not DUI.Restricted() then
            fn()
            return true
        end
        key = key or fn
        if not waiting[key] then
            order[#order + 1] = key
        end
        waiting[key] = fn
        if not watcher then
            watcher = fake.env.CreateFrame("Frame")
            watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
            watcher:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
            watcher:SetScript("OnEvent", function()
                if DUI.Restricted() then
                    return
                end
                local now, keys = waiting, order
                waiting, order = {}, {}
                for _, one in ipairs(keys) do
                    now[one]()
                end
            end)
        end
        return false
    end
    local Style = { BAND = { 0.3, 0.2, 0.1 }, BORDER = { 0, 0, 0 }, SHELL_STYLES = fake.shellStyles }
    DUI.Style = Style
    DUI.Pixel = {
        Px = function(_, n)
            return n
        end,
    }
    function Style.RestColorsOf()
        return Style.BORDER, Style.BAND, { 0, 0, 0 }, nil
    end
    function Style.RestColors(shell)
        return Style.RestColorsOf(fake.general, Style.IsHeavy(shell))
    end
    function Style.PickedShellStyle()
        local key = fake.general.shellStyle
        local spec = key and fake.shellStyles[key]
        if spec then
            return key, spec
        end
    end
    -- A window DaylightUI has marked (frame.window here), or a frame inside one.
    function Style.WindowSlotOf(frame)
        while frame do
            if frame.window then
                return "window"
            end
            frame = frame:GetParent()
        end
    end
    function Style.IsHeavy(shell)
        local own = shell and shell.opts and shell.opts.borderPx
        return fake.general.heavyBorder ~= false and (own == nil or Style.BorderPx(shell:GetParent()) >= 3)
    end
    function Style.ShellSweeps()
        return 1, nil, nil
    end
    function Style.Gradient(texture, orientation, ...)
        texture.swept = { orientation, ... }
    end
    function Style.LookOf()
        return { borderAlpha = 1 }
    end
    function Style.GetCut(frame)
        return frame.cut or 0
    end
    function Style.GetShell(frame)
        return frame.shell
    end
    -- All shells there are: fake.addShell(frame, opts) gives a frame one, as Style.Shell does.
    local shells = {}
    function Style.Shells()
        return pairs(shells)
    end
    function fake.addShell(frame, shellOpts)
        local shell = fake.env.CreateFrame("Frame", nil, frame)
        shell:SetAllPoints(frame)
        shell.opts = shellOpts or {}
        frame.shell, shells[shell] = shell, frame
        Style.LayoutShell(shell)
        return shell
    end
    -- A shell's own width (opts.borderPx: a number, or a function of General's), else General's.
    function Style.BorderPx(frame)
        local general = fake.general.borderPx or 8
        local own = frame and frame.shell and frame.shell.opts and frame.shell.opts.borderPx
        if type(own) == "function" then
            return own(general)
        end
        return own or general
    end
    -- The accent: opts.general.accentStops makes it a gradient.
    function Style.AccentPair()
        local stops = fake.general.accentStops
        if stops then
            return stops[1], stops[#stops]
        end
    end
    function Style.AccentStops()
        local stops = fake.general.accentStops
        return stops and #stops > 2 and stops or nil
    end
    -- What Lustre's Glass border asks for. A frame's slant is in frame.slant; no edge is split here.
    function Style.GetSlant(frame)
        return frame.slant
    end
    function Style.EdgePieces() end
    function Style.PlaceSoftRing() end
    function Style.PaintShellColors() end
    function Style.LayoutShell() end
    function Style.PaintJoin() end
    function Style.ShellColorsFromBoolean(shell, flag, border, band)
        shell.flagged = { flag = flag, border = border, band = band }
    end
    function Style.JoinBandFromBoolean() end
end

-- The internal DaylightUI.Options (Options/Registry.lua), as far as a plugin's page meets it: a page by its id, a row's
-- set, and Undo; and OptionsPanel.Current. write(scope, path, value, source) saves a setting, scopeTable(scope) gives the
-- live settings. Returns what hears of each change.
--
-- Undo: a list of steps, one for each action of the player's, kept only while the window is open. Undo.Run(page, item,
-- kind, fn, ...) runs fn as one action; an action inside another belongs to it. It runs fn plainly while the window is
-- closed, for a page DaylightUI does not know, and for a plugin that saves by itself. Undo.Peek drops every step whose
-- settings no longer hold what it wrote: so an action that writes one setting twice has no step. What is written into the
-- same settings without a word goes along (raw); into others, and the action gets no step at all.
--
-- One difference: here two actions at the same moment are two steps, because a spec's clock stands still.
local function addOptions(DUI, fake, write, scopeTable)
    local Options, Undo = {}, { MAX = 20 }
    DUI.Options, Options.Undo = Options, Undo
    local pages, current, steps, shadow, op = {}, nil, {}, nil, nil
    fake.undoSteps = steps

    local function same(a, b)
        if type(a) ~= "table" or type(b) ~= "table" then
            return a == b
        end
        for key, value in pairs(a) do
            if not same(value, b[key]) then
                return false
            end
        end
        for key in pairs(b) do
            if a[key] == nil then
                return false
            end
        end
        return true
    end
    local function eachScope(visit)
        visit("general", fake.general)
        for name, module in pairs(fake.modules) do
            if module.enabled and module.db then
                visit(name, module.db)
            end
        end
    end
    -- Makes the copy hold what is live; out gets what differed.
    local function mirror(was, live, out, scope, path)
        for key, value in pairs(live) do
            local at = path and path .. "." .. tostring(key) or tostring(key)
            if type(value) == "table" and type(was[key]) == "table" then
                mirror(was[key], value, out, scope, at)
            elseif not same(was[key], value) then
                out[#out + 1] = { scope = scope, path = at, old = was[key], new = copy(value) }
                was[key] = copy(value)
            end
        end
        for key, value in pairs(was) do
            if live[key] == nil then
                local at = path and path .. "." .. tostring(key) or tostring(key)
                out[#out + 1] = { scope = scope, path = at, old = value }
                was[key] = nil
            end
        end
    end
    local function sync()
        local out = {}
        eachScope(function(scope, live)
            shadow[scope] = shadow[scope] or copy(live)
            mirror(shadow[scope], live, out, scope)
        end)
        return out
    end
    local function changed()
        if Undo.onChange then
            Undo.onChange()
        end
    end

    function Options.GetPage(id)
        if pages[id] then
            return pages[id]
        end
        local name, short = string.match(tostring(id), "^([^.]+)%.(.+)$")
        for _, own in ipairs(name and fake.modules[name] and fake.modules[name].options.pages or {}) do
            if own.id == short then
                pages[id] = { id = id, scope = name, label = own.label, resetAll = own.resetAll }
                return pages[id]
            end
        end
    end
    -- A click of the player's on a plain row of a plugin's card: a toggle, a slider or a dropdown.
    function Options.Set(page, item, value)
        assert(type(item.key) == "string", "a row without a key saves nothing")
        return Undo.Run(page, item, nil, function()
            return write(page.scope, item.key, value, "player")
        end)
    end
    DUI.OptionsPanel = {
        Current = function()
            return current
        end,
    }

    function Undo.Open()
        if not shadow then
            shadow = {}
            sync()
        end
    end
    function Undo.Close()
        shadow = nil
    end
    function fake.openPage(id)
        current = assert(Options.GetPage(id), "no page " .. tostring(id)).id
        Undo.Open()
        return Options.GetPage(id)
    end
    function fake.closeWindow()
        Undo.Close()
    end

    local function heard(scope, path, source)
        if not shadow then
            return
        end
        shadow[scope] = shadow[scope] or {}
        local old, new = getPath(shadow[scope], path), getPath(scopeTable(scope), path)
        if same(old, new) then
            return
        end
        local change = { scope = scope, path = path, old = copy(old), new = copy(new) }
        setPath(shadow[scope], path, copy(new))
        if Undo.busy then
            return
        elseif op then
            op.changes[#op.changes + 1] = change
            op.scopes[scope] = true
        elseif source == "player" then
            steps[#steps + 1] = { page = Options.GetPage(current), changes = { change }, raw = {}, scopes = {} }
            changed()
        end
    end

    local function finish(outer, ok, ...)
        if not ok then
            fake.env.geterrorhandler()((...))
        end
        if outer then
            return
        end
        local step = op
        op = nil
        for _, raw in ipairs(shadow and step.kind and sync() or {}) do
            if step.scopes[raw.scope] then
                step.raw[#step.raw + 1] = raw
            else
                step.dead = true
            end
        end
        if #step.changes > 0 and not step.dead then
            steps[#steps + 1] = step
            if #steps > Undo.MAX then
                table.remove(steps, 1)
            end
            changed()
        end
    end
    function Undo.Run(page, item, kind, fn, ...)
        if not shadow or Undo.busy then
            return fn(...)
        elseif not op and (not page or Options.GetPage(page.id) ~= page) then
            return fn(...)
        end
        local outer = op
        if not outer then
            sync()
            op = { page = page, item = item, kind = kind, changes = {}, raw = {}, scopes = {} }
        end
        local results = { pcall(fn, ...) }
        finish(outer, unpack(results, 1, 2))
        if results[1] then
            return unpack(results, 2)
        end
    end

    local function fresh(step)
        for _, list in ipairs({ step.changes, step.raw }) do
            for _, one in ipairs(list) do
                if not same(getPath(shadow[one.scope], one.path), one.new) then
                    return false
                end
            end
        end
        return true
    end
    function Undo.Peek()
        if not shadow then
            return steps[#steps]
        end
        sync()
        while #steps > 0 and not fresh(steps[#steps]) do
            steps[#steps] = nil
        end
        return steps[#steps]
    end
    function Undo.Count()
        return #steps
    end
    function Undo.Back()
        local step = Undo.Peek()
        if not step or not shadow then
            return nil
        end
        steps[#steps] = nil
        Undo.busy = true
        for i = #step.raw, 1, -1 do
            setPath(scopeTable(step.raw[i].scope), step.raw[i].path, copy(step.raw[i].old))
        end
        for i = #step.changes, 1, -1 do
            write(step.changes[i].scope, step.changes[i].path, copy(step.changes[i].old), "player")
        end
        Undo.busy = false
        sync()
        changed()
        return step
    end
    return heard
end

--- Puts the fake into a session as the global DaylightUI and returns it.
-- Which file made a frame (ScriptRegion:GetSourceLocation): what the spec puts in frame.source.
local function addSource(env)
    local function sourced(frame)
        rawset(frame, "GetSourceLocation", function(self)
            return rawget(self, "source")
        end)
        return frame
    end
    local create = env.CreateFrame
    env.CreateFrame = function(...)
        return sourced(create(...))
    end
    sourced(env.UIParent)
    sourced(env.Minimap)
end

function Daylight.install(session, opts)
    opts = opts or {}
    local env = session.env
    addSource(env)
    local fake = {
        plugins = {},
        pluginOrder = {},
        modules = {},
        moduleOrder = {},
        palettes = {},
        paletteOrder = {},
        calls = {},
        accents = {},
        barMotions = {},
        windowMotions = {},
        glowStyles = {},
        hooks = {},
        chat = {},
        groups = {},
        rows = {},
        refuse = {},
        writes = {},
        refreshes = 0,
        rowReads = {}, -- how often API.SettingRows was asked, by scope
        pages = {}, -- DaylightUI's own option pages that a spec needs: [id] = true
        shellStyles = {},
        painters = {},
        frames = {},
        repaints = {},
        styleRepaints = 0,
        held = {},
        otherHolds = {},
        movers = {},
        fades = {},
        casters = {},
        scale = 1, -- DaylightUI's Scale setting, which every mover's frame takes
        bottomRoom = 0,
        saved = copy(opts.saved or {}),
        general = copy(opts.general or { accent = "daylight", gradients = { palette = "daylight", colors = {} } }),
        loggedIn = false,
        env = env,
        world = session.world,
    }
    local DUI = { fake = fake }
    env.DaylightUI = DUI
    function DUI.NotifyStyleChanged()
        fake.styleRepaints = fake.styleRepaints + 1
    end
    if not opts.noMedia then
        loadMedia(env)
    end

    local listeners = {}
    local function say(text)
        fake.chat[#fake.chat + 1] = text
    end

    function fake.fire(event, ...)
        for _, handle in ipairs(listeners[event] or {}) do
            if not handle.dead then
                handle.fn(...)
            end
        end
    end

    local threats = {} -- frame -> { kind, level }
    function fake.threat(kind, frame, level)
        threats[frame] = level and { kind, level } or nil
        fake.fire("FrameThreat", kind, frame, frame.unitToken, level)
    end

    local function scopeTable(scope)
        if scope == "general" then
            return fake.general
        end
        local module = fake.modules[scope]
        return module and module.enabled and module.db or nil
    end

    -- After a fight, or now. A later call with the same key takes the earlier one's place in the queue.
    local queue, places = {}, {}
    function DUI.AfterCombat(fn, key)
        if not env.InCombatLockdown() then
            fn()
            return true
        end
        local at = key and places[key] or #queue + 1
        queue[at] = fn
        if key then
            places[key] = at
        end
        return false
    end
    local waiter = env.CreateFrame("Frame")
    waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
    waiter:SetScript("OnEvent", function()
        local now = queue
        queue, places = {}, {}
        for _, fn in ipairs(now) do
            fn()
        end
    end)

    local undoHears
    -- Every change goes through here, as in DaylightUI: saved, the module told, SettingChanged fired. In a fight the
    -- module hears of it when the fight ends, once for each setting with the last value. SettingChanged fires at once.
    -- A change made while another one runs has the source of that one: also a hold.
    local running
    local function set(scope, path, value, source)
        local tbl = scopeTable(scope)
        if not tbl then
            return false
        end
        local hold, outer = source == "hold", running
        source = running or source
        running = source
        setPath(tbl, path, value)
        if undoHears then
            undoHears(scope, path, source)
        end
        local module = fake.modules[scope]
        if module and module.OnSettingChanged then
            DUI.AfterCombat(function()
                module:OnSettingChanged(path, value)
            end, "setting:" .. scope .. ":" .. path)
        end
        for _, handle in ipairs(fake.held) do -- whoever changes a held setting ends the hold on it
            if handle.scope == scope and not hold then
                handle.values[path] = nil
            end
        end
        fake.fire("SettingChanged", scope, path, value, source)
        running = outer
        return true
    end

    if not opts.noUndo then
        undoHears = addOptions(DUI, fake, set, scopeTable)
    end

    -- One of DaylightUI's own modules, as far as a plugin sees it: settings that can be read.
    function fake.addScope(scope, db)
        fake.modules[scope] = { name = scope, enabled = true, db = db or {} }
    end
    function fake.addRow(scope, row)
        fake.rows[scope] = fake.rows[scope] or {}
        table.insert(fake.rows[scope], row)
    end

    -- The player changing a row in the options window.
    function fake.playerSets(scope, path, value)
        return set(scope, path, value, "player")
    end

    function fake.byMethod(method)
        local out = {}
        for _, call in ipairs(fake.calls) do
            if call.method == method then
                out[#out + 1] = call
            end
        end
        return out
    end

    local function enable(module)
        local plugin = module.plugin and fake.plugins[module.plugin]
        if module.enabled or (plugin and plugin.off) then
            return
        end
        module.db = fake.saved[module.name] or {}
        fake.saved[module.name] = module.db
        local function fill(tbl, defaults) -- into the tables inside too, as DaylightUI does
            for key, value in pairs(defaults) do
                if tbl[key] == nil then
                    tbl[key] = copy(value)
                elseif type(value) == "table" and type(tbl[key]) == "table" then
                    fill(tbl[key], value)
                end
            end
        end
        fill(module.db, module.defaults or {})
        module.enabled = true
        if module.OnEnable then
            module:OnEnable(module.db)
        end
    end

    function fake.login()
        fake.loggedIn = true
        for _, name in ipairs(fake.moduleOrder) do
            enable(fake.modules[name])
        end
        fake.fire("Login")
    end

    -- Both work with "." and ":", as RegisterPlugin does in DaylightUI.
    function DUI.RegisterPlugin(name, spec, extra)
        if name == DUI then
            name, spec = spec, extra
        end
        assert(isText(name), "the plugin needs a name")
        assert(not fake.plugins[name], "there's a plugin called " .. name .. " already")
        local needs = spec and spec.needs or { 1, 0 }
        local plugin = { name = name, spec = spec, needs = needs }
        plugin.off = needs[1] ~= DUI.API.major or needs[2] > DUI.API.minor
        if plugin.off then
            say(name .. " needs another DaylightUI")
        end
        fake.plugins[name] = plugin
        fake.pluginOrder[#fake.pluginOrder + 1] = name
        return plugin
    end

    function DUI:RegisterModule(name, def)
        assert(self == DUI, "RegisterModule is called with a colon")
        assert(isText(name), "module name required")
        assert(not fake.modules[name], "module already registered: " .. name)
        def.name = name
        fake.modules[name] = def
        fake.moduleOrder[#fake.moduleOrder + 1] = name
        if fake.loggedIn then
            enable(def)
        end
        return def
    end

    -- What the switches on DaylightUI's own pages call. false for a scope that is not there.
    function DUI:Set(scope, path, value)
        assert(self == DUI, "Set is called with a colon")
        return set(scope, path, value)
    end

    function DUI:GetModule(name)
        assert(self == DUI, "GetModule is called with a colon")
        return fake.modules[name]
    end

    -- Puts a mover's frame on its spot, after a fight like DaylightUI. Offsets are in the screen's units.
    function fake.placeMover(key)
        local mover = fake.movers[key]
        DUI.AfterCombat(function()
            local frame = mover.frame
            frame:SetScale(fake.scale * mover.size)
            if mover.suspended then
                return
            end
            local spot = mover.at or mover.default
            if type(spot) == "function" then
                spot = spot()
            end
            local k = frame:GetEffectiveScale() / env.UIParent:GetEffectiveScale()
            local x, y = spot[4] or 0, spot[5] or 0
            if not mover.at then -- a frame never moved: the play area moves it in, a controller's bars lift it
                local side = string.find(spot[3], "LEFT") and 1 or string.find(spot[3], "RIGHT") and -1 or 0
                x = x + side * (fake.inset or 0)
                y = y + (string.find(spot[3], "BOTTOM") and fake.lift or 0)
            end
            frame:ClearAllPoints()
            frame:SetPoint(spot[1], spot[2], spot[3], x / k, y / k)
            mover.placed = mover.placed + 1
            fake.fire("FramePlaced", key)
        end, "mover:" .. key)
    end
    function fake.moverChanged() end -- tests/stubs/layouts.lua keeps what is saved of a mover
    -- The player drags a frame in unlock mode.
    function fake.moveFrame(key, ...)
        fake.movers[key].at = { ... }
        fake.placeMover(key)
    end
    -- The internal Movers, as far as the room at the bottom goes: fake.bottomRoom, and each value it was given.
    fake.rooms = {}
    DUI.Movers = {
        -- fake.inset: how far in the play area starts. fake.lift: how far a controller's bars lift a frame.
        Inset = function()
            return fake.inset or 0
        end,
        SetBottomRoom = function(px)
            assert(type(px) == "number", "SetBottomRoom needs a number")
            fake.bottomRoom = px
            fake.rooms[#fake.rooms + 1] = px
        end,
        BottomRoom = function()
            return fake.bottomRoom
        end,
        -- A mover's own entry, whose label DaylightUI's lists read each time; fake.handles[key] = its handle, once made.
        Get = function(key)
            return fake.movers[key]
        end,
        Handle = function(key)
            return fake.handles and fake.handles[key]
        end,
        Keys = function()
            local keys = {}
            for key in pairs(fake.movers) do
                keys[#keys + 1] = key
            end
            return keys
        end,
    }
    -- DaylightUI's Info Panel module with its Data bar: its settings, and the internal that says how much room it takes.
    -- fake.refreshPanel() = one of the many moments it works that room out again.
    function fake.addInfoPanel(databar)
        fake.addScope("InfoPanel", { databar = databar or { enabled = true, height = 20 } })
        local module = fake.modules.InfoPanel
        module.ns = {
            DataBar = {
                Room = function(db)
                    return db.databar.enabled and db.databar.height or 0
                end,
            },
        }
        function fake.refreshPanel()
            DUI.Movers.SetBottomRoom(module.ns.DataBar.Room(module.db))
        end
        function module.OnSettingChanged()
            fake.refreshPanel() -- as the module does when its Data bar goes on or off
        end
        fake.refreshPanel()
        return module
    end

    if not opts.noGradients then
        -- An internal of DaylightUI (not in API.md): only what a plugin calls.
        DUI.Gradients = {
            PALETTE_ORDER = fake.paletteOrder,
            RegisterPalette = function(id, def)
                if not fake.palettes[id] then
                    fake.paletteOrder[#fake.paletteOrder + 1] = id
                end
                fake.palettes[id] = def
                fake.fire("GradientsRegistered", id)
            end,
        }
    end

    if not opts.noStyle then
        addStyle(DUI, fake)
        DUI.APIReport = {
            Owned = function(kind, part)
                for _, painter in ipairs(fake.painters) do
                    if painter.kind == kind and not painter.dead and painter.owns[part] then
                        return true
                    end
                end
                return false
            end,
        }
    end

    -- How many hooks and wraps there are, dead ones left out unless all is true. The one on API.OpenOptions
    -- is not counted: Core/Plugin.lua sets it at load, for old links to our page, and it touches no look.
    function fake.lookHooks(all)
        local count = 0
        for _, hook in ipairs(fake.hooks) do
            if hook.tbl ~= DUI.API and (all or not hook.dead) then
                count = count + 1
            end
        end
        return count
    end

    function fake.paint(kind, frame, parts, info)
        for _, painter in ipairs(fake.painters) do
            if painter.kind == kind and not painter.dead then
                painter.fn(frame, parts, info)
            end
        end
    end
    -- DaylightUI's own look on every frame of a kind: a spec gives a frame's entry a repaint function.
    local function repaintAll(kind)
        fake.repaints[kind] = (fake.repaints[kind] or 0) + 1
        for _, entry in ipairs(fake.frames[kind] or {}) do
            if entry.repaint then
                entry.repaint(entry.frame)
            end
        end
    end
    local function stopPainter(painter)
        if painter.dead then
            return
        end
        painter.dead = true
        repaintAll(painter.kind)
    end

    if opts.noAPI then
        return DUI
    end

    local API = { major = opts.major or 1, minor = opts.minor or 33 }
    DUI.API = API
    addLook(API, env, fake, opts.pictures == true)

    function API.On(event, fn, owner)
        local handle = { event = event, fn = fn, owner = owner }
        listeners[event] = listeners[event] or {}
        table.insert(listeners[event], handle)
        if event == "FrameThreat" then
            for frame, threat in pairs(threats) do
                fn(threat[1], frame, frame.unitToken, threat[2])
            end
        end
        return handle
    end
    function API.Off(handle)
        if handle.painter then
            stopPainter(handle)
            return
        end
        handle.dead = true
        if handle.restore then
            handle.restore()
        end
        if handle.override then
            for i = #fake.held, 1, -1 do
                if fake.held[i] == handle then
                    table.remove(fake.held, i)
                end
            end
        end
    end
    function API.GetSetting(scope, path)
        local tbl = scopeTable(scope)
        return tbl and getPath(tbl, path) -- the saved table itself, as DaylightUI gives it
    end
    function API.Accents()
        local out = { { key = "daylight", label = "Daylight" } }
        for _, call in ipairs(fake.byMethod("AddAccent")) do
            out[#out + 1] = { key = call.plugin .. ":" .. call.key, label = call.spec.label }
        end
        return out
    end
    -- The options window: fake.optionsShown, and a frame of DaylightUI's name from the first opening on.
    local function showOptions(page, setting)
        fake.opened = { page = page, setting = setting }
        fake.optionsShown = true
        if not env.DaylightUIOptions then
            local options = env.CreateFrame("Frame", "DaylightUIOptions", env.UIParent)
            options:SetSize(1000, 680)
            options:SetPoint("CENTER")
        end
        return true
    end
    -- False for a page that does not exist, as in DaylightUI.
    function API.OpenOptions(page, setting)
        if fake.pages[page] then
            return showOptions(page, setting)
        end
        local module, id = string.match(page or "", "^([^.]+)%.(.+)$")
        for _, own in ipairs(module and fake.modules[module] and fake.modules[module].options.pages or {}) do
            if own.id == id then
                return showOptions(page, setting)
            end
        end
        return false
    end
    function API.RefreshOptions()
        fake.refreshes = fake.refreshes + 1
    end
    function API.IsModuleEnabled(name)
        return fake.modules[name] ~= nil and fake.modules[name].enabled == true
    end
    function API.GetMoverFrame(key)
        return fake.movers[key] and fake.movers[key].frame
    end
    function API.MeterWindows()
        return copy(opts.meters or {})
    end

    -- A row's hidden, disabled or locked, asked with a getter as the options window does.
    local function state(scope, row, name)
        local value = row[name]
        if type(value) == "function" then
            return value(function(path)
                return API.GetSetting(scope, path)
            end) == true
        end
        return value == true
    end
    -- A row with invert shows, and takes, the opposite of what is saved.
    local function shown(row, value)
        if row.invert then
            return not value
        end
        return value
    end
    local function findRow(scope, path)
        for _, row in ipairs(scopeTable(scope) and fake.rows[scope] or {}) do
            if row.path == path then
                return row
            end
        end
    end
    local function isColor(value)
        if type(value) ~= "table" then
            return false
        end
        for i = 1, 3 do
            if type(value[i]) ~= "number" or value[i] < 0 or value[i] > 1 then
                return false
            end
        end
        return true
    end
    local function fits(row, value)
        if row.type == "dropdown" then
            for _, key in ipairs(row.choices or {}) do
                if key == value then
                    return true
                end
            end
            return false
        elseif row.type == "slider" then
            return type(value) == "number" and value >= row.min and value <= row.max
        elseif row.type == "color" then
            return isColor(value)
        end
        return type(value) == "boolean"
    end
    -- The plugin that holds a setting with me.Override.
    local function holder(scope, path)
        for _, handle in ipairs(fake.held) do
            if handle.scope == scope and handle.values[path] ~= nil then
                return handle.owner
            end
        end
    end
    if not opts.noSettings then
        function API.SettingRows(scope, window)
            local out = {}
            fake.rowReads[scope] = (fake.rowReads[scope] or 0) + 1
            for _, row in ipairs(scopeTable(scope) and fake.rows[scope] or {}) do
                if row.window == nil or row.window == window then
                    local choices
                    if row.choices then
                        choices = {}
                        for i, key in ipairs(row.choices) do
                            choices[i] = { key = key, text = row.words and row.words[key] or key }
                        end
                    end
                    out[#out + 1] = {
                        scope = scope,
                        path = row.path,
                        type = row.type,
                        label = row.path,
                        value = shown(row, API.GetSetting(scope, row.path)),
                        invert = row.invert,
                        choices = choices,
                        hidden = state(scope, row, "hidden"),
                        disabled = state(scope, row, "disabled"),
                        locked = state(scope, row, "locked"),
                        heldBy = row.heldBy or holder(scope, row.path),
                        page = row.page,
                    }
                end
            end
            return out
        end
        -- A row's default; nil for a row without one.
        function API.GetDefault(scope, path)
            local row = findRow(scope, path)
            return row and copy(row.default)
        end
        -- As the row's reset arrow sees it: one of DaylightUI's rows, or a row of a plugin's card. nil without one.
        function API.IsDefault(scope, path)
            local row, default = findRow(scope, path), nil
            if row then
                default = row.default
            else
                for _, entry in ipairs(fake.groups) do
                    for _, item in ipairs(entry.plugin == scope and entry.group.items or {}) do
                        if item.key == path and item.type ~= "custom" then
                            row, default = item, item.default
                        end
                    end
                end
                local own = not row and fake.modules[scope]
                for _, page in ipairs(own and own.options and own.options.pages or {}) do
                    for _, group in ipairs(page.groups or {}) do
                        for _, item in ipairs(group.items or {}) do
                            if item.key == path and item.type ~= "custom" then
                                row, default = item, getPath(own.defaults, path)
                            end
                        end
                    end
                end
            end
            if not row then
                return nil
            elseif type(default) == "function" then
                default = default()
            end
            local value = API.GetSetting(scope, path)
            if type(value) == "number" and type(default) == "number" then
                return math.abs(value - default) < 1e-6
            end
            return value == default
        end
        -- One menu at a time: DaylightUI.Widgets.menuOwner is its owner. A pick closes it, and so does CloseMenu.
        local widgets
        widgets = {
            CloseMenu = function()
                widgets.menuOwner = nil
            end,
        }
        DUI.Widgets = widgets
        function API.Menu(owner, keys, values, current, onPick, width, menuOpts)
            widgets.menuOwner = owner
            fake.menu = {
                owner = owner,
                keys = keys,
                values = values,
                current = current,
                pick = function(...)
                    widgets.menuOwner = nil
                    return onPick(...)
                end,
                width = width,
                opts = menuOpts,
            }
        end
    end
    function API.IsOptionsShown()
        return fake.optionsShown == true -- also while unlocked: only the click on Unlock puts them away
    end
    function API.IsSetupShown()
        return fake.setupShown == true
    end

    local views = {}
    function API.For(name)
        if not isText(name) then
            return nil
        end
        if views[name] then
            return views[name]
        end
        local me = {}
        views[name] = me

        -- fake.commands[word] = fn: what /dui <word> runs.
        function me.RegisterCommand(word, fn, help)
            fake.commands = fake.commands or {}
            assert(isText(word) and type(fn) == "function" and isText(help))
            fake.commands[word] = fn
            return true
        end

        local function record(method, key, spec)
            fake.calls[#fake.calls + 1] = { plugin = name, method = method, key = key, spec = spec }
        end
        -- The add* calls refuse a bad spec with one line in chat and false, never an error.
        local function adder(method, store, good)
            me[method] = function(key, spec)
                if not (isText(key) and type(spec) == "table" and isText(spec.label) and good(spec)) then
                    say(name .. ": bad " .. method .. " " .. tostring(key))
                    return false
                end
                record(method, key, spec)
                store[name .. ":" .. key] = spec
                return true
            end
        end
        adder("AddAccent", fake.accents, function(spec)
            if type(spec.stops) ~= "table" or #spec.stops < 1 or #spec.stops > 5 then
                return false
            end
            for _, c in ipairs(spec.stops) do
                if type(c) ~= "table" then
                    return false
                end
                for i = 1, 3 do
                    if type(c[i]) ~= "number" then -- numbers only: "0.5" is refused too
                        return false
                    end
                end
            end
            return true
        end)
        adder("AddBarMotion", fake.barMotions, function(spec)
            return type(spec.build) == "function" and type(spec.paint) == "function"
        end)
        adder("AddWindowMotion", fake.windowMotions, function(spec)
            return type(spec.open) == "function" or type(spec.close) == "function"
        end)
        adder("AddGlowStyle", fake.glowStyles, function(spec)
            return type(spec.draw) == "function"
        end)

        adder("AddShellStyle", fake.shellStyles, function(spec)
            return type(spec.layout) == "function"
        end)
        local addShellStyle = me.AddShellStyle
        function me.AddShellStyle(key, spec)
            local ok = addShellStyle(key, spec)
            if ok and fake.general.shellStyle == name .. ":" .. key then
                fake.styleRepaints = fake.styleRepaints + 1
            end
            return ok
        end
        -- fn(frame, parts, info) on every frame there is, then after each paint. On the first run DaylightUI
        -- often has no info to give, so none is given here.
        function me.Paint(kind, fn, extra)
            local painter = { painter = true, kind = kind, fn = fn, owns = {}, owner = name }
            for _, part in ipairs(extra and extra.owns or {}) do
                painter.owns[part] = true
            end
            fake.painters[#fake.painters + 1] = painter
            if next(painter.owns) then
                repaintAll(kind)
            end
            for _, entry in ipairs(fake.frames[kind] or {}) do
                fn(entry.frame, entry.parts)
            end
            return painter
        end
        -- me.Override(scope, { [path] = value, ... }), or (scope, path, value) for one. As in DaylightUI one plugin
        -- holds a setting: nil for one that is held already, and for a module that is not there. The setting reads as
        -- the held value until API.Off(handle), or until the player changes it. Both fire SettingChanged with the
        -- source "hold". fake.otherHolds["scope.path"] = true: another plugin was first.
        --
        -- Only the form for one setting changes the value here: the older specs of the other form read what is held
        -- from fake.held. fake.holdsWrite = true makes that form change the values too.
        function me.Override(scope, path, value)
            if type(path) == "table" then
                local handle = { override = true, scope = scope, values = copy(path), owner = name }
                fake.held[#fake.held + 1] = handle
                if fake.holdsWrite then
                    local was = {}
                    for key, one in pairs(path) do
                        was[key] = { copy(API.GetSetting(scope, key)) }
                        set(scope, key, copy(one), "hold")
                    end
                    function handle.restore()
                        for key, one in pairs(was) do
                            if handle.values[key] ~= nil then
                                set(scope, key, one[1], "hold")
                            end
                        end
                    end
                end
                return handle
            end
            if not scopeTable(scope) or holder(scope, path) or fake.otherHolds[scope .. "." .. path] then
                return nil
            end
            local handle = { override = true, scope = scope, values = { [path] = value }, owner = name }
            local was = copy(API.GetSetting(scope, path))
            function handle.restore()
                if handle.values[path] ~= nil then -- else the player changed it, and theirs stays
                    set(scope, path, was, "hold")
                end
            end
            fake.held[#fake.held + 1] = handle
            set(scope, path, value, "hold")
            return handle
        end
        -- Movers. A frame gets its default spot, is scaled by fake.scale times its own size, and FramePlaced fires.
        -- fake.movers["plugin.<name>.<key>"] = { frame, label, default, opts, suspended, placed = how often,
        -- saves, resets, at = { point, rel, relPoint, x, y } once a spec moved it with fake.moveFrame }.
        local function full(key)
            return "plugin." .. name .. "." .. key
        end
        function me.RegisterMover(frame, key, label, default, moverOpts)
            if type(frame) ~= "table" or not isText(key) or fake.movers[full(key)] then
                return false
            end
            frame:SetMovable(true)
            frame:SetClampedToScreen(true)
            fake.movers[full(key)] = {
                frame = frame,
                key = full(key),
                label = label,
                default = default,
                opts = moverOpts,
                size = 1,
                placed = 0,
                saves = 0,
                resets = 0,
            }
            fake.placeMover(full(key))
            return true
        end
        function me.SuspendMover(key, suspended)
            local mover = fake.movers[full(key)]
            if not mover then
                return false
            end
            mover.suspended = suspended == true
            if not mover.suspended then
                fake.placeMover(mover.key)
            end
            return true
        end
        function me.SaveMover(key)
            local mover = fake.movers[full(key)]
            if mover then
                mover.saves = mover.saves + 1
                fake.moverChanged("save", mover)
            end
            return mover ~= nil
        end
        function me.ResetMover(key)
            local mover = fake.movers[full(key)]
            if mover then
                mover.resets, mover.at, mover.size = mover.resets + 1, nil, 1
                fake.moverChanged("reset", mover)
                fake.placeMover(mover.key)
            end
            return mover ~= nil
        end
        function me.SetMoverScale(key, scale)
            local mover = fake.movers[full(key)]
            if mover then
                mover.size = math.max(0.5, math.min(2, scale))
                fake.moverChanged("scale", mover)
                fake.placeMover(mover.key)
            end
            return mover ~= nil
        end
        function me.IsPreviewing()
            return fake.unlocked == true
        end
        -- fake.fades["plugin.<name>.<key>"] = the area; its frames() is what the engine would fade.
        function me.RegisterFade(def)
            if type(def) ~= "table" or not isText(def.key) or fake.fades[full(def.key)] then
                return false
            end
            fake.fades[full(def.key)] = def
            return true
        end
        function me.On(event, fn)
            return API.On(event, fn, name)
        end
        -- Reads before login too: what is saved, else the registered module's default.
        function me.Get(module, path)
            local def = fake.modules[module]
            if not isText(path) or (def and def.plugin ~= name) then
                return nil
            end
            local value = getPath(def and def.db or fake.saved[module] or {}, path)
            if def and def.enabled then
                return value -- the saved table itself, as DaylightUI gives it: copy it before changing it
            elseif value == nil and def then
                value = getPath(def.defaults or {}, path)
            end
            return copy(value)
        end
        -- False before login and for another plugin's module.
        function me.Set(module, path, value)
            local def = fake.modules[module]
            if not (def and def.plugin == name and def.enabled and isText(path)) then
                return false
            end
            return set(module, path, value, "plugin:" .. name)
        end
        -- Waits for login in DaylightUI; kept here as given.
        function me.AddOptionsGroup(page, group, after)
            fake.groups[#fake.groups + 1] = { plugin = name, page = page, group = group, after = after }
        end
        -- Saving one of DaylightUI's own settings through its row, with the row's checks.
        local function save(scope, path, value, reset)
            local row, why = findRow(scope, path), fake.refuse[scope .. "." .. path]
            if not row then
                why = "no row"
            elseif state(scope, row, "locked") then
                why = "locked"
            elseif state(scope, row, "hidden") then
                why = "hidden"
            elseif state(scope, row, "disabled") then
                why = "disabled"
            elseif not reset and not fits(row, value) then
                why = "value"
            end
            if type(why) == "function" then
                why = why(value)
            end
            fake.writes[#fake.writes + 1] = { scope = scope, path = path, value = value, ok = why == nil, why = why }
            if why then
                return false, why
            end
            set(scope, path, copy(reset and value or shown(row, value)), "plugin:" .. name)
            return true
        end
        if not opts.noSettings then
            function me.SetSetting(scope, path, value)
                return save(scope, path, value)
            end
            function me.ResetSetting(scope, path)
                local row = findRow(scope, path)
                return save(scope, path, row and row.default, true)
            end
        end
        -- Runs to its end at once: step(to), then done().
        function me.Tween(_, _, to, _, step, done)
            step(to)
            if done then
                done()
            end
        end
        -- As the real one: only what belongs to DaylightUI, its modules, or a table up to four levels inside. For
        -- anything else it writes a line in the chat and returns false.
        local function hookable(tbl, key)
            local found, level, seen = false, { DUI }, { [DUI] = true }
            for _, module in pairs(fake.modules) do
                level[#level + 1] = type(module) == "table" and module.ns or nil
            end
            for depth = 0, 4 do
                local deeper = {}
                for _, one in ipairs(level) do
                    found = found or one == tbl
                    for _, value in pairs(depth < 4 and one or {}) do
                        if type(value) == "table" and not seen[value] and not value.GetObjectType then
                            seen[value] = true
                            deeper[#deeper + 1] = value
                        end
                    end
                end
                level = deeper
            end
            if not found then
                fake.chat[#fake.chat + 1] = name
                    .. ": only Daylight UI's own functions can be hooked, not "
                    .. tostring(key)
                    .. "."
            end
            return found
        end
        function me.Hook(tbl, key, after)
            if not hookable(tbl, key) then
                return false
            end
            local original = tbl[key]
            local handle = { tbl = tbl, name = key, fn = after, kind = "after", owner = name }
            fake.hooks[#fake.hooks + 1] = handle
            tbl[key] = function(...)
                local results = { original(...) }
                if not handle.dead then
                    after(...)
                end
                return unpack(results)
            end
            return handle
        end
        function me.Wrap(tbl, key, around)
            if not hookable(tbl, key) then
                return false
            end
            local original = tbl[key]
            local handle = { tbl = tbl, name = key, fn = around, kind = "wrap", owner = name }
            fake.hooks[#fake.hooks + 1] = handle
            tbl[key] = function(...)
                if handle.dead then
                    return original(...)
                end
                return around(original, ...)
            end
            return handle
        end
        function me.Unhook(handle)
            handle.dead = true
        end
        return me
    end

    return DUI
end

return Daylight
