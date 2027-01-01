-- Lightning Bug's chat line at login (Init.lua, ADR-0095): one line with the version at
-- PLAYER_LOGIN, at every login and /reload, before the blocked line when Lightning Bug is
-- blocked; /lbug loadmessage on|off turns it on and off, saved in LightningBugDB.settings.

local ADDON = "!LightningBug"
local PATTERN = "loaded%. /lbug shows errors%."

local function loadLines(session)
    local found = {}
    for i, line in ipairs(session:chat()) do
        if string.find(line, PATTERN) then
            found[#found + 1] = i
        end
    end
    return found
end

local function boot(saved)
    local session = Harness.new({ saved = saved })
    session:boot({ ADDON })
    return session, session.ns[ADDON]
end

local function slash(session, input)
    session.env.SlashCmdList.LIGHTNINGBUG(input)
end

describe("Lightning Bug's load line", function()
    it("prints once at PLAYER_LOGIN, with the version, after the chat prefix", function()
        local session = Harness.new()
        local ns = session:load(ADDON)
        assert.are.equal(0, #loadLines(session))
        session:fire("PLAYER_LOGIN")
        local at = loadLines(session)
        assert.are.equal(1, #at)
        assert.are.equal(
            "|cffffd35aLightning Bug|r: v" .. ns.VERSION .. " loaded. /lbug shows errors.",
            session:chat()[at[1]]
        )
        assert.matches("v0%.0%.0", session:chat()[at[1]])
        session:fire("PLAYER_ENTERING_WORLD", false, false)
        assert.are.equal(1, #loadLines(session))
    end)

    it("prints again after a /reload", function()
        local session = boot()
        local session2 = boot(session:logout())
        assert.are.equal(1, #loadLines(session2))
    end)

    it("is on by default; /lbug loadmessage off keeps it quiet at the next login, and on brings it back", function()
        local session, ns = boot()
        assert.is_true(ns.Store.Get("loadmessage"))
        slash(session, "loadmessage off")
        assert.is_false(ns.Store.Get("loadmessage"))
        assert.matches("loadmessage .*: off%.", session:chat()[#session:chat()])
        local saved = session:logout()
        assert.is_false(saved.LightningBugDB.settings.loadmessage)

        local session2 = boot(saved)
        assert.are.equal(0, #loadLines(session2))
        slash(session2, "LOADMESSAGE ON")
        local saved2 = session2:logout()
        assert.is_nil(saved2.LightningBugDB.settings.loadmessage)
        local session3 = boot(saved2)
        assert.are.equal(1, #loadLines(session3))
    end)

    it("is listed in /lbug help", function()
        local session = boot()
        slash(session, "help")
        assert.matches("loadmessage", table.concat(session:chat(), "\n"))
    end)

    it("comes before the blocked line, once each", function()
        local session = Harness.new()
        session:takeHandlerSlot("!BugGrabber")
        session:boot({ ADDON })
        local at = loadLines(session)
        assert.are.equal(1, #at)
        local blocked
        for i, line in ipairs(session:chat()) do
            if string.find(line, "/lbug replace", 1, true) or string.find(line, "/lbug status", 1, true) then
                blocked = blocked or i
            end
        end
        assert.is_not_nil(blocked)
        assert.is_true(at[1] < blocked)
    end)

    it("never breaks the login wiring that follows it, and counts the failure", function()
        local session = Harness.new()
        session:takeHandlerSlot("!BugGrabber")
        local ns = session:load(ADDON)
        local say = ns.Say
        ns.Say = function(text)
            if string.find(text, PATTERN) then
                error("chat is broken")
            end
            return say(text)
        end
        local update = ns.Button.Update
        local updated = 0
        ns.Button.Update = function(...)
            updated = updated + 1
            return update(...)
        end
        session:fire("PLAYER_LOGIN")
        assert.are.equal(0, #loadLines(session))
        -- What runs after the load line still ran: the blocked line printed and the button updated.
        local blocked = false
        for _, line in ipairs(session:chat()) do
            if string.find(line, "/lbug replace", 1, true) or string.find(line, "/lbug status", 1, true) then
                blocked = true
            end
        end
        assert.is_true(blocked)
        assert.is_true(updated > 0)
        -- The failure is not silent: it is a problem in the list (ADR-0117).
        assert.are.equal(1, ns.Capture.internalErrors)
        session:flush()
        assert.matches("the load line.*chat is broken", ns.Store.Problems()[1].message)
    end)
end)
