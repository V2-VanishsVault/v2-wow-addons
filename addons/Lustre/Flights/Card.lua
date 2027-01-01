-- The postcard that greets on landing (docs/plan/flights.md, "The postcard"): Postcard, Rune circle and the short one.
-- It only draws. Arrival.lua says when, and the options page plays it in its example.
--
--   local card = ns.FlightCard.New(parent, guard)   guard: ns.Guard's, round all that runs later
--   card.frame                 as large as the card at rest. Hang it by its top, above what it says in Card.TOP
--   card.Play(o)               o = { form = "postcard", "runes" or "short", place (Places.lua), name, font, flags,
--                              flyer, color = { r, g, b }, opacity, speed, moves, total = its seconds in all,
--                              light = of the hour, since = the moment of touchdown,
--                              words() -> the line below the name or nil; asked once, when the words come,
--                              box = { w, h } for the short one,
--                              ready() -> true when it may begin, or nil: at once,
--                              begin() -> where it opens from, { x, y, w, h, pw, turned, alpha }, or nil,
--                              done() when it is gone }
--   card.Leave(quick), card.Hide(), card.Showing()
--   ns.FlightCard.LIST         { id, label, desc } of the styles, in the order of the page
--   ns.FlightCard.SIZES, .TOP  width and height of each, and how far above DaylightUI's holder its top is
--
-- Where it opens from is measured from the middle of the card's top edge, y down, in the card's units.
--
-- All of it follows from one number, the seconds since touchdown (draw). So the window's box can become the picture's
-- without a jump, and a card that was hidden in between comes back right. Once it rests, nothing is drawn anew until
-- it leaves; only the ring turns, by the game's own animation. No texture here has a gradient, so each may fade itself
-- (ADR-0167). What runs each frame makes no table, function or text, but for the words, once.
local _, ns = ...
if not ns.me then
    return
end

local API, Places, Strip, Flyer, Kit = ns.API, ns.FlightPlaces, ns.FlightStrip, ns.Flyer, ns.BannerKit
local smooth = ns.FlightRoute.Smooth
local Card = {}
ns.FlightCard = Card

Card.LIST = {
    { id = "postcard", label = "Postcard", desc = "The picture on parchment, with a stamp of your creature." },
    { id = "runes", label = "Rune circle", desc = "A round picture in a ring of runes that turns." },
}
Card.SIZES = { postcard = { 384, 262 }, runes = { 320, 313 }, short = { 340, 124 } }
Card.TOP = { postcard = 120, runes = 126, short = 134 }

-- From the middle of the card's top edge. picture: how wide and high what shows of it is, its middle, and the width of
-- the whole picture. The words stand below each other, each by its top.
local FORMS = {
    postcard = { w = 360, h = 180, y = 102, full = 360, label = 202, name = 214, line = 244, most = 350, edge = 0.28 },
    runes = { w = 220, h = 220, y = 143, full = 440, label = 259, name = 271, line = 301, most = 350, edge = 0.1 },
}
local BEGIN, OPEN = 0.1, 0.45 -- the window opens
local FRAME, FRAMES = 0.42, 0.33 -- what is round the picture comes
local SAY, SAYS = 0.6, 0.25
local STAMP, STAMPS = 0.72, 0.15
local REST = 0.88 -- all of it is there
local GROW, GROWS = 0.9, 0.35 -- without a window to open from
local GO, QUICK, SHORT_GO = 0.4, 0.18, 0.3
local BUSY = 0.8 -- the most of its time a card may spend on coming and going, whatever its speed
local PATIENCE = 0.7 -- seconds it waits for the window to be ready
local LEAST = 0.6 -- how small a long name may get
local ROUND = 0.97 -- how much of round.png the circle fills, as in tools/flight-art/build.ts
local RING, DISC, SPIN = 286, 320, 48
local PAPER_INK, CREAM = { 58 / 255, 38 / 255, 24 / 255 }, { 1, 245 / 255, 222 / 255 }
local GEM_RIM = { 236 / 255, 214 / 255, 166 / 255 }
local STAMP_INK = { 40 / 255, 20 / 255, 8 / 255 }
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function clamp(t)
    return math.max(0, math.min(1, t))
end

local function mix(a, b, t)
    return a + (b - a) * t
end

-- A color as ink on paper: deeper, not only darker, or gold turns to olive.
local function inked(color)
    local r, g, b = color[1] ^ 2, color[2] ^ 2, color[3] ^ 2
    local bright = 0.3 * r + 0.59 * g + 0.11 * b
    local part = bright > 0.34 and 0.34 / bright or 1
    return { r * part, g * part, b * part }
end

local function free(texture)
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    return texture
end

local function sheet(parent, over)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetFrameLevel(parent:GetFrameLevel() + over)
    frame:EnableMouse(false)
    return frame
end

local function plate(parent, layer, level, file)
    local texture = free(parent:CreateTexture(nil, layer, nil, level))
    texture:SetTexture(file and ns.Texture("flight/" .. file, "png") or WHITE)
    return texture
end

-- Four thin plates round a frame, so far outside it.
local function border(parent, thick, out)
    local sides = {}
    for i, point in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local side = plate(parent, "ARTWORK", 1)
        if i < 3 then
            local y = i == 1 and out or -out
            side:SetHeight(thick)
            side:SetPoint(point .. "LEFT", parent, point .. "LEFT", -out, y)
            side:SetPoint(point .. "RIGHT", parent, point .. "RIGHT", out, y)
        else
            local x = i == 3 and -out or out
            side:SetWidth(thick)
            side:SetPoint("TOP" .. point, parent, "TOP" .. point, x, out - thick)
            side:SetPoint("BOTTOM" .. point, parent, "BOTTOM" .. point, x, -out + thick)
        end
        sides[i] = side
    end
    return sides
end

local function tint(list, color, alpha)
    for _, one in ipairs(list) do
        one:SetVertexColor(color[1], color[2], color[3], alpha or 1)
    end
end

function Card.New(parent, guard)
    local card = {}
    local frame = CreateFrame("Frame", nil, parent)
    card.frame = frame
    frame:SetClampedToScreen(true)
    frame:EnableMouse(false)
    frame:Hide()
    local body = sheet(frame, 1)
    body:SetPoint("CENTER", frame, "CENTER", 0, 0)
    card.body = body

    local shadow = plate(body, "BACKGROUND", -8, "shadow")
    shadow:SetTextureSliceMargins(11, 11, 11, 11)
    local paper = plate(body, "BACKGROUND", -6, "card")
    local disc = free(body:CreateTexture(nil, "BACKGROUND", nil, -5))
    disc:SetTexture(Kit.File("disc"))

    local view = sheet(body, 1) -- cuts the picture
    view:SetClipsChildren(true)
    local land, art = plate(view, "BACKGROUND", 0), plate(view, "BACKGROUND", 1)
    local round = free(view:CreateMaskTexture())
    round:SetTexture(ns.Texture("flight/round", "png"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    card.view, card.art, card.land, card.paper, card.round = view, art, land, paper, round

    local rim = sheet(view, 2) -- the window's own edge, which fades
    rim:SetAllPoints(view)
    local outer, inner = border(rim, 2, 0), border(rim, 1, -2)
    tint(inner, { 0, 0, 0 }, 0.7)

    local over = sheet(body, 6)
    over:SetPoint("TOPLEFT", view, "TOPLEFT", 0, 0)
    over:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)
    local line = border(over, 1, 4)
    local gemRim, gem = plate(over, "ARTWORK", 2, "gem"), plate(over, "ARTWORK", 3, "gem")
    gemRim:SetSize(14, 14)
    gem:SetSize(10, 10)
    gemRim:SetPoint("CENTER", over, "BOTTOM", 0, -3.5)
    gem:SetPoint("CENTER", over, "BOTTOM", 0, -3.5)
    gemRim:SetVertexColor(GEM_RIM[1], GEM_RIM[2], GEM_RIM[3])

    local ring = free(over:CreateTexture(nil, "ARTWORK", nil, 4))
    ring:SetTexture(ns.Texture("flight/ring", "png"))
    ring:SetPoint("CENTER", view, "CENTER", 0, 0)
    local spin = ring:CreateAnimationGroup()
    spin:SetLooping("REPEAT")
    local turn = spin:CreateAnimation("Rotation")
    turn:SetDegrees(-360)
    turn:SetDuration(SPIN)
    turn:SetSmoothing("NONE")
    card.ring, card.spin = ring, spin

    local haze = free(over:CreateTexture(nil, "ARTWORK", nil, 5))
    haze:SetTexture(Kit.File("haze"))
    haze:SetSize(420, 116)
    -- The foot of the short one is dark under its words.
    local foot = plate(view, "ARTWORK", 0, "foot")
    foot:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", 0, 0)
    foot:SetPoint("BOTTOMRIGHT", view, "BOTTOMRIGHT", 0, 0)

    local spot = sheet(body, 8) -- where the stamp lands. It grows about its own middle
    spot:SetSize(1, 1)
    local stamp = sheet(spot, 1)
    stamp:SetSize(50, 58)
    stamp:SetPoint("CENTER", spot, "CENTER", 0, 0)
    local stampPaper = plate(stamp, "ARTWORK", 0, "stamp")
    stampPaper:SetAllPoints(stamp)
    local stampColor = plate(stamp, "ARTWORK", 1)
    stampColor:SetSize(35, 43)
    stampColor:SetPoint("CENTER", stamp, "CENTER", 0, 0)
    local creature = free(stamp:CreateTexture(nil, "ARTWORK", nil, 2))
    creature:SetSize(35, 35)
    creature:SetPoint("CENTER", stamp, "CENTER", 0, 0)
    creature:SetVertexColor(STAMP_INK[1], STAMP_INK[2], STAMP_INK[3])
    card.stamp, card.creature = stamp, creature

    local words = sheet(body, 10)
    words:SetAllPoints(body)
    local function text()
        local one = words:CreateFontString(nil, "OVERLAY")
        one:SetFont(API.Font(), 12, "")
        one:SetWordWrap(false)
        one:SetJustifyH("CENTER")
        return one
    end
    local label, name, below = text(), text(), text()
    card.words, card.label, card.name, card.below = words, label, name, below

    local o, form -- what is played, and its numbers
    local state = "off" -- "wait", "come", "rest", "go"
    local from -- where it opens from
    local born, speed = 0, 1 -- the moment it began, and how fast it comes and goes
    local left, going, quick = 0, 0, false -- when it began to go, and for how long
    local there, said, tall = REST, false, 24 -- when all of it is there

    -- -----------------------------------------------------------------------------------------
    -- Words
    -- -----------------------------------------------------------------------------------------

    local function fit(one, value, size, most, flags)
        one:SetFont(o.font, size, flags)
        one:SetWidth(0)
        one:SetText(value)
        local wide = one:GetUnboundedStringWidth()
        if issecretvalue(wide) then
            one:SetWidth(most)
        elseif wide > most then
            one:SetFont(o.font, size * math.max(LEAST, most / wide), flags)
            one:SetWidth(most)
        end
    end

    local function say()
        said = true
        local onPaper = o.form == "postcard"
        local flags = onPaper and "" or "OUTLINE"
        local ink, color = onPaper and PAPER_INK or CREAM, onPaper and inked(o.color) or Kit.Readable(o.color, false)
        local most = form and form.most or o.box.w - 24
        local low = form == nil and o.box.h < 100 -- the Small window
        local top = form and form.label or low and 7 or o.box.h * 0.6
        fit(label, "Welcome to", 12, most, flags)
        fit(name, o.name, form and 27 or tall, most, flags)
        label:SetPoint("TOP", body, "TOP", 0, -top)
        name:SetPoint("TOP", body, "TOP", 0, -(top + 12))
        label:SetTextColor(color[1], color[2], color[3])
        name:SetTextColor(ink[1], ink[2], ink[3])
        local more = form and o.words and o.words() or nil
        below:SetShown(more ~= nil)
        if more then
            fit(below, more, 12, most, flags)
            below:SetPoint("TOP", body, "TOP", 0, -form.line)
            below:SetTextColor(ink[1], ink[2], ink[3])
        end
        for _, one in ipairs({ label, name, below }) do
            one:SetShadowColor(0, 0, 0, onPaper and 0 or 0.8)
            one:SetShadowOffset(1, -1)
        end
    end

    -- -----------------------------------------------------------------------------------------
    -- Each moment. u: seconds since touchdown as they are at speed 1
    -- -----------------------------------------------------------------------------------------

    -- The picture stands over the landscape of its kind once the game has loaded it.
    local function showArt()
        local loaded = o.art ~= nil and art:IsObjectLoaded()
        art:SetShown(loaded)
        land:SetShown(not loaded)
        return loaded or o.art == nil
    end

    -- up, landUp: how much higher the picture and the landscape lie, so that the best part is in the middle.
    local function picture(x, y, w, h, full, up, landUp)
        view:SetSize(w, h)
        view:SetPoint("CENTER", body, "TOP", x, -y)
        for i = 1, 2 do
            local one = i == 1 and land or art
            one:SetSize(full, full / 2)
            one:SetPoint("CENTER", view, "CENTER", 0, i == 1 and landUp or up)
        end
    end

    -- As much as the window has it: box = { h, pw }.
    local function higher(box, bare)
        local low, high = Places.Rows(o.place, box.h / box.pw, bare)
        return ((low + high) / 2 - 0.5) * box.pw / 2
    end

    local function draw(u)
        showArt()
        local open = from and smooth(BEGIN, BEGIN + OPEN, u) or 1
        local framed = from and smooth(FRAME, FRAME + FRAMES, u) or 1
        local early = from and 0 or 0.3 -- a card that opens from nothing has less to wait for
        local speaks = smooth(SAY - early, SAY - early + SAYS, u)
        local seen = from and 1 or clamp((u - BEGIN) / 0.2)
        if speaks > 0 and not said then
            say()
        end
        words:SetAlpha(speaks)
        body:SetScale(from and 1 or mix(GROW, 1, smooth(BEGIN, BEGIN + GROWS, u)))
        body:SetAlpha(seen)
        frame:SetAlpha(mix(from and from.alpha or o.opacity, o.opacity, open))
        if not form then -- the short one: the window as it is, with other words
            speaks = smooth(BEGIN, BEGIN + SAYS, u)
            if not said then
                say()
            end
            words:SetAlpha(speaks)
            foot:SetAlpha(speaks)
            return
        end
        local w, h = from and mix(from.w, form.w, open) or form.w, from and mix(from.h, form.h, open) or form.h
        local x, y = from and mix(from.x, 0, open) or 0, from and mix(from.y, form.y, open) or form.y
        local full = from and mix(from.pw, form.full, open) or form.full
        local rest = from and 1 - open or 0
        picture(x, y, w, h, full, from and from.up * rest or 0, from and from.landUp * rest or 0)
        rim:SetAlpha(from and 1 - smooth(BEGIN, BEGIN + form.edge, u) or 0)
        if o.form == "postcard" then
            local rand, lower = 12 * framed, 70 * framed
            paper:SetSize(w + 2 * rand, h + rand + lower)
            paper:SetPoint("TOP", body, "TOP", x, -(y - h / 2 - rand))
            paper:SetShown(framed > 0)
            -- The shadow begins under the worn edge, or the ground would shine through between them.
            shadow:SetSize(w + 2 * rand + 14, h + rand + lower + 14)
            shadow:SetPoint("TOP", body, "TOP", x, -(y - h / 2 - rand - 7))
            over:SetAlpha(speaks)
            local lands = smooth(STAMP - early, STAMP - early + STAMPS, u)
            stamp:SetAlpha(clamp(2 * lands))
            stamp:SetScale(mix(1.5, 1, lands))
        else
            -- The window closes to a round one, and only then the ring comes.
            local half = from and math.sqrt(from.w ^ 2 + from.h ^ 2) / 2 + 2 or 111
            local radius = from and mix(half, 111, smooth(BEGIN, BEGIN + 0.3, u)) or 111
            round:SetSize(2 * radius / ROUND, 2 * radius / ROUND)
            disc:SetAlpha(0.9 * framed)
            over:SetAlpha(framed)
            local across = mix(330, RING, framed)
            ring:SetSize(across, across)
            shadow:SetAlpha(from and 1 - smooth(BEGIN, BEGIN + 0.1, u) or 0) -- it is square
            shadow:SetSize(w + 20, h + 20)
            shadow:SetPoint("TOP", body, "TOP", x, -(y - h / 2 - 10))
        end
    end

    local function away(t)
        frame:SetAlpha(o.opacity * (1 - t))
        if quick or not form then
            return
        end
        words:SetAlpha(1 - clamp(t * 3)) -- the words go first, as with the banners
        if o.form == "postcard" then
            stamp:SetAlpha(1 - clamp(t * 3))
            body:SetPoint("CENTER", frame, "CENTER", 0, 14 * t * t)
        else
            local across = RING * (1 + 0.25 * t)
            ring:SetSize(across, across)
        end
    end

    -- -----------------------------------------------------------------------------------------
    -- What it is made of this time
    -- -----------------------------------------------------------------------------------------

    local function lay()
        local size = form and Card.SIZES[o.form] or nil
        local wide, high = size and size[1] or o.box.w, size and size[2] or o.box.h
        frame:SetSize(wide, high)
        body:SetSize(wide, high)
        body:SetPoint("CENTER", frame, "CENTER", 0, 0)
        local postcard, runes = o.form == "postcard", o.form == "runes"
        paper:SetShown(postcard)
        disc:SetShown(runes)
        ring:SetShown(runes)
        haze:SetShown(runes)
        for _, side in ipairs(line) do
            side:SetShown(postcard)
        end
        gem:SetShown(postcard)
        gemRim:SetShown(postcard)
        stamp:SetShown(postcard)
        foot:SetShown(form == nil)
        for _, one in ipairs({ land, art }) do
            one:RemoveMaskTexture(round)
            if runes then
                one:AddMaskTexture(round)
            end
        end
        spin:Stop()
        shadow:SetAlpha(1)
        over:SetAlpha(1)

        local r, g, b = 1, 1, 1
        if o.light and not o.place.night then
            r, g, b = Strip.Hour()
        end
        local turned = from ~= nil and from.turned == true
        land:SetTexture(ns.Texture(Places.Land(o.place), "blp"))
        land:SetTexCoord(turned and 1 or 0, turned and 0 or 1, 0, 1)
        land:SetVertexColor(r, g, b)
        o.art = Places.Art(o.place)
        if o.art then
            art:SetTexture(o.art)
        end
        art:SetVertexColor(r, g, b)

        tint(outer, o.color)
        if postcard then
            local ink = inked(o.color)
            tint(line, ink, 0.85)
            gem:SetVertexColor(ink[1], ink[2], ink[3])
            creature:SetTexture(Flyer.File(o.flyer))
            Flyer.Cell(creature, Flyer.STAMP)
            stampColor:SetVertexColor(o.color[1], o.color[2], o.color[3])
            spot:SetPoint("CENTER", body, "TOP", 150, -46)
        elseif runes then
            round:SetPoint("CENTER", view, "CENTER", 0, 0)
            disc:SetSize(DISC, DISC)
            disc:SetPoint("CENTER", body, "TOP", 0, -form.y)
            haze:SetPoint("TOP", body, "TOP", 0, -(form.y + form.h / 2 - 22))
            local light = Kit.Shade(o.color, 0.1)
            ring:SetVertexColor(light[1], light[2], light[3])
            if o.moves then
                spin:Play()
            end
        else
            tall = o.box.h < 100 and 22 or 24
            local dark = Places.Dark(o.place)
            foot:SetVertexColor(dark[1], dark[2], dark[3], 0.8)
            foot:SetHeight(o.box.h < 100 and o.box.h or o.box.h * 0.66)
            rim:SetAlpha(1)
            local box = o.box
            picture(0, box.h / 2, box.w, box.h, box.pw, higher(box), higher(box, true))
            shadow:SetSize(o.box.w + 20, o.box.h + 20)
            shadow:SetPoint("TOP", body, "TOP", 0, 10)
        end
    end

    local function begin(now)
        from = o.begin and o.begin() or nil
        if from and form then
            from.up, from.landUp = higher(from), higher(from, true)
        end
        said, born, state = false, now, "come"
        lay()
        body:Show()
        -- A short time with a slow card: it hurries, or it would go before it can be read.
        going = form and GO or SHORT_GO
        there = form and REST or BEGIN + SAYS
        speed = math.max(o.speed, (there - BEGIN + going) / (BUSY * (o.total - (now - o.since))))
        going = going / speed
        if not o.moves then
            state = "rest"
        end
        draw(o.moves and BEGIN or 10)
        if not o.moves then
            body:SetAlpha(1)
        end
    end

    local function finish()
        if state == "off" then
            return
        end
        state = "off"
        spin:Stop()
        frame:Hide()
        local done = o.done
        if done then
            done()
        end
    end

    local function step()
        local now = GetTime()
        if state ~= "go" and now - o.since >= o.total then
            finish() -- the interface was hidden meanwhile (Alt-Z), and its time is over
        elseif state == "wait" then
            if o.ready() or now - o.since > PATIENCE then
                begin(now)
            end
        elseif state == "come" then
            local u = BEGIN + (now - born) * speed
            draw(u)
            if u >= there and showArt() then
                state = "rest"
            end
        end
        if (state == "come" or state == "rest") and now - o.since >= o.total - (o.moves and going or 0) then
            card.Leave()
        elseif state == "go" then
            local t = (now - left) / going
            if t >= 1 then
                finish()
            else
                away(t)
            end
        end
    end
    frame:SetScript("OnUpdate", guard(step))

    -- -----------------------------------------------------------------------------------------
    -- What others call
    -- -----------------------------------------------------------------------------------------

    function card.Play(new)
        card.Hide()
        o, form = new, FORMS[new.form]
        state = "wait"
        frame:SetAlpha(0)
        body:Hide()
        frame:Show()
        if not o.ready then
            begin(GetTime())
        end
    end

    --- It goes: as its style does, or quick, or at once when nothing may move.
    function card.Leave(fast)
        if state == "off" or state == "go" and not (fast and not quick) then
            return
        elseif state == "wait" or not o.moves or not frame:IsVisible() then
            finish()
            return
        end
        local now = GetTime()
        local part = state == "go" and clamp((now - left) / going) or 0 -- on its way already: from where it is
        if fast then
            going = math.min(going, QUICK)
        end
        state, left, quick = "go", now - part * going, fast == true
    end

    function card.Hide()
        finish()
    end

    --- "wait", "come", "rest" or "go", or nil.
    function card.Showing()
        return state ~= "off" and state or nil
    end

    return card
end
