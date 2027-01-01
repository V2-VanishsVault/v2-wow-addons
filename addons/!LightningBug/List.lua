-- What the window's list shows: search, the filter by kind, pinned ones first, one group for each AddOn, and
-- what is left out and why. Pure functions: no frames, and nothing is changed.
--
-- A line is { problem = p } or a heading: { heading = text, key = id, count = n, new = unread ones in it,
-- folded = true or false }.
local _, ns = ...

local List = {}
ns.List = List

local Capture, Text = ns.Capture, ns.Text

List.PINNED, List.OTHERS = "pinned", "others" -- the keys of the headings that are no AddOn
local NO_ADDON = "No AddOn is named"

-- Everything the search looks at in a problem, in small letters. Kept while the problem lives: none of it
-- changes. string.lower knows only English letters, so others must be typed as they are written.
local haystacks = setmetatable({}, { __mode = "k" })

local function haystack(problem)
    local found = haystacks[problem]
    if not found then
        local parts = {}
        local function add(value)
            parts[#parts + 1] = Capture.Readable(value)
        end
        add(problem.addon)
        if problem.addon then
            add(ns.Replace.Names({ problem.addon }))
        end
        add(problem.lib)
        add(problem.message)
        add((Text.Place(problem.message, problem.stack)))
        found = string.lower(table.concat(parts, "\n"))
        haystacks[problem] = found
    end
    return found
end

--- The words of a search, in small letters.
function List.Words(text)
    local out = {}
    for word in string.gmatch(string.lower(Capture.Readable(text) or ""), "%S+") do
        out[#out + 1] = word
    end
    return out
end

--- Whether every word is somewhere in the text. Plain search: "%" and "[" are only signs.
function List.Holds(text, words)
    for _, word in ipairs(words) do
        if not string.find(text, word, 1, true) then
            return false
        end
    end
    return true
end

--- Takes the problems (newest first) and the view:
---   kind         show only this one (a key of Tiles.KINDS), or nil
---   words        List.Words of the search
---   group        one heading for each AddOn
---   folded       { [key] = true }, the headings that are closed
---   showIgnored  the ignored ones too
--- Returns the lines; the problems behind them in the same order, folded ones included; and what is left
--- out: { ignored, filter, search, folded, new }, `new` being the unread ones that the filter, the search or
--- a fold keeps from the player.
function List.Build(problems, view)
    local hidden = { ignored = 0, filter = 0, search = 0, folded = 0, new = 0 }
    local words, folds = view.words or {}, view.folded or {}
    local pinned, groups, byKey = { key = List.PINNED, title = "Pinned" }, {}, {}
    for _, problem in ipairs(problems) do
        local unread = ns.Store.IsUnread(problem) and 1 or 0
        if not view.showIgnored and ns.Store.IsIgnored(problem) then
            hidden.ignored = hidden.ignored + 1
        elseif view.kind and ns.Tiles.Kind(problem) ~= view.kind then
            hidden.filter, hidden.new = hidden.filter + 1, hidden.new + unread
        elseif not List.Holds(haystack(problem), words) then
            hidden.search, hidden.new = hidden.search + 1, hidden.new + unread
        else
            local group = pinned
            if not problem.pinned then
                local key = view.group and "addon:" .. (problem.addon or "") or List.OTHERS
                group = byKey[key]
                if not group then
                    group = { key = key, title = view.group and (problem.addon or NO_ADDON) or "Other problems" }
                    byKey[key] = group
                    groups[#groups + 1] = group
                end
            end
            group[#group + 1] = problem
        end
    end
    if #pinned > 0 then
        table.insert(groups, 1, pinned)
    end

    local lines, matched = {}, {}
    for _, group in ipairs(groups) do
        -- One flat list needs no heading, unless pinned ones stand above it.
        local headed = view.group or #pinned > 0
        local folded = headed and folds[group.key] == true
        local heading = { heading = group.title, key = group.key, count = #group, new = 0, folded = folded }
        if headed then
            lines[#lines + 1] = heading
        end
        for _, problem in ipairs(group) do
            matched[#matched + 1] = problem
            heading.new = heading.new + (ns.Store.IsUnread(problem) and 1 or 0)
            if folded then
                hidden.folded = hidden.folded + 1
            else
                lines[#lines + 1] = { problem = problem }
            end
        end
        if folded then
            hidden.new = hidden.new + heading.new
        end
    end
    return lines, matched, hidden
end

--- What is left out, in words: "4 hidden (1 new) by the filter, 2 by the search, 3 ignored", or "".
function List.HiddenWords(hidden)
    local out = {}
    for _, rule in ipairs({ { hidden.filter, "by the filter" }, { hidden.search, "by the search" } }) do
        if rule[1] > 0 then
            -- The new ones before the rest: the largest texts are cut at the end.
            local first = #out == 0 and " hidden" .. (hidden.new > 0 and " (" .. hidden.new .. " new)" or "") or ""
            out[#out + 1] = rule[1] .. first .. " " .. rule[2]
        end
    end
    if hidden.ignored > 0 then
        out[#out + 1] = hidden.ignored .. " ignored"
    end
    return table.concat(out, ", ")
end

--- Whether the player sees all there is but the ignored ones, so that it counts as read.
function List.ShowsAll(hidden)
    return hidden.filter == 0 and hidden.search == 0 and hidden.folded == 0
end
