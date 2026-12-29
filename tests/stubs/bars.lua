-- What the specs of Lustre's 3D looks share: DaylightUI's status bars as far as Finishes.lua touches them, written
-- from what its Style.lua 3.4 does (ADR-0116). Our own code. How a light looks is only to be seen in game.
-- Use, after Daylight.install and before session:load("Lustre"):
--   local bars = dofile("tests/stubs/bars.lua")(session, dui)
--   bars.new(slot, o) = Style.Bar for that slot; o: over = lies over another bar (its empty part is hidden),
--     alpha = that of its fill, upright, parent, forbidden
--   bars.game(slot) = one of the game's own bars, given to Style.TrackBar; bars.foreign() = one nobody styles
--   bars.lights(bar) = every texture on the bar besides its fill and its empty part; bars.light(bar) = the one that
--     shows, or nil; bars.asked = how often a frame was asked for its type
--   bars.claims[frame] = { healthFill = true }: another plugin holds that part
--   bars.claim(frame, parts) = the same while playing, counted as DaylightUI does; nil lets go
return function(session, dui)
    local env, Style = session.env, dui.Style
    local bars = { all = {}, claims = {}, asked = {}, walks = 0 }
    local back, slots, made = {}, {}, {}

    local create = env.CreateFrame
    env.CreateFrame = function(...)
        local frame = create(...)
        bars.all[#bars.all + 1] = frame
        return frame
    end
    function env.EnumerateFrames(after)
        if not after then
            bars.walks = bars.walks + 1
            return bars.all[1]
        end
        for i, frame in ipairs(bars.all) do
            if frame == after then
                return bars.all[i + 1]
            end
        end
    end

    local function status(parent)
        local bar = env.CreateFrame("StatusBar", nil, parent or env.UIParent)
        bar:SetStatusBarTexture("fill")
        local make, kind = bar.CreateTexture, bar.GetObjectType
        made[bar] = {}
        bar.CreateTexture = function(...)
            local texture = make(...)
            table.insert(made[bar], texture)
            return texture
        end
        bar.GetObjectType = function(...)
            bars.asked[bar] = (bars.asked[bar] or 0) + 1
            return kind(...)
        end
        bar.turn = "HORIZONTAL"
        bar.GetOrientation = function()
            return bar.turn
        end
        return bar
    end

    function Style.Bar(parent, _, slot)
        local bar = status(parent)
        back[bar], slots[bar] = bar:GetStatusBarTexture():GetParent():CreateTexture(nil, "BACKGROUND"), slot
        made[bar] = {}
        return bar
    end
    function Style.TrackBar(bar, _, slot)
        slots[bar] = slot or slots[bar]
    end
    function Style.BarBack(bar)
        return back[bar]
    end
    function Style.BarSlot(bar)
        return slots[bar]
    end
    function Style.FollowFill(bar, texture)
        texture:SetAllPoints(bar:GetStatusBarTexture())
        texture.follows = (texture.follows or 0) + 1
    end
    function Style.SameMasks(texture, fill)
        texture.masksOf = fill
    end
    dui.APIReport.OwnedOn = function(frame, part)
        return bars.claims[frame] ~= nil and bars.claims[frame][part] == true
    end
    dui.APIReport.Count = function() end
    -- A claim is counted when it holds; its end is counted just before.
    function bars.claim(frame, parts)
        if not parts then
            dui.APIReport.Count("Other", "paints", "kind", -1)
        end
        bars.claims[frame] = parts
        if parts then
            dui.APIReport.Count("Other", "paints", "kind")
        end
    end

    function bars.new(slot, o)
        o = o or {}
        local bar = Style.Bar(o.parent, o.over and "seamless" or nil, slot)
        if o.over then
            back[bar]:Hide()
        end
        if o.alpha then
            bar:GetStatusBarTexture():SetAlpha(o.alpha)
        end
        bar.turn = o.upright and "VERTICAL" or "HORIZONTAL"
        bar._forbidden = o.forbidden
        return bar
    end
    function bars.game(slot)
        local bar = status()
        Style.TrackBar(bar, nil, slot)
        return bar
    end
    bars.foreign = status
    function bars.lights(bar)
        return made[bar]
    end
    function bars.light(bar)
        local found
        for _, texture in ipairs(made[bar]) do
            if texture:IsShown() then
                assert(not found, "two lights on one bar")
                found = texture
            end
        end
        return found
    end
    return bars
end
