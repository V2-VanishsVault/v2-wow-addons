-- What a click on the Borders or the Portraits page saves, and Undo for it (ADR-0109). Each page has a list of
-- its own, one click long. A click may save several settings, ours and DaylightUI's; when DaylightUI refuses one
-- of them, all go back to what they were and the chat says so. DaylightUI's own settings are written from a
-- click only, never by themselves.
local _, ns = ...
if not ns.me then
    return
end

local API, me = ns.API, ns.me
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
        API.RefreshOptions()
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
                API.RefreshOptions()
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
        local before = new and run(steps)
        if before then
            keep(steps, before)
            changed()
        end
    end

    --- Calls fn, which saves our setting key by itself, as one click.
    function page.Around(key, fn)
        local step = { key = key }
        local was = read(step)
        fn()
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
        end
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
            API.RefreshOptions()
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
