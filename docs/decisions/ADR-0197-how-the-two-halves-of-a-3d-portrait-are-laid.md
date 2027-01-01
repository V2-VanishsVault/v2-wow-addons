# ADR-0197: How the two halves of a 3D portrait are laid

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Agent
- **Related:** corrects the part on models and levels of [ADR-0179](ADR-0179-3d-portraits-that-step-out-of-the-frame.md); the rest of it stands

## Context

In the game the lower half of a 3D portrait that steps out was missing, while the picture on our page was right. The likeliest cause, not proven: the frame that cuts our lower half had the same level as the dark disc of DaylightUI, and the disc was drawn over it. Our picture had no such disc.

## Decision

- **The cutting frame of the lower half lies one level above the portrait:** over the disc, under our images (+2), the ring (+3) and the upper half (+4).
- **Our halves hang from a plain frame of ours,** not from DaylightUI's model.
- **DaylightUI's model stays shown, but emptied,** while ours stand in. So two figures are drawn, not three. It gets its unit, zoom, distance, turn and opacity back when ours go.
- **A model gets its unit only while it is shown.** At Off only the lower model is used, for the whole figure.
- **The picture on our page has a dark disc too,** so that it can show this fault.
- On samples a figure is loaded once for each time it comes into sight, and follows the page's opacity.

## Consequences

- DaylightUI loads its model at each refresh, and we empty it again. If the probe shows that the level alone was the cause, the emptying can go.
- Gear changed while the page is open shows there after the page is opened again.
- The specs check levels, units and opacity. Only the game shows the drawing.
