-- Small icons, other AddOns and the minimap with a border of their own (ADR-0127): how each is told, which goes first,
-- that they look as before until the player picks something, and that nothing runs without need.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)

local function boot(style, places, general)
    local saved = { borderColor = "color:azure:50", borderFor = {} }
    for place, id in pairs(places or {}) do
        saved.borderFor[place] = { style = id, color = "color:teal:50" }
    end
    return B.boot(style, {
        lustre = saved,
        general = general,
        before = function(dui)
            B.glow(dui)
            B.layouts(dui)
        end,
    })
end

local function set(t, place, name, value)
    t.ns.Set("borderFor." .. place .. "." .. name, value)
    t.session:flush() -- the light follows in the next frame
end

local function styleOn(s)
    return s.layer:IsShown() and s.style or "daylight"
end

-- A shell on a frame of this size. source: the file that made the frame.
local function shell(t, w, h, source, parent)
    local s, frame = t.shell(nil, parent)
    frame:SetSize(w, h)
    frame.source = source
    return s, frame
end

local function laid(t, s)
    t.Style.LayoutShell(s)
    return styleOn(s)
end

local RXP = "Interface/AddOns/RXPGuides/ActiveItemFrame.lua:120"

-- Our frame on a shell that hears of its size, or nil.
local function watcherOf(t, s)
    local frame = t.env.EnumerateFrames()
    while frame do
        if frame:GetParent() == s and frame:GetScript("OnSizeChanged") then
            return frame
        end
        frame = t.env.EnumerateFrames(frame)
    end
end

local function resize(t, s, frame, w, h)
    frame:SetSize(w, h)
    local watcher = watcherOf(t, s)
    if watcher then
        t.session:script(watcher, "OnSizeChanged", w, h)
    end
end

describe("small icons", function()
    it("are square and at most 56 wide, in a window as on a bar", function()
        local t = boot("Lustre:bezel", { small = "double" })
        local window = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        window.window = true
        assert.equals("Lustre:double", laid(t, (shell(t, 36, 36))))
        assert.equals("Lustre:double", laid(t, (shell(t, 56, 40))))
        assert.equals("Lustre:double", laid(t, (shell(t, 24, 24, nil, window))))
        assert.equals("Lustre:bezel", laid(t, (shell(t, 57, 57))))
        assert.equals("Lustre:bezel", laid(t, (shell(t, 50, 20)))) -- a bar
        assert.equals("Lustre:bezel", laid(t, (shell(t, 0, 0)))) -- not laid out yet
        assert.equals(nil, t.ns.bordersError)
    end)

    it("are never a unit's frame or a nameplate", function()
        local t = boot("Lustre:bezel", { small = "double" })
        local s, frame = shell(t, 40, 40)
        frame.unitToken = "raid1"
        assert.equals("Lustre:bezel", laid(t, s))
        frame.unitToken, frame.spec = nil, { key = "raid" } -- a raid cell nobody has taken yet
        assert.equals("Lustre:bezel", laid(t, s))
        local plate = t.shell({ look = { "Nameplates", "frameStyle" } })
        plate:GetParent():SetSize(40, 30)
        assert.equals("Lustre:bezel", laid(t, plate))
    end)

    it("are not told by a size nobody may read", function()
        local t = boot("Lustre:bezel", { small = "double" })
        local s, frame = shell(t, 36, 36)
        local secret = Harness.secret(36)
        frame.GetWidth = function()
            return secret
        end
        assert.equals("Lustre:bezel", laid(t, s))
        frame.GetWidth = nil
        resize(t, s, frame, 36, 36)
        assert.equals("Lustre:double", styleOn(s)) -- once it may
        frame.GetWidth = function()
            return secret
        end
        assert.equals("Lustre:double", laid(t, s)) -- as it was
        assert.equals(nil, t.ns.bordersError)
    end)

    it("are laid out again when the limit is crossed, and only then", function()
        local t = boot("Lustre:bezel", { small = "double" })
        local s, frame = shell(t, 36, 36)
        t.Style.LayoutShell(s)
        local layouts, layout = 0, t.Style.LayoutShell
        t.Style.LayoutShell = function(...)
            layouts = layouts + 1
            return layout(...)
        end
        resize(t, s, frame, 38, 38)
        assert.equals(0, layouts) -- (a border of 3 pixels at both sizes)
        resize(t, s, frame, 80, 80)
        assert.equals(1, layouts)
        assert.equals("Lustre:bezel", styleOn(s))
        resize(t, s, frame, 82, 82)
        assert.equals(1, layouts)
        resize(t, s, frame, 30, 30)
        assert.equals(2, layouts)
        assert.equals("Lustre:double", styleOn(s))
    end)

    it("are laid out again too when a paint asked first", function()
        local t = boot("Lustre:bezel", { small = "double" })
        local s, frame = shell(t, 0, 0)
        assert.equals("Lustre:bezel", laid(t, s))
        frame:SetSize(36, 36)
        t.Style.PaintShellColors(s)
        resize(t, s, frame, 36, 36)
        assert.equals("Lustre:double", styleOn(s))

        local secret = Harness.secret(36)
        frame.GetWidth = function()
            return secret
        end
        assert.equals("Lustre:double", laid(t, s)) -- as it was
        frame.GetWidth = nil
        resize(t, s, frame, 200, 80)
        assert.equals("Lustre:bezel", styleOn(s))
    end)

    it("lend no color to the page's picture of DaylightUI's own border", function()
        local t = boot("Lustre:bezel", { small = "double" })
        local passed = {}
        local pieces = t.ns.Tints.Pieces
        t.ns.Tints.Pieces = function(...)
            for i = 1, select("#", ...) do
                passed[(select(i, ...))] = true
            end
            return pieces(...)
        end
        local rest = select(2, t.Style.RestColorsOf(nil, true))
        assert.truthy(rest ~= t.Style.BAND) -- what DaylightUI's shaped icons get
        t.ns.Borders.Picture(t.env.UIParent, 100, 28).Set(nil)
        for value in pairs(passed) do
            assert.truthy(value ~= rest)
            assert.truthy(type(value) ~= "table" or value[1] ~= rest)
        end
    end)

    it("have a script on a shell only for the width while they follow, and none on a quiet button", function()
        local t = boot("Lustre:bezel", { addon = "double" })
        local s = shell(t, 36, 36)
        t.Style.LayoutShell(s)
        assert.truthy(watcherOf(t, s)) -- its border is thinner than DaylightUI's (ADR-0147)
        local large = shell(t, 300, 200)
        t.Style.LayoutShell(large)
        assert.equals(nil, watcherOf(t, large))
        set(t, "small", "style", "neon")
        t.Style.LayoutShell(s)
        assert.truthy(watcherOf(t, s))
        local quiet = shell(t, 36, 36)
        quiet.opts.quiet = true
        t.Style.LayoutShell(quiet)
        assert.equals(nil, watcherOf(t, quiet))
        assert.equals("Lustre:neon", styleOn(quiet))
        t.pick("daylight")
        set(t, "addon", "style", "same")
        set(t, "small", "style", "same")
        assert.equals(nil, watcherOf(t, s))
    end)

    it("give their color to DaylightUI's shaped icons, which ask without a name", function()
        local t = boot("Lustre:bezel", { small = "double" })
        assert.same(t.ns.Tints.Stops("color:teal:50")[1], (select(2, t.Style.RestColorsOf(nil, true))))
        assert.same(t.ns.Tints.Stops("color:azure:50")[1], (select(2, t.Style.RestColorsOf({}, true))))
        set(t, "small", "style", "same")
        assert.same(t.ns.Tints.Stops("color:azure:50")[1], (select(2, t.Style.RestColorsOf(nil, true))))
    end)

    it("stay what they are on an aura button in a fight, and change after it", function()
        local t = boot("Lustre:bezel", { small = "double" })
        local button = t.env.CreateFrame("AuraButton", nil, t.env.UIParent)
        local s, frame = shell(t, 36, 36, nil, button)
        t.Style.LayoutShell(s) -- the first tells that it is on one
        assert.equals("Lustre:double", laid(t, s))
        assert.equals(nil, watcherOf(t, s))
        t.session:setCombat(true)
        frame.GetWidth = function()
            error("locked")
        end
        rawset(s, "glowSeen", true) -- as DaylightUI leaves it
        set(t, "small", "style", "neon")
        assert.equals("Lustre:double", s.style)
        frame.GetWidth = nil
        t.session:setCombat(false)
        assert.equals("Lustre:neon", styleOn(s))
        assert.equals(nil, t.ns.bordersError)
    end)
end)

describe("other addons", function()
    it("are told by the file that made the frame, or one it lies on", function()
        local t = boot("Lustre:bezel", { addon = "double" })
        local s, frame = shell(t, 200, 80, RXP)
        assert.equals("Lustre:double", laid(t, s))
        assert.equals("Lustre:double", laid(t, (shell(t, 100, 20, "Interface/AddOns/DaylightUI/Widgets.lua:9", frame))))
        assert.equals("Lustre:double", laid(t, (shell(t, 200, 80, "Interface\\AddOns\\MagesTable_DUI\\UI.lua:60"))))
        for _, file in ipairs({
            "Interface/AddOns/DaylightUI/Style.lua:1330",
            "Interface/AddOns/DaylightUI_InfoPanel/Panel.lua:86",
            "Interface/AddOns/Blizzard_UIPanels_Game/Bank.xml:12",
            "Interface/AddOns/Lustre/Swatches.lua:3",
            "Interface/FrameXML/UIParent.xml:4",
        }) do
            assert.equals("Lustre:bezel", laid(t, (shell(t, 200, 80, file))))
        end
        assert.equals("Lustre:bezel", laid(t, (shell(t, 200, 80)))) -- the client does not say
    end)

    it("are not guessed when the answer is a secret or the frame is forbidden", function()
        local t = boot("Lustre:bezel", { addon = "double" })
        local s, frame = shell(t, 200, 80, Harness.secret(RXP))
        assert.equals("Lustre:bezel", laid(t, s))
        frame.source = RXP
        assert.equals("Lustre:double", laid(t, s)) -- it may say later
        local closed, theirs = shell(t, 200, 80, RXP)
        theirs._forbidden = true
        assert.equals("Lustre:bezel", laid(t, closed))
        assert.equals(nil, t.ns.bordersError)
    end)
end)

describe("the minimap", function()
    local function map(t)
        local s, panel = shell(t, 200, 260)
        local area = t.env.CreateFrame("Frame", nil, panel)
        return s, panel, area
    end

    it("is the box it lies in, and what lies on it", function()
        local t = boot("Lustre:bezel", { minimap = "double" })
        local s, _, area = map(t)
        t.env.Minimap:SetParent(area)
        assert.equals("Lustre:double", laid(t, s))
        assert.equals("Lustre:double", laid(t, (shell(t, 100, 20, nil, t.env.Minimap))))
        assert.equals("Lustre:bezel", laid(t, (shell(t, 200, 260))))
    end)

    it("is also what lies beside the map in its box: DaylightUI's drawer and its button", function()
        local t = boot("Lustre:bezel", { minimap = "double" })
        local _, _, area = map(t)
        local strip, frame = shell(t, 200, 60, nil, area)
        local cell = shell(t, 24, 24, nil, frame)
        assert.equals("Lustre:bezel", laid(t, strip))
        assert.equals("Lustre:bezel", laid(t, cell))
        t.env.Minimap:SetParent(area)
        t.session:flush(3) -- found late, as its box is
        assert.equals("Lustre:double", styleOn(strip))
        assert.equals("Lustre:double", styleOn(cell))
        t.env.Minimap:SetParent(t.env.UIParent) -- the game's own place: not all of the screen is the minimap
        assert.equals("Lustre:bezel", laid(t, strip))
        assert.equals("Lustre:bezel", laid(t, (shell(t, 200, 60))))
    end)

    it("is found when DaylightUI puts the map in the box after its layout", function()
        local t = boot("Lustre:bezel", { minimap = "double" })
        local s, _, area = map(t)
        assert.equals("Lustre:bezel", laid(t, s))
        t.env.Minimap:SetParent(area)
        t.session:flush(3)
        assert.equals("Lustre:double", styleOn(s))
        assert.equals(nil, t.ns.bordersError)
    end)
end)

describe("a part of windows and frames", function()
    it("looks as before until the player picks something", function()
        local t = boot("Lustre:bezel", { window = "neon", frame = "daylight" })
        local window = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        window.window = true
        assert.equals("Lustre:neon", laid(t, (shell(t, 30, 30, RXP, window))))
        assert.equals("daylight", laid(t, (shell(t, 30, 30, RXP))))
        assert.equals("frame", t.ns.Borders.Follows("small"))
        assert.equals("window", t.ns.Borders.Follows("addon"))
        assert.equals("frame", t.ns.Borders.Follows("minimap"))
        set(t, "frame", "style", "same")
        assert.equals("all", t.ns.Borders.Follows("small"))
    end)

    it("goes by small icons first, then other addons, then the minimap", function()
        local t = boot("Lustre:bezel", { small = "double", addon = "neon", minimap = "jewel" })
        local onMap = shell(t, 30, 30, RXP, t.env.Minimap)
        assert.equals("Lustre:double", laid(t, onMap))
        set(t, "small", "style", "same")
        assert.equals("Lustre:neon", laid(t, onMap))
        set(t, "addon", "style", "same")
        assert.equals("Lustre:jewel", laid(t, onMap))
        set(t, "minimap", "style", "same")
        assert.equals("Lustre:bezel", laid(t, onMap))
    end)

    it("can have Daylight Default, and be the only one with ours", function()
        local t = boot("Lustre:metal")
        local s = shell(t, 36, 36)
        assert.equals("Lustre:metal", laid(t, s))
        local before = t.dui.fake.styleRepaints
        set(t, "small", "style", "daylight")
        assert.truthy(t.dui.fake.styleRepaints > before)
        assert.equals("daylight", laid(t, s))
        assert.equals(t.Style.BAND, select(2, t.Style.RestColors(s)))
        t.pick("daylight")
        assert.equals(0, t.dui.fake.lookHooks())
        set(t, "small", "style", "bezel")
        assert.equals("Lustre:bezel", laid(t, s))
        assert.equals("daylight", laid(t, (shell(t, 200, 40))))
        set(t, "small", "style", "same")
        assert.equals(0, t.dui.fake.lookHooks())
        assert.equals("daylight", laid(t, s))
    end)

    it("asks no frame who made it while no part has a border of its own", function()
        local t = boot("Lustre:bezel", { window = "double" })
        local s, frame = shell(t, 36, 36)
        rawset(frame, "GetSourceLocation", function()
            error("asked for GetSourceLocation")
        end)
        assert.equals("Lustre:bezel", laid(t, s))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("has a light of its own, and splits none while it follows", function()
        local t = boot("Lustre:neon")
        assert.equals(1, #t.dui.fake.held)
        set(t, "small", "style", "bezel")
        local small, big = shell(t, 36, 36), shell(t, 200, 40)
        t.Style.LayoutShell(small)
        t.Style.LayoutShell(big)
        assert.equals(nil, t.dui.ShellGlow.Of(small))
        assert.equals("soft", t.dui.ShellGlow.Of(big).style)
        set(t, "small", "style", "same")
        assert.equals("soft", t.dui.fake.held[#t.dui.fake.held].values.glow) -- one for all again
        assert.equals(nil, t.ns.bordersError)
    end)
end)
