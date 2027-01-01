-- The gradient cards of the Color page (ADR-0106): the place picked under "Settings for", "Invert gradient", Undo,
-- and every gradient as a tile to click, with a checkmark on the one in use. Then a card for the bar palettes. Above
-- the page, always in sight: a live example of the place, and a line when the player may not see it in game. The page
-- has other cards too, so the example names its place. Core/Plugin.lua declares the page and the cards above these;
-- PageKit.lua makes the rows and the example.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Places, Kit = ns.API, ns.Places, ns.PageKit
local PAGE = "Lustre.main"
local BAR_HEIGHT, BOX_HEIGHT, FILLED = 18, 36, 0.7 -- the example's bar is this full
local WIDEST = 360 -- the example, and at most half of the page
local GROUP_BARS = 3 -- how many bars the example shows for "All bars"

local blend, outline = ns.Tints.Blend, Kit.Outline

-- A plain color under what is drawn over it: the empty bar, the inside of a box.
local function plain(canvas, color, left, top, width, height)
    blend(canvas, { color }, left, top, width, height, { under = true })
end

-- "Settings for": which place the rest of the card is about.
local placeRow = Kit.MenuRow({
    label = "Settings for",
    search = "settings for apply gradient accent border glow bar color",
    choices = Places.Offered,
    current = Places.Chosen,
    choose = Places.Choose,
    nothing = "Nothing to color right now",
})

-- The example: the place as it looks now. For "All bars", three of them with their names.
local function example(host, canvas)
    local surfaces = API.CardColors()
    local names = {}
    for i = 1, GROUP_BARS do
        names[i] = Kit.Text(host, "small", "VALUE")
    end

    local function drawBar(look, top, width)
        local colors = look.colors
        if not colors then -- only an outline, so that it is not taken for a gray bar
            outline(canvas, { API.Colors().OFF }, 0, top, width, BAR_HEIGHT, 1)
            return
        end
        local mid = colors == "accent" and { API.Accent() } or colors[math.ceil(#colors / 2)]
        local lean, leanLeft = look.lean * BAR_HEIGHT, (look.leanLeft or 0) * BAR_HEIGHT
        local dark = { mid[1] * 0.3, mid[2] * 0.3, mid[3] * 0.3 }
        blend(canvas, { dark }, 0, top, width, BAR_HEIGHT, { under = true, lean = lean, leanLeft = leanLeft })
        blend(canvas, colors, 0, top, math.floor(width * FILLED), BAR_HEIGHT, {
            texture = look.texture,
            vertical = look.vertical,
            lean = lean,
            leanLeft = leanLeft,
        })
    end

    local function drawBox(look, top, width)
        local colors = look.colors or { surfaces.cardEdge }
        plain(canvas, surfaces.window, 8, top + 8, width - 16, BOX_HEIGHT - 16)
        outline(canvas, colors, 6, top + 6, width - 12, BOX_HEIGHT - 12, 3)
        for ring = 1, look.lit and 5 or 0 do -- the glow fades outward
            local out = 6 - ring
            outline(canvas, colors, out, top + out, width - 2 * out, BOX_HEIGHT - 2 * out, 1, 0.6 - ring * 0.1)
        end
    end

    return function(width)
        local place, top = Places.Chosen(), 0
        for _, name in ipairs(names) do
            name:Hide()
        end
        if place and place.group then
            local state, gradient, inverted = Places.Current(place)
            for i = 1, math.min(GROUP_BARS, #place.places) do
                local member = place.places[i]
                local look = Places.Look(member)
                drawBar(look, top, width)
                names[i]:ClearAllPoints()
                names[i]:SetPoint("LEFT", host, "TOPLEFT", 6, -(top + BAR_HEIGHT / 2))
                names[i]:SetText(member.label .. (look.unknown and " (its colors cannot be shown here)" or ""))
                names[i]:Show()
                top = top + BAR_HEIGHT + 4
            end
            return top - 4,
                state == "ours" and "Now: " .. gradient.name .. (inverted and ", inverted" or "")
                    or "Now: each bar has its own color"
        elseif place then
            local look = Places.Look(place)
            if look.shape == "bar" then
                drawBar(look, top, width)
                top = top + BAR_HEIGHT
            elseif look.shape == "box" then
                drawBox(look, top, width)
                top = top + BOX_HEIGHT
            else
                blend(canvas, look.colors or "accent", 0, top, width, Kit.STRIP_HEIGHT)
                top = top + Kit.STRIP_HEIGHT
            end
            return top, "Now: " .. look.word
        end
        return top, "DaylightUI offers nothing to color right now."
    end
end

ns.Samples.main = Kit.Sample({
    title = function()
        local place = Places.Chosen()
        return place and place.label
    end,
    wide = function(width)
        return math.min(WIDEST, math.floor(width / 2))
    end,
    hidden = function()
        return not Places.ready
    end,
    make = example,
    onHide = Places.Forget,
    reason = function()
        local place = Places.Chosen()
        return place and Places.Reason(place)
    end,
})

local invertRow = Kit.SwitchRow({
    label = "Invert gradient",
    search = "invert reverse flip gradient colors",
    state = function()
        local place = Places.Chosen()
        return place ~= nil and Places.Inverted(place), place ~= nil and Places.Takes(place)
    end,
    desc = function()
        local place = Places.Chosen()
        return (place == nil or Places.Current(place) == "none") and "Turns the next gradient you click the other way."
            or "Runs the colors the other way."
    end,
    click = function()
        local place = Places.Chosen()
        if place then
            Places.SetInverted(place, not Places.Inverted(place))
        end
    end,
    changed = function()
        local place = Places.Chosen()
        return place ~= nil and Places.Inverted(place)
    end,
    reset = function()
        Places.SetInverted(Places.Chosen(), false)
    end,
    spread = true,
})

-- Tiles with a strip. tiles: a list of { name, pieces, click }, see Kit.Strips and Kit.TileRow. changed() = the row
-- counts in the line about changed settings; without a title it has no arrow for it.
local function tileRow(words, search, tiles, state, title, changed, reset)
    return Kit.TileRow({
        changed = changed,
        reset = reset,
        spread = true,
        label = words,
        search = search,
        tiles = tiles,
        state = state,
        title = title,
        paint = function(item, tile, each)
            Kit.Strips(item, tile.pieces, each)
        end,
    })
end

local function pick(gradient)
    return function()
        local place = Places.Chosen()
        if place then
            Places.Pick(place, gradient)
        end
    end
end

-- The words of the old Gradients page still find these rows.
local WORDS = " gradient gradients accent border bar color apply"

local function packRow(pack, gradients)
    local tiles, names = {}, {}
    for i, gradient in ipairs(gradients) do
        tiles[i] = { name = gradient.name, pieces = { gradient.stops }, click = pick(gradient) }
        names[i] = gradient.name
    end
    return tileRow(pack, pack .. " " .. table.concat(names, " ") .. WORDS, tiles, function()
        local place = Places.Chosen()
        if not place then
            return nil, false
        end
        local _, current = Places.Current(place)
        for i, gradient in ipairs(gradients) do
            if gradient == current then
                return i, Places.Takes(place)
            end
        end
        return nil, Places.Takes(place)
    end, pack)
end

if not Places.ready then
    Kit.AddCard(PAGE, {
        label = "Gradients",
        items = {
            {
                type = "text",
                label = "This version of DaylightUI does not let Lustre change its colors, so there is "
                    .. "nothing to pick here.",
            },
        },
    })
    return
end

local items = {
    Kit.ChangedRow(PAGE),
    placeRow,
    invertRow,
    {
        type = "button",
        label = "Undo the last change",
        text = "Undo",
        desc = "Takes back your last click on this page. Not after a reload, or once you changed those "
            .. "settings again.",
        func = function()
            Places.Undo()
        end,
        disabled = function()
            return not Places.CanUndo()
        end,
    },
    tileRow(
        "None",
        "none remove no gradient original back default" .. WORDS,
        { { name = "None (as it was before)", click = pick(nil) } },
        function()
            local place = Places.Chosen()
            if not place then
                return nil, false
            end
            return Places.Current(place) == "none" and 1 or nil, Places.Takes(place)
        end,
        nil,
        function()
            local place = Places.Chosen()
            return place ~= nil and Places.Current(place) ~= "none"
        end,
        pick(nil)
    ),
}
local packs, byPack = {}, {}
for _, gradient in ipairs(ns.GradientData.gradients) do
    if not byPack[gradient.pack] then
        byPack[gradient.pack] = {}
        packs[#packs + 1] = gradient.pack
    end
    table.insert(byPack[gradient.pack], gradient)
end
for _, pack in ipairs(packs) do
    items[#items + 1] = packRow(pack, byPack[pack])
end
Kit.AddCard(PAGE, { label = "Gradients", items = items })

-- A palette has a pair of colors for every use; these few show what it is like.
local SAMPLE = { "HOSTILE", "FRIENDLY", "MANA", "CAST", "PALADIN" }

local palettes = {
    label = "Bar palettes",
    desc = "The colors of bars that are not set to one gradient: class, reaction, power and cast colors.",
    items = {},
}
if ns.gradientsError then
    -- Gradients.lua asks for this call. When it is there, the palettes are missing because of an error.
    local gradients = ns.DUI.Gradients
    local there = type(gradients) == "table" and type(gradients.RegisterPalette) == "function"
    palettes.items[1] = {
        type = "text",
        label = there and ns.ErrorWords("some palettes are missing") .. " The gradients above still work."
            or "This version of DaylightUI does not take our palettes. The gradients above still work.",
    }
else
    local tiles, names = {}, {}
    for i, palette in ipairs(ns.GradientData.palettes) do
        local pieces = {}
        for k, key in ipairs(SAMPLE) do
            pieces[k] = { palette.set[key].lo, palette.set[key].hi }
        end
        names[i] = palette.label
        tiles[i] = {
            name = palette.label,
            pieces = pieces,
            click = function()
                Places.UsePalette(palette)
            end,
        }
    end
    palettes.items[1] = tileRow(
        "Bar palettes",
        table.concat(names, " ") .. " bar palette gradient use",
        tiles,
        function()
            local current = API.GetSetting("general", "gradients.palette")
            for i, palette in ipairs(ns.GradientData.palettes) do
                if palette.id == current then
                    return i, true
                end
            end
            return nil, true
        end
    )
    palettes.items[2] = {
        type = "text",
        label = "To stop using one, pick another in DaylightUI: Look, Gradients, Gradient palette.",
    }
end
Kit.AddCard(PAGE, palettes)
