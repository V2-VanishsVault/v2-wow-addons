# The scenes of Day and Night

The skies, landscapes and the moon of Lustre's Day and Night ([ADR-0143](../../docs/decisions/ADR-0143-day-and-night-is-a-part-of-its-own.md)). Nothing here goes into an AddOn's package.

**They are AI-made** (Higgsfield, model Nano Banana 3, 2026-12-29), from text. The tool gives another picture each time, even with the same text. So the originals are sources: they can't be made again.

| File | What it is |
| --- | --- |
| `originals/<name>.webp` | The eight pictures, 1344 x 756 and the moon. The landscapes stand before plain magenta and are stored without loss, so that they can be cut out |
| `prompts.json` | The text each one was made with |
| `build.ts` | Cuts the skies and landscapes, and bends the four skies into one day for the ring and the line. Its top lists the files |
| `shipped.json` | The hashes of the files in Lustre. The tests compare them |

| Command | Does |
| --- | --- |
| `bun tools/day-arc-art/build.ts build` | Writes Lustre's `Textures/scenes/`. Needs `magick` (ImageMagick with WebP) |
| `bun tools/day-arc-art/build.ts check` | Makes them again and compares them with the shipped files. Not part of `bun run check` |
| `bun scripts/day-arc-sheet.ts` | Draws every shape at several hours, `dist/sheets/day-arc.png` |

The masks, rims and the sun are drawn by `scripts/day-arc-textures.ts`.
