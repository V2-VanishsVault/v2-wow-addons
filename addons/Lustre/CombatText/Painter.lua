-- Combat Text, "On you" (docs/plan/combat-text.md): an icon on each line of DaylightUI's combat text, and an animation
-- of ours on critical hits and heals. DaylightUI draws and moves the lines; this is a painter for them, a promised call
-- of its API ("combattext"), and claims nothing. No painter, frame or script of ours is there while it is off.
--
--   Painter.Preview(frame)   the example on our page: lines under this frame are painted while the part is off
--                            too. nil = the example is gone
--   Painter.Running()
--
-- DaylightUI calls a painter for each line it shows. For a hit by a spell it calls a second time in the same frame, as
-- the school arrives: that call only corrects the icon and the color. Lines are used again, so each
-- new one starts clean.
local _, ns = ...
if not ns.me then
    return
end

local API, me, Combat = ns.API, ns.me, ns.CombatText
local Icons, Effects = ns.CombatIcons, ns.CombatEffects
local Painter = {}
ns.CombatPainter = Painter

local KIND = "combattext"
-- The kinds a critical hit gets an animation in. DaylightUI marks a spell that lit up as one too.
local STRIKES = { hit = true, spell = true, heal = "heal", hot = "heal" }
local GAP, TICK = 5, 14 -- from the text to the icon, and that with DaylightUI's slanted mark between them

local ours = setmetatable({}, { __mode = "k" }) -- a line's frame -> what we hung there
local handle, preview
local starting = false
local look = {} -- our settings, read once and not for each line

local function read()
    look.on = Combat.Get("you.on") == true
    look.icons = Combat.Get("you.icons") == true
    look.size = Combat.Get("you.iconSize")
    look.crit = Combat.Get("you.crit")
end

-- The height of a line's text. Its width may be secret.
local function heightOf(text)
    local _, size = text:GetFont()
    return type(size) == "number" and size or 20
end

local function setIcon(o, file)
    if not look.icons then
        file = nil
    end
    local right = o.text:GetJustifyH() == "LEFT"
    local tick = o.tick and not right and o.text:GetJustifyH() == "CENTER" and o.tick:IsShown()
    Icons.Set(o.icon, file, heightOf(o.text) * look.size, right, tick and TICK or GAP)
end

-- One frame after the line was shown: by then DaylightUI knows the school if the game told it.
local function later(wait)
    wait:SetScript("OnUpdate", nil)
    local o = ours[wait:GetParent()]
    if not o then
        return
    end
    -- DaylightUI passes on every school but that of weapons, unless its school colors are off.
    if o.kind == "spell" and not o.school and API.GetSetting("general", "sct.schoolColors") ~= false then
        o.school = 1
        setIcon(o, Icons.School(1))
    end
    if o.crit then
        local heal = STRIKES[o.kind] == "heal"
        Effects.Play(o.line, o.text, heightOf(o.text), look.crit, heal and "heal" or o.school)
    end
end
later = Combat.Guard(later)

local function clean(o)
    Icons.Hide(o.icon)
    Effects.Stop(o.line)
    o.wait:SetScript("OnUpdate", nil)
end

local function dress(line, parts)
    local o = ours[line]
    if not o then
        o = { line = line, text = parts.text, tick = parts.tick, icon = Icons.New(line, parts.text) }
        o.wait = CreateFrame("Frame", nil, line)
        ours[line] = o
    end
    return o
end

local function inPreview(line)
    local above = line:GetParent()
    while above do
        if above == preview then
            return true
        end
        above = above:GetParent()
    end
    return false
end

local function paint(line, parts, info)
    -- While a painter starts, DaylightUI shows it every line there ever was, with what it said long ago.
    if starting or type(info) ~= "table" or info.warning or not parts.text or not line:IsShown() then
        return
    elseif not look.on and not (preview and inPreview(line)) then
        return
    end
    local o = ours[line]
    if info.school ~= nil and o and o.kind == info.kind then
        o.school = info.school
        setIcon(o, Icons.School(info.school))
        return
    end
    o = dress(line, parts)
    clean(o)
    o.kind, o.school = info.kind, info.school
    o.crit = info.crit == true and STRIKES[info.kind] ~= nil and look.crit ~= "none"
    setIcon(o, info.kind == "spell" and Icons.School(info.school) or Icons.Kind(info.kind))
    if o.crit or info.kind == "spell" then
        o.wait:SetScript("OnUpdate", later)
    end
end

-- Takes off all that hangs on the lines.
local function bare()
    for _, o in pairs(ours) do
        clean(o)
    end
end

local function stop()
    if handle then
        API.Off(handle)
        handle = nil
    end
    bare()
end
Combat.OnStop(stop)

local sync = Combat.Guard(function()
    read()
    if not (look.on or preview) then
        return stop()
    elseif not look.on then
        bare() -- the lines on the screen: only those of the example are painted from here on
    end
    if not handle then
        starting = true
        handle = me.Paint(KIND, Combat.Guard(paint))
        starting = false
    end
end)

function Painter.Running()
    return handle ~= nil
end

local queued = false
function Painter.Preview(frame)
    if preview == frame then
        return
    end
    preview = frame
    -- Not in the middle of DaylightUI's drawing of the page.
    if not queued then
        queued = true
        C_Timer.After(0, function()
            queued = false
            sync()
        end)
    end
end

me.On("SettingChanged", function(scope, path)
    if scope == "Lustre" and (path == "combatText" or string.sub(path, 1, 11) == "combatText.") then
        sync()
    end
end)
me.On("StyleChanged", sync) -- another profile comes without a word of its settings
me.On("Login", sync)
