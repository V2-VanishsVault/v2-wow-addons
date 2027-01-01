-- Loads the probe AddOn into our WoW stubs and presses every button, in several games: one that has next to nothing,
-- one that has all it asks for, one that refuses every call, two where everything is secret, and one where the calls
-- give nothing back. Not a part of `bun run check`: the probe never ships. From the repository root:
--   luajit tools/probe/test.lua
local Stubs = dofile("tests/stubs/wow.lua")
local DIR = "tools/probe/LustreProbe/"
local ME, REALM, GUILD, FRIEND = "Zyxwvuta", "Qrealmoo", "Gguildlings", "Ffriendly"

local failures, checks = 0, 0
local function check(ok, what)
    checks = checks + 1
    if not ok then
        failures = failures + 1
        print("FAIL " .. what .. "\n" .. debug.traceback("", 2))
    end
end

local function tocFiles()
    local files = {}
    for line in io.lines(DIR .. "LustreProbe.toc") do
        if line ~= "" and string.sub(line, 1, 1) ~= "#" then
            files[#files + 1] = line
        end
    end
    return files
end

local Game = {}
Game.__index = Game

-- A game session. change(env, game) makes it the game a test needs. saved = { account table, character table }.
local function new(change, saved)
    local world, env = { cvars = {} }, {}
    Stubs.install(env, world)
    local game = setmetatable({ env = env, world = world, ns = {}, time = 100, queue = {} }, Game)
    world.handed = {}
    env.geterrorhandler = function()
        return function(message)
            table.insert(world.handed, message)
        end
    end
    env.GetTime = function()
        return game.time
    end
    env.C_Timer = {
        After = function(seconds, fn)
            table.insert(game.queue, { game.time + seconds, fn })
        end,
    }
    env.UnitName = function()
        return ME
    end
    env.GetRealmName = function()
        return REALM
    end
    env.GetNormalizedRealmName = env.GetRealmName
    env.GetGuildInfo = function()
        return GUILD
    end
    env.UnitGUID = function()
        return "Player-1234-0ABCDEF0"
    end
    -- The game takes secrets in SetFormattedText (docs: AllowedWhenTainted); the stub's string.format does not.
    local createFrame = env.CreateFrame
    env.CreateFrame = function(...)
        local frame = createFrame(...)
        local template = select(4, ...)
        if type(template) == "string" and string.find(template, "SecureActionButtonTemplate,", 1, true) then
            for _, name in ipairs({
                "Show",
                "Hide",
                "SetPoint",
                "ClearAllPoints",
                "SetSize",
                "SetAttribute",
                "SetParent",
            }) do
                local method = frame[name]
                frame[name] = function(...)
                    assert(not world.combat, name .. " of a protected button in a fight")
                    return method(...)
                end
            end
        end
        -- What the game has and our stubs lack (docs: Region:IsObjectLoaded).
        local createTexture = frame.CreateTexture
        frame.CreateTexture = function(...)
            local texture = createTexture(...)
            texture.IsObjectLoaded = function()
                return not string.find(tostring(texture:GetTexture()), "not-there", 1, true)
            end
            return texture
        end
        if (...) == "PlayerModel" then
            frame.GetDisplayInfo = function()
                return 1147
            end
            frame.GetModelFileID = function()
                return 1000
            end
        end
        local createFontString = frame.CreateFontString
        frame.CreateFontString = function(...)
            local fs = createFontString(...)
            fs.SetFormattedText = function(self, _, ...)
                self:SetText((...))
            end
            return fs
        end
        return frame
    end
    if change then
        change(env, game)
    end
    for _, file in ipairs(tocFiles()) do
        local chunk = assert(loadfile(DIR .. file))
        setfenv(chunk, env)
        chunk("LustreProbe", game.ns)
    end
    if saved then
        env.LustreProbeDB, env.LustreProbeCharDB = saved[1], saved[2]
    end
    game:fire("ADDON_LOADED", "LustreProbe")
    return game
end

function Game:fire(event, ...)
    local list = {}
    for frame in pairs(self.world.events[event] or {}) do
        list[#list + 1] = frame
    end
    for _, frame in ipairs(list) do
        Stubs.runScript(frame, "OnEvent", event, ...)
    end
end

function Game:enter(reloaded)
    self:fire("PLAYER_ENTERING_WORLD", not reloaded, reloaded == true)
    self:wait(3)
end

-- Lets time pass, timers in their order.
function Game:wait(seconds)
    local stop = self.time + seconds
    while true do
        local best
        for i, entry in ipairs(self.queue) do
            if entry[1] <= stop and (not best or entry[1] < self.queue[best][1]) then
                best = i
            end
        end
        if not best then
            break
        end
        local entry = table.remove(self.queue, best)
        self.time = math.max(self.time, entry[1])
        entry[2]()
    end
    self.time = stop
end

function Game:fight(on)
    if on == (self.world.combat == true) then
        return
    elseif on then
        self:fire("PLAYER_REGEN_DISABLED")
        self.world.combat = true
    else
        self.world.combat = false
        self:fire("PLAYER_REGEN_ENABLED")
    end
end

function Game:press(id, number)
    local p = assert(self.ns.byId[id], id)
    self.ns.Window.Open(p)
    self.ns.Window.frame.steps[number]:Click()
    return p
end

function Game:lines(id)
    local answer = self.ns.db.answers[id]
    return answer and table.concat(answer.lines, "\n") or ""
end

function Game:says(id, words)
    check(string.find(self:lines(id), words, 1, true), id .. " should say: " .. words .. "\ngot:\n" .. self:lines(id))
end

-- A line of the chat, as the game tells it.
function Game:chat(event, text, guid)
    self:fire(event, text, FRIEND, "", "", FRIEND, "", 0, 0, "", 0, 1, guid, 0)
end

-- What the game would keep over a reload or a login.
function Game:save()
    self:fire("PLAYER_LOGOUT")
    return { self.env.CopyTable(self.env.LustreProbeDB), self.env.CopyTable(self.env.LustreProbeCharDB) }
end

-- Every event a probe may hear, with values the game would send.
local function everything(game)
    local secret = Stubs.secret
    game:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 133)
    game:fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", secret(120), 4)
    game:fire("UNIT_COMBAT", "target", "WOUND", "ABSORB", secret(0), 1)
    game:fire("UNIT_COMBAT", "target", secret("WOUND"), secret(""), secret(5), secret(1))
    game:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", secret(133))
    for _, kind in ipairs({ "SPELL_ACTIVE", "SPELL_AURA_START", "HEAL" }) do
        game:fire("COMBAT_TEXT_UPDATE", kind)
    end
    game:fire("CVAR_UPDATE", "scriptErrors", "1")
    game:fire("CVAR_UPDATE", "lastCharacterName", ME)
    game:fire("ADDON_ACTION_BLOCKED", "LustreProbe", "Frame:Hide()")
    game:fire("ADDON_ACTION_FORBIDDEN", "Another", "Something()")
    game:fire("UNIT_AURA", "player")
    game:fire("BAG_UPDATE_DELAYED")
    game:fire("PLAYER_MOUNT_DISPLAY_CHANGED")
    game:fire("UPDATE_BATTLEFIELD_STATUS", 1)
    game:fire("TRADE_ACCEPT_UPDATE", 1, 1)
    game:fire("UI_INFO_MESSAGE", 7, FRIEND .. " has no room")
    game:fire("UI_INFO_MESSAGE", 8, secret("x"))
    game:fire("CHAT_MSG_WHISPER", "hello", FRIEND, "", "", FRIEND, "", 0, 0, "", 0, 1, "Player-1-0AB", 0)
    game:fire("CHAT_MSG_WHISPER", "inv", FRIEND, "", "", FRIEND, "", 0, 0, "", 0, 1, "Player-1-0AB", 0)
    game:fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate3", "Cast-3", secret(1243))
    game:fire("UNIT_SPELLCAST_SUCCEEDED", secret("target"), secret("Cast-4"), secret(1243))
    for _, event in ipairs({ "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_WHISPER_INFORM" }) do
        game:chat(event, FRIEND .. " waves", "Player-1-0AB")
        game:chat(event, secret("x"), secret("Player-1-0AB"))
    end
    for _, frame in ipairs(game.world.frames) do
        if frame._scripts and frame._scripts.OnUpdate then
            for _ = 1, 400 do
                if frame._scripts.OnUpdate then
                    Stubs.runScript(frame, "OnUpdate", 0.1)
                end
            end
        end
    end
end

-- Presses every button of every probe, in and out of a fight, with events between, and reads the report.
local function pressAll(game, name)
    game:enter()
    check(game.ns.Left() == 0, name .. ": nothing held at the start")
    game.env.SlashCmdList.LUSTREPROBE("")
    game.ns.Window.Quick()
    game:wait(5)
    for _, p in ipairs(game.ns.probes) do
        for _, fighting in ipairs({ false, true }) do
            for i in ipairs(p.steps) do
                game:fight(fighting)
                game:press(p.id, i)
                everything(game)
                game:wait(4)
                everything(game)
                game:wait(20)
            end
        end
        game:fight(false)
        game:wait(p.group == "flight" and 1900 or 700) -- a flight may take long
        check(not p.running, name .. ": " .. p.id .. " stops by itself")
        for i in ipairs(p.choices or {}) do
            game.ns.Window.Open(p)
            game.ns.Window.frame.choices[i]:Click()
        end
    end
    game.ns.Window.PutBack()
    game:wait(5)
    game.ns.Window.PutBack()
    check(game.ns.Left() == 0, name .. ": nothing is held at the end")
    game.ns.Window.Copy()
    local report = game.ns.Window.frame.copy.box:GetText()
    check(#report > 2000, name .. ": a report comes out")
    check(string.find(report, "Not done: none", 1, true), name .. ": each probe has an answer")
    for _, word in ipairs({ ME, REALM, GUILD, FRIEND, "Player-" }) do
        check(not string.find(string.lower(report), string.lower(word), 1, true), name .. ": " .. word .. " leaked")
    end
    for _, err in ipairs(game.world.handed) do
        check(false, name .. ": error: " .. tostring(err))
    end
    return report
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The games

local CVARS = {
    enableFloatingCombatText = "1",
    floatingCombatTextCombatDamage_v2 = "1",
    floatingCombatTextAuras_v2 = "0",
    floatingCombatTextReactives_v2 = "0",
    scriptErrors = "1",
    autoStand = "1",
}

-- Puts answer in the place of each call of the game that a path in our files names.
local function everyCall(env, answer)
    for _, file in ipairs(tocFiles()) do
        local handle = assert(io.open(DIR .. file))
        local source = handle:read("*a")
        handle:close()
        for path in string.gmatch(source, 'Call%(%s*"([%w_%.]+)"') do
            local at, parts = env, {}
            for part in string.gmatch(path, "[^%.]+") do
                parts[#parts + 1] = part
            end
            for i = 1, #parts - 1 do
                at[parts[i]] = type(at[parts[i]]) == "table" and at[parts[i]] or {}
                at = at[parts[i]]
            end
            at[parts[#parts]] = answer
        end
    end
end

-- A game that has it all: one macro and one set of the player's, gloves on, food in the bag, a mount.
local function rich(env, game)
    local secret = Stubs.secret
    for name, value in pairs(CVARS) do
        game.world.cvars[name] = value
    end
    env.C_CVar = {
        GetCVar = function(name)
            return game.world.cvars[name]
        end,
        GetCVarInfo = function(name)
            assert(name ~= "realmName", "a private setting was read")
            return game.world.cvars[name], "1"
        end,
        SetCVar = function(name, value)
            game.world.cvars[name] = value
            return true
        end,
    }
    env.hooksecurefunc = function(where, name, fn)
        local was = where[name]
        where[name] = function(...)
            local out = was(...)
            fn(...)
            return out
        end
    end
    env.ConsoleGetAllCommands = function()
        return {
            { command = "scriptErrors", commandType = 0 },
            { command = "realmName", commandType = 0 },
            { command = "quit", commandType = 1 },
        }
    end
    env.issecurevariable = function(name)
        return name == "UIParent", name ~= "UIParent" and "LustreProbe" or nil
    end
    env.EventUtil = { ContinueOnAddOnLoaded = function() end }
    env.C_EncodingUtil = {
        SerializeCBOR = function(value)
            game.packed = value
            return "bytes"
        end,
        CompressString = function(bytes)
            return bytes
        end,
        EncodeBase64 = function(bytes)
            return bytes
        end,
        DecodeBase64 = function(text)
            if text == "%%%" then
                return
            end
            return text
        end,
        DecompressString = function(text)
            return text
        end,
        DeserializeCBOR = function(text)
            if text == "abc" then
                error("bad text")
            end
            return game.packed
        end,
    }
    env.LibStub = {
        GetLibrary = function()
            local objects = {
                Friends = { type = "data source", text = FRIEND .. " is here" },
                Plain = { type = "launcher" },
            }
            return {
                DataObjectIterator = function()
                    return pairs(objects)
                end,
            }
        end,
    }

    -- Macros. The player's own has no business with ours.
    game.macros = { { name = "Mine", body = "/dance" } }
    env.GetNumMacros = function()
        return 0, #game.macros
    end
    env.GetMacroInfo = function(i)
        local one = game.macros[i - 120]
        if one then
            return one.name, 1, one.body
        end
    end
    env.CreateMacro = function(name, _, body)
        table.insert(game.macros, { name = name, body = body })
        return 120 + #game.macros
    end
    env.EditMacro = function(i, _, _, body)
        game.macros[i - 120].body = body
    end
    env.DeleteMacro = function(i)
        table.remove(game.macros, i - 120)
    end

    -- Gear
    game.sets, game.gloves, game.mounted = { [3] = "Healing" }, 4321, false
    env.C_EquipmentSet = {
        CanUseEquipmentSets = function()
            return true
        end,
        CreateEquipmentSet = function(name)
            game.sets[7] = name
        end,
        GetEquipmentSetID = function(name)
            for id, known in pairs(game.sets) do
                if known == name then
                    return id
                end
            end
        end,
        UseEquipmentSet = function()
            game.gloves = 4321
            return true
        end,
        DeleteEquipmentSet = function(id)
            game.sets[id] = nil
        end,
    }
    env.GetInventoryItemID = function(_, slot)
        return slot == 10 and game.gloves or nil
    end
    env.IsMounted = function()
        return game.mounted
    end
    env.UnitOnTaxi = function()
        return false
    end
    env.C_Item = {
        EquipItemByName = function(id)
            game.gloves = id
        end,
        GetItemCount = function(id)
            return id == 4540 and (game.food or 5) or 0
        end,
        GetItemInfo = function()
            return "Tough Bread"
        end,
        GetItemSpell = function()
            return "Food", 433
        end,
        GetItemInfoInstant = function(id)
            return id, "Consumable", "Food", "", 1, 0, 5
        end,
    }
    env.C_Container = {
        GetContainerNumSlots = function(bag)
            return bag == 0 and 2 or 0
        end,
        GetContainerItemID = function(_, slot)
            return slot == 1 and 4540 or nil
        end,
    }
    env.C_TooltipInfo = {
        GetItemByID = function()
            return { lines = { { leftText = secret("x") }, { leftText = "You will be well fed" } } }
        end,
    }

    -- Buffs
    game.buffs = { { name = "World buff", auraInstanceID = 1, spellId = 10 } }
    env.C_UnitAuras = {
        GetAuraDataByIndex = function(_, i)
            return game.buffs[i]
        end,
        CancelAuraByInstanceID = function(_, id)
            for i, buff in ipairs(game.buffs) do
                if buff.auraInstanceID == id then
                    table.remove(game.buffs, i)
                end
            end
        end,
    }
    env.C_MountJournal = {
        GetMountFromSpell = function(id)
            return id == 10 and 6 or nil
        end,
        GetMountInfoExtraByID = function()
            return 1, "A horse", "Vendor"
        end,
        GetMountInfoByID = function()
            return "Brown Horse"
        end,
    }

    -- Sounds, spells, fights
    game.muted = {}
    env.MuteSoundFile = function(id)
        game.muted[id] = true
    end
    env.UnmuteSoundFile = function(id)
        game.muted[id] = nil
    end
    env.SOUNDKIT.ALARM_CLOCK_WARNING_3 = 12889
    env.C_Spell = {
        GetSpellName = function(id)
            return ({ [433] = "Food", [430] = "Drink", [19705] = "Well Fed" })[id] or "Spell " .. id
        end,
        GetSpellTexture = function(id)
            return id
        end,
        GetSpellDescription = function()
            return "Causes 20 Fire damage."
        end,
        GetSchoolString = function(bit)
            return bit == 4 and "Fire" or "Other"
        end,
        IsSpellHarmful = function()
            return true
        end,
        RequestLoadSpellData = function() end,
    }
    env.C_CombatText = {
        GetCurrentEventInfo = function()
            return secret("Renew")
        end,
    }
    env.C_StringUtil.TruncateWhenZero = function()
        return secret("120")
    end
    env.C_StringUtil.WrapString = function()
        return secret("120 ")
    end

    -- Chat: a game that lets everything out, and tells of it
    game.sent = {}
    env.C_ChatInfo = {
        SendChatMessage = function(text, kind, _, target)
            table.insert(game.sent, { kind = kind, target = target, text = text, at = game.time })
            local mine = env.UnitGUID("player")
            assert(kind == "WHISPER", "only a whisper is ever written")
            game:chat("CHAT_MSG_WHISPER_INFORM", text, mine)
            game:chat("CHAT_MSG_WHISPER", text, mine)
        end,
        PerformEmote = function(emote, target)
            table.insert(game.sent, { kind = emote, target = target, at = game.time })
            game:chat("CHAT_MSG_TEXT_EMOTE", "You thank " .. target .. ".", env.UnitGUID("player"))
            return true
        end,
    }

    -- AddOns
    game.states = { me = 2, all = 2 }
    env.C_AddOns = {
        IsAddOnLoaded = function(name)
            return name == "DaylightUI" or name == 1
        end,
        DoesAddOnExist = function()
            return false
        end,
        GetAddOnMetadata = function()
            return "3.5.3"
        end,
        GetNumAddOns = function()
            return 2
        end,
        GetAddOnInfo = function(i)
            return "AddOn" .. i
        end,
        GetAddOnEnableState = function(_, who)
            return who and game.states.me or game.states.all
        end,
        DisableAddOn = function(name)
            assert(name == "LustreProbe", "only our own AddOn is ever turned off")
            game.states.me, game.states.all = 0, 1
        end,
        EnableAddOn = function(_, who)
            game.states.me = 2
            if not who then
                game.states.all = 2
            end
        end,
        ResetAddOns = function() end,
    }
    env.C_AddOnProfiler = {
        IsEnabled = function()
            return true
        end,
        GetAddOnMetric = function()
            return 0.01
        end,
        GetTopKAddOnsForMetric = function()
            return {}
        end,
    }
    env.UpdateAddOnMemoryUsage = function() end
    env.C_UI = {
        Reload = function()
            game.reloads = (game.reloads or 0) + 1
        end,
    }

    -- Other players
    env.UnitExists = function()
        return true
    end
    env.C_PartyInfo = {
        CanInvite = function()
            return true
        end,
        InviteUnit = function()
            game.invites = (game.invites or 0) + 1
        end,
    }

    -- DaylightUI
    game.mask = { path = "own picture" }
    function game.mask.GetTexture()
        return game.mask.path
    end
    function game.mask.SetTexture(_, path)
        game.mask.path = path
    end
    -- His frame, and under its portrait what Lustre's PortraitPop.lua makes.
    local player = {}
    local function family(parent, ...)
        local children = { ... }
        parent.GetChildren = function()
            return unpack(children)
        end
    end
    local portrait = env.CreateFrame("Frame", nil, env.UIParent)
    portrait.top = env.CreateFrame("Frame", nil, portrait)
    portrait.model = env.CreateFrame("PlayerModel", nil, portrait)
    portrait.model:SetSize(70, 70)
    portrait.model:SetPoint("CENTER", portrait, "CENTER", 0, 0)
    portrait.model:SetFrameLevel(8)
    portrait.model:SetUnit("player")
    local root = env.CreateFrame("Frame", nil, portrait)
    local function part(level, inner)
        local one = env.CreateFrame("Frame", nil, root)
        one:SetFrameLevel(level)
        one.model = env.CreateFrame("PlayerModel", nil, one)
        one.model:SetFrameLevel(inner)
        one.as = { portrait = one }
        return one
    end
    game.pop = { portrait = portrait, own = portrait.model, lower = part(7, 8), upper = part(11, 11) }
    game.pop.lower:SetPoint("BOTTOMLEFT", portrait.model, "BOTTOMLEFT", 0, 0)
    game.pop.lower:SetPoint("TOPRIGHT", portrait.model, "RIGHT", 0, 1)
    family(root, game.pop.lower, game.pop.upper)
    family(portrait, portrait.top, portrait.model, root)
    player.portrait = portrait
    for _, one in ipairs({ portrait, portrait.top, root, game.pop.lower, game.pop.upper }) do
        for _, region in ipairs({ one, rawget(one, "model") }) do
            region.GetEffectiveAlpha = function()
                return secret(1)
            end
            region.GetEffectivelyFlattensRenderLayers = region.DoesClipChildren
            region.GetModelFileID = function()
                return 1000
            end
        end
    end
    env.DaylightUI = {
        MEDIA = "Media\\",
        Style = {
            GetSlant = function(frame)
                assert(frame == player, "the player's frame")
                return { clips = { { masked = { right = game.mask } }, { masked = { right = game.mask } }, {} } }
            end,
        },
        GetModule = function()
            return { ns = { frames = { player = player } } }
        end,
        API = {
            Input = function(parent)
                return env.CreateFrame("EditBox", nil, parent)
            end,
            For = function()
                return {
                    Paint = function(_, fn)
                        game.painter = fn
                        return "handle"
                    end,
                }
            end,
            Off = function()
                game.painter = nil
            end,
        },
    }
end

local all = pressAll(new(rich), "rich")
if arg and arg[1] == "report" then
    print(all)
end
pressAll(new(), "bare")
pressAll(
    new(function(env)
        everyCall(env, function()
            error("refused")
        end)
    end),
    "refusing"
)
pressAll(
    new(function(env, game)
        rich(env, game)
        everyCall(env, function()
            return Stubs.secret("x"), Stubs.secret("y"), Stubs.secret("z")
        end)
    end),
    "secret"
)
for _, value in ipairs({ "x", 5 }) do -- and as in the game, where type() tells what is inside a secret
    pressAll(
        new(function(env, game)
            rich(env, game)
            game.world.secretTypes = true
            everyCall(env, function()
                return Stubs.secret(value), Stubs.secret(value), Stubs.secret(value)
            end)
        end),
        "secret " .. type(value)
    )
end
pressAll(
    new(function(env, game)
        rich(env, game)
        everyCall(env, function() end)
    end),
    "silent"
)

-- ---------------------------------------------------------------------------------------------------------------------
-- Single answers, and everything put back

local function fresh(saved)
    local game = new(rich, saved)
    if saved and saved.world then
        for name, value in pairs(saved.world) do
            game.world.cvars[name] = value
        end
    end
    return game
end

local DAMAGE = "floatingCombatTextCombatDamage_v2"

do -- a setting is held, and comes back at Stop
    local game = fresh()
    game:enter()
    game:press("hide-numbers", 1)
    check(game.world.cvars[DAMAGE] == "0", "the numbers are hidden")
    game:press("hide-numbers", 2)
    check(game.world.cvars[DAMAGE] == "1", "and shown again")
    -- The player's own change wins.
    game:press("hide-numbers", 1)
    game.world.cvars[DAMAGE] = "2"
    game:press("hide-numbers", 2)
    check(game.world.cvars[DAMAGE] == "2", "a change made meanwhile stays")
    -- Two probes, one setting.
    game:press("hit-numbers-off", 1)
    check(game.world.cvars.enableFloatingCombatText == "0", "combat text is off")
    game:press("buff-picture", 1)
    game:says("buff-picture", 'The probe "hit-numbers-off" still holds')
    game.ns.Window.PutBack()
    check(game.world.cvars.enableFloatingCombatText == "1", "combat text is back")
    check(game.world.cvars.floatingCombatTextAuras_v2 == "0", "and so are the buffs")
    check(game.ns.Left() == 0, "nothing is left")
end

do -- an error in a probe puts everything back and reaches the error handler
    local game = fresh()
    game:enter()
    game:press("hit-numbers-off", 1)
    game.ns.byId["hit-numbers-off"].events.UNIT_COMBAT = function()
        error("broken on purpose")
    end
    game:fire("UNIT_COMBAT", "target", "WOUND", "", 1, 1)
    check(#game.world.handed == 1, "the error is handed on")
    check(game.world.cvars.enableFloatingCombatText == "1", "and the setting is back")
    check(not game.ns.byId["hit-numbers-off"].running, "and the probe has ended")
end

do -- the write at logout: kept by the game, and lost by it
    for _, kept in ipairs({ true, false }) do
        local game = fresh()
        game:enter()
        game:press("logout-write", 1)
        check(game.world.cvars[DAMAGE] == "0", "turned over")
        local saved = game:save()
        check(game.world.cvars[DAMAGE] == "1", "written back at logout")
        saved.world = { [DAMAGE] = kept and "1" or "0" }
        local later = fresh(saved)
        later:enter()
        later:says("logout-write", kept and "was kept" or "was lost")
        check(later.world.cvars[DAMAGE] == "1", "the player's own value after the login")
        check(later.ns.Left() == 0, "and nothing is held")
    end
end

do -- Prepare pressed twice starts again from the player's own setting
    local game = fresh()
    game:enter()
    game:press("logout-write", 1)
    game:press("logout-write", 1)
    check(game.world.cvars[DAMAGE] == "0", "still turned over")
    local saved = game:save()
    saved.world = { [DAMAGE] = "0" }
    local later = fresh(saved)
    later:enter()
    later:says("logout-write", "was lost")
    check(later.world.cvars[DAMAGE] == "1", "and the player's own value is back")
end

do -- a game that makes another value of ours: the old one comes back
    local game = fresh()
    game:enter()
    local set = game.env.C_CVar.SetCVar
    game.env.C_CVar.SetCVar = function(name, value)
        return set(name, value == "0" and "7" or value)
    end
    game:press("hide-numbers", 1)
    game:says("hide-numbers", "The game did not take")
    check(game.world.cvars[DAMAGE] == "1", "the old value is back")
    check(game.ns.Left() == 0, "and nothing is held")
end

do -- a reload in the middle of a macro and a set
    local game = fresh()
    game:enter()
    game:press("macro-edit", 1)
    check(#game.macros == 2, "the test macro is there")
    game:wait(3)
    game:says("macro-edit", "The new text is there: yes")
    check(#game.macros == 1 and game.macros[1].name == "Mine", "only the player's macro is left")
    -- As if the game had gone down in between: our macro and our set are still there at the next login.
    local later = new(rich, { {}, { hold = { cvars = {}, macro = true, gear = { slot = 10, item = 4321, set = 7 } } } })
    table.insert(later.macros, { name = "LProbeTest", body = "#showtooltip item:117\n/use item:117" })
    later.sets[7], later.gloves = "LProbeTest", nil
    later:enter()
    check(#later.macros == 1, "the macro is taken away at login")
    check(later.sets[7] == nil and later.sets[3] == "Healing", "the set too, and no other")
    check(later.gloves == 4321, "the gloves are on again")
    check(later.ns.Left() == 0, "nothing is held")
end

do -- a macro of the player's with our name is never touched
    local game = fresh()
    table.insert(game.macros, { name = "LProbeTest", body = "/wave" })
    game:enter()
    game:press("macro-edit", 1)
    game:wait(30)
    check(#game.macros == 2 and game.macros[2].body == "/wave", "a macro with our name stays")
    game:says("macro-edit", "nothing was tried")
    -- Nor one of ours that the player has rewritten.
    local other = new(rich, { {}, { hold = { cvars = {}, macro = true } } })
    table.insert(other.macros, { name = "LProbeTest", body = "/wave" })
    other:enter()
    check(#other.macros == 2, "a rewritten macro stays")
    check(other.ns.Left() == 0, "and is not ours any more")
end

do -- gear: off, mounted, off, dismounted
    local game = fresh()
    game:enter()
    game:press("gear-mount", 1)
    game:wait(2)
    check(game.sets[7] == "LProbeTest", "the test set is made")
    game.gloves, game.mounted = nil, true
    game:fire("PLAYER_MOUNT_DISPLAY_CHANGED")
    game:wait(3)
    game:says("gear-mount", "In the event itself: the piece is on again")
    game.gloves, game.mounted = nil, false
    game:fire("PLAYER_MOUNT_DISPLAY_CHANGED")
    game:wait(3)
    game:says("gear-mount", "Dismounting, EquipItemByName: the piece is on again")
    check(game.sets[7] == nil and game.sets[3] == "Healing", "the test set is gone")
    check(game.gloves == 4321 and game.ns.Left() == 0, "the gloves are on")
end

do -- only the buff cast after the start is taken off
    local game = fresh()
    game:enter()
    game:press("buff-off", 1)
    game:fire("UNIT_AURA", "player")
    game:wait(5)
    check(#game.buffs == 1, "the old buff is safe")
    table.insert(game.buffs, { name = "Shout", auraInstanceID = 2, spellId = 11 })
    game:fire("UNIT_AURA", "player")
    game:wait(5)
    check(#game.buffs == 1 and game.buffs[1].name == "World buff", "the new one is gone, the old one is there")
    game:says("buff-off", "Without a click: the buff is gone")
end

do -- the sound is never left muted
    local game = fresh()
    game:enter()
    game:press("sound-mute", 1)
    game:wait(4)
    check(next(game.muted) ~= nil, "muted in the middle")
    game:save()
    check(next(game.muted) == nil, "and not after a logout")
end

do -- reloads happen only by their own buttons, and are recognized
    local game = fresh()
    game:enter()
    for _, p in ipairs(game.ns.probes) do
        if p.group ~= "reload" then
            for i in ipairs(p.steps) do
                game:press(p.id, i)
                game:wait(700)
            end
        end
    end
    check(game.reloads == nil, "no other probe reloads")
    game:press("reload-plain", 1)
    check(game.reloads == 1, "the plain button does")
    local later = fresh(game:save())
    later:enter(true)
    later:says("reload-plain", "The interface was reloaded.")
    later:press("reload-secure", 1)
    check(later.reloads == nil, "showing the secure button does not reload")
    local secure
    for _, frame in ipairs(later.world.frames) do
        if frame._attributes and frame._attributes.macrotext == "/reload" then
            secure = frame
        end
    end
    check(secure and secure:IsShown(), "the secure button shows")
    check(
        secure and secure:GetParent() == later.env.UIParent and secure._points[1][2] == later.env.UIParent,
        "on the screen"
    )
    later:fight(true)
    check(secure and not secure:IsShown(), "and is gone in a fight")
    later:fight(false)
    later:press("reload-secure", 1)
    local last = fresh(later:save())
    last:enter(true)
    last:says("reload-secure", "The interface was reloaded.")
end

do -- the invitation: one person, once
    local game = fresh()
    game:enter()
    game:press("opt-invite", 1)
    for _ = 1, 3 do
        game:fire("CHAT_MSG_WHISPER", "inv", FRIEND, "", "", FRIEND, "", 0, 0, "", 0, 1, "Player-1-0AB", 0)
    end
    check(game.invites == 1, "one invitation")
end

do -- tooltip cards, by kind and without names; our painter goes off again
    local game = fresh()
    game:enter()
    game:press("tip-card", 1)
    check(game.painter ~= nil, "a painter is on")
    local card = game.env.CreateFrame("Frame")
    game.painter(card, {}, nil)
    game.painter(card, {}, { kind = "unit", unit = "mouseover" })
    game.painter(card, {}, { kind = "unit", unit = Stubs.secret("mouseover") })
    game.painter(card, {}, { kind = "item" })
    game:says("tip-card", "unit, unit secret, no fight")
    game:says("tip-card", "item, no fight")
    game:press("tip-card", 2)
    check(game.painter == nil, "the painter is off")
end

do -- hits are counted, and the number is written without trouble, though it is secret
    local game = fresh()
    game:enter()
    game:press("hit-numbers", 1)
    everything(game)
    game:press("hit-numbers", 2)
    game:says("hit-numbers", "Hits on the target that we heard: 3")
    check(not string.find(game:lines("hit-numbers"), "Showing the number", 1, true), "a secret number shows")
end

do -- the hook names who changed a setting, by folder
    local game = fresh()
    game:enter()
    game:press("cvar-watch", 1)
    game.env.C_CVar.SetCVar("autoStand", "0")
    game:says("cvar-watch", "HOOK autoStand")
end

do -- the masks of DaylightUI get their own picture back
    local game = fresh()
    game:enter()
    game:press("shape-ends", 1)
    check(game.mask.path ~= "own picture", "the mask wears ours")
    game:says("shape-ends", "Masks changed: 1")
    game:press("shape-ends", 2)
    check(game.mask.path == "own picture", "and its own again")
end

do -- the portrait: one change at a time, and all of it back
    local game = fresh()
    game:enter()
    local own, lower, model = game.pop.own, game.pop.lower, game.pop.lower.model
    model:SetAlpha(0.3)
    local function asBefore(what)
        check(own._unit == "player", what .. ": DaylightUI's figure")
        check(lower:GetFrameLevel() == 7 and model:GetFrameLevel() == 8, what .. ": the levels")
        check(lower:GetNumPoints() == 2 and select(2, lower:GetPoint(1)) == own, what .. ": the place")
        check(select(3, lower:GetPoint(2)) == "RIGHT" and select(5, lower:GetPoint(2)) == 1, what .. ": its top")
        check(model:GetAlpha() == 0.3, what .. ": the opacity")
    end
    local made = {
        function()
            return own._unit == nil
        end,
        function()
            return lower:GetFrameLevel() == 8 and model:GetFrameLevel() == 8
        end,
        function()
            local to = select(2, lower:GetPoint(1))
            return to ~= own and to:GetWidth() == 70
        end,
        function()
            return model:GetAlpha() == 1
        end,
    }
    for i, isMade in ipairs(made) do
        game:press("pop-lower", i)
        for k, other in ipairs(made) do
            check(other() == (i == k), "button " .. i .. " makes its own change only, not " .. k)
        end
        check(isMade(), "button " .. i)
    end
    game:press("pop-lower", 5)
    check(made[4](), "writing the numbers changes nothing")
    game:says("pop-lower", "lower: level 7")
    game:says("pop-lower", "TOPRIGHT to RIGHT of DaylightUI's model 0 1")
    game:press("pop-lower", 6)
    asBefore("Put back")
    for i = 1, 4 do
        game:press("pop-lower", i)
        game.ns.Window.PutBack()
        asBefore("Stop all after button " .. i)
        game:press("pop-lower", i)
        game:fight(true)
        asBefore("A fight after button " .. i)
        game:press("pop-lower", i)
        asBefore("In a fight button " .. i .. " does nothing")
        game:fight(false)
    end
    -- Without our part under the portrait it says what to turn on.
    game.pop.portrait.GetChildren = function() end
    game:press("pop-lower", 1)
    game:says("pop-lower", "Nothing steps out")
    check(not game.ns.byId["pop-lower"].running, "and it has ended")
end

-- The caster of a buff. units: what each unit token is to the game; a test changes the auras in game.buffs.
local function buffed(change)
    local game = fresh()
    local env = game.env
    game.units = { player = true, nameplate3 = true, party1 = true, target = true }
    env.UnitExists = function(unit)
        return game.units[unit] ~= nil
    end
    env.UnitIsPlayer = env.UnitExists
    env.UnitIsUnit = function(a, b)
        assert(not Stubs.isSecret(a) and not Stubs.isSecret(b), "a secret unit")
        return a == b
    end
    env.UnitInParty = function(unit)
        assert(not Stubs.isSecret(unit), "a secret unit")
        return unit == "party1"
    end
    env.UnitInRaid = function() end
    env.IsInGroup = function()
        return true
    end
    env.UnitName = function(unit)
        assert(not Stubs.isSecret(unit), "a secret unit")
        return unit == "player" and ME or FRIEND, REALM
    end
    env.UnitClass = function(unit)
        assert(not Stubs.isSecret(unit), "a secret unit")
        return "Priest", "PRIEST", 5
    end
    if change then
        change(env, game)
    end
    game:enter()
    game:press("thanks-caster", 1)
    local id = 100
    function game.buff(source, more)
        id = id + 1
        local aura = { name = "Fortitude of " .. FRIEND, auraInstanceID = id, spellId = 1243, sourceUnit = source }
        aura.isFromPlayerOrPlayerPet = true
        for key, value in pairs(more or {}) do
            aura[key] = value
        end
        table.insert(game.buffs, aura)
        game:fire("UNIT_AURA", "player", { isFullUpdate = false })
    end
    return game
end

do -- who cast a buff, in each case, and never a name
    local game = buffed()
    local secret = Stubs.secret
    game:fire("UNIT_AURA", "player", { isFullUpdate = false })
    check(not string.find(game:lines("thanks-caster"), "1: caster", 1, true), "a buff from before does not count")
    game.buff("player")
    game.buff("nameplate3")
    game:says("thanks-caster", "1: caster told: yes (nameplate); from a player: yes; name: yes, class: yes")
    game:says("thanks-caster", "your target: no, on a nameplate: yes")
    game:fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate3", "Cast-3", secret(1243))
    game:wait(2)
    game:says("thanks-caster", "came 1 times from others (nameplate), spell secret in 1, same spell: cannot tell")
    game:wait(5)
    game:fire("UNIT_SPELLCAST_SUCCEEDED", "party1", "Cast-4", 1243)
    game.buff("party1")
    game:wait(2)
    game:says("thanks-caster", "2: caster told: yes (party)")
    game:says("thanks-caster", "in your group: yes, your target: no, on a nameplate: no")
    game:says("thanks-caster", "came 1 times from others (party), spell secret in 0, same spell: yes")
    game:wait(5)
    game.buff(nil)
    game:wait(2)
    game:says(
        "thanks-caster",
        "3: caster told: no; from a player: yes; friendly nameplates on: cannot tell, you were in a group: yes"
    )
    game:says("thanks-caster", "players with a nameplate: 1")
    game:says("thanks-caster", "3, its cast: no event told")
    game.buff(secret("nameplate3"), { spellId = secret(1243), isFromPlayerOrPlayerPet = secret(true) })
    game:says("thanks-caster", "4: caster told: secret (secret); from a player: secret; name: refused, class: refused")
    game.buff("odd" .. FRIEND)
    game:says("thanks-caster", "5: caster told: yes (another kind)")
    -- In a fight nothing is asked, and what came in it is not new afterwards.
    game:fight(true)
    game.buff("party1")
    game:fight(false)
    game:fire("UNIT_AURA", "player", { isFullUpdate = false })
    check(not string.find(game:lines("thanks-caster"), "6: caster", 1, true), "a buff from a fight is left out")
    -- A whole new list, with new ids.
    for _, aura in ipairs(game.buffs) do
        aura.auraInstanceID = aura.auraInstanceID + 1000
    end
    game:fire("UNIT_AURA", "player", { isFullUpdate = true })
    -- Buffs that cannot be read at the end of a fight: what came meanwhile is not new later.
    local read = game.env.C_UnitAuras.GetAuraDataByIndex
    game:fight(true)
    game.buff("party1")
    game.env.C_UnitAuras.GetAuraDataByIndex = function()
        return secret({})
    end
    game:fight(false)
    game.env.C_UnitAuras.GetAuraDataByIndex = read
    game:fire("UNIT_AURA", "player", { isFullUpdate = false })
    check(not string.find(game:lines("thanks-caster"), "6: caster", 1, true), "nor one from an unreadable while")
    game:press("thanks-caster", 2)
    game:says("thanks-caster", "a whole new list of buffs 1 times")
    game:says("thanks-caster", "Buffs from others: 5. Your own, left out: 1.")
    for _, word in ipairs({ ME, REALM, FRIEND, "Fortitude", "1243" }) do
        check(not string.find(game:lines("thanks-caster"), word, 1, true), "no " .. word .. " in it")
    end
    check(#game.sent == 0, "and nothing was sent")
    check(#game.world.handed == 0, "and no error came")
end

do -- two units the game does not compare, and the setting for friendly nameplates
    local game = buffed(function(env, game)
        game.world.cvars.nameplateShowFriendlyPlayers = "0"
        env.UnitIsUnit = function(a, b)
            if a == "player" or b == "player" or a == "target" or b == "target" then
                return a == b
            end
        end
    end)
    game:says("thanks-caster", "Friendly nameplates on: no")
    game.buff("party1")
    game:says("thanks-caster", "your target: no, on a nameplate: cannot tell")
    game.buff(nil)
    game:says("thanks-caster", "friendly nameplates on: no, you were in a group")
end

do -- it ends before the answer would be cut short
    local game = buffed()
    for _ = 1, 40 do
        game.buff("nameplate3")
    end
    game:wait(5)
    check(not game.ns.byId["thanks-caster"].running, "it has ended")
    game:says("thanks-caster", "Buffs from others: 20.")
    check(not string.find(game:lines("thanks-caster"), "left out)", 1, true), "no line is missing")
end

local SENDS = { { "thanks-whisper", 1 }, { "thanks-emote", 1 }, { "thanks-emote", 2 } }
local TIMED = { ["thanks-whisper1"] = true, ["thanks-emote2"] = true }

-- A game with a friend as the target, and what a test changes.
local function chatty(change)
    local game = fresh()
    game.env.UnitName = function(unit)
        return unit == "target" and FRIEND or ME
    end
    game.env.UnitIsUnit = function(a, b)
        return a == b
    end
    if change then
        change(game.env, game)
    end
    game:enter()
    return game
end

do -- nothing goes out before its button, one thing for each press, by the timer or by the click
    local game = chatty()
    game:wait(700)
    for _, p in ipairs(game.ns.probes) do
        game.ns.Window.Open(p)
        if p.group ~= "thanks" and p.group ~= "reload" then
            for i in ipairs(p.steps) do
                game:press(p.id, i)
                game:wait(20)
            end
        end
    end
    game.ns.Window.Quick()
    game:wait(700)
    check(#game.sent == 0, "looking, and all other buttons, send nothing")
    for _, one in ipairs(SENDS) do
        local id, number = one[1], one[2]
        local name = id .. number
        game.sent = {}
        local pressed = game.time
        game:press(id, number)
        check(#game.sent == (TIMED[name] and 0 or 1), name .. ": at the press")
        game:press(id, number)
        game:wait(30)
        check(#game.sent == 1, name .. ": one thing goes out, and pressing twice does not double it")
        check(game.sent[1].at - pressed == (TIMED[name] and 5 or 0), name .. ": at its time")
        game:says(id, (TIMED[name] and "By itself" or "From your click") .. ": IT WENT OUT.")
        check(not game.ns.byId[id].running, name .. ": and it has ended")
    end
    check(game.sent[1].target == FRIEND, "the emote is for the target")
    game:says("thanks-emote", "Its words name the one you thank: yes")
    game:says("thanks-emote", "it gave true")
    check(not string.find(game:lines("thanks-emote"), FRIEND, 1, true), "and the name is not written down")
    game:says("thanks-emote", "From your click: IT WENT OUT.")
    game:says("thanks-emote", "By itself: IT WENT OUT.")
    game.sent = {}
    game:press("thanks-whisper", 1)
    game:wait(30)
    check(game.sent[1].target == ME and game.sent[1].kind == "WHISPER", "the whisper is for yourself")
    game:says("thanks-whisper", "it came back to you (CHAT_MSG_WHISPER): yes")
    check(#game.world.handed == 0, "no error came")
end

do -- stopped, or a fight, or an instance, or no target: nothing goes out
    for _, one in ipairs(SENDS) do
        local id, number = one[1], one[2]
        local stops = {
            function(game)
                game:press(id, #game.ns.byId[id].steps)
            end,
            function(game)
                game.ns.Window.PutBack()
            end,
            function(game)
                game:fight(true)
            end,
            function(game)
                game.inside = true
            end,
            function(game)
                game.closed = true
            end,
        }
        local function guarded()
            return chatty(function(env, game)
                env.IsInInstance = function()
                    return game.inside == true, "none"
                end
                env.C_ChatInfo.InChatMessagingLockdown = function()
                    return game.closed == true
                end
            end)
        end
        for i, stop in ipairs(stops) do
            if TIMED[id .. number] then
                local game = guarded()
                game:press(id, number)
                game:wait(2)
                stop(game)
                game:wait(60)
                check(#game.sent == 0, id .. ": stopped in time by " .. i)
                check(not game.ns.byId[id].running, id .. ": and ended by " .. i)
            end
            if i > 2 then
                local game = guarded()
                stop(game)
                game:press(id, number)
                game:wait(60)
                check(#game.sent == 0, id .. number .. ": never begun in " .. i)
            end
        end
    end
    for number = 1, 2 do
        local game = chatty(function(env)
            env.UnitExists = function()
                return false
            end
        end)
        game:press("thanks-emote", number)
        game:wait(30)
        check(#game.sent == 0, "no emote without a target")
        game:says("thanks-emote", "target somebody else first")
    end
end

do -- refused in silence, blocked, an error, and secret words
    local function silent() end
    local cases = {
        { "refused silently", silent },
        {
            "BLOCKED",
            function(game)
                game:fire("ADDON_ACTION_BLOCKED", "Another", "Something()")
                game:fire("ADDON_ACTION_FORBIDDEN", "LustreProbe", "SendChatMessage()")
            end,
        },
        {
            "refused silently", -- a block of another AddOn says nothing about us
            function(game)
                game:fire("ADDON_ACTION_BLOCKED", "Another", "Something()")
            end,
        },
        {
            "the call gave an error",
            function()
                error("not allowed")
            end,
        },
        {
            "who sent it, or its words, is secret",
            function(game)
                for _, event in ipairs({ "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_WHISPER_INFORM" }) do
                    game:chat(event, Stubs.secret("x"), Stubs.secret("Player-1-0AB"))
                end
            end,
        },
        {
            "refused silently", -- somebody else speaks in that moment
            function(game)
                for _, event in ipairs({ "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_WHISPER_INFORM" }) do
                    game:chat(event, "hello", "Player-1-0AB")
                end
            end,
        },
    }
    for _, case in ipairs(cases) do
        for _, one in ipairs(SENDS) do
            local game = chatty(function(env, game)
                local function answer()
                    case[2](game)
                end
                env.C_ChatInfo = { SendChatMessage = answer, PerformEmote = answer }
            end)
            game:press(one[1], one[2])
            game:wait(30)
            game:says(one[1], case[1])
            check(not string.find(game:lines(one[1]), "WENT OUT", 1, true), one[1] .. ": it did not go out")
            check(not string.find(game:lines(one[1]), "Another", 1, true), one[1] .. ": another AddOn is not ours")
        end
    end
end

do -- other words of yours, a sender nobody knows, and what the game says itself
    local function heard(change, id, number, words)
        local game = chatty(change)
        game:press(id, number)
        game:wait(30)
        game:says(id, words)
        check(not string.find(game:lines(id), "WENT OUT", 1, true), id .. ": not taken for the test")
        check(not string.find(game:lines(id), FRIEND, 1, true), id .. ": no name")
        check(#game.world.handed == 0, id .. ": no error")
        return game
    end
    heard(function(env, game)
        env.C_ChatInfo.SendChatMessage = function()
            game:chat("CHAT_MSG_WHISPER_INFORM", "hello", env.UnitGUID("player"))
        end
    end, "thanks-whisper", 1, "with other words")
    heard(function(env, game)
        env.C_ChatInfo.SendChatMessage = function(text)
            game:chat("CHAT_MSG_WHISPER_INFORM", text, "")
        end
    end, "thanks-whisper", 1, "not from whom")
    for _, one in ipairs(SENDS) do
        if one[1] == "thanks-emote" then
            heard(function(env)
                env.C_ChatInfo.PerformEmote = function(_, name)
                    error("nobody is called " .. name)
                end
            end, one[1], one[2], "an error that names a player")
        end
        local off = heard(function(env)
            env.C_SocialRestrictions = {
                IsChatDisabled = function()
                    return true
                end,
            }
        end, one[1], one[2], "chat is turned off")
        check(#off.sent == 0, "nothing goes out with the chat off")
    end
    heard(function(env, game)
        env.ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
        env.C_ChatInfo.SendChatMessage = function()
            game:fire("CHAT_MSG_SYSTEM", "No player named '" .. ME .. "' is currently playing.")
        end
    end, "thanks-whisper", 1, "By itself: refused, and the game said why")
    heard(function(env, game)
        env.C_ChatInfo.SendChatMessage = function()
            game:fire("CHAT_MSG_RESTRICTED", "", "")
        end
    end, "thanks-whisper", 1, "CHAT_MSG_RESTRICTED")
end

do -- your own whisper in the seconds of waiting is not taken for the test
    local game = chatty(function(env)
        env.C_ChatInfo = { SendChatMessage = function() end }
    end)
    game:press("thanks-whisper", 1)
    game:wait(2)
    game:chat("CHAT_MSG_WHISPER_INFORM", "hello", game.env.UnitGUID("player"))
    game:wait(30)
    game:says("thanks-whisper", "By itself: refused silently")
end

-- Buffing back. game.people: who each unit is; game.target: the unit that is the target. game.act(how) is what the game
-- does with the press: how = { way, unit or nil, name }.
local STRANGER = "Player-77-0FFFFFFF"
local function helper(change)
    local game = fresh()
    local env = game.env
    game.class, game.casts, game.levels = "MAGE", {}, { player = 60, nameplate3 = 60, target = 60 }
    game.ids = { player = "Player-1-0AAAAAAA", nameplate3 = STRANGER }
    game.book = {
        { name = "Arcane Intellect", spellID = 1459, itemType = 1 },
        { name = "Arcane Intellect", spellID = 10157, itemType = 1 },
        { name = "Arcane Intellect", spellID = 99999, itemType = 2 }, -- a rank still to be learned
    }
    local function strict(unit)
        assert(type(unit) == "string" and not Stubs.isSecret(unit), "a unit, please")
        return unit
    end
    env.UnitGUID = function(unit)
        return game.ids[strict(unit)]
    end
    env.UnitExists = function(unit)
        return game.ids[strict(unit)] ~= nil
    end
    env.UnitIsPlayer = env.UnitExists
    env.UnitIsUnit = function(a, b)
        return game.ids[strict(a)] ~= nil and game.ids[a] == game.ids[strict(b)]
    end
    env.UnitCanAssist = function(_, unit)
        return game.ids[unit] ~= nil and game.ids[unit] ~= "Creature-hostile"
    end
    env.UnitInParty = function()
        return false
    end
    env.UnitInRaid = env.UnitInParty
    env.UnitTokenFromGUID = function(id)
        for unit, known in pairs(game.ids) do
            if known == id then
                return unit
            end
        end
    end
    env.UnitName = function(unit)
        return unit == "player" and ME or FRIEND, unit ~= "player" and REALM or nil
    end
    env.UnitLevel = function(unit)
        return game.levels[unit]
    end
    env.UnitClass = function()
        return "Someone", game.class, 1
    end
    env.C_Spell.GetSpellName = function(id)
        return ({ [1459] = "Arcane Intellect", [10157] = "Arcane Intellect", [1243] = "Fortitude" })[id]
            or "Spell " .. id
    end
    env.C_Spell.GetSpellSubtext = function(id)
        return ({ [1459] = "Rank 1", [10157] = "Rank 5" })[id]
    end
    env.C_Spell.GetSpellLevelLearned = function(id)
        return id == 10157 and 56 or 1
    end
    env.C_SpellBook = {
        GetNumSpellBookSkillLines = function()
            return 1
        end,
        GetSpellBookSkillLineInfo = function()
            return { itemIndexOffset = 0, numSpellBookItems = #game.book }
        end,
        GetSpellBookItemInfo = function(slot)
            return game.book[slot]
        end,
        IsSpellBookItemLowRank = function(slot)
            return slot == 1
        end,
        IsSpellKnown = function()
            return false
        end,
    }
    env.C_UnitAuras.GetAuraDataBySpellName = function(unit, name, filter)
        assert(strict(unit) and name == "Arcane Intellect" and filter == "HELPFUL|PLAYER")
        return game.landed and { spellId = game.landed, expirationTime = game.ends }
    end
    env.GetGameMessageInfo = function()
        return "ERR_SPELL_FAILED_S"
    end
    env.SPELL_FAILED_OUT_OF_RANGE = "Out of range"
    game.cast = function(id)
        table.insert(game.casts, id)
        game:fire("UNIT_SPELLCAST_SENT", "player", FRIEND .. "-" .. REALM, "Cast-9", id)
        game:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", id)
        game.landed, game.ends = game.landed or id, game.time + 1800
    end
    if change then
        change(env, game)
    end
    game:enter()
    return game
end

-- The secure button, and one press of it as the game does it.
local function back(game)
    for _, frame in ipairs(game.world.frames) do
        if frame._scripts and frame._scripts.PreClick then
            return frame
        end
    end
end

local function shown(game)
    return back(game) ~= nil and back(game):IsShown()
end

local function empty(game)
    local a = back(game)._attributes
    return a.type == nil and a.macrotext == nil and a.spell == nil and a.unit == nil
end

local function click(game, act)
    local button = back(game)
    check(button:IsShown() and not game.world.combat, "it can be pressed")
    check(empty(game), "before the press the button can do nothing")
    Stubs.runScript(button, "PreClick", "LeftButton", false)
    local a = {}
    for key, value in pairs(button._attributes) do
        a[key] = value
    end
    if a.type then
        act(a)
    end
    Stubs.runScript(button, "PostClick", "LeftButton", false)
    check(not button:IsShown() and empty(game), "after the press it is away, and holds no name")
    return a
end

local function quiet(game, what)
    local text = game:lines("thanks-buffback") .. game.ns.Report()
    for _, word in ipairs({ ME, REALM, FRIEND, "Player-", "0FFFFFFF" }) do
        check(not string.find(text, word, 1, true), what .. ": no " .. word)
    end
    for _, err in ipairs(game.world.handed) do
        check(false, what .. ": " .. tostring(err))
    end
    check(not game.ns.byId["thanks-buffback"].running and not shown(game), what .. ": it has ended")
end

local function gets(game, source) -- a buff comes while the first line listens
    game:press("thanks-caster", 1)
    table.insert(game.buffs, { auraInstanceID = 500 + #game.buffs, spellId = 1243, sourceUnit = source })
    game:fire("UNIT_AURA", "player", { isFullUpdate = false })
    game:press("thanks-caster", 2)
    game:wait(3)
end

do -- the one who buffed you, by unit and by name, while something else is the target
    local game = helper()
    game.ids.target = "Creature-hostile"
    gets(game, "nameplate3")
    game:press("thanks-buffback", 1)
    check(shown(game), "the button shows")
    game:wait(30)
    check(#game.casts == 0, "and nothing is cast before the press")
    local a = click(game, function()
        game.cast(10157)
    end)
    check(a.type == "spell" and a.spell == "Arcane Intellect" and a.unit == "nameplate3", "the spell and the unit")
    game:press("thanks-buffback", 2)
    game:says("thanks-buffback", "One try is still running")
    game:wait(5)
    game:says("thanks-buffback", "for the last one who buffed you (nameplate), a player: yes, in your group: no")
    game:says("thanks-buffback", "By unit: the cast began: yes, and was done: yes")
    game:says("thanks-buffback", "By unit: it was for the right one: yes")
    game:says("thanks-buffback", "your target is the same afterwards: yes (you had one: yes, it changed 0 times")
    game:says("thanks-buffback", "on them now: yes, rank 5")
    game:says("thanks-buffback", "cast as rank 5, your best is rank 5. Rank lowered: no")
    game:says("thanks-buffback", "by Classic's rule: no")
    game:says("thanks-buffback", "By unit: IT WAS CAST.")
    quiet(game, "by unit")

    game:press("thanks-buffback", 2)
    a = click(game, function()
        game.ids.target = STRANGER
        game:fire("PLAYER_TARGET_CHANGED")
        game.cast(10157)
    end)
    local lines = "/targetexact %s-%s\n/cast [@target,help,nodead] Arcane Intellect\n/targetlasttarget [help]"
    check(
        a.type == "macro" and a.unit == nil and a.macrotext == string.format(lines, FRIEND, REALM),
        "the macro with the name"
    )
    game:wait(5)
    game:says(
        "thanks-buffback",
        "By name: your target is the same afterwards: no (you had one: yes, it changed 1 times"
    )
    game:says("thanks-buffback", "By name: IT WAS CAST.")
    quiet(game, "by name")
    check(#game.casts == 2, "one cast for each press")
end

do -- your target, of a low level; and the macro leaves no old target behind
    local game = helper()
    game.ids.target, game.ids.nameplate3, game.levels.target = STRANGER, nil, 12
    game:press("thanks-buffback", 1)
    click(game, function()
        game.landed = 1459
        game.cast(10157)
    end)
    game:wait(5)
    game:says("thanks-buffback", "for your target (target)")
    game:says("thanks-buffback", "on them now: yes, rank 1")
    game:says("thanks-buffback", "Rank lowered: yes")
    game:says("thanks-buffback", "by Classic's rule: yes")
    game:press("thanks-buffback", 2)
    local a = click(game, function() end)
    check(a.macrotext == "/cast [@target,help,nodead] Arcane Intellect", "already the target: nothing is targeted")
    game:wait(5)
    game:says("thanks-buffback", "By name: nothing was heard")
    quiet(game, "a low level")
    local none = helper()
    gets(none, "nameplate3")
    none:press("thanks-buffback", 2)
    a = click(none, function() end)
    check(string.find(a.macrotext, "\n/cleartarget$"), "without a target before, there is none after")
    none:wait(5)
    none.ids.target = "Player-5-0BBBBBBB"
    none:press("thanks-buffback", 4)
    none:press("thanks-buffback", 1)
    none:says("thanks-buffback", "By unit: Arcane Intellect, for your target")
    none:press("thanks-buffback", 3)
    quiet(none, "put away")
end

do -- refused, blocked, secret, silent
    local cases = {
        {
            "refused, and the game said why",
            function(game)
                game:fire("UI_ERROR_MESSAGE", 50, "Out of range")
                game:fire("UI_ERROR_MESSAGE", 50, FRIEND .. " is away")
                game:fire("UI_ERROR_MESSAGE", Stubs.secret(50), Stubs.secret("x"))
                game:fire("UNIT_SPELLCAST_FAILED", "player", "Cast-9", 10157)
            end,
            "message: ERR_SPELL_FAILED_S, its words: SPELL_FAILED_OUT_OF_RANGE",
        },
        {
            "refused, and the game did not say why",
            function(game)
                game:fire("UNIT_SPELLCAST_FAILED", "player", "Cast-9", 10157)
            end,
        },
        {
            "BLOCKED",
            function(game)
                game:fire("ADDON_ACTION_BLOCKED", "LustreProbe", "CastSpellByName()")
            end,
            "ADDON_ACTION_BLOCKED, call CastSpellByName()",
        },
        {
            "nothing was heard", -- another spell, and a block of another AddOn
            function(game)
                game:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 133)
                game:fire("ADDON_ACTION_FORBIDDEN", "Another", "Something()")
            end,
        },
        {
            "which spell is secret",
            function(game)
                local secret = Stubs.secret
                game:fire("UNIT_SPELLCAST_SENT", "player", secret(FRIEND), secret("c"), secret(10157))
                game:fire("UNIT_SPELLCAST_SUCCEEDED", "player", secret("c"), secret(10157))
            end,
            "for the right one: secret",
        },
    }
    for _, case in ipairs(cases) do
        for number = 1, 2 do
            local game = helper()
            gets(game, "nameplate3")
            game:press("thanks-buffback", number)
            click(game, function()
                case[2](game)
            end)
            game:wait(5)
            game:says("thanks-buffback", case[1])
            game:says("thanks-buffback", case[3] or "")
            check(not string.find(game:lines("thanks-buffback"), "IT WAS CAST", 1, true), case[1] .. ": not cast")
            quiet(game, case[1])
        end
    end
end

do -- what must not count as a cast on them
    local ID = "thanks-buffback"
    local function one(number, prepare, act, after)
        local game = helper()
        gets(game, "nameplate3")
        if prepare then
            prepare(game)
        end
        game:press(ID, number)
        local a = click(game, act and function()
            act(game)
        end or function() end)
        if after then
            after(game)
        end
        game:wait(5)
        quiet(game, "must not count")
        return game, a
    end
    local function to(name)
        return function(game)
            game:fire("UNIT_SPELLCAST_SENT", "player", name, "Cast-9", 10157)
            game:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", 10157)
        end
    end
    local function never(game, words)
        game:says(ID, words)
        check(not string.find(game:lines(ID), "IT WAS CAST", 1, true), words .. ": not counted")
    end
    for number = 1, 2 do
        never(
            one(number, nil, function(game)
                game:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-8", 10157)
            end),
            "it may be an earlier one"
        )
        never(one(number, nil, to(ME)), "it was cast, but on yourself")
        never(one(number, nil, to("Somebody")), "it was cast, but on somebody else")
        never(one(number, nil, to("")), "on whom cannot be told")
        never(
            one(number, nil, function(game)
                game:fire("UI_ERROR_MESSAGE", 50, "Your bags are full")
            end),
            "It may be about something else"
        )
        -- Casts of your own: some time after the press, and after a refusal.
        never(
            one(number, nil, nil, function(game)
                game:wait(1.5)
                game.cast(10157)
            end),
            "may be an earlier one"
        )
        never(
            one(number, nil, function(game)
                game:fire("UNIT_SPELLCAST_FAILED", "player", "Cast-9", 10157)
                game.cast(10157)
            end),
            "refused, and the game did not say why"
        )
        -- The buff of an earlier try is still on them.
        local game = one(number, function(game)
            game.landed, game.ends = 1459, 900
        end, function(game)
            game:fire("UNIT_SPELLCAST_FAILED", "player", "Cast-9", 10157)
        end)
        never(game, "It was there before: yes. New or begun anew: no")
        game:says(ID, "Rank lowered: cannot tell")
        -- A second cast of yours, on somebody else, does not change the answer.
        game = one(number, nil, function(here)
            here.cast(10157)
            to("Somebody")(here)
        end)
        game:says(ID, "it was for the right one: yes")
        game:says(ID, "New or begun anew: yes")
        game:says(ID, "IT WAS CAST.")
    end

    -- A friendly target must not get the buff when the one we mean cannot be targeted.
    local game, a = one(2, function(game)
        game.ids.target = "Player-5-0BBBBBBB"
    end)
    check(
        string.find(a.macrotext, "^/cleartarget\n/targetexact ") and string.find(a.macrotext, "\n/targetlasttarget$"),
        "a friendly target is let go first"
    )
    game:says(ID, "Your own target was let go first")
    -- The player changes the target after the press: the first look still tells.
    game = one(
        1,
        function(here)
            here.ids.target = "Player-5-0BBBBBBB"
        end,
        nil,
        function(here)
            here.ids.target = "Player-6-0DDDDDDD"
            here:fire("PLAYER_TARGET_CHANGED")
        end
    )
    game:says(
        ID,
        "the same afterwards: no (you had one: yes, it changed 1 times meanwhile). Right after the press: yes"
    )
    -- The id of a creature is secret.
    for number, word in ipairs({ "yes", "cannot tell" }) do
        game = one(number, function(here)
            here.ids.target = Stubs.secret("Creature-1")
            here.env.UnitIsUnit = function()
                return Stubs.secret(false)
            end
            here.env.UnitCanAssist = function(_, unit)
                return unit ~= "target"
            end
        end, number == 2 and function(here)
            here:fire("PLAYER_TARGET_CHANGED")
        end or nil)
        game:says(ID, "the same afterwards: " .. word)
    end
end

do -- a fight puts it away, and in a fight nothing is made, shown or changed
    for number = 1, 2 do
        local game = helper()
        gets(game, "nameplate3")
        game:fight(true)
        game:press("thanks-buffback", number)
        check(back(game) == nil, "nothing is made in a fight")
        game:fight(false)
        game:press("thanks-buffback", number)
        check(shown(game), "after it there is a button")
        game:fight(true)
        check(not shown(game) and empty(game), "the next fight puts it away")
        for i = 1, 4 do
            game:press("thanks-buffback", i)
        end
        game.ns.Window.PutBack()
        game:wait(200)
        game:fight(false)
        game:says("thanks-buffback", "a fight began")
        quiet(game, "a fight")
        check(#game.casts == 0, "and nothing was cast")
        -- A fight right after the press. Button 4 has forgotten who it was.
        gets(game, "nameplate3")
        game:press("thanks-buffback", number)
        click(game, function() end)
        game:fight(true)
        game:wait(10)
        game:fight(false)
        quiet(game, "a fight after the press")
    end
end

do -- no such buff, not learned, nobody to buff, out of sight, and nobody presses
    local function says(change, words)
        for number = 1, 2 do
            local game = helper(change)
            game:press("thanks-buffback", number)
            game:says("thanks-buffback", words)
            check(back(game) == nil and not game.ns.byId["thanks-buffback"].running, words .. ": no button")
        end
    end
    says(function(_, game)
        game.class = "WARRIOR"
    end, "your class has no such buff")
    says(function(_, game)
        game.class = Stubs.secret("MAGE")
    end, "your class cannot be read")
    says(function(_, game)
        game.book = { game.book[3] }
    end, "you have not learned Arcane Intellect yet")
    says(function(_, game)
        game.ids.target = nil
    end, "nobody who buffed you is known")
    says(function(_, game)
        game.ids.target = "Creature-hostile"
    end, "nobody who buffed you is known")
    says(function(_, game)
        game.ids.target = game.ids.player
    end, "nobody who buffed you is known")
    for number = 1, 2 do
        -- The nameplate belongs to somebody else by now.
        local game = helper()
        gets(game, "nameplate3")
        game:press("thanks-buffback", number)
        game.ids.nameplate3 = "Player-9-0CCCCCCC"
        check(click(game, function() end).type == nil, "somebody else is not buffed")
        game:says("thanks-buffback", "nothing was cast: they are out of sight now")
        quiet(game, "out of sight")
        game:press("thanks-buffback", number)
        game:says("thanks-buffback", "is out of sight, or cannot be buffed")
        game.ids.nameplate3 = STRANGER
        game:press("thanks-buffback", number)
        game:wait(130)
        game:says("thanks-buffback", "the time was up")
        quiet(game, "nobody pressed")
        check(#game.casts == 0, "and nothing was cast")
    end
end

do -- a tab without probes does not show, as when the game has not yet loaded a new file
    local game = fresh()
    game:enter()
    game.ns.Window.Open()
    check(game.ns.Window.frame.tabs[7]:IsShown(), "the tab Thanks shows")
    for i = #game.ns.probes, 1, -1 do
        if game.ns.probes[i].group == "thanks" then
            check(not game.ns.probes[i].quick, game.ns.probes[i].id .. " is no quick check")
            table.remove(game.ns.probes, i)
        end
    end
    game.ns.Window.Refresh()
    check(not game.ns.Window.frame.tabs[7]:IsShown(), "and not without its file")
end

-- A world with a flight master, DaylightUI's timer and a flight over one stop. Nothing here but the player's own pick
-- and the one button may start, end or change a flight: game.asked counts what was asked of the game.
local function flying(change)
    local game = fresh()
    local env = game.env
    game.asked, game.up, game.control, game.at = {}, false, true, { 0, 0 }
    game.zone, game.sub, game.map = "Ashenvale", "Astranaar", 1440
    local function asks(name)
        env[name] = function()
            table.insert(game.asked, name)
        end
    end
    asks("TakeTaxiNode")
    asks("TaxiRequestEarlyLanding")
    asks("CloseTaxiMap")
    env.UnitOnTaxi = function()
        return game.up
    end
    env.HasFullControl = function()
        return game.control
    end
    env.GetZoneText = function()
        return game.zone
    end
    env.GetSubZoneText = function()
        return game.sub
    end
    env.UnitPosition = function()
        return game.at[1], game.at[2], 0, 1
    end
    env.UnitFactionGroup = function()
        return "Alliance"
    end
    env.NumTaxiNodes = function()
        return 3
    end
    env.GetTaxiMapID = function()
        return 1414
    end
    env.GetNumRoutes = function(slot)
        return slot == 3 and 2 or 1
    end
    env.TaxiGetNodeSlot = function(_, _, source)
        return source and 1 or 2
    end
    local function node(id, slot, name, x, state)
        return { nodeID = id, slotIndex = slot, name = name, state = state, position = { x = x, y = 0.5 } }
    end
    game.nodes = {
        node(28, 1, "Astranaar, Ashenvale", 0.1, 0),
        node(80, 2, "Ratchet, The Barrens", 0.2, 1),
        node(32, 3, "Theramore, Dustwallow Marsh", 0.3, 1),
    }
    env.C_TaxiMap = {
        GetAllTaxiNodes = function(map)
            assert(map == 1414)
            return game.nodes
        end,
    }
    env.C_Map = {
        GetBestMapForUnit = function()
            return game.map
        end,
        GetMapInfoAtPosition = function(_, x)
            return { mapID = 1400 + x * 100, name = "Zone" }
        end,
        GetWorldPosFromMapPos = function(_, at)
            return 1, { x = at.x * 10000, y = 0 }
        end,
    }
    game.character = {}
    local bar = env.CreateFrame("StatusBar", nil, env.UIParent)
    bar:SetMinMaxValues(0, 1)
    env.DaylightUIFlightTimer = { f = { bar = bar } }
    local function hiddenFrame(name)
        env[name] = env.CreateFrame("Frame", nil, env.UIParent)
        env[name]:Hide()
    end
    hiddenFrame("DaylightUIFlightWelcome")
    hiddenFrame("DaylightUIZoneTitle")
    local part = {}
    game.part, game.bar = part, bar
    function part.OnTake() end
    function part.Update() end
    function part.OnEarly() end
    function part.Hops(slot)
        return slot == 3 and { { 28, 80, "Ratchet" }, { 80, 32, "Theramore" } } or nil
    end
    function part.Welcome()
        env.DaylightUIFlightWelcome:Show()
    end
    function part.Welcoming()
        return env.DaylightUIFlightWelcome:IsShown()
    end
    function part.LandEarly()
        env.TaxiRequestEarlyLanding()
        part.OnEarly()
    end
    local getModule = env.DaylightUI.GetModule
    env.DaylightUI.GetModule = function(self, name)
        if name == "QoL" then
            return { ns = { Flight = part }, db = { flightTimer = true } }
        end
        return getModule(self, name)
    end
    env.DaylightUI.DB = {
        Character = function()
            return game.character
        end,
    }
    if change then
        change(env, game)
    end
    game:enter()
    function game.draw()
        for _, frame in ipairs(game.world.frames) do
            if frame._scripts and frame._scripts.OnUpdate and frame:IsVisible() then
                Stubs.runScript(frame, "OnUpdate", 0.1)
            end
        end
    end
    -- Time goes on, with a picture ten times a second.
    function game.pass(seconds)
        for _ = 1, seconds * 10 do
            game:wait(0.1)
            game.draw()
        end
    end
    function game.takeOff()
        game.up, game.control = true, false
        game.character.flight = {
            key = "28>32",
            from = "Astranaar, Ashenvale",
            name = "Theramore, Dustwallow Marsh",
            guess = 20,
            sure = true,
            stops = { 0.5 },
            names = { "Ratchet, The Barrens" },
        }
        part.Update()
    end
    return game
end

local function calm(game, what)
    for _, err in ipairs(game.world.handed) do
        check(false, what .. ": error: " .. tostring(err))
    end
end

do -- the flight map, in its event and a moment later
    local game = flying()
    game:press("fly-map", 1)
    game:says("fly-map", "Waiting. Talk to a flight master now.")
    game:fire("TAXIMAP_OPENED", 1)
    game:says("fly-map", "28 Astranaar = 1410 Zone; 80 Ratchet = 1420 Zone")
    game:says("fly-map", "32 Theramore = 1430 Zone")
    game:says("fly-map", "Ratchet: 80: state 1, 3208: not listed")
    game:says("fly-map", "points listed: 3, with a place in the world: 3")
    game:says("fly-map", "without a pick: 2 of 2")
    check(not game.ns.byId["fly-map"].running, "fly-map ends by itself")
    -- The other continent is added, and its list comes late.
    local nodes = game.nodes
    game.nodes = {}
    game:press("fly-map", 2)
    game:fire("TAXIMAP_OPENED", 1)
    game.nodes = { nodes[1] }
    game:wait(1)
    game:says("fly-map", "Half a second later:")
    game:says("fly-map", "points listed: 1")
    game:says("fly-map", "points listed: 3")
    game:press("fly-map", 1)
    check(not string.find(game:lines("fly-map"), "points listed", 1, true), "Start begins anew")
    game.nodes = {}
    game:fire("TAXIMAP_OPENED", 1)
    game:wait(1)
    game:says("fly-map", "could not be read: the list of points is empty")
    check(#game.asked == 0, "the flight map is only read")
    calm(game, "fly-map")
end

do -- one flight: the way, the air, the landing, all from one button
    local game = flying()
    local env, part = game.env, game.part
    game:press("fly-route", 1)
    for _, id in ipairs({ "fly-route", "fly-air", "fly-land" }) do
        check(game.ns.byId[id].running, id .. " runs")
    end
    game:fire("TAXIMAP_OPENED", 1)
    game.pass(2)
    part.OnTake(3)
    game:says("fly-route", "slot 3. The map had closed before: no")
    game:says("fly-route", "Flight.Hops in our hook: 28 > 80 > 32")
    game:fire("TAXIMAP_CLOSED")
    game:says("fly-route", "The flight map closed 0.00 s after the pick")
    game.pass(1)
    game.takeOff()
    for second = 1, 20 do
        game.pass(1)
        game.at = { 1000 + second * 100, 30 }
        game.bar:SetValue(second / 20)
        if second == 8 then
            game.zone, game.map = "The Barrens", 1413
            game:fire("ZONE_CHANGED_NEW_AREA")
            env.DaylightUIZoneTitle:Show()
        elseif second == 11 then
            env.DaylightUIZoneTitle:Hide()
        end
    end
    game:says("fly-route", "key 28>32, from Astranaar to Theramore, its guess 20 s, sure: true")
    game:says("fly-route", "Its stops: Ratchet. Shares: 0.5000. Each between 0 and 1, and rising: yes")
    check(not game.ns.byId["fly-route"].running, "fly-route ended after the take-off")
    -- As DaylightUI lands: the saved flight goes first, then Update and Welcome in one call.
    game.up = false
    game.character.flight = nil
    part.Update()
    part.Welcome("Theramore")
    game:fire("PLAYER_CONTROL_GAINED")
    game.control = true
    game.pass(3)
    env.DaylightUIFlightWelcome:Hide()
    game.sub = "Foothold Citadel"
    game:fire("ZONE_CHANGED")
    game.pass(9)
    game:says("fly-air", "s: zone The Barrens, map 1413")
    game:says("fly-air", "ZONE_CHANGED_NEW_AREA, GetZoneText now: The Barrens")
    game:says("fly-air", "DaylightUI's zone banner came 1 times")
    game:says("fly-air", "ZONE_CHANGED 0, ZONE_CHANGED_INDOORS 0, ZONE_CHANGED_NEW_AREA 1")
    game:says("fly-air", "Ratchet (80): closest at second")
    game:says("fly-air", "30 yards. DaylightUI's line then at 0.500, its dot at 0.500")
    game:says("fly-air", "Theramore (32): closest")
    game:says("fly-land", "Flight.Update, a saved flight is there: no")
    game:says("fly-land", "Flight.Welcome for Theramore, Welcoming() after it: true")
    game:says("fly-land", "+0.00 s: the taxi flag is gone; zone The Barrens, subzone Astranaar, map 1413")
    game:says("fly-land", "HasFullControl: true")
    game:says("fly-land", "DaylightUI's welcome is hidden")
    game:says("fly-land", "ZONE_CHANGED, zone The Barrens, subzone Foothold Citadel")
    for _, id in ipairs({ "fly-air", "fly-land" }) do
        check(not game.ns.byId[id].running, id .. " has ended")
    end
    -- The hooks stay, and do nothing any more.
    local before = game:lines("fly-route") .. game:lines("fly-land")
    part.OnTake(3)
    part.Welcome("Theramore")
    check(before == game:lines("fly-route") .. game:lines("fly-land"), "nobody listens after the end")
    check(#game.asked == 0, "the whole flight was only watched")
    calm(game, "one flight")
end

do -- a position and a zone that are secret or missing, and a game without DaylightUI's timer
    for _, kind in ipairs({ "secret", "missing" }) do
        local game = flying(function(env, game)
            local function odd()
                if kind == "secret" then
                    return Stubs.secret(5), Stubs.secret(5)
                end
            end
            env.UnitPosition, env.GetZoneText, env.C_Map.GetBestMapForUnit = odd, odd, odd
            env.DaylightUI.GetModule = function() end
            game.part = nil
        end)
        game:press("fly-route", 1)
        game:says("fly-route", "flight timer was not found")
        game:says("fly-route", "Flight.OnTake cannot be watched")
        game.up = true
        game.pass(5)
        game.up = false
        game.pass(12)
        game:says("fly-air", kind == "secret" and "Else: secret" or "Else: gives nothing")
        game:says("fly-land", "the taxi flag is gone; zone " .. (kind == "secret" and "secret" or "nil"))
        calm(game, kind)
    end
end

do -- a flight is changed by one button only, once, and only in the air
    local game = flying()
    for _, p in ipairs(game.ns.probes) do
        if p.group ~= "reload" and p.id ~= "fly-early" then
            for _, up in ipairs({ false, true }) do
                game.up = up
                for i in ipairs(p.steps) do
                    game:press(p.id, i)
                    game.draw()
                    game:wait(5)
                end
            end
        end
    end
    game.ns.Window.Quick()
    game:wait(30)
    check(#game.asked == 0, "no other button touches a flight")
    game.up = false
    game:press("fly-early", 1)
    game:says("fly-early", "you are not on a flight path")
    check(#game.asked == 0, "nothing on the ground")
    game.takeOff()
    game:fight(true)
    game:press("fly-early", 1)
    check(#game.asked == 0, "nothing in a fight")
    game:fight(false)
    game:press("fly-early", 1)
    game:press("fly-early", 1)
    check(#game.asked == 1 and game.asked[1] == "TaxiRequestEarlyLanding", "one press, one question")
    game:fire("ADDON_ACTION_BLOCKED", "DaylightUI_QoL", "TaxiRequestEarlyLanding()")
    game:fire("ADDON_ACTION_BLOCKED", "Another", "Something()")
    game:wait(8)
    game.up = false
    game:wait(2)
    game:says("fly-early", "blamed on DaylightUI_QoL")
    game:says("fly-early", "A word of a block: yes")
    game:says("fly-early", "Landed")
    check(not string.find(game:lines("fly-early"), "Something", 1, true), "others' blocks do not count")
    calm(game, "fly-early")
end

do -- the pictures: made once, hidden at the end and in a fight, and the files are asked about once
    local game = flying()
    local function stages()
        local count = 0
        for _, frame in ipairs(game.world.frames) do
            if frame:IsShown() and frame.GetFrameStrata and frame:GetFrameStrata() == "DIALOG" then
                count = count + 1
            end
        end
        return count
    end
    for i = 1, 5 do
        game:press("fly-strip", i)
        check(stages() == 1, "one thing shows after button " .. i)
        game.pass(20)
    end
    game:says("fly-strip", "for a picture that is there: at once true, 0.1 s: true, 0.5 s: true, 2 s: true")
    game:says("fly-strip", "for a file that is not there: at once false, 0.1 s: false")
    local made = #game.world.frames
    game:press("fly-strip", 6)
    check(stages() == 0, "put away")
    game:press("fly-strip", 1)
    check(#game.world.frames == made, "and nothing is made twice")
    game:fight(true)
    check(stages() == 0, "gone in a fight")
    game:fight(false)
    game:press("fly-book", 1)
    check(stages() == 1, "the gryphons show")
    game.pass(3)
    game:says("fly-book", "FlipBook was set up without an error")
    game:press("fly-book", 2)
    check(stages() == 0, "and go")
    for name in string.gmatch("everlook.blp talrendis.blp ratchet.blp seam.png gryphon.png", "%S+") do
        local file = io.open(DIR .. "Flight/" .. name, "rb")
        check(file ~= nil, name .. " is there")
        if file then
            file:close()
        end
    end
    calm(game, "the pictures")
end

do -- the strip: each speed is what its button says, and it stays on the band
    local game = flying()
    for i, speed in ipairs({ 50, 5, 1, 0.03 }) do
        game:press("fly-strip", i)
        local strip
        for _, frame in ipairs(game.world.frames) do
            if rawget(frame, "band") then
                strip = frame
            end
        end
        check(strip:DoesClipChildren() and #strip.pictures == 3, "it cuts, and has three pictures")
        check(strip.pictures[1]:GetNumMaskTextures() == 0 and strip.pictures[2]:GetNumMaskTextures() == 1, "masks")
        local x = strip.x
        Stubs.runScript(strip, "OnUpdate", 1)
        check(math.abs(strip.x - x - speed) < 1e-9, "the speed " .. speed)
        for _ = 1, 100 do
            Stubs.runScript(strip, "OnUpdate", 1)
            check(strip.x >= 0 and strip.x <= 820, "on the band")
        end
    end
    calm(game, "the strip")
end

do -- a figure for what carries you
    local game = flying()
    game:press("fly-creature", 1)
    game:says("fly-creature", "you are not on a flight path")
    game.takeOff()
    game:press("fly-creature", 1)
    game:wait(4)
    game:says("fly-creature", "Flight 28>32, faction Alliance: display id 1147, model file 1000")
    calm(game, "fly-creature")
end

do -- what runs each frame makes nothing: neither the strip nor the watch for the landing
    local game = flying()
    game:press("fly-strip", 2)
    game:press("fly-land", 1)
    game.takeOff()
    game.draw()
    local scripts = {}
    for _, frame in ipairs(game.world.frames) do
        local fn = frame._scripts and frame._scripts.OnUpdate
        if fn and (rawget(frame, "band") or frame == game.ns.byId["fly-land"].frame) then
            scripts[#scripts + 1] = { frame, fn }
        end
    end
    check(#scripts == 2, "both run")
    if jit then
        jit.off()
        jit.flush()
    end
    -- SetPoint of the stub makes a table; the game's does not.
    for _, one in ipairs(scripts) do
        if rawget(one[1], "band") then
            one[1].band.SetPoint = function() end
        end
        one[2](one[1], 0.01)
        collectgarbage("collect")
        collectgarbage("stop")
        local before = collectgarbage("count")
        for _ = 1, 1000 do
            one[2](one[1], 0.01)
        end
        local grown = collectgarbage("count") - before
        collectgarbage("restart")
        check(grown < 1, "a thousand frames made " .. grown .. " KB")
    end
    if jit then
        jit.on()
    end
end

-- The window has room for these, by its measures in Window.lua.
for _, p in ipairs(new(rich).ns.probes) do
    check(#p.title <= 50, p.id .. ": title " .. #p.title)
    check(#p.text <= 560, p.id .. ": text " .. #p.text)
    check(#p.steps <= 6 and #(p.choices or {}) <= 6, p.id .. ": buttons")
    check(#(p.question or "") <= 110, p.id .. ": question " .. #(p.question or ""))
    for _, step in ipairs(p.steps) do
        check(#step.label <= (#p.steps > 3 and 28 or 44), p.id .. ": label " .. step.label)
    end
    for _, choice in ipairs(p.choices or {}) do
        check(#choice <= 32, p.id .. ": choice " .. choice)
    end
end

-- Nothing that ships knows of the probe.
for _, file in ipairs({ "scripts/addons.ts", "scripts/build.ts", "release-please-config.json" }) do
    local handle = assert(io.open(file))
    check(not string.find(handle:read("*a"), "LustreProbe", 1, true), file .. " must not name the probe")
    handle:close()
end

print(string.format("%d checks, %d failed", checks, failures))
os.exit(failures == 0 and 0 or 1)
