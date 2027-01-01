-- Who may reload the interface? Two buttons, and each says plainly that it reloads. Nothing here reloads by itself.
-- What was pressed is written down first, and read after the reload.
local _, ns = ...

local Show, Call, Line = ns.Show, ns.Call, ns.Line

local plain, held -- the two probes
local button -- the secure one

plain = ns.Probe({
    id = "reload-plain",
    group = "reload",
    title = "A plain button that reloads",
    plan = "lightning-bug, probe 1, button A",
    text = "This button asks the game to reload your interface at once. If it does not, a message about a blocked action "
        .. "may come; that is an answer too. Answers so far are kept.",
    steps = {
        {
            label = "Reload my interface now (A)",
            combat = "out",
            fn = function(p)
                ns.StopAll()
                ns.Begin(p)
                ns.Run(p, 10)
                local function refused(event)
                    return function(who, call)
                        Line(p, "%s: %s, call %s", event, Show(who), Show(call))
                    end
                end
                ns.On(p, "ADDON_ACTION_BLOCKED", refused("ADDON_ACTION_BLOCKED"))
                ns.On(p, "ADDON_ACTION_FORBIDDEN", refused("ADDON_ACTION_FORBIDDEN"))
                ns.char.pending = p.id
                local ok, err = Call("C_UI.Reload")
                Line(p, "C_UI.Reload: %s", ok and "called" or Show(err))
                ns.After(p, 3, function()
                    Line(p, "Three seconds later there was no reload.")
                    ns.Stop(p)
                end)
            end,
        },
    },
    stop = function()
        ns.char.pending = nil
    end,
})

held = ns.Probe({
    id = "reload-secure",
    group = "reload",
    title = "The game's own kind of button that reloads",
    plan = "lightning-bug, probe 1, button B",
    text = 'Press Show the button. A button "Reload my interface now (B)" appears at the top of the screen. Click it. '
        .. "Do not type /reload yourself while it is there, or the answer is wrong.",
    steps = {
        {
            label = "Show the button",
            combat = "out",
            fn = function(p)
                ns.StopAll()
                ns.Begin(p)
                ns.Run(p, 120)
                button = ns.SecureButton(button, "Reload my interface now (B)", "/reload")
                ns.char.pending = p.id
                Line(p, "The button is at the top of the screen.")
                ns.On(p, "PLAYER_REGEN_DISABLED", function()
                    Line(p, "A fight began. Do it again out of a fight.")
                    ns.Stop(p)
                end)
            end,
        },
        {
            label = "It did nothing",
            fn = function(p)
                if p.running then
                    Line(p, "Clicked, and no reload came.")
                    ns.Stop(p)
                end
            end,
        },
    },
    stop = function()
        ns.char.pending = nil
        ns.HideSecure(button)
    end,
})

ns.atLogin[#ns.atLogin + 1] = function(reloaded)
    local pending = ns.char.pending
    ns.char.pending = nil
    for _, p in ipairs({ plain, held }) do
        if pending == p.id then
            Line(p, reloaded and "The interface was reloaded." or "You logged in again instead of a reload: no answer.")
            ns.Window.Open(p) -- the player pressed the button for this answer, so it is shown
        end
    end
end
