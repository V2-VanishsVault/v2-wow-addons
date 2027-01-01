-- A picture on DaylightUI's tooltip card (docs/plan/lustre-tooltips.md, ADR-0153): the class of a player, a dragon for
-- an elite, a rare or a boss, and the large icon of an item or a spell. It lies over the card's background, under
-- DaylightUI's wash of color and the words. Only on the style Rich: the others have no card.
--
-- DaylightUI calls our painter at the end of each new card. It does not call it for a card that is only a frame (the
-- game keeps the lines secret), so we also follow its Panel.Begin, which every new card starts with, and hide our
-- picture there. Without that hook an old picture could stay, so without it nothing starts.
--
--   ns.Tooltips.PICTURES           the classes with their pictures, in the page's order
--   ns.Tooltips.Status()           who draws, in one word: see there
--   ns.Tooltips.Example(card, x)   the picture on a card of the page: see there
--
-- Nothing is written onto a frame of the game or of DaylightUI. Off: no painter, no hook, no texture is seen. An error
-- does the same (ns.tooltipsError).
local _, ns = ...
if not ns.me then
    return
end

local API, me, DUI, Tints = ns.API, ns.me, ns.DUI, ns.Tints
local Tooltips = { ready = type(me.Paint) == "function" and type(me.Hook) == "function" }
ns.Tooltips = Tooltips

local MODULE = "Tooltip"
local CLAMP = "CLAMPTOBLACKADDITIVE"
local EDGE = ns.Texture("tooltip/edge", "png")
local DRAGON = ns.Texture("ornament-drake-round", "png")
local TALL = 150 -- half of DaylightUI's 300, when a card's width is secret; and the most for a square picture
local LEAST, MOST, START = 10, 30, 20 -- percent: how much of the picture covers the card
Tooltips.STRENGTHS = { 10, 15, 20, 25, 30 }

-- file: under Textures. square = true: it lies at the right end, as high as the picture would be. Lustre's circles
-- stand in until the nine pictures are made; those are twice as wide as high and fill the card's width.
Tooltips.PICTURES = {
    { class = "WARRIOR", label = "Warrior", file = "circles/warrior-swords", square = true },
    { class = "PALADIN", label = "Paladin", file = "circles/oathbound-knot", square = true },
    { class = "HUNTER", label = "Hunter", file = "circles/wildhunt-bows", square = true },
    { class = "ROGUE", label = "Rogue", file = "circles/rogue-daggers", square = true },
    { class = "PRIEST", label = "Priest", file = "circles/vesper-wings", square = true },
    { class = "SHAMAN", label = "Shaman", file = "circles/stormcall-bolts", square = true },
    { class = "MAGE", label = "Mage", file = "circles/astral-star", square = true },
    { class = "WARLOCK", label = "Warlock", file = "circles/warlock-hex-star", square = true },
    { class = "DRUID", label = "Druid", file = "circles/wildgrove-antler", square = true },
}
local BY_CLASS = {}
for _, picture in ipairs(Tooltips.PICTURES) do
    BY_CLASS[picture.class] = picture
end

-- The ranks with a dragon, by the game's word for them.
local GOLD, SILVER, RED = { 1, 0.867, 0.098 }, { 0.8, 0.84, 0.9 }, { 0.93, 0.25, 0.22 }
local RANKS = { elite = GOLD, worldboss = RED, rare = SILVER, rareelite = SILVER }

local layers = setmetatable({}, { __mode = "k" }) -- card -> its texture and two masks
local examples = setmetatable({}, { __mode = "k" }) -- the cards of the page: only the page says what is on them
local running, starting, refused = false, false, false
local hook, painter

local function get(key)
    return ns.Get("tooltips." .. key)
end

-- A word or a number the game tells us, or nil when it keeps it secret.
local function plain(value)
    if issecretvalue(value) then
        return nil
    end
    return value
end

-- ---------------------------------------------------------------------------------------------
-- The layer on a card
-- ---------------------------------------------------------------------------------------------

local function clear(card)
    local layer = layers[card]
    if layer then
        layer.art:Hide()
    end
end

local function newLayer(card)
    local layer = { art = card:CreateTexture(nil, "BACKGROUND", nil, 0) }
    -- Two of the same mask: one ends with the picture, one with the card. So a tall card has no line under the
    -- picture, and a low one has no picture at its cut corner.
    for _, name in ipairs({ "picture", "card" }) do
        local mask = card:CreateMaskTexture()
        mask:SetTexture(EDGE, CLAMP, CLAMP)
        layer.art:AddMaskTexture(mask)
        layer[name] = mask
    end
    layers[card] = layer
    return layer
end

-- How wide the card's border is, in its own units.
local function borderOf(card)
    local Pixel, Style = DUI.Pixel, DUI.Style
    local wide
    if type(Pixel) == "table" and type(Pixel.Px) == "function" then
        if type(Style) == "table" and type(Style.BorderPx) == "function" then
            wide = plain(Style.BorderPx(card))
            wide = type(wide) == "number" and plain(Pixel.Px(card, wide)) or nil
        end
    end
    return type(wide) == "number" and wide or 1
end

-- what: { file, square, color = { r, g, b } or nil for its own colors, crop = true for an icon of the game }.
local function show(card, what)
    local layer = layers[card] or newLayer(card)
    local art, inset = layer.art, borderOf(card)
    local width = plain(card:GetWidth())
    local high = type(width) == "number" and width > 0 and width / 2 or TALL
    if what.square then
        high = math.min(high, TALL)
    end
    for _, region in ipairs({ art, layer.picture, layer.card }) do
        region:ClearAllPoints()
        region:SetPoint("TOPRIGHT", card, "TOPRIGHT", -inset, -inset)
    end
    if what.square then
        art:SetSize(high, high)
    else
        art:SetPoint("TOPLEFT", card, "TOPLEFT", inset, -inset)
        art:SetHeight(high)
    end
    layer.picture:SetPoint("TOPLEFT", card, "TOPLEFT", inset, -inset)
    layer.picture:SetHeight(high)
    layer.card:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", inset, inset)

    art:SetTexture(what.file)
    if what.crop then
        art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    else
        art:SetTexCoord(0, 1, 0, 1)
    end
    local color = what.color
    art:SetDesaturated(color ~= nil)
    if color then
        art:SetVertexColor(color[1], color[2], color[3], 1)
    else
        art:SetVertexColor(1, 1, 1, 1)
    end
    local strength = get("strength")
    strength = type(strength) == "number" and math.max(LEAST, math.min(MOST, strength)) or START
    art:SetAlpha(strength / 100) -- last: a color sets it too
    art:Show()
end

-- ---------------------------------------------------------------------------------------------
-- What goes on a card
-- ---------------------------------------------------------------------------------------------

local function colorFor(class)
    local word = get("color")
    if word == "own" then
        return nil
    elseif word == "accent" then
        -- One color, the middle of a gradient: a texture with a gradient turns gray when its alpha is set (ADR-0167).
        return { Tints.At(Tints.Accent(), 0.5) }
    end
    return { API.ClassColor(class) }
end

local function classPicture(class)
    class = plain(class)
    local picture = class and BY_CLASS[class]
    return picture
        and { file = ns.Texture(picture.file, "png"), square = picture.square, color = colorFor(picture.class) }
end

local function icon(file)
    file = plain(file)
    return file and { file = file, square = true, crop = true }
end

-- info is DaylightUI's: { kind, unit, link, spellID }. Any of the game's answers may be secret or missing.
local function pick(info)
    local kind, unit = info.kind, plain(info.unit)
    if kind == "unit" and type(unit) == "string" then
        local player = UnitIsPlayer(unit)
        if issecretvalue(player) then
            return nil
        elseif player then
            return get("picture") == true and classPicture((UnitClassBase(unit))) or nil
        elseif get("dragon") == true then
            local rank = plain(UnitClassification(unit))
            local color = rank and RANKS[rank]
            return color and { file = DRAGON, square = true, color = color }
        end
    elseif get("icon") == true then
        local link, spell = plain(info.link), plain(info.spellID)
        if kind == "item" and link then
            return icon(C_Item.GetItemIconByID(link))
        elseif kind == "spell" and spell then
            return icon((C_Spell.GetSpellTexture(spell)))
        end
    end
end

-- After DaylightUI laid out a card. It also runs once for every card there is when a painter starts, with what the card
-- showed last or nothing: the next tooltip comes soon enough. The same comes when another plugin's painter stops. To
-- DaylightUI the page's example is a card like any other, so without the first line that took its picture off.
local function paint(card, _, info)
    if examples[card] then
        return
    end
    clear(card)
    local what = not starting and type(info) == "table" and pick(info)
    if what then
        show(card, what)
    end
end

-- ---------------------------------------------------------------------------------------------
-- On and off
-- ---------------------------------------------------------------------------------------------

local function stop()
    running, starting = false, false
    local oldHook, oldPainter = hook, painter
    hook, painter = nil, nil
    for card in pairs(layers) do
        clear(card)
    end
    if oldHook then
        me.Unhook(oldHook)
    end
    if oldPainter then
        API.Off(oldPainter)
    end
end
local guard = ns.Guard("tooltipsError", stop)

local function richPanel()
    local Panel = ns.Internal(MODULE, "RichPanel")
    return Panel and type(Panel.Begin) == "function" and Panel or nil
end

local function start()
    local Panel = richPanel()
    if not Panel then
        return
    end
    local handle = me.Hook(Panel, "Begin", guard(clear))
    if type(handle) ~= "table" then
        refused = true
        return
    end
    hook, running, starting = handle, true, true
    handle = me.Paint("tooltip", guard(paint))
    starting = false
    if type(handle) ~= "table" then
        refused = true
        stop()
        return
    end
    painter = handle
end

local refresh = guard(function()
    local wanted = Tooltips.ready and get("on") == true and API.TooltipStyle() == "rich"
    if wanted ~= running then
        if wanted then
            start()
        else
            stop()
        end
        -- DaylightUI hides every card of a painter that stops, the page's example too. After a fight this comes long
        -- after the click, so nothing else would draw it again. Without an open page it does nothing.
        API.RefreshOptions()
    end
end)

--- Who draws the tooltips, and so whether our picture can show:
---   "rich"     it can
---   "simple"   DaylightUI, in its style Simple or Very simple
---   "pretty"   the AddOn PrettyTooltip
---   "aurora"   the AddOn Aurora, with DaylightUI's tooltips switched off
---   "off"      DaylightUI's tooltips are off
---   "unknown"  DaylightUI, but not as we know it
---   "error"    an error stopped us
function Tooltips.Status()
    if ns.tooltipsError then
        return "error"
    elseif type(API.TooltipStyle) ~= "function" then
        return "unknown"
    end
    local style = API.TooltipStyle()
    if style == "rich" then
        return Tooltips.ready and not refused and richPanel() and "rich" or "unknown"
    elseif style then
        return "simple"
    elseif C_AddOns.IsAddOnLoaded("PrettyTooltip") then
        return "pretty"
    elseif C_AddOns.IsAddOnLoaded("DaylightAurora") and not C_AddOns.IsAddOnLoaded("DaylightUI_Tooltip") then
        return "aurora"
    end
    return "off"
end

--- Draws on a card of the page, with the code of the game's cards. made = what the made-up card is about: { class = },
--- { rank = } (a word of RANKS) or { icon = }, or nil for a card without a picture. The page looks at the switches.
function Tooltips.Example(card, made)
    examples[card] = true
    clear(card)
    local what
    if made and made.class then
        what = classPicture(made.class)
    elseif made and made.rank then
        what = { file = DRAGON, square = true, color = RANKS[made.rank] }
    elseif made then
        what = icon(made.icon)
    end
    if what then
        show(card, what)
    end
end

ns.OnSetting("tooltips.on", refresh)
me.On("Login", refresh)
me.On("StyleChanged", refresh) -- another profile
me.On("TooltipStyleChanged", refresh)
