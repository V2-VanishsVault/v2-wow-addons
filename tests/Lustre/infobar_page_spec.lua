-- The Info Bar's page (InfoBar/Page.lua): the list with its buttons and its dragging, "Add an item", what "Settings
-- for" shows, the example, the rows an item brings, and the helper AddOns.
local Info = dofile("tests/Lustre/infobar.lua")(Harness)
local Pages = dofile("tests/stubs/pages.lua")
local item, saved = Info.item, Info.saved

local PATH = "addons/Lustre/InfoBar/Page.lua"

-- settings = the saved Info Bar (nil: never used); items = what is registered, else a, b and c. more(IB) = what else
-- happens before the page is made.
local function boot(settings, items, more)
    local it = Info.boot({
        infoBar = settings,
        art = true,
        before = function(IB, it)
            for _, one in ipairs(items or { item("a"), item("b"), item("c") }) do
                IB.Register(one)
            end
            if more then
                more(IB)
            end
            local chunk = assert(loadfile(PATH))
            setfenv(chunk, it.env)
            chunk("Lustre", it.ns)
        end,
    })
    it.page = Pages.open(it.session, it.dui, "Lustre.infobar")
    it.session:flush()
    it.page.refresh()

    function it.pick(id) -- in the menu that is open
        it.fake.menu.pick(id)
        it.session:flush()
        it.page.refresh()
    end
    function it.menu()
        local out = {}
        for i, key in ipairs(it.fake.menu.keys) do
            out[i] = it.fake.menu.values[key]
        end
        return table.concat(out, ", ")
    end
    function it.open(label)
        it.fake.menu = nil
        it.session:script(it.page.row(label).control, "OnClick")
    end
    -- A row of DaylightUI's: what its control saves.
    function it.set(label, value)
        it.ns.Set(it.page.row(label).item.key, value)
        it.session:flush()
        it.page.refresh()
    end
    -- The reset arrow of a row of ours, or nil while it is not there.
    function it.arrow(label)
        it.page.refresh()
        local host = it.page.row(label).host
        for _, one in ipairs(it.fake.iconButtons) do
            if one.file == "ui-reset.png" and one.button:GetParent() == host and one.button:IsShown() then
                return one.button
            end
        end
    end
    function it.about(id)
        it.open("Settings for")
        it.pick(id)
    end
    -- The lines of the list, from the top: { frame, name, note }.
    function it.lines()
        local out = {}
        for _, kid in ipairs(it.page.row("Bars and items").host.testKids) do
            if kid:IsShown() and kid:GetScript("OnDragStart") then
                out[#out + 1] = { frame = kid, name = kid.testTexts[1]:GetText(), note = kid.testTexts[2]:GetText() }
            end
        end
        return out
    end
    function it.line(name)
        for _, line in ipairs(it.lines()) do
            if line.name == name then
                return line
            end
        end
    end
    function it.names()
        local out = {}
        for i, line in ipairs(it.lines()) do
            out[i] = line.name
        end
        return table.concat(out, ", ")
    end
    -- The line's buttons: DaylightUI's own.
    function it.press(name, which)
        local tip, button = ({ remove = "Take it off the bar", down = "Move it down", up = "Move it up" })[which], nil
        for _, one in ipairs(it.fake.iconButtons) do
            if one.tip == tip and one.button:GetParent() == it.line(name).frame then
                button = one.button
            end
        end
        assert(not button.off, which .. " is off")
        it.session:script(button, "OnClick")
        it.session:flush()
        it.page.refresh()
    end
    return it
end

local function shows(it, label)
    return it.page.row(label) ~= nil
end

local function native(it, key)
    for _, row in ipairs(it.page.rows) do
        if row.item.key == key then
            return row.item
        end
    end
end

describe("the Info Bar's page", function()
    it("reports nothing, and no card is left out", function()
        local it = boot(saved({ b1 = { s1 = { "a" } } }))
        assert.are.same({}, it.seen)
        local cards = {}
        for _, entry in ipairs(it.fake.groups) do
            if entry.page == "Lustre.infobar" then
                cards[#cards + 1] = entry.group.label
            end
        end
        assert.are.same({ "Info Bar", "Bars and items", "Settings", "AddOns that add more" }, cards)
    end)

    it("lays out the first items once it is looked at, while the bar is still off", function()
        local it = boot(nil, { item("currency"), item("clock") })
        assert.is_false(it.IB.IsOn())
        assert.equals("Bar 1, The currency, Empty, The clock, Empty, Empty", it.names())
        assert.equals("The Info Bar is switched off.", it.page.why())
        assert.equals(0, #it.IB.Shown())
        it.page.fix()
        it.session:flush()
        assert.is_true(it.IB.IsOn())
        assert.equals(1, #it.IB.Shown())
    end)

    it("shows an example only while the bar itself cannot be seen", function()
        local it = boot(saved({ b1 = { s1 = { "a" } } }))
        assert.equals(0, it.page.tall)
        it.IB.Set("bars.b1.fade.mode", "ooc") -- it shows while its page is open
        it.page.refresh()
        assert.equals(0, it.page.tall)
        assert.equals("Lustre.infobar", it.fake.fades["plugin.Lustre.infobar1"].page)
        assert.equals("infoBar.on", it.fake.movers["plugin.Lustre.infobar1"].opts.setting)
        it.about("bar:b2")
        assert.equals("Bar 2", it.page.title())
        assert.truthy(it.page.now():find("Nothing stands on this bar", 1, true))
        it.page.fix()
        assert.equals(true, it.IB.Get("bars.b2.on"))
        assert.equals(0, it.page.tall)
    end)

    it("starts no event and no timer for the example", function()
        local started = 0
        local it = boot(saved({ b1 = { s1 = { "a" } } }, { on = false }), {
            item("a", "1", {
                every = 1,
                start = function()
                    started = started + 1
                end,
            }),
        })
        it.page.refresh()
        assert.is_true(it.page.tall > 0)
        assert.equals(0, started)
        assert.is_false(it.IB.IsLive("a"))
    end)
end)

describe("the list of bars and items", function()
    local PLACES = { b1 = { s1 = { "a", "b" }, s3 = { "c" } } }

    it("shows each section that is on, and an item of one that is off", function()
        local it = boot(saved(PLACES, { bars = { b1 = { sections = { s2 = false, s3 = false } } } }))
        assert.equals("Bar 1, The a, The b, The c, Empty, Empty", it.names())
        assert.equals("Hidden", it.line("The c").note)
        assert.equals("", it.line("The a").note)
    end)

    it("keeps the items of a bar that is off in sight", function()
        local it = boot(saved(PLACES, { bars = { b1 = { on = false } } }))
        assert.equals("Bar 1, The a, The b, The c", it.names())
        assert.equals("Off", it.line("Bar 1").note)
    end)

    it("moves an item up and down, on into the next section that is on", function()
        local it = boot(saved(PLACES, { bars = { b1 = { sections = { s2 = false } } } }))
        it.press("The a", "down")
        assert.are.same({ "b", "a" }, it.IB.Places("b1", "s1"))
        it.press("The a", "down")
        assert.are.same({ "a", "c" }, it.IB.Places("b1", "s3"))
        it.press("The a", "up")
        assert.are.same({ "b", "a" }, it.IB.Places("b1", "s1"))
        it.press("The a", "up")
        assert.are.same({ "a", "b" }, it.IB.Places("b1", "s1"))
        assert.has_error(function()
            it.press("The a", "up")
        end)
        it.press("The c", "down")
        it.press("The c", "down")
        assert.are.same({ "b1", "s5", 1 }, { it.IB.Where("c") })
        assert.has_error(function()
            it.press("The c", "down")
        end)
    end)

    it("jumps over a section that is off, also when an item stands there", function()
        local it =
            boot(saved({ b1 = { s1 = { "a" }, s2 = { "b" } } }, { bars = { b1 = { sections = { s2 = false } } } }))
        it.press("The a", "down")
        assert.are.same({ "b1", "s3", 1 }, { it.IB.Where("a") })
        it.press("The a", "up")
        assert.are.same({ "b1", "s1", 1 }, { it.IB.Where("a") })
    end)

    it("takes an item off, and offers it again", function()
        local it = boot(saved(PLACES))
        it.press("The b", "remove")
        assert.equals(nil, it.IB.Where("b"))
        assert.equals(nil, it.line("The b"))
        it.open("Add an item")
        assert.equals("The b", it.menu())
    end)

    it("opens the settings of what is clicked", function()
        local it = boot(saved(PLACES))
        it.session:script(it.line("The b").frame, "OnClick")
        it.page.refresh()
        assert.is_true(shows(it, "In front"))
        assert.is_false(shows(it, "Place"))
        it.session:script(it.line("Bar 1").frame, "OnClick")
        it.page.refresh()
        assert.is_true(shows(it, "Place"))
    end)
end)

describe("dragging in the list", function()
    local function begin(settings, name)
        local it = boot(settings)
        local host = it.page.row("Bars and items").host
        host.GetLeft, host.GetRight, host.GetTop =
            function()
                return 100
            end, function()
                return 900
            end, function()
                return 700
            end
        it.down.LeftButton = true
        it.start = it.line(name).frame
        -- The pointer over a line, at a share of its height from the top.
        function it.over(target, share, left)
            local _, _, _, _, y = it.line(target).frame:GetPoint(1)
            local k = it.env.UIParent:GetEffectiveScale()
            it.world.cursor = { (left or 400) * k, (700 + y - 24 * share) * k }
            for _, frame in ipairs(it.world.frames) do
                if frame:GetScript("OnUpdate") and not frame:GetScript("OnKeyDown") and frame:IsVisible() then
                    it.session:script(frame, "OnUpdate", 0.01)
                    it.ghost = frame
                end
            end
        end
        it.session:script(it.start, "OnDragStart", "LeftButton")
        return it
    end
    local PLACES = { b1 = { s1 = { "a", "b" }, s3 = { "c" } } }

    it("puts an item before or behind the one it is let go on, and in an empty section", function()
        local it = begin(saved(PLACES), "The a")
        it.over("The c", 0.2)
        assert.equals(it.env.UIParent, it.ghost:GetParent()) -- not in the window, which would cut it off
        assert.are.same({ "a", "b" }, it.IB.Places("b1", "s1"))
        it.session:script(it.start, "OnDragStop")
        assert.are.same({ "a", "c" }, it.IB.Places("b1", "s3"))
        assert.is_false(it.ghost:IsShown())
        it.page.refresh()

        it.session:script(it.line("The a").frame, "OnDragStart", "LeftButton")
        it.over("The c", 0.8)
        it.session:script(it.start, "OnDragStop")
        assert.are.same({ "c", "a" }, it.IB.Places("b1", "s3"))
        it.page.refresh()

        it.session:script(it.line("The a").frame, "OnDragStart", "LeftButton")
        it.over("Empty", 0.5) -- the first one: Left Center
        it.session:script(it.start, "OnDragStop")
        assert.are.same({ "a" }, it.IB.Places("b1", "s2"))
        assert.are.same({}, it.seen)
    end)

    it("works while the places are locked: that is for the bars", function()
        local it = begin(saved(PLACES, { locked = true }), "The a")
        it.over("The b", 0.9)
        it.session:script(it.start, "OnDragStop")
        assert.are.same({ "b", "a" }, it.IB.Places("b1", "s1"))
    end)

    it("moves nothing beside the list, and never into a section that is off", function()
        local it = begin(saved(PLACES), "The a")
        it.over("The c", 0.5, 1200)
        it.session:script(it.start, "OnDragStop")
        assert.are.same({ "a", "b" }, it.IB.Places("b1", "s1"))

        it = begin(saved(PLACES, { bars = { b1 = { sections = { s3 = false } } } }), "The a")
        it.over("The c", 0.5)
        it.session:script(it.start, "OnDragStop")
        assert.are.same({ "c" }, it.IB.Places("b1", "s3"))
    end)

    it("ends when the button is let go unheard, and is cancelled when the window closes", function()
        local it = begin(saved(PLACES), "The a")
        it.over("The b", 0.9)
        it.down.LeftButton = nil
        it.over("The b", 0.9)
        assert.are.same({ "b", "a" }, it.IB.Places("b1", "s1"))
        assert.is_false(it.ghost:IsShown())

        it = begin(saved(PLACES), "The a")
        it.over("The b", 0.9)
        it.page.close()
        assert.is_false(it.ghost:IsShown())
        assert.are.same({ "a", "b" }, it.IB.Places("b1", "s1"))
    end)
end)

describe("adding an item", function()
    it("asks for the bar and the section only when there is a choice", function()
        local one = { s1 = false, s2 = false, s4 = false, s5 = false }
        local it = boot(saved({ b1 = { s3 = { "a" } } }, { bars = { b1 = { sections = one } } }))
        it.open("Add an item")
        assert.equals("The b, The c", it.menu())
        it.pick("b")
        assert.are.same({ "a", "b" }, it.IB.Places("b1", "s3"))
        assert.is_true(shows(it, "In front")) -- its settings are open

        it = boot(saved({}))
        it.open("Add an item")
        it.pick("a")
        assert.equals("The a: Left, The a: Left Center, The a: Center, The a: Right Center, The a: Right", it.menu())
        it.pick("s4")
        assert.are.same({ "b1", "s4", 1 }, { it.IB.Where("a") })

        it.IB.Set("bars.b3.on", true)
        it.open("Add an item")
        it.pick("b")
        assert.equals("The b: Bar 1, The b: Bar 3", it.menu())
        it.pick("b3")
        assert.equals("The b: Top, The b: Upper Center, The b: Center, The b: Lower Center, The b: Bottom", it.menu())
        it.pick("s1")
        assert.are.same({ "b3", "s1", 1 }, { it.IB.Where("b") })
    end)

    it("leaves out what cannot be used, and has nothing to click when all is placed or no bar is on", function()
        local gone = item("b", "1", {
            available = function()
                return false
            end,
        })
        local it = boot(saved({ b1 = { s1 = { "a" } } }), { item("a"), gone })
        assert.is_false(it.page.row("Add an item").control:IsEnabled())
        it = boot(saved({}, { bars = { b1 = { on = false } } }))
        assert.is_false(it.page.row("Add an item").control:IsEnabled())
    end)
end)

describe("the settings of a bar", function()
    it("change the bar in focus only", function()
        local it = boot(saved({ b1 = { s1 = { "a" } } }))
        it.about("bar:b2")
        it.page.click("Show this bar")
        it.page.click("Look", "Wood")
        assert.equals("wood", it.IB.Bar("b2").look)
        assert.equals("daylight", it.IB.Bar("b1").look)
        assert.equals("Wood", it.page.checked("Look"))
        assert.equals(14, #it.page.tiles("Look"))
        it.page.click("Show this bar")
        assert.is_false(it.IB.Bar("b2").on)
        assert.is_true(shows(it, "Place")) -- still about this bar
    end)

    it("gives a bar that is turned a thickness that fits", function()
        local it = boot(saved({}))
        it.open("Place")
        it.pick("left")
        assert.equals(64, it.IB.Bar("b1").height)
        assert.is_true(shows(it, "Width"))
        assert.is_false(shows(it, "Height"))
        it.IB.Set("bars.b1.height", 90)
        it.open("Place")
        it.pick("right")
        assert.equals(90, it.IB.Bar("b1").height)
        it.open("Place")
        it.pick("top")
        assert.equals(24, it.IB.Bar("b1").height)
        assert.is_true(shows(it, "Height"))
    end)

    it("shows only the rows that do something", function()
        local it = boot(saved({}))
        assert.is_false(shows(it, "Fixed length"))
        it.open("Length")
        it.pick("fixed")
        assert.is_true(shows(it, "Fixed length"))
        assert.is_false(shows(it, "Faded opacity"))
        it.set("Visible", "ooc")
        assert.equals("ooc", it.IB.Get("bars.b1.fade.mode"))
        for _, label in ipairs({ "Faded opacity", "Show on mouseover", "Delay" }) do
            assert.is_true(shows(it, label), label)
        end
        assert.equals("s", it.page.row("Delay").item.unit)
    end)

    it("turns a section off and on", function()
        local it = boot(saved({}))
        it.page.click("Sections") -- the first switch
        assert.is_false(it.IB.Bar("b1").sections.s1)
        it.page.click("Sections")
        assert.is_true(it.IB.Bar("b1").sections.s1)
    end)
end)

describe("the name of a bar", function()
    local function box(it)
        return it.fake.inputs[1]
    end

    it("is saved when the box loses the focus, and stands everywhere", function()
        local it = boot(saved({ b1 = { s1 = { "a" } } }))
        assert.equals("Bar 1", box(it):GetText())
        box(it):SetFocus()
        it.session:type(box(it), "  |cffff0000Gold|r and\nbags ")
        it.page.refresh() -- must not take the words away
        assert.truthy(box(it):GetText():find("Gold", 1, true))
        box(it):ClearFocus()
        it.session:flush()
        it.page.refresh()
        assert.equals("Gold and bags", it.IB.Get("bars.b1.name"))
        assert.equals("Gold and bags", box(it):GetText())
        assert.is_true(it.line("Gold and bags") ~= nil)
        it.open("Settings for")
        assert.truthy(it.menu():find("Gold and bags, Bar 2, off", 1, true))
        assert.equals("Info Bar: Gold and bags", it.fake.movers["plugin.Lustre.infobar1"].label)
        assert.are.same({}, it.seen)
    end)

    it("stays with Escape, goes to the bar it was typed for, and is Bar 1 again when it is empty", function()
        local it = boot(saved({}, { bars = { b1 = { on = true, name = "One" } } }))
        box(it):SetFocus()
        it.session:type(box(it), "Two")
        it.session:script(box(it), "OnEscapePressed")
        it.session:flush()
        assert.equals("One", it.IB.BarName("b1"))
        box(it):SetFocus()
        it.session:type(box(it), "Three")
        it.about("bar:b2")
        it.session:flush()
        assert.equals("Three", it.IB.BarName("b1"))
        assert.equals("Bar 2", it.IB.BarName("b2"))
        it.about("bar:b1")
        box(it):SetFocus()
        it.session:type(box(it), " ")
        box(it):ClearFocus()
        it.session:flush()
        assert.equals("Bar 1", it.IB.BarName("b1"))
        assert.are.same({}, it.seen)
    end)
end)

describe("the place and direction of a bar", function()
    it("are two menus of their own", function()
        local it = boot(saved({}))
        it.open("Place")
        assert.equals("Top, Bottom, Left, Right, Free", it.menu())
        it.pick("left")
        assert.is_true(it.IB.Bar("b1").upright)
        it.open("Direction")
        assert.equals("Horizontal, Vertical", it.menu())
        it.pick("flat")
        assert.is_false(it.IB.Bar("b1").upright)
        assert.equals("left", it.IB.Bar("b1").place)
        assert.equals(24, it.IB.Bar("b1").height)
        it.open("Length")
        assert.equals("The whole screen, As long as its items, Fixed", it.menu())
        it.pick("fixed")
        assert.equals("fixed", it.IB.Bar("b1").width)
        it.open("Place")
        it.pick("free")
        assert.equals("free", it.IB.Bar("b1").place)
        assert.are.same({}, it.seen)
    end)
end)

describe("the settings of an item", function()
    it("are icon or label, the icon's style and color, and what the item brings", function()
        local asked
        local it = boot(saved({ b1 = { s1 = { "a", "b" } } }), {
            item("a", "1", {
                defaults = { worst = true, size = 3 },
                options = function(get)
                    return {
                        { type = "toggle", key = "worst", label = "Worst piece" },
                        {
                            type = "slider",
                            key = "size",
                            label = "How many",
                            min = 1,
                            max = 5,
                            hidden = function(own)
                                asked = own("worst")
                                return asked ~= get("worst") or not asked
                            end,
                        },
                    }
                end,
            }),
            item("b"),
        })
        assert.are.same({}, it.seen)
        assert.is_false(shows(it, "Worst piece"))
        it.about("item:a")
        assert.is_true(shows(it, "Worst piece"))
        local row = native(it, "infoBar.items.a.worst")
        assert.equals(true, row.default)
        assert.is_true(shows(it, "How many"))
        it.fake.playerSets("Lustre", "infoBar.items.a.worst", false)
        assert.is_false(shows(it, "How many"))
        it.open("In front")
        it.pick("label")
        assert.equals("label", it.IB.ItemGet("a", "show"))
        assert.equals("icon", it.IB.ItemGet("b", "show"))
        assert.is_false(shows(it, "Icon color")) -- the game's own pictures at the start
        it.open("Icon colors")
        it.pick("solid")
        assert.is_true(shows(it, "Icon color"))
        it.about("item:b")
        assert.is_false(shows(it, "Worst piece"))
        assert.is_false(shows(it, "Icon color")) -- each item has its own
    end)

    it("are not asked of an item that cannot be used: the calls they need may be missing", function()
        local it = boot(saved({}), {
            item("a", "1", {
                available = function()
                    return false
                end,
                options = function()
                    error("asked")
                end,
            }),
        })
        assert.are.same({}, it.seen)
    end)

    it("stay on the page when one item's options fail", function()
        local it = boot(saved({ b1 = { s1 = { "a", "b" } } }), {
            item("a", "1", {
                options = function()
                    error("broken options")
                end,
            }),
            item("b"),
        })
        assert.equals(1, #it.seen)
        it.about("item:a")
        assert.is_true(shows(it, "In front"))
    end)
end)

describe("the rest of the page", function()
    it("says which helper AddOns there are and which one is used", function()
        local it = boot(saved({}))
        it.IB.AddHelper("prices", {
            name = "First",
            ready = function()
                return false
            end,
        })
        for _, name in ipairs({ "Second", "Third" }) do
            it.IB.AddHelper("prices", {
                name = name,
                ready = function()
                    return true
                end,
            })
        end
        it.page.refresh()
        local words = {}
        for _, text in ipairs(it.page.row("AddOns that add more").host.testTexts) do
            if text:IsShown() then
                words[#words + 1] = text:GetText()
            end
        end
        assert.truthy(
            table
                .concat(words, "|")
                :find("First|Not on|Second|Used, the first in this list that is on|Third|On, not used", 1, true)
        )
    end)

    it("lets the player pick who gives the prices, and says why one is used", function()
        local on, follow = { mine = true }, nil
        local it = boot(saved({}), nil, function(IB)
            for id, name in pairs({ mine = "Mine", theirs = "Theirs" }) do
                IB.AddHelper("prices", {
                    id = id,
                    name = name,
                    note = id == "mine" and "Its own scans" or nil,
                    ready = function()
                        return on[id] == true
                    end,
                })
            end
            IB.FollowHelper("prices", "The other page", function()
                return follow
            end)
        end)
        local function words()
            it.page.refresh()
            local out = {}
            for _, text in ipairs(it.page.row("AddOns that add more").host.testTexts) do
                out[#out + 1] = text:IsShown() and text:GetText() or nil
            end
            return table.concat(out, "|")
        end
        assert.is_false(shows(it, "Prices from")) -- one alone is no choice
        assert.truthy(words():find("Mine|Used. Its own scans", 1, true))
        on.theirs = true
        assert.is_true(shows(it, "Prices from"))
        follow = "theirs"
        assert.truthy(words():find("Theirs|Used, The other page says so", 1, true))
        assert.truthy(words():find("Mine|On, not used. Its own scans", 1, true))
        it.open("Prices from")
        it.pick("mine")
        assert.equals("mine", it.IB.Get("helpers.prices"))
        assert.truthy(words():find("Mine|Used, your choice. Its own scans", 1, true))
        on.mine = nil -- gone, but the choice stays
        assert.truthy(words():find("Mine|Your choice, but not on", 1, true))
        assert.truthy(words():find("Theirs|Used, The other page says so", 1, true))
        it.open("Prices from")
        assert.truthy(it.menu():find("Mine, not on", 1, true))
        it.pick("auto")
        assert.is_false(shows(it, "Prices from"))
        assert.are.same({}, it.seen)
    end)

    it("goes back to the start with Reset page", function()
        local it =
            boot(saved({ b2 = { s1 = { "a" } } }, { bars = { b2 = { on = true, look = "wood" } }, locked = true }))
        it.ns.ResetInfoBar()
        it.session:flush()
        it.page.refresh()
        it.session:flush()
        assert.is_false(it.IB.IsOn())
        assert.equals(false, it.IB.Get("locked"))
        assert.equals("daylight", it.IB.Bar("b2").look)
        assert.equals(nil, it.IB.Where("a"))
        assert.are.same({}, it.seen)
    end)
end)

describe("the text of a bar", function()
    it("has a menu of DaylightUI's for each bar, and the bar in use wears the pick", function()
        local it = boot(saved({ b1 = { s1 = { "a" } } }))
        assert.equals("dropdown", it.page.row("Text").item.type)
        it.set("Text", "outline")
        assert.equals("outline", it.IB.Bar("b1").textEffect)
        assert.are.same({}, it.seen)
    end)
end)

describe("the page's rows and Reset page", function()
    -- As DaylightUI does it: the page's own reset, then every row with a key goes to its default, hidden ones too.
    local function resetPage(it)
        it.ns.ResetInfoBar()
        for _, row in ipairs(it.page.rows) do
            local one = row.item
            if one.key then
                local default = one.default
                if type(default) == "function" then
                    default = default()
                end
                local value = it.ns.Get(one.key)
                if value ~= nil and type(default) ~= "table" and value ~= default then
                    it.ns.Set(one.key, default)
                end
            end
        end
        it.session:flush()
    end

    it("leave every bar as it was at the start", function()
        local it = boot(saved({}, {
            bars = {
                b1 = { on = true, place = "left", height = 90 },
                b3 = { place = "top", height = 30, length = 700 },
            },
        }))
        resetPage(it)
        for _, bar in ipairs(it.IB.BARS) do
            local first = it.ns.Default("infoBar.bars." .. bar)
            for _, key in ipairs({ "place", "height", "length", "width", "look" }) do
                assert.equals(first[key], it.IB.Bar(bar)[key], bar .. " " .. key)
            end
        end
        assert.are.same({}, it.seen)
    end)

    it("save the thickness of a bar once, so that DaylightUI's Undo keeps the step", function()
        for _, place in ipairs({ "top", "left" }) do
            local it = boot(saved({}, { bars = { b1 = { on = true, place = place, height = 90 } } }))
            local writes = 0
            it.ns.OnSetting("infoBar.bars.b1.height", function()
                writes = writes + 1
            end)
            for _, row in ipairs(it.page.rows) do
                if row.item.key == "infoBar.bars.b1.height" and it.ns.Get(row.item.key) ~= row.item.default() then
                    it.ns.Set(row.item.key, row.item.default())
                end
            end
            it.session:flush()
            assert.equals(1, writes)
        end
    end)

    it("have a default that fits the way the bar stands now", function()
        local it = boot(saved({}, { bars = { b1 = { on = true, place = "left", height = 90 } } }))
        assert.equals(64, it.page.row("Width").item.default())
        it.IB.Set("bars.b1.place", "top")
        assert.equals(24, it.page.row("Height").item.default())
    end)
end)

describe("a menu of a bar", function()
    it("changes nothing when the choice in use is picked again", function()
        local it = boot(saved({ b1 = { s1 = { "a" } } }))
        local mover = it.fake.movers["plugin.Lustre.infobar1"]
        it.fake.moveFrame("plugin.Lustre.infobar1", "CENTER", it.env.UIParent, "CENTER", 100, 12 - 540) -- along it
        it.session:flush()
        it.open("Place")
        it.pick("bottom")
        assert.is_true(mover.at ~= nil)
        assert.equals(0, mover.resets)
        it.open("Place")
        it.pick("top")
        assert.equals(nil, mover.at)
    end)
end)

describe("a bar with too little room", function()
    local function long(id)
        return item(id, "123456789012", { label = "a long name" })
    end
    local function crowded(length, items)
        return boot(
            saved({ b1 = { s1 = { "a", "b", "c" } } }, {
                bars = { b1 = { on = true, width = "fixed", length = length } },
                items = items,
            }),
            { long("a"), long("b"), long("c") }
        )
    end

    it("says at the item that it has no place, and draws the page again when that changes", function()
        local it = crowded(300)
        assert.equals("", it.line("The a").note)
        assert.equals("No room on the bar", it.line("The b").note)
        assert.equals("", it.line("Bar 1").note) -- no name was wanted
        local before = it.fake.refreshes
        it.IB.Set("bars.b1.length", 800)
        it.session:flush()
        assert.is_true(it.fake.refreshes > before)
        it.page.refresh()
        assert.equals("", it.line("The b").note)
        before = it.fake.refreshes
        it.IB.Apply()
        it.session:flush()
        assert.equals(before, it.fake.refreshes)
    end)

    it("says at the bar that icons stand for the names", function()
        local names = { a = { show = "label" }, b = { show = "label" }, c = { show = "label" } }
        local it = crowded(330, names)
        assert.equals("", it.line("The b").note)
        assert.equals("Too short for names, so icons show", it.line("Bar 1").note)
        it.IB.Set("bars.b1.length", 800)
        it.session:flush()
        it.page.refresh()
        assert.equals("", it.line("Bar 1").note)
        assert.are.same({}, it.seen)
    end)
end)

describe("a helper AddOn that is not ready", function()
    it("says what is missing, or its name", function()
        local it = boot(saved({}))
        it.IB.Helpers = function()
            return {
                {
                    kind = "prices",
                    adds = "Prices",
                    helpers = {
                        { name = "First", missing = "First, with its prices turned on", on = false },
                        { name = "Second", missing = "Second, turned on", on = true, used = true },
                        { name = "Third", on = false },
                    },
                },
            }
        end
        it.page.refresh()
        local words = {}
        for _, text in ipairs(it.page.row("AddOns that add more").host.testTexts) do
            words[#words + 1] = text:IsShown() and text:GetText() or nil
        end
        assert.truthy(
            table.concat(words, "|"):find("First, with its prices turned on|Not on|Second|Used|Third|Not on", 1, true)
        )
    end)
end)

describe("the Info Bar turned on or off in a fight", function()
    it("has one line that says what waits for its end", function()
        local it = boot(saved({ b1 = { s1 = { "a" } } }, { on = false }))
        local function lines()
            it.page.refresh()
            local out = {}
            for _, label in ipairs(it.page.shown()) do
                label = type(label) == "function" and label() or label
                out[#out + 1] = string.match(label, "^Your bars (%a+) after the fight")
            end
            return table.concat(out, ", ")
        end
        assert.equals("", lines())
        it.session:setCombat(true)
        it.IB.Set("on", true)
        it.session:flush()
        assert.equals("show", lines())
        it.session:setCombat(false)
        it.session:flush()
        assert.equals("", lines())
        it.session:setCombat(true)
        it.IB.Set("on", false)
        it.session:flush()
        assert.equals("go", lines())
        it.session:setCombat(false)
        it.session:flush()
        assert.equals("", lines())
        assert.are.same({}, it.seen)
    end)
end)

describe("a click on the Info Bar's page", function()
    local function undo(it)
        local Undo = it.env.DaylightUI.Options.Undo
        assert.truthy(Undo.Back())
        it.session:flush()
        it.page.refresh()
    end

    it("is taken back by DaylightUI's Undo, in the list as in the rows", function()
        local it = boot(saved({ b1 = { s1 = { "a", "b" }, s3 = { "c" } } }))
        it.fake.openPage("Lustre.infobar")
        it.press("The b", "remove")
        undo(it)
        assert.are.same({ "a", "b" }, it.IB.Places("b1", "s1"))
        it.press("The a", "down")
        undo(it)
        assert.are.same({ "a", "b" }, it.IB.Places("b1", "s1"))
        it.page.click("Look", "Wood")
        undo(it)
        assert.equals("daylight", it.IB.Bar("b1").look)
        it.page.click("Sections")
        undo(it)
        assert.is_true(it.IB.Bar("b1").sections.s1)
        it.about("item:a")
        it.open("In front")
        it.pick("label")
        undo(it)
        assert.equals("icon", it.IB.ItemGet("a", "show"))
        assert.are.same({}, it.seen)
    end)

    it("is taken back as one step after Reset page, with the page open", function()
        for _, on in ipairs({ true, false }) do
            local it = boot(saved({ b1 = { s1 = { "a" } }, b2 = { s1 = { "b" } } }, {
                on = on,
                bars = { b2 = { on = true, look = "wood" } },
            }))
            local shown = it.fake.openPage("Lustre.infobar")
            it.env.DaylightUI.Options.Undo.Run(shown, nil, "reset", shown.resetAll)
            it.session:flush()
            it.page.refresh()
            it.session:flush()
            assert.equals("daylight", it.IB.Bar("b2").look)
            assert.equals("b1", it.IB.Where("clock")) -- the first layout
            undo(it)
            assert.equals("wood", it.IB.Bar("b2").look)
            assert.equals(on, it.IB.IsOn())
            assert.are.same({ "a" }, it.IB.Places("b1", "s1"))
            assert.are.same({ "b" }, it.IB.Places("b2", "s1"))
            for _, bar in ipairs(it.IB.BARS) do
                assert.falsy(it.IB.Get("bars." .. bar .. ".newSpot")) -- and no note of the reset stays
            end
            assert.are.same({}, it.seen)
        end
    end)

    it("is counted in the first row, and its arrow puts the setting back", function()
        local it = boot(saved({ b1 = { s1 = { "a" } } }))
        local function count()
            it.page.refresh()
            local first
            for _, row in ipairs(it.page.rows) do
                if type(row.item.label) == "function" and not first and row.item.hidden then
                    local words = row.item.label()
                    first = words:find("on this page", 1, true) and not row.item.hidden() and words or first
                end
            end
            return first
        end
        local function back(label)
            local arrow = assert(it.arrow(label), "no arrow at " .. label)
            it.session:script(arrow, "OnClick")
            it.session:flush()
            assert.equals(nil, it.arrow(label), label)
        end
        local at_first = count() -- the Info Bar itself is on
        for _, label in ipairs({ "Place", "Length", "Direction", "Look", "Sections", "Show this bar", "Name" }) do
            assert.equals(nil, it.arrow(label), label)
        end
        it.page.click("Look", "Wood")
        assert.are_not.equal(at_first, count())
        back("Look")
        assert.equals("daylight", it.IB.Bar("b1").look)
        assert.equals(at_first, count())

        it.open("Place")
        it.pick("left")
        back("Place")
        assert.equals("bottom", it.IB.Bar("b1").place)
        assert.equals(24, it.IB.Bar("b1").height) -- it turned back, as with the menu
        it.open("Direction")
        it.pick("upright")
        back("Direction")
        assert.equals("auto", it.IB.Get("bars.b1.way"))
        it.open("Length")
        it.pick("fixed")
        back("Length")
        assert.equals("full", it.IB.Bar("b1").width)
        it.page.click("Sections")
        back("Sections")
        assert.is_true(it.IB.Bar("b1").sections.s1)
        it.IB.SetName("b1", "Gold")
        back("Name")
        assert.equals("Bar 1", it.IB.BarName("b1"))
        it.about("bar:b2")
        it.page.click("Show this bar")
        back("Show this bar")
        assert.is_false(it.IB.Bar("b2").on)
        assert.equals("Bar 2", it.page.title()) -- still about this one
        it.about("item:a")
        it.open("Icon colors")
        it.pick("solid")
        back("Icon colors")
        assert.equals("color", it.IB.ItemGet("a", "iconStyle"))
        assert.are.same({}, it.seen)
    end)

    it("keeps the old name when the arrow is clicked with words still in the name box", function()
        local it = boot(saved({ b1 = { s1 = { "a" } } }))
        it.IB.SetName("b1", "Gold")
        it.page.refresh()
        local arrow = assert(it.arrow("Name"), "no arrow")
        local box
        for _, one in ipairs(it.fake.inputs) do
            box = one:GetText() == "Gold" and one or box
        end
        assert(box, "no name box")
        box:SetFocus()
        it.session:type(box, "Half")
        it.session:script(arrow, "OnClick")
        box:ClearFocus()
        it.session:flush()
        assert.equals("Bar 1", it.IB.BarName("b1"))
    end)

    it("moves nothing where there is nothing to move to: the button is dimmed", function()
        local it = boot(saved({ b1 = { s1 = { "a" } } }, { bars = { b1 = { sections = { s2 = false } } } }))
        for _, one in ipairs(it.fake.iconButtons) do
            if one.button:GetParent() == it.line("The a").frame then
                assert.equals(one.tip == "Move it up", one.button.off == true)
            end
        end
    end)
end)
