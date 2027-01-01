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
    elseif #Tooltips.Broken() > 0 then
        return {
            text = ns.ErrorWords("DaylightUI draws its tooltips without " .. table.concat(Tooltips.Broken(), ", ")),
        }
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
-- How far the dragon at size 1 stands out above the card and at its right (the head of Portraits.lua has its size).
local ABOVE, BESIDE = 24, 24
local HERB_DARK, HERB_LIGHT = { 0.16, 0.42, 0.14 }, { 0.45, 0.8, 0.35 }
local ICONS = "Interface\\Icons\\"
local CREATURE_ICON = ICONS .. "INV_Misc_Head_Dragon_01"

-- What the example can be about, in the order of the tiles. fill = who draws the card (FILL; the id when left
-- out), card = DaylightUI's word
-- for the kind of card, behind = the setting that puts a picture behind its text, icon = that of a made-up thing.
local KINDS = {
    { id = "player", label = "Player", title = "A player's tooltip", card = "unit" },
    { id = "enemy", label = "Enemy player", title = "An enemy player's tooltip", card = "unit", fill = "player" },
    { id = "creature", label = "Creature", title = "A creature's tooltip", card = "mob" },
    { id = "elite", label = "Elite", title = "An elite's tooltip", card = "mob", fill = "creature" },
    { id = "rare", label = "Rare", title = "A rare creature's tooltip", card = "mob", fill = "creature" },
    { id = "boss", label = "Boss", title = "A boss's tooltip", card = "mob", fill = "creature" },
    { id = "item", label = "Item", title = "An item's tooltip", card = "item", icon = "INV_Misc_Lantern_01" },
    { id = "spell", label = "Spell", title = "A spell's tooltip", card = "spell", icon = "Spell_Fire_FlameBolt" },
    {
        id = "buff",
        label = "Buff",
        title = "A buff's tooltip",
        card = "spell",
        fill = "spell",
        icon = "Spell_Holy_WordFortitude",
    },
    {
        id = "macro",
        label = "Macro",
        title = "A macro's tooltip",
        card = "spell",
        fill = "spell",
        icon = "INV_Misc_Note_01",
    },
    { id = "object", label = "Object", title = "An object's tooltip", card = "node", thing = "herb" },
    { id = "quest", label = "Quest", title = "A tooltip with a quest", card = "other", thing = "gear" },
}
-- By card.
local BEHIND = {
    unit = "picture",
    mob = "creaturePicture",
    item = "icon",
    spell = "icon",
    node = "icon",
    other = "quest",
}
local BY_ID = {}
for _, kind in ipairs(KINDS) do
    BY_ID[kind.id] = kind
end

-- Whether the card of that kind has a picture behind its text now.
local function shown(kind)
    local value = get(BEHIND[kind.card] or "on")
    if kind.card == "mob" then
        return value == "all" or value == "ranks" and kind.id ~= "creature"
    end
    return value == true and (kind.card ~= "node" or get("objects") == true)
end

-- Both are kept until a reload, never saved.
local class = "WARRIOR" -- of the made-up player
local shows = KINDS[1]
-- How wide each kind of card came out last. Before that, DaylightUI's own widths.
local cardWide = { unit = 300, mob = 260, item = 290, spell = 270, node = 210, other = 280 }

local function showKind(id)
    shows = BY_ID[id] or shows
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

-- Who the card is about (the top of Tooltips.lua), or nil while the look is off. A made-up player has the face of your
-- own character.
local function who()
    if get("on") ~= true then
        return nil
    elseif shows.card == "unit" then
        local mine, guid = shows.id == "player", UnitGUID("player")
        return {
            kind = "unit",
            unit = "player",
            guid = not issecretvalue(guid) and guid or nil,
            player = true,
            self = mine,
            friend = mine,
            look = mine and "player" or "target",
            class = class,
        }
    elseif shows.card == "mob" then
        return {
            kind = "unit",
            player = false,
            self = false,
            friend = false,
            look = "target",
            rank = Tooltips.RANKS[shows.id] and shows.id or nil,
            face = CREATURE_ICON,
        }
    elseif shows.thing then
        return { kind = "other", object = true, quest = shows.id == "quest", icon = Tooltips.OBJECTS[shows.thing] }
    end
    return { kind = shows.card, icon = ICONS .. shows.icon }
end

-- What is made up for each kind. Panel = DaylightUI's RichPanel, ink = its text colors.
local FILL = {}

function FILL.player(Panel, card, ink)
    local name = nameOf((current()))
    local pair = Tints.ClassPair(class)
    local dark, light = pair[1], pair[#pair]
    local color = { API.ClassColor(class) }
    local enemy = shows.id == "enemy"
    local head = {
        title = enemy and "Corvin Hale" or "Wren Ashdown",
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
    Panel.Row(card, "Guild", enemy and "The Hollow Crown" or "The Lamplighters", ink.TEXT)
    Panel.Row(card, "Zone", "Westfall", ink.TEXT)
    Panel.Row(card, "Item level", "54", ink.VALUE)
    Panel.Gap(card, OVER_BARS)
    Panel.Bar(card, { value = 82, max = 100, pair = { dark, light }, h = 7 })
    Panel.Gap(card, BETWEEN_BARS)
    Panel.Bar(card, { value = 60, max = 100, pair = { MANA_DARK, MANA_LIGHT }, h = 4 })
end

function FILL.creature(Panel, card, ink)
    Panel.Begin(card, "mob", { BLOOD_LIGHT, BLOOD_DARK })
    Panel.Header(card, {
        icon = CREATURE_ICON,
        iconSize = ICON,
        title = "Old Cindermaw",
        tags = { { shows.id == "creature" and "Dragonkin" or shows.label, BLOOD_LIGHT, BLOOD_LIGHT } },
        right = "58",
        rightColor = ink.VALUE,
    })
    Panel.Gap(card, UNDER_HEAD)
    Panel.Row(card, "Targeting", "Wren Ashdown", ink.TEXT)
    Panel.Row(card, "Zone", "Burning Steppes", ink.TEXT)
    Panel.Gap(card, OVER_BARS)
    Panel.Bar(card, { value = 78, max = 100, pair = { BLOOD_DARK, BLOOD_LIGHT }, h = 7 })
end

function FILL.item(Panel, card, ink)
    Panel.Begin(card, "item", { EPIC_LIGHT, EPIC_DARK }, true)
    Panel.Header(card, {
        icon = ICONS .. shows.icon,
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

-- Spells, buffs and macros have the same card.
local SPELLS = {
    spell = { "Ember Lance", "Fire", { "Cast", "2.5 sec" }, { "Cost", "120 Mana" }, { "Range", "30 yd" } },
    buff = { "Lamplight", "Holy", { "Stamina", "+18" }, { "Time left", "24 min" } },
    macro = { "Lance and Step", "Macro", { "Casts", "Ember Lance" }, { "Cast", "2.5 sec" }, { "Cost", "120 Mana" } },
}
function FILL.spell(Panel, card, ink)
    local words = SPELLS[shows.id]
    Panel.Begin(card, "spell", { FIRE_LIGHT, FIRE_DARK })
    Panel.Header(card, {
        icon = ICONS .. shows.icon,
        iconSize = ICON,
        title = words[1],
        tags = { { words[2], FIRE_LIGHT, FIRE_LIGHT } },
    })
    Panel.Gap(card, UNDER_HEAD)
    for i = 3, #words do
        Panel.Row(card, words[i][1], words[i][2], ink.TEXT)
    end
end

-- A herb or a vein. Its icon is ours (Portraits.lua).
function FILL.object(Panel, card, ink)
    Panel.Begin(card, "node", { HERB_LIGHT, HERB_DARK })
    Panel.Header(card, { title = "Duskpetal", titleSize = 15 })
    Panel.Gap(card, UNDER_HEAD / 2)
    Panel.Row(card, "Herbalism", "185", ink.VALUE)
    Panel.Gap(card, BETWEEN_BARS)
    Panel.Bar(card, { value = 150, max = 185, pair = { HERB_DARK, HERB_LIGHT }, h = 4 })
end

function FILL.quest(Panel, card, ink)
    Panel.Begin(card, "other", { EPIC_LIGHT, EPIC_DARK })
    Panel.Header(card, { title = "Lamp Oil Barrel", titleSize = 15 })
    Panel.Gap(card, UNDER_HEAD / 2)
    Panel.Row(card, "Light for the Road", "", ink.VALUE)
    Panel.Row(card, "Lamp oil", "4 / 9", ink.TEXT)
    Panel.Gap(card, BETWEEN_BARS)
    Panel.Bar(card, { value = 4, max = 9, pair = { EPIC_DARK, EPIC_LIGHT }, h = 4 })
end

-- RichPanel for the example. While our look cannot run (another tooltip style), the pieces have not wrapped it, so
-- their sizes and capitals go in here.
local function withOurs(Panel)
    if Tooltips.Running() then
        return Panel
    end
    local ours = setmetatable({}, { __index = Panel })
    for _, call in ipairs({ "Header", "Bar" }) do
        ours[call] = function(card, spec)
            return Panel[call](card, Tooltips.Words(card, call, spec))
        end
    end
    return ours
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
    -- Where the picture behind the text is, for a click on it.
    local right = CreateFrame("Frame", nil, holder)
    right:EnableMouse(false)
    right:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMLEFT", card, "BOTTOM", 0, 0)

    return {
        card = card,
        right = right,
        -- Lays it out into the room there is. Answers its height.
        Draw = function(wide, room)
            holder:Show()
            local about = who()
            Tooltips.Own(card, about)
            FILL[shows.fill or shows.id](withOurs(Panel), card, API.Colors())
            Panel.Finish(card)
            Tooltips.Example(card)
            local scale = card:GetScale()
            local out = about and about.rank and get("dragon") == true and Tooltips.Number("dragonSize", 0.6, 1.5) or 0
            local above, beside = ABOVE * out * scale, BESIDE * out * scale
            local across, down = card:GetWidth() * scale + beside, card:GetHeight() * scale + above
            local low = math.min(1, (room or down) / down)
            local fit = math.min(low, wide / across)
            holder:SetScale(fit)
            holder:SetSize(across - beside, down - above)
            holder:ClearAllPoints()
            holder:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, -above)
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
        Shown = function()
            return holder:IsShown()
        end,
        Scale = function()
            return holder:GetScale() * card:GetScale()
        end,
    }
end

-- DaylightUI's tooltips must be on: its card reads their settings.
local function canDraw()
    return API.TooltipStyle() ~= nil and not ns.tooltipsError
end

local OFF = {
    picture = "Pictures behind players are off.",
    creaturePicture = "There is no portrait behind this creature: see Portrait behind creatures.",
    icon = "Large icons are off.",
    quest = "The gold ! behind quests is off.",
}
local NO_OBJECTS = "Icons on objects are off."
local NO_3D = "3D portraits are on and show in the game. This creature is made up, so there is nobody to show in 3D "
    .. "here: you see an icon instead."
local ON = {
    unit = "A made-up player with the face of your character.",
    mob = "A made-up creature, with an icon in place of its portrait.",
    item = "A made-up item, with its icon behind the text.",
    spell = "Made up, with its icon behind the text.",
    node = "A made-up object, with its icon behind the text.",
    other = "A made-up object of a quest, with a gold ! behind the text.",
}

local function wordsFor()
    if get("on") ~= true then
        return "DaylightUI's own card, as it is now. Turn on Lustre's look to see the difference."
    elseif shows.card == "mob" and get("creatureCorner") == "model" then
        return NO_3D
    elseif shows.card == "node" and get("objects") ~= true then
        return NO_OBJECTS
    elseif not shown(shows) then
        return OFF[BEHIND[shows.card]]
    end
    return ON[shows.card] .. " Click a part to find its settings."
end

local views = setmetatable({}, { __mode = "k" }) -- the stage of an example -> its card

local function make(stage)
    local card, tried
    return function(wide, room)
        if canDraw() and not tried then
            tried = true
            local ok, made = ns.Try(newCard, stage)
            card = ok and made or nil
        end
        views[stage] = nil
        if card and canDraw() then
            local ok, tall = ns.Try(card.Draw, wide, room)
            if ok then
                views[stage] = card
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

local function named(...)
    local list = { ... }
    for i, name in ipairs(list) do
        list[i] = "tooltips." .. name
    end
    return list
end
-- Which rows a click on a part leads to. The picture and the corner: by the kind of card.
local PART_KEYS = {
    card = named("corners", "topLine"),
    bar = named("bars", "barSize"),
    name = named("nameColor", "nameTint", "nameCaps"),
    label = named("labelColor", "labelTint"),
    value = named("valueColor", "valueTint"),
    small = named("smallColor", "smallTint"),
    dragon = named("dragon", "dragonSize"),
    behind = {
        unit = named("picture", "playerPicture", "color", "opacity", "pictureSize"),
        mob = named("creaturePicture", "opacity", "pictureSize"),
        item = named("icon", "opacity", "pictureSize"),
        spell = named("icon", "opacity", "pictureSize"),
        node = named("icon", "opacity", "pictureSize"),
        other = named("quest", "opacity", "pictureSize"),
    },
    corner = {
        unit = named("playerCorner", "cornerSize"),
        mob = named("creatureCorner", "cornerSize"),
        node = named("objects"),
        other = named("objects"),
    },
}

-- The parts of the example that can be clicked. The fields of a card are DaylightUI's own: what is missing is
-- left out.
local function parts(stage)
    local view, list = views[stage], {}
    if not view or not view.Shown() then
        return list
    end
    local card, scale = view.card, view.Scale()
    local function add(label, names, region)
        if names and type(region) == "table" and region:IsShown() then
            list[#list + 1] = { label = label, keys = names, region = region, scale = scale }
        end
    end
    add("The card", PART_KEYS.card, card)
    add("Picture behind the text", PART_KEYS.behind[shows.card], view.right)
    local rows = 0
    for _, item in ipairs(type(card.items) == "table" and card.items or {}) do
        if item.kind == "header" then
            add("Corner picture", PART_KEYS.corner[shows.card], item.icon)
            if shows.card == "unit" or shows.card == "mob" then
                add("Name", PART_KEYS.name, item.title)
            end
            for _, tag in ipairs(item.tags or {}) do
                add("Small text", PART_KEYS.small, tag)
            end
        elseif item.kind == "row" and rows < 1 then
            rows = rows + 1
            add("Labels", PART_KEYS.label, item.label)
            add("Values", PART_KEYS.value, item.value)
        elseif item.kind == "bar" and (shows.card == "unit" or shows.card == "mob") then
            add("Health and power", PART_KEYS.bar, item.bar)
        end
    end
    add("Dragon", PART_KEYS.dragon, Tooltips.Dragon(card))
    return list
end

ns.Samples.tooltips = Kit.Sample({
    title = function()
        return shows.title
    end,
    wide = function(width)
        return math.min(width, cardWide[shows.card])
    end,
    make = make,
    parts = parts,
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

-- o = { key, label, desc, search, needs() -> false while another row keeps it from doing anything }, and what the row
-- of that kind takes. All are DaylightUI's rows.
local function row(kind, o)
    local key, needs = o.key, o.needs
    o.needs = nil
    o.key, o.search = "tooltips." .. key, WORDS .. (o.search or "")
    o.disabled = function()
        return not on() or needs ~= nil and not needs()
    end
    add(Kit[kind](o))
end

-- A line that is there only while something keeps the row above it from doing its work, and a button for it.
local function note(words, button, fix)
    add({
        type = "text",
        label = function()
            return on() and words() or ""
        end,
        hidden = function()
            return not on() or words() == nil
        end,
    })
    if button then
        add({
            type = "button",
            label = button.label,
            text = button.text,
            desc = button.desc,
            func = fix,
            hidden = function()
                return not on() or words() == nil
            end,
        })
    end
end

local function card(label)
    Kit.AddCard(PAGE, { label = label, items = items })
    items = {}
end

-- -- The look, and the example --

add(Kit.ChangedRow(PAGE))
-- No row "Undo the last change": nearly all rows here are DaylightUI's, and page.Undo does not know of those. Its own
-- Undo button and Ctrl+Z know all of them.
-- A row of ours: after a click in a fight the page says that the change waits for its end (page.Waiting).
add(Kit.SwitchRow(page.Resets({
    label = "Lustre's look on tooltips",
    search = WORDS .. "look enable",
    desc = "Portraits, bars like your unit frames, round corners and colors on DaylightUI's tooltip card.",
    state = function()
        return get("on") == true, not ns.tooltipsError, ""
    end,
    click = function()
        save("on", get("on") ~= true)
    end,
}, "tooltips.on")))

-- A change of a setting shows what it is seen on, also one from Undo. Asked of SettingChanged: in a fight it comes at
-- once, and the page's own way (ns.OnSetting) after it. A list of kinds, the first is shown when the example has none
-- of them. behind: on every kind with a picture behind its text. Not named: seen on each.
local PLAYERS, CREATURES = { "player", "enemy" }, { "elite", "rare", "boss", "creature" }
local UNITS = { "player", "enemy", "elite", "rare", "boss", "creature" }
local THINGS = { "item", "spell", "buff", "macro", "object" }
local SEEN = {
    picture = PLAYERS,
    playerPicture = PLAYERS,
    color = PLAYERS,
    creaturePicture = CREATURES,
    icon = THINGS,
    quest = { "quest" },
    objects = { "object", "quest" },
    playerCorner = PLAYERS,
    creatureCorner = CREATURES,
    cornerSize = UNITS,
    dragon = { "elite", "rare", "boss" },
    dragonSize = { "elite", "rare", "boss" },
    bars = UNITS,
    barSize = UNITS,
    nameColor = UNITS,
    nameTint = UNITS,
    nameCaps = UNITS,
}
local BEHIND_ANY = { on = true, opacity = true, pictureSize = true }

local function kindFor(key)
    if BEHIND_ANY[key] then
        for _, id in ipairs(not shown(shows) and { "player", "elite", "item", "quest" } or {}) do
            if shown(BY_ID[id]) then
                return id
            end
        end
        return nil
    elseif key == "creaturePicture" and get(key) == "all" then
        return "creature" -- the one kind this changes
    end
    for _, id in ipairs(SEEN[key] or {}) do
        if id == shows.id then
            return nil
        end
    end
    return SEEN[key] and SEEN[key][1]
end

local resetting = false
ns.me.On("SettingChanged", function(scope, path)
    local key = scope == "Lustre" and not resetting and string.match(path, "^tooltips%.(%a+)$")
    local id = key and kindFor(key)
    if id and id ~= shows.id then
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
    search = WORDS .. "example preview player enemy creature elite rare boss item spell buff macro object quest",
    height = 30,
    width = 110,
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
            if shows.card ~= "unit" then
                showKind("player")
            end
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
card("Tooltips")

-- -- Behind the text --

local function is(key)
    return function()
        return get(key) == true
    end
end

row("Slider", {
    key = "opacity",
    label = "Strength",
    desc = "How much the picture behind the text covers the card.",
    search = "strength opacity alpha faint",
    min = 0,
    max = 1,
    step = 0.05,
    unit = "%",
})
row("Slider", {
    key = "pictureSize",
    label = "Size of the picture",
    desc = "How large the picture behind the text is.",
    search = "size scale",
    min = 0.6,
    max = 1.4,
    step = 0.1,
    unit = "x",
})
row("Toggle", {
    key = "picture",
    label = "Picture behind players",
    desc = "At the right, behind the text.",
    search = "class player portrait",
})
row("Dropdown", {
    key = "playerPicture",
    label = "Which picture",
    desc = "The picture of the class, or the player's portrait. A player who is too far away for a portrait has the "
        .. "class picture.",
    search = "class player portrait face",
    list = { { id = "class", label = "Class picture" }, { id = "face", label = "Their portrait" } },
    needs = is("picture"),
})
row("Dropdown", {
    key = "color",
    label = "Color of the class picture",
    desc = "A portrait keeps its own colors.",
    search = "color class accent",
    list = {
        { id = "class", label = "Class color" },
        { id = "accent", label = "Accent" },
        { id = "own", label = "Its own colors" },
    },
    needs = function()
        return get("picture") == true and get("playerPicture") == "class"
    end,
})
row("Dropdown", {
    key = "creaturePicture",
    label = "Portrait behind creatures",
    desc = "Which creatures have their portrait behind the text.",
    search = "portrait creature elite rare boss",
    list = {
        { id = "ranks", label = "Elites, rares and bosses" },
        { id = "all", label = "Every creature" },
        { id = "none", label = "None" },
    },
})
row("Toggle", {
    key = "icon",
    label = "Large icon on items, spells and objects",
    desc = "Its own icon, behind the text. On an object it needs Icon on objects.",
    search = "icon item spell object",
})
row("Toggle", {
    key = "quest",
    label = "Gold ! behind quests",
    desc = "On an object, an item or a creature that counts for a quest of yours. A portrait behind the text comes "
        .. "first. The map writes its tooltips as plain text, so there it is missing.",
    search = "quest exclamation mark gold",
})
card("Behind the text")

-- -- Portraits and dragon --

note(function()
    if API.GetSetting(MODULE, "portraits") == false then
        return "DaylightUI's Portraits are off, so the corner of the card is empty."
    end
end, {
    label = "Portraits are switched off",
    text = "Turn on",
    desc = "Switches Portraits on, on DaylightUI's Tooltips page.",
}, function()
    page.Save({ { scope = MODULE, path = "portraits", value = true } })
end)
row("Dropdown", {
    key = "playerCorner",
    label = "Corner picture of players",
    desc = "At the top left. A 3D portrait takes a moment to load, and until then you see the flat one. The game gives "
        .. "none of somebody it keeps secret or who is far away.",
    search = "portrait 3d model face class icon corner",
    list = {
        { id = "icon", label = "Class icon" },
        { id = "face", label = "Portrait" },
        { id = "model", label = "3D portrait" },
    },
})
row("Dropdown", {
    key = "creatureCorner",
    label = "Corner picture of creatures",
    desc = "At the top left. The 3D portrait shows once it is loaded.",
    search = "portrait 3d model face corner",
    list = { { id = "face", label = "Portrait" }, { id = "model", label = "3D portrait" } },
})
row("Toggle", {
    key = "objects",
    label = "Icon on objects",
    desc = "At the top left, like an item. The game gives objects no picture, so the icon goes by what they need: "
        .. "herbalism, mining, fishing or lockpicking. All others have a gear.",
    search = "object herb ore vein chest mailbox icon corner",
})
row("Slider", {
    key = "cornerSize",
    label = "Size of the corner picture",
    desc = "On the cards of players and creatures. The name moves aside.",
    search = "portrait size scale",
    min = 1,
    max = 2,
    step = 0.1,
    unit = "x",
})
row("Toggle", {
    key = "dragon",
    label = "Dragon on elites, rares and bosses",
    desc = "On the top right corner: gold for an elite, silver for a rare, red for a boss.",
    search = "dragon elite rare boss",
})
row("Slider", {
    key = "dragonSize",
    label = "Size of the dragon",
    desc = "A large one may reach over the end of a long name.",
    search = "dragon size scale",
    min = 0.6,
    max = 1.5,
    step = 0.1,
    unit = "x",
    needs = is("dragon"),
})
card("Portraits and dragon")

-- -- The card --

local MISSING = {
    off = "DaylightUI's unit frames are off, so tooltips keep their own bars.",
    unknown = "Bars like your unit frames do not work with this version of DaylightUI.",
}
local function barsWork()
    return Tooltips.BarsMissing() == nil
end
row("Toggle", {
    key = "bars",
    label = "Health and power like your unit frames",
    desc = "You and friendly players have the texture and colors of your Player frame, everyone else those of your "
        .. "Target frame.",
    search = "health power bar texture",
    needs = barsWork,
})
note(function()
    return MISSING[Tooltips.BarsMissing() or ""]
end)
row("Slider", {
    key = "barSize",
    label = "Height of health and power",
    desc = "Times the height DaylightUI gives them.",
    search = "health power bar height size",
    min = 1,
    max = 3,
    step = 0.25,
    unit = "x",
    needs = function()
        return get("bars") == true and barsWork()
    end,
})

-- The corner and the line are settings of DaylightUI's that we hold. Who changes its own row has the last word.
local function overruled(key, thing)
    note(
        function()
            local by = Tooltips.Overruled(key)
            if by == "plugin" then
                return "Another plugin decides about " .. thing .. "."
            end
            return by and "DaylightUI's own switch decides about " .. thing .. " until the next reload." or nil
        end,
        { label = "Lustre decides about " .. thing, text = "Use Lustre's", desc = "Lustre's setting counts again." },
        function()
            Tooltips.TakeBack(key)
        end
    )
end
row("Slider", {
    key = "corners",
    label = "Rounded corners",
    desc = "How round the corners of the card are. At 0 it has DaylightUI's cut corner. A thin border limits how round "
        .. "they get.",
    search = "round corner radius",
    min = 0,
    max = 24,
    step = 1,
    unit = "px",
})
overruled("corners", "the corners")
row("Toggle", {
    key = "topLine",
    label = "Colored line along the top",
    desc = "DaylightUI's line in the color of the class, the reaction or the quality.",
    search = "stripe light line top",
})
overruled("topLine", "the line")
card("The card")

-- -- The words --

local ACCENT, OWN = { id = "accent", label = "Accent" }, { id = "own", label = "Your own color" }
local function words(part, label, yours, desc, more)
    local list = { { id = "daylight", label = "As it was" } }
    list[#list + 1] = more
    list[#list + 1] = ACCENT
    list[#list + 1] = OWN
    row("Dropdown", {
        key = part .. "Color",
        label = label,
        desc = desc,
        search = "text color words",
        list = list,
    })
    row("Color", {
        key = part .. "Tint",
        label = yours,
        desc = desc,
        search = "text color words",
        hidden = function()
            return get(part .. "Color") ~= "own"
        end,
    })
end
words(
    "name",
    "Color of the name",
    "Your color for the name",
    "On players and creatures. An item keeps the color of its quality.",
    { id = "class", label = "Class or reaction" }
)
row("Toggle", {
    key = "nameCaps",
    label = "Name in capitals",
    desc = "On players and creatures. A name that the game keeps secret stays as it is.",
    search = "text upper case capitals",
})
words("label", "Color of the labels", "Your color for the labels", "The words at the left of a row.")
words(
    "value",
    "Color of the values",
    "Your color for the values",
    "The words at the right of a row, warnings in red too."
)
words("small", "Color of the small text", "Your color for the small text", "Tags, captions and the line under a name.")
card("Words")

-- -- Elsewhere --

local function link(label, text, desc, id)
    add({
        type = "button",
        label = label,
        text = text,
        desc = desc,
        func = function()
            API.OpenOptions(id)
        end,
    })
end
link("Fonts and sizes of tooltips", "Open Tooltips", "Opens DaylightUI's Tooltips page.", MODULE .. ".tooltip")
link("Border of tooltips", "Open Borders", "Opens Lustre's Borders page.", "Lustre.borders")
card("More settings")

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua).
function ns.ResetTooltips()
    local keys, tints = {}, {}
    for name, value in pairs(ns.Default("tooltips")) do
        local key = "tooltips." .. name
        if type(value) ~= "table" then
            keys[#keys + 1] = key
        else -- a color: compared by its numbers, and never the table of the defaults itself
            local now = ns.Get(key)
            if now[1] ~= value[1] or now[2] ~= value[2] or now[3] ~= value[3] then
                tints[#tints + 1] = { key = key, value = { value[1], value[2], value[3] } }
            end
        end
    end
    resetting = true -- many settings at once: the example goes back to the player
    showKind("player")
    ns.Try(page.Reset, keys, tints)
    resetting = false
end
