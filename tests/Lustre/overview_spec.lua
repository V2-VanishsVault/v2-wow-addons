-- Overview.lua, the page with our mascot (ADR-0128): the same code runs in Guide Tandem, and its first half in
-- Lightning Bug. How it looks is only to be seen in game.
local Daylight = dofile("tests/stubs/daylightui.lua")

-- Loads Lustre and builds the page's one row on a card of this width.
local Checks = dofile("tests/lib/welcome_checks.lua")

local function open(width)
    local session = Harness.new({ skipFiles = { "/Animations/" } })
    local dui = Daylight.install(session)
    local events = Checks.events(session)
    local ns = session:load("Lustre")
    events.loaded("Lustre")
    dui.fake.login()
    local page = dui.fake.modules.Lustre.options.pages[1]
    local item = page.groups[1].items[1]
    local card = session.env.CreateFrame("Frame", nil, session.env.UIParent)
    card:SetSize(width, 30)
    local row = session.env.CreateFrame("Frame", nil, card)
    row:SetSize(width, 30)
    local texts, pictures, cells = #dui.fake.texts, {}, {}
    local create = session.env.CreateFrame
    session.env.CreateFrame = function(...)
        local frame = create(...)
        if (...) == "Button" then
            cells[#cells + 1] = frame
        end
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
        cells = cells,
        session = session,
    }
end

local function filesOf(it)
    local files = {}
    for _, picture in ipairs(it.pictures) do
        files[#files + 1] = picture:GetTexture() -- a cell's ground is a color
    end
    return files
end

describe("the Overview page", function()
    it("is the first page, with one card and the buttons of the shared window", function()
        local it = open(800)
        assert.equals("overview", it.page.id)
        assert.equals("Overview", it.page.label)
        assert.equals(2, #it.page.groups)
        assert.equals(3, #it.page.groups[2].items)
        assert.equals(1, #it.page.groups[1].items)
        assert.equals("custom", it.item.type)
        assert.equals(nil, it.item.key)
    end)

    it("shows the mascot, and every word of the text", function()
        local it = open(800)
        local Overview = it.ns.Overview
        local files = filesOf(it)
        assert.are.same({ "Interface\\AddOns\\Lustre\\Media\\mascot.png" }, files)
        local want = { Overview.headline, Overview.line, Overview.needs }
        for _, feature in ipairs(Overview.features) do
            want[#want + 1] = feature.title
        end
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
        assert.is_true(x > it.pictures[1]:GetWidth() and y <= 0)
        it.card:SetWidth(320)
        it.row:SetWidth(320)
        local tall = it.item.height(it.row)
        _, _, _, x, y = it.texts[1]:GetPoint(1)
        assert.is_true(x == 0 and y < -it.pictures[1]:GetHeight())
        assert.is_true(tall > it.pictures[1]:GetHeight() + #it.texts * 12)
        -- One cell below the other there.
        assert.equals(select(4, it.cells[#it.cells - 1]:GetPoint(1)), select(4, it.cells[#it.cells]:GetPoint(1)))
        assert.is_true(Overview.width > 0)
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

    it("has three cells side by side, inside the page, and a click on one opens its page at its row", function()
        local it = open(800)
        local features, high = it.ns.Overview.features, it.item.height(it.row)
        local cells = {}
        for i = #it.cells - #features + 1, #it.cells do
            cells[#cells + 1] = it.cells[i]
        end
        for i, cell in ipairs(cells) do
            local _, _, _, x, y = cell:GetPoint(1)
            assert.is_true(x >= 0 and x + cell:GetWidth() <= 800.01 and cell:GetHeight() - y <= high)
            local _, _, _, x0, y0 = cells[i - (i - 1) % 3]:GetPoint(1)
            assert.equals(y0, y)
            assert.is_true((i - 1) % 3 == 0 or x > x0)
            cell:Click("LeftButton")
            assert.equals(features[i].page, it.dui.fake.opened.page)
            assert.equals(features[i].key, it.dui.fake.opened.setting)
        end
        assert.are.same({}, it.session:errors())
    end)

    it("starts the tour", function()
        local it = open(800)
        local lib = it.session.env.LibStub("V2Welcome-1.0")
        local asked
        lib.Open = function(...)
            asked = { ... }
        end
        for _, button in ipairs(it.dui.fake.buttons) do
            if button.text:GetText() == "Start the tour" then
                button:Click("LeftButton")
            end
        end
        assert.are.same({ "Lustre", "tour" }, asked)
    end)

    it("has a row for every stop of the tour to light up", function()
        local it, pages = open(800), {}
        for _, page in ipairs(it.dui.fake.modules.Lustre.options.pages) do
            pages["Lustre." .. page.id] = page
        end
        Checks.stops(assert, it.ns.WelcomeWords, pages, it.dui.fake.groups)
    end)

    it("leaves Lustre's other pages alone when its file did not load", function()
        local session = Harness.new({ skipFiles = { "/Animations/", "/Overview%.lua$" } })
        local dui = Daylight.install(session)
        session:load("Lustre")
        dui.fake.login()
        local pages = dui.fake.modules.Lustre.options.pages
        assert.equals(17, #pages)
        assert.equals("arrows", pages[1].id)
    end)
end)
