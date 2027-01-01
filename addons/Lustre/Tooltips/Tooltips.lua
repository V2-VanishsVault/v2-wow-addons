-- What Lustre adds to DaylightUI's tooltip card (docs/plan/lustre-tooltips.md, ADR-0153). DaylightUI keeps drawing the
-- card; each thing of ours on it is a piece. This file has what they share: the one painter, the one hook on a new
-- card, what is known about the one shown, and portraits that come late. It also has the first piece, the picture
-- behind the text: a player's class or portrait, a creature's portrait, the gold ! of a quest, the large icon of an
-- item, a spell or an object. Only on the style Rich: the others have no card.
--
-- DaylightUI calls our painter at the end of each new card. It does not call it for a card that is only a frame (the
-- game keeps the lines secret), so we also follow its Panel.Begin, which every new card starts with. Without that hook
-- something old could stay, so without it nothing starts.
--
-- A PIECE: local guard = ns.Tooltips.Add({ ... }), at file load. They run in the order of the .toc. Every function is
-- optional, and each runs through the piece's own guard: after its first error the piece stops until a reload, the
-- others go on.
--   field = "tooltipBarsError"   its own field in ns for the error
--   label = "the bars"           its name in "... stopped after an error"
--   Start(Panel)      the look goes on. Panel is DaylightUI's RichPanel, an internal: check the type of what you use
--   Stop()            undo everything, on all cards, also after half a Start, without one, and twice
--   Begin(card)       a card is new, or about to be painted again: hide what is yours on it. It can run more than once
--                     for one tooltip, also when card.items is already filled. Make no table or function here
--   Paint(card, parts, info, who)   the card is laid out: draw. Always after a Begin. info is DaylightUI's
--   Example(card, parts, who)       the same for the card on our page, also while the look is not running
--   Header(card, spec), Bar(card, spec)   a changed copy of DaylightUI's words, or nil: for Words. The wrap is its own
-- guard(fn) is for hooks, timers, events and ns.OnSetting of the piece. It answers nothing, so a me.Wrap needs ns.Try.
--
-- who: what the card is about, made anew for each paint, so it can be kept. nil = the game does not say, or keeps it
-- secret. On the page it is made up, with the same fields.
--   kind     "unit", "item", "spell" or "other"
--   unit     a unit word, maybe "mouseover", soon someone else: ask Tooltips.Same in all that comes late
--   guid     to tell two units apart
--   player   true or false. nil: draw nothing that depends on it
--   self, friend   true or false
--   look     "player" or "target": whose unit frame the bars follow. You and friendly players, or everyone else
--   class    of a player, "MAGE"
--   rank     of a creature: "boss", "rare" (a rare elite too) or "elite". Tooltips.RANKS has their colors
--   face     only on the page: a file that stands in for the portrait of a made-up creature
--   object   true for a thing in the world: a herb, a chest, a mailbox
--   quest    true when the card tells of a quest. A creature or an item can have it too
--   icon     of an object, by what it asks of you. On the page also that of a made-up item or spell
--
--   ns.Tooltips.PICTURES           the classes with their pictures, in the page's order
--   ns.Tooltips.Status(), Broken() who draws, and which pieces stopped: see there
--   ns.Tooltips.Running()          whether the look is on and working
--   ns.Tooltips.Own(card, who), Example(card)   a card of the page: see there
--   ns.Tooltips.Place(card)        "game", "page" or nil, for hooks that DaylightUI's own example cards reach too
--   ns.Tooltips.Made(card)         the who of a card of the page
--   ns.Tooltips.Thing(card)        what the game says of an object or a quest, before the card is painted: see there
--   ns.Tooltips.Serial(card), Same(card, serial)   whether a card still shows the same thing
--   ns.Tooltips.Face(card, texture, unit)          a unit's portrait on a texture of ours
--   ns.Tooltips.Number(key, least, most), Border(card)
--   ns.Tooltips.Words(card, call, spec)            the words for a "Header" or a "Bar" with our changes: for the page
--                                                  while the look does not run, and so nothing is wrapped
--
-- Nothing is written onto a frame of the game or of DaylightUI. Off: no painter, no hook, and nothing is seen.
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
local EDGE_CLEAR = 1 / 3 -- this much of that mask is clear, from its left end
local CLEAR_OF = 6 -- times a picture's size: then it lies in the full part of that mask, its upper right
local LOW = 60 -- how high a picture that must fit is, when the card's height is secret
local TALL = 150 -- half of DaylightUI's 300, when a card's width is secret; and the most for a square picture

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

--- The colors of the ranks with a dragon.
Tooltips.RANKS = { boss = { 0.93, 0.25, 0.22 }, rare = { 0.8, 0.84, 0.9 }, elite = { 1, 0.867, 0.098 } }

--- The gold of a quest: its ! and the edge of its icon.
Tooltips.QUEST = { 1, 0.78, 0.2 }

local WEAK = { __mode = "k" }
local pieces = {}
local live = {} -- piece -> true between its Start and its Stop
local serials = setmetatable({}, WEAK) -- card -> how many times it began
local told = setmetatable({}, WEAK) -- a card -> what Tooltips.Thing said last: { title, object, quest, icon }
local painted = setmetatable({}, WEAK) -- a card with a paint since it began -> that GUID, or true
local examples = setmetatable({}, WEAK) -- the cards of the page -> their who, or false for a card that stays plain
local running, starting, refused = false, false, false
local hook, painter, portraitHook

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

--- One of our numbers, within its range also after damaged settings.
function Tooltips.Number(key, least, most)
    local value = get(key)
    if type(value) ~= "number" or value ~= value then
        value = ns.Default("tooltips." .. key)
    end
    return math.max(least, math.min(most, value))
end

--- How wide the card's border is, in its own units.
function Tooltips.Border(card)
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

--- A number that changes whenever the card may show something else. Keep it, and ask Same in what comes later.
function Tooltips.Serial(card)
    return serials[card] or 0
end

function Tooltips.Same(card, serial)
    return Tooltips.Serial(card) == serial and card:IsShown()
end

--- Whose card it is: "page" = ours, on the Tooltips page; "game" = a tooltip's; nil = one of DaylightUI's examples.
function Tooltips.Place(card)
    if examples[card] ~= nil then
        return "page"
    end
    local tip = card.tip
    if type(tip) == "table" and type(tip.IsObjectType) == "function" and tip:IsObjectType("GameTooltip") then
        return "game"
    end
end

function Tooltips.Made(card)
    return examples[card] or nil
end

function Tooltips.Running()
    return running
end

-- ---------------------------------------------------------------------------------------------
-- Portraits
-- ---------------------------------------------------------------------------------------------

-- The game draws a portrait only once the unit's model is loaded, and does not always say when. So it is asked for
-- again after these seconds, and whenever DaylightUI draws its own again.
local AGAIN = { 0.1, 0.3, 1, 2.5 }
local faces = setmetatable({}, WEAK) -- card -> { unit, guid, count, step, waiting, and the textures at 1, 2 ... }

local function dropFaces(card)
    local face = faces[card]
    if face then
        for i = 1, face.count do
            face[i] = nil
        end
        face.count, face.unit, face.guid = 0, nil, nil
    end
end

local faceGuard = ns.Guard("tooltipFacesError", function()
    for card in pairs(faces) do
        dropFaces(card)
    end
end)

-- "mouseover" can be someone else by now. Two secret names cannot be told apart, but a new unit is also a new card.
local function drawFaces(card)
    local face = faces[card]
    if not face or face.count == 0 or not card:IsShown() or plain(UnitExists(face.unit)) ~= true then
        return
    elseif plain((UnitGUID(face.unit))) ~= face.guid then
        return
    end
    for i = 1, face.count do
        SetPortraitTexture(face[i], face.unit, true)
    end
end

local function wait(face)
    local seconds = AGAIN[face.step]
    if seconds and face.count > 0 and not face.waiting then
        face.step, face.waiting = face.step + 1, true
        C_Timer.After(seconds, face.again)
    end
end

--- Draws the unit's portrait, square, on a texture of ours on that card, and again while it may still be loading. It
--- ends by itself when the card begins anew. One unit for each card. Set the color, the cut and the alpha yourself.
function Tooltips.Face(card, texture, unit)
    local face = faces[card]
    if not face then
        face = { count = 0 }
        faces[card] = face
        face.again = faceGuard(function()
            face.waiting = false
            drawFaces(card)
            wait(face)
        end)
    end
    texture:SetTexture(nil) -- or the last one shows until this one is there
    SetPortraitTexture(texture, unit, true)
    face.unit, face.guid = unit, plain((UnitGUID(unit)))
    face.count, face.step = face.count + 1, 1
    face[face.count] = texture
    wait(face)
end

-- After DaylightUI's own. It runs for every unit around, and only = the one whose portrait came, or nil.
local redrawn = faceGuard(function(card, only)
    local face = card and faces[card]
    if not face or face.count == 0 then
        return
    end
    only = plain(only)
    if type(only) == "string" and only ~= face.unit and plain((UnitIsUnit(only, face.unit))) == false then
        return
    end
    drawFaces(card)
end)

-- ---------------------------------------------------------------------------------------------
-- The pieces
-- ---------------------------------------------------------------------------------------------

local function halt(piece)
    live[piece] = nil
    if piece.Stop then
        ns.Try(piece.Stop)
    end
end

--- See the top.
function Tooltips.Add(piece)
    local guard = ns.Guard(piece.field, function()
        halt(piece)
    end)
    local run = { piece = piece }
    for _, name in ipairs({ "Start", "Begin", "Paint", "Example" }) do
        run[name] = piece[name] and guard(piece[name]) or nil
    end
    pieces[#pieces + 1] = run
    return guard
end

--- The names of the pieces that stopped after an error.
function Tooltips.Broken()
    local names = {}
    for _, run in ipairs(pieces) do
        if ns[run.piece.field] then
            names[#names + 1] = run.piece.label
        end
    end
    return names
end

local function begin(card)
    serials[card] = (serials[card] or 0) + 1
    painted[card] = nil
    dropFaces(card)
    for _, run in ipairs(pieces) do
        if run.Begin then
            run.Begin(card)
        end
    end
end

local function yes(value)
    value = plain(value)
    if value == nil then
        return nil
    end
    return value == true
end

local function rankOf(unit)
    local word = plain(UnitClassification(unit))
    if word == "worldboss" or yes(UnitIsBossMob(unit)) then
        return "boss"
    elseif word == "rare" or word == "rareelite" then
        return "rare"
    end
    return word == "elite" and "elite" or nil
end

-- The game gives an object no icon. What gathers or opens it tells which one fits: id = the skill, and its icon.
-- GEAR is what the game's own pointer shows over a thing you can use.
local ICONS = "Interface\\Icons\\"
local GEAR = ICONS .. "INV_Misc_Gear_01"
local SKILLS = {
    { id = 182, icon = ICONS .. "Trade_Herbalism" },
    { id = 186, icon = ICONS .. "Trade_Mining" },
    { id = 356, icon = ICONS .. "Trade_Fishing" },
    { id = 633, icon = ICONS .. "INV_Misc_Key_03" }, -- lockpicking
}
Tooltips.OBJECTS = { herb = SKILLS[1].icon, gear = GEAR }

-- The skill's name in the player's language, or nil while the game does not tell.
local function skillName(skill)
    if not skill.name then
        local ask = C_TradeSkillUI and C_TradeSkillUI.GetProfessionInfoBySkillLineID
        local about = ask and plain(ask(skill.id))
        local name = type(about) == "table" and plain(about.professionName)
        skill.name = type(name) == "string" and name ~= "" and name or nil
    end
    return skill.name
end

local function kindOf(enum, name, number)
    local list = Enum and Enum[enum]
    return list and list[name] or number
end

local function titleOf(tip)
    local line = type(tip.GetLeftLine) == "function" and tip:GetLeftLine(1)
    local text = line and plain(line:GetText())
    return type(text) == "string" and text or nil
end

--- What the game's own data says: { object = true, icon } for an object, quest = true when a line of it is a quest's.
--- Only the game marks its lines so. A tooltip that an AddOn or the map writes as plain text has no marks.
function Tooltips.Thing(card)
    local thing, tip = {}, card.tip
    -- DaylightUI's example on its own page is a card on a plain frame.
    if type(tip) ~= "table" or not tip:IsObjectType("GameTooltip") or not tip.GetPrimaryTooltipData then
        return thing
    end
    local data = plain(tip:GetPrimaryTooltipData())
    if type(data) ~= "table" then
        -- The game drops its data before an object's tooltip fades, and DaylightUI may lay out the card once more then.
        local was = told[card]
        if was and was.title and was.title == titleOf(tip) then
            thing.object, thing.quest, thing.icon = was.object, was.quest, was.icon
        end
        return thing
    end
    local kind, lines = plain(data.type), plain(data.lines)
    thing.object = kind ~= nil and kind == kindOf("TooltipDataType", "Object", 4) or nil
    thing.quest = kind ~= nil and kind == kindOf("TooltipDataType", "Quest", 23) or nil
    local title = kindOf("TooltipDataLineType", "QuestTitle", 17)
    local objective = kindOf("TooltipDataLineType", "QuestObjective", 8)
    local player = kindOf("TooltipDataLineType", "QuestPlayer", 18)
    for i, line in ipairs(type(lines) == "table" and lines or {}) do
        line = plain(line)
        local word = type(line) == "table" and plain(line.type)
        local quests = word and (word == title or word == objective or word == player)
        if quests and word ~= player then
            thing.quest = true
        end
        -- A quest may have the name of a skill in its words: those lines say nothing of what the object needs.
        local asks = thing.object and not thing.icon and i > 1 and not quests and type(line) == "table"
        local text = asks and plain(line.leftText)
        if type(text) == "string" then
            for _, skill in ipairs(SKILLS) do
                local name = skillName(skill)
                if name and string.find(text, name, 1, true) then
                    thing.icon = skill.icon
                end
            end
        end
    end
    thing.icon = thing.object and (thing.icon or GEAR) or nil
    told[card] = { title = titleOf(tip), object = thing.object, quest = thing.quest, icon = thing.icon }
    return thing
end

-- info is DaylightUI's: { kind, unit, link, spellID }. Any of the game's answers may be secret or missing.
local function read(card, info)
    local who = Tooltips.Thing(card)
    who.kind = plain(info.kind)
    local unit = plain(info.unit)
    if who.kind ~= "unit" or type(unit) ~= "string" then
        return who
    end
    who.unit, who.guid = unit, plain((UnitGUID(unit)))
    who.player = yes(UnitIsPlayer(unit))
    who.self = unit == "player" or yes((UnitIsUnit(unit, "player")))
    who.friend = who.self or yes(UnitIsFriend("player", unit))
    who.look = who.player and who.friend and "player" or "target"
    if who.player then
        who.class = plain((UnitClassBase(unit)))
    elseif who.player == false then
        who.rank = rankOf(unit)
    end
    return who
end

-- Whether the card's unit is gone or another by now. "mouseover" often is, when a card that is still seen or fading is
-- painted again (see paint).
local function left(card, info)
    local unit = plain(info.unit)
    if type(unit) ~= "string" then
        return false
    elseif plain(UnitExists(unit)) == false then
        return true
    end
    local was, now = painted[card], plain((UnitGUID(unit)))
    return type(was) == "string" and now ~= nil and now ~= was
end

-- After DaylightUI laid out a card. It also runs once for every card there is when a painter starts, with what the card
-- showed last or nothing: the next tooltip comes soon enough. The same comes when another plugin's painter stops. To
-- DaylightUI the page's example is a card like any other, so without the first line that took everything off it. A card
-- whose unit has left keeps what it shows.
local function paint(card, parts, info)
    if examples[card] ~= nil or type(info) == "table" and left(card, info) then
        return
    elseif painted[card] then
        begin(card)
    end
    if starting or type(info) ~= "table" then
        return
    end
    local who = read(card, info)
    painted[card] = who.guid or true
    for _, run in ipairs(pieces) do
        if run.Paint and live[run.piece] then
            run.Paint(card, parts, info, who)
        end
    end
end

-- ---------------------------------------------------------------------------------------------
-- The picture behind the text
-- ---------------------------------------------------------------------------------------------

local layers = setmetatable({}, WEAK) -- card -> its texture and two masks

local function clear(card)
    local layer = layers[card]
    if layer then
        layer.art:Hide()
    end
end

local function newLayer(card)
    local layer = { art = card:CreateTexture(nil, "BACKGROUND", nil, 0) }
    -- Two of the same mask: one ends with the picture, one with the card. So a tall card has no line under the
    -- picture, and a low one has no picture at its cut corner. A texture takes three at most.
    for _, name in ipairs({ "picture", "card" }) do
        local mask = card:CreateMaskTexture()
        mask:SetTexture(EDGE, CLAMP, CLAMP)
        layer.art:AddMaskTexture(mask)
        layer[name] = mask
    end
    layers[card] = layer
    return layer
end

-- what: { file or unit, square, color = { r, g, b } or nil for its own colors, crop = true for an icon of the game,
-- whole = true for a picture that is not clear around itself, free = true for one that no edge may fade: it fits into
-- the card }.
local function show(card, what)
    local opacity = Tooltips.Number("opacity", 0, 1)
    if opacity == 0 then
        return
    end
    local layer = layers[card] or newLayer(card)
    local art, inset = layer.art, Tooltips.Border(card)
    local width = plain(card:GetWidth())
    width = type(width) == "number" and width > 0 and width or nil
    local high = width and width / 2 or TALL
    if what.square then
        high = math.min(high, TALL) * Tooltips.Number("pictureSize", 0.6, 1.4)
    end
    if what.free then
        local tall = plain(card:GetHeight())
        high = math.min(high, type(tall) == "number" and tall > 2 * inset and tall - 2 * inset or LOW)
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
    if what.whole then -- the mask is clear up to the picture's left end, or that would be a hard line
        layer.picture:SetWidth(high / (1 - EDGE_CLEAR))
    else
        layer.picture:SetPoint("TOPLEFT", card, "TOPLEFT", inset, -inset)
    end
    layer.picture:SetHeight(high)
    layer.card:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", inset, inset)
    if what.free then -- both masks so large that only their full part is over the picture
        for _, mask in ipairs({ layer.picture, layer.card }) do
            mask:ClearAllPoints()
            mask:SetPoint("TOPRIGHT", card, "TOPRIGHT", -inset, -inset)
            mask:SetSize(high * CLEAR_OF, high * CLEAR_OF)
        end
    end

    if what.unit then
        Tooltips.Face(card, art, what.unit)
    else
        art:SetTexture(what.file)
    end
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
    art:SetAlpha(opacity) -- last: a color sets it too
    art:Show()
end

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
    local picture = class and BY_CLASS[class]
    return picture
        and { file = ns.Texture(picture.file, "png"), square = picture.square, color = colorFor(picture.class) }
end

local function icon(file)
    file = plain(file)
    return file and { file = file, square = true, crop = true, whole = true }
end

local function portrait(who)
    if who.unit then
        return { unit = who.unit, square = true, whole = true }
    end
    return icon(who.face)
end

-- A spell has the icon DaylightUI put on its card. Not by info.spellID: for a macro that is the number of the macro.
local function iconOf(info, parts)
    local link = plain(info.link)
    if info.kind == "item" and link then
        return C_Item.GetItemIconByID(link)
    elseif info.kind == "spell" and parts.icon then
        return parts.icon:GetTexture()
    end
end

local function questMark(who)
    return who.quest
        and get("quest") == true
        and { file = ns.Texture("tooltip/quest", "png"), square = true, free = true }
end

local function pick(who, info, parts)
    if who.player then
        if get("picture") ~= true then
            return nil
        elseif get("playerPicture") == "face" and who.unit and plain(UnitIsVisible(who.unit)) ~= false then
            return portrait(who)
        end
        return classPicture(who.class) -- also for a player too far away to have a face
    elseif who.player == false then
        local which = get("creaturePicture")
        return (which == "all" or which == "ranks" and who.rank) and portrait(who) or questMark(who)
    end
    local own = who.object and get("objects") == true or who.kind == "item" or who.kind == "spell"
    return questMark(who) or own and get("icon") == true and icon(who.icon or info and iconOf(info, parts))
end

local function drawPicture(card, who, info, parts)
    local what = pick(who, info, parts)
    if what then
        show(card, what)
    end
end

Tooltips.Add({
    field = "tooltipPictureError",
    label = "the picture behind the text",
    Stop = function()
        for card in pairs(layers) do
            clear(card)
        end
    end,
    Begin = clear,
    Paint = function(card, parts, info, who)
        drawPicture(card, who, info, parts)
    end,
    Example = function(card, _, who)
        drawPicture(card, who)
    end,
})

-- ---------------------------------------------------------------------------------------------
-- On and off
-- ---------------------------------------------------------------------------------------------

local function stop()
    running, starting = false, false
    local oldHook, oldPainter, oldPortraits = hook, painter, portraitHook
    hook, painter, portraitHook = nil, nil, nil
    for card in pairs(faces) do
        dropFaces(card)
    end
    for _, run in ipairs(pieces) do
        halt(run.piece)
    end
    for _, handle in ipairs({ oldHook or false, oldPortraits or false }) do
        if handle then
            me.Unhook(handle)
        end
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
    local handle = me.Hook(Panel, "Begin", guard(begin))
    if type(handle) ~= "table" then
        refused = true
        return
    end
    hook, running, starting = handle, true, true
    if type(Panel.RedrawPortrait) == "function" then
        handle = me.Hook(Panel, "RedrawPortrait", redrawn)
        portraitHook = type(handle) == "table" and handle or nil -- without it a portrait only comes a little later
    end
    for _, run in ipairs(pieces) do
        if not ns[run.piece.field] then
            live[run.piece] = true
            if run.Start then
                run.Start(Panel)
            end
        end
    end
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
---   "error"    an error stopped all of it; for one piece see Broken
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

--- A card of the page. Call it before you fill the card: from then on no paint of DaylightUI's touches it. who = what
--- the made-up card is about, with the fields at the top, or nil for DaylightUI's own card without anything of ours.
function Tooltips.Own(card, who)
    examples[card] = who or false
    begin(card)
end

--- Draws every piece on that card, after it is laid out. Each piece asks the player's settings itself.
function Tooltips.Example(card)
    local who = examples[card]
    if not who then
        return
    end
    local Panel, parts = richPanel(), nil
    if Panel and type(Panel.Parts) == "function" then
        local ok, found = ns.Try(Panel.Parts, card)
        parts = ok and found
    end
    parts = type(parts) == "table" and parts or { panel = card }
    for _, run in ipairs(pieces) do
        if run.Example then
            run.Example(card, parts, who)
        end
    end
end

--- See the top.
function Tooltips.Words(card, call, spec)
    for _, run in ipairs(pieces) do
        local change = run.piece[call]
        spec = change and not ns[run.piece.field] and change(card, spec) or spec
    end
    return spec
end

ns.OnSetting("tooltips.on", refresh)
me.On("Login", refresh)
me.On("StyleChanged", refresh) -- another profile
me.On("TooltipStyleChanged", refresh)
