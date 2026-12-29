# ADR-0131: Guide Tandem's icon is a photorealistic navigation arrow

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** The owner, for the look ("something similar" to Lustre's gem); an agent, for the arrow and its place on the tile (reversible)
- **Related:** ADR-0130 (Lustre's gem), ADR-0113 (the arrows), ADR-0123 (the name), `scripts/jewel.ts`

## Context

Guide Tandem's icon was a flat drawing: a window with two tabs and a star. Lustre's icon became a photorealistic gem in DaylightUI's colors, and the owner asked for the same here.

## Decision

We will use a crystal navigation arrow, the arrow from Guide Tandem's mascot picture:

- **The recipe is Lustre's:** a colorless picture, `tools/guide-tandem-art/arrow.png`, tinted by `scripts/jewel.ts` with the same colors on the same tile. So the two are plainly a pair.
- **No glint** (the owner's question): on the gem it is the sparkle, beside the arrow it only floats, and small it looks like a notification dot.
- **The files** are `addons/GuideTandem/Media/icon.png`, 64 x 64, and `docs/store/GuideTandem-icon.png`, 400 x 400.

## Consequences

- The icon says "this shows you the way". It no longer shows the two tabs.
- Both icons change together when the colors or the tile in `scripts/jewel.ts` change.
- Not yet seen in the game.

## Alternatives considered

- **The arrow in front of an open scroll:** it says "guide" better, and looks good large. At 16 pixels it is a colored square.
- **A crystal window with two tabs:** too much small detail for the size of the AddOn list.
