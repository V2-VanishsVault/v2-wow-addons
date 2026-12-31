-- The Info Bar's Activity item on the Info Bar's page: what is off at the start, what it says about sharing, the text for
-- grats and the muted people.
local Info = dofile("tests/Lustre/infobar.lua")(Harness)
local Pages = dofile("tests/stubs/pages.lua")

local function boot()
    local it = Info.boot({
        infoBar = Info.saved({ b1 = { s1 = { "activity" } } }, { on = false }),
        art = true,
        before = function(_, it)
            for _, path in ipairs({ "Items/Activity", "Page" }) do
                local chunk = assert(loadfile("addons/Lustre/InfoBar/" .. path .. ".lua"))
                setfenv(chunk, it.env)("Lustre", it.ns)
            end
        end,
    })
    it.page = Pages.open(it.session, it.dui, "Lustre.infobar")
    it.session:flush()
    it.page.refresh()
    it.session:script(it.page.row("Settings for").control, "OnClick")
    it.fake.menu.pick("item:activity")
    it.session:flush()
    it.page.refresh()
    return it
end

describe("the Activity item's options", function()
    it("start with sharing, the chat line and the card off", function()
        local it = boot()
        for _, key in ipairs({ "share", "chat", "card" }) do
            assert.is_false(it.IB.ItemGet("activity", key))
        end
        for _, label in ipairs({ "Share what you do", "A line in the chat", "A card to say grats", "Text for grats" }) do
            assert.truthy(it.page.row(label), label)
        end
        assert.equals(0, #it.seen)
    end)

    it("keep the player's own text for grats, without codes", function()
        local it = boot()
        local box
        for _, one in ipairs(it.fake.inputs) do
            box = one:GetText() == "Grats, {name}!" and one or box
        end
        it.session:type(box, "Yay |cffff0000{name}|r!")
        it.session:script(box, "OnEditFocusLost")
        assert.equals("Yay cffff0000{name}r!", it.IB.ItemGet("activity", "gratsText"))
        it.session:type(box, "   ")
        it.session:script(box, "OnEditFocusLost")
        assert.equals("Yay cffff0000{name}r!", it.IB.ItemGet("activity", "gratsText"))
        assert.equals(0, #it.seen)
    end)

    it("list the muted people and let them back", function()
        local it = boot()
        local A = it.IB.Activity
        A.Mute("Anna-Other")
        it.page.refresh()
        local button
        for _, kid in ipairs(it.fake.buttons) do
            button = kid.text:GetText() == "Unmute" and kid or button
        end
        it.session:script(button, "OnClick")
        assert.same({ "Anna-Other" }, it.fake.menu.keys)
        it.fake.menu.pick("Anna-Other")
        assert.same({}, A.Muted())
        assert.equals(0, #it.seen)
    end)
end)
