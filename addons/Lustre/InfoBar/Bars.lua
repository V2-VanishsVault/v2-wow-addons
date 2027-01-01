-- The Info Bar's bars on the screen (docs/plan/info-bar.md): their frames, DaylightUI's movers and fades for them, the
-- room they need at the bottom, and DaylightUI's own Data bar held off meanwhile. View.lua draws what is on them.
--
--   IB.Apply()     everything again, once in the next frame. Every setting under infoBar does this by itself
--   IB.Shown()     the bars on the screen: { { id, frame, upright, view } }
--   IB.AfterFight() "on" or "off" while the bars wait for the end of a fight to show or to go, else nil
--   IB.Solved(id)  how the items of a bar on the screen fit: what Layout.Solve answered, or nil
--
-- Off means nothing runs: no frame shown, no event, no timer, no hold and no room. The frames stay, because the game
-- cannot throw one away; none is made before the first time the bar is on.
--
-- No frame here is protected, so all of it may change in a fight. A secure button never has one of these as its parent
-- or anchor: DaylightUI's caster lays its own over an item, by coordinates, and only out of a fight.
local _, ns = ...
if not ns.me then
    return
end

local IB, API, me = ns.InfoBar, ns.API, ns.me

local PANEL, HELD = "InfoPanel", "databar.enabled" -- DaylightUI's Data bar and its switch
local PAGE = "Lustre.infobar"
local EMPTY = 30 -- what an empty section takes on a bar that fits its contents, while an item is dragged

-- id -> { id, frame, body, view, spec, mover, away, run, most, scale }. away = it stands off its edge for now. run =
-- how long it was laid out, most = how long it could be, scale = its scale then.
local bars = {}
local moved = {} -- bars whose items need their places again: id -> true
local newSpot = {} -- shown bars with another place: the spot saved for them goes. "all" = their own size too, "kept" =
-- a free one whose place is written down already
local ours = false -- true while we place bars: what DaylightUI then says of them is not the player's doing
local afterFight = false -- something could not be placed in a fight
local restack = false -- a bar that others lie on reaches further into the screen than before
local loggedIn, running, queued, roomy = false, false, false, false
local hooks = {} -- what we listen to at DaylightUI while the bar is on
local driver -- the frame that hears the game's events

local function key(id)
    return "infobar" .. string.sub(id, 2)
end

-- ---------------------------------------------------------------------------------------------
-- Size and place
-- ---------------------------------------------------------------------------------------------

-- How a length of the screen reads in the bar's own units. DaylightUI scales a frame it moves: its Scale setting times
-- the bar's own size, so a bar as wide as the screen cannot just take the screen's width.
local function scaleOf(frame)
    return frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

-- How far a bar reaches from its edge into the screen: its thickness, or its length when it was turned against it.
local function reach(bar)
    return (bar.spec.along and bar.spec.height or bar.run or bar.spec.length) * scaleOf(bar.frame)
end

-- How far a bar starts from its edge: bars on one edge lie on top of each other, in their order. A free one, or one
-- that stands off its edge, is not among them.
local function offsetOf(id, edge)
    local sum = 0
    for _, other in ipairs(IB.BARS) do
        if other == id then
            break
        end
        local bar = bars[other]
        if bar and bar.shown and not bar.away and bar.spec.place == edge then
            sum = sum + reach(bar)
        end
    end
    return sum
end

-- What the bars at the top or bottom take of the screen's corners. Only those along the whole edge reach them.
local function corner(edge)
    local most = 0
    for id, bar in pairs(bars) do
        if bar.shown and not bar.away and bar.spec.place == edge and bar.spec.along and bar.spec.width == "full" then
            most = math.max(most, offsetOf(id, edge) + reach(bar))
        end
    end
    return most
end

-- The longest a bar can be. One at the left or right stands between those at the top and bottom.
local function screenLength(bar)
    local spec = bar.spec
    local length = spec.upright and UIParent:GetHeight() or UIParent:GetWidth()
    if spec.along and spec.upright then
        length = length - corner("top") - corner("bottom")
    elseif spec.place ~= "free" and not spec.along then
        length = length - offsetOf(bar.id, spec.place) -- it starts on the bars before it
    end
    return math.max(length / scaleOf(bar.frame), IB.LEAST_LENGTH)
end

local POINTS = { bottom = "BOTTOM", top = "TOP", left = "LEFT", right = "RIGHT" }
local AWAY = { bottom = { 0, 1 }, top = { 0, -1 }, left = { 1, 0 }, right = { -1, 0 } }

-- Where a bar stands until the player moves it, in the screen's units, as DaylightUI wants it.
local function spot(bar)
    local edge = bar.spec.place
    if edge == "free" then
        return { "CENTER", UIParent, "CENTER", bar.spec.freeX, bar.spec.freeY }
    end
    local offset, way = offsetOf(bar.id, edge), AWAY[edge]
    local x, y = way[1] * offset, way[2] * offset
    if way[1] ~= 0 then
        y = (corner("bottom") - corner("top")) / 2
    end
    return { POINTS[edge], UIParent, POINTS[edge], x, y }
end

-- Where the middle of a bar is, from the middle of the screen, while it stands where its edge puts it.
local function middle(bar)
    local s, way, k = spot(bar), AWAY[bar.spec.place], scaleOf(bar.frame)
    local x = s[4] - way[1] * (UIParent:GetWidth() - bar.frame:GetWidth() * k) / 2
    return x, s[5] - way[2] * (UIParent:GetHeight() - bar.frame:GetHeight() * k) / 2
end

-- How far in from the screen's sides DaylightUI starts, when the player picked a narrower play area there.
local function inset()
    local movers = ns.DUI and ns.DUI.Movers
    local far = movers and type(movers.Inset) == "function" and movers.Inset()
    return type(far) == "number" and far or 0
end

-- Whether a bar stands elsewhere than its edge and the bars before it put it. Along the edge it may be anywhere.
local function isOff(bar)
    local frame, edge = bar.frame, bar.spec.place
    local left, bottom, k = frame:GetLeft(), frame:GetBottom(), scaleOf(frame)
    if type(left) ~= "number" or type(bottom) ~= "number" then
        return false
    end
    local from = edge == "left" and left * k
        or edge == "bottom" and bottom * k
        or edge == "right" and UIParent:GetWidth() - (left + frame:GetWidth()) * k
        or UIParent:GetHeight() - (bottom + frame:GetHeight()) * k
    local expected = offsetOf(bar.id, edge) + (AWAY[edge][1] ~= 0 and inset() or 0)
    return math.abs(from - expected) > 2
end

-- Whether a bar stands off its edge. DaylightUI hangs a moved frame on the screen's center, and leaves one that was
-- never moved on its own edge. It may still lift that one, over its bars for a controller. A free bar has no edge.
local function isAway(bar)
    local _, _, to = bar.frame:GetPoint(1)
    return bar.spec.place ~= "free" and to ~= nil and to ~= POINTS[bar.spec.place] and isOff(bar)
end

local function placeSelf(bar)
    local s, k = spot(bar), scaleOf(bar.frame)
    bar.frame:ClearAllPoints()
    bar.frame:SetPoint(s[1], s[2], s[3], s[4] / k, s[5] / k)
end

-- ---------------------------------------------------------------------------------------------
-- The mouse
-- ---------------------------------------------------------------------------------------------

local caster -- DaylightUI's secure button, for the hearthstone; made at the first hover that needs it
local over -- { id, frame, attributes } of the item it lies on

local mouse = {}

local function showTip(id, frame)
    local item = IB.Item(id)
    if item and not IB.Drag.Busy() then
        local bar = IB.Where(id)
        IB.Tip.Show(frame, item, item.get, bar ~= nil and IB.Bar(bar).upright)
    end
end

local function click(id, frame, button)
    local item = IB.Item(id)
    if item and item.click and not IB.Drag.Busy() then
        ns.Try(item.click, button, frame)
    end
end

-- True when the secure button does something for that mouse button, so that ours must not.
local function isSecure(attributes, button)
    local n = button == "RightButton" and "2" or "1"
    return attributes.type ~= nil or attributes["type" .. n] ~= nil or attributes["*type" .. n] ~= nil
end

-- After a drag that began on the secure button, however it ended: DaylightUI leaves the button shown while the pointer
-- is on it, with its old action, and perhaps over another item by now. Two frames later the drag has settled and the
-- item has moved. Hiding the button then hands the mouse to the item below, which asks for it again. Never at once:
-- hidden inside its own OnDragStop, the button stops the game from drawing nameplates.
local function letGo()
    C_Timer.After(0, function()
        C_Timer.After(0, function()
            if caster and not InCombatLockdown() and not IB.Drag.Busy() then
                over = nil
                caster.Hide()
            end
        end)
    end)
end

local function makeCaster()
    if caster == nil then
        caster = type(API.Caster) == "function"
                and API.Caster({
                    name = "LustreInfoBarButton",
                    above = function()
                        return over and over.frame
                    end,
                    enter = function(row)
                        if over then
                            showTip(over.id, row)
                        end
                    end,
                    leave = function(row)
                        IB.Tip.Leave(row)
                    end,
                    drag = function(row)
                        if over then
                            -- It does not say which mouse button; of ours, only one can be down.
                            IB.Drag.Start(
                                over.id,
                                row,
                                IsMouseButtonDown("RightButton") and "RightButton" or "LeftButton"
                            )
                        end
                    end,
                    drop = function()
                        IB.Drag.Stop()
                        letGo()
                    end,
                    post = function(row, button)
                        if over and not isSecure(over.attributes, button) then
                            click(over.id, row, button)
                        end
                    end,
                })
            or false
    end
    return caster
end

-- Lays the secure button over an item that has attributes for one. In a fight the item takes the mouse itself.
local function cover(id, frame)
    local item = IB.Item(id)
    if not item or not item.secure or InCombatLockdown() or IB.Drag.Busy() then
        return
    end
    local ok, attributes = ns.Try(item.secure)
    if not ok or type(attributes) ~= "table" or not makeCaster() then
        return
    end
    over = { id = id, frame = frame, attributes = attributes }
    local button = caster.Over(frame, attributes)
    if button and not caster.dragsBoth then
        caster.dragsBoth = true
        button:RegisterForDrag("LeftButton", "RightButton") -- DaylightUI's own takes the left one alone
    end
end

local function uncover()
    if caster and over then
        caster.Hide()
        over = nil
    end
end

function mouse.enter(id, frame)
    showTip(id, frame)
    cover(id, frame)
end

function mouse.leave(_, frame)
    IB.Tip.Leave(frame)
end

function mouse.click(id, frame, button)
    click(id, frame, button)
end

function mouse.drag(id, frame, button)
    IB.Drag.Start(id, frame, button)
end

function mouse.drop()
    IB.Drag.Stop()
end

-- ---------------------------------------------------------------------------------------------
-- Making and laying out a bar
-- ---------------------------------------------------------------------------------------------

-- What DaylightUI calls a bar, in unlock mode and in its lists. "Info" stays before a name nobody gave: its action bars
-- have numbers too. "@@" would cut it off there.
local function labelOf(id)
    local name = IB.BarName(id)
    if name == "Bar " .. string.sub(id, 2) then
        return "Info " .. name
    end
    return "Info Bar: " .. (string.gsub(name, "@@+", "@"))
end

-- DaylightUI has no public call to rename a mover (ADR-0149), so this runs under a guard of its own: without it the new
-- name is there after a /reload. Its lists read the label each time; a handle that was made has it in a text.
local rename = ns.Guard("infoBarNameError", function() end)(function(bar)
    local label, movers = labelOf(bar.id), ns.DUI and ns.DUI.Movers
    if label == bar.label or type(movers) ~= "table" or type(movers.Get) ~= "function" then
        return
    end
    local full, old = "plugin.Lustre." .. key(bar.id), bar.label
    local entry = movers.Get(full)
    if type(entry) ~= "table" or entry.label ~= old then
        return
    end
    entry.label, bar.label = label, label
    local handle = type(movers.Handle) == "function" and movers.Handle(full)
    for _, region in ipairs(handle and { handle:GetRegions() } or {}) do
        if region:IsObjectType("FontString") and region:GetText() == old then
            region:SetText(label)
        end
    end
end)

local function make(id, spec)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetFrameStrata("LOW") -- under every window
    frame:SetSize(spec.length, spec.height)
    -- DaylightUI fades and scales the outer frame, so what is drawn lies on one inside it.
    local body = CreateFrame("Frame", nil, frame)
    body:SetAllPoints(frame)
    local bar = { id = id, frame = frame, body = body, spec = spec, shown = false }
    bar.view = IB.NewView(body, mouse)
    bars[id] = bar
    placeSelf(bar) -- in a fight DaylightUI only places it afterwards
    bar.label = labelOf(id)
    bar.mover = me.RegisterMover(frame, key(id), bar.label, function()
        return spot(bar)
    end, { page = PAGE, setting = "infoBar.on" }) == true
    if not bar.mover then
        ns.Report("Lustre: DaylightUI did not take the mover of Info Bar " .. id)
    end
    local list = { frame }
    me.RegisterFade({
        key = key(id),
        frames = function()
            return bar.shown and list or {}
        end,
        scope = "Lustre",
        path = "infoBar.bars." .. id .. ".fade",
        page = PAGE, -- it shows while its page is open
    })
    return bar
end

-- The background. A look of ours comes from Looks.lua; without it, or for DaylightUI's own, it is DaylightUI's box.
local function dress(bar)
    if type(IB.Look) == "function" then
        if ns.Try(IB.Look, bar.body, bar.spec.look, bar.spec) then
            return
        end
    end
    API.Skin(bar.body, {})
end

-- The page says which items have no room, so it is drawn again when that changes.
local function tellPage(bar)
    local solved, list = bar.view.solved, {}
    for id in pairs(solved and solved.hidden or list) do
        list[#list + 1] = id
    end
    table.sort(list)
    local now = table.concat(list, " ") .. (solved and solved.swapped and " icons" or "")
    if (bar.fits or "") ~= now then
        bar.fits = now
        API.RefreshOptions()
    end
end

local watchers = {} -- fn -> true: who wants to hear of the bars (FrameArt/FrameArt.lua)
local function tellWatchers()
    for fn in pairs(watchers) do
        fn()
    end
end

-- Gives every item its place and the bar its length.
local function lay(bar)
    local spec = bar.spec
    local most = screenLength(bar)
    if spec.width == "fixed" then
        most = math.min(most, spec.length)
    end
    local length = bar.view.Lay(math.floor(most), roomy and EMPTY or nil).length
    if spec.width == "full" then
        length = most -- to the last fraction, or a line of the world shows at the edge
    end
    if not spec.along and bar.run ~= length then
        restack = true
    end
    bar.run = length
    local width, height = spec.upright and spec.height or length, spec.upright and length or spec.height
    local dressed = spec.look .. (spec.upright and " upright" or " flat")
    if bar.width ~= width or bar.tall ~= height then
        bar.width, bar.tall, bar.dressed = width, height, nil
        bar.frame:SetSize(width, height)
        tellWatchers()
        if bar.mover then
            local before = ours
            ours = true
            me.SaveMover(key(bar.id)) -- the corner the player pinned stays
            ours = before
        end
    end
    if bar.dressed ~= dressed then
        bar.dressed = dressed
        dress(bar)
    end
    if over and bar.view.FrameOf(over.id) == over.frame and not IB.Drag.Busy() then
        uncover() -- it lies where the item was
    end
    tellPage(bar)
end

--- Calls fn() after a bar came onto the screen, left it, or got another size. Returns a function that ends that.
function IB.OnChange(fn)
    watchers[fn] = true
    return function()
        watchers[fn] = nil
    end
end

local function show(id, spec)
    local bar = bars[id] or make(id, spec)
    bar.fresh = not bar.shown
    bar.spec, bar.shown = spec, true
    if spec.place == "free" then
        bar.away = nil
    end
    if bar.mover then
        rename(bar)
    end
    if bar.fresh then
        bar.frame:SetAlpha(1)
        bar.frame:Show()
        tellWatchers()
    end
end

-- Saved while DaylightUI may still have a spot that no longer counts, for a bar it does not know in this session.
local function spotKey(id)
    return "bars." .. id .. ".newSpot"
end

-- Takes away the spot DaylightUI saved for a bar, but not the size the player gave it with the mouse wheel. It has no
-- call that says that size; what the scale loses is it. Never in a fight: the scale waits for its end then, so the size
-- would be lost.
local function toDefaultSpot(bar)
    local was = scaleOf(bar.frame)
    me.ResetMover(key(bar.id))
    local own = was / scaleOf(bar.frame)
    if math.abs(own - 1) > 0.01 then
        me.SetMoverScale(key(bar.id), own)
    end
end

-- The same for a bar that is not shown. In a fight, the next time it shows.
local function dropSpot(bar, all)
    if all then
        me.ResetMover(key(bar.id))
    elseif InCombatLockdown() then
        IB.Set(spotKey(bar.id), true)
    else
        toDefaultSpot(bar)
    end
end

-- The bar has a new place, or all is reset (all): the spot DaylightUI saved for it goes.
local function forgetSpot(id, all)
    local bar = bars[id]
    if not (bar and bar.mover) then
        IB.Set(spotKey(id), true)
    elseif bar.shown then
        newSpot[id] = (all or newSpot[id] == "all") and "all" or "spot" -- with the next Apply, which knows more
    else
        dropSpot(bar, all)
    end
end

--- All is reset: the spots go too. fresh = the settings that are about to be saved. The note for a bar DaylightUI does
--- not know yet goes into them: saved on its own after them, it would cost the player the step in DaylightUI's Undo.
function IB.ForgetSpots(fresh)
    for _, id in ipairs(IB.BARS) do
        if bars[id] and bars[id].mover then
            forgetSpot(id, true)
        else
            fresh.bars[id].newSpot = true
        end
    end
end

-- A bar that becomes free stays where it is, until the player drags it.
local function keepHere(bar)
    local x, y = bar.frame:GetCenter()
    if type(x) == "number" and type(y) == "number" then
        local k = scaleOf(bar.frame)
        x, y = x * k - UIParent:GetWidth() / 2, y * k - UIParent:GetHeight() / 2
        bar.spec.freeX, bar.spec.freeY = x, y
        IB.Set("bars." .. bar.id .. ".freeX", x)
        IB.Set("bars." .. bar.id .. ".freeY", y)
    end
end

-- The player dragged a bar off its edge: it is free from now on, and stands where it was dropped. Its Reset in unlock
-- mode puts it back where it was before.
local function pull(bar)
    local x, y = middle(bar)
    IB.Set("bars." .. bar.id .. ".freeX", x)
    IB.Set("bars." .. bar.id .. ".freeY", y)
    bar.away = true -- the others move up at once
    IB.SetPlace(bar.id, "free", true)
end

-- Only once all bars are known: where one stands goes by the others.
local function stand(id)
    local bar = bars[id]
    local spec, waits = bar.spec, false
    if bar.mover then
        local how = newSpot[id] or IB.Get(spotKey(id)) == true and "spot" or nil
        if how == "spot" and spec.place == "free" then
            keepHere(bar)
            how = "kept"
        end
        waits = how ~= nil and how ~= "all" and InCombatLockdown()
        if waits then
            newSpot[id], afterFight = how, true
        elseif how then
            if how == "all" then
                me.ResetMover(key(id))
            else
                toDefaultSpot(bar)
            end
            if IB.Get(spotKey(id)) == true then
                IB.Set(spotKey(id), false)
            end
        end
        local s = spot(bar)
        if bar.fresh or how or bar.x ~= s[4] or bar.y ~= s[5] or bar.height ~= spec.height then
            me.SuspendMover(key(id), false) -- places it
        end
        bar.x, bar.y, bar.height = s[4], s[5], spec.height
    else
        placeSelf(bar)
    end
    bar.fresh = nil
    if not waits then
        newSpot[id] = nil
    end
end

local function standAll()
    restack = false
    for _, id in ipairs(IB.BARS) do
        if bars[id] and bars[id].shown then
            stand(id)
        end
    end
end

local function hide(bar)
    if bar.shown then
        bar.shown = false
        bar.view.Clear()
        bar.frame:Hide()
        if bar.mover then
            me.SuspendMover(key(bar.id), true) -- no handle for a bar that is not there
            if newSpot[bar.id] then
                dropSpot(bar, newSpot[bar.id] == "all")
                newSpot[bar.id] = nil
            end
        end
        tellPage(bar)
        tellWatchers()
    end
end

-- After all is laid out: a bar with an edge stands on it. One that does not was dragged away before there were free
-- bars, and becomes one; or something changed under it since it was slid along the edge, and it goes back. Answers true
-- when the other bars have to be laid out again for it.
local function settle(bar)
    local before = bar.away or false
    local settled = IB.Get("bars." .. bar.id .. ".settled") == true
    bar.scale = scaleOf(bar.frame)
    if not bar.mover then
        return false
    elseif InCombatLockdown() then
        afterFight = true -- DaylightUI places nothing in a fight
        return false
    elseif bar.spec.place ~= "free" then
        bar.away = isAway(bar)
        if bar.away and not settled then
            pull(bar)
        elseif bar.away and not API.IsUnlocked() then
            toDefaultSpot(bar)
            bar.away = isAway(bar)
        end
    end
    if not settled then
        IB.Set("bars." .. bar.id .. ".settled", true)
    end
    return (bar.away or false) ~= before
end

--- The bars on the screen now, in order. A new table.
function IB.Shown()
    local out = {}
    for _, id in ipairs(IB.BARS) do
        local bar = bars[id]
        if bar and bar.shown then
            out[#out + 1] = { id = id, frame = bar.frame, upright = bar.spec.upright, view = bar.view }
        end
    end
    return out
end

function IB.Solved(id)
    local bar = bars[id]
    return bar and bar.shown and bar.view.solved or nil
end

-- ---------------------------------------------------------------------------------------------
-- DaylightUI's own Data bar, and the room at the bottom
-- ---------------------------------------------------------------------------------------------

local hold -- our hold on DaylightUI's Data bar

-- DaylightUI's modules hear of a changed setting only after a fight, so in one its Data bar stays as it was: shown
-- though we hold it off, or away though we let it go. theirsShown = which of the two, from the first change in a fight
-- until its end. Ours comes and goes with it, so that never both show and never none. waits = "on" or "off" meanwhile.
local theirsShown, waits = nil, nil
local peace -- hears the end of that fight, once

local function theirSetting()
    return API.IsModuleEnabled(PANEL) and API.GetSetting(PANEL, HELD) == true
end

-- To be called before the setting changes in a fight, or with what it was before.
local function noteTheirs(shows)
    if theirsShown ~= nil or not InCombatLockdown() then
        return
    end
    theirsShown = shows
    if not peace then
        peace = CreateFrame("Frame")
        peace:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            theirsShown = nil
            IB.Apply() -- in the next frame, when DaylightUI is done too
        end)
    end
    peace:RegisterEvent("PLAYER_REGEN_ENABLED")
end

-- The page has a line about it.
local function wait(what)
    if waits ~= what then
        waits = what
        API.RefreshOptions()
    end
end

function IB.AfterFight()
    return waits
end

local function holdDataBar(on)
    if hold and not on then
        noteTheirs(theirSetting())
        local handle = hold
        hold = nil -- first: letting go changes the setting, which must not look like the player's doing
        API.Off(handle)
    elseif on and not hold and IB.Get("dataBarKept") ~= true and API.IsModuleEnabled(PANEL) then
        noteTheirs(theirSetting())
        hold = me.Override(PANEL, HELD, false) -- nil when another plugin holds it: then both show
    end
end

local room, told, wrap = 0, nil, nil
local roomWaits = false

-- The room our bars take at the bottom of the screen. A free one takes none, as DaylightUI's own. Neither does one that
-- stands upright there, nor what lies on it: the action bars would go up by its whole length.
local function ourRoom()
    local most = 0
    for _, id in ipairs(IB.BARS) do
        local bar = bars[id]
        if bar and bar.shown and not bar.away and bar.spec.place == "bottom" then
            if not bar.spec.along then
                break
            elseif not isOff(bar) then
                most = math.max(most, offsetOf(id, "bottom") + reach(bar))
            end
        end
    end
    return most
end

-- DaylightUI has no public call for this (ADR-0137), so it runs under a guard of its own: without it the
-- bars work, and lie over what stands at the bottom.
local setRoom = ns.Guard("infoBarRoomError", function()
    if wrap then
        me.Unhook(wrap)
        wrap = nil
    end
end)(function()
    local movers = ns.DUI.Movers
    if type(movers) ~= "table" or type(movers.SetBottomRoom) ~= "function" then
        return
    end
    room = running and ourRoom() or 0
    local dataBar = ns.Internal(PANEL, "DataBar")
    local has = dataBar and type(dataBar.Room) == "function"
    -- DaylightUI works its own room out again and again and would undo ours, so ours goes into its answer.
    if room > 0 and has and not wrap then
        wrap = me.Wrap(dataBar, "Room", function(original, ...)
            local theirs = original(...)
            return type(theirs) == "number" and math.max(theirs, room) or room
        end)
    elseif room == 0 and wrap then
        me.Unhook(wrap)
        wrap = nil
    end
    if room == (told or 0) then
        return
    end
    told = room
    local all, module = room, ns.DUI:GetModule(PANEL)
    if has and API.IsModuleEnabled(PANEL) and type(module.db) == "table" then
        all = dataBar.Room(module.db)
    end
    movers.SetBottomRoom(all)
end)

-- Action bars move with the room, and they may not in a fight.
local function syncRoom()
    if InCombatLockdown() then
        roomWaits = true
        return
    end
    roomWaits = false
    setRoom()
end

-- ---------------------------------------------------------------------------------------------
-- On, off, and again
-- ---------------------------------------------------------------------------------------------

local function listen()
    if not driver then
        driver = CreateFrame("Frame")
        driver:SetScript("OnEvent", function(self, event)
            if event == "PLAYER_REGEN_ENABLED" then
                if roomWaits then
                    syncRoom()
                end
                if afterFight and running then
                    afterFight = false
                    IB.Apply()
                end
                if not running then
                    self:UnregisterAllEvents() -- it only waited for this
                end
            elseif event == "PLAYER_REGEN_DISABLED" then
                IB.Drag.Cancel()
            elseif event == "PLAYER_ENTERING_WORLD" then
                IB.RefreshAll() -- much is only known now
            else
                IB.Apply()
            end
        end)
    end
    for _, event in ipairs({
        "PLAYER_REGEN_ENABLED",
        "PLAYER_REGEN_DISABLED",
        "PLAYER_ENTERING_WORLD",
        "UI_SCALE_CHANGED",
        "DISPLAY_SIZE_CHANGED",
    }) do
        driver:RegisterEvent(event)
    end
end

local function start()
    running = true
    listen()
    hooks[1] = me.On("StyleChanged", function()
        for _, bar in pairs(bars) do
            bar.dressed = nil -- fonts, colors and borders may all be others
        end
        IB.Apply()
    end)
    -- The player moved or scaled a bar in unlock mode.
    hooks[2] = me.On("FramePlaced", function(name)
        if ours then
            return -- apply() looks at every bar itself when it is done
        end
        for id, bar in pairs(bars) do
            if name == "plugin.Lustre." .. key(id) and bar.shown then
                local most, away, scale = screenLength(bar), isAway(bar), scaleOf(bar.frame)
                if away and bar.scale == scale and API.IsUnlocked() then
                    pull(bar)
                elseif bar.most and (bar.most ~= most or bar.scale ~= scale) or (bar.away or false) ~= away then
                    bar.most, bar.scale, bar.away = most, scale, away -- the others stand and end elsewhere now
                    IB.Apply()
                else
                    syncRoom()
                end
            end
        end
    end)
    hooks[3] = me.On("UnlockChanged", function()
        IB.Apply() -- what waited for the end of unlock mode
    end)
end

local function stop()
    running, ours, afterFight = false, false, false
    IB.Drag.Cancel()
    IB.SetLive({})
    IB.Tip.Hide()
    uncover()
    for _, bar in pairs(bars) do
        hide(bar)
    end
    for i, handle in pairs(hooks) do
        API.Off(handle)
        hooks[i] = nil
    end
    if driver then
        driver:UnregisterAllEvents()
    end
    holdDataBar(false)
    wait(nil)
    syncRoom()
    if roomWaits and driver then
        driver:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end

--- Runs fn until the first error of ours. Then the bars are gone until a reload, and ns.infoBarError has the error.
IB.Guard = ns.Guard("infoBarError", stop)

local function apply()
    if not IB.IsOn() then
        holdDataBar(false)
        if running and theirsShown == false and theirSetting() then
            wait("off")
            return
        elseif running then
            stop()
        end
        wait(nil)
        return
    end
    IB.Seed()
    holdDataBar(true)
    if not running and hold and theirsShown then
        wait("on")
        return
    end
    wait(nil)
    if not running then
        start()
    end

    local places, want, draw = IB.AllPlaces(), {}, {}
    for _, id in ipairs(IB.BARS) do
        local spec = IB.Bar(id)
        if spec.on then
            draw[id] = {}
            for _, section in ipairs(IB.SECTIONS) do
                local list = {}
                for _, item in ipairs(spec.sections[section] and places[id][section] or {}) do
                    if IB.Available(item) then
                        list[#list + 1], want[item] = item, true
                    end
                end
                draw[id][section] = list
            end
            show(id, spec)
        elseif bars[id] then
            hide(bars[id])
        end
    end
    ours = true
    standAll()
    IB.SetLive(want)
    for _, id in ipairs(IB.BARS) do
        if draw[id] then
            local bar = bars[id]
            bar.view.Set(bar.spec, draw[id])
            lay(bar)
            bar.most = screenLength(bar)
        end
    end
    if restack then
        standAll()
    end
    local again = false
    for _, id in ipairs(IB.BARS) do
        if draw[id] and settle(bars[id]) then
            again = true
        end
    end
    for _, bar in pairs(bars) do
        again = again or bar.shown and bar.most ~= screenLength(bar)
    end
    ours = false
    wipe(moved)
    syncRoom()
    if again then
        IB.Apply()
    end
end

local held, asked = false, false -- see IB.Hold

local run = IB.Guard(function()
    queued = false
    if held then
        asked = true
    else
        apply()
    end
end)

--- Holds the bars as they are while Presets/Layout.lua writes their settings and their spots: on the way a bar would
--- drop its spot, or stand on the old one. Whoever holds them lets go again, whatever happens.
function IB.Hold(on)
    if held == on then
        return
    end
    held = on
    if on then
        wipe(newSpot) -- the layout says where each bar stands
    elseif asked then
        asked = false
        IB.Apply()
    end
end

--- Draws everything again, in the next frame. Many calls are one.
function IB.Apply()
    if held then
        asked = true
    elseif loggedIn and not queued and not ns.infoBarError and (running or waits or IB.IsOn()) then
        queued = true
        C_Timer.After(0, run)
    end
end

--- For Items.lua: reads an item and draws what changed in it.
function IB.Draw(id)
    for bar, entry in pairs(bars) do
        if entry.shown and entry.view.Read(id) then
            moved[bar] = true
        end
    end
end

--- For Items.lua, after its last Draw: lays out the bars where a size changed.
function IB.Settle()
    for id in pairs(moved) do
        moved[id] = nil
        if bars[id].shown then
            lay(bars[id])
        end
    end
    if restack then
        IB.Apply() -- bars on top of one that was turned move with its end
    end
end

--- For Drag.lua: empty sections get some room on bars that fit their contents.
function IB.SetRoomy(on)
    if roomy ~= on then
        roomy = on
        for _, bar in pairs(bars) do
            if bar.shown and bar.spec.width == "fit" then
                lay(bar)
            end
        end
        if restack then
            IB.Apply()
        end
    end
end

local QUIET = { newSpot = true, settled = true, freeX = true, freeY = true } -- our own notes: nothing to draw

me.On("SettingChanged", function(scope, path, value, source)
    if scope == PANEL and path == HELD then
        -- The player's own choice for DaylightUI's bar wins over ours, and ends our hold. Nothing may be held or let go
        -- in here: DaylightUI is still at it.
        if source ~= "hold" then
            noteTheirs(value ~= true) -- a switch: it was the other way
        end
        if hold and source ~= "hold" then
            hold = nil
            IB.Set("dataBarKept", value == true)
        end
        return
    elseif scope ~= "Lustre" or path ~= "infoBar" and string.sub(path, 1, 8) ~= "infoBar." then
        return
    end
    local item = string.match(path, "^infoBar%.items%.([%w_]+)")
    if item then
        IB.Refresh(item)
        return
    end
    local bar, name = string.match(path, "^infoBar%.bars%.(b%d)%.(%a+)$")
    if name == "place" then
        if not IB.stays and not held then
            forgetSpot(bar)
        end
    elseif bar and QUIET[name] then
        return
    elseif path == "infoBar.on" and value == true and IB.Get("dataBarKept") == true then
        IB.Set("dataBarKept", false) -- turned on again: ours stands in for DaylightUI's again
    end
    IB.Apply()
end)

-- "Reset page". Here and not on the page: Core/Plugin.lua takes it as the sign that the Info Bar loaded.
ns.ResetInfoBar = IB.Reset

me.On("Login", function()
    loggedIn = true
    ns.Try(IB.Repair)
    -- At once, not in the next frame: DaylightUI's own bar should not show first.
    if IB.IsOn() then
        run()
    end
end)
