-- The player's own arrow on the minimap and on the world map (ADR-0113). Both were in the owner's Dream Arrows
-- Classic; the code here is new.
--
-- The minimap: this client has no call to change the game's arrow or to hide it, so ours lies over it.
-- The world map: the game draws its arrow from a picture that is set by name. While ours is there it gets a clear
-- picture, and afterwards its own name again. Where the game does not tell AddOns where the player is or which way
-- they look (dungeons, some fights), ours goes and the game's comes back.
local _, ns = ...
if not ns.me then
    return
end

local Art, Arrows = ns.ArrowArt, ns.Arrows

-- ---------------------------------------------------------------------------------------------
-- The minimap
-- ---------------------------------------------------------------------------------------------

do
    local HEIGHT, ABOVE = 22, 10 -- ABOVE: frame levels over the minimap
    local handle, driver, arrow

    local function turn()
        if GetCVarBool("rotateMinimap") then
            arrow.SetAngle(0) -- the map turns, the player always looks up
        else
            arrow.SetAngle((GetPlayerFacing()))
        end
    end

    handle = Arrows.Register({
        id = "minimap",
        label = "Minimap arrow",
        height = HEIGHT,
        hint = "The game's own arrow stays under yours, because it cannot be hidden. A larger size covers more of it.",
        available = function()
            if type(Minimap) == "table" and type(GetPlayerFacing) == "function" and type(GetCVarBool) == "function" then
                return true
            end
            return false, "The game's minimap is not there."
        end,
        on = function(look)
            driver = driver or CreateFrame("Frame", nil, Minimap)
            arrow = Art.Attach(Minimap, { layer = "OVERLAY", level = ABOVE })
            arrow.SetHeight(HEIGHT)
            arrow.SetLook(look)
            driver:SetScript("OnUpdate", handle.Guard(turn))
            driver:Show()
            turn()
        end,
        repaint = function(look)
            arrow.SetLook(look)
        end,
        off = function()
            if driver then
                driver:SetScript("OnUpdate", nil)
                driver:Hide()
            end
            if arrow then
                arrow.Release()
                arrow = nil
            end
        end,
    })
end

-- ---------------------------------------------------------------------------------------------
-- The world map
-- ---------------------------------------------------------------------------------------------

do
    local HEIGHT, ABOVE = 34, 20 -- ABOVE: frame levels over the game's arrow
    local PIN = "GroupMembersPinTemplate" -- the one pin that draws the player and the group
    local GAME = "UI-WorldMapArrow" -- the name the game itself gives it (GroupMembersDataProvider.lua)
    local CLEAR = ns.Texture("arrows/clear")
    -- The game makes a small table for each answer about the position, so it is asked 20 times a second, not every
    -- frame. The angle follows every frame.
    local ASK = 0.05

    local handle, driver, arrow
    local picture -- the name or file we last gave the game's arrow
    local cleared = false -- the game's arrow has the clear picture
    local wasOn = false
    local since, mapShown, x, y = 0, nil, nil, nil -- where the player is, 0 to 1 from the top left; nil = not known
    local placedX, placedY, placedZoom, placedWide, placedTall

    local function gamePin()
        local step, state, first = WorldMapFrame:EnumeratePinsByTemplate(PIN)
        local pin = step(state, first)
        return type(pin) == "table" and type(pin.SetPinTexture) == "function" and pin or nil
    end

    local function setGameArrow(name)
        if picture ~= name then
            local pin = gamePin()
            if pin then
                pin:SetPinTexture("player", name)
                picture, cleared = name, name == CLEAR
            end
        end
    end

    -- Some maps show no icons at all. There the game hides its own arrow, so ours stays away too.
    local function hidesIcons(map)
        local hides = type(C_Map.GetMapDisplayInfo) == "function" and C_Map.GetMapDisplayInfo(map)
        return not issecretvalue(hides) and hides == true
    end

    local function ask(map)
        x, y = nil, nil
        if hidesIcons(map) then
            return
        end
        local spot = C_Map.GetPlayerMapPosition(map, "player")
        if issecretvalue(spot) or type(spot) ~= "table" then
            return
        end
        local across, down = spot:GetXY()
        if issecretvalue(across) or issecretvalue(down) then
            return
        end
        -- (0, 0) is the game's answer for "not on this map".
        if type(across) == "number" and type(down) == "number" and (across > 0 or down > 0) then
            x, y = across, down
        end
    end

    local function place()
        local canvas, zoom = WorldMapFrame:GetCanvas(), WorldMapFrame:GetCanvasScale()
        if type(zoom) ~= "number" or zoom <= 0 then
            zoom = 1
        end
        local wide, tall = canvas:GetWidth(), canvas:GetHeight()
        if x == placedX and y == placedY and zoom == placedZoom and wide == placedWide and tall == placedTall then
            return
        end
        placedX, placedY, placedZoom, placedWide, placedTall = x, y, zoom, wide, tall
        -- One size on screen at every zoom: the arrow's scale undoes the map's, so its offsets carry the zoom.
        local frame = arrow.frame
        frame:SetScale(1 / zoom)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", canvas, "TOPLEFT", x * wide * zoom, -y * tall * zoom)
    end

    local function update(_, elapsed)
        local map = WorldMapFrame:GetMapID()
        since = since + elapsed
        if map ~= mapShown or since >= ASK then
            since, mapShown = 0, map
            if type(map) == "number" then
                ask(map)
            else
                x, y = nil, nil
            end
        end
        local facing = nil
        if x then
            facing = GetPlayerFacing()
        end
        if issecretvalue(facing) or facing ~= nil then
            place()
            arrow.SetAngle(facing)
            setGameArrow(CLEAR)
        else
            arrow.SetAngle(nil)
            setGameArrow(GAME)
        end
    end

    -- Each time the map opens: it may have moved its arrow to another level, or set its picture again.
    local function opened()
        picture, mapShown = nil, nil
        local pin = gamePin() or WorldMapFrame:GetCanvas()
        arrow.frame:SetFrameLevel(pin:GetFrameLevel() + ABOVE)
        update(driver, 0)
    end

    handle = Arrows.Register({
        id = "map",
        label = "World map arrow",
        height = HEIGHT,
        hint = "Where the game does not tell addons where you are, as in dungeons, you see the game's own arrow.",
        available = function()
            local map = WorldMapFrame
            if
                type(map) == "table"
                and type(map.EnumeratePinsByTemplate) == "function"
                and type(map.GetCanvas) == "function"
                and type(map.GetCanvasScale) == "function"
                and type(map.GetMapID) == "function"
                and type(C_Map) == "table"
                and type(C_Map.GetPlayerMapPosition) == "function"
                and type(GetPlayerFacing) == "function"
            then
                return true
            end
            return false, "The world map works another way in this version, so it keeps the game's arrow."
        end,
        note = function()
            if wasOn and not arrow then
                return "The game's own arrow should be back on the world map. If it is not, type /reload."
            end
        end,
        on = function(look)
            wasOn = true
            arrow = Art.Attach(WorldMapFrame:GetCanvas(), { level = ABOVE })
            arrow.SetHeight(HEIGHT)
            arrow.SetLook(look)
            placedX = nil
            -- A child of the map: it runs only while the map is open, so the map itself needs no hook.
            driver = driver or CreateFrame("Frame", nil, WorldMapFrame)
            driver:SetScript("OnShow", handle.Guard(opened))
            driver:SetScript("OnUpdate", handle.Guard(update))
            driver:Show()
            if driver:IsVisible() then
                opened()
            end
        end,
        repaint = function(look)
            arrow.SetLook(look)
        end,
        off = function()
            if driver then
                driver:SetScript("OnShow", nil)
                driver:SetScript("OnUpdate", nil)
                driver:Hide()
            end
            if arrow then
                arrow.Release()
                arrow = nil
            end
            if cleared then
                picture = nil
                setGameArrow(GAME)
            end
        end,
    })
end
