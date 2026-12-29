# ADR-0108: Lustre's icon is a cut gem at 64 pixels

- **Status:** Superseded by [ADR-0130](ADR-0130-lustres-icon-is-a-photorealistic-gem.md)
- **Date:** 2026-12-27
- **Decided by:** The owner, for the look (DaylightUI's gradient, a clear subject, clean lines); an agent, for the size and the drawing (reversible)
- **Related:** ADR-0053 (amended for this one icon), ADR-0103, `scripts/icons.ts`

## Context

The owner could not tell what Lustre's first icon showed, and wanted it to fit with the other DaylightUI plugins by using DaylightUI's gradient. They liked the idea of a cut gem, but the first gem looked "terribly aliased, and not sharp and clean line". It was 32 pixels (ADR-0053) with thin dark lines between the facets. DaylightUI and the plugins we compared ship 64 pixels, and on a large screen the AddOn list draws an icon at about 30 real pixels, not 16.

## Decision

We will draw Lustre's icon as a cut gem with a white glint, colored orange, coral, violet and blue from top to bottom, on a dark rounded tile:

- 64 x 64 pixels. `Icon.size` in `scripts/icons.ts` sets it; the other icons stay at 32.
- Facets are lighter and darker shades without outlines. The only dark line, across the gem's widest part, is two pixels wide and lies on whole pixels.
- The colors echo DaylightUI's sunset. The drawing is our own, and DaylightUI's logo is not used.

## Consequences

- The icon has enough detail for large screens. At about 16 real pixels the game skips some of its pixels, so the shapes are large and have no thin strokes.
- Our other icons still follow ADR-0053. Not yet seen in the game.

## Alternatives considered

- **32 pixels, as in ADR-0053:** too few pixels for slanted facet edges at the size a large screen shows.
- **A half sun like DaylightUI's:** the owner read our first one as something else, and it sits too close to DaylightUI's own logo.
