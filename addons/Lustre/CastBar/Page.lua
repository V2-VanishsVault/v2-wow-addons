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

-- Look by school (CastBar/SchoolLook.lua): whether it runs.
local School = ns.SchoolLook
local function schoolOn()
    return School ~= nil and ns.Get("castSchool.on") == true and not ns.castSchoolError
end

-- Of which school the example's spell is, or "".
local function schoolWords()
    for _, one in ipairs(schoolOn() and ns.CastSchools.LIST or {}) do
        if one.id == School.Playing() then
            return " The spell is of the school " .. one.label .. "."
        end
    end
    return ""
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
-- there is none under your frame. nil while there is one. A click on a size, a shape or the border turns on what the
-- bar's place needs (iconToo).
local function noIcon()
    local at = theirs("playerCastbar.at")
    if at == "middle" then
        return get("icon") ~= true and "switch" or nil
    elseif at == "above" or at == "free" then
        return missing(NEEDS.icon) and "theirs" or nil
    end
    return "place"
end

local function iconToo(steps)
    -- Ours always, so that the icon is also there when the bar goes between the frames later.
    steps[#steps + 1] = { key = "castBar.icon", value = true }
    if noIcon() == "theirs" then
        steps[#steps + 1] = { scope = UNITS, path = NEEDS.icon.path, value = NEEDS.icon.value }
    end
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
local RIM = 2 -- the border of the icon, in two lines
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
    local rims, masks = {}, {}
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
        local rim = CastBar.HasBorder() and RIM or 0
        head = EDGE + (bottom and 0 or over)
        drawFrame(you, 0, each, true)
        drawFrame(them, wide - each, each, false)

        local gap = bottom and CastBar.Gap(SLOPE * (TALL - BAR), SLOPE * TALL, cut) or CastBar.Gap(0, SLOPE * BAR, cut)
        local left, top = each + gap, head + (bottom and TALL - BAR or 0)
        local long = wide - 2 * left
        -- past = where the fill starts, behind an icon that is larger, round or has a border.
        local function drawBar(one, y, share, past)
            lean(one.back, stage, left, y, long, BAR, cut, cut, 0, 0)
            lean(one.fill, stage, left + past, y, (long - past) * share, BAR, past > 0 and 0 or cut, cut, 0, 0)
        end
        local lead = cut + 1 + SLOPE * over -- to the icon, along the leaning end
        local size = over > 0 and BAR + 2 * over or BAR - 2
        local round = CastBar.IsRound()
        local badge = get("icon") == true and (over > 0 or round or rim > 0)
        drawBar(bar, top, 0.6, badge and lead + size or 0)
        API.PaintAccent(bar.fill, 0.9)
        local spell = SPELL
        if schoolOn() then -- its colors and its spell: the decoration needs DaylightUI's own bar
            local school = School.Playing()
            spell = School.Spell(school, 0).text
            ns.Tints.Paint(bar.fill, (School.Colors(school)))
        end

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
        CastBar.Round(masks, stage, icon, round and size - 2 * rim or nil)
        for i, line in ipairs(rims) do
            line:SetShown(get("icon") == true and rim > 0)
            CastBar.Round(masks, stage, line, round and size - 2 * (i - 1) or nil)
        end
        bar.text:ClearAllPoints()
        bar.text:SetPoint("LEFT", stage, "TOPLEFT", start, middle)
        bar.text:SetPoint("RIGHT", stops, "LEFT", -4, 0)
        bar.text:SetFormattedText(
            Words.Compose(spell, Words.Rank(RANK, get("rank")), get("target") == true and TARGET or nil)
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
                .. schoolWords()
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
    return words .. schoolWords() .. (get("kicker") == true and " Every second cast is interrupted." or "")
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
    add(Kit.TileRow(page.Resets({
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
    }, "castBar." .. key)))
end

-- Only saves, so it is a row of DaylightUI's. needRow says below it what is missing.
local function switch(key, label, search, desc, need)
    add(Kit.Toggle({
        key = "castBar." .. key,
        label = label,
        desc = desc,
        search = WORDS .. search,
        disabled = function()
            return blocked(need) ~= nil
        end,
    }))
end

-- usable() for tiles: whether they can be clicked, and why not.
local function with(need)
    return function()
        local why = blocked(need)
        return not why, why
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

add(Kit.ChangedRow(PAGE))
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
switch(
    "icon",
    "Spell icon between the frames",
    "icon picture",
    "The icon of the spell, in front of its name.",
    NEEDS.middle
)
local function iconStop()
    return blocked() or noIcon() == "place" and "No spell icon under your frame" or nil
end
local function iconPossible()
    local why = iconStop()
    return not why, why
end
choice("iconSize", "Spell icon size", "icon picture large larger bigger big scale", {
    { id = 1, label = "Normal" },
    { id = 1.25, label = "125%" },
    { id = 1.5, label = "150%" },
    { id = 1.75, label = "175%" },
    { id = 2, label = "200%" },
}, iconPossible, { columns = 5, width = 90, none = noIcon, also = iconToo })
choice("iconShape", "Spell icon shape", "icon picture square circle round", {
    { id = "square", label = "Square" },
    { id = "round", label = "Circle" },
}, iconPossible, { none = noIcon, also = iconToo })
local function borderSeen()
    return noIcon() == nil and CastBar.HasBorder()
end
add(Kit.SwitchRow(page.Resets({
    label = "Border around the spell icon",
    desc = "Two thin lines, in the icon's shape. At first only a larger icon has them.",
    search = WORDS .. "icon picture border edge line",
    at = 220,
    state = function()
        local why = iconStop()
        return borderSeen(), not why, why or ""
    end,
    click = function()
        local steps = { { key = "castBar.iconBorder", value = borderSeen() and "off" or "on" } }
        if not borderSeen() then
            iconToo(steps)
        end
        page.Save(steps)
    end,
}, "castBar.iconBorder")))
text("Your cast bar shows no spell icon now. Pick a size or a shape to turn it on.", function()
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
switch(
    "target",
    "Target of your cast",
    "target name who heal",
    "Whom your spell is for, after its name: Heal > Name.",
    NEEDS.name
)
needRow(NEEDS.name)
switch(
    "kicker",
    "Who interrupted you",
    "interrupt kick name who",
    "The bar names who stopped your cast: Interrupted by Name.",
    NEEDS.flash
)
needRow(NEEDS.flash)
switch(
    "latency",
    "Latency as a number",
    "latency lag ping delay ms",
    "Your delay in milliseconds, beside the cast time."
)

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

-- ---------------------------------------------------------------------------------------------
-- Look by school
-- ---------------------------------------------------------------------------------------------

local looks = {}
local SCHOOL_WORDS = WORDS .. "school spell magic look "

local DECORATION = {
    fire = "Thin flames wind round the bar, with small tongues at its edges",
    frost = "Ice crystals at the corners, icicles below, and rime from both ends",
    arcane = "Elven runes circle the bar",
    shadow = "A wisp of smoke winds slowly round the bar",
    holy = "A thread of light winds round the bar, with a few motes",
    nature = "A vine winds round the bar. A lightning spell gets lightning",
    physical = "A glint runs round the bar, and sparks fly from the end of the fill",
}
local STRENGTHS = { 0.4, 0.55, 0.7, 0.85, 1 }

-- What the rows below the school are about: the one in the example.
local function focus()
    return (School.Playing())
end

local function schoolSetting(key)
    return ns.Get("castSchool." .. key)
end

local function saveSchool(key, value)
    page.Save({ { key = "castSchool." .. key, value = value } })
end

local function noSchool()
    return broken() ~= nil or not schoolOn()
end

-- key = its setting, or a function that gives it. desc = words, or a function that gives them.
local function schoolSwitch(key, label, desc, search, state, click, notShown)
    looks[#looks + 1] = Kit.SwitchRow(page.Resets({
        label = label,
        desc = desc,
        search = SCHOOL_WORDS .. search,
        at = 220,
        state = state,
        click = click,
        hidden = notShown,
    }, key))
end

local function schoolText(words, notShown)
    looks[#looks + 1] = {
        type = "text",
        label = words,
        hidden = function()
            return noSchool() or notShown ~= nil and notShown()
        end,
    }
end

-- Your class's schools come first.
local function schoolTiles()
    local tiles, names = {}, {}
    local list, own = School.Schools()
    for i, one in ipairs(list) do
        names[i] = one.label
        tiles[i] = {
            name = one.label,
            id = one.id,
            click = function()
                School.Play(one.id)
                Kit.Refresh()
            end,
        }
    end
    return tiles, table.concat(names, " "), own
end

local function schoolRows()
    schoolSwitch(
        "castSchool.on",
        "Look by school",
        "Your cast bar takes the look of each spell's school.",
        "fire frost arcane shadow holy nature physical color decoration",
        function()
            local why = ns.castSchoolError and "Not available" or blocked()
            return schoolOn(), not why, why or ""
        end,
        function()
            saveSchool("on", schoolSetting("on") ~= true)
        end
    )
    looks[#looks + 1] = {
        type = "text",
        label = function()
            return ns.ErrorWords("your cast bar has DaylightUI's own colors")
        end,
        hidden = function()
            return ns.castSchoolError == nil
        end,
    }

    local tiles, names = schoolTiles()
    looks[#looks + 1] = Kit.TileRow({
        label = "School",
        title = "School: click one to see its cast above",
        search = SCHOOL_WORDS .. names,
        width = 100,
        columns = 7,
        tiles = tiles,
        hidden = noSchool,
        state = function()
            for i, tile in ipairs(tiles) do
                if tile.id == focus() then
                    return i, true
                end
            end
            return nil, true
        end,
        paint = function(item, tile, each)
            local stops = School.Colors(tile.id)
            if not ns.Tints.Same(stops, item.stops) then
                item.stops, item.strips = stops, { stops }
            end
            Kit.Strips(item, item.strips, each)
        end,
    })
    schoolSwitch(
        function()
            return "castSchool." .. focus() .. ".art"
        end,
        "Decoration of this school",
        function()
            return DECORATION[focus()]
        end,
        "decoration animation flames ice runes smoke vines",
        function()
            return schoolSetting(focus() .. ".art") == true, true, ""
        end,
        function()
            local key = focus() .. ".art"
            saveSchool(key, schoolSetting(key) ~= true)
        end,
        noSchool
    )
    schoolSwitch("castSchool.fel", "Fel fire", "Your Fire spells burn green.", "fel green fire warlock", function()
        local usable = ns.Tints.Split(schoolSetting("fire.color")) == "school"
        return schoolSetting("fel") == true, usable, usable and "" or "Waits while Fire has a color of your choice"
    end, function()
        saveSchool("fel", schoolSetting("fel") ~= true)
    end, function()
        return noSchool() or not School.Warlock() or focus() ~= "fire"
    end)
    for _, row in
        ipairs(ns.LookColors.Rows(page.Resets({
            words = SCHOOL_WORDS,
            title = "Color of this school",
            first = function()
                return {
                    {
                        name = "Lustre's own",
                        word = "school",
                        colors = function()
                            return School.Own(focus()).fill
                        end,
                    },
                }
            end,
            get = function()
                return schoolSetting(focus() .. ".color")
            end,
            set = function(word)
                saveSchool(focus() .. ".color", word)
            end,
            hidden = noSchool,
            calm = true,
        }, function()
            return "castSchool." .. focus() .. ".color"
        end)))
    do
        looks[#looks + 1] = row
    end

    schoolText("Lustre's own colors are green for Nature, and blue for a lightning spell.", function()
        return focus() ~= "nature" or ns.Tints.Split(schoolSetting("nature.color")) ~= "school"
    end)

    local strengths = {}
    for i, amount in ipairs(STRENGTHS) do
        strengths[i] = {
            name = string.format("%d%%", amount * 100 + 0.5),
            click = function()
                saveSchool("amount", amount)
            end,
        }
    end
    looks[#looks + 1] = Kit.TileRow(page.Resets({
        label = "Strength of all decorations",
        title = "Strength of all decorations",
        search = SCHOOL_WORDS .. "strength strong faint size decoration",
        height = 30,
        width = 90,
        columns = #STRENGTHS,
        tiles = strengths,
        hidden = noSchool,
        state = function()
            for i, amount in ipairs(STRENGTHS) do
                if amount == schoolSetting("amount") then
                    return i, true
                end
            end
            return nil, true
        end,
    }, "castSchool.amount"))
    schoolText("Motion effects are off in DaylightUI, so the decorations stand still.", API.MotionOn)
    schoolText(
        "Crafts, mounts, the hearthstone and an interrupted cast look as DaylightUI paints them. An instant spell gets "
            .. "the colors only. A color you gave a single spell in DaylightUI stays, and its decoration takes it too."
    )
end

-- Every setting under a key, with the tables in it.
local function keysUnder(key, out)
    for name, value in pairs(ns.Default(key)) do
        if type(value) == "table" then
            keysUnder(key .. "." .. name, out)
        else
            out[#out + 1] = key .. "." .. name
        end
    end
    return out
end

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua).
function ns.ResetCastBar()
    page.Reset(keysUnder("castSchool", keysUnder("castBar", {})))
end

Kit.AddCard(PAGE, { label = "Cast Bar", items = items })
if School then
    schoolRows()
    Kit.AddCard(PAGE, { label = "Look by school", items = looks })
end
