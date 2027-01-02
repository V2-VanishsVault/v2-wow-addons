-- What the three plugins of DaylightUI have in common in the window for the welcome, the news and the overlaps: its
-- look, made with DaylightUI's API, and the parts of an offer that are the same. Welcome/Window.lua says what an offer
-- is. Lightning Bug has its own, because it also works without DaylightUI.
local ADDON, ns = ...

if not ns.me then
    return
end

local API = ns.API
local HIGH, PAD = 24, 12

-- A new kit for one window. Texts get their colors in Paint, because the player may pick other ones.
local function newKit()
    local kit, texts, cards = {}, {}, {}

    function kit.Skin(frame)
        API.Skin(frame, { window = true })
    end
    function kit.Text(parent, size, color)
        local text = API.Text(parent, size, "LEFT")
        texts[#texts + 1] = { text = text, color = color }
        return text
    end
    function kit.Card(frame)
        local back = frame:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints(frame)
        cards[#cards + 1] = back
    end
    function kit.Rule(parent)
        return API.Rule(parent)
    end
    function kit.Label(button, words)
        button.text:SetText(words)
        local wide = button.text:GetStringWidth()
        if issecretvalue(wide) or type(wide) ~= "number" then
            wide = 100
        end
        button:SetWidth(math.max(76, math.ceil(wide) + 2 * PAD))
    end
    function kit.Button(parent, words, onClick, main)
        local button = API.Button(parent, words, HIGH)
        kit.Label(button, words)
        button:SetScript("OnClick", onClick)
        if main then
            API.MainButton(button, true)
        end
        return button
    end
    function kit.Switch(parent, onClick)
        local button = API.Switch(parent)
        button:SetScript("OnClick", onClick)
        return { button = button, Set = button.SetOn }
    end
    function kit.Choice(parent, words, onClick)
        local button = API.Chip(parent, words)
        button:SetScript("OnClick", onClick)
        return {
            button = button,
            Set = button.SetOn,
            Label = function(label)
                button.text:SetText(label)
                button.FitWidth()
            end,
        }
    end
    function kit.Close(parent, onClick)
        return API.Close(parent, onClick, 20)
    end
    function kit.Paint()
        local colors, card = API.Colors(), API.CardColors().card
        for _, one in ipairs(texts) do
            local c = colors[one.color]
            one.text:SetTextColor(c[1], c[2], c[3], 1)
        end
        for _, back in ipairs(cards) do
            back:SetColorTexture(card[1], card[2], card[3], card[4] or 1)
        end
    end
    return kit
end

--- An offer with everything that the three have in common. saved = the name of its saved table.
function ns.WelcomeBase(saved)
    local about = ns.Overview
    return {
        form = 1,
        id = ADDON,
        title = ns.TITLE or about.title,
        icon = "Interface\\AddOns\\" .. ADDON .. "\\Media\\icon.png",
        mascot = { file = about.mascot, right = about.right, width = about.width, height = about.height },
        words = ns.WelcomeWords,
        Try = ns.Try,
        Say = ns.Say,
        Kit = newKit,
        -- The game gives us a saved table only after our last file, so these never run at file scope.
        Saved = function()
            return _G[saved]
        end,
        Save = function(db)
            _G[saved] = db
        end,
        Get = ns.Get,
        Set = ns.Set,
        Open = function(page, key)
            return API.OpenOptions(page, key)
        end,
        Away = function()
            return API.IsOptionsShown()
        end,
        -- The options go away by themselves while the player moves frames, and come back after it.
        Stage = function()
            if API.IsOptionsShown() then -- also while frames are unlocked, when the player opens them then
                return _G.DaylightUIOptions
            end
            if API.IsUnlocked() then
                return false
            end
            return nil
        end,
        Busy = function()
            return API.IsSetupShown() and "setup" or API.IsOptionsShown() and "options" or nil
        end,
    }
end

--- /dui <word>: with tour, news or overlaps after it the window opens, else open() runs.
function ns.WelcomeCommand(rest, open)
    local what = type(rest) == "string" and string.lower(string.match(rest, "^%s*(%a*)")) or ""
    local lib = LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
    if not (lib and lib.Open and lib.Open(ADDON, what)) then
        open()
    end
end
