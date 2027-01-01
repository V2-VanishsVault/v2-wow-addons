-- The Cast Bar page (docs/plan/cast-bar.md, ADR-0160): the place of your cast bar between the frames, and more on it,
-- with an example above that draws both frames and the bar. Core/Plugin.lua declares the page.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" or not ns.CastBar then
    return
end

local API, Kit, CastBar, Words = ns.API, ns.PageKit, ns.CastBar, ns.CastWords
local PAGE, UNITS = "Lustre.castbar", "UnitFrames"
local WORDS = "cast bar castbar "
local page = ns.LookEdits.New(true)

local function get(key)
    return ns.Get("castBar." .. key)
end

local function save(key, value)
    page.Save({ { key = "castBar." .. key, value = value } })
end

local function theirs(path)
    return API.GetSetting(UNITS, path)
end

-- ---------------------------------------------------------------------------------------------
-- What keeps something from showing
-- ---------------------------------------------------------------------------------------------

-- DaylightUI's settings we stand on: what is wrong, in few words for a row and in full, and the click that sets it.
local NEEDS = {
    shown = {
        path = "playerCastbar.enabled",
        off = false,
        value = true,
        short = "Your cast bar is off in DaylightUI",
        label = "Your cast bar is off in DaylightUI",
        text = "Turn it on",
        desc = "The same as Show your cast bar, in DaylightUI under Unit Frames, Player.",
    },
    middle = {
        path = "playerCastbar.at",
        value = "middle",
        short = "Only between the frames",
        label = "Your cast bar is not between the frames",
        text = "Put it there",
        desc = "Sets Your cast bar position to Between your frame and the target's, in DaylightUI under Unit "
            .. "Frames, Player.",
    },
    name = {
        path = "playerCastbar.spell.show",
        off = false,
        value = true,
        short = "The spell name is off in DaylightUI",
        label = "The spell name is off in DaylightUI",
        text = "Turn it on",
        desc = "The same as Player spell name, in DaylightUI under Unit Frames, Player.",
    },
    icon = {
        path = "playerCastbar.showIcon",
        value = true, -- set with a click on a size
    },
    flash = {
        path = "casts.flash",
        off = false,
        value = true,
        short = "Show interrupts is off in DaylightUI",
        label = "Show interrupts is off in DaylightUI",
        text = "Turn it on",
        desc = "The same as Show interrupts, in DaylightUI under Unit Frames, Cast Bars.",
    },
}

local function missing(need)
    local now = theirs(need.path)
    if need.off ~= nil then
        return now == need.off
    end
    return now ~= need.value
end

local function set(need)
    page.Save({ { scope = UNITS, path = need.path, value = need.value } })
end

-- Nothing on the page works, and no click here can help.
local function broken()
    if ns.castBarError then
        return ns.ErrorWords("DaylightUI's cast bar is as it was")
    elseif not API.IsModuleEnabled(UNITS) then
        return "Unit Frames is off in DaylightUI, so its cast bar is not there. DaylightUI's options turn it on."
    elseif not CastBar.Works() then
        return "This version of DaylightUI is not one we know, so your cast bar stays as it is, at the top."
    end
end

-- The words for a row that cannot do anything now, or nil.
local function blocked(need)
    if broken() then
        return "Not available"
    elseif missing(NEEDS.shown) then
        return NEEDS.shown.short
    elseif need and missing(need) then
        return need.short
    end
end

-- Why there is no spell icon now: "switch" = ours between the frames is off, "theirs" = DaylightUI's is off, "place" =
-- there is none under your frame. nil while there is one. A click on a size turns on what the bar's place needs.
local function noIcon()
    local at = theirs("playerCastbar.at")
    if at == "middle" then
        return get("icon") ~= true and "switch" or nil
    elseif at == "above" or at == "free" then
        return missing(NEEDS.icon) and "theirs" or nil
    end
    return "place"
end

local function reason()
    local words = broken()
    if words then
        return { text = words }
    end
    for _, need in ipairs({ NEEDS.shown, NEEDS.middle }) do
        if missing(need) then
            return {
                text = need == NEEDS.shown and "Your cast bar is off in DaylightUI, so none of this shows."
                    or "Your cast bar is not between the frames, so Top, Bottom and the spell icon wait. "
                        .. "DaylightUI has that setting under Unit Frames, Player.",
                button = need.text,
                fix = function()
                    set(need)
                end,
            }
        end
    end
    if page.Waiting() then
        return { text = "DaylightUI moves the bar after the fight." }
    end
end

-- ---------------------------------------------------------------------------------------------
-- The live example
-- ---------------------------------------------------------------------------------------------

-- CastBar/Example.lua shows the real things. Where DaylightUI is off, or not as we know it, both frames and the bar are
-- drawn here in plain shapes instead, with the numbers DaylightUI has at first: the frames' height and slope, and the
-- bar's height.
local TALL, SLOPE, BAR = 43, 0.21, 27
local EXAMPLE, LEAST_FRAME, MOST_FRAME = 480, 60, 130
local EDGE, SPACE = 8, 12 -- above the frames, and between them and the second bar
local RIM = 2 -- the border of a larger icon, in two lines
local ICON = "Interface\\Icons\\Spell_Frost_FrostBolt02"
local SPELL, RANK, TARGET, KICKER = "Frostbolt", "Rank 3", "Defias Pillager", "Defias Magician"

-- A box with leaning ends: how far each corner is in from the box's side.
local function lean(texture, stage, left, top, wide, tall, ul, ur, ll, lr)
    texture:ClearAllPoints()
    texture:SetPoint("TOPLEFT", stage, "TOPLEFT", left, -top)
    texture:SetSize(math.max(1, wide), tall)
    texture:SetVertexOffset(1, ul, 0)
    texture:SetVertexOffset(2, ll, 0)
    texture:SetVertexOffset(3, -ur, 0)
    texture:SetVertexOffset(4, -lr, 0)
end

local function example(stage)
    local function box(layer, color, alpha)
        local texture = stage:CreateTexture(nil, layer)
        texture:SetColorTexture(color[1], color[2], color[3], alpha or 1)
        return texture
    end
    local BACK, HEALTH, POWER = { 0.08, 0.08, 0.1 }, { 0.27, 0.6, 0.33 }, { 0.2, 0.42, 0.78 }
    local function frame(words, side)
        local out = {
            back = box("BACKGROUND", BACK),
            health = box("BORDER", HEALTH),
            power = box("BORDER", POWER),
            text = Kit.Text(stage, "small", "TEXT"),
        }
        out.text:SetText(words)
        out.text:SetJustifyH(side)
        return out
    end
    local you, them = frame("You", "LEFT"), frame("Target", "RIGHT")
    local function newBar(color)
        local out = { back = box("BACKGROUND", BACK), fill = box("BORDER", color) }
        out.text = Kit.Text(stage, "small", "TEXT")
        out.text:SetWordWrap(false)
        return out
    end
    local bar, kicked = newBar({ 1, 1, 1 }), newBar({ 0.72, 0.2, 0.2 })
    local time, number = Kit.Text(stage, "small", "TEXT"), Kit.Text(stage, "tiny", "TEXT")
    time:SetText("1.2")
    number:SetText("48 ms")
    local icon = stage:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local rims = {}
    for i, gray in ipairs({ 0.04, 0.78 }) do
        rims[i] = stage:CreateTexture(nil, "ARTWORK", nil, i - 3)
        rims[i]:SetColorTexture(gray, gray, gray, 1)
        rims[i]:SetPoint("TOPLEFT", icon, "TOPLEFT", i - 1 - RIM, RIM + 1 - i)
        rims[i]:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", RIM + 1 - i, i - 1 - RIM)
    end

    local head = EDGE -- above the frames: more under an icon that stands out there

    -- The inner end leans, with its upper corner out.
    local function drawFrame(one, left, wide, right)
        local function part(texture, from, to)
            local top, low = SLOPE * from, SLOPE * to
            if right then
                lean(texture, stage, left, head + from, wide, to - from, 0, top, 0, low)
            else
                lean(texture, stage, left, head + from, wide, to - from, top, 0, low, 0)
            end
        end
        part(one.back, 0, TALL)
        part(one.health, 2, 28)
        part(one.power, 30, TALL - 2)
        one.text:ClearAllPoints()
        if right then
            one.text:SetPoint("LEFT", stage, "TOPLEFT", left + 8, -(head + 15))
        else
            one.text:SetPoint("RIGHT", stage, "TOPLEFT", left + wide - 8, -(head + 15))
        end
    end

    return function(wide)
        local each = math.max(LEAST_FRAME, math.min(MOST_FRAME, math.floor(wide * 0.27)))
        local bottom, cut = get("align") == "bottom", SLOPE * BAR
        local over = 0 -- how far a larger icon stands out of the bar, with its border
        if get("icon") == true then
            over = CastBar.Over(BAR)
        end
        local rim = over > 0 and RIM or 0
        head = EDGE + (bottom and 0 or over)
        drawFrame(you, 0, each, true)
        drawFrame(them, wide - each, each, false)

        local gap = bottom and CastBar.Gap(SLOPE * (TALL - BAR), SLOPE * TALL, cut) or CastBar.Gap(0, SLOPE * BAR, cut)
        local left, top = each + gap, head + (bottom and TALL - BAR or 0)
        local long = wide - 2 * left
        -- past = where the fill starts, behind a larger icon.
        local function drawBar(one, y, share, past)
            lean(one.back, stage, left, y, long, BAR, cut, cut, 0, 0)
            lean(one.fill, stage, left + past, y, (long - past) * share, BAR, past > 0 and 0 or cut, cut, 0, 0)
        end
        local lead = cut + 1 + SLOPE * over -- to the icon, along the leaning end
        local size = over > 0 and BAR + 2 * over or BAR - 2
        drawBar(bar, top, 0.6, over > 0 and lead + size or 0)
        API.PaintAccent(bar.fill, 0.9)

        local middle = -(top + BAR / 2)
        time:ClearAllPoints()
        time:SetPoint("RIGHT", stage, "TOPLEFT", left + long - cut - 4, middle)
        local stops = time
        number:SetShown(get("latency") == true)
        if get("latency") == true then
            number:ClearAllPoints()
            number:SetPoint("RIGHT", time, "LEFT", -4, 0)
            stops = number
        end
        icon:SetShown(get("icon") == true)
        local start = left + cut + 4
        if get("icon") == true then
            icon:ClearAllPoints()
            icon:SetPoint("TOPLEFT", stage, "TOPLEFT", left + lead + rim, over - rim - top - (over > 0 and 0 or 1))
            icon:SetSize(size - 2 * rim, size - 2 * rim)
            start = left + lead + size + 3
        end
        for _, line in ipairs(rims) do
            line:SetShown(over > 0)
        end
        bar.text:ClearAllPoints()
        bar.text:SetPoint("LEFT", stage, "TOPLEFT", start, middle)
        bar.text:SetPoint("RIGHT", stops, "LEFT", -4, 0)
        bar.text:SetFormattedText(
            Words.Compose(SPELL, Words.Rank(RANK, get("rank")), get("target") == true and TARGET or nil)
        )

        local low = bottom and over or 0 -- how far the icon reaches under the frames
        local tall = head + TALL + low + EDGE
        local again = get("kicker") == true
        for _, piece in pairs(kicked) do
            piece:SetShown(again)
        end
        if again then
            local y = head + TALL + low + SPACE
            drawBar(kicked, y, 1, 0)
            kicked.text:ClearAllPoints()
            kicked.text:SetPoint("LEFT", stage, "TOPLEFT", left + cut + 4, -(y + BAR / 2))
            kicked.text:SetPoint("RIGHT", stage, "TOPLEFT", left + long - cut - 4, -(y + BAR / 2))
            kicked.text:SetFormattedText(SPELL_INTERRUPTED_BY or "Interrupted by %s", KICKER)
            tall = y + BAR + EDGE
        end
        return tall,
            (bottom and "The bar ends where the frames end." or "The bar starts where the frames start.")
                .. (again and " Below: the same cast, interrupted." or "")
    end
end

local PLACES = {
    below = "The bar hangs under your frame.",
    above = "The bar is above your frame.",
    free = "The bar stands on its own.",
}

local function wordsFor(at)
    local words = PLACES[at]
        or get("align") == "bottom" and "The bar ends where the frames end."
        or "The bar starts where the frames start."
    return words .. (get("kicker") == true and " Every second cast is interrupted." or "")
end

local real -- the example with DaylightUI's own frames, or nil

local function make(stage)
    local ok, made = ns.Try(ns.CastExample.New, stage)
    real = ok and made or nil
    if real then
        ns.CastExample.Follow(stage)
    end
    local plain = not real and example(stage)
    return function(wide, room)
        if real then
            local drawn, tall, at = ns.Try(real.Draw, wide, room)
            if drawn then
                return tall, wordsFor(at)
            end
            real.Hide() -- the error is told once, and the page keeps an example
            real = nil
        end
        plain = plain or example(stage)
        return plain(math.min(wide, EXAMPLE))
    end
end

ns.Samples.castbar = Kit.Sample({
    title = function()
        return "Your cast bar"
    end,
    wide = function(width)
        return real and width or math.min(width, EXAMPLE)
    end,
    make = make,
    reason = reason,
})

-- ---------------------------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------------------------

local items = {}
local function add(row)
    items[#items + 1] = row
end

-- usable() = whether its tiles can be clicked; more = fields of the row that differ: also(steps) adds what else a click
-- sets, and none() is true while no tile is the one in use.
local function choice(key, label, search, list, usable, more)
    local tiles = {}
    for i, one in ipairs(list) do
        tiles[i] = {
            name = one.label,
            click = function()
                local steps = { { key = "castBar." .. key, value = one.id } }
                if more and more.also then
                    more.also(steps)
                end
                page.Save(steps)
            end,
        }
    end
    add(Kit.TileRow({
        label = label,
        title = label,
        search = WORDS .. search,
        height = 30,
        columns = more and more.columns or 3,
        width = more and more.width,
        tiles = tiles,
        state = function()
            local now = get(key)
            for i, one in ipairs(list) do
                if one.id == now and not (more and more.none and more.none()) then
                    return i, usable()
                end
            end
            return nil, usable()
        end,
    }))
end

local function switch(key, label, search, words, need)
    add(Kit.SwitchRow({
        label = label,
        search = WORDS .. search,
        at = 220,
        state = function()
            local why = blocked(need)
            return get(key) == true, not why, why or words
        end,
        click = function()
            save(key, get(key) ~= true)
        end,
    }))
end

local function with(need)
    return function()
        return not blocked(need)
    end
end

-- What one of DaylightUI's settings keeps away, with a click that sets it. only() = whether it matters now.
local function needRow(need, only)
    add({
        type = "button",
        label = need.label,
        text = need.text,
        desc = need.desc,
        func = function()
            set(need)
        end,
        hidden = function()
            return broken() ~= nil
                or need ~= NEEDS.shown and missing(NEEDS.shown)
                or not missing(need)
                or only ~= nil and not only()
        end,
    })
end

local function text(words, shown)
    add({
        type = "text",
        label = words,
        hidden = function()
            return not shown()
        end,
    })
end

add(page.UndoRow)
needRow(NEEDS.shown)
choice("align", "Between the frames", "top bottom position place edge align middle", {
    { id = "top", label = "Top, as DaylightUI has it" },
    { id = "bottom", label = "Bottom" },
}, with(NEEDS.middle))
needRow(NEEDS.middle)
text(
    "DaylightUI's slider Your cast bar up / down still moves it from there. The swing timers hang from the bar, so "
        .. "they reach below the frames. Do your frames end at different heights? Then the bar goes by yours.",
    function()
        return get("align") == "bottom" and not blocked(NEEDS.middle)
    end
)
switch("icon", "Spell icon between the frames", "icon picture", "In front of the spell name", NEEDS.middle)
choice("iconSize", "Spell icon size", "icon picture large larger bigger big scale", {
    { id = 1, label = "Normal" },
    { id = 1.25, label = "125%" },
    { id = 1.5, label = "150%" },
    { id = 1.75, label = "175%" },
    { id = 2, label = "200%" },
}, function()
    return not blocked() and noIcon() ~= "place"
end, {
    columns = 5,
    width = 90,
    none = function()
        return noIcon() ~= nil
    end,
    also = function(steps)
        -- Always, so that the icon is also there when the bar goes between the frames later.
        steps[2] = { key = "castBar.icon", value = true }
        if noIcon() == "theirs" then
            steps[3] = { scope = UNITS, path = NEEDS.icon.path, value = NEEDS.icon.value }
        end
    end,
})
text("Your cast bar shows no spell icon now. Pick a size to turn it on.", function()
    return not blocked() and (noIcon() == "switch" or noIcon() == "theirs")
end)
text(
    "Under your frame the cast bar has no spell icon. It has one between the frames, above your frame and on its own.",
    function()
        return not blocked() and noIcon() == "place"
    end
)
text(
    "At 150% the icon is one and a half times as tall as the bar. The bar itself stays as it is. While swing timers "
        .. "hang right under the bar, the icon lies over the start of the first one.",
    function()
        return not blocked() and noIcon() == nil and get("iconSize") ~= 1
    end
)
choice("rank", "Spell rank", "rank level number", {
    { id = "off", label = "Off" },
    { id = "full", label = "Frostbolt (Rank 3)" },
    { id = "short", label = "Frostbolt R3" },
}, with(NEEDS.name))
switch("target", "Target of your cast", "target name who heal", "Heal > Name", NEEDS.name)
needRow(NEEDS.name)
switch("kicker", "Who interrupted you", "interrupt kick name who", "Interrupted by Name", NEEDS.flash)
needRow(NEEDS.flash)
switch("latency", "Latency as a number", "latency lag ping delay ms", "Milliseconds, beside the cast time")

if type(API.OpenOptions) == "function" then
    text("DaylightUI has these for your cast bar itself. They are off until you turn them on there.", function()
        return broken() == nil
    end)
    for _, link in ipairs({
        { label = "Latency zone", path = "casts.latency", desc = "Tints the end of the bar by your delay." },
        { label = "Channel ticks", path = "casts.channelTicks", desc = "A line where each tick of a channel lands." },
        {
            label = "Instant casts",
            path = "casts.instant",
            desc = "The bar also comes out for a spell without a cast time.",
        },
    }) do
        add({
            type = "button",
            label = link.label,
            text = "Open in DaylightUI",
            desc = link.desc,
            func = function()
                API.OpenOptions("UnitFrames.castbars", link.path)
            end,
            hidden = function()
                return broken() ~= nil
            end,
        })
    end
end

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua).
function ns.ResetCastBar()
    local keys = {}
    for name in pairs(ns.Default("castBar")) do
        keys[#keys + 1] = "castBar." .. name
    end
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "Cast Bar", items = items })
