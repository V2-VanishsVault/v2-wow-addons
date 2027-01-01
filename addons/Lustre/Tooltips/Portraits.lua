-- A piece of Lustre's tooltips (the top of Tooltips.lua says what that is): the portrait in the corner of a player's or
-- a creature's card, flat or in 3D, its size, and the dragon at the top right.
--
-- THE CORNER is DaylightUI's: a class icon for a player, the game's portrait for a creature. We lay our own picture
-- over it, and make DaylightUI's larger before the card is laid out, by a copy of its words for the header. Where it
-- shows no picture (its row Portraits is off, and for an enemy in a fight), there is none of ours.
--
-- A 3D portrait takes a moment to load, and the game keeps some units secret. So a flat one is always there first, and
-- the figure covers it once it is loaded. There are two figures: one for the game's main tooltip, one for our page. The
-- other tooltips (a clicked link, a comparison) have the flat portrait. Four things to know of a figure:
--   * It pays no heed to the alpha of its parents, so ours copies it while it shows (watch).
--   * Hidden it takes no unit. So a card that begins anew only makes it clear; it is hidden a frame later, when no
--     paint came by then. DaylightUI begins a card twice for one tooltip.
--   * It cannot be cut by a mask: it is a square, and DaylightUI's cut corner of the picture is under it.
--   * The same unit is not loaded again while its card stays, but the next time it opens: clothes change.
--
-- AN OBJECT has no picture in DaylightUI. The same copy of its words gives it an icon in the corner, like an item's.
--
-- ON THE PAGE a made-up creature has nobody to show in 3D. A label on its icon says so.
--
-- THE DRAGON is our drake in a version for a corner (scripts/ornament-textures.ts): the bend of its body lies on the
-- card's corner, its tail hangs outside. bun scripts/tooltip-card-sheet.ts draws it on a card.
--
--   ns.Tooltips.Dragon(card)   the frame of the dragon that is seen on that card, or nil
local _, ns = ...
if not ns.me or not ns.Tooltips then
    return
end

local me, DUI, Tooltips = ns.me, ns.DUI, ns.Tooltips

local PORTRAITS = { unit = true, mob = true } -- the cards of players and of creatures
local WAIT = 0.1 -- seconds the pointer stays on somebody before the figure is loaded
local CLOSER, TURN = 0.92, 0.45 -- the camera, as on our portraits that step out of the frame, and the turn to the name
local DARK = 0.05 -- the ground behind a figure, a gray
local SIZE, BEND_X, BEND_Y = 96, 0.747, 0.25 -- the dragon at size 1, and where its bend is in the picture
local DRAGON = { "ornament-drake-corner", "ornament-drake-corner-shine" }
local OBJECT = 36 -- the icon of an object, as large as an item's
local SHINE = 0.7 -- how far the light on it goes from the color to white

local WEAK = { __mode = "k" }
local corners = setmetatable({}, WEAK) -- card -> our flat portrait
local dragons = setmetatable({}, WEAK) -- card -> its dragon
local labels = setmetatable({}, WEAK) -- card of the page -> "3D in game" on its icon
local figures = {} -- "game" and "page" -> the figure
local hook

local function get(key)
    return ns.Get("tooltips." .. key)
end

local function plain(value)
    if issecretvalue(value) then
        return nil
    end
    return value
end

-- ---------------------------------------------------------------------------------------------
-- The figure
-- ---------------------------------------------------------------------------------------------

-- figure: root = the frame over the corner, back, model; card, serial, unit, guid = what it is asked for; shows = whose
-- figure is in it, loading = who was asked of the game; stale: it was closed since; gone: its card began anew.

local function clearFigure(figure)
    figure.model:SetAlpha(0)
    figure.back:Hide()
    figure.seen = false
end

local function dropFigure(figure)
    figure.card, figure.guid, figure.shows, figure.loading = nil, nil, nil, nil
    figure.model:ClearModel()
    clearFigure(figure)
    figure.root:Hide()
end

local stop
local guard

local function aim(model)
    model:SetPortraitZoom(1)
    model:SetCamDistanceScale(CLOSER)
    model:SetFacing(TURN)
end

-- Runs every frame, and only while a figure shows. Secret: as the game has it.
local function watch(root)
    local figure = root.figure
    if figure.seen then
        local alpha = root:GetEffectiveAlpha()
        if issecretvalue(alpha) or alpha ~= figure.alpha then
            figure.alpha = plain(alpha)
            figure.model:SetAlpha(alpha)
        end
    end
end

local function reveal(figure)
    figure.seen, figure.alpha = true, nil
    figure.back:Show()
    watch(figure.root)
end

-- Loading can undo the camera.
local function loaded(model)
    local figure = model.figure
    if not figure.loading then
        return
    end
    figure.shows, figure.loading, figure.stale = figure.loading, nil, false
    aim(model)
    if figure.card and not figure.gone and figure.shows == figure.guid then
        reveal(figure)
    end
end

-- A model answers a unit it may not know with an error.
local function mayKnow(unit)
    local ask = C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret
    return ask ~= nil and plain(ask(unit)) == false
end

local function load(figure)
    local unit = figure.unit
    if figure.gone or not figure.card or not Tooltips.Same(figure.card, figure.serial) then
        return
    elseif plain(figure.model:IsVisible()) == false or not mayKnow(unit) or plain((UnitGUID(unit))) ~= figure.guid then
        return
    end
    figure.shows, figure.loading = nil, figure.guid
    figure.model:ClearModel() -- or the game may not tell of a unit that is in it already, and the figure stays clear
    if plain(figure.model:SetUnit(unit)) == false then
        figure.loading = nil
        return
    end
    aim(figure.model)
end

-- One timer at a time. Who asks for somebody else meanwhile waits a full turn, so a pointer on its way over a crowd
-- loads only the last.
local function later(figure)
    if figure.waiting then
        return
    end
    figure.waiting, figure.asked = true, figure.guid
    C_Timer.After(WAIT, figure.turn)
end

local function newFigure()
    local root = CreateFrame("Frame", nil, UIParent)
    root:EnableMouse(false)
    local model = CreateFrame("PlayerModel", nil, root)
    local figure = { root = root, model = model, back = root:CreateTexture(nil, "BACKGROUND") }
    root.figure, model.figure = figure, figure
    figure.back:SetAllPoints(root)
    figure.back:SetColorTexture(DARK, DARK, DARK, 1)
    model:SetAllPoints(root)
    model:EnableMouse(false)
    model:SetKeepModelOnHide(true)
    model:SetScript("OnModelLoaded", guard(loaded))
    root:SetScript("OnUpdate", guard(watch))
    root:SetScript("OnHide", function()
        figure.stale = true
    end)
    figure.turn = guard(function()
        figure.waiting = false
        if figure.card and figure.guid ~= figure.asked then
            later(figure)
        else
            load(figure)
        end
    end)
    figure.tidy = guard(function()
        figure.tidying = false
        if figure.gone then
            figure.card = nil
            root:Hide()
        end
    end)
    clearFigure(figure)
    return figure
end

-- "mouseover" can be somebody else when the figure is there: the GUID says who was meant.
local function showFigure(card, over, who)
    local place = Tooltips.Place(card)
    if not who.unit or not who.guid or not place or place == "game" and card.tip ~= GameTooltip then
        return
    elseif plain(UnitIsVisible(who.unit)) == false or not mayKnow(who.unit) then
        return
    end
    local figure = figures[place] or newFigure()
    figures[place] = figure
    figure.card, figure.serial, figure.gone = card, Tooltips.Serial(card), false
    figure.unit, figure.guid = who.unit, who.guid
    local root = figure.root
    if root:GetParent() ~= over:GetParent() then
        root:SetParent(over:GetParent())
    end
    root:SetFrameLevel(over:GetFrameLevel() + 2)
    figure.model:SetFrameLevel(over:GetFrameLevel() + 3)
    root:ClearAllPoints()
    root:SetAllPoints(over)
    root:Show()
    if figure.shows == who.guid and not figure.stale then
        reveal(figure)
    elseif figure.loading ~= who.guid or figure.stale then
        later(figure)
    end
end

-- ---------------------------------------------------------------------------------------------
-- The flat portrait
-- ---------------------------------------------------------------------------------------------

local function newCorner(over)
    local corner = CreateFrame("Frame", nil, over:GetParent())
    corner:EnableMouse(false)
    corner.art = corner:CreateTexture(nil, "ARTWORK")
    corner.art:SetAllPoints(corner)
    local Panel, Style = ns.Internal("Tooltip", "RichPanel"), DUI.Style
    local cut = Panel and Panel.ICON_CUT
    if type(cut) == "number" and type(Style) == "table" and type(Style.CutCorner) == "function" then
        Style.CutCorner(corner, cut, corner.art) -- like the icon under it
    end
    return corner
end

-- Until the portrait is there, DaylightUI's icon is seen through it.
local function showFace(card, over, unit)
    local corner = corners[card]
    if not corner then
        corner = newCorner(over)
        corners[card] = corner
    end
    corner:SetFrameLevel(over:GetFrameLevel() + 1)
    corner:ClearAllPoints()
    corner:SetAllPoints(over)
    Tooltips.Face(card, corner.art, unit)
    corner:Show()
end

-- Over the lower half of the made-up creature's icon.
local function showLabel(card, over)
    local label = labels[card]
    if not label then
        label = CreateFrame("Frame", nil, over:GetParent())
        label:EnableMouse(false)
        local ground = label:CreateTexture(nil, "ARTWORK")
        ground:SetAllPoints(label)
        ground:SetColorTexture(0, 0, 0, 0.75)
        label.words = label:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label.words:SetPoint("CENTER", label, "CENTER", 0, 0)
        label.words:SetText("3D\nin game")
        labels[card] = label
    end
    label:SetFrameLevel(over:GetFrameLevel() + 2)
    label:ClearAllPoints()
    label:SetPoint("BOTTOMLEFT", over, "BOTTOMLEFT", 0, 0)
    label:SetPoint("TOPRIGHT", over, "RIGHT", 0, 4)
    label:Show()
end

-- over: the frame of DaylightUI's picture. Somebody too far away has no portrait, and keeps the class icon.
local function drawCorner(card, over, who)
    local word = who.player and get("playerCorner") or who.player == false and get("creatureCorner")
    if who.player and who.unit and word ~= "icon" and plain(UnitIsVisible(who.unit)) ~= false then
        showFace(card, over, who.unit)
    end
    if word == "model" and who.face then
        showLabel(card, over)
    elseif word == "model" then
        showFigure(card, over, who)
    end
end

-- ---------------------------------------------------------------------------------------------
-- The dragon
-- ---------------------------------------------------------------------------------------------

local function newDragon(card)
    local dragon = CreateFrame("Frame", nil, card.body or card)
    dragon:EnableMouse(false)
    for i, name in ipairs(DRAGON) do
        local layer = dragon:CreateTexture(nil, "ARTWORK", nil, i)
        layer:SetAllPoints(dragon)
        layer:SetTexture(ns.Texture(name))
        dragon[i] = layer
    end
    dragons[card] = dragon
    return dragon
end

local function drawDragon(card, who)
    local color = who.rank and Tooltips.RANKS[who.rank]
    if not color or get("dragon") ~= true then
        return
    end
    local dragon = dragons[card] or newDragon(card)
    local size = SIZE * Tooltips.Number("dragonSize", 0.6, 1.5)
    dragon:SetFrameLevel(card:GetFrameLevel() + 13) -- above the border, ours too
    dragon:SetSize(size, size)
    dragon:ClearAllPoints()
    dragon:SetPoint("TOPRIGHT", card, "TOPRIGHT", (1 - BEND_X) * size, BEND_Y * size)
    local r, g, b = color[1], color[2], color[3]
    dragon[1]:SetVertexColor(r, g, b)
    dragon[2]:SetVertexColor(r + (1 - r) * SHINE, g + (1 - g) * SHINE, b + (1 - b) * SHINE)
    dragon:Show()
end

function Tooltips.Dragon(card)
    local dragon = dragons[card]
    return dragon and dragon:IsShown() and dragon or nil
end

-- ---------------------------------------------------------------------------------------------
-- The piece
-- ---------------------------------------------------------------------------------------------

local function copyOf(spec)
    local copy = {}
    for key, value in pairs(spec) do
        copy[key] = value
    end
    return copy
end

-- An object's words with an icon like an item's, and the gold of a quest it belongs to. nil for anything else.
local function asItem(card, place, spec)
    if spec.icon or spec.portrait or get("objects") ~= true then
        return nil
    end
    local thing = place == "page" and Tooltips.Made(card) or Tooltips.Thing(card)
    if not thing.object then
        return nil
    end
    local copy, gold = copyOf(spec), thing.quest and Tooltips.QUEST or nil
    copy.icon, copy.iconSize = thing.icon, OBJECT
    copy.iconEdge, copy.wash = gold, spec.wash or gold
    return copy
end

-- DaylightUI's words for a header, with a larger picture or one more: a copy. nil when nothing changes. Its own example
-- and items are made by the same function.
local function larger(card, spec)
    local place = Tooltips.Place(card)
    if not place or place == "page" and not Tooltips.Made(card) then
        return nil
    elseif not PORTRAITS[card.kind] then
        return asItem(card, place, spec)
    elseif not (spec.icon or spec.portrait) then
        return nil
    end
    local copy = copyOf(spec)
    copy.iconSize = math.floor((spec.iconSize or 36) * Tooltips.Number("cornerSize", 1, 2) + 0.5)
    return copy
end

local function start(Panel)
    if type(Panel.Header) ~= "function" then
        return
    end
    local changed
    local change = guard(function(card, spec)
        changed = larger(card, spec)
    end)
    local handle = me.Wrap(Panel, "Header", function(header, card, spec, ...)
        changed = nil
        change(card, spec)
        return header(card, changed or spec, ...)
    end)
    hook = type(handle) == "table" and handle or nil
end

function stop()
    local old = hook
    hook = nil
    if old then
        me.Unhook(old)
    end
    for _, list in ipairs({ corners, dragons, labels }) do
        for _, frame in pairs(list) do
            frame:Hide()
        end
    end
    for _, figure in pairs(figures) do
        dropFigure(figure)
    end
end

local function begin(card)
    local corner, dragon, label = corners[card], dragons[card], labels[card]
    if corner then
        corner:Hide()
    end
    if dragon then
        dragon:Hide()
    end
    if label then
        label:Hide()
    end
    for _, figure in pairs(figures) do
        if figure.card == card then
            clearFigure(figure)
            figure.gone = true
            if not figure.tidying then
                figure.tidying = true
                C_Timer.After(0, figure.tidy)
            end
        end
    end
end

local function draw(card, parts, who)
    if who.kind ~= "unit" then
        return
    end
    local over = type(parts.icon) == "table" and parts.icon:GetParent()
    if over then
        drawCorner(card, over, who)
    end
    drawDragon(card, who)
end

guard = Tooltips.Add({
    field = "tooltipPortraitsError",
    label = "the portraits and the dragon",
    Start = start,
    Stop = stop,
    Begin = begin,
    Header = larger,
    Paint = function(card, parts, _, who)
        draw(card, parts, who)
    end,
    Example = draw,
})
