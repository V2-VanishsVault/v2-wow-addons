-- The tiles of Lightning Bug's window (Tiles.lua): what they say, the filter by kind and what it hides, the
-- picked problem's facts, how they wrap when the texts get larger or the room smaller, both looks, and that
-- a failure in them never takes the catching or the window's words away.
local Daylight = dofile("tests/LightningBug/daylight_fake.lua")

local ADDON = "!LightningBug"
local FOO = "Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value"

--- Boots with two errors (one seen three times) and one blocked action, and opens the window. `opts` goes to
--- the harness; `prepare(session, dui)` runs before the window opens.
local function open(styled, prepare, opts)
    local session = Harness.new(opts)
    session:boot({ ADDON })
    local raise = session.env.geterrorhandler()
    raise(FOO)
    raise(FOO)
    raise(FOO)
    raise("Interface/AddOns/Bar/A.lua:1: boom")
    session:fire("ADDON_ACTION_BLOCKED", "Baz", "Baz:Show()")
    session:flush()
    local dui = styled and Daylight.install(session) or nil
    if prepare then
        prepare(session, dui)
    end
    local ns = session.ns[ADDON]
    ns.Window.Show()
    return session, ns, dui
end

local function values(strip)
    local out = {}
    for i, tile in ipairs(strip.tiles) do
        out[i] = tile.value:GetText()
    end
    return out
end

local function labels(strip)
    local out = {}
    for i, tile in ipairs(strip.tiles) do
        out[i] = tile.label:GetText()
    end
    return out
end

local function shownRows(ns)
    local n = 0
    for _, row in ipairs(ns.Window.Rows()) do
        n = n + (row:IsShown() and row.problem and 1 or 0)
    end
    return n
end

--- The list's rows with a problem, without the headings of the groups.
local function problemRows(ns)
    local out = {}
    for _, row in ipairs(ns.Window.Rows()) do
        out[#out + 1] = row:IsShown() and row.problem and row or nil
    end
    return out
end

local function tip(session, tile)
    session:script(tile, "OnEnter")
    local text = table.concat(session.env.GameTooltip._lines, "\n")
    session:script(tile, "OnLeave")
    return text
end

local function has(text, part)
    assert.is_true(string.find(text, part, 1, true) ~= nil, "no '" .. part .. "' in: " .. text)
end

--- Each tile lies inside `width`, and none lies on another.
local function checkPlaces(places, width)
    local ends = {}
    for _, p in ipairs(places) do
        assert.is_true(p.width >= 1)
        assert.is_true(p.x >= (ends[p.row] or 0))
        assert.is_true(p.x + p.width <= width + 0.001)
        ends[p.row] = p.x + p.width
    end
    for _, right in pairs(ends) do
        assert.is_true(math.abs(right - width) < 0.001) -- every row fills the width
    end
end

for _, styled in ipairs({ false, true }) do
    describe("the tiles " .. (styled and "in DaylightUI's look" or "in the plain window"), function()
        it("show the counts of the list", function()
            local session, ns = open(styled)
            assert.are.equal(styled and "daylight" or "plain", (ns.Window.Look()))
            local top = ns.Window.Tiles()
            assert.are.same(
                { "Session since", "Problems", "Times seen", "Errors", "Blocked", "Warnings", "Catching" },
                labels(top)
            )
            local started = session.env.date("%H:%M", ns.Store.Stats().started)
            assert.are.same({ started, "3", "5", "2", "1", "0", "On" }, values(top))
            assert.are.equal("", (ns.Window.Note()):GetText())
            assert.are.equal(0, ns.Capture.internalErrors)
        end)

        it("filter the list with a click, say what is hidden, and show all with a second", function()
            local session, ns = open(styled)
            local top = ns.Window.Tiles()
            local _, hidden = ns.Window.Note()
            assert.are.equal("", hidden:GetText())
            top.tiles.blocked:Click()
            assert.are.equal(1, shownRows(ns))
            assert.are.equal("Baz", problemRows(ns)[1].problem.addon)
            assert.is_true(top.tiles.blocked.picked:IsShown())
            assert.is_false(top.tiles.error.picked:IsShown())
            assert.are.equal("2 hidden by the filter", hidden:GetText())
            assert.are.equal("3", top.tiles.problems.value:GetText()) -- the counts stay whole
            top.tiles.error:Click() -- straight to another kind
            assert.are.equal(2, shownRows(ns))
            assert.is_false(top.tiles.blocked.picked:IsShown())
            top.tiles.error:Click()
            assert.are.equal(3, shownRows(ns))
            assert.is_false(top.tiles.error.picked:IsShown())
            assert.are.equal("", hidden:GetText())
            session:flush()
            assert.are.equal(0, ns.Capture.internalErrors)
        end)

        it("say that a new problem came while the filter hides it, and show it after", function()
            local session, ns = open(styled)
            local top = ns.Window.Tiles()
            local edit = ns.Window.ReportBox()
            top.tiles.blocked:Click()
            ns.Window.CopyAs("github")
            local copy = edit:GetText()
            session.env.geterrorhandler()("Interface/AddOns/New/A.lua:1: new one")
            session:flush()
            local _, hidden = ns.Window.Note()
            assert.are.equal("3 hidden (1 new) by the filter", hidden:GetText())
            assert.are.equal("3", top.tiles.error.value:GetText())
            assert.are.equal(1, shownRows(ns))
            assert.are.equal(copy, edit:GetText()) -- the copy under way stays
            assert.is_true(edit:HasFocus())
            top.tiles.blocked:Click()
            assert.are.equal("New", problemRows(ns)[1].problem.addon)
            assert.are.equal(4, shownRows(ns))
        end)

        it("keep a hidden new problem new until the player could see it", function()
            local session, ns = open(styled)
            local top = ns.Window.Tiles()
            local _, hidden = ns.Window.Note()
            top.tiles.blocked:Click()
            session.env.geterrorhandler()("Interface/AddOns/New/A.lua:1: new one")
            session:flush()
            ns.Window.Show() -- "Open" in the button's menu, with the window open
            for _ = 1, 2 do -- to About and back
                for _, f in ipairs(session.world.frames) do
                    local label = type(f.text) == "table" and f.text.GetText and f.text:GetText() or f._text
                    if label == "About" or label == "Errors" and not f.label then
                        f:Click()
                        break
                    end
                end
            end
            assert.is_true(problemRows(ns)[1]:IsVisible())
            ns.Window.Refresh()
            assert.are.equal("3 hidden (1 new) by the filter", hidden:GetText())
            assert.are.equal(1, ns.Store.UnreadCount())
            ns.Window.Hide()
            ns.Window.Show() -- without the filter
            assert.are.equal(0, ns.Store.UnreadCount())
        end)

        it("are off again when the window opens the next time", function()
            local _, ns = open(styled)
            local top = ns.Window.Tiles()
            top.tiles.blocked:Click()
            ns.Window.Show() -- already open: the filter stays
            assert.are.equal(1, shownRows(ns))
            ns.Window.Hide()
            ns.Window.Show()
            assert.are.equal(3, shownRows(ns))
            assert.is_false(top.tiles.blocked.picked:IsShown())
        end)

        it("look clickable only when they are", function()
            local session, ns = open(styled)
            local top, facts = ns.Window.Tiles()
            for _, key in ipairs({ "error", "blocked", "warning" }) do
                local tile = top.tiles[key]
                assert.are.equal("Button", tile:GetObjectType())
                assert.are.equal(4, #tile.edges)
                assert.is_false(tile.hover:IsShown())
                session:script(tile, "OnEnter")
                assert.is_true(tile.hover:IsShown())
                has(table.concat(session.env.GameTooltip._lines, "\n"), "Click to show only these.")
                tile:Click()
                has(table.concat(session.env.GameTooltip._lines, "\n"), "Click again to show every kind.")
                tile:Click()
                session:script(tile, "OnLeave")
                assert.is_false(tile.hover:IsShown())
                assert.is_false(session.env.GameTooltip:IsShown())
            end
            for _, tile in ipairs({ top.tiles.session, top.tiles.problems, top.tiles.catching, facts.tiles.where }) do
                assert.is_nil(tile.edges)
                assert.is_nil(tile.hover)
                assert.is_false(tile._mouseClicks) -- a drag still moves the window
            end
        end)

        it(
            "have an edge in the color of their kind: red, orange and gold, brighter and thicker when it matters",
            function()
                local session, ns = open(styled)
                local top = ns.Window.Tiles()
                local function edge(key)
                    local line = top.tiles[key].edges[1]
                    local r, g, b, a = unpack(line._color)
                    return { r, g, b }, a, line:GetHeight()
                end
                for _, key in ipairs({ "error", "blocked", "warning" }) do
                    local tile = top.tiles[key]
                    local color, rest, thin = edge(key)
                    assert.are.same(ns.Tiles.EDGES.dark[key], color)
                    assert.is_true(rest < 1)
                    assert.are.equal(1, thin)
                    session:script(tile, "OnEnter")
                    assert.are.equal(1, (select(2, edge(key))))
                    session:script(tile, "OnLeave")
                    assert.are.equal(rest, (select(2, edge(key))))
                    tile:Click()
                    local kept, full, thick = edge(key)
                    assert.are.same(color, kept)
                    assert.are.equal(1, full)
                    assert.are.equal(2, thick)
                    assert.are.equal(2, tile.edges[3]:GetWidth())
                    tile:Click()
                    assert.are.equal(rest, (select(2, edge(key))))
                end
            end
        )

        it("are quiet at zero", function()
            local _, ns, dui = open(styled)
            local top = ns.Window.Tiles()
            local quiet, bad = { 0.5, 0.48, 0.44, 1 }, { 1, 0.45, 0.4, 1 }
            if styled then
                quiet = { dui.colors.OFF[1], dui.colors.OFF[2], dui.colors.OFF[3], 1 }
                bad = { dui.colors.BAD[1], dui.colors.BAD[2], dui.colors.BAD[3], 1 }
            end
            assert.are.same(quiet, top.tiles.warning.value._textColor)
            assert.are.same(bad, top.tiles.error.value._textColor)
            ns.Store.Clear()
            ns.Window.Refresh()
            assert.are.same(quiet, top.tiles.error.value._textColor)
            assert.are.same(quiet, top.tiles.problems.value._textColor)
        end)

        it("say the picked problem's facts, the whole of them in the tooltips", function()
            local session, ns = open(styled)
            local _, facts = ns.Window.Tiles()
            session:script(problemRows(ns)[3], "OnClick", "LeftButton")
            assert.are.same({ "AddOn", "Where", "Seen", "First", "Last" }, labels(facts))
            local problem = problemRows(ns)[3].problem
            local at = session.env.date("%H:%M", problem.first)
            assert.are.same({ "Foo", "Core.lua:12", "3", at, at }, values(facts))
            has(tip(session, facts.tiles.where), "Foo/Core.lua, line 12")
            has(tip(session, facts.tiles.seen), "3 of them this session.")
            has(tip(session, facts.tiles.first), ns.Text.Date(problem.first))
            local _, info = ns.Window.Details()
            assert.are.equal("", info:GetText())
        end)
    end)
end

describe("an empty list", function()
    it("says of which kind, and how to turn a kind on that is not recorded", function()
        local _, ns = open(false)
        local top, facts = ns.Window.Tiles()
        local meaning, info = ns.Window.Details()
        top.tiles.warning:Click()
        assert.are.equal("No warnings this session.", meaning:GetText())
        has(info:GetText(), "/lbug warnings on")
        has(info:GetText(), "again to show every kind")
        assert.is_false(facts.frame:IsShown())
        assert.are.equal("", (ns.Window.ReportBox()):GetText())
        ns.Store.Set("warnings", true)
        ns.Window.Refresh()
        assert.is_nil(string.find(info:GetText(), "/lbug", 1, true))
        ns.Store.Clear()
        ns.Window.Refresh()
        top.tiles.error:Click()
        assert.are.equal("No Lua errors this session.", meaning:GetText())
        top.tiles.error:Click()
        assert.are.equal("No problems this session.", meaning:GetText())
        assert.are.equal("", info:GetText())
    end)

    it("takes the hint back at once when the player types the command it names", function()
        local session, ns = open(false)
        ns.Window.Tiles().tiles.warning:Click()
        local _, info = ns.Window.Details()
        has(info:GetText(), "/lbug warnings on")
        session.env.SlashCmdList.LIGHTNINGBUG("warnings on")
        assert.is_nil(string.find(info:GetText(), "does not record", 1, true))
        session.env.SlashCmdList.LIGHTNINGBUG("warnings off")
        has(info:GetText(), "does not record")
    end)

    it("claims no oldest problem when none is saved", function()
        local session, ns = open(false)
        ns.Store.Clear()
        local cell = ns.Tiles.Summary(ns.Store.Problems("all"), "all").session
        assert.are.equal("-", cell.value)
        assert.is_nil(string.find(table.concat(cell.tip, "\n"), "oldest", 1, true))
        cell = ns.Tiles.Summary({}, "session").session
        assert.are.equal(session.env.date("%H:%M", ns.Store.Stats().started), cell.value)
    end)

    it("clears everything with Clear all, whatever the filter hides", function()
        local session, ns = open(true)
        ns.Window.Tiles().tiles.blocked:Click()
        for _, f in ipairs(session.world.frames) do
            if f.text and type(f.text) == "table" and f.text.GetText and f.text:GetText() == "Clear all" then
                f:Click()
                session.world.now = session.world.now + 1
                f:Click()
            end
        end
        assert.are.equal(0, #ns.Store.Problems("all"))
    end)
end)

describe("the Catching tile", function()
    it("says Off, with the notice, while BugGrabber holds the slot", function()
        local session = Harness.new()
        session:takeHandlerSlot("!BugGrabber", { global = "BugGrabber" })
        session:boot({ ADDON })
        local ns = session.ns[ADDON]
        ns.Window.Show()
        local tile = ns.Window.Tiles().tiles.catching
        assert.are.equal("Off", tile.value:GetText())
        has(tip(session, tile), "BugGrabber")
        assert.is_true((ns.Window.Notice()):IsShown())
        -- The notice stands below the tiles.
        local _, _, _, _, noticeY = (ns.Window.Notice()):GetPoint(1)
        local _, _, _, _, tilesY = ns.Window.Tiles().frame:GetPoint(1)
        assert.is_true(noticeY <= tilesY - ns.Window.Tiles().height)
    end)

    it("says Paused, and a line under the tiles says why and what to do", function()
        local session, ns = open(false)
        local page = ns.Window.Page("bugs")
        local function searchTop()
            return -(select(5, page.search:GetPoint(1)))
        end
        local before = searchTop()
        ns.Capture.maybePaused = true
        ns.Capture.dropped = 7
        ns.Window.Refresh()
        local tile = ns.Window.Tiles().tiles.catching
        assert.are.equal("Paused", tile.value:GetText())
        has(tip(session, tile), "/reload")
        local note = ns.Window.Note():GetText()
        has(note, "may have paused error reporting: /reload")
        has(note, "7 lost in a flood")
        assert.is_true(searchTop() > before) -- the list makes room for it
    end)
end)

describe("the session button", function()
    it("changes what the tiles count", function()
        local first = open(false)
        local session = Harness.new({ saved = first:logout() })
        session:boot({ ADDON })
        local ns = session.ns[ADDON]
        session.env.geterrorhandler()(FOO)
        session:flush()
        ns.Window.Show()
        local top, facts = ns.Window.Tiles()
        assert.are.equal("1", top.tiles.seen.value:GetText())
        assert.are.equal("4", facts.tiles.seen.value:GetText()) -- ever
        has(tip(session, facts.tiles.seen), "1 of them this session.")
        for _, f in ipairs(session.world.frames) do
            if f._text == "Session / all" then
                f:Click()
            end
        end
        assert.are.equal("All since", top.tiles.session.label:GetText())
        assert.are.equal("3", top.tiles.problems.value:GetText())
        assert.are.equal("6", top.tiles.seen.value:GetText())
    end)
end)

describe("the words of a tile", function()
    local session, ns = open(false)
    local Tiles = ns.Tiles

    it("shorten large counts to five letters at most", function()
        for n, text in pairs({
            [0] = "0",
            [9999] = "9999",
            [10000] = "10.0k",
            [99999] = "99.9k",
            [123456] = "123k",
            [4560000] = "4.5m",
        }) do
            assert.are.equal(text, Tiles.Number(n))
        end
    end)

    it("give the hour of today and the day of any other", function()
        local now = session.env.time()
        assert.are.equal(session.env.date("%H:%M", now), Tiles.When(now))
        assert.are.equal(session.env.date("%m-%d", now - 5 * 86400), Tiles.When(now - 5 * 86400))
        assert.are.equal("?", Tiles.When(nil))
    end)

    it("cope with a problem that has nothing, a secret message and an odd saved one", function()
        for _, problem in ipairs({
            {},
            { hidden = true, message = Harness.secret("x"), stack = Harness.secret("y") },
            { kind = "strange", count = "many", sessionCount = false, first = "then" },
        }) do
            local cells = Tiles.Facts(problem)
            assert.are.equal("Unknown", cells.addon.value)
            assert.are.equal("Unknown", cells.where.value)
            assert.are.equal("1", cells.seen.value)
            assert.are.equal("?", cells.first.value)
            assert.are.equal(1, Tiles.Count({ problem }, true).error)
        end
    end)

    it("never show a secret, and show a bar as itself", function()
        local strip = ns.Window.Tiles()
        local cells = Tiles.Summary({}, "session")
        cells.problems.value = Harness.secret("9")
        cells.seen.value = "a|b"
        strip.Set(cells)
        assert.are.equal("", strip.tiles.problems.value:GetText())
        assert.are.equal("a||b", strip.tiles.seen.value:GetText())
        strip.Layout(756)
    end)

    it("speak of one as one", function()
        local cells = Tiles.Summary({ { kind = "error", sessionCount = 1 } }, "session")
        assert.are.equal("1 problem this session", cells.problems.tip[1])
        cells = Tiles.Summary({ { kind = "error" }, { kind = "error" } }, "session")
        assert.are.equal("2 different problems this session", cells.problems.tip[1])
    end)

    it("count a forbidden action as blocked", function()
        assert.are.equal("blocked", Tiles.Kind({ kind = "forbidden" }))
        assert.are.equal(1, #Tiles.Only({ { kind = "forbidden" }, { kind = "error" } }, "blocked"))
    end)

    it("say likely when the AddOn is a guess, and keep the whole name for the tooltip", function()
        local cells = Tiles.Facts({ addon = "AVeryLongAddOnNameIndeed", lib = "LibFoo" })
        assert.are.equal("AddOn, likely", cells.addon.label)
        has(cells.addon.tip[1], "AVeryLongAddOnNameIndeed")
        has(table.concat(cells.addon.tip, "\n"), "LibFoo")
    end)
end)

describe("the room for the tiles", function()
    local _, ns = open(false)
    local Tiles = ns.Tiles

    it("is one even row of seven in the window", function()
        local needs = { 98, 65, 78, 52, 58, 65, 65 } -- the labels at 12 points, 0.55 a letter, and the margins
        local places, rows = Tiles.Place(Tiles.TOP, needs, 756)
        assert.are.equal(1, rows)
        assert.is_true(math.abs(places[1].width - places[4].width) <= 6) -- the last takes the rest
        checkPlaces(places, 756)
    end)

    it("wraps before it cuts, down to no room at all", function()
        local needs = { 150, 97, 118, 76, 86, 97, 97 }
        local before = 0
        for _, width in ipairs({ 756, 600, 420, 300, 120, 20 }) do
            local places, rows = Tiles.Place(Tiles.TOP, needs, width)
            assert.are.equal(7, #places)
            assert.is_true(rows >= before)
            before = rows
            checkPlaces(places, width)
            if width >= 300 then
                for i, place in ipairs(places) do
                    assert.is_true(place.width >= needs[i], width .. ": " .. i)
                end
            end
        end
    end)

    it("goes to the AddOn and the place among the facts, two rows when short", function()
        local needs = { 98, 110, 38, 53, 53 }
        local places, rows = Tiles.Place(Tiles.PROBLEM, needs, 474)
        assert.are.equal(1, rows)
        assert.are.equal(38, places[3].width)
        assert.is_true(places[2].width > places[1].width)
        checkPlaces(places, 474)
        places, rows = Tiles.Place(Tiles.PROBLEM, needs, 300)
        assert.are.equal(2, rows)
        checkPlaces(places, 300)
    end)

    it("wraps at every text scale DaylightUI has, and cuts no label or count", function()
        local _, styled, dui = open(true)
        local top, facts = styled.Window.Tiles()
        for _, scale in ipairs({ 0.7, 1, 1.1, 1.3, 1.6 }) do
            dui.scale = scale
            dui.fire("StyleChanged")
            for _, strip in ipairs({ top, facts }) do
                for i, tile in ipairs(strip.tiles) do
                    local room = tile:GetWidth() - 12
                    assert.is_true(tile.label:GetUnboundedStringWidth() <= room + 0.001, scale .. " label " .. i)
                    if strip == top or i > 2 then
                        assert.is_true(tile.value:GetUnboundedStringWidth() <= room + 0.001, scale .. " value " .. i)
                    end
                    local texts = tile.label:GetStringHeight() + tile.value:GetStringHeight()
                    assert.is_true(tile:GetHeight() >= texts)
                end
            end
            -- The list begins below them, and the window keeps its size.
            local _, _, _, _, y = styled.Window.Page("bugs").search:GetPoint(1)
            assert.are.equal(top.height + 8, -y)
            assert.are.equal(660, styled.Window.Frame():GetHeight())
        end
        assert.are.equal(0, styled.Capture.internalErrors)
    end)
end)

describe("the line under the list", function()
    it("says how many are new before the largest texts cut it", function()
        local session, ns, dui = open(true)
        ns.Window.Tiles().tiles.blocked:Click()
        session.env.geterrorhandler()("Interface/AddOns/New/A.lua:1: new one")
        session:flush()
        dui.scale = 1.6
        dui.fire("StyleChanged")
        local _, hidden = ns.Window.Note()
        local text = hidden:GetText()
        local _, last = string.find(text, "1 new", 1, true)
        assert.is_true(last * hidden:GetUnboundedStringWidth() / #text <= hidden:GetWidth())
    end)
end)

describe("a failure in the tiles", function()
    local function checkText(session, ns)
        local _, info = ns.Window.Details()
        has(info:GetText(), "AddOn: ")
        has(ns.Window.Note():GetText(), "Session 1:")
        assert.is_nil((ns.Window.Tiles()))
        assert.are.equal("Baz", problemRows(ns)[ns.Capture.internalErrors > 0 and 2 or 1].problem.addon)
        session.env.geterrorhandler()("Interface/AddOns/After/A.lua:1: still caught")
        session:flush()
        assert.are.equal("After", problemRows(ns)[1].problem.addon)
        ns.Window.Copy()
        assert.is_true((ns.Window.ReportBox()):HasFocus())
        assert.are.equal(0, #session.world.timers)
    end

    for _, styled in ipairs({ false, true }) do
        for _, broken in ipairs({ "Make", "Summary", "Facts", "Place", "Count" }) do
            it("in " .. broken .. " leaves the words" .. (styled and ", styled" or ""), function()
                local session, ns = open(styled, function(s)
                    s.ns[ADDON].Tiles[broken] = function()
                        error("broken " .. broken, 0)
                    end
                end)
                session:flush()
                assert.are.equal(styled and "daylight" or "plain", (ns.Window.Look()))
                assert.are.equal(1, ns.Capture.internalErrors)
                has(ns.Store.Problems()[1].message, "the window's tiles")
                checkText(session, ns)
            end)
        end
    end

    it("while a filter is on takes the filter away too", function()
        local session, ns = open(false)
        ns.Window.Tiles().tiles.blocked:Click()
        ns.Tiles.Summary = function()
            error("broken later", 0)
        end
        ns.Window.Refresh()
        session:flush()
        assert.are.equal(4, shownRows(ns)) -- the three, and the failure
    end)

    it("or without the file at all, the window works", function()
        local session, ns = open(false, nil, { skipFiles = { "/Tiles%.lua$" } })
        checkText(session, ns)
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("in a tooltip is recorded, and the tiles stay", function()
        local session, ns = open(false)
        session.env.GameTooltip.SetOwner = function()
            error("tooltip broke", 0)
        end
        local tile = ns.Window.Tiles().tiles.error
        session:script(tile, "OnEnter")
        assert.is_true(tile.hover:IsShown())
        assert.are.equal(1, ns.Capture.internalErrors)
        tile:Click()
        assert.are.equal(2, shownRows(ns))
    end)
end)

describe("the tiles in a fight", function()
    it("filter and lay out as ever, and call nothing the game refuses", function()
        local session, ns = open(true)
        session:setCombat(true)
        local top = ns.Window.Tiles()
        top.tiles.blocked:Click()
        assert.are.equal(1, shownRows(ns))
        session.env.geterrorhandler()("Interface/AddOns/New/A.lua:1: in a fight")
        session:flush()
        assert.are.equal(0, #session.world.restrictedCalls)
        assert.are.equal(0, ns.Capture.internalErrors)
    end)
end)

describe("the copy dialog", function()
    it("takes the place of the whole page, and gives it back", function()
        local session = Harness.new()
        session:boot({ ADDON })
        session.env.geterrorhandler()("Interface/AddOns/Lustre/A.lua:1: ours")
        session:flush()
        local ns = session.ns[ADDON]
        ns.Window.Show()
        local _, facts = ns.Window.Tiles()
        assert.is_true(facts.frame:IsVisible())
        ns.Window.Report()
        assert.is_false(facts.frame:IsVisible())
        ns.Window.Escape()
        assert.is_true(facts.frame:IsVisible())
        assert.is_true(ns.Window.IsShown())
    end)
end)

describe("the edges of the kinds", function()
    local function part(v)
        return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
    end
    local function light(c)
        return 0.2126 * part(c[1]) + 0.7152 * part(c[2]) + 0.0722 * part(c[3])
    end
    local function contrast(a, b)
        local x, y = light(a), light(b)
        return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
    end

    it("are the deeper colors on DaylightUI's light cards, and can be seen on both", function()
        local card = { 0.93, 0.91, 0.86 }
        local _, ns = open(true, function(_, dui)
            dui.cards.card = card
        end)
        local top = ns.Window.Tiles()
        for _, key in ipairs({ "error", "blocked", "warning" }) do
            local r, g, b = unpack(top.tiles[key].edges[1]._color)
            assert.are.same(ns.Tiles.EDGES.light[key], { r, g, b })
            assert.is_true(contrast({ r, g, b }, card) >= 3)
            assert.is_true(contrast(ns.Tiles.EDGES.dark[key], { 0.1, 0.1, 0.12 }) >= 4.5)
        end
    end)
end)
