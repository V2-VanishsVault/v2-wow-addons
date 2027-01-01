-- The Day and Night page (docs/plan/day-arc.md, ADR-0143), laid out like the Arrows page: above it, always in sight, a
-- live example in which a day passes in half a minute, then the switch, the shapes and landscapes as tiles, the size,
-- the words and the fade. Core/Plugin.lua declares the page.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Kit, Arc, Scene = ns.API, ns.PageKit, ns.DayArc, ns.DayScene
local PAGE = "Lustre.daynight"
local WORDS = "day night sun moon sky time clock arc"
local EXAMPLE, RING = 300, 170 -- the most the example is wide, and the ring in it
local TILE = 92 -- how wide a scene on a tile is at most
local DAY = 30 -- how many seconds the example takes for a day
local SHOWN = 0.36 -- the time of day on the tiles: a morning, with the sun well up

local page = ns.LookEdits.New(false)
local get = Arc.Get

local function key(name)
    return "dayArc." .. name
end

local function save(name, value)
    page.Save({ { key = key(name), value = value } })
end

local function shape()
    return Scene.Find(Scene.SHAPES, get("shape"))
end

local function isArc()
    return shape().rx ~= nil
end

-- ---------------------------------------------------------------------------------------------
-- The live example
-- ---------------------------------------------------------------------------------------------

local function reason()
    if ns.dayArcError then
        return { text = ns.ErrorWords("it does not show") }
    elseif get("on") ~= true then
        return {
            text = "Day and Night is switched off.",
            button = "Turn it on",
            fix = function()
                save("on", true)
            end,
        }
    elseif Arc.Around() and not (type(Minimap) == "table" and Minimap:IsVisible()) then
        return { text = "There is no minimap on the screen now, so the ring round it is gone too." }
    elseif get("fade.mode") ~= "never" then
        return { text = "It fades, so you may not see it now." }
    end
end

local function wideOf(width)
    local now = shape()
    return math.min(width, now.round and RING or EXAMPLE, get("widths." .. now.id))
end

local function example(stage)
    local body = CreateFrame("Frame", nil, stage)
    local scene = Scene.New(body)
    local driver = CreateFrame("Frame", nil, stage) -- hidden with the page, and then it runs nothing
    local phase
    local function pass(_, elapsed)
        phase = (phase + elapsed / DAY) % 1
        scene.At(phase)
    end
    return function(wide)
        local now, words = shape(), Arc.Words()
        local look = Arc.Look()
        look.scale = math.min(1, wide / get("widths." .. now.id))
        local w, h = scene.Set(look, wide)
        body:SetSize(w, h)
        body:ClearAllPoints()
        body:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
        local size = get("textSize")
        scene.Say(words, size, Arc.Around())
        local moves = API.MotionOn()
        if not moves then
            phase = nil
        end
        phase = phase or Arc.Phase()
        driver:SetScript("OnUpdate", moves and pass or nil)
        scene.At(phase)
        local under = words and (now.from or Arc.Around()) and size + 8 or 0
        local real = not Arc.Around() and get("widths." .. now.id) > wide and " Smaller than on the screen." or ""
        return h + under, (moves and "A day in half a minute." or "As it is now.") .. real
    end
end

ns.Samples.daynight = Kit.Sample({
    title = function()
        return "Day and Night"
    end,
    wide = wideOf,
    make = example,
    reason = reason,
})

-- ---------------------------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------------------------

local items = {}
local function add(row)
    items[#items + 1] = row
end

local function named(list)
    local out = {}
    for i, one in ipairs(list) do
        out[i] = one.label
    end
    return table.concat(out, " ")
end

local function toggle(name, label, desc, hidden)
    add({
        type = "toggle",
        key = key(name),
        label = label,
        desc = desc,
        default = ns.Default(key(name)),
        hidden = hidden,
    })
end

local function slider(name, label, min, max, step, desc, hidden)
    add({
        type = "slider",
        key = key(name),
        label = label,
        desc = desc,
        default = ns.Default(key(name)),
        min = min,
        max = max,
        step = step,
        hidden = hidden,
    })
end

local function menu(name, label, search, list, hidden)
    add(Kit.MenuRow({
        label = label,
        search = WORDS .. " " .. search .. " " .. named(list),
        choices = function()
            return list
        end,
        current = function()
            return Scene.Find(list, get(name))
        end,
        choose = function(id)
            save(name, id)
        end,
        nothing = "",
        hidden = hidden,
    }))
end

-- Tiles with a small scene on each. part = "shape" or "land"; the rest is as the player has it now.
local function sceneRow(title, part, list, hidden)
    local tiles = {}
    for i, one in ipairs(list) do
        tiles[i] = {
            name = one.label,
            id = one.id,
            click = function()
                save(part, one.id)
            end,
        }
    end
    add(Kit.TileRow({
        label = title,
        title = title,
        search = WORDS .. " " .. part .. " " .. named(list),
        hidden = hidden,
        width = 104,
        height = part == "shape" and 86 or 80,
        columns = #tiles,
        tiles = tiles,
        state = function()
            local now = Scene.Find(list, get(part)).id
            for i, tile in ipairs(tiles) do
                if tile.id == now then
                    return i, true
                end
            end
        end,
        paint = function(item, tile, each)
            if not item.scene then
                item.body = CreateFrame("Frame", nil, item.button)
                item.scene = Scene.New(item.body)
            end
            local look = Arc.Look()
            look[part] = tile.id
            if part == "land" then
                look.sky = true
            end
            local tall = part == "shape" and 54 or 48
            local wide = math.min(TILE, each - 12, tall / Scene.Find(Scene.SHAPES, look.shape).high)
            look.scale = 0.5
            local w, h = item.scene.Set(look, wide)
            item.body:SetSize(w, h)
            item.body:ClearAllPoints()
            item.body:SetPoint("CENTER", item.button, "TOP", 0, -(tall / 2 + 6))
            item.scene.At(SHOWN)
        end,
    }))
end

add(Kit.SwitchRow({
    label = "Show it",
    search = WORDS .. " on off switch enable",
    state = function()
        local on = get("on") == true
        local where = Arc.Around() and "It follows the minimap" or "Move it in DaylightUI's unlock mode (/dui unlock)"
        return on, true, on and where or "Off"
    end,
    click = function()
        save("on", get("on") ~= true)
    end,
}))
add(page.UndoRow)

sceneRow("Shape", "shape", Scene.SHAPES)
toggle(
    "around",
    "Round the minimap",
    "The ring lies round the minimap and follows it. It is a circle, so the minimap should be round.",
    function()
        return shape().id ~= "ring"
    end
)
local function noSky()
    return get("sky") ~= true
end
toggle("sky", "Sky behind it", "Off: only the sun or the moon on its way, without a border.")
sceneRow("Landscape", "land", Scene.LANDS, function()
    return not isArc() or noSky()
end)
if type(API.OpenOptions) == "function" then
    add({
        type = "button",
        label = "Its border",
        desc = "It wears the border of your frames, bent to its shape. The Borders page has one just for it, as "
            .. "Day and Night.",
        text = "Open the Borders page",
        func = function()
            API.OpenOptions("Lustre.borders")
        end,
        hidden = noSky,
    })
end
for _, one in ipairs(Scene.SHAPES) do
    slider("widths." .. one.id, "Width", one.round and 100 or 120, 700, 5, nil, function()
        return shape().id ~= one.id or Arc.Around()
    end)
end

add({
    type = "text",
    label = "The sun and the moon follow the sky of the game: when it says that the day begins or ends, they rise and "
        .. "set. A day there is as long as a real one and goes by the realm's clock.",
})
toggle("text", "Show the time as text")
local function noText()
    return get("text") ~= true
end
menu("zone", "Which time the text shows", "realm local mine server game", {
    { id = "realm", label = "The game's (realm)" },
    { id = "local", label = "Yours" },
}, noText)
menu("hours", "Hours", "12 24 am pm format", {
    { id = "game", label = "As the game's clock" },
    { id = "12", label = "12 hours" },
    { id = "24", label = "24 hours" },
}, noText)
slider("textSize", "Size of the text", 8, 40, 1, nil, noText)
toggle("tip", "Tooltip", "Point at it for your time, the realm's and the resets. On the ring: at the sun or moon.")

menu("fade.mode", "Fade", "fade hide combat mouse visible", {
    { id = "never", label = "Always shown" },
    { id = "ooc", label = "Fades out of combat" },
    { id = "combat", label = "Fades in combat" },
    { id = "always", label = "Fades until you point at it" },
})
local function stays()
    return get("fade.mode") == "never"
end
add({
    type = "slider",
    key = key("fade.alpha"),
    label = "How visible when faded",
    desc = "How much of it you still see. At 0 it is gone.",
    default = 0,
    min = 0,
    max = 0.9,
    step = 0.05,
    unit = "%",
    hidden = stays,
})
toggle("fade.mouseover", "Show when you point at it", "It comes back while the mouse is over it.", stays)
slider("fade.delay", "Seconds before it fades", 0, 30, 0.5, nil, stays)

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua), its place on the screen too.
function ns.ResetDayArc()
    local keys = {}
    local function collect(path, defaults)
        for name, value in pairs(defaults) do
            if type(value) == "table" then
                collect(path .. "." .. name, value)
            elseif name ~= "newSpot" then
                keys[#keys + 1] = path .. "." .. name
            end
        end
    end
    collect("dayArc", ns.Default("dayArc"))
    page.Reset(keys)
    Arc.ForgetSpot()
end

Kit.AddCard(PAGE, { label = "Day and Night", items = items })
