# ADR-0023: Colors come from the V2 Color Palette

- **Status:** Accepted
- **Date:** 2026-12-17
- **Decided by:** Owner (V2 palette); agent (the copies and the checks)
- **Related:** [ADR-0021](ADR-0021-build-our-own-unless-noted.md), [ADR-0024](ADR-0024-v2-palette-data-keeps-its-own-license.md)

## Context

Our first palette used another project's color names and steps. The owner wants every color family ("color tree") of the **V2 Color Palette**, the owner's own design product, and our own solutions everywhere (ADR-0021).

About the V2 palette:

- **Source:** `@v2/tokens` (`packages/tokens/src/color/palette.tokens.json` in the owner's `vanishs-vault` monorepo).
- **Contents:** 30 families with 19 steps each, `05` (darkest) to `95` (lightest) in fives, plus `white` and `black`: 572 colors.
- **Format:** OKLCH is the definitive value. V2's own sRGB files clip each channel to the sRGB range.

## Decision

**The palette is V2's, as data.**

- `tools/v2-palette/` holds copies of V2's palette tokens and V2's HEX stylesheet, unchanged.
- `bun run palette:sync` refreshes the copies. It takes the paths as arguments and hard-codes no path into the other repository.
- The Lua that ships is generated from the copies, and `bun run check` fails when it is stale. Tests compare the colors with V2's HEX file.
- A color is named `<family>-<step>`: `azure-50`, `neutral-05`. Steps are always two digits.

Lustre uses it today: `bun run lustre:build` writes `addons/Lustre/Data/Palette.lua`, with the colors as hex ([ADR-0104](ADR-0104-v2-gradients-in-daylightuis-gradient-settings.md)).

The theme rules that this record also held belonged to a project that is not published here.

## Consequences

- The colors in the game match V2's files exactly.
- Step order is the reverse of Tailwind's: V2's `05` is the darkest, while Tailwind's `50` is the lightest. The glossary records this.
- The palette data carries V2's own license, not MIT (ADR-0024).

## Alternatives considered

- **Keep our first palette and add V2 beside it:** two palettes to learn and keep in step. The owner's system is V2.
