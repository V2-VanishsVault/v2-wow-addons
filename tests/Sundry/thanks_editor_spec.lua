-- The window for the messages of Thanks for a buff.
local Boot = dofile("tests/Sundry/boot.lua")

-- Gives the game with the window open: window, ed = Thanks.Editor, boxes() = the words in the boxes that show,
-- list() = what is saved, box(i), press(button), tick(seconds).
local function start(messages, opts)
    opts = opts or {}
    local at = 1000
    local game = Boot.start(Harness, {
        saved = { thanks = true, thanksWhisper = opts.whisper ~= false, thanksMessages = messages },
        char = opts.char,
        install = function(made)
            local env = made.session.env
            env.GetTime = function()
                return at
            end
            env.C_UnitAuras = { GetAuraDataByIndex = function() end, GetAuraDataBySpellName = function() end }
            env.C_ChatInfo = {
                SendChatMessage = function()
                    error("the window whispers to nobody")
                end,
            }
            env.C_Spell = {
                GetSpellName = function()
                    return "Arcane Intellect"
                end,
                GetSpellTexture = function()
                    return 1
                end,
            }
            env.IsInRaid = function() end
            env.UnitName = function()
                return "Tester"
            end
            env.UnitCastingInfo = function()
                return made.casting
            end
            env.UnitChannelInfo = function() end
        end,
    })
    game.ed = game.ns.Thanks.Editor
    game.ed.Open()
    for i = game.framesBefore + 1, #game.session.world.frames do
        local frame = game.session.world.frames[i]
        if frame.scroll and frame.new then
            game.window = frame
        end
    end
    function game.tick(seconds)
        at = at + seconds
    end
    function game.box(i)
        return game.window.lines[i].box
    end
    function game.boxes()
        local out = {}
        for _, line in ipairs(game.window.lines) do
            if line.box:IsShown() then
                out[#out + 1] = line.box:GetText()
            end
        end
        return table.concat(out, "\n")
    end
    function game.list()
        return game.ns.Get("thanksMessages")
    end
    function game.write(i, text)
        game.box(i):SetFocus()
        game.session:type(game.box(i), text)
    end
    return game
end

describe("the window for the messages", function()
    it("changes a message, and keeps the old words of an empty box and after Escape", function()
        local game = start("One\nTwo")
        assert.equals("One\nTwo", game.boxes())
        game.write(1, "  U|no ")
        game.box(1):ClearFocus()
        assert.equals("Uno\nTwo", game.list())
        assert.equals("Uno\nTwo", game.boxes())
        game.write(2, "")
        game.box(2):ClearFocus()
        game.write(1, "Other")
        game.session:script(game.box(1), "OnEscapePressed")
        assert.equals("Uno\nTwo", game.list())
        assert.equals("Uno\nTwo", game.boxes())
        assert.is_true(game.ed.IsShown())
        assert.equals(0, #game.session:errors())
    end)

    it("adds one, not the same twice, and none beyond the most", function()
        local game = start("One")
        local new = game.window.new
        game.session:type(new, "Two")
        game.session:script(new, "OnEnterPressed")
        assert.equals("One\nTwo", game.list())
        assert.equals("", new:GetText())
        game.session:type(new, "One")
        game.window.add:Click()
        assert.equals("One\nTwo", game.list())
        assert.truthy(string.find(game.window.state:GetText(), "in the list already", 1, true))
        local many = {}
        for i = 1, game.ed.MOST do
            many[i] = "Line " .. i
        end
        game.set("thanksMessages", table.concat(many, "\n"))
        game.window.add:Click()
        assert.equals(table.concat(many, "\n"), game.list())
        assert.equals(table.concat(many, "\n"), game.boxes())
        assert.equals(32 * game.ed.MOST, game.window.list:GetHeight())
        assert.is_true(game.window.scroll:GetVerticalScrollRange() > 0)
        assert.equals(0, #game.session:errors())
    end)

    it("takes one out with its X, one for a double click, and Undo brings it back", function()
        local game = start("One\nTwo\nThree")
        local x = game.window.lines[1].remove
        x:Click()
        x:Click()
        assert.equals("Two\nThree", game.list())
        assert.equals("Two\nThree", game.boxes())
        game.window.undo:Click()
        assert.equals("One\nTwo\nThree", game.list())
        assert.is_false(game.window.undo:IsShown())
        for _ = 1, 3 do
            game.tick(1)
            x:Click()
        end
        assert.equals("", game.list())
        assert.is_true(game.window.empty:IsShown())
        assert.equals(0, #game.session:errors())
    end)

    it("saves what was typed before another button acts, and when it closes", function()
        local game = start("One\nTwo")
        game.write(1, "Uno")
        game.window.lines[2].remove:Click()
        assert.equals("Uno", game.list())
        game.write(1, "Eins")
        game.window.close:Click()
        assert.equals("Eins", game.list())
        assert.is_false(game.ed.IsShown())
        assert.is_nil(game.session.world.focus)
    end)

    it("puts our list back with a second click only", function()
        local game = start("One")
        local back = game.window.back
        back:Click()
        back:Click() -- a double click
        assert.equals("One", game.list())
        assert.equals("Click again: yours go", back.text:GetText())
        game.session:flush(1) -- the time is over
        assert.equals("Put our list back", back.text:GetText())
        back:Click()
        game.tick(1)
        back:Click()
        assert.equals(30, #game.ns.Thanks.Messages())
        assert.is_false(back:IsShown())
        game.window.undo:Click()
        assert.equals("One", game.list())
    end)

    it("shows one in your own chat and whispers to nobody", function()
        local game = start("Hi {name}, {buff}!")
        game.window.try:Click()
        local said = table.concat(game.session:chat(), "\n")
        assert.truthy(string.find(said, "only you see this", 1, true))
        assert.truthy(string.find(said, "Hi Tester, Arcane Intellect!", 1, true))
        assert.equals(0, #game.session:errors())
    end)

    it("is one step of DaylightUI's Undo for each change", function()
        local game = start("One\nTwo")
        local item, row = game.row("row:thanksMessages"), game.session.env.CreateFrame("Frame")
        row.page, row.item = game.dui.fake.openPage("Sundry.players"), item
        item.build(row)
        game.window.lines[1].remove:Click()
        assert.equals(1, game.dui.Options.Undo.Count())
        game.dui.Options.Undo.Back()
        assert.equals("One\nTwo", game.list())
        assert.equals("One\nTwo", game.boxes())
    end)

    it("offers no Undo once the list changed somewhere else, such as with DaylightUI's Undo", function()
        local game = start("One\nTwo\nThree")
        game.window.lines[1].remove:Click()
        game.tick(1)
        game.window.lines[1].remove:Click()
        assert.equals("Three", game.list())
        assert.is_true(game.window.undo:IsShown())
        game.set("thanksMessages", "One\nTwo\nThree")
        assert.equals("One\nTwo\nThree", game.boxes())
        assert.is_false(game.window.undo:IsShown()) -- it would take "One" out again
        assert.equals("3 messages.", game.window.state:GetText())
        game.window.undo:Click()
        assert.equals("One\nTwo\nThree", game.list())
    end)

    it("says while the whisper is off that none goes out", function()
        local game = start("One", { whisper = false })
        assert.truthy(string.find(game.window.state:GetText(), "none of them goes out", 1, true))
    end)

    it("closes with Escape and lets every other key go on to the game", function()
        local game = start("One")
        assert.is_nil(game.session.world.focus)
        assert.is_true(game.session:key(game.window, "W"))
        game.casting = "Fireball"
        assert.is_true(game.session:key(game.window, "ESCAPE"))
        assert.is_true(game.ed.IsShown())
        game.casting = nil
        assert.is_false(game.session:key(game.window, "ESCAPE"))
        assert.is_false(game.ed.IsShown())
        game.session:flush()
        assert.is_false(game.window._keyboard)
    end)

    it("takes no key in a fight, and its X still closes it", function()
        local game = start("One")
        game.session:setCombat(true)
        assert.is_true(game.session:key(game.window, "ESCAPE"))
        assert.is_true(game.ed.IsShown())
        game.session:setCombat(false)
        assert.is_true(game.window._keyboard)
        game.session:setCombat(true)
        game.window.close:Click()
        assert.is_false(game.ed.IsShown())
        game.ed.Open()
        assert.is_false(game.window._keyboard)
        assert.are.same({}, game.session.world.restrictedCalls)
        assert.equals(0, #game.session:errors())
    end)

    it("remembers where it was put, and a right click forgets it", function()
        local char = { thanksWindow = { x = 30, y = -20 } }
        local game = start("One", { char = char })
        local _, _, _, x, y = game.window:GetPoint(1)
        assert.are.same({ 30, -20 }, { x, y })
        game.session:script(game.window.head, "OnDragStart")
        game.window:ClearAllPoints()
        game.window:SetPoint("CENTER", game.session.env.UIParent, "CENTER", 55, 10)
        game.session:script(game.window.head, "OnDragStop")
        assert.are.same({ x = 55, y = 10 }, char.thanksWindow)
        game.session:script(game.window.head, "OnMouseUp", "RightButton")
        assert.is_nil(char.thanksWindow)
    end)
end)
