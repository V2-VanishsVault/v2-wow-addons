# ADR-0195: Quiet decorations on the cast bar

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (quiet, like the reference); agent (the numbers)
- **Related:** [ADR-0182](ADR-0182-the-cast-bar-by-school.md), [the plan](../plan/cast-schools.md)

## Context

The first decorations of the cast bar by school ([ADR-0182](ADR-0182-the-cast-bar-by-school.md)) ran along the whole top and bottom of the bar and stood nearly as tall as the bar itself. The owner, after seeing the sheet: "too loud", "big for no reason"; they should be "subtle, but distinctive", like the AddOn they had shown.

We had read only the text of that AddOn's page. Its pictures show a quiet bar: two or three thin licks of flame, ice at the corners only, a few tiny runes, a few sparks. Part of the effect is a faint pattern inside the filled part. Most of each edge stays empty.

## Decision

Every decoration is drawn anew within one budget, measured against the height of the bar:

| What | At most |
| --- | --- |
| Reach past the bar's edge | 0.3 of its height; a loose spark, mote or flake 0.45 |
| Share of each long edge that is covered at one moment | about a third |
| Glow | close around a piece, never a band along the edge |
| Moving things at one time | a few; no two pieces move in step |
| Pattern inside the filled part | faint, under the words, never over the empty part |
| Strands that cross the front of the bar | about a sixth of its area, always under the words |

- **A decoration may wind around the bar** (the owner's idea, the same day): over the front, behind, and back over the top. The part in front lies between the fill and the words. Each school does so only where it suits: flames and vines wind, ice does not.
- **The pieces are photoreal** (the owner's wish, the same day), cut from AI-made pictures and two short films in `tools/cast-bar-art/`. The player's colors still tint them. Arcane's runes stay our own lettering, lit by real plasma.
- Each school is known by its shape and its movement, not by its size.
- Everything is our own drawing. From the other AddOn we take the measure, not the art or the arrangement.
- The player can make the decorations fainter, not louder than this.

## Consequences

- The bar stays readable and takes little room, also between other frames and under the player's frame, where DaylightUI cuts off what stands out above.
- Specs hold the reach and the covered share, so that a later drawing cannot grow past them unseen.
- Tall flames, full rows of runes and closed ledges of ice are gone.
