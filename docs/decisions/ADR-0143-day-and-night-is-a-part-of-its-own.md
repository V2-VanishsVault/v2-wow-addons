# ADR-0143: Day and Night is a part of Lustre of its own, with the sun on an arc

- **Status:** Accepted; its rims are superseded by [ADR-0150](ADR-0150-day-and-night-wears-the-border-of-frames.md), its masks amended by [ADR-0164](ADR-0164-day-and-night-borders-follow-its-shape.md)
- **Date:** 2026-12-29
- **Decided by:** Owner (a part of its own, other shapes, the sun moves in an arc); agent (the four shapes, the art, the settings; reversible, open to the owner's veto)
- **Related:** amends [ADR-0137](ADR-0137-how-the-info-bar-is-laid-out.md) (the Clock's line), [ADR-0139](ADR-0139-the-info-bars-art-and-its-budget.md) (the drawn sky), [ADR-0141](ADR-0141-realistic-looks-for-the-info-bar.md) and [ADR-0048](ADR-0048-texture-budgets-and-a-bar-kind.md) (the budget); [the plan](../plan/day-arc.md)

## Context

The Info Bar's Clock could show the day as a line with a spark at the time. The owner asked whether that should be a feature of its own, because that allows other shapes and a sun that moves in an arc. A bar is 20 to 40 units high, so an arc has no room there.

## Decision

- **We will build it as a part of Lustre with a page and a switch of its own**, "Day and Night", off at the start. It works without the Info Bar.
- **The line leaves the Clock.** It keeps the time as text, alone or beside a sun or moon. Who had picked the line sees text. The Clock and the new part share one file for the time and the tooltip (`DayArc/Time.lua`).
- **There are four shapes.** The arch and the low arc are a small scene of the present moment: the sun rises on the left behind a landscape, is highest at noon and sets on the right, then the moon goes the same way. The ring and the line show the whole day at once, with the sun or moon at the time. The ring can lie round the minimap.
- **The art is realistic**, as the owner asked for the Info Bar: four skies, three landscapes and a moon, AI-made from text (`tools/day-arc-art/`). The shapes, their rims and the sun are drawn by our script (`scripts/day-arc-textures.ts`).
- **Sunrise and sunset are the player's**, 6 and 18 o'clock at the start. The game tells whether it is day (`C_DateAndTime.IsDayTime`), but not when that changes next.
- **It takes no clicks.** The mouse only shows the tooltip, so the camera still turns there. On the ring only the sun or moon has the tooltip, because the minimap lies inside.
- **The scenes have a budget of their own, 0.8 MiB.** The budget for the drawn textures becomes 6.25 MiB.

## Consequences

- Lustre grows by about 0.85 MiB. The game loads a file only when it is shown.
- Where the sun stands is our clock's word, not the game's: the light in the world can differ from it.
- The ring is a circle. Round a square minimap its corners stick out.
- Whoever tested the Clock's line has to set up Day and Night once. The Info Bar is not released yet, so no player is affected.
- One timer runs, aimed at the next minute. Nothing runs while it is off.

## Alternatives considered

- **Leave it in the Info Bar:** no room for an arc, and it would need the Info Bar.
- **An AddOn of its own:** it would be a fourth one to release, for one small thing that uses Lustre's art and settings.
- **Drawn skies:** the first one was drawn. Beside the realistic looks it would look flat.
- **One picture for each hour:** 24 pictures would show the same as four that fade, for six times the size.
