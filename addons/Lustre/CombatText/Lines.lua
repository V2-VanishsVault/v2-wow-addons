-- Combat Text: lines of our own (docs/plan/combat-text.md), for the stream on your target and the example on our page.
-- They know nothing of the game: whoever adds a line writes its text, which may be a secret number, and nothing here
-- ever asks for it.
--
--   Lines.Look(into)                       the player's settings for the stream, in that table
--   Lines.New(root)                        a stream that starts at the middle of a frame
--   Lines.Add(stage, look, crit, small, school)
--                                          a new line, the oldest again when there are ten. crit = a critical hit,
--                                          small = a glancing one, school = the mask of the hit or "heal". Answers the
--                                          line; line.text is the font string to write on
--   Lines.Icon(line, file)                 its icon, or nil for none. May be called again
--   Lines.Number(text, amount)             writes a number as DaylightUI's combat text does
--   Lines.Clear(stage)                     all gone, and nothing runs
local _, ns = ...
if not ns.me then
    return
end

local API, Combat = ns.API, ns.CombatText
local Icons, Effects = ns.CombatIcons, ns.CombatEffects
local Lines = {}
ns.CombatLines = Lines

Lines.MOST = 10
local LANES = { 0, -1, 1 } -- side by side: the middle first
local LANE = 3.6 -- from one to the next, in heights of the text
local LAND, FROM = 0.18, 1.6 -- a critical hit lands from that size in so many seconds
local LONGER, CALMER = 1.2, 0.5 -- its time and its way, next to those of others
local GLANCING = 0.8
local FADE_IN, FADE_OUT = 0.08, 0.35
local EASE = 14 -- how fast a line makes room for a new one
local WHITE = { 1, 1, 1 }
local pi, sin, cos = math.pi, math.sin, math.cos
local min, max = math.min, math.max

-- Where a line is at p (0 to 1) of its life, in parts of its way, and its size. side = -1 or 1. Each starts at 0, 0.
Lines.MOTIONS = {
    {
        id = "float",
        label = "Float",
        at = function(p, side)
            return side * 0.07 * sin(p * 2 * pi), 1 - (1 - p) * (1 - p), 1
        end,
    },
    {
        id = "toss",
        label = "Toss",
        at = function(p, side)
            return side * 0.6 * p, 2.9 * p - 3.1 * p * p, 1
        end,
    },
    {
        id = "arc",
        label = "Arc",
        at = function(p, side)
            return side * 0.75 * p * p, 1 - (1 - p) * (1 - p), 1
        end,
    },
    {
        id = "curl",
        label = "Curl",
        at = function(p, side)
            local wide, angle = 0.3 * p, 2.6 * pi * p
            return side * wide * sin(angle), 0.7 * p + wide * (1 - cos(angle)) * 0.5, 1
        end,
    },
    {
        id = "still",
        label = "Still",
        at = function(p)
            return 0, 0, 0.8 + 0.3 * (1 - (1 - p) * (1 - p))
        end,
    },
}
local byId = {}
for _, motion in ipairs(Lines.MOTIONS) do
    byId[motion.id] = motion
end

function Lines.Motion(id)
    return byId[id] or byId.float
end

function Lines.Look(into)
    for _, key in ipairs({ "size", "critSize", "life", "travel", "motion", "crit", "iconSize", "colors" }) do
        into[key] = Combat.Get("target." .. key)
    end
    -- The same letters as DaylightUI's own combat text, so that there is one place to change both.
    local font = API.GetSetting("general", "damage.sctFont")
    into.font = type(font) == "string" and font ~= "auto" and API.FontFile(font) or API.Font()
    local outline = API.GetSetting("general", "sct.outline")
    into.outline = type(outline) == "string" and outline or "OUTLINE"
    into.shadow = API.GetSetting("general", "sct.shadow") ~= false
    return into
end

function Lines.Number(text, amount)
    local short = API.GetSetting("general", "sct.numbers") == "short"
    text:SetText(short and AbbreviateNumbers(amount) or BreakUpLargeNumbers(amount))
end

-- ---------------------------------------------------------------------------------------------
-- The stream
-- ---------------------------------------------------------------------------------------------

local function newLine(stage)
    local frame = CreateFrame("Frame", nil, stage.root)
    frame:SetSize(1, 1)
    frame:EnableMouse(false)
    frame:SetFrameLevel(stage.root:GetFrameLevel() + 2) -- the animations lie one level below a line
    frame:Hide()
    local text = frame:CreateFontString(nil, "OVERLAY")
    text:SetPoint("CENTER", frame, "CENTER", 0, 0)
    text:SetWordWrap(false)
    return { frame = frame, text = text, icon = Icons.New(frame, text) }
end

local function setFont(line, look, size)
    if line.font ~= look.font or line.size ~= size or line.outline ~= look.outline then
        if line.text:SetFont(look.font, size, look.outline) == false then
            line.text:SetFont(API.Font(), size, look.outline) -- a file that is not there
        end
        line.font, line.size, line.outline = look.font, size, look.outline
    end
    line.text:SetShadowOffset(look.shadow and 1 or 0, look.shadow and -1 or 0)
    line.text:SetShadowColor(0, 0, 0, 0.75)
end

-- Every frame: no table, function or string is made here.
local function place(stage, line)
    local p = min(1, line.t / line.life)
    local x, y, grown = 0, 0, 1
    if stage.moves then
        x, y, grown = line.at(p, line.side)
        if line.crit and line.t < LAND then
            local left = 1 - line.t / LAND
            grown = grown * (1 + (FROM - 1) * left * left)
        end
    end
    line.text:SetTextScale(grown)
    line.frame:SetPoint("CENTER", stage.root, "CENTER", line.lane + x * line.travel, y * line.travel + line.push)
    local alpha = 1
    if stage.moves then
        alpha = min(1, line.t / FADE_IN, (line.life - line.t) / FADE_OUT)
    end
    line.frame:SetAlpha(max(0, alpha))
end

local function rest(stage, line)
    Effects.Stop(line.frame)
    Icons.Hide(line.icon)
    line.frame:Hide()
    stage.spare[#stage.spare + 1] = line
end

local function step(stage, elapsed)
    local live = stage.live
    for i = #live, 1, -1 do
        local line = live[i]
        line.t = line.t + elapsed
        if line.t >= line.life then
            table.remove(live, i)
            rest(stage, line)
        else
            line.push = stage.moves and line.push + (line.room - line.push) * min(1, elapsed * EASE) or line.room
            place(stage, line)
        end
    end
    if #live == 0 then
        stage.driver:SetScript("OnUpdate", nil)
    end
end

function Lines.New(root)
    local stage = { root = root, live = {}, spare = {}, lane = 0, side = 1 }
    stage.driver = CreateFrame("Frame", nil, root)
    stage.run = Combat.Guard(function(_, elapsed)
        step(stage, elapsed)
    end)
    Combat.OnStop(function()
        Lines.Clear(stage)
    end)
    return stage
end

function Lines.Add(stage, look, crit, small, school)
    local live = stage.live
    if #live >= Lines.MOST then
        rest(stage, table.remove(live, 1))
    end
    local line = table.remove(stage.spare) or newLine(stage)
    local size = look.size * (crit and look.critSize or 1) * (small and GLANCING or 1)
    setFont(line, look, size)
    local color = look.colors and Icons.Color(school) or WHITE
    line.text:SetTextColor(color[1], color[2], color[3])

    stage.moves = API.MotionOn()
    stage.lane = stage.moves and stage.lane % #LANES + 1 or 1
    stage.side = -stage.side
    line.lane = LANES[stage.lane] * LANE * look.size
    line.side = line.lane ~= 0 and (line.lane > 0 and 1 or -1) or stage.side
    line.crit, line.iconSize = crit == true, size * look.iconSize
    line.at = Lines.Motion(look.motion).at
    line.life = look.life * (crit and LONGER or 1)
    line.travel = look.travel * (crit and CALMER or 1)
    line.t, line.push, line.room = 0, 0, 0
    for i = 1, #live do -- older ones in its lane make room for it
        local other = live[i]
        if other.lane == line.lane then
            other.room = other.room + (size + other.size) / 2 + 2
        end
    end
    live[#live + 1] = line
    Icons.Hide(line.icon)
    line.frame:Show()
    if not stage.moves then
        for i = 1, #live do
            live[i].push = live[i].room
            place(stage, live[i])
        end
    else
        place(stage, line)
    end
    if crit then
        Effects.Play(line.frame, line.text, size, look.crit, school)
    end
    stage.driver:SetScript("OnUpdate", stage.run)
    return line
end

function Lines.Icon(line, file)
    Icons.Set(line.icon, file, line.iconSize, false, 5)
end

function Lines.Clear(stage)
    stage.driver:SetScript("OnUpdate", nil)
    for i = #stage.live, 1, -1 do
        rest(stage, table.remove(stage.live, i))
    end
end
