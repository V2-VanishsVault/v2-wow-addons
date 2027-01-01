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

local function toggle(name, label, desc, hidden, disabled)
    add(Kit.Toggle({ key = key(name), label = label, desc = desc, hidden = hidden, disabled = disabled }))
end

-- range = { least, most, step, unit }
local function slider(name, label, range, desc, hidden, disabled)
    add(Kit.Slider({
        key = key(name),
        label = label,
        desc = desc,
        min = range[1],
        max = range[2],
        step = range[3],
        unit = range[4],
        hidden = hidden,
        disabled = disabled,
    }))
end

local function menu(name, label, search, list, desc, hidden)
    add(Kit.Dropdown({
        key = key(name),
        label = label,
        desc = desc,
        search = WORDS .. " " .. search .. " " .. named(list),
        list = list,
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
    local row = {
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
    }
    add(Kit.TileRow(page.Resets(row, key(part))))
end

add(Kit.ChangedRow(PAGE))
add(Kit.Toggle({
    key = key("on"), -- the settings button of its handle in unlock mode goes here (Arc.lua)
    label = "Show it",
    search = WORDS .. " on off switch enable",
    desc = "Move it in DaylightUI's unlock mode (/dui unlock). Round the minimap it follows the minimap.",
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
    slider(
        "widths." .. one.id,
        "Width",
        { one.round and 100 or 120, 700, 5, "px" },
        "Each shape keeps its own.",
        function()
            return shape().id ~= one.id or Arc.Around()
        end
    )
end

add({
    type = "text",
    label = "The sun and the moon follow the sky of the game: when it says that the day begins or ends, they rise and "
        .. "set. A day there is as long as a real one and goes by the realm's clock.",
})
toggle("text", "Show the time as text", "Where the shape has room for it.")
local function noText()
    return get("text") ~= true
end
menu("zone", "Which time the text shows", "realm local mine server game", {
    { id = "realm", label = "The game's (realm)" },
    { id = "local", label = "Yours" },
}, "The sun and the moon go by the game's own day, whatever you pick.", noText)
menu("hours", "Hours", "12 24 am pm format", {
    { id = "game", label = "As the game's clock" },
    { id = "12", label = "12 hours" },
    { id = "24", label = "24 hours" },
}, "How the time is written.", noText)
slider("textSize", "Size of the text", { 8, 40, 1, "px" }, "The height of its letters.", noText)
toggle("tip", "Tooltip", "Point at it for your time, the realm's and the resets. On the ring: at the sun or moon.")

-- The names and the order of DaylightUI's own fade rows, so that a fade is the same thing everywhere.
menu("fade.mode", "Visible", "fade hide combat mouse", {
    { id = "never", label = "Always" },
    { id = "ooc", label = "Fade out of combat" },
    { id = "combat", label = "Fade in combat" },
    { id = "always", label = "Fade until mouseover" },
}, "When it fades. While this page is open it shows in full.")
local function stays()
    return get("fade.mode") == "never"
end
slider(
    "fade.alpha",
    "Faded opacity",
    { 0, 0.9, 0.05, "%" },
    "How much of it you still see once it has faded. At 0 it is gone.",
    nil,
    stays
)
toggle("fade.mouseover", "Show on mouseover", "Point at it and it comes back.", nil, stays)
slider("fade.delay", "Delay", { 0, 30, 0.5, "s" }, "How long it waits before it fades.", nil, stays)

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
