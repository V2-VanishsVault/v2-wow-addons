-- The Arrows page (ADR-0113), laid out like the Borders and the Portraits page: above it, always in sight, a live
-- example that turns and a line when it does not show in game. Then the arrow picked under "Settings for", Undo, the
-- switches, the choices as tiles, the colors and the size. Core/Plugin.lua declares the page. A new arrow needs no
-- change here: the rows come from the list in Arrows.lua, a new set or shape from ArrowArt.lua.
--
-- The arrow of a guide AddOn is on the page only while that AddOn is loaded (Arrows.IsThere). Its rows are always made
-- and then hidden, because DaylightUI takes the rows once. What the player picked for it stays saved, also on a reset.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local API, Kit, Art, Arrows = ns.API, ns.PageKit, ns.ArrowArt, ns.Arrows
local PAGE = "Lustre.arrows"
local WORDS = "arrow arrows"
local EXAMPLE, TILE = 84, 46 -- how tall the example's box is at least, and an arrow on a tile
local FILLS = 200 / 256 -- how much of its frame an arrow fills, as in ArrowArt.lua
local BETWEEN = 12 -- from the large example to the small one
local REAL = 24 -- how tall the small example is for "All arrows"
local TURN = 0.7 -- the example's speed, in radians per second: once round in nine seconds
local ASIDE = -0.9 -- how the arrow lies on the tiles of View
local LEAN = 0.6 -- how the example stands while motion is off in DaylightUI

local page = ns.LookEdits.New(false)

-- ---------------------------------------------------------------------------------------------
-- What the page is about
-- ---------------------------------------------------------------------------------------------

local places = { { id = Arrows.ALL, label = "All arrows" } }
for _, target in ipairs(Arrows.TARGETS) do
    places[#places + 1] = target
end

local function isThere(id)
    return id == Arrows.ALL or Arrows.IsThere(id)
end

-- A saved choice whose AddOn is not loaded stays saved; the page is about all arrows meanwhile.
local function place()
    local id = ns.Get("arrowPlace")
    for _, one in ipairs(places) do
        if one.id == id and isThere(id) then
            return one
        end
    end
    return places[1]
end

local function isAll()
    return place().id == Arrows.ALL
end

-- For a row's hidden: no look to pick while this arrow follows "All arrows".
local function follows()
    return not isAll() and not Arrows.HasOwn(place().id)
end

local function look()
    return Arrows.Look(place().id)
end

local function save(part, value)
    page.Save({ { key = Arrows.Key(place().id, part), value = value } })
end

local function switch(id)
    local key = Arrows.Key(id, "on")
    page.Save({ { key = key, value = ns.Get(key) ~= true } })
end

-- True once an error of ours has switched this arrow off (Arrows.lua keeps it under this name).
local function broken(id)
    return ns["arrow" .. string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2) .. "Error"] ~= nil
end

-- ---------------------------------------------------------------------------------------------
-- The live example
-- ---------------------------------------------------------------------------------------------

local function reason()
    if isAll() then
        for _, target in ipairs(Arrows.TARGETS) do
            if Arrows.IsThere(target.id) and Arrows.IsOn(target.id) then
                return nil
            end
        end
        return { text = "No arrow is switched on. Turn on the ones you want below." }
    end
    local now = place()
    if broken(now.id) then
        return { text = ns.ErrorWords("you see the arrow as it was") }
    end
    local there, why = Arrows.Available(now.id)
    local note = Arrows.Note(now.id)
    if not there then
        return { text = note and why .. " " .. note or why }
    elseif not Arrows.IsOn(now.id) then
        return {
            text = note or "This one is switched off.",
            button = "Turn it on",
            fix = function()
                switch(now.id)
            end,
        }
    end
    return note and { text = note }
end

-- The small example's box, for the largest size of this arrow, so that nothing moves while the Size slider does. An
-- arrow fills only a part of its frame, whose corners stay empty as it turns.
local function boxOf(room)
    local tall = (place().height or REAL) * Arrows.MAX_SIZE / FILLS
    return math.min(room, math.max(EXAMPLE, math.ceil(tall)))
end

-- One large, and one as tall as in game. They turn only while they can be seen: a hidden frame runs no OnUpdate.
local function example(stage)
    local angle = 0
    local function arrow()
        local spot = CreateFrame("Frame", nil, stage)
        return Art.Attach(spot), spot
    end
    local large, largeSpot = arrow()
    local small, smallSpot = arrow()
    local driver = CreateFrame("Frame", nil, stage)
    local function turn(_, elapsed)
        angle = (angle + elapsed * TURN) % (2 * math.pi)
        large.SetAngle(angle)
        small.SetAngle(angle)
    end
    local function watch()
        Arrows.Watch(driver:IsVisible())
    end
    driver:SetScript("OnShow", watch)
    driver:SetScript("OnHide", watch)
    return function(_, room)
        watch()
        local now = look()
        large.SetLook(now)
        large.SetHeight(EXAMPLE * 0.8 / now.size) -- the same at every size; the small one shows the size
        small.SetLook(now)
        small.SetHeight(place().height or REAL)
        local box = boxOf(room)
        local over = small.frame:GetHeight() / box
        if over > 1 then -- a very low window
            small.SetHeight((place().height or REAL) / over)
        end
        largeSpot:SetSize(EXAMPLE, box)
        smallSpot:SetSize(box, box)
        largeSpot:ClearAllPoints()
        largeSpot:SetPoint("TOPLEFT", stage, "TOPLEFT", 0, 0)
        smallSpot:ClearAllPoints()
        smallSpot:SetPoint("LEFT", largeSpot, "RIGHT", BETWEEN, 0)
        local moves = API.MotionOn()
        driver:SetScript("OnUpdate", moves and turn or nil)
        local stands = moves and angle or LEAN
        large.SetAngle(stands)
        small.SetAngle(stands)
        local size = over > 1 and " Beside it: smaller than in game, for want of room."
            or isAll() and " Beside it: about as large as in game."
            or " Beside it: as large as in game."
        return box, "Now: " .. Art.Label(now) .. "." .. size
    end
end

ns.Samples.arrows = Kit.Sample({
    title = function()
        return place().label
    end,
    wide = function(_, room)
        return EXAMPLE + BETWEEN + boxOf(room)
    end,
    make = example,
    reason = reason,
})

-- ---------------------------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------------------------

local items = {}
local function add(rows)
    for _, row in ipairs(rows) do
        items[#items + 1] = row
    end
end

local function named(list)
    local out = {}
    for i, one in ipairs(list) do
        out[i] = one.label or one.name
    end
    return table.concat(out, " ")
end

-- DaylightUI reads the search words once, so a guide AddOn's name is not among these: its own switch has it.
local always, guides = {}, {}
for _, one in ipairs(places) do
    if one.guide then
        guides[#guides + 1] = one
    else
        always[#always + 1] = one
    end
end

local function noGuide()
    for _, one in ipairs(guides) do
        if isThere(one.id) then
            return false
        end
    end
    return true
end

add({
    Kit.MenuRow({
        label = "Settings for",
        search = table.concat({
            WORDS,
            "navigation player minimap world map waypoint own look all metal gem color size",
            named(always),
            named(Art.SETS),
            named(Art.SHAPES),
        }, " "),
        choices = function()
            local out = {}
            for _, one in ipairs(places) do
                if isThere(one.id) then
                    out[#out + 1] = one
                end
            end
            return out
        end,
        current = place,
        choose = function(id)
            ns.Set("arrowPlace", id)
            API.RefreshOptions()
        end,
        nothing = "",
    }),
    page.UndoRow,
})

-- The switches: every arrow's under "All arrows", else the one arrow's own.
for _, target in ipairs(Arrows.TARGETS) do
    add({
        Kit.SwitchRow({
            label = target.label,
            search = WORDS .. " on off switch " .. target.label,
            at = 170,
            hidden = function()
                return not isThere(target.id) or not isAll() and place().id ~= target.id
            end,
            state = function()
                local there, why = Arrows.Available(target.id)
                local on = Arrows.IsOn(target.id)
                -- One that cannot work now can still be switched off.
                local words = broken(target.id) and "Stopped by an error in Lustre. Pick it above to read more"
                    or not there and why
                    or on and (Arrows.HasOwn(target.id) and "On, with its own look" or "On")
                    or "Off"
                if there and target.untested then
                    words = words .. ". Not tested in the game yet"
                end
                return on, there or on, words
            end,
            click = function()
                switch(target.id)
            end,
        }),
    })
    if target.hint then
        add({
            {
                type = "text",
                label = target.hint,
                hidden = function()
                    return place().id ~= target.id
                end,
            },
        })
    end
end

if #guides > 0 then
    local names = {}
    for i, one in ipairs(guides) do
        names[i] = one.guide
    end
    local last = table.remove(names)
    local list = #names > 0 and table.concat(names, ", ") .. " and " .. last or last
    add({
        {
            type = "text",
            label = "Lustre can also restyle the arrow of a guide AddOn once it is loaded: " .. list .. ".",
            hidden = function()
                return not isAll() or not noGuide()
            end,
        },
    })
end

add({
    Kit.SwitchRow({
        label = "Its own look",
        search = WORDS .. " own look different all arrows",
        at = 170,
        hidden = isAll,
        state = function()
            local own = Arrows.HasOwn(place().id)
            return own, true, own and "Pick it below" or "It looks like all arrows"
        end,
        click = function()
            local id = place().id
            local on = not Arrows.HasOwn(id)
            local steps = { { key = Arrows.Key(id, "own"), value = on } }
            -- Switched off while it differs from the look of all arrows, an own look is kept for the next time.
            -- Until then it starts as what the arrow looks like now.
            local kept = ns.Get(Arrows.Key(id, "kept")) == true
            for _, part in ipairs(Arrows.PARTS) do
                local key, shared = Arrows.Key(id, part), ns.Get(Arrows.Key(Arrows.ALL, part))
                -- An arrow on a map has no view: nothing to compare or to copy.
                local counts = part ~= "view" or Arrows.Tilts(id)
                if counts and on and not kept then
                    steps[#steps + 1] = { key = key, value = shared }
                elseif counts and not on and ns.Get(key) ~= shared then
                    steps[2] = { key = Arrows.Key(id, "kept"), value = true }
                end
            end
            page.Save(steps)
        end,
    }),
})

-- Tiles with an arrow on each. part = "set" or "shape"; every other part is as the player has it now.
local function pictureRow(title, part, list, hidden)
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
    return Kit.TileRow({
        label = title,
        title = title,
        search = WORDS .. " " .. part .. " " .. named(list),
        hidden = hidden or follows,
        width = 80,
        height = TILE + 32,
        columns = #tiles,
        tiles = tiles,
        state = function()
            local now = look()[part]
            for i, tile in ipairs(tiles) do
                if tile.id == now then
                    return i, true
                end
            end
            return nil, true
        end,
        paint = function(item, tile)
            if not item.arrow then
                item.arrow = Art.Attach(item.button)
                item.arrow.SetHeight(TILE)
                item.arrow.frame:ClearAllPoints()
                item.arrow.frame:SetPoint("CENTER", item.button, "TOP", 0, -(TILE / 2 + 6))
            end
            local now = look()
            now.view = "above" -- the plain way to see a drawing
            now[part], now.size = tile.id, 1
            item.arrow.SetLook(now)
            item.arrow.SetAngle(now.view == "tilted" and ASIDE or 0)
        end,
    })
end

add({
    pictureRow("Set", "set", Art.SETS),
    pictureRow("Shape", "shape", Art.SHAPES),
    pictureRow("View", "view", Art.VIEWS, function()
        return follows() or not Arrows.Tilts(place().id)
    end),
    {
        type = "text",
        label = "For the arrows that show the way. Your own arrow on the maps is always seen from above.",
        hidden = function()
            return not isAll()
        end,
    },
})

-- called = what the player calls the part: the arrow's body, or the shape set into it.
local function colorRows(title, part, called, list, hidden)
    local first = {}
    for i, one in ipairs(list) do
        first[i] = {
            name = one.name,
            word = one.word,
            colors = function()
                return one.stops
            end,
        }
    end
    add(ns.LookColors.Rows({
        words = WORDS .. " " .. part .. " " .. called .. " tint " .. named(list),
        title = title,
        of = " for the " .. called,
        single = true,
        calm = true,
        small = true,
        hidden = hidden,
        first = function()
            return first
        end,
        get = function()
            return look()[part]
        end,
        set = function(word)
            save(part, word)
        end,
    }))
end

colorRows("Body color", "metal", "body", Art.METALS, follows)
colorRows("Inset color", "gem", "inset", Art.GEMS, function()
    return follows() or not Art.HasGem(look().shape)
end)

for _, one in ipairs(places) do
    local key = Arrows.Key(one.id, "size")
    add({
        {
            type = "slider",
            key = key,
            label = "Size",
            desc = "1 is the usual size.",
            -- "Reset page" puts hidden sliders back too. One whose AddOn is not loaded always has its default, so
            -- DaylightUI leaves it alone.
            default = one.guide and function()
                return isThere(one.id) and ns.Default(key) or ns.Get(key)
            end or 1,
            min = Arrows.MIN_SIZE,
            max = Arrows.MAX_SIZE,
            step = 0.05,
            hidden = function()
                return place().id ~= one.id or follows()
            end,
        },
    })
end

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua). "Settings for" stays where it is, and so does all that
--- was picked for an arrow that is not on the page now.
function ns.ResetArrows()
    local keys = {}
    for _, one in ipairs(places) do
        local there = isThere(one.id)
        for _, part in ipairs(there and Arrows.PARTS or {}) do
            keys[#keys + 1] = Arrows.Key(one.id, part)
        end
        if there and one.id ~= Arrows.ALL then
            keys[#keys + 1] = Arrows.Key(one.id, "on")
            keys[#keys + 1] = Arrows.Key(one.id, "own")
            keys[#keys + 1] = Arrows.Key(one.id, "kept")
        end
    end
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "Arrows", items = items })
