-- examples/LustreInfoBarExample: the real file, loaded against LustreAPI. It uses nothing API.md does not name.
local Public = dofile("tests/Lustre/infobar_public.lua")(Harness)
local Info = Public.Info

local FOLDER = "LustreInfoBarExample"
local ID = "x__LustreInfoBarExample__quests"
local DIR = "examples/LustreInfoBarExample/"

local function boot(more)
    local it = Public.boot({
        places = { b1 = { s1 = { ID } } },
        titles = { [FOLDER] = "Lustre Info Bar Example" },
        early = function(env, it)
            if more then
                more(env)
            end
            local chunk = assert(loadfile(DIR .. "Example.lua"))
            setfenv(chunk, env)
            chunk(FOLDER, {})
            it.bar = env.LustreAPI and env.LustreAPI.InfoBar(FOLDER, 1, 0)
        end,
    })
    function it.cells()
        return it.IB.Read(ID)
    end
    function it.turnIn(id, xp, copper)
        it.session:fire("QUEST_TURNED_IN", id, xp, copper)
        it.session:flush()
    end
    return it
end

describe("the example for authors", function()
    it("counts quests, without a complaint", function()
        local it = boot()
        assert.truthy(Info.frame(it, ID))
        assert.equals("0", it.cells()[1].text)
        it.turnIn(7, 100, 250)
        it.turnIn(8, 50, 0)
        assert.equals("2", it.cells()[1].text)
        assert.equals(2, it.cells()[2].bar.value)
        assert.equals(10, it.cells()[2].bar.max)
        it.bar.Set("quests", "unit", "experience")
        assert.equals("150", it.cells()[1].text)
        it.bar.Set("quests", "showBar", false)
        assert.equals(1, #it.cells())
        assert.are.same({}, it.seen)
    end)

    it("has a tooltip and a menu", function()
        local it = boot()
        it.turnIn(7, 100, 250)
        it.session:script(Info.frame(it, ID), "OnEnter")
        local text = it.env.GameTooltip:text()
        for _, words in ipairs({ "Quests done", "Quest 7", "From Lustre Info Bar Example.", "start again" }) do
            assert.truthy(string.find(text, words, 1, true), words .. " in\n" .. text)
        end
        assert.equals("1 of 10", it.bars())
        it.session:script(Info.frame(it, ID), "OnClick", "LeftButton")
        assert.equals(1, #it.world.menus)
        assert.are.same({}, it.seen)
    end)

    it("has an option of each type, and breaks when it is told to", function()
        local it = boot()
        local types = {}
        for _, row in ipairs(it.IB.Item(ID).options()) do
            types[#types + 1] = row.type
        end
        -- our list of choices is a row of our own, and its item says so
        assert.equals("custom color toggle slider text toggle", table.concat(types, " "))
        it.bar.Set("quests", "broken", true)
        it.session:flush()
        assert.is_true(it.IB.IsBroken(ID))
        assert.equals(1, #it.seen)
        assert.truthy(string.find(it.seen[1], "Example.lua:", 1, true))
        assert.truthy(string.find(it.said(), "stopped: an error in Lustre Info Bar Example.", 1, true))
    end)

    it("does nothing with a Lustre that has no LustreAPI", function()
        local it = boot(function(env)
            env.LustreAPI = nil
        end)
        assert.equals(nil, it.IB.Item(ID))
        assert.are.same({}, it.seen)
    end)

    it("gives no license, as long as none is decided", function()
        for _, path in ipairs({ DIR .. "README.md", DIR .. "Example.lua", DIR .. FOLDER .. ".toc" }) do
            assert.truthy(string.find(Public.read(path), "[Nn]o [Ll]icense"), path)
        end
        assert.truthy(string.find(Public.read("addons/Lustre/API.md"), "gives you no license to copy", 1, true))
    end)
end)
