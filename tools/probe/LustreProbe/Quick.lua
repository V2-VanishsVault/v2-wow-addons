-- The quick checks: they only read, ask nothing of the player, and change nothing.
local _, ns = ...

local Show, Call, Line = ns.Show, ns.Call, ns.Line

local function ms(from)
    local now = ns.Clock()
    return from and now and string.format("%.2f ms", now - from) or "no stopwatch"
end

--- A probe with one button that reads and is done.
local function quick(p, fn)
    p.group = p.group or "quick"
    p.quick = true
    p.steps = {
        {
            label = "Check",
            fn = function()
                ns.Begin(p)
                fn(p)
                Line(p, "Done.")
            end,
        },
    }
    return ns.Probe(p)
end

-- ---------------------------------------------------------------------------------------------------------------------
-- info-bar-sdk.md

quick({
    id = "sdk-wait",
    title = "Waiting for an AddOn that is not there",
    plan = "info-bar-sdk, probe 1",
    text = "Asks for an AddOn that does not exist, and waits for it. Both should stay quiet.",
}, function(p)
    local ok, answer = Call("C_AddOns.IsAddOnLoaded", "NoSuchAddOnAtAll")
    Line(p, "IsAddOnLoaded: %s, %s", ok and "quiet" or "error", Show(answer))
    local calm, err = Call("EventUtil.ContinueOnAddOnLoaded", "NoSuchAddOnAtAll", function() end)
    Line(p, "ContinueOnAddOnLoaded: %s", calm and "quiet" or "error, " .. Show(err))
    local known, there = Call("C_AddOns.DoesAddOnExist", "NoSuchAddOnAtAll")
    Line(p, "DoesAddOnExist: %s, %s", known and "works" or "error", Show(there))
end)

quick({
    id = "sdk-xpcall",
    title = "Does a protected call hand its values on?",
    plan = "info-bar-sdk, probe 2",
    text = "Raises an error on purpose and catches it at once. You see nothing of it.",
}, function(p)
    local words, stack
    local function broken(what)
        error("probe " .. what)
    end
    local ok, err = pcall(xpcall, broken, function(message)
        words = message
        stack = type(debugstack) == "function" and debugstack(1) or nil
    end, "works")
    if not ok then
        Line(p, "xpcall itself: %s", Show(err))
    end
    Line(p, "The message: %s", Show(words))
    local works = not ns.IsSecret(words) and type(words) == "string" and string.find(words, "probe works", 1, true)
    Line(p, "Values are handed on: %s", works and "yes" or "no")
    if ns.IsSecret(stack) or type(stack) ~= "string" then
        Line(p, "The stack: %s", Show(stack))
    else
        Line(p, "The stack names our file: %s", string.find(stack, "Quick.lua", 1, true) and "yes" or "no")
    end
end)

-- What a text on a broker object is like, without the text: it may hold the name of a friend.
local function textKind(text, name)
    if ns.IsSecret(text) then
        return "secret"
    elseif type(text) ~= "string" and type(text) ~= "number" then
        return "no text"
    end
    text = tostring(text)
    if text == "" then
        return "empty"
    elseif text == name then
        return "only its own name"
    end
    return string.format("%d letters, %s", #text, string.find(text, "%d") and "with a number" or "no number")
end

local lastTexts = {} -- name -> text of the look before, for "has it changed"

quick({
    id = "sdk-broker",
    title = "Data of other AddOns (LibDataBroker)",
    plan = "info-bar-sdk, probe 3",
    text = "Lists what other AddOns offer to info bars. Press it once now and once at the end of your visit: then it "
        .. "also says which texts have changed. The texts themselves are not written down.",
}, function(p)
    local ok, lib = Call("LibStub", "LibDataBroker-1.1", true)
    if not ok and type(ns.Find("LibStub.GetLibrary")) == "function" then
        -- LibStub is a table that can be called, which ns.Call does not take for a function.
        ok, lib = pcall(ns.Find("LibStub.GetLibrary"), ns.Find("LibStub"), "LibDataBroker-1.1", true)
    end
    if not ok or not ns.IsTable(lib) then
        Line(p, "No LibDataBroker is loaded: %s", Show(lib))
        return
    end
    local rows = {}
    local read, err = pcall(function()
        for name, object in lib:DataObjectIterator() do
            local text = object.text
            if type(text) == "nil" then
                text = object.value
            end
            local change = ""
            if not ns.IsSecret(text) then
                if lastTexts[name] ~= nil then
                    change = lastTexts[name] == text and ", same as before" or ", changed"
                end
                lastTexts[name] = text
            end
            rows[#rows + 1] = string.format("%s: %s, %s%s", Show(name), Show(object.type), textKind(text, name), change)
        end
    end)
    if not read then
        Line(p, "Reading them failed: %s", Show(err))
    end
    table.sort(rows)
    Line(p, "%d objects", #rows)
    for _, row in ipairs(rows) do
        Line(p, row)
    end
end)

-- ---------------------------------------------------------------------------------------------------------------------
-- presets.md

local function packed(value)
    local a, bytes = Call("C_EncodingUtil.SerializeCBOR", value)
    if not a then
        return nil, bytes
    end
    local b, small = Call("C_EncodingUtil.CompressString", bytes)
    if not b then
        return nil, small
    end
    local c, text = Call("C_EncodingUtil.EncodeBase64", small)
    return c and not ns.IsSecret(text) and text or nil, text
end

local function unpacked(text)
    local a, small = Call("C_EncodingUtil.DecodeBase64", text)
    if not a then
        return nil, small
    end
    local b, bytes = Call("C_EncodingUtil.DecompressString", small)
    if not b then
        return nil, bytes
    end
    local c, value = Call("C_EncodingUtil.DeserializeCBOR", bytes)
    return c and not ns.IsSecret(value) and value or nil, value
end

quick({
    id = "preset-text",
    title = "Looks as text: packing and damaged text",
    plan = "presets, probe 2",
    text = "Packs a small table into text and back, then hands the game three damaged texts.",
}, function(p)
    local text, why = packed({ v = 1, n = "a" })
    Line(p, "Packed: %s", Show(text or why))
    if type(text) == "string" then
        local back, err = unpacked(text)
        Line(p, "And back: %s", type(back) == "table" and Show(back.n) or Show(err))
    end
    local big = { v = 1, list = {} }
    for i = 1, 400 do
        big.list[i] = { string.format("color%d", i), (i * 7919) % 1000 / 1000, (i * 104729) % 1000 / 1000 }
    end
    local from = ns.Clock()
    local long = packed(big)
    local back = type(long) == "string" and unpacked(long)
    Line(p, "A big one, both ways: %s letters, %s", type(long) == "string" and #long or "no", ms(from))
    Line(
        p,
        "It came back whole: %s",
        type(back) == "table" and type(back.list) == "table" and #back.list == 400 and "yes" or "no"
    )
    for _, try in ipairs({
        { "C_EncodingUtil.DecodeBase64", "%%%" },
        { "C_EncodingUtil.DecompressString", "abc" },
        { "C_EncodingUtil.DeserializeCBOR", "abc" },
    }) do
        local function said(...)
            return string.format(
                "%s, %d answers, %s",
                ... and "no error" or "error",
                select("#", ...) - 1,
                Show((select(2, ...)))
            )
        end
        Line(p, "Damaged, %s: %s", try[1], said(Call(try[1], try[2])))
    end
end)

-- ---------------------------------------------------------------------------------------------------------------------
-- lightning-bug.md

-- Names of settings that may hold an account, a realm or a character. Their values are never read.
local PRIVATE = { "account", "realm", "character", "guid", "email", "login", "password", "token", "portal", "bnet" }

--- Whether a setting may hold something private, by its name.
function ns.IsPrivate(name)
    local low = string.lower(name)
    for _, word in ipairs(PRIVATE) do
        if string.find(low, word, 1, true) then
            return true
        end
    end
    return false
end

quick({
    id = "bug-globals",
    title = "Does the game say who made a global name?",
    plan = "lightning-bug, probe 2",
    text = "Asks who made five names, then reads all names once and measures the time.",
}, function(p)
    for _, name in ipairs({ "LustreProbeDB", "SLASH_LUSTREPROBE1", "UIParent", "LightningBugDB", "DaylightUI" }) do
        local ok, secure, by = Call("issecurevariable", name)
        if not ok then
            Line(p, "%s: %s", name, Show(secure))
        elseif ns.Find(name) == nil then
            Line(p, "%s: is not loaded", name)
        else
            Line(p, "%s: secure %s, by %s", name, Show(secure), Show(by))
        end
    end
    local from, names = ns.Clock(), {}
    for name in pairs(_G) do
        names[#names + 1] = name
    end
    Line(p, "All names: %d in %s", #names, ms(from))
    from = ns.Clock()
    local asked = 0
    for i = 1, math.min(5000, #names) do
        if type(names[i]) == "string" and Call("issecurevariable", names[i]) then
            asked = asked + 1
        end
    end
    Line(p, "Asking for %d of them: %s", asked, ms(from))
end)

quick({
    id = "bug-cvars",
    title = "Reading all settings of the game",
    plan = "lightning-bug, probe 3",
    text = "Counts the game's settings and measures how long reading them takes. No value is written down, and those "
        .. "that may be private are not read at all.",
}, function(p)
    local from = ns.Clock()
    local ok, list = Call("ConsoleGetAllCommands")
    if not ok or not ns.IsTable(list) then
        Line(p, "The list: %s", Show(list))
        return
    end
    Line(p, "The list: %d entries in %s", #list, ms(from))
    local kind = ns.Find("Enum.ConsoleCommandType.Cvar") or 0
    local read, failed, hidden, left = 0, 0, 0, 0
    local first
    from = ns.Clock()
    for _, command in ipairs(list) do
        if command.commandType == kind then
            if ns.IsPrivate(command.command) then
                left = left + 1
            else
                local fine, value = Call("C_CVar.GetCVarInfo", command.command)
                if not fine then
                    failed = failed + 1
                    first = first or value
                elseif ns.IsSecret(value) then
                    hidden = hidden + 1
                else
                    read = read + 1
                end
            end
        end
    end
    Line(p, "Read %d in %s. Errors: %d. Secret: %d. Left out as private: %d", read, ms(from), failed, hidden, left)
    if first ~= nil then
        Line(p, "The first error: %s", Show(first))
    end
end)

--- What the game's profiler costs and whether its numbers can be read. Also used in the middle of a fight.
function ns.Profile(p)
    Line(p, "In a fight: %s", Show(InCombatLockdown()))
    local _, on = Call("C_AddOnProfiler.IsEnabled")
    Line(p, "The profiler is on: %s", Show(on))
    local metric = ns.Find("Enum.AddOnProfilerMetric.RecentAverageTime") or 1
    local name = ns.Get("C_AddOns.IsAddOnLoaded", "DaylightUI") == true and "DaylightUI" or ns.NAME
    local ok, value = Call("C_AddOnProfiler.GetAddOnMetric", name, metric)
    if not ok then
        Line(p, "GetAddOnMetric: %s", Show(value))
        return
    end
    Line(p, "%s, recent average: %s", name, Show(value))
    local count = ns.Get("C_AddOns.GetNumAddOns")
    if type(count) == "number" then
        local loaded = {}
        for i = 1, count do
            if ns.Get("C_AddOns.IsAddOnLoaded", i) == true then
                loaded[#loaded + 1] = ns.Get("C_AddOns.GetAddOnInfo", i)
            end
        end
        -- Asked without ns.Call: its own cost would be a part of the answer.
        local ask = ns.Find("C_AddOnProfiler.GetAddOnMetric")
        local from = ns.Clock()
        for i = 1, #loaded do
            ask(loaded[i], metric)
        end
        Line(p, "All %d loaded AddOns: %s", #loaded, ms(from))
    end
    local from = ns.Clock()
    local top, err = Call("C_AddOnProfiler.GetTopKAddOnsForMetric", metric, 20)
    Line(p, "The 20 most expensive: %s", top and ms(from) or Show(err))
end

quick({
    id = "bug-profiler",
    title = "What does the game's profiler cost?",
    plan = "lightning-bug, probe 5",
    text = "Measures the profiler and the memory count. The memory count may stop the picture for a moment. The same "
        .. 'is asked in a fight by "Numbers over your target".',
}, function(p)
    ns.Profile(p)
    if InCombatLockdown() then
        Line(p, "The memory is not counted in a fight.")
        return
    end
    local from = ns.Clock()
    local ok, err = Call("UpdateAddOnMemoryUsage")
    Line(p, "Counting the memory: %s", ok and ms(from) or Show(err))
end)

-- ---------------------------------------------------------------------------------------------------------------------
-- helpers-addon.md

quick({
    id = "help-settings",
    title = "Does the game stand you up by itself?",
    plan = "helpers-addon, probe 8",
    text = "Reads four settings of the game.",
}, function(p)
    for _, name in ipairs({ "autoStand", "autoDismount", "autoUnshift", "autoDismountFlying" }) do
        local ok, value, default = Call("C_CVar.GetCVarInfo", name)
        Line(p, "%s: %s%s", name, Show(value), ok and ", from the start " .. Show(default) or "")
    end
end)

-- The first spell of each: plain food, plain drink, healing potion, mana potion, bandage.
local SAMPLES =
    { { 433, "food" }, { 430, "drink" }, { 439, "healing potion" }, { 437, "mana potion" }, { 746, "bandage" } }

--- Every thing in the bags that does something: fn(itemId, spellName, spellId, class, subclass).
function ns.EachUsable(fn)
    local seen = {}
    for bag = 0, 4 do
        local slots = ns.Get("C_Container.GetContainerNumSlots", bag)
        for slot = 1, type(slots) == "number" and slots or 0 do
            local id = ns.Get("C_Container.GetContainerItemID", bag, slot)
            if type(id) == "number" and not seen[id] then
                seen[id] = true
                local ok, spell, spellId = Call("C_Item.GetItemSpell", id)
                if ok and type(spell) ~= "nil" then
                    local _, _, _, _, _, _, class, sub = Call("C_Item.GetItemInfoInstant", id)
                    fn(id, spell, spellId, class, sub)
                end
            end
        end
    end
end

-- Whether the item's text has the game's word for "Well Fed", which the spell of that name gives in every language.
local function feedsWell(id)
    local word = ns.Get("C_Spell.GetSpellName", 19705)
    local ok, data = Call("C_TooltipInfo.GetItemByID", id)
    if not ok or not ns.IsTable(data) or not ns.IsTable(data.lines) then
        return "its text cannot be read"
    elseif type(word) ~= "string" then
        return "no word to compare"
    end
    for _, line in ipairs(data.lines) do
        local text = line.leftText
        if
            not ns.IsSecret(text)
            and type(text) == "string"
            and string.find(string.lower(text), string.lower(word), 1, true)
        then
            return "gives a buff"
        end
    end
    return "gives no buff"
end

quick({
    id = "help-spells",
    title = "What are the spells of food and potions named?",
    plan = "helpers-addon, probe 3",
    text = "First put food, drink, food that gives a buff, a healing potion, a mana potion and a bandage in your bags, "
        .. "as far as you have them. Nothing is used up. If names are missing, press it again after a few seconds.",
}, function(p)
    local names = {}
    for _, sample in ipairs(SAMPLES) do
        local _, name = Call("C_Spell.GetSpellName", sample[1])
        Line(p, "Sample %s (spell %d): %s", sample[2], sample[1], Show(name))
        if type(name) == "string" and not ns.IsSecret(name) then
            names[name] = sample[2]
        end
    end
    Line(p, "The word looked for in food that gives a buff: %s", Show(select(2, Call("C_Spell.GetSpellName", 19705))))
    for _, id in ipairs({ 118, 2455 }) do
        local _, name = Call("C_Item.GetItemSpell", id)
        Line(p, "Known potion, item %d: %s", id, Show(name))
    end
    local found = 0
    ns.EachUsable(function(id, spell, spellId, class, sub)
        if class == 0 and not ns.IsSecret(spell) then
            found = found + 1
            Line(
                p,
                'Item %d: "%s" (spell %s), kind %s, reads as %s%s',
                id,
                Show(spell),
                Show(spellId),
                Show(sub),
                names[spell] or "none of the samples",
                sub == 5 and ", " .. feedsWell(id) or ""
            )
        end
    end)
    Line(p, "%d usable things in the bags", found)
end)

quick({
    id = "help-calls",
    title = "Which calls for helpers exist?",
    plan = "helpers-addon, probes 2, 3, 5, 6, 7",
    text = "Looks whether the game has the calls that stand in no document.",
}, function(p)
    for _, name in ipairs({
        "MuteSoundFile",
        "UnmuteSoundFile",
        "CreateMacro",
        "EditMacro",
        "DeleteMacro",
        "GetMacroInfo",
        "GetNumMacros",
        "GetBattlefieldPortExpiration",
        "GetBattlefieldStatus",
        "GetMaxBattlefieldID",
        "GetPlayerTradeMoney",
        "GetTargetTradeMoney",
        "GetTradePlayerItemLink",
        "GetTradeTargetItemLink",
        "IsGuildMember",
        "Screenshot",
        "FlashClientIcon",
    }) do
        Line(p, "%s: %s", name, type(ns.Find(name)) == "function" and "there" or "missing")
    end
    Line(p, "ERR_TRADE_COMPLETE: %s", Show(ns.Find("ERR_TRADE_COMPLETE")))
    local _, can = Call("C_PartyInfo.CanInvite")
    Line(p, "May invite now: %s", Show(can))
end)
