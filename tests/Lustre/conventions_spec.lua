-- What Lustre shares with the other plugins of DaylightUI (ADR-0196): its color, its lines in chat, /dui lustre and the
-- line under each page's title.
local Daylight = dofile("tests/stubs/daylightui.lua")

local function boot()
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$" } })
    local dui = Daylight.install(session)
    return session:load("Lustre"), dui, session
end

describe("Lustre among DaylightUI's plugins", function()
    it("has one color, in the sidebar and before its lines in chat", function()
        local ns, dui, session = boot()
        assert.equals("9f83e7", dui.fake.plugins.Lustre.spec.color)
        ns.Say("Hello.")
        assert.equals("|cff9f83e7Lustre|r: Hello.", session:chat()[1])
    end)

    it("opens its first page with /dui lustre", function()
        local _, dui, session = boot()
        dui.fake.commands.lustre("")
        assert.equals("Lustre.overview", dui.fake.opened.page)
        assert.equals(0, #session:errors())
    end)

    it("says what a page is for in a first sentence that is not cut off", function()
        local _, dui = boot()
        for _, page in ipairs(dui.fake.modules.Lustre.options.pages) do
            local first = string.match(page.desc, "^.-%.")
            assert.truthy(first and #first <= 90, page.id)
            assert.truthy(#page.desc <= 130, page.id)
        end
    end)
end)
