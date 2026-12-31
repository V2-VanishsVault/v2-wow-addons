-- For the infobar_<item>_spec.lua files of the items about the world around the player: boots Lustre with one of
-- those files loaded and its items on the bar. The spec gives the game functions its item asks.
local Info
local World = {}

--- file = "Clock" for InfoBar/Items/Clock.lua; id, or a list of them, goes on the bar. opts.game = { Name = value },
--- laid over the game's globals, tables one level deep; opts.set = { [id] = { key = value } }, saved settings.
--- opts.off = true: placed, but the Info Bar is off. opts.with = { "Ledger" }: files of InfoBar/ the item needs, loaded
--- before it. Answers what Info.boot does, with:
---   show(id)        what the item's cells say, joined by " | "; a dimmed one in brackets
---   cells(id)       them
---   tip(id)         the tooltip as text, after hovering the item
---   click(id, button)
---   timer()         the seconds of the one running timer, or nil
function World.boot(file, id, opts)
    opts = opts or {}
    local ids = type(id) == "table" and id or { id }
    local saved = Info.saved({ b1 = { s1 = ids } }, { items = opts.set, on = not opts.off })
    local it = Info.boot({
        infoBar = saved,
        before = function(IB, it)
            local env = it.env
            it.world.now = 1000
            local newTicker = env.C_Timer.NewTicker
            env.C_Timer.NewTicker = function(seconds, fn)
                local handle = newTicker(seconds, fn)
                handle.seconds = seconds
                return handle
            end
            for name, value in pairs(opts.game or {}) do
                if type(value) == "table" and type(env[name]) == "table" then
                    for key, one in pairs(value) do
                        env[name][key] = one
                    end
                else
                    env[name] = value
                end
            end
            local files = { unpack(opts.with or {}) }
            files[#files + 1] = "Items/" .. file
            for _, one in ipairs(files) do
                local chunk = assert(loadfile("addons/Lustre/InfoBar/" .. one .. ".lua"))
                setfenv(chunk, env)
                chunk("Lustre", it.ns)
            end
            it.item = IB.Item
        end,
    })
    function it.cells(one)
        return (it.IB.Read(one))
    end
    function it.show(one)
        local out = {}
        for i, cell in ipairs(it.cells(one)) do
            local words = cell.custom and "line" or tostring(cell.text)
            out[i] = cell.dim and "(" .. words .. ")" or words
        end
        return table.concat(out, " | ")
    end
    function it.tip(one)
        it.IB.Tip.Hide()
        it.session:script(assert(Info.frame(it, one), "not on the bar"), "OnEnter")
        return it.env.GameTooltip:text()
    end
    function it.click(one, button)
        it.session:script(assert(Info.frame(it, one), "not on the bar"), "OnClick", button)
    end
    function it.timer()
        local found
        for _, handle in ipairs(it.world.tickers or {}) do
            if not handle.cancelled then
                assert(not found, "two timers")
                found = handle
            end
        end
        return found and found.seconds, found
    end
    function it.fire(...)
        it.session:fire(...)
        it.session:flush()
    end
    return it
end

return function(harness)
    Info = dofile("tests/Lustre/infobar.lua")(harness)
    World.Info = Info
    return World
end
