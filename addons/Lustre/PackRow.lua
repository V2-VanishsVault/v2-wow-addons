-- What an options page says about a pack (Packs.lua, docs/plan/lustre-packs.md): how to get it, switch it on or try
-- again. And how a page asks for it.
--
--   ns.PackRow(o)          a row, seen only while the pack is not there. o = { kind, title = of the row, search,
--                          what = what is in the pack, one sentence, hidden() = the page's own reason to hide it }
--   ns.AskForPack(kind)    loads a pack that is ready, a moment later: call it while a page is drawn. The page listens
--                          with Packs.OnLoaded; it is drawn again here when the pack did not load
local _, ns = ...
if not ns.me or not ns.PageKit then
    return
end

local API, Kit, Packs = ns.API, ns.PageKit, ns.Packs

local asked = {}
function ns.AskForPack(kind)
    if asked[kind] or Packs.State(kind) ~= "ready" then
        return
    end
    asked[kind] = true
    C_Timer.After(0, function()
        asked[kind] = nil
        Packs.Load(kind)
        -- Still "ready": it waits for the end of a fight. Drawing the page again would only ask again, without end.
        if Packs.State(kind) ~= "ready" then
            Kit.Refresh()
        end
    end)
end

-- The link to copy: selected as it opens, and whatever is typed gives way to it again. AddOns may not open a browser.
local function linkBox(host)
    local box = API.Input(host, {})
    box:SetHeight(26)
    box:HookScript("OnTextChanged", function(self, byPlayer)
        if byPlayer then
            self:SetText(Packs.LINK)
            self:HighlightText()
        end
    end)
    box:HookScript("OnEditFocusGained", function(self)
        self:HighlightText()
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    return box
end

function ns.PackRow(o)
    local kind, pack = o.kind, Packs.About(o.kind)
    local linkOpen = false
    local copy = "Press %s+C to copy the link, then open it in your browser."
        .. (pack.out and " Restart the game after you install it." or "")

    -- The words of the row, and its button: text, button, click. nil: no row.
    local function packWords()
        local state, why = Packs.State(kind)
        if state == "missing" then
            local text = o.what .. " "
            if pack.out then
                text = text .. pack.title .. " is an AddOn of its own. You can use Lustre without it."
            else
                text = text
                    .. pack.title
                    .. " will be an AddOn of its own. It is not out yet. Once it is, the link leads to it."
            end
            return text,
                linkOpen and "Hide link" or "Show link",
                function()
                    linkOpen = not linkOpen
                end
        elseif state == "off" then
            return pack.title .. " is installed but switched off.",
                "Switch on",
                function()
                    Packs.SwitchOn(kind)
                end
        elseif state == "newer" then
            return pack.title .. " needs a newer Lustre. Your version of Lustre cannot read it."
        elseif state == "older" then
            return "This Lustre needs a newer " .. pack.title .. "."
        elseif state == "error" then
            return pack.title
                .. " could not be loaded. "
                .. (why and why .. " " or "")
                .. "If it stays so, type /reload.",
                "Try again",
                function()
                    Packs.Retry(kind)
                end
        end
    end

    return Kit.Row(o.title, o.search .. " pack download link " .. string.lower(pack.title), function(view, host)
        Kit.Line(host)
        local head = Kit.Text(host, "body", "TITLE")
        head:SetPoint("TOPLEFT", host, "TOPLEFT", Kit.PAD, -8)
        head:SetText(o.title)
        local words = Kit.Text(host, "small", "TEXT")
        words:SetWordWrap(true)
        words:SetPoint("TOPLEFT", host, "TOPLEFT", Kit.PAD, -30)
        local button = API.Button(host, "", 24)
        button:SetPoint("TOPRIGHT", host, "TOPRIGHT", -Kit.PAD, -26)
        local click
        button:SetScript("OnClick", function()
            if click then
                click()
                Kit.Refresh()
            end
        end)
        local box = linkBox(host)
        local hint = Kit.Text(host, "small", "LABEL")
        hint:SetWordWrap(true)
        hint:SetText(string.format(copy, IsMacClient() and "Command" or "Ctrl"))
        local open = false

        function view.Draw(width)
            local text, label
            text, label, click = packWords()
            local side = 0
            button:SetShown(label ~= nil)
            if label then
                button.text:SetText(label)
                side = math.ceil(button.text:GetStringWidth()) + 24
                button:SetWidth(side)
            end
            local room = width - 2 * Kit.PAD
            words:SetWidth(room - (side > 0 and side + 16 or 0))
            words:SetText(text or "")
            local tall = 30 + math.max(label and 22 or 12, math.ceil(words:GetStringHeight()))
            local shown = linkOpen and Packs.State(kind) == "missing"
            box:SetShown(shown)
            hint:SetShown(shown)
            if shown then
                box:ClearAllPoints()
                box:SetPoint("TOPLEFT", host, "TOPLEFT", Kit.PAD, -(tall + 8))
                box:SetWidth(room)
                hint:ClearAllPoints()
                hint:SetPoint("TOPLEFT", host, "TOPLEFT", Kit.PAD, -(tall + 40))
                hint:SetWidth(room)
                if not open then
                    box:SetText(Packs.LINK)
                    box:SetFocus()
                    box:HighlightText()
                end
                tall = tall + 40 + math.max(12, math.ceil(hint:GetStringHeight()))
            end
            open = shown
            return tall + 10
        end
    end, function()
        return o.hidden and o.hidden() or packWords() == nil
    end)
end
