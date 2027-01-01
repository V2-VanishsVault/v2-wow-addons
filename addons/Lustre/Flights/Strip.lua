-- The strip of pictures in the flight window (docs/plan/flights.md, "The strip of pictures"). The picture of each
-- point lies on a long band, and only the band moves. Three textures take turns: when a picture has left on the left,
-- its texture gets the next one.
--
--   local strip = ns.FlightStrip.New(parent)   fills parent, which cuts it at its edge
--   strip.Lay(size)                size = { w, h, pw, step }: the window, a picture's width, from middle to middle
--   strip.Set(route, clouds)       the pictures of a route. They begin to load, also while nothing shows
--   strip.At(spot)                 1 = the first picture is in the middle (Route.Along). This runs each frame
--   strip.Still(number, fade)      one picture alone, for a flight nobody knows the time of
--   strip.Light(r, g, b, calm)     the light of the hour, and how bright the calm leaves it, 0 to 1
--   strip.Tick(now)                shows pictures that have loaded since, also of a pack that came late. A few times a
--                                  second
--   strip.Fade(alpha)              the pictures with their mist, not the clouds
--   strip.Dark()                   the dark of what is in the middle: red, green, blue
--   strip.Drift(on)                whether the clouds drift
--   strip.Turned(number)           whether that point's landscape is mirrored
--   ns.FlightStrip.Hour()          the light of the hour now: red, green, blue
--
-- Each picture lies over the one before it, and a mask torn like a cloud makes its left edge soft. The lower one stays
-- whole, so the world never shines through. No texture here has a gradient, so each may fade by itself (ADR-0167).
-- Pictures and masks are freed from whole pixels: a slow strip would jerk. That a mask moves with its picture without
-- a seam is for the game to show.
local _, ns = ...
if not ns.me then
    return
end

local Places = ns.FlightPlaces
local Strip = {}
ns.FlightStrip = Strip

local TURNS = 3
local RIM = 2 -- a mask is so much larger than its picture on every side
local LOADED = 0.3 -- seconds a picture takes to come over its landscape
local MIST, PALE = 0.55, { 226 / 255, 226 / 255, 222 / 255 }
local MIST_WIDE = 1.6 -- times the overlap
local CLOUD, CLOUD_HIGH = 0.3, 0.2 -- how strong, and its height as a part of its width
-- Width as a part of the Standard window's, height from the top, and speed. A flight has the first two, three or all.
local CLOUDS = { { 300, 0.34, 5 }, { 220, 0.5, 8 }, { 260, 0.42, 11 }, { 190, 0.24, 6.5 } }

-- The light of the hour. Day and Night has the hours; its own light is darker, because it falls on a landscape alone.
local LIGHTS = {
    day = { 1, 1, 1 },
    dawn = { 0.98, 0.77, 0.75 },
    dusk = { 0.96, 0.65, 0.52 },
    night = { 0.45, 0.52, 0.74 },
}

local function mix(a, b, t)
    return a + (b - a) * t
end

--- The light at a moment of the day, 0 midnight to 1 (Time.Phase).
function Strip.LightAt(phase)
    local hours = ns.DayScene.HOURS
    local from, to = hours[1], hours[2]
    for i = 2, #hours do
        from, to = hours[i - 1], hours[i]
        if phase <= to[1] then
            break
        end
    end
    local t = math.max(0, math.min(1, (phase - from[1]) / (to[1] - from[1])))
    local a, b = LIGHTS[from[2]], LIGHTS[to[2]]
    return mix(a[1], b[1], t), mix(a[2], b[2], t), mix(a[3], b[3], t)
end

function Strip.Hour()
    return Strip.LightAt((ns.DayTime.Sky()))
end

local function free(texture)
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    return texture
end

function Strip.New(parent)
    local strip = {}
    local view = CreateFrame("Frame", nil, parent)
    view:SetAllPoints(parent)
    view:SetClipsChildren(true)
    view:EnableMouse(false)
    strip.view = view
    local band = CreateFrame("Frame", nil, view)
    band:SetSize(1, 1)
    band:SetPoint("CENTER", view, "CENTER", 0, 0)
    band:EnableMouse(false)
    strip.band = band

    local size, route, mirrored
    local first = 0 -- the number of the first picture that is laid
    local reach, mistReach, mistWide = 1, 0.5, 0
    local firstMist = 0
    local spot = 1
    local still = false
    local light = { 1, 1, 1, 1 }

    local slots, banks, clouds = {}, {}, {}
    strip.slots, strip.banks, strip.clouds = slots, banks, clouds
    for i = 1, TURNS do
        slots[i] = {
            land = free(band:CreateTexture(nil, "BACKGROUND")),
            art = free(band:CreateTexture(nil, "BACKGROUND")),
            mask = free(band:CreateMaskTexture()),
        }
        -- Outside its file the mask goes on as at its edge: clear on the left, and open everywhere else.
        slots[i].mask:SetTexture(ns.Texture("flight/seam", "png"), "CLAMP", "CLAMP")
    end
    for i = 1, 2 do
        banks[i] = free(band:CreateTexture(nil, "ARTWORK", nil, i))
        banks[i]:SetTexture(ns.Texture("flight/mist", "png"))
        banks[i]:SetAlpha(MIST)
        banks[i]:Hide()
    end
    -- Clouds lie over the band and do not move with it.
    local sky = CreateFrame("Frame", nil, view)
    sky:SetAllPoints(view)
    sky:SetFrameLevel(band:GetFrameLevel() + 1)
    sky:EnableMouse(false)
    for i = 1, #CLOUDS do
        local cloud = free(sky:CreateTexture(nil, "ARTWORK", nil, i))
        cloud:SetTexture(ns.Texture("flight/cloud", "png"))
        cloud:SetAlpha(CLOUD)
        cloud:Hide()
        local group = cloud:CreateAnimationGroup()
        group:SetLooping("REPEAT")
        local move = group:CreateAnimation("Translation")
        move:SetSmoothing("NONE")
        clouds[i] = { texture = cloud, group = group, move = move, on = false }
    end

    local function tint(slot)
        local place = slot.number and route.points[slot.number].place
        if not place then
            return
        end
        local r, g, b, calm = light[1], light[2], light[3], light[4]
        if place.night then
            r, g, b = 1, 1, 1
        end
        -- The darker of the two, not both: a calm night does not get darker still.
        r, g, b = math.min(r, calm), math.min(g, calm), math.min(b, calm)
        slot.land:SetVertexColor(r, g, b)
        slot.art:SetVertexColor(r, g, b, slot.art:GetAlpha())
    end

    local function paintAir()
        local r, g, b = math.min(light[1], light[4]), math.min(light[2], light[4]), math.min(light[3], light[4])
        for _, bank in ipairs(banks) do
            bank:SetVertexColor(r * PALE[1], g * PALE[2], b * PALE[3], MIST)
        end
        for _, cloud in ipairs(clouds) do
            cloud.texture:SetVertexColor(r, g, b, CLOUD)
        end
    end

    -- How much of the picture is there over its landscape. Wholly there, the landscape goes: two soft edges over each
    -- other would be a harder one.
    local function come(slot, alpha)
        slot.shown = alpha
        slot.art:SetAlpha(alpha)
        slot.art:SetShown(slot.file ~= nil)
        slot.land:SetShown(alpha < 1)
        tint(slot) -- a color has a strength of its own, and it has to be the same one
    end

    -- Only the first picture of a route has no soft edge: nothing lies under it.
    local function soften(slot, on)
        if slot.soft ~= on then
            slot.soft = on
            for _, texture in ipairs({ slot.land, slot.art }) do
                if on then
                    texture:AddMaskTexture(slot.mask)
                else
                    texture:RemoveMaskTexture(slot.mask)
                end
            end
        end
    end

    local function hide(slot)
        slot.number, slot.file = nil, nil
        slot.land:Hide()
        slot.art:Hide()
    end

    -- The picture of a place. There is one as soon as its pack is loaded, which can be in the middle of a flight.
    local function dress(slot)
        local place = route.points[slot.number].place
        local file = Places.Art(place)
        if slot.file ~= file then
            slot.file = file
            slot.art:SetTexture(file)
            slot.art:SetTexCoord(0, 1, Places.Rows(place, size.h / size.pw))
            slot.art:SetShown(file ~= nil)
        end
    end

    local function fill(slot, number)
        local place = route.points[number].place
        local half = size.h / size.pw
        local x = (number - 1) * size.step
        slot.number, slot.file = number, nil
        for _, texture in ipairs({ slot.land, slot.art }) do
            texture:SetSize(size.pw, size.h)
            texture:ClearAllPoints()
            texture:SetPoint("CENTER", band, "CENTER", x, 0)
        end
        slot.mask:SetSize(size.pw + 2 * RIM, size.h + 2 * RIM)
        slot.mask:ClearAllPoints()
        slot.mask:SetPoint("CENTER", band, "CENTER", x, 0)
        slot.land:SetTexture(ns.Texture(Places.Land(place), "blp"))
        slot.land:SetTexCoord(mirrored[number] and 1 or 0, mirrored[number] and 0 or 1, Places.Rows(place, half, true))
        dress(slot)
        slot.since = nil
        come(slot, 0)
        soften(slot, number > 1 and not still)
    end

    -- Gives each of the three textures its picture. Those further on lie on top.
    local function deal(from, count)
        first = from
        for i = 0, TURNS - 1 do
            local number = from + i
            local slot = slots[(number - 1) % TURNS + 1]
            if i < count and number >= 1 and number <= #route.points then
                if slot.number ~= number then
                    fill(slot, number)
                end
                slot.land:SetDrawLayer("BACKGROUND", 2 * i)
                slot.art:SetDrawLayer("BACKGROUND", 2 * i + 1)
            else
                hide(slot)
            end
        end
        strip.Tick()
    end

    local function layMist(from)
        firstMist = from
        for i = 0, 1 do
            local join = from + i
            local bank = banks[join % 2 + 1]
            local on = join >= 1 and join < #route.points and not still
            bank:SetShown(on)
            if on then
                bank:SetSize(mistWide, size.h)
                bank:ClearAllPoints()
                bank:SetPoint("CENTER", band, "CENTER", (join - 0.5) * size.step, 0)
                bank:SetTexCoord(join % 2, 1 - join % 2, 0, 1)
            end
        end
    end

    local function layClouds(count)
        local part = size.w / 340
        for i, cloud in ipairs(clouds) do
            local spec = CLOUDS[i]
            cloud.on = i <= count
            cloud.group:Stop()
            cloud.texture:SetShown(cloud.on)
            if cloud.on then
                local wide = spec[1] * part
                local high = size.h * (spec[2] + 0.12 * (math.random() - 0.5))
                cloud.way, cloud.time = size.w + wide, (size.w + wide) / spec[3]
                cloud.texture:SetSize(wide, wide * CLOUD_HIGH)
                cloud.move:SetOffset(-cloud.way, 0)
                cloud.move:SetDuration(cloud.time)
                cloud.from, cloud.high = math.random(), high
            end
        end
    end

    function strip.Drift(on)
        for _, cloud in ipairs(clouds) do
            if cloud.on then
                cloud.group:Stop()
                -- At rest it stands where the drift would have begun.
                local x = size.w - (on and 0 or cloud.from * cloud.way)
                cloud.texture:ClearAllPoints()
                cloud.texture:SetPoint("TOPLEFT", sky, "TOPLEFT", x, -cloud.high)
                if on then
                    cloud.group:Play(false, cloud.from * cloud.time)
                end
            end
        end
    end

    function strip.Lay(new)
        size = new
        local overlap = size.pw - size.step
        mistWide = MIST_WIDE * overlap
        reach = (size.w + size.pw) / 2 / size.step
        mistReach = (size.w + mistWide) / 2 / size.step
    end

    function strip.Set(new, clouded)
        route, still, spot = new, false, 1
        mirrored = {}
        for i, point in ipairs(route.points) do
            local before = route.points[i - 1]
            -- Two equal landscapes side by side would look like a mistake.
            mirrored[i] = before ~= nil and before.place.land == point.place.land and not mirrored[i - 1]
        end
        for _, slot in ipairs(slots) do
            hide(slot)
        end
        layClouds(clouded and math.random(2, #CLOUDS) or 0)
        deal(1, TURNS)
        layMist(1)
        paintAir()
        band:SetAlpha(1)
        strip.At(1)
    end

    function strip.At(at)
        spot = at
        band:SetPoint("CENTER", view, "CENTER", (1 - at) * size.step, 0)
        if still then
            still = false
            for _, slot in ipairs(slots) do
                hide(slot)
            end
            first, firstMist = -1, -1
        end
        local from = math.max(1, math.min(#route.points - TURNS + 1, math.ceil(at - reach)))
        if from ~= first then
            deal(from, TURNS)
        end
        from = math.ceil(at - mistReach - 0.5)
        if from ~= firstMist then
            layMist(from)
        end
    end

    function strip.Still(number)
        if still and spot == number then
            return
        end
        still, spot = true, number
        for _, slot in ipairs(slots) do
            hide(slot)
        end
        deal(number, 1)
        layMist(1)
        band:SetPoint("CENTER", view, "CENTER", (1 - number) * size.step, 0)
    end

    function strip.Light(r, g, b, calm)
        if r == light[1] and g == light[2] and b == light[3] and calm == light[4] then
            return
        end
        light[1], light[2], light[3], light[4] = r, g, b, calm
        for _, slot in ipairs(slots) do
            tint(slot)
        end
        paintAir()
    end

    function strip.Tick(now)
        for _, slot in ipairs(slots) do
            if slot.number and not slot.file then
                dress(slot)
            end
            if slot.number and slot.file and slot.shown < 1 and slot.art:IsObjectLoaded() then
                if not now or not view:IsVisible() then
                    come(slot, 1) -- nobody has seen the landscape yet
                else
                    slot.since = slot.since or now
                    come(slot, math.min(1, (now - slot.since) / LOADED))
                end
            end
        end
    end

    --- True while a picture is coming, so that Tick is wanted each frame.
    function strip.Coming()
        for _, slot in ipairs(slots) do
            if slot.since and slot.shown < 1 then
                return true
            end
        end
        return false
    end

    function strip.Turned(number)
        return mirrored[number] == true
    end

    function strip.Fade(alpha)
        band:SetAlpha(alpha)
    end

    function strip.Dark()
        local at = math.max(1, math.min(#route.points, math.floor(spot)))
        local a = Places.Dark(route.points[at].place)
        local b = Places.Dark(route.points[math.min(#route.points, at + 1)].place)
        local t = math.max(0, math.min(1, spot - at))
        return mix(a[1], b[1], t), mix(a[2], b[2], t), mix(a[3], b[3], t)
    end

    return strip
end
