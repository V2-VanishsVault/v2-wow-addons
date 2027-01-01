-- The copy dialog (CopyDialog.lua): the text and the place for each row, the choice while the blame is not sure,
-- no name and no locals where they must not be, both looks, and the way back.
local Daylight = dofile("tests/LightningBug/daylight_fake.lua")

local ADDON = "!LightningBug"
local PAGE = "https://github.com/some-one/Foo"

local function open(styled, more)
    more = more or {}
    local session = Harness.new()
    session:boot({ ADDON })
    local ns = session.ns[ADDON]
    session.world.metadata.Foo = more.fields
        or {
            Version = "1.2",
            ["X-Github"] = PAGE,
            ["X-Discord"] = "https://discord.gg/foo",
            ["X-Curse-Project-ID"] = "1234",
        }
    session.world.metadata.Bar = { ["X-Website"] = "https://bar.example/" }
    session.world.loaded.Foo, session.world.loaded.Bar = true, true
    session.env.C_AddOns.GetAddOnDependencies = function() end
    ns.Report.Names = function()
        return { "Somebody" }
    end
    session.env.geterrorhandler()(more.message or "Interface/AddOns/Foo/Core.lua:12: Somebody broke it")
    session:flush()
    for key, value in pairs(more.problem or {}) do
        ns.Store.Problems("all")[1][key] = value
    end
    if styled then
        Daylight.install(session)
    end
    if more.prepare then
        more.prepare(ns, session)
    end
    ns.Window.Show()
    session:flush()
    return session, ns, (ns.Window.Page("bugs"))
end

local function rows(list)
    local out = {}
    for _, row in ipairs(list) do
        if row:IsShown() then
            out[#out + 1] = row.label:GetText()
        end
    end
    return out
end

-- Clicks the row of a kind of place and gives the box's text.
local function pick(d, kind)
    for _, row in ipairs(d.placeRows) do
        if row:IsShown() and row.value.kind == kind then
            row:Click()
            return d.box.edit:GetText()
        end
    end
    error("no row " .. kind)
end

local function has(text, part)
    assert.is_true(string.find(text, part, 1, true) ~= nil, part .. " is not in: " .. text)
end

local function pressCopy(session, edit)
    session.env.IsControlKeyDown = function()
        return true
    end
    session:script(edit, "OnKeyDown", "C")
    session:flush()
    session.env.IsControlKeyDown = function()
        return false
    end
end

for _, styled in ipairs({ false, true }) do
    describe("the copy dialog " .. (styled and "in DaylightUI's look" or "in the plain window"), function()
        it("opens on the text with Copy and on the best place with Report, ready for the copy keys", function()
            local _, ns, page = open(styled)
            assert.is_nil(page.dialog) -- made with the first press
            ns.Window.Copy()
            local d = page.dialog
            assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
            assert.are.equal("text", d.place.kind)
            assert.is_false(page.frame:IsShown())
            assert.is_true(d.box.edit:HasFocus())
            assert.is_true(d.box.edit._highlighted)
            has(d.box.edit:GetText(), "## Foo")
            assert.are.same(
                { "GitHub", "GitHub: known already?", "Discord", "CurseForge", "Just the text" },
                rows(d.placeRows)
            )
            ns.Window.Report()
            assert.are.equal("github", d.place.kind)
            assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
            assert.are.equal(styled and "daylight" or "plain", (ns.Window.Look()))
        end)
    end)
end

describe("the copy dialog's texts", function()
    it("belong to the place, without names, and a link stays under the limit", function()
        local _, ns, page = open(false, { problem = { stack = string.rep("Somebody [C]: in ?\n", 2000) } })
        page.said = "Somebody opened bags"
        ns.Window.Report()
        local d = page.dialog
        local link = pick(d, "github")
        has(link, PAGE .. "/issues/new?title=")
        has(link, "opened%20bags")
        assert.is_nil(string.find(link, "template=", 1, true))
        assert.is_nil(string.find(link, "lightning-bug=", 1, true))
        local search = pick(d, "search")
        has(search, PAGE .. "/issues?q=is%3Aissue")
        for _, kind in ipairs({ "github", "search", "discord", "curse", "text" }) do
            local text = pick(d, kind)
            assert.is_nil(string.find(text, "Somebody", 1, true), kind)
            if string.find(text, "^https") then
                assert.is_true(#text <= 8000, kind .. " " .. #text)
            end
        end
        assert.is_true(#pick(d, "discord") <= 2000)
    end)

    it("have the locals only in just the text, and only when ticked", function()
        local _, ns, page = open(false, { problem = { locals = "hidden_local = 1" } })
        ns.Window.Copy()
        local d = page.dialog
        local function inText(kind)
            return string.find(pick(d, kind), "hidden_local", 1, true) ~= nil
        end
        assert.is_false(inText("text"))
        d.localsChip.button:Click()
        assert.is_true(inText("text"))
        for _, kind in ipairs({ "github", "search", "discord", "curse" }) do
            assert.is_false(inText(kind), kind)
            assert.is_false(d.localsChip.button:IsShown())
        end
    end)

    it("are our own form for our AddOns", function()
        local _, ns, page = open(false, { message = "Interface/AddOns/Lustre/Core.lua:1: ours" })
        ns.Window.Report()
        assert.are.equal("ours", page.dialog.place.kind)
        has(page.dialog.box.edit:GetText(), "v2-wow-addons/issues/new?template=bug.yml")
    end)

    it("change to the place's address and back", function()
        local _, ns, page = open(false)
        ns.Window.Report()
        local d = page.dialog
        assert.is_false(d.addressButton:IsShown()) -- the box has a link already
        local report = pick(d, "discord")
        d.addressButton:Click()
        assert.are.equal("https://discord.gg/foo", d.box.edit:GetText())
        assert.is_true(d.box.edit:HasFocus())
        d.addressButton:Click()
        assert.are.equal(report, d.box.edit:GetText())
    end)

    it("say so when the AddOn names no place, and show the author's wish", function()
        local _, ns, page = open(false, { fields = {} })
        ns.Window.Report()
        assert.are.same({ "Just the text" }, rows(page.dialog.placeRows))
        has(page.dialog.notes:GetText(), "names no place")
        local _, ns2, page2 = open(false, { fields = { ["X-LightningBug-Note"] = "Your profile, please." } })
        ns2.Window.Copy()
        has(page2.dialog.notes:GetText(), "The author asks: Your profile, please.")
        local _, ns3, page3 = open(false, { fields = { ["X-LightningBug-Note"] = "|Hitem:1|hclick|h" } })
        ns3.Window.Copy()
        has(page3.dialog.notes:GetText(), "||Hitem:1||hclick||h")
    end)
end)

describe("the copy dialog's AddOn", function()
    it("is a choice only while the blame is not sure", function()
        local _, ns, page = open(false)
        ns.Window.Copy()
        assert.are.same({ "Foo 1.2" }, rows(page.dialog.addonRows))
        local _, ns2, page2 = open(false, {
            problem = { sure = false },
            prepare = function(inside)
                inside.Context.Others = function()
                    return { "Bar" }
                end
            end,
        })
        ns2.Window.Report()
        local d = page2.dialog
        assert.are.same({ "Foo", "Bar" }, rows(d.addonRows))
        d.addonRows[2]:Click()
        assert.are.same({ "Website", "Just the text" }, rows(d.placeRows))
        has(pick(d, "text"), "## Bar")
        assert.are.equal("Foo", ns2.Store.Problems("all")[1].addon) -- the stored problem stays as it was
    end)
end)

describe("the copy dialog's way back", function()
    it("is Back or Escape, and the next Escape closes the window", function()
        local session, ns, page = open(false)
        ns.Window.Copy()
        page.dialog.backButton:Click()
        assert.is_true(page.frame:IsShown())
        assert.is_false(page.dialog.IsOpen())
        ns.Window.Copy()
        session:script(page.dialog.box.edit, "OnEscapePressed")
        assert.is_true(page.frame:IsShown())
        assert.is_true(ns.Window.IsShown())
        session:key(ns.Window.Frame(), "ESCAPE")
        assert.is_false(ns.Window.IsShown())
    end)

    it("is not needed when the dialog fails: the report is copied from its tab, and the error kept", function()
        local _, ns, page = open(false, {
            prepare = function(ns)
                ns.CopyDialog.Make = function()
                    error("dialog broke", 0)
                end
            end,
        })
        ns.Window.Copy()
        assert.is_false(page.dialog)
        assert.is_true(page.box.edit:HasFocus())
        has(page.box.edit:GetText(), "## Foo")
        assert.are.equal(1, ns.Capture.internalErrors)
        ns.Window.Copy()
        assert.are.equal(1, ns.Capture.internalErrors) -- not tried again
    end)
end)

describe("a copy dialog that fails in its layout", function()
    it("goes away alone: at the first press and later, with the page and the copy still there", function()
        for _, later in ipairs({ false, true }) do
            local session, ns, page = open(false)
            local make = ns.CopyDialog.Make
            ns.CopyDialog.Make = function(...)
                local d = make(...)
                local real = d.Layout
                d.Layout = function(...)
                    if not later then
                        error("layout broke", 0)
                    end
                    return real(...)
                end
                return d
            end
            ns.Window.Copy()
            if later then
                page.dialog.Layout = function()
                    error("layout broke", 0)
                end
                ns.Window.Layout()
            end
            session:flush()
            assert.is_false(page.dialog)
            assert.is_true(page.frame:IsShown())
            assert.is_false((select(3, ns.Window.Page("bugs"))))
            assert.are.equal(1, ns.Capture.internalErrors)
            ns.Window.Copy()
            assert.is_true(page.box.edit:HasFocus())
            has(page.box.edit:GetText(), "## Foo")
        end
    end)
end)

describe("an earlier report", function()
    it("is remembered after the copy keys, not after a search or an address", function()
        local session, ns, page = open(false)
        ns.Window.Report()
        local d, problem = page.dialog, ns.Store.Problems("all")[1]
        pick(d, "search")
        pressCopy(session, d.box.edit)
        pick(d, "discord")
        d.addressButton:Click()
        pressCopy(session, d.box.edit)
        assert.is_nil(problem.reported)
        d.addressButton:Click()
        pressCopy(session, d.box.edit)
        assert.are.equal("discord", problem.reported.where)
        assert.are.equal("Copied. Now open the address and paste it.", d.hint:GetText())
        ns.Window.Escape()
        ns.Window.Copy()
        has(d.notes:GetText(), "You copied a report for this on")
    end)

    it("is dropped from the saved file when it is broken", function()
        local function load(reported)
            local session = Harness.new()
            session:boot({ ADDON })
            session.env.geterrorhandler()("Interface/AddOns/Foo/Core.lua:12: x")
            session:flush()
            session.ns[ADDON].Store.Problems("all")[1].reported = reported
            local again = Harness.new({ saved = session:logout() })
            again:boot({ ADDON })
            return again.ns[ADDON].Store.Problems("all")[1].reported
        end
        assert.is_nil(load("yes"))
        assert.is_nil(load({ t = "now" }))
        assert.are.equal("text", load({ t = 5, where = "text" }).where)
    end)
end)
