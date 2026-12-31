# ADR-0161: The pack as built, and circles that follow the talents

- **Status:** Accepted; the speed of the circles is amended by [ADR-0171](ADR-0171-every-circle-is-seen-to-turn.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (a circle for each talent tree, by choice of the player); agent (how; reversible, open to the owner's veto)
- **Amends:** [ADR-0152](ADR-0152-one-optional-pack-for-the-circles-of-the-talent-trees.md) (the global, when the page speaks of the pack), [ADR-0148](ADR-0148-circles-with-new-sparks-a-direction-and-a-narrow-version.md) (circles by specialization), [ADR-0008](ADR-0008-actions-are-functions-and-named-commands.md) (one exception)
- **Related:** [the plan](../plan/lustre-packs.md), [the 27 circles](../plan/lustre-spec-circles.md)

## Context

The pack Lustre Circles is built: seventeen circles, 419 pictures, 1.9 MiB. Building it settled points that ADR-0152 left open.

## Decision

1. **The pack always sets one global,** `LustreCirclesPack`. Lustre asks for the pack's own table first. Whether the game gives that out for an AddOn that loads on demand is not proven, and the pack cannot know.
2. **`## AllowAddOnTableAccess: 1` is allowed in this one `.toc`.** It opens a table of pictures and numbers, no code and nothing of the player's. Every other AddOn here stays closed.
3. **The page names the pack before it can be downloaded,** and says that it is not out yet. `out` in `Packs.lua` is set to true with its first release.
4. **A switch "Follow my talents", off at first.** It shows the circle of the tree with the most points on the player's own portrait. The pick stays saved. It replaces the setting `bySpec`, which no player could ever see.
5. **A tree is known by its English name or by marker talents,** never by its place in the game's list, because nothing promises that order. When it is not known, or no tree leads, the pick shows and the page says so.
6. **The pack's pictures have their own pins and budget:** 2.5 MiB together, 160 KiB for one circle.

## Consequences

- The seventeen circles are pinned so that the checks can run. That is not the owner's approval, which is still open.
- The marker talents come from data that is not proven in the game.
- The branch rules on GitHub need the check "LustreCircles CI". The owner sets it.
