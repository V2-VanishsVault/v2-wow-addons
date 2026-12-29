# Lustre's realistic portrait images

Lustre ships 15 realistic portrait images, `addons/Lustre/Textures/ornament-<id>-<shape>-real.png`: a drake, a phoenix, a serpent, a rose and a crystal crown, each for round, square and angled portraits. This folder holds what they are made from. Nothing here goes into an AddOn's package.

**They are AI-made.** An online AI image tool turned our own drawings (`scripts/ornament-textures.ts`) into realistic pictures. Our own code then fits those pictures to the drawings, so that an image and its drawing sit in the same place on a portrait.

## What is here

| File | What it is |
| --- | --- |
| `originals/<id>-<shape>.webp` | The 15 pictures the AI tool made that we chose, 2048 x 2048 |
| `drawings/<id>-<shape>.png` | Our own drawings as the AI tool got them, 1024 x 1024: larger versions of what `scripts/ornament-textures.ts` draws. The fitting does not need them |
| `prompts.json` | The text each one was made with |
| `fit.ts` | The fitting: from the originals to the shipped files |
| `repair.ts` | Repairs to single pictures, which `fit.ts` calls: the serpent's stray second tail and belly, the rose's petals from red to ivory |

The round pictures were made from our drawing alone. The square and angled ones were made from two pictures: our drawing for that shape, and the round picture for its materials and light. The AI tool gives another picture each time, even with the same text. So the originals are sources: they can't be made again.

## The originals are smaller than what the tool gave

The tool's 15 files took about 90 MB. Here they take 20.6 MB. Two things are gone: the metadata, and the pixels nobody sees (alpha under 10 of 255, and loose specks smaller than 1/2500 of the picture), which are now clear. The fitting clears those pixels anyway. Every other pixel is as the tool made it, in lossless WebP.

## How to run it

Needs `magick` (ImageMagick with WebP support). `keep` also needs `cwebp`. It is not part of `bun run check`, because CI has neither.

| Command | Does |
| --- | --- |
| `bun tools/lustre-art/fit.ts check` | Fits all 15 and compares every pixel with the shipped files. Takes about five seconds |
| `bun tools/lustre-art/fit.ts <folder> [id...]` | Fits them into a folder |
| `bun scripts/sheet.ts portrait <folder>/*.png` | Draws them on a stand-in portrait in `dist/sheets/`, to look at |
| `bun scripts/pinned-textures.ts add real <folder>/*.png` | Ships them: copies them into Lustre and pins their hashes. Then run `bun run textures:build` |
| `bun tools/lustre-art/fit.ts keep <id>-<shape> <picture.png>` | Stores a new original in `originals/`, without its unseen pixels. Add its text to `prompts.json` |

## What the fitting does

1. Clears haze and loose specks.
2. Repairs single pictures (`repair.ts`).
3. Bends the serpent a little, so its eye sits where the threat light burns.
4. Shrinks to 1024 pixels, then evens out the light so the picture reads at a small size.
5. Cuts away what would cover the portrait.
6. Shrinks to 256 pixels and sharpens the colors, not the outline.

## The icon's gem

`icon/diamond.png` is the clear diamond of Lustre's icon (ADR-0130), 400 x 400, made on 2026-12-28 with an online AI image tool (Nano Banana 3, 2048 x 2048, clear background). We chose one of three results, cut off the empty border and made it smaller. `scripts/jewel.ts` tints it. The prompt:

> Photorealistic studio photograph of a single simple cut crystal gem in the classic diamond icon silhouette, seen exactly from the front side: flat top edge, short slanted crown, widest at the girdle, then straight sides down to one sharp point. The gem has ONLY EIGHT very large flat facets in total: the crown is one row of five big facets (alternating triangles and trapezoids), and the lower part is exactly three long triangles that meet at the bottom point: left, middle, right. No other facets, no small facets, no brilliant cut pattern, no busy internal reflections. Each facet is one broad smooth plane of polished solid glass with a soft gradient and one clean reflection, and neighbouring facets differ clearly in brightness: bright white, light gray, mid gray, dark gray. Crisp, bright beveled edges between the facets. Heavy, solid, real crystal with subtle depth and realistic studio softbox lighting. Completely colorless: only white, gray and near black. Upright, symmetrical, centered, filling most of the frame with a small margin. Must be recognizable as a diamond at 16 pixels. Clean cutout on a fully transparent background: no surface, no shadow, no glow, no sparkle, no text.
