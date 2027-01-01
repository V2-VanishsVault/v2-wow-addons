-- One item for the Info Bar of Lustre: how many quests you turned in since you logged in.
-- addons/Lustre/API.md explains every field. No license to copy this file has been given yet: see README.md.
local ADDON = ...

local done, experience, money = 0, 0, 0
local quests = {} -- the newest first

EventUtil.ContinueOnAddOnLoaded("Lustre", function()
    local bar = LustreAPI and LustreAPI.InfoBar(ADDON, 1, 0)
    if not bar then
        return -- an older Lustre, or one that is not running
    end

    bar.Add("quests", {
        name = "Quests done",
        label = "Quests",
        icon = "Interface\\Icons\\INV_Misc_Book_09",
        defaults = { goal = 10, showBar = true, unit = "quests", color = { 1, 0.82, 0.3 }, broken = false },
        options = {
            {
                type = "choice",
                key = "unit",
                label = "What it shows",
                choices = { { id = "quests", label = "Quests" }, { id = "experience", label = "Experience" } },
            },
            { type = "color", key = "color", label = "Color of the number" },
            {
                type = "switch",
                key = "showBar",
                label = "Progress bar",
                desc = "How far you are on the way to your goal.",
            },
            {
                type = "slider",
                key = "goal",
                label = "Your goal",
                min = 5,
                max = 50,
                step = 5,
                disabled = function(get)
                    return not get("showBar")
                end,
            },
            {
                type = "text",
                label = "The switch below raises an error on purpose. Lustre stops this item alone then.",
            },
            { type = "switch", key = "broken", label = "Break this item" },
        },

        -- The counting goes on only while the item stands on a bar that is shown.
        events = { "QUEST_TURNED_IN" },
        event = function(_, questID, xp, copper)
            done, experience, money = done + 1, experience + xp, money + copper
            table.insert(quests, 1, { left = "Quest " .. questID, right = xp })
        end,

        cells = function(get)
            if get("broken") then
                error("the example was told to break")
            end
            local number = { text = get("unit") == "quests" and done or experience, color = get("color") }
            if get("showBar") then
                return { number, { bar = { value = done, max = get("goal") } } }
            end
            return { number }
        end,

        tooltip = function(tip, get)
            tip:Title("Quests done", done)
            tip:Bar(done, get("goal"), done .. " of " .. get("goal"))
            tip:Row({ left = "Experience", right = experience })
            tip:Row({ icon = "coin", left = "Silver", right = math.floor(money / 100) })
            tip:Head("The last ones")
            tip:List(quests, 5)
            tip:Click("Click: start again at 0")
        end,

        click = function(_, frame)
            MenuUtil.CreateContextMenu(frame, function(_, root)
                root:CreateTitle("Quests done")
                root:CreateButton("Start again at 0", function()
                    done, experience, money = 0, 0, 0
                    wipe(quests)
                    bar.Update("quests")
                end)
            end)
        end,
    })
end)
