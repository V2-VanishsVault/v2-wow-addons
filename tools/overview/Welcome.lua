-- One window for the welcome, the news and the overlaps of all our AddOns (ADR-0198). The plan is
-- docs/plan/welcome-and-overlaps.md.
--
-- Each AddOn ships this same file. LibStub keeps the newest copy, and that one makes the window. An AddOn gives it an
-- offer (its Welcome/Offer.lua), and the window asks nothing else of it:
--
--   form = 1, id = its folder, title, order, icon, command = "/dui lustre", mascot = { file, right, width, height }
--   words = { headline, cover, pages, news }   generated, Welcome/Words.lua
--   late = true                 its saved table is only settled at the login
--   Try(fn, ...), Say(text)     the AddOn's own: an error goes to the game's handler, in its name
--   Kit(plain)                  makes { Skin, Text, Card, Rule, Button, Label, Switch, Choice, Close, Paint }
--                               or nil where it has no such look. plain = true: it has one without DaylightUI
--   Saved() / Save(table)       what was seen: { form, welcomed, page, seen, news, asked }
--   Old()                       true for a player who had the AddOn before there was a welcome
-- and, where it has them:
--   Ready()                     false: no welcome by itself yet, and only the cover when the player asks
--   Cover()                     other words for the cover
--   Get(key) / Set(key, value)  a setting; Switched(feature, on) after a switch in the window
--   Why(feature)                the reason while it cannot run
--   Act(name) / Can(name)       what a button of its own does (true: it opened a window, and Away() tells when that
--                               is closed), and whether it can now
--   Open(page, key) / Away()    opens its settings; true while they are open
--   Busy()                      "setup" or "options" while DaylightUI shows that
--   Question()                  { id, title, text, answers = { { label, click } } }, or nil
--   Overlaps()                  a list of rows, as the plan describes them
--                               (also keys = the settings that switch ours on, ids = when it stands for several,
--                               line() = its own words for chat, quiet = it says so itself at a login)
--   Answer(row) / Keep(row, answer)   the saved answer: { side = "ours" | "theirs" | "understood", was = ... }
--   Forget()                    drops the answers about AddOns that are gone
--
-- A newer window must read every older offer. What changes here raises the number: `bun scripts/welcome.ts build`.
-- While nothing is due there is no frame and no timer of ours.
local LIB, NUMBER = "V2Welcome-1.0", 0

if type(LibStub) ~= "table" then
    return
end
-- Before NewLibrary, because the call itself raises the number: no copy takes over once there is a window.
local before = LibStub:GetLibrary(LIB, true)
if before and before.frame then
    return
end
local lib = LibStub:NewLibrary(LIB, NUMBER)
if not lib then
    return
end

lib.offers = lib.offers or {} -- by folder
lib.state = lib.state or {}
local S = lib.state -- hooked, reload, checked, othersAt, asked (another AddOn asked in this login), session

local WIDTH, HEIGHT, PAD, GAP = 720, 560, 16, 12
local HEAD, FOOT = 46, 46
local INNER = WIDTH - 2 * PAD
local ROOM = HEIGHT - HEAD - FOOT - 2 * GAP
local PICTURE_WIDE, PICTURE_HIGH = 256, 128
local AFTER, AFTER_GLOWEY = 5, 14 -- seconds after the loading screen
local STILL, CALM, PATIENCE = 3, 6, 600
local NEWS_ON_PAGE, NEWS_PAGES = 3, 4

-- Windows of DaylightUI, of Daylight Autoloot and of Glowey's plugins that come at a login and tell nobody in another
-- way. true: it asks about overlaps, so we do not ask in the same login.
local THEIR_WINDOWS = {
    DaylightUIAsk = true,
    DaylightUIQuestieChoice = true,
    DaylightAutolootConflictsFrame = true,
    GloweyClashWindow = true,
    DaylightUITour = false,
    DaylightUITourAsk = false,
    DaylightAutolootWhatsNewFrame = false,
    DaylightAutolootSourceDialog = false,
    DaylightAutolootGearPopup = false,
    DaylightAutolootGearSourceDialog = false,
}
-- Names of Enum.PlayerInteractionType.
local AT_WORK = {
    "Gossip",
    "QuestGiver",
    "Merchant",
    "Vendor",
    "TaxiNode",
    "Trainer",
    "Banker",
    "GuildBanker",
    "MailInfo",
    "Auctioneer",
}

local render, follow, stop -- each needs another

--------------------------------------------------------------------------------------------------------------------
-- The offers
--------------------------------------------------------------------------------------------------------------------

local function sorted()
    local list = {}
    for _, offer in pairs(lib.offers) do
        list[#list + 1] = offer
    end
    table.sort(list, function(a, b)
        local x, y = a.order or 99, b.order or 99
        return x < y or x == y and a.id < b.id
    end)
    return list
end

-- One function of an offer. Its error is reported by that AddOn, and its chapter is left out from then on.
local function ask(offer, name, ...)
    local fn = offer[name]
    if offer.broken or type(fn) ~= "function" then
        return nil
    end
    local ok, first, second = offer.Try(fn, ...)
    if not ok then
        offer.broken = true
        return nil
    end
    return first, second
end

-- One function of a row. An error there is no reason to drop the rest.
local function run(offer, fn, ...)
    if type(fn) ~= "function" then
        return false
    end
    return offer.Try(fn, ...)
end

-- Runs the window's own code for the game: a click, an event or a timer.
local function guarded(fn)
    return function(...)
        local first = sorted()[1]
        if first then
            return first.Try(fn, ...)
        end
    end
end

local function newest(offer)
    local most = 0
    for _, release in ipairs(offer.words.news or {}) do
        most = math.max(most, release.number)
    end
    return most
end

--- Gives the offer's saved table, and makes it at the first load.
function lib.Load(offer)
    if offer.db or offer.broken then
        return offer.db
    end
    local db = ask(offer, "Saved")
    if type(db) ~= "table" then
        -- Somebody who had the AddOn before this existed needs no welcome, and gets the next news.
        db = { form = 1, welcomed = ask(offer, "Old") == true, seen = 0, news = true, asked = {} }
        ask(offer, "Save", db)
    end
    if type(db.asked) ~= "table" then
        db.asked = {}
    end
    if type(db.seen) ~= "number" then
        db.seen = 0
    end
    offer.db = db
    return db
end

local function usable(offer)
    return not offer.broken and lib.Load(offer) ~= nil and not offer.broken
end

local function hook()
    if S.hooked or type(EventUtil.RegisterOnceFrameEventAndCallback) ~= "function" then
        return
    end
    S.hooked = true
    -- The game's own helper listens once, so that we need no frame for it.
    EventUtil.RegisterOnceFrameEventAndCallback("PLAYER_ENTERING_WORLD", function(_, reload)
        S.reload = reload == true
    end)
    EventUtil.RegisterOnceFrameEventAndCallback("LOADING_SCREEN_DISABLED", function()
        C_Timer.After(type(DaylightGuides) == "table" and AFTER_GLOWEY or AFTER, function()
            lib.Check()
        end)
    end)
end

--- An AddOn's offer. At file scope, in its last file.
function lib.Add(offer)
    lib.offers[offer.id] = offer
    if type(EventUtil) ~= "table" then
        return -- the commands still work
    end
    if not offer.late then
        EventUtil.ContinueOnAddOnLoaded(offer.id, function()
            lib.Load(offer)
        end)
    end
    hook()
end

--------------------------------------------------------------------------------------------------------------------
-- Overlaps and the question which guide
--------------------------------------------------------------------------------------------------------------------

local function idsOf(row)
    return row.ids or { row.id }
end

local function markAsked(offer, ids, value)
    for _, id in ipairs(ids) do
        offer.db.asked[id] = value or offer.db.asked[id] or true
    end
end

local function unasked(offer, ids)
    for _, id in ipairs(ids) do
        if offer.db.asked[id] == nil then
            return true
        end
    end
    return false
end

-- How a row stands: { offer, row, answer, due, open, new, now }, or nil while there is nothing to say about it.
-- open: both act, and this character has not settled it. new: and the window has not asked yet.
local function look(offer, row)
    local ok, due = run(offer, row.Due)
    due = ok and due == true
    local answer = ask(offer, "Answer", row)
    if not due then
        local known, there = run(offer, row.Present)
        if not (answer and known and there == true) then
            return nil
        end
    end
    local entry = { offer = offer, row = row, answer = answer, due = due, side = answer and answer.side }
    entry.open = due and entry.side ~= "theirs" and entry.side ~= "understood"
    entry.now = entry.side == "ours" and not due and "ours" or "theirs"
    entry.new = false
    if entry.open and unasked(offer, idsOf(row)) then
        local fine, may = true, true
        if row.Ask then
            fine, may = run(offer, row.Ask)
        end
        entry.new = fine and may ~= false
        entry.hushed = not entry.new -- not a word about it yet
    end
    return entry
end

local function entries()
    local list = {}
    for _, offer in ipairs(sorted()) do
        if usable(offer) then
            for _, row in ipairs(ask(offer, "Overlaps") or {}) do
                local entry = look(offer, row)
                if entry then
                    list[#list + 1] = entry
                end
            end
        end
    end
    return list
end

-- The questions which guide: { offer, question, new }.
local function questions()
    local list = {}
    for _, offer in ipairs(sorted()) do
        local question = usable(offer) and ask(offer, "Question")
        if question then
            list[#list + 1] = { offer = offer, question = question, new = unasked(offer, { question.id }) }
        end
    end
    return list
end

local function anyNew()
    for _, list in ipairs({ questions(), entries() }) do
        for _, one in ipairs(list) do
            if one.new then
                return true
            end
        end
    end
    return false
end

local function join(names)
    local last = table.remove(names)
    return #names > 0 and table.concat(names, ", ") .. " and " .. last or last
end

-- One line in chat for each AddOn of ours that has a choice open. atLogin leaves out a row that says so itself.
local function remind(rows, asks, atLogin)
    local byOffer = {}
    for _, entry in ipairs(rows) do
        if entry.open and not entry.hushed and not (atLogin and entry.row.quiet) then
            local offer = entry.offer
            local said = entry.row.line and { run(offer, entry.row.line) }
            if said and said[1] and said[2] then
                offer.Say(said[2] .. " Type " .. offer.command .. " overlaps to choose.")
            else
                byOffer[offer] = byOffer[offer] or {}
                table.insert(byOffer[offer], entry.row.feature .. " (" .. entry.row.rival .. ")")
            end
        end
    end
    for _, offer in ipairs(sorted()) do
        if byOffer[offer] then
            offer.Say(
                "Another AddOn does the same work: "
                    .. join(byOffer[offer])
                    .. ". Type "
                    .. offer.command
                    .. " overlaps to choose."
            )
        end
    end
    for _, one in ipairs(asks) do
        one.offer.Say("You have not picked a guide yet. Type " .. one.offer.command .. " overlaps to choose.")
    end
end

--------------------------------------------------------------------------------------------------------------------
-- The pages of a session
--------------------------------------------------------------------------------------------------------------------

local function short(version)
    return (string.gsub(version, "^(%d+%.%d+)%.0$", "%1"))
end

local function welcomePages(offer)
    local pages = { { kind = "cover", title = "Welcome" } }
    if ask(offer, "Ready") ~= false then
        for _, page in ipairs(offer.words.pages) do
            pages[#pages + 1] = { kind = "features", title = page.title, features = page.features }
        end
    end
    return pages
end

-- The releases after this number, newest first, up to three features on a page.
local function newsPages(offer, after)
    local releases = {}
    for _, release in ipairs(offer.words.news or {}) do
        if release.number > after then
            releases[#releases + 1] = release
        end
    end
    table.sort(releases, function(a, b)
        return a.number > b.number
    end)
    local pages, more = {}, false
    for _, release in ipairs(releases) do
        for from = 1, #release.features, NEWS_ON_PAGE do
            if #pages == NEWS_PAGES then
                more = true
                break
            end
            local page = {
                kind = "news",
                title = "New in " .. offer.title .. " " .. short(release.version),
                features = {},
            }
            for i = from, math.min(from + NEWS_ON_PAGE - 1, #release.features) do
                page.features[#page.features + 1] = release.features[i]
            end
            pages[#pages + 1] = page
        end
    end
    if more then
        pages[#pages].more = "There is more. The release notes on the AddOn's page list everything."
    end
    return pages
end

local function addChapter(session, offer, kind, pages)
    if #pages == 0 or offer.broken then
        return
    end
    local chapter = { offer = offer, kind = kind, first = #session.pages + 1 }
    session.chapters[#session.chapters + 1] = chapter
    for i, page in ipairs(pages) do
        page.offer, page.chapter, page.number = offer, chapter, i
        session.pages[#session.pages + 1] = page
    end
end

local function isNewHere(session, offer)
    for _, chapter in ipairs(session.chapters) do
        if chapter.offer == offer and chapter.kind == "welcome" and not session.manual then
            return true
        end
    end
    return false
end

-- Which side is picked before the click: what runs now. Ours only for what was just turned on, or while our AddOn is
-- new in this login, or when the player picked it on another character.
local function firstPick(session, entry)
    local offer, row = entry.offer, entry.row
    local known = offer.db.asked[idsOf(row)[1]]
    if not entry.answer and (known == "ours" or known == "theirs") then
        entry.elsewhere = known
        return known
    elseif entry.answer then
        return entry.now
    end
    if session.later and entry.new then
        return "ours" -- turned on on its own page, a moment ago
    end
    for _, key in ipairs(row.keys or {}) do
        if session.on[key] then
            return "ours"
        end
    end
    return isNewHere(session, offer) and "ours" or "theirs"
end

-- The rows of this session's page. Once it has shown they stay, so that an error or an answer keeps its place.
local function rowsOf(session)
    if session.rows then
        return session.rows
    end
    local list, new = {}, false
    for _, entry in ipairs(entries()) do
        new = new or entry.new
        if session.all or (session.later and entry.new) or (not session.later and entry.open) then
            entry.pick = firstPick(session, entry)
            list[#list + 1] = entry
        end
    end
    if not session.all and not new then
        return {}
    end
    return list
end

-- All pages there are now. The questions come last, and go by what the player has just turned on.
local function pagesNow(session)
    local pages = {}
    for i, page in ipairs(session.pages) do
        pages[i] = page
    end
    if session.silent then
        return pages
    end
    for _, one in ipairs(questions()) do
        if session.all or one.new then
            pages[#pages + 1] = {
                kind = "guide",
                title = one.question.title,
                offer = one.offer,
                question = one.question,
            }
        end
    end
    local rows = rowsOf(session)
    if #rows > 0 or (session.all and #pages == 0) then
        local offer = rows[1] and rows[1].offer or session.offer
        pages[#pages + 1] = { kind = "overlaps", title = "Overlaps with other AddOns", offer = offer, rows = rows }
    end
    return pages
end

--------------------------------------------------------------------------------------------------------------------
-- When it shows
--------------------------------------------------------------------------------------------------------------------

-- The answer of a game function that may be missing. A value we may not read counts as yes: then we wait.
local function yes(fn, ...)
    if type(fn) ~= "function" then
        return false
    end
    local value = fn(...)
    return issecretvalue(value) or value == true
end

local function visible(name)
    local frame = _G[name]
    return type(frame) == "table"
        and type(frame.IsVisible) == "function"
        and type(frame.IsForbidden) == "function"
        and not frame:IsForbidden()
        and frame:IsVisible()
        and frame:GetAlpha() > 0.05
end

-- "options" or "setup" while DaylightUI shows that, as any of our AddOns can tell.
local function daylightShows()
    for _, offer in ipairs(sorted()) do
        local what = ask(offer, "Busy")
        if what then
            return what
        end
    end
end

-- True while another AddOn shows a window that the player should see first.
local function othersAsk()
    local up = daylightShows() == "setup"
    for name, overlaps in pairs(THEIR_WINDOWS) do
        if visible(name) then
            up = true
            S.asked = S.asked or overlaps
        end
    end
    -- Glowey's plugins tell each other here that one of their windows is up: its name -> true. We only read it.
    if type(DaylightGuides) == "table" then
        for _, shown in pairs(DaylightGuides) do
            up = up or shown and true or false
        end
    end
    if up then
        S.othersAt = GetTime()
    end
    return up
end

local function atWork()
    local kinds = Enum and Enum.PlayerInteractionType
    local is = C_PlayerInteractionManager and C_PlayerInteractionManager.IsInteractingWithNpcOfType
    if type(kinds) ~= "table" then
        return false
    end
    for _, name in ipairs(AT_WORK) do
        if kinds[name] and yes(is, kinds[name]) then
            return true
        end
    end
    return false
end

-- What keeps the window away, opened or not.
local function blocked(session)
    if session.fighting or session.loading or InCombatLockdown() or othersAsk() then
        return true
    end
    if session.away then
        if ask(session.away, "Away") == true then
            return true
        end
        session.away = nil
    end
    return not session.manual and daylightShows() == "options"
end

-- True when the player has nothing else to do, for a window that comes by itself.
local function quiet(session)
    local now = GetTime()
    if yes(IsPlayerMoving) and not yes(UnitOnTaxi, "player") then
        session.movedAt = now
    end
    if yes(IsInInstance) or yes(UnitIsDeadOrGhost, "player") or atWork() then
        return false
    end
    return (session.opened or now - (S.othersAt or -CALM) >= CALM) and now - (session.movedAt or -STILL) >= STILL
end

local function isUp()
    return lib.frame ~= nil and lib.frame:IsShown()
end

-- Once a second while there is something to show, and after each event.
function follow()
    local session = S.session
    if not session then
        return
    end
    if blocked(session) then
        lib.Hide()
    elseif not isUp() then
        if S.asked and not session.manual and not session.later then
            session.silent = true -- another AddOn has asked about overlaps in this login
        end
        if session.manual or quiet(session) then
            render()
        elseif not session.opened and GetTime() - session.since > PATIENCE then
            stop()
        end
    end
end

local function onEvent(_, event)
    local session = S.session
    if not session then
        return
    end
    if event == "LOADING_SCREEN_ENABLED" then
        session.loading = true
    elseif event == "LOADING_SCREEN_DISABLED" then
        session.loading = false
    elseif event == "PLAYER_REGEN_ENABLED" then
        session.fighting = false
    else
        session.fighting = true
        if isUp() then
            session.fights = session.fights + 1
            if session.fights > 1 then
                local offer = session.at and pagesNow(session)[session.at] and pagesNow(session)[session.at].offer
                stop()
                offer = offer or session.offer or sorted()[1]
                offer.Say(
                    session.manual and "The window closed because of a fight. Open it again when you like."
                        or "The window closed because of a fight. It goes on at your next login."
                )
                return
            end
        end
    end
    follow()
end

local function start(session)
    if S.session then
        stop()
    end
    session.since, session.fights, session.picks, session.on = GetTime(), 0, {}, {}
    session.was, session.far, session.at = {}, 0, session.at or 1
    session.fighting, session.loading = InCombatLockdown(), false
    S.session = session
    if not lib.events then
        lib.events = CreateFrame("Frame")
    end
    lib.events:SetScript("OnEvent", guarded(onEvent))
    for _, event in ipairs({
        "LOADING_SCREEN_ENABLED",
        "LOADING_SCREEN_DISABLED",
        "PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED",
    }) do
        lib.events:RegisterEvent(event)
    end
    session.ticker = C_Timer.NewTicker(1, guarded(follow))
    follow()
end

-- Ends the session, and remembers nothing: what was not finished comes again.
function stop()
    local session = S.session
    S.session = nil
    if session and session.ticker then
        session.ticker:Cancel()
    end
    if lib.events then
        lib.events:UnregisterAllEvents()
    end
    lib.Hide()
end

local function blank()
    return { chapters = {}, pages = {}, picks = {}, on = {} }
end

--- Some seconds after a login or a reload: what is due? Then the window waits for a quiet moment.
lib.Check = guarded(function()
    S.checked = true
    local session = blank()
    for _, offer in ipairs(sorted()) do
        if usable(offer) then
            ask(offer, "Forget")
            local db = offer.db
            if not db.welcomed then
                if ask(offer, "Ready") ~= false then
                    addChapter(session, offer, "welcome", welcomePages(offer))
                end
            elseif newest(offer) > db.seen then
                if db.news == false then
                    db.seen = newest(offer) -- turned off: these do not come back in a heap later
                else
                    addChapter(session, offer, "news", newsPages(offer, db.seen))
                end
            end
        end
    end
    local first = session.chapters[1]
    if first and first.kind == "welcome" then
        -- A reload or a logout in the middle: on at the same page.
        local page = first.offer.db.page
        session.at = type(page) == "number" and math.max(1, math.min(page, #session.pages)) or 1
    end
    local asks = anyNew()
    if not asks and not S.reload then
        remind(entries(), questions(), true)
    end
    if first or asks then
        start(session)
    end
end)

--- Something changed that may bring a new question: a feature that the player has just turned on, or an AddOn that came
--- late. The window waits until the options are closed.
function lib.Changed()
    if not S.checked or S.session or S.waiting then
        return
    end
    S.waiting = true
    C_Timer.After(
        0,
        guarded(function()
            S.waiting = false
            if S.session or not anyNew() then
                return
            end
            local session = blank()
            session.later = true
            start(session)
        end)
    )
end

--- The player opens it: what = "welcome", "news" or "overlaps". Returns false for another word.
function lib.Open(id, what)
    local offer = lib.offers[id]
    if not offer or not (what == "welcome" or what == "news" or what == "overlaps") then
        return false
    end
    guarded(function()
        if not usable(offer) then
            return
        end
        local session = blank()
        session.manual, session.offer = true, offer
        if what == "welcome" then
            addChapter(session, offer, "welcome", welcomePages(offer))
            session.silent = true
        elseif what == "news" then
            addChapter(session, offer, "news", newsPages(offer, 0))
            session.silent = true
            if #session.pages == 0 then
                offer.Say("There is no news yet.")
                return
            end
        else
            session.all = true
        end
        if InCombatLockdown() then
            offer.Say("You are in a fight. The window opens when it ends.")
        end
        start(session)
    end)()
    return true
end

--- Whether the news comes by itself after an update, and the switch for it.
function lib.NewsOn(id)
    local offer = lib.offers[id]
    return offer ~= nil and usable(offer) and offer.db.news ~= false
end
function lib.SetNews(id, on)
    local offer = lib.offers[id]
    if offer and usable(offer) then
        offer.db.news = on == true
    end
end

--- True while a question about this row is still to come, or was settled for theirs. For an AddOn that would else say
--- the same in chat.
function lib.Settles(id, row)
    local offer = lib.offers[id]
    if not offer or not usable(offer) then
        return false
    end
    local answer = ask(offer, "Answer", row)
    return answer ~= nil and answer.side == "theirs" or S.hooked == true and unasked(offer, idsOf(row))
end

--------------------------------------------------------------------------------------------------------------------
-- Leaving
--------------------------------------------------------------------------------------------------------------------

local function markSeen(chapter)
    local offer = chapter.offer
    if offer.broken or ask(offer, "Ready") == false then
        return -- Guide Tandem without a guide: its welcome comes with the first guide
    end
    local db = offer.db
    if chapter.kind == "welcome" then
        db.welcomed, db.page = true, nil
    end
    db.seen = math.max(db.seen, newest(offer))
end

-- "Not now", X or Escape on a page that asks: not by itself again.
local function notNow(page)
    if page.kind == "guide" then
        markAsked(page.offer, { page.question.id })
        remind({}, { page })
    elseif page.kind == "overlaps" then
        local open = {}
        for _, entry in ipairs(page.rows) do
            markAsked(entry.offer, idsOf(entry.row))
            if entry.open and not entry.done then
                open[#open + 1] = entry
            end
        end
        remind(open, {})
    end
end

-- The player is through, or leaves. All chapters count as seen, and chat names those that were not reached.
local function finish()
    local session = S.session
    local page = session.shown
    local missed = {}
    for _, chapter in ipairs(session.chapters) do
        markSeen(chapter)
        if chapter.first > session.far then
            missed[#missed + 1] = chapter.offer.title .. " (" .. chapter.offer.command .. " " .. chapter.kind .. ")"
        end
    end
    stop()
    if #missed > 0 then
        session.chapters[1].offer.Say("Not seen yet: " .. join(missed) .. ".")
    end
    return page
end

local function leave()
    local due = S.session.reloadDue
    local page = finish()
    if page then
        notNow(page)
    end
    if due then -- a change was made, beside one that failed
        sorted()[1].Say("Type /reload to finish the change you made.")
    end
end

local function go(step)
    local session = S.session
    session.at = math.max(1, session.at + step)
    session.scrolled = nil
    if session.at > #pagesNow(session) then
        finish()
    else
        render()
    end
end

local function goTo(at)
    local session = S.session
    session.at, session.scrolled = at, nil
    render()
end

-- The button of the overlaps page. Each change is read back (the row does that). Returns true when the game should
-- reload now: never in a click where a change failed.
local function apply()
    local session = S.session
    local page = session and session.shown
    if not page or page.kind ~= "overlaps" then
        return false
    end
    session.rows = page.rows
    local failed, reload = false, session.reloadDue == true
    for _, entry in ipairs(page.rows) do
        local offer, row = entry.offer, entry.row
        if row.ours then
            local was = entry.answer and entry.answer.was
            local ok, done, more = true, true, nil
            if entry.pick ~= entry.now then
                if entry.pick == "ours" then
                    ok, done, more = run(offer, row.ours.Use)
                    was = more
                elseif entry.side == "ours" and row.ours.Back then
                    ok, done, more = run(offer, row.ours.Back, was)
                elseif row.theirs.Use then
                    ok, done, more = run(offer, row.theirs.Use)
                end
                if ok and done then
                    reload = reload or row.ours.reload == true
                end
            end
            if ok and done then
                local answer = { side = entry.pick, was = entry.pick == "ours" and was or nil }
                ask(offer, "Keep", row, answer)
                markAsked(offer, idsOf(row), entry.pick)
                entry.answer, entry.side, entry.now = answer, entry.pick, entry.pick
                entry.done, entry.failed = true, nil
            else
                failed = true
                entry.failed = type(more) == "string" and more
                    or "This did not work. Change it in the settings of " .. row.rival .. "."
                entry.pick = entry.now
            end
        else
            markAsked(offer, idsOf(row)) -- nothing to choose: it has been shown, and "Understood" is the answer
        end
    end
    session.reloadDue = reload
    if failed then
        return false
    end
    finish()
    return reload
end

--------------------------------------------------------------------------------------------------------------------
-- The key for a reload
--------------------------------------------------------------------------------------------------------------------

-- The game refuses C_UI.Reload from an AddOn, also in a click. So over our button lies one of the game's own secure
-- kind, which types /reload in the player's click. It is protected, and so is what it is anchored to: it lets go of our
-- window before a fight locks both. It is unseen, so it is there only while the mouse is on that button.
local key, reloads
local clicking = false -- between its PreClick and its PostClick, where it has to stay

local function afterReload()
    if reloads then
        C_Timer.After(1, function() -- still here: the game did not do it
            sorted()[1].Say("Type /reload to finish.")
        end)
    elseif S.session then
        render()
    end
end

local setKey

local function buildKey()
    key = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    key:Hide()
    key:SetFrameStrata("FULLSCREEN_DIALOG") -- one above the window's
    key:RegisterForClicks("LeftButtonUp")
    key:SetAttribute("type", "macro")
    key:SetAttribute("useOnKeyDown", false) -- else a setting of the player's may ignore the click
    key:SetScript(
        "PreClick",
        guarded(function(self)
            clicking, reloads = true, false -- an error in apply() must not reload
            self:SetAttribute("macrotext", nil) -- nor what an earlier click left here
            reloads = apply()
            self:SetAttribute("macrotext", reloads and "/reload" or nil)
        end)
    )
    key:SetScript(
        "PostClick",
        guarded(function()
            clicking = false
            setKey(nil)
            afterReload()
        end)
    )
    key:SetScript(
        "OnLeave",
        guarded(function()
            setKey(nil)
        end)
    )
    lib.key = key
end

function setKey(button)
    -- Our window closes in the key's own click. Nobody promises that the game still runs the macro of a hidden button.
    if clicking or InCombatLockdown() or not button and not (key and key:IsShown()) then
        return
    end
    if not key then
        buildKey()
    end
    key:Hide()
    key:ClearAllPoints()
    if button then
        key:SetAllPoints(button)
        key:Show()
    end
end

--------------------------------------------------------------------------------------------------------------------
-- The window
--------------------------------------------------------------------------------------------------------------------

local kit -- the look: of the first offer whose one works
local W = {} -- the parts of the window

local function heightOf(text, least)
    local height = text:GetStringHeight()
    if issecretvalue(height) or type(height) ~= "number" or height <= 0 then
        return least
    end
    return math.ceil(height)
end

-- Puts words into a text, or hides it. Gives the height they take.
local function write(text, words, width, least)
    text:SetShown(words ~= nil)
    if not words then
        return 0
    end
    text:SetWidth(width)
    text:SetText(words)
    return heightOf(text, least or 14)
end

local function at(region, x, y)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", region:GetParent(), "TOPLEFT", x, -y)
end

local function newText(parent, size, color)
    local text = kit.Text(parent, size, color)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)
    return text
end

-- Frames are kept and used again: the game never gives one back.
local function pool(make)
    local list = { used = 0 }
    function list.Next()
        list.used = list.used + 1
        list[list.used] = list[list.used] or make()
        list[list.used]:Show()
        return list[list.used]
    end
    function list.Clear()
        for _, one in ipairs(list) do
            one:Hide()
        end
        list.used = 0
    end
    return list
end

local function openSettings(offer, page, setting)
    local session = S.session
    session.away = offer
    if ask(offer, "Open", page, setting) == false then
        session.away = nil
        offer.Say("That page could not be opened.")
        return
    end
    lib.Hide()
end

local function isOn(offer, feature)
    local value = ask(offer, "Get", feature.switch.key)
    return value ~= nil and value ~= feature.switch.off
end

local function flip(offer, feature)
    local session, switch = S.session, feature.switch
    local on = not isOn(offer, feature)
    if on then
        local was = session.was[switch.key]
        ask(offer, "Set", switch.key, was == nil and switch.on or was)
    else
        session.was[switch.key] = ask(offer, "Get", switch.key) -- a holiday the player had picked comes back
        ask(offer, "Set", switch.key, switch.off)
    end
    session.on[switch.key] = on or nil
    ask(offer, "Switched", feature, on)
    if not session.reloadDue then
        session.rows = nil -- the player went back from the overlaps: this may bring a row, or take one away
    end
    render()
end

-- One feature: its picture if there is one, the title with its control at the right, a sentence and a note.
local function newCard()
    local card = CreateFrame("Frame", nil, W.inner)
    card:SetWidth(INNER)
    kit.Card(card)
    card.picture = card:CreateTexture(nil, "ARTWORK")
    card.picture:SetSize(PICTURE_WIDE, PICTURE_HIGH)
    card.picture:SetPoint("LEFT", card, "LEFT", 0, 0)
    card.title = newText(card, "head", "VALUE")
    card.words = newText(card, "body", "TEXT")
    card.note = newText(card, "small", "LABEL")
    card.switch = kit.Switch(
        card,
        guarded(function()
            flip(card.offer, card.feature)
        end)
    )
    card.button = kit.Button(
        card,
        "Open settings",
        guarded(function()
            local offer, feature = card.offer, card.feature
            if card.acts then
                if ask(offer, "Act", feature.button.act) == true then
                    S.session.away = offer -- it opened a window, which ours would cover: ours comes back after it
                end
                follow()
            else
                openSettings(offer, feature.page, feature.switch and feature.switch.key)
            end
        end)
    )
    return card
end

local function fillCard(card, offer, feature, y)
    card.offer, card.feature = offer, feature
    local why = ask(offer, "Why", feature)
    local switch = feature.switch ~= nil and not why
    local act = feature.button
    if act and ask(offer, "Can", act.act) == false then
        act = nil
    end
    card.acts = act ~= nil
    card.switch.button:SetShown(switch)
    if switch then
        card.switch.Set(isOn(offer, feature))
    end
    local button = act ~= nil or feature.page ~= nil and not switch
    card.button:SetShown(button)
    if button then
        kit.Label(card.button, act and act.label or "Open settings")
    end
    card.picture:SetShown(feature.picture ~= nil)
    if feature.picture then
        card.picture:SetTexture(feature.picture)
    end
    local left = feature.picture and PICTURE_WIDE + PAD or PAD
    local wide = INNER - left - GAP
    local title = feature.kind and (feature.kind == "changed" and "Changed: " or "New: ") .. feature.title
        or feature.title
    local note = why or feature.note
    local words = math.max(24, write(card.title, title, wide - 130, 16)) + 4
    local notes = words + write(card.words, feature.text, wide) + 6
    local block = note and notes + write(card.note, note, wide, 12) or notes - 6
    card.note:SetShown(note ~= nil)
    -- As high as with a picture, and the words in the middle: three cards fill the page either way.
    local height = math.max(block + 2 * GAP, PICTURE_HIGH)
    local top = math.floor((height - block) / 2)
    at(card.title, left, top)
    at(card.words, left, top + words)
    at(card.note, left, top + notes)
    for _, control in ipairs({ card.switch.button, card.button }) do
        control:ClearAllPoints()
        control:SetPoint("TOPRIGHT", card, "TOPRIGHT", -GAP, -top)
    end
    card:SetHeight(height)
    at(card, 0, y)
    return height
end

local function showFeatures(page)
    local y = 0
    for _, feature in ipairs(page.features) do
        y = y + fillCard(W.cards.Next(), page.offer, feature, y) + GAP
    end
    at(W.more, 0, y)
    return y + write(W.more, page.more, INNER)
end

local function newLink()
    local link = CreateFrame("Button", nil, W.inner)
    link.title = newText(link, "body", "VALUE")
    link.names = newText(link, "small", "LABEL")
    local light = link:CreateTexture(nil, "BACKGROUND")
    light:SetAllPoints(link)
    light:SetColorTexture(1, 1, 1, 0.06)
    light:Hide()
    link:SetScript("OnEnter", function()
        light:Show()
    end)
    link:SetScript("OnLeave", function()
        light:Hide()
    end)
    link:SetScript("OnHide", function()
        light:Hide()
    end)
    link:SetScript(
        "OnClick",
        guarded(function()
            goTo(link.to)
        end)
    )
    return link
end

local function showCover(page)
    local offer, session = page.offer, S.session
    local mascot, left = offer.mascot, 0
    W.mascot:SetShown(mascot ~= nil)
    if mascot then
        W.mascot:SetTexture(mascot.file)
        W.mascot:SetTexCoord(0, mascot.right, 0, 1)
        W.mascot:SetSize(mascot.width, mascot.height)
        at(W.mascot, 0, GAP)
        left = mascot.width + 2 * PAD
    end
    local wide, y = INNER - left, GAP
    at(W.headline, left, y)
    y = y + write(W.headline, offer.words.headline, wide, 20) + GAP
    at(W.cover, left, y)
    y = y + write(W.cover, ask(offer, "Cover") or offer.words.cover, wide) + GAP + 4
    for i = page.chapter.first + 1, #session.pages do
        local other = session.pages[i]
        if other.chapter == page.chapter then
            local link, names = W.links.Next(), {}
            for n, feature in ipairs(other.features) do
                names[n] = feature.title
            end
            link.to = i
            link:SetWidth(wide)
            at(link, left, y)
            at(link.title, 8, 5)
            local height = 5 + write(link.title, other.title, wide - 16)
            at(link.names, 8, height + 2)
            height = height + 2 + write(link.names, table.concat(names, ", "), wide - 16, 12) + 5
            link:SetHeight(height)
            y = y + height + 4
        end
    end
    return math.max(y, mascot and mascot.height + GAP or 0)
end

local function showGuide(page)
    at(W.cover, 0, GAP)
    local y = GAP + write(W.cover, page.question.text, INNER) + PAD
    for i, answer in ipairs(page.question.answers) do
        local button = W.answers.Next()
        kit.Label(button, answer.label)
        button:SetWidth(300)
        at(button, 0, y)
        button.pick = function()
            S.session.scrolled = nil
            local ok = run(page.offer, answer.click)
            if ok then
                markAsked(page.offer, { page.question.id }, i)
            end
            -- The question is gone now, and the page behind it has its place.
            if S.session and S.session.at > #pagesNow(S.session) then
                finish()
            elseif S.session then
                render()
            end
        end
        y = y + 34
    end
    return y
end

local function newRow()
    local row = CreateFrame("Frame", nil, W.inner)
    row:SetWidth(INNER)
    row.heading = newText(row, "head", "TITLE")
    row.back = CreateFrame("Frame", nil, row)
    kit.Card(row.back)
    row.feature = newText(row.back, "body", "VALUE")
    row.now = kit.Text(row.back, "small", "LABEL")
    row.now:SetPoint("TOPRIGHT", row.back, "TOPRIGHT", -GAP, -GAP)
    row.why = newText(row.back, "small", "LABEL")
    row.does = newText(row.back, "body", "TEXT")
    local function choice(side)
        return kit.Choice(
            row.back,
            "",
            guarded(function()
                row.entry.pick = side
                render()
            end)
        )
    end
    row.ours, row.theirs = choice("ours"), choice("theirs")
    row.fine = kit.Button(
        row.back,
        "Understood",
        guarded(function()
            local entry = row.entry
            ask(entry.offer, "Keep", entry.row, { side = "understood" })
            markAsked(entry.offer, idsOf(entry.row), "understood")
            entry.side, entry.open, entry.done = "understood", false, true
            render()
        end)
    )
    row.all = kit.Button(
        row,
        "",
        guarded(function()
            for _, entry in ipairs(row.group) do
                entry.pick = "ours"
            end
            render()
        end)
    )
    row.all:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)
    return row
end

local function place(choice, x, y)
    at(choice.button, x, y)
    return x + choice.button:GetWidth() + 8
end

-- One row. heading = the rival's name above the first of its rows, group = those rows.
local function fillRow(frame, entry, group, y)
    local offer, row = entry.offer, entry.row
    local wide = INNER - 2 * GAP
    frame.entry, frame.group = entry, group
    at(frame.heading, 0, 2)
    local top = write(frame.heading, group and row.rival, INNER - 240, 18)
    local choices = 0
    for _, other in ipairs(group or {}) do
        choices = choices + (other.row.ours and other.offer == offer and 1 or 0)
    end
    frame.all:SetShown(choices > 1)
    if choices > 1 then
        kit.Label(frame.all, "Use " .. offer.title .. " for all of these")
    end
    top = group and math.max(top, 22) + 8 or 0
    at(frame.feature, GAP, GAP)
    local down = GAP + write(frame.feature, row.feature, wide - 260) + 4
    local words = row.why
    if entry.elsewhere then
        local name = entry.elsewhere == "ours" and offer.title or row.rival
        words = words .. " On your other characters: " .. name .. "."
    end
    at(frame.why, GAP, down)
    down = down + write(frame.why, words, wide, 12) + 8
    local has = row.ours ~= nil
    frame.ours.button:SetShown(has)
    frame.theirs.button:SetShown(has)
    frame.now:SetShown(has)
    frame.fine:SetShown(not has and entry.side ~= "understood")
    local does = row.where
    if has then
        frame.now:SetText("now: " .. (entry.now == "ours" and offer.title or row.rival))
        frame.ours.Label(offer.title .. ", suggested")
        frame.theirs.Label(row.rival)
        frame.ours.Set(entry.pick == "ours")
        frame.theirs.Set(entry.pick == "theirs")
        place(frame.theirs, place(frame.ours, GAP, down), down)
        down = down + 30
        does = row[entry.pick].does
    end
    at(frame.does, GAP, down)
    down = down + write(frame.does, entry.failed or does, wide)
    if frame.fine:IsShown() then
        at(frame.fine, GAP, down + 6)
        down = down + 32
    end
    down = down + GAP
    at(frame.back, 0, top)
    frame.back:SetSize(INNER, down)
    frame:SetHeight(top + down)
    at(frame, 0, y)
    return top + down
end

local function showOverlaps(page)
    local y = 0
    if #page.rows == 0 then
        at(W.cover, 0, GAP)
        return GAP + write(W.cover, "No other AddOn does the same work as one of ours right now.", INNER)
    end
    local groups, order = {}, {}
    for _, entry in ipairs(page.rows) do
        local rival = entry.row.rival
        if not groups[rival] then
            groups[rival] = {}
            order[#order + 1] = rival
        end
        table.insert(groups[rival], entry)
    end
    for _, rival in ipairs(order) do
        for i, entry in ipairs(groups[rival]) do
            y = y + fillRow(W.rows.Next(), entry, i == 1 and groups[rival] or nil, y) + 8
        end
        y = y + 6
    end
    return y
end

-- How many rows differ from now, and whether that takes a reload.
local function changes(page)
    local count, reload = 0, S.session.reloadDue == true
    for _, entry in ipairs(page.rows) do
        if entry.row.ours and entry.pick ~= entry.now then
            count = count + 1
            reload = reload or entry.row.ours.reload == true
        end
    end
    return count, reload
end

local function applyWords(page)
    local count, reload = changes(page)
    if count == 0 then
        return reload and "Reload for the rest" or "Keep it this way", reload
    end
    return "Change " .. count .. (reload and " and reload" or ""), reload
end

local function scrollTo(value)
    local most = math.max(0, W.high - ROOM)
    value = math.max(0, math.min(most, value))
    S.session.scrolled = value
    W.scroll:SetVerticalScroll(value)
    W.thumb:SetShown(most > 0)
    if most > 0 then
        local size = math.max(24, ROOM * ROOM / W.high)
        W.thumb:SetHeight(size)
        W.thumb:ClearAllPoints()
        W.thumb:SetPoint("TOPRIGHT", W.scroll, "TOPRIGHT", 10, -(ROOM - size) * value / most)
    end
end

-- SetPropagateKeyboardInput is refused in a fight and while any restriction on AddOns but the one on chat is on, as
-- in a PvP match. The keyboard stays off then, and the next page that is drawn tries again.
local function keysRefused()
    if InCombatLockdown() then
        return true
    end
    local active = C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive
    for name, kind in pairs(active and Enum.AddOnRestrictionType or {}) do
        if name ~= "Chat" and active(kind) then
            return true
        end
    end
    return false
end

local function onKey(self, pressed)
    if keysRefused() then
        self:EnableKeyboard(false)
        return
    end
    -- All keys but Escape go on to the game. So does Escape while the game's menu or a window of theirs is up.
    local forUs = pressed == "ESCAPE" and not visible("GameMenuFrame") and not othersAsk()
    self:SetPropagateKeyboardInput(not forUs)
    if forUs then
        leave()
    end
end

local function buildHead(frame)
    local head = CreateFrame("Frame", nil, frame)
    head:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    head:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -44, 0)
    head:SetHeight(HEAD)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function()
        frame:StartMoving()
    end)
    head:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
    end)
    W.icon = head:CreateTexture(nil, "ARTWORK")
    W.icon:SetSize(26, 26)
    W.icon:SetPoint("LEFT", head, "LEFT", PAD, 0)
    W.name = kit.Text(head, "title", "TITLE")
    W.name:SetPoint("LEFT", W.icon, "RIGHT", 10, 0)
    W.title = kit.Text(head, "body", "LABEL")
    W.title:SetPoint("BOTTOMLEFT", W.name, "BOTTOMRIGHT", 12, 1)
    W.close = kit.Close(frame, guarded(leave))
    W.close:SetPoint("CENTER", frame, "TOPRIGHT", -24, -HEAD / 2)
    local rule = kit.Rule(frame)
    rule:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -HEAD)
    rule:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD, -HEAD)
end

local function buildFoot(frame)
    local foot = CreateFrame("Frame", nil, frame)
    foot:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD, 0)
    foot:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -PAD, 0)
    foot:SetHeight(FOOT)
    W.foot = foot
    W.count = kit.Text(foot, "small", "LABEL")
    W.count:SetPoint("LEFT", foot, "LEFT", 0, 0)
    W.newsSwitch = kit.Switch(
        foot,
        guarded(function()
            local offer = S.session.shown.offer
            offer.db.news = offer.db.news == false
            render()
        end)
    )
    W.newsSwitch.button:SetPoint("LEFT", foot, "LEFT", 70, 0)
    W.newsWords = kit.Text(foot, "small", "TEXT")
    W.newsWords:SetPoint("LEFT", W.newsSwitch.button, "RIGHT", 8, 0)
    W.newsWords:SetText("Show what's new after updates")
    W.next = kit.Button(
        foot,
        "Next",
        guarded(function()
            go(1)
        end),
        true
    )
    W.next:SetPoint("RIGHT", foot, "RIGHT", 0, 0)
    W.apply = kit.Button(
        foot,
        "Keep it this way",
        guarded(function()
            reloads = false
            reloads = apply()
            afterReload()
        end),
        true
    )
    W.apply:SetPoint("RIGHT", foot, "RIGHT", 0, 0)
    W.apply:HookScript(
        "OnEnter",
        guarded(function(self)
            local page = S.session and S.session.shown
            if page and page.kind == "overlaps" and select(2, changes(page)) and not (key and key:IsShown()) then
                setKey(self)
            end
        end)
    )
    W.apply:HookScript(
        "OnLeave",
        guarded(function()
            if key and key:IsShown() and not key:IsMouseOver() then
                setKey(nil)
            end
        end)
    )
    W.later = kit.Button(foot, "Not now", guarded(leave))
    W.back = kit.Button(
        foot,
        "Back",
        guarded(function()
            go(-1)
        end)
    )
    W.skip = kit.Button(
        foot,
        "Skip",
        guarded(function()
            goTo(W.skip.to)
        end)
    )
    W.skip:SetPoint("LEFT", foot, "LEFT", 70, 0)
end

local function buildBody(frame)
    W.scroll = CreateFrame("ScrollFrame", nil, frame)
    W.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -HEAD - GAP)
    W.scroll:SetSize(INNER, ROOM)
    W.inner = CreateFrame("Frame", nil, W.scroll)
    W.inner:SetSize(INNER, ROOM)
    W.scroll:SetScrollChild(W.inner)
    W.scroll:EnableMouseWheel(true)
    W.scroll:SetScript(
        "OnMouseWheel",
        guarded(function(_, delta)
            scrollTo((S.session.scrolled or 0) - delta * 40)
        end)
    )
    W.thumb = frame:CreateTexture(nil, "ARTWORK")
    W.thumb:SetColorTexture(1, 1, 1, 0.25)
    W.thumb:SetWidth(3)
    W.mascot = W.inner:CreateTexture(nil, "ARTWORK")
    W.headline = newText(W.inner, "title", "TITLE")
    W.cover = newText(W.inner, "body", "TEXT")
    W.more = newText(W.inner, "small", "LABEL")
    W.cards, W.links, W.rows = pool(newCard), pool(newLink), pool(newRow)
    W.answers = pool(function()
        local button
        button = kit.Button(
            W.inner,
            "",
            guarded(function()
                button.pick()
            end)
        )
        return button
    end)
end

local function build()
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    frame:SetFrameStrata("FULLSCREEN") -- over DaylightUI's options, whose page can open it
    frame:SetToplevel(true)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    kit.Skin(frame)
    buildHead(frame)
    buildBody(frame)
    buildFoot(frame)
    frame:EnableKeyboard(false)
    frame:SetScript("OnKeyDown", guarded(onKey))
    frame:SetScript(
        "OnHide",
        guarded(function()
            frame:StopMovingOrSizing() -- a fight can take it away in the middle of a drag
            setKey(nil)
        end)
    )
    return frame
end

-- The look of the first AddOn whose one works. Then, without DaylightUI's, that of one that has a plain one.
local function makeFrame()
    for _, plain in ipairs({ false, true }) do
        for _, offer in ipairs(sorted()) do
            if not offer.broken and (not plain or offer.plain) then
                local ok, frame = offer.Try(function()
                    wipe(W)
                    kit = offer.Kit(plain)
                    return kit and build()
                end)
                if ok and frame then
                    lib.frame, lib.parts = frame, W
                    return true
                end
            end
        end
    end
    return false
end

local function layFoot(session, page, count)
    local overlaps = page.kind == "overlaps"
    W.count:SetText(count > 1 and session.at .. " of " .. count or "")
    W.newsSwitch.button:SetShown(page.kind == "news")
    W.newsWords:SetShown(page.kind == "news")
    if page.kind == "news" then
        W.newsSwitch.Set(page.offer.db.news ~= false)
    end
    local follows
    for _, chapter in ipairs(session.chapters) do
        if page.chapter and not follows and chapter.first > page.chapter.first then
            follows = chapter
        end
    end
    W.skip:SetShown(follows ~= nil and page.kind ~= "news")
    if follows then
        W.skip.to = follows.first
        kit.Label(W.skip, "Skip to " .. follows.offer.title)
    end
    W.next:SetShown(not overlaps)
    W.apply:SetShown(overlaps and #page.rows > 0)
    W.later:SetShown(overlaps or page.kind == "guide")
    W.back:SetShown(session.at > 1)
    local right = W.next
    if overlaps then
        kit.Label(W.apply, (applyWords(page)))
        kit.Label(W.later, #page.rows > 0 and "Not now" or "Close")
        right = W.apply
    else
        kit.Label(W.next, session.at == count and "Done" or "Next")
    end
    W.later:ClearAllPoints()
    W.later:SetPoint("RIGHT", right, "LEFT", -8, 0)
    W.back:ClearAllPoints()
    W.back:SetPoint("RIGHT", W.later:IsShown() and W.later or right, "LEFT", -8, 0)
    if page.kind == "guide" then
        W.next:Hide() -- a click on a guide goes on, and "Not now" leaves it open
        W.later:ClearAllPoints()
        W.later:SetPoint("RIGHT", W.foot, "RIGHT", 0, 0)
    end
end

local SHOW = { cover = showCover, features = showFeatures, news = showFeatures, guide = showGuide }
SHOW.overlaps = showOverlaps

-- A chapter whose AddOn raised an error while its page was drawn: without it from now on.
local function dropBroken(session)
    local pages, chapters = {}, {}
    for _, page in ipairs(session.pages) do
        if not page.offer.broken then
            pages[#pages + 1] = page
            if chapters[#chapters] ~= page.chapter then
                chapters[#chapters + 1] = page.chapter
                page.chapter.first = #pages
            end
        end
    end
    local lost = #session.pages - #pages
    session.pages, session.chapters = pages, chapters
    return lost > 0
end

local function keepPlace(session, page)
    session.far = math.max(session.far, session.at)
    session.shown, session.opened = page, true
    if session.manual then
        return
    end
    -- What lies behind counts as seen. A reload in the middle goes on at this page.
    for _, chapter in ipairs(session.chapters) do
        if not page.chapter or chapter.first < page.chapter.first then
            markSeen(chapter)
        end
    end
    if page.chapter and page.chapter.kind == "welcome" then
        page.offer.db.page = page.number
    end
end

function render()
    local session = S.session
    if not session or blocked(session) then
        return
    end
    if not lib.frame and not makeFrame() then
        stop()
        return
    end
    setKey(nil)
    local pages = pagesNow(session)
    local page = pages[session.at]
    if not page then
        finish()
        return
    end
    if page.kind == "overlaps" then
        session.rows = page.rows
    end
    local offer = page.offer
    W.icon:SetTexture(offer.icon)
    W.name:SetText(offer.title)
    W.title:SetText(page.title)
    for _, list in ipairs({ W.cards, W.links, W.rows, W.answers }) do
        list.Clear()
    end
    for _, region in ipairs({ W.mascot, W.headline, W.cover, W.more }) do
        region:Hide()
    end
    lib.frame:Show()
    W.high = SHOW[page.kind](page)
    kit.Paint() -- after it, for the parts it has just made
    if offer.broken and dropBroken(session) then
        session.at = math.max(1, math.min(session.at, #session.pages))
        return render()
    end
    W.inner:SetHeight(math.max(ROOM, W.high))
    scrollTo(session.scrolled or 0)
    layFoot(session, page, #pages)
    keepPlace(session, page)
    lib.frame:Raise()
    if keysRefused() then
        lib.frame:EnableKeyboard(false)
        return
    end
    lib.frame:SetPropagateKeyboardInput(true)
    -- If the game did not take that, the frame would swallow every key.
    lib.frame:EnableKeyboard(lib.frame:GetPropagateKeyboardInput() == true)
end

function lib.Hide()
    if isUp() then
        setKey(nil)
        lib.frame:EnableKeyboard(false)
        lib.frame:Hide()
    end
end
