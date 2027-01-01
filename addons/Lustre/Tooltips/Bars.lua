-- A piece of Lustre's tooltips (the top of Tooltips.lua says what that is): health and power bars that look like the
-- player's unit frames. You and friendly players have the texture, the colors and the empty part of the Player frame,
-- everyone else those of the Target frame.
--
-- Each is a bar of ours, made with DaylightUI's Style.Bar in the slot of that frame: so it follows the picked texture,
-- and our 3D looks find it. It lies over DaylightUI's own bar, which is clear meanwhile and gets its alpha back at each
-- Begin: it may be the bar of a quest next. The colors are painted by DaylightUI's own functions for the unit frames,
-- with a small table of ours in place of a frame (fields: see entryFor).
--
-- Values are secret in a fight. They go from bar to bar and are never looked at.
--
--   ns.Tooltips.BarsMissing()   why there can be no such bars: "off" = DaylightUI's unit frames are off, "unknown" =
--                               not in this version of DaylightUI, nil = there can be
local _, ns = ...
if not ns.me or not ns.Tooltips then
    return
end

local API, me, DUI, Tooltips = ns.API, ns.me, ns.DUI, ns.Tooltips
local UNITS = "UnitFrames"
-- What we call by name of DaylightUI's internals.
local STYLE = { "Bar", "BarBack", "PowerColor" }
local PAINTERS = { "PaintHealth", "PaintPower", "SetBarColor", "HealthMode", "UnitColor", "ReactionColor" }

local WEAK = { __mode = "k" }
local live = false
local hooks = {}
local ours = setmetatable({}, WEAK) -- card -> its entries, by look and kind ("player health")
local over = setmetatable({}, WEAK) -- a bar of DaylightUI's -> the entry that lies over it now

local function plain(value)
    if issecretvalue(value) then
        return nil
    end
    return value
end

local function has(tbl, names)
    for _, name in ipairs(type(tbl) == "table" and names or {}) do
        if type(tbl[name]) ~= "function" then
            return false
        end
    end
    return type(tbl) == "table"
end

local function richPanel()
    local Panel = ns.Internal("Tooltip", "RichPanel")
    return has(Panel, { "ShapeBar" }) and Panel or nil
end

function Tooltips.BarsMissing()
    if not API.IsModuleEnabled(UNITS) then
        return "off"
    end
    local UF = ns.Internal(UNITS, "UF")
    if has(UF, PAINTERS) and type(UF.colors) == "table" and has(DUI.Style, STYLE) and richPanel() then
        return nil
    end
    return "unknown"
end

local function wanted()
    return ns.Get("tooltips.bars") == true and Tooltips.BarsMissing() == nil
end

-- ---------------------------------------------------------------------------------------------
-- Colors
-- ---------------------------------------------------------------------------------------------

-- The modes of the Player frame that are only for yourself.
local ONLY_YOU = { daylight = true, accent = true }

-- The Target frame's gradient runs the other way. DaylightUI would do that for a frame of the unit "target", and take
-- the color from whoever you target. So for that look we paint the two gradients ourselves.
local function paintMirrored(UF, entry)
    local Gradients, mode = DUI.Gradients, UF.HealthMode(entry)
    if entry.state or UF.colors.mirrorGradient == false or not has(Gradients, { "Paint", "PaintStops", "KeyFor" }) then
        return false
    elseif mode == "classGradient" then
        local key = type(UF.GradientKey) == "function" and UF.GradientKey(entry) or Gradients.KeyFor(entry.unitToken)
        Gradients.Paint(entry.health, key, UF.SetBarColor, true)
        return true
    elseif mode == "customGradient" and type(UF.HealthStops) == "function" then
        Gradients.PaintStops(entry.health, UF.HealthStops(entry), UF.SetBarColor, true)
        return true
    end
    return false
end

local function paintHealth(UF, entry, who, percent)
    local r, g, b
    if entry.test then
        if who.class then
            r, g, b = API.ClassColor(who.class)
        else
            r, g, b = UF.ReactionColor(entry.test.reaction)
        end
    elseif entry.state and type(UF.StateColor) == "function" then
        r, g, b = UF.StateColor(entry.state)
    else
        r, g, b = UF.UnitColor(entry.unitToken)
    end
    if entry.look ~= "target" or not paintMirrored(UF, entry) then
        UF.PaintHealth(entry, r, g, b, percent)
    end
end

-- "target" and "player" are only words here: how the gradient runs, and your stance.
local function paintPower(UF, entry, who, token)
    local unit = entry.look == "target" and "target" or who.self and "player" or entry.unitToken
    UF.PaintPower(entry.power, token, unit, entry)
end

-- ---------------------------------------------------------------------------------------------
-- The bars
-- ---------------------------------------------------------------------------------------------

-- An entry stands in for a unit frame: health or power = the bar, unitToken, state ("dead", "ghost", "offline"),
-- test = { class, reaction } for someone made up, and the frame's own colors under the names DaylightUI gives them.
local function entryFor(UF, card, like, look, kind)
    local set = ours[card] or {}
    ours[card] = set
    local entry = set[look .. " " .. kind]
    if not entry then
        local media = type(UF.MEDIA) == "table" and UF.MEDIA[look]
        local slot = type(media) == "table" and type(media.bars) == "table" and media.bars[kind]
        local bar = DUI.Style.Bar(like:GetParent(), nil, slot or "uf." .. look .. "." .. kind)
        bar:EnableMouse(false)
        bar.back = DUI.Style.BarBack(bar) -- these two are what DaylightUI's ShapeBar cuts
        bar.edge = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
        entry = { look = look, kind = kind, bar = bar, [kind] = bar }
        set[look .. " " .. kind] = entry
    end
    return entry
end

-- The colors of that frame's own page.
local function readLook(UF, entry, you)
    local frame = API.GetSetting(UNITS, entry.look)
    frame = type(frame) == "table" and frame or {}
    if entry.kind == "health" then
        local mode = frame.colorHealth
        entry.healthMode = (you or not ONLY_YOU[mode]) and mode or "global"
        entry.healthCustom, entry.healthStops = frame.colorHealthCustom, frame.colorHealthGradient
    else
        entry.powerMode, entry.powerCustom, entry.powerStops =
            frame.colorPower, frame.colorPowerCustom, frame.colorPowerGradient
    end
    if type(UF.BackLook) == "function" then
        entry.bar.backLook = UF.BackLook(frame, entry.kind == "health" and "Health" or "Power")
    end
end

-- Range and value, unread: both may be secret.
local function follow(entry, bar)
    entry.bar:SetMinMaxValues(bar:GetMinMaxValues())
    entry.bar:SetValue(bar:GetValue())
end

local function cover(Panel, UF, card, item, who, kind, token)
    local bar, made = item.bar, Tooltips.Place(card) == "page"
    local entry = entryFor(UF, card, bar, who.look == "player" and "player" or "target", kind)
    local mine, spec = entry.bar, item.spec
    entry.unitToken = who.self and "player" or spec.unit or who.unit
    entry.test = made and { class = who.class, reaction = who.friend and 5 or 2 } or nil
    entry.state = not made and type(UF.UnitState) == "function" and UF.UnitState(entry.unitToken) or nil
    readLook(UF, entry, who.self)

    mine:ClearAllPoints()
    mine:SetAllPoints(bar)
    mine:SetFrameLevel(bar:GetFrameLevel() + 1)
    local dark = DUI.Style.BORDER or { 0, 0, 0 }
    mine.edge:SetColorTexture(dark[1], dark[2], dark[3], 1)
    Panel.ShapeBar(mine, item.h)
    follow(entry, bar)
    if kind == "health" then
        local percent = made and type(spec.value) == "number" and 100 * spec.value / (spec.max or 1) or nil
        paintHealth(UF, entry, who, percent)
    else
        paintPower(UF, entry, who, token)
    end
    mine:Show()
    over[bar], entry.over = entry, bar
    bar:SetAlpha(0) -- last: after an error DaylightUI's own is still there
end

-- What a bar of a real card shows, and the power's name.
local function kindOf(spec)
    if spec.health then
        return "health"
    elseif spec.power then
        local token = plain((select(2, UnitPowerType(spec.unit))))
        return type(token) == "string" and "power" or nil, token
    end
end

local function draw(card, who)
    local Panel = richPanel()
    if who.kind ~= "unit" or type(card.items) ~= "table" or not wanted() then
        return
    elseif type(Panel.Owned) == "function" and Panel.Owned("bar") then
        return -- another plugin paints DaylightUI's bar
    end
    local UF, made, seen = ns.Internal(UNITS, "UF"), Tooltips.Place(card) == "page", 0
    for _, item in ipairs(card.items) do
        local spec = item.kind == "bar" and item.bar and item.spec
        local kind, token
        if spec and made then -- of the page: the first is health, the second power
            seen = seen + 1
            kind, token = seen == 1 and "health" or seen == 2 and "power" or nil, "MANA"
        elseif spec and spec.unit and not spec.duration then
            kind, token = kindOf(spec)
        end
        if kind then
            cover(Panel, UF, card, item, who, kind, token)
        end
    end
end

local function uncover(card)
    local set = ours[card]
    if not set then
        return
    end
    for _, entry in pairs(set) do
        entry.bar:Hide()
        local theirs = entry.over
        if theirs then
            entry.over, over[theirs] = nil, nil
            theirs:SetAlpha(1)
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- The piece
-- ---------------------------------------------------------------------------------------------

-- DaylightUI's words for a bar, with our height: a copy. nil when nothing changes.
local function higher(card, spec)
    local place = Tooltips.Place(card)
    local made = place == "page" and Tooltips.Made(card)
    local unit = made and made.kind == "unit" or place == "game" and spec.unit and (spec.health or spec.power)
    if not unit or spec.duration or not wanted() then
        return nil
    end
    local copy = {}
    for key, value in pairs(spec) do
        copy[key] = value
    end
    copy.h = math.floor((spec.h or 4) * Tooltips.Number("barSize", 1, 3) + 0.5)
    return copy
end

local guard
guard = Tooltips.Add({
    field = "tooltipBarsError",
    label = "the bars like your unit frames",
    Start = function(Panel)
        if type(Panel.PaintBar) ~= "function" or type(Panel.Bar) ~= "function" then
            return
        end
        -- DaylightUI gives a bar its values every 0.1 seconds.
        local handle = me.Hook(
            Panel,
            "PaintBar",
            guard(function(bar)
                local entry = over[bar]
                if not entry then
                    return
                end
                follow(entry, bar)
                local UF = entry.kind == "health" and ns.Internal(UNITS, "UF")
                if UF and type(UF.ApplyGradient) == "function" then
                    UF.ApplyGradient(entry) -- nothing unless the color goes by health
                end
            end)
        )
        if type(handle) ~= "table" then
            return -- without it ours would stand still
        end
        hooks[1], live = handle, true
        local changed
        local change = guard(function(card, spec)
            changed = higher(card, spec)
        end)
        handle = me.Wrap(Panel, "Bar", function(make, card, spec, ...)
            changed = nil
            change(card, spec)
            return make(card, changed or spec, ...)
        end)
        hooks[2] = type(handle) == "table" and handle or nil
    end,
    Stop = function()
        live = false
        local old = hooks
        hooks = {}
        for _, handle in ipairs(old) do
            me.Unhook(handle)
        end
        for card in pairs(ours) do
            uncover(card)
        end
    end,
    Begin = uncover,
    Bar = higher,
    Paint = function(card, _, _, who)
        if live then
            draw(card, who)
        end
    end,
    Example = function(card, _, who)
        draw(card, who)
    end,
})
