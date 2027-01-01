-- The rows of PageKit.lua and the clicks of LookEdits.lua (ADR-0196): the reset arrow, DaylightUI's Undo beside our own,
-- light, tooltip and sound, what a row looks like that cannot be used, the keys, the line about changed settings, and
-- the makers of DaylightUI's rows. A card of the spec's own is put on the Weather page.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")

local PAGE = "Lustre.weather"

-- card(ns, edits) gives the rows. Answers what the specs need; it.edits = the LookEdits of the card.
local function boot(card, opts, before)
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local it = { session = session, env = session.env, seen = {} }
    it.env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    it.dui = Daylight.install(session, opts)
    it.fake = it.dui.fake
    it.ns = session:load("Lustre")
    it.fake.login()
    session:flush()
    it.edits = it.ns.LookEdits.New(false)
    it.Kit = it.ns.PageKit
    it.Kit.AddCard(PAGE, { label = "Spec", items = card and card(it.ns, it.edits) or {} })
    if before then
        before(it)
    end
    it.page = Pages.open(session, it.dui, PAGE)
    local shown = it.dui.Options and it.fake.openPage(PAGE)
    for _, row in ipairs(it.page.rows) do
        if row.frame then
            row.frame.page, row.frame.item = shown, row.item -- as DaylightUI does before it builds a row
        end
    end
    function it.arrow()
        local entry = it.fake.iconButtons[1]
        return entry and entry.button
    end
    function it.lines()
        local tip = it.env.GameTooltip
        return tip._owner and table.concat(tip._lines, "|") or nil
    end
    function it.steps()
        it.dui.Options.Undo.Peek()
        return it.dui.Options.Undo.Count()
    end
    function it.back()
        return it.dui.Options.Undo.Back()
    end
    return it
end

local LIST = { { id = "less", label = "Less" }, { id = "same", label = "Same" }, { id = "none", label = "None" } }

local function menu(ns, edits, more)
    local o = {
        label = "Spec menu",
        search = "spec",
        choices = function()
            return LIST
        end,
        current = function()
            for _, one in ipairs(LIST) do
                if one.id == ns.Get("weather.combat") then
                    return one
                end
            end
        end,
        choose = function(id)
            edits.Save({ { key = "weather.combat", value = id } })
        end,
        nothing = "",
    }
    for key, value in pairs(more or {}) do
        o[key] = value
    end
    return o
end

local function switch(ns, edits, more)
    local o = {
        label = "Spec switch",
        search = "spec",
        state = function()
            return ns.Get("weather.indoors"), true
        end,
        click = function()
            edits.Save({ { key = "weather.indoors", value = not ns.Get("weather.indoors") } })
        end,
    }
    for key, value in pairs(more or {}) do
        o[key] = value
    end
    return o
end

local function tiles(ns, edits, more)
    local o = {
        label = "Spec tiles",
        title = "Spec tiles",
        search = "spec",
        width = 100,
        height = 50,
        state = function()
            for i, one in ipairs(LIST) do
                if one.id == ns.Get("weather.combat") then
                    return i, true
                end
            end
        end,
        paint = function() end,
    }
    o.tiles = {}
    for i, one in ipairs(LIST) do
        o.tiles[i] = {
            name = one.label,
            click = function()
                edits.Save({ { key = "weather.combat", value = one.id } })
            end,
        }
    end
    for key, value in pairs(more or {}) do
        o[key] = value
    end
    return o
end

describe("the reset arrow of our rows", function()
    it("shows while the setting is changed, left of the control, and puts it back", function()
        local it = boot(function(ns, edits)
            return { ns.PageKit.MenuRow(edits.Resets(menu(ns, edits), "weather.combat")) }
        end)
        assert.equals(nil, it.arrow())
        it.ns.Set("weather.combat", "none")
        it.page.refresh()
        assert.equals(true, it.arrow():IsShown())
        assert.equals("ui-reset.png", it.fake.iconButtons[1].file)
        local point, to, side, x = it.arrow():GetPoint(1)
        assert.same({ "RIGHT", "LEFT", -10 }, { point, side, x })
        assert.equals(it.page.row("Spec menu").control, to)
        it.arrow():Click()
        assert.equals(it.ns.Default("weather.combat"), it.ns.Get("weather.combat"))
        it.page.refresh()
        assert.equals(false, it.arrow():IsShown())
        assert.same({}, it.seen)
    end)

    it("turns half a turn and lies straight after, and keeps still without motion", function()
        for _, motion in ipairs({ true, false }) do
            local it = boot(function(ns, edits)
                return { ns.PageKit.MenuRow(edits.Resets(menu(ns, edits), "weather.combat")) }
            end)
            it.fake.motion = motion
            it.ns.Set("weather.combat", "none")
            it.page.refresh()
            local turns = {}
            it.arrow().icon.SetRotation = function(_, angle)
                turns[#turns + 1] = angle
            end
            it.arrow():Click()
            assert.equals(motion, #turns > 0)
            if motion then
                assert.near(math.pi, turns[#turns - 1], 1e-6)
                assert.equals(0, turns[#turns])
            end
        end
    end)

    it("stands right of a title over tiles, and hides while they cannot be used", function()
        local usable = true
        local it = boot(function(ns, edits)
            return {
                ns.PageKit.TileRow(edits.Resets(
                    tiles(ns, edits, {
                        state = function()
                            return 1, usable, "Not now."
                        end,
                    }),
                    "weather.combat"
                )),
            }
        end)
        it.ns.Set("weather.combat", "none")
        it.page.refresh()
        local point, to, side = it.arrow():GetPoint(1)
        assert.same({ "LEFT", "RIGHT" }, { point, side })
        assert.equals("Spec tiles", to:GetText())
        assert.equals(true, it.arrow():IsShown())
        usable = false
        it.page.refresh()
        assert.equals(false, it.arrow():IsShown())
    end)

    it("is never there without reset, and an error in changed is reported", function()
        local it = boot(function(ns, edits)
            return {
                ns.PageKit.MenuRow(menu(ns, edits)),
                ns.PageKit.SwitchRow(switch(ns, edits, {
                    changed = function()
                        error("changed broke")
                    end,
                    reset = function() end,
                })),
            }
        end)
        it.ns.Set("weather.combat", "none")
        it.page.refresh()
        assert.equals(nil, it.arrow())
        assert.truthy(tostring(it.seen[1]):find("changed broke", 1, true))
    end)

    it("can be taken back as one step, but not when it writes over several frames", function()
        for _, spread in ipairs({ false, true }) do
            local it = boot(function(ns)
                return {
                    ns.PageKit.SwitchRow(switch(ns, nil, {
                        spread = spread,
                        changed = function()
                            return ns.Get("weather.combat") == "none"
                        end,
                        reset = function()
                            ns.Set("weather.combat", "less")
                            ns.Set("weather.amount", 0.5)
                        end,
                    })),
                }
            end)
            it.ns.Set("weather.combat", "none")
            local amount = it.ns.Get("weather.amount")
            it.page.refresh()
            it.arrow():Click()
            assert.equals(spread and 0 or 1, it.steps())
            if not spread then
                local step = it.back()
                assert.equals("reset", step.kind)
                assert.equals("Spec switch", step.item.label)
                assert.equals("none", it.ns.Get("weather.combat"))
                assert.equals(amount, it.ns.Get("weather.amount"))
            end
        end
    end)
end)

describe("DaylightUI's Undo and ours", function()
    local function open(opts)
        return boot(function(ns, edits)
            return { edits.UndoRow, ns.PageKit.TileRow(tiles(ns, edits)) }
        end, opts)
    end

    it("DaylightUI's takes back the tile just clicked, and ours is gray then", function()
        local it = open()
        local was = it.ns.Get("weather.combat")
        it.page.click("Spec tiles", "None")
        assert.equals("none", it.ns.Get("weather.combat"))
        assert.equals(1, it.steps())
        assert.equals(true, it.edits.CanUndo())
        assert.equals("Spec tiles", it.back().item.label)
        assert.equals(was, it.ns.Get("weather.combat"))
        assert.equals(false, it.edits.CanUndo())
        assert.equals(0, it.steps())
    end)

    it("ours drops the click from DaylightUI's list, whose next step is the click before", function()
        local it = open()
        local was = it.ns.Get("weather.combat")
        it.page.click("Spec tiles", was == "same" and "Less" or "Same")
        local first = it.ns.Get("weather.combat")
        it.page.click("Spec tiles", "None")
        assert.equals(2, it.steps())
        local told = 0
        it.dui.Options.Undo.onChange = function()
            told = told + 1
        end
        it.page.click("Undo the last change")
        assert.equals(first, it.ns.Get("weather.combat"))
        assert.truthy(told > 0)
        assert.equals(1, it.steps())
        it.back()
        assert.equals(was, it.ns.Get("weather.combat"))
        assert.equals(0, it.steps())
    end)

    it("one click on settings of ours and of DaylightUI's is one step", function()
        local it = open()
        it.fake.addRow("general", { path = "motion", type = "toggle" })
        local was, motion = it.ns.Get("weather.combat"), it.fake.general.motion
        it.edits.Save({
            { key = "weather.combat", value = "none" },
            { scope = "general", path = "motion", value = motion == false },
        })
        assert.equals(1, it.steps())
        it.back()
        assert.equals(was, it.ns.Get("weather.combat"))
        assert.equals(motion, it.fake.general.motion)
    end)

    it("a change through Around is one step too", function()
        local it = open()
        local was = it.ns.Get("weather.amount")
        it.edits.Around("weather.amount", function()
            it.ns.Set("weather.amount", 0.3)
        end)
        assert.equals(1, it.steps())
        it.back()
        assert.equals(was, it.ns.Get("weather.amount"))
        assert.equals(false, it.edits.CanUndo())
    end)

    it("a refused click leaves no step", function()
        local it = open()
        it.edits.Save({ { key = "weather.combat", value = "none" }, { scope = "nowhere", path = "x", value = 1 } })
        assert.is_true(it.ns.Get("weather.combat") ~= "none")
        assert.equals(0, it.steps())
        assert.equals(false, it.edits.CanUndo())
    end)

    it("saves all the same without the internal, with a broken one, and only once", function()
        local plain = open({ noUndo = true })
        plain.page.click("Spec tiles", "None")
        assert.equals("none", plain.ns.Get("weather.combat"))
        assert.same({}, plain.seen)

        for _, late in ipairs({ false, true }) do
            local it = open()
            it.dui.Options.Undo.Run = function(_, _, _, fn)
                if late then
                    fn()
                end
                error("Run broke")
            end
            local runs = 0
            it.Kit.Record(function()
                runs = runs + 1
            end)
            assert.equals(1, runs)
            assert.truthy(tostring(it.seen[1]):find("Run broke", 1, true))
        end
    end)

    it("an error in a save is reported once, and the next click is recorded", function()
        local it = open()
        it.Kit.Record(function()
            error("save broke")
        end)
        assert.equals(1, #it.seen)
        it.page.click("Spec tiles", "None")
        assert.equals(1, it.steps())
    end)

    it("draws the page once, after the whole click", function()
        local it = open()
        local before = it.fake.refreshes
        it.Kit.Record(function()
            it.Kit.Refresh()
            it.Kit.Refresh()
            assert.equals(before, it.fake.refreshes)
        end)
        assert.equals(before + 1, it.fake.refreshes)
    end)
end)

describe("a row under the mouse", function()
    it("lights up and explains itself, and a click anywhere on a switch's row flips it once", function()
        local it = boot(function(ns, edits)
            return { ns.PageKit.SwitchRow(switch(ns, edits, { desc = "What it is for." })) }
        end)
        local row = it.page.row("Spec switch")
        local was = it.ns.Get("weather.indoors")
        it.session:script(row.host, "OnEnter")
        assert.equals("Spec switch|What it is for.", it.lines())
        local light = row.host.testTextures[#row.host.testTextures]
        assert.equals(true, light:IsShown())
        it.session:script(row.host, "OnMouseUp", "RightButton")
        assert.equals(was, it.ns.Get("weather.indoors"))
        it.fake.sounds[1] = nil
        it.session:script(row.host, "OnMouseUp", "LeftButton")
        assert.equals(not was, it.ns.Get("weather.indoors"))
        assert.same({ "toggle" }, it.fake.sounds)
        it.session:script(row.host, "OnLeave")
        assert.equals(nil, it.lines())
        assert.equals(false, light:IsShown())
    end)

    it("does nothing at a click while the switch cannot be used", function()
        local it = boot(function(ns, edits)
            return {
                ns.PageKit.SwitchRow(switch(ns, edits, {
                    state = function()
                        return false, false, "Needs something."
                    end,
                })),
            }
        end)
        local was = it.ns.Get("weather.indoors")
        it.session:script(it.page.row("Spec switch").host, "OnMouseUp", "LeftButton")
        assert.equals(was, it.ns.Get("weather.indoors"))
    end)

    it("has an explanation that follows the setting, and none left when the page closes", function()
        local words = "One."
        local it = boot(function(ns, edits)
            return {
                ns.PageKit.MenuRow(menu(ns, edits, {
                    desc = function()
                        return words
                    end,
                })),
            }
        end)
        local host = it.page.row("Spec menu").host
        it.session:script(host, "OnEnter")
        words = "Two."
        it.session:script(host, "OnEnter")
        assert.equals("Spec menu|Two.", it.lines())
        it.session:script(host, "OnHide")
        assert.equals(nil, it.lines())
    end)
end)

describe("a tile", function()
    it("clicks once, as the player's sound choice says", function()
        local it = boot(function(ns, edits)
            return { ns.PageKit.TileRow(tiles(ns, edits)) }
        end)
        local tile = it.page.tile("Spec tiles", "None")
        tile:Click()
        assert.same({ "click" }, it.fake.sounds)
        it.fake.noClicks = true
        it.page.tile("Spec tiles", "Same"):Click()
        assert.equals(1, #it.fake.sounds)
    end)

    it("has DaylightUI's checkmark, and the game's when that picture is gone", function()
        for _, pictures in ipairs({ true, false }) do
            local it = boot(function(ns, edits)
                return { ns.PageKit.TileRow(tiles(ns, edits)) }
            end, { pictures = pictures })
            it.ns.Set("weather.combat", "none")
            it.page.refresh()
            local found = 0
            for icon, file in pairs(it.fake.icons) do
                if file == "ui-check.png" and icon:IsShown() and icon:GetParent().testTexts[1]:GetText() == "None" then
                    found = found + 1
                    assert.equals(not pictures, icon:GetAtlas() == "common-icon-checkmark")
                    assert.equals(pictures, icon:GetTexture() ~= nil)
                end
            end
            assert.equals(1, found)
        end
    end)

    it("eases to its next color, and stays still while nothing changes", function()
        local steps = {}
        local it = boot(
            function(ns, edits)
                return { ns.PageKit.TileRow(tiles(ns, edits)) }
            end,
            nil,
            function(it)
                local tween, colors = it.ns.me.Tween, it.ns.API.CardColors
                it.ns.API.CardColors = function()
                    local out = colors()
                    out.controlHover = { 0.3, 0.2, 0.2, 1 }
                    return out
                end
                it.ns.me.Tween = function(key, from, to, speed, step, done)
                    steps[#steps + 1] = { key = key, from = from, to = to, speed = speed, step = step }
                    return tween(key, from, to, speed, step, done)
                end
            end
        )
        local tile = it.page.tile("Spec tiles", "None")
        for i = #steps, 1, -1 do
            steps[i] = nil
        end
        it.page.refresh()
        assert.equals(0, #steps) -- nothing changed, nothing moves
        it.session:script(tile, "OnEnter")
        assert.equals(1, #steps)
        assert.same({ 0, 1, "FAST" }, { steps[1].from, steps[1].to, steps[1].speed })
        local back = tile.testTextures[1]
        steps[1].step(0)
        local from = { unpack(back._color) }
        steps[1].step(1)
        local to = { unpack(back._color) }
        steps[1].step(0.5)
        for i = 1, 4 do
            assert.near((from[i] + to[i]) / 2, back._color[i], 1e-6)
        end
        assert.is_true(from[1] ~= to[1])
    end)

    it("shows a cut name and its explanation in a tooltip, and nothing for a short name", function()
        local long = "A name that no tile of this width can show"
        local it = boot(function(ns, edits)
            local o = tiles(ns, edits)
            o.tiles[1].name = long
            o.tiles[2].desc = "Why."
            return { ns.PageKit.TileRow(o) }
        end)
        it.session:script(it.page.tile("Spec tiles", long), "OnEnter")
        assert.equals(long, it.lines())
        it.session:script(it.page.tile("Spec tiles", long), "OnLeave")
        it.session:script(it.page.tile("Spec tiles", "Same"), "OnEnter")
        assert.equals("Same|Why.", it.lines())
        it.session:script(it.page.tile("Spec tiles", "Same"), "OnLeave")
        it.session:script(it.page.tile("Spec tiles", "None"), "OnEnter")
        assert.equals(nil, it.lines())
    end)
end)

describe("a row that cannot be used", function()
    it("is faint, and the line with the reason is not", function()
        local on = false
        local function state()
            return 1, on, "Only with a pet."
        end
        local it = boot(function(ns, edits)
            return {
                ns.PageKit.SwitchRow(switch(ns, edits, { state = state })),
                ns.PageKit.TileRow(tiles(ns, edits, { state = state })),
                ns.PageKit.MenuRow(menu(ns, edits, {
                    usable = function()
                        return on, "Only with a pet."
                    end,
                })),
            }
        end)
        local tall = {}
        for _, label in ipairs({ "Spec switch", "Spec tiles", "Spec menu" }) do
            local row = it.page.row(label)
            local reasons, faint = 0, 0
            for _, text in ipairs(row.host.testTexts) do
                if text:GetText() == "Only with a pet." then
                    reasons = reasons + 1
                    assert.equals(true, text:IsShown(), label)
                    assert.equals(1, text:GetAlpha(), label)
                elseif text:GetText() == label then
                    faint = faint + 1
                    assert.equals(0.35, text:GetAlpha(), label)
                end
            end
            assert.equals(1, reasons, label)
            assert.equals(1, faint, label)
            tall[label] = row.item.height(row.frame)
        end
        assert.equals(0.35, it.page.tile("Spec tiles", "None"):GetAlpha())
        assert.equals(0.35, it.page.row("Spec menu").control:GetAlpha())
        assert.equals(false, it.page.row("Spec menu").control:IsEnabled())
        on = true
        it.page.refresh()
        assert.equals(1, it.page.tile("Spec tiles", "None"):GetAlpha())
        assert.equals(1, it.page.row("Spec menu").control:GetAlpha())
        for _, label in ipairs({ "Spec tiles", "Spec menu" }) do
            local row = it.page.row(label)
            assert.truthy(row.item.height(row.frame) < tall[label], label)
        end
    end)
end)

describe("our dropdown", function()
    it("opens at a click, closes at the next, and opens again after a pick", function()
        local it = boot(function(ns, edits)
            return { ns.PageKit.MenuRow(menu(ns, edits)) }
        end)
        local control, widgets = it.page.row("Spec menu").control, it.dui.Widgets
        control:Click()
        assert.equals(control, widgets.menuOwner)
        control:Click()
        assert.equals(nil, widgets.menuOwner)
        control:Click()
        it.fake.menu.pick("none")
        assert.equals("none", it.ns.Get("weather.combat"))
        control:Click()
        assert.equals(control, widgets.menuOwner)
        it.dui.Widgets = nil
        control:Click()
        assert.same({}, it.seen)
    end)

    it("shows a cut name in full under the mouse", function()
        local long = string.rep("Long name ", 6)
        local words = long
        local it = boot(function(ns, edits)
            return {
                ns.PageKit.MenuRow(menu(ns, edits, {
                    desc = "What it is for.",
                    current = function()
                        return { id = "x", label = words }
                    end,
                })),
            }
        end)
        local control = it.page.row("Spec menu").control
        it.session:script(control, "OnEnter")
        assert.equals(long, it.lines())
        words = "Short"
        it.page.refresh()
        it.session:script(control, "OnEnter")
        assert.equals("Spec menu|What it is for.", it.lines())
    end)
end)

describe("the keys of our rows", function()
    it("are there, differ, and are never the name of a setting", function()
        local it = boot(function(ns, edits)
            return {
                ns.PageKit.MenuRow(menu(ns, edits)),
                ns.PageKit.MenuRow(menu(ns, edits)),
                ns.PageKit.MenuRow(menu(ns, edits)),
                ns.PageKit.MenuRow(menu(ns, edits, { key = "mine" })),
            }
        end)
        local keys = {}
        for _, row in ipairs(it.page.rows) do
            if row.item.type == "custom" then
                keys[#keys + 1] = row.item.key
            end
        end
        assert.same({ "row:Spec menu", "row:Spec menu 2", "row:Spec menu 3", "row:mine" }, keys)
    end)

    it("are on every custom row of every page, each once on its page", function()
        local session = Harness.new()
        local dui = Daylight.install(session)
        session:load("Lustre")
        local seen, count = {}, 0
        for _, entry in ipairs(dui.fake.groups) do
            for _, item in ipairs(entry.group.items) do
                -- The Cast Bar page may have rows that are made without the kit.
                if item.type == "custom" and item.key then
                    local key = entry.page .. "/" .. item.key
                    assert.equals(nil, seen[key], key)
                    seen[key], count = true, count + 1
                end
            end
        end
        assert.truthy(count > 50)
    end)
end)

describe("the line about changed settings", function()
    local function open()
        return boot(function(ns, edits)
            return { ns.PageKit.SwitchRow(edits.Resets(switch(ns, edits), "weather.indoors")) }
        end)
    end
    local function line(it)
        local item = it.page.rows[1].item
        if item.hidden() then
            return nil
        end
        return item.label()
    end

    it("counts DaylightUI's rows and ours, and hides at none", function()
        local it = open()
        assert.equals("text", it.page.rows[1].item.type)
        assert.equals(nil, line(it))
        it.ns.Set("weather.amount", 0.4)
        assert.equals("1 setting on this page is changed", line(it))
        it.ns.Set("weather.indoors", not it.ns.Default("weather.indoors")) -- on two rows: one of his, one of ours
        assert.equals("3 settings on this page are changed", line(it))
        it.ns.ResetWeather()
        assert.equals(nil, line(it))
    end)

    it("counts once while the page is drawn", function()
        local it = open()
        local asked = 0
        local isDefault = it.ns.API.IsDefault
        it.ns.API.IsDefault = function(...)
            asked = asked + 1
            return isDefault(...)
        end
        it.ns.Set("weather.amount", 0.4)
        line(it)
        local once = asked
        assert.truthy(once > 0)
        line(it)
        line(it)
        assert.equals(once, asked)
    end)

    it("leaves out a row that is not on the page", function()
        local it = boot(function(ns, edits)
            return {
                ns.PageKit.SwitchRow(edits.Resets(
                    switch(ns, edits, {
                        hidden = function()
                            return true
                        end,
                    }),
                    "weather.indoors"
                )),
            }
        end)
        it.ns.Set("weather.indoors", not it.ns.Default("weather.indoors"))
        assert.equals("1 setting on this page is changed", line(it))
    end)
end)

describe("the makers of DaylightUI's rows", function()
    it("take the default from Core/Plugin.lua and keep a list's order", function()
        local it = boot()
        local row = it.Kit.Dropdown({ key = "weather.combat", label = "A", desc = "B", list = LIST })
        assert.equals("dropdown", row.type)
        assert.equals(it.ns.Default("weather.combat"), row.default)
        assert.same({ "less", "same", "none" }, row.order)
        assert.same({ less = "Less", same = "Same", none = "None" }, row.values)
        assert.equals(nil, row.list)
        assert.equals("toggle", it.Kit.Toggle({ key = "weather.on", label = "A", desc = "B" }).type)
        assert.same({}, it.seen)
    end)

    it("ask a list that is a function each time", function()
        local it = boot()
        local list = LIST
        local row = it.Kit.Dropdown({
            key = "weather.combat",
            label = "A",
            desc = "B",
            list = function()
                return list
            end,
        })
        list = { LIST[2] }
        local values, order = row.choices()
        assert.same({ same = "Same" }, values)
        assert.same({ "same" }, order)
    end)

    it("report a key without a default, a default outside the list and an unknown unit, and go on", function()
        local it = boot()
        it.Kit.Toggle({ key = "weather.nothing", label = "A", desc = "B" })
        it.Kit.Dropdown({ key = "weather.combat", label = "A", desc = "B", list = { { id = "x", label = "X" } } })
        local o = { key = "weather.amount", label = "A", desc = "B", min = 0, max = 1, step = 0.1, unit = "furlong" }
        assert.equals(nil, it.Kit.Slider(o).unit)
        assert.equals(3, #it.seen)
        for unit in pairs(it.Kit.UNITS) do
            o.unit = unit
            assert.equals(unit, it.Kit.Slider(o).unit)
        end
        assert.equals(3, #it.seen)
    end)
end)
