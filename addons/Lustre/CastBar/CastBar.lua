-- Your cast bar (docs/plan/cast-bar.md, ADR-0160): DaylightUI's own, with its place between the frames at the top or
-- the bottom, and with more on it: rank, target and interrupter (Words.lua), the spell icon, and the latency as a
-- number.
--
--   ns.CastBar.Works()                whether this DaylightUI has what we need
--   ns.CastBar.Gap(top, bottom, cut)  how far one end of the bar stands from its frame
--   ns.CastBar.Apply()                puts all as the settings say, in the next frame
--   ns.CastBar.Ends(...), Dress(...)  the same for the bar of the page's example (Example.lua)
--
-- Off means nothing of ours is there: no hook, no painter, no event, no frame. DaylightUI places its bar only outside
-- combat, and our two hooks run right after it does. Putting anything back is asking it to lay the bar out once more,
-- which waits for the end of a fight.
local _, ns = ...
if not ns.me or not ns.CastWords then
    return
end

local API, me, DUI, Words = ns.API, ns.me, ns.DUI, ns.CastWords
local CastBar = {}
ns.CastBar = CastBar

local UNITS = "UnitFrames"
local BETWEEN = 6 -- units from a frame to the bar, as DaylightUI's CB.AT_GAP
local SAME = 0.5 -- units two frames may differ and still end at one height
local LEAST = 40 -- units: a narrower bar is not one, so it stays where DaylightUI put it
local SMALL, ROOM, STEP = 0.8, 38, 4 -- the number beside the time: its size, the room it takes from the name, its gap

local EVENTS = {
    rank = { "SPELL_TEXT_UPDATE" },
    target = {
        "UNIT_SPELLCAST_SENT",
        "UNIT_SPELLCAST_START",
        "UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_SUCCEEDED",
    },
    kicker = {
        "UNIT_SPELLCAST_START",
        "UNIT_SPELLCAST_CHANNEL_START",
        "UNIT_SPELLCAST_INTERRUPTED",
        "UNIT_SPELLCAST_CHANNEL_STOP",
    },
}

local loggedIn, queued = false, false
local hooks = {} -- "Middle", "Layout" -> its handle
local moves = {} -- what tells us that a frame was moved
local painter, ear, number
local placed = false -- the number has its place and its room
local laid = "" -- what the bar was last laid out with

local function get(key)
    return ns.Get("castBar." .. key)
end

-- DaylightUI's cast bar code, its Unit Frames' own table and the module; nil when one of them is not as we know it.
local function inside()
    local module = DUI:GetModule(UNITS)
    local own = module and module.ns
    local CB = ns.Internal(UNITS, "CastBar")
    if
        CB
        and type(CB.Middle) == "function"
        and type(CB.Layout) == "function"
        and type(CB.EdgeInset) == "function"
        and type(own.Refresh) == "function"
        and type(own.frames) == "table"
    then
        return CB, own, module
    end
end

function CastBar.Works()
    return inside() ~= nil
end

local function barNow()
    return ns.Internal(UNITS, "playerCastbar")
end

-- DaylightUI lays the cast bar and what hangs from it out again, after a fight.
local function layOut()
    local _, own, module = inside()
    if own and module.db and API.IsModuleEnabled(UNITS) then
        ns.Try(own.Refresh, module, "playerCastbar.at")
    end
end

-- ---------------------------------------------------------------------------------------------
-- The bottom of the frames
-- ---------------------------------------------------------------------------------------------

--- top, bottom = how far the frame's end is in at the height of the bar's upper and lower edge; cut = how far the
--- bar's own upper corner is in. Both ends are straight lines, so they are nearest at one of the two heights.
function CastBar.Gap(top, bottom, cut)
    return BETWEEN - math.min(top + cut, bottom)
end

local function plainNumber(value)
    return type(value) == "number" and not issecretvalue(value) and value or nil
end

-- One of the two frames, measured in the bar's units.
local function measure(frame, scale)
    local ratio = frame:GetEffectiveScale() / scale
    local function edge(value)
        value = plainNumber(value)
        return value and value * ratio
    end
    return {
        frame = frame,
        ratio = ratio,
        tall = frame:GetHeight() * ratio,
        foot = (plainNumber(frame.foot) or 0) * ratio, -- the power as a line under the frame, in some styles
        bottom = edge(frame:GetBottom()),
        left = edge(frame:GetLeft()),
        right = edge(frame:GetRight()),
    }
end

-- low = how far the bar's lower edge is below the upper edge of that frame. As CastBar.Gap, but only over the height
-- that both share, and with the power line under the frame, where its end may bend.
local function gapTo(CB, one, side, low, tall, cut)
    local function edge(depth)
        local left, right = CB.EdgeInset(one.frame, depth / one.ratio)
        return (side == "left" and left or right) * one.ratio
    end
    -- How far in the frame's end is: the line goes on with it, and folds back under an end whose lower corner is out.
    local function inset(depth)
        if depth > one.tall and one.frame.lineSquare then
            return 0
        elseif depth > one.tall and edge(0) > edge(one.tall) then
            depth = 2 * one.tall - depth
        end
        return edge(depth)
    end
    local function between(depth)
        return inset(depth) + cut * math.max(0, math.min(1, (low - depth) / tall))
    end
    local last = one.tall + one.foot
    local from = math.max(0, math.min(last, low - tall))
    local to = math.max(0, math.min(last, low))
    local least = math.min(between(from), between(to))
    if from < one.tall and to > one.tall then
        least = math.min(least, between(one.tall))
    end
    return BETWEEN - least
end

--- How far a bar with its lower edge at the bottom of the frames stands from each. pf, tf = the frames, tf may be nil.
--- scale, tall, cut = the bar's; y = how much higher it is put, higher = how much higher the target's frame ends, both
--- in the bar's units.
function CastBar.Ends(pf, tf, scale, tall, cut, y, higher)
    local CB = inside()
    local mine, theirs = measure(pf, scale), tf and measure(tf, scale)
    return gapTo(CB, mine, "right", mine.tall + mine.foot - y, tall, cut),
        theirs and gapTo(CB, theirs, "left", theirs.tall + theirs.foot - y + higher, tall, cut)
end

-- Puts the bar's lower edge on that of the frames. Everything is worked out first, so that an error leaves the bar
-- where DaylightUI put it. Answers false when there is no room.
local function toBottom(bar)
    local CB, own = inside()
    local pf, tf = own.frames.player, own.frames.target
    if not bar.middle or bar.preview or type(pf) ~= "table" then
        return
    end
    local scale, tall = bar:GetEffectiveScale(), bar:GetHeight()
    local cut = (bar.fanRate or 0) * tall
    local y = tonumber(API.GetSetting(UNITS, "playerCastbar.y")) or 0
    local mine = measure(pf, scale)
    local low = mine.tall + mine.foot - y
    local gap = gapTo(CB, mine, "right", low, tall, cut)

    if type(tf) ~= "table" or API.GetSetting(UNITS, "target.enabled") == false then
        bar:ClearAllPoints() -- it keeps the width DaylightUI gave it
        bar:SetPoint("BOTTOMLEFT", pf, "BOTTOMRIGHT", gap, y - mine.foot)
        return
    end

    local theirs = measure(tf, scale)
    -- How much higher the target's frame ends.
    local higher = mine.bottom and theirs.bottom and (theirs.bottom - theirs.foot) - (mine.bottom - mine.foot) or 0
    local far = gapTo(CB, theirs, "left", theirs.tall + theirs.foot - y + higher, tall, cut)
    if math.abs(higher) < SAME or not mine.right or not theirs.left then
        bar:ClearAllPoints() -- between two anchors, so it follows both frames by itself
        bar:SetPoint("BOTTOMLEFT", pf, "BOTTOMRIGHT", gap, y - mine.foot)
        bar:SetPoint("BOTTOMRIGHT", tf, "BOTTOMLEFT", -far, y - theirs.foot)
        return
    end
    -- One straight bar cannot meet both, so it goes by the player's frame.
    local width = theirs.left - mine.right - gap - far
    if width >= LEAST then
        bar:ClearAllPoints()
        bar:SetPoint("BOTTOMLEFT", pf, "BOTTOMRIGHT", gap, y - mine.foot)
        bar:SetWidth(width)
        return
    end
    return false
end

-- ---------------------------------------------------------------------------------------------
-- The icon and the number
-- ---------------------------------------------------------------------------------------------

-- Moves the end of the spell's name that hangs on this piece. Answers whether one does.
local function shift(text, piece, by)
    for i = 1, text:GetNumPoints() do
        local point, to, toPoint, x, y = text:GetPoint(i)
        if to == piece and (by > 0 and point == "LEFT" or by < 0 and point == "RIGHT") then
            text:SetPoint(point, to, toPoint, (x or 0) + by, y or 0)
            return true
        end
    end
    return false
end

-- DaylightUI's own icon, which it keeps up to date there but does not show. It stands at the end without the time.
local function showIcon(bar, timeAtLeft, cut)
    local edge = plainNumber(bar.fillT) or 0
    local size = bar:GetHeight() - 2 * edge
    local side = timeAtLeft and "TOPRIGHT" or "TOPLEFT"
    local way = timeAtLeft and -1 or 1
    bar.icon:ClearAllPoints()
    bar.icon:SetPoint(side, bar, side, way * (edge + cut), -edge)
    bar.icon:SetSize(size, size)
    bar.icon:Show()
    shift(bar.text, bar.bar, way * size)
end

local function newNumber(bar)
    local holder = API.Attach(bar)
    return holder and API.Text(holder, "small")
end

local function placeNumber(bar, timeAtLeft, text)
    local font, size, flags = bar.time:GetFont()
    if font then
        text:SetFont(font, size * SMALL, flags)
    end
    text:SetTextColor(bar.time:GetTextColor())
    text:ClearAllPoints()
    if timeAtLeft then
        text:SetPoint("LEFT", bar.time, "RIGHT", STEP, 0)
    else
        text:SetPoint("RIGHT", bar.time, "LEFT", -STEP, 0)
    end
    -- The name ends at the bar's own end when the time is off, or on the same side as the name.
    local by = timeAtLeft and ROOM or -ROOM
    if not shift(bar.text, bar.time, by) then
        shift(bar.text, bar.bar, by)
    end
end

local function atLeft(bar)
    return type(bar.timeAt) == "table" and bar.timeAt.point == "LEFT"
end

--- What this file adds to a bar, on the bar of the page's example, just after CB.Layout. cut = how far the bar's upper
--- corner is in while it stands between the frames, else nil. text = the number made here before, or nil. Answers the
--- number, or nil while it is off.
function CastBar.Dress(bar, cut, text)
    if cut and get("icon") == true and bar.icon then
        showIcon(bar, atLeft(bar), cut)
    end
    if get("latency") == true then
        text = text or newNumber(bar)
        if text then
            placeNumber(bar, atLeft(bar), text)
        end
        return text
    end
end

-- As DaylightUI measures it for its zone: from sending the spell to its start, and never less than the game's own
-- world latency, because some casts start in the frame they are sent in.
local function latency(bar)
    local _, _, _, world = GetNetStats()
    return math.max((plainNumber(bar.lag) or 0) * 1000, plainNumber(world) or 0)
end

local function showNumber(bar)
    if not number then
        return
    end
    -- Only a cast and a channel have a time to be late for; an instant, an interrupt and many crafts do not.
    local on = placed and get("latency") == true and (bar.test or type(bar.duration) ~= "nil")
    on = on and not bar.batch and not bar.empowered and not bar.holding
    number:SetShown(on == true)
    if on then
        number:SetFormattedText("%d ms", math.floor(latency(bar) + 0.5))
    end
end

-- ---------------------------------------------------------------------------------------------
-- Switching on and off
-- ---------------------------------------------------------------------------------------------

local function unhook(name)
    if hooks[name] then
        me.Unhook(hooks[name])
        hooks[name] = nil
    end
end

local function stopMoves()
    for i = #moves, 1, -1 do
        API.Off(moves[i])
        moves[i] = nil
    end
end

local function stopPainter()
    if painter then
        API.Off(painter)
        painter = nil
    end
    if ear then
        ear:UnregisterAllEvents()
    end
    Words.Forget()
end

local function stop()
    unhook("Middle")
    unhook("Layout")
    stopMoves()
    stopPainter()
    placed = false
    if number then
        number:Hide()
    end
    layOut()
end
local guard = ns.Guard("castBarError", stop)

local afterMiddle = guard(function(bar)
    if get("align") == "bottom" then
        toBottom(bar)
    end
end)

local afterLayout = guard(function(bar)
    if bar ~= barNow() then
        return
    end
    if get("icon") == true and bar.middle and bar.icon then
        showIcon(bar, atLeft(bar), (bar.fanRate or 0) * bar:GetHeight())
    end
    placed = false
    if get("latency") == true then
        number = number or newNumber(bar)
        if number then
            placeNumber(bar, atLeft(bar), number)
            placed = true
        end
    end
    showNumber(bar)
end)

local moved = guard(function(key)
    local bar = barNow()
    if key and key ~= "unitframes.player" and key ~= "unitframes.target" then
        return
    end
    if bar and bar.middle and not InCombatLockdown() and toBottom(bar) == false then
        -- It may still stand where it had room. With our hook after it, this is not asked twice.
        local CB, _, module = inside()
        CB.Middle(bar, module.db.playerCastbar, plainNumber(bar.fillT) or 0, bar:GetHeight())
    end
end)

local function hasWords()
    return get("rank") ~= "off" or get("target") == true or get("kicker") == true
end

local paint = guard(function(bar)
    if bar == barNow() then
        if hasWords() then
            Words.Write(bar)
        end
        showNumber(bar)
    end
end)

-- DaylightUI may hear an event before or after us, so the bar is written here too. Not while it fades out: then it
-- keeps its last words, such as who interrupted you, though the next spell is on its way.
local heard = guard(function(_, event, ...)
    Words.Hear(event, ...)
    local bar = barNow()
    if bar and bar:IsShown() and (type(bar.duration) ~= "nil" or bar.instant or bar.holding) then
        Words.Write(bar)
    end
end)

local function listen()
    if not ear then
        ear = CreateFrame("Frame")
        ear:SetScript("OnEvent", heard)
    end
    ear:UnregisterAllEvents()
    for key, events in pairs(EVENTS) do
        local value = get(key)
        for _, event in ipairs(value and value ~= "off" and events or {}) do
            if event == "SPELL_TEXT_UPDATE" then
                ear:RegisterEvent(event)
            else
                ear:RegisterUnitEvent(event, "player")
            end
        end
    end
end

local run = guard(function()
    queued = false
    local CB = inside()
    if not CB then
        return
    end
    local bottom = get("align") == "bottom"
    local dressed = get("icon") == true or get("latency") == true
    if not bottom then
        unhook("Middle")
        stopMoves()
    elseif not hooks.Middle then
        hooks.Middle = me.Hook(CB, "Middle", afterMiddle) or nil
        moves[1] = me.On("FramePlaced", moved)
        moves[2] = me.On("UnlockChanged", function()
            moved()
        end)
    end
    if not dressed then
        unhook("Layout")
    elseif not hooks.Layout then
        hooks.Layout = me.Hook(CB, "Layout", afterLayout) or nil
    end

    local bar, words = barNow(), hasWords()
    if bar and bar:IsShown() and (words or painter) then
        Words.Write(bar) -- also takes the parts away that were just switched off
    end
    if words then
        listen()
    end
    if not words and get("latency") ~= true then
        stopPainter()
    else
        if not words and ear then
            ear:UnregisterAllEvents()
            Words.Forget()
        end
        painter = painter or me.Paint("castbar", paint)
    end
    if number and get("latency") ~= true then
        number:Hide()
    end

    -- Last: outside a fight DaylightUI does this at once, with the hooks that are on now.
    local now = (bottom and "bottom" or "") .. (get("icon") and " icon" or "") .. (get("latency") and " latency" or "")
    if now ~= laid then
        laid = now
        layOut()
    end
end)

--- Many calls are one.
function CastBar.Apply()
    if loggedIn and not queued and not ns.castBarError then
        queued = true
        C_Timer.After(0, run)
    end
end

me.On("SettingChanged", function(scope, path)
    if scope == "Lustre" and (path == "castBar" or string.sub(path, 1, 8) == "castBar.") then
        CastBar.Apply()
    end
end)

me.On("StyleChanged", CastBar.Apply) -- another profile comes without a word of its settings

me.On("Login", function()
    loggedIn = true
    if get("align") == "bottom" or get("icon") == true or get("latency") == true or hasWords() then
        run()
    end
end)
