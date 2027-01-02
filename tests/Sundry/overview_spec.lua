-- The Overview page (ADR-0128) is the first of Sundry's pages. Its code is tested in tests/Lustre/overview_spec.lua.
local Boot = dofile("tests/Sundry/boot.lua")

describe("the Overview page", function()
    it("is the first page and builds without an error", function()
        local game = Boot.start(Harness)
        local page = game.module.options.pages[1]
        assert.equals("overview", page.id)
        local item, env = page.groups[1].items[1], game.session.env
        local card = env.CreateFrame("Frame", nil, env.UIParent)
        card:SetSize(700, 30)
        local row = env.CreateFrame("Frame", nil, card)
        row:SetSize(700, 30)
        item.build(row)
        item.update(row)
        assert.is_true(item.height(row) >= game.ns.Overview.height)
        assert.equals(0, #game.session:errors())
    end)

    it("promises nothing that waits for a test in the game", function()
        local game = Boot.start(Harness)
        local words = {}
        for _, stop in ipairs(game.ns.WelcomeWords.stops) do
            words[#words + 1] = string.lower(stop.title .. " " .. stop.text)
        end
        local all = table.concat(words, " ")
        assert.is_not_nil(string.find(all, "thanks for a buff", 1, true))
        for _, word in ipairs({ "sound", "battleground" }) do
            assert.is_nil(string.find(all, word, 1, true), word)
        end
    end)
end)
