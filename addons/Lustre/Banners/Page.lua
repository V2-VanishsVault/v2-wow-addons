-- The Banners and Scenes page (docs/plan/lustre.md, "Banners and scenes", ADR-0142): for each of DaylightUI's three
-- banners and for ours of an achievement a style, its size, speed, strength and color, with the banner playing above;
-- and the scenes along the bottom of the screen. Core/Plugin.lua declares the page.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Kit, Banners, Scenes = ns.API, ns.PageKit, ns.Banners, ns.Scenes
local Draw, Styles, Achievements = ns.BannerKit, ns.BannerStyles, ns.Achievements
local PAGE, QOL = "Lustre.banners", "QoL"
local WORDS = "banner scene notice toast"
local EXAMPLE, TALL = 460, 160 -- the most the example is wide, and its height
local GROUNDS = { { 0.9, 0.93, 0.97 }, { 0.38, 0.43, 0.28 }, { 0.07, 0.07, 0.09 } }
local HOLD, PAUSE = 2.6, 0.5 -- seconds the example stays, and is away
local OWN = "daylight" -- DaylightUI's own look
local EARNED = Achievements.KIND

local page = ns.LookEdits.New(false)
local LIST, PARTS = {}, {} -- the banners: those of Banners.PARTS, then ours; and by id
for _, part in ipairs(Banners.PARTS) do
    LIST[#LIST + 1] = part
end
LIST[#LIST + 1] = { id = EARNED, label = "Achievements" }
for _, part in ipairs(LIST) do
    PARTS[part.id] = part
end

-- What the examples say.
local SAMPLES = {
    level = {
        label = "LEVEL",
        number = "42",
        gains = "+18 Health  ·  +2 Strength  ·  +1 Stamina",
        talents = "1 new talent point",
    },
    zone = {
        name = "Stranglethorn Vale",
        sub = "Grom'gol Base Camp",
        pvp = "Contested Territory",
        pvpColor = { 1, 0.7, 0 },
    },
    rep = { standing = "Honored", standingColor = { 0.35, 0.8, 0.45 }, faction = "Timbermaw Hold" },
}
local FILL = 0.64

local function place()
    local now = Banners.Get("place")
    return (PARTS[now] or now == "scenes") and now or "level"
end

local function save(key, value)
    page.Save({ { key = key, value = value } })
end

local function styleOf(id)
    if id == EARNED then
        return Achievements.Style() -- DaylightUI has no such banner, so there is always one of ours
    end
    return Styles.Find(Banners.Get(id .. ".style"))
end

-- The words of an example, in the player's font.
local function say(o, kind, fonts)
    local words = {}
    for key, value in pairs(kind == EARNED and Achievements.Sample() or SAMPLES[kind]) do
        words[key] = value
    end
    local font, _, flags = fonts:GetFont()
    words.font, words.flags = font or STANDARD_TEXT_FONT, flags
    Styles.Words(o, words)
    Styles.Fill(o, FILL)
end

-- ---------------------------------------------------------------------------------------------
-- Why something does not show
-- ---------------------------------------------------------------------------------------------

local function turnOn(scope, path)
    return function()
        page.Save({ { scope = scope, path = path, value = true } })
    end
end

local function motionOff()
    return {
        text = "Motion effects is off in DaylightUI, so it stands still.",
        button = "Turn it on",
        fix = turnOn("general", "motion"),
    }
end

-- Ours asks nothing of DaylightUI's Quality of Life.
local function earnedReason()
    if ns.achievementsError then
        return { text = ns.ErrorWords("The game shows its own pop-up") }
    elseif Banners.Get(EARNED .. ".on") ~= true then
        return {
            text = "This banner is off.",
            button = "Turn it on",
            fix = function()
                save("banners." .. EARNED .. ".on", true)
            end,
        }
    elseif not API.MotionOn() then
        return motionOff()
    end
end

local function bannerReason()
    local id = place()
    if id == EARNED then
        return earnedReason()
    end
    local held = Banners.HeldBy(id)
    if ns.bannersError then
        return { text = ns.ErrorWords("DaylightUI shows its own banners") }
    elseif not API.IsModuleEnabled(QOL) then
        return { text = "Quality of Life is off in DaylightUI, so there are no banners." }
    elseif not Banners.Works(id) then
        return { text = "This version of DaylightUI is not one we know, so it keeps its own banner." }
    elseif held then
        return { text = held .. " shows this banner now, not DaylightUI. A style picked here waits until it stops." }
    elseif API.GetSetting(QOL, PARTS[id].key) == false then
        return {
            text = "This banner is switched off in DaylightUI.",
            button = "Turn it on",
            fix = turnOn(QOL, PARTS[id].key),
        }
    elseif Banners.Missing(id) then
        return { text = "The last one kept DaylightUI's own look: a piece of it is not as we know it." }
    elseif styleOf(id) and not API.MotionOn() then
        return motionOff()
    end
end

-- ---------------------------------------------------------------------------------------------
-- The live example
-- ---------------------------------------------------------------------------------------------

local function example(stage)
    local view = CreateFrame("Frame", nil, stage)
    view:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
    view:SetClipsChildren(true)
    local grounds = {}
    for i, color in ipairs(GROUNDS) do
        grounds[i] = view:CreateTexture(nil, "BACKGROUND")
        grounds[i]:SetColorTexture(color[1], color[2], color[3], 1)
    end
    local fonts = API.Text(view, "body", "CENTER")
    fonts:Hide()
    local made, o, t = {}, nil, 0 -- kind and style -> the banner
    local driver = CreateFrame("Frame", nil, stage) -- hidden with the page, and then it runs nothing
    -- Comes, stays, goes, and comes again. The animations are the game's; this only counts.
    local function pass(_, elapsed)
        t = t + math.min(elapsed, 0.1)
        if not o then
            return
        elseif not o.frame:IsShown() then
            if t > PAUSE then
                t = 0
                Draw.Enter(o, true)
            end
        elseif o.leaving then
            t = 0
        elseif t > o.comes + HOLD then
            Draw.Leave(o, true)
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
        local kind = place()
        local style = styleOf(kind)
        local key = style and kind .. "." .. style.id
        if key and not made[key] then
            made[key] = Styles.New(view, kind, style.id)
            made[key].frame:SetPoint("CENTER", view, "CENTER", 0, 0)
        end
        local new = made[key or ""]
        if o and o ~= new then
            Draw.Hide(o)
        end
        local moves = API.MotionOn()
        local fresh = o ~= new
        o = new
        driver:SetScript("OnUpdate", o and moves and pass or nil)
        if not o then
            return TALL, "Pick a style below and it plays here. DaylightUI's own look has no example: press Preview."
        end
        local look = Banners.Look(kind)
        local size = Styles.SIZES[kind]
        -- As large as it is on the screen, unless that is more than there is room for.
        local room = math.min((wide - 12) / size[1], (TALL - 8) / o.tall)
        o.frame:SetScale(math.min(look.size, room))
        Styles.Look(o, look)
        say(o, kind, fonts)
        if fresh or not moves or not o.frame:IsShown() then
            t = 0
            Draw.Enter(o, moves)
        end
        return TALL,
            style.desc
                .. " On snow, on grass and in a cave."
                .. (look.size > room and " Smaller than on the screen." or "")
    end
end

ns.Samples.banners = Kit.Sample({
    title = function()
        local part = PARTS[place()]
        return part and part.label or "Scenes"
    end,
    wide = function(width)
        return math.min(width, EXAMPLE)
    end,
    make = example,
    reason = bannerReason,
    hidden = function()
        return place() == "scenes"
    end,
})

-- ---------------------------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------------------------

local items = {}
local function add(row)
    items[#items + 1] = row
end

-- Hidden unless the page is about that, or when more says so.
local function away(what, more)
    return function()
        return place() ~= what or more ~= nil and more()
    end
end

local function slider(key, label, min, max, step, desc, hidden, unit)
    add(Kit.Slider({
        key = key,
        label = label,
        desc = desc,
        min = min,
        max = max,
        step = step,
        unit = unit,
        hidden = hidden,
    }))
end

local function named(list)
    local names = {}
    for i, one in ipairs(list) do
        names[i] = one.label
    end
    return table.concat(names, " ")
end

local function menu(key, label, search, list, desc, hidden)
    add(Kit.Dropdown({
        key = key,
        label = label,
        desc = desc,
        search = WORDS .. " " .. search .. " " .. named(list),
        list = list,
        hidden = hidden,
    }))
end

add(Kit.ChangedRow(PAGE))
add(page.UndoRow)
add({ type = "text", label = "The postcard on landing has its rows on the Flights page." })
local PLACES = {}
for i, part in ipairs(LIST) do
    PLACES[i] = { id = part.id, label = part.label }
end
PLACES[#PLACES + 1] = { id = "scenes", label = "Scenes: fishing, crafting, campfire" }
-- What the page is about, no setting: so it has no arrow and is no change.
add(Kit.MenuRow({
    label = "Settings for",
    search = WORDS .. " level up new zone reputation achievement challenge exploration " .. named(PLACES),
    desc = "The banner the example and the rows below are about, or the scenes.",
    choices = function()
        return PLACES
    end,
    current = function()
        local now = place()
        for _, one in ipairs(PLACES) do
            if one.id == now then
                return one
            end
        end
    end,
    choose = function(id)
        save("banners.place", id)
    end,
}))

-- Tiles with each style at rest, in the color the player has now.
local function styleRow(kind)
    local tiles = {}
    if kind ~= EARNED then
        tiles[1] = {
            name = "DaylightUI's own",
            id = OWN,
            click = function()
                save("banners." .. kind .. ".style", OWN)
            end,
        }
    end
    for _, style in ipairs(Styles.LIST) do
        tiles[#tiles + 1] = {
            name = style.label,
            id = style.id,
            click = function()
                save("banners." .. kind .. ".style", style.id)
            end,
        }
    end
    local label = "Style: " .. string.lower(PARTS[kind].label)
    local row = {
        label = label,
        title = label,
        search = WORDS .. " look style animation scroll runes ribbon brush plate stars",
        hidden = away(kind),
        width = 168,
        height = 88,
        columns = 4,
        tiles = tiles,
        state = function()
            local now = styleOf(kind)
            for i, tile in ipairs(tiles) do
                if tile.id == (now and now.id or OWN) then
                    return i, true
                end
            end
        end,
        paint = function(item, tile, each)
            local wide, tall = each - 8, 62
            if not item.view then
                item.view = CreateFrame("Frame", nil, item.button)
                item.view:SetPoint("TOP", item.button, "TOP", 0, -3)
                item.view:SetClipsChildren(true)
                item.text = API.Text(item.view, "head", "CENTER")
                item.text:SetPoint("CENTER", item.view, "CENTER", 0, 0)
                if tile.id == OWN then
                    item.text:SetText(SAMPLES[kind].name or SAMPLES[kind].standing or "LEVEL 42")
                else
                    item.text:Hide()
                    item.made = Styles.New(item.view, kind, tile.id)
                    item.made.frame:SetPoint("CENTER", item.view, "CENTER", 0, 0)
                end
            end
            item.view:SetSize(wide, tall)
            if item.made then
                local size = Styles.SIZES[kind]
                item.made.frame:SetScale(math.min(wide / size[1], tall / item.made.tall))
                Styles.Look(item.made, { color = Banners.Get(kind .. ".color"), opacity = 1, speed = 1 })
                say(item.made, kind, item.text)
                Draw.Enter(item.made, false)
            end
        end,
    }
    add(Kit.TileRow(page.Resets(row, "banners." .. kind .. ".style")))
end

local function previewRow(label, hidden, play, desc)
    add({
        type = "button",
        label = label,
        desc = desc or "Plays once at its place on the screen.",
        text = "Preview",
        func = function()
            play()
        end,
        hidden = hidden,
    })
end

add(Kit.Toggle({
    key = "banners." .. EARNED .. ".on",
    label = "Banner for achievements",
    desc = "For each challenge you complete, such as exploring a whole zone where the game has one for it. While a "
        .. "banner shows, the game's own pop-up for the same challenge is hidden. Of several at once, the third "
        .. "banner counts the rest.",
    hidden = away(EARNED),
}))
for _, part in ipairs(LIST) do
    local kind = part.id
    local ours = kind == EARNED
    local function own()
        return styleOf(kind) == nil
    end
    local key = "banners." .. kind .. "."
    styleRow(kind)
    previewRow(
        part.label .. " on the screen",
        away(kind, function()
            if ours then
                return ns.achievementsError ~= nil
            end
            return not Banners.Works(kind)
        end),
        function()
            if ours then
                Achievements.Preview()
            else
                Banners.Preview(kind)
            end
        end,
        ours and "Plays once at its place on the screen, also while the banner is off." or nil
    )
    slider(
        key .. "speed",
        "Speed",
        0.5,
        2,
        0.05,
        ours and "How fast it comes and goes. With all of that it takes 5.6 seconds, as long as the game's pop-up."
            or "How fast it comes and goes. DaylightUI decides how long it stays; a short one hurries, so you can "
                .. "read it.",
        away(kind, own),
        "x"
    )
    slider(
        key .. "size",
        "Size",
        0.6,
        1.6,
        0.05,
        "On top of the size DaylightUI's unlock mode gives it.",
        away(kind, own),
        "x"
    )
    slider(key .. "opacity", "Opacity", 0.3, 1, 0.05, "From faint to solid.", away(kind, own), "%")
    local rows = ns.LookColors.Rows(page.Resets({
        words = WORDS .. " " .. part.label,
        get = function()
            return ns.Get(key .. "color")
        end,
        set = function(word)
            save(key .. "color", word)
        end,
        first = function()
            return {
                {
                    name = "Class color",
                    word = "class",
                    colors = function()
                        return ns.CursorKit.Stops("class")
                    end,
                },
            }
        end,
        hidden = away(kind, own),
        title = "Color",
        of = " for " .. string.lower(part.label),
        calm = true,
    }, key .. "color"))
    for _, row in ipairs(rows) do
        add(row)
    end
end
previewRow(
    "Five at once on the screen",
    away(EARNED, function()
        return ns.achievementsError ~= nil
    end),
    function()
        Achievements.Preview(5)
    end,
    "The first two have a banner each, and the third counts the rest."
)
add({
    type = "text",
    label = "A standing and a zone's PvP line keep DaylightUI's colors, because those say something.",
    hidden = function()
        return place() ~= "zone" and place() ~= "rep" or styleOf(place()) == nil
    end,
})

-- The scenes have no example of ours: they fill the screen, so the preview is the scene itself.
local function scenesOff()
    return ns.scenesError ~= nil or not Scenes.Works() or not API.IsModuleEnabled(QOL)
end
add({
    type = "text",
    label = function()
        if ns.scenesError then
            return ns.ErrorWords("DaylightUI's scenes are as they were")
        elseif not API.IsModuleEnabled(QOL) then
            return "Quality of Life is off in DaylightUI, so there are no scenes."
        end
        return "This version of DaylightUI is not one we know, so its scenes stay as they are."
    end,
    hidden = away("scenes", function()
        return not scenesOff()
    end),
})
local scenes = away("scenes", scenesOff)
menu(
    "scenes.look",
    "Look",
    "photoreal realistic photo art scene daylight own",
    Scenes.LOOKS,
    "The pictures of the scenes.",
    scenes
)
menu(
    "scenes.height",
    "Height",
    "raise above behind bars windows layer",
    Scenes.HEIGHTS,
    "What the scenes lie in front of.",
    scenes
)
add({
    type = "text",
    label = "A raised scene lies over your bars, so they are harder to read: turn the strength down. It takes no "
        .. "clicks, and DaylightUI ends it when a fight begins. Last light, the shade at death, is never raised.",
    hidden = away("scenes", function()
        return scenesOff() or Scenes.Get("height") == "back"
    end),
})
slider("scenes.strength", "Strength", 0.2, 1, 0.05, "From faint to full.", scenes, "%")
for _, extra in ipairs(Scenes.EXTRAS) do
    add(Kit.Toggle({
        key = "scenes.extras." .. extra.id,
        label = extra.label,
        desc = "A moving layer on top of that scene.",
        hidden = scenes,
    }))
end
add({
    type = "text",
    label = "Motion effects is off in DaylightUI, so none of these layers shows.",
    hidden = away("scenes", function()
        return scenesOff() or API.MotionOn()
    end),
})
for _, one in ipairs(Scenes.PLAYS) do
    previewRow(one.label .. " on the screen", scenes, function()
        if InCombatLockdown() then
            ns.Say("The scenes can be previewed after the fight.")
        else
            Scenes.Preview(one.id)
        end
    end)
end

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua).
function ns.ResetBanners()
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
    collect("banners", ns.Default("banners"))
    collect("scenes", ns.Default("scenes"))
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "Banners and Scenes", items = items })
