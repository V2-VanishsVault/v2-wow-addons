-- The Textures page (ADR-0110, ADR-0116), laid out like the other pages: above it, always in sight, a live example.
-- Then the bars picked under "Settings for", the example's texture and color (ExampleColors.lua), Undo, the 3D looks as
-- tiles, their strength, and whether DaylightUI's texture menus offer the looks too (Media.lua, ADR-0120). What it
-- saves is ours alone; Finishes.lua lays the light on the real bars at once. Core/Plugin.lua declares the page. New
-- textures need no change here: the list comes from the manifest, through Media.lua.
local _, ns = ...
if not ns.me or not ns.Media or not ns.ExampleColors or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Tints, Kit, Media, Finishes = ns.API, ns.Tints, ns.PageKit, ns.Media, ns.Finishes
local Example = ns.ExampleColors
local NONE, SAME = Finishes.NONE, Finishes.SAME
local WORDS = "bar texture textures 3d look finish light"
local WIDE, TALL = 420, 30 -- the example as a unit frame's bar
local SMALL_WIDE, SMALL_TALL = 120, 12 -- and as a nameplate's
local GAP, SPACE = 6, 8 -- under the large bar, and between bars of several colors
local LEAST = 90 -- the least width of each of those, while there is room

local page = ns.LookEdits.New()

-- ---------------------------------------------------------------------------------------------
-- What the page is about
-- ---------------------------------------------------------------------------------------------

local places = { { id = "all", label = "All bars" } }
for _, kind in ipairs(Finishes.KINDS) do
    places[#places + 1] = kind
end

local function find(list, id)
    for _, one in ipairs(list) do
        if one.id == id then
            return one
        end
    end
    return list[1] -- one that is gone since it was saved counts as the first
end

local function place()
    return find(places, ns.Get("finishPlace"))
end

local function kind()
    local id = place().id
    return id ~= "all" and id or nil
end

-- The setting that holds the look of these bars.
local function key()
    return kind() and "finishFor." .. kind() or "finish"
end

-- The look these bars have in game, and true when it comes from the name of their texture. A name that only some of
-- them have does not count: reason() tells of it.
local function lookNow()
    local _, look, all = Finishes.Named(kind())
    if look and all then
        return look, true
    end
    return Finishes.Look(kind()), false
end

-- The texture of the example.
local function shown()
    return find(Media.TEXTURES, ns.Get("texturePreview"))
end

-- ---------------------------------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------------------------------

-- A bar in one of the example's colors with a look over it (its id, or nil). As in DaylightUI the gradient and the
-- light run over the filled part. The texture runs over the whole bar, and the empty part has neither.
local function bar(canvas, light, id, one, left, top, width, height)
    local share = one.fill or 1
    local filled = math.floor(width * share + 0.5)
    if filled < width then
        Tints.Blend(canvas, { one.back }, left + filled, top, width - filled, height)
    end
    local o = { texture = ns.Texture(shown().id), reach = share, vertical = one.vertical }
    Tints.Blend(canvas, one.stops, left, top, filled, height, o)
    if id then
        local texture = light.Take(Finishes.File(id))
        texture:SetPoint("TOPLEFT", light.frame, "TOPLEFT", left, -top)
        texture:SetSize(filled, height)
        texture:SetAlpha(Finishes.Strength())
    end
end

-- Several colors stand side by side, each large and small, as tall as one color alone. When that makes them too
-- narrow they take a second line, if the example has the room.
local EACH = TALL + GAP + SMALL_TALL
local function columnsFor(count, width, room)
    local columns = math.max(1, math.min(count, math.floor((width + SPACE) / (LEAST + SPACE))))
    while columns < count and math.ceil(count / columns) * (EACH + SPACE) - SPACE > room do
        columns = columns + 1
    end
    return columns
end

local function example(host, canvas)
    local light = Tints.Canvas(host, "OVERLAY")
    return function(width, room)
        local look, byName = lookNow()
        local now = Example.Now()
        local id = look and look.id
        local columns = columnsFor(#now.bars, width, room)
        local wide = math.floor((width - SPACE * (columns - 1)) / columns)
        for i, one in ipairs(now.bars) do
            local left = (i - 1) % columns * (wide + SPACE)
            local top = math.floor((i - 1) / columns) * (EACH + SPACE)
            bar(canvas, light, id, one, left, top, wide, TALL)
            bar(canvas, light, id, one, left, top + TALL + GAP, math.min(wide, SMALL_WIDE), SMALL_TALL)
        end
        light.Done()
        local words = look and look.label .. ", " .. look.desc or "no 3D look"
        words = words .. (byName and ", from the name of your texture" or "")
        return math.ceil(#now.bars / columns) * (EACH + SPACE) - SPACE, "Now: " .. words .. "." .. now.words
    end
end

local function reason()
    if ns.finishError then
        return { text = ns.ErrorWords("your bars stay flat") }
    elseif not Finishes.Works() then
        return { text = "3D looks do not work with this version of DaylightUI, so your bars stay flat." }
    end
    if ns.mediaError then
        return { text = ns.ErrorWords("textures with a 3D look in their name show DaylightUI's own texture") }
    elseif ns.menuError then
        return { text = ns.ErrorWords("DaylightUI's menus offer only the flat textures") }
    end
    local name, _, all = Finishes.Named(kind())
    if name then
        return {
            text = string.format(
                "%s the texture %s. The look in its name goes before the one picked here.",
                all and "These bars have" or "Some of these bars have",
                name
            ),
        }
    elseif shown().lit and lookNow() then
        return { text = "This texture has light of its own, so a 3D look gives it two. A flat one looks better." }
    end
end

-- ---------------------------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------------------------

local function named(list)
    local out = {}
    for i, one in ipairs(list) do
        out[i] = one.label
    end
    return table.concat(out, " ")
end

local function tile(id, name)
    return {
        id = id,
        name = name,
        click = function()
            page.Save({ { key = key(), value = id } })
        end,
    }
end

local same, forAll = tile(SAME, "Same as all bars"), { tile(NONE, "None") }
for _, finish in ipairs(Finishes.FINISHES) do
    forAll[#forAll + 1] = tile(finish.id, finish.label)
end
local forKind = { same }
for _, one in ipairs(forAll) do
    forKind[#forKind + 1] = one
end

local function tiles()
    return kind() and forKind or forAll
end

ns.Samples.textures = Kit.Sample({
    title = function()
        return place().label .. ": " .. shown().label .. ", " .. Example.Now().title
    end,
    wraps = true,
    wide = function(width)
        return math.min(WIDE, math.floor(width / 2))
    end,
    make = example,
    reason = reason,
})

-- The textures that have light of their own, as the page's text names them.
local function litNames()
    local names = {}
    for _, texture in ipairs(Media.TEXTURES) do
        if texture.lit then
            names[#names + 1] = texture.label
        end
    end
    return #names > 1 and table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names] or names[1]
end
local lit = litNames()

local MENUS = { { id = "all", label = "All" }, { id = "flat", label = "Only the flat ones" } }
local function noNames()
    return not Media.NamesWork() or not Finishes.Works()
end

local items = {
    Kit.MenuRow({
        label = "Settings for",
        search = WORDS .. " " .. named(places),
        choices = function()
            return places
        end,
        current = place,
        choose = function(id)
            ns.Set("finishPlace", id)
            API.RefreshOptions()
        end,
        nothing = "",
    }),
    Kit.MenuRow({
        label = "Texture of the example",
        search = WORDS .. " preview show " .. named(Media.TEXTURES),
        choices = function()
            return Media.TEXTURES
        end,
        current = shown,
        choose = function(id)
            ns.Set("texturePreview", id)
            API.RefreshOptions()
        end,
        nothing = "",
    }),
    {
        type = "text",
        label = "The texture and the color of the example change only the pictures on this page, never your bars.",
    },
    page.UndoRow,
    Kit.TileRow({
        label = "3D look",
        title = "3D look",
        search = WORDS .. " none same " .. named(Finishes.FINISHES),
        width = 130,
        height = 54,
        tiles = tiles,
        state = function()
            local id, works = ns.Get(key()), Finishes.Works()
            for i, one in ipairs(tiles()) do
                if one.id == id then
                    return i, works
                end
            end
            return 1, works -- a word we do not know counts as the default, the first tile
        end,
        paint = function(item, one, each)
            item.light = item.light or Tints.Canvas(item.button, "OVERLAY")
            local look = one.id == SAME and Finishes.Look() or nil
            local id = look and look.id or one.id ~= SAME and one.id ~= NONE and one.id or nil
            bar(item.canvas, item.light, id, Example.Now().bars[1], 6, 6, each - 12, 24) -- of several, the first
            item.canvas.Done()
            item.light.Done()
        end,
    }),
    {
        type = "slider",
        key = "finishStrength",
        label = "Strength",
        desc = "How strong the light is, on all bars.",
        default = 1,
        min = 0.2,
        max = 1,
        step = 0.05,
        unit = "%",
    },
    {
        type = "text",
        label = "A 3D look is light laid over your bars, whatever texture they have. DaylightUI's Glass and Tube"
            .. (lit and ", and Lustre's " .. lit .. "," or "")
            .. " have light of their own already, so they look best without one.",
    },
    {
        type = "text",
        label = "Everything on a nameplate follows Nameplates, also its cast bar and combo points. Health and power "
            .. "of party and raid frames follow Party and raid.",
    },
    {
        type = "text",
        label = "Shield and aura bars of the Cooldown Manager stay flat, whatever texture you pick.",
        hidden = function()
            return kind() ~= "cooldown"
        end,
    },
    Kit.MenuRow({
        label = "3D versions in the texture menus",
        search = WORDS .. " menu list versions all flat",
        choices = function()
            return MENUS
        end,
        current = function()
            return find(MENUS, ns.Get("menuLooks"))
        end,
        choose = function(id)
            page.Save({ { key = "menuLooks", value = id } })
        end,
        nothing = "",
        hidden = noNames,
    }),
    {
        type = "text",
        label = "There are two ways to a 3D look. Pick one here for all bars or for one kind. Or pick a texture with "
            .. "the look in its name, such as Lustre Fire (Tube), in a bar texture menu of DaylightUI. "
            .. "The name goes first.",
        hidden = noNames,
    },
    {
        type = "text",
        label = "Some take a look only from the name of their own texture: bars in DaylightUI's windows, shields, and "
            .. "the execute range on nameplates.",
        hidden = noNames,
    },
    {
        type = "text",
        label = "The menus for the empty part of a bar have only the flat textures, because the light is on the "
            .. "filled part.",
        hidden = noNames,
    },
    {
        type = "text",
        label = "The bar texture of all bars is in Look, Appearance, Bar texture. A version you hide from the menus "
            .. "keeps working where you picked it.",
    },
}

-- The colors come after "Texture of the example".
for i, row in ipairs(Example.Rows(WORDS)) do
    table.insert(items, 2 + i, row)
end

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua). "Settings for" and the example stay as they are.
function ns.ResetTextures()
    local keys = { "finish", "finishStrength", "menuLooks" }
    for _, one in ipairs(Finishes.KINDS) do
        keys[#keys + 1] = "finishFor." .. one.id
    end
    page.Reset(keys)
end

Kit.AddCard("Lustre.textures", { label = "Textures", items = items })
