-- The Info Bar's bars on the screen (docs/plan/info-bar.md): their frames, DaylightUI's movers and fades for them, the
-- room they need at the bottom, and DaylightUI's own Data bar held off meanwhile. View.lua draws what is on them.
--
--   IB.Apply()     everything again, once in the next frame. Every setting under infoBar does this by itself
--   IB.Shown()     the bars on the screen: { { id, frame, upright, view } }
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

local bars = {} -- id -> { id, frame, body, view, spec, along, mover, away }; away = the player moved it off its edge
local moved = {} -- bars whose items need their places again: id -> true
local newSpot = {} -- shown bars whose edge changed: their saved spot belongs to the old one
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

-- How far a bar starts from its edge: bars on one edge lie on top of each other, in their order. One that the player
-- moved away is not among them.
local function offsetOf(id, edge)
    local sum = 0
    for _, other in ipairs(IB.BARS) do
        if other == id then
            break
        end
        local bar = bars[other]
        if bar and bar.shown and not bar.away and bar.spec.edge == edge then
            sum = sum + bar.spec.height * scaleOf(bar.frame)
        end
    end
    return sum
end

-- What the bars at the top or bottom take of the screen's corners. Only those along the whole edge reach them.
local function corner(edge)
    local most = 0
    for id, bar in pairs(bars) do
        if bar.shown and not bar.away and bar.spec.edge == edge and bar.spec.width == "full" then
            most = math.max(most, offsetOf(id, edge) + bar.spec.height * scaleOf(bar.frame))
        end
    end
    return most
end

-- The longest a bar can be. An upright one stands between those at the top and bottom.
local function screenLength(bar)
    local length = UIParent:GetWidth()
    if bar.spec.upright then
        length = UIParent:GetHeight() - corner("top") - corner("bottom")
    end
    return length / scaleOf(bar.frame)
end

local POINTS = { bottom = "BOTTOM", top = "TOP", left = "LEFT", right = "RIGHT" }
local AWAY = { bottom = { 0, 1 }, top = { 0, -1 }, left = { 1, 0 }, right = { -1, 0 } }

-- Where a bar stands until the player moves it, in the screen's units, as DaylightUI wants it.
local function spot(bar)
    local edge = bar.spec.edge
    local offset, way = offsetOf(bar.id, edge), AWAY[edge]
    local x, y = way[1] * offset, way[2] * offset
    if bar.spec.upright then
        y = (corner("bottom") - corner("top")) / 2
    end
    return { POINTS[edge], UIParent, POINTS[edge], x, y }
end

-- How far in from the screen's sides DaylightUI starts, when the player picked a narrower play area there.
local function inset()
    local movers = ns.DUI and ns.DUI.Movers
    local far = movers and type(movers.Inset) == "function" and movers.Inset()
    return type(far) == "number" and far or 0
end

-- Whether a bar stands elsewhere than its edge and the bars before it put it. Along the edge it may be anywhere.
local function isOff(bar)
    local frame, edge = bar.frame, bar.spec.edge
    local left, bottom, k = frame:GetLeft(), frame:GetBottom(), scaleOf(frame)
    if type(left) ~= "number" or type(bottom) ~= "number" then
        return false
    end
    local from = edge == "left" and left * k
        or edge == "bottom" and bottom * k
        or edge == "right" and UIParent:GetWidth() - (left + frame:GetWidth()) * k
        or UIParent:GetHeight() - (bottom + frame:GetHeight()) * k
    local expected = offsetOf(bar.id, edge) + (bar.spec.upright and inset() or 0)
    return math.abs(from - expected) > 2
end

-- Whether the player moved a bar off its place. DaylightUI hangs a moved frame on the screen's center, and leaves one
-- that was never moved on its own edge. It may still lift that one, over its bars for a controller.
local function isAway(bar)
    local _, _, to = bar.frame:GetPoint(1)
    return to ~= nil and to ~= POINTS[bar.spec.edge] and isOff(bar)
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
                        IB.Tip.Hide(row)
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
    IB.Tip.Hide(frame)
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
    bar.mover = me.RegisterMover(frame, key(id), "Info Bar " .. string.sub(id, 2), function()
        return spot(bar)
    end, { page = PAGE }) == true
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
    local width, height = spec.upright and spec.height or length, spec.upright and length or spec.height
    local dressed = spec.look .. (spec.upright and " upright" or " flat")
    if bar.width ~= width or bar.tall ~= height then
        bar.width, bar.tall, bar.dressed = width, height, nil
        bar.frame:SetSize(width, height)
        if bar.mover then
            me.SaveMover(key(bar.id)) -- the corner the player pinned stays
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

local function show(id, spec)
    local bar = bars[id] or make(id, spec)
    bar.fresh = not bar.shown
    bar.spec, bar.shown = spec, true
    if bar.fresh then
        bar.frame:SetAlpha(1)
        bar.frame:Show()
    end
end

-- Saved while DaylightUI may still have a spot that no longer counts, for a bar it does not know in this session.
local function spotKey(id)
    return "bars." .. id .. ".newSpot"
end

-- The bar has a new edge, or all is reset: the spot DaylightUI saved for it goes.
local function forgetSpot(id)
    local bar = bars[id]
    if not (bar and bar.mover) then
        IB.Set(spotKey(id), true)
    elseif bar.shown then
        newSpot[id] = true -- with the next Apply, when the bar knows its new edge
    else
        me.ResetMover(key(id))
    end
end

-- Only once all bars are known: where one stands goes by the others.
local function stand(id)
    local bar = bars[id]
    local spec = bar.spec
    if bar.mover then
        local again = newSpot[id] or IB.Get(spotKey(id)) == true
        if again then
            me.ResetMover(key(id))
            if not newSpot[id] then
                IB.Set(spotKey(id), false)
            end
        end
        local s = spot(bar)
        if bar.fresh or again or bar.x ~= s[4] or bar.y ~= s[5] or bar.height ~= spec.height then
            me.SuspendMover(key(id), false) -- places it
        end
        bar.x, bar.y, bar.height = s[4], s[5], spec.height
    else
        placeSelf(bar)
    end
    newSpot[id], bar.fresh = nil, nil
end

local function hide(bar)
    if bar.shown then
        bar.shown = false
        bar.view.Clear()
        bar.frame:Hide()
        if bar.mover then
            me.SuspendMover(key(bar.id), true) -- no handle for a bar that is not there
            if newSpot[bar.id] then
                newSpot[bar.id] = nil
                me.ResetMover(key(bar.id))
            end
        end
        tellPage(bar)
    end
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

local function holdDataBar(on)
    if hold and not on then
        local handle = hold
        hold = nil -- first: letting go changes the setting, which must not look like the player's doing
        API.Off(handle)
    elseif on and not hold and IB.Get("dataBarKept") ~= true and API.IsModuleEnabled(PANEL) then
        hold = me.Override(PANEL, HELD, false) -- nil when another plugin holds it: then both show
    end
end

local room, told, wrap = 0, nil, nil
local roomWaits = false

-- The room our bars take at the bottom of the screen. One that the player moved away takes none, as DaylightUI's own.
local function ourRoom()
    local most = 0
    for _, bar in pairs(bars) do
        if bar.shown and not bar.away and bar.spec.edge == "bottom" and not isOff(bar) then
            most = math.max(most, offsetOf(bar.id, "bottom") + bar.spec.height * scaleOf(bar.frame))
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
        for id, bar in pairs(bars) do
            if name == "plugin.Lustre." .. key(id) and bar.shown then
                local along, away = screenLength(bar), isAway(bar)
                if bar.along and bar.along ~= along or (bar.away or false) ~= away then
                    bar.along, bar.away = along, away -- the others stand and end elsewhere now
                    IB.Apply()
                else
                    syncRoom()
                end
            end
        end
    end)
end

local function stop()
    running = false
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
    syncRoom()
    if roomWaits and driver then
        driver:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end

--- Runs fn until the first error of ours. Then the bars are gone until a reload, and ns.infoBarError has the error.
IB.Guard = ns.Guard("infoBarError", stop)

local function apply()
    if not IB.IsOn() then
        if running then
            stop()
        end
        return
    end
    IB.Seed()
    if not running then
        start()
    end
    holdDataBar(true)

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
    for _, id in ipairs(IB.BARS) do
        if draw[id] then
            stand(id)
        end
    end
    IB.SetLive(want)
    for _, id in ipairs(IB.BARS) do
        if draw[id] then
            local bar = bars[id]
            bar.view.Set(bar.spec, draw[id])
            lay(bar)
            bar.along = screenLength(bar)
        end
    end
    wipe(moved)
    syncRoom()
end

local run = IB.Guard(function()
    queued = false
    apply()
end)

--- Draws everything again, in the next frame. Many calls are one.
function IB.Apply()
    if loggedIn and not queued and not ns.infoBarError and (running or IB.IsOn()) then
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
    end
end

me.On("SettingChanged", function(scope, path, value, source)
    if scope == PANEL and path == HELD then
        -- The player's own choice for DaylightUI's bar wins over ours, and ends our hold. Nothing may be held or let go
        -- in here: DaylightUI is still at it.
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
    local edge = string.match(path, "^infoBar%.bars%.(b%d)%.edge$")
    if edge then
        forgetSpot(edge)
    elseif string.match(path, "^infoBar%.bars%.b%d%.newSpot$") then
        return
    elseif path == "infoBar" then
        for _, id in ipairs(IB.BARS) do
            forgetSpot(id)
        end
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
