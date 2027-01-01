-- What an item of another AddOn has beside its cells (InfoBar/Public.lua): the tooltip its author writes, its rows of
-- options, and what the Info Bar's page says of it.
local Public = dofile("tests/Lustre/infobar_public.lua")(Harness)
local Pages = dofile("tests/stubs/pages.lua")
local Info = Public.Info
local secret = Harness.secret
local places = Public.places

local function has(it, words)
    for _, message in ipairs(it.seen) do
        if string.find(tostring(message), words, 1, true) then
            return true
        end
    end
    return false
end

local function count(text, words)
    local found, from = 0, 1
    while true do
        from = string.find(text, words, from, true)
        if not from then
            return found
        end
        found, from = found + 1, from + 1
    end
end

describe("the tooltip of an author", function()
    local function boot(tooltip)
        local it = Public.boot({ places = places("a", "b") })
        it.add("a", { name = "Quests done", tooltip = tooltip })
        it.add("b", {})
        return it
    end

    it("shows what was written, and who it is from", function()
        local it = boot(function(tip)
            tip:Title("Quests", 7)
            tip:Head("Today")
            tip:Row({ icon = "coin", left = "Silver", right = 12, color = "GOOD", rightColor = { 1, 1, 1 } })
            tip:Bar(3, 10, "3 of 10", "WARN")
            tip:Text("A sentence", "OFF")
            tip:Rule()
            tip:List({ { left = "one" }, { left = "two" }, { left = "three" } }, 2)
            tip:Click("Click: start again")
        end)
        local text = it.tip("a")
        for _, words in ipairs({
            "Quests",
            "7",
            "Today",
            "Silver",
            "12",
            "A sentence",
            "one",
            "two",
            "and 1 more",
            "From Angler.",
            "Click: start again",
        }) do
            assert.truthy(string.find(text, words, 1, true), words .. " in\n" .. text)
        end
        assert.equals(nil, string.find(text, "three", 1, true))
        assert.equals("3 of 10", it.bars())
        assert.are.same({}, it.seen)
    end)

    it("begins with the item's name when it has no title, or there is no tooltip", function()
        local it = boot(function(tip)
            tip:Row({ left = "Silver" })
            tip:Head("Nothing below")
        end)
        local text = it.tip("a")
        assert.equals(1, (string.find(text, "Quests done", 1, true)))
        assert.equals(nil, string.find(text, "Nothing below", 1, true))
        text = it.tip("b")
        assert.truthy(string.find(text, "The b", 1, true))
        assert.truthy(string.find(text, "From Angler.", 1, true))
    end)

    it("has an end", function()
        local it = boot(function(tip)
            for i = 1, 500 do
                tip:Row({ left = "Line " .. i })
            end
        end)
        local text = it.tip("a")
        assert.equals(40, count(text, "Line "))
        assert.equals(1, count(text, "and more"))
        assert.truthy(string.find(text, "From Angler.", 1, true))
    end)

    it("is the plain one after an error, until a reload", function()
        local calls = 0
        local it = boot(function(tip)
            calls = calls + 1
            tip:Row({ left = "Half of it" })
            error("in the tooltip")
        end)
        for _ = 1, 2 do
            local text = it.tip("a")
            assert.equals(nil, string.find(text, "Half of it", 1, true))
            assert.truthy(string.find(text, "Quests done", 1, true))
            assert.truthy(string.find(text, "From Angler.", 1, true))
        end
        assert.equals(1, calls)
        assert.equals(1, #it.seen)
        assert.is_false(it.IB.IsBroken(it.id("a")))
        assert.truthy(Info.frame(it, it.id("a")))
    end)

    it("leaves out a wrong line, and hands secrets on", function()
        local hidden = secret("who")
        local it = boot(function(tip)
            tip:Title(secret("x"))
            tip:Head({})
            tip:Row("text")
            tip:Row({ left = {} })
            tip:Row({ left = "x", color = "RED" })
            tip:Row({ left = "x", icon = secret("coin") })
            tip:Row({ left = "x", dim = 1 })
            tip:Bar("1", 2)
            tip:Text()
            tip:Text("x", secret("GOOD"))
            tip:List("rows")
            tip:List({}, 0)
            tip:More("many")
            tip:Click({})
            tip:Row({ left = "Good", right = 1, typo = 1 })
        end)
        local text = it.tip("a")
        assert.truthy(string.find(text, "Good", 1, true))
        assert.equals(nil, it.ns.infoBarError)
        for _, words in ipairs({ "tip:Title", "tip:Head", "tip:Row", "tip:Bar", "tip:Text", "tip:List", "tip:More" }) do
            assert.is_true(has(it, words .. " ") or has(it, words .. ": "), words)
        end
        assert.is_true(has(it, 'a row of the tooltip has an unknown field "typo"'))

        it = boot(function(tip)
            tip:Title("Quests", hidden)
            tip:Row({ left = hidden, right = hidden })
            tip:Bar(hidden, hidden, hidden)
            tip:Text(hidden)
        end)
        it.env.GameTooltip.text = nil
        it.session:script(Info.frame(it, it.id("a")), "OnEnter")
        assert.are.same({}, it.seen)
    end)

    it("is written with a colon, and only while it is being filled", function()
        local kept
        local it = boot(function(tip)
            kept = tip
            tip.Text("no colon")
            tip:Text("colon")
        end)
        assert.truthy(string.find(it.tip("a"), "colon", 1, true))
        assert.is_true(has(it, "write tip:Text(...), with a colon"))
        kept:Text("late")
        assert.is_true(has(it, "tip:Text was called when no tooltip was being filled"))
        assert.equals(nil, string.find(it.tip("b"), "late", 1, true))
    end)
end)

describe("the Info Bar's page", function()
    -- it.native(setting) = the row of that setting of Angler's item a.
    local function open(it)
        it.page = Pages.open(it.session, it.dui, "Lustre.infobar")
        it.session:flush()
        it.page.refresh()
        function it.native(setting, key)
            local long = "infoBar.items." .. it.id(key or "a") .. "." .. setting
            for _, row in ipairs(it.page.rows) do
                if row.item.key == long then
                    return row.item
                end
            end
        end
        function it.open(label)
            it.fake.menu = nil
            it.session:script(it.page.row(label).control, "OnClick")
        end
        function it.pick(id)
            it.fake.menu.pick(id)
            it.session:flush()
            it.page.refresh()
        end
        function it.texts()
            local out = {}
            for _, row in ipairs(it.page.rows) do
                local item = row.item
                if item.type == "text" and not (item.hidden and item.hidden()) then
                    out[#out + 1] = type(item.label) == "function" and item.label() or item.label
                end
            end
            return table.concat(out, "\n")
        end
        function it.note(name)
            for _, kid in ipairs(it.page.row("Bars and items").host.testKids) do
                if kid:IsShown() and kid:GetScript("OnDragStart") and kid.testTexts[1]:GetText() == name then
                    return kid.testTexts[2]:GetText()
                end
            end
        end
        return it
    end

    -- item(env) = Angler's item a, offered while the files load.
    local function boot(item, opts)
        opts = opts or {}
        opts.early = function(env, it)
            it.bar = env.LustreAPI.InfoBar("Angler", 1, 0)
            item.name = item.name or "Quests done"
            item.cells = item.cells or function()
                return 1
            end
            assert(it.bar.Add("a", item))
        end
        return open(Public.boot(opts))
    end

    it("says who offers items", function()
        local it = open(Public.boot())
        assert.truthy(string.find(it.texts(), "No other AddOn offers an item now.", 1, true))
        it.add("a", {})
        assert.truthy(string.find(it.texts(), "Angler: 1 item", 1, true))
        it.add("b", {})
        assert.truthy(string.find(it.texts(), "Angler: 2 items", 1, true))
        assert.truthy(it.page.row("Items of other AddOns"))
    end)

    it("names the AddOn in Add an item and beside the item", function()
        local it = boot({})
        it.IB.Register(Info.item("own"))
        it.page.refresh()
        it.open("Add an item")
        local labels = {}
        for i, key in ipairs(it.fake.menu.keys) do
            labels[i] = it.fake.menu.values[key]
        end
        local all = table.concat(labels, "; ")
        assert.truthy(string.find(all, "Quests done, from Angler", 1, true), all)
        assert.truthy(string.find(labels[#labels], "from Angler", 1, true), all)
        it.IB.Move(it.id("a"), "b1", "s1")
        it.session:flush()
        it.page.refresh()
        assert.equals("from Angler", it.note("Quests done"))
        it.IB.Set("others", false)
        it.session:flush()
        it.page.refresh()
        assert.equals("Switched off below", it.note("Quests done"))
    end)

    it("says which AddOn's error stopped an item", function()
        local it = boot({
            cells = function()
                error("x")
            end,
        }, { places = places("a") })
        it.open("Settings for")
        it.pick("item:" .. it.id("a"))
        assert.equals("Stopped by an error", it.note("Quests done"))
        assert.truthy(string.find(it.texts(), "An error in Angler stopped this item.", 1, true))
        assert.equals(nil, string.find(it.texts(), "An error in Lustre", 1, true))
    end)

    local function options()
        return {
            defaults = { on = true, size = 5, tint = { 1, 0, 0 }, unit = "one" },
            options = {
                { type = "switch", key = "on", label = "On", desc = "A sentence." },
                {
                    type = "slider",
                    key = "size",
                    label = "Size",
                    min = 1,
                    max = 9,
                    step = 2,
                    disabled = function(get)
                        return not get("on")
                    end,
                },
                { type = "color", key = "tint", label = "Tint" },
                {
                    type = "choice",
                    key = "unit",
                    label = "Unit",
                    choices = { { id = "one", label = "First" }, { id = "two", label = "Second" } },
                    disabled = function(get)
                        return not get("on")
                    end,
                },
                {
                    type = "text",
                    label = "Only when on",
                    hidden = function(get)
                        return not get("on")
                    end,
                },
            },
        }
    end

    it("has the rows of an item while it is in focus, with their defaults", function()
        local it = boot(options(), { places = places("a") })
        assert.equals(nil, it.page.row("Unit"))
        it.open("Settings for")
        it.pick("item:" .. it.id("a"))
        assert.equals("toggle", it.native("on").type)
        assert.equals(true, it.native("on").default)
        local size = it.native("size")
        assert.equals("slider 1 9 2 5", table.concat({ size.type, size.min, size.max, size.step, size.default }, " "))
        assert.equals("color", it.native("tint").type)
        assert.is_false(size.disabled())
        assert.truthy(string.find(it.texts(), "Only when on", 1, true))
        it.open("Unit")
        it.pick("two")
        assert.equals("two", it.bar.Get("a", "unit"))
        local function arrow()
            it.page.refresh()
            for _, one in ipairs(it.fake.iconButtons) do
                if one.button:GetParent() == it.page.row("Unit").host and one.button:IsShown() then
                    return one.button
                end
            end
        end
        it.session:script(arrow(), "OnClick") -- back to the author's default
        assert.equals("one", it.bar.Get("a", "unit"))
        assert.is_nil(arrow())
        it.bar.Set("a", "unit", "two")

        it.bar.Set("a", "on", false)
        it.session:flush()
        it.page.refresh()
        assert.is_true(size.disabled())
        assert.equals(nil, string.find(it.texts(), "Only when on", 1, true))
        it.open("Unit")
        assert.are.same({ "two" }, it.fake.menu.keys) -- it cannot be changed now
        assert.are.same({}, it.seen)
    end)

    it("leaves out a row that is wrong, and says which", function()
        local item = options()
        item.options = {
            { type = "button", label = "x" },
            { type = "switch", key = "on" },
            { type = "switch", key = "none", label = "x" },
            { type = "switch", key = "size", label = "x" },
            { type = "slider", key = "size", label = "x", min = 6, max = 9 },
            { type = "slider", key = "size", label = "x", min = 1 },
            { type = "choice", key = "unit", label = "x", choices = { { id = "two", label = "x" } } },
            { type = "choice", key = "unit", label = "x", choices = { "one" } },
            { type = "text", label = "x", hidden = true },
            "row",
            { type = "switch", key = "on", label = "Good", values = {} },
            { type = "switch", key = "on", label = "Again" },
        }
        local it = boot(item, { places = places("a") })
        for i = 1, 12 do
            assert.equals(i ~= 11, has(it, "row " .. i .. " of options was left out: "), "row " .. i)
        end
        assert.is_true(has(it, 'a row of options has an unknown field "values"'))
        assert.equals("Good", it.native("on").label)
        assert.equals(nil, it.native("size"))
    end)

    it("hides or grays out a row whose function fails, and goes on", function()
        local item = options()
        local function fail()
            error("row")
        end
        item.options[1].hidden = fail
        item.options[2].disabled = fail
        local it = boot(item, { places = places("a") })
        it.open("Settings for")
        it.pick("item:" .. it.id("a"))
        assert.is_true(it.native("on").hidden())
        assert.is_true(it.native("size").disabled())
        assert.is_true(has(it, "row"))
        assert.is_false(it.IB.IsBroken(it.id("a")))
    end)

    it("gives an item that comes after login its own card", function()
        local it = open(Public.boot({ places = places("a") }))
        it.add("a", options())
        local labels = {}
        for _, entry in ipairs(it.fake.groups) do
            if entry.page == "Lustre.infobar" then
                labels[#labels + 1] = entry.group.label
            end
        end
        assert.truthy(string.find(table.concat(labels, ", "), "Settings of The a", 1, true))
        open(it)
        it.open("Settings for")
        it.pick("item:" .. it.id("a"))
        assert.equals("slider", it.native("size").type)
        assert.is_false(it.native("size").hidden())
        assert.truthy(it.page.row("Unit"))
        assert.are.same({}, it.seen)
    end)
end)
