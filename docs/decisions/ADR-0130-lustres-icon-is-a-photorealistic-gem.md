# ADR-0130: Lustre's icon is a photorealistic gem in DaylightUI's colors

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** The owner, for the look (a photorealistic gem, tinted with DaylightUI's gradient, with few facets); an agent, for the tile, the glint, the size and how it is tinted (reversible)
- **Related:** Supersedes ADR-0108 (the drawn gem). ADR-0053, ADR-0129, `scripts/jewel.ts`, `scripts/icons.ts`

## Context

Lustre's icon was a cut gem drawn with eight flat facets. After Lightning Bug got a rendered bug (ADR-0129), the owner asked for a photorealistic gem with DaylightUI's gradient.

## Decision

We will use a picture of a clear diamond and tint it ourselves:

- **The art** is `tools/lustre-art/icon/diamond.png`, 400 x 400, made with an AI tool ([prompt](../../tools/lustre-art/README.md)). It has no color of its own, and only a few large facets.
- **The colors** are the orange, coral, purple and blue of the drawn gem, from top to bottom, put on by `scripts/jewel.ts`. So they are exact, and a change of color needs no new picture.
- **The dark rounded tile and the white glint stay.** The tile is what makes it one of DaylightUI's plugins.
- **The icon** is 64 x 64. The stores get the same picture at 400 x 400, `docs/store/Lustre-icon.png`.

## Consequences

- The colors are the ones of the drawn gem. The shape is taller, so the gem fills more of the tile.
- At 16 pixels it is less crisp than the drawn gem. The shape and the colors still show.
- Guide Tandem's icon is made the same way (ADR-0131).
- Not yet seen in the game.

## Alternatives considered

- **A real brilliant cut, with dozens of facets:** made first. At the size of the AddOn list the facets turned to grain, and the owner could not tell what it was.
- **A gem made in color by the AI tool:** the gradient would be close to DaylightUI's, not the same.
- **No tile, as for Lightning Bug:** the gem could be a little larger, but it would leave the family of DaylightUI's plugins.
