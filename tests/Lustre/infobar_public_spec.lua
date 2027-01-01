-- What other AddOns may use (InfoBar/Public.lua): versions, the contract, checks, errors, secrets and limits.
-- infobar_public_page_spec.lua has the tooltip, the options and the page.
local Public = dofile("tests/Lustre/infobar_public.lua")(Harness)
local Info = Public.Info
local secret = Harness.secret
local places = Public.places

local function names(tbl)
    local out = {}
    for name in pairs(tbl) do
        out[#out + 1] = name
    end
    table.sort(out)
    return table.concat(out, " ")
end

local function has(it, words)
    for _, message in ipairs(it.seen) do
        if string.find(tostring(message), words, 1, true) then
            return true
        end
    end
    return false
end

describe("LustreAPI.InfoBar", function()
    it("gives one handle for an AddOn and a major", function()
        local it = Public.boot()
        local bar, why = it.api.InfoBar("Angler", 1, 0)
        assert.equals("table", type(bar))
        assert.equals(nil, why)
        assert.equals(bar, it.api.InfoBar("Angler", 1))
        it.world.metadata.Other = { Title = "Other" }
        assert.not_equal(bar, it.api.InfoBar("Other", 1, 0))
        assert.are.same({ 1, 0 }, it.api.versions.InfoBar)
        assert.are.same({}, it.seen)
    end)

    it("says why there is none", function()
        local it = Public.boot()
        local function why(...)
            local bar, word = it.api.InfoBar(...)
            assert.equals(nil, bar)
            return word
        end
        assert.equals("old", why("Angler", 1, 99))
        assert.equals("old", why("Angler", 2, 0))
        assert.equals("gone", why("Angler", 0, 9))
        assert.are.same({}, it.seen) -- these are answers, no errors
        assert.equals("version", why("Angler"))
        assert.equals("version", why("Angler", "1", 0))
        assert.equals("version", why("Angler", secret(1), 0))
        assert.equals("addon", why("Nobody", 1, 0))
        assert.equals("addon", why(nil, 1, 0))
        assert.equals("addon", why(secret("Angler"), 1, 0))
        assert.is_true(has(it, 'no AddOn with the folder "Nobody"'))
        it.ns.me.Get = function() end -- as DaylightUI answers a plugin it refuses
        assert.equals("off", why("Angler", 1, 0))
    end)

    it("leaves the first major alone when there is a second one", function()
        local it = Public.boot()
        local majors = it.IB.Public.majors
        majors[2] = {
            minor = 3,
            make = function()
                return { Other = true }
            end,
        }
        assert.equals(it.bar, it.api.InfoBar("Angler", 1, 0))
        assert.is_true(it.api.InfoBar("Angler", 2, 3).Other)
        assert.equals("old", select(2, it.api.InfoBar("Angler", 1, 1)))
        majors[1].ends = "2030-01-01"
        it.api.InfoBar("Angler", 1, 0)
        it.api.Check("Angler")
        assert.truthy(it.said():find("Info Bar 1 is supported until 2030-01-01.", 1, true))
        majors[1] = nil
        assert.equals("gone", select(2, it.api.InfoBar("Angler", 1, 0)))
    end)

    it("is not there without DaylightUI, without an error", function()
        local session = Harness.new()
        session:load("Lustre")
        assert.equals(nil, rawget(session.env, "LustreAPI"))
        assert.equals(0, #session:errors())
    end)
end)

describe("the promise of major 1", function()
    local promised = Public.promised()

    it("is what the code has, name for name", function()
        local it = Public.boot()
        local code = it.IB.Public
        local words = {}
        for _, word in ipairs(code.words) do
            words[word] = true
        end
        assert.equals(names(promised.global), names(it.api))
        assert.equals(names(promised.refusal), names(words))
        assert.equals(names(promised.handle), names(it.bar))
        assert.equals(names(promised.color), names(code.colors))
        assert.equals(names(promised.option), names(code.choice))
        for _, kind in ipairs({ "item", "cell", "bar", "line", "tip" }) do
            assert.equals(names(promised[kind]), names(code[kind]), kind)
        end
        local rows = {}
        for kind, fields in pairs(code.rows) do
            for field in pairs(fields) do
                rows[kind .. " " .. field] = true
            end
        end
        assert.equals(names(promised.row), names(rows))
        local icons = {}
        for _, name in ipairs(it.IB.IconNames()) do
            icons[name] = true
        end
        for name in pairs(promised.icon) do
            assert.is_true(icons[name], name) -- there may be more than we promise
        end
        for word in pairs(promised.color) do
            assert.equals("table", type(it.ns.API.Colors()[word]), word)
        end
    end)

    local api = Public.read("addons/Lustre/API.md")

    -- The first column of the table that follows these words, as names.
    local function column(after)
        local at = select(2, string.find(api, after, 1, true))
        assert.truthy(at, after)
        local out, inside = {}, false
        for line in string.gmatch(string.sub(api, at + 1), "([^\n]*)\n") do
            if string.sub(line, 1, 1) == "|" then
                inside = true
                local name = string.match(line, "^| `([^`]+)`")
                if name then
                    out[name] = true
                end
            elseif inside then
                break
            end
        end
        return out
    end
    local function bare(tbl, pattern)
        local out = {}
        for name in pairs(tbl) do
            out[assert(string.match(name, pattern), name)] = true
        end
        return names(out)
    end

    it("is what API.md names", function()
        assert.equals(names(promised.global), bare(column("## The global"), "^LustreAPI%.(%a+)"))
        assert.equals(names(promised.refusal), bare(column("Why there is no handle:"), '^"(%a+)"$'))
        assert.equals(names(promised.handle), bare(column("## The handle"), "^bar%.(%a+)"))
        assert.equals(names(promised.item), names(column("## An item")))
        assert.equals(names(promised.cell), names(column("### A cell")))
        assert.equals(names(promised.color), bare(column("### A color"), '^"(%a+)"$'))
        assert.equals(names(promised.tip), bare(column("## The tooltip"), "^tip:(%a+)"))
        assert.equals(names(promised.line), names(column("A row is")))
        local rows = {}
        for line in string.gmatch(api, "\n(| `%a+` | [^\n]+)") do
            local kind = string.match(line, "^| `(%a+)`")
            if string.find(line, "`type`", 1, true) then
                for field in string.gmatch(string.match(line, "(`type`.*)$"), "`(%a+)`") do
                    rows[kind .. " " .. field] = true
                end
            end
        end
        assert.equals(names(promised.row), names(rows))
        local icons = {}
        local from = select(2, string.find(api, "### Names of icons", 1, true))
        local text = string.sub(api, from, (string.find(api, "\n## ", from, true)))
        for name in string.gmatch(text, "`([%w]+)`") do
            icons[name] = true
        end
        assert.equals(names(promised.icon), names(icons))
    end)

    it("has a first code block that works as it stands", function()
        local block = string.match(api, "```lua\n(.-)\n```")
        local it = Public.boot({
            places = places("quests"),
            early = function(env, it)
                env.AnglerDB = { quests = 3 }
                local chunk = assert(loadstring(block, "API.md"))
                setfenv(chunk, env)
                chunk()
                it.bar = env.LustreAPI.InfoBar("Angler", 1, 0)
            end,
        })
        assert.truthy(Info.frame(it, it.id("quests")))
        assert.equals("3", it.text("quests"))
        it.env.AnglerDB.quests = 4
        it.session:fire("QUEST_TURNED_IN", 1, 2, 3)
        it.session:flush()
        assert.equals("4", it.text("quests"))
        assert.are.same({}, it.seen)
    end)

    it("is what the types name", function()
        local types = Public.read("types/lustre-api.lua")
        local function fields(class)
            local out = {}
            local from = select(2, string.find(types, "---@class " .. class .. "\n", 1, true))
            assert.truthy(from, class)
            for line in string.gmatch(string.sub(types, from + 1), "([^\n]*)\n") do
                local name = string.match(line, "^%-%-%-@field (%a+)")
                if not name then
                    break
                end
                out[name] = true
            end
            return out
        end
        for class, kind in pairs({ [""] = "handle", [".Item"] = "item", [".Cell"] = "cell", [".Bar"] = "bar" }) do
            assert.equals(names(promised[kind]), names(fields("LustreInfoBar" .. class)), kind)
        end
        assert.equals(names(promised.line), names(fields("LustreInfoBar.Line")))
        assert.equals(names(promised.option), names(fields("LustreInfoBar.Option")))
        local rows = {}
        for class, kind in pairs({
            Switch = "switch",
            Slider = "slider",
            ColorRow = "color",
            Choice = "choice",
            TextRow = "text",
        }) do
            for field in pairs(fields("LustreInfoBar." .. class)) do
                rows[kind .. " " .. field] = true
            end
        end
        assert.equals(names(promised.row), names(rows))
        local global, tip, words, colors = { versions = true }, {}, {}, {}
        for name in string.gmatch(types, "function LustreAPI%.(%a+)") do
            global[name] = true
        end
        for name in string.gmatch(types, "function Tip:(%a+)") do
            tip[name] = true
        end
        for word in string.gmatch(types, '%-%-%-| "(%l+)"') do
            words[word] = true
        end
        for word in string.gmatch(types, '%-%-%-| "(%u+)"') do
            colors[word] = true
        end
        assert.equals(names(promised.global), names(global))
        assert.equals(names(promised.tip), names(tip))
        assert.equals(names(promised.refusal), names(words))
        assert.equals(names(promised.color), names(colors))
    end)
end)

describe("an offered item", function()
    it("is offered, and shows once it stands on a bar", function()
        local it = Public.boot()
        assert.is_true(it.add("quests", {
            name = "Quests done",
            cells = function()
                return 7
            end,
        }))
        local id = it.id("quests")
        assert.equals(nil, it.IB.Where(id))
        assert.is_false(it.bar.IsShown("quests"))
        it.IB.Move(id, "b1", "s2")
        it.session:flush()
        assert.truthy(Info.frame(it, id))
        assert.is_true(it.bar.IsShown("quests"))
        assert.is_false(it.bar.IsUpright("quests"))
        assert.equals("7", it.text("quests"))
        assert.are.same({}, it.seen)
    end)

    it("takes its saved place at login, whichever AddOn comes first, and later too", function()
        local function offer(env, it)
            env.EventUtil.ContinueOnAddOnLoaded("Lustre", function()
                it.bar = env.LustreAPI.InfoBar("Angler", 1, 0)
                it.bar.Add("quests", {
                    name = "Quests",
                    cells = function()
                        return 1
                    end,
                })
            end)
        end
        local it = Public.boot({ places = places("quests"), early = offer })
        assert.truthy(Info.frame(it, it.id("quests")))
        it = Public.boot({
            places = places("quests"),
            early = function(env, state)
                env.LustreAPI = nil
                state.world.loaded.Lustre = nil
                offer(env, state)
                assert.equals(nil, state.bar)
                env.LustreAPI, state.world.loaded.Lustre = state.api, true
                state.session:fire("ADDON_LOADED", "Lustre")
            end,
        })
        assert.truthy(Info.frame(it, it.id("quests")))
        it = Public.boot({ places = places("quests") })
        assert.equals(nil, Info.frame(it, it.id("quests")))
        it.session:setCombat(true)
        it.add("quests", {})
        assert.truthy(Info.frame(it, it.id("quests")))
        assert.are.same({}, it.seen)
    end)

    it("keeps its place and settings while its AddOn is away", function()
        local id = "x__Angler__quests"
        local it = Public.boot({ places = places("quests"), saved = { items = { [id] = { goal = 20 } } } })
        assert.are.same({ id }, it.IB.Places("b1", "s1"))
        it.add("quests", { defaults = { goal = 10 } })
        assert.equals(20, it.bar.Get("quests", "goal"))
        assert.truthy(Info.frame(it, id))
    end)

    it("has an id of its own for every folder", function()
        local folders = { "My_Mod", "My-Mod", "My.Mod", "My Mod", "!MyMod", "My_5fMod", "MyMod" }
        local titles = {}
        for _, folder in ipairs(folders) do
            titles[folder] = folder
        end
        local it = Public.boot({ titles = titles })
        local handles = {}
        for i, folder in ipairs(folders) do
            handles[i] = it.api.InfoBar(folder, 1, 0)
            assert.is_true(handles[i].Add("a", {
                name = "A",
                defaults = { n = 0 },
                cells = function()
                    return 1
                end,
            }))
            assert.is_true(handles[i].Set("a", "n", i))
        end
        for i, folder in ipairs(folders) do
            assert.equals(i, handles[i].Get("a", "n"), folder)
        end
        local ids = {}
        for _, item in ipairs(it.IB.Items()) do
            assert.truthy(string.match(item.id, "^[%w_]+$"))
            assert.equals(nil, ids[item.id])
            ids[item.id] = true
        end
        assert.truthy(it.IB.Item("x__My_5fMod__a"))
        assert.are.same({}, it.seen)
    end)

    it("is refused without a key, a name or cells, and the AddOn goes on", function()
        local it = Public.boot()
        local function cells()
            return 1
        end
        local fine = { name = "A", cells = cells }
        for i, case in ipairs({
            { nil, fine },
            { "", fine },
            { "a b", fine },
            { secret("a"), fine },
            { 3, fine },
            { it.bar, "a", fine }, -- written with a colon
            { "a", nil },
            { "a", { cells = cells } },
            { "a", { name = "|cffffffff|r", cells = cells } },
            { "a", { name = secret("A"), cells = cells } },
            { "a", { name = "A" } },
            { "a", { name = "A", cells = 3 } },
        }) do
            local ok, why = it.bar.Add(case[1], case[2], case[3])
            assert.is_false(ok, "case " .. i)
            assert.equals("string", type(why))
        end
        assert.equals(0, #it.IB.Items())
        assert.is_true(it.bar.Add("a", fine))
        assert.is_false((it.bar.Add("a", fine)))
        for _, message in ipairs(it.seen) do
            assert.truthy(string.find(message, "^Interface/AddOns/Angler/ Info Bar "), message)
        end
    end)

    it("works without a field that is wrong or unknown, which is named", function()
        local it = Public.boot({ places = places("a") })
        assert.is_true(it.add("a", {
            evnts = {},
            label = {},
            icon = "nothing like this",
            events = { "NO_SUCH_EVENT", 3, "COMBAT_LOG_EVENT_UNFILTERED", "MINIMAP_PING", "QUEST_TURNED_IN" },
            every = 0.1,
            tooltip = "text",
            defaults = { ["a.b"] = 1, show = "icon", bad = {}, inf = math.huge, hidden = secret(1), good = 1 },
        }))
        assert.equals("1", it.text("a"))
        for _, words in ipairs({
            'the item has an unknown field "evnts"',
            "label is not a text",
            "icon is not a name",
            'no event "NO_SUCH_EVENT"',
            'no event "3"',
            "COMBAT_LOG_EVENT_UNFILTERED is closed to AddOns",
            "MINIMAP_PING is not one a frame can hear",
            "every is less than 1",
            "tooltip is not a function",
            'the setting "a.b" needs a name',
            'the setting "show" is the player\'s',
            'the default of "bad"',
            'the default of "inf"',
            'the default of "hidden"',
        }) do
            assert.is_true(has(it, words), words)
        end
        assert.equals(1, it.IB.Item(it.id("a")).every)
        assert.equals("QUEST_TURNED_IN", table.concat(it.IB.Item(it.id("a")).events, " "))
        assert.equals(1, it.bar.Get("a", "good"))
    end)
end)

describe("what cells gives", function()
    -- it.now = what cells gives next.
    local function boot()
        local it = Public.boot({ places = places("a", "b") })
        it.add("a", {
            cells = function()
                return it.now
            end,
        })
        it.add("b", {})
        function it.give(value)
            it.now = value
            return it.text("a")
        end
        return it
    end

    it("may be a text, a number, a list, or nothing", function()
        local it = boot()
        assert.equals("", it.give(nil))
        assert.equals("", it.give({}))
        assert.equals("5", it.give(5))
        assert.equals("five", it.give("five"))
        assert.equals("a | 2", it.give({ { text = "a" }, { text = 2 } }))
        assert.equals("1", it.give({ { text = 1 } })) -- nothing of the longer list stays
        assert.are.same({}, it.seen)
    end)

    it("loses codes, and is cut at whole letters", function()
        local it = boot()
        assert.equals("red link", it.give("|cffff0000red|r |Hitem:1|hlink|h|TInterface\\x:0|t"))
        assert.equals("two lines", it.give("two|nlines"))
        assert.equals(60, #it.give(string.rep("x", 99)))
        assert.equals(string.rep("\195\164", 60), it.give(string.rep("\195\164", 99)))
    end)

    it("is refused cell by cell, and no bar stops for it", function()
        local it = boot()
        local bad = { {}, function() end, 0 / 0, math.huge, true, secret("s") }
        local fields = {
            text = function(v)
                return { text = v }
            end,
            color = function(v)
                return { color = v }
            end,
            dim = function(v)
                return { dim = v }
            end,
            icon = function(v)
                return { icon = v }
            end,
            label = function(v)
                return { label = v }
            end,
            bar = function(v)
                return { bar = v }
            end,
            value = function(v)
                return { bar = { value = v, max = 1 } }
            end,
            max = function(v)
                return { bar = { value = 1, max = v } }
            end,
            barColor = function(v)
                return { bar = { value = 1, max = 1, color = v } }
            end,
        }
        local secretFits = { text = true, value = true, max = true }
        for field, make in pairs(fields) do
            for i, value in ipairs(bad) do
                local cell = make(value)
                it.now = { cell, { text = "ok" } }
                it.bar.Update("a")
                it.session:flush()
                local got = it.IB.Read(it.id("a"))
                local fine = field == "dim" and value == true or i == #bad and secretFits[field]
                assert.equals(fine and 2 or 1, #got, field .. " " .. i)
                assert.equals("ok", got[#got].text)
                assert.equals(nil, it.ns.infoBarError)
            end
        end
        for _, value in ipairs({ { text = "one cell" }, { 1, 2 }, true, function() end, 0 / 0 }) do
            it.now = value
            it.bar.Update("a")
            it.session:flush()
            assert.equals("", it.text("a"))
        end
        assert.is_true(has(it, "cells gave one cell and not a list"))
        assert.equals(nil, it.ns.infoBarError)
        assert.is_false(it.IB.IsBroken(it.id("a")))
        assert.truthy(Info.frame(it, it.id("b")))
        for _, message in ipairs(it.seen) do
            assert.truthy(string.find(message, '^Interface/AddOns/Angler/ Info Bar item "a": '), message)
        end
    end)

    it("hands a secret on unread, as one value or in a cell", function()
        local it = boot()
        local hidden = secret(12)
        it.now = hidden
        it.bar.Update("a")
        it.session:flush()
        local cell = it.IB.Read(it.id("a"))[1]
        assert.is_true(rawequal(cell.text, hidden))
        it.now = { { text = hidden, bar = { value = hidden, max = hidden } } }
        it.bar.Update("a")
        it.session:flush()
        cell = it.IB.Read(it.id("a"))[1]
        assert.is_true(rawequal(cell.bar.max, hidden))
        assert.truthy(Info.frame(it, it.id("a")))
        assert.are.same({}, it.seen)
    end)

    it("has at most six cells", function()
        local it = boot()
        local many = {}
        for i = 1, 9 do
            many[i] = { text = i }
        end
        assert.equals("1 | 2 | 3 | 4 | 5 | 6", it.give(many))
    end)

    it("takes icons by name, file, number and atlas", function()
        local it = boot()
        it.env.C_Texture = {
            GetAtlasInfo = function(atlas)
                return atlas == "there" and {} or nil
            end,
        }
        local file = "Interface\\Icons\\INV_Misc_Book_09"
        it.give({ { icon = "coin" }, { icon = file }, { icon = 134400 }, { icon = { atlas = "there" } } })
        local got = it.IB.Read(it.id("a"))
        assert.equals("coin", got[1].icon)
        assert.equals(file, got[2].icon.file)
        assert.equals(134400, got[3].icon)
        assert.equals("there", got[4].icon.atlas)
        it.give({ { icon = { atlas = "gone" } }, { icon = "a\\b|t" }, { icon = "money" } })
        assert.equals(0, #it.IB.Read(it.id("a")))
    end)
end)

describe("an error of an author's", function()
    it("stops that item alone, and reaches the error handler once, as it was", function()
        for _, field in ipairs({ "cells", "start", "event", "icon" }) do
            local it = Public.boot({ places = places("bad", "good") })
            it.add("good", {})
            it.add("bad", {
                name = "Quests done",
                events = { "QUEST_TURNED_IN" },
                [field] = function()
                    error("Interface/AddOns/Angler/Main.lua:7: broke in " .. field, 0)
                end,
            })
            it.session:fire("QUEST_TURNED_IN", 1, 2, 3)
            it.session:flush()
            it.bar.Update("bad")
            it.session:flush()
            assert.is_true(it.IB.IsBroken(it.id("bad")), field)
            assert.are.same({ "Interface/AddOns/Angler/Main.lua:7: broke in " .. field }, it.seen)
            assert.equals(nil, Info.frame(it, it.id("bad")))
            assert.truthy(Info.frame(it, it.id("good")))
            assert.equals(nil, it.ns.infoBarError)
            local line = "Quests done stopped: an error in Angler."
            local _, count = string.gsub(it.said(), line, "")
            assert.equals(1, count)
        end
    end)

    it("is reported while their code is still on the stack", function()
        local it = Public.boot({ places = places("bad") })
        local stack
        it.env.geterrorhandler = function()
            return function()
                stack = debug.traceback()
            end
        end
        local function deepInTheirs()
            local n = nil + 1
            return n
        end
        it.add("bad", {
            cells = function()
                local out = deepInTheirs()
                return out
            end,
        })
        local _, count = string.gsub(stack, "infobar_public_spec%.lua", "")
        assert.is_true(count >= 2, stack)
    end)

    it("in click, stop or available fails only that call", function()
        local it = Public.boot({ places = places("a") })
        local broken = false
        it.add("a", {
            click = function()
                error("click")
            end,
            stop = function()
                error("stop")
            end,
            available = function()
                if broken then
                    error("available")
                end
            end,
        })
        it.session:script(Info.frame(it, it.id("a")), "OnClick", "LeftButton")
        assert.is_true(has(it, "click"))
        assert.truthy(Info.frame(it, it.id("a")))
        broken = true
        it.bar.Update("a")
        it.session:flush()
        assert.equals(nil, Info.frame(it, it.id("a")))
        assert.is_true(has(it, "available"))
        assert.is_true(has(it, "stop"))
        assert.is_false(it.IB.IsBroken(it.id("a")))
        broken = false
        it.bar.Update("a")
        it.session:flush()
        assert.truthy(Info.frame(it, it.id("a")))
    end)
end)

describe("reading again", function()
    -- A clock for C_Timer.After: it.run(seconds) lets that time pass, one frame each hundredth.
    local function clock(it)
        local now, waiting = 0, {}
        it.env.C_Timer.After = function(seconds, fn)
            waiting[#waiting + 1] = { now + seconds, fn }
        end
        function it.run(seconds, each)
            for _ = 1, seconds * 100 do
                now = now + 0.01
                if each then
                    each()
                end
                local due = waiting
                waiting = {}
                for _, one in ipairs(due) do
                    if one[1] <= now then
                        one[2]()
                    else
                        waiting[#waiting + 1] = one
                    end
                end
            end
        end
    end

    it("happens at most ten times a second", function()
        local it = Public.boot({ places = places("a") })
        local reads = 0
        it.add("a", {
            events = { "QUEST_TURNED_IN" },
            cells = function()
                reads = reads + 1
                return reads
            end,
        })
        clock(it)
        reads = 0
        it.run(1, function()
            it.bar.Update("a")
            it.session:fire("QUEST_TURNED_IN", 1, 2, 3)
        end)
        assert.is_true(reads >= 5 and reads <= 10, tostring(reads))
    end)

    it("does not follow an event the author says no to, whose values come untouched", function()
        local it = Public.boot({ places = places("a") })
        local heard, reads, answer = {}, 0, false
        it.add("a", {
            events = { "QUEST_TURNED_IN", { "UNIT_AURA", "player" } },
            event = function(...)
                heard = { ... }
                return answer
            end,
            cells = function()
                reads = reads + 1
                return 1
            end,
        })
        reads = 0
        local hidden = secret(3)
        it.session:fire("QUEST_TURNED_IN", 1, hidden)
        it.session:flush()
        assert.equals("QUEST_TURNED_IN", heard[1])
        assert.is_true(rawequal(heard[3], hidden))
        assert.equals(0, reads)
        answer = nil
        it.session:fire("QUEST_TURNED_IN", 1, 2)
        it.session:flush()
        assert.equals(1, reads)
        assert.are.same({}, it.seen)
    end)

    it("asks nothing of an item on no bar, or while the player wants none of them", function()
        local calls = {}
        local function item()
            local out = { events = { "QUEST_TURNED_IN" }, every = 5 }
            for _, field in ipairs({ "cells", "start", "stop", "event", "available", "icon" }) do
                out[field] = function()
                    calls[#calls + 1] = field
                    return field == "cells" and 1 or field == "available" or nil
                end
            end
            return out
        end
        local it = Public.boot({ places = { b1 = { s1 = { "own" } } } })
        it.IB.Register(Info.item("own"))
        it.add("a", item())
        it.session:fire("QUEST_TURNED_IN", 1, 2, 3)
        it.session:flush()
        assert.equals("", table.concat(calls, " "))

        it = Public.boot({ places = places("a"), saved = { others = false } })
        it.add("a", item())
        it.bar.Update("a")
        it.session:fire("QUEST_TURNED_IN", 1, 2, 3)
        it.session:flush()
        assert.equals("", table.concat(calls, " "))
        assert.equals(nil, Info.frame(it, it.id("a")))

        it.IB.Set("others", true)
        it.session:flush()
        assert.truthy(Info.frame(it, it.id("a")))
        it.IB.Set("others", false)
        it.session:flush()
        assert.equals(nil, Info.frame(it, it.id("a")))
        assert.equals("stop", calls[#calls])
        assert.are.same({ it.id("a") }, it.IB.Places("b1", "s1"))
    end)
end)

describe("the settings of an item", function()
    local function boot()
        local it = Public.boot({ places = places("a") })
        it.add("a", {
            defaults = { on = false, size = 5, word = "x", tint = { 1, 0, 0 }, pick = "one" },
            options = {
                { type = "slider", key = "size", label = "Size", min = 1, max = 9 },
                { type = "choice", key = "pick", label = "Pick", choices = { { id = "one", label = "1" } } },
            },
        })
        return it
    end

    it("are read with their defaults, and a color is a copy", function()
        local it = boot()
        assert.equals(false, it.bar.Get("a", "on"))
        assert.are.same({ 1, 0, 0 }, it.bar.Get("a", "tint"))
        it.bar.Get("a", "tint")[1] = 0.5
        assert.are.same({ 1, 0, 0 }, it.bar.Get("a", "tint"))
        assert.are.same({}, it.seen)
        assert.equals(nil, it.bar.Get("a", "nothing"))
        assert.equals(nil, it.bar.Get("a", secret("on")))
        assert.equals(nil, it.bar.Get("b", "on"))
    end)

    it("are saved when they fit, and the bar follows", function()
        local it = boot()
        assert.is_true(it.bar.Set("a", "on", true))
        assert.equals(true, it.IB.ItemGet(it.id("a"), "on"))
        assert.is_true(it.bar.Set("a", "tint", { 0, 1, 0 }))
        assert.are.same({ 0, 1, 0 }, it.bar.Get("a", "tint"))
        for setting, value in pairs({ on = 1, size = 10, word = secret("x"), tint = { 1, 2, 3 }, pick = "two" }) do
            assert.is_false(it.bar.Set("a", setting, value), setting)
        end
        assert.is_false(it.bar.Set("a", "nothing", 1))
        assert.is_false(it.bar.Set("b", "on", true))
    end)

    it("fall back to the default when the saved one does not fit", function()
        local it = boot()
        it.IB.ItemSet(it.id("a"), "size", "large")
        it.IB.ItemSet(it.id("a"), "pick", "of an older version")
        assert.equals(5, it.bar.Get("a", "size"))
        assert.equals("one", it.bar.Get("a", "pick"))
    end)

    it("cannot be saved before login", function()
        local saved
        Public.boot({
            early = function(env, it)
                it.bar = env.LustreAPI.InfoBar("Angler", 1, 0)
                it.bar.Add("a", {
                    name = "A",
                    defaults = { n = 1 },
                    cells = function()
                        return 1
                    end,
                })
                saved = it.bar.Set("a", "n", 2)
            end,
        })
        assert.is_false(saved)
    end)
end)

describe("LustreAPI.Check", function()
    it("says what was asked for, where each item is, and what was refused", function()
        local it = Public.boot({ places = places("a", "bad") })
        it.add("a", { name = "Apples", typo = 1 })
        it.add("b", { name = "Pears" })
        it.add("bad", {
            name = "Plums",
            cells = function()
                error("x")
            end,
        })
        it.api.Check("Angler")
        for _, words in ipairs({
            "Angler asked for Info Bar 1.0. This Lustre has 1.0.",
            "Apples (a): shown.",
            "Pears (b): on no bar.",
            "Plums (bad): stopped by an error, until a reload.",
            'Refused: item "a": the item has an unknown field "typo".',
        }) do
            assert.truthy(it.said():find(words, 1, true), words)
        end
        it.api.InfoBar("Angler", 1, 5)
        it.api.Check("Angler")
        assert.truthy(
            it.said():find("asked for Info Bar 1.5. This Lustre has 1.0. This Lustre is older than that.", 1, true)
        )
        it.api.Check("Nobody")
        it.api.Check(nil)
        assert.truthy(it.said():find('"Nobody" has not asked', 1, true))
    end)
end)
