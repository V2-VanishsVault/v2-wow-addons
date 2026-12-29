local WIDE, HIGH = Overview.width, Overview.height -- the mascot as it is shown
local GAP = 24 -- between the mascot and the words
local LEAST, MOST = 260, 640 -- the least room for words beside him, and the longest line
-- The space above each kind of text.
local ABOVE = { headline = 0, line = 6, title = 16, text = 3, needs = 18 }

--- Makes the mascot and the words on parent. newText(parent, kind) makes a font string for a "headline", "line",
--- "title", "text" or "needs". Gives draw(width), which lays them out from the top left corner and returns the height.
function Overview.Make(parent, newText)
    local mascot = parent:CreateTexture(nil, "ARTWORK")
    mascot:SetTexture(Overview.mascot)
    mascot:SetTexCoord(0, Overview.right, 0, 1)
    mascot:SetSize(WIDE, HIGH)
    local texts = {}
    local function add(kind, words)
        local text = newText(parent, kind)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(true)
        text:SetText(words)
        texts[#texts + 1] = { region = text, words = words, above = ABOVE[kind] }
    end
    add("headline", Overview.headline)
    add("line", Overview.line)
    for _, feature in ipairs(Overview.features) do
        add("title", feature.title)
        add("text", feature.text)
    end
    add("needs", Overview.needs)

    return function(width)
        local beside = width >= WIDE + GAP + LEAST
        local left, y = beside and WIDE + GAP or 0, beside and 0 or HIGH + GAP
        mascot:ClearAllPoints()
        mascot:SetPoint("TOPLEFT", parent, "TOPLEFT", beside and 0 or math.max(0, (width - WIDE) / 2), 0)
        for _, entry in ipairs(texts) do
            local text = entry.region
            y = y + entry.above
            text:ClearAllPoints()
            text:SetPoint("TOPLEFT", parent, "TOPLEFT", left, -y)
            text:SetWidth(math.min(MOST, math.max(1, width - left)))
            -- The words once more, now that the width is known: a text that got them while hidden can measure as one
            -- line that is cut off.
            text:SetText(entry.words)
            y = y + math.ceil(text:GetStringHeight())
        end
        return math.max(y, HIGH)
    end
end
