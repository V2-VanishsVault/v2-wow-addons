# ADR-0215: The example on Presets is the player's own frame, and looks keep more of it

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (the fault), agent (how)
- **Related:** [ADR-0187](ADR-0187-presets-are-lists-of-settings.md), [ADR-0208](ADR-0208-own-looks-keep-the-bar-colors.md), [ADR-0210](ADR-0210-own-presets-can-hold-the-layout.md), [the plan](../plan/presets.md)

## Context

The owner saved a Full preset, and its example did not look like the real unit frame. The example was a box with loose bars and only the part of the portrait picked last. Looks saved only the texture of all bars, and the texture of a single frame hides that one. So the example could show a texture the frame did not have.

## Decision

- The example draws the player's own frame as it is once the look is used. It is made from the examples of the other pages. What a look does not hold comes from the frame of now. The strip with the accent's colors is gone: it looked like one more bar.
- Looks hold the textures of the health and power bars of nine kinds of frames, and of four cast bars. They belong to the part Bar texture.
- Lustre's ready looks put these back to the texture of all bars. Own looks from before leave them alone, and the page says how to add them: use the look, then Save over.
- Own looks also hold Stack looks, which shows ring, image and circle together. Ready looks and older own looks leave it alone.
- A 3D look in the name of a frame's texture goes to its kind of bar, and only from the player's frame, its cast bar and the party. Any other is lost, and the page says so.
- What cannot be read while a part of DaylightUI is off stays in the look as it was, and its Undo waits.
- The backgrounds of bars and the textures of nameplates stay out.

## Consequences

- A ready look clears a frame's own texture. Undo brings it back.
- A new setting that shows on the player's frame needs a place in `Presets/Picture.lua`.
- After a change to the example, draw and look at `bun scripts/presets-example-sheet.ts`.

## Alternatives considered

- **Show the real unit frame in the page:** it is a protected frame and cannot be moved there.
- **Leave single frames out and only say so:** the saved look would still not bring back what the owner saw.
