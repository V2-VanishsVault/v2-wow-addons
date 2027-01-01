-- The Tooltips page (docs/plan/lustre-tooltips.md, ADR-0153): the picture on DaylightUI's tooltip card, with a real
-- card above it. Core/Plugin.lua declares the page.
--
-- DaylightUI draws the example's card with the code of its tooltips (RichPanel, an internal), on a plain frame of ours,
-- and our own draw function puts the picture on it. So the page shows what the game shows. Without that code there is
-- no example.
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
    off = { text = "DaylightUI's tooltips are switched off." },
    unknown = { text = "This look does not work with this version of DaylightUI." },
}

local function reason()
    local status = Tooltips.Status()
    if status == "error" then
        return { text = ns.ErrorWords("DaylightUI draws its tooltips without a picture") }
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
local class = "WARRIOR" -- of the made-up player: kept until a reload, never saved
local cardWide = 300 -- as wide as the card came out last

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

    local function fill()
        local ink = API.Colors()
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
        Panel.Finish(card)
    end

    return {
        -- Lays it out into the room there is. Answers its height.
        Draw = function(wide, room)
            holder:Show()
            fill()
            Tooltips.Example(card, get("on") == true and get("picture") == true and class or nil)
            local scale = card:GetScale()
            local across, down = card:GetWidth() * scale, card:GetHeight() * scale
            local low = math.min(1, (room or down) / down)
            local fit = math.min(low, wide / across)
            holder:SetScale(fit)
            holder:SetSize(across, down)
            cardWide = math.ceil(across * low)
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

local function wordsFor()
    if get("on") ~= true then
        return "DaylightUI's own card, as it is now. Turn on Lustre's look to see the picture."
    elseif get("picture") ~= true then
        return "Class pictures are off, so a player's card is DaylightUI's own."
    end
    return "A made-up player, with the picture of the class behind the text. Real tooltips change with the next one "
        .. "you open."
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
        return "A player's tooltip"
    end,
    wide = function(width)
        return math.min(width, cardWide)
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

local classTiles = {}
for i, picture in ipairs(Tooltips.PICTURES) do
    classTiles[i] = {
        name = nameOf(picture),
        click = function()
            class = picture.class
            API.RefreshOptions()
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
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "Tooltips", items = items })
