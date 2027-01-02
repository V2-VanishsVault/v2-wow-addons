-- The pack Lustre Postcards: its files as the game loads them, its list as Lustre's Packs.lua takes it, and its pictures.
-- scripts/flight-art.test.ts looks into the pictures themselves.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Postcards = dofile("tests/stubs/postcards.lua")

local function start(more)
    local session = Harness.new()
    local seen = {}
    session.env.geterrorhandler = function()
        return function(message)
            seen[#seen + 1] = message
        end
    end
    local dui = Daylight.install(session, { saved = { Lustre = {} } })
    Postcards.install(session, more)
    local ns = session:load("Lustre")
    dui.fake.login()
    return ns, seen, session
end

describe("Lustre Postcards", function()
    it("loads on demand, after Lustre, and only holds a list", function()
        assert.equals("1", Postcards.toc("LoadOnDemand"))
        assert.equals("Lustre", Postcards.toc("Dependencies"))
        assert.equals("1", Postcards.toc("AllowAddOnTableAccess"))
        assert.equals("postcards", Postcards.toc("X-Lustre-Pack"))
        local ns, made = Postcards.files()
        assert.equals(tostring(ns.api), Postcards.toc("X-Lustre-Pack-Api"))
        assert.equals("postcards", ns.kind)
        assert.equals("Interface\\AddOns\\LustrePostcards\\Textures\\", ns.folder)
        assert.equals(ns, made.LustrePostcardsPack)
        made.LustrePostcardsPack = nil
        assert.is_nil(next(made)) -- no other global
    end)

    it("is taken whole by Lustre, each place once, with a picture of the right form", function()
        local ns, seen = start()
        local designs = Postcards.files().designs
        assert.equals(58, #designs)
        assert.is_true(ns.Packs.Load("postcards"))
        assert.same({}, seen)
        local have = {}
        for _, design in ipairs(designs) do
            assert.is_nil(have[design.id], "twice: " .. design.id)
            have[design.id] = true
            local art = assert(ns.FlightPlaces.Art(ns.FlightPlaces.Find(design.id)), design.id)
            assert.equals("Interface\\AddOns\\LustrePostcards\\Textures\\" .. design.id .. ".blp", art)
            local bytes = Postcards.read(Postcards.DIR .. "Textures/" .. design.id .. ".blp")
            assert.equals("BLP2", string.sub(bytes, 1, 4))
            -- Width 1024 and height 512, as the head of the file has them: four bytes each, the smallest first.
            assert.equals("\0\4\0\0\0\2\0\0", string.sub(bytes, 13, 20))
        end
    end)

    it("gives the number of its places in the .toc and in Lustre's words", function()
        local count = tostring(#Postcards.files().designs)
        assert.matches(" " .. count .. " ", Postcards.toc("Notes"))
        assert.matches(" " .. count .. " flight points", Postcards.read("addons/Lustre/Flights/Page.lua"))
    end)

    it("is found by its global when the game gives no tables", function()
        local ns, seen, session = start({
            onLoad = function()
                return {}
            end,
        })
        session.env.LustrePostcardsPack = Postcards.files()
        assert.is_true(ns.Packs.Load("postcards"))
        assert.same({}, seen)
    end)
end)
