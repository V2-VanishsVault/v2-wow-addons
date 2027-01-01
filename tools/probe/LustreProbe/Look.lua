-- Probes the player judges by eye, out of a fight: the ends of frames, long texts, tooltips, and what a new look costs.
local _, ns = ...

local Show, Call, Line = ns.Show, ns.Call, ns.Line

-- ---------------------------------------------------------------------------------------------------------------------
-- unit-shapes.md

local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local dressed = {} -- masks of DaylightUI that wear our picture: { mask = ..., was = its own picture }

local function undress()
    for i = #dressed, 1, -1 do
        local one = dressed[i]
        -- The same wrapping DaylightUI gives these masks.
        one.mask:SetTexture(one.was, "CLAMP", "CLAMP")
        dressed[i] = nil
    end
end

ns.Probe({
    id = "shape-ends",
    group = "look",
    title = "A round end on your unit frame",
    plan = "unit-shapes, probe 1",
    text = "Your own DaylightUI frame must have its slanted right end (Unit Frames, Player). Press Show and look at the "
        .. "right end of its bars. The border may look torn; that is expected. Put back takes it away. If the frame "
        .. "still looks odd after that, /reload makes it whole.",
    steps = {
        {
            label = "Show",
            combat = "out",
            fn = function(p)
                undress()
                ns.Begin(p)
                local host = ns.Find("DaylightUI")
                if type(host) ~= "table" then
                    Line(p, "DaylightUI is not loaded.")
                    return
                end
                local ok, clips = pcall(function()
                    local unit = host:GetModule("UnitFrames").ns.frames.player
                    return host.Style.GetSlant(unit).clips
                end)
                if not ok or not ns.IsTable(clips) then
                    Line(p, "No slanted end was found: %s", Show(clips))
                    return
                end
                ns.Run(p, 300)
                local seen, strange = {}, 0
                for _, clip in ipairs(clips) do
                    local mask = type(clip.masked) == "table" and clip.masked.right
                    if mask and not seen[mask] then
                        seen[mask] = true
                        local read, was = pcall(mask.GetTexture, mask)
                        if read and not ns.IsSecret(was) and was ~= nil then
                            dressed[#dressed + 1] = { mask = mask, was = was }
                            mask:SetTexture(ROUND, "CLAMP", "CLAMP") -- as the plan wraps its pictures
                        else
                            strange = strange + 1
                        end
                    end
                end
                Line(p, "Masks changed: %d. Left alone, as their picture cannot be read: %d", #dressed, strange)
            end,
        },
        {
            label = "Put back",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = undress,
    question = "What does the right end look like?",
    choices = { "Round", "Nothing changed", "The end is gone", "A box is drawn" },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- ADR-0179: the portrait that steps out of its frame

-- The player's portrait in DaylightUI, and what Lustre hung under it: a root with two frames that cut, the lower one
-- first, each with a model. Gives nil and the reason when it is not there.
local function findPop()
    local ok, portrait = pcall(function()
        return ns.Find("DaylightUI"):GetModule("UnitFrames").ns.frames.player.portrait
    end)
    if not ok or not ns.IsTable(portrait) or not ns.IsTable(portrait.model) then
        return nil, "DaylightUI's portrait of you was not found."
    end
    for _, root in ipairs({ portrait:GetChildren() }) do
        local parts = {}
        for _, part in ipairs({ root:GetChildren() }) do
            if ns.IsTable(part.as) and part.as.portrait == part and ns.IsTable(part.model) then
                parts[#parts + 1] = part
            end
        end
        if #parts == 2 and root:IsShown() then
            return { portrait = portrait, own = portrait.model, root = root, lower = parts[1], upper = parts[2] }
        end
    end
    return nil, 'Nothing steps out. Turn on "Step out of the frame" for your portrait in Lustre, and 3D in DaylightUI.'
end

local undoPop -- puts back the one change that is made now
local cutBox -- a plain frame of ours

local function putPopBack()
    local undo = undoPop
    undoPop = nil
    if undo then
        undo()
    end
end

-- As DaylightUI sets up its own model.
local function refill(pop)
    local own = pop.own
    local _, UF = pcall(function()
        return ns.Find("DaylightUI"):GetModule("UnitFrames").ns.UF
    end)
    local closer = ns.IsTable(UF) and type(UF.MODEL_CLOSER) == "number" and UF.MODEL_CLOSER or 0.92
    own:SetUnit("player")
    own:SetPortraitZoom(1)
    own:SetCamDistanceScale(closer)
    own:SetFacing(0)
end

-- Each makes one change. It gives the function that takes it back, or nil and why it was not made.
local popChanges = {
    empty = function(pop)
        pop.own:ClearModel()
        return function()
            refill(pop)
        end
    end,
    level = function(pop)
        local lower, model = pop.lower, pop.lower.model
        local was, inner = lower:GetFrameLevel(), model:GetFrameLevel()
        lower:SetFrameLevel(was + 1)
        model:SetFrameLevel(inner) -- it may have moved along
        return function()
            lower:SetFrameLevel(was)
            model:SetFrameLevel(inner)
        end
    end,
    box = function(pop)
        local lower, points = pop.lower, {}
        for i = 1, lower:GetNumPoints() do
            local point = { lower:GetPoint(i) }
            for k = 1, 5 do
                if ns.IsSecret(point[k]) then
                    return nil, "its place is secret"
                end
            end
            points[i] = point
        end
        local wide, high = pop.own:GetSize()
        local _, _, _, x, y = pop.own:GetPoint(1)
        for _, value in ipairs({ wide, high, x, y }) do
            if ns.IsSecret(value) then
                return nil, "the model's size or place is secret"
            end
        end
        cutBox = cutBox or CreateFrame("Frame", nil, pop.root)
        cutBox:SetSize(wide, high)
        cutBox:ClearAllPoints()
        cutBox:SetPoint("CENTER", pop.portrait, "CENTER", x or 0, y or 0)
        cutBox:Show()
        lower:ClearAllPoints()
        lower:SetPoint("BOTTOMLEFT", cutBox, "BOTTOMLEFT", 0, 0)
        lower:SetPoint("TOPRIGHT", cutBox, "RIGHT", 0, 1)
        return function()
            lower:ClearAllPoints()
            for _, point in ipairs(points) do
                lower:SetPoint(point[1], point[2], point[3], point[4], point[5])
            end
            cutBox:Hide()
        end
    end,
    alpha = function(pop)
        local model = pop.lower.model
        local was, want = model:GetAlpha(), pop.upper.model:GetAlpha()
        if ns.IsSecret(was) or ns.IsSecret(want) then
            return nil, "the opacity is secret"
        end
        model:SetAlpha(0)
        model:SetAlpha(want)
        return function()
            model:SetAlpha(was)
        end
    end,
}

local function startPop(p)
    if not p.running then
        ns.Begin(p)
        ns.Run(p, 600)
        ns.On(p, "PLAYER_REGEN_DISABLED", function()
            Line(p, "A fight began, so all is put back.")
            ns.Stop(p)
        end)
    end
end

-- A button that puts the last change back and makes this one.
local function popStep(label, change)
    return {
        label = label,
        combat = "out",
        fn = function(p)
            startPop(p)
            putPopBack()
            local pop, missing = findPop()
            if not pop then
                Line(p, missing)
                ns.Stop(p)
                return
            end
            local undo, why = popChanges[change](pop)
            undoPop = undo
            Line(p, "%s: %s", label, undo and "done, look now" or "not done, " .. why)
        end,
    }
end

-- What a method of a frame answers, each value on its own: any may be secret, missing or an error.
local function answerOf(region, method)
    local fn = region[method]
    if type(fn) ~= "function" then
        return "missing"
    end
    local out = { pcall(fn, region) }
    if not out[1] then
        return "error"
    end
    local words = {}
    for i = 2, math.max(2, table.maxn(out)) do
        local value = out[i]
        local plain = not ns.IsSecret(value) and type(value) == "number"
        words[#words + 1] = plain and string.format("%.4g", value) or Show(value)
    end
    return table.concat(words, " ")
end

local function tellPop(p)
    local pop, missing = findPop()
    if not pop then
        Line(p, missing)
        return
    end
    local list = {
        { "portrait", pop.portrait },
        { "ring", pop.portrait.top },
        { "root", pop.root },
        { "DaylightUI's model", pop.own },
        { "lower", pop.lower },
        { "lower model", pop.lower.model },
        { "upper", pop.upper },
        { "upper model", pop.upper.model },
    }
    local names = {}
    for _, one in ipairs(list) do
        if ns.IsTable(one[2]) then
            names[one[2]] = one[1]
        end
    end
    local function nameOf(region)
        if ns.IsSecret(region) then
            return "secret"
        end
        return region == nil and "nothing" or names[region] or region == cutBox and "the box" or "another frame"
    end
    for _, one in ipairs(list) do
        local name, region = one[1], one[2]
        if ns.IsTable(region) then
            Line(
                p,
                "%s: level %s, %s, shown %s, visible %s, alpha %s, in all %s, scale %s, cuts %s, flat %s",
                name,
                answerOf(region, "GetFrameLevel"),
                answerOf(region, "GetFrameStrata"),
                answerOf(region, "IsShown"),
                answerOf(region, "IsVisible"),
                answerOf(region, "GetAlpha"),
                answerOf(region, "GetEffectiveAlpha"),
                answerOf(region, "GetEffectiveScale"),
                answerOf(region, "DoesClipChildren"),
                answerOf(region, "GetEffectivelyFlattensRenderLayers")
            )
            local points = {}
            local counted, count = pcall(region.GetNumPoints, region)
            for i = 1, counted and not ns.IsSecret(count) and count or 0 do
                local ok, point, to, other, x, y = pcall(region.GetPoint, region, i)
                points[i] = "error"
                if ok then
                    local at = string.format("%s to %s of %s", Show(point), Show(other), nameOf(to))
                    points[i] = string.format("%s %s %s", at, Show(x), Show(y))
                end
            end
            Line(
                p,
                "%s: size %s, rect %s, parent %s, points: %s%s",
                name,
                answerOf(region, "GetSize"),
                answerOf(region, "GetRect"),
                nameOf(region:GetParent()),
                table.concat(points, "; "),
                region:GetObjectType() == "PlayerModel" and ", file " .. answerOf(region, "GetModelFileID") or ""
            )
        end
    end
end

ns.Probe({
    id = "pop-lower",
    group = "look",
    title = "The lower half of your 3D portrait",
    plan = "ADR-0179",
    text = 'Lustre, Portraits, 3D portrait: "Step out of the frame" must be on for your portrait. Look at the portrait '
        .. "on your own frame: its lower half is missing. Press the first four buttons one after another and look at it "
        .. "after each. Each takes the one before back. Write down the numbers once while it is wrong.",
    steps = {
        popStep("Empty the third figure", "empty"),
        popStep("Lower half one level up", "level"),
        popStep("Cut it by a plain box", "box"),
        popStep("Set its opacity again", "alpha"),
        {
            label = "Write down the numbers",
            combat = "out",
            fn = function(p)
                startPop(p)
                tellPop(p)
            end,
        },
        {
            label = "Put back",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = putPopBack,
    question = "Which button brought the lower half back?",
    choices = { "Empty the third figure", "One level up", "Plain box", "Opacity", "None", "It was never missing" },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- presets.md

ns.Probe({
    id = "preset-time",
    group = "look",
    title = "How long does a new look take?",
    plan = "presets, probe 1",
    text = "Open Lustre's Presets page first. Then press Measure, wait three seconds, and use a look that changes much. "
        .. "Use a second one some seconds later, then Undo. Without that page, pick another theme in DaylightUI: that "
        .. "shows at least what its own redraw costs. It ends by itself after 30 seconds.",
    steps = {
        {
            label = "Measure",
            combat = "out",
            fn = function(p)
                ns.Begin(p)
                ns.Run(p, 60)
                ns.On(p, "PLAYER_REGEN_DISABLED", function()
                    Line(p, "A fight began. Do it again out of a fight.")
                    ns.Stop(p)
                end)
                local time, calm, calmFrames, worst = 0, 0, 0, {}
                p.frame:SetScript(
                    "OnUpdate",
                    ns.Guard(p, function(_, elapsed)
                        time = time + elapsed
                        if time < 3 then
                            calm, calmFrames = calm + elapsed, calmFrames + 1
                            return
                        elseif time < 30 then
                            if elapsed > 0.03 then
                                worst[#worst + 1] = { elapsed * 1000, time }
                            end
                            return
                        end
                        table.sort(worst, function(a, b)
                            return a[1] > b[1]
                        end)
                        Line(p, "A frame at rest: %.1f ms", calm / math.max(1, calmFrames) * 1000)
                        Line(p, "Frames over 30 ms: %d", #worst)
                        for i = 1, math.min(6, #worst) do
                            Line(p, "%.0f ms, at second %.1f", worst[i][1], worst[i][2])
                        end
                        ns.Stop(p)
                    end)
                )
            end,
        },
        {
            label = "Stop",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    question = "What did you change?",
    choices = { "Looks of Lustre", "A theme of DaylightUI", "Nothing" },
})

-- 8,000 letters without a pattern, so that a missing piece shows.
local function longText()
    local out = {}
    for i = 1, 800 do
        out[i] = string.format("%05d-abc ", i * 37 % 99991)
    end
    return table.concat(out)
end

local boxes -- the two boxes of the next probe

local function makeBoxes(p)
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(420, 110)
    holder:SetPoint("TOP", UIParent, "TOP", 0, -40)
    holder:SetFrameStrata("FULLSCREEN_DIALOG")
    holder:EnableMouse(true)
    local back = holder:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints(holder)
    back:SetColorTexture(0.05, 0.05, 0.07, 0.95)
    local function label(text, y)
        local fs = holder:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", holder, "TOPLEFT", 12, y)
        fs:SetText(text)
    end
    label("Click here, select all, copy:", -8)
    label("Click here and paste. DaylightUI's own kind of box:", -56)
    local from = CreateFrame("EditBox", nil, holder, "InputBoxTemplate")
    from:SetAutoFocus(false)
    from:SetMaxLetters(0)
    from:SetSize(380, 22)
    from:SetPoint("TOPLEFT", holder, "TOPLEFT", 18, -24)
    from:SetScript("OnEscapePressed", from.ClearFocus)
    local ok, to = Call("DaylightUI.API.Input", holder, {})
    if not ok or not ns.IsTable(to) then
        Line(p, "DaylightUI's box: %s. A plain box of the game stands in.", Show(to))
        to = CreateFrame("EditBox", nil, holder, "InputBoxTemplate")
        to:SetAutoFocus(false)
        to:SetHeight(22)
        to:SetScript("OnEscapePressed", to.ClearFocus)
    end
    to:SetWidth(380)
    to:SetPoint("TOPLEFT", holder, "TOPLEFT", 18, -72)
    return { holder = holder, from = from, to = to }
end

ns.Probe({
    id = "preset-paste",
    group = "look",
    title = "A long text in DaylightUI's box",
    plan = "presets, probe 3",
    text = "Press Show. Two boxes appear at the top of the screen. Click the upper one, select all and copy. Click the "
        .. "lower one and paste. Then press Compare.",
    steps = {
        {
            label = "Show",
            combat = "out",
            fn = function(p)
                ns.Begin(p)
                boxes = boxes or makeBoxes(p)
                ns.Run(p, 300)
                boxes.holder:Show()
                boxes.from:SetText(longText())
                boxes.to:SetText("")
                local _, most = pcall(function()
                    return boxes.to:GetMaxLetters()
                end)
                Line(p, "The lower box takes at most (0 is no limit): %s", Show(most))
            end,
        },
        {
            label = "Compare",
            fn = function(p)
                if not (boxes and p.running) then
                    Line(p, "Press Show first.")
                    return
                end
                local want, got = longText(), boxes.to:GetText()
                if ns.IsSecret(got) or type(got) ~= "string" then
                    Line(p, "The text of the lower box: %s", Show(got))
                    return
                end
                Line(
                    p,
                    "Pasted by hand: %d of %d letters, %s",
                    #got,
                    #want,
                    got == want and "the same" or "not the same"
                )
                boxes.to:SetText(want)
                got = boxes.to:GetText()
                Line(p, "Written by the AddOn: %d of %d letters", type(got) == "string" and #got or 0, #want)
                ns.Stop(p)
            end,
        },
        {
            label = "Hide",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = function()
        if boxes then
            boxes.from:ClearFocus()
            boxes.to:ClearFocus()
            boxes.to:SetText("")
            boxes.holder:Hide()
        end
    end,
    question = "Did the game stop for a moment when you pasted?",
    choices = { "No", "A little", "Yes, clearly" },
})

-- ---------------------------------------------------------------------------------------------------------------------
-- lustre-tooltips.md

-- Whose card it is, in words that name nobody.
local function whose(unit)
    for _, ask in ipairs({
        { "you", "UnitIsUnit", unit, "player" },
        { "in your group", "UnitInParty", unit },
        { "another player", "UnitIsPlayer", unit },
    }) do
        local ok, yes = Call(ask[2], ask[3], ask[4])
        if ok and ns.IsSecret(yes) then
            return "who it is: secret"
        elseif ok and yes then
            return ask[1]
        end
    end
    local _, hostile = Call("UnitCanAttack", "player", unit)
    if ns.IsSecret(hostile) then
        return "a creature, friend or foe: secret"
    end
    return hostile == true and "a hostile creature" or "a creature"
end

local painter -- the handle while we listen

--- Listens to DaylightUI's tooltip cards and writes down each new kind of card once.
function ns.WatchCards(p)
    local api = ns.Find("DaylightUI.API")
    local ok, me = pcall(function()
        return api.For(ns.NAME)
    end)
    if not ok or not ns.IsTable(me) then
        Line(p, "DaylightUI's plugin calls are not there: %s", Show(me))
        return
    end
    if painter then
        Line(p, "The other tooltip probe is still running. Stop it first.")
        return
    end
    ns.Run(p)
    local seen = {}
    local _, place, kind = Call("IsInInstance")
    Line(p, "In a dungeon or battleground: %s (%s)", Show(place), Show(kind))
    local function paint(frame, _, info)
        if not ns.IsTable(info) then
            return
        end
        local words = Show(info.kind)
        local unit = info.unit
        if ns.IsSecret(unit) then
            words = words .. ", unit secret"
        elseif type(unit) == "string" then
            local fine, class = Call("UnitClassBase", unit)
            local wide, width = pcall(frame.GetWidth, frame)
            words = string.format(
                "%s, %s, class %s, width %s",
                words,
                whose(unit),
                fine and ns.IsSecret(class) and "secret" or Show(class),
                wide and ns.IsSecret(width) and "secret" or "plain"
            )
        end
        words = words .. (InCombatLockdown() and ", in a fight" or ", no fight")
        if not seen[words] then
            seen[words] = true
            Line(p, words)
        end
    end
    local handle, err
    ok, handle = pcall(me.Paint, "tooltip", ns.Guard(p, paint))
    if not ok then
        handle, err = nil, handle
    end
    if handle == nil then
        Line(p, "DaylightUI did not take a painter for tooltips: %s", Show(err))
        ns.Stop(p)
        return
    end
    painter = handle
    p.painting = true
end

function ns.StopCards(p)
    if p.painting then
        local handle = painter
        p.painting, painter = nil, nil
        ns.Find("DaylightUI.API").Off(handle)
    end
end

ns.Probe({
    id = "tip-card",
    group = "look",
    title = "What a tooltip card tells",
    plan = "lustre-tooltips, probe 1",
    text = "DaylightUI's tooltip style must be Rich. Press Start. Point at yourself, at a player you do not know, at an "
        .. "item and at a spell. Then fight an easy hostile mob, and point at it, at yourself and at a spell. Each new "
        .. "kind of card gives one line. Then press Stop.",
    steps = {
        {
            label = "Start",
            fn = function(p)
                if not p.running then
                    ns.Begin(p)
                    ns.WatchCards(p)
                end
            end,
        },
        {
            label = "Stop",
            fn = function(p)
                ns.Stop(p)
            end,
        },
    },
    stop = ns.StopCards,
})

--- Writes down the mount among the buffs of a unit.
function ns.LookForMount(p, unit)
    local found = 0
    for i = 1, 40 do
        local ok, aura = Call("C_UnitAuras.GetAuraDataByIndex", unit, i, "HELPFUL")
        if not ok then
            Line(p, "Reading the buffs: %s", Show(aura))
            return
        elseif ns.IsSecret(aura) then
            Line(p, "The buffs are secret here.")
            return
        elseif type(aura) ~= "table" then
            break
        elseif ns.IsSecret(aura.spellId) then
            Line(p, "Buff %d is secret.", i)
        else
            local fine, mount = Call("C_MountJournal.GetMountFromSpell", aura.spellId)
            if not fine then
                Line(p, "GetMountFromSpell: %s", Show(mount))
                return
            elseif type(mount) ~= "nil" then
                found = found + 1
                local _, _, _, source = Call("C_MountJournal.GetMountInfoExtraByID", mount)
                local _, name = Call("C_MountJournal.GetMountInfoByID", mount)
                Line(
                    p,
                    'Buff "%s" (spell %s): mount %s, named %s, source: %s',
                    Show(aura.name),
                    Show(aura.spellId),
                    Show(mount),
                    Show(name),
                    Show(source)
                )
            end
        end
    end
    Line(p, "Mounts found: %d. Mounted, says the game: %s", found, Show(select(2, Call("IsMounted"))))
end

ns.Probe({
    id = "tip-mount",
    group = "look",
    title = "Does the game know your mount?",
    plan = "lustre-tooltips, probe 2",
    text = "Get on a mount, then press Look.",
    steps = {
        {
            label = "Look",
            combat = "out",
            fn = function(p)
                ns.Begin(p)
                ns.LookForMount(p, "player")
            end,
        },
    },
})
