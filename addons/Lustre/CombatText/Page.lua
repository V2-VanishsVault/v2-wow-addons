-- The Combat Text page (docs/plan/combat-text.md): above it a live example, then the settings. Core/Plugin.lua declares
-- the page.
--
-- "On your target" shows only once there is a CombatText/Target.lua, which gives ns.CombatTarget: until then nothing on
-- the page speaks of it, and its half of the example is not made.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Kit, Combat = ns.API, ns.PageKit, ns.CombatText
local Icons, Effects, Lines, Painter = ns.CombatIcons, ns.CombatEffects, ns.CombatLines, ns.CombatPainter
local PAGE = "Lustre.combattext"
local WORDS = "combat text numbers damage heal crit icon "
local MOST_WIDE, MOST_TALL = 560, 190 -- of the example
local EVERY = 0.6 -- seconds from one made-up hit to the next
local ICON = "Interface\\Icons\\"
local PLACES = { { id = "you", label = "On you" }, { id = "target", label = "On your target" } }

local page = ns.LookEdits.New(false)
local get = Combat.Get

local function key(name)
    return "combatText." .. name
end

local function save(name, value)
    page.Save({ { key = key(name), value = value } })
end

local function hasTarget()
    return ns.CombatTarget ~= nil
end

local function place()
    return hasTarget() and get("place") == "target" and "target" or "you"
end

local function theirsOff()
    return API.GetSetting("general", "sct.enabled") == false
end

local function theirsOn()
    page.Save({ { scope = "general", path = "sct.enabled", value = true } })
end

-- ---------------------------------------------------------------------------------------------
-- The live example
-- ---------------------------------------------------------------------------------------------

-- Made-up hits: a number or a word of the game, the school, the kind of line on you, the icon of the spell on a target.
local YOURS = {
    { amount = 412, school = 1, kind = "hit" },
    { amount = 684, school = 4, kind = "spell" },
    { amount = 1386, school = 1, kind = "hit", crit = true },
    { word = "DODGE", kind = "avoid" },
    { amount = 918, school = "heal", kind = "heal" },
    { amount = 1720, school = 32, kind = "spell", crit = true },
    { amount = 2140, school = "heal", kind = "heal", crit = true },
    { amount = 523, school = 16, kind = "spell" },
}
local THEIRS = {
    { amount = 642, school = 16, spell = ICON .. "Spell_Frost_FrostBolt02" },
    { amount = 318, school = 1, spell = Icons.SWORD },
    { amount = 1590, school = 4, crit = true, spell = ICON .. "Spell_Fire_Fireball02" },
    { word = "MISS", school = 1 },
    { amount = 205, school = 32, spell = ICON .. "Spell_Shadow_AbominationExplosion" },
    { amount = 1204, school = 16, crit = true, spell = ICON .. "Spell_Frost_FrostBolt02" },
    { amount = 447, school = 64, spell = ICON .. "Spell_Nature_StarFall" },
    { amount = 980, school = 1, crit = true, spell = Icons.SWORD },
}

local function yourIcon(hit)
    if not get("you.icons") then
        return nil
    end
    return hit.kind == "spell" and Icons.School(hit.school) or Icons.Kind(hit.kind)
end

local function theirIcon(hit)
    local way = get("target.icon")
    if way == "none" or hit.word then
        return nil
    end
    return way == "spell" and hit.spell or Icons.School(hit.school)
end

-- A stream of ours in a frame, fed with one of the lists while it is seen.
local function newStream(parent, hits, iconOf)
    local view = CreateFrame("Frame", nil, parent)
    view:SetClipsChildren(true)
    local root = CreateFrame("Frame", nil, view)
    root:SetSize(1, 1)
    local stage, look, clock, n = Lines.New(root), {}, EVERY, 0
    view:SetScript(
        "OnUpdate",
        Combat.Guard(function(_, elapsed)
            clock = clock + elapsed
            if clock < EVERY then
                return
            end
            clock, n = 0, n % #hits + 1
            local hit = hits[n]
            local line = Lines.Add(stage, look, hit.crit, false, hit.school)
            if hit.word then
                line.text:SetText(_G[hit.word] or hit.word)
            else
                Lines.Number(line.text, hit.amount)
            end
            Lines.Icon(line, iconOf(hit))
        end)
    )
    return {
        view = view,
        stage = stage,
        look = look,
        Draw = function(left, wide, tall)
            view:ClearAllPoints()
            view:SetPoint("TOPLEFT", parent, "TOPLEFT", left, 0)
            view:SetSize(wide, tall)
            root:SetPoint("CENTER", view, "BOTTOM", 0, tall * 0.28)
            Lines.Look(look)
            look.travel = math.min(look.travel, tall * 0.6) -- as far as there is room here
        end,
    }
end

-- DaylightUI's own example of its combat text, an internal. Our painter works on its lines by itself.
local function theirSample(parent)
    local make = type(ns.DUI.CombatText) == "table" and ns.DUI.CombatText.Sample
    if type(make) ~= "function" then
        return nil
    end
    local ok, sample = ns.Try(make, parent)
    if ok and type(sample) == "table" and type(sample.frame) == "table" and type(sample.Refresh) == "function" then
        return sample
    end
end

local shown = {} -- the streams of the example, to clear them when it goes

local function example(stage)
    local half = CreateFrame("Frame", nil, stage)
    half:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
    local real = theirSample(half)
    if real then
        real.frame:SetPoint("TOPLEFT", half, "TOPLEFT", 0, 0)
    end
    local you, them

    local function plain(wide, tall)
        if not you then
            you = newStream(half, YOURS, yourIcon)
            shown[#shown + 1] = you
        end
        you.Draw(0, wide, tall)
        you.look.crit, you.look.iconSize, you.look.colors = get("you.crit"), get("you.iconSize"), true
    end

    return function(wide, room)
        local tall = math.min(MOST_TALL, room or MOST_TALL)
        local both = hasTarget()
        local each = both and math.floor(wide / 2) or wide
        half:SetSize(each, tall)
        if real then
            local ok = ns.Try(real.Refresh, each, tall)
            if ok then
                Painter.Preview(real.frame)
            else
                real.frame:Hide()
                Painter.Preview(nil)
                real = nil
            end
        end
        if not real then
            plain(each, tall)
        end
        if both then
            if not them then
                them = newStream(stage, THEIRS, theirIcon)
                shown[#shown + 1] = them
            end
            them.Draw(each, wide - each, tall)
            return tall, "Left: on you. Right: on your target. The hits are made up."
        end
        return tall, "DaylightUI's combat text with what Lustre adds. The hits are made up."
    end
end

local function reason()
    if ns.combatTextError then
        return { text = ns.ErrorWords("DaylightUI's combat text is as it was") }
    elseif place() ~= "you" then
        return nil
    elseif get("you.on") ~= true then
        return {
            text = "Icons and animations on you are switched off.",
            button = "Turn them on",
            fix = function()
                save("you.on", true)
            end,
        }
    elseif theirsOff() then
        return {
            text = "DaylightUI's combat text is off, so there is nothing to add to.",
            button = "Turn it on",
            fix = theirsOn,
        }
    elseif not API.MotionOn() then
        return {
            text = "Motion effects is off in DaylightUI, so critical hits have no animation.",
            button = "Turn it on",
            fix = function()
                page.Save({ { scope = "general", path = "motion", value = true } })
            end,
        }
    end
end

ns.Samples.combattext = Kit.Sample({
    title = function()
        return hasTarget() and "Combat Text" or "On you"
    end,
    wide = function(width)
        return math.min(width, MOST_WIDE)
    end,
    make = example,
    reason = reason,
    onHide = function()
        Painter.Preview(nil)
        for _, stream in ipairs(shown) do
            Lines.Clear(stream.stage)
        end
    end,
})

-- ---------------------------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------------------------

local items = {}
local function add(row)
    items[#items + 1] = row
end

local function away(part, more)
    return function()
        return place() ~= part or more ~= nil and more()
    end
end

local function named(list)
    local out = {}
    for i, one in ipairs(list) do
        out[i] = one.label
    end
    return table.concat(out, " ")
end

local function toggle(name, label, desc, hidden)
    add(Kit.Toggle({ key = key(name), label = label, desc = desc, hidden = hidden }))
end

local function slider(name, label, min, max, step, desc, hidden, unit)
    add(Kit.Slider({
        key = key(name),
        label = label,
        desc = desc,
        min = min,
        max = max,
        step = step,
        unit = unit,
        hidden = hidden,
    }))
end

local function menu(name, label, list, desc, hidden)
    add(Kit.Dropdown({
        key = key(name),
        label = label,
        desc = desc,
        search = WORDS .. named(list),
        list = list,
        hidden = hidden,
    }))
end

-- Tiles with one moment of each animation round a number. "By school" shows that of shadow, which no other tile has.
local function critRow(part, title)
    local tiles = {}
    for i, style in ipairs(Effects.STYLES) do
        tiles[i] = {
            name = style.label,
            id = style.id,
            click = function()
                save(part .. ".crit", style.id)
            end,
        }
    end
    local SCHOOL = { school = 32, burst = 2, wave = 8, embers = 4, shards = 16, slash = 1, none = 1 }
    local row = {
        label = title,
        title = title,
        search = WORDS .. "critical animation " .. named(Effects.STYLES),
        hidden = away(part),
        width = 112,
        height = 88,
        columns = 7,
        tiles = tiles,
        state = function()
            local now = get(part .. ".crit")
            for i, tile in ipairs(tiles) do
                if tile.id == now then
                    return i, true
                end
            end
            return 1, true
        end,
        paint = function(item, tile, each)
            if not item.view then
                item.view = CreateFrame("Frame", nil, item.button)
                item.view:SetPoint("TOP", item.button, "TOP", 0, -3)
                item.view:SetClipsChildren(true)
                item.host = CreateFrame("Frame", nil, item.view)
                item.host:SetAllPoints(item.view)
                item.host:SetFrameLevel(item.view:GetFrameLevel() + 3)
                item.number = item.host:CreateFontString(nil, "OVERLAY")
                item.number:SetPoint("CENTER", item.host, "CENTER", 0, 0)
                item.number:SetFont(API.Font(), 18, "OUTLINE")
                item.number:SetText("1386")
                local color = Icons.Color(SCHOOL[tile.id])
                item.number:SetTextColor(color[1], color[2], color[3])
                Effects.Still(item.host, item.number, 17, tile.id, SCHOOL[tile.id])
            end
            item.view:SetSize(each - 8, 62)
        end,
    }
    add(Kit.TileRow(page.Resets(row, key(part .. ".crit"))))
end

add(Kit.ChangedRow(PAGE))
-- What the page is about, no setting: so it has no arrow and is no change.
add(Kit.MenuRow({
    label = "Settings for",
    search = WORDS .. named(PLACES),
    desc = "The numbers the rows below are about.",
    hidden = function()
        return not hasTarget()
    end,
    choices = function()
        return PLACES
    end,
    current = function()
        return place() == "target" and PLACES[2] or PLACES[1]
    end,
    choose = function(id)
        save("place", id)
    end,
}))

add(Kit.Toggle({
    key = key("you.on"),
    label = "Icons and animations on you",
    search = WORDS .. "on off switch enable",
    desc = "Adds to DaylightUI's combat text around you.",
    hidden = away("you"),
}))
add(page.UndoRow)

local function noIcons()
    return get("you.icons") ~= true
end
toggle("you.icons", "Icons", "The school of a spell, a sword for weapons, a shield for what you avoid.", away("you"))
slider("you.iconSize", "Icon size", 0.6, 2, 0.1, "Next to the size of the text.", away("you", noIcons), "x")
add({
    type = "text",
    label = "School colors is off in DaylightUI's combat text, so hits by spells have no icon.",
    hidden = away("you", function()
        return noIcons() or API.GetSetting("general", "sct.schoolColors") ~= false
    end),
})
critRow("you", "Critical hits and heals")
add({
    type = "text",
    label = "These play over DaylightUI's own look for critical hits. Its light and its underline are on its own page.",
    hidden = away("you"),
})
add({
    type = "button",
    label = "DaylightUI's combat text",
    desc = "Opens its page: which lines show, their size, their motion and the light of critical hits.",
    text = "Open",
    func = function()
        API.OpenOptions("combattext")
    end,
    hidden = away("you"),
})

menu("target.icon", "Icon", {
    { id = "spell", label = "Spell or school" },
    { id = "school", label = "School only" },
    { id = "none", label = "None" },
}, "What stands beside each number.", away("target"))
add({
    type = "text",
    label = "The game does not say which spell a number came from. Lustre shows your spell when only one fits, else "
        .. "its school. An enchant or a trinket can be mistaken for it.",
    hidden = away("target", function()
        return get("target.icon") ~= "spell"
    end),
})
slider(
    "target.iconSize",
    "Size of the icon",
    0.6,
    2,
    0.1,
    "Next to the size of the text.",
    away("target", function()
        return get("target.icon") == "none"
    end),
    "x"
)
menu("target.motion", "Motion", Lines.MOTIONS, "The way the numbers take.", away("target"))
slider("target.size", "Text size", 12, 50, 1, "The height of the numbers.", away("target"), "px")
slider("target.critSize", "Size of critical hits", 1, 2.5, 0.1, "Next to the size of other hits.", away("target"), "x")
slider("target.life", "How long it stays", 0.6, 4, 0.1, "Each number, on the screen.", away("target"), "s")
slider("target.travel", "Travel distance", 0, 400, 10, "How far a number moves.", away("target"), "px")
toggle("target.colors", "Color by school", "White when off.", away("target"))
critRow("target", "Critical hits on your target")
add({
    type = "button",
    label = "DaylightUI's damage numbers",
    desc = "Opens its page about the game's own numbers over what you hit.",
    text = "Open",
    func = function()
        API.OpenOptions("damage")
    end,
    hidden = away("target"),
})

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua).
function ns.ResetCombatText()
    local keys = {}
    local function collect(path, defaults)
        for name, value in pairs(defaults) do
            if type(value) == "table" then
                collect(path .. "." .. name, value)
            else
                keys[#keys + 1] = path .. "." .. name
            end
        end
    end
    collect("combatText", ns.Default("combatText"))
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "Combat Text", items = items })
