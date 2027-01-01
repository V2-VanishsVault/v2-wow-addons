# The photoreal decorations of the cast bar

The sources of the cast bar by school ([ADR-0182](../../docs/decisions/ADR-0182-the-cast-bar-by-school.md), [ADR-0195](../../docs/decisions/ADR-0195-quiet-decorations-on-the-cast-bar.md)). Nothing here goes into an AddOn's package.

**They are AI-made** (Higgsfield, 2026-12-31): the ten pictures from text with Nano Banana 3, the two films with Grok Imagine Video 1.5 Lite, each from the picture of the same name. The tools give another result each time, even with the same text. So the originals are sources: they can't be made again.

| File | What it is |
| --- | --- |
| `originals/<name>.webp` | The pictures, 3061 x 1312, on black |
| `originals/fire.mp4`, `smoke.mp4` | 4 seconds each, 1456 x 624, 24 frames a second |
| `prompts.json` | The text each one was made with |
| `build.ts` | Cuts them into `addons/Lustre/Textures/castbar/`: `bun tools/cast-bar-art/build.ts build`, and `check` makes them again and compares. Needs ImageMagick and ffmpeg |
| `shipped.json` | The hashes of the shipped files, written by `build` |

`bun scripts/cast-art-sheet.ts` draws the decorations as the AddOn lays them out, into `dist/sheets/`. `bun test scripts/cast-art.test.ts` measures them against the budget of ADR-0195.
