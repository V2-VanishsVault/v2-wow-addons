# ADR-0203: Ring and Pill, two layouts for the arrows that show the way

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (both layouts, from a picture), agent (how)
- **Related:** adds to [ADR-0113](ADR-0113-arrows-in-lustre.md), [ADR-0176](ADR-0176-the-arrows-page-lists-only-loaded-guides.md); plan: [lustre.md](../plan/lustre.md), "Two more layouts"

## Context

Our arrow lay on the arrow of the guide AddOn, and the guide's own text stayed where it was. The owner showed a picture of two other layouts. Both need the distance, the time and the name beside our arrow.

## Decision

- Each arrow's look gets a part `layout`: Arrow, Ring or Pill. It starts on Arrow, and the presets do not set it.
- `ArrowLayout.lua` draws what stands around the arrow. `NavArrows.lua` reads the words from the other AddOn's own texts ten times a second, writes them in our place, and makes theirs see-through.
- One text is hidden instead: DaylightUI's name of a gathering node. DaylightUI sets its alpha in every frame and allows no hook on its texts.
- We never work out a distance or a time ourselves. A line the guide does not give is left out.
- The Pill is offered only where the texts are as we know them. Else only the Ring is offered, with their words below it, and a saved Pill shows as a Ring.
- The arrow in the Pill is always seen from above. The Ring keeps the choice of view.
- The dial and the box wear the player's border style.

## Consequences

- Both work with DaylightUI, Polestar, RestedXP, Zygor, Guidelime and Azeroth Pilot Reloaded. Only Polestar, Zygor and Guidelime give a time.
- An update of a guide AddOn can take its Pill away. The Ring stays.
- The Ring is taller than the guide's own arrow. Its words may cover something below it.
- The specs use our own small copies of how the guides behave. Nothing was seen in the game yet.

## Alternatives considered

- **Move or scale their texts.** The guide puts them back, and giving them back cleanly is harder.
- **Work out distance and time ourselves.** Ours could then differ from what the guide says.
