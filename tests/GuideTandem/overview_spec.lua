-- The Overview page (ADR-0128) is the first of Guide Tandem's pages. Its code is tested in tests/Lustre/overview_spec.lua.
local Boot = dofile("tests/GuideTandem/boot.lua")

describe("the Overview page", function()
    it("is the first page and builds without an error", function()
        local game = Boot.start(Harness)
        local page = game.dui.fake.modules[Boot.ADDON].options.pages[1]
        assert.equals("overview", page.id)
        local item, env = page.groups[1].items[1], game.session.env
        local card = env.CreateFrame("Frame", nil, env.UIParent)
        card:SetSize(700, 30)
        local row = env.CreateFrame("Frame", nil, card)
        row:SetSize(700, 30)
        item.build(row)
        item.update(row)
        assert.is_true(item.height(row) > 150) -- the mascot, and the features below him
        assert.equals(0, #game.session:errors())
    end)
end)
