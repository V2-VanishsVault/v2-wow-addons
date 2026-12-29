# ADR-0110: Flat and 3D bar textures

- **Status:** Accepted; its 3D copies, their switches and their page are superseded by [ADR-0116](ADR-0116-3d-looks-as-light-over-the-bars.md)
- **Date:** 2026-12-28
- **Decided by:** Owner (their 20 textures join Lustre's, with flat and 3D versions; near twins go; soft and crisp versions both stay; which ones went, were renamed or drawn again after a test in the game); agent (names, which texture gets which finish, the switches and their page, the wide tiles, the budget; reversible)
- **Related:** ADR-0021, ADR-0048, ADR-0103, ADR-0107, ADR-0109 (its budget and page count are replaced here), ADR-0116

## Context

Lustre had 18 bar textures. The owner once made an AddOn of their own, Display Vault (MIT): 20 gray bar textures, and "3D" copies with light drawn into them. They want flat and 3D versions of all textures in Lustre.

Facts from DaylightUI 3.4's source:

- It takes one texture for a bar, and stretches it over the whole bar. It never tiles. So Lustre's small tiles Carbon, Hex and Stripes looked smeared.
- It lists every texture registered with LibSharedMedia. That library has no call to take one back.
- When a picked texture is not registered, the bar shows DaylightUI's own fill. The pick stays saved. When the texture arrives later, DaylightUI repaints its bars, but not for the unit frames' two shield textures: those stay striped until the next repaint.
- A bar in three or more colors is drawn as slices over the fill. After a new pick the slices keep the old texture until the colors change.

## Decision

What still holds: the 37 flat textures, their names, sizes and sharpness, the wide tiles, and the slices. Everything about finishes, copies, switches, shields and the budget is history since ADR-0116: the 3D look is light laid over the bars now.

- **The owner went through them in the game** on 2026-12-28 and said:

| What the owner said | What we did |
| --- | --- |
| Remove Claws, Leaves, Snowfall | Gone, with their drawings |
| Remove Frost ("looks identical to Ember") and Nature | Left out of Lustre |
| Rename Hex | Honeycomb, the same picture |
| Futhark Runes are "too in your face" | Drawn again, soft: the same 16 runes, worn into the bar |
| Wisps looks like wood | Drawn again: veils of mist that drift and curl |
| Parchment should be Torn Parchment, Shadow should be Smoke; where are the softer ones? | The crisp drawings have new names, and the soft originals are back under the old ones |
| Two new magic textures, approved as drawn | Arcane Circle and Moonscript |

- **Five ideas come soft and crisp.** The soft ones are the first drawings, to the pixel. The crisp ones are drawings of our own that use nothing of them:

| Soft | Crisp | The crisp one shows |
| --- | --- | --- |
| Arcane | Arcane Circle | A great magic circle with writing, moons, and a small circle shown whole |
| Shadow | Smoke | Flat sheets of smoke in four grays, rolled into curls |
| Holy | Holy Beams | Slanted beams of light from the top edge, with a few glints |
| Parchment | Torn Parchment | A torn sheet with a pale rim, cracks and fibers |
| Hammered | Beaten Metal | Overlapping dents with thin bright creases |

- **Arcane Circle replaces the first crisp Arcane**, two equal circles. Moonscript is the same idea after our own Moonscript class circle. Both use the pens and the invented writing of the class circles (`scripts/circles/`).
- **No near twin.** Carbon Fiber is a twin of Carbon, Brushed of Brushed Steel: both are left out.
- **The 37 by where they come from:**

| From | Textures |
| --- | --- |
| From an earlier project, drawn by `scripts/textures.ts` (15) | Flat, Soft, Gloss, Matte, Carbon, Stripes, Honeycomb, Liquid, Marble, Wood, Plate, Fire, Arcane, Shadow, Holy |
| The owner's Display Vault, drawn by `scripts/bar-textures.ts` to the same pixels as the originals (14 of its 20) | Satin, Ingot, Facet, Pinstripe, Hoarfrost, Velvet, Brushed Steel, Sunburst, Tide, Storm, Elven Script, Ember, Hammered, Parchment |
| New, 512 x 64: `scripts/sharp-textures.ts`, and a file each for the last four (8) | Smoke, Holy Beams, Torn Parchment, Beaten Metal, Wisps, Futhark Runes, Arcane Circle, Moonscript |

- **The new ones are 512 x 64**, because on a large unit frame (about 760 x 76 pixels) a 256 x 32 file looks soft. The others stay 256 x 32 (the plain ones 8 x 64).
- **A test measures sharpness:** on a bar of 760 x 76 the steepest edges of the four in `sharp-textures.ts` must be at least four times as steep as in their soft versions.
- **Files and ids follow the names, but for one:** Smoke is `bar-smoke.png`, because `smoke.tga` is a cloud of the animations. `Media.lua` leaves the "bar-" out of the name.
- **Six textures have ends that do not meet:** Brushed Steel, Facet, Hoarfrost, Storm, Arcane Circle and Moonscript. That is no fault on a bar, because DaylightUI never tiles.
- **Six finishes**, in this order: Tube, Glass, Bevel, Ingot, Satin, Velvet. "3D" is the word for the group. A copy's file is `fire-tube.png`, its name "Lustre Fire (Tube)".
- **Every patterned texture gets all six.** Satin, Ingot, Velvet, Gloss, Matte and Soft are a light themselves and get none. Flat gets Tube, Glass and Bevel, because the other three would only repeat the textures they come from. That makes 36 flat textures and 177 copies, 213 in all.
- **Lustre's own bright textures are darkened before the light goes on**, to an average gray of 0.74. On a nearly white texture a highlight could not show. The owner's own are not darkened, because their copies must match the originals.
- **Carbon, Honeycomb and Stripes are 256 x 32 in Lustre**, as whole repeats of the same drawing.
- **The manifest** gives a copy `of = "fire"` and `finish = "tube"`. A flat texture has neither.
- **A switch for each finish**, `textures3d.<finish>`. Only Tube is on at the start. The flat textures are always offered.
- **Switching on works at once.** Switching off takes a `/reload`, and the page says so. A copy the player still uses stays registered, so no bar loses its texture. That goes for the four picks of the Appearance page, the picks for single frames, and the unit frames' Shield texture and Overshield texture.
- **A Textures page**, the second of now four, shows one texture flat and in each finish, with the switches, Undo and "Reset page".
- **The slices are laid again** when a bar's texture changes (`FillSlices.lua`). Nothing is hooked while no texture of ours is in use.
- **The texture budget is 6.7 MiB**.

### DaylightUI internals used

Each is type-checked.

| Internal | For | Without it |
| --- | --- | --- |
| `DaylightUI.Media.SLOTS` (read only) | Finding the textures picked for single frames | Only the four picks of the Appearance page and the two shield textures are kept when their finish is off |
| The setting names `colors.absorbStyle` and `colors.overshieldStyle` of `UnitFrames` (read with the public `API.GetSetting`) | Finding the shield textures, which are not in `SLOTS` | A shield whose finish is off goes back to stripes |
| `DaylightUI.NotifyStyleChanged` (called) | One repaint when a shield texture arrives late, at login or with an Undo; an error is kept in `ns.mediaError` | The shield stays striped until DaylightUI's next repaint |
| `DaylightUI.Style.PaintBarStops`, `.RetextureBars` (hooked), `.LayBarStops` (called) | Laying the slices again; the first error is kept in `ns.slicesError` | Bars in three or more colors keep the old texture until their colors change |

## Consequences

- The 729 pictures take 6.63 MiB, up from 5.64. The 199 new PNG files take 1.04 of that (the 35 of 512 x 64 alone 0.45), the three wider tiles 0.08. The game loads a picture only when it is shown.
- The bar texture menu gets long. With the finishes switched on in their order:

| Finishes on | Lustre's entries in the menu |
| --- | --- |
| None | 36 |
| Tube (the default) | 66 |
| Two | 96 |
| Three | 126 |
| Four | 155 |
| Five | 184 |
| All six | 213 |

- DaylightUI's public reload question (`reload = true` on a row) also asks when a finish is switched on, where no reload is needed, and works only for its own row types. No public call asks only when switching off. So the page says it in words.
- A new texture appears on the page by itself. A new finish also needs its entry in `Media.lua` and a default.
- File names and finish ids are in the player's settings. Once released, they stay.
- The brightest of the 20 get white spots where the light is brighter than white: most under Glass and Velvet, up to a quarter of the picture, and hardly any under Bevel. They are like that in the originals.
- On a nameplate (about 120 x 12 pixels) the thin lines of the crisp ones become a fine pattern, and Wisps and Futhark Runes show only soft waves and faint marks.
- A texture saved under a name that went (Claws, Frost, Hex, Leaves, Nature, Snowfall) is not registered, so that bar shows DaylightUI's own fill until another is picked. A saved Arcane, Shadow, Holy, Parchment or Hammered now shows the soft one. Lustre was never released, so only the owner can have one saved.
- The owner has not seen the new list in the game yet.

## Alternatives considered

- **One light texture laid over any bar texture:** far fewer files. It was turned down here for a wrong reason: that no blend mode can lighten and darken in one picture. `BLEND` can, with black and white in one picture. The light does need a texture of ours on every bar, in step with its shape, slant and fill; DaylightUI has calls for that. ADR-0116 does it.
- **All finishes always in the menu:** 213 entries bury the flat textures and every other AddOn's.
- **All finishes off at the start:** nobody would find out that there are 3D textures.
- **A finish setting for all bars, instead of names in the menu:** DaylightUI saves a texture by its name, and players may want different finishes on different bars.
- **Only crisp versions of the five:** tried first. The owner missed the soft ones.
- **Drawing the copies in the game:** WoW gives an AddOn no way to make a texture from pixels.
