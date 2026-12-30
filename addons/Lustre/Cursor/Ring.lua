-- The ring round the pointer (docs/plan/cursor.md, ADR-0155), with the global cooldown and casts on rings outside it.
--
--   local o = Ring.New(root)          o.frame is where all of it hangs
--   Ring.Set(o, set)                  set = { size, thickness, color, opacity, glow, motion, gcd, flash, cast, moves }
--   Ring.Step(o, seconds, x, y)       every frame; x and y from the lower left corner of root
--   Ring.Fade(o, 0 to 1)              how much of it shows, times its opacity
--   Ring.ReadGcd(o), Ring.ReadCast(o) ask the game, after an event
--   Ring.Gcd(o, start, seconds), Ring.Cast(o, start, seconds, channel)   for the live example
--
-- In a fight the game may keep the times of a spell secret. Its own swipe takes them as a duration object, which we
-- hand on without looking into it.
local _, ns = ...
if not ns.me then
    return
end

local Kit, Tints = ns.CursorKit, ns.Tints
local Ring = {}
ns.CursorRing = Ring

local sin, cos, pi, max = math.sin, math.cos, math.pi, math.max
local GCD = 29515 -- the spell whose cooldown is the global one on Forever
local FLASH = 0.3 -- seconds
local RUNNERS = 9 -- pieces of the light that runs round

-- As in SHAPES in scripts/cursor-textures.ts: where the line lies in ring-*.png and in ring-glow.png.
Ring.RADIUS, Ring.GLOW = 0.42, 0.336
Ring.THICKNESS = { 0.014, 0.024, 0.038, 0.056, 0.08 }
local LINE = { body = "dot", light = "glow", lightBy = 1.8, lift = 0.7 }

Ring.MOTIONS = {
    { id = "run", label = "A light runs round it" },
    { id = "breathe", label = "Slow breath" },
    { id = "still", label = "Still" },
}

local function swipe(o)
    local frame = CreateFrame("Cooldown", nil, o.frame)
    frame:SetPoint("CENTER", o.frame, "CENTER", 0, 0)
    frame:EnableMouse(false)
    frame:SetDrawSwipe(true)
    frame:SetDrawEdge(false)
    frame:SetDrawBling(false)
    frame:SetHideCountdownNumbers(true)
    return frame
end

function Ring.New(root)
    local frame = CreateFrame("Frame", nil, root)
    frame:SetSize(1, 1)
    frame:EnableMouse(false)
    frame:Hide()
    local o = { root = root, frame = frame, t = 0, opacity = 1, level = 0, runners = {} }
    o.base = CreateFrame("Frame", nil, frame)
    o.base:SetPoint("CENTER", frame, "CENTER", 0, 0)
    o.canvas = Tints.Canvas(o.base, "ARTWORK")
    o.glow = Kit.Texture(o.base, "BACKGROUND", 0, "ADD")
    o.glow:SetPoint("CENTER", o.base, "CENTER", 0, 0)
    o.glow:SetTexture(Kit.File("ring-glow"))
    for i = 1, RUNNERS do
        o.runners[i] = Kit.New(o.base)
        Kit.Dress(o.runners[i], LINE)
    end
    o.gcd, o.cast = swipe(o), swipe(o)
    -- Over the swipes, which are frames of their own.
    o.top = CreateFrame("Frame", nil, frame)
    o.top:SetAllPoints(frame)
    o.top:SetFrameLevel(o.cast:GetFrameLevel() + 2)
    o.flash = Kit.Texture(o.top, "OVERLAY", 0, "ADD")
    o.flash:SetPoint("CENTER", frame, "CENTER", 0, 0)
    o.tip = Kit.New(o.top)
    Kit.Dress(o.tip, LINE)
    o.gcd:SetScript("OnCooldownDone", function()
        if o.gcdRuns then
            o.gcdRuns = false
            o.flashLeft = o.flashes and FLASH or nil
        end
    end)
    o.cast:SetScript("OnCooldownDone", function()
        o.from = nil
        Kit.Show(o.tip, false)
    end)
    return o
end

local function widthOf(thickness)
    return max(1, math.min(#Ring.THICKNESS, math.floor(thickness + 0.5)))
end

local function lineOf(size, thick)
    return max(3, Ring.THICKNESS[thick] * size / (2 * Ring.RADIUS))
end

--- How much further than the ring itself its outermost ring reaches.
function Ring.Room(size, thickness)
    return 2 * (lineOf(size, widthOf(thickness)) * 0.5 + 7) + 4
end

function Ring.Set(o, set)
    local stops = Kit.Stops(set.color)
    local thick = widthOf(set.thickness)
    local size = set.size / (2 * Ring.RADIUS) -- of the file, for a line of that size across
    o.ramp = Kit.Fill(o.ramp, stops)
    o.size, o.r, o.opacity = size, set.size / 2, set.opacity or 1
    o.motion = set.moves == false and "still" or set.motion
    o.base:SetSize(size, size)
    local down = Tints.Reversed(stops) -- the first color on top, as on our other rings; Blend goes from the bottom
    Tints.Blend(o.canvas, down, 0, 0, size, size, { texture = Kit.File("ring-" .. thick), vertical = true })
    o.canvas.Done()
    o.glow:SetSize(set.size / (2 * Ring.GLOW), set.size / (2 * Ring.GLOW))
    Tints.Paint(o.glow, stops)
    o.glow:SetAlpha(set.glow)
    o.glow:SetShown(set.glow > 0)

    local line = lineOf(set.size, thick)
    o.dot = line * 2.4
    for i, p in ipairs(o.runners) do
        Kit.Size(p, o.dot * (1 - 0.7 * (i - 1) / RUNNERS))
        Kit.Tint(p, Kit.Color(o.ramp, 1))
        Kit.Alpha(p, (1 - (i - 1) / RUNNERS) ^ 1.3)
        Kit.Show(p, o.motion == "run")
    end

    -- The global cooldown lies on a thin ring just outside, a cast on a wider one outside that.
    local step = line * 0.5 + 7
    local outer, last = set.size + 2 * step, set.size + 4 * step
    o.castR = last / 2
    o.gcd:SetSize(outer / (2 * Ring.RADIUS), outer / (2 * Ring.RADIUS))
    o.cast:SetSize(last / (2 * Ring.RADIUS), last / (2 * Ring.RADIUS))
    local r, g, b = Kit.Color(o.ramp, 1)
    o.gcd:SetSwipeTexture(Kit.File("ring-2"), r, g, b, 1)
    o.gcd:SetSwipeColor(r, g, b, 1)
    o.flash:SetTexture(Kit.File("ring-2"))
    o.flash:SetSize(outer / (2 * Ring.RADIUS), outer / (2 * Ring.RADIUS))
    o.flash:SetVertexColor(r + (1 - r) * 0.5, g + (1 - g) * 0.5, b + (1 - b) * 0.5)
    r, g, b = Kit.Color(o.ramp, 0)
    o.cast:SetSwipeTexture(Kit.File("ring-3"), r, g, b, 1)
    o.cast:SetSwipeColor(r, g, b, 1)
    Kit.Size(o.tip, max(9, o.dot))
    Kit.Tint(o.tip, r, g, b)
    Kit.Alpha(o.tip, 1)

    o.flashes = set.flash and set.gcd and set.moves ~= false
    o.gcdOn, o.castOn = set.gcd, set.cast
    if not set.gcd then
        Ring.Gcd(o)
    end
    if not set.cast then
        Ring.Cast(o)
    end
    Ring.Fade(o, o.level)
end

function Ring.Fade(o, level)
    o.level = level
    o.frame:SetAlpha(level * o.opacity)
    o.frame:SetShown(level > 0)
end

--- A cooldown with plain times; none without them.
function Ring.Gcd(o, start, seconds)
    o.gcdRuns = start ~= nil
    if start then
        o.gcd:SetCooldown(start, seconds)
    else
        o.gcd:Clear()
        o.flashLeft = nil
        o.flash:Hide()
    end
end

function Ring.Cast(o, start, seconds, channel)
    o.from, o.long, o.channel = start, seconds, channel
    if start then
        o.cast:SetReverse(not channel) -- a cast fills up, a channel runs down
        o.cast:SetCooldown(start, seconds)
    else
        o.cast:Clear()
        Kit.Show(o.tip, false)
    end
end

function Ring.ReadGcd(o)
    local info = o.gcdOn and C_Spell.GetSpellCooldown(GCD)
    if not (info and info.isActive) then -- (isActive is never secret, the times may be)
        return -- one that runs ends by itself, with its flash
    end
    local left = C_Spell.GetSpellCooldownDuration(GCD)
    if type(left) ~= "nil" then
        o.gcd:SetCooldownFromDurationObject(left)
        o.gcdRuns = true
    end
end

function Ring.ReadCast(o)
    if not o.castOn then
        return
    end
    local channel = false
    local name, _, _, from, to = UnitCastingInfo("player")
    if type(name) == "nil" then
        channel = true
        name, _, _, from, to = UnitChannelInfo("player")
    end
    if type(name) == "nil" then
        Ring.Cast(o)
    elseif not (issecretvalue(from) or issecretvalue(to)) then
        Ring.Cast(o, from / 1000, (to - from) / 1000, channel)
    else
        local ask = channel and UnitChannelDuration or not channel and UnitCastingDuration
        local left = ask and ask("player")
        Ring.Cast(o)
        if type(left) ~= "nil" then
            -- The game fills this ring by itself; where its tip is stays the game's secret, so it has no light there.
            o.cast:SetReverse(not channel)
            ns.Try(o.cast.SetCooldownFromDurationObject, o.cast, left)
        end
    end
end

function Ring.Step(o, dt, x, y)
    if o.x ~= x or o.y ~= y then
        o.x, o.y = x, y
        o.frame:SetPoint("CENTER", o.root, "BOTTOMLEFT", x, y)
    end
    o.t = o.t + dt
    if o.motion == "run" then
        for i = 1, RUNNERS do
            local angle = pi / 2 - o.t * 2 * pi / 2.2 + (i - 1) * 0.11
            Kit.At(o.runners[i], cos(angle) * o.r, sin(angle) * o.r)
        end
    elseif o.motion == "breathe" then
        o.base:SetAlpha(0.75 + 0.25 * sin(o.t * 2 * pi / 3))
    end
    if o.motion ~= "breathe" then
        o.base:SetAlpha(1)
    end
    if o.flashLeft then
        o.flashLeft = o.flashLeft - dt
        o.flash:SetAlpha(max(0, o.flashLeft / FLASH))
        o.flash:SetShown(o.flashLeft > 0)
        if o.flashLeft <= 0 then
            o.flashLeft = nil
        end
    end
    if o.from then
        local share = (GetTime() - o.from) / o.long
        local on = share >= 0 and share < 1
        if on then
            -- The game's swipe starts at the top and goes clockwise, and so does the light at its tip.
            local angle = pi / 2 - 2 * pi * share
            Kit.At(o.tip, cos(angle) * o.castR, sin(angle) * o.castR)
        end
        Kit.Show(o.tip, on)
    end
end
