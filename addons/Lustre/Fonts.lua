-- Registers our fonts with LibSharedMedia, which DaylightUI ships and reads for its font menus (ADR-0135), as
-- "Lustre Outfit" and "Lustre Outfit Bold". The names are saved in players' settings, so they never change.
--
-- LibSharedMedia offers a font only to clients whose language is in its mask. All of ours have the western letters;
-- a Russian client gets only those with every Russian letter, and no other client gets any.
local _, ns = ...
if not ns.me then
    return
end

local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
if not LSM then
    return
end

local FOLDER = "Interface\\AddOns\\Lustre\\Fonts\\"

-- Now, at file load: DaylightUI asks for the picked fonts when it builds its texts at login.
for _, font in ipairs(ns.FontCatalog) do
    -- Two separate bits, so adding them is the same as bit.bor.
    local mask = LSM.LOCALE_BIT_western + (font.cyrillic and LSM.LOCALE_BIT_ruRU or 0)
    LSM:Register("font", font.name, FOLDER .. font.file, mask)
end
