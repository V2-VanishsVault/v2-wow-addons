-- The Cursor page (docs/plan/cursor.md, ADR-0155): above it a live example with a pointer that moves by itself over
-- snow, grass and a cave, then a switch for each of the three parts, and the settings of the one the page is about.
-- Core/Plugin.lua declares the page.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Kit, Cursor = ns.API, ns.PageKit, ns.Cursor
local Draw, Around, Trail, Ring = ns.CursorKit, ns.CursorAround, ns.CursorTrail, ns.CursorRing
local PAGE = "Lustre.cursor"
local WORDS = "cursor mouse pointer find"
local EXAMPLE, TALL = 420, 150 -- the most the example is wide, and its height
local GROUNDS = { { 0.9, 0.93, 0.97 }, { 0.38, 0.43, 0.28 }, { 0.07, 0.07, 0.09 } }
local ROUND = 4 -- seconds from one cast of the example to the next
local TITLES = { around = "Around the cursor", trail = "Trail", ring = "Ring" }
local MODULES = { around = Around, trail = Trail, ring = Ring }

local page = ns.LookEdits.New(false)
local get = Cursor.Get

local function key(name)
    return "cursor." .. name
end

local function save(name, value)
    page.Save({ { key = key(name), value = value } })
end

local function place()
    return TITLES[get("place")] and get("place") or "around"
end

local function turnOn(part)
    page.Save({ { key = key(part .. ".on"), value = true }, { key = key("place"), value = part } })
end

local function useOurs()
    save("theirsKept", false)
end

-- ---------------------------------------------------------------------------------------------
-- The live example
-- ---------------------------------------------------------------------------------------------

local function reason()
    local part = place()
    if ns.cursorError then
        return { text = ns.ErrorWords("nothing shows round the pointer") }
    elseif get(part .. ".on") ~= true then
        return {
            text = TITLES[part] .. " is switched off.",
            button = "Turn it on",
            fix = function()
                turnOn(part)
            end,
        }
    elseif part == "ring" and Cursor.AfterFight() then
        return { text = "DaylightUI's own cursor ring goes away after the fight. This one shows then." }
    elseif part == "ring" and Cursor.RingWaits() then
        return {
            text = "DaylightUI's own cursor ring is on, so this one waits.",
            button = "Use this one",
            fix = useOurs,
        }
    elseif not API.MotionOn() then
        return {
            text = "Motion effects is off in DaylightUI, so "
                .. (part == "trail" and "there is no trail." or "it stands still."),
            button = "Turn it on",
            fix = function()
                page.Save({ { scope = "general", path = "motion", value = true } })
            end,
        }
    elseif get(part .. ".when") ~= "always" then
        return { text = "In the game it shows only at the time you picked." }
    end
end

-- How far the parts that show reach from the pointer, in units.
local function reach(on)
    local far = 0
    if on.around then
        far = 1.25 * get("around.distance") + get("around.size")
        if Around.Find(get("around.look")).space then
            far = far - Around.MIDDLE.y
        end
    end
    if on.ring then
        local size = get("ring.size")
        far = math.max(far, size / 2 + Ring.Room(size, get("ring.thickness")))
    end
    return far
end

local function example(stage)
    local view = CreateFrame("Frame", nil, stage)
    view:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
    view:SetClipsChildren(true)
    local grounds = {}
    for i, color in ipairs(GROUNDS) do
        grounds[i] = view:CreateTexture(nil, "BACKGROUND")
        grounds[i]:SetColorTexture(color[1], color[2], color[3], 1)
    end
    -- All of it hangs here, drawn smaller when the player's settings reach further than the example does.
    local body = CreateFrame("Frame", nil, view)
    body:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, 0)
    local small = 1
    local made, on = {}, {}
    local hand = CreateFrame("Frame", nil, body)
    hand:SetSize(18, 18)
    local arrow = hand:CreateTexture(nil, "OVERLAY")
    arrow:SetAllPoints(hand)
    arrow:SetTexture(Draw.File("pointer"))
    local t, casting, width = 0, 0, EXAMPLE

    local function step(dt)
        t = t + dt
        -- A loop that is quick in the middle and turns at the sides, as a hand does.
        local x = width / 2 + (width / 2 - 62) * math.sin(t * 1.5)
        local y = TALL / 2 + (TALL / 2 - 52) * math.sin(t * 3 + 0.6)
        x, y = x / small, y / small
        hand:SetPoint("TOPLEFT", body, "BOTTOMLEFT", x - 3, y + 3)
        if on.around then
            Around.Step(made.around, dt, x, y)
        end
        if on.trail then
            Trail.Step(made.trail, dt, x, y)
        end
        if on.ring then
            Ring.Step(made.ring, dt, x, y)
            casting = casting - dt
            if casting <= 0 then
                casting = ROUND
                if get("ring.gcd") then
                    Ring.Gcd(made.ring, GetTime(), 1.5)
                end
                if get("ring.cast") then
                    Ring.Cast(made.ring, GetTime(), 2.5, false)
                end
            end
        end
    end
    local driver = CreateFrame("Frame", nil, stage) -- hidden with the page, and then it runs nothing
    local function pass(_, elapsed)
        step(math.min(elapsed, 0.1))
    end

    return function(wide)
        width = wide
        view:SetSize(wide, TALL)
        for i, ground in ipairs(grounds) do
            local left, right = math.floor(wide * (i - 1) / 3), math.floor(wide * i / 3)
            ground:ClearAllPoints()
            ground:SetPoint("TOPLEFT", view, "TOPLEFT", left, 0)
            ground:SetSize(right - left, TALL)
        end
        local moves, part, also = API.MotionOn(), place(), {}
        for _, name in ipairs(Cursor.PARTS) do
            on[name] = (name == part or get(name .. ".on") == true) and (name ~= "trail" or moves)
            if on[name] then
                made[name] = made[name] or MODULES[name].New(body)
                MODULES[name].Set(made[name], Cursor.Look(name))
                if name ~= part then
                    also[#also + 1] = TITLES[name]
                end
            elseif made[name] and name == "trail" then
                Trail.Clear(made.trail)
            end
            if made[name] and name ~= "trail" then
                MODULES[name].Fade(made[name], on[name] and 1 or 0)
            end
        end
        local fits = math.min(1, (TALL / 2 - 4) / math.max(1, reach(on)))
        if fits ~= small and made.trail then
            Trail.Clear(made.trail) -- its marks lie where the old scale had them
        end
        small = fits
        body:SetScale(small)
        body:SetSize(wide / small, TALL / small)
        hand:SetFrameLevel(view:GetFrameLevel() + 20)
        driver:SetScript("OnUpdate", moves and pass or nil)
        step(0)
        local words = "On snow, on grass and in a cave."
        if #also > 0 then
            words = words .. " With what else is on: " .. table.concat(also, ", ") .. "."
        end
        if small < 1 then
            words = words .. " Smaller than on the screen."
        end
        return TALL, words
    end
end

ns.Samples.cursor = Kit.Sample({
    title = function()
        return TITLES[place()]
    end,
    wide = function(width)
        return math.min(width, EXAMPLE)
    end,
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

-- Hidden unless the page is about that part, or when more says so.
local function away(part, more)
    return function()
        return place() ~= part or more ~= nil and more()
    end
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

local function colors(part, of)
    local rows = ns.LookColors.Rows(page.Resets({
        words = WORDS .. " " .. TITLES[part],
        get = function()
            return get(part .. ".color")
        end,
        set = function(word)
            save(part .. ".color", word)
        end,
        first = function()
            return {
                {
                    name = "Class color",
                    word = "class",
                    colors = function()
                        return Draw.Stops("class")
                    end,
                },
            }
        end,
        hidden = away(part),
        title = "Color" .. of,
        of = of,
        calm = true,
    }, key(part .. ".color")))
    for _, row in ipairs(rows) do
        add(row)
    end
end

-- Tiles with a still picture of each look, in the color the player has now.
local function lookRow(part, title, list, columns, paint)
    local tiles = {}
    for i, one in ipairs(list) do
        tiles[i] = {
            name = one.label,
            id = one.id,
            click = function()
                save(part .. ".look", one.id)
            end,
        }
    end
    local row = {
        label = title,
        title = title,
        search = WORDS .. " look animation " .. named(list),
        hidden = away(part),
        width = 112,
        height = 88,
        columns = columns,
        tiles = tiles,
        state = function()
            local now = MODULES[part].Find(get(part .. ".look")).id
            for i, tile in ipairs(tiles) do
                if tile.id == now then
                    return i, true
                end
            end
        end,
        paint = function(item, tile, each)
            if not item.view then
                item.view = CreateFrame("Frame", nil, item.button)
                item.view:SetPoint("TOP", item.button, "TOP", 0, -3)
                item.view:SetClipsChildren(true)
                item.made = MODULES[part].New(item.view)
            end
            local wide = each - 8
            item.view:SetSize(wide, 62)
            local set = Cursor.Look(part)
            set.look, set.opacity = tile.id, 1
            paint(item.made, set, wide)
        end,
    }
    add(Kit.TileRow(page.Resets(row, key(part .. ".look"))))
end

local function paintAround(o, set, wide)
    local look = Around.Find(set.look)
    set.moves = false
    set.distance, set.size, set.count = 19, 9, look.count and get("around.counts." .. look.id)
    Around.Set(o, set)
    Around.Fade(o, 1)
    Around.Step(o, 0, wide / 2 - o.middleX, 31 - o.middleY) -- no pointer here: right in the middle
end

local function paintTrail(o, set, wide)
    set.length, set.width, set.stay, set.density = wide * 1.5, 8, 1, 1.3
    Trail.Set(o, set)
    Trail.Clear(o)
    for i = 0, 12 do
        local s = i / 12
        Trail.Step(o, 0.05, 14 + (wide - 28) * s, 31 + 15 * math.sin(s * 5.2 - 0.6))
    end
end

local ABOUT = {
    around = "Small animations that turn round the pointer. They need no ring.",
    trail = "A light that follows the pointer.",
    ring = "A ring round the pointer, for your global cooldown and casts too.",
}
add(Kit.ChangedRow(PAGE))
for _, part in ipairs(Cursor.PARTS) do
    -- Rows of ours: turning a part on also makes the page about it.
    local row = {
        label = TITLES[part],
        search = WORDS .. " " .. TITLES[part] .. " on off switch enable animation circle",
        desc = function()
            local words = ABOUT[part]
            if part == "ring" and get("ring.on") == true and Cursor.RingWaits() then
                words = words
                    .. (
                        Cursor.AfterFight() and " It shows after the fight."
                        or " It waits while DaylightUI's own ring is on."
                    )
            end
            return words
        end,
        state = function()
            return get(part .. ".on") == true, true, ""
        end,
        click = function()
            if get(part .. ".on") == true then
                save(part .. ".on", false)
            else
                turnOn(part)
            end
        end,
    }
    add(Kit.SwitchRow(page.Resets(row, key(part .. ".on"))))
end
add(page.UndoRow)

-- DaylightUI's own ring, and its trail with it. Said also while nothing of ours is on: it is why the player is here.
local function besideTheirs()
    return Cursor.TheirsOn() and get("ring.on") ~= true
end
add({
    type = "text",
    label = "DaylightUI's own cursor ring is on. It rests while Ring is on here, or you can turn it off.",
    hidden = function()
        return not besideTheirs()
    end,
})
add({
    type = "button",
    label = "DaylightUI's cursor ring",
    desc = "Turns off Cursor ring in DaylightUI's settings. Undo brings it back.",
    text = "Turn it off",
    func = function()
        page.Save({ { scope = "QoL", path = "cursorRing", value = false } })
    end,
    hidden = function()
        return not besideTheirs()
    end,
})

local PLACES = {}
for i, part in ipairs(Cursor.PARTS) do
    PLACES[i] = { id = part, label = TITLES[part] }
end
-- What the page is about, no setting: so it has no arrow and is no change.
add(Kit.MenuRow({
    label = "Settings for",
    search = WORDS .. " part " .. named(PLACES),
    desc = "The part the example and the rows below are about.",
    choices = function()
        return PLACES
    end,
    current = function()
        return { id = place(), label = TITLES[place()] }
    end,
    choose = function(id)
        save("place", id)
    end,
}))
local TWO = { Cursor.WHENS[1], Cursor.WHENS[2] }

lookRow("around", "Look", Around.LOOKS, 5, paintAround)
for _, look in ipairs(Around.LOOKS) do
    if look.count then
        slider(
            "around.counts." .. look.id,
            "How many",
            look.count[1],
            look.count[2],
            1,
            nil,
            away("around", function()
                return Around.Find(get("around.look")).id ~= look.id
            end)
        )
    end
end
slider("around.opacity", "Opacity", 0.1, 1, 0.05, "From faint to fully bright.", away("around"), "%")
slider(
    "around.distance",
    "Distance from the cursor",
    6,
    120,
    1,
    "From the pointer to the pieces.",
    away("around"),
    "px"
)
slider(
    "around.size",
    "Size of the pieces",
    3,
    40,
    1,
    "Of each light, star or rune.",
    away("around", function()
        local look = Around.Find(get("around.look"))
        return look.plain == true or look.id == "sonar" and get("around.counts.sonar") == 0 -- a sweep without points
    end),
    "px"
)
slider("around.speed", "Speed", 0.25, Around.FASTEST, 0.05, "How fast it moves.", away("around"), "x")
toggle("around.reverse", "The other way round", "Turns the other way. Rings close in, and embers fall.", away("around"))
menu(
    "around.when",
    "When it shows",
    "when combat shake",
    Cursor.WHENS,
    "Always, or only when you need to find it.",
    away("around")
)
for id, words in pairs({
    shake = "Move the mouse quickly back and forth, three or four times.",
    rest = "Once the mouse has been still for 3 seconds, its next move shows it.",
}) do
    add({
        type = "text",
        label = words,
        hidden = away("around", function()
            return get("around.when") ~= id
        end),
    })
end
slider(
    "around.stay",
    "How long it stays",
    0.5,
    8,
    0.5,
    "After that it fades out.",
    away("around", function()
        local when = get("around.when")
        return when == "always" or when == "combat"
    end),
    "s"
)
colors("around", " around the cursor")

lookRow("trail", "Look of the trail", Trail.LOOKS, 4, paintTrail)
slider("trail.opacity", "Opacity of the trail", 0.1, 1, 0.05, "From faint to fully bright.", away("trail"), "%")
slider("trail.length", "Length", 60, 600, 10, "The most it trails behind the pointer.", away("trail"), "px")
slider("trail.width", "Width", 4, 48, 1, "Across the trail.", away("trail"), "px")
slider("trail.stay", "How long it stays", 0.2, 3, 0.1, "Until each piece of it is gone.", away("trail"), "s")
slider(
    "trail.density",
    "How dense",
    0.3,
    2,
    0.1,
    "More or fewer pieces along the way. A very long trail has room for fewer.",
    away("trail", function()
        return Trail.Find(get("trail.look")).strip ~= nil
    end),
    "x"
)
menu("trail.when", "When the trail shows", "when combat", TWO, "Always, or in combat only.", away("trail"))
colors("trail", " of the trail")

slider("ring.size", "Size", 24, 160, 2, "Across the ring.", away("ring"), "px")
slider("ring.thickness", "Thickness", 1, #Ring.THICKNESS, 1, "From a thin line to a wide band.", away("ring"))
slider("ring.opacity", "Opacity of the ring", 0.1, 1, 0.05, "From faint to fully bright.", away("ring"), "%")
slider("ring.glow", "Glow", 0, 1, 0.05, "A soft light along the ring.", away("ring"), "%")
menu(
    "ring.motion",
    "Motion",
    "comet breathe still",
    Ring.MOTIONS,
    "What the ring does while you do nothing.",
    away("ring")
)
menu("ring.when", "When the ring shows", "when combat", TWO, "Always, or in combat only.", away("ring"))
toggle("ring.gcd", "Global cooldown", "A thin ring outside it runs down with each global cooldown.", away("ring"))
toggle(
    "ring.flash",
    "Flash when it is over",
    "A short light as the global cooldown ends.",
    away("ring", function()
        return get("ring.gcd") ~= true
    end)
)
toggle("ring.cast", "Casts", "A second ring fills up as you cast, and runs down as you channel.", away("ring"))
add({
    type = "text",
    label = "While this ring is on, DaylightUI's own cursor ring rests. Turn this one off and you have it back.",
    hidden = away("ring", function()
        return get("ring.on") ~= true or Cursor.RingWaits() or not API.IsModuleEnabled("QoL")
    end),
})
colors("ring", " of the ring")

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua).
function ns.ResetCursor()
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
    collect("cursor", ns.Default("cursor"))
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "Cursor", items = items })
