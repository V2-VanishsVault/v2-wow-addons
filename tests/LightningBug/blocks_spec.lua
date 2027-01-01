-- The Blocks page and its table.
local ADDON = "!LightningBug"

local function open(prepare)
    local session = Harness.new()
    session:boot({ ADDON })
    local ns = session.ns[ADDON]
    session:fire("ADDON_ACTION_BLOCKED", "Foo", "CastSpellByName()")
    session:flush()
    session:setCombat(true)
    for _ = 1, 3 do
        session:fire("ADDON_ACTION_FORBIDDEN", "Bar", "RunMacroText()")
    end
    session:flush()
    session.env.geterrorhandler()("Interface/AddOns/Foo/A.lua:1: one")
    session:flush()
    if prepare then
        prepare(session, ns)
    end
    ns.Window.Open("blocks")
    return session, ns, ns.Window.Page("blocks")
end

local function texts(page)
    local out = {}
    for _, row in ipairs(page.table.rows) do
        if row:IsShown() then
            local cells = {}
            for i, cell in ipairs(row.cells) do
                cells[i] = cell:GetText()
            end
            cells[5] = nil -- the date
            out[#out + 1] = cells[1] .. "," .. cells[2] .. "," .. cells[3] .. "," .. cells[4] .. "," .. cells[6]
        end
    end
    return out
end

describe("the Blocks page", function()
    it("lists what the game refused, newest first, and nothing else", function()
        local _, ns, page = open()
        assert.are.same({ "Bar,RunMacroText(),forbidden,3,yes", "Foo,CastSpellByName(),blocked,1,no" }, texts(page))
        assert.matches("^The game refuses some actions", page.about:GetText())
        assert.is_false(page.turnOn:IsShown())
        assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
    end)

    it("reads the function out of a problem from before it was kept", function()
        local _, ns = open()
        for _, problem in ipairs(ns.Store.Problems()) do
            if problem.kind == "blocked" then
                assert.are.equal("CastSpellByName()", problem.call)
                problem.call = nil
                assert.are.equal("CastSpellByName()", ns.PageBlocks.Call(problem))
            end
        end
        assert.are.equal("Jump()", ns.PageBlocks.Call({ message = "[MACRO_ACTION_BLOCKED] Jump()" }))
        assert.are.equal("not known", ns.PageBlocks.Call({}))
    end)

    it("sorts by a column, and the other way round with a second click", function()
        local _, _, page = open()
        page.table.heads[1]:Click()
        assert.matches("^Bar", texts(page)[1])
        assert.are.equal("AddOn ^", page.table.heads[1].label:GetText())
        page.table.heads[1]:Click()
        assert.matches("^Foo", texts(page)[1])
    end)

    it("searches, and leaves out ignored ones and says how many", function()
        local session, ns, page = open()
        session:type(page.search, "MACRO")
        assert.are.equal(1, #texts(page))
        session:type(page.search, "zzz")
        assert.matches("matches the search", page.foot:GetText())
        session:type(page.search, "")
        ns.Store.Ignore(page.table.shown[1].problem, "problem")
        ns.Window.Refresh()
        assert.are.equal(1, #texts(page))
        assert.are.equal("1 ignored.", page.foot:GetText())
    end)

    it("shows all sessions or this one", function()
        local first = open()
        local session = Harness.new({ saved = first:logout() })
        session:boot({ ADDON })
        local ns = session.ns[ADDON]
        ns.Window.Open("blocks")
        local page = ns.Window.Page("blocks")
        assert.are.equal(2, #texts(page))
        page.sessionChip.button:Click()
        assert.are.equal(0, #texts(page))
        assert.matches("refused nothing this session", page.foot:GetText())
        assert.is_false(page.copyButton:IsShown())
    end)

    it("opens a problem on Bugs with a click", function()
        local session, ns, page = open()
        local problem = page.table.rows[2].item.problem
        session:script(page.table.rows[2], "OnClick", "LeftButton")
        assert.are.equal("bugs", (ns.Window.Current()))
        assert.are.equal(problem, ns.Window.Page("bugs").selected)
    end)

    it("copies the table for an author, and gives the list back", function()
        local _, ns, page = open()
        page.copyButton:Click()
        local text = page.box.edit:GetText()
        assert.is_true(page.box.edit:HasFocus())
        assert.is_true(string.find(text, "|| AddOn || What it tried ||", 1, true) ~= nil)
        assert.is_true(string.find(text, "|| Bar || RunMacroText() || forbidden || 3 ||", 1, true) ~= nil)
        assert.is_false(page.table.frame:IsShown())
        assert.are.equal("Press Ctrl+C to copy.", page.hint:GetText())
        page.copyButton:Click()
        assert.is_true(page.table.frame:IsShown())
        assert.is_false(page.box.scroll:IsShown())
        page.copyButton:Click()
        ns.Window.Hide()
        ns.Window.Open("blocks")
        assert.is_true(page.table.frame:IsShown())
    end)

    it("says when blocked actions are not listed, and offers the switch", function()
        local _, ns, page = open(function(_, ns)
            ns.Store.Set("blocked", false)
        end)
        assert.matches("does not list these now", page.about:GetText())
        page.turnOn:Click()
        assert.is_true(ns.Store.Get("blocked"))
        assert.is_false(page.turnOn:IsShown())
    end)
end)

describe("a table", function()
    local _, ns, page = open()
    local columns = ns.PageBlocks.COLUMNS

    it("drops the columns it needs least when it is narrow, and keeps them in the tooltip", function()
        local needs = {}
        for i, column in ipairs(columns) do
            needs[i] = column.least
        end
        local function keys(width)
            local out = {}
            for i, place in ipairs(ns.Table.Fit(columns, needs, width)) do
                out[i] = columns[place.index].key
                assert.is_true(place.x + place.width <= width + 1)
            end
            return table.concat(out, " ")
        end
        assert.are.equal("addon call kind times last fight", keys(756))
        assert.are.equal("addon call kind times last", keys(600))
        assert.are.equal("addon call kind times", keys(520))
        assert.are.equal("addon call times", keys(410))
        assert.are.equal("addon call times", keys(100))
        page.table.Layout(520, 200)
        assert.is_false(page.table.heads[6]:IsShown())
        local session = open()
        assert.is_not_nil(session)
    end)

    it("puts rows without a value last, both ways", function()
        local function row(value)
            return { sort = { a = value }, texts = {} }
        end
        for _, down in ipairs({ true, false }) do
            local rows = ns.Table.Sort({ row(nil), row(2), row(3), row(nil), row(1) }, "a", down)
            assert.are.equal(down and 3 or 1, rows[1].sort.a)
            assert.is_nil(rows[4].sort.a)
            assert.is_nil(rows[5].sort.a)
        end
    end)
end)
