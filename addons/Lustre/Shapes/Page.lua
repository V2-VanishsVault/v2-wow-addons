-- The Shapes page (docs/plan/unit-shapes.md, ADR-0193): an end for the left and one for the right of your unit frames
-- and cast bars, for all frames or for each, and how deep it is. The example above is the one of the Cast Bar page.
-- Core/Plugin.lua declares the page.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" or not ns.Shapes then
    return
end

local API, Kit, Profiles, Shapes = ns.API, ns.PageKit, ns.ShapeProfiles, ns.Shapes
local PAGE, UNITS = "Lustre.shapes", "UnitFrames"
local WORDS = "shape shapes end ends unit frame angled slant point round curve corner ribbon "
local PICTURE, TALL = 18, 50 -- a tile's picture, and the example where DaylightUI gives none: their heights
local CAST_BARS = { "cast.player", "cast.target", "cast.focus" }
local page = ns.LookEdits.New(true)

local PLACES = {
    { id = "all", label = "All frames" },
    { id = "player", label = "Player" },
    { id = "target", label = "Target" },
    { id = "focus", label = "Focus" },
    { id = "targettarget", label = "Target of target" },
    { id = "pet", label = "Pet" },
    { id = "party", label = "Party" },
    { id = "cast", label = "Cast bars" },
}

local function get(key)
    return ns.Get("shapes." .. key)
end

local function place()
    local id = get("place")
    for _, one in ipairs(PLACES) do
        if one.id == id then
            return one
        end
    end
    return PLACES[1]
end

-- ---------------------------------------------------------------------------------------------
-- Why something does not show
-- ---------------------------------------------------------------------------------------------

local function broken()
    if ns.shapesError then
        return ns.ErrorWords("your frames have DaylightUI's ends")
    elseif not API.IsModuleEnabled(UNITS) then
        return "Unit Frames is off in DaylightUI, so there are no frames to shape. DaylightUI's options turn it on."
    elseif not Shapes.Works() then
        return "Shapes do not work with this version of DaylightUI."
    elseif place().id == "cast" and not (ns.CastShapes and ns.CastShapes.Works()) then
        return "Shapes do not work on the cast bars of this version of DaylightUI."
    end
end

local function usable()
    return not broken(), "Not available"
end

local function reason()
    local words = broken()
    if words then
        return { text = words }
    elseif page.Waiting() then
        return { text = "Changes show after the fight." }
    end
end

-- The names of those places for which ask(id) is true, in a row: "Player, Pet".
local function namesOf(ask)
    local out = {}
    for _, one in ipairs(PLACES) do
        if one.id ~= "all" and one.id ~= "cast" and ask(one.id) then
            out[#out + 1] = one.label
        end
    end
    return table.concat(out, ", ")
end

-- ask(id) for what the page is about now: a frame, each of them, or each cast bar.
local function here(ask)
    local now = place().id
    if now == "all" then
        return namesOf(ask) ~= ""
    elseif now == "cast" then
        for _, id in ipairs(CAST_BARS) do
            if ask(id) then
                return true
            end
        end
        return false
    end
    return ask(now)
end

-- ---------------------------------------------------------------------------------------------
-- Pictures: a small bar with that end. Masks of our own, so they look the same with any DaylightUI
-- ---------------------------------------------------------------------------------------------

-- Gives draw(x, y, width, height, ends): ends.left and ends.right as from Shapes.End, or nil for a straight one.
local function newBar(parent)
    local bar, masks = parent:CreateTexture(nil, "ARTWORK"), {}
    bar:SetColorTexture(0.62, 0.66, 0.74, 1)
    return bar,
        function(x, y, width, height, ends)
            bar:ClearAllPoints()
            bar:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
            bar:SetSize(width, height)
            for _, side in ipairs({ "left", "right" }) do
                local one, mask = ends[side], masks[side]
                local shaped = one ~= nil and one.drawing ~= "flat"
                if shaped and not mask then
                    mask = { cut = parent:CreateMaskTexture(), on = false }
                    masks[side] = mask
                end
                if shaped then
                    local at = side == "right" and "RIGHT" or "LEFT"
                    local in_, _, _, wide = Profiles.Mask(one.drawing, false, height, one.share * height, 0)
                    local picture = Profiles.Picture(one.drawing, false, side, wide)
                    in_ = side == "right" and -in_ or in_
                    mask.cut:SetTexture(ns.Texture("shapes/" .. picture, "png"), "CLAMP", "CLAMP")
                    mask.cut:ClearAllPoints()
                    mask.cut:SetPoint("TOP" .. at, bar, "TOP" .. at, in_, 0)
                    mask.cut:SetPoint("BOTTOM" .. at, bar, "BOTTOM" .. at, in_, 0)
                    mask.cut:SetWidth(wide)
                end
                if mask and mask.on ~= shaped then
                    mask.on = shaped
                    if shaped then
                        bar:AddMaskTexture(mask.cut)
                    else
                        bar:RemoveMaskTexture(mask.cut)
                    end
                end
            end
        end
end

-- ---------------------------------------------------------------------------------------------
-- The live example
-- ---------------------------------------------------------------------------------------------

local function make(stage)
    local ok, real = ns.Try(ns.CastExample and ns.CastExample.New or function() end, stage)
    real = ok and real or nil
    if real then
        ns.CastExample.Follow(stage)
    end
    local bar, draw
    return function(wide, room)
        if real then
            local drawn, tall = ns.Try(real.Draw, wide, room)
            if drawn then
                return tall, "Your frame, the target's and your cast bar."
            end
            real.Hide() -- the error is told once, and the page keeps an example
            real = nil
        end
        if not bar then
            bar, draw = newBar(stage)
        end
        local ends = {}
        for _, side in ipairs({ "left", "right" }) do
            local id, depth = Shapes.Pick("player", side)
            ends[side] = id ~= "daylight" and Shapes.End(id, side, depth) or nil
        end
        draw(4, 4, math.min(wide - 8, 280), TALL, ends)
        return TALL + 8, "The outline of your frame."
    end
end

ns.Samples.shapes = Kit.Sample({
    title = function()
        return place().label
    end,
    wide = function(width)
        return width
    end,
    make = make,
    reason = reason,
})

-- ---------------------------------------------------------------------------------------------
-- Rows
-- ---------------------------------------------------------------------------------------------

local items = {}
local function add(row)
    items[#items + 1] = row
end

local function text(words, shown)
    add({
        type = "text",
        label = words,
        hidden = function()
            return broken() ~= nil or not shown()
        end,
    })
end

-- Who picks an end wants it, also on a frame whose ends the player took back on DaylightUI's page before.
local function wanted(steps)
    local now = place().id
    local kept = now == "all" and "" or Shapes.NotKept(now)
    if now == "cast" then
        kept = get("kept")
        for _, id in ipairs(CAST_BARS) do
            kept = (string.gsub(kept, " " .. id .. " ", ""))
        end
    end
    if kept ~= get("kept") then
        steps[#steps + 1] = { key = "shapes.kept", value = kept }
    end
    Shapes.TryAgain()
    page.Save(steps)
end

local function key(side, what)
    return function()
        return "shapes." .. place().id .. "." .. side .. (what or "")
    end
end

local function tilesFor(side)
    local tiles = {}
    local function tile(id, name, desc)
        tiles[#tiles + 1] = {
            id = id,
            name = name,
            desc = desc,
            click = function()
                wanted({ { key = key(side)(), value = id } })
            end,
        }
    end
    if place().id == "cast" then
        tile("same", "As its frame", "The end its frame has.")
    elseif place().id ~= "all" then
        tile("same", "As all frames", "What you picked for All frames.")
    end
    tile("daylight", "As in DaylightUI", "The end you have on DaylightUI's own page.")
    for _, shape in ipairs(Profiles.LIST) do
        tile(shape.id, shape.name)
    end
    return tiles
end

local function paint(side)
    return function(item, tile, each)
        if not item.bar then
            item.bar, item.draw = newBar(item.button)
        end
        local known = Profiles.Get(tile.id) ~= nil
        item.bar:SetShown(known)
        if known then
            item.draw(10, 8, each - 20, PICTURE, { [side] = Shapes.End(tile.id, side, 0) })
        end
    end
end

local NAMES = { left = "Left end", right = "Right end" }

-- Whether an end of ours is picked at that side of a place, with a depth to set.
local function deep(id, side)
    local end_ = get(id .. "." .. side)
    return end_ ~= "flat" and Profiles.Get(end_) ~= nil
end

local function endRows(side)
    add(Kit.TileRow(page.Resets({
        label = NAMES[side],
        title = NAMES[side],
        search = WORDS .. side,
        width = 130,
        height = 52,
        columns = 5,
        tiles = function()
            return tilesFor(side)
        end,
        state = function()
            local now = get(place().id .. "." .. side)
            for i, tile in ipairs(tilesFor(side)) do
                if tile.id == now then
                    return i, usable()
                end
            end
            return nil, usable()
        end,
        paint = paint(side),
    }, key(side))))
    -- One slider for each place: DaylightUI ties a slider to its setting.
    for _, one in ipairs(PLACES) do
        add(Kit.Slider({
            key = "shapes." .. one.id .. "." .. side .. "Depth",
            label = NAMES[side] .. ": depth",
            desc = "How far it reaches in, by the height of the frame. 0% is the shape's own depth. Each shape has a "
                .. "least and a most, and stays there beyond it.",
            search = WORDS .. "depth deep size",
            min = 0,
            max = Profiles.MOST,
            step = 0.05,
            unit = "%",
            hidden = function()
                return broken() ~= nil or place().id ~= one.id or not deep(one.id, side)
            end,
        }))
    end
end

add(Kit.ChangedRow(PAGE))
add(Kit.MenuRow({
    label = "Settings for",
    search = WORDS .. "player target focus pet party cast bar separate",
    choices = function()
        return PLACES
    end,
    current = place,
    choose = function(id)
        ns.Set("shapes.place", id)
        Kit.Refresh()
    end,
    nothing = "",
}))
add(page.UndoRow)
endRows("left")
endRows("right")
add({
    type = "button",
    label = "Same on both sides",
    text = "Copy left to right",
    desc = "Gives the right end the shape and the depth of the left one.",
    func = function()
        local now = place().id
        wanted({
            { key = "shapes." .. now .. ".right", value = get(now .. ".left") },
            { key = "shapes." .. now .. ".rightDepth", value = get(now .. ".leftDepth") },
        })
    end,
    disabled = function()
        local now = place().id
        return broken() ~= nil
            or get(now .. ".left") == get(now .. ".right") and get(now .. ".leftDepth") == get(now .. ".rightDepth")
    end,
})
add(Kit.Toggle({
    key = "shapes.all.mirror",
    label = "Mirror on frames that face you",
    desc = "Swaps the two ends on frames with the portrait on the other side, such as the target's.",
    search = WORDS .. "swap flip target",
    hidden = function()
        return place().id ~= "all"
    end,
}))
text("Left and right are as on your own frame.", function()
    return place().id == "all" and get("all.mirror") == true
end)
text(function()
    return place().id == "all"
            and "Where a portrait sits on a frame it covers that end, so the end stays straight there."
        or "The portrait covers one end, so that end stays straight while the portrait sits on the frame."
end, function()
    return place().id ~= "cast"
        and here(function(id)
            return Shapes.Covered(id, "left") or Shapes.Covered(id, "right")
        end)
end)
text(function()
    if place().id == "all" then
        return "You set the ends of these frames on DaylightUI's page: "
            .. namesOf(Shapes.Kept)
            .. ". Pick a shape again to use it there."
    end
    return "You set these ends on DaylightUI's page. Pick the shape again to use it."
end, function()
    return here(Shapes.Kept)
end)
text(function()
    return place().id == "all" and "Another plugin holds the ends of these frames: " .. namesOf(Shapes.Other) .. "."
        or "Another plugin holds these ends."
end, function()
    return here(Shapes.Other)
end)
-- Whether one of two ends is no single straight line: Glass has no pieces for those (Glass.lua). frame: whose ends,
-- where a portrait can keep one straight.
local function bent(ends, frame)
    for _, side in ipairs({ "left", "right" }) do
        local drawing = ends and ends[side] and ends[side].drawing
        local line = not drawing or drawing == "flat" or drawing == "upper" or drawing == "lower"
        if not line and not (frame and Shapes.Covered(frame, side)) then
            return true
        end
    end
    return false
end
text("The border style Glass cannot follow this shape. Frames with it have DaylightUI's border for now.", function()
    local Borders = ns.Borders
    if not (Borders and Borders.PlaceStyle and Borders.Follows) then
        return false
    end
    local style = Borders.PlaceStyle("frame")
    if style == "same" then
        style = Borders.PlaceStyle(Borders.Follows("frame"))
    end
    return style == "glass"
        and here(function(id)
            local kind = string.match(id, "^cast%.(.+)$")
            if kind then
                return bent(ns.CastShapes.Ends(kind))
            end
            return bent(Shapes.Want(id), id)
        end)
end)
text("A cast bar inside its frame has the frame's shape.", function()
    return place().id == "cast"
        and (
            API.GetSetting(UNITS, "targetCastbar.at") == "power"
            or API.GetSetting(UNITS, "focusCastbar.at") == "power"
        )
end)

--- DaylightUI's "Reset page" for this page (Core/Plugin.lua).
function ns.ResetShapes()
    local keys = {}
    for name, value in pairs(ns.Default("shapes")) do
        if type(value) ~= "table" then
            keys[#keys + 1] = "shapes." .. name
        else
            for inner in pairs(value) do
                keys[#keys + 1] = "shapes." .. name .. "." .. inner
            end
        end
    end
    page.Reset(keys)
end

Kit.AddCard(PAGE, { label = "Shapes", items = items })
