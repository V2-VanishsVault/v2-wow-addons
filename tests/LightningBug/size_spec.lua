-- Lightning Bug's window at every size: nothing lies on anything else or leaves the window, in both looks and
-- at DaylightUI's text scales. And the corner to drag, the saved size and place, a broken saved one, and a
-- screen too low for the smallest window.
local Daylight = dofile("tests/LightningBug/daylight_fake.lua")
local Profiler = dofile("tests/LightningBug/profiler_fake.lua")
local Client = dofile("tests/LightningBug/client_fake.lua")

local ADDON = "!LightningBug"

local function boot(opts)
    opts = opts or {}
    local session = Harness.new({ saved = opts.saved })
    session:boot({ ADDON })
    local ns = session.ns[ADDON]
    if opts.screen then
        session.env.UIParent:SetSize(opts.screen[1], opts.screen[2])
    end
    local dui = opts.styled and Daylight.install(session) or nil
    if dui then
        dui.scale = opts.scale or 1
    end
    for i = 1, 30 do
        session.env.geterrorhandler()("Interface/AddOns/Foo" .. i % 7 .. "/File" .. i .. ".lua:1: boom")
    end
    session.env.geterrorhandler()("Interface/AddOns/Lustre/Core/Plugin.lua:3: attempt to index a nil value")
    session:fire("ADDON_ACTION_BLOCKED", "Foo1", "CastSpellByName()")
    session:flush()
    ns.Store.Ignore(ns.Store.Problems()[5], "problem")
    return session, ns, dui
end

local SIDES = {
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

--- Where a region is, from its anchors, whatever it hangs on: { left, top, right, bottom }.
local function rect(region)
    if region._name == "UIParent" then
        return { left = 0, top = region:GetHeight(), right = region:GetWidth(), bottom = 0 }
    end
    local isText = region._type == "FontString"
    local width = rawget(region, "_width") or isText and region:GetStringWidth() or 0
    local height = isText and region:GetStringHeight() or rawget(region, "_height") or 0
    local found = { {}, {} } -- along x and y: side (0, 0.5 or 1) -> where it is
    for _, p in ipairs(region._points) do
        local point, to, relative, x, y = p[1], p[2], p[3], p[4], p[5]
        if point == "ALL" then
            return rect(to or region._parent)
        end
        if type(to) == "number" then
            to, relative, x, y = nil, nil, to, relative
        end
        local other = rect(to or region._parent)
        local from, side = SIDES[relative or point], SIDES[point]
        found[1][side[1]] = other.left + from[1] * (other.right - other.left) + (x or 0)
        found[2][side[2]] = other.bottom + from[2] * (other.top - other.bottom) + (y or 0)
    end
    local function ends(at, size)
        if at[0] and at[1] then
            return at[0], at[1]
        elseif at[0] then
            return at[0], at[0] + size
        elseif at[1] then
            return at[1] - size, at[1]
        end
        return at[0.5] - size / 2, at[0.5] + size / 2
    end
    local left, right = ends(found[1], width)
    local bottom, top = ends(found[2], height)
    return { left = left, top = top, right = right, bottom = bottom }
end

--- The parts of the open page that must not touch, by name.
local function parts(ns)
    local key, tabs = ns.Window.Current()
    local dialog = (ns.Window.Page("bugs")).dialog
    local p, out = ns.Window.Page(), {}
    for name, tab in pairs(tabs) do
        out["page " .. name] = tab.button
    end
    local function add(name, region)
        if region and region:IsShown() and (region._type ~= "FontString" or (region:GetText() or "") ~= "") then
            out[name] = region
        end
    end
    if key == "bugs" and dialog and dialog.IsOpen() then
        for _, name in ipairs({ "title", "backButton", "left", "words", "address", "addressButton", "hint", "footer" }) do
            add(name, dialog[name])
        end
        for name, chip in pairs(dialog.formatChips) do
            add("chip " .. name, chip.button)
        end
        add("locals chip", dialog.localsChip.button)
        add("text", dialog.box.scroll)
    elseif key == "performance" then
        for _, minutes in ipairs({ 2, 10, 30 }) do
            add("last " .. minutes, p.minuteChips[minutes].button)
        end
        add("graph", p.graph.frame)
        add("status", p.status)
        add("always", p.alwaysRow)
        add("memory", p.memoryButton)
        add("table", p.table.frame)
        add("hint", p.hint)
    elseif key == "globals" then
        for _, name in ipairs({ "about", "again", "summary", "foot", "hint", "copyButton" }) do
            add(name, p[name])
        end
        add("expected chip", p.expectedChip.button)
        add("addons", p.addons.frame)
        add("names", p.names.frame)
        add("text", p.box.scroll)
    elseif key == "cvars" then
        for _, name in ipairs({ "about", "search", "again", "foot", "hint", "copyButton" }) do
            add(name, p[name])
        end
        add("differ chip", p.differChip.button)
        add("all chip", p.allChip.button)
        add("table", p.table.frame)
        add("text", p.box.scroll)
    elseif key == "bugs" then
        add("tiles", p.tiles.frame)
        add("facts", p.facts.frame)
        add("meaning", p.meaning)
        add("search", p.search)
        add("list", p.listArea)
        add("hidden", p.hiddenLine)
        add("ignored chip", p.ignoredChip.button)
        for name, tab in pairs(p.tabs) do
            add("tab " .. name, tab.button)
        end
        for i, tool in ipairs(p.tools) do
            add("tool " .. i, tool)
        end
        add("doing", p.doing)
        add("text", p.box.scroll)
        add("hint", p.hint)
        for _, name in ipairs({ "which", "clear", "ignore", "pin", "report", "copy" }) do
            add(name, p[name .. "Button"])
        end
    elseif key == "blocks" then
        add("about", p.about)
        add("search", p.search)
        add("all", p.allChip.button)
        add("session", p.sessionChip.button)
        add("table", p.table.frame)
        add("copy", p.copyButton)
        add("foot", p.foot)
        add("hint", p.hint)
        add("text", p.box.scroll)
    else
        add("list", p.scroll)
    end
    return out
end

local function check(ns, what)
    local all, names = {}, {}
    for name, region in pairs(parts(ns)) do
        all[name] = rect(region)
        names[#names + 1] = name
    end
    table.sort(names)
    local window = rect(ns.Window.Frame())
    for i, name in ipairs(names) do
        local a = all[name]
        local where = what .. ": " .. name
        assert.is_true(a.left >= window.left - 0.01 and a.right <= window.right + 0.01, where .. " leaves the sides")
        assert.is_true(a.top <= window.top + 0.01 and a.bottom >= window.bottom - 0.01, where .. " leaves the window")
        for k = i + 1, #names do
            local b = all[names[k]]
            local apart = a.right <= b.left + 0.01
                or b.right <= a.left + 0.01
                or a.bottom >= b.top - 0.01
                or b.bottom >= a.top - 0.01
            assert.is_true(apart, where .. " lies on " .. names[k])
        end
    end
end

local function resize(session, ns, width, height)
    session:script(ns.Window.Grip(), "OnMouseDown", "LeftButton")
    local frame = ns.Window.Frame()
    assert.are.equal("BOTTOMRIGHT", frame._sizing)
    frame:SetSize(width, height)
    session:script(frame, "OnSizeChanged", width, height)
    session:script(ns.Window.Grip(), "OnMouseUp", "LeftButton")
    assert.is_nil(frame._sizing)
end

describe("the window's parts", function()
    for _, case in ipairs({ { false, 1 }, { true, 1 }, { true, 1.5 } }) do
        for _, size in ipairs({ { 780, 600 }, { 980, 660 }, { 1600, 1000 } }) do
            local look = case[1] and "DaylightUI's look at text scale " .. case[2] or "the plain look"
            it("stay apart and inside at " .. size[1] .. " x " .. size[2] .. " in " .. look, function()
                local session, ns = boot({ styled = case[1], scale = case[2] })
                ns.Window.Show()
                assert.are.equal(case[1] and "daylight" or "plain", (ns.Window.Look()))
                resize(session, ns, size[1], size[2])
                local frame = ns.Window.Frame()
                assert.are.equal(size[1], frame:GetWidth())
                assert.is_true(frame:GetHeight() >= size[2])
                for _, tab in ipairs({ "stack", "locals", "context", "report" }) do
                    ns.Window.Page("bugs").tabs[tab].button:Click()
                    check(ns, tab)
                end
                ns.Window.CopyAs("github")
                check(ns, "copy on the tab")
                assert.is_true(ns.Window.Page("bugs").box.scroll:GetHeight() >= 100)
                for _, open in ipairs({ "Copy", "Report" }) do
                    ns.Window[open]()
                    check(ns, open)
                    assert.is_true(ns.Window.Page("bugs").dialog.box.scroll:GetHeight() >= 100)
                end
                local profiler = Profiler.install(session, { Foo = 0.4, ["A very long name of an AddOn, really"] = 1 })
                profiler.run(1)
                Client.install(session)
                for _, key in ipairs({ "blocks", "globals", "cvars", "performance", "settings" }) do
                    ns.Window.Open(key)
                    session:flush()
                    check(ns, key)
                end
                for _, key in ipairs({ "blocks", "globals", "cvars" }) do
                    ns.Window.Open(key)
                    session:flush()
                    local page = ns.Window.Page(key)
                    if key == "cvars" then
                        session:script(page.table.rows[1], "OnClick", "LeftButton")
                    end
                    assert.is_true(page.copyButton:IsShown())
                    page.copyButton:Click()
                    check(ns, key .. " while copying")
                end
                assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
            end)
        end
    end

    it("use the room: a wider list and more rows in a large window", function()
        local session, ns = boot()
        ns.Window.Show()
        local p = ns.Window.Page("bugs")
        assert.are.equal(294, p.search:GetWidth())
        local before = p.rowCount
        resize(session, ns, 1600, 1000)
        assert.are.equal(400, p.search:GetWidth())
        assert.is_true(p.rowCount > before + 10)
        resize(session, ns, 780, 600)
        assert.are.equal(270, p.search:GetWidth())
        assert.is_true(p.rowCount >= 6 and p.rowCount < before)
        for i = p.rowCount + 1, #p.rows do
            assert.is_false(p.rows[i]:IsShown())
        end
    end)
end)

describe("the window's size", function()
    it("is laid out at most once a frame while the corner is dragged", function()
        local session, ns = boot()
        ns.Window.Show()
        local p = ns.Window.Page("bugs")
        local real, count = p.Layout, 0
        p.Layout = function(...)
            count = count + 1
            return real(...)
        end
        local frame = ns.Window.Frame()
        session:script(ns.Window.Grip(), "OnMouseDown", "LeftButton")
        for width = 1000, 1050 do
            frame:SetSize(width, 700)
            session:script(frame, "OnSizeChanged", width, 700)
        end
        assert.are.equal(0, count)
        for _, f in ipairs(session.world.frames) do
            if f._scripts.OnUpdate and f:GetParent() == frame then
                session:script(f, "OnUpdate", 0.01)
                assert.is_nil(f._scripts.OnUpdate)
            end
        end
        assert.are.equal(1, count)
        assert.are.equal(1050, frame:GetWidth()) -- the size is the player's while they drag
    end)

    it("is skinned once, when the corner is let go", function()
        local session, ns, dui = boot({ styled = true })
        ns.Window.Show()
        assert.are.equal(1, #dui.skins)
        resize(session, ns, 1200, 800)
        assert.are.equal(2, #dui.skins)
        ns.Window.Refresh()
        assert.are.equal(2, #dui.skins)
    end)

    it("and its place are kept for the account, and a right-click on the corner forgets them", function()
        local session, ns = boot()
        ns.Window.Show()
        local frame = ns.Window.Frame()
        assert.are.equal(980, frame:GetWidth())
        assert.are.equal(660, frame:GetHeight())
        assert.are.equal((1920 - 980) / 2, frame:GetLeft())
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", session.env.UIParent, "TOPLEFT", 100, -50)
        session:script(frame, "OnDragStop")
        assert.are.same({ x = 100, y = 50 }, ns.Store.Data().window)
        resize(session, ns, 1200, 800)
        assert.are.same({ x = 100, y = 50, w = 1200, h = 800 }, ns.Store.Data().window)
        assert.are.equal(100, frame:GetLeft()) -- the top left corner stays

        local _, again = boot({ saved = session:logout() })
        again.Window.Show()
        local second = again.Window.Frame()
        assert.are.equal(1200, second:GetWidth())
        assert.are.equal(800, second:GetHeight())
        assert.are.equal(100, second:GetLeft())
        assert.are.equal(1080 - 50, second:GetTop())

        session:script(ns.Window.Grip(), "OnMouseUp", "RightButton")
        assert.is_nil(ns.Store.Data().window)
        assert.are.equal(980, frame:GetWidth())
        assert.are.equal((1920 - 980) / 2, frame:GetLeft())
    end)

    it("stays in the player's hand when an error comes in while they move it", function()
        local session, ns = boot()
        ns.Window.Show()
        local frame = ns.Window.Frame()
        local function drag()
            session:script(frame, "OnDragStart")
            assert.is_true(frame._moving)
            frame:ClearAllPoints()
            frame:SetPoint("TOPLEFT", session.env.UIParent, "TOPLEFT", 100, -50)
            session.env.geterrorhandler()("Interface/AddOns/Foo/New.lua:1: while moving")
            session:flush()
            ns.Window.Layout()
            assert.are.equal(100, frame:GetLeft())
        end
        drag()
        session:script(frame, "OnDragStop")
        assert.is_false(frame._moving)
        assert.are.same({ x = 100, y = 50 }, ns.Store.Data().window)
        session:script(ns.Window.Grip(), "OnMouseUp", "RightButton")
        assert.are.equal((1920 - 980) / 2, frame:GetLeft())

        drag()
        ns.Window.Hide() -- closed in the middle of it
        assert.is_false(frame._moving)
        assert.are.same({ x = 100, y = 50 }, ns.Store.Data().window)
        ns.Store.Data().window = nil
        ns.Window.Show()
        assert.are.equal((1920 - 980) / 2, frame:GetLeft())
    end)

    it("is sane whatever the saved file says", function()
        for _, broken in ipairs({
            "wide",
            { w = "x", h = {}, x = false, y = "0" },
            { w = 1, h = 1, x = -5000, y = -5000 },
            { w = 99999, h = 99999, x = 99999, y = 99999 },
            { w = 0 / 0, h = 0 / 0, x = 0 / 0, y = 0 / 0 },
        }) do
            local session = boot()
            local saved = session:logout()
            saved.LightningBugDB.window = broken
            local _, ns = boot({ saved = saved })
            ns.Window.Show()
            local frame = ns.Window.Frame()
            local r = rect(frame)
            assert.is_true(frame:GetWidth() >= 780 and frame:GetWidth() <= 1920)
            assert.is_true(frame:GetHeight() >= 600 and frame:GetHeight() <= 1080)
            assert.is_true(r.left >= 0 and r.right <= 1920 and r.top <= 1080 and r.bottom >= 0)
            assert.are.equal(0, ns.Capture.internalErrors)
        end
    end)

    it("grows when the page needs the room, and the limits of the corner follow", function()
        local _, ns = boot({ styled = true, scale = 1.5 })
        ns.Window.Show()
        local frame = ns.Window.Frame()
        assert.are.equal(780, frame._bounds[1])
        assert.is_true(frame._bounds[2] >= 600)
        assert.is_true(frame:GetHeight() >= frame._bounds[2])
        assert.are.same({ 1920, 1080 }, { frame._bounds[3], frame._bounds[4] })
    end)

    it("becomes smaller as a whole on a screen that is too low", function()
        local _, ns = boot({ screen = { 1000, 500 } })
        ns.Window.Show()
        local frame = ns.Window.Frame()
        assert.is_true(frame:GetScale() < 1)
        assert.is_true(frame:GetHeight() * frame:GetScale() <= 500)
        assert.is_true(frame:GetWidth() * frame:GetScale() <= 1000)
        local _, normal = boot()
        normal.Window.Show()
        assert.are.equal(1, normal.Window.Frame():GetScale())
    end)
end)
