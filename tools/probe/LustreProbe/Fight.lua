-- Probes that listen to a fight with easy hostile mobs: combat-text.md, and two of lightning-bug.md.
-- The amount of a hit is always secret. It goes into the game's own text calls and nowhere else.
local _, ns = ...

local Show, Call, Line = ns.Show, ns.Call, ns.Line

local SCHOOLS = { 2, 4, 8, 16, 32, 64 } -- holy, fire, nature, frost, shadow, arcane

-- ---------------------------------------------------------------------------------------------------------------------
-- The large number beside the middle of the screen, with a picture that hangs from it

local big

local function showBig(p)
    if not big then
        big = CreateFrame("Frame", nil, UIParent)
        big:SetSize(10, 10)
        big:SetPoint("CENTER", UIParent, "CENTER", 260, 60)
        big.number = big:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        big.number:SetPoint("LEFT", big, "LEFT", 0, 0)
        big.icon = big:CreateTexture(nil, "OVERLAY")
        big.icon:SetSize(28, 28)
        -- It hangs from a text that will be secret, on purpose: that is what we want to know.
        local ok, err = pcall(big.icon.SetPoint, big.icon, "RIGHT", big.number, "LEFT", -4, 0)
        if not ok then
            Line(p, "A picture cannot hang from the number: %s", Show(err))
        end
        big.count = big:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        big.count:SetPoint("TOPLEFT", big, "BOTTOMLEFT", 0, -16)
    end
    big.number:SetText("")
    big.icon:SetTexture(nil)
    big.count:SetText("Our count: 0")
    big:Show()
end

local function hideBig()
    if big then
        big:Hide()
    end
end

-- "120 ABSORB", or only "ABSORB" when the number is zero.
local function writeAmount(amount, flag)
    local a, text = Call("C_StringUtil.TruncateWhenZero", amount)
    if not a then
        return false, text
    end
    local b, wrapped = Call("C_StringUtil.WrapString", text, "", " ")
    if not b then
        return false, wrapped
    end
    return pcall(big.number.SetFormattedText, big.number, "%s%s", wrapped, ns.IsSecret(flag) and "" or flag or "")
end

-- ---------------------------------------------------------------------------------------------------------------------
-- Hits and casts

local function newWatch()
    return { hits = 0, kinds = {}, order = {}, casts = {}, castOrder = {}, trouble = {} }
end

-- Each kind of trouble once, or a fight would fill the answer with it.
local function trouble(p, w, where, err)
    local words = where .. ": " .. Show(err)
    if not w.trouble[words] then
        w.trouble[words] = true
        Line(p, words)
    end
end

local function onHit(p, w, _, action, flag, amount, school)
    w.hits = w.hits + 1
    local words = string.format(
        "%s, flag %s, school %s, amount %s",
        Show(action),
        Show(flag),
        Show(school),
        ns.IsSecret(amount) and "secret" or "plain"
    )
    if not w.kinds[words] then
        w.kinds[words] = 0
        w.order[#w.order + 1] = words
    end
    w.kinds[words] = w.kinds[words] + 1
    big.count:SetText(string.format("Our count: %d", w.hits))
    local ok, err = writeAmount(amount, flag)
    if not ok then
        trouble(p, w, "Showing the number", err)
    end
    -- The first hit after a cast tells how late it comes. One before its cast, in the same moment, is counted there.
    local now = GetTime()
    w.lastHit = now
    local cast = w.last
    if cast and not cast.hitSeen then
        cast.hitSeen = true
        local spell = cast.spell
        local late = now - cast.at
        spell.late[#spell.late + 1] = late == 0 and "same moment" or string.format("%.3f s", late)
    end
end

-- Which schools the spell's own text names.
local function schoolsOf(spellId)
    local ok, text = Call("C_Spell.GetSpellDescription", spellId)
    if not ok or ns.IsSecret(text) then
        return "text " .. Show(text)
    elseif type(text) ~= "string" or text == "" then
        Call("C_Spell.RequestLoadSpellData", spellId)
        return nil
    end
    local found = {}
    for _, bit in ipairs(SCHOOLS) do
        local _, word = Call("C_Spell.GetSchoolString", bit)
        if type(word) == "string" and not ns.IsSecret(word) and word ~= "" and string.find(text, word, 1, true) then
            found[#found + 1] = word
        end
    end
    return #found > 0 and table.concat(found, " and ") or "none"
end

local function onCast(p, w, _, _, spellId)
    if ns.IsSecret(spellId) then
        w.secretCasts = (w.secretCasts or 0) + 1
        return
    elseif type(spellId) ~= "number" then
        return
    end
    local spell = w.casts[spellId]
    if not spell then
        local _, name = Call("C_Spell.GetSpellName", spellId)
        local _, harmful = Call("C_Spell.IsSpellHarmful", spellId)
        spell = { name = Show(name), harmful = Show(harmful), count = 0, late = {}, before = 0 }
        w.casts[spellId] = spell
        w.castOrder[#w.castOrder + 1] = spellId
    end
    spell.count = spell.count + 1
    spell.schools = spell.schools or schoolsOf(spellId)
    local now = GetTime()
    if w.lastHit == now then
        spell.before = spell.before + 1
    end
    w.last = { at = now, spell = spell }
    local ok, file = Call("C_Spell.GetSpellTexture", spellId)
    if ok then
        big.icon:SetTexture(file)
    else
        trouble(p, w, "GetSpellTexture", file)
    end
end

local function summary(p, w)
    Line(p, "Hits on the target that we heard: %d", w.hits)
    for _, words in ipairs(w.order) do
        Line(p, "%d x %s", w.kinds[words], words)
    end
    for _, id in ipairs(w.castOrder) do
        local spell = w.casts[id]
        local late = {}
        for i = 1, math.min(6, #spell.late) do
            late[i] = spell.late[i]
        end
        Line(
            p,
            'Spell %d "%s", %d x, harmful %s, its text names: %s. First hit after it: %s. Hit came first: %d',
            id,
            spell.name,
            spell.count,
            spell.harmful,
            spell.schools or "no text yet",
            #late > 0 and table.concat(late, ", ") or "none",
            spell.before
        )
    end
    if w.secretCasts then
        Line(p, "Casts whose number was secret: %d", w.secretCasts)
    end
end

local function listen(p)
    local w = newWatch()
    p.watch = w
    showBig(p)
    ns.On(p, "UNIT_COMBAT", function(...)
        onHit(p, w, ...)
    end, "target")
    ns.On(p, "UNIT_SPELLCAST_SUCCEEDED", function(...)
        onCast(p, w, ...)
    end, "player")
    for slot = 16, 18 do
        local ok, file = Call("GetInventoryItemTexture", "player", slot)
        Line(p, "Picture of weapon slot %d: %s", slot, ok and (file and "there" or "none") or Show(file))
    end
end

local function finish(p)
    local w = p.watch
    p.watch = nil
    hideBig()
    if w then
        summary(p, w)
    end
end

ns.Probe({
    id = "hit-numbers",
    group = "fight",
    title = "Numbers over your target",
    plan = "combat-text, probes 1, 2, 3, 6; lightning-bug, probe 5",
    text = "Leave your group. Press Start, then fight two or three easy hostile mobs: plain swings, each damage spell "
        .. "once, and a spell over time if you have one. Right of the middle stands each hit as we see it, with the "
        .. "picture of your last spell, and our count below. Count the game's own numbers on your target too. Then press "
        .. "Stop.",
    steps = {
        {
            label = "Start",
            combat = "out",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                ns.Run(p)
                listen(p)
                -- In the middle of a fight, once: can the profiler's numbers be read there?
                ns.On(p, "PLAYER_REGEN_DISABLED", function()
                    if not p.profiled then
                        p.profiled = true
                        ns.After(p, 2, function()
                            ns.Profile(p)
                        end)
                    end
                end)
            end,
        },
        {
            label = "Stop",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = function(p)
        p.profiled = nil
        finish(p)
    end,
    question = "The game's numbers and ours, and the picture left of our number:",
    choices = {
        "Same count, picture was there",
        "Same count, no picture",
        "Ours missed some",
        "Ours had more",
        "A 0 stood before a word",
    },
})

ns.Probe({
    id = "hit-numbers-off",
    group = "fight",
    title = "The same with the game's combat text off",
    plan = "combat-text, probe 1, second part",
    text = 'Press Start: the game\'s setting "combat text" goes off until you press Stop. Fight one easy hostile mob. '
        .. "Our count should still go up. Stop, a logout or ten minutes put the setting back.",
    steps = {
        {
            label = "Start",
            combat = "out",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                if not ns.HoldCVar(p, "enableFloatingCombatText", "0") then
                    return
                end
                ns.Run(p)
                listen(p)
            end,
        },
        {
            label = "Stop",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = function(p)
        if p.watch then
            local _, now = Call("C_CVar.GetCVar", "enableFloatingCombatText")
            Line(
                p,
                "The setting was still off at the end: %s",
                ns.Same(now, "0") and "yes" or "no, somebody changed it"
            )
        end
        finish(p)
    end,
    question = "Did our count go up?",
    choices = { "Yes, with each hit", "Yes, but it missed some", "No" },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- Hiding the game's numbers

local DAMAGE = "floatingCombatTextCombatDamage_v2"

ns.Probe({
    id = "hide-numbers",
    group = "fight",
    title = "Hiding the game's damage numbers",
    plan = "combat-text, probe 4, first part",
    text = "Press Hide them, and hit an easy hostile mob: the damage numbers over it should be gone at once, and other "
        .. "combat text should still be there. Put them back gives you your own setting again.",
    steps = {
        {
            label = "Hide them",
            combat = "out",
            fn = function(p)
                ns.Begin(p)
                local _, was = Call("C_CVar.GetCVar", DAMAGE)
                Line(p, "Before: %s", Show(was))
                if ns.HoldCVar(p, DAMAGE, "0") then
                    Line(p, "Set to 0.")
                    ns.Run(p)
                end
            end,
        },
        {
            label = "Put them back",
            fn = function(p)
                ns.Stop(p)
                local _, now = Call("C_CVar.GetCVar", DAMAGE)
                Line(p, "After: %s", Show(now))
            end,
        },
    },
    question = "What happened to the numbers?",
    choices = {
        "Gone at once, the rest stayed",
        "Gone, and other text too",
        "Gone only later",
        "They stayed",
        "I had none before",
    },
})

local keeps = ns.Probe({
    id = "logout-write",
    group = "fight",
    title = "Does a setting written at logout last?",
    plan = "combat-text, probe 4, second part",
    text = "Press Prepare: the setting for the game's damage numbers is turned over. Within ten "
        .. "minutes, log out to the character list and come back with the same character. At logout the probe writes "
        .. "your own setting back, and after the login it looks whether the game has kept that. If not, it puts it back then.",
    steps = {
        {
            label = "Prepare",
            combat = "out",
            fn = function(p)
                ns.Stop(p) -- pressed twice: from the player's own setting again, not from ours
                ns.Begin(p)
                local _, now = Call("C_CVar.GetCVar", DAMAGE)
                local other = ns.Same(now, "0") and "1" or "0"
                if ns.HoldCVar(p, DAMAGE, other) then
                    ns.char.logoutTest = { old = ns.char.hold.cvars[DAMAGE].old, ours = other }
                    Line(p, "Ready. Now log out and come back.")
                    ns.Run(p)
                end
            end,
        },
        {
            label = "Do not do it",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = function()
        ns.char.logoutTest = nil
    end,
})

ns.atLogin[#ns.atLogin + 1] = function(reloaded)
    local test = ns.char.logoutTest
    if not test then
        return
    end
    ns.char.logoutTest = nil
    local _, now = Call("C_CVar.GetCVar", DAMAGE)
    local after = reloaded and "a reload" or "a login"
    if ns.Same(now, test.old) then
        Line(keeps, "After %s: the write at logout was kept.", after)
    elseif ns.Same(now, test.ours) then
        Line(keeps, "After %s: the write at logout was lost. It is put back now.", after)
    else
        Line(keeps, "After %s: the setting is %s, which neither of us wrote.", after, Show(now))
    end
end

-- ---------------------------------------------------------------------------------------------------------------------
-- The picture of a buff whose name is secret

local OWN_TEXT = { SPELL_ACTIVE = true, SPELL_AURA_START = true, SPELL_AURA_START_HARMFUL = true }

ns.Probe({
    id = "buff-picture",
    group = "fight",
    title = "The picture of a new buff",
    plan = "combat-text, probe 5",
    text = "Press Start: three settings of the game's combat text go on until you press Stop. Buff yourself. If your "
        .. "class has a spell that lights up in a fight, fight an easy hostile mob until it does. Look right of the "
        .. "middle of the screen: is the picture of that buff or spell there?",
    steps = {
        {
            label = "Start",
            combat = "out",
            fn = function(p)
                if p.running then
                    return
                end
                ns.Begin(p)
                for _, name in ipairs({
                    "enableFloatingCombatText",
                    "floatingCombatTextAuras_v2",
                    "floatingCombatTextReactives_v2",
                }) do
                    ns.HoldCVar(p, name, "1")
                end
                ns.Run(p)
                showBig(p)
                big.count:SetText("Waiting for a buff")
                p.seen = {}
                ns.On(p, "COMBAT_TEXT_UPDATE", function(kind)
                    if ns.IsSecret(kind) then
                        kind = "a secret kind"
                    end
                    local words
                    if OWN_TEXT[kind] then
                        local ok, name = Call("C_CombatText.GetCurrentEventInfo")
                        if not ok then
                            words = "GetCurrentEventInfo: " .. Show(name)
                        else
                            local fine, file = Call("C_Spell.GetSpellTexture", name)
                            words = string.format(
                                "name %s, picture %s",
                                ns.IsSecret(name) and "secret" or "readable",
                                    -- type() may be asked of a secret, a comparison may not.
                                not fine and Show(file)
                                    or type(file) == "nil" and "none"
                                    or ns.IsSecret(file) and "secret"
                                    or "readable"
                            )
                            if fine then
                                big.icon:SetTexture(file)
                                big.count:SetText("A buff or spell came")
                            end
                        end
                    end
                    words = Show(kind) .. (words and ": " .. words or "")
                    if not p.seen[words] then
                        p.seen[words] = true
                        Line(p, words)
                    end
                end)
            end,
        },
        {
            label = "Stop",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = hideBig,
    question = "Which picture did you see?",
    choices = { "The right one", "A wrong one", "A question mark or green square", "None" },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- lightning-bug.md, probe 7

local locked -- a protected button of our own, made at login: what we try to hide in a fight

ns.atLogin[#ns.atLogin + 1] = function()
    if locked or InCombatLockdown() then
        return
    end
    locked = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    locked:SetSize(1, 1)
    locked:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    locked:EnableMouse(false)
    locked:SetAlpha(0)
    locked:Show()
end

ns.Probe({
    id = "blocked-stack",
    group = "fight",
    title = "Does a refused action say where it came from?",
    plan = "lightning-bug, probe 7",
    text = "Attack an easy hostile mob. In the fight, press Try it: the probe tries to hide an invisible button of its "
        .. "own, which the game refuses. Nothing of yours is touched. Lightning Bug may show it as blocked, by "
        .. "LustreProbe. Open it after the fight and look at its stack.",
    steps = {
        {
            label = "Try it",
            combat = "in",
            fn = function(p)
                ns.Begin(p)
                if not locked then
                    Line(p, "The button is missing, as you logged in during a fight. /reload out of a fight.")
                    return
                end
                local heard
                local function blocked(event)
                    return function(who, call)
                        if ns.IsSecret(who) or who ~= ns.NAME then
                            return
                        end
                        heard = true
                        Line(p, "%s, call %s", event, Show(call))
                        local stack = type(debugstack) == "function" and debugstack(1) or nil
                        if ns.IsSecret(stack) or type(stack) ~= "string" then
                            Line(p, "The stack: %s", Show(stack))
                            return
                        end
                        local at = 0
                        for row in string.gmatch(stack, "[^\n]+") do
                            at = at + 1
                            if at <= 8 then
                                Line(p, "Stack %d: %s", at, Show(row))
                            end
                        end
                        Line(
                            p,
                            "The line that asked is in it: %s",
                            string.find(stack, "TryToHide", 1, true) and "yes" or "look at the rows above"
                        )
                    end
                end
                ns.On(p, "ADDON_ACTION_BLOCKED", blocked("ADDON_ACTION_BLOCKED"))
                ns.On(p, "ADDON_ACTION_FORBIDDEN", blocked("ADDON_ACTION_FORBIDDEN"))
                local function TryToHide()
                    locked:Hide()
                end
                local ok, err = pcall(TryToHide)
                if not ok then
                    Line(p, "The call raised an error: %s", Show(err))
                end
                ns.Run(p, 5)
                ns.After(p, 1, function()
                    if not heard then
                        Line(p, "No event came. The button is still shown: %s", Show(locked:IsShown()))
                    end
                    ns.Stop(p)
                end)
            end,
        },
    },
    question = "What does Lightning Bug show for it?",
    choices = { "A stack with lines", "No useful stack", "Nothing at all", "I do not have it" },
})
