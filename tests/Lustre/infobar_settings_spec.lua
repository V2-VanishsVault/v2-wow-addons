-- The Info Bar's places: adding, moving, removing, repairing and the first layout (InfoBar/Settings.lua).
local Info = dofile("tests/Lustre/infobar.lua")(Harness)

local function list(it, bar, section)
    return table.concat(it.IB.Places(bar, section), " ")
end

describe("the Info Bar's places", function()
    it("makes the first layout once, and leaves a bar the player emptied empty", function()
        local it = Info.boot()
        assert.equals("", list(it, "b1", "s1")) -- off: nothing is made yet
        it.IB.Set("on", true)
        it.session:flush()
        assert.equals("currency durability bags", list(it, "b1", "s1"))
        assert.equals("clock", list(it, "b1", "s3"))
        assert.equals("location performance", list(it, "b1", "s5"))
        for _, id in ipairs({ "currency", "durability", "bags", "clock", "location", "performance" }) do
            assert.is_true(it.IB.Remove(id))
        end
        it.IB.Set("on", false)
        it.session:flush()
        it.IB.Set("on", true)
        it.session:flush()
        assert.equals("", list(it, "b1", "s1"))
    end)

    it("does not lay out over places the player made before the bar was on", function()
        local it = Info.boot()
        assert.is_true(it.IB.Add("clock", "b2", "s4"))
        it.IB.Set("on", true)
        it.session:flush()
        assert.equals("", list(it, "b1", "s1"))
        assert.equals("clock", list(it, "b2", "s4"))
    end)

    it("turns the old Stats item into Spec, where the player sees it", function()
        local function boot(places, more)
            local it = Info.boot({ infoBar = Info.saved(places, more) })
            assert.same({}, it.seen)
            return it
        end
        -- Alone: Spec takes its place, in the saved list too.
        local it = boot({ b1 = { s1 = { "a", "stats", "b" } } })
        assert.equals("a spec b", list(it, "b1", "s1"))
        assert.equals("a spec b", table.concat(it.IB.Get("places.b1.s1"), " "))
        -- Beside Spec, before or after it, or elsewhere: it goes.
        assert.equals("spec b", list(boot({ b1 = { s1 = { "stats", "spec", "b" } } }), "b1", "s1"))
        assert.equals("spec b", list(boot({ b1 = { s1 = { "spec", "stats", "b", "stats" } } }), "b1", "s1"))
        it = boot({ b1 = { s1 = { "stats", "a" }, s5 = { "spec" } } })
        assert.equals("a", list(it, "b1", "s1"))
        assert.equals("spec", list(it, "b1", "s5"))
        -- Spec waits on a bar that is off, Stats was in sight.
        it = boot({ b1 = { s2 = { "a", "stats" } }, b2 = { s1 = { "spec", "c" } } }, { bars = { b1 = { on = true } } })
        assert.equals("a spec", list(it, "b1", "s2"))
        assert.equals("c", list(it, "b2", "s1"))
        assert.equals("c", table.concat(it.IB.Get("places.b2.s1"), " "))
    end)

    it("does not bring Spec back from an old list once it was taken off", function()
        local it = Info.boot({ infoBar = Info.saved({}) })
        it.IB.Set("places.b1.s1", { "spec" }) -- as from an imported profile, after the login
        it.IB.Set("places.b2.s1", { "stats" })
        assert.is_true(it.IB.Remove("spec"))
        assert.equals(nil, it.IB.Where("spec"))
    end)

    it("keeps an item in one place at a time", function()
        local it = Info.boot({ infoBar = Info.saved({ b1 = { s1 = { "a", "b" } } }) })
        assert.is_true(it.IB.Add("a", "b1", "s2"))
        assert.equals("b", list(it, "b1", "s1"))
        assert.equals("a", list(it, "b1", "s2"))
        assert.are.same({ "b1", "s2", 1 }, { it.IB.Where("a") })
        assert.is_true(it.IB.Remove("a"))
        assert.equals(nil, it.IB.Where("a"))
        assert.is_false(it.IB.Remove("a"))
    end)

    it("takes an index as the place the item has afterwards", function()
        local it = Info.boot({ infoBar = Info.saved({ b1 = { s1 = { "a", "b", "c" } } }) })
        it.IB.Move("a", "b1", "s1", 2)
        assert.equals("b a c", list(it, "b1", "s1"))
        it.IB.Move("c", "b1", "s1", 1)
        assert.equals("c b a", list(it, "b1", "s1"))
        it.IB.Move("c", "b1", "s1", 99)
        assert.equals("b a c", list(it, "b1", "s1"))
        it.IB.MoveBefore("c", "b1", "s1", "a")
        assert.equals("b c a", list(it, "b1", "s1"))
        it.IB.MoveBefore("b", "b1", "s1", nil)
        assert.equals("c a b", list(it, "b1", "s1"))
    end)

    it("never changes the saved list itself, only saves a new one", function()
        local it = Info.boot({ infoBar = Info.saved({ b1 = { s1 = { "a", "b" } } }) })
        local before = it.IB.Get("places.b1.s1")
        it.IB.Move("b", "b1", "s1", 1)
        it.IB.Places("b1", "s1")[1] = "x"
        assert.are.same({ "a", "b" }, before)
        assert.are.same({ "b", "a" }, it.IB.Get("places.b1.s1"))
    end)

    it("says which bars and sections can take an item, and asks when there is a choice", function()
        local it = Info.boot({ infoBar = Info.saved() })
        local choices = it.IB.Choices()
        assert.equals(1, #choices)
        assert.equals("b1", choices[1].id)
        assert.equals("Bar 1", choices[1].name)
        assert.equals(5, #choices[1].sections)
        assert.equals("Left Center", choices[1].sections[2].name)
        assert.are.same({ false, "section" }, { it.IB.Add("a") })
        for i = 2, 5 do
            it.IB.Set("bars.b1.sections.s" .. i, false)
        end
        assert.is_true(it.IB.Add("a"))
        assert.are.same({ "b1", "s1", 1 }, { it.IB.Where("a") })
        it.IB.Set("bars.b3.on", true)
        assert.are.same({ false, "bar" }, { it.IB.Add("c") })
        assert.equals("Top", it.IB.Choices()[2].sections[1].name)
        assert.are.same({ false, "bar" }, { it.IB.Add("c", "b9", "s1") })
    end)

    it("repairs the lists at login: an item twice, and what is no id; an unknown item stays", function()
        local it = Info.boot({
            infoBar = Info.saved({ b1 = { s1 = { "a", 5, "a", "later" }, s2 = { "a", "b" }, s3 = "x" } }),
        })
        assert.are.same({ "a", "later" }, it.IB.Get("places.b1.s1"))
        assert.are.same({ "b" }, it.IB.Get("places.b1.s2"))
        assert.are.same({}, it.IB.Get("places.b1.s3"))
        assert.equals(0, #it.seen)
    end)

    it("reads a damaged bar as one that can be drawn", function()
        local it = Info.boot({
            infoBar = Info.saved(
                nil,
                { bars = { b1 = { on = true, place = "middle", width = 7, height = -4, length = "x" } } }
            ),
        })
        local bar = it.IB.Bar("b1")
        assert.equals("bottom", bar.place)
        assert.equals("full", bar.width)
        assert.equals(800, bar.length)
        assert.is_true(bar.height >= 10)
    end)

    it("moves the old edge to a place, once", function()
        local it = Info.boot({
            infoBar = Info.saved(nil, {
                bars = { b1 = { on = true, edge = "left", height = 70 }, b2 = { edge = "bottom" }, b3 = { edge = "x" } },
            }),
        })
        local bar = it.IB.Bar("b1")
        assert.are.same({ "left", true, 70 }, { bar.place, bar.upright, bar.height })
        assert.equals("bottom", it.IB.Bar("b2").place)
        assert.equals("left", it.IB.Bar("b3").place)
        for _, id in ipairs(it.IB.BARS) do
            assert.equals(nil, it.IB.Get("bars." .. id .. ".edge"))
        end
        it.IB.Set("bars.b1.edge", "top") -- an old profile that comes in later
        assert.equals("top", it.IB.Bar("b1").place)
        it.IB.SetPlace("b1", "right")
        assert.equals("right", it.IB.Bar("b1").place)
        assert.equals(0, #it.seen)
    end)

    it("turns a bar with its place, until the player turns it", function()
        local it = Info.boot({ infoBar = Info.saved() })
        local IB = it.IB
        local function is(place, upright, height)
            local bar = IB.Bar("b1")
            assert.are.same({ place, upright, height }, { bar.place, bar.upright, bar.height })
        end
        IB.SetPlace("b1", "left")
        is("left", true, 64)
        IB.SetUpright("b1", false)
        is("left", false, 24)
        IB.SetPlace("b1", "right") -- it was turned by hand, so it stays flat
        is("right", false, 24)
        IB.SetPlace("b1", "free")
        is("free", false, 24)
        assert.equals("auto", IB.Get("bars.b1.way"))
        IB.SetUpright("b1", true)
        IB.SetPlace("b1", "bottom")
        is("bottom", true, 64)
        IB.SetPlace("b1", "nowhere")
        is("bottom", true, 64)
    end)

    it("makes a safe name of what the player types", function()
        local it = Info.boot({ infoBar = Info.saved() })
        local clean = it.IB.CleanName
        assert.equals("", clean(nil))
        assert.equals("", clean(" \n "))
        assert.equals("Red", clean("|cffff0000Red|r"))
        assert.equals("Red", clean("||cffff0000Red||r")) -- as an EditBox gives what was typed
        assert.equals("ab", clean("a|TInterface\\Icons\\x:16|tb"))
        assert.equals("[x]", clean("|Hitem:1|h[x]|h"))
        assert.equals("ab", clean("a|b"))
        assert.equals(string.rep("\195\169", 24), clean(string.rep("\195\169", 30)))
        assert.equals("Bar 1", it.IB.SetName("b1", "Bar 1"))
        assert.equals("", it.IB.Get("bars.b1.name"))
        it.IB.Set("bars.b1.name", "|cffff0000Bad") -- from an imported profile
        assert.equals("Bad", it.IB.BarName("b1"))
    end)

    it("puts everything back on Reset page, which turns the bar off", function()
        local it = Info.boot({ infoBar = Info.saved({ b1 = { s1 = { "a" } } }, { locked = true }) })
        assert.equals(1, #it.IB.Shown())
        it.ns.ResetInfoBar()
        it.session:flush()
        assert.is_false(it.IB.IsOn())
        assert.is_false(it.IB.Get("locked"))
        assert.equals(nil, it.IB.Where("a"))
        assert.equals(0, #it.IB.Shown())
        -- The defaults are not the saved table: a change after a reset must not stick to them.
        it.IB.Set("bars.b1.height", 50)
        it.ns.ResetInfoBar()
        assert.equals(24, it.IB.Get("bars.b1.height"))
    end)
end)
