-- The Shapes page (addons/Lustre/Shapes/Page.lua): which rows each frame has, what a click saves, Undo and Reset, the
-- example, and the words for what does not show. How it looks is only to be seen in the game.
local boot = dofile("tests/stubs/shapes.lua")(Harness)
local Pages = dofile("tests/stubs/pages.lua")

local function open(saved, opts)
    local t = boot(saved, opts)
    local page = Pages.open(t.session, t.dui, "Lustre.shapes")
    page.refresh()
    function t.click(...)
        page.click(...)
        t.session:flush()
        page.refresh()
    end
    return page, t
end

local function has(page, words)
    for _, label in ipairs(page.shown()) do
        label = type(label) == "function" and label() or label
        if type(label) == "string" and string.find(label, words, 1, true) then
            return true
        end
    end
    return false
end

describe("the Shapes page", function()
    it("starts with DaylightUI's ends, and offers each shape for both", function()
        local page, t = open()
        for _, label in ipairs({ "Left end", "Right end" }) do
            local tiles = page.tiles(label)
            assert.equals("As in DaylightUI", tiles[1])
            assert.equals(#t.ns.ShapeProfiles.LIST + 1, #tiles)
            assert.equals("As in DaylightUI", page.checked(label))
        end
        assert.equals(nil, page.row("Left end: depth"))
        assert.truthy(page.row("Mirror on frames that face you"))
        assert.equals(nil, page.why())
        assert.equals(0, t.hooks())
    end)

    it("puts a shape on with a click, shows its depth, and takes it back with Undo", function()
        local page, t = open()
        t.click("Right end", "Spearhead")
        assert.equals("spear", t.ns.Get("shapes.all.right"))
        assert.equals("Spearhead", page.checked("Right end"))
        assert.truthy(string.find(t.picture(t.frames.player, 1, "right"), "^spear"))
        assert.truthy(page.row("Right end: depth"))
        assert.equals(nil, page.row("Left end: depth"))
        page.row("Undo the last change").item.func()
        t.session:flush()
        assert.equals("daylight", t.ns.Get("shapes.all.right"))
        assert.equals("dui-keep", t.picture(t.frames.player, 1, "right"))
        assert.equals(0, t.hooks())
    end)

    it("has a frame's own ends apart from those of all", function()
        local page, t = open({ place = "target", all = { left = "spear" } })
        assert.equals("As all frames", page.tiles("Left end")[1])
        assert.equals("As all frames", page.checked("Left end"))
        assert.equals(nil, page.row("Mirror on frames that face you"))
        t.click("Left end", "Straight")
        assert.equals("flat", t.ns.Get("shapes.target.left"))
        assert.equals("spear", t.ns.Get("shapes.all.left"))
        assert.equals(nil, page.row("Left end: depth")) -- a straight end has none
        t.ns.Set("shapes.place", "cast")
        page.refresh()
        assert.equals("As its frame", page.tiles("Left end")[1])
    end)

    it("copies the left end to the right one", function()
        local page, t = open({ all = { left = "cut", leftDepth = 0.3 } })
        local row = page.row("Same on both sides")
        assert.equals(false, row.item.disabled())
        row.item.func()
        t.session:flush()
        assert.equals("cut", t.ns.Get("shapes.all.right"))
        assert.equals(0.3, t.ns.Get("shapes.all.rightDepth"))
        assert.equals(true, row.item.disabled())
    end)

    it("says what the player took back on DaylightUI's page, and a new click uses the shape again", function()
        local page, t = open({ all = { left = "spear", right = "spear" } })
        t.dui.fake.playerSets("UnitFrames", "player.slant", false)
        t.session:flush()
        page.refresh()
        assert.is_true(has(page, "Player. Pick a shape again"))
        t.ns.Set("shapes.place", "player")
        page.refresh()
        assert.is_true(has(page, "You set these ends on DaylightUI's page."))
        t.click("Right end", "As all frames") -- it is so already; the click still counts
        assert.equals(false, t.ns.Shapes.Kept("player"))
        assert.truthy(string.find(t.picture(t.frames.player, 1, "right"), "^spear"))
    end)

    it("says that a portrait covers an end", function()
        local page = open({ all = { left = "spear", right = "spear" } }, {
            prepare = function(t)
                t.frames.player.portraitOn = true
            end,
        })
        assert.is_true(has(page, "Where a portrait sits on a frame"))
        local other = open({ all = { left = "spear", right = "spear" } })
        assert.equals(false, has(other, "Where a portrait sits on a frame"))
    end)

    it("does not speak of Glass for an end that the portrait keeps straight", function()
        for _, on in ipairs({ true, false }) do
            local page, t = open({ place = "player", player = { left = "spear", right = "rise" } }, {
                prepare = function(t)
                    t.frames.player.portraitOn = on
                end,
            })
            t.dui.fake.general.shellStyle = "Lustre:glass"
            page.refresh()
            assert.equals(not on, has(page, "Glass cannot follow"))
        end
    end)

    it("says when Glass is picked and cannot follow, and when cast bars cannot", function()
        local page, t = open()
        t.dui.fake.general.shellStyle = "Lustre:glass"
        page.refresh()
        assert.equals(false, has(page, "Glass cannot follow"))
        t.click("Right end", "Angled /")
        assert.equals(false, has(page, "Glass cannot follow"))
        t.click("Right end", "Spearhead")
        assert.is_true(has(page, "Glass cannot follow"))
        t.ns.Set("shapes.place", "cast")
        page.refresh()
        assert.is_true(has(page, "Glass cannot follow"))
        for _, style in ipairs({ "Lustre:metal", "daylight" }) do -- these follow
            t.dui.fake.general.shellStyle = style
            page.refresh()
            assert.equals(false, has(page, "Glass cannot follow"))
        end
        t.CB.EdgeInset = nil
        page.refresh()
        assert.equals("Shapes do not work on the cast bars of this version of DaylightUI.", page.why())
    end)

    it("says when a fight, DaylightUI or an error is in the way", function()
        local page, t = open()
        t.session:setCombat(true)
        t.click("Left end", "Rounded")
        assert.equals("Changes show after the fight.", page.why())
        t.session:setCombat(false)
        t.session:flush()
        page.refresh()
        assert.equals(nil, page.why())
        assert.truthy(string.find(t.picture(t.frames.player, 1, "left"), "^round"))

        page = open(nil, {
            no = "FrameKey",
            prepare = function(s)
                s.own.Refresh = function() end
            end,
        })
        assert.equals("Shapes do not work with this version of DaylightUI.", page.why())

        page, t = open({ all = { left = "spear", right = "spear" } })
        t.Style.BorderPx = function()
            error("a broken border")
        end
        t.Style.LayoutSlant(t.frames.player)
        t.session:flush()
        page.refresh()
        assert.truthy(t.ns.shapesError)
        assert.truthy(string.find(page.why(), "your frames have DaylightUI's ends", 1, true))
        assert.equals(1, #t.errors)
    end)

    it("is put back whole by DaylightUI's Reset page", function()
        local _, t = open({
            place = "pet",
            kept = " player ",
            all = { left = "spear", mirror = false },
            cast = { right = "cut" },
        })
        t.ns.ResetShapes()
        t.session:flush()
        for _, key in ipairs({ "place", "kept", "all.left", "all.mirror", "cast.right" }) do
            assert.equals(t.ns.Default("shapes." .. key), t.ns.Get("shapes." .. key))
        end
        assert.equals(0, t.hooks())
        assert.equals(nil, next(t.held()))
    end)
end)
