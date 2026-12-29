-- An Info Bar item (docs/plan/info-bar.md): how many errors Lightning Bug has caught.
--
-- Lightning Bug offers one LibDataBroker object for displays. This reads that one alone, by its name, through the
-- library Lightning Bug brings; Lustre ships none and looks at no other object (ADR-0137). Without Lightning Bug the
-- item is not offered.
local _, ns = ...
if not ns.me then
    return
end

local IB = ns.InfoBar

local LIBRARY, OBJECT, ID = "LibDataBroker-1.1", "Lightning Bug", "lightningbug"
local CHANGED = "LibDataBroker_AttributeChanged_" .. OBJECT

local listener = {} -- what the library knows us by
local followed -- the library while we listen to it

local function library()
    return LibStub and LibStub(LIBRARY, true) or nil
end

local function object()
    local lib = library()
    return lib and lib:GetDataObjectByName(OBJECT) or nil
end

-- "3 errors" as the number for the bar, and whether there is any.
local function errors(source)
    local text = source.text
    if issecretvalue(text) or type(text) ~= "string" then
        return nil
    end
    local number = string.match(text, "^%d+")
    return number or text, number ~= "0"
end

-- Lightning Bug writes its lines onto a tooltip. This stands in for one, so they come in our form and colors.
local function paper(tip)
    local first = true
    local out = {}
    function out.AddLine(_, text, r, g, b)
        if first then
            first = false
            tip:Title(text)
        else
            tip:Text(text, r and { r, g, b } or nil)
        end
    end
    function out.AddDoubleLine(_, left, right)
        first = false
        tip:Row({ left = left, right = right })
    end
    return out
end

IB.Register({
    id = ID,
    name = "Lightning Bug",
    label = "Errors",
    icon = function(get)
        local source = get("iconStyle") == "color" and object()
        return source and source.icon or "firefly"
    end,
    available = function()
        return object() ~= nil
    end,
    start = function()
        local lib = library()
        if lib then
            lib.RegisterCallback(listener, CHANGED, function()
                -- On the next frame: an error here would count as one of Lightning Bug's displays failing.
                IB.Refresh(ID)
            end)
            followed = lib
        end
    end,
    stop = function()
        if followed then
            followed.UnregisterCallback(listener, CHANGED)
            followed = nil
        end
    end,
    cells = function()
        local source = object()
        if not source then
            return nil
        end
        local text, any = errors(source)
        return { { text = text or "?", color = any and "BAD" or nil, dim = not any } }
    end,
    tip = function(tip)
        local source = object()
        if source and type(source.OnTooltipShow) == "function" then
            source.OnTooltipShow(paper(tip))
        end
    end,
    click = function(button, frame)
        local source = object()
        if source and type(source.OnClick) == "function" then
            source.OnClick(frame, button)
        end
    end,
})
