-- For scripts/thanks-card-sheet.ts: runs Sundry's real thank-you card on the stubs of the specs, once for each state,
-- and prints what lies where, from behind to the front, in units from the card's upper left corner, y down.
--   luajit scripts/thanks-card-sheet.lua [size]     1 = 100%; without it the card's usual size
-- card, title, width, height
-- part, name, left, top, right, foot, red, green, blue, strength, strength at the right, file or -
-- star, x, y, size, delay, red, green, blue
-- text, left, top, right, size, red, green, blue, words
_G.Harness = dofile("tests/lib/harness.lua")
local Boot = dofile("tests/Sundry/boot.lua")

local SIZES = { small = 12, body = 13, head = 15 } -- DaylightUI's
-- DaylightUI's own text colors and the game's class colors: the stubs have others.
local INK = {
    TITLE = { 1, 1, 1 },
    VALUE = { 1, 1, 1 },
    TEXT = { 0.949, 0.933, 0.902 },
    LABEL = { 0.76, 0.71, 0.62 },
}
local CLASS = {
    MAGE = { 0.25, 0.78, 0.92 },
    PRIEST = { 1, 1, 1 },
    DRUID = { 1, 0.49, 0.04 },
    PALADIN = { 0.96, 0.55, 0.73 },
    WARLOCK = { 0.53, 0.53, 0.93 },
}
local NAMES = { [1459] = "Arcane Intellect", [1243] = "Power Word: Fortitude", [1126] = "Mark of the Wild" }

local EMOTE, WHISPER, BACK = { thanksEmote = true }, { thanksWhisper = true }, { thanksBuff = true }
local ALL = { thanksEmote = true, thanksWhisper = true, thanksBuff = true }
local LONG = "Thank you so much for the {buff}, {name}! May your bags never fill up."

-- Presses the secure button as the game does, and lets the game answer that the spell went out.
local function pressBack(game)
    local key = game.key()
    game.session:script(key, "PreClick", "LeftButton")
    game.session:fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 1243)
    game.session:script(key, "PostClick", "LeftButton")
end
local function click(game)
    game.session:script(game.card, "OnClick", "LeftButton")
end
local function wait(game)
    game.pass(4)
end

-- title, settings, who and the buff, what happens then
local STATES = {
    { "No way is on", {} },
    { "Emote: before the click", EMOTE },
    { "Emote: after it", EMOTE, nil, click },
    { "Whisper: before it goes out", WHISPER },
    { "Whisper: after it", WHISPER, nil, wait },
    {
        "Whisper: the game gave no answer",
        WHISPER,
        { silent = true },
        function(game)
            game.pass(7.5)
        end,
    },
    { "Buff back: the icon", BACK, { class = "DRUID", buff = 1126 } },
    {
        "Buff back: the mouse on it",
        BACK,
        { class = "DRUID", buff = 1126 },
        function(game)
            game.session:script(game.key(), "OnEnter")
        end,
    },
    { "Buff back: after the click", BACK, { class = "DRUID", buff = 1126 }, pressBack },
    { "All three: as it comes, with the sparkle", ALL, { sparkle = true } },
    { "All three: the whisper went out", ALL, nil, wait },
    {
        "All three: then the mouse on the card",
        ALL,
        nil,
        function(game)
            wait(game)
            game.session:script(game.card, "OnEnter")
        end,
    },
    {
        "All three: after both clicks",
        ALL,
        nil,
        function(game)
            wait(game)
            click(game)
            pressBack(game)
        end,
    },
    { "All three: class not known", ALL, { class = false } },
    { "Out of sight: the class icon", EMOTE, { class = "WARLOCK", gone = true } },
    { "Out of sight, class not known", EMOTE, { class = false, gone = true } },
    { "Long names, all three", ALL, { name = "Wommowammowm", buff = "Greater Blessing of Sanctuary and Salvation" } },
    {
        "Long names, a long whisper",
        { thanksWhisper = true, thanksBuff = true, thanksMessages = LONG },
        {
            name = "Wommowammowm",
            buff = "Greater Blessing of Sanctuary and Salvation",
        },
        wait,
    },
    { "The example on the page", ALL, { sample = true } },
}

local function start(saved, who)
    local settings = { thanks = true, thanksSize = tonumber(arg[1]) }
    for key, value in pairs(saved) do
        settings[key] = value
    end
    local class = who.class
    if class == nil then
        class = "MAGE"
    end
    local me = { guid = "me", name = "Yourself", class = "PRIEST" }
    local them = { guid = "them", name = who.name or "Ellavine", class = class or nil }
    local units, buffs, at, waiting = { player = me, nameplate1 = them }, {}, 1000, {}
    local game
    game = Boot.start(_G.Harness, {
        saved = settings,
        install = function(made)
            local env = made.session.env
            local function later(seconds, fn)
                local timer = { at = at + seconds, fn = fn }
                function timer.Cancel()
                    timer.off = true
                end
                function timer.IsCancelled()
                    return timer.off == true
                end
                waiting[#waiting + 1] = timer
                return timer
            end
            local function of(field)
                return function(token)
                    return units[token] and units[token][field]
                end
            end
            local function no()
                return false
            end
            env.C_Timer = { NewTimer = later, After = later }
            env.GetTime = function()
                return at
            end
            env.time = env.GetTime
            env.UNKNOWNOBJECT = "Unknown"
            env.UnitGUID, env.UnitName = of("guid"), of("name")
            env.UnitClass = function(token)
                local one = of("class")(token)
                return one, one, 1
            end
            env.UnitIsPlayer = function(token)
                return units[token] ~= nil
            end
            env.UnitIsUnit = function(a, b)
                return units[a] == units[b]
            end
            env.UnitCanAssist = function()
                return true
            end
            for _, name in ipairs({ "UnitInParty", "UnitInRaid", "UnitIsAFK", "UnitIsDeadOrGhost", "IsInRaid" }) do
                env[name] = no
            end
            env.IsInInstance, env.GetCVarBool = no, no
            env.UnitTokenFromGUID = function(guid)
                for token, one in pairs(units) do
                    if one.guid == guid then
                        return token
                    end
                end
            end
            env.SetPortraitTexture = function(texture)
                texture:SetTexture("portrait")
            end
            env.C_Secrets = { ShouldAurasBeSecret = no }
            env.C_UnitAuras = {
                GetAuraDataByIndex = function(_, i)
                    return buffs[i]
                end,
                GetAuraDataBySpellName = function() end,
            }
            env.C_Spell = {
                GetSpellName = function(id)
                    return NAMES[id]
                end,
                GetSpellTexture = function(id)
                    return id
                end,
            }
            env.C_SpellBook = {
                IsSpellKnown = function(id)
                    return id == 1243
                end,
                FindSpellBookSlotForSpell = function() end,
            }
            env.C_ChatInfo = {
                InChatMessagingLockdown = no,
                SendChatMessage = function(text)
                    if not who.silent then
                        made.session:fire("CHAT_MSG_WHISPER_INFORM", text)
                    end
                end,
                PerformEmote = function()
                    return true
                end,
            }
            local API = made.dui.API
            API.Colors = function()
                return INK
            end
            API.ClassColor = function(token)
                return unpack(CLASS[token])
            end
            local Text = API.Text
            API.Text = function(parent, size, justify)
                local text = Text(parent, size, justify)
                text.size = SIZES[size]
                return text
            end
        end,
    })
    function game.pass(seconds)
        local till = at + seconds
        while true do
            local first
            for i, timer in ipairs(waiting) do
                if timer.at <= till and (not first or timer.at < waiting[first].at) then
                    first = i
                end
            end
            if not first then
                break
            end
            local timer = table.remove(waiting, first)
            at = math.max(at, timer.at)
            if not timer.off then
                timer.fn(timer)
            end
        end
        at = till
    end
    function game.frame(test)
        for _, frame in ipairs(game.session.world.frames) do
            if test(frame) then
                return frame
            end
        end
    end
    function game.key()
        return assert(
            game.frame(function(frame)
                return frame._template == "SecureActionButtonTemplate" and frame:IsShown()
            end),
            "no button for the buff back"
        )
    end
    game.pass(10)
    game.card = game.frame(function(frame)
        return frame.stars ~= nil
    end)
    if who.sample then
        game.ns.Thanks.Card.Sample()
    else
        local buff = who.buff or 1459
        buffs[1] = {
            auraInstanceID = 1,
            sourceUnit = "nameplate1",
            name = NAMES[buff] or buff,
            icon = NAMES[buff] and buff or 1,
            duration = 1800,
            expirationTime = at + 1800,
        }
        if who.gone then -- they leave between the look at the buff and the picture
            game.ns.Thanks.UnitOf = function() end
        end
        game.session:fire("UNIT_AURA", "player", { isFullUpdate = false })
        game.pass(0)
    end
    return game
end

local function say(...)
    io.write(table.concat({ ... }, "\t"), "\n")
end

for _, state in ipairs(STATES) do
    local title, saved, who, act = unpack(state, 1, 4)
    who = who or {}
    local game = start(saved, who)
    if act then
        act(game)
    end
    local errors = game.session:errors()
    assert(#errors == 0, errors[1])
    local card = game.card
    assert(card:IsShown(), title .. ": the card does not show")
    say("card", title, card:GetWidth(), card:GetHeight())

    -- Left, top, right, foot of a region on the card.
    local function rect(region)
        if region == card then
            return 0, 0, card:GetWidth(), card:GetHeight()
        end
        local x0, y0, x1, y1, cx, cy
        for _, p in ipairs(region._points) do
            local point, on, to, x, y = unpack(p, 1, 5)
            if point == "ALL" then
                return rect(on)
            end
            local l, t, r, f = rect(on)
            local ax = (to:find("LEFT") and l or to:find("RIGHT") and r or (l + r) / 2) + (x or 0)
            local ay = (to:find("TOP") and t or to:find("BOTTOM") and f or (t + f) / 2) - (y or 0)
            x0 = point:find("LEFT") and ax or x0
            x1 = point:find("RIGHT") and ax or x1
            y0 = point:find("TOP") and ay or y0
            y1 = point:find("BOTTOM") and ay or y1
            cx, cy = ax, ay
        end
        local w, h = region._width or 0, region._height or region.size or 0
        x0 = x0 or x1 and x1 - w or cx - w / 2
        y0 = y0 or y1 and y1 - h or cy - h / 2
        return x0, y0, x1 or x0 + w, y1 or y0 + h
    end
    local function part(name)
        local region = card[name]
        if not region:IsShown() then
            return
        end
        local x0, y0, x1, y1 = rect(region)
        local c = region._color or region._vertex or { 1, 1, 1, 1 }
        local fade = c[4] or 1
        if region._gradient then
            c = region._gradient[2]
            fade = region._gradient[3][4]
        end
        local file = region:GetAtlas() or region:GetTexture() or "-"
        say("part", name, x0, y0, x1, y1, c[1], c[2], c[3], c[4] or 1, fade, tostring(file))
    end
    for _, name in ipairs({ "shine", "light", "rim", "face", "icon", "back", "ring", "backLight" }) do
        part(name)
    end
    for _, text in ipairs({ card.name, card.buff, card.words }) do
        if text:IsShown() then
            local x0, y0, x1 = rect(text)
            local c = text._textColor
            say("text", x0, y0, x1, text.size * (text._textScale or 1), c[1], c[2], c[3], text:GetText())
        end
    end
    for _, star in ipairs(who.sparkle and card.stars or {}) do
        local x0, y0, x1, y1 = rect(star)
        local c = star._vertex
        local delay = star.run._animations[1]._delay
        say("star", (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, delay, c[1], c[2], c[3])
    end
end
