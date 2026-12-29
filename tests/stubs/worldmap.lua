-- A small fake of the game's world map for the specs of Lustre's arrows: the canvas, its zoom, and the one pin
-- that draws the player, whose picture is set by name. Written from the calls Blizzard_MapCanvas and
-- GroupMembersDataProvider offer; nothing is copied. Use:
--   local map = dofile("tests/stubs/worldmap.lua").install(session)
-- map.frame = WorldMapFrame; map.pin.picture = the name last set; map.zoom, map.id, map.x, map.y, map.facing are
-- what the game answers next (x or facing nil = it does not tell);
-- map.hidesIcons = this map shows none; map.asked = how often it was asked where.
local WorldMap = {}

function WorldMap.install(session)
    local env = session.env
    local map = { zoom = 1, id = 1, x = 0.25, y = 0.5, facing = 1, asked = 0 }
    local frame = env.CreateFrame("Frame", nil, env.UIParent)
    frame:Hide()
    local canvas = env.CreateFrame("Frame", nil, frame)
    canvas:SetSize(1000, 600)
    local pin = env.CreateFrame("Frame", nil, canvas)
    pin:SetFrameLevel(500)
    pin.picture, pin.sets = "UI-WorldMapArrow", 0
    function pin.SetPinTexture(self, unit, name)
        assert(self == pin and unit == "player")
        pin.picture, pin.sets = name, pin.sets + 1
    end
    map.frame, map.canvas, map.pin = frame, canvas, pin
    function frame.GetCanvas()
        return canvas
    end
    function frame.GetCanvasScale()
        return map.zoom
    end
    function frame.GetMapID()
        return map.id
    end
    function frame.EnumeratePinsByTemplate(_, template)
        assert(template == "GroupMembersPinTemplate")
        return next, map.noPin and {} or { [pin] = true }, nil
    end
    env.WorldMapFrame = frame
    env.C_Map = env.C_Map or {}
    function env.C_Map.GetPlayerMapPosition(id, unit)
        assert(id == map.id and unit == "player")
        map.asked = map.asked + 1
        if map.breaks then
            error("broken by the spec")
        end
        return map.x and {
            GetXY = function()
                return map.x, map.y
            end,
        } or nil
    end
    function env.C_Map.GetMapDisplayInfo(id)
        assert(id == map.id)
        return map.hidesIcons
    end
    function env.GetPlayerFacing()
        return map.facing
    end
    return map
end

return WorldMap
