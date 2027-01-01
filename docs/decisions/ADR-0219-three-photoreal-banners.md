# ADR-0219: Three photoreal banners in place of three drawn ones

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (that three go and the ribbon bends), agent (which three come)
- **Related:** [ADR-0142](ADR-0142-the-announcer-is-lustres-banners.md) and [ADR-0159](ADR-0159-banners-and-scenes.md), whose list of styles it changes, [ADR-0167](ADR-0167-photoreal-scenes-and-the-gradient-rule.md), [the plan](../plan/lustre.md)

## Context

The owner does not like Brush stroke, Engraved steel and Constellation, asked for three better ones, and for a slight arch in the ribbon.

## Decision

- Out: Brush stroke, Engraved steel, Constellation, with their art.
- In, cut from AI-made pictures of ours in `tools/banner-art/`:
  - **War banner** (`standard`): a cloth in the player's color or gradient rolls down from a pole.
  - **Golden wings** (`wings`): two golden wings open behind black stone in a golden frame. The player's color is the light around it and on the words.
  - **Crystals** (`crystals`): crystals in the player's color or gradient grow out from behind a dark slab, and glint.
- Silk ribbon is bent to a low arch.
- A banner for achievements starts with Golden wings. The ready looks that had one of the three have another now.

## Consequences

- Nothing was released, so old choices are not carried over: who had picked one of the three gets DaylightUI's own banner, or Golden wings for achievements, until they pick again. A saved preset leaves that banner alone.
- The package grows by about 0.7 MiB.
- The pictures can't be made again with the same text, so the originals stay in the repository.
