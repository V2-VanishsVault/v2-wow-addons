-- For the infobar_public*_spec.lua and infobar_example_spec.lua files: boots Lustre with the Info Bar, its page and
-- other AddOns that use LustreAPI (InfoBar/Public.lua).
local Info
local Public = {}

-- What the shared stubs leave out of the game: atlases (here: none), which events there are (here: capitals, but for NO_...), and
-- EventUtil.ContinueOnAddOnLoaded, which runs at once when that AddOn has loaded and else when it has.
local function game(env, world)
    env.C_EventUtils = {
        IsEventValid = function(event)
            return string.find(event, "^[A-Z_]+$") ~= nil and not string.find(event, "^NO_")
        end,
        IsCallbackEvent = function(event)
            return event == "MINIMAP_PING"
        end,
    }
    env.C_Texture = { GetAtlasInfo = function() end }
    env.EventUtil = {
        ContinueOnAddOnLoaded = function(addon, fn)
            if world.loaded[addon] then
                return fn()
            end
            local frame = env.CreateFrame("Frame")
            frame:RegisterEvent("ADDON_LOADED")
            frame:SetScript("OnEvent", function(self, _, name)
                if name == addon then
                    self:UnregisterAllEvents()
                    fn()
                end
            end)
        end,
    }
end

--- opts.places = { b1 = { s1 = { ids } } }; opts.saved = other saved settings of the Info Bar; opts.early(env, it) runs
--- as Angler's files do, after Lustre's and before login; opts.titles = { folder = title }. Answers what Info.boot
--- does, with:
---   bar             Angler's handle, when opts.early gave none
---   add(key, item)  offers an item that is named and shows 1 unless it says else, and runs the timers
---   text(key)       what the item shows: its cells' texts joined by " | "
---   tip(key)        the tooltip as text
---   bars()          the words on the progress bars of the tooltip that is open
---   seen            everything the error handler got
function Public.boot(opts)
    opts = opts or {}
    local it = Info.boot({
        art = true,
        infoBar = Info.saved(opts.places, opts.saved),
        before = function(_, it)
            local env, world = it.env, it.world
            game(env, world)
            world.metadata.Angler = { Title = "|cff00ff00Angler|r" }
            for folder, title in pairs(opts.titles or {}) do
                world.metadata[folder] = { Title = title }
            end
            local chunk = assert(loadfile("addons/Lustre/InfoBar/Page.lua"))
            setfenv(chunk, env)
            chunk("Lustre", it.ns)
            it.api = env.LustreAPI
            if opts.early then
                opts.early(env, it)
            end
        end,
    })
    it.bar = opts.early and it.bar or it.api.InfoBar("Angler", 1, 0)
    function it.id(key)
        return "x__Angler__" .. key
    end
    function it.add(key, item)
        item.name = item.name or "The " .. key
        item.cells = item.cells or function()
            return 1
        end
        local ok, why = it.bar.Add(key, item)
        it.session:flush()
        return ok, why
    end
    function it.text(key)
        local out = {}
        for i, cell in ipairs((it.IB.Read(it.id(key)))) do
            out[i] = tostring(cell.text)
        end
        return table.concat(out, " | ")
    end
    function it.tip(key)
        it.IB.Tip.Hide()
        it.session:script(assert(Info.frame(it, it.id(key)), "not on a bar"), "OnEnter")
        return it.env.GameTooltip:text()
    end
    function it.bars()
        local out = {}
        for _, frame in ipairs(it.world.frames) do
            if frame:GetObjectType() == "StatusBar" and frame:GetParent() == it.env.GameTooltip and frame:IsShown() then
                for _, one in ipairs(it.fake.texts) do
                    if one.text:GetParent() == frame then
                        out[#out + 1] = one.text:GetText()
                    end
                end
            end
        end
        return table.concat(out, "\n")
    end
    function it.said()
        return table.concat(it.world.chat, "\n")
    end
    return it
end

--- Places with these of Angler's items in the first section.
function Public.places(...)
    local list = {}
    for i, key in ipairs({ ... }) do
        list[i] = "x__Angler__" .. key
    end
    return { b1 = { s1 = list } }
end

--- The names of infobar_api_v1.txt: kind -> { name = true }.
function Public.promised()
    local out = {}
    for line in io.lines("tests/Lustre/infobar_api_v1.txt") do
        local kind, name = string.match(line, "^([a-z]+) (.+) %d+%.%d+$")
        if kind then
            out[kind] = out[kind] or {}
            assert(not out[kind][name], "twice: " .. line)
            out[kind][name] = true
        else
            assert(string.sub(line, 1, 1) == "#", "no name: " .. line)
        end
    end
    return out
end

function Public.read(path)
    local file = assert(io.open(path, "r"))
    local text = file:read("*a")
    file:close()
    return text
end

return function(harness)
    Info = dofile("tests/Lustre/infobar.lua")(harness)
    Public.Info = Info
    return Public
end
