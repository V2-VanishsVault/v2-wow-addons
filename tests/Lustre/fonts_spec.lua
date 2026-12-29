-- Lustre's Fonts.lua: every font of the catalog reaches LibSharedMedia as "Lustre <Family>", on clients
-- whose language it can write.
local Daylight = dofile("tests/stubs/daylightui.lua")
local CORE = { skipFiles = { "/Animations/", "/Swatches%.lua$" } }
local PREFIX = "Interface\\AddOns\\Lustre\\Fonts\\"

local function boot(locale)
    local session = Harness.new(CORE)
    session.world.locale = locale
    Daylight.install(session)
    local ns = session:load("Lustre")
    local ours = {}
    for name, path in pairs(session.env.LibStub("LibSharedMedia-3.0"):HashTable("font")) do
        if string.find(name, "^Lustre ") then
            ours[name] = path
        end
    end
    return ns, ours
end

local function count(tbl)
    local n = 0
    for _ in pairs(tbl) do
        n = n + 1
    end
    return n
end

describe("Lustre fonts", function()
    it("registers every font of the catalog, each with a file that is there", function()
        local ns, ours = boot()
        assert.equals(34, #ns.FontCatalog)
        assert.equals(#ns.FontCatalog, count(ours))
        for _, font in ipairs(ns.FontCatalog) do
            assert.equals(PREFIX .. font.file, ours[font.name])
            local file = io.open("addons/Lustre/Fonts/" .. string.gsub(font.file, "\\", "/"), "rb")
            assert.is_true(file ~= nil, font.file)
            file:close()
        end
    end)

    it("offers a Russian client only the fonts with Russian letters", function()
        local ns, ours = boot("ruRU")
        local expected = 0
        for _, font in ipairs(ns.FontCatalog) do
            expected = expected + (font.cyrillic and 1 or 0)
            assert.equals(font.cyrillic, ours[font.name] ~= nil, font.name)
        end
        assert.is_true(expected > 0)
    end)

    it("offers none to a Korean or Chinese client", function()
        for _, locale in ipairs({ "koKR", "zhCN", "zhTW" }) do
            local _, ours = boot(locale)
            assert.equals(0, count(ours), locale)
        end
    end)
end)
