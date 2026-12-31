-- The Weather page (docs/plan/lustre.md, "Weather on the frames"): on or off, which weather, how much of it, which
-- frames, a preview of each, and what the game says about the weather now. Core/Plugin.lua declares the page.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Kit, Weather, Art = ns.API, ns.PageKit, ns.Weather, ns.WeatherArt
local PAGE = "Lustre.weather"
local WORDS = "weather snow rain sand ice frost icicles"
local EXAMPLE, TALL = 560, 170 -- the most the example is wide, and its height
local GROUNDS = { { 0.9, 0.93, 0.97 }, { 0.38, 0.43, 0.28 }, { 0.07, 0.07, 0.09 } }
local GROW = 4 -- seconds the example takes to settle
local LABEL = { snow = "Snow", rain = "Rain", sand = "Sand" }

local page = ns.LookEdits.New(false)
local picked -- the weather of the last preview: the example shows it too

local function save(key, value)
    page.Save({ { key = key, value = value } })
end

-- What the example shows.
local function kindNow()
    local source = Weather.Get("source")
    return picked or LABEL[source] and source or Weather.Read() or "snow"
end

-- ---------------------------------------------------------------------------------------------
-- The live example: a unit frame with its portrait, action buttons and an Info Bar, all made here
-- ---------------------------------------------------------------------------------------------

local function box(parent, w, h, level)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f:SetFrameLevel(parent:GetFrameLevel() + level)
    local edge = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    edge:SetAllPoints(f)
    edge:SetColorTexture(0.34, 0.33, 0.36, 1)
    local face = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    face:SetPoint("TOPLEFT", f, "TOPLEFT", 1.5, -1.5)
    face:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1.5, 1.5)
    face:SetColorTexture(0.09, 0.09, 0.11, 1)
    return f
end

local function bar(parent, x, y, w, h, r, g, b)
    local texture = parent:CreateTexture(nil, "BORDER")
    texture:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    texture:SetSize(w, h)
    texture:SetColorTexture(r, g, b, 1)
end

local function words(parent, text, point, x, y)
    local line = API.Text(parent, "body", "LEFT")
    line:SetPoint(point, parent, point, x, y)
    line:SetText(text)
    return line
end

local function disc(parent, size, r, g, b, level)
    local texture = parent:CreateTexture(nil, "ARTWORK", nil, level)
    texture:SetPoint("CENTER", parent, "CENTER", 0, 0)
    texture:SetSize(size, size)
    texture:SetTexture(ns.Texture("dayarc/disc", "png"))
    texture:SetVertexColor(r, g, b, 1)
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

    local unit = box(view, 210, 52, 1)
    unit:SetPoint("TOPLEFT", view, "TOPLEFT", 44, -34)
    bar(unit, 40, -4, 166, 27, 0.25, 0.6, 0.3)
    bar(unit, 40, -33, 166, 15, 0.2, 0.36, 0.7)
    words(unit, "Traveler", "TOPLEFT", 48, -10)
    words(unit, "84%", "TOPLEFT", 168, -10)
    local face = CreateFrame("Frame", nil, unit)
    face:SetSize(70, 70)
    face:SetPoint("CENTER", unit, "LEFT", 8, 0)
    face:SetFrameLevel(unit:GetFrameLevel() + 3)
    disc(face, 70, 0.62, 0.52, 0.32, 0)
    disc(face, 60, 0.16, 0.19, 0.26, 1)
    disc(face, 24, 0.75, 0.6, 0.48, 2)

    local buttons = {}
    for i, color in ipairs({ { 0.5, 0.2, 0.12 }, { 0.16, 0.3, 0.52 }, { 0.3, 0.42, 0.18 }, { 0.4, 0.28, 0.5 } }) do
        local button = box(view, 38, 38, 1)
        button:SetPoint("TOPLEFT", view, "TOPLEFT", 292 + (i - 1) * 43, -40)
        bar(button, 3, -3, 32, 32, color[1], color[2], color[3])
        words(button, tostring(i), "TOPLEFT", 5, -7)
        buttons[i] = button
    end
    local info = box(view, 440, 24, 1)
    info:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 24, 24)
    words(info, "Gold 12", "LEFT", 12, 0)
    words(info, "Durability 96%", "LEFT", 130, 0)
    words(info, "21:40", "LEFT", 380, 0)

    local kind, level, t = nil, 0, 0
    local spots = {}
    local art = ns.FrameArt.New({
        guard = ns.Guard("weatherError", function() end),
        wants = function()
            return true
        end,
        dress = function(spot)
            Art.Dress(spot, kind)
        end,
        wake = function(spot)
            spot.moves = nil
            Art.Show(spot, level)
            Art.Move(spot, Weather.Get("falling") and API.MotionOn(), false)
        end,
        rest = function(spot)
            Art.Move(spot, false)
        end,
    })
    local driver = CreateFrame("Frame", nil, stage) -- hidden with the page, and then it runs nothing
    local function settle(_, elapsed)
        t = t + math.min(elapsed, 0.1)
        level = math.min(1, t / GROW) * Weather.Get("amount")
        for i = 1, #spots do
            Art.Show(spots[i], level)
        end
        if t >= GROW then
            driver:SetScript("OnUpdate", nil)
        end
    end

    return function(wide)
        view:SetSize(wide, TALL)
        for i, ground in ipairs(grounds) do
            local left, right = math.floor(wide * (i - 1) / 3), math.floor(wide * i / 3)
            ground:ClearAllPoints()
            ground:SetPoint("TOPLEFT", view, "TOPLEFT", left, 0)
            ground:SetSize(right - left, TALL)
        end
        local now = kindNow()
        local fresh = now ~= kind
        if fresh then
            kind, level, t = now, 0, 0
            spots = {}
            local function adopt(frame, id, shape)
                for _, spot in ipairs(art:Adopt(frame, id, shape)) do
                    spots[#spots + 1] = spot
                end
            end
            adopt(unit, "unit", { portrait = face, portraitRound = true })
            for _, button in ipairs(buttons) do
                adopt(button, "action")
            end
            adopt(info, "infobar")
        end
        if fresh and API.MotionOn() then
            driver:SetScript("OnUpdate", settle)
        elseif not API.MotionOn() or driver:GetScript("OnUpdate") == nil then
            driver:SetScript("OnUpdate", nil)
            t, level = GROW, Weather.Get("amount")
        end
        for _, spot in ipairs(spots) do
            spot.root:SetAlpha(Weather.Get("strength"))
            Art.Show(spot, level)
            Art.Move(spot, Weather.Get("falling") and API.MotionOn(), false)
        end
        return TALL, "On snow, on grass and in a cave. On your frames it settles in about a minute."
    end
end

local function reason()
    if ns.weatherError then
        return { text = ns.ErrorWords("your frames are as they were") }
    elseif Weather.Get("on") and not API.MotionOn() then
        return {
            text = "Motion effects is off in DaylightUI, so nothing falls.",
            button = "Turn it on",
            fix = function()
                page.Save({ { scope = "general", path = "motion", value = true } })
            end,
        }
    end
end

ns.Samples.weather = Kit.Sample({
    title = function()
        return LABEL[kindNow()]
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

local function toggle(key, label, desc)
    add({ type = "toggle", key = key, label = label, desc = desc, default = ns.Default(key) })
end

local function slider(key, label, min, desc)
    add({
        type = "slider",
        key = key,
        label = label,
        desc = desc,
        default = ns.Default(key),
        min = min,
        max = 1,
        step = 0.05,
        unit = "%",
    })
end

local function menu(key, label, search, list, after)
    add(Kit.MenuRow({
        label = label,
        search = WORDS .. " " .. search,
        choices = function()
            return list
        end,
        current = function()
            for _, one in ipairs(list) do
                if one.id == ns.Get(key) then
                    return one
                end
            end
            return list[1]
        end,
        choose = function(id)
            if after then
                after()
            end
            save(key, id)
        end,
        nothing = "",
    }))
end

add(page.UndoRow)
toggle("weather.on", "Weather on your frames", "Snow settles, rain drips and sand drifts on your frames.")
menu("weather.source", "Which weather", "real always outside zone", Weather.SOURCES, function()
    picked = nil
end)
for _, kind in ipairs(Art.KINDS) do
    add({
        type = "button",
        label = "Preview " .. string.lower(LABEL[kind]),
        desc = "On all frames picked below, for 20 seconds, also while the weather is off. Press again to stop.",
        text = "Preview",
        func = function()
            if Weather.Previews() == kind then
                Weather.Preview(nil)
            else
                picked = kind
                Weather.Preview(kind)
            end
            API.RefreshOptions()
        end,
    })
end
slider("weather.amount", "Amount", 0.2, "How much settles before it stops growing.")
slider("weather.strength", "Strength", 0.2, "From faint to solid.")
toggle(
    "weather.falling",
    "Falling flakes, drops and grains",
    "In front of the frames. Off keeps only what lies on them."
)
toggle("weather.indoors", "Melts and dries indoors", "Off keeps it on your frames under a roof too.")
menu("weather.combat", "In combat", "fight less faint hide", Weather.COMBAT)
for _, group in ipairs(ns.FrameArt.KINDS) do
    toggle("weather.kinds." .. group.id, group.label, group.desc)
end
add({
    type = "text",
    label = function()
        return "The game says now: " .. Weather.Raw() .. ". Fog, wind and heat it does not tell."
    end,
})
add({
    type = "button",
    label = "Weather values",
    desc = "Writes what the game says to the chat, so that you can report it. /dui weather does the same.",
    text = "Write to chat",
    func = function()
        ns.Say("Weather: " .. Weather.Raw() .. ".")
    end,
})

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua).
function ns.ResetWeather()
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
    collect("weather", ns.Default("weather"))
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "Weather", items = items })
