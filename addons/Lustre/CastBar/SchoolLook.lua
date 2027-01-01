-- Look by school (docs/plan/cast-schools.md, ADR-0182): your own cast bar in the colors of the spell's school, with
-- that school's decoration on it. Schools.lua says which school a cast is, SchoolArt.lua draws the
-- decoration.
--
--   ns.SchoolLook.Colors(school, look)   the colors now: of the bar's fill, left to right, and of the decoration
--   ns.SchoolLook.Own(school)            ours for it, whatever was picked: .fill and .art
--   ns.SchoolLook.Schools()              Schools.LIST with the schools of your class first, and how many those are
--   ns.SchoolLook.Warlock()              whether Fel fire is for you
--   ns.SchoolLook.Play(school)           the page's example casts a spell of that school, from the start
--   ns.SchoolLook.Playing()              that school, and a number that grows with each Play
--   ns.SchoolLook.Spell(school, turn)    { text, icon, look, channel }: a spell of it that your class casts
--   ns.SchoolLook.Sample(bar)            dresses a copy of the bar: .Show(school, spell, slope, again),
--                                        .Step(elapsed, share), .Hide()
--   ns.SchoolLook.Apply()                works out again what runs
--
-- We paint after DaylightUI and do not claim the fill (`owns`): a claim counts for every cast bar, also the target's,
-- and DaylightUI then no longer shows an interrupted cast in its own color. Each of its paints starts with its own
-- colors, so what we do not paint is DaylightUI's again, and API.Off brings all of it back.
--
-- It paints at many events of one cast (a key pressed during it, a delay, a layout), so a paint of the same cast never
-- starts the decoration again. Between paints only `tick` runs, while a decoration is seen. It makes nothing new.
local _, ns = ...
if not ns.me or not ns.CastBar or not ns.CastSchools or not ns.CastArt then
    return
end

local API, me, DUI = ns.API, ns.me, ns.DUI
local Tints, Schools, CastBar = ns.Tints, ns.CastSchools, ns.CastBar
local Look = {}
ns.SchoolLook = Look

local UNITS = "UnitFrames"
local OURS = "school" -- the word for our own colors
-- Above the holder of API.Attach: over Lustre's borders (up to 10), under a larger spell icon (12). The decoration
-- takes this level and the next.
local ABOVE = 10
-- Above the bar's fill: what crosses the front of the bar. DaylightUI has the latency zone one above the fill, a
-- channel's ticks two above it, in a higher layer than ours, and the words and the icon three above it.
local BELOW_WORDS = 2
-- The pattern in the fill, among the layers that DaylightUI keeps there: it takes 1 to 4 and 7, Finishes.lua has 5.
local SUBLEVEL = 6
local ICON = 6 -- units: the fill begins at least this much further in when a spell icon stands before it
local DIM = 0.55 -- DaylightUI's gradient of one color starts this dark
local RESTART = 0.05 -- a channel without an id that is so much less far than before is another one

local function get(key)
    return ns.Get("castSchool." .. key)
end

local function number(value)
    return type(value) == "number" and not issecretvalue(value) and value or nil
end

-- ---------------------------------------------------------------------------------------------
-- The colors
-- ---------------------------------------------------------------------------------------------

-- The decoration takes all colors. The fill runs from the darkest to the middle one: white words stand on it.
local function pair(stops)
    local r, g, b = Tints.At(stops, 0.5)
    if #stops == 2 then
        r, g, b = (stops[1][1] + stops[2][1]) / 2, (stops[1][2] + stops[2][2]) / 2, (stops[1][3] + stops[2][3]) / 2
    end
    local fill = { stops[#stops], { r, g, b } }
    return { art = stops, fill = fill, turned = { fill[2], fill[1] } }
end

local OWN = {
    lightning = pair({ { 0.9, 0.97, 1 }, { 0.44, 0.77, 1 }, { 0.15, 0.33, 0.82 } }),
    fel = pair({ { 0.86, 1, 0.42 }, { 0.36, 0.9, 0.16 }, { 0.04, 0.42, 0.1 } }),
}
for _, school in ipairs(Schools.LIST) do
    OWN[school.id] = pair(school.stops)
end

local function class()
    local token = select(2, UnitClass("player"))
    return not issecretvalue(token) and token or nil
end

function Look.Warlock()
    return class() == "WARLOCK"
end

-- Our own colors for it: .fill, .turned (the other way round) and .art.
function Look.Own(school, look)
    if school == "fire" and get("fel") == true and Look.Warlock() then
        return OWN.fel
    end
    return OWN[look] or OWN[school]
end

function Look.Colors(school, look)
    local word, inverted = Tints.Split(get(school .. ".color"))
    local stops = word ~= OURS and Tints.Stops(word)
    if stops then
        stops = inverted and Tints.Reversed(stops) or stops
        return stops, stops
    end
    local own = Look.Own(school, look)
    return inverted and own.turned or own.fill, own.art
end

-- DaylightUI remembers what it worked out for a table of colors by the table itself, so the last one is used again.
local config, configOf = nil, nil
local function configFor(stops)
    if not configOf or not Tints.Same(stops, configOf) then
        config, configOf = { count = math.max(2, #stops) }, stops
        for i = 1, config.count do
            config["c" .. i] = stops[i] or stops[#stops]
        end
    end
    return config
end

local function paintFill(bar, stops)
    local Style, Gradients, CB = DUI.Style, DUI.Gradients, ns.Internal(UNITS, "CastBar")
    if type(Gradients) == "table" and type(Gradients.PaintStops) == "function" and type(Style) == "table" then
        -- As DaylightUI does for a spell that the player gave a color.
        if type(Style.SetBarGradient) == "function" then
            Style.SetBarGradient(bar.bar, false)
        end
        if type(Style.ClearBarStops) == "function" then
            Style.ClearBarStops(bar.bar)
        end
        if CB and type(CB.PaintHiddenClass) == "function" then
            CB.PaintHiddenClass(bar)
        end
        Gradients.PaintStops(bar.bar, configFor(stops))
        return
    end
    local texture = bar.bar:GetStatusBarTexture()
    if texture then
        Tints.Paint(texture, stops)
    end
end

-- The color the player picked in DaylightUI for this one spell, as colors for the decoration.
local picked = { { 0, 0, 0 }, { 0, 0, 0 } }
local function pickedFor(bar)
    local CB = ns.Internal(UNITS, "CastBar")
    local color = CB and type(CB.SpellColor) == "function" and CB.SpellColor(bar)
    if type(color) ~= "table" or not number(color[1]) or not number(color[2]) or not number(color[3]) then
        return nil
    end
    if picked[2][1] ~= color[1] or picked[2][2] ~= color[2] or picked[2][3] ~= color[3] then
        picked = {
            { color[1] * DIM, color[2] * DIM, color[3] * DIM },
            { color[1], color[2], color[3] },
        }
    end
    return picked
end

-- Another plugin that claims the fill has it. The decoration is ours all the same.
local function taken()
    local report = DUI.APIReport
    if type(report) ~= "table" or type(report.Owned) ~= "function" then
        return false
    end
    local ok, owned = ns.Try(report.Owned, "castbar", "fill")
    return ok and owned == true
end

-- Paints the fill and answers the decoration's colors.
local function color(bar, school, look)
    local fill, art = Look.Colors(school, look)
    local own = pickedFor(bar)
    if own then
        return own -- DaylightUI has painted it
    elseif not taken() then
        paintFill(bar, fill)
    end
    return art
end

-- ---------------------------------------------------------------------------------------------
-- The shape
-- ---------------------------------------------------------------------------------------------

-- A slope is how far an end's upper corner is in, in heights of the bar; below 0 its lower corner is in. At
-- DaylightUI's usual ends the upper corner stands out, at its flipped ones ("under") the lower one.
local function ends(side, under, slope)
    local function at(name)
        if not slope or not (side == name or side == "both") then
            return 0
        end
        return (under == name or under == "both") and slope or -slope
    end
    return at("left"), at("right")
end

local function slopeOf(frame)
    local tall = number(frame:GetHeight()) or 0
    return tall > 0 and (number(frame.endCut) or number(frame.cut) or 0) / tall or 0
end

-- How far the bar starts inside its own frame at the left and the right, and both slopes.
local function shape(bar)
    local UF, CB = ns.Internal(UNITS, "UF"), ns.Internal(UNITS, "CastBar")
    local column = bar.column
    if bar.into then
        return 0, 0, 0, 0
    elseif type(column) == "table" then -- it hangs under the frame
        local own, frame = column.own, column.f
        if type(own) == "table" then
            return 0, 0, ends(own.ends, own.under, number(own.k))
        elseif column.slant == false or type(frame) ~= "table" then
            return 0, 0, 0, 0
        end
        -- It goes on with the frame's ends, which are further in the lower the bar starts, or fold back.
        local left, right = 0, 0
        if CB and type(CB.EdgeInset) == "function" then
            left, right = CB.EdgeInset(frame, (number(column.fH) or 0) - (number(column.lift) or 0))
        end
        return number(left) or 0, number(right) or 0, ends(frame.ends, nil, slopeOf(frame))
    elseif number(bar.fanRate) then -- between the frames
        return 0, 0, bar.fanRate, bar.fanRate
    end
    local module = DUI:GetModule(UNITS)
    local cfg = module and type(module.db) == "table" and module.db.playerCastbar
    if type(cfg) ~= "table" then
        return 0, 0, 0, 0
    end
    local near, own = bar.near, cfg.ownAngle == true and (number(cfg.lean) or 0) > 0
    local at = CB and type(CB.At) == "function" and CB.At("player", cfg) or cfg.at
    if at == "above" and type(near) == "table" and cfg.fitFrame == true and not own then
        return 0, 0, ends(near.ends, near.under, slopeOf(near))
    end
    local left, right = cfg.slantLeft == true, cfg.slant == true
    local under = (left and cfg.slantUnderLeft == true and 1 or 0) + (right and cfg.slantUnder == true and 2 or 0)
    return 0,
        0,
        ends(
            left and right and "both" or left and "left" or right and "right" or nil,
            under == 3 and "both" or under == 1 and "left" or under == 2 and "right" or nil,
            own and cfg.lean or UF and number(UF.SLANT)
        )
end

-- ---------------------------------------------------------------------------------------------
-- A decoration on a bar
-- ---------------------------------------------------------------------------------------------

local Dress = {}
Dress.__index = Dress

local function newDress(bar)
    local holder = API.Attach(bar)
    if not holder then
        return nil
    end
    local host = CreateFrame("Frame", nil, holder)
    host:EnableMouse(false)
    host:Hide()
    local art = ns.CastArt.New(host)
    return setmetatable(
        { bar = bar, holder = holder, host = host, art = art, wide = 0, tall = 0, first = 0, last = 0 },
        Dress
    )
end

-- The depths of the decoration and the pattern within the fill. Each cast anew: DaylightUI may have given the bar
-- another level or another fill since.
function Dress:Tie()
    local bar, base = self.bar.bar, self.holder:GetFrameLevel()
    self.art:Levels(base + ABOVE, bar:GetFrameLevel() + BELOW_WORDS, base)
    local Style, fill = DUI.Style, bar:GetStatusBarTexture()
    if not fill or type(Style) ~= "table" or type(Style.FollowFill) ~= "function" then
        return -- an older DaylightUI: no pattern
    elseif type(Style.SameMasks) ~= "function" then
        return -- without the fill's masks it would stand out at a slanted end
    end
    if not self.inner then
        self.inner = bar:CreateTexture(nil, "ARTWORK", nil, SUBLEVEL)
        self.art:Inside(self.inner)
    end
    if self.fill ~= fill then
        self.fill = fill
        Style.FollowFill(bar, self.inner) -- both also keep up with later changes
        Style.SameMasks(self.inner, fill)
    end
end

function Dress:Shape(left, right, slopeLeft, slopeRight)
    if self.left ~= left or self.right ~= right then
        self.left, self.right = left, right
        self.host:ClearAllPoints()
        self.host:SetPoint("TOPLEFT", self.holder, "TOPLEFT", left, 0)
        self.host:SetPoint("BOTTOMRIGHT", self.holder, "BOTTOMRIGHT", -right, 0)
    end
    if self.slopeLeft ~= slopeLeft or self.slopeRight ~= slopeRight then
        self.slopeLeft, self.slopeRight = slopeLeft, slopeRight
        self.wide = 0 -- to be laid out again
    end
end

-- How far the fill stays from both ends of the decoration: a spell icon takes its room from it. What only a slope and
-- the border take is none. Then how far the fill itself stays from them, all in all, so that what is drawn at the
-- end of the fill meets it.
function Dress:Room(tall)
    local bar = self.bar
    local fill = bar.bar
    local left, right = number(bar:GetLeft()), number(bar:GetRight())
    local from, to = number(fill:GetLeft()), number(fill:GetRight())
    if not (left and right and from and to) then
        return 0, 0, 0, 0
    end
    local past, short = from - left - self.left, right - to - self.right
    return past > math.abs(self.slopeLeft) * tall + ICON and past or 0,
        short > math.abs(self.slopeRight) * tall + ICON and short or 0,
        math.max(0, past),
        math.max(0, short)
end

-- The bar's size and the way of its fill, which a layout during a cast may change.
function Dress:Fit()
    local wide, tall = number(self.bar:GetWidth()) or 0, number(self.bar:GetHeight()) or 0
    wide = wide - self.left - self.right
    local past, short, first, last = self:Room(tall)
    local back = self.bar.bar:GetReverseFill() == true
    -- (Places on the screen are not exact: a bar that slides must not be laid out again for that.)
    local other = back ~= self.back or math.abs(first - self.first) > 0.5 or math.abs(last - self.last) > 0.5
    if (other or wide ~= self.wide or tall ~= self.tall) and wide > 0 and tall > 0 then
        self.wide, self.tall, self.first, self.last, self.back = wide, tall, first, last, back
        self.art:Way(past, short, back, first, last)
        self.art:Lay(wide, tall, self.slopeLeft, self.slopeRight)
    end
    return self.wide > 0
end

-- Whether that is what it shows.
function Dress:Shows(look, stops, amount)
    return self.look == look and self.amount == amount and Tints.Same(self.stops, stops)
end

function Dress:Begin(look, stops, amount)
    self.look, self.stops, self.amount = look, stops, amount
    self.waits = true
    self:Tie()
    self.host:Show()
end

function Dress:Step(elapsed, share)
    if not self.look or not self:Fit() then
        return
    end
    if self.waits then -- a bar that was just laid out has no size yet
        self.waits = false
        self.art:Show(self.look, self.stops, self.amount)
    end
    if API.MotionOn() then
        self.art:Step(elapsed, share)
    else
        self.art:Rest(share)
    end
end

function Dress:End()
    if self.look then
        self.look = nil
        self.art:Hide()
        self.host:Hide()
    end
end

-- ---------------------------------------------------------------------------------------------
-- The bar of the game
-- ---------------------------------------------------------------------------------------------

local painter, queued, loggedIn, paintNow
local dresses = setmetatable({}, { __mode = "k" }) -- bar -> its Dress
local cast = {} -- the one the decoration is for: bar, guid, spell, channel, passed (0 to 1), over

local function barNow()
    return ns.Internal(UNITS, "playerCastbar")
end

local function undress()
    if cast.bar then
        dresses[cast.bar]:End()
        cast.bar = nil
    end
end

local function stop()
    if cast.bar then
        ns.Try(undress)
    end
    if painter then
        API.Off(painter)
        painter = nil
    end
end
local guard = ns.Guard("castSchoolError", stop)

-- How much of the cast has passed, 0 to 1, or nil when nothing is being cast.
local function passed(bar)
    local duration = bar.duration
    if type(duration) == "nil" then
        return nil
    end
    local left, total = number(duration:GetRemainingDuration()), number(duration:GetTotalDuration())
    return left and total and total > 0 and 1 - left / total or cast.passed or 0
end

-- A finished cast keeps its last picture while DaylightUI fades its bar out.
local function step(elapsed)
    local now = passed(cast.bar)
    if now then
        cast.passed = now
    else
        cast.over = true
    end
    dresses[cast.bar]:Step(elapsed, cast.channel and 1 - cast.passed or cast.passed)
end

local tick = guard(function(_, elapsed)
    if cast.bar then
        step(elapsed)
    end
end)

local hidden = guard(undress)

local function decorate(bar, spell, look, stops)
    local now, guid, channel = passed(bar), bar.castGuid, bar.channel == true
    if issecretvalue(guid) then
        guid = nil
    end
    local dress, amount = dresses[bar], number(get("amount")) or 1
    local same = cast.bar == bar
        and cast.spell == spell
        and cast.channel == channel
        and (now == nil or not cast.over and cast.guid == guid and (guid ~= nil or now > cast.passed - RESTART))
    if now == nil and (bar.instant or not same) then
        undress() -- an instant, also one of the spell that was just cast, or a bar at rest
        return
    end
    if not dress then
        dress = newDress(bar)
        if not dress then
            return
        end
        dresses[bar] = dress
        dress.host:SetScript("OnUpdate", tick)
        dress.host:SetScript("OnHide", hidden)
    end
    dress:Shape(shape(bar))
    if not same or not dress:Shows(look, stops, amount) then
        cast.bar, cast.guid, cast.spell, cast.channel = bar, guid, spell, channel
        cast.passed, cast.over = now or cast.passed, now == nil
        dress:Begin(look, stops, amount)
    end
    step(0)
end

-- What the bar shows now, when it is a spell of a school and nothing that DaylightUI colors for a reason: test mode,
-- an interrupted cast, one that nobody can interrupt, a batch of crafts.
local function shown(bar)
    if bar.test or bar.preview or bar.batch or bar.holding then
        return
    end
    local fixed = bar.notInterruptible
    if issecretvalue(fixed) or fixed == true then
        return
    end
    return Schools.Of(bar.spellID)
end

local function paint(bar)
    if bar ~= barNow() then
        return
    end
    local school, look = shown(bar)
    if not school then
        if cast.bar == bar then
            undress()
        end
        return
    end
    local stops = color(bar, school, look)
    if get(school .. ".art") == true then
        decorate(bar, bar.spellID, look, stops)
    elseif cast.bar == bar then
        undress()
    end
end
paintNow = guard(paint)

local run = guard(function()
    queued = false
    if get("on") ~= true or not CastBar.Works() then
        stop()
        return
    end
    Schools.Learn()
    if not painter then
        painter = me.Paint("castbar", paintNow) -- also paints what is there
    elseif barNow() then
        paint(barNow())
    end
end)

--- Many calls are one.
function Look.Apply()
    if loggedIn and not queued and not ns.castSchoolError then
        queued = true
        C_Timer.After(0, run)
    end
end

me.On("SettingChanged", function(scope, path)
    if scope == "Lustre" and (path == "castSchool" or string.sub(path, 1, 11) == "castSchool.") then
        Look.Apply()
    end
end)

me.On("StyleChanged", Look.Apply) -- another profile comes without a word of its settings

me.On("Login", function()
    loggedIn = true
    if get("on") == true then
        run()
    end
end)

-- ---------------------------------------------------------------------------------------------
-- For the page
-- ---------------------------------------------------------------------------------------------

-- A spell of each school that the class casts, with its schools in the order of how much it casts them. Two spells of
-- nature: one with vines, one with lightning.
local CHANNEL = { [5143] = true, [1510] = true }
local ANY = {
    fire = { 133 }, -- Fireball
    frost = { 116 }, -- Frostbolt
    arcane = { 5143 }, -- Arcane Missiles
    shadow = { 686 }, -- Shadow Bolt
    holy = { 635 }, -- Holy Light
    nature = { 5176, 403 }, -- Wrath, Lightning Bolt
    physical = { 1464 }, -- Slam
}
local CLASS = {
    MAGE = { { "fire" }, { "frost" }, { "arcane" } },
    WARLOCK = { { "shadow" }, { "fire", 348 } }, -- Immolate
    PRIEST = { { "holy", 585 }, { "shadow", 8092 } }, -- Smite, Mind Blast
    PALADIN = { { "holy" } },
    SHAMAN = { { "nature", 331, 403 }, { "fire", 66842 } }, -- Healing Wave, Lightning Bolt; Call of the Elements
    DRUID = { { "nature", 5176 }, { "arcane", 2912 } }, -- Wrath; Starfire
    HUNTER = { { "physical", 19434 }, { "nature", 982 }, { "arcane", 1510 } }, -- Aimed Shot, Revive Pet, Volley
    WARRIOR = { { "physical" } },
    ROGUE = { { "physical", 2764 } }, -- Throw
}

function Look.Schools()
    local out, own = {}, {}
    for _, entry in ipairs(CLASS[class()] or {}) do
        own[entry[1]] = true
        for _, school in ipairs(Schools.LIST) do
            if school.id == entry[1] then
                out[#out + 1] = school
            end
        end
    end
    local count = #out
    for _, school in ipairs(Schools.LIST) do
        if not own[school.id] then
            out[#out + 1] = school
        end
    end
    return out, count
end

local playing, plays = nil, 0

function Look.Play(school)
    playing, plays = school, plays + 1
end

function Look.Playing()
    return playing or Look.Schools()[1].id, plays
end

function Look.Spell(school, turn)
    local spells = ANY[school]
    for _, entry in ipairs(CLASS[class()] or {}) do
        if entry[1] == school and entry[2] then
            spells = { entry[2], entry[3] }
        end
    end
    local id = spells[turn % #spells + 1]
    local _, look = Schools.Of(id)
    local name, icon = C_Spell.GetSpellName(id), C_Spell.GetSpellTexture(id)
    for _, one in ipairs(Schools.LIST) do
        if one.id == school and (type(name) ~= "string" or issecretvalue(name)) then
            name = one.label -- the game has yet to load the spell
        end
    end
    return { text = name, icon = icon, look = look or school, channel = CHANNEL[id] == true }
end

--- The same look on a copy of the bar. school, spell = what Spell answers for it; slope = of a copy that stands between
--- the frames, which has no shape of its own; again = the same cast goes on.
function Look.Sample(bar)
    local sample, dress = {}, nil
    function sample.Show(school, spell, slope, again)
        local stops = color(bar, school, spell.look)
        if get(school .. ".art") ~= true then
            sample.Hide()
            return
        end
        dress = dress or newDress(bar)
        if not dress then
            return
        end
        if slope then
            dress:Shape(0, 0, slope, slope)
        else
            dress:Shape(shape(bar))
        end
        local amount = number(get("amount")) or 1
        if not again or not dress:Shows(spell.look, stops, amount) then
            dress:Begin(spell.look, stops, amount)
        end
    end
    function sample.Step(elapsed, share)
        if dress then
            dress:Step(elapsed, share)
        end
    end
    function sample.Hide()
        if dress then
            dress:End()
        end
    end
    return sample
end
