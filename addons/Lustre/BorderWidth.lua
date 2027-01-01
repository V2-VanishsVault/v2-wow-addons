-- How wide a border is drawn (ADR-0147). DaylightUI gives every border the same number of pixels, General's "Border
-- thickness", so an icon of 20 pixels was nearly all border. Here the width goes by the size of the box, while one of
-- our styles is on it:
--
--   an icon (no side more than half as long again as the other)   9% of its short side
--   any other box                                                  20% of its short side
--
-- in whole pixels, at least one, and never more than DaylightUI would draw: so windows and most frames stay as they
-- are. The player's "Border width" is a percentage of that (Looks.Percent), and never fills more than half the box.
--
-- How: a shell keeps its maker's options in s.opts, and DaylightUI asks opts.borderPx for the width whenever it draws,
-- paints, or tells somebody how far to move contents in (Style.BorderPx). We put options of our own in front of the
-- maker's, with nothing in them but that answer. What is written to them goes on to the maker's.
--
-- Some makers move their contents in by General's number instead of asking (Mage's Table does). Their textures would
-- leave an empty ring, so what lies exactly that far in on all four sides is moved to the new edge, one frame later.
-- A bar that measures more than that by the old number (an icon beside it, an angled end, as DaylightUI's cast bars)
-- cannot be put right from outside. It keeps its maker's width.
--
-- Not here: nameplates (Borders.lua, Body.Layout), action buttons (ActionBorders.lua), and the client's aura buttons,
-- which are locked in a fight and have a thickness of their own in DaylightUI's Buffs.
local _, ns = ...
if not ns.me then
    return
end

local DUI = ns.DUI
local Style = DUI.Style
local Width = {}
ns.BorderWidth = Width

local ICON, OTHER, MOST = 0.09, 0.2, 0.25 -- shares of the short side
local SQUARE = 1.5
local NEAR = 0.3 -- of a pixel: what still counts as "exactly that far in"

--- The width in pixels. base: DaylightUI's own. w, h: the box in pixels, or nil when it is not known. percent: the
--- player's. least: the least it may be (one pixel).
function Width.Px(base, w, h, percent, least)
    least = least or 1
    if type(base) ~= "number" or base <= 0 then
        return base
    end
    local px = base
    if w and h then
        local short = math.min(w, h)
        local share = math.max(w, h) <= short * SQUARE and ICON or OTHER
        px = math.min(base, math.max(least, math.floor(short * share + 0.5)))
        if percent ~= 100 then
            px = math.min(math.floor(px * percent / 100 + 0.5), math.floor(short * MOST))
        end
    elseif percent ~= 100 then
        px = math.floor(px * percent / 100 + 0.5)
    end
    return math.max(least, px)
end

local function known(size)
    return type(size) == "number" and not issecretvalue(size) and size > 0 and size or nil
end

--- A frame's width and height in pixels; nothing while they are not known.
function Width.Size(frame)
    local w, h = known(frame:GetWidth()), known(frame:GetHeight())
    if w and h then
        local one = DUI.Pixel.Px(frame, 1)
        return w / one, h / one
    end
end

-- shell -> { theirs = the maker's options, ours = those in front, percent, base = DaylightUI's width, px = what was
-- laid out, moved = { [what we moved] = how far in it is now } }
local kept = setmetatable({}, { __mode = "k" })

local function widthNow(k, s, base)
    k.base = base
    if k.own then
        return base
    end
    local w, h = Width.Size(s:GetParent())
    if w then
        k.w, k.h = w, h -- (kept for when it is secret)
    end
    return Width.Px(base, k.w, k.h, k.percent)
end

-- Ours hold nothing themselves: DaylightUI's modules write "borderPx" and more into a shell's options at any time, and
-- all of it has to reach the maker's. But DaylightUI also skips a layout when it finds every option as it was, and
-- sees only what a table holds itself. So a number of ours goes up with each change.
local function put(k, s)
    local theirs = k.theirs
    local function width(general)
        local own = theirs.borderPx
        if type(own) == "function" then
            own = own(general)
        end
        if kept[s] ~= k then
            return own or general -- somebody kept these options after our style went
        end
        return widthNow(k, s, own or general)
    end
    local ours = { lustreChanges = 0 }
    k.ours = setmetatable(ours, {
        __index = function(_, key)
            if key == "borderPx" then
                return width
            end
            return theirs[key]
        end,
        __newindex = function(_, key, value)
            if key == "borderPx" and value == width then
                return -- our own answer, read and written back
            end
            if theirs[key] ~= value then
                theirs[key] = value
                ours.lustreChanges = ours.lustreChanges + 1
            end
        end,
    })
    s.opts = ours
end

-- ---------------------------------------------------------------------------------------------
-- Contents that did not ask
-- ---------------------------------------------------------------------------------------------

local CORNERS = {
    TOPLEFT = { 1, -1 },
    TOPRIGHT = { -1, -1 },
    BOTTOMLEFT = { 1, 1 },
    BOTTOMRIGHT = { -1, 1 },
}

-- How far in something lies at its top and bottom when that is the same, else nil; and whether it is so on all four
-- sides. "secret" while the game keeps its anchors to itself: in a fight even their number.
local function inset(object, frame)
    local points = object:GetNumPoints()
    if issecretvalue(points) then
        return "secret"
    elseif points ~= 2 then
        return nil
    end
    local far, first
    local whole = true
    for i = 1, 2 do
        local point, to, at, x, y = object:GetPoint(i)
        if issecretvalue(point) or issecretvalue(to) or issecretvalue(at) then
            return "secret"
        elseif issecretvalue(x) or issecretvalue(y) then
            return "secret"
        end
        local sign = CORNERS[point]
        if not sign or to ~= frame or at ~= point or type(x) ~= "number" or type(y) ~= "number" then
            return nil
        end
        local a, b = x * sign[1], y * sign[2]
        far = far or b
        if math.abs(b - far) > 0.01 or first and CORNERS[first][2] == sign[2] then
            return nil -- not one at the top and one at the bottom
        end
        whole = whole and math.abs(a - b) <= 0.01 and (first == nil or CORNERS[first][1] ~= sign[1])
        first = point
    end
    return far, whole
end

-- Whether something is not ours to move: closed to AddOns, or a protected frame. The picture on a secure button may
-- count as protected with it; that one is only for the time after a fight ("later").
local function closed(object, isRegion)
    if object:IsForbidden() then
        return true
    end
    local is = object.IsProtected and object:IsProtected()
    if issecretvalue(is) or is and not isRegion then
        return true
    end
    return is and InCombatLockdown() and "later" or false
end

local again -- below

local function fit(s, k)
    local frame = s:GetParent()
    if frame:IsForbidden() then
        return
    end
    local list = { frame:GetRegions() }
    local regions = #list
    for i = 1, regions do
        if closed(list[i], true) == "later" then
            return again(s, k)
        end
    end
    for _, child in ipairs({ frame:GetChildren() }) do
        list[#list + 1] = child
    end
    -- All is read before anything is changed: what the game keeps secret in a fight is looked at after it.
    local places = {}
    for i, object in ipairs(list) do
        if object ~= s and not closed(object, i <= regions) then
            local far, whole = inset(object, frame)
            if far == "secret" and DUI.Restricted() then
                return again(s, k)
            end
            places[object] = { far = far, whole = whole }
        end
    end
    local one = DUI.Pixel.Px(frame, 1)
    local from, to = k.base * one, k.px * one
    local last = k.last and k.last * one -- where contents lie that asked when the box had another size
    k.last = nil
    local moved = k.moved or {}
    k.moved = moved
    -- Two rounds: nothing is moved in a box that measures more than an even edge by the old number.
    local found
    for _, object in ipairs(list) do
        local place = places[object]
        if place and place.far ~= "secret" then -- (one that stays secret is left where it is)
            local far, whole = place.far, place.whole
            local ours = far and moved[object]
            moved[object] = nil -- (its maker may have put it elsewhere)
            if
                far
                and (
                    math.abs(far - from) <= NEAR * one
                    or ours and math.abs(far - ours) < 0.01
                    or last and math.abs(far - last) < 0.01
                )
            then
                local slant = Style.GetSlant and Style.GetSlant(frame)
                if to ~= from and not k.own and (not whole or slant and slant.side) then
                    k.own = true
                    Style.LayoutShell(s)
                    return
                elseif whole then
                    found = found or {}
                    found[object] = far
                end
            end
        end
    end
    for object, far in pairs(found or {}) do
        if math.abs(far - to) > 0.001 then
            object:ClearAllPoints()
            object:SetPoint("TOPLEFT", frame, "TOPLEFT", to, -to)
            object:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -to, to)
        end
        moved[object] = to ~= from and to or nil
    end
    if next(moved) == nil then
        k.moved = nil
    end
end

local waiting, queued = {}, false
local function fitAll()
    queued = false
    local now = waiting
    waiting = {}
    for s, k in pairs(now) do
        if kept[s] == k then
            ns.Try(fit, s, k)
        end
    end
end
-- The maker places its contents after it asked for the border, so this waits for the next frame.
local function later(s, k)
    waiting[s] = k
    if not queued then
        queued = true
        C_Timer.After(0, fitAll)
    end
end

-- After the fight, all that could not be moved in it.
local fighting = {}
function again(s, k)
    fighting[s] = k
    DUI.AfterRestrictions(function()
        for one, its in pairs(fighting) do
            fighting[one] = nil
            if kept[one] == its or not kept[one] and its.gone then
                ns.Try(fit, one, its)
            end
        end
    end, "Lustre:borderfit")
end

-- ---------------------------------------------------------------------------------------------
-- What Borders.lua calls
-- ---------------------------------------------------------------------------------------------

--- Before a shell's layout: its border goes by its size from now on.
function Width.Take(s, percent)
    local k = kept[s]
    if not k then
        k = {}
        kept[s] = k
    end
    k.percent = percent
    if k.ours and s.opts == k.theirs then
        s.opts = k.ours -- its maker laid it out again with the same ones
    elseif not k.ours or s.opts ~= k.ours then -- new, or its maker gave it other options
        k.theirs = s.opts
        put(k, s)
    end
end

--- After it. A shell laid out thinner or wider than its maker thinks has its contents looked at.
function Width.Laid(s)
    local k = kept[s]
    if k then
        local before = k.px
        k.px = Style.BorderPx(s:GetParent())
        if before and before ~= k.px and k.last == nil then
            k.last = before
        end
        if k.base and k.px and (k.px ~= k.base or k.moved or k.last) then
            later(s, k)
        end
    end
end

--- Its maker's own width again. The caller has it laid out.
function Width.Give(s)
    local k = kept[s]
    if not k then
        return
    end
    kept[s] = nil
    if s.opts == k.ours then
        s.opts = k.theirs
    end
    if k.moved and k.base then
        k.px, k.last, k.gone = k.base, nil, true
        ns.Try(fit, s, k)
    end
end

--- All of them.
function Width.Stop()
    for s in pairs(kept) do
        ns.Try(Width.Give, s)
    end
end

--- Whether a shell would have another width now than it was laid out with.
function Width.Changed(s)
    local k = kept[s]
    return k ~= nil and k.px ~= nil and Style.BorderPx(s:GetParent()) ~= k.px
end

--- Whether a shell's width can change with its size: it is narrower than DaylightUI's, or has no size yet.
function Width.Follows(s)
    local k = kept[s]
    return k ~= nil and (Style.BorderPx(s:GetParent()) ~= k.base or not k.w)
end

--- Whether only our width leaves a shell no room for a band: then its one line takes the border's color.
function Width.Thin(s)
    local k = kept[s]
    if not k or Style.IsHeavy(s) or s.opts.flat then
        return false
    end
    local least = s.opts.heavyMinPx or Style.HEAVY_MIN_PX or 3
    return k.base ~= nil and k.base >= least and Style.BorderPx(s:GetParent()) < least
end
