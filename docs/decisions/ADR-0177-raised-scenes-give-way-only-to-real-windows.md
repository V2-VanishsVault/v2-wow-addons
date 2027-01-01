# ADR-0177: A raised scene gives way only to real, open windows

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (it must cover the minimap); agent (the cause from source, the rule)
- **Related:** [ADR-0159](ADR-0159-banners-and-scenes.md), [ADR-0167](ADR-0167-photoreal-scenes-and-the-gradient-rule.md)

## Context

With "Above all but windows" the minimap lay over every scene but the campfire. From source: a scene looked for windows below it and counted every frame marked `toplevel`, also invisible holders that are always there, such as that of the bags. One of them at a low level sent the whole scene down to the layer LOW, where DaylightUI's minimap stands higher. Which frame it was that night is not proven. The campfire differs because DaylightUI fades the minimap there by itself.

## Decision

- **A window is** a shown, toplevel frame on MEDIUM that takes the mouse, can be seen and has a real size. Bag holders and the like are looked into, not counted.
- **If a real window leaves no room below it,** the scene goes to the top of LOW, over the minimap, not to its bottom.
- **The windows are looked at again four times a second** while a raised scene shows, so one that opens in the middle gets in front.
- "Above the bars" starts at level 120 instead of 40, because the game's pet and stance bars are at 70.
- All layers keep their order through `Art.Carry`. A new layer must go through it too.

## Consequences

- A window can be covered for up to a quarter of a second after it opens.
- Guide windows on LOW, such as those of RestedXP and Zygor, are covered like panels.
