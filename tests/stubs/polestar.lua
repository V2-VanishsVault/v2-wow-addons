-- A small fake of Polestar 0.5.1 for the specs: its settings and messages, its Skin API 2, and its guide window as
-- far as a plugin touches it. Our own code, written from how the real one behaves; nothing is copied from it. It is
-- strict where Polestar is: a spec with an unknown field or a bad color is refused, an error in a painter turns the
-- skin off for the session, and its settings never keep a value that is the default.
--
--   local Polestar = dofile("tests/stubs/polestar.lua")
--   local polestar = Polestar.install(session, { settings = { ["ui.skin"] = "hearth" } })
--   polestar.fake.login()       -- builds the guide window, as Polestar does at login
--
-- opts: settings = saved settings; api = Theme.API_VERSION (2); noTheme = true leaves the Skin API out.
-- fake.stored = the saved settings, fake.refreshes, fake.names = how often the name buttons were laid out again,
-- fake.window(kind) = one more painted window, fake.control(kind, fields) = one more painted control,
-- fake.content = the height of the guide's text.
-- polestar.Profiles and DB().profiles are as in the real one: the settings of a profile that is not in use are nested
-- tables there. DB().settings is an empty table, another one for each profile that comes: the settings in use are
-- fake.stored, by their paths. UI.LayoutCard saves setups in DB().lookSnapshots and restores them in one Batch.
-- UI.StepList is the list of all steps: its frame is in the window's body and shows only while that is visible.
-- fake.target(kind) = one more button of the target list ("targetRow" or "targetMark"), secure as the real rows are;
-- fake.near(row, on) = a mob for it is close; fake.hoverTarget(row, on) = the mouse. A skin's hook gets them as in the
-- real one: under pcall, and an error turns the skin off. GuideFrame.rows are the step's lines, each with its Mark:
-- fake.aim(index) = the arrow points at that line, line.added = the textures others made on it. opts.noMark = a Polestar without them.
-- opts.handoff = {} gives Nav.handoff: { away = Shortest Path Forever does not answer, yielding = it runs its own }.
-- polestar.Engine and GuideFrame.TabStyleFrames hold the guides and the buttons of the tab styles edge and strip.
local Polestar = {}

local DEFAULTS = {
    ["ui.skin"] = "celestial",
    ["ui.shown"] = true,
    ["ui.width"] = 340,
    ["ui.maxHeight"] = 0.5,
    ["ui.heightMode"] = "follow",
    ["ui.growUp"] = false,
    ["ui.barsBottom"] = false,
    ["ui.minimal"] = false,
    ["ui.compact"] = false,
    ["ui.opacity"] = 1,
    ["guideWindow.tabStyle"] = "underline",
    ["guideWindow.targetBar"] = true,
    ["guideWindow.targetBarWidth"] = 2,
    ["guideWindow.targetBarColor"] = false,
    ["buttons.backing"] = "panel",
    ["buttons.backingColor"] = false,
    ["buttons.border"] = true,
    ["buttons.hoverColor"] = false,
}

-- Paths to nested tables, as Polestar saves them, and back.
local function nest(flat)
    local out = {}
    for path, value in pairs(flat) do
        local group, key = string.match(path, "^([^.]+)%.(.+)$")
        out[group] = out[group] or {}
        out[group][key] = value
    end
    return out
end
local function flatten(nested)
    local out = {}
    for group, values in pairs(nested) do
        for key, value in pairs(values) do
            out[group .. "." .. key] = value
        end
    end
    return out
end

local FIELDS = {}
for name in
    string.gmatch(
        "api name addon author version desc base scheme tokens font fontSizes textShadow icons media arrow mapIcons "
            .. "paint hooks onApply onLeave strict preset variants defaultVariant resolve shadow artTint arrowFx",
        "%S+"
    )
do
    FIELDS[name] = true
end

local TOKENS = {}
for name in
    string.gmatch(
        "bg panel panelAlt sidebar footer sky text textDim textMuted ink star shade scrim onAccent shadow accent "
            .. "windowBorder accent2 glow pinRing pinFill",
        "%S+"
    )
do
    TOKENS[name] = true
end

local FONTS = { game = true, inter = true, fira = true, opensans = true }

local function badTokens(tokens)
    for name, color in pairs(tokens) do
        if not TOKENS[name] then
            return "unknown token " .. tostring(name)
        elseif type(color) ~= "table" then
            return name .. " is not a color"
        end
        for i = 1, 4 do
            local v = color[i]
            if i == 4 and v == nil then
                v = 1
            end
            if type(v) ~= "number" or v ~= v or v < 0 or v > 1 then
                return name .. " is not a color"
            end
        end
    end
end

local function hideAll(value)
    if type(value) == "table" then
        if value.Hide then
            value:Hide()
        else
            for _, inner in pairs(value) do
                hideAll(inner)
            end
        end
    end
end

function Polestar.install(session, opts)
    opts = opts or {}
    local env, world = session.env, session.world
    local CreateFrame, UIParent = env.CreateFrame, env.UIParent
    local fake = { stored = {}, refreshes = 0, names = 0, content = 200, layouts = 0, chat = {}, tabs = 1 }
    for path, value in pairs(opts.settings or {}) do
        fake.stored[path] = value
    end
    local P = { fake = fake, UI = {}, UIParent = CreateFrame("Frame", "PolestarUIParent", UIParent) }
    P.UIParent:SetAllPoints(UIParent)
    env.Polestar = P
    world.loaded.Polestar = true

    ---------------------------------------------------------------------- settings and messages
    local listeners, batch = {}, nil
    function P.On(msg, fn)
        local handle = { msg = msg, fn = fn, live = true }
        listeners[msg] = listeners[msg] or {}
        table.insert(listeners[msg], handle)
        return handle
    end
    function P.Off(handle)
        handle.live = false
    end
    local function fire(msg, ...)
        for _, handle in ipairs(listeners[msg] or {}) do
            if handle.live then
                handle.fn(...)
            end
        end
    end
    function P.Get(path)
        local value = fake.stored[path]
        if value == nil then
            value = DEFAULTS[path]
        end
        return value
    end
    function P.GetStored(path)
        return fake.stored[path]
    end
    function P.Set(path, value)
        assert(type(path) == "string", "Polestar.Set needs a path")
        if value == DEFAULTS[path] then
            value = nil
        end
        fake.stored[path] = value
        if batch then
            batch[#batch + 1] = path
            return
        end
        fire("SETTING_CHANGED", path, P.Get(path))
    end
    -- One message for all: the path when only one was written, else "".
    function P.Batch(fn)
        batch = {}
        fn()
        local paths = batch
        batch = nil
        if #paths == 1 then
            fire("SETTING_CHANGED", paths[1], P.Get(paths[1]))
        elseif #paths > 1 then
            fire("SETTING_CHANGED", "", nil)
        end
    end

    ---------------------------------------------------------------------- the hand-off to Shortest Path Forever
    if opts.handoff then
        DEFAULTS["nav.spfHandoff"] = false
        P.Nav = {
            handoff = {
                Available = function()
                    return not opts.handoff.away
                end,
                Yielding = function()
                    return opts.handoff.yielding == true and not P.Get("nav.spfHandoff")
                end,
            },
        }
    else
        DEFAULTS["nav.spfHandoff"] = nil
    end

    ---------------------------------------------------------------------- profiles
    local db = { profiles = {}, settings = {} }
    function P.DB()
        return db
    end
    for name, settings in pairs(opts.profiles or {}) do
        db.profiles[name] = nest(settings)
    end
    local Profiles = { DEFAULT = "Default" }
    P.Profiles = Profiles
    local function changedProfile(moved)
        if moved then
            db.settings = {}
            fire("SETTING_CHANGED", "", nil)
        end
        fire("PROFILES_CHANGED")
    end
    local function data(name)
        return name == Profiles.Active() and nest(fake.stored) or db.profiles[name]
    end
    function Profiles.Active()
        return db.profileActive or "Default"
    end
    function Profiles.Switch(name)
        assert(db.profiles[name], "no such profile")
        local incoming = db.profiles[name]
        db.profiles[name] = nil
        db.profiles[Profiles.Active()] = nest(fake.stored)
        fake.stored, db.profileActive = flatten(incoming), name
        changedProfile(true)
    end
    function Profiles.Copy(from, to)
        local copied = flatten(data(from))
        if to == Profiles.Active() then
            fake.stored = copied
            changedProfile(true)
        else
            db.profiles[to] = nest(copied)
            changedProfile(false)
        end
    end
    function Profiles.New(name, copyFrom)
        db.profiles[name] = copyFrom and nest(flatten(data(copyFrom))) or {}
        changedProfile(false)
    end
    function Profiles.Rename(old, new)
        if old == Profiles.Active() then
            db.profileActive = new
        else
            db.profiles[new], db.profiles[old] = db.profiles[old], nil
        end
        changedProfile(false)
    end

    ---------------------------------------------------------------------- saved setups
    local SETUP = { "ui.skin", "ui.width", "ui.compact" }
    local LayoutCard = {}
    P.UI.LayoutCard = LayoutCard
    function LayoutCard.Take(name)
        local setup = { name = name, keys = SETUP, values = {} }
        for _, path in ipairs(SETUP) do
            setup.values[path] = fake.stored[path]
        end
        db.lookSnapshots = db.lookSnapshots or {}
        table.insert(db.lookSnapshots, 1, setup)
        fire("LOOK_SNAPSHOTS_CHANGED")
        return setup
    end
    function LayoutCard.Restore(setup)
        P.Batch(function()
            for _, path in ipairs(setup.keys) do
                if fake.stored[path] ~= setup.values[path] then
                    P.Set(path, setup.values[path])
                end
            end
        end)
    end

    ---------------------------------------------------------------------- the Skin API
    if not opts.noTheme then
        local Theme = { API_VERSION = opts.api or 2 }
        P.Theme = Theme
        local skins = { polestar = { builtin = true }, celestial = { builtin = true }, hearth = { builtin = true } }
        local failed, windows, refreshing, again = {}, {}, false, false

        function Theme.SkinId()
            local id = P.Get("ui.skin")
            if skins[id] and not failed[id] then
                return id
            end
            return "celestial"
        end
        function Theme.SkinInfo(id)
            return skins[id] and { id = id, failed = failed[id] }
        end
        function Theme.Accent()
            local color = P.Get("ui.accent") or (fake.tokens and fake.tokens.accent) or { 0.5, 0.4, 0.9 }
            return color[1], color[2], color[3]
        end
        function Theme.Pixel()
            return 0.5
        end
        function Theme.GuideReach(frame)
            return rawget(frame, "psTopReach") or 0, rawget(frame, "psBottomReach") or 0
        end
        local function fail(id, why)
            if failed[id] then
                return
            end
            failed[id] = tostring(why)
            table.insert(fake.chat, id .. ": " .. tostring(why)) -- in chat alone: no error handler hears of it
            if refreshing then
                again = true
            else
                Theme.Refresh()
            end
        end
        local kit = {
            store = function(frame)
                local id = Theme.SkinId()
                frame.psKit = frame.psKit or {}
                frame.psKit[id] = frame.psKit[id] or {}
                return frame.psKit[id]
            end,
        }
        function kit.bare(frame)
            frame.psGround = false
            hideAll({ frame.psSkin and frame.psSkin.bg, frame.psBorder })
            hideAll(kit.store(frame))
        end
        function kit.fill(frame)
            local skin = assert(frame.psSkin, "Polestar has not skinned this frame")
            if not skin.bg then
                skin.bg = frame:CreateTexture(nil, "BACKGROUND")
                skin.bg:SetTexture("white")
                skin.bg:SetAllPoints(frame)
            end
            skin.bg:Show()
            return skin.bg
        end
        function kit.border(frame, red, green, blue, alpha)
            assert(type(red) == "number" and type(green) == "number" and type(blue) == "number", "a bad border color")
            if not frame.psBorder then
                frame.psBorder = {}
                for i = 1, 4 do
                    frame.psBorder[i] = frame:CreateTexture(nil, "BORDER")
                end
            end
            for i = 1, 4 do
                frame.psBorder[i]:SetVertexColor(red, green, blue, alpha or 1)
                frame.psBorder[i]:Show()
            end
        end
        function kit.hideBorder(frame)
            hideAll(frame.psBorder)
        end
        function kit.hoverWash(frame)
            frame.psSkin.hover = frame.psSkin.hover or frame:CreateTexture(nil, "HIGHLIGHT")
            return frame.psSkin.hover
        end
        Theme.SkinKit = kit
        -- The target list. Polestar paints a button, then hands it to the skin's hook.
        local targets = {}
        local function edge(button)
            if button.psHover then
                kit.border(button, Theme.Accent())
            elseif button.closeUnit then
                kit.border(button, 0, 1, 0, 1)
            else
                kit.border(button, 0.5, 0.5, 0.5, 1)
            end
            button.psBorderSize = button.closeUnit and 2 or 1
        end
        local function hand(button)
            local id = Theme.SkinId()
            local hook = skins[id].hooks and skins[id].hooks.actionButton
            if hook then
                local ok, err = pcall(hook, button, button.psKind, button.psSkinParts, button.psHover == true)
                if not ok then
                    fail(id, err)
                end
            end
        end
        local function paintTarget(button)
            hideAll(button.psKit) -- another skin may have been here
            local ground = button.psSkinParts.ground
            ground:SetShown(P.Get("buttons.backing") ~= "none")
            local own = P.Get("buttons.backingColor") or (fake.tokens and fake.tokens.panel) or { 0.5, 0.5, 0.5 }
            ground:SetVertexColor(own[1], own[2], own[3], 1)
            edge(button)
            hand(button)
        end
        function fake.target(kind)
            local secure = kind == "targetRow" and "SecureActionButtonTemplate" or nil
            local button = env.CreateFrame("Button", nil, UIParent, secure)
            button.psKind = kind
            button.psSkinParts = { ground = button:CreateTexture(nil, "BACKGROUND") }
            targets[#targets + 1] = button
            paintTarget(button)
            return button
        end
        function fake.near(button, on)
            button.closeUnit = on and "nameplate1" or nil
            edge(button) -- without the hook, as in the real one
        end
        function fake.hoverTarget(button, on)
            button.psHover = on or nil
            edge(button)
            hand(button)
        end
        local WINDOWS = { window = true, guide = true, toast = true }
        -- Polestar's own look: gray, so a spec can tell it from ours.
        local function house(frame)
            local kind = frame.psKind
            if WINDOWS[kind] then
                frame.psGround = not frame.psBare
                return
            elseif frame.psBare then
                return kit.bare(frame)
            elseif kind == "checkbox" then
                local skin = frame.psSkin
                if not skin.box then
                    skin.box = CreateFrame("Frame", nil, frame)
                    skin.box.psSkin = {}
                end
                kit.fill(skin.box):SetVertexColor(0.5, 0.5, 0.5, 1)
                kit.border(skin.box, 0.5, 0.5, 0.5, 1)
            elseif kind == "tab" then
                frame.psSkin.bar = frame.psSkin.bar or frame:CreateTexture(nil, "OVERLAY")
                frame.psSkin.bar:SetShown(frame.psSelected == true)
            elseif kind == "scrollbar" then
                frame.psThumb:SetVertexColor(0.5, 0.5, 0.5, 1)
            else
                kit.fill(frame):SetVertexColor(0.5, 0.5, 0.5, 1)
                kit.border(frame, 0.5, 0.5, 0.5, 1)
            end
        end
        local function paint(frame)
            local id = Theme.SkinId()
            frame.psSkin = frame.psSkin or {}
            if frame.psLook ~= id then
                if frame.psLook then
                    hideAll({ frame.psKit, frame.psSkin.bg, frame.psBorder })
                end
                frame.psLook = id
            end
            local spec = skins[id]
            local own = spec.paint and (spec.paint[frame.psKind] or (WINDOWS[frame.psKind] and spec.paint.window))
            if not own then
                return house(frame)
            end
            local ok, err = pcall(own, frame, house, kit)
            if not ok then
                fail(id, err)
                house(frame)
            end
        end
        function Theme.Refresh()
            fake.refreshes = fake.refreshes + 1
            refreshing, again = true, false
            local id = Theme.SkinId()
            local spec = skins[id]
            fake.tokens, fake.font = nil, nil
            if spec.resolve then
                local ok, tokens, font = pcall(spec.resolve, {})
                local why = not ok and tokens or (tokens ~= nil and badTokens(tokens)) or nil
                if not why and font ~= nil and not FONTS[font] then
                    if type(font) ~= "table" or type(font.regular) ~= "string" then
                        why = "a bad font"
                    end
                end
                if why then
                    fail(id, why)
                else
                    fake.tokens, fake.font = tokens, font
                end
            end
            for _, frame in ipairs(windows) do
                if frame:IsVisible() then
                    paint(frame)
                end
            end
            for _, button in ipairs(targets) do
                paintTarget(button)
            end
            for _, line in ipairs(P.UI.GuideFrame and P.UI.GuideFrame.rows or {}) do
                line.psPaint(line.Mark) -- by a reference of its own: nobody can hook this
            end
            refreshing = false
            if again then
                Theme.Refresh()
            end
        end
        function Theme.RegisterSkin(id, spec)
            if type(id) ~= "string" or not string.find(id, "^%a[%w_%-]*$") or #id > 32 then
                return false, "a bad id"
            elseif skins[id] then
                return false, "this id is taken"
            end
            for name in pairs(spec) do
                if not FIELDS[name] then
                    return false, "unknown field " .. tostring(name)
                end
            end
            if type(spec.name) ~= "string" or #spec.name > 40 or type(spec.addon) ~= "string" or spec.addon == "" then
                return false, "name and addon are needed"
            elseif spec.desc and #spec.desc > 200 then
                return false, "desc is too long"
            elseif spec.base and not (skins[spec.base] and skins[spec.base].builtin) then
                return false, "unknown base"
            elseif spec.api and spec.api > Theme.API_VERSION then
                return false, "a newer Skin API"
            end
            local why = spec.tokens and badTokens(spec.tokens)
            if why then
                return false, why
            end
            skins[id] = spec
            if P.Get("ui.skin") == id then
                Theme.Refresh()
            end
            return true
        end
        function fake.window(kind)
            local frame = CreateFrame("Frame", nil, P.UIParent)
            frame.psKind = kind or "window"
            windows[#windows + 1] = frame
            paint(frame)
            return frame
        end
        -- One of Polestar's controls: "button", "editbox", "tab" and so on, with fields such as psSelected.
        function fake.control(kind, fields)
            local frame = CreateFrame("Button", nil, P.UIParent)
            frame.psKind = kind
            frame.psThumb = kind == "scrollbar" and frame:CreateTexture(nil, "OVERLAY") or nil
            for key, value in pairs(fields or {}) do
                frame[key] = value
            end
            windows[#windows + 1] = frame
            paint(frame)
            return frame
        end
        function fake.skinned(frame, kind)
            frame.psKind = kind
            windows[#windows + 1] = frame
            paint(frame)
        end
        fake.paint = paint
        P.On("SETTING_CHANGED", function(path)
            if path == "ui.skin" or path == "ui" or path == "" then
                Theme.Refresh()
            end
        end)
    end

    ---------------------------------------------------------------------- the guide window
    local GF = { live = true }
    P.UI.GuideFrame = GF
    P.UI.NameTargets = {
        Refresh = function()
            if not env.InCombatLockdown() then
                fake.names = fake.names + 1
            end
        end,
    }

    -- The lines of the step. The one that the arrow points at has the mark.
    fake.aimed = 1
    if not opts.noMark then
        GF.rows = {}
        function GF.PaintMark(mark)
            local own = P.Get("guideWindow.targetBarColor")
            mark:SetVertexColor(unpack(own or { 0.5, 0.4, 0.9 }))
            mark:SetWidth(P.Get("guideWindow.targetBarWidth"))
            mark:SetAlpha(P.Get("guideWindow.targetBar") and 1 or 0)
        end
        local paintMark = GF.PaintMark
        function GF.ShowMark(line, on)
            line.Mark:SetShown(on and true or false)
        end
        function GF.UpdateTargets()
            for i, line in ipairs(GF.rows) do
                GF.ShowMark(line, i == fake.aimed)
            end
        end
        function fake.line()
            local line = CreateFrame("Button", nil, GF.parts.body)
            line.Mark = line:CreateTexture(nil, "ARTWORK")
            line.Mark:Hide()
            line.psPaint = paintMark
            paintMark(line.Mark)
            local create = line.CreateTexture
            line.added = {} -- what others draw on it
            function line.CreateTexture(...)
                local texture = create(...)
                table.insert(line.added, texture)
                return texture
            end
            GF.rows[#GF.rows + 1] = line
            return line
        end
        function fake.aim(index)
            fake.aimed = index
            GF.UpdateTargets()
        end
        P.On("SETTING_CHANGED", function(path)
            if string.find(path, "^guideWindow%.targetBar") then
                for _, line in ipairs(GF.rows) do
                    paintMark(line.Mark)
                end
            end
        end)
    end

    -- The list of all steps. It takes the height the window has when it opens.
    local StepList = { open = false }
    P.UI.StepList = StepList
    function StepList.On()
        return StepList.open
    end
    function StepList.Toggle(on)
        if on == nil then
            on = not StepList.open
        end
        if on and not StepList.open then
            StepList.height = GF.frame:GetHeight()
        end
        StepList.open = on and true or false
        GF.Layout()
    end
    function StepList.Place(parent)
        if not StepList.frame then
            if not StepList.open then
                return
            end
            StepList.frame = CreateFrame("Frame", nil, parent)
        end
        StepList.frame:SetShown(StepList.open and parent:IsVisible())
    end

    -- The open guides: which one is shown. SelectTab does nothing for the one that is, as in Polestar.
    fake.active = 1
    P.Engine = {
        SelectTab = function(index)
            if index ~= fake.active then
                fake.active = index
                fire("TABS_CHANGED")
            end
        end,
    }
    function P.Engine.OpenTab(_, activate)
        fake.tabs = fake.tabs + 1
        if activate ~= false then
            P.Engine.SelectTab(fake.tabs)
        end
        return fake.tabs
    end
    local styles = {}
    function GF.TabStyleFrames()
        return styles
    end
    local function tabButton(parent, index)
        local button = CreateFrame("Button", nil, parent)
        button.psIndex = index
        button:SetScript("OnClick", function(self, mouse)
            if mouse == "LeftButton" and self.psIndex ~= fake.active then
                P.Engine.SelectTab(self.psIndex)
            end
        end)
        return button
    end
    -- The styles edge and strip have buttons of their own, made when they are first drawn.
    function GF.RenderTabStyle()
        local name = ({ edge = "edge", strip = "side", stripRight = "side" })[P.Get("guideWindow.tabStyle")]
        if name then
            styles[name] = styles[name] or { tabs = {} }
            for i = #styles[name].tabs + 1, fake.tabs do
                styles[name].tabs[i] = tabButton(GF.frame, i)
            end
        end
    end

    -- The functions are there from the start; the window only from login on.
    for _, name in ipairs({ "Layout", "ApplyPosition", "ApplyVisibility", "ApplyAlpha", "DragStart", "DragStop" }) do
        GF[name] = function()
            error("Polestar's window is not built yet")
        end
    end

    function fake.login()
        local F = CreateFrame("Frame", "PolestarGuideFrame", P.UIParent)
        F:SetFrameStrata("MEDIUM")
        F:SetFrameLevel(10)
        F:SetWidth(P.Get("ui.width"))
        local setHeight = F.SetHeight
        function F:SetHeight(height)
            local before = self:GetHeight()
            setHeight(self, height)
            if before ~= height then
                session:script(self, "OnSizeChanged", self:GetWidth(), height)
            end
        end
        local function part(height, parent)
            local frame = CreateFrame("Frame", nil, parent or F)
            frame:SetHeight(height)
            return frame
        end
        local parts = { strip = part(28), nav = part(34), view = part(200), foot = part(26) }
        parts.body = part(200, parts.view)
        local buttons = {}
        for i = 1, 2 do
            buttons[i] = tabButton(parts.strip, i)
        end
        fake.guideTabs = buttons
        function parts.strip:GetChildren()
            return unpack(buttons)
        end
        GF.frame, GF.parts, GF.bodyView = F, parts, parts.view
        if fake.line then
            for _ = 1, 3 do
                fake.line()
            end
            fake.aim(fake.aimed)
        end

        function GF.Minimal()
            return P.Get("ui.minimal")
        end
        function GF.CapHeight()
            return math.max(200, UIParent:GetHeight() * P.Get("ui.maxHeight") / F:GetEffectiveScale())
        end
        function GF.Layout()
            fake.layouts = fake.layouts + 1
            local mini = GF.Minimal()
            parts.strip:SetShown(not mini and not (P.Get("ui.compact") and fake.tabs < 2))
            parts.nav:SetShown(not mini)
            parts.foot:SetShown(not mini)
            local height = fake.content + (F.psDock or 0)
            for _, name in ipairs({ "strip", "nav", "foot" }) do
                height = height + (parts[name]:IsShown() and parts[name]:GetHeight() or 0)
            end
            StepList.Place(parts.body)
            F:SetHeight(math.min(StepList.open and StepList.height or height, GF.CapHeight()))
            GF.RenderTabStyle()
            if P.UI.NameTargets then
                P.UI.NameTargets.Refresh()
            end
        end
        function GF.ApplyPosition()
            local pos = P.Get("ui.pos") or { 1500, 840 }
            F:ClearAllPoints()
            F:SetPoint(P.Get("ui.growUp") and "BOTTOMLEFT" or "TOPLEFT", UIParent, "BOTTOMLEFT", pos[1], pos[2])
        end
        function GF.ApplyVisibility()
            F:SetShown(P.Get("ui.shown") and not fake.hidden)
        end
        function GF.ApplyAlpha()
            F:SetAlpha(P.Get("ui.opacity"))
        end
        function GF.DragStart() end
        function GF.DragStop()
            P.Set("ui.pos", { F:GetLeft(), P.Get("ui.growUp") and F:GetBottom() or F:GetTop() })
        end
        P.On("SETTING_CHANGED", function(path)
            if path == "ui.width" then
                F:SetWidth(P.Get("ui.width"))
                GF.Layout()
            elseif path == "ui.pos" or path == "ui.growUp" then
                GF.ApplyPosition()
            elseif path == "ui.shown" then
                GF.ApplyVisibility()
            elseif path == "ui.opacity" then
                GF.ApplyAlpha()
            elseif path ~= "ui.skin" then
                GF.Layout()
            end
        end)
        P.On("TABS_CHANGED", function()
            GF.RenderTabStyle() -- without a layout
        end)
        if fake.skinned then
            fake.skinned(F, "guide")
        end
        GF.ApplyPosition()
        GF.ApplyVisibility()
        GF.Layout()
        return F
    end
    -- A kill or a piece of loot counts for the step that shows: Polestar writes the new number and lays itself out, in a
    -- fight too. fake.sees(words): the player sees these words in the guide now.
    function fake.goal(text)
        if GF.frame:IsShown() then
            fake.text = text
            if not GF.frame:IsProtected() then
                GF.Layout()
            end
        end
    end
    function fake.sees(text)
        return GF.parts.body:IsVisible() and fake.text ~= nil and string.find(fake.text, text, 1, true) ~= nil
    end
    -- The next step.
    function fake.step()
        fire("STEP_CHANGED", 2)
        fake.goal("the next step")
    end
    -- Polestar hides its window by its own rules: a dungeon, a flight, a pause.
    function fake.hide(on)
        fake.hidden = on
        GF.ApplyVisibility()
    end
    return P
end

return Polestar
