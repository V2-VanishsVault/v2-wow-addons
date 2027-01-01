-- Overview.lua, the page with our mascot (ADR-0128): the same code runs in Guide Tandem, and its first half in
-- Lightning Bug. How it looks is only to be seen in game.
local Daylight = dofile("tests/stubs/daylightui.lua")

-- Loads Lustre and builds the page's one row on a card of this width.
local function open(width)
    local session = Harness.new({ skipFiles = { "/Animations/" } })
    local dui = Daylight.install(session)
    local ns = session:load("Lustre")
    dui.fake.login()
    local page = dui.fake.modules.Lustre.options.pages[1]
    local item = page.groups[1].items[1]
    local card = session.env.CreateFrame("Frame", nil, session.env.UIParent)
    card:SetSize(width, 30)
    local row = session.env.CreateFrame("Frame", nil, card)
    row:SetSize(width, 30)
    local texts, pictures = #dui.fake.texts, {}
    local create = session.env.CreateFrame
    session.env.CreateFrame = function(...)
        local frame = create(...)
        local make = frame.CreateTexture
        frame.CreateTexture = function(...)
            pictures[#pictures + 1] = make(...)
            return pictures[#pictures]
        end
        return frame
    end
    item.build(row)
    session.env.CreateFrame = create
    item.update(row)
    local out = {}
    for i = texts + 1, #dui.fake.texts do
        out[#out + 1] = dui.fake.texts[i].text
    end
    return {
        ns = ns,
        dui = dui,
        page = page,
        item = item,
        card = card,
        row = row,
        texts = out,
        pictures = pictures,
        session = session,
    }
end

describe("the Overview page", function()
    it("is the first page, with one card and the buttons of the shared window", function()
        local it = open(800)
        assert.equals("overview", it.page.id)
        assert.equals("Overview", it.page.label)
        assert.equals(2, #it.page.groups)
        assert.equals(4, #it.page.groups[2].items)
        assert.equals(1, #it.page.groups[1].items)
        assert.equals("custom", it.item.type)
        assert.equals(nil, it.item.key)
    end)

    it("shows the mascot as its only picture, and every word of the text", function()
        local it = open(800)
        local Overview = it.ns.Overview
        assert.equals(1, #it.pictures)
        assert.equals("Interface\\AddOns\\Lustre\\Media\\mascot.png", it.pictures[1]:GetTexture())
        local want = { Overview.headline, Overview.line }
        for _, feature in ipairs(Overview.features) do
            want[#want + 1], want[#want + 2] = feature.title, feature.text
        end
        want[#want + 1] = Overview.needs
        local got = {}
        for i, text in ipairs(it.texts) do
            got[i] = text:GetText()
        end
        assert.are.same(want, got)
    end)

    it("puts the words beside the mascot, and below him on a narrow card", function()
        local it = open(800)
        local Overview = it.ns.Overview
        local _, _, _, x, y = it.texts[1]:GetPoint(1)
        assert.is_true(x > Overview.width and y == 0)
        it.card:SetWidth(320)
        it.row:SetWidth(320)
        local tall = it.item.height(it.row)
        _, _, _, x, y = it.texts[1]:GetPoint(1)
        assert.is_true(x == 0 and y < -Overview.height)
        assert.is_true(tall > Overview.height + #it.texts * 12)
    end)

    it("gives each text its words again once its width is set, before it is measured", function()
        local it = open(800)
        local order, text = {}, it.texts[4]
        for _, name in ipairs({ "SetWidth", "SetText", "GetStringHeight" }) do
            local real = text[name]
            text[name] = function(...)
                order[#order + 1] = name
                return real(...)
            end
        end
        it.item.update(it.row)
        assert.are.same({ "SetWidth", "SetText", "GetStringHeight" }, order)
    end)

    it("takes no script of DaylightUI's row", function()
        local it = open(800)
        assert.equals(nil, it.row:GetScript("OnSizeChanged"))
    end)

    it("is as tall as the mascot at least, and each text starts below the one before it", function()
        local it = open(800)
        assert.is_true(it.item.height(it.row) >= it.ns.Overview.height)
        local last = 1
        for _, text in ipairs(it.texts) do
            local _, _, _, _, y = text:GetPoint(1)
            assert.is_true(y < last)
            last = y
        end
    end)

    it("leaves Lustre's other pages alone when its file did not load", function()
        local session = Harness.new({ skipFiles = { "/Animations/", "/Overview%.lua$" } })
        local dui = Daylight.install(session)
        session:load("Lustre")
        dui.fake.login()
        local pages = dui.fake.modules.Lustre.options.pages
        assert.equals(17, #pages)
        assert.equals("presets", pages[1].id)
    end)
end)
