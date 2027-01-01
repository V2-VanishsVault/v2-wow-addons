-- Picture at each level.
local Boot = dofile("tests/Sundry/boot.lua")

local SAYS = Boot.SAYS

local function start(opts)
    opts = opts or {}
    opts.saved = opts.saved or { levelPicture = true }
    return Boot.start(Harness, opts)
end

describe("a picture at each level", function()
    it("comes a moment after the level, one for two quick levels", function()
        local game = start()
        local session = game.session
        session:fire("PLAYER_LEVEL_UP", 12)
        session:fire("PLAYER_LEVEL_UP", 13)
        assert.equals(0, session.world.screenshots)
        assert.are.same({ 1.5 }, game.timers())
        session:flush()
        assert.equals(1, session.world.screenshots)
        session:fire("PLAYER_LEVEL_UP", 14)
        session:flush()
        assert.equals(2, session.world.screenshots)
    end)

    it("comes in a fight too", function()
        local game = start()
        game.session:setCombat(true)
        game.session:fire("PLAYER_LEVEL_UP", 12)
        game.session:flush()
        assert.equals(1, game.session.world.screenshots)
    end)

    it("does not come while the helper is off, or when it goes off before", function()
        local game = start({ saved = {} })
        game.session:fire("PLAYER_LEVEL_UP", 12)
        assert.equals(0, game.ownFrames())
        game.set("levelPicture", true)
        game.session:fire("PLAYER_LEVEL_UP", 13)
        game.set("levelPicture", false)
        game.session:flush()
        assert.equals(0, game.session.world.screenshots)
        assert.equals(0, game.listeners("PLAYER_LEVEL_UP"))
    end)

    it("says once when ours failed, and nothing about the player's own", function()
        local game = start()
        local session = game.session
        session:fire("SCREENSHOT_FAILED")
        assert.equals(0, #session:chat())
        session:fire("PLAYER_LEVEL_UP", 12)
        session:flush()
        session:fire("SCREENSHOT_FAILED")
        session:fire("SCREENSHOT_FAILED")
        assert.are.same({ SAYS .. "The game could not save the picture of your new level." }, session:chat())
        session:fire("PLAYER_LEVEL_UP", 13)
        session:flush()
        session:fire("SCREENSHOT_SUCCEEDED")
        session:fire("SCREENSHOT_FAILED")
        assert.equals(1, #session:chat())
    end)

    it("has no switch where the game has no such call", function()
        local game = start({
            install = function(game)
                game.session.env.Screenshot = nil
            end,
        })
        assert.is_nil(game.card("Picture at each level").switch)
        assert.equals(0, game.ownFrames())
        assert.equals(0, #game.session:errors())
    end)
end)
