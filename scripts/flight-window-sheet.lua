-- For scripts/flight-window-sheet.ts: runs the real Lua of the flight window (Flights/Window.lua) on the stubs of the
-- specs, and prints what each texture and text would be on the screen, one line each, from behind to the front.
--   luajit scripts/flight-window-sheet.lua <look> <seconds of 416, or "unknown"> <hour 0 to 1> [flyer] [name]
-- [words for the time]
--   luajit scripts/flight-window-sheet.lua <look>@<place>,<place>,... <part of the way, 0 to 1> <hour>
-- The same for a route of our own, by the ids of Places.lua, each leg as long as the other.
--   luajit scripts/flight-window-sheet.lua card <seconds after touchdown> <hour> <form> <place> [window's look]
-- The last one is the postcard (Flights/Card.lua) as it opens from the window.
-- With NO_PACK=1 in the environment, Lustre Postcards is not installed.
-- box, width, height
-- clip, left, top, right, foot: what the clipped ones are cut to
-- art, file, left, top, right, foot, cut (left, right, top, foot), red, green, blue, strength, clipped 0|1, sliced 0|1,
--   and its mask: file, left, top, right, foot; or -
-- text, words, left|right|middle, x, top, size, red, green, blue, strength, outline 0|1
_G.Harness = dofile("tests/lib/harness.lua")
local Daylight = dofile("tests/stubs/daylightui.lua")
local Postcards = dofile("tests/stubs/postcards.lua")
local look, moment, phase, flyer = arg[1], arg[2], tonumber(arg[3]), arg[4]
local own
look, own = string.match(look, "^(%a+)@?(.*)$")

local session =
    _G.Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/Arc", "/DayArc/Page" } })
local env = session.env
session.world.now = 1000
local objects = {}
env.C_Map = {
    GetBestMapForUnit = function()
        return 1447
    end,
    GetMapInfo = function() end,
}
Daylight.install(session, { saved = { Lustre = {} } })
if not os.getenv("NO_PACK") then
    Postcards.install(session)
end
local ns = session:load("Lustre")
ns.FlightPlaces.Ask()
ns.DayTime.Sky = function()
    return phase
end
env.GetZoneText = function()
    return "Azshara"
end

-- Everything that is made from here on, in order.
local function watch(object)
    objects[#objects + 1] = object
    for _, make in ipairs({ "CreateTexture", "CreateFontString" }) do
        if object._isFrame then
            local before = object[make]
            object[make] = function(...)
                return watch(before(...))
            end
        end
    end
    return object
end
local create = env.CreateFrame
env.CreateFrame = function(...)
    return watch(create(...))
end

-- What a font would measure, near enough.
local function measure(texts)
    for _, text in ipairs(texts) do
        text.GetUnboundedStringWidth = function(self)
            return #(self:GetText() or "") * select(2, self:GetFont()) * 0.5
        end
    end
end

local w -- the window or the card
local clip
if look == "card" then
    local BOX = { standard = { 340, 124, 490 }, large = { 420, 160, 600 }, small = { 300, 64, 430 } }
    local form, box = flyer, BOX[arg[6] or "standard"]
    w = ns.FlightCard.New(env.UIParent, function(fn)
        return fn
    end)
    measure({ w.label, w.name, w.below })
    local place = ns.FlightPlaces.Find(arg[5]) or ns.FlightPlaces.Of(arg[5])
    local from = {
        x = 0,
        y = ns.FlightCard.TOP[form] - 134 + box[2] / 2,
        w = box[1],
        h = box[2],
        pw = box[3],
        alpha = 1,
    }
    w.Play({
        form = form,
        place = place,
        name = arg[5]:sub(1, 1):upper() .. arg[5]:sub(2),
        flyer = "gryphon",
        color = { 242 / 255, 190 / 255, 98 / 255 },
        opacity = 1,
        speed = 1,
        moves = true,
        light = true,
        font = "font",
        since = session.world.now,
        total = 99,
        box = { w = box[1], h = box[2], pw = box[3] },
        words = function()
            return "Dustwallow Marsh  ·  Alliance Territory"
        end,
        begin = form ~= "short" and function()
            return from
        end or nil,
    })
    local start = session.world.now
    while session.world.now < start + tonumber(moment) - 0.1 - 1e-6 do
        session.world.now = math.min(start + tonumber(moment) - 0.1, session.world.now + 0.02)
        w.frame:GetScript("OnUpdate")(w.frame, 0.02)
    end
    clip = w.view
else
    local known = moment ~= "unknown"
    local part = (tonumber(moment) or 100) / 416
    local route = ns.FlightRoute.Sample("long")
    if own ~= "" then
        part = tonumber(moment)
        route.points, route.shares = {}, {}
        for id in string.gmatch(own, "[^,]+") do
            local place = assert(ns.FlightPlaces.Find(id), id)
            route.points[#route.points + 1] = { id = place.nodes[1], place = place, name = id }
        end
        for i = 1, #route.points do
            route.shares[i] = (i - 1) / math.max(1, #route.points - 1)
        end
        route.goal = #route.points
    end
    math.randomseed(4)
    w = ns.FlightWindow.New(env.UIParent, function(fn)
        return fn
    end)
    measure({ w.label, w.name, w.time, w.small })
    w.Style({
        look = look,
        flyer = flyer or "gryphon",
        over = true,
        light = true,
        clouds = true,
        color = { 242 / 255, 190 / 255, 98 / 255 },
        opacity = 1,
        font = "font",
        moves = false,
    })
    w.Set(route, {
        show = { label = true, time = true, from = true, line = true, stops = true },
        Progress = function()
            if known then
                return part, 416
            end
        end,
        Words = function()
            local left = math.ceil((known and 1 - part or part) * 416)
            local amber = left <= 10
            return "FLYING TO",
                arg[5] or own ~= "" and route.points[#route.points].name or "Theramore",
                arg[6] or string.format("%d:%02d", math.floor(left / 60), left % 60),
                1,
                amber and 0.72 or 0.96,
                amber and 0.24 or 0.87
        end,
        Map = env.C_Map.GetBestMapForUnit,
    })
    w.Open()
    for _ = 1, 40 do
        session.world.now = session.world.now + 0.05
        w.frame:GetScript("OnUpdate")(w.frame, 0.05)
    end
    clip = w.frame
end

-- How much larger a region is drawn than what it hangs on says.
local function scaled(region)
    return region:GetEffectiveScale() / w.frame:GetEffectiveScale()
end
-- Left, top, right, foot from the window's upper left corner, y down.
local function rect(region)
    if region == w.frame then
        return 0, 0, region:GetWidth(), region:GetHeight()
    end
    local x0, y0, x1, y1, cx, cy
    for _, p in ipairs(region._points or {}) do
        local point, on, at, x, y = unpack(p, 1, 5)
        if point == "ALL" then
            return rect(on or region:GetParent())
        end
        local l, t, r, f = rect(on or region:GetParent())
        at = at or point
        local ax = at:find("LEFT") and l or at:find("RIGHT") and r or (l + r) / 2
        local ay = at:find("TOP") and t or at:find("BOTTOM") and f or (t + f) / 2
        ax, ay = ax + (x or 0) * scaled(region), ay - (y or 0) * scaled(region)
        if point:find("LEFT") then
            x0 = ax
        elseif point:find("RIGHT") then
            x1 = ax
        else
            cx = ax
        end
        if point:find("TOP") then
            y0 = ay
        elseif point:find("BOTTOM") then
            y1 = ay
        else
            cy = ay
        end
    end
    local wide, high = (region._width or 0) * scaled(region), (region._height or 0) * scaled(region)
    x0 = x0 or x1 and x1 - wide or (cx or 0) - wide / 2
    y0 = y0 or y1 and y1 - high or (cy or 0) - high / 2
    return x0, y0, x1 or x0 + wide, y1 or y0 + high
end

local LAYERS = { BACKGROUND = 1, BORDER = 2, ARTWORK = 3, OVERLAY = 4, HIGHLIGHT = 5 }
local list = {}
for i, object in ipairs(objects) do
    local kind = object:GetObjectType()
    if (kind == "Texture" or kind == "FontString") and object:IsVisible() then
        local alpha, clipped, up = kind == "Texture" and 1 or object:GetAlpha(), 0, object:GetParent()
        local level = up:GetFrameLevel()
        while up and up ~= env.UIParent do
            alpha = alpha * up:GetAlpha()
            clipped = up._clipsChildren and 1 or clipped
            up = up:GetParent()
        end
        local order = level * 1e6 + LAYERS[object._layer or "ARTWORK"] * 1e5 + ((object._subLevel or 0) + 8) * 1e3
        list[#list + 1] = { o = object, kind = kind, alpha = alpha, clipped = clipped, order = order, i = i }
    end
end
table.sort(list, function(a, b)
    if a.order ~= b.order then
        return a.order < b.order
    end
    return a.i < b.i
end)

local function say(...)
    io.write(table.concat({ ... }, "\t"), "\n")
end
say("box", w.frame:GetWidth(), w.frame:GetHeight())
say("clip", rect(clip))
for _, one in ipairs(list) do
    local o = one.o
    if one.kind == "Texture" then
        local r, g, b, a = o:GetVertexColor()
        local cut = o._texCoord or { 0, 1, 0, 1 }
        local x0, y0, x1, y1 = rect(o)
        local line = { "art", o:GetTexture(), x0, y0, x1, y1, cut[1], cut[2], cut[3], cut[4] }
        for _, v in ipairs({ r or 1, g or 1, b or 1, one.alpha * math.min(a or 1, o:GetAlpha()) }) do
            line[#line + 1] = v
        end
        line[#line + 1] = one.clipped
        line[#line + 1] = o._slice and 1 or 0
        local mask = o._masks and o._masks[1]
        if mask then
            line[#line + 1] = mask:GetTexture()
            for _, v in ipairs({ rect(mask) }) do
                line[#line + 1] = v
            end
        else
            line[#line + 1] = "-"
        end
        say(unpack(line))
    elseif (o:GetText() or "") ~= "" then
        local _, size = o:GetFont()
        local p = o._points[1]
        local x0, y0, x1 = rect(o)
        local side = p[1] == "TOPLEFT" and "left" or p[1] == "TOPRIGHT" and "right" or "middle"
        local r, g, b = o:GetTextColor()
        local x = side == "left" and x0 or side == "right" and x1 or (x0 + x1) / 2
        local _, _, flags = o:GetFont()
        say("text", o:GetText(), side, x, y0, size, r, g, b, one.alpha, flags == "OUTLINE" and 1 or 0)
    end
end
