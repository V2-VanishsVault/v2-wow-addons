-- What Copy puts in the box: one problem as a report for GitHub (Markdown), for Discord (its small
-- Markdown, in one message) or as plain text (ADR-0146). The window itself shows Text.Report.
-- Report.lua puts the same GitHub Markdown in its link.
--
-- Pure functions: no frames, no saved data. Every piece of a problem goes through clean() before
-- anything is cut or put together: secrets out, control bytes escaped, and names swapped for <me>.
-- Words from an error only ever stand in code (a span or a block), so that nothing in them turns into
-- a link, a mention or HTML: <me> itself would vanish as an unknown tag.
local _, ns = ...

local Formats = {}
ns.Formats = Formats

local Text, Report = ns.Text, ns.Report

Formats.DEFAULT = "github"
Formats.LIST = {
    { key = "github", label = "GitHub" },
    { key = "discord", label = "Discord" },
    { key = "plain", label = "Plain text" },
}

-- Discord takes 2,000 characters in a message. We count bytes, which are never fewer than the
-- characters, and leave room for what the player adds.
Formats.DISCORD_MAX = 1800
local DISCORD_MESSAGE, DISCORD_LINE, DISCORD_LINES, DISCORD_NAME = 700, 240, 8, 60
local DISCORD_LEAST = 200 -- of the message, before the player's own words are cut

-- What happened, for a message Text.Meaning has no words for.
local HAPPENED = {
    error = "An AddOn's code raised an error, so what it was doing stopped there.",
    blocked = "The game blocked an action that only its own code may take at that moment.",
    forbidden = "The game refused an action AddOns may not take at all.",
    warning = "The game warned about an AddOn's code. The AddOn still ran.",
}

local function clean(value, names)
    value = ns.Capture.Readable(value)
    if not value then
        return nil
    end
    value = string.gsub(string.gsub(value, "\r", ""), "%s+$", "") -- a stack ends with a line break
    return Text.Scrub(Text.Escape(value), names)
end

--- A saved format's key, or the default for one we do not know.
function Formats.Key(key)
    for _, format in ipairs(Formats.LIST) do
        if format.key == key then
            return key
        end
    end
    return Formats.DEFAULT
end

-- ---------------------------------------------------------------------------------------------
-- Markdown
-- ---------------------------------------------------------------------------------------------

local function longestTicks(s)
    local most = 0
    for run in string.gmatch(s, "`+") do
        most = math.max(most, #run)
    end
    return most
end

--- A code block. Its fence is longer than any run of backticks inside, so the text can't end it.
function Formats.Block(s, language)
    local fence = string.rep("`", math.max(3, longestTicks(s) + 1))
    return fence .. language .. "\n" .. s .. "\n" .. fence
end

--- A piece of code inside a line, safe in the same way. Line breaks become spaces.
function Formats.Span(s)
    s = string.gsub(s, "%s+", " ")
    local fence = string.rep("`", longestTicks(s) + 1)
    if string.find(s, "^`") or string.find(s, "`$") then
        s = " " .. s .. " "
    end
    return fence .. s .. fence
end

-- A name in a sentence or a table: the signs Markdown reads get a backslash.
local function literal(s)
    return (string.gsub(string.gsub(s, "%s+", " "), "[\\`%*_{}%[%]<>#|~]", "\\%0"))
end

Formats.Literal = literal

local function folded(title, code)
    return "<details>\n<summary>" .. title .. "</summary>\n\n" .. Formats.Block(code, "lua") .. "\n\n</details>"
end

local function times(count)
    return count == 1 and "1 time" or count .. " times"
end

--- What the reports are made of, clean. names: what to swap for <me>.
function Formats.Parts(problem, names)
    local missing = problem.hidden and Report.HIDDEN or Report.NO_MESSAGE
    local words = clean(Text.Words(problem.message), names)
    local folder = clean(problem.addon, names)
    local version = folder and Report.Version(problem.addon)
    if version == "unknown" then
        version = nil
    end
    return {
        kind = Text.KIND_TITLE[problem.kind] or "Problem",
        name = folder and (Report.Label(problem) or folder) or "unknown AddOn",
        folder = folder,
        version = clean(version, names),
        likely = folder ~= nil and not problem.sure,
        lib = clean(problem.lib, names),
        happened = Text.Meaning(problem.message) or HAPPENED[problem.kind] or HAPPENED.error,
        words = words and string.find(words, "%S") and words or missing,
        message = clean(problem.message, names) or missing,
        stack = clean(problem.stack, names),
        locals = clean(problem.locals, names),
        count = problem.count or 1,
        first = Text.Date(problem.first),
        last = Text.Date(problem.last),
        fromBlizzard = problem.source == "blizzard",
        context = ns.Context.Words(problem),
        client = ns.Client.Summary(),
        catcher = "Lightning Bug " .. tostring(ns.VERSION),
    }
end

--- Markdown for GitHub. opts: title (the first line), doing (a place for what the player was
--- doing), said (what they wrote there, or ""), expected (one for what they expected), locals (put
--- the local variables in).
function Formats.Markdown(parts, opts)
    local out = {}
    local function add(s)
        out[#out + 1] = s
    end
    if opts.title then
        add("## " .. literal(parts.name) .. ": " .. Formats.Span(Report.Cut(parts.words, Report.TITLE_MAX)))
    end
    add("**What happened**\n\n" .. parts.happened)
    if opts.said then
        add("**What I was doing**\n\n" .. literal(opts.said))
    elseif opts.doing then
        add("**What I was doing**\n\n<!-- Write here what you did just before it happened. -->")
    end
    local addon = literal(parts.name)
    if parts.version then
        addon = addon .. " " .. literal(parts.version)
    elseif parts.folder then
        addon = addon .. ", version unknown"
    end
    if parts.likely then
        addon = addon .. " (likely)"
    end
    if parts.lib then
        addon = addon .. ", in its copy of " .. literal(parts.lib)
    end
    local rows = { "| Detail | Value |", "| --- | --- |" }
    local facts = {
        { "AddOn", addon },
        { "Client", literal(parts.client) },
        { "Kind", parts.kind },
        { "Seen", times(parts.count) },
        { "First", parts.first },
        { "Last", parts.last },
    }
    local context = parts.context
    if context then
        if context.zone then
            facts[#facts + 1] = { "Zone", literal(context.zone) }
        end
        facts[#facts + 1] = { "In a fight", context.fight }
        facts[#facts + 1] = { "When", context.when }
    end
    facts[#facts + 1] = { "Caught by", parts.catcher }
    for _, row in ipairs(facts) do
        rows[#rows + 1] = "| " .. row[1] .. " | " .. row[2] .. " |"
    end
    add(table.concat(rows, "\n"))
    if parts.fromBlizzard then
        add(Text.FROM_BLIZZARD)
    end
    add("**Message**\n\n" .. Formats.Block(parts.message, "text"))
    if parts.stack then
        add(folded("Stack", parts.stack))
    end
    if opts.locals and parts.locals then
        add(folded("Locals", parts.locals))
    end
    if opts.expected then
        add("**What I expected instead**\n\n<!-- Write it here. -->")
    end
    return table.concat(out, "\n\n")
end

-- ---------------------------------------------------------------------------------------------
-- Discord
-- ---------------------------------------------------------------------------------------------

local function cut(s, max)
    return #s > max and Report.Cut(s, max) .. " ..." or s
end

-- Discord knows no fence but three backticks, so a run that would end the block becomes quotes.
local function unfenced(s)
    return (string.gsub(s, "```+", function(run)
        return string.rep("'", #run)
    end))
end

-- "In Darkshore (the open world), in a fight, 4 minutes after login.", or nil.
local function contextLine(context)
    if not context then
        return nil
    end
    return (context.zone and "In " .. context.zone .. ", " or "")
        .. (context.fight == "yes" and "in a fight, " or "not in a fight, ")
        .. context.when
        .. "."
end

--- One Discord message: never longer than DISCORD_MAX bytes, no table and nothing folded, because
--- Discord shows neither. The stack is only its key lines, and never the locals.
function Formats.Discord(parts, said)
    local name = literal(cut(parts.name, DISCORD_NAME))
    if parts.version then
        name = name .. " " .. literal(cut(parts.version, DISCORD_NAME))
    end
    local context = contextLine(parts.context)
    local head = table.concat({
        "**" .. parts.kind .. " in " .. name .. (parts.likely and " (likely)" or "") .. "**",
        parts.happened,
        string.format("Seen %s, first %s, last %s.", times(parts.count), parts.first, parts.last)
            .. (context and "\n" .. literal(context) or ""),
        parts.client .. ", " .. parts.catcher,
    }, "\n")
    local code = { cut(parts.message, DISCORD_MESSAGE) }
    for _, line in ipairs(Text.KeyLines(parts.stack, parts.folder, DISCORD_LINES)) do
        code[#code + 1] = cut(line, DISCORD_LINE)
    end
    local function build()
        return head
            .. "\n```lua\n"
            .. unfenced(table.concat(code, "\n"))
            .. "\n```\n**What I was doing:** "
            .. (said and literal(said) or "")
    end
    local text = build()
    while #text > Formats.DISCORD_MAX and #code > 1 do
        code[#code] = nil
        text = build()
    end
    -- Each round takes off what is too much, and the " ..." that a cut adds.
    local most = math.min(#parts.message, DISCORD_MESSAGE)
    while #text > Formats.DISCORD_MAX and most > DISCORD_LEAST do
        most = math.max(DISCORD_LEAST, most - (#text - Formats.DISCORD_MAX) - 4)
        code[1] = cut(parts.message, most)
        text = build()
    end
    local all, room = said, said and #said or 0
    while #text > Formats.DISCORD_MAX and room > 0 do
        room = math.max(0, room - (#text - Formats.DISCORD_MAX) - 4)
        said = cut(all, room)
        text = build()
    end
    return text
end

--- `problem` in one of the formats. opts: full (plain text: the whole stack), locals (put the local
--- variables in, except on Discord), said (what the player was doing), and names, game and
--- version as Text.Report takes them.
function Formats.Make(format, problem, opts)
    format = Formats.Key(format)
    local said = clean(opts.said, opts.names)
    said = said and string.find(said, "%S") and said or nil
    if format == "plain" then
        local context = clean(contextLine(ns.Context.Words(problem)), opts.names)
        return Text.Report(problem, opts.full, {
            names = opts.names,
            game = opts.game,
            version = opts.version,
            locals = opts.locals == true,
        }) .. (context and "\n\n" .. context or "") .. "\n\nWhat I was doing:\n" .. (said or "")
    end
    local parts = Formats.Parts(problem, opts.names)
    if format == "discord" then
        return Formats.Discord(parts, said)
    end
    return Formats.Markdown(parts, { title = true, doing = true, said = said, locals = opts.locals == true })
end
