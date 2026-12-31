# Lustre's arrows

Lustre draws an arrow from three gray pictures on top of each other: a black outline, the metal and the gem. The game colors the metal and the gem and turns all three together. This folder holds what makes those pictures, `addons/Lustre/Textures/arrows/`. Nothing here goes into an AddOn's package. Like Lustre itself, this folder is All Rights Reserved ([LICENSE](../../addons/Lustre/LICENSE), [ADR-0113](../../docs/decisions/ADR-0113-arrows-in-lustre.md)).

There are three sets of seven shapes. The plain arrow has no gem.

- **Modern** is the owner's own arrow art, cut into layers. The diamond, trillion, star and heart sit in the round arrow's setting.
- **Gilded** and **Flat** are drawn by the script, to the same outline and size.

## What is here

| File | What it is |
| --- | --- |
| `art/arrow.png`, `art/round.png`, `art/teardrop.png` | The owner's art: a silver arrow, plain, with a round and with a teardrop blue gem |
| `build.ts` | Makes every picture. It is the owner's `generate_arrows.py`, written again in TypeScript, and gives the same pixels |
| `seat.ts` | Draws the setting, the cut stones and the soft spot. `build.ts` uses it |
| `tilt.ts`, `tilt.lua` | Draw the arrow seen from the side, to look at. `tilt.lua` runs the AddOn's own Lua |

The first version had 60 pictures and a clear one. Many outlines were the same, so 44 files are left: 4 outlines, 21 metals, 18 gems and the clear picture, which the game's own arrow gets on the world map while ours is there. Ten more are only for the arrow seen from the side: 6 cut stones, a round setting for each set, and a soft spot for shade and glow ([ADR-0170](../../docs/decisions/ADR-0170-gems-set-into-the-tilted-arrow.md)). That makes 54.

## How to run it

Needs `magick` (ImageMagick 7 with librsvg). It is not part of `bun run check`, because CI does not have it. The shipped files are pinned by hash instead.

| Command | Does |
| --- | --- |
| `bun tools/lustre-arrows/build.ts check` | Draws all of them and compares every pixel with the shipped files. Takes about four seconds |
| `bun tools/lustre-arrows/build.ts <folder>` | Draws them into a folder |
| `bun tools/lustre-arrows/build.ts sheet <file.png>` | Every arrow in Gold and Ruby on one picture, large and at 32 pixels, to look at |
| `bun tools/lustre-arrows/tilt.ts <file.png> [modern\|gilded\|flat]` | Arrows seen from the side, as `ArrowTilt.lua` lays them out, on dark, snow and grass, to look at |
| `bun scripts/pinned-textures.ts add arrows <folder>/*.png` | Ships them: copies them into Lustre and pins their hashes. Then run `bun run textures:build` |

Another version of ImageMagick or librsvg may draw an edge a little differently. Then `check` says so, and nothing is wrong with the shipped files.

A new shape is one entry in `SHAPES` and `GEM_PATHS` here and one in `ArrowArt.SHAPES` (`addons/Lustre/ArrowArt.lua`), and for a shape with a gem its entry in `STONES` (`ArrowTilt.lua`) and its cut picture from `seat.ts`. `FIT` is in `seat.ts` and in `ArrowTilt.lua`: change both.
