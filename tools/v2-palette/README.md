# V2 Color Palette source files

Copies of the owner's **V2 Color Palette** files. Lustre's color data comes from them: the swatch panel's palette and the "V2 Colors" gradient palette. They keep V2's own license, not the repository's (ADR-0024; see [NOTICE.md](NOTICE.md)).

## What is here

| File | What it is | Copied from |
| --- | --- | --- |
| `palette.tokens.json` | 30 color families with 19 steps each (`05` darkest to `95` lightest), plus `white` and `black`, as OKLCH. OKLCH is the definitive value | `@v2/tokens`: `src/color/palette.tokens.json` |
| `v2-color-palette-hex.css` | V2's own sRGB conversion of all 572 colors, in V2's family display order | The built V2 Color Palette product: `stylesheets/` |
| `LICENSE.md` | V2's license, unchanged | The built V2 Color Palette product |
| `NOTICE.md`, `README.md` | Ours: what the folder is and its license | Not copied |

The copied files are unchanged. Biome and rumdl skip them, so they are never reformatted.

## How they are used

- `scripts/palette.ts` reads and checks them. `bun run lustre:build` (`scripts/lustre.ts`) writes `addons/Lustre/Data/` from them and from [`tools/v2-gradients`](../v2-gradients/README.md), and copies `LICENSE.md` there.
- Lustre ships the hex values. The family display order also comes from the HEX stylesheet, which V2 writes in that order. Display names are the family names with a capital first letter.
- `scripts/color.ts` converts OKLCH to sRGB for the gradients. Its test compares all 572 colors with the HEX stylesheet, within 1/255 per channel.
- `scripts/gradient-picks.ts` looks up V2's colors by name in the HEX stylesheet.
- `bun run check:palette` fails when a file here is missing or not valid, when the two color files do not hold the same colors, or when the license or the notice is missing. `bun run check:lustre` fails when Lustre's data no longer matches these files. `bun run check` runs both.

## How to refresh

The owner keeps the V2 sources in the `vanishs-vault` repository. Build the V2 Color Palette product there first, so its `dist` folder is current. Then, from this repository's root, in fish:

```fish
set v2 ~/Developer/vanishs-vault
bun run palette:sync --tokens $v2/packages/tokens --product $v2/products/design-products/catalog/v2-color-palette/dist/v2-color-palette
bun run lustre:build
```

`palette:sync` copies the three V2 files into this folder. It checks the new files before it copies any of them. It takes both paths as arguments; nothing in this repository hard-codes where the V2 repository lives. Either option may be given alone (`--tokens` refreshes `palette.tokens.json`, `--product` the license and stylesheet). `--from` is another name for `--tokens`.

After a refresh, run `bun test scripts/lustre.test.ts`. A changed color can bring two keys of a gradient palette too close together; the build and the tests name them.
