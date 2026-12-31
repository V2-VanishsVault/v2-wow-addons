# ADR-0164: The border of Day and Night follows its shape

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (true arches, and the picked border on them and on the ring); agent (how it is bent; reversible, open to the owner's veto)
- **Amends:** [ADR-0150](ADR-0150-day-and-night-wears-the-border-of-frames.md) (the rectangular frame, the two plain borders of the ring), [ADR-0143](ADR-0143-day-and-night-is-a-part-of-its-own.md) (the masks)
- **Related:** [ADR-0170](ADR-0170-gems-set-into-the-tilted-arrow.md) (the texture budget), [the plan](../plan/day-arc.md)

## Context

ADR-0150 put the arch and the low arc in DaylightUI's rectangular border, which cannot bend. So both became rectangles. The ring got two plain borders that took only the color of the picked style, not its light, metal or gems.

## Decision

1. **The arch and the low arc are curved again:** half an ellipse on a straight foot, with rounded corners at the foot. The sky is cut to the same curve.
2. **The picked border runs along the curve,** on the arch, the low arc and both edges of the ring: every style, finish, color, gradient and width, with gems, glow, shadow and shine. `DayArc/Rim.lua` lays it.
3. **It is made of many short pieces** whose corners are moved onto the curve. Neighbors share their corners, so there should be no gap.
4. **One strip of light and shade for each style.** It has a cell for each width up to 28 pixels, and comes from the same numbers as the straight borders. Art for each size would cost too much of the texture budget.
5. **The line keeps DaylightUI's own border,** because it is a rectangle.
6. **Without a style of Lustre's,** the curve has DaylightUI's plain dark border.

## Consequences

- A new border style needs its strip too. The script draws it from the style's numbers.
- A curved border is a few hundred textures. They stand still and are laid again only after a change, but dragging the width slider lays them at each step.
- Not seen in the game: whether gaps show at some UI scales, and whether the shine follows the curve.
