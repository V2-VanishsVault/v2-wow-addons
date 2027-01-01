-- A fake of DaylightUI's tooltip card, its internal RichPanel, as far as Lustre's tooltips meet it: the order of its
-- calls, the fields of a card and of its items, and frames that are used again. Written from what the real one does;
-- nothing here proves how that looks. Not in it: how long a text is, colors, the fight pill.
--
--   local Card = dofile("tests/stubs/tooltipcard.lua")
--   local Panel = Card.install(env, dui)       puts it where ns.Internal("Tooltip", "RichPanel") finds it
--   local tip = Card.tip(env)                  a tooltip of the game's, shown
--   local card = Card.build(dui, Panel, tip, info, fill)   a whole build as DaylightUI does it: Level, Begin (twice
--     for a unit), fill(card), Finish, the painters. Without info it is a card that is only a frame: no painter runs
--   Panel.log = { "Begin", "Cut", ... }        the calls through the table, oldest first
local Card = {}

local function words(parent)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
    return fs
end

local function forget(p)
    for _, pool in pairs(p.pool) do
        for i = 1, pool.used do
            pool[i]:Hide()
        end
        pool.used = 0
    end
end

function Card.install(env, dui)
    local Panel, panels = { log = {} }, {}

    local function take(p, kind, make)
        local pool = p.pool[kind] or { used = 0 }
        p.pool[kind] = pool
        pool.used = pool.used + 1
        pool[pool.used] = pool[pool.used] or make()
        pool[pool.used]:Show()
        return pool[pool.used]
    end
    local function text(p, said, color)
        local fs = take(p, "text", function()
            return words(p.body)
        end)
        fs:SetText(said or "")
        color = color or { 1, 1, 1 }
        fs:SetTextColor(color[1], color[2], color[3], 1)
        return fs
    end
    local function add(p, item)
        p.count = p.count + 1
        p.items[p.count] = item
        return item
    end

    function Panel.Get(tip)
        return panels[tip]
    end
    function Panel.For(tip)
        if panels[tip] then
            return panels[tip]
        end
        local p = env.CreateFrame("Frame", nil, tip)
        p.tip = tip
        dui.fake.addShell(p, { cornerPx = 0 })
        p.shell.over = env.CreateFrame("Frame", nil, p.shell)
        p.light = { p:CreateTexture(nil, "ARTWORK", nil, 2), p:CreateTexture(nil, "ARTWORK", nil, 2) }
        p.wash = { p:CreateTexture(nil, "BACKGROUND", nil, 1), p:CreateTexture(nil, "BACKGROUND", nil, 1) }
        p.body = env.CreateFrame("Frame", nil, p)
        p.items, p.count, p.pool = {}, 0, {}
        panels[tip] = p
        Panel.Level(p)
        return p
    end
    function Panel.Level(p)
        local level = math.max(2, p.tip:GetFrameLevel())
        p.tip:SetFrameLevel(level)
        p:SetFrameLevel(level - 1)
        p.body:SetFrameLevel(level)
        p.shell:SetFrameLevel(level - 2)
        p.shell.over:SetFrameLevel(level - 1)
    end
    function Panel.Begin(p, kind, light)
        forget(p)
        for i = 1, p.count do
            p.items[i] = nil
        end
        p.count, p.kind, p.lightPair, p.washColor = 0, kind or "other", light, nil
    end
    -- spec: icon or portrait (a unit), iconSize, title, titleColor, right, sub, tags = { { word, color, edge } }, wash.
    function Panel.Header(p, spec)
        local item = add(p, { kind = "header", spec = spec })
        if spec.icon or spec.portrait then
            item.icon = take(p, "icon", function()
                local f = env.CreateFrame("Frame", nil, p.body)
                for _, name in ipairs({ "tile", "glow", "edge", "art" }) do
                    f[name] = f:CreateTexture(nil, "ARTWORK")
                end
                f.art:AddMaskTexture(f:CreateMaskTexture())
                return f
            end)
            item.icon:SetSize(spec.iconSize or 36, spec.iconSize or 36)
            if spec.portrait then
                env.SetPortraitTexture(item.icon.art, spec.portrait, true)
            else
                item.icon.art:SetTexture(spec.icon)
            end
        end
        item.title = text(p, spec.title, spec.titleColor)
        item.right = spec.right and text(p, spec.right, spec.rightColor) or nil
        item.sub = spec.sub and text(p, spec.sub) or nil
        for _, one in ipairs(spec.tags or {}) do
            local tag = take(p, "tag", function()
                local f = env.CreateFrame("Frame", nil, p.body)
                f.text = words(f)
                return f
            end)
            tag.text:SetText(one[1])
            item.tags = item.tags or {}
            item.tags[#item.tags + 1] = tag
        end
        p.washColor = spec.wash
    end
    function Panel.Row(p, label, value, valueColor, labelColor)
        local item = add(p, { kind = "row", words = label })
        item.label = text(p, label, labelColor)
        item.value = value and text(p, value, valueColor) or nil
    end
    function Panel.Line(p, said, color)
        add(p, { kind = "line" }).fs = text(p, said, color)
    end
    function Panel.Gap(p, h)
        add(p, { kind = "gap", h = h or 6 })
    end
    function Panel.MakeBar(parent)
        local bar = env.CreateFrame("StatusBar", nil, parent)
        bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        for _, name in ipairs({ "back", "edge", "shade" }) do
            bar[name] = bar:CreateTexture(nil, "BACKGROUND")
        end
        return bar
    end
    -- spec: unit with health or power = true, else value and max; pair, h. DaylightUI runs it again every 0.1 s.
    function Panel.PaintBar(bar, spec)
        if spec.unit and spec.health then
            bar:SetMinMaxValues(0, env.UnitHealthMax(spec.unit))
            bar:SetValue(env.UnitHealth(spec.unit))
        elseif spec.unit and spec.power then
            bar:SetMinMaxValues(0, env.UnitPowerMax(spec.unit))
            bar:SetValue(env.UnitPower(spec.unit))
        else
            bar:SetMinMaxValues(0, spec.max or 1)
            bar:SetValue(spec.value or 0)
        end
    end
    function Panel.ShapeBar(bar, h)
        bar:SetHeight(h)
    end
    function Panel.Bar(p, spec)
        local item = add(p, { kind = "bar", h = spec.h or 4, spec = spec })
        spec.card = true
        item.bar = take(p, "bar", function()
            return Panel.MakeBar(p.body)
        end)
        Panel.PaintBar(item.bar, spec)
    end
    function Panel.UpdateBars(p)
        for i = 1, p.count do
            if p.items[i].kind == "bar" and p.items[i].spec.unit then
                Panel.PaintBar(p.items[i].bar, p.items[i].spec)
            end
        end
    end
    function Panel.Cut(p)
        p.cut = dui.API.GetSetting("Tooltip", "cardCut") and 12 or 0
    end
    function Panel.PaintLight(p)
        for _, texture in ipairs(p.light) do
            texture:SetShown(p.lightPair ~= nil and dui.API.GetSetting("Tooltip", "cardLight") == true)
        end
    end
    function Panel.PaintWash(p)
        for _, texture in ipairs(p.wash) do
            texture:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
            texture:SetShown(p.washColor ~= nil)
        end
    end
    -- As high as its items: 40 for a header, 20 for anything else, or panel.wide and panel.high of the spec.
    function Panel.Finish(p)
        local high = 32
        for i = 1, p.count do
            local item = p.items[i]
            if item.bar then
                item.bar:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -high)
                Panel.ShapeBar(item.bar, item.h)
            end
            high = high + (item.kind == "header" and 40 or item.h or 20)
        end
        p:SetSize(Panel.wide or 300, Panel.high or high)
        Panel.Cut(p)
        Panel.PaintLight(p)
        Panel.PaintWash(p)
        p.shell:Show()
        p:Show()
    end
    function Panel.RedrawPortrait() end
    function Panel.Parts(p)
        local parts = { panel = p, light = p.light, banner = p.wash }
        for i = 1, p.count do
            local item = p.items[i]
            if item.kind == "header" and not parts.title then
                parts.title, parts.icon = item.title, item.icon and item.icon.art or nil
            elseif item.kind == "bar" and not parts.bar then
                parts.bar = item.bar
            end
        end
        return parts
    end

    -- Whoever hooks one of them gets it in the log too, as DaylightUI calls them through the table.
    for _, name in ipairs({ "Begin", "Cut", "Level", "Finish" }) do
        local own = Panel[name]
        Panel[name] = function(...)
            Panel.log[#Panel.log + 1] = name
            return own(...)
        end
    end
    if not dui.fake.modules.Tooltip then
        dui.fake.addScope("Tooltip", { style = "rich", cardCut = true, cardLight = true })
    end
    dui.fake.modules.Tooltip.ns = { RichPanel = Panel }
    return Panel
end

function Card.tip(env)
    local tip = env.CreateFrame("GameTooltip", nil, env.UIParent)
    tip:Show()
    return tip
end

function Card.build(dui, Panel, tip, info, fill)
    local p = Panel.For(tip)
    Panel.Level(p)
    Panel.Begin(p, info and info.kind)
    if info then
        if info.kind == "unit" then
            Panel.Begin(p, "unit", { { 1, 0, 0 }, { 0, 0, 1 } })
        end
        if fill then
            fill(p)
        end
    end
    Panel.Finish(p)
    if info then
        dui.fake.paint("tooltip", p, Panel.Parts(p), info)
    end
    return p
end

return Card
