-- Finds the frames that DaylightUI does not tell of, and offers them to FrameArt.lua: damage and threat meters, timers
-- and the like, the windows of other plugins, the guide's window, and our Day and Night (docs/plan/lustre.md, "What
-- weather and festive decorations share").
--
-- How, without a list of AddOns: everything that wears DaylightUI's border has a shell (Style.Shell), and DaylightUI
-- keeps all shells (Style.Shells). One is ours to dress when it draws a border, is large enough, and lies on nothing
-- that is dressed or that DaylightUI has told of. Who made the frame (GetSourceLocation) and which of DaylightUI's
-- movers it stands on say what kind it is. New shells, and new looks of old ones, are heard of by a hook on
-- Style.LayoutShell. Two frames have no such shell and are asked for by name: Day and Night's, and Polestar's window
-- without Guide Tandem.
--
-- It only reads. Nothing runs while neither weather nor decorations are on, and nothing runs on each frame of the game.
local _, ns = ...
if not ns.me then
    return
end

local API, me, DUI, FrameArt = ns.API, ns.me, ns.DUI, ns.FrameArt
local Style = DUI.Style
local shellsKnown = type(Style) == "table" and type(Style.Shells) == "function" and type(Style.GetShell) == "function"

local ARC = "plugin.Lustre.dayarc"
local WIDE, HIGH = 28, 14 -- a smaller frame has no room for anything
local CROWD = 24 -- so many frames side by side in one parent are a list, not windows
local LATE = { 0.5, 3, 12 } -- seconds: some AddOns make their windows a while after login

local seen = setmetatable({}, { __mode = "k" }) -- shell -> the kind we offered its frame as; false: never
local movers = {} -- frame -> the key of DaylightUI's mover for it
local crowds = setmetatable({}, { __mode = "k" }) -- parent -> how many we offered in it
local counted = setmetatable({}, { __mode = "k" }) -- the shells in those numbers: one that comes and goes counts once
local guides = setmetatable({}, { __mode = "k" }) -- a frame Guide Tandem made -> its shell
local polestar -- Polestar's window
local hooked -- Polestar's table with our hook

local on, queued, all = false, false, false
local fresh = {} -- shells to look at
local handles, driver = {}, nil

local function stop()
    on = false
    for i, handle in ipairs(handles) do
        API.Off(handle)
        handles[i] = nil
    end
    if handles.shell then
        me.Unhook(handles.shell)
        handles.shell = nil
    end
    if driver then
        driver:UnregisterAllEvents()
    end
    fresh = {}
end
local guard = ns.Guard("frameSourcesError", stop)

local function plain(value)
    return not issecretvalue(value) and value or nil
end

local function rect(frame)
    local l, b, w, h = frame:GetRect()
    if plain(l) and plain(b) and plain(w) and plain(h) then
        return l, b, w, h
    end
end

local function shown(frame)
    local seeing = frame:IsVisible()
    return issecretvalue(seeing) or seeing
end

-- The AddOn that made a frame ("Interface/AddOns/<folder>/file.lua:12"), or nil.
local function makerOf(frame)
    local where = type(frame.GetSourceLocation) == "function" and plain(frame:GetSourceLocation())
    return type(where) == "string" and where:match("[Aa][Dd][Dd][Oo][Nn][Ss][/\\]([^/\\]+)[/\\]") or nil
end

local function isDaylight(folder)
    return folder == nil
        or folder == "DaylightUI"
        or folder:sub(1, 11) == "DaylightUI_"
        or folder:sub(1, 9) == "Blizzard_"
end

-- ---------------------------------------------------------------------------------------------
-- Shells
-- ---------------------------------------------------------------------------------------------

local function bordered(s)
    local o = s.opts
    return type(o) == "table" and not (s.lean or s.hiddenWhole or o.lean or o.noBorder or o.borderAlpha == 0)
end

-- What a frame on one of DaylightUI's movers is. false: it has its art already, or is not to have any.
local KEYS = {
    { "^infopanel%.meter", "meter" },
    { "^infopanel%.threat$", "meter" },
    { "^infopanel%.xp$", "xp" },
    { "^infopanel", "panel" },
    { "^quests%.tracker", "quest" },
    { "^questtracker", "quest" },
    { "^buffs%.", "buff" },
    { "^chat", "chat" },
    { "^bags%.", "window" },
    { "^actionbars", false },
    { "^plugin%.Lustre%.", false },
    { "^plugin%.", "plugin" },
}
local function kindOf(key)
    for _, one in ipairs(KEYS) do
        if key:find(one[1]) then
            return one[2] or nil
        end
    end
    return "hud"
end

-- The kind of a shell's frame, or nil for one that gets nothing of its own; then also whether that is for good.
local function judge(s, frame)
    if s.lean or FrameArt.Known(frame) then
        return nil, true
    elseif not bordered(s) then
        return nil
    end
    local maker, key = makerOf(frame), movers[frame]
    local up = frame:GetParent()
    for _ = 1, 30 do
        if type(up) ~= "table" or issecretvalue(up) or up == UIParent or up:IsForbidden() then
            break
        end
        local above = Style.GetShell(up)
        if up:GetObjectType() == "ScrollFrame" then
            return nil, true
        elseif FrameArt.Known(up) or up == polestar or above and bordered(above) then
            return nil -- it lies in one that has its own
        end
        key = key or movers[up]
        up = up:GetParent()
    end
    if maker == "Lustre" then
        return s.opts.window and "window" or nil -- the Info Bar and Day and Night come by themselves
    elseif maker == "GuideTandem" then
        return "guide"
    elseif not isDaylight(maker) then
        return "plugin"
    end
    return key and kindOf(key) or nil
end

-- How far past the frame's edges something shows, where a frame round it cuts off what sticks out. nil: all of it.
local function room(frame)
    local _, b, _, h = rect(frame)
    local up = frame:GetParent()
    for _ = 1, 3 do
        if not b or type(up) ~= "table" or issecretvalue(up) then
            return nil
        elseif plain(up:DoesClipChildren()) then
            local _, ub, _, uh = rect(up)
            local free = ub and math.min(ub + uh - b - h, b - ub)
            return free and free < 30 and math.max(2, math.floor(free)) or nil
        end
        up = up:GetParent()
    end
end

--- The slanted ends of a shell: which side, and how much each edge loses on the left and on the right. An end of the
--- Shapes page takes from each edge what its drawing does (Shapes.lua).
function FrameArt.Slant(frame)
    local sl = type(Style.GetSlant) == "function" and Style.GetSlant(frame)
    if type(sl) ~= "table" or not sl.side or type(sl.cut) ~= "number" or not plain(sl.cut) or sl.cut <= 0 then
        return nil
    end
    local cuts = { top = { 0, 0 }, bottom = { 0, 0 } }
    for i, side in ipairs({ "left", "right" }) do
        if sl.side == side or sl.side == "both" then
            local own = ns.Shapes and ns.Shapes.EndAt(frame, side)
            if own then
                cuts.top[i], cuts.bottom[i] = own.top, own.bottom
            else
                cuts[(sl.under == side or sl.under == "both") and "top" or "bottom"][i] = sl.cut
            end
        end
    end
    return sl.side, cuts
end

-- Guide Tandem has the guide's window and, over it, a panel for the quest list: only the larger one is dressed.
local function covered(frame)
    local parent, w, h = frame:GetParent(), frame:GetWidth(), frame:GetHeight()
    for other in pairs(guides) do
        if other ~= frame and other:GetParent() == parent and shown(other) then
            local ow, oh = other:GetWidth(), other:GetHeight()
            if plain(ow) and plain(oh) and plain(w) and plain(h) and ow * oh > w * h then
                return true
            end
        end
    end
    return false
end

local function shellShape(id)
    return function(frame)
        local s = Style.GetShell(frame)
        if not s or judge(s, frame) ~= id or id == "guide" and covered(frame) then
            return nil
        end
        local w, h = plain(frame:GetWidth()), plain(frame:GetHeight())
        if w and h and w >= 1 and h >= 1 and (w < WIDE or h < HIGH) then
            return nil
        end
        local side, cuts = FrameArt.Slant(frame)
        return {
            parent = s, -- so it goes when DaylightUI hides the border
            base = frame,
            snug = w ~= nil and h ~= nil and not s.opts.window and (w < 64 or w < 100 and h < 40),
            room = room(frame),
            angled = side,
            cuts = cuts,
        }
    end
end

local function look(s)
    local frame = s:GetParent()
    -- alwaysLayout: DaylightUI could give this shell no script, or must not: the game locks its frame (an aura button),
    -- or shows it itself and would run our scripts then. Ours would raise an error there, or taint the game's work.
    if type(frame) ~= "table" or frame:IsForbidden() or s.alwaysLayout then
        seen[s] = false
        return
    end
    local id, never = judge(s, frame)
    -- Guide Tandem's window on Polestar's: that one is dressed, and only wants to know that it has a ground.
    if frame:GetParent() == polestar and makerOf(frame) == "GuideTandem" then
        guides[frame] = s
        FrameArt.Again(polestar)
    end
    if not id then
        if seen[s] then
            FrameArt.Again(frame) -- it had art, which goes now
        end
        seen[s] = nil
        if never then
            seen[s] = false
        end
        return
    end
    if not counted[s] then
        counted[s] = true
        local parent = frame:GetParent() or frame
        crowds[parent] = (crowds[parent] or 0) + (parent == UIParent and 0 or 1)
        if crowds[parent] > CROWD then
            seen[s] = false
            return
        end
    end
    if id == "guide" then
        guides[frame] = s
    end
    if seen[s] ~= id then
        seen[s] = id
        FrameArt.Offer(frame, id, shellShape(id))
    end
end

-- ---------------------------------------------------------------------------------------------
-- The two by name
-- ---------------------------------------------------------------------------------------------

local function guideFrame()
    local other = type(_G.Polestar) == "table" and _G.Polestar.UI
    return type(other) == "table" and type(other.GuideFrame) == "table" and other.GuideFrame or nil
end

-- Polestar's window, in its own look or in Guide Tandem's. Without a ground there is no edge for anything to lie on.
local function guideShape(frame)
    local GF = guideFrame()
    if frame.psBare or GF and type(GF.Minimal) == "function" and GF.Minimal() then
        return nil
    end
    local dressed = false
    for other in pairs(guides) do
        dressed = dressed or other:GetParent() == frame and shown(other)
    end
    if not dressed and GF and type(GF.Transparent) == "function" and GF.Transparent() then
        return nil
    end
    return { room = room(frame) }
end

local function findGuide()
    local frame = _G.PolestarGuideFrame
    if polestar == nil and type(frame) == "table" and frame.GetRect and not frame:IsForbidden() then
        polestar = frame
        FrameArt.Offer(frame, "guide", guideShape)
    end
    -- Its look may lose or get back its ground while its size stays.
    -- DaylightUI hooks only its own functions and says so in the chat, so this is the game's hook on Polestar's table.
    -- It cannot be taken off: it is set once, and does nothing while there is no art.
    local GF = polestar and guideFrame()
    if GF and GF ~= hooked and type(GF.ApplyStyle) == "function" then
        hooked = GF
        -- hook-reason: nothing else tells of it. GF is Polestar's own table, no frame and nothing of Blizzard's
        hooksecurefunc(
            GF,
            "ApplyStyle",
            guard(function()
                if on then
                    FrameArt.Again(polestar)
                end
            end)
        )
    end
end

local function dayOn()
    return ns.DayArc ~= nil and ns.DayArc.Get("on") == true and ns.DayArc.Get("sky") == true
end

-- What is drawn lies on a frame inside the one that DaylightUI places: that one hides with the minimap.
local function arcBody(frame)
    local body = plain((frame:GetChildren()))
    return type(body) == "table" and body or frame
end

local function arcShape(frame)
    if not dayOn() then
        return nil -- only sun, moon and land: there is no edge
    end
    local shape = ns.DayScene.Find(ns.DayScene.SHAPES, ns.DayArc.Get("shape"))
    return {
        parent = arcBody(frame),
        round = shape.round ~= nil,
        half = 1,
        arch = shape.rx ~= nil,
    }
end

--- Whether the ring of Day and Night lies round the minimap now.
function FrameArt.RoundMap()
    local frame = dayOn() and ns.DayArc.Around() and API.GetMoverFrame and API.GetMoverFrame(ARC)
    return type(frame) == "table" and frame:IsShown() or false
end

local function findArc()
    local frame = ns.DayArc and API.GetMoverFrame and API.GetMoverFrame(ARC)
    if frame then
        FrameArt.Offer(frame, "dayarc", arcShape)
    end
    local panel = API.GetFrame and API.GetFrame("infopanel")
    if panel then
        FrameArt.Again(panel) -- its ring makes room for ours
    end
end

-- ---------------------------------------------------------------------------------------------
-- When
-- ---------------------------------------------------------------------------------------------

local function readMovers()
    local M = DUI.Movers
    if type(M) == "table" and type(M.Keys) == "function" and API.GetMoverFrame then
        for _, key in ipairs(M.Keys()) do
            local frame = API.GetMoverFrame(key)
            if frame then
                movers[frame] = key
            end
        end
    end
end

local run = guard(function()
    queued = false
    if not on then
        return
    end
    if all then
        all = false
        readMovers()
        findGuide()
        findArc()
        if shellsKnown then
            for s in Style.Shells() do
                fresh[s] = true
            end
        end
    end
    local list = fresh
    fresh = {}
    for s in pairs(list) do
        look(s)
    end
end)

local function queue()
    if on and not queued then
        queued = true
        C_Timer.After(0, run)
    end
end

local function again()
    all = true
    queue()
end

-- DaylightUI has laid out a shell: a new one, or one with a new look. This runs often, so it does next to nothing.
local function laid(s)
    local was = type(s) == "table" and seen[s]
    if was then
        FrameArt.Again(s:GetParent())
    elseif was == nil and type(s) == "table" then
        fresh[s] = true
        queue()
    end
end

local function start()
    on = true
    if shellsKnown and type(Style.LayoutShell) == "function" then
        handles.shell = me.Hook(Style, "LayoutShell", guard(laid))
    end
    handles[1] = API.On(
        "FramePlaced",
        guard(function(key)
            local frame = API.GetMoverFrame and API.GetMoverFrame(key)
            if key == ARC then
                findArc()
            elseif frame and movers[frame] == nil then
                again()
            end
        end)
    )
    handles[2] = API.On(
        "SettingChanged",
        guard(function(scope, path)
            if scope == "Lustre" and type(path) == "string" and path:sub(1, 6) == "dayArc" then
                C_Timer.After(0.1, guard(findArc)) -- Day and Night has drawn itself again by then
            end
        end)
    )
    if not driver then
        driver = CreateFrame("Frame")
        driver:SetScript("OnEvent", guard(again))
    end
    driver:RegisterEvent("PLAYER_ENTERING_WORLD")
    driver:RegisterEvent("ADDON_LOADED")
    for _, wait in ipairs(LATE) do
        C_Timer.After(wait, again)
    end
    again()
end

FrameArt.OnRun(function(is)
    if ns.frameSourcesError then
        return
    elseif is then
        ns.Try(start)
    else
        ns.Try(stop)
    end
end)
