-- A piece of Lustre's tooltips (the top of Tooltips.lua says what that is): the card itself. No colored line along the
-- top, round corners, and the colors of the words.
--
-- The line and the cut corner are settings of DaylightUI's, held off while our look is on (me.Override: never saved).
-- Each has a hold of its own. Who changes DaylightUI's own row takes that setting back, until they change our row or
-- turn our look on again. We never take or let go of a hold inside a change of a setting: always a frame later.
--
-- DaylightUI makes its card with corners of 0 pixels and rounds everything else by the same number, so we only give it
-- another one. Its border, its shadow and the small pieces over the inner corners follow. It limits the curve itself:
-- to about 3.4 times the thickness of the border, and by the size of the card. So the corners are laid out after each
-- Panel.Cut, when a card has its new size, and only when something about them changed.
--
-- The words get their color after DaylightUI gave them theirs, which it does for every card anew. So nothing is put
-- back. Capitals change the width, so they go in before the card is laid out.
--
--   ns.Tooltips.Overruled(key)   why our row has no say: "player" = the player changed DaylightUI's own row, "plugin" =
--                                another plugin holds it, nil = it has. key: "topLine" or "corners"
--   ns.Tooltips.TakeBack(key)    our row has its say again, from the next frame on
local _, ns = ...
if not ns.me or not ns.Tooltips then
    return
end

local API, me, DUI, Tints, Tooltips = ns.API, ns.me, ns.DUI, ns.Tints, ns.Tooltips
local MODULE = "Tooltip"
local HELD = { topLine = "cardLight", corners = "cardCut" } -- our row -> the setting of DaylightUI's it holds off
local SMALL = { "sub", "cap", "tail", "caption" } -- the small texts of an item on the card, and the words in its tags
local NAMED = { unit = true, mob = true } -- the cards of players and creatures: an item's name shows its quality

local WEAK = { __mode = "k" }
local live, rounds = false, false -- between Start and Stop; and the corners can be done
local hooks = {}
local holds, overruled = {}, {} -- by our row
local asked = false
local shapes = setmetatable({}, WEAK) -- card -> { own = its corner before ours, px, round, room = what was laid out }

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
-- The two holds
-- ---------------------------------------------------------------------------------------------

local function wanted(key)
    if not live or overruled[key] then
        return false
    elseif key == "topLine" then
        return get("topLine") ~= true
    end
    return rounds and Tooltips.Number("corners", 0, 24) > 0
end

local function settle()
    asked = false
    local changed = false
    for key, path in pairs(HELD) do
        local want, handle = wanted(key), holds[key]
        if handle and not want then
            holds[key], changed = nil, true -- first: letting go changes the setting
            API.Off(handle)
        elseif want and not handle then
            handle = me.Override(MODULE, path, false)
            if type(handle) == "table" then
                holds[key] = handle
            else
                overruled[key] = "plugin" -- DaylightUI said so in chat: do not ask at every step of a slider
            end
            changed = true
        end
    end
    if changed then
        API.RefreshOptions() -- an open page drew its example before this
    end
end

local function later()
    if not asked then
        asked = true
        C_Timer.After(0, function()
            ns.Try(settle) -- not under the guard: after an error the holds still have to go
        end)
    end
end

function Tooltips.Overruled(key)
    return live and overruled[key] or nil
end

function Tooltips.TakeBack(key)
    overruled[key] = nil
    later()
end

-- DaylightUI has dropped our hold by now, or is about to. Nothing is let go in here.
me.On("SettingChanged", function(scope, path, _, source)
    if scope ~= MODULE or source == "hold" then
        return
    end
    for key, name in pairs(HELD) do
        if name == path and holds[key] then
            holds[key], overruled[key] = nil, "player"
            later()
            C_Timer.After(0, API.RefreshOptions)
        end
    end
end)

for key in pairs(HELD) do
    ns.OnSetting("tooltips." .. key, function()
        if live then
            if overruled[key] == "player" then
                overruled[key] = nil
            end
            later()
        end
    end)
end

-- ---------------------------------------------------------------------------------------------
-- The corners
-- ---------------------------------------------------------------------------------------------

-- The pieces over the inner corners must lie over the card, where the wash and our picture are.
local function lift(card, up)
    local over = card.shell and card.shell.over
    if over then
        over:SetFrameLevel(card:GetFrameLevel() + (up and 1 or 0))
    end
end

-- The number DaylightUI's limits by the size of a card go by: its short side, or "room" when it is long enough not to
-- matter (the inner curve takes a quarter of it at most).
local function shortSide(card, room)
    local w, h = plain(card:GetWidth()), plain(card:GetHeight())
    if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then
        return room
    end
    return math.min(w, h, room)
end

-- px: 0 puts DaylightUI's own corner back.
local function shape(card, px)
    local shell, was = card.shell, shapes[card]
    if type(shell) ~= "table" or type(shell.opts) ~= "table" or px == 0 and not (was and was.px) then
        return
    elseif px == 0 then
        was.px = nil
        shell.opts.cornerPx = was.own
        lift(card, false)
        DUI.Style.LayoutShell(shell)
        return
    end
    if not was then
        was = {}
        shapes[card] = was
    end
    if not was.px then
        was.own = shell.opts.cornerPx
    end
    local round = DUI.Pixel.Px(shell, px)
    local room = shortSide(card, 4 * round)
    if was.px ~= px or was.round ~= round or was.room ~= room then
        was.px, was.round, was.room = px, round, room
        shell.opts.cornerPx = px
        DUI.Style.LayoutShell(shell)
    end
    lift(card, true)
end

local function isRound(card)
    local was = shapes[card]
    return was ~= nil and was.px ~= nil
end

-- After DaylightUI gave a card its size and its cut, on a card that is only a frame too.
local function round(card)
    local stays = Tooltips.Place(card) == "page" and not Tooltips.Made(card)
    shape(card, holds.corners and not stays and Tooltips.Number("corners", 0, 24) or 0)
end

-- DaylightUI's wash behind the name reaches the outer edge of the card, past a round corner. It is laid out anew each
-- time, so this is done once for each.
local function tuckWash(card)
    local left, right = card.wash and card.wash[1], card.wash and card.wash[2]
    if not (isRound(card) and left and right and left:IsShown()) then
        return
    end
    local inset = Tooltips.Border(card)
    local last = left:GetNumPoints() > 1 and left or right -- an item's wash is one piece, the others are two
    left:SetPoint("TOPLEFT", card, "TOPLEFT", inset, -inset)
    last:SetPoint("TOPRIGHT", card, "TOPRIGHT", -inset, -inset)
    for _, texture in ipairs({ left, right }) do
        local high = plain(texture:GetHeight())
        if type(high) == "number" and high > 2 * inset then
            texture:SetHeight(high - inset)
        end
    end
end

-- The same for DaylightUI's line along the top, when the player keeps it: it ends where the corners begin.
local function tuckLine(card)
    local left, right = card.light and card.light[1], card.light and card.light[2]
    if not (isRound(card) and left and right and left:IsShown()) then
        return
    end
    local one = DUI.Pixel.Px(card, 1)
    local curve = type(card.shell.radius) == "number" and card.shell.radius or shapes[card].round
    for _, region in ipairs({ left, card.track or nil }) do
        region:SetPoint("TOPLEFT", card, "TOPLEFT", curve, -one)
    end
    for _, region in ipairs({ right:IsShown() and right or left, card.track or nil }) do
        region:SetPoint("TOPRIGHT", card, "TOPRIGHT", -curve, -one)
    end
end

-- ---------------------------------------------------------------------------------------------
-- The words
-- ---------------------------------------------------------------------------------------------

local function reactionColor(who)
    local reaction
    if who.unit then
        reaction = plain((UnitReaction(who.unit, "player")))
    else
        reaction = who.friend and 5 or 2 -- made up, on the page
    end
    if type(reaction) == "number" and type(DUI.Style.ReactionColor) == "function" then
        return DUI.Style.ReactionColor(reaction)
    end
end

-- The color picked for "name", "label", "value" or "small", or nothing for DaylightUI's own.
local function colorOf(part, who)
    local word = get(part .. "Color")
    if word == "accent" then
        return Tints.At(Tints.Accent(), 0.5)
    elseif word == "own" then
        local tint = get(part .. "Tint")
        if type(tint) == "table" and type(tint[1]) == "number" then
            return tint[1], tint[2] or 1, tint[3] or 1
        end
    elseif word == "class" and part == "name" then
        if who.player and who.class then
            return API.ClassColor(who.class)
        elseif who.player == false then
            return reactionColor(who)
        end
    end
end

-- A player's last name has a color inside the text, which would win over ours. Those codes take no room, so the
-- measured width stays right.
local function bare(text)
    text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|cn[^:|]*:", "")
    return (string.gsub(text, "|r", ""))
end

local function tint(text, r, g, b)
    if type(text) == "table" and r then
        text:SetTextColor(r, g, b, 1)
    end
end

local function tintTags(tags, r, g, b)
    for _, tag in ipairs(r and type(tags) == "table" and tags or {}) do
        tint(tag.text, r, g, b)
    end
end

local function tintName(title, r, g, b)
    if not (r and title) then
        return
    end
    local said = title:GetText()
    if not issecretvalue(said) and type(said) == "string" and string.find(said, "|c", 1, true) then
        title:SetText(bare(said))
    end
    tint(title, r, g, b)
end

local function tintWords(card, who)
    if type(card.items) ~= "table" then
        return
    end
    local lr, lg, lb = colorOf("label", who)
    local vr, vg, vb = colorOf("value", who)
    local r, g, b = colorOf("small", who)
    local nameless = who.kind == "unit"
    for _, item in ipairs(card.items) do
        if item.kind == "header" and nameless then
            nameless = false -- the first header has the name
            tintName(item.title, colorOf("name", who))
        elseif item.kind == "row" then
            tint(item.label, lr, lg, lb)
            tint(item.value, vr, vg, vb)
        end
        for _, part in ipairs(SMALL) do
            tint(item[part], r, g, b)
        end
        tintTags(item.tags, r, g, b)
        if item.kind == "tags" then
            tintTags(item.list, r, g, b)
        end
    end
end

-- What stays as it is between capitals: colors, pictures, links, and a name the game fills in itself.
local CODES = {
    "^|c%x%x%x%x%x%x%x%x",
    "^|cn[^:|]*:",
    "^|T.-|t",
    "^|A.-|a",
    "^|K.-|k",
    "^|H.-|h",
    "^|.",
}
local function capitals(text)
    local out, at = {}, 1
    while at <= #text do
        local from = string.find(text, "|", at, true)
        out[#out + 1] = DUI.Style.Upper(string.sub(text, at, (from or #text + 1) - 1))
        if not from then
            break
        end
        local to = from
        for _, code in ipairs(CODES) do
            local _, last = string.find(string.sub(text, from), code)
            if last then
                to = from + last - 1
                break
            end
        end
        out[#out + 1] = string.sub(text, from, to)
        at = to + 1
    end
    return table.concat(out)
end

-- DaylightUI's words for a header, with the name in capitals: a copy. nil when nothing changes.
local function inCapitals(card, spec)
    local place = Tooltips.Place(card)
    if get("nameCaps") ~= true or not NAMED[card.kind] or not place or place == "page" and not Tooltips.Made(card) then
        return nil
    end
    local title = spec.title
    if issecretvalue(title) or type(title) ~= "string" then
        return nil
    end
    local copy = {}
    for key, value in pairs(spec) do
        copy[key] = value
    end
    copy.title = capitals(title)
    return copy
end

-- ---------------------------------------------------------------------------------------------
-- The piece
-- ---------------------------------------------------------------------------------------------

-- While the look itself cannot run (another tooltip style), nothing is held, and the page still shows how it would be.
local function showAnyway(card)
    if get("topLine") ~= true then
        for _, texture in ipairs(card.light or {}) do
            texture:Hide()
        end
    end
    local px = Tooltips.Number("corners", 0, 24)
    if px > 0 and type(DUI.Style.CutShell) == "function" and type(DUI.Style.LayoutShell) == "function" then
        DUI.Style.CutShell(card, 0)
        shape(card, px)
        tuckLine(card)
        tuckWash(card)
    end
end

local guard
guard = Tooltips.Add({
    field = "tooltipCardError",
    label = "the corners and the colors of the words",
    Start = function(Panel)
        live, rounds, overruled = true, false, {}
        local function after(name, fn)
            local handle = type(Panel[name]) == "function" and me.Hook(Panel, name, guard(fn))
            if type(handle) == "table" then
                hooks[#hooks + 1] = handle
                return true
            end
            return false
        end
        if type(DUI.Style.LayoutShell) == "function" and after("Cut", round) then
            rounds = true
            after("Level", function(card)
                if isRound(card) then
                    lift(card, true)
                end
            end)
            after("PaintWash", tuckWash)
            after("PaintLight", tuckLine)
        end
        if type(Panel.Header) == "function" and type(DUI.Style.Upper) == "function" then
            local changed
            local change = guard(function(card, spec)
                changed = inCapitals(card, spec)
            end)
            local handle = me.Wrap(Panel, "Header", function(header, card, spec, ...)
                changed = nil
                change(card, spec)
                return header(card, changed or spec, ...)
            end)
            hooks[#hooks + 1] = type(handle) == "table" and handle or nil
        end
        later()
    end,
    Stop = function()
        live = false
        local old = hooks
        hooks = {}
        for _, handle in ipairs(old) do
            me.Unhook(handle)
        end
        if next(holds) then
            later()
        end
        for card in pairs(shapes) do
            shape(card, 0)
        end
    end,
    Header = function(card, spec)
        return type(DUI.Style) == "table" and type(DUI.Style.Upper) == "function" and inCapitals(card, spec) or nil
    end,
    Begin = function(card)
        if not live and isRound(card) then
            shape(card, 0) -- a card of our page, drawn by showAnyway
        end
    end,
    Paint = function(card, _, _, who)
        tintWords(card, who)
    end,
    Example = function(card, _, who)
        if not live then
            showAnyway(card)
        end
        tintWords(card, who)
    end,
})
