-- The colors in the report: nothing but color is added, and a copy never has any.

local ADDON = "!LightningBug"

local STACK = table.concat({
    "```text",
    "Foo/Save.lua:949: can't index local 'kind' (a nil value)",
    "Lua error from Foo. Seen 2 times, first 2026-12-29 10:00:00, last 2026-12-29 10:01:00.",
    "",
    "Stack:",
    "[Interface/AddOns/Foo Bar/Core.lua]:305: in function 'Save'",
    '[string "@Interface/AddOns/Foo/Core.lua"]:12: in function <Interface/AddOns/Foo/Core.lua:10>',
    "[C]: ?",
    "",
    "Locals:",
    "self = <table> {",
    '  Frame2 = "a||b"',
    "  on = true",
    "}",
    "```",
}, "\n")

local function strip(s)
    s = string.gsub(s, "||", "\1") -- a doubled bar is text
    s = string.gsub(string.gsub(s, "|cff%x%x%x%x%x%x", ""), "|r", "")
    return (string.gsub(s, "\1", "||"))
end

describe("Lightning Bug's report colors", function()
    local session = Harness.new()
    session:boot({ ADDON })
    local ns = session.ns[ADDON]
    local H = ns.Highlight

    local function code(kind)
        local c = H.DARK[kind]
        return string.format(
            "|cff%02x%02x%02x",
            math.floor(c[1] * 255 + 0.5),
            math.floor(c[2] * 255 + 0.5),
            math.floor(c[3] * 255 + 0.5)
        )
    end
    local out = H.Report(STACK, H.DARK)
    local function has(kind, text)
        assert.is_true(string.find(out, code(kind) .. text .. "|r", 1, true) ~= nil, kind .. ": " .. text)
    end

    it("changes no letter of the text", function()
        assert.are.equal(STACK, strip(out))
        for _, text in ipairs({ "", "\n", "a\n\n", "'", "[", "||", "||12||nil||", "it's 'x" }) do
            assert.are.equal(text, strip(H.Report(text, H.LIGHT)))
        end
    end)

    it("tells files, lines, names and values apart", function()
        has("path", "Foo/Save.lua")
        has("number", "949")
        has("name", "'kind'")
        has("value", "nil")
        has("title", "Stack:")
        has("path", "[Interface/AddOns/Foo Bar/Core.lua]")
        has("path", '[string "@Interface/AddOns/Foo/Core.lua"]')
        has("path", "Interface/AddOns/Foo/Core.lua")
        has("number", "10")
        has("dim", "[C]")
        has("var", "self")
        has("var", "Frame2")
        has("name", '"a||b"')
        has("value", "true")
    end)

    it("leaves our own sentence with its dates alone", function()
        assert.is_true(string.find(out, "Seen 2 times, first 2026-12-29 10:00:00", 1, true) ~= nil)
    end)

    it("shows colors to read, and plain text as soon as the box can be copied from", function()
        session.env.geterrorhandler()("Interface/AddOns/Foo/Core.lua:12: attempt to index a nil value")
        session:flush()
        ns.Window.Show()
        session:flush()
        local edit = ns.Window.ReportBox()
        assert.is_true(string.find(edit:GetText(), "|cff", 1, true) ~= nil)
        ns.Window.CopyAs("github")
        assert.is_nil(string.find(edit:GetText(), "|cff", 1, true))
        edit:ClearFocus()
        assert.is_true(string.find(edit:GetText(), "|cff", 1, true) ~= nil)
        edit:SetFocus() -- a click into the box
        assert.is_nil(string.find(edit:GetText(), "|cff", 1, true))
        assert.are.equal(0, ns.Capture.internalErrors)
    end)

    it("shows the plain report when the colors fail, and keeps the error", function()
        local real = H.Report
        H.Report = function()
            error("no colors")
        end
        local edit = ns.Window.ReportBox()
        edit:ClearFocus()
        H.Report = real
        assert.is_true(string.find(edit:GetText(), "attempt to index a nil value", 1, true) ~= nil)
        assert.is_nil(string.find(edit:GetText(), "|cff", 1, true))
        assert.are.equal(1, ns.Capture.internalErrors)
    end)
end)
