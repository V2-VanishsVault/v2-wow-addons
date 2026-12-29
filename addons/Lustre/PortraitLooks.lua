-- Which look a portrait shows (ADR-0119): the ring, the image on your own portrait, or the animated circle. One at a
-- time, the one picked last, unless the player turns "Stack looks" on. The others rest: their picks stay saved, and
-- nothing of theirs is hooked, claimed or drawn. PortraitRings.lua, Ornaments.lua and Circles.lua ask here before they
-- draw. The images for elites and rares are marks of rank, so they never rest.
local _, ns = ...
if not ns.me then
    return
end

local Looks = {}
ns.PortraitLooks = Looks

-- Which goes first when we do not know what was picked last: the picks of an older version of Lustre.
local FIRST = { "circle", "own", "ring" }
-- The names Circles.lua saves a design under. It loads later, so they are here too (the spec compares them).
local CLASSES = { "Warrior", "Paladin", "Hunter", "Rogue", "Priest", "Shaman", "Mage", "Warlock", "Druid" }
Looks.CLASSES = CLASSES
-- look -> whether something is picked for it. Each part puts its own in.
local picked = {}

--- For a part's file: picks() = true while the player has something picked for this look.
function Looks.Add(id, picks)
    picked[id] = picks
end

--- Whether something is picked for a look, resting or not.
function Looks.Picked(id)
    return picked[id] ~= nil and picked[id]() == true
end

--- True while the player wants all looks together.
function Looks.Stacked()
    return ns.Get("stackLooks") == true
end

--- The look picked last, also when its pick turned to None since. nil when it is not known.
function Looks.Last()
    local last = ns.Get("portraitLast")
    return picked[last] and last or nil
end

--- The look whose turn it is: "ring", "own" or "circle". nil when nothing is picked.
function Looks.Turn()
    if Looks.Last() then
        return Looks.Last()
    end
    for _, id in ipairs(FIRST) do
        if Looks.Picked(id) then
            return id
        end
    end
end

--- Whether a look may show on the player's own portrait. A ring is on every portrait or on none, because
--- DaylightUI hands over the rings of all frames of a kind together.
function Looks.Shows(id)
    local turn = Looks.Turn()
    return Looks.Stacked() or turn == nil or turn == id
end

--- Whether the circles of other players may show. Each place has its own switch, so only our ring, which would lie
--- on the same portraits, makes them rest.
function Looks.OthersShow()
    return Looks.Stacked() or not (Looks.Turn() == "ring" and Looks.Picked("ring"))
end

--- Calls fn whenever the answers here may be others.
function Looks.OnChange(fn)
    for _, key in ipairs({ "stackLooks", "portraitLast", "ring", "ownArt" }) do
        ns.OnSetting(key, fn)
    end
    for _, class in ipairs(CLASSES) do
        ns.OnSetting("circles." .. class .. ".design", fn)
    end
end
