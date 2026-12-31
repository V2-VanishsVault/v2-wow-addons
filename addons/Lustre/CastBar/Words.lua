-- What your own cast bar says (docs/plan/cast-bar.md, ADR-0160): the spell's rank, who it goes to and who interrupted
-- you. CastBar.lua listens to the game and says when to write.
--
--   ns.CastWords.Compose(name, rank, target)  what SetFormattedText takes for these parts
--   ns.CastWords.Write(bar)                   writes DaylightUI's cast bar from its parts
--   ns.CastWords.Hear(event, unit, ...)       remembers what a cast event tells
--   ns.CastWords.Forget()                     lets go of all of that
--
-- The text is built from its parts each time and never added to what stands there: DaylightUI often colors a bar anew
-- without writing its text again. A name may be a secret value. It is handed on to the text and nothing else: never
-- compared, measured or joined. type() may be asked of it.
local _, ns = ...
if not ns.me then
    return
end

local API = ns.API
local Words = {}
ns.CastWords = Words

local UNITS = "UnitFrames"
local KEEP = 8 -- how many spells on their way are remembered

local sent = {} -- the last spells sent to the server, newest last: { guid, spell, target }
local aims = {} -- spell -> { target }, of its last cast. By spell: another may go off while one is on the bar
local kicker -- the name of who interrupted it, maybe secret

local function get(key)
    return ns.Get("castBar." .. key)
end

-- Neither nil nor secret: it may be compared.
local function plain(value)
    return type(value) ~= "nil" and not issecretvalue(value)
end

local function isText(value)
    return type(value) ~= "nil" and (issecretvalue(value) or value ~= "")
end

function Words.Compose(name, rank, target)
    local aimed = type(target) ~= "nil"
    if rank and aimed then
        return "%s %s > %s", name, rank, target
    elseif rank then
        return "%s %s", name, rank
    elseif aimed then
        return "%s > %s", name, target
    end
    return "%s", name
end

--- A rank as it is shown: how = "full", "short" or "off". sub = the line under the spell's name, "Rank 3". Others
--- have no number there, such as "Shapeshift", and are no rank.
function Words.Rank(sub, how)
    local number = how ~= "off" and plain(sub) and string.match(sub, "%d+")
    if number then
        return how == "short" and "R" .. number or "(" .. sub .. ")"
    end
end

local function rankOf(spell)
    local how = get("rank")
    if how ~= "off" and plain(spell) then
        return Words.Rank(C_Spell.GetSpellSubtext(spell), how)
    end
end

local function targetOf(spell)
    local aim = get("target") == true and plain(spell) and aims[spell]
    if aim then
        return aim.target
    end
end

-- The spell on the bar: its name as DaylightUI writes it, its id, and whether it is a craft.
local function current(bar)
    local real, shown, _, _, _, craft, _, _, spell = UnitCastingInfo("player")
    if type(real) == "nil" then
        real, shown, _, _, _, craft, _, spell = UnitChannelInfo("player")
        -- Most channels are only called "Channeling" there, and a secret one cannot be asked.
        if not plain(shown) or shown == CHANNELING then
            shown = nil
        end
    end
    if type(real) ~= "nil" then
        return type(shown) == "nil" and real or shown, spell, plain(craft) and craft == true
    end
    spell = bar.spellID -- an instant, or a cast that is just over
    if type(spell) ~= "nil" then
        return C_Spell.GetSpellName(spell), spell, false
    end
end

function Words.Write(bar)
    -- A sample of DaylightUI's, and many crafts in one bar with their count: those keep its words.
    if bar.test or bar.preview or bar.batch then
        return
    end
    if bar.holding then -- it says that the cast was interrupted
        if get("kicker") == true and type(kicker) ~= "nil" then
            bar.text:SetFormattedText(SPELL_INTERRUPTED_BY or "Interrupted by %s", kicker)
        else
            bar.text:SetText(INTERRUPTED or "Interrupted")
        end
        return
    end
    if API.GetSetting(UNITS, "playerCastbar.spell.show") == false then
        return
    end
    local name, spell, craft = current(bar)
    if type(name) ~= "nil" and not craft then
        bar.text:SetFormattedText(Words.Compose(name, rankOf(spell), targetOf(spell)))
    end
end

-- The spell sent under this id. A channel may come without one, and then the last of that spell counts.
local function find(guid, spell, bySpell)
    for i = #sent, 1, -1 do
        if plain(guid) and plain(sent[i].guid) and sent[i].guid == guid then
            return sent[i]
        end
    end
    for i = #sent, 1, -1 do
        if bySpell and plain(spell) and plain(sent[i].spell) and sent[i].spell == spell then
            return sent[i]
        end
    end
end

local function begin(guid, spell, bySpell)
    if plain(spell) then
        local found = find(guid, spell, bySpell)
        aims[spell] = found and { target = found.target } or nil
    end
end

local function busy()
    return type((UnitCastingInfo("player"))) ~= "nil" or type((UnitChannelInfo("player"))) ~= "nil"
end

local HEAR = {}

function HEAR.UNIT_SPELLCAST_SENT(target, guid, spell)
    if #sent >= KEEP then
        table.remove(sent, 1)
    end
    local entry = { guid = guid, spell = spell }
    if isText(target) then
        entry.target = target
    end
    sent[#sent + 1] = entry
end

function HEAR.UNIT_SPELLCAST_START(guid, spell)
    kicker = nil
    begin(guid, spell, false)
end

function HEAR.UNIT_SPELLCAST_CHANNEL_START(guid, spell)
    kicker = nil
    begin(guid, spell, true)
end

-- An instant spell has no start. During a cast this is its end, or a spell that does not take the bar.
function HEAR.UNIT_SPELLCAST_SUCCEEDED(guid, spell)
    if not busy() and find(guid, spell, false) then -- a spell that another one sets off was never sent
        begin(guid, spell, false)
    end
end

-- by = who did it. Nobody, or you yourself, when you moved or stopped the cast.
function HEAR.UNIT_SPELLCAST_INTERRUPTED(_, _, by)
    if type(by) ~= "nil" and (issecretvalue(by) or by ~= "" and by ~= UnitGUID("player")) then
        local name = UnitNameFromGUID(by)
        kicker = isText(name) and name or nil
    end
end
HEAR.UNIT_SPELLCAST_CHANNEL_STOP = HEAR.UNIT_SPELLCAST_INTERRUPTED

function Words.Hear(event, _, ...)
    if HEAR[event] then -- not SPELL_TEXT_UPDATE: the rank is there now, and is read when the bar is written
        HEAR[event](...)
    end
end

function Words.Forget()
    sent, aims, kicker = {}, {}, nil
end
