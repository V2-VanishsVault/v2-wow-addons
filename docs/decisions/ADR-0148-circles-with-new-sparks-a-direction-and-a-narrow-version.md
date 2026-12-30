# ADR-0148: Circles with new sparks, a direction and a narrow version

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (sparks that show, a reverse switch, a smaller circle round the same hole, circles by specialization prepared); agent (how, the sizes, the times, the budget; reversible, open to the owner's veto)
- **Related:** adds to [ADR-0107](ADR-0107-border-styles-portrait-rings-and-portrait-images.md) and [ADR-0119](ADR-0119-one-portrait-look-at-a-time-and-metal-rings.md); [ADR-0117](ADR-0117-errors-always-reach-the-error-handler.md)

## Context

The owner tested in the game on 2026-12-30: no spark was ever seen, there was no way to turn the other way, and some players find the circles too large.

Two things about the sparks are certain from our own code. The example on the page was always drawn with none. In the game a spark's bright middle was one to three pixels wide at a usual portrait size, at its brightest for an instant, on bright lines, on the same frame level as the art. The rest depended on one animation group with a start delay of up to twelve seconds that also had to make the spark visible: when any part of that does nothing, the spark stays invisible and nobody hears of it. Blizzard's own files use such groups, so we cannot prove that this part failed.

## Decision

- **A spark no longer needs its animation to be seen.** Each is a small frame of its own, one level above the art. A timer (`C_Timer.NewTimer`) shows it in full and hides it after 1.2 seconds; the animations only soften that. A picture that does not load is reported.
- **Sparks are larger and more frequent.** "Few" is four, 1.4 times the drawn size, each every 2.5 to 7 seconds. "More" is eight, 1.7 times, every 0.6 to 2.6 seconds. No spark is smaller than 14 units. At most two begin in a second. Party and raid frames have two each and a queue of their own.
- **The example on the page shows sparks, speed and direction** as picked.
- **"Reverse direction"** turns every layer, veil and light the other way together. The sparks follow.
- **"Width: Full, Narrow".** The hole stays on the portrait's edge, and all outside 1.1 portrait radii keeps 56% of its distance. A narrow circle is 22 to 25% less wide. The twelve approved circles do not change by a pixel. `scripts/circles/narrow.ts` draws the narrow ones from them.
- **"By specialization" is built but hidden** until a design has a `spec`. The character's own is the talent tree with the most points. Other players get the circle of their class.
- **The texture budget goes from 6.25 to 7.07 MiB:** 118 narrow pictures take 0.82 MiB, and the rims of Day and Night are gone ([ADR-0150](ADR-0150-day-and-night-wears-the-border-of-frames.md)).

## Alternatives

- **A slider for the size of the art:** not possible. The game scales a picture as a whole, so the hole would shrink too. Each step would need its own set of pictures.
- **Cutting off the outer part:** cuts through blades, wings and stars.

## Consequences

- Lua now runs at the start and end of each spark, and not only when a frame is painted. Nothing runs while circles are off, hidden or without sparks.
- The spark pictures of Stormcall, Wildgrove and Wild Hunt are 64 pixels wide instead of 48, a power of two as all others.
- The numbers 1.1 and 0.56 and the sizes are in `narrow.ts` and in `CircleDesigns.lua`; `narrow.test.ts` compares them. A change to a design's art means drawing its narrow version again.
- This client has no call that names a specialization, and it says nothing about other players without inspecting them.
- Only the game can show whether the sparks are seen now.
