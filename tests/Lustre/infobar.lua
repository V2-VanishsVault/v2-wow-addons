-- Boots Lustre with the Info Bar and items made up by the spec, for the infobar_*_spec.lua files. Adds what the
-- shared stubs leave out: a tooltip that keeps its lines, places that count scale, and mouse buttons.
local Daylight = dofile("tests/stubs/daylightui.lua")

-- The runner gives Harness to the spec files alone, so a spec hands it on: dofile("tests/Lustre/infobar.lua")(Harness).
local Harness
local Info = {}

local SKIP = {
    "/Animations/",
    "/Swatches%.lua$",
    "/InfoBar/Items/",
    "/DayArc/Page%.lua$",
    "/Cursor/Page%.lua$",
    "/Banners/Page%.lua$",
    "/InfoBar/Page%.lua$",
    "/InfoBar/Icons%.lua$",
    "/InfoBar/Looks%.lua$",
    "/InfoBar/Recipes%.lua$",
    "/InfoBar/Ledger%.lua$",
    "/InfoBar/Prices%.lua$",
    "/InfoBar/Characters%.lua$",
}

local POINTS = {
    TOPLEFT = { 0, 1 },
    TOP = { 0.5, 1 },
    TOPRIGHT = { 1, 1 },
    LEFT = { 0, 0.5 },
    CENTER = { 0.5, 0.5 },
    RIGHT = { 1, 0.5 },
    BOTTOMLEFT = { 0, 0 },
    BOTTOM = { 0.5, 0 },
    BOTTOMRIGHT = { 1, 0 },
}

-- left, bottom, width, height in the screen's pixels. For regions with one point, or all of them.
local function rect(region, ui)
    local k = region:GetEffectiveScale()
    if region == ui then
        return 0, 0, ui:GetWidth() * k, ui:GetHeight() * k
    end
    local p = region._points and region._points[1]
    if not p then
        return nil
    end
    local l, b, w, h = rect(p[2] or region._parent, ui)
    if not l or p[1] == "ALL" then
        return l, b, w, h
    end
    local own, other = POINTS[p[1]], POINTS[p[3] or p[1]]
    local width, height = region:GetWidth() * k, region:GetHeight() * k
    return l + other[1] * w + (p[4] or 0) * k - own[1] * width,
        b + other[2] * h + (p[5] or 0) * k - own[2] * height,
        width,
        height
end
Info.rect = rect

local function tooltip(env)
    local tip = env.GameTooltip
    local setOwner = tip.SetOwner
    function tip.SetOwner(self, owner, anchor)
        self:Hide()
        setOwner(self, owner, anchor)
    end
    function tip.AddLine(self, left, _, _, _, wrap)
        table.insert(self._lines, { left = left, wrap = wrap })
    end
    function tip.AddDoubleLine(self, left, right)
        table.insert(self._lines, { left = left, right = right })
    end
    function tip.NumLines(self)
        return #self._lines
    end
    function tip.GetLeftLine(self, n)
        return self._lines[n] and env.UIParent -- a region to anchor to; which one does not matter here
    end
    function tip.SetMinimumWidth(self, width)
        self._minimum = width
    end
    --- The tooltip as text: one line each, the right side after " | ".
    function tip.text(self)
        local out = {}
        for i, line in ipairs(self._lines or {}) do
            out[i] = tostring(line.left) .. (line.right ~= nil and " | " .. tostring(line.right) or "")
        end
        return table.concat(out, "\n")
    end
end

--- opts.infoBar = saved settings of the Info Bar; opts.panel = false: no Info Panel; art = true: with Icons.lua and
--- Looks.lua; ledger = true: with Ledger.lua, which Day and Night needs; opts.before(ns) runs after the
--- files loaded and before login, to register items. Answers { session, dui, ns, IB, env, fake, seen = errors }.
function Info.boot(opts)
    opts = opts or {}
    local skip = {}
    for _, pattern in ipairs(SKIP) do
        local art = opts.art and (pattern:find("Icons", 1, true) or pattern:find("Looks", 1, true))
        if not (art or opts.ledger and pattern:find("Ledger", 1, true)) then
            skip[#skip + 1] = pattern
        end
    end
    local session = Harness.new({ skipFiles = skip })
    local env = session.env
    tooltip(env)
    local create = env.CreateFrame
    env.CreateFrame = function(...)
        local frame = create(...)
        local function in_own(i)
            return function(self)
                local r = { rect(self, env.UIParent) }
                return r[1] and r[i] / self:GetEffectiveScale()
            end
        end
        frame.GetLeft, frame.GetBottom = in_own(1), in_own(2)
        function frame.GetCenter(self)
            local l, b, w, h = rect(self, env.UIParent)
            local k = self:GetEffectiveScale()
            if l then
                return (l + w / 2) / k, (b + h / 2) / k
            end
        end
        return frame
    end
    local down = {}
    env.IsMouseButtonDown = function(button)
        return down[button] == true
    end
    local dui = Daylight.install(session, { saved = opts.infoBar and { Lustre = { infoBar = opts.infoBar } } or nil })
    if opts.panel ~= false then
        dui.fake.addInfoPanel()
    end
    local seen = {}
    env.geterrorhandler = function()
        return function(message)
            seen[#seen + 1] = message
        end
    end
    if opts.scale then
        dui.fake.scale = opts.scale
    end
    local ns = session:load("Lustre")
    local it = {
        session = session,
        world = session.world,
        env = env,
        dui = dui,
        fake = dui.fake,
        ns = ns,
        IB = ns.InfoBar,
        seen = seen,
        down = down,
    }
    --- One frame of the game while an item is dragged.
    function it.tick()
        for _, frame in ipairs(session.world.frames) do
            if frame:GetScript("OnKeyDown") and frame:GetScript("OnUpdate") and frame:IsVisible() then
                session:script(frame, "OnUpdate", 0.01)
            end
        end
    end
    if opts.before then
        opts.before(ns.InfoBar, it)
    end
    dui.fake.login()
    session:flush()
    return it
end

--- An item that shows a text, for IB.Register. more = other fields.
function Info.item(id, text, more)
    local item = {
        id = id,
        name = "The " .. id,
        label = id,
        icon = 134400,
        cells = function()
            return { { text = text or "1" } }
        end,
    }
    for key, value in pairs(more or {}) do
        item[key] = value
    end
    return item
end

--- Saved settings with the Info Bar on and these places: Info.saved({ b1 = { s1 = { "a" } } }, { bars = ... }).
function Info.saved(places, more)
    local out = { on = true, seeded = true, places = places or {} }
    for key, value in pairs(more or {}) do
        out[key] = value
    end
    return out
end

--- The button of an item on the screen, or nil.
function Info.frame(it, id)
    for _, bar in ipairs(it.IB.Shown()) do
        local frame = bar.view.FrameOf(id)
        if frame and frame:IsVisible() then
            return frame, bar
        end
    end
end

--- Puts the pointer on a spot of a region, given as a share of its width and height.
function Info.point(it, region, x, y)
    local l, b, w, h = rect(region, it.env.UIParent)
    it.world.cursor = { l + w * (x or 0.5), b + h * (y or 0.5) }
end

return function(harness)
    Harness = harness
    return Info
end
