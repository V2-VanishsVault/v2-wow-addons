# ADR-0179: 3D portraits can step out of their frame

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (the wish, about 50 percent larger); agent (how, off at first)
- **Related:** [ADR-0107](ADR-0107-border-styles-portrait-rings-and-portrait-images.md), [ADR-0119](ADR-0119-one-portrait-look-at-a-time-and-metal-rings.md)

## Context

The owner would like a 3D portrait to come out of its frame, over the top of the border. A model in the game is a picture in a box: it ends at the box, and it lies either over or under the ring, never both.

## Decision

- **Two models of ours, one picture.** The lower half is cut to the portrait's opening and lies under the ring. The upper half lies over it, so the head covers the border.
- **"Step out of the frame" is Off, 25, 50 or 75 percent larger,** with a switch each for your portrait, target, focus and all others. Off at first.
- **DaylightUI's own model stays in charge** at opacity 0: it decides whom to show and when.
- **Only 3D portraits.** A 2D face is a picture with a background of its own, so its square would come out too.

## Consequences

- Each frame that uses it draws three models. Many 3D party portraits may cost frame rate.
- **Not proven until seen in the game:** that the client cuts a model at our frame, that no line shows across the middle, and how well heads of other races and beasts fit.
- The red light of a threat shines across the head.
