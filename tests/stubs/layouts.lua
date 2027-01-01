-- DaylightUI's mover code and saved spots, as far as a Full preset touches them (addons/Lustre/Presets/Layout.lua), on
-- top of tests/stubs/presets.lua. Our own code; DaylightUI 3.5.3 was only read.
--   local L = dofile("tests/stubs/layouts.lua")
--   local t = L.boot(Harness, opts)   opts as for P.boot, and layout = what an earlier boot saved
--   t.positions, t.general            what DaylightUI saved: { x, y, at, ax, ay } by key; frameScales, frameAnchors, ...
--   t.move(key, x, y, at, ax, ay)     the player moved a frame
--   t.spots()                         every saved spot, size and corner as one text
--   t.state()                         spots, sizes and our own settings of a layout: to compare before and after
--   t.set(scope, path, value)         the player changes a setting of DaylightUI
--   t.full(name)                      saves a Full preset; t.use(id, true) uses one with its layout
--   t.again()                         the same player after /reload
--   t.switchProfile()                 another profile, empty
local P = dofile("tests/stubs/presets.lua")
local L = { P = P }

local copy = P.copy
local SIGN = {
    CENTER = { 0, 0 },
    TOP = { 0, 1 },
    BOTTOM = { 0, -1 },
    LEFT = { -1, 0 },
    RIGHT = { 1, 0 },
    TOPLEFT = { -1, 1 },
    TOPRIGHT = { 1, 1 },
    BOTTOMLEFT = { -1, -1 },
    BOTTOMRIGHT = { 1, -1 },
}

local FRAMES = {
    { "unitframes.player", "Player" },
    { "unitframes.raid", "Raid" },
    { "unitframes.swing", "Swing Timer" },
    { "chat", "Chat" },
    { "game.loot", "Loot window", proxy = true },
    { "plugin.Other.thing", "Somebody else's" },
}

local function text(value)
    if type(value) ~= "table" then
        return tostring(value)
    end
    local keys, out = {}, {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    table.sort(keys, function(a, b)
        return tostring(a) < tostring(b)
    end)
    for i, key in ipairs(keys) do
        out[i] = tostring(key) .. "=" .. text(value[key])
    end
    return "{" .. table.concat(out, " ") .. "}"
end
L.text = text

local function rows(dui, state)
    local fake = dui.fake
    local units = fake.modules.UnitFrames.db
    for key, value in
        pairs(state.units or {
            raid = { width = 80, height = 40, ownSpot = false },
            swing = { attach = true, inCast = false, width = 200 },
            player = { width = 220 },
        })
    do
        units[key] = units[key] or {}
        for name, one in pairs(value) do
            units[key][name] = one
        end
    end
    fake.addScope("Chat", copy(state.chat) or { matchInfo = false, width = 400, height = 200 })
    local function row(scope, path, kind, more)
        local one = { path = path, type = kind, min = 0.5, max = 1000 }
        for key, value in pairs(more or {}) do
            one[key] = value
        end
        fake.addRow(scope, one)
    end
    row("general", "scale", "slider", { default = 1 })
    row("UnitFrames", "player.width", "slider")
    row("UnitFrames", "raid.width", "slider")
    row("UnitFrames", "raid.height", "slider")
    row("UnitFrames", "swing.attach", "toggle", {
        invert = true,
        disabled = function(get)
            return get("swing.inCast") == true
        end,
    })
    row("UnitFrames", "swing.inCast", "toggle")
    row("UnitFrames", "swing.width", "slider", {
        disabled = function(get)
            return get("swing.attach") == true or get("swing.inCast") == true
        end,
    })
    local function matched(get)
        return get("matchInfo") == true
    end
    row("Chat", "matchInfo", "toggle")
    row("Chat", "width", "slider", { disabled = matched })
    row("Chat", "height", "slider", { disabled = matched })
end

local function install(state)
    return function(dui, session)
        local env, fake = session.env, dui.fake
        rows(dui, state)
        -- For the clock, the zone and the frame rate on the Info Bar.
        env.GetZoneText = env.GetZoneText or function()
            return "Westfall"
        end
        env.GetFramerate = env.GetFramerate or function()
            return 60
        end
        env.GetSubZoneText = env.GetSubZoneText or function()
            return ""
        end
        env.GetNetStats = env.GetNetStats or function()
            return 0, 0, 20, 30
        end
        env.C_DateAndTime = env.C_DateAndTime
            or {
                GetSecondsUntilDailyReset = function()
                    return 3600
                end,
                IsDayTime = function()
                    return true
                end,
                GetCurrentCalendarTime = function()
                    return { year = 2027, month = 1, monthDay = 1, weekday = 6, hour = 12, minute = 0 }
                end,
            }
        env.C_PvP = env.C_PvP or {
            GetZonePVPInfo = function() end,
        }
        env.C_Map = env.C_Map or {}
        env.C_Map.GetBestMapForUnit = env.C_Map.GetBestMapForUnit or function() end
        env.C_Calendar = env.C_Calendar
            or {
                GetNumPendingInvites = function()
                    return 0
                end,
            }
        env.C_Texture = env.C_Texture or {}
        env.C_Texture.GetAtlasInfo = env.C_Texture.GetAtlasInfo or function() end
        env.GetServerTime = env.GetServerTime or function()
            return 620
        end
        env.GetGameTime = env.GetGameTime or function()
            return 12, 0
        end
        local general = fake.general
        general.scale = general.scale or 1
        for _, name in ipairs({ "frameScales", "frameAnchors", "frameLocks" }) do
            general[name] = copy(state[name]) or general[name]
        end
        local profile = { positions = copy(state.positions) or {}, general = general }
        state.profile = profile
        dui.DB = {
            Positions = function()
                return state.profile.positions
            end,
            General = function()
                return state.profile.general
            end,
            Keep = function() end,
        }
        local function valid(pos)
            return type(pos) == "table" and type(pos[1]) == "number" and type(pos[2]) == "number"
        end
        local M = dui.Movers
        M.Valid = valid
        M.Width = function()
            return env.UIParent:GetWidth()
        end
        M.Locked = function(key)
            return (state.profile.general.frameLocks or {})[key] == true
        end
        M.Scalable = function(key)
            local mover = fake.movers[key]
            return mover ~= nil and not mover.proxy
        end
        M.DefaultSpot = function(key)
            local mover = fake.movers[key]
            if mover.proxy or mover.suspended then
                return nil
            end
            return "CENTER", 0, 0, 0, 0
        end
        M.Apply = function(key)
            assert(fake.movers[key], "Apply of a mover that is not registered")
            state.applied[#state.applied + 1] = key
            fake.placeMover(key)
        end
        state.applied = {}

        local place = fake.placeMover
        fake.placeMover = function(key)
            dui.AfterCombat(function()
                local mover, pos = fake.movers[key], state.profile.positions[key]
                if mover.proxy then
                    return
                end
                mover.at = valid(pos)
                        and (pos.at and { pos.at, env.UIParent, "CENTER", pos.ax, pos.ay } or {
                            "CENTER",
                            env.UIParent,
                            "CENTER",
                            pos[1],
                            pos[2],
                        })
                    or nil
                mover.size = (state.profile.general.frameScales or {})[key] or 1
                place(key)
            end, "mover:" .. key)
        end
        -- What DaylightUI saves when it is asked: where the frame stands now, in a fight too.
        fake.moverChanged = function(what, mover)
            local positions, all = state.profile.positions, state.profile.general
            local pos = positions[mover.key]
            if what == "reset" then
                positions[mover.key] = nil
                if all.frameScales then
                    all.frameScales[mover.key] = nil
                end
            elseif what == "scale" then
                all.frameScales = all.frameScales or {}
                all.frameScales[mover.key] = mover.size
            elseif pos then
                local frame = mover.frame
                local k = frame:GetEffectiveScale() / env.UIParent:GetEffectiveScale()
                local x, y = frame:GetCenter()
                if x then
                    x, y = x * k - env.UIParent:GetWidth() / 2, y * k - env.UIParent:GetHeight() / 2
                    pos[1], pos[2] = x, y
                    local sign = pos.at and SIGN[pos.at]
                    if sign then
                        pos.ax = x + sign[1] * frame:GetWidth() * k / 2
                        pos.ay = y + sign[2] * frame:GetHeight() * k / 2
                    end
                end
            end
        end
        for _, one in ipairs(FRAMES) do
            local frame = env.CreateFrame("Frame", nil, env.UIParent)
            frame:SetSize(100, 50)
            fake.movers[one[1]] = {
                frame = frame,
                key = one[1],
                label = one[2],
                proxy = one.proxy,
                default = { "CENTER", env.UIParent, "CENTER", 0, 0 },
                size = 1,
                placed = 0,
                saves = 0,
                resets = 0,
            }
            fake.placeMover(one[1])
        end
        if state.before then
            state.before(dui, session)
        end
    end
end

function L.boot(Harness, opts)
    opts = opts or {}
    local state = copy(opts.layout or {})
    state.before = opts.before
    local boot = {}
    for key, value in pairs(opts) do
        boot[key] = value
    end
    boot.before, boot.layout = install(state), nil
    local t = P.boot(Harness, boot)
    local fake = t.dui.fake
    t.saved = state
    t.positions, t.general = state.profile.positions, state.profile.general
    function t.move(key, x, y, at, ax, ay)
        state.profile.positions[key] = { x, y, at = at, ax = ax, ay = ay }
        fake.placeMover(key)
        t.session:flush(20)
    end
    function t.set(scope, path, value)
        fake.playerSets(scope, path, value)
        t.session:flush(20)
    end
    function t.ours(key, value)
        t.ns.Set(key, value)
        t.session:flush(20)
    end
    function t.spots()
        local all = {}
        for key, pos in pairs(state.profile.positions) do
            all[key] = {}
            for name, value in pairs(pos) do
                all[key][name] = type(value) == "number" and math.floor(value * 10 + 0.5) / 10 or value
            end
        end
        return text(all) .. text(t.general.frameScales or {}) .. text(t.general.frameAnchors or {})
    end
    function t.state()
        local out = { t.spots() }
        for _, scope in ipairs({ "general", "UnitFrames", "Chat" }) do
            for _, row in ipairs(t.dui.API.SettingRows(scope)) do
                if t.ns.LayoutRules.Takes(scope, row.path) then
                    out[#out + 1] = scope .. ":" .. row.path .. "=" .. text(row.value)
                end
            end
        end
        for _, key in ipairs(t.ns.LayoutRules.ORDER) do
            out[#out + 1] = key .. "=" .. text(t.ns.Get(key))
        end
        for bar, key in pairs(t.ns.LayoutRules.MINE) do
            out[#out + 1] = bar .. " wish=" .. tostring(t.ns.Get(key) == true)
        end
        table.sort(out)
        return table.concat(out, "\n")
    end
    function t.full(name)
        local look = assert(t.ns.Presets.Save({ name = name, full = true }))
        t.session:flush(20)
        return look
    end
    function t.start(id, full)
        return t.ns.Presets.Use((assert(t.ns.Presets.Find(id), "no look " .. id)), nil, full)
    end
    function t.use(id, full)
        local started = t.start(id, full)
        t.session:flush(400)
        return started
    end
    function t.errors()
        return table.concat(t.session.world.errors, "\n")
    end
    function t.again(changes)
        local db = fake.modules.UnitFrames.db
        local layout = {
            positions = copy(t.positions),
            units = copy({ raid = db.raid, swing = db.swing, player = { width = db.player.width } }),
            chat = copy(fake.modules.Chat.db),
            frameScales = copy(t.general.frameScales),
            frameAnchors = copy(t.general.frameAnchors),
            frameLocks = copy(t.general.frameLocks),
        }
        local nextOpts = copy(opts)
        nextOpts.before = opts.before
        nextOpts.layout = layout
        nextOpts.general = copy(fake.general)
        nextOpts.lustre = copy(fake.saved.Lustre)
        nextOpts.units = copy(db)
        nextOpts.panel = copy(fake.modules.InfoPanel.db)
        nextOpts.plates = copy(fake.modules.Nameplates.db)
        nextOpts.db = copy(t.env.LustrePresetsDB)
        for key, value in pairs(changes or {}) do
            nextOpts[key] = value
        end
        return L.boot(Harness, nextOpts)
    end
    function t.switchProfile()
        state.profile = { positions = {}, general = {} }
    end
    return t
end

return L
