-- Long work in small pieces: a few milliseconds a frame, so that the game never stands still. For Globals.lua and
-- CVars.lua. One step that is long by itself (a list the game hands out whole) still takes its time in one go.
local _, ns = ...

local Slices = {}
ns.Slices = Slices

local Capture = ns.Capture

local BUDGET = 4 -- milliseconds a frame
local EACH = 50 -- steps between two looks at the clock

--- Runs step() from the next frame on until it returns true. may(), if given, is asked before each slice and
--- ends the run when it says false. Then done(finished, run) is called once. Not after Stop().
--- Gives { Stop(), running, worked, longest }: milliseconds in all and in the longest slice.
--- A step or a done() that fails is a problem in the list (`where` names it) and ends the run.
function Slices.Run(where, step, done, may)
    local run = { running = true, worked = 0, longest = 0 }
    function run.Stop()
        run.running = false
    end
    local function finish(finished)
        run.running = false
        Capture.Try(where, done, finished, run)
    end
    local function slice()
        local from, finished = debugprofilestop(), false
        local took
        repeat
            local left = EACH
            while left > 0 and not finished do
                finished, left = step() == true, left - 1
            end
            took = debugprofilestop() - from
        until finished or took >= BUDGET or took < 0 -- below 0: another AddOn set the clock back
        took = math.max(0, took)
        run.worked, run.longest = run.worked + took, math.max(run.longest, took)
        return finished
    end
    local function tick()
        if not run.running then
            return
        end
        if may and not may() then
            finish(false)
            return
        end
        local ok, finished = Capture.Try(where, slice)
        if not ok or finished then
            finish(ok)
        else
            C_Timer.After(0, tick)
        end
    end
    C_Timer.After(0, tick)
    return run
end

--- "in 92 ms, at most 15 ms at once"
function Slices.Words(run)
    return string.format("in %.0f ms, at most %.0f ms at once", run.worked, run.longest)
end
