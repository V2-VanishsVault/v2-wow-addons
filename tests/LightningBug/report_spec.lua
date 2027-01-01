-- Lightning Bug's Report link (ADR-0055): our AddOns' form, the URL's exact shape and
-- percent-encoding, the Markdown in it, trimming under the limit without splitting a UTF-8
-- character, no locals or names, and secrets never used. The window's Report button is tested
-- here too, in the plain window and in DaylightUI's look.

local Daylight = dofile("tests/LightningBug/daylight_fake.lua")
local ADDON = "!LightningBug"
local PREFIX = "https://github.com/V2-VanishsVault/v2-wow-addons/issues/new?template=bug.yml&title="

local function report()
    local session = Harness.new()
    session:load(ADDON)
    return session.ns[ADDON].Report, session
end

local function param(url, name)
    return string.match(url, "[?&]" .. string.gsub(name, "%-", "%%-") .. "=([^&]*)")
end

local function decode(s)
    return (string.gsub(s, "%%(%x%x)", function(h)
        return string.char(tonumber(h, 16))
    end))
end

--- True when the bytes are whole UTF-8 characters (no cut sequence at the end).
local function wholeUtf8(s)
    local i = 1
    while i <= #s do
        local c = string.byte(s, i)
        local n = c < 0x80 and 1 or c >= 0xF0 and 4 or c >= 0xE0 and 3 or c >= 0xC0 and 2 or nil
        if not n or i + n - 1 > #s then
            return false
        end
        for j = i + 1, i + n - 1 do
            local b = string.byte(s, j)
            if b < 0x80 or b > 0xBF then
                return false
            end
        end
        i = i + n
    end
    return true
end

describe("which problems can be reported", function()
    it("is our AddOns, surely or likely blamed", function()
        local Report = report()
        for _, folder in ipairs({ "Lustre", "GuideTandem", "Sundry", ADDON }) do
            assert.is_true(Report.CanReport({ addon = folder, sure = true }), folder)
            assert.is_true(Report.CanReport({ addon = folder, sure = false }), folder .. " (likely)")
        end
    end)

    it("is never another AddOn, an unknown one or no problem", function()
        local Report = report()
        assert.is_false(Report.CanReport({ addon = "SomeAddOn", sure = true }))
        assert.is_false(Report.CanReport({ sure = false }))
        assert.is_false(Report.CanReport(nil))
        assert.is_nil(Report.Url({ addon = "SomeAddOn", message = "x" }, {}))
        assert.is_false(Report.CanReport({ addon = Harness.secret("Lustre") }))
    end)

    it("leaves out an error in a library another AddOn embeds, one of ours included (ADR-0055)", function()
        local Report, session = report()
        local Text = session.ns[ADDON].Text
        for _, carried in ipairs({ "Lustre", "LibDBIcon-1.0" }) do
            local message = "Interface/AddOns/SomeAddOn/Libs/" .. carried .. "/Core.lua:9: boom"
            local addon, sure, lib = Text.Blame(message, nil)
            assert.are.same({ "SomeAddOn", true, carried }, { addon, sure, lib })
            local problem = { addon = addon, sure = sure, lib = lib, message = message }
            assert.is_false(Report.CanReport(problem))
            assert.is_nil(Report.Url(problem, {}))
        end
        -- One of ours carrying a library is still ours.
        assert.are.equal("Lightning Bug", Report.Label({ addon = ADDON, lib = "LibDBIcon-1.0" }))
    end)

    it("offers the same AddOns as the bug form's dropdown, spelled the same", function()
        local file = assert(io.open(".github/ISSUE_TEMPLATE/bug.yml", "rb"))
        local form = file:read("*a")
        file:close()
        local list = assert(string.match(form, "id: addon\n.-\n      options:\n(.-)\n    validations:"))
        local options = {}
        for option in string.gmatch(list, "%- ([^\n]+)") do
            options[option] = true
        end
        assert.is_true(options["More than one, or not sure"]) -- the one that is no AddOn
        options["More than one, or not sure"] = nil
        local labels = {}
        for _, label in pairs(report().ADDONS) do
            labels[label] = true
        end
        assert.are.same(labels, options)
    end)

    it("uses the form's dropdown labels", function()
        local Report = report()
        assert.are.equal("Guide Tandem", Report.Label({ addon = "GuideTandem" }))
        assert.are.equal("Lightning Bug", Report.Label({ addon = ADDON }))
        assert.are.equal("Lustre", Report.Label({ addon = "Lustre" }))
        assert.is_nil(Report.Label({ addon = "DaylightUI" })) -- not ours to take reports for
        local url = Report.Url({ addon = "GuideTandem", message = "x" }, {})
        assert.are.equal("Guide%20Tandem", param(url, "addon"))
        url = Report.Url({ addon = ADDON, message = "x" }, {})
        assert.are.equal("Lightning%20Bug", param(url, "addon"))
    end)
end)

describe("the URL", function()
    it("has the exact shape, order and encoding", function()
        local Report, session = report()
        session.world.metadata.Lustre = { Version = "0.3.0" }
        local url = Report.Url({
            addon = "Lustre",
            sure = true,
            message = "Interface/AddOns/Lustre/Core.lua:12: bad é: x",
            stack = "Interface/AddOns/Lustre/Core.lua:12: in function 'Run'\r\n[C]: in ?",
            count = 7,
            first = 1000,
            last = 2000,
        }, {})
        assert.are.equal(
            PREFIX
                .. "Lustre%3A%20bad%20%C3%A9%3A%20x"
                .. "&addon=Lustre"
                .. "&addon-version=0.3.0"
                .. "&client=1.60.1%20%2871427%29"
                .. "&what=%2A%2AWhat%20happened%2A%2A%0A%0A",
            string.match(url, "^.-&what=%%2A%%2AWhat%%20happened%%2A%%2A%%0A%%0A")
        )
        -- The Markdown a copy for GitHub has (ADR-0146).
        local text = decode(param(url, "what"))
        for _, piece in ipairs({
            "| AddOn | Lustre 0.3.0 |",
            "| Seen | 7 times |",
            "```text\nInterface/AddOns/Lustre/Core.lua:12: bad é: x\n```",
            "<summary>Stack</summary>\n\n```lua\nInterface/AddOns/Lustre/Core.lua:12: in function 'Run'\n[C]: in ?\n```",
            "**What I expected instead**",
        }) do
            assert.is_true(string.find(text, piece, 1, true) ~= nil, piece .. "\n---\n" .. text)
        end
        -- The form asks for these itself.
        assert.is_nil(string.find(text, "## ", 1, true))
        assert.is_nil(string.find(text, "What I was doing", 1, true))
        assert.is_nil(string.find(url, "%%[a-f]") or string.find(url, "%%%x[a-f]"), "lower-case hex")
    end)

    it("encodes every reserved byte and keeps the unreserved ones", function()
        local Report = report()
        assert.are.equal("Az09-._~", Report.Encode("Az09-._~"))
        assert.are.equal("%20%0A%7C%26%3D%3F%23%25%2B", Report.Encode(" \n|&=?#%+"))
        assert.are.equal("a%0Ab", Report.Encode("a\r\nb"))
        assert.are.equal("%E2%9C%93", Report.Encode("✓"))
    end)

    it("takes the version from the .toc, or says unknown", function()
        local Report, session = report()
        session.world.metadata.GuideTandem = { Version = "1.4.2" }
        assert.are.equal("1.4.2", Report.Version("GuideTandem"))
        assert.are.equal("unknown", Report.Version("Lustre")) -- the stub raises for an unknown AddOn
        session.world.metadata.Lustre = {}
        assert.are.equal("unknown", Report.Version("Lustre"))
        session.world.metadata.Lustre = { Version = "" }
        assert.are.equal("unknown", Report.Version("Lustre"))
        session.world.metadata.Lustre = { Version = Harness.secret("9.9.9") }
        assert.are.equal("unknown", Report.Version("Lustre"))
        assert.are.equal(session.ns[ADDON].VERSION, Report.Version(ADDON))
        local url = Report.Url({ addon = "Lustre", message = "x" }, {})
        assert.are.equal("unknown", param(url, "addon-version"))
    end)

    it("fills only fields the form has, and none that GitHub shows as code", function()
        local file = assert(io.open(".github/ISSUE_TEMPLATE/bug.yml", "rb"))
        local form = file:read("*a")
        file:close()
        local field = assert(string.match(form, "(id: what\n.-)\n  %- type"))
        assert.is_nil(string.find(field, "render:", 1, true))
        for _, id in ipairs({ "addon", "addon-version", "client" }) do
            assert.is_true(string.find(form, "id: " .. id .. "\n", 1, true) ~= nil, id)
        end
    end)

    it("never carries the locals", function()
        local Report = report()
        local url = Report.Url({
            addon = "Lustre",
            message = "Interface/AddOns/Lustre/A.lua:1: boom",
            stack = "Interface/AddOns/Lustre/A.lua:1: in main chunk",
            locals = "secretPassword = 'hunter2'\nself = <table>",
            count = 4242,
            first = 1765000000,
            last = 1765000001,
        }, {})
        local text = decode(url)
        assert.is_nil(string.find(text, "hunter2", 1, true))
        assert.is_nil(string.find(text, "secretPassword", 1, true))
        assert.is_nil(string.find(text, "Locals", 1, true))
    end)

    it("replaces the character's and realm's names with <me>", function()
        local Report = report()
        local url = Report.Url({
            addon = "Lustre",
            message = "Interface/AddOns/Lustre/A.lua:1: Tester of Test Realm broke",
            stack = "Interface/AddOns/Lustre/A.lua:1: in Tester",
        }, { "Tester", "Test Realm" })
        local text = decode(url)
        assert.is_nil(string.find(text, "Tester", 1, true))
        assert.is_nil(string.find(text, "Test Realm", 1, true))
        assert.is_not_nil(string.find(decode(param(url, "title")), "<me> of <me> broke", 1, true))
    end)

    it("replaces a name from another character of the account, remembered at its login", function()
        local alt = Harness.new()
        alt.world.playerName, alt.world.realmName = "Altoona", "Area 52"
        alt:boot({ ADDON })
        local saved = alt:logout()
        assert.are.same({ "Altoona", "Area 52", "Area52" }, saved.LightningBugDB.names)
        local main = Harness.new({ saved = saved })
        main:boot({ ADDON })
        local Report = main.ns[ADDON].Report
        -- Caught on Altoona, reported from Tester: Window passes only the names it has.
        local url = Report.Url({
            addon = "Lustre",
            message = "Interface/AddOns/Lustre/A.lua:1: no frame for Altoona",
            stack = "Interface/AddOns/Lustre/A.lua:1: in Altoona",
        }, {})
        local text = decode(url)
        assert.is_nil(string.find(text, "Altoona", 1, true))
        assert.is_not_nil(string.find(text, "no frame for <me>", 1, true))
        -- The copy (Text.Report through the window) scrubs it too.
        assert.is_true(main.ns[ADDON].Text.Report({ message = "Altoona" }, false, {
            names = Report.Names(),
        }) == "<me>\nProblem from unknown. Seen 1 time, first ?, last ?.")
        assert.are.same({}, main:errors())
    end)

    it("remembers only readable names of 2 to 64 bytes, once each, the newest 60", function()
        local session = Harness.new()
        session:boot({ ADDON })
        local Store = session.ns[ADDON].Store
        local before = #Store.Names()
        Store.RememberNames({ "Tester", "A", string.rep("x", 65), Harness.secret("Hidden"), 5, "Zo" })
        assert.are.equal(before + 1, #Store.Names())
        assert.are.equal("Zo", Store.Names()[#Store.Names()])
        for i = 1, 70 do
            Store.RememberNames({ "Name" .. i })
        end
        local names = Store.Names()
        assert.are.equal(60, #names)
        assert.are.equal("Name70", names[60])
        assert.are.same({}, session:errors())
    end)

    it("replaces the normalized realm in Name-Realm, as the client writes it", function()
        local Report, session = report()
        session.world.realmName = "Area 52"
        local url = Report.Url({
            addon = "Lustre",
            message = "Interface/AddOns/Lustre/A.lua:1: no unit Tester-Area52 or Friend-Area52",
        }, {})
        local text = decode(url)
        assert.is_nil(string.find(text, "Area52", 1, true))
        assert.is_not_nil(string.find(text, "no unit <me>-<me> or Friend-<me>", 1, true))
    end)

    it("replaces a 2-letter character name, as a whole word only", function()
        local Report, session = report()
        session.world.playerName = "Bo"
        local url = Report.Url({
            addon = "Lustre",
            message = "Interface/AddOns/Lustre/A.lua:1: Bo has no Bonus, Bo-TestRealm",
        }, {})
        local text = decode(param(url, "what"))
        assert.is_not_nil(string.find(text, "<me> has no Bonus, <me>-<me>", 1, true), text)
        assert.is_nil(string.find(text, "Bo ", 1, true))
    end)

    it("says (No message.) for a missing message that was not secret, in the body and the title", function()
        local Report = report()
        for _, problem in ipairs({
            { addon = "Lustre", message = nil },
            { addon = "Lustre", message = nil, unsupported = "table" },
        }) do
            local url = Report.Url(problem, {})
            local text = decode(url)
            assert.is_nil(string.find(text, Report.HIDDEN, 1, true))
            assert.is_not_nil(string.find(text, "```text\n(No message.)\n```", 1, true))
            assert.are.equal("Lustre: (No message.)", decode(param(url, "title")))
        end
        local hidden = Report.Url({ addon = "Lustre", hidden = true }, {})
        assert.are.equal("Lustre: " .. Report.HIDDEN, decode(param(hidden, "title")))
    end)

    it("never uses a secret message or stack", function()
        local Report = report()
        local url = Report.Url({
            addon = "Lustre",
            message = Harness.secret("Interface/AddOns/Lustre/A.lua:1: the secret words"),
            stack = Harness.secret("the secret stack"),
            hidden = true,
        }, {})
        assert.are.equal("string", type(url))
        local text = decode(url)
        assert.is_nil(string.find(text, "secret words", 1, true))
        assert.is_nil(string.find(text, "secret stack", 1, true))
        assert.is_not_nil(string.find(text, Report.HIDDEN, 1, true))
        assert.is_nil(string.find(text, "Stack", 1, true))
    end)

    it("keeps at most STACK_LINES stack lines and says it trimmed", function()
        local Report = report()
        local lines = {}
        for i = 1, 40 do
            lines[i] = "Interface/AddOns/Lustre/A.lua:" .. i .. ": in f"
        end
        local url = Report.Url({ addon = "Lustre", message = "x", stack = table.concat(lines, "\n") }, {})
        local text = decode(param(url, "what"))
        assert.is_not_nil(string.find(text, "A.lua:30:", 1, true))
        assert.is_nil(string.find(text, "A.lua:31:", 1, true))
        assert.matches("\n%(trimmed%)\n```\n", text)
    end)
end)

describe("trimming", function()
    it("drops stack lines first to stay under the limit", function()
        local Report = report()
        local lines = {}
        for i = 1, 30 do
            lines[i] = "Interface/AddOns/Lustre/A.lua:" .. i .. ": " .. string.rep("é", 60)
        end
        local url = Report.Url({ addon = "Lustre", message = "short message", stack = table.concat(lines, "\n") }, {})
        assert.is_true(#url <= Report.MAX_URL, tostring(#url))
        local text = decode(param(url, "what"))
        assert.matches("```text\nshort message\n```", text)
        assert.matches("\n%(trimmed%)\n```\n", text)
        assert.is_true(wholeUtf8(text))
    end)

    it("then cuts the message, never inside a UTF-8 character", function()
        local Report = report()
        for _, pad in ipairs({ "", "a", "ab" }) do
            local message = pad .. string.rep("ü€", 2000)
            local url = Report.Url({
                addon = "Lustre",
                message = message,
                stack = string.rep("Interface/AddOns/Lustre/A.lua:1: in f\n", 30),
            }, {})
            assert.is_true(#url <= Report.MAX_URL, tostring(#url))
            local text = decode(param(url, "what"))
            assert.matches(" %(trimmed%)\n```\n\n<details>\n<summary>Stack</summary>\n\n```lua\n%(trimmed%)\n```", text)
            assert.is_true(wholeUtf8(text))
            assert.is_true(wholeUtf8(decode(param(url, "title"))))
            assert.is_true(#decode(param(url, "title")) <= Report.TITLE_MAX)
        end
    end)

    it("Cut backs off to a character boundary", function()
        local Report = report()
        assert.are.equal("a", Report.Cut("aé", 2))
        assert.are.equal("aé", Report.Cut("aé", 3))
        assert.are.equal("", Report.Cut("€", 2))
        assert.are.equal("abc", Report.Cut("abc", 10))
    end)
end)

describe("the window's Report button", function()
    --- Opens the window with an error from `file` selected, in DaylightUI's look when `styled`.
    local function open(styled, file, prepare)
        local session = Harness.new()
        session:boot({ ADDON })
        local dui = styled and Daylight.install(session) or nil
        if prepare then
            prepare(session)
        end
        local ns = session.ns[ADDON]
        session.env.geterrorhandler()("Interface/AddOns/" .. file .. "/Core.lua:12: attempt to index a nil value")
        session:flush()
        ns.Window.Show()
        session:flush()
        return session, ns, dui
    end

    for _, styled in ipairs({ true, false }) do
        local which = styled and "in DaylightUI's look" or "in the plain window"

        it("shows for every AddOn's problems, " .. which, function()
            local _, ns = open(styled, "Lustre")
            local button = ns.Window.ReportButton()
            assert.is_not_nil(button)
            assert.is_true(button:IsShown())
            local _, ns2 = open(styled, "SomeAddOn")
            assert.is_true(ns2.Window.ReportButton():IsShown())
            assert.are.equal(0, ns.Capture.internalErrors)
            assert.are.equal(0, ns2.Capture.internalErrors)
        end)

        it("puts the link in the box, highlighted, with the hint, " .. which, function()
            local session, ns = open(styled, "Lustre", function(s)
                s.world.mac = true
            end)
            session:script(ns.Window.ReportButton(), "OnClick", "LeftButton")
            local edit, hint = ns.Window.ReportBox()
            local url = edit:GetText()
            assert.are.equal(PREFIX, string.sub(url, 1, #PREFIX))
            assert.is_true(edit:HasFocus())
            assert.is_true(edit._highlighted)
            assert.are.equal("Press Command+C to copy.", hint:GetText())
            -- Typing cannot change it (read-only), and it stays the link.
            session:type(edit, "oops")
            assert.are.equal(url, edit:GetText())
            assert.are.equal(0, ns.Capture.internalErrors)
        end)
    end

    it("is DaylightUI's button in its look, a plain one otherwise", function()
        local _, ns, dui = open(true, "Lustre")
        assert.are.equal(dui.buttons.Report, ns.Window.ReportButton())
        local _, plain = open(false, "Lustre")
        assert.are.equal("Report", plain.Window.ReportButton():GetText())
    end)

    it("gives the report back when a problem is selected again", function()
        local session, ns = open(false, "Lustre")
        ns.Window.Copy()
        local edit = ns.Window.ReportBox()
        local before = edit:GetText()
        ns.Window.Report()
        assert.are_not.equal(before, edit:GetText())
        ns.Window.Refresh() -- a new error leaves the link
        assert.are_not.equal(before, edit:GetText())
        session:script(ns.Window.Rows()[2], "OnClick", "LeftButton") -- below the heading
        ns.Window.Copy()
        assert.are.equal(before, edit:GetText())
    end)

    it("carries what the player was doing into the link, without their names", function()
        local session, ns = open(false, "Lustre")
        ns.Report.Names = function()
            return { "Somebody" }
        end
        ns.Window.Page("bugs").tabs.report.button:Click()
        session:type(ns.Window.Page("bugs").doing, "Somebody opened bags")
        ns.Window.Report()
        local url = ns.Window.ReportBox():GetText()
        assert.is_true(string.find(url, "opened%20bags", 1, true) ~= nil, url)
        assert.is_nil(string.find(url, "Somebody", 1, true))
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("has only the text for an AddOn that names no place", function()
        local _, ns = open(false, "SomeAddOn")
        ns.Window.Report()
        assert.matches("^## SomeAddOn", (ns.Window.ReportBox()):GetText())
    end)
end)

describe("an AddOn's version", function()
    it("is cut, so that a strange .toc cannot fill a link", function()
        local session = Harness.new()
        session:load("!LightningBug")
        session.world.metadata.Foo = { Version = string.rep("9", 9000) }
        local ns = session.ns["!LightningBug"]
        assert.are.equal(64, #ns.Report.Version("Foo"))
        local problem = { kind = "error", message = "Interface/AddOns/Foo/A.lua:1: x", addon = "Foo", sure = true }
        assert.is_true(#ns.Report.RepoUrl("a", "b", problem) <= ns.Report.MAX_URL)
    end)
end)
