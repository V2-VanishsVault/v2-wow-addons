-- No words on Lustre's options pages lie on others. Every page is opened with all of Lustre there, in the narrowest
-- useful window, the usual one and a wide one, and each row's name is held against what stands behind it. Then the
-- length of every name, hidden rows too: a name that fits needs no luck with the state of the page.
local Daylight = dofile("tests/stubs/daylightui.lua")
local Pages = dofile("tests/stubs/pages.lua")
local Nav = dofile("tests/stubs/navarrows.lua")

local WIDTHS = { 500, 640, 798, 1400 } -- 798 = the page in DaylightUI's window as it comes

local LONGEST = 48 -- letters: what fits beside a dropdown of 230 on a page of 640, and in two lines of a column of 380

local function boot()
    local session = Harness.new()
    local dui = Daylight.install(session)
    local ns = session:load("Lustre")
    return session, dui, ns
end

-- { left, right, top } of a text (long = its words' width) or a control that hangs on the row's frame by one point, or
-- nil.
local function span(region, long, host, width)
    if not region:IsShown() or region:GetNumPoints() ~= 1 then
        return nil
    end
    local point, to, _, x, y = region:GetPoint(1)
    if to ~= host then
        return nil
    end
    local size = long or region:GetWidth()
    if point == "LEFT" or point == "TOPLEFT" then
        return { x, x + size, point == "LEFT" and "middle" or y }
    elseif point == "RIGHT" or point == "TOPRIGHT" then
        return { width + x - size, width + x, point == "RIGHT" and "middle" or y }
    end
end

local function collisions(row, width, found)
    local spans = {}
    for _, text in ipairs(row.host.testTexts) do
        if text:GetWidth() == 0 then -- one with a width of its own wraps or is cut there
            spans[#spans + 1] = span(text, text:GetUnboundedStringWidth(), row.host, width)
        end
    end
    for _, kid in ipairs(row.host.testKids) do
        spans[#spans + 1] = span(kid, nil, row.host, width)
    end
    for i, a in ipairs(spans) do
        for k = i + 1, #spans do
            local b = spans[k]
            if a[3] == b[3] and a[1] < b[2] and b[1] < a[2] then
                found[#found + 1] = row.label .. " at " .. width
            end
        end
    end
end

describe("the words on Lustre's pages", function()
    it("never lie on each other, at any width of the window", function()
        local _, dui = boot()
        local ids = {}
        for _, page in ipairs(dui.fake.modules.Lustre.options.pages) do
            if page.sample then
                ids[#ids + 1] = "Lustre." .. page.id
            end
        end
        assert.is_true(#ids >= 10)
        for _, id in ipairs(ids) do
            local session, fresh = boot()
            local page = Pages.open(session, fresh, id)
            for _, width in ipairs(WIDTHS) do
                page.resize(width, 204)
                page.refresh()
                local found = {}
                for _, row in ipairs(page.rows) do
                    if row.host and row.frame:IsShown() then
                        collisions(row, width, found)
                    end
                end
                assert.equals("", table.concat(found, "; "), id)
            end
        end
    end)

    -- The two pages that are about one place at a time, with each place and what it offers.
    local function eachWidth(page, name)
        local found = {}
        for _, width in ipairs(WIDTHS) do
            page.resize(width, 204)
            page.refresh()
            for _, row in ipairs(page.rows) do
                if row.host and row.frame:IsShown() then
                    collisions(row, width, found)
                end
            end
        end
        assert.equals("", table.concat(found, "; "), name)
    end

    it("never lie on each other on the Borders page, whatever it is about", function()
        local session = Harness.new()
        local dui = Daylight.install(session)
        dui.MEDIA = "Daylight\\"
        dui.fake.addScope("Buffs", { settings = { borderPx = 0 } })
        local ns = session:load("Lustre")
        dui.fake.login()
        local page, seen = Pages.open(session, dui, "Lustre.borders"), {}
        for _, place in ipairs(ns.Borders.Places()) do
            ns.Set("borderPlace", place.id)
            seen[place.id] = true
            for _, style in ipairs(place.id ~= "all" and { "same", "jewel", "glass", "metal" } or { "" }) do
                if place.id ~= "all" then
                    ns.Set("borderFor." .. place.id .. ".style", style)
                end
                eachWidth(page, place.id .. " " .. style)
            end
        end
        assert.is_true(seen.buff)
    end)

    it("never lie on each other on the Arrows page, with each layout", function()
        local session = Harness.new()
        local dui = Daylight.install(session)
        Nav.polestar(session, dui)
        local ns = session:load("Lustre")
        dui.fake.login()
        local page = Pages.open(session, dui, "Lustre.arrows")
        ns.Set("arrows.polestar.own", true)
        for _, id in ipairs({ "all", "minimap", "polestar" }) do
            ns.Set("arrowPlace", id)
            for _, layout in ipairs({ "arrow", "ring", "pill" }) do
                ns.Set("arrows." .. (id == "polestar" and id or "all") .. ".layout", layout)
                eachWidth(page, id .. " " .. layout)
            end
        end
    end)

    it("have names that fit beside their controls", function()
        local _, dui = boot()
        local long, seen = {}, 0
        for _, entry in ipairs(dui.fake.groups) do
            for _, item in ipairs(string.match(entry.page, "^Lustre%.") and entry.group.items or {}) do
                if item.type ~= "text" and type(item.label) == "string" then
                    seen = seen + 1
                    if #item.label > LONGEST then
                        long[#long + 1] = entry.page .. ": " .. item.label
                    end
                end
            end
        end
        assert.is_true(seen > 100)
        assert.equals("", table.concat(long, "\n"))
    end)
end)

describe("Kit.SwitchRow", function()
    local WORDS = "Runs the colors the other way round"
    local function draw(label, width, at)
        local session, dui, ns = boot()
        local item = ns.PageKit.SwitchRow({
            label = label,
            at = at,
            state = function()
                return false, true, WORDS
            end,
        })
        local env = session.env
        local card = env.CreateFrame("Frame", nil, env.UIParent)
        card:SetSize(width, 30)
        local row = env.CreateFrame("Frame", nil, card)
        row:SetSize(width, 30)
        local texts = #dui.fake.texts
        item.build(row)
        item.update(row)
        return dui.fake.texts[texts + 1].text, dui.fake.texts[texts + 2].text, item.height(row)
    end

    it("lines the words up behind short names", function()
        for _, label in ipairs({ "Ring", "Invert gradient" }) do
            local _, note, height = draw(label, 798)
            assert.equals(130, (select(4, note:GetPoint(1))))
            assert.equals(30, height)
        end
        assert.equals(220, (select(4, select(2, draw("Ring", 798, 220)):GetPoint(1))))
    end)

    it("starts them behind a long name", function()
        local name, note, height = draw("Invert gradient around the cursor", 798)
        assert.equals(14 + name:GetUnboundedStringWidth() + 14, (select(4, note:GetPoint(1))))
        assert.equals(30, height)
    end)

    it("puts them below the name when they do not fit beside it", function()
        local name, note, height = draw("Invert gradient around the cursor", 420)
        assert.equals("TOPLEFT", (name:GetPoint(1)))
        local point, _, _, x, y = note:GetPoint(1)
        assert.equals("TOPLEFT/14/-25", point .. "/" .. x .. "/" .. y)
        assert.equals(44, height)
    end)
end)
