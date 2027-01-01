# The pictures of flights and postcards

The first art for the flight window and the postcard ([docs/plan/flights.md](../../docs/plan/flights.md)). **They ship as drafts** ([ADR-0199](../../docs/decisions/ADR-0199-flights-with-pictures-and-a-postcard.md)): the four places show a style of painting and not how those places look in the game, and the two creatures have no true glide. The 58 true pictures come later, in a pack of their own, and the four leave Lustre then.

**They are AI-made** (Higgsfield, model Nano Banana 3, 2K, 16:9, 2026-12-31), from text alone, 0.75 credits each. The prompts describe landscapes in general words. So the towns do not show how the places look in the game. The tool gives another picture each time, even with the same text, so the originals are sources: they can't be made again.

| File | What it is |
| --- | --- |
| `originals/everlook.webp`, `talrendis.webp`, `ratchet.webp`, `theramore.webp` | Four points of one flight, 2720 x 1530 |
| `originals/gryphon.webp`, `windrider.webp` | Eight pictures of a wing beat each, 2720 x 1530, on a clear ground |
| `prompts.json` | The text each one was made with |

The bodies of a creature stand still from cell to cell, 680 apart from left to right. The lower row is 688 (gryphon) or 756 (wind rider) below the upper one. Cells counted from 1, a beat is 1, 2, 8, 4, 3, 6, 4, 8, 7: the tool did not draw them in the order the text asks for, and cell 5 is left out. For the glide a cell with raised wings stands in: 2 for the gryphon, 8 for the wind rider.

## What ships

`bun tools/flight-art/build.ts build` makes all of `addons/Lustre/Textures/flight/` and writes `shipped.json` with the hashes. `check` makes everything again and compares it with the shipped files. Both need ImageMagick. `scripts/flight-art.test.ts` reads the shipped files in `bun run test`.

| Files | Made from |
| --- | --- |
| `everlook`, `talrendis`, `ratchet`, `theramore` (`.blp`, 1024 x 512) | The originals here, cut to 2720 x 1360 |
| `land-forest`, `land-mountains`, `land-desert` (`.blp`, 1024 x 512) | The landscapes and the day sky of [day-arc-art](../day-arc-art/README.md), for every point without a picture |
| `gryphon`, `windrider` (`.png`, 1024 x 256) | The originals here: nine cells of a beat in their order, the glide, and the creature in white in the last cell |
| `seam`, `mist`, `cloud`, `pool`, `foot`, `shadow`, `spot`, `dot` (`.png`) | Drawn by the script |
| `card`, `ring` (`.png`) | The parchment and the rune circle of our banners (`Textures/banners/`): cut and worn, and pressed thinner |
| `stamp`, `round`, `gem` (`.png`) | Drawn by the script, for the postcard |

- **Budget:** 1.2 MiB, and 1.05 MiB more for the four drafts until they leave.
- After a change of a picture, `build` says its dark color. Put it into `addons/Lustre/Flights/Places.lua`; the test compares the two.

## To look at

`bun scripts/flight-window-sheet.ts` draws the window and the postcard as the AddOn's own Lua lays them out, into `dist/sheets/flight-window.png` and `flight-card.png`.

`bun scripts/flight-sheet.ts` cuts the originals and draws the mockup into `dist/sheets/`. It needs ImageMagick, and ffmpeg for the film.
