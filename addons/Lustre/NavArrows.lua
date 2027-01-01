-- The arrows that show the way (ADR-0113, ADR-0126): DaylightUI's quest arrow, and those of Polestar, RestedXP, Zygor
-- Guides, Guidelime and Azeroth Pilot Reloaded. They keep working out where to point. Ours lies on theirs, turns as
-- theirs does, and theirs is made see-through. So a fade, a scale, a move or a hidden frame of theirs is ours too.
--
-- All lean on internals, listed with file and line in ADR-0113 and ADR-0126. Each is checked before use. When one is
-- not as we know it, that arrow keeps its own look and the page says so.
--
-- In the Ring and the Pill (ArrowLayout.lua) the distance, the time and the name are ours too: what theirs say is read
-- and written again in our place, and theirs are made see-through, as their arrow is. So a line they do not have, or
-- that the player switched off there, is not in ours. Is their text not as we know it, then only the Ring is offered,
-- and their text stays.
local _, ns = ...
if not ns.me then
    return
end

local me, API, Art, Arrows, Layout = ns.me, ns.API, ns.ArrowArt, ns.Arrows, ns.ArrowLayout

--- True when a value is a table with all these functions.
local function has(object, ...)
    if type(object) ~= "table" then
        return false
    end
    for i = 1, select("#", ...) do
        if type(object[(select(i, ...))]) ~= "function" then
            return false
        end
    end
    return true
end

local function isPicture(region)
    return has(region, "GetAlpha", "SetAlpha", "GetRotation", "IsShown")
end

local function isLoaded(name)
    return C_AddOns.IsAddOnLoaded(name) == true
end

local GLIDE = 12 -- how much of the rest of a turn we make up in a second
local LOOK = 2 -- seconds between two looks for a frame of theirs
local READ = 0.1 -- seconds between two looks at their words

local function isText(region)
    return has(region, "GetAlpha", "SetAlpha", "GetText", "IsShown")
end

-- What a line of theirs says now, without colors and pictures in it. nil when it is hidden, empty or may not be read.
-- ours: it is hidden because we hid it.
local function textOf(region, ours)
    local text = region and (ours or region:IsShown()) and region:GetText()
    if issecretvalue(text) or type(text) ~= "string" then
        return nil
    end
    if string.find(text, "|", 1, true) then
        text = string.gsub(text, "|c%x%x%x%x%x%x%x%x", "")
        text = string.gsub(text, "|cn[^:]*:", "")
        text = string.gsub(text, "|[TA].-|[ta]", "")
        text = string.gsub(text, "|n", "\n")
        text = string.gsub(text, "|r", "")
    end
    text = string.match(text, "^%s*(.-)%s*$")
    return text ~= "" and text or nil
end

-- "142yd" as "142 yd": every guide writes its own way, ours is one.
local function spaced(text)
    return text and (string.gsub(text, "^([%d.,]+)(%a+)$", "%1 %2"))
end

local function joined(a, b)
    return a and b and a .. "\n" .. b or a or b
end

-- Registers an arrow of ours that lies on another AddOn's. o = a target as Arrows.lua describes it, without on,
-- repaint and off, and with:
--   parts()       their frame, the region in it to center on, and a list of the regions to make see-through. nil
--                 while they have not made it. An error when it is not as we know it
--   read()        which way theirs points. Anything but a number or a secret: theirs shows, not ours. Runs every
--                 frame, so it makes nothing
--   rest(alpha, region)   the alpha to give a region back; alpha = what it had. Left out: that
--   start(again)  hooks, when it goes on. again() is guarded: it looks for their frame, and hides what they painted
--   stop()        takes the hooks away, when it goes off
--   note()        a line for the page, asked only while it is on
--   tall()        how tall ours is now, when theirs has a size setting of its own. Left out: height
--   steps         true when theirs turns in steps: ours glides from one to the next
--   clear(region) not given but got: register puts it there. Makes a region see-through now, for a hook of the target's
--   words         what the Ring and the Pill write, as a table:
--                   known()     whether their text is as we know it. True while they have not made their frame
--                   regions()   a list of what to make see-through as well
--                   read()      distance, time, name and "up" or "down" for another floor; nil for what is not there
--                   hold(on)    whether ours stands there now, for a text whose alpha theirs sets in every frame.
--                               Left out: none
--                   lift(kind)  how far up ours stands, for a button of theirs below. Left out: not at all
--   late          true when they may make their frame, or another one, at any time: we look again now and then
local function register(o)
    local handle, driver, arrow, look, hidden, host, shown, tall
    local plate, middle, lines -- the Ring or the Pill; the region ours stands on; their texts while ours are there
    local since = 0 -- seconds since the last look at their words
    local words = o.words
    local looking = false -- a look for their frame is on its way
    local had = {} -- region -> the alpha it had before we made it see-through

    local function giveBack()
        if words and words.hold then
            ns.Try(words.hold, false)
        end
        for region, alpha in pairs(had) do
            had[region] = nil
            local ran, now
            if o.rest then
                ran, now = ns.Try(o.rest, alpha, region)
            end
            ns.Try(region.SetAlpha, region, ran and now or alpha)
        end
    end

    -- Makes a region see-through and keeps the alpha it had. They set it again when they paint: asked each time.
    function o.clear(region)
        local alpha = region:GetAlpha()
        if issecretvalue(alpha) or alpha ~= 0 then
            had[region] = alpha
            region:SetAlpha(0)
        end
    end

    -- From the angle shown now a part of the way to theirs, the short way round.
    local function glide(angle, elapsed)
        if shown and elapsed then
            local rest = (angle - shown + math.pi) % (2 * math.pi) - math.pi
            angle = shown + rest * math.min(1, elapsed * GLIDE)
        end
        shown = angle
        return angle
    end

    local function knowsWords()
        return words ~= nil and words.known() == true
    end

    local function write()
        since = 0
        plate.SetWords(words.read())
        if words.lift then
            plate.SetLift(words.lift(look.layout))
        end
    end

    -- Puts the arrow where the layout has it, and makes or takes away what stands around it.
    local function dress()
        local before = lines
        lines = nil
        arrow.SetLook(look)
        if look.layout == "arrow" then
            if plate then
                plate.Release()
                plate = nil
                arrow.frame:ClearAllPoints()
                arrow.frame:SetPoint("CENTER", middle, "CENTER", 0, 0)
                arrow.frame:SetFrameLevel(host:GetFrameLevel() + (o.level or 1))
            end
            arrow.SetHeight(tall or o.height)
        else
            local ours = knowsWords()
            plate = plate or Layout.Attach(host, { level = o.level, spot = middle })
            -- (Without words no Pill: their frame may have been made only after the look was read.)
            plate.Set(ours and look.layout or "ring", look.size, tall or o.height, not ours)
            plate.SetLift(ours and 0 or Layout.Clear(look.size, tall or o.height))
            plate.Hold(arrow)
            arrow.SetHeight(plate.ArrowHeight(look.size))
            if ours then
                lines = words.regions()
                write()
            end
        end
        if before and not lines then
            giveBack() -- their words again; what is ours still is cleared in the next update
        end
    end

    local function update(_, elapsed)
        local angle = o.read()
        if issecretvalue(angle) or type(angle) == "number" then
            for i = 1, #hidden do
                o.clear(hidden[i])
            end
            if lines then
                if words.hold then
                    words.hold(true)
                end
                for i = 1, #lines do
                    o.clear(lines[i])
                end
            end
            if o.tall then
                local now = o.tall()
                if now ~= tall then
                    tall = now
                    dress()
                end
            end
            if o.steps and not issecretvalue(angle) then
                angle = glide(angle, elapsed)
            end
            arrow.SetAngle(angle)
            if plate then
                since = since + (elapsed or 0)
                if lines and since >= READ then
                    write()
                end
                plate.SetNorth(GetPlayerFacing())
                plate.SetShown(true)
            end
        else
            shown = nil
            arrow.SetAngle(nil)
            if plate then
                plate.SetShown(false)
            end
            if next(had) then
                giveBack()
            end
        end
    end

    local again
    local function lookLater()
        if o.late and not looking then
            looking = true
            C_Timer.After(LOOK, function()
                looking = false
                if Arrows.IsLive(o.id) then
                    handle.Guard(again)()
                end
            end)
        end
    end

    function again()
        lookLater()
        if not arrow or o.late then
            local now, spot, regions = o.parts()
            if not now or arrow and now == host then
                return
            end
            if arrow then -- they show another frame now
                giveBack()
                arrow.Release()
                if plate then
                    plate.Release()
                    plate = nil
                end
            end
            host, hidden, shown, tall, middle, lines = now, regions, nil, nil, spot, nil
            arrow = Art.Attach(host, { level = o.level })
            arrow.frame:ClearAllPoints()
            arrow.frame:SetPoint("CENTER", spot, "CENTER", 0, 0)
            dress()
            -- A child of theirs: it runs only while their frame is shown.
            driver = driver or CreateFrame("Frame", nil, host)
            driver:SetParent(host)
            driver:SetScript("OnUpdate", handle.Guard(update))
            driver:Show()
        end
        update()
    end

    handle = Arrows.Register({
        id = o.id,
        label = o.label,
        height = o.height,
        addon = o.addon,
        guide = o.guide,
        untested = o.untested,
        tilts = true,
        pill = knowsWords,
        hint = o.hint,
        available = o.available,
        note = function()
            return Arrows.IsLive(o.id) and o.note and o.note() or nil
        end,
        on = function(now)
            look = now
            if o.start then
                o.start(handle.Guard(again))
            end
            again()
        end,
        repaint = function(now)
            look = now
            if arrow then
                dress()
                update()
            end
        end,
        off = function()
            if driver then
                driver:SetScript("OnUpdate", nil)
                driver:Hide()
            end
            if arrow then
                arrow.Release()
                arrow = nil
            end
            if plate then
                plate.Release()
                plate = nil
            end
            lines = nil
            giveBack()
            if o.stop then
                o.stop()
            end
        end,
    })
end

-- ---------------------------------------------------------------------------------------------
-- DaylightUI's quest arrow
-- ---------------------------------------------------------------------------------------------

do
    local OTHER = "DaylightUI draws its arrow another way now."
    local hooks = {}
    local holding = false -- ours is there, and the name of a gathering node is hidden

    -- The frame is made the first time the player switches DaylightUI's arrow on.
    local function frame()
        return _G.DaylightUIQuestArrow
    end
    local function known(f)
        return has(f, "GetFrameLevel") and isPicture(f.arrow) and has(f.glow, "GetAlpha", "SetAlpha")
    end

    register({
        id = "quest",
        label = "DaylightUI arrow",
        height = 40,
        level = 1,
        addon = "DaylightUI_Quests",
        hint = "This is the arrow to your nearest quest objective. A large size can cover the yards under it.",
        available = function()
            if not API.IsModuleEnabled("Quests") then
                return false, "DaylightUI's quest tracker is off."
            end
            local module, f = ns.Internal("Quests", "Arrow"), frame()
            if has(module, "Refresh", "OnStyleChanged") and (f == nil or known(f)) then
                return true
            end
            return false, OTHER
        end,
        note = function()
            if API.GetSetting("Quests", "nav.arrow") ~= true then
                return "DaylightUI's arrow is off, so there is nothing to see yet. Turn it on in DaylightUI: "
                    .. "Quest Tracker, Navigation, Arrow to the nearest objective."
            end
        end,
        parts = function()
            local f = frame()
            if f == nil then
                return nil
            end
            assert(known(f), OTHER)
            return f, f.arrow, { f.arrow, f.glow }
        end,
        read = function()
            return (frame().arrow:GetRotation())
        end,
        words = {
            known = function()
                local f = frame()
                return f == nil or isText(f.dist) and isText(f.what)
            end,
            regions = function()
                return { frame().dist }
            end,
            -- It knows no time, and a name only for a gathering node.
            read = function()
                local f = frame()
                local alpha = f.what:GetAlpha()
                local there = issecretvalue(alpha) or type(alpha) == "number" and alpha > 0.5
                return spaced(textOf(f.dist)), nil, there and textOf(f.what, true) or nil
            end,
            -- DaylightUI sets the alpha of that name in every frame, maybe after our turn, and wants no hooks on its
            -- texts (its API.md). It never shows or hides this one. So we hide it, and its alpha still says what
            -- DaylightUI wants.
            hold = function(on)
                if on ~= holding then
                    holding = on
                    frame().what:SetShown(not on)
                end
            end,
        },
        -- Both paint the picture again, and the first makes the frame. DaylightUI calls both through this table.
        start = function(again)
            local module = ns.Internal("Quests", "Arrow")
            for _, name in ipairs({ "Refresh", "OnStyleChanged" }) do
                local hook = me.Hook(module, name, again)
                assert(hook, "DaylightUI refused the hook on " .. name)
                hooks[#hooks + 1] = hook
            end
        end,
        stop = function()
            for i = #hooks, 1, -1 do
                me.Unhook(hooks[i])
                hooks[i] = nil
            end
            -- Its own painting once more, for the color and the light behind it.
            local module = ns.Internal("Quests", "Arrow")
            if has(module, "OnStyleChanged") then
                ns.Try(module.OnStyleChanged)
            end
        end,
    })
end

-- ---------------------------------------------------------------------------------------------
-- Polestar's arrow
-- ---------------------------------------------------------------------------------------------

do
    -- The dial holds the arrow and, at other times, the ring of an arrival or the sign of a flight or a boat. So ours
    -- takes its place only while Polestar shows the way ("travel"). By alpha, never by scale or Hide: Polestar tells
    -- the player that another AddOn hides its arrow when the scale is very small.
    local theirs

    local function find()
        local polestar = _G.Polestar
        local nav = type(polestar) == "table" and polestar.Nav
        return type(nav) == "table" and nav.arrow or nil
    end

    register({
        id = "polestar",
        label = "Polestar arrow",
        height = 50,
        level = 4, -- over the dial and the sparks some of its skins add
        addon = "Polestar",
        guide = "Polestar",
        hint = "Yours shows on the way. Polestar's own signs stay, such as the ring when you arrive, flights and "
            .. "boats, and its own arrow while it looks for a path. Yours keeps its colors: it does not change color "
            .. "as you get close, as Polestar's does.",
        available = function()
            if _G.Polestar == nil and not isLoaded("Polestar") then
                return false, "Polestar is not loaded."
            end
            local arrow = find()
            if
                has(arrow, "GetMode", "GetAngle", "IsBusy")
                and has(arrow.frame, "GetFrameLevel")
                and has(arrow.dial, "GetAlpha", "SetAlpha")
            then
                return true
            end
            return false, "Polestar draws its arrow another way now."
        end,
        note = function()
            local get = _G.Polestar.Get
            if type(get) == "function" and get("nav.arrow") == false then
                return "Polestar's arrow is off in its own settings, so there is nothing to see yet."
            end
            -- Polestar gives way while a journey runs there, also when Shortest Path Forever's own arrow is off.
            local nav = _G.Polestar.Nav
            if has(nav, "HandedOff") and nav.HandedOff() == true then
                local handoff = nav.handoff
                if has(handoff, "Yielding") and handoff.Yielding() == true then
                    return "Shortest Path Forever guides a journey, so Polestar hides its arrow, and yours with it. "
                        .. "Type /path clear to end that journey."
                end
                return "Polestar hands its guiding to Shortest Path Forever, so it hides its arrow, and yours with it. "
                    .. "Turn that off in Polestar's settings: Integrations, Hand guiding to Shortest Path Forever."
            end
        end,
        parts = function()
            theirs = find()
            return theirs.frame, theirs.dial, { theirs.dial }
        end,
        read = function()
            if theirs.GetMode() == "travel" and not theirs.IsBusy() then
                return (theirs.GetAngle())
            end
        end,
        words = {
            known = function()
                local arrow = find()
                return type(arrow) == "table"
                    and isText(arrow.distText)
                    and isText(arrow.labelText)
                    and isText(arrow.etaText)
            end,
            regions = function()
                local out = {}
                for _, name in ipairs({ "distText", "labelText", "etaText", "timerText", "floorIcon", "backing" }) do
                    if has(theirs[name], "GetAlpha", "SetAlpha") then
                        out[#out + 1] = theirs[name]
                    end
                end
                return out
            end,
            -- timerText counts a timed quest down: it stands over the name.
            read = function()
                local nav, floor = _G.Polestar.Nav, nil
                if type(nav.FloorHint) == "function" then
                    floor = nav.FloorHint()
                end
                local timer = isText(theirs.timerText) and textOf(theirs.timerText) or nil
                return spaced(textOf(theirs.distText)),
                    textOf(theirs.etaText),
                    joined(timer, textOf(theirs.labelText)),
                    floor
            end,
        },
        -- While its hourglass turns, Polestar itself keeps the dial and its words at 0, and sets them to 1 after that.
        -- The sign for another floor and the plate behind the words it leaves alone.
        rest = function(alpha, region)
            local leaves = region == theirs.floorIcon or region == theirs.backing
            return not leaves and theirs.IsBusy() and 0 or alpha
        end,
    })
end

-- ---------------------------------------------------------------------------------------------
-- RestedXP's arrow
-- ---------------------------------------------------------------------------------------------

do
    -- Checked against an installed copy (4.11.48), not tested in the game.
    -- We never show or hide its picture: Shortest Path Forever and Daylight SPF do, and remember which it was.
    local ASIDE = { "EUI-RestedXP", "FUI-RestedXP" } -- they restyle the same arrow

    local function picture()
        return _G.RXPG_ARROW.texture
    end

    register({
        id = "restedxp",
        label = "RestedXP arrow",
        height = 30,
        level = 1,
        addon = "RXPGuides",
        guide = "RestedXP",
        untested = true,
        hint = "This one has not been tested in the game yet. If it looks wrong, turn it off and tell us.",
        available = function()
            for _, name in ipairs(ASIDE) do
                if isLoaded(name) then
                    return false, name .. " changes this arrow already."
                end
            end
            local frame = _G.RXPG_ARROW
            if frame == nil and not isLoaded("RXPGuides") then
                return false, "RestedXP is not loaded."
            elseif has(frame, "GetFrameLevel", "GetHeight") and isPicture(frame.texture) then
                return true
            end
            return false, "RestedXP draws its arrow another way now."
        end,
        note = function()
            if not picture():IsShown() then
                return "Another addon hides RestedXP's arrow now, so yours is hidden too."
            end
        end,
        parts = function()
            return _G.RXPG_ARROW, picture(), { picture() }
        end,
        -- One text for both: the title, and below it the distance in brackets.
        words = {
            known = function()
                local frame = _G.RXPG_ARROW
                return frame == nil or isText(frame.text)
            end,
            regions = function()
                return { _G.RXPG_ARROW.text }
            end,
            read = function()
                local text = textOf(_G.RXPG_ARROW.text)
                local title, dist = string.match(text or "", "^(.-)%s*%(([^()]*)%)$")
                if dist then
                    return spaced(dist), nil, title
                end
                return nil, nil, text
            end,
        },
        tall = function()
            return _G.RXPG_ARROW:GetHeight() * 30 / 32 -- its Arrow Scale sizes the frame, which is 32 at first
        end,
        read = function()
            local texture = picture()
            if texture:IsShown() then
                return (texture:GetRotation())
            end
        end,
    })
end

-- ---------------------------------------------------------------------------------------------
-- Zygor's arrow
-- ---------------------------------------------------------------------------------------------

do
    -- The frame belongs to a secure template, so in a fight nobody may show, hide or size it. We only change the alpha
    -- of the plain frame in it that holds the picture. Zygor hides that one itself while it shows another sign.
    local OTHER = "Zygor draws its arrow another way now."
    local angles = setmetatable({}, { __mode = "k" }) -- its frame -> the last angle; false until there is one
    local on = false

    local function pointer()
        local zygor = _G.ZygorGuidesViewer
        return type(zygor) == "table" and zygor.Pointer or nil
    end
    local function frame()
        return pointer().ArrowFrame
    end
    local function known(f)
        return has(f, "GetFrameLevel", "ShowTraveling") and has(f.arrow, "GetAlpha", "SetAlpha", "IsShown")
    end

    register({
        id = "zygor",
        label = "Zygor arrow",
        height = 46,
        level = 1,
        addon = "ZygorGuidesViewerForever",
        guide = "Zygor Guides",
        untested = true,
        steps = true, -- Zygor works out the angle up to 30 times a second
        late = true, -- each of its arrow skins has a frame of its own
        hint = "Yours shows on the way. Zygor's own signs stay, such as the ones for waiting, stairs, flights and "
            .. "boats. Yours keeps its colors: it does not change color as you turn or get close, as Zygor's does.",
        available = function()
            local there = pointer()
            if there == nil and not isLoaded("ZygorGuidesViewerForever") then
                return false, "Zygor Guides is not loaded."
            elseif type(there) == "table" and (there.ArrowFrame == nil or known(there.ArrowFrame)) then
                return true
            end
            return false, OTHER
        end,
        note = function()
            local db = _G.ZygorGuidesViewer.db
            if type(db) == "table" and type(db.profile) == "table" and db.profile.arrowshow == false then
                return "Zygor's arrow is off in its own settings, so there is nothing to see yet."
            end
        end,
        parts = function()
            local f = frame()
            if f == nil then
                return nil
            end
            assert(known(f), OTHER)
            if angles[f] == nil then
                angles[f] = false
                -- A hook like this stays until a reload. While ours is off it only looks at one value.
                -- hook-reason: Zygor hands the angle to this method and keeps it nowhere else
                hooksecurefunc(f, "ShowTraveling", function(_, _, angle)
                    if on then
                        angles[f] = angle
                    end
                end)
            end
            return f, f.arrow, { f.arrow }
        end,
        read = function()
            local f = frame()
            return f.arrow:IsShown() and angles[f] or nil
        end,
        -- desc: the distance and the time in one line, and below it what else it has to say, such as a wait.
        words = {
            known = function()
                local there = pointer() -- nil until Zygor has started
                local f = there and there.ArrowFrame
                return f == nil or isText(f.title) and isText(f.desc)
            end,
            regions = function()
                return { frame().title, frame().desc }
            end,
            read = function()
                local f = frame()
                local first, more = string.match(textOf(f.desc) or "", "^([^\n]*)\n?(.*)$")
                local time = string.match(first, "%d+:%d%d[:%d]*")
                local dist = string.gsub(first, "%s*%d+:%d%d[:%d]*.*$", "")
                more = more ~= "" and more or nil
                if not string.find(dist, "%d") then
                    dist, more = nil, joined(dist ~= "" and dist or nil, more)
                end
                return spaced(dist), time, joined(textOf(f.title), more)
            end,
        },
        start = function()
            on = true
        end,
        stop = function()
            on = false
            for f in pairs(angles) do
                angles[f] = false
            end
        end,
    })
end

-- ---------------------------------------------------------------------------------------------
-- Guidelime's and Azeroth Pilot Reloaded's arrows
-- ---------------------------------------------------------------------------------------------

do
    -- Both show one of many small pictures, each a little further round, and keep the angle to themselves. So the
    -- place of the picture they show tells the angle. A sheet: how many pictures lie side by side, how large each is as
    -- a part of the sheet, how many make a full turn, which way they go round, and where in its step a picture is.
    local FINE = { columns = 9, width = 56 / 512, height = 42 / 512, count = 108, way = 1 }
    local COARSE = { columns = 8, width = 1 / 8, height = 1 / 8, count = 64, way = -1 }

    local function near(a, b)
        return math.abs(a - b) < 0.001
    end

    -- middle: they round down, so the angle is half a step further than the picture says.
    local function angleOf(texture, middle)
        local left, top, _, _, right = texture:GetTexCoord()
        for _, sheet in ipairs({ FINE, COARSE }) do
            if near(right - left, sheet.width) then
                local cell = math.floor(top / sheet.height + 0.5) * sheet.columns
                    + math.floor(left / sheet.width + 0.5)
                    + (middle and 0.5 or 0)
                return sheet.way * cell * 2 * math.pi / sheet.count
            end
        end
    end

    local function isSheet(region)
        return isPicture(region) and has(region, "GetTexCoord", "SetVertexColor")
    end

    -- Their color brings the picture back, in Guidelime's case in every frame and maybe after our turn. So it is made
    -- see-through again right there. Such a hook stays until a reload; while ours is off it does nothing.
    local kept = setmetatable({}, { __mode = "k" }) -- texture -> whether ours lies on it
    local function keepClear(texture, clear)
        if kept[texture] == nil then
            -- hook-reason: their color brings the picture back after our turn in the same frame
            hooksecurefunc(texture, "SetVertexColor", function()
                if kept[texture] then
                    clear(texture)
                end
            end)
        end
        kept[texture] = false
    end

    -- o: id, label, addon, name = what the page calls the AddOn, frame() -> their frame, key = its picture's field,
    -- middle, tall(frame), words(frame) -> their texts, or nil when they are not as we know them, read(frame), lift
    local function sheetArrow(o)
        local texture
        local other = o.name .. " draws its arrow another way now."
        local target
        target = {
            id = o.id,
            label = o.label,
            height = 46,
            level = 1,
            addon = o.addon,
            guide = o.name,
            untested = true,
            steps = true,
            late = true,
            hint = "Yours keeps its colors: it does not change color as " .. o.name .. "'s may.",
            available = function()
                local f = o.frame()
                if f == nil then
                    if isLoaded(o.addon) then
                        return true -- made when it is first needed
                    end
                    return false, o.name .. " is not loaded."
                elseif has(f, "GetFrameLevel", "GetHeight") and isSheet(f[o.key]) then
                    return true
                end
                return false, other
            end,
            parts = function()
                local f = o.frame()
                if f == nil then
                    return nil
                end
                assert(isSheet(f[o.key]), other)
                if texture ~= f[o.key] then
                    texture = f[o.key]
                    keepClear(texture, target.clear)
                end
                return f, texture, { texture }
            end,
            words = {
                known = function()
                    local f = o.frame()
                    return f == nil or o.words(f) ~= nil
                end,
                regions = function()
                    return o.words(o.frame())
                end,
                read = function()
                    return o.read(o.frame())
                end,
                lift = o.lift and function(kind)
                    return o.lift(o.frame(), kind)
                end,
            },
            tall = function()
                return o.tall(o.frame())
            end,
            read = function()
                local angle = texture:IsShown() and angleOf(texture, o.middle) or nil
                kept[texture] = angle ~= nil
                return angle
            end,
            stop = function()
                if texture then
                    kept[texture] = false
                    texture = nil
                end
            end,
        }
        register(target)
    end

    sheetArrow({
        id = "guidelime",
        label = "Guidelime arrow",
        addon = "Guidelime",
        name = "Guidelime",
        key = "texture",
        middle = true,
        frame = function()
            return _G.GuidelimeArrow
        end,
        tall = function(f)
            return f:GetHeight() * 0.8 -- its frame is a square around a wide picture
        end,
        words = function(f)
            return isText(f.text) and isText(f.eta) and { f.text, f.eta } or nil
        end,
        -- The player switches both on in Guidelime. Instead of a distance it may say what to do. It gives no name.
        read = function(f)
            local text = textOf(f.text)
            local far = text ~= nil and string.find(text, "^%d") ~= nil
            return far and text or nil, textOf(f.eta), not far and text or nil
        end,
    })
    sheetArrow({
        id = "apr",
        label = "Azeroth Pilot arrow",
        addon = "APR",
        name = "Azeroth Pilot Reloaded",
        key = "arrow",
        frame = function()
            return _G.APR_Arrow
        end,
        tall = function(f)
            return f:GetHeight() * 1.1
        end,
        -- Its lines of the step are made as they are needed, all in one frame. That frame stays: the button that skips
        -- a step hangs below it. It gives no time.
        words = function(f)
            if isText(f.distance) and has(f.actionTextFrame, "GetAlpha", "SetAlpha", "IsShown") then
                return { f.distance, f.actionTextFrame }
            end
        end,
        read = function(f)
            local name
            for _, line in ipairs(f.actionTextFrame:IsShown() and f.actionTexts or {}) do
                name = joined(name, isText(line) and textOf(line) or nil)
            end
            return textOf(f.distance), nil, name
        end,
        lift = function(f, kind)
            local button = f.Button
            return kind == "ring" and has(button, "IsShown") and button:IsShown() and 26 or 0
        end,
    })
end
