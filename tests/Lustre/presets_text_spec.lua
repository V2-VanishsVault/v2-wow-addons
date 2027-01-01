-- A look as a text (addons/Lustre/Presets/Text.lua): packed and unpacked it is the same, and a text from somebody else
-- is checked before anything of it is kept.
local P = dofile("tests/stubs/presets.lua")

local function look(set, name)
    return { name = name or "Storm Night", set = set }
end

-- The text of any value, as somebody with bad ideas would make it.
local function forged(t, value)
    local e = t.env.C_EncodingUtil
    return "!LUSTRE1!" .. e.EncodeBase64(e.CompressString(e.SerializeCBOR(value), 0))
end

local function errors(t)
    return table.concat(t.session.world.errors, "\n")
end

local function same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then
        return a == b
    end
    for key, value in pairs(a) do
        if not same(value, b[key]) then
            return false
        end
    end
    for key in pairs(b) do
        if a[key] == nil then
            return false
        end
    end
    return true
end

describe("A look as a text", function()
    it("comes back as it was, for every look", function()
        local t = P.boot(Harness)
        local Text = t.ns.PresetText
        assert.equals(true, Text.ready)
        for _, one in ipairs(t.ns.PresetLooks) do
            local text = Text.Pack(one)
            assert.truthy(text:find("^!LUSTRE1![%w+/]+=*$"))
            local back, left = Text.Unpack(text)
            assert.equals(one.name, back.name)
            assert.equals(0, left)
            assert.equals(true, same(one.set, back.set))
        end
    end)

    it("keeps the colors of a player's own gradient", function()
        local t = P.boot(Harness)
        local stops = { { 0, 0.5, 1 }, { 1, 1, 1 }, { 0.25, 0, 0 }, { 0, 0, 0 }, { 1, 0, 1 } }
        local set = {
            ["place:accent"] = { mode = "customGradient", stops = stops },
            ["place:UnitFrames:casts.fill"] = { gradient = "pop-molten-core", invert = true },
        }
        local back, left = t.ns.PresetText.Unpack(t.ns.PresetText.Pack(look(set)))
        assert.equals(0, left)
        assert.equals(true, same(set, back.set))
    end)

    it("does not mind spaces and line breaks", function()
        local t = P.boot(Harness)
        local text = t.ns.PresetText.Pack(look({ ring = "gem" }))
        local broken = "  " .. text:sub(1, 12) .. "\r\n" .. text:sub(13) .. "\n"
        assert.equals("gem", t.ns.PresetText.Unpack(broken).set.ring)
    end)

    it("refuses what is no look", function()
        local t = P.boot(Harness)
        local Text = t.ns.PresetText
        local good = Text.Pack(look({ ring = "gem" }))
        local many = {}
        for i = 1, 401 do
            many["key" .. i] = 1
        end
        local deep = { ring = { { { { {} } } } } }
        for name, text in pairs({
            empty = "",
            words = "hello there",
            cut = good:sub(1, -4),
            start = "!LUSTR1!" .. good:sub(10),
            zero = "!LUSTRE0!" .. good:sub(10),
            letters = good:sub(1, 12) .. "%" .. good:sub(14),
            bodyless = "!LUSTRE1!",
            long = good .. string.rep("A", t.ns.PresetText.MOST.letters),
            endless = string.rep(" ", 2 * t.ns.PresetText.MOST.letters) .. good,
            noTable = forged(t, "x"),
            noSet = forged(t, { name = "x" }),
            wrongSet = forged(t, { name = "x", set = "y" }),
            many = forged(t, { set = many }),
            deep = forged(t, { set = deep }),
            longWord = forged(t, { set = { ring = string.rep("a", 121) } }),
            longName = forged(t, { name = string.rep("a", 121), set = { ring = "gem" } }),
            nan = forged(t, { set = { borderWidth = 0 / 0 } }),
            endlessNumber = forged(t, { set = { borderWidth = math.huge } }),
            code = forged(t, { set = { ring = function() end } }),
            nothingKnown = forged(t, { set = { a = 1, b = 2 } }),
        }) do
            local back, why = Text.Unpack(text)
            assert(back == nil and why == "bad", name)
        end
        assert.is_nil((Text.Unpack(nil)))
        assert.equals("", errors(t))
    end)

    it("says when it is from a newer Lustre", function()
        local t = P.boot(Harness)
        local _, why = t.ns.PresetText.Unpack("!LUSTRE2!whatever it may be")
        assert.equals("newer", why)
    end)

    it("leaves out and counts what it does not know, and keeps the rest", function()
        local t = P.boot(Harness)
        local back, left = t.ns.PresetText.Unpack(forged(t, {
            name = "|cffff0000|TInterface\\x:0|tStorm|r\nNight",
            extra = true,
            set = {
                ring = "gem",
                ["infoBar.on"] = true,
                ["cursor.around.on"] = "yes",
                borderWidth = 9,
                borderColor = "gradient:nobody",
                ["place:accent"] = { mode = "customGradient", stops = { { 0, 0, 2 }, { 0, 0, 0 } } },
                ["place:UnitFrames:casts.fill"] = { gradient = "pop-molten-core", mode = "class", more = 1 },
                ["general:shellStyle"] = "Other:style",
                [1] = "x",
            },
        }))
        assert.equals("Storm Night", back.name)
        assert.equals(6, left)
        assert.equals(
            true,
            same({
                ring = "gem",
                ["place:UnitFrames:casts.fill"] = { gradient = "pop-molten-core" },
                ["general:shellStyle"] = "Other:style",
            }, back.set)
        )
    end)

    it("gives a look without a name one", function()
        local t = P.boot(Harness)
        assert.equals("Shared look", t.ns.PresetText.Unpack(forged(t, { set = { ring = "gem" } })).name)
        assert.equals("Shared look", t.ns.PresetText.Unpack(forged(t, { name = "|r", set = {} })).name)
    end)

    it("takes an error of the game's calls as a bad text, not as an error of ours", function()
        local t = P.boot(Harness)
        local text = t.ns.PresetText.Pack(look({ ring = "gem" }))
        local secret = Harness.secret("x")
        for _, name in ipairs({ "DecodeBase64", "DecompressString", "DeserializeCBOR" }) do
            for _, answer in ipairs({ "error", "nothing", 5, secret }) do
                t.session.world.encoding = { [name] = answer }
                local back, why = t.ns.PresetText.Unpack(text)
                assert(back == nil and why == "bad", name)
            end
        end
        t.session.world.encoding = { DecompressString = string.rep("x", 32001) }
        assert.is_nil((t.ns.PresetText.Unpack(text)))
        t.session.world.encoding = { DeserializeCBOR = { set = { ring = secret } } }
        assert.is_nil((t.ns.PresetText.Unpack(text)))
        assert.equals("", errors(t))
    end)

    it("is not offered where the game cannot pack", function()
        local t = P.boot(Harness, {
            before = function(_, session)
                session.env.C_EncodingUtil = nil
            end,
        })
        assert.equals(false, t.ns.PresetText.ready)
        assert.is_nil(t.ns.PresetText.Pack(look({})))
        assert.is_nil((t.ns.PresetText.Unpack("!LUSTRE1!AAAA")))
        assert.truthy(t.ns.Presets.Save())
    end)
end)
