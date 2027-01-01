-- Moving an item by hand (InfoBar/Drag.lua), and the tooltip (InfoBar/Tip.lua).
local Info = dofile("tests/Lustre/infobar.lua")(Harness)
local item, saved = Info.item, Info.saved

local function boot(more, clicked)
    return Info.boot({
        infoBar = saved({ b1 = { s1 = { "a", "b" } } }, more),
        before = function(IB)
            IB.Register(item("a", "1", {
                click = function()
                    clicked[#clicked + 1] = "a"
                end,
                tip = function(tip)
                    tip:Title("The a")
                end,
            }))
            IB.Register(item("b"))
        end,
    })
end

local function start(it, id, button)
    it.down[button] = true
    local frame = Info.frame(it, id)
    Info.point(it, frame)
    it.session:script(frame, "OnDragStart", button)
    return frame
end

-- The ghost is the one frame that has the drag's OnUpdate.
local function ghostOf(it)
    for _, frame in ipairs(it.world.frames or {}) do
        if frame:GetScript("OnKeyDown") and frame:GetScript("OnUpdate") and frame:IsShown() then
            return frame
        end
    end
end

describe("dragging an item", function()
    it("moves it to where it is let go, in an empty section too, and does not count as a click", function()
        local clicked = {}
        local it = boot(nil, clicked)
        local frame = start(it, "a", "LeftButton")
        assert.is_true(it.IB.Drag.Busy())
        local points = frame:GetPoint(1)
        Info.point(it, it.IB.Shown()[1].frame, 0.99)
        it.tick()
        assert.equals(points, frame:GetPoint(1)) -- the item itself stays where it is
        assert.are.same({ "b1", "s1", 1 }, { it.IB.Where("a") })
        it.session:script(frame, "OnDragStop")
        frame:Click("LeftButton")
        assert.equals(0, #clicked)
        assert.are.same({ "b1", "s5", 1 }, { it.IB.Where("a") })
        it.session:flush()
        assert.is_false(it.IB.Drag.Busy())
        Info.frame(it, "a"):Click("LeftButton")
        assert.equals(1, #clicked)
    end)

    it("works with the right button when the places are locked, and only with that", function()
        local it = boot({ locked = true }, {})
        start(it, "a", "LeftButton")
        assert.is_false(it.IB.Drag.Busy())
        start(it, "a", "RightButton")
        assert.is_true(it.IB.Drag.Busy())
    end)

    it("moves nothing when it is let go beside every bar", function()
        local it = boot(nil, {})
        local frame = start(it, "a", "RightButton")
        it.world.cursor = { 900, 700 }
        it.tick()
        it.session:script(frame, "OnDragStop")
        assert.are.same({ "b1", "s1", 1 }, { it.IB.Where("a") })
    end)

    it("ends when the button was let go where no frame heard it", function()
        local it = boot(nil, {})
        start(it, "a", "RightButton")
        Info.point(it, it.IB.Shown()[1].frame, 0.5)
        it.tick()
        it.down.RightButton = nil
        it.tick()
        assert.are.same({ "b1", "s3", 1 }, { it.IB.Where("a") })
    end)

    it("is cancelled by Escape, and other keys go on to the game", function()
        local it = boot(nil, {})
        start(it, "a", "RightButton")
        Info.point(it, it.IB.Shown()[1].frame, 0.5)
        it.tick()
        local ghost = ghostOf(it)
        assert.is_true(it.session:key(ghost, "W"))
        assert.is_true(it.IB.Drag.Busy())
        assert.is_false(it.session:key(ghost, "ESCAPE"))
        it.session:flush()
        assert.is_false(it.IB.Drag.Busy())
        assert.is_false(ghost:IsShown())
        assert.are.same({ "b1", "s1", 1 }, { it.IB.Where("a") })
        start(it, "a", "RightButton") -- the next drag passes keys on again
        assert.is_true(it.session:key(ghost, "W"))
    end)

    it("is cancelled by a fight, and does not start in one", function()
        local it = boot(nil, {})
        start(it, "a", "RightButton")
        it.session:setCombat(true)
        it.session:flush()
        assert.is_false(it.IB.Drag.Busy())
        start(it, "a", "RightButton")
        assert.is_false(it.IB.Drag.Busy())
        assert.equals(0, #it.world.restrictedCalls)
        assert.equals(0, #it.seen)
    end)

    it("goes to another bar", function()
        local it = boot({ bars = { b2 = { on = true } } }, {})
        local frame = start(it, "a", "LeftButton")
        Info.point(it, it.IB.Shown()[2].frame, 0.5)
        it.tick()
        it.session:script(frame, "OnDragStop")
        assert.are.same({ "b2", "s3", 1 }, { it.IB.Where("a") })
    end)

    it("goes to the bar the pointer is on, before one that is only near", function()
        local function drop(share)
            local it = boot({ bars = { b2 = { on = true, place = "bottom" } } }, {})
            local frame = start(it, "a", "LeftButton")
            Info.point(it, it.IB.Shown()[2].frame, 0.5, share)
            it.tick()
            it.session:script(frame, "OnDragStop")
            return (it.IB.Where("a"))
        end
        assert.equals("b2", drop(0.4))
        assert.equals("b2", drop(0.05))
        assert.equals("b2", drop(1.4)) -- beside both: the nearer one
        assert.equals("b1", drop(-0.4))
    end)
end)

describe("dragging an item with a secure button", function()
    -- places = the items of bar 1, "home" is the one with the button.
    local function hover(places, width)
        local clicked = {}
        local it = Info.boot({
            infoBar = saved({ b1 = places }, { bars = { b1 = { on = true, width = width } } }),
            before = function(IB)
                for _, id in ipairs({ "x", "b" }) do
                    IB.Register(item(id, "1", {
                        click = function()
                            clicked[#clicked + 1] = id
                        end,
                    }))
                end
                IB.Register(item("home", "1", {
                    tip = function(tip)
                        tip:Title("Home")
                    end,
                    secure = function()
                        return { type1 = "item", item1 = "item:6948" }
                    end,
                }))
            end,
        })
        local frame = Info.frame(it, "home")
        Info.point(it, frame)
        it.session:script(frame, "OnEnter")
        it.clicked = clicked
        it.button = it.fake.casters[1].button
        it.button._mouseOver = true
        it.session:script(it.button, "OnEnter")
        return it
    end
    local function drag(it)
        it.down.LeftButton = true
        it.session:script(it.button, "OnDragStart")
    end
    local function release(it)
        it.down.LeftButton = nil
        it.session:script(it.button, "OnDragStop")
    end
    -- The item under the pointer, which the game tells once nothing lies above it.
    local function under(it)
        local x, y = unpack(it.world.cursor)
        for _, id in ipairs({ "home", "x", "b" }) do
            local frame = Info.frame(it, id)
            local l, b, w, h = 0, 0, 0, 0
            if frame then
                l, b, w, h = Info.rect(frame, it.env.UIParent)
            end
            if x >= l and x <= l + w and y >= b and y <= b + h then
                return id, frame
            end
        end
    end
    -- Nothing is left of the button, and the item takes the mouse again: tooltip, button and the next drag.
    local function works(it)
        it.session:flush()
        assert.is_false(it.button:IsShown())
        local frame = Info.frame(it, "home")
        Info.point(it, frame)
        it.session:script(frame, "OnEnter")
        assert.is_true(it.button:IsShown())
        assert.equals(frame, it.button.row)
        assert.is_true(it.env.GameTooltip:IsShown())
        drag(it)
        assert.is_true(it.IB.Drag.Busy())
        release(it)
        it.session:flush()
        assert.are.same({}, it.seen)
        assert.equals(0, #it.world.restrictedCalls)
    end

    it("leaves no button behind when it is dropped in place", function()
        for _, width in ipairs({ "fit", "full" }) do
            local it = hover({ s1 = { "home", "b" } }, width)
            drag(it)
            it.tick()
            release(it)
            works(it)
        end
    end)

    it("leaves none after Escape, once the mouse button is let go", function()
        for _, width in ipairs({ "fit", "full" }) do
            local it = hover({ s1 = { "home", "b" } }, width)
            drag(it)
            assert.is_false(it.session:key(ghostOf(it), "ESCAPE"))
            it.session:flush()
            assert.is_false(it.IB.Drag.Busy())
            release(it)
            works(it)
        end
    end)

    it("leaves none when the pointer left the button and came back", function()
        local it = hover({ s1 = { "home", "b" } }, "full")
        drag(it)
        it.button._mouseOver = false
        it.session:script(it.button, "OnLeave")
        it.button._mouseOver = true
        it.session:script(it.button, "OnEnter")
        it.tick()
        release(it)
        works(it)
    end)

    it("leaves none when the drag did not start, because the places are locked", function()
        local it = hover({ s1 = { "home", "b" } }, "fit")
        it.IB.Set("locked", true)
        it.session:flush()
        local home = Info.frame(it, "home")
        it.session:script(home, "OnEnter")
        drag(it)
        assert.is_false(it.IB.Drag.Busy())
        it.session:script(it.button, "OnLeave")
        it.IB.Set("locked", false)
        release(it)
        works(it)
    end)

    it("does not leave it over another item", function()
        local it = hover({ s1 = { "x" }, s2 = { "home", "b" } }, "fit")
        -- A short drag: let go at the same point, where the items are others now.
        drag(it)
        it.tick()
        release(it)
        it.session:flush()
        assert.is_false(it.button:IsShown())
        local id, frame = under(it)
        assert.equals("b", id)
        it.session:script(frame, "OnEnter")
        assert.is_false(it.button:IsShown())
        frame:Click("LeftButton")
        assert.are.same({ "b" }, it.clicked)
        works(it)
    end)

    it("ends with a fight, without a call the game forbids", function()
        local it = hover({ s1 = { "home", "b" } }, "fit")
        drag(it)
        it.session:setCombat(true)
        it.session:flush()
        assert.is_false(it.IB.Drag.Busy())
        assert.is_false(it.button:IsShown())
        it.session:setCombat(false)
        works(it)
    end)
end)

describe("the Info Bar's tooltip", function()
    local function show(tip, more)
        local it = Info.boot({
            infoBar = saved({ b1 = { s1 = { "a" } } }, more),
            before = function(IB)
                IB.Register(item("a", "1", { tip = tip, events = { "PLAYER_MONEY" } }))
            end,
        })
        it.session:script(Info.frame(it, "a"), "OnEnter")
        return it, it.env.GameTooltip
    end

    it("leaves out a heading with nothing under it, counts what does not fit, and ends with the clicks", function()
        local it, tip = show(function(tip)
            tip:Title("Gold", "5")
            tip:Click("Click: open your bags")
            tip:Head("Nothing")
            tip:Head("Coins")
            local rows = {}
            for i = 1, 5 do
                rows[i] = { left = "row" .. i, right = i }
            end
            tip:List(rows, 3)
            tip:Head("Nothing here either")
        end)
        assert.equals(
            "Gold | 5\n \nCoins\nrow1 | 1\nrow2 | 2\nrow3 | 3\nand 2 more\n \nClick: open your bags",
            tip:text()
        )
        assert.equals(0, #it.seen)
    end)

    it("keeps the line of a click in a fight, and says when the click works again", function()
        local it, tip = show(function(tip)
            tip:Title("Gold")
            tip:Click("Click: open your bags", true)
            tip:Click("Right-click: a menu")
        end)
        local function text()
            it.session:script(Info.frame(it, "a"), "OnEnter")
            return tip:text()
        end
        assert.equals("Gold\n \nClick: open your bags\nRight-click: a menu", text())
        it.session:setCombat(true)
        assert.equals("Gold\n \nClick: open your bags (after combat)\nRight-click: a menu", text())
    end)

    it("stands above a bar at the bottom, and below one at the top", function()
        local function side(place)
            local _, tip = show(function(tip)
                tip:Title("x")
            end, { bars = { b1 = { on = true, place = place, width = "fit" } } })
            return (tip:GetPoint(1))
        end
        assert.equals("BOTTOM", side("bottom"))
        assert.equals("TOP", side("top"))
        assert.equals("LEFT", side("left"))
        assert.equals("RIGHT", side("right"))
    end)

    it("takes secrets as they are, in rows and bars", function()
        local it, tip = show(function(tip)
            tip:Row({ icon = 5, left = Harness.secret("name"), right = Harness.secret(5) })
            tip:Bar(Harness.secret(5), Harness.secret(10), Harness.secret("5 of 10"))
        end)
        assert.equals(0, #it.seen)
        assert.is_true(Harness.isSecret(tip._lines[1].right))
        assert.equals(2, tip:NumLines())
    end)

    it("hides its bars with the tooltip, which others use too", function()
        local it, tip = show(function(tip)
            tip:Bar(5, 10, "half")
        end)
        local bar
        for _, frame in ipairs(it.world.frames) do
            if frame:GetObjectType() == "StatusBar" and frame:GetParent() == tip then
                bar = frame
            end
        end
        assert.is_true(bar:IsShown())
        it.session:script(Info.frame(it, "a"), "OnLeave")
        assert.is_false(bar:IsShown())
    end)

    it("is filled again when its item changes, but not once another owner has it", function()
        local fills = 0
        local it, tip = show(function(tip)
            fills = fills + 1
            tip:Title("x")
        end)
        it.session:fire("PLAYER_MONEY")
        it.session:flush()
        assert.equals(2, fills)
        tip:SetOwner(it.env.UIParent, "ANCHOR_NONE")
        it.session:fire("PLAYER_MONEY")
        it.session:flush()
        assert.equals(2, fills)
    end)

    it("shows nothing rather than half of it after an error, and hints only while the player wants them", function()
        local it, tip = show(function(tip)
            tip:Title("x")
            error("a broken tooltip")
        end)
        assert.is_false(tip:IsShown())
        assert.equals(1, #it.seen)
        local function hint(more)
            local _, shown = show(function(tip_)
                tip_:Title("x")
                tip_:Hint("Glowey's Recipes", "what you can learn")
            end, more)
            return shown:text():find("Glowey", 1, true) ~= nil
        end
        assert.is_true(hint())
        assert.is_false(hint({ hints = false }))
    end)
end)
