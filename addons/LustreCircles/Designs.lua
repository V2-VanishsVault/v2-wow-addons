-- More circles for Lustre (docs/plan/lustre-packs.md): a list and its pictures, and nothing that runs. Lustre's
-- Packs.lua loads this AddOn when a circle of it is used, checks every entry and draws it with its own Circles.lua.
--
-- The files in Designs\ add the entries. An entry has the fields of Lustre's CircleDesigns.lua, and tree: the talent
-- tree it stands for, 1 to 3. Its pictures are Textures\<id>-<art>.png. Ids are saved in the player's settings, and
-- the folder is in every path: neither changes once shipped. Lustre's Packs.lua names each id and label too.
local _, ns = ...

ns.api = 1 -- the version of this form; also in the .toc, as X-Lustre-Pack-Api
ns.kind = "circles"
ns.folder = "Interface\\AddOns\\LustreCircles\\Textures\\"
ns.designs = {}

-- Lustre asks the game for this table. Whether the game hands it out has not been seen yet, so Lustre can also find it
-- here. This is the AddOn's one global (ADR-0152); it can go once the game has given the table.
LustreCirclesPack = ns
