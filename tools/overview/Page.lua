local ADDON = ...
local EDGE = 14 -- as DaylightUI's rows
local SIZES = { headline = "title", line = "body", title = "body", needs = "small" }
local COLORS = { headline = "TITLE", line = "LABEL", title = "VALUE", needs = "LABEL" }

--- The page for DaylightUI's options: one card with one "custom" row. API = DaylightUI.API. It reads nothing of ours
--- that loads later, so Core/Plugin.lua can register it.
function Overview.Page(API)
    local views = setmetatable({}, { __mode = "k" }) -- by row frame: nothing is written onto DaylightUI's

    -- The card's width: a row takes its own from anchors, which the game works out a frame later.
    local function widthOf(row)
        local parent = row:GetParent()
        local width = parent and parent:GetWidth() or 0
        return width > 0 and width or row:GetWidth()
    end
    local function lay(view, width)
        view.width = width
        view.height = view.draw(math.max(1, width - 2 * EDGE)) + 2 * EDGE
    end

    -- The window for the tour, the news and the overlaps (ADR-0198). It loads after us, and maybe not at all.
    local function window()
        local lib = LibStub and LibStub:GetLibrary("V2Welcome-1.0", true)
        return lib and lib.offers and lib.offers[ADDON] and lib or nil
    end
    local function away()
        return window() == nil
    end
    local function opens(what)
        return function()
            local lib = window()
            if lib then
                lib.Open(ADDON, what)
            end
        end
    end

    local function build(row)
        local view = { width = 0, height = Overview.height + 2 * EDGE, texts = {} }
        local host = CreateFrame("Frame", nil, row)
        host:SetPoint("TOPLEFT", row, "TOPLEFT", EDGE, -EDGE)
        host:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -EDGE, EDGE)
        local look = {}
        function look.Text(parent, kind)
            local text = API.Text(parent, SIZES[kind])
            view.texts[#view.texts + 1] = { region = text, color = COLORS[kind] }
            return text
        end
        function look.Button(parent, words)
            if away() then
                return nil
            end
            local button = API.Button(parent, words, 24)
            button:SetWidth(140)
            button:SetScript("OnClick", opens("tour"))
            API.MainButton(button, true)
            return button
        end
        function look.Open(feature)
            API.OpenOptions(feature.page, feature.key)
        end
        view.draw = Overview.Make(host, look, 3)
        views[row] = view
        -- The options window has another width. On our own frame: the row's scripts are DaylightUI's. The page is
        -- measured again in the next frame, because it is being laid out right now.
        host:SetScript("OnSizeChanged", function()
            local width, was = widthOf(row), view.height
            if view.width > 0 and math.abs(width - view.width) >= 1 then
                lay(view, width)
                if view.height ~= was then
                    C_Timer.After(0, function()
                        API.RefreshOptions()
                    end)
                end
            end
        end)
    end
    local function update(row)
        local view, colors = views[row], API.Colors()
        for _, entry in ipairs(view.texts) do
            local c = colors[entry.color]
            entry.region:SetTextColor(c[1], c[2], c[3])
        end
        lay(view, widthOf(row))
    end
    local function height(row)
        local view = views[row]
        local width = widthOf(row)
        if math.abs(width - view.width) >= 1 then
            lay(view, width)
        end
        return view.height
    end

    return {
        id = "overview",
        label = "Overview",
        desc = "What " .. Overview.title .. " does for you.",
        groups = {
            {
                label = Overview.title,
                items = {
                    {
                        type = "custom",
                        label = "Overview",
                        search = "overview features help tour start welcome",
                        build = build,
                        update = update,
                        height = height,
                    },
                },
            },
            {
                label = "News and overlaps",
                items = {
                    {
                        type = "button",
                        label = "What's new",
                        text = "Open",
                        desc = "Shows what the last updates brought.",
                        search = "news update changes version",
                        func = opens("news"),
                        hidden = away,
                    },
                    {
                        type = "button",
                        label = "Overlaps with other AddOns",
                        text = "Open",
                        desc = "Shows which AddOns do the same work as one of ours, and lets you choose.",
                        search = "overlap conflict clash same other addon",
                        func = opens("overlaps"),
                        hidden = away,
                    },
                    {
                        type = "toggle",
                        label = "Show what's new after updates",
                        desc = "Opens the news by itself, once after an update. For all your characters.",
                        search = "news update window login",
                        -- Not in DaylightUI's profile: it belongs to the whole account (Welcome/Window.lua).
                        get = function()
                            local lib = window()
                            return lib ~= nil and lib.NewsOn(ADDON)
                        end,
                        set = function(on)
                            local lib = window()
                            if not lib then
                                return false
                            end
                            lib.SetNews(ADDON, on)
                        end,
                        hidden = away,
                    },
                },
            },
        },
    }
end
