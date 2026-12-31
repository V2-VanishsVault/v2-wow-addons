# ADR-0165: Cursor animations are smaller, and four of them circle in space

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (smaller, no slanted rings, a rotation that looks like 3D); agent (sizes, how depth is drawn; reversible, open to the owner's veto)
- **Amends:** [ADR-0155](ADR-0155-the-cursor-page-replaces-daylightuis-ring.md) (the sizes, and four of the ten looks)
- **Related:** [Cursor plan](../plan/cursor.md)

## Context

The owner found the animations too large. The sliders stopped too early to make them much smaller. Crossing orbits drew its paths as two slanted rings, and orbs, runes and stars went round on a flat circle.

## Decision

1. **Smaller from the start:** distance 22 (was 34) and size 9 (was 14), for all ten looks. The sliders go down to 6 and 3.
2. **Orbs, Crossing orbits, Runes and Turning stars circle in space.** A piece in front is larger, brighter and on top. Behind, it is smaller, dimmer and underneath. Each look has its own motion.
3. **No path is drawn.** In Crossing orbits the second orb runs on the mirror image of the first one's circle, a quarter turn apart, so the two never meet.
4. **Runes stay readable.** They turn away at the sides, but never so far that they are thin lines or mirrored.
5. **These four circle the middle of the pointer's picture,** not its tip. With small orbits the tip looks off center. The other six stay on the tip.

## Consequences

- A size the player picked stays. DaylightUI does not save a value that equals the default, so whoever kept the old one gets the new one.
- The game draws the pointer on top of everything. A piece in front slips under it.
- The middle of the pointer is a guess, because its size depends on the game's settings.
