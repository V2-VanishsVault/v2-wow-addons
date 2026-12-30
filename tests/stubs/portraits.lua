-- Stand-ins for what a portrait decoration needs beyond tests/stubs/wow.lua and daylightui.lua: the unit
-- frames, API.Paint, Attach, Parts and MotionOn (written from API.md), and a clock that ends animation groups
-- when their time is up. Our own code; nothing in it proves how the game draws.
--
--   local world = Portraits.install(session, dui)   -- after Daylight.install, before the addon loads
--   local frame = world.frame("unit", "player", { width = 72 })   -- a DaylightUI unit frame with a portrait
--   world.paint(frame)          -- DaylightUI painted it again
--   world.advance(seconds)      -- time passes; finished groups run OnFinished, timers end
--   world.playing()             -- looping groups, other groups
--   world.painters, world.listeners = what was asked for, each with .dead once it was given back
--   world.motion = false        -- DaylightUI's motion switch
--   world.noMasks = true        -- a client without mask textures
--   world.badMask = true        -- a client that loads no picture into a mask
local Portraits = {}

function Portraits.install(session, dui)
    local env = session.env
    local world = { now = 1000, motion = true, groups = {}, painters = {}, frames = {}, class = "MAGE", calls = {} }

    env.GetTime = function()
        return world.now
    end
    env.GetPhysicalScreenSize = function()
        return 2560, world.screen or 1440
    end
    world.isPlayerUnit = function(unit)
        return unit ~= "boss1"
    end
    env.UnitIsPlayer = function(unit)
        return world.isPlayerUnit(unit)
    end
    -- world.class = the player's; world.classes[unit] = another unit's, else the same.
    world.classes = {}
    env.UnitClassBase = function(unit)
        if unit ~= "player" and world.classes[unit] ~= nil then
            return world.classes[unit]
        end
        return world.class
    end

    -- Groups that know their time. The base stubs only record.
    local function group(self, original)
        local g = original(self)
        world.groups[#world.groups + 1] = g
        local play, stop = g.Play, g.Stop
        g.Play = function(this)
            play(this)
            if this._looping then
                return
            end
            local longest = 0
            for _, anim in ipairs(this._animations) do
                assert((anim._delay or 0) >= 0, "a delay below zero")
                longest = math.max(longest, (anim._delay or 0) + anim._duration)
            end
            this._ends = world.now + longest / (this._rate or 1)
        end
        g.Stop = function(this)
            stop(this)
            this._ends = nil
        end
        g.SetAnimationSpeedMultiplier = function(this, rate)
            assert(rate > 0, "a speed of zero")
            this._rate = rate
        end
        local create = g.CreateAnimation
        g.CreateAnimation = function(this, kind)
            local anim = create(this, kind)
            anim.SetTarget = function(a, target)
                a._target = target
                return true
            end
            return anim
        end
        return g
    end
    -- Timers that know their time, for the circles' sparks.
    world.clocks = {}
    env.C_Timer.NewTimer = function(seconds, fn)
        local clock = { at = world.now + seconds, fn = fn }
        function clock:Cancel()
            self.fn = nil
        end
        world.clocks[#world.clocks + 1] = clock
        return clock
    end
    -- Three masks a texture is the most the game takes.
    local function texture(t)
        local add = t.AddMaskTexture
        t.AddMaskTexture = function(self, mask)
            add(self, mask)
            assert(self:GetNumMaskTextures() <= 3, "a fourth mask on one texture")
        end
        return t
    end
    local createFrame = env.CreateFrame
    env.CreateFrame = function(...)
        local frame = createFrame(...)
        local createGroup, createTexture, createMask =
            frame.CreateAnimationGroup, frame.CreateTexture, frame.CreateMaskTexture
        frame.CreateAnimationGroup = function(self)
            return group(self, createGroup)
        end
        frame.CreateTexture = function(self, ...)
            return texture(createTexture(self, ...))
        end
        if world.noMasks then
            frame.CreateMaskTexture = false
        else
            frame.CreateMaskTexture = function(self, ...)
                local mask = createMask(self, ...)
                local set = mask.SetTexture
                mask.SetTexture = function(this, ...)
                    set(this, ...)
                    return not world.badMask and not (world.badVeil and string.find((...), world.badVeil, 1, true))
                end
                return mask
            end
        end
        return frame
    end

    local API, me = dui.API, dui.API.For("Lustre")
    API.MotionOn = function()
        return world.motion
    end
    API.Attach = function(frame)
        frame.holder = frame.holder or env.CreateFrame("Frame", nil, frame)
        return frame.holder
    end
    API.Parts = function(frame)
        return { portrait = frame.portrait, dragon = frame.dragon }
    end
    -- Runs for the frames there are, and then each time one is painted. As in DaylightUI, a unit frame's info (its
    -- unit) is nil on that first run and right after FrameMade.
    me.Paint = function(kind, fn)
        local handle = { kind = kind, fn = fn }
        world.painters[#world.painters + 1] = handle
        for _, frame in ipairs(world.frames) do
            if frame.kind == kind then
                fn(frame, API.Parts(frame), nil)
            end
        end
        return handle
    end
    -- A FrameMade listener is told of every frame there is.
    local onEvent = me.On
    world.listeners = {}
    me.On = function(event, fn)
        local handle = onEvent(event, fn)
        world.listeners[#world.listeners + 1] = handle
        if event == "FrameMade" then
            for _, frame in ipairs(world.frames) do
                fn(frame.kind, frame, frame.unit, frame.preview)
            end
        end
        return handle
    end
    local offEvent = API.Off
    API.Off = function(handle)
        handle.dead = true
        offEvent(handle)
    end

    function world.paint(frame, noInfo)
        for _, handle in ipairs(world.painters) do
            if handle.kind == frame.kind and not handle.dead then
                handle.fn(frame, API.Parts(frame), not noInfo and frame.unit or nil)
            end
        end
    end
    function world.frame(kind, unit, opts)
        opts = opts or {}
        local frame = env.CreateFrame("Button", nil, env.UIParent)
        frame.kind, frame.unit, frame.preview = kind, unit, opts.preview == true
        frame:SetFrameLevel(opts.level or 10)
        if opts.width ~= false then
            frame.portrait = env.CreateFrame("Frame", nil, frame)
            frame.portrait:SetSize(opts.width or 72, opts.height or opts.width or 72)
            frame.portrait:SetFrameLevel((opts.level or 10) + 6)
        end
        world.frames[#world.frames + 1] = frame
        dui.fake.fire("FrameMade", kind, frame, unit, opts.preview == true)
        world.paint(frame, true)
        return frame
    end
    function world.playing()
        local loops, others = 0, 0
        for _, g in ipairs(world.groups) do
            if g._playing then
                if g._looping then
                    loops = loops + 1
                else
                    others = others + 1
                end
            end
        end
        return loops, others
    end
    function world.advance(seconds)
        local stop = world.now + seconds
        while true do
            local first
            for i = #world.clocks, 1, -1 do
                local clock = world.clocks[i]
                if not clock.fn then
                    table.remove(world.clocks, i)
                elseif not first or clock.at < first._ends then
                    first = { _ends = clock.at, clock = clock }
                end
            end
            for _, g in ipairs(world.groups) do
                if g._playing and g._ends and (not first or g._ends < first._ends) then
                    first = g
                end
            end
            if not first or first._ends > stop then
                break
            end
            world.now, first._ends = first._ends, nil
            if first.clock then
                local fn = first.clock.fn
                first.clock.fn = nil
                fn()
            else
                first:Finish()
            end
        end
        world.now = stop
    end
    return world
end

return Portraits
