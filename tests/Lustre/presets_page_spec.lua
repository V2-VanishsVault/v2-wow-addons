-- The Presets page (addons/Lustre/Presets/Page.lua): the tiles only show a look, the three buttons under the example,
-- the lines that say what happened, the switches, the player's own looks and looks as text.
local P = dofile("tests/stubs/presets.lua")
local Pages = dofile("tests/stubs/pages.lua")
local L = dofile("tests/stubs/layouts.lua")

local SHOWS = "Save how it is now in this preset"

-- layouts = true: with frames that can be moved (tests/stubs/layouts.lua).
local function open(opts, layouts)
    local t = (layouts and L or P).boot(Harness, opts)
    t.page = Pages.open(t.session, t.dui, "Lustre.presets")
    -- A button of the example, by its words, or nil. A picked kind has a check before them.
    function t.find(words)
        t.page.refresh()
        for _, button in ipairs(t.dui.fake.buttons) do
            local parent = button:GetParent()
            local inside = parent == t.page.stage or parent and parent:GetParent() == t.page.stage
            local own = (button.text:GetText() or ""):gsub("^|A.-|a ", "")
            if own == words and inside and button:IsShown() and parent:IsShown() then
                return button
            end
        end
    end
    function t.button(words)
        return t.find(words) or error("no button " .. words)
    end
    -- The box for the name of a new one.
    function t.naming()
        t.page.refresh()
        for _, input in ipairs(t.dui.fake.inputs) do
            local parent = input:GetParent()
            if parent:GetParent() == t.page.stage and parent:IsShown() then
                return input
            end
        end
    end
    function t.save(name, full)
        t.press("Save my look")
        if name then
            t.session:type(t.naming(), name)
        end
        if full then
            t.press("Full preset (includes layout)")
        end
        t.press("Save")
    end
    function t.press(words)
        local button = t.button(words)
        assert(button:IsEnabled(), words .. " is gray")
        t.session:script(button, "OnClick")
        t.session:flush(200)
        t.page.refresh()
    end
    -- A click without the time after it: a button that wants a second click still waits for it.
    function t.tap(words)
        t.session:script(t.button(words), "OnClick")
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
        t.save()
        t.ns.Set("presets.parts.borders", false)
        resetPage(t)
        assert.equals(0, #t.ns.Presets.Own())
        assert.is_nil(t.page.row("Look only"))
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
        t.save()
        t.ns.Set("presets.parts.borders", false)
        resetPage(t)
        t.save()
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
            -- Not what lies behind a bar, and not the 3D look on it.
            if more and not more.under and not string.find(tostring(more.texture), "light%-") then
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
        t.page.click("Look only", "Old")
        assert.truthy(t.page.why():find("without the colors of your health and power bars", 1, true))
        t.page.click(SHOWS)
        t.wait()
        t.page.click(SHOWS)
        assert.is_nil(t.page.why())
    end)

    it("says so about the tooltips too, only while Lustre's look is on them, until it is saved over", function()
        local t = open({ db = { v = 1, next = 2, list = { { n = 1, name = "Old", set = { ring = "gem" } } } } })
        t.page.click("Look only", "Old")
        assert.falsy(t.page.why():find("tooltip", 1, true))
        t.ns.Set("tooltips.on", true)
        t.page.refresh()
        assert.truthy(t.page.why():find("and without your tooltip settings", 1, true))
        t.ns.Presets.Save({ id = "own:1" })
        t.page.refresh()
        assert.falsy((t.page.why() or ""):find("tooltip", 1, true))
    end)

    it("says so about the textures of single frames too, only while a frame has one, until it is saved over", function()
        local t = open({ db = { v = 1, next = 2, list = { { n = 1, name = "Old", set = { ring = "gem" } } } } })
        t.page.click("Look only", "Old")
        assert.is_nil(t.page.why():find("single frames", 1, true))
        t.dui.fake.playerSets("UnitFrames", "player.media.health", "daylight")
        t.page.refresh()
        assert.truthy(t.page.why():find("and without the bar textures of single frames", 1, true))
        -- Save over writes over all of the look, so it has to be in use first.
        assert.truthy(t.page.why():find("use this look first, then click Save over", 1, true))
        t.page.click(SHOWS)
        t.wait()
        t.page.click(SHOWS)
        assert.is_nil(t.page.why())
    end)

    it("saves, names, saves over and deletes a look of the player's", function()
        local t = open()
        assert.is_nil(t.page.row("Look only"))
        assert.is_nil(t.page.row("Name"))
        t.ns.Set("ring", "rope")
        t.save()
        assert.equals("Saved as My look 1. You can use it on all your characters.", t.status())
        t.page.click("Look only", "My look 1")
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

        t.tap("Delete")
        t.page.click("Look only", "Rope") -- another click in between: it asks again
        t.wait()
        t.tap("Delete")
        assert.equals(1, #t.ns.Presets.Own())
        t.wait()
        t.press("Click again to delete")
        assert.equals(0, #t.ns.Presets.Own())
        assert.equals("Rope is deleted. Undo brings it back.", t.status())
        assert.is_nil(t.page.row("Name"))
        assert.is_nil(t.find("Delete")) -- ours cannot be deleted
        t.press("Undo")
        assert.equals("Rope is back.", t.status())
        assert.equals("Rope", t.page.title())
        assert.equals("gem", t.ns.Presets.Own()[1].set.ring)
        assert.equals("", t.errors())
    end)

    it("asks for the second click as DaylightUI does: amber, for 3 seconds, and not for a double click", function()
        local t = open()
        t.save()
        t.page.click("Look only", "My look 1")
        local after = {}
        t.env.C_Timer.After = function(seconds, fn)
            after[#after + 1] = { seconds, fn }
        end
        local button = t.button("Delete")
        local function color()
            return table.concat({ button.text:GetTextColor() }, ",", 1, 3)
        end
        local plain, amber = color(), table.concat(t.ns.API.Colors().WARN, ",", 1, 3)
        assert.is_true(plain ~= amber)
        t.session:script(button, "OnClick")
        t.page.refresh()
        assert.equals("Click again to delete", button.text:GetText())
        assert.equals(amber, color())
        t.session:script(button, "OnClick")
        t.page.refresh() -- a double click
        t.wait(0.2)
        t.session:script(button, "OnClick")
        t.page.refresh()
        assert.equals(1, #t.ns.Presets.Own())
        assert.equals("Click again to delete", button.text:GetText())
        assert.equals(1, #after)
        assert.equals(3, after[1][1])
        after[1][2]()
        t.page.refresh()
        assert.equals("Delete", button.text:GetText())
        assert.equals(plain, color())
        t.wait()
        t.session:script(button, "OnClick")
        t.page.refresh() -- it asks anew
        assert.equals(1, #t.ns.Presets.Own())
        after[1][2]() -- an old timer does not end the new question
        t.page.refresh()
        assert.equals("Click again to delete", button.text:GetText())
        t.page.close()
        t.page.reopen()
        assert.equals("Delete", button.text:GetText())
        t.session:script(button, "OnClick")
        t.page.refresh()
        t.wait()
        t.session:script(button, "OnClick")
        t.page.refresh()
        assert.equals(0, #t.ns.Presets.Own())
        assert.equals("", t.errors())
    end)

    it("does not say that a look was saved over while another is still being written", function()
        local t = open()
        t.ns.Set("ring", "rope")
        t.save()
        t.page.click("Look only", "My look 1")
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
        t.session:script(t.page.row("Import").control, "OnClick")
        assert.truthy(t.said("Import"):find("You have 30 looks", 1, true))
    end)

    it("shows a look as a text that cannot be changed, and brings one in", function()
        local t = open()
        t.ns.Set("ring", "rope")
        t.ns.Presets.Save()
        t.page.click("Look only", "My look 1")
        local box = t.box("Copy export text")
        assert.equals(false, box:IsShown())
        t.page.click("Copy export text")
        local text = box:GetText()
        assert.truthy(box:IsShown() and text:find("^!LUSTRE1!"))
        t.session:type(box, "x")
        assert.equals(text, box:GetText())
        t.page.click("Copy export text")
        assert.equals(false, box:IsShown())

        t.ns.Presets.Delete("own:1")
        local writes, into = #t.dui.fake.writes, t.box("Import")
        t.session:type(into, text:sub(1, -3))
        t.page.click("Import")
        assert.truthy(t.said("Import"):find("This is not a look from Lustre", 1, true))
        t.session:type(into, "!LUSTRE9!x")
        t.page.click("Import")
        assert.truthy(t.said("Import"):find("made with a newer Lustre", 1, true))
        assert.equals(0, #t.ns.Presets.Own())
        t.session:type(into, text)
        t.page.click("Import")
        assert.truthy(t.said("Import"):find("Added: My look 1. Click it to see it.", 1, true))
        assert.equals("", into:GetText())
        assert.equals("rope", t.ns.Presets.Own()[1].set.ring)
        assert.equals(writes, #t.dui.fake.writes)
        assert.equals("", t.errors())
    end)

    it("names the pack of a circle that is not there", function()
        local t = open({ db = { v = 1, next = 2, list = { { n = 1, name = "P", set = { circle = "pyre" } } } } })
        t.page.click("Look only", "P")
        assert.equals("This look uses a circle from Lustre Circles.", t.page.why())
    end)

    it("hides the two parts for texts where the game cannot pack", function()
        local t = open({
            before = function(_, session)
                session.env.C_EncodingUtil = nil
            end,
        })
        t.save()
        t.page.click("Look only", "My look 1")
        assert.is_nil(t.page.row("Copy export text"))
        assert.is_nil(t.page.row("Import"))
    end)

    it("asks for a name: Enter saves, Escape does not, and no name saves nothing", function()
        local t = open()
        t.press("Save my look")
        local box = t.naming()
        assert.equals("My look 1", box:GetText())
        assert.truthy(t.button("Look only").text:GetText():find("checkmark", 1, true))
        assert.is_nil(t.find("Use this look"))
        t.session:type(box, "Half")
        t.page.refresh()
        assert.equals("Half", box:GetText()) -- drawing the page leaves what was typed
        t.session:script(box, "OnEscapePressed")
        assert.is_nil(t.naming())
        assert.equals(0, #t.ns.Presets.Own())

        t.press("Save my look")
        assert.equals("My look 1", box:GetText())
        t.session:type(box, "  ")
        assert.equals(false, t.button("Save"):IsEnabled())
        t.session:script(box, "OnEnterPressed")
        assert.equals(0, #t.ns.Presets.Own())
        t.session:type(box, "Evening")
        assert.equals(true, t.button("Save"):IsEnabled())
        t.session:script(box, "OnEnterPressed")
        assert.equals("Saved as Evening. You can use it on all your characters.", t.status())
        assert.equals("Evening", t.page.title())
        assert.is_nil(t.naming())
        t.press("Save my look")
        t.page.click("Looks", "Neon Nights") -- another look: the question is over
        assert.is_nil(t.naming())
        t.press("Save my look")
        t.press("Cancel")
        assert.is_nil(t.naming())
        assert.equals(1, #t.ns.Presets.Own())
        assert.equals("", t.errors())
    end)

    it("asks before it saves over a name that is taken, and never with Enter", function()
        local t = open()
        t.ns.Set("ring", "rope")
        t.save("Evening")
        t.ns.Set("ring", "gem")
        t.press("Save my look")
        local box = t.naming()
        t.session:type(box, "evening")
        t.session:script(box, "OnEnterPressed")
        t.wait()
        t.session:script(box, "OnEnterPressed")
        assert.equals("rope", t.ns.Presets.Own()[1].set.ring)
        t.press("Change the name")
        assert.truthy(t.naming())
        t.session:script(t.button("Save"), "OnClick")
        t.session:script(t.button("Save over it"), "OnClick") -- a double click
        assert.equals("rope", t.ns.Presets.Own()[1].set.ring)
        t.wait()
        t.press("Save over it")
        assert.equals(1, #t.ns.Presets.Own())
        assert.equals("gem", t.ns.Presets.Own()[1].set.ring)
        assert.equals("evening is saved over.", t.status())

        t.save("Morning")
        box = t.box("Name")
        box:SetFocus()
        t.session:type(box, "Evening")
        box:ClearFocus()
        t.session:flush()
        assert.equals("Morning", t.page.title())
        assert.equals("You already have a preset with that name.", t.status())
    end)

    it("has the two kinds in two groups, and starts on Look only every time", function()
        local t = open(nil, true)
        t.save("One", true)
        t.save("Two")
        assert.equals("Two", table.concat(t.page.tiles("Look only"), ","))
        assert.equals("One", table.concat(t.page.tiles("Full presets"), ","))
        assert.truthy(t.ns.Presets.ByName("One").layout)
        assert.is_nil(t.find("Use look and layout"))
        assert.truthy(t.find("Use this look"))
        t.page.click("Full presets", "One")
        assert.is_nil(t.find("Use this look"))
        assert.equals(true, t.button("Use look and layout").main)
        assert.truthy(t.button("Use look only"):GetHeight() < t.button("Use look and layout"):GetHeight())
        for _, ready in ipairs(t.ns.PresetLooks) do
            assert.is_nil(ready.layout)
        end
    end)

    it("uses a Full preset with its layout or without, and says which", function()
        local t = open(nil, true)
        t.move("chat", 10, 20)
        t.ns.Set("ring", "gem")
        t.save("One", true)
        t.ns.Set("ring", "rope")
        t.move("chat", 50, 60)
        t.press("Use look only")
        assert.equals("Using One, look only.", t.status())
        assert.equals(50, t.positions.chat[1])
        t.press("Undo")
        t.press("Use look and layout")
        assert.equals("Using One.", t.status())
        assert.equals(10, t.positions.chat[1])
        t.press("Undo")
        assert.equals("Your look and layout are back.", t.status())
        assert.equals(50, t.positions.chat[1])
        assert.equals("rope", t.ns.Get("ring"))

        t.dui.fake.unlocked = true
        assert.equals(false, t.button("Use look and layout"):IsEnabled())
        assert.equals("Lock your frames first. Then you can use the layout.", t.page.why())
        t.dui.fake.unlocked = false
        t.env.UIParent:SetSize(t.env.UIParent:GetWidth() * 1.2, t.env.UIParent:GetHeight())
        assert.is_nil(t.find("Use look and layout"))
        assert.truthy(t.page.why():find("a screen of another size", 1, true))
        assert.equals(true, t.button("Use look only"):IsEnabled())
        assert.equals("", t.errors())
    end)

    it("says that the positions follow after a fight, and what was not finished", function()
        local t = open(nil, true)
        t.move("chat", 10, 20)
        t.save("One", true)
        t.move("chat", 50, 60)
        local hold = t.ns.InfoBar.Hold
        t.ns.InfoBar.Hold = function(on)
            hold(on)
            if on then
                t.session:setCombat(true)
            end
        end
        t.press("Use look and layout")
        t.ns.InfoBar.Hold = hold
        assert.equals("The positions follow after the fight.", t.status())
        assert.is_nil(t.page.why())
        assert.equals(false, t.button("Use look only"):IsEnabled())
        t.session:setCombat(false)
        t.session:flush(400)
        assert.equals("Using One.", t.status())
        local before = P.copy(t.ns.Get("presets.before"))
        before.layout.pending = true
        t.ns.Set("presets.before", before)
        assert.equals("Your last layout was not finished. Undo puts all of it back as it was before.", t.page.why())
    end)

    it(
        "copies a text without the layout unless it is switched in, and asks twice before a foreign one moves",
        function()
            local t = open(nil, true)
            t.move("chat", 10, 20)
            t.save("One", true)
            local box, into = t.box("Copy export text"), t.box("Import")
            t.page.click("Copy export text")
            local short = box:GetText()
            local switch = t.dui.fake.switches[#t.dui.fake.switches]
            for _, one in ipairs(t.dui.fake.switches) do
                if one:GetParent() == t.page.row("Copy export text").host then
                    switch = one
                end
            end
            assert.equals(false, switch.on)
            t.session:script(switch, "OnClick")
            t.page.refresh()
            local long = box:GetText()
            assert.equals(true, switch.on)
            assert.is_true(long ~= short)

            t.session:type(into, short)
            t.page.click("Import")
            assert.truthy(t.said("Import"):find("It was a Full preset, sent without its layout.", 1, true))
            assert.truthy(t.ns.Presets.ByName("One 2").lacks)
            assert.is_nil(t.ns.Presets.ByName("One 2").layout)
            t.session:type(into, long)
            t.page.click("Import")
            assert.truthy(t.ns.Presets.ByName("One 3").layout)
            t.page.click("Full presets", "One 3")
            t.move("chat", 50, 60)
            t.tap("Use look and layout")
            t.session:script(t.button("Click again to move your frames"), "OnClick") -- a double click
            assert.equals(50, t.positions.chat[1])
            t.wait()
            t.press("Click again to move your frames")
            assert.equals(10, t.positions.chat[1])
            assert.equals("", t.errors())
        end
    )

    it("turns one kind into the other with Save over", function()
        local t = open(nil, true)
        t.save("One")
        local function kind(words)
            for _, button in ipairs(t.dui.fake.buttons) do
                local parent = button:GetParent()
                local text = button.text:GetText() or ""
                if parent and parent:GetParent() == t.page.row(SHOWS).host and text:find(words, 1, true) then
                    return button
                end
            end
            error("no kind " .. words)
        end
        local function over()
            t.page.click(SHOWS)
            t.wait()
            t.page.click(SHOWS)
        end
        over()
        assert.is_nil(t.ns.Presets.ByName("One").layout)
        t.session:script(kind("Full preset"), "OnClick")
        over()
        assert.truthy(t.ns.Presets.ByName("One").layout)
        assert.equals("One is now as your look is, with the layout.", t.status())
        over() -- it starts at its own kind
        assert.truthy(t.ns.Presets.ByName("One").layout)
        t.session:script(kind("Look only"), "OnClick")
        t.page.refresh()
        assert.truthy(t.said(SHOWS):find("The layout in it is lost.", 1, true))
        over()
        assert.is_nil(t.ns.Presets.ByName("One").layout)
        assert.equals("", t.errors())
    end)

    it("draws a Full preset and the question for a name at every width", function()
        local t = open(nil, true)
        t.save("One", true)
        t.page.click("Copy export text")
        for _, naming in ipairs({ false, true }) do
            if naming then
                t.press("Save my look")
                t.press("Full preset (includes layout)")
            end
            for _, width in ipairs({ 300, 500, 640, 798, 1400 }) do
                t.page.resize(width, 120)
                assert.truthy(t.page.tall >= 96)
            end
        end
        assert.equals("", t.errors())
    end)

    it("draws at every width", function()
        local t = open()
        t.ns.Presets.Save()
        t.page.click("Look only", "My look 1")
        t.page.click("Copy export text")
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
