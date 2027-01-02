local WIDE, HIGH = Overview.width, Overview.height -- the mascot's own size
local SHOWN = 150 -- how high he stands beside the first words
local GAP, PAD = 12, 10 -- between the parts, and inside a cell
local LEAST, MOST = 170, 640 -- the narrowest cell, and the longest line
-- The space above each kind of text.
local ABOVE = { headline = 0, line = 6, needs = 10, title = 0 }

--- Makes the page on parent: the mascot with the first words and the button that starts the tour, and below them the
--- name of each feature, where a click opens its page (ADR-0221). look.Text(parent, kind) makes a font string for a
--- "headline", "line", "needs" or "title", look.Button(parent, words, click) a button, or nil where there is no tour.
--- look.Open(feature) opens a page. columns = the most cells side by side. Gives draw(width), which lays all of it out
--- from the top left corner and returns the height.
function Overview.Make(parent, look, columns)
    local mascot = parent:CreateTexture(nil, "ARTWORK")
    mascot:SetTexture(Overview.mascot)
    mascot:SetTexCoord(0, Overview.right, 0, 1)
    local shownWide = math.ceil(WIDE * SHOWN / HIGH)
    mascot:SetSize(shownWide, SHOWN)

    local function add(host, kind, words)
        local text = look.Text(host, kind)
        text:SetJustifyH("LEFT")
        text:SetWordWrap(true)
        text:SetText(words)
        return { region = text, words = words, above = ABOVE[kind] }
    end
    local function put(region, x, y)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", region:GetParent(), "TOPLEFT", x, -y)
    end
    -- Gives the texts their width, and their words once more: a text that got them while hidden can measure as one line
    -- that is cut off. Returns the height of all of them.
    local function measure(texts, width)
        local high = 0
        for _, entry in ipairs(texts) do
            entry.region:SetWidth(math.max(1, math.min(MOST, width)))
            entry.region:SetText(entry.words)
            entry.height = math.ceil(entry.region:GetStringHeight())
            high = high + entry.above + entry.height
        end
        return high
    end
    local function stack(texts, x, y)
        for _, entry in ipairs(texts) do
            y = y + entry.above
            put(entry.region, x, y)
            y = y + entry.height
        end
        return y
    end

    local first = {
        add(parent, "headline", Overview.headline),
        add(parent, "line", Overview.line),
        add(parent, "needs", Overview.needs),
    }
    local start = look.Button(parent, "Start the tour")
    local cells = {}
    for i, feature in ipairs(Overview.features) do
        local cell = CreateFrame("Button", nil, parent)
        cell.texts = { add(cell, "title", feature.title) }
        local back = cell:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints(cell)
        back:SetColorTexture(1, 1, 1, 0.04)
        cell:SetScript("OnEnter", function()
            back:SetColorTexture(1, 1, 1, 0.12)
        end)
        cell:SetScript("OnLeave", function()
            back:SetColorTexture(1, 1, 1, 0.04)
        end)
        cell:SetScript("OnClick", function()
            look.Open(feature)
        end)
        cells[i] = cell
    end

    return function(width)
        local beside = width >= shownWide + 2 * GAP + LEAST
        local left = beside and shownWide + 2 * GAP or 0
        put(mascot, beside and 0 or math.max(0, (width - shownWide) / 2), 0)
        local high = measure(first, width - left)
        local all = high + (start and GAP + start:GetHeight() or 0)
        local y = stack(first, left, beside and math.max(0, math.floor((SHOWN - all) / 2)) or SHOWN + GAP)
        if start then
            put(start, left, y + GAP)
        end
        y = beside and math.max(SHOWN, all) or SHOWN + GAP + all

        local side = math.max(1, math.min(columns, math.floor((width + GAP) / (LEAST + GAP))))
        local wide = (width - (side - 1) * GAP) / side
        for from = 1, #cells, side do
            y = y + GAP
            local tall = 0
            for i = from, math.min(from + side - 1, #cells) do
                tall = math.max(tall, measure(cells[i].texts, wide - 2 * PAD) + 2 * PAD)
            end
            for i = from, math.min(from + side - 1, #cells) do
                cells[i]:SetSize(wide, tall)
                put(cells[i], (i - from) * (wide + GAP), y)
                stack(cells[i].texts, PAD, PAD)
            end
            y = y + tall
        end
        return y
    end
end
