-- The list of the Bugs page: List.lua's pure rules, and what the page does with them (search, groups, folds,
-- the keys of the search box).
local ADDON = "!LightningBug"

local function boot()
    local session = Harness.new()
    session:boot({ ADDON })
    local ns = session.ns[ADDON]
    local function raise(message)
        session.env.geterrorhandler()(message)
        session:flush()
    end
    return session, ns, raise
end

local function words(ns, lines)
    local out = {}
    for i, line in ipairs(lines) do
        out[i] = line.heading and line.heading .. " " .. line.count or ns.Text.Words(line.problem.message)
    end
    return out
end

describe("the list", function()
    local function three()
        local session, ns, raise = boot()
        raise("Interface/AddOns/Foo/A.lua:1: one")
        raise("Interface/AddOns/Bar/Libs/LibThing/B.lua:2: two 100% [x]")
        raise("Interface/AddOns/Foo/C.lua:3: three")
        return session, ns, raise
    end

    it("groups by AddOn, the one with the latest problem first", function()
        local _, ns, raise = three()
        assert.are.same(
            { "Foo 2", "three", "one", "Bar 1", "two 100% [x]" },
            words(ns, (ns.List.Build(ns.Store.Problems(), { group = true })))
        )
        raise("Interface/AddOns/Bar/D.lua:4: four")
        local lines = ns.List.Build(ns.Store.Problems(), { group = true })
        assert.are.same({ "Bar 2", "four", "two 100% [x]", "Foo 2", "three", "one" }, words(ns, lines))
    end)

    it("is flat without groups, and has headings then only for pinned ones", function()
        local _, ns = three()
        assert.are.same({ "three", "two 100% [x]", "one" }, words(ns, (ns.List.Build(ns.Store.Problems(), {}))))
        ns.Store.Pin(ns.Store.Problems()[3], true)
        assert.are.same(
            { "Pinned 1", "one", "Other problems 2", "three", "two 100% [x]" },
            words(ns, (ns.List.Build(ns.Store.Problems(), {})))
        )
        assert.are.same(
            { "Pinned 1", "one", "Foo 1", "three", "Bar 1", "two 100% [x]" },
            words(ns, (ns.List.Build(ns.Store.Problems(), { group = true })))
        )
    end)

    it("finds every word, large or small, in the AddOn, the library, the message and the place", function()
        local _, ns = three()
        for text, count in pairs({
            [""] = 3,
            foo = 2,
            ["FOO one"] = 1,
            ["one foo"] = 1,
            libthing = 1,
            ["c.lua"] = 1,
            ["100% ["] = 1,
            ["%d"] = 0,
            ["foo bar"] = 0,
        }) do
            local lines, _, hidden = ns.List.Build(ns.Store.Problems(), { words = ns.List.Words(text) })
            assert.are.equal(count, #lines, text)
            assert.are.equal(3 - count, hidden.search)
        end
    end)

    it("does not look in the stack", function()
        local _, ns = three()
        local problem = ns.Store.Problems()[1]
        problem.stack = "Interface/AddOns/Secretive/X.lua:1"
        assert.are.equal(0, #ns.List.Build({ problem }, { words = { "secretive" } }))
    end)

    it("counts what each rule hides, and the new ones among them", function()
        local session, ns = three()
        session:fire("ADDON_ACTION_BLOCKED", "Foo", "Jump()")
        session:flush()
        ns.Store.Ignore(ns.Store.Problems()[4], "problem")
        local _, matched, hidden = ns.List.Build(ns.Store.Problems(), {
            kind = "error",
            words = { "three" },
            group = true,
            folded = { ["addon:Foo"] = true },
        })
        assert.are.equal(1, #matched)
        assert.are.same({ ignored = 1, filter = 1, search = 1, folded = 1, new = 3 }, hidden)
        assert.are.equal("1 hidden (3 new) by the filter, 1 by the search, 1 ignored", ns.List.HiddenWords(hidden))
        assert.is_false(ns.List.ShowsAll(hidden))
        assert.are.equal("2 ignored", ns.List.HiddenWords({ filter = 0, search = 0, ignored = 2, new = 0 }))
    end)

    it("takes problems with nothing in them, and secrets", function()
        local _, ns = boot()
        local lines = ns.List.Build({ {}, { message = Harness.secret("x"), addon = "Foo" } }, { words = { "foo" } })
        assert.are.equal(1, #lines)
    end)
end)

describe("the search box", function()
    local function open()
        local session, ns, raise = boot()
        raise("Interface/AddOns/Foo/A.lua:1: one")
        raise("Interface/AddOns/Bar/B.lua:2: two")
        raise("Interface/AddOns/Foo/C.lua:3: three")
        ns.Window.Show()
        return session, ns, ns.Window.Page("bugs"), raise
    end
    local function search(session, page, text)
        session:type(page.search, text)
        session:flush()
    end

    it("narrows the list, says how many it hides, and is empty at the next opening", function()
        local session, ns, page, raise = open()
        search(session, page, "bar")
        assert.are.equal("Bar", page.selected.addon)
        assert.are.equal(2, #page.lines)
        local _, line = ns.Window.Note()
        assert.are.equal("2 hidden by the search", line:GetText())
        raise("Interface/AddOns/New/A.lua:1: unseen")
        assert.are.equal("3 hidden (1 new) by the search", line:GetText())
        ns.Window.Show() -- nothing counts as read while the search hides something
        assert.are.equal(1, ns.Store.UnreadCount())
        search(session, page, "nothing like it")
        assert.is_nil(page.selected)
        assert.matches("matches the search", (ns.Window.Details()):GetText())
        ns.Window.Hide()
        ns.Window.Show()
        assert.are.equal("", page.search:GetText())
        assert.are.equal(0, ns.Store.UnreadCount())
        assert.are.equal("", line:GetText())
    end)

    it("moves through the list with the arrows, through the tabs with Tab, and copies with Enter", function()
        local session, ns, page = open()
        local function key(name, ...)
            session:script(page.search, name, ...)
        end
        page.search:SetFocus()
        local function at()
            return string.match(page.selected.message, "(%a+)$")
        end
        assert.are.equal("three", at())
        key("OnArrowPressed", "DOWN")
        assert.are.equal("one", at())
        key("OnArrowPressed", "DOWN") -- over the heading
        assert.are.equal("two", at())
        key("OnArrowPressed", "DOWN")
        assert.are.equal("two", at())
        key("OnArrowPressed", "UP")
        assert.are.equal("one", at())
        key("OnArrowPressed", "LEFT")
        assert.are.equal("one", at())
        assert.is_true(page.search:HasFocus())
        key("OnTabPressed")
        assert.are.equal("locals", page.tab)
        session.env.IsShiftKeyDown = function()
            return true
        end
        key("OnTabPressed")
        key("OnTabPressed")
        assert.are.equal("report", page.tab)
        key("OnEnterPressed")
        local edit = ns.Window.ReportBox() -- the copy dialog's
        assert.is_true(edit:HasFocus())
        assert.matches("^## Foo: `one`", edit:GetText())
    end)
end)

describe("a heading", function()
    it("folds its group until the window closes, and nothing counts as read meanwhile", function()
        local session, ns, raise = boot()
        raise("Interface/AddOns/Foo/A.lua:1: one")
        raise("Interface/AddOns/Foo/B.lua:2: two")
        ns.Window.Show()
        local row = ns.Window.Rows()[1]
        assert.are.equal("- Foo (2, 2 new)", row.heading:GetText()) -- new since the last look
        assert.is_nil(string.find(ns.Window.Rows()[2].label:GetText(), "Foo", 1, true)) -- the heading says it
        session:script(row, "OnClick", "LeftButton")
        assert.are.equal("+ Foo (2)", row.heading:GetText())
        assert.is_false(ns.Window.Rows()[2]:IsShown())
        raise("Interface/AddOns/Foo/C.lua:3: three")
        assert.are.equal("+ Foo (3, 1 new)", row.heading:GetText())
        ns.Window.Show()
        assert.are.equal(1, ns.Store.UnreadCount())
        ns.Window.Hide()
        ns.Window.Show()
        assert.is_true(ns.Window.Rows()[2]:IsShown())
        assert.are.equal(0, ns.Store.UnreadCount())
    end)

    it("goes away with /lbug group off, and each line names its AddOn again", function()
        local session, ns, raise = boot()
        raise("Interface/AddOns/Foo/A.lua:1: one")
        ns.Window.Show()
        session.env.SlashCmdList.LIGHTNINGBUG("group off")
        local row = ns.Window.Rows()[1]
        assert.is_not_nil(row.problem)
        assert.matches("Foo: one", row.label:GetText())
    end)
end)
