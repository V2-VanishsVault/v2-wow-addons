-- The options: made from what the helpers registered.
local Boot = dofile("tests/Sundry/boot.lua")

local ROW_TYPES =
    { toggle = true, slider = true, dropdown = true, color = true, button = true, text = true, custom = true }

describe("our pages", function()
    it("are the Overview, then by name each page that has a helper", function()
        local game = Boot.start(Harness)
        local ids, used, count = {}, {}, 0
        for i, page in ipairs(game.module.options.pages) do
            ids[i] = page.id
        end
        for _, helper in ipairs(game.ns.Helpers.Built()) do
            count = count + (used[helper.page] and 0 or 1)
            used[helper.page] = true
        end
        local wanted = { "overview" }
        for _, id in ipairs({ "bags", "moments", "players", "quiet" }) do -- by name: Other players comes before Peace
            if used[id] then
                wanted[#wanted + 1] = id
            end
        end
        assert.equals(count + 1, #wanted) -- no page is missing from the list above
        assert.are.same(wanted, ids)
    end)

    it("have a card for each helper, with its switch off", function()
        local game = Boot.start(Harness)
        for _, helper in ipairs(game.ns.Helpers.Built()) do
            local group, page = game.card(helper.name)
            assert.equals(helper.page, page.id)
            assert.is_false(game.module.defaults[helper.id])
            -- Our fake game lacks the calls of some: their own specs bring them, and look at the switch.
            if not game.ns.Helpers.MissingWords(helper) then
                assert.equals(helper.id, group.switch)
                assert.equals("toggle", group.items[1].type)
                assert.equals(helper.id, group.items[1].key)
                assert.equals(helper.line, group.items[1].desc)
            end
        end
    end)

    it("have rows DaylightUI takes, each with a default, dimmed while the helper is off", function()
        local game = Boot.start(Harness)
        for _, helper in ipairs(game.ns.Helpers.Built()) do
            for _, item in ipairs(game.card(helper.name).items) do
                assert.is_true(ROW_TYPES[item.type], tostring(item.type))
                assert.is_not_nil(item.label)
                if item.key and item.type ~= "custom" then
                    assert.is_not_nil(game.module.defaults[item.key], item.key)
                    assert.is_not_nil(item.desc, item.key)
                end
                if item.type ~= "text" and item.key ~= helper.id then
                    assert.is_true(item.disabled(game.ns.Get), helper.id)
                end
            end
        end
    end)
end)

describe("the search in the options", function()
    it("finds each row that does something by more words than its name", function()
        local game = Boot.start(Harness, {
            install = function(game) -- so that no card says that the game lacks a call
                game.session.env.C_PartyInfo = { InviteUnit = function() end }
                for _, name in ipairs({ "Screenshot", "CreateMacro", "EditMacro", "PickupMacro" }) do
                    game.session.env[name] = function() end
                end
            end,
        })
        local found = 0
        for _, page in ipairs(game.module.options.pages) do
            for _, group in ipairs(page.groups) do
                for _, item in ipairs(group.items) do
                    if item.type ~= "text" then
                        found = found + 1
                        assert.is_true(type(item.search) == "string" and item.search ~= "", tostring(item.label))
                    end
                end
            end
        end
        assert.is_true(found > 1)
        for _, helper in ipairs(game.ns.Helpers.Built()) do
            assert.is_true(game.ns.IsText(helper.search), helper.id)
            for _, row in ipairs(helper.rows) do
                assert.is_true(row.type == "text" or game.ns.IsText(row.search), helper.id)
            end
        end
    end)
end)

describe("a card", function()
    local function start(opts, missing)
        opts.adapter = function(ns)
            local helper = ns.Helper("extra", {
                name = "Extra",
                page = "quiet",
                line = "A line.",
                defaults = { extraA = true, extraB = 3 },
                rows = {
                    { type = "toggle", key = "extraA", label = "A", desc = "A." },
                    {
                        type = "slider",
                        key = "extraB",
                        label = "B",
                        desc = "B.",
                        min = 1,
                        max = 5,
                        step = 1,
                        disabled = function(get)
                            return not get("extraA")
                        end,
                        hidden = function(get)
                            return get("extraB") == 5
                        end,
                    },
                },
            })
            helper.Missing = missing
            function helper.Start()
                if opts.fails then
                    error("boom", 0)
                end
            end
        end
        return Boot.start(Harness, opts)
    end

    it("brings its page with it, and keeps its rows' own conditions", function()
        local game = start({ saved = { extra = true } })
        local _, page = game.card("Extra")
        assert.equals("quiet", page.id)
        local a, b = game.row("extraA"), game.row("extraB")
        assert.is_false(a.disabled(game.ns.Get))
        assert.is_false(b.disabled(game.ns.Get))
        game.set("extraA", false)
        assert.is_true(b.disabled(game.ns.Get))
        assert.is_true(game.shows(b))
        game.set("extraB", 5)
        assert.is_false(game.shows(b))
        game.set("extra", false)
        assert.is_true(a.disabled(game.ns.Get))
    end)

    it("says so instead of a switch when the game lacks a call", function()
        for _, case in ipairs({
            { true, "The game does not offer this." },
            { "No macros here.", "No macros here." },
        }) do
            local game = start({ saved = { extra = true } }, function()
                return case[1]
            end)
            local group = game.card("Extra")
            assert.is_nil(group.switch)
            assert.is_nil(game.row("extra"))
            assert.is_nil(game.row("extraA"))
            assert.equals("A line.\n" .. case[2], game.words("Extra"))
            assert.equals(0, #game.session:errors())
        end
    end)

    it("hides its rows when the helper broke", function()
        local game = start({ saved = { extra = true }, fails = true })
        assert.is_false(game.shows(game.row("extraA")))
        assert.is_not_nil(string.find(game.words("Extra"), "/reload", 1, true))
    end)

    it("is drawn again after a change, also in a fight", function()
        local game = start({})
        for _, combat in ipairs({ false, true }) do
            game.session:setCombat(combat)
            game.session:flush()
            local before = game.dui.fake.refreshes
            game.set("extra", not combat)
            game.session:flush()
            assert.equals(before + 1, game.dui.fake.refreshes)
        end
    end)
end)
