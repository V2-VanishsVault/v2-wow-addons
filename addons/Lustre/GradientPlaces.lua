-- Where a gradient can go in DaylightUI, and putting it there: the accent, the borders, the border
-- glow and every bar whose color can be a custom gradient (ADR-0106). It writes the player's own
-- DaylightUI settings, through me.SetSetting, so only call Pick, SetInverted, Fix, UsePalette and Undo
-- from a click. GradientLooks.lua adds what a place looks like now, GradientPage.lua draws the page.
--
-- Two rules of DaylightUI shape this file. A place's color rows can only be written while its color
-- mode is "custom gradient", so the mode is written first, then the count, then the colors. Going
-- back runs the same list backwards, so the mode changes last. And me.SetSetting may refuse any one
-- of them, so every write is noted and taken back when a later one fails.
--
-- DaylightUI redraws a module after each write, and "All bars" can be a hundred writes. So the writes
-- are spread over frames (overFrames), and only one change runs at a time.
--
-- What a place uses is never saved: it is read from DaylightUI's settings, so a change made there
-- counts at once. Three things are saved in our own settings: the place picked last (gradientPlace),
-- the places that run a gradient the other way round (gradientInvert), and what each place had before
-- its first gradient of ours (gradientBefore, the bar palette too), for "None" and "Reset page". All three are in the
-- player's profile, as DaylightUI's colors are.
local _, ns = ...
if not ns.me then
    return
end

local API, me = ns.API, ns.me
local Places = {}
ns.Places = Places

-- False when DaylightUI has no settings API for plugins. Then the page says so and offers nothing.
Places.ready = type(API.SettingRows) == "function"
    and type(API.GetSetting) == "function"
    and type(API.Menu) == "function"
    and type(me.SetSetting) == "function"
    and type(me.ResetSetting) == "function"

-- A place: scope and mode = the setting that turns a custom gradient on, value = the choice that does,
-- stops = the settings that hold the colors (.count, .c1 to .c5), ends = two single colors instead,
-- also = { path, value } written last.
-- bar = part of "All bars". follows = the modes with which a bar takes another place's color, and that
-- place's id: "All bars" leaves those alone, so they keep following.
-- gate = { path, off, on }: a switch that grays the place out; it is listed all the same, and the page
-- offers to turn the switch on. needs = what to turn on in DaylightUI first, for the chat line.
-- For GradientLooks.lua: one = the setting with its single color, frame = its unit frame, on = settings
-- that must not be off, switch = its own gradient switch, flat = "last" when that switch leaves the last
-- color instead of the middle one, fx = its bar animations, when = when the player sees it.
-- For whole looks: more = { a choice of its mode = the settings that color the bar with that choice }.
local LIST = {
    {
        id = "accent",
        label = "Accent color",
        scope = "general",
        mode = "accent",
        stops = { "accentGradient" },
        one = "accentColor",
    },
    {
        id = "borders",
        label = "Window borders (changes the accent)",
        scope = "general",
        mode = "accent",
        stops = { "accentGradient" },
        also = { "gradientBorder", true },
        needs = "Gradients (Look, Gradients)",
        one = "accentColor",
    },
    {
        id = "glow",
        label = "Border glow (first and last color)",
        scope = "general",
        mode = "glowColor",
        value = "custom2",
        ends = { "glowCustom", "glowCustom2" },
        gate = { "glow", "off", "soft" },
        needs = "Border glow (Look, Appearance)",
        one = "glowCustom",
    },
}

local function bar(scope, label, mode, stops, more)
    local place = {
        id = scope .. ":" .. mode,
        label = label,
        scope = scope,
        mode = mode,
        stops = type(stops) == "table" and stops or { stops },
        bar = true,
    }
    for key, value in pairs(more or {}) do
        place[key] = value
    end
    LIST[#LIST + 1] = place
end

-- One of the shared looks: every unit frame that does not have a color of its own takes it.
Places.SHARED_HEALTH, Places.SHARED_POWER = "UnitFrames:colors.health", "UnitFrames:colors.power"
bar("UnitFrames", "Health bars", "colors.health", "colors.healthGradient", { one = "colors.healthColor" })
bar("UnitFrames", "Power bars", "colors.power", "colors.powerGradient", { one = "colors.powerColor" })
-- One color choice with two sets of colors: your cast bar, and the target's, focus's and party's.
local CAST_CLASS = { "casts.classColor", "targetCasts.classColor" }
bar("UnitFrames", "Cast bars", "casts.fill", { "casts.customGradient", "targetCasts.customGradient" }, {
    more = {
        plain = {
            "casts.cast",
            "casts.channel",
            "targetCasts.cast",
            "targetCasts.channel",
            CAST_CLASS[1],
            CAST_CLASS[2],
        },
        pair = CAST_CLASS,
    },
    fx = {
        { "Your cast bar", "playerCastbar.barFx" },
        { "Target cast bar", "targetCastbar.barFx" },
        { "Focus cast bar", "focusCastbar.barFx" },
        { "Party cast bars", "partyCastbar.barFx" },
    },
    when = "You see it while something is being cast.",
})
bar("UnitFrames", "Swing timer", "swing.fill", "swing.customGradient", {
    fx = { { "Swing timer", "swing.barFx" } },
    when = "You see it while you swing your weapon in a fight.",
})
bar("UnitFrames", "Combo points", "combo.colorMode", "combo.customGradient", {
    when = "You see it while you have combo points. Each point shows its part of the gradient.",
})
for _, resource in ipairs({
    { "comboPoints", "Combo points" },
    { "holyPower", "Holy power" },
    { "runes", "Runes" },
    { "soulShards", "Soul shards" },
    { "chi", "Chi" },
    { "arcaneCharges", "Arcane charges" },
    { "essence", "Essence" },
    { "stagger", "Stagger" },
    { "soulFragments", "Soul fragments" },
    { "ebonMight", "Ebon Might" },
    { "mana", "Mana" },
}) do
    local base = "resources." .. resource[1]
    bar("UnitFrames", "Class resource: " .. resource[2], base .. ".colorMode", base .. ".customGradient")
end
bar("Nameplates", "Nameplate health", "healthColor", "healthGradient", {
    one = "healthCustom",
    fx = { { "Nameplate health", "barFx.health" } },
    when = "You see it on nameplates near you.",
})
bar("Nameplates", "Friendly nameplate health", "friendly.healthColor", "friendly.healthGradient", {
    one = "friendly.healthCustom",
    when = "You see it on friendly nameplates near you.",
})
bar("Nameplates", "Nameplate power", "powerColor", "powerGradient", {
    one = "powerCustom",
    fx = { { "Nameplate power", "barFx.power" } },
    when = "You see it on nameplates with a power bar.",
})
bar("Nameplates", "Nameplate cast bars", "castFill", "castGradient", {
    more = { plain = { "castColor" } },
    fx = { { "Nameplate cast bars", "barFx.cast" } },
    when = "You see it while an enemy near you is casting.",
})
bar("InfoPanel", "Experience bar", "xp.color", "xp.customGradient", {
    value = "custom",
    on = { "xp.enabled" },
    switch = "xp.gradient",
    flat = "last",
    fx = { { "Experience bar", "xp.barFx" } },
})
local METERS_AT = #LIST + 1 -- the damage meter windows go here; the player makes and deletes them
bar("Quests", "Quest progress bars", "colors.barMode", "colors.barGradient", {
    when = "You see it while you track a quest with a progress bar.",
})
bar("Tooltip", "Tooltip health", "barGradient", "barStops", {
    follows = { frames = Places.SHARED_HEALTH },
    when = "You see it when you point at a player or a creature.",
})
-- No raid frames: DaylightUI 3.4 has their color menus, but no rows for the colors of a gradient. They
-- take the shared one (Places.RAID).
Places.FRAMES = {
    { "player", "Player" },
    { "personal", "Personal display" },
    { "target", "Target", "You see it while you have a target." },
    { "targettarget", "Target of target", "You see it while your target has a target." },
    { "focus", "Focus", "You see it while you have a focus." },
    { "focustarget", "Focus target", "You see it while your focus has a target." },
    { "pet", "Pet", "You see it while you have a pet." },
    { "pettarget", "Pet target", "You see it while your pet has a target." },
    { "party", "Party", "You see it while you are in a party." },
    { "partyTarget", "Party targets", "You see it while you are in a party." },
    { "arena", "PvP frames", "You see it in battlegrounds and arenas." },
    { "boss", "Boss", "You see it while you fight a boss." },
}
Places.RAID = { { "raid", "Raid" }, { "raid20", "Raid 20" }, { "raid40", "Raid 40" } }
for _, frame in ipairs(Places.FRAMES) do
    local id, name = frame[1], frame[2]
    for _, kind in ipairs({
        { "Health", "health", Places.SHARED_HEALTH },
        { "Power", "power", Places.SHARED_POWER },
    }) do
        local mode, shows = id .. ".color" .. kind[1], id .. ".show" .. kind[1]
        bar("UnitFrames", name .. " " .. kind[2], mode, mode .. "Gradient", {
            follows = {
                global = kind[3],
                player = id == "personal" and "UnitFrames:player.color" .. kind[1] or nil,
            },
            one = mode .. "Custom",
            frame = id,
            on = { id .. ".enabled", shows },
            fx = { { name, id .. ".barFx." .. kind[2] } },
            when = frame[3],
        })
    end
end

local function modeValue(place)
    return place.value or "customGradient"
end

-- The entry of the dropdown that stands for many bars: { group = true, places = the bars }.
local ALL_BARS = "allBars"

--- Every place there can be, meter windows included, whether or not it can be used now.
local function all()
    local out, meters = {}, {}
    if type(API.MeterWindows) == "function" then
        for _, window in ipairs(API.MeterWindows()) do
            if (window.kind == "meter" or window.kind == "threat") and type(window.path) == "string" then
                meters[#meters + 1] = {
                    id = "meter:" .. window.id,
                    label = "Meter: " .. tostring(window.name or window.id),
                    scope = "InfoPanel",
                    window = window.id,
                    mode = window.path .. ".barColor",
                    stops = { window.path .. ".barGradient" },
                    bar = true,
                    one = window.path .. ".barCustom",
                    switch = window.path .. ".gradient",
                }
            end
        end
    end
    for i, place in ipairs(LIST) do
        if i == METERS_AT then
            for _, meter in ipairs(meters) do
                out[#out + 1] = meter
            end
        end
        out[#out + 1] = place
    end
    return out
end

-- True while a change is being written.
local running = false

-- What was read from DaylightUI's settings, kept until one changes: a refresh of the page asks for the
-- same things many times. Reading the rows is the slow part, because DaylightUI lists every font and
-- texture for them, so a change drops only the rows of its own scope. While a change is written DaylightUI
-- refreshes the page again and again; everything stays as it is until that is done.
local ALL = "*"
local rowCache, answers, offeredNow = {}, {}, nil
local stale = {} -- the scopes to drop once running is over
local function forget(scope)
    if running then
        stale[scope] = true
        return
    end
    for key in pairs(rowCache) do
        if scope == ALL or string.match(key, "^[^:]+") == scope then
            rowCache[key] = nil
        end
    end
    answers, offeredNow = {}, nil
end
me.On("SettingChanged", function(scope, path)
    if scope == "Lustre" then
        -- Ours change nothing in DaylightUI's rows. A gradient that reads the same both ways goes by this one.
        if path == "gradientInvert" then
            forget(scope)
        end
    else
        -- Motion off grays out the bar animations of every module.
        forget(scope == "general" and path == "motion" and ALL or scope)
    end
end)
me.On("Login", function()
    forget(ALL)
end)

--- Reads everything again next time. The page calls it when it closes, for what changes without an event.
function Places.Forget()
    forget(ALL)
end

local function usable(row)
    return row ~= nil and not (row.locked or row.hidden or row.disabled or row.heldBy)
end

local function choiceOf(row, key)
    for _, choice in ipairs(row and row.choices or {}) do
        if choice.key == key then
            return choice
        end
    end
end

-- Rows by path. A path can have several rows (the raid pages share some); one that can be used wins.
-- fresh = read them again, for a moment when an old answer would do harm.
local function rowsOf(scope, window, fresh)
    local key = scope .. ":" .. (window or "")
    if fresh or not rowCache[key] then
        local out = {}
        for _, row in ipairs(API.SettingRows(scope, window)) do
            if not usable(out[row.path]) then
                out[row.path] = row
            end
        end
        rowCache[key] = out
    end
    return rowCache[key]
end

--- Whether DaylightUI would take a change of this setting now, and its row: true; "pick" when only the
--- "Settings for" menu of its card hides it; false when it does not apply, so nothing of it is on screen.
--- window = the meter window the setting belongs to, if it is one of those.
function Places.Writable(scope, path, window)
    local row = rowsOf(scope, window)[path]
    if usable(row) then
        return true, row
    elseif row and row.hidden and not (row.locked or row.disabled or row.heldBy) then
        return "pick", row
    end
    return false, row
end

--- True while DaylightUI's own Gradients switch is off: then every gradient is drawn flat.
function Places.Flat()
    return API.GetSetting("general", "gradients.off") == true
end

--- True while a place's own switch grays it out, such as the border glow's.
function Places.Gated(place)
    return place.gate ~= nil and API.GetSetting(place.scope, place.gate[1]) == place.gate[2]
end

-- Whether a place belongs in the dropdown. The color rows are hidden or gray until the mode is set, so
-- only their being there is checked.
local function listed(place)
    local rows = rowsOf(place.scope, place.window)
    local mode = rows[place.mode]
    if not mode or not choiceOf(mode, modeValue(place)) then
        return false
    elseif not usable(mode) and not (Places.Gated(place) and usable(rows[place.gate[1]])) then
        return false
    end
    for _, base in ipairs(place.stops or {}) do
        local count = rows[base .. ".count"]
        if not count or count.locked or count.disabled then
            return false
        end
    end
    for _, path in ipairs(place.ends or {}) do
        if not rows[path] then
            return false
        end
    end
    local also = place.also and rows[place.also[1]]
    return not place.also or (also ~= nil and not also.locked and not also.hidden)
end

-- True for the bars "All bars" changes: every one but those that follow another place's color.
local function followsNone(place)
    local mode = place.follows and API.GetSetting(place.scope, place.mode)
    return not place.follows or (mode ~= nil and not place.follows[mode])
end

--- The places of the dropdown, in its order. "All bars" stands before the first bar.
function Places.Offered()
    if offeredNow then
        return offeredNow
    end
    local out, bars, at = {}, {}, nil
    if Places.ready then
        for _, place in ipairs(all()) do
            if listed(place) then
                if place.bar then
                    at = at or #out + 1
                    if followsNone(place) then
                        bars[#bars + 1] = place
                    end
                end
                out[#out + 1] = place
            end
        end
    end
    if #bars > 1 then
        table.insert(out, at, { id = ALL_BARS, label = "All bars", group = true, places = bars })
    end
    offeredNow = out
    return out
end

--- One place by its id, listed or not.
function Places.Find(id)
    for _, place in ipairs(all()) do
        if place.id == id then
            return place
        end
    end
end

--- The place the page is about: the one picked last. While that one cannot be used (its module is off)
--- another stands in and the choice is kept. Nil when DaylightUI offers no place at all.
function Places.Chosen()
    local id, stand = ns.Get("gradientPlace"), nil
    local offered = Places.Offered()
    for _, place in ipairs(offered) do
        if place.id == id then
            return place
        elseif place.id == Places.SHARED_HEALTH then
            stand = place
        end
    end
    return stand or offered[1]
end

--- Makes a place the one the page is about.
function Places.Choose(id)
    ns.Set("gradientPlace", id)
    API.RefreshOptions()
end

-- ---------------------------------------------------------------------------------------------
-- What a place uses now
-- ---------------------------------------------------------------------------------------------

-- Saved colors may come back rounded, so they are compared with a little room.
local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        return a == b
    end
    for i = 1, 3 do
        if type(a[i]) ~= "number" or type(b[i]) ~= "number" or math.abs(a[i] - b[i]) > 0.002 then
            return false
        end
    end
    return true
end

local function copy(value)
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for key, inner in pairs(value) do
        out[key] = copy(inner)
    end
    return out
end

--- A gradient's colors, the other way round when inverted.
function Places.StopsOf(gradient, inverted)
    local stops, out = gradient.stops, {}
    for i = 1, #stops do
        out[i] = stops[inverted and #stops + 1 - i or i]
    end
    return out
end

-- The settings that put a gradient in a place, in the order they must be written. second = other colors for its second
-- set of them, if it has one.
local function steps(place, stops, out, second)
    local function step(path, value)
        out[#out + 1] = { place = place, scope = place.scope, path = path, value = value }
    end
    step(place.mode, modeValue(place))
    for at, base in ipairs(place.stops or {}) do
        local colors = at > 1 and second or stops
        step(base .. ".count", #colors)
        for i, color in ipairs(colors) do
            step(base .. ".c" .. i, { color[1], color[2], color[3] })
        end
    end
    if place.ends then
        local first, last = stops[1], stops[#stops]
        step(place.ends[1], { first[1], first[2], first[3] })
        step(place.ends[2], { last[1], last[2], last[3] })
    end
    return out
end

local function holds(place, stops)
    for _, step in ipairs(steps(place, stops, {})) do
        if not same(API.GetSetting(step.scope, step.path), step.value) then
            return false
        end
    end
    return true
end

-- Places with the same color settings (the accent and the borders) share their memory and direction.
local function keyOf(place)
    return place.group and place.id or place.scope .. ":" .. place.mode
end

-- Which of our gradients is in a place's color settings, by the colors, and whether it runs the other
-- way round. A gradient that reads the same both ways goes by what the player set.
local function colored(place)
    local key = keyOf(place)
    local answer = answers[key]
    if not answer then
        answer = {}
        answers[key] = answer
        if API.GetSetting(place.scope, place.mode) == modeValue(place) then
            for _, gradient in ipairs(ns.GradientData.gradients) do
                local forward = holds(place, gradient.stops)
                local backward = holds(place, Places.StopsOf(gradient, true))
                if forward or backward then
                    answer.gradient, answer.inverted = gradient, backward
                    if forward and backward then
                        answer.inverted = (ns.Get("gradientInvert") or {})[key] == true
                    end
                    break
                end
            end
        end
    end
    return answer.gradient, answer.inverted
end

--- What a place uses: state, gradient, inverted. state is "ours", "none" (nothing of ours), or for
--- "All bars" also "mixed".
function Places.Current(place)
    if not place.group then
        local gradient, inverted = colored(place)
        if gradient and place.also and API.GetSetting(place.scope, place.also[1]) ~= place.also[2] then
            gradient = nil
        end
        if gradient then
            return "ours", gradient, inverted
        end
        return "none"
    end
    local first, direction, count = nil, nil, 0
    local equal = true
    for i, member in ipairs(place.places) do
        local gradient, inverted = colored(member)
        count = count + (gradient and 1 or 0)
        if i == 1 then
            first, direction = gradient, inverted
        end
        equal = equal and gradient == first and inverted == direction
    end
    if count == 0 then
        return "none"
    elseif equal then
        return "ours", first, direction
    end
    return "mixed"
end

--- Whether "Invert gradient" is on for a place: how its gradient runs now, else what the player set.
function Places.Inverted(place)
    local state, _, inverted = Places.Current(place)
    if state == "ours" then
        return inverted
    end
    return (ns.Get("gradientInvert") or {})[keyOf(place)] == true
end

--- What DaylightUI calls a place's color choice now, such as "Class gradient".
function Places.ModeWord(place)
    local mode = API.GetSetting(place.scope, place.mode)
    local choice = choiceOf(rowsOf(place.scope, place.window)[place.mode], mode)
    return choice and type(choice.text) == "string" and choice.text or tostring(mode)
end

-- ---------------------------------------------------------------------------------------------
-- Writing
-- ---------------------------------------------------------------------------------------------

local WHY = {
    ["no row"] = "DaylightUI has no such setting now",
    locked = "that setting does not apply right now",
    hidden = "DaylightUI hides that setting right now",
    disabled = "that setting is grayed out in DaylightUI right now",
    value = "DaylightUI does not take that color or choice",
    refused = "DaylightUI refused the change",
}

local say = ns.Say

-- What a step's setting holds now. A step with key is one of our own settings (Places.Apply).
local function held(step)
    if step.key then
        local value = ns.Get(step.key)
        if value == nil then
            value = step.absent
        end
        return value
    end
    return API.GetSetting(step.scope, step.path)
end

-- step = where: { key } or { scope, path, flip }. flip: DaylightUI shows that switch the other way round than it saves
-- it, and takes what it shows.
local function write(step, value)
    local ran, ok, why
    if step.key then
        ran, ok = ns.Try(ns.Set, step.key, value)
        ok = ok ~= false
    elseif value == nil then -- nothing was saved there before: back to the default
        ran, ok, why = ns.Try(me.ResetSetting, step.scope, step.path)
    else
        if step.flip then
            value = not value
        end
        ran, ok, why = ns.Try(me.SetSetting, step.scope, step.path, value)
    end
    if ran and ok == true then
        return true
    end
    return false, ran and WHY[why] or "DaylightUI could not save it"
end

-- How long one frame may be spent on writes, in seconds. One slow write can still take longer.
local SLICE = 0.008

-- Calls one(i) for i = 1 to count, then finish(). Goes on in the next frame when the slice is used up.
-- one may return false to stop early.
local function overFrames(count, one, finish)
    local i = 0
    local function go()
        local stop = GetTimePreciseSec() + SLICE
        while i < count do
            i = i + 1
            if one(i) == false then
                break
            elseif i < count and GetTimePreciseSec() >= stop then
                C_Timer.After(0, go)
                return
            end
        end
        finish()
    end
    go()
end

-- The change is written: what was read before it is dropped now.
local function settle()
    running = false
    local scopes = stale
    stale = {}
    for scope in pairs(scopes) do
        forget(scope)
    end
end

-- Writes a list of steps, all or nothing, then calls finish(result, journal, why, back):
--   "changed" journal = what was written, each { place, scope, path, key, old, new, flip }
--   "same"    everything was set already
--   "refused" why = the reason; back = whether everything written before it could be put back
-- A step without a value goes back to DaylightUI's default; step.value then becomes what that is. A step with soft may
-- be refused: the rest goes on.
local function run(list, finish)
    running = true
    local journal, why, back = {}, nil, true
    local function done(result)
        settle()
        finish(result, journal, why, back)
        API.RefreshOptions()
    end
    overFrames(#list, function(i)
        local step = list[i]
        local old, reset = copy(held(step)), step.value == nil
        if not reset and same(old, step.value) then
            return true
        end
        local ok
        ok, why = write(step, step.value)
        if ok then
            stale[step.scope] = true
            local new = copy(held(step))
            if reset then
                step.value = new
            end
            journal[#journal + 1] = {
                place = step.place,
                scope = step.scope,
                path = step.path,
                key = step.key,
                old = old,
                new = new,
                flip = step.flip,
            }
        elseif step.soft then
            ok, why = true, nil
        end
        return ok
    end, function()
        if not why then
            done(#journal > 0 and "changed" or "same")
            return
        end
        -- Last one first, and on after a refusal, so as much as can be is put back.
        overFrames(#journal, function(i)
            local entry = journal[#journal + 1 - i]
            if not write(entry, entry.old) then
                back = false
            end
        end, function()
            done("refused")
        end)
    end)
end

local function busy()
    if running then
        say("still working on the last change. Try again in a moment.")
    end
    return running
end

local function sayRefused(label, why, back)
    local rest = back and "" or " Some other colors could not be put back; check them in DaylightUI's options."
    say(label .. ": not changed, because " .. why .. "." .. rest)
end

-- DaylightUI saves a change made in a fight at once, but redraws only after it. The page says so, at the
-- places it is about, until the fight ends; the event is listened to only for that long.
local waiting = {} -- "scope:setting" = true for each one changed in this fight; also "allBars"
local fight = CreateFrame("Frame")
fight:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_REGEN_ENABLED")
    waiting = {}
    API.RefreshOptions()
end)
-- place = the one the player had picked, if the change was about one.
local function noteFight(place, journal)
    if not InCombatLockdown() then
        return
    end
    if place then
        waiting[keyOf(place)] = true
    end
    for _, entry in ipairs(journal) do
        waiting[entry.scope .. ":" .. entry.path] = true
        if entry.place.mode then
            waiting[keyOf(entry.place)] = true
        end
    end
    fight:RegisterEvent("PLAYER_REGEN_ENABLED")
end

--- True while a change to this place, or to the color it follows, waits for the end of a fight.
function Places.Waiting(place)
    if next(waiting) == nil then
        return false
    elseif waiting["general:gradients.off"] or waiting[keyOf(place)] then
        return true
    elseif place.group then
        for _, member in ipairs(place.places) do
            if Places.Waiting(member) then
                return true
            end
        end
        return false
    end
    local mode = API.GetSetting(place.scope, place.mode)
    if mode == "accent" and waiting["general:accent"] then
        return true
    elseif place.bar and waiting["general:gradients.palette"] and Places.Current(place) == "none" then
        return true
    end
    local followed = place.follows and Places.Find(place.follows[mode])
    return followed ~= nil and Places.Waiting(followed)
end

-- Our own two tables, always as copies: what is read may be the saved table itself.
local function ours()
    return { before = copy(ns.Get("gradientBefore")) or {}, invert = copy(ns.Get("gradientInvert")) or {} }
end
local function keep(tables)
    ns.Set("gradientBefore", tables.before)
    ns.Set("gradientInvert", tables.invert)
end

-- The last change made here: { place, label, list = every step of it, journal = the ones that were
-- written, was = our two tables before it }.
local last

-- place = what the player changed (nil for a palette), label = its name in the chat lines. tables = our
-- two tables as they are to be after it, if they change. They are saved first, so that "None" knows the
-- way back even after a reload in the middle, and put back when the change is refused.
local function commit(place, label, list, tables)
    local was = ours()
    running = true -- already for our own tables: saving them refreshes the page too
    if tables then
        keep(tables)
    end
    run(list, function(result, journal, why, back)
        if result == "refused" then
            keep(was)
            sayRefused(label, why, back)
        elseif result == "changed" then
            last = { place = place, label = label, list = list, journal = journal, was = was }
            noteFight(place, journal)
        end
    end)
end

-- ---------------------------------------------------------------------------------------------
-- What a place had before
-- ---------------------------------------------------------------------------------------------

-- before[key] is a list of { path, value }: what those settings held before our first gradient went in.
-- No value = nothing was saved there. An entry with set is one the place does not need itself (gradient
-- borders, a frame that was told to follow the shared look); it is given back only while it still holds
-- what we set.
local function entryOf(list, path)
    for _, entry in ipairs(list) do
        if entry.path == path then
            return entry
        end
    end
end

local function note(list, scope, path, set)
    if not entryOf(list, path) then
        list[#list + 1] = { path = path, value = copy(API.GetSetting(scope, path)), set = set }
    end
end

-- Notes what a place has now, for the settings that list is about to change. While one of ours is in it,
-- what was noted before that one stays.
local function remember(before, place, list)
    local key, own = keyOf(place), colored(place) ~= nil
    if own and not before[key] then
        return -- ours, but nobody knows what was there: "None" gives DaylightUI's default
    end
    before[key] = own and before[key] or {}
    for _, step in ipairs(list) do
        note(before[key], step.scope, step.path)
    end
end

-- The steps that give a place back what it had, and forget it.
local function giveBack(before, place, out)
    local key = keyOf(place)
    local list, rows = before[key] or {}, rowsOf(place.scope, place.window)
    local function step(path, value)
        out[#out + 1] = { place = place, scope = place.scope, path = path, value = copy(value) }
    end
    -- First what hangs on the color mode: gradient borders are gray without a gradient accent.
    for _, entry in ipairs(list) do
        local holding = entry.set ~= nil and API.GetSetting(place.scope, entry.path) == entry.set
        if holding and usable(rows[entry.path]) then
            step(entry.path, entry.value)
        end
    end
    if not before[key] and place.also and usable(rows[place.also[1]]) then
        step(place.also[1])
    end
    local known = entryOf(list, place.mode)
    for _, base in ipairs(place.stops or {}) do
        local count = base .. ".count"
        local shown, need = API.GetSetting(place.scope, count) or 0, 0
        for i = 1, 5 do
            need = entryOf(list, base .. ".c" .. i) and i or need
        end
        if known and need > shown then
            step(count, need) -- DaylightUI hides the colors past the count
        end
        for i = known and need or shown, 1, -1 do
            local entry = entryOf(list, base .. ".c" .. i)
            if entry or not known then
                step(base .. ".c" .. i, entry and entry.value)
            end
        end
        local entry = entryOf(list, count)
        step(count, known and entry and entry.value)
    end
    for i = #(place.ends or {}), 1, -1 do
        local entry = entryOf(list, place.ends[i])
        step(place.ends[i], known and entry and entry.value)
    end
    -- A choice that is gone since (an accent of a removed AddOn) becomes DaylightUI's default.
    local mode = known and choiceOf(rows[place.mode], known.value) and known.value
    step(place.mode, mode or nil)
    before[key] = nil
end

-- The bar palette, which is no place: its key in gradientBefore, and whether it is one of ours now.
local PALETTE, PALETTE_KEY = "gradients.palette", "general:gradients.palette"
local function ourPalette()
    local now = API.GetSetting("general", PALETTE)
    for _, one in ipairs(ns.GradientData.palettes) do
        if one.id == now then
            return true
        end
    end
    return false
end

-- ---------------------------------------------------------------------------------------------
-- What the player can click
-- ---------------------------------------------------------------------------------------------

--- True while a place takes a gradient: false while its switch is off, or the borders' gradients are.
function Places.Takes(place)
    return not (Places.Gated(place) or (place.also and Places.Flat()))
end

--- Puts a gradient in a place, in the direction its Invert switch shows. Nil = "None": gives the place
--- back what it had before Lustre. Does nothing when it is so already.
function Places.Pick(place, gradient)
    if busy() or not Places.Takes(place) then
        return
    end
    local state, current = Places.Current(place)
    if state == (gradient and "ours" or "none") and current == gradient then
        return
    end
    local tables, list = ours(), {}
    local inverted = Places.Inverted(place)
    local stops = gradient and Places.StopsOf(gradient, inverted)
    for _, member in ipairs(place.places or { place }) do
        if gradient then
            local own = steps(member, stops, {})
            remember(tables.before, member, own)
            for _, step in ipairs(own) do
                list[#list + 1] = step
            end
            tables.invert[keyOf(member)] = inverted or nil
            if member.also then
                local path, value = member.also[1], member.also[2]
                local noted = tables.before[keyOf(member)]
                if noted and API.GetSetting(member.scope, path) ~= value then
                    note(noted, member.scope, path, value)
                end
                list[#list + 1] = { place = member, scope = member.scope, path = path, value = value }
            end
        elseif colored(member) then
            giveBack(tables.before, member, list)
        end
    end
    tables.invert[keyOf(place)] = inverted or nil
    commit(place, place.label, list, tables)
end

--- Turns the direction of a place's gradient. With none of ours in it, it is kept for the next one.
function Places.SetInverted(place, on)
    if busy() or not Places.Takes(place) then
        return
    end
    local tables, list = ours(), {}
    tables.invert[keyOf(place)] = on or nil
    for _, member in ipairs(place.places or { place }) do
        local gradient = colored(member)
        if gradient then
            tables.invert[keyOf(member)] = on or nil
            steps(member, Places.StopsOf(gradient, on), list)
        end
    end
    if #list == 0 then
        keep(tables)
        API.RefreshOptions()
        return
    end
    commit(place, place.label, list, tables)
end

--- Changes the settings that keep the player from seeing a gradient, as the button under the example
--- says. list = { { place = {}, scope, path, value, flip }, ... }; a step with shared = a place is given
--- back when that place goes back to what it had.
function Places.Fix(place, list)
    if busy() then
        return
    end
    local tables = ours()
    for _, step in ipairs(list) do
        if step.shared then
            local key = keyOf(step.shared)
            local before = tables.before
            if before[key] then
                note(before[key], step.scope, step.path, step.value)
            end
        end
    end
    commit(place, place.label, list, tables)
end

--- Makes one of our palettes DaylightUI's gradient palette, and notes the one that was there.
function Places.UsePalette(palette)
    if busy() then
        return
    end
    local tables = ours()
    if not ourPalette() then
        tables.before[PALETTE_KEY] = {}
        note(tables.before[PALETTE_KEY], "general", PALETTE)
    end
    commit(nil, palette.label, {
        { place = {}, scope = "general", path = PALETTE, value = palette.id },
    }, tables)
end

-- ---------------------------------------------------------------------------------------------
-- "Reset page"
-- ---------------------------------------------------------------------------------------------

-- The steps that give the bar palette back: what it was before ours, or DaylightUI's default.
local function palette(before)
    local entry = entryOf(before[PALETTE_KEY] or {}, PALETTE)
    local row = rowsOf("general")[PALETTE]
    local known = entry and choiceOf(row, entry.value) and entry.value
    before[PALETTE_KEY] = nil
    return { { place = {}, scope = "general", path = PALETTE, value = known or nil } }
end

-- DaylightUI's Undo drops a step that writes one setting twice. Only a count is: giveBack makes it longer first, to
-- reach the colors DaylightUI hides. Here it gets its last value at once, before the colors when it grows, else after
-- them. A color past both counts is not in use and stays hidden.
local function once(list)
    local count, out = {}, {}
    for _, step in ipairs(list) do
        count[step.path] = (count[step.path] or 0) + 1
    end
    local final = {}
    for i = #list, 1, -1 do
        final[list[i].path] = final[list[i].path] or list[i]
    end
    for _, step in ipairs(list) do
        local to = final[step.path]
        local grows = to and count[step.path] > 1 and to.value and to.value >= held(step)
        if grows or step == to then
            out[#out + 1] = to
            final[step.path] = nil -- it has its turn only once
        end
    end
    return out
end

-- Writes them, all or nothing. Answers why not, or nil.
local function giveNow(list)
    local done = {}
    for _, step in ipairs(list) do
        local old = copy(held(step))
        if step.value == nil or not same(old, step.value) then
            local ok, why = write(step, step.value)
            if ok then
                stale[step.scope] = true
                done[#done + 1] = { step = step, old = old }
            elseif why ~= WHY.hidden or not string.find(step.path, "%.c%d$") then
                for i = #done, 1, -1 do
                    write(done[i].step, done[i].old)
                end
                return why
            end
        end
    end
end

-- Gives every place with one of our gradients back what it had, and the bar palette. What DaylightUI refuses keeps its
-- gradient and our memory of it, and the chat names it.
local function giveAll()
    local tables, turned, journal, kept = ours(), {}, {}, {}
    local function give(place, key, why, make)
        local was = copy(tables.before[key])
        local list = why and {} or once(make())
        why = why or giveNow(list)
        if why then
            tables.before[key], turned[key] = was, tables.invert[key]
            kept[#kept + 1] = place.label .. " (" .. why .. ")"
            return
        end
        for _, step in ipairs(list) do
            journal[#journal + 1] = { place = place, scope = step.scope, path = step.path }
        end
    end
    local seen = {}
    for _, place in ipairs(all()) do
        local key = keyOf(place)
        if not seen[key] and colored(place) then
            seen[key] = true
            local off = not usable(rowsOf(place.scope, place.window)[place.mode])
            give(place, key, off and (place.needs and "first turn on " .. place.needs or WHY.disabled), function()
                local list = {}
                giveBack(tables.before, place, list)
                return list
            end)
        end
    end
    if ourPalette() then
        give({ label = "Bar palettes" }, PALETTE_KEY, nil, function()
            return palette(tables.before)
        end)
    end
    if #journal > 0 then
        ns.Set("gradientBefore", tables.before)
    end
    if next(tables.invert) ~= nil then
        ns.Set("gradientInvert", turned)
    end
    if kept[1] then
        say("not changed: " .. table.concat(kept, ", ") .. ".")
    end
    noteFight(nil, journal)
end

--- DaylightUI's "Reset page" on Color: every gradient of ours goes and what the player had before comes back, as
--- "None" does. Colors the player chose since stay, and so does the place under "Settings for". All at once, not over
--- frames: DaylightUI records what happens in this call as one step of its Undo.
function Places.Reset()
    if not Places.ready or busy() then
        return
    end
    forget(ALL)
    running = true
    local ran = false
    local function go()
        ran = true
        ns.Try(giveAll)
    end
    if type(ns.DUI.Batch) == "function" then -- an internal: a module then draws once for all of it
        ns.Try(ns.DUI.Batch, go)
    end
    if not ran then
        go()
    end
    settle()
    last = nil
    ns.PageKit.Refresh()
end
ns.ResetColors = Places.Reset

--- True while the last change can be taken back: nothing it set was changed since.
function Places.CanUndo()
    if not last or running then
        return false
    end
    local final = {} -- a list may set the same thing twice; the last one counts
    for _, step in ipairs(last.list) do
        final[step.scope .. "." .. step.path] = step
    end
    for _, step in pairs(final) do
        if not same(API.GetSetting(step.scope, step.path), step.value) then
            return false
        end
    end
    return true
end

-- What to turn on before the last change can be taken back, or nil. After a change all of its settings
-- could be written, so one that cannot was switched off since, such as the border glow.
local function blocked(journal)
    local read = {} -- each list of rows is read again once, not for every entry
    for _, entry in ipairs(journal) do
        local place = entry.place
        local key = entry.scope .. ":" .. (place.window or "")
        if place.mode and not read[key] then
            read[key] = rowsOf(entry.scope, place.window, true)
        end
        local flat = entry.path == "gradientBorder" and Places.Flat()
        if flat then
            return "Gradients (Look, Gradients)"
        elseif place.mode and not usable(read[key][place.mode]) then
            return place.needs or place.label
        end
    end
end

--- Takes the last change back, one step only. All or nothing too: when it cannot be done now, the step
--- is kept for another try.
function Places.Undo()
    if busy() then
        return
    end
    if not Places.CanUndo() then
        say("nothing to undo, or those settings were changed since.")
        return
    end
    local needs = blocked(last.journal)
    if needs then
        say("nothing undone yet. First turn on " .. needs .. " in DaylightUI's options, then click Undo again.")
        return
    end
    local place, label, list, was = last.place, last.label, {}, last.was
    for i = #last.journal, 1, -1 do
        local entry = last.journal[i]
        list[#list + 1] =
            { place = entry.place, scope = entry.scope, path = entry.path, value = entry.old, flip = entry.flip }
    end
    run(list, function(result, journal, why, back)
        if result == "refused" then
            sayRefused("Undo of " .. label, why, back)
        else
            last = nil
            keep(was)
            noteFight(place, journal)
        end
    end)
end

-- ---------------------------------------------------------------------------------------------
-- Many settings at once (Presets/Presets.lua)
-- ---------------------------------------------------------------------------------------------

--- True while a change is being written.
function Places.Busy()
    return running
end

-- The steps for what a whole look wants in a place: { gradient = one of ours, invert }, { mode = a choice of
-- DaylightUI's, stops = its colors (stops2 = those of its second set, when they differ) or color = its one color,
-- more = { setting = value } for the others that color it }, or nil for DaylightUI's default.
local function wanted(place, value)
    if value and value.gradient then
        return steps(place, Places.StopsOf(value.gradient, value.invert), {})
    elseif value and value.stops then
        return steps(place, value.stops, {}, value.stops2)
    end
    local out = { { place = place, scope = place.scope, path = place.mode, value = value and value.mode } }
    if value and value.color and place.one then
        out[2] = { place = place, scope = place.scope, path = place.one, value = copy(value.color) }
    end
    -- In the place's own order. One that this DaylightUI does not have must not refuse the whole look.
    for _, path in ipairs(value and value.more and place.more and place.more[value.mode] or {}) do
        if value.more[path] ~= nil then
            out[#out + 1] =
                { place = place, scope = place.scope, path = path, value = copy(value.more[path]), soft = true }
        end
    end
    return out
end

--- Whether a place holds that now. default = the mode that counts for nil.
function Places.Holds(place, value, default)
    for _, step in ipairs(wanted(place, value or { mode = default })) do
        if not same(held(step), step.value) then
            return false
        end
    end
    return true
end

-- The colors in one of a place's sets.
local function stopsIn(place, base)
    local out = {}
    for i = 1, API.GetSetting(place.scope, base .. ".count") or 0 do
        out[i] = copy(API.GetSetting(place.scope, base .. ".c" .. i))
    end
    return out
end

local function sameStops(a, b)
    for i = 1, math.max(#a, #b) do
        if not same(a[i], b[i]) then
            return false
        end
    end
    return true
end

--- What a place has now, in the same form; its stops and its colors only where its mode uses them.
function Places.Now(place)
    local gradient, inverted = colored(place)
    if gradient then
        return { gradient = gradient, invert = inverted or nil }
    end
    local out = { mode = API.GetSetting(place.scope, place.mode) }
    local bases = place.stops or {}
    if bases[1] and out.mode == modeValue(place) then
        out.stops = stopsIn(place, bases[1])
        local second = bases[2] and stopsIn(place, bases[2])
        out.stops2 = second and second[1] and not sameStops(out.stops, second) and second or nil
    elseif place.one and out.mode == "custom" then
        out.color = copy(API.GetSetting(place.scope, place.one))
    end
    for _, path in ipairs(place.more and place.more[out.mode] or {}) do
        out.more = out.more or {}
        out.more[path] = copy(API.GetSetting(place.scope, path))
    end
    return out
end

--- Whether DaylightUI would take that for a place now, and the row that says no.
function Places.CanTake(place, value)
    local row = rowsOf(place.scope, place.window)[place.mode]
    if not usable(row) then
        return false, row
    elseif value and (value.gradient or value.stops) then
        return listed(place), row
    end
    return value == nil or choiceOf(row, value.mode) ~= nil, row
end

--- Writes many settings as one change, all or nothing. Only from a click. o:
---   first, last  steps before and after the gradients: { place = {}, scope, path, value }, with key = a setting of
---                ours and absent = what counts when nothing is saved there; soft = true: it may be refused
---   picks        { { place, value = as for Places.Holds }, ... }
---   restore      what done got as was, to put that back too
--- done(result, journal, why, back, was): the first four as for run above. was[a place's key] = what our two tables had
--- for it, { before = a list or false, invert = true or false }. Answers false when another change is on its way.
function Places.Apply(o, done)
    if running then
        return false
    end
    local tables, kept, was, list = ours(), ours(), {}, {}
    for _, step in ipairs(o.first or {}) do
        list[#list + 1] = step
    end
    for _, pick in ipairs(o.picks or {}) do
        local place, value = pick.place, pick.value
        local own, key = wanted(place, value), keyOf(place)
        was[key] = { before = copy(tables.before[key]) or false, invert = tables.invert[key] == true }
        if value and value.gradient then
            remember(tables.before, place, own)
            tables.invert[key] = value.invert or nil
        end
        for _, step in ipairs(own) do
            list[#list + 1] = step
        end
    end
    for _, step in ipairs(o.last or {}) do
        list[#list + 1] = step
    end
    for key, old in pairs(o.restore or {}) do
        tables.before[key], tables.invert[key] = copy(old.before) or nil, old.invert or nil
    end
    local touched = next(was) ~= nil or next(o.restore or {}) ~= nil
    running = true
    if touched then
        keep(tables)
    end
    run(list, function(result, journal, why, back)
        if result == "refused" then
            if touched then
                keep(kept)
            end
        elseif result == "changed" then
            last = nil -- the Color page's Undo would put back colors from before this
            noteFight(nil, journal)
        end
        done(result, journal, why, back, was)
    end)
    return true
end
