-- Drives one of Lustre's options pages as DaylightUI's options window does: every custom row is built once, on
-- a card of a width, and updated on each refresh, hidden rows too. Then the live example above the page is drawn, as
-- DaylightUI's strip does: 20 narrower than the page, with a room of 120 to 220, hidden when it takes no height. Our
-- own code; how it looks is only to be seen in game. Use: local page = dofile("tests/stubs/pages.lua").open(session, dui, "Lustre.borders")
--
--   page.shown() = the labels of the rows on the page now, in order
--   page.tiles(label) = the names of that row's tiles; page.checked(label) = the one with the checkmark
--   page.click(label, tile) clicks a tile, or without a name the row's switch or button (row.control)
--   page.title(), page.now(), page.why() = what the example is about, its words and its line (nil when none);
--     page.fix() = the button of the line
--   page.sample = { frame, Refresh, hint } as the page gave it; page.strip = the frame it is on; page.tall = its height
--   page.stage = the frame of the example's pictures; page.resize(width, room) = the window has another size
--   page.close(), page.reopen() = the window closes, with all that is in it, and opens again
--   page.made = how many frames there are; page.built = how many there were before the first refresh
--   page.files(frame) = the files of every texture shown in it
--   page.colors(frame, file) = the colors of the textures shown in it whose file has this in its name (nil: of
--     those without a file), each as page.key(first, last) writes it: bottom to top, or left to right
--   page.turned(frame, file) = how many of those are drawn the other way round
local Pages = {}

function Pages.open(session, dui, id, width)
    local env, page = session.env, { rows = {}, made = 0 }
    width = width or 800
    local create = env.CreateFrame
    env.CreateFrame = function(kind, name, parent, ...)
        local frame = create(kind, name, parent, ...)
        page.made = page.made + 1
        frame.testKids, frame.testTexts, frame.testTextures = {}, {}, {}
        for method, list in pairs({ CreateFontString = frame.testTexts, CreateTexture = frame.testTextures }) do
            local make = frame[method]
            frame[method] = function(...)
                list[#list + 1] = make(...)
                return list[#list]
            end
        end
        if parent and parent.testKids then
            table.insert(parent.testKids, frame)
        end
        return frame
    end
    for _, entry in ipairs(dui.fake.groups) do
        for _, item in ipairs(entry.page == id and entry.group.items or {}) do
            local row = { item = item, label = item.label }
            page.rows[#page.rows + 1] = row
            if item.type == "custom" then
                local card = env.CreateFrame("Frame", nil, env.UIParent)
                card:SetSize(width, 30)
                row.frame = env.CreateFrame("Frame", nil, card)
                row.frame:SetSize(width, 30)
                local texts, buttons, switches = #dui.fake.texts, #dui.fake.buttons, #dui.fake.switches
                item.build(row.frame)
                row.texts = {}
                for i = texts + 1, #dui.fake.texts do
                    row.texts[#row.texts + 1] = dui.fake.texts[i].text
                end
                row.host = row.frame.testKids[1]
                row.control = dui.fake.buttons[buttons + 1] or dui.fake.switches[switches + 1]
            end
        end
    end
    local module, pageId = string.match(id, "^([^.]+)%.(.+)$")
    for _, own in ipairs(dui.fake.modules[module].options.pages) do
        if own.id == pageId then
            page.strip = env.CreateFrame("Frame", nil, env.UIParent)
            local texts, buttons = #dui.fake.texts, #dui.fake.buttons
            page.sample = assert(own.sample(page.strip), "the page has no example")
            local last = #dui.fake.texts -- its own three texts come after those of the pictures
            assert(last - texts >= 3 and #dui.fake.buttons > buttons)
            page.titleText, page.nowText, page.whyText =
                dui.fake.texts[last - 2].text, dui.fake.texts[last - 1].text, dui.fake.texts[last].text
            page.fixButton = dui.fake.buttons[#dui.fake.buttons]
            page.stage = page.sample.frame.testKids[1]
        end
    end
    local room = 204 -- a window of 680, DaylightUI's usual size
    page.built = page.made

    local function hidden(row)
        return row.item.hidden ~= nil and row.item.hidden() == true
    end
    function page.refresh()
        for _, row in ipairs(page.rows) do
            if row.frame then
                row.frame:SetShown(not hidden(row))
                row.item.update(row.frame)
                assert(type(row.item.height(row.frame)) == "number")
            end
        end
        page.tall = page.sample.Refresh(width - 20, room)
        assert(type(page.tall) == "number")
        page.strip:SetShown(page.tall > 0)
    end
    function page.resize(newWidth, newRoom)
        width, room = newWidth, newRoom
        for _, row in ipairs(page.rows) do
            if row.frame then
                row.frame:GetParent():SetWidth(width)
                row.frame:SetWidth(width)
            end
        end
        page.refresh()
    end
    local function show(on)
        page.strip:SetShown(on)
        for _, row in ipairs(page.rows) do
            if row.frame then
                row.frame:GetParent():SetShown(on)
            end
        end
    end
    function page.close()
        show(false)
    end
    function page.reopen()
        show(true)
        page.refresh()
    end
    function page.row(label)
        for _, row in ipairs(page.rows) do
            if row.label == label and not hidden(row) then
                return row
            end
        end
    end
    function page.shown()
        local out = {}
        for _, row in ipairs(page.rows) do
            if not hidden(row) then
                out[#out + 1] = row.label
            end
        end
        return out
    end
    local function buttons(label)
        local row = assert(page.row(label), "no row " .. label)
        local out = {}
        for _, kid in ipairs(row.host.testKids) do
            if kid:IsShown() then
                out[#out + 1] = kid
            end
        end
        return out
    end
    -- A tile is a button with a name and a check, the first two regions its row made for it.
    local function tiles(label)
        page.refresh()
        local out = {}
        for _, button in ipairs(buttons(label)) do
            local words, check = button.testTexts[1], nil
            for _, texture in ipairs(button.testTextures) do
                if texture:GetAtlas() == "common-icon-checkmark" then
                    check = texture
                end
            end
            if check then
                out[#out + 1] = { button = button, name = words:GetText(), checked = check:IsShown() }
            end
        end
        return out
    end
    function page.tiles(label)
        local out = {}
        for i, tile in ipairs(tiles(label)) do
            out[i] = tile.name
        end
        return out
    end
    function page.tile(label, name)
        for _, tile in ipairs(tiles(label)) do
            if tile.name == name then
                return tile.button
            end
        end
    end
    function page.checked(label)
        local out
        for _, tile in ipairs(tiles(label)) do
            if tile.checked then
                assert(out == nil, "two checkmarks in " .. label)
                out = tile.name
            end
        end
        return out
    end
    function page.click(label, name)
        local row = assert(page.row(label), "no row " .. label)
        if name then
            session:script(assert(page.tile(label, name), "no tile " .. name), "OnClick")
        elseif row.item.type == "button" then
            assert(not (row.item.disabled and row.item.disabled()), label .. " is grayed out")
            row.item.func()
        else
            session:script(row.control, "OnClick")
        end
        page.refresh()
    end
    function page.title()
        page.refresh()
        return page.titleText:GetText()
    end
    function page.now()
        page.refresh()
        return page.nowText:GetText()
    end
    function page.why()
        page.refresh()
        return page.whyText:IsShown() and page.whyText:GetText() or nil
    end
    function page.fix()
        assert(page.why() and page.fixButton:IsShown(), "no button beside the line")
        session:script(page.fixButton, "OnClick")
        page.refresh()
    end
    function page.files(frame, out)
        out = out or {}
        for _, texture in ipairs(frame.testTextures or {}) do
            if texture:IsShown() and texture:GetTexture() then
                out[#out + 1] = tostring(texture:GetTexture())
            end
        end
        for _, kid in ipairs(frame.testKids or {}) do
            if kid:IsShown() then
                page.files(kid, out)
            end
        end
        return table.concat(out, "\n")
    end
    local function each(frame, file, visit)
        for _, texture in ipairs(frame.testTextures or {}) do
            local name = texture:GetTexture()
            local match = file and name and string.find(tostring(name), file, 1, true)
            if texture:IsShown() and texture:GetAlpha() > 0 and (match or not file and not name) then
                visit(texture)
            end
        end
        for _, kid in ipairs(frame.testKids or {}) do
            if kid:IsShown() then
                each(kid, file, visit)
            end
        end
    end
    function page.key(first, last)
        last = last or first
        return string.format("%.3f,%.3f,%.3f>%.3f,%.3f,%.3f", first[1], first[2], first[3], last[1], last[2], last[3])
    end
    function page.colors(frame, file)
        local out = {}
        each(frame, file, function(texture)
            local sweep = texture._gradient
            local one = not texture:GetTexture() and not sweep and texture._color or { texture:GetVertexColor() }
            out[#out + 1] = sweep and page.key(sweep[2], sweep[3]) or page.key(one)
        end)
        return table.concat(out, "\n")
    end
    function page.turned(frame, file)
        local count = 0
        each(frame, file, function(texture)
            local coord = texture._texCoord
            count = count + (coord and coord[1] == 1 and coord[2] == 0 and 1 or 0)
        end)
        return count
    end
    page.refresh()
    return page
end

return Pages
