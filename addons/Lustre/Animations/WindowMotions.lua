-- Our window motions for DaylightUI (me.AddWindowMotion, API 1.20). `t` runs from 0 to 1, already
-- eased. Every path is a polynomial that is exactly 0 at t = 1 (a sine is not, by a hair), so a
-- window opens onto its own spot. The alpha alone is a complete fade: windows that only fade get
-- the alpha and no offset. Positive y is up.
local _, ns = ...
if not ns.me then
    return
end

-- Up from just below; leaves the way it came.
ns.me.AddWindowMotion("rise", {
    label = "Rise",
    open = function(m, t)
        m:Alpha(t)
        m:Offset(0, -26 * (1 - t))
    end,
    close = function(m, t)
        m:Alpha(1 - t)
        m:Offset(0, -14 * t)
    end,
})

-- In from the left and on out to the right.
ns.me.AddWindowMotion("slide", {
    label = "Slide",
    open = function(m, t)
        m:Alpha(t)
        m:Offset(-38 * (1 - t), 0)
    end,
    close = function(m, t)
        m:Alpha(1 - t)
        m:Offset(24 * t, 0)
    end,
})

-- A leaf on the air: sideways and down along a curve, fading slowly at first.
ns.me.AddWindowMotion("drift", {
    label = "Drift",
    open = function(m, t)
        local left = 1 - t
        m:Alpha(t * t * (3 - 2 * t))
        m:Offset(20 * left, 18 * left + 24 * t * left)
    end,
    close = function(m, t)
        m:Alpha(1 - t)
        m:Offset(-14 * t * t, 16 * t)
    end,
})

-- Drops in, sinks about 4 pixels too far and comes back up. Solid early, so the landing is seen.
ns.me.AddWindowMotion("settle", {
    label = "Settle",
    open = function(m, t)
        m:Alpha(math.min(1, t * 1.6))
        m:Offset(0, 26 * (1 - t) * (1 - 2.2 * t))
    end,
    close = function(m, t)
        m:Alpha(1 - t)
        m:Offset(0, 12 * t * t)
    end,
})
