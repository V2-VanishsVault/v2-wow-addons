-- What a click on the Borders or the Portraits page saves, and Undo for it (ADR-0109). Each page has a list of
-- its own, one click long. A click may save several settings, ours and DaylightUI's; when DaylightUI refuses one
-- of them, all go back to what they were and the chat says so. DaylightUI's own settings are written from a
-- click only, never by themselves.
--
-- Two ways to take a click back: the page's own row "Undo the last change", and DaylightUI's Undo button with Ctrl+Z.
-- Both must tell the truth after the other one. So:
--   * Save and Around run as one action of DaylightUI's (Kit.Record), so its Undo knows the click.
--   * Ours does not. DaylightUI drops a step as soon as its settings hold something else, so after our Undo that click
--     is gone from its list too, and its next step is the click before. Recorded, Ctrl+Z would bring the click back.
--   * After DaylightUI's Undo the settings no longer hold what the click wrote, so CanUndo is false: our row is gray.
--   * A list of steps writes each setting once: DaylightUI keeps no step for one that is written twice.
local _, ns = ...
if not ns.me or not ns.PageKit then
    return
end

local API, me, Kit = ns.API, ns.me, ns.PageKit
local Edits = {}
ns.LookEdits = Edits

--- What a step's setting holds now. A step: { key, value } for one of our settings, or { scope, path, value }
--- for one of DaylightUI's, where no value means its default.
local function read(step)
    if step.key then
        return ns.Get(step.key)
    end
    return API.GetSetting(step.scope, step.path)
end

local function write(step, value)
    if step.key then
        return ns.Set(step.key, value) ~= false
    end
    local ran, ok, why
    if value == nil then
        ran, ok, why = ns.Try(me.ResetSetting, step.scope, step.path)
    else
        ran, ok, why = ns.Try(me.SetSetting, step.scope, step.path, value)
    end
    return ran and ok == true, ran and why or nil
end

-- DaylightUI saves a change made in a fight at once, but draws its borders only after it. The event is listened
-- to only for that long.
local waiting = {} -- page -> true
local fight = CreateFrame("Frame")
fight:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    waiting = {}
    API.RefreshOptions()
end)

--- The clicks of one page. waits: what it changes is drawn after a fight. hidden() while Undo is not on the page.
function Edits.New(waits, hidden)
    local page, last = {}, nil

    local function changed()
        if waits and InCombatLockdown() then
            waiting[page] = true
            fight:RegisterEvent("PLAYER_REGEN_ENABLED")
        end
        Kit.Refresh()
    end

    -- Saves every step, or none. Returns what each setting held before, or nil.
    local function run(steps)
        local before = {}
        for i, step in ipairs(steps) do
            before[i] = { value = read(step) }
            local ok, why = write(step, step.value)
            if not ok then
                for k = i - 1, 1, -1 do
                    write(steps[k], before[k].value)
                end
                ns.Say("DaylightUI did not take that change" .. (why and " (" .. why .. ")." or "."))
                Kit.Refresh()
                return nil
            end
        end
        return before
    end

    local function keep(steps, before)
        last = {}
        for i, step in ipairs(steps) do
            local now = read(step) -- a setting put back to its default holds a value now
            last[i] = { key = step.key, scope = step.scope, path = step.path, value = before[i].value, now = now }
        end
    end

    --- Saves a list of steps as one click. Nothing happens when all of it is so already.
    function page.Save(steps)
        local new = false
        for _, step in ipairs(steps) do
            new = new or step.value == nil or read(step) ~= step.value
        end
        local before
        if new then
            Kit.Record(function()
                before = run(steps)
            end)
        end
        if before then
            keep(steps, before)
            changed()
        end
    end

    --- Calls fn, which saves our setting key by itself, as one click.
    function page.Around(key, fn)
        local step = { key = key }
        local was = read(step)
        Kit.Record(fn)
        if read(step) ~= was then
            keep({ step }, { { value = was } })
            changed()
        end
    end

    --- True while there is a click to take back and nothing has changed those settings since.
    function page.CanUndo()
        for _, step in ipairs(last or {}) do
            if read(step) ~= step.now then
                return false
            end
        end
        return last ~= nil
    end

    function page.Undo()
        if not page.CanUndo() then
            return
        end
        local steps = {}
        for i = #last, 1, -1 do
            steps[#steps + 1] = last[i]
        end
        if run(steps) then
            last = nil
            changed()
            Kit.UndoChanged()
        end
    end

    --- Gives a row of the kit its reset arrow: changed and reset for settings of ours that hold a plain value (no list
    --- or color). key, ... = a setting, or a function that gives one (or nil) for the thing picked now. Returns o.
    --- Use: Kit.MenuRow(page.Resets({ label = ... }, "cursor.trail"))
    function page.Resets(o, ...)
        local keys = { ... }
        local function each(visit)
            for _, key in ipairs(keys) do
                if type(key) == "function" then
                    key = key()
                end
                if key and ns.Get(key) ~= ns.Default(key) then
                    visit(key)
                end
            end
        end
        function o.changed()
            local any = false
            each(function()
                any = true
            end)
            return any
        end
        function o.reset()
            local steps = {}
            each(function(key)
                steps[#steps + 1] = { key = key, value = ns.Default(key) }
            end)
            page.Save(steps)
        end
        return o
    end

    --- DaylightUI's "Reset page": puts our settings back to their defaults, and saves the steps (DaylightUI's
    --- own settings). DaylightUI's Undo takes all of it back; the page's own forgets its click.
    function page.Reset(keys, steps)
        last = nil
        local all = {}
        for _, step in ipairs(steps or {}) do
            all[#all + 1] = step
        end
        for _, key in ipairs(keys) do
            local default = ns.Default(key)
            if ns.Get(key) ~= default then
                all[#all + 1] = { key = key, value = default }
            end
        end
        if #all > 0 and run(all) then
            changed()
        else
            Kit.Refresh()
        end
    end

    --- True while a click made in this fight waits for its end.
    function page.Waiting()
        return waiting[page] == true
    end

    --- The page's row for it.
    page.UndoRow = {
        type = "button",
        label = "Undo the last change",
        text = "Undo",
        desc = "Takes back your last click on this page. Not after a reload, or once you changed those "
            .. "settings again.",
        func = page.Undo,
        hidden = hidden,
        disabled = function()
            return not page.CanUndo()
        end,
    }
    return page
end
