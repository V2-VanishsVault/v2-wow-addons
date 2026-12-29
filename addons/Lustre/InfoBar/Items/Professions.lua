-- The Info Bar's Professions item (docs/plan/info-bar.md): skill and progress of the professions the player picks; the
-- tooltip tells what still gives a point. Where that comes from is Recipes.lua's business.
local _, ns = ...
if not ns.me then
    return
end

local IB, API = ns.InfoBar, ns.API

-- The game's skill lines: what we have an icon for. window = it has recipes, so a window of its own. main = one of the
-- two a character picks; the others are on the bar only when the player wants them. name = for the page, which has a
-- switch for each before it is learned.
local LINES = {
    [164] = { name = "Blacksmithing", icon = "blacksmithing", window = true, main = true },
    [165] = { name = "Leatherworking", icon = "leatherworking", window = true, main = true },
    [171] = { name = "Alchemy", icon = "alchemy", window = true, main = true },
    [182] = { name = "Herbalism", icon = "herbalism", main = true },
    [186] = { name = "Mining", icon = "mining", window = true, main = true },
    [197] = { name = "Tailoring", icon = "tailoring", window = true, main = true },
    [202] = { name = "Engineering", icon = "engineering", window = true, main = true },
    [333] = { name = "Enchanting", icon = "enchanting", window = true, main = true },
    [393] = { name = "Skinning", icon = "skinning", main = true },
    [129] = { name = "First Aid", icon = "firstaid", window = true },
    [185] = { name = "Cooking", icon = "cooking", window = true },
    [356] = { name = "Fishing", icon = "fishing" },
}
-- In the order of the page.
local ORDER = { 171, 164, 333, 202, 182, 165, 186, 393, 197, 185, 129, 356 }
local TOP = 300 -- no trainer goes higher
local NEAR = 10 -- so many points before the limit we speak of a trainer
-- Orange, yellow and green, as the game's own windows have them; the values are ours.
local STEPS = { { 0.98, 0.56, 0.26 }, { 0.98, 0.87, 0.32 }, { 0.42, 0.82, 0.42 } }

local function pack(...)
    return { n = select("#", ...), ... }
end

-- The professions the character has: { line, name, icon, rank, max, bonus, main, secret }. By skill line, never by
-- place: Blizzard's own files disagree on the order.
local function owned()
    local out = {}
    if type(GetProfessions) ~= "function" or type(GetProfessionInfo) ~= "function" then
        return out
    end
    local places = pack(GetProfessions())
    for i = 1, places.n do
        if places[i] then
            local name, texture, rank, max, _, _, line, bonus = GetProfessionInfo(places[i])
            local secret = issecretvalue(name) or issecretvalue(rank) or issecretvalue(max)
            local whole = secret or name and type(rank) == "number" and type(max) == "number" and max > 0
            if whole and not issecretvalue(line) and type(line) == "number" then
                local known = LINES[line] or {}
                out[#out + 1] = {
                    line = line,
                    name = name,
                    icon = known.icon or texture,
                    rank = rank,
                    max = max,
                    bonus = not issecretvalue(bonus) and type(bonus) == "number" and bonus or 0,
                    main = known.main == true or i <= 2,
                    window = known.window,
                    secret = secret,
                }
            end
        end
    end
    return out
end

local function picked(get, one)
    local choice = get("line" .. one.line)
    if choice == nil then
        return one.main
    end
    return choice == true
end

local function shown(get)
    local out = {}
    for _, one in ipairs(owned()) do
        if picked(get, one) then
            out[#out + 1] = one
        end
    end
    return out
end

local function atLimit(one)
    return not one.secret and one.rank >= one.max and one.max < TOP
end

local function cells(get)
    local out = {}
    for i, one in ipairs(shown(get)) do
        local cell = { icon = one.icon, label = one.name }
        if get("numbers") ~= false or get("bars") == false then
            if one.secret then
                cell.secret = one.rank
            else
                cell.text = tostring(one.rank)
            end
        end
        if get("bars") ~= false then
            cell.bar = { value = one.rank, max = one.max, color = atLimit(one) and "WARN" or nil }
        end
        cell.color = atLimit(one) and "WARN" or nil
        out[i] = cell
    end
    if not out[1] then
        out[1] = { text = "None", dim = true } -- so that there is something to point at and to click
    end
    return out
end

-- ---------------------------------------------------------------------------------------------
-- The tooltip
-- ---------------------------------------------------------------------------------------------

local function limitWords(tip, one)
    if one.rank >= one.max then
        if one.max >= TOP then
            tip:Text("The highest skill there is.", "GOOD")
        else
            tip:Text("At the limit: no more points until a trainer raises it.", "WARN")
        end
    elseif one.max < TOP and one.max - one.rank <= NEAR then
        tip:Text(string.format("%d from the limit: see a trainer soon.", one.max - one.rank), "WARN")
    end
end

local function recipeRow(recipe)
    local right, color
    if recipe.wait then
        right, color = "ready in " .. recipe.wait, "OFF"
    elseif (recipe.count or 0) > 0 then
        right, color = recipe.count .. " from your bags", "GOOD"
    elseif recipe.gray then
        right, color = "gray at " .. recipe.gray, "LABEL"
    end
    local name = recipe.name
    if recipe.points > 1 then
        name = string.format("%s (%d points)", name, recipe.points)
    end
    return { icon = recipe.icon, left = name, right = right, color = STEPS[recipe.step], rightColor = color }
end

local function gatherRow(node, rank)
    local right = "gray at " .. node.gray
    if rank < node.green then
        right = string.format("green at %d, gray at %d", node.green, node.gray)
    end
    return {
        icon = node.icon,
        left = node.name .. (node.here and " (in this zone)" or ""),
        right = right,
        color = STEPS[node.step],
        rightColor = "LABEL",
    }
end

local function gatherPart(tip, one, told, most)
    if told.later then
        tip:Text("What you can gather shows after the fight.", "OFF")
    end
    if told.gather then
        local rows = {}
        for i, node in ipairs(told.gather) do
            rows[i] = gatherRow(node, one.rank)
        end
        tip:List(rows, most)
        if told.nextOne then
            tip:Row({
                icon = told.nextOne.icon,
                left = "Next: " .. told.nextOne.name,
                right = "at " .. told.nextOne.need,
                dim = true,
            })
        end
    end
    for _, range in ipairs(told.levels or {}) do
        local words = range.low == range.high and "Creatures of level " .. range.low
            or string.format("Creatures of level %d to %d", range.low, range.high)
        tip:Row({ left = words, color = STEPS[range.step] })
    end
    if told.zone then
        local low, high = told.zone[1], told.zone[2]
        tip:Row({
            left = "In this zone",
            right = not low and "none for your skill"
                or low == high and "level " .. low
                or string.format("level %d to %d", low, high),
            rightColor = not low and "WARN" or nil,
        })
    end
    if told.water then
        tip:Row({
            left = "Skill for this zone's water",
            right = told.water,
            rightColor = one.rank + one.bonus >= told.water and "GOOD" or "WARN",
        })
    end
end

local function recipePart(tip, one, told, most)
    if told.recipes then
        local rows = {}
        for i, recipe in ipairs(told.recipes) do
            rows[i] = recipeRow(recipe)
        end
        tip:List(rows, most)
        if told.old then
            tip:Text("Your skill went up. Open its window again for the colors of now.", "OFF")
        elseif not rows[1] and one.rank < one.max then
            tip:Text("No recipe you know gives a point any more.", "WARN")
        end
    elseif one.window and told.hint then
        tip:Text("Open its window once: then the recipes that still give a point show here.", "OFF")
    end
    if (told.untaught or 0) > 0 then
        local words = told.untaught == 1 and "Trainers have a recipe for your skill that you do not know."
            or string.format("Trainers have %d recipes for your skill that you do not know.", told.untaught)
        tip:Text(words, "GOOD")
    end
end

local function tooltip(tip, get)
    local all, rest = owned(), {}
    local source, hint
    tip:Title("Professions")
    if not all[1] then
        tip:Text("You have none yet. Trainers in the cities teach them.")
        return
    end
    local most = get("rows")
    for _, one in ipairs(all) do
        if not picked(get, one) then
            rest[#rest + 1] = one
        else
            tip:Head(one.name)
            if one.secret then
                tip:Bar(one.rank, one.max)
            else
                local words = string.format("%d / %d", one.rank, one.max)
                if one.bonus ~= 0 then
                    words = string.format("%s (%+d)", words, one.bonus)
                end
                tip:Bar(one.rank, one.max, words, atLimit(one) and "WARN" or nil)
                limitWords(tip, one)
                if get("gains") ~= false and one.rank < one.max then
                    local told = IB.Recipes.For(one.line, one.rank)
                    gatherPart(tip, one, told, most)
                    recipePart(tip, one, told, most)
                    source, hint = source or told.source, hint or told.hint
                end
            end
        end
    end
    tip:Head("Also learned")
    for _, one in ipairs(rest) do
        local right = one.rank
        if not one.secret then
            right = string.format("%d / %d", one.rank, one.max)
        end
        tip:Row({ icon = one.icon, left = one.name, right = right })
    end
    tip:Head(nil)
    if source then
        tip:Source(source)
    elseif hint then
        tip:Hint(hint, "what still gives a point, also when gathering")
    end
    if InCombatLockdown() then
        tip:Click("The professions window opens after the fight")
    else
        tip:Click("Click: open a profession")
        tip:Click("Right-click: open the overview")
    end
end

-- ---------------------------------------------------------------------------------------------
-- Clicks
-- ---------------------------------------------------------------------------------------------

local function open(line)
    -- The menu may stand open while a fight starts, and the game refuses its windows to AddOns then.
    if not InCombatLockdown() and type(OpenProfessionUIToSkillLine) == "function" then
        OpenProfessionUIToSkillLine(line)
    end
end

local function click(button, frame)
    if InCombatLockdown() then
        return
    elseif button ~= "LeftButton" then
        if type(ToggleProfessionsBook) == "function" then
            ToggleProfessionsBook()
        end
        return
    end
    local keys, words = {}, {}
    for _, one in ipairs(owned()) do
        if one.window then
            keys[#keys + 1] = one.line
            words[one.line] = one.name
        end
    end
    if #keys == 1 then
        open(keys[1])
    elseif keys[1] then
        API.Menu(frame, keys, words, nil, open, 180)
    end
end

local function has(line)
    for _, one in ipairs(owned()) do
        if one.line == line then
            return true
        end
    end
    return false
end

-- The page asks for the rows once, at login. So each profession has one, hidden until the character learns it.
local function options()
    local rows = {}
    for _, line in ipairs(ORDER) do
        rows[#rows + 1] = {
            type = "toggle",
            key = "line" .. line,
            label = LINES[line].name,
            desc = "Shows it on the bar, and what still gives a point in the tooltip.",
            default = LINES[line].main == true,
            hidden = function()
                return not has(line)
            end,
        }
    end
    rows[#rows + 1] = {
        type = "toggle",
        key = "numbers",
        label = "Skill as a number",
        desc = "Your skill beside each icon.",
        default = true,
    }
    rows[#rows + 1] = {
        type = "toggle",
        key = "bars",
        label = "Progress bar",
        desc = "How far your skill is from its limit.",
        default = true,
    }
    rows[#rows + 1] = {
        type = "toggle",
        key = "gains",
        label = "What gives a point",
        desc = "Lists the recipes, herbs, ores and creatures that still raise your skill in the tooltip.",
        default = true,
    }
    rows[#rows + 1] = {
        type = "slider",
        key = "rows",
        label = "Lines for each profession",
        desc = "How many of them the tooltip lists.",
        min = 3,
        max = 15,
        step = 1,
        default = 6,
    }
    return rows
end

IB.Register({
    id = "professions",
    name = "Professions",
    label = "Professions",
    icon = "professions",
    events = { "SKILL_LINES_CHANGED", "PLAYER_ENTERING_WORLD", "TRADE_SKILL_LIST_UPDATE" },
    event = function(event)
        if event == "TRADE_SKILL_LIST_UPDATE" then
            return IB.Recipes.Learn()
        end
    end,
    defaults = { numbers = true, bars = true, gains = true, rows = 6 },
    options = options,
    available = function()
        return type(GetProfessions) == "function" and type(GetProfessionInfo) == "function"
    end,
    cells = cells,
    tip = tooltip,
    click = click,
})
