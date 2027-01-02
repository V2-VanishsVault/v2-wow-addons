-- Painted pictures of the game's flight points for Lustre (docs/plan/flights.md): a list and its pictures, and nothing
-- that runs. Lustre's Packs.lua loads this AddOn when a flight, a landing or the page Flights needs it, and checks
-- every entry.
--
-- An entry names a place of Lustre's Flights\Places.lua by its id, and its picture is Textures\<id>.blp, 1024 x 512,
-- made by tools/flight-art/build.ts. Which rows show in the window, and the color of the shades on it, are in
-- Places.lua. A place without an entry shows a landscape of Lustre, so the list can grow.
local _, ns = ...

ns.api = 1 -- the version of this form; also in the .toc, as X-Lustre-Pack-Api
ns.kind = "postcards"
ns.folder = "Interface\\AddOns\\LustrePostcards\\Textures\\"
ns.designs = {
    { id = "aerie-peak" },
    { id = "astranaar" },
    { id = "auberdine" },
    { id = "bloodvenom" },
    { id = "booty-bay" },
    { id = "brackenwall" },
    { id = "cenarion-hold" },
    { id = "chillwind" },
    { id = "crossroads" },
    { id = "darkshire" },
    { id = "everlook" },
    { id = "farholde" },
    { id = "feathermoon" },
    { id = "flame-crest" },
    { id = "foothills" },
    { id = "freewind" },
    { id = "gadgetzan" },
    { id = "gromgol" },
    { id = "hammerfall" },
    { id = "ironforge" },
    { id = "kargath" },
    { id = "lakeshire" },
    { id = "lights-hope" },
    { id = "marshals-refuge" },
    { id = "menethil" },
    { id = "mojache" },
    { id = "moonglade" },
    { id = "morgans-vigil" },
    { id = "nethergarde" },
    { id = "nijels-point" },
    { id = "orgrimmar" },
    { id = "ratchet" },
    { id = "refuge-pointe" },
    { id = "revantusk" },
    { id = "rogmar" },
    { id = "rutheran" },
    { id = "sentinel-hill" },
    { id = "sepulcher" },
    { id = "shadowprey" },
    { id = "southshore" },
    { id = "splintertree" },
    { id = "stonard" },
    { id = "stonetalon-peak" },
    { id = "stormwind" },
    { id = "summit" },
    { id = "sun-rock" },
    { id = "talonbranch" },
    { id = "talrendis" },
    { id = "tarren-mill" },
    { id = "taurajo" },
    { id = "thalanaar" },
    { id = "thelsamar" },
    { id = "theramore" },
    { id = "thorium-point" },
    { id = "thunder-bluff" },
    { id = "undercity" },
    { id = "valormok" },
    { id = "zoramgar" },
}

-- Lustre asks the game for this table. Whether the game hands it out has not been seen yet, so Lustre can also find it
-- here. This is the AddOn's one global (ADR-0152); it can go once the game has given the table.
LustrePostcardsPack = ns
