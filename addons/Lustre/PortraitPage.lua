-- The Portraits page (ADR-0109), laid out like the Color page: above it, always in sight, a live example and a line
-- when it does not show in game. Then the part of the portrait picked under "Settings for", "Stack looks", Undo, the
-- choices as tiles, what else the pick offers, and its color. For the player's own portrait the example shows all of
-- it: PortraitLooks.lua says which of ring, image and circle has its turn (ADR-0119). Core/Plugin.lua declares the
-- page. New rings, images and circles need no change here: the tiles come from the STYLES lists of PortraitRings.lua,
-- Ornaments.lua and Circles.lua. Those of a pack (Packs.lua) come once it is loaded, and until then the card "More
-- circles" says how to get it. "3D portrait" is about PortraitPop.lua, which goes with any of the looks.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Tints, Kit = ns.API, ns.Tints, ns.PageKit
local Rings, Ornaments, Circles, Looks = ns.PortraitRings, ns.Ornaments, ns.Circles, ns.PortraitLooks
local Pop = ns.PortraitPop
local PAGE = "Lustre.portraits"
local WORDS = "portrait portraits"
local EXAMPLE, RING, IMAGE, CIRCLE = 96, 60, 68, 104 -- the pictures' sizes
local ROUND = 120 -- the example's size with a circle in it: the portrait in its middle would be tiny otherwise

--- True while any part of the page works (Core/Plugin.lua asks).
function ns.PortraitPageReady()
    return Rings.ready or Ornaments.ready or Circles.ready or Pop.ready
end
local function gone()
    return not ns.PortraitPageReady()
end

local page = ns.LookEdits.New(true, gone)

local function units(path)
    return API.GetSetting("UnitFrames", path)
end

local function set(path, value)
    return { scope = "UnitFrames", path = path, value = value }
end

-- ---------------------------------------------------------------------------------------------
-- The six places
-- ---------------------------------------------------------------------------------------------

-- kind: "ring", "image", "circle" or "pop". rank: for an image, the start of its settings' names. look: for the three
-- that take turns on the player's own portrait, what the lines call it, and the words of the button that gives it its
-- turn.
local PLACES = {
    { id = "ring", kind = "ring", label = "Ring", look = "your ring", use = "Use the ring" },
    { id = "elite", kind = "image", rank = "elite", label = "Elites and bosses", unit = "target" },
    { id = "rare", kind = "image", rank = "rare", label = "Rares", unit = "target" },
    {
        id = "own",
        kind = "image",
        rank = "own",
        label = "Your own portrait",
        unit = "player",
        look = "your own image",
        use = "Use the image",
    },
    {
        id = "circle",
        kind = "circle",
        label = "Animated circle",
        look = "your animated circle",
        use = "Use the circle",
    },
    { id = "pop", kind = "pop", label = "3D portrait" },
}
local BY_LOOK = {}
for _, one in ipairs(PLACES) do
    BY_LOOK[one.id] = one.look and one or nil
end
local PART = { ring = Rings, image = Ornaments, circle = Circles, pop = Pop }
-- Where ns.Guard keeps an error of each part, and what the player sees then.
local ERROR = { ring = "ringsError", image = "ornamentsError", circle = "circlesError", pop = "popError" }
local INSTEAD = {
    ring = "DaylightUI draws its own ring",
    image = "DaylightUI draws its own dragon",
    circle = "no circles are drawn",
    pop = "3D portraits stay inside their frame",
}

local function place()
    local id = ns.Get("portraitPlace")
    for _, one in ipairs(PLACES) do
        if one.id == id then
            return one
        end
    end
    return PLACES[1]
end

-- For a row's hidden: true unless the page is about this kind, its part works, and test() agrees.
local function unless(kind, test)
    return function()
        local now = place()
        return now.kind ~= kind or not PART[kind].ready or test ~= nil and not test(now)
    end
end

local function byId(styles, id)
    for _, style in ipairs(styles) do
        if style.id == id then
            return style
        end
    end
end

local function art(now)
    return byId(Ornaments.STYLES, ns.Get(now.rank .. "Art"))
end

local function ring()
    return byId(Rings.STYLES, ns.Get("ring"))
end

-- The design on the player's portrait, and the player's class.
local function circle()
    local class = Circles.OwnClass()
    return class and Circles.OwnStyle(class), class
end

-- What the pack of circles is like now, for the lines about it.
local PACK = ns.Packs.About("circles")
local PACK_IS = {
    missing = PACK.out and "which is not installed" or "which is not out yet",
    off = "which is switched off",
    newer = "which needs a newer Lustre",
    older = "which is too old for this Lustre",
    error = "which could not be loaded",
}

-- The line for a circle that should show but is not there.
local function missingReason()
    local style, class = circle()
    if not class then
        return nil
    end
    local id, talents = Circles.Missing(class)
    local stands = ns.Packs.State("circles")
    local state = PACK_IS[stands]
    if not (id and style and (state or stands == "loaded")) then
        return nil
    end
    local known = ns.Packs.Known("circles", id) -- nil for one that came with a later version of the pack
    local name = known and known.label
    local start = "Your circle" .. (name and " " .. name or "")
    if talents then
        start = "The circle of your talents, " .. name .. ","
    end
    local ending = talents and " shows instead." or " shows until then."
    local where = state and " is in " .. PACK.title .. ", " .. state or " is not in your version of " .. PACK.title
    return { text = start .. where .. ". " .. style.label .. ending }
end

local function circleKey(name) -- "design" or "gradient"
    return "circles." .. Circles.ClassName(Circles.OwnClass()) .. "." .. name
end

-- A click on a tile of one of the three looks: it is the one picked last now. Not with None on a look that rests: that
-- only clears its pick, and the look that shows stays.
local function pickLook(id, tile, steps)
    if tile.style or Looks.Turn() == id then
        steps[#steps + 1] = { key = "portraitLast", value = id }
    end
    page.Save(steps)
end

-- ---------------------------------------------------------------------------------------------
-- The line that says why nothing shows
-- ---------------------------------------------------------------------------------------------

local function fixed(text, button, ...)
    local steps = { ... }
    return {
        text = text,
        button = button,
        fix = function()
            page.Save(steps)
        end,
    }
end

-- An addon that paints the same thing; ours stays away then.
local TAKEN = { text = "Another addon already paints this, so ours stays away." }

local function noPortrait(unit)
    if units(unit .. ".portrait") == "none" then
        return fixed(
            unit == "player" and "Your portrait is off in DaylightUI." or "The target's portrait is off in DaylightUI.",
            "Turn it on",
            set(unit .. ".portrait", "class")
        )
    end
end

local function ringReason()
    if not ring() then
        return nil
    elseif Rings.Taken() then
        return TAKEN
    end
    local why = noPortrait("player")
    if why then
        return why
    elseif units("player.portraitLook") == "bare" then
        return fixed(
            "Your portrait has no ring in DaylightUI.",
            "Give it one",
            set("player.portraitLook", "socket"),
            units("player.portraitRingWidth") == "none" and set("player.portraitRingWidth", "normal") or nil
        )
    end
    local width = units("player.portraitRingWidth")
    if width == "none" then
        return fixed("Your ring is turned off in DaylightUI.", "Turn it on", set("player.portraitRingWidth", "normal"))
    elseif width == "hairline" then
        return fixed(
            "Your ring is one pixel thin, so it only takes the color.",
            "Make it thicker",
            set("player.portraitRingWidth", "normal")
        )
    elseif units("player.portraitShape") == "square" and (units("player.portraitBox") or "square") ~= "square" then
        return fixed(
            "Your portrait is wide or tall, so its ring only takes the color.",
            "Make it square",
            set("player.portraitBox", "square")
        )
    end
end

local function imageReason(now)
    local style, colored = art(now), Tints.Stops(ns.Get(now.rank .. "Color")) ~= nil
    if not (style or colored) then
        return nil
    elseif Ornaments.Taken() then
        return TAKEN
    end
    local why = noPortrait(now.unit)
    if why then
        return why
    elseif now.rank == "own" then
        if not style and units("player.portraitDragon") ~= true then
            return fixed(
                "Your portrait has no dragon to color.",
                "Turn on the dragon",
                set("player.portraitDragon", true)
            )
        end
    elseif units("target.showClassification") == false then
        return fixed(
            "DaylightUI does not mark elites and rares now.",
            "Turn it on",
            set("target.showClassification", true),
            set("target.eliteDragon", true)
        )
    elseif units("target.eliteDragon") == false then
        return fixed("Elite dragon is off in DaylightUI.", "Turn it on", set("target.eliteDragon", true))
    else
        return { text = "You see it while you target " .. (now.rank == "rare" and "a rare." or "an elite or a boss.") }
    end
end

local function circleReason()
    if not Circles.IsOn() then
        return nil
    end
    local why = circle() and (noPortrait("player") or missingReason())
    if why then
        return why
    elseif API.GetSetting("general", "motion") == false then
        return fixed(
            "Motion effects is off in DaylightUI, so the circle stands still.",
            "Turn it on",
            { scope = "general", path = "motion", value = true }
        )
    end
end

-- The frames a 3D portrait can step out of, and the one of DaylightUI's settings that stands for each.
local POP = {
    { id = "player", label = "Your portrait", path = "player" },
    { id = "target", label = "Target", path = "target" },
    { id = "focus", label = "Focus", path = "focus" },
    { id = "others", label = "Other frames", path = "party" },
}

local function popOn(one)
    return ns.Get("portraitPopOn." .. one.id) == true
end

-- What keeps the portrait of a frame inside: "card" (a frame style with its picture behind the name), "flat" (not a 3D
-- one), "bare" (no frame round it), or nil.
local function popStop(one)
    local styles = ns.Internal("UnitFrames", "STYLES")
    local style = styles and styles[units(one.path .. ".style")]
    if type(style) == "table" and style.backdrop then
        return "card"
    elseif units(one.path .. ".portrait") ~= "3d" then
        return "flat"
    elseif units(one.path .. ".portraitLook") == "bare" then
        return "bare"
    end
end

-- Only when it shows nowhere: one 3D portrait is enough.
local function popReason()
    if Pop.Size().times == 1 then
        return nil
    end
    local first
    for _, one in ipairs(POP) do
        if popOn(one) then
            if not popStop(one) then
                return nil
            end
            first = first or one
        end
    end
    if not first then
        return { text = "No frame is switched on below, so nothing steps out." }
    elseif first.id == "others" then
        return { text = "Your party's portraits are not 3D in DaylightUI. It may show on other frames with a 3D one." }
    end
    local name = first.id == "player" and "Your portrait" or "The portrait of your " .. first.id
    if popStop(first) == "card" then
        return { text = "This frame's style in DaylightUI has no portrait to step out of." }
    elseif popStop(first) == "bare" then
        return fixed(
            name .. " has no frame round it in DaylightUI, so there is nothing to step out of.",
            "Give it one",
            set(first.path .. ".portraitLook", "socket")
        )
    end
    return fixed(
        name .. " is not 3D in DaylightUI, and only 3D portraits can step out.",
        "Make it 3D",
        set(first.path .. ".portrait", "3d")
    )
end

local function capital(text)
    return string.upper(string.sub(text, 1, 1)) .. string.sub(text, 2)
end

-- Why the look on the page rests, with a button that gives it its turn.
local function resting(now)
    if not now.look or Looks.Stacked() then
        return nil
    end
    local turn = Looks.Turn()
    local other = BY_LOOK[turn]
    if not other or other == now then
        return nil
    elseif Looks.Picked(now.id) then
        local why = " shows, because one look shows at a time and you picked it last."
        if not Looks.Picked(turn) then
            why = " has its turn, because you picked None there last."
        elseif not Looks.Last() then
            why = " shows, because only one look shows at a time."
        end
        return fixed(
            capital(now.look) .. " rests: " .. other.look .. why,
            now.use,
            { key = "portraitLast", value = now.id }
        )
    elseif now.id == "circle" and Circles.ForOthers() and not Looks.OthersShow() then
        return fixed(
            "The circles of other players rest, because your ring is on their portraits.",
            "Stack them",
            { key = "stackLooks", value = true }
        )
    end
end

-- What rests while the look on the page shows. While they are stacked, the way back from "Stack them".
local function others(now)
    if now.look and Looks.Stacked() then
        return fixed(
            "Stack looks is on, so your looks show together.",
            "Show one at a time",
            { key = "stackLooks", value = false }
        )
    elseif not now.look or Looks.Turn() ~= now.id then
        return nil
    end
    local names = {}
    for _, one in ipairs(PLACES) do
        if one.look and one ~= now and Looks.Picked(one.id) then
            names[#names + 1] = one.look
        end
    end
    if #names > 0 then
        return fixed(
            capital(table.concat(names, " and "))
                .. (#names > 1 and " rest" or " rests")
                .. ", because only one look shows at a time.",
            "Stack them",
            { key = "stackLooks", value = true }
        )
    end
end

local function reason()
    local now = place()
    if ns[ERROR[now.kind]] then
        return { text = ns.ErrorWords(INSTEAD[now.kind]) }
    elseif not PART[now.kind].ready then
        return { text = "This does not work with this version of DaylightUI, so it keeps its own look." }
    elseif API.IsModuleEnabled and API.IsModuleEnabled("UnitFrames") == false then
        return { text = "DaylightUI's unit frames are off, so there is no portrait to change." }
    end
    local why = resting(now)
    if why then
        return why
    elseif now.kind == "ring" then
        why = ringReason()
    elseif now.kind == "image" then
        why = imageReason(now)
    elseif now.kind == "pop" then
        why = popReason()
    else
        why = circleReason()
    end
    if page.Waiting() and not (why and why.button) then
        return { text = "Saved. What DaylightUI could not draw yet shows when the fight ends." }
    end
    return why or others(now)
end

-- ---------------------------------------------------------------------------------------------
-- The live example
-- ---------------------------------------------------------------------------------------------

-- Whether a look is picked, works and has its turn on the player's own portrait.
local function showing(id)
    return PART[BY_LOOK[id].kind].ready and Looks.Picked(id) and Looks.Shows(id)
end

-- "Gold, Polished"
local function faceWords(key)
    key = ns.Metal.Known(key)
    for _, finish in ipairs(ns.Metal.Finishes(key)) do
        if finish.id == key then
            return ns.Metal.MetalOf(key) .. ", " .. finish.label
        end
    end
end

local function nowWords(now)
    if now.kind == "ring" then
        local style = ring()
        if not style then
            return "DaylightUI's own ring"
        elseif style.color then
            return style.label .. ", " .. Tints.Label(ns.Get("ringColor"))
        end
        return style.label .. ", " .. faceWords(ns.Get("ringMetal"))
    elseif now.kind == "image" then
        local style = art(now)
        local name = style and style.label or "DaylightUI's own dragon"
        local look = style and Ornaments.LookOf(now.rank)
        if look == "realistic" then
            return name .. ", realistic"
        elseif look == "metal" then
            return name .. ", " .. faceWords(Ornaments.FaceOf(now.rank))
        end
        return name .. ", " .. Tints.Label(ns.Get(now.rank .. "Color"))
    end
    if now.kind == "pop" then
        local size = Pop.Size()
        return size.times == 1 and "inside the frame" or "steps out of the frame, " .. size.label
    end
    local style, class = circle()
    return style and style.label .. ", " .. Circles.Gradient(Circles.OwnWord(class), style).name or "no circle"
end

-- The same for the player's own portrait: every look on it. With none, what the one on the page is then.
local function ownWords(now)
    local words = {}
    for _, one in ipairs(PLACES) do
        if one.look and showing(one.id) then
            words[#words + 1] = nowWords(one)
        end
    end
    if #words > 0 then
        return table.concat(words, ". ")
    elseif Looks.Picked(now.id) then
        return "none of these looks"
    end
    return nowWords(now)
end

-- The pictures, each made when it is first needed. The hidden ones rest: nothing turns in them. All are round one
-- middle, as on a portrait: the circle at the back, the face, the image, the ring.
local function example(stage)
    local pictures = {}
    local box = CreateFrame("Frame", nil, stage)
    box:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
    local head = box:CreateTexture(nil, "BACKGROUND")
    head:SetPoint("CENTER", box, "CENTER", 0, 0)
    local ORDER = { circle = 1, pop = 1, image = 3, ring = 4 } -- the circle's own face is one above it
    local function picture(kind)
        local one = pictures[kind]
        if not one then
            one = PART[kind].Picture(box, EXAMPLE)
            one:SetPoint("CENTER", box, "CENTER", 0, 0)
            one:SetFrameLevel(box:GetFrameLevel() + ORDER[kind])
            pictures[kind] = one
        end
        one:Show()
        return one
    end
    -- An image of a rank, or DaylightUI's dragon for it when style is nil.
    local function image(rank, style, size, stops)
        local one = picture("image")
        one:SetSize(size, size)
        local look = Ornaments.LookOf(rank)
        stops = stops or Ornaments.PageStops(rank)
        one.Set(style, stops, look, Ornaments.Mirrored(rank), Ornaments.FaceOf(rank))
    end

    return function()
        local now = place()
        for _, one in pairs(pictures) do
            one:Hide()
        end
        if not PART[now.kind].ready then
            head:Hide()
            return 0, "Now: " .. nowWords(now)
        elseif now.kind == "pop" then
            box:SetSize(EXAMPLE, EXAMPLE)
            head:Hide()
            picture("pop").Set(Pop.Size(), showing("ring") and ring() or nil, Tints.StopsOrAccent(ns.Get("ringColor")))
            return EXAMPLE, "Now: " .. nowWords(now)
        elseif not now.look then -- elites, bosses and rares
            box:SetSize(EXAMPLE, EXAMPLE)
            image(now.rank, art(now), EXAMPLE)
            head:SetSize(EXAMPLE * 0.58, EXAMPLE * 0.58)
            SetPortraitTexture(head, "player")
            head:Show()
            return EXAMPLE, "Now: " .. nowWords(now)
        end

        local own = BY_LOOK.own
        local style, class = circle()
        style = showing("circle") and style or nil
        local drawn = showing("own") and art(own) or nil
        local dragon = Ornaments.ready
            and (
                drawn ~= nil
                or units("player.portraitDragon") == true
                or now == own and ns.Get("ownColor") ~= "daylight"
            )
        local size = style and ROUND or EXAMPLE
        box:SetSize(size, size)
        -- The portrait's width, so that the widest thing round it just fits.
        local wide = style and 2 * size / style.size or size * (dragon and Ornaments.RING_SHARE or Rings.PICTURE_SHARE)
        if style then
            local one = picture("circle") -- it draws the player's face itself
            one.Size(size)
            one.Set(style, Circles.OwnWord(class), true, dragon)
        else
            head:SetSize(wide * 0.79, wide * 0.79)
            SetPortraitTexture(head, "player")
        end
        head:SetShown(style == nil)
        if dragon then
            -- While our image rests, its color does too: DaylightUI's dragon is in DaylightUI's color.
            local rests = art(own) ~= nil and drawn == nil
            image("own", drawn, wide / Ornaments.RING_SHARE, rests and Ornaments.DaylightStops("own") or nil)
        end
        if Rings.ready then
            local ours = showing("ring") and ring() or nil
            local bare = units("player.portraitLook") == "bare" or units("player.portraitRingWidth") == "none"
            if ours or not bare then
                local one = picture("ring")
                one.Size(wide / Rings.PICTURE_SHARE)
                one.Set(ours, Tints.StopsOrAccent(ns.Get("ringColor")))
            end
        end
        return size, "Now: " .. ownWords(now)
    end
end

ns.Samples.portraits = Kit.Sample({
    title = function()
        return place().label
    end,
    wide = function()
        return place().look and showing("circle") and ROUND or EXAMPLE
    end,
    make = example,
    reason = reason,
    hidden = gone,
})

-- ---------------------------------------------------------------------------------------------
-- Tiles
-- ---------------------------------------------------------------------------------------------

-- Tiles with a picture. o: words, title, hidden, size, picture(button, size), tiles = { name, id, ... } (or a
-- function), current() -> an id, paint(picture, tile), pick(tile), width, columns. under: the tiles have a second line,
-- tile.under. changed, reset: its reset arrow, from page.Resets
local function pictureRow(o)
    local function list()
        local out = type(o.tiles) == "function" and o.tiles() or o.tiles
        for _, tile in ipairs(out) do
            tile.click = tile.click or function()
                o.pick(tile)
            end
        end
        return out
    end
    return Kit.TileRow({
        label = o.title,
        title = o.title,
        search = WORDS .. " " .. o.words,
        hidden = o.hidden,
        changed = o.changed,
        reset = o.reset,
        width = o.width or 110,
        height = o.size + (o.under and 44 or 30),
        columns = o.columns or 6,
        tiles = type(o.tiles) == "function" and list or list(),
        state = function()
            local id = o.current()
            for i, tile in ipairs(list()) do
                if tile.id == id then
                    return i, true
                end
            end
            return nil, true
        end,
        paint = function(item, tile, each)
            if not item.picture then
                item.picture = o.picture(item.button, o.size)
                item.picture:SetPoint("TOP", item.button, "TOP", 0, -5)
                if o.under then
                    item.under = Kit.Text(item.button, "small", "LABEL")
                    item.under:SetWordWrap(false)
                    item.under:SetJustifyH("LEFT")
                    item.under:SetPoint("BOTTOMLEFT", item.button, "BOTTOMLEFT", 6, 5)
                    item.name:SetPoint("BOTTOMLEFT", item.button, "BOTTOMLEFT", 6, 19)
                end
            end
            if item.under then
                item.under:SetWidth(each - 12)
                item.under:SetText(tile.under or "")
            end
            o.paint(item.picture, tile)
        end,
    })
end

-- "None", then every style. none = the id that stands for DaylightUI's own.
local function withNone(none, styles)
    local out, names = { { name = "None", id = none } }, { "none daylightui own off" }
    for _, style in ipairs(styles) do
        out[#out + 1] = { name = style.label, id = style.id, style = style }
        names[#names + 1] = style.label
    end
    return out, table.concat(names, " ")
end

local items = {}
local function add(rows)
    for _, row in ipairs(rows) do
        items[#items + 1] = row
    end
end

local ringTiles, ringNames = withNone("none", Rings.STYLES)
local imageTiles, imageNames = withNone("dragon", Ornaments.STYLES)
local _, circleNames = withNone("none", Circles.STYLES)

add({
    Kit.ChangedRow(PAGE),
    Kit.MenuRow({
        label = "Settings for",
        search = table.concat({
            WORDS,
            "ring image dragon elite boss rare own animated circle color gradient invert borders and portraits",
            "drawn realistic metal gemstone finish studs stack looks together",
            "3d portrait step out of the frame larger bigger head",
            ringNames,
            imageNames,
            circleNames,
        }, " "),
        choices = function()
            return PLACES
        end,
        current = place,
        choose = function(id)
            ns.Set("portraitPlace", id)
            Kit.Refresh()
        end,
        nothing = "",
        hidden = gone,
    }),
    Kit.SwitchRow(page.Resets({
        label = "Stack looks",
        desc = "Ring, your own image and circle together. While it is off, the last one you pick shows.",
        search = WORDS .. " stack looks together ring image animated circle one at a time",
        hidden = gone,
        state = function()
            local on = Looks.Stacked()
            return on, true, ""
        end,
        click = function()
            page.Save({ { key = "stackLooks", value = not Looks.Stacked() } })
        end,
    }, "stackLooks")),
    page.UndoRow,
})

-- ---------------------------------------------------------------------------------------------
-- Ring
-- ---------------------------------------------------------------------------------------------

add({
    pictureRow(page.Resets({
        title = "Ring",
        words = ringNames,
        hidden = unless("ring"),
        size = RING,
        picture = Rings.Picture,
        tiles = ringTiles,
        current = function()
            return ns.Get("ring")
        end,
        paint = function(picture, tile)
            picture.Set(tile.style, Tints.StopsOrAccent(ns.Get("ringColor")))
        end,
        pick = function(tile)
            pickLook("ring", tile, { { key = "ring", value = tile.id } })
        end,
    }, "ring")),
})

-- What else a pick offers, as tiles: one of a style's options (PortraitRings.lua, STYLES). Metal, gemstone and finish
-- are one setting: the arrow stands at the first of them.
local function optionRow(option, words, hidden, size, picture, paint)
    local o = {
        title = option.label,
        words = words .. " " .. option.label,
        hidden = hidden,
        size = size,
        picture = picture,
        tiles = function()
            local out = {}
            for i, choice in ipairs(option.choices()) do
                out[i] = { name = choice.label, id = choice.id }
            end
            return out
        end,
        current = option.get,
        paint = paint,
        pick = function(tile)
            page.Around(option.key, function()
                option.set(tile.id)
            end)
        end,
    }
    if option.id ~= "gem" and option.id ~= "finish" then
        page.Resets(o, option.key)
    end
    return pictureRow(o)
end

for _, style in ipairs(Rings.STYLES) do
    for _, option in ipairs(style.options or {}) do
        local function hidden(now)
            return ring() == style and not (option.hidden and option.hidden(now))
        end
        if option.color then
            add(ns.LookColors.Rows(page.Resets({
                words = WORDS .. " " .. option.label,
                title = option.label,
                single = true,
                hidden = unless("ring", hidden),
                get = function()
                    return ns.Get(option.color)
                end,
                set = function(word)
                    page.Save({ { key = option.color, value = word } })
                end,
            }, option.color)))
        else
            add({
                optionRow(
                    option,
                    "ring " .. style.label,
                    unless("ring", hidden),
                    RING,
                    Rings.Picture,
                    function(picture, tile)
                        picture.Set(style, Tints.StopsOrAccent(ns.Get("ringColor")), option.look(tile.id))
                    end
                ),
            })
        end
    end
end
add(ns.LookColors.Rows(page.Resets({
    words = WORDS .. " ring",
    title = "Ring color",
    hidden = unless("ring", function()
        return ring() ~= nil and ring().color
    end),
    get = function()
        return ns.Get("ringColor")
    end,
    set = function(word)
        page.Save({ { key = "ringColor", value = word } })
    end,
}, "ringColor")))

-- ---------------------------------------------------------------------------------------------
-- Images: elites and bosses, rares, your own portrait
-- ---------------------------------------------------------------------------------------------

local function rank()
    return place().rank or "elite"
end

local looks = {}
for i, look in ipairs(Ornaments.LOOKS) do
    looks[i] = { name = look.label, id = look.id }
end

add({
    pictureRow(page.Resets({
        title = "Image",
        words = "dragon elite boss rare own " .. imageNames,
        hidden = unless("image"),
        size = IMAGE,
        picture = Ornaments.Picture,
        tiles = imageTiles,
        current = function()
            return ns.Get(rank() .. "Art")
        end,
        paint = function(picture, tile)
            local now = rank()
            -- "None" shows what a click on it gives: DaylightUI's dragon in DaylightUI's color.
            local stops = tile.style and Ornaments.PageStops(now) or Ornaments.DaylightStops(now)
            picture.Set(tile.style, stops, Ornaments.LookOf(now), Ornaments.Mirrored(now), Ornaments.FaceOf(now))
        end,
        pick = function(tile)
            -- "None" is all of DaylightUI's look back, so the color goes too. One picked after it is for the dragon.
            local steps = { { key = rank() .. "Art", value = tile.id } }
            if not tile.style then
                steps[2] = { key = rank() .. "Color", value = "daylight" }
            end
            if rank() == "own" then
                pickLook("own", tile, steps)
            else
                page.Save(steps)
            end
        end,
    }, function()
        return rank() .. "Art"
    end)),
    pictureRow(page.Resets({
        title = "Drawn, realistic or metal",
        words = "image drawn realistic metal gemstone look",
        hidden = unless("image", function(now)
            return art(now) ~= nil
        end),
        size = IMAGE,
        picture = Ornaments.Picture,
        tiles = looks,
        current = function()
            return Ornaments.LookOf(rank())
        end,
        paint = function(picture, tile)
            local now = rank()
            local style = byId(Ornaments.STYLES, ns.Get(now .. "Art"))
            picture.Set(style, Ornaments.PageStops(now), tile.id, Ornaments.Mirrored(now), Ornaments.FaceOf(now))
        end,
        pick = function(tile)
            page.Save({ { key = rank() .. "Look", value = tile.id } })
        end,
    }, function()
        return rank() .. "Look"
    end)),
    {
        type = "text",
        label = "Realistic images keep their own colors. Pick Drawn to choose a color.",
        hidden = unless("image", function(now)
            return art(now) ~= nil and Ornaments.LookOf(now.rank) == "realistic"
        end),
    },
})
-- The metal of each rank. The rows of the ranks not on the page are hidden.
for _, one in ipairs(PLACES) do
    for _, option in ipairs(one.rank and ns.Metal.ready and Rings.MetalOptions(one.rank .. "Metal") or {}) do
        add({
            optionRow(
                option,
                "image " .. one.label,
                unless("image", function(now)
                    return now == one and art(now) ~= nil and Ornaments.LookOf(now.rank) == "metal"
                end),
                IMAGE,
                Ornaments.Picture,
                function(picture, tile)
                    picture.Set(art(one), nil, "metal", Ornaments.Mirrored(one.rank), option.look(tile.id).face)
                end
            ),
        })
    end
end
add(ns.LookColors.Rows(page.Resets({
    words = WORDS .. " image dragon",
    title = "Color",
    hidden = unless("image", function(now)
        return Ornaments.CanColor(now.rank)
    end),
    first = function()
        return {
            {
                name = "DaylightUI's color",
                word = "daylight",
                colors = function()
                    return Ornaments.DaylightStops(rank())
                end,
            },
        }
    end,
    get = function()
        return ns.Get(rank() .. "Color")
    end,
    set = function(word)
        page.Save({ { key = rank() .. "Color", value = word } })
    end,
}, function()
    return rank() .. "Color"
end)))

-- ---------------------------------------------------------------------------------------------
-- Animated circle
-- ---------------------------------------------------------------------------------------------

local function hasClass()
    return Circles.OwnClass() ~= nil
end

-- Rows that change a circle: none to change while no circle is asked for. A resting one can be changed.
local function circleOn()
    return Looks.Picked("circle") or Circles.ForOthers()
end

local circleTiles, circleTilesFor
-- The pack loads when its circles are looked at, and not while the page is being drawn.
local packAsked = false
local function askForPack()
    if packAsked or ns.Packs.State("circles") ~= "ready" then
        return
    end
    packAsked = true
    C_Timer.After(0, function()
        packAsked = false
        ns.Packs.Load("circles")
        -- Still "ready": it waits for the end of a fight. Drawing the page again would only ask again, without end.
        if ns.Packs.State("circles") ~= "ready" then
            Kit.Refresh()
        end
    end)
end
ns.Packs.OnLoaded("circles", function()
    circleTiles = nil
    C_Timer.After(0, Kit.Refresh) -- after Circles.lua has taken them, and once more when it loads after a fight
end)

add({
    {
        type = "text",
        label = "The game has not told us your class, so you cannot pick a circle for yourself now.",
        hidden = unless("circle", function()
            return not hasClass()
        end),
    },
    pictureRow(page.Resets({
        title = "Circle on your own portrait",
        words = "animated circle mage summoning class " .. circleNames,
        hidden = unless("circle", hasClass),
        size = CIRCLE,
        width = 150,
        columns = 4,
        under = true,
        picture = Circles.Picture,
        tiles = function()
            local class = Circles.OwnClass()
            askForPack()
            if class ~= circleTilesFor or not circleTiles then
                circleTiles, circleTilesFor = withNone("none", Circles.AllFor(class)), class
                for _, tile in ipairs(circleTiles) do
                    tile.under = tile.style and ns.TalentTree.Name(tile.style.class, tile.style.tree)
                    if tile.style and tile.style.class ~= class then
                        tile.name = tile.name .. " (" .. Circles.ClassName(tile.style.class) .. ")"
                    end
                end
            end
            return circleTiles
        end,
        current = function()
            return Circles.Picked(Circles.OwnClass())
        end,
        paint = function(picture, tile)
            -- The picked one in its colors now, the others in their own.
            local style, class = circle()
            picture.Set(tile.style, tile.style and tile.style == style and Circles.OwnWord(class) or nil)
        end,
        pick = function(tile)
            pickLook("circle", tile, { { key = circleKey("design"), value = tile.id } })
        end,
    }, function()
        return hasClass() and circleKey("design") or nil
    end)),
    {
        type = "text",
        label = "You can use the circle of any class. The circles of your own class come first. Under a circle is the "
            .. "talent tree it was made for.",
        hidden = unless("circle", hasClass),
    },
})

-- Only saves, so it is a row of DaylightUI's.
local function circleSwitch(key, label, desc, test)
    return Kit.Toggle({
        key = "circles." .. key,
        label = label,
        desc = desc,
        search = WORDS .. " animated circle " .. label,
        hidden = unless("circle", test),
    })
end

-- A row of words to pick from. o: key, title, words, choices = { { id, name }, ... }
local function circleWords(o)
    local tiles = {}
    for i, one in ipairs(o.choices) do
        tiles[i] = {
            name = one[2],
            id = one[1],
            click = function()
                page.Save({ { key = "circles." .. o.key, value = one[1] } })
            end,
        }
    end
    return Kit.TileRow(page.Resets({
        label = o.title,
        title = o.title,
        search = WORDS .. " animated circle " .. o.words,
        hidden = unless("circle", circleOn),
        width = 80,
        height = 26,
        tiles = tiles,
        state = function()
            local now = ns.Get("circles." .. o.key)
            for i, tile in ipairs(tiles) do
                if tile.id == now then
                    return i, true
                end
            end
            return nil, true
        end,
    }, "circles." .. o.key))
end

-- What "Follow my talents" does now, beside its name: not plain to see, so it stays there.
local function followNote()
    local on, tree, why = Circles.Following()
    if not on then
        return ""
    elseif tree then
        return "Your talents: " .. ns.TalentTree.Name(Circles.OwnClass(), tree)
    elseif why == "unknown" then
        return "Your talent tree is not known, so your pick shows"
    elseif why then
        return "No talent tree leads, so your pick shows"
    end
    return "" -- the circle rests, and the line at the top says so
end

local classes, seen = {}, {}
for _, one in ipairs(Circles.CLASSES) do
    if #Circles.StylesFor(one.id) > 0 and not seen[one.id] then
        seen[one.id] = true
        classes[#classes + 1] = one.name
    end
end

add({
    Kit.SwitchRow(page.Resets({
        label = "Follow my talents",
        desc = "Your own circle is the one of your talent tree.",
        search = WORDS .. " animated circle Follow my talents",
        at = 150,
        hidden = unless("circle", function()
            return hasClass() and Looks.Picked("circle") and ns.TalentTree.Available()
        end),
        state = function()
            return ns.Get("circles.followTalents") == true, true, followNote()
        end,
        click = function()
            page.Save({ { key = "circles.followTalents", value = ns.Get("circles.followTalents") ~= true } })
        end,
    }, "circles.followTalents")),
    circleSwitch("target", "Your target", "When it is a player."),
    circleSwitch("focus", "Your focus", "When it is a player."),
    circleSwitch("party", "Party frames", "Round everyone in your party."),
    circleSwitch("raid", "Raid frames", "Round everyone in your raid."),
    {
        type = "text",
        label = "Players get a circle of their own class. Classes with circles now: "
            .. table.concat(classes, ", ")
            .. ".",
        hidden = unless("circle"),
    },
    circleWords({
        key = "width",
        title = "Width",
        words = "size smaller narrow full scale",
        choices = { { "full", "Full" }, { "narrow", "Narrow" } },
    }),
    circleSwitch("simple", "Two colors only", "A simpler circle, lighter to draw.", circleOn),
    circleWords({
        key = "sparks",
        title = "Sparks",
        words = "sparks",
        choices = { { "none", "None" }, { "few", "Few" }, { "more", "More" } },
    }),
    circleSwitch("reverse", "Reverse direction", "Everything turns the other way.", circleOn),
    Kit.Slider({
        key = "circles.speed",
        label = "Turning speed",
        desc = "1x is the usual speed.",
        min = 0.25,
        max = 3,
        step = 0.25,
        unit = "x",
        hidden = unless("circle", circleOn),
    }),
    Kit.Slider({
        key = "circles.bright",
        label = "Brightness",
        desc = "How strong the circle shines.",
        min = 0.2,
        max = 1,
        step = 0.05,
        unit = "%",
        hidden = unless("circle", circleOn),
    }),
})

local made = {}
for i, gradient in ipairs(Circles.GRADIENTS) do
    made[i] = { name = gradient.name, word = "circle:" .. gradient.key, stops = gradient.stops }
end
add(ns.LookColors.Rows(page.Resets({
    words = WORDS .. " animated circle",
    title = "Color",
    hidden = unless("circle", function()
        return circleOn() and hasClass()
    end),
    first = function()
        return {
            {
                name = "The circle's own",
                word = "design",
                colors = function()
                    local style, class = circle()
                    style = style or Circles.AllFor(class)[1]
                    local own = Circles.OwnWord(class) -- another one while it stands for a talent tree
                    local tree = Circles.GradientWord(class) == "design" and own ~= "design"
                    return Circles.Gradient(tree and own or "design", style).stops
                end,
            },
        }
    end,
    packs = { { "Made for the circles", made } },
    get = function()
        return Circles.GradientWord(Circles.OwnClass())
    end,
    set = function(word)
        page.Around(circleKey("gradient"), function()
            Circles.PickGradient(Circles.OwnClass(), word)
        end)
    end,
}, function()
    return hasClass() and circleKey("gradient") or nil
end)))

-- ---------------------------------------------------------------------------------------------
-- More circles: how to get the pack
-- ---------------------------------------------------------------------------------------------

local linkOpen = false

local COPY = "Press %s+C to copy the link, then open it in your browser."
    .. (PACK.out and " Restart the game after you install it." or "")

-- The words of the card, and its button: { text, button, click }. nil: no card.
local function packWords()
    local state, why = ns.Packs.State("circles")
    if state == "missing" then
        local text = #PACK.designs .. " more circles, so that every talent tree has its own. "
        if PACK.out then
            text = text .. "They are an AddOn of their own, " .. PACK.title .. ". You can use Lustre without it."
        else
            text = text
                .. PACK.title
                .. " will be an AddOn of its own. It is not out yet. Once it is, the link leads to it."
        end
        return text, linkOpen and "Hide link" or "Show link", function()
            linkOpen = not linkOpen
        end
    elseif state == "off" then
        return PACK.title .. " is installed but switched off.",
            "Switch on",
            function()
                ns.Packs.SwitchOn("circles")
            end
    elseif state == "newer" then
        return PACK.title .. " needs a newer Lustre. Your version of Lustre cannot read it."
    elseif state == "older" then
        return "This Lustre needs a newer " .. PACK.title .. "."
    elseif state == "error" then
        return PACK.title .. " could not be loaded. " .. (why and why .. " " or "") .. "If it stays so, type /reload.",
            "Try again",
            function()
                ns.Packs.Retry("circles")
            end
    end
end

-- The link to copy: selected as it opens, and whatever is typed gives way to it again. AddOns may not open a browser.
local function linkBox(host)
    local box = API.Input(host, {})
    box:SetHeight(26)
    box:HookScript("OnTextChanged", function(self, byPlayer)
        if byPlayer then
            self:SetText(ns.Packs.LINK)
            self:HighlightText()
        end
    end)
    box:HookScript("OnEditFocusGained", function(self)
        self:HighlightText()
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    return box
end

add({
    Kit.Row(
        "More circles",
        WORDS .. " animated circle more circles pack download link talent tree " .. string.lower(PACK.title),
        function(view, host)
            Kit.Line(host)
            local head = Kit.Text(host, "body", "TITLE")
            head:SetPoint("TOPLEFT", host, "TOPLEFT", Kit.PAD, -8)
            head:SetText("More circles")
            local words = Kit.Text(host, "small", "TEXT")
            words:SetWordWrap(true)
            words:SetPoint("TOPLEFT", host, "TOPLEFT", Kit.PAD, -30)
            local button = API.Button(host, "", 24)
            button:SetPoint("TOPRIGHT", host, "TOPRIGHT", -Kit.PAD, -26)
            local click
            button:SetScript("OnClick", function()
                if click then
                    click()
                    Kit.Refresh()
                end
            end)
            local box = linkBox(host)
            local hint = Kit.Text(host, "small", "LABEL")
            hint:SetWordWrap(true)
            hint:SetText(string.format(COPY, IsMacClient() and "Command" or "Ctrl"))
            local open = false

            function view.Draw(width)
                local text, label
                text, label, click = packWords()
                local side = 0
                button:SetShown(label ~= nil)
                if label then
                    button.text:SetText(label)
                    side = math.ceil(button.text:GetStringWidth()) + 24
                    button:SetWidth(side)
                end
                local room = width - 2 * Kit.PAD
                words:SetWidth(room - (side > 0 and side + 16 or 0))
                words:SetText(text or "")
                local tall = 30 + math.max(label and 22 or 12, math.ceil(words:GetStringHeight()))
                local shown = linkOpen and ns.Packs.State("circles") == "missing"
                box:SetShown(shown)
                hint:SetShown(shown)
                if shown then
                    box:ClearAllPoints()
                    box:SetPoint("TOPLEFT", host, "TOPLEFT", Kit.PAD, -(tall + 8))
                    box:SetWidth(room)
                    hint:ClearAllPoints()
                    hint:SetPoint("TOPLEFT", host, "TOPLEFT", Kit.PAD, -(tall + 40))
                    hint:SetWidth(room)
                    if not open then
                        box:SetText(ns.Packs.LINK)
                        box:SetFocus()
                        box:HighlightText()
                    end
                    tall = tall + 40 + math.max(12, math.ceil(hint:GetStringHeight()))
                end
                open = shown
                return tall + 10
            end
        end,
        unless("circle", function()
            return packWords() ~= nil
        end)
    ),
})

-- ---------------------------------------------------------------------------------------------
-- 3D portraits that step out of the frame
-- ---------------------------------------------------------------------------------------------

local steps = {}
for i, size in ipairs(Pop.SIZES) do
    steps[i] = {
        name = size.label,
        click = function()
            page.Save({ { key = "portraitPop", value = size.id } })
        end,
    }
end
add({
    Kit.TileRow(page.Resets({
        label = "Step out of the frame",
        title = "Step out of the frame",
        search = WORDS .. " 3d step out of the frame larger bigger head over border off 25% 50% 75%",
        hidden = unless("pop"),
        width = 110,
        height = 26,
        tiles = steps,
        state = function()
            local now = Pop.Size()
            for i, size in ipairs(Pop.SIZES) do
                if size == now then
                    return i, true
                end
            end
        end,
    }, "portraitPop")),
    {
        type = "text",
        label = "The head rises over the frame, and over a ring, an image or a circle on it. Only 3D portraits can do "
            .. "this: a 2D portrait has a background of its own.",
        hidden = unless("pop"),
    },
})
for _, one in ipairs(POP) do
    add({
        Kit.SwitchRow(page.Resets({
            label = one.label,
            desc = one.id == "others" and "Party, pet and all others with a 3D portrait." or nil,
            search = WORDS .. " 3d step out of the frame " .. one.label,
            at = 150,
            hidden = unless("pop", function()
                return Pop.Size().times > 1
            end),
            state = function()
                local why, note = popStop(one), ""
                if why and one.id ~= "others" then
                    note = why == "flat" and "Not 3D in DaylightUI" or "Nothing to step out of in DaylightUI"
                end
                return popOn(one), true, note
            end,
            click = function()
                page.Save({ { key = "portraitPopOn." .. one.id, value = not popOn(one) } })
            end,
        }, "portraitPopOn." .. one.id)),
    })
end

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua). "Settings for" stays where it is.
function ns.ResetPortraits()
    local keys =
        { "stackLooks", "portraitLast", "ring", "ringColor", "ringMetal", "studs", "studsColor", "portraitPop" }
    for _, id in ipairs(Pop.FRAMES) do
        keys[#keys + 1] = "portraitPopOn." .. id
    end
    for _, one in ipairs(PLACES) do
        for _, name in ipairs(one.rank and { "Art", "Color", "Look", "Metal" } or {}) do
            keys[#keys + 1] = one.rank .. name
        end
    end
    for key in pairs(Circles.DEFAULTS) do
        keys[#keys + 1] = "circles." .. key
    end
    for _, class in ipairs(Circles.CLASSES) do -- other characters on this profile have theirs
        keys[#keys + 1] = "circles." .. class.name .. ".design"
        keys[#keys + 1] = "circles." .. class.name .. ".gradient"
    end
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "Portraits", items = items })
