-- Colors for the report in the window: files, line numbers, names and values each have their own,
-- as in a code editor. It only adds color codes to a finished text and never changes a letter of
-- it. The text must have gone through Text.Display first, so every "|" in it is doubled.
--
-- The game gives AddOns no way to read a file, so the lines of code themselves can't be shown:
-- only what the error, the stack and the locals say about them.

local _, ns = ...

local Highlight = {}
ns.Highlight = Highlight

-- What each kind of word is called here:
--   path    a file, or where the code came from
--   number  a line number or any other number
--   name    a word in quotes: a function, a variable, a text
--   value   nil, true and false
--   var     the name of a local variable
--   title   "Stack:" and "Locals:"
--   dim     the game's own code, and the marks around the report
Highlight.DARK = { -- on a dark background
    path = { 0.36, 0.78, 1 },
    number = { 1, 0.82, 0.35 },
    name = { 0.76, 0.68, 1 },
    value = { 1, 0.6, 0.5 },
    var = { 0.55, 0.88, 0.6 },
    title = { 1, 0.82, 0.35 },
    dim = { 0.62, 0.62, 0.62 },
}
Highlight.LIGHT = { -- on a light one
    path = { 0, 0.32, 0.58 },
    number = { 0.5, 0.3, 0 },
    name = { 0.4, 0.2, 0.65 },
    value = { 0.65, 0.12, 0.08 },
    var = { 0.05, 0.38, 0.12 },
    title = { 0.5, 0.3, 0 },
    dim = { 0.36, 0.36, 0.36 },
}

local VALUES = { ["nil"] = true, ["true"] = true, ["false"] = true }

-- Tried in this order at each place in a line. `free`: only where no word runs into it, so that
-- the apostrophe of "can't" opens no quote and the 2 of "Frame2" is no number.
local TOKENS = {
    { "^%[C%]", "dim" },
    { '^%[string "[^"]*"%]', "path" },
    { "^%[[^%[%]]-%.%a%a%a%]", "path" },
    { '^[Ii]nterface[/\\][^:%[%]<>"]-%.%a%a%a%f[%A]', "path", free = true },
    { "^[%w_!%.%-/\\]+%.lua%f[%A]", "path", free = true },
    { "^[%w_!%.%-/\\]+%.xml%f[%A]", "path", free = true },
    { "^'[^']*'", "name", free = true },
    { "^`[^`']*'", "name", free = true },
    { '^"[^"]*"', "name", free = true },
    { "^0x%x+", "number", free = true },
    { "^%d+%.?%d*", "number", free = true },
}

local function paint(out, colors, kind, text)
    local c = colors[kind]
    out[#out + 1] = string.format(
        "|cff%02x%02x%02x%s|r",
        math.floor(c[1] * 255 + 0.5),
        math.floor(c[2] * 255 + 0.5),
        math.floor(c[3] * 255 + 0.5),
        text
    )
end

local function colorLine(out, colors, line, inLocals)
    local at, size = 1, #line
    if inLocals then
        local indent, name = string.match(line, "^(%s*)([%a_][%w_]*) = ")
        if name then
            out[#out + 1] = indent
            paint(out, colors, "var", name)
            at = #indent + #name + 1
        end
    end
    while at <= size do
        local free = at == 1 or not string.find(line, "^[%w_]", at - 1)
        local found
        for _, token in ipairs(TOKENS) do
            if free or not token.free then
                local text = string.match(line, token[1], at)
                if text then
                    paint(out, colors, token[2], text)
                    found = text
                    break
                end
            end
        end
        if not found then
            -- A whole word, or one other character.
            found = string.match(line, "^[%w_]+", at) or string.sub(line, at, at)
            if VALUES[found] then
                paint(out, colors, "value", found)
            else
                out[#out + 1] = found
            end
        end
        at = at + #found
    end
end

--- `text` with color codes. colors: Highlight.DARK, Highlight.LIGHT or a table like them.
function Highlight.Report(text, colors)
    local out, inLocals, first = {}, false, true
    for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
        if not first then
            out[#out + 1] = "\n"
        end
        first = false
        if line == "Stack:" or line == "Locals:" then
            inLocals = line == "Locals:"
            paint(out, colors, "title", line)
        elseif string.find(line, "^```") then
            paint(out, colors, "dim", line)
        elseif string.find(line, " Seen %d+ times?, first ") then
            out[#out + 1] = line -- our own sentence: its dates are not code
        else
            colorLine(out, colors, line, inLocals)
        end
    end
    return table.concat(out)
end

--- The same for a list of local variables, without a title.
function Highlight.Locals(text, colors)
    local out = {}
    for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
        if #out > 0 then
            out[#out + 1] = "\n"
        end
        colorLine(out, colors, line, true)
    end
    return table.concat(out)
end

--- The same for a message with its stack: the lines of `addon` in full color, the game's own dim, and those of
--- other AddOns as plain text.
function Highlight.Stack(text, colors, addon)
    local out, inStack = {}, false
    for line in string.gmatch(text .. "\n", "([^\n]*)\n") do
        if #out > 0 then
            out[#out + 1] = "\n"
        end
        local folder = inStack and ns.Text.FolderOf(line)
        if line == "" then
            inStack = true -- the message stands above the first empty line
        elseif not inStack or folder and folder == addon then
            colorLine(out, colors, line, false)
        elseif folder and not string.find(folder, "^Blizzard_") then
            out[#out + 1] = line
        else
            paint(out, colors, "dim", line)
        end
    end
    return table.concat(out)
end
