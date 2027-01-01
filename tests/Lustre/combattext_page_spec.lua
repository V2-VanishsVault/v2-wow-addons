-- The Combat Text page (addons/Lustre/CombatText/Page.lua): its example with and without DaylightUI's own, its rows,
-- what stands in the way, the reset, and that nothing of a stream on the target shows before there is one.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")

-- o = { saved, general, sample = DaylightUI has an example of its own, broken = and it fails, target = there is a
-- stream on the target }
local function boot(o)
    o = o or {}
    local session = Harness.new({ skipFiles = { "/Animations/", "/Swatches%.lua$", "/InfoBar/", "/DayArc/" } })
    local env = session.env
    local it = { session = session, env = env, seen = {}, drawn = 0 }
    env.geterrorhandler = function()
        return function(message)
            it.seen[#it.seen + 1] = message
        end
    end
    env.BreakUpLargeNumbers = tostring
    local general = o.general or {}
    general.accent, general.gradients = "daylight", { palette = "daylight", colors = {} }
    general.sct = general.sct or { enabled = true }
    local dui = Daylight.install(session, { saved = { Lustre = { combatText = o.saved } }, general = general })
    it.dui, it.fake = dui, dui.fake
    dui.fake.pages.combattext, dui.fake.pages.damage = true, true
    dui.fake.addRow("general", { type = "toggle", path = "sct.enabled", label = "Show combat text", default = true })
    if o.sample then
        dui.CombatText = {
            Sample = function(parent)
                it.theirs = env.CreateFrame("Frame", nil, parent)
                return {
                    frame = it.theirs,
                    Refresh = function(width, tall)
                        if o.broken then
                            error("DaylightUI changed it", 0)
                        end
                        it.drawn = it.drawn + 1
                        it.theirs:SetSize(width, tall)
                        return tall
                    end,
                }
            end,
        }
    end
    it.ns = session:load("Lustre")
    if o.target then
        it.ns.CombatTarget = {}
    end
    dui.fake.login()
    session:flush()
    it.page = Pages.open(session, dui, "Lustre.combattext")
    session:flush()
    function it.painters()
        local n = 0
        for _, painter in ipairs(dui.fake.painters) do
            n = n + (painter.kind == "combattext" and not painter.dead and 1 or 0)
        end
        return n
    end
    function it.get(key)
        return it.ns.Get("combatText." .. key)
    end
    -- Runs the streams of the example: every script of a frame that shows.
    function it.run(seconds, frame)
        for _ = 1, math.floor(seconds / 0.05) do
            local function walk(one)
                for _, kid in ipairs(one.testKids or {}) do
                    if kid:IsShown() then
                        if kid:GetScript("OnUpdate") then
                            session:script(kid, "OnUpdate", 0.05)
                        end
                        walk(kid)
                    end
                end
            end
            walk(frame or it.page.stage)
        end
    end
    return it
end

local function has(list, label)
    for _, one in ipairs(list) do
        if one == label then
            return true
        end
    end
    return false
end

describe("the Combat Text page", function()
    it("speaks of no stream on the target while there is none", function()
        local t = boot({ sample = true })
        for _, label in ipairs(t.page.shown()) do
            label = type(label) == "function" and label() or label -- the line about changed settings
            assert.falsy(string.find(string.lower(label), "target", 1, true), label)
        end
        assert.falsy(has(t.page.shown(), "Settings for"))
        assert.falsy(has(t.page.shown(), "Motion"))
        assert.equals("On you", t.page.title())
        assert.equals(0, #t.seen)
    end)

    it("starts off, and the line beside the example turns it on", function()
        local t = boot({ sample = true })
        assert.equals(false, t.get("you.on"))
        assert.truthy(string.find(t.page.why(), "switched off", 1, true))
        t.page.fix()
        assert.equals(true, t.get("you.on"))
        assert.equals(nil, t.page.why())
        t.page.click("Undo the last change")
        assert.equals(false, t.get("you.on"))
    end)

    it("has DaylightUI's rows for plain settings, which its Undo takes back, and units on the numbers", function()
        local t = boot({ target = true })
        local shown, rows = t.fake.openPage("Lustre.combattext"), {}
        for _, row in ipairs(t.page.rows) do
            rows[row.item.key or ""] = row.item
        end
        assert.equals(nil, rows["combatText.place"]) -- what the page is about is no setting
        for name, want in pairs({
            ["you.on"] = { "toggle", true },
            ["target.icon"] = { "dropdown", "none" },
            ["target.motion"] = { "dropdown", "arc" },
        }) do
            local item, was = rows["combatText." .. name], t.get(name)
            assert.equals(want[1], item.type)
            assert.equals(was, item.default)
            t.dui.Options.Set(shown, item, want[2])
            assert.equals(want[2], t.get(name))
            assert.truthy(t.dui.Options.Undo.Back())
            assert.equals(was, t.get(name))
        end
        for name, unit in pairs({
            ["you.iconSize"] = "x",
            ["target.iconSize"] = "x",
            ["target.size"] = "px",
            ["target.critSize"] = "x",
            ["target.life"] = "s",
            ["target.travel"] = "px",
        }) do
            assert.equals(unit, rows["combatText." .. name].unit, name)
        end
        assert.equals(0, #t.seen)
    end)

    it("counts a changed animation, and the arrow over the tiles puts it back", function()
        local t = boot()
        local first, arrows = t.page.rows[1].item, #t.fake.iconButtons
        assert.is_true(first.hidden())
        t.page.click("Critical hits and heals", "None")
        assert.equals("1 setting on this page is changed", first.label())
        assert.equals(arrows + 1, #t.fake.iconButtons)
        t.session:script(t.fake.iconButtons[arrows + 1].button, "OnClick")
        assert.equals("school", t.get("you.crit"))
        assert.is_true(first.hidden())
    end)

    it("shows DaylightUI's own example with our painter on it, and takes the painter off with the page", function()
        local t = boot({ sample = true })
        assert.truthy(t.drawn > 0)
        assert.equals(1, t.painters())
        t.page.close()
        t.session:flush()
        assert.equals(0, t.painters())
        t.page.reopen()
        t.session:flush()
        assert.equals(1, t.painters())
    end)

    it("shows lines of our own when DaylightUI has no example, or a broken one", function()
        for _, o in ipairs({ {}, { sample = true, broken = true } }) do
            local t = boot(o)
            t.run(4)
            local files = t.page.files(t.page.stage)
            assert.truthy(string.find(files, "Interface\\Icons\\", 1, true))
            assert.equals(0, t.painters())
            assert.equals(o.broken and 1 or 0, #t.seen)
            t.page.close()
            assert.falsy(string.find(t.page.files(t.page.stage), "Interface\\Icons\\", 1, true))
        end
    end)

    it("says when DaylightUI's combat text is off, and turns it on from the click alone", function()
        local t = boot({ saved = { you = { on = true } }, general = { sct = { enabled = false } } })
        assert.equals(false, t.fake.general.sct.enabled)
        assert.truthy(string.find(t.page.why(), "nothing to add to", 1, true))
        t.page.fix()
        assert.equals(true, t.fake.general.sct.enabled)
        assert.equals(nil, t.page.why())
    end)

    it("says when nothing may move, when schools are off, and after an error", function()
        local t = boot({ saved = { you = { on = true } }, general = { sct = { schoolColors = false } } })
        local function schools()
            for _, label in ipairs(t.page.shown()) do
                if type(label) == "string" and string.find(label, "School colors is off", 1, true) then
                    return true
                end
            end
            return false
        end
        assert.truthy(schools())
        t.fake.general.sct.schoolColors = true
        assert.falsy(schools())
        t.fake.motion = false
        assert.truthy(string.find(t.page.why(), "Motion effects", 1, true))
        t.ns.combatTextError = "x"
        assert.truthy(string.find(t.page.why(), "error in Lustre", 1, true))
    end)

    it("has a tile for each animation, with a picture that does not move", function()
        local t = boot()
        local row = "Critical hits and heals"
        assert.equals(#t.ns.CombatEffects.STYLES, #t.page.tiles(row))
        assert.equals("By school", t.page.checked(row))
        for _, style in ipairs(t.ns.CombatEffects.STYLES) do
            t.page.click(row, style.label)
            assert.equals(style.id, t.get("you.crit"))
            assert.equals(style.label, t.page.checked(row))
            local files = t.page.files(t.page.tile(row, style.label))
            assert.equals(style.id ~= "none", string.find(files, "Textures", 1, true) ~= nil)
        end
        assert.equals(0, #t.seen)
    end)

    it("links to DaylightUI's own page", function()
        local t = boot()
        t.page.click("DaylightUI's combat text")
        assert.equals("combattext", t.fake.opened.page)
    end)

    it("puts back every setting", function()
        local changed = {
            place = "you",
            you = { on = true, icons = false, iconSize = 2, crit = "wave" },
            target = {
                icon = "none",
                iconSize = 2,
                motion = "arc",
                crit = "none",
                size = 30,
                critSize = 2,
                life = 2,
                travel = 20,
                colors = false,
            },
        }
        local t = boot({ saved = changed })
        t.ns.ResetCombatText()
        local function same(path, defaults)
            for name, value in pairs(defaults) do
                if type(value) == "table" then
                    same(path .. name .. ".", value)
                else
                    assert.equals(value, t.get(path .. name), path .. name)
                end
            end
        end
        same("", t.ns.Default("combatText"))
        assert.equals(0, t.painters())
    end)
end)

describe("the Combat Text page, once there is a stream on the target", function()
    it("has both halves in its example, and a part to pick", function()
        local t = boot({ target = true, sample = true })
        assert.truthy(has(t.page.shown(), "Settings for"))
        assert.truthy(has(t.page.shown(), "Motion"))
        assert.falsy(has(t.page.shown(), "Icons and animations on you"))
        assert.truthy(string.find(t.page.now(), "Right: on your target", 1, true))
        t.run(2.2)
        assert.truthy(string.find(t.page.files(t.page.stage), "Spell_Fire_Fireball02", 1, true))
        t.ns.Set("combatText.place", "you")
        assert.truthy(has(t.page.shown(), "Icons and animations on you"))
        assert.falsy(has(t.page.shown(), "Motion"))
        assert.equals(0, #t.seen)
    end)

    it("runs each motion with each animation in the example", function()
        local t = boot({ target = true })
        for _, motion in ipairs(t.ns.CombatLines.MOTIONS) do
            for _, style in ipairs(t.ns.CombatEffects.STYLES) do
                t.ns.Set("combatText.target.motion", motion.id)
                t.ns.Set("combatText.target.crit", style.id)
                t.page.refresh()
                t.run(3)
            end
        end
        assert.equals(0, #t.seen)
    end)
end)
