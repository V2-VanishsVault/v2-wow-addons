-- The Info Bar's Spec item (InfoBar/Items/Spec.lua).
local World = dofile("tests/Lustre/infobar_world.lua")(Harness)

local NAMES = { "Arcane", "Fire", "Frost" }
local GUID = "Player-1-000A"

-- state.sets = { { points in each tree, left = n } }, false for a set that was never used; active = which one.
local function boot(opts)
    opts = opts or {}
    local state = {
        sets = opts.sets or { { 5, 20, 0, left = 2 } },
        active = opts.active or 1,
        count = opts.count or 1,
        switched = {},
        button = opts.button ~= false,
    }
    local function setOf(config)
        return state.sets[config - 100]
    end
    local it = World.boot("Spec", "spec", {
        set = opts.set and { spec = opts.set },
        with = { "Items/Stats" }, -- infobar_character_spec.lua has its part of the tooltip
        game = {
            DUAL_SPEC_PRIMARY = "Primary",
            DUAL_SPEC_SECONDARY = "Secondary",
            UnitClass = function()
                return "Mage", "MAGE", 8
            end,
            UnitGUID = function()
                return state.guid or GUID
            end,
            GetNumSpecGroups = function()
                return state.count
            end,
            C_Texture = {
                GetAtlasInfo = function(atlas)
                    return not opts.noAtlas and { name = atlas } or nil
                end,
            },
            C_SpecializationInfo = {
                GetActiveSpecGroup = function()
                    return state.active
                end,
                GetCombatConfigIDForSpecGroup = function(index)
                    return state.sets[index] and 100 + index or nil
                end,
                SetActiveSpecGroup = function(index)
                    if opts.refuse then
                        error("the game refused")
                    end
                    state.switched[#state.switched + 1] = index
                end,
            },
            C_Traits = {
                GetConfigInfo = function(config)
                    return { ID = config, treeIDs = { 7 } }
                end,
                GetGroupDisplayInfoByTreeID = function()
                    local out = {}
                    for i, name in ipairs(NAMES) do
                        out[i] = { groupID = 10 + i, displayName = name, icon = 500 + i, orderIndex = i }
                    end
                    return out
                end,
                GetGroupCurrencyInfo = function(config, ids)
                    local out = {}
                    for i, id in ipairs(ids) do
                        local points = setOf(config)[id - 10]
                        out[i] = { traitNodeGroupID = id, currencyInfos = points and { { spent = points } } or {} }
                    end
                    return out
                end,
                GetTreeCurrencyInfo = function(config)
                    return { { traitCurrencyID = 1, quantity = setOf(config).left or 0 } }
                end,
            },
        },
    })
    it.env.TalentMicroButton = it.env.CreateFrame("Button")
    it.env.TalentMicroButton:SetEnabled(state.button)
    it.env.CharacterMicroButton = it.env.CreateFrame("Button")
    it.said = {}
    it.ns.Say = function(text)
        it.said[#it.said + 1] = text
    end
    it.state = state
    -- The buttons that can be pressed, and one of them by its text.
    function it.buttons(want)
        local out, found = {}, nil
        for _, button in ipairs(it.fake.buttons) do
            if button.secure and button:IsVisible() and it.env.GameTooltip:IsShown() then
                out[#out + 1] = button.text:GetText()
                found = button.text:GetText() == want and button or found
            end
        end
        return want and found or not want and table.concat(out, " ") or nil
    end
    -- DaylightUI's secure button for the tooltip, while it lies over one of ours.
    function it.caster()
        for _, caster in ipairs(it.fake.casters) do
            if caster.spec.name == "LustreInfoBarTipButton" and caster.button and caster.button:IsShown() then
                return caster.button
            end
        end
    end
    -- Time for the tooltip to look where the pointer is, n times.
    function it.looks(n)
        for _ = 1, n do
            for _, ticker in ipairs({ unpack(it.world.tickers or {}) }) do
                if not ticker.cancelled and ticker.seconds == 0.1 then
                    ticker.fn()
                end
            end
        end
    end
    function it.icon()
        return it.IB.IconOf(it.item("spec"))
    end
    return it
end

local function two()
    return { { 5, 20, 0, left = 2 }, { 0, 3, 30 } }
end

describe("the Spec item", function()
    it("names the tree with the most points, beside the icon of the class", function()
        local it = boot()
        assert.equals("Fire", it.show("spec"))
        assert.equals("classicon-mage", it.icon().atlas)
        assert.equals(0, #it.seen)
    end)

    it("names the class alone without points, in a tie, and before there are talents", function()
        for _, set in ipairs({ { 0, 0, 0 }, { 10, 10, 3 }, {}, false }) do
            local it = boot({ sets = { set }, set = { picture = "tree" } })
            assert.equals("Mage", it.show("spec"))
            assert.equals("classicon-mage", it.icon().atlas)
            assert.equals(0, #it.seen)
        end
    end)

    it("takes the tree's own icon when the player wants it, and our drawing in one color", function()
        assert.equals(502, boot({ set = { picture = "tree" } }).icon())
        assert.equals("spec", boot({ set = { picture = "tree", iconStyle = "solid" } }).icon())
        assert.equals("spec", boot({ noAtlas = true }).icon())
    end)

    it("follows the talents and the active set", function()
        local it = boot({ sets = two(), count = 2 })
        it.state.sets[1] = { 30, 20, 0 }
        it.fire("TRAIT_CONFIG_UPDATED", 101)
        assert.equals("Arcane", it.show("spec"))
        it.state.active = 2
        it.fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
        assert.equals("Frost", it.show("spec"))
    end)

    it("reads nothing out of secret values, and says so by the class alone", function()
        local secret = Harness.secret
        local it = boot()
        it.state.sets[1] = { secret(5), secret(20), 0, left = secret(2) }
        it.fire("PLAYER_TALENT_UPDATE")
        assert.equals("Mage", it.show("spec"))
        it.tip("spec")
        it.state.active, it.state.count, it.state.guid = secret(1), secret(2), secret(GUID)
        it.fire("PLAYER_TALENT_UPDATE")
        assert.equals("Mage", it.show("spec"))
        it.tip("spec")
        assert.equals(0, #it.seen)
    end)

    it("is not offered in a client without the calls", function()
        local it = boot()
        it.env.C_Traits = nil
        assert.is_false(it.IB.Available("spec"))
    end)
end)

describe("its tooltip", function()
    it("tells the points of each tree and what is left to spend", function()
        local it = boot()
        local tip = it.tip("spec")
        assert.truthy(tip:find("Mage | Fire", 1, true))
        assert.truthy(tip:find("Arcane | 5", 1, true))
        assert.truthy(tip:find("Fire | 20", 1, true))
        assert.truthy(tip:find("Frost | 0", 1, true))
        assert.truthy(tip:find("Points to spend | 2", 1, true))
        assert.equals(nil, tip:find("switch", 1, true))
        assert.equals(nil, tip:find("active", 1, true))
    end)

    it("tells both sets, the active one first and marked, by the names the player gave", function()
        local it = boot({ sets = two(), count = 2, active = 2, set = { names = { [GUID] = { s1 = "Raid" } } } })
        local tip = it.tip("spec")
        local active, other = tip:find("Secondary (active)", 1, true), tip:find("Raid", 1, true)
        assert.truthy(active and other and active < other)
        assert.truthy(tip:find("Frost | 30", 1, true))
        assert.truthy(tip:find("Fire | 20", 1, true))
        assert.truthy(tip:find("Right-click: switch talent set", 1, true))
        it.IB.ItemSet("spec", "tipOther", false)
        it.session:flush()
        assert.equals(nil, it.tip("spec"):find("Raid", 1, true))
    end)

    it("says that a set was not used yet", function()
        local it = boot({ sets = { { 5, 20, 0 }, false }, count = 2 })
        assert.truthy(it.tip("spec"):find("No talents in it yet.", 1, true))
        assert.equals(0, #it.seen)
    end)
end)

describe("the buttons in its tooltip", function()
    local function leave(it)
        it.session:script(World.Info.frame(it, "spec"), "OnLeave")
    end

    it("are Talents and Character, and press the game's own", function()
        local it = boot()
        it.tip("spec")
        assert.equals("Talents Character", it.buttons())
        assert.equals(nil, it.caster())
        for text, name in pairs({ Talents = "TalentMicroButton", Character = "CharacterMicroButton" }) do
            it.session:script(it.buttons(text), "OnEnter")
            local secure = it.caster()
            assert.equals("macro", secure.attributes.type1)
            assert.equals("/click " .. name, secure.attributes.macrotext1)
            assert.is_true(secure:GetFrameLevel() > it.buttons(text):GetFrameLevel())
            it.session:script(secure, "OnLeave")
            assert.equals(nil, it.caster())
        end
        assert.same({}, it.seen)
    end)

    it("keep the tooltip while the pointer is on it, and let it go after", function()
        local it = boot()
        it.tip("spec")
        local panel = it.buttons("Talents"):GetParent():GetParent()
        assert.is_true(panel:IsMouseEnabled())
        leave(it)
        assert.is_true(it.env.GameTooltip:IsShown())
        panel._mouseOver = true
        it.looks(10)
        assert.is_true(it.env.GameTooltip:IsShown())
        it.fire("PLAYER_TALENT_UPDATE") -- filled again meanwhile
        it.looks(10)
        assert.equals("Talents Character", it.buttons())
        panel._mouseOver = false
        it.looks(2)
        assert.is_true(it.env.GameTooltip:IsShown())
        it.looks(1)
        assert.is_false(it.env.GameTooltip:IsShown())
        assert.equals(nil, it.timer())
    end)

    it("go with the tooltip after a click, and when something else takes it over", function()
        local it = boot()
        it.tip("spec")
        it.session:script(it.buttons("Character"), "OnEnter")
        it.session:script(it.caster(), "PostClick", "LeftButton")
        it.session:flush()
        assert.is_false(it.env.GameTooltip:IsShown())
        assert.equals(nil, it.caster())
        it.tip("spec")
        leave(it)
        it.env.GameTooltip:SetOwner(it.env.UIParent, "ANCHOR_NONE")
        it.env.GameTooltip:Show()
        it.looks(5)
        assert.is_true(it.env.GameTooltip:IsShown()) -- not ours any more
        assert.equals(nil, it.timer())
    end)

    it("make room for a line of words in a fight", function()
        local it = boot()
        it.tip("spec")
        it.session:script(it.buttons("Talents"), "OnEnter")
        it.session:setCombat(true)
        it.session:flush()
        assert.equals("", it.buttons())
        assert.equals(nil, it.caster())
        local words = "Talents and Character open from here after the fight."
        assert.truthy(it.env.GameTooltip:text():find(words, 1, true))
        it.session:setCombat(false)
        it.session:flush()
        assert.equals("Talents Character", it.buttons())
        assert.same({}, it.seen)
    end)
end)

describe("the names of the sets", function()
    -- The row as DaylightUI builds it, and its box.
    local function row(it, index)
        local box
        local input = it.dui.API.Input
        it.dui.API.Input = function(...)
            box = input(...)
            return box
        end
        local one = it.item("spec").options()[3 + index]
        local frame = it.env.CreateFrame("Frame", nil, it.env.UIParent)
        frame:SetSize(600, 40)
        one.build(frame)
        one.update(frame)
        return box, one, frame
    end
    local function type(it, box, words)
        it.session:script(box, "OnEditFocusGained")
        box:SetText(words)
        it.session:script(box, "OnEditFocusLost")
        it.session:flush()
    end

    it("are typed on the page, saved for this character alone, and go with an empty box", function()
        local it = boot({ sets = two(), count = 2 })
        local box, one, frame = row(it, 2)
        assert.equals("Secondary", box:GetText())
        type(it, box, "  Arena|cffff0000 ")
        assert.equals("Arena", it.IB.ItemGet("spec", "names." .. GUID .. ".s2"))
        assert.truthy(it.tip("spec"):find("Arena", 1, true))
        one.update(frame)
        assert.equals("Arena", box:GetText())
        it.state.guid = "Player-1-000B"
        assert.equals(nil, it.tip("spec"):find("Arena", 1, true))
        it.state.guid = nil
        type(it, box, "")
        assert.truthy(it.tip("spec"):find("Secondary", 1, true))
        assert.equals(0, #it.seen)
    end)

    it("are not asked for with one set", function()
        local it = boot()
        assert.is_true(it.item("spec").options()[4].hidden())
        it.state.count = 2
        assert.is_false(it.item("spec").options()[4].hidden())
    end)
end)

describe("a click on it", function()
    it("goes to the game's own button, once the game has turned that on", function()
        local secure = boot().item("spec").secure()
        assert.equals("macro", secure.type1)
        assert.equals("/click TalentMicroButton", secure.macrotext1)
        local it = boot({ button = false })
        assert.equals(nil, it.item("spec").secure())
        it.click("spec", "LeftButton")
        assert.equals("You have no talents yet.", it.said[1])
    end)

    it("is not promised before the game's own button is on, in a fight or out of one", function()
        local it = boot({ sets = { false }, button = false })
        local tip = it.tip("spec")
        assert.truthy(tip:find("You have no talents yet.", 1, true))
        assert.equals("Character", it.buttons())
        it.session:setCombat(true)
        assert.equals(nil, it.tip("spec"):find("Talents open", 1, true))
        assert.equals("", it.buttons())
        it.click("spec", "LeftButton")
        assert.equals("You have no talents yet.", it.said[1])
        assert.equals(1, #it.said)
    end)

    it("switches the set from a menu that marks the active one", function()
        local it = boot({ sets = two(), count = 2 })
        it.click("spec", "RightButton")
        local menu = it.fake.menu
        assert.equals("s1", menu.current)
        assert.equals("Primary: Fire", menu.values.s1)
        assert.equals("Secondary: Frost", menu.values.s2)
        menu.pick("s1")
        assert.equals(0, #it.state.switched)
        menu.pick("s2")
        assert.equals("2", table.concat(it.state.switched, " "))
    end)

    it("opens no menu with one set", function()
        local it = boot()
        it.click("spec", "RightButton")
        assert.equals(nil, it.fake.menu)
    end)

    it("does nothing in a fight but say why, also from a menu that was open before", function()
        local it = boot({ sets = two(), count = 2 })
        it.click("spec", "RightButton")
        local menu = it.fake.menu
        it.fake.menu = nil
        it.session:setCombat(true)
        assert.truthy(it.tip("spec"):find("Right-click: switch talent set (after combat)", 1, true))
        menu.pick("s2")
        it.click("spec", "RightButton")
        it.click("spec", "LeftButton")
        assert.equals(nil, it.fake.menu)
        assert.equals(0, #it.state.switched)
        assert.equals(3, #it.said)
        assert.equals(nil, it.tip("spec"):find("Click:", 1, true))
    end)

    it("reports a refusal of the game", function()
        local it = boot({ sets = two(), count = 2, refuse = true })
        it.click("spec", "RightButton")
        it.fake.menu.pick("s2")
        assert.equals(1, #it.seen)
        assert.truthy(tostring(it.seen[1]):find("the game refused", 1, true))
        assert.equals("Fire", it.show("spec")) -- the item lives on
    end)
end)
