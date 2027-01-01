# The photoreal scenes

The lake, forge, alchemist's table, workbench, tailor's table and campfire of Lustre's Banners and Scenes, look "Photoreal" ([ADR-0167](../../docs/decisions/ADR-0167-photoreal-scenes-and-the-gradient-rule.md)). Nothing here goes into an AddOn's package.

**They are AI-made** (Higgsfield, model Nano Banana 3, 2026-12-30), from text. `forge-hot` is an edit of `forge`, and `brew-cut` was cut out by the same service's background remover. The tool gives another picture each time, even with the same text. So the originals are sources: they can't be made again.

| File | What it is |
| --- | --- |
| `originals/<name>.webp` | The 20 pictures. The five things that stand along the bottom are 3061 x 1312, before plain green or gray, so that they can be cut out |
| `prompts.json` | The text each one was made with |
| `build.ts` | Cuts them out, takes the light of the background off their edges and makes the game's files. Its top lists the files |
| `shipped.json` | The hashes of the files in Lustre. The tests compare them |

| Command | Does |
| --- | --- |
| `bun tools/scene-art/build.ts build` | Writes Lustre's `Textures/photo/`, at most 4.25 MiB. Needs `magick` (ImageMagick with WebP) |
| `bun tools/scene-art/build.ts check` | Makes them again and compares them with the shipped files. Not part of `bun run check` |
| `bun scripts/scene-sheet.ts [scene...]` | Draws each scene at five moments, the lake at nine, over snow, grass and night, `dist/sheets/scene-<name>.png` |

`addons/Lustre/Banners/SceneArt.lua` lays them out and moves them. The rows of each picture and the boxes of what glows are in both files: change both. The lake's shapes and its foam (`pool-a`, `pool-b`, `foam`) are drawn by `build.ts`, not made from a picture. The lake's float, its trout and the water they throw up (`bobber`, `fish`, `splash-a`, `splash-b`) are pictures of ours too, and take the place of DaylightUI's bobber. The rings on the water and the bubbles are drawn by `scripts/banner-textures.ts`.
