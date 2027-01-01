-- The Tooltips page (docs/plan/lustre-tooltips.md, ADR-0153): the picture on DaylightUI's tooltip card, with a real
-- card above it. Core/Plugin.lua declares the page.
--
-- DaylightUI draws the example's card with the code of its tooltips (RichPanel, an internal), on a plain frame of ours,
-- and our own draw function puts the picture on it. So the page shows what the game shows. Without that code there is
-- no example. It is a made-up player, creature, item or spell: a change of a setting picks the one it is seen on.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" or not ns.Tooltips then
    return
end

local API, Kit, Tints, Tooltips = ns.API, ns.PageKit, ns.Tints, ns.Tooltips
local PAGE, MODULE = "Lustre.tooltips", "Tooltip"
local WORDS = "tooltip tooltips hover mouse "
local page = ns.LookEdits.New(true)

local function get(key)
    return ns.Get("tooltips." .. key)
end

local function save(key, value)
    page.Save({ { key = "tooltips." .. key, value = value } })
end

-- ---------------------------------------------------------------------------------------------
-- What keeps the look from showing
-- ---------------------------------------------------------------------------------------------

local REASONS = {
    simple = {
        text = "This look needs DaylightUI's tooltip style Rich.",
        button = "Use Rich",
        fix = function()
            page.Save({ { scope = MODULE, path = "style", value = "rich" } })
        end,
    },
    pretty = {
        text = "PrettyTooltip draws your tooltips. To use Lustre's, switch it off in the AddOns list.",
    },
    aurora = {
        text = "Aurora draws your tooltips. To use Lustre's, switch off Enable Aurora Tooltip on Aurora's Tooltip page "
            .. "and reload.",
    },
    unknown = { text = "This look does not work with this version of DaylightUI." },
}

-- DaylightUI's Tooltips module is off: no card, so no picture. Its own switch asks first and then offers the reload. An
-- internal (the dot in its sidebar calls it): without it there are only the words.
local function switchedOff()
    local Options = ns.DUI.Options
    local text = "DaylightUI's tooltips are switched off, so Lustre's look has nothing to show on."
    if type(Options) ~= "table" or type(Options.ModuleState) ~= "function" or type(Options.SetModule) ~= "function" then
        return { text = text }
    end
    local ok, state = ns.Try(Options.ModuleState, MODULE)
    if ok and state == "on" then
        return { text = "DaylightUI's tooltips start with the next reload (/rl)." }
    end
    return {
        text = text,
        button = ok and state == "off" and "Turn them on" or nil,
        fix = function()
            ns.Try(Options.SetModule, MODULE, true, API.RefreshOptions)
        end,
    }
end

local function reason()
    local status = Tooltips.Status()
    if status == "error" then
        return { text = ns.ErrorWords("DaylightUI draws its tooltips without a picture") }
    elseif status == "off" then
        return switchedOff()
    elseif REASONS[status] then
        return REASONS[status]
    elseif page.Waiting() then
        return { text = "Turning this look on or off waits for the end of the fight." }
    end
end

-- ---------------------------------------------------------------------------------------------
-- The live example
-- ---------------------------------------------------------------------------------------------

local CALLS = { "For", "Begin", "Header", "Gap", "Row", "Bar", "Finish" }
local ICON, ICON_INSET, UNDER_HEAD, OVER_BARS, BETWEEN_BARS = 38, 2, 16, 8, 3
local MANA_DARK, MANA_LIGHT = { 0.1, 0.25, 0.6 }, { 0.3, 0.55, 0.95 }
local BLOOD_DARK, BLOOD_LIGHT = { 0.5, 0.08, 0.07 }, { 0.92, 0.28, 0.2 }
local EPIC_DARK, EPIC_LIGHT = { 0.64, 0.21, 0.93 }, { 0.85, 0.62, 1 }
local FIRE_DARK, FIRE_LIGHT = { 0.72, 0.24, 0.05 }, { 1, 0.62, 0.2 }
-- What the example can be about, in the order of the tiles. card = DaylightUI's word for the kind of card, needs = the
-- setting that puts the picture there.
local KINDS = {
    { id = "player", label = "Player", title = "A player's tooltip", card = "unit", needs = "picture" },
    { id = "elite", label = "Elite", title = "An elite's tooltip", card = "mob", needs = "dragon" },
    { id = "rare", label = "Rare", title = "A rare creature's tooltip", card = "mob", needs = "dragon" },
    { id = "worldboss", label = "Boss", title = "A boss's tooltip", card = "mob", needs = "dragon" },
    { id = "item", label = "Item", title = "An item's tooltip", card = "item", needs = "icon" },
    { id = "spell", label = "Spell", title = "A spell's tooltip", card = "spell", needs = "icon" },
}
local ITEM_ICON, SPELL_ICON = "Interface\\Icons\\INV_Misc_Lantern_01", "Interface\\Icons\\Spell_Fire_FlameBolt"
local CREATURE_ICON = "Interface\\Icons\\INV_Misc_Head_Dragon_01"
-- Both are kept until a reload, never saved.
local class = "WARRIOR" -- of the made-up player
local shows = KINDS[1]
-- How wide each kind of card came out last. Before that, DaylightUI's own widths.
local cardWide = { unit = 300, mob = 260, item = 290, spell = 270 }

local function showKind(id)
    for _, kind in ipairs(KINDS) do
        if kind.id == id then
            shows = kind
        end
    end
end

local function nameOf(picture)
    local names = type(LOCALIZED_CLASS_NAMES_MALE) == "table" and LOCALIZED_CLASS_NAMES_MALE or {}
    return names[picture.class] or picture.label
end

local function current()
    for i, picture in ipairs(Tooltips.PICTURES) do
        if picture.class == class then
            return picture, i
        end
    end
end

-- DaylightUI's own card on a frame of ours, or nil.
local function newCard(stage)
    local Panel = ns.Internal(MODULE, "RichPanel")
    if not Panel then
        return nil
    end
    for _, name in ipairs(CALLS) do
        if type(Panel[name]) ~= "function" then
            return nil
        end
    end
    local holder = CreateFrame("Frame", nil, stage)
    holder:SetSize(1, 1)
    holder:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
    local card = Panel.For(holder)

    local function player(ink)
        local name = nameOf((current()))
        local pair = Tints.ClassPair(class)
        local dark, light = pair[1], pair[#pair]
        local color = { API.ClassColor(class) }
        local head = {
            title = "Wren Ashdown",
            tags = { { name, color, color } },
            wash = color,
            right = "60",
            rightColor = ink.VALUE,
        }
        local Players = ns.Internal(MODULE, "RichPlayers")
        if Players and type(Players.Icon) == "function" then
            head.icon, head.iconCoords = Players.Icon(class)
            head.iconSize, head.iconInset, head.iconTile = ICON, ICON_INSET, { dark, light }
        end
        Panel.Begin(card, "unit", { light, dark })
        Panel.Header(card, head)
        Panel.Gap(card, UNDER_HEAD)
        Panel.Row(card, "Guild", "The Lamplighters", ink.TEXT)
        Panel.Row(card, "Zone", "Westfall", ink.TEXT)
        Panel.Row(card, "Item level", "54", ink.VALUE)
        Panel.Gap(card, OVER_BARS)
        Panel.Bar(card, { value = 82, max = 100, pair = { dark, light }, h = 7 })
        Panel.Gap(card, BETWEEN_BARS)
        Panel.Bar(card, { value = 60, max = 100, pair = { MANA_DARK, MANA_LIGHT }, h = 4 })
    end

    local function creature(ink)
        Panel.Begin(card, "mob", { BLOOD_LIGHT, BLOOD_DARK })
        Panel.Header(card, {
            icon = CREATURE_ICON,
            iconSize = ICON,
            title = "Old Cindermaw",
            tags = { { shows.label, BLOOD_LIGHT, BLOOD_LIGHT } },
            right = "58",
            rightColor = ink.VALUE,
        })
        Panel.Gap(card, UNDER_HEAD)
        Panel.Row(card, "Targeting", "Wren Ashdown", ink.TEXT)
        Panel.Row(card, "Zone", "Burning Steppes", ink.TEXT)
        Panel.Gap(card, OVER_BARS)
        Panel.Bar(card, { value = 78, max = 100, pair = { BLOOD_DARK, BLOOD_LIGHT }, h = 7 })
    end

    local function item(ink)
        Panel.Begin(card, "item", { EPIC_LIGHT, EPIC_DARK }, true)
        Panel.Header(card, {
            icon = ITEM_ICON,
            iconSize = ICON,
            iconEdge = EPIC_DARK,
            title = "Lantern of the Long Road",
            titleColor = EPIC_DARK,
            tags = { { "Off hand", EPIC_LIGHT, EPIC_LIGHT } },
            wash = EPIC_DARK,
        })
        Panel.Gap(card, UNDER_HEAD)
        Panel.Row(card, "Item level", "62", ink.VALUE)
        Panel.Row(card, "Intellect", "+12", ink.TEXT)
        Panel.Row(card, "Stamina", "+9", ink.TEXT)
        Panel.Row(card, "Spirit", "+14", ink.TEXT)
    end

    local function spell(ink)
        Panel.Begin(card, "spell", { FIRE_LIGHT, FIRE_DARK })
        Panel.Header(card, {
            icon = SPELL_ICON,
            iconSize = ICON,
            title = "Ember Lance",
            tags = { { "Fire", FIRE_LIGHT, FIRE_LIGHT } },
        })
        Panel.Gap(card, UNDER_HEAD)
        Panel.Row(card, "Cast", "2.5 sec", ink.TEXT)
        Panel.Row(card, "Cost", "120 Mana", ink.TEXT)
        Panel.Row(card, "Range", "30 yd", ink.TEXT)
        Panel.Row(card, "Damage", "412 to 448", ink.VALUE)
    end

    local fills = { unit = player, mob = creature, item = item, spell = spell }

    -- What our picture is about, or nil while the switches leave the card alone.
    local function picture()
        if get("on") ~= true or get(shows.needs) ~= true then
            return nil
        elseif shows.card == "unit" then
            return { class = class }
        elseif shows.card == "mob" then
            return { rank = shows.id }
        end
        return { icon = shows.card == "item" and ITEM_ICON or SPELL_ICON }
    end

    return {
        -- Lays it out into the room there is. Answers its height.
        Draw = function(wide, room)
            holder:Show()
            fills[shows.card](API.Colors())
            Panel.Finish(card)
            Tooltips.Example(card, picture())
            local scale = card:GetScale()
            local across, down = card:GetWidth() * scale, card:GetHeight() * scale
            local low = math.min(1, (room or down) / down)
            local fit = math.min(low, wide / across)
            holder:SetScale(fit)
            holder:SetSize(across, down)
            local came = math.ceil(across * low)
            if came ~= cardWide[shows.card] then
                -- The words beside it were given their place by the width from before.
                cardWide[shows.card] = came
                C_Timer.After(0, API.RefreshOptions)
            end
            return math.ceil(down * fit)
        end,
        Hide = function()
            holder:Hide()
        end,
    }
end

-- DaylightUI's tooltips must be on: its card reads their settings.
local function canDraw()
    return API.TooltipStyle() ~= nil and not ns.tooltipsError
end

local OFF = {
    picture = "Class pictures are off, so a player's card is DaylightUI's own.",
    dragon = "The dragon is off, so a creature's card is DaylightUI's own.",
    icon = "Large icons are off, so the card of an item or a spell is DaylightUI's own.",
}
local ON = {
    unit = "A made-up player, with the picture of the class behind the text.",
    mob = "A made-up creature, with the dragon behind the text.",
    item = "A made-up item, with its icon behind the text.",
    spell = "A made-up spell, with its icon behind the text.",
}

local function wordsFor()
    if get("on") ~= true then
        return "DaylightUI's own card, as it is now. Turn on Lustre's look to see the picture."
    elseif get(shows.needs) ~= true then
        return OFF[shows.needs]
    end
    return ON[shows.card] .. " Real tooltips change with the next one you open."
end

local function make(stage)
    local card, tried
    return function(wide, room)
        if canDraw() and not tried then
            tried = true
            local ok, made = ns.Try(newCard, stage)
            card = ok and made or nil
        end
        if card and canDraw() then
            local ok, tall = ns.Try(card.Draw, wide, room)
            if ok then
                return tall, wordsFor()
            end
            card.Hide() -- the error is told once, and the page goes on without an example
            card = nil
        elseif card then
            card.Hide()
        end
        return 0, "Point at a player to see it."
    end
end

ns.Samples.tooltips = Kit.Sample({
    title = function()
        return shows.title
    end,
    wide = function(width)
        return math.min(width, cardWide[shows.card])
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

local function on()
    return get("on") == true and not ns.tooltipsError
end

local function lookOff()
    return not on()
end

local function toggle(key, label, search, desc)
    add(Kit.Toggle({
        key = "tooltips." .. key,
        label = label,
        desc = desc,
        search = WORDS .. search,
        disabled = lookOff,
    }))
end

-- usable() -> whether the tiles can be clicked, and the words that say why not.
local function choice(key, label, search, list, usable, width, columns)
    local tiles = {}
    for i, one in ipairs(list) do
        tiles[i] = {
            name = one.label,
            click = function()
                save(key, one.id)
            end,
        }
    end
    local row = {
        label = label,
        title = label,
        search = WORDS .. search,
        height = 30,
        width = width,
        columns = columns,
        tiles = tiles,
        state = function()
            local now = get(key)
            for i, one in ipairs(list) do
                if one.id == now then
                    return i, usable()
                end
            end
            return nil, usable()
        end,
    }
    add(Kit.TileRow(page.Resets(row, "tooltips." .. key)))
end

local function needsLook()
    return on(), get("on") ~= true and "Lustre's look on tooltips is off." or nil
end

add(Kit.ChangedRow(PAGE))
add(page.UndoRow)
-- A row of ours: after a click in a fight the page says that the change waits for its end (page.Waiting).
add(Kit.SwitchRow(page.Resets({
    label = "Lustre's look on tooltips",
    search = WORDS .. "look enable",
    desc = "Pictures on DaylightUI's tooltip card.",
    state = function()
        return get("on") == true, not ns.tooltipsError, ""
    end,
    click = function()
        save("on", get("on") ~= true)
    end,
}, "tooltips.on")))

-- A change of a setting shows what it is about, also one from Undo. Asked of SettingChanged: in a fight it comes at
-- once, and the page's own way (ns.OnSetting) after it.
local ABOUT = {
    ["tooltips.picture"] = "player",
    ["tooltips.color"] = "player",
    ["tooltips.dragon"] = "elite",
    ["tooltips.icon"] = "item",
}
local NEEDS = { player = "picture", elite = "dragon", item = "icon" }
-- These are seen on every card with a picture: the example leaves one without.
local ON_ANY = { ["tooltips.on"] = true, ["tooltips.strength"] = true }
local function withPicture()
    for _, id in ipairs(get(shows.needs) ~= true and { "player", "elite", "item" } or {}) do
        if get(NEEDS[id]) == true then
            return id
        end
    end
end
local resetting = false
ns.me.On("SettingChanged", function(scope, path)
    if scope ~= "Lustre" or resetting then
        return
    end
    local id = ABOUT[path] or ON_ANY[path] and withPicture()
    if id and shows.needs ~= NEEDS[id] then
        showKind(id)
        Kit.Refresh()
    end
end)

local kindTiles = {}
for i, kind in ipairs(KINDS) do
    kindTiles[i] = {
        name = kind.label,
        click = function()
            shows = kind
            Kit.Refresh()
        end,
    }
end
add(Kit.TileRow({
    label = "The example shows",
    title = "The example shows",
    search = WORDS .. "example preview player elite rare boss item spell",
    height = 30,
    width = 100,
    columns = 6,
    tiles = kindTiles,
    state = function()
        for i, kind in ipairs(KINDS) do
            if kind == shows then
                return i, true
            end
        end
    end,
}))

local classTiles = {}
for i, picture in ipairs(Tooltips.PICTURES) do
    classTiles[i] = {
        name = nameOf(picture),
        click = function()
            class = picture.class
            showKind("player")
            Kit.Refresh()
        end,
    }
end
add(Kit.TileRow({
    label = "Class in the example",
    title = "Class in the example",
    search = WORDS .. "class example preview",
    height = 30,
    width = 120,
    columns = 5,
    tiles = classTiles,
    state = function()
        local _, i = current()
        return i, true
    end,
}))

toggle("picture", "Class pictures on players", "class player picture", "Behind the text, at the right.")
choice("color", "Color of the picture", "color class accent", {
    { id = "class", label = "Class color" },
    { id = "accent", label = "Accent" },
    { id = "own", label = "Its own colors" },
}, function()
    if on() and get("picture") ~= true then
        return false, "Class pictures on players are off."
    end
    return needsLook()
end, 150, 3)
local strengths = {}
for i, percent in ipairs(Tooltips.STRENGTHS) do
    strengths[i] = { id = percent, label = percent .. "%" }
end
choice("strength", "Strength", "strength opacity alpha faint", strengths, needsLook, 90, 5)
toggle(
    "dragon",
    "Dragon on elites, rares and bosses",
    "dragon elite rare boss",
    "Gold for an elite, silver for a rare, red for a boss."
)
toggle("icon", "Large icon on items and spells", "icon item spell", "Its own icon, faint behind the text.")
add({ type = "text", label = "The border of tooltips comes from the Borders page." })
add({
    type = "button",
    label = "Border of tooltips",
    text = "Open Borders",
    desc = "Opens Lustre's Borders page.",
    func = function()
        API.OpenOptions("Lustre.borders")
    end,
})

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua).
function ns.ResetTooltips()
    local keys = {}
    for name in pairs(ns.Default("tooltips")) do
        keys[#keys + 1] = "tooltips." .. name
    end
    resetting = true -- many settings at once: the example goes back to the player
    showKind("player")
    ns.Try(page.Reset, keys)
    resetting = false
end

Kit.AddCard(PAGE, { label = "Tooltips", items = items })
