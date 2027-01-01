-- The Presets page (addons/Lustre/Presets/Page.lua): the tiles only show a look, the three buttons under the example,
-- the lines that say what happened, the switches, the player's own looks and looks as text.
local P = dofile("tests/stubs/presets.lua")
local Pages = dofile("tests/stubs/pages.lua")

local SHOWS = "Save how it is now in this look"

local function open(opts)
    local t = P.boot(Harness, opts)
    t.page = Pages.open(t.session, t.dui, "Lustre.presets")
    -- A button of the example, by its words.
    function t.button(words)
        t.page.refresh()
        for _, button in ipairs(t.dui.fake.buttons) do
            if button.text:GetText() == words and button:GetParent() == t.page.stage then
                return button
            end
        end
        error("no button " .. words)
    end
    function t.press(words)
        local button = t.button(words)
        assert(button:IsEnabled(), words .. " is gray")
        t.session:script(button, "OnClick")
        t.session:flush(200)
        t.page.refresh()
    end
    -- Later: past the moment in which a second click is only a double click.
    function t.wait(seconds)
        t.session.world.now = t.session.world.now + (seconds or 1)
    end
    function t.status()
        return string.match(t.page.now(), "\n(.*)$")
    end
    function t.box(label)
        for _, input in ipairs(t.dui.fake.inputs) do
            if input:GetParent() == t.page.row(label).host then
                return input
            end
        end
    end
    function t.said(label)
        t.page.refresh()
        local out = {}
        for _, text in ipairs(t.page.row(label).texts) do
            if text:IsShown() then
                out[#out + 1] = text:GetText()
            end
        end
        return table.concat(out, " | ")
    end
    function t.errors()
        return table.concat(t.session.world.errors, "\n")
    end
    return t
end

describe("The Presets page", function()
    it("shows a look on a click, and changes nothing", function()
        local t = open()
        local before, writes, saved = t.values(), #t.dui.fake.writes, P.copy(t.dui.fake.saved.Lustre)
        assert.equals(11, #t.page.tiles("Looks"))
        for _, look in ipairs(t.ns.PresetLooks) do
            t.page.click("Looks", look.name)
            assert.equals(look.name, t.page.title())
            assert.equals(look.name, t.page.checked("Looks"))
            assert.equals(look.line, string.match(t.page.now(), "^(.*)\n"))
        end
        assert.equals(writes, #t.dui.fake.writes)
        for key, value in pairs(t.values()) do
            assert.equals(before[key], value)
        end
        for key, value in pairs(t.dui.fake.saved.Lustre) do
            assert.equals(type(saved[key]), type(value))
        end
        assert.equals("You use no look from here now.", t.status())
        assert.equals("", t.errors())
    end)

    it("uses the look on show and takes it back", function()
        local t = open()
        assert.equals(false, t.button("Undo"):IsEnabled())
        t.page.click("Looks", "Neon Nights")
        t.press("Use this look")
        assert.equals("Using Neon Nights.", t.status())
        assert.equals("Lustre:neon", t.get("general", "shellStyle"))
        assert.is_nil(t.page.why())
        t.ns.Set("ring", "gem")
        assert.equals("Neon Nights, with changes of yours.", t.status())
        t.press("Undo")
        assert.equals("Your look is back. What you changed since then stays: Ring.", t.status())
        assert.equals("daylight", t.get("general", "shellStyle"))
        assert.equals(false, t.button("Undo"):IsEnabled())
    end)

    it("says what was not changed, and why", function()
        local t = open({ general = { motion = false } })
        t.page.click("Looks", "Wild Grove")
        t.press("Use this look")
        assert.equals(
            "Not changed: Window motion (animations are off in DaylightUI), "
                .. "Button glow (animations are off in DaylightUI).",
            t.page.why()
        )
        t.dui.fake.refuse["general.barTexture"] = "refused"
        t.page.click("Looks", "Deep Tide")
        t.press("Use this look")
        assert.equals("Nothing was changed, because DaylightUI refused the change.", t.page.why())
        t.page.click("Looks", "Deep Tide")
        assert.is_nil(t.page.why())
    end)

    it("waits for the end of a fight", function()
        local t = open()
        t.session:setCombat(true)
        assert.equals(false, t.button("Use this look"):IsEnabled())
        assert.equals("You can change your look after the fight.", t.page.why())
        local asked = t.dui.fake.refreshes
        t.session:setCombat(false)
        t.session:flush()
        assert.truthy(t.dui.fake.refreshes > asked) -- an open page hears it
        assert.equals(true, t.button("Use this look"):IsEnabled())
        t.page.close()
        asked = t.dui.fake.refreshes
        t.session:setCombat(true)
        t.session:setCombat(false)
        t.session:flush()
        assert.equals(asked, t.dui.fake.refreshes)
    end)

    it("is gray while it works, and says so", function()
        local t = open()
        local now = 0
        t.env.GetTimePreciseSec = function()
            now = now + 1
            return now
        end
        t.session:script(t.button("Use this look"), "OnClick")
        assert.equals("Changing your look...", t.status())
        assert.equals(false, t.button("Use this look"):IsEnabled())
        t.session:flush(500)
        assert.equals("Using Molten Forge.", t.status())
    end)

    it("has a switch for each part, and Reset page puts them back", function()
        local t = open()
        local shown, first = t.dui.fake.openPage("Lustre.presets"), t.page.rows[1].item
        assert.is_true(first.hidden())
        for label, on in pairs({ Borders = false, ["Lustre's looks color health and power"] = true }) do
            local item = t.page.row(label).item
            assert.equals("toggle", item.type)
            assert.equals(not on, item.default)
            t.dui.Options.Set(shown, item, on)
        end
        assert.equals("2 settings on this page are changed", first.label())
        assert.equals(false, t.ns.Presets.PartIsOn("borders"))
        assert.equals(true, t.ns.Get("presets.readyBars"))
        t.press("Use this look")
        assert.equals("daylight", t.get("general", "shellStyle"))
        for _, page in ipairs(t.dui.fake.modules.Lustre.options.pages) do
            if page.id == "presets" then
                page.resetAll()
            end
        end
        assert.equals(true, t.ns.Presets.PartIsOn("borders"))
        assert.equals(true, t.ns.Presets.PartIsOn("health"))
        assert.equals(false, t.ns.Get("presets.readyBars"))
        assert.equals("forge", t.ns.Get("presets.used"))
    end)

    local function resetPage(t)
        local shown, undo = t.dui.fake.openPage("Lustre.presets"), t.dui.Options.Undo
        undo.Run(shown, nil, "reset", shown.resetAll)
        t.session:flush()
        t.page.refresh()
        return undo
    end

    it("removes the player's own looks with Reset page, and its Undo brings them back", function()
        local t = open()
        t.ns.Set("ring", "gem")
        t.press("Save my look")
        t.ns.Set("presets.parts.borders", false)
        resetPage(t)
        assert.equals(0, #t.ns.Presets.Own())
        assert.is_nil(t.page.row("My looks"))
        assert.equals("Your looks were removed. Undo brings them back.", t.status())
        assert.equals("gem", t.ns.Get("ring"))
        t.press("Undo")
        assert.equals("Your looks are back.", t.status())
        assert.equals("gem", t.ns.Presets.Own()[1].set.ring)
        assert.equals(false, t.button("Undo"):IsEnabled())
        assert.equals("", t.errors())
    end)

    it("brings them back with DaylightUI's own Undo too, each reset with its looks", function()
        local t = open()
        t.press("Save my look")
        t.ns.Set("presets.parts.borders", false)
        resetPage(t)
        t.press("Save my look")
        local undo = resetPage(t)
        assert.equals(0, #t.ns.Presets.Own())
        undo.Back()
        assert.equals("own:2", t.ns.Presets.Own()[1].id)
        assert.equals(1, #t.ns.Presets.Own())
        undo.Back()
        assert.equals(2, #t.ns.Presets.Own())
        assert.equals(false, t.ns.Presets.PartIsOn("borders"))
        assert.equals("", t.errors())
    end)

    it("draws health, power and casts in the colors of the look, not in the accent", function()
        local t = open()
        local fake = t.dui.fake
        local red, green, blue = { 0.9, 0.1, 0.1 }, { 0.1, 0.9, 0.1 }, { 0.1, 0.1, 0.9 }
        fake.playerSets("UnitFrames", "colors.health", "custom")
        fake.playerSets("UnitFrames", "colors.healthColor", red)
        fake.playerSets("UnitFrames", "colors.power", "custom")
        fake.playerSets("UnitFrames", "colors.powerColor", green)
        fake.playerSets("UnitFrames", "casts.fill", "plain")
        fake.playerSets("UnitFrames", "casts.cast", blue)
        local drawn
        local blend = t.ns.Tints.Blend
        t.ns.Tints.Blend = function(canvas, stops, left, top, width, height, more)
            if more and more.texture == nil and not more.under or more and more.texture then
                drawn[#drawn + 1] = table.concat(stops[1], ",")
            end
            return blend(canvas, stops, left, top, width, height, more)
        end
        local picture = t.ns.PresetPicture.New(t.env.UIParent)
        local function colors(look)
            drawn = {}
            picture.Set(look)
            return table.concat(drawn, " ")
        end
        local all = "0.9,0.1,0.1 0.1,0.9,0.1 0.1,0.1,0.9"
        local mine = t.ns.Presets.Save()
        assert.equals(all, colors(mine))
        -- Another look for now: the saved one still shows its own.
        for _, path in ipairs({ "colors.healthColor", "colors.powerColor", "casts.cast" }) do
            fake.playerSets("UnitFrames", path, { 0.5, 0.5, 0.5 })
        end
        assert.equals(all, colors(mine))
        -- What a look leaves alone is drawn as it is now.
        local ready = colors(t.ns.Presets.Find("forge"))
        assert.equals("0.5,0.5,0.5 0.5,0.5,0.5", string.match(ready, "^%S+ %S+"))
        t.ns.Set("presets.readyBars", true)
        ready = colors(t.ns.Presets.Find("forge"))
        assert.falsy(string.find(ready, "0.5,0.5,0.5", 1, true))
        -- The bar on the tile of the player's look too; ours have their gradient there.
        drawn = {}
        t.page.refresh()
        assert.truthy(string.find(table.concat(drawn, " "), "0.9,0.1,0.1", 1, true))
        t.ns.Tints.Blend = blend
        assert.equals("", t.errors())
    end)

    it("says when a look was saved without the colors of health and power", function()
        local t = open({ db = { v = 1, next = 2, list = { { n = 1, name = "Old", set = { ring = "gem" } } } } })
        t.page.click("My looks", "Old")
        assert.truthy(t.page.why():find("without the colors of your health and power bars", 1, true))
        t.page.click(SHOWS)
        t.wait()
        t.page.click(SHOWS)
        assert.is_nil(t.page.why())
    end)

    it("saves, names, saves over and deletes a look of the player's", function()
        local t = open()
        assert.is_nil(t.page.row("My looks"))
        assert.is_nil(t.page.row("Name"))
        t.ns.Set("ring", "rope")
        t.press("Save my look")
        assert.equals("Saved as My look 1. You can use it on all your characters.", t.status())
        t.page.click("My looks", "My look 1")
        local box = t.box("Name")
        assert.equals("My look 1", box:GetText())
        box:SetFocus()
        t.session:type(box, "Rope")
        box:ClearFocus()
        t.session:flush()
        assert.equals("Rope", t.page.title())
        box:SetFocus()
        t.session:type(box, "No")
        t.session:script(box, "OnEscapePressed")
        t.session:flush()
        assert.equals("Rope", t.page.title())

        t.ns.Set("ring", "gem")
        t.page.click(SHOWS)
        assert.equals("rope", t.ns.Presets.Own()[1].set.ring)
        assert.equals("Click again to save over it", t.page.row(SHOWS).control.text:GetText())
        t.wait()
        t.page.click(SHOWS)
        assert.equals("gem", t.ns.Presets.Own()[1].set.ring)

        t.page.click("Delete this look")
        t.page.click("My looks", "Rope") -- another click in between: it asks again
        t.wait()
        t.page.click("Delete this look")
        assert.equals(1, #t.ns.Presets.Own())
        t.wait()
        t.page.click("Delete this look")
        assert.equals(0, #t.ns.Presets.Own())
        assert.equals("Rope is deleted.", t.status())
        assert.is_nil(t.page.row("Name"))
        assert.equals("", t.errors())
    end)

    it("asks for the second click as DaylightUI does: amber, for 3 seconds, and not for a double click", function()
        local t = open()
        t.press("Save my look")
        t.page.click("My looks", "My look 1")
        local after = {}
        t.env.C_Timer.After = function(seconds, fn)
            after[#after + 1] = { seconds, fn }
        end
        local button = t.page.row("Delete this look").control
        local function color()
            return table.concat({ button.text:GetTextColor() }, ",", 1, 3)
        end
        local plain, amber = color(), table.concat(t.ns.API.Colors().WARN, ",", 1, 3)
        assert.is_true(plain ~= amber)
        t.page.click("Delete this look")
        assert.equals("Click again to delete", button.text:GetText())
        assert.equals(amber, color())
        t.page.click("Delete this look") -- a double click
        t.wait(0.2)
        t.page.click("Delete this look")
        assert.equals(1, #t.ns.Presets.Own())
        assert.equals("Click again to delete", button.text:GetText())
        assert.equals(1, #after)
        assert.equals(3, after[1][1])
        after[1][2]()
        t.page.refresh()
        assert.equals("Delete", button.text:GetText())
        assert.equals(plain, color())
        t.wait()
        t.page.click("Delete this look") -- it asks anew
        assert.equals(1, #t.ns.Presets.Own())
        after[1][2]() -- an old timer does not end the new question
        t.page.refresh()
        assert.equals("Click again to delete", button.text:GetText())
        t.page.close()
        t.page.reopen()
        assert.equals("Delete", button.text:GetText())
        t.page.click("Delete this look")
        t.wait()
        t.page.click("Delete this look")
        assert.equals(0, #t.ns.Presets.Own())
        assert.equals("", t.errors())
    end)

    it("does not say that a look was saved over while another is still being written", function()
        local t = open()
        t.ns.Set("ring", "rope")
        t.press("Save my look")
        t.page.click("My looks", "My look 1")
        t.page.click(SHOWS)
        local Places = t.ns.Places
        local busy = Places.Busy
        Places.Busy = function()
            return true
        end
        t.wait()
        t.page.click(SHOWS)
        Places.Busy = busy
        assert.truthy(t.status():find("Nothing was saved", 1, true))
        assert.equals("rope", t.ns.Presets.Own()[1].set.ring)
    end)

    it("says when there are thirty looks", function()
        local t = open()
        for _ = 1, 30 do
            t.ns.Presets.Save()
        end
        t.press("Save my look")
        assert.equals("You have 30 looks. Delete one first.", t.status())
        t.session:script(t.page.row("Bring in a look").control, "OnClick")
        assert.truthy(t.said("Bring in a look"):find("You have 30 looks", 1, true))
    end)

    it("shows a look as a text that cannot be changed, and brings one in", function()
        local t = open()
        t.ns.Set("ring", "rope")
        t.ns.Presets.Save()
        t.page.click("My looks", "My look 1")
        local box = t.box("Copy as text")
        assert.equals(false, box:IsShown())
        t.page.click("Copy as text")
        local text = box:GetText()
        assert.truthy(box:IsShown() and text:find("^!LUSTRE1!"))
        t.session:type(box, "x")
        assert.equals(text, box:GetText())
        t.page.click("Copy as text")
        assert.equals(false, box:IsShown())

        t.ns.Presets.Delete("own:1")
        local writes, into = #t.dui.fake.writes, t.box("Bring in a look")
        t.session:type(into, text:sub(1, -3))
        t.page.click("Bring in a look")
        assert.truthy(t.said("Bring in a look"):find("This is not a look from Lustre", 1, true))
        t.session:type(into, "!LUSTRE9!x")
        t.page.click("Bring in a look")
        assert.truthy(t.said("Bring in a look"):find("made with a newer Lustre", 1, true))
        assert.equals(0, #t.ns.Presets.Own())
        t.session:type(into, text)
        t.page.click("Bring in a look")
        assert.truthy(t.said("Bring in a look"):find("Added: My look 1. Click it to see it.", 1, true))
        assert.equals("", into:GetText())
        assert.equals("rope", t.ns.Presets.Own()[1].set.ring)
        assert.equals(writes, #t.dui.fake.writes)
        assert.equals("", t.errors())
    end)

    it("names the pack of a circle that is not there", function()
        local t = open({ db = { v = 1, next = 2, list = { { n = 1, name = "P", set = { circle = "pyre" } } } } })
        t.page.click("My looks", "P")
        assert.equals("This look uses a circle from Lustre Circles.", t.page.why())
    end)

    it("hides the two parts for texts where the game cannot pack", function()
        local t = open({
            before = function(_, session)
                session.env.C_EncodingUtil = nil
            end,
        })
        t.press("Save my look")
        t.page.click("My looks", "My look 1")
        assert.is_nil(t.page.row("Copy as text"))
        assert.is_nil(t.page.row("Bring in a look"))
    end)

    it("draws at every width", function()
        local t = open()
        t.ns.Presets.Save()
        t.page.click("My looks", "My look 1")
        t.page.click("Copy as text")
        for _, width in ipairs({ 300, 500, 640, 798, 1400 }) do
            t.page.resize(width, 120)
            assert.truthy(t.page.tall >= 96)
        end
        assert.equals("", t.errors())
    end)

    it("says so when DaylightUI has no settings for plugins", function()
        local session = Harness.new({ skipFiles = { "/Swatches%.lua$", "/Animations/" } })
        local dui = dofile("tests/stubs/daylightui.lua").install(session, { noSettings = true })
        local ns = session:load("Lustre")
        dui.fake.login()
        assert.is_nil(ns.ResetPresets)
        local page
        for _, one in ipairs(dui.fake.modules.Lustre.options.pages) do
            page = one.id == "presets" and one or page
        end
        assert.equals(false, page.groups[1].items[1].hidden())
        assert.equals(true, page.groups[1].items[2].hidden())
        assert.equals("", table.concat(session.world.errors, "\n"))
    end)
end)
