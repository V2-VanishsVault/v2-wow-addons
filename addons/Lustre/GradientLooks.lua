-- What the Color page shows about a place (ADR-0106): how it looks now, for the live example, and why
-- the player may not see its gradient in game, with a way to fix that where a setting can. Only reads;
-- a fix is written by GradientPlaces.lua, from the player's click.
local _, ns = ...
if not ns.me then
    return
end

local API, Places = ns.API, ns.Places

local function get(scope, path)
    return path and API.GetSetting(scope, path)
end

-- ---------------------------------------------------------------------------------------------
-- How a place looks
-- ---------------------------------------------------------------------------------------------

-- Colors eased toward their own gray by a share, then dimmed. Bars take both from two of DaylightUI's
-- settings; the accent has a setting of its own ("Color softness") and is not dimmed; the glow's own
-- colors are drawn as they are saved.
local function eased(colors, amount, light)
    amount = type(amount) == "number" and math.max(0, math.min(1, amount)) or 0
    light = type(light) == "number" and light or 1
    local out = {}
    for i, color in ipairs(colors) do
        local gray = 0.299 * color[1] + 0.587 * color[2] + 0.114 * color[3]
        out[i] = {}
        for k = 1, 3 do
            out[i][k] = (color[k] + (gray - color[k]) * amount) * light
        end
    end
    return out
end

local function asBar(colors)
    return eased(colors, get("general", "softness"), get("general", "brightness"))
end

-- The one color DaylightUI shows in place of a gradient while its gradients are off: the middle.
local function middle(colors)
    local low, high = colors[math.floor((#colors + 1) / 2)], colors[math.ceil((#colors + 1) / 2)]
    return { (low[1] + high[1]) / 2, (low[2] + high[2]) / 2, (low[3] + high[3]) / 2 }
end

-- The colors in a place's custom gradient settings, ours or the player's own.
local function savedStops(place)
    local out = {}
    if place.ends then
        for i, path in ipairs(place.ends) do
            out[i] = get(place.scope, path)
        end
    else
        local base = place.stops[1]
        for i = 1, get(place.scope, base .. ".count") or 0 do
            out[i] = get(place.scope, base .. ".c" .. i)
        end
    end
    return out
end

local function classColors(gradient)
    local _, class = UnitClass("player")
    local r, g, b = API.ClassColor(class) -- as the bars show it, so it is not eased again
    if type(r) ~= "number" then
        return nil
    end
    -- Near enough: which two colors a class gradient has is not in DaylightUI's API.
    return gradient and { { r * 0.55, g * 0.55, b * 0.55 }, { r, g, b } } or { { r, g, b } }
end

-- The accent: the colors of a custom gradient, else "accent", which DaylightUI paints itself. Its own
-- painter would show only the two ends of a custom gradient; bars and borders run through all of it.
local function accentColors()
    if get("general", "accent") == "customGradient" then
        local stops = savedStops({ scope = "general", stops = { "accentGradient" } })
        if #stops > 0 then
            return eased(stops, get("general", "accentSoftness"))
        end
    end
    return "accent"
end

-- The colors of a place as DaylightUI draws them and whether they are the accent's; or nil when a plugin
-- cannot know them, such as "by health", which changes all the time.
local function colorsOf(place, depth)
    if not place.bar and place.mode == "accent" then
        return accentColors(), true
    end
    local mode = get(place.scope, place.mode)
    local draw = place.bar and asBar or eased -- the glow: as saved
    if mode == (place.value or "customGradient") then
        local stops = savedStops(place)
        return #stops > 0 and draw(stops) or nil
    end
    local follows = place.follows and place.follows[mode]
    if follows and depth < 3 then
        local other = Places.Find(follows)
        if other then
            return colorsOf(other, depth + 1)
        end
    elseif mode == "custom" and type(get(place.scope, place.one)) == "table" then
        return draw({ get(place.scope, place.one) })
    elseif mode == "class" or mode == "classGradient" then
        -- The experience bar and the meters shade the class color while their own switch is on.
        return classColors(mode == "classGradient" or (place.switch and get(place.scope, place.switch) == true))
    elseif mode == "accent" then
        return accentColors(), true
    end
    return nil
end

-- The bar texture a place wears: its unit frame's own, else the one of Look, Appearance.
local function textureOf(place)
    local power = place.frame and string.find(place.mode, "Power", 1, true)
    local key = place.frame and get(place.scope, place.frame .. ".media." .. (power and "power" or "health"))
    if type(key) ~= "string" or key == "general" then
        key = get("general", "barTexture")
    end
    key = ns.Media and ns.Media.Flat(key) or key -- "Lustre Fire (Tube)" has the picture of Lustre Fire (ADR-0120)
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    local name = type(key) == "string" and string.match(key, "^lsm:(.+)$") or "DaylightUI"
    return LSM and LSM:Fetch("statusbar", name, true) or "Interface\\Buttons\\WHITE8X8"
end

-- How far the right and the left end of a bar lean, as shares of its height. Below 0 its foot sticks out. Of a unit
-- frame only the inner end is shown. On nameplates it is the health bar of enemies: friendly ones have straight ends.
local function leanOf(place)
    if place.scope == "Nameplates" and place.mode == "healthColor" then
        local left, right = ns.Tints.PlateLean()
        return right, left
    end
    local frame = place.frame or (place.scope == "UnitFrames" and string.find(place.mode, "^colors%.") and "player")
    if not frame or get("UnitFrames", frame .. ".slant") ~= true then
        return 0
    end
    local lean = get("UnitFrames", get("UnitFrames", frame .. ".ownAngle") == true and frame .. ".lean" or "look.slant")
    lean = type(lean) == "number" and lean or 0
    return get("UnitFrames", frame .. ".slantUnder") == true and -lean or lean
end

-- The one color a place shows while its own switch or all of DaylightUI's gradients are off.
local function flattened(place, colors, accent)
    if get(place.scope, place.switch) == false then
        if colors == "accent" then
            return { { API.Accent() } }
        elseif place.flat == "last" and not accent then
            return { colors[#colors] }
        end
    elseif colors == "accent" or place.id == "glow" or not Places.Flat() then
        return colors -- DaylightUI flattens its accent itself, and never the glow's two colors
    end
    return { middle(colors) }
end

--- How a place looks now, for the example:
---   shape     "bar", "box" (borders, glow) or "strip" (the accent)
---   colors    a list of colors, "accent", or nil when there are none to show
---             (in the order they are drawn: DaylightUI turns the target's bars round)
---   unknown   true when the place has colors that DaylightUI does not tell a plugin
---   vertical, texture, lean, leanLeft (or nil) = how a bar is drawn; lit = whether the box has its glow
---   word      what it wears: our gradient's name, or DaylightUI's word for its color
function Places.Look(place)
    local state, gradient, inverted = Places.Current(place)
    local colors, accent = colorsOf(place, 1)
    local look = { word = Places.ModeWord(place), colors = colors and flattened(place, colors, accent) }
    look.unknown = colors == nil
    if state == "ours" then
        look.word = gradient.name .. (inverted and ", inverted" or "")
    end
    if place.bar then
        look.shape = "bar"
        look.texture, look.lean, look.leanLeft = textureOf(place), leanOf(place)
        -- The accent always runs from left to right, and is not turned round on the target.
        look.vertical = not accent and get("general", "gradients.orientation") == "VERTICAL"
        local mirrored = place.frame == "target" or place.frame == "targettarget"
        mirrored = mirrored and not accent and not look.vertical and get("UnitFrames", "colors.mirrorGradient") ~= false
        if mirrored and look.colors and #look.colors > 1 then
            look.colors = Places.StopsOf({ stops = look.colors }, true)
            look.word = look.word .. " (DaylightUI mirrors it on this frame)"
        end
    elseif place.id == "accent" then
        look.shape = "strip"
    else
        look.shape = "box"
        look.lit = place.id == "glow" and not Places.Gated(place)
        -- Without gradients the borders do not take the accent at all.
        if place.also and (get(place.scope, place.also[1]) ~= true or Places.Flat()) then
            look.colors, look.word, look.unknown = nil, "The plain border color", false
        elseif place.gate and not look.lit then
            look.colors, look.word, look.unknown = nil, "Switched off", false
        end
    end
    if look.unknown then
        look.word = look.word .. " (its colors cannot be shown here)"
    end
    return look
end

-- ---------------------------------------------------------------------------------------------
-- Why the player may not see it
-- ---------------------------------------------------------------------------------------------

-- Unit frames that have a color of their own, where the shared one was meant to go. Only those whose row
-- DaylightUI would let the player change now: the others are off, hidden or replaced by another frame, and
-- one refused write would take the whole fix back. kind = "Health" or "Power"; among = Places.FRAMES or
-- Places.RAID.
local function keepers(shared, kind, among, out)
    local _, gradient, inverted = Places.Current(shared)
    for _, frame in ipairs(among) do
        local path = frame[1] .. ".color" .. kind
        local mode = get("UnitFrames", path)
        local own = mode ~= nil and mode ~= "global" and mode ~= "player"
        if own and Places.Writable("UnitFrames", path) == true then
            local place = Places.Find("UnitFrames:" .. path)
            local its, way
            if place then
                its, way = select(2, Places.Current(place))
            end
            if not gradient or its ~= gradient or way ~= inverted then
                out[#out + 1] = { name = frame[2], path = path, shared = shared }
            end
        end
    end
    return out
end

-- Bar animations DaylightUI once had. A bar still set to one shows Flow.
local RETIRED = { silk = true, prism = true, aurora = true, stars = true, liquid = true, heart = true, storm = true }

-- Whether a bar animation fills the whole bar with rolling colors: Flow, and every style that runs over
-- it, as some of ours do. "auto" ("By power type") is Flow too, but not for rage. Only your own bars are
-- asked for that: another unit's power changes with the unit.
local function fillsBar(style, yours)
    if style == "auto" then
        local token = yours and select(2, UnitPowerType("player"))
        return issecretvalue(token) or token ~= "RAGE"
    end
    return style == "flow" or RETIRED[style] == true or (ns.flowMotions ~= nil and ns.flowMotions[style] == true)
end

-- The unit frames that take a shared color: directly, or as the personal display does, by following the
-- player frame.
local function takes(id, kind)
    local mode = get("UnitFrames", id .. ".color" .. kind)
    if mode == "player" then
        mode = get("UnitFrames", "player.color" .. kind)
    end
    return mode == "global"
end

-- Adds the bars of a place that a bar animation covers with colors of its own: { name, scope, path }, and
-- page when DaylightUI refuses the change until the player picks that bar in the animation's card.
local function covered(place, out)
    local function check(scope, name, path, yours)
        local colors = get(scope, path .. ".colors")
        if colors ~= nil and colors ~= "bar" and fillsBar(get(scope, path .. ".style"), yours) then
            local can, row = Places.Writable(scope, path .. ".colors")
            if can then
                local page = can == "pick" and row.page or nil
                out[#out + 1] =
                    { name = name, scope = scope, path = path .. ".colors", hidden = can == "pick", page = page }
            end
        end
    end
    for _, fx in ipairs(place.fx or {}) do
        check(place.scope, fx[1], fx[2], place.frame == "player" or place.frame == "personal")
    end
    local kind = place.id == Places.SHARED_HEALTH and "Health" or place.id == Places.SHARED_POWER and "Power"
    if kind then
        for _, among in ipairs({ Places.FRAMES, Places.RAID }) do
            for _, frame in ipairs(among) do
                local id = frame[1]
                if takes(id, kind) then
                    check(
                        "UnitFrames",
                        frame[2],
                        id .. ".barFx." .. string.lower(kind),
                        id == "player" or id == "personal"
                    )
                end
            end
        end
    end
    return out
end

local NAMED = 4 -- how many names a line lists before "and 3 more"

local function namesOf(list)
    local names, seen = {}, {}
    for _, item in ipairs(list) do
        if not seen[item.name] then
            seen[item.name] = true
            names[#names + 1] = item.name
        end
    end
    local text = table.concat(names, ", ", 1, math.min(#names, NAMED))
    return #names > NAMED and text .. " and " .. (#names - NAMED) .. " more" or text
end

local function fix(place, list)
    return function()
        for _, step in ipairs(list) do
            step.place = {}
        end
        Places.Fix(place, list)
    end
end

-- One line and one button for what keeps bars from showing a place's gradient: frames with a color of
-- their own (kept), bars whose gradient switch is off (flat) and bars under an animation (over). Nil when
-- there are none.
local function barsReason(place, kept, flat, over)
    local texts, list, buttons, page = {}, {}, {}, nil
    if #kept > 0 then
        texts[#texts + 1] = "These frames keep their own color: " .. namesOf(kept) .. "."
        buttons[#buttons + 1] = "Use it on these frames too"
        for _, item in ipairs(kept) do
            list[#list + 1] = { scope = "UnitFrames", path = item.path, value = "global", shared = item.shared }
        end
    end
    if #flat > 0 then
        texts[#texts + 1] = place.group
                and "Their own gradient switch is off, so these show one flat color: " .. namesOf(flat) .. "."
            or "This bar's own gradient switch is off, so it shows one flat color."
        buttons[#buttons + 1] = place.group and "Turn them on" or "Turn it on"
        for _, item in ipairs(flat) do
            list[#list + 1] = { scope = item.scope, path = item.path, value = true }
        end
    end
    if #over > 0 then
        texts[#texts + 1] = "A bar animation with colors of its own covers it here: " .. namesOf(over) .. "."
        local before = #list
        for _, item in ipairs(over) do
            if item.hidden then
                page = page or item.page and item
            else
                list[#list + 1] = { scope = item.scope, path = item.path, value = "bar" }
            end
        end
        if #list > before then
            buttons[#buttons + 1] = "Give the animation the bar's colors"
        end
    end
    if #texts == 0 then
        return nil
    end
    local reason = { text = table.concat(texts, " ") }
    if #list > 0 then
        reason.button = #buttons > 1 and "Show it on all of these" or buttons[1]
        reason.fix = fix(place, list)
    elseif page then
        -- DaylightUI takes the change only while that bar is picked in its card. Opening the row picks it.
        reason.text = reason.text .. " Set its Animation colors to the bar's own."
        reason.button = "Show me that setting"
        reason.fix = function()
            API.OpenOptions(page.page, page.path)
        end
    end
    return reason
end

-- Adds a bar whose own gradient switch is off, unless the bar itself is off too.
local function switchOff(place, out)
    if get(place.scope, place.switch) == false and Places.Writable(place.scope, place.switch, place.window) == true then
        out[#out + 1] = { name = place.label, scope = place.scope, path = place.switch }
    end
    return out
end

-- What keeps a gradient from showing for as long as nobody changes a setting. passing = it is no
-- obstacle, only when the player sees the bar.
local function lasting(place)
    local state = Places.Current(place)
    if Places.Gated(place) then
        return {
            text = "The border glow is off, so there is nothing to color yet.",
            button = "Turn the border glow on",
            fix = fix(place, { { scope = place.scope, path = place.gate[1], value = place.gate[3] } }),
        }
    elseif Places.Flat() and place.id ~= "glow" then
        return {
            text = place.also and "DaylightUI's gradients are switched off, so the borders stay plain."
                or "DaylightUI's gradients are switched off, so it shows one flat color.",
            button = "Turn gradients on",
            fix = fix(place, { { scope = "general", path = "gradients.off", value = false, flip = true } }),
        }
    elseif state == "none" then
        return nil
    elseif state == "mixed" then
        return { text = "Your bars have different colors now. Pick a gradient to give them all the same one." }
    end

    if place.group then
        local kept, flat, over = {}, {}, {}
        for _, member in ipairs(place.places) do
            if member.id == Places.SHARED_HEALTH then
                keepers(member, "Health", Places.RAID, kept)
            elseif member.id == Places.SHARED_POWER then
                keepers(member, "Power", Places.RAID, kept)
            end
            switchOff(member, flat)
            covered(member, over)
        end
        return barsReason(place, kept, flat, over)
    end

    for _, path in ipairs(place.on or {}) do
        if get(place.scope, path) == false then
            return { text = "This bar is switched off in DaylightUI's options, so it is not on your screen." }
        end
    end
    local kept = {}
    if place.id == Places.SHARED_HEALTH or place.id == Places.SHARED_POWER then
        local kind = place.id == Places.SHARED_HEALTH and "Health" or "Power"
        keepers(place, kind, Places.RAID, keepers(place, kind, Places.FRAMES, kept))
    end
    return barsReason(place, kept, switchOff(place, {}), covered(place, {}))
        or (place.when and { text = place.when, passing = true })
end

--- Why the player may not see a place's gradient in game: { text, button, fix }, or nil. button and fix
--- are there only when something can be done about it.
function Places.Reason(place)
    local reason = lasting(place)
    if Places.Waiting(place) then
        if not reason or reason.passing then
            return { text = "Saved. DaylightUI shows it when the fight ends." }
        end
        reason.text = reason.text .. " What you changed is drawn when the fight ends."
    end
    return reason or nil
end
