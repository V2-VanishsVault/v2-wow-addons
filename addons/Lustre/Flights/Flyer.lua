-- The creature over the line of the flight window (docs/plan/flights.md, "The gryphon"). One sheet for each kind, 8 x 2
-- cells: nine of a wing beat in the order they are played, the glide, and last the creature in white for a stamp.
--
--   local flyer = ns.Flyer.New(parent)
--   flyer.Is(kind)            "gryphon", "windrider", "hippogryph" or "bat"
--   flyer.Lay(size, moves)    the side of its square, and whether it flaps. Else it holds the glide
--   flyer.At(x, y)            where its body is, from the parent's upper left corner
--   flyer.Step(dt)            flaps. Each frame; no table and no text
--   ns.Flyer.Guess(faction, node)   who flies with "auto": by the faction and the point left. A guess: no call of the
--                             game tells it
--   ns.Flyer.Cell(texture, number)  shows one cell. Flyer.STAMP is the white one
--   ns.Flyer.File(kind), ns.Flyer.StandsIn(kind)   its sheet, and whether that is another creature's
--
-- The cells are changed by our own step and not by the game's FlipBook: nobody has seen yet whether FlipBook takes this
-- file, and the height of the body has to follow the same beat anyway.
local _, ns = ...
if not ns.me then
    return
end

local Flyer = { STAMP = 16 }
ns.Flyer = Flyer

local COLUMNS, ROWS = 8, 2
local BEAT, GLIDE = 9, 10 -- cells of one beat, and the cell of the glide
local BEATS = 2 -- of a second each, then a glide
local GLIDES = { 5, 6.6, 4.2, 5.8 }
local RISE = 2
Flyer.BODY = { x = 0.48, y = 0.6 } -- the body's middle in its cell: above it is room for the wings
local SPOT, SPOT_WIDE, SPOT_HIGH = 0.25, 1.6, 1.4

-- The hippogryph and the bat are not drawn yet. Until then the other creature of their faction stands in.
local SHEETS = { gryphon = "gryphon", windrider = "windrider", hippogryph = "gryphon", bat = "windrider" }
-- The points of the night elves, and of the Forsaken.
local OTHER = {
    Alliance = { [26] = 1, [27] = 1, [28] = 1, [31] = 1, [33] = 1, [41] = 1, [49] = 1, [62] = 1, [64] = 1, [65] = 1 },
    Horde = { [10] = 1, [11] = 1, [13] = 1 },
}

function Flyer.File(kind)
    return ns.Texture("flight/" .. (SHEETS[kind] or "gryphon"), "png")
end

function Flyer.StandsIn(kind)
    return SHEETS[kind] ~= kind
end

function Flyer.Guess(faction, node)
    if faction == "Horde" then
        return OTHER.Horde[node] and "bat" or "windrider"
    end
    return faction == "Alliance" and OTHER.Alliance[node] and "hippogryph" or "gryphon"
end

function Flyer.Cell(texture, number)
    local column, row = (number - 1) % COLUMNS, math.floor((number - 1) / COLUMNS)
    texture:SetTexCoord(column / COLUMNS, (column + 1) / COLUMNS, row / ROWS, (row + 1) / ROWS)
end

--- The cell at a moment of the flight in seconds, and how far the beat has lifted the body, 0 to 1.
function Flyer.Beat(seconds)
    local all = 0
    for _, glide in ipairs(GLIDES) do
        all = all + BEATS + glide
    end
    local t = seconds % all
    for _, glide in ipairs(GLIDES) do
        if t < BEATS then
            local part = t % 1
            return math.floor(part * BEAT) + 1, math.sin(math.pi * part) ^ 2
        elseif t < BEATS + glide then
            return GLIDE, 0
        end
        t = t - BEATS - glide
    end
    return GLIDE, 0
end

local function free(texture)
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
    return texture
end

function Flyer.New(parent)
    local flyer = {}
    local spot = free(parent:CreateTexture(nil, "ARTWORK", nil, 1))
    spot:SetTexture(ns.Texture("flight/spot", "png"))
    spot:SetAlpha(SPOT)
    local body = free(parent:CreateTexture(nil, "ARTWORK", nil, 2))
    flyer.body, flyer.spot = body, spot
    spot:SetPoint("CENTER", body, "TOPLEFT", 0, 0)

    local size, moves, cell, lift, time = 50, true, nil, 0, 0

    function flyer.Is(kind)
        body:SetTexture(Flyer.File(kind))
    end

    function flyer.Lay(side, moving)
        size, moves = side, moving
        body:SetSize(size, size)
        spot:SetSize(size * SPOT_WIDE, size * SPOT_HIGH)
        spot:ClearAllPoints()
        spot:SetPoint("CENTER", body, "TOPLEFT", Flyer.BODY.x * size, -(Flyer.BODY.y - 0.1) * size)
        cell = nil
        flyer.Step(0)
    end

    function flyer.At(x, y)
        body:SetPoint("TOPLEFT", parent, "TOPLEFT", x - Flyer.BODY.x * size, y + Flyer.BODY.y * size + lift * RISE)
    end

    function flyer.Step(dt)
        time = time + dt
        local now = GLIDE
        lift = 0
        if moves then
            now, lift = Flyer.Beat(time)
        end
        if now ~= cell then
            cell = now
            Flyer.Cell(body, now)
        end
    end

    return flyer
end
