# The Info Bar's realistic looks

The backgrounds of Lustre's Info Bar: rock, metal, wood, glass and one for each class. Nothing here goes into an AddOn's package.

**They are AI-made** (Higgsfield, model Nano Banana 3, 2026-12-29), from text. The second pictures of wood, druid, mage and hunter also had the first as their reference. For the other looks that gave nearly the same picture again, so their second one has a text of its own and no reference. The tool gives another picture each time, even with the same text. So the originals are sources: they can't be made again.

| File | What it is |
| --- | --- |
| `originals/<name>.webp` | The 26 pictures we chose, 2816 x 352. The tool gave 5632 x 704; that would have been about 230 MB |
| `prompts.json` | The text each one was made with, and its reference. `mage` is only a reference |
| `build.ts` | Cuts four pieces for each look and blends them into one loop of 4096 x 64, as two BLP files of 2048 x 64 |
| `shipped.json` | The hashes of the files in Lustre. The tests compare them |

| Command | Does |
| --- | --- |
| `bun tools/info-bar-art/build.ts build [look...]` | Cuts all looks, or those named, into Lustre's `Textures/infobar/`. Needs `magick` (ImageMagick with WebP) |
| `bun tools/info-bar-art/build.ts check` | Cuts them again and compares them with the shipped files. Not part of `bun run check` |
| `bun scripts/info-bar-sheet.ts looks` | Draws them on bars across a whole screen, `dist/sheets/info-bar-looks.png` |
