-- The arrows that show the way (ADR-0113, ADR-0126): DaylightUI's quest arrow, and those of Polestar, RestedXP, Zygor
-- Guides, Guidelime and Azeroth Pilot Reloaded. They keep working out where to point. Ours lies on theirs, turns as
-- theirs does, and theirs is made see-through. So a fade, a scale, a move or a hidden frame of theirs is ours too.
--
-- All lean on internals, listed with file and line in ADR-0113 and ADR-0126. Each is checked before use. When one is
-- not as we know it, that arrow keeps its own look and the page says so.
local _, ns = ...
if not ns.me then
    return
end

local me, API, Art, Arrows = ns.me, ns.API, ns.ArrowArt, ns.Arrows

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

-- Registers an arrow of ours that lies on another AddOn's. o = a target as Arrows.lua describes it, without on,
-- repaint and off, and with:
--   parts()       their frame, the region in it to center on, and a list of the regions to make see-through. nil
--                 while they have not made it. An error when it is not as we know it
--   read()        which way theirs points. Anything but a number or a secret: theirs shows, not ours. Runs every
--                 frame, so it makes nothing
--   rest(alpha)   the alpha to give a region back; alpha = what it had. Left out: that
--   start(again)  hooks, when it goes on. again() is guarded: it looks for their frame, and hides what they painted
--   stop()        takes the hooks away, when it goes off
--   note()        a line for the page, asked only while it is on
--   tall()        how tall ours is now, when theirs has a size setting of its own. Left out: height
--   steps         true when theirs turns in steps: ours glides from one to the next
--   clear(region) not given but got: register puts it there. Makes a region see-through now, for a hook of the target's
--   late          true when they may make their frame, or another one, at any time: we look again now and then
local function register(o)
    local handle, driver, arrow, look, hidden, host, shown, tall
    local looking = false -- a look for their frame is on its way
    local had = {} -- region -> the alpha it had before we made it see-through

    local function giveBack()
        for region, alpha in pairs(had) do
            had[region] = nil
            local ran, now
            if o.rest then
                ran, now = ns.Try(o.rest, alpha)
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

    local function update(_, elapsed)
        local angle = o.read()
        if issecretvalue(angle) or type(angle) == "number" then
            for i = 1, #hidden do
                o.clear(hidden[i])
            end
            if o.tall then
                local now = o.tall()
                if now ~= tall then
                    tall = now
                    arrow.SetHeight(now)
                end
            end
            if o.steps and not issecretvalue(angle) then
                angle = glide(angle, elapsed)
            end
            arrow.SetAngle(angle)
        else
            shown = nil
            arrow.SetAngle(nil)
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
            end
            host, hidden, shown, tall = now, regions, nil, nil
            arrow = Art.Attach(host, { level = o.level })
            arrow.frame:ClearAllPoints()
            arrow.frame:SetPoint("CENTER", spot, "CENTER", 0, 0)
            arrow.SetHeight(o.height)
            arrow.SetLook(look)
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
                arrow.SetLook(now)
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
        -- While its hourglass turns, Polestar itself keeps the dial at 0, and sets it to 1 after that.
        rest = function(alpha)
            return theirs.IsBusy() and 0 or alpha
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
    -- middle, tall(frame)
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
    })
end
