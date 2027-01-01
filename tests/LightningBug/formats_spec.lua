-- What Copy gives (ADR-0146): Markdown for GitHub, one Discord message, plain text. Names scrubbed in
-- all of them, no text that can end its code block, the locals only when asked for, and the window's
-- row that picks a format.

local Daylight = dofile("tests/LightningBug/daylight_fake.lua")
local ADDON = "!LightningBug"

local function formats()
    local session = Harness.new()
    session:load(ADDON)
    session.world.metadata.Foo_Bar = { Version = "1.2" }
    return session.ns[ADDON].Formats, session
end

local function problem(changes)
    local out = {
        kind = "error",
        message = "Interface/AddOns/Foo_Bar/Core.lua:12: attempt to index a nil value (Tester)",
        stack = "Interface/AddOns/Foo_Bar/Core.lua:12: in function 'Run'\n[C]: in ?\n"
            .. "Interface/AddOns/Other/X.lua:1: in Tester\n",
        locals = "who = 'Tester'",
        addon = "Foo_Bar",
        sure = true,
        count = 2,
        first = 0,
        last = 60,
    }
    for key, value in pairs(changes or {}) do
        out[key] = value
    end
    return out
end

local function has(text, piece)
    assert.is_true(string.find(text, piece, 1, true) ~= nil, piece .. "\n--- not in ---\n" .. text)
end
local function hasNot(text, piece)
    assert.is_nil(string.find(text, piece, 1, true), piece)
end

local NAMES = { names = { "Tester" }, game = "WoW x" }

--- The list's rows with a problem, without the headings of the groups.
local function problemRows(ns)
    local out = {}
    for _, row in ipairs(ns.Window.Rows()) do
        out[#out + 1] = row:IsShown() and row.problem and row or nil
    end
    return out
end

describe("a copy for GitHub", function()
    it("has a title, plain words, a table, the message, the folded stack and a place to write", function()
        local Formats, session = formats()
        local text = Formats.Make("github", problem(), NAMES)
        assert.matches("^## Foo\\_Bar: `attempt to index a nil value %(<me>%)`\n", text)
        has(text, "**What happened**\n\nThe AddOn looked inside something that wasn't there")
        has(text, "**What I was doing**")
        has(text, "| Detail | Value |\n| --- | --- |\n| AddOn | Foo\\_Bar 1.2 |\n| Client | WoW 1.60.1 (71427)")
        has(text, "| Kind | Lua error |\n| Seen | 2 times |\n| First | ")
        has(text, "| Caught by | Lightning Bug " .. session.ns[ADDON].VERSION .. " |")
        has(text, "```text\nInterface/AddOns/Foo_Bar/Core.lua:12: attempt to index a nil value (<me>)\n```")
        has(
            text,
            "<details>\n<summary>Stack</summary>\n\n```lua\nInterface/AddOns/Foo_Bar/Core.lua:12: in function 'Run'"
        )
        has(text, "X.lua:1: in <me>\n```\n\n</details>")
        hasNot(text, "Locals")
        hasNot(text, "Tester")
    end)

    it("has the locals only when asked, scrubbed too", function()
        local Formats = formats()
        local text = Formats.Make("github", problem(), { names = { "Tester" }, locals = true })
        has(text, "<summary>Locals</summary>\n\n```lua\nwho = '<me>'\n```")
    end)

    it("keeps backticks, bars and line breaks from breaking out", function()
        local Formats = formats()
        assert.are.equal("````lua\na ``` b\n````", Formats.Block("a ``` b", "lua"))
        assert.are.equal("``a ` b``", Formats.Span("a ` b"))
        assert.are.equal("`` `x` ``", Formats.Span("`x`"))
        local text = Formats.Make("github", problem({ message = "x\n```\n</details> `", stack = "a\n`````\nb" }), NAMES)
        has(text, "````text\nx\n```\n</details> `\n````")
        has(text, "``````lua\na\n`````\nb\n``````")
    end)

    it("works without an AddOn, a message, a stack or a kind it knows", function()
        local Formats, session = formats()
        local text = Formats.Make("github", { hidden = true, kind = "odd" }, {})
        has(text, "| AddOn | unknown AddOn |")
        has(text, "| Seen | 1 time |")
        has(text, session.ns[ADDON].Report.HIDDEN)
        hasNot(text, "<details>")
        has(Formats.Make("github", problem({ addon = "Nobody", sure = false }), {}), "Nobody, version unknown (likely)")
        local secret = Formats.Make("github", problem({ message = Harness.secret("psst"), hidden = true }), {})
        hasNot(secret, "psst")
    end)
end)

describe("a copy for Discord", function()
    it("has bold words and one code block with the key lines, and nothing Discord does not show", function()
        local Formats = formats()
        local text = Formats.Make("discord", problem(), { names = { "Tester" }, locals = true })
        assert.matches("^%*%*Lua error in Foo\\_Bar 1%.2%*%*\n", text)
        has(text, "```lua\nInterface/AddOns/Foo_Bar/Core.lua:12: attempt to index a nil value (<me>)\n")
        has(text, "\nInterface/AddOns/Foo_Bar/Core.lua:12: in function 'Run'\n```\n**What I was doing:**")
        for _, piece in ipairs({ "<details>", "| --- |", "## ", "Tester", "who = ", "[C]" }) do
            hasNot(text, piece)
        end
    end)

    it("stays under 2,000 characters whatever the error holds, with its fence closed", function()
        local Formats = formats()
        for _, piece in ipairs({ "x", "é", "`", "```", "\1", "€|", "\255", "line\n" }) do
            local long = string.rep(piece, 3000)
            local text = Formats.Make(
                "discord",
                problem({
                    message = long,
                    addon = "A" .. string.rep("_", 300),
                    stack = string.rep("Interface/AddOns/Foo/A.lua:1: " .. string.rep(piece, 90) .. "\n", 40),
                }),
                {}
            )
            assert.is_true(#text <= Formats.DISCORD_MAX, piece .. ": " .. #text)
            local _, fences = string.gsub(text, "```", "")
            assert.are.equal(2, fences, piece)
        end
    end)

    it("cuts the message and then the player's own words when they alone are too long", function()
        local Formats = formats()
        for _, piece in ipairs({ "x", "*", "é", "世", "a " }) do
            local words = string.rep(piece, 300)
            local long = problem({
                message = string.rep("boom ", 400),
                addon = "A" .. string.rep("_", 300),
                stack = "",
                context = { zone = string.rep("_", 200), fight = true, up = 60 },
            })
            local text = Formats.Make("discord", long, { said = words })
            assert.is_true(#text <= Formats.DISCORD_MAX, piece .. ": " .. #text)
            has(text, "boom boom")
            assert.matches("%*%*What I was doing:%*%* .", text)
            local _, fences = string.gsub(text, "```", "")
            assert.are.equal(2, fences, piece)
        end
        has(Formats.Make("discord", problem(), { said = "Jumping" }), "**What I was doing:** Jumping")
    end)
end)

describe("a plain copy", function()
    it("is the report without marks, short or full, with the locals only when asked", function()
        local Formats = formats()
        local short = Formats.Make("plain", problem(), NAMES)
        hasNot(short, "Stack:")
        hasNot(short, "`")
        hasNot(short, "Tester")
        assert.matches("\n\nWhat I was doing:\n$", short)
        local full = Formats.Make("plain", problem(), { names = { "Tester" }, full = true })
        has(full, "Stack:\n")
        hasNot(full, "Locals:")
        has(Formats.Make("plain", problem(), { names = { "Tester" }, locals = true }), "Locals:\nwho = '<me>'")
    end)

    it("is not what an unknown format gives: that is GitHub's", function()
        local Formats = formats()
        assert.are.equal("github", Formats.Key("bbcode"))
        assert.matches("^## ", Formats.Make(nil, problem(), {}))
    end)
end)

describe("the window's copy formats", function()
    local function open(styled, saved)
        local session = Harness.new({ saved = saved })
        session:boot({ ADDON })
        local ns = session.ns[ADDON]
        ns.Store.Set("locals", true)
        local dui = styled and Daylight.install(session) or nil
        session.env.geterrorhandler()("Interface/AddOns/Foo/A.lua:1: first")
        ns.Store.Set("locals", false)
        session.env.geterrorhandler()("Interface/AddOns/Foo/B.lua:2: second")
        session:flush()
        ns.Window.Show()
        session:flush()
        return session, ns, dui
    end

    for _, styled in ipairs({ false, true }) do
        local which = styled and ", in DaylightUI's look" or ", in the plain window"

        it("copy at once in the picked format, and remember it" .. which, function()
            local session, ns = open(styled)
            assert.are.equal(styled and "daylight" or "plain", (ns.Window.Look()))
            local chips = ns.Window.Chips()
            local edit, hint = ns.Window.ReportBox()
            assert.is_true(chips.github.on)
            chips.discord.button:Click()
            assert.matches("^%*%*Lua error in Foo", edit:GetText())
            assert.is_true(edit:HasFocus())
            assert.is_true(edit._highlighted)
            assert.are.equal("Press Ctrl+C to copy.", hint:GetText())
            assert.is_true(chips.discord.on)
            assert.is_false(chips.github.on)
            assert.are.equal("discord", ns.Store.Get("format"))
            local _, again = open(styled, session:logout())
            assert.is_true(again.Window.Chips().discord.on)
            again.Window.Copy()
            assert.matches("^%*%*Lua error in Foo", (again.Window.ReportBox()):GetText())
            assert.are.equal(0, ns.Capture.internalErrors)
        end)

        it("take the locals only when ticked, for that problem only" .. which, function()
            local session, ns = open(styled)
            local rows, _, localsChip = problemRows(ns), ns.Window.Chips()
            local edit = ns.Window.ReportBox()
            ns.Window.CopyAs("github")
            assert.is_false(localsChip.button:IsShown()) -- the newest has none
            session:script(rows[2], "OnClick", "LeftButton")
            assert.is_true(localsChip.button:IsShown())
            ns.Window.CopyAs("github")
            hasNot(edit:GetText(), "Locals")
            localsChip.button:Click()
            has(edit:GetText(), "<summary>Locals</summary>")
            session:script(rows[1], "OnClick", "LeftButton")
            session:script(rows[2], "OnClick", "LeftButton")
            assert.is_false(localsChip.on)
            ns.Window.CopyAs("discord")
            assert.is_false(localsChip.button:IsShown())
        end)
    end

    it("stay after the copy keys, and say what comes next", function()
        local session, ns = open(false)
        local edit, hint = ns.Window.ReportBox()
        ns.Window.CopyAs("github")
        local copied = edit:GetText()
        hasNot(copied, "|cff")
        local function plain()
            return (string.gsub(string.gsub(edit:GetText(), "|cff%x%x%x%x%x%x", ""), "|r", ""))
        end
        local held = false
        session.env.IsControlKeyDown = function()
            return held
        end
        session:script(edit, "OnKeyDown", "C")
        session:flush()
        assert.is_true(edit:HasFocus())
        held = true
        session:script(edit, "OnKeyDown", "C")
        assert.matches("^## ", edit:GetText()) -- still there while the game copies
        session:flush()
        assert.are.equal(copied, plain())
        has(edit:GetText(), "|cff")
        assert.is_false(edit:HasFocus())
        assert.are.equal("Now paste it with Ctrl+V.", hint:GetText())
        ns.Window.CopyAs("github")
        edit:ClearFocus()
        assert.are.equal(copied, plain())
        assert.are.equal("", hint:GetText())
    end)

    it("leave the Report link alone while new errors arrive", function()
        local session, ns = open(false)
        session.env.geterrorhandler()("Interface/AddOns/Lustre/A.lua:1: ours")
        session:flush()
        session:script(problemRows(ns)[1], "OnClick", "LeftButton")
        ns.Window.Report()
        local edit = ns.Window.ReportBox()
        local link = edit:GetText()
        assert.matches("^https://", link)
        session.env.geterrorhandler()("Interface/AddOns/Foo/C.lua:3: third")
        session:flush()
        assert.are.equal(link, edit:GetText())
        assert.is_true(edit._highlighted)
        ns.Window.Copy()
        assert.matches("^## Lustre", edit:GetText())
    end)

    it("keep the copy while new errors arrive or keys are hit, and drop it for another problem", function()
        local session, ns = open(false)
        local edit = ns.Window.ReportBox()
        ns.Window.CopyAs("github")
        local copy = edit:GetText()
        session.env.geterrorhandler()("Interface/AddOns/Foo/C.lua:3: third")
        session:flush()
        assert.are.equal(copy, edit:GetText())
        edit._highlighted = false
        session:type(edit, "oops")
        assert.are.equal(copy, edit:GetText())
        assert.is_true(edit._highlighted)
        session:script(problemRows(ns)[1], "OnClick", "LeftButton")
        assert.is_false(edit:HasFocus())
        has(edit:GetText(), "third")
        hasNot(edit:GetText(), "B.lua")
        ns.Window.CopyAs("github")
        ns.Store.Clear()
        ns.Window.Refresh()
        assert.are.equal("", edit:GetText())
        local _, _, row = ns.Window.Chips()
        assert.is_false(row:IsShown())
        ns.Window.CopyAs("github")
        assert.are.equal("", edit:GetText())
        assert.are.equal(0, ns.Capture.internalErrors)
    end)
end)
