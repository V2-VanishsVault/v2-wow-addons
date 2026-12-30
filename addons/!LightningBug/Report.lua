-- The Report link (ADR-0055): a GitHub new-issue URL that opens our Bug report form
-- (.github/ISSUE_TEMPLATE/bug.yml) filled in from one problem, for the AddOns we make only.
-- AddOn code cannot copy to the clipboard or open a browser, so the window puts this URL in its
-- read-only copy box and the player copies and pastes it. Nothing is sent from the game.
--
-- The report in it is the Markdown Copy makes for GitHub (Formats.lua, ADR-0146), without what the form
-- asks for itself: the title and the steps. It goes into the form's "what" field, because GitHub shows
-- the "lightning-bug" field as code, where Markdown would stay raw.
--
-- Pure functions, WoW API only: no library, no frames. It reads only the names Store
-- remembers. Every value goes through Capture.Readable (secret checks) first. The URL never carries
-- locals, or a character's or realm's name: Text.Scrub turns this character's name,
-- its realm (as shown and normalized) and every other character the account logged in with
-- (Store.Names) into <me>.
--
-- A problem counts as ours only when the AddOn blamed is one of ours (Report.ADDONS). An error in a library
-- another AddOn carries in its own folder (Text.Blame's `lib`), one of ours included, is left out on
-- purpose (ADR-0055): that AddOn's author should see the report first.
--
-- GitHub fills an issue form's fields from query parameters named after each field's `id`
-- (template=bug.yml, title=..., <id>=...). The parameter names and the AddOn labels below must
-- match bug.yml: change both together.
local _, ns = ...

local Report = {}
ns.Report = Report

local readable = ns.Capture.Readable

Report.URL = "https://github.com/V2-VanishsVault/v2-wow-addons/issues/new"
Report.TEMPLATE = "bug.yml"
-- Folder name -> the label of the form's "AddOn" dropdown option, exactly.
Report.ADDONS = {
    Lustre = "Lustre",
    GuideTandem = "Guide Tandem",
    ["!LightningBug"] = "Lightning Bug",
}
Report.MAX_URL = 8000 -- characters in the whole URL; browsers and GitHub refuse much longer ones
Report.STACK_LINES = 30
Report.TITLE_MAX = 120 -- bytes of the title before encoding
Report.TRIMMED = "(trimmed)"
-- The same words as Text.Report: HIDDEN only for a message Capture marked secret.
Report.HIDDEN = "(The game kept this message secret, so it can't be shown.)"
Report.NO_MESSAGE = "(No message.)"
Report.HEADING = "A link that opens a bug report on GitHub, filled in from this problem."

--- The form's dropdown label for the problem's AddOn, or nil when it is not one of ours. Only
--- problem.addon counts: problem.lib (an embedded library copy) never does (ADR-0055).
function Report.Label(problem)
    if type(problem) ~= "table" then
        return nil
    end
    local folder = readable(problem.addon)
    return folder and Report.ADDONS[folder] or nil
end

--- The names to replace with <me>: this character's name, its realm as shown ("Area 52") and
--- normalized ("Area52", as in "Name-Area52"), and every name Store remembers from the account's
--- other characters. Only readable strings.
function Report.CurrentNames()
    local out = {}
    local function add(fn, ...)
        if type(fn) == "function" then
            local ok, value = ns.Capture.Try("reading your character's names", fn, ...)
            value = ok and readable(value) or nil
            if type(value) == "string" and value ~= "" then
                out[#out + 1] = value
            end
        end
    end
    add(UnitName, "player")
    add(GetRealmName)
    add(GetNormalizedRealmName)
    return out
end

--- Report.CurrentNames, then the names Store remembers.
function Report.Names()
    local out = Report.CurrentNames()
    if ns.Store and ns.Store.IsReady and ns.Store.IsReady() then
        for _, name in ipairs(ns.Store.Names()) do
            out[#out + 1] = name
        end
    end
    return out
end

--- True when the problem is blamed (surely or likely) on one of our AddOns.
function Report.CanReport(problem)
    return problem ~= nil and Report.Label(problem) ~= nil
end

--- The AddOn's version from its .toc, or "unknown".
function Report.Version(folder)
    if folder == "!LightningBug" then
        return ns.VERSION
    end
    if not (C_AddOns and C_AddOns.GetAddOnMetadata) then
        return "unknown"
    end
    -- A question: the client raises an error for an AddOn that is not installed any more.
    local ok, value = pcall(C_AddOns.GetAddOnMetadata, folder, "Version")
    value = ok and readable(value) or nil
    if value and value ~= "" then
        return value
    end
    return "unknown"
end

--- "1.60.1 (71427)": the form's client field.
function Report.Client()
    local client = ns.Client or {}
    return (readable(client.version) or "unknown") .. " (" .. (readable(client.build) or "unknown") .. ")"
end

--- Percent-encodes text for a query value: every byte but A-Z, a-z, 0-9 and - . _ ~ becomes %XX
--- (upper-case hex), so UTF-8 text is encoded byte by byte, a space is %20 and a newline %0A.
--- Carriage returns are dropped. (Not %w: it depends on the locale.)
function Report.Encode(s)
    s = string.gsub(s, "\r", "")
    return (
        string.gsub(s, "[^A-Za-z0-9%-%._~]", function(c)
            return string.format("%%%02X", string.byte(c))
        end)
    )
end

--- Cuts text to at most `max` bytes without splitting a UTF-8 character.
function Report.Cut(s, max)
    if #s <= max then
        return s
    end
    if max <= 0 then
        return ""
    end
    local stop = max
    -- Back off while the first byte left out is a continuation byte (0x80-0xBF).
    while stop > 0 do
        local nextByte = string.byte(s, stop + 1)
        if nextByte and nextByte >= 0x80 and nextByte <= 0xBF then
            stop = stop - 1
        else
            break
        end
    end
    return string.sub(s, 1, stop)
end

local function query(params)
    local parts = {}
    for i, pair in ipairs(params) do
        parts[i] = pair[1] .. "=" .. Report.Encode(pair[2])
    end
    return Report.URL .. "?" .. table.concat(parts, "&")
end

--- The URL for one problem (nil when it is not one of ours). `names`, and always Report.Names(),
--- are replaced with <me>. Longer than MAX_URL: stack lines go first, from the bottom, then the
--- message is cut; each trim says "(trimmed)".
function Report.Url(problem, names)
    local label = Report.Label(problem)
    if not label then
        return nil
    end
    local all = Report.Names()
    for _, name in ipairs(names or {}) do
        all[#all + 1] = name
    end
    local Formats = ns.Formats
    local parts = Formats.Parts(problem, all)

    local message, messageTrimmed = parts.message, false
    local lines, stackTrimmed = {}, false
    for line in string.gmatch(parts.stack or "", "[^\n]+") do
        if #lines < Report.STACK_LINES then
            lines[#lines + 1] = line
        else
            stackTrimmed = true
        end
    end

    local function build()
        parts.message = message .. (messageTrimmed and (" " .. Report.TRIMMED) or "")
        local stack = table.concat(lines, "\n")
        if stackTrimmed then
            stack = stack == "" and Report.TRIMMED or (stack .. "\n" .. Report.TRIMMED)
        end
        parts.stack = stack ~= "" and stack or nil
        return query({
            { "template", Report.TEMPLATE },
            { "title", Report.Cut(label .. ": " .. parts.words, Report.TITLE_MAX) },
            { "addon", label },
            { "addon-version", Report.Version(readable(problem.addon)) },
            { "client", Report.Client() },
            { "what", Formats.Markdown(parts, { expected = true }) },
        })
    end

    local url = build()
    while #url > Report.MAX_URL do
        if #lines > 0 then
            lines[#lines] = nil
            stackTrimmed = true
        else
            -- Each byte cut takes at least one character off the URL; leave room for the marker.
            message = Report.Cut(message, math.max(0, #message - (#url - Report.MAX_URL) - 32))
            messageTrimmed = true
        end
        url = build()
        if message == "" and #lines == 0 and #url > Report.MAX_URL then
            break -- cannot happen with the fixed parts' sizes, but never loop forever
        end
    end
    if ns.Capture.IsSecret(url) then
        return nil
    end
    return url
end

--- What to do with the link, for a Mac client (isMac) or any other.
function Report.Hint(isMac)
    return "Press "
        .. (isMac and "Command+C" or "Ctrl+C")
        .. " to copy it, then paste it into your browser's address bar. Check the form, add your steps, "
        .. "and submit. Nothing is sent until you submit, and you need a GitHub account."
end

--- Report.Hint for this client (Ctrl+C when IsMacClient is missing).
function Report.ClientHint()
    local isMac = type(IsMacClient) == "function" and IsMacClient() == true
    return Report.Hint(isMac)
end
