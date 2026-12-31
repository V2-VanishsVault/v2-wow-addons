# ADR-0162: Fourteen realistic gray bar textures

- **Status:** Accepted; the texture budget is amended by [ADR-0170](ADR-0170-gems-set-into-the-tilted-arrow.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (realistic textures for bars too); agent (which, how cut, budget; reversible, open to the owner's veto)
- **Related:** [ADR-0110](ADR-0110-flat-and-3d-bar-textures.md), [ADR-0141](ADR-0141-realistic-looks-for-the-info-bar.md) (the pictures they are cut from), [ADR-0116](ADR-0116-3d-looks-as-light-over-the-bars.md)

## Context

The Info Bar has realistic looks in full color. DaylightUI tints a bar's texture with the bar's color, so on bars only gray works.

## Decision

- **Fourteen gray strips of 1024 x 64,** cut from the pictures in `tools/info-bar-art/originals/`: Walnut, Granite, Cracked Stone, Slate, Veined Marble, Gunmetal, Battered Steel, Leather, Scales, Crocodile, Wolf Fur, Silk, Chiffon, Blown Glass. No new picture was made.
- **All have the same average gray and no gray that is very dark,** so the bar's color and the words on it stay clear.
- **They are pinned by hash.** Cutting needs ImageMagick, so `tools/bar-texture-art/build.ts check` is not part of `bun run check`.
- **No older texture goes.** There are 51 now. The budget rises from 7.07 to 7.73 MiB.

## Consequences

- One picture is stretched over the whole bar. On very long or short bars the material looks stretched or squeezed.
- On bars of 8 to 12 pixels Granite, Cracked Stone, Gunmetal and Battered Steel look much alike.
- Their names are saved in the player's settings: keep them from the first release on.
