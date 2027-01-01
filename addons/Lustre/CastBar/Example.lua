-- The example above the Cast Bar page (docs/plan/cast-bar.md, ADR-0160): your frame, the target's and your cast bar as
-- they are in the game, playing a cast. DaylightUI draws them, with the code of its own previews, so each setting of
-- the player shows in them, and what Lustre puts on frames and cast bars comes with it.
--
--   ns.CastExample.New(stage)         an example on a frame of ours, or nil where DaylightUI is not as we know it
--     .Draw(wide, room)               lays it out; answers the height it takes
--     .Hide()                         takes it off for good
--
-- Everything here is a copy. The frames of the game are only asked for their size, scale and place: they are
-- protected, and nothing of ours hangs from them. The cast plays only while the example is seen.
local _, ns = ...
if not ns.me or not ns.CastBar then
    return
end

local API, me, DUI, CastBar, Words = ns.API, ns.me, ns.DUI, ns.CastBar, ns.CastWords
local Example = {}
ns.CastExample = Example

local UNITS = "UnitFrames"
local ROOMY = 4000 -- so much room that DaylightUI does not shrink a frame: that is done here, for all three at once
local BETWEEN, SLOPE = 6, 0.21 -- DaylightUI's: from a frame to the bar, and a frame's angle when it has none
local MARGIN = 6 -- around it all, for shadows
local LEAST, APART = 200, 48 -- the bar's least width between the frames, and the frames' distance without it there
local UNDER = 12 -- from the frames to a bar that stands on its own
local MOST_Y, MOST_OFF = 80, 40 -- how far the bar may be from the frames here, and one frame above the other
local OFF_ALPHA = 0.45 -- of a bar that is switched off
local LEAST_TALL, WORDS_TALL = 60, 60 -- the picture's least height, and what the words under it need

local BOLT = "Interface\\Icons\\Spell_Frost_FrostBolt02"
local MISSILES = "Interface\\Icons\\Spell_Nature_StarFall"
-- As DaylightUI's sample casts are; it takes the channel while its channel ticks are on.
local CAST = {
    text = "Frostbolt",
    value = 0,
    icon = BOLT,
    channel = { text = "Arcane Missiles", value = 1, icon = MISSILES, ticks = 5 },
}
local RANK, TARGET, KICKER, DELAY = "Rank 3", "Defias Pillager", "Defias Magician", 48
local SECONDS, CHANNEL_SECONDS = 2.5, 5
local KICKED_AT, KICKED_FOR, REST = 0.6, 2, 0.8 -- when a cast is interrupted, how long that stays, and after a cast

local function get(key)
    return ns.Get("castBar." .. key)
end

local function number(value, other)
    return type(value) == "number" and not issecretvalue(value) and value or other
end

local function within(value, least, most)
    return math.max(least, math.min(most, value))
end

local function inside()
    local module = DUI:GetModule(UNITS)
    local CB, Sample = ns.Internal(UNITS, "CastBar"), ns.Internal(UNITS, "PageSample")
    if not CB or not Sample or type(module.db) ~= "table" or not CastBar.Works() then
        return
    end
    for _, name in ipairs({ "Create", "Layout", "ShowSample", "SetTime" }) do
        if type(CB[name]) ~= "function" then
            return
        end
    end
    if type(Sample.New) == "function" then
        return CB, Sample, module
    end
end

-- How far a frame's parts reach past it, in its own units: outward (the portrait), up and down.
local function reach(f)
    local out, up, down = 0, 0, number(f.foot, 0)
    if f.tab and f.tab:IsShown() then
        up = number(f.tabHeight, 0)
    end
    local portrait = f.portrait
    if portrait and portrait:IsShown() then
        local half, middle, y = portrait:GetWidth() / 2, f:GetHeight() / 2, number(f.portraitY, 0)
        out = number(f.ringReach, 0)
        up, down = math.max(up, half + y - middle), math.max(down, half - y - middle)
    end
    return out, up, down
end

-- What the frames of the game have that their settings do not say: their sizes on the screen, how far they are apart
-- and how much higher the target's is, the last two in units of your frame.
local function measure()
    local frames = ns.Internal(UNITS, "frames") or {}
    local you, them = frames.player, frames.target
    if type(you) ~= "table" then
        return 1, 1
    end
    local mine = number(you:GetScale(), 1)
    if type(them) ~= "table" then
        return mine, mine
    end
    local ratio = them:GetEffectiveScale() / you:GetEffectiveScale()
    local right, left = number(you:GetRight()), number(them:GetLeft())
    local top, other = number(you:GetTop()), number(them:GetTop())
    return mine,
        number(them:GetScale(), 1),
        right and left and left * ratio - right,
        top and other and other * ratio - top
end

function Example.New(stage)
    local CB, Sample, module = inside()
    if not CB then
        return
    end
    local holder = CreateFrame("Frame", nil, stage)
    holder:SetAllPoints(stage)
    holder:Hide() -- until it is laid out: never half a picture

    local function newUnit(id)
        local sample = Sample.New(id, holder)
        sample.frame:ClearAllPoints()
        sample.frame:SetAllPoints(holder)
        -- Rows of auras would only make the frames smaller here.
        sample.auras, sample.f.sampleAuras = nil, nil
        return sample
    end
    local you, them = newUnit("player"), newUnit("target")
    them.castDraw = nil -- the target casts nothing here

    local own -- the bar while it hangs from neither frame
    local bar, text -- the one that plays, and the milliseconds on it
    local numbers = {} -- bar -> its milliseconds
    local kicks -- whether every second cast is interrupted
    local state, left, shown, turn = nil, 0, nil, false

    local function newBar()
        local made = CB.Create("player", nil, nil, { kind = "player", parent = holder, preview = true })
        made:EnableMouse(false)
        return made
    end

    -- ---------------------------------------------------------------------------------------------
    -- The cast
    -- ---------------------------------------------------------------------------------------------

    -- The time as DaylightUI writes it for your own casts. This stands in for the game's duration.
    local clock = {}
    function clock.GetRemainingDuration()
        return left
    end
    function clock.GetTotalDuration()
        return clock.total
    end

    local function writeTime()
        local tenth = math.floor(left * 10 + 0.5) -- as "%.1f" rounds
        if tenth == shown then
            return
        end
        shown = tenth
        if type(CB.WriteTime) == "function" then
            CB.WriteTime(bar, clock)
        else
            CB.SetTime(bar, string.format("%.1f", left))
        end
    end

    local function fill()
        local rest = left / clock.total
        bar.bar:SetValue(clock.channel and rest or 1 - rest)
        writeTime()
    end

    local function begin()
        bar.holding = nil -- of DaylightUI's: an interrupted cast is still on the bar
        CB.ShowSample(bar, CAST)
        local cast = type(bar.sampleCast) == "table" and bar.sampleCast or CAST
        clock.channel = type(cast.ticks) == "number"
        clock.total = clock.channel and CHANNEL_SECONDS or SECONDS
        local spell = module.db.playerCastbar.spell
        if type(spell) ~= "table" or spell.show ~= false then
            bar.text:SetFormattedText(
                Words.Compose(cast.text, Words.Rank(RANK, get("rank")), get("target") == true and TARGET or nil)
            )
        end
        if text then
            text:SetFormattedText("%d ms", DELAY)
            text:Show()
        end
        state, left, shown = "cast", clock.total, nil
        fill()
    end

    local function interrupt()
        state, left = "over", KICKED_FOR
        if type(CB.Interrupted) == "function" then
            CB.Interrupted(bar)
        end
        CB.SetTime(bar, "")
        bar.text:SetFormattedText(SPELL_INTERRUPTED_BY or "Interrupted by %s", KICKER)
        if text then
            text:Hide()
        end
    end

    local function play(_, elapsed)
        if not state then
            return
        end
        left = math.max(0, left - elapsed)
        if state == "over" then
            if left == 0 then
                turn = kicks and not turn
                begin()
            end
        elseif turn and 1 - left / clock.total >= KICKED_AT then
            interrupt()
        else
            fill()
            if left == 0 then
                state, left = "over", REST
            end
        end
    end
    -- An error stops the cast, not the page.
    holder:SetScript("OnUpdate", function(_, elapsed)
        if not ns.Try(play, holder, elapsed) then
            state = nil
        end
    end)

    -- ---------------------------------------------------------------------------------------------
    -- The layout
    -- ---------------------------------------------------------------------------------------------

    -- DaylightUI lays a preview's bar out as one that stands on its own, so the shape it has between the frames is
    -- asked for by hand: both ends at your frame's angle, with the lower corner out.
    local function layOwn(cfg, width, slope)
        local between = slope ~= nil
        local angled = between and slope > 0
        CB.Layout(own, {
            enabled = true,
            at = "free",
            x = 0,
            y = 0,
            width = width,
            height = cfg.height,
            showIcon = not between and cfg.showIcon,
            slant = not between and cfg.slant or angled,
            slantLeft = not between and cfg.slantLeft or angled,
            slantUnder = angled or cfg.slantUnder,
            slantUnderLeft = angled or cfg.slantUnderLeft,
            ownAngle = angled or cfg.ownAngle,
            lean = angled and slope or cfg.lean,
            reverseFill = not between and cfg.reverseFill,
            fitFrame = false,
            spell = cfg.spell,
            time = cfg.time,
            target = cfg.target,
            shell = cfg.shell,
        })
    end

    local example = {}

    function example.Draw(wide, room)
        local db = module.db
        local cfg = db.playerCastbar
        local at = type(CB.At) == "function" and CB.At("player", cfg) or cfg.at
        local both = db.target.enabled ~= false
        local mine, theirs, apart, higher = measure()
        higher = higher and math.abs(higher) <= MOST_OFF and higher or 0
        local y = within(number(cfg.y, 0), -MOST_Y, MOST_Y)

        holder:Show()
        you.Refresh(ROOMY, ROOMY)
        them.frame:SetShown(both)
        if both then
            them.Refresh(ROOMY, ROOMY)
        end
        local pf, tf = you.f, them.f
        pf:SetScale(mine)
        tf:SetScale(theirs)

        -- In units of the stage, before it all is made to fit: x from the left end, y down from the top of your frame.
        local out, up, down = reach(pf)
        local ahead, inner = out * mine, (out + pf:GetWidth()) * mine
        local top, bottom = -up * mine, (pf:GetHeight() + down) * mine
        local after, targetTop = 0, 0
        if both then
            out, up, down = reach(tf)
            after, targetTop = (tf:GetWidth() + out) * theirs, -higher * mine
            top = math.min(top, targetTop - up * theirs)
            bottom = math.max(bottom, targetTop + (tf:GetHeight() + down) * theirs)
        end

        local was = bar
        local long, barLeft, barTop, barScale, cut
        local over = 0 -- how far a larger spell icon reaches over and under the bar
        if at == "middle" then
            own = own or newBar()
            bar, barScale = own, mine
            local tall = number(cfg.height, 27)
            local slope = number(pf.slope, SLOPE)
            cut = cfg.slant ~= false and slope * tall or 0
            local near, far = BETWEEN - cut, BETWEEN - cut
            barTop = -y * mine
            if get("align") == "bottom" then
                local foot = pf:GetHeight() + number(pf.foot, 0)
                local ends = both and (targetTop + (tf:GetHeight() + number(tf.foot, 0)) * theirs) / mine or foot
                near, far = CastBar.Ends(pf, both and tf or nil, pf:GetEffectiveScale(), tall, cut, y, foot - ends)
                barTop = (foot - y - tall) * mine
            end
            if both then
                -- As far apart as in the game where there is room for it. With less, the bar gives way before the
                -- frames get smaller.
                local real = math.max(LEAST, apart or number(cfg.width, LEAST))
                long = within((wide - 2 * MARGIN - inner - after) / mine, LEAST, real)
                layOwn(cfg, long - near - (far or near), cfg.slant ~= false and slope or 0)
            else
                long = near + number(cfg.width, LEAST)
                layOwn(cfg, long - near, cfg.slant ~= false and slope or 0)
            end
            over = CastBar.Reach(own, cut)
            barLeft = inner + near * mine
            long = long * mine
        elseif at == "free" then
            own = own or newBar()
            bar = own
            local real = ns.Internal(UNITS, "playerCastbar")
            barScale = real and number(real:GetScale(), 1) or 1
            layOwn(cfg, cfg.width)
            long = APART
            over = CastBar.Reach(own)
            barLeft = (inner + long + after - own:GetWidth() * barScale) / 2
            barTop = bottom + UNDER + over * barScale
            bottom = barTop
        else
            bar, long = you.castShown, APART
            if own then
                own:Hide()
            end
            if bar then -- on your frame, which carries it
                local past = math.max(0, (bar:GetWidth() - pf:GetWidth()) / 2 + math.abs(number(cfg.x, 0)))
                local tall = bar:GetHeight()
                if at == "above" then
                    local _, tab = reach(pf)
                    top = math.min(top, -(tab + BETWEEN + y + tall + CastBar.Reach(bar)) * mine)
                else
                    local hung = at == "below"
                    bottom = math.max(
                        bottom,
                        (pf:GetHeight() + number(pf.foot, 0) + tall + (hung and 0 or BETWEEN - y)) * mine
                    )
                end
                long = long + past * mine
            end
        end

        local from, to = 0, inner + long + after
        if barLeft then
            bottom = math.max(bottom, barTop + (own:GetHeight() + over) * barScale)
            top = math.min(top, barTop - over * barScale)
            from = math.min(from, barLeft)
            to = math.max(to, barLeft + own:GetWidth() * barScale)
        end
        local most = math.max(LEAST_TALL, (room or ROOMY) - WORDS_TALL)
        local fit = math.min(1, (wide - 2 * MARGIN) / (to - from), (most - 2 * MARGIN) / (bottom - top))
        local start = (wide - (to - from) * fit) / 2

        local function place(region, scale, x, low)
            scale = scale * fit
            region:SetScale(scale)
            region:ClearAllPoints()
            region:SetPoint(
                "TOPLEFT",
                holder,
                "TOPLEFT",
                (start + (x - from) * fit) / scale,
                -(MARGIN + (low - top) * fit) / scale
            )
        end
        place(pf, mine, ahead, 0)
        place(tf, theirs, inner + long, targetTop)
        if barLeft then
            place(own, barScale, barLeft, barTop)
        end

        for _, words in pairs(numbers) do
            words:Hide()
        end
        local before, rest, total = state, left, clock.total
        state = nil
        if bar then
            text = CastBar.Dress(bar, cut, numbers[bar])
            numbers[bar] = text or numbers[bar]
            local now = get("kicker") == true and not (type(db.casts) == "table" and db.casts.flash == false)
            local same = now == kicks and bar == was and before == "cast"
            if now ~= kicks then
                kicks, turn = now, now -- what was just switched on is seen in this cast
            end
            -- DaylightUI has written its own sample on it. The cast goes on from where it was.
            begin()
            if same and total == clock.total then
                left = rest
                fill()
            end
            bar:SetAlpha(cfg.enabled == false and OFF_ALPHA or 1)
        end
        return math.ceil((bottom - top) * fit + 2 * MARGIN), at
    end

    function example.Hide()
        state = nil
        holder:Hide()
    end
    return example
end

-- DaylightUI draws a page's example again when a row of that page is changed. A frame that is moved, another profile
-- and a setting of another page do not tell it.
local queued = false
function Example.Follow(stage)
    local function changed(scope)
        if queued or not stage:IsVisible() or scope and scope ~= UNITS and scope ~= "Lustre" and scope ~= "General" then
            return
        end
        queued = true
        C_Timer.After(0, function()
            queued = false
            API.RefreshOptions()
        end)
    end
    me.On("SettingChanged", changed)
    me.On("StyleChanged", function()
        changed()
    end)
    me.On("FramePlaced", function()
        changed()
    end)
end
