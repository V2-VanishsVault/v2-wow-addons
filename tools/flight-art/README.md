# The pictures of flights and postcards

The art of the flight window and the postcard ([docs/plan/flights.md](../../docs/plan/flights.md), [ADR-0199](../../docs/decisions/ADR-0199-flights-with-pictures-and-a-postcard.md)): 58 painted places, which ship in the pack Lustre Postcards, and two creatures, which ship in Lustre.

**They are AI-made,** from text alone: Higgsfield, model Nano Banana 3, 2K, 16:9, 0.75 credits each. The two creatures are from 2026-12-31. The places were all painted again on 2027-01-01 ([ADR-0223](../../docs/decisions/ADR-0223-flight-pictures-painted-after-looking.md)), because the first 54 showed only what a place is known for. The tool gives another picture each time, even with the same text, so the originals are sources: they can't be made again.

**How the texts came about:** we looked at each place from above in the public viewer [Azeroth Earth](https://azerothearth.com/?era=forever) and described it in our own words, without its name. Nothing of the viewer is here, and nothing of it went to the painting tool. Its terms allow personal, non-commercial use only, so ask its owner before Lustre ever earns money with these pictures.

**They are not exact,** and nobody may say that they show the game. These rest partly on general knowledge, because the viewer showed little or nothing of the camp itself: Zoram'gar (nothing), Talonbranch, Valormok, Talrendis, Thalanaar, Stonard and Undercity. Ironforge was painted again after the owner's description: one gate on one level, and a steep road up the mountainside. Southshore, Shadowprey and Zoram'gar were painted again because they had sea behind them, and Thunder Bluff because it had a bridge too many. In Everlook a small mark in the snow was painted over by hand, with snow beside it.

| File | What it is |
| --- | --- |
| `originals/<place>.webp` | 58 places, 2720 x 1530, by their id in `addons/Lustre/Flights/Places.lua` |
| `originals/gryphon.webp`, `windrider.webp` | Eight pictures of a wing beat each, 2720 x 1530, on a clear ground |
| `prompts.json` | The text each one was made with |

The places were packed once from the tool's PNG files, so that the repository does not grow by more than it has to: `cwebp -m 6 -q 84 -sharp_yuv -metadata none`, the same 2720 x 1530. All originals together are about 24 MiB. Do not pack them a second time: each time loses a little.

The bodies of a creature stand still from cell to cell, 680 apart from left to right. The lower row is 688 (gryphon) or 756 (wind rider) below the upper one. Cells counted from 1, a beat is 1, 2, 8, 4, 3, 6, 4, 8, 7: the tool did not draw them in the order the text asks for, and cell 5 is left out. For the glide a cell with raised wings stands in: 2 for the gryphon, 8 for the wind rider.

## What ships

`bun tools/flight-art/build.ts build` makes all of `addons/Lustre/Textures/flight/` and of `addons/LustrePostcards/Textures/`, and writes `shipped.json` and `shipped-pack.json` with the hashes. `check` makes everything again and compares it with the shipped files. Both need ImageMagick. `scripts/flight-art.test.ts` reads the shipped files in `bun run test`.

| Files | Made from |
| --- | --- |
| In the pack: `<place>.blp`, 58 files, 1024 x 512 | The originals here, cut to 2720 x 1360 |
| `land-forest`, `land-mountains`, `land-desert` (`.blp`, 1024 x 512) | The landscapes and the day sky of [day-arc-art](../day-arc-art/README.md), for every point without a picture |
| `gryphon`, `windrider` (`.png`, 1024 x 256) | The originals here: nine cells of a beat in their order, the glide, and the creature in white in the last cell |
| `seam`, `mist`, `cloud`, `pool`, `foot`, `shadow`, `spot`, `dot` (`.png`) | Drawn by the script |
| `card`, `ring` (`.png`) | The parchment and the rune circle of our banners (`Textures/banners/`): cut and worn, and pressed thinner |
| `stamp`, `round`, `gem` (`.png`) | Drawn by the script, for the postcard |

- **Budget:** 1.2 MiB for Lustre, 15.5 MiB for the pack. The pack has 14.6.
- **Sides:** the outer 15% of each place fade to one pale haze, so that two places melt into each other. The paintings mostly lack it, so the script lays it on. Undercity and Darkshire are always dark and get a darker one.
- **Shadows:** those of Undercity and The Sepulcher are lifted a little, so that they read in a small window. The lights stay.
- **Row:** the window shows half of a picture's height or less. `row` in `Places.lua` says how far below the middle its best part lies. Choose it by eye on the sheets below.
- After a change of a picture, `build` says its dark color. Put it into `Places.lua`; the test compares the two.
- A new place: its original here, its text in `prompts.json`, `build`, its id in `addons/LustrePostcards/Designs.lua`, its dark and its row in `Places.lua`, and the number of places in the pack's `.toc` and README, on the Flights page and in `tools/overview/overview.json`.

## To look at

`bun scripts/flight-window-sheet.ts` draws the window and the postcard as the AddOn's own Lua lays them out, into `dist/sheets/flight-window.png` and `flight-card.png`. With `bare` it does so without the pack. With `places` it draws every picture in the Standard and the Small window, and with `joins` neighbors on real flights, halfway between them.

`bun scripts/flight-sheet.ts` cuts the originals and draws the mockup into `dist/sheets/`. It needs ImageMagick, and ffmpeg for the film.
