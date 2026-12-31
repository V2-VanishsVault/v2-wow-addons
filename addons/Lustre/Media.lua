-- Registers our bar textures with LibSharedMedia, which DaylightUI ships and reads for its bar texture menus
-- (ADR-0110), as "Lustre Fire". No name says "Bar": a bar is the only place they fit. All are flat; the 3D looks
-- are light laid over a bar of any texture (Finishes.lua, ADR-0116).
--
-- DaylightUI's menus also offer each of them with a look, as "Lustre Fire (Tube)" (ADR-0120). There is no such
-- picture. The name is saved as the texture; DaylightUI gets the flat file for it, and Finishes.lua lays the look.
-- LibSharedMedia never hears of these names, because other AddOns would show a flat picture under them. So this leans
-- on two internals of DaylightUI, both checked: Media.Fetch, wrapped only while such a name is picked, and
-- Widgets.OpenMenu, wrapped only while our setting menuLooks is not "flat". Errors: ns.mediaError, ns.menuError.
local _, ns = ...
if not ns.me then
    return
end

local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
if not LSM then
    return
end

local API = ns.API
local Media = {}
ns.Media = Media

local GENERAL = { "barTexture", "barBack", "windowBar", "windowBack" }

-- "Futhark Runes" for futhark-runes, "Walnut" for bars/walnut (the realistic ones have a folder), and "Smoke" for
-- bar-smoke: the plain smoke is a cloud of the animations.
local function words(file)
    local out = {}
    for word in string.gmatch((string.gsub(file, "^bars?[-/]", "")), "[^-]+") do
        out[#out + 1] = string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2)
    end
    return table.concat(out, " ")
end

--- The textures by name: { id = its file, label = "Futhark Runes", lit = true when it has light of its own }.
Media.TEXTURES = {}
local ours = {} -- the name in the menus -> true

for file, texture in pairs(ns.TextureManifest) do
    if texture.kind == "bar" then
        table.insert(Media.TEXTURES, { id = file, label = words(file), lit = texture.lit == true })
    end
end
table.sort(Media.TEXTURES, function(a, b)
    return a.label < b.label
end)

-- Now, at file load: DaylightUI asks for the picked textures when it paints its bars at login. A name that is taken
-- already, by us or by another AddOn, stays as it is.
for _, texture in ipairs(Media.TEXTURES) do
    local name = "Lustre " .. texture.label
    ours[name] = true
    LSM:Register("statusbar", name, ns.Texture(texture.id))
end

-- ---------------------------------------------------------------------------------------------
-- What a pick means
-- ---------------------------------------------------------------------------------------------

-- "Lustre Fire" and "Tube" for "lsm:Lustre Fire (Tube)", else nil. DaylightUI saves a shared texture as "lsm:<name>".
local function split(value)
    if type(value) == "string" then
        local name, word = string.match(value, "^lsm:(.+) %((%a+)%)$")
        if name and ours[name] then
            return name, word
        end
    end
end

--- The pick without its 3D look: "lsm:Lustre Fire" for "lsm:Lustre Fire (Tube)". Any other value comes back as it is.
function Media.Flat(value)
    local name = split(value)
    return name and "lsm:" .. name or value
end

--- The 3D look a pick names, one of Finishes.FINISHES, or nil.
function Media.LookOf(value)
    local _, word = split(value)
    return word and ns.Finishes and ns.Finishes.ByLabel(word) or nil
end

local function isOurs(value)
    value = Media.Flat(value)
    local name = type(value) == "string" and string.match(value, "^lsm:(.+)$")
    return name and ours[name] == true
end

--- DaylightUI's list of the settings that hold a texture for one frame, by slot. An internal (ADR-0110); empty without
--- it.
function Media.Slots()
    local list = type(ns.DUI.Media) == "table" and ns.DUI.Media.SLOTS
    return type(list) == "table" and list or {}
end

-- True when a texture setting passes: the four picks of DaylightUI's Appearance page, or one for a single frame.
local function anyPick(passes)
    for _, key in ipairs(GENERAL) do
        if passes(API.GetSetting("general", key)) then
            return true
        end
    end
    for _, slot in pairs(Media.Slots()) do
        if type(slot) == "table" and passes(API.GetSetting(slot.scope, slot.key)) then
            return true
        end
    end
    return false
end

--- True while the player uses a texture of ours on a bar.
function Media.InUse()
    return anyPick(isOurs)
end

-- The textures of the unit frames' shields (their Colors page). They are not in DaylightUI's list of slots.
local SHIELD, OVERSHIELD = "colors.absorbStyle", "colors.overshieldStyle"
local EXECUTE = "media.execute" -- the nameplates' execute range (a slot like any other)

--- What DaylightUI draws a shield with, or the part of it that is more than the missing health (over).
function Media.ShieldPick(over)
    local own = over and API.GetSetting("UnitFrames", OVERSHIELD)
    if type(own) == "string" and own ~= "shield" then
        return own
    end
    return API.GetSetting("UnitFrames", SHIELD)
end

-- ---------------------------------------------------------------------------------------------
-- The flat file for such a name
-- ---------------------------------------------------------------------------------------------

local me, Style = ns.me, type(ns.DUI.Style) == "table" and ns.DUI.Style or {}
local canHook = type(me.Wrap) == "function" and type(me.Unhook) == "function"

local function wrap(home, name, around)
    local handle = me.Wrap(home, name, around)
    if type(handle) ~= "table" then
        error("DaylightUI refused a hook")
    end
    return handle
end

--- True when DaylightUI can show a texture picked with its look.
function Media.NamesWork()
    local home = ns.DUI.Media
    return canHook
        and ns.mediaError == nil
        and type(home) == "table"
        and type(home.Fetch) == "function"
        and type(Style.BarKey) == "function"
end

local fetching -- the wrap, while there is one
local function letGo()
    if fetching then
        me.Unhook(fetching)
        fetching = nil
    end
end

local resolve = ns.Guard("mediaError", letGo)(function()
    if not fetching and Media.NamesWork() then
        fetching = wrap(ns.DUI.Media, "Fetch", function(fetch, kind, key, ...)
            return fetch(kind, kind == "statusbar" and Media.Flat(key) or key, ...)
        end)
    end
end)

local function named(value)
    return split(value) ~= nil
end

-- late = DaylightUI may have drawn its bars without the file, so it draws them again.
local function refresh(late)
    if not (anyPick(named) or named(Media.ShieldPick()) or named(Media.ShieldPick(true))) then
        letGo()
    elseif not fetching then
        resolve()
        if late and fetching and type(ns.DUI.NotifyStyleChanged) == "function" then
            ns.Try(ns.DUI.NotifyStyleChanged)
        end
    end
end

-- At file load nobody can know the picks for single frames, and DaylightUI makes its bars before it says "Login". So
-- the wrap is there from the start, and login takes it away when nothing needs it.
resolve()
me.On("Login", function()
    refresh()
end)
me.On("StyleChanged", function() -- another profile comes without a word of its settings
    refresh(true)
end)
me.On("SettingChanged", function(_, _, value)
    if named(value) or fetching and (value == nil or type(value) == "string") then
        refresh(true)
    end
end)

-- ---------------------------------------------------------------------------------------------
-- The menus
-- ---------------------------------------------------------------------------------------------

local opening -- the wrap of DaylightUI's menus, while there is one
local rowLights = setmetatable({}, { __mode = "k" }) -- a menu's row -> our texture
local menuGuard = ns.Guard("menuError", function()
    if opening then
        me.Unhook(opening)
        opening = nil
    end
    for _, light in pairs(rowLights) do -- every menu of DaylightUI has these rows, and nothing of ours runs again
        ns.Try(light.Hide, light)
    end
end)

--- Lays a look (nil: none) over the strip of a texture that a row of DaylightUI's menus shows. DaylightUI uses its rows
--- for every menu, and calls opts.over once more when a row goes to another one.
function Media.LightRow(row, look)
    local light = rowLights[row]
    if not look then
        if light then
            light:Hide()
        end
        return
    end
    if not light then
        light = row:CreateTexture(nil, "BORDER", nil, 1) -- over the strip, under the words
        light:SetBlendMode("BLEND")
        light:SetAllPoints(row.swatch)
        rowLights[row] = light
    end
    light:SetTexture(ns.Finishes.File(look.id), "CLAMP", "CLAMP")
    light:SetAlpha(ns.Finishes.Strength())
    light:Show()
end

-- Whether a menu may offer the looks: the fill of a bar, or a shield. Not the empty part of a bar, whose menu answers a
-- texture it does not know with DaylightUI's empty one.
local function takesLooks(owner, opts)
    local row = type(owner) == "table" and type(owner.GetParent) == "function" and owner:GetParent()
    local item = type(row) == "table" and row.item
    local key = type(item) == "table" and item.key
    if key == SHIELD or key == OVERSHIELD then
        return ns.Finishes.ShieldsWork()
    elseif key == EXECUTE and not ns.Finishes.ExecuteWorks() or type(opts) ~= "table" or opts.over then
        return false
    end
    local back = type(Style.BAR) == "table" and Style.BAR.back
    return opts.preview == "bar" and type(opts.fetch) == "function" and back ~= nil and opts.fetch("") ~= back
end

-- menu = { keys, values, pick, opts } of a menu that is about to open. Puts the looks after each flat texture of ours.
-- Everything new is in new tables, set at the end: an error leaves DaylightUI's own menu.
local offer = menuGuard(function(menu, owner)
    local keys, values, pick, opts = menu.keys, menu.values, menu.pick, menu.opts
    if type(keys) ~= "table" or type(values) ~= "table" or type(pick) ~= "function" then
        return
    end
    local found = false
    for _, key in ipairs(keys) do
        found = found or isOurs(key)
    end
    if not (found and Media.NamesWork() and ns.Finishes and ns.Finishes.Works() and takesLooks(owner, opts)) then
        return
    end
    local list, texts = {}, {}
    for key, word in pairs(values) do
        texts[key] = word
    end
    for _, key in ipairs(keys) do
        list[#list + 1] = key
        if isOurs(key) and not named(key) then
            for _, look in ipairs(ns.Finishes.FINISHES) do
                local id = string.format("%s (%s)", key, look.label)
                if texts[id] == nil then
                    list[#list + 1] = id
                    texts[id] = string.format("%s (%s)", tostring(values[key]), look.label)
                end
            end
        end
    end
    if opts then
        local more = {}
        for key, value in pairs(opts) do
            more[key] = value
        end
        if opts.fetch then
            function more.fetch(key)
                return opts.fetch(Media.Flat(key))
            end
        end
        -- "General" shows the texture it stands for, and says its name: "Lustre Fire (Tube) (General)".
        local general = string.match(tostring(values.general), "^(.+) %b()$")
        local behind = general and Media.LookOf("lsm:" .. general)
        more.over = menuGuard(function(row, key)
            Media.LightRow(row, key == "general" and behind or Media.LookOf(key))
        end)
        menu.opts = more
    end
    menu.keys, menu.values = list, texts
    menu.pick = function(key, ...)
        if named(key) then
            resolve() -- a module draws its bars before it says that the setting changed
        end
        return pick(key, ...)
    end
end)

local openMenu = menuGuard(function()
    local home = ns.DUI.Widgets
    if opening or not canHook or type(home) ~= "table" or type(home.OpenMenu) ~= "function" then
        return
    end
    opening = wrap(home, "OpenMenu", function(open, owner, keys, values, current, pick, width, opts, ...)
        local menu = { keys = keys, values = values, pick = pick, opts = opts }
        offer(menu, owner)
        return open(owner, menu.keys, menu.values, current, menu.pick, width, menu.opts, ...)
    end)
end)

local function refreshMenus()
    if ns.Get("menuLooks") ~= "flat" then
        openMenu()
    elseif opening then
        me.Unhook(opening)
        opening = nil
    end
end
me.On("Login", refreshMenus)
me.On("StyleChanged", refreshMenus)
ns.OnSetting("menuLooks", refreshMenus)
