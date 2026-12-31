-- The Info Bar's bars and items on the screen (InfoBar/Bars.lua, View.lua, Items.lua).
local Info = dofile("tests/Lustre/infobar.lua")(Harness)
local item, saved = Info.item, Info.saved

local function count(map)
    local n = 0
    for _ in pairs(map or {}) do
        n = n + 1
    end
    return n
end

-- What a frame's visible font strings say, joined.
local function words(it, frame)
    local out = {}
    for _, object in ipairs(it.made) do
        if object:GetParent() == frame and object:IsVisible() and object:GetText() then
            out[#out + 1] = tostring(object:GetText())
        end
    end
    return table.concat(out, " ")
end

local function boot(opts)
    return Info.boot({
        infoBar = opts.infoBar,
        scale = opts.scale,
        panel = opts.panel,
        art = opts.art,
        before = function(IB, it)
            it.made = {}
            local text = it.dui.API.Text
            it.dui.API.Text = function(...)
                local made = text(...)
                it.made[#it.made + 1] = made
                return made
            end
            for _, one in ipairs(opts.items or {}) do
                IB.Register(one)
            end
        end,
    })
end

describe("the Info Bar while it is off", function()
    it("makes no frame, event, timer, hold or room", function()
        local it = boot({ items = { item("a", "1", { events = { "PLAYER_MONEY" }, every = 1 }) } })
        assert.equals(0, #it.IB.Shown())
        assert.equals(0, count(it.fake.movers))
        assert.equals(0, #it.fake.held)
        assert.equals(0, count(it.world.events.PLAYER_MONEY))
        assert.equals(0, #(it.world.tickers or {}))
        assert.equals(20, it.fake.bottomRoom)
        assert.is_true(it.fake.modules.InfoPanel.db.databar.enabled)
    end)

    it("gives everything back when it is turned off", function()
        local stopped = 0
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "a" } } }),
            items = {
                item("a", "1", {
                    events = { "PLAYER_MONEY" },
                    every = 1,
                    stop = function()
                        stopped = stopped + 1
                    end,
                }),
            },
        })
        assert.is_true(Info.frame(it, "a") ~= nil)
        assert.equals(1, count(it.world.events.PLAYER_MONEY))
        assert.is_false(it.fake.modules.InfoPanel.db.databar.enabled)
        assert.equals(24, it.fake.bottomRoom)
        it.IB.Set("on", false)
        it.session:flush()
        assert.equals(nil, Info.frame(it, "a"))
        assert.equals(1, stopped)
        assert.equals(0, count(it.world.events.PLAYER_MONEY))
        assert.equals(0, count(it.world.events.UI_SCALE_CHANGED))
        assert.is_true(it.world.tickers[1].cancelled)
        assert.is_true(it.fake.modules.InfoPanel.db.databar.enabled)
        assert.is_false(it.IB.Get("dataBarKept"))
        assert.equals(20, it.fake.bottomRoom)
        it.fake.refreshPanel()
        assert.equals(20, it.fake.bottomRoom)
        assert.is_true(it.fake.movers["plugin.Lustre.infobar1"].suspended)
        assert.equals(0, #it.seen)
    end)
end)

-- The player drags a bar in unlock mode and locks again.
local function drag(it, bar, x, y)
    it.fake.unlocked = true
    it.fake.moveFrame("plugin.Lustre.infobar" .. bar, "CENTER", it.env.UIParent, "CENTER", x, y)
    it.session:flush()
    it.fake.unlocked = false
    it.fake.fire("UnlockChanged", false)
    it.session:flush()
end

describe("a bar", function()
    it("is as wide as the screen at any scale of DaylightUI's", function()
        for _, scale in ipairs({ 0.64, 1, 1.3 }) do
            local it = boot({ infoBar = saved({ b1 = { s1 = { "a" } } }), scale = scale, items = { item("a") } })
            local _, _, width = Info.rect(it.IB.Shown()[1].frame, it.env.UIParent)
            assert.near(1920, width, 0.01)
        end
    end)

    it("stays full when the player scales it in unlock mode", function()
        local it = boot({ infoBar = saved({ b1 = { s1 = { "a" } } }), items = { item("a") } })
        it.dui.API.For("Lustre").SetMoverScale("infobar1", 0.7)
        it.session:flush()
        local _, _, width = Info.rect(it.IB.Shown()[1].frame, it.env.UIParent)
        assert.near(1920, width, 0.01)
    end)

    it("stands on the bar before it when both have the same edge", function()
        local it = boot({
            infoBar = saved(nil, { bars = { b2 = { on = true, place = "bottom" } } }),
            items = {},
        })
        assert.equals(2, #it.IB.Shown())
        local _, first = Info.rect(it.IB.Shown()[1].frame, it.env.UIParent)
        local _, second = Info.rect(it.IB.Shown()[2].frame, it.env.UIParent)
        assert.near(0, first, 0.01)
        assert.near(24, second, 0.01)
        assert.equals(48, it.fake.bottomRoom)
        it.IB.Set("bars.b1.height", 40)
        it.session:flush()
        _, second = Info.rect(it.IB.Shown()[2].frame, it.env.UIParent)
        assert.near(40, second, 0.01)
    end)

    it("goes to its new edge, away from where the player had moved it", function()
        local it = boot({ infoBar = saved(), items = {} })
        drag(it, 1, 0, 0)
        it.session:flush()
        assert.equals(0, it.fake.bottomRoom) -- moved away: no room is needed
        it.IB.Set("bars.b1.place", "top")
        it.session:flush()
        local _, bottom, _, height = Info.rect(it.IB.Shown()[1].frame, it.env.UIParent)
        assert.near(1080, bottom + height, 0.01)
    end)

    it("stands upright at the sides, with its items below each other", function()
        local it = boot({
            infoBar = saved({ b3 = { s1 = { "a", "b" } } }, { bars = { b1 = { on = false }, b3 = { on = true } } }),
            items = { item("a"), item("b") },
        })
        local a, b = Info.frame(it, "a"), Info.frame(it, "b")
        local la, ba = Info.rect(a, it.env.UIParent)
        local lb, bb, _, hb = Info.rect(b, it.env.UIParent)
        assert.equals(la, lb)
        assert.is_true(bb + hb <= ba)
        assert.equals(0, it.fake.bottomRoom)
    end)

    it("does not draw a section that is off, and keeps its items", function()
        local it = boot({ infoBar = saved({ b1 = { s1 = { "a" }, s2 = { "b" } } }), items = { item("a"), item("b") } })
        it.IB.Set("bars.b1.sections.s2", false)
        it.session:flush()
        assert.equals(nil, Info.frame(it, "b"))
        assert.is_false(it.IB.IsLive("b"))
        it.IB.Set("bars.b1.sections.s2", true)
        it.session:flush()
        assert.is_true(Info.frame(it, "b") ~= nil)
    end)

    it("moves DaylightUI's room only after a fight", function()
        local it = boot({ infoBar = saved(), items = {} })
        it.session:setCombat(true)
        local before = #it.fake.rooms
        it.IB.Set("on", false)
        it.session:flush()
        assert.equals(before, #it.fake.rooms)
        local waiting = count(it.world.events.PLAYER_REGEN_ENABLED)
        it.session:setCombat(false)
        it.session:flush()
        assert.equals(20, it.fake.bottomRoom)
        -- and then neither the bars nor the wait for DaylightUI's own listen any more
        assert.equals(waiting - 2, count(it.world.events.PLAYER_REGEN_ENABLED))
    end)

    it("keeps its room when DaylightUI works out its own again", function()
        local it = boot({ infoBar = saved(), items = {} })
        it.fake.refreshPanel()
        assert.equals(24, it.fake.bottomRoom)
    end)
end)

describe("the icons and looks of ours", function()
    it("go on the bar and its items, at the sides too", function()
        for _, look in ipairs({ "daylight", "rock", "no-such-look" }) do
            local it = boot({
                art = true,
                infoBar = saved({ b1 = { s1 = { "a", "b" } } }, {
                    bars = { b1 = { on = true, place = "left", look = look, width = "full", height = 60 } },
                }),
                items = { item("a", "1", { icon = "bags" }), item("b", "1", { icon = "no-such-icon" }) },
            })
            assert.equals(0, #it.seen, look .. ": " .. tostring(it.seen[1]))
            assert.is_true(Info.frame(it, "a") ~= nil)
            assert.truthy(words(it, Info.frame(it, "b")):find("b", 1, true)) -- no icon: its label
        end
    end)
end)

describe("DaylightUI's own Data bar", function()
    it("comes back for good when the player turns it on, until the Info Bar is turned on again", function()
        local it = boot({ infoBar = saved(), items = {} })
        it.fake.playerSets("InfoPanel", "databar.enabled", true)
        it.session:flush()
        assert.is_true(it.fake.modules.InfoPanel.db.databar.enabled)
        assert.is_true(it.IB.Get("dataBarKept"))
        it.IB.Set("bars.b1.height", 30)
        it.session:flush()
        assert.is_true(it.fake.modules.InfoPanel.db.databar.enabled)
        it.IB.Set("on", false)
        it.session:flush()
        assert.is_true(it.fake.modules.InfoPanel.db.databar.enabled)
        it.IB.Set("on", true)
        it.session:flush()
        assert.is_false(it.fake.modules.InfoPanel.db.databar.enabled)
    end)

    it("is not needed: without the Info Panel the bar still works", function()
        local it = boot({ infoBar = saved({ b1 = { s1 = { "a" } } }), panel = false, items = { item("a") } })
        assert.is_true(Info.frame(it, "a") ~= nil)
        assert.equals(24, it.fake.bottomRoom)
        assert.equals(0, #it.seen)
    end)
end)

-- DaylightUI's modules hear of a changed setting after the fight, so its bar stays as the fight found it.
describe("DaylightUI's own Data bar in a fight", function()
    -- it.theirs = whether DaylightUI's bar is on the screen; it.both() = "ours", "theirs", "both" or "none".
    local function fight(settings, enabled, inFight)
        local it = Info.boot({
            infoBar = settings,
            before = function(IB, it)
                local module = it.fake.modules.InfoPanel
                module.db.databar.enabled = enabled ~= false
                it.theirs = module.db.databar.enabled
                local changed = module.OnSettingChanged
                function module.OnSettingChanged(...)
                    it.theirs = module.db.databar.enabled
                    changed(...)
                end
                IB.Register(item("a"))
                if inFight then
                    it.session:setCombat(true)
                end
            end,
        })
        function it.see()
            local ours = Info.frame(it, "a") ~= nil
            return ours and it.theirs and "both" or ours and "ours" or it.theirs and "theirs" or "none"
        end
        function it.turn(on)
            it.IB.Set("on", on)
            it.session:flush()
        end
        function it.peace()
            it.session:setCombat(false)
            it.session:flush()
        end
        if not inFight then
            it.session:setCombat(true)
        end
        return it
    end
    local function off()
        return saved({ b1 = { s1 = { "a" } } }, { on = false })
    end
    local function on()
        return saved({ b1 = { s1 = { "a" } } })
    end

    it("keeps ours away until DaylightUI's goes, and the page can say so", function()
        local it = fight(off())
        assert.equals("theirs", it.see())
        local refreshes = it.fake.refreshes
        it.turn(true)
        assert.equals("theirs", it.see())
        assert.equals("on", it.IB.AfterFight())
        assert.is_true(it.fake.refreshes > refreshes)
        it.IB.Set("bars.b1.height", 30) -- another change does not bring it early
        it.session:flush()
        assert.equals("theirs", it.see())
        it.peace()
        assert.equals("ours", it.see())
        assert.equals(nil, it.IB.AfterFight())
        assert.equals(0, #it.seen)
    end)

    it("keeps ours until DaylightUI's comes back", function()
        local it = fight(on())
        assert.equals("ours", it.see())
        it.turn(false)
        assert.equals("ours", it.see())
        assert.equals("off", it.IB.AfterFight())
        it.peace()
        assert.equals("theirs", it.see())
        assert.equals(nil, it.IB.AfterFight())
        assert.is_false(it.IB.IsLive("a"))
        assert.is_false(it.IB.Get("dataBarKept"))
        assert.equals(20, it.fake.bottomRoom)
    end)

    it("is forgotten when the player changes their mind in the same fight", function()
        local it = fight(off())
        it.turn(true)
        it.turn(false)
        assert.equals("theirs", it.see())
        assert.equals(nil, it.IB.AfterFight())
        assert.is_true(it.fake.modules.InfoPanel.db.databar.enabled) -- not held any more
        it.peace()
        assert.equals("theirs", it.see())

        it = fight(on())
        it.turn(false)
        it.turn(true)
        assert.equals("ours", it.see())
        assert.equals(nil, it.IB.AfterFight())
        it.peace()
        assert.equals("ours", it.see())
        assert.is_false(it.fake.modules.InfoPanel.db.databar.enabled)
    end)

    it("changes nothing for who does not use it: ours comes and goes at once", function()
        local it = fight(off(), false)
        it.turn(true)
        assert.equals("ours", it.see())
        it.turn(false)
        assert.equals("none", it.see())
        assert.equals(nil, it.IB.AfterFight())
    end)

    it("is still there when the player turned it off in this fight, and ours on", function()
        local it = fight(off())
        it.fake.playerSets("InfoPanel", "databar.enabled", false)
        it.turn(true)
        assert.equals("theirs", it.see())
        it.peace()
        assert.equals("ours", it.see())
    end)

    it("shows alone after a /reload in a fight, until it ends", function()
        local it = fight(on(), true, true)
        assert.equals("theirs", it.see())
        assert.equals("on", it.IB.AfterFight())
        it.peace()
        assert.equals("ours", it.see())
    end)
end)

describe("an item", function()
    it("is read once for many events of one frame, and its bar follows its size", function()
        local reads, text = 0, "1"
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "a", "b" } } }),
            items = {
                item("a", nil, {
                    events = { "PLAYER_MONEY" },
                    cells = function()
                        reads = reads + 1
                        return { { text = text } }
                    end,
                }),
                item("b"),
            },
        })
        local before = Info.rect(Info.frame(it, "b"), it.env.UIParent)
        reads, text = 0, "123456"
        for _ = 1, 5 do
            it.session:fire("PLAYER_MONEY")
        end
        assert.equals(0, reads)
        it.session:flush()
        assert.equals(1, reads)
        assert.equals("123456", words(it, Info.frame(it, "a")))
        assert.equals(before + 30, (Info.rect(Info.frame(it, "b"), it.env.UIParent)))
    end)

    it("shows an icon, or its label when the player wants words", function()
        local it = boot({ infoBar = saved({ b1 = { s1 = { "a" } } }), items = { item("a", "7") } })
        assert.equals("7", words(it, Info.frame(it, "a")))
        it.IB.ItemSet("a", "show", "label")
        it.session:flush()
        local shown = words(it, Info.frame(it, "a"))
        assert.truthy(shown:find("a:", 1, true) and shown:find("7", 1, true))
    end)

    it("is hidden while it has nothing to show, and listens on", function()
        local has = false
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "a" } } }),
            items = {
                item("a", nil, {
                    events = { "MAIL" },
                    cells = function()
                        return has and { { text = "1" } } or nil
                    end,
                }),
            },
        })
        assert.equals(nil, Info.frame(it, "a"))
        has = true
        it.session:fire("MAIL")
        it.session:flush()
        assert.is_true(Info.frame(it, "a") ~= nil)
    end)

    it("shows a secret unread, and a bar with secret values", function()
        local secret = Harness.secret(42)
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "a" } } }),
            items = {
                item("a", nil, {
                    cells = function()
                        return { { secret = secret, bar = { value = secret, max = Harness.secret(100) } } }
                    end,
                }),
            },
        })
        assert.equals(0, #it.seen)
        it.IB.Refresh("a")
        it.session:flush()
        assert.equals(0, #it.seen)
        local found = false
        for _, text in ipairs(it.made) do
            found = found or text:IsVisible() and Harness.isSecret(text:GetText())
        end
        assert.is_true(found)
    end)

    it("is off after an error of its own, reported once, and the others stay", function()
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "bad", "b" } } }),
            items = {
                item("bad", nil, {
                    events = { "PLAYER_MONEY" },
                    cells = function()
                        error("a broken item")
                    end,
                }),
                item("b"),
            },
        })
        assert.equals(1, #it.seen)
        assert.is_true(it.IB.IsBroken("bad"))
        assert.equals(0, count(it.world.events.PLAYER_MONEY))
        assert.is_true(Info.frame(it, "b") ~= nil)
        assert.equals(nil, it.ns.infoBarError)
        assert.are.same({ "b1", "s1", 1 }, { it.IB.Where("bad") })
    end)

    it("outlives an event the game does not know", function()
        local it = Info.boot({
            infoBar = saved({ b1 = { s1 = { "a" } } }),
            before = function(IB, boot_)
                local create = boot_.env.CreateFrame
                boot_.env.CreateFrame = function(...)
                    local frame = create(...)
                    local register = frame.RegisterEvent
                    function frame.RegisterEvent(self, event)
                        assert(event ~= "NO_SUCH_EVENT", "unknown event")
                        return register(self, event)
                    end
                    return frame
                end
                IB.Register(item("a", "1", { events = { "NO_SUCH_EVENT", "PLAYER_MONEY" } }))
            end,
        })
        assert.equals(1, #it.seen)
        assert.equals(1, count(it.world.events.PLAYER_MONEY))
    end)

    it("draws a cell itself, and a click reaches it", function()
        local clicked, calls = nil, 0
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "a", "b" } } }),
            items = {
                item("a", nil, {
                    cells = function()
                        return {
                            {
                                custom = function(_, height)
                                    calls = calls + 1
                                    return 77, height
                                end,
                            },
                        }
                    end,
                    click = function(button)
                        clicked = button
                    end,
                }),
                item("b"),
            },
        })
        assert.equals(1, calls)
        assert.equals(77, Info.frame(it, "a"):GetWidth())
        Info.frame(it, "a"):Click("RightButton")
        assert.equals("RightButton", clicked)
    end)

    it("lays DaylightUI's secure button over one that needs it, never in a fight", function()
        local clicks = 0
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "home" } } }),
            items = {
                item("home", nil, {
                    secure = function()
                        return { type1 = "item", item1 = "item:6948" }
                    end,
                    click = function()
                        clicks = clicks + 1
                    end,
                }),
            },
        })
        local frame = Info.frame(it, "home")
        it.session:script(frame, "OnEnter")
        local caster = it.fake.casters[1]
        assert.equals(frame, caster.button.row)
        assert.are.same({ "LeftButton", "RightButton" }, caster.button._drag)
        caster.spec.post(frame, "LeftButton") -- the game used the item
        assert.equals(0, clicks)
        caster.spec.post(frame, "RightButton")
        assert.equals(1, clicks)
        it.session:setCombat(true)
        assert.equals(nil, caster.button.row)
        it.session:script(frame, "OnEnter")
        assert.equals(nil, caster.button.row)
        assert.equals(0, #it.seen)
    end)
end)

describe("a bar on each edge", function()
    it("leaves the corners to the bars at the top and bottom", function()
        local it = boot({
            items = { item("a") },
            infoBar = saved({}, {
                bars = {
                    b1 = { on = true, place = "left", width = "full", height = 60 },
                    b2 = { on = true, place = "bottom", width = "full", height = 24 },
                    b3 = { on = true, place = "top", width = "full", height = 40 },
                    b4 = { on = true, place = "right", width = "full", height = 60 },
                },
            }),
        })
        local ui = it.env.UIParent
        local left, bottom, top, right = unpack(it.IB.Shown())
        local _, bottomY, _, bottomHigh = Info.rect(bottom.frame, ui)
        local _, topY = Info.rect(top.frame, ui)
        for _, bar in ipairs({ left, right }) do
            local _, y, _, high = Info.rect(bar.frame, ui)
            assert.near(bottomY + bottomHigh, y, 0.01)
            assert.near(topY, y + high, 0.01)
        end
        it.IB.Set("bars.b3.on", false)
        it.session:flush()
        local _, y, _, high = Info.rect(left.frame, ui)
        assert.near(bottomY + bottomHigh, y, 0.01)
        assert.near(ui:GetHeight() * ui:GetEffectiveScale(), y + high, 0.01)
        assert.are.same({}, it.seen)
    end)
end)

describe("the text on a bar", function()
    local function face(bar)
        local it = boot({
            items = { item("a", "text") },
            infoBar = saved({ b1 = { s1 = { "a" } } }, { bars = { b1 = bar } }),
        })
        local function look()
            for _, text in ipairs(it.made) do
                if text:GetText() == "text" and text:IsVisible() then
                    local _, _, flags = text:GetFont()
                    local _, _, _, shadow = text:GetShadowColor()
                    return flags, shadow
                end
            end
        end
        return it, look
    end

    it("follows DaylightUI on its own look, and has both on every other", function()
        local it, look = face({ on = true })
        local flags, shadow = look()
        assert.equals("", flags) -- as API.Text made it
        assert.equals(0, shadow)
        it.IB.Set("bars.b1.look", "rock")
        it.session:flush()
        flags, shadow = look()
        assert.equals("OUTLINE", flags)
        assert.equals(1, shadow)
        it.IB.Set("bars.b1.look", "daylight")
        it.session:flush()
        assert.equals("", (look()))
    end)

    it("wears what the player picks, also after DaylightUI changed the font", function()
        for effect, want in pairs({
            none = { "", 0 },
            shadow = { "", 1 },
            outline = { "OUTLINE", 0 },
            both = { "OUTLINE", 1 },
        }) do
            local it, look = face({ on = true, look = "rock", textEffect = effect })
            assert.are.same(want, { look() })
            for _, text in ipairs(it.made) do
                text:SetFont("other", 20, "THICKOUTLINE")
                text:SetShadowColor(0, 0, 0, 0.5)
            end
            it.fake.fire("StyleChanged")
            it.session:flush()
            assert.are.same(want, { look() })
        end
    end)
end)

describe("a text that warns", function()
    -- The red boxes behind the texts of an item, and its text.
    local function look(it, id)
        local frame, boxes, text = Info.frame(it, id), {}, nil
        for _, region in ipairs(it.textures) do
            if region:IsShown() then
                boxes[#boxes + 1] = region
            end
        end
        for _, made in ipairs(it.made) do
            if made:GetParent() == frame and made:IsShown() then
                text = made
            end
        end
        return boxes, text, frame
    end

    for _, edge in ipairs({ "bottom", "left" }) do
        it("is white on a red badge inside its item, and plain again after that (" .. edge .. ")", function()
            local color
            local game = boot({
                infoBar = saved({ b1 = { s1 = { "a" } } }, { bars = { b1 = { on = true, place = edge } } }),
                items = {
                    {
                        id = "a",
                        name = "A",
                        cells = function()
                            return { { text = "12", color = color } }
                        end,
                    },
                },
            })
            game.textures = {} -- what the item makes from now on
            local button = Info.frame(game, "a")
            local make = button.CreateTexture
            rawset(button, "CreateTexture", function(...)
                game.textures[#game.textures + 1] = make(...)
                return game.textures[#game.textures]
            end)
            color = "BAD"
            game.IB.Refresh("a")
            game.session:flush()
            local boxes, text, frame = look(game, "a")
            assert.equals(3, #boxes)
            local r, g, b = text:GetTextColor()
            assert.same({ 1, 1, 1 }, { r, g, b })
            text:SetSize(text:GetUnboundedStringWidth(), 14) -- the game gives an open text its size; the stubs do not
            local ui = game.env.UIParent
            local x, y, w, h = Info.rect(frame, ui)
            for _, box in ipairs(boxes) do
                local bx, by, bw, bh = Info.rect(box, ui)
                assert.is_true(bx >= x - 0.51 and bx + bw <= x + w + 0.51, "too wide")
                assert.is_true(by >= y - 0.51 and by + bh <= y + h + 0.51, "too high")
            end
            color = nil
            game.IB.Refresh("a")
            game.session:flush()
            assert.equals(0, #(look(game, "a")))
            assert.equals(0, #game.seen)
        end)
    end
end)

describe("a secret label", function()
    it("is shown alone", function()
        for _, place in ipairs({ "bottom", "left" }) do
            local it = boot({
                items = {
                    item("a", nil, {
                        cells = function()
                            return { { label = Harness.secret("Swords"), secret = Harness.secret(5) } }
                        end,
                    }),
                },
                infoBar = saved(
                    { b1 = { s1 = { "a" } } },
                    { bars = { b1 = { on = true, place = place } }, items = { a = { show = "label" } } }
                ),
            })
            assert.are.same({}, it.seen)
            assert.truthy(Info.frame(it, "a"))
        end
    end)
end)

-- The visible text of an item that says this.
local function textThat(it, id, says)
    for _, text in ipairs(it.made) do
        if text:GetParent() == Info.frame(it, id) and text:IsVisible() and text:GetText() == says then
            return text
        end
    end
end

describe("a text on an upright bar", function()
    local LONG = "Stormwind City, Trade District" -- 180 wide in the stubs, and an upright bar has 60

    it("wraps, and the items below make room for its lines, up to three", function()
        local text = "short"
        local it = boot({
            infoBar = saved({ b3 = { s1 = { "a", "b" } } }, { bars = { b1 = { on = false }, b3 = { on = true } } }),
            items = {
                item("a", nil, {
                    events = { "ZONE" },
                    cells = function()
                        return { { text = text } }
                    end,
                }),
                item("b"),
            },
        })
        local before = Info.frame(it, "a"):GetHeight()
        text = LONG
        it.session:fire("ZONE")
        it.session:flush()
        local frame = Info.frame(it, "a")
        assert.equals(before + 22, frame:GetHeight()) -- three lines of 12, where one took 14
        assert.equals(60, textThat(it, "a", LONG):GetWidth())
        local _, bottom = Info.rect(frame, it.env.UIParent)
        local _, below, _, high = Info.rect(Info.frame(it, "b"), it.env.UIParent)
        assert.is_true(below + high <= bottom)
        text = LONG .. LONG .. LONG
        it.session:fire("ZONE")
        it.session:flush()
        assert.equals(before + 22, Info.frame(it, "a"):GetHeight())
        assert.are.same({}, it.seen)
    end)

    it("stays on one line when it is secret", function()
        local it = boot({
            infoBar = saved({ b3 = { s1 = { "a" } } }, { bars = { b1 = { on = false }, b3 = { on = true } } }),
            items = {
                item("a", nil, {
                    cells = function()
                        return { { icon = false, label = false, secret = Harness.secret(LONG) } }
                    end,
                }),
            },
        })
        assert.equals(14, Info.frame(it, "a"):GetHeight())
        assert.are.same({}, it.seen)
    end)

    it("is measured at its full width again when the bar is turned, also in a fight", function()
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "a" } } }, { bars = { b1 = { on = true, place = "left", height = 64 } } }),
            items = { item("a", LONG, { icon = false, label = false }) },
        })
        it.session:setCombat(true)
        it.IB.Set("bars.b1.height", 24)
        it.IB.Set("bars.b1.place", "bottom")
        it.session:flush()
        assert.equals(180, Info.frame(it, "a"):GetWidth())
        assert.equals(0, textThat(it, "a", LONG):GetWidth()) -- none set: as wide as it is
        assert.are.same({}, it.seen)
    end)
end)

describe("an item that gives other cells on an upright bar", function()
    it("is read again when its bar is turned, and when it goes to another bar", function()
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "a" } } }, { bars = { b3 = { on = true } } }),
            items = {},
        })
        it.IB.Register(item("a", nil, {
            cells = function()
                return { { text = it.IB.Upright("a") and "upright" or "flat" } }
            end,
        }))
        it.session:flush()
        assert.is_true(textThat(it, "a", "flat") ~= nil)
        it.IB.Set("bars.b1.place", "left")
        it.session:flush()
        assert.is_true(textThat(it, "a", "upright") ~= nil)
        it.IB.Set("bars.b1.place", "top")
        it.session:flush()
        assert.is_true(textThat(it, "a", "flat") ~= nil)
        it.IB.Move("a", "b3", "s1")
        it.session:flush()
        assert.is_true(textThat(it, "a", "upright") ~= nil)
    end)
end)

describe("an icon with a color of its own", function()
    it("keeps it in the solid style, before the color the player picked", function()
        local painted
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "a" } } }, {
                items = { a = { iconStyle = "solid", iconColor = { 0, 1, 0 } } },
            }),
            items = {},
        })
        local paint = it.IB.PaintIcon
        it.IB.PaintIcon = function(texture, art, color)
            painted = color
            paint(texture, art, color)
        end
        local icon = { file = "x", solidColor = { 1, 0, 0 } }
        it.IB.Register(item("a", "1", {
            icon = function()
                return icon
            end,
        }))
        it.session:flush()
        assert.are.same({ 1, 0, 0 }, painted)
        icon = { file = "x" }
        it.IB.Refresh("a")
        it.session:flush()
        assert.are.same({ 0, 1, 0 }, painted)
        icon = { file = "x", solidColor = { 1, 0, 0 } }
        it.IB.ItemSet("a", "iconStyle", "color")
        it.session:flush()
        assert.equals(nil, painted)
    end)
end)

describe("a bar the player moved", function()
    local MOVER = "plugin.Lustre.infobar1"

    local function bottomOf(it, n)
        local _, bottom, _, height = Info.rect(it.IB.Shown()[n].frame, it.env.UIParent)
        return bottom, height
    end

    it("leaves its place at the edge to the others, and takes it again", function()
        local it = boot({
            infoBar = saved(nil, {
                bars = { b2 = { on = true, place = "bottom" }, b3 = { on = true, place = "left", width = "full" } },
            }),
            items = {},
        })
        assert.near(24, (bottomOf(it, 2)), 0.01)
        assert.near(48, (bottomOf(it, 3)), 0.01)
        drag(it, 1, 0, 0)
        it.session:flush()
        assert.near(0, (bottomOf(it, 2)), 0.01)
        assert.equals(24, it.fake.bottomRoom)
        local bottom, height = bottomOf(it, 3)
        assert.near(24, bottom, 0.01)
        assert.near(1080 - 24, height, 0.01)
        it.IB.Set("bars.b2.on", false)
        it.session:flush()
        assert.near(0, (bottomOf(it, 2)), 0.01) -- nothing is left at the bottom, so the upright one reaches it
        it.IB.Set("bars.b2.on", true)
        it.session:flush()
        assert.equals("free", it.IB.Bar("b1").place)
        it.IB.SetPlace("b1", "bottom")
        it.session:flush()
        assert.near(24, (bottomOf(it, 2)), 0.01)
        assert.equals(48, it.fake.bottomRoom)
        assert.are.same({}, it.seen)
    end)

    it("is not one that DaylightUI moved in or lifted", function()
        local function places(place, inset, lift)
            local it = boot({
                infoBar = saved(nil, {
                    bars = { b1 = { on = true, place = place }, b2 = { on = true, place = place } },
                }),
                items = {},
            })
            it.fake.inset, it.fake.lift = inset, lift
            for key in pairs(it.fake.movers) do
                it.fake.placeMover(key)
            end
            it.session:flush()
            local x, y, _, height = Info.rect(it.IB.Shown()[1].frame, it.env.UIParent)
            local x2, y2 = Info.rect(it.IB.Shown()[2].frame, it.env.UIParent)
            return math.abs(x2 - x), y2 - y, height, it.fake.bottomRoom
        end
        assert.is_true(places("left", 320) > 20)
        assert.is_true(places("right", 320) > 20)
        local _, up, height, room = places("bottom", nil, 210)
        assert.near(height, up, 0.01)
        assert.equals(0, room or 0)
    end)

    it("is known to be away right after login, and settles", function()
        local it = boot({
            infoBar = saved(nil, { bars = { b2 = { on = true, place = "bottom" } } }),
            items = {},
        })
        drag(it, 1, 0, 0)
        it.session:flush()
        it.IB.Set("on", false)
        it.session:flush()
        it.IB.Set("on", true)
        it.session:flush()
        assert.near(0, (bottomOf(it, 2)), 0.01)
        local placed = it.fake.movers[MOVER].placed
        it.IB.Apply()
        it.session:flush()
        assert.equals(placed, it.fake.movers[MOVER].placed)
    end)

    it("loses its saved spot at once with a reset, also when it is hidden by then", function()
        local it = boot({ infoBar = saved(), items = {} })
        drag(it, 1, 0, 0)
        it.session:flush()
        it.ns.ResetInfoBar()
        it.session:flush()
        assert.is_false(it.IB.IsOn())
        assert.equals(nil, it.fake.movers[MOVER].at)
    end)

    it("loses it when its edge changes while the Info Bar is off", function()
        local it = boot({ infoBar = saved(), items = {} })
        drag(it, 1, 0, 0)
        it.IB.Set("on", false)
        it.session:flush()
        it.IB.Set("bars.b1.place", "top")
        assert.equals(nil, it.fake.movers[MOVER].at)
    end)

    it("loses it in a later session when DaylightUI did not know the bar in this one", function()
        local it = boot({ infoBar = saved(nil, { on = false }), items = {} })
        it.IB.Set("bars.b1.place", "top")
        it.session:flush()
        local kept = it.IB.Copy(it.ns.Get("infoBar"))
        it = boot({ infoBar = kept, items = {} })
        it.IB.Set("on", true)
        it.session:flush()
        assert.equals(1, it.fake.movers[MOVER].resets)
        drag(it, 1, 0, 0)
        it.session:flush()
        it.IB.Set("on", false)
        it.session:flush()
        it.IB.Set("on", true)
        it.session:flush()
        assert.equals(1, it.fake.movers[MOVER].resets) -- once is enough
        assert.is_true(it.fake.movers[MOVER].at ~= nil)
    end)
end)

describe("a free bar", function()
    local MOVER = "plugin.Lustre.infobar1"
    local function middleOf(it, n)
        local x, y, width, height = Info.rect(it.IB.Shown()[n].frame, it.env.UIParent)
        return x + width / 2 - 960, y + height / 2 - 540, width, height
    end

    it("stays where it was when Free is picked, and leaves its edge to the others", function()
        for _, scale in ipairs({ 1, 0.8 }) do
            local it = boot({
                scale = scale,
                infoBar = saved({ b1 = { s1 = { "a" } } }, { bars = { b2 = { on = true, place = "bottom" } } }),
                items = { item("a") },
            })
            local x, y = middleOf(it, 1)
            it.IB.SetPlace("b1", "free")
            it.session:flush()
            local x2, y2, width = middleOf(it, 1)
            assert.near(x, x2, 0.01)
            assert.near(y, y2, 0.01)
            assert.is_true(width < 960) -- as long as its items now
            local _, bottom, _, height = Info.rect(it.IB.Shown()[2].frame, it.env.UIParent)
            assert.near(0, bottom, 0.01)
            assert.near(height, it.fake.bottomRoom, 0.01)
            assert.are.same({}, it.seen)
        end
    end)

    it("is what a bar becomes when it is dragged off its edge, as long as it was", function()
        local it = boot({ infoBar = saved({ b1 = { s1 = { "a" } } }), items = { item("a") } })
        drag(it, 1, 50, 100)
        local bar = it.IB.Bar("b1")
        assert.are.same({ "free", false, "full" }, { bar.place, bar.upright, bar.width })
        local x, y, width = middleOf(it, 1)
        assert.are.same({ 50, 100, 1920 }, { x, y, width })
        assert.equals(0, it.fake.bottomRoom)
        assert.equals(0, it.fake.movers[MOVER].resets)
        it.dui.API.For("Lustre").ResetMover("infobar1") -- its Reset in unlock mode
        it.session:flush()
        x, y = middleOf(it, 1)
        assert.near(0, x, 0.01)
        assert.near(12 - 540, y, 0.01)
    end)

    it("is not what a bar becomes that is slid along its edge", function()
        local it = boot({ infoBar = saved(nil, { bars = { b1 = { on = true, width = "fixed" } } }), items = {} })
        drag(it, 1, 200, 12 - 540)
        assert.equals("bottom", it.IB.Bar("b1").place)
        assert.equals(200, (middleOf(it, 1)))
        assert.equals(24, it.fake.bottomRoom)
        -- A new height would leave it off the edge: it goes back there, and keeps the size the player gave it.
        it.fake.movers[MOVER].size = 1.2
        it.fake.placeMover(MOVER)
        it.session:flush()
        it.IB.Set("bars.b1.height", 60)
        it.session:flush()
        assert.equals("bottom", it.IB.Bar("b1").place)
        assert.near(1.2, it.fake.movers[MOVER].size, 0.01)
        local _, bottom = Info.rect(it.IB.Shown()[1].frame, it.env.UIParent)
        assert.near(0, bottom, 0.01)
    end)

    it("is what a bar becomes that was moved away before there were free bars", function()
        local it =
            boot({ infoBar = saved(nil, { on = false, bars = { b1 = { on = true, edge = "bottom" } } }), items = {} })
        local register = it.dui.API.For("Lustre").RegisterMover
        it.ns.me.RegisterMover = function(frame, key, ...)
            local ok = register(frame, key, ...)
            it.fake.moveFrame("plugin.Lustre." .. key, "CENTER", it.env.UIParent, "CENTER", 30, 40)
            return ok
        end
        it.IB.Set("on", true)
        it.session:flush()
        assert.equals("free", it.IB.Bar("b1").place)
        local x, y = middleOf(it, 1)
        assert.are.same({ 30, 40 }, { x, y })
        assert.is_true(it.IB.Get("bars.b1.settled"))
        assert.are.same({}, it.seen)
    end)
end)

describe("a bar that was slid along its edge", function()
    local function boot3()
        local it = boot({
            infoBar = saved(nil, {
                bars = { b1 = { on = true }, b2 = { on = true, place = "bottom", width = "fixed", length = 400 } },
            }),
            items = {},
        })
        drag(it, 2, 200, 24 + 12 - 540)
        assert.equals("bottom", it.IB.Bar("b2").place)
        return it
    end

    -- Only the bar the player drags is let go. The others get another place from us, also in unlock mode.
    it("does not become free when we move what is under it in unlock mode", function()
        for _, change in ipairs({
            function(it)
                it.IB.Set("bars.b1.height", 60)
            end,
            function(it)
                it.fake.moveFrame("plugin.Lustre.infobar1", "CENTER", it.env.UIParent, "CENTER", 0, 0)
            end,
        }) do
            local it = boot3()
            it.fake.unlocked = true
            it.fake.fire("UnlockChanged", true)
            it.session:flush()
            change(it)
            it.session:flush()
            assert.equals("bottom", it.IB.Bar("b2").place)
            it.fake.unlocked = false
            it.fake.fire("UnlockChanged", false)
            it.session:flush()
            assert.equals("bottom", it.IB.Bar("b2").place)
            local _, bottom = Info.rect(it.IB.Shown()[2].frame, it.env.UIParent)
            assert.near(it.IB.Bar("b1").place == "free" and 0 or 60, bottom, 0.01)
            assert.are.same({}, it.seen)
        end
    end)
end)

describe("a new place picked in a fight", function()
    local MOVER = "plugin.Lustre.infobar1"

    it("is taken after it, and the bar keeps the size the player gave it", function()
        for _, place in ipairs({ "top", "free" }) do
            local it = boot({ infoBar = saved(), items = {} })
            it.fake.movers[MOVER].size = 1.2
            it.fake.placeMover(MOVER)
            it.session:flush()
            it.session:setCombat(true)
            it.IB.SetPlace("b1", place)
            it.session:flush()
            it.session:setCombat(false)
            it.session:fire("PLAYER_REGEN_ENABLED")
            it.session:flush()
            assert.near(1.2, it.fake.movers[MOVER].size, 0.01)
            local _, bottom, _, height = Info.rect(it.IB.Shown()[1].frame, it.env.UIParent)
            assert.near(place == "top" and 1080 - height or 0, bottom, 0.01)
            assert.are.same({}, it.seen)
        end
    end)

    it("keeps the size of a bar that is hidden", function()
        local it = boot({ infoBar = saved(), items = {} })
        it.fake.movers[MOVER].size = 1.2
        it.fake.placeMover(MOVER)
        it.session:flush()
        it.IB.Set("bars.b1.on", false)
        it.session:flush()
        it.IB.SetPlace("b1", "top")
        it.IB.Set("bars.b1.on", true)
        it.session:flush()
        assert.near(1.2, it.fake.movers[MOVER].size, 0.01)
    end)
end)

describe("a bar turned against its edge", function()
    it("carries the bars after it on its end, and makes no room at the bottom", function()
        local long = "1"
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "a", "b" } } }, {
                bars = { b1 = { on = true, way = "upright", height = 64 }, b2 = { on = true, place = "bottom" } },
            }),
            items = {
                item("a", nil, {
                    cells = function()
                        return { { text = long } }
                    end,
                }),
                item("b"),
            },
        })
        local ui = it.env.UIParent
        local _, bottom, width, height = Info.rect(it.IB.Shown()[1].frame, ui)
        assert.near(0, bottom, 0.01)
        assert.near(64, width, 0.01)
        local _, second = Info.rect(it.IB.Shown()[2].frame, ui)
        assert.near(height, second, 0.01)
        assert.is_true((it.fake.bottomRoom or 0) <= 20)
        it.IB.Set("bars.b1.on", false)
        it.session:flush()
        _, second = Info.rect(it.IB.Shown()[1].frame, ui)
        assert.near(0, second, 0.01)
        assert.are.same({}, it.seen)
    end)

    it("lies flat at the side", function()
        local it = boot({
            infoBar = saved({ b1 = { s1 = { "a" } } }, {
                bars = { b1 = { on = true, place = "right", way = "flat" }, b2 = { on = true, place = "right" } },
            }),
            items = { item("a") },
        })
        local x, y, width, height = Info.rect(it.IB.Shown()[1].frame, it.env.UIParent)
        assert.near(1920, x + width, 0.01)
        assert.near(540, y + height / 2, 0.01)
        assert.near(24, height, 0.01)
        local x2, _, width2 = Info.rect(it.IB.Shown()[2].frame, it.env.UIParent)
        assert.near(x, x2 + width2, 0.01)
    end)
end)

describe("the name of a bar in DaylightUI", function()
    it("changes at once, also on a handle that is there", function()
        local it = boot({ infoBar = saved(), items = {} })
        local mover = it.fake.movers["plugin.Lustre.infobar1"]
        assert.equals("Info Bar 1", mover.label)
        local handle = it.env.CreateFrame("Frame")
        local text = handle:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        local other = handle:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        text:SetText("Info Bar 1")
        other:SetText("G1")
        handle.GetRegions = function()
            return text, other
        end
        it.fake.handles = { ["plugin.Lustre.infobar1"] = handle }
        it.IB.SetName("b1", "Gold@@x")
        it.session:flush()
        assert.equals("Info Bar: Gold@x", mover.label)
        assert.equals("Info Bar: Gold@x", text:GetText())
        assert.equals("G1", other:GetText())
        assert.are.same({}, it.seen)
    end)
end)
