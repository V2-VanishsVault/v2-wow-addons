# ADR-0116: 3D looks as light over the bars

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (a color menu for the example; layer the 3D look over a flat texture, to ship far fewer textures; brighter lights; one look that stays while going through textures, not a switch for each texture); agent (one picture for each look, the hooks, the page, None at the start; reversible)
- **Related:** ADR-0107, ADR-0109, ADR-0113; replaces the finish parts of ADR-0110

## Context

ADR-0110 drew each 3D look into a copy of each bar texture: 177 pictures, 0.91 MiB, and up to 213 names in the bar texture menu. The owner asked for the 3D look as a layer over a flat texture instead.

ADR-0110 had turned that down because no blend mode can lighten and darken in one picture. That was wrong. `BLEND` mixes toward the picture's own color: black darkens and white lightens. A texel with a shade and a shine over it is one gray with one alpha:

- alpha = 1 - (1 - shade) x (1 - shine)
- gray = shine / alpha

DaylightUI 3.4 has two calls it uses for its own overlays. One ties a texture to a bar's fill, the other gives it the fill's masks. So a light keeps in step with the shape, slant and value of a bar, and we never ask for the value.

## Decision

- **Six pictures of light replace the 177 copies:** `light-tube`, `light-glass`, `light-bevel`, `light-ingot`, `light-satin` and `light-velvet`, 8 x 64 pixels, together about 1.2 KB. `scripts/bar-lights.ts` draws them. The flat textures do not change.
- **The owner's finishes stay the measure.** `scripts/bar-textures.ts` still has their drawing functions, and a test holds them to the owner's originals: 14 strips and 66 finished ones. `bar-lights.test.ts` compares each light over a flat strip with the finish drawn into it, more loosely for Tube, whose old light was the darkest.
- **The bar's own color is the highlight.** White over a dark or strong color looks like chalk, and a light bar can hardly get lighter. So a light shades what lies next to the lit part, leaves the lit part alone, and adds at most 6% white.
- **Every light keeps a bar bright.** The first ones made bars look dull, so they were drawn again: deep shade only in narrow zones at an edge or beside the lit part, little on the rest of the face. A test asks for at least 88% of the light of an even gray bar. Other tests limit how much color a dark green and a dark red bar may lose, and ask that the lit part stands out on a light bar.
- **`Finishes.lua` lays one texture over each bar**, a child of the bar, in `BLEND`, over DaylightUI's tints and under its shading. It works over our textures, DaylightUI's and those of other AddOns.
- **None is the start**, unlike ADR-0110's Tube. A look now changes every bar at once, also bars with a texture that is not ours. So it waits for the player's click, like the borders and portraits.
- **One look for all bars, and one for each kind that wants its own:** Health, Power, Party and raid, Cast bars, Nameplates, Combo points and resources, Swing timer, Cooldown Manager, Experience and reputation, Damage meter, Quest progress, Tooltip. A kind starts on "Same as all bars". A bar whose kind we do not know follows all bars.
- **Not a switch for each texture.** The look stays when the player picks another texture. The owner prefers that: it makes textures easy to compare.
- **One Strength slider** for all bars, from 20% to 100%.
- **The Textures page** has Settings for, the texture and the color of the example, Undo, the looks as tiles, and Strength, under a pinned live example. "Reset page" goes back to None.
- **"Color of the example"** shows a texture and a look in the colors DaylightUI gives bars, in its own words: accent, Daylight gradient, class color, class gradient, reaction, by health, by power type, one color, a V2 gradient, and Dark. It changes only the example and the tiles, never a real bar, and the page says so.
  - The colors are asked from DaylightUI at each drawing, so they follow the player's palette, softness and NPC colors. When an internal is gone, a V2 color stands in and the example says that bars may look different.
  - A class gradient and a V2 gradient run up the bar when DaylightUI's gradients do (Look, Gradients). The accent and the Daylight gradient always run from left to right, as on its bars.
  - The class menu comes from the game's own list of classes that can be played (`CLASS_SORT_ORDER`).
  - Reaction, health and power show their colors side by side, as short bars of the usual height. The texture runs over the whole bar; the gradient and the light run over the filled part, as in DaylightUI. In a very narrow window the bars take a second line. The height does not depend on Strength.
  - A choice that needs more shows a second menu: the class, the V2 color and its shade, or the gradient. An unknown saved word counts as the default, and "Reset page" leaves these picks alone.
- **The names "Lustre Fire (Tube)" are gone** from the bar texture menu. Lustre was never released, so only the owner can have one saved. We do not move that pick: it is in DaylightUI's settings, and Lustre writes those only on the player's click. The bar shows DaylightUI's own fill until a texture is picked again, and the Textures page says so while such a pick is there.
- **Off means off.** With no look picked there is no hook, no frame and no texture of ours.
- **An upright bar gets the picture a quarter turned**, with its light from the left.
- **These bars stay flat:**
  - see-through bars that lie over another bar: incoming heals, shields, the cost of a spell, and the faint part of a druid's bars. The bar below would be darkened twice. A solid bar that covers another has the light: a healer's low mana, and a druid's energy while the game keeps it secret (not the piece at its end that shows the energy to come)
  - a bar whose fill another plugin has claimed: health, power, cast bars, damage meter rows, and experience and reputation
  - the game's own bars, and those of other AddOns, that have no slot in DaylightUI. Bars DaylightUI makes itself follow "All bars" without one too, such as its breath bar, its loss of control bar and its talking head
  - the trail of lost health, which is no bar of its own
  - **bars inside DaylightUI's own windows, and on its Rich tooltip cards.** DaylightUI makes them in another way, without the call we listen to and without a slot, and draws their fill itself. The Window bar texture still changes the bars in windows. The health bar of a plain tooltip does get a light.
- **Six textures have light of their own** (Gloss, Ingot, Matte, Satin, Soft and Velvet; `lit = true` in the manifest). The page says that a look gives them two.
- **The texture budget is 5.98 MiB**, down from 6.85. The files take 5.96.
- **`FillSlices.lua` stays.** A bar in three or more colors still keeps an old flat texture without it.

### DaylightUI internals used

Read in DaylightUI 3.4 on 2026-12-28. Each is type-checked at load. When one is missing, bars stay flat and the page says so. The first error is kept in `ns.finishError` and switches all of it off.

| Internal | For |
| --- | --- |
| `Style.Bar` (wrapped with `me.Wrap`) | Seeing each new bar |
| `Style.TrackBar` (hooked with `me.Hook`) | The game's own bars that DaylightUI styles, such as the Cooldown Manager's |
| `Style.BarBack`, `Style.BarSlot` (called) | Telling DaylightUI's bars from other frames, their kind, and whether one lies over another |
| `APIReport.Count` (hooked with `me.Hook` when it is there) | Seeing at once that another plugin claims a fill or lets it go. Without it, the next repaint or settings change shows it |
| `Style.FollowFill`, `Style.SameMasks` (called) | Keeping the light on the fill, in its shape |
| `APIReport.OwnedOn` (called when it is there) | Whether another plugin claimed the fill |

For "Color of the example" only. Each is checked when it is asked, and a missing one changes nothing but the example:

| Internal | For |
| --- | --- |
| `Style.SWEEP`, `Style.FlatSweep` | The Daylight gradient, also as the accent, and its one color while gradients are off |
| `Gradients.PaintRGB` | The pair of a class |
| `UF.ReactionColor` of the unit frames, else `Style.ReactionColor` | Friendly, neutral and hostile |
| `Health.GradientAt`, `Style.Neutral` | The color at a share of health, and the empty part behind it |
| `Style.PowerColor` | The color of a power type |
| `UF.DARK_FILL` of the unit frames | The fill of Dark |
| `Style.Soften` | A V2 color or gradient as soft as on a bar |

`EnumerateFrames`, a function of the game that its API docs leave out, finds the bars made before a look was picked. It runs once each time the looks go from none to some. Foreign frames are only looked up in DaylightUI's lists; nothing on them is called.

## Consequences

- Lustre has 603 pictures instead of 773, and 37 names in the bar texture menu.
- A new bar texture gets every look for free. A new look is one small picture.
- The looks are softer than the copies were: that is the price of brightness. On an even gray bar Bevel, Tube and Glass keep 65% to 71% of the contrast, the others 78% or more. Tube lost the most: it looks less round. Measured row by row on an even gray bar, Bevel and Ingot are the closest pair, then Ingot and Satin, then Tube and Satin. Bevel and Ingot differ mainly by a groove that is hard to see on a nameplate, and they look nearly the same on a busy texture such as Fire or Wisps.
- **A look makes a bar a little darker,** by 11% to 12% on average on an even gray bar, because its contrast comes from shade. On a texture that is brightest at its foot, such as Fire, it can be up to 14%. A lower Strength makes it lighter again.
- One more texture for each bar is drawn. No code of ours runs while a bar moves.
- An update of DaylightUI can break this. Then bars are flat, not broken.
- Nothing here has been seen in the game yet.

## Alternatives considered

- **Keep the copies:** 177 files, a long menu, and only for our own textures.
- **Two layers, one with `MOD` for shade and one with `ADD` for shine:** twice the textures on each bar. `MOD` also ignores alpha, so Strength could not work on it.
- **Tube on at the start:** it would change the look of every bar the first time Lustre is loaded.
- **Write the owner's saved pick over to the flat texture:** it would need a write to DaylightUI's settings at load, which we never do.
- **A look for each single bar:** a long list for little gain. The kinds cover what looks different on screen.
