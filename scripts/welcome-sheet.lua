-- For scripts/welcome-sheet.ts: runs the real window of the welcome (Welcome/Window.lua) with Lustre on the stubs of
-- the specs, and prints what each part would be on the screen, one line each, from behind to the front.
--   luajit scripts/welcome-sheet.lua <widths> <page>
-- page = start:<AddOn>, several, tour:<AddOn>:<stop> (the card alone), overlaps, guide, or overview:<AddOn>, the page
-- in DaylightUI's options.
-- widths = a Lua file with the width of each character at the size 1, by its byte
-- box, width, height
-- part, kind, left, top, right, foot, red, green, blue, strength, file or -, cut right, top clip, foot clip
-- text, left|right, x, top, size, red, green, blue, top clip, foot clip, words
_G.Harness = dofile("tests/lib/harness.lua")
local Daylight = dofile("tests/stubs/daylightui.lua")
local Checks = dofile("tests/lib/welcome_checks.lua")
local WIDTHS, page, whose, stop = dofile(arg[1]), string.match(arg[2], "^(%a+):?([^:]*):?(%d*)$")

local SIZES = { small = 12, body = 13, head = 15, title = 18 }
local LINE = 1.25

local session = _G.Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
local env = session.env
local events = Checks.events(session)
local dui = Daylight.install(session, { saved = { Lustre = { scenes = { strength = 0.8 } } } })
local API = dui.API

-- The width and the height of words as the font has them. The stubs know none.
local function wide(words, size)
    local sum = 0
    for ch in string.gmatch(words, ".") do
        sum = sum + (WIDTHS[string.byte(ch)] or 0.5) * size
    end
    return sum
end
local function linesOf(text)
    local size, room = text.size or 13, text._wraps and text._width or 0
    local words, lines, line = text:GetText() or "", {}, nil
    if room <= 0 then
        return { words }
    end
    for word in string.gmatch(words, "%S+") do
        local longer = line and line .. " " .. word or word
        if line and wide(longer, size) > room then
            lines[#lines + 1] = line
            line = word
        else
            line = longer
        end
    end
    lines[#lines + 1] = line
    return lines
end
local function measured(text, size)
    text.size = size
    text.GetStringWidth = function()
        return wide(text:GetText() or "", size)
    end
    text.GetUnboundedStringWidth = text.GetStringWidth
    text.GetStringHeight = function()
        return #linesOf(text) * size * LINE
    end
    local SetWordWrap = text.SetWordWrap
    text.SetWordWrap = function(self, on)
        self._wraps = on
        return SetWordWrap(self, on)
    end
    return text
end

local objects = {}

-- What DaylightUI draws itself: only its kind is noted here.
for _, name in ipairs({ "Button", "Chip", "Switch", "Close", "Rule" }) do
    local make = API[name]
    API[name] = function(...)
        local object = make(...)
        object.look = name
        if object.text then
            measured(object.text, 12)
        end
        if name == "Rule" then
            object:SetHeight(1)
        else
            objects[#objects + 1] = object
        end
        return object
    end
end
local Text = API.Text
API.Text = function(parent, size, justify)
    return measured(Text(parent, size, justify), SIZES[size] or 13)
end

local create = env.CreateFrame
local function watch(object)
    objects[#objects + 1] = object
    if object._isFrame then
        for _, make in ipairs({ "CreateTexture", "CreateFontString" }) do
            local before = object[make]
            object[make] = function(...)
                return watch(before(...))
            end
        end
    end
    return object
end

dui.fake.addScope("QoL", { fishScene = true, levelUp = true, zoneTitle = true })
for scope, db in pairs({
    DaylightFishing = { hideWater = true },
    DaylightAurora = { presenceLevelUp = true, presenceZoneChange = true, tooltipEnabled = true },
}) do
    dui.fake.addScope(scope, db)
    session.world.loaded[scope], session.world.installed[scope] = true, {}
end
session.world.saved.LustreWelcomeDB = (page == "overlaps" or page == "guide") and Checks.seen() or nil
local ns = session:load("Lustre")
-- The words of another AddOn, in Lustre's offer.
local function borrow(folder, file)
    local theirs = {}
    setfenv(assert(loadfile("addons/" .. folder .. "/" .. file)), env)(folder, theirs)
    return theirs
end
local about = ns.Overview
if whose ~= "" and whose ~= "Lustre" then
    about = borrow(whose, "Overview.lua").Overview
    local offer = env.LibStub("V2Welcome-1.0").offers.Lustre
    env.LibStub("V2Welcome-1.0").offers[whose] = page == "overview" and offer or nil
    offer.title, offer.words, offer.Why = about.title, borrow(whose, "Welcome/Words.lua").WelcomeWords, nil
    offer.mascot = { file = about.mascot, right = about.right, width = about.width, height = about.height }
    offer.icon = "Interface\\AddOns\\" .. whose .. "\\Media\\icon.png"
    offer.command = ({ ["!LightningBug"] = "/lbug", GuideTandem = "/dui tandem", Sundry = "/dui sundry" })[whose]
    offer.Open = function()
        return API.OpenOptions("Lustre.main")
    end
end
dui.fake.login()
if page == "overlaps" then
    for _, row in ipairs(ns.Overlaps.ROWS) do
        row.Due = function()
            return true
        end
    end
end
events.loaded("Lustre")
local lib = env.LibStub("V2Welcome-1.0")
if page == "several" then
    for i, folder in ipairs({ "Sundry", "!LightningBug" }) do
        local one, saved = {}, nil
        for key, value in pairs(lib.offers.Lustre) do
            one[key] = value
        end
        local theirs = borrow(folder, "Overview.lua").Overview
        one.id, one.title, one.order, one.db = folder, theirs.title, 10 + i, nil
        one.words = borrow(folder, "Welcome/Words.lua").WelcomeWords
        one.icon = "Interface\\AddOns\\" .. folder .. "\\Media\\icon.png"
        one.Why, one.Overlaps = nil, nil
        one.Saved = function()
            return saved
        end
        one.Save = function(db)
            saved = db
        end
        session.world.loaded[folder] = true
        lib.Add(one)
        events.loaded(folder)
    end
end
if page == "guide" then -- the words, name and icon of Guide Tandem in Lustre's offer
    lib.offers.Lustre.Overlaps = nil
    lib.offers.Lustre.title = "Guide Tandem"
    lib.offers.Lustre.icon = "Interface\\AddOns\\GuideTandem\\Media\\icon.png"
    lib.offers.Lustre.Question = function()
        return {
            id = "guide",
            title = "Which guide do you use?",
            text = "More than one guide AddOn is on. Guide Tandem works with one of them and leaves the others alone. "
                .. "You can change this later in DaylightUI's options, under Guide Tandem.",
            answers = { { label = "Zygor Guides" }, { label = "RestedXP" } },
        }
    end
end
env.CreateFrame = function(...)
    return watch(create(...))
end
local frame, scroll, inner
if page == "overview" then
    local item = about.Page(API).groups[1].items[1]
    frame = env.CreateFrame("Frame", nil, env.UIParent)
    frame:SetSize(720, 30)
    frame:SetPoint("CENTER")
    local row = env.CreateFrame("Frame", nil, frame)
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    row:SetSize(720, 30)
    item.build(row)
    item.update(row)
    frame:SetHeight(item.height(row))
    row:SetHeight(item.height(row))
else
    events.enter()
    assert(lib.frame and lib.frame:IsVisible(), "the window did not open")
    frame, scroll, inner = lib.frame, lib.parts.scroll, lib.parts.inner
    if page == "tour" then
        local view = Checks.view(session, lib)
        view.press("Show me around")
        for _ = 2, tonumber(stop) do
            view.press("Next")
        end
        frame, scroll, inner = lib.parts.card, nil, nil
    end
end
assert(#session:errors() == 0, session:errors()[1])

-- Left, top, right, foot from the window's upper left corner, y down.
local function rect(region)
    if region == frame then
        return 0, 0, region:GetWidth(), region:GetHeight()
    elseif inner and region == inner then
        local l, t, r, f = rect(scroll)
        return l, t, r, f
    end
    local x0, y0, x1, y1, cx, cy
    for _, p in ipairs(region._points or {}) do
        local point, on, to, x, y = unpack(p, 1, 5)
        if point == "ALL" then
            return rect(on or region:GetParent())
        end
        local l, t, r, f = rect(on or region:GetParent())
        to = to or point
        local ax = to:find("LEFT") and l or to:find("RIGHT") and r or (l + r) / 2
        local ay = to:find("TOP") and t or to:find("BOTTOM") and f or (t + f) / 2
        ax, ay = ax + (x or 0), ay - (y or 0)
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
    local w, h = region._width or 0, region._height or 0
    if region.size then
        w = (region._wraps and w > 0) and w or region:GetStringWidth()
        h = region:GetStringHeight()
    end
    x0 = x0 or x1 and x1 - w or (cx or 0) - w / 2
    y0 = y0 or y1 and y1 - h or (cy or 0) - h / 2
    return x0, y0, x1 or x0 + w, y1 or y0 + h
end

local function say(...)
    io.write(table.concat({ ... }, "\t"), "\n")
end
local function clip(object)
    local up = object
    while up and up ~= frame do
        if inner and up == inner then
            local _, top, _, foot = rect(scroll)
            return top, foot
        end
        up = up:GetParent()
    end
    return 0, frame:GetHeight()
end
local function part(object, kind, c, file, cut)
    local x0, y0, x1, y1 = rect(object)
    local top, foot = clip(object)
    say("part", kind, x0, y0, x1, y1, c[1], c[2], c[3], c[4] or 1, file or "-", cut or 1, top, foot)
end

say("box", frame:GetWidth(), frame:GetHeight())
local texts = {}
for _, object in ipairs(objects) do
    local kind = object:GetObjectType()
    local up = object
    while up and up ~= frame do
        up = up:GetParent()
    end
    if up and object:IsVisible() and object ~= frame then
        if object.look == "Rule" then
            part(object, "rule", { 1, 1, 1, 0.12 })
        elseif object.look then
            local on = object.main and "Main" or object.on and "On" or ""
            part(object, string.lower(object.look) .. on, { 1, 1, 1 })
            if object.text then
                texts[#texts + 1] = { object.text, { 1, 1, 1 }, object }
            end
        elseif kind == "Texture" then
            local file = object:GetTexture()
            if file then
                part(object, "picture", { 1, 1, 1 }, file, (object._texCoord or { 0, 1 })[2])
            elseif object._color then
                part(object, "fill", object._color)
            end
        elseif kind == "FontString" and object.size and not object:GetParent().look then
            texts[#texts + 1] = { object, object._textColor or { 1, 1, 1 } }
        end
    end
end
for _, one in ipairs(texts) do
    local text, c, button = unpack(one, 1, 3)
    local x0, y0, x1, y1 = rect(button or text)
    local top, foot = clip(text)
    local right = text._points and text._points[1] and string.find(text._points[1][1], "RIGHT") ~= nil
    for i, words in ipairs((text:GetText() or "") ~= "" and linesOf(text) or {}) do
        local x, y = right and x1 or x0, y0 + (i - 1) * text.size * LINE
        if button then
            x, y = (x0 + x1 - text:GetStringWidth()) / 2, (y0 + y1 - text.size * LINE) / 2
        end
        say("text", right and not button and "right" or "left", x, y, text.size, c[1], c[2], c[3], top, foot, words)
    end
end
