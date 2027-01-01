# The photoreal banners

The sources of three banner styles of Banners and Scenes: War banner, Golden wings and Crystals ([ADR-0219](../../docs/decisions/ADR-0219-three-photoreal-banners.md)). Nothing here goes into an AddOn's package.

**They are AI-made** (Higgsfield, 2027-01-01, from text with Nano Banana 3). The tool gives another result each time, even with the same text. So the originals are sources: they can't be made again.

| File | What it is |
| --- | --- |
| `originals/<name>.webp` | The pictures, on pure blue |
| `prompts.json` | The text each one was made with |
| `build.ts` | Cuts them into `addons/Lustre/Textures/banner-art/`: `bun tools/banner-art/build.ts build`, and `check` makes them again and compares. Needs ImageMagick |
| `shipped.json` | The hashes of the shipped files, written by `build` |

`bun scripts/banner-textures.ts sheet standard wings crystals` draws the three as the AddOn lays them out, into `dist/sheets/`.
