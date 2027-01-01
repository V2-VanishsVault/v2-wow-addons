-- What a layout may hold (addons/Lustre/Presets/LayoutRules.lua), and a layout in a text (Presets/Text.lua): nothing
-- that is not on the list gets through, whoever made it.
local L = dofile("tests/stubs/layouts.lua")

local function forged(t, value)
    local e = t.env.C_EncodingUtil
    return "!LUSTRE1!" .. e.EncodeBase64(e.CompressString(e.SerializeCBOR(value), 0))
end

describe("The rules of a layout", function()
    it("know only settings Lustre has, and take each default", function()
        local t = L.boot(Harness)
        local R = t.ns.LayoutRules
        local notes = { settled = true, seeded = true, dataBarKept = true }
        for _, key in ipairs(R.ORDER) do
            local default = t.ns.Default(key)
            if default == nil then
                assert.is_true(notes[key:match("%w+$")] == true, key .. " has no default")
            else
                local value = R.IsList(key) and R.Joined(default) or default
                assert.equals(value, R.Check(key, value), key)
            end
        end
    end)

    it("write what stands before where it stands", function()
        local R = L.boot(Harness).ns.LayoutRules
        local at = {}
        for i, key in ipairs(R.ORDER) do
            at[key] = i
        end
        for _, bar in ipairs({ "b1", "b2" }) do
            local base = "infoBar.bars." .. bar
            assert.is_true(at["infoBar.places." .. bar .. ".s1"] < at[base .. ".place"])
            assert.is_true(at[base .. ".place"] < at[base .. ".on"])
            assert.is_true(at[base .. ".on"] < at["infoBar.on"])
        end
        assert.is_true(R.Takes("Chat", "width") < R.Takes("Chat", "matchInfo"))
        assert.is_true(R.Takes("UnitFrames", "swing.attach") < R.Takes("UnitFrames", "swing.inCast"))
    end)

    it("leave out what is no layout of ours", function()
        local R = L.boot(Harness).ns.LayoutRules
        assert.is_nil((R.Clean("x")))
        assert.is_nil((R.Clean({})))
        local clean, gone = R.Clean({
            ours = {
                ["infoBar.on"] = true,
                ring = "gem",
                ["infoBar.bars.b1.place"] = "nowhere",
                ["infoBar.places.b1.s1"] = "clock bags clock",
                ["infoBar.places.b1.s2"] = "bags loot",
                ["infoBar.places.b1.s3"] = "a|cff b",
            },
            sizes = {
                ["Chat:width"] = 300,
                ["Chat:font"] = 300,
                ["UnitFrames:raid.width"] = 0 / 0,
                ["Nowhere:width"] = 1,
                [3] = 4,
            },
            spots = {
                chat = { x = 1, y = 2, at = "TOPLEFT", ax = 3, ay = 4, more = "x" },
                ["unitframes.raid"] = { x = 1, y = 2, at = "TOPLEFT" },
                ["unitframes.player"] = { x = 1, y = math.huge },
                ["unitframes.pet"] = { d = true },
                ["unitframes.target"] = { x = 1, y = 1, s = 9 },
                ["plugin.Other.thing"] = { x = 1, y = 2 },
                ["plugin.Lustre.dayarc"] = { x = 1, y = 2 },
            },
        })
        assert.equals("{infoBar.on=true infoBar.places.b1.s1=clock bags infoBar.places.b1.s2=loot}", L.text(clean.ours))
        assert.equals("{Chat:width=300}", L.text(clean.sizes))
        assert.equals(
            "{chat={at=TOPLEFT ax=3 ay=4 s=1 x=1 y=2} plugin.Lustre.dayarc={s=1 x=1 y=2} unitframes.pet={d=true s=1}}",
            L.text(clean.spots)
        )
        assert.equals(11, gone)
        assert.is_nil(clean.screen)
    end)

    it("go for a text from somebody else too, and it comes back as it was", function()
        local t = L.boot(Harness)
        t.move("chat", 10, 20)
        local look = t.full("Mine")
        local Text = t.ns.PresetText
        local back, left = Text.Unpack(Text.Pack(look, true))
        assert.equals(0, left)
        assert.equals(L.text(look.layout), L.text(back.layout))
        assert.equals(true, back.full)
        back = Text.Unpack(Text.Pack(look))
        assert.is_nil(back.layout)
        assert.equals(true, back.full)
        back = Text.Unpack(Text.Pack(t.ns.PresetLooks[1]))
        assert.equals(false, back.full)
        back, left = Text.Unpack(forged(t, {
            name = "Bad",
            set = { ring = "gem" },
            layout = { spots = { ["plugin.Other.thing"] = { x = 1, y = 1 } } },
        }))
        assert.is_nil(back.layout)
        assert.equals(1, left)
        -- Without a screen nobody knows where it fits: only the look is offered.
        back = Text.Unpack(
            forged(t, { name = "B", set = { ring = "gem" }, layout = { sizes = { ["Chat:width"] = 300 } } })
        )
        local added = t.ns.Presets.Add(back.name, back.set, { layout = back.layout })
        assert.equals("screen", t.ns.Presets.LayoutWhy(added))
    end)

    it("have room for every frame and every setting in one text", function()
        local t = L.boot(Harness)
        local R, look = t.ns.LayoutRules, t.full("Mine")
        local layout = L.P.copy(look.layout)
        for i = 1, 110 do
            layout.spots["unitframes.frame" .. i] = {
                x = -1234.5678901,
                y = 987.654321,
                at = "BOTTOMRIGHT",
                ax = -1111.222333,
                ay = 222.33344455,
                s = 1.25,
            }
        end
        for i = 1, 300 do
            layout.sizes["UnitFrames:frame" .. i .. ".width"] = 200 + i
        end
        layout = R.Clean(layout)
        local added = t.ns.Presets.Add("Big", look.set, { layout = layout })
        assert.truthy(added)
        assert.equals(L.text(layout), L.text(added.layout))
        local text = t.ns.PresetText.Pack(added, true)
        assert.truthy(text)
        assert.equals(L.text(layout), L.text(t.ns.PresetText.Unpack(text).layout))
    end)
end)
