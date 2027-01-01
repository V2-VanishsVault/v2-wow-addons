-- The flight window (docs/plan/flights.md, "The window"): the strip of pictures, the words, the line with the creature
-- over it, in three sizes. It knows nothing of DaylightUI: who makes one tells it how far the flight is. So the
-- options page plays a flight in the same window as the one on the screen.
--
--   local w = ns.FlightWindow.New(parent, guard)   guard: ns.Guard's, round all that runs later
--   w.frame                       anchor it by its top. It is hidden until Open
--   w.Style(style)                { look, flyer, over, light, clouds, color, opacity, font, moves }
--   w.Set(route, source)          a flight (Route.lua) and who knows about it, below
--   w.Open()                      comes in
--   w.Land(run, closed)           it is over. run: the strip goes on to the destination first. closed() when gone
--   w.Hold()                      after Land: it stays at rest until w.Close(), for a postcard that grows out of it.
--                                 Its words, line and shades go at once
--   w.Ready()                     after Hold: whether only the picture of the destination is left
--   w.Yield(strata)               the postcard has taken its place: only the creature still flies off, in front of it.
--                                 strata: that of the card where it is not the parent's
--   w.Close(at_once), w.Dim(on)   goes; steps back to a fifth while a banner plays
--   w.Box()                       the window's width and height, and the picture's in full: 340, 124, 490, 245
--   w.Says()                      whether the small line is on and the window in the air
--
-- source: { show = { label, time, line, stops, from }, Progress(), Words(), Leave = { tip, click }, Busy() }
--   Progress()  0 to 1, and the seconds of the whole flight or nil. Nothing at all: nobody knows the time
--   Words()     "Flying to", the name, the time and its color, and whether one can land early. All may be nil
--   Zone()      the zone below, for the page's example. Without it, the one the game names
--   Busy()      whether a banner plays, and the window steps back. May be left out
--
-- What runs each frame makes no table, no function and no text. Words are made only when they change.
local _, ns = ...
if not ns.me then
    return
end

local API, Route, Strip, Flyer, Kit = ns.API, ns.FlightRoute, ns.FlightStrip, ns.Flyer, ns.BannerKit
local smooth = Route.Smooth
local Window = {}
ns.FlightWindow = Window

-- From the upper left corner, in units. pw, step: a picture's width, and from the middle of one to the next.
Window.SIZES = {
    standard = {
        w = 340,
        h = 124,
        pw = 490,
        step = 410,
        pad = 13,
        line = { from = 32, to = 308, y = 101, thick = 3, first = 7, stop = 6, last = 10 },
        bird = { size = 50, up = 15 },
        label = { y = 8, size = 11 },
        name = { y = 20, size = 18, most = 220 },
        time = { y = 9, size = 17 },
        foot = { y = 107, size = 11, most = 300 },
    },
    large = {
        w = 420,
        h = 160,
        pw = 600,
        step = 500,
        pad = 16,
        line = { from = 38, to = 382, y = 133, thick = 3, first = 7, stop = 6, last = 10 },
        bird = { size = 62, up = 19 },
        label = { y = 9, size = 11 },
        name = { y = 22, size = 22, most = 280 },
        time = { y = 11, size = 20 },
        foot = { y = 141, size = 12, most = 340 },
    },
    small = {
        w = 300,
        h = 64,
        pw = 430,
        step = 350,
        pad = 12,
        line = { from = 18, to = 282, y = 53, thick = 2, first = 5, stop = 4, last = 7 },
        bird = { size = 26, up = 8 },
        name = { y = 8, size = 15, most = 200 },
        time = { y = 8, size = 15 },
    },
}

local CREAM, QUIET = { 1, 245 / 255, 222 / 255 }, { 206 / 255, 200 / 255, 186 / 255 }
local TRACK, UNLIT, CORE =
    { 150 / 255, 146 / 255, 138 / 255 }, { 196 / 255, 190 / 255, 178 / 255 }, { 0.275, 0.26, 0.235 }
local THIN = { 214 / 255, 208 / 255, 196 / 255 }
local WHITE = "Interface\\Buttons\\WHITE8X8"
-- The shades. POOL: how much of pool.png is full, as in tools/flight-art/build.ts.
local HEAD, FOOT, SMALL_HEAD, SMALL_ALL = 0.47, 0.7, 0.55, 0.2
local POOL_WIDE, POOL_HIGH = 0.75, 0.5
local SOFT, SOFT_SMALL, FLAT = 46, 30, 1.7
local FOOT_ABOVE = 22
local LEAST = 0.6 -- how small a long name may get

local COME, GO, RUN, AWAY, FAR = 0.4, 0.3, 0.3, 0.4, 120 -- seconds, and how far the creature leaves
local WORDS_GO, WORDS_HURRY = 0.2, 0.1
local GLIDE, NEW_PLACE = 0.5, 1
local TICK, LIGHT = 0.1, 60
local CALM, EDGE = 0.75, 0.5
local DIM = 0.2
local STEP_ASIDE, BUTTON = 22, 18
local APART, ROOM = 8, 12 -- between the name and the time, and the steps of the name's room
local HIT = 16
local ABOVE_CARD = 60 -- the creature flies in front of the postcard

local function plain(value)
    return not issecretvalue(value) and type(value) == "string" and value ~= "" and value or nil
end

local function toward(from, to, by)
    if from < to then
        return math.min(to, from + by)
    end
    return math.max(to, from - by)
end

local function paint(texture, color, alpha)
    texture:SetVertexColor(color[1], color[2], color[3], alpha or 1)
end

local function sheet(parent, over)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints(parent)
    frame:SetFrameLevel(parent:GetFrameLevel() + over)
    frame:EnableMouse(false)
    return frame
end

local function plate(parent, layer, level, file)
    local texture = parent:CreateTexture(nil, layer, nil, level)
    texture:SetTexture(file or WHITE)
    return texture
end

function Window.New(parent, guard)
    local w = {}
    local frame = CreateFrame("Frame", nil, parent)
    w.frame = frame
    frame:SetClampedToScreen(true)
    frame:EnableMouse(false)
    frame:Hide()
    local level = frame:GetFrameLevel()
    local shadow = plate(frame, "BACKGROUND", -8, ns.Texture("flight/shadow", "png"))
    shadow:SetTextureSliceMargins(11, 11, 11, 11)
    shadow:SetPoint("TOPLEFT", frame, "TOPLEFT", -10, 10)
    shadow:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 10, -10)
    -- Dark ground under the strip, so that the world never shines through while one picture gives way to another.
    local ground = plate(frame, "BACKGROUND", -7)
    ground:SetAllPoints(frame)
    ground:SetVertexColor(0.06, 0.07, 0.08)

    local strip = Strip.New(frame)
    w.strip = strip
    -- Cut at the edge, like the strip: the creature flies out through it.
    local over = sheet(frame, 6)
    over:SetClipsChildren(true)
    local shades = sheet(over, 1)
    local lines = sheet(over, 2)
    local wings = sheet(over, 4)
    local words = sheet(frame, 12)
    local rim = sheet(frame, 14)
    w.words, w.lines = words, lines

    local head = plate(shades, "BACKGROUND", 1, ns.Texture("flight/pool", "png"))
    local clock = plate(shades, "BACKGROUND", 2, ns.Texture("flight/pool", "png"))
    local foot = plate(shades, "BACKGROUND", 3, ns.Texture("flight/foot", "png"))
    local all = plate(shades, "BACKGROUND", 0)
    all:SetAllPoints(shades)
    w.shades = { head = head, clock = clock, foot = foot, all = all }

    local flyer = Flyer.New(wings)
    w.flyer = flyer

    local function text(layer)
        local line = words:CreateFontString(nil, layer or "ARTWORK")
        line:SetWordWrap(false)
        line:SetShadowColor(0, 0, 0, 0.8)
        line:SetShadowOffset(1, -1)
        line:SetFont(API.Font(), 12, "OUTLINE")
        return line
    end
    local label, name, time, small = text(), text(), text(), text()
    w.label, w.name, w.time, w.small = label, name, time, small
    label:SetJustifyH("LEFT")
    name:SetJustifyH("LEFT")
    time:SetJustifyH("RIGHT")

    local edges = {}
    for i = 1, 8 do
        edges[i] = plate(rim, "ARTWORK", i <= 4 and 1 or 0)
    end
    local bed = plate(lines, "ARTWORK", 0)
    local track = plate(lines, "ARTWORK", 1)
    local fill = plate(lines, "ARTWORK", 2)
    fill:SetSnapToPixelGrid(false)
    fill:SetTexelSnappingBias(0)
    w.fill = fill
    local dots, used, placed = {}, 0, 0 -- dots that are not wanted are never made: the list can have holes
    w.dots = dots

    local size, style, route, source = Window.SIZES.standard, nil, nil, nil
    local state = "off" -- "fly", "land", "rest"
    local shown, offset, pace = 0, 0, 0 -- how far it looks; what is still to glide, and how fast
    local last, total, known = nil, nil, nil
    local fade, goal, dim, dimmed = 0, 0, 1, false
    local swap, swapLong, swapTo = nil, 0, nil -- the strip goes out and in again, and what it is then
    local landed, runs, runFrom, aside, closed = 0, false, nil, 0, nil
    local held, yielded, busy = false, false, false
    local acc, lightAt, second = 0, 0, 0
    local r, g, b = 1, 1, 1
    local still = 1
    local said, saidAt, next, nextAt, zone = nil, nil, nil, 1, nil
    local was = {} -- the words that stand there
    local room = 0 -- how wide the name may be beside the time
    local leave, hint

    -- -----------------------------------------------------------------------------------------
    -- Words
    -- -----------------------------------------------------------------------------------------

    -- A long name gets smaller, down to LEAST, then it ends in dots. Gives the width it has.
    local function fit(line, value, tall, most)
        line:SetFont(style.font, tall, "OUTLINE")
        line:SetWidth(0)
        line:SetText(value)
        local wide = line:GetUnboundedStringWidth()
        if issecretvalue(wide) then
            line:SetWidth(most)
            return most
        end
        if wide > most then
            local part = math.max(LEAST, most / wide)
            line:SetFont(style.font, tall * part, "OUTLINE")
            wide = math.min(most, wide * part)
            line:SetWidth(most)
        end
        return wide
    end

    local function corner(line, point, x, y)
        line:ClearAllPoints()
        line:SetPoint(point, frame, point, x, -y)
    end

    -- A pool of shade in an upper corner: full for so much, then soft. right: the same, mirrored.
    local function pool(shade, full, low, right)
        local soft = size.foot and SOFT or SOFT_SMALL
        local wide = soft * FLAT
        -- The file is full on its first part. So much of that is cut off that the soft part gets the width it should.
        local x = POOL_WIDE - math.min(POOL_WIDE, (1 - POOL_WIDE) * full / wide)
        local y = POOL_HIGH - math.min(POOL_HIGH, (1 - POOL_HIGH) * low / soft)
        shade:SetSize(full + wide, low + soft)
        shade:ClearAllPoints()
        if right then
            shade:SetPoint("TOPRIGHT", shades, "TOPRIGHT", 0, 0)
            shade:SetTexCoord(1, x, y, 1)
        else
            shade:SetPoint("TOPLEFT", shades, "TOPLEFT", 0, 0)
            shade:SetTexCoord(x, 1, y, 1)
        end
    end

    local function sayTime(value, tr, tg, tb, can)
        local tall, top = size.time.size, size.time.y
        if not known then
            value = value and value .. " in the air"
            tr, tg, tb, tall, top = QUIET[1], QUIET[2], QUIET[3], tall - 5, top + 1
        end
        local inset = size.pad + (can and STEP_ASIDE or 0)
        local wide = fit(time, value or "", tall, size.w / 2)
        corner(time, "TOPRIGHT", -inset, top)
        time:SetTextColor(tr or CREAM[1], tg or CREAM[2], tb or CREAM[3])
        pool(clock, inset + wide * 0.9, top + tall * 0.6, true)
        -- What is left for the name beside it. In steps, or a long name would change its size with each second.
        return math.floor((size.w - size.pad - inset - wide - APART) / ROOM) * ROOM
    end

    local function askLeave(can)
        if can and not leave and source.Leave then
            leave = API.IconButton(words, "ui-leave.png", source.Leave.tip, source.Leave.click, BUTTON)
            leave:SetFrameLevel(words:GetFrameLevel() + 3)
            w.leave = leave
        end
        if leave then
            leave:SetShown(can)
            leave:ClearAllPoints()
            leave:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -6)
        end
    end

    local function sayAll()
        local heading, place, value, tr, tg, tb, can = source.Words()
        local show = source.show
        can = can == true and state == "fly"
        value = show.time and value or nil
        if was.value ~= value or was.can ~= can or was.red ~= tr or was.green ~= tg or was.known ~= known then
            was.value, was.can, was.red, was.green, was.known = value, can, tr, tg, known
            room = math.min(size.name.most, sayTime(value, tr, tg, tb, can))
            clock:SetShown(value ~= nil)
            askLeave(can)
        end
        if was.place ~= place or was.heading ~= heading or was.room ~= room then
            was.place, was.heading, was.room = place, heading, room
            local up = size.label and not (show.label and heading) and 5 or 0
            label:SetText("")
            if size.label and show.label and heading then
                fit(label, heading, size.label.size, room)
                corner(label, "TOPLEFT", size.pad, size.label.y)
            end
            local wide = fit(name, place or "", size.name.size, room)
            corner(name, "TOPLEFT", size.pad, size.name.y - up)
            pool(head, size.pad + wide * 0.9, size.name.y + size.name.size * 0.6)
        end
    end

    -- The small line: what it is about is compared first, so a text is joined only when it is a new one.
    local function sayWhere()
        if not (size.foot and style.over) then
            return
        end
        local kind, at = Route.Say(route, shown, known and total or nil)
        if kind == "from" and not (source.show.from and route.points[1].name) then
            kind, at = "zone", nil
        elseif kind == "point" and not route.points[at].name then
            kind, at = "zone", nil
        end
        local about = at or zone or ""
        if said == kind and saidAt == about then
            return
        end
        local first = said == nil
        said, saidAt = kind, about
        if kind == "from" then
            next = "Leaving " .. route.points[1].name
        elseif kind == "point" then
            next = "Now passing over " .. route.points[at].name
        else
            next = zone and "Now passing over " .. zone or ""
        end
        if first then
            fit(small, next, size.foot.size, size.foot.most)
            next, nextAt = nil, 1
            small:SetAlpha(1)
        end
    end

    local function turnWhere(dt)
        if next then
            nextAt = math.max(0, nextAt - dt / 0.1)
            if nextAt == 0 then
                fit(small, next, size.foot.size, size.foot.most)
                next = nil
            end
        else
            nextAt = math.min(1, nextAt + dt / 0.1)
        end
        small:SetAlpha(nextAt)
    end

    -- -----------------------------------------------------------------------------------------
    -- The line
    -- -----------------------------------------------------------------------------------------

    local function newDot(i)
        local dot = {}
        dot.rim = plate(lines, "OVERLAY", 0, ns.Texture("flight/dot", "png"))
        dot.disc = plate(lines, "OVERLAY", 1, ns.Texture("flight/dot", "png"))
        dot.core = plate(lines, "OVERLAY", 2, ns.Texture("flight/dot", "png"))
        dot.rim:SetVertexColor(0, 0, 0, 0.85)
        dot.disc:SetPoint("CENTER", dot.rim, "CENTER", 0, 0)
        dot.core:SetPoint("CENTER", dot.rim, "CENTER", 0, 0)
        local hit = CreateFrame("Frame", nil, words)
        hit:SetSize(HIT, HIT)
        hit:SetPoint("CENTER", dot.rim, "CENTER", 0, 0)
        hit:SetScript(
            "OnEnter",
            guard(function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(dot.name or "")
                GameTooltip:Show()
            end)
        )
        hit:SetScript("OnLeave", function(self)
            if GameTooltip:IsOwned(self) then
                GameTooltip:Hide()
            end
        end)
        -- Only the pointing: a click still turns the camera. After the scripts, which switch clicks on.
        hit:SetMouseMotionEnabled(true)
        hit:SetMouseClickEnabled(false)
        dot.hit = hit
        dots[i] = dot
        return dot
    end

    local function wide(dot, side)
        if dot.side ~= side then
            dot.side = side
            dot.rim:SetSize(side + 2.4, side + 2.4)
            dot.disc:SetSize(side, side)
            dot.core:SetSize(side / 2, side / 2)
        end
    end

    local function lightDot(dot, lit)
        if dot.lit ~= lit then
            dot.lit = lit
            paint(dot.disc, lit and style.color or UNLIT)
            paint(dot.core, lit and CREAM or CORE)
        end
    end

    local function layDots()
        local line, show = size.line, source.show
        local count = #route.points
        used = 0
        placed = math.max(placed, count)
        for i = 1, placed do
            local between = i > 1 and i < count
            local on = known and show.line and i <= count and (not between or route.timed and show.stops)
            local dot = dots[i] or on and newDot(i)
            if on then
                used = i
                dot.on, dot.lit, dot.side = true, nil, nil
                dot.base = i == 1 and line.first or between and line.stop or line.last
                dot.between = between
                dot.name = i < count and route.points[i].name or nil
                local x = line.from + (line.to - line.from) * route.shares[i]
                dot.rim:ClearAllPoints()
                dot.rim:SetPoint("CENTER", lines, "TOPLEFT", x, -line.y)
                wide(dot, dot.base)
            end
            if dot then
                dot.on = on
                dot.rim:SetShown(on)
                dot.disc:SetShown(on)
                dot.core:SetShown(on and i == count)
                dot.hit:SetShown(on and dot.name ~= nil)
            end
        end
    end

    local function layLine()
        local line = size.line
        local on, long = source.show.line, line.to - line.from
        local thick = known and line.thick or 1
        for _, one in ipairs({ bed, track, fill }) do
            one:ClearAllPoints()
            one:SetPoint("LEFT", lines, "TOPLEFT", line.from - (one == bed and 1 or 0), -line.y)
        end
        bed:SetSize(long + 2, line.thick + 2)
        bed:SetVertexColor(0, 0, 0, 0.72)
        track:SetSize(long, thick)
        paint(track, known and TRACK or THIN, known and 0.75 or 0.6)
        fill:SetSize(0.01, line.thick)
        paint(fill, style.color)
        bed:SetShown(on and known)
        track:SetShown(on)
        fill:SetShown(on and known)
        layDots()
    end

    -- Each frame: how far the fill and the creature are, and what is close.
    local function drawLine()
        local line = size.line
        local long = line.to - line.from
        local at = known and shown or 0.5
        if known and source.show.line then
            fill:SetWidth(math.max(0.01, long * shown))
            for i = 1, used do
                local dot = dots[i]
                if dot and dot.on then
                    lightDot(dot, shown >= route.shares[i] - 0.001)
                    if dot.between and total then
                        local near = Route.Near(route, i, total, 8)
                        local off = math.abs(route.shares[i] - shown) * total / near
                        wide(dot, dot.base * (1 + 0.5 * (1 - smooth(0, 1, off))))
                    end
                end
            end
        end
        flyer.At(line.from + long * at + aside, -(line.y - size.bird.up))
    end

    -- -----------------------------------------------------------------------------------------
    -- Looks
    -- -----------------------------------------------------------------------------------------

    local function layEdge()
        for i, edge in ipairs(edges) do
            local inner = i > 4
            local inset, thick = inner and 2 or 0, inner and 1 or 2
            local side = (i - 1) % 4
            edge:ClearAllPoints()
            if side < 2 then -- above and below
                local point = side == 0 and "TOP" or "BOTTOM"
                local y = side == 0 and -inset or inset
                edge:SetHeight(thick)
                edge:SetPoint(point .. "LEFT", rim, point .. "LEFT", inset, y)
                edge:SetPoint(point .. "RIGHT", rim, point .. "RIGHT", -inset, y)
            else
                local point = side == 2 and "LEFT" or "RIGHT"
                local x = side == 2 and inset or -inset
                edge:SetWidth(thick)
                edge:SetPoint("TOP" .. point, rim, "TOP" .. point, x, -inset - thick)
                edge:SetPoint("BOTTOM" .. point, rim, "BOTTOM" .. point, x, inset + thick)
            end
            if inner then
                edge:SetVertexColor(0, 0, 0, 0.7)
            else
                paint(edge, style.color)
            end
        end
    end

    local function layShades()
        local strong = size.foot and HEAD or SMALL_HEAD
        w.strong = { head = strong, clock = strong, foot = FOOT, all = SMALL_ALL }
        foot:SetShown(size.foot ~= nil)
        all:SetShown(size.foot == nil)
        if size.foot then
            foot:ClearAllPoints()
            foot:SetPoint("TOPLEFT", shades, "TOPLEFT", 0, -(size.line.y - FOOT_ABOVE))
            foot:SetPoint("BOTTOMRIGHT", shades, "BOTTOMRIGHT", 0, 0)
        end
    end

    local function colorShades()
        local red, green, blue = strip.Dark()
        local strong = w.strong
        head:SetVertexColor(red, green, blue, strong.head)
        clock:SetVertexColor(red, green, blue, strong.clock)
        foot:SetVertexColor(red, green, blue, strong.foot)
        all:SetVertexColor(red, green, blue, strong.all)
    end

    local function forget()
        for key in pairs(was) do
            was[key] = nil
        end
        said, saidAt, next, nextAt = nil, nil, nil, 1
        small:SetText("")
    end

    function w.Style(new)
        local looked = style and (style.look ~= new.look or style.clouds ~= new.clouds)
        style = new
        size = Window.SIZES[new.look] or Window.SIZES.standard
        frame:SetSize(size.w, size.h)
        strip.Lay(size)
        flyer.Is(new.flyer)
        flyer.Lay(size.bird.size, new.moves)
        layEdge()
        layShades()
        local ink = Kit.Readable(new.color)
        label:SetTextColor(ink[1], ink[2], ink[3])
        name:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
        small:SetTextColor(CREAM[1], CREAM[2], CREAM[3])
        small:SetShown(size.foot ~= nil and new.over)
        if size.foot then
            small:ClearAllPoints()
            small:SetPoint("TOP", frame, "TOP", 0, -size.foot.y)
        end
        lightAt = 0
        if route then
            forget()
            if looked then
                strip.Set(route, new.clouds)
            end
            strip.Drift(new.moves)
            w.Refresh()
        end
    end

    -- -----------------------------------------------------------------------------------------
    -- In the air
    -- -----------------------------------------------------------------------------------------

    local function showStrip()
        if known then
            strip.At(Route.Along(route, shown))
        else
            strip.Still(still)
        end
    end

    -- Half the leg that p lies on, as a share of the way.
    local function halfLeg(p)
        local shares = route.shares
        for i = 1, #shares - 1 do
            if p <= shares[i + 1] then
                return (shares[i + 1] - shares[i]) / 2
            end
        end
        return 0
    end

    -- The strip goes out and in again at another place, instead of racing there.
    local function swapIn(seconds, to)
        swap, swapLong, swapTo = 0, style.moves and seconds or 0, to
    end

    local function turnStrip(dt)
        local half = swapLong / 2
        local before = swap
        swap = swap + dt
        if before <= half and swap > half or swapLong == 0 then
            shown, offset = swapTo, 0
            swapTo = nil
            showStrip()
        end
        if swap >= swapLong then
            swap = nil
            strip.Fade(1)
        else
            strip.Fade(math.abs(swap - half) / half)
        end
    end

    local function follow(dt)
        local p, seconds = source.Progress()
        if (p ~= nil) ~= known then
            known = p ~= nil
            layLine()
            last, offset = p, 0
            shown = p or 0
            swapIn(0, shown)
        end
        if not known then
            return
        end
        total = seconds
        p = math.max(0, math.min(route.shares[route.goal], p))
        -- DaylightUI has another total now, or knows better where we are: glide there. Not at each frame's step.
        local usual = math.max(0.002, seconds and seconds > 0 and 4 * dt / seconds or 0)
        if last and math.abs(p - last) > usual and not swap then
            if math.abs(shown - p) < halfLeg(p) then
                offset = shown - p
                pace = style.moves and math.abs(offset) / GLIDE or 1e9
            else
                swapIn(GLIDE, p)
            end
        end
        last = p
        if swap and swapTo then
            swapTo = p -- it waits for the moment nothing is seen
            return
        end
        if offset ~= 0 then
            offset = toward(offset, 0, pace * dt)
        end
        shown = p + offset
    end

    local function run(dt)
        landed = landed + dt
        if not runs then
            return
        end
        local seconds = style.moves and RUN or 0
        if runFrom then
            local t = seconds > 0 and math.min(1, landed / seconds) or 1
            shown = runFrom + (route.shares[route.goal] - runFrom) * t
        end
        if style.moves then
            aside = math.min(1, landed / AWAY) ^ 2 * FAR
            local alpha = 1 - math.min(1, landed / AWAY)
            wings:SetAlpha(alpha)
        else
            wings:SetAlpha(0)
        end
        local left = style.moves and 1 - math.min(1, landed / (held and WORDS_HURRY or WORDS_GO)) or 0
        words:SetAlpha(left)
        lines:SetAlpha(left)
        if held then
            shades:SetAlpha(left)
        end
    end

    -- What the postcard draws itself from now on, or the window again.
    local function bare(on, layer)
        yielded = on
        strip.view:SetShown(not on)
        for _, one in ipairs({ ground, shadow, words, lines, shades, rim }) do
            one:SetShown(not on)
        end
        frame:SetFrameStrata(layer or parent:GetFrameStrata())
        frame:SetFrameLevel(level + (on and ABOVE_CARD or 0))
    end

    local function finish()
        state, fade, goal = "off", 0, 0
        frame:Hide()
        if yielded then
            bare(false)
        end
        local done = closed
        closed = nil
        if done then
            done()
        end
    end

    local function askZone()
        zone = source.Zone and source.Zone() or plain(GetZoneText())
        if not known and source.Map then
            local at = Route.At(route, source.Map())
            if at and at ~= still then
                still = at
                swapIn(NEW_PLACE, 0)
            end
        end
    end

    local function tick(now)
        if now >= lightAt then
            lightAt = now + LIGHT
            r, g, b = 1, 1, 1
            if style.light then
                r, g, b = Strip.Hour()
            end
        end
        if now >= second then
            second = now + 1
            askZone()
        end
        strip.Tick(now)
        if state == "fly" then
            if source.Busy then
                busy = source.Busy() == true
            end
            sayAll()
            sayWhere()
        end
        colorShades()
    end

    local function strength()
        frame:SetAlpha(style.opacity * fade * dim)
    end

    local function draw()
        if not swap or swapTo == nil then
            showStrip()
        end
        drawLine()
        local calm = state == "fly" and known and Route.Calm(route, shown, total) or 0
        strip.Light(r, g, b, 1 - (1 - CALM) * calm)
        if w.calm ~= calm then
            w.calm = calm
            rim:SetAlpha(1 - (1 - EDGE) * calm)
        end
    end

    local function step(_, dt)
        if state == "off" then
            return
        end
        if state == "fly" then
            follow(dt)
        else
            run(dt)
        end
        if swap then
            turnStrip(dt)
        end
        flyer.Step(dt)
        draw()
        if next or nextAt < 1 then
            turnWhere(dt)
        end
        acc = acc + dt
        if acc >= TICK then
            acc = 0
            tick(GetTime())
        elseif strip.Coming() then
            strip.Tick(GetTime())
        end
        if yielded then
            if landed >= AWAY then
                finish()
            end
            return
        elseif state == "land" and not held and landed >= (runs and RUN or 0) then
            goal = 0
        end
        local aim = (dimmed or busy) and DIM or 1
        if fade ~= goal or dim ~= aim or goal == 0 then -- over before its first frame: it still has to go
            fade = style.moves and toward(fade, goal, dt / (goal == 1 and COME or GO)) or goal
            dim = toward(dim, aim, dt / GO)
            strength()
            if fade == 0 and goal == 0 and state ~= "fly" then
                finish()
            end
        end
    end
    frame:SetScript("OnUpdate", guard(step))

    -- -----------------------------------------------------------------------------------------
    -- What others call
    -- -----------------------------------------------------------------------------------------

    --- Everything once, as after a change. Also for a picture that stands still.
    function w.Refresh()
        if not route or state == "off" then
            return
        end
        forget()
        layLine()
        tick(GetTime())
        draw()
        strength()
    end

    --- The pictures of a flight that may begin soon: they load while nothing shows.
    function w.Ahead(new)
        if state == "off" then
            route = new
            strip.Set(new, false)
        end
    end

    function w.Set(new, from)
        -- The same way with other times or another end: nothing is laid anew.
        local same = route and state == "fly" and route.key == new.key and #route.points == #new.points
        route, source = new, from
        if same then
            layLine()
            return
        end
        strip.Set(route, style.clouds)
        strip.Drift(style.moves)
        local p, seconds = source.Progress()
        known, total, last = p ~= nil, seconds, p
        shown, offset, swap, swapTo, still, aside, landed, held = p or 0, 0, nil, nil, 1, 0, 0, false
        strip.Fade(1)
        wings:SetAlpha(1)
        words:SetAlpha(1)
        lines:SetAlpha(1)
        shades:SetAlpha(1)
        if yielded then
            bare(false)
        end
        state, lightAt, second, w.calm = "fly", 0, 0, nil
        w.Refresh()
    end

    function w.Open()
        goal = 1
        closed = nil
        if not frame:IsShown() then
            fade = style.moves and 0 or 1
            strength()
            frame:Show()
        end
    end

    function w.Land(on, done)
        if state == "off" then
            return
        end
        closed = done
        state, landed, runs, runFrom, held = "land", 0, on == true, nil, false
        if not frame:IsVisible() then
            finish() -- nobody sees it, and its step does not run
            return
        end
        if not runs then
            return
        end
        local to = route.shares[route.goal]
        local before = route.goal > 1 and route.shares[route.goal - 1] or 0
        if known and not swap and shown >= (before + to) / 2 then
            runFrom = shown
        else
            still = route.goal
            swapIn(RUN, to)
        end
    end

    function w.Hold()
        held = state == "land"
        return held
    end

    function w.Ready()
        if not held or swap or landed < (style.moves and WORDS_HURRY or 0) then
            return false
        end
        return not runFrom or math.abs(Route.Along(route, shown) - route.goal) * size.step < 1
    end

    function w.Yield(layer)
        if state == "land" then
            held = false
            bare(true, layer)
        end
    end

    function w.Close(now)
        held = false
        if state == "off" then
            return
        elseif now or not frame:IsVisible() then
            finish()
        elseif not yielded then -- else only the creature is left, and it goes by itself
            state, runs = "land", false
        end
    end

    function w.Dim(on)
        dimmed = on == true
    end

    function w.Box()
        return size.w, size.h, size.pw, size.pw / 2
    end

    function w.Says()
        return state == "fly" and style.over == true and size.foot ~= nil
    end

    --- "fly", "land" or "off", how far it looks, and how far it has come in.
    function w.State()
        return state, shown, fade
    end

    --- Words for the whole window, or nil: when our own button cannot land early, they say what can.
    function w.Hint(value)
        if value and not hint then
            hint = CreateFrame("Frame", nil, frame)
            hint:SetFrameLevel(frame:GetFrameLevel() + 11)
            hint:SetAllPoints(frame)
            hint:SetScript(
                "OnEnter",
                guard(function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                    GameTooltip:SetText(self.words, 1, 1, 1, 1, true)
                    GameTooltip:Show()
                end)
            )
            hint:SetScript("OnLeave", function(self)
                if GameTooltip:IsOwned(self) then
                    GameTooltip:Hide()
                end
            end)
            hint:SetMouseMotionEnabled(true)
            hint:SetMouseClickEnabled(false)
            w.hint = hint
        end
        if hint then
            hint.words = value
            hint:SetShown(value ~= nil)
        end
    end

    return w
end
