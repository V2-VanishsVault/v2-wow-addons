-- A small fake of Shortest Path Forever 1.61 for the specs: its journey section, and the column of ForeverCore's that
-- holds it, as far as we touch them. Our own code, written from how the real ones behave; nothing is copied.
-- It is strict where that matters: nothing exists before start(), and the section joins later still, never in a fight,
-- and gets new methods then. Each layout sets the column's width and point again, a locked column holds the place it
-- has, moving or sizing it in a fight is an error, and every write to a setting by others is counted.
--
--   local Path = dofile("tests/stubs/shortestpath.lua")
--   install = function(game) game.path = Path.install(game, opts) end
--   game.path.start(); game.path.attach()    -- or Path.begin(game) for both
--
-- opts: scale = the column's; locked, away (dragged to { x, y }) = the player's settings; lacks = { names missing in the
-- host's functions, or "column.MarkDirty" }; rows = the first journey; readable = false: the game's fonts are too small,
-- and ForeverCore puts its own on the texts; stubborn = true: something gives each line a small font at each layout.
-- fake: host, column, section, settings, foreignWrites, layouts, show(rows), tick(key, words, color) = a new text
-- without a layout, hover(on), drag(x, y) = the player drags the title there, drags/drops = its two halves,
-- pick(place) = "under" or "left" in its menu, lock(on), other(rows) = another AddOn's section, which takes blocks from
-- the same pool. A row is { key, words, color }, color a key of OBJECTIVE_TRACKER_COLOR or a table of its own.
local Path = { FOLDER = "ShortestPathForever" }

local WIDTH, FOOT = 260, 10
local HOME = { x = 700, y = 500 } -- where the column stands by itself, from the lower left corner

local OWN_FONT = "Fonts\\Game.ttf"
Path.OWN_FONT, Path.HOME, Path.WIDTH = OWN_FONT, HOME, WIDTH

-- Left, right, top and bottom in a frame's own units, as the game gives them: the common stub knows no scale.
local function measure(frame, UIParent)
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local corner, to, toCorner, x, y = frame:GetPoint(1)
    if not corner or frame:GetNumPoints() ~= 1 then
        return nil
    end
    assert(to == UIParent, "the column must stand on the screen")
    local wide, high = UIParent:GetWidth() / scale, UIParent:GetHeight() / scale
    local left = x + (string.find(toCorner, "RIGHT") and wide or 0)
    local top = y + (string.find(toCorner, "TOP") and high or 0)
    if string.find(corner, "RIGHT") then
        left = left - frame:GetWidth()
    end
    if string.find(corner, "BOTTOM") then
        top = top + frame:GetHeight()
    end
    return left, left + frame:GetWidth(), top, top - frame:GetHeight()
end

local function giveEdges(frame, edges)
    for i, name in ipairs({ "GetLeft", "GetRight", "GetTop", "GetBottom" }) do
        frame[name] = function(self)
            return (select(i, edges(self)))
        end
    end
end

--- The quest list and its box say where they are: the common stub does not work out a frame in a frame. install does it
--- too, unless the list is made later.
function Path.measureList(game)
    local tracker, db = game.quests.tracker, game.quests.db
    local function edges(pad)
        return function()
            local holder, view = tracker.holder, tracker.view
            local right, top = holder:GetRight(), holder:GetTop()
            if db.growUp then
                top = holder:GetBottom() + view:GetHeight()
            end
            return right - view:GetWidth() - pad, right + pad, top + pad, top - view:GetHeight() - pad
        end
    end
    giveEdges(tracker.view, edges(0))
    giveEdges(tracker.box, edges(6))
end

function Path.install(game, opts)
    opts = opts or {}
    local session = game.session
    local env, world = session.env, session.world
    local UIParent = env.UIParent
    world.loaded[Path.FOLDER] = true
    local fake = { layouts = 0, foreignWrites = 0, rows = opts.rows or { { "go", "Go to Goldshire", "Normal" } } }
    if game.quests and game.quests.tracker.view then
        Path.measureList(game)
    end

    local function color(r, g, b)
        return { r = r, g = g, b = b }
    end
    local COLORS = {
        Normal = color(0.8, 0.8, 0.8),
        NormalHighlight = color(1, 1, 1),
        Header = color(0.75, 0.61, 0),
        HeaderHighlight = color(1, 0.82, 0),
    }
    COLORS.Normal.reverse, COLORS.NormalHighlight.reverse = COLORS.NormalHighlight, COLORS.Normal
    COLORS.Header.reverse, COLORS.HeaderHighlight.reverse = COLORS.HeaderHighlight, COLORS.Header
    env.OBJECTIVE_TRACKER_COLOR = COLORS
    fake.COLORS = COLORS

    ---------------------------------------------------------------------- settings: only its own code writes them
    local inside = false
    local values = { placement = "under", locked = opts.locked == true }
    if opts.away then
        values.x, values.y = opts.away[1], opts.away[2]
    end
    fake.settings = values
    local function write(key, value)
        if not inside then
            fake.foreignWrites = fake.foreignWrites + 1
        end
        values[key] = value
    end
    -- Runs what the player does in its own menus.
    local function byPlayer(fn)
        inside = true
        fn()
        inside = false
        session:flush()
    end

    ---------------------------------------------------------------------- texts
    local function fontObject(size)
        return {
            size = size,
            GetFont = function(self)
                return OWN_FONT, self.size, ""
            end,
        }
    end
    local small = opts.readable == false
    fake.lineFont, fake.headerFont = fontObject(small and 9 or 13), fontObject(small and 9 or 15)
    fake.lineFallback, fake.headerFallback = fontObject(12), fontObject(14)
    local fallback = {}
    local function newText(parent, object)
        local text = parent:CreateFontString()
        local SetFont = text.SetFont
        text.SetFontObject = function(self, given)
            assert(type(given) == "table" and given.GetFont, "no font object")
            self._fontObject = given
            SetFont(self, given:GetFont())
            self:SetJustifyH("CENTER") -- a font object brings its own alignment
            self:SetJustifyV("MIDDLE")
        end
        text.SetFont = function(...)
            assert(not world.combat, "a font was changed in a fight")
            return SetFont(...)
        end
        text.GetFontObject = function(self)
            return self._fontObject
        end
        text.GetJustifyH = function(self)
            return self._justifyH
        end
        text.GetJustifyV = function(self)
            return self._justifyV
        end
        text.SetJustifyH = function(self, value)
            self._justifyH = value
        end
        text.SetJustifyV = function(self, value)
            self._justifyV = value
        end
        text.GetHeight = function(self)
            local file, size = self:GetFont()
            return size + (file == OWN_FONT and 0 or 1) -- another font, another height
        end
        text:SetFontObject(object)
        text:SetJustifyH("LEFT")
        text:SetJustifyV("TOP")
        return text
    end
    -- ForeverCore puts a font of its own on what is too small to read.
    local function readable(text, own, least)
        if not fallback[text] and select(2, text:GetFont()) < least then
            text:SetFontObject(own)
            text:SetJustifyH("LEFT")
            text:SetJustifyV("TOP")
            fallback[text] = true
            return true
        end
        return false
    end

    ---------------------------------------------------------------------- blocks, from one pool for all sections
    local pool = {}
    local Block = {}
    function Block:SetStringText(text, words, _, style, highlight)
        text:SetText(words)
        style = style or COLORS.Normal
        if highlight and style.reverse then
            style = style.reverse
        end
        if text.colorStyle ~= style then -- the game's own check: the same style is never painted again
            text:SetTextColor(style.r, style.g, style.b)
            text.colorStyle = style
        end
        return text:GetHeight()
    end
    local function newBlock(section)
        local block = env.CreateFrame("Frame", nil, section)
        for name, fn in pairs(Block) do
            block[name] = fn
        end
        block.HeaderText = newText(block, fake.lineFont)
        block.usedLines, block.freeLines = {}, {}
        return block
    end
    local function layRows(section, rows)
        local blocks = section.usedBlocks.Template
        for key, block in pairs(blocks) do
            if #rows == 0 then
                blocks[key] = nil
                for line, frame in pairs(block.usedLines) do
                    block.usedLines[line] = nil
                    table.insert(block.freeLines, frame)
                end
                table.insert(pool, block)
            end
        end
        if #rows == 0 then
            return 0
        end
        local block = blocks.journey or table.remove(pool) or newBlock(section)
        blocks.journey = block
        section.block = block
        block:SetStringText(block.HeaderText, section.title, nil, COLORS.Header, block.isHighlighted)
        local height, wanted = block.HeaderText:GetHeight(), {}
        for _, row in ipairs(rows) do
            local key, words, style = row[1], row[2], row[3]
            local line = block.usedLines[key] or table.remove(block.freeLines)
            if not line then
                line = env.CreateFrame("Frame", nil, block)
                line.Text, line.Dash = newText(line, fake.lineFont), newText(line, fake.lineFont)
            end
            block.usedLines[key], wanted[key] = line, true
            if opts.stubborn then
                line.Text:SetFontObject(fontObject(9))
            end
            height = height + block:SetStringText(line.Text, words, true, COLORS[style] or style, block.isHighlighted)
        end
        for key, line in pairs(block.usedLines) do
            if not wanted[key] then
                block.usedLines[key] = nil
                table.insert(block.freeLines, line)
            end
        end
        return height
    end
    local function newSection(name, title)
        local section = env.CreateFrame("Frame", name, UIParent)
        section.title, section.rows, section.usedBlocks = title, {}, { Template = {} }
        local header = env.CreateFrame("Frame", nil, section)
        section.Header = header
        header.Text = newText(header, fake.headerFont)
        header.Text:SetTextColor(1, 0.82, 0)
        header.Background = header:CreateTexture()
        local fold = env.CreateFrame("Button", nil, header)
        fold.art = fold:CreateTexture()
        fold.art:SetVertexColor(0.9, 0.8, 0.7, 0.6)
        fold.GetNormalTexture = function(self)
            return self.art
        end
        header.MinimizeButton = fold
        header.GetChildren = function(self)
            return unpack(self._children)
        end
        section.scrollBar = { Track = { Thumb = { Middle = header:CreateTexture() } } }
        function section.EndLayout() end -- the one of the template: the column brings another
        function section.MarkDirty()
            fake.column:MarkDirty()
        end
        return section
    end

    ---------------------------------------------------------------------- the column
    local sections = {}
    local queued, ready, followed, placeAgain, dragging = false, false, false, false, false
    local host = {}
    fake.host = host
    function host.IsAttached(section)
        for _, one in ipairs(sections) do
            if one == section then
                return true
            end
        end
        return false
    end
    function host.IsAttachedToQuestTracker()
        return values.placement == "under" and not (values.x and values.y)
    end
    function host.IsLocked()
        return values.locked
    end
    function host.SetPlacement(value)
        write("placement", value)
        write("x", nil)
        write("y", nil)
        placeAgain = true
        fake.column:MarkDirty()
    end
    function host.SavePosition(x, y)
        assert(type(x) == "number" and type(y) == "number", "no place to save")
        write("x", x)
        write("y", y)
        fake.column:MarkDirty()
    end
    function host.SetLocked(on)
        write("locked", on)
        fake.column:MarkDirty()
    end
    function host.SetScale(value)
        write("scale", value)
    end

    local function setPoint(corner, toCorner, x, y)
        local column = fake.column
        local is, to, at, atX, atY = column:GetPoint(1)
        if is ~= corner or to ~= UIParent or at ~= toCorner or atX ~= x or atY ~= y then
            column:ClearAllPoints()
            column:SetPoint(corner, UIParent, toCorner, x, y)
        end
    end
    local function layout()
        queued = false
        if world.combat then
            return
        end
        local column = fake.column
        fake.layouts = fake.layouts + 1
        assert(fake.layouts < 500, "the column is laid out without an end")
        column:SetWidth(WIDTH)
        if values.x and not dragging then
            column:ClearAllPoints()
            column:SetPoint("TOPLEFT", UIParent, "TOPLEFT", values.x, values.y)
        end
        local height, again = FOOT, false
        for _, section in ipairs(sections) do
            again = readable(section.Header.Text, fake.headerFallback, 14) or again
            height = height + section.Header.Text:GetHeight() + layRows(section, section.rows)
            section:EndLayout()
            for _, block in pairs(section.usedBlocks.Template) do
                again = readable(block.HeaderText, fake.lineFallback, 12) or again
                for _, line in pairs(block.usedLines) do
                    again = readable(line.Text, fake.lineFallback, 12) or again
                end
            end
        end
        if again then
            column:MarkDirty()
        end
        if column:GetHeight() ~= height then
            column:SetHeight(height)
            session:script(column, "OnSizeChanged", WIDTH, height)
        end
        if values.x or dragging then
            return
        elseif values.placement == "left" then
            setPoint("TOPRIGHT", "BOTTOMLEFT", 300, 900)
        elseif values.locked and followed and not placeAgain then
            setPoint("TOPLEFT", "BOTTOMLEFT", column:GetLeft(), column:GetTop()) -- it holds the place it has
        else
            followed, placeAgain = true, false
            setPoint("TOPLEFT", "BOTTOMLEFT", HOME.x, HOME.y)
        end
    end

    --- ForeverCore makes the column, and Shortest Path Forever its section. Not in the column yet.
    function fake.start()
        local column = env.CreateFrame("Frame", "ForeverTrackerCompanion", UIParent)
        fake.column = column
        column:SetScale(opts.scale or 1)
        column:SetFrameLevel(5)
        column:SetSize(WIDTH, 1)
        giveEdges(column, function(self)
            return measure(self, UIParent)
        end)
        for _, method in ipairs({ "SetPoint", "ClearAllPoints", "SetSize", "SetWidth", "SetHeight" }) do
            local original = column[method]
            column[method] = function(...)
                assert(not world.combat, "the column was changed in a fight: " .. method)
                return original(...)
            end
        end
        function column.SetScale()
            error("the column's scale is the player's")
        end
        function column.MarkDirty()
            assert(not world.combat, "the column was marked in a fight")
            if ready and not queued then
                queued = true
                env.C_Timer.After(0, layout)
            end
        end
        fake.section = newSection("ShortestPathForeverObjectiveTracker", "Hogger")
        fake.section.rows = fake.rows
        env.ForeverTrackerHost = host
        for _, name in ipairs(opts.lacks or {}) do
            local part, key = string.match(name, "^(%a+)%.(%a+)$")
            if part then
                fake[part][key] = false -- nil would ask the common stub, which knows no such name
            else
                host[name] = nil
            end
        end
    end
    local function join(section)
        assert(not world.combat, "a section joined in a fight")
        section.EndLayout = function() end -- the column's own: a hook from before is lost
        section:SetParent(fake.column)
        sections[#sections + 1] = section
        ready = true
        fake.column:MarkDirty()
    end
    --- The section joins the column: at once, or when the fight ends.
    function fake.attach()
        if not world.combat then
            join(fake.section)
            session:flush()
            return
        end
        local waiter = env.CreateFrame("Frame")
        waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
        waiter:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            join(fake.section)
        end)
    end

    ---------------------------------------------------------------------- what happens to it
    function fake.show(rows)
        fake.section.rows = rows
        fake.column:MarkDirty()
        session:flush()
    end
    function fake.line(key)
        return fake.section.block.usedLines[key]
    end
    function fake.tick(key, words, style)
        local block = fake.section.block
        block:SetStringText(block.usedLines[key].Text, words, true, COLORS[style] or style, block.isHighlighted)
        session:flush()
    end
    function fake.hover(on)
        fake.section.block.isHighlighted = on
    end
    function fake.drags()
        dragging = true
        fake.column:StartMoving()
    end
    --- The mouse has moved the column to here while it was dragged.
    function fake.held(x, y)
        fake.column._points = { { "TOPLEFT", UIParent, "TOPLEFT", x, y } }
    end
    function fake.drops()
        byPlayer(function()
            dragging = false
            fake.column:StopMovingOrSizing()
            local _, _, _, x, y = fake.column:GetPoint(1)
            host.SavePosition(x, y)
        end)
    end
    function fake.drag(x, y)
        fake.drags()
        fake.held(x, y)
        fake.drops()
    end
    function fake.pick(where)
        byPlayer(function()
            host.SetPlacement(where)
        end)
    end
    function fake.lock(on)
        byPlayer(function()
            host.SetLocked(on)
        end)
    end
    function fake.other(rows)
        if not fake.second then
            fake.second = newSection("OtherForeverTracker", "Herbs")
            join(fake.second)
        end
        fake.second.rows = rows
        fake.column:MarkDirty()
        session:flush()
    end
    --- { corner, x, y } of the column. x and y count from the screen's lower left corner, in its own units.
    function fake.at()
        local corner, _, _, x, y = fake.column:GetPoint(1)
        assert(fake.column:GetNumPoints() == 1, "the column needs one point")
        return { corner, x, y }
    end
    return fake
end

--- Its whole start, and the second in which we look for it.
function Path.begin(game)
    game.path.start()
    game.path.attach()
    game.second()
    return game.path
end

return Path
