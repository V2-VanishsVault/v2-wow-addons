-- DaylightUI's shared textures and its dropdown menu, as far as Media.lua and Finishes.lua touch them, written from
-- what its Media.lua, Style.lua and Options/Widgets.lua 3.4 do (ADR-0120). Our own code. Use, after
-- tests/stubs/bars.lua and before session:load("Lustre"):
--   local media = dofile("tests/stubs/media.lua")(session, dui, bars)
--   media.slot(id, scope, key, parent) = one frame's own bar texture; id .. ".back" is its empty part
--   media.sets(scope, path, value) = the player picks: saved, SettingChanged, and DaylightUI repaints a frame later
--   media.fill(key, scope), media.back(key, scope) = the row of such a menu; media.open(item, current) opens its menu:
--     media.menu = { keys, values, opts, pick }, media.rows = at most 12 rows, used again for every menu
--   media.scroll(n) = the first choice in view; media.light(row) = the file of our light on it, or nil
--   media.pill() = a bar in a window (Widgets.Bar)
--   media.unitFrames(colors) = the UnitFrames module with one frame's shields; media.repaints = how many repaints
local PREFIX, GENERAL, ROWS = "lsm:", "general", 12

return function(session, dui, bars)
    local env, Style = session.env, dui.Style
    local media = { rows = {}, repaints = 0, fetched = {} }
    local Media, Widgets = { SLOTS = {}, GENERAL = GENERAL, PREFIX = PREFIX }, {}
    dui.Media, dui.Widgets = Media, Widgets

    local function get(scope, key)
        return dui.API.GetSetting(scope, key)
    end
    local function lib()
        return env.LibStub("LibSharedMedia-3.0", true)
    end

    function Media.SharedName(key)
        return type(key) == "string" and string.match(key, "^lsm:(.*)$") or nil
    end
    function Media.Fetch(kind, key)
        media.fetched[#media.fetched + 1] = key
        local name = Media.SharedName(key)
        return name and lib():Fetch(kind, name, true) or nil
    end
    function Media.Pick(id)
        for _ = 1, 4 do
            local slot = id and Media.SLOTS[id]
            if not slot then
                return nil
            end
            local value = get(slot.scope, slot.key)
            if type(value) == "string" and value ~= GENERAL and value ~= "" then
                return value
            end
            id = slot.parent
        end
    end

    Style.BAR = { fill = "own-fill", back = "own-back" }
    function Style.BarKey(slot)
        return slot and Media.Pick(slot) or get("general", "barTexture") or "daylight"
    end
    function Style.SharedBar(slot)
        return Media.Fetch("statusbar", Style.BarKey(slot))
    end

    function media.slot(id, scope, key, parent)
        Media.SLOTS[id] = { scope = scope, key = key, kind = "bar", parent = parent }
        Media.SLOTS[id .. ".back"] = { scope = scope, key = key .. "Back", kind = "back" }
    end
    media.slot("windows.bar", "general", "windowBar")

    -- A bar in a window: its own fill is clear, and the picked texture lies over a rounded one with two masks.
    local pills = {}
    function Widgets.PaintBarTexture(bar)
        local file = Style.SharedBar("windows.bar")
        if file and not bar.grain then
            bar.grain = bar:CreateTexture(nil, "ARTWORK", nil, 1)
            bar.grain:AddMaskTexture(bar:CreateMaskTexture())
            bar.grain:AddMaskTexture(bar:CreateMaskTexture())
        end
        if bar.grain then
            bar.grain:SetTexture(file)
            bar.grain:SetShown(file ~= nil)
        end
    end
    function media.pill()
        local bar = bars.foreign()
        bar.fill = bar:GetStatusBarTexture()
        pills[#pills + 1] = bar
        Widgets.PaintBarTexture(bar)
        return bar
    end

    -- One unit frame's shields: plain status bars, no slot, see-through.
    function media.unitFrames(colors)
        dui.fake.addScope("UnitFrames", { colors = colors or { absorbStyle = "stripes", overshieldStyle = "shield" } })
        local UF, frame = {}, { absorbs = bars.foreign(), healAbsorbs = bars.foreign(), overshield = bars.foreign() }
        frame.absorbs.wedge = bars.foreign()
        dui.fake.modules.UnitFrames.ns = { UF = UF }
        function UF.StylePrediction(f)
            for _, bar in ipairs({ f.absorbs, f.absorbs.wedge, f.healAbsorbs, f.overshield }) do
                bar:SetStatusBarColor(1, 1, 1, 0.5)
            end
        end
        media.frame, media.UF = frame, UF
        return frame
    end

    -- A nameplate's execute range, as its Plate.lua does it: a faint band and a lit one on a frame over the health bar, or a
    -- light on the fill itself. All in exec.lights get the secret answer whether the enemy is low, as their alpha.
    function media.nameplate(settings)
        local cfg = { executeTexture = "bar", executeStyle = "band", executeStrength = 0.5, executeRestStrength = 0.2 }
        cfg.media = { execute = GENERAL }
        for key, value in pairs(settings or {}) do
            cfg[key] = value
        end
        dui.fake.addScope("Nameplates", cfg)
        media.slot("plates.health", "Nameplates", "media.health")
        media.slot("plates.execute", "Nameplates", "media.execute", "plates.health")
        local Plate, plate = {}, { unit = "nameplate1", health = bars.new("plates.health") }
        local exec = env.CreateFrame("Frame", nil, plate.health)
        exec:SetFrameLevel(plate.health:GetFrameLevel() + 2)
        exec.hot = env.CreateFrame("Frame", nil, exec)
        exec.band, exec.lit = exec:CreateTexture(nil, "ARTWORK"), exec.hot:CreateTexture(nil, "ARTWORK", nil, 1)
        plate.exec = exec
        media.low = 1 -- a secret in the game
        function Plate.UpdateExecute(p)
            for _, light in ipairs(p.exec.lights) do
                light:SetAlpha(media.low)
            end
        end
        function Plate.LayoutExecute(p)
            local e, style = p.exec, cfg.executeStyle
            p.execOn = cfg.execute ~= "off"
            e:SetShown(p.execOn)
            if not p.execOn then
                return
            end
            local banded = style == "band" or style == "pulse" or style == "bar"
            e.band:SetShown(banded and cfg.executeRest ~= false)
            for _, piece in ipairs({ e.band, e.lit }) do
                piece:SetVertexOffset(4, -6, 0)
            end
            if style == "bar" and not e.fill then
                e.fill = p.health:CreateTexture(nil, "ARTWORK", nil, 4)
                table.remove(bars.lights(p.health)) -- DaylightUI's own, not one of ours
            end
            e.hotTex = style == "bar" and e.fill or banded and e.lit or nil
            e.lights = { e.hotTex }
            Plate.UpdateExecute(p)
        end
        dui.fake.modules.Nameplates.ns = { Plate = Plate }
        dui.fake.modules.Nameplates.OnSettingChanged = function()
            Plate.LayoutExecute(plate)
        end
        media.Plate, media.plate = Plate, plate
        Plate.LayoutExecute(plate)
        return plate
    end

    -- The repaint DaylightUI does a frame after it was asked, however often it was asked.
    local asked = false
    function dui.NotifyStyleChanged()
        dui.fake.styleRepaints = dui.fake.styleRepaints + 1
        if not asked then
            asked = true
            env.C_Timer.After(0, function()
                asked = false
                media.repaints = media.repaints + 1
                assert(media.repaints < 50, "a repaint asks for the next one without end")
                for _, bar in ipairs(pills) do
                    Widgets.PaintBarTexture(bar)
                end
                if media.frame then
                    media.UF.StylePrediction(media.frame)
                end
                if media.plate then
                    media.Plate.LayoutExecute(media.plate)
                end
                dui.fake.fire("StyleChanged")
            end)
        end
    end
    function media.sets(scope, path, value)
        dui.fake.playerSets(scope, path, value)
        dui.NotifyStyleChanged()
        session:flush()
    end

    -- The rows of DaylightUI's options with such a menu.
    local function item(kind, key, scope)
        local general = kind == "bar" and "barTexture" or "barBack"
        local one = { type = "dropdown", key = key, scope = scope or "general", preview = "bar" }
        function one.choices()
            local values = { daylight = "DaylightUI" }
            local order = { "daylight" }
            if one.scope ~= "general" then
                values.general = (Media.SharedName(get("general", general)) or "DaylightUI") .. " (General)"
                table.insert(order, 1, "general")
            end
            for _, name in ipairs(lib():List("statusbar")) do
                values[PREFIX .. name] = name
                order[#order + 1] = PREFIX .. name
            end
            return values, order
        end
        function one.fetch(value)
            if value == GENERAL then
                value = get("general", general)
            end
            return Media.Fetch("statusbar", value) or (kind == "back" and Style.BAR.back or Style.BAR.fill)
        end
        return one
    end
    function media.fill(key, scope)
        return item("bar", key, scope)
    end
    function media.back(key, scope)
        return item("back", key, scope)
    end
    function media.shield(key) -- the unit frames' own list: no pictures
        local one = item("bar", key, "UnitFrames")
        one.preview, one.fetch = nil, nil
        return one
    end

    local first = 1
    local function draw()
        local menu = media.menu
        local opts = menu.opts or {}
        for i = 1, math.min(ROWS, #menu.keys) do
            local row = media.rows[i]
            if not row then
                row = env.CreateFrame("Button", nil, env.UIParent)
                row.swatch = row:CreateTexture(nil, "BORDER")
                row.added = {}
                local make = row.CreateTexture
                row.CreateTexture = function(...)
                    row.added[#row.added + 1] = make(...)
                    return row.added[#row.added]
                end
                media.rows[i] = row
            end
            local key = menu.keys[first + i - 1]
            local file = opts.fetch and opts.fetch(key)
            row.key, row.word = key, menu.values[key]
            assert(type(row.word) == "string", "a choice without a word")
            row.swatch:SetTexture(file)
            row.swatch:SetShown(opts.preview == "bar" and file ~= nil)
            if row.over then
                row.over(row, nil)
            end
            row.over = opts.over
            if row.over then
                row.over(row, key)
            end
        end
    end
    function Widgets.OpenMenu(owner, keys, values, current, pick, width, opts)
        media.menu = { owner = owner, keys = keys, values = values, current = current, pick = pick, opts = opts }
        media.menu.width, first = width, 1
        draw()
        return "opened"
    end
    function media.open(one, current)
        local row = env.CreateFrame("Frame", nil, env.UIParent)
        row.item = one
        row.control = env.CreateFrame("Button", nil, row)
        local values, keys = one.choices()
        local opts = one.preview and { preview = one.preview, fetch = one.fetch } or nil
        assert(Widgets.OpenMenu(row.control, keys, values, current, function(key)
            media.sets(one.scope, one.key, key)
        end, nil, opts) == "opened")
        return media.menu, keys, values
    end
    function media.scroll(to)
        first = to
        draw()
    end
    function media.light(row)
        assert(#row.added <= 1, "more than one light on a row")
        local light = row.added[1]
        if light and light:IsShown() then
            return light:GetTexture(), light
        end
    end
    return media
end
