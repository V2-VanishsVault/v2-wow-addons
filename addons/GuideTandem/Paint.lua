-- DaylightUI's colors, font and window shell, in the forms a guide's look needs. For the files in Guides/.
local _, ns = ...

if not ns.me then
    return
end

local Paint = {}
ns.Paint = Paint

local API = ns.API

-- Clients whose letters need the guide AddOn's own fonts.
local OWN_FONTS = { koKR = true, zhCN = true, zhTW = true, jaJP = true }

--- A color as four plain numbers from 0 to 1, or nil.
function Paint.Plain(color)
    if type(color) ~= "table" then
        return nil
    end
    local out = {}
    for i = 1, 4 do
        local value = color[i]
        if value == nil and i == 4 then
            value = 1
        end
        if not ns.IsNumber(value) then
            return nil
        end
        out[i] = math.min(1, math.max(0, value))
    end
    return out
end

--- A see-through color as it looks on ground, without the holes.
function Paint.Over(ground, color)
    local c = Paint.Plain(color)
    if not c then
        return nil
    end
    local a = c[4]
    return {
        c[1] * a + ground[1] * (1 - a),
        c[2] * a + ground[2] * (1 - a),
        c[3] * a + ground[3] * (1 - a),
        1,
    }
end

--- The path of DaylightUI's font, or nil where the letters need the guide AddOn's own.
function Paint.Font()
    if OWN_FONTS[GetLocale()] then
        return nil
    end
    local path = API.Font()
    return type(path) == "string" and path ~= "" and path or nil
end

local shells = {} -- a guide's frame -> our frame on it

--- DaylightUI's window shell (border, background, shadow) on a frame of ours that covers this one, made at the first
--- call. To take it away, hide it: DaylightUI has no public call for that.
function Paint.Shell(frame)
    local shell = shells[frame]
    if not shell then
        shell = CreateFrame("Frame", nil, frame)
        shell:SetAllPoints(frame)
        shell:SetFrameLevel(frame:GetFrameLevel())
        shell:EnableMouse(false)
        API.Skin(shell, { window = true })
        shells[frame] = shell
    end
    return shell
end

--- The shell on this frame if there is one, else nil.
function Paint.ShellOf(frame)
    return shells[frame]
end
