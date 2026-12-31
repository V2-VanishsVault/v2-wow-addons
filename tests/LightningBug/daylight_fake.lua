-- A small DaylightUI for Lightning Bug's window specs: our own code, written from the contracts in
-- its public API.md (API 1.18's window pieces). Nothing is copied from DaylightUI.
--
--   local Daylight = dofile("tests/LightningBug/daylight_fake.lua")
--   local dui = Daylight.install(session)      -- sets the global DaylightUI; opts.major, opts.minor
--
-- dui.API is what Lightning Bug sees. dui.calls counts the calls by name. dui.fail(name[, after])
-- makes API[name] raise from now on (after that many more good calls). dui.colors, dui.cards,
-- dui.accent, dui.font and dui.scale (Text scale) are the player's style: change them, then
-- dui.fire("StyleChanged"), which gives the texts their new font first, as DaylightUI does.
-- As in DaylightUI, an error in a listener goes to the game's error handler and stops there.
local Daylight = {}

-- API.Text's sizes at a text scale of 1.
local SIZES = { tiny = 10, small = 12, body = 13, head = 15, title = 18 }

function Daylight.install(session, opts)
    opts = opts or {}
    local env = session.env
    local dui = {
        calls = {},
        buttons = {},
        chips = {},
        texts = {},
        skins = {},
        scrolls = {},
        listeners = {},
        accent = { 0.6, 0.3, 0.9 },
        font = "Fonts\\DaylightTest.ttf",
        scale = 1,
        colors = {
            TITLE = { 1, 1, 1 },
            VALUE = { 0.98, 0.98, 0.98 },
            TEXT = { 0.9, 0.9, 0.85 },
            LABEL = { 0.7, 0.7, 0.6 },
            OFF = { 0.5, 0.5, 0.4 },
            GOOD = { 0.5, 0.8, 0.5 },
            WARN = { 0.9, 0.7, 0.3 },
            BAD = { 0.9, 0.3, 0.3 },
        },
        cards = { window = { 0.08, 0.08, 0.09, 1 }, card = { 0.11, 0.11, 0.12, 1 } },
    }
    local impl, budget = {}, {}

    -- Texts follow the font and the scale, and are as tall as their lines (the stub's are always 12):
    -- about 0.55 of the size per letter, in the 474 units the window's details have.
    local function applyFont(entry)
        entry.points = (SIZES[entry.size] or SIZES.body) * dui.scale
        entry.text:SetFont(dui.font, entry.points, "OUTLINE")
    end
    local function textHeight(entry)
        local lines = 0
        for line in string.gmatch((entry.text:GetText() or "") .. "\n", "(.-)\n") do
            lines = lines + math.max(1, math.ceil(#line * entry.points * 0.55 / 474))
        end
        return lines * entry.points
    end

    function impl.Skin(frame, skinOpts)
        dui.skins[#dui.skins + 1] = { frame = frame, opts = skinOpts }
        return env.CreateFrame("Frame", nil, frame)
    end
    function impl.Text(parent, size)
        local text = parent:CreateFontString(nil, "OVERLAY")
        local entry = { text = text, size = size }
        applyFont(entry)
        rawset(text, "GetStringHeight", function()
            return textHeight(entry)
        end)
        rawset(text, "GetUnboundedStringWidth", function()
            return #(text:GetText() or "") * entry.points * 0.55
        end)
        dui.texts[#dui.texts + 1] = entry
        return text
    end
    function impl.Button(parent, label, height)
        local button = env.CreateFrame("Button", nil, parent)
        button:SetHeight(height)
        button.text = button:CreateFontString(nil, "OVERLAY")
        button.text:SetFont(dui.font, 12, "OUTLINE")
        button.text:SetText(label)
        dui.buttons[label] = button
        return button
    end
    function impl.MainButton(button, on)
        button.main = on
        return true
    end
    -- A pill: SetOn(on) fills it, FitWidth() makes it as wide as its text.
    function impl.Chip(parent, label)
        local chip = env.CreateFrame("Button", nil, parent)
        chip:SetHeight(22)
        local text = chip:CreateFontString(nil, "OVERLAY")
        text:SetFont(dui.font, 12, "OUTLINE")
        text:SetText(label)
        chip.text = text
        function chip.SetOn(on)
            chip.on = on and true or nil
        end
        function chip.FitWidth()
            chip:SetWidth(text:GetStringWidth() + 20)
        end
        dui.chips[label] = chip
        return chip
    end
    function impl.Close(parent, onClick)
        local button = env.CreateFrame("Button", nil, parent)
        button:SetScript("OnClick", onClick)
        return button
    end
    function impl.Rule(parent)
        return parent:CreateTexture(nil, "ARTWORK")
    end
    function impl.Light(texture, on)
        texture:SetShown(on == true)
    end
    function impl.PaintAccent(texture, alpha)
        texture:SetVertexColor(dui.accent[1], dui.accent[2], dui.accent[3], alpha)
        return true
    end
    -- The pill, without the glide: a notch moves at once, inside the range.
    function impl.Scroll(target, scrollOpts)
        local bar = env.CreateFrame("Frame", nil, target:GetParent())
        bar.opts = scrollOpts
        function bar.Wheel(delta)
            local at, max
            if scrollOpts.read then
                at, max = scrollOpts.read()
            else
                at, max = target:GetVerticalScroll(), target:GetVerticalScrollRange()
            end
            local value = math.max(0, math.min(max, at - delta * scrollOpts.step))
            if scrollOpts.write then
                scrollOpts.write(value)
            else
                target:SetVerticalScroll(value)
            end
        end
        dui.scrolls[#dui.scrolls + 1] = bar
        return bar
    end
    function impl.Colors()
        return env.CopyTable(dui.colors)
    end
    function impl.CardColors()
        return env.CopyTable(dui.cards)
    end
    function impl.Font()
        return dui.font
    end
    function impl.On(event, fn, owner)
        local handle = { event = event, fn = fn, owner = owner }
        dui.listeners[#dui.listeners + 1] = handle
        return handle
    end
    -- Would put the name on DaylightUI's side; Lightning Bug must not need it.
    function impl.For()
        error("Lightning Bug asked for a plugin view", 0)
    end

    dui.API = { major = opts.major or 1, minor = opts.minor or 18, LINE = 2 }
    for name, fn in pairs(impl) do
        dui.API[name] = function(...)
            dui.calls[name] = (dui.calls[name] or 0) + 1
            if budget[name] then
                if budget[name] <= 0 then
                    error("test failure in " .. name, 0)
                end
                budget[name] = budget[name] - 1
            end
            return fn(...)
        end
    end

    function dui.fail(name, after)
        budget[name] = after or 0
    end
    function dui.total()
        local n = 0
        for _, count in pairs(dui.calls) do
            n = n + count
        end
        return n
    end
    function dui.fire(event)
        if event == "StyleChanged" then
            for _, entry in ipairs(dui.texts) do
                applyFont(entry)
            end
        end
        for _, handle in ipairs(dui.listeners) do
            if handle.event == event then
                local ok, err = pcall(handle.fn)
                if not ok then
                    env.geterrorhandler()(handle.owner .. ": " .. tostring(err))
                end
            end
        end
    end

    env.DaylightUI = { API = dui.API }
    return dui
end

return Daylight
