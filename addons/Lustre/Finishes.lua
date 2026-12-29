-- The 3D looks: light laid over DaylightUI's bars (ADR-0116). One picture for each look darkens the edges of a bar
-- and lightens its bright line, in a normal blend, so it works on every bar texture and color: ours, DaylightUI's
-- own and those of other AddOns. Each bar gets one texture, a child of the bar itself, tied to its fill and to the
-- fill's masks by the two calls DaylightUI uses for its own overlays. A bar's value is never asked for: the light
-- follows the fill by its anchors, so it works with secret values and runs no code while a bar moves.
--
-- A look comes from our Textures page, or from the name of the picked texture, "Lustre Fire (Tube)" (Media.lua,
-- ADR-0120). The name goes first. Only a name reaches the bars in DaylightUI's windows, the shields and the execute
-- range of the nameplates.
--
-- This leans on DaylightUI's internals: checked, guarded (ns.finishError) and listed in ADR-0116 and ADR-0120. While
-- no look is picked there is no hook, no frame and no texture.
local _, ns = ...
if not ns.me then
    return
end

local API, me, DUI, Media = ns.API, ns.me, ns.DUI, ns.Media
local Style = DUI.Style
local Finishes = {}
ns.Finishes = Finishes

-- In the order of the page. The ids are in file names and in the player's settings.
Finishes.FINISHES = {
    { id = "tube", label = "Tube", desc = "a round rod with a bright line" },
    { id = "glass", label = "Glass", desc = "a pane with its top half lit" },
    { id = "bevel", label = "Bevel", desc = "a raised plate with a bright top edge" },
    { id = "ingot", label = "Ingot", desc = "a bar of metal with a bright rim" },
    { id = "satin", label = "Satin", desc = "a ribbon with a soft sheen" },
    { id = "velvet", label = "Velvet", desc = "deep edges round a soft glow" },
}
Finishes.NONE, Finishes.SAME = "none", "same"

--- The kinds of bar that can have a look of their own: finishFor.<id>.
Finishes.KINDS = {
    { id = "health", label = "Health" },
    { id = "power", label = "Power" },
    { id = "group", label = "Party and raid" },
    { id = "cast", label = "Cast bars" },
    { id = "plate", label = "Nameplates" },
    { id = "points", label = "Combo points and resources" },
    { id = "swing", label = "Swing timer" },
    { id = "cooldown", label = "Cooldown Manager" },
    { id = "xp", label = "Experience and reputation" },
    { id = "meter", label = "Damage meter" },
    { id = "quest", label = "Quest progress" },
    { id = "tooltip", label = "Tooltip" },
}

local byId, byLabel = {}, {}
for _, finish in ipairs(Finishes.FINISHES) do
    byId[finish.id], byLabel[finish.label] = finish, finish
end

--- The look with this name ("Tube"), or nil.
function Finishes.ByLabel(label)
    return byLabel[label]
end

-- A slot is DaylightUI's name for a bar that can have a texture of its own.
local EXPERIENCE = "panel.xp"
local KIND_OF = {
    ["uf.druid"] = "power",
    ["uf.combo"] = "points",
    ["uf.swing"] = "swing",
    ["bars.cdm"] = "cooldown",
    [EXPERIENCE] = "xp",
    ["panel.meter"] = "meter",
    ["quests.progress"] = "quest",
    ["tooltip.health"] = "tooltip",
}
local KIND_BY_START = {
    { "^uf%.party%.", "group" },
    { "^uf%.partyPet%.", "group" },
    { "^uf%.raid%.", "group" },
    { "^uf%.cast%.", "cast" },
    { "^uf%.res%.", "points" },
    { "^plates%.", "plate" },
    { "^uf%.[^.]+%.health$", "health" },
    { "^uf%.[^.]+%.power$", "power" },
}

--- The kind of a slot, or nil: that bar follows "All bars".
function Finishes.KindOf(slot)
    if type(slot) ~= "string" then
        return nil
    end
    if KIND_OF[slot] then
        return KIND_OF[slot]
    end
    for _, entry in ipairs(KIND_BY_START) do
        if string.find(slot, entry[1]) then
            return entry[2]
        end
    end
end

--- The look of a kind (nil: all bars) as it shows: one of FINISHES, or nil for none. A word we do not know counts
--- as the default.
function Finishes.Look(kind)
    local id = kind and ns.Get("finishFor." .. kind)
    if id ~= Finishes.NONE and not byId[id] then
        id = ns.Get("finish")
    end
    return byId[id]
end

function Finishes.File(id)
    return ns.Texture("light-" .. id)
end

function Finishes.Strength()
    local strength = ns.Get("finishStrength")
    return type(strength) == "number" and strength or 1
end

-- The slots whose name is not for a bar of Style.Bar: these two have their own light (below).
local WINDOWS, EXECUTE = "windows.bar", "plates.execute"
local OTHER = { [WINDOWS] = true, [EXECUTE] = true }

-- What a slot shows, through DaylightUI's own rules: its own pick, else its parent's, else that of all bars.
local function pickOf(slot)
    if Media and Media.NamesWork() then
        return Style.BarKey(slot)
    end
end
local function lookNamed(slot)
    return Media and Media.LookOf(pickOf(slot)) or nil
end

--- The look in the name of the texture that bars of a kind (nil: all bars) have. Gives the texture's name, the look,
--- and whether all bars of that kind have it so; or nil.
function Finishes.Named(kind)
    local slots = {}
    if kind and Media then
        for id, slot in pairs(Media.Slots()) do
            if type(slot) == "table" and slot.kind == "bar" and not OTHER[id] and Finishes.KindOf(id) == kind then
                slots[#slots + 1] = id
            end
        end
        table.sort(slots)
    end
    if #slots == 0 then
        slots[1] = false -- the pick for all bars
    end
    local value, look
    local all = true
    for _, id in ipairs(slots) do
        local pick = pickOf(id or nil)
        local one = Media and Media.LookOf(pick)
        if one and not look then
            value, look = pick, one
        end
        all = all and one ~= nil and one == look
    end
    if look then
        return string.match(value, "^lsm:(.+)$"), look, all
    end
end

--- False when this DaylightUI cannot do it, or after an error.
function Finishes.Works()
    return Finishes.ready == true and ns.finishError == nil
end

local function anyLook()
    if Finishes.Look() then
        return true
    end
    for _, kind in ipairs(Finishes.KINDS) do
        if Finishes.Look(kind.id) then
            return true
        end
    end
    return false
end

if type(Style) ~= "table" or type(EnumerateFrames) ~= "function" then
    return
end
for _, name in ipairs({ "Bar", "TrackBar", "BarBack", "BarSlot", "FollowFill", "SameMasks" }) do
    if type(Style[name]) ~= "function" then
        return
    end
end
for _, name in ipairs({ "Hook", "Wrap", "Unhook" }) do
    if type(me[name]) ~= "function" then
        return
    end
end

Finishes.ready = true

-- The unit frames' own table, for the shields.
local function unitFrames()
    local UF = ns.Internal("UnitFrames", "UF")
    return UF and type(UF.StylePrediction) == "function" and UF or nil
end

--- True when a shield can have a look.
function Finishes.ShieldsWork()
    return Finishes.Works() and unitFrames() ~= nil
end

-- The nameplates' own table, for the execute range.
local function nameplates()
    local Plate = ns.Internal("Nameplates", "Plate")
    return Plate and type(Plate.LayoutExecute) == "function" and type(Plate.UpdateExecute) == "function" and Plate
        or nil
end

--- True when the execute range can have a look.
function Finishes.ExecuteWorks()
    return Finishes.Works() and nameplates() ~= nil
end

-- Over DaylightUI's tints for a cast, a class or an execute (1 to 4), under its own shading (7).
local SUBLEVEL = 5

local lights = setmetatable({}, { __mode = "k" }) -- bar -> our texture, or false while it never had one
local fillOf = setmetatable({}, { __mode = "k" }) -- bar -> the fill our texture is tied to
local hooks -- nil while no look is picked
local queue, asked = {}, false

local shields = setmetatable({}, { __mode = "k" }) -- a shield's bar -> "shield" or "over"
local pills = setmetatable({}, { __mode = "k" }) -- a bar in a window -> our texture, or false
local executes = setmetatable({}, { __mode = "k" }) -- a nameplate -> our textures on its execute range, by name
local parts = {} -- "windows", "shields", "execute" -> their hook, while a name asks for a look there

-- True when another plugin has claimed this bar's fill (me.Paint with owns). The frame DaylightUI knows is up to
-- three parents above the bar.
local function claimed(bar, slot)
    local report = DUI.APIReport
    if type(slot) ~= "string" or type(report) ~= "table" or type(report.OwnedOn) ~= "function" then
        return false
    end
    local kind = Finishes.KindOf(slot)
    local part = string.find(slot, "%.health$") and "healthFill"
        or string.find(slot, "%.power$") and "powerFill"
        or (slot == "plates.cast" or kind == "cast" or kind == "meter" or kind == "xp") and "fill"
    local frame = part and bar
    for _ = 1, 3 do
        frame = frame and frame:GetParent()
        if frame and report.OwnedOn(frame, part) == true then
            return true
        end
    end
    return false
end

-- True for a bar that lets the one below show through: a light there would darken that one twice. Such a bar hides its
-- empty part. On health and power it is a heal or the cost of a spell. Elsewhere the fill tells: a druid's faint part
-- is see-through; the low mana of a healer and the energy that takes the place of a druid's bar are solid and need
-- their own light. The experience bar hides its empty part too, but is a bar of its own.
local function seeThrough(bar, slot)
    local back = Style.BarBack(bar)
    if not back or back:IsShown() or slot == EXPERIENCE then
        return false
    end
    if type(slot) == "string" and (string.find(slot, "%.health$") or string.find(slot, "%.power$")) then
        return true
    end
    local alpha = bar:GetStatusBarTexture():GetAlpha()
    return issecretvalue(alpha) or type(alpha) ~= "number" or alpha < 0.99
end

-- The look this bar should wear, or nil.
local function lookFor(bar)
    if bar:GetObjectType() ~= "StatusBar" or not bar:GetStatusBarTexture() then
        return nil
    end
    if shields[bar] then -- see-through, but its light is asked for by name
        return Media.LookOf(Media.ShieldPick(shields[bar] == "over"))
    end
    local slot = Style.BarSlot(bar)
    if seeThrough(bar, slot) or claimed(bar, slot) then
        return nil
    end
    return lookNamed(slot) or Finishes.Look(Finishes.KindOf(slot))
end

-- As strong as the slider says; on a shield no stronger than the shield itself.
local function strengthOn(bar)
    local strength = Finishes.Strength()
    if shields[bar] then
        local _, _, _, alpha = bar:GetStatusBarColor()
        if not issecretvalue(alpha) and type(alpha) == "number" then
            strength = strength * alpha
        end
    end
    return strength
end

local function dress(bar)
    local light = lights[bar]
    if bar:IsForbidden() then -- a nameplate can be closed to AddOns later
        if light then
            ns.Try(light.Hide, light)
        end
        return
    end
    local look = lookFor(bar)
    if not look then
        if light then
            light:Hide()
        end
        return
    end
    if not light then
        light = bar:CreateTexture(nil, "ARTWORK", nil, SUBLEVEL)
        light:SetBlendMode("BLEND")
        lights[bar] = light
    end
    local fill = bar:GetStatusBarTexture()
    if fillOf[bar] == fill then
        if shields[bar] then
            Style.SameMasks(light, fill) -- a shield's ends are cut anew with each layout
        end
    else
        fillOf[bar] = fill
        Style.FollowFill(bar, light) -- both also keep up with later changes
        Style.SameMasks(light, fill)
    end
    light:SetTexture(Finishes.File(look.id), "CLAMP", "CLAMP")
    if bar:GetOrientation() == "VERTICAL" then
        light:SetTexCoord(0, 0, 1, 0, 0, 1, 1, 1) -- a quarter turn: the rod stands up, lit from the left
    else
        light:SetTexCoord(0, 1, 0, 1)
    end
    light:SetAlpha(strengthOn(bar))
    light:Show()
end

-- A bar in one of DaylightUI's windows. It draws a rounded fill of its own there and lays the picked texture over it,
-- cut round by two masks. Our light takes the same masks.
local function dressPill(bar)
    if type(bar) ~= "table" then
        return
    end
    local light, look, grain = pills[bar], lookNamed(WINDOWS), bar.grain
    if not look or type(grain) ~= "table" then
        pills[bar] = light or false
        if light then
            light:Hide()
        end
        return
    end
    if not light then
        light = bar:CreateTexture(nil, "ARTWORK", nil, SUBLEVEL)
        light:SetBlendMode("BLEND")
        light:SetAllPoints(bar:GetStatusBarTexture())
        for i = 1, grain:GetNumMaskTextures() do
            light:AddMaskTexture(grain:GetMaskTexture(i))
        end
        pills[bar] = light
    end
    light:SetTexture(Finishes.File(look.id), "CLAMP", "CLAMP")
    light:SetAlpha(Finishes.Strength())
    light:Show()
end

-- The execute range shows a texture of the menus only while it is set to "Bar texture".
local function executeLook()
    if API.GetSetting("Nameplates", "executeTexture") == "bar" then
        return lookNamed(EXECUTE)
    end
end

local function hideExecute(plate)
    for _, light in pairs(executes[plate]) do
        ns.Try(light.Hide, light) -- its nameplate may be closed to AddOns since
    end
end

-- A light on a piece of the execute range, as strong as that piece. It has the piece's slanted corners too.
local function lightPiece(light, look, piece)
    light:SetTexture(Finishes.File(look.id), "CLAMP", "CLAMP")
    if piece then
        light:SetAllPoints(piece)
        for corner = 1, 4 do
            light:SetVertexOffset(corner, piece:GetVertexOffset(corner))
        end
    end
    light:Show()
end

local function executeStrength(key)
    local strength = API.GetSetting("Nameplates", key)
    return Finishes.Strength() * (type(strength) == "number" and strength or 1)
end

-- The execute range of a nameplate lies over the health bar and its light: a faint band, and one that lights up when
-- the enemy is low, or the whole fill does. Whether it is low is secret. DaylightUI hands that answer as an alpha to
-- all in exec.lights, so our light goes in that list, and its strength is the alpha of a frame of its own.
local function dressExecute(plate)
    local exec = type(plate) == "table" and plate.exec
    if type(exec) ~= "table" then
        return
    end
    if executes[plate] then
        hideExecute(plate)
    end
    local look = executeLook()
    if not look or not plate.execOn or exec:IsForbidden() then
        return
    end
    local mine = executes[plate] or {}
    executes[plate] = mine
    if exec.band:IsShown() then
        mine.band = mine.band or exec:CreateTexture(nil, "ARTWORK", nil, 1)
        lightPiece(mine.band, look, exec.band)
        mine.band:SetAlpha(executeStrength("executeRestStrength"))
    end
    local hot, bar = exec.hotTex, plate.health
    local whole = hot ~= nil and hot == exec.fill
    -- (On the whole bar the health bar's own light, if it has one, lies over it already.)
    if not hot or not (whole or hot == exec.lit) or whole and lookFor(bar) then
        return
    end
    local name = whole and "fill" or "lit"
    local light = mine[name]
    if not light then
        local under = whole and bar or exec.hot
        local frame = CreateFrame("Frame", nil, under)
        frame:SetAllPoints(under)
        frame:SetFrameLevel(under:GetFrameLevel()) -- so the spark, the line and the words stay over it
        light = frame:CreateTexture(nil, "ARTWORK", nil, whole and SUBLEVEL or 2)
        light:SetAlpha(0)
        if whole then
            Style.FollowFill(bar, light)
            Style.SameMasks(light, bar:GetStatusBarTexture())
        end
        mine[name] = light
    end
    lightPiece(light, look, not whole and hot or nil)
    light:GetParent():SetAlpha(executeStrength("executeStrength"))
    for _, one in ipairs(exec.lights) do
        if one == light then
            return
        end
    end
    exec.lights[#exec.lights + 1] = light -- (DaylightUI empties the list at each layout)
    if plate.unit then
        nameplates().UpdateExecute(plate)
    end
end

local function dropHooks()
    for _, handle in ipairs(hooks or {}) do
        me.Unhook(handle)
    end
    hooks = nil
end

local function stop()
    dropHooks()
    for name, handle in pairs(parts) do
        me.Unhook(handle)
        parts[name] = nil
    end
    queue = {}
    for _, list in ipairs({ lights, pills }) do
        for _, light in pairs(list) do
            if light then
                ns.Try(light.Hide, light) -- its bar may be closed to AddOns since
            end
        end
    end
    for plate in pairs(executes) do
        hideExecute(plate)
    end
end

local guard = ns.Guard("finishError", stop)

local flush = guard(function()
    asked = false
    local now = queue
    queue = {}
    for bar in pairs(now) do
        dress(bar)
    end
end)

-- A frame later: whoever makes a bar hides its empty part and sets its direction after it is made.
local function soon(bar)
    if type(bar) ~= "table" then
        return
    end
    lights[bar] = lights[bar] or false
    queue[bar] = true
    if not asked then
        asked = true
        C_Timer.After(0, flush)
    end
end

local function checked(handle)
    if type(handle) ~= "table" then
        error("DaylightUI refused a hook")
    end
    return handle
end
local function keep(handle)
    hooks[#hooks + 1] = checked(handle)
end

local function again()
    for bar in pairs(lights) do
        soon(bar)
    end
end

local start = guard(function()
    if hooks then
        return
    end
    hooks = {}
    -- A wrap, because a hook is not told which bar was made.
    keep(me.Wrap(Style, "Bar", function(make, ...)
        local bar = make(...)
        soon(bar)
        return bar
    end))
    -- The game's own bars that DaylightUI styles: the Cooldown Manager's and the tooltip's. One without a slot is
    -- in a window of the game or of another AddOn, and stays as it is. Known bars come by again and again.
    keep(me.Hook(
        Style,
        "TrackBar",
        guard(function(bar)
            if type(bar) == "table" and lights[bar] == nil and Style.BarSlot(bar) then
                soon(bar)
            end
        end)
    ))
    -- Another plugin claims a fill or lets it go: DaylightUI counts both here, and sends plugins no event. It counts
    -- just before a claim ends, and we look a frame later. Without it, the next repaint shows the change.
    local report = DUI.APIReport
    if type(report) == "table" and type(report.Count) == "function" then
        keep(me.Hook(
            report,
            "Count",
            guard(function(_, what)
                if what == "paints" then
                    again()
                end
            end)
        ))
    end
    -- The bars made before now. These two only look into DaylightUI's lists: no foreign frame is touched.
    local frame = EnumerateFrames()
    while frame do
        if Style.BarBack(frame) or Style.BarSlot(frame) then
            soon(frame)
        end
        frame = EnumerateFrames(frame)
    end
end)

-- True when the name of a texture asks for a look on one of the bars above. Our own settings are known before login,
-- DaylightUI's only then.
local loggedIn = false
local function anyName()
    if not Media or not loggedIn then
        return false
    end
    if lookNamed(nil) then
        return true
    end
    for id, slot in pairs(Media.Slots()) do
        if type(slot) == "table" and slot.kind == "bar" and not OTHER[id] and lookNamed(id) then
            return true
        end
    end
    return false
end

local function addShields(frame)
    if type(frame) ~= "table" then
        return
    end
    local function add(bar, which)
        if type(bar) == "table" and type(bar.GetObjectType) == "function" then
            shields[bar] = which
            soon(bar)
        end
    end
    local shield = frame.absorbs
    add(shield, "shield")
    add(type(shield) == "table" and shield.wedge, "shield") -- the piece that fills a slanted gap
    add(frame.healAbsorbs, "shield")
    add(frame.overshield, "over")
end

-- The bars in windows, the shields and the execute range: hooked only while a name asks for it. DaylightUI hands us
-- each of them when it paints it, so a new hook asks for one repaint.
local join = guard(function()
    local function part(name, want, home, fn, after)
        if want and not parts[name] then
            parts[name] = checked(me.Hook(home, fn, guard(after)))
            return true
        elseif not want and parts[name] then
            me.Unhook(parts[name])
            parts[name] = nil
        end
        return false
    end
    local Widgets, UF, Plate = DUI.Widgets, unitFrames(), nameplates()
    local named = Media and loggedIn and Media.NamesWork()
    local windows = named and type(Widgets) == "table" and type(Widgets.PaintBarTexture) == "function"
    local over = named and UF and (Media.LookOf(Media.ShieldPick()) or Media.LookOf(Media.ShieldPick(true)))
    local first = part("windows", windows and lookNamed(WINDOWS) ~= nil, Widgets, "PaintBarTexture", dressPill)
    local second = part("shields", over and true or false, UF, "StylePrediction", addShields)
    local execute = named and Plate and executeLook()
    local third = part("execute", execute and true or false, Plate, "LayoutExecute", dressExecute)
    if (first or second or third) and type(DUI.NotifyStyleChanged) == "function" then
        DUI.NotifyStyleChanged()
    end
end)

local repaint = guard(function()
    again()
    for bar in pairs(pills) do
        dressPill(bar)
    end
    for plate in pairs(executes) do
        dressExecute(plate)
    end
end)

local function refresh()
    join()
    local bars = anyLook() or anyName()
    if bars or next(parts) then
        if bars then
            start()
        else
            dropHooks()
        end
        repaint()
    elseif hooks or next(lights) or next(pills) or next(executes) then
        stop()
    end
end

-- A change made in a fight is saved at once, but DaylightUI lays its frames out only after it.
local fight
local function afterFight()
    if InCombatLockdown() then
        if not fight then
            fight = CreateFrame("Frame")
            fight:SetScript("OnEvent", function(self)
                self:UnregisterEvent("PLAYER_REGEN_ENABLED")
                refresh()
            end)
        end
        fight:RegisterEvent("PLAYER_REGEN_ENABLED")
    end
end

-- Now, at file load, so that the bars DaylightUI makes at login are seen as they are made; and at login, when the
-- profile of the player's talents is known. Later a setting may have turned a bar upright, and a repaint may follow
-- another plugin's claim.
refresh()
me.On("Login", function()
    loggedIn = true
    refresh()
end)
me.On("StyleChanged", refresh)
me.On("SettingChanged", function(scope, key, value)
    if scope == "Lustre" then
        if string.find(key, "^finish") and key ~= "finishPlace" then
            refresh()
        end
    elseif hooks or next(parts) or Media and Media.LookOf(value) or key == "executeTexture" then
        refresh()
        afterFight()
    end
end)
