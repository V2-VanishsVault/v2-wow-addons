-- The looks that come with Lustre (docs/plan/presets.md). A look names only what is not the default: everything else of
-- the parts that are switched on goes to its default, so a look is the same whatever was there before. The keys are
-- those of Rules.lua. To change a look, change its line here; its id is saved, so that stays.
--
-- All colors of borders, rings, cursor and banners are the accent, which is their default: they follow the gradient.
local _, ns = ...
if not ns.me then
    return
end

-- o: gradient, texture, finish; cursor and arrows = { around, trail } and { set, metal, gem }, false = off;
-- bar = the Info Bar's look, banner, motion, glow; set = all that is the look's alone.
local function look(id, name, line, o)
    local set = o.set
    if o.gradient then
        for _, place in ipairs({
            "accent",
            "UnitFrames:casts.fill",
            "InfoPanel:xp.color",
            "UnitFrames:colors.health", -- this and power only with the switch for it (Rules.Leaves)
            "UnitFrames:colors.power",
        }) do
            set["place:" .. place] = { gradient = o.gradient }
        end
    end
    set["general:barTexture"] = o.texture and "lsm:Lustre " .. o.texture or nil
    set.finish = o.finish
    for i, part in ipairs({ "around", "trail" }) do
        if o.cursor and o.cursor[i] then
            set["cursor." .. part .. ".on"] = true
            set["cursor." .. part .. ".look"] = o.cursor[i]
        end
    end
    if o.arrows then
        set["arrows.all.set"] = o.arrows[1]
        set["arrows.all.metal"] = "metal:" .. o.arrows[2]
        set["arrows.all.gem"] = "gem:" .. o.arrows[3]
    end
    for i = 1, 4 do
        set["infoBar.bars.b" .. i .. ".look"] = o.bar
    end
    for _, kind in ipairs({ "level", "zone", "rep", "achievement" }) do
        set["banners." .. kind .. ".style"] = o.banner
    end
    set["general:windowMotion"] = o.motion and "Lustre:" .. o.motion or nil
    set["general:buttonGlow"] = o.glow and "Lustre:" .. o.glow or nil
    return { id = id, name = name, line = line, set = set }
end

ns.PresetLooks = {
    look("forge", "Molten Forge", "Copper, embers and a slow shine.", {
        gradient = "pop-molten-core",
        texture = "Ember",
        finish = "ingot",
        cursor = { "embers", "sparks" },
        arrows = { "modern", "copper", "ruby" },
        bar = "metal",
        banner = "wings",
        motion = "settle",
        glow = "cinders",
        set = {
            ["general:shellStyle"] = "Lustre:metal",
            borderMetal = "radial-polished-copper",
            borderShine = "calm",
            ring = "metal",
            ringMetal = "radial-polished-copper",
            portraitLast = "ring",
            eliteArt = "drake",
            rareArt = "drake",
        },
    }),
    look("frost", "Frozen Crown", "Clear glass, cut stones and northern light.", {
        gradient = "synthwave-aqua-prism-cascade",
        texture = "Hoarfrost",
        finish = "glass",
        cursor = { "stars", "light" },
        arrows = { "gilded", "silver", "aquamarine" },
        bar = "glass",
        banner = "crystals",
        motion = "drift",
        glow = "aurora",
        set = { ["general:shellStyle"] = "Lustre:glass", borderGlow = "soft", ring = "gem", portraitLast = "ring" },
    }),
    look("neon", "Neon Nights", "Bright tubes on a dark street.", {
        gradient = "pop-neon-nights",
        texture = "Flat",
        finish = "tube",
        cursor = { "pulse", "ribbon" },
        arrows = { "flat", "titanium", "turquoise" },
        bar = "daylight",
        banner = "ribbon",
        motion = "slide",
        glow = "neon",
        set = { ["general:shellStyle"] = "Lustre:neon", ring = "twin", portraitLast = "ring" },
    }),
    look("arcana", "Moonlit Arcana", "Runes, star dust and the circle of your class.", {
        gradient = "rare-earth-celestial-amethyst",
        texture = "Moonscript",
        finish = "velvet",
        cursor = { "runes", "dust" },
        arrows = { "gilded", "silver", "amethyst" },
        bar = "mage",
        banner = "runes",
        motion = "rise",
        glow = "orbit",
        set = { ["general:shellStyle"] = "Lustre:double", circle = "class", portraitLast = "circle" },
    }),
    look("oath", "Golden Oath", "Polished gold in holy light.", {
        gradient = "rare-earth-crown-citrine",
        texture = "Holy Beams",
        finish = "bevel",
        cursor = { "swirl", "light" },
        arrows = { "gilded", "gold", "topaz" },
        bar = "paladin",
        banner = "scroll",
        motion = "rise",
        glow = "border",
        set = {
            ["general:shellStyle"] = "Lustre:metal",
            borderMetal = "radial-polished-gold",
            ring = "studs",
            studs = "gold",
            portraitLast = "ring",
        },
    }),
    look("grove", "Wild Grove", "Walnut, rope and fireflies.", {
        gradient = "pop-misty-grove",
        texture = "Walnut",
        finish = "satin",
        cursor = { "orbs", "dust" },
        arrows = { "modern", "brass", "emerald" },
        bar = "druid",
        banner = "standard",
        motion = "drift",
        glow = "firefly",
        set = {
            ["general:shellStyle"] = "Lustre:bezel",
            ring = "rope",
            portraitLast = "ring",
            eliteArt = "briar",
            rareArt = "briar",
        },
    }),
    look("tide", "Deep Tide", "Glass over water, and the circle of your class.", {
        gradient = "pop-ocean-horizon",
        texture = "Tide",
        finish = "glass",
        cursor = { "sonar", "ripples" },
        arrows = { "modern", "silver", "sapphire" },
        bar = "shaman",
        banner = "ribbon",
        motion = "slide",
        glow = "satellites",
        set = { ["general:shellStyle"] = "Lustre:double", circle = "class", portraitLast = "circle" },
    }),
    look("shadow", "Shadow Court", "Velvet, garnets and smoke.", {
        gradient = "pop-twilight-dreams",
        texture = "Shadow",
        finish = "velvet",
        cursor = { "swirl", "smoke" },
        arrows = { "gilded", "iron", "garnet" },
        bar = "warlock",
        banner = "crystals",
        motion = "drift",
        glow = "heartbeat",
        set = {
            ["general:shellStyle"] = "Lustre:jewel",
            borderGems = "color:crimson:50",
            ring = "gem",
            portraitLast = "ring",
            eliteArt = "serpent",
            rareArt = "serpent",
        },
    }),
    look("library", "Old Library", "Parchment, brass and dust in the lamplight.", {
        gradient = "pop-desert-dusk",
        texture = "Parchment",
        cursor = { false, "dust" },
        arrows = { "gilded", "gold", "amber" },
        bar = "wood",
        banner = "scroll",
        motion = "settle",
        glow = "border",
        set = {
            ["general:shellStyle"] = "Lustre:metal",
            borderMetal = "radial-polished-brass",
            ring = "rope",
            portraitLast = "ring",
        },
    }),
    look("steel", "Quiet Steel", "Brushed steel, and nothing that moves.", {
        texture = "Brushed Steel",
        finish = "bevel",
        arrows = { "flat", "steel", "sapphire" },
        bar = "metal",
        banner = "wings",
        set = { ["general:shellStyle"] = "Lustre:metal", ring = "metal", portraitLast = "ring" },
    }),
    look("plain", "Plain DaylightUI", "DaylightUI as it comes. The way back from every look.", {
        set = { ["scenes.look"] = "daylight", ["tooltips.on"] = false },
    }),
}
