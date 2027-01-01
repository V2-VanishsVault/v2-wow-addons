-- The mark on the step that Polestar's arrow points at. Polestar draws a line 2 wide at the row's very edge, where
-- DaylightUI's border covers it. While our look is on we make that line see-through and draw a mark of ours further in,
-- as the player picked. Polestar's line is never hidden: Polestar asks it whether a row is marked.
-- Polestar shows and hides every mark through one function, so one hook follows them all. It is internal to Polestar
-- (UI/GuideFrame.lua there), so each name is checked. Only textures, and a bare frame for the sparks: nothing here has
-- to wait for the end of a fight.
--
-- Moving sparks run round the marked step, with any mark, Polestar's own line too. They are DaylightUI's two circling
-- lights (API.GlowAround), as on its main buttons. DaylightUI moves them, by distance, so as fast along a long side as
-- along a short one; follows the row's size; and rests them while the row is hidden or Motion effects is off.
local _, ns = ...

local Polestar = ns.Polestar
if not Polestar then
    return
end

local guide, API, plain, over = Polestar.guide, ns.API, ns.Paint.Plain, ns.Paint.Over
local Look, Controls = guide.look, Polestar.Controls

local KEY, SPARKS, BROKEN = "mark_polestar", "sparks_polestar", "polestar.mark"
local THEIRS = "polestar" -- the choice that leaves Polestar's own line
local WHITE = "Interface\\Buttons\\WHITE8X8"

local BAR, EDGE = 4, 2 -- how wide the bar and the lines of the outline are
local NEAR, FAR = 3, 9 -- how far in a mark may stand: Polestar's text begins 14 in
-- The least contrast (WCAG 2.1) of a mark, of a filled row's text, and of its small gray line such as the drop chance.
local SEEN, READ, READ_SMALL = 3, 4.5, 3
local HOT = 0.35 -- how much white is in a spark: it has to show on a line of the mark's own color
local CALM = 0.5 -- the least opacity of the outline while sparks run on it

local hooked -- the window table that has our hook
local listening = false
local marks = setmetatable({}, { __mode = "k" }) -- a row -> { mark = Polestar's line, pieces = our textures, ... }
local missing = false -- this Polestar has no mark that we know
local tints -- the two colors, worked out once for each change of the look: { mark, fill, spark, outline under sparks }

--------------------------------------------------------------------------------------------------------------------
-- Colors
--------------------------------------------------------------------------------------------------------------------

local function light(c)
    local sum = 0
    for i, share in ipairs({ 0.2126, 0.7152, 0.0722 }) do
        local v = c[i]
        v = v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
        sum = sum + share * v
    end
    return sum
end

local function contrast(a, b)
    local x, y = light(a), light(b)
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end

local function faded(c, alpha)
    return { c[1], c[2], c[3], alpha }
end

-- The mark's color: the player's own from Polestar, else the accent. One that is too close to the window's color is
-- mixed with white, or with black on a light window, until it can be seen.
local function colors()
    local ground = Controls.Surfaces().ground or { 0.06, 0.06, 0.06, 1 }
    local polestar = Polestar.Find()
    local color = plain(polestar and polestar.Get("guideWindow.targetBarColor") or nil)
        or Controls.Accent()
        or { 1, 1, 1, 1 }
    local far = light(ground) < 0.18 and { 1, 1, 1 } or { 0, 0, 0 }
    local mark = faded(color, 1)
    for step = 1, 10 do
        if contrast(mark, ground) >= SEEN then
            break
        end
        mark = over(color, faded(far, step / 10))
    end
    -- The fill lies under the row's two texts, whose colors PolestarLook.lua gives: as strong as both allow.
    local all = API.Colors()
    local text = over(ground, all.VALUE) or { 1, 1, 1, 1 }
    local small = over(ground, all.LABEL) or text
    local function hard(fill)
        local under = over(ground, faded(mark, fill))
        return contrast(text, under) < READ or contrast(small, under) < READ_SMALL
    end
    local fill = 0.45
    while fill > 0.12 and hard(fill) do
        fill = fill - 0.03
    end
    -- Light is added to what is there, so a spark on a bright outline would drown. The outline steps back, as far as it
    -- can still be seen.
    local calm = CALM
    while calm < 1 and contrast(over(ground, faded(mark, calm)), ground) < SEEN do
        calm = math.min(1, calm + 0.05)
    end
    return mark, faded(mark, fill), over(mark, { 1, 1, 1, HOT }), faded(mark, calm)
end

--------------------------------------------------------------------------------------------------------------------
-- Drawing
--------------------------------------------------------------------------------------------------------------------

local function kind()
    return ns.Get(KEY)
end

local function sparkles()
    return ns.Get(SPARKS) == true
end

local function active()
    return (kind() ~= THEIRS or sparkles()) and not ns.broken[BROKEN] and Look.InUse()
end

-- Our mark stands in for Polestar's line.
local function ours()
    return kind() ~= THEIRS and active()
end

local function windowOf()
    local polestar = Polestar.Find()
    local window = polestar and type(polestar.UI) == "table" and polestar.UI.GuideFrame
    return ns.Has(window, "ShowMark", "PaintMark") and window or nil, polestar
end

-- Just inside DaylightUI's border, which the player can make thicker. Its thickness is an internal of DaylightUI.
local function inset(row)
    local window = windowOf()
    local shell = window and window.frame and ns.Paint.ShellOf(window.frame)
    local theme, style = Polestar.Theme(), ns.DUI.Style
    if shell and ns.Has(style, "BorderPx") and ns.Has(theme, "Pixel") then
        local lines, size = style.BorderPx(shell), theme.Pixel(row)
        if ns.IsNumber(lines) and ns.IsNumber(size) then
            return math.min(FAR, math.max(NEAR, lines * size + 1))
        end
    end
    return FAR - 1
end

-- The pieces of each kind: name, layer, and the points and sizes from the inset.
local DRAW = {
    bar = function(piece, x)
        local bar = piece("bar", "ARTWORK")
        bar:SetPoint("TOPLEFT", x, -2)
        bar:SetPoint("BOTTOMLEFT", x, 2)
        bar:SetWidth(BAR)
    end,
    fill = function(piece, x)
        local fill = piece("fill", "BACKGROUND")
        fill:SetPoint("TOPLEFT", x, -1)
        fill:SetPoint("BOTTOMRIGHT", -x, 1)
    end,
    outline = function(piece, x)
        local top, bottom = piece("top", "ARTWORK"), piece("bottom", "ARTWORK")
        local left, right = piece("left", "ARTWORK"), piece("right", "ARTWORK")
        top:SetPoint("TOPLEFT", x, 0)
        top:SetPoint("TOPRIGHT", -x, 0)
        top:SetHeight(EDGE)
        bottom:SetPoint("BOTTOMLEFT", x, 0)
        bottom:SetPoint("BOTTOMRIGHT", -x, 0)
        bottom:SetHeight(EDGE)
        left:SetPoint("TOPLEFT", x, -EDGE) -- the corners belong to the top and the bottom line
        left:SetPoint("BOTTOMLEFT", x, EDGE)
        left:SetWidth(EDGE)
        right:SetPoint("TOPRIGHT", -x, -EDGE)
        right:SetPoint("BOTTOMRIGHT", -x, EDGE)
        right:SetWidth(EDGE)
    end,
}

local function clear(state)
    for _, texture in pairs(state.pieces) do
        texture:Hide()
    end
end

local function darken(state)
    if state.lit then
        state.lit = nil
        API.GlowAround(state.sparks, false) -- fades them out
    end
end

-- The sparks run where the outline is. They have a frame of their own: DaylightUI hangs its lights and their clock on
-- the frame it gets, and that must not be a row of Polestar's.
local function lightUp(row, state)
    local x = inset(row)
    local frame = state.sparks
    if not frame then
        frame = CreateFrame("Frame", nil, row)
        state.sparks = frame
    end
    if state.inset ~= x then
        state.inset = x
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", x, 0)
        frame:SetPoint("BOTTOMRIGHT", -x, 0)
    end
    local c = tints[3]
    local look = table.concat(c, " ")
    if state.lit == look then
        return -- Polestar marks its rows again and again; the lights go on as they are
    end
    state.lit = look
    API.GlowAround(frame, true, { style = "circle", r = c[1], g = c[2], b = c[3], thick = EDGE })
end

local followSoon -- Follow in the next frame
local hearing = false

-- DaylightUI stops or starts lights that are there only when it is asked again.
local function hearMotion()
    if not hearing then
        hearing = true
        ns.me.On("SettingChanged", function(scope, path)
            if scope == "general" and path == "motion" then
                followSoon()
            end
        end)
    end
end

-- Follows one row's mark. Polestar's own bar may be switched off in its options: then no step is marked by us either.
local function draw(row)
    local state = marks[row]
    clear(state)
    local polestar = Polestar.Find()
    if not state.mark:IsShown() or polestar.Get("guideWindow.targetBar") == false then
        darken(state)
        return
    end
    tints = tints or { colors() }
    if sparkles() then
        hearMotion()
    end
    if sparkles() and API.MotionOn() then
        lightUp(row, state)
    else
        darken(state)
    end
    if kind() == THEIRS then
        return
    end
    local line = state.lit and kind() == "outline" and tints[4] or tints[1]
    DRAW[kind()](function(name, layer)
        local texture = state.pieces[name]
        if not texture then
            texture = row:CreateTexture(nil, layer, nil, 2)
            texture:SetTexture(WHITE)
            state.pieces[name] = texture
        end
        texture:ClearAllPoints()
        texture:SetVertexColor(unpack(name == "fill" and tints[2] or line))
        texture:Show()
        return texture
    end, inset(row))
end

local function showTheirs(state)
    local window = windowOf()
    if state.unseen then
        state.unseen = false
        if window then
            window.PaintMark(state.mark) -- its opacity, from Polestar's own settings
        end
    end
end

local function giveBack()
    for _, state in pairs(marks) do
        clear(state)
        showTheirs(state)
    end
    for _, state in pairs(marks) do -- last: after an error, this may be the call that fails
        darken(state)
    end
end

local guard = ns.Guard(BROKEN, giveBack)

-- Polestar sets the line's opacity again at each change of its look.
local function hideTheirs(state)
    state.unseen = true
    state.mark:SetAlpha(0)
end

local follow = guard(function(row)
    if not active() then
        return
    end
    local mark = row.Mark
    local state = marks[row]
    if not state then
        if not ns.Has(mark, "IsShown", "SetAlpha") or not mark:IsShown() then
            return -- a row that never had the mark gets nothing of ours
        end
        state = { mark = mark, pieces = {} }
        marks[row] = state
        local inside = false
        -- hook-reason: Polestar repaints its line by a reference of its own, so no call that we can follow says so
        hooksecurefunc(
            mark,
            "SetAlpha",
            guard(function()
                if not inside and ours() then
                    inside = true
                    hideTheirs(state)
                    inside = false
                end
            end)
        )
    end
    if ours() then
        hideTheirs(state)
    else
        showTheirs(state)
    end
    draw(row)
end)

--------------------------------------------------------------------------------------------------------------------
-- The setting
--------------------------------------------------------------------------------------------------------------------

local function hear(polestar)
    if listening then
        return
    end
    listening = true
    polestar.On("SETTING_CHANGED", function(path)
        if type(path) == "string" and (path == "" or string.find(path, "^guideWindow") or string.find(path, "^ui")) then
            followSoon()
        end
    end)
end

--- Puts the mark on every row as the setting asks, or takes ours away.
local function Follow()
    missing, tints = false, nil
    if not active() then
        giveBack()
        return
    end
    local window, polestar = windowOf()
    if not window then
        missing = true
        return
    end
    if hooked ~= window then
        hooked = window
        -- hook-reason: no message says which row has the mark now, and Polestar's skins get no hook for it
        hooksecurefunc(window, "ShowMark", follow)
    end
    hear(polestar)
    if ns.Has(window, "UpdateTargets") then
        window.UpdateTargets() -- the rows that were marked before our hook
    end
    for row in pairs(marks) do
        follow(row)
    end
end

followSoon = ns.NextFrame(function()
    ns.Try(Follow)
end)

Look.Changed = followSoon

local function words()
    if ns.broken[BROKEN] then
        return ns.ErrorWords("the mark of the current step")
    elseif not active() then
        return nil
    elseif missing then
        return "This version of Polestar draws its mark in a way we do not know, so it keeps its own."
    elseif Polestar.Find().Get("guideWindow.targetBar") == false then
        return "No step is marked: the target bar is off in Polestar's options for the guide window."
    end
    return nil
end

local function noLook(get)
    return not get("look_polestar")
end

guide.extras = {
    {
        default = "outline",
        follow = Follow,
        words = words,
        row = {
            type = "dropdown",
            key = KEY,
            label = "Mark of the current step",
            desc = "How the step that Polestar's arrow points at stands out. "
                .. "It has your accent, or your own color for the target bar from Polestar, "
                .. "made lighter where it would be hard to see. Works with DaylightUI's look.",
            search = "polestar step highlight outline bar color",
            values = {
                [THEIRS] = "Polestar's own line",
                bar = "Wide bar",
                fill = "Filled row",
                outline = "Outline",
            },
            order = { "outline", "fill", "bar", THEIRS },
            disabled = noLook,
        },
    },
    {
        default = false, -- Follow comes with the row above
        words = function()
            return sparkles() and active() and not API.MotionOn() and "The sparks rest: Motion effects is off." or nil
        end,
        row = {
            type = "toggle",
            key = SPARKS,
            label = "Moving sparks",
            desc = "Two sparks run round the current step, as on DaylightUI's main buttons. "
                .. "They go with every mark above, and rest while DaylightUI's Motion effects is off.",
            search = "polestar step glow animation lights",
            disabled = noLook,
        },
    },
}
