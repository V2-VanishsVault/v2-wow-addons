-- The Settings page: each switch does what its /lbug command does, and shows what the command changed.
local ADDON = "!LightningBug"

local function open()
    local session = Harness.new()
    session:boot({ ADDON })
    session:fire("PLAYER_LOGIN")
    local ns = session.ns[ADDON]
    ns.Window.Open("settings")
    local rows = {}
    for _, row in ipairs((ns.Window.Page("settings")).rows) do
        rows[row.entry.key] = row
    end
    return session, ns, rows
end

local function slash(session, text)
    session.env.SlashCmdList.LIGHTNINGBUG(text)
end

describe("the Settings page", function()
    it("has every setting, and nothing that is not there", function()
        local _, ns, rows = open()
        for key in pairs(ns.Store.DEFAULTS) do
            if key ~= "format" then -- on the Report tab
                assert.is_not_nil(rows[key], key)
            end
        end
        for key in pairs(rows) do
            -- The switch for the news is kept with what the shared window has shown.
            assert.is_true(key == "minimap" or key == "news" or ns.Store.DEFAULTS[key] ~= nil, key)
        end
        assert.are.equal(0, ns.Capture.internalErrors, ns.Capture.lastFault)
    end)

    it("has switches that agree with /lbug, both ways", function()
        local session, ns, rows = open()
        for _, key in ipairs({ "group", "locals", "blocked", "warnings", "chain", "chat", "loadmessage" }) do
            local switch, before = rows[key].switch, ns.Store.Get(key)
            assert.are.equal(before, switch.on, key)
            switch.button:Click()
            assert.are.equal(not before, ns.Store.Get(key), key)
            assert.are.equal(not before, switch.on, key)
            slash(session, key .. (before and " on" or " off"))
            assert.are.equal(before, ns.Store.Get(key), key)
            assert.are.equal(before, switch.on, key)
        end
    end)

    it("locks the bug button and hides the minimap button", function()
        local session, ns, rows = open()
        rows.locked.switch.button:Click()
        assert.is_true(ns.Store.Get("locked"))
        assert.is_true(rows.locked.switch.on)
        slash(session, "unlock")
        ns.Window.Refresh()
        assert.is_false(rows.locked.switch.on)
        assert.is_true(rows.minimap.switch.on)
        rows.minimap.switch.button:Click()
        assert.is_true(ns.MinimapButton.IsHidden())
        assert.is_false(rows.minimap.switch.on)
        slash(session, "minimap show")
        ns.Window.Refresh()
        assert.is_true(rows.minimap.switch.on)
    end)

    it("picks when the bug shows and which sound it makes, and plays it", function()
        local session, ns, rows = open()
        assert.is_true(rows.button.chips[2].on)
        rows.button.chips[1].button:Click()
        assert.are.equal("always", ns.Store.Get("button"))
        assert.is_true(ns.Button.Frame():IsShown())
        rows.button.chips[3].button:Click()
        assert.is_false(ns.Button.Frame():IsShown())
        slash(session, "button errors")
        ns.Window.Refresh()
        assert.is_true(rows.button.chips[2].on)
        rows.sound.chips[3].button:Click()
        assert.are.equal("none", ns.Store.Get("sound"))
        slash(session, "sound game")
        ns.Window.Refresh()
        assert.is_true(rows.sound.chips[2].on)
        local before = #session:chat()
        rows.sound.play:Click()
        assert.are.equal(before + 1, #session:chat())
        rows.button.chips[3].button:Click()
        rows.minimap.switch.button:Click()
        assert.matches("both hidden", session:chat()[#session:chat()])
    end)
end)
