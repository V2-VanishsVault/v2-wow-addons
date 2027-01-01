# ADR-0193: The left and the right end of a frame are picked on their own

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (an end for each side); agent (the details; reversible, open to the owner's veto)
- **Related:** [ADR-0181](ADR-0181-what-the-first-release-holds.md), [ADR-0192](ADR-0192-one-probe-addon.md), [the plan](../plan/unit-shapes.md)

## Context

The plan gave a frame one shape for both ends. The owner meant more **ends** beside the straight and angled ones of DaylightUI: "what we really want is each of those ends as options for left side and right side." They like the five ends as drawn.

## Decision

- **Two choices for each frame: Left end and Right end.** Each has the whole list: As in DaylightUI, Straight, Angled `/`, Angled `\`, Spearhead, Rounded, Cut corners, Swallowtail, Saber, and Saber turned over.
- **Each end has a depth of its own.** DaylightUI has one angle for both ends, so Lustre draws the angled ends too as soon as one end of a frame is ours.
- **"All frames" speaks of your own frame.** Frames that face the other way, such as the target's, get the two ends swapped, and `/` becomes `\`. A switch, "Mirror on frames that face you", turns that off.
- **Each end offers only the depths at which its border stays even:** Rounded from 25%, both Sabers from 45%, Cut corners up to 40%, Swallowtail up to 45%, the others 15% to 60%.
- **Cast bars with a border of their own** have the same two choices.
- **The end under the portrait stays straight** while the portrait sits on the frame, as in DaylightUI. The page says so at that end.

## Consequences

- Ten choices on two sides give many more frames with little more art: three ends are added to the five drawn.
- The saved settings are `left`, `right`, `leftDepth` and `rightDepth`, and not one shape.
