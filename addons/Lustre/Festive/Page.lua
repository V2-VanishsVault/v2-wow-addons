-- The Festive page (docs/plan/lustre.md, "Festive decorations"): when the decorations hang, a preview of each holiday,
-- how many and how strong, what moves, and which frames. Core/Plugin.lua declares the page.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Kit, Festive, Art = ns.API, ns.PageKit, ns.Festive, ns.FestiveArt
local PAGE = "Lustre.festive"
local WORDS = "festive holiday decorations christmas halloween easter winter veil"
local EXAMPLE, TALL = 560, 190 -- the most the example is wide, and its height
local GROUNDS = { { 0.9, 0.93, 0.97 }, { 0.38, 0.43, 0.28 }, { 0.07, 0.07, 0.09 } }

local page = ns.LookEdits.New(false)
local picked -- the holiday of the last preview: the example shows it too

local function save(key, value)
    page.Save({ { key = key, value = value } })
end

-- What the example shows.
local function holidayNow()
    local mode = Festive.Get("mode")
    return picked or Art.LABEL[mode] and mode or Festive.Today() or Art.HOLIDAYS[1].id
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
    unit:SetPoint("TOPLEFT", view, "TOPLEFT", 44, -42)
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
        button:SetPoint("TOPLEFT", view, "TOPLEFT", 292 + (i - 1) * 43, -48)
        bar(button, 3, -3, 32, 32, color[1], color[2], color[3])
        words(button, tostring(i), "TOPLEFT", 5, -7)
        buttons[i] = button
    end
    local info = box(view, 440, 24, 1)
    info:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 24, 30)
    words(info, "Gold 12", "LEFT", 12, 0)
    words(info, "Durability 96%", "LEFT", 130, 0)
    words(info, "21:40", "LEFT", 380, 0)

    local drawn, much
    local art = ns.FrameArt.New({
        guard = ns.Guard("festiveError", function() end),
        wants = function()
            return true
        end,
        dress = function(spot)
            Art.Dress(spot, drawn, much)
        end,
        wake = function(spot)
            spot.shines, spot.moves = nil, nil
            local motion = API.MotionOn()
            Art.Move(spot, motion and Festive.Get("twinkle"), motion and Festive.Get("moves"))
        end,
        rest = function(spot)
            Art.Move(spot, false, false)
        end,
    })

    return function(wide)
        view:SetSize(wide, TALL)
        for i, ground in ipairs(grounds) do
            local left, right = math.floor(wide * (i - 1) / 3), math.floor(wide * i / 3)
            ground:ClearAllPoints()
            ground:SetPoint("TOPLEFT", view, "TOPLEFT", left, 0)
            ground:SetSize(right - left, TALL)
        end
        if drawn ~= holidayNow() or much ~= Festive.Get("amount") then
            drawn, much = holidayNow(), Festive.Get("amount")
            art:Adopt(unit, "unit", { portrait = face, portraitRound = true })
            for _, button in ipairs(buttons) do
                art:Adopt(button, "action")
            end
            art:Adopt(info, "infobar")
        end
        local motion = API.MotionOn()
        art:Each(function(spot)
            spot.root:SetAlpha(Festive.Get("strength"))
            Art.Move(spot, motion and Festive.Get("twinkle"), motion and Festive.Get("moves"))
        end)
        return TALL, "On snow, on grass and in a cave. Preview shows a holiday on your own frames."
    end
end

local function reason()
    if ns.festiveError then
        return { text = ns.ErrorWords("your frames are as they were") }
    elseif Festive.Get("mode") ~= "never" and not API.MotionOn() then
        return {
            text = "Motion effects is off in DaylightUI, so nothing twinkles or moves.",
            button = "Turn it on",
            fix = function()
                page.Save({ { scope = "general", path = "motion", value = true } })
            end,
        }
    end
end

ns.Samples.festive = Kit.Sample({
    title = function()
        return Art.LABEL[holidayNow()]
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

-- Which holiday it is today, and how we know.
local function today()
    if Festive.Get("mode") ~= "real" then
        return "During each holiday follows the game's calendar."
    end
    local id, source = Festive.Today()
    if not id then
        return "No holiday today."
    end
    return "Today: "
        .. Art.LABEL[id]
        .. (
            source == "calendar" and ", from the game's calendar."
            or ", by Lustre's own dates. The calendar did not say."
        )
end

add(page.UndoRow)
add(Kit.MenuRow({
    label = "Decorations",
    search = WORDS .. " never always during on off",
    choices = function()
        return Festive.MODES
    end,
    current = function()
        for _, one in ipairs(Festive.MODES) do
            if one.id == Festive.Get("mode") then
                return one
            end
        end
        return Festive.MODES[1]
    end,
    choose = function(id)
        picked = nil
        save("festive.mode", id)
    end,
    nothing = "",
}))
add({ type = "text", label = today })
for _, holiday in ipairs(Art.HOLIDAYS) do
    add({
        type = "button",
        label = "Preview " .. holiday.label,
        desc = "On all frames picked below, for 20 seconds, also while the decorations are off. Press again to stop.",
        text = "Preview",
        func = function()
            if Festive.Previews() == holiday.id then
                Festive.Preview(nil)
            else
                picked = holiday.id
                Festive.Preview(holiday.id)
            end
            API.RefreshOptions()
        end,
    })
end
slider(
    "festive.amount",
    "Amount",
    0.2,
    "From a garland with a few pieces to swags, hanging things and more in the corners."
)
slider("festive.strength", "Strength", 0.2, "From faint to solid.")
toggle("festive.twinkle", "Twinkling lights", "Lamps glow and fade, flames flicker. Off keeps them lit and still.")
toggle("festive.moves", "Swaying and falling", "Hanging things sway, and petals and leaves fall now and then.")
for _, group in ipairs(ns.FrameArt.KINDS) do
    toggle("festive.kinds." .. group.id, group.label, group.desc)
end
add({
    type = "button",
    label = "Holidays of the calendar",
    desc = "Writes their numbers, names and dates to the chat, so you can report them. /dui festive does the same.",
    text = "Write to chat",
    func = Festive.Tell,
})

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua).
function ns.ResetFestive()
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
    collect("festive", ns.Default("festive"))
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "Festive", items = items })
