-- Picture at each level: a screenshot a moment after you gain a level, so that DaylightUI's level-up animation is in
-- it. Two levels at once give one picture. A fight does not matter: nothing here is protected.
local _, ns = ...

if not ns.me then
    return
end

local WAIT = 1.5 -- seconds: by then the animation stands (only the game can show it)

local helper = ns.Helper("levelPicture", {
    name = "Picture at each level",
    page = "moments",
    search = "screenshot level up ding photo",
    line = "Takes a screenshot each time you gain a level. You find it in the game's Screenshots folder.",
})

local ours = false -- we asked for a picture and have not heard how it went

local function take()
    ours = true
    Screenshot()
end

function helper.Missing()
    return type(Screenshot) ~= "function"
end

function helper.Start()
    helper.On("PLAYER_LEVEL_UP", function()
        helper.After(WAIT, take, "picture")
    end)
    helper.On("SCREENSHOT_SUCCEEDED", function()
        ours = false
    end)
    helper.On("SCREENSHOT_FAILED", function()
        if ours then
            ours = false
            ns.Say("The game could not save the picture of your new level.")
        end
    end)
end

function helper.Stop()
    ours = false
end
