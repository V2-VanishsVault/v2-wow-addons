-- The Info Bar's Lightning Bug item (InfoBar/Items/LightningBug.lua), against the real library Lightning Bug brings.
local World = dofile("tests/Lustre/infobar_world.lua")(Harness)

local FILES = {
    "LibStub/LibStub.lua",
    "CallbackHandler-1.0/CallbackHandler-1.0.lua",
    "LibDataBroker-1.1/LibDataBroker-1.1.lua",
}

-- opts.with = the library and the object; opts.set = the item's settings.
local function boot(opts)
    local state = { clicks = {} }
    local it = World.boot("LightningBug", "lightningbug", {
        set = { lightningbug = opts.set },
    })
    local env = it.env
    env.LibStub = nil -- the shared stubs may bring one
    if opts.with then
        env.securecallfunction = env.securecallfunction or function(fn, ...)
            return fn(...)
        end
        for _, file in ipairs(FILES) do
            local chunk = assert(loadfile("addons/!LightningBug/Libs/" .. file))
            setfenv(chunk, env)
            chunk("!LightningBug", {})
        end
        state.lib = env.LibStub("LibDataBroker-1.1")
        state.lib:NewDataObject("Other", { text = "no" })
        state.object = state.lib:NewDataObject("Lightning Bug", {
            text = "0",
            icon = "Interface\\AddOns\\!LightningBug\\Media\\icon.png",
            OnClick = function(frame, button)
                state.clicks[#state.clicks + 1] = { frame, button }
            end,
            OnTooltipShow = function(tooltip)
                tooltip:AddLine("Lightning Bug")
                tooltip:AddLine("3 errors since login", 1, 1, 1)
                tooltip:AddLine("Blocked", 1, 0.4, 0.4, true)
            end,
        })
    end
    it.IB.Apply()
    it.session:flush()
    return state, it
end

describe("the Lightning Bug item", function()
    it("is not offered without Lightning Bug", function()
        local _, it = boot({})
        assert.is_false(it.IB.Available("lightningbug"))
        assert.is_false(it.IB.IsLive("lightningbug"))
        assert.equals("", it.show("lightningbug"))
        assert.equals(0, #it.seen)
    end)

    it("shows the number and follows its changes, until the bar is off", function()
        local state, it = boot({ with = true })
        assert.is_true(it.IB.Available("lightningbug"))
        assert.equals("(0)", it.show("lightningbug"))
        local drawn = 0
        local refresh = it.IB.Refresh
        it.IB.Refresh = function(id)
            drawn = drawn + 1
            refresh(id)
        end
        state.object.text = "3 errors"
        assert.equals(1, drawn)
        assert.equals("3", it.show("lightningbug"))
        assert.equals("BAD", it.cells("lightningbug")[1].color)
        it.IB.Set("on", false)
        it.session:flush()
        state.object.text = "4 errors"
        assert.equals(1, drawn)
        assert.equals(0, #it.seen)
    end)

    it("shows its tooltip in our form and hands it the clicks", function()
        local state, it = boot({ with = true })
        assert.equals("Lightning Bug\n3 errors since login\nBlocked", it.tip("lightningbug"))
        it.click("lightningbug", "RightButton")
        assert.equals("RightButton", state.clicks[1][2])
        assert.equals(World.Info.frame(it, "lightningbug"), state.clicks[1][1])
    end)

    it("has our drawing in one color, and its own picture in full color", function()
        local _, it = boot({ with = true })
        local item = it.item("lightningbug")
        assert.truthy(it.IB.IconOf(item):find("icon.png", 1, true))
        it.IB.ItemSet("lightningbug", "iconStyle", "solid")
        assert.equals("firefly", it.IB.IconOf(item))
    end)

    it("passes an error of its tooltip on, and shows no half a tooltip", function()
        local state, it = boot({ with = true })
        state.object.OnTooltipShow = function(tooltip)
            tooltip:AddLine("Lightning Bug")
            error("broken")
        end
        it.tip("lightningbug")
        assert.is_false(it.env.GameTooltip:IsShown())
        assert.equals(1, #it.seen)
    end)
end)
