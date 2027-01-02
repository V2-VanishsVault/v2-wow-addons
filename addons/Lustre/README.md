# Lustre

A free plugin for DaylightUI. It adds V2 gradients for your accent, borders and bars, pages for 3D looks on your bars, for border styles, for portrait rings, images and circles, and for arrows, and more looks to the menus DaylightUI already has: bar textures, fonts, animations, and the V2 Color Palette beside the color picker.

Status: early development (0.x).

## What it adds

| What | Where you find it in DaylightUI's options |
| --- | --- |
| 51 flat bar textures, drawn or realistic, named "Lustre Fire", "Lustre Walnut" and so on, each also with a 3D look: "Lustre Fire (Tube)" | Look, Appearance, Bar texture, and DaylightUI's other bar texture menus |
| 3D looks for your bars, with any bar texture: Tube, Glass, Bevel, Ingot, Satin and Velvet | Lustre's Textures page |
| 30 vivid V2 gradients | Lustre's own Color page |
| Border styles: Bezel, Neon tube, Double line, Jeweled, Glass and Brushed metal, for all borders or apart for windows, frames, nameplates, small icons, other addons, the minimap, action buttons and Day and Night, each with its own width | Lustre's Borders page. For all borders also Look, Appearance, Borders and shadows, Shell style |
| Portrait rings: Bevel, Twin, Rope, Gem, Studs and Brushed metal | Lustre's Portraits page |
| Images round portraits: Drake, Phoenix, Serpent, Thorned rose and Crystal crown, each drawn, realistic or in metal, for elites, rares and yourself; or DaylightUI's dragon in V2 colors | Lustre's Portraits page |
| Twelve animated circles behind portraits. Any class can use any of them. The optional AddOn Lustre Circles, not out yet, adds 17, so that each talent tree has one, and your portrait can follow your talents | Lustre's Portraits page |
| Your own arrow on the minimap and the world map, and the arrows that show the way, of DaylightUI, Polestar, RestedXP, Zygor Guides, Guidelime and Azeroth Pilot Reloaded: three sets of seven shapes, with a metal and a gem in the color you pick | Lustre's Arrows page |
| Up to four info bars with gold, bags, durability, the time, your spec with your character's stats and XP in its tooltip, your group's XP, what your guild and friends did, and more, each item where you drag it. Each bar is horizontal or vertical, at any edge or free, with a name of your own | Lustre's Info Bar page |
| The time of day as a small scene, with the border of your frames bent to its shape: the sun or moon on an arch, a low arc, a line, or a ring that can lie round the minimap | Lustre's Day and Night page |
| Your mouse pointer, easy to find: ten animations around it with no ring needed, eight trails from soft light to smoke, and a ring with your global cooldown and casts. You choose the color, the size and how bright it is | Lustre's Cursor page |
| Six looks for DaylightUI's banners of a new level, a new zone and reputation: Old scroll, Rune circle, Silk ribbon, War banner, Golden wings and Crystals. A banner for the challenges you complete, in the same six looks, off until you turn it on. Its fishing, crafting and campfire scenes become photoreal and move; you can also keep DaylightUI's own, lay them above your bars, and add mist, sparks and more | Lustre's Banners and Scenes page |
| More on your cast bar: spell rank, target, who interrupted you, latency in milliseconds, and the spell icon where DaylightUI leaves it out. Between your frame and the target's, the bar can line up at the top or the bottom | Lustre's Cast Bar page |
| Tooltips with a portrait, flat or in 3D, health and power bars like your Player and Target frames, round corners and your own colors for the words. Behind the text lies the class of a player, the portrait of an elite, rare or boss, or the icon of an item or spell, as strong as you like, and a dragon sits on the corner for elites, rares and bosses. Needs DaylightUI's tooltip style Rich | Lustre's Tooltips page |
| The weather on your frames, also on meters, your guide's window and other plugins in DaylightUI's style: snow settles and melts indoors, rain runs down, sand gathers | Lustre's Weather page |
| Decorations for eight holidays, from Winter Veil to Hallow's End, by themselves on the day or whenever you like | Lustre's Festive page |
| Gradient palettes for bars: V2 Colors, V2 Color Gradients, V2 Synthwave, V2 Pop and V2 Rare Earth | Lustre's Color page, and Look, Gradients, Gradient palette |
| 20 font families, most in regular and bold, named "Lustre Outfit", "Lustre Outfit Bold" and so on: clean, condensed, for code, futuristic and fantasy | DaylightUI's font menus |
| Window animations | Look, Appearance, in the Motion section |
| Ten glows: Orbit, Neon trace, Heartbeat, Aurora, Marching ants, Corner lock, Satellites, Cinders, Firefly and Border glow | Main window buttons: Look, Appearance, in the Motion section. The outline of your target's nameplate: Nameplates, Target, Outline light (set Target highlight to the outline first). A Cooldown Manager spell: the Look tab of its card |
| Bar animations | Bar animation, on the page of the bars you want to change |
| V2 swatches beside the color picker: 30 colors in five shades each, white, black and your recent picks | The switch at the top of Lustre's Color page turns them on and off |

## The Color page

**Overview** comes first: it says what Lustre does. `/dui lustre` opens it. **Color** is the first of the pages with settings. On each of them the live example stays at the top while you scroll. On this one, below it, are the switch for the V2 swatches and a few lines that say where our other looks are. Below that are the gradients:

1. **Settings for**: pick what you want to color. The list has the accent color, the window borders (they take the accent's colors, so this changes the accent too), the border glow (it takes the gradient's first and last color), all bars at once, and each kind of bar and single frame. It leaves out what is switched off in DaylightUI's modules. Lustre remembers your last choice.
2. **The live example** shows that place as it looks now, also after you change it in DaylightUI's own options. When you may not see the gradient in game, a line under it says why, for example "These frames keep their own color: Target." Where a setting can solve that, there is a button, such as "Use it on these frames too". Some colors DaylightUI does not tell a plugin, such as "By power type": then you see only an outline, and the words say so.
3. **Invert gradient** runs the colors the other way round, for this place only.
4. **Undo** takes back your last click, until you reload or change one of those settings yourself. If the part it belongs to is switched off, such as the border glow, turn that on first.
5. **The gradients**, by pack. Click one to use it. The checkmark is on the one this place has now.

**None (as it was before)** gives a place back the color it had before its first gradient from Lustre, also after a `/reload`. If Lustre does not know that color, it uses DaylightUI's default. It never replaces a color you picked in DaylightUI since.

Good to know:

- "All bars" leaves a bar alone that follows another one, such as a unit frame on "Same as Shared look". It can take a moment.
- Raid frames are not in the list, because DaylightUI does not let a plugin set the colors of their custom gradient. They show the gradient of the shared health and power bars while their colors are set to "Same as Shared look".
- In a fight, a change is saved at once and shows when the fight ends.
- A gradient you picked is an ordinary DaylightUI setting, so it stays if you remove Lustre. Click None first if you do not want that.
- The bar palettes at the bottom of the page are different: they only work while Lustre is on.
- Cooldown Manager gradients cannot be set from this page.

## The Textures page

Here you give your bars a 3D look. It is light laid over them, so it works with every bar texture: Lustre's, DaylightUI's and those of other AddOns. To change the texture itself, pick it by its name in Look, Appearance, Bar texture.

There are two ways to a 3D look. Pick one on this page, for all bars or for one kind. Or pick a texture with the look in its name, such as Lustre Fire (Tube), in one of DaylightUI's bar texture menus. The name goes first.

1. **Settings for** picks which bars you change: all of them, or one kind, such as cast bars or nameplates.
2. **Texture of the example** and **Color of the example** change only the pictures on this page, never your bars.
3. **The live example** shows the 3D look these bars have now, large and small, on the texture and in the color you picked above. The colors are listed below.
4. **Undo** takes back your last click, until you reload.
5. **3D look** is None until you pick one. A kind of bar can have its own look, None, or the same as all bars.
6. **Strength** makes the light weaker on all bars. A 3D look makes a bar a little darker; a lower strength makes it lighter again.
7. **3D versions in the texture menus**: All, or Only the flat ones for short menus. A version you picked keeps working while it is hidden.

The colors of the example are the ones DaylightUI can give your bars, so you can see a texture in each of them:

| Color of the example | What you see |
| --- | --- |
| Accent color | Your accent. This is the start |
| Daylight gradient | The gradient of DaylightUI's logo |
| Class color, Class gradient | One class. A second menu picks it, yours first |
| Reaction | Friendly, neutral and hostile beside each other |
| By health (green to red) | A full, a half and a low bar |
| By power type | Mana, rage, energy, and the focus of a hunter's pet |
| One color | A V2 color. Two more menus pick the color and its shade |
| V2 gradient | One of the 30. A second menu picks it |
| Dark (missing health colored) | A nearly black bar with the missing part in your class color |

The six 3D looks:

| 3D look | The light |
| --- | --- |
| Tube | A round rod with a bright line high up |
| Glass | A pane with a lit top half |
| Bevel | A raised plate with a bright top edge |
| Ingot | A bright rim, a flat face, a dark foot |
| Satin | A soft sheen high up |
| Velvet | Deep edges, a soft glow in the middle |

- Your bars change at once, without a reload.
- Satin, Ingot, Velvet, Gloss, Matte and Soft are light and shade already. A 3D look on top gives them two lights. DaylightUI's own Glass and Tube are the same.
- Everything on a nameplate follows Nameplates, also its cast bar and combo points. Health and power of party and raid frames follow Party and raid.
- Three places take a 3D look only from the name of their texture, not from this page: bars inside DaylightUI's windows (Window bar texture), shields (Shield texture and Overshield texture), and the execute range on nameplates (Execute range bar texture, with Execute range texture on Bar texture).
- These stay flat: incoming heals, the cost of a spell, DaylightUI's own bars on Rich tooltip cards, and the shield and aura bars of the Cooldown Manager. So do the game's own bars and those of other AddOns, unless DaylightUI gives them its bar texture. The health bar of a plain tooltip does get a look, and so do health and power on a Rich card while Lustre's tooltips make them like your unit frames. Bars DaylightUI makes itself on your screen, such as its breath bar, follow All bars.
- The menus for the empty part of a bar have only the flat textures, because the light is on the filled part.
- If you picked a name such as Lustre Fire (Tube) in an earlier test version, it has its look again.

The textures:

- **Plain:** Flat, Soft, Gloss, Matte, Satin, Ingot, Velvet.
- **Metal and cloth:** Brushed Steel, Hammered, Beaten Metal, Plate, Facet, Pinstripe, Carbon.
- **Patterns and signs:** Honeycomb, Stripes, Sunburst, Parchment, Torn Parchment, Futhark Runes, Elven Script.
- **Nature:** Wood, Marble, Liquid, Tide, Hoarfrost.
- **Magic and weather:** Arcane, Arcane Circle, Moonscript, Holy, Holy Beams, Shadow, Smoke, Fire, Ember, Storm, Wisps.

Five ideas come soft and crisp: Arcane and Arcane Circle, Shadow and Smoke, Holy and Holy Beams, Parchment and Torn Parchment, Hammered and Beaten Metal.

## The Borders and Portraits pages

Both work like the Color page. Everything on them is off until you pick it.

1. **Settings for**: what you are changing. Borders has ten: all borders, windows, frames, nameplates, small icons, buffs and debuffs, other addons, the minimap, action buttons, and Day and Night. Portraits has five: the ring, elites and bosses, rares, your own portrait, and the animated circle.
2. **The live example** shows your choice at once. If it will not show in game, a line says why, with a button where a setting can fix it.
3. **Undo** takes back your last click on that page. DaylightUI's **Reset page** button puts everything on the page back as it was at the start, for all your classes.
4. **The tiles**: click one to use it. **None** gives you DaylightUI's own look back; on Borders that tile is called **Daylight Default**. For an image that includes the color of the dragon. You can still give DaylightUI's dragon a color: click one after None.
5. **Color**: your accent, a V2 color in five shades, or a V2 gradient, which you can invert. You only see what your pick can use.

### Borders

- **All borders** is the one that windows, frames and nameplates follow. Give one of them a style and it has a border of its own, with its own color, finish and glow. **Same as all borders** takes it back. **Daylight Default** works for one of them too.
- Windows are bags, the character window, DaylightUI's other windows and boxes, what is in them, and its options. Nameplates are nameplates. Frames are all the rest: unit frames, bars, chat, meters, the quest tracker, the minimap, tooltips and menus.
- Small icons are square icons and buttons up to 56 wide, wherever they are. Other addons is what other AddOns draw in DaylightUI's look, such as RestedXP and Mage's Table. Minimap is the box around the map. Until you pick a style for one, it looks like the window or frame it belongs to. If one box is several of these, small icons go first, then other addons, then the minimap.
- **Border width** makes the borders of a place thinner or thicker. 100% goes by size: a tiny icon gets a thin border, a window keeps DaylightUI's. Nameplates start from DaylightUI's own width. Cast bars and buffs keep DaylightUI's width.
- The thickness is DaylightUI's and the same for all of them, except where DaylightUI has its own setting, as for action buttons.
- **Finish** gives Bezel, Neon tube, Double line and Jeweled the surface of a metal, in the color you picked: Brushed, Polished or High Polish. None leaves them plain.
- **Shine** lets a light run over the border from the top left to the bottom right, never over what is inside: once when a window or frame opens, every 20 seconds, or every 8. It is off at the start. Nameplates, small icons, tooltips and portrait rings have none, and it rests while Motion effects is off in DaylightUI.
- The gems of Jeweled follow the border, or have a color or gradient of their own. They turn red with the border when you have aggro.
- They need DaylightUI's Heavy border, and a Border thickness of 3 or more. From 6 on you see every detail.
- A Border color you set in DaylightUI goes first, except on Glass.
- Glass can glow, softly or like neon. Brushed metal comes in metals and gemstones with three finishes, and has its own colors.
- Neon tube turns DaylightUI's border glow on while you use it, and so does Glass with a glow. The Color page does not offer Border glow then. When only some of windows, frames and nameplates have such a border, the others keep your own glow. If you change a glow setting in DaylightUI yourself, yours stays, also after a `/reload`, until you pick the border or its glow again.

### Portraits

- **One look at a time:** the ring, your own image and the animated circle take turns. The one you picked last shows, and the others rest. Their picks stay saved. **Stack looks** shows all of them together.
- If you had more than one of them before this version, you see only one now: the circle first, then the image, then the ring. Turn on Stack looks and all are back.
- When your ring rests, it also leaves your target, your focus and the party frames. While your ring shows, the circles of other players rest.
- **None** in a look that rests only clears that look. The one that shows stays.
- Rings are for unit frames and party frames. Their thickness and shape stay DaylightUI's settings. Studs can be steel, gold, iron or a color you pick. Brushed metal has the metals, gemstones and finishes of the border with that name, with a pick of its own.
- Elites, rares and your own portrait each have their own image, so you can still tell them apart. On nameplates, DaylightUI's dragon takes the color but not the image.
- A drawn image takes a color. A realistic one keeps its own colors. The third way is a metal or a gemstone. Images for elites, bosses and rares never rest.
- Any class can use any of the twelve animated circles. Those of your own class come first, and your pick is saved for each class. A circle can also show round your target, your focus, and party and raid frames. Other players get a circle of their own class: the one you picked on a character of that class if it is one of theirs, else the first. "Two colors only" is a simpler circle that is lighter to draw.
- **Width** makes a circle narrower round the same portrait. **Reverse direction** turns everything the other way. **Sparks** sets how many lights flash on the lines.

Borders, rings and circles show all colors of a gradient, images the first and last. Red, orange and pink are easy to confuse with the threat warning. The page says so under your accent, a V2 color or a V2 gradient that has one of them. It says nothing under a circle's own colors or the gradients made for the circles, though some of them have red, orange or pink too.

## The Arrows page

Lustre can draw the arrows for you. Every arrow is off until you turn it on.

1. **Settings for**: All arrows, or one of them. The arrow of a guide addon is listed only while that addon is loaded. What you picked for it stays saved. What you pick under All arrows is the look they share.
2. **The live example** turns slowly while the page is open. Beside it is the arrow as large as in game. It stands still when Motion effects is off in DaylightUI.
3. **The switches** turn each arrow on and off.
4. **Its own look** gives one arrow a look of its own. It starts as what that arrow looks like now. If you change it, it is still there when you turn this off and on again.
5. **Set** (Modern, Gilded, Flat) and **Shape** (Plain, Round, Teardrop, Diamond, Trillion, Star, Heart). Plain has no gem.
6. **View**: Tilted or From above, for the arrows that show the way. Tilted, the arrow lies in front of you with a domed body, and its gem sits in a metal setting. Your own arrow on the maps is always seen from above.
7. **Body color** and **Inset color**: one color for the arrow and one for the shape set into it. For the body there are 8 metals, for the inset 14 gems; both also take your accent color, or a V2 color in five shades. If your accent is a gradient, the arrow takes the color in its middle.
8. **Size**: 1 is the usual size.

- **Minimap:** the game's own arrow stays under yours, because it cannot be hidden. If you still see it, make yours larger.
- **World map:** in places where the game does not tell addons where you are, such as dungeons, you see the game's own arrow.
- When you turn the world map arrow off, the game's own should be back at once. If it is not, type `/reload`.
- **DaylightUI arrow:** the arrow to your nearest quest objective. It is off in DaylightUI at first. Turn it on there under Quest Tracker, Navigation; it needs the QuestieDB addon.
- **Polestar arrow:** yours shows on the way. Polestar's own signs stay, such as the ring when you arrive, flights and boats. Yours keeps its colors: it does not change color as you get close, as Polestar's does.
- **RestedXP arrow:** not tested in the game yet. If EUI-RestedXP or FUI-RestedXP is on, they keep the arrow. If another addon hides RestedXP's arrow, yours is hidden too.
- **Zygor arrow, Guidelime arrow and Azeroth Pilot arrow:** not tested in the game yet. Zygor's own signs stay, such as the ones for waiting, stairs and flights. Yours keeps its colors, while theirs may change with direction and distance.
- If an update changed the arrow of an addon, the page says so beside the switch, and that addon's own arrow stays.

## More about the looks

The glows use your accent's first and last colors, so a colorful accent makes a colorful glow.

The gradients come from the Synthwave, Pop, Cyberpunk and Rare Earth packs. The Pastel pack gives none, because its colors are pale by design.

A gradient palette sets the two colors of every bar. Colors you changed yourself on DaylightUI's Gradients page stay on top of it. A key a gradient pack has no fitting color for keeps its V2 Colors pair, so a hostile bar is red in every palette.

## What you need

- A DaylightUI with plugin API 1.32 or later; DaylightUI 3.4 has 1.33. With an older one, Lustre does nothing.

## Good to know

- New textures are only seen after you restart the game, not after `/reload`.
- A bar in three or more colors follows a new bar texture through a part of DaylightUI that it does not promise to keep. If an update changes it, such a bar can show the old texture until its colors change.
- The gradient palettes use a part of DaylightUI that it does not promise to keep. If an update changes it, the palettes are missing and everything else keeps working.
- **What Lustre sends to other players:** with Party XP on a bar, your level and XP go to your group; "Share your XP with your group" turns that off. Activity sends nothing until you turn on sharing. Then your guild gets your rare loot and crafts, bosses, cleared dungeons and how many quests you finished that day, each with a switch of its own. Your "Say grats" goes out only when you click it.
- The banners use parts of DaylightUI that it does not promise to keep. If an update changes them, you see DaylightUI's own banner, and the page says so.
- The photoreal scenes and the example on the Cast Bar page use such parts too. If an update changes them, you see DaylightUI's own scene and a plainer example.
- Border styles, portrait rings, images and circles use such parts too. If an update changes one, you see DaylightUI's own look there, and the page says so.

## Licenses

Lustre is © 2026 DreamScape Visionery, LLC, **All Rights Reserved**. It is free to use in the game. You may not share it or parts of it, or use its code or pictures elsewhere, without permission. The [LICENSE](LICENSE) file has the exact words. The code and the textures are our own work, with five notes:

- **The photoreal scenes, the scenes of Day and Night and the realistic looks of the Info Bar are AI-made,** from texts of our own, then cut and moved by our code. The realistic bar textures are cut from those looks.
- **The gryphon and the wind rider of the flight window are AI-made** from texts of our own, and so are the painted places in the optional AddOn Lustre Postcards, which is not out yet. The places are painted from our own descriptions. They are not pictures from the game, and details can differ from it.
- **The realistic portrait images are AI-made.** They were made with an AI image tool from our own drawings of the same five creatures, then fitted to those drawings. The other textures are drawn by our own code.
- **The arrows** are the owner's own art from Dream Arrows Classic.
- **The metal faces** in `Textures/metal/` hold colors of the V2 Rare Earth Gradients, and keep that pack's license. See `Textures/metal/NOTICE.md`.
- **The list of spell schools** in `CastBar/Schools.lua` was checked against data of [Talents Forever](https://talentsforever.com) ([CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)) and of DaylightAurora (MIT, © 2026 Crystilac). We chose the spells and the looks.

The colors and gradients in `Data/` are by Vanish's Vault and keep their own licenses, listed in `Data/NOTICE.md`. Lustre contains no code, art or text from DaylightUI and is not made by its author.
