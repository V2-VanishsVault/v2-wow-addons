# ADR-0211: Our borders follow the end shapes in pieces

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Agent, within the owner's wish for the shapes
- **Related:** adds to [ADR-0193](ADR-0193-an-end-for-each-side.md) and [ADR-0209](ADR-0209-how-the-end-shapes-are-built.md); [the plan](../plan/unit-shapes.md), step 6

## Context

ADR-0209 left one step open: Lustre's border styles did not follow the new ends. DaylightUI's border textures already have up to three masks, which is all a texture can take, so one more mask is not possible.

## Decision

- **An end is drawn in pieces whose corners are moved** (`SetVertexOffset`), between the outer and the inner line of the border: 2 for Spearhead and Swallowtail, 3 for Cut corners, 8 for Saber, 12 for Rounded. This needs no further mask. The code is `Shapes/Pieces.lua`.
- **The shading turns with the end.** Each piece takes its colors from the style's own corner picture, by the direction the border faces there.
- **Brushed metal** lays its face and its brushing round the end too, over DaylightUI's strip, which wears the same picture.
- **Glass follows only the two angled ends.** At the other ends the frame and its portrait have DaylightUI's border, and the Shapes page says so.
- **Weather and festive decorations** keep off what an end cuts away.

## Consequences

- No new pictures ship for this.
- `bun scripts/shape-border-sheet.ts` draws every style on every end with the real code. On its sheets no gap and no step shows.
- Only the game can show whether a thin line appears between two pieces.

## Alternatives considered

- **One picture for each style, end and width.** Hundreds of files, and a soft edge at most sizes.
- **DaylightUI's border at every shaped end.** Simple, but the player's own style would be gone just where they look.
