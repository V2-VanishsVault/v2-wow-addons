-- Which settings a whole look holds (addons/Lustre/Presets/Rules.lua). Every default of Core/Plugin.lua is either there
-- or in LEFT below with the reason why not. So a new setting of Lustre cannot be forgotten: this spec fails until
-- somebody decides.
local P = dofile("tests/stubs/presets.lua")

local PAGE = "only what a page shows at the moment"
local SWITCH = "a switch: whether a thing is there at all, for whom and when stays the player's"
local SIZE = "a position, a size or a tempo: those stay the player's"
local TASTE = "how strong it is beside the rest of the screen stays the player's"
local NOTE = "a note of our own, no choice of the player's"
local READING = "for reading, like a font"
local ARROW = "a look speaks for all arrows; one with a look of its own keeps it"
local APART = "docs/plan/presets.md keeps this page out of looks"
local FLIGHT = "what the flight window shows; its look and color are in Rules.lua"

-- "*" stands for one name, "**" at the end for all below. { pattern, reason, soon = true while another change may
-- bring it into Rules.lua }.
local LEFT = {
    { "swatches", SWITCH },
    { "swatchFamily", PAGE },
    { "recent", NOTE },
    { "gradientPlace", PAGE },
    { "gradientInvert", NOTE },
    { "gradientBefore", NOTE },
    { "finishPlace", PAGE },
    { "texturePreview", PAGE },
    { "menuLooks", "what DaylightUI's menus offer, not what the bars look like" },
    { "previewColor", PAGE },
    { "previewClass", PAGE },
    { "previewFamily", PAGE },
    { "previewStep", PAGE },
    { "previewGradient", PAGE },
    { "borderPlace", PAGE },
    { "borderGlowKept", NOTE },
    { "portraitPlace", PAGE },
    { "portraitPopOn.*", SWITCH },
    { "circles.target", SWITCH },
    { "circles.focus", SWITCH },
    { "circles.party", SWITCH },
    { "circles.raid", SWITCH },
    { "circles.followTalents", SWITCH },
    { "circles.simple", "lighter to draw: for the computer, not for the look" },
    { "circles.width", SIZE },
    { "circles.speed", SIZE },
    { "circles.reverse", SIZE },
    { "circles.bright", TASTE },
    { "arrowPlace", PAGE },
    { "arrows.all.size", SIZE },
    { "arrows.all.layout", "what stands beside the arrow, like the distance and the name, stays the player's" },
    { "arrows.minimap.*", ARROW },
    { "arrows.map.*", ARROW },
    { "arrows.quest.*", ARROW },
    { "arrows.polestar.*", ARROW },
    { "arrows.restedxp.*", ARROW },
    { "arrows.zygor.*", ARROW },
    { "arrows.guidelime.*", ARROW },
    { "arrows.apr.*", ARROW },
    { "infoBar.on", SWITCH },
    { "infoBar.seeded", NOTE },
    { "infoBar.locked", SWITCH },
    { "infoBar.hints", SWITCH },
    { "infoBar.others", SWITCH },
    { "infoBar.dataBarKept", NOTE },
    { "infoBar.items", "what an item shows" },
    { "infoBar.helpers.*", "which AddOn is asked" },
    { "infoBar.places.*.*", SIZE },
    { "infoBar.bars.*.on", SWITCH },
    { "infoBar.bars.*.name", "the player's own word" },
    { "infoBar.bars.*.place", SIZE },
    { "infoBar.bars.*.way", SIZE },
    { "infoBar.bars.*.settled", NOTE },
    { "infoBar.bars.*.freeX", SIZE },
    { "infoBar.bars.*.freeY", SIZE },
    { "infoBar.bars.*.freeWidth", SIZE },
    { "infoBar.bars.*.width", SIZE },
    { "infoBar.bars.*.length", SIZE },
    { "infoBar.bars.*.height", SIZE },
    { "infoBar.bars.*.textEffect", READING },
    { "infoBar.bars.*.sections.*", SWITCH },
    { "infoBar.bars.*.fade.*", SWITCH },
    { "dayArc.**", APART },
    { "weather.**", APART },
    { "festive.**", APART },
    { "combatText.**", APART },
    { "cursor.place", PAGE },
    { "cursor.theirsKept", NOTE },
    { "cursor.*.when", SWITCH },
    { "cursor.*.stay", SIZE },
    { "cursor.*.size", SIZE },
    { "cursor.*.opacity", TASTE },
    { "cursor.around.distance", SIZE },
    { "cursor.around.speed", SIZE },
    { "cursor.around.reverse", SIZE },
    { "cursor.around.counts.*", TASTE },
    { "cursor.trail.length", SIZE },
    { "cursor.trail.width", SIZE },
    { "cursor.trail.density", TASTE },
    { "cursor.ring.on", SWITCH },
    { "cursor.ring.thickness", SIZE },
    { "cursor.ring.color", "the ring is a helper in DaylightUI's place, not a decoration" },
    { "cursor.ring.glow", TASTE },
    { "cursor.ring.motion", SIZE },
    { "cursor.ring.gcd", SWITCH },
    { "cursor.ring.flash", SWITCH },
    { "cursor.ring.cast", SWITCH },
    { "banners.place", PAGE },
    { "banners.*.speed", SIZE },
    { "banners.*.size", SIZE },
    { "banners.*.opacity", TASTE },
    { "banners.arrival.full", SWITCH },
    { "banners.achievement.on", SWITCH },
    { "scenes.height", SIZE },
    { "scenes.strength", TASTE },
    { "scenes.extras.*", SWITCH },
    { "flights.size", SIZE },
    { "flights.flyer", FLIGHT },
    { "flights.over", FLIGHT },
    { "flights.light", FLIGHT },
    { "flights.clouds", FLIGHT },
    { "flights.opacity", TASTE },
    { "shapes.place", PAGE },
    { "shapes.kept", NOTE },
    { "shapes.*.*", "the form of the frames, as their size is: that stays the player's" },
    { "castBar.align", SIZE },
    { "castBar.rank", "what the bar tells" },
    { "castBar.target", SWITCH },
    { "castBar.kicker", SWITCH },
    { "castBar.icon", SWITCH },
    { "castBar.latency", SWITCH },
    { "presets.**", "the looks themselves" },
    { "overlaps", "the answers about other AddOns" },
}

local function fits(pattern, key)
    local all = string.match(pattern, "^(.*)%.%*%*$")
    if all then
        return string.sub(key, 1, #all + 1) == all .. "."
    end
    local lua = string.gsub(string.gsub(pattern, "%.", "%%."), "%*", "[^.]+")
    return string.find(key, "^" .. lua .. "$") ~= nil
end

-- Every default by its whole name. An empty list is one setting.
local function keysOf(defaults, before, out)
    for name, value in pairs(defaults) do
        local key = before .. name
        if type(value) == "table" and next(value) ~= nil and type(value[1]) ~= "number" then -- (a color is one)
            keysOf(value, key .. ".", out)
        else
            out[#out + 1] = key
        end
    end
    return out
end

-- The settings that are nowhere, those that are in both, and the lines of LEFT that stand for nothing.
local function compare(Rules, defaults)
    local nowhere, both, used = {}, {}, {}
    for _, key in ipairs(keysOf(defaults, "", {})) do
        local rule, left = Rules.Find(key) ~= nil, nil
        for i, line in ipairs(LEFT) do
            if fits(line[1], key) then
                used[i], left = true, line
            end
        end
        if not rule and not left then
            nowhere[#nowhere + 1] = key
        elseif rule and left and not left.soon then
            both[#both + 1] = key
        end
    end
    local idle = {}
    for i, line in ipairs(LEFT) do
        assert(type(line[2]) == "string" and #line[2] > 5, line[1] .. " has no reason")
        if not used[i] then
            idle[#idle + 1] = line[1]
        end
    end
    table.sort(nowhere)
    table.sort(both)
    return table.concat(nowhere, ", "), table.concat(both, ", "), table.concat(idle, ", ")
end

local function defaultsOf(t)
    return t.dui:GetModule("Lustre").defaults
end

-- A value of a rule that is not its default.
local function other(t, rule)
    local key, now = rule.key, t.ns.Default(rule.key)
    if type(now) == "boolean" then
        return not now
    elseif type(now) == "number" then
        return now == 1 and rule.check(1.25) or 0.75
    end
    for _, value in ipairs({
        "color:crimson:50",
        "radial-polished-gold",
        "high-polish",
        "soft",
        "calm",
        "glass",
        "more",
        "50",
        "above",
        "round",
        "on",
        "runes",
    }) do
        if value ~= now and rule.check(value) ~= nil then
            return value
        end
    end
    error("no other value for " .. key)
end

-- What came into looks after the first ones.
local function later(t)
    local out = {}
    for _, rule in ipairs(t.ns.PresetRules.LIST) do
        local key = rule.key
        if
            string.find(key, "^castSchool%.")
            or string.find(key, "^castBar%.")
            or string.find(key, "^borderFor%.")
            or key == "finishStrength"
            or key == "circles.sparks"
            or key == "portraitPop"
            or key == "arrows.all.view"
        then
            out[#out + 1] = rule
        end
    end
    return out
end

describe("The settings of a look", function()
    it("are all of Lustre's, but for those left out with a reason", function()
        local t = P.boot(Harness)
        local nowhere, both, idle = compare(t.ns.PresetRules, defaultsOf(t))
        assert(nowhere == "", "in neither Rules.lua nor LEFT of this spec, please decide: " .. nowhere)
        assert(both == "", "in Rules.lua and in LEFT: " .. both)
        assert(idle == "", "LEFT names what is no setting (any more): " .. idle)
    end)

    it("are missed when a new one is in neither list", function()
        local t = P.boot(Harness)
        local defaults = P.copy(defaultsOf(t))
        defaults.newLook = "none"
        defaults.castSchool.fire.smoke = true
        defaults.cursor.around.shape = "round"
        defaults.infoBar.bars.b2.glow = "off"
        local nowhere = compare(t.ns.PresetRules, defaults)
        assert.equals("castSchool.fire.smoke, cursor.around.shape, infoBar.bars.b2.glow, newLook", nowhere)
    end)

    it("hold the look by school and the spell icon, in the part of the cast bars", function()
        local t = P.boot(Harness)
        local Rules = t.ns.PresetRules
        local keys = { "castBar.iconSize", "castBar.iconShape", "castBar.iconBorder" }
        for _, key in ipairs(keysOf(defaultsOf(t).castSchool, "castSchool.", {})) do
            keys[#keys + 1] = key
        end
        assert.equals(20, #keys)
        for _, key in ipairs(keys) do
            assert.equals("casts", assert(Rules.Find(key), key).part)
        end
    end)

    it("hold the style of buffs, and leave the arrows' layout to the player", function()
        local t = P.boot(Harness)
        local Rules = t.ns.PresetRules
        for _, name in ipairs({ "style", "color", "metal", "finish" }) do
            local rule = assert(Rules.Find("borderFor.buff." .. name), name)
            assert.equals("borders", rule.part)
            assert.equals("auraBordersError", rule.fault) -- (the other borders can still be drawn when these cannot)
        end
        assert.equals("bordersError", Rules.Find("borderFor.small.style").fault)
        local buff = Rules.Find("borderFor.buff.style")
        for _, style in ipairs(t.ns.Borders.STYLES) do
            assert.equals(style.id, buff.check(style.id))
        end
        assert.equals("same", buff.check("same"))
        assert.equals("daylight", buff.check("daylight"))
        assert.equals(nil, buff.check("nothing"))

        t.ns.Set("arrows.all.layout", "pill")
        t.ns.Set("borderFor.buff.style", "neon")
        local look = t.ns.Presets.Save()
        assert.equals("neon", look.set["borderFor.buff.style"])
        assert.equals(nil, look.set["arrows.all.layout"])
        local _, gone = Rules.Clean({ ["arrows.all.layout"] = "ring" })
        assert.equals(true, gone["arrows.all.layout"])
        t.ns.Set("arrows.all.layout", "ring")
        t.ns.Set("borderFor.buff.style", "same")
        t.use(assert(t.ns.Presets.Add("Mine", look.set)).id)
        assert.equals("neon", t.ns.Get("borderFor.buff.style"))
        assert.equals("ring", t.ns.Get("arrows.all.layout"))
    end)

    it("refuse wrong values", function()
        local t = P.boot(Harness)
        local _, gone, count = t.ns.PresetRules.Clean({
            ["castSchool.on"] = "yes",
            ["castSchool.amount"] = 0.1,
            ["castSchool.fire.color"] = "nobody",
            ["castSchool.fire.art"] = 1,
            ["castBar.iconSize"] = 0 / 0,
            ["castBar.iconShape"] = "star",
            ["castBar.iconBorder"] = true,
            ["borderFor.window.metal"] = "cheese",
            ["borderFor.window.width"] = 9,
            ["borderFor.nowhere.color"] = "accent",
            ["circles.sparks"] = "lots",
            ["arrows.all.view"] = "below",
            finishStrength = 0,
            portraitPop = "80",
            ["castBar.icon"] = true, -- left out on purpose
        })
        assert.equals(15, count)
        assert.equals(true, gone["castBar.icon"])
    end)
end)

describe("The later settings of a look", function()
    it("are saved, go through a text, are used on another character, and come back with Undo", function()
        local t = P.boot(Harness)
        local set = {}
        for _, rule in ipairs(later(t)) do
            set[rule.key] = other(t, rule)
            t.ns.Set(rule.key, set[rule.key])
        end
        local look = t.ns.Presets.Save()
        for key, value in pairs(set) do
            assert(look.set[key] == value, key)
        end
        local text = t.ns.PresetText.Pack(look)

        t = P.boot(Harness, { class = "PRIEST" })
        local back, left = t.ns.PresetText.Unpack(text)
        assert.equals(0, left)
        local before = t.values()
        t.use(assert(t.ns.Presets.Add(back.name, back.set)).id)
        for key, value in pairs(set) do
            assert(t.ns.Get(key) == value, key)
        end
        assert.equals(false, t.ns.Presets.State().changed)
        assert.equals(0, #t.ns.Presets.result.notes)
        t.undo()
        for key, value in pairs(t.values()) do
            assert(before[key] == value, key)
        end
        assert.equals("", table.concat(t.session.world.errors, "\n"))
    end)

    it("go to their default with a look from before them, saved or as a text, and Undo gives them back", function()
        local t = P.boot(Harness, {
            db = { v = 1, next = 2, list = { { n = 1, name = "Old", set = { ring = "gem", finish = "tube" } } } },
        })
        local text = t.ns.PresetText.Pack({ name = "Old text", set = { ring = "rope" } })
        local back, left = t.ns.PresetText.Unpack(text)
        assert.equals(0, left)
        local second = assert(t.ns.Presets.Add(back.name, back.set)).id
        local mine = {}
        for _, rule in ipairs(later(t)) do
            mine[rule.key] = other(t, rule)
            t.ns.Set(rule.key, mine[rule.key])
        end
        for id, ring in pairs({ ["own:1"] = "gem", [second] = "rope" }) do
            assert.equals(true, t.use(id))
            assert.equals(ring, t.ns.Get("ring"))
            for key in pairs(mine) do
                assert(t.ns.Get(key) == t.ns.Default(key), key)
            end
            assert.equals(false, t.ns.Presets.State().changed)
            t.undo()
            for key, value in pairs(mine) do
                assert(t.ns.Get(key) == value, key)
            end
        end
    end)

    it("stay as they are while their part is off or has stopped after an error", function()
        local t = P.boot(Harness)
        t.ns.Set("castSchool.on", true)
        t.ns.Set("castBar.iconSize", 1.5)
        t.ns.Set("castBar.icon", true)
        t.ns.Set("presets.parts.casts", false)
        t.use("forge")
        assert.equals(true, t.ns.Get("castSchool.on"))
        assert.equals(1.5, t.ns.Get("castBar.iconSize"))
        t.ns.Set("presets.parts.casts", true)
        t.ns.castSchoolError, t.ns.castBarError = "x", "x"
        t.use("neon")
        assert.equals(true, t.ns.Get("castSchool.on"))
        assert.equals(1.5, t.ns.Get("castBar.iconSize"))
        local notes = {}
        for _, note in ipairs(t.ns.Presets.result.notes) do
            notes[note.words] = true
        end
        assert.equals(true, notes["Look by school"] and notes["Spell icon"])
        t.ns.castSchoolError, t.ns.castBarError = nil, nil
        t.use("forge")
        assert.equals(false, t.ns.Get("castSchool.on"))
        assert.equals(1, t.ns.Get("castBar.iconSize"))
        assert.equals(true, t.ns.Get("castBar.icon")) -- whether there is an icon is not the look's
    end)

    it("ask each banner's own guard: ours of an achievement has another than DaylightUI's three", function()
        local function picked(field)
            local t = P.boot(Harness)
            t.ns[field] = "x"
            t.use("neon")
            local notes = #t.ns.Presets.result.notes
            return t.ns.Get("banners.level.style"), t.ns.Get("banners.achievement.style"), notes
        end
        local wanted = P.boot(Harness)
        wanted.use("neon")
        local level, ours = wanted.ns.Get("banners.level.style"), wanted.ns.Get("banners.achievement.style")
        assert.falsy(level == wanted.ns.Default("banners.level.style"))
        assert.falsy(ours == wanted.ns.Default("banners.achievement.style"))
        local one, two, notes = picked("bannersError")
        assert.equals(wanted.ns.Default("banners.level.style"), one)
        assert.equals(ours, two)
        assert.equals(1, notes)
        one, two, notes = picked("achievementsError")
        assert.equals(level, one)
        assert.equals(wanted.ns.Default("banners.achievement.style"), two)
        assert.equals(1, notes)
    end)

    it("leave room in the limits of a text for a look that sets everything", function()
        local t = P.boot(Harness)
        local set = {}
        for _, rule in ipairs(t.ns.PresetRules.LIST) do
            if rule.place then
                set[rule.key] = { mode = "customGradient", stops = {} }
                for i = 1, 5 do
                    set[rule.key].stops[i] = { 0.123456789, 0.5, i / 7 }
                end
                local place = t.ns.PresetRules.Place(rule)
                set[rule.key].stops2 = place.stops[2] and set[rule.key].stops
            else
                set[rule.key] = string.rep("a", 40)
            end
        end
        assert.equals(true, t.ns.PresetText.Plain({ n = 1, name = "All", set = set }))
    end)
end)

describe("The tooltip settings of a look", function()
    local MINE = {
        ["tooltips.on"] = true,
        ["tooltips.opacity"] = 0.8,
        ["tooltips.playerCorner"] = "model",
        ["tooltips.corners"] = 20,
        ["tooltips.dragon"] = false,
        ["tooltips.barSize"] = 2.5,
        ["tooltips.nameColor"] = "own",
        ["tooltips.nameTint"] = { 0.2, 0.4, 0.6 },
    }
    local function set(t, values)
        for key, value in pairs(values) do
            t.ns.Set(key, P.copy(value))
        end
    end
    local function check(t, values)
        for key, value in pairs(values) do
            local now = t.ns.Get(key)
            if type(value) == "table" then
                now, value = table.concat(now, ","), table.concat(value, ",")
            end
            assert(now == value, key .. " is " .. tostring(now))
        end
    end
    local function defaults(t)
        local out = {}
        for key in pairs(MINE) do
            out[key] = P.copy(t.ns.Default(key))
        end
        return out
    end

    it("are all in one part, which an own look always holds", function()
        local t = P.boot(Harness)
        local look = t.ns.Presets.Save()
        local count = 0
        for _, rule in ipairs(t.ns.PresetRules.LIST) do
            if rule.part == "tooltips" then
                count = count + 1
                assert(look.set[rule.key] ~= nil, rule.key)
            end
        end
        local all = 0
        for _ in pairs(t.ns.Default("tooltips")) do
            all = all + 1
        end
        assert.equals(all, count)
    end)

    it("go through a text to another character, colors too, and come back with Undo", function()
        local t = P.boot(Harness)
        set(t, MINE)
        local text = t.ns.PresetText.Pack(t.ns.Presets.Save())
        t = P.boot(Harness, { class = "PRIEST" })
        local back, left = t.ns.PresetText.Unpack(text)
        assert.equals(0, left)
        local look = assert(t.ns.Presets.Add(back.name, back.set))
        t.use(look.id)
        check(t, MINE)
        assert.equals(false, t.ns.Presets.State().changed)
        assert.equals(0, #t.ns.Presets.result.notes)
        -- The look keeps its own color when the player's is changed in place.
        t.ns.Get("tooltips.nameTint")[1] = 0.9
        assert.equals(0.2, t.ns.Presets.Find(look.id).set["tooltips.nameTint"][1])
        assert.equals(true, t.ns.Presets.State().changed)
        t.ns.Set("tooltips.nameTint", { 0.2, 0.4, 0.6 })
        t.undo()
        check(t, defaults(t))
        assert.equals("", table.concat(t.session.world.errors, "\n"))
    end)

    it("go back to the defaults with a look that was saved with those", function()
        local t = P.boot(Harness)
        local look = t.ns.Presets.Save()
        set(t, MINE)
        t.use(look.id)
        check(t, defaults(t))
        t.ns.Get("tooltips.nameTint")[1] = 0
        assert.equals(1, t.ns.Default("tooltips.nameTint")[1])
        t.ns.Set("tooltips.nameTint", { 1, 1, 1 })
        t.undo()
        check(t, MINE)
    end)

    it("come back with Undo after a reload too", function()
        local t = P.boot(Harness)
        local look = t.ns.Presets.Save()
        set(t, MINE)
        t.use(look.id)
        t = t.reload()
        t.undo()
        check(t, MINE)
    end)

    it("stay with an older look, with ours, and while the part is off; Plain DaylightUI turns them off", function()
        local t =
            P.boot(Harness, { db = { v = 1, next = 2, list = { { n = 1, name = "Old", set = { ring = "gem" } } } } })
        set(t, MINE)
        t.use("own:1")
        check(t, MINE)
        t.use("forge")
        check(t, MINE)
        t.ns.Set("presets.parts.tooltips", false)
        t.use("plain")
        check(t, MINE)
        t.ns.Set("presets.parts.tooltips", true)
        t.use("plain")
        assert.equals(false, t.ns.Get("tooltips.on"))
        assert.equals(0.8, t.ns.Get("tooltips.opacity"))
        t.undo()
        check(t, MINE)
    end)

    it("take the ends of a slider with a hair more, and refuse wrong values", function()
        local t = P.boot(Harness)
        local Rules = t.ns.PresetRules
        assert.equals(1, Rules.Clean({ ["tooltips.opacity"] = 1.0000000000000002 })["tooltips.opacity"])
        assert.equals(0, Rules.Clean({ ["tooltips.corners"] = 0 })["tooltips.corners"])
        local _, _, count = Rules.Clean({
            ["tooltips.on"] = "yes",
            ["tooltips.opacity"] = 2,
            ["tooltips.corners"] = 0 / 0,
            ["tooltips.playerCorner"] = "cheese",
            ["tooltips.labelColor"] = "class",
            ["tooltips.nameTint"] = { 1, 2, 3 },
            ["tooltips.smallTint"] = "white",
        })
        assert.equals(7, count)
    end)

    it("are left out one piece at a time when that stopped after an error", function()
        local t = P.boot(Harness)
        set(t, MINE)
        local look = t.ns.Presets.Save()
        set(t, defaults(t))
        t.ns.tooltipBarsError = "x"
        t.use(look.id)
        assert.equals(1.5, t.ns.Get("tooltips.barSize"))
        assert.equals(20, t.ns.Get("tooltips.corners"))
        assert.equals("Tooltips", t.ns.Presets.result.notes[1].words)
    end)
end)
