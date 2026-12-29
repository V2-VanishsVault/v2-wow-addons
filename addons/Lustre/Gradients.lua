-- Hands our bar palettes to DaylightUI's own palette list (ADR-0104), at file load, before DaylightUI
-- paints anything, so a palette the player picked last session is there when it is read. The single
-- gradients are not registered anywhere: GradientPage.lua shows them (ADR-0106).
local _, ns = ...
if not ns.me then
    return
end

-- RegisterPalette is not part of API.md, so it may change or go away. Then the palettes are missing
-- from the menu, everything else works, and ns.gradientsError says why.
local Gradients = ns.DUI.Gradients
if type(Gradients) ~= "table" or type(Gradients.RegisterPalette) ~= "function" then
    ns.gradientsError = "DaylightUI.Gradients.RegisterPalette is missing"
    return
end

for _, palette in ipairs(ns.GradientData.palettes) do
    local ok, err = ns.Try(Gradients.RegisterPalette, palette.id, { label = palette.label, set = palette.set })
    if not ok then
        ns.gradientsError = tostring(err)
        return
    end
end
