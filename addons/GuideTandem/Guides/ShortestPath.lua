-- Shortest Path Forever, a companion: its journey stands beside the guide's window or by the quest list, and has
-- DaylightUI's look. Written from its source at version 1.61.3, checked again at 1.62.0, and never tried in the game.
-- It promises none of these names, so each one is checked.
--
-- What to know before a change:
--   The journey is one section of a column, and other Forever AddOns may have sections in the same one. The column
--   belongs to ForeverCore, a library that each of them carries. All of it is made some time after PLAYER_LOGIN, and
--   the section joins the column later still, never in a fight.
--   What the player chose for the column (place, scale, lock, background) is saved. We call nothing that writes it.
--   Instead we answer each SetPoint of the column with our own, in the same frame. ForeverCore then sets its point
--   again at each look, and we answer again.
--   It lays out nothing in a fight, since the column may hold quest item buttons. Neither do we.
--   Its button that casts a hearthstone is protected and stands outside the column. Never touch it.
local _, ns = ...

if not ns.me then
    return
end

local guide = ns.Guides.Add({
    id = "spf",
    label = "Shortest Path Forever",
    folders = { "ShortestPathForever" },
    tested = false,
    companion = true,
})

local API, me, Paint = ns.API, ns.me, ns.Paint
local has, isFrame, isNumber = ns.Has, ns.IsFrame, ns.IsNumber

local UNKNOWN = "Shortest Path Forever is not the version we know, so it is left alone. Update it or this AddOn."
local LATE = "Shortest Path Forever has not shown its journey tracker, so there is nothing to change yet. "
    .. "Type /reload to look again."
local WAITING = "Waiting for Shortest Path Forever to start."
local FOREIGN = "Another AddOn has moved the journey into a frame of its own. Turn that off to use this here."
local PLAYERS = "You put the journey somewhere else, so it stays there. To bring it back, right-click its title and "
    .. "pick Under the quest tracker, under Tracker position."

local WAIT = 120 -- seconds to look for the column, those in a fight not counted

-- In the column's units.
local PAD = 8 -- our background reaches so far over the column's top and sides. Under it the column has room itself
local GAP = 12 -- between the column and what it stands by, PAD in it

local lookOn, placeOn = false, false -- the two switches
local found -- { host = its functions, column, section }, once the section is in the column
local problem -- a line for the page
local stopLooking -- ends the look-out for them

--------------------------------------------------------------------------------------------------------------------
-- Finding the column
--------------------------------------------------------------------------------------------------------------------

--- The column and the section in it. nil and a line for the page when a name is missing; only nil while they start.
local function find()
    local host, column = _G.ForeverTrackerHost, _G.ForeverTrackerCompanion
    local section = _G.ShortestPathForeverObjectiveTracker
    if host == nil or column == nil or section == nil then
        return nil
    elseif
        not (
            has(host, "IsAttached", "IsAttachedToQuestTracker")
            and isFrame(column)
            and has(column, "MarkDirty")
            and isFrame(section)
        )
    then
        return nil, UNKNOWN
    elseif not host.IsAttached(section) then
        return nil -- before that a hook on the section would be lost
    end
    return { host = host, column = column, section = section }
end

local dressSafely, followSafely -- below

local function came()
    stopLooking = nil
    if not found and not problem then
        problem = LATE
    end
    ns.RefreshPage()
    dressSafely()
    followSafely()
end

-- Looks for them while one of the switches is on, and starts both parts when they are there.
local function seek()
    if found or stopLooking then
        return
    end
    local left = WAIT
    local function check()
        if not InCombatLockdown() then -- the section waits for the end of a fight
            left = left - 1
        end
        found, problem = find()
        return found or problem or left <= 0
    end
    if check() then
        came()
    else
        stopLooking = ns.Await(check, math.huge, came)
    end
end

local function stopSeeking()
    if stopLooking and not (lookOn or placeOn) then
        stopLooking()
        stopLooking = nil
    end
end

-- True while another AddOn has the column in a frame of its own. Then both parts stay out.
local function foreign()
    return found.column:GetParent() ~= UIParent
end

-- What both parts have to say.
local function sharedWords()
    if problem then
        return problem
    elseif not found then
        return WAITING
    end
    return foreign() and FOREIGN or nil
end

--------------------------------------------------------------------------------------------------------------------
-- The place
--------------------------------------------------------------------------------------------------------------------

local theirs -- the point ForeverCore wants, for when we go: ForeverCore keeps a locked column where it is
local mine -- the left edge we gave the column, in its units, while it stands where we put it
local moving = false -- this SetPoint is ours
local dragging = false -- the player drags the column
local placeHooked = false
local told -- the line the page had last

-- A frame's edges on the screen: left, right, top, bottom. nil while the game cannot tell.
local function edges(frame)
    local scale = frame:GetEffectiveScale()
    local left, right, top, bottom = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
    if isNumber(left) and isNumber(right) and isNumber(top) and isNumber(bottom) then
        return left * scale, right * scale, top * scale, bottom * scale
    end
    return nil
end

-- How far DaylightUI's quest item buttons reach out of the list on this side, on the screen. They can be clicked, so
-- the journey may not lie on them.
local function itemRoom(side)
    local list = ns.List.Find()
    if not list or (API.GetSetting("Quests", "itemSide") == "right" and "right" or "left") ~= side then
        return 0
    end
    local size = list.buttons and list.buttons.SIZE
    return (list.gap + (isNumber(size) and size or 24)) * UIParent:GetEffectiveScale()
end

-- Where the column goes: its corner, and that corner's place in the column's units. nil: nowhere, so it stands in its
-- own place. On the free edge of the window or the list, else beside it, where the screen has more room.
local function spot(column)
    local frame, edge, distance = ns.Dock.Stand()
    if not frame then
        frame, edge, distance = ns.Dock.StandByList()
    end
    if not frame then
        return nil
    end
    local left, right, top, bottom = edges(frame)
    if not left then
        return nil
    end
    local unit, screen = column:GetEffectiveScale(), UIParent:GetEffectiveScale()
    local width, height = column:GetWidth() * unit, column:GetHeight() * unit
    local wide, high = UIParent:GetWidth() * screen, UIParent:GetHeight() * screen
    local gap = GAP * unit
    local clear = distance * frame:GetEffectiveScale() + gap
    local over = edge == "TOP"
    local corner = over and "BOTTOMLEFT" or "TOPLEFT" -- the one that stays when the column grows
    local x, y
    if over then
        y = top + clear
    else
        y = bottom - clear
    end
    if over and y + height <= high or not over and y - height >= 0 then
        if left + right > wide then -- in line with the edge that is nearer to the side of the screen
            x = right - PAD * unit - width
        else
            x = left + PAD * unit
        end
        x = math.max(0, math.min(x, wide - width))
    else
        local onLeft = left - gap - itemRoom("left")
        local onRight = right + gap + itemRoom("right")
        if math.max(onLeft, wide - onRight) < width then
            return nil
        end
        x = onLeft >= wide - onRight and onLeft - width or onRight
        if over then
            y = math.max(0, math.min(bottom, high - height))
        else
            y = math.min(high, math.max(top, height))
        end
    end
    return corner, x / unit, y / unit
end

local function put(column, ...)
    moving = true
    column:ClearAllPoints()
    column:SetPoint(...)
    moving = false
end

-- True while the column goes by the quest tracker. Else the player has dragged it or picked the other place.
local function ours()
    return not dragging and not foreign() and found.host.IsAttachedToQuestTracker() == true
end

-- The column back where ForeverCore wants it. Not when it is no longer ours to move.
local function goHome()
    if not mine then
        return
    end
    local was = theirs
    mine, theirs = nil, nil
    if ours() and was then
        put(found.column, unpack(was, 1, 5))
        found.column:MarkDirty() -- what it wants now may be another place
    end
end

-- True when the column has this one point already.
local function isAt(column, corner, x, y)
    local point, to, toPoint, atX, atY = column:GetPoint(1)
    return column:GetNumPoints() == 1
        and point == corner
        and to == UIParent
        and toPoint == "BOTTOMLEFT"
        and math.abs(atX - x) < 0.1
        and math.abs(atY - y) < 0.1
end

local function placeWords()
    if found and not foreign() and not found.host.IsAttachedToQuestTracker() then
        return PLAYERS
    end
    return sharedWords()
end

local function follow()
    if not (placeOn and found) or InCombatLockdown() then
        return -- the end of the fight comes here again
    end
    local column = found.column
    if not ours() then
        if not dragging then
            mine, theirs = nil, nil
        end
    else
        local corner, x, y = spot(column)
        if not corner then
            goHome()
        else
            if not mine then
                theirs = theirs or { column:GetPoint(1) }
            end
            if not isAt(column, corner, x, y) then
                put(column, corner, UIParent, "BOTTOMLEFT", x, y)
            end
            mine = x
        end
    end
    local words = placeWords()
    if words ~= told then
        told = words
        ns.RefreshPage()
    end
end

local place = {}
guide.place = place

-- ForeverCore has set its own point. A locked column holds the place it has, so then its point may be ours again: that
-- is not what it wants.
local function answered(_, point, to, toPoint, x, y)
    if moving or dragging or not placeOn then
        return
    end
    local locked = has(found.host, "IsLocked") and found.host.IsLocked() == true
    if not (mine and theirs and locked and isNumber(x) and math.abs(x - mine) < 1) then
        theirs = { point, to, toPoint, x, y }
    end
    follow()
end

-- These stay until a reload, and do nothing while the switch is off.
local function hookPlace()
    if placeHooked then
        return
    end
    placeHooked = true
    local column, guard = found.column, guide.GuardPlace
    -- hook-reason: ForeverCore places its column by this call alone; answered in the same frame, so nothing jumps
    hooksecurefunc(column, "SetPoint", guard(answered))
    -- hook-reason: while the player drags the column, no change of ours may take it out of their hand
    hooksecurefunc(
        column,
        "StartMoving",
        guard(function()
            dragging = true
        end)
    )
    -- hook-reason: the end of that drag. ForeverCore saves the new place right after it
    hooksecurefunc(
        column,
        "StopMovingOrSizing",
        guard(function()
            dragging = false
        end)
    )
    column:HookScript("OnSizeChanged", ns.NextFrame(followSafely)) -- higher now, it may not fit there
end

followSafely = guide.GuardPlace(function()
    if placeOn and found then
        hookPlace()
        follow()
    end
end)

place.desc = "The journey stands beside the window of your guide, and moves with it. Without a guide or without the "
    .. "tabs it stands by the quest tracker. If you drag it somewhere else, it stays there."

-- Never in a fight: that is the core's word.
function place.Set(on)
    placeOn = on
    if not on then
        stopSeeking()
        if found then
            goHome()
        end
    elseif found then
        followSafely()
    else
        seek()
    end
end

function place.Status()
    local words = placeWords()
    if lookOn and words ~= PLAYERS then
        return nil -- the line of the look says it
    end
    return words
end

ns.Dock.OnMoved(followSafely)

--------------------------------------------------------------------------------------------------------------------
-- The look
--------------------------------------------------------------------------------------------------------------------

-- ForeverCore swaps every font that is smaller than this for one of its own.
local HEADER, LINE = 14, 12

local texts = setmetatable({}, { __mode = "k" }) -- a text -> how it was, and the font we gave it
local tints = setmetatable({}, { __mode = "k" }) -- a texture -> its own color
local blocksHooked = setmetatable({}, { __mode = "k" })
local dressed = false
local headerArt -- true: the art behind the title showed before we hid it
local lookHooked = false
local listener
local asks = 0 -- how often in a row we asked for a layout, because our font changed heights

-- Our font and color on one text. True when its font has changed, which may change its height. ForeverCore can give a
-- text its own font again; that one is then what comes back.
local function dressText(text, least, color)
    if not has(text, "GetFont", "SetFont", "GetFontObject", "SetFontObject", "GetTextColor", "SetTextColor") then
        return false
    end
    local file, size, flags = text:GetFont()
    local was = texts[text]
    if not was or was.file and (file ~= was.file or size ~= was.size) then
        was = {
            object = text:GetFontObject(),
            font = { file, size, flags },
            color = was and was.color or { text:GetTextColor() },
        }
        texts[text] = was
    end
    if color then
        text:SetTextColor(color[1], color[2], color[3])
    end
    local face = Paint.Font()
    if not face or not file then
        return false
    end
    local own = was.font[2]
    if was.object then
        own = select(2, was.object:GetFont()) -- the player can change it in the game's Edit Mode
    end
    local wanted = math.max(least, isNumber(own) and own or least)
    if face == was.face and wanted == was.wanted then
        return false
    end
    was.face, was.wanted = face, wanted
    text:SetFont(face, wanted, was.font[3] or "")
    was.file, was.size = text:GetFont()
    return was.file ~= file or was.size ~= size
end

local function undressText(text, was)
    texts[text] = nil
    if was.file and text:GetFont() == was.file then
        if was.object then
            local across, down = text:GetJustifyH(), text:GetJustifyV()
            text:SetFontObject(was.object) -- brings its own alignment
            text:SetJustifyH(across)
            text:SetJustifyV(down)
        else
            text:SetFont(was.font[1], was.font[2], was.font[3] or "")
        end
    end
    -- The game notes on the text which color it gave it last, and gives it no more until that is another one.
    local style = text.colorStyle
    if type(style) == "table" and isNumber(style.r) and isNumber(style.g) and isNumber(style.b) then
        text:SetTextColor(style.r, style.g, style.b)
    elseif isNumber(was.color[1]) then
        text:SetTextColor(unpack(was.color, 1, 4))
    end
end

-- One color on gray art, in place of the art's own.
local function tint(texture, color)
    if not (color and has(texture, "GetVertexColor", "SetVertexColor", "GetDesaturation", "SetDesaturation")) then
        return
    end
    local was = tints[texture]
    if not was then
        was = { gray = texture:GetDesaturation(), color = { texture:GetVertexColor() } }
        tints[texture] = was
    end
    texture:SetDesaturation(1)
    texture:SetVertexColor(color[1], color[2], color[3], was.color[4])
end

-- The buttons in the title (fold, and Clear, which has no name and comes late) and the thumb of the scroll bar.
local function tintControls(section, color)
    for _, child in ipairs({ section.Header:GetChildren() }) do
        if isFrame(child) and has(child, "GetNormalTexture") then
            tint(child:GetNormalTexture(), color)
        end
    end
    local track = type(section.scrollBar) == "table" and section.scrollBar.Track
    local thumb = type(track) == "table" and track.Thumb
    if type(thumb) == "table" then
        for _, name in ipairs({ "Begin", "Middle", "End" }) do
            tint(thumb[name], color)
        end
    end
end

-- Only what has the game's plain colors gets ours. Warnings, gray lines and the step under way keep theirs: they mean
-- something.
local function colorOf(text)
    local styles = _G.OBJECTIVE_TRACKER_COLOR
    local style = type(styles) == "table" and text.colorStyle
    if not style then
        return nil
    end
    local colors = API.Colors()
    return style == styles.Header and Paint.Plain(colors.TITLE)
        or style == styles.Normal and Paint.Plain(colors.TEXT)
        or nil
end

-- The section counts down between two layouts, and a line can get another of the game's colors then.
local recolor = guide.GuardLook(function(_, text)
    local color = dressed and text and texts[text] and colorOf(text)
    if color then
        text:SetTextColor(color[1], color[2], color[3])
    end
end)

local function hookBlock(block)
    if not blocksHooked[block] and has(block, "SetStringText") then
        blocksHooked[block] = true
        -- hook-reason: the only place where a text gets its color between two layouts; nothing else tells of it
        hooksecurefunc(block, "SetStringText", recolor)
    end
end

-- All texts of the section. True when a font has changed. A text that the section has let go gets its own look back
-- at once: it goes to a pool, and the next one to use it may be another AddOn's section.
local function dressTexts(section)
    local used, resized = {}, false
    local function dress(text, least, color)
        if text then
            used[text] = true
            resized = dressText(text, least, color) or resized
        end
    end
    dress(section.Header.Text, HEADER, Paint.Plain({ API.Accent() }))
    for _, blocks in pairs(section.usedBlocks) do
        for _, block in pairs(blocks) do
            hookBlock(block)
            dress(block.HeaderText, LINE, block.HeaderText and colorOf(block.HeaderText))
            for _, line in pairs(type(block.usedLines) == "table" and block.usedLines or {}) do
                dress(line.Text, LINE, line.Text and colorOf(line.Text))
                dress(line.Dash, LINE)
            end
        end
    end
    for text, was in pairs(texts) do
        if not used[text] then
            undressText(text, was)
        end
    end
    return resized
end

local function undress()
    if not dressed then
        return
    end
    dressed = false
    local section, shell = found.section, Paint.ShellOf(found.column)
    if shell then
        shell:Hide()
    end
    for text, was in pairs(texts) do
        undressText(text, was)
    end
    for texture, was in pairs(tints) do
        tints[texture] = nil
        texture:SetDesaturation(was.gray)
        texture:SetVertexColor(unpack(was.color, 1, 4))
    end
    if headerArt then
        section.Header.Background:Show()
    end
    headerArt = nil
    asks = 0
    section:MarkDirty() -- the lines have other heights now
end

local function paint()
    local column, section = found.column, found.section
    dressed = true
    local shell = Paint.Shell(column) -- the column's child, so it shows and goes with it
    shell:ClearAllPoints()
    shell:SetPoint("TOPLEFT", column, "TOPLEFT", -PAD, PAD)
    shell:SetPoint("BOTTOMRIGHT", column, "BOTTOMRIGHT", PAD, 0)
    shell:SetFrameLevel(math.max(0, column:GetFrameLevel() - 1))
    shell:Show()
    local art = section.Header.Background
    if headerArt == nil and has(art, "Hide", "Show", "IsShown") then
        headerArt = art:IsShown()
        art:Hide() -- not by its opacity: the section's first animation ends with that at 1
    end
    tintControls(section, Paint.Plain(API.Colors().LABEL))
    if not dressTexts(section) then
        asks = 0
    elseif asks < 3 then -- the lines were measured in their old font. Never without an end
        asks = asks + 1
        section:MarkDirty()
    end
end

local function lookable(section)
    return has(section, "EndLayout", "MarkDirty")
        and isFrame(section.Header)
        and has(section.Header, "GetChildren")
        and type(section.usedBlocks) == "table"
end

-- Puts the look on, or off when it may not be there. Again after each layout, since that brings new texts.
local function dress()
    if not found then
        return
    elseif not lookOn or foreign() then
        return undress()
    elseif not lookable(found.section) then
        return
    end
    if not lookHooked then
        lookHooked = true
        -- hook-reason: no message says that the section was laid out, with texts that have the game's look
        hooksecurefunc(found.section, "EndLayout", dressSafely)
    end
    listener = listener or me.On("StyleChanged", ns.NextFrame(dressSafely))
    paint()
end

-- Fonts change sizes, so never in a fight.
dressSafely = guide.GuardLook(function()
    if lookOn then
        ns.AfterFight("spf.look", guide.GuardLook(dress))
    end
end)

local look = {}
guide.look = look
look.desc = "The journey uses your DaylightUI colors, font, border and background. Warnings, gray lines and the step "
    .. "you are on keep their own colors. Other Forever AddOns can share its column, and then they stand on the same "
    .. "background."

function look.Set(on)
    lookOn = on
    if on then
        if found then
            dressSafely()
        else
            seek()
        end
        return
    end
    stopSeeking()
    if listener then
        API.Off(listener)
        listener = nil
    end
    ns.AfterFight("spf.look", dress) -- the guard does nothing after an error, and this must run then
end

function look.Status()
    if not lookOn then
        return nil
    elseif found and not foreign() and not lookable(found.section) then
        return UNKNOWN
    end
    return sharedWords()
end

--------------------------------------------------------------------------------------------------------------------
-- Who shows the way: Polestar or Shortest Path Forever (ADR-0151)
--------------------------------------------------------------------------------------------------------------------

-- Polestar can do the whole thing itself: with its own setting on, it sends each step to Shortest Path Forever and its
-- arrow, trail, route lines and journey panel go. Off, it guides alone. So our row is that setting, in plain words. The
-- player's click writes it and nothing else does, and we save nothing.
local HANDOFF = "nav.spfHandoff"
local wanted -- the player's pick, while it waits for the end of a fight

-- Polestar and its hand-off, while Polestar is the guide and can do it. Internals of Polestar.
local function handoff()
    local polestar, current = _G.Polestar, ns.Guides.Current()
    if not current or current.id ~= "polestar" or not has(polestar, "Get", "Set") then
        return nil
    end
    local nav = type(polestar.Nav) == "table" and polestar.Nav.handoff
    if not has(nav, "Available") or type(polestar.Get(HANDOFF)) ~= "boolean" or not nav.Available() then
        return nil
    end
    return polestar, nav
end

local function leader()
    local polestar = handoff()
    if wanted ~= nil then
        return wanted
    end
    return polestar and polestar.Get(HANDOFF) and "spf" or "polestar"
end

local function leaderWords()
    local polestar, nav = handoff()
    if not polestar then
        return nil
    elseif wanted ~= nil then
        return "You are in a fight. This changes when it ends."
    elseif has(nav, "Yielding") and nav.Yielding() then
        return "Shortest Path Forever runs a journey of its own, so Polestar shows no arrow until that ends. "
            .. "Type /path clear to end it. If it comes back, turn off the guides that Shortest Path Forever follows, "
            .. "in its own options."
    end
    return nil
end

guide.extras = {
    {
        words = leaderWords,
        row = {
            type = "dropdown",
            label = "Who shows the way",
            desc = "One of them guides and the other stays quiet, so there is one arrow and one route. "
                .. "This is Polestar's own setting, Hand guiding to Shortest Path Forever. "
                .. "In a fight Shortest Path Forever takes no new step; it gets it when the fight ends.",
            search = "arrow route path navigation polestar",
            values = { polestar = "Polestar", spf = "Shortest Path Forever" },
            order = { "polestar", "spf" },
            get = leader,
            set = function(who)
                if who ~= "polestar" and who ~= "spf" then
                    return false
                end
                wanted = who
                ns.AfterFight("spf.leader", function()
                    wanted = nil
                    local polestar = handoff()
                    if polestar then
                        polestar.Set(HANDOFF, who == "spf")
                    end
                    ns.RefreshPage()
                end)
            end,
            hidden = function()
                return handoff() == nil
            end,
        },
    },
}
