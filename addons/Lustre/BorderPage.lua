-- The Borders page (ADR-0109), laid out like the Color page: above it, always in sight, a live example and a line when
-- the border does not show in game. Then what it is about, Undo, the styles as tiles, what else the picked style
-- offers, and its color.
-- Core/Plugin.lua declares the page. A new style needs no change here: the tiles come from Borders.STYLES. The
-- pick for all borders is DaylightUI's own setting "Shell style". Windows, frames and nameplates follow it until they
-- get a border of their own (ADR-0118), and small icons, other AddOns, the minimap (ADR-0127), action buttons
-- (ADR-0147) and Day and Night (ADR-0150) follow those: "Settings for" says which one the page is about. The width is
-- the one setting every place has for itself, also while it follows (ADR-0147).
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Tints, Kit, Borders = ns.API, ns.Tints, ns.PageKit, ns.Borders
local PAGE = "Lustre.borders"
local WORDS = "border borders frame window nameplate shell style"
local PARTS = { "color", "gems", "metal", "finish", "glow", "shine" } -- what a border has besides its style
local THIN, FINE, THICK = 3, 6, 8 -- pixels: DaylightUI's least for a band, ours for every detail, its default
local EXAMPLE_WIDTH, EXAMPLE_HEIGHT, PICTURE_WIDTH, PICTURE_HEIGHT = 260, 64, 118, 36
-- The example of a place, when it is smaller:
local SIZES = {
    frame = { 220, 44 },
    plate = { 160, 22 },
    small = { 40, 40 },
    addon = { 200, 52 },
    minimap = { 64, 64 },
    action = { 44, 44 },
    buff = { 36, 36 },
    dayarc = { 120, 60 },
}
local DEFAULT = "Daylight Default" -- the tile for DaylightUI's own border, and what the example calls it
local PLAIN = "DaylightUI's thin border" -- the tile action buttons begin with
local SAME = { all = "Same as all borders", window = "Same as windows", frame = "Same as frames" }
SAME.small = "Same as small icons"
local AS = { all = ", as all borders", window = ", as windows", frame = ", as frames", small = ", as small icons" }

local function off()
    return not Borders.ready
end

local page = ns.LookEdits.New(true, off)

local function general(path)
    return API.GetSetting("general", path)
end

local function set(path, value)
    return { scope = "general", path = path, value = value }
end

-- What the page is about: { id, label } of Borders.Places().
local function place()
    local places, id = Borders.Places(), ns.Get("borderPlace")
    for _, one in ipairs(places) do
        if one.id == id then
            return one
        end
    end
    return places[1]
end

local function follows()
    return Borders.PlaceStyle(place().id) == "same"
end

-- Whose settings its border has: its own, or those of the place it follows.
local function source()
    return follows() and Borders.Follows(place().id) or place().id
end

local function value(name)
    return ns.Get(Borders.SettingKey(source(), name))
end

local function save(name, new)
    page.Save({ { key = Borders.SettingKey(source(), name), value = new } })
end

-- The style of ours that is picked in one place, or nil.
local function styleAt(where)
    local id = Borders.PlaceStyle(where)
    for _, style in ipairs(Borders.STYLES) do
        if style.id == id then
            return style
        end
    end
end

local function picked()
    return styleAt(source())
end

local function stops()
    return Tints.StopsOrAccent(value("color"))
end

-- What a picture of a border shows besides its style and color. where: whose border.
local function details(where)
    local function get(name)
        return ns.Get(Borders.SettingKey(where, name))
    end
    local gems = get("gems")
    return {
        glow = get("glow"),
        face = get("metal"),
        finish = get("finish"),
        gems = gems ~= "border" and Tints.StopsOrAccent(gems) or nil,
    }
end

-- Glass is clear, so its picture stands before something to look through at. The caller ends the canvas (Done).
local SKY, GRASS = { 0.42, 0.55, 0.72 }, { 0.3, 0.44, 0.28 }
local function backdrop(canvas, style, left, top, width, height)
    if style and style.glass then
        Tints.Blend(canvas, { GRASS, SKY }, left, top, width, height, { vertical = true, under = true })
    end
end

-- ---------------------------------------------------------------------------------------------
-- The example and the line under it
-- ---------------------------------------------------------------------------------------------

local SAID = { glow = "glow ", shine = "shine: " }
local function words(style)
    if place().id == "action" and follows() then
        return "Now: " .. PLAIN
    end
    local as = follows() and AS[source()] or ""
    if not style then
        local daylight = Borders.PlaceStyle(source()) == "daylight"
        return "Now: " .. (daylight and DEFAULT or "a border from another addon") .. as
    end
    local out = { style.label }
    if style.color then
        out[2] = Tints.Label(value("color"))
    end
    for _, option in ipairs(style.options or {}) do
        local id = option.get(source())
        for _, choice in ipairs(option.choices(source())) do
            -- (No finish and no light say nothing.)
            if choice.id == id and id ~= "none" and id ~= "off" and not (option.skip and option.skip[place().id]) then
                out[#out + 1] = SAID[option.id] and SAID[option.id] .. choice.label or choice.label
            end
        end
    end
    if style.gems and value("gems") ~= "border" and place().id ~= "buff" then
        out[#out + 1] = "gems " .. Tints.Label(value("gems"))
    end
    return "Now: " .. table.concat(out, ", ") .. as
end

-- DaylightUI's nameplates can have a style of their own there, which then says how thick their border is.
local function plateOwn()
    return place().id == "plate" and API.GetSetting("Nameplates", "frameStyle.global") == false
end

local function shape(name)
    if plateOwn() then
        return API.GetSetting("Nameplates", "frameStyle." .. name)
    end
    return general(name)
end

local function setShape(name, new)
    if plateOwn() then
        return { scope = "Nameplates", path = "frameStyle." .. name, value = new }
    end
    return set(name, new)
end

-- Nameplates, small icons, buffs and action buttons have no shine.
local function shines()
    local id = place().id
    return id ~= "plate" and id ~= "small" and id ~= "action" and id ~= "buff"
end

-- Every place has a border of its own, so the one for all of them shows on nothing.
local function unused()
    if place().id ~= "all" or #Borders.Places() == 1 then
        return false
    end
    for _, one in ipairs(Borders.Places()) do
        if one.id ~= "all" and not one.part and Borders.PlaceStyle(one.id) == "same" then
            return false
        end
    end
    return true
end

-- The bars whose icons have no border at all in DaylightUI: "buff", "debuff", "buff and debuff" or nil, and what
-- gives them one again. Those on the unit frames have settings of their own.
local function bare()
    local names, steps = {}, {}
    for _, one in ipairs({ { "buff", "settings.borderPx" }, { "debuff", "settings.debuff.borderPx" } }) do
        if API.GetSetting("Buffs", one[2]) == 0 then
            names[#names + 1] = one[1]
            steps[#steps + 1] = { scope = "Buffs", path = one[2], value = 2 }
        end
    end
    return names[1] and table.concat(names, " and "), steps
end

-- How many pixels wide DaylightUI lays the border of a nameplate (Plate.BORDER and the layout in its Plate.lua, in our
-- words), with a Border width of ours on top. nil without its settings. The target's extra size is left out.
local function platePx(percent)
    local function get(path)
        local saved = API.GetSetting("Nameplates", path)
        return type(saved) == "number" and saved or nil
    end
    local Pixel = ns.DUI.Pixel
    local w, h, base = get("width"), get("height"), shape("borderPx")
    if not (w and h and type(base) == "number" and Pixel and Pixel.Px) then
        return nil
    end
    if not plateOwn() then
        base = math.max(3, math.floor(base * 0.5 + 0.5))
    end
    base = math.min(base, math.max(1, math.floor((h - 2) / 2))) -- (by the setting itself, not in pixels)
    local scale = (get("scale") or 1) / Pixel.Px(UIParent, 1)
    w, h = w * scale, h * scale
    local px = math.min(base, math.max(0, math.floor((h - 1) / 2)))
    return percent == 100 and px or ns.BorderWidth.Px(px, w, h, percent)
end

-- A nameplate's border under 3 pixels has no band to shade: DaylightUI's own shows, and the player sees no reason.
local function thinPlate()
    local now = platePx(Borders.WidthOf("plate"))
    if not now or now >= THIN then
        return nil
    elseif platePx(100) >= THIN then
        -- The width for all borders counts too: this one makes up for it, as far as it goes.
        local all = Borders.WidthOf("all")
        local wide = math.min(2, math.ceil(2000 / all) / 20)
        if platePx(math.floor(all * wide + 0.5)) < THIN then
            return {
                text = "Border width under All borders is so low that nameplates show DaylightUI's own border. "
                    .. "Raise it there.",
            }
        end
        return {
            text = "At this Border width the border is under 3 pixels, so nameplates show DaylightUI's own.",
            button = "Make it wider",
            fix = function()
                page.Save({ { key = Borders.SettingKey("plate", "width"), value = wide } })
            end,
        }
    end
    return {
        text = "Your nameplates are so low that their border is under 3 pixels. They show DaylightUI's own. Raise "
            .. "Health bar height in DaylightUI to see this one.",
    }
end

local function lasting()
    local style = picked()
    if unused() then
        return { text = "Windows, frames and nameplates each have a border of their own, so this one does not show." }
    elseif style and place().id == "buff" then
        local bars, steps = bare()
        return bars
                and {
                    text = "Border thickness is 0 for your " .. bars .. " bar in DaylightUI, so nothing shows there.",
                    button = "Make it 2 pixels",
                    fix = function()
                        page.Save(steps)
                    end,
                }
            or nil
    elseif not style or place().id == "action" then
        return nil -- (action buttons take nothing but the style from the settings asked for below)
    end
    local px = shape("borderPx")
    -- Nameplates that follow the general thickness never take less than 3 pixels from it.
    local thin = type(px) == "number" and px < THIN and (place().id ~= "plate" or plateOwn())
    local low = place().id == "plate" and not thin and thinPlate() or nil
    if shape("heavyBorder") == false then
        return {
            text = "Heavy border is off in DaylightUI, so this border does not show.",
            button = "Turn it on",
            fix = function()
                page.Save({ setShape("heavyBorder", true), thin and setShape("borderPx", THICK) or nil })
            end,
        }
    elseif thin then
        return {
            text = "Your borders are too thin to show this one.",
            button = "Make them thicker",
            fix = function()
                page.Save({ setShape("borderPx", THICK) })
            end,
        }
    elseif low then
        return low
    elseif Borders.LightIsOff(source()) then
        return {
            text = "You turned Border glow off in DaylightUI, so this border has no light.",
            button = "Light it again",
            fix = function()
                page.Save({ { key = "borderGlowKept", value = "" } })
            end,
        }
    elseif value("shine") ~= "off" and shines() and general("motion") == false then
        return {
            text = "Motion effects is off in DaylightUI, so the shine does not run.",
            button = "Turn it on",
            fix = function()
                page.Save({ set("motion", true) })
            end,
        }
    elseif style.glass then
        return nil -- it takes its color from us alone
    end
    local own = shape("borderColor")
    if own ~= nil and own ~= "shell" then
        return {
            text = "DaylightUI's Border color is set, and goes before this one.",
            button = "Use this one",
            fix = function()
                page.Save({ setShape("borderColor", "shell") })
            end,
        }
    elseif shape("gradientBorder") == true and #Tints.Accent() > 1 and not Borders.GradientsOff() then
        return {
            text = "Gradient window borders is on in DaylightUI, and covers this border.",
            button = "Turn it off",
            fix = function()
                page.Save({ setShape("gradientBorder", false) })
            end,
        }
    end
end

local function reason()
    local why = lasting()
    if page.Waiting() then
        return why or { text = "Saved. DaylightUI shows it when the fight ends." }
    end
    return why
end

-- How the ends of a nameplate lean, as Borders.Picture takes it. nil for another place.
local function ends()
    if place().id ~= "plate" then
        return nil
    end
    local left, right = Tints.PlateLean()
    return { left = left, right = right }
end

-- How wide the border of the example is: as in game on a box of its size, with the player's width.
local function samplePx(size)
    local id = place().id
    if id == "buff" then -- as wide as DaylightUI's own setting, but never too thin for the picture
        local px = API.GetSetting("Buffs", "settings.borderPx")
        return math.max(THIN, type(px) == "number" and px or 0)
    end
    local base = id == "action" and 16 or shape("borderPx")
    if plateOwn() or id == "plate" or type(base) ~= "number" then
        base = type(base) == "number" and plateOwn() and base or 4 -- a nameplate's is DaylightUI's own rule
    end
    return ns.BorderWidth.Px(base, size[1], size[2], Borders.WidthOf(id), THIN)
end

ns.Samples.borders = Kit.Sample({
    title = function()
        return place().label
    end,
    wide = function()
        return EXAMPLE_WIDTH + 12 -- room for the light round it
    end,
    hidden = off,
    reason = reason,
    make = function(stage, canvas)
        local pictures = {} -- by place: one the size of a window, a frame and a nameplate
        return function()
            local id = place().id
            local size = SIZES[id] or { EXAMPLE_WIDTH, EXAMPLE_HEIGHT }
            for _, one in pairs(pictures) do
                one:Hide()
            end
            local picture = pictures[id] or Borders.Picture(stage, size[1], size[2])
            pictures[id] = picture
            picture:ClearAllPoints()
            picture:SetPoint("TOPLEFT", stage, "TOPLEFT", 6, -(8 + (EXAMPLE_HEIGHT - size[2]) / 2))
            picture:Show()
            local style = picked()
            backdrop(canvas, style, 0, 0, EXAMPLE_WIDTH + 12, EXAMPLE_HEIGHT + 16)
            -- Only here and on the tiles that pick it does the shine run: a page full of it would be too much.
            local options = details(source())
            options.shine = shines() and value("shine") or nil
            options.px, options.ends = samplePx(size), ends()
            local plain = place().id == "action" and follows() -- its tile's border, not that of what it follows
            picture.Set(not plain and style or nil, stops(), options)
            return EXAMPLE_HEIGHT + 16, words(style)
        end
    end,
})

-- ---------------------------------------------------------------------------------------------
-- Tiles
-- ---------------------------------------------------------------------------------------------

-- Draws a border on a tile. more: what differs from the settings now, as Borders.Picture takes it. where: whose
-- settings, when they are not the page's.
local function paint(item, style, each, more, where)
    item.picture = item.picture or Borders.Picture(item.button, PICTURE_WIDTH, PICTURE_HEIGHT)
    item.picture:ClearAllPoints()
    item.picture:SetPoint("TOP", item.button, "TOP", 0, -9)
    backdrop(item.canvas, style, 6, 5, each - 12, PICTURE_HEIGHT + 8)
    item.canvas.Done()
    local options = details(where or source())
    options.ends = ends()
    for name, one in pairs(more or {}) do
        options[name] = one
    end
    local colors = where and Tints.StopsOrAccent(ns.Get(Borders.SettingKey(where, "color"))) or stops()
    item.picture.Set(style, colors, options)
end

local SIZE = { width = 140, height = 70 }

-- Picks a style for what the page is about. A place that gets a border of its own starts with the colors and the rest
-- it shows at that moment, unless it has some from the last time.
local function pick(id)
    local where = place().id
    if where == "all" then
        return page.Save({ set("shellStyle", Borders.Key(id)) })
    end
    local steps, from = { { key = Borders.SettingKey(where, "style"), value = id } }, Borders.Follows(where)
    if styleAt(where) == nil and id ~= "same" and id ~= "daylight" then
        local fresh = true
        for _, name in ipairs(PARTS) do
            local key = Borders.SettingKey(where, name)
            fresh = fresh and ns.Get(key) == ns.Default(key)
        end
        for _, name in ipairs(fresh and PARTS or {}) do
            steps[#steps + 1] =
                { key = Borders.SettingKey(where, name), value = ns.Get(Borders.SettingKey(from, name)) }
        end
    end
    page.Save(steps)
end

local found = { WORDS, DEFAULT .. " daylightui none own off same" }
local function tileOf(id, name, style)
    return {
        name = name,
        id = id,
        style = style,
        click = function()
            pick(id)
        end,
    }
end
local forAll = { tileOf("daylight", DEFAULT) }
for _, style in ipairs(Borders.STYLES) do
    forAll[#forAll + 1] = tileOf(style.id, style.label, style)
    found[#found + 1] = style.label .. " " .. style.desc
end
local forOne = { tileOf("same", SAME.all) }
for i, tile in ipairs(forAll) do
    forOne[i + 1] = tile
end
local function tilesNow()
    local id = place().id
    if id == "all" then
        return forAll
    end
    forOne[1].name = id == "action" and PLAIN or SAME[id == "buff" and "small" or Borders.Follows(id)]
    return forOne
end

-- One line on what falls under a place, while the page is about it.
local function about(id, text)
    return {
        type = "text",
        label = text,
        hidden = function()
            return off() or #Borders.Places() == 1 or place().id ~= id
        end,
    }
end

-- The style's reset arrow. Another addon's border for all borders is not ours to put back, as with "Reset page".
local function styleChanged()
    local where = place().id
    if where == "all" then
        return styleAt("all") ~= nil
    end
    local key = Borders.SettingKey(where, "style")
    return ns.Get(key) ~= ns.Default(key)
end
local function resetStyle()
    local where = place().id
    pick(where == "all" and "daylight" or ns.Default(Borders.SettingKey(where, "style")))
end

local items = {
    Kit.ChangedRow(PAGE),
    Kit.MenuRow({
        label = "Settings for",
        search = table.concat(found, " ")
            .. " glow shine metal gemstone gem finish thickness color gradient invert borders and portraits separate"
            .. " small icons buffs debuffs auras other addons minimap action buttons day and night",
        hidden = off,
        choices = Borders.Places,
        current = place,
        choose = function(id)
            ns.Set("borderPlace", id)
            Kit.Refresh()
        end,
        nothing = "",
    }),
    page.UndoRow,
    about("all", "Windows, frames and nameplates follow this, unless they have a border of their own."),
    about(
        "window",
        "Windows: bags, character and DaylightUI's other windows and boxes, what is in them, and its options."
    ),
    about(
        "frame",
        "Frames: unit frames, bars, chat, meters, the quest tracker, the minimap, tooltips and menus. All but windows "
            .. "and nameplates."
    ),
    about(
        "plate",
        "Nameplates: the bars over the heads of players and creatures. The border follows the ends you set in "
            .. "DaylightUI, on its page Nameplates. DaylightUI keeps friendly nameplates straight."
    ),
    about(
        "small",
        "Small icons: square icons and buttons up to 56 wide, in windows, on bars and in other addons. The smaller the "
            .. "icon, the thinner its border. Until you pick "
            .. "a style, they look like the window or frame they are in."
    ),
    about(
        "buff",
        "Buffs and debuffs: the icons of the buff and debuff bars, and those on unit, party and raid frames. Until "
            .. "you pick a style, they look like small icons. On the buff bar, your color replaces the colors "
            .. "DaylightUI gives to kinds of buffs. A debuff keeps the color that says what removes it, and your "
            .. "border goes around that. Gems, finishes and lights do not show here. For the bars, DaylightUI has the "
            .. "slider Border thickness on its pages Buffs and Debuffs."
    ),
    about(
        "addon",
        "Other addons: what other addons draw in DaylightUI's look, such as RestedXP and Mage's Table. Until you pick "
            .. "a style, they look like your windows and frames."
    ),
    about(
        "action",
        "Action buttons: the buttons of DaylightUI's action bars, in every shape. Until you pick a style, they keep "
            .. "DaylightUI's thin border. The gems of Jeweled and the finishes need more room than a round or cut "
            .. "button has, so they do not show there."
    ),
    about(
        "dayarc",
        "Day and Night: the border follows the arch, the low arc and both edges of the ring. Until you pick a style, "
            .. "it looks like frames."
    ),
    about(
        "minimap",
        "Minimap: the box around the minimap, with all that is in it. Until you pick a style, it looks like your "
            .. "frames."
    ),
    Kit.TileRow({
        label = "Style",
        title = "Style",
        search = table.concat(found, " "),
        hidden = off,
        width = SIZE.width,
        height = SIZE.height,
        tiles = tilesNow,
        changed = styleChanged,
        reset = resetStyle,
        state = function()
            local id = Borders.PlaceStyle(place().id)
            for i, tile in ipairs(tilesNow()) do
                if tile.id == id then
                    return i, true
                end
            end
            return nil, true
        end,
        paint = function(item, tile, each)
            if tile.id == "same" and place().id == "action" then
                return paint(item, nil, each)
            elseif tile.id == "same" then
                local from = Borders.Follows(place().id)
                return paint(item, styleAt(from), each, nil, from)
            end
            paint(item, tile.style, each)
        end,
    }),
}

-- What else a style offers, each as tiles with the border as it would look. Only the picked style's are shown. Styles
-- that share an option share its row.
local function inMetal(id)
    return { face = ns.Metal.InMetal(value("metal"), id) }
end
local PREVIEW = {
    glow = function(id)
        return { glow = id }
    end,
    metal = inMetal,
    gemstone = inMetal,
    finish = function(id)
        return { face = id }
    end,
    surface = function(id)
        return { finish = id }
    end,
    shine = function(id)
        return { shine = id }
    end,
}
local options, users, rank = {}, {}, {} -- users[option] = { style = true }
for _, style in ipairs(Borders.STYLES) do
    for _, option in ipairs(style.options or {}) do
        if not users[option] then
            options[#options + 1], users[option] = option, {}
            rank[option] = #options
        end
        users[option][style] = true
    end
end
table.sort(options, function(a, b) -- the shine, which all of them have, comes last
    local first, second = a.id == "shine", b.id == "shine"
    if first ~= second then
        return second
    end
    return rank[a] < rank[b]
end)
for _, option in ipairs(options) do
    local names = {}
    for _, style in ipairs(Borders.STYLES) do
        names[#names + 1] = users[option][style] and style.label or nil
    end
    local function tiles()
        local out = {}
        for i, choice in ipairs(option.choices(source())) do
            out[i] = {
                name = choice.label,
                id = choice.id,
                click = function()
                    page.Around(Borders.SettingKey(source(), option.name), function()
                        option.set(choice.id, source())
                    end)
                end,
            }
        end
        return out
    end
    local row = {
        label = option.label,
        title = option.label,
        search = WORDS .. " " .. table.concat(names, " ") .. " " .. option.label,
        hidden = function()
            local style = picked()
            local skipped = option.skip and option.skip[place().id]
            return off() or follows() or skipped or not (style and users[option][style])
        end,
        width = SIZE.width,
        height = SIZE.height,
        tiles = tiles,
        state = function()
            local id = option.get(source())
            for i, choice in ipairs(option.choices(source())) do
                if choice.id == id then
                    return i, true
                end
            end
            return nil, true
        end,
        paint = function(item, tile, each)
            paint(item, picked(), each, PREVIEW[option.id] and PREVIEW[option.id](tile.id))
        end,
    }
    -- The metals, the gemstones and a metal's finish are one setting, so one arrow puts it back: the first row's.
    if option.name ~= "metal" or option.id == "metal" then
        page.Resets(row, function()
            return Borders.SettingKey(source(), option.name)
        end)
    end
    items[#items + 1] = Kit.TileRow(row)
end

-- One slider for each place: DaylightUI ties a slider to its setting.
for i = 0, #ns.BorderLooks.PLACES do
    local id = ns.BorderLooks.PLACES[i] or "all"
    items[#items + 1] = {
        type = "slider",
        key = Borders.SettingKey(id, "width"),
        label = "Border width",
        desc = (
            id == "plate" and "100% is the width DaylightUI gives nameplates."
            or "100% goes by size: the smaller the box, the thinner its border. Never under one pixel."
        ) .. (id == "all" and " Each place in the list above has its own on top of this." or ""),
        default = 1,
        min = 0.25,
        max = 2,
        step = 0.05,
        unit = "%",
        hidden = function()
            return off() or place().id ~= id or picked() == nil or id == "action" and follows()
        end,
    }
end

items[#items + 1] = {
    type = "button",
    label = "Border thickness",
    text = "Make it " .. THICK .. " pixels",
    desc = "Your borders are thin. From " .. FINE .. " pixels on, this one shows all its detail.",
    func = function()
        page.Save({ setShape("borderPx", THICK) })
    end,
    hidden = function()
        local px = shape("borderPx")
        local id = place().id
        local other = id == "action" or id == "buff" -- (they have a thickness of their own)
        return off() or picked() == nil or other or type(px) ~= "number" or px < THIN or px >= FINE
    end,
}

local function keyOf(name)
    return function()
        return Borders.SettingKey(source(), name)
    end
end

local function add(rows)
    for _, row in ipairs(rows) do
        items[#items + 1] = row
    end
end

add(ns.LookColors.Rows(page.Resets({
    words = WORDS,
    get = function()
        return value("color")
    end,
    set = function(word)
        save("color", word)
    end,
    hidden = function()
        local style = picked()
        return off() or follows() or not (style and style.color)
    end,
}, keyOf("color"))))

add(ns.LookColors.Rows(page.Resets({
    words = WORDS .. " gem gems jewel jeweled diamond",
    title = "Gem color",
    of = " for the gems",
    calm = true, -- aggro turns them red with the border, whatever their color
    first = function()
        return {
            {
                name = "Same as the border",
                word = "border",
                colors = stops,
            },
        }
    end,
    get = function()
        return value("gems")
    end,
    set = function(word)
        save("gems", word)
    end,
    hidden = function()
        local style = picked()
        return off() or follows() or place().id == "buff" or not (style and style.gems)
    end,
}, keyOf("gems"))))

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua). A border of another addon stays: it is not ours. So does
--- what the page is about.
function ns.ResetBorders()
    local keys = { "borderGlowKept" }
    local places = { "all", "window", "frame", "plate", "small", "addon", "minimap", "action", "dayarc", "buff" }
    for _, where in ipairs(places) do
        keys[#keys + 1] = Borders.SettingKey(where, "width")
        if where ~= "all" then
            keys[#keys + 1] = Borders.SettingKey(where, "style")
        end
        for _, name in ipairs(PARTS) do
            keys[#keys + 1] = Borders.SettingKey(where, name)
        end
    end
    page.Reset(keys, { styleAt("all") and set("shellStyle", Borders.Key("daylight")) or nil })
end

Kit.AddCard(PAGE, { label = "Borders", items = items })
