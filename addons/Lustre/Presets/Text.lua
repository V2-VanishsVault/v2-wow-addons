-- A look as a text to copy, and back (docs/plan/presets.md). The text may come from anybody, so Unpack trusts nothing
-- in it: its length, its letters, what it unpacks to, and every key and value are checked. Nothing in it is ever run,
-- and it only becomes a look in the list; the player still has to use it.
--
--   Text.ready            false when this client cannot pack
--   Text.Pack(look, withLayout)  the text, or nil. The layout of a Full preset is only in it when withLayout is true;
--                         without it the text still says which kind it is
--   Text.Unpack(text)     { name, set, layout, full }, how many settings were left out; or nil and why: "bad", "newer".
--                         full = it was a Full preset, with its layout or without
--   Text.Plain(value)     whether a table holds only plain values, and no more of them than a look can have
local _, ns = ...
if not ns.me or not ns.PresetRules or not ns.LayoutRules then
    return
end

local Rules = ns.PresetRules
local Text = {}
ns.PresetText = Text

local VERSION = 1 -- a new number only when a key or a value changes its meaning
local START, NAMED = "!LUSTRE%d!", "^!LUSTRE(%d%d?%d?)!"
-- A look is a list of settings of one or two levels; a gradient of the player's own is { set { place { stops { color.
-- The items of one section of the Info Bar are one word of a layout: that is why a word may be long.
local MOST = { letters = 24000, bytes = 96000, depth = 5, entries = 2400, word = 1000, name = 120 }
Text.MOST = MOST

local coder = C_EncodingUtil
Text.ready = type(coder) == "table"
    and type(Enum) == "table"
    and type(Enum.CompressionMethod) == "table"
    and Enum.CompressionMethod.Deflate ~= nil
for _, name in ipairs({
    "EncodeBase64",
    "DecodeBase64",
    "CompressString",
    "DecompressString",
    "SerializeCBOR",
    "DeserializeCBOR",
}) do
    Text.ready = Text.ready and type(coder[name]) == "function"
end

function Text.Plain(value)
    local entries = 0
    local function plain(one, depth)
        if issecretvalue(one) then
            return false
        end
        local kind = type(one)
        if kind == "string" then
            return #one <= MOST.word
        elseif kind == "number" then
            return one == one and one > -math.huge and one < math.huge
        elseif kind == "boolean" then
            return true
        elseif kind ~= "table" or depth > MOST.depth then
            return false
        end
        for key, inner in pairs(one) do
            entries = entries + 1
            if
                entries > MOST.entries
                or type(key) == "table"
                or not plain(key, depth)
                or not plain(inner, depth + 1)
            then
                return false
            end
        end
        return true
    end
    return type(value) == "table" and plain(value, 1)
end

function Text.Pack(look, withLayout)
    if not Text.ready then
        return nil
    end
    local ok, out = ns.Try(function()
        local packed = coder.CompressString(
            coder.SerializeCBOR({
                name = look.name,
                set = look.set,
                full = (look.layout ~= nil or look.lacks == true) or nil,
                layout = withLayout and look.layout or nil,
            }),
            Enum.CompressionMethod.Deflate
        )
        return string.format(START, VERSION) .. coder.EncodeBase64(packed)
    end)
    return ok and out or nil
end

-- One step of unpacking a text of somebody else. An error here means that the text is not in order. It is no error of
-- Lustre, so it is not reported: the page tells the player.
local function step(fn, kind, ...)
    local ok, out = pcall(fn, ...)
    if ok and not issecretvalue(out) and type(out) == kind then
        return out
    end
end

local function unpacked(body)
    local packed = step(coder.DecodeBase64, "string", body)
    local bytes = packed and step(coder.DecompressString, "string", packed, Enum.CompressionMethod.Deflate)
    if not bytes or #bytes > MOST.bytes then
        return nil
    end
    local look = step(coder.DeserializeCBOR, "table", bytes)
    if not look or not Text.Plain(look) or type(look.set) ~= "table" then
        return nil
    end
    return not (type(look.name) == "string" and #look.name > MOST.name) and look or nil
end

function Text.Unpack(text)
    if not Text.ready or type(text) ~= "string" or #text > 2 * MOST.letters then
        return nil, "bad"
    end
    text = string.gsub(text, "%s+", "")
    if #text > MOST.letters then
        return nil, "bad"
    end
    local number = tonumber((string.match(text, NAMED)))
    if not number or number < 1 then
        return nil, "bad"
    elseif number > VERSION then
        return nil, "newer"
    end
    local body = string.gsub(text, NAMED, "")
    local look = string.find(body, "^[%w+/]+=?=?$") and unpacked(body)
    if not look then
        return nil, "bad"
    end
    local set, _, count = Rules.Clean(look.set)
    if next(set) == nil and count > 0 then
        return nil, "bad" -- nothing of it is a setting of a look
    end
    local name = ns.InfoBar.CleanText(look.name, 30)
    local layout, gone = ns.LayoutRules.Clean(look.layout)
    return {
        name = name ~= "" and name or "Shared look",
        set = set,
        layout = layout,
        full = layout ~= nil or look.full == true,
    },
        count + gone
end
