# V2 gradient sampler source

The owner sells six **V2 gradient packs**: 2,183 CSS gradients in all. This folder holds only the **129 that Lustre uses** (ADR-0136), chosen from a **sampler** of at most 6 gradients from each group of each pack (ADR-0033). Lustre's gradients, gradient palettes and metal borders are made from it.

The full packs are **not** in this repository (ADR-0037). They stay in the owner's private catalog. This folder holds only what the builds need. The gradient data and licenses keep their own commercial licenses, not the repository's (see [NOTICE.md](NOTICE.md)).

## What is here

| File | What it is |
| --- | --- |
| `picks.json` | The sampler: gradient ids by pack and group. Editable by hand |
| `sampler.json` | Generated, never edited: per pack, its total count, and each picked gradient's name, CSS value and kind, in `picks.json` order |
| `LICENSE.<pack>.md` | Each pack's license, copied unchanged from the catalog |
| `NOTICE.md`, `README.md` | What the folder is and its licenses |

Nothing else may be here. `bun run check:gradients` fails on any other file, so a pack's JSON or stylesheet cannot be added back by mistake.

| Pack | Gradients | In the sampler | Id prefix |
| --- | --- | --- | --- |
| V2 Color Gradients | 580 | 13 | `color/` |
| V2 '80s Synthwave Gradients | 416 | 18 | `synthwave/` |
| V2 Cyberpunk Gradients | 321 | 2 | `cyberpunk/` |
| V2 Pastel Gradients | 248 | 0 | `pastel/` |
| V2 Pop Gradients | 246 | 21 | `pop/` |
| V2 Rare Earth Gradients | 372 | 75 | `rare-earth/` |

## The catalog

The full packs are read only from the owner's built catalog, never copied here. The scripts look for it in this order:

1. `--catalog <dir>`;
2. the `V2_GRADIENTS_CATALOG` environment variable;
3. the default, `~/Developer/vanishs-vault/products/design-products/catalog`.

Each pack is read from `<catalog>/<pack>/dist/<pack>/`: `palettes/json/gradient-design-tokens.json` (the CSS values), `stylesheets/<pack>.css` (the groups) and `LICENSE.md`.

## The sampler

- A **group** is a section of a pack's stylesheet, marked by a comment such as `/* ===== 🔥 FIRE GRADIENTS ===== */` ("Fire"). There are 114.
- `bun run gradients:pick --max 6` runs the owner's DisplayVault picker, ported to `scripts/gradient-picks.ts`, over every group in the catalog. It takes the best-looking gradient first (a clear but gentle lightness change, color, no muddy middle, not too dark or pale, few stops), then each next one most unlike those taken, and never two near-copies. The port picks exactly what DisplayVault stored at its own limit of 8 (`scripts/gradient-picks.test.ts`, run where the catalog is).
- It writes `picks.json` and `sampler.json`, and copies the licenses. **That is the whole sampler of 668 again: cut `picks.json` back to what Lustre uses before you commit** (ADR-0136). A test counts them. `--preview <file.html>` also writes a self-contained page of the picks, drawn with their real CSS, that lists what the limit of 6 cuts compared with 8.
- `picks.json` is `{ max, generatedFrom, packs: { <pack>: [ { group, ids } ] } }`. You may edit it by hand: add, drop or move ids. Then run `bun run gradients:build` with the catalog. Every build rewrites `picks.json` and `sampler.json` in their generated layout, with only their known fields. It fails, naming the id, when a picked gradient does not exist.

## How they are used

- `bun run gradients:build` needs the catalog. It refreshes `sampler.json` from `picks.json` and the catalog, and refreshes the license copies. It cannot run without the catalog: only the catalog has the CSS values.
- `bun run lustre:build` (`scripts/lustre.ts`) reads `sampler.json` and writes `addons/Lustre/Data/`: the gradients of Lustre's Color page, the gradient palettes, and the licenses of the packs they use. It needs no catalog.
- `bun run textures:build` (`scripts/metal-textures.ts`) reads the metals of the Rare Earth pack from `sampler.json`, for Lustre's metal borders. It needs no catalog.
- The parser in `scripts/gradients.ts` fails the build on any CSS value it cannot read. Browsers blend `oklch()` gradients in OKLab; the game blends in sRGB. `gameStops` adds stops wherever the two differ by more than 3/255 on any channel.
- `bun run check:gradients` needs no catalog. It fails when `sampler.json` and `picks.json` disagree, a group holds more than 6, a sampled value does not parse, a license or the notice is missing, `sampler.json` or `picks.json` holds a field beyond the known ones, or this folder holds a file outside the list above. With a catalog found, it also checks `sampler.json` and the licenses against it. `bun run check` runs it, and `check:lustre` finds Lustre data that no longer matches the sampler.

## How to refresh

After the packs change in the catalog, from this repository's root, in fish:

```fish
bun run gradients:build
bun run gradients:pick --max 6 --preview $TMPDIR/gradient-sampler.html
bun run lustre:build
bun run textures:build
```

The first refreshes `sampler.json` and names any picked id that no longer exists. Run `gradients:pick` again (or fix `picks.json` by hand and build again) only if the groups changed. The last two rebuild what Lustre ships. If the catalog is not in the default place:

```fish
set -x V2_GRADIENTS_CATALOG ~/path/to/catalog
bun run gradients:build
```
