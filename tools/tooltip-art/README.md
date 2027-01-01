# The pictures on tooltips

For Lustre's look on DaylightUI's tooltips ([plan](../../docs/plan/lustre-tooltips.md), [ADR-0153](../../docs/decisions/ADR-0153-our-look-on-daylightuis-tooltips.md)). Nothing here goes into an AddOn's package.

| File | What it is |
| --- | --- |
| `build.ts` | Draws the mask `edge.png`, which gives a picture its soft left and bottom edge |
| `shipped.json` | The hash of each file in Lustre's `Textures/tooltip/`. The tests compare them |
| `originals/<class>.webp` | The nine class pictures, 2720 x 1530. **Drafts:** the owner has not approved them yet |
| `originals/<class>-first.webp` | The first try of four classes. It was hard to make out on a card, so it was made again |
| `prompts.json`, `prompts-first.json` | The text each one was made with |

**The pictures are AI-made** (Higgsfield, model Nano Banana 3, 2027-01-01), from text alone, without any picture as a model. The tool gives another picture each time, even with the same text. So the originals are sources: they can't be made again. They are WebP copies of the PNG files the service gave.

Until the pictures go in, Lustre's class circles stand in for them (`PICTURES` in `addons/Lustre/Tooltips/Tooltips.lua`).

| Command | Does |
| --- | --- |
| `bun tools/tooltip-art/build.ts build` | Writes `addons/Lustre/Textures/tooltip/` and `shipped.json` |
| `bun tools/tooltip-art/build.ts check` | Draws it again and compares it with the shipped files |
| `bun scripts/tooltip-sheet.ts` | Draws the nine on tooltip cards, `dist/sheets/tooltip-classes.png`, and prints how well the text can be read. Needs `magick` (ImageMagick with WebP) |

The sheet adds black at the left of each picture to make it twice as wide as high, and brings its light to 150 of 255. The build has to do the same when the pictures go in.
