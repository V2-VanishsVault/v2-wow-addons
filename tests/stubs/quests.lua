-- A small fake of DaylightUI's quest tracker (DaylightUI_Quests 3.4) with the internals around it: Movers, Fade
-- and Batch. Our own code, written from how the real ones behave; nothing is copied. It goes over
-- tests/stubs/daylightui.lua and makes me.Override as strict as the real one: the value is really in place while
-- held, one holder for a setting, the player's change wins, and API.Off puts the old value back.
--
--   local quests = Quests.install(session, dui, "GuideTandem", { quests = { { id = 7, state = "active" } } })
--
-- opts: off = true: the tracker did not start at login, so it was never built, whatever its switch says now;
-- saved = settings of the module; clash = the name of another quest tracker AddOn, which keeps this one off.
-- A quest is { id, state, objs = { { text, done } }, item = true for one with an item button, extra = more height }.
-- fake.sees(words): the player sees these words on the list now. In a fight the list paints new numbers at once, but
-- where an item button would have to move it keeps its rows, its height and tracker.shown until the fight ends.
-- What moves takes a few frames, as with DaylightUI's Motion effects on: the list glides to a new height after a
-- change in the log, and fades before it goes away (tracker.going is set until then). session:flush() ends both.
-- A protected frame raises an error when it is moved, shown, sized or restacked in a fight (the game blocks it).
local Quests = {}

local DEFAULTS =
    { width = 226, matchMap = true, maxHeight = 560, box = false, growUp = false, itemSide = "left", tracker = true }
local MINIMAP = 226 -- the list's width while it matches the minimap

local FRAMES = 4 -- how many a glide or a fade takes

local GUARDED = {
    "Show",
    "Hide",
    "SetShown",
    "SetPoint",
    "ClearAllPoints",
    "SetSize",
    "SetWidth",
    "SetHeight",
    "SetScale",
    "SetParent",
    "SetFrameStrata",
    "SetFrameLevel",
}

--- Makes a frame of a spec behave as a protected one.
function Quests.protect(session, frame)
    frame._protected = true
    for _, method in ipairs(GUARDED) do
        local original = frame[method]
        frame[method] = function(...)
            assert(not session.world.combat, "action blocked: " .. method .. " on a protected frame in a fight")
            return original(...)
        end
    end
end

function Quests.install(session, dui, plugin, opts)
    opts = opts or {}
    local env = session.env
    local CreateFrame, UIParent = env.CreateFrame, env.UIParent
    local db = {}
    for key, value in pairs(DEFAULTS) do
        db[key] = value
    end
    for key, value in pairs(opts.saved or {}) do
        db[key] = value
    end
    dui.fake.addScope("Quests", db)
    local module = dui.fake.modules.Quests
    local tracker, items = { shown = {} }, { SIZE = 24, GAP = 10 }
    local clash = opts.clash and { addon = "Another", label = opts.clash, what = "quest tracker" } or nil
    module.ns = {
        Tracker = tracker,
        Items = items,
        Blizzard = {
            Clash = function()
                return clash
            end,
        },
    }
    local fake =
        { tracker = tracker, items = items, db = db, renders = 0, wanted = not opts.off, quests = opts.quests or {} }

    -- A number that glides: step(value) now with the first one, then once a frame. A new one with the same key takes
    -- the older one's place.
    local gliding = {}
    local function tween(key, from, to, step, done)
        local mine, n = {}, 0
        gliding[key] = mine
        if from == to then
            step(to)
            if done then
                done()
            end
            return
        end
        step(from)
        local function tick()
            if gliding[key] ~= mine then
                return
            end
            n = n + 1
            step(from + (to - from) * n / FRAMES)
            if n < FRAMES then
                env.C_Timer.After(0, tick)
            elseif done then
                done()
            end
        end
        env.C_Timer.After(0, tick)
    end

    ---------------------------------------------------------------------- the mover and the fade
    local mover = { suspended = false }
    fake.mover = mover
    dui.Movers = {
        Suspend = function(key, on)
            assert(key == "quests.tracker", "no such mover")
            mover.suspended = on and true or false
            if not mover.suspended then
                dui.Movers.Apply(key)
            end
        end,
        Apply = function(key)
            dui.AfterCombat(function()
                if tracker.holder and not mover.suspended then
                    tracker.holder:ClearAllPoints()
                    tracker.holder:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -20, -300)
                end
                dui.fake.fire("FramePlaced", key)
            end)
        end,
    }
    local fade = { held = false }
    fake.fade = fade
    dui.Fade = {
        Hold = function(key, on)
            assert(key == "Quests.tracker", "no such fade area")
            fade.held = on and true or false
            if not on and tracker.holder then
                tracker.holder:SetAlpha(fake.fadeTo or 1)
                items.holder:SetAlpha(fake.fadeTo or 1)
            end
        end,
    }

    ---------------------------------------------------------------------- the list
    function tracker.Width()
        return db.matchMap and MINIMAP or db.width
    end
    function tracker.Anchor()
        tracker.view:ClearAllPoints()
        local corner = db.growUp and "BOTTOMRIGHT" or "TOPRIGHT"
        tracker.view:SetPoint(corner, tracker.holder, corner, 0, 0)
    end
    function tracker.SetHeight(height, animate)
        tracker.contentHeight = height
        local target = math.min(height, db.maxHeight)
        tween("height", animate and tracker.viewNow or target, target, function(now)
            tracker.viewNow = now
            tracker.view:SetHeight(math.max(1, now))
            tracker.box:SetShown(db.box == true and now > 1)
        end)
    end
    local painted = {} -- quest id -> the words on its row
    local function words(quest)
        local out = { tostring(quest.state) }
        for i, objective in ipairs(quest.objs or {}) do
            out[i + 1] = (objective.done and "+ " or "- ") .. objective.text
        end
        return table.concat(out, "\n")
    end
    -- The rows as they should be, their height, and where the item buttons stand, as one string.
    local function lay()
        local blocks, y, buttons = {}, 0, {}
        for i, quest in ipairs(fake.quests) do
            blocks[i] = { kind = "quest", key = "quest:" .. quest.id, quest = quest }
            if quest.item then
                buttons[#buttons + 1] = quest.id .. "@" .. y
            end
            y = y + 50 + (quest.extra or 0)
        end
        return blocks, y, table.concat(buttons, " ")
    end
    local last -- where the item buttons stand
    function tracker.ReportRows() end
    function tracker.Render(animate)
        fake.renders = fake.renders + 1
        local blocks, height, buttons = lay()
        if env.InCombatLockdown() and last and buttons ~= last then
            for _, block in ipairs(blocks) do
                if painted[block.quest.id] then
                    painted[block.quest.id] = words(block.quest)
                end
            end
            if tracker.ReportRows then
                tracker.ReportRows(blocks)
            end
            return
        end
        last, painted = buttons, {}
        for i = #tracker.shown, 1, -1 do
            tracker.shown[i] = nil
        end
        for i, block in ipairs(blocks) do
            tracker.shown[i] = block
            painted[block.quest.id] = words(block.quest)
        end
        tracker.view:SetWidth(tracker.Width())
        tracker.SetHeight(height, animate)
        if tracker.ReportRows then
            tracker.ReportRows(blocks)
        end
    end
    -- When a fight ends the list always draws itself again, in the next frame.
    local waiter = CreateFrame("Frame")
    waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
    waiter:SetScript("OnEvent", function()
        env.C_Timer.After(0, function()
            if tracker.built then
                tracker.Render(true)
            end
        end)
    end)
    function fake.sees(text)
        if not tracker.view:IsVisible() or tracker.holder:GetAlpha() == 0 then
            return false
        end
        for _, row in pairs(painted) do
            if string.find(row, text, 1, true) then
                return true
            end
        end
        return false
    end
    function tracker.Apply()
        if tracker.built then
            tracker.Anchor()
            tracker.Render()
        end
    end
    module.OnSettingChanged = tracker.Apply
    function tracker.Wanted()
        return fake.wanted and not (db.tracker == false and session.world.loaded.Questie == true)
    end
    function tracker.Hovered()
        if tracker.view:IsMouseOver() then
            tracker.controls:Show()
        end
    end
    local function build()
        local holder = CreateFrame("Frame", "DaylightUIQuestTracker", UIParent)
        holder:SetSize(226, 160)
        holder:SetFrameStrata("LOW")
        holder:SetFrameLevel(3)
        -- As the real mover does. A clamped frame that would reach under the screen is pushed up by the game.
        local top = holder.GetTop
        function holder:IsClampedToScreen()
            return self._clamped == true
        end
        function holder:GetTop()
            local at, foot = top(self), self:GetBottom()
            return at and at - (self._clamped and math.min(0, foot) or 0)
        end
        holder:SetClampedToScreen(true)
        tracker.holder = holder
        local view = CreateFrame("ScrollFrame", nil, holder)
        for _, method in ipairs({ "SetWidth", "SetHeight" }) do -- the game tells of each new size
            local original = view[method]
            view[method] = function(self, size)
                local width, height = self:GetWidth(), self:GetHeight()
                original(self, size)
                if width ~= self:GetWidth() or height ~= self:GetHeight() then
                    session:script(self, "OnSizeChanged", self:GetWidth(), self:GetHeight())
                end
            end
        end
        tracker.view = view
        tracker.box = CreateFrame("Frame", nil, holder)
        tracker.controls = CreateFrame("Frame", nil, holder)
        tracker.controls:Hide()
        items.holder = CreateFrame("Frame", "DaylightUIQuestItems", UIParent)
        Quests.protect(session, items.holder)
        tracker.built = true
        tracker.Anchor()
        dui.Movers.Apply("quests.tracker")
        tracker.Render()
    end
    local function paint(alpha)
        tracker.holder:SetAlpha(alpha)
        items.holder:SetAlpha(alpha)
    end
    function tracker.Follow()
        dui.AfterCombat(function()
            if fake.wanted and not tracker.instanceAway then
                if not tracker.built then
                    return build()
                elseif tracker.going then -- turned back while it fades
                    tracker.going = nil
                    tween("fade", tracker.holder:GetAlpha(), 1, paint, function()
                        dui.Fade.Hold("Quests.tracker", false)
                    end)
                elseif not tracker.holder:IsShown() then
                    tracker.holder:Show()
                    items.holder:Show()
                    dui.Fade.Hold("Quests.tracker", false)
                    tracker.Render(false)
                end
            elseif tracker.built and tracker.holder:IsShown() and not tracker.going then
                tracker.going = true
                dui.Fade.Hold("Quests.tracker", true)
                tween("fade", tracker.holder:GetAlpha(), 0, paint, function()
                    tracker.going = nil
                    dui.AfterCombat(function()
                        tracker.holder:Hide()
                        items.holder:Hide()
                    end)
                end)
            end
        end)
    end
    if fake.wanted then
        build()
    end
    -- Where DaylightUI puts the item buttons, in the screen's units: the edge next to the list, which side, and the
    -- far edge. The gap does not take the list's scale.
    function items.Edge()
        local onRight, scale = db.itemSide == "right", tracker.holder:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local right = tracker.holder:GetRight()
        if onRight then
            return right * scale + items.GAP, "right"
        end
        return (right - tracker.view:GetWidth()) * scale - items.GAP, "left"
    end
    -- Puts the buttons there. As the real one it does nothing in a fight: they are protected. items.at is where they
    -- stand now, items.moves how often they were put.
    items.moves = 0
    function items.Follow()
        if env.InCombatLockdown() or not tracker.built then
            return
        end
        items.moves = items.moves + 1
        items.at = items.Edge()
    end
    items.Follow()
    -- The quests in the log changed: the list draws itself again.
    function fake.setQuests(list)
        fake.quests = list
        tracker.Render(true)
    end
    -- The same late in a fight: DaylightUI reads the log half a second later in one, so the list draws it after the end.
    function fake.setQuestsLate(list)
        fake.quests = list
    end
    -- DaylightUI's own check, every few seconds: what it would report and undo.
    function fake.complaint()
        if not (tracker.built and fake.wanted) or tracker.instanceAway then
            return nil
        elseif tracker.holder:GetParent() ~= UIParent then
            return "the tracker was moved into another frame"
        elseif not tracker.holder:IsShown() then
            return "the tracker was hidden"
        end
    end

    ---------------------------------------------------------------------- borrowed settings
    local function put(path, value)
        db[path] = value
        tracker.Apply()
        dui.fake.fire("SettingChanged", "Quests", path, value, "hold")
    end
    local view, off = dui.API.For(plugin), dui.API.Off
    function view.Override(scope, values)
        assert(scope == "Quests" and type(values) == "table", "the specs hold only Quests settings")
        local handle = { override = true, scope = scope, values = {}, was = {}, owner = plugin }
        local any = false
        for path, value in pairs(values) do
            assert(DEFAULTS[path] ~= nil, "the quest module has no setting " .. path)
            local taken = false
            for _, other in ipairs(dui.fake.held) do
                taken = taken or other.values[path] ~= nil
            end
            if not taken then
                any = true
                handle.values[path], handle.was[path] = value, db[path]
                put(path, value)
            end
        end
        if not any then
            return nil
        end
        table.insert(dui.fake.held, handle)
        return handle
    end
    function dui.API.Off(handle)
        off(handle)
        if handle.override and handle.was then
            for path in pairs(handle.values) do -- those the player changed are theirs now
                put(path, handle.was[path])
            end
            handle.was = nil
        end
    end
    function dui.Batch(fn)
        fn()
    end
    return fake
end

return Quests
