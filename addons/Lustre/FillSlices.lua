-- Bars in three or more colors keep up with the bar texture (ADR-0110). DaylightUI 3.4 draws such a bar as slices
-- laid over its fill. A new bar texture reaches the fill at once, but the slices take it only when the bar gets
-- other colors, so the player would go on seeing the old texture. This lays them again when the fill's texture is
-- another one.
--
-- These are DaylightUI's internals: checked, guarded (ns.slicesError) and listed in ADR-0110. While no texture of
-- ours is in use, nothing is hooked.
local _, ns = ...
if not ns.me or not ns.Media then
    return
end

local me, Style = ns.me, ns.DUI.Style
if type(Style) ~= "table" or type(me.Hook) ~= "function" or type(me.Unhook) ~= "function" then
    return
end
for _, name in ipairs({ "PaintBarStops", "LayBarStops", "RetextureBars" }) do
    if type(Style[name]) ~= "function" then
        return
    end
end

local hooks
local laidWith -- bar -> the texture its slices were laid with

local function stop()
    for _, handle in ipairs(hooks or {}) do
        me.Unhook(handle)
    end
    hooks, laidWith = nil, nil
end

local guard = ns.Guard("slicesError", stop)

local function lay(bar)
    local fill = bar:GetStatusBarTexture()
    local file = fill and fill:GetTexture()
    if laidWith[bar] ~= file then
        laidWith[bar] = file
        Style.LayBarStops(bar) -- nothing for a bar without slices
    end
end

local function hook(name, fn)
    local handle = me.Hook(Style, name, guard(fn))
    if type(handle) ~= "table" then
        error("DaylightUI refused a hook")
    end
    hooks[#hooks + 1] = handle
end

local start = guard(function()
    if hooks then
        return
    end
    hooks, laidWith = {}, setmetatable({}, { __mode = "k" })
    -- Power bars are painted on every power change: one look at the fill, and no more while it is the same.
    hook("PaintBarStops", lay)
    hook("RetextureBars", function()
        for bar in pairs(laidWith) do
            lay(bar)
        end
    end)
end)

-- Both events come after the settings are saved. StyleChanged is the end of DaylightUI's repaint, so the hooks are
-- still there while the bars change from our last texture to another one.
local function refresh()
    if ns.Media.InUse() then
        start()
    else
        stop()
    end
end
me.On("Login", refresh)
me.On("StyleChanged", refresh)
me.On("SettingChanged", function(_, _, value)
    if not hooks and type(value) == "string" and ns.Media.InUse() then
        start() -- before the repaint this change asks for
    end
end)
