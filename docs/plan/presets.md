# Lustre: Presets

Whole looks with one click. Owner's wish, in the first release ([ADR-0181](../decisions/ADR-0181-what-the-first-release-holds.md)). **Steps 1 to 5 are built with specs; nothing was seen in the game yet**, and the three probes are open. Bar colors in own looks, and Reset page: [ADR-0208](../decisions/ADR-0208-own-looks-keep-the-bar-colors.md). Read from source on 2026-12-31: client build 1.60.1.71427, DaylightUI 3.5.3 (plugin API 1.33), Lustre in this tree. Line numbers are from those.

A preset only picks settings that exist already. It draws nothing of its own in the game.

## Where the build differs from the first plan

| What | How it is built, and why |
| --- | --- |
| Colors | The place `accent`, not `borders`. `gradientBorder` belongs to the part Borders and a look turns it off: it runs over our border styles |
| Borders | Also sets `general.borderColor` to its default. `heavyBorder` and `borderPx` are only set when a border needs them, and are no part of a look |
| Portraits | Also the player's own dragon image, or a look would not be whole. The elite image is used for rares too |
| `presets.left` | A new setting: what the look did not set, so the page does not call that a change of the player's |
| Default gradients | A place that goes to its default only gets its color mode back. Its old colors stay saved, unseen |
| Undo | What cannot go back now (a part of DaylightUI is off, a row is gray) stays in `presets.before` for another try. A choice that is gone goes to DaylightUI's default |
| Textures with a 3D look in their name | Saved and given back as the two settings they are |
| The way back | Saved at the end. A `/reload` in the second while a look is written loses it |
| Fight | Use and Undo do nothing in a fight. One that starts in the middle lets the writes finish |
| Undo button | Says only "Undo"; the line under the example says what happened |
| Save over | Asks for a second click, as Delete does |
| Text | 5 levels of tables, not 4. A text with no setting we know counts as a bad text |
| Renamed ids | No table old to new yet: it comes with the first renamed id |
| Name cleaning | `IB.CleanText` of `InfoBar/Settings.lua`; nothing moved |

## Full presets

Built with specs on 2027-01-01; nothing was seen in the game yet. An own preset is one of two kinds: **Look only**, or **Full preset (includes layout)**. Ours are all Look only. Where this part and the rest of the file differ, this part counts.

| What | How it is built, and why |
| --- | --- |
| What a layout holds | `LayoutRules.lua` lists it: the Info Bar's bars, places and items, Day and Night, sizes of arrows, banners and flights, DaylightUI's sizes and the switches that decide where a piece stands, and the spot, size and corner of each frame of its unlock mode. Frames of other plugins are left out |
| What it cannot hold | The direction in which party and raid frames grow: DaylightUI has no row for it in its plugin API. The page says so |
| Spots | No promised call exists. `Layout.lua` writes DaylightUI's own record with `DUI.DB` and `DUI.Movers.Apply`, behind `Layout.CanMove`. When that is gone or fails, only the spots are off |
| Order | The look first, then the layout. The way back is saved before the first write, marked `pending`. An error puts all back, the look too |
| Info Bar | `IB.Hold` keeps the bars still while their settings and spots are written. Else a bar would forget its spot |
| Gray rows | Sizes first, switches after them. Then all are looked at again as long as something changed, up to 4 rounds |
| Fight, unlock mode | Neither is a start. When one begins in the middle, the rest waits for its end |
| Undo | One step for both. What the player changed since stays and is named. The items of the Info Bar are one thing. After a stop in the middle, Undo puts back all that differs, and the page says so. An Undo that was stopped goes on the same way. When another Full preset is used after a stop, what the player arranged in between is what its Undo brings back |
| Another profile in the middle | Nothing is written into the new one. The way back stays in the old one |
| Another screen | More than 1% other in width or height: only the look is offered. The layout keeps its screen and the numbers of default spots, so that fitting can come later |
| Locked frames | They stay, and the page names them. A locked Info Bar keeps its place too, and a locked Day and Night does not go to or from the minimap |
| Text | `full = true` keeps the kind. The layout is only in it with the switch "With the layout", off every time. 24,000 letters, 96,000 bytes, 2,400 entries |
| From somebody else | `from = "text"`: "Use look and layout" asks for a second click. Saving over it makes it the player's own |
| Saving | Asks for name and kind, which starts on Look only. A taken name asks with a button, never with Enter |
| Delete | At the top, with a second click. Undo brings it back, the last 10, also after a `/reload` |

## What the player sees

A page "Presets" right after the Overview.

1. **Example**, pinned at the top: the player's own unit frame in the look clicked last, with the cast bar under it and an arrow at the right. See [The example](#the-example). Under it its name, one line of words, and three buttons: **Use this look**, **Undo**, **Save my look**.
2. **Looks**: a tile for each look, with a small border, a bar and the three main colors. The bar of the player's own looks has their health color and the texture of their health bar. A click shows the look in the example. It changes nothing else.
3. **What a look changes**: a switch for each part, see below. A part that is off stays as it is.
4. **My looks**: tiles of the player's own in two groups, Look only and Full presets. Name, Save over with the kind, Copy export text. Delete is at the top.
5. **Import**: a box for a pasted text, and the button Add to my looks.

The three bars have the colors the look would give them. Where it leaves health, power or the cast bar alone (see The parts), the example shows the player's own colors of now, never the accent in their place.

"Use this look" is the only button that changes the interface. The example is not the real interface; see "What is not doable".

### The example

It shows the real frame, from `Presets/Picture.lua` and the examples of the other pages:

- The border of the look (style, metal, finish, color, gems, width) goes round the health and the power bar. They touch and fill it. Each bar has its own texture and 3D look, at the strength of the look.
- DaylightUI's own border, its thickness and its bar textures are as they are once the look is in use (`Presets.General`). A power bar that is off or on its own is left out.
- All that follows the accent has the accent of the look. With the part Colors off it is that of now.
- The portrait stands over the left end, in a ring of the same border. Behind it is the circle, in it our ring or DaylightUI's thin line, and the player's own image. With `stackLooks` all of them show, else the one picked last.
- With a 3D portrait it is the player's figure, which steps out as far as `portraitPop` says. Without one from the game it is the flat face.
- The cast bar is a bar of its own, with its border and its texture, without a school.
- What a look does not hold is that of the player's frame now: its size, its slant or its ends from the Shapes page, the portrait's kind and size, the width of the ring, and `stackLooks` in a look without it.
- There is no strip with the accent's colors. It looked like one more bar. The tiles have the colors.

Not drawn: the curve where the ring meets the bars, square and angled portraits (drawn round), the level badge, the name tab, the shadow, and texts.

Nothing of it runs on each frame but the circle and the figure's fade, and both rest while the page is hidden. `bun scripts/presets-example-sheet.ts` draws it with the real Lua into `dist/sheets/presets-example.png`, with a stand-in for the figure.

### Words on the page

| Where | Text |
| --- | --- |
| Page line | "A whole look with one click. Click one to see it first. Your positions and sizes stay, unless you use the layout of a Full preset." |
| While it works | "Changing your look..." |
| After | "Using Molten Forge." If something was left out: "Not changed: Button glow (animations are off in DaylightUI)." |
| Changed since | "Molten Forge, with changes of yours." |
| In a fight | "You can change your look after the fight." The buttons are gray |
| Undo | "Undo". After it: "Your look is back." Or: "Your look is back. What you changed since then stays: Cursor." |
| Save | "Saved as My look 1. You can use it on all your characters." |
| Delete | First click: "Click again to delete." |
| Reset page | "Your looks were removed. Undo brings them back." After Undo: "Your looks are back." |
| An old look without bar colors | "This look was saved without the colors of your health and power bars, so those stay as they are. To add them, use this look first, then click Save over under My looks." |
| List full | "You have 30 looks. Delete one first." |
| Copy | "Press Ctrl+C to copy" (Command on a Mac), as on the Portraits page |
| Text brought in | "Added: Storm Night. Click it to see it." With unknown parts: "2 settings in it are not known here and were left out." |
| Bad text | "This is not a look from Lustre, or a part of it is missing." |
| Newer text | "This look was made with a newer Lustre. Update Lustre first." |

## The looks

Ten looks and a way back. Ids are from the lists in the code; a spec checks every one, so a typo cannot ship. The owner judges the looks in the game, and a change is one line in `Presets/Looks.lua`.

| Name, id | Gradient | Texture, 3D look | Border | Portrait |
| --- | --- | --- | --- | --- |
| Molten Forge `forge` | `pop-molten-core` | Ember, `ingot` | `metal`, `radial-polished-copper`, shine `calm` | ring `metal` in copper; elite `drake` |
| Frozen Crown `frost` | `synthwave-aqua-prism-cascade` | Hoarfrost, `glass` | `glass`, glow `soft` | ring `gem` |
| Neon Nights `neon` | `pop-neon-nights` | Flat, `tube` | `neon` | ring `twin` |
| Moonlit Arcana `arcana` | `rare-earth-celestial-amethyst` | Moonscript, `velvet` | `double` | class circle |
| Golden Oath `oath` | `rare-earth-crown-citrine` | Holy Beams, `bevel` | `metal`, `radial-polished-gold` | ring `studs`, `gold` |
| Wild Grove `grove` | `pop-misty-grove` | Walnut, `satin` | `bezel` | ring `rope`; elite `briar` |
| Deep Tide `tide` | `pop-ocean-horizon` | Tide, `glass` | `double` | class circle |
| Shadow Court `shadow` | `pop-twilight-dreams` | Shadow, `velvet` | `jewel`, gems `color:crimson:50` | ring `gem`; elite `serpent` |
| Old Library `library` | `pop-desert-dusk` | Parchment, none | `metal`, `radial-polished-brass` | ring `rope` |
| Quiet Steel `steel` | DaylightUI's default accent | Brushed Steel, `bevel` | `metal`, `radial-polished-steel`, shine `off` | ring `metal`, steel |
| Plain DaylightUI `plain` | default | default, none | `daylight` | no ring, no circle, own dragons |

| Look | Cursor: around, trail | Arrows: set, metal, gem | Info Bar | Banners | Window, button glow |
| --- | --- | --- | --- | --- | --- |
| Molten Forge | `embers`, `sparks` | `modern`, copper, ruby | `metal` | `wings` | `settle`, `cinders` |
| Frozen Crown | `stars`, `light` | `gilded`, silver, aquamarine | `glass` | `crystals` | `drift`, `aurora` |
| Neon Nights | `pulse`, `ribbon` | `flat`, titanium, turquoise | `daylight` | `ribbon` | `slide`, `neon` |
| Moonlit Arcana | `runes`, `dust` | `gilded`, silver, amethyst | `mage` | `runes` | `rise`, `orbit` |
| Golden Oath | `swirl`, `light` | `gilded`, gold, topaz | `paladin` | `scroll` | `rise`, `border` |
| Wild Grove | `orbs`, `dust` | `modern`, brass, emerald | `druid` | `standard` | `drift`, `firefly` |
| Deep Tide | `sonar`, `ripples` | `modern`, silver, sapphire | `shaman` | `ribbon` | `slide`, `satellites` |
| Shadow Court | `swirl`, `smoke` | `gilded`, iron, garnet | `warlock` | `crystals` | `drift`, `heartbeat` |
| Old Library | off, `dust` | `gilded`, gold, amber | `wood` | `scroll` | `settle`, `border` |
| Quiet Steel | off, off | `flat`, steel, sapphire | `metal` | `wings` | DaylightUI's |
| Plain DaylightUI | off, off | Lustre's defaults | `daylight` | `daylight` | DaylightUI's |

Every look uses scenes `photo`, except Plain DaylightUI: `daylight`. Window motions and glows are saved as `Lustre:<key>`, arrow colors as `metal:<key>` and `gem:<key>`. All colors of borders, rings, cursor and banners are `accent`, so they follow the gradient.

The cast bars, the experience bar and, with the switch "Lustre's looks color health and power", health and power take the same gradient as the accent. Quiet Steel and Plain DaylightUI put them back to DaylightUI's defaults.

"Class circle" is the first built-in circle of the character's own class (`Circles.OwnClass`, `Circles.StylesFor`). So a look never needs the LustreCircles pack, and never puts a mage's circle on a warrior.

## The parts

Each part is a whole: with a look, every setting in this table gets a value. What a look does not name goes to its default, so the result does not depend on what was there before. Undo brings it all back.

| Part, switch | Default | Our settings | DaylightUI's |
| --- | --- | --- | --- |
| Colors | on | none | the place `accent` of `GradientPlaces.lua`: `accent`, `accentGradient.*` |
| Cast and experience bars | on | `castBar.iconSize`, `iconShape`, `iconBorder`, `castSchool` | the places `UnitFrames:casts.fill`, `InfoPanel:xp.color` and, in own looks, `Nameplates:castFill` |
| Health bars | on | none | the places `UnitFrames:colors.health`, each frame's `colorHealth`, `Nameplates:healthColor`, `Nameplates:friendly.healthColor` |
| Power bars | on | none | the places `UnitFrames:colors.power`, each frame's `colorPower`, `Nameplates:powerColor` |
| Bar texture | on | `finishStrength`, `finish`, `finishFor.<kind>` | `general.barTexture`, and the textures of single frames: `<frame>.media.health` and `.power` (player, personal, target, targettarget, focus, pet, party, partyPet, raid), `<player, target, focus, party>Castbar.media.bar` |
| Borders | on | `borderFor.<place>`, all of it, `borderColor`, `borderGems`, `borderMetal`, `borderFinish`, `borderGlow`, `borderShine`, `borderWidth`, and `borderFor.<place>.style` = `same` | `general.shellStyle`, `general.borderColor`, `gradientBorder` off; `heavyBorder` on and `borderPx` 8, only if the band is off or under 3 pixels |
| Portraits | on | `circles.sparks`, `portraitPop`, `ring`, `ringColor`, `ringMetal`, `studs`, `studsColor`, `portraitLast`, own, elite and rare `Art`, `Color`, `Look`, `Metal`, and for the own class `design` and `gradient` | none |
| Cursor | on | `cursor.around`: `on`, `look`, `color`; `cursor.trail`: `on`, `look`, `color` | none |
| Arrows and Info Bar | on | `arrows.all`: `set`, `shape`, `metal`, `gem`; `infoBar.bars.<b1..b4>.look` | none |
| Banners and scenes | on | `banners.<level, zone, rep>`: `style`, `color`; `scenes.look` | none |
| Tooltips | on | every `tooltips.*` setting, the switch of the look too ([ADR-0217](../decisions/ADR-0217-presets-hold-the-tooltip-look.md)). Own looks always hold all. Older ones and Lustre's leave them alone, but Plain DaylightUI turns the look off | none |
| Windows and buttons | on | none | `general.windowMotion`, `general.buttonGlow` |

### Colors of health, power and cast bars

- **Own looks** always hold them, also when they are DaylightUI's default: the mode word, and the colors that mode uses. For the cast bar also the single colors and the class color switch of both sets, and the second gradient (target, focus, party) when it differs.
- **Lustre's looks** leave health and power alone. The switch `presets.readyBars`, "Lustre's looks color health and power", off by default, lets them: it hides class colors and power type colors. They never touch a frame's own color or a nameplate.
- **A switch that is off always wins**, for both kinds of looks.
- **An own look without these values** is from before they were saved. It leaves those bars alone, and the page says so. Save over writes over the whole look, so the page says to use the look first.
- **Not in a look yet:** the background textures of bars (`general.barBack`, `<frame>.media.*Back`), the bar textures of nameplates, raid frames' own colors, swing timer, combo points, class resources, quest, tooltip and meter bars, DaylightUI's gradient pairs and palette, and the colors of interrupted and locked casts. Each of them can be added to the list later with `keeps`.

### Textures of single frames

A frame's own texture hides `general.barTexture`.

- **Own looks** save every one of them, also "general" (the texture of all bars). A 3D look in the name, "Lustre Ember (Tube)", goes into `finishFor.<kind>`, but only from the player's own frame, its cast bar and the party, and only while that kind is on "same". DaylightUI takes only the plain name from a plugin, and Lustre has 3D looks for kinds of bars, not for frames. So for other frames it is lost when a look is used, also after Undo. The page says so after Save and Undo.
- **Lustre's looks** put all of them back to "general". Else the look's texture would stay hidden. Undo brings them back.
- **An own look without them** is from before they were saved. It leaves them alone, and the page says so while a frame has one. Use the look, then Save over adds them.
- **Save over while Unit Frames is off** keeps what the look had for everything that cannot be read, and the page says so. Undo of such a texture waits for another click.

Seen on the real frame and not in a look, so taken from the player's settings: `portraitPopOn.*`, the circle's speed, brightness and width, `portraitRingWidth`, the color of DaylightUI's ring, `portraitLook`, `portraitShape`, `portrait`, `portraitScale`, the level badge, the border of a single frame (`<frame>.shell.*`), the name tab, and the shapes.

The circle in the example is the one the real frame would show (`Circles.Would`): with "Follow my talents" on, that of the talent tree, whatever the look holds. That switch is not part of a look.

Never touched by a look: positions, sizes, fonts, module switches, the Info Bar's on switch and items, Day and Night, weather, festive art, where the cast bar stands and what it tells, DaylightUI's own tooltip settings, combat settings, and who has a circle. A font needs a `/reload` for the game's own text (`Options/Registry.lua` 2651), so it is not part of one click.

`stackLooks` is saved with each own look, so a ring and a circle that showed together do so again. Lustre's ready looks and own looks from before it was saved leave it alone: each names a ring or a circle and sets `portraitLast` with it, so it is right with both.

## Settings

In `DEFAULTS` of `Core/Plugin.lua`, saved in DaylightUI's profile:

| Key | Default | What |
| --- | --- | --- |
| `presets.parts.<part>` | as above | The twelve switches: `colors`, `casts`, `health`, `power`, `texture`, `borders`, `portraits`, `cursor`, `arrows`, `banners`, `tooltips`, `windows` |
| `presets.readyBars` | `false` | Whether Lustre's looks color health and power |
| `presets.removed` | `0` | The number of the last Reset page that took own looks away |
| `presets.used` | `""` | The id of the look in use: `forge`, or `own:3` |
| `presets.left` | `{}` | What the look in use did not set: keys, and `part:<id>` for a part that was off |
| `presets.before` | `{}` | The way back, see Undo. Empty by default, because DaylightUI takes default values out of saved tables (`DB.lua` 144) |

The player's own looks are in a saved variable of their own, `LustrePresetsDB = { v = 1, next = 1, list = {} }`, not in the profile. Two reasons: every character and every profile can use them, and a reset of the profile does not delete them. It is checked when it is first read, with the checks for imported text. An entry that does not pass stays saved, but is not shown.

**Reset page** puts the switches back and removes the player's own looks. They go to `LustrePresetsDB.removed`, at most three resets back, and keep their numbers. The page's Undo brings them back, also after a `/reload`; a look used after the reset is taken back first. DaylightUI's Undo only sees settings, so the reset also raises `presets.removed`: when DaylightUI's Undo puts that number back, the looks come back too. Looks saved since the reset stay.

What the page shows at the moment (the clicked tile, the text in the box) is not saved.

## One look in Lua

```lua
{
    id = "forge",
    name = "Molten Forge",
    line = "Copper, embers and a slow shine.",
    set = {
        ["place:accent"] = { gradient = "pop-molten-core" },
        ["general:barTexture"] = "lsm:Lustre Ember",
        finish = "ingot",
        ["general:shellStyle"] = "Lustre:metal",
        borderMetal = "radial-polished-copper",
        circle = "none", -- "class" = the first of the own class, or the id of a design
    },
}
```

`Presets/Rules.lua` holds the one list of all keys a look may have. For each: its part, the kind of value, the check, and its words for "Not changed: ...". Using, saving, comparing and importing all read this list. So a key that is not in it can never be written.

A place whose colors are not one of our gradients is saved as DaylightUI's mode word, with two to five colors if that mode has any: `{ mode = "customGradient", stops = { { r, g, b }, ... } }`. `stops2` is a second set that differs, `color` a single color, `more = { ["casts.cast"] = { r, g, b } }` the other settings that color that bar; only those its place names in `GradientPlaces.lua` are taken. Whether the word exists is asked from DaylightUI's own choices when it is used.

## How it works

### Use

1. The click on "Use this look" makes a list of steps: each key of the parts that are on. Steps that hold already are left out.
2. What cannot be set now is left out and named on the page: a switched-off module, a row that is hidden, locked or gray, a place `Places.Takes` refuses. Asked with `Places.Writable(scope, path)` and `API.SettingInfo`, before the first write. Without this step, one gray row would refuse the whole look.
3. One new public function, `Places.Apply(o, done)` in `GradientPlaces.lua`, writes everything. That file has what is needed as locals: `steps`, `remember`, `run`, `commit`, `overFrames` (at most 8 ms a frame), a journal, the way back after a refusal, and one change at a time. `run` and `write` must learn steps with `key` (ours, by `ns.Get` and `ns.Set`) beside `scope` and `path`.
4. DaylightUI's settings go through `me.SetSetting` and `me.ResetSetting` (`API.lua` 3715 and 3731), each with its own checks. They are called only after the player's click.
5. Order: our keys first, then `barTexture`, the gradients, and `shellStyle` last. So a new border style is drawn once with the right metal and color, not first with the old ones.
6. At the end `presets.before` and `presets.used` are saved, and the page is drawn again.

`Places.Apply` also keeps `gradientBefore` right, so "None" on the Color page still gives back what was there before Lustre.

### Undo

DaylightUI's own Undo does not list a plugin's changes (`Options/Registry.lua` 884 and 1115). So ours has to be complete.

`presets.before` holds the name of the look, and for each step what was there and what the look set: `{ key or scope and path, old, new }`, and the old `gradientBefore` and `gradientInvert`. It is in the profile, so Undo works after a `/reload` and a logout.

- Undo writes the old values in reverse order, through the same function.
- A setting that no longer holds what the look set was changed by the player since. It stays, and the page names its part. The mode and the colors of a gradient count as one: all of it goes back, or none.
- Using a second look keeps only the way back to before the second one. "Undo" is one step, as on our other pages.
- A way back that came with an imported DaylightUI profile is data from outside: each entry is checked against the rules first.

### Save my look

Reads every key in the rules and saves the ones that differ from the default, for all parts. Name: "My look 1", to be changed in a box of at most 30 letters (cleaned by `IB.CleanText`). At most 30 looks.

### Copy and import

All calls were checked with `bun run api`; Blizzard packs its own cooldown layouts the same way.

```text
"!LUSTRE1!" .. EncodeBase64(CompressString(SerializeCBOR(look), Enum.CompressionMethod.Deflate))
```

| Check on a pasted text, in this order | Limit |
| --- | --- |
| Spaces and line breaks out, then the length | 24,000 letters |
| The start | `!LUSTRE<number>!`; a higher number gives the words for a newer Lustre |
| Only letters of Base64 | else a bad text |
| `DecodeBase64`, `DecompressString`, `DeserializeCBOR`, each in its own `pcall`; nil or nothing also counts as bad | the unpacked text at most 96,000 bytes before it is read as CBOR |
| Plain tables, strings, numbers, true and false; no secret value | 5 levels, 2,400 entries, strings of 1,000 bytes; a name has 120, so that 30 letters fit in every script |
| Each key is in the rules, each value passes its check | else left out and counted |
| Numbers | no NaN, inside the slider's range |
| Colors | a known word, or 2 to 5 stops of three numbers from 0 to 1 |
| Name | cleaned of color, picture and link codes; empty gives "Shared look" |

A bad text from the player is not an error of ours, so it is not reported to Lightning Bug; the page says what is wrong. An error in our own code after that still goes to `ns.Report`. Nothing in the text is ever run, and nothing is used by itself: it only becomes a tile.

`DecompressString` has no limit for what comes out, and a short text can unpack to a long one. The limit of 24,000 letters keeps that to some 18 megabytes at the worst (deflate packs at most about 1,000 to 1).

### Missing packs, other versions

- **A circle from a pack that is not there:** the id is saved. `Circles.lua` shows the first circle of the class meanwhile, and the Portraits page has its line about the pack. Our page adds: "This look uses a circle from LustreCircles."
- **A texture of another AddOn:** DaylightUI's menu does not offer it, so it is left out and named.
- **An id that a later Lustre no longer has:** left out and named. Renamed ids get a small table old to new in `Rules.lua` with the first of them.
- **A later Lustre with more settings:** a saved look without a key gives that key its default. A new key needs no new number in the text; a changed meaning does.
- **No C_EncodingUtil, or an error in it:** the two parts for text hide, the rest works.
- **Something of ours is off after an error** (`ns.bordersError` and the like): that part is left out, and the page says so.

## What is not doable

| Wish | Why |
| --- | --- |
| See a look on the real interface before using it | Every preview there means writing the settings. The example and Undo take its place |
| Put a look into a DaylightUI profile, or replace one | DaylightUI refuses it for plugins (`API.md` 677 to 683) |
| One single redraw for all changes | `DUI.Batch` (`Core.lua` 1198) is DaylightUI's internal. We spread the writes over frames instead |
| Use DaylightUI's themes for this | `API.ApplyTheme` (`API.lua` 2702) sets only General settings, cannot hold ours, and has no Undo |
| Change the look during a fight | DaylightUI redraws only after it, so the player would see half a look |
| A button that copies to the clipboard | AddOns cannot write to it. The text is marked for Ctrl+C |
| Send a look to a friend in the game | Possible later with addon messages; not in this plan, because it needs its own checks on who sends |

## Risks

| Risk | What we do |
| --- | --- |
| Taint | No secure frame is touched by the page. All drawing goes the ways the single settings use today |
| A fight starts in the middle | The writes go on, all are saved, and DaylightUI draws them after the fight. The page says it waits |
| Secrets | A look reads only settings, never a unit. Texts from outside are checked with `issecretvalue` all the same |
| Cost | About 60 to 90 steps at most, most of them unchanged and skipped. Each border setting of ours redraws all borders today (`Borders.lua` 2036). Probe 1 shows if that hitches |
| A half-used look after an error | The journal is put back in reverse, as for gradients now. `presets.before` is saved only when all is done |
| `GradientPlaces.lua` is at about 1,000 lines | Only `Apply` and the steps with `key` go in. Everything else is in `Presets/` |

Proven from source: every setting and id above, the calls and their refusals, that no step needs a reload, and that a plugin's change is not in DaylightUI's Undo. Only the game can show: the time it takes, how the encoding calls behave on damaged text, and whether the looks are beautiful.

## Probes

None of them decides whether we build. They settle details. Lines for the chat box, each one line.

### 1. How long a look takes

After step 2 of the build, with a look that changes everything. `Places.Apply` notes `GetTimePreciseSec()` before and after, and the longest frame from a frame's `OnUpdate`, for this test only.

- Longest frame under 50 ms: done.
- More: our own listeners wait until the end. `Core/Plugin.lua` gets `ns.Together(fn)`, which collects the calls of `ns.OnSetting` and runs each listener once.
- Still more, from DaylightUI's redraw: the page says "Changing your look..." and we accept it.

### 2. The encoding calls on good and damaged text

```text
/run local e=C_EncodingUtil local t=e.EncodeBase64(e.CompressString(e.SerializeCBOR({v=1,n="a"}))) print(t, e.DeserializeCBOR(e.DecompressString(e.DecodeBase64(t))).n)
/run local e=C_EncodingUtil print(pcall(e.DecodeBase64,"%%%")) print(pcall(e.DecompressString,"abc")) print(pcall(e.DeserializeCBOR,"abc"))
```

- First line prints a text and `a`: the way works. An error: the two parts for text stay out.
- Second line: `false` and words, `true nil` or only `true`. The code takes all three as a bad text; the answer goes into the stub for the specs.

### 3. A long text in DaylightUI's box

Copy a look with colors of its own from the page, paste it into the box, and compare. If letters are missing, the box cuts it: then we set `SetMaxLetters(0)` on it, or use a box with more lines. Also watch for a hitch when pasting 16,000 letters.

## Files

| File | What |
| --- | --- |
| `addons/Lustre/Presets/Looks.lua`, new | The eleven looks |
| `addons/Lustre/Presets/Rules.lua`, new | `ns.PresetRules`: the keys, their parts and checks; cleaning a look |
| `addons/Lustre/Presets/Text.lua`, new | `ns.PresetText`: `Pack(look)`, `Unpack(text)` |
| `addons/Lustre/Presets/Presets.lua`, new | `ns.Presets`: `All()`, `Use(look)`, `Undo()`, `State()`, `Save(name)`, `Rename`, `Delete`, `Add(look)` |
| `addons/Lustre/Presets/Picture.lua`, new | The tile and the example |
| `addons/Lustre/Presets/Page.lua`, new | The page |
| `addons/Lustre/GradientPlaces.lua`, **shared** | `Places.Apply`, steps with `key` |
| `addons/Lustre/Core/Plugin.lua`, **shared** | Defaults, the page's declaration |
| `addons/Lustre/Lustre.toc`, **shared** | The files after all pages, `LustrePresetsDB` |
| `.luacheckrc`, **shared** | `LustrePresetsDB`, `C_EncodingUtil` if it is missing |
| `tests/stubs/wow.lua`, **shared** | A stub of `C_EncodingUtil` that gives back what went in, and can fail in each of the three ways |
| `tests/stubs/presets.lua`, new | DaylightUI with every setting a look can change |
| `tests/Lustre/presets_spec.lua`, `presets_text_spec.lua`, `presets_page_spec.lua`, new | See below |
| `tests/Lustre/presets_single_spec.lua`, `presets_picture_spec.lua` | The textures of single frames; the example |
| `scripts/presets-example-sheet.lua`, `.ts` | Draw the example as a picture |
| `tests/Lustre/*_spec.lua` that find pages by number, **shared** | The new page moves the others by one |
| `docs/plan/lustre.md`, `docs/next-test.md`, `docs/decisions/`, `store/`, `docs/WORKLOG.md`, **shared** | Fields, test rows, an ADR, the overview text |

## Build steps

1. `Rules.lua` and `Looks.lua`, with the spec that checks every id. Needs nothing from the game.
2. `Places.Apply` and `Presets.Use` and `Undo`, with specs. Then probe 1.
3. The page with tiles, example and part switches.
4. Own looks: save, rename, save over, delete.
5. `Text.lua`, copy and bring in. Probe 2 before its last step, probe 3 after it.
6. Overview text, ADR, test rows. `bun run check`.

Steps 1 to 4 are a complete feature. If time runs out, step 5 can come alone later.

## Specs

- Every id in every look is in its list: gradient, texture, 3D look, border, metal, ring, image, cursor, arrow, bar, banner, motion, glow. Every look has every part.
- A look sets exactly the settings in the table of parts. With a part off, none of that part's.
- What the look does not name goes to its default.
- A gray row is left out and named; the rest is set.
- A refusal in the middle puts back everything, also our own settings, and saves no way back.
- Undo gives back every value, after a fake reload too. A value changed since stays; a gradient goes back as a whole or not at all.
- After a look, "None" on the Color page still gives back the colors from before Lustre.
- In a fight the button does nothing. A second click while it works does nothing.
- Class circle for each of the nine classes; `portraitLast` fits.
- Pack and unpack give the same look. Refused: cut text, wrong start, a newer number, too long, too deep, too many entries, NaN, a function in the stub's answer, color codes in the name. Unknown keys are counted. The three ways a call can fail are not reported as errors of ours.
- Own looks: 30 at most, damaged saved data does not stop the page.
- The page opens at four widths without cut labels (`page_labels_spec.lua`), and a click on a tile writes nothing.

## Test steps for the game

Not in a fight, unless it says so.

1. Open Lustre, Presets. Click each tile. The example changes, your interface does not.
2. Use Molten Forge. Watch for a hitch. Borders, bars, portrait, cursor, arrows and accent change. Nothing has moved.
3. Click Undo. All is as before, also gradients you had set yourself.
4. Use Neon Nights, type `/reload`, then Undo.
5. Use Frozen Crown, change only the cursor on its page, then Undo. Your cursor stays, and the page says so.
6. Turn off Portraits and Borders, and use Golden Oath. Both stay as they were.
7. Turn off animations in DaylightUI, and use Wild Grove. The page names what it left out.
8. Attack an easy hostile mob and open the page. The button is gray, and no error comes. After the fight it works.
9. Click Use this look, and attack an easy hostile mob at once. After the fight the whole look is there.
10. Save your look, give it a name with umlauts, log in with another character of another class and use it.
11. Copy a look as text, delete it, paste the text, add it. Cut a few letters off and try again: the page says it is not a look.
12. Use Moonlit Arcana on two classes. Each gets a circle of its own class.
13. Use Plain DaylightUI. Everything in the parts looks as without Lustre.
14. Go through all ten and say which ones you like, and what to change.
